#!/usr/bin/env python3
"""A kábel-textúralapból (15 vízszintes kábel) csempézhető csíkokat vág.

Minden kábelnél megkeresi az ismétlődés hosszát (autokorreláció), kivág
egy-két periódust, és a varratot áttűnéssel elsimítja.
Használat: python3 tools/cut_cables.py forras.jpg textures/
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

N = 15
FIRST_Y, STEP = 71.0, 63.15
HALF = 17            # a cső fél magassága a lapon (px)
X0, X1 = 150, 875    # a két végcsatlakozó közötti rész
OUT_H = 32


def period(strip):
    prof = strip.mean(axis=0)               # oszloponkénti átlagszín
    prof = prof - prof.mean(axis=0)
    best, best_p = -1e9, None
    for p in range(90, 420):
        a, b = prof[:-p], prof[p:]
        c = (a * b).sum() / (np.sqrt((a * a).sum() * (b * b).sum()) + 1e-9)
        if c > best + 0.02:                  # a legkisebb jó periódus nyer
            best, best_p = c, p
    return best_p, best


def main(src, out_dir):
    im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
    out = Path(out_dir); out.mkdir(parents=True, exist_ok=True)
    info = []
    for i in range(N):
        cy = int(round(FIRST_Y + i * STEP))
        strip = im[cy - HALF:cy + HALF, X0:X1]
        p, c = period(strip)
        if c < 0.55:                         # nincs tiszta ismétlődés: hosszabb darab + áttűnés
            p = 360
        # legalább 180 px hosszú legyen a csempe
        reps = max(1, int(np.ceil(180 / p)))
        L = p * reps
        start = (strip.shape[1] - L) // 2
        tile = strip[:, start:start + L].copy()
        # varrat elsimítása: a csempe vége fokozatosan átmegy a következő képkockába
        fade = min(24, L // 6)
        nxt = strip[:, start + L:start + L + fade] if start + L + fade <= strip.shape[1] else tile[:, :fade]
        w = np.linspace(0, 1, fade)[None, :, None]
        tile[:, :fade] = tile[:, :fade] * w + nxt * (1 - w) if nxt.shape[1] == fade else tile[:, :fade]
        img = Image.fromarray(np.clip(tile, 0, 255).astype(np.uint8)).resize(
            (int(L * OUT_H / (2 * HALF)), OUT_H), Image.LANCZOS)
        name = f"cable_{i + 1:02d}.png"
        img.save(out / name)
        col = np.asarray(img).reshape(-1, 3).astype(float)
        bright = col[col.sum(axis=1) > np.percentile(col.sum(axis=1), 80)].mean(axis=0)
        hexc = "#%02X%02X%02X" % tuple(int(v) for v in bright)
        info.append((name, p, round(c, 2), hexc))
        print(name, "periódus", p, "korr", round(c, 2), "szín", hexc, "méret", img.size)
    return info


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
