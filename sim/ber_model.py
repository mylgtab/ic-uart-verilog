"""Monte-Carlo model of an 8N1 UART link.

Compares three receivers under clock mismatch and sample noise:
  os1  : single sample at mid-bit
  os4  : 4 samples, majority vote
  os16 : 16 samples, majority vote

Usage:
  python sim/ber_model.py            # default sweep, writes results/ber_sweep.csv
"""

from __future__ import annotations

import csv
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FRAMES = 2000
BITS_PER_FRAME = 10  # start + 8 data + stop


def rx_bit(samples: list[int], mode: str) -> int:
    if mode == "os1":
        return samples[len(samples) // 2]
    ones = sum(samples)
    return 1 if ones * 2 >= len(samples) else 0


def choose_n(start_samples: list[int]) -> int:
    """Adaptive policy: pick 1/4/16 from how noisy the start bit looks.

    The receiver always takes 16 samples of the start bit first; the fraction of
    minority samples estimates the channel noise. Clean -> 1x, moderate -> 4x,
    noisy -> 16x.
    """
    ones = sum(start_samples)
    minority = min(ones, len(start_samples) - ones) / len(start_samples)
    if minority <= 0.05:
        return 1
    if minority <= 0.20:
        return 4
    return 16


def frame_error(rng: random.Random, mode: str, jitter: float, p_noise: float) -> tuple[bool, int]:
    n = {"os1": 1, "os4": 4, "os16": 16, "adaptive": 16}[mode]
    # transmitter sends a random byte; receiver samples n points around each bit centre
    payload = [rng.getrandbits(1) for _ in range(8)]
    bits = [0] + payload + [1]           # start (0), data, stop (1)

    # estimate the channel from the start bit when the mode is adaptive
    n_used = n
    if mode == "adaptive":
        centre = 0.5
        start_samples = []
        for k in range(16):
            t = centre + (k - 7.5) * (1.0 / 32.0)
            bit_pos = min(max(int(t // 1), 0), BITS_PER_FRAME - 1)
            value = bits[bit_pos]
            if rng.random() < p_noise:
                value ^= 1
            start_samples.append(value)
        n_used = choose_n(start_samples)

    # clock mismatch accumulates: sample instant drifts by jitter per bit
    for idx, expected in enumerate(bits):
        centre = idx + 0.5 + jitter * idx
        samples = []
        for k in range(n):
            t = centre + (k - (n - 1) / 2) * (1.0 / (n * 2))
            # samples falling outside [0, 10) or outside the bit window read the neighbour bit
            bit_pos = min(max(int(t // 1), 0), BITS_PER_FRAME - 1)
            value = bits[bit_pos]
            if rng.random() < p_noise:
                value ^= 1
            samples.append(value)
        got = rx_bit(samples, mode)
        if got != expected:
            return True, n_used
    return False, n_used


def main() -> int:
    out = ROOT / "results"
    out.mkdir(exist_ok=True)
    rows = []
    rng = random.Random(2027)
    for jitter in (0.0, 0.01, 0.02, 0.03, 0.05):
        for p_noise in (0.0, 0.02, 0.05, 0.10):
            for mode in ("os1", "os4", "os16", "adaptive"):
                errs = 0
                n_sum = 0
                for _ in range(FRAMES):
                    failed, n_used = frame_error(rng, mode, jitter, p_noise)
                    errs += int(failed)
                    n_sum += n_used
                ber = errs / FRAMES
                avg_n = n_sum / FRAMES
                rows.append({"jitter": jitter, "p_noise": p_noise, "mode": mode,
                             "frame_error_rate": round(ber, 5), "avg_samples": round(avg_n, 2)})
                print(f"jitter={jitter:.2f} noise={p_noise:.2f} {mode:8s} FER={ber:.4f} avg_n={avg_n:.1f}")
    path = out / "ber_sweep.csv"
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=rows[0].keys())
        w.writeheader()
        w.writerows(rows)
    print("saved", path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
