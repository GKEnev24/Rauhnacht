"""Draws what is cut into the gaming boards, as pictures for carved.gdshader: red is the depth of the cut, green what was
painted red, blue what was gilded.

Run: python tools/make_boards.py
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT, FONT = ROOT / "game/assets/fx", ROOT / "game/assets/fonts/UnifrakturCook.ttf"
N, K = 1024, 2


class Board:
    def __init__(self):
        self.im = [Image.new("L", (N * K, N * K)) for _ in range(3)]
        self.d = [ImageDraw.Draw(i) for i in self.im]

    def p(self, *pts):
        return [((x + .5) * N * K, (y + .5) * N * K) for x, y in pts]

    def line(self, *pts, w=.006):
        q = self.p(*pts)
        self.d[0].line(q, 255, int(w * N * K), "curve")
        for x, y in q:
            r = w * N * K / 2
            self.d[0].ellipse((x - r, y - r, x + r, y + r), 255)

    def fill(self, c, *pts):
        self.d[c].polygon(self.p(*pts), 255)

    def ring(self, x, y, r, w=.006, a=0, b=360, c=0, full=False):
        (x0, y0), (x1, y1) = self.p((x - r, y - r), (x + r, y + r))
        if full:
            self.d[c].ellipse((x0, y0, x1, y1), 255)
        else:
            self.d[c].arc((x0, y0, x1, y1), a, b, 255, int(w * N * K))

    def text(self, x, y, s, size):
        f = ImageFont.truetype(str(FONT), int(size * N * K))
        self.d[0].text(self.p((x, y))[0], s, 255, f, anchor="mm")

    def save(self, name):
        rng = np.random.default_rng(len(name))
        wob = [np.asarray(Image.fromarray(rng.normal(0, 1, (40, 40)).astype("f4")).resize((N, N), Image.BICUBIC)) * 1.6 for _ in range(2)]
        y, x = np.mgrid[0:N, 0:N]
        out = []
        for i, im in enumerate(self.im):
            a = np.asarray(im.resize((N, N), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.1 if i == 0 else 2.5)))
            out.append(Image.fromarray(a[np.clip(y + wob[0], 0, N - 1).astype(int), np.clip(x + wob[1], 0, N - 1).astype(int)]))
        Image.merge("RGB", out).save(OUT / f"board_{name}.png", optimize=True)
        print("BOARD", name)


def star(b, x, y, r, c=0, n=6):
    for k in range(n):
        a = k * math.tau / n
        t = [(x + math.sin(a + o) * r * q, y - math.cos(a + o) * r * q) for o, q in ((-.26, .5), (0, 1), (.26, .5))]
        b.fill(c, (x, y), *t)


b = Board()  # where the six dice are thrown
b.ring(0, 0, .40, .007)
b.ring(0, 0, .425, .003)
b.ring(0, 0, .075, .004)
for c in (2, 0):
    for k in range(6):
        a = k * math.tau / 6
        x, y = math.sin(a) * .037, -math.cos(a) * .037
        if c == 0:
            b.ring(x, y, .037, .003)
for k in range(24):
    a = k * math.tau / 24
    b.line((math.sin(a) * .405, -math.cos(a) * .405), (math.sin(a) * .42, -math.cos(a) * .42), w=.003)
for x in (-.44, .44):
    for y in (-.44, .44):
        star(b, x, y, .035, 1)
        star(b, x, y, .018)
b.save("tray")

b = Board()  # the House of Fortune
L, R, T, B, W = -.45, .45, -.2125, .4625, .15
b.line((L, T), (L, B), (R, B), (R, T), (L, T), w=.009)
b.line((L - .02, T), (0, -.485), (R + .02, T), w=.012)
for y in (.0125, .2375):
    b.line((L, y), (R, y))
for x in (-W, W):
    b.line((x, T), (x, B))
rooms = {12: (0, -.33), 9: (-.3, -.1), 10: (0, -.1), 11: (.3, -.1), 6: (-.3, .125), 7: (0, .125), 8: (.3, .125), 3: (-.3, .35), 2: (0, .35), 5: (.3, .35)}
b.fill(1, (-W, .0125), (W, .0125), (W, .2375), (-W, .2375))
b.fill(2, (-.25, T), (0, -.46), (.25, T))
for n, (x, y) in rooms.items():
    b.text(x - (.105 if n not in (12,) else .125), y - .065 if n != 12 else y + .075, str(n), .075)
for n in (3, 5, 6, 8, 9, 10, 11):  # as many marks as the dice show
    x, y = rooms[n]
    for k in range(n):
        a = k * math.tau / n
        b.ring(x + .02 + math.sin(a) * .062, y + .01 - math.cos(a) * .062, .009, c=0, full=True)
# The wedding: two rings, two hands
b.ring(-.012, .125, .048, .010)
b.ring(.052, .125, .048, .010)
star(b, .02, .062, .022, 0, 4)
# The king: a crown
b.fill(0, (-.075, -.265), (-.085, -.345), (-.045, -.31), (0, -.375), (.045, -.31), (.085, -.345), (.075, -.265))
for x, y in ((-.085, -.352), (0, -.385), (.085, -.352)):
    b.ring(x, y, .010, full=True)
# The lucky pig
b.ring(.02, .355, .001, full=True)
(x0, y0), (x1, y1) = b.p((-.055, .315), (.085, .395))
b.d[0].ellipse((x0, y0, x1, y1), 255)
b.ring(.085, .345, .030, full=True)
b.fill(0, (.105, .335), (.125, .335), (.125, .360), (.105, .362))
b.fill(0, (.070, .322), (.082, .298), (.095, .322))
for x in (-.030, -.005, .045, .065):
    b.fill(0, (x - .008, .38), (x + .008, .38), (x + .007, .418), (x - .007, .418))
b.ring(-.068, .335, .014, .005, 60, 380)
b.save("house")

b = Board()  # the mill
for r in (.42, .28, .14):
    b.line((-r, -r), (r, -r), (r, r), (-r, r), (-r, -r), w=.008)
for x, y in ((0, -1), (1, 0), (0, 1), (-1, 0)):
    b.line((x * .42, y * .42), (x * .14, y * .14), w=.008)
for r in (.42, .28, .14):
    for x, y in ((-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)):
        b.ring(x * r, y * r, .017, full=True)
star(b, 0, 0, .075, 1)
star(b, 0, 0, .040)
b.save("mill")
