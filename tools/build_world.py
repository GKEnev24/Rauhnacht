"""Builds the valley of Hollowpine: heightmap, ground mask and every placed object.

This file is the single source for *where things are*. It writes, into game/assets/world:
  height.bin    float32 heights, (N+1) x (N+1), row-major in z then x, 1 m apart
  ground.png    R = trodden path, G = rock, B = tree shade, A = distance from play area / 50 m
  layout.json   paths, lamps, houses, props, trees, spots used by the story

Coordinates are Godot's: +x east, +z south, y up. The village square is the origin.
Run:  python tools/build_world.py [preview.png]
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, label

OUT = Path(__file__).resolve().parent.parent / "game" / "assets" / "world"
N = 400
X0, Z0 = -200, -250
xs, zs = np.meshgrid(np.arange(N + 1) + X0, np.arange(N + 1) + Z0)
xs, zs = xs.astype(float), zs.astype(float)
rng = np.random.default_rng(1225)

# --- hand-placed map ------------------------------------------------------------

PATHS = {
    "home": [(-3, 78), (-2, 66), (3, 52), (-1, 38), (0, 24), (0, 14)],
    "forest": [(-14, 1), (-30, 2), (-46, 7), (-62, 1), (-78, -8), (-94, -2), (-108, -8), (-122, -8)],
    "forest_n": [(-78, -8), (-84, -24), (-80, -40), (-90, -50)],
    "forest_s": [(-94, -2), (-90, 14), (-98, 28), (-92, 42)],
    "lake": [(14, 1), (30, -1), (46, 3), (58, 1), (67, 4)],
    "mountain": [(0, -14), (0, -30), (-4, -46), (-20, -62), (-10, -78), (18, -88), (26, -102), (6, -116), (-20, -126), (-22, -142), (-4, -154), (0, -164)],
}
CLIMB = {"mountain": [(0, 0), (.13, 0), (.22, 1.5), (.93, 47), (1, 47.5)]}  # path fraction -> height
AREAS = [((0, 0), 21), ((-7, 78), 10), ((-124, -8), 14), ((0, -174), 14), ((-90, -51), 6), ((-92, 43), 6), ((-22, -134), 6), ((22, -95), 6)]
LAKE = (108, 8, 39, 33)
ISLAND = (120, 0, 6.5)
ICE_Y = -.55

HOUSES = [  # model, x, z, extra yaw (they face the square)
    ("house_baker", 19, 19, 0), ("house_toys", -20, 18, 0), ("house_smith", 27, -9, 0), ("house_wide", -27, -11, 0),
    ("house_tall", -15, -26, 0), ("house_tall", 12, 34, .3), ("house_wide", -15, 35, -.3), ("house_toys", 37, 13, .2),
    ("house_baker", -37, 15, 0), ("house_smith", -31, -28, .2),
]
LAMPS = [  # id, x, z; twelve lights in all: these eleven, and the beacon
    ("home", 0, 71), ("south", 3.2, 31), ("baker", 12, 9), ("toys", -12, 9), ("smith", 13.5, -7.5), ("square", -11, -9.5),
    ("forest_1", -59, 4.5), ("forest_2", -114, -13), ("lake", 63, -1.5), ("mount_1", -15, -66), ("mount_2", -18, -133),
]
THIN_ICE = [(76, 2, 4.6), (79, 15, 4.8), (86, -6, 5.0), (88, 9, 4.6), (86, 23, 4.6), (95, 2, 4.4), (97, 17, 5.0), (97, -12, 5.0),
            (105, 9, 4.8), (106, -5, 4.0), (107, 22, 4.8), (109, -17, 4.8), (114, 15, 4.6), (125, 15, 5.0), (132, 5, 4.4), (120, -13, 4.4), (131, -8, 4.4)]
ICE_ENTRY = (71, 5)
PROPS = [  # model, x, z, yaw
    ("well", -6.5, 11.5, .3), ("bulletin", 6.2, 15.5, -.25), ("bench", 9.5, -1.5, -1.57), ("bench", -9.8, 2.5, 1.57), ("stall", 13.5, 3.2, -1.7),
    ("snowman", -13.5, 4.5, 1.2), ("barrel", 14.8, 13.3, 0), ("barrel", 14.0, 14.4, 1), ("crate", 23.0, 12.6, .3), ("crate", 23.9, 13.4, .9),
    ("woodpile", -22.5, -4.8, 1.9), ("sled", -13.8, 12.6, .7), ("signpost", 3.0, 17.0, .0), ("sleigh", -16.2, 9.6, 2.2),
    ("woodpile", -12.3, 74.5, 1.57), ("sled", -5.0, 82.5, -.5), ("barrel", -10.9, 80.2, 0), ("fence", -11, 85, 0), ("fence", -8.7, 85.1, .05), ("fence", -6.4, 85, -.04),
    ("fence", -4.1, 84.6, .25), ("fence", -13.2, 84.1, -.6), ("bench", -4.2, 72.4, -1.2),
    ("boat", 68.5, -4.5, .5), ("ice_hut", 66, 13, -.7), ("barrel", 63.5, 10.4, 0), ("crate", 62.7, 11.6, .4), ("sled", 69.5, 9.0, 1.9),
    ("sleigh", -129, -12, 1.2), ("log", -118, -2.5, .4), ("stump", -121.5, -14.5, 0), ("log", -84, -46, 1.1), ("stump", -88, 39, 0), ("log", -52, 9.8, .2),
    ("woodpile", 6.5, -170, .4), ("crate", 5.6, -168.2, .2), ("fence", 7, -96, 0), ("signpost", -3.2, -36, 3.14),
    ("house_garland", 0, 0, 0),
]
PROPS = [p for p in PROPS if p[0] != "house_garland"]
STARS = [  # Elin's paper stars, hidden off the main route
    (-13.5, 80.5), (-21, 6.5), (24, 3.5), (-16, -16.5), (-64, 7), (-95, -55), (-84, 45), (74, 20), (30, -92), (-28, -140)]
SLEIGH_BELLS = [(-91, -52), (-93, 45), (-104, 6)]
WISPS = {  # group -> places they drift around
    "village": [(16, 5), (-15, 3), (6, -13)], "forest": [(-50, 4), (-72, -5), (-83, -32), (-93, 22), (-101, -5), (-86, -45)],
    "mountain": [(-12, -57), (-2, -81), (23, -96), (4, -117), (-14, -124), (-21, -147), (-8, -152)]}
BRAZIERS = [(14, -86.5), (24, -107), (-6, -121), (-10, -150)]
SPOTS = {
    "start": (-4.2, 77, 0), "cottage": (-9.5, 77, 1.5708), "lantern": (-5.6, 74.6, 0), "tree": (0, 0, 0), "chapel": (19, -25.5, -.62), "carillon": (6.5, -22.5, -.25),
    "marta": (12.6, 13.0, -2.4), "osric": (-13.0, 14.4, 2.3), "bram": (60.3, 5.2, -1.2), "pip": (4.6, 10.2, 2.7), "ines": (17.5, -5.0, -1.2), "tomas": (-7.5, -12.5, .8),
    "music_box": (120, -1.2, .5), "juniper": (-126, -7.5, 1.4), "tower": (0, -176, 0), "anselm": (-2.6, -168.6, .3), "gate": (-3, -43, 0), "table": (0, 10.6, 0),
}

# --- helpers ------------------------------------------------------------------------


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def spline(pts, step=1.0):
    """Catmull-Rom through pts, resampled about every step metres."""
    p = np.array([pts[0], *pts, pts[-1]], float)
    out = []
    for i in range(1, len(p) - 2):
        n = max(2, int(np.linalg.norm(p[i + 1] - p[i]) / step))
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        a, b, c, d = p[i - 1 : i + 3]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    return np.concatenate([*out, p[-1:]])


def fbm(freq, seed, octaves=4):
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((512, 512)))
    k = np.hypot(np.fft.fftfreq(512, 1 / 512)[:, None], np.fft.rfftfreq(512, 1 / 512)[None])
    a = np.fft.irfft2(f / (1 + (k / (freq * 512)) ** 2) ** 1.25 * (k > 0))
    return (a / a.std())[: N + 1, : N + 1]


def dist_to(line, chunk=40):
    d, idx = np.full(xs.shape, 1e9), np.zeros(xs.shape, int)
    for i in range(0, len(line), chunk):
        seg = line[i : i + chunk]
        q = np.sqrt((xs[..., None] - seg[:, 0]) ** 2 + (zs[..., None] - seg[:, 1]) ** 2)
        m = q.min(-1)
        better = m < d
        idx[better] = q.argmin(-1)[better] + i
        d[better] = m[better]
    return d, idx


def build():
    lines = {k: spline(v) for k, v in PATHS.items()}
    dp, on = np.full(xs.shape, 1e9), np.zeros(xs.shape)
    walk = np.full(xs.shape, 1e9)
    mount_h = None
    for k, line in lines.items():
        d, idx = dist_to(line)
        dp = np.minimum(dp, d)
        walk = np.minimum(walk, d - 3.0)
        if k in CLIMB:
            s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
            prof = np.interp(s / s[-1], *zip(*CLIMB[k]))
            prof = gaussian_filter(prof, 5, mode="nearest")
            mount_h, mount_d = prof[idx], d
    for (x, z), r in AREAS:
        walk = np.minimum(walk, np.hypot(xs - x, zs - z) - r)
    for _, x, z, _ in HOUSES:
        walk = np.minimum(walk, np.hypot(xs - x, zs - z) - 6)
    chx, chz, _ = SPOTS["chapel"]
    walk = np.minimum(walk, np.hypot(xs - chx, zs - chz) - 9)
    lx, lz, lrx, lrz = LAKE
    wob = fbm(.012, 9) * .05
    lake = np.hypot((xs - lx) / lrx, (zs - lz) / lrz) + wob  # < 1 on the ice
    walk = np.minimum(walk, (lake - 1) * 34 - 3)
    island = np.hypot(xs - ISLAND[0], zs - ISLAND[1])

    # Base relief: a bowl that climbs steeply away from anywhere the player should go
    rough, fine = fbm(.010, 1), fbm(.045, 2)
    h = np.maximum(walk, 0) ** 1.25 * .30 * (1 + .30 * rough) + smooth(walk, 2, 22) * (rough * 1.6 + 1.2)
    h += np.clip(-zs - 40, 0, None) * smooth(-zs, 38, 70) * .40  # the mountain fills the north
    h = np.minimum(h, 105 + 9 * rough)
    # Mountain road: a carved shelf
    peak = np.hypot(xs, zs + 174)
    shelf = mount_h + (47.5 - mount_h) * (1 - smooth(peak, 11, 19))
    near = np.minimum(mount_d - 2.6, np.where(zs < -150, peak - 12.5, 1e9))
    k = 1 - smooth(near, 0, 11)
    active = smooth(-zs, 16, 30)
    h = h * (1 - k * active) + shelf * k * active
    crest = smooth(near, 6, 16) * (1 - smooth(near, 16, 45)) * smooth(-zs, 55, 90)
    h += crest * (3 + 2.4 * np.abs(rough))
    h += fine * .30 * smooth(walk, 0, 5) + fbm(.09, 3) * .05
    # Lake bowl, shore and island
    bowl = smooth(lake, 1.10, .93)
    h = h * (1 - bowl) + (-2.6) * bowl
    isl = 1 - smooth(island, ISLAND[2] * .62, ISLAND[2] * 1.45)
    h = h * (1 - isl) + isl * (.75 + .1 * fine)
    # Level ground under buildings
    flat = [(x, z, 5.5, None) for _, x, z, _ in HOUSES] + [(chx, chz, 8.5, None), (SPOTS["cottage"][0], SPOTS["cottage"][1], 6, None), (0, 0, 19, 0.0), (66, 13, 3, None)]
    for x, z, r, y in flat:
        d = np.hypot(xs - x, zs - z)
        y = float(h[(d < r * .6)].mean()) if y is None else y
        w = 1 - smooth(d, r, r + 6)
        h = h * (1 - w) + y * w
    h -= smooth(2.4 - dp, 0, 1.6) * .10  # paths are worn a little into the snow
    h = gaussian_filter(h, .8)
    # Hold the walls: the outer rim is always too steep to climb
    edge = np.minimum.reduce([xs - X0, X0 + N - xs, zs - Z0, Z0 + N - zs])
    h += (1 - smooth(edge, 0, 26)) * 30

    gz, gx = np.gradient(h)
    slope = np.degrees(np.arctan(np.hypot(gx, gz)))
    path = np.maximum(1 - smooth(dp + fine * .35, 1.1, 2.7), (1 - smooth(np.hypot(xs, zs) + fine, 14, 20)) * .85)
    path = np.maximum(path, (1 - smooth(np.hypot(xs + 5, zs - 77) + fine, 3, 6)) * .7)
    path *= smooth(lake, .98, 1.06)
    rock = smooth(slope, 45, 60)

    def at(x, z, a=h):
        i, j = int(np.clip(z - Z0, 0, N - 1)), int(np.clip(x - X0, 0, N - 1))
        fz, fx = z - Z0 - i, x - X0 - j
        return float((a[i, j] * (1 - fx) + a[i, j + 1] * fx) * (1 - fz) + (a[i + 1, j] * (1 - fx) + a[i + 1, j + 1] * fx) * fz)

    # --- scatter -------------------------------------------------------------------
    keep = [(x, z, 7.2) for _, x, z, _ in HOUSES] + [(x, z, 2.2) for _, x, z in LAMPS] + [(x, z, 2.6) for _, x, z, _ in PROPS]
    keep += [(x, z, 1.8) for x, z in STARS + SLEIGH_BELLS] + [(x, z, 2.5) for x, z in BRAZIERS] + [(chx, chz, 10), (*SPOTS["carillon"][:2], 5), (*SPOTS["cottage"][:2], 7)]
    keep = np.array(keep)
    dens = fbm(.03, 21)
    trees, grid = [], {}

    def free(x, z, r):
        c = (int(x // 6), int(z // 6))
        for a in range(c[0] - 1, c[0] + 2):
            for b in range(c[1] - 1, c[1] + 2):
                for tx, tz, tr in grid.get((a, b), ()):
                    if math.hypot(tx - x, tz - z) < r + tr:
                        return False
        return True

    for _ in range(26000):
        x, z = rng.uniform(X0 + 4, X0 + N - 4), rng.uniform(Z0 + 4, Z0 + N - 4)
        w = at(x, z, walk)
        p = at(x, z, dp)
        forest = x < -36
        if p < (3.4 if forest else 5.0) or w < (.6 if forest else 3.0) or at(x, z, slope) > 43:
            continue
        if np.any(np.hypot(keep[:, 0] - x, keep[:, 1] - z) < keep[:, 2]) or math.hypot(x, z + 174) < 15 or at(x, z, island) < 8:
            continue
        want = (.95 if forest else .55) + .25 * at(x, z, dens) - (.35 if z < -110 else 0) - .4 * smooth(np.array(w), 60, 110)
        if rng.random() > want:
            continue
        kind = int(rng.choice(4, p=(.40, .27, .18, .15)))
        r = (1.7, 1.5, 2.0, .9)[kind]
        if not free(x, z, r * (.85 if forest else 1.0)):
            continue
        grid.setdefault((int(x // 6), int(z // 6)), []).append((x, z, r))
        trees.append([round(x, 2), round(z, 2), kind, round(rng.uniform(.8, 1.22), 3), round(rng.uniform(0, 6.283), 3), 1 if w < 9 else 0])
    rocks = []
    for _ in range(5000):
        x, z = rng.uniform(X0 + 8, X0 + N - 8), rng.uniform(Z0 + 8, Z0 + N - 8)
        w = at(x, z, walk)
        north = z < -50
        if w < 1.5 or w > 40 or rng.random() > (.5 if north else .12) or at(x, z, dp) < 4.4 or at(x, z, slope) > 50:
            continue
        if np.any(np.hypot(keep[:, 0] - x, keep[:, 1] - z) < keep[:, 2] + 1) or not free(x, z, 2.4) or math.hypot(x, z + 174) < 13:
            continue
        kind = int(rng.choice(4, p=(.3, .3, .25 if north else .1, .15 if north else .3)))
        grid.setdefault((int(x // 6), int(z // 6)), []).append((x, z, 2.4))
        rocks.append([round(x, 2), round(z, 2), kind, round(rng.uniform(.7, 1.5), 3), round(rng.uniform(0, 6.283), 3), 1 if w < 9 else 0])
    drifts = []
    for _ in range(900):
        x, z = rng.uniform(-150, 90), rng.uniform(-60, 95)
        if 2.8 < at(x, z, dp) < 9 and at(x, z, lake) > 1.15 and math.hypot(x, z) > 20 and not np.any(np.hypot(keep[:, 0] - x, keep[:, 1] - z) < keep[:, 2] - .5):
            drifts.append([round(x, 2), round(z, 2), round(rng.uniform(.6, 1.5), 3), round(rng.uniform(0, 6.283), 3)])
    shade = np.zeros_like(h)
    for x, z, k, s, *_ in trees:
        shade[int(round(z - Z0)), int(round(x - X0))] += 1
    shade = np.clip(gaussian_filter(shade, 1.6) * 9, 0, 1)

    # --- checks: the story must be walkable ------------------------------------------
    ok = slope < 44
    comp, _ = label(ok & (lake > .97) | (lake <= 1.0))
    home = comp[int(SPOTS["start"][1] - Z0), int(SPOTS["start"][0] - X0)]
    must = {**{f"lamp {n}": (x, z) for n, x, z in LAMPS}, **{f"star {i}": p for i, p in enumerate(STARS)}, **{f"bell {i}": p for i, p in enumerate(SLEIGH_BELLS)},
            **{n: p[:2] for n, p in SPOTS.items() if n not in ("tree", "chapel", "tower", "cottage")}}
    bad = [n for n, (x, z) in must.items() if comp[int(round(z - Z0)), int(round(x - X0))] != home]
    bad += [n for n, (x, z) in must.items() if at(x, z, walk) > 7.9 or (at(x, z, slope) > 42 and at(x, z, lake) > 1)]
    assert not bad, f"unreachable: {bad}"
    sunk = [n for n, p in SPOTS.items() if at(*p[:2]) < ICE_Y + .15]
    assert not sunk, f"standing in the lake: {sunk}"
    fine_x, fine_z = np.meshgrid(np.arange(60, 150, .25), np.arange(-40, 50, .25))
    safe = np.ones_like(fine_x, bool)
    for x, z, r in THIN_ICE:
        safe &= np.hypot(fine_x - x, fine_z - z) > r + .35  # leaves room for the player's body
    cells, _ = label(safe)
    cell = lambda x, z: cells[int((z + 40) / .25), int((x - 60) / .25)]
    assert cell(*ICE_ENTRY) and cell(*ICE_ENTRY) == cell(ISLAND[0] - 3, ISLAND[1]), "no safe way across the ice"
    direct = [np.hypot(np.linspace(ICE_ENTRY[0], ISLAND[0], 200) - x, np.linspace(ICE_ENTRY[1], ISLAND[1], 200) - z).min() < r for x, z, r in THIN_ICE]
    assert sum(direct) >= 2, "the straight line across the ice should not be safe"

    OUT.mkdir(parents=True, exist_ok=True)
    h.astype("<f4").tofile(OUT / "height.bin")
    leash = np.clip(walk / 50, 0, 1)  # how far off the map's walkable part a point is
    g = np.stack([path, rock, shade, leash], -1)
    Image.fromarray((np.clip(g, 0, 1) * 255).astype("u1")).save(OUT / "ground.png")
    layout = dict(
        n=N, x0=X0, z0=Z0, ice_y=ICE_Y, lake=LAKE, island=ISLAND, thin_ice=THIN_ICE,
        paths={k: np.round(v[::2], 2).tolist() for k, v in lines.items()},
        houses=HOUSES, lamps=LAMPS, props=PROPS, stars=STARS, sleigh_bells=SLEIGH_BELLS, wisps=WISPS, braziers=BRAZIERS, spots=SPOTS,
        trees=trees, rocks=rocks, drifts=drifts)
    (OUT / "layout.json").write_text(json.dumps(layout, separators=(",", ":")))
    print(f"world: {len(trees)} trees, {len(rocks)} rocks, {len(drifts)} drifts, height {h.min():.1f}..{h.max():.1f} m, mean path slope {slope[dp < 2].mean():.0f} deg, max {slope[(dp < 1.5) & (lake > 1.1)].max():.0f}")
    if len(sys.argv) > 1:
        light = np.clip(.55 + (-gx - gz) * .35, 0, 1)
        im = np.stack([light] * 3, -1)
        im = im * (1 - path[..., None] * .5) + np.array([.6, .4, .2]) * path[..., None] * .5
        im[lake < 1] = im[lake < 1] * .4 + np.array([.2, .5, .7]) * .6
        im[slope > 44] *= np.array([1, .6, .6])
        im = Image.fromarray((np.clip(im, 0, 1) * 255).astype("u1")).resize((1203, 1203))
        from PIL import ImageDraw
        dr = ImageDraw.Draw(im)
        P = lambda x, z: ((x - X0) * 3, (z - Z0) * 3)
        def dot(x, z, r, c):
            a, b = P(x, z)
            dr.ellipse((a - r, b - r, a + r, b + r), fill=c)
        for t in trees: dot(t[0], t[1], 2, (20, 90, 50))
        for t in rocks: dot(t[0], t[1], 2, (90, 90, 100))
        for x, z, r in THIN_ICE: dot(x, z, r * 3, (30, 60, 140))
        for _, x, z, _ in HOUSES: dot(x, z, 9, (150, 60, 40))
        for _, x, z in LAMPS: dot(x, z, 4, (255, 210, 0))
        for x, z in STARS: dot(x, z, 4, (255, 0, 255))
        for n, p in SPOTS.items(): dot(p[0], p[1], 3, (255, 0, 0))
        im.save(sys.argv[1])


build()
