"""No road on steep land: the paths of the valley that ran straight up a wall go round in bends, and the bed of every road is levelled.

Run after make_falls.py and make_sides.py, and before make_roads.py and clear_roads.py. Reads and writes game/assets/land/: height.bin,
mask.png, trees.bin, rocks.bin, land.json, wide.json, wide_h.bin, wide_m.bin. --out=folder writes there instead. The numbers of paths
and roads stay what they are. It may be run again: a road that is gentle already is left alone.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree

LAND = Path(__file__).resolve().parent.parent / "game/assets/land"
OUT = next((Path(a[6:]) for a in sys.argv if a.startswith("--out=")), LAND)
N, HALF, SEAM = 1537, 768, 32.0     # SEAM as in terrain.gd: over so many metres the valley passes into the country
S, HX = 3841, 15360.0
CLIMB = .15                         # no cart climbs steeper
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
Image.MAX_IMAGE_PIXELS = None

land, wide = (json.loads((LAND / f).read_text("utf8")) for f in ("land.json", "wide.json"))
valley = np.fromfile(LAND / "height.bin", "<f4").reshape(N, N)
far = np.fromfile(LAND / "wide_h.bin", "<f2").reshape(S, S).astype("f4")
first, first_far = valley.copy(), far.copy()

# What gets a new course: path of the valley, from where, over which places, to where; and the road of the country that goes on from it
NEW = [(4, [(66, -156), (212, -376)], None), (5, [(126, -470), (22, -585)], None), (7, [(-304, 404), (-430, 455)], None), (8, [(556, -66), (556, -318)], None),
       (8, [(549, 120), (556, -66)], None), (10, [(-590, -96), (-405, -21)], None), (12, [(-10, 440), (18, 960)], 0), (16, [(-590, -96), (-960, 97)], 4)]
# Level places: they keep their ground
KEEP = [(s[0], s[1], s[3]) for s in land["sites"].values()] + [tuple(a) for a in land["arenas"]] + [(c[1], c[3], 25) for c in land["camps"]] + [(s[1], s[3], 7) for s in land["shrines"]]


def read(x, z):
    """The ground as the game works it out."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    v = map_coordinates(valley, [np.clip(z + HALF, 0, N - 1), np.clip(x + HALF, 0, N - 1)], order=1)
    o = map_coordinates(far, [(z + HX) / 8, (x + HX) / 8], order=3, mode="nearest", prefilter=False)
    return v + (o - v) * step(0, SEAM, np.maximum(np.abs(x), np.abs(z)) - HALF)


def even(l, gap=2.0):
    p = np.array(l, float)[:, :2]
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    u = np.linspace(0, t[-1], max(int(round(t[-1] / gap)), 2) + 1)
    return np.stack([np.interp(u, t, p[:, k]) for k in (0, 1)], -1)


# ---- A gentle way over the ground: squares of 8 m, and at every one the direction one comes in, so that bends have to be worth it
C, R = 8.0, 984.0
side = int(2 * R / C) + 1
gx, gz = np.meshgrid(np.arange(side) * C - R, np.arange(side) * C - R)
WAYS = [(1, 0), (2, 1), (1, 1), (1, 2), (0, 1), (-1, 2), (-1, 1), (-2, 1), (-1, 0), (-2, -1), (-1, -1), (-1, -2), (0, -1), (1, -2), (1, -1), (2, -1)]
TURN = [0, 1.5, 6, 22, 60]


def seek(stops, ends, others):
    """The cheapest course from the first stop to the last. Where a road is already, it is cheaper to follow that."""
    a, b = np.array(stops[0], float), np.array(stops[-1], float)
    lo, hi = np.minimum(a, b) - 230, np.maximum(a, b) + 230
    box = (gx >= lo[0]) & (gx <= hi[0]) & (gz >= lo[1]) & (gz <= hi[1])
    ground = gaussian_filter(read(gx.ravel(), gz.ravel()).reshape(gx.shape), .7)
    toll = np.where((np.hypot(gx - 330, gz - 20) < 196) | (np.hypot(gx - 232, gz + 222) < 62), 40., 0.)
    for x, z, r in KEEP:
        if min(math.dist((x, z), q) for q in ends) > r + 8:
            toll += np.where(np.hypot(gx - x, gz - z) < r + 8, 8., 0.)
    for h in land["buildings"]:
        if min(math.dist((h[1], h[3]), q) for q in ends) > 34:
            toll += np.where(np.hypot(gx - h[1], gz - h[3]) < 12, 8., 0.)
    gy, gxx = np.gradient(ground, C)
    net = cKDTree(np.vstack(others))
    there = net.query(np.stack([gx.ravel(), gz.ravel()], -1))[0].reshape(gx.shape) < 6
    ids = np.full(box.shape, -1)
    ids[box] = np.arange(box.sum())
    n = int(box.sum())
    src, dst, cost = [], [], []
    for d, (u, v) in enumerate(WAYS):
        p = (slice(max(-v, 0), side - max(v, 0)), slice(max(-u, 0), side - max(u, 0)))
        q = (slice(max(v, 0), side - max(-v, 0)), slice(max(u, 0), side - max(-u, 0)))
        ok = box[p] & box[q]
        l = math.hypot(u, v) * C
        s = np.abs(ground[p] - ground[q])[ok] / l
        across = np.abs(gxx[p] * -v + gy[p] * u)[ok] / math.hypot(u, v)
        c = l * (1 + (s / .14) ** 2 + (np.maximum(s - CLIMB, 0) / .02) ** 2 + (across / .5) ** 2 + (toll[p] + toll[q])[ok] / 2)
        c = np.where((there[p] & there[q])[ok], c * .45, c)
        for turn in range(-4, 5):
            src.append(ids[p][ok] * 16 + (d + turn) % 16)
            dst.append(ids[q][ok] * 16 + d)
            cost.append(c + TURN[abs(turn)])
    m = coo_matrix((np.concatenate(cost), (np.concatenate(src), np.concatenate(dst))), (n * 16,) * 2).tocsr()
    at = lambda p: ids[int(round((p[1] + R) / C)), int(round((p[0] + R) / C))]
    dist, prev, _ = dijkstra(m, indices=[at(a) * 16 + k for k in range(16)], return_predecessors=True, min_only=True)
    k, line = at(b) * 16 + int(np.argmin(dist[at(b) * 16:at(b) * 16 + 16])), []
    while k >= 0:
        line.append((gx[box][k // 16], gz[box][k // 16]))
        k = prev[k]
    p = even([a, *line[::-1][1:-1], b], 2.0)
    d, i = net.query(p)
    d[[0, -1]] = 99
    p = np.where((d < 11)[:, None], net.data[i], p)
    r = np.stack([gaussian_filter1d(p[:, k], 7, mode="nearest") for k in (0, 1)], -1)
    fade = np.clip(np.minimum(np.arange(len(p)), np.arange(len(p))[::-1])[:, None] / 16., 0, 1)
    return even(p + (r - p) * fade, 2.0)


def worst(l):
    y = read(*even(l, 2.0).T)
    return float(np.abs(y[6:] - y[:-6]).max() / 12) if len(y) > 7 else 0.0


gone = []
# Two roads ended at the steep path that is no more: now they run into each other
if math.dist(land["paths"][6][-1], (164, -320)) > 1:
    land["paths"][6] += [[wide["roads"][2][0][0], wide["roads"][2][0][1]], [164, -320]]
for path, stops, road in NEW:
    old = np.array(land["paths"][path], float)
    i, j = (int(np.argmin(np.hypot(*(old - s).T))) for s in (stops[0], stops[-1]))
    if road is not None:
        old = np.array(wide["roads"][road], float)
        i, j = 0, int(np.argmin(np.hypot(*(old - stops[-1]).T)))
        stops = [tuple(old[0]), tuple(old[j])]
    if worst(old[i:j + 1]) < CLIMB + .04:
        continue
    others = [even(l) for k, l in enumerate(land["paths"][:12]) if k != path] + [even(wide["roads"][k]) for k in (0, 1, 2, 3, 4) if k != road]
    way = seek(stops, stops, others)
    print("path", path, "was", round(len(even(old[i:j + 1])) * 2), "m, steepest", round(worst(old[i:j + 1]), 2), "-> on its new course", len(way) * 2, "m,", round(worst(way), 2), "before it is levelled")
    gone.append(even(old[i:j + 1]))
    if road is None:
        land["paths"][path] = [[round(float(x), 1), round(float(z), 1)] for x, z in np.vstack([old[:i], way[::4], way[-1:], old[j + 1:]])]
    else:
        wide["roads"][road] = [[round(float(x), 1), round(float(z), 1)] for x, z in np.vstack([way[::8], old[j:]])]
        inner = np.vstack([way[::4], old[j:]])
        land["paths"][path] = [[round(float(x), 1), round(float(z), 1)] for x, z in inner[np.maximum(*np.abs(inner).T) < HALF + 6]]

# ---- The bed of every road: a profile that no cart fears, pinned to the level places it crosses
lines = [even(l) for l in land["paths"][:12] + wide["roads"]]
close = lambda l: np.maximum(*np.abs(l).T) < HALF + 200


def profile(l):
    y = read(*l.T)
    held = np.zeros(len(l), bool)
    for x, z, r in KEEP:
        held |= np.hypot(l[:, 0] - x, l[:, 1] - z) < r - 1
    held[[0, -1]] = True
    s = np.where(held, y, gaussian_filter1d(y, 7, mode="nearest"))
    top = CLIMB * math.dist(l[0], l[1])
    for _ in range(30000):
        bad = np.diff(s)
        over = np.clip(np.abs(bad) - top, 0, None) * np.sign(bad) * .5
        if np.abs(over).max() < .002:
            break
        s[:-1] += over
        s[1:] -= over
        s = np.where(held, y, s)
    return np.where(held, y, s)


# How high and how deep the ground may lie beside a road: banks near it, and further off whatever the mountain likes
cut = lambda free: .75 * free + np.maximum(free - 9, 0) ** 2 * .10
fill = lambda free: .60 * free + np.maximum(free - 14, 0) ** 2 * .04


def carve(P, G):
    """Cuts and fills under the points P to the heights G: a level bed, and banks that lie."""
    global valley, far
    tree = cKDTree(P)
    lo, hi = np.floor(P.min(0)) - 90, np.ceil(P.max(0)) + 90
    a, b = np.clip(lo + HALF, 0, N).astype(int), np.clip(hi + HALF, 0, N).astype(int)
    if (b > a).all():
        # In the seam the valley's edge is drawn out over the country: there it has to have the height the road has further out
        beyond = np.maximum(*np.abs(P).T)
        near = (beyond > HALF) & (beyond < HALF + SEAM)
        Pv, Gv = np.vstack([P, np.clip(P[near], -HALF, HALF)]), np.r_[G, G[near]]
        z, x = np.mgrid[a[1]:b[1], a[0]:b[0]].astype("f4") - HALF
        d, i = cKDTree(Pv).query(np.stack([x.ravel(), z.ravel()], -1), distance_upper_bound=90)
        ok = np.isfinite(d)
        free, g = np.maximum(d - 4.5, 0), Gv[np.minimum(i, len(Gv) - 1)]
        for kx, kz, r in KEEP:
            ok &= np.hypot(x.ravel() - kx, z.ravel() - kz) > r - 1
        for h in land["buildings"]:
            ok &= np.hypot(x.ravel() - h[1], z.ravel() - h[3]) > 5
        v = valley[a[1]:b[1], a[0]:b[0]].ravel()
        valley[a[1]:b[1], a[0]:b[0]] = np.where(ok, np.clip(v, g - fill(free), g + cut(free)), v).reshape(z.shape)
    a, b = np.clip((lo + HX) / 8, 0, S).astype(int), np.clip((hi + HX) / 8 + 1, 0, S).astype(int)
    z, x = np.mgrid[a[1]:b[1], a[0]:b[0]] * 8.0 - HX
    d, i = tree.query(np.stack([x.ravel(), z.ravel()], -1), distance_upper_bound=90)
    ok = np.isfinite(d) & (np.maximum(np.abs(x), np.abs(z)).ravel() > HALF)
    free, g = np.maximum(d - 10, 0), G[np.minimum(i, len(G) - 1)]
    v = far[a[1]:b[1], a[0]:b[0]].ravel()
    far[a[1]:b[1], a[0]:b[0]] = np.where(ok, np.clip(v, g - fill(free), g + cut(free)), v).reshape(z.shape)


for turn in range(3):
    for l in lines:
        y = read(*l.T)
        c = np.abs(y[6:] - y[:-6]) / 12
        t = np.gradient(l, axis=0)
        t /= np.maximum(np.hypot(*t.T), 1e-6)[:, None]
        tilt = np.abs(read(l[:, 0] - t[:, 1] * 3, l[:, 1] + t[:, 0] * 3) - read(l[:, 0] + t[:, 1] * 3, l[:, 1] - t[:, 0] * 3)) / 6
        bad = np.r_[np.zeros(3, bool), c > CLIMB + .015, np.zeros(3, bool)] | (tilt > .14)
        if not bad.any():
            continue
        # Only so much of the road as it takes to come up gently
        near = np.zeros(len(l), bool)
        for k in np.flatnonzero(bad):
            near[max(k - 90, 0):k + 91] = True
        edge = np.flatnonzero(np.diff(np.r_[0, near.astype(int), 0]))
        for a, b in zip(edge[::2], edge[1::2]):
            if b - a > 8:
                carve(l[a:b], profile(l[a:b]))
moved = np.abs(valley - first) > .03
soft = gaussian_filter(valley, 1.0)
for x, z, r in KEEP:
    vz, vx = np.ogrid[0:N, 0:N]
    moved[np.hypot(vx - HALF - x, vz - HALF - z) < r] = False
valley = np.where(moved, soft, valley).astype("f4")
print("ground moved: %d m2 of the valley, by at most %.1f m; %d squares outside" % (moved.sum(), np.abs(valley - first).max(), (np.abs(far - first_far) > .05).sum()))

# ---- Everything that stands on it
P = np.vstack([even(l, 1.0) for l in land["paths"]])
way = cKDTree(P)
shift = valley - first
cell = lambda x, z: (np.clip(np.round(np.asarray(z) + HALF).astype(int), 0, N - 1), np.clip(np.round(np.asarray(x) + HALF).astype(int), 0, N - 1))
for name, clear in (("trees.bin", 5.0), ("rocks.bin", 6.0)):
    s = np.fromfile(LAND / name, "<f4").reshape(-1, 6)
    s[:, 1] += shift[cell(s[:, 0], s[:, 2])]
    keep = way.query(s[:, [0, 2]])[0] > clear
    print(name, "in the way", int((~keep).sum()), "of", len(s))
    s[keep].astype("<f4").tofile(OUT / name)
for b in land["buildings"] + land["props"]:
    b[2] = round(float(b[2] + shift[cell(b[1], b[3])]), 3)
for b in land["shrines"] + land["camps"]:
    b[2] = round(float(b[2] + shift[cell(b[1], b[3])]), 2)
if gone:
    left = cKDTree(np.vstack(gone))
    old = len(land["lamps"])
    keep = [b for b in land["lamps"] if left.query([b[0], b[2]])[0] > 7 or way.query([b[0], b[2]])[0] < 5]
    keep = [b for b in keep if way.query([b[0], b[2]])[0] > 1.8]
    lit = [(b[0], b[2]) for b in keep]
    for l in land["paths"][:12]:
        l = even(l)
        t = np.gradient(l, axis=0)
        t /= np.maximum(np.hypot(*t.T), 1e-6)[:, None]
        for k in range(20, len(l) - 4, 38):
            for q in (1, -1):
                x, z = l[k][0] - t[k][1] * 3.4 * q, l[k][1] + t[k][0] * 3.4 * q
                if min(math.dist((x, z), o) for o in lit) > 60 and way.query([x, z])[0] > 3 and math.dist((x, z), (0, 300)) > 95:
                    keep.append([round(float(x), 1), 0, round(float(z), 1)])
                    lit.append((x, z))
                    break
    for b in keep:
        b[1] = round(float(valley[cell(b[0], b[2])]), 2)
    land["lamps"] = keep
    print("lanterns", old, "->", len(keep))
else:
    for b in land["lamps"]:
        b[1] = round(float(b[1] + shift[cell(b[0], b[2])]), 2)

# ---- Where the ground is trodden, in the valley and outside
mask = np.asarray(Image.open(LAND / "mask.png")).copy()
if gone:
    vz, vx = np.mgrid[0:N, 0:N].astype("f4") - HALF
    at = np.stack([vx.ravel(), vz.ravel()], -1)
    d = way.query(at, distance_upper_bound=8)[0].reshape(N, N)
    was = cKDTree(np.vstack(gone)).query(at, distance_upper_bound=8)[0].reshape(N, N)
    places = np.full((N, N), False)
    for x, z, r in KEEP:
        places |= np.hypot(vx - x, vz - z) < r * .8 + 8
    red = np.where((was < 6) & ~places, 0, mask[..., 0])
    mask[..., 0] = np.maximum(red, (255 * np.maximum(1 - step(1.2, 4.2, np.minimum(d, 8)), 0)).astype("u1"))
    Image.fromarray(mask).save(OUT / "mask.png")
    m = np.asarray(Image.open(LAND / "wide_m.bin")).copy()
    a = int((HX - 1120) / 8)
    b = S - a
    z, x = np.mgrid[a:b, a:b] * 8.0 - HX
    q = [even(l, 1.0) for l in wide["roads"]]
    q = [l for l in q if close(l).any()]
    pts, dirs = np.vstack(q), np.vstack([np.gradient(l, axis=0) for l in q])
    d, i = cKDTree(pts).query(np.stack([x.ravel(), z.ravel()], -1), distance_upper_bound=64)
    i = np.minimum(i, len(pts) - 1)
    off = np.stack([x.ravel(), z.ravel()], -1) - pts[i]
    sign = np.where(dirs[i, 0] * off[:, 1] - dirs[i, 1] * off[:, 0] < 0, -1, 1)
    d = np.where(np.isfinite(d), d, 64)
    out = (np.maximum(np.abs(x), np.abs(z)) > HALF - 16).ravel()
    w = m[a:b, a:b].reshape(-1, 4).astype("f4")
    w[:, 0] = np.where(out, np.clip(128 + d * sign * 2, 0, 255), w[:, 0])
    w[:, 1] = np.where(out, w[:, 1] * step(10, 20, d), w[:, 1])
    w[:, 2] = np.where(out & (w[:, 2] > 128), 128 + (w[:, 2] - 128) * step(12, 40, d), w[:, 2])
    w[:, 3] = np.where(out, np.clip(d * 4, 0, 255), w[:, 3])
    m[a:b, a:b] = w.round().astype("u1").reshape(b - a, b - a, 4)
    Image.fromarray(m, "RGBA").save(OUT / "wide_m.bin", "PNG")
valley.astype("<f4").tofile(OUT / "height.bin")
np.clip(far, .5, None).astype("<f2").tofile(OUT / "wide_h.bin")
(OUT / "land.json").write_text(json.dumps(land), "utf8")
(OUT / "wide.json").write_text(json.dumps(wide), "utf8")
steep = [(round(worst(l), 2), i, tuple(l[len(l) // 2].round())) for i, l in enumerate(lines)]
print("steepest now", sorted(steep, reverse=True)[:12])
