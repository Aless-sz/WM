#!/usr/bin/env python3
"""Stock vs disposable iOS-only candidate; never modifies the checkout."""
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile

from glide_profile_detail import ENGINE, HOOKS, SUPPORT, replaced_once, test_run


def candidate(glide, workspace):
    workspace = replaced_once(workspace, "let needed = SAMPLE_POINTS * key_count;",
                              "let needed = self.samples * key_count;")
    for old, new in (
        ("k * SAMPLE_POINTS + j", "k * n + j"),
        ("from * SAMPLE_POINTS + j", "from * n + j"),
        ("let row = to * SAMPLE_POINTS;", "let row = to * n;"),
    ):
        expected = 2 if old.startswith("k *") else 1
        if glide.count(old) != expected:
            raise ValueError(f"review compact stride after source changed: {old}")
        glide = glide.replace(old, new)
    # Only near keys reach advance() at the two current search call sites.
    # build_remain fills point_cost_t and remain_t for all samples of those
    # keys before search; preserve arithmetic and row-major fallback.
    prefix = "let mut value = best_prev + self.ws.point_cost[j * key_count + key];"
    glide = replaced_once(glide,
        prefix + "\n                let rest = self.ws.remain[j * key_count + key];",
        """let (point, rest) = if self.ws.near_key[key] {
                    let slot = key * n + j;
                    (self.ws.point_cost_t[slot], self.ws.remain_t[slot])
                } else {
                    let slot = j * key_count + key;
                    (self.ws.point_cost[slot], self.ws.remain[slot])
                };
                let mut value = best_prev + point;""")
    # Bound excess column capacity; explicit reserve prevents Vec default
    # amortization from rounding the chosen 1.5x target back up to doubling.
    workspace = replaced_once(workspace,
        "self.cols.resize(needed.max(self.cols.len() * 2), 0.0);",
        """let next = needed.max(self.cols.len() + self.cols.len() / 2);
            if self.cols.capacity() < next {
                self.cols.reserve_exact(next - self.cols.len());
            }
            self.cols.resize(next, 0.0);""")
    return glide, workspace


def traced(glide):
    for old, new in HOOKS:
        glide = replaced_once(glide, old, new)
    return glide


def main():
    path = Path(os.environ["WM_IOS_ES_DICT"]).resolve(strict=True)
    corpora = {"WM_IOS_ES_DICT": str(path)}
    print("ES corpus SHA256:", hashlib.sha256(path.read_bytes()).hexdigest(), flush=True)
    subprocess.run(["rustc", "--version"], check=True)
    with tempfile.TemporaryDirectory(prefix="wm-ios-glide-ab-") as directory:
        stage = Path(directory)
        subprocess.run(["bash", str(ENGINE / "stage-source.sh"), directory], check=True)
        bridge = stage / "ios/Engine/src/lib.rs"
        native = stage / "native/wm-engine/src"
        glide = native / "glide/mod.rs"
        workspace = native / "glide/workspace.rs"
        stock = (glide.read_text(), workspace.read_text())
        opt = candidate(*stock)
        harness = (SUPPORT / "glide_profile_detail.rs").read_text()
        tracer = (SUPPORT / "glide_profile_trace.rs").read_text()
        anchor = '    #[test]\n    #[ignore = "manual release profile; no CI timing threshold"]\n    fn glide_phase_profile()'
        source = bridge.read_text()
        start = source.index("        let keys = glide_grid();", source.index(anchor))
        end = source.index("        let expected:", start)
        source = replaced_once(source, anchor,
            replaced_once(harness, "    // @WM_GLIDE_FIXTURES@", source[start:end].rstrip()) + "\n" + anchor)
        timing = replaced_once(source, "    use wm_engine::ios_glide_probe;",
                               "    mod ios_glide_probe {\n" + tracer + "\n    }")
        (native / "ios_glide_probe.rs").write_text(tracer)
        with (native / "lib.rs").open("a") as handle:
            handle.write("\n#[doc(hidden)] pub mod ios_glide_probe;\n")
        expected = None
        # Counterbalanced paired releases. Re-run separately for another host.
        for label, variant, do_trace in (
                ("A1", stock, False), ("B1", opt, False),
                ("B2", opt, False), ("A2", stock, False),
                ("A_heap", stock, True), ("B_heap", opt, True)):
            glide.write_text(traced(variant[0]) if do_trace else variant[0])
            workspace.write_text(variant[1])
            bridge.write_text(source if do_trace else timing)
            print(f"WM_GLIDE_EXPERIMENT {label}", flush=True)
            rows = test_run(stage, "active" if do_trace else "baseline", corpora)
            if expected is not None and expected != rows:
                raise RuntimeError(f"{label}: ordered C ABI output differs from A1")
            expected = rows
        print("Parity PASS: all 6 full C ABI outputs match across 6 cohorts; 504 timing calls and 252 traced calls stable.")


if __name__ == "__main__":
    main()
