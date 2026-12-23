"""The Alps around the valley: a ring of high ground from 0.7 to 7 km out, for the eye only.

Writes game/assets/land/peaks.bin (1024 x 1024 float32, 16 m a sample, centred on the valley).
"""
import math
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parent.parent / "game" / "assets" / "land"
N, M = 1024, 16.0
rng = np.random.default_rng(1648)


def value(X, Z, cell, seed):
    """Value noise with its slope."""
    g = np.random.default_rng(seed).random((256, 256))
    u, v = X / cell + 400, Z / cell + 400
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    f, k = u - i, v - j
    a, b = f * f * f * (f * (f * 6 - 15) + 10), k * k * k * (k * (k * 6 - 15) + 10)
    da, db = 30 * f * f * (f * (f - 2) + 1), 30 * k * k * (k * (k - 2) + 1)
    p, q, r, s = (g[(j + y) % 256, (i + w) % 256] for y, w in ((0, 0), (0, 1), (1, 0), (1, 1)))
    return p + (q - p) * a + (r - p) * b + (p - q - r + s) * a * b, da * ((q - p) + (p - q - r + s) * b), db * ((r - p) + (p - q - r + s) * a)


def massif(X, Z, wide=2300.0):
    """Sharp crests between worn flanks: each finer layer fades where the ground is already steep."""
    wx, wz = (value(X, Z, wide * .65, s)[0] * wide * .3 for s in (1, 2))
    h, w, amp, cell = 0, 1.0, 1.0, wide
    sx = sz = 0
    for o in range(7):
        c, s = np.cos(o * .63), np.sin(o * .63)
        n, dx, dz = value((X + wx) * c - (Z + wz) * s, (X + wx) * s + (Z + wz) * c, cell, 10 + o)
        crest = 1 - np.abs(n * 2 - 1)
        d = -np.sign(n * 2 - 1) * 2
        sx, sz = sx + d * dx * amp * .55, sz + d * dz * amp * .55
        h = h + crest ** 1.5 * amp * w / (1 + (sx ** 2 + sz ** 2) * .22)
        w = np.clip(crest * 1.7, .15, 1)
        amp, cell = amp * .47, cell * .48
    return h


def flow(h, rounds=110):
    """Water gathers downhill and cuts gullies that branch towards the crests; loose ground settles between them."""
    near = ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1))
    water = np.ones_like(h)
    for r in range(rounds):
        # The gullies are found on a softened surface, or every single sample would grow its own
        g = gaussian_filter(h, 1.3) + rng.random(h.shape) * .4
        best, where = np.zeros_like(h), np.zeros(h.shape, int)
        for q, (a, b) in enumerate(near):
            drop = (g - np.roll(g, (a, b), (0, 1))) / math.hypot(a, b)
            m = drop > best
            best, where = np.where(m, drop, best), np.where(m, q + 1, where)
        moved = sum(np.roll(np.where(where == q + 1, water, 0), (-a, -b), (0, 1)) for q, (a, b) in enumerate(near))
        water = water * .3 + (1 + moved * .985) * .7
        h = h - gaussian_filter(np.minimum(.030 * np.sqrt(np.minimum(water, 900)) * np.minimum(best, 18), 5), .7)
        h = h + (gaussian_filter(h, 1) - h) * .06
    return h


if __name__ == "__main__":
    x = (np.arange(N) - N / 2) * M
    X, Z = np.meshgrid(x, x)
    h = massif(X, Z)
    h = (h - h.min()) / (np.percentile(h, 99.7) - h.min())
    h = flow(h * 1500) * .66
    R = np.hypot(X, Z)
    t = np.clip((R - 800) / 2700, 0, 1)
    h = h * (.10 + .90 * t * t * (3 - 2 * t)) + 90 + 160 * t
    inner = np.clip((R - 640) / 200, 0, 1)
    h = h * inner - 60 * (1 - inner)
    h.astype("<f4").tofile(OUT / "peaks.bin")
    print("peaks", h.min(), h.max(), np.percentile(h[R > 1500], [10, 50, 90]))
    from PIL import Image
    gy, gx = np.gradient(h, M)
    l = np.clip((gx * .6 + gy * .4 + .6) / np.sqrt(1 + gx ** 2 + gy ** 2), 0, 1)
    Image.fromarray((l * 255).astype("uint8")).save(OUT.parents[2] / ".tools/tmp/peaks.png")
