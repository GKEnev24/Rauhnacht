"""Paints the map as an illumination, the way the painters of books did it before 1420: pen and brown ink first, then thin washes of earth colours.
wide_map.jpg is the whole country at five metres and a third to the point, map.jpg the valley, sharper and from its own ground. Both in one hand, and in
winter like the land itself: the bare parchment of snow wherever terrain.gdshader lays it, rock where a slope is too steep to hold any, woods as one
lumpy mass of small crowns lit from the north-west, lakes with pen waves, plain pale roads, brick-red roofs. map.gdshader puts it on paper.
Run after make_steads.py, which runs it; clear_roads.py runs it when it has moved something.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom

LAND = Path(__file__).resolve().parent.parent / "game/assets/land"
HX, HZ = 15360.0, 15360.0
HOUSES = {"house_a": (9, 8), "house_b": (8, 8), "house_c": (10, 8), "house_d": (8, 9), "inn": (14, 11), "manor": (16, 12), "church": (10, 22), "abbey": (17, 40), "farm": (11, 9), "smithy": (9, 7), "modular_fort_01": (5, 22)}
ROOFS = {"church": (104, 108, 122), "abbey": (104, 108, 122), "manor": (128, 74, 70), "inn": (190, 138, 78), "smithy": (112, 92, 80), "modular_fort_01": (138, 128, 120)}
TILES = [(170, 96, 74), (156, 86, 70), (178, 110, 80), (150, 92, 76)]
# Height in metres, and the tone of the snow there: warm in the valleys, blue on the glaciers
SNOW = [(0, (249, 245, 235)), (300, (248, 246, 240)), (700, (238, 241, 245)), (1100, (246, 248, 250))]
ROCK = [(0, (206, 184, 162)), (500, (200, 178, 164)), (1000, (192, 178, 174))]
WATER, DEEP, SHORE = (160, 174, 180), (128, 146, 164), (226, 216, 192)


def cloud(shape, sizes, seed):
    """Soft patches from 0 to 1, of several sizes in points."""
    rng, out = np.random.default_rng(seed), np.zeros(shape, "f4")
    for s, weight in sizes:
        a = rng.random((int(shape[0] / s) + 3, int(shape[1] / s) + 3)).astype("f4")
        out += weight * zoom(a, s, order=1)[:shape[0], :shape[1]]
    return out / sum(w for _, w in sizes)


def lay(m, picture, width, ready=False):
    """Puts a picture drawn at twice the size on the painting. ready: its colours are weighed by how much they cover already."""
    p = np.asarray(picture).astype("f4")
    if not ready:
        p[..., :3] *= p[..., 3:] / 255
    p = p.reshape(p.shape[0] // 2, 2, width, 2, 4).mean((1, 3))
    return m * (1 - p[..., 3:] / 255) + p[..., :3]


# Woods in washes of green earth, olive and umber, and copper beeches that keep their leaves till spring
CROWNS = [((138, 146, 100), 5), ((146, 148, 98), 5), ((152, 146, 96), 4), ((160, 144, 94), 3), ((170, 140, 94), 2), ((172, 130, 94), 2)]
INK = (92, 68, 48)
UMBER = np.array([104, 84, 58], "f4")
SHADES = 6


def crown(r, colour, shade, rng):
    """One crown in a wood, at twice the size: a cushion of lobes with a thin line round it, pale on its north-western side, umber below. shade: 0 in the dark of the wood, 1 in the light."""
    s = int(r * 2.7) + 4
    im = Image.new("RGBA", (s * 4, s * 4))
    pen, c, q = ImageDraw.Draw(im), s * 2, r * 4
    n = 7 if r > 5 else 5
    lobes = [(c + np.cos(t) * q * .55, c + np.sin(t) * q * .46, q * rng.uniform(.40, .54)) for t in rng.uniform(0, 1) + np.arange(n) * 2 * np.pi / n]
    lobes.append((c, c, q * .66))
    disc = lambda x, y, k, f: pen.ellipse((x - k, y - k, x + k, y + k), fill=(*(int(np.clip(v, 0, 255)) for v in f), 255))
    base = np.array(colour, "f4") * (.80 + .26 * shade) * (.60 + .40 * shade) ** .5 + UMBER * .16 * (1 - shade)
    ink = np.array(INK, "f4") * (.80 + .26 * shade)
    edge = max(q * .10, 3.2)
    for x, y, k in lobes:
        disc(x, y, k + edge, ink)
    for x, y, k in lobes:
        disc(x, y, k, base * .72 + UMBER * .22)
    for x, y, k in lobes:
        disc(x - k * .12, y - k * .17, k * .84, base)
    # Two or three little arcs of the pen inside, as for leaves
    if r > 5:
        for x, y, k in lobes[::2]:
            pen.arc((x - k * .6, y - k * .5, x + k * .6, y + k * .7), 15, 120, fill=(*(int(v) for v in ink), 255), width=max(int(q * .05), 2))
    for x, y, k in lobes:
        if x + y < 2 * c + q * .3:
            disc(x - k * .26, y - k * .34, k * .46, base * 1.10 + np.array([14, 14, 12]))
    return im.resize((s, s), Image.LANCZOS)


def paint(h, step, corner, wood, wet, roads, trees, buildings, big, swell):
    """h: heights at every point; step: metres to a point; corner: x and z of the first one; trees: x, z, metres across the drawn crown, colour from 0 to 1; big: how much larger than life houses are; swell: 1 where roads are as broad as on the sheet of the country, 0 where they are as broad as they are."""
    H, W = h.shape
    rng = np.random.default_rng(4)
    px = lambda x, z: ((x - corner[0]) / step, (z - corner[1]) / step)
    g = gaussian_filter(h, 5.0 / step)
    sz, sx = np.gradient(g, step)
    steep = np.hypot(sx, sz)
    light = np.clip(.62 - .42 * np.tanh((sx * .62 + sz * .5) * 1.5), 0, 1)
    rough = cloud((H, W), [(260 / step, .5), (90 / step, .3), (28 / step, .2)], 3)
    tone = lambda bands: np.stack([np.interp(g, [b[0] for b in bands], [b[1][i] for b in bands]) for i in range(3)], 2).astype("f4")
    m = tone(SNOW) * (.955 + .06 * rough)[..., None]
    # As in terrain.gdshader: steep ground sheds its snow
    bare = np.clip((1 - 1 / np.sqrt(1 + steep ** 2) + (rough - .5) * .16 - .15) / .16, 0, 1)
    bare = bare * bare * (3 - 2 * bare) * .95
    # A snowfield is round, whatever edges the land has under it: its light changes slowly, and no rock nearby has a say in it
    snow = 1.001 - bare
    k = max(int(30 / step), 1)
    small = lambda a: gaussian_filter(gaussian_filter(a, k / 2)[::k, ::k], 130 / step / k)
    soft = map_coordinates(small(light * snow) / small(snow), np.mgrid[0:H, 0:W].astype("f4") / k, order=1, mode="nearest")
    light = light * bare + soft * (1 - bare)
    m = m * (1 - bare[..., None]) + tone(ROCK) * bare[..., None]
    # The ground of the woods, which the crowns leave to see in places: the shade between them
    floor = np.zeros((H, W), "f4")
    i, j = ((trees[:, 0] - corner[0]) / step).astype(int), ((trees[:, 1] - corner[1]) / step).astype(int)
    ok = (i >= 0) & (j >= 0) & (i < W) & (j < H)
    np.add.at(floor, (j[ok], i[ok]), (trees[ok, 2] / step) ** 2)
    floor = np.clip(gaussian_filter(floor, 11 / step) * 1.1 - .35, 0, 1)[..., None]
    ink = Image.new("L", (W, H))
    pen = ImageDraw.Draw(ink)
    for r in roads:
        pen.line([px(*p) for p in r], 255, 1)
    far = distance_transform_edt(np.asarray(ink) < 128) * step
    # The brush: a thin wash of umber in the shade, nothing in the sun
    m *= np.array([.80, .77, .77], "f4") * (1 - light[..., None]) + np.array([1.07, 1.06, 1.04], "f4") * light[..., None]
    m = m * (1 - floor * .88) + np.array([112, 100, 70], "f4") * (.8 + .4 * light[..., None]) * floor * .88
    # The pen: short strokes down the rock, the closer the darker it lies; on open snow a few long ones along the slope
    over = Image.new("RGBA", (W * 2, H * 2))
    pen, c = ImageDraw.Draw(over), 3
    zz, xx = (a.ravel() for a in np.mgrid[2:H - c - 2:c, 2:W - c - 2:c])
    zz, xx = zz + rng.integers(0, c, len(zz)), xx + rng.integers(0, c, len(xx))
    dark = np.clip((.52 - light[zz, xx]) * 1.6, 0, 1) * np.clip(steep[zz, xx] * 4 - .4, 0, 1) * .6 + bare[zz, xx] * (.30 + .80 * (1 - light[zz, xx]))
    some = (dark > rng.uniform(.04, 1.1, len(zz))) & ~wet[zz, xx]
    for j, i, d in zip(zz[some], xx[some], dark[some]):
        a, b, l = sx[j, i], sz[j, i], steep[j, i] + 1e-4
        k = rng.uniform(1.4, 3.2) * (1 + .9 * bare[j, i])
        a, b = a / l * k, b / l * k
        bend = rng.uniform(-.5, .5, 2)
        pen.line((2 * (i - a), 2 * (j - b), 2 * i + bend[0], 2 * j + bend[1], 2 * (i + a), 2 * (j + b)), (*((104, 76, 60) if bare[j, i] > .3 else (150, 134, 118)), int(110 + 120 * min(d, 1))), 2 if d > .78 and bare[j, i] > .5 else 1)
    c = 9
    zz, xx = (a.ravel() for a in np.mgrid[12:H - c - 12:c, 12:W - c - 12:c])
    zz, xx = zz + rng.integers(0, c, len(zz)), xx + rng.integers(0, c, len(xx))
    some = (rng.random(len(zz)) < .30 + .5 * np.clip(steep[zz, xx] * 3, 0, 1)) & ~wet[zz, xx] & (bare[zz, xx] < .25) & (wood[zz, xx] < .3)
    for j, i in zip(zz[some], xx[some]):
        a, b, l = -sz[j, i], sx[j, i], steep[j, i]
        # Level ground is stroked from side to side
        a, b = (a + .06 * (1 if a >= 0 else -1), b * .8)
        l, k = np.hypot(a, b), rng.uniform(3, 9)
        a, b, up = a / l * k, b / l * k, rng.uniform(.4, 1.6)
        pen.line((2 * (i - a), 2 * (j - b), 2 * (i - a * .4), 2 * (j - b * .4 - up * .7), 2 * (i + a * .4), 2 * (j + b * .4 - up * .7), 2 * (i + a), 2 * (j + b)), (178, 156, 126, int(rng.uniform(70, 150))), 1)
    m = lay(m, over, W)
    # Water: an inked shore, lines that follow it, small waves
    if wet.any():
        out, deep = distance_transform_edt(~wet), distance_transform_edt(wet)
        k = np.clip(deep * step / 110, 0, 1)[..., None]
        lake = np.array(WATER, "f4") * (1 - k) + np.array(DEEP, "f4") * k
        lake *= (.95 + .10 * rough)[..., None]
        for at, much in ((3.2, .24), (5.8, .14)):
            lake *= (1 - much * np.clip(1 - np.abs(deep - at) / .8, 0, 1))[..., None]
        beach = np.clip(1 - out / 4.0, 0, 1)[..., None] * .7
        m = np.where(wet[..., None], lake, m * (1 - beach) + np.array(SHORE, "f4") * beach)
        m[wet & (deep < 1.5)] = (96, 88, 88)
        over = Image.new("RGBA", (W * 2, H * 2))
        pen = ImageDraw.Draw(over)
        zz, xx = (a.ravel() for a in np.mgrid[4:H - 12:9, 8:W - 12:13])
        zz, xx = zz + rng.integers(0, 8, len(zz)), xx + rng.integers(0, 12, len(xx))
        some = (deep[zz, xx] > 9) & (rng.random(len(zz)) < .8)
        for j, i in zip(zz[some] * 2, xx[some] * 2):
            k = int(rng.integers(5, 11))
            for q in range(rng.integers(1, 4)):
                pen.arc((i + q * k, j, i + q * k + k, j + 5), 10, 170, (78, 98, 126, 230), 2)
        m = lay(m, over, W)
    # Woods: crown beside crown, those in front over those behind. They stand in clumps, and the wood as a whole is lit like one body
    over = Image.new("RGBA", (W * 2, H * 2))
    across = np.geomspace(trees[:, 2].min(), trees[:, 2].max(), max(int(np.log(trees[:, 2].max() / trees[:, 2].min()) / .13), 2))
    pick = [i for i, (_, n) in enumerate(CROWNS) for _ in range(n)]
    stamps = [[[crown(k / step, tuple(int(v * rng.uniform(.96, 1.04)) for v in c), q / (SHADES - 1), rng) for _ in range(4)] for k in across for q in range(SHADES)] for c, _ in CROWNS]
    solid = [[[Image.merge("RGBA", (*s.split()[:3], Image.new("L", s.size, 255))) for s in row] for row in kind] for kind in stamps]
    x, z = trees[:, 0], trees[:, 1]
    size = 4.6 * trees[:, 2]
    near_ = lambda t, off: (np.floor(t / size) + off + .5) * size
    lump = np.full(len(trees), 9e9), np.zeros(len(trees))
    best, lean = lump
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            u, v = near_(x, a), near_(z, b)
            n = np.sin(np.round(u) * 12.9898 + np.round(v) * 78.233) * 43758.5453
            u, v = u + ((n % 1) - .5) * size * .9, v + ((n * 7.13 % 1) - .5) * size * .9
            d = np.hypot(x - u, z - v)
            lean = np.where(d < best, -((x - u) * .55 + (z - v) * .83) / size, lean)
            best = np.minimum(best, d)
    body = gaussian_filter(wood, 60 / step)
    i, j = np.clip((x - corner[0]) / step, 0, W - 1).astype(int), np.clip((z - corner[1]) / step, 0, H - 1).astype(int)
    o = max(int(42 / step), 1)
    side = body[np.clip(j + o, 0, H - 1), np.clip(i + o, 0, W - 1)] - body[np.clip(j - o, 0, H - 1), np.clip(i - o, 0, W - 1)]
    shade = np.clip(.50 + 1.7 * lean + .9 * side + .55 * (light[j, i] - .6) + rng.normal(0, .05, len(x)), 0, 1)
    for n in np.argsort(z):
        x_, z_, k, hue = trees[n]
        a, b = px(x_, z_)
        if not (2 < a < W - 2 and 2 < b < H - 2) or far[int(b), int(a)] < k * .36 + 3 or wet[int(b), int(a)]:
            continue
        q = pick[int(hue * len(pick))]
        i, j = int(np.abs(across - k).argmin()) * SHADES + int(round(shade[n] * (SHADES - 1))), rng.integers(4)
        s = stamps[q][i][j]
        over.paste(solid[q][i][j], (int(a * 2) - s.width // 2, int(b * 2) - s.height // 2), s)
    m = lay(m, over, W, True)
    # Roads: a plain pale track, with a line so thin that it only parts them from the snow
    for wide, colour in ((5.6, (150, 122, 92)), (4.1, (238, 226, 200))):
        k = np.clip((wide * (1 + .96 * swell) - far) / step + .5, 0, 1)[..., None]
        m = m * (1 - k) + np.array(colour, "f4") * k
    # Houses: a roof with a light half and a dark one, a ridge, and the ink round it
    over = Image.new("RGBA", (W * 2, H * 2))
    pen = ImageDraw.Draw(over)
    for n, (kind, bx, bz, turn) in enumerate(buildings):
        u, v = (e / 2 * big for e in HOUSES[kind])
        c, d = np.cos(turn), np.sin(turn)
        at = lambda i, j, by=0.0: tuple(2 * e + by for e in px(bx + i * u * c + j * v * d, bz - i * u * d + j * v * c))
        r = ROOFS.get(kind, TILES[n % len(TILES)])
        e = 1 + 1.7 * step / (u + v)
        box = ((-1, -1), (1, -1), (1, 1), (-1, 1))
        pen.polygon([at(i * e, j * e, 3) for i, j in box], (96, 78, 66, 120))
        pen.polygon([at(i * e, j * e) for i, j in box], (*INK, 255))
        pen.polygon([at(i, j) for i, j in ((-1, -1), (0, -1), (0, 1), (-1, 1))], (*(min(int(q * 1.22 + 8), 255) for q in r), 255))
        pen.polygon([at(i, j) for i, j in ((0, -1), (1, -1), (1, 1), (0, 1))], (*(int(q * .84) for q in r), 255))
        pen.line([at(0, -1), at(0, 1)], (*INK, 255), 1)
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


def rim(x, z):
    """How near the edge of the valley a place is, 0 inside to 1 at the edge: a rounded, ragged ring, so that nobody sees that its sheet is square."""
    d = 768 - (np.abs(x) ** 4 + np.abs(z) ** 4) ** .25 + 60 * np.sin(x / 97 + 1.3 * np.sin(z / 143)) * np.sin(z / 81 + 1.7 * np.sin(x / 171))
    k = np.clip((470 - d) / 390, 0, 1)
    return k * k * (3 - 2 * k)


def draw(out=LAND):
    land, wide, steads = (json.loads((LAND / f).read_text("utf8")) for f in ("land.json", "wide.json", "steads.json"))
    roads = joined([np.array(r)[:, :2] for r in land["paths"] + wide["roads"]])
    home = [[b[0], b[1], b[3], b[4]] for b in land["buildings"] if b[0] in HOUSES]
    away = [b[:4] for p in wide["places"] + steads for b in p[6] if b[0] in HOUSES]
    # The country: a value every eight metres, three points to two of them
    h = np.fromfile(LAND / "wide_h.bin", "<f2").reshape(3841, 3841).astype("f4")
    mask = np.asarray(Image.open(LAND / "wide_m.bin"))
    wood, wet = zoom(mask[..., 1].astype("f4"), 1.5, order=1) / 255, gaussian_filter(zoom(mask[..., 2].astype("f4"), 1.5, order=1), 1.0) < 122
    H, W = wood.shape
    c, dots, step = 4, np.random.default_rng(4), 16 / 3
    zz, xx = (a.ravel() for a in np.mgrid[0:H - c, 0:W - c][:, ::c, ::c])
    zz, xx = zz + dots.integers(0, c, len(zz)), xx + dots.integers(0, c, len(xx))
    some = gaussian_filter(wood, 3)[zz, xx] > dots.uniform(.42, .56, len(zz))
    kind = cloud((H, W), [(900 / step, .5), (240 / step, .5)], 9)
    kind = (kind - kind.mean()) / kind.std() * .30 + .5
    hue = lambda x, z: np.clip(kind[((z + HZ) / step).astype(int), ((x + HX) / step).astype(int)] + np.random.default_rng(6).normal(0, .035, len(x)), 0, .999)
    x, z = xx[some] * step - HX, zz[some] * step - HZ
    firs = np.stack([x, z, 30 * dots.uniform(.85, 1.2, len(x)), hue(x, z)], 1)
    # In the valley stand the trees of the valley; along its edge those of the country, on both sheets
    trees = np.fromfile(LAND / "trees.bin", "<f4").reshape(-1, 6)
    trees = np.stack([trees[:, 0], trees[:, 2], .85 + .3 * (trees[:, 3] % 1), hue(trees[:, 0], trees[:, 2])], 1)
    trees = np.random.default_rng(8).permutation(trees[rim(trees[:, 0], trees[:, 1]) < .8])

    def thinned(a, width):
        """One tree to a square, the wider they are drawn the fewer."""
        a, level = np.column_stack([a[:, :2], a[:, 2] * width, a[:, 3]]), np.round(np.log(width) / .18)
        cell = np.exp(level * .18) * .76
        _, one = np.unique(np.stack([level, a[:, 0] // cell, a[:, 1] // cell], 1).astype(int), axis=0, return_index=True)
        return a[one]

    edge = firs[((np.abs(firs[:, 0]) > 768) | (np.abs(firs[:, 1]) > 768)) | (rim(firs[:, 0], firs[:, 1]) >= .8)]
    ground = np.asarray(Image.open(LAND / "mask.png")).astype("f4")       # blue: the lake, 0.6 at its shore
    i, j = (np.mgrid[0:H, 0:W][:, H // 2 - 143:H // 2 + 143, W // 2 - 143:W // 2 + 143])
    wet[i, j] |= map_coordinates(ground[..., 2], [i * step - HZ + 768, j * step - HX + 768], order=1) > .6 * 255
    w = paint(zoom(h, 1.5, order=1), step, (-HX, -HZ), wood, wet, roads, np.vstack([edge, thinned(trees, np.full(len(trees), 30.0))]), home + away, 2.4, 1.0)
    Image.fromarray(w.astype("u1")).save(out / "wide_map.jpg", quality=90)
    # The valley
    n, side = 2048, 1536.0
    step = side / n
    z, x = (np.mgrid[0:n, 0:n] + .5) * step
    at = lambda a: map_coordinates(a, [z, x], order=1, mode="nearest")
    where = [(z - side / 2 + HZ) * W / HX / 2, (x - side / 2 + HX) * W / HX / 2]
    near = rim(x - side / 2, z - side / 2)
    wood = at(ground[..., 1]) / 255 * (1 - near) + map_coordinates(wood, where, order=1) * near
    wet = at(ground[..., 2]) > .6 * 255
    # The pool of the Veil and the brook out of it, as in falls.gd
    dx, dz = x - side / 2 - 232, z - side / 2 + 222
    t, s = dx * .3753 + dz * .9269, dx * .9269 - dz * .3753
    wet |= ((t - 11.5) / 11) ** 2 + (s / 10) ** 2 < 1
    wet |= (t > 18) & (t < 60) & (np.abs(s - 3.2 * np.sin((t - 20) * .16) * np.clip((t - 20) / 10, 0, 1)) < 2.6)
    m = paint(at(np.fromfile(LAND / "height.bin", "<f4").reshape(1537, 1537)), step, (-side / 2, -side / 2), wood, wet, roads,
              np.vstack([edge, thinned(trees, 13.5 * (30 / 13.5) ** rim(trees[:, 0], trees[:, 1]))]), home, 1.5, near)
    # Towards its edges it becomes the other sheet
    w = np.stack([map_coordinates(w[..., i], where, order=1) for i in range(3)], 2)
    edge = np.clip(np.minimum(np.minimum(x, side - x), np.minimum(z, side - z)) / 110, 0, 1)[..., None]
    edge = edge * edge * (3 - 2 * edge)
    Image.fromarray((w * (1 - edge) + m * edge).astype("u1")).save(out / "map.jpg", quality=90)


if __name__ == "__main__":
    draw(Path(sys.argv[1]) if len(sys.argv) > 1 else LAND)
