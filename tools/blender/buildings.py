"""Everything built by people in Kaltental: houses, church, abbey, smithy, shrines, fences, mine timbers, and the caves.

Material slots are named after game/assets/materials. UVs are in metres. blender -b -P tools/blender/buildings.py
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).parent))
import skel

OUT = skel.GAME / "assets" / "buildings"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_homefile(use_empty=True)
rng = np.random.default_rng(12)


class Kit:
    def __init__(self, name):
        self.name, self.bm, self.mats = name, bmesh.new(), []

    def mat(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def poly(self, pts, m, smooth=False):
        try:
            f = self.bm.faces.new([self.bm.verts.new(Vector(p)) for p in pts])
        except ValueError:
            return
        f.material_index, f.smooth = self.mat(m), smooth

    def box(self, at, size, m, rot=0.0, tilt=(0, 0), bevel=None, jitter=0.0):
        """at is the middle of the box. rot turns around z, tilt around x and y. Timber and stone have worn edges unless told otherwise."""
        if bevel is None:
            bevel = min(.022, min(size) * .12) if m.removesuffix("_in") in ("beam", "stone", "flag") and min(size) > .1 else 0
        r = Matrix.Translation(at) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y")
        x, y, z = (s / 2 for s in size)
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1)
        for v in b.verts:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(rng.normal(0, jitter, 3) if jitter else (0, 0, 0))
        if bevel:
            bmesh.ops.bevel(b, geom=b.edges[:], offset=bevel, segments=1, affect="EDGES")
        self.take(b, r, m)

    def take(self, b, r, m, smooth=False):
        k = self.mat(m)
        vs = {v: self.bm.verts.new(r @ v.co) for v in b.verts}
        for f in b.faces:
            try:
                g = self.bm.faces.new([vs[v] for v in f.verts])
            except ValueError:
                continue
            g.material_index, g.smooth = k, smooth
        b.free()

    def beam(self, a, b, w, m="beam", h=None):
        a, b = Vector(a), Vector(b)
        d = b - a
        q = d.to_track_quat("Y", "Z").to_matrix().to_4x4()
        c = bmesh.new()
        bmesh.ops.create_cube(c, size=1)
        for v in c.verts:
            v.co = Vector((v.co.x * w, v.co.y * d.length, v.co.z * (h or w)))
        bmesh.ops.bevel(c, geom=c.edges[:], offset=min(w, h or w) * .12, segments=1, affect="EDGES")
        self.take(c, Matrix.Translation((a + b) / 2) @ q, m)

    def lathe(self, at, prof, m, seg=16, smooth=True, squash=1):
        for i in range(len(prof) - 1):
            for k in range(seg):
                a, b = k / seg * math.tau, (k + 1) / seg * math.tau
                p = [(prof[i][0], a, prof[i][1]), (prof[i][0], b, prof[i][1]), (prof[i + 1][0], b, prof[i + 1][1]), (prof[i + 1][0], a, prof[i + 1][1])]
                q = [(at[0] + r * math.cos(t), at[1] + r * math.sin(t) * squash, at[2] + z) for r, t, z in p]
                if prof[i][0] < 1e-4:
                    q = q[1:]
                elif prof[i + 1][0] < 1e-4:
                    q = q[:3]
                self.poly(q, m, smooth)

    def wall(self, a, b, z0, z1, t, m, holes=()):
        """A wall from a to b (2D) with rectangular holes (along, bottom, width, height)."""
        a, b = np.array(a, float), np.array(b, float)
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        rot = math.atan2(d[1], d[0])
        put = lambda s0, s1, q0, q1: self.box((*(a + d * (s0 + s1) / 2), (q0 + q1) / 2), (s1 - s0, t, q1 - q0), m, rot, bevel=0) if s1 - s0 > .01 and q1 - q0 > .01 else None
        s = 0
        for c, bot, w, h in sorted(holes):
            put(s, c - w / 2, z0, z1)
            put(c - w / 2, c + w / 2, z0, z0 + bot)
            put(c - w / 2, c + w / 2, z0 + bot + h, z1)
            s = c + w / 2
        put(s, L, z0, z1)

    def window(self, at, rot, w, h, lit=True, shutters=True):
        r = Matrix.Translation(at) @ Matrix.Rotation(rot, 4, "Z")
        P = lambda x, y, z: r @ Vector((x, y, z))
        self.poly([P(-w / 2, .04, 0), P(w / 2, .04, 0), P(w / 2, .04, h), P(-w / 2, .04, h)], "glass_lit" if lit else "glass")
        for x in (-w / 2, 0, w / 2):
            self.box(P(x, -.05, h / 2), (.06 if x else .035, .12, h + .08), "beam", rot)
        for z in (0, h * .55, h):
            self.box(P(0, -.05, z), (w + .1, .12, .07 if z in (0, h) else .035), "beam", rot)
        self.box(P(0, -.16, -.06), (w + .3, .24, .06), "beam", rot)
        self.box(P(0, -.17, .0), (w + .26, .2, .09), "snow", rot, bevel=.03)
        if shutters:
            for q in (-1, 1):
                self.box(P(q * (w * .5 + .27), -.17, h / 2), (.46, .045, h + .06), "plank", rot + q * .16)

    def door(self, at, rot, w=1.05, h=2.1, m="plank"):
        r = Matrix.Translation(at) @ Matrix.Rotation(rot, 4, "Z")
        self.box(r @ Vector((0, .02, h / 2)), (w, .07, h), m, rot)
        for z in (.35, h - .35):
            self.box(r @ Vector((0, -.03, z)), (w * .92, .03, .07), "iron", rot)
        self.box(r @ Vector((w * .36, -.06, h * .48)), (.05, .08, .16), "iron", rot)
        self.frame(at, rot, w, h)

    def frame(self, at, rot, w, h):
        r = Matrix.Translation(at) @ Matrix.Rotation(rot, 4, "Z")
        for q in (-1, 1):
            self.box(r @ Vector((q * (w / 2 + .08), -.04, h / 2)), (.18, .34, h), "beam", rot)
        self.box(r @ Vector((0, -.04, h + .09)), (w + .5, .36, .2), "beam", rot)

    def roof(self, w, d, z, rise, over, m="shake", snow=.22, t=.14, at=(0, 0), icicles=True):
        """A gable roof, ridge along x, with rafters, a snow blanket and icicles."""
        cx, cy = at
        hw, hd = w / 2 + over, d / 2 + over
        ang = math.atan2(rise, d / 2)
        drop = over * math.tan(ang)
        for q in (-1, 1):
            a, b = Vector((0, cy, z + rise)), Vector((0, cy + q * hd, z - drop))
            nrm = Vector((0, q * math.sin(ang), math.cos(ang)))
            for x0 in np.linspace(-hw + .1, hw - .1, max(3, int(w / 1.4))):
                self.beam((cx + x0, a.y, a.z - .1), (cx + x0, b.y, b.z - .1), .13)
            P = lambda x, s, h: Vector((cx + x, 0, 0)) + a.lerp(b, s) + nrm * h
            c = [P(-hw, 0, 0), P(hw, 0, 0), P(hw, 1, 0), P(-hw, 1, 0)]
            u = [P(-hw, -.0, t), P(hw, -.0, t), P(hw, 1, t), P(-hw, 1, t)]
            self.poly(u if q < 0 else u[::-1], m)
            self.poly(c[::-1] if q < 0 else c, "plank_old")
            self.poly([c[3], c[2], u[2], u[3]] if q < 0 else [c[2], c[3], u[3], u[2]], "beam")
            for e, i, j in ((-1, 0, 3), (1, 1, 2)):
                self.poly([c[i], c[j], u[j], u[i]] if e * q > 0 else [c[j], c[i], u[i], u[j]], "beam")
            if snow:
                nx, ns = max(6, int(w / .55)), 9
                seed = Vector((cx * 3.1 + w, q * 7.7, d))
                g = [[None] * (nx + 1) for _ in range(ns + 1)]
                for i in range(ns + 1):
                    for j in range(nx + 1):
                        s_, x = i / ns, (j / nx * 2 - 1)
                        ed = min(1, (1 - abs(x)) * hw / .3) ** .5 * (min(1, (1 - s_) * hd / .3) ** .5 if i > ns / 2 else 1)
                        n = noise.noise(Vector((x * hw * .5, s_ * hd * .6, 0)) + seed)
                        g[i][j] = P(x * (hw + .05), s_ * 1.02, t + max(.015, snow * ed * (1 + n * .55)))
                for i in range(ns):
                    for j in range(nx):
                        f = [g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j]]
                        self.poly(f if q < 0 else f[::-1], "snow", True)
                if icicles:
                    for x in np.arange(-hw + .1, hw, .17):
                        if rng.random() < .62:
                            p, L = P(x, 1, .02), rng.gamma(2, .11) + .06
                            r_ = .006 + L * .017
                            self.lathe((p.x, p.y, p.z - L), [(0, 0), (r_ * .32, L * .28), (r_ * .5, L * .5), (r_ * .85, L * .8), (r_ * 1.7, L)], "ice_clear", 6)

    def gable(self, w, d, z, rise, t, m, x):
        hd = d / 2
        for s in (x - t / 2, x + t / 2):
            f = [(s, -hd, z), (s, hd, z), (s, 0, z + rise)]
            self.poly(f if s > x else f[::-1], m)

    def chimney(self, x, y, z0, z1, s=.75):
        self.box((x, y, (z0 + z1) / 2), (s, s, z1 - z0), "stone")
        self.box((x, y, z1 + .06), (s + .18, s + .18, .14), "stone")
        self.box((x, y, z1 + .2), (s + .08, s + .08, .16), "snow", bevel=.05)

    def done(self):
        bm = self.bm
        uv = bm.loops.layers.uv.new("UVMap")
        bm.normal_update()
        wood = {i for i, m in enumerate(self.mats) if m.removesuffix("_in") in ("beam", "plank", "plank_old", "siding", "pit_beam", "pit_plank")}
        # That one picture has its boards upright, the others lying
        upright = {i for i, m in enumerate(self.mats) if m.removesuffix("_in") in ("beam", "plank_old", "pit_beam", "pit_plank")}
        for f in bm.faces:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            L = max(f.edges, key=lambda e: e.calc_length())
            ld = (L.verts[1].co - L.verts[0].co).normalized()
            for l in f.loops:
                c = l.vert.co
                if f.material_index in wood and abs(n.dot(ld)) < .1:
                    s_ = n.cross(ld)
                    l[uv].uv = (c.dot(s_), c.dot(ld)) if f.material_index in upright else (c.dot(ld), c.dot(s_))
                elif abs(n.z) > .95:
                    l[uv].uv = (c.x, c.y)
                else:
                    t = Vector((-n.y, n.x, 0)).normalized()
                    l[uv].uv = (c.dot(t), c.dot(n.cross(t)))
        # Cloth and other soft things are one skin, lit smoothly
        bmesh.ops.remove_doubles(bm, verts=list({v for f in bm.faces if f.smooth for v in f.verts}), dist=.0005)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        for m in self.mats:
            me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        print("BUILT", self.name, sum(len(p.vertices) - 2 for p in me.polygons))
        return o


def house(name, w, d, h1, h2, rise, base="stone", upper="siding", balcony=False, open_door=False, lit=.6, roof="shake", inside=False):
    k = Kit(name)
    t = .34
    X, Y = w / 2, d / 2
    fl = .45
    sides = [((-X, -Y), (X, -Y), 0), ((X, -Y), (X, Y), math.pi / 2), ((X, Y), (-X, Y), math.pi), ((-X, Y), (-X, -Y), -math.pi / 2)]
    k.box((0, 0, fl / 2 - 1.2), (w + .5, d + .5, fl + 2.4), "stone")
    k.box((0, 0, fl + .02), (w - .1, d - .1, .06), "plank_in" if open_door else "plank")
    for i, (a, b, rot) in enumerate(sides):
        L = math.dist(a, b)
        dirv = np.array([(b[0] - a[0]) / L, (b[1] - a[1]) / L])
        for level, (z0, z1, m) in enumerate(((fl, fl + h1, base), (fl + h1, fl + h1 + h2, upper))):
            if z1 - z0 < .5:
                continue
            holes = []
            n = max(1, int(L / 2.7))
            for j in range(n):
                c = (j + .5) * L / n
                if i == 0 and level == 0 and j == n // 2:
                    holes.append((c, 0, 1.1, 2.12))
                    p = np.array(a) + dirv * c
                    if open_door:
                        k.frame((*p, z0), rot, 1.1, 2.1)
                    else:
                        k.door((*p, z0), rot, 1.05, 2.1)
                    k.box((p[0], p[1] - .8, fl - .12), (1.8, 1.0, .22), "stone")
                    k.box((p[0], p[1] - 1.3, fl - .32), (2.0, .7, .24), "stone")
                elif i % 2 == 0 or level == 1 or j == 0:
                    holes.append((c, .92, .85, 1.0))
                    p = np.array(a) + dirv * c
                    k.window((*p, z0 + .92), rot, .85, 1.0, rng.random() < lit)
            k.wall(a, b, z0, z1, t, m, holes)
        for q in (a, b):
            k.box((q[0], q[1], fl + h1 + h2 / 2), (.42, .42, h2), "beam") if h2 > .5 else None
    if h2 > .5:
        for a, b, rot in sides:
            k.beam((*a, fl + h1), (*b, fl + h1), .3)
        k.box((0, 0, fl + h1), (w - .2, d - .2, .16), "plank_old")
        for x in np.linspace(-X + .8, X - .8, max(2, int(w / 1.6))):
            k.beam((x, -Y + .1, fl + h1 - .16), (x, Y - .1, fl + h1 - .16), .18)
    z = fl + h1 + h2
    for x in (-X, X):
        k.gable(w, d, z, rise, t, upper if h2 > .5 else "siding", x)
        k.beam((x * 1.02, -Y, z), (x * 1.02, Y, z), .22)
        k.beam((x * 1.02, 0, z), (x * 1.02, 0, z + rise), .2)
    k.window((X + t / 2 - .06, 0, z + .5), math.pi / 2, .6, .7, rng.random() < lit, False)
    if balcony:
        zb = fl + h1
        for x in np.linspace(-X, X, 5):
            k.beam((x, -Y, zb - .55), (x, -Y - 1.15, zb - .06), .13)
            k.beam((x, -Y - 1.1, zb), (x, -Y - 1.1, zb + 1.0), .1)
        k.box((0, -Y - .6, zb), (w + .2, 1.25, .08), "plank")
        k.beam((-X, -Y - 1.1, zb + 1.0), (X, -Y - 1.1, zb + 1.0), .12)
        for x in np.arange(-X + .15, X, .24):
            k.box((x, -Y - 1.1, zb + .52), (.17, .035, .82), "plank_old")
        k.box((0, -Y - 1.1, zb + 1.1), (w, .2, .12), "snow", bevel=.04)
    k.roof(w, d, z, rise, .85, roof)
    k.chimney(X * .45, Y * .35, z + rise * .4, z + rise + .8)
    return k


house("house_a", 8, 6.5, 2.6, 2.4, 2.6, "plaster", "siding", True).done()
house("house_b", 6.5, 6, 2.5, 0, 2.7, "stone", "siding").done()
house("house_c", 9.5, 7, 2.7, 2.5, 3.0, "stone", "plaster", True, lit=.4).done()
house("house_d", 7, 7.5, 2.6, 2.3, 2.9, "plaster", "siding", False, lit=.3).done()
house("inn", 13, 9, 3.0, 2.7, 3.6, "plaster", "siding", True, lit=.95).done()
house("manor", 15, 10, 3.6, 3.4, 4.2, "stone", "stone", True, lit=.8, roof="slate").done()
k = house("farm", 9, 7, 2.7, 0, 3.2, "plaster", "siding", open_door=True, lit=0)
# Whatever ends in _in is under a roof: no snow lies on it
k.box((0, 0, 3.17), (8.7, 6.7, .12), "plank_old_in")
for x in (-3, -1, 1, 3):
    k.beam((x, -3.4, 3.02), (x, 3.4, 3.02), .2, "beam_in")
k.wall((1.2, -.2), (1.2, 3.35), .45, 3.15, .16, "siding_in", [(1.4, 0, 1.0, 2.05)])
k.done()

# What lies on Liesl's bed (0.86 by 1.9, on the slats), its head towards +y
k = Kit("bedding")
k.box((0, 0, .07), (.82, 1.84, .16), "linen_in", bevel=.05, jitter=.006)
k.box((0, .72, .20), (.62, .36, .13), "linen_in", rot=.05, bevel=.055, jitter=.008)
for i in range(3):
    k.box((.01 * i, -.55 + .008 * i, .18 + i * .05), (.70 - .015 * i, .46 - .01 * i, .052), "wool_in", rot=.03 * (i - 1), bevel=.022, jitter=.004)
k.done()

# A goat's hide before the stove
k = Kit("hide")
pts = [(math.cos(a) * (.82 + .16 * math.cos(4 * a + .4) + rng.uniform(-.03, .03)), math.sin(a) * (.60 + .12 * math.cos(4 * a + .4) + rng.uniform(-.03, .03))) for a in np.linspace(0, math.tau, 40, endpoint=False)]
for i in range(40):
    p, q = pts[i], pts[(i + 1) % 40]
    k.poly([(0, 0, .022), (p[0] * .9, p[1] * .9, .020), (q[0] * .9, q[1] * .9, .020)], "hide_in", True)
    k.poly([(p[0] * .9, p[1] * .9, .020), (*p, .002), (*q, .002), (q[0] * .9, q[1] * .9, .020)], "hide_in", True)
k.done()

k = Kit("ruin")
for a, b, h, holes in (((-4, -3), (4, -3), 2.3, [(4, 0, 1.2, 2.2)]), ((4, -3), (4, 3), 1.5, []), ((4, 3), (-1, 3), 2.7, [(2, .9, .8, 1.0)]), ((-4, 3), (-4, -3), 1.1, [])):
    k.wall(a, b, -1, h, .4, "stone", [(c, q + 1, w, g) for c, q, w, g in holes])
for i in range(9):
    x, y = rng.uniform(-4, 4), rng.uniform(-3, 3)
    a = rng.uniform(0, 3)
    k.beam((x, y, .1), (x + math.cos(a) * 3, y + math.sin(a) * 3, rng.uniform(.1, 2.4)), .22, "charred")
k.done()

k = Kit("smithy")
for x in (-3.5, 0, 3.5):
    for y in (-2.6, 2.6):
        k.beam((x, y, -1), (x, y, 3), .26)
        k.beam((x, y, 2.2), (x + (.8 if x <= 0 else -.8), y, 3), .15)
k.wall((-3.5, 2.6), (3.5, 2.6), -1, 3, .3, "stone")
k.wall((-3.5, -2.6), (-3.5, 2.6), -1, 3, .3, "stone")
for y in (-2.6, 2.6):
    k.beam((-3.9, y, 3), (3.9, y, 3), .26)
k.box((0, 0, -.45), (7.6, 5.8, 1.1), "flag")
k.box((-1.6, 1.7, .55), (2.2, 1.4, 1.0), "stone")
k.box((-1.6, 1.7, 1.07), (1.5, .9, .08), "coals")
k.box((-1.6, 2.15, 2.6), (2.0, .7, 1.4), "stone")
k.chimney(-1.6, 2.1, 3.2, 6.2, .95)
k.lathe((1.0, -.4, .1), [(.34, 0), (.36, .5), (.33, .52), (0, .52)], "beam", 12)
k.box((1.0, -.4, .74), (.26, .62, .13), "iron", bevel=.02)
k.box((1.0, -.4, .66), (.16, .34, .1), "iron")
k.lathe((1.0, -.86, .72), [(0, -.02), (.05, .0), (.055, .07), (0, .08)], "iron", 8)
k.box((2.6, 2.1, .9), (1.6, .6, .1), "plank")
for x in (1.95, 3.25):
    k.box((x, 2.1, .45), (.12, .5, .9), "beam")
k.roof(7.4, 5.6, 3.1, 2.3, .7)
k.done()

k = Kit("church")
k.box((0, 0, -.5), (9, 17, 1.6), "stone")
for a, b, n in (((-4, -8), (4, -8), 0), ((4, -8), (4, 8), 4), ((4, 8), (-4, 8), 0), ((-4, 8), (-4, -8), 4)):
    L = math.dist(a, b)
    hs = [((j + .5) * L / n, 1.9, .9, 3.0) for j in range(n)] if n else [(4, 0, 1.7, 2.9)] if a[1] < 0 else []
    k.wall(a, b, .3, 6.6, .55, "plaster", hs)
    d = Vector((b[0] - a[0], b[1] - a[1], 0)).normalized()
    for c, bo, w_, h_ in hs[: n or 0]:
        p = Vector((*a, 0)) + d * c
        k.window((p.x, p.y, .3 + bo), math.atan2(d.y, d.x), .9, 3.0, True, False)
k.door((0, -8.05, .3), 0, 1.65, 2.85)
k.box((0, -9, .05), (3.4, 1.8, .5), "stone")
for x in (-4.3, 4.3):
    for y in (-8, -4, 0, 4, 8):
        k.box((x, y, 2.4), (.7, .8, 5), "stone")
# the ridge runs down the nave
r = Kit("tmp")
r.roof(16, 8, 6.6, 5.2, .5, "slate", .2)
r.gable(16, 8, 6.6, 5.2, .5, "plaster", -7.9)
r.gable(16, 8, 6.6, 5.2, .5, "plaster", 7.9)
for f in r.bm.faces:
    k.poly([Vector((-v.co.y, v.co.x, v.co.z)) for v in f.verts], r.mats[f.material_index], f.smooth)
k.box((0, -8.6, 8), (4.2, 4.2, 16.5), "plaster")
for q in (-1, 1):
    for x, y, rot in ((q * 2.16, -8.6, math.pi / 2), (0, -8.6 + q * 2.16, 0)):
        k.box((x, y, 13.4), (1.3, .1, 2.2), "void", rot)
        k.box((x, y, 14.6), (1.7, .26, .22), "stone", rot)
        k.box((x, y, 12.2), (1.7, .3, .2), "stone", rot)
k.box((0, -8.6, 16.3), (4.8, 4.8, .3), "stone")
# Dressed stones up the corners of the tower and the nave, ledges round it, and snow on all of them
for x, y, sx, sy, top in [(q * 2.1, -8.6 + p * 2.1, q, p, 16.0) for q in (-1, 1) for p in (-1, 1)] + [(q * 4.27, 8.27, q, 1, 6.4) for q in (-1, 1)]:
    z, i = .6, 0
    while z < top:
        a, b = (.86, .50) if i % 2 else (.50, .86)
        k.box((x - sx * (a / 2 - .06), y - sy * (b / 2 - .06), z), (a, b, .44), "stone", bevel=.03)
        z, i = z + .46, i + 1
for z in (5.6, 10.9):
    k.box((0, -8.6, z), (4.62, 4.62, .22), "stone", bevel=.05)
    k.box((0, -8.6, z + .15), (4.52, 4.52, .10), "snow", bevel=.045)
k.box((0, -8.6, 16.5), (4.7, 4.7, .14), "snow", bevel=.06)
for x in (-4.42, 4.42):
    for y in (-8, -4, 0, 4, 8):
        k.box((x * 1.03, y, 1.2), (1.0, .96, 2.4), "stone", bevel=.05)
        k.box((x * 1.03, y, 2.45), (.94, .90, .13), "snow", bevel=.055)
        k.box((x * .985, y, 4.95), (.78, .88, .13), "snow", bevel=.055)
# The choir, round and lower than the nave
k.lathe((0, 8.1, -.5), [(3.35, 0), (3.35, 1.3), (3.15, 1.45), (3.15, 6.0), (3.4, 6.1), (3.4, 6.35)], "plaster", 24, False)
k.lathe((0, 8.1, 5.85), [(3.55, 0), (.0, 2.7)], "slate", 24, False)
k.lathe((0, 8.1, 5.93), [(3.6, -.05), (3.5, .10), (2.2, 1.18), (0, 2.85)], "snow", 24)
for a in (.62, math.pi / 2, math.pi - .62):
    p = (math.cos(a) * 3.17, 8.1 + math.sin(a) * 3.17, 2.0)
    k.window(p, a + math.pi / 2, .8, 2.6, True, False)
k.lathe((0, -8.6, 16.4), [(2.5, 0), (2.6, .5), (2.9, 1.3), (2.6, 2.4), (1.5, 3.4), (.8, 4.0), (.75, 4.4), (1.05, 4.9), (.5, 5.8), (.08, 7.6), (0, 7.7)], "slate", 20)
k.lathe((0, -8.6, 16.43), [(2.92, 1.35), (2.86, 1.72), (2.55, 2.5), (1.6, 3.38), (.86, 3.98)], "snow", 20)
k.box((0, -8.6, 24.7), (.09, .09, 1.6), "iron")
k.box((0, -8.6, 24.9), (.8, .09, .09), "iron")
k.done()

k = Kit("drowned_church")
k.box((0, 0, 1.5), (4.2, 4.2, 13), "stone", tilt=(.10, .06))
k.lathe((.75, -.75, 7.6), [(2.6, 0), (1.9, 2.6), (.6, 6.4), (.06, 8.4), (0, 8.5)], "slate", 8, False)
k.box((.4, -2.65, 5.0), (1.2, .5, 2.1), "void", tilt=(.10, .06))
k.box((-2.0, -.3, 5.0), (.4, 1.2, 2.1), "void", tilt=(.10, .06))
for i in range(5):
    k.beam((-5 + i * .4, 5 + i * 2.6, -1), (0, 5 + i * 2.6, 2.6 - i * .25), .3, "charred")
    k.beam((5 - i * .4, 5 + i * 2.6, -1), (0, 5 + i * 2.6, 2.6 - i * .25), .3, "charred")
k.beam((0, 4, 2.6), (0, 17, 1.4), .3, "charred")
k.done()

k = Kit("shrine")
k.box((0, 0, -.5), (3.4, 3.4, 1.4), "stone")
k.box((0, 0, .28), (3.0, 3.0, .2), "flag")
for x in (-1.1, 1.1):
    for y in (-1.1, 1.1):
        k.beam((x, y, .3), (x, y, 3.3), .22)
        k.beam((x, y, 2.6), (x * .3, y, 3.3), .13)
for y in (-1.1, 1.1):
    k.beam((-1.5, y, 3.3), (1.5, y, 3.3), .22)
    k.beam((y, -1.5, 3.35), (y, 1.5, 3.35), .2)
k.beam((-1.3, 0, 3.4), (1.3, 0, 3.4), .24)
k.roof(3.0, 3.0, 3.45, 1.7, .45, snow=.26)
k.lathe((0, 0, 2.15), [(.06, 1.02), (.2, 1.0), (.3, .8), (.33, .45), (.4, .12), (.46, .0), (.42, .0), (.3, .3), (0, .8)], "brass", 20)
k.box((0, 0, 3.24), (.14, .5, .16), "iron")
k.lathe((0, 0, 1.95), [(0, 0), (.06, .05), (.05, .14), (.02, .3), (0, .3)], "iron", 8)
k.box((0, .95, .75), (1.5, .5, .7), "stone")
k.box((0, .95, 1.12), (1.65, .62, .08), "stone")
for x in (-.55, -.3, .35, .6):
    k.lathe((x, .95, 1.16), [(.045, 0), (.04, rng.uniform(.1, .22)), (0, .23)], "wax", 8)
k.done()

k = Kit("fence")
for x in (-2, 0, 2):
    k.beam((x, 0, -.8), (x + rng.normal(0, .03), 0, 1.15), .13, "beam")
for z in (.45, .9):
    k.beam((-2.1, .06, z + rng.normal(0, .03)), (2.1, .06, z + rng.normal(0, .04)), .1, "plank_old", .07)
k.box((0, .06, .98), (4, .12, .07), "snow", bevel=.025)
k.done()

k = Kit("stone_wall")
k.box((0, 0, -.1), (4.1, .55, 2.0), "stone", jitter=.02)
k.box((0, 0, .96), (4.1, .6, .16), "snow", bevel=.06)
k.done()

k = Kit("palisade")
for x in np.arange(-2, 2, .27):
    h = rng.uniform(2.6, 3.1)
    k.lathe((x + .13, rng.normal(0, .03), -.8), [(.14, 0), (.13, h), (0, h + .55)], "bark", 7, True)
k.beam((-2, .18, 1.5), (2, .18, 1.5), .12)
k.done()

k = Kit("spikes")
for i, x in enumerate(np.linspace(-1.5, 1.5, 6)):
    q = 1 if i % 2 else -1
    k.beam((x, -q * .5, -.1), (x + .05, q * .75, 1.35), .1, "bark")
k.beam((-1.8, 0, .6), (1.8, 0, .6), .14, "bark")
k.done()

k = Kit("tent")
k.beam((0, -1.5, 0), (0, -1.5, 2.1), .09)
k.beam((0, 1.5, 0), (0, 1.5, 2.1), .09)
k.beam((0, -1.7, 2.1), (0, 1.7, 2.1), .08)
for q in (-1, 1):
    g = [[(q * 1.7 * s, -1.7 + 3.4 * j / 6, 2.12 - 2.1 * s - .22 * math.sin(s * math.pi) * (.6 + .4 * math.sin(j * 1.7))) for j in range(7)] for s in np.linspace(0, 1, 6)]
    for i in range(5):
        for j in range(6):
            f = [g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j]]
            k.poly(f, "hide", True)
k.done()

k = Kit("effigy")
k.beam((0, 0, -.8), (0, 0, 3.6), .2, "bark")
k.beam((-1.1, 0, 2.5), (1.1, 0, 2.7), .13, "bark")
for x, l in ((-1, .9), (-.55, 1.4), (.6, 1.2), (1.0, .7)):
    k.beam((x, 0, 2.55), (x, 0, 2.55 - l), .025, "rope")
    k.lathe((x, 0, 2.55 - l - .2), [(.03, .2), (.08, .16), (.1, .02), (.08, 0)], "brass", 10)
for a in range(9):
    t = a / 9 * math.tau
    k.beam((math.cos(t) * .9, math.sin(t) * .9, -.1), (math.cos(t) * .14, math.sin(t) * .14, 1.2), .07, "bark")
k.done()

k = Kit("cage")
for i in range(12):
    a = i / 12 * math.tau
    pts = [(math.cos(a) * r, math.sin(a) * r, z) for r, z in ((.5, 0), (.62, .7), (.55, 1.4), (.12, 1.95))]
    for p, q in zip(pts, pts[1:]):
        k.beam(p, q, .035, "rust")
for r, z in ((.52, .05), (.63, .75), (.55, 1.4)):
    for i in range(12):
        a, b = i / 12 * math.tau, (i + 1) / 12 * math.tau
        k.beam((math.cos(a) * r, math.sin(a) * r, z), (math.cos(b) * r, math.sin(b) * r, z), .05, "rust")
k.lathe((0, 0, 0), [(0, 0), (.52, 0), (.52, .05), (0, .05)], "rust", 12, False)
k.beam((0, 0, 1.9), (0, 0, 5), .04, "iron")
k.done()

k = Kit("grave")
k.beam((0, 0, -.5), (.03, 0, 1.25), .12, "beam")
k.beam((-.36, 0, .85), (.36, 0, .88), .1, "beam")
for q in (-1, 1):
    k.beam((q * .4, 0, .95), (0, 0, 1.4), .05, "beam", .18)
k.box((0, .75, .03), (.7, 1.6, .34), "snow", bevel=.12)
k.done()

k = Kit("woodpile")
# Round and split logs lying close, both ends sawn; the snow lies on top only
for r in range(6):
    for c in range(12 - r % 2):
        s, turn, flat = rng.uniform(.098, .112), rng.uniform(0, math.tau), rng.random() < .45
        x, z = -1.18 + c * .212 + (r % 2) * .106, .10 + r * .178
        y0, y1 = -.42 + rng.normal(0, .025), .42 + rng.normal(0, .025)
        ring = [(math.cos(t + turn) * s, math.sin(t + turn) * s) for t in np.linspace(0, math.tau, 8, endpoint=False)]
        if flat: # split down the middle once: one side is bare wood
            ring = [(math.cos(t + turn) * s * 1.08, math.sin(t + turn) * s * 1.08) for t in np.linspace(-.35, math.pi + .35, 6)]
        near, back = [Vector((x + a, y0, z + b)) for a, b in ring], [Vector((x + a, y1, z + b)) for a, b in ring]
        for q in range(len(ring)):
            p = (q + 1) % len(ring)
            k.poly([near[p], near[q], back[q], back[p]], "cutwood_in" if flat and p == 0 else "bark_in", not flat)
        k.poly(near, "cutwood_in")
        k.poly(back[::-1], "cutwood_in")
nx, ny = 14, 6
top = [[Vector((-1.32 + 2.64 * a / nx + rng.normal(0, .012), -.47 + .94 * b / ny + rng.normal(0, .012), 1.10 + (.13 + rng.uniform(-.018, .018)) * min(1, 2.6 * min(a / nx, 1 - a / nx) * 2, 2.2 * min(b / ny, 1 - b / ny) * 2) ** .5)) for b in range(ny + 1)] for a in range(nx + 1)]
for a in range(nx):
    for b in range(ny):
        k.poly([top[a][b], top[a + 1][b], top[a + 1][b + 1], top[a][b + 1]], "snow", True)
rim = [top[a][0] for a in range(nx + 1)] + [top[nx][b] for b in range(1, ny + 1)] + [top[a][ny] for a in range(nx - 1, -1, -1)] + [top[0][b] for b in range(ny - 1, 0, -1)]
low = [Vector((v.x * .97, v.y * .95, 1.03 + rng.uniform(-.02, .015))) for v in rim]
for q in range(len(rim)):
    p = (q + 1) % len(rim)
    k.poly([rim[p], rim[q], low[q], low[p]], "snow", True)
k.done()

k = Kit("bridge")
for x in np.arange(-6, 6, .3):
    k.box((x + .15, 0, .9 * math.cos(x / 6 * 1.35) + rng.normal(0, .015)), (.27, 3, .1), "plank_old", tilt=(0, math.sin(x / 6 * 1.35) * .2))
for y in (-1.4, 1.4):
    for x in np.linspace(-6, 6, 7):
        z = .9 * math.cos(x / 6 * 1.35)
        k.beam((x, y, z - 1.4), (x, y, z + 1.1), .16)
    for a, b in zip(np.linspace(-6, 6, 7), np.linspace(-6, 6, 7)[1:]):
        k.beam((a, y, .9 * math.cos(a / 6 * 1.35) + 1.05), (b, y, .9 * math.cos(b / 6 * 1.35) + 1.05), .12)
        k.beam((a, y, .9 * math.cos(a / 6 * 1.35) - .1), (b, y, .9 * math.cos(b / 6 * 1.35) - .1), .26)
k.done()

k = Kit("mine_frame")
for x in (-1.7, 1.7):
    k.beam((x * 1.06, 0, -.3), (x * .93, 0, 2.95), .3)
k.beam((-2.0, 0, 3.05), (2.0, 0, 3.05), .34)
for q in (-1, 1):
    k.beam((q * 1.6, 0, 2.3), (q * .9, 0, 2.95), .18)
k.done()

k = Kit("rails")
for y in np.arange(-2, 2, .5):
    k.box((0, y + .25, .04), (1.4, .2, .09), "plank_old", rng.normal(0, .04))
for x in (-.45, .45):
    k.box((x, 0, .13), (.07, 4, .1), "rust")
k.done()

k = Kit("cart")
for q in (-1, 1):
    k.box((q * .48, 0, .8), (.06, 1.5, .75), "plank", tilt=(0, q * .14))
    k.box((0, q * .75, .8), (.95, .06, .75), "plank", tilt=(-q * .1, 0))
    for y in (-.5, .5):
        for i in range(12):
            a, b = i / 12 * math.tau, (i + 1) / 12 * math.tau
            f = [(q * .47, y + math.cos(t) * r, .3 + math.sin(t) * r) for t, r in ((a, .2), (b, .2), (b, 0))]
            k.poly(f, "iron")
            k.poly([f[1], f[0], (f[0][0] - q * .07, f[0][1], f[0][2]), (f[1][0] - q * .07, f[1][1], f[1][2])], "iron")
k.box((0, 0, .45), (.9, 1.5, .08), "plank")
k.box((0, 0, 1.05), (.85, 1.35, .22), "rock", bevel=.09)
k.done()

k = Kit("abbey")
k.box((0, 0, -1.2), (20, 46, 3), "stone")
for q in (-1, 1):
    k.wall((q * 8, -21), (q * 8, 21), 0, 13, .9, "stone", [(3 + j * 6, 3, 1.6, 7) for j in range(7)])
    for j in range(7):
        y = -18 + j * 6
        k.box((q * 8.05, y, 6.5), (.1, 1.6, 7), "glass_lit")
        for z in (4, 6, 8):
            k.box((q * 8.1, y, z), (.16, 1.6, .1), "iron")
        k.box((q * 8.1, y, 6.5), (.16, .1, 7), "iron")
        k.box((q * 9.3, y + 3, 4.6), (2.0, 1.0, 9.6), "stone")
        k.box((q * 9.3, y + 3, 9.6), (2.3, 1.2, .5), "snow", bevel=.15)
    k.box((q * 6.6, -22.5, 13), (5, 5, 28), "stone")
    for z in (10, 19, 26):
        k.box((q * 6.6, -22.5, z), (5.4, 5.4, .4), "stone")
    k.box((q * 6.6, -25.05, 22.5), (1.4, .15, 4.6), "void")
    k.lathe((q * 6.6, -22.5, 27), [(3.3, 0), (2.2, 5), (.9, 12), (0, 17)], "slate", 8, False)
k.wall((-8, 21), (8, 21), 0, 13, .9, "stone")
k.wall((-8, -21), (8, -21), 0, 15, 1.2, "stone", [(8, 0, 3.4, 5.4)])
k.door((0, -21.3, 0), 0, 3.3, 5.2)
k.lathe((0, 0, 0), [], "stone")
for i in range(20):
    a, b = i / 20 * math.tau, (i + 1) / 20 * math.tau
    P = lambda t, r: (math.cos(t) * r, -21.68, 10.2 + math.sin(t) * r)
    k.poly([P(a, 0), P(a, 2.3), P(b, 2.3)], "glass_lit")
    k.beam(P(a, 2.35), P(b, 2.35), .3, "stone")
    if i % 2 == 0:
        k.beam(P(a, 0), P(a, 2.3), .1, "stone")
r = Kit("tmp2")
r.roof(42, 16.5, 13, 9.5, .5, "slate", .3)
r.gable(42, 16.5, 13, 9.5, .9, "stone", -20.9)
r.gable(42, 16.5, 13, 9.5, .9, "stone", 20.9)
for f in r.bm.faces:
    k.poly([Vector((-v.co.y, v.co.x, v.co.z)) for v in f.verts], r.mats[f.material_index], f.smooth)
for i in range(6):
    k.box((0, -27.6 + i * .5, -.1 - (5 - i) * .16 + .0), (7, 1.2, .5), "stone")
k.done()

# The abbey inside: the last fight happens here
k = Kit("nave")
W, L, H, P = 22, 30, 21, 17   # P: how far out the pillars stand, clear of the fight
k.box((0, 0, -.3), (W * 2 + 2, L * 2 + 2, .6), "flag")
for q in (-1, 1):
    k.wall((q * W, -L), (q * W, L), 0, 13, 1.0, "stone", [(5 + j * 10, 4, 2.4, 7) for j in range(6)])
    for j in range(6):
        y = -25 + j * 10
        k.box((q * (W + .2), y, 7.5), (.1, 2.4, 7), "glass_lit")
        for z in (5.5, 7.5, 9.5):
            k.box((q * (W + .1), y, z), (.2, 2.4, .12), "iron")
        k.box((q * (W + .1), y, 7.5), (.2, .12, 7), "iron")
    for j in range(7):
        y = -30 + j * 10
        k.lathe((q * P, y, 0), [(1.15, 0), (1.15, .5), (.85, .8), (.75, 1.2), (.72, 9), (.95, 9.5), (1.15, 10), (1.15, 10.4)], "stone", 12)
        for s in range(10):
            t0, t1 = s / 10 * math.pi / 2, (s + 1) / 10 * math.pi / 2
            k.beam((q * P * math.cos(t0), y, 10.2 + math.sin(t0) * (H - 10.2)), (q * P * math.cos(t1), y, 10.2 + math.sin(t1) * (H - 10.2)), .5, "stone")
            k.beam((q * (P + 5 * s / 10), y, 10.2 + math.sin(t0) * 2.4), (q * (P + 5 * (s + 1) / 10), y, 10.2 + math.sin(t1) * 2.4), .4, "stone") if s < 10 else None
    for s in range(10):
        t0, t1 = s / 10 * math.pi / 2, (s + 1) / 10 * math.pi / 2
        a, b = (q * (P + .2) * math.cos(t0), 10.4 + math.sin(t0) * (H - 10.2)), (q * (P + .2) * math.cos(t1), 10.4 + math.sin(t1) * (H - 10.2))
        f = [(a[0], -L, a[1]), (a[0], L, a[1]), (b[0], L, b[1]), (b[0], -L, b[1])]
        k.poly(f if q < 0 else f[::-1], "plaster", True)
    f = [(q * P, -L, 12.8), (q * W, -L, 12.8), (q * W, L, 12.8), (q * P, L, 12.8)]
    k.poly(f if q < 0 else f[::-1], "plaster")
k.wall((-W, L), (W, L), 0, H + 1, 1, "stone", [(W, 4, 5, 9)])
k.wall((-W, -L), (W, -L), 0, H + 1, 1, "stone")
k.box((0, L + .2, 8.5), (5, .1, 9), "glass_lit")
for x in (-1.25, 0, 1.25):
    k.box((x, L + .1, 8.5), (.12, .2, 9), "iron")
for z in (6, 8, 10, 12):
    k.box((0, L + .1, z), (5, .2, .12), "iron")
k.door((0, -L + .5, 0), math.pi, 3.4, 5.2)
for i in range(3):
    k.box((0, 24.5 + i * .5, .1 + i * .2), (14 - i, 11 - i, .22), "marble")
k.box((0, 26, 1.3), (3.4, 1.3, 1.1), "marble")
k.box((0, 26, 1.9), (3.8, 1.6, .14), "marble")
k.done()


# Magdeburg, 1631: only the paving and the city wall; the game sets the houses on it
k = Kit("city")
k.box((0, 88, -.4), (70, 200, .8), "paving")
for q in (-1, 1):
    k.box((q * 34, 88, 5), (2, 200, 10.5), "stone")
for y in (-11, 187):
    k.box((0, y, 5), (70, 2, 10.5), "stone")
k.done()

# The crypt under Kaltental: a stair, a gallery of the dead, a hall with two chapels, and the first church at the bottom
k = Kit("crypt")


def chamber(x0, x1, y0, y1, h, z=0.0, holes=((), (), (), ())):
    """Four walls, floor and ribbed ceiling. holes: doorways in the south, north, west and east walls."""
    k.box(((x0 + x1) / 2, (y0 + y1) / 2, z - .3), (x1 - x0 + 1, y1 - y0 + 1, .6), "flag")
    k.box(((x0 + x1) / 2, (y0 + y1) / 2, z + h + .3), (x1 - x0 + 1, y1 - y0 + 1, .6), "stone")
    for a, b, g in (((x0, y0), (x1, y0), holes[0]), ((x0, y1), (x1, y1), holes[1]), ((x0, y0), (x0, y1), holes[2]), ((x1, y0), (x1, y1), holes[3])):
        k.wall(a, b, z, z + h, .7, "stone", g)
    for y in np.arange(y0 + 2, y1 - .5, 4):
        for s in range(8):
            t0, t1 = s / 8 * math.pi, (s + 1) / 8 * math.pi
            r = (x1 - x0) / 2 - .3
            k.beam(((x0 + x1) / 2 - r * math.cos(t0), y, z + h - 1.8 + 1.7 * math.sin(t0)), ((x0 + x1) / 2 - r * math.cos(t1), y, z + h - 1.8 + 1.7 * math.sin(t1)), .42, "stone")


def skulls(x, y0, y1, z, face, rows=3):
    """Shelves of the dead along a wall."""
    for r in range(rows):
        k.box((x, (y0 + y1) / 2, z + r * .46 - .05), (.5, y1 - y0, .07), "plank_old")
        for y in np.arange(y0 + .2, y1 - .1, .27):
            if rng.random() < .86:
                q = rng.uniform(.105, .125)
                at = (x + rng.normal(0, .02), y + rng.normal(0, .02), z + r * .46)
                k.lathe(at, [(0, 0), (q * .55, .02), (q * .7, q * .7), (q, q * 1.2), (q * .85, q * 1.8), (0, q * 2.1)], "bone", 8)
                for e in (-1, 1):
                    k.box((at[0] + face * q * .86, at[1] + e * q * .38, at[2] + q * 1.0), (q * .35, q * .42, q * .45), "void")


chamber(-3, 3, -4, 34, 4.4, 0, ((), [(3, 0, 2.6, 3.0)], (), ()))
for q in (-1, 1):
    for y in range(0, 32, 5):
        skulls(q * 2.45, y - 1.6, y + 1.6, .5, -q)
chamber(-10, 10, 34.7, 56, 6.2, 0, ([(10, 0, 2.6, 3.0)], [(10, 0, 3.0, 3.4)], [(10, 0, 2.6, 3.0)], [(10, 0, 2.6, 3.0)]))
for x in (-5, 5):
    for y in (40, 50):
        k.lathe((x, y, 0), [(.95, 0), (.95, .5), (.65, .8), (.6, 4.6), (1.0, 5.4), (1.0, 6.2)], "stone", 12)
for q in (-1, 1):
    a, b = sorted((q * 10.7, q * 24))
    chamber(a, b, 38, 51.5, 5.0, 0, ((), (), [(6.7, 0, 2.6, 3.0)] if q > 0 else (), [(6.7, 0, 2.6, 3.0)] if q < 0 else ()))
    skulls(q * 23.3, 39.5, 50, .5, -q, 5)
    k.box((q * 20.5, 44.7, .45), (1.2, 2.6, .9), "marble")
    k.box((q * 20.5, 44.7, .95), (1.4, 2.8, .14), "marble")
# A long ramp down
for i in range(24):
    k.box((0, 57 + i, -.3 - i * .25), (5, 1.06, .6), "flag")
for q in (-1, 1):
    k.box((q * 2.7, 69, 0), (.6, 25, 14), "stone")
k.box((0, 69, 4.2), (6, 25, .5), "stone", tilt=(-.10, 0))
chamber(-23, 23, 80.8, 116, 11, -6, ([(23, 0, 3.6, 5.0)], (), (), ()))
for q in (-1, 1):
    for y in range(84, 115, 6):
        k.lathe((q * 19, y, -6), [(1.2, 0), (1.2, .6), (.8, 1.0), (.75, 8.4), (1.3, 9.4), (1.3, 11)], "stone", 12)
for q in (-1, 1):
    skulls(q * 22.2, 83, 114, -5.4, -q, 7)
# Along the bare walls of the great chamber: pillars that carry blind arches, a ledge above, tombs of the abbots between
def arcade(y, face, bays, z, w=4.6, skip=()):
    """face: which way the wall looks, -1 or 1."""
    x0 = -bays * w / 2
    for i in range(bays + 1):
        x = x0 + i * w
        if any(abs(x - q) < 2.6 for q in skip):
            continue
        k.box((x, y + face * .30, z + .35), (1.15, .75, .7), "ashlar", bevel=.05)
        k.box((x, y + face * .22, z + 2.75), (.78, .50, 4.3), "ashlar", bevel=.04)
        k.box((x, y + face * .30, z + 5.0), (1.10, .70, .34), "ashlar", bevel=.05)
    for i in range(bays):
        x = x0 + (i + .5) * w
        if any(abs(x - q) < 3.4 for q in skip):
            continue
        r = w / 2 - .30
        for q in range(9):
            t0, t1 = q / 9 * math.pi, (q + 1) / 9 * math.pi
            k.beam((x - r * math.cos(t0), y + face * .18, z + 5.1 + r * math.sin(t0) * 1.12), (x - r * math.cos(t1), y + face * .18, z + 5.1 + r * math.sin(t1) * 1.12), .46, "ashlar")
        k.box((x, y + face * .55, z + .45), (2.2, .95, .9), "stone", bevel=.03)
        k.box((x, y + face * .57, z + .97), (2.45, 1.12, .16), "ashlar", bevel=.05)
        # a slab with a cross in relief stands behind each
        k.box((x, y + face * .10, z + 2.35), (1.5, .16, 2.3), "ashlar", bevel=.04)
        k.box((x, y + face * .20, z + 2.45), (.16, .10, 1.7), "stone", bevel=.02)
        k.box((x, y + face * .20, z + 2.85), (.85, .10, .16), "stone", bevel=.02)
    k.box((0, y + face * .22, z + 8.3), (45, .55, .38), "ashlar", bevel=.06)


arcade(115.65, -1, 8, -6)
arcade(81.15, 1, 8, -6, skip=(0,))
# The brine barrel
k.lathe((0, 112, -6), [(0, 0), (1.35, 0), (1.6, .9), (1.6, 1.3), (1.35, 2.1), (1.25, 2.1), (1.25, 1.8), (0, 1.8)], "plank_old", 20, False)
for z in (.35, 1.1, 1.8):
    r = 1.46 if z != 1.1 else 1.64
    k.lathe((0, 112, -6 + z), [(r, 0), (r + .03, .02), (r + .03, .12), (r, .14)], "iron", 20)
for i in range(3):
    k.box((0, 112, -5.9 - i * .001), (5.4 - i, 4.4 - i, .3 + i * .1), "marble")
k.done()


def cave(name, balls, floor, rough=.55, size=.55, seed=0.0):
    """Hollow rock: the union of many balls, roughened, with a flat walkable floor."""
    b = bmesh.new()
    for p, r in balls:
        bmesh.ops.create_icosphere(b, subdivisions=2, radius=r, matrix=Matrix.Translation(p))
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    m = o.modifiers.new("r", "REMESH")
    m.mode, m.voxel_size = "VOXEL", size
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_apply(modifier="r")
    b = bmesh.new()
    b.from_mesh(o.data)
    b.normal_update()
    for v in b.verts:
        n = noise.fractal(v.co * .33 + Vector((seed, 0, 0)), 1.0, 2.0, 4) + .5 * noise.noise(v.co * 1.4)
        v.co += v.normal * n * rough
    for v in b.verts:
        z = floor(v.co.x, v.co.y)
        if v.co.z < z + .5:
            k_ = max(0, min(1, (z + .5 - v.co.z) / .9))
            v.co.z = v.co.z * (1 - k_) + (z + .10 * noise.noise(v.co * .6)) * k_ if v.co.z > z - .4 else z + .10 * noise.noise(v.co * .6)
    bmesh.ops.reverse_faces(b, faces=b.faces[:])
    uv = b.loops.layers.uv.new("UVMap")
    b.normal_update()
    for f in b.faces:
        f.smooth = True
        for l in f.loops:
            l[uv].uv = (l.vert.co.x + l.vert.co.z * .7, l.vert.co.y + l.vert.co.z * .7)
    b.to_mesh(o.data)
    b.free()
    o.data.materials.clear()
    o.data.materials.append(bpy.data.materials.get("cave_" + name) or bpy.data.materials.new("cave_" + name))
    print("BUILT", name, len(o.data.polygons) * 2)


def tube(points, r):
    out = []
    for (a, ra), (b, rb) in zip(zip(points, r), zip(points[1:], r[1:])):
        a, b = Vector(a), Vector(b)
        n = max(1, int((b - a).length / 1.1))
        out += [(a.lerp(b, i / n), ra + (rb - ra) * i / n) for i in range(n + 1)]
    return out


def hall(x, y, z, rx, ry, h):
    out = []
    for i in np.arange(-rx, rx + .1, 2.6):
        for j in np.arange(-ry, ry + .1, 2.6):
            q = (i / rx) ** 2 + (j / ry) ** 2
            if q <= 1:
                out += [((x + i, y + j, z + s), 2.9) for s in np.arange(1.2, max(1.3, h * math.sqrt(1 - q * .8)), 2.6)]
    return out


# Silver mine: entrance tunnel (y from 0 north), a siege gallery, a descent, the Overman's hall
def fit_out(name, runs, halls, floor, track=(), seed=1):
    """What people built and dropped in a cave: <name>_timber is solid (posts in the tunnels and along the halls, boulders),
    <name>_loose is not (what the posts carry, for a ray from above must find the floor; rubble at the foot of the walls; a plank track). Both are measured against the finished rock."""
    me = bpy.data.objects[name].data
    tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    dice = np.random.default_rng(seed)
    solid, loose, rock_ = Kit(name + "_timber"), Kit(name + "_loose"), "scree_" + name

    def reach(p, d, far=40.0):
        hit = tree.ray_cast(Vector(p), Vector(d), far)
        return hit[3] if hit[0] else None

    def ground(x, y):
        h = reach((x, y, floor(x, y) + 1.2), (0, 0, -1), 4)
        return floor(x, y) + 1.2 - h if h else floor(x, y)

    def stone(k, at, r):
        b = bmesh.new()
        bmesh.ops.create_icosphere(b, subdivisions=2 if r > .3 else 1, radius=r)
        off = Vector(dice.uniform(0, 90, 3))
        flat = Vector((1, dice.uniform(.6, .9), dice.uniform(.45, .8)))
        for v in b.verts:
            v.co = (v.co * (1 + .38 * noise.noise(v.co * (1.1 / r) + off))) * flat
        k.take(b, Matrix.Translation(at) @ Matrix.Rotation(dice.uniform(0, 6.3), 4, "Z"), rock_)

    def heap(x, y, d, n, big=.26):
        """d points at the wall"""
        z = floor(x, y) + .35
        far = reach((x, y, z), (d.x, d.y, 0))
        if far is None:
            return
        for _ in range(n):
            r = big * dice.uniform(.18, 1) ** 1.6
            q = Vector((x, y, 0)) + d * (far - r * .5 - dice.exponential(.16)) + Vector((-d.y, d.x, 0)) * dice.uniform(-.5, .5)
            stone(loose, (q.x, q.y, ground(q.x, q.y) + r * .22), r)

    def along(run, step):
        for a, b in zip(run, run[1:]):
            a, b = Vector(a), Vector(b)
            n = max(1, round((b - a).length / step))
            for i in range(n):
                yield a.lerp(b, (i + .5) / n), (b - a).normalized()

    for run in runs:
        for p, d in along(run, 2.9):
            s, z = Vector((-d.y, d.x, 0)), ground(p.x, p.y)
            foot = [reach((p.x, p.y, z + .5), s * q) for q in (-1, 1)]
            head = [reach((p.x, p.y, z + 2.4), s * q) for q in (-1, 1)]
            up = reach((p.x, p.y, z + 1.5), (0, 0, 1))
            if None in foot + head + [up] or max(foot) > 2.9 or min(foot) < 1.4 or up < 1.35:
                continue
            high = min(2.72, up + 1.5 - .30) + dice.uniform(-.06, .04)
            tops = []
            for q, w, h in zip((-1, 1), foot, head):
                a, b = p + s * q * (w - .10), p + s * q * max(1.15, w - .42, min(w - .16, h - .08))
                # The rock slopes up at the wall, so the foot goes down through it to where the floor is
                a.z, b.z = min(ground(a.x, a.y), z) - .15, z + high
                solid.beam(a, b, dice.uniform(.19, .24), "pit_beam")
                tops.append(b)
            lean = d * dice.uniform(-.05, .05)
            loose.beam(tops[0] - s * .30 + Vector((0, 0, .11)) - lean, tops[1] + s * .30 + Vector((0, 0, .11 + dice.uniform(-.05, .05))) + lean, .24, "pit_beam", .22)
            # Split boards wedged above the frame hold back what would fall
            for q in np.linspace(-.8, .8, 5):
                if dice.random() < .8:
                    c = p + s * (q + dice.uniform(-.1, .1))
                    L = dice.uniform(.5, .95)
                    loose.beam(c - d * L + Vector((0, 0, high + .25 + dice.uniform(0, .05))) + Vector((0, 0, z - c.z)), c + d * L + Vector((0, 0, high + .25 + dice.uniform(0, .10))) + Vector((0, 0, z - c.z)), dice.uniform(.16, .26), "pit_plank", .04)
        for p, d in along(run, .8):
            q = 1 if dice.random() < .5 else -1
            heap(p.x, p.y, Vector((-d.y, d.x, 0)) * q, dice.integers(2, 6))
    for x, y, around in halls:
        for i in range(around):
            a = (i + dice.uniform(-.25, .25)) / around * math.tau
            d = Vector((math.cos(a), math.sin(a), 0))
            z = floor(x, y)
            low, mid = reach((x, y, z + .5), d), reach((x, y, z + 3.4), d)
            if low is None or mid is None:
                continue
            c = Vector((x, y, 0)) + d * low
            open_ = reach(c - d * 1.0 + Vector((0, 0, z + 1.5)), d)
            if open_ is None or open_ > 2.2 or abs(low - mid) > 1.6:
                continue
            # Not where a tunnel comes in
            side = Vector((-d.y, d.x, 0))
            if any((w := reach((x, y, z + 1.2), (d + side * q).normalized())) is None or w > low + 2.5 for q in (-.16, .16)):
                continue
            if i % 2 == 0:
                foot = c - d * .55
                top = Vector((x, y, 0)) + d * (mid - .15)
                foot.z, top.z = ground(foot.x, foot.y) - .1, z + 3.5
                solid.beam(foot, top, .28, "pit_beam")
                loose.beam(top - side * .8, top + side * .8, .24, "pit_beam")
                for q in (-1, 1):
                    loose.beam(foot.lerp(top, .62), top + side * q * .62, .13, "pit_beam")
            else:
                r = dice.uniform(.45, .85)
                b = c - d * r * .25
                stone(solid, (b.x, b.y, ground(b.x, b.y) + r * .2), r)
            for _ in range(3):
                t = Vector((math.cos(a + dice.uniform(-.2, .2)), math.sin(a + dice.uniform(-.2, .2)), 0))
                heap(x, y, t, dice.integers(3, 8), .32)
    if track:
        pts = []
        for a, b in zip(track, track[1:]):
            a, b = Vector((*a, 0)), Vector((*b, 0))
            n = max(1, round((b - a).length / 1.0))
            pts += [a.lerp(b, i / n) for i in range(n)]
        for a, b in zip(pts, pts[1:]):
            d = (b - a).normalized()
            s = Vector((-d.y, d.x, 0))
            m_ = (a + b) / 2
            h = lambda v: Vector((v.x, v.y, ground(v.x, v.y)))
            loose.beam(h(m_ - s * .52) + Vector((0, 0, .0)), h(m_ + s * .52) + Vector((0, 0, .0)), .13, "pit_plank", .09)
            for q in (-1, 1):
                loose.beam(h(a + s * q * .30) + Vector((0, 0, .055)) - d * .02, h(b + s * q * .30) + Vector((0, 0, .055)) + d * .02, .15, "pit_plank", .05)
    solid.done()
    loose.done()


MINE = [((0, -2, 1.6), 2.5), ((0, 14, 1.6), 2.4), ((5, 26, 1.4), 2.4), ((5, 38, 1.2), 2.6), ((-4, 62, -1.5), 2.5), ((-14, 74, -4.0), 2.5), ((-14, 90, -6.4), 2.8)]
balls = tube([p for p, _ in MINE], [r for _, r in MINE]) + hall(5, 46, 0, 12, 10, 6) + hall(-14, 110, -8, 23, 21, 12) + tube([(14, 48, 1.4), (24, 52, 1.4), (30, 46, 1.4)], [2.3, 2.2, 2.8]) + tube([(-6, 40, 1.4), (-16, 38, 1.4), (-21, 44, 1.5)], [2.2, 2.2, 2.7])
mine_floor = lambda x, y: float(np.interp(y, [52, 62, 74, 90, 94], [0, -3, -5.6, -8, -8]))
cave("mine", balls, mine_floor, .5, .55, 3)
fit_out("mine", [[p for p, _ in MINE], [(14, 48, 0), (24, 52, 0)], [(-6, 40, 0), (-16, 38, 0)]], [(5, 46, 11), (-14, 110, 20)], mine_floor, [(0, 1), (0, 14), (5, 26), (5, 38), (7, 47), (12, 51)], 4)
# The ice cavern where Krampus hides the children
balls = tube([(0, -4, 2), (0, 16, 2), (6, 30, 2.2), (0, 42, 2.6)], [3, 3, 3.2, 3.6]) + hall(0, 64, 0, 23, 20, 14) + tube([(0, 82, 2), (0, 96, 1.8)], [3, 2.6]) + hall(0, 104, 0, 9, 8, 5)
cave("lair", balls, lambda x, y: 0.0, .7, .6, 9)

# The carver's burrow under the Kennels
balls = tube([(0, -4, 1.7), (0, 12, 1.7), (-5, 24, 1.6)], [2.6, 2.4, 2.6]) + hall(-5, 36, 0, 11, 9, 5) + tube([(-5, 44, 1.6), (4, 54, 1.6), (4, 62, 1.6)], [2.5, 2.4, 2.6]) + hall(4, 84, 0, 22, 21, 11) + tube([(4, 38, 1.5), (12, 34, 1.5), (18, 34, 1.6)], [2.4, 2.3, 3.0])
cave("burrow", balls, lambda x, y: 0.0, .5, .55, 21)
fit_out("burrow", [[(0, -2, 0), (0, 12, 0), (-5, 24, 0)], [(-5, 46, 0), (4, 54, 0), (4, 62, 0)], [(6, 37, 0), (12, 34, 0), (16, 34, 0)]], [], lambda x, y: 0.0, (), 5)
# The old salt workings behind the Salt Barn
balls = tube([(0, -4, 1.8), (0, 18, 1.8), (8, 30, 1.8)], [2.8, 2.6, 2.8]) + hall(12, 42, 0, 13, 10, 7) + tube([(12, 50, 1.8), (2, 62, 1.8), (-6, 72, 1.8)], [2.7, 2.5, 2.8]) + hall(-10, 94, 0, 24, 21, 13) + tube([(22, 44, 1.7), (32, 48, 1.7), (36, 56, 1.8)], [2.5, 2.4, 3.2])
cave("salt", balls, lambda x, y: 0.0, .8, .6, 34)
fit_out("salt", [[(0, -2, 0), (0, 18, 0), (8, 30, 0)], [(12, 52, 0), (2, 62, 0), (-6, 72, 0)], [(24, 45, 0), (32, 48, 0)]], [(12, 42, 9), (-10, 94, 18)], lambda x, y: 0.0, (), 6)
# The miners' cart: a plank box on four small wheels, heaped with ore
k = Kit("ore_cart")
for x in (-.36, .36):
    for i, z in enumerate((.36, .56, .76)):
        k.box((x, 0, z), (.045, 1.25, .195), "pit_plank", tilt=(0, .10 * (1 if x > 0 else -1)), bevel=.006)
for y in (-.62, .62):
    for z in (.36, .56, .76):
        k.box((0, y, z), (.74 + (z - .36) * .1, .045, .195), "pit_plank", bevel=.006)
    k.box((0, y * .62, .235), (.80, .10, .09), "pit_beam", bevel=.01)
    for x in (-1, 1):
        k.box((x * .37, y * 1.02, .56), (.06, .06, .62), "iron", bevel=.008)
        wheel = bmesh.new()
        bmesh.ops.create_cone(wheel, cap_ends=True, segments=18, radius1=.17, radius2=.17, depth=.07)
        k.take(wheel, Matrix.Translation((x * .33, y * .62, .17)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), "pit_beam")
k.box((0, 0, .27), (.70, 1.24, .05), "pit_plank", bevel=0)
for i in range(26):
    b = bmesh.new()
    r = rng.uniform(.09, .17)
    bmesh.ops.create_icosphere(b, subdivisions=1, radius=r)
    for v in b.verts:
        v.co *= 1 + .5 * noise.noise(v.co * 7 + Vector((i * 3.1, 0, 0)))
    x, y = rng.uniform(-.25, .25), rng.uniform(-.48, .48)
    k.take(b, Matrix.Translation((x, y, .74 + .16 * (1 - abs(y) / .6) * (1 - abs(x) / .4) + rng.uniform(-.03, .03))), "scree_mine")
k.done()
# Where the carver hangs his masks: three rails of boards between two posts, leaning on the rock behind
k = Kit("mask_rack")
for x in (-1.02, 1.02):
    k.beam((x, -.02, -.1), (x, .16, 2.55), .11, "pit_beam")
    k.beam((x, .62, 0), (x, .13, 1.9), .07, "pit_beam")
for z in (.95, 1.55, 2.2):
    k.beam((-1.18, .045 + (z - .9) * .07 - .07, z), (1.18, .045 + (z - .9) * .07 - .07, z + rng.uniform(-.02, .02)), .035, "pit_plank", .20)
k.done()

# A farmhouse bed of split boards between four posts, its head towards +y; the straw sack lies at .42
k = Kit("bed")
for x in (-1, 1):
    for y, high in ((-.98, .74), (.98, 1.08)):
        k.beam((x * .46, y, 0), (x * .46, y, high), .085, "beam_in")
        k.lathe((x * .46, y, high), [(.030, 0), (.048, .03), (.045, .07), (.0, .095)], "beam_in", 10)
    k.box((x * .465, 0, .36), (.045, 1.90, .22), "plank_old_in", bevel=.01)
    k.box((x * .465, 0, .485), (.062, 1.90, .035), "beam_in", bevel=.01)
for y, rows in ((-.98, (.34, .56)), (.98, (.34, .56, .78))):
    for i, z in enumerate(rows):
        k.box((0, y, z), (.86, .038, .205), "plank_old_in", tilt=(0, .012 * (-1) ** i), bevel=.008)
    k.beam((-.46, y, rows[-1] + .135), (.46, y, rows[-1] + .135), .06, "beam_in")
for i in range(9):
    k.box((0, -.84 + i * .21, .395), (.88, .13, .025), "plank_old_in", bevel=0)
k.done()

for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT / "buildings.glb"), export_animations=False, export_materials="EXPORT", export_apply=True)
print("BUILT all", (OUT / "buildings.glb").stat().st_size / 1e6)
