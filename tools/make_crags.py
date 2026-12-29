"""The banks beside the roads of the valley: where a road was cut into a mountain a smooth wall stood, too steep for squares of a metre, so that it
showed pleats and saw teeth. Here it slides until it lies as rock lies, and breaks into ledges and gullies.

Run after ease_roads.py and before make_roads.py and draw_map.py; python tools/make_crags.py [picture.png]. Reads and writes game/assets/land/:
height.bin, trees.bin, rocks.bin, land.json. It may be run again: what has slid already stays.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, label, map_coordinates, maximum_filter

LAND = Path(__file__).resolve().parent.parent / "game/assets/land"
N, HALF = 1537, 768
STEEP, LIES, NEAR = 2.6, 1.45, 80.0   # from here on it slides; so steep it lies; so far from a road it is looked at
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
land, wide = (json.loads((LAND / f).read_text("utf8")) for f in ("land.json", "wide.json"))
h = np.fromfile(LAND / "height.bin", "<f4").reshape(N, N).astype(float)
first = h.copy()
rng = np.random.default_rng(1648)


def slope(a):
    z, x = np.gradient(a)
    return np.hypot(x, z)


def ledges(size):
    """Rock from -2 to 2 m or so: sharp crests, round hollows."""
    out = np.zeros(size)
    for g, k in ((6, 1.5), (3, .7), (1.5, .28)):
        r = gaussian_filter(rng.standard_normal(size), g)
        out += k * (1 - np.abs(r / r.std()).clip(0, 1.6) / .8)
    return out


# Roads and level places keep their ground
off = np.ones((N, N), bool)
for l in land["paths"] + wide["roads"]:
    p = np.array([q[:2] for q in l], float)
    for a, b in zip(p[:-1], p[1:]):
        for t in np.linspace(0, 1, int(np.hypot(*(b - a)) * 2) + 2):
            x, z = np.round(a + (b - a) * t).astype(int) + HALF
            if 0 <= x < N and 0 <= z < N:
                off[z, x] = False
road = distance_transform_edt(off)
held = road < 4.5
vz, vx = np.ogrid[-HALF:HALF + 1, -HALF:HALF + 1]
for x, z, r in [(s[0], s[1], s[3] * .4) for s in land["sites"].values()] + [tuple(a) for a in land["arenas"]] + [(c[1], c[3], 25) for c in land["camps"]] \
        + [(s[1], s[3], 7) for s in land["shrines"]] + [(b[1], b[3], 9) for b in land["buildings"]] + [(b[1], b[3], 2) for b in land["props"]] \
        + [(232, -222, 75)]:   # the gorge of the Veil, cut by make_falls.py
    held |= np.hypot(vx - x, vz - z) < r
held[:3], held[-3:], held[:, :3], held[:, -3:] = True, True, True, True

spots, n = label(maximum_filter((slope(h) > STEEP) & (road < NEAR), 25))
done = 0
for i in range(1, n + 1):
    zz, xx = np.where(spots == i)
    if (slope(h)[zz, xx] > STEEP).sum() < 25:
        continue
    done += 1
    a, b = np.s_[max(zz.min() - 45, 0):zz.max() + 46], np.s_[max(xx.min() - 45, 0):xx.max() + 46]
    w, stay = h[a, b].copy(), held[a, b]
    edge = np.zeros_like(stay)
    edge[0], edge[-1], edge[:, 0], edge[:, -1] = True, True, True, True
    # Only the neighbourhood of this wall slides, the mountains round it stand
    stay = stay | edge | (distance_transform_edt(spots[a, b] != i) > 14)
    # Harder and softer rock, so that no two places lie alike
    soft = gaussian_filter(rng.standard_normal(w.shape), 7)
    lies = LIES * (1 + .22 * np.clip(soft / soft.std(), -1.5, 1.5))
    for _ in range(2500):
        move = np.zeros_like(w)
        for dz, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
            p = np.s_[:w.shape[0] - dz, max(-dx, 0):w.shape[1] - max(dx, 0)]
            q = np.s_[dz:, max(dx, 0):w.shape[1] - max(-dx, 0)]
            d = w[p] - w[q]
            much = np.sign(d) * np.maximum(np.abs(d) - lies[p] * np.hypot(dz, dx), 0) * .11
            move[p] -= much
            move[q] += much
        move[stay] = 0
        w += move
        if np.abs(move).max() < .004:
            break
    # Ledges and gullies, only where it is steep and has moved, none beside the road
    s = slope(gaussian_filter(w, 2.0))
    where = step(.7, 1.3, s) * gaussian_filter(step(.3, 2.5, np.abs(w - h[a, b])), 3) * step(5, 14, np.minimum(road[a, b], distance_transform_edt(~stay)))
    w += ledges(w.shape) * where
    h[a, b] = np.where(stay, h[a, b], w)
    print("at %d, %d: steepest %.1f -> %.1f, moved by up to %.1f m" % (xx.mean() - HALF, zz.mean() - HALF, slope(first)[a, b][spots[a, b] == i].max(), slope(h)[a, b][spots[a, b] == i].max(), np.abs(h - first)[a, b].max()))
# The rest of the banks is not too steep but as even as a roof
even = np.abs(h - gaussian_filter(h, 3.0))
even = 1 - step(.25, .7, gaussian_filter(even, 5))
bank = step(.6, 1.0, slope(gaussian_filter(h, 2.0))) * even * step(6, 16, np.minimum(road, distance_transform_edt(~held))) * (1 - step(90, 130, road))
print("ledges on %d m2 of even banks" % (bank > .1).sum())
h += .8 * ledges(h.shape) * gaussian_filter(bank, 2) * ~held
print(done, "walls,", int((np.abs(h - first) > .05).sum()), "m2 moved")

shift = h - first
lean = slope(gaussian_filter(h, 1.0))
cell = lambda x, z: (np.clip(np.round(np.asarray(z) + HALF).astype(int), 0, N - 1), np.clip(np.round(np.asarray(x) + HALF).astype(int), 0, N - 1))
at = lambda g, x, z: map_coordinates(g, [np.asarray(z) + HALF, np.asarray(x) + HALF], order=1, mode="nearest")
for name in ("trees.bin", "rocks.bin"):
    s = np.fromfile(LAND / name, "<f4").reshape(-1, 6)
    c = cell(s[:, 0], s[:, 2])
    moved = np.abs(shift[c]) > .05
    s[:, 1] += at(shift, s[:, 0], s[:, 2])
    keep = ~moved | (lean[c] < 1.0)
    print(name, "moved", int((moved & keep).sum()), "fallen", int((~keep).sum()))
    s[keep].astype("<f4").tofile(LAND / name)
for b in land["buildings"] + land["props"] + land["shrines"] + land["camps"]:
    b[2] = round(float(b[2] + at(shift, [b[1]], [b[3]])[0]), 3)
for b in land["lamps"]:
    b[1] = round(float(b[1] + at(shift, [b[0]], [b[2]])[0]), 2)
h.astype("<f4").tofile(LAND / "height.bin")
(LAND / "land.json").write_text(json.dumps(land), "utf8")
if len(sys.argv) > 1:
    gz, gx = np.gradient(h[1300:1530, 700:980])
    Image.fromarray((255 * np.clip(.5 - .5 * (gx + gz) / np.sqrt(1 + gx * gx + gz * gz), 0, 1)).astype("u1")).resize((1120, 920), 0).save(sys.argv[1])
