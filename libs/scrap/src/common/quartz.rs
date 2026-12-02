use crate::{quartz, Frame, Pixfmt};
use std::{
    io,
    sync::{Arc, Condvar, Mutex},
    time::Duration,
};

pub struct Capturer {
    inner: quartz::Capturer,
    frame: Arc<(Mutex<Option<quartz::Frame>>, Condvar)>,
}

fn take_frame_or_wait<T>(
    slot: &(Mutex<Option<T>>, Condvar),
    timeout: Duration,
) -> io::Result<Option<T>> {
    let (lock, cvar) = slot;
    let mut handle = lock
        .lock()
        .map_err(|_| io::Error::from(io::ErrorKind::Other))?;
    if handle.is_none() && !timeout.is_zero() {
        let (guard, _) = cvar
            .wait_timeout(handle, timeout)
            .map_err(|_| io::Error::from(io::ErrorKind::Other))?;
        handle = guard;
    }
    Ok(handle.take())
}

impl Capturer {
    pub fn new(display: Display) -> io::Result<Capturer> {
        let frame = Arc::new((Mutex::new(None), Condvar::new()));

        let f = frame.clone();
        let inner = quartz::Capturer::new(
            display.0,
            display.width(),
            display.height(),
            quartz::PixelFormat::Argb8888,
            Default::default(),
            move |inner| {
                if let Ok(mut slot) = f.0.lock() {
                    *slot = Some(inner);
                    f.1.notify_one();
                }
            },
        )
        .map_err(|_| io::Error::from(io::ErrorKind::Other))?;

        Ok(Capturer { inner, frame })
    }

    pub fn width(&self) -> usize {
        self.inner.width()
    }

    pub fn height(&self) -> usize {
        self.inner.height()
    }
}

impl crate::TraitCapturer for Capturer {
    fn frame<'a>(&'a mut self, timeout_ms: Duration) -> io::Result<Frame<'a>> {
        match take_frame_or_wait(&self.frame, timeout_ms)? {
            Some(mut frame) => {
                frame.surface_to_bgra(self.height())?;
                Ok(Frame::PixelBuffer(PixelBuffer {
                    source: PixelSource::Screen(frame),
                    width: self.width(),
                    height: self.height(),
                }))
            }
            None => Err(io::ErrorKind::WouldBlock.into()),
        }
    }
}

enum PixelSource<'a> {
    Screen(quartz::Frame),
    Bytes {
        data: &'a [u8],
        pixfmt: Pixfmt,
        stride: usize,
    },
}

pub struct PixelBuffer<'a> {
    source: PixelSource<'a>,
    width: usize,
    height: usize,
}

impl<'a> PixelBuffer<'a> {
    /// Wraps tightly packed data (e.g. RGBA from a camera).
    pub fn new(data: &'a [u8], pixfmt: Pixfmt, width: usize, height: usize) -> Self {
        let stride = width * pixfmt.bytes_per_pixel();
        PixelBuffer {
            source: PixelSource::Bytes {
                data,
                pixfmt,
                stride,
            },
            width,
            height,
        }
    }
}

impl<'a> crate::TraitPixelBuffer for PixelBuffer<'a> {
    fn data(&self) -> &[u8] {
        match &self.source {
            PixelSource::Screen(frame) => &**frame,
            PixelSource::Bytes { data, .. } => data,
        }
    }

    fn width(&self) -> usize {
        self.width
    }

    fn height(&self) -> usize {
        self.height
    }

    fn stride(&self) -> Vec<usize> {
        match &self.source {
            PixelSource::Screen(frame) => vec![frame.stride()],
            PixelSource::Bytes { stride, .. } => vec![*stride],
        }
    }

    fn pixfmt(&self) -> Pixfmt {
        match &self.source {
            PixelSource::Screen(_) => Pixfmt::BGRA,
            PixelSource::Bytes { pixfmt, .. } => *pixfmt,
        }
    }
}

pub struct Display(quartz::Display);

impl Display {
    pub fn primary() -> io::Result<Display> {
        Ok(Display(quartz::Display::primary()))
    }

    pub fn all() -> io::Result<Vec<Display>> {
        Ok(quartz::Display::online()
            .map_err(|_| io::Error::from(io::ErrorKind::Other))?
            .into_iter()
            .map(Display)
            .collect())
    }

    pub fn width(&self) -> usize {
        self.0.width()
    }

    pub fn height(&self) -> usize {
        self.0.height()
    }

    pub fn scale(&self) -> f64 {
        self.0.scale()
    }

    pub fn name(&self) -> String {
        self.0.id().to_string()
    }

    pub fn is_online(&self) -> bool {
        self.0.is_online()
    }

    pub fn origin(&self) -> (i32, i32) {
        let o = self.0.bounds().origin;
        (o.x as _, o.y as _)
    }

    pub fn is_primary(&self) -> bool {
        self.0.is_primary()
    }
}

#[cfg(test)]
mod tests {
    use super::take_frame_or_wait;
    use std::{
        sync::{Arc, Condvar, Mutex},
        thread,
        time::{Duration, Instant},
    };

    #[test]
    fn take_frame_or_wait_wakes_immediately_when_frame_arrives() {
        let slot = Arc::new((Mutex::new(None::<u32>), Condvar::new()));
        let producer = slot.clone();
        let start = Instant::now();
        let handle = thread::spawn(move || {
            thread::sleep(Duration::from_millis(8));
            let mut guard = producer.0.lock().unwrap();
            *guard = Some(120);
            producer.1.notify_one();
        });
        let got = take_frame_or_wait(&slot, Duration::from_millis(200)).unwrap();
        handle.join().unwrap();
        assert_eq!(got, Some(120));
        assert!(start.elapsed() < Duration::from_millis(120));
    }

    #[test]
    fn take_frame_or_wait_returns_none_after_timeout_when_idle() {
        let slot = (Mutex::new(None::<u32>), Condvar::new());
        let got = take_frame_or_wait(&slot, Duration::from_millis(5)).unwrap();
        assert_eq!(got, None);
    }
}
