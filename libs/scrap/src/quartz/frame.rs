use std::{io, ops, ptr, slice};

use super::ffi::*;

pub struct Frame {
    surface: IOSurfaceRef,
    inner: &'static [u8],
    bgra: &'static [u8],
    bgra_stride: usize,
}

impl Frame {
    pub unsafe fn new(surface: IOSurfaceRef) -> Frame {
        CFRetain(surface);
        IOSurfaceIncrementUseCount(surface);

        IOSurfaceLock(surface, SURFACE_LOCK_READ_ONLY, ptr::null_mut());

        let inner = slice::from_raw_parts(
            IOSurfaceGetBaseAddress(surface) as *const u8,
            IOSurfaceGetAllocSize(surface),
        );

        Frame {
            surface,
            inner,
            bgra: &[],
            bgra_stride: 0,
        }
    }

    #[inline]
    pub fn inner(&self) -> &[u8] {
        self.inner
    }

    pub fn stride(&self) -> usize {
        self.bgra_stride
    }

    pub fn surface_to_bgra(&mut self, height: usize) -> io::Result<()> {
        let plane = unsafe { IOSurfaceGetBaseAddressOfPlane(self.surface, 0) };
        let stride = unsafe { IOSurfaceGetBytesPerRowOfPlane(self.surface, 0) };
        let invalid_plane =
            || io::Error::new(io::ErrorKind::InvalidData, "Invalid BGRA surface plane");
        if plane.is_null() || stride == 0 {
            return Err(invalid_plane());
        }
        let start = (plane as usize)
            .checked_sub(self.inner.as_ptr() as usize)
            .ok_or_else(invalid_plane)?;
        let end = stride
            .checked_mul(height)
            .and_then(|size| start.checked_add(size))
            .ok_or_else(invalid_plane)?;
        // Frame keeps the IOSurface locked until encode and screenshot callers release it.
        self.bgra = self.inner.get(start..end).ok_or_else(invalid_plane)?;
        self.bgra_stride = stride;
        Ok(())
    }
}

impl ops::Deref for Frame {
    type Target = [u8];
    fn deref<'a>(&'a self) -> &'a [u8] {
        self.bgra
    }
}

impl Drop for Frame {
    fn drop(&mut self) {
        unsafe {
            IOSurfaceUnlock(self.surface, SURFACE_LOCK_READ_ONLY, ptr::null_mut());

            IOSurfaceDecrementUseCount(self.surface);
            CFRelease(self.surface);
        }
    }
}
