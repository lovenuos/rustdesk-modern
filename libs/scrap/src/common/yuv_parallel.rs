use std::{
    sync::{
        atomic::{AtomicI32, Ordering},
        Condvar, Mutex, OnceLock,
    },
    thread,
};

const MIN_PARALLEL_PIXELS: usize = 1920 * 1080;
const MAX_STRIPS: usize = 4;

struct Job {
    run: fn(usize, usize, usize),
    ctx: usize,
    even_pairs: usize,
    height: usize,
    strips: usize,
    generation: u64,
    remaining: usize,
}

struct Pool {
    run_gate: Mutex<()>,
    state: Mutex<Job>,
    work_cvar: Condvar,
    done_cvar: Condvar,
    strips: usize,
}

fn noop_run(_ctx: usize, _y_start: usize, _rows: usize) {}

fn strip_bounds(strip_idx: usize, strips: usize, even_pairs: usize, height: usize) -> (usize, usize) {
    let pair_start = even_pairs * strip_idx / strips;
    let y_start = pair_start * 2;
    if strip_idx + 1 == strips {
        (y_start, height.saturating_sub(y_start))
    } else {
        let pair_end = even_pairs * (strip_idx + 1) / strips;
        (y_start, (pair_end - pair_start) * 2)
    }
}

fn pool() -> &'static Pool {
    static POOL: OnceLock<Pool> = OnceLock::new();
    POOL.get_or_init(|| {
        let cpus = thread::available_parallelism()
            .map(|n| n.get())
            .unwrap_or(1);
        let strips = cpus.clamp(1, MAX_STRIPS);
        Pool {
            run_gate: Mutex::new(()),
            state: Mutex::new(Job {
                run: noop_run,
                ctx: 0,
                even_pairs: 0,
                height: 0,
                strips: 1,
                generation: 0,
                remaining: 0,
            }),
            work_cvar: Condvar::new(),
            done_cvar: Condvar::new(),
            strips,
        }
    })
}

fn ensure_workers(p: &'static Pool) -> usize {
    static ACTIVE_STRIPS: OnceLock<usize> = OnceLock::new();
    *ACTIVE_STRIPS.get_or_init(|| {
        let mut spawned = 0usize;
        for idx in 1..p.strips {
            let worker_idx = spawned + 1;
            if thread::Builder::new()
                .name(format!("yuv-worker-{idx}"))
                .spawn(move || {
                    let mut seen_gen = 0u64;
                    loop {
                        let (run, ctx, y_start, rows) = {
                            let mut guard = p.state.lock().unwrap();
                            while guard.generation == seen_gen {
                                guard = p.work_cvar.wait(guard).unwrap();
                            }
                            seen_gen = guard.generation;
                            if worker_idx >= guard.strips {
                                continue;
                            }
                            let (y_start, rows) = strip_bounds(
                                worker_idx,
                                guard.strips,
                                guard.even_pairs,
                                guard.height,
                            );
                            (guard.run, guard.ctx, y_start, rows)
                        };
                        if rows > 0 {
                            run(ctx, y_start, rows);
                        }
                        let mut guard = p.state.lock().unwrap();
                        guard.remaining = guard.remaining.saturating_sub(1);
                        if guard.remaining == 0 {
                            p.done_cvar.notify_one();
                        }
                    }
                })
                .is_ok()
            {
                spawned += 1;
            }
        }
        spawned + 1
    })
}

pub fn run_even_rows<F>(width: usize, height: usize, f: F)
where
    F: Fn(usize, usize) + Sync,
{
    if width.saturating_mul(height) < MIN_PARALLEL_PIXELS || height < MAX_STRIPS * 2 {
        f(0, height);
        return;
    }
    let p = pool();
    if p.strips <= 1 {
        f(0, height);
        return;
    }
    let strips = ensure_workers(p);
    if strips <= 1 {
        f(0, height);
        return;
    }

    let Ok(_gate) = p.run_gate.try_lock() else {
        thread::scope(|s| {
            let even_pairs = height / 2;
            let f_ref = &f;
            for idx in 1..strips {
                let (y_start, rows) = strip_bounds(idx, strips, even_pairs, height);
                if rows > 0 {
                    s.spawn(move || f_ref(y_start, rows));
                }
            }
            let (y0, rows0) = strip_bounds(0, strips, even_pairs, height);
            if rows0 > 0 {
                f_ref(y0, rows0);
            }
        });
        return;
    };

    fn trampoline<F: Fn(usize, usize) + Sync>(ctx: usize, y_start: usize, rows: usize) {
        let func = unsafe { &*(ctx as *const F) };
        func(y_start, rows);
    }

    let even_pairs = height / 2;
    let ctx = &f as *const F as usize;
    {
        let mut state = p.state.lock().unwrap();
        state.run = trampoline::<F>;
        state.ctx = ctx;
        state.even_pairs = even_pairs;
        state.height = height;
        state.strips = strips;
        state.remaining = strips - 1;
        state.generation = state.generation.wrapping_add(1);
        p.work_cvar.notify_all();
    }

    let (y0, rows0) = strip_bounds(0, strips, even_pairs, height);
    if rows0 > 0 {
        f(y0, rows0);
    }

    let mut state = p.state.lock().unwrap();
    while state.remaining > 0 {
        state = p.done_cvar.wait(state).unwrap();
    }
}

pub fn try_run_even_rows<F>(width: usize, height: usize, f: F) -> i32
where
    F: Fn(usize, usize) -> i32 + Sync,
{
    let err = AtomicI32::new(0);
    run_even_rows(width, height, |y_start, rows| {
        let rc = f(y_start, rows);
        if rc != 0 {
            err.store(rc, Ordering::Relaxed);
        }
    });
    err.load(Ordering::Relaxed)
}

#[cfg(test)]
mod tests {
    use super::{run_even_rows, strip_bounds};

    #[test]
    fn even_row_strips_partition_full_height_without_odd_starts() {
        for height in [1080, 1440, 2160, 2161] {
            let pairs = height / 2;
            let mut covered = 0;
            for idx in 0..4 {
                let (y_start, rows) = strip_bounds(idx, 4, pairs, height);
                assert_eq!(y_start % 2, 0);
                assert_eq!(y_start, covered);
                covered += rows;
            }
            assert_eq!(covered, height);
        }
    }

    #[test]
    fn parallel_rows_fill_every_4k_line_identically() {
        let width = 3840;
        let height = 2160;
        let mut out = vec![0usize; height];
        let base = out.as_mut_ptr() as usize;
        run_even_rows(width, height, |y_start, rows| {
            let slice = unsafe {
                std::slice::from_raw_parts_mut((base as *mut usize).add(y_start), rows)
            };
            for (offset, slot) in slice.iter_mut().enumerate() {
                *slot = y_start + offset + 1;
            }
        });
        for (y, &v) in out.iter().enumerate() {
            assert_eq!(v, y + 1);
        }
    }
}
