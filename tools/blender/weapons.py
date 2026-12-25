"""Weapons: Matthias's axe in its five stages, and what the others carry. Haft along z, blade towards -y, grip near the origin.

blender -b -P tools/blender/weapons.py
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
import skel

OUT = skel.GAME / "assets" / "weapons"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_homefile(use_empty=True)
rng = np.random.default_rng(3)


class Piece:
    def __init__(self, name):
        self.name, self.parts = name, []

    def add(self, bm, mat, smooth=False):
        me = bpy.data.meshes.new("p")
        bm.normal_update()
        uv = bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            f.smooth = smooth
            n = f.normal
            for l in f.loops:
                c = l.vert.co
                l[uv].uv = (c.y, c.z) if abs(n.x) > .6 else (c.x + c.y, c.z)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
        o = bpy.data.objects.new("p", me)
        bpy.context.scene.collection.objects.link(o)
        self.parts.append(o)

    def rod(self, pts, radii, mat, seg=10, oval=1.0, smooth=True):
        bm = bmesh.new()
        rings = []
        for i, (p, r) in enumerate(zip(pts, radii)):
            p = Vector(p)
            d = (Vector(pts[min(i + 1, len(pts) - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
            # Each ring is only tilted from the last: a fresh frame per ring can flip and pinch the shaft shut
            turn = d.to_track_quat("Z", "Y") if i == 0 else was.rotation_difference(d) @ turn
            was = d
            q = turn.to_matrix()
            rings.append([bm.verts.new(p + q @ Vector((math.cos(a) * r * oval, math.sin(a) * r, 0))) for a in (k / seg * math.tau for k in range(seg))])
        for a, b in zip(rings, rings[1:]):
            for k in range(seg):
                bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
        self.add(bm, mat, smooth)

    def blade(self, outline, edge, thick, mat, edge_mat="edge"):
        """outline: (y, z) points of the cheek; edge: how many of them, from the start, are the sharpened ones."""
        c = Vector((0, np.mean([p[0] for p in outline]), np.mean([p[1] for p in outline])))
        body, lip = bmesh.new(), bmesh.new()
        n = len(outline)
        inner = []
        for i, (y, z) in enumerate(outline):
            p = Vector((0, y, z))
            inner.append(p + (c - p).normalized() * (.022 if i < edge else 0))
        for q in (-1, 1):
            vs = [body.verts.new(p + Vector((q * thick * (1 if i >= edge else .5), 0, 0))) for i, p in enumerate(inner)]
            m = body.verts.new(c + Vector((q * thick * 1.25, 0, 0)))
            for i in range(n):
                f = (vs[i], vs[(i + 1) % n], m)
                body.faces.new(f if q < 0 else f[::-1])
        body.verts.ensure_lookup_table()
        for i in range(edge - 1, n):
            j = (i + 1) % n
            if i >= edge - 1 and (i != n - 1 or True):
                a, b = body.verts[i], body.verts[j]
                e, g = body.verts[n + 1 + i], body.verts[n + 1 + j]
                try:
                    body.faces.new((a, e, g, b))
                except ValueError:
                    pass
        for i in range(edge - 1):
            for q in (-1, 1):
                p0, p1 = Vector((0, *outline[i])), Vector((0, *outline[i + 1]))
                a, b = inner[i] + Vector((q * thick * .5, 0, 0)), inner[i + 1] + Vector((q * thick * .5, 0, 0))
                f = [lip.verts.new(v) for v in (p0, p1, b, a)]
                lip.faces.new(f if q > 0 else f[::-1])
        self.add(body, mat)
        self.add(lip, edge_mat)

    def done(self):
        with bpy.context.temp_override(active_object=self.parts[0], object=self.parts[0], selected_objects=self.parts, selected_editable_objects=self.parts):
            bpy.ops.object.join()
        self.parts[0].name = self.name
        print("WEAPON", self.name, len(self.parts[0].data.polygons))


def arc(cy, cz, r, a0, a1, n, sy=1.0):
    return [(cy - math.cos(a) * r * sy, cz + math.sin(a) * r) for a in np.linspace(a0, a1, n)]


def haft(w, L0, L1, r, wood, wrap=None, bands=()):
    w.rod([(0, .006 * math.sin(t * 5), t) for t in np.linspace(L0, L1, 14)], [r * (1.15 if t < L0 + .04 else 1) for t in np.linspace(L0, L1, 14)], wood, 10, .8)
    if wrap:
        z0, z1 = wrap
        w.rod([(0, .006 * math.sin(t * 5), t) for t in np.linspace(z0, z1, 40)], [r * (1.18 + .07 * (k % 2)) for k in range(40)], "leather", 10, .82, False)
    for z in bands:
        w.rod([(0, 0, z - .012), (0, 0, z + .012)], [r * 1.32] * 2, "iron", 10, .85)


# Five stages of one axe
w = Piece("axe_1")
haft(w, -.42, .40, .0165, "beam", (-.40, -.16))
w.blade([*arc(-.055, .30, .105, -.75, .62, 9), (-.02, .335), (.030, .335), (.034, .275), (-.02, .270)], 9, .0105, "iron")
w.done()

w = Piece("axe_2")
haft(w, -.44, .42, .017, "beam", (-.42, -.08), (.21, .40))
w.blade([*arc(-.040, .295, .145, -1.02, .60, 12), (-.02, .345), (.034, .350), (.050, .31), (.034, .265), (-.02, .262)], 12, .0105, "steel")
w.rod([(0, .03, .308), (0, .085, .312), (0, .105, .30)], [.014, .010, .002], "iron", 6)
w.done()

w = Piece("axe_3")
haft(w, -.46, .46, .018, "beam", (-.44, .02), (.20, .24, .40))
w.blade([*arc(-.030, .300, .178, -1.12, .78, 14), (-.02, .360), (.030, .362), (.030, .262), (-.02, .255), (-.045, .225)], 14, .0115, "steel")
w.rod([(0, .02, .312), (0, .08, .316), (0, .15, .285)], [.018, .013, .001], "steel", 6)
w.rod([(0, 0, .42), (0, 0, .50), (0, 0, .56)], [.013, .009, .001], "steel", 6)
w.done()

w = Piece("axe_4")
haft(w, -.48, .46, .019, "horn", (-.44, .05), (-.46, .18, .22, .42))
for s in range(16):
    w.rod([(0, 0, .06 + s * .008), (0, 0, .066 + s * .008)], [.0215, .0205], "bone", 9, .85)
w.blade([*arc(-.025, .300, .200, -1.25, .95, 16), (-.05, .400), (-.015, .362), (.032, .364), (.032, .258), (-.02, .250), (-.05, .200)], 16, .0125, "black_steel")
for k in range(4):
    a = -.75 + k * .42
    p = (-.025 - math.cos(a) * .125, .300 + math.sin(a) * .125)
    for q in (-1, 1):
        w.rod([(q * .0135, p[0], p[1] - .014), (q * .0145, p[0] + .008, p[1]), (q * .0135, p[0], p[1] + .014)], [.0022] * 3, "rune", 5)
w.rod([(0, .02, .312), (0, .09, .330), (0, .16, .300), (0, .19, .250)], [.020, .016, .008, .001], "horn", 7)
w.rod([(0, 0, .42), (0, -.01, .53), (0, 0, .62)], [.015, .011, .001], "black_steel", 6)
w.done()

w = Piece("axe_5")
haft(w, -.50, .48, .020, "horn", (-.46, .08), (-.48, .14, .18, .22, .44))
w.blade([*arc(-.020, .305, .228, -1.38, 1.12, 20), (-.075, .455), (-.030, .372), (.034, .372), (.034, .252), (-.02, .240), (-.075, .155)], 20, .0135, "black_steel", "rune_edge")
for k in range(7):
    a = -1.05 + k * .33
    p = (-.020 - math.cos(a) * .150, .305 + math.sin(a) * .150)
    for q in (-1, 1):
        w.rod([(q * .0145, p[0], p[1] - .016), (q * .016, p[0] + .010, p[1] + .002), (q * .0145, p[0] - .002, p[1] + .017)], [.0026] * 3, "rune", 5)
w.blade([(.150, .39), (.185, .305), (.150, .215), (.03, .262), (.03, .362)], 3, .0125, "black_steel", "rune_edge")
w.rod([(0, 0, .44), (0, -.012, .57), (0, 0, .69)], [.016, .012, .001], "black_steel", 6)
w.rod([(0, 0, -.50), (0, 0, -.54), (0, 0, -.58)], [.021, .026, .004], "bone", 8)
w.done()

# What the Perchten carry
w = Piece("birch_rod")
haft(w, -.35, .05, .016, "bark", (-.33, -.05))
for k in range(26):
    a, s = rng.uniform(0, math.tau), rng.uniform(.03, .13)
    w.rod([(math.cos(a) * .010, math.sin(a) * .010, 0), (math.cos(a) * s * .35, math.sin(a) * s * .35, .3), (math.cos(a) * s, math.sin(a) * s, rng.uniform(.55, .85))], [.0055, .004, .0015], "bark", 5)
w.done()

w = Piece("cleaver")
haft(w, -.40, .20, .018, "beam", (-.38, -.05), (.18,))
w.blade([(-.135, .12), (-.150, .34), (-.135, .56), (-.06, .60), (.022, .56), (.022, .13), (-.05, .115)], 3, .008, "rust")
w.done()

w = Piece("sickle")
haft(w, -.36, .16, .016, "beam", (-.34, -.06), (.14,))
out = [(-.05 - math.sin(t) * .24, .18 + (1 - math.cos(t)) * .26) for t in np.linspace(0, 2.4, 12)]
inn = [(-.02 - math.sin(t) * .19, .22 + (1 - math.cos(t)) * .21) for t in np.linspace(0, 2.4, 12)]
bm = bmesh.new()
for q in (-1, 1):
    A, B = [bm.verts.new((q * .004, *p)) for p in out], [bm.verts.new((q * .001, *p)) for p in inn]
    for i in range(11):
        f = (A[i], A[i + 1], B[i + 1], B[i])
        bm.faces.new(f if q < 0 else f[::-1])
w.add(bm, "rust")
w.rod([(0, 0, .15), (0, -.05, .185)], [.012, .008], "rust", 6)
w.done()

w = Piece("bell_staff")
haft(w, -1.0, 1.05, .020, "bark", (-.18, .18), (.9,))
w.rod([(0, .28, 1.02), (0, 0, 1.08), (0, -.28, 1.02)], [.010, .016, .010], "iron", 7)
for y, z in ((-.26, .78), (.26, .78), (0, .80)):
    w.rod([(0, y, z), (0, y, z + .02), (0, y, z + .11), (0, y, z + .17), (0, y, z + .18)], [.078, .066, .046, .034, .004], "brass", 14)
    w.rod([(0, y, z + .17), (0, y, z + .27)], [.004, .004], "iron", 5)
w.done()

w = Piece("great_hammer")
haft(w, -.75, .70, .026, "beam", (-.70, -.05), (.42, .70))
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1)
for v in bm.verts:
    v.co = Vector((v.co.x * .20, v.co.y * .46, v.co.z * .22 + .56))
bmesh.ops.bevel(bm, geom=bm.edges[:], offset=.025, segments=1, affect="EDGES")
w.add(bm, "iron")
for y in (-.20, .20):
    for x in (-.06, .06):
        for z in (-.06, .06):
            q = 1 if y > 0 else -1
            w.rod([(x, y, .56 + z), (x, y + q * .075, .56 + z)], [.026, .003], "rust", 6)
w.done()

w = Piece("scythe")
haft(w, -.95, .95, .017, "bark", (-.2, .2), (.88,))
o_ = [(-.02 - t * .80, .92 + .16 * math.sin(t * 2.6) - .10 * t) for t in np.linspace(0, 1, 14)]
i_ = [(-.02 - t * .78, .84 + .16 * math.sin(t * 2.6) - .04 * t * t) for t in np.linspace(0, 1, 14)]
bm = bmesh.new()
for q in (-1, 1):
    A, B = [bm.verts.new((q * .005, *p)) for p in o_], [bm.verts.new((q * .001, *p)) for p in i_]
    for i in range(13):
        f = (A[i], A[i + 1], B[i + 1], B[i])
        bm.faces.new(f if q < 0 else f[::-1])
w.add(bm, "steel")
w.done()

# What the Huntsman carries: a boar spear, with two wings below the blade so that nothing runs up the shaft
w = Piece("boar_spear")
haft(w, -1.15, .95, .019, "bark", (-.30, .12), (.70, .90))
w.rod([(0, 0, .88), (0, 0, 1.00), (0, 0, 1.06)], [.024, .020, .015], "steel", 10)
w.blade([(0, 1.02), (-.052, 1.12), (-.046, 1.24), (0, 1.46), (.046, 1.24), (.052, 1.12)], 1, .011, "steel")
for q in (-1, 1):
    w.rod([(0, 0, .97), (0, q * .07, .985), (0, q * .125, 1.02)], [.011, .008, .002], "steel", 7)
w.done()

w = Piece("crozier")
haft(w, -1.05, .85, .021, "brass", None, (.0, .4, .8))
pts = [(0, -.155 * (1 - t * .13) * math.sin(t) * (1 - t / 14) + 0, .95 + .16 * (1 - math.cos(t)) * (1 - t / 12)) for t in np.linspace(0, 6.6, 34)]
w.rod([(0, 0, .85), (0, 0, .95), *pts[1:]], [.022, .024, *[.024 * (1 - i / 42) for i in range(33)]], "brass", 9)
w.rod([(0, -.02, 1.125 + .030 * math.cos(t)) for t in np.linspace(math.pi, 0, 9)], [.001 + .026 * math.sin(t) for t in np.linspace(0, math.pi, 9)], "holy", 14)
w.done()

w = Piece("pistol")
w.rod([(0, 0, -.10), (0, -.02, 0), (0, -.075, .06), (0, -.085, .16)], [.022, .019, .020, .017], "beam", 8, .8)
w.rod([(0, -.105, .02), (0, -.105, .33)], [.0125, .0105], "steel", 10)
w.rod([(.022, -.10, .03), (.024, -.13, .035), (.022, -.145, .06)], [.007, .006, .004], "iron", 6)
w.done()

w = Piece("musket")
w.rod([(0, .03, -.42), (0, .0, -.18), (0, -.03, 0), (0, -.035, .62)], [.045, .030, .022, .016], "beam", 8, .7)
w.rod([(0, -.055, -.04), (0, -.055, .86)], [.014, .011], "steel", 10)
w.rod([(.022, -.05, -.05), (.026, -.085, -.04), (.022, -.10, -.01)], [.008, .007, .004], "iron", 6)
w.done()

# A hunting crossbow, spanned: ash stock, steel bow, a stirrup to put a foot in. The bolt lies on it as long as it is drawn
w = Piece("crossbow")
w.rod([(0, .055, -.44), (0, .035, -.30), (0, .005, -.14), (0, -.012, 0), (0, -.016, .22), (0, -.016, .40)], [.036, .032, .025, .023, .022, .020], "beam", 10, .72)
bow = [(x, -.030, .372 - .115 * abs(x / .36) ** 1.7) for x in np.linspace(-.36, .36, 19)]
w.rod(bow, [.007 + .008 * (1 - abs(x) / .36) for x, _, _ in bow], "steel", 8, 1.0)
for q in (-1, 1):
    w.rod([(q * .354, -.032, .262), (q * .17, -.040, .16), (q * .006, -.044, .050)], [.0028] * 3, "rope", 6)
    w.rod([(q * .020, -.03, .345), (q * .026, .0, .372), (q * .020, .012, .395)], [.006] * 3, "rope", 6)
w.rod([(math.cos(a) * .042, -.020, .405 + (math.sin(a) + 1) * .040) for a in np.linspace(-math.pi / 2 - .5, math.pi * 1.5 + .5, 21)], [.0050] * 21, "iron", 7)
w.rod([(-.014, -.034, .050), (.014, -.034, .050)], [.015, .015], "bone", 12)
w.rod([(0, .012, .02), (0, .046, -.06), (0, .058, -.18), (0, .070, -.25)], [.006, .006, .0055, .005], "iron", 7)
w.done()

w = Piece("bolt")
w.rod([(0, 0, -.20), (0, 0, .16)], [.0052, .0052], "beam", 7)
w.rod([(0, 0, .155), (0, 0, .175), (0, 0, .225)], [.0075, .0085, .0008], "steel", 7)
for a in (0, 2.09, 4.19):
    c, d = math.cos(a), math.sin(a)
    w.rod([(c * .004, d * .004, -.075), (c * .013, d * .013, -.135), (c * .015, d * .015, -.185), (c * .005, d * .005, -.195)], [.0012, .0030, .0032, .001], "bone", 4)
w.done()

w = Piece("chain_flail")
haft(w, -.30, .30, .021, "iron", (-.28, .1))
p, d = Vector((0, 0, .30)), Vector((0, -.35, .94))
for k in range(9):
    d = (d + Vector((0, -.10, -.16))).normalized()
    q = p + d * .062
    m = d.to_track_quat("Z", "Y").to_matrix() @ Matrix.Rotation(math.pi / 2 * (k % 2), 3, "Z")
    c = (p + q) / 2
    ring = [c + m @ Vector((math.cos(a) * .020, 0, math.sin(a) * .038)) for a in np.linspace(0, math.tau, 11)]
    w.rod(ring, [.0065] * 11, "iron", 5)
    p = q
w.rod([p, p + d * .05, p + d * .12, p + d * .17], [.02, .062, .062, .02], "rust", 8)
w.done()

# A standing torch: a hewn post one metre high (the game stretches it), and on it an iron fire basket full of burning pitch pine
w = Piece("torch_post")
k = np.linspace(0, 1, 9)
w.rod([(.010 * math.sin(t * 5), .012 * math.sin(t * 4 + 1), t) for t in k], [.056 - .016 * t + .004 * math.sin(t * 23) for t in k], "beam", 9, .92)
for a in (.6, 2.7, 4.6):
    c, d = math.cos(a), math.sin(a)
    w.rod([(c * .30, d * .30, -.12), (c * .13, d * .13, .10), (c * .035, d * .035, .26)], [.026, .024, .018], "beam", 7)
w.done()

w = Piece("torch_head")
w.rod([(0, 0, -.16), (0, 0, -.02)], [.050, .056], "iron", 12)
w.rod([(0, 0, -.13), (0, 0, -.115)], [.060, .060], "rust", 12)
w.rod([(0, 0, -.045), (0, 0, -.03)], [.066, .066], "rust", 12)
for i in range(8):
    a = i / 8 * math.tau
    c, d = math.cos(a), math.sin(a)
    w.rod([(c * r, d * r, z) for r, z in ((.040, -.03), (.098, .015), (.128, .09), (.140, .18), (.158, .235))], [.0085, .0085, .008, .0075, .003], "iron", 6)
for r, z, t in ((.118, .055, .0085), (.140, .165, .0095)):
    w.rod([(math.cos(a) * r, math.sin(a) * r, z) for a in np.linspace(0, math.tau, 25)], [t] * 25, "iron", 6)
for i in range(11):
    a, t = rng.uniform(0, math.tau), rng.uniform(.0, .075)
    b = a + math.pi + rng.normal(0, .5)
    z = .03 + i * .012
    p, q = np.array([math.cos(a) * .095, math.sin(a) * .095, z]), np.array([math.cos(b) * .10, math.sin(b) * .10, z + rng.uniform(.02, .10)])
    m = p + (q - p) * .55
    w.rod([p, p + (q - p) * .3 + rng.normal(0, .006, 3), m, q], [.020, .024, .022, .015], "charred" if i % 3 else "coals", 6, .8, False)
w.rod([(0, 0, .0), (0, 0, .05), (0, 0, .10)], [.07, .10, .05], "coals", 9, 1, False)
w.done()

# The wood of a camp fire: split logs leaning together over a bed of embers
w = Piece("firewood")
w.rod([(0, 0, -.06), (0, 0, .02), (0, 0, .07)], [.46, .42, .16], "coals", 14, 1, False)
for i in range(9):
    a = i / 9 * math.tau + rng.normal(0, .12)
    low = i % 3 == 0
    p = np.array([math.cos(a) * rng.uniform(.52, .66), math.sin(a) * rng.uniform(.52, .66), .03])
    q = np.array([-math.cos(a) * .10, -math.sin(a) * .10, .10 if low else rng.uniform(.34, .50)])
    k = [p + (q - p) * t + rng.normal(0, .008, 3) for t in np.linspace(0, 1, 6)]
    r = rng.uniform(.050, .075)
    w.rod(k[:3], [r, r * 1.04, r], "bark", 7, .85, False)
    w.rod(k[2:5], [r, r * .97, r * .9], "charred", 7, .85, False)
    w.rod(k[4:], [r * .9, r * .6], "coals", 7, .85, False)
w.done()

# Shears as long as an arm, for the Beaked Ones. They hang half open from the hand
w = Piece("shears")
for q in (-1, 1):
    turn = lambda y, z, a=q * .13: (y * math.cos(a) + (z - .14) * math.sin(a), .14 + (z - .14) * math.cos(a) - y * math.sin(a))
    n = len(w.parts)
    w.blade([turn(q * y, z) for y, z in ((-.006, .16), (-.007, .50), (-.004, .90), (.022, .82), (.044, .50), (.046, .20), (.024, .12))], 3, .0055, "steel")
    path = [(q * .020, .16), (-q * .004, .08), (-q * .030, -.02), (-q * .040, -.12)]
    loop = [(-q * (.040 + .042 * (1 - math.cos(a))), -.12 - .085 * math.sin(a) - .02 * (1 - math.cos(a))) for a in np.linspace(0, math.tau * .97, 18)]
    pts = [(q * .004, *turn(*p)) for p in path + loop[1:]]
    w.rod(pts, [.013, .012, .011, .010] + [.0095] * (len(pts) - 4), "iron", 7)
w.rod([(-.017, 0, .14), (-.012, 0, .14), (.012, 0, .14), (.017, 0, .14)], [.008, .016, .016, .008], "iron", 9)
w.done()

for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT / "weapons.glb"), export_animations=False, export_materials="EXPORT")
