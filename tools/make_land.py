"""Shapes the valley: height, ground masks, trees, rocks and the placement of every building.

Writes game/assets/land/: height.bin (1537 x 1537 metres, float32), mask.png, trees.bin, rocks.bin, land.json. Godot axes: x east, z south.
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom
from scipy.spatial import cKDTree

from make_peaks import flow, massif

OUT = Path(__file__).resolve().parent.parent / "game/assets/land"
OUT.mkdir(parents=True, exist_ok=True)
N, HALF = 1537, 768
rng = np.random.default_rng(1648)
Z, X = np.mgrid[0:N, 0:N].astype("f4") - HALF


def noise(cell, seed):
    """Smooth value noise with features about `cell` metres wide."""
    n = int(N / cell) + 5
    g = np.random.default_rng(seed).normal(0, 1, (n, n))
    k = N / cell
    return map_coordinates(g, np.mgrid[0:N, 0:N] / N * k + 1.5, order=3, mode="wrap").astype("f4")


def fbm(cell, octaves, seed, gain=.5):
    return sum(noise(cell / 2 ** i, seed + i) * gain ** i for i in range(octaves))


def ridged(cell, octaves, seed):
    out, w = 0, 1
    for i in range(octaves):
        r = (1 - np.abs(np.clip(noise(cell / 2 ** i, seed + i), -1.6, 1.6)) / 1.6) ** 2
        out = out + r * w * .5 ** i
        w = np.clip(r * 1.6, 0, 1)
    return out


step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
bump = lambda x, z, r: np.exp(-((X - x) ** 2 + (Z - z) ** 2) / (2 * r * r))

SITES = {"farm": (40, 584, 15, 44, 80), "village": (0, 300, 8, 84, 140), "clearing": (-430, 76, 24, 50, 86), "hanged": (-262, 150, 16, 24, 46), "mine": (-470, -238, 50, 26, 54), "fort": (390, -430, 104, 56, 90), "lair": (20, -596, 134, 30, 62), "abbey": (-434, 466, 62, 60, 95)}
# Level ground for the big fights: x, z, radius. Nothing grows or stands inside.
ARENAS = [(262, 352, 29), (214, -384, 28), (66, -156, 26), (-426, 446, 29), (38, 572, 26), (-430, 84, 29)]
SHRINES = [("Rauch's Bell", 20, 512), ("Kaltental", 14, 316), ("The Bell Road", -196, 196), ("Charcoal Clearing", -330, -92), ("Lakeshore", 132, 62), ("Ferryman's Rest", 474, 206), ("The White Wall", 214, -384), ("Abbey Steps", -338, 404)]
CAMPS = [("Gallows Wood", -110, 62), ("The Old Dog Runs", -420, 262), ("Tallow Pit", -590, -96), ("Bone Orchard", -186, -262), ("The Weir", 60, -164), ("Smugglers' Barn", 556, -66), ("The Gravel Bank", 262, 352), ("The Toll", 556, -318)]
PATHS = [[(40, 584), (22, 520), (-10, 440), (0, 370), (0, 300)], [(0, 300), (-90, 240), (-196, 190), (-262, 152), (-350, 112), (-430, 66)], [(-430, 60), (-402, -20), (-330, -86), (-384, -176), (-470, -228)],
         [(0, 300), (60, 200), (126, 66)], [(126, 66), (96, -60), (66, -156), (120, -300), (212, -376), (300, -426), (392, -420)], [(212, -376), (126, -470), (44, -530), (20, -590)], [(-330, -86), (-186, -256), (-40, -290), (120, -300)],
         [(0, 370), (-120, 424), (-240, 432), (-332, 400), (-440, 462)], [(0, 300), (140, 310), (262, 344), (400, 296), (468, 210), (580, 70), (560, -60), (590, -200), (556, -312), (470, -392), (410, -420)], [(-420, 262), (-262, 152)], [(-590, -96), (-402, -20)], [(-332, 400), (-420, 262)]]

# The valley floor climbs north; mountains close every side
h = 9 + fbm(260, 2, 1) * 7 + noise(95, 60) * .9 + step(60, -560, Z) * 100 + step(-120, -420, X) * step(260, -200, Z) * 30
edge = np.maximum(np.abs(X) / 700, np.abs(Z + 10) / 715) * .55 + np.hypot(X / 720, (Z + 10) / 740) * .45
rim = step(.80, 1.02, edge + fbm(260, 3, 9) * .035)
h = h + rim * (105 + 150 * ridged(330, 5, 20))
h = h + step(.3, .9, noise(300, 40)) * ridged(240, 2, 41) * 12 * (1 - rim)
h = h + 40 * bump(-440, 500, 105) + 34 * bump(400, -440, 120) + 16 * bump(-300, 300, 90) + 18 * bump(200, 480, 90)
# Long, soft slopes where people walk; crags only on the walls of the valley
soft = gaussian_filter(h, 14)
h = soft * (1 - step(.35, .9, rim)) + h * step(.35, .9, rim)
# Cliff behind the mine and around the glacier mouth
h = h + 46 * step(-250, -290, Z) * bump(-480, -330, 85) + 60 * step(-612, -650, Z) * bump(20, -680, 130)


def polyline(p, gap=2.0):
    p = np.array(p, float)
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    s = np.arange(0, t[-1], gap)
    # Catmull-Rom through the points, so roads bend
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for v in s:
        i = min(np.searchsorted(t, v, "right") - 1, len(p) - 2)
        u = (v - t[i]) / (t[i + 1] - t[i])
        a, b, c, d = q[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    return np.array(out)


# The lake: a dent with an uneven shore, frozen at height 0
lake = np.hypot((X - 330) / 175, (Z - 20) / 170) + noise(90, 80) * .075 + noise(30, 81) * .02
h = np.where(lake < 1.6, h * step(.98, 1.6, lake) + (3.2 * step(1.0, 1.25, lake) + .3) * (1 - step(.98, 1.6, lake)), h)
h = h - 6 * (1 - step(.80, 1.03, lake))
lines = [polyline(p) for p in PATHS]
road = np.zeros((N, N), bool)


def settle(h, fixed, want, reach=70.):
    """Brings the fixed cells to their heights; the land around follows like a stretched sheet, so it never ripples or overshoots."""
    held, goal = [fixed.astype("f4")], [np.where(fixed, want - h, 0).astype("f4")]
    halve = lambda a: np.pad(a, ((0, a.shape[0] % 2), (0, a.shape[1] % 2)), mode="edge").reshape((a.shape[0] + 1) // 2, 2, (a.shape[1] + 1) // 2, 2).mean((1, 3))
    for _ in range(6):
        held.append(halve(held[-1]))
        goal.append(halve(goal[-1]))
    d = np.zeros_like(held[-1])
    for level in range(6, -1, -1):
        w, g = held[level], goal[level]
        if d.shape != w.shape:
            d = zoom(d, 2, order=1)[:w.shape[0], :w.shape[1]]
        pin, g = w > .5, g / np.maximum(w, 1e-5)
        k = 1 / (4 + (2 ** level / reach) ** 2)
        for _ in range(240 if level else 60):
            e = np.pad(d, 1, mode="edge")
            d = np.where(pin, g, (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) * k)
    # Round the crease where the sheet leaves the fixed ground
    near = distance_transform_edt(~fixed)
    for s in (2.5, 6):
        d = np.where(fixed, d, d + (gaussian_filter(d, s) - d) * step(0, 2.5 * s, near))
    return h + d


ruins = [(-300, 30), (300, 210), (520, 120), (170, -90), (-230, -160), (-120, 520), (74, 566), (14, 382)]
flat = [(x, z, r, y) for x, z, y, r, _ in SITES.values()]
for x, z, r in ARENAS + [(x, z, 27) for _, x, z in CAMPS] + [(x, z, 9) for _, x, z in SHRINES] + [(x, z, 8) for x, z in ruins]:
    inside = [f for f in flat if math.hypot(f[0] - x, f[1] - z) < f[2] + r * .5]
    level = inside[0][3] if inside else float(np.median(h[np.hypot(X - x, Z - z) < r]))
    flat.append((x, z, r, level))
# Wide, easy approaches to every level place
broad = gaussian_filter(h, 38)
near = np.zeros((N, N), "f4")
for x, z, r, y in flat:
    near = np.maximum(near, 1 - step(r, r + 85, np.hypot(X - x, Z - z)))
near = near * step(1.05, 1.5, lake) * (1 - step(.45, .8, rim))
h = h + (broad - h) * near
fixed, want = np.zeros((N, N), bool), np.zeros((N, N), "f4")
for x, z, r, y in flat[::-1]:
    m = (np.hypot(X - x, Z - z) < r) & (lake > 1.2)
    fixed[m], want[m] = True, y
h = settle(h, fixed, want)
for _ in range(3):
    f2, w2 = fixed.copy(), want.copy()
    total, count = np.zeros((N, N), "f4"), np.zeros((N, N), "f4")
    for l in lines:
        g = map_coordinates(h, (l + HALF)[:, ::-1].T, order=1)
        ends = g[0], g[-1]
        g = np.maximum(gaussian_filter(np.pad(g, 60, mode="edge"), 16)[60:-60], .5)
        # The smoothed grade still meets the ground at both ends
        u = np.arange(len(g))
        g = g + (ends[0] - g[0]) * np.exp(-u / 12) + (ends[1] - g[-1]) * np.exp(-u[::-1] / 12)
        near = cKDTree(l)
        lo, hi = np.maximum(l.min(0).astype(int) - 24 + HALF, 0), np.minimum(l.max(0).astype(int) + 24 + HALF, N)
        sx, sz = slice(lo[0], hi[0]), slice(lo[1], hi[1])
        d, i = near.query(np.stack([X[sz, sx], Z[sz, sx]], -1), distance_upper_bound=22)
        i = np.minimum(i, len(l) - 1)
        m = d < 4
        total[sz, sx] += np.where(m, g[i], 0)
        count[sz, sx] += m
        road[sz, sx] |= d < 2.0
    m = (count > 0) & ~fixed & (lake > 1.02)
    f2[m], w2[m] = True, total[m] / count[m]
    h = settle(h, f2, w2)
# A last pass takes the edge off every join, but leaves level ground level
ease = gaussian_filter(h, 3)
h = np.where(gaussian_filter(fixed.astype("f4"), 3) > .99, h, ease * (1 - step(.5, .95, rim)) + h * step(.5, .95, rim))
# The shore runs down to the ice without a step
h = np.where(lake < 1.02, np.minimum(h, -.3 * (1.02 - lake) * 4), np.maximum(h * step(.98, 1.22, lake), .0))
for x, z, r, y in flat:
    d = np.hypot(X - x, Z - z)
    inner, ring = (d < r - 5) & (lake > 1.2), (d >= r - 5) & (d < r + 25)
    if inner.any():
        print("level", x, z, r, "spread", round(float(np.ptp(h[inner])), 2), "steepest edge", round(float(np.hypot(*np.gradient(h))[ring].max()), 2))
gz, gx = np.gradient(h)
slope = np.hypot(gx, gz)

# ---- Placement ----
at = lambda x, z: float(h[int(round(z + HALF)), int(round(x + HALF))])
B = []


def put(name, x, z, face=None, rot=None, r=6, y=None):
    """face: the point the front looks at."""
    a = math.atan2(face[0] - x, face[1] - z) if face else (rot or 0)
    B.append([name, round(x, 2), round(at(x, z) if y is None else y, 2), round(z, 2), round(a, 3)])
    return r


c = (0, 300)
put("church", -6, 250, (0, 330))
for n_, x, z, f in (("inn", 40, 288, (0, 300)), ("manor", -48, 306, (0, 300)), ("smithy", 42, 330, (10, 326)), ("house_a", -32, 336, (0, 326)), ("house_b", -20, 356, (0, 352)), ("house_d", 22, 358, (2, 356)), ("house_c", 24, 262, (6, 282)), ("house_b", -34, 270, (-8, 282)), ("house_a", 58, 262, (44, 276)), ("house_b", -60, 280, (-44, 288)), ("house_c", -62, 338, (-44, 328)),
                ("house_d", 62, 312, (46, 308)), ("house_b", 70, 342, (52, 338)), ("house_a", -46, 366, (-24, 362)), ("house_b", 46, 372, (24, 366)), ("ruin", 82, 288, (60, 290)), ("ruin", -84, 316, (-60, 312))):
    q = .74
    put(n_, x * q, 300 + (z - 300) * q, (f[0] * q, 300 + (f[1] - 300) * q))
# a second ring, so the streets close in
for n_, x, z, f in (("house_d", -62, 262, (-40, 280)), ("house_a", 58, 250, (30, 270)), ("house_c", 66, 308, (44, 306)), ("house_b", -66, 300, (-46, 300)), ("house_a", -58, 344, (-34, 330)), ("house_d", -30, 372, (-6, 366)), ("house_c", 36, 372, (8, 366)), ("house_b", 62, 336, (40, 330)), ("house_b", 14, 382, (2, 380))):
    put(n_, x, z, f)
put("farm", 40, 600, (40, 560))
put("ruin", 76, 566, (50, 580))
put("abbey", -440, 490, (-440, 520), rot=0)
B[-1][4] = math.pi
put("drowned_church", 350, 10, rot=.4, y=-.2)
for x, z, r in ((-300, 30, .5), (300, 210, 2.0), (520, 120, 1.0), (170, -90, 4.0), (-230, -160, 3.0), (-120, 520, .3)):
    put("ruin", x, z, rot=r)
for n_, x, z in SHRINES:
    put("shrine", x, z, rot=0)
P = []


def prop(name, x, z, rot=0, scale=1, y=0, child=-1):
    P.append([name, round(x, 2), round(at(x, z) + y, 2), round(z, 2), round(rot, 3), scale, child])


# Camps: a ring of stakes, tents, an effigy, cages; the fire is the middle
for i, (n_, x, z) in enumerate(CAMPS):
    q = np.random.default_rng(i + 5)
    wide = 27 if n_ == "The Gravel Bank" else 22
    put("effigy", x + 3, z - wide + 3, rot=q.uniform(0, 6))
    for k in range(3):
        a = q.uniform(0, .6) + k * 2.1 + i
        put("tent", x + math.cos(a) * (wide - 5), z + math.sin(a) * (wide - 5), (x, z))
    for k in range(9):
        a = k / 9 * math.tau + .2
        if min(np.hypot(*(l - (x + math.cos(a) * wide, z + math.sin(a) * wide)).T).min() for l in lines) > 5:
            put("spikes" if k % 3 else "palisade", x + math.cos(a) * wide, z + math.sin(a) * wide, rot=math.pi / 2 - a)
    put("cage", x - wide * .7, z + wide * .5, rot=i)
    for k, m in enumerate(("wooden_crate_02", "wine_barrel_01", "wine_barrel_01", "wooden_crate_01")):
        a = q.uniform(0, 6)
        prop(m, x + math.cos(a) * (wide - 3), z + math.sin(a) * (wide - 3), a)
for x, z in ((-262, 150), (-268, 158), (-254, 144)):
    put("effigy", x, z, rot=x)
for k in range(5):
    put("cage", -262 + math.cos(k * 1.25) * 9, 150 + math.sin(k * 1.25) * 9, rot=k)
for k in range(14):
    put("grave", -26 + (k % 5) * 2.6, 226 - (k // 5) * 4.2, rot=rng.normal(0, .07))
# Village street furniture
for m, x, z, r in (("stone_fire_pit", 0, 306, 0), ("wooden_barrels_01", 22, 297, 1), ("wine_barrel_01", 26, 315, 0), ("wooden_crate_02", 25, 317, 1), ("wine_barrel_01", 21, 285, 0), ("wine_barrel_01", 22, 286.5, 1), ("wooden_bucket_02", 27, 325, 0),
                   ("wooden_ladder", -18, 322, 1), ("wooden_crate_01", -20, 336, 0), ("dead_tree_trunk", 66, 588, .4), ("wooden_bucket_01", 33, 594, 0), ("gothic_statue", -12, 268, 0), ("wooden_crate_02", 9, 284, .5), ("wine_barrel_01", -16, 294, 0), ("cannon_01", -22, 386, 3.1), ("cannon_01", 388, -396, .3), ("cannon_01", 410, -396, -.2)):
    prop(m, x, z, r)
for x, z, r in ((48, 594, 0), (-17, 331, 1.2), (22, 341, .2), (-42.5, 281.4, -.464), (12, 264, 2)):
    put("woodpile", x, z, rot=r)
for k in range(9):
    put("fence", 14 + k * 4.2, 543, rot=0) if k != 6 else None
for k in range(7):
    put("fence", 10, 568 + k * 4.2, rot=math.pi / 2)
    put("stone_wall", -36 + k * 4.2, 390, rot=0)
    put("stone_wall", 12 + k * 4.2, 390, rot=0)
# The fortress on the White Wall: scanned walls and towers in a ring
fx, fz = 400, -436
for k in range(10):
    a = k / 10 * math.tau + .16
    if k in (2,):
        continue
    prop("modular_fort_01", fx + math.cos(a) * 34, fz + math.sin(a) * 34, math.pi / 2 - a, 1.5, -.6, 6)
for k in range(5):
    a = k / 5 * math.tau + .5
    prop("modular_fort_01", fx + math.cos(a) * 36, fz + math.sin(a) * 36, a, 1.45, -.8, 0)
for k in range(11):
    put("mine_frame", -470, -252 - k * 1.0, rot=0) if k < 3 else None

solid = [(b[1], b[3], {"church": 13, "abbey": 32, "inn": 9.5, "manor": 10.5, "shrine": 4, "ruin": 6, "effigy": 3, "cage": 2, "grave": 2}.get(b[0], 7)) for b in B] + [(p[1], p[3], 3) for p in P]
keep = np.ones((N, N), bool)
for x, z, r in solid:
    a, b = int(z + HALF), int(x + HALF)
    r = int(r)
    keep[max(a - r, 0):a + r + 1, max(b - r, 0):b + r + 1] = False
for k, (x, z, y, a, b) in SITES.items():
    keep &= np.hypot(X - x, Z - z) > (a + 3 if k != "village" else 86)
for n_, x, z in CAMPS:
    keep &= np.hypot(X - x, Z - z) > 26
for x, z, r in ARENAS:
    keep &= np.hypot(X - x, Z - z) > r + 2
far_road = distance_transform_edt(~road)
keep &= (far_road > 6.5) & (lake > 1.06)

density = np.clip(.62 + fbm(120, 3, 100) * .42 - step(70, 170, h) * .55 - rim * .1, 0, 1) * (slope < .95) * (h < 205)
density = np.where(np.hypot(X + 330, Z - 120) < 260, np.maximum(density, .82), density)
G = 4.7
gx_, gz_ = np.meshgrid(np.arange(-760, 760, G), np.arange(-760, 760, G))
px, pz = (gx_ + rng.uniform(-.48, .48, gx_.shape) * G).ravel(), (gz_ + rng.uniform(-.48, .48, gx_.shape) * G).ravel()
ix, iz = np.clip((px + HALF).astype(int), 0, N - 1), np.clip((pz + HALF).astype(int), 0, N - 1)
ok = keep[iz, ix] & (rng.random(len(px)) < density[iz, ix] * .62)
px, pz, ix, iz = px[ok], pz[ok], ix[ok], iz[ok]
young = rng.random(len(px))
dens = density[iz, ix]
kind = np.where(young < .20, 3, np.where(young < .48, 2, np.where(young < .78, 0, 1)))
scale = rng.uniform(.75, 1.25, len(px)) * np.where(dens > .7, 1.08, .92)
np.stack([px, h[iz, ix] - .15 - .4 * slope[iz, ix], pz, rng.uniform(0, 6.28, len(px)), scale, kind], 1).astype("<f4").tofile(OUT / "trees.bin")

# Rocks: boulders thinly everywhere, cliff scans where the ground is steep
rocks = []
for g, prob, kinds, lo, hi in ((9, .055, [0, 1, 2, 3], .5, 1.5), (13, .5, [4, 5], .9, 1.9), (30, .75, [6, 7], .8, 1.7)):
    a, b = np.meshgrid(np.arange(-745, 745, g), np.arange(-745, 745, g))
    a, b = (a + rng.uniform(-.45, .45, a.shape) * g).ravel(), (b + rng.uniform(-.45, .45, b.shape) * g).ravel()
    i, j = (a + HALF).astype(int), (b + HALF).astype(int)
    s = slope[j, i]
    good = {9: s < .8, 13: (s > .85) & (s < 1.9), 30: s > 1.15}[g] & (keep[j, i] | ((g > 9) & (far_road[j, i] > 9) & (lake[j, i] > 1.1))) & (rng.random(len(a)) < prob)
    for x, z, u, v in zip(a[good], b[good], i[good], j[good]):
        away = math.atan2(-gx[v, u], -gz[v, u])
        rocks.append((x, h[v, u] - (.25 if g == 9 else 1.2), z, away if g > 9 else rng.uniform(0, 6.28), rng.uniform(lo, hi), rng.choice(kinds)))
np.array(rocks, "<f4").tofile(OUT / "rocks.bin")

# The walls of the valley, where nobody walks: real crests with gullies worn into them. Everything is in place by now, and what stands up there is set down again.
wall = step(.38, .72, rim)
for x, z, r, y in flat:
    wall = wall * step(r + 14, r + 52, np.hypot(X - x, Z - z))
wall = wall * step(8, 30, far_road)
crest = massif(X[::2, ::2] + 9000, Z[::2, ::2] + 4000, 520.0)
crest = (crest - crest.min()) / (np.percentile(crest, 99.5) - crest.min())
crest = zoom(flow(crest * 190 * 8, 80) / 8, 2, order=3)[:N, :N]
crest = np.pad(crest, ((0, N - crest.shape[0]), (0, N - crest.shape[1])), mode="edge") + ridged(74, 5, 70) * 17
made = gaussian_filter(h, 62) * .88 + crest - np.median(crest[rim > .8])
old, h = h, h + (made - h) * wall
gz, gx = np.gradient(h)
slope = np.hypot(gx, gz)
stand = np.fromfile(OUT / "trees.bin", "<f4").reshape(-1, 6)
i, j = np.clip((stand[:, 0] + HALF).astype(int), 0, N - 1), np.clip((stand[:, 2] + HALF).astype(int), 0, N - 1)
stand[:, 1] = np.where(wall[j, i] > 0, h[j, i] - .15 - .4 * slope[j, i], stand[:, 1])
stand[(wall[j, i] == 0) | ((slope[j, i] < 1.0) & (h[j, i] < 230))].tofile(OUT / "trees.bin")
lie = []
for r in rocks:
    i, j = int(r[0] + HALF), int(r[2] + HALF)
    if wall[j, i] > 0:
        if r[5] > 3 and slope[j, i] < .8:
            continue # a cliff needs a slope to stand out of
        r = (r[0], r[1] + h[j, i] - old[j, i], r[2], math.atan2(-gx[j, i], -gz[j, i]) if r[5] > 3 else r[3], *r[4:])
    lie.append(r)
np.array(lie, "<f4").tofile(OUT / "rocks.bin")
h.astype("<f4").tofile(OUT / "height.bin")
trod = np.maximum(1 - step(1.2, 4.2, far_road), 0)
for x, z, r in ((0, 300, 21), (40, 585, 12), (-470, -240, 15), (400, -430, 26), (-440, 455, 16)):
    trod = np.maximum(trod, .75 * (1 - step(r * .5, r * 1.3, np.hypot(X - x, Z - z) + noise(12, 5) * 3)))
for n_, x, z in CAMPS + SHRINES:
    trod = np.maximum(trod, .8 * (1 - step(4, 13, np.hypot(X - x, Z - z) + noise(10, 5) * 2)))
shade = np.zeros((N, N), "f4")
np.add.at(shade, (iz, ix), 1)
shade = np.clip(gaussian_filter(shade, 3.2) * 40, 0, 1)
Image.fromarray((np.dstack([trod, shade, np.clip(1 - (lake - .9) / .25, 0, 1)]) * 255).astype("u1")).save(OUT / "mask.png")
lamps = [[x, z] for x, z in ((-7, 372), (7, 352), (-7, 334), (8, 326), (-13, 306), (13, 300), (-8, 284), (6, 276), (-14, 272), (32, 306), (-30.4, 300.6), (-7, 392), (7, 392))]
for l in lines:
    for k in range(20, len(l), 38):
        if np.hypot(l[k][0], l[k][1] - 300) > 95:
            t = l[min(k + 1, len(l) - 1)] - l[k - 1]
            t = t / np.hypot(*t) * (3.4 if (k // 38) % 2 else -3.4)
            lamps.append([l[k][0] - t[1], l[k][1] + t[0]])
lamps = [[round(float(x), 1), round(at(x, z), 2), round(float(z), 1)] for x, z in lamps]
# Nothing people put up may stand in a road
way = [(a[0] + (b[0] - a[0]) * k / 6, a[1] + (b[1] - a[1]) * k / 6) for l in lines for a, b in zip(l[::4], l[4::4]) for k in range(6)]
# The two flights from Krampus and the avalanche run across country
RUNS = [[[-424, -204], [-379, -171], [-345, -135], [-331, -92], [-284, -146], [-237, -206], [-190, -253], [-123, -282], [-53, -288], [18, -296], [91, -298]], [[91, -280], [78, -210], [71, -118], [90, -70], [104, -30], [126, 66], [140, 58]], [[370, -423], [320, -424], [275, -417], [235, -392], [212, -376], [185, -407], [158, -438], [131, -465], [97, -492], [63, -514]]]
way += [(a[0] + (b[0] - a[0]) * k / 40, a[1] + (b[1] - a[1]) * k / 40) for l in RUNS for a, b in zip(l, l[1:]) for k in range(40)]
CLEAR = {"spikes": 4.4, "fence": 3.6, "stone_wall": 3.6, "palisade": 3.8, "tent": 3.6, "effigy": 2.4, "cage": 2, "grave": 2, "woodpile": 2.6}
# The middle of an arena stays empty
B = [b for b in B if b[0] in ("shrine", "effigy") or all(math.dist((b[1], b[3]), a[:2]) > a[2] - 3.5 for a in ARENAS)]
B = [b for b in B if min(math.dist((b[1], b[3]), q) for q in way) >= CLEAR.get(b[0], 0)]
# Chance put these into a neighbour (tests/clip.tscn finds such things)
for l, name, old, new in ((B, "cage", (-605.4, -85), (-607.6, -81.9)), (P, "wooden_crate_01", (73.59, -177.28), (74.75, -176.2)), (P, "wooden_crate_02", (-176.77, -278.61), (-173.2, -279.6))):
    for q in l:
        if q[0] == name and math.dist((q[1], q[3]), old) < .3:
            q[1], q[3] = new
json.dump({"arenas": ARENAS, "lamps": lamps, "sites": SITES, "shrines": [[n_, x, round(at(x, z), 2), z] for n_, x, z in SHRINES], "camps": [[n_, x, round(at(x, z), 2), z] for n_, x, z in CAMPS], "buildings": B, "props": P, "paths": [[[round(float(a), 1), round(float(b), 1)] for a, b in l[::4]] for l in lines]}, open(OUT / "land.json", "w"))
# A shaded map: for checking, and for the map screen
light = np.clip(.62 + (gx * .55 + gz * .55) * -.55, .1, 1)
m = np.dstack([light * 214, light * 219, light * 226])
m = m * (1 - shade[..., None] * .62) + np.array([28, 38, 40]) * shade[..., None] * .62
m[lake < 1.0] = np.array([120, 146, 162])
m = m * (1 - trod[..., None] * .55) + np.array([122, 96, 70]) * trod[..., None] * .55
for b in B:
    if b[0] in ("house_a", "house_b", "house_c", "house_d", "inn", "manor", "church", "abbey", "farm", "smithy"):
        a_, c_ = int(b[3] + HALF), int(b[1] + HALF)
        r = 9 if b[0] == "abbey" else 4
        m[a_ - r:a_ + r, c_ - r:c_ + r] = (62, 40, 32)
Image.fromarray(np.clip(m, 0, 255).astype("u1")).resize((1024, 1024), Image.LANCZOS).save(OUT / "map.jpg", quality=90)
print("trees", len(px), "rocks", len(rocks), "height", h.min(), h.max(), "road slope max", slope[road].max(), np.percentile(slope[road], 99))
