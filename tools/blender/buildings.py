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

    def gable(self, w, d, z, rise, t, m, x, hole=None):
        """hole: a window in its middle, (width, bottom, height)."""
        hd = d / 2
        parts = [[(-hd, 0), (hd, 0), (0, rise)]]
        if hole:
            hw, a, b = hole[0] / 2, hole[1], hole[1] + hole[2]
            at = lambda h: hd * (1 - h / rise)
            parts = [[(-hd, 0), (hd, 0), (at(a), a), (-at(a), a)], [(-at(a), a), (-hw, a), (-hw, b), (-at(b), b)], [(hw, a), (at(a), a), (at(b), b), (hw, b)], [(-at(b), b), (at(b), b), (0, rise)]]
            for p, q in (((-hw, a), (hw, a)), ((hw, a), (hw, b)), ((hw, b), (-hw, b)), ((-hw, b), (-hw, a))):
                self.poly([(x - t / 2, p[0], z + p[1]), (x + t / 2, p[0], z + p[1]), (x + t / 2, q[0], z + q[1]), (x - t / 2, q[0], z + q[1])], m)
        for s in (x - t / 2, x + t / 2):
            for f in parts:
                f = [(s, y, z + h) for y, h in f]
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


# How high the lower floor lies, and how wide the stairs along the back wall are with the room they need. The stairs begin a metre from the
# corner on the left and climb to the right; game/scripts/world/rooms.gd furnishes round them.
FLOOR, STAIR = .45, 1.0


def climb(w, d, h1):
    """Where the stairs begin and end, how high they lead, and the line along which the upper floor is open over them."""
    up = h1 + .03
    x0 = -w / 2 + 1.17
    return x0, x0 + up * 1.15, up, d / 2 - .17 - STAIR


def windows(a, b, i, level):
    """How far along a side of a house its windows are, and which of them is the door."""
    L = math.dist(a, b)
    n = max(1, int(L / 2.7))
    for j in range(n):
        door = i == 0 and level == 0 and j == n // 2
        if door or i % 2 == 0 or level == 1 or j == 0:
            yield (j + .5) * L / n, door


def house(name, w, d, h1, h2, rise, base="stone", upper="siding", balcony=False, lit=.6, roof="shake"):
    k = Kit(name)
    t = .34
    X, Y = w / 2, d / 2
    fl = FLOOR
    sides = [((-X, -Y), (X, -Y), 0), ((X, -Y), (X, Y), math.pi / 2), ((X, Y), (-X, Y), math.pi), ((-X, Y), (-X, -Y), -math.pi / 2)]
    k.box((0, 0, fl / 2 - 1.2), (w + .5, d + .5, fl + 2.4), "stone")
    k.box((0, 0, fl + .02), (w - .1, d - .1, .06), "plank_in")
    for i, (a, b, rot) in enumerate(sides):
        L = math.dist(a, b)
        dirv = np.array([(b[0] - a[0]) / L, (b[1] - a[1]) / L])
        for level, (z0, z1, m) in enumerate(((fl, fl + h1, base), (fl + h1, fl + h1 + h2, upper))):
            if z1 - z0 < .5:
                continue
            holes = []
            for c, door in windows(a, b, i, level):
                if door:
                    holes.append((c, 0, 1.1, 2.12))
                    p = np.array(a) + dirv * c
                    k.frame((*p, z0), rot, 1.1, 2.1)
                    k.box((p[0], p[1] - .8, fl - .12), (1.8, 1.0, .22), "stone")
                    k.box((p[0], p[1] - 1.3, fl - .32), (2.0, .7, .24), "stone")
                else:
                    holes.append((c, .92, .85, 1.0))
                    p = np.array(a) + dirv * c
                    k.window((*p, z0 + .92), rot, .85, 1.0, rng.random() < lit)
            k.wall(a, b, z0, z1, t, m, holes)
        for q in (a, b):
            k.box((q[0], q[1], fl + h1 + h2 / 2), (.42, .42, h2), "beam") if h2 > .5 else None
    if h2 > .5:
        for a, b, rot in sides:
            k.beam((*a, fl + h1), (*b, fl + h1), .3)
        # The upper floor is open over the stairs
        x0, x1, _, edge = climb(w, d, h1)
        x0 -= .1
        for a, b in (((-X + .1, -Y + .1), (X - .1, edge)), ((-X + .1, edge), (x0, Y - .1)), ((x1, edge), (X - .1, Y - .1))):
            k.box(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, fl + h1), (b[0] - a[0], b[1] - a[1], .16), "plank_in")
        for x in np.linspace(-X + .8, X - .8, max(2, int(w / 1.6))):
            k.beam((x, -Y + .1, fl + h1 - .16), (x, edge - .06 if x0 - .1 < x < x1 + .1 else Y - .1, fl + h1 - .16), .18, "beam_in")
        k.beam((-X + .1, edge - .02, fl + h1 - .16), (X - .1, edge - .02, fl + h1 - .16), .20, "beam_in")
    z = fl + h1 + h2
    for x in (-X, X):
        k.gable(w, d, z, rise, t, upper if h2 > .5 else "siding", x, (.6, .5, .7) if x > 0 else None)
        k.beam((x * 1.02, -Y, z), (x * 1.02, Y, z), .22)
        k.beam((x * 1.02, 0, z), (x * 1.02, 0, z + rise), .2)
    k.window((X, 0, z + .5), math.pi / 2, .6, .7, rng.random() < lit, False)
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
k = house("farm", 9, 7, 2.7, 0, 3.2, "plaster", "siding", lit=0)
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
            k.poly([(x, y, z - .015) for x, y, z in reversed(f)], "hide", True)  # and from within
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
up = Kit("nave_loose")   # what hangs under the vault: nobody walks into it and it throws no shadow
W, L, H, P = 22, 30, 21, 17   # P: how far out the pillars stand, clear of the fight


def sweep(kit, pts, w, m, h=None):
    for a, b in zip(pts, pts[1:]):
        kit.beam(a, b, w, m, h)


k.box((0, 0, -.3), (W * 2 + 2, L * 2 + 2, .6), "slab")
for q in (-1, 1):
    k.wall((q * W, -L), (q * W, L), 0, 13, 1.0, "masonry", [(5 + j * 10, 4, 2.4, 7) for j in range(6)])
    for z, h, d in ((.25, .5, .28), (3.45, .22, .22), (12.55, .34, .34)):
        k.box((q * (W - .5 - d / 2), 0, z), (d, L * 2, h), "ashlar", bevel=.05)
    for j in range(6):
        y = -25 + j * 10
        k.box((q * (W + .2), y, 7.5), (.1, 2.4, 7), "glass_lit")
        for z in np.arange(4.7, 11, .7):
            k.box((q * (W + .1), y, z), (.05, 2.4, .035), "iron")
        x = q * (W - .52)
        # A pointed head in cut stone, jambs, a sill, and a mullion that forks under the point
        arch = [(math.copysign(1.2 - (t / 6) ** 2 * 1.2, e), 9.0 + 2.0 * math.sin(t / 6 * math.pi / 2)) for e in (-1, 1) for t in range(7)]
        for side in (arch[:7], arch[7:]):
            e = math.copysign(1, side[0][0])
            for (u0, z0), (u1, z1) in zip(side, side[1:]):
                f = [(x, y + u0, z0), (x, y + u1, z1), (x, y + e * 1.25, z1), (x, y + e * 1.25, z0)]
                k.poly(f if e * q > 0 else f[::-1], "ashlar")
            sweep(k, [(x - q * .04, y + u, z) for u, z in side], .24, "ashlar")
            k.box((x - q * .04, y + e * 1.2, 6.5), (.30, .26, 5.0), "ashlar", bevel=.05)
            sweep(k, [(q * (W + .05), y + e * u, z) for u, z in ((0, 8.4), (.28, 8.95), (.55, 9.6), (.62, 10.2))], .12, "ashlar")
        k.box((x - q * .10, y, 3.98), (.5, 2.9, .24), "ashlar", bevel=.05)
        k.box((q * (W + .05), y, 6.3), (.16, .13, 4.6), "ashlar", bevel=.03)
        # A dead abbot under each window
        k.box((q * (W - .60), y, 1.9), (.2, 1.5, 2.4), "ashlar", bevel=.05)
        k.box((q * (W - .74), y, 1.95), (.10, .15, 1.6), "marble", bevel=.02)
        k.box((q * (W - .74), y, 2.32), (.10, .85, .15), "marble", bevel=.02)
    for j in range(7):
        y = -30 + j * 10
        # Four shafts round a core, bound by rings, under one capital
        k.lathe((q * P, y, 0), [(1.25, 0), (1.25, .35), (1.05, .5), (1.05, .8), (.72, 1.05), (.70, 9.1), (.80, 9.2), (.90, 9.7), (1.22, 10.15), (1.22, 10.5), (0, 10.5)], "ashlar", 8, False)
        for i in range(4):
            a = i * math.pi / 2
            k.lathe((q * P + math.cos(a) * .70, y + math.sin(a) * .70, 0), [(.36, .7), (.36, .9), (.21, 1.1), (.21, 4.9), (.29, 5.0), (.29, 5.15), (.21, 5.25), (.21, 8.9), (.36, 9.4), (.40, 9.8)], "ashlar", 10)
        k.box((q * (W - .75), y, 6.2), (.5, .9, 12.4), "ashlar", bevel=.06)
        for s in range(10):
            t0, t1 = s / 10 * math.pi / 2, (s + 1) / 10 * math.pi / 2
            k.beam((q * P * math.cos(t0), y, 10.2 + math.sin(t0) * (H - 10.2)), (q * P * math.cos(t1), y, 10.2 + math.sin(t1) * (H - 10.2)), .55, "ashlar")
            k.beam((q * (P + 5 * s / 10), y, 10.2 + math.sin(t0) * 2.4), (q * (P + 5 * (s + 1) / 10), y, 10.2 + math.sin(t1) * 2.4), .42, "ashlar")
    for s in range(10):
        t0, t1 = s / 10 * math.pi / 2, (s + 1) / 10 * math.pi / 2
        a, b = (q * (P + .2) * math.cos(t0), 10.4 + math.sin(t0) * (H - 10.2)), (q * (P + .2) * math.cos(t1), 10.4 + math.sin(t1) * (H - 10.2))
        f = [(a[0], -L, a[1]), (a[0], L, a[1]), (b[0], L, b[1]), (b[0], -L, b[1])]
        k.poly(f if q < 0 else f[::-1], "vault", True)
    f = [(q * P, -L, 12.8), (q * W, -L, 12.8), (q * W, L, 12.8), (q * P, L, 12.8)]
    k.poly(f if q < 0 else f[::-1], "vault")
    # Pews stand in the aisles; some were thrown over in the hurry to get out
    for i, y in enumerate(np.arange(-26, 15, 1.55)):
        if min(abs(y - (-30 + j * 10)) for j in range(7)) < .75:
            continue
        x, fallen = q * 19.35, rng.random() < .22
        t = Matrix.Translation((x + rng.normal(0, .08), y, 0)) @ Matrix.Rotation(rng.normal(0, .05 if not fallen else .3), 4, "Z") @ (Matrix.Translation((0, 0, .26)) @ Matrix.Rotation(-math.pi / 2 + rng.uniform(-.1, .1), 4, "X") if fallen else Matrix.Identity(4))
        for at, size in [((0, 0, .46), (2.7, .36, .05)), ((0, -.20, .80), (2.7, .045, .34)), ((0, -.23, 1.0), (2.75, .10, .05))] + [((e * 1.36, -.06, .5), (.06, .50, 1.0)) for e in (-1, 1)]:
            b = bmesh.new()
            bmesh.ops.create_cube(b, size=1)
            for v in b.verts:
                v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(at)
            k.take(b, t, "pit_plank")
    # Stalls of the monks on both sides of the choir
    for i in range(8):
        y = 19.6 + i * 1.02
        k.box((q * 12.6, y, .5), (.62, .92, .08), "pit_plank")
        k.box((q * 12.95, y, 1.55), (.07, 1.0, 2.9), "pit_plank")
        k.box((q * 12.6, y - .51, .75), (.72, .08, 1.5), "pit_beam", bevel=.02)
        k.beam((q * 12.88, y - .5, 2.7), (q * 12.88, y, 3.5), .09, "pit_beam")
        k.beam((q * 12.88, y + .5, 2.7), (q * 12.88, y, 3.5), .09, "pit_beam")
    k.box((q * 12.6, 27.25, .75), (.72, .08, 1.5), "pit_beam", bevel=.02)
    k.box((q * 12.7, 23.2, 3.05), (.9, 8.3, .10), "pit_beam", bevel=.02)
    # Long cloths down the pillars, rotten at the hem
    for j in range(1, 6):
        y, n = -30 + j * 10, 6
        x = q * (P - 1.28)
        hem = [3.4 + rng.uniform(-.5, .7) for _ in range(n + 1)]
        put = lambda i, z: (x + q * (.10 * math.sin(i * 1.9 + j) + .05 * math.sin(z * 1.3 + i)), y + (i / n - .5) * 1.25 * (1 - .12 * (z < 5)), z)
        for i in range(n):
            zs = [np.linspace(8.9, h, 7) for h in (hem[i], hem[i + 1])]
            for r in range(6):
                f = [put(i, zs[0][r]), put(i + 1, zs[1][r]), put(i + 1, zs[1][r + 1]), put(i, zs[0][r + 1])]
                up.poly(f if q > 0 else f[::-1], "wool", True)
        up.beam((x, y - .75, 8.95), (x, y + .75, 8.95), .07, "iron")
k.wall((-W, L), (W, L), 0, H + 1, 1, "masonry", [(W, 5.4, 5, 8.6)])
k.wall((-W, -L), (W, -L), 0, H + 1, 1, "masonry")
for y in (-L + .62, L - .62):
    for z in (.25, 12.55):
        for x0, x1 in ((-W, -2.1), (2.1, W)) if z < 1 else ((-W, W),) if y < 0 else ((-W, -2.6), (2.6, W)):
            k.box(((x0 + x1) / 2, y, z), (x1 - x0, .3, .5 if z < 1 else .34), "ashlar", bevel=.05)
k.box((0, L + .2, 9.7), (5, .1, 8.6), "glass_lit")
for z in np.arange(6.1, 14, .7):
    k.box((0, L + .1, z), (5, .05, .035), "iron")
for x in (-1.25, 0, 1.25):
    k.box((x, L + .02, 8.4), (.18, .2, 6.0), "ashlar", bevel=.03)
for e in (-1, 1):
    side = [(e * 2.5 * (1 - (t / 8) ** 2), 10.4 + 3.6 * math.sin(t / 8 * math.pi / 2)) for t in range(9)]
    for (u0, z0), (u1, z1) in zip(side, side[1:]):
        f = [(u0, L - .52, z0), (u1, L - .52, z1), (e * 2.55, L - .52, z1), (e * 2.55, L - .52, z0)]
        k.poly(f if e < 0 else f[::-1], "ashlar")
    sweep(k, [(u, L - .55, z) for u, z in side], .34, "ashlar")
    k.box((e * 2.55, L - .55, 7.9), (.36, .36, 5.2), "ashlar", bevel=.05)
    for x0 in (-1.25, 1.25):
        sweep(k, [(x0 + e * 1.25 * (1 - (t / 5) ** 2), L + .02, 10.9 + 1.5 * math.sin(t / 5 * math.pi / 2)) for t in range(6)], .14, "ashlar")
k.box((0, L - .6, 5.35), (5.6, .6, .26), "ashlar", bevel=.05)
k.door((0, -L + .5, 0), math.pi, 3.4, 5.2)
for e in (-1, 1):
    sweep(k, [(e * 2.25, -L + .6, 0), (e * 2.25, -L + .6, 5.4)] + [(e * 2.25 * (1 - (t / 6) ** 2), -L + .6, 5.4 + 2.2 * math.sin(t / 6 * math.pi / 2)) for t in range(1, 7)], .5, "ashlar")
for i in range(3):
    k.box((0, 24.5 + i * .5, .1 + i * .2), (14 - i, 11 - i, .22), "marble", bevel=.02)
k.box((0, 26, 1.3), (3.4, 1.3, 1.1), "marble", bevel=.03)
k.box((0, 26, 1.9), (3.8, 1.6, .14), "marble", bevel=.03)
# The winged altarpiece behind the altar, black wood and tarnished gilt
for x, w, turn in ((0, 3.0, 0), (-2.25, 1.6, .35), (2.25, 1.6, -.35)):
    k.box((x, 28.1 - abs(x) * .12, 3.0), (w, .16, 3.2), "pit_plank", turn)
    for e in (-1, 1):
        k.box((x + e * (w / 2) * math.cos(turn), 28.1 - abs(x) * .12 - .06 + e * (w / 2) * math.sin(turn), 3.0), (.13, .26, 3.3), "brass", turn, bevel=.02)
    for z in (1.4, 2.95, 4.6):
        k.box((x, 28.1 - abs(x) * .12 - .08, z), (w, .2, .10), "brass", turn, bevel=.02)
    for e in (-1, 1):
        k.beam((x + e * w / 2, 28.05 - abs(x) * .12, 4.65), (x, 28.05 - abs(x) * .12, 4.65 + w * .42), .12, "brass")
k.box((0, 28.2, .95), (4.4, .7, .9), "pit_beam", bevel=.03)
# The rood on its chains, and three iron wheels of dead candles
up.box((0, 16, 10.2), (.34, .26, 4.4), "pit_beam", bevel=.03)
up.box((0, 16, 11.2), (2.9, .24, .32), "pit_beam", bevel=.03)
for e in (-1, 1):
    up.beam((e * 1.2, 16, 11.4), (e * 2.0, 16, 20.4), .045, "iron")
for y in (-18, -6, 6):
    ring = [(1.5 * math.cos(i / 16 * math.tau), y + 1.5 * math.sin(i / 16 * math.tau), 7.6) for i in range(17)]
    sweep(up, ring, .06, "iron", .16)
    for i in range(0, 16, 2):
        up.lathe((ring[i][0], ring[i][1], 7.68), [(.10, 0), (.10, .03), (.035, .04), (.035, .12 + .04 * (i % 3)), (0, .13 + .04 * (i % 3))], "wax", 6)
    for i in range(0, 16, 4):
        up.beam(ring[i], (0, y, 9.6), .03, "iron")
        up.beam(ring[i], ring[(i + 8) % 16], .05, "iron")
    up.beam((0, y, 9.6), (0, y, 20.8), .05, "iron")
k.done()
up.done()


# Magdeburg, 1631: only the paving and the city wall; the game sets the houses on it
k = Kit("city")
far = Kit("city_loose")
k.box((0, 88, -.4), (70, 200, .8), "paving")
for q in (-1, 1):
    k.box((q * 34, 88, 5), (2, 200, 10.5), "stone")
    far.box((q * 32.9, 88, 9.6), (.35, 198, .3), "ashlar", bevel=.05)
    for i, y in enumerate(np.arange(-9, 187, 2.6)):
        if rng.random() < .9:
            far.box((q * 33.5, y, 10.85), (.9, 1.5, 1.3 * rng.uniform(.75, 1)), "stone")
    for y in range(4, 187, 16):
        k.box((q * 32.6, y, 3.6), (1.0, 1.6, 7.2), "stone")
        k.box((q * 32.65, y, 7.3), (.95, 1.7, .25), "ashlar", bevel=.05)
for y, d in ((-11, 1), (187, -1)):
    k.box((0, y, 5), (70, 2, 10.5), "stone")
    far.box((0, y + d * 1.1, 9.6), (66, .35, .3), "ashlar", bevel=.05)
    for x in np.arange(-32, 33, 2.6):
        far.box((x, y + d * .5, 10.85), (1.5, .9, 1.3 * rng.uniform(.75, 1)), "stone")
    # A gate tower, shut
    k.box((0, y, 7.5), (9, 5, 15.5), "stone")
    far.box((0, y, 15.3), (9.6, 5.6, .4), "ashlar", bevel=.05)
    for x in np.arange(-4.2, 4.3, 1.68):
        far.box((x, y + d * 2.3, 16.1), (.9, .6, 1.2), "stone")
    k.box((0, y + d * 2.5, 2.4), (4.2, .16, 4.8), "pit_plank")
    for z in (.9, 2.4, 3.9):
        k.box((0, y + d * 2.62, z), (4.1, .06, .16), "iron")
    for e in (-1, 1):
        k.box((e * 2.35, y + d * 2.6, 2.3), (.55, .5, 4.6), "ashlar", bevel=.05)
        sweep(k, [(e * 2.35 * (1 - (t / 6) ** 2), y + d * 2.6, 4.6 + 2.0 * math.sin(t / 6 * math.pi / 2)) for t in range(7)], .5, "ashlar")


def town_house(x, y, rot, w, d, h):
    """Seen only over the wall: a tall gable with a few panes, half of them burnt out."""
    r = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(rot, 4, "Z")
    V = lambda a, b, c: tuple(r @ Vector((a, b, c)))
    rise, burnt = w * rng.uniform(.75, 1.05), rng.random() < .4
    m = ("plaster", "stone", "charred")[rng.integers(0, 3) if not burnt else 2]
    far.poly([V(-w / 2, 0, 0), V(w / 2, 0, 0), V(w / 2, 0, h), V(0, 0, h + rise), V(-w / 2, 0, h)], m)
    for e in (-1, 1):
        f = [V(e * w / 2, 0, 0), V(e * w / 2, d, 0), V(e * w / 2, d, h), V(e * w / 2, 0, h)]
        far.poly(f if e > 0 else f[::-1], m)
        f = [V(e * (w / 2 + .3), -.3, h - .3), V(e * (w / 2 + .3), d, h - .3), V(0, d, h + rise), V(0, -.3, h + rise)]
        if not burnt:
            far.poly(f if e > 0 else f[::-1], "slate")
        else:
            for i in range(6):
                far.beam(V(e * w / 2, i * d / 5, h), V(0, i * d / 5, h + rise), .22, "charred")
    for z in np.arange(10.6, h + rise * .5, 2.6):
        n = 3 if z < h else 1
        for i in range(n):
            a = (i - (n - 1) / 2) * w / 3.4
            far.poly([V(a - .45, -.06, z), V(a + .45, -.06, z), V(a + .45, -.06, z + 1.4), V(a - .45, -.06, z + 1.4)], "void" if burnt or rng.random() < .5 else "glass_lit")


for q in (-1, 1):
    y = -8.0
    while y < 186:
        w = rng.uniform(6.5, 10)
        town_house(q * rng.uniform(39, 47), y + w / 2, -q * math.pi / 2, w, 11, rng.uniform(12.5, 18))
        y += w + rng.uniform(.3, 5)
for y, rot in ((-17, math.pi), (193, 0)):
    x = -30.0
    while x < 30:
        w = rng.uniform(6.5, 10)
        town_house(x + w / 2, y + rng.uniform(0, 5) * (1 if rot == 0 else -1), rot, w, 11, rng.uniform(12.5, 18))
        x += w + rng.uniform(.3, 3)
for x, y, high in ((-58, 60, 30), (-55, 72, 30), (62, 130, 36)):
    far.box((x, y, high / 2), (6, 6, high), "stone")
    far.lathe((x, y, high), [(4.4, 0), (3.2, 1.5), (1.0, 9), (0, 15)], "slate", 8, False)
k.done()
far.done()

# A town house burnt to its walls: broken tops, empty windows, one gable left standing, the roof lying inside
k = Kit("town_ruin")
for a, b, h, holes in (((-4, -3), (4, -3), 5.6, [(4, 1, 1.4, 2.4), (1.5, 1.9, .9, 1.4), (6.5, 1.9, .9, 1.4), (1.5, 4.4, .9, 1.5), (4, 4.4, .9, 1.5), (6.5, 4.4, .9, 1.5)]), ((4, -3), (4, 3), 5.0, [(3, 1.9, .9, 1.4)]), ((4, 3), (-4, 3), 3.4, []), ((-4, 3), (-4, -3), 5.2, [(3, 1.9, .9, 1.4)])):
    L_ = math.dist(a, b)
    d = Vector(((b[0] - a[0]) / L_, (b[1] - a[1]) / L_, 0))
    for c, z, w, g_ in holes:
        p = Vector((*a, 0)) + d * c
        for e in (-1, 1):
            k.box((p.x + d.x * e * (w / 2 + .08), p.y + d.y * e * (w / 2 + .08), z - 1 + g_ / 2), (.18, .56, g_), "ashlar", math.atan2(d.y, d.x), bevel=.03)
        k.box((p.x, p.y, z - 1 + g_ + .1), (w + .5, .56, .2), "ashlar", math.atan2(d.y, d.x), bevel=.03)
    # Two storeys of holes: the wall is laid in two bands
    for z0, z1 in ((-1, 3.0), (3.0, h)):
        hs = [(c, z - 1 - z0, w, g_) for c, z, w, g_ in holes if z0 <= z - 1 < z1 and z - 1 + g_ <= z1 + .01]
        k.wall(a, b, z0, z1, .45, "stone", hs)
    for i in range(int(L_ / .7)):
        p = Vector((*a, 0)) + d * (i + .5) * .7
        t = 1 - abs((i + .5) * .7 / L_ * 2 - 1)
        k.box((p.x, p.y, h + (.1 + (2.3 * t if a[1] == b[1] == -3 else .4)) / 2), (.7, .44, .1 + (2.3 * t if a[1] == b[1] == -3 else .4) + rng.uniform(0, .5)), "stone", math.atan2(d.y, d.x), bevel=0)
# The doorway is choked: a chase must not end among the beams inside
for i in range(16):
    q = rng.uniform(.35, .6)
    k.box((rng.uniform(-.55, .55), -3 + rng.uniform(-.25, .5), .12 + i * .075), (q * 1.4, q, q * .8), "stone" if i % 3 else "ashlar", rng.uniform(0, 3), (rng.uniform(-.3, .3), rng.uniform(-.3, .3)), bevel=.04, jitter=.02)
for x0, z0, x1, z1 in ((-.75, .1, .7, 2.3), (.75, .3, -.6, 1.9), (-.8, 1.45, .8, 1.6)):
    k.beam((x0, -3.18, z0), (x1, -3.12, z1), .17, "charred")
for i in range(13):
    x, y = rng.uniform(-3, 3), rng.uniform(-2, 2)
    a = rng.uniform(0, 6.3)
    k.beam((x, y, .1), (x + math.cos(a) * 2.2, y + math.sin(a) * 1.4, rng.uniform(.3, 4.2)), .2, "charred")
for x in (-2.6, -.9, .9, 2.6):
    k.beam((x, -3.1, 3.05), (x + rng.uniform(-.3, .3), rng.uniform(-1, 3), rng.uniform(1.5, 3.05)), .2, "charred")
k.done()

# What fell out of the houses into the street
for n in range(2):
    k = Kit("debris_%d" % n)
    for i in range(46):
        a, r = rng.uniform(0, 6.3), abs(rng.normal(0, 1.0))
        q = .30 * rng.uniform(.25, 1) ** 1.5
        x, y = math.cos(a) * r * 1.5, math.sin(a) * r * .8
        k.box((x, y, max(0, .55 - r * .38) + q * .3), (q * 1.7, q * 1.2, q), "masonry" if i % 3 else "slate", a * 3, (rng.uniform(-.5, .5), rng.uniform(-.5, .5)), bevel=q * .18, jitter=q * .10)
    for i in range(6):
        a = rng.uniform(0, 6.3)
        c = Vector((rng.uniform(-1, 1), rng.uniform(-.5, .5), rng.uniform(.1, .4)))
        t = Vector((math.cos(a), math.sin(a), rng.uniform(-.05, .30))) * rng.uniform(.7, 1.6)
        k.beam(c - t * .5, c + t, .14, "charred")
    k.done()

# The crypt under Kaltental: a stair, a gallery of the dead, a hall with two chapels, and the first church at the bottom
k = Kit("crypt")


def chamber(x0, x1, y0, y1, h, z=0.0, holes=((), (), (), ())):
    """Four walls, floor and ribbed ceiling. holes: doorways in the south, north, west and east walls."""
    k.box(((x0 + x1) / 2, (y0 + y1) / 2, z - .3), (x1 - x0 + 1, y1 - y0 + 1, .6), "slab" if x1 - x0 > 7 else "flag")
    k.box(((x0 + x1) / 2, (y0 + y1) / 2, z + h + .3), (x1 - x0 + 1, y1 - y0 + 1, .6), "stone")
    for a, b, g in (((x0, y0), (x1, y0), holes[0]), ((x0, y1), (x1, y1), holes[1]), ((x0, y0), (x0, y1), holes[2]), ((x1, y0), (x1, y1), holes[3])):
        k.wall(a, b, z, z + h, .7, "stone", g)
    for y in np.arange(y0 + 2, y1 - .5, 4):
        for s in range(8):
            t0, t1 = s / 8 * math.pi, (s + 1) / 8 * math.pi
            r = (x1 - x0) / 2 - .3
            k.beam(((x0 + x1) / 2 - r * math.cos(t0), y, z + h - 1.8 + 1.7 * math.sin(t0)), ((x0 + x1) / 2 - r * math.cos(t1), y, z + h - 1.8 + 1.7 * math.sin(t1)), .42, "ashlar")
        for q in (-1, 1):
            k.box(((x0 + x1) / 2 + q * (r + .02), y, z + h - 1.95), (.62, .58, .34), "ashlar", bevel=.06)


def shelves(x, y0, y1, z, face, rows=3):
    """Shelves along a wall. The game lays the dead on them (Director._dead holds the same places)."""
    for r in range(rows):
        k.box((x, (y0 + y1) / 2, z + r * .46 - .05), (.5, y1 - y0, .07), "pit_plank")
        for y in np.linspace(y0 + .15, y1 - .15, max(2, round((y1 - y0) / 2.6) + 1)):
            k.box((x + face * .02, y, z + r * .46 - .25), (.44, .09, .36), "pit_beam")


chamber(-3, 3, -4, 34, 4.4, 0, ((), [(3, 0, 2.6, 3.0)], (), ()))
for q in (-1, 1):
    for y in range(0, 32, 5):
        shelves(q * 2.45, y - 1.6, y + 1.6, .5, -q)
chamber(-10, 10, 34.7, 56, 6.2, 0, ([(10, 0, 2.6, 3.0)], [(10, 0, 3.0, 3.4)], [(10, 0, 2.6, 3.0)], [(10, 0, 2.6, 3.0)]))
for x in (-5, 5):
    for y in (40, 50):
        k.lathe((x, y, 0), [(.95, 0), (.95, .5), (.65, .8), (.6, 4.6), (1.0, 5.4), (1.0, 6.2)], "ashlar", 8, False)
for q in (-1, 1):
    a, b = sorted((q * 10.7, q * 24))
    chamber(a, b, 38, 51.5, 5.0, 0, ((), (), [(6.7, 0, 2.6, 3.0)] if q > 0 else (), [(6.7, 0, 2.6, 3.0)] if q < 0 else ()))
    shelves(q * 23.3, 39.5, 50, .5, -q, 5)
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
        k.lathe((q * 19, y, -6), [(1.2, 0), (1.2, .6), (.8, 1.0), (.75, 8.4), (1.3, 9.4), (1.3, 11)], "ashlar", 8, False)
for q in (-1, 1):
    shelves(q * 22.2, 83, 114, -5.4, -q, 7)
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

# The dead themselves: a skull without its jaw, looking along +x, and an arm's length of thigh bones stacked with their knuckles out
k = Kit("skull")


def skull_at(p):
    def ell(c, r):
        d = [(p[i] - c[i]) / r[i] for i in range(3)]
        k0 = math.sqrt(sum(v * v for v in d))
        k1 = math.sqrt(sum((v / r[i]) ** 2 for i, v in enumerate(d))) or 1e-6
        return k0 * (k0 - 1) / k1

    def join(a, b, w):
        t = max(w - abs(a - b), 0) / w
        return min(a, b) - t * t * w / 4

    x, y, z = p
    m = (x, abs(y), z)
    ball = lambda c, r: math.dist(m, c) - r
    d = join(ell((-.012, 0, .094), (.092, .070, .066)), ell((.045, 0, .046), (.036, .046, .052)), .03)
    d = join(d, ball((.050, .054, .046), .013), .022)
    d = join(d, ball((.074, .026, .086), .012), .016)
    d = join(d, ell((.056, 0, .014), (.030, .029, .024)), .014)
    d = -join(-d, ball((.020, .092, .052), .030), .012)
    d = -join(-d, ball((.088, .0305, .063), .0195), .005)
    return -join(-d, ell((.088, 0, .036), (.018, .0095, .017)), .004)


b = bmesh.new()
bmesh.ops.create_icosphere(b, subdivisions=5, radius=1)
for v in b.verts:
    d, t, c = v.co.copy(), .16, Vector((.012, 0, .066))
    for _ in range(70):
        t -= skull_at(c + d * t) * .7
    v.co = c + d * t
    v.co.z = max(v.co.z, -.006)
me = bpy.data.meshes.new("s")
b.to_mesh(me)
b.free()
o = bpy.data.objects.new("s", me)
bpy.context.scene.collection.objects.link(o)
m = o.modifiers.new("d", "DECIMATE")
m.ratio = .15
with bpy.context.temp_override(object=o, active_object=o):
    bpy.ops.object.modifier_apply(modifier="d")
b = bmesh.new()
b.from_mesh(o.data)
bpy.data.objects.remove(o)
hollow = lambda c: math.dist((c.x, abs(c.y), c.z), (.082, .0305, .063)) < .0195 or (abs(c.y) < .0085 and c.x < .078 and c.x > .05 and .024 < c.z < .050)
vs = [k.bm.verts.new(v.co) for v in b.verts]
for f in b.faces:
    g = k.bm.faces.new([vs[v.index] for v in f.verts])
    g.smooth, g.material_index = True, k.mat("void" if hollow(f.calc_center_median()) else "old_bone")
b.free()
for i in range(8):
    a = (i - 3.5) * .30
    k.box((.057 + .029 * math.cos(a), .027 * math.sin(a), -.008), (.007, .0075, .017), "old_bone", a, bevel=0)
k.done()
k = Kit("thigh_bones")
for r in range(3):
    for i in range(14):
        y, z, x = (i + .5 * (r % 2) + .25) / 14 - .5 + rng.normal(0, .004), .031 + r * .057, rng.uniform(.10, .16)
        for e in (-1, 1):
            b = bmesh.new()
            bmesh.ops.create_icosphere(b, subdivisions=1, radius=.027)
            k.take(b, Matrix.Translation((x, y + e * .015, z + e * rng.uniform(-.008, .008))) @ Matrix.Diagonal((1.25, .85, 1.1, 1)), "old_bone", True)
k.box((-.02, 0, .085), (.22, 1.0, .165), "void")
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


def freeze(name, runs, halls, seed):
    """What the frost built in an ice cave: <name>_timber is solid (frozen falls down the walls, stumps and broken blocks at their foot), <name>_loose hangs from the roof."""
    me = bpy.data.objects[name].data
    tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    dice = np.random.default_rng(seed)
    solid, loose, ice = Kit(name + "_timber"), Kit(name + "_loose"), "scree_" + name

    def reach(p, d, far=40.0):
        hit = tree.ray_cast(Vector(p), Vector(d), far)
        return hit[3] if hit[0] else None

    def spike(k, x, y, z0, z1, r, seg=7, rings=6):
        """From its root at z0 to its point at z1, knotted and never quite straight."""
        off, bend = Vector(dice.uniform(0, 90, 3)), Vector((*dice.normal(0, .05, 2), 0)) * abs(z1 - z0)
        g = []
        for i in range(rings + 1):
            t = i / rings
            w = r * (1 - t) ** .8 * (1 + .35 * noise.noise(off + Vector((0, 0, t * 5)))) + (r * .9 * (1 - t * 6) if t < 1 / 6 else 0)
            c = Vector((x, y, z0 + (z1 - z0) * t)) + bend * t * t
            g.append([c + Vector((math.cos(a), math.sin(a), 0)) * w * (1 + .30 * noise.noise(off + Vector((math.cos(a), math.sin(a), t * 2)))) for a in np.arange(seg) / seg * math.tau])
        for i in range(rings):
            for j in range(seg):
                f = [g[i][j], g[i][(j + 1) % seg], g[i + 1][(j + 1) % seg], g[i + 1][j]]
                k.poly(f if z1 > z0 else f[::-1], ice, True)

    def hang(x, y, n, wide, low):
        """A family of icicles round one long one; low: no point comes nearer to the floor."""
        for i in range(n):
            a, q = dice.uniform(0, 6.3), wide * dice.uniform(0, 1) ** .7 * (i > 0)
            px, py = x + math.cos(a) * q, y + math.sin(a) * q
            up = reach((px, py, 1.4), (0, 0, 1))
            if up is None or up + 1.4 < low + .4:
                continue
            top = up + 1.4
            L = min(top - low, (.30 * top if i == 0 else .16 * top) * dice.uniform(.6, 1.35))
            spike(loose, px, py, top + .25, top - L, .05 + L * dice.uniform(.055, .085), 7 if L > 1 else 5, 6 if L > 1 else 4)

    for run in runs:
        for a, b in zip(run, run[1:]):
            a, b = Vector((*a, 0)), Vector((*b, 0))
            d = (b - a).normalized()
            for i in range(int((b - a).length / 1.7)):
                p = a + d * (i + dice.uniform(.2, .8)) * 1.7 + Vector((-d.y, d.x, 0)) * dice.uniform(-1.9, 1.9)
                hang(p.x, p.y, dice.integers(3, 8), .7, 2.75)
    for x, y, rx, ry, around in halls:
        for i in range(int(rx * ry / 5)):
            a, q = dice.uniform(0, 6.3), math.sqrt(dice.uniform(.08, 1)) * .93
            hang(x + math.cos(a) * rx * q, y + math.sin(a) * ry * q, dice.integers(4, 11), 1.5, 3.6)
        for i in range(around):
            a = (i + dice.uniform(-.25, .25)) / around * math.tau
            d, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            low = reach((x, y, .6), d)
            # Not where a tunnel comes in
            if low is None or low > max(rx, ry) + 3 or any((w := reach((x, y, 1.2), (d + side * q).normalized())) is None or w > low + 2.5 for q in (-.16, .16)):
                continue
            c = Vector((x, y, 0)) + d * low
            if i % 3 == 0:
                # A fall that froze: pillars side by side, half in the wall
                for q in np.arange(-2, 2.1, .62):
                    p = c + side * (q + dice.uniform(-.15, .15)) - d * (.35 + .45 * (1 - abs(q) / 2))
                    up = reach((p.x, p.y, 1.0), (0, 0, 1))
                    if up is None:
                        continue
                    r, off = dice.uniform(.32, .60) * (1.1 - abs(q) * .22), Vector(dice.uniform(0, 90, 3))
                    top, seg, g = up + 1.4, 8, []
                    for j in range(13):
                        t = j / 12
                        w = r * (.62 + 1.5 * abs(t - .5) ** 1.6 * 1.4) * (1 + .30 * noise.noise(off + Vector((0, 0, t * 6))))
                        o = side * .22 * noise.noise(off + Vector((7, 0, t * 3)))
                        g.append([p + o + Vector((math.cos(b), math.sin(b), 0)) * w * (1 + .25 * noise.noise(off + Vector((math.cos(b), math.sin(b), t * 4)))) + Vector((0, 0, top * t - .2)) for b in np.arange(seg) / seg * math.tau])
                    for j in range(12):
                        for m_ in range(seg):
                            solid.poly([g[j][m_], g[j][(m_ + 1) % seg], g[j + 1][(m_ + 1) % seg], g[j + 1][m_]], ice, True)
            elif i % 3 == 1:
                for _ in range(dice.integers(3, 7)):
                    p = c - d * dice.uniform(.1, .9) + side * dice.uniform(-1.4, 1.4)
                    h = dice.uniform(.35, 1.5)
                    spike(solid, p.x, p.y, -.15, h, .16 + h * .20)
            else:
                # Blocks that broke off the roof
                for _ in range(dice.integers(3, 7)):
                    s_ = dice.uniform(.25, 1.0)
                    p = c - d * dice.uniform(0, 1.0) + side * dice.uniform(-1.5, 1.5)
                    solid.box((p.x, p.y, s_ * .25), (s_ * 1.4, s_, s_ * .8), ice, dice.uniform(0, 3), tuple(dice.uniform(-.5, .5, 2)), bevel=s_ * .07, jitter=s_ * .09)
    solid.done()
    loose.done()


freeze("lair", [[(0, -2), (0, 16), (6, 30), (0, 42)], [(0, 84), (0, 95)]], [(0, 64, 23, 20, 30), (0, 104, 9, 8, 0)], 17)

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

# The dining hall of the abbey: a cloister passage, then two long tables under an open timber roof, and a dais kept clear at the end
k = Kit("hall")
over = Kit("hall_loose")
W, Y0, Y1, H = 15, 20.7, 86, 9.5
k.box((0, 7.8, -.3), (7, 24.9, .6), "flag")
k.box((0, 7.8, 4.7), (7, 25.4, .6), "stone")
for q in (-1, 1):
    k.wall((q * 3, -4), (q * 3, Y0), 0, 4.4, .7, "stone")
    for y in range(-2, 20, 4):
        k.box((q * 2.55, y, 1.6), (.34, .5, 3.2), "ashlar", bevel=.05)
for y in range(-2, 20, 4):
    for s in range(8):
        t0, t1 = s / 8 * math.pi, (s + 1) / 8 * math.pi
        k.beam((-2.5 * math.cos(t0), y, 3.1 + 1.2 * math.sin(t0)), (-2.5 * math.cos(t1), y, 3.1 + 1.2 * math.sin(t1)), .34, "ashlar")
k.wall((-3, -4), (3, -4), 0, 4.4, .7, "stone")
k.door((0, -3.6, 0), math.pi, 2.0, 3.0)
k.box((0, (Y0 + Y1) / 2, -.3), (W * 2 + 2, Y1 - Y0 + 2, .6), "slab")
k.wall((-W, Y0), (W, Y0), 0, 20, .9, "masonry", [(W, 0, 2.8, 3.4)])
k.wall((-W, Y1), (W, Y1), 0, 20, .9, "masonry")
bays = [Y0 + 5 + i * 8 for i in range(8)]
for q in (-1, 1):
    k.wall((q * W, Y0), (q * W, Y1), 0, H + .6, .9, "masonry", [(y - Y0, 3.6, 1.9, 4.4) for y in bays])
    for z, h, d in ((.25, .5, .24), (3.25, .22, .20)):
        k.box((q * (W - .45 - d / 2), (Y0 + Y1) / 2, z), (d, Y1 - Y0, h), "ashlar", bevel=.05)
    # Wainscot of dark boards, as high as a seated monk leans
    k.box((q * (W - .52), (Y0 + Y1) / 2, 1.35), (.10, Y1 - Y0, 1.7), "pit_plank")
    for y in np.arange(Y0 + .8, Y1, 1.6):
        k.box((q * (W - .60), y, 1.35), (.10, .14, 1.75), "pit_beam", bevel=.02)
    for y in bays:
        k.box((q * (W + .2), y, 5.8), (.1, 1.9, 4.4), "glass_lit")
        for z in np.arange(3.9, 8, .7):
            k.box((q * (W + .1), y, z), (.05, 1.9, .035), "iron")
        k.box((q * (W + .05), y, 5.8), (.16, .13, 4.4), "ashlar", bevel=.03)
        k.box((q * (W - .52), y, 3.52), (.44, 2.4, .20), "ashlar", bevel=.05)
        for e in (-1, 1):
            k.box((q * (W - .50), y + e * 1.05, 5.8), (.26, .24, 4.6), "ashlar", bevel=.05)
            k.beam((q * (W - .50), y + e * 1.15, 7.95), (q * (W - .50), y, 9.15), .26, "ashlar")
# Hammer beams: posts on corbels, a brace, the beam, a tie across, rafters to the ridge
for y in [Y0 + 1 + i * 8 for i in range(9)]:
    for q in (-1, 1):
        k.box((q * (W - .7), y, 5.2), (.7, .8, .6), "ashlar", bevel=.08)
        k.beam((q * (W - .62), y, 5.4), (q * (W - .62), y, H + .4), .42, "pit_beam")
        over.beam((q * (W - .4), y, H), (q * (W - 5.4), y, H), .46, "pit_beam")
        for s in range(5):
            t0, t1 = s / 5 * math.pi / 2, (s + 1) / 5 * math.pi / 2
            over.beam((q * (W - .7 - 4.2 * (1 - math.cos(t0))), y, 6.0 + 3.7 * math.sin(t0)), (q * (W - .7 - 4.2 * (1 - math.cos(t1))), y, 6.0 + 3.7 * math.sin(t1)), .30, "pit_beam")
        over.beam((q * (W - 5.2), y, H), (q * (W - 5.2), y, 14.6), .38, "pit_beam")
        for s in range(5):
            t0, t1 = s / 5 * math.pi / 2, (s + 1) / 5 * math.pi / 2
            over.beam((q * (W - 5.2) * math.cos(t0) , y, 11.0 + 5.2 * math.sin(t0)), (q * (W - 5.2) * math.cos(t1), y, 11.0 + 5.2 * math.sin(t1)), .28, "pit_beam")
        over.beam((q * W, y, H + .3), (0, y, 19.4), .36, "pit_beam")
    over.beam((-(W - 5.2), y, 14.6), (W - 5.2, y, 14.6), .36, "pit_beam")
for q in (-1, 1):
    for s in range(1, 6):
        x, z = q * W * (1 - s / 6), H + .55 + (19.4 - H) * s / 6
        over.beam((x, Y0, z), (x, Y1, z), .24, "pit_beam")
    f = [(q * (W + .5), Y0, H + .3), (q * (W + .5), Y1, H + .3), (0, Y1, 19.9), (0, Y0, 19.9)]
    over.poly(f if q < 0 else f[::-1], "pit_plank")
# Two tables of one length, worn hollow, with benches; the cloths hang to the bench
TABLES, T0, T1 = 6.2, 27.0, 57.0
for q in (-1, 1):
    for i in range(3):
        k.box((q * TABLES + (i - 1) * .42, (T0 + T1) / 2, .80 + rng.uniform(-.006, .006)), (.40, T1 - T0, .075), "plank_old_in", bevel=.012)
    for y in np.arange(T0 + .8, T1, 3.55):
        for e in (-1, 1):
            k.beam((q * TABLES + e * .50, y, 0), (q * TABLES + e * .30, y, .78), .13, "beam_in")
        k.box((q * TABLES, y, .66), (1.05, .14, .13), "beam_in", bevel=.02)
    k.box((q * TABLES, (T0 + T1) / 2, .20), (.10, T1 - T0 - 1.6, .14), "beam_in", bevel=.02)
    for e in (-1, 1):
        x = q * TABLES + e * 1.05
        k.box((x, (T0 + T1) / 2, .445), (.34, T1 - T0, .06), "plank_old_in", bevel=.012)
        for y in np.arange(T0 + .5, T1, 3.3):
            k.box((x, y, .21), (.28, .09, .42), "beam_in", bevel=.02)
# The hearths, one in the middle of each long wall
for q in (-1, 1):
    y = 41.7
    x = q * (W - 1.05)
    for e in (-1, 1):
        k.box((x, y + e * 1.75, 1.25), (1.2, .55, 2.5), "ashlar", bevel=.06)
    k.box((x, y, 2.72), (1.5, 4.5, .5), "ashlar", bevel=.08)
    for i in range(5):
        k.box((q * (W - .95 + i * .09), y, 3.2 + i * .62), (1.2 - i * .16, 3.6 - i * .55, .64), "masonry")
    k.box((x + q * .30, y, 1.25), (.3, 3.0, 2.4), "charred")
    k.box((x, y, .07), (1.7, 3.9, .14), "flag")
# The dais and the abbot's chair, and the door behind it that leads to the church
k.box((0, 82.6, .11), (15, 5.6, .22), "marble", bevel=.02)
for x in (-4.6, 4.6):
    k.box((x, 84.6, 1.0), (.9, .8, 1.5), "pit_beam", bevel=.03)
    k.box((x, 85.0, 2.2), (1.1, .14, 3.4), "pit_plank", bevel=.02)
    for e in (-1, 1):
        k.beam((x + e * .55, 85.0, 3.9), (x, 85.0, 4.9), .12, "pit_beam")
k.door((0, 85.5, 0), 0, 2.4, 3.8)
for e in (-1, 1):
    sweep(k, [(e * 1.6, 85.4, 0), (e * 1.6, 85.4, 3.9)] + [(e * 1.6 * (1 - (t / 6) ** 2), 85.4, 3.9 + 1.7 * math.sin(t / 6 * math.pi / 2)) for t in range(1, 7)], .42, "ashlar")
for i in range(5): # what the walls were hung with
    for q in (-1, 1):
        y, n = Y0 + 9 + i * 16 if i < 4 else Y1 - 7, 6
        if abs(y - 41.7) < 3:
            continue
        hem = [1.2 + rng.uniform(-.4, .6) for _ in range(n + 1)]
        put = lambda i_, z: (q * (W - .62 + .07 * math.sin(i_ * 1.9 + z)), y + (i_ / n - .5) * 2.0, z)
        for i_ in range(n):
            zs = [np.linspace(8.6, h, 6) for h in (hem[i_], hem[i_ + 1])]
            for r in range(5):
                f = [put(i_, zs[0][r]), put(i_ + 1, zs[1][r]), put(i_ + 1, zs[1][r + 1]), put(i_, zs[0][r + 1])]
                over.poly(f if q > 0 else f[::-1], "wool", True)
        over.beam((q * (W - .62), y - 1.15, 8.65), (q * (W - .62), y + 1.15, 8.65), .07, "iron")
k.done()
over.done()

# ---- A freight wagon that got no farther: one wheel off, down on that corner, the canvas in rags. Its axles are at y -1.05 and 1.05
k = Kit("wagon")
wr = np.random.default_rng(41)


def wheel(k, at, r, spokes=10, rot=None):
    """Felloes, an iron tyre, spokes and a nave; it turns about x unless rot lays it down."""
    m = Matrix.Translation(at) @ (rot or Matrix.Identity(4))
    n = 30
    ring = lambda a, rr, x: m @ Vector((x, math.cos(a) * rr, math.sin(a) * rr))
    for lo, hi, w, stuff in ((r - .085, r - .012, .036, "plank_old"), (r - .012, r, .040, "iron")):
        for i in range(n):
            a, b = i / n * math.tau, (i + 1) / n * math.tau
            for q in ([ring(a, hi, -w), ring(b, hi, -w), ring(b, hi, w), ring(a, hi, w)], [ring(a, lo, w), ring(b, lo, w), ring(b, lo, -w), ring(a, lo, -w)],
                      [ring(a, lo, -w), ring(b, lo, -w), ring(b, hi, -w), ring(a, hi, -w)], [ring(a, hi, w), ring(b, hi, w), ring(b, lo, w), ring(a, lo, w)]):
                k.poly(q, stuff)
    for i in range(spokes):
        a = i / spokes * math.tau + .1
        k.beam(ring(a, .06, 0), ring(a, r - .07, 0), .042, "plank_old", .030)
    hub = bmesh.new()
    bmesh.ops.create_cone(hub, cap_ends=True, segments=14, radius1=.095, radius2=.075, depth=.26)
    k.take(hub, m @ Matrix.Rotation(math.pi / 2, 4, "Y"), "beam", True)
    for x in (-.085, .085):
        band = bmesh.new()
        bmesh.ops.create_cone(band, cap_ends=True, segments=14, radius1=.097, radius2=.097, depth=.03)
        k.take(band, m @ Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), "iron", True)


# And one that is still on the road: four wheels, a sound canvas, and shafts for one horse, which stands 3.3 before its middle
for whole in (False, True):
    if whole:
        k = Kit("wagon_whole")
        wr = np.random.default_rng(41)
    Z = .84
    for x in (-.36, .36):
        k.beam((x, -1.55, Z - .07), (x, 1.55, Z - .07), .10, "beam", .12)
    for y, r in ((-1.05, .58), (1.05, .48)):
        k.beam((-.80, y, r), (.80, y, r), .085, "beam")
        k.box((0, y, (r + Z - .1) / 2 + .02), (.86, .16, max(Z - .1 - r, .06)), "beam")
        for q in (-1, 1):
            if whole or not (y > 0 and q > 0):
                wheel(k, (q * .72, y, r), r)
    for i in range(7):
        k.box((-.45 + i * .15, 0, Z), (.142, 3.1, .034), "plank_old", jitter=.003)
    for q in (-1, 1):
        for i in range(3):
            k.box((q * (.55 + .045 * i), wr.uniform(-.03, .03), Z + .12 + i * .185), (.030, 3.1, .165), "plank_old", tilt=(0, q * .22), jitter=.004)
        for y in (-1.45, -.5, .5, 1.45):
            k.beam((q * .555, y, Z - .08), (q * .70, y, Z + .62), .05)
    for y, tall in ((-1.53, 3), (1.53, 2)):
        for i in range(tall):
            k.box((0, y, Z + .12 + i * .185), (1.06 + .08 * i, .030, .165), "plank_old", jitter=.004)
    # Hoops, and what is left of the canvas
    Y = np.linspace(-1.40, 1.40, 5)
    arch = lambda t, y, r=.0: (math.cos(t) * (.70 + r), y, Z + .60 + math.sin(t) * (.98 + r))
    for y in Y:
        for j in range(12):
            k.beam(arch(j / 12 * math.pi, y), arch((j + 1) / 12 * math.pi, y), .030, "plank_old", .016)
    n, m = 36, 32
    sag = lambda j: .055 * abs(math.sin(j / n * 4 * math.pi))
    P = [[Vector(arch(i / m * math.pi, -1.46 + 2.92 * j / n, .022 - sag(j) + .012 * math.sin(i * 1.3 + j * .9))) for i in range(m + 1)] for j in range(n + 1)]
    for j in range(n):
        for i in range(m):
            # torn from the front corner over the fallen wheel, and in holes elsewhere
            gone = noise.noise(Vector((i * .16, j * .15, 3.7))) + max(0, (j - 21) / 15) * max(0, 1 - i / 20) * 1.5
            if gone > .42 and not whole:
                continue
            f = [P[j][i], P[j][i + 1], P[j + 1][i + 1], P[j + 1][i]]
            k.poly(f, "linen", True)
            k.poly([v * .992 + Vector((0, 0, .004)) for v in reversed(f)], "linen", True)
    if whole:
        for q in (-1, 1):
            k.beam((q * .30, 1.05, .52), (q * .38, 2.0, .74), .07, "beam")
            k.beam((q * .38, 1.98, .735), (q * .37, 4.15, 1.02), .065, "beam", .05)
            k.beam((q * .375, 3.55, .94), (q * .30, 3.62, 1.30), .03, "hide")
        k.beam((-.46, 1.85, .72), (.46, 1.85, .72), .07, "beam")
    else:
        # The pole, dropped where the horses were cut loose
        k.beam((0, 1.10, .46), (.22, 3.55, .30), .085)
        k.beam((-.42, 1.75, .44), (.50, 1.68, .44), .06)
        turn = Matrix.Translation((0, -1.05, 0)) @ Matrix.Rotation(-.105, 4, "X") @ Matrix.Rotation(.135, 4, "Y") @ Matrix.Translation((0, 1.05, 0))
        for v in k.bm.verts:
            v.co = turn @ v.co
        low = min(v.co.z for v in k.bm.verts)
        wheel(k, (1.25, 1.75, .13), .48, rot=Matrix.Rotation(1.42, 4, "Y") @ Matrix.Rotation(.3, 4, "X"))
        print("WAGON lowest", round(low, 2))
    k.done()

# A market stall: a counter to the street under a striped roof of cloth, room for one behind it
for n, (one, two) in enumerate((("linen", "wool"), ("hide", "linen"), ("linen", "linen"))):
    k = Kit("stall_%d" % n)
    for x in (-1.35, 1.35):
        k.beam((x, -.75, -.3), (x, -.75, 2.18), .09)
        k.beam((x, .85, -.3), (x, .85, 2.62), .09)
        k.beam((x, -1.25, 2.02), (x, .95, 2.65), .06)
    k.beam((-1.45, -.75, 2.18), (1.45, -.75, 2.18), .07)
    k.beam((-1.45, .85, 2.62), (1.45, .85, 2.62), .07)
    # The counter, boarded up in front, and a shelf behind
    k.box((0, -.55, .93), (2.75, .72, .06), "plank_old")
    for i in range(9):
        k.box((-1.2 + i * .3, -.86, .47 + rng.uniform(-.015, .015)), (.285, .03, .86), "plank", tilt=(0, rng.uniform(-.01, .01)))
    k.box((0, .80, .62), (2.6, .34, .04), "plank_old")
    k.box((0, .80, 1.30), (2.6, .30, .04), "plank_old")
    sag = lambda u, v: 2.68 - .66 * v - .07 * math.sin(u * math.pi * 2) ** 2 * math.sin(v * math.pi)
    m = 12
    for i in range(m):
        for j in range(5):
            f = [(-1.6 + 3.2 * a / m, .98 - 2.35 * b / 5, sag(a / m, b / 5)) for a, b in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))]
            k.poly(f, (one, two)[i // 2 % 2], True)
            k.poly([(x, y, z - .012) for x, y, z in reversed(f)], (one, two)[i // 2 % 2], True)
        # The scalloped edge that hangs in front
        a, b = -1.6 + 3.2 * i / m, -1.6 + 3.2 * (i + 1) / m
        f = [(a, -1.37, 2.02), (a, -1.385, 1.86), ((a + b) / 2, -1.39, 1.78), (b, -1.385, 1.86), (b, -1.37, 2.02)]
        k.poly(f, (one, two)[i // 2 % 2])
        k.poly([(x, y + .01, z) for x, y, z in reversed(f)], (one, two)[i // 2 % 2])
    k.done()

# A draw well: a ring of stone, two posts, a little roof, the roller with its rope and pail
k = Kit("well")
for row_ in range(4):
    for i in range(12):
        a = (i + .5 * (row_ % 2)) / 12 * math.tau
        k.box((math.cos(a) * .95, math.sin(a) * .95, -.28 + row_ * .3), (.50, .30, .29), "stone", a + math.pi / 2, bevel=.03, jitter=.012)
k.lathe((0, 0, .5), [(.82, 0), (0, 0)], "void", 16, False)
for x in (-1.05, 1.05):
    k.beam((x, 0, -.3), (x, 0, 2.3), .14)
k.beam((-1.15, 0, 1.75), (1.15, 0, 1.75), .15, "bark")
k.beam((1.15, 0, 1.75), (1.32, 0, 1.75), .04, "iron")
k.beam((1.32, 0, 1.75), (1.32, .28, 1.60), .04, "iron")
k.beam((0, .07, 1.75), (0, .07, 1.18), .02, "rope")
k.lathe((0, .07, .90), [(.0, 0), (.12, 0), (.15, .26), (.13, .26), (.10, .02)], "plank_old", 12)
k.roof(2.1, 1.5, 2.3, .8, .3)
k.done()

# A blanket with somebody under it: high over the breast and the feet, tucked in at the sides. Its head end towards +y
k = Kit("cover")
def fold(u, v):
    x, y = -.48 + .96 * u, -.92 + 1.30 * v
    body = math.sin(u * math.pi) ** .42
    legs = .17 + .05 * math.exp(-((u - .34) / .12) ** 2) + .05 * math.exp(-((u - .66) / .12) ** 2) + (.09 if v < .16 else 0) * (1 - v / .16 if v < .16 else 0)
    high = legs + .10 * step_(v, .35, .62) - .05 * step_(v, .84, 1)
    return (x * (1 + .02 * math.sin(v * 21)), y, body * high + .012 * math.sin(u * 17 + v * 9) + .009 * math.sin(v * 31 - u * 6) - (.10 if u in (0, 1) else 0))
step_ = lambda v, a, b: (lambda t: t * t * (3 - 2 * t))(min(max((v - a) / (b - a), 0), 1))
m, n_ = 18, 26
P = [[Vector(fold(i / m, j / n_)) for i in range(m + 1)] for j in range(n_ + 1)]
for j in range(n_):
    for i in range(m):
        k.poly([P[j][i], P[j][i + 1], P[j + 1][i + 1], P[j + 1][i]], "wool_in", True)
# The sheet turned back over its edge
for i in range(m):
    a, b = P[n_][i], P[n_][i + 1]
    k.poly([a + Vector((0, -.17, .012)), b + Vector((0, -.17, .012)), b + Vector((0, .02, .014)), a + Vector((0, .02, .014))], "linen_in", True)
k.done()

# What stands fast inside the houses: the stack of the chimney, the stairs with their rail, the boards under the windows, ties under the
# roof, and a wall where a floor is large enough for two rooms. The steps are apart, for one walks up a slope and not up them.
def within(name, w, d, h1, h2, rise, wall=None, stack=True):
    k, X, Y, fl = Kit(name + "_in"), w / 2, d / 2, FLOOR
    sides = [((-X, -Y), (X, -Y), 0), ((X, -Y), (X, Y), math.pi / 2), ((X, Y), (-X, Y), math.pi), ((-X, Y), (-X, -Y), -math.pi / 2)]
    for i, (a, b, rot) in enumerate(sides):
        for level, z0 in enumerate((fl, fl + h1)[: 2 if h2 else 1]):
            for c, door in windows(a, b, i, level):
                p = Vector((*a, z0)).lerp(Vector((*b, z0)), c / math.dist(a, b))
                r = Matrix.Translation(p) @ Matrix.Rotation(rot, 4, "Z")
                if door:
                    continue
                k.box(r @ Vector((0, .15, .935)), (1.02, .20, .045), "beam_in", rot)
                for q in (-1, 1):
                    k.box(r @ Vector((q * .47, .185, 1.42)), (.10, .05, 1.0), "beam_in", rot)
                k.box(r @ Vector((0, .185, 1.97)), (1.10, .06, .12), "beam_in", rot)
    top = fl + h1 + h2
    if stack:
        k.box((X * .45, Y * .35, (fl + top + rise * .55) / 2), (.74, .74, top + rise * .55 - fl), "stone_in", bevel=.02)
        k.box((X * .45, Y * .35, fl + .12), (.90, .90, .24), "stone_in", bevel=.03)
        for x in np.linspace(-X, X, max(3, int(w / 2.6)) + 1)[1:-1]:
            if abs(x - X * .45) > .5:
                k.beam((x, -Y + .1, top - .02), (x, Y - .1, top - .02), .17, "beam_in")
                k.beam((x, 0, top), (x, 0, top + rise - .12), .13, "beam_in")
    if wall is not None:
        z = fl + h1 + .08
        k.wall((wall, -Y + .16), (wall, Y - .16), z, top + .04, .12, "siding_in", [(d - .32 - 2.05, 0, 1.0, 2.05)])
        for q in (-1, 1):
            k.box((wall, Y - .16 - 2.05 + q * .55, z + 1.03), (.18, .10, 2.06), "beam_in")
        k.box((wall, Y - .16 - 2.05, z + 2.11), (.18, 1.20, .12), "beam_in")
    if h2:
        x0, x1, up, edge = climb(w, d, h1)
        z = fl + h1 + .08
        # The rail round the opening
        posts = [(x0 - .14, Y - .24), (x0 - .14, edge - .05)] + [(x, edge - .05) for x in np.linspace(x0 - .14, x1, max(3, round((x1 - x0) / 1.1)) + 1)[1:]]
        for x, y in posts:
            k.beam((x, y, z), (x, y, z + .98), .08, "beam_in")
        for h, s in ((.94, .09), (.48, .05)):
            for a, b in ((posts[0], posts[1]), (posts[1], posts[-1])):
                k.beam((*a, z + h), (*b, z + h), s, "beam_in")
        # and down the open side of the stairs
        y = edge + .03
        for q in (0, 1):
            k.beam((x0 + q * (x1 - x0 - .3) + .1, y, fl + .05 + q * (up - .25)), (x0 + q * (x1 - x0 - .3) + .1, y, fl + 1.05 + q * (up - .25)), .08, "beam_in")
        k.beam((x0 + .1, y, fl + 1.0), (x1 - .2, y, fl + 1.0 + up - .25), .08, "beam_in")
        k.done()
        k = Kit(name + "_steps")
        n = round(up / .2)
        w_, y = STAIR - .1, Y - .17 - (STAIR - .1) / 2
        for i in range(n):
            f = (i + 1) / n
            k.box((x0 + (i + .5) / n * (x1 - x0), y, fl + .05 + f * up - .025), ((x1 - x0) / n + .04, w_, .05), "plank_in")
        for q in (-1, 1):
            k.beam((x0 + .02, y + q * (w_ / 2 - .03), fl + .04), (x1, y + q * (w_ / 2 - .03), fl - .02 + up), .06, "beam_in", .26)
    k.done()


for name_, w_, d_, h1_, h2_, rise_, wall_ in (("house_a", 8, 6.5, 2.6, 2.4, 2.6, None), ("house_b", 6.5, 6, 2.5, 0, 2.7, None), ("house_c", 9.5, 7, 2.7, 2.5, 3.0, None), ("house_d", 7, 7.5, 2.6, 2.3, 2.9, None),
        ("inn", 13, 9, 3.0, 2.7, 3.6, 0), ("manor", 15, 10, 3.6, 3.4, 4.2, .9)):
    within(name_, w_, d_, h1_, h2_, rise_, wall_)
within("farm", 9, 7, 2.7, 0, 3.2, stack=False)

# The leaf of a house door: it hangs at its origin and lies towards -x, shut; the street is on the side of -y
k = Kit("leaf")
for i in range(5):
    k.box((-.105 - i * .207, 0, 1.015), (.203, .055, 2.03), "plank_in", bevel=.006)
for z in (.32, 1.70):
    k.box((-.50, .042, z), (.92, .035, .13), "beam_in", bevel=.006)
    for y in (-.034, .065):
        k.box((-.42, y, z), (.80, .014, .055), "iron")
k.beam((-.10, .042, .38), (-.90, .042, 1.62), .11, "beam_in", .035)
for y in (-.045, .075):
    k.box((-.93, y, 1.0), (.05, .02, .20), "iron")
    k.box((-.93, y * 1.7, 1.0), (.025, .04, .13), "iron", bevel=.008)
k.done()

for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT / "buildings.glb"), export_animations=False, export_materials="EXPORT", export_apply=True)
print("BUILT all", (OUT / "buildings.glb").stat().st_size / 1e6)
