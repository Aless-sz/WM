#!/usr/bin/env python3
"""One-factor iOS glide benchmark. All Rust mutations are disposable."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

from glide_profile_detail import ENGINE, SUPPORT, replaced_once
from glide_experiment import candidate

CASES = 14
SAMPLES = 21
FACTORS = ("stock", "compact", "dp", "reserve")


def variant(glide, work, factor):
    if factor == "stock":
        return glide, work
    if factor == "compact":
        # Take compact strides and allocation only; restore the original DP expression.
        new_glide, _ = candidate(glide, work)
        block_start = new_glide.index("let (point, rest) = if self.ws.near_key[key]")
        block_end = new_glide.index("let mut value = best_prev + point;", block_start)
        end = block_end + len("let mut value = best_prev + point;")
        original = (
            "let mut value = best_prev + self.ws.point_cost[j * key_count + key];\n"
            "                let rest = self.ws.remain[j * key_count + key];"
        )
        new_glide = new_glide[:block_start] + original + new_glide[end:]
        return new_glide, replaced_once(work, "let needed = SAMPLE_POINTS * key_count;",
                                         "let needed = self.samples * key_count;")
    if factor == "dp":
        # Reuse stock's SAMPLE_POINTS stride/capacity and guarded near-key table.
        return replaced_once(glide,
            "let mut value = best_prev + self.ws.point_cost[j * key_count + key];\n"
            "                let rest = self.ws.remain[j * key_count + key];",
            """let (point, rest) = if self.ws.near_key[key] {
                    let slot = key * SAMPLE_POINTS + j;
                    (self.ws.point_cost_t[slot], self.ws.remain_t[slot])
                } else {
                    let slot = j * key_count + key;
                    (self.ws.point_cost[slot], self.ws.remain[slot])
                };
                let mut value = best_prev + point;"""), work
    if factor == "reserve":
        return glide, replaced_once(work,
            "self.cols.resize(needed.max(self.cols.len() * 2), 0.0);",
            """let next = needed.max(self.cols.len() + self.cols.len() / 2);
            if self.cols.capacity() < next {
                self.cols.reserve_exact(next - self.cols.len());
            }
            self.cols.resize(next, 0.0);""")
    raise ValueError(factor)


EXTENDED = r"""
        let mut paths = paths;
        for word in ["sí", "extraordinariamente", "lluvia", "perro", "acción", "rápidamente"] {
            paths.push(glide_stroke(&keys, word));
        }
        let mut bounding = glide_stroke(&keys, "mañana");
        bounding.resize(GLIDE_MAX_POINTS, *bounding.last().unwrap());
        bounding.last_mut().unwrap().t_ms = GLIDE_MAX_MS;
        paths.push(bounding);
        let mut zigzag = glide_stroke(&keys, "pingüino");
        for (i, p) in zigzag.iter_mut().enumerate() {
            p.x += if i % 2 == 0 { 9.0 } else { -9.0 };
            p.y += ((i % 7) as f32 - 3.0) * 2.0;
            p.t_ms += (i % 3) as u32 * 3;
        }
        paths.push(zigzag);
        assert_eq!(paths.len(), 14);
        let mut gate = paths[12].clone();
        let mut output = [0xa7; 512];
        let norm = unsafe { wm_ios_es_glide(gate.as_ptr(), gate.len(), keys.as_ptr(), keys.len(),
                                             40.0, 1, output.as_mut_ptr(), 512) };
        assert!((1..=512).contains(&norm));
        let previous = output;
        let tiny = unsafe { wm_ios_es_glide(paths[0].as_ptr(), paths[0].len(), keys.as_ptr(), keys.len(),
                                             40.0, 3, output.as_mut_ptr(), 0) };
        assert_eq!(tiny, NO_SPACE);
        assert_eq!(output, previous);
        let denied = |data: &[WmIosGlidePoint], width: f32, limit: usize| {
            let mut sentinel = [0xa7; 512];
            let result = unsafe { wm_ios_es_glide(data.as_ptr(), data.len(), keys.as_ptr(), keys.len(),
                                                   width, limit, sentinel.as_mut_ptr(), sentinel.len()) };
            assert_eq!(result, INVALID);
            assert_eq!(sentinel, [0xa7; 512]);
        };
        denied(&gate, 40.0, 0);
        denied(&gate, 40.0, 4);
        denied(&gate, f32::NAN, 3);
        denied(&gate[0..2], 40.0, 3);
        gate.last_mut().unwrap().t_ms += 1;
        denied(&gate, 40.0, 3);
        gate.last_mut().unwrap().t_ms = GLIDE_MAX_MS;
        gate.push(*gate.last().unwrap());
        denied(&gate, 40.0, 3);
        gate.pop();
        gate[1].x = f32::INFINITY;
        denied(&gate, 40.0, 3);
        println!("WM_GLIDE_GATES 9");
"""


def harness(source):
    anchor = '    #[test]\n    #[ignore = "manual release profile; no CI timing threshold"]\n    fn glide_phase_profile()'
    start = source.index("        let keys = glide_grid();", source.index(anchor))
    end = source.index("        let expected:", start)
    definition = (SUPPORT / "glide_profile_detail.rs").read_text()
    trailer = (SUPPORT / "glide_profile_trace.rs").read_text()
    definition = replaced_once(definition, "    use wm_engine::ios_glide_probe;",
                              "    mod ios_glide_probe {\n" + trailer + "\n    }")
    definition = replaced_once(definition, "    // @WM_GLIDE_FIXTURES@", source[start:end].rstrip() + EXTENDED)
    definition = definition.replace("cases.len()", "paths.len()")
    definition = definition.replace("; 6];", f"; {CASES}];")
    definition = replaced_once(definition,
        "assert!((1..=out.len() as i32).contains(&len));",
        "assert!((0..=out.len() as i32).contains(&len));")
    # Compare return byte count and exact caller buffer without adding
    # allocator work to timing.
    definition = definition.replace('out[..*len as usize].iter()', 'len.to_le_bytes().iter().chain(out)')
    definition = replaced_once(definition, "        if !active {",
                              "        assert!(expected[..6].iter().all(|(_, len)| *len > 0));\n        if !active {")
    definition = replaced_once(definition, "assert!(trace.phases[3].calls > 0 && trace.phases[6].calls > 0 && trace.peak > 0);",
                              "assert!(trace.peak > 0 || expected[n].1 == 0);")
    return replaced_once(source, anchor, definition + "\n" + anchor)


def build(cwd, env, output):
    proc = subprocess.run(
        ["cargo", "test", "--release", "--locked", "--lib", "--no-run", "--message-format=json"],
        cwd=cwd, env=env, check=True, stdout=subprocess.PIPE, text=True,
    )
    binaries = [row["executable"] for line in proc.stdout.splitlines()
                if (row := json.loads(line)).get("executable") and row["target"]["name"] == "wm_ios_engine"]
    if len(binaries) != 1:
        raise RuntimeError("expected exactly one bridge test executable")
    shutil.copy2(binaries[0], output)


def measure(executable, env, label, trace):
    proc = subprocess.run(
        [str(executable), "--exact", "tests::ios_probe_detailed_profile", "--ignored",
         "--test-threads=1", "--nocapture"],
        env={**env, "WM_GLIDE_PROFILE": "active" if trace else "baseline"},
        check=True, stdout=subprocess.PIPE, text=True,
    )
    rows = re.findall(r"(?m)^WM_GLIDE_PARITY (\d+) ([0-9a-f]+)$", proc.stdout)
    if len(rows) != CASES or [int(i) for i, _ in rows] != list(range(CASES)):
        raise RuntimeError(f"{label}: incomplete ABI output")
    if "WM_GLIDE_GATES 9" not in proc.stdout:
        raise RuntimeError(f"{label}: missing ABI guards")
    print(f"WM_GLIDE_FACTOR {label} exact_digest=" +
          hashlib.sha256(b"".join(bytes.fromhex(data) for _, data in rows)).hexdigest(), flush=True)
    for line in proc.stdout.splitlines():
        if line.startswith("WM_GLIDE_METRIC ") and (not trace or " samples=" in line):
            print(line)
    return rows


def main():
    path = Path(os.environ["WM_IOS_ES_DICT"]).resolve(strict=True)
    env = {**os.environ, "WM_IOS_ES_DICT": str(path)}
    print("ES corpus SHA256:", hashlib.sha256(path.read_bytes()).hexdigest(), flush=True)
    subprocess.run(["rustc", "--version"], check=True)
    with tempfile.TemporaryDirectory(prefix="wm-glide-one-factor-") as directory:
        stage = Path(directory)
        subprocess.run(["bash", str(ENGINE / "stage-source.sh"), directory], check=True)
        working = stage / "ios/Engine"
        native = stage / "native/wm-engine/src/glide"
        glide, work = native / "mod.rs", native / "workspace.rs"
        stock = glide.read_text(), work.read_text()
        bridge = working / "src/lib.rs"
        bridge.write_text(harness(bridge.read_text()))
        for factor in FACTORS:
            left, right = variant(*stock, factor)
            glide.write_text(left)
            work.write_text(right)
            build(working, env, stage / factor)
        expected = None
        order = FACTORS + tuple(reversed(FACTORS))
        for idx, factor in enumerate(order):
            rows = measure(stage / factor, env, f"{factor}-timing-{idx + 1}", False)
            if expected is not None and expected != rows:
                raise RuntimeError(factor + ": C ABI output mismatch")
            expected = rows
        for factor in FACTORS:
            if measure(stage / factor, env, f"{factor}-heap", True) != expected:
                raise RuntimeError(factor + ": C ABI output mismatch under heap measurement")
        print(f"Parity PASS: {CASES} outputs, {len(order) * CASES * SAMPLES} timed, "
              f"{len(FACTORS) * CASES * SAMPLES} traced; 9 boundary gates per cohort.")


if __name__ == "__main__":
    main()
