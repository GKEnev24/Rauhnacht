"""Street furniture, story objects, the great tree and the Christmas feast."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from kit import *
from build_nature import fir, frond
from build_village import BEAM, bell, lantern_body, star, wreath_mesh

IRON = "metal_24272c"
GOLD = "gloss_d8b04a"
RED = "cloth_b3202a"
OAK = "wood_8a6244"


def asset(name, folder="props"):
    def deco(fn):
        ASSETS[name] = (fn, folder)
        return fn
    return deco


ASSETS = {}


@asset("lantern")
def hand_lantern():
    """Origin at the grip, so it hangs from the hand."""
    lantern_body(0, -.42, .78, "gloss_b98a3c")
    torus(.09, .009, (0, 0, -.075), "gloss_b98a3c", (math.pi / 2, 0, 0), 18, 6)
    marker("flame", (0, 0, -.33))


@asset("bench")
def bench():
    for i in range(3):
        box((1.7, .14, .05), (0, -.16 + i * .16, .46), OAK, wobble=.004)
    for i in range(2):
        box((1.7, .04, .14), (0, .24 + i * .03, .68 + i * .18), OAK, (-.15, 0, 0), wobble=.004)
    for s in (-1, 1):
        box((.07, .5, .07), (s * .68, 0, .4), IRON)
        box((.07, .07, .42), (s * .68, -.18, .2), IRON)
        box((.07, .07, .95), (s * .68, .22, .47), IRON, (-.1, 0, 0))
    snow_sheet(1.6, .44, .13, (0, .0, .49), nx=16)
    collider((1.7, .55, .9), (0, .03, .45))


@asset("barrel")
def barrel():
    lathe([(0, 0), (.27, 0), (.33, .22), (.35, .42), (.33, .62), (.27, .84), (.245, .84), (.24, .79), (0, .79)], "planks", 18)
    for z, r in ((.1, .305), (.27, .342), (.57, .342), (.74, .305)):
        torus(r, .017, (0, 0, z), IRON, segs=20, sides=6)
    ball(.25, (0, 0, .8), "snow", (1, 1, .4), 14, 8)
    collider_cyl(.35, .9)


@asset("crate")
def crate():
    box((.72, .72, .66), (0, 0, .35), "planks", bevel=.01)
    for s in (-1, 1):
        for t in (-1, 1):
            box((.09, .09, .74), (s * .35, t * .35, .37), OAK, bevel=.012)
            box((.8, .07, .09), (0, s * .36, .37 + t * .32), OAK, bevel=.012)
            box((.07, .8, .09), (s * .36, 0, .37 + t * .32), OAK, bevel=.012)
    snow_sheet(.74, .74, .14, (0, 0, .7), nx=10, ny=10)
    collider((.8, .8, .8), (0, 0, .4))


@asset("fence")
def fence():
    for i in range(9):
        x = -1.0 + i * .25
        box((.1, .035, .85), (x, 0, .38), "planks_a08468", (0, rng.uniform(-.05, .05), 0), .01, wobble=.006)
        ball(.06, (x, 0, .81), "snow", (.95, .6, .6), 8, 5)
    for z in (.22, .6):
        box((2.3, .05, .08), (0, .04, z), OAK)
    collider((2.3, .15, 1.2), (0, 0, .5))


@asset("sled")
def sled():
    for s in (-1, 1):
        tube([(s * .2, .55, .06), (s * .2, -.4, .05), (s * .2, -.6, .1), (s * .2, -.7, .24), (s * .2, -.62, .34)], .02, "wood_b3202a", 7)
        for y in (-.3, .3):
            box((.03, .03, .2), (s * .2, y, .14), "wood_b3202a")
    for i in range(5):
        box((.09, 1.0, .025), (-.2 + i * .1, 0, .26), OAK, bevel=.008)
    tube([(-.2, -.62, .34), (0, -1.0, .1), (.15, -1.2, .03), (.3, -1.15, .02)], .009, "cloth_d8c8a0", 5)


@asset("woodpile")
def woodpile():
    for row in range(5):
        for i in range(8 - row):
            x = (i - (7 - row) / 2) * .235
            cyl(.112, .112, .85, (x, .425 + rng.uniform(-.05, .05), .12 + row * .2), "bark", (math.pi / 2, 0, 0), 10, .004)
            cyl(.095, .095, .87, (x, .435, .12 + row * .2), "wood_c79c6c", (math.pi / 2, 0, 0), 10, .002)
    for i in range(4):
        snow_sheet(.5 + rng.random() * .3, .9, .15, (-.45 + i * .3, 0, 1.0 - abs(i - 1.5) * .10), (0, (i - 1.5) * .35, 0), 8, 8)
    collider((1.9, .9, 1.0), (0, 0, .5))


@asset("well")
def well():
    lathe([(.62, .1), (.64, .8), (.9, .82), (.93, .7), (.92, -.2)], "stone", 24)
    cyl(.63, .63, .02, (0, 0, .35), "ice", segs=20, bevel=.001)
    lathe([(.63, .8), (.7, .92), (.85, .9), (.94, .78)], "snow", 24, wave=lambda a, t: 1 + .03 * math.sin(a * 5))
    for s in (-1, 1):
        box((.13, .13, 2.1), (s * .8, 0, 1.45), BEAM, wobble=.005)
        ob = box((1.15, 2.1, .06), (0, 0, 0), "shingles", bevel=.015, grain=0)
        place(ob, (0, 0, 0), (0, 0, math.pi / 2))
        place(ob, (0, s * .42, 2.52), (-s * .7, 0, 0))
        sh = snow_sheet(2.15, 1.18, .18, nx=14, ny=6)
        place(sh, (0, 0, 0), (0, 0, 0 if s < 0 else math.pi))
        place(sh, (0, s * .42, 2.55), (-s * .7, 0, 0))
    cyl(.07, .07, 1.7, (-.85, 0, 1.9), OAK, (0, math.pi / 2, 0))
    tube([(0, 0, 1.9), (0, 0, 1.25)], .012, "cloth_d8c8a0", 6)
    lathe([(0, 0), (.13, 0), (.16, .26), (.145, .26), (.12, .03), (0, .03)], "planks", 14, (0, 0, .92))
    collider_cyl(.95, 2.0)


@asset("stall")
def stall():
    box((2.4, .8, .07), (0, -.3, .95), OAK)
    box((2.3, .06, .85), (0, -.62, .5), "planks")
    for sx in (-1, 1):
        for y in (-.62, .6):
            box((.09, .09, 2.3 if y < 0 else 2.6), (sx * 1.2, y, 1.15 if y < 0 else 1.3), OAK)
    n = 8  # striped awning
    for i in range(n):
        x = -1.35 + (i + .5) * 2.7 / n
        box((2.7 / n, 1.75, .035), (x, -.08, 2.5), RED if i % 2 else "cloth_efe6d0", (.2, 0, 0), .003)
        box((2.7 / n, .03, .2), (x, -.94, 2.24), RED if i % 2 else "cloth_efe6d0", bevel=.01)
    snow_sheet(2.6, 1.6, .16, (0, -.05, 2.53), (.2, 0, 0), 16, 8)
    for i in range(3):  # goods
        for k in range(4):
            ball(.055, (-1.0 + k * .12, -.55 + i * .12, 1.03), "gloss_c9762a" if (i + k) % 2 else "gloss_a3222b", segs=10, rings=6)
    for i in range(4):
        gift((.2, .2, .16), (.1 + (i % 2) * .26, -.48 + (i // 2) * .25, .985), ("cloth_3f6b5c", "cloth_b3202a", "cloth_3d5f86", "cloth_d8b04a")[i])
    for i in range(3):
        lathe([(0, 0), (.05, 0), (.045, .13), (0, .14)], "cloth_efe6d0", 10, (.75 + i * .14, -.45, .985))
    collider((2.5, .9, 1.2), (0, -.3, .6))


def gift(size, loc, mat, ribbon="cloth_e8d9b8"):
    x, y, z = size
    lx, ly, lz = loc
    box(size, (lx, ly, lz + z / 2), mat, bevel=.008)
    box((x * 1.06, y * 1.06, z * .24), (lx, ly, lz + z * .9), mat, bevel=.008)
    box((x * 1.08, y * .16, z * 1.03), (lx, ly, lz + z * .52), ribbon, bevel=.003)
    box((x * .16, y * 1.08, z * 1.03), (lx, ly, lz + z * .52), ribbon, bevel=.003)
    for s in (-1, 1):
        torus(x * .13, x * .035, (lx + s * x * .12, ly, lz + z * 1.13), ribbon, (math.pi / 2, s * .5, 0), 10, 5)


@asset("gifts")
def gifts():
    gift((.5, .5, .4), (0, 0, 0), "cloth_b3202a")
    gift((.36, .36, .5), (.5, .12, 0), "cloth_2f5d50", "cloth_d8b04a")
    gift((.34, .34, .22), (.02, .02, .43), "cloth_3d5f86")
    gift((.6, .4, .24), (.18, -.5, 0), "cloth_d8b04a", "cloth_b3202a")
    collider((1.0, .9, .6), (.2, -.1, .3))


@asset("snowman")
def snowman():
    for r, z in ((.52, .42), (.38, 1.08), (.27, 1.58)):
        displace(ball(r, (0, 0, z), "snow", (1, 1, .92), 24, 14), .02, 3)
    lathe([(.035, 0), (.03, .1), (0, .3)], "cloth_e07a2a", 8, (0, -.25, 1.58), (math.pi / 2, 0, 0))
    for s in (-1, 1):
        ball(.032, (s * .1, -.235, 1.68), "gloss_111114", segs=8, rings=6)
        tube([(s * .33, 0, 1.15), (s * .62, -.05, 1.35), (s * .85, -.03, 1.62)], [.022, .018, .01], "bark", 6)
        tube([(s * .62, -.05, 1.35), (s * .78, -.12, 1.38)], [.013, .007], "bark", 5)
    for i in range(3):
        ball(.028, (0, -.365 + abs(i - 1) * .02, .93 + i * .13), "gloss_111114", segs=8, rings=6)
    for i in range(5):
        a = -.5 + i * .25
        ball(.018, (math.sin(a) * .16, -.24, 1.5 - math.cos(a) * .035), "gloss_111114", segs=6, rings=4)
    torus(.25, .06, (0, 0, 1.36), "knit_b3202a", segs=20)
    box((.13, .04, .42), (.14, -.31, 1.15), "knit_b3202a", (-.2, .1, 0), .015)
    lathe([(0, 0), (.33, 0), (.33, .03), (.2, .035), (.19, .36), (0, .37)], "cloth_1f2126", 20, (0, 0, 1.79), (0, .12, 0))
    torus(.196, .02, (0, 0, 1.85), RED, (0, .12, 0), 20, 6)
    collider_cyl(.5, 1.7)


@asset("signpost")
def signpost():
    box((.14, .14, 2.5), (0, 0, 1.1), BEAM, wobble=.012)
    for z, yaw, l in ((2.05, 0, 1.0), (1.75, math.pi, .95), (1.45, math.pi / 2, .9)):
        vs = [(0, -.03, -.11), (l - .18, -.03, -.11), (l, -.03, 0), (l - .18, -.03, .11), (0, -.03, .11)]
        n = len(vs)
        vs += [(x, .03, zz) for x, _, zz in vs]
        fs = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
        ob = from_data(vs, fs, "wood_a08468", smooth=False)
        box_uv(ob, 0)
        place(ob, (0, -.1 if yaw != math.pi / 2 else 0, z), (0, 0, yaw))
        snow_sheet(l * .8, .09, .06, (math.cos(yaw) * l * .42, (-.1 if yaw != math.pi / 2 else l * .42), z + .11), (0, 0, yaw), 8, 3, 0)
    ball(.12, (0, 0, 2.36), "snow", (1, 1, .6), 10, 6)
    collider_cyl(.12, 2)


@asset("brazier")
def brazier():
    lathe([(0, .62), (.2, .64), (.38, .8), (.42, .98), (.4, .98), (.34, .82), (0, .7)], IRON, 18)
    for i in range(3):
        a = TAU * i / 3
        tube([(math.cos(a) * .34, math.sin(a) * .34, .8), (math.cos(a) * .2, math.sin(a) * .2, .4), (math.cos(a) * .4, math.sin(a) * .4, -.05)], .025, IRON, 7)
    torus(.23, .016, (0, 0, .4), IRON, segs=18, sides=6)
    for i in range(7):
        a = TAU * i / 7
        cyl(.05, .045, .42, (math.cos(a) * .2, math.sin(a) * .2, .82), "bark_4a3830", (.9, 0, a + math.pi / 2), 8, .005)
    marker("flame", (0, 0, 1.0))
    collider_cyl(.42, 1.0)


@asset("boat")
def boat():
    n, m = 14, 8
    vs, fs = [], []
    for shell in (0, 1):
        for i in range(n + 1):
            t = i / n * 2 - 1
            w = (1 - abs(t) ** 2.6) * .62 + .03 - shell * .035
            for j in range(m + 1):
                a = math.pi * j / m
                vs.append((-math.cos(a) * w, t * 1.75 * (1 - shell * .02), .52 + .16 * t * t - math.sin(a) ** .7 * (.5 - shell * .04) * (1 - abs(t) ** 4 * .5)))
    k = (n + 1) * (m + 1)
    for i in range(n):
        for j in range(m):
            q = i * (m + 1) + j
            fs.append((q, q + m + 1, q + m + 2, q + 1))
            fs.append((k + q, k + q + 1, k + q + m + 2, k + q + m + 1))
    ob = from_data(vs, fs, "planks_4d7a8a")
    box_uv(ob, 1)
    for s in (-1, 1):
        tube([(s * ((1 - abs(t) ** 2.6) * .62 + .03), t * 1.75, .53 + .16 * t * t) for t in [i / 7 - 1 for i in range(15)]], .03, OAK, 6)
    for y in (-.7, .1, .8):
        box((1.05, .22, .04), (0, y, .4), OAK)
    snow_sheet(.95, 2.4, .22, (0, 0, .2), nx=10, ny=14)
    tube([(-.1, -1.2, .5), (.3, .9, .62)], .025, OAK, 7)
    collider((1.2, 3.3, .8), (0, 0, .3))


@asset("sleigh")
def sleigh():
    R1 = "gloss_8f1d24"
    for s in (-1, 1):
        tube([(s * .55, 1.25, .08), (s * .55, -.9, .07), (s * .55, -1.35, .14), (s * .55, -1.65, .42), (s * .55, -1.6, .72), (s * .55, -1.42, .78), (s * .55, -1.35, .66)], .035, GOLD, 8)
        for y in (-.75, 0, .75):
            tube([(s * .55, y, .08), (s * .45, y, .42)], .028, GOLD, 7)
        # curved side panel
        prof = [(-1.1, .42, .95), (-.8, .4, 1.02), (-.35, .4, .82), (.2, .4, .92), (.7, .4, 1.22), (1.1, .42, 1.42)]
        vs, fs = [], []
        for y, lo, hi in prof:
            vs += [(s * .55, y, lo), (s * .64, y, hi), (s * .50, y, lo), (s * .59, y, hi)]
        for i in range(len(prof) - 1):
            a = i * 4
            fs += [(a, a + 4, a + 5, a + 1), (a + 2, a + 3, a + 7, a + 6), (a + 1, a + 5, a + 7, a + 3)]
        fs += [(0, 1, 3, 2), (len(vs) - 4, len(vs) - 2, len(vs) - 1, len(vs) - 3)]
        ob = from_data(vs, fs, R1)
        soften(ob, 40)
        tube([(s * .62, y, hi + .01) for y, _, hi in prof], .03, GOLD, 8)
    box((1.12, 2.2, .06), (0, 0, .43), "planks", bevel=.01)
    box((1.12, .06, .62), (0, -1.1, .7), R1, (.18, 0, 0))
    box((1.12, .08, 1.0), (0, 1.1, .92), R1, (-.12, 0, 0))
    box((1.04, .5, .16), (0, .72, .72), "cloth_2f5d50", bevel=.06)
    box((1.04, .12, .55), (0, 1.0, 1.05), "cloth_2f5d50", (-.12, 0, 0), .05)
    snow_sheet(1.0, .9, .18, (0, -.45, .46), nx=10)
    collider((1.4, 2.6, 1.1), (0, 0, .55))


@asset("music_box")
def music_box():
    box((.3, .2, .11), (0, 0, .07), "gloss_6b2f24", bevel=.012)
    box((.32, .22, .02), (0, 0, .015), GOLD, bevel=.005)
    box((.31, .21, .015), (0, 0, .13), GOLD, bevel=.004)
    box((.3, .03, .2), (0, .105, .23), "gloss_6b2f24", (-.2, 0, 0), .01)
    cyl(.028, .028, .19, (-.095, 0, .15), GOLD, (0, math.pi / 2, 0), 14, .003)
    lathe([(0, .0), (.045, 0), (.05, .01), (0, .012)], GOLD, 14, (.06, -.03, .14))
    lathe([(0, 0), (.02, .005), (.012, .04), (.022, .06), (.01, .085), (0, .09)], "cloth_efe6d0", 10, (.06, -.03, .15))
    tube([(.15, 0, .08), (.2, 0, .08), (.2, 0, .12), (.23, 0, .12)], .007, GOLD, 6)


@asset("paper_star")
def paper_star():
    star(.2, (0, 0, 0), "paper", .3)


@asset("sleigh_bell")
def sleigh_bell():
    ball(.09, (0, 0, 0), GOLD, segs=18, rings=12)
    torus(.09, .008, (0, 0, 0), GOLD, segs=20, sides=5)
    box((.13, .02, .012), (0, 0, -.087), "gloss_111114", bevel=0)
    torus(.03, .009, (0, 0, .11), GOLD, (math.pi / 2, 0, 0), 12, 5)
    for s in (-1, 1):
        box((.1, .02, .07), (s * .05, 0, .13), RED, (0, s * .4, 0), .006)


@asset("table")
def table():
    for i in range(4):
        box((6.4, .24, .06), (0, -.375 + i * .25, .76), OAK, wobble=.004)
    for x in (-2.7, 0, 2.7):
        for s in (-1, 1):
            box((.1, .1, .85), (x, s * .3, .37), OAK, (s * .28, 0, 0))
        box((.1, .8, .09), (x, 0, .68), OAK)
    box((5.5, .08, .08), (0, 0, .3), OAK)
    box((6.0, .5, .012), (0, 0, .795), RED, bevel=.004)
    for s in (-1, 1):
        box((.012, .5, .3), (s * 3.21, 0, .65), RED, bevel=.004)
    box((.44, .5, .012), (s * 2.98, 0, .795), RED, bevel=.003)
    collider((6.4, 1.0, .8), (0, 0, .4))


@asset("chair")
def chair():
    box((.44, .42, .045), (0, 0, .45), OAK)
    for sx in (-1, 1):
        box((.045, .045, .45), (sx * .18, -.17, .22), OAK, bevel=.01)
        box((.045, .045, 1.05), (sx * .18, .19, .52), OAK, (-.06, 0, 0), .01)
    for z in (.66, .82, .97):
        box((.36, .025, .08), (0, .2 + (z - .5) * .05, z), OAK, bevel=.008)
    for y in (-.17, .18):
        box((.34, .025, .03), (0, y, .2), OAK, bevel=.006)


@asset("candle")
def candle():
    lathe([(0, 0), (.09, 0), (.1, .015), (.04, .03), (.025, .05), (0, .05)], GOLD, 16)
    lathe([(0, .03), (.026, .03), (.025, .2), (.02, .205), (0, .195)], "wax", 12)
    cyl(.003, .003, .025, (0, 0, .195), "gloss_111114", segs=5, bevel=0)
    marker("flame", (0, 0, .235))


@asset("feast")
def feast():
    """Laid out along the table top; origin at the middle of the table surface."""
    P = "gloss_efece4"
    def plate(x, y):
        lathe([(0, 0), (.07, 0), (.125, .018), (.12, .022), (.07, .008), (0, .008)], P, 20, (x, y, 0))
    def mug(x, y):
        lathe([(0, 0), (.04, 0), (.045, .1), (.038, .1), (.036, .02), (0, .02)], "gloss_9a4b32", 14, (x, y, 0))
        torus(.028, .008, (x + .055, y, .05), "gloss_9a4b32", (math.pi / 2, 0, 0), 12, 5)
    for i in range(6):
        for s in (-1, 1):
            x = -2.5 + i
            plate(x, s * .34)
            mug(x + .2, s * .28)
            box((.012, .15, .006), (x - .16, s * .34, .004), "metal_c9ccd2", bevel=.001)
    # Roast bird
    lathe([(0, 0), (.2, 0), (.27, .02), (.26, .03), (0, .015)], "metal_c9ccd2", 24, squash=.7)
    ball(.14, (0, 0, .13), "gloss_a85f24", (1.3, .95, .85), 20, 12)
    for s in (-1, 1):
        ball(.06, (.1, s * .1, .1), "gloss_a85f24", (1.5, .8, .8), 12, 8, (0, .2, s * .4))
        tube([(.16, s * .12, .11), (.25, s * .14, .13)], .014, P, 6)
    for i in range(10):
        a = TAU * i / 10
        ball(.022, (math.cos(a) * .22, math.sin(a) * .155, .035), "gloss_a3222b", segs=7, rings=5)
    # Round loaf with a cross, Christmas bread
    for x in (-1.1, 1.75):
        ball(.15, (x, 0, .05), "cloth_c98d4a", (1, 1, .6), 20, 10)
        for a in (0, math.pi / 2):
            tube([(x + math.cos(a) * r, math.sin(a) * r, .05 + math.sqrt(max(0, 1 - (r / .152) ** 2)) * .092) for r in (-.12, -.06, 0, .06, .12)], .012, "cloth_e0b878", 6)
    # Pudding
    ball(.12, (1.05, 0, .09), "cloth_3d2117", (1, 1, .85), 18, 10)
    lathe([(.095, .13), (.085, .165), (.04, .195), (0, .2)], "gloss_f4efe4", 16, (1.05, 0, 0), wave=lambda a, t: 1 + .14 * math.sin(a * 5) * (1 - t))
    for a in range(3):
        ball(.018, (1.05 + math.cos(a * 2.1) * .02, math.sin(a * 2.1) * .02, .21), "gloss_b3202a", segs=8, rings=5)
    # Apples, pie, soup pot
    lathe([(0, 0), (.1, 0), (.17, .08), (.16, .08), (.09, .015), (0, .015)], "wood_8a5a34", 18, (-2.0, 0, 0))
    for i in range(7):
        a = i * 2.4
        ball(.045, (-2.0 + math.cos(a) * .015 * i, math.sin(a) * .015 * i, .09 + (.03 if i < 3 else 0)), "gloss_a3222b", (1, 1, .9), 12, 8)
    lathe([(0, .0), (.13, 0), (.17, .05), (.165, .06), (.1, .08), (0, .085)], "cloth_d19a4c", 24, (-.55, .02, 0), wave=lambda a, t: 1 + (.03 * math.sin(a * 16) if t > .4 and t < .7 else 0))
    lathe([(0, 0), (.13, 0), (.16, .06), (.155, .17), (.165, .18), (.15, .19), (.14, .1), (0, .1)], IRON, 20, (2.35, 0, 0))
    cyl(.14, .14, .01, (2.35, 0, .13), "gloss_b5601f", segs=20, bevel=.001)
    for x in (-1.55, .55):  # greenery and cones along the runner
        for k in range(6):
            frond((x, 0, .02), TAU * k / 6 + .3, .2, .05, .2, .25, 3)


@asset("string_lights")
def string_lights():
    """Ten metres along X, sagging, hung from both ends."""
    pts = [(x, 0, 1.1 * ((x / 5) ** 2 - 1)) for x in [i / 2 - 5 for i in range(21)]]
    tube(pts, .012, "gloss_111114", 5)
    cols = ["ff5a3c", "ffc04a", "5fd07a", "6fb0ff"]
    for i in range(1, 20):
        x, _, z = pts[i]
        cyl(.018, .018, .05, (x, 0, z - .05), "gloss_1c3a2c", segs=6, bevel=.003)
        ball(.042, (x, 0, z - .1), "bulb_" + cols[i % 4], (1, 1, 1.35), 10, 7)


@asset("garland")
def garland():
    """Four metres of fir garland with a red bow at each end."""
    pts = [(x, 0, .35 * ((x / 2) ** 2 - 1)) for x in [i / 6 - 2 for i in range(25)]]
    tube(pts, .035, "needles", 6)
    for i, (x, _, z) in enumerate(pts):
        for k in range(4):
            a = rng.random() * TAU
            lathe([(0, 0), (.03, .04), (0, .15)], "needles", 4, (x, 0, z), (math.cos(a) * 1.3, math.sin(a) * 1.3, 0))
        if i % 4 == 2:
            ball(.035, (x, -.05, z - .03), "bulb_ffc04a", segs=8, rings=6)
    for x in (-2, 2):
        for s in (-1, 1):
            box((.17, .03, .12), (x + s * .09, -.05, 0), RED, (0, s * .35, 0), .012)
            box((.06, .02, .3), (x + s * .05, -.05, -.18), RED, (0, s * -.2, 0), .008)


@asset("harness_hammer")
def bell_hammer():
    """The chapel's ringing mallet."""
    cyl(.022, .02, .62, (0, 0, -.3), OAK, segs=10)
    cyl(.08, .08, .22, (-.11, 0, .3), "gloss_b98a3c", (0, math.pi / 2, 0), 16, .02)
    torus(.03, .012, (0, 0, -.24), RED, segs=12, sides=6)


@asset("scarf")
def scarf():
    pts = [(-.35, .1, .03), (-.15, -.05, .05), (.05, .06, .04), (.25, -.04, .06), (.45, .05, .03)]
    for i in range(len(pts) - 1):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        d = b - a
        box((d.length + .05, .16, .03), (a + b) / 2, "knit_2f5d50" if i % 2 else "knit_d8b04a", (0, 0, math.atan2(d.y, d.x)), .012)


@asset("great_tree", "nature")
def great_tree():
    H, R = 15.0, 4.9
    fir(H, R, 24, 20, 77, .34)
    parts = [o for o in bpy.data.objects if o.type == "MESH"]
    join(parts, "great_tree")
    # A helix of lights and baubles sits just outside the foliage.
    lights, wire = [], []
    n = 300
    for i in range(n):
        t = i / n
        z = 1.7 + (H - 2.6) * t
        a = t * TAU * 9
        r = R * (1 - (z - H * .13) / (H * .8)) ** .9 * .86 + .22 if z < H * .92 else .25
        z2 = z - r * .28
        wire.append((math.cos(a) * r, math.sin(a) * r, z2))
        lights.append(ball(.065, wire[-1], "bulb_" + ("ffc04a", "ff5a3c", "ffc04a", "6fb0ff", "ffc04a", "5fd07a")[i % 6], segs=8, rings=6))
    tube(wire, .014, "gloss_1c3a2c", 4)
    for i in range(90):
        t = (i + .5) / 90
        z = 1.5 + (H - 3.4) * t
        a = i * 2.39996
        r = R * (1 - (z - H * .13) / (H * .8)) ** .9 * .92 + .15
        s = rng.uniform(.13, .2) * (1 - t * .3)
        m = ("gloss_b3202a", GOLD, "gloss_dfe5ee", "gloss_2c5f8a")[i % 4]
        p = (math.cos(a) * r, math.sin(a) * r, z - r * .36)
        if i % 6 == 0:
            star(s * 1.5, p, "gloss_efe6d0", rot=(math.pi / 2, 0, a + math.pi / 2))
        else:
            ball(s, p, m, segs=14, rings=9)
            cyl(.03, .03, .05, (p[0], p[1], p[2] + s - .01), GOLD, segs=8, bevel=.004)
    lathe([(1.9, -.2), (1.95, .55), (1.75, .6), (1.7, .2), (0, .2)], "planks", 28)
    for z in (.1, .45):
        torus(1.94, .03, (0, 0, z), IRON, segs=36, sides=6)
    displace(ball(1.65, (0, 0, .3), "snow", (1, 1, .22), 24, 8), .05, 2)
    marker("star", (0, 0, H * 1.04 + .45))
    collider_cyl(2.1, 1.0)
    collider_cyl(.5, H)


@asset("tree_star")
def tree_star():
    star(.85, (0, 0, 0), "starlight", .28)
    star(.42, (0, 0, 0), "starlight", .7, rot=(math.pi / 2, math.pi / 5, 0))
    torus(.62, .02, (0, 0, 0), GOLD, (math.pi / 2, 0, 0), 32, 6)


@asset("flame")
def flame():
    lathe([(0, -.05), (.028, -.03), (.038, .01), (.028, .06), (.012, .11), (0, .15)], "flame", 12)


@asset("bulletin")
def bulletin():
    for s in (-1, 1):
        box((.12, .12, 2.1), (s * .75, 0, 1.0), BEAM, wobble=.008)
    box((1.5, .06, 1.0), (0, 0, 1.35), "planks")
    box((1.8, .5, .06), (0, 0, 2.08), "shingles", bevel=.015)
    snow_sheet(1.85, .55, .16, (0, 0, 2.1), nx=14)
    for i, (x, z, w, h, r) in enumerate([(-.42, 1.48, .34, .44, .04), (.05, 1.38, .4, .5, -.05), (.47, 1.5, .28, .36, .08), (-.4, 1.05, .3, .24, -.08), (.42, 1.08, .36, .28, .03)]):
        box((w, .008, h), (x, -.04, z), ("cloth_efe6d0", "cloth_e4d3aa")[i % 2], (0, r, 0), 0)
        ball(.016, (x, -.05, z + h * .42), "gloss_b3202a", segs=8, rings=5)
    collider((1.6, .2, 2), (0, 0, 1))


@asset("letter")
def letter():
    box((.3, .21, .008), (0, 0, .004), "cloth_efe6d0", bevel=.002)
    from_data([(-.15, .105, .0095), (.15, .105, .0095), (0, -.02, .0105)], [(0, 2, 1)], "cloth_d9c79c", smooth=False)
    cyl(.022, .022, .008, (0, -.01, .009), "gloss_b3202a", segs=12, bevel=.002)


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(ASSETS)
    for i, n in enumerate(ASSETS):
        if n in names:
            reset(100 + i)
            fn, folder = ASSETS[n]
            fn()
            export(n, folder)


main()
