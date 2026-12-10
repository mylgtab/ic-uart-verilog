"""Render results/fig_ber.png, fig_mode.png and fig_wave.png from the CSVs.

Requirements: Pillow (pip install pillow). Arial is used for labels.
"""

from __future__ import annotations

import csv
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FONT = "C:/Windows/Fonts/arial.ttf"


def font(size: int):
    try:
        return ImageFont.truetype(FONT, size)
    except OSError:
        return ImageFont.load_default()


def ber_figure() -> None:
    rows = list(csv.DictReader((ROOT / "results" / "ber_sweep.csv").open(encoding="utf-8")))
    noises = ["0.0", "0.02", "0.05", "0.1"]
    jitter = "0.05"
    W, H, ML, MR, MT, MB = 1600, 1000, 180, 60, 80, 140
    pw, ph = W - ML - MR, H - MT - MB
    big, small = font(30), font(22)

    def y_of(v: float) -> float:
        if v <= 0:
            v = 1e-5
        return MT + ph * (1 - ((math.log10(v) + 4) / 4))

    img = Image.new("RGB", (W, H), "white")
    d = ImageDraw.Draw(img)
    for dec in range(-4, 1):
        y = MT + ph * (1 - (dec + 4) / 4)
        d.line([(ML, y), (ML + pw, y)], fill=(226, 232, 240), width=2)
        d.text((ML - 90, y - 12), f"1e{dec}", fill=(60, 60, 60), font=small)
    for i, n in enumerate(noises):
        x = ML + pw * (i + 0.5) / len(noises)
        d.text((x - 20, MT + ph + 14), n, fill=(60, 60, 60), font=small)
    d.text((ML + pw / 2 - 120, H - 70), "sample noise probability", fill=(30, 30, 30), font=big)
    d.text((ML, MT - 46), "frame error rate (log scale)", fill=(30, 30, 30), font=big)

    modes = [("os1", (197, 48, 48), "1x"), ("os4", (221, 138, 30), "4x"),
             ("os16", (43, 108, 176), "16x"), ("adaptive", (47, 133, 90), "adaptive")]
    for idx, (mode, colour, label) in enumerate(modes):
        pts = []
        for i, n in enumerate(noises):
            r = {row["mode"]: row for row in rows if row["jitter"] == jitter and row["p_noise"] == n}[mode]
            pts.append((ML + pw * (i + 0.5) / len(noises), y_of(float(r["frame_error_rate"]))))
        d.line(pts, fill=colour, width=5)
        for x, y in pts:
            d.ellipse([x - 8, y - 8, x + 8, y + 8], fill=colour)
        lx, ly = ML + 40, MT + 16 + idx * 40
        d.line([(lx, ly), (lx + 56, ly)], fill=colour, width=5)
        d.text((lx + 70, ly - 16), label, fill=(40, 40, 40), font=small)
    img.save(ROOT / "results" / "fig_ber.png")


def mode_figure() -> None:
    rows = list(csv.DictReader((ROOT / "results" / "mode_dist.csv").open(encoding="utf-8")))
    W, H, ML, MR, MT, MB = 1400, 900, 160, 40, 60, 140
    pw, ph = W - ML - MR, H - MT - MB
    big, small = font(30), font(22)
    img = Image.new("RGB", (W, H), "white")
    d = ImageDraw.Draw(img)
    colours = {"mode_1x": (43, 108, 176), "mode_4x": (221, 138, 30), "mode_16x": (47, 133, 90)}
    labels = [("mode_1x", "1x"), ("mode_4x", "4x"), ("mode_16x", "16x")]
    n = len(rows)
    bw = pw / n * 0.5
    for i, r in enumerate(rows):
        x = ML + pw * (i + 0.5) / n - bw / 2
        y = MT + ph
        for key, _ in reversed(labels):
            h = float(r[key]) * ph
            y -= h
            d.rectangle([x, y, x + bw, y + h], fill=colours[key])
        d.text((x + bw / 2 - 18, MT + ph + 14), r["p_noise"], fill=(60, 60, 60), font=small)
    d.text((ML + pw / 2 - 120, H - 70), "sample noise probability", fill=(30, 30, 30), font=big)
    d.text((ML, MT - 30), "fraction of frames", fill=(30, 30, 30), font=big)
    for idx, (key, label) in enumerate(labels):
        lx, ly = ML + 20 + idx * 120, MT - 30
        d.rectangle([lx, ly, lx + 28, ly + 20], fill=colours[key])
        d.text((lx + 38, ly - 4), label, fill=(40, 40, 40), font=small)
    img.save(ROOT / "results" / "fig_mode.png")


def wave_figure() -> None:
    rows = list(csv.DictReader((ROOT / "results" / "trace.csv").open(encoding="utf-8")))[:700]
    if not rows:
        return
    big, small = font(22), font(18)
    W, H, ML, MR, MT, MB = 1700, 900, 200, 40, 60, 110
    pw, ph = W - ML - MR, H - MT - MB
    n = len(rows)

    def x_of(i: int) -> float:
        return ML + pw * i / max(1, n - 1)

    img = Image.new("RGB", (W, H), "white")
    d = ImageDraw.Draw(img)
    lanes = [("tx line", "tx", (43, 108, 176)), ("rx state", "state", (221, 138, 30)),
             ("mode", "mode", (47, 133, 90)), ("rx_valid", "rx_valid", (197, 48, 48))]
    lane_h = ph // len(lanes)
    for b in range(10):
        x = x_of(b * 64)
        d.line([(x, MT - 10), (x, MT + ph)], fill=(230, 230, 230), width=2)
    for li, (label, key, colour) in enumerate(lanes):
        y0 = MT + li * lane_h + 20
        y1 = MT + (li + 1) * lane_h - 20
        d.text((20, (y0 + y1) // 2 - 12), label, fill=(40, 40, 40), font=big)
        prev = None
        for i, r in enumerate(rows):
            v = int(r[key])
            hi = {"tx": 1, "state": 5, "mode": 2, "rx_valid": 1}[key]
            y = y1 - (v / hi) * (y1 - y0)
            x = x_of(i)
            if prev is not None:
                d.line([(x_prev, y_prev), (x, y_prev)], fill=colour, width=3)
                d.line([(x, y_prev), (x, y)], fill=colour, width=3)
            prev, x_prev, y_prev = v, x, y
    img.save(ROOT / "results" / "fig_wave.png")


if __name__ == "__main__":
    ber_figure()
    mode_figure()
    wave_figure()
    print("figures written to results/")
