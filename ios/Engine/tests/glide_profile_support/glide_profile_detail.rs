    use std::alloc::{GlobalAlloc, Layout, System};
    use wm_engine::ios_glide_probe;

    struct GlideAlloc;

    // This allocator is only linked into the disposable single-thread test.
    // Its independent TLS sampler does not allocate or log from a hook.
    #[global_allocator]
    static GLIDE_PROBE_ALLOC: GlideAlloc = GlideAlloc;

    unsafe impl GlobalAlloc for GlideAlloc {
        unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
            let ptr = unsafe { System.alloc(layout) };
            if !ptr.is_null() { ios_glide_probe::allocation(0, layout.size(), true); }
            ptr
        }
        unsafe fn alloc_zeroed(&self, layout: Layout) -> *mut u8 {
            let ptr = unsafe { System.alloc_zeroed(layout) };
            if !ptr.is_null() { ios_glide_probe::allocation(0, layout.size(), true); }
            ptr
        }
        unsafe fn realloc(&self, ptr: *mut u8, old: Layout, new: usize) -> *mut u8 {
            let result = unsafe { System.realloc(ptr, old, new) };
            if !result.is_null() { ios_glide_probe::allocation(old.size(), new, true); }
            result
        }
        unsafe fn dealloc(&self, ptr: *mut u8, layout: Layout) {
            ios_glide_probe::allocation(layout.size(), 0, false);
            unsafe { System.dealloc(ptr, layout); }
        }
    }

    #[test]
    #[ignore = "only run via glide_profile_detail.py, no timing threshold"]
    fn ios_probe_detailed_profile() {
        use std::hint::black_box;
        const SAMPLES: usize = 21;
        const LABELS: [&str; ios_glide_probe::STAGES] = [
            "bridge_total", "resample", "cost_dwell_loops_remain", "search_inclusive",
            "trie_children", "trie_child_frequency_bound", "column_advance",
            "candidate_materialize_emit_floor", "initial_sort_and_collect", "finish_rescore",
        ];
        fn dist(values: impl Iterator<Item = u128>) -> String {
            let mut values: Vec<_> = values.collect();
            values.sort_unstable();
            let n = values.len() - 1;
            format!("{}/{}/{}/{}/{}", values[0], values[n/10], values[n/2], values[(9*n+9)/10], values[n])
        }
        // @WM_GLIDE_FIXTURES@
        let active = std::env::var("WM_GLIDE_PROFILE").unwrap() == "active";
        let invoke = |stroke: &[WmIosGlidePoint]| {
            let mut out = [0u8; 4 * 128];
            let len = unsafe {
                wm_ios_es_glide(stroke.as_ptr(), stroke.len(), keys.as_ptr(), keys.len(),
                                40.0, 3, out.as_mut_ptr(), out.len())
            };
            (out, len)
        };
        let expected: Vec<_> = paths.iter().map(|stroke| {
            let (out, len) = invoke(stroke);
            assert!((1..=out.len() as i32).contains(&len));
            (out, len)
        }).collect();
        if !active {
            println!();
            let mut baseline = [[0u128; SAMPLES]; 6];
            for repetition in 0..SAMPLES {
                for slot in 0..cases.len() {
                    let n = (repetition + if repetition % 2 == 0 { slot } else { cases.len() - 1 - slot }) % cases.len();
                    let stroke = black_box(paths[n].as_slice());
                    let start = std::time::Instant::now();
                    let output = invoke(stroke);
                    baseline[n][repetition] = start.elapsed().as_nanos();
                    assert_eq!(output, expected[n], "case {n} original output stability");
                }
            }
            for (n, (out, len)) in expected.iter().enumerate() {
                let hex = out[..*len as usize].iter().map(|b| format!("{b:02x}")).collect::<Vec<_>>().join("");
                println!("WM_GLIDE_PARITY {n} {hex}");
                println!("WM_GLIDE_METRIC case={} stage=stock_bridge_total ns={}", n + 1, dist(baseline[n].iter().copied()));
            }
            return;
        }
        let mut profiles = [[ios_glide_probe::Trace::default(); SAMPLES]; 6];
        for repetition in 0..SAMPLES {
            for slot in 0..cases.len() {
                let n = (repetition + if repetition % 2 == 0 { slot } else { cases.len() - 1 - slot }) % cases.len();
                let stroke = black_box(paths[n].as_slice());
                ios_glide_probe::start();
                let output = ios_glide_probe::time(0, || invoke(stroke));
                let trace = ios_glide_probe::finish();
                assert_eq!(trace.live, 0, "case {n} must drop all measured Rust heap before ABI returns");
                assert!(trace.phases[3].calls > 0 && trace.phases[6].calls > 0 && trace.peak > 0);
                assert_eq!(output, expected[n], "case {n} output parity");
                if repetition > 0 {
                    for (i, phase) in trace.phases.iter().enumerate() {
                        assert_eq!(phase.calls, profiles[n][0].phases[i].calls, "case {n} stage {i} effort");
                    }
                }
                profiles[n][repetition] = trace;
            }
        }
        println!();
        for (n, ((out, len), samples)) in expected.iter().zip(profiles.iter()).enumerate() {
            let hex = out[..*len as usize].iter().map(|b| format!("{b:02x}")).collect::<Vec<_>>().join("");
            println!("WM_GLIDE_PARITY {n} {hex}");
            println!("WM_GLIDE_METRIC case={} samples={} n={} requested_bytes={} allocation_requests={} live_peak={}",
                     n + 1, paths[n].len(), SAMPLES, dist(samples.iter().map(|s| s.bytes as u128)),
                     dist(samples.iter().map(|s| s.requests as u128)), dist(samples.iter().map(|s| s.peak as u128)));
            for (phase, name) in LABELS.iter().enumerate() {
                println!("WM_GLIDE_METRIC case={} stage={} ns={} calls={} requested_bytes={} allocation_requests={}",
                         n + 1, name, dist(samples.iter().map(|s| s.phases[phase].nanos)),
                         dist(samples.iter().map(|s| s.phases[phase].calls as u128)),
                         dist(samples.iter().map(|s| s.phases[phase].bytes as u128)),
                         dist(samples.iter().map(|s| s.phases[phase].requests as u128)));
            }
            // Use paired per-call subtraction rather than subtracting unrelated medians.
            let residual = dist(samples.iter().map(|s| {
                let inside: u128 = s.phases[4..=7].iter().map(|p| p.nanos).sum();
                s.phases[3].nanos.checked_sub(inside).expect("nested sizes cannot exceed search envelope")
            }));
            println!("WM_GLIDE_METRIC case={} stage=search_residual ns={residual}", n + 1);
        }
    }
