"""The country round Kaltental: 10 by 30 kilometres of ranges, long valleys, frozen lakes, forest, roads and places.

Run after make_land.py and before make_roads.py. Reads and writes game/assets/land/: wide_h.bin (1281 x 3841 half floats, one for
every 8 m), wide_m.bin (a PNG; red: metres from the middle of the road with a sign for left and right, green: forest, blue: water below 128
and crags above, alpha: metres from the road without a sign), detail.bin (the small shapes, 512 x 512 m, repeating), wide.json and
wide_map.jpg. Where the new roads leave the valley it cuts them into height.bin and clears trees.bin, rocks.bin and land.json there.
Everything beyond 768 m from the middle belongs to this file; the valley itself stays as it was made.
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, gaussian_filter1d, map_coordinates, zoom
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree

from make_peaks import flow, massif

OUT = Path(__file__).resolve().parent.parent / "game/assets/land"
M, W, H = 8.0, 1281, 3841        # metres a sample, samples across, samples down
HX, HZ = 5120.0, 15360.0         # half the country
N, HALF = 1537, 768              # the valley
rng = np.random.default_rng(1648)
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

# name, x, z, height of the ground, radius, what it is
PLACES = [
    ("Unterau", -300, 2500, 24, 95, "village"), ("Salzbrück", 900, 5200, 18, 150, "town"), ("Moosheim", -2300, 4300, 40, 70, "hamlet"), ("Sankt Kolman", 2700, 3300, 96, 70, "abbey"),
    ("Grenzfeld", -800, 8200, 30, 85, "burnt"), ("Föhrenbad", 2200, 8900, 60, 80, "village"), ("Hohenwart", -2700, 11200, 150, 70, "fort"), ("Rauristor", 400, 13400, 48, 80, "village"),
    ("Obergmünd", 700, -2700, 120, 95, "village"), ("Eisenau", -1900, -4200, 190, 75, "mine"), ("Karfels", 2700, -4700, 260, 65, "fort"), ("Windisch", -600, -7300, 170, 75, "hamlet"),
    ("Gletschertor", 1900, -8900, 230, 65, "hamlet"), ("Totenkar", -2700, -10400, 300, 60, "ruin"), ("Am Ende", 300, -13200, 260, 65, "farm"),
    ("Lindtal", 3300, 300, 80, 80, "village"), ("Wolfsgrund", -3400, -200, 120, 70, "hamlet"),
]
# Where the roads of Kaltental end and the new ones begin
GATES = {"south": (-10, 440), "north": (470, -392), "east": (580, 70), "west": (-590, -96)}
ROADS = [("south", "Unterau"), ("north", "Obergmünd"), ("east", "Lindtal"), ("west", "Wolfsgrund"), ("Unterau", "Salzbrück"), ("Unterau", "Moosheim"), ("Salzbrück", "Sankt Kolman"), ("Salzbrück", "Grenzfeld"),
         ("Salzbrück", "Föhrenbad"), ("Moosheim", "Grenzfeld"), ("Grenzfeld", "Hohenwart"), ("Föhrenbad", "Rauristor"), ("Hohenwart", "Rauristor"), ("Obergmünd", "Eisenau"), ("Obergmünd", "Karfels"), ("Eisenau", "Windisch"),
         ("Karfels", "Gletschertor"), ("Windisch", "Gletschertor"), ("Windisch", "Totenkar"), ("Gletschertor", "Am Ende"), ("Totenkar", "Am Ende"), ("Lindtal", "Sankt Kolman"), ("Wolfsgrund", "Eisenau"), ("Wolfsgrund", "Moosheim"), ("Lindtal", "Karfels")]
# x, z, half width, half length, height of the ice
LAKES = [(-1450, 6200, 380, 620, 14), (3250, 6500, 330, 420, 40), (1500, -6500, 300, 460, 190), (-1450, -9100, 260, 380, 205), (-3300, 2100, 260, 340, 66)]
AT = {p[0]: (p[1], p[2]) for p in PLACES} | GATES
LEVEL = {p[0]: p[3] for p in PLACES} | {"south": 30, "north": 130, "east": 60, "west": 90}


def grid(k):
    """World coordinates of every k-th sample."""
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
    off = sum(r.normal(0, .075 / k) * l * np.sin(math.pi * k * t) for k in (1, 2, 3, 4))
    return a + (b - a) * t[:, None] + side * off[:, None]


# ---- The ground, first at 16 m
X, Z = grid(2)
lines, level, wide = [], [], []
for k, (a, b) in enumerate(ROADS):
    l = bend(AT[a], AT[b], 40 + k)
    lines.append(l)
    level.append(np.linspace(LEVEL[a], LEVEL[b], len(l)))
    wide.append(np.full(len(l), 330 if a in GATES or k > 20 else 470.))
pts, level, wide = np.vstack(lines), np.concatenate(level), np.concatenate(wide)
d, i = cKDTree(pts).query(np.stack([X.ravel(), Z.ravel()], -1), k=6)
w = 1 / (d + 60) ** 2
w /= w.sum(1, keepdims=True)
floor = gaussian_filter((level[i] * w).sum(1).reshape(X.shape), 14)
near = (d[:, 0] / (wide[i] * w).sum(1)).reshape(X.shape) + fbm(X, Z, 900, 3, 5) * .16
crest = massif(X, Z, 2600.0)
crest = (crest - crest.min()) / (np.percentile(crest, 99.7) - crest.min())
rise = step(.75, 3.1, near)
edge = np.maximum(step(HX - 900, HX - 150, np.abs(X)), step(HZ - 900, HZ - 150, np.abs(Z)))
h = crest * (90 + 960 * np.maximum(rise, edge * .8)) * np.maximum(rise ** .8, edge)
h = h + rise * np.clip(120 + 130 * fbm(X, Z, 760, 4, 21), 0, None) * (1 - .6 * crest)
h = flow(h * 1.35, 70) / 1.35
rolling = fbm(X, Z, 420, 3, 8) * 9 + fbm(X, Z, 1300, 2, 14) * 12
h = floor + rolling * (1 - rise * .5) + h + 60 * rise
h = zoom(h, 2, order=3)[:H, :W]
h = np.pad(h, ((0, H - h.shape[0]), (0, W - h.shape[1])), mode="edge").astype("f4")
X, Z = grid(1)
print("ranges", h.min(), h.max())

# ---- Kaltental in the middle: its own heights within, its rim running out into the ranges
valley = np.fromfile(OUT / "height.bin", "<f4").reshape(N, N)
inside = (np.abs(X) <= HALF) & (np.abs(Z) <= HALF)
out = np.maximum(np.maximum(np.abs(X), np.abs(Z)) - HALF, 0)
soft = gaussian_filter(np.pad(valley, 700, mode="edge")[::8, ::8], 5)
own = map_coordinates(soft, [(np.clip(Z, -HALF, HALF) + HALF + 700) / 8, (np.clip(X, -HALF, HALF) + HALF + 700) / 8], order=1).astype("f4")
h = h + (own - h) * (1 - step(60, 780, out))
h[inside] = valley[(Z[inside] + HALF).astype(int), (X[inside] + HALF).astype(int)]

# ---- Lakes and level places
shore = np.full(h.shape, 9., "f4")
for k, (x, z, a, b, y) in enumerate(LAKES):
    e = np.hypot((X - x) / a, (Z - z) / b) + noise(X, Z, 210, 70 + k) * .06 + noise(X, Z, 70, 80 + k) * .02
    m = e < 2.6
    h[m] = (h * step(1.15, 2.6, e) + (y + 1.2 + 9 * step(1.0, 2.2, e)) * (1 - step(1.15, 2.6, e)))[m]
    h = np.where(e < 1.06, np.minimum(h, y - 5 * (1.02 - e) / .3 + .0), h)
    h = np.where((e >= 1.0) & (e < 1.3), np.maximum(h, y + (e - 1.0) * 6), h)
    shore = np.minimum(shore, e)
held = np.zeros(h.shape, "f4")
for name, x, z, y, r, kind in PLACES:
    e = np.hypot(X - x, Z - z)
    h = np.clip(h, y - .42 * np.maximum(e - r, 0), y + .42 * np.maximum(e - r, 0))
    held = np.maximum(held, 1 - step(r, r + 60, e))
h = np.where(inside, h, h + (gaussian_filter(h, 1.2) - h) * (1 - step(1.2, 2.2, near.repeat(2, 0).repeat(2, 1)[:H, :W])))

# ---- Roads: each finds its own way, along the slopes and round the water, on squares of 32 m
land = json.load(open(OUT / "land.json"))
K = 4
g = h[::K, ::K]
gx, gz = X[::K, ::K], Z[::K, ::K]
rows, cols = g.shape
toll = np.where(shore[::K, ::K] < 1.12, 60., 0.)
stay = [(20, -600, 60)] + [(s[0], s[1], s[3] + 24) for s in land["sites"].values()] + [(x, z, r + 14) for x, z, r in land["arenas"]] + [(330, 20, 215)] + [(b[1], b[3], 16) for b in land["buildings"]]
for x, z, r in stay:
    toll += np.where(np.hypot(gx - x, gz - z) < r, 14., 0.)
for x, z in GATES.values():
    toll = np.where(np.hypot(gx - x, gz - z) < 40, 0, toll)
wander = 1 + .5 * np.abs(noise(gx, gz, 300, 90))
src, dst, cost = [], [], []
ids = np.arange(rows * cols).reshape(rows, cols)
for a, b in ((0, 1), (1, 0), (1, 1), (1, -1), (1, 2), (2, 1), (1, -2), (2, -1)):
    p = (slice(0, rows - a), slice(max(-b, 0), cols - max(b, 0)))
    q = (slice(a, rows), slice(max(b, 0), cols - max(-b, 0)))
    l = math.hypot(a, b) * M * K
    s = np.abs(g[p] - g[q]) / l
    c = l * ((wander[p] + wander[q]) / 2 + (s / .09) ** 2 + (toll[p] + toll[q]) / 2)
    src += [ids[p].ravel(), ids[q].ravel()]
    dst += [ids[q].ravel(), ids[p].ravel()]
    cost += [c.ravel()] * 2
src, dst, cost = np.concatenate(src), np.concatenate(dst), np.concatenate(cost)
spot = lambda x, z: int(round((z + HZ) / (M * K))) * cols + int(round((x + HX) / (M * K)))
used = np.zeros(rows * cols, bool)
for l in land["paths"][:12]:
    q = np.array(l)
    for a, b in zip(q, q[1:]):
        for t in np.linspace(0, 1, int(np.hypot(*(b - a)) / 12) + 2):
            used[spot(*(a + (b - a) * t))] = True
kaltental = (np.maximum(np.abs(gx), np.abs(gz)) < HALF + 40).ravel()
# The glacier's mouth and the way up to it stay as they are
lair = (np.hypot(gx - 20, gz + 610) < 190).ravel()
ways = []
for a, b in ROADS:
    # A road that is already there is cheaper than a new one beside it
    c = cost * np.where(used[src] & used[dst], .3, 1) + 4000. * (lair[src] | lair[dst] if a in GATES else kaltental[src])
    dist, prev = dijkstra(coo_matrix((c, (src, dst)), (rows * cols,) * 2).tocsr(), indices=spot(*AT[a]), return_predecessors=True)
    k, line = spot(*AT[b]), []
    while k >= 0:
        line.append(k)
        k = prev[k]
    line = line[::-1]
    fresh = [k for k in range(len(line)) if not used[line[k]]]
    used[line] = True
    # Only what is new is built, from the fork to the fork; stretches in between belong to the older road
    runs, start = [], None
    for k in range(len(line)):
        if k in set(fresh):
            start = max(k - 1, 0) if start is None else start
        elif start is not None:
            runs.append((start, k))
            start = None
    if start is not None:
        runs.append((start, len(line) - 1))
    for s, e in runs:
        p = np.array([[gx.flat[line[k]], gz.flat[line[k]]] for k in range(s, e + 1)], float)
        if len(p) < 2:
            continue
        if s == 0 and a in GATES:
            p[0] = GATES[a]
        t = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
        q = np.stack([np.interp(np.arange(0, t[-1] + .01, 4.), t, p[:, k]) for k in (0, 1)], -1)
        r = np.stack([gaussian_filter1d(q[:, k], 9, mode="nearest") for k in (0, 1)], -1)
        fade = np.minimum(np.arange(len(q)), np.arange(len(q))[::-1])[:, None] / 16.
        q = q + (r - q) * np.clip(fade, 0, 1)
        t = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
        ways.append(np.stack([np.interp(np.linspace(0, t[-1], max(int(round(t[-1] / 4)), 2) + 1), t, q[:, k]) for k in (0, 1)], -1))
print("roads", len(ways), "km", round(sum(len(w) for w in ways) * 4 / 1000, 1))


def read(x, z):
    """The ground as it is now, inside the valley and outside."""
    v = map_coordinates(valley, [np.clip(z + HALF, 0, N - 1), np.clip(x + HALF, 0, N - 1)], order=1)
    o = map_coordinates(h, [np.clip((z + HZ) / M, 0, H - 1), np.clip((x + HX) / M, 0, W - 1)], order=1)
    return np.where(np.maximum(np.abs(x), np.abs(z)) < HALF, v, o)


old = valley.copy()
first = valley.copy()
for turn in range(2):
    P, G = [], []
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
        P.append(l)
        G.append(s)
    P, G = np.vstack(P), np.concatenate(G)
    tree = cKDTree(P)
    d, i = tree.query(np.stack([X.ravel(), Z.ravel()], -1), distance_upper_bound=150)
    m = np.isfinite(d).reshape(h.shape)
    dd, gg = d.reshape(h.shape)[m], G[np.minimum(i, len(G) - 1)].reshape(h.shape)[m]
    free = np.maximum(dd - 10, 0)
    h[m] = np.clip(h[m], gg - .62 * free, gg + .80 * free)
    vz, vx = np.mgrid[0:N, 0:N].astype("f4") - HALF
    d, i = tree.query(np.stack([vx.ravel(), vz.ravel()], -1), distance_upper_bound=90)
    m = np.isfinite(d).reshape(N, N)
    dd, gg = d.reshape(N, N)[m], G[np.minimum(i, len(G) - 1)].reshape(N, N)[m]
    free = np.maximum(dd - 4.5, 0)
    # Beside the roads that were there before, nothing moves
    near_old = np.full((N, N), True)
    for l in land["paths"][:12]:
        q = np.array(l)
        t = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
        q = np.stack([np.interp(np.arange(0, t[-1], 2.), t, q[:, k]) for k in (0, 1)], -1)
        near_old[(cKDTree(q).query(np.stack([vx.ravel(), vz.ravel()], -1), distance_upper_bound=4)[0] < 4).reshape(N, N)] = False
    for x, z, r in stay:
        near_old[np.hypot(vx - x, vz - z) < r - (8 if r > 20 else 6)] = False
    new = valley.copy()
    new[m] = np.clip(valley[m], gg - .62 * free, gg + .80 * free)
    valley = np.where(near_old, new, valley)
valley = np.where(np.abs(valley - first) > .01, gaussian_filter(valley, 1.2), valley).astype("f4")
h[inside] = valley[(Z[inside] + HALF).astype(int), (X[inside] + HALF).astype(int)]
grade = np.concatenate([np.abs(np.diff(read(l[:, 0], l[:, 1]))) / 4 for l in ways])
print("steepest road", grade.max().round(2), np.percentile(grade, 99).round(2), "valley changed", int((np.abs(valley - first) > .05).sum()), "m2")

# ---- What grows and what is bare
sz, sx = np.gradient(gaussian_filter(h, 1), M)
slope = np.hypot(sx, sz)
d, i = cKDTree(P).query(np.stack([X.ravel(), Z.ravel()], -1), distance_upper_bound=60)
nearest = np.minimum(i, len(P) - 1)
starts = np.cumsum([0] + [len(l) for l in ways])
T = np.vstack([np.gradient(l, axis=0) for l in ways])
off = np.stack([X.ravel(), Z.ravel()], -1) - P[nearest]
sign = np.where(T[nearest, 0] * off[:, 1] - T[nearest, 1] * off[:, 0] < 0, -1, 1)
d = np.where(np.isfinite(d), d, 60).reshape(h.shape)
sign = sign.reshape(h.shape)
high = h - gaussian_filter(np.minimum(h, 420), 60)
wood = np.clip(.56 + fbm(X, Z, 520, 4, 100) * .40 - step(430, 640, h) * .9, 0, 1) * (1 - step(.75, 1.05, slope)) * (1 - held)
wood = wood * step(10, 20, d) * step(1.04, 1.12, shore)
crag = np.clip(step(.42, 1.0, slope) + step(620, 900, h) * .5, 0, 1) * step(12, 60, d) * (1 - held)
water = np.clip((1.16 - shore) / .32, 0, 1)
mask = np.dstack([np.clip(128 + d * sign * 2, 0, 255), wood * 255, np.where(water > 0, 128 - water * 128, 128 + crag * 127), np.clip(d * 4, 0, 255)])
Image.fromarray(mask.round().astype("u1"), "RGBA").save(OUT / "wide_m.bin", "PNG")
np.clip(h, .5, None).astype("<f2").tofile(OUT / "wide_h.bin")

# ---- The small shapes: hummocks, banks and stones under the snow, the same every 512 m
S = 512
f = np.hypot(*np.meshgrid(np.fft.fftfreq(S) * S, np.fft.fftfreq(S) * S))
a = np.fft.fft2(rng.normal(0, 1, (S, S))) * np.where((f > 9) & (f < 150), 1 / np.maximum(f, 1) ** 1.55, 0)
a = np.real(np.fft.ifft2(a))
(a / np.abs(a).max()).astype("<f4").tofile(OUT / "detail.bin")

# ---- The valley where the new roads run: trees and stones out of the way, and everything else set on the new ground
way = cKDTree(P)
for name, clear in (("trees.bin", 6.0), ("rocks.bin", 6.5)):
    s = np.fromfile(OUT / name, "<f4").reshape(-1, 6)
    a, b = np.clip((s[:, 2] + HALF).round().astype(int), 0, N - 1), np.clip((s[:, 0] + HALF).round().astype(int), 0, N - 1)
    s[:, 1] += valley[a, b] - old[a, b]
    keep = way.query(s[:, [0, 2]])[0] > clear
    print(name, "taken away", int((~keep).sum()))
    s[keep].astype("<f4").tofile(OUT / name)
for b in land["buildings"] + land["props"]:
    a, c = int(np.clip(round(b[3] + HALF), 0, N - 1)), int(np.clip(round(b[1] + HALF), 0, N - 1))
    b[2] = round(float(b[2] + valley[a, c] - old[a, c]), 3)
land["buildings"] = [b for b in land["buildings"] if b[0] in ("shrine", "inn", "manor", "church", "abbey") or way.query([b[1], b[3]])[0] > 4]
land["props"] = [b for b in land["props"] if way.query([b[1], b[3]])[0] > 3]
land["paths"] = land["paths"][:12]
for l in ways:
    q = l[np.maximum(np.abs(l[:, 0]), np.abs(l[:, 1])) < HALF + 6]
    if len(q) > 3:
        land["paths"].append([[round(float(x), 1), round(float(z), 1)] for x, z in np.vstack([q[::2], q[-1:]])])
json.dump(land, open(OUT / "land.json", "w"))
valley.astype("<f4").tofile(OUT / "height.bin")


# ---- What people have built
def lay(name, x, z, r, kind, seed):
    """Houses along the roads with their doors to them, what belongs to such a place in the middle, and the bell at the way in.
    Rows are [name, x, z, turn], and [name, x, z, turn, size, child] for scanned things."""
    q = np.random.default_rng(seed)
    out, taken = [], []
    here = P[np.hypot(P[:, 0] - x, P[:, 1] - z) < r + 30]
    road_ = cKDTree(here)
    face = lambda a, b, c, d: round(math.atan2(c - a, d - b), 3)

    def put(n, a, b, turn, wide=8., gap=4., *more):
        if road_.query([a, b])[0] < gap or any(math.hypot(a - t[0], b - t[1]) < wide + t[2] for t in taken):
            return False
        taken.append((a, b, wide))
        out.append([n, round(a, 2), round(b, 2), round(turn, 3), *more])
        return True

    def at_road(n, wide, gap, lo=0., hi=1.):
        """The free place beside a road that lies nearest to the middle."""
        for k in np.argsort(np.hypot(here[:, 0] - x, here[:, 1] - z) + q.uniform(0, 14, len(here))):
            a, b = here[k]
            if not lo * r <= math.hypot(a - x, b - z) <= hi * r:
                continue
            t = here[min(k + 1, len(here) - 1)] - here[max(k - 1, 0)]
            if np.hypot(*t) > 20 or np.hypot(*t) < .1:
                continue
            t = t / np.hypot(*t)
            for side in q.permutation([-1, 1]):
                c, d = a - t[1] * side * gap, b + t[0] * side * gap
                if math.hypot(c - x, d - z) < r + 4 and put(n, c, d, face(c, d, a, b) + q.normal(0, .05), wide, gap - 3):
                    return True
        return False

    # The bell first: somebody who comes looks for it
    at_road("bell", 5, 7.5, .5, 1.)
    bell = [out[-1][1], out[-1][2]]
    out.clear()
    many = {"town": 40, "village": 19, "hamlet": 9, "mine": 9, "farm": 3, "burnt": 5, "abbey": 4, "fort": 0, "ruin": 0}[kind]
    if kind in ("town", "village"):
        at_road("inn", 11, 14, 0, .6)
        at_road("church", 15, 21, 0, .9)
        at_road("smithy", 9, 12, 0, .8)
    if kind == "town":
        at_road("manor", 11, 15, 0, .7)
    if kind == "farm":
        at_road("farm", 11, 16)
    if kind == "abbey":
        a, b = x + 26, z - 30
        for turn in range(12):
            c, d = x + math.cos(turn * .52) * 40, z + math.sin(turn * .52) * 40
            if put("abbey", c, d, face(c, d, x, z), 24, 14):
                break
    if kind == "mine":
        at_road("smithy", 9, 12)
        for k in range(3):
            out.append(["mine_frame", round(x - 40, 2), round(z - 34 - k, 2), 0])
        taken.append((x - 40, z - 35, 6))
    if kind == "burnt":
        for k in range(13):
            at_road("ruin", 7.5, 11.5)
    if kind in ("fort", "ruin"):
        c = here[np.argmin(np.hypot(here[:, 0] - x, here[:, 1] - z))]
        n = 10 if kind == "fort" else 7
        for k in range(n):
            a = k / 10 * math.tau + .16
            e, f = x + math.cos(a) * 40, z + math.sin(a) * 40
            if road_.query([e, f])[0] > 13:
                out.append(["modular_fort_01", round(e, 2), round(f, 2), round(math.pi / 2 - a, 3), 1.5, 6])
                taken.append((e, f, 11))
        # A palisade from tower to tower, open where the road goes through
        towers = [(o[1], o[2]) for o in out]
        for i, (a, b) in enumerate(towers if kind == "fort" else []):
            c, d = towers[(i + 1) % len(towers)]
            long = math.hypot(c - a, d - b)
            n = int((long - 9) / 3.5)
            for k in range(n if long < 60 else 0):
                u = .5 + (k + .5 - n / 2) * 3.5 / long
                e, f = a + (c - a) * u, b + (d - b) * u
                if road_.query([e, f])[0] > 5:
                    out.append(["palisade", round(e, 2), round(f, 2), round(math.atan2(d - b, c - a) * -1, 3)])
        for k in range(7):
            a = q.uniform(0, math.tau)
            put("tent" if kind == "fort" else "ruin", x + math.cos(a) * 24, z + math.sin(a) * 24, face(x + math.cos(a) * 24, z + math.sin(a) * 24, x, z), 5.5, 6)
    for k in range(many):
        n = str(q.choice(["house_a", "house_b", "house_c", "house_d"]))
        if not at_road(n, 8.2, 12.5 + q.uniform(-1, 1.5)):
            # No room beside the road: a second row behind the first
            for turn in range(60):
                a, e = q.uniform(0, math.tau), r * math.sqrt(q.uniform(.05, .95))
                c, d = x + math.cos(a) * e, z + math.sin(a) * e
                near = here[road_.query([c, d])[1]]
                if put(n, c, d, face(c, d, *near), 9.5, 11):
                    break
    for k in range(400):
        a, e = q.uniform(0, math.tau), q.uniform(3, 15)
        if put("fire", x + math.cos(a) * e, z + math.sin(a) * e, 0, 2.5, 4.5):
            break
    for k in range(5, len(here) - 1, 8 if kind in ("town", "village") else 15):
        a, b = here[k]
        t = here[k + 1] - here[k - 1]
        if .1 < np.hypot(*t) < 20 and math.hypot(a - x, b - z) < r + 12:
            t = t / np.hypot(*t) * (3.6 if (k // 8) % 2 else -3.6)
            put("torch", a - t[1], b + t[0], 0, .8, 3.0)
    small = [("woodpile", 1.8, None), ("wooden_barrels_01", 1.3, 1.), ("wine_barrel_01", .8, 1.), ("wooden_crate_02", .9, 1.), ("wooden_crate_01", .9, 1.), ("wooden_bucket_01", .5, 1.), ("fence", 2.4, None), ("stone_wall", 2.4, None), ("grave", 1.2, None)]
    homes = [o for o in out if o[0].startswith("house") or o[0] in ("inn", "smithy", "farm")]
    for h_ in homes:
        for k in range(3):
            n, w_, s_ = small[int(q.integers(0, 8))]
            a = h_[3] + q.choice([-1, 1]) * q.uniform(1.1, 2.0)
            e = q.uniform(7.2, 9.6)
            c, d = h_[1] + math.sin(a) * e, h_[2] + math.cos(a) * e
            if road_.query([c, d])[0] > 3.6 and all(math.hypot(c - t[0], d - t[1]) > w_ + (t[2] * .72 if t[2] > 4 else t[2]) for t in taken):
                taken.append((c, d, w_))
                out.append([n, round(c, 2), round(d, 2), round(float(q.uniform(0, 6.28)) if s_ else round(h_[3] + math.pi / 2 * int(q.integers(0, 2)), 3), 3)] + ([1., -1] if s_ else []))
    return out, bell


built = [lay(n, x, z, r, k, 300 + i) for i, (n, x, z, y, r, k) in enumerate(PLACES)]
print("things built", [len(b[0]) for b in built])
json.dump({"places": [[n, x, float(y), z, r, k, *built[i]] for i, (n, x, z, y, r, k) in enumerate(PLACES)], "lakes": LAKES, "roads": [[[round(float(x), 1), round(float(z), 1)] for x, z in np.vstack([l[::4], l[-1:]])] for l in ways]}, open(OUT / "wide.json", "w"))

# ---- A drawn map of all of it
light = np.clip(.62 - (sx * .62 + sz * .5) * .62, .08, 1.05)[..., None]
m = light * (214, 219, 226)
m = m * (1 - wood[..., None] * .62) + np.array([28, 38, 40]) * wood[..., None] * .62
m[shore < 1.0] = (120, 146, 162)
m[np.hypot(X - 330, Z - 20) < 172] = (120, 146, 162)
r = (1 - step(5, 13, d))[..., None]
m = m * (1 - r * .75) + np.array([104, 74, 48]) * r * .75
Image.fromarray(np.clip(m, 0, 255).astype("u1")).save(OUT / "wide_map.jpg", quality=88)
print("done: height", h.min().round(1), h.max().round(1), "forest", round(float((wood > .3).mean()), 2), "steep", round(float((slope > 1).mean()), 2))
