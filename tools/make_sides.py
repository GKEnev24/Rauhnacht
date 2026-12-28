"""West and east of the country: ten kilometres more on either side, so that it is a square of thirty by thirty.

Run after make_wide.py and before make_towns.py. Reads what that has written (wide_h.bin, wide_m.bin, wide.json) and writes the same files
anew, 3841 x 3841 samples instead of 1281 x 3841. The old country stays as it was up to 4,250 m from the middle line; only its rim of mountains
grows into the new land, and valleys are cut through it where the new roads leave the old country. New places, lakes and roads go to the end of
their lists: the game knows them by their numbers. It wants the narrow country, so it runs only once.
"""
import io
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates, zoom
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree

from make_peaks import flow, massif
from settle import lay

OUT = Path(__file__).resolve().parent.parent / "game/assets/land"
M, W, H, HX, HZ = 8.0, 3841, 3841, 15360.0, 15360.0
OLD, OFF = 1281, 1280            # samples across the old country, and where it begins in the new one
PASSES = 12                      # so many of the roads begin in the old country
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

PLACES = [
    ("Silberach", -9700, 1200, 60, 150, "town"), ("Tannried", -6800, -1200, 110, 85, "village"), ("Rabenstein", -12900, -800, 170, 65, "fort"), ("Kreuzmoos", -6700, 3600, 70, 70, "hamlet"),
    ("Bachlern", -12600, 3900, 70, 85, "village"), ("Sankt Veit", -9300, 5600, 90, 70, "abbey"), ("Altbruck", -6600, 7600, 60, 85, "village"), ("Schwarzlehen", -12400, 8000, 80, 70, "hamlet"),
    ("Erlau", -9600, 10300, 70, 85, "village"), ("Brandhof", -6500, 12700, 90, 65, "farm"), ("Dornegg", -12700, 12500, 140, 60, "ruin"), ("Kupferberg", -7300, -5300, 210, 75, "mine"),
    ("Nebelau", -11600, -4600, 160, 85, "village"), ("Hochkirch", -9000, -8200, 230, 70, "hamlet"), ("Wintersteig", -13000, -8900, 260, 65, "fort"), ("Eisgrub", -7000, -11800, 290, 70, "hamlet"),
    ("Letzthaus", -11300, -12700, 300, 65, "farm"),
    ("Marktau", 9900, -700, 60, 150, "town"), ("Sonnwies", 6900, 1900, 80, 85, "village"), ("Falkenau", 13000, 1700, 130, 65, "fort"), ("Reitham", 6800, -2700, 120, 70, "hamlet"),
    ("Glashütten", 12700, -3600, 150, 75, "mine"), ("Sankt Barbara", 8900, -5900, 190, 70, "abbey"), ("Lawinz", 12500, -8300, 240, 85, "village"), ("Kaltwasser", 6900, -8700, 240, 70, "hamlet"),
    ("Grauhorn", 10300, -11600, 310, 60, "ruin"), ("Einöd", 13200, -12800, 310, 65, "farm"), ("Steinfurt", 9700, 4300, 60, 85, "village"), ("Weidach", 13000, 5400, 60, 70, "hamlet"),
    ("Moorbrunn", 6900, 6700, 50, 85, "village"), ("Aschau", 11300, 8200, 50, 85, "burnt"), ("Hirschgrund", 7300, 10500, 70, 70, "hamlet"), ("Sölling", 12700, 11400, 60, 85, "village"),
    ("Grenzstein", 8600, 13500, 60, 65, "farm"),
]
ROADS = [
    ("Wolfsgrund", "Tannried"), ("Moosheim", "Kreuzmoos"), ("Eisenau", "Kupferberg"), ("Hohenwart", "Altbruck"), ("Hohenwart", "Brandhof"), ("Totenkar", "Eisgrub"), ("Lindtal", "Sonnwies"), ("Karfels", "Reitham"),
    ("Föhrenbad", "Moorbrunn"), ("Föhrenbad", "Hirschgrund"), ("Rauristor", "Grenzstein"), ("Gletschertor", "Kaltwasser"),
    ("Tannried", "Silberach"), ("Silberach", "Rabenstein"), ("Silberach", "Bachlern"), ("Kreuzmoos", "Silberach"), ("Kreuzmoos", "Sankt Veit"), ("Sankt Veit", "Altbruck"), ("Sankt Veit", "Bachlern"),
    ("Bachlern", "Schwarzlehen"), ("Altbruck", "Erlau"), ("Schwarzlehen", "Erlau"), ("Erlau", "Brandhof"), ("Erlau", "Dornegg"), ("Tannried", "Kupferberg"), ("Silberach", "Nebelau"), ("Rabenstein", "Nebelau"),
    ("Nebelau", "Hochkirch"), ("Kupferberg", "Hochkirch"), ("Nebelau", "Wintersteig"), ("Hochkirch", "Eisgrub"), ("Wintersteig", "Letzthaus"), ("Eisgrub", "Letzthaus"),
    ("Sonnwies", "Marktau"), ("Marktau", "Falkenau"), ("Reitham", "Marktau"), ("Marktau", "Glashütten"), ("Reitham", "Sankt Barbara"), ("Glashütten", "Lawinz"), ("Sankt Barbara", "Lawinz"), ("Sankt Barbara", "Kaltwasser"),
    ("Kaltwasser", "Grauhorn"), ("Lawinz", "Einöd"), ("Grauhorn", "Einöd"), ("Sonnwies", "Steinfurt"), ("Falkenau", "Weidach"), ("Steinfurt", "Weidach"), ("Steinfurt", "Moorbrunn"), ("Weidach", "Aschau"),
    ("Moorbrunn", "Aschau"), ("Moorbrunn", "Hirschgrund"), ("Aschau", "Sölling"), ("Hirschgrund", "Grenzstein"), ("Sölling", "Grenzstein"),
]
# x, z, half width, half length, height of the ice
LAKES = [(-11200, 2500, 360, 520, 50), (-7900, 9150, 330, 420, 46), (-9450, -2900, 300, 420, 118), (11500, 3300, 380, 520, 50), (9100, 7750, 460, 360, 36), (10700, -4900, 280, 400, 158)]


def grid(k):
    return np.meshgrid((np.arange(0, W, k) * M - HX).astype("f4"), (np.arange(0, H, k) * M - HZ).astype("f4"))


def noise(X, Z, cell, seed):
    g = np.random.default_rng(seed).normal(0, 1, (int(2 * HZ / cell) + 8, int(2 * HX / cell) + 8))
    return map_coordinates(g, [(Z + HZ) / cell + 2, (X + HX) / cell + 2], order=3, mode="nearest").astype("f4")


def fbm(X, Z, cell, octaves, seed):
    return sum(noise(X, Z, cell / 2 ** i, seed + i) * .5 ** i for i in range(octaves))


def bend(a, b, seed):
    """A line from a to b that wanders like a valley does."""
    a, b = np.array(a, float), np.array(b, float)
    l = np.hypot(*(b - a))
    t = np.linspace(0, 1, max(int(l / 60), 4))
    r = np.random.default_rng(seed)
    side = np.array([-(b - a)[1], (b - a)[0]]) / l
    off = sum(r.normal(0, .06 / k) * l * np.sin(math.pi * k * t) for k in (1, 2, 3, 4))
    return a + (b - a) * t[:, None] + side * off[:, None]


def fine(l, every=4.0):
    l = np.array(l, float)[:, [0, -1]]
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(l, axis=0).T))]
    return np.stack([np.interp(np.arange(0, t[-1] + .01, every), t, l[:, k]) for k in (0, 1)], -1)


# ---- What is there already
plan = json.loads((OUT / "wide.json").read_text("utf8"))
raw = np.fromfile(OUT / "wide_h.bin", "<f2").astype("f4")
assert raw.size == H * OLD, "the country is square already"
was = raw.reshape(H, OLD)
wasm = np.asarray(Image.open(io.BytesIO((OUT / "wide_m.bin").read_bytes())))
old_places, old_lakes, old_roads = plan["places"], plan["lakes"], plan["roads"]
steads = json.loads((OUT / "steads.json").read_text("utf8"))
old_way = np.vstack([fine(r) for r in old_roads])
AT = {p[0]: (p[1], p[3]) for p in old_places} | {p[0]: (p[1], p[2]) for p in PLACES}
LEVEL = {p[0]: p[2] for p in old_places} | {p[0]: p[3] for p in PLACES}
at_old = lambda x, z: map_coordinates(was, [(np.asarray(z) + HZ) / M, (np.asarray(x) + 5120) / M], order=1, mode="nearest")

# ---- The ground, first at 16 m
X, Z = grid(2)
lines, level, wide = [], [], []
for k, (a, b) in enumerate(ROADS):
    l = bend(AT[a], AT[b], 400 + k)
    lines.append(l)
    level.append(np.linspace(LEVEL[a], LEVEL[b], len(l)))
    wide.append(np.full(len(l), 330 + 170 * ((k * 7) % 5) / 4))
for r in old_roads:
    l = fine(r, 60.0)
    lines.append(l)
    level.append(at_old(l[:, 0], l[:, 1]))
    wide.append(np.full(len(l), 470.))
pts, level, wide = np.vstack(lines), np.concatenate(level), np.concatenate(wide)
d, i = cKDTree(pts).query(np.stack([X.ravel(), Z.ravel()], -1), k=6, workers=-1)
w = 1 / (d + 60) ** 2
w /= w.sum(1, keepdims=True)
floor = gaussian_filter((level[i] * w).sum(1).reshape(X.shape), 14)
near = (d[:, 0] / (wide[i] * w).sum(1)).reshape(X.shape) + fbm(X, Z, 900, 3, 505) * .16
crest = massif(X + 31000, Z + 17000, 2600.0)
crest = (crest - crest.min()) / (np.percentile(crest, 99.7) - crest.min())
rise = step(.75, 3.1, near)
edge = np.maximum(step(HX - 900, HX - 150, np.abs(X)), step(HZ - 900, HZ - 150, np.abs(Z)))
h = crest * (90 + 960 * np.maximum(rise, edge * .8)) * np.maximum(rise ** .8, edge)
h = h + rise * np.clip(120 + 130 * fbm(X, Z, 760, 4, 521), 0, None) * (1 - .6 * crest)
h = flow(h * 1.35, 60) / 1.35
h = floor + (fbm(X, Z, 420, 3, 508) * 9 + fbm(X, Z, 1300, 2, 514) * 12) * (1 - rise * .5) + h + 60 * rise
h = zoom(h, 2, order=1)
h = np.pad(h, ((0, max(H - h.shape[0], 0)), (0, max(W - h.shape[1], 0))), mode="edge")[:H, :W]
h = gaussian_filter(h, .8).astype("f4")
near8 = zoom(near, 2, order=1)
near8 = np.pad(near8, ((0, max(H - near8.shape[0], 0)), (0, max(W - near8.shape[1], 0))), mode="edge")[:H, :W]
X, Z = grid(1)
print("ranges", h.min(), h.max(), flush=True)

# ---- Lakes and level places, then the old country in the middle
shore = np.full(h.shape, 9., "f4")
for k, (x, z, a, b, y) in enumerate(LAKES):
    s = (slice(int((z - b * 3 + HZ) / M), int((z + b * 3 + HZ) / M)), slice(int((x - a * 3 + HX) / M), int((x + a * 3 + HX) / M)))
    e = np.hypot((X[s] - x) / a, (Z[s] - z) / b) + noise(X[s], Z[s], 210, 570 + k) * .06 + noise(X[s], Z[s], 70, 580 + k) * .02
    g = h[s]
    g = np.where(e < 2.6, g * step(1.15, 2.6, e) + (y + 1.2 + 9 * step(1.0, 2.2, e)) * (1 - step(1.15, 2.6, e)), g)
    g = np.where(e < 1.06, np.minimum(g, y - 5 * (1.02 - e) / .3), g)
    h[s] = np.where((e >= 1.0) & (e < 1.3), np.maximum(g, y + (e - 1.0) * 6), g)
    shore[s] = np.minimum(shore[s], e)
held = np.zeros(h.shape, "f4")
for name, x, z, y, r, kind in PLACES:
    e = np.hypot(X - x, Z - z)
    # Gentle near the last houses, then ever freer, or every place would lie in a funnel
    t = np.maximum(e - r, 0)
    h = np.clip(h, y - .42 * t - (t / 300) ** 3 * 90, y + .42 * t + (t / 300) ** 3 * 90)
    held = np.maximum(held, 1 - step(r, r + 60, e))
h = h + (gaussian_filter(h, 1.2) - h) * (1 - step(1.2, 2.2, near8))
fresh_ = step(4250, 4950, np.abs(X) - 160 * np.clip(np.abs(noise(X, Z, 480, 640)), 0, 1))        # 1 where the land is new
mid = (slice(None), slice(OFF, OFF + OLD))
# A valley for every road that comes over, not across what is there already
at_mid = np.stack([X[mid].ravel(), Z[mid].ravel()], -1)
far_from = lambda points, most: np.minimum(cKDTree(points).query(at_mid, distance_upper_bound=most, workers=-1)[0], most).reshape(X[mid].shape)
gap = far_from(np.vstack([fine(l) for l in lines[:PASSES]]), 1000)
gap = 1 - step(300, 900, gap + fbm(X[mid], Z[mid], 300, 2, 650) * 70 * step(0, 300, 1000 - gap))
gap *= step(120, 520, far_from(old_way, 520))
for x, z, r in [(s[1], s[3], s[4] + 20) for s in steads] + [(p[1], p[3], p[4] + 60) for p in old_places]:
    gap *= step(r, r + 160, np.hypot(X[mid] - x, Z[mid] - z))
for x, z, a, b, y in old_lakes:
    gap *= step(1.25, 2.0, np.hypot((X[mid] - x) / a, (Z[mid] - z) / b))
gap *= step(1000, 1500, np.maximum(np.abs(X[mid]), np.abs(Z[mid])))
fresh_[mid] = np.maximum(fresh_[mid], gap)
h[mid] = was + (h[mid] - was) * fresh_[mid]

# ---- Roads: each finds its own way, along the slopes and round the water, on squares of 32 m
K = 4
g, gx, gz = h[::K, ::K], X[::K, ::K], Z[::K, ::K]
rows, cols = g.shape
toll = np.where(shore[::K, ::K] < 1.12, 60., 0.)
for x, z, a, b, y in old_lakes:
    toll += np.where(np.hypot((gx - x) / a, (gz - z) / b) < 1.2, 60., 0.)
for x, z, r in [(s[1], s[3], s[4] + 14) for s in steads] + [(p[1], p[3], p[4] + 14) for p in old_places] + [(p[1], p[2], p[4] * .6) for p in PLACES if p[5] == "town"]:
    toll += np.where(np.hypot(gx - x, gz - z) < r, 10., 0.)
toll += np.where(np.maximum(np.abs(gx), np.abs(gz)) < 900, 60., 0.)
toll += np.where(np.maximum(np.abs(gx), np.abs(gz)) > HX - 1000, 20., 0.)
wander = 1 + .5 * np.abs(noise(gx, gz, 300, 590))
used = np.zeros((rows, cols), bool)
cell = lambda p: (np.round((p[:, 1] + HZ) / (M * K)).astype(int), np.round((p[:, 0] + HX) / (M * K)).astype(int))
for r in old_roads:
    used[cell(fine(r, 12.0))] = True


def route(a, b):
    """The cheapest way between two places, looked for in the piece of land between them."""
    (xa, za), (xb, zb) = AT[a], AT[b]
    c0, c1 = [int(np.clip(round((v + HX) / (M * K)), 0, cols - 1)) for v in (min(xa, xb) - 1800, max(xa, xb) + 1800)]
    r0, r1 = [int(np.clip(round((v + HZ) / (M * K)), 0, rows - 1)) for v in (min(za, zb) - 1800, max(za, zb) + 1800)]
    s = (slice(r0, r1 + 1), slice(c0, c1 + 1))
    G, T, V, U = g[s], toll[s], wander[s], used[s]
    n, m = G.shape
    ids = np.arange(n * m).reshape(n, m)
    src, dst, cost = [], [], []
    for u, v in ((0, 1), (1, 0), (1, 1), (1, -1), (1, 2), (2, 1), (1, -2), (2, -1)):
        p = (slice(0, n - u), slice(max(-v, 0), m - max(v, 0)))
        q = (slice(u, n), slice(max(v, 0), m - max(-v, 0)))
        l = math.hypot(u, v) * M * K
        c = l * ((V[p] + V[q]) / 2 + (np.abs(G[p] - G[q]) / l / .09) ** 2 + (T[p] + T[q]) / 2)
        c = np.where(U[p] & U[q], l * .35, c)
        src += [ids[p].ravel(), ids[q].ravel()]
        dst += [ids[q].ravel(), ids[p].ravel()]
        cost += [c.ravel()] * 2
    spot = lambda x, z: int(round((z + HZ) / (M * K)) - r0) * m + int(round((x + HX) / (M * K)) - c0)
    _, prev = dijkstra(coo_matrix((np.concatenate(cost), (np.concatenate(src), np.concatenate(dst))), (n * m,) * 2).tocsr(), indices=spot(xa, za), return_predecessors=True)
    k, line = spot(xb, zb), []
    while k >= 0:
        line.append((k // m + r0, k % m + c0))
        k = prev[k]
    return line[::-1]


ways = []
for a, b in ROADS:
    line = route(a, b)
    new = [not used[q] for q in line]
    for q in line:
        used[q] = True
    k = 0
    while k < len(line):
        if not new[k]:
            k += 1
            continue
        s = k
        while k < len(line) and new[k]:
            k += 1
        p = np.array([[gx[q], gz[q]] for q in line[max(s - 1, 0):min(k + 1, len(line))]], float)
        # The place itself, not the corner of a square beside it
        if s == 0:
            p[0] = AT[a]
        if k == len(line):
            p[-1] = AT[b]
        if len(p) < 2:
            continue
        q = fine(p)
        r = np.stack([gaussian_filter1d(q[:, e], 9, mode="nearest") for e in (0, 1)], -1)
        fade = np.minimum(np.arange(len(q)), np.arange(len(q))[::-1])[:, None] / 16.
        q = q + (r - q) * np.clip(fade, 0, 1)
        t = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
        ways.append(np.stack([np.interp(np.linspace(0, t[-1], max(int(round(t[-1] / 4)), 2) + 1), t, q[:, e]) for e in (0, 1)], -1))
print("roads", len(ways), "km", round(sum(len(w) for w in ways) * 4 / 1000, 1), flush=True)

read = lambda x, z: map_coordinates(h, [np.clip((z + HZ) / M, 0, H - 1), np.clip((x + HX) / M, 0, W - 1)], order=1)
# In the old country nothing moves but what lies on the new road's own way
free_ = np.ones(h.shape, "f4")
dold = cKDTree(old_way).query(np.stack([X[mid].ravel(), Z[mid].ravel()], -1), distance_upper_bound=60, workers=-1)[0].reshape(X[mid].shape)
free_[mid] = step(10, 34, np.where(np.isfinite(dold), dold, 60))
for x, z, r in [(s[1], s[3], s[4]) for s in steads] + [(p[1], p[3], p[4]) for p in old_places]:
    free_ *= step(r, r + 26, np.hypot(X - x, Z - z))
grid_ = np.stack([X.ravel(), Z.ravel()], -1)
P = np.vstack(ways)
tree = cKDTree(P)
d, i = tree.query(grid_, distance_upper_bound=150, workers=-1)
m = np.isfinite(d).reshape(h.shape)
dd, ii = d.reshape(h.shape)[m], np.minimum(i, len(P) - 1).reshape(h.shape)[m]
for turn in range(2):
    G = []
    for l in ways:
        y = read(l[:, 0], l[:, 1])
        s = gaussian_filter1d(y, 22, mode="nearest")
        u = np.arange(len(y))
        s = s + (y[0] - s[0]) * np.exp(-u / 9.) + (y[-1] - s[-1]) * np.exp(-u[::-1] / 9.)
        for _ in range(4000): # no cart climbs steeper than one in six
            bad = np.diff(s)
            over = np.clip(np.abs(bad) - .72, 0, None) * np.sign(bad) * .5
            if np.abs(over).max() < .01:
                break
            s[:-1] += over
            s[1:] -= over
            s[0], s[-1] = y[0], y[-1]
        G.append(s)
    gg = np.concatenate(G)[ii]
    free = np.maximum(dd - 10, 0)
    h[m] += (np.clip(h[m], gg - .62 * free, gg + .80 * free) - h[m]) * free_[m]
grade = np.concatenate([np.abs(np.diff(read(l[:, 0], l[:, 1]))) / 4 for l in ways])
print("steepest road", grade.max().round(2), np.percentile(grade, 99).round(2), flush=True)

# ---- What grows and what is bare
sz, sx = np.gradient(gaussian_filter(h, 1), M)
slope = np.hypot(sx, sz)
nearest = np.minimum(i, len(P) - 1)
T = np.vstack([np.gradient(l, axis=0) for l in ways])
off = grid_ - P[nearest]
sign = np.where(T[nearest, 0] * off[:, 1] - T[nearest, 1] * off[:, 0] < 0, -1, 1).reshape(h.shape)
d = np.minimum(np.where(np.isfinite(d), d, 60), 60).reshape(h.shape).astype("f4")
wood = np.clip(.56 + fbm(X, Z, 520, 4, 600) * .40 - step(430, 640, h) * .9, 0, 1) * (1 - step(.75, 1.05, slope)) * (1 - held) * step(1.04, 1.12, shore)
crag = np.clip(step(.42, 1.0, slope) + step(620, 900, h) * .5, 0, 1) * (1 - held)
water = np.clip((1.16 - shore) / .32, 0, 1)
blue = np.where(water > 0, 128 - water * 128, 128 + crag * 127)
new = np.dstack([128 + d * sign * 2, wood * 255, blue, d * 4])
o, f = wasm.astype("f4"), fresh_[mid]
for c in (1, 2):
    new[mid][..., c] = o[..., c] + (new[mid][..., c] - o[..., c]) * f
less = o[..., 3] < new[mid][..., 3]
for c in (0, 3):
    new[mid][..., c] = np.where(less, o[..., c], new[mid][..., c])
new[..., 1] *= step(10, 20, d)
new[..., 2] = np.where(new[..., 2] > 128, 128 + (new[..., 2] - 128) * step(12, 60, d), new[..., 2])
b = io.BytesIO()
Image.fromarray(np.clip(new, 0, 255).round().astype("u1"), "RGBA").save(b, "PNG", compress_level=9)
(OUT / "wide_m.bin").write_bytes(b.getvalue())
np.clip(h, .5, None).astype("<f2").tofile(OUT / "wide_h.bin")

built = [lay(P, n, x, z, r, k, 900 + i) for i, (n, x, z, y, r, k) in enumerate(PLACES)]
print("things built", [len(b[0]) for b in built])
plan["places"] = old_places + [[n, x, float(y), z, r, k, *built[i]] for i, (n, x, z, y, r, k) in enumerate(PLACES)]
plan["lakes"] = old_lakes + LAKES
plan["roads"] = old_roads + [[[round(float(x), 1), round(float(z), 1)] for x, z in np.vstack([l[::4], l[-1:]])] for l in ways]
json.dump(plan, open(OUT / "wide.json", "w"))
print("done: height", h.min().round(1), h.max().round(1), "forest", round(float((wood > .3).mean()), 2), "steep", round(float((slope > 1).mean()), 2))
