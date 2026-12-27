"""The horse: a sculpted body and saddlery by naminoff (tools/blender/horse, CC BY 4.0) on a skeleton of our own, with mane and tail.

blender -b -P tools/blender/steed.py -- [folder] [look]     writes game/assets/animals/steed.glb and its textures; look: pictures of it as well
y is forward, z up, +x its right side, metres; turned round at the very end so that it looks along +z in the engine.
UV: the painted textures. Skinning moves the points before a shader sees them, so each carries where it lay at rest:
UV2 = (y, z), UV3 = (x, along a hair).
Vertex colours: hide: red bare skin, green lower leg. hair: red how loosely it hangs, alpha shade.
"""
import json
import math
import random
import struct
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).parent))
import skel

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
LOOK = "look" in ARGS
ARGS = [a for a in ARGS if a != "look"]
OUT = Path(ARGS[0]) if ARGS else skel.GAME / "assets" / "animals"
SOURCE = Path(__file__).parent / "horse" / "armored_horse.glb"
bpy.ops.wm.read_homefile(use_empty=True)

# ---- The bought-in body, at the size of a mountain horse, the middle of the saddle over the origin
SIZE, AHEAD = 1.07, .26
bpy.ops.import_scene.gltf(filepath=str(SOURCE))
parts = {}
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    o.data.transform(Matrix.Diagonal((SIZE, SIZE, SIZE, 1)) @ Matrix.Rotation(math.pi, 4, "Z") @ o.matrix_world)
    o.parent = None
    o.matrix_world = Matrix()
    parts[o.data.materials[0].name[:2], len(o.data.polygons)] = o
hide, cloth, saddle, straps = (parts[k] for k in (("02", 15876), ("02", 8320), ("08", 3580), ("07", 9212)))
for o in list(bpy.context.scene.objects):
    if o not in (hide, cloth, saddle, straps):
        bpy.data.objects.remove(o)
low_ = min(v.co.z for v in hide.data.vertices)
for o, n in ((hide, "hide"), (cloth, "cloth"), (saddle, "saddle"), (straps, "straps")):
    o.data.transform(Matrix.Translation((0, AHEAD, -low_)))
    o.name = n
    o.data.materials.clear()
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    if o is hide:
        # A mare: the belly runs on smoothly to the groin
        on = [v for v in bm.verts if abs(v.co.x) < .075 and -.80 < v.co.y - AHEAD < -.58 and v.co.z < 1.10]
        for _ in range(40):
            bmesh.ops.smooth_vert(bm, verts=on, factor=.5, use_axis_x=False, use_axis_y=True, use_axis_z=True)
    if o is straps:
        # Of the harness what a rider needs; the plates, their rosettes and the stiff reins stay behind
        seen, left = set(), []
        for v in bm.verts:
            if v in seen:
                continue
            piece, todo = [], [v]
            seen.add(v)
            while todo:
                q = todo.pop()
                piece.append(q)
                for e in q.link_edges:
                    w = e.other_vert(q)
                    if w not in seen:
                        seen.add(w)
                        todo.append(w)
            a = np.array([q.co for q in piece]) - (0, AHEAD, 0)
            lo, hi = a.min(0), a.max(0)
            studs = lo[2] > 1.72 and hi[2] < 1.86 and hi[1] - lo[1] < .06
            reins = hi[1] > 1. and lo[1] < .1
            collar = lo[1] > .2 and hi[1] < .6
            if studs or reins or collar:
                left += piece
        bmesh.ops.delete(bm, geom=left, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    if o.data.has_custom_normals:
        with bpy.context.temp_override(object=o, active_object=o):
            bpy.ops.mesh.customdata_custom_splitnormals_clear()
    o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    o.data.uv_layers[0].name = "map"
    while len(o.data.uv_layers) > 1:
        o.data.uv_layers.remove(o.data.uv_layers[-1])

# Its paint, as it lies in the file
raw = SOURCE.read_bytes()
n = struct.unpack("<I", raw[12:16])[0]
gltf, blob = json.loads(raw[20:20 + n]), raw[20 + n + 8:]
for m in gltf["materials"]:
    name = {"02": "hide", "07": "straps", "08": "saddle"}.get(m["name"][:2])
    if name:
        for k, t in (("c", m["pbrMetallicRoughness"]["baseColorTexture"]), ("orm", m["occlusionTexture"]), ("n", m["normalTexture"])):
            im = gltf["images"][gltf["textures"][t["index"]]["source"]]
            v = gltf["bufferViews"][im["bufferView"]]
            at_ = v.get("byteOffset", 0)
            (OUT / f"steed_{name}_{k}.{'jpg' if 'jpeg' in im['mimeType'] else 'png'}").write_bytes(blob[at_:at_ + v["byteLength"]])


def smooth(rows, n):
    """Catmull-Rom through a table of numbers."""
    r = np.array(rows, float)
    t = np.linspace(0, len(r) - 1, n)
    i = np.clip(t.astype(int), 0, len(r) - 2)
    f = (t - i)[:, None]
    p = lambda k: r[np.clip(k, 0, len(r) - 1)]
    a, b, c, d = p(i - 1), p(i), p(i + 1), p(i + 2)
    return b + .5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))


def add(name, V, F):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in V], [], [tuple(int(i) for i in f) for f in F])
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def points(o):
    a = np.zeros(len(o.data.vertices) * 3, "f4")
    o.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


# ---- Bones, joint by joint, measured on the body; those with an s stand once on each side
HEAD_A, HEAD_D, HEAD_N = np.array((.955 + AHEAD, 2.040)), np.array((.555, -.832)), np.array((.832, .555))
hd = lambda x, u, v: (x, *(HEAD_A + HEAD_D * u + HEAD_N * v)) # along the face from the poll, and out of the forehead
J = {
    "root": ((0, -.52, 1.30), (0, -.67, 1.30), None),
    "pelvis": ((0, -.64, 1.43), (0, -1.02, 1.42), "root"),
    "loin": ((0, -.60, 1.43), (0, -.40, 1.40), "root"),
    "chest": ((0, -.40, 1.40), (0, .12, 1.36), "loin"),
    "neck_1": ((0, .20, 1.42), (0, .36, 1.55), "chest"),
    "neck_2": ((0, .36, 1.55), (0, .52, 1.70), "neck_1"),
    "neck_3": ((0, .52, 1.70), (0, .68, 1.835), "neck_2"),
    "neck_4": ((0, .68, 1.835), (0, .835, 1.945), "neck_3"),
    "head": ((0, .835, 1.945), (0, 1.16, 1.61), "neck_4"),
    "jaw": ((0, .87, 1.80), (0, 1.11, 1.55), "head"),
    "tail_1": ((0, -1.11, 1.505), (0, -1.225, 1.465), "pelvis"),
    "tail_2": ((0, -1.225, 1.465), (0, -1.30, 1.33), "tail_1"),
    "tail_3": ((0, -1.30, 1.33), (0, -1.325, 1.12), "tail_2"),
    "tail_4": ((0, -1.325, 1.12), (0, -1.32, .87), "tail_3"),
    "tail_5": ((0, -1.32, .87), (0, -1.305, .55), "tail_4"),
}
for q, s in (("r", 1), ("l", -1)):
    J |= {
        f"ear_{q}": ((s * .078, .925, 2.035), (s * .096, .985, 2.150), "head"),
        f"blade_{q}": ((s * .110, .020, 1.500), (s * .185, .400, 1.170), "chest"),
        f"arm_{q}": ((s * .185, .400, 1.170), (s * .190, .190, .985), f"blade_{q}"),
        f"fore_{q}": ((s * .190, .190, .985), (s * .187, .212, .525), f"arm_{q}"),
        f"shin_{q}": ((s * .187, .212, .525), (s * .186, .203, .195), f"fore_{q}"),
        f"past_{q}": ((s * .186, .203, .195), (s * .190, .282, .083), f"shin_{q}"),
        f"hoof_{q}": ((s * .190, .282, .083), (s * .190, .372, .004), f"past_{q}"),
        f"thigh_{q}": ((s * .135, -.935, 1.270), (s * .195, -.800, .990), "pelvis"),
        f"gaskin_{q}": ((s * .195, -.800, .990), (s * .185, -1.105, .620), f"thigh_{q}"),
        f"hock_{q}": ((s * .185, -1.105, .620), (s * .186, -1.085, .200), f"gaskin_{q}"),
        f"hpast_{q}": ((s * .186, -1.085, .200), (s * .190, -1.000, .083), f"hock_{q}"),
        f"hhoof_{q}": ((s * .190, -1.000, .083), (s * .190, -.885, .004), f"hpast_{q}"),
    }
fwd = lambda p: (p[0], p[1] + AHEAD, p[2])
J = {n: (fwd(a), fwd(b), up) for n, (a, b, up) in J.items()}

arm = bpy.data.armatures.new("steed")
rig = bpy.data.objects.new("steed", arm)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for n, (a, b, up) in J.items():
    e = arm.edit_bones.new(n)
    e.head, e.tail = a, b
    e.roll = 0
    e.use_deform = n not in ("root", "jaw") and not n.startswith("tail")
    if up:
        e.parent = arm.edit_bones[up]
bpy.ops.object.mode_set(mode="OBJECT")

# Which bone carries which part of the hide: heat that spreads from the bones through the body
bpy.ops.object.select_all(action="DESELECT")
hide.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
hide.modifiers.clear()
hide.parent = None
co = points(hide)
names = [g.name for g in hide.vertex_groups]
W = np.zeros((len(co), len(names)), "f4")
for v in hide.data.vertices:
    for g in v.groups:
        W[v.index, g.group] = g.weight
print("HIDE", len(hide.data.polygons), "faces", co.min(0).round(3), co.max(0).round(3), "without a bone:", int((W.sum(1) < .01).sum()))
best = np.argsort(-W, 1)[:, :4]
keep = np.zeros_like(W)
np.put_along_axis(keep, best, np.take_along_axis(W, best, 1), 1)
W = keep / np.maximum(keep.sum(1, keepdims=True), 1e-6)


def bind(o, G):
    """G: for every point {bone: weight}."""
    o.vertex_groups.clear()
    groups = {}
    for i, g in enumerate(G):
        for b, w in g.items():
            if w > .004:
                if b not in groups:
                    groups[b] = o.vertex_groups.new(name=b)
                groups[b].add([i], float(w), "REPLACE")


bind(hide, [{names[k]: W[i, k] for k in best[i]} for i in range(len(co))])
tree = BVHTree.FromPolygons([tuple(p) for p in co], [tuple(p.vertices) for p in hide.data.polygons])
near = KDTree(len(co))
for i, p in enumerate(co):
    near.insert(p, i)
near.balance()


def carried(p, only=None):
    """The bones that move the hide beneath a point."""
    g = {}
    for _, i, d in near.find_n(Vector(p), 5):
        for k in best[i]:
            if W[i, k] > .004 and (only is None or names[k] in only):
                g[names[k]] = g.get(names[k], 0) + float(W[i, k]) / (d + .01)
    s = sum(g.values())
    g = dict(sorted(g.items(), key=lambda x: -x[1])[:4]) if s else {"chest": 1.}
    s = sum(g.values())
    return {b: w / s for b, w in g.items()}


def inside(p):
    """The distance to the skin at a point, negative within."""
    at_, nor, _, d = tree.find_nearest(Vector(p))
    return d if (Vector(p) - at_).dot(nor) > 0 else -d


def skin(from_, way, out=0.):
    """The outermost point of the hide along a ray, and a little further."""
    from_, way = Vector(from_), Vector(way).normalized()
    hit = tree.ray_cast(from_ + way * .60, -way)[0]
    return np.array((hit if hit else from_) + way * out)


def paint(o, C, along=None):
    me = o.data
    for c in list(me.color_attributes):
        me.color_attributes.remove(c)
    me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.array(C, "f4").ravel())
    me.color_attributes.active_color = me.color_attributes[0]
    loop = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", loop)
    rest = points(o)
    along = np.zeros(len(rest), "f4") if along is None else np.array(along, "f4")
    if not me.uv_layers:
        me.uv_layers.new(name="map")
    me.uv_layers.new(name="yz").data.foreach_set("uv", rest[loop][:, 1:].ravel())
    me.uv_layers.new(name="x").data.foreach_set("uv", np.stack([rest[loop][:, 0], along[loop]], 1).ravel())
    me.uv_layers["map"].active = me.uv_layers["map"].active_render = True


step = lambda v, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
low = np.where(co[:, 1] > -.1, step(co[:, 2], .68, .42), step(co[:, 2], .76, .50)) * (np.abs(co[:, 0]) > .05)
u = (co[:, 1] - HEAD_A[0]) * HEAD_D[0] + (co[:, 2] - HEAD_A[1]) * HEAD_D[1]
v = (co[:, 1] - HEAD_A[0]) * HEAD_N[0] + (co[:, 2] - HEAD_A[1]) * HEAD_N[1]
face = co[:, 1] > .80 + AHEAD
bare = step(u, .33, .47) * face
paint(hide, np.stack([np.clip(bare, 0, 1), low, np.zeros(len(co)), np.ones(len(co))], 1))


class Parts:
    def __init__(self):
        self.V, self.F, self.C, self.L, self.G = [], [], [], [], []

    def sheet(self, P, C, L, bone, thick=0.):
        n, m = P.shape[:2]
        for z in ((thick, -thick) if thick else (0.,)):
            k = len(self.V)
            off = np.zeros(3)
            if thick:
                a = np.gradient(P, axis=0)
                b = np.gradient(P, axis=1)
                off = np.cross(b, a)
                off = off / (np.linalg.norm(off, axis=2, keepdims=True) + 1e-9) * z
            self.V += list((P + off).reshape(-1, 3))
            self.C += list(C.reshape(-1, 4))
            self.L += list(L.reshape(-1))
            self.G += [bone] * (n * m) if isinstance(bone, str) else list(bone)
            for i in range(n - 1):
                for j in range(m - 1):
                    q = (k + i * m + j, k + i * m + j + 1, k + (i + 1) * m + j + 1, k + (i + 1) * m + j)
                    self.F.append(q if z >= 0 else tuple(reversed(q)))
        if thick:
            # A rim, so that cloth and leather have an edge
            a, e = k - n * m, n * m
            rim = [i * m for i in range(n)] + [(n - 1) * m + j for j in range(1, m)] + [i * m + m - 1 for i in range(n - 2, -1, -1)] + [j for j in range(m - 2, 0, -1)]
            for i in range(len(rim)):
                x, y = rim[i], rim[(i + 1) % len(rim)]
                self.F.append((a + x, a + y, a + e + y, a + e + x))

    def done(self, name):
        o = add(name, self.V, self.F)
        paint(o, self.C, self.L)
        for b in sorted(set(x for g in self.G for x in ([g] if isinstance(g, str) else g))):
            vg = o.vertex_groups.new(name=b)
            for i, g in enumerate(self.G):
                if g == b:
                    vg.add([i], 1.0, "REPLACE")
                elif not isinstance(g, str) and b in g:
                    vg.add([i], g[b], "REPLACE")
        print("PART", name, len(self.F), "faces")
        return o


# Eyes: the front of a ball between the lids of each, wet and dark
eyes = Parts()
for s in (1, -1):
    hit, nor = tree.ray_cast(Vector((s * .4, .977 + AHEAD, 1.876)), Vector((-s, 0, 0)))[:2]
    nor = np.array(nor)
    a = np.array((0, .915, -.40))
    a -= nor * (a @ nor)
    a /= np.linalg.norm(a)
    b = np.cross(nor, a)
    P = np.zeros((11, 24, 3))
    for i in range(11):
        t = i / 10 * 1.15
        for j in range(24):
            g = j / 23 * math.tau
            P[i, j] = np.array(hit) - nor * .0100 + nor * math.cos(t) * .0185 + a * math.sin(t) * math.cos(g) * .0275 + b * math.sin(t) * math.sin(g) * .0200
    eyes.sheet(P[:, ::-1], np.tile((0, 0, 0, 1.), (11, 24, 1)), np.tile(np.linspace(0, 1.15 / math.pi, 11)[:, None], (1, 24)), "head")
eyes = eyes.done("eyes")

# ---- Mane, forelock, tail
random.seed(4)
hair = Parts()
crest = np.array([skin((0, y + AHEAD, 1.45), (0, 0, 1))[1:] for y in np.linspace(.03, .77, 24)])
fine = smooth(crest, 400)


def lock(root, dirs, L, w, bones, n=9, side=(0, 1, 0), stiff=.8, lift=0., off=None):
    P, C, A = np.zeros((n, 3, 3)), np.zeros((n, 3, 4)), np.zeros((n, 3))
    p = np.array(root, float)
    g = []
    for i in range(n):
        v = i / (n - 1)
        d = dirs(v, p)
        d = np.array(d, float) / (np.linalg.norm(d) + 1e-9)
        if i:
            p = p + d * L / (n - 1)
            # Hair lies on the skin and never in it
            for _ in range(14):
                if not i or inside(p) > .010 + lift * min(v * 3, 1):
                    break
                p = p + np.array((math.copysign(.006, p[0]), 0, 0) if off is None else off)
        x = np.cross(d, side)
        x /= np.linalg.norm(x) + 1e-9
        across = np.cross(x, d)
        ww = w * (1 - v ** 2.2) + .0012
        for j in (-1, 0, 1):
            P[i, j + 1] = p + across * j * ww + x * (.0035 * (1 - abs(j)))
            C[i, j + 1] = (v * stiff, random.random() * .0 + (j + 1) / 2, 0, .45 + .55 * min(v * 2.2, 1))
            A[i, j + 1] = v
            g.append(bones(p, v))
    hair.sheet(P, C, A, g)


for k in range(900):
    t = random.random()
    y, z = fine[int(t * 399)]
    side = 1 if random.random() < .62 else -1
    L = random.uniform(.27, .45) * (1 - .50 * t ** 2) * (.45 + .55 * min(t / .12, 1)) * (1 if side > 0 else .78)
    lean, start = random.uniform(-.16, .10), random.uniform(-.012, .012)
    wave = random.uniform(0, 6.3)
    b = carried((0, y, z))

    def dirs(v, p, side=side, lean=lean, wave=wave):
        # Up out of the crest, over, and down along the neck without going into it
        return np.array((side * (.9 * math.exp(-v * 7) + .10), lean + .10 * math.sin(v * 5 + wave), .50 * math.exp(-v * 9) - .95 * min(v * 5, 1)))
    lock((start, y + random.uniform(-.008, .008), z - .010), dirs, L, random.uniform(.010, .018), lambda p, v, b=b: b, side=(0, 1, 0), lift=random.uniform(0, .016))
for k in range(110): # forelock
    a = random.uniform(-1, 1)

    def dirs(v, p, a=a):
        return np.array((a * .16, HEAD_D[0] + .55 * math.exp(-v * 6), HEAD_D[1] * min(.2 + v * 4, 1) + .5 * math.exp(-v * 8)))
    lock(hd(a * .034, -.035 + random.uniform(-.014, .02), -.012), dirs, random.uniform(.13, .23), .009, lambda p, v: "head", side=(1, 0, 0), stiff=.5, off=(0, HEAD_N[0] * .006, HEAD_N[1] * .006))
TAIL = [np.array(J["tail_%d" % i][0]) for i in range(1, 6)] + [np.array(J["tail_5"][1])]


def tail_bone(p):
    z = [q[2] for q in TAIL]
    i = int(np.clip(np.searchsorted([-a for a in z], -p[2]) - 1, 0, 4))
    f = float(np.clip((z[i] - p[2]) / max(z[i] - z[i + 1], .01), 0, 1))
    return {"tail_%d" % (i + 1): 1 - f * .5, "tail_%d" % min(i + 2, 5): f * .5} if i < 4 else {"tail_5": 1.}


for k in range(520):
    t = random.random() ** 1.6 * .85
    root = TAIL[0] * (1 - t) + TAIL[1] * t if t < .5 else TAIL[1] * (1 - (t - .5) * 1.4) + TAIL[2] * (t - .5) * 1.4
    a = random.uniform(0, math.tau)
    out = np.array((math.cos(a), min(math.sin(a) * .6, .1), 0))
    root = root + out * .018 + (0, 0, .015)
    L = random.uniform(.62, 1.02) * (1 - .25 * t)
    wave = random.uniform(0, 6.3)

    def dirs(v, p, out=out, wave=wave, k=k):
        full = math.sin(min(v * 1.15, 1) * math.pi)
        return np.array((out[0] * (.42 * math.exp(-v * 3) + .16 * full - .20 * v) + .05 * math.sin(v * 6 + wave), -.75 * math.exp(-v * 4.5) + out[1] * (.35 * full + .15) + .04 * math.sin(v * 5 + wave), -.25 - min(v * 5, 1)))
    lock(root, dirs, L, random.uniform(.009, .016), lambda p, v: tail_bone(p), n=12, side=(math.sin(a), math.cos(a), 0), off=(0, -.006, 0))
hair = hair.done("hair")

# ---- Saddlery: the cloth and the straps give with the hide beneath them, the saddle and what hangs from it stay in one piece
m = cloth.modifiers.new("fewer", "DECIMATE")
m.ratio = .4
with bpy.context.temp_override(object=cloth, active_object=cloth, selected_editable_objects=[cloth]):
    bpy.ops.object.modifier_apply(modifier=m.name)
TRUNK = ("chest", "loin", "pelvis")
for o in (cloth, saddle, straps):
    p = points(o)
    if o is straps:
        # The stirrups hang clear of the ribs, so that there is room for his legs
        out = step(p[:, 2], 1.40, 1.05) * .055 * (np.abs(p[:, 0]) > .245) * (p[:, 1] > -.32 + AHEAD) * (p[:, 1] < -.13 + AHEAD)
        hang = (np.abs(p[:, 0]) > .245) & (p[:, 1] > -.32 + AHEAD) & (p[:, 1] < -.13 + AHEAD)
        girth = np.zeros(len(p), bool)
        links = [[] for _ in p]
        for e in o.data.edges:
            a, b = e.vertices
            links[a].append(b)
            links[b].append(a)
        done = np.zeros(len(p), bool)
        for i in range(len(p)):
            if done[i]:
                continue
            piece, todo = [], [i]
            done[i] = True
            while todo:
                q = todo.pop()
                piece.append(q)
                for w in links[q]:
                    if not done[w]:
                        done[w] = True
                        todo.append(w)
            if np.ptp(p[piece, 0]) > .3 and p[piece, 2].min() < 1.0:
                girth[piece] = True
        hang &= ~girth
        p[:, 0] += np.sign(p[:, 0]) * out * hang
        o.data.vertices.foreach_set("co", p.astype("f4").ravel())
        G = [{"head": 1.} if q[1] > .70 + AHEAD else {"chest": 1.} if hang[i] else carried(q, TRUNK) for i, q in enumerate(p)]
        iron = p[hang & (p[:, 2] < .88)]
        FOOT = [round(float(x), 4) for x in (np.abs(iron[:, 0]).mean(), iron[:, 1].mean(), iron[:, 2].max())]
    else:
        G = [{"chest": 1.}] * len(p) if o is saddle else [carried(q, TRUNK) for q in p]
    bind(o, G)
    paint(o, np.tile((0, 0, 0, 1.), (len(p), 1)))
    print("PART", o.name, len(o.data.polygons), "faces")
seat = [round(max(q.z for q in [saddle.ray_cast((0, y, 2.2), (0, 0, -1))[1]]), 4) for y in (-.12, -.06, 0, .06)]
print("STEED", json.dumps({"foot": FOOT, "seat": seat}))

# Everything that is hide becomes one mesh, everything that is harness another
MAT = {n: bpy.data.materials.new(n) for n in ("hide", "eyes", "hair", "cloth", "saddle", "straps")}
for n, o in {"hide": hide, "eyes": eyes, "hair": hair, "cloth": cloth, "saddle": saddle, "straps": straps}.items():
    o.data.materials.append(MAT[n])
for first, rest in ((hide, [eyes]), (cloth, [saddle, straps])):
    with bpy.context.temp_override(object=first, active_object=first, selected_editable_objects=[first, *rest], selected_objects=[first, *rest]):
        bpy.ops.object.join()
tack = cloth
tack.name = "tack"
turn = Matrix.Rotation(math.pi, 4, "Z")
for o in (hide, hair, tack):
    o.data.transform(turn)
    o.parent = rig
    o.modifiers.new("Armature", "ARMATURE").object = rig
arm.transform(turn)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action="DESELECT")
for o in (rig, hide, hair, tack):
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT / "steed.glb"), use_selection=True, export_animations=False, export_materials="EXPORT", export_apply=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print("BUILT", round((OUT / "steed.glb").stat().st_size / 1e6, 2), "MB")

if LOOK:
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.show_cavity = True
    sc.display.shading.color_type = "MATERIAL"
    for n, c in {"hide": (.42, .25, .15, 1), "eyes": (.02, .02, .02, 1), "hair": (.08, .06, .05, 1), "cloth": (.35, .10, .08, 1), "saddle": (.20, .11, .07, 1), "straps": (.14, .08, .05, 1)}.items():
        MAT[n].diffuse_color = c
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = 1100, 900
    look = Path(skel.TOOLS) / "steed"
    look.mkdir(exist_ok=True)
    for name, at_, from_, lens, harness in (("side", (0, -.22, 1.05), (4.6, -.22, 1.25), 50, 1), ("bare", (0, -.22, 1.05), (4.6, -.22, 1.25), 50, 0), ("front", (0, -.3, 1.10), (2.3, -4.2, 1.5), 50, 1), ("back", (0, .2, 1.05), (2.6, 3.8, 1.6), 50, 0), ("face", (0, -1.2, 1.80), (1.25, -2.05, 1.9), 50, 1), ("mane", (0, -.75, 1.75), (-3, -.75, 2.0), 90, 0), ("legs", (0, -.1, .45), (2.6, -.9, .6), 50, 0)):
        tack.hide_render = not harness
        cam.location = from_
        cam.data.lens = lens
        cam.rotation_euler = (Vector(at_) - Vector(from_)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = str(look / f"{name}.png")
        bpy.ops.render.render(write_still=True)
