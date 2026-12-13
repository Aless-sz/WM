// Disposable copies only. No source from this file is built by either app.
use std::{cell::RefCell, time::Instant};

pub const STAGES: usize = 10;

#[derive(Clone, Copy, Debug, Default)]
pub struct Phase {
    pub nanos: u128,
    pub calls: u64,
    pub requests: u64,
    pub bytes: u64,
}

#[derive(Clone, Copy, Debug, Default)]
pub struct Trace {
    pub phases: [Phase; STAGES],
    pub requests: u64,
    pub bytes: u64,
    pub live: i64,
    pub peak: i64,
}

thread_local! {
    static DATA: RefCell<Option<Trace>> = const { RefCell::new(None) };
}

pub fn start() {
    DATA.with(|data| {
        let mut data = data.borrow_mut();
        assert!(data.is_none());
        *data = Some(Trace::default());
    });
}

pub fn finish() -> Trace {
    DATA.with(|data| data.borrow_mut().take().unwrap())
}

// Called after successful System allocation/reallocation and before free.
// Count full requested sizes for successful realloc (not only growth); the
// live delta uses new minus old so realloc does not double-count live bytes.
pub fn allocation(old: usize, new: usize, requested: bool) {
    let _ = DATA.try_with(|data| {
        if let Some(trace) = data.borrow_mut().as_mut() {
            if requested {
                trace.requests += 1;
                trace.bytes += new as u64;
            }
            trace.live += new as i64 - old as i64;
            trace.peak = trace.peak.max(trace.live);
        }
    });
}

pub struct Guard {
    phase: usize,
    from: Option<(Instant, u64, u64)>,
}

impl Guard {
    pub fn new(phase: usize) -> Self {
        Self {
            phase,
            from: DATA.with(|data| data.borrow().as_ref().map(|t| (Instant::now(), t.requests, t.bytes))),
        }
    }
}

impl Drop for Guard {
    fn drop(&mut self) {
        if let Some((from, requests, bytes)) = self.from {
            let nanos = from.elapsed().as_nanos();
            DATA.with(|data| {
                if let Some(trace) = data.borrow_mut().as_mut() {
                    let item = &mut trace.phases[self.phase];
                    item.nanos += nanos;
                    item.calls += 1;
                    item.requests += trace.requests - requests;
                    item.bytes += trace.bytes - bytes;
                }
            });
        }
    }
}

pub fn time<R>(phase: usize, run: impl FnOnce() -> R) -> R {
    let _guard = Guard::new(phase);
    run()
}
