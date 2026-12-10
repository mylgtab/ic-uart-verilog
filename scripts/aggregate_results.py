"""Regenerate the paper tables from the raw result files.

Writes docs/paper/tables.md with:
  - Table 2  frame error rate (link model)
  - Table 3  mode selection / expected samples
  - Table 4  sampling activity

The RTL noise table (Table 5) is produced by sim/tb_fer.v; see docs/reproduce.md.
"""

from __future__ import annotations

import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read_csv(name: str) -> list[dict]:
    with (ROOT / "results" / name).open(encoding="utf-8") as f:
        return list(csv.DictReader(f))


def main() -> int:
    ber = read_csv("ber_sweep.csv")
    modes = read_csv("mode_dist.csv")
    out = ["# Tables generated from results/\n"]

    out.append("## Frame error rate at 5% clock mismatch (2000 frames per point)\n")
    out.append("| noise | 1x | 4x | 16x | adaptive | avg samples |")
    out.append("|---|---:|---:|---:|---:|---:|")
    for noise in ("0.0", "0.02", "0.05", "0.1"):
        d = {r["mode"]: r for r in ber if r["jitter"] == "0.05" and r["p_noise"] == noise}
        out.append(f"| {noise} | {d['os1']['frame_error_rate']} | {d['os4']['frame_error_rate']} | "
                   f"{d['os16']['frame_error_rate']} | {d['adaptive']['frame_error_rate']} | "
                   f"{d['adaptive']['avg_samples']} |")

    out.append("\n## Mode selection probability\n")
    out.append("| noise | mode 1x | mode 4x | mode 16x | expected samples |")
    out.append("|---|---:|---:|---:|---:|")
    for r in modes:
        out.append(f"| {r['p_noise']} | {r['mode_1x']} | {r['mode_4x']} | {r['mode_16x']} | "
                   f"{r['expected_samples']} |")

    out.append("\n## Sampling activity relative to 16x\n")
    out.append("| noise | avg samples/bit | activity vs 16x |")
    out.append("|---|---:|---:|")
    for r in modes:
        v = float(r["expected_samples"])
        out.append(f"| {r['p_noise']} | {v:.2f} | {v / 16 * 100:.1f}% |")

    path = ROOT / "docs" / "paper" / "tables.md"
    path.write_text("\n".join(out) + "\n", encoding="utf-8")
    print("wrote", path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
