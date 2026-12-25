"""The wild things of the valley: crows, sitting and on the wing, and the snow hare.

blender -b -P tools/blender/animals.py -- [folder]     writes game/assets/animals/animals.glb
Vertex colours tell beast.gdshaderinc what moves: red how far out on a wing or up an ear, green the fore legs, blue the hind legs; alpha is shade.
"""
import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import skel

OUT = Path(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else skel.GAME / "assets" / "animals"
bpy.ops.wm.read_homefile(use_empty=True)
MAT = bpy.data.materials.new("beast")


class Beast:
    """y forward, z up, metres."""

    def __init__(self, name):
        self.name, self.V, self.F, self.C = name, [], [], []

    def loft(self, rings, seg=14, move=(0, 0, 0), grow=None, side_on=False):
        """rings: (x, y, z, half width, half height); move: what the vertex colours say, or a function of t."""
        rings = np.array(rings, float)
        # through a smooth curve, so that few rings make a round body
        t = np.linspace(0, len(rings) - 1, (len(rings) - 1) * 4 + 1)
        i = np.clip(t.astype(int), 0, len(rings) - 2)
        f = (t - i)[:, None]
        p = lambda k: rings[np.clip(k, 0, len(rings) - 1)]
        a, b, c, d = p(i - 1), p(i), p(i + 1), p(i + 2)
        R = b + .5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))
        k0 = len(self.V)
        for k, r in enumerate(R):
            q = R[min(k + 1, len(R) - 1)][:3] - R[max(k - 1, 0)][:3]
            q = q / (np.linalg.norm(q) + 1e-9)
            side = np.cross(q, (0, 0, 1)) if abs(q[2]) < .92 else np.cross(q, (0, 1, 0))
            side = np.array((1., 0, 0)) if side_on else side / np.linalg.norm(side)
            up = np.cross(side, q)
            m = move(k / (len(R) - 1)) if callable(move) else move
            for s in range(seg):
                g = s / seg * math.tau
                self.V.append(r[:3] + side * math.cos(g) * max(r[3], .0004) + up * math.sin(g) * max(r[4], .0004))
                self.C.append((*m, .62 + .38 * math.sin(g)))
        for k in range(len(R) - 1):
            for s in range(seg):
                e = (s + 1) % seg
                self.F.append((k0 + k * seg + s, k0 + k * seg + e, k0 + (k + 1) * seg + e, k0 + (k + 1) * seg + s))
        self.F += [tuple(k0 + s for s in reversed(range(seg))), tuple(k0 + (len(R) - 1) * seg + s for s in range(seg))]

    def sheet(self, P, C, thick=.002):
        """A grid of points with a little body: feathers."""
        n, m = P.shape[:2]
        k = len(self.V)
        for z in (thick, -thick):
            self.V += list((P + (0, 0, z)).reshape(-1, 3))
            self.C += list(C.reshape(-1, 4))
        for i in range(n - 1):
            for j in range(m - 1):
                q = [k + i * m + j, k + i * m + j + 1, k + (i + 1) * m + j + 1, k + (i + 1) * m + j]
                self.F += [tuple(q), tuple(x + n * m for x in reversed(q))]

    def done(self):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(v) for v in self.V], [], self.F)
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.materials.append(MAT)
        me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.array(self.C, "f4").ravel())
        me.color_attributes.active_color = me.color_attributes[0]
        o = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o
        with bpy.context.temp_override(object=o, active_object=o, selected_editable_objects=[o]):
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.mesh.normals_make_consistent(inside=False)
            bpy.ops.object.mode_set(mode="OBJECT")
        print("BEAST", self.name, len(me.polygons), "faces")


    def ear(self, root, tip, open_, wide, cup, sharp=.62):
        """A thin leaf, hollow towards open_; red says how far up, alpha that it is dark within."""
        root, tip = np.array(root, float), np.array(tip, float)
        way = tip - root
        face = np.array(open_, float)
        face -= way * (face @ way) / (way @ way)
        face /= np.linalg.norm(face)
        across = np.cross(way / np.linalg.norm(way), face)
        n, m, k = 13, 11, len(self.V)
        for lay in (0, 1):
            for i in range(n):
                u = i / (n - 1)
                w = wide * (max(math.sin(math.pi * (.16 + .84 * u) ** sharp), 0) ** .8 + .004)
                for j in range(m):
                    v = j / (m - 1) * 2 - 1
                    deep = cup * w * (1 - v * v) * (1.15 - .75 * u)
                    p = root + way * u + across * v * w - face * (deep + .0035 * lay * (1 - v * v)) - face * .10 * wide * math.sin(u * math.pi)
                    self.V.append(p)
                    self.C.append((max(u, .3), 0, 0, 1.0 if lay else .25 + .45 * abs(v)))
        for lay in (0, 1):
            for i in range(n - 1):
                for j in range(m - 1):
                    q = [k + lay * n * m + i * m + j, k + lay * n * m + i * m + j + 1, k + lay * n * m + (i + 1) * m + j + 1, k + lay * n * m + (i + 1) * m + j]
                    self.F.append(tuple(q) if lay else tuple(reversed(q)))

    def skin(self, voxel=.0095, faces=16000, soft=9):
        """Melts the parts into one skin, as they are under a coat, and hands the painted colours on."""
        self.done()
        o = bpy.data.objects[self.name]
        old, col = np.array(self.V, "f4"), np.array(self.C, "f4")
        with bpy.context.temp_override(object=o, active_object=o, selected_editable_objects=[o]):
            for kind, values in (("REMESH", {"mode": "VOXEL", "voxel_size": voxel}), ("SMOOTH", {"factor": .5, "iterations": soft}), ("DECIMATE", {"ratio": 1.0})):
                m = o.modifiers.new(kind, kind)
                for k, v in values.items():
                    setattr(m, k, v)
                if kind == "DECIMATE":
                    m.ratio = min(faces / (len(o.data.polygons) * 2), 1)
                bpy.ops.object.modifier_apply(modifier=m.name)
        me = o.data
        co = np.zeros(len(me.vertices) * 3, "f4")
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        from mathutils.kdtree import KDTree
        t = KDTree(len(old))
        for i, v in enumerate(old):
            t.insert(v, i)
        t.balance()
        out = np.zeros((len(co), 4), "f4")
        for i, v in enumerate(co):
            near = t.find_n(v, 6)
            w = np.array([1 / (d + .004) for _, _, d in near])
            out[i] = (col[[k for _, k, _ in near]] * w[:, None]).sum(0) / w.sum()
        for a in list(me.color_attributes):
            me.color_attributes.remove(a)
        me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", out.ravel())
        me.color_attributes.active_color = me.color_attributes[0]
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        print("SKIN", self.name, len(me.polygons), "faces", co.min(0).round(2), co.max(0).round(2))


def fingers(j, m, deep=.45, n=6):
    """The hand of a wing ends in single feathers."""
    return 1 - deep * abs(math.sin(j / (m - 1) * math.pi * n))


# ---- Crow on the wing
b = Beast("crow_fly")
b.loft([(0, -.17, .005, .012, .006), (0, -.11, .004, .032, .026), (0, -.02, 0, .046, .042), (0, .06, .004, .042, .040), (0, .115, .018, .026, .027), (0, .150, .024, .027, .026), (0, .178, .022, .014, .013), (0, .205, .016, .007, .008), (0, .232, .008, .0015, .002)])
tail = np.array([[(x * (.018 + .055 * t), -.13 - .15 * t * (1 - .12 * x * x) * (1 if k % 2 else .93), .004 - .006 * abs(x)) for k, x in enumerate(np.linspace(-1, 1, 11))] for t in np.linspace(0, 1, 5)])
b.sheet(tail, np.tile((0, 0, 0, .8), (*tail.shape[:2], 1)))
for s in (-1, 1):
    n, m = 19, 9
    P, C = np.zeros((n, m, 3)), np.zeros((n, m, 4))
    for i in range(n):
        u = i / (n - 1)
        x = .035 + .43 * u
        lead = .075 + .055 * math.sin(min(u * 1.9, 1) * math.pi * .5) - .15 * max(u - .5, 0) ** 1.3 * 2
        chord = (.155 + .03 * math.sin(u * math.pi)) * (1 - .35 * u ** 3)
        tooth = 1 - (.34 * abs(math.sin(u * math.pi * 9)) if u > .45 else .10 * abs(math.sin(u * math.pi * 9)))
        for j in range(m):
            v = j / (m - 1)
            P[i, j] = (s * (x + .05 * v * u * u), lead - chord * v * (tooth if j == m - 1 else 1), .012 + .03 * math.sin(v * math.pi) * (1 - u) + .012 * u)
            C[i, j] = (u, 0, 0, .75 + .25 * (1 - v))
    b.sheet(P, C)
b.done()

# ---- Crow on the ground
b = Beast("crow_sit")
b.loft([(0, -.20, .085, .010, .006), (0, -.13, .100, .030, .022), (0, -.05, .125, .049, .046), (0, .03, .155, .050, .052), (0, .075, .195, .032, .036), (0, .098, .228, .028, .028), (0, .128, .232, .014, .014), (0, .155, .226, .008, .009), (0, .182, .216, .0015, .002)])
for s in (-1, 1):
    b.loft([(s * .036, .055, .170, .010, .020), (s * .050, .0, .148, .012, .040), (s * .046, -.08, .118, .010, .032), (s * .022, -.17, .092, .006, .014), (s * .008, -.225, .080, .002, .004)], 10)
    b.loft([(s * .022, .0, .095, .009, .009), (s * .024, .006, .045, .0035, .0035), (s * .024, .0, .006, .003, .003)], 6)
    for a in (-.5, 0, .5, math.pi):
        b.loft([(s * .024, 0, .005, .003, .003), (s * .024 + math.sin(a) * .034, math.cos(a) * .034, .002, .0015, .0015)], 5)
b.done()

# ---- The horse of the Wild Hunt: gaunt, sixteen hands, mane and tail in rags. red: how loosely it hangs; green, blue: fore and hind legs
b = Beast("horse")
S = dict(seg=20, side_on=True)
b.loft([(0, -.88, 1.26, .02, .03), (0, -.83, 1.27, .13, .17), (0, -.68, 1.24, .235, .29), (0, -.46, 1.17, .245, .30), (0, -.22, 1.12, .245, .29), (0, .05, 1.08, .265, .325), (0, .30, 1.10, .265, .36), (0, .50, 1.17, .225, .35), (0, .66, 1.22, .165, .27), (0, .78, 1.23, .07, .14)], **S)
b.loft([(0, .42, 1.30, .13, .30), (0, .62, 1.45, .105, .245), (0, .80, 1.62, .082, .185), (0, .95, 1.78, .070, .145), (0, 1.05, 1.90, .060, .105), (0, 1.09, 1.96, .02, .03)], **S)
b.loft([(0, .99, 1.955, .03, .03), (0, 1.05, 1.93, .070, .085), (0, 1.14, 1.875, .088, .125), (0, 1.25, 1.785, .080, .122), (0, 1.36, 1.685, .058, .088), (0, 1.47, 1.585, .048, .066), (0, 1.55, 1.515, .050, .062), (0, 1.60, 1.470, .040, .046), (0, 1.625, 1.450, .01, .012)], **S)
for s in (-1, 1):
    b.loft([(s * .045, 1.02, 1.96, .024, .018), (s * .055, 1.015, 2.02, .028, .014), (s * .060, 1.03, 2.075, .018, .009), (s * .058, 1.05, 2.12, .002, .002)], 10)
    # eye ridges and nostrils
    b.loft([(s * .066, 1.10, 1.925, .008, .008), (s * .084, 1.145, 1.905, .018, .017), (s * .080, 1.19, 1.875, .008, .008)], 10)
    b.loft([(s * .032, 1.545, 1.555, .008, .008), (s * .046, 1.575, 1.525, .014, .017), (s * .036, 1.60, 1.49, .006, .008)], 10)
    leg = lambda z0, z1, fore: lambda t: (0, min(max(t - .10, 0) * 3.2, 1), 0) if fore else (0, 0, min(max(t - .10, 0) * 3.2, 1))
    b.loft([(s * .13, .50, 1.26, .070, .17), (s * .155, .49, 1.02, .080, .135), (s * .150, .50, .82, .058, .085), (s * .145, .515, .64, .042, .055), (s * .145, .525, .54, .046, .054), (s * .145, .52, .45, .032, .038), (s * .145, .515, .28, .027, .034), (s * .145, .515, .17, .036, .044), (s * .145, .545, .10, .030, .035), (s * .145, .565, .065, .048, .052), (s * .145, .575, .005, .056, .064)], 12, leg(0, 0, True), side_on=True)
    b.loft([(s * .12, -.60, 1.28, .09, .24), (s * .155, -.56, 1.05, .105, .21), (s * .155, -.56, .86, .078, .14), (s * .150, -.64, .68, .050, .078), (s * .148, -.735, .56, .040, .058), (s * .148, -.735, .47, .035, .046), (s * .148, -.70, .30, .029, .036), (s * .148, -.68, .18, .037, .045), (s * .148, -.65, .105, .031, .036), (s * .148, -.63, .065, .048, .052), (s * .148, -.62, .005, .056, .064)], 12, leg(0, 0, False), side_on=True)
    # Ribs that show
    for i in range(6):
        y = .22 - i * .085
        b.loft([(s * .150, y + .02, 1.36, .004, .006), (s * .262, y, 1.20, .010, .011), (s * .262, y - .02, 1.02, .010, .011), (s * .16, y - .035, .84, .003, .004)], 6, side_on=False)
import random
random.seed(9)
for k in range(46): # mane
    t = k / 45
    y, z = .44 + .60 * t, 1.60 + .40 * t - .02 * math.sin(t * math.pi)
    L, side = random.uniform(.22, .42) * (1 - .35 * t), (-1 if k % 4 else 1)
    P, C = np.zeros((7, 2, 3)), np.zeros((7, 2, 4))
    for i in range(7):
        v = i / 6
        w = .030 * (1 - v) ** .7 + .002
        for j in (0, 1):
            P[i, j] = (side * (.02 + .115 * min(v * 1.8, 1)) + random.uniform(-.006, .006), y - .10 * v * v + (j - .5) * 2 * w, z + .03 * (1 - v) - L * v ** 1.15)
            C[i, j] = (v, 0, 0, .55 + .45 * v)
    b.sheet(P, C, .003)
for k in range(38): # tail
    a, L = random.uniform(0, math.tau), random.uniform(.65, 1.0)
    P, C = np.zeros((9, 2, 3)), np.zeros((9, 2, 4))
    for i in range(9):
        v = i / 8
        r = .018 + .075 * v
        for j in (0, 1):
            P[i, j] = (math.cos(a) * r + (j - .5) * .03 * (1 - v * .8), -.86 - .20 * math.sin(min(v * 1.7, 1) * 1.57) + math.sin(a) * r, 1.32 - L * v ** 1.3)
            C[i, j] = (min(v * 1.2, 1), 0, 0, .55 + .45 * v)
    b.sheet(P, C, .003)
b.done()

def ears(o, all_, sharp=.62):
    """Too thin to be melted into the skin with the rest: set on afterwards."""
    e = Beast("ears")
    for one in all_:
        e.ear(*one, sharp=sharp)
    e.done()
    h = bpy.data.objects["ears"]
    with bpy.context.temp_override(object=o, active_object=o, selected_editable_objects=[o, h], selected_objects=[o, h]):
        bpy.ops.object.join()


# ---- Snow hare: long in the leg, heavy behind, light before
def hare():
    b = Beast("hare")
    S = dict(seg=18, side_on=True)
    b.loft([(0, -.245, .190, .010, .012), (0, -.225, .195, .046, .052), (0, -.165, .200, .072, .082), (0, -.085, .200, .074, .080), (0, .0, .186, .062, .070), (0, .075, .180, .054, .066), (0, .125, .192, .042, .056), (0, .150, .205, .015, .020)], **S)
    b.loft([(0, .085, .200, .036, .046), (0, .130, .228, .032, .040), (0, .165, .252, .026, .030), (0, .180, .262, .010, .012)], **S)
    b.loft([(0, .145, .262, .012, .014), (0, .165, .266, .032, .034), (0, .195, .262, .037, .039), (0, .225, .250, .031, .033), (0, .252, .238, .022, .024), (0, .272, .230, .016, .017), (0, .282, .226, .004, .005)], **S)
    b.loft([(0, -.225, .215, .010, .010), (0, -.255, .228, .025, .025), (0, -.280, .240, .010, .010)], 12)
    for s in (-1, 1):
        # Cheek and brow
        b.loft([(s * .014, .185, .246, .010, .010), (s * .024, .212, .238, .014, .015), (s * .016, .238, .230, .008, .008)], 10)
        b.loft([(s * .022, .190, .276, .005, .005), (s * .030, .205, .272, .009, .008), (s * .024, .222, .262, .005, .005)], 10)
        b.loft([(s * .034, -.110, .205, .030, .070), (s * .056, -.135, .165, .036, .072), (s * .062, -.130, .118, .026, .046), (s * .060, -.165, .080, .015, .020), (s * .058, -.190, .052, .011, .013), (s * .058, -.170, .022, .012, .012), (s * .060, -.115, .012, .014, .010), (s * .062, -.055, .010, .014, .009), (s * .062, -.030, .009, .006, .005)], 14, lambda t: (0, 0, min(t * 1.6, 1)))
        b.loft([(s * .026, .085, .180, .022, .044), (s * .034, .095, .135, .017, .026), (s * .034, .092, .095, .011, .014), (s * .033, .098, .050, .009, .010), (s * .033, .104, .022, .009, .009), (s * .034, .122, .010, .011, .008), (s * .034, .140, .008, .005, .005)], 12, lambda t: (0, min(t * 1.5, 1), 0))
    b.skin(.0036, 9000, 4)
    ears(bpy.data.objects["hare"], [((s * .014, .172, .282), (s * .034, .120, .392), (s * .55, 1, .10), .019, .60) for s in (-1, 1)], .62)


hare()

# ---- The smith's mare: warm-blooded, well fed, saddled. The same bones as the horse above, so she moves the same way
b = Beast("mare")
S = dict(seg=22, side_on=True)
b.loft([(0, -.90, 1.25, .02, .03), (0, -.84, 1.26, .15, .19), (0, -.68, 1.23, .265, .315), (0, -.46, 1.16, .285, .34), (0, -.22, 1.10, .290, .345), (0, .05, 1.07, .295, .355), (0, .30, 1.09, .285, .375), (0, .50, 1.15, .240, .36), (0, .66, 1.19, .185, .285), (0, .78, 1.20, .08, .15)], **S)
b.loft([(0, .40, 1.28, .15, .32), (0, .62, 1.43, .120, .270), (0, .80, 1.61, .092, .205), (0, .95, 1.78, .076, .155), (0, 1.05, 1.90, .064, .110), (0, 1.09, 1.96, .02, .03)], **S)
b.loft([(0, .99, 1.955, .03, .03), (0, 1.05, 1.93, .072, .085), (0, 1.14, 1.875, .092, .128), (0, 1.25, 1.785, .084, .122), (0, 1.36, 1.685, .064, .090), (0, 1.47, 1.585, .054, .070), (0, 1.55, 1.515, .055, .066), (0, 1.60, 1.470, .044, .050), (0, 1.625, 1.450, .01, .012)], **S)
for s in (-1, 1):
    b.loft([(s * .068, 1.10, 1.925, .008, .008), (s * .088, 1.145, 1.905, .018, .016), (s * .082, 1.19, 1.875, .008, .008)], 10)
    b.loft([(s * .036, 1.545, 1.555, .008, .008), (s * .050, 1.575, 1.525, .012, .015), (s * .038, 1.60, 1.49, .006, .008)], 10)
    leg = lambda fore: lambda t: (0, min(max(t - .10, 0) * 3.2, 1), 0) if fore else (0, 0, min(max(t - .10, 0) * 3.2, 1))
    b.loft([(s * .14, .50, 1.24, .080, .19), (s * .160, .49, 1.02, .092, .150), (s * .152, .50, .82, .066, .094), (s * .145, .515, .64, .046, .060), (s * .145, .525, .54, .048, .056), (s * .145, .52, .45, .035, .041), (s * .145, .515, .28, .030, .037), (s * .145, .515, .17, .039, .047), (s * .145, .545, .10, .034, .038), (s * .145, .565, .065, .052, .056), (s * .145, .575, .005, .062, .070)], 14, leg(True), side_on=True)
    b.loft([(s * .13, -.60, 1.26, .11, .27), (s * .160, -.56, 1.05, .118, .235), (s * .158, -.56, .86, .090, .160), (s * .150, -.64, .68, .056, .086), (s * .148, -.735, .56, .044, .062), (s * .148, -.735, .47, .038, .049), (s * .148, -.70, .30, .032, .039), (s * .148, -.68, .18, .040, .048), (s * .148, -.65, .105, .034, .038), (s * .148, -.63, .065, .052, .056), (s * .148, -.62, .005, .062, .070)], 14, leg(False), side_on=True)
b.skin(.0105, 22000, 5)
ears(bpy.data.objects["mare"], [((s * .044, 1.02, 1.955), (s * .060, 1.045, 2.105), (s * .45, 1, .05), .030, .65) for s in (-1, 1)], .55)
b = Beast("mare_hair")
random.seed(4)
for k in range(260): # mane and forelock
    t = k / 259
    y, z = .42 + .66 * t, 1.585 + .405 * t - .02 * math.sin(t * math.pi)
    fore = t > .95
    L, side = random.uniform(.24, .36) * (1 - .30 * t), (1 if k % 9 else -1)
    P, C = np.zeros((8, 2, 3)), np.zeros((8, 2, 4))
    w0, drift = random.uniform(.020, .034), random.uniform(-.04, .02)
    for i in range(8):
        v = i / 7
        w = w0 * (1 - v) ** .6 + .001
        for j in (0, 1):
            if fore:
                P[i, j] = (random.uniform(-.002, .002) + (j - .5) * 2 * w + math.sin(k * 2.4) * .035, 1.075 + .13 * v, 1.985 + .02 * (1 - v) - .15 * v)
            else:
                P[i, j] = (side * (.012 + (.085 + .055 * (1 - t)) * min(v * 1.7, 1) + .010 * math.sin(k * 1.7)), y + drift * v + (j - .5) * 2 * w, z + .025 * math.sin(min(v * 3, 1) * 1.57) - L * v ** 1.2)
            C[i, j] = (v * .8, 0, 0, .55 + .45 * v)
    b.sheet(P, C, .002)
for k in range(110): # tail
    a, L = random.uniform(0, math.tau), random.uniform(.72, 1.02)
    P, C = np.zeros((10, 2, 3)), np.zeros((10, 2, 4))
    q = random.uniform(.3, 1)
    for i in range(10):
        v = i / 9
        r = (.016 + .080 * math.sin(min(v * 1.25, 1) * 2.4)) * q
        for j in (0, 1):
            P[i, j] = (math.cos(a) * r + (j - .5) * .022 * (1 - v * .8), -.88 - .17 * math.sin(min(v * 1.9, 1) * 1.57) + math.sin(a) * r, 1.36 - L * v ** 1.25)
            C[i, j] = (min(v * 1.1, 1), 0, 0, .55 + .45 * v)
    b.sheet(P, C, .002)
b.done()
b = Beast("mare_tack") # red: 0 wool, .5 leather, 1 metal. It is painted by that and never hangs loose
def strap(points, wide, thick=.005, what=.5):
    b.loft([(*q, wide, thick) for q in points], 8, (what, 0, 0))
def over(y, a, out): # a point on the barrel, a from the spine downwards
    z0, rx, rz = np.interp(y, (-.46, -.22, .05, .30, .50), (1.16, 1.10, 1.07, 1.09, 1.15)), np.interp(y, (-.46, -.22, .05, .30, .50), (.285, .290, .295, .285, .24)), np.interp(y, (-.46, -.22, .05, .30, .50), (.34, .345, .355, .375, .36))
    return np.array((math.sin(a) * (rx + out), y, z0 + math.cos(a) * (rz + out)))
def cloth(y0, y1, a1, out, what, n=12, m=33, wave=0.):
    P, C = np.zeros((n, m, 3)), np.zeros((n, m, 4))
    for i in range(n):
        for j in range(m):
            a = (j / (m - 1) * 2 - 1) * a1
            P[i, j] = over(y0 + (y1 - y0) * i / (n - 1), a, out + wave * math.sin(j * 1.3 + i * .4) * abs(a / a1) ** 3)
            C[i, j] = (what, 0, 0, .8 if i in (0, n - 1) or j in (0, m - 1) else 1)
    b.sheet(P, C, .006)
cloth(-.40, .34, 1.62, .016, 0., wave=.004)      # blanket
cloth(-.10, .20, 2.02, .032, .5, n=8)            # flaps
b.loft([(0, -.30, 1.545, .15, .012), (0, -.27, 1.565, .165, .045), (0, -.22, 1.530, .150, .050), (0, -.08, 1.475, .125, .045), (0, .06, 1.475, .115, .045), (0, .16, 1.515, .100, .050), (0, .21, 1.560, .070, .050), (0, .235, 1.575, .03, .02)], 18, (.5, 0, 0), side_on=True)
ring = [over(.12, a, .018) for a in np.linspace(1.9, math.tau - 1.9, 9)]
strap(ring, .030)
for s in (-1, 1):
    strap([over(.06, s * 1.2, .045), over(.07, s * 1.75, .050), (s * .345, .08, .92), (s * .345, .08, .80)], .013)
    b.loft([(s * .345 + math.sin(t) * .062, .08, .745 + math.cos(t) * .058, .009, .006) for t in np.linspace(0, math.tau, 13)], 8, (1., 0, 0))
    b.loft([(s * .345 - .055, .08, .692, .006, .030), (s * .345 + .055, .08, .692, .006, .030)], 8, (1., 0, 0))
    # Bridle: cheek, brow, nose, and the rein to his hands
    strap([(s * .050, 1.00, 1.975), (s * .080, 1.09, 1.88), (s * .088, 1.20, 1.78), (s * .070, 1.36, 1.665), (s * .063, 1.47, 1.56)], .009)
    b.loft([(s * .064, 1.48 + math.sin(t) * .024, 1.545 + math.cos(t) * .024, .004, .004) for t in np.linspace(0, math.tau, 9)], 6, (1., 0, 0))
    strap([(s * .066, 1.47, 1.54), (s * .14, 1.20, 1.50), (s * .185, .86, 1.55), (s * .165, .58, 1.64), (s * .09, .36, 1.70), (s * .03, .27, 1.72)], .008)
b.loft([(math.sin(t) * .072, 1.355 + math.cos(t) * .060, 1.680 + math.cos(t) * .085, .009, .005) for t in np.linspace(0, math.tau, 17)], 8, (.5, 0, 0))
strap([(-.080, 1.085, 1.90), (-.05, 1.12, 1.975), (0, 1.13, 1.985), (.05, 1.12, 1.975), (.080, 1.085, 1.90)], .009)
b.done()

# ---- Red deer: hind and stag. red: ears and tail; green, blue: how far down a fore or hind leg
HOOF = bpy.data.materials.new("horn")


def deer(name, stag):
    b = Beast(name)
    k, S = (1.12 if stag else 1.0), dict(seg=22, side_on=True)
    w = 1.0 + .10 * stag
    b.loft([(0, -.74, 1.02, .02, .03), (0, -.69, 1.03, .105, .135), (0, -.55, 1.015, .168, .205), (0, -.32, .975, .170, .200), (0, -.06, .945, .190 * w, .225), (0, .18, .940, .186 * w, .252), (0, .38, .975, .150 * w, .250), (0, .52, 1.03, .080, .150), (0, .56, 1.05, .02, .04)], **S)
    b.loft([(0, .10, .99, .115 * w, .185), (0, .26, 1.045, .110 * w, .20), (0, .42, 1.13, .092 * w, .185 * w), (0, .54, 1.27, .070 * w, .135 * w), (0, .625, 1.42, .056 * w, .100 * w), (0, .67, 1.535, .050, .072), (0, .69, 1.58, .02, .03)], **S)
    b.loft([(0, .625, 1.560, .02, .03), (0, .665, 1.572, .046, .058), (0, .725, 1.572, .057, .070), (0, .790, 1.556, .055, .068), (0, .850, 1.526, .040, .052), (0, .915, 1.492, .029, .040), (0, .980, 1.460, .025, .033), (0, 1.035, 1.434, .027, .031), (0, 1.075, 1.413, .027, .028), (0, 1.094, 1.402, .019, .020), (0, 1.100, 1.398, .008, .008)], **S)
    b.loft([(0, -.70, 1.10, .030, .020), (0, -.755, 1.06, .030, .020), (0, -.785, .985, .022, .014), (0, -.79, .94, .005, .004)], 10, lambda t: (t * .6, 0, 0))
    for s in (-1, 1):
        # Cheek, the ridge over the eye, nostril
        b.loft([(s * .026, .69, 1.520, .018, .030), (s * .040, .745, 1.500, .017, .043), (s * .034, .810, 1.474, .013, .034), (s * .018, .90, 1.443, .010, .018), (s * .010, 1.00, 1.408, .010, .012), (s * .006, 1.055, 1.390, .009, .010)], 10)
        b.loft([(s * .044, .745, 1.604, .006, .006), (s * .061, .785, 1.594, .011, .010), (s * .052, .835, 1.566, .006, .006)], 10)
        b.loft([(s * .052, .760, 1.560, .006, .008), (s * .061, .790, 1.553, .009, .009), (s * .046, .840, 1.532, .005, .006)], 8)
        b.loft([(s * .017, 1.045, 1.438, .006, .006), (s * .026, 1.074, 1.424, .010, .010), (s * .018, 1.094, 1.408, .006, .006)], 8)
        fore = lambda t: (0, min(max(t - .08, 0) * 2.6, 1), 0)
        hind = lambda t: (0, 0, min(max(t - .08, 0) * 2.6, 1))
        b.loft([(s * .095, .33, 1.06, .055, .150), (s * .122, .32, .88, .064, .110), (s * .118, .325, .71, .044, .064), (s * .112, .345, .56, .030, .035), (s * .112, .350, .49, .032, .036), (s * .112, .345, .43, .022, .025), (s * .112, .340, .26, .018, .021), (s * .112, .340, .145, .022, .025), (s * .112, .358, .090, .018, .020), (s * .112, .378, .050, .022, .031), (s * .112, .390, .004, .026, .041)], 14, fore, side_on=True)
        b.loft([(s * .085, -.50, 1.08, .075, .175), (s * .130, -.47, .92, .088, .170), (s * .130, -.46, .77, .064, .118), (s * .122, -.53, .64, .038, .060), (s * .116, -.625, .53, .027, .042), (s * .116, -.640, .47, .025, .036), (s * .116, -.620, .39, .021, .026), (s * .116, -.590, .24, .018, .022), (s * .116, -.572, .140, .022, .026), (s * .116, -.552, .090, .018, .020), (s * .116, -.532, .050, .022, .031), (s * .116, -.520, .004, .026, .041)], 14, hind, side_on=True)
    if stag:  # the mane under the neck
        b.loft([(0, .40, .86, .04, .06), (0, .50, 1.02, .070, .115), (0, .60, 1.20, .058, .100), (0, .665, 1.38, .046, .070), (0, .70, 1.48, .02, .02)], **S)
    b.skin(.0068, 17000, 6)
    o = bpy.data.objects[name]
    ears(o, [((s * .036, .672, 1.600), (s * .182, .640, 1.735), (s * .30, 1, -.10), .040, .75) for s in (-1, 1)])
    if stag:  # twelve points
        a = Beast(name + "_horn")
        for s in (-1, 1):
            p = lambda *q: [(s * x, y, z, r, r) for x, y, z, r in q]
            a.loft(p((.034, .705, 1.615, .021), (.040, .695, 1.650, .024), (.060, .670, 1.70, .017), (.150, .600, 1.83, .0165), (.255, .535, 1.98, .0155), (.330, .530, 2.13, .0145), (.350, .580, 2.27, .013), (.335, .625, 2.36, .008), (.325, .650, 2.41, .002)), 10)
            a.loft(p((.050, .690, 1.665, .013), (.070, .770, 1.690, .012), (.090, .850, 1.735, .010), (.095, .900, 1.800, .006), (.094, .915, 1.840, .002)), 8)
            a.loft(p((.085, .650, 1.735, .012), (.120, .710, 1.775, .011), (.150, .770, 1.830, .008), (.160, .800, 1.880, .002)), 8)
            a.loft(p((.235, .550, 1.950, .012), (.270, .610, 1.985, .011), (.300, .675, 2.040, .008), (.310, .705, 2.090, .002)), 8)
            a.loft(p((.345, .560, 2.220, .011), (.390, .545, 2.290, .010), (.425, .545, 2.365, .006), (.435, .550, 2.400, .002)), 8)
            a.loft(p((.343, .600, 2.300, .010), (.320, .660, 2.345, .008), (.305, .705, 2.400, .002)), 8)
        rng = np.random.default_rng(4)  # burrs and furrows
        V = np.array(a.V)
        a.V = list(V + rng.normal(0, .0008, V.shape))
        a.done()
        h = bpy.data.objects[name + "_horn"]
        h.data.materials.clear()
        h.data.materials.append(HOOF)
        with bpy.context.temp_override(object=o, active_object=o, selected_editable_objects=[o, h], selected_objects=[o, h]):
            bpy.ops.object.join()
    for v in o.data.vertices:
        v.co *= k


deer("hind", False)
deer("stag", True)

def canine(b, at=lambda x, y, z: (x, y, z), k=1.0, slim=1.0):
    """The head of a wolf, and smaller and finer of a fox: a skull with a forehead, a square muzzle, a jaw of its own under it, and a nose that sits on
    the end like a button. at places a point, k is the size, slim how narrow the muzzle."""
    def put(rows, seg=18, **more):
        b.loft([(*at(x, y, z), w * k * (slim if y > .395 else 1), h * k) for x, y, z, w, h in rows], seg, **more)
    put([(0, .262, .500, .015, .02), (0, .298, .513, .051, .046), (0, .330, .517, .061, .048), (0, .358, .511, .055, .045), (0, .382, .501, .041, .038), (0, .402, .4935, .0300, .0310),
         (0, .428, .4875, .0262, .0265), (0, .452, .4830, .0245, .0242), (0, .470, .4800, .0225, .0222), (0, .480, .4790, .0175, .0185), (0, .484, .4790, .008, .010)], side_on=True)
    put([(0, .315, .474, .030, .020), (0, .350, .470, .036, .024), (0, .385, .4675, .028, .018), (0, .420, .4655, .0225, .0125), (0, .452, .4640, .0190, .0100), (0, .470, .4640, .0125, .0070)], side_on=True)
    put([(0, .470, .4960, .005, .004), (0, .481, .4935, .0125, .0090), (0, .4885, .4905, .0105, .0085), (0, .4915, .4890, .003, .003)], 12, side_on=True)
    for s in (-1, 1):
        put([(s * .040, .290, .497, .018, .032), (s * .046, .322, .484, .017, .032), (s * .037, .362, .481, .014, .021), (s * .026, .395, .482, .010, .014)], 10)
        put([(s * .024, .345, .551, .006, .005), (s * .040, .364, .543, .009, .006), (s * .032, .386, .528, .005, .004)], 8)


# ---- Fox
b = Beast("fox")
S = dict(seg=18, side_on=True)
b.loft([(0, -.33, .36, .01, .015), (0, -.30, .365, .050, .060), (0, -.18, .355, .068, .078), (0, .0, .345, .062, .072), (0, .14, .345, .066, .088), (0, .22, .365, .045, .070), (0, .26, .38, .01, .02)], **S)
b.loft([(0, .04, .350, .050, .062), (0, .14, .375, .048, .070), (0, .22, .420, .044, .060), (0, .29, .465, .038, .046), (0, .31, .48, .01, .02)], **S)
canine(b, lambda x, y, z: (x * .86, .300 + (y - .330) * .90, .482 + (z - .516) * .90), .88, .80)
b.loft([(0, -.31, .375, .022, .022), (0, -.40, .345, .040, .040), (0, -.52, .275, .055, .055), (0, -.64, .205, .050, .050), (0, -.73, .165, .028, .028), (0, -.77, .150, .004, .004)], 14, lambda t: (t * .8, 0, 0))
for s in (-1, 1):
    b.loft([(s * .036, .165, .37, .026, .060), (s * .044, .160, .28, .020, .032), (s * .044, .165, .19, .013, .017), (s * .044, .165, .10, .010, .012), (s * .044, .172, .035, .012, .014), (s * .044, .190, .008, .014, .022)], 10, lambda t: (0, min(t * 1.8, 1), 0), side_on=True)
    b.loft([(s * .032, -.245, .37, .034, .072), (s * .046, -.225, .28, .028, .050), (s * .046, -.255, .20, .015, .022), (s * .044, -.300, .145, .010, .014), (s * .044, -.275, .06, .010, .011), (s * .044, -.255, .008, .014, .022)], 10, lambda t: (0, 0, min(t * 1.8, 1)), side_on=True)
b.skin(.0045, 10000, 5)
ears(bpy.data.objects["fox"], [((s * .030, .300, .508), (s * .052, .286, .598), (s * .30, 1, .05), .027, .70) for s in (-1, 1)], .45)

# ---- Wolf, to the measure of the fox so that the same coat fits it; the game draws it larger. Higher in the leg, deep and narrow in the chest,
# a heavy neck, a broad head with small ears, and a tail that hangs
b = Beast("wolf")
U = .075  # higher in the leg
b.loft([(0, -.35, .365 + U, .01, .015), (0, -.32, .365 + U, .048, .060), (0, -.20, .360 + U, .062, .076), (0, -.04, .350 + U, .057, .076), (0, .12, .338 + U, .066, .104), (0, .21, .352 + U, .054, .090), (0, .27, .37 + U, .01, .02)], **S)
b.loft([(0, .00, .372 + U, .046, .062), (0, .12, .384 + U, .058, .084), (0, .21, .404 + U, .060, .082), (0, .280, .430 + U, .054, .066), (0, .325, .44 + U, .01, .02)], **S)
canine(b)
b.loft([(0, -.33, .375 + U, .020, .022), (0, -.385, .335 + U, .032, .034), (0, -.43, .255 + U, .042, .044), (0, -.46, .165 + U, .040, .042), (0, -.475, .095 + U, .024, .024), (0, -.480, .070 + U, .004, .004)], 14, lambda t: (t * .5, 0, 0))
for s in (-1, 1):
    # Fore and hind leg, and paws with toes
    fore, hind = (lambda t: (0, min(t * 1.8, 1), 0)), (lambda t: (0, 0, min(t * 1.8, 1)))
    b.loft([(s * .038, .160, .37 + U, .030, .070), (s * .044, .150, .27 + U, .026, .042), (s * .042, .160, .235, .0195, .026), (s * .041, .160, .120, .0155, .0175), (s * .041, .166, .040, .0165, .019), (s * .041, .172, .018, .016, .018)], 12, fore, side_on=True)
    b.loft([(s * .034, -.250, .37 + U, .038, .078), (s * .046, -.225, .275 + U, .033, .056), (s * .045, -.260, .245, .020, .031), (s * .043, -.316, .180, .0145, .021), (s * .043, -.292, .070, .0155, .0175), (s * .043, -.284, .018, .015, .017)], 12, hind, side_on=True)
    for x, y, up in ((s * .041, .166, (0, 1, 0)), (s * .043, -.288, (0, 0, 1))):
        b.loft([(x, y - .014, .016, .012, .012), (x, y + .010, .018, .022, .018), (x, y + .030, .016, .024, .016), (x, y + .042, .012, .018, .011)], 14, up, side_on=True)
        for k in (-1.5, -.5, .5, 1.5):
            f = .050 if abs(k) < 1 else .042
            b.loft([(x + k * .0105, y + .024, .015, .0065, .009), (x + k * .0125, y + f - .004, .012, .0075, .010), (x + k * .0125, y + f + .007, .006, .003, .004)], 8, up, side_on=True)
b.skin(.0038, 14000, 3)
ears(bpy.data.objects["wolf"], [((s * .037, .312, .549), (s * .055, .300, .606), (s * .30, 1, .05), .026, .70) for s in (-1, 1)], .62)
bpy.ops.export_scene.gltf(filepath=str(OUT / "animals.glb"), export_animations=False, export_vertex_color="ACTIVE", export_materials="EXPORT")
