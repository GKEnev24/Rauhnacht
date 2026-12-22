"""Trees, rocks and other natural props."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from kit import *


def frond(base, yaw, length, width, droop, lift, segs=5, mat="needles"):
    """One drooping fir branch: a ridged leaf with a saw-tooth outline."""
    verts, faces = [], []
    for i in range(segs * 2 + 1):
        t = i / (segs * 2)
        r = length * t
        z = lift * t * length - droop * (t ** 1.8) * length
        w = width * (1 - t) ** 0.75 * (0.35 + 0.65 * min(1, t * 4)) * (1.0 if i % 2 else 0.55)
        sag = w * 0.55
        verts += [(r - w * 0.35, -w, z - sag), (r, 0, z), (r - w * 0.35, w, z - sag)]
    for i in range(segs * 2):
        a = i * 3
        faces += [(a, a + 3, a + 4, a + 1), (a + 1, a + 4, a + 5, a + 2)]
    ob = from_data(verts, faces, mat)
    # The leaf lies along +X; UV grain should follow it.
    box_uv(ob, 0)
    return place(ob, base, (0, 0, yaw))


def fir(height, radius, layers, per, seed, trunk=0.16):
    rng.seed(seed)
    lean = Vector((rng.uniform(-.02, .02), rng.uniform(-.02, .02), 1))
    tube([lean * (height * t) + Vector((0, 0, -0.4 if t == 0 else 0)) for t in (0, .05, .3, .6, .98)],
         [trunk * 1.6, trunk * 1.15, trunk * .85, trunk * .5, 0.02], "bark", 9)
    for i in range(layers):
        t = i / (layers - 1)
        z = height * (0.13 + 0.80 * t ** 0.93)
        r = radius * (1 - t) ** 0.9 * rng.uniform(.92, 1.08) + 0.2
        n = max(6, round(per * (1 - t * 0.45)))
        phase = rng.random() * TAU
        for k in range(n):
            yaw = phase + TAU * k / n + rng.uniform(-.16, .16)
            ln = r * rng.uniform(.86, 1.12)
            frond(lean * z + Vector((0, 0, rng.uniform(-.1, .1) * r)), yaw, ln, ln * 0.30 + 0.05,
                  rng.uniform(.62, .82) + t * 0.25, 0.10 + t * 0.12, 4)
    # Leader shoot
    lathe([(0.16, height * .92), (0.08, height * .97), (0, height * 1.04)], "needles", 6, (lean.x * height * .95, lean.y * height * .95, 0))


def bare_tree(seed):
    rng.seed(seed)

    def grow(p, d, r, l, depth):
        pts, rad = [p], [r]
        for i in range(3):
            d = (d + Vector([rng.uniform(-.2, .2) for _ in range(3)]) + Vector((0, 0, .06))).normalized()
            pts.append(pts[-1] + d * l / 3)
            rad.append(r * (1 - .13 * (i + 1)))
        tube(pts, rad, "bark", max(4, 9 - depth * 2), caps=depth == 0)
        if depth < 4:
            for k in range(3 if depth < 2 else 2):
                ax = d.orthogonal().normalized()
                q = Matrix.Rotation(rng.random() * TAU, 3, d) @ ax
                nd = (d * rng.uniform(.65, 1.0) + q * rng.uniform(.5, .85)).normalized()
                grow(pts[-1 if k == 0 else rng.choice((2, 3))], nd, rad[-1] * .72, l * .74, depth + 1)

    grow(Vector((0, 0, -.3)), Vector((0, 0, 1)), .26, 2.3, 0)


def boulder(seed, size, flat=.7):
    rng.seed(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
    for _ in range(9):  # chisel flat facets
        n = Vector([rng.gauss(0, 1) for _ in range(3)]).normalized()
        d = rng.uniform(.62, .85)
        for v in bm.verts:
            o = v.co.dot(n) - d
            if o > 0:
                v.co -= n * o * .92
    me = bpy.data.meshes.new("rock")
    bm.to_mesh(me)
    bm.free()
    ob = link(me, "rock", "rock")
    displace(ob, .07, 2.2)
    me.transform(Matrix.Diagonal((size, size * rng.uniform(.7, 1), size * flat, 1)))
    me.transform(Matrix.Translation((0, 0, size * flat * .45)))
    me.set_sharp_from_angle(angle=math.radians(38))
    box_uv(ob)
    hull = ob.copy()
    hull.data = ob.data.copy()
    bpy.context.collection.objects.link(hull)
    modify(hull, "DECIMATE", ratio=.05)
    hull.data.materials.clear()
    hull.name = "rock-convcolonly"
    return ob


def main():
    for i, (h, r, l, p) in enumerate([(9.5, 2.5, 16, 12), (7.2, 2.2, 13, 11), (12.5, 2.9, 20, 12), (3.4, 1.25, 9, 9)]):
        reset()
        fir(h, r, l, p, 11 + i, .11 + h * .012)
        export(f"fir_{i}", "nature")
    for i in range(2):
        reset()
        bare_tree(31 + i)
        export(f"bare_{i}", "nature")
    for i, (s, f) in enumerate([(1.0, .75), (1.7, .6), (2.6, 1.05), (.45, .7)]):
        reset()
        boulder(41 + i, s, f)
        export(f"rock_{i}", "nature")

    reset(51)  # fallen log
    tube([(-1.8, 0, .28), (-.6, .06, .3), (.7, -.03, .27), (1.9, .05, .3)], [.34, .31, .29, .26], "bark", 14)
    for x in (-1.81, 1.91):
        cyl(.3 if x < 0 else .23, .3 if x < 0 else .23, .03, (x - .015, 0 if x < 0 else .05, .28), "wood", (0, math.pi / 2, 0), 14, .004)
    tube([(.4, 0, .4), (.6, .3, .75), (.62, .42, .95)], [.09, .06, .03], "bark", 7)
    snow_sheet(3.3, .46, .15, (0, .02, .52), nx=16)
    collider((3.7, .6, .6), (0, 0, .3))
    export("log", "nature")

    reset(52)  # stump
    lathe([(0, .5), (.27, .5), (.31, .47), (.33, .25), (.44, .05), (.55, -.15)], "bark", 16,
          wave=lambda a, t: 1 + .09 * math.sin(a * 5 + 1) * (0.3 + t))
    cyl(.3, .3, .03, (0, 0, .485), "wood", segs=16, bevel=.004)
    ball(.29, (0.03, 0, .5), "snow", (1, .95, .4), 14, 8)
    collider_cyl(.4, .5)
    export("stump", "nature")

    reset(53)  # snowdrift mound
    ob = ball(1, (0, 0, -.12), "snow", (1.9, 1.15, .55), 28, 14)
    displace(ob, .10, 1.1)
    export("drift", "nature")

    for i in range(2):  # icicle clusters, hung from their origin
        reset(54 + i)
        for k in range(9):
            x = -0.8 + k * .2 + rng.uniform(-.05, .05)
            l = rng.uniform(.12, .5)
            lathe([(.035, 0.03), (.032, -.02), (.018, -l * .6), (0, -l)], "ice", 6, (x, 0, 0))
        export(f"icicles_{i}", "nature")


if __name__ == "__main__":
    main()
