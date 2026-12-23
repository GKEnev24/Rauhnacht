"""The wild things of the valley: crows, sitting and on the wing, and the snow hare.

blender -b -P tools/blender/animals.py     writes game/assets/animals/animals.glb
Vertex colours tell beast.gdshader what moves: red how far out on a wing or up an ear, green the fore legs, blue the hind legs; alpha is shade.
"""
import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import skel

OUT = skel.GAME / "assets" / "animals"
bpy.ops.wm.read_homefile(use_empty=True)
MAT = bpy.data.materials.new("beast")


class Beast:
    """y forward, z up, metres."""

    def __init__(self, name):
        self.name, self.V, self.F, self.C = name, [], [], []

    def loft(self, rings, seg=14, move=(0, 0, 0), grow=None):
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
            side /= np.linalg.norm(side)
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

# ---- Snow hare, stretched for the run
b = Beast("hare")
b.loft([(0, -.235, .175, .012, .012), (0, -.20, .185, .055, .060), (0, -.11, .190, .074, .083), (0, .0, .182, .062, .068), (0, .09, .180, .052, .058), (0, .145, .205, .036, .042), (0, .185, .238, .036, .038), (0, .225, .236, .030, .032), (0, .262, .222, .016, .017), (0, .275, .218, .004, .005)], 18)
b.loft([(0, -.215, .205, .010, .010), (0, -.250, .225, .026, .026), (0, -.275, .240, .008, .008)], 10)
for s in (-1, 1):
    b.loft([(s * .015, .175, .262, .010, .006), (s * .024, .140, .315, .017, .006), (s * .030, .100, .362, .014, .005), (s * .032, .078, .385, .003, .002)], 10, lambda t: (t, 0, 0))
    b.loft([(s * .040, -.150, .185, .036, .060), (s * .052, -.120, .125, .026, .036), (s * .054, -.170, .070, .014, .015), (s * .052, -.130, .018, .012, .010), (s * .052, -.055, .010, .012, .008)], 10, lambda t: (0, 0, min(t * 1.6, 1)))
    b.loft([(s * .028, .100, .165, .022, .030), (s * .032, .105, .105, .012, .014), (s * .032, .098, .045, .009, .009), (s * .032, .125, .010, .010, .007)], 10, lambda t: (0, min(t * 1.5, 1), 0))
b.done()
bpy.ops.export_scene.gltf(filepath=str(OUT / "animals.glb"), export_animations=False, export_vertex_color="ACTIVE", export_materials="EXPORT")
