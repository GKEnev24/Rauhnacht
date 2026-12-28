"""The clouds over what he has not seen of the map: game/assets/land/clouds.png, a picture that repeats.

Red is the light on them, green how high they stand. They are heaps of round heads: a few great ones, each with smaller ones on its
back, and smaller ones on those, melted into each other; then lit from the north-west with soft shade behind and between them.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = Path(__file__).resolve().parent.parent / "game/assets/land/clouds.png"
N = 2048
rng = np.random.default_rng(12)
soft = lambda a, s: gaussian_filter(a, s, mode="wrap")


def noise(cell):
    a = soft(rng.standard_normal((N, N)).astype("f4"), cell)
    return a / a.std()


def main():
    # Heads: where, how wide, how high their middle stands
    heads = []
    for _ in range(62):
        x, y, r = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(120, 260)
        heads.append((x, y, r, r * .15))
        for _ in range(26):
            a, d = rng.uniform(0, 6.28), r * np.sqrt(rng.uniform(.02, 1.1))
            q = r * rng.uniform(.22, .46)
            top = r * .15 + np.sqrt(max(r * r - d * d, 0)) * .82
            heads.append((x + np.cos(a) * d, y + np.sin(a) * d, q, top - q * .35))
            for _ in range(9):
                b, e = rng.uniform(0, 6.28), q * np.sqrt(rng.uniform(.05, 1.1))
                s = q * rng.uniform(.24, .46)
                heads.append((x + np.cos(a) * d + np.cos(b) * e, y + np.sin(a) * d + np.sin(b) * e, s, top - q * .35 + np.sqrt(max(q * q - e * e, 0)) * .85 - s * .3))
    h = np.zeros((N, N), "f4")
    for x, y, r, z in heads:
        n = int(r) + 1
        i, j = np.arange(int(y) - n, int(y) + n + 1), np.arange(int(x) - n, int(x) + n + 1)
        d = r * r - (i[:, None] - y) ** 2 - (j[None] - x) ** 2
        cut = np.ix_(i % N, j % N)
        h[cut] = np.maximum(h[cut], np.where(d > 0, z + np.sqrt(np.maximum(d, 0)), 0))
    h = np.maximum(h, 22 + 9 * noise(60))
    # Vapour has no edges: the outlines curl, and the clefts fill up
    yy, xx = np.mgrid[0:N, 0:N].astype("f4")
    dx, dy = (5.0 * noise(12) + 1.7 * noise(5) + .6 * noise(2.2) for _ in range(2))
    h = map_coordinates(h, [yy + dy, xx + dx], order=1, mode="grid-wrap")
    h = soft(h, 2) * .40 + soft(h, 5) * .35 + soft(h, 11) * .25 + .35 * noise(3) + 1.3 * noise(8)
    # Light from the upper left, half as high as it could be, that also comes through
    light = np.zeros_like(h)
    for s, w in ((1.2, .30), (3.5, .36), (10, .34)):
        g = soft(h, s)
        gy, gx = (np.roll(g, -1, k) - np.roll(g, 1, k) for k in (0, 1))
        nz = 1 / np.sqrt(1 + (gx * gx + gy * gy) / 4 * .55)
        light += w * np.clip((gx * .55 + gy * .50) / 2 * .74 * nz + .62 * nz, 0, 1.2)
    shade = np.zeros_like(h)
    for k in range(1, 26):
        d = k * 7
        shade = np.maximum(shade, np.roll(h, (int(d * .67), int(d * .74)), (0, 1)) - h - d * .62)
    shade = soft(np.clip(shade / 40, 0, 1), 6)
    cleft = sum(np.clip((soft(h, s) - h) / (s * .8), -.4, 1) for s in (8, 22, 60)) / 3
    v = light * (1 - .42 * shade) - .46 * cleft + .10 * (h - h.mean()) / h.std()
    lo, hi = np.percentile(v, (1, 99.3))
    v = np.clip((v - lo) / (hi - lo), 0, 1)
    high = np.clip(h / np.percentile(h, 99.5), 0, 1)
    Image.fromarray((np.stack([v, high, np.zeros_like(v)], -1) * 255 + .5).astype("u1")).save(OUT, optimize=True)
    print("clouds", OUT.stat().st_size, "bytes")


main()
