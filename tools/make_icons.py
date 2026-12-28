"""Draws the icons of the menus and the display: white shapes cut like a woodblock, coloured by the game.
Run: python tools/make_icons.py            writes game/assets/icons/*.png
     python tools/make_icons.py sheet.png  also lays them all out on one picture
Everything is drawn on a square of 64 units. A shape is added, or cut away with cut=True."""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "game/assets/icons"
K, SIZE = 12, 128
ICONS = {}


class Ink:
    def __init__(self):
        self.im = Image.new("L", (64 * K, 64 * K), 0)
        self.d = ImageDraw.Draw(self.im)
        self.at = lambda x, y: (x, y)

    def _p(self, pts):
        return [tuple(c * K for c in self.at(*p)) for p in pts]

    def poly(self, *pts, cut=False):
        self.d.polygon(self._p(pts), fill=0 if cut else 255)

    def line(self, *pts, w=3.0, cut=False, taper=None):
        """A stroke with round ends; taper is its width at the far end."""
        q, n = self._p(pts), 0
        long = sum(math.dist(a, b) for a, b in zip(q, q[1:])) or 1
        for a, b in zip(q, q[1:]):
            m = max(int(math.dist(a, b) / 3), 1)
            for i in range(m + 1):
                x, y = a[0] + (b[0] - a[0]) * i / m, a[1] + (b[1] - a[1]) * i / m
                t = (n + math.dist(a, (x, y))) / long
                r = (w + ((w if taper is None else taper) - w) * t) * K / 2
                self.d.ellipse((x - r, y - r, x + r, y + r), fill=0 if cut else 255)
            n += math.dist(a, b)

    def disc(self, x, y, r, ry=None, cut=False):
        self.poly(*[(x + math.cos(a) * r, y + math.sin(a) * (ry or r)) for a in np.linspace(0, math.tau, 72)], cut=cut)

    def arc(self, x, y, r, a=0, b=360, w=3.0, cut=False, ry=None, taper=None):
        self.line(*[(x + math.cos(math.radians(t)) * r, y + math.sin(math.radians(t)) * (ry or r)) for t in np.linspace(a, b, 60)], w=w, cut=cut, taper=taper)

    def turned(self, deg, x=32, y=32, k=1.0, dx=0, dy=0, flip=False):
        """Draw what follows turned round a point, sized and moved."""
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))

        def at(px, py):
            px, py = (px - x) * (-k if flip else k), (py - y) * k
            return x + px * c - py * s + dx, y + px * s + py * c + dy
        self.at = at
        return self

    def over(self, f, gap=2.2):
        """Lays another drawing on top, with a thin gap cut round it."""
        o = Ink()
        f(o)
        fat = o.im.filter(ImageFilter.GaussianBlur(gap * K * .55)).point(lambda v: 255 if v > 22 else 0)
        self.im.paste(0, mask=fat)
        self.im.paste(255, mask=o.im)

    def straight(self):
        self.at = lambda x, y: (x, y)
        return self


def curve(*p, n=14):
    """A smooth line through the points."""
    p = [np.array(q, float) for q in p]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out + [tuple(p[-2])]


def loop(*p, n=10):
    p = [np.array(q, float) for q in p]
    m, out = len(p), []
    for i in range(m):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % m], p[(i + 2) % m]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out


def both(pts):
    """The left half of an outline, from top to bottom, and its mirror."""
    return list(pts) + [(64 - x, y) for x, y in reversed(pts)]


def icon(f):
    ICONS[f.__name__.strip("_")] = f
    return f


# ---- Parts that several icons share ----

def axe(i, gleam=True):
    """Upright, edge to the left."""
    i.line((37, 6), (37, 60), w=4.6)
    i.poly(*curve((41, 10), (33, 11), (24, 9), (13, 4)), *curve((13, 4), (7, 17), (13, 33)), *curve((13, 33), (24, 25), (33, 23), (41, 24)))
    i.poly((41, 12), (47, 14), (47, 20), (41, 22))
    if gleam:
        i.line(*curve((18, 9), (13.6, 18), (17.5, 28)), w=1.7, cut=True)
    i.line((34, 27.5), (40, 27.5), w=1.6, cut=True)
    i.line((34, 52), (40, 54), w=1.6, cut=True)


def flame(i, inner=True):
    i.poly(*loop((33, 3), (38, 14), (47, 24), (53, 38), (48, 52), (36, 60), (24, 59), (13, 50), (12, 37), (18, 27), (21, 34), (26, 27), (27, 15)))
    if inner:
        i.poly(*loop((33, 30), (38, 40), (42, 47), (37, 55), (28, 55), (23, 47), (28, 41)), cut=True)


def heart(i):
    i.poly(*loop((32, 17), (39, 9), (50, 8), (58, 17), (56, 31), (45, 45), (32, 57), (19, 45), (8, 31), (6, 17), (14, 8), (25, 9)))


def drop(i):
    i.poly(*loop((32, 3), (38, 16), (47, 29), (50, 42), (43, 55), (32, 60), (21, 55), (14, 42), (17, 29), (26, 16)))


def flake(i, w=3.4):
    for a in range(6):
        i.turned(a * 60)
        i.line((32, 32), (32, 4), w=w)
        for y, l in ((20, 7), (11, 5)):
            i.line((32 - l, y - l * .75), (32, y), (32 + l, y - l * .75), w=w * .8)
    i.straight()


def horned(i, horns=True):
    if horns:
        for f in (False, True):
            i.turned(0, flip=f).line(*curve((22, 22), (12, 18), (8, 9), (13, 2)), w=7.5, taper=1.6)
            i.line((10.2, 17), (14.5, 12.4), w=1.4, cut=True)
        i.straight()
    i.poly(*loop(*both([(27, 13), (18, 18), (15, 28), (18, 42), (25, 55), (31, 61)])))
    for f in (False, True):
        i.turned(0, flip=f)
        i.poly((18.5, 28), (29, 33), (27.5, 37), (20, 34.5), cut=True)
        i.line((18, 24), (28.5, 28.5), w=1.7, cut=True)
        i.line(*curve((25, 42), (21, 47), (24, 51)), w=1.4, cut=True)
    i.straight()
    i.line((32, 33), (30, 42), (34, 42), w=1.5, cut=True)
    i.poly((25.5, 47), (38.5, 47), (36, 54), (28, 54), cut=True)
    for x in (27.5, 32, 36.5):
        i.poly((x - 1.9, 46.5), (x + 1.9, 46.5), (x, 51.5))


def skull(i):
    i.poly(*loop(*both([(28, 5), (16, 9), (9, 21), (11, 34), (18, 41)])))
    i.poly((20, 36), (44, 36), (42, 56), (22, 56))
    for x in (22.5, 41.5):
        i.disc(x, 28, 6, 6.6, cut=True)
    i.poly((32, 33), (28.5, 41), (35.5, 41), cut=True)
    for x in (27, 32, 37):
        i.line((x, 47), (x, 57), w=1.7, cut=True)


def bell_(i):
    i.arc(32, 8.5, 4.2, w=3)
    i.poly(*curve((32, 11), (23, 14), (18, 25), (16, 40), (8, 50)), *curve((56, 50), (48, 40), (46, 25), (41, 14), (32, 11)))
    i.line((9, 50), (55, 50), w=4)
    i.disc(32, 55.5, 5.2)
    i.line(*curve((14, 43.5), (32, 45), (50, 43.5)), w=1.8, cut=True)
    i.line(*curve((25, 20), (22.5, 28), (22, 37)), w=1.8, cut=True)


def flask_(i, level=True):
    i.poly((25, 4), (39, 4), (39, 10), (25, 10))
    i.poly(*curve((27, 9), (27, 21), (17, 32), (13, 46), (20, 59)), *curve((44, 59), (51, 46), (47, 32), (37, 21), (37, 9)))
    i.line((25.5, 13), (38.5, 13), w=1.8, cut=True)
    if level:
        i.poly(*curve((26, 27), (20, 35), (17.5, 43)), *curve((17.5, 43), (25, 41), (33, 44), (46.5, 42)), *curve((46.5, 42), (44, 35), (38, 27)), cut=True)


def link(i, x, y, deg, w=4.2, a=8.5, b=5.2):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    i.line(*[(x + math.cos(t) * a * c - math.sin(t) * b * s, y + math.cos(t) * a * s + math.sin(t) * b * c) for t in np.linspace(0, math.tau, 50)], w=w)


def shield_(i):
    i.poly(*curve((32, 4), (22, 9), (9, 10)), *curve((9, 10), (10, 32), (18, 48), (32, 60)), *curve((32, 60), (46, 48), (54, 32), (55, 10)), *curve((55, 10), (42, 9), (32, 4)))


def boot(i):
    i.poly(*curve((23, 6), (24, 22), (22, 36), (19, 46)), (19, 54), (54, 54), *curve((54, 54), (54, 46), (46, 42), (40, 38), (39, 24), (41, 6)))
    i.poly((19, 55), (54, 55), (54, 59), (19, 59))
    i.line((22, 13), (41, 13), w=1.8, cut=True)
    i.line((18, 54), (55, 54), w=1.5, cut=True)
    for y in (24, 30, 36):
        i.line((34, y), (40, y - 1), w=1.5, cut=True)


def arrow(i, a, b, w=4, h=8):
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    n = np.array([-d[1], d[0]])
    i.line(a, b - d * h, w=w)
    i.poly(b, b - d * h * 1.25 + n * h * .8, b - d * h * 1.25 - n * h * .8)


def star(i, x, y, r, n=4, inner=.3, cut=False, turn=0):
    i.poly(*[(x + math.sin(k * math.pi / n + turn) * r * (1 if k % 2 == 0 else inner), y - math.cos(k * math.pi / n + turn) * r * (1 if k % 2 == 0 else inner)) for k in range(2 * n)], cut=cut)


def page(i, torn=False):
    if torn:
        i.poly((13, 5), (51, 5), (51, 34), (46, 38), (43, 33), (37, 41), (32, 36), (27, 44), (22, 38), (17, 45), (13, 41))
    else:
        i.poly((13, 5), (42, 5), (51, 14), (51, 59), (13, 59))
        i.poly((42, 5), (42, 14), (51, 14), cut=True)
        i.poly((44, 6.5), (44, 12), (49.5, 12))


# ---- Blade ----

@icon
def b1(i):  # Keen Edge
    i.turned(18, k=.92, dx=3, dy=3)
    axe(i)
    i.straight()
    star(i, 12, 14, 11, inner=.2)


@icon
def b2(i):  # Long Arm
    i.turned(0, dx=6, dy=3, k=.86)
    shield_(i)
    i.straight()

    def spear(o):
        o.line((3, 61), (48, 16), w=4.2)
        o.poly((62, 2), (41, 8), (45, 19), (56, 23))
    i.over(spear)


@icon
def b3(i):  # Wide Eyes
    i.poly(*curve((2, 34), (15, 20), (32, 15), (49, 20), (62, 34)), *curve((62, 34), (49, 46), (32, 51), (15, 46), (2, 34)))
    i.disc(32, 33, 14, cut=True)
    i.disc(32, 33, 10.5)
    i.disc(32, 33, 4.6, cut=True)
    i.disc(36.5, 28.5, 2.6, cut=True)
    for x, y, a, b in ((32, 9, 32, 3), (17, 13, 13, 7), (47, 13, 51, 7), (5, 23, 1, 18), (59, 23, 63, 18)):
        i.line((x, y), (a, b), w=3, taper=1.4)


@icon
def b4(i):  # Mercy Stroke
    heart(i)
    i.poly((25, 0), (39, 0), (39, 32), (32, 48), (25, 32), cut=True)
    i.poly((29, 13), (35, 13), (35, 31), (32, 43), (29, 31))
    i.line((23, 12), (41, 12), w=3.6)
    i.line((32, 3), (32, 12), w=3.8)


@icon
def b5(i):  # Splinter
    shield_(i)
    crack = [(38, 0), (30, 15), (37, 25), (26, 36), (34, 46), (29, 64)]
    i.line(*crack, w=5, cut=True)
    i.line((37, 25), (50, 20), (60, 24), w=3.4, taper=1.5, cut=True)
    i.line((26, 36), (15, 33), (4, 38), w=3.4, taper=1.5, cut=True)
    i.line((34, 46), (44, 47), w=3, taper=1.2, cut=True)
    i.line((30, 15), (20, 17), w=3, taper=1.2, cut=True)


@icon
def b6(i):  # Headsman
    i.poly((8, 45), (56, 45), (52, 61), (12, 61))
    for x in (20, 33, 45):
        i.line((x, 50), (x - 1, 60), w=1.6, cut=True)

    def big(o):
        o.turned(-112, k=.95, dx=-5, dy=-7)
        axe(o)
    i.over(big, 1.6)


@icon
def blade(i):
    i.turned(-34, y=42, k=.92, dy=-1)
    axe(i)

    def other(o):
        o.turned(34, y=42, k=.92, dy=-1, flip=True)
        axe(o)
    i.over(other, 1.6)
    i.straight()


# ---- Winter ----

@icon
def w1(i):  # Cold Anger
    horned(i)
    i.poly((18, 28), (29.5, 34), (27, 40), (19, 36), cut=True)
    i.poly((46, 28), (34.5, 34), (37, 40), (45, 36), cut=True)
    for x in (24, 40):
        star(i, x, 34.4, 4.4, inner=.4)


@icon
def w2(i):  # Long Chain
    for k in range(4):
        link(i, 10 + k * 11.2, 54 - k * 11.2, -45, w=3.8, a=8.4, b=4.6)
    i.line((44, 20), (51, 13), w=4)
    i.line(*curve((50, 14), (59, 13), (60, 22), (53, 27), (47, 25)), w=4.6, taper=1.4)


@icon
def w3(i):  # White Fire
    flame(i)
    i.turned(0, y=52, k=.42, dy=3)
    flame(i, False)
    i.straight()
    for x, y, r in ((8, 18, 7), (55, 14, 8)):
        star(i, x, y, r, inner=.25)


@icon
def w4(i):  # Deep Frost
    for x, top, w, lean in ((32, 3, 8, 0), (18, 19, 6.5, -5), (46, 15, 6.5, 5), (7, 35, 5, -5), (57, 33, 5, 5)):
        i.poly((x + lean, top), (x + w + lean * .5, top + 12), (x + w * .7, 57), (x - w * .7, 57), (x - w + lean * .5, top + 12))
        i.line((x + lean, top + 5), (x + lean * .5 - 1, top + 15), (x - 1, 52), w=1.6, cut=True)
    i.line((3, 58), (61, 58), w=4)


@icon
def w5(i):  # Midnight
    i.disc(32, 32, 29)
    i.disc(32, 32, 24, cut=True)
    for k in range(12):
        a = k * math.pi / 6
        r = 17.5 if k % 3 == 0 else 19.5
        i.line((32 + math.sin(a) * r, 32 - math.cos(a) * r), (32 + math.sin(a) * 21.5, 32 - math.cos(a) * 21.5), w=2.6)
    i.line((32, 34), (32, 12.5), w=4.4, taper=1.6)
    i.line((30.2, 32), (30.2, 19), w=3)
    i.disc(32, 33, 4)
    i.arc(36, 41, 6.4, 60, 300, w=3, taper=2)


@icon
def w6(i):  # The Twelfth Night
    star(i, 32, 32, 30, 12, .55)
    i.disc(32, 32, 13.5, cut=True)
    star(i, 32, 32, 11.5, 6, .5)


@icon
def winter(i):
    flake(i, 3.8)


# ---- Blood ----

@icon
def r1(i):  # Thick Hide
    i.poly(*loop(*both([(27, 8), (24, 3), (20, 9), (8, 7), (4, 14), (14, 20), (17, 31), (14, 41), (4, 49), (9, 56), (20, 50), (27, 53), (31, 62)])))
    for x, y in ((25, 18), (39, 18), (32, 25), (24, 31), (40, 31), (32, 38), (26, 44), (38, 44)):
        i.line((x - 2.6, y - 2), (x, y + 2), (x + 2.6, y - 2), w=1.7, cut=True)


@icon
def r2(i):  # Deserter's Lungs
    i.line((32, 3), (32, 23), w=5)
    for y in (8, 13, 18):
        i.line((28, y), (36, y), w=1.3, cut=True)
    for f in (False, True):
        i.turned(0, flip=f)
        i.line((32, 22), (25, 29), w=4)
        i.poly(*loop((24, 13), (28, 22), (28.5, 40), (25, 50), (14, 57), (6, 53), (6, 38), (13, 21)))
        i.line(*curve((29, 25), (22, 32), (15, 42)), w=2.2, taper=1.2, cut=True)
        i.line((21, 33), (22, 44), w=1.8, taper=1.1, cut=True)
        i.line((18.5, 37), (12, 36), w=1.8, taper=1.1, cut=True)
    i.straight()


@icon
def r3(i):  # Deep Flask
    i.turned(0, k=.94, dx=-6, dy=1)
    flask_(i)
    i.straight()
    i.disc(50, 17, 13.5, cut=True)
    i.line((50, 8), (50, 26), w=5.4)
    i.line((41, 17), (59, 17), w=5.4)


@icon
def r4(i):  # Light Feet
    i.turned(0, k=.88, dx=8, dy=3)
    boot(i)
    i.straight()
    for y, a in ((20, 6), (31, 2), (42, 7)):
        i.line((a, y), (22, y), w=3.4, taper=2)


@icon
def r5(i):  # Blood Price
    drop(i)
    i.disc(32, 41, 11.5, cut=True)
    i.disc(32, 41, 8.8)
    i.line((32, 36.5), (32, 45.5), w=2.4, cut=True)
    i.line((28.6, 39.4), (35.4, 39.4), w=2.4, cut=True)


@icon
def r6(i):  # Not Yet
    heart(i)
    i.line((35, 4), (29, 20), (38, 29), (27, 41), (33, 60), w=4.2, cut=True)
    for x, y, s in ((17, 24, 1), (45, 35, 1)):
        i.line((x - 5, y - 3), (x + 5, y + 3), w=1.8, cut=True)
        i.line((x - 5, y + 3), (x + 5, y - 3), w=1.8, cut=True)
    for y in (17, 34, 47):
        i.line((23, y), (42, y + 1.5), w=2.6)


@icon
def _heart(i):
    heart(i)
    i.line(*curve((14, 24), (14.5, 17), (20, 14)), w=2.6, cut=True)


@icon
def blood(i):
    drop(i)
    i.line(*curve((21, 40), (23, 49), (30, 53)), w=2.6, cut=True)


# ---- Powers and what is carried ----

@icon
def chain(i):
    link(i, 13, 51, -45, w=4.6)
    link(i, 25, 39, -45, w=4.6)
    link(i, 37, 27, -45, w=4.6)
    i.line(*curve((42, 22), (46, 10), (57, 8), (60, 19), (52, 27)), w=6, taper=1.5)


@icon
def ember(i):
    i.turned(0, k=1.0, dx=-7, dy=-1)
    flame(i, False)

    def hot(o):
        o.turned(24, k=.80, dx=10, dy=10)
        axe(o)
    i.straight().over(hot, 2)


@icon
def frost(i):
    i.turned(0, k=.62, dy=-9)
    flake(i, 4.6)
    i.straight()
    i.arc(32, 45, 27, 15, 165, w=4, ry=12)
    i.arc(32, 45, 17, 25, 155, w=3, ry=7)


@icon
def hour(i):
    i.disc(29, 32, 27)
    i.disc(41, 27, 22, cut=True)
    star(i, 46, 27, 13, inner=.22)


@icon
def flask(i):
    flask_(i)


@icon
def ore(i):
    i.poly((20, 11), (38, 7), (53, 19), (59, 38), (49, 54), (22, 57), (6, 44), (8, 25))
    for a, b in (((20, 11), (27, 25)), ((27, 25), (43, 22)), ((43, 22), (53, 19)), ((27, 25), (20, 42)), ((20, 42), (6, 44)), ((20, 42), (40, 44)), ((40, 44), (43, 22)), ((40, 44), (49, 54))):
        i.line(a, b, w=1.9, cut=True)
    star(i, 51, 11, 11, inner=.2, cut=True)
    star(i, 52, 10, 9.5, inner=.2)


for n in range(1, 6):
    def _axe(i, n=n):
        i.turned(35, k=.98, dx=1, dy=1)
        axe(i)
        if n >= 2:
            i.poly((46, 11), (58, 17), (46, 23)) if n >= 4 else None
            for y in (34, 38, 42)[:n - 1]:
                i.line((34, y), (40, y + 1), w=1.5, cut=True)
        if n >= 3:
            star(i, 24, 17, 5, inner=.3, cut=True)
        i.straight()
    ICONS["axe_%d" % n] = _axe


# ---- Pages of the book, menus ----

@icon
def _map(i):
    i.poly((4, 14), (22, 7), (22, 51), (4, 58))
    i.poly((24, 7), (40, 14), (40, 58), (24, 51))
    i.poly((42, 14), (60, 7), (60, 51), (42, 58))
    i.line(*curve((9, 47), (15, 36), (24, 38), (31, 30), (36, 34)), w=2.2, cut=True)
    i.line((46, 22), (54, 30), w=2.8, cut=True)
    i.line((54, 20), (46, 32), w=2.8, cut=True)


@icon
def skills(i):
    i.line((32, 61), (32, 24), w=5, taper=3.4)
    i.line(*curve((32, 48), (18, 42), (13, 30)), w=3.6)
    i.line(*curve((32, 48), (46, 42), (51, 30)), w=3.6)
    for x, y, r in ((32, 13, 10), (12, 22, 8.4), (52, 22, 8.4)):
        i.disc(x, y, r)
        i.disc(x, y, r - 3.4, cut=True)
        i.disc(x, y, r - 5.6)
    i.line((22, 60), (42, 60), w=4)


@icon
def quests(i):
    i.poly((15, 8), (47, 8), (47, 52), (15, 52))
    i.disc(47, 12, 6.5)
    i.disc(47, 12, 2.4, cut=True)
    i.line((12, 53), (43, 53), w=9)
    i.line((12, 53), (41, 53), w=2, cut=True)
    for y, a in ((18, 38), (26, 41), (34, 36), (42, 40)):
        i.line((21, y), (a, y), w=2.4, cut=True)


@icon
def inventory(i):  # a tied sack
    i.poly(*loop(*both([(26, 21), (15, 29), (7, 44), (10, 57), (24, 61)])))
    i.poly((20, 5), (27, 9), (32, 4), (37, 9), (44, 5), (39, 18), (25, 18))
    i.line((23, 20), (41, 20), w=4.4)
    i.line((22, 23.6), (42, 23.6), w=1.7, cut=True)
    i.line((38, 21), (50, 25), (54, 34), w=2.6)
    i.line(*curve((18, 40), (15, 47), (17, 54)), w=2, cut=True)
    i.line(*curve((28, 29), (26, 36), (27, 41)), w=1.8, cut=True)


@icon
def settings(i):
    for k in range(8):
        i.turned(k * 45)
        i.poly((26.5, 10), (28.5, 2), (35.5, 2), (37.5, 10))
    i.straight()
    i.disc(32, 32, 23)
    i.disc(32, 32, 14.5, cut=True)
    for k in range(4):
        i.turned(k * 45 + 22)
        i.line((32, 16), (32, 48), w=3)
    i.straight()
    i.disc(32, 32, 7)
    i.disc(32, 32, 3, cut=True)


@icon
def resume(i):  # a lantern: on with the night
    i.arc(32, 11, 7, 180, 360, w=3)
    i.poly((22, 12), (42, 12), (47, 20), (17, 20))
    i.poly((17, 53), (47, 53), (50, 60), (14, 60))
    for x in (19, 45):
        i.line((x, 20), (x, 53), w=3.2)
    i.turned(0, k=.44, dy=5)
    flame(i, False)
    i.straight()


@icon
def reload(i):
    i.arc(32, 33, 22, -50, 230, w=6)
    i.poly((8, 2), (31, 10), (13, 26))


@icon
def quit(i):
    i.poly((8, 4), (40, 4), (40, 18), (35, 18), (35, 9), (13, 9), (13, 55), (35, 55), (35, 46), (40, 46), (40, 60), (8, 60))
    arrow(i, (22, 32), (61, 32), w=6, h=12)


@icon
def back(i):
    arrow(i, (58, 32), (5, 32), w=7, h=17)


@icon
def new(i):  # a candle, just lit
    i.turned(0, y=20, k=.40, dy=-6)
    flame(i, False)
    i.straight()
    i.line((32, 21), (32, 28), w=2)
    i.poly((24, 28), (40, 28), (40, 52), (24, 52))
    i.line(*curve((28, 27), (28.5, 36), (28, 40)), w=1.7, cut=True)
    i.poly((12, 52), (52, 52), (45, 60), (19, 60))
    i.arc(54, 50, 5.4, w=2.8)


@icon
def credits(i):  # a quill
    i.poly(*curve((60, 3), (38, 8), (22, 24), (18, 44)), *curve((18, 44), (38, 42), (52, 26), (60, 3)))
    i.line((58, 5), (6, 60), w=2.4, cut=True)
    i.line((44, 20), (5, 61), w=3, taper=1.8)
    for a, b in (((40, 18), (33, 20)), ((34, 25), (27, 27)), ((46, 24), (45, 31)), ((38, 31), (37, 38))):
        i.line(a, b, w=1.7, cut=True)


@icon
def level(i):
    star(i, 32, 34, 31, 5, .42)
    star(i, 32, 34, 14, 5, .42, cut=True)


@icon
def points(i):
    star(i, 32, 32, 31, 4, .36)
    i.disc(32, 32, 5, cut=True)


@icon
def xp(i):
    i.poly(*curve((32, 16), (22, 9), (4, 9)), *curve((4, 52), (22, 51), (32, 58)))
    i.poly(*curve((32, 16), (42, 9), (60, 9)), *curve((60, 52), (42, 51), (32, 58)))
    i.line((32, 15), (32, 58), w=2.2, cut=True)
    for y in (20, 29, 38):
        for f in (False, True):
            i.turned(0, flip=f).line(*curve((10, y), (19, y), (26, y + 4)), w=2, cut=True)
    i.straight()


@icon
def lock(i):
    i.arc(32, 25, 14, 180, 360, w=6)
    i.line((18, 25), (18, 32), w=6)
    i.line((46, 25), (46, 32), w=6)
    i.poly((8, 30), (56, 30), (56, 60), (8, 60))
    i.disc(32, 42, 5, cut=True)
    i.line((32, 43), (32, 53), w=4, cut=True)


# ---- Quests ----

@icon
def story(i):
    horned(i)


@icon
def camp(i):
    i.poly((32, 13), (60, 58), (4, 58))
    i.poly((32, 32), (41, 58), (23, 58), cut=True)
    i.line((32, 14), (22, 3), w=3.6, taper=1.8)
    i.line((32, 14), (42, 3), w=3.6, taper=1.8)
    i.line((24, 32), (15, 51), w=1.8, cut=True)
    i.line((40, 32), (49, 51), w=1.8, cut=True)


@icon
def names(i):  # a small flame over a grave
    i.poly(*curve((12, 60), (12, 38), (20, 26), (32, 23)), *curve((32, 23), (44, 26), (52, 38), (52, 60)))
    i.line((32, 33), (32, 52), w=3.4, cut=True)
    i.line((25, 39), (39, 39), w=3.4, cut=True)
    i.turned(0, y=20, k=.34, dy=-10)
    flame(i, False)
    i.straight()


@icon
def board(i):
    i.poly((8, 8), (56, 8), (56, 56), (8, 56))
    i.poly((13, 13), (51, 13), (51, 51), (13, 51), cut=True)
    i.turned(0, k=.58, dy=2)
    horned(i)
    i.straight()
    i.disc(32, 9, 4.5)
    i.disc(32, 9, 1.6, cut=True)


@icon
def bell(i):
    bell_(i)


@icon
def done(i):
    i.line((9, 35), (25, 51), w=7)
    i.line((25, 51), (55, 13), w=7)


# ---- Keepsakes ----

@icon
def rod(i):
    for a, l in ((-16, 5), (-8, 2), (0, 0), (8, 2), (16, 5)):
        i.turned(a + 28, y=44)
        i.line((32, 62), *curve((32, 40), (32.5, 24), (31 + a * .12, 1 + l)), w=3.4, taper=1.2)
        i.line((32, 20), (36, 13), w=1.6)
    i.turned(28, y=44)
    for y in (43, 48, 53):
        i.line((25, y), (39, y - 1), w=3)
    i.straight()


@icon
def broken(i):
    link(i, 12, 52, -45, w=4.6)
    link(i, 24, 40, -45, w=4.6)
    link(i, 54, 10, -45, w=4.6)
    i.arc(37, 27, 7, 100, 200, w=4.6)
    i.arc(42, 22, 7, -70, 20, w=4.6)
    for a, b in (((30, 17), (26, 9)), ((44, 35), (52, 40)), ((36, 14), (36, 6)), ((48, 30), (57, 31))):
        i.line(a, b, w=2.4, taper=1.2)


@icon
def marta(i):
    i.poly(*loop(*both([(27, 5), (14, 10), (9, 25), (13, 43), (24, 56), (31, 60)])))
    for f in (False, True):
        i.turned(0, flip=f)
        i.poly(*loop((15.5, 27), (21, 23.5), (27, 27), (21, 30)), cut=True)
        i.line(*curve((15, 19), (21, 16.5), (27, 19)), w=1.8, cut=True)
        i.line((10, 27), (3, 24), w=3.4)
    i.straight()
    i.line(*curve((32, 26), (29.5, 36), (32, 38.5), (35, 37.5)), w=1.8, cut=True)
    i.line(*curve((24, 45), (32, 48.5), (40, 45)), w=2.6, cut=True)
    i.line(*curve((19, 33), (20.5, 38), (19.5, 43)), w=1.5, taper=.8, cut=True)


@icon
def father(i):
    horned(i)
    i.line((27, 17), (31, 26), w=1.7, cut=True)
    i.line((37, 17), (33, 26), w=1.7, cut=True)


@icon
def half(i):
    page(i, True)
    for y, a, b in ((13, 19, 45), (20, 19, 41), (27, 19, 36)):
        i.line((a, y), (b, y), w=2.3, cut=True)
    for x, y in ((25, 52), (38, 49), (33, 59)):
        i.poly((x, y - 3), (x + 3, y + 1), (x - 2, y + 2))


@icon
def ledger(i):
    i.poly((12, 4), (52, 4), (52, 60), (12, 60), (8, 56), (8, 8))
    i.line((16, 4), (16, 60), w=2, cut=True)
    for y in (4, 47):
        i.line((44, y + 4.5), (52, y + 4.5), w=0.1, cut=True)
    i.poly((40, 27), (57, 27), (57, 37), (40, 37), cut=True)
    i.poly((42, 29), (58, 29), (58, 35), (42, 35))
    i.line((26, 12), (26, 24), w=2.6, cut=True)
    i.line((21, 16), (31, 16), w=2.6, cut=True)
    i.poly((45, 4), (52, 4), (52, 11), cut=True)
    i.poly((45, 60), (52, 60), (52, 53), cut=True)


@icon
def bishop(i):
    i.disc(32, 41, 20.5)
    i.disc(32, 41, 14.5, cut=True)
    i.poly((21, 13), (27, 5), (37, 5), (43, 13), (37, 25), (27, 25))
    i.poly((25, 13.5), (28.5, 8.5), (35.5, 8.5), (39, 13.5), (35, 21), (29, 21), cut=True)
    i.poly((28, 13.5), (30, 10.7), (34, 10.7), (36, 13.5), (32, 19))


# ---- The twelve lost names, in the order of the story ----

@icon
def n0(i):  # a wooden top
    i.line((32, 3), (32, 16), w=4.4)
    i.poly(*loop((32, 13), (50, 17), (55, 26), (45, 41), (32, 53), (19, 41), (9, 26), (14, 17)))
    i.line((32, 50), (32, 61), w=3.4, taper=1.4)
    i.line(*curve((11, 25), (32, 30), (53, 25)), w=2, cut=True)
    i.line(*curve((16, 34), (32, 38), (48, 34)), w=2, cut=True)


@icon
def n1(i):  # a ribbon
    for f in (False, True):
        i.turned(0, flip=f)
        i.poly(*loop((32, 22), (20, 9), (6, 9), (4, 24), (14, 33)))
        i.poly(*loop((25, 21), (17, 16), (12, 19), (14, 25)), cut=True)
        i.poly((30, 25), (26, 24), (14, 58), (21, 54), (26, 60))
    i.straight()
    i.disc(32, 22, 7.6, cut=True)
    i.disc(32, 22, 5.6)


@icon
def n2(i):  # a tin soldier with no head
    i.poly((22, 16), (42, 16), (44, 38), (20, 38))
    i.poly((22, 40), (30.5, 40), (30, 55), (22, 55))
    i.poly((33.5, 40), (42, 40), (42, 55), (34, 55))
    i.line((27, 14), (37, 14), w=2.4)
    i.line((14, 59), (50, 59), w=5)
    i.line((19, 19), (15, 35), w=5)
    i.line((45, 19), (50, 32), w=5)
    i.line((52, 5), (52, 56), w=2.8)
    i.line((24, 19), (40, 36), w=2, cut=True)
    i.line((40, 19), (24, 36), w=2, cut=True)


@icon
def n3(i):  # a comb with four teeth
    i.poly(*curve((6, 28), (6, 14), (32, 8), (58, 14), (58, 28)))
    for x in (9, 26, 32, 55):
        i.line((x, 24), (x, 56), w=4, taper=2.4)
    for x in (14.6, 20, 38, 43.6, 49):
        i.line((x, 27), (x, 32), w=3.6)
    i.line(*curve((13, 19), (32, 14.5), (51, 19)), w=2, cut=True)


@icon
def n4(i):  # one mitten
    i.poly(*loop((24, 46), (20, 30), (22, 12), (33, 4), (45, 10), (49, 28), (46, 46)))
    i.poly(*loop((24, 42), (10, 32), (6, 21), (13, 18), (23, 27)))
    i.line((23, 54), (47, 54), w=8.6)
    i.line((21, 48), (49, 48), w=1.8, cut=True)
    for x in (27, 33, 39, 45):
        i.line((x, 51), (x, 58), w=1.5, cut=True)
    star(i, 35, 25, 7.5, 6, .3, cut=True)


@icon
def n5(i):  # a page of sums
    page(i)
    for y in (22, 34):
        i.line((20, y), (28, y), w=2.3, cut=True)
        i.line((24, y - 4), (24, y + 4), w=2.3, cut=True)
        i.line((33, y - 1.8), (43, y - 1.8), w=2.1, cut=True)
        i.line((33, y + 2.4), (43, y + 2.4), w=2.1, cut=True)
    i.line((21, 48), (27, 53), (40, 44), w=2.8, cut=True)


@icon
def n6(i):  # a willow whistle
    i.line((9, 55), (47, 17), w=12)
    i.line((44, 20), (52, 12), w=8)
    i.line((14, 46), (19, 51), w=1.6, cut=True)
    i.poly((35, 21), (42, 28), (36, 28), cut=True)
    for x in (30, 23):
        i.disc(x, 64 - x, 2.3, cut=True)
    i.arc(52, 12, 9, -120, -40, w=2.4)
    i.arc(52, 12, 9, 10, 80, w=2.4)


@icon
def n7(i):  # a doll
    i.disc(32, 14, 10.5)
    i.poly((27, 25), (37, 25), (52, 56), (12, 56))
    i.line((28, 28), (12, 39), w=4.6)
    i.line((36, 28), (52, 39), w=4.6)
    i.line((26, 56), (26, 61), w=4)
    i.line((38, 56), (38, 61), w=4)
    i.disc(28.4, 14, 1.5, cut=True)
    i.disc(35.6, 14, 1.5, cut=True)
    i.line(*curve((28.5, 18.5), (32, 20), (35.5, 18.5)), w=1.3, cut=True)
    i.line((25, 35), (39, 35), w=1.8, cut=True)
    i.line(*curve((16, 50), (32, 47), (48, 50)), w=1.8, cut=True)


@icon
def n8(i):  # a stone with a hole
    i.poly(*loop((20, 9), (40, 6), (56, 20), (58, 40), (44, 56), (22, 57), (7, 43), (6, 24)))
    i.poly(*loop((26, 24), (37, 22), (42, 31), (36, 40), (26, 39), (22, 31)), cut=True)
    i.line(*curve((14, 26), (16, 19), (23, 14)), w=2, cut=True)
    i.line(*curve((50, 38), (46, 46), (39, 49)), w=2, cut=True)


@icon
def n9(i):  # a horseshoe nail bent into a ring
    i.arc(32, 37, 19, -70, 262, w=6, taper=3)
    i.poly((31, 9), (45, 7), (47, 17), (36, 23))
    i.line((36, 20), (46, 17), w=1.6, cut=True)


@icon
def n10(i):  # a boy's spade
    i.turned(35)
    i.line((32, 6), (32, 38), w=4)
    i.line((25, 5), (39, 5), w=4.4)
    i.poly(*curve((21, 34), (43, 34)), *curve((43, 34), (43, 50), (32, 63)), *curve((32, 63), (21, 50), (21, 34)))
    i.line((32, 38), (32, 50), w=2, cut=True)
    i.straight()


@icon
def n11(i):  # a bootlace with eleven knots
    p = curve((5, 13), (28, 9), (50, 11), (58, 21), (48, 30), (28, 31), (9, 33), (6, 44), (18, 52), (38, 51), (59, 56))
    i.line(*p, w=2.8)
    for k in range(11):
        x, y = p[int((k + .5) / 11 * len(p))]
        i.disc(x, y, 4.3)
        i.line((x - 1.6, y - 1.6), (x + 1.6, y + 1.6), w=1.2, cut=True)
    for x, y in ((5, 13), (59, 56)):
        i.line((x - 2, y), (x + 2, y), w=4)


# ---- Settings ----

@icon
def difficulty(i):
    skull(i)


@icon
def subtitles(i):
    i.poly(*loop((10, 10), (54, 10), (60, 26), (54, 43), (10, 43), (4, 26)))
    i.poly((16, 40), (34, 40), (15, 59))
    i.line((15, 22), (49, 22), w=3, cut=True)
    i.line((15, 31), (39, 31), w=3, cut=True)


@icon
def shake(i):
    i.turned(-10)
    i.poly((18, 20), (46, 20), (46, 44), (18, 44))
    i.poly((26, 14), (38, 14), (38, 21), (26, 21))
    i.disc(32, 32, 8.4, cut=True)
    i.disc(32, 32, 5)
    i.straight()
    for f in (False, True):
        i.turned(0, flip=f)
        i.arc(26, 32, 17, 140, 220, w=3)
        i.arc(26, 32, 24, 145, 215, w=3)
    i.straight()


@icon
def sensitivity(i):
    i.poly(*loop((32, 6), (46, 10), (49, 28), (46, 52), (32, 59), (18, 52), (15, 28), (18, 10)))
    i.line((32, 5), (32, 27), w=2.2, cut=True)
    i.line(*curve((14, 28), (32, 31), (50, 28)), w=2.2, cut=True)
    i.line((32, 13), (32, 20), w=5.8, cut=True)
    i.line((32, 13.5), (32, 19.5), w=3)
    i.poly((3, 32), (10, 25), (10, 39))
    i.poly((61, 32), (54, 25), (54, 39))


@icon
def invert_y(i):
    arrow(i, (20, 58), (20, 5), w=6, h=13)
    arrow(i, (44, 6), (44, 59), w=6, h=13)


@icon
def quality(i):
    i.poly((3, 8), (61, 8), (61, 56), (3, 56))
    i.poly((8, 13), (56, 13), (56, 51), (8, 51), cut=True)
    i.poly((8, 51), (24, 24), (35, 41), (42, 33), (56, 51))
    i.disc(45, 22, 5)


@icon
def fps(i):
    i.arc(32, 40, 26, 180, 360, w=5)
    for a in (205, 235, 270, 305, 335):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        i.line((32 + c * 18, 40 + s * 18), (32 + c * 21, 40 + s * 21), w=2.8)
    i.line((32, 41), (47, 24), w=5, taper=1.8)
    i.disc(32, 41, 5.5)
    i.line((8, 54), (56, 54), w=4)


@icon
def fullscreen(i):
    for k in range(4):
        i.turned(k * 90)
        i.line((7, 22), (7, 7), (22, 7), w=5.4)
        i.line((9, 9), (22, 22), w=4)
    i.straight()


@icon
def vsync(i):
    i.poly((3, 9), (61, 9), (61, 47), (3, 47))
    i.poly((8, 14), (56, 14), (56, 42), (8, 42), cut=True)
    i.line((14, 23), (34, 23), w=3.6)
    i.line((30, 33), (50, 33), w=3.6)
    i.line((32, 47), (32, 55), w=6)
    i.line((19, 57), (45, 57), w=4)


@icon
def master(i):
    i.poly((4, 23), (15, 23), (31, 8), (31, 56), (15, 41), (4, 41))
    i.arc(31, 32, 11, -50, 50, w=4)
    i.arc(31, 32, 19.5, -50, 50, w=4)
    i.arc(31, 32, 28, -50, 50, w=4)


@icon
def music(i):
    i.line((22, 50), (22, 12), w=4)
    i.line((52, 43), (52, 6), w=4)
    i.poly((20, 9), (54, 3), (54, 15), (20, 21))
    for x, y in ((14.5, 51), (44.5, 44.5)):
        i.turned(-18, x, y).disc(x, y, 9.5, 7)
    i.straight()


@icon
def sfx(i):  # an anvil and sparks
    i.poly((4, 27), (17, 27), (17, 24), (58, 24), (58, 33), (44, 38), (42, 47), (50, 55), (50, 60), (16, 60), (16, 55), (25, 47), (23, 39), (12, 37))
    for a, b in (((36, 17), (36, 5)), ((27, 17), (20, 8)), ((45, 17), (52, 8))):
        i.line(a, b, w=3.4, taper=1.6)


@icon
def voice(i):
    i.poly(*curve((9, 60), (12, 47), (6, 36), (6, 20), (17, 7), (30, 6), (38, 13)), *curve((38, 13), (39, 24), (45, 33)), (40, 35), (40, 39), (36, 41), (40, 44), (38, 51), (28, 51), (28, 60))
    i.arc(39, 41, 12, -40, 40, w=3.4)
    i.arc(39, 41, 20, -40, 40, w=3.4)


# ---- Buttons of the mouse and the pad ----

def mouse(i, right):
    body = loop((32, 4), (47, 8), (51, 28), (48, 52), (32, 60), (16, 52), (13, 28), (17, 8))
    i.poly(*body)
    i.turned(0, k=.80)
    i.poly(*body, cut=True)
    i.turned(0, flip=right)
    i.poly(*curve((30, 9.5), (22, 11), (18.6, 17), (17.6, 28)), (30, 28))
    i.straight()
    i.line((14, 31), (50, 31), w=3)
    i.line((32, 6), (32, 31), w=3)


@icon
def mouse_l(i):
    mouse(i, False)


@icon
def mouse_r(i):
    mouse(i, True)


@icon
def mouse_m(i):  # the wheel
    body = loop((32, 4), (47, 8), (51, 28), (48, 52), (32, 60), (16, 52), (13, 28), (17, 8))
    i.poly(*body)
    i.turned(0, k=.80)
    i.poly(*body, cut=True)
    i.straight()
    i.line((32, 18), (32, 29), w=8)


@icon
def keys(i):
    i.poly((3, 15), (61, 15), (61, 49), (3, 49))
    for y, xs in ((23, (11, 21.5, 32, 42.5, 53)), (32, (11, 21.5, 32, 42.5, 53)), (41, (11, 53))):
        for x in xs:
            i.poly((x - 3, y - 2.6), (x + 3, y - 2.6), (x + 3, y + 2.6), (x - 3, y + 2.6), cut=True)
    i.poly((18.5, 38.4), (45.5, 38.4), (45.5, 43.6), (18.5, 43.6), cut=True)


for _n, _a in (("up", 0), ("right", 90), ("down", 180), ("left", 270)):
    ICONS["go_" + _n] = lambda i, a=_a: arrow(i.turned(a), (32, 58), (32, 6), w=7, h=17)


@icon
def use(i):  # an open hand
    for a, b in (((22, 34), (18, 14)), ((29, 32), (28, 8)), ((36, 32), (38, 9)), ((43, 35), (47, 16))):
        i.line(a, b, w=6.2)
    i.line((22, 48), (9, 34), w=7)
    i.poly(*loop((19, 32), (32, 29), (46, 32), (45, 48), (38, 60), (26, 60), (18, 48)))
    i.line(*curve((26, 41), (32, 46), (40, 44)), w=1.8, cut=True)


@icon
def dodge(i):  # out of the way of a blade
    i.poly((52, 3), (59, 3), (59, 40), (55.5, 47), (52, 40))
    i.line((48, 48), (63, 48), w=4)
    i.line((55.5, 48), (55.5, 60), w=4)
    i.arc(28, 40, 17, 0, -150, w=5)
    i.poly((3, 28), (23, 32), (8, 47))
    i.disc(45, 46, 4)


@icon
def cross(i):  # a wayside cross under its small roof
    i.line((32, 18), (32, 62), w=6)
    i.line((17, 33), (47, 33), w=5.5)
    i.line((32, 5), (11, 22), w=4.6)
    i.line((32, 5), (53, 22), w=4.6)


@icon
def hunthorn(i):  # a curved horn on its strap
    pts = [(9, 20), (12, 34), (22, 45), (36, 48), (50, 42)]
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        i.line(a, b, w=5 + k * 3.4)
    i.line((47, 31), (57, 51), w=5)
    i.line((14, 17), (34, 9), w=3.4)
    i.line((34, 9), (50, 29), w=3.4)


@icon
def candles(i):  # three candle ends, burnt to different heights
    for x, top in ((15, 34), (32, 22), (49, 42)):
        i.poly((x - 6, top), (x + 6, top), (x + 6, 58), (x - 6, 58))
        i.poly((x, top - 19), (x + 5, top - 9), (x, top - 4), (x - 5, top - 9))


@icon
def sneak(i):  # two soft footprints
    for x, y in ((21, 38), (43, 24)):
        i.disc(x, y - 6, 8)
        i.poly((x - 7.5, y - 5), (x + 7.5, y - 5), (x + 5, y + 7), (x - 5, y + 7))
        i.disc(x, y + 14, 5.5)


@icon
def target(i):
    i.arc(32, 32, 20, w=5)
    i.disc(32, 32, 5.5)
    for a in range(4):
        i.turned(a * 90).line((32, 3), (32, 19), w=5)
    i.straight()


@icon
def nobody(i):  # a mask with nothing behind it
    i.poly(*loop(*both([(28, 4), (15, 9), (10, 24), (14, 42), (24, 56), (31, 60)])))
    for x in (22, 42):
        i.disc(x, 28, 6.5, 4, cut=True)


@icon
def pyre(i):  # a book on fire
    i.turned(0, y=30, k=.82, dy=-8)
    flame(i)
    i.straight()

    def book(o):
        o.poly(*curve((32, 47), (20, 41), (4, 44)), (4, 58), *curve((4, 58), (20, 55), (32, 61)), *curve((32, 61), (44, 55), (60, 58)), *curve((60, 44), (44, 41), (32, 47)))
        o.line((32, 47), (32, 61), w=2, cut=True)
    i.over(book)


def cross(i, turn):
    for a, b, c, d in ((22, 3, 42, 61), (3, 22, 61, 42)):
        i.poly((a, b), (c, b), (c, d), (a, d))
    for a, b, c, d in ((26, 7, 38, 57), (7, 26, 57, 38)):
        i.poly((a, b), (c, b), (c, d), (a, d), cut=True)
    i.turned(turn)
    i.poly((22, 3), (42, 3), (42, 23), (22, 23))
    i.straight()


for _n, _a in (("up", 0), ("right", 90), ("down", 180), ("left", 270)):
    ICONS["pad_" + _n] = lambda i, a=_a: cross(i, a)


# ---- Cutting ----


# ---- Techniques ----

def _swung(i, deg, k=.8, dx=0, dy=0, flip=False):
    i.turned(deg, k=k, dx=dx, dy=dy, flip=flip)
    axe(i)
    i.straight()


@icon
def t_cut(i):  # Rising Cut
    i.arc(24, 42, 14, 60, 330, w=4, taper=1.2)
    _swung(i, 38, .72, 9, -8)


@icon
def t_guard(i):  # Behind the Axe
    shield_(i)

    def a(o):
        _swung(o, 58, .86, 2, 0)
    i.over(a, 2.6)


@icon
def t_hook(i):  # The Hook
    i.turned(0, k=.78, dx=-13, dy=6)
    shield_(i)
    i.straight()

    def a(o):
        _swung(o, 24, .84, 10, -4)
    i.over(a, 2.4)


@icon
def t_shove(i):  # The Shove
    i.turned(0, k=.74, dx=-14)
    shield_(i)
    i.straight()
    for y, l in ((20, 50), (32, 60), (44, 50)):
        arrow(i, (38, y), (l, y), w=3.4, h=6.5)


@icon
def t_reap(i):  # The Reaper
    i.arc(32, 32, 27, 20, 330, w=5, taper=1.2)
    _swung(i, -48, .66)


@icon
def t_hurl(i):  # The Long Throw
    _swung(i, 62, .66, 10, -8)
    for a, b in (((4, 60), (17, 48)), ((4, 47), (13, 39)), ((17, 61), (26, 52))):
        i.line(a, b, w=3.4, taper=1)


@icon
def t_split(i):  # The Splitter
    i.poly((8, 40), (28, 40), (32, 50), (36, 40), (56, 40), (53, 60), (11, 60))
    i.line((32, 50), (30, 55), (33, 60), w=2.2, cut=True)

    def a(o):
        _swung(o, 180, .7, 5, -11, flip=True)
    i.over(a, 2)


@icon
def t_leap(i):  # The Woodcutter's Leap
    _swung(i, -118, .62, 8, 8)
    i.line(*curve((5, 56), (8, 20), (28, 8), (44, 18)), w=4, taper=1.4)
    for x in (30, 42, 54):
        i.line((x, 61), (x + 3, 55), w=2.6)


@icon
def beak(i):  # Shears, half open
    for s in (-1, 1):
        i.poly((32 + s * 1, 38), (32 + s * 13, 4), (32 + s * 17, 8), (32 + s * 7, 38))
        i.line((32 + s * 3, 36), (32 - s * 9, 47), w=4.6)
        i.line(*loop((32 - s * 9, 47), (32 - s * 19, 49), (32 - s * 18, 60), (32 - s * 8, 58)), w=4.2)
    i.dot((32, 37), 2.2, cut=True) if hasattr(i, "dot") else None


# ---- What grows beside the limbs, and the wanderer's tree ----

def _small_flake(i, x, y, r):
    for a in range(0, 180, 60):
        c, s = math.cos(math.radians(a + 30)) * r, math.sin(math.radians(a + 30)) * r
        i.line((x - c, y - s), (x + c, y + s), w=3)
        for k in (-1, 1):
            for t in (-35, 35):
                e = math.radians(a + 30 + t)
                i.line((x + k * c * .5, y + k * s * .5), (x + k * (c * .5 + math.cos(e) * r * .42), y + k * (s * .5 + math.sin(e) * r * .42)), w=2.2)


@icon
def b7(i):  # The Mill
    i.arc(32, 32, 28, 10, 160, w=5, taper=1.2)
    i.arc(32, 32, 28, 190, 340, w=5, taper=1.2)
    _swung(i, 45, .62)


@icon
def b8(i):  # The Answer
    i.line((4, 8), (46, 58), w=5)
    i.over(lambda o: _swung(o, 45, .8, 3, -3))
    star(i, 14, 48, 11, inner=.25)


@icon
def b9(i):  # The Second Tree
    i.line((7, 62), (7, 22), w=7)
    i.line((57, 62), (57, 22), w=7)
    i.line(*curve((9, 22), (20, 7), (40, 5), (55, 20)), w=2, taper=4.5)
    _swung(i, 25, .52, 0, 8)


@icon
def w7(i):  # Cold Iron
    _swung(i, 25, .82, 8, 2)

    def cold(o):
        _small_flake(o, 17, 47, 14)
    i.over(cold)


@icon
def w8(i):  # Midwinter Fire
    for a in range(0, 360, 60):
        i.turned(a, k=.36, dx=math.sin(math.radians(a)) * 21, dy=-math.cos(math.radians(a)) * 21)
        flame(i, False)
    i.straight()
    i.disc(32, 32, 6)


@icon
def w9(i):  # White Breath
    for y, x, r in ((20, 44, 9), (34, 53, 8), (47, 38, 7)):
        i.line((4, y), (x, y), w=2, taper=4.6)
        i.arc(x, y - r, r, 90, -150, w=4.6, taper=2)


@icon
def r7(i):  # The Ram
    i.line(*curve((20, 60), (24, 44), (34, 34)), w=15, taper=13)
    i.disc(43, 22, 9)
    i.poly(*loop((30, 26), (44, 32), (50, 44), (42, 54), (30, 46)))
    for x in (57, 62):
        i.line((x, 34), (x, 52), w=2.6)
    for y, a in ((22, 4), (34, 1), (46, 5)):
        i.line((a, y), (18, y), w=3.2, taper=1.6)


@icon
def r8(i):  # Oak Haft
    i.line((10, 58), (54, 6), w=9)
    for a, b in (((15, 49), (29, 33)), ((22, 48), (36, 31)), ((36, 24), (48, 10))):
        i.line(a, b, w=1.4, cut=True)
    for x, y, d in ((16, 26, 20), (48, 42, 200)):
        i.turned(d, x, y, 1)
        i.poly(*loop((x, y - 14), (x + 6, y - 8), (x + 4, y - 2), (x + 8, y + 4), (x + 2, y + 12), (x - 2, y + 12), (x - 8, y + 4), (x - 4, y - 2), (x - 6, y - 8)))
        i.line((x, y - 9), (x, y + 13), w=1.4, cut=True)
        i.straight()


@icon
def r9(i):  # Cornered
    heart(i)
    i.poly((33, 2), (26, 24), (36, 32), (27, 60), (42, 30), (33, 23), (40, 8), cut=True)


@icon
def s1(i):  # Dead Men's Pockets
    i.poly(*loop((14, 22), (50, 22), (57, 42), (48, 60), (16, 60), (7, 42)))
    i.line((16, 22), (48, 22), w=3, cut=True)
    i.poly((18, 18), (12, 6), (24, 10), (32, 4), (40, 10), (52, 6), (46, 18))
    i.disc(32, 42, 10, cut=True)
    i.disc(32, 42, 7)


@icon
def s2(i):  # Careful Hands
    i.line((14, 60), (42, 20), w=5)
    i.line(*curve((18, 10), (36, 12), (52, 26), (56, 42)), w=6, taper=2)
    star(i, 14, 28, 11, inner=.22)


@icon
def s3(i):  # Nose for Silver
    i.disc(28, 28, 23)
    i.disc(28, 28, 17.5, cut=True)
    i.line((45, 45), (60, 60), w=7)
    star(i, 28, 28, 14, inner=.24)


@icon
def s4(i):  # Leftovers
    i.turned(28, k=.86)
    flask_(i)
    i.straight()
    for x, y in ((8, 54), (18, 60), (54, 58)):
        i.disc(x, y, 3)


def chest_(i):
    i.poly(*curve((6, 30), (8, 16), (18, 11), (32, 11)), *curve((32, 11), (46, 11), (56, 16), (58, 30)))
    i.poly((6, 33), (58, 33), (58, 57), (6, 57))
    for x in (16, 48):
        i.line((x, 13), (x, 57), w=1.8, cut=True)
    i.disc(32, 35, 7, cut=True)
    i.disc(32, 35, 4.4)


@icon
def chest(i):
    chest_(i)


@icon
def s5(i):  # False Bottom
    i.turned(0, k=.86, dy=-8)
    chest_(i)
    i.straight()
    i.line((9, 56), (55, 56), w=4)
    for x in (18, 32, 46):
        star(i, x, 61, 4, inner=.3)


@icon
def s6(i):  # Smith's Friend
    i.poly((4, 34), (18, 38), (18, 34), (58, 34), (58, 43), (42, 47), (44, 56), (52, 61), (14, 61), (22, 56), (24, 47), (12, 44))
    i.turned(-28, k=1, dx=4, dy=-3)
    i.line((30, 28), (54, 28), w=3.6)
    i.poly((18, 20), (31, 20), (31, 36), (18, 36))
    i.straight()


@icon
def scavenger(i):  # an open sack with silver in it
    i.poly(*loop((14, 26), (50, 26), (59, 46), (48, 61), (16, 61), (5, 46)))
    i.line(*curve((12, 26), (32, 32), (52, 26)), w=2, cut=True)
    for x, y, r in ((22, 17, 7), (35, 12, 8), (45, 19, 6)):
        i.poly(*[(x + math.cos(a) * r, y + math.sin(a) * r) for a in np.linspace(.4, math.tau + .4, 6)[:-1]])


@icon
def road(i):  # a road to the mountains
    i.poly((2, 34), (18, 10), (28, 24), (40, 6), (62, 34))
    i.poly((29, 38), (35, 38), (56, 62), (8, 62))
    for y, h, w in ((42, 3, 1.6), (49, 4, 2.4), (57, 5, 3.4)):
        i.line((32, y), (32, y + h), w=w, cut=True)


@icon
def y1(i):  # Road Legs
    i.turned(-12, k=.8, dx=8, dy=-3)
    boot(i)
    i.straight()
    i.line(*curve((4, 58), (24, 62), (44, 58), (62, 60)), w=3.6)
    for y, a in ((20, 3), (32, 6)):
        i.line((a, y), (18, y), w=3, taper=1.6)


@icon
def y2(i):  # Open Ears
    i.line(*curve((18, 58), (30, 58), (34, 46), (44, 36), (48, 22), (38, 8), (22, 8), (14, 24)), w=5.5)
    i.line(*curve((24, 26), (28, 17), (37, 19), (37, 28), (29, 36), (31, 43)), w=4)
    for r in (9, 17):
        i.arc(48, 40, r, -20, 60, w=3)


@icon
def y3(i):  # Snow Eyes
    i.poly(*curve((2, 32), (16, 17), (32, 13), (48, 17), (62, 32)), *curve((62, 32), (48, 47), (32, 51), (16, 47), (2, 32)))
    i.disc(32, 32, 15.5, cut=True)
    _small_flake(i, 32, 32, 11)


@icon
def y4(i):  # Bell Song
    i.turned(0, k=.74)
    bell_(i)
    i.straight()
    for r in (29,):
        i.arc(32, 32, r, -38, 38, w=3.4)
        i.arc(32, 32, r, 142, 218, w=3.4)


@icon
def y5(i):  # Weather Sense
    i.poly(*loop((12, 30), (20, 16), (34, 11), (46, 19), (57, 24), (57, 37), (44, 41), (16, 41), (6, 37)))
    for x, y in ((16, 51), (32, 56), (48, 51)):
        i.turned(0, x, y, 1)
        for a in range(3):
            c, s = math.cos(a * math.pi / 3) * 6, math.sin(a * math.pi / 3) * 6
            i.line((x - c, y - s), (x + c, y + s), w=1.9)
        i.straight()


@icon
def y6(i):  # The Old Paths
    i.line((32, 62), (32, 6), w=5)
    i.poly((32, 9), (54, 9), (62, 16), (54, 23), (32, 23))
    i.poly((32, 27), (10, 27), (2, 34), (10, 41), (32, 41))
    i.line((18, 62), (46, 62), w=4)


# ---- Trade: goods, armor, food and drink ----

def coin_(i, x, y, r, face=True):
    i.disc(x, y, r)
    i.arc(x, y, r * .76, w=1.7, cut=True)
    if face:
        i.line((x, y - r * .42), (x, y + r * .42), w=2.2, cut=True)
        i.line((x - r * .28, y - r * .14), (x + r * .28, y - r * .14), w=2.2, cut=True)


@icon
def coins(i):
    for y in (55, 47, 39):
        i.disc(22, y, 17, 6.4)
        i.arc(22, y - 1.6, 17, 8, 172, w=1.6, cut=True, ry=6.4)
    i.over(lambda o: coin_(o, 43, 24, 18))


@icon
def trade(i):  # a pair of scales
    i.line((32, 8), (32, 56), w=4)
    i.poly((20, 60), (24, 54), (40, 54), (44, 60))
    i.line(*curve((8, 19), (20, 14), (32, 15), (44, 14), (56, 19)), w=3.8)
    i.disc(32, 8, 4.4)
    for x in (10, 54):
        i.line((x, 19), (x - 8, 39), w=1.7)
        i.line((x, 19), (x + 8, 39), w=1.7)
        i.poly(*curve((x - 10, 39), (x - 6, 46), (x, 48), (x + 6, 46), (x + 10, 39)))


@icon
def estoc(i):
    i.turned(45)
    i.poly((32, -8), (35, 2), (34.6, 44), (29.4, 44), (29, 2))
    i.line((32, 2), (32, 40), w=1.4, cut=True)
    i.line(*curve((19, 47), (26, 44), (38, 44), (45, 47)), w=4)
    i.line((32, 46), (32, 62), w=4.6)
    i.disc(32, 67, 4.8)
    i.straight()


@icon
def mace(i):
    i.turned(40)
    i.line((32, 24), (32, 68), w=4.4)
    i.poly(*both([(32, -6), (28, 0), (17, 5), (15, 16), (20, 26), (29, 29)]))
    for x in (24.5, 32, 39.5):
        i.line((x, 3), (x, 25), w=1.9, cut=True)
    for y in (48, 54, 60):
        i.line((28, y), (36, y + 2), w=1.6, cut=True)
    i.disc(32, 69, 4.4)
    i.straight()


@icon
def hammer(i):
    i.turned(35, k=.88)
    i.line((32, 8), (32, 70), w=4.8)
    i.poly((12, 4), (17, 3), (17, 7), (38, 8), (38, 18), (17, 19), (17, 23), (12, 22))
    i.poly(*curve((38, 8), (48, 10), (58, 19)), *curve((58, 19), (47, 17), (38, 18)))
    i.poly((29, 3), (32, -8), (35, 3))
    i.line((29, 28), (35, 28), w=1.7, cut=True)
    i.line((29, 58), (35, 60), w=1.7, cut=True)
    i.straight()


def coat_(i, sleeves):
    i.poly(*both([(25, 6), (17, 9), (15, 22), (18, 34), (12, 58)]))
    if sleeves:
        for q in (False, True):
            i.turned(0, flip=q)
            i.poly((16, 9), (6, 17), (3, 33), (11, 36), (15, 24))
        i.straight()
    i.poly((26, 4), (38, 4), (32, 15), cut=True)


@icon
def jack(i):
    coat_(i, True)
    for x in (22, 28.5, 35.5, 42):
        i.line((32 + (x - 32) * .8, 16), (x, 35), (32 + (x - 32) * 1.5, 57), w=1.5, cut=True)
    i.line((17, 37), (47, 37), w=3, cut=True)


@icon
def buff(i):
    coat_(i, False)
    i.line((32, 14), (32, 58), w=1.8, cut=True)
    for y in (18, 23, 28):
        i.disc(28, y, 1.7, cut=True)
        i.disc(36, y, 1.7, cut=True)
    i.poly((15, 34), (49, 34), (49, 40), (15, 40), cut=True)
    i.line((17, 37), (47, 37), w=3)
    i.arc(32, 37, 4.2, w=2)


@icon
def plate(i):
    i.poly(*both([(27, 13), (24, 6), (16, 7), (17, 16), (10, 22), (9, 36), (15, 48)]))
    i.poly(*curve((13, 51), (32, 55), (51, 51)), *curve((54, 60), (32, 63), (10, 60)))
    i.line((32, 17), (32, 49), w=1.9, cut=True)
    i.line(*curve((18, 26), (22, 36), (21, 46)), w=1.6, cut=True)
    for x in (19, 45):
        i.disc(x, 13, 1.7, cut=True)
        i.disc(x + (3 if x > 32 else -3) * .3, 56.5, 1.5, cut=True)


def forearm_(i, straps):
    i.turned(28)
    i.poly((22, 4), (43, 4), (40, 47), (25, 47))
    i.straight()
    i.turned(28)
    if straps:
        for y in (12, 21, 30, 39):
            i.line((29, y - 2.5), (36, y + 2.5), w=1.8, cut=True)
            i.line((36, y - 2.5), (29, y + 2.5), w=1.8, cut=True)
    else:
        i.line((21, 9), (44, 9), w=1.8, cut=True)
        i.line((24, 42.5), (41, 42.5), w=1.8, cut=True)
        i.line((32.5, 13), (32.5, 39), w=1.8, cut=True)
        for x in (26, 39):
            i.disc(x, 15, 1.5, cut=True)
    i.poly(*loop((27, 50), (39, 50), (41, 58), (36, 66), (28, 65), (24, 58)))
    i.straight()


@icon
def bracers(i):
    forearm_(i, True)


@icon
def vambraces(i):
    forearm_(i, False)


@icon
def bread(i):
    i.poly(*loop((6, 34), (12, 22), (28, 15), (46, 17), (58, 28), (58, 41), (47, 47), (18, 48), (7, 43)))
    for x in (19, 31, 43):
        i.line(*curve((x - 4, 37), (x + 1, 29), (x + 6, 23)), w=2.4, cut=True)
    i.over(lambda o: o.poly((32, 57), (52, 40), (62, 50), (62, 60), (34, 61)))
    i.disc(48, 53, 2.4, cut=True)
    i.disc(56, 51, 1.7, cut=True)


@icon
def gingerbread(i):
    star(i, 32, 32, 31, inner=.60)
    star(i, 32, 32, 23.5, inner=.60, cut=True)
    star(i, 32, 32, 21, inner=.60)
    i.disc(32, 32, 4.2, cut=True)
    for a in range(6):
        i.disc(32 + math.sin(a * math.pi / 3) * 12, 32 - math.cos(a * math.pi / 3) * 12, 1.9, cut=True)


def steam_(i, xs, y0=22, y1=3):
    for x in xs:
        i.line(*curve((x, y0), (x - 4, y0 * .7 + y1 * .3), (x + 4, y0 * .35 + y1 * .65), (x, y1)), w=2.6)


@icon
def soup(i):
    i.poly(*curve((4, 32), (9, 48), (22, 57), (32, 58)), *curve((32, 58), (42, 57), (55, 48), (60, 32)))
    i.disc(32, 32, 28, 6)
    i.disc(32, 32, 23, 3.6, cut=True)
    i.line((44, 33), (59, 12), w=3.6)
    steam_(i, (20, 32))


@icon
def ham(i):
    i.poly(*loop((8, 34), (14, 17), (30, 9), (44, 15), (49, 28), (43, 42), (28, 53), (13, 49)))
    i.line((44, 37), (56, 49), w=6)
    i.disc(58, 47, 4)
    i.disc(54, 53, 4)
    i.disc(23, 31, 9, cut=True)
    i.disc(23, 31, 6.4)
    i.disc(23, 31, 2.6, cut=True)
    i.line(*curve((36, 17), (42, 24), (41, 34)), w=1.8, cut=True)


@icon
def ale(i):
    i.arc(46, 38, 11, -85, 85, w=4.4)
    i.poly((10, 22), (46, 22), (44, 60), (12, 60))
    i.poly(*loop((6, 20), (11, 10), (21, 8), (30, 5), (41, 9), (49, 16), (48, 25), (40, 27), (33, 24), (26, 32), (20, 25), (9, 27)))
    i.line(*curve((9, 28), (20, 27.5), (26, 34.5), (33, 27), (47, 28)), w=1.8, cut=True)
    for x in (20, 28, 36):
        i.line((x, 38), (x, 55), w=1.8, cut=True)


@icon
def wine(i):  # a goblet with steam over it
    i.poly(*curve((14, 22), (15, 34), (23, 43), (32, 44)), *curve((32, 44), (41, 43), (49, 34), (50, 22)))
    i.line((32, 42), (32, 57), w=4)
    i.poly((18, 62), (24, 57), (40, 57), (46, 62))
    i.line((17, 27), (47, 27), w=1.8, cut=True)
    steam_(i, (24, 33, 42), 19, 3)


@icon
def schnapps(i):  # a stone bottle and a small glass
    i.poly((16, 4), (26, 4), (26, 9), (24.5, 10), (25, 20), *curve((25, 20), (34, 27), (35, 40)), (35, 60), (7, 60), *curve((7, 40), (8, 27), (17, 20)), (17.5, 10), (16, 9))
    i.poly((12, 34), (30, 34), (30, 48), (12, 48), cut=True)
    for a in (-34, 0, 34):
        i.turned(a, 21, 47)
        i.poly((21, 37), (23.6, 42), (21, 47), (18.4, 42))
    i.straight()
    i.poly((41, 40), (59, 40), (56, 60), (44, 60))
    i.poly((44, 43), (56, 43), (55.4, 47), (44.6, 47), cut=True)


@icon
def tea(i):
    i.poly(*curve((8, 28), (10, 45), (20, 54), (28, 55)), *curve((28, 55), (37, 54), (46, 45), (48, 28)))
    i.arc(48, 37, 9, -80, 100, w=3.8)
    i.disc(28, 60, 20, 2.8)
    steam_(i, (20, 34), 24, 6)
    i.line((14, 34), (42, 34), w=1.8, cut=True)


@icon
def root(i):
    i.poly(*curve((26, 20), (22, 32), (26, 44), (22, 62)), *curve((22, 62), (34, 48), (38, 34), (38, 20)))
    i.line(*curve((27, 36), (16, 40), (10, 50)), w=3.2)
    i.line(*curve((36, 38), (46, 43), (51, 54)), w=3.2)
    i.line(*curve((30, 48), (38, 53), (40, 61)), w=2.4)
    for a in (-48, -16, 16, 48):
        i.turned(a, 32, 20)
        i.poly(*curve((32, 20), (27, 10), (32, 0)), *curve((32, 0), (37, 10), (32, 20)))
    i.straight()
    i.line((25, 27), (33, 28), w=1.5, cut=True)
    i.line((30, 34), (37, 33), w=1.5, cut=True)


@icon
def refill(i):
    i.turned(0, k=.86, dx=-7, dy=4)
    flask_(i)
    i.straight()
    i.over(lambda o: o.poly(*loop((52, 3), (56, 12), (60, 19), (58, 27), (52, 30), (46, 27), (44, 19), (48, 12))))


@icon
def whetstone(i):
    i.poly((4, 44), (44, 34), (60, 42), (20, 54))
    i.poly((4, 47), (20, 57), (20, 63), (4, 53))
    i.poly((23, 57), (60, 45.5), (60, 51), (23, 63))
    i.poly((8, 26), (52, 6), (58, 10), (54, 16), (12, 33))
    for x, y in ((34, 28), (42, 25), (50, 25)):
        i.line((x, y), (x + 2, y + 5), w=2)


@icon
def candle(i):
    i.poly((22, 30), (42, 30), (42, 60), (22, 60))
    i.poly(*loop((32, 1), (37, 10), (39, 18), (32, 25), (25, 18), (27, 10)))
    i.line((32, 24), (32, 31), w=2)
    i.line((32, 38), (32, 54), w=2.6, cut=True)
    i.line((27, 43), (37, 43), w=2.6, cut=True)
    i.poly(*curve((42, 30), (46, 34), (45, 42)), (42, 42))
    i.line((12, 61), (52, 61), w=4)


def die_(i, x, y, s, pips, turn=0):
    """One face of a die, its middle at x, y."""
    c, q = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    at = lambda a, b: (x + (a * c - b * q) * s, y + (a * q + b * c) * s)
    k = [at(a, b) for a, b in ((-.86, -1), (.86, -1), (1, -.86), (1, .86), (.86, 1), (-.86, 1), (-1, .86), (-1, -.86))]
    i.poly(*k)
    e = .5
    spots = {1: [(0, 0)], 2: [(-e, e), (e, -e)], 3: [(-e, e), (0, 0), (e, -e)], 5: [(-e, -e), (e, -e), (0, 0), (-e, e), (e, e)], 6: [(-e, -e), (e, -e), (-e, 0), (e, 0), (-e, e), (e, e)]}
    for a, b in spots[pips]:
        i.disc(*at(a, b), s * .19, cut=True)


@icon
def dice(i):  # two dice, one leaning on the other
    die_(i, 22, 40, 17, 5, -9)
    i.over(lambda o: die_(o, 45, 22, 15, 3, 21))


@icon
def house(i):  # the board with its rooms
    i.poly((32, 2), (62, 24), (2, 24))
    i.disc(32, 16, 4, cut=True)
    for y in (27, 40, 53):
        for x in (6, 24, 42):
            i.poly((x, y), (x + 16, y), (x + 16, y + 10.5), (x, y + 10.5))
    i.disc(32, 45, 3.4, cut=True)


@icon
def mill(i):  # three squares, one in the other
    for r, w in ((27, 3.2), (18, 2.8), (9, 2.6)):
        i.line((32 - r, 32 - r), (32 + r, 32 - r), (32 + r, 32 + r), (32 - r, 32 + r), (32 - r, 32 - r), w=w)
    for x, y in ((0, -1), (1, 0), (0, 1), (-1, 0)):
        i.line((32 + x * 27, 32 + y * 27), (32 + x * 9, 32 + y * 9), w=2.6)
    for x, y in ((5, 5), (5, 32), (5, 59), (50, 14)):
        i.over(lambda o: o.disc(x, y, 5.6), 1.4)


@icon
def g1(i):  # Steady Hand: an open palm with a die on it
    i.poly(*curve((4, 42), (18, 40), (30, 46), (46, 45), (60, 36)), *curve((60, 42), (48, 56), (30, 60), (4, 57)))
    die_(i, 33, 24, 14, 1, 12)


@icon
def g2(i):  # Counting Odds: a tally beside a die
    die_(i, 20, 32, 14, 6)
    for x in (41, 47, 53, 59):
        i.line((x, 16), (x - 1, 48), w=2.8)
    i.line((37, 42), (63, 22), w=2.8)


@icon
def g3(i):  # Deep Pockets: three high stacks
    for x, n in ((12, 4), (32, 7), (52, 5)):
        for k in range(n):
            y = 57 - k * 7.6
            i.disc(x, y, 9.4, 4.6)
            i.arc(x, y - 1.8, 9.4, 6, 174, w=1.5, cut=True, ry=4.6)


@icon
def g4(i):  # Good Loser: a coin pushed back across the line
    coin_(i, 43, 32, 17)
    i.line((24, 32), (4, 32), w=4)
    i.line((13, 22), (4, 32), (13, 42), w=4)


@icon
def g5(i):  # Lead in the Bone: a die seen through, with a weight at the bottom
    i.line((8, 8), (56, 8), (56, 56), (8, 56), (8, 8), w=5)
    i.disc(32, 26, 6)
    i.poly((14, 40), (50, 40), (50, 50), (14, 50))


@icon
def g6(i):  # Fortune's Friend: her wheel
    i.arc(32, 32, 24, w=6)
    for k in range(8):
        a = k * math.tau / 8
        i.line((32, 32), (32 + math.cos(a) * 24, 32 + math.sin(a) * 24), w=2.8)
        i.disc(32 + math.cos(a) * 29, 32 + math.sin(a) * 29, 2.8)
    i.disc(32, 32, 6.5)
    i.disc(32, 32, 2.4, cut=True)


def fish_(i, x=32, y=32, long=27, high=11, tail=11, turn=0, belly=1.0, mouth=.16):
    """A fish swimming left; long and high are half its length and height."""
    i.turned(turn, x, y)
    back = [(x - long, y + 1), (x - long * .72, y - high * .62), (x - long * .2, y - high), (x + long * .35, y - high * .68), (x + long * .78, y - high * .22)]
    under = [(x + long * .78, y + high * .22), (x + long * .3, y + high * .72 * belly), (x - long * .25, y + high * belly), (x - long * .75, y + high * .6), (x - long, y + 1)]
    i.poly(*curve(*back), (x + long, y - tail), *curve((x + long, y - tail), (x + long * .88, y), (x + long, y + tail)), *curve(*under))
    i.disc(x - long * .74, y - high * .12, 1.9, cut=True)
    i.arc(x - long * .30, y, high * .72, 118, 242, w=1.8, cut=True, ry=high * .85)
    i.line((x - long, y + high * .25), (x - long * (1 - mouth), y + high * .34), w=1.6, cut=True)
    i.straight()


def fin_(i, *p):
    i.poly(*p)


@icon
def char(i):
    fish_(i, turn=-12)
    for x, y in ((28, 28), (35, 27), (41, 28), (31, 34), (38, 33)):
        i.disc(x, y, 1.3, cut=True)
    i.poly((30, 18), (41, 16), (38, 25))
    i.poly((30, 44), (38, 49), (36, 41))


@icon
def trout(i):
    fish_(i, y=33, turn=10, high=12)
    for x, y in ((27, 27), (34, 27), (41, 31), (31, 33), (37, 35), (45, 36)):
        i.line((x - 1.8, y - 1.8), (x + 1.8, y + 1.8), w=1.4, cut=True)
        i.line((x - 1.8, y + 1.8), (x + 1.8, y - 1.8), w=1.4, cut=True)
    i.poly((32, 21), (42, 16), (43, 27))


@icon
def whitefish(i):
    fish_(i, high=9.5, y=22, long=25)
    fish_(i, high=9.5, y=43, x=34, long=25)


@icon
def burbot(i):  # long, with a frill and one hair on the chin
    i.poly(*curve((5, 24), (14, 15), (26, 16), (38, 24), (48, 36), (58, 50)), *curve((58, 50), (46, 47), (34, 41), (22, 34), (10, 31), (5, 24)))
    i.poly(*curve((26, 14), (38, 14), (52, 30), (61, 50)), *curve((60, 50), (48, 34), (38, 22), (26, 17)))
    i.disc(13, 21, 2, cut=True)
    i.line(*curve((11, 31), (12, 37), (9, 42)), w=2, taper=.8)
    i.line((22, 20), (24, 31), w=1.8, cut=True)
    i.poly((24, 33), (22, 45), (32, 40))


@icon
def pike(i):  # a mouth like a duck and the fins far back
    i.poly(*curve((2, 34), (12, 28), (24, 24), (40, 25), (52, 29)), (62, 20), (58, 32), (62, 44), *curve((52, 36), (40, 41), (24, 41), (12, 38), (2, 34)))
    i.poly((40, 26), (47, 14), (53, 28))
    i.poly((40, 40), (46, 50), (52, 36))
    i.line((2, 34.5), (16, 34.5), w=1.7, cut=True)
    for x in (5, 9, 13):
        i.poly((x - 1.4, 34), (x + 1.4, 34), (x, 30.6), cut=True)
    i.disc(18, 30, 2, cut=True)
    for x, y in ((28, 30), (34, 34), (40, 31), (30, 37)):
        i.disc(x, y, 1.5, cut=True)


@icon
def waller(i):  # the old catfish, from the front: all mouth and whiskers
    i.poly(*loop((32, 10), (50, 16), (60, 34), (50, 50), (32, 55), (14, 50), (4, 34), (14, 16)))
    i.poly(*curve((11, 36), (22, 30), (32, 29), (42, 30), (53, 36)), *curve((53, 36), (42, 46), (32, 48), (22, 46), (11, 36)), cut=True)
    for x in (17, 47):
        i.disc(x, 23, 2.6, cut=True)
    for q in (-1, 1):
        i.line(*curve((32 + q * 14, 28), (32 + q * 27, 20), (32 + q * 30, 6)), w=2.4, taper=.9)
        i.line(*curve((32 + q * 8, 53), (32 + q * 12, 59), (32 + q * 20, 62)), w=2, taper=.8)


@icon
def hook(i):  # a hook, its line and a float
    i.line(*curve((44, 2), (42, 10), (43, 20)), w=1.8)
    i.arc(43, 24, 4, w=2.6)
    i.line((43, 28), (43, 44), w=4)
    i.arc(32, 44, 11, 0, 168, w=4, ry=14)
    i.poly((16, 48), (27, 47), (20, 34))
    i.disc(16, 16, 8, 10)
    i.line((8, 16), (24, 16), w=2, cut=True)
    i.line((16, 3), (16, 29), w=2)


@icon
def fisher(i):  # a fish and the hook it is about to take
    fish_(i, x=38, y=42, long=23, high=10, tail=9)
    i.line((12, 2), (12, 30), w=2)
    i.arc(7.5, 30, 4.6, 0, 180, w=2.6)
    i.line((2.9, 30), (4.6, 25), w=2)


@icon
def hunter(i):  # a stag's head
    i.poly(*loop((32, 30), (40, 34), (38, 46), (35, 58), (32, 61), (29, 58), (26, 46), (24, 34)))
    for q in (-1, 1):
        x = lambda v: 32 + q * v
        i.poly((x(7), 34), (x(20), 29), (x(17), 37), (x(9), 40))
        i.line(*curve((x(4), 31), (x(9), 22), (x(20), 16), (x(20), 3)), w=3.4, taper=1.8)
        i.line((x(8), 23), (x(5), 12), w=2.6, taper=1.4)
        i.line((x(15), 18.5), (x(12), 6), w=2.6, taper=1.4)
        i.line((x(20.5), 12), (x(28), 4), w=2.6, taper=1.4)
        i.disc(x(4.2), 41, 1.4, cut=True)


@icon
def antlers(i):
    for q in (-1, 1):
        x = lambda v: 32 + q * v
        i.line(*curve((x(3), 58), (x(8), 44), (x(24), 32), (x(25), 6)), w=5, taper=2)
        i.line(*curve((x(7), 47), (x(6), 38), (x(10), 28)), w=3.6, taper=1.6)
        i.line(*curve((x(17), 37), (x(12), 27), (x(14), 16)), w=3.6, taper=1.6)
        i.line(*curve((x(25), 22), (x(19), 14), (x(18), 6)), w=3.2, taper=1.4)
        i.line((x(25.5), 16), (x(30), 7), w=2.8, taper=1.4)
    i.poly((24, 54), (40, 54), (37, 62), (27, 62))


@icon
def crossbow(i):
    i.turned(-45)
    i.poly((28.5, 12), (35.5, 12), (36, 58), (38, 66), (27, 66), (28, 58))
    i.line(*curve((4, 26), (16, 17), (32, 13), (48, 17), (60, 26)), w=5, taper=5)
    i.line((4, 26), (32, 38), w=1.8)
    i.line((60, 26), (32, 38), w=1.8)
    i.arc(32, 5, 5.5, w=2.6)
    i.disc(32, 38, 3.2, cut=True)
    i.disc(32, 38, 1.4)
    i.straight()


@icon
def bolt(i):
    for dx in (-9, 9):
        i.turned(45, dx=dx, dy=dx * .5)
        i.line((32, 10), (32, 54), w=3)
        i.poly((32, 0), (37, 11), (32, 9), (27, 11))
        for q in (-1, 1):
            i.poly((32 + q * 2, 40), (32 + q * 8, 46), (32 + q * 8, 58), (32 + q * 2, 52))
    i.straight()


@icon
def hide(i):  # a skin stretched flat
    i.poly(*loop((32, 4), (40, 14), (58, 8), (52, 24), (50, 38), (60, 56), (42, 50), (32, 62), (22, 50), (4, 56), (14, 38), (12, 24), (6, 8), (24, 14)))
    for x, y, a in ((26, 26, 2), (36, 24, -2), (31, 35, 1), (24, 41, 2), (40, 38, -2)):
        i.line((x, y), (x + a, y + 6), w=1.8, cut=True, taper=.8)


@icon
def fox(i):  # its face
    i.poly((6, 6), (24, 20), (40, 20), (58, 6), (56, 32), (32, 60), (8, 32))
    i.poly(*curve((9, 33), (20, 36), (29, 52)), (32, 57), *curve((35, 52), (44, 36), (55, 33)), (32, 60), cut=True)
    i.poly((11, 13), (20, 21), (13, 27), cut=True)
    i.poly((53, 13), (44, 21), (51, 27), cut=True)
    for x, q in ((23, 1), (41, -1)):
        i.poly((x - 4 * q, 29), (x + 3 * q, 33), (x - 2 * q, 34), cut=True)
    i.disc(32, 56, 3.6)


@icon
def hare(i):  # running flat out
    i.poly(*loop((14, 36), (26, 27), (40, 29), (50, 26), (58, 30), (56, 36), (46, 40), (34, 43), (20, 45)))
    i.line(*curve((50, 27), (42, 19), (32, 16)), w=4.4, taper=2)
    i.line(*curve((53, 26), (47, 16), (38, 11)), w=4.2, taper=2)
    i.line(*curve((44, 38), (54, 43), (62, 50)), w=4, taper=2.4)
    i.line(*curve((40, 40), (46, 47), (54, 54)), w=4, taper=2.4)
    i.line(*curve((20, 40), (12, 48), (2, 50)), w=5.4, taper=2.6)
    i.line(*curve((24, 43), (18, 52), (8, 57)), w=5, taper=2.6)
    i.disc(12, 34, 4.4)
    i.disc(53, 31, 1.5, cut=True)


@icon
def venison(i):  # a haunch
    i.poly(*loop((40, 6), (56, 16), (56, 34), (42, 48), (28, 46), (22, 34), (26, 14)))
    i.line((27, 44), (12, 57), w=6.4)
    i.disc(9, 55, 4.6)
    i.disc(13, 60, 4.2)
    i.arc(40, 26, 10, w=2.2, cut=True, ry=11)
    i.disc(40, 26, 3.4, cut=True)


@icon
def roast(i):  # on a spit over the fire
    i.line((2, 26), (62, 18), w=2.6)
    i.over(lambda o: o.poly(*loop((16, 22), (30, 9), (48, 12), (52, 24), (40, 35), (22, 34))), 1.6)
    i.line((26, 15), (29, 30), w=1.9, cut=True)
    i.line((36, 13), (39, 29), w=1.9, cut=True)
    for x, h in ((18, 15), (32, 20), (46, 15)):
        i.poly(*loop((x, 62 - h), (x + 6, 56), (x, 63), (x - 6, 56)))


@icon
def stew(i):
    i.poly(*curve((8, 30), (10, 50), (22, 58)), *curve((42, 58), (54, 50), (56, 30)))
    i.line((5, 30), (59, 30), w=5)
    i.arc(32, 30, 25, 180, 360, w=2.6, ry=22)
    i.line((20, 60), (17, 63), w=3.4)
    i.line((44, 60), (47, 63), w=3.4)
    i.line(*curve((24, 24), (21, 18), (26, 13)), w=2.2, taper=1)
    i.line(*curve((36, 24), (33, 18), (38, 13)), w=2.2, taper=1)


@icon
def fried(i):  # a fish on a stick beside the coals
    i.line((32, 1), (32, 60), w=2.6)
    i.over(lambda o: fish_(o, x=32, y=28, long=22, high=9, tail=8, turn=90), 1.4)
    for x, y, r in ((12, 58, 5), (22, 60, 4), (43, 60, 4.4), (53, 57, 5.4)):
        i.disc(x, y, r, r * .8)


@icon
def f1(i):  # Patient Hand: an hourglass of water with a fish in it
    for y in (5, 59):
        i.line((14, y), (50, y), w=5)
    i.line(*curve((18, 8), (20, 22), (30, 32), (20, 42), (18, 56)), w=2.6)
    i.line(*curve((46, 8), (44, 22), (34, 32), (44, 42), (46, 56)), w=2.6)
    fish_(i, x=32, y=49, long=10, high=5, tail=4.4)
    i.poly((24, 18), (40, 18), (33, 29), (31, 29))


@icon
def f2(i):  # Feel for the Line: the line between two fingers
    i.line(*curve((32, 1), (31, 20), (33, 40), (32, 63)), w=1.8)
    i.poly(*curve((2, 26), (16, 22), (27, 27)), *curve((28, 34), (16, 34), (2, 40)))
    i.poly(*curve((62, 34), (48, 30), (37, 33)), *curve((36, 40), (48, 42), (62, 50)))
    for y, r in ((14, 6), (50, 7)):
        i.arc(32, y, r, -50, 50, w=1.8)
        i.arc(32, y, r, 130, 230, w=1.8)


@icon
def f3(i):  # Second Hook
    for x, y in ((20, 0), (44, 10)):
        i.line((x, 0), (x, 34 + y), w=3)
        i.arc(x - 8, 34 + y, 8, 0, 170, w=3.4, ry=11)
        i.poly((x - 20, 36 + y), (x - 11.5, 36 + y), (x - 16.5, 26 + y))


@icon
def f4(i):  # Greased Line: a rope that holds
    for k in range(7):
        y = 6 + k * 8.7
        i.line((22, y + 5), (42, y - 5), w=6.6)
        i.line((22, y + 9.4), (42, y - .6), w=1.6, cut=True)


@icon
def f5(i):  # Friday's Price: a fish worth a coin
    fish_(i, y=20, long=28, high=11)
    i.over(lambda o: coin_(o, 40, 45, 16))


@icon
def f6(i):  # The Deep Hole
    for r, w in ((29, 2.2), (22, 2.6)):
        i.arc(32, 24, r, w=w, ry=r * .5)
    i.disc(32, 24, 16, 8)
    i.disc(26, 25, 2.2, 1.6, cut=True)
    i.disc(38, 25, 2.2, 1.6, cut=True)
    i.line((32, 40), (32, 60), w=2.6)
    i.line((25, 53), (32, 61), (39, 53), w=2.6)


@icon
def h1(i):  # Soft Steps: a hoof print and a boot beside it
    for q in (-1, 1):
        i.poly(*loop((20 + q * 2, 12), (20 + q * 9, 20), (20 + q * 8, 34), (20 + q * 2, 32)))
    i.disc(44, 26, 7.4, 10)
    i.disc(43, 44, 5.4, 6)
    i.line((36, 36), (52, 36), w=2, cut=True)
    i.line((10, 56), (54, 56), w=2, taper=1)


@icon
def h2(i):  # Tracker: prints that lead away
    for x, y, k in ((16, 54, 1.0), (30, 40, .82), (40, 28, .66), (47, 17, .5), (52, 9, .36)):
        for q in (-1, 1):
            i.poly(*loop((x + q * 1.4 * k, y - 8 * k), (x + q * 6 * k, y - 2 * k), (x + q * 5.4 * k, y + 7 * k), (x + q * 1.6 * k, y + 6 * k)))


@icon
def h3(i):  # Clean Knife
    i.turned(40)
    i.poly(*curve((28, -2), (37, 8), (38, 34)), (28, 34))
    i.line((23, 36), (42, 36), w=4)
    i.poly((28, 39), (37, 39), (39, 62), (30, 64), (27, 58))
    i.disc(33, 46, 1.7, cut=True)
    i.disc(33.6, 55, 1.7, cut=True)
    i.straight()


@icon
def h4(i):  # Quick Hands: a string drawn back twice
    i.line(*curve((14, 4), (34, 14), (40, 32), (34, 50), (14, 60)), w=5, taper=5)
    i.line((14, 4), (22, 32), (14, 60), w=1.8)
    i.line((14, 4), (6, 32), (14, 60), w=1.8)
    i.line((8, 32), (56, 32), w=2.8)
    i.poly((52, 25), (63, 32), (52, 39))


@icon
def h5(i):  # Straight Flight: a bolt through the middle
    for r, w in ((26, 3), (16, 3)):
        i.arc(38, 32, r, w=w)
    i.disc(38, 32, 6)
    i.over(lambda o: (o.line((0, 32), (34, 32), w=3.4), o.poly((0, 25), (10, 25), (14, 31), (0, 31)), o.poly((0, 39), (10, 39), (14, 33), (0, 33))), 2)


@icon
def h6(i):  # Nothing Wasted: a full larder
    i.line((4, 6), (60, 6), w=4)
    for x, k in ((14, 1.0), (32, 1.25), (50, 1.0)):
        i.line((x, 6), (x, 16), w=2)
        i.poly(*loop((x, 15), (x + 7 * k, 26), (x + 7.4 * k, 38 * k), (x, 47 * k), (x - 7.4 * k, 38 * k), (x - 7 * k, 26)))
        i.line((x - 3, 26), (x + 3, 26), w=1.7, cut=True)
        i.line((x - 3, 33), (x + 3, 33), w=1.7, cut=True)


@icon
def m1(i):  # Haggler
    coin_(i, 32, 32, 27, False)
    i.line((44, 16), (20, 48), w=4, cut=True)
    for x, y in ((22, 24), (42, 40)):
        i.arc(x, y, 5.6, w=3.2, cut=True)


def purse_(i):
    i.poly(*loop((24, 22), (40, 22), (55, 40), (51, 57), (32, 62), (13, 57), (9, 40)))
    i.poly(*curve((25, 18), (17, 7), (27, 10), (32, 5)), *curve((32, 5), (37, 10), (47, 7), (39, 18)))
    i.line((23, 20.5), (41, 20.5), w=3.4)


@icon
def m2(i):  # Heavy Purses
    purse_(i)
    i.arc(32, 42, 10, w=2, cut=True)
    i.line((32, 36), (32, 48), w=2.6, cut=True)
    i.line((28, 40), (36, 40), w=2.6, cut=True)


@icon
def m3(i):  # Second Helping
    for y in (54, 40):
        i.poly(*curve((8, y - 6), (14, y + 3), (32, y + 6)), *curve((32, y + 6), (50, y + 3), (56, y - 6)))
        i.line((10, y - 1.6), (54, y - 1.6), w=1.5, cut=True)
    steam_(i, (21, 32, 43), 27, 4)


@icon
def m4(i):  # Fair Scales
    trade(i)
    i.over(lambda o: coin_(o, 32, 40, 11))


@icon
def m5(i):  # Hard Head
    i.turned(0, k=.80, dy=9)
    ale(i)
    i.straight()
    for a in (-38, 0, 38):
        i.turned(a, 27, 26)
        i.line((27, 5), (27, -3), w=3)
    i.straight()


@icon
def m6(i):  # Made to Measure
    i.turned(0, k=.86, dx=-6)
    plate(i)
    i.straight()
    i.over(lambda o: (o.line((57, 4), (57, 60), w=7),))
    for y in range(8, 60, 7):
        i.line((57, y), (61, y), w=1.6, cut=True)


@icon
def wolf(i):  # its face, broad and straight at you
    i.poly((9, 4), (22, 15), (42, 15), (55, 4), (57, 27), (62, 40), (50, 44), (40, 58), (32, 62), (24, 58), (14, 44), (2, 40), (7, 27))
    i.poly((13, 11), (21, 18), (12, 25), cut=True)
    i.poly((51, 11), (43, 18), (52, 25), cut=True)
    for q in (-1, 1):
        x = lambda v: 32 + q * v
        i.poly((x(4), 34), (x(17), 27), (x(14), 34), (x(6), 37), cut=True)
        i.line((x(18), 39), (x(9), 47), w=1.8, cut=True, taper=.8)
        i.line((x(21), 34), (x(13), 41), w=1.6, cut=True, taper=.7)
    i.line((32, 19), (32, 30), w=1.8, cut=True, taper=.8)
    i.poly((26, 50), (38, 50), (32, 56), cut=True)


@icon
def blackfox(i):  # curled up with the brush over its nose
    i.poly(*loop((32, 8), (50, 14), (60, 30), (56, 48), (40, 58), (20, 56), (6, 42), (8, 24), (18, 12)))
    i.line(*curve((14, 38), (20, 47), (32, 50), (46, 46), (53, 34)), w=2.4, cut=True, taper=1.2)
    i.line(*curve((14, 38), (20, 32), (31, 31), (38, 35)), w=2.4, cut=True, taper=1.2)
    i.poly((20, 32), (17, 20), (27, 28), cut=True)
    i.poly((29, 29), (33, 18), (37, 30), cut=True)
    i.line((24, 38), (31, 38), w=1.8, cut=True)
    i.poly(*curve((9, 41), (13, 50), (22, 55)), *curve((22, 55), (19, 48), (16, 42)), cut=True)


@icon
def crown(i):  # antlers with the light between them
    for q in (-1, 1):
        x = lambda v: 32 + q * v
        i.line(*curve((x(3), 60), (x(9), 50), (x(25), 40), (x(27), 14)), w=5, taper=2)
        i.line(*curve((x(9), 51), (x(10), 44), (x(15), 37)), w=3.4, taper=1.5)
        i.line(*curve((x(20), 44), (x(15), 34), (x(18), 24)), w=3.4, taper=1.5)
        i.line(*curve((x(27), 28), (x(21), 20), (x(21), 11)), w=3, taper=1.4)
    i.line((32, 6), (32, 36), w=4)
    i.line((23.5, 16), (40.5, 16), w=4)


@icon
def fang(i):  # on a cord
    i.poly(*curve((23, 24), (32, 21), (42, 24)), *curve((42, 24), (42, 42), (28, 62)), *curve((28, 62), (30, 42), (23, 24)))
    i.line(*curve((36, 29), (36, 40), (32, 51)), w=1.7, cut=True, taper=.8)
    i.line((24, 29), (41, 29), w=1.8, cut=True)
    i.line(*curve((26, 22), (14, 14), (10, 2)), w=2.4)
    i.line(*curve((39, 22), (50, 14), (54, 2)), w=2.4)


@icon
def perch(i):  # high in the back, barred, with a fin full of needles
    fish_(i, y=36, high=13, long=26)
    i.poly((20, 27), (23, 11), (28, 18), (31, 10), (35, 18), (39, 13), (42, 28))
    for x in (24, 31, 38, 45):
        i.line((x, 27), (x + 1, 38), w=2.4, cut=True, taper=.9)
    i.poly((30, 47), (38, 55), (39, 45))


@icon
def grayling(i):  # the one with the sail
    fish_(i, y=40, high=9, long=27)
    i.poly((20, 33), *curve((20, 33), (22, 16), (32, 8), (48, 10)), *curve((48, 10), (46, 22), (48, 35)))
    for a, b in (((26, 30), (29, 15)), ((33, 30), (36, 13)), ((40, 31), (43, 14))):
        i.line(a, b, w=1.6, cut=True)
    i.poly((50, 36), (54, 30), (54, 37))


@icon
def zander(i):  # long, two fins, and an eye like a coin
    fish_(i, y=35, high=9, long=29, tail=12, mouth=.24)
    i.poly((22, 28), (25, 14), (30, 20), (33, 15), (36, 29))
    i.poly((40, 29), (43, 17), (51, 31))
    i.disc(12, 34, 3.4, cut=True)
    i.disc(12, 34, 1.5)
    i.poly((40, 42), (45, 51), (48, 40))


@icon
def eel(i):
    i.line(*curve((7, 17), (20, 12), (33, 18), (32, 30), (18, 35), (15, 47), (30, 54), (46, 49), (59, 53)), w=8.5, taper=2.2)
    i.disc(8.5, 17, 5)
    i.disc(8, 15.6, 1.5, cut=True)
    i.line((3, 19), (9, 19.6), w=1.4, cut=True)
    i.line(*curve((22, 12.5), (33, 18), (32, 30), (18, 35), (15, 47), (30, 54), (46, 49)), w=1.4, cut=True)


@icon
def huchen(i):  # as long as the hook that it hangs on
    fish_(i, y=33, turn=-34, high=9.5, long=31, tail=12, mouth=.3)
    i.turned(-34, 32, 33)
    i.poly((28, 25), (37, 16), (40, 26))
    i.poly((48, 27), (53, 23), (53, 30))
    i.poly((34, 41), (42, 49), (43, 40))
    for x, y in ((20, 29), (26, 28), (33, 29), (40, 30), (29, 32), (46, 32)):
        i.disc(x, y, 1.2, cut=True)
    i.straight()


@icon
def horseshoe(i):
    i.line(*curve((17, 58), (9, 38), (14, 16), (32, 7), (50, 16), (55, 38), (47, 58)), w=10.5)
    for x, y in ((13, 42), (13.5, 29), (20, 17), (44, 17), (50.5, 29), (51, 42)):
        i.disc(x, y, 1.9, cut=True)
    i.line((11, 59), (23, 59), w=4)
    i.line((41, 59), (53, 59), w=4)


@icon
def stock(i):  # an ice-stock on its way
    i.poly((11, 47), (57, 47), (54, 55), (14, 55))
    i.poly(*curve((13, 45), (24, 41), (31, 39)), *curve((37, 39), (44, 41), (55, 45)))
    i.line(*curve((34, 42), (35, 28), (40, 12)), w=5, taper=4)
    i.disc(41, 9, 4.2)
    for x, y, l in ((1, 58, 22), (28, 60, 26)):
        i.line((x, y), (x + l, y), w=1.8, taper=.8)


@icon
def wanted(i):  # a sheet with a face on it, held by one nail
    i.poly((10, 7), (52, 5), (55, 57), (43, 60), (12, 58))
    i.disc(32, 30, 7.5, cut=True)
    i.poly((16, 25), (48, 25), (46, 28.5), (18, 28.5), cut=True)
    i.poly((24, 26), (26, 16), (38, 16), (40, 26), cut=True)
    i.poly((16, 52), (20, 43), (32, 39), (44, 43), (48, 52), cut=True)
    i.disc(31, 10, 2.6, cut=True)
    i.disc(31, 9, 3.4)


@icon
def sledge(i):  # a horn sledge from the side
    i.line(*curve((4, 54), (24, 55), (42, 53), (54, 44), (57, 30), (50, 17), (42, 12)), w=5.5, taper=3.6)
    i.line((6, 38), (47, 38), w=5.5)
    for x in (11, 26, 41):
        i.line((x, 39), (x, 53), w=4)
    i.line((3, 61), (30, 61), w=1.8, taper=.8)


@icon
def letter(i):  # folded, and still sealed
    i.poly((4, 14), (60, 11), (61, 50), (5, 54))
    i.line((5, 15), (32, 36), (60, 12), w=2.2, cut=True)
    i.line((6, 53), (25, 32), w=1.8, cut=True)
    i.line((60, 49), (39, 31), w=1.8, cut=True)
    i.disc(32, 36, 8.5, cut=True)
    i.disc(32, 36, 6.6)
    i.disc(32, 36, 2.4, cut=True)


@icon
def paw(i):
    i.poly(*loop((32, 32), (44, 39), (50, 52), (42, 60), (32, 56), (22, 60), (14, 52), (20, 39)))
    for x, y, a in ((10, 30, -24), (23, 15, -8), (41, 15, 8), (54, 30, 24)):
        i.turned(a, x, y)
        i.disc(x, y, 5.6, 8.2)
        i.poly((x - 1.6, y - 9), (x + 1.6, y - 9), (x, y - 15))
    i.straight()


@icon
def nights(i):  # the moon among twelve stars
    i.disc(32, 32, 15.5)
    i.disc(38.5, 28, 12.5, cut=True)
    for n in range(12):
        a = n * math.tau / 12
        i.disc(32 + 25.5 * math.sin(a), 32 - 25.5 * math.cos(a), 3.1 if n % 3 else 4.3)


@icon
def fist(i):  # four knuckles, the thumb laid across, the wrist
    i.poly((14, 26), (50, 26), (51, 44), (44, 50), (22, 50), (14, 42))
    for n in range(4):
        i.poly((13.5 + n * 9.4, 14 + abs(n - 1.3) * 1.4), (21.3 + n * 9.4, 14 + abs(n - 1.3) * 1.4), (21.7 + n * 9.4, 31), (13.1 + n * 9.4, 31))
        i.disc(17.4 + n * 9.4, 14.5 + abs(n - 1.3) * 1.4, 4)
    i.line((12, 37), (24, 38), (33, 36.5), w=12, cut=True)
    i.line((12, 37), (24, 38), (32, 36.5), w=7.6)
    i.poly((21, 53), (45, 53), (44, 62), (23, 62))


@icon
def sheet(i):  # a drawing with a cross on it
    i.poly((9, 8), (53, 5), (55, 56), (12, 59))
    i.line((17, 47), (24, 38), w=2.4, cut=True)
    i.line((28, 35), (34, 34), w=2.4, cut=True)
    i.line((38, 32), (42, 27), w=2.4, cut=True)
    i.line((38, 13), (48, 23), w=3.2, cut=True)
    i.line((48, 12), (38, 24), w=3.2, cut=True)
    i.poly((14, 24), (20, 14), (26, 23), cut=True)


@icon
def photo(i):  # a small picture in its frame
    i.poly((5, 11), (59, 11), (59, 53), (5, 53))
    i.poly((10.5, 16.5), (53.5, 16.5), (53.5, 47.5), (10.5, 47.5), cut=True)
    i.disc(43, 24, 3.8)
    i.poly((12, 46), (26, 23), (35, 37), (40, 31), (52, 46))
    i.poly((26, 23), (30.2, 29.6), (26.8, 32), (24, 30), (21.8, 30), cut=True)


# ---- The tree at home ----

@icon
def fir(i):
    i.poly((32, 2), (43, 19), (38, 18), (51, 36), (44, 35), (59, 54), (5, 54), (20, 35), (13, 36), (26, 18), (21, 19))
    i.poly((28, 55), (36, 55), (36, 63), (28, 63))
    for a, b in (((27, 23), (40, 27)), ((21, 41), (46, 46))):
        i.line(a, b, w=2, cut=True)


@icon
def apples(i):
    for x, y in ((21, 41), (44, 37)):
        i.disc(x - 5, y, 12, 15)
        i.disc(x + 5, y, 12, 15)
        i.line((x, y - 12), (x + 3, y - 24), w=3)
        i.disc(x, y - 14, 4, 2.4, cut=True)
    i.line((32, 24), (32, 56), w=1.6, cut=True)


@icon
def brass_star(i):
    star(i, 32, 32, 31, n=4, inner=.30)
    star(i, 32, 32, 21, n=4, inner=.42, turn=45)
    i.disc(32, 32, 4, cut=True)


@icon
def straws(i):  # crossed straws, tied in the middle
    for k in range(6):
        a = k * math.pi / 6
        r = 30 if k % 2 == 0 else 22
        i.line((32 - math.cos(a) * r, 32 - math.sin(a) * r), (32 + math.cos(a) * r, 32 + math.sin(a) * r), w=3.4)
    i.arc(32, 32, 9, w=2, cut=True)


@icon
def wafers(i):  # a round one, with a cross pressed into it
    i.disc(32, 34, 27)
    i.arc(32, 34, 21.5, w=1.8, cut=True)
    i.line((32, 19), (32, 49), w=3.4, cut=True)
    i.line((22, 29), (42, 29), w=3.4, cut=True)
    i.disc(32, 5, 3)


@icon
def nuts(i):
    for x, y, t in ((21, 25, -14), (43, 41, 16)):
        i.disc(x, y, 14.5, 18)
        i.line(*curve((x + t * .3, y - 17), (x - 3, y - 6), (x + 3, y + 6), (x - t * .3, y + 17)), w=2.2, cut=True)
        for s in (-7, 7):
            i.line(*curve((x + s, y - 9), (x + s * 1.35, y), (x + s, y + 9)), w=1.6, cut=True)


@icon
def roses(i):
    for k in range(5):
        a = k * math.tau / 5
        i.disc(32 + math.sin(a) * 15, 30 - math.cos(a) * 15, 14)
    i.arc(32, 30, 17, 200, 500, w=2.2, cut=True)
    i.arc(32, 30, 10, 20, 300, w=2.2, cut=True)
    i.arc(32, 30, 4, 150, 420, w=2, cut=True)


@icon
def beads(i):
    i.line(*curve((5, 9), (18, 34), (46, 34), (59, 9)), w=1.8)
    for x, y, r in ((13, 28, 9), (32, 39, 13), (52, 27, 9)):
        i.disc(x, y, r)
        i.arc(x, y, r * .58, 190, 265, w=2.2, cut=True)


@icon
def tapers(i):
    for x, y in ((14, 27), (32, 20), (50, 27)):
        i.poly((x - 3.4, y), (x + 3.4, y), (x + 3.4, 54), (x - 3.4, 54))
        i.poly((x, y - 17), (x + 4.4, y - 8), (x, y - 3), (x - 4.4, y - 8))
        i.poly((x - 8, 54), (x + 8, 54), (x + 5, 60), (x - 5, 60))


@icon
def juniper(i):
    i.line(*curve((14, 60), (28, 46), (44, 8)), w=3)
    for t, side in ((.12, 1), (.24, -1), (.38, 1), (.52, -1), (.66, 1), (.80, -1)):
        x, y = 14 + 30 * t + 4 * math.sin(math.pi * t), 60 - 52 * t
        for k in range(3):
            a = math.radians(-62 + side * (34 + 24 * k))
            i.line((x + k * 2, y - k * 3), (x + k * 2 + math.cos(a) * 15, y - k * 3 + math.sin(a) * 15), w=2.6)
    for x, y in ((30, 53), (12, 40), (43, 38), (21, 26), (51, 22)):
        i.disc(x, y, 5.6)
        i.line((x - 2, y - 1.5), (x + 1.5, y - 2.5), w=1.5, cut=True)


@icon
def mugwort(i):
    for foot, top in (((29, 62), (14, 6)), ((32, 62), (33, 2)), ((35, 62), (52, 8))):
        i.line(foot, top, w=2.6)
        for k in range(7):
            t = .38 + k * .095
            x, y = foot[0] + (top[0] - foot[0]) * t, foot[1] + (top[1] - foot[1]) * t
            s = 6.5 * (1.25 - t)
            for e in (-1, 1):
                i.line((x, y), (x + e * s * 1.4, y - s), w=1.8)
                i.disc(x + e * s * 1.4, y - s, 2.3)
    i.line((24, 52), (40, 52), w=3.2)


@icon
def xrose(i):
    for k in range(5):
        i.turned(k * 72, 32, 28)
        i.poly(*curve((32, 28), (14, 14), (32, 1)), *curve((32, 1), (50, 14), (32, 28)))
        i.line((32, 20), (32, 8), w=1.4, cut=True)
    i.straight()
    i.disc(32, 28, 7.5, cut=True)
    i.disc(32, 28, 4.6)
    i.line(*curve((32, 50), (33, 56), (29, 63)), w=3)
    i.poly(*curve((30, 60), (40, 48), (56, 52)), *curve((56, 52), (48, 62), (30, 60)))


@icon
def resin(i):
    i.poly((12, 2), (52, 2), (49, 34), (52, 62), (13, 62), (16, 32))
    for x in (20, 44):
        i.line((x, 6), (x + 1, 58), w=1.8, cut=True)
    i.poly(*curve((26, 12), (32, 6), (38, 12)), *curve((38, 12), (37, 30), (41, 44)), *curve((41, 44), (39, 55), (32, 55)), *curve((32, 55), (24, 54), (24, 44)), *curve((24, 44), (28, 30), (26, 12)), cut=True)
    i.poly(*curve((29, 15), (32, 11), (35, 15)), *curve((35, 15), (34, 32), (37, 44)), *curve((37, 44), (36, 51), (32, 51)), *curve((32, 51), (28, 50), (28, 44)), *curve((28, 44), (31, 32), (29, 15)))


@icon
def smudge(i):
    i.poly(*curve((6, 42), (8, 56), (22, 57)), *curve((22, 57), (36, 56), (38, 42)))
    i.line((36, 45), (62, 38), w=4)
    i.line((4, 41), (40, 41), w=3)
    for x, s in ((13, 1), (22, -1), (31, 1)):
        i.line(*curve((x, 36), (x - 7 * s, 28), (x, 20)), *curve((x, 20), (x + 7 * s, 12), (x, 3)), w=2.8)


@icon
def smoke(i):
    for x, s in ((16, 1), (32, -1), (48, 1)):
        i.line(*curve((x, 61), (x - 13 * s, 46), (x, 32)), *curve((x, 32), (x + 13 * s, 18), (x, 3)), w=4.2)


# ---- What stands in the country

@icon
def flag(i):  # his own mark on the map
    i.line((17, 4), (17, 62), w=4.6)
    i.poly(*curve((20, 7), (33, 1), (44, 9)), *curve((44, 9), (52, 14), (61, 9)), *curve((61, 34), (52, 40), (43, 34)), *curve((43, 34), (32, 27), (20, 33)))
    i.disc(17, 4, 3.6)


@icon
def lamp(i):  # a lantern on an arm
    i.line((12, 3), (12, 62), w=5)
    i.line((12, 9), (46, 9), w=4)
    i.line((12, 25), (27, 10), w=3)
    i.line((42, 9), (42, 17), w=2.4)
    i.poly((33, 23), (42, 16), (51, 23))
    i.poly((33, 25), (51, 25), (53, 48), (31, 48))
    i.poly(*curve((42, 29), (50, 38), (42, 45)), *curve((42, 45), (34, 38), (42, 29)), cut=True)
    i.line((30, 50), (54, 50), w=3.4)


@icon
def signpost(i):
    i.line((31, 3), (31, 62), w=5.4)
    i.poly((8, 9), (50, 9), (60, 17), (50, 25), (8, 25))
    i.poly((56, 30), (16, 30), (6, 38), (16, 46), (56, 46))
    for y, a, b in ((17, 15, 46), (38, 20, 50)):
        i.line((a, y), (b, y), w=2.6, cut=True)


@icon
def cairn(i):
    for x, y, a, b in ((32, 55, 25, 8), (29, 40, 19, 7), (35, 26, 13.5, 6.5), (30, 14, 9, 5), (33, 5, 5, 3.4)):
        i.disc(x, y, a, b)
    for y, a, b in ((47.6, 12, 50), (33, 18, 46), (19.8, 23, 41), (9, 26, 37)):
        i.line((a, y), (b, y), w=1.6, cut=True)


@icon
def spring(i):  # a well under its roof
    i.poly((32, 2), (60, 20), (4, 20))
    i.line((14, 20), (14, 42), w=4)
    i.line((50, 20), (50, 42), w=4)
    i.line((32, 20), (32, 30), w=2)
    i.poly((26, 30), (38, 30), (36, 39), (28, 39))
    i.poly((6, 42), (58, 42), (54, 62), (10, 62))
    for a, b in (((8, 52), (56, 52)), ((24, 43), (24, 52)), ((41, 43), (41, 52)), ((32, 52), (32, 62)), ((18, 52), (18, 62)), ((46, 52), (46, 62))):
        i.line(a, b, w=1.8, cut=True)


@icon
def hayrack(i):
    i.poly((32, 2), (62, 17), (58, 22), (32, 9), (6, 22), (2, 17))
    i.line((11, 20), (11, 62), w=4.4)
    i.line((53, 20), (53, 62), w=4.4)
    for a, b in (((17, 24), (25, 50)), ((27, 22), (30, 50)), ((37, 22), (34, 50)), ((47, 24), (39, 50)), ((22, 25), (40, 47)), ((42, 25), (24, 47))):
        i.line(a, b, w=3.2, taper=2)
    i.line((12, 51), (52, 51), w=3.6)


@icon
def peak(i):  # a height one can see far from
    i.poly((2, 60), (25, 17), (36, 36), (43, 26), (62, 60))
    i.poly((25, 24), (16, 41), (22, 38), (27, 43), (32, 37), cut=True)
    i.line((25, 2), (25, 18), w=3.4)
    i.line((19, 7), (31, 7), w=3.4)


@icon
def snare(i):
    i.line((11, 22), (11, 62), w=5)
    i.line((53, 22), (53, 62), w=5)
    i.line(*curve((11, 25), (32, 6), (53, 25)), w=3.4)
    i.line((32, 16), (32, 24), w=2.6)
    i.arc(32, 39, 14, w=3)
    i.disc(32, 25, 3.6)


@icon
def log(i):  # a trunk to be cut up
    i.poly((14, 26), (52, 14), (60, 34), (22, 50))
    i.disc(17, 38, 11, 13)
    i.arc(17, 38, 11, w=2, ry=13, cut=True)
    i.arc(17, 38, 5.4, w=1.8, ry=6.6, cut=True)
    i.line((34, 27), (50, 21), w=1.8, cut=True)
    i.line((33, 36), (54, 28), w=1.8, cut=True)
    i.line((40, 19), (35, 6), w=5, taper=2.4)


@icon
def wheel(i):
    i.arc(32, 32, 26, w=6)
    i.disc(32, 32, 7)
    for a in range(0, 360, 45):
        r = math.radians(a + 12)
        i.line((32, 32), (32 + math.cos(r) * 25, 32 + math.sin(r) * 25), w=3.4)
    i.disc(32, 32, 2.6, cut=True)


@icon
def dig(i):  # something under the snow
    i.poly(*curve((2, 48), (18, 40), (32, 46)), *curve((32, 46), (46, 40), (62, 48)), (62, 62), (2, 62))
    i.line((42, 3), (27, 36), w=4.6)
    i.line((36, 1), (48, 6), w=4)
    i.poly((20, 32), (35, 38), (27, 53), *curve((22, 52), (15, 46), (20, 32)))
    i.poly((18, 55), (24, 53), (28, 58), (20, 60), cut=True)


@icon
def pipe(i):  # long, of clay, with a thread of smoke
    i.line((60, 30), (24, 47), w=4.4)
    i.poly((6, 27), (25, 27), (24, 46), *curve((24, 46), (18, 54), (10, 48)), (9, 46))
    i.line((8, 32), (23, 32), w=1.8, cut=True)
    i.line(*curve((16, 22), (10, 16), (18, 11), (13, 3)), w=3.2, taper=1.4)


@icon
def tobacco(i):
    i.poly(*curve((32, 2), (50, 18), (48, 42), (33, 58)), *curve((31, 58), (16, 42), (14, 18), (32, 2)))
    i.line((32, 8), (32, 62), w=2.4, cut=True)
    for y in (18, 28, 38):
        i.line((32, y + 7), (44, y), w=1.8, cut=True)
        i.line((32, y + 7), (20, y), w=1.8, cut=True)
    i.line((32, 54), (32, 63), w=3.4)


@icon
def coltsfoot(i):  # a leaf like a hoof print, and the flower beside it
    i.poly(*loop((22, 30), (38, 36), (42, 50), (30, 60), (22, 54), (14, 60), (3, 50), (6, 36)))
    i.line((22, 54), (22, 36), w=1.8, cut=True)
    i.line((22, 50), (34, 43), w=1.8, cut=True)
    i.line((22, 50), (10, 43), w=1.8, cut=True)
    i.line((46, 22), (47, 60), w=3)
    for a in range(0, 360, 24):
        r = math.radians(a)
        i.line((46, 15), (46 + math.cos(r) * 13, 15 + math.sin(r) * 13), w=2.6)
    i.disc(46, 15, 4, cut=True)
    i.disc(46, 15, 2.4)


@icon
def sage(i):
    i.line((32, 62), (32, 14), w=3)
    i.poly(*loop((32, 1), (38, 11), (32, 22), (26, 11)))
    for y, s in ((26, .8), (39, 1.0), (52, 1.0)):
        for e in (-1, 1):
            i.poly(*loop((32 + e * 2, y), (32 + e * 12 * s, y - 13 * s), (32 + e * 25 * s, y - 14 * s), (32 + e * 17 * s, y - 2)))


@icon
def witchleaf(i):  # five fingers, and an eye in the middle
    for a in (-76, -38, 0, 38, 76):
        i.turned(a, 32, 44, 1 - abs(a) / 260)
        i.poly(*loop((32, 3), (38, 20), (33, 44), (31, 44), (26, 20)))
    i.straight()
    i.line((32, 44), (32, 63), w=3.4)
    i.disc(32, 36, 9, 5.4, cut=True)
    i.disc(32, 36, 3)


def _filled(what):
    def f(i):
        pipe(i)

        def herb(o):
            whole = Ink()
            ICONS[what](whole)
            n = int(64 * K * .54)
            o.im.paste(whole.im.resize((n, n), Image.LANCZOS), (64 * K - n, 64 * K - n))
        i.over(herb)
    return f


for _h in ("juniper", "mugwort", "resin", "xrose", "tobacco", "coltsfoot", "sage", "witchleaf"):
    ICONS["pipe_" + _h] = _filled(_h)


@icon
def glass(i):  # an hourglass, a third of it run through
    i.poly((13, 5), (51, 5), (51, 11), (13, 11))
    i.poly((13, 53), (51, 53), (51, 59), (13, 59))
    i.poly((17, 13), (47, 13), (45, 22), (35, 31), (35, 33), (45, 42), (47, 51), (17, 51), (19, 42), (29, 33), (29, 31), (19, 22))
    i.poly((20.5, 16), (43.5, 16), (42.6, 20), (21.4, 20), cut=True)
    i.poly((32, 35.5), (41.5, 43.5), (42.4, 45), (32, 40), (21.6, 45), (22.5, 43.5), cut=True)


def finish(im, seed):
    """The knife rounds every corner a little and never runs quite straight."""
    rng = np.random.default_rng(seed)
    n = im.width

    def wave():
        small = Image.fromarray(rng.normal(0, 1, (13, 13)).astype("f4"))
        return np.asarray(small.resize((n, n), Image.BICUBIC))
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(K * .42)), "f4")
    y, x = np.mgrid[0:n, 0:n]
    a = a[np.clip(y + wave() * K * .26, 0, n - 1).astype(int), np.clip(x + wave() * K * .26, 0, n - 1).astype(int)]
    im = Image.fromarray(np.where(a > 127, 255, 0).astype("u1"))
    # A little air on every side
    out = Image.new("L", (int(n * 1.06),) * 2, 0)
    out.paste(im, (int(n * .03),) * 2)
    return out.resize((SIZE, SIZE), Image.LANCZOS)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    done_ = {}
    for k, (name, f) in enumerate(ICONS.items()):
        ink = Ink()
        f(ink)
        a = finish(ink.im, k)
        done_[name] = a
        Image.merge("RGBA", [Image.new("L", a.size, 255)] * 3 + [a]).save(OUT / (name + ".png"), optimize=True)
    print(len(done_), "icons")
    if len(sys.argv) > 1:
        cols = 14
        sheet = Image.new("RGB", (cols * 136, math.ceil(len(done_) / cols) * 152), (14, 15, 18))
        d = ImageDraw.Draw(sheet)
        for k, (name, a) in enumerate(done_.items()):
            x, y = k % cols * 136 + 4, k // cols * 152 + 4
            sheet.paste(Image.new("RGB", a.size, (230, 223, 208)), (x, y), a)
            d.text((x + 4, y + 130), name, fill=(150, 130, 90))
        sheet.save(sys.argv[1])


main()
