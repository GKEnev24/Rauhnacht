"""The gorge of the Veil: cut into the bank north-west of the lake of Kaltental, where the brook comes down in two falls.

Run once on fresh land, after make_land.py. Takes ground away and adds none; trees and stones that stood there go with it. The lie of the
gorge is written here and in game/scripts/world/falls.gd, which lets the water in: along the fall line t (metres, towards the lake) and
across it s. Reads and writes game/assets/land/: height.bin, trees.bin, rocks.bin.   python tools/make_falls.py [picture.jpg]
"""
import sys
from pathlib import Path

import numpy as np

LAND = Path(__file__).resolve().parent.parent / "game/assets/land"
N, HALF = 1537, 768
AT, WAY = np.array((232., -222.)), np.array((98., 242.)) / np.hypot(98, 242)
# Heights of the water: the basin half way down, the pool, the ice of the lake
BASIN, POOL, LAKE = 36.6, .7, 0.


def step(x, a, b):
    k = np.clip((x - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def noise(x, z, cell, seed):
    """Smooth random numbers from -1 to 1."""
    r = np.random.default_rng(seed).uniform(-1, 1, (64, 64))
    x, z = x / cell, z / cell
    i, j = np.floor(x).astype(int), np.floor(z).astype(int)
    f, g = x - i, z - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    q = lambda a, b: r[(j + b) % 64, (i + a) % 64]
    return (q(0, 0) * (1 - f) + q(1, 0) * f) * (1 - g) + (q(0, 1) * (1 - f) + q(1, 1) * f) * g


def bend(t):
    """How far the brook below the pool runs beside the fall line."""
    return 3.2 * np.sin((t - 20) * .16) * step(t, 20, 30)


def carve(h):
    z, x = np.mgrid[0:N, 0:N].astype(float) - HALF
    dx, dz = x - AT[0], z - AT[1]
    t, s = dx * WAY[0] + dz * WAY[1], dx * WAY[1] - dz * WAY[0]
    near = (np.abs(s) < 60) & (t > -75) & (t < 62)
    t, s, x, z, old = t[near], s[near], x[near], z[near], h[near]
    n1, n2, n3 = noise(x, z, 9., 1), noise(x, z, 3.7, 2), noise(x, z, 1.9, 3)
    rough = 2.0 * n1 + 1.1 * n2 + .5 * n3
    new = old.copy()

    def cut(floor, out, wall=4.2):
        """floor, and outside of it (out > 0: metres) a wall."""
        nonlocal new
        # A wall goes up in steps: a face, a ledge, a face
        up = np.maximum(out + rough * step(out, 0, 5) * .8, 0) * wall
        up += 1.6 * np.sin(up * .55 + 2 * n1) * step(up, 2, 6)
        new = np.minimum(new, floor + np.maximum(up, 0))

    back = 4.2 + 14 * step(np.abs(s), 13.5, 9.5)     # behind the water the rock stands upright
    # The brook above
    side = s - 2.4 * np.sin(t * .11 + 1.4) * step(t, -16, -34)
    cut(old - 1.25 * step(np.abs(side), 3.0, 1.1) * step(t, -72, -60), np.maximum(np.abs(side) - 3.0, t + 12.5), np.where(t > -12.5, 60., 9.))
    # The basin half way down
    d = np.hypot((t + 7.) / 6.0, s / 7.0)
    cut(BASIN - 1.0 * step(d, 1.05, .6) + .45 * step(d, .92, 1.1), np.maximum((d - 1) * 6.5, 0), np.where(t < -9, back, 4.2))
    # The notch over which it leaves the basin
    cut(np.full_like(t, BASIN - .35), np.maximum(np.abs(s) - 2.6, np.maximum(-3.5 - t, t + .2)), np.where(t > -.2, 60., 4.2))
    # The pool, its bank all round, and room behind the fall
    d = np.hypot((t - 11.5) / 9.0, s / 10.0) + .05 * n2
    bed = POOL - .25 - .85 * step(d, .95, .35) + .12 * n3
    floor = np.where(d < 1, bed, POOL + .10 + .32 * step(d, 1.0, 1.25) + .10 * n3)
    out = np.minimum(np.hypot((t - 11.) / 11.5, s / 13.5) * 12 - 12, np.maximum(np.abs(s) - 4.5, np.abs(t - 3.) - 3.2))
    cut(floor, np.maximum(out, 0), np.where(t < 4, back, 4.2))
    # And down to the lake
    k = step(t, 20, 52)
    level = POOL + (LAKE - POOL) * k
    q = np.abs(s - bend(t)) + .35 * n2
    floor = level + np.where(q < 2.2, -.12 - .38 * step(q, 2.2, .9), .10 + .35 * step(q, 2.2, 3.4) + .12 * n3) * 1.0
    floor = np.where(t > 50, np.minimum(floor, old), floor)
    cut(floor, np.maximum(np.maximum(np.abs(s) - (7.5 + 6 * step(t, 28, 46)), 18 - t), t - 57), 3.6)
    out = h.copy()
    out[near] = new
    return out


def main():
    h = np.fromfile(LAND / "height.bin", "f4").reshape(N, N)
    if h[HALF - 228, HALF + 230] < 40:
        sys.exit("the gorge is already cut")
    new = carve(h).astype("f4")
    gone = h - new
    print("cut away: %d m2, %.0f m3, deepest %.1f m" % ((gone > .05).sum(), gone.sum(), gone.max()))
    for name, k in (("trees.bin", 6), ("rocks.bin", 6)):
        d = np.fromfile(LAND / name, "f4").reshape(-1, k)
        at = lambda dx, dz: gone[np.clip(np.round(d[:, 2] + HALF + dz).astype(int), 0, N - 1), np.clip(np.round(d[:, 0] + HALF + dx).astype(int), 0, N - 1)]
        away = np.max([at(a, b) for a in (-1.5, 0, 1.5) for b in (-1.5, 0, 1.5)], 0) > .05
        print(name, int(away.sum()), "gone")
        d[~away].tofile(LAND / name)
    new.tofile(LAND / "height.bin")
    if len(sys.argv) > 1:
        from PIL import Image
        a = new[HALF - 300:HALF - 150, HALF + 160:HALF + 310]
        gz, gx = np.gradient(a)
        n = np.stack([-gx, np.ones_like(a), -gz], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        im = np.clip(n @ np.array((-.5, .6, .62)) * 230, 0, 255)[..., None].repeat(3, -1)
        im[a < POOL] = im[a < POOL] * .4 + np.array((20, 70, 120))
        Image.fromarray(im.astype("u1")).resize((1200, 1200), 0).save(sys.argv[1], quality=88)


if __name__ == "__main__":
    main()
