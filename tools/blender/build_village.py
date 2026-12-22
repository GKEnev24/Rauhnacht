"""Houses, the chapel carillon, the star tower and other architecture."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from kit import *

BEAM = "wood_6b4a35"


def window(x, y, z, w=.85, h=1.05, face=0, shutters="wood_3f6b5c"):
    """A window on a wall; face is the yaw of the wall's outward normal (0 = -Y)."""
    parts = [
        box((w, .05, h), (0, 0, 0), "window", bevel=0),
        box((w + .2, .14, .1), (0, -.03, h / 2 + .05), BEAM),
        box((w + .3, .26, .09), (0, -.08, -h / 2 - .05), BEAM),
        box((.1, .14, h), (-w / 2 - .05, -.03, 0), BEAM), box((.1, .14, h), (w / 2 + .05, -.03, 0), BEAM),
        box((.045, .09, h), (0, -.02, 0), BEAM, bevel=.008),
        box((w, .09, .045), (0, -.02, h * .12), BEAM, bevel=.008),
        snow_sheet(w + .26, .24, .10, (0, -.09, -h / 2), nx=8, ny=4, droop=.02),
    ]
    if shutters:
        for s in (-1, 1):
            parts.append(box((w * .48, .05, h + .06), (s * (w * .74 + .1), -.05, 0), shutters.replace("wood", "planks"), (0, 0, s * .12), .012))
            for dz in (-.3, .3):
                parts.append(box((w * .44, .03, .08), (s * (w * .74 + .1), -.09, dz * h), shutters, (0, 0, s * .12), .008))
    ob = join(parts, "win")
    return place(ob, (x, y, z), (0, 0, face))


def door(x, y, z0, colour="planks_7a2e22", face=0, wreath_on=True):
    parts = [box((1.0, .08, 2.0), (0, 0, 1.0), colour),
             box((.14, .2, 2.12), (-.57, -.03, 1.06), BEAM), box((.14, .2, 2.12), (.57, -.03, 1.06), BEAM),
             box((1.42, .24, .16), (0, -.04, 2.12), BEAM),
             box((1.5, .7, .16), (0, -.4, -.06), "stone", bevel=.04), box((1.9, 1.1, .16), (0, -.55, -.2), "stone", bevel=.04),
             ball(.045, (.36, -.09, 1.0), "gloss_c79a45", segs=10, rings=6)]
    for z in (.4, 1.6):
        parts.append(box((.7, .02, .06), (-.12, -.05, z), "metal_2b2b30", bevel=.005))
    if wreath_on:
        parts.append(place(wreath_mesh(.24), (0, -.09, 1.45), (math.pi / 2, 0, 0)))
    return place(join(parts, "door"), (x, y, z0), (0, 0, face))


def wreath_mesh(R):
    """Wreath in the XY plane, facing +Z."""
    parts = []
    for i in range(26):
        a = TAU * i / 26 + rng.uniform(-.08, .08)
        lf = lathe([(0, 0), (.055 * R / .24, .05), (.035 * R / .24, .12), (0, .19 * R / .24)], "needles", 5,
                   (math.cos(a) * R, math.sin(a) * R, rng.uniform(-.01, .03)),
                   (rng.uniform(-.5, .5) + math.pi / 2 * .85, 0, a + rng.uniform(-.5, .5)))
        parts.append(lf)
    parts.append(torus(R, .035, mat="needles", segs=22, sides=6))
    for i in range(7):
        a = TAU * i / 7 + .4
        parts.append(ball(.026 * R / .24, (math.cos(a) * R, math.sin(a) * R, .07), "gloss_b3202a", segs=8, rings=5))
    for s in (-1, 1):  # bow
        parts.append(box((.13, .012, .09), (s * .07, -R, .08), "cloth_b3202a", (0.2, 0, s * .35), .005))
        parts.append(box((.05, .012, .17), (s * .05, -R - .1, .07), "cloth_b3202a", (0.1, 0, s * -.3), .005))
    parts.append(ball(.03, (0, -R, .09), "cloth_b3202a", segs=8, rings=5))
    return join(parts, "wreath")


def gable_roof(w, d, z, pitch, over=.45, tiles="shingles"):
    """Ridge along Y. Returns the ridge height."""
    run = w / 2 + over
    rise = math.tan(pitch) * run
    slope = run / math.cos(pitch)
    ridge = z + math.tan(pitch) * w / 2
    for s in (-1, 1):
        ob = box((slope, d + over * 2, .14), (0, 0, 0), tiles, bevel=.03, grain=0)
        cx, cz = s * run / 2, ridge - rise / 2 + .08
        # Orient so the shingle courses (V) step down the slope.
        if s > 0:
            place(ob, (cx, 0, cz), (0, pitch, 0))
        else:
            place(ob, (cx, 0, cz), (0, -pitch, 0))
        sh = snow_sheet(d + over * 2 + .1, slope + .06, .30, nx=22, ny=9, droop=.22)
        place(sh, (0, 0, .07), (0, 0, s * math.pi / 2))
        place(sh, (cx, 0, cz), (0, s * pitch, 0))
        for e in (-1, 1):  # barge boards
            box((slope + .05, .07, .2), (cx, e * (d / 2 + over + .02), cz - .02), BEAM, (0, s * pitch, 0))
    ob = tube([(0, -d / 2 - over - .1, ridge + .1), (0, -d / 2 - over + .05, ridge + .15), (0, 0, ridge + .19),
               (0, d / 2 + over - .05, ridge + .15), (0, d / 2 + over + .1, ridge + .1)], [.05, .17, .2, .17, .05], "snow", 10)
    return ridge


def house(w, d, h, pitch=.95, walls="plaster", trim="wood_3f6b5c", door_col="planks_7a2e22", chimney=(1, .8), sign=None,
          stories=1, porch=True):
    base = .55
    box((w + .16, d + .16, base + .6), (0, 0, base / 2 - .3), "stone", bevel=.05)
    top = base + h
    box((w, d, h), (0, 0, base + h / 2), walls, bevel=.02)
    ridge = gable_roof(w, d, top, pitch)
    # Gable walls close the triangle under the roof.
    for e in (-1, 1):
        y = e * d / 2
        t = .12
        vs = [(-w / 2, y - t / 2, top - .02), (w / 2, y - t / 2, top - .02), (0, y - t / 2, ridge + .02),
              (-w / 2, y + t / 2, top - .02), (w / 2, y + t / 2, top - .02), (0, y + t / 2, ridge + .02)]
        from_data(vs, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1)], walls, smooth=False)
    # Timber frame
    def post(x, y, z, l, sx=.16, sy=.16, rot=(0, 0, 0)):
        box((sx, sy, l), (x, y, z), BEAM, rot, .018, 2, .008)
    for sx in (-1, 1):
        for sy in (-1, 1):
            post(sx * w / 2, sy * d / 2, base + h / 2, h, .2, .2)
    for z in [base + .08, top - .08] + ([base + h / 2] if stories > 1 else []):
        for sy in (-1, 1):
            box((w + .1, .16, .17), (0, sy * d / 2, z), BEAM, bevel=.018, wobble=.006)
        for sx in (-1, 1):
            box((.16, d + .1, .17), (sx * w / 2, 0, z), BEAM, bevel=.018, wobble=.006)
    for sy in (-1, 1):  # gable timbers
        gz = ridge - top
        post(0, sy * (d / 2 + .03), top + gz / 2 - .1, gz - .2)
        for s in (-1, 1):
            ln = w * .30
            post(s * w * .17, sy * (d / 2 + .03), top + gz * .26, ln, .12, .13, (0, s * -.75, 0))
    per = h / stories
    for sx in (-1, 1):  # side walls: braces and windows
        for k in (-1, 1):
            post(sx * (w / 2 + .015), k * d * .40, base + per / 2, per * .95, .12, .12, (k * .32, 0, 0))
        for st in range(stories):
            z = base + per * (st + .55)
            for k in ((-.2, .2) if d > 6 else (0,)):
                window(sx * (w / 2 + .02), k * d, z, .8, 1.0, sx * math.pi / 2, trim)
    # Front and back
    dx = -w * .22
    door(dx, -d / 2 - .05, base, door_col)
    if porch:
        for s in (-1, 1):
            box((.1, .85, .1), (dx + s * .72, -d / 2 - .42, base + 2.42), BEAM, (.55, 0, 0))
        box((1.9, 1.15, .1), (dx, -d / 2 - .5, base + 2.62), "shingles", (.42, 0, 0), .02, 1)
        snow_sheet(1.95, 1.2, .2, (dx, -d / 2 - .5, base + 2.68), (.42, 0, 0), 10, 6, .1)
    window(w * .24, -d / 2 - .02, base + per * .55, 1.0, 1.05, 0, trim)
    for k in (-.25, .25):
        window(k * w, d / 2 + .02, base + per * .55, .85, 1.0, math.pi, trim)
    if stories > 1:
        for k in (-.25, .25):
            window(k * w, -d / 2 - .02, base + per * 1.55, .85, 1.0, 0, trim)
            window(k * w, d / 2 + .02, base + per * 1.55, .85, 1.0, math.pi, trim)
    window(0.0, -d / 2 - .08, top + (ridge - top) * .33, .55, .6, 0, None)
    if chimney:
        cx, cy = chimney[0] * w * .24, chimney[1] * d * .3
        ztop = ridge + .75
        zb = top + .2
        box((.8, .8, ztop - zb), (cx, cy, (ztop + zb) / 2), "stone", bevel=.03)
        box((.98, .98, .16), (cx, cy, ztop), "stone", bevel=.04)
        box((.5, .5, .1), (cx, cy, ztop + .1), "metal_151517", bevel=.02)
        snow_sheet(1.0, .28, .14, (cx, cy - .34, ztop + .08), nx=8, ny=4, droop=.02)
        snow_sheet(1.0, .28, .14, (cx, cy + .34, ztop + .08), nx=8, ny=4, droop=.02)
        marker("smoke", (cx, cy, ztop + .3))
    if sign:
        x = dx + 1.35
        z = base + 2.35
        tube([(x, -d / 2, z + .3), (x, -d / 2 - .5, z + .36), (x, -d / 2 - 1.05, z + .3)], .025, "metal_26262b", 7)
        box((.07, .85, .62), (x, -d / 2 - .6, z - .12), "planks_8a5a34", bevel=.02)
        SIGNS[sign](x, -d / 2 - .6, z - .12)
        snow_sheet(.12, .9, .07, (x, -d / 2 - .6, z + .19), nx=4, ny=8, droop=0)
    collider((w + .2, d + .2, top + 1), (0, 0, top / 2 - .2))
    collider((1.9, 1.2, .5), (dx, -d / 2 - .55, 0.0))
    # Small drifts hugging the walls sell the weight of the snow.
    for _ in range(9):
        side = rng.choice((0, 1, 2, 3))
        k = rng.uniform(-.42, .42)
        x, y = [(k * w, d / 2 + .2), (w / 2 + .2, k * d), (-w / 2 - .2, k * d), (w * abs(k) + .3, -d / 2 - .2)][side]
        ob = ball(1, (0, 0, 0), "snow", (rng.uniform(.7, 1.3), rng.uniform(.5, .8), rng.uniform(.25, .5)), 14, 8)
        displace(ob, .05, 1.5)
        place(ob, (x, y, -.05), (0, 0, rng.random() * 3))
    marker("door", (dx, -d / 2 - 1.6, 0))


def sign_bread(x, y, z):
    for s in (-1, 1):
        lathe([(0, -.24), (.09, -.18), (.115, 0), (.09, .18), (0, .24)], "gloss_d19a4c", 12, (x + s * .05, y, z), (math.pi / 2, 0, 0))
        for k in (-.1, 0, .1):
            box((.03, .02, .15), (x + s * .155, y + k, z), "gloss_8f5a22", (.5, 0, 0), .005)


def sign_horse(x, y, z):
    for s in (-1, 1):
        q = x + s * .05
        box((.04, .3, .14), (q, y, z), "wood_b3202a", bevel=.015)
        box((.04, .11, .22), (q, y - .15, z + .12), "wood_b3202a", (.4, 0, 0), .015)
        box((.04, .17, .09), (q, y - .22, z + .2), "wood_b3202a", (-.3, 0, 0), .015)
        for k in (-.1, .1):
            box((.04, .05, .18), (q, y + k, z - .12), "wood_b3202a", (k * 2, 0, 0), .01)
        tube([(q, y - .24, z - .17), (q, y - .1, z - .225), (q, y + .1, z - .225), (q, y + .24, z - .17)], .02, "wood_d8b04a", 6)


def sign_key(x, y, z):
    for s in (-1, 1):
        torus(.1, .025, (x + s * .05, y - .15, z), "gloss_d8b04a", (0, math.pi / 2, 0), 16, 6)
        box((.035, .32, .045), (x + s * .05, y + .09, z), "gloss_d8b04a", bevel=.008)
        for k in (.17, .23):
            box((.035, .035, .11), (x + s * .05, y + k, z - .06), "gloss_d8b04a", bevel=.006)


SIGNS = {"bread": sign_bread, "horse": sign_horse, "key": sign_key}


def chapel():
    w, d, h, base = 6.4, 10, 4.6, .5
    box((w + .2, d + .2, base + .8), (0, 0, base / 2 - .4), "stone", bevel=.05)
    box((w, d, h), (0, 0, base + h / 2), "stone_d8cfc4", bevel=.04)
    top = base + h
    ridge = gable_roof(w, d, top, 1.05, .35, "shingles_8fa3b8")
    for e in (-1, 1):
        y = e * (d / 2 - .06)
        from_data([(-w / 2, y - .1, top), (w / 2, y - .1, top), (0, y - .1, ridge), (-w / 2, y + .1, top), (w / 2, y + .1, top), (0, y + .1, ridge)],
                  [(0, 1, 2), (5, 4, 3)], "stone_d8cfc4", smooth=False)
    for sx in (-1, 1):
        for k in (-.36, -.12, .12, .36):
            box((.5, .5, h * .82), (sx * (w / 2 + .15), k * d + d * .12 * 0, base + h * .41), "stone", bevel=.05, taper=.85)
        for k in (-.24, 0, .24):  # tall arched windows
            x = sx * (w / 2 + .02)
            box((.08, .75, 2.0), (x, k * d, base + 2.2), "window", bevel=0)
            cyl(.375, .375, .08, (x - .04, k * d, base + 3.2), "window", (0, math.pi / 2, 0), 20, 0.001)
            torus(.43, .06, (x + sx * .03, k * d, base + 3.2), "stone", (math.pi / 2, 0, math.pi / 2), 24, 6, .5)
            for s in (-1, 1):
                box((.14, .12, 2.0), (x + sx * .03, k * d + s * .43, base + 2.2), "stone", bevel=.02)
            box((.12, .04, 2.6), (x, k * d, base + 2.4), "metal_26262b", bevel=.005)
            for dz in (1.7, 2.3, 2.9):
                box((.12, .75, .04), (x, k * d, base + dz), "metal_26262b", bevel=.005)
    # Steeple over the front
    sy = -d / 2 - .6
    box((3.0, 3.0, 9.4), (0, sy, 4.2), "stone_d8cfc4", bevel=.05)
    box((3.3, 3.3, .3), (0, sy, 8.9), "stone", bevel=.05)
    for sx in (-1, 1):
        for s2 in (-1, 1):
            box((.34, .34, 1.9), (sx * 1.25, sy + s2 * 1.25, 9.95), BEAM, bevel=.03)
    box((3.1, 3.1, .26), (0, sy, 10.95), BEAM, bevel=.03)
    lathe([(2.45, 0), (1.75, .6), (1.0, 2.2), (.42, 4.1), (.05, 5.7), (0, 5.72)], "shingles_8fa3b8", 8, (0, sy, 11.0), (0, 0, math.pi / 8), sharp=25)
    lathe([(2.5, -.02), (2.38, .16), (1.78, .72), (1.03, 2.35), (.5, 3.9), (0.02, 4.6)], "snow", 24, (0, sy, 11.02),
          wave=lambda a, t: 1 - .06 * (math.cos(a * 8) + 1) * .5 + .02 * math.sin(a * 5))
    ball(.16, (0, sy, 16.8), "gloss_d8b04a")
    star(.42, (0, sy, 17.3), "gloss_d8b04a")
    lathe([(0, .9), (.18, .88), (.34, .66), (.42, .25), (.62, 0), (.55, 0), (0, .1)], "gloss_b98a3c", 20, (0, sy, 9.6))
    # Door
    y = sy - 1.52
    box((1.5, .1, 2.2), (0, y, base + 1.1), "planks_7a4a2c", bevel=.02)
    cyl(.75, .75, .1, (0, y + .05, base + 2.2), "planks_7a4a2c", (math.pi / 2, 0, 0), 24, .01)
    torus(.84, .11, (0, y - .02, base + 2.2), "stone", (math.pi / 2, 0, 0), 24, 8, .5)
    for s in (-1, 1):
        box((.2, .2, 2.2), (s * .84, y - .02, base + 1.1), "stone", bevel=.03)
    cyl(.55, .55, .06, (0, y - .0, base + 5.1), "window", (math.pi / 2, 0, 0), 24, .001)
    torus(.6, .09, (0, y - .04, base + 5.1), "stone", (math.pi / 2, 0, 0), 28, 8)
    for a in range(4):
        box((1.1, .1, .05), (0, y - .06, base + 5.1), "stone", (0, a * math.pi / 4, 0), .008)
    place(wreath_mesh(.34), (0, y - .12, base + 1.75), (math.pi / 2, 0, 0))
    for i in range(3):
        box((2.6 + i * .5, .5 + i * .4, .17), (0, y - .3 - i * .2, base - .09 - i * .17), "stone", bevel=.03)
    collider((w + .8, d + .2, 7), (0, 0, 3))
    collider((3.1, 3.1, 9), (0, sy, 4))
    collider((3.2, 1.3, .7), (0, y - .5, 0))


def star(r, loc, mat, depth=.35, points=5, rot=(math.pi / 2, 0, 0), inner=.42):
    vs = [(0, 0, r * depth), (0, 0, -r * depth)]
    for i in range(points * 2):
        a = math.pi / 2 + math.pi * i / points
        k = r if i % 2 == 0 else r * inner
        vs.append((math.cos(a) * k, math.sin(a) * k, 0))
    n = points * 2
    fs = [(0, 2 + i, 2 + (i + 1) % n) for i in range(n)] + [(1, 2 + (i + 1) % n, 2 + i) for i in range(n)]
    return place(from_data(vs, fs, mat, smooth=False), loc, rot)


def bell(size, name):
    """Hangs from its origin, so the game can swing it."""
    s = size
    parts = [lathe([(0, 0), (.10 * s, -.02 * s), (.17 * s, -.06 * s), (.21 * s, -.2 * s), (.235 * s, -.42 * s), (.30 * s, -.58 * s),
                    (.385 * s, -.68 * s), (.375 * s, -.72 * s), (.33 * s, -.68 * s), (.2 * s, -.4 * s), (0, -.2 * s)], "gloss_c08f3e", 28, (0, 0, -.12)),
             torus(.306 * s, .012 * s, (0, 0, -.12 - .575 * s), "gloss_c08f3e", segs=28, sides=6),
             torus(.212 * s, .010 * s, (0, 0, -.12 - .2 * s), "gloss_c08f3e", segs=28, sides=6),
             torus(.05, .018, (0, 0, -.07), "metal_26262b", (math.pi / 2, 0, 0), 12, 6),
             cyl(.014, .014, .62 * s, (0, 0, -.12 - .7 * s), "metal_26262b", segs=8),
             ball(.065 * s, (0, 0, -.12 - .72 * s), "metal_26262b", segs=12, rings=8)]
    ob = join(parts, name)
    return ob


def carillon():
    """A timber frame with four playable bells, waist-high steps in front."""
    for x in (-2.7, 0, 2.7):
        box((.26, .26, 3.3), (x, 0, 1.4), BEAM, wobble=.01, bevel=.03)
        box((.45, 1.5, .24), (x, 0, .05), BEAM, bevel=.03)
        for s in (-1, 1):
            box((.14, .14, 1.4), (x, s * .42, .62), BEAM, (s * .55, 0, 0), .02)
    box((6.4, .3, .28), (0, 0, 3.05), BEAM, wobble=.01, bevel=.03)
    for s in (-1, 1):
        ob = box((6.8, 1.0, .09), (0, 0, 0), "shingles", bevel=.02, grain=1)
        place(ob, (0, s * .42, 3.48), (s * -.62, 0, 0))
        sh = snow_sheet(6.9, 1.05, .2, nx=26, ny=6, droop=.1)
        place(sh, (0, 0, .04), (0, 0, 0 if s < 0 else math.pi))
        place(sh, (0, s * .42, 3.5), (s * -.62, 0, 0))
    tube([(-3.45, 0, 3.84), (0, 0, 3.88), (3.45, 0, 3.84)], .11, "snow", 8)
    keep = []
    for i, (x, s) in enumerate([(-2.0, 1.5), (-.75, 1.25), (.75, 1.05), (2.0, .88)]):
        b = bell(s, f"bell_{i}")
        b.location = (x, 0, 2.92)
        keep.append(b)
    for x in (-2.7, 0, 2.7):
        collider((.4, .6, 3.2), (x, 0, 1.5))
    return keep


def tower():
    """The Star Tower: an exterior stair spirals up to a gallery that holds the beacon."""
    H, R = 9.0, 4.0
    lathe([(R + .7, -1.5), (R + .55, .0), (R + .35, .5), (R + .1, .7), (R, 3), (R - .12, H - .4), (R + .1, H - .25), (R + .15, H)], "stone", 40)
    # Gallery deck
    G = 6.4
    # stairs: 300 degrees, entering at the front
    steps, a0, sweep = 50, -math.pi / 2 + .32, math.radians(292)
    r_in, r_out = R - .1, R + 1.95
    ramp_v, ramp_f = [], []
    a_end = a0 + sweep
    for i in range(steps):
        a = a0 + sweep * (i + .5) / steps
        z = (H + .16) * (i + 1) / steps
        da = sweep / steps * .56
        vs = []
        for zz in (z - .22, z):
            for (r, b) in ((r_in, -da), (r_out, -da), (r_out, da), (r_in, da)):
                vs.append((math.cos(a + b) * r, math.sin(a + b) * r, zz))
        ob = from_data(vs, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], "planks", smooth=False)
        modify(ob, "BEVEL", width=.02, segments=1)
        if i % 5 == 2:  # bracket and post
            box((1.9, .16, .16), (math.cos(a) * (R + .95), math.sin(a) * (R + .95), z - .3), BEAM, (0, 0, a))
            box((1.7, .13, .13), (math.cos(a) * (R + .8), math.sin(a) * (R + .8), z - .95), BEAM, (0, -.75, a))
            box((.12, .12, 1.35), (math.cos(a) * (r_out - .1), math.sin(a) * (r_out - .1), z + .5), BEAM)
    for i in range(-1, steps + 1):
        a = a0 + sweep * (i + .5) / steps
        z = (H + .16) * (i + 1) / steps
        base = len(ramp_v)
        ramp_v += [(math.cos(a) * (r_in - .4), math.sin(a) * (r_in - .4), z), (math.cos(a) * (r_out + .05), math.sin(a) * (r_out + .05), z),
                   (math.cos(a) * (r_out + .05), math.sin(a) * (r_out + .05), z + 1.6)]
        if i >= 0:
            p = base - 3
            ramp_f += [(p, p + 1, base + 1, base), (p + 1, p + 2, base + 2, base + 1), (p + 1, base + 1, base + 2, p + 2)]
    ob = from_data(ramp_v, ramp_f, None, smooth=False)
    ob.name = "ramp-colonly"
    rail = []
    for i in range(0, steps + 1, 2):
        a = a0 + sweep * (i + .5) / steps
        rail.append((math.cos(a) * (r_out - .1), math.sin(a) * (r_out - .1), (H + .16) * (i + 1) / steps + 1.05))
    tube(rail, .055, BEAM, 8)
    # Gallery opening where the stair arrives: the deck is cut over the last part of the climb.
    # The deck collider is a ring with that sector missing.
    dv, df = [], []
    gap0, gap1 = a_end - math.radians(100), a_end - .03
    n = 60
    for i in range(n + 1):
        a = gap1 + (TAU - (gap1 - gap0)) * i / n
        dv += [(math.cos(a) * .2, math.sin(a) * .2, H + .2), (math.cos(a) * (G - .1), math.sin(a) * (G - .1), H + .2)]
        if i:
            q = i * 2
            df.append((q - 2, q - 1, q + 1, q))
    sector = 24
    for i in range(sector + 1):  # inner part of the opening stays solid
        a = gap0 + (gap1 - gap0) * i / sector
        dv += [(math.cos(a) * .2, math.sin(a) * .2, H + .2), (math.cos(a) * (R - .1), math.sin(a) * (R - .1), H + .2)]
        if i:
            q = (n + 1 + i) * 2
            df.append((q - 2, q - 1, q + 1, q))
    ob = from_data(dv, df, None, smooth=False)
    ob.name = "deck-colonly"
    lo = [(x, y, H - .1) for x, y, _ in dv]
    from_data(dv + lo, df + [tuple(i + len(dv) for i in reversed(f)) for f in df], "planks", smooth=False)
    arc = [gap1 + (TAU - (gap1 - gap0)) * i / 60 for i in range(61)]
    tube([(math.cos(a) * G, math.sin(a) * G, H + .05) for a in arc], .16, BEAM, 8)
    for a in (gap0, gap1):
        tube([(math.cos(a) * r, math.sin(a) * r, H + .05) for r in (R - .1, G)], .14, BEAM, 8)
    for i in range(12):  # joists under the gallery
        a = gap1 + .15 + (TAU - (gap1 - gap0) - .3) * i / 11
        box((2.6, .16, .2), (math.cos(a) * 5.1, math.sin(a) * 5.1, H - .18), BEAM, (0, 0, a))
        box((2.6, .14, .14), (math.cos(a) * 4.9, math.sin(a) * 4.9, H - 1.0), BEAM, (0, -.75, a))
    # Railing + collider around the gallery and the stairwell
    wv, wf = [], []
    posts = 30
    for i in range(posts + 1):
        a = gap1 + .0 + (TAU - (gap1 - gap0)) * i / posts
        p = (math.cos(a) * (G - .22), math.sin(a) * (G - .22))
        box((.13, .13, 1.15), (*p, H + .7), BEAM)
        wv += [(*p, H), (*p, H + 2)]
        if i:
            q = i * 2
            wf += [(q - 2, q - 1, q + 1, q), (q, q + 1, q - 1, q - 2)]
    for zz, r in ((H + 1.25, .065), (H + .75, .04)):
        tube([(math.cos(gap1 + (TAU - (gap1 - gap0)) * i / 60) * (G - .22), math.sin(gap1 + (TAU - (gap1 - gap0)) * i / 60) * (G - .22), zz)
              for i in range(61)], r, BEAM, 8)
    ob = from_data(wv, wf, None, smooth=False)
    ob.name = "rail-colonly"
    collider_cyl(R + .05, H, (0, 0, -.2), 20)
    # Beacon pavilion on the deck
    for i in range(6):
        a = TAU * i / 6 + .2
        box((.26, .26, 3.4), (math.cos(a) * 2.5, math.sin(a) * 2.5, H + 1.8), BEAM, (0, 0, a), .03)
        collider((.3, .3, 3), (math.cos(a) * 2.5, math.sin(a) * 2.5, H + 1.7), (0, 0, a))
    torus(2.5, .16, (0, 0, H + 3.5), BEAM, segs=24, sides=8)
    lathe([(3.5, 0), (3.3, .18), (2.2, 1.35), (1.0, 3.0), (.1, 4.8), (0, 4.82)], "shingles_8fa3b8", 12, (0, 0, H + 3.45), sharp=20)
    lathe([(3.5, 0), (3.2, .02), (0, 1.0)], BEAM, 12, (0, 0, H + 3.43))
    lathe([(3.55, .04), (3.38, .3), (2.25, 1.5), (1.05, 3.15), (.35, 4.2), (0, 4.4)], "snow", 26, (0, 0, H + 3.46),
          wave=lambda a, t: 1 + .02 * math.sin(a * 7) - .03 * (t > .8))
    star(.75, (0, 0, H + 9.0), "gloss_e2b650", .3)
    cyl(.05, .04, .7, (0, 0, H + 8.0), "metal_26262b")
    lathe([(.95, 0), (.9, .14), (.6, .22), (.5, .75), (.62, .85), (.62, .92), (0, .92)], "stone", 24, (0, 0, H + .15))
    lathe([(0, .0), (.35, .02), (.85, .22), (1.05, .48), (1.0, .5), (.8, .32), (0, .12)], "gloss_b98a3c", 30, (0, 0, H + 1.05))
    collider_cyl(1.0, 1.5, (0, 0, H + .1))
    marker("beacon", (0, 0, H + 1.75))
    marker("top", (math.cos(a_end + .35) * 5.1, math.sin(a_end + .35) * 5.1, H + .3))
    marker("foot", (math.cos(a0 - .25) * 5.2, math.sin(a0 - .25) * 5.2, 0))
    # Door & slits
    box((1.3, .3, 2.1), (0, -R - .32, 1.05), "planks_5a3d2a", (-.06, 0, 0), .02)
    torus(.75, .14, (0, -R - .42, 2.05), "stone", (math.pi / 2, 0, 0), 20, 8, .5)
    for s in (-1, 1):
        box((.24, .4, 2.1), (s * .76, -R - .36, 1.05), "stone", bevel=.03)
    for k in range(5):
        a = -math.pi / 2 + k * 1.3 + .7
        z = 2.4 + k * 1.25
        r = R + .02
        box((.12, .3, .8), (math.cos(a) * r, math.sin(a) * r, z), "window", (0, 0, a), 0)
        box((.2, .5, .12), (math.cos(a) * r, math.sin(a) * r, z + .46), "stone", (0, 0, a), .02)
        box((.2, .5, .12), (math.cos(a) * r, math.sin(a) * r, z - .46), "stone", (0, 0, a), .02)
    # Snow on the deck, away from the walked ring
    for i in range(14):
        a = gap1 + (TAU - (gap1 - gap0)) * (i + .5) / 14
        ob = ball(1, (0, 0, 0), "snow", (.75, .3, .16), 12, 6)
        place(ob, (math.cos(a) * (G - .35), math.sin(a) * (G - .35), H + .2), (0, 0, a + math.pi / 2))


def ice_hut():
    w, d, h = 2.6, 3.0, 2.0
    box((w, d, h), (0, 0, h / 2 + .15), "planks", bevel=.02)
    gable_roof(w, d, h + .15, .62, .25)
    for e in (-1, 1):
        r = math.tan(.62) * w / 2
        y = e * (d / 2 - .04)
        from_data([(-w / 2, y - .04, h + .13), (w / 2, y - .04, h + .13), (0, y - .04, h + .15 + r), (-w / 2, y + .04, h + .13), (w / 2, y + .04, h + .13), (0, y + .04, h + .15 + r)],
                  [(0, 1, 2), (5, 4, 3)], "planks", smooth=False)
    for s in (-1, 1):
        box((.16, d + .7, .14), (s * w * .4, 0, .08), BEAM)
        for t in (-1, 1):
            box((.14, .14, h), (s * w / 2, t * d / 2, h / 2 + .15), BEAM)
    box((.85, .07, 1.75), (-.4, -d / 2 - .03, 1.02), "planks_4d7a8a")
    window(.65, -d / 2 - .02, 1.35, .5, .5, 0, None)
    window(w / 2 + .02, 0, 1.3, .7, .6, math.pi / 2, None)
    cyl(.09, .09, 1.3, (.7, .7, 2.3), "metal_26262b")
    cyl(.15, .02, .15, (.7, .7, 3.65), "metal_26262b")
    marker("smoke", (.7, .7, 3.8))
    collider((w + .1, d + .1, 3), (0, 0, 1.5))


def lamp_post():
    M = "metal_24272c"
    lathe([(.24, -.3), (.24, .1), (.17, .16), (.15, .4), (.09, .5), (.065, .8), (.05, 2.5), (.075, 2.55), (.075, 2.62), (.045, 2.68), (.04, 2.95), (0, 2.96)], M, 14)
    # Shepherd's-crook arm
    pts = [(0, 0, 2.6)] + [(0, -.32 + .32 * math.cos(a), 2.95 + .3 * math.sin(a)) for a in [math.pi * k / 8 for k in range(0, 9)]]
    tube(pts, .028, M, 8)
    torus(.1, .014, (0, -.14, 2.72), M, (0, math.pi / 2, 0), 16, 6)
    y, z = -.64, 2.42
    cyl(.01, .01, .16, (0, y, z + .38), M, segs=6)
    lantern_body(y, z, 1.0, M)
    snow_sheet(.3, .3, .1, (0, y, z + .33), nx=8, ny=8, droop=0)
    ball(.09, (0, 0, 2.97), "snow", (1, 1, .6), 10, 6)
    ob = ball(.45, (0, 0, -.1), "snow", (1, 1, .55), 16, 8)
    displace(ob, .06, 2)
    marker("flame", (0, y, z + .12))
    collider_cyl(.16, 2.6)


def lantern_body(y, z, s, M):
    """Hexagonal lantern, centred on (0, y, z)."""
    lathe([(0, 0), (.12 * s, 0), (.15 * s, .02 * s), (.15 * s, .05 * s), (0, .05 * s)], M, 6, (0, y, z - .02 * s), sharp=20)
    lathe([(.2 * s, .28 * s), (.19 * s, .31 * s), (.1 * s, .38 * s), (.04 * s, .42 * s), (.03 * s, .46 * s), (0, .46 * s)], M, 6, (0, y, z), sharp=20)
    lathe([(0, .29 * s), (.2 * s, .28 * s)], M, 6, (0, y, z), sharp=20)
    lathe([(.122 * s, .04 * s), (.155 * s, .285 * s)], "glass", 6, (0, y, z), sharp=20)
    for i in range(6):
        a = TAU * i / 6
        tube([(math.cos(a) * .13 * s, y + math.sin(a) * .13 * s, z + .03 * s), (math.cos(a) * .165 * s, y + math.sin(a) * .165 * s, z + .29 * s)], .01 * s, M, 5)
    cyl(.035 * s, .03 * s, .05 * s, (0, y, z + .03 * s), "cloth_efe6d0", segs=8, bevel=.005)


def main(which):
    if which in ("houses", "all"):
        specs = {
            "house_baker": dict(w=6.6, d=7.2, h=2.9, trim="wood_a8432f", door_col="planks_3f6b5c", sign="bread"),
            "house_toys": dict(w=6.0, d=6.6, h=5.2, pitch=.9, walls="plaster_e8d9b8", trim="wood_3d5f86", door_col="planks_b0762c", sign="horse", stories=2),
            "house_tall": dict(w=5.4, d=6.4, h=5.2, pitch=1.05, walls="plaster_d9a58a", trim="wood_5b6b3c", door_col="planks_5b6b3c", stories=2, chimney=(-1, .8)),
            "house_wide": dict(w=7.4, d=6.2, h=2.8, pitch=.82, walls="plaster_c9d3d6", trim="wood_7a2e3a", door_col="planks_7a2e3a", chimney=(1, -.5)),
            "house_smith": dict(w=6.0, d=6.0, h=2.8, pitch=.95, walls="stone", trim="wood_3a4048", door_col="planks_4d5560", sign="key", chimney=(-1, .6)),
            "cottage": dict(w=5.2, d=5.0, h=2.45, pitch=1.0, walls="plaster_efe2c6", trim="wood_a8432f", door_col="planks_a8432f"),
        }
        for i, (n, kw) in enumerate(specs.items()):
            reset(60 + i)
            house(**kw)
            export(n, "village")
    if which in ("civic", "all"):
        reset(70)
        chapel()
        export("chapel", "village")
        reset(71)
        keep = carillon()
        export("carillon", "village", keep)
        reset(72)
        tower()
        export("tower", "village")
        reset(73)
        ice_hut()
        export("ice_hut", "village")
        reset(74)
        lamp_post()
        export("lamp_post", "village")


if __name__ == "__main__":
    main(sys.argv[-1] if sys.argv[-1] in ("houses", "civic") else "all")
