#!/usr/bin/env python3
"""Profile only a disposable copy of the iOS bridge and its Rust dependency."""
import hashlib
import os
from pathlib import Path
import re
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ENGINE = HERE.parent
SUPPORT = HERE / "glide_profile_support"

# IDs and labels in glide_profile_detail.rs must match. All hooks are in this
# disposable copy only and each source anchor must be unique.
HOOKS = (
    ("        if keys.key_count() == 0 || sources.is_empty() || limit == 0 {\n            return None;\n        }\n"
     "        if !self.resample(path, key_width) {\n            return None;\n        }\n        self.ws.prepare_keys",
     "        if keys.key_count() == 0 || sources.is_empty() || limit == 0 {\n            return None;\n        }\n"
     "        if !crate::ios_glide_probe::time(1, || self.resample(path, key_width)) {\n"
     "            return None;\n        }\n        let costs = crate::ios_glide_probe::Guard::new(2);\n"
     "        self.ws.prepare_keys"),
    ("        self.ws.max_states = self.tuning.max_states.clamp",
     "        drop(costs);\n        self.ws.max_states = self.tuning.max_states.clamp"),
    ("            floor = self.search_one(src, keys, k, &mut results, floor, ahead.as_mut(), &mut budget);",
     "            floor = crate::ios_glide_probe::time(3, || "
     "self.search_one(src, keys, k, &mut results, floor, ahead.as_mut(), &mut budget));"),
    ("            walker.children_into(node, &mut children);",
     "            crate::ios_glide_probe::time(4, || walker.children_into(node, &mut children));"),
    ("                let subtree = walker.max_subtree(child);",
     "                let subtree = crate::ios_glide_probe::time(5, || walker.max_subtree(child));"),
    ("    fn advance(&mut self, prev: Option<usize>, key: usize, prev_key: i32, keys: &KeyMap, keep: Option<Keep>) -> f32 {",
     "    fn advance(&mut self, prev: Option<usize>, key: usize, prev_key: i32, keys: &KeyMap, keep: Option<Keep>) -> f32 {\n"
     "        let _probe = crate::ios_glide_probe::Guard::new(6);"),
    ("                        let word = self.ws.materialize(s);",
     "                        let _probe = crate::ios_glide_probe::Guard::new(7);\n"
     "                        let word = self.ws.materialize(s);"),
    ("        let mut read: Vec<Candidate> = results.into_values().collect();\n        sort::by(&mut read, by_score);",
     "        let _probe = crate::ios_glide_probe::Guard::new(8);\n"
     "        let mut read: Vec<Candidate> = results.into_values().collect();\n        sort::by(&mut read, by_score);"),
    ("        let Ranked { read, guesses, look_ahead, limit } = ranked;",
     "        let _probe = crate::ios_glide_probe::Guard::new(9);\n"
     "        let Ranked { read, guesses, look_ahead, limit } = ranked;"),
)


def replaced_once(source, old, new):
    if source.count(old) != 1:
        raise ValueError(f"review probe after source change: {old!r}")
    return source.replace(old, new)


def test_run(stage, profile, extra_env):
    env = dict(os.environ, **extra_env, WM_GLIDE_PROFILE=profile)
    result = subprocess.run(
        ["cargo", "test", "--release", "--locked", "--lib",
         "tests::ios_probe_detailed_profile", "--", "--exact", "--ignored",
         "--nocapture", "--test-threads=1"],
        cwd=stage / "ios/Engine", env=env, stdout=subprocess.PIPE, text=True,
    )
    if result.returncode:
        print(result.stdout, end="")
        result.check_returncode()
    rows = re.findall(r"(?m)^WM_GLIDE_PARITY ([0-9]+) ([0-9a-f]+)$", result.stdout)
    if len(rows) != 6 or [int(n) for n, _ in rows] != list(range(6)):
        raise RuntimeError("missing exact parity output from six synthetic cases")
    for line in result.stdout.splitlines():
        if line.startswith("WM_GLIDE_METRIC "):
            print(line)
    return rows


def main():
    corpora = {}
    for locale in ("ES", "EN", "FR"):
        var = f"WM_IOS_{locale}_DICT"
        if value := os.environ.get(var):
            corpora[var] = str(Path(value).resolve(strict=True))
    if "WM_IOS_ES_DICT" not in corpora:
        raise SystemExit("Use prepare-es.sh and export WM_IOS_ES_DICT before profiling")
    print("ES corpus SHA256:", hashlib.sha256(Path(corpora["WM_IOS_ES_DICT"]).read_bytes()).hexdigest(), flush=True)
    subprocess.run(["rustc", "--version"], check=True)
    with tempfile.TemporaryDirectory(prefix="wm-ios-glide-detail-") as directory:
        stage = Path(directory)
        subprocess.run(["bash", str(ENGINE / "stage-source.sh"), directory], check=True)
        bridge = stage / "ios/Engine/src/lib.rs"
        native = stage / "native/wm-engine/src"
        glide = native / "glide/mod.rs"
        original = glide.read_text()
        instrumented = original
        for old, new in HOOKS:
            instrumented = replaced_once(instrumented, old, new)
        harness = (SUPPORT / "glide_profile_detail.rs").read_text()
        fixture_anchor = "    #[test]\n    #[ignore = \"manual release profile; no CI timing threshold\"]\n    fn glide_phase_profile()"
        # Reuse the original six fixtures, including the uneven swipe, and
        # insert the independent harness inside the bridge's unit test module.
        bridge_source = bridge.read_text()
        start = bridge_source.index("        let keys = glide_grid();", bridge_source.index(fixture_anchor))
        end = bridge_source.index("        let expected:", start)
        bridge_source = replaced_once(bridge_source, fixture_anchor,
                                      replaced_once(harness, "    // @WM_GLIDE_FIXTURES@", bridge_source[start:end].rstrip()) + "\n" + fixture_anchor)
        tracer = (SUPPORT / "glide_profile_trace.rs").read_text()
        # Inline the same tracer in the baseline test module to avoid Rust's
        # nested inline-module path resolution; no native code is instrumented.
        local_trace = "    mod ios_glide_probe {\n" + tracer + "\n    }"
        baseline_bridge = replaced_once(bridge_source, "    use wm_engine::ios_glide_probe;", local_trace)
        bridge.write_text(baseline_bridge)
        baseline = test_run(stage, "baseline", corpora)

        (native / "ios_glide_probe.rs").write_text(tracer)
        lib = native / "lib.rs"
        with lib.open("a") as handle:
            handle.write("\n#[doc(hidden)] pub mod ios_glide_probe;\n")
        glide.write_text(instrumented)
        bridge.write_text(bridge_source)
        measured = test_run(stage, "active", corpora)
        if baseline != measured:
            raise RuntimeError("instrumented output differs from original decoder")
        print("Parity PASS: 6 full C ABI outputs against unmodified shared decoder; 126 traced calls matched")


if __name__ == "__main__":
    main()
