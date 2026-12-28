"""Paints the map: wide_map.jpg, the whole country at five metres and a third to the point, and map.jpg, the valley, sharper and from its own ground. Both in one
hand: meadows, hills, rock and snow by height, light from the north-west with violet shadows, single firs, fields round the villages, water, roads
with an edge, red roofs. map.gdshader puts it on paper. Run after make_steads.py, which runs it; clear_roads.py runs it when it has moved something.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom

LAND = Path(__file__).resolve().parent.parent / "game/assets/land"
HX, HZ = 15360.0, 15360.0
HOUSES = {"house_a": (9, 8), "house_b": (8, 8), "house_c": (10, 8), "house_d": (8, 9), "inn": (14, 11), "manor": (16, 12), "church": (10, 22), "abbey": (17, 40), "farm": (11, 9), "smithy": (9, 7), "modular_fort_01": (5, 22)}
ROOFS = {"church": (74, 92, 138), "abbey": (74, 92, 138), "manor": (120, 52, 74), "inn": (206, 120, 46), "smithy": (92, 74, 70), "modular_fort_01": (120, 112, 118)}
TILES = [(186, 66, 48), (170, 54, 44), (198, 84, 54), (156, 62, 50)]
# Height in metres, and what grows or lies there
BANDS = [(-10, (112, 152, 80)), (40, (128, 164, 82)), (130, (168, 180, 88)), (260, (212, 186, 98)), (420, (206, 154, 84)), (600, (170, 120, 92)), (760, (146, 122, 136)), (900, (170, 174, 202)), (1010, (228, 234, 244)), (1200, (252, 252, 255))]
FIELDS = np.array([(236, 200, 88), (150, 184, 78), (204, 160, 84), (120, 160, 74), (222, 178, 118), (178, 196, 96), (168, 124, 78)], "f4")
WATER, DEEP, SHORE = (74, 156, 184), (34, 92, 142), (206, 228, 214)


def cloud(shape, sizes, seed):
    """Soft patches from 0 to 1, of several sizes in points."""
    rng, out = np.random.default_rng(seed), np.zeros(shape, "f4")
    for s, weight in sizes:
        a = rng.random((int(shape[0] / s) + 3, int(shape[1] / s) + 3)).astype("f4")
        out += weight * zoom(a, s, order=1)[:shape[0], :shape[1]]
    return out / sum(w for _, w in sizes)


def lay(m, picture, width):
    """Puts a picture drawn at twice the size on the painting."""
    p = np.asarray(picture).astype("f4")
    p[..., :3] *= p[..., 3:] / 255
    p = p.reshape(p.shape[0] // 2, 2, width, 2, 4).mean((1, 3))
    return m * (1 - p[..., 3:] / 255) + p[..., :3]


def paint(h, step, corner, wood, wet, roads, trees, buildings, places, tall, big):
    """h: heights at every point; step: metres to a point; corner: x and z of the first one; trees: x, z, size; tall: metres of a drawn fir; big: how much larger than life houses are."""
    H, W = h.shape
    px = lambda x, z: ((x - corner[0]) / step, (z - corner[1]) / step)
    g = gaussian_filter(h, 5.0 / step)
    sz, sx = np.gradient(g, step)
    steep = np.hypot(sx, sz)
    light = np.clip(.62 - .42 * np.tanh((sx * .62 + sz * .5) * 1.5), 0, 1)[..., None]
    rough = cloud((H, W), [(260 / step, .5), (90 / step, .3), (28 / step, .2)], 3)
    # Meadow, hill, rock, snow: the borders wander
    level = g + (rough - .5) * 170 * np.clip(g / 300, .1, 1)
    m = np.stack([np.interp(level, [b[0] for b in BANDS], [b[1][i] for b in BANDS]) for i in range(3)], 2).astype("f4")
    rock = np.clip((steep - .55) * 1.6, 0, .8)[..., None]
    m = m * (1 - rock) + np.array([136, 108, 112], "f4") * rock
    m *= (.90 + .20 * cloud((H, W), [(60 / step, .6), (14 / step, .4)], 8))[..., None]
    ink = Image.new("L", (W, H))
    pen = ImageDraw.Draw(ink)
    for r in roads:
        pen.line([px(*p) for p in r], 255, 1)
    far = distance_transform_edt(np.asarray(ink) < 128) * step
    # Fields round the places, in strips that follow no compass
    z, x = np.mgrid[0:H, 0:W].astype("f4") * step
    x += corner[0]
    z += corner[1]
    for n, (cx, cz, r) in enumerate(places):
        a, b = px(cx, cz)
        s = (r + 420) / step
        cut = np.s_[max(int(b - s), 0):max(int(b + s), 0), max(int(a - s), 0):max(int(a + s), 0)]
        if m[cut].size == 0:
            continue
        u, v, turn = x[cut] - cx, z[cut] - cz, n * 1.3 + .4
        away = np.hypot(u, v) + (rough[cut] - .5) * 260
        u, v = u * np.cos(turn) + v * np.sin(turn), v * np.cos(turn) - u * np.sin(turn)
        row = np.floor(v / 74)
        col = np.floor((u + row * 37) / (46 + 30 * (row % 3)))
        plot = FIELDS[((row * 7 + col * 13 + row * col * 3 + n) % len(FIELDS)).astype(int)]
        furrow = .93 + .10 * (np.floor((u + v * (col % 2)) / 9) % 2)
        rim = np.minimum((v / 74) % 1, 1 - (v / 74) % 1) * 74 < 3.2
        some = np.clip((r + 300 - away) / 60, 0, 1) * np.clip((.30 - steep[cut]) * 8, 0, 1) * np.clip((.45 - wood[cut]) * 5, 0, 1) * .85
        m[cut] = m[cut] * (1 - some[..., None]) + plot * (furrow * np.where(rim, .72, 1))[..., None] * some[..., None]
    floor = np.clip(gaussian_filter(wood, 6 / step) * 1.3 - .2, 0, .72)[..., None]
    m = m * (1 - floor) + np.array([84, 124, 74], "f4") * floor
    # The sun is warm and the shade is violet
    m *= np.array([.50, .47, .68], "f4") * (1 - light) + np.array([1.12, 1.08, 1.00], "f4") * light + .10
    # Water: a pale shore, an inked line, and deeper towards the middle
    if wet.any():
        out, deep = distance_transform_edt(~wet) * step, distance_transform_edt(wet) * step
        k = np.clip(deep / 90, 0, 1)[..., None]
        lake = np.array(WATER, "f4") * (1 - k) + np.array(DEEP, "f4") * k
        beach = np.clip(1 - out / (3.5 * step), 0, 1)[..., None] * .8
        m = np.where(wet[..., None], lake, m * (1 - beach) + np.array(SHORE, "f4") * beach)
        m[wet & (deep < 1.6 * step)] = (28, 66, 98)
    # Firs: a light side and a dark one, a little snow on top
    over = Image.new("RGBA", (W * 2, H * 2))
    pen, k = ImageDraw.Draw(over), tall / step * 2 / 2.4
    rng = np.random.default_rng(4)
    for x_, z_, size in trees[np.argsort(trees[:, 1])]:
        a, b = px(x_, z_)
        if not (2 < a < W - 2 and 2 < b < H - 2) or far[int(b), int(a)] < tall * .45 + 3 or wet[int(b), int(a)]:
            continue
        a, b, w, v = a * 2, b * 2, k * size, rng.uniform(.82, 1.2)
        lit, dark = (int(74 * v), int(140 * v), int(84 * v), 255), (int(28 * v), int(80 * v), int(66 * v), 255)
        for top, low, half in ((-.2, .85, .82), (-.75, .25, .62), (-1.25, -.35, .42)):
            pen.polygon([(a, b + top * w), (a - half * w, b + low * w), (a + half * w, b + low * w)], lit)
            pen.polygon([(a, b + top * w), (a + half * w * .1, b + low * w), (a + half * w, b + low * w)], dark)
        pen.polygon([(a, b - 1.25 * w), (a - .19 * w, b - .82 * w), (a + .12 * w, b - .82 * w)], (240, 246, 250, 255))
    m = lay(m, over, W)
    for wide, colour in ((5.2, (96, 56, 38)), (3.0, (250, 222, 164))):
        k = np.clip((max(wide, 1.25 * step * wide / 3) - far) / step + .5, 0, 1)[..., None]
        m = m * (1 - k) + np.array(colour, "f4") * k
    # Houses: a roof with a light half and a dark one
    over = Image.new("RGBA", (W * 2, H * 2))
    pen = ImageDraw.Draw(over)
    for n, (kind, bx, bz, turn) in enumerate(buildings):
        u, v = (e / 2 * big for e in HOUSES[kind])
        c, d = np.cos(turn), np.sin(turn)
        at = lambda i, j: tuple(2 * e for e in px(bx + i * u * c + j * v * d, bz - i * u * d + j * v * c))
        r = ROOFS.get(kind, TILES[n % len(TILES)])
        e = 1 + 2.4 * step / (u + v)
        pen.polygon([at(i * e, j * e) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))], (52, 28, 26, 255))
        pen.polygon([at(i, j) for i, j in ((-1, -1), (0, -1), (0, 1), (-1, 1))], (*(min(int(q * 1.22), 255) for q in r), 255))
        pen.polygon([at(i, j) for i, j in ((0, -1), (1, -1), (1, 1), (0, 1))], (*(int(q * .86) for q in r), 255))
    return np.clip(lay(m, over, W), 0, 255)


def joined(lines):
    """Roads leave out the last few metres before another one; and those that leave the valley are listed for it and for the country."""
    out = []
    lines = list({tuple(np.concatenate([r[0], r[-1]]).round()): r for r in lines}.values())
    fine = [np.concatenate([np.linspace(a, b, max(int(np.hypot(*(b - a)) / 3), 2)) for a, b in zip(r, r[1:])]) for r in lines]
    for i, r in enumerate(lines):
        others = np.vstack(fine[:i] + fine[i + 1:])
        for end in (0, -1):
            gap = np.hypot(*(others - r[end]).T)
            if .5 < gap.min() < 42:
                r = np.vstack([others[gap.argmin()], r] if end == 0 else [r, others[gap.argmin()]])
        out.append(r)
    return out


def draw():
    land, wide, steads = (json.loads((LAND / f).read_text("utf8")) for f in ("land.json", "wide.json", "steads.json"))
    roads = joined([np.array(r)[:, :2] for r in land["paths"] + wide["roads"]])
    home = [[b[0], b[1], b[3], b[4]] for b in land["buildings"] if b[0] in HOUSES]
    away = [b[:4] for p in wide["places"] + steads for b in p[6] if b[0] in HOUSES]
    places = [(p[1], p[3], p[4]) for p in wide["places"] if p[5] in ("village", "city", "hamlet", "farm", "abbey", "burnt")] + [(0, 300, 120)]
    # The country: a value every eight metres, three points to two of them
    h = np.fromfile(LAND / "wide_h.bin", "<f2").reshape(3841, 3841).astype("f4")
    mask = np.asarray(Image.open(LAND / "wide_m.bin"))
    wood, wet = zoom(mask[..., 1].astype("f4"), 1.5, order=1) / 255, gaussian_filter(zoom(mask[..., 2].astype("f4"), 1.5, order=1), 1.0) < 122
    H, W = wood.shape
    c, dots, step = 9, np.random.default_rng(4), 16 / 3
    zz, xx = (a.ravel() for a in np.mgrid[0:H - c, 0:W - c][:, ::c, ::c])
    zz, xx = zz + dots.integers(2, c - 2, len(zz)), xx + dots.integers(2, c - 2, len(xx))
    some = wood[zz, xx] > dots.uniform(.25, .75, len(zz))
    firs = np.stack([xx[some] * step - HX, zz[some] * step - HZ, dots.uniform(.8, 1.15, some.sum())], 1)
    w = paint(zoom(h, 1.5, order=1), step, (-HX, -HZ), wood, wet, roads, firs, home + away, places, 34.0, 2.1)
    Image.fromarray(w.astype("u1")).save(LAND / "wide_map.jpg", quality=90)
    # The valley
    n, side = 2048, 1536.0
    step = side / n
    z, x = (np.mgrid[0:n, 0:n] + .5) * step
    at = lambda a: map_coordinates(a, [z, x], order=1, mode="nearest")
    trees = np.fromfile(LAND / "trees.bin", "<f4").reshape(-1, 6)
    _, one = np.unique((trees[:, [0, 2]] // 15).astype(int), axis=0, return_index=True)
    trees = trees[one]
    ground = np.asarray(Image.open(LAND / "mask.png")).astype("f4")
    wet = at(ground[..., 2]) > .6 * 255       # blue: the lake, 0.6 at its shore
    # The pool of the Veil and the brook out of it, as in falls.gd
    dx, dz = x - side / 2 - 232, z - side / 2 + 222
    t, s = dx * .3753 + dz * .9269, dx * .9269 - dz * .3753
    wet |= ((t - 11.5) / 11) ** 2 + (s / 10) ** 2 < 1
    wet |= (t > 18) & (t < 60) & (np.abs(s - 3.2 * np.sin((t - 20) * .16) * np.clip((t - 20) / 10, 0, 1)) < 2.6)
    m = paint(at(np.fromfile(LAND / "height.bin", "<f4").reshape(1537, 1537)), step, (-side / 2, -side / 2), at(ground[..., 1]) / 255, wet, roads, np.stack([trees[:, 0], trees[:, 2], .85 + .3 * (trees[:, 3] % 1)], 1),
              home, places[-1:], 15.0, 1.15)
    # Towards its edges it becomes the other sheet
    where = [(z - side / 2 + HZ) / 4 - .5, (x - side / 2 + HX) / 4 - .5]
    w = np.stack([map_coordinates(w[..., i], where, order=1) for i in range(3)], 2)
    edge = np.clip(np.minimum(np.minimum(x, side - x), np.minimum(z, side - z)) / 110, 0, 1)[..., None]
    edge = edge * edge * (3 - 2 * edge)
    Image.fromarray((w * (1 - edge) + m * edge).astype("u1")).save(LAND / "map.jpg", quality=90)


if __name__ == "__main__":
    draw()
