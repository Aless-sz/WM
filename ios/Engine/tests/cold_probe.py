#!/usr/bin/env python3
"""Run one Linux C-ABI cold operation per fresh process (alternated order)."""

import argparse
from pathlib import Path
import statistics
import subprocess

LABELS = ("prefix-es", "prefix-en", "prefix-fr", "correction-es", "glide-es-hola", "idle",
          "glide-es-mañana", "glide-es-año", "glide-es-café", "glide-es-pingüino",
          "glide-es-mañana-uneven")


def summarize(values):
    values = sorted(values)
    n = len(values) - 1
    return "/".join(str(x) for x in (values[0], values[n // 10], statistics.median(values),
                                     values[(n * 9 + 9) // 10], values[-1]))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("probe", type=Path)
    p.add_argument("--runs", default=21, type=int)
    args = p.parse_args()
    if not 3 <= args.runs <= 101:
        p.error("--runs must be between 3 and 101")

    samples = [[] for _ in LABELS]
    answers = {}
    for turn in range(args.runs):
        order = list(range(len(LABELS)))
        start = turn % len(order)
        order = order[start:] + order[:start]
        for case in order if turn % 2 == 0 else reversed(order):
            line = subprocess.check_output([str(args.probe.resolve()), str(case)], text=True)
            first, warm, first_peak, warm_peak, hex_text = line.rstrip("\n").split(",")
            result = bytes.fromhex(hex_text)
            if answers.setdefault(case, result) != result:
                raise RuntimeError(f"non-deterministic byte output for {LABELS[case]}")
            samples[case].append(tuple(map(int, (first, warm, first_peak, warm_peak))))

    print(f"n={args.runs} fresh processes per case; values min/p10/median/p90/max")
    for name, rows in zip(LABELS, samples):
        columns = list(map(summarize, zip(*rows)))
        print(f"{name}: first_ns={columns[0]} warm_median_ns={columns[1]} "
              f"first_peak_KiB={columns[2]} warm_peak_KiB={columns[3]}")


if __name__ == "__main__":
    main()
