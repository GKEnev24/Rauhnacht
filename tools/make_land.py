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

SITES = {"farm": (40, 590, 15, 26, 55), "village": (0, 300, 8, 80, 130), "clearing": (-430, 60, 24, 36, 62), "hanged": (-262, 150, 16, 16, 36), "mine": (-470, -238, 50, 24, 52), "fort": (400, -430, 104, 52, 85), "lair": (20, -596, 134, 28, 60), "abbey": (-440, 474, 62, 50, 85)}
SHRINES = [("Rauch's Bell", 20, 512), ("Kaltental", 14, 316), ("The Bell Road", -196, 196), ("Charcoal Clearing", -330, -92), ("Lakeshore", 132, 62), ("Ferryman's Rest", 474, 206), ("The White Wall", 214, -384), ("Abbey Steps", -338, 404)]
CAMPS = [("Gallows Wood", -110, 62), ("The Kennels", -420, 262), ("Tallow Pit", -590, -96), ("Bone Orchard", -186, -262), ("The Weir", 60, -164), ("Salt Barn", 556, -66), ("Crow Field", 262, 352), ("The Toll", 556, -318)]
PATHS = [[(40, 584), (22, 520), (-10, 440), (0, 370), (0, 300)], [(0, 300), (-90, 240), (-196, 190), (-262, 152), (-350, 112), (-430, 66)], [(-430, 60), (-402, -20), (-330, -86), (-384, -176), (-470, -228)],
         [(0, 300), (60, 200), (126, 66)], [(126, 66), (96, -60), (66, -156), (120, -300), (212, -376), (300, -426), (392, -420)], [(212, -376), (126, -470), (44, -530), (20, -590)], [(-330, -86), (-186, -256), (-40, -290), (120, -300)],
         [(0, 370), (-120, 424), (-240, 432), (-332, 400), (-440, 462)], [(0, 300), (140, 310), (262, 344), (400, 296), (468, 210), (580, 70), (560, -60), (590, -200), (556, -312), (470, -392), (410, -420)], [(-420, 262), (-262, 152)], [(-590, -96), (-402, -20)], [(-332, 400), (-420, 262)]]

# The valley floor climbs north; mountains close every side
h = 9 + fbm(210, 4, 1) * 7 + step(60, -560, Z) * 100 + step(-120, -420, X) * step(260, -200, Z) * 30
edge = np.maximum(np.abs(X) / 700, np.abs(Z + 10) / 715) * .55 + np.hypot(X / 720, (Z + 10) / 740) * .45
rim = step(.80, 1.02, edge + fbm(260, 3, 9) * .035)
h = h + rim * (105 + 150 * ridged(330, 5, 20))
h = h + step(.3, .9, noise(300, 40)) * ridged(190, 4, 41) * 24 * (1 - rim)
h = h + 40 * bump(-440, 500, 105) + 34 * bump(400, -440, 120) + 16 * bump(-300, 300, 90) + 18 * bump(200, 480, 90)
h = h + fbm(38, 3, 60) * 1.15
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


def pad(x, z, y, r0, r1):
    global h
    d = np.hypot(X - x, Z - z) + noise(24, 71) * 2
    k = 1 - step(r0, r1, d)
    h = h * (1 - k) + (y if y is not None else h[int(z + HALF), int(x + HALF)]) * k


for x, z, y, a, b in SITES.values():
    pad(x, z, y, a, b)
# The lake: a dent with an uneven shore, frozen at height 0
lake = np.hypot((X - 330) / 175, (Z - 20) / 170) + noise(90, 80) * .075 + noise(30, 81) * .02
h = np.where(lake < 1.6, h * step(.98, 1.6, lake) + (3.2 * step(1.0, 1.25, lake) + .3) * (1 - step(.98, 1.6, lake)), h)
h = h - 6 * (1 - step(.80, 1.03, lake))
lines = [polyline(p) for p in PATHS]
road = np.zeros((N, N), bool)
target = np.zeros((N, N), "f4")
def grade_roads():
    for l in lines:
        g = map_coordinates(h, (l + HALF)[:, ::-1].T, order=1)
        g = np.maximum(gaussian_filter(np.pad(g, 30, mode="edge"), 11)[30:-30], .5)
        g[:8], g[-8:] = [np.linspace(a, b, 8) for a, b in ((map_coordinates(h, (l[:1] + HALF)[:, ::-1].T, order=1)[0], g[8]), (g[-9], map_coordinates(h, (l[-1:] + HALF)[:, ::-1].T, order=1)[0]))]
        near = cKDTree(l)
        lo, hi = np.maximum(l.min(0).astype(int) - 24 + HALF, 0), np.minimum(l.max(0).astype(int) + 24 + HALF, N)
        sx, sz = slice(lo[0], hi[0]), slice(lo[1], hi[1])
        d, i = near.query(np.stack([X[sz, sx], Z[sz, sx]], -1), distance_upper_bound=22)
        i = np.minimum(i, len(l) - 1)
        k = 1 - step(2.6, 15, d)
        h[sz, sx] = h[sz, sx] * (1 - k) + g[i] * k
        road[sz, sx] |= d < 2.0


for _ in range(2):
    grade_roads()
for n_, x, z in SHRINES:
    pad(x, z, None, 5, 13)
for n_, x, z in CAMPS:
    pad(x, z, None, 15, 32)
# Camps lie on the roads, and flattening them leaves steps
grade_roads()
h = h + fbm(9, 2, 90) * .09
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
put("ruin", 74, 566, (50, 580))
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
    put("effigy", x + 3, z - 8, rot=q.uniform(0, 6))
    for k in range(3):
        a = q.uniform(0, .6) + k * 2.1 + i
        put("tent", x + math.cos(a) * 10, z + math.sin(a) * 10, (x, z))
    for k in range(9):
        a = k / 9 * math.tau + .2
        if min(np.hypot(*(l - (x + math.cos(a) * 17, z + math.sin(a) * 17)).T).min() for l in lines) > 5:
            put("spikes" if k % 3 else "palisade", x + math.cos(a) * 17, z + math.sin(a) * 17, rot=math.pi / 2 - a)
    put("cage", x - 6, z + 5, rot=i)
    for k, m in enumerate(("wooden_crate_02", "wine_barrel_01", "wine_barrel_01", "wooden_crate_01")):
        a = q.uniform(0, 6)
        prop(m, x + math.cos(a) * 7.5, z + math.sin(a) * 7.5, a)
for x, z in ((-262, 150), (-268, 158), (-254, 144)):
    put("effigy", x, z, rot=x)
for k in range(5):
    put("cage", -262 + math.cos(k * 1.25) * 9, 150 + math.sin(k * 1.25) * 9, rot=k)
for k in range(14):
    put("grave", -26 + (k % 5) * 2.6, 226 - (k // 5) * 4.2, rot=rng.normal(0, .07))
# Village street furniture
for m, x, z, r in (("stone_fire_pit", 0, 306, 0), ("wooden_barrels_01", 22, 297, 1), ("wine_barrel_01", 26, 315, 0), ("wooden_crate_02", 25, 317, 1), ("wine_barrel_01", 21, 285, 0), ("wine_barrel_01", 22, 286.5, 1), ("wooden_bucket_02", 27, 325, 0),
                   ("wooden_ladder", -18, 322, 1), ("wooden_crate_01", -20, 336, 0), ("dead_tree_trunk", 52, 584, .4), ("wooden_bucket_01", 33, 594, 0), ("gothic_statue", -12, 268, 0), ("wooden_crate_02", 9, 284, .5), ("wine_barrel_01", -16, 294, 0), ("cannon_01", -22, 386, 3.1), ("cannon_01", 388, -396, .3), ("cannon_01", 410, -396, -.2)):
    prop(m, x, z, r)
for x, z, r in ((48, 594, 0), (-17, 331, 1.2), (22, 341, .2), (-40, 283, 0), (12, 264, 2)):
    put("woodpile", x, z, rot=r)
for k in range(9):
    put("fence", 14 + k * 4.2, 566, rot=0) if k != 6 else None
for k in range(7):
    put("fence", 12, 568 + k * 4.2, rot=math.pi / 2)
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
    keep &= np.hypot(X - x, Z - z) > 19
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
np.stack([px, h[iz, ix] - .15, pz, rng.uniform(0, 6.28, len(px)), scale, kind], 1).astype("<f4").tofile(OUT / "trees.bin")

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
lamps = [[x, z] for x, z in ((-7, 372), (7, 352), (-7, 334), (8, 326), (-13, 306), (13, 300), (-8, 284), (6, 276), (-14, 272), (32, 306), (-34, 300), (-7, 392), (7, 392))]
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
B = [b for b in B if min(math.dist((b[1], b[3]), q) for q in way) >= CLEAR.get(b[0], 0)]
json.dump({"lamps": lamps, "sites": SITES, "shrines": [[n_, x, round(at(x, z), 2), z] for n_, x, z in SHRINES], "camps": [[n_, x, round(at(x, z), 2), z] for n_, x, z in CAMPS], "buildings": B, "props": P, "paths": [[[round(float(a), 1), round(float(b), 1)] for a, b in l[::4]] for l in lines]}, open(OUT / "land.json", "w"))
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
