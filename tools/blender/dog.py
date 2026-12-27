"""The dog: a scan by Nyilonelycompany (tools/blender/dog, CC BY 4.0) with the joints that came with it, cleaned, closed and painted.

blender -b -P tools/blender/dog.py -- [folder] [look]     writes game/assets/animals/dog.glb, dog_c.png and dog_n.png; look: pictures as well
y is forward, z up, +x its right side, metres; turned round at the very end so that it looks along +z in the engine.
UV: the painted textures, the same for both sides. UV2 = (y, z), UV3 = (x, how far out in the coat): where a point lay at rest.
Vertex colours: red how long the hair is, green bare skin, blue ear, alpha shade.
"""
import math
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
SOURCE = Path(__file__).parent / "dog" / "scanned_dog.glb"
SIZE, FACES, LAYERS, TEX = 1.66, 9000, 12, 1024
bpy.ops.wm.read_homefile(use_empty=True)
step = lambda v, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))

# ---- The scan, its joints and what each of them carries
bpy.ops.import_scene.gltf(filepath=str(SOURCE))
S = bpy.context.scene
file_rig = next(o for o in S.objects if o.type == "ARMATURE")
short = lambda n: n.rsplit("_", 1)[0]
BH = {short(b.name): np.array(file_rig.matrix_world @ b.head_local) for b in file_rig.data.bones}
BT = {short(b.name): np.array(file_rig.matrix_world @ b.tail_local) for b in file_rig.data.bones}


def bone_of(n):
    """The joint of ours that takes over what a joint of the file carried."""
    s = "l" if ".L" in n else "r"
    fixed = {"spine": "tail_4", "spine.001": "tail_3", "spine.002": "tail_2", "spine.003": "tail_1", "spine.004": "pelvis", "spine.005": "loin", "spine.006": "loin",
             "spine.007": "chest", "spine.008": "chest", "spine.009": "neck_1", "spine.010": "neck_2", "spine.011": "neck_3"}
    if n in fixed:
        return fixed[n]
    for start, b in (("pelvis", "pelvis"), ("breast", "chest"), ("shoulder", "blade_" + s), ("front_thigh", "arm_" + s), ("front_shin", "fore_" + s), ("front_foot", "shin_" + s),
                     ("front_toe", "past_" + s), ("f_palm", "past_" + s), ("f_", "hoof_" + s), ("thigh", "thigh_" + s), ("shin", "gaskin_" + s), ("foot", "hock_" + s),
                     ("toe", "hpast_" + s), ("r_palm", "hpast_" + s), ("r_", "hhoof_" + s), ("ear", "ear_" + s), ("jaw", "head" if "." in n else "jaw"), ("chin", "jaw"),
                     ("lip.B", "jaw"), ("tongue", "jaw"), ("teeth.B", "jaw")):
        if n.startswith(start):
            return b
    return "head"


NAMES = sorted({bone_of(n) for n in BH if "rootJoint" not in n})
V, F, UV, W = [], [], [], []
for o in [o for o in S.objects if o.type == "MESH" and "Icos" not in o.name]:
    me, k = o.data, sum(len(v) for v in V)
    a = np.zeros(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    V.append(np.c_[a.reshape(-1, 3), np.ones(len(me.vertices))] @ np.array(o.matrix_world).T)
    f = np.zeros(len(me.polygons) * 3, int)
    me.loops.foreach_get("vertex_index", f)
    F.append(f.reshape(-1, 3) + k)
    u = np.zeros(len(me.loops) * 2)
    me.uv_layers[0].data.foreach_get("uv", u)
    at = np.zeros((len(me.vertices), 2))
    at[f] = u.reshape(-1, 2)
    UV.append(at)
    w = np.zeros((len(me.vertices), len(NAMES)))
    to = [NAMES.index(bone_of(short(g.name))) if "rootJoint" not in g.name else -1 for g in o.vertex_groups]
    for v in me.vertices:
        for g in v.groups:
            if to[g.group] >= 0:
                w[v.index, to[g.group]] += g.weight
    W.append(w)
V, F, UV, W = np.concatenate(V)[:, :3], np.concatenate(F), np.concatenate(UV), np.concatenate(W)
W /= np.maximum(W.sum(1, keepdims=True), 1e-6)
im = bpy.data.images[0]
px = np.array(im.pixels[:]).reshape(im.size[1], im.size[0], 4)[:, :, :3]
C = px[np.clip((UV[:, 1] % 1 * im.size[1]).astype(int), 0, im.size[1] - 1), np.clip((UV[:, 0] % 1 * im.size[0]).astype(int), 0, im.size[0] - 1)]
for o in list(S.objects):
    bpy.data.objects.remove(o)

# ---- Upright and straight: the middle between left and right joints is the middle of the dog, and the tail hangs in it
pairs = [n for n in BH if ".L" in n and n.replace(".L", ".R") in BH]
mid = np.array([(BH[n] + BH[n.replace(".L", ".R")]) / 2 for n in pairs] + [BH[n] for n in BH if n in ("spine.005", "spine.006", "spine.007", "spine.008", "spine.009", "spine.010", "spine.011")])
fit = np.linalg.lstsq(np.c_[mid[:, 1:], np.ones(len(mid))], mid[:, 0], rcond=None)[0]
n = np.array((1, -fit[0], -fit[1]))
off, n = fit[2] / np.linalg.norm(n), n / np.linalg.norm(n)
right = n
fore = np.array((0, 1., 0)) - n * n[1]
fore /= np.linalg.norm(fore)
turn = np.stack([right, fore, np.cross(right, fore)])
straight = lambda p: (np.asarray(p) @ turn.T) - (off, 0, 0)
print("LEANED", (turn[0]).round(4), round(off, 4))
V = straight(V)
BH, BT = {k: straight(v) for k, v in BH.items()}, {k: straight(v) for k, v in BT.items()}
tail = ["spine.003", "spine.002", "spine.001", "spine"]
new, moved, p = V.copy(), {}, BH[tail[0]] * (0, 1, 1)
home = BH[tail[0]].copy()
for q in tail:
    d = BT[q] - BH[q]
    to = np.array((0, -math.hypot(d[0], d[1]), d[2]))
    R = np.array(Vector(d).rotation_difference(Vector(to)).to_matrix())
    w = W[:, NAMES.index(bone_of(q))][:, None]
    new += w * ((V - BH[q]) @ R.T + p - V)
    moved[q] = (p.copy(), p + to)
    p = p + to
V = new
for q, (a, b) in moved.items():
    BH[q], BT[q] = a, b

# All four soles on one level
sole = lambda n: (BH[n][1], np.percentile(V[W[:, NAMES.index(bone_of(n))] > .5][:, 2], 3))
(ya, za), (yb, zb) = sole("f_middle.01.R"), sole("r_middle.01.R")
level = lambda p: np.asarray(p) - np.stack([0 * np.asarray(p)[..., 1], 0 * np.asarray(p)[..., 1], zb + (za - zb) * (np.asarray(p)[..., 1] - yb) / (ya - yb)], -1)
print("SOLES", round(za, 4), round(zb, 4))
V, BH, BT = level(V), {k: level(v) for k, v in BH.items()}, {k: level(v) for k, v in BT.items()}
ground = 0.
feet = np.mean([BH[n][1] for n in BH if n.startswith(("f_middle.01", "r_middle.01"))])
place = lambda p: (np.asarray(p) - (0, feet, ground)) * SIZE
V, BH, BT = place(V), {k: place(v) for k, v in BH.items()}, {k: place(v) for k, v in BT.items()}

# ---- What the scanner did not see is white or black in its picture: the colour round about runs into it
me = bpy.data.meshes.new("scan")
me.from_pydata(V.tolist(), [], F.tolist())
bm = bmesh.new()
bm.from_mesh(me)
bm.verts.layers.int.new("i")
li = bm.verts.layers.int["i"]
for i, v in enumerate(bm.verts):
    v[li] = i
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6)
bm.verts.ensure_lookup_table()
bm.verts.index_update()
src = np.array([v[li] for v in bm.verts])
P, col, wt = np.array([v.co for v in bm.verts]), C[src], W[src]
E = np.array([[e.verts[0].index, e.verts[1].index] for e in bm.edges])
TRI = np.array([[v.index for v in f.verts] for f in bm.faces])
known = ~((col.min(1) > .50) & (np.ptp(col, 1) < .16)) & (col.max(1) > .035)
edge = np.zeros(len(P))
np.add.at(edge, E[:, 0], ~known[E[:, 1]])
np.add.at(edge, E[:, 1], ~known[E[:, 0]])
known &= edge == 0
print("SCAN", len(P), "points,", int((~known).sum()), "without a colour")


def spread(x, sure, rounds, own=0.):
    """Lets x run on over the skin into where it is not known."""
    x = x * sure[:, None]
    have = sure.astype(float)
    for _ in range(rounds):
        s, c = np.zeros_like(x), np.zeros(len(x))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(s, E[:, a], x[E[:, b]] * (have[E[:, b]] > 0)[:, None])
            np.add.at(c, E[:, a], have[E[:, b]] > 0)
        m = ~sure & (c > 0)
        x[m] = s[m] / c[m][:, None]
        have[m] = 1
    return x


col = spread(col, known, 260)
bm.free()

# Both halves were seen by the scanner, each with gaps of its own: together they make one good one
tree = KDTree(len(P))
for i, q in enumerate(P):
    tree.insert(q, i)
tree.balance()
FACE = BVHTree.FromPolygons(P.tolist(), TRI.tolist())
PAIR = [NAMES.index(n[:-2] + {"_l": "_r", "_r": "_l"}[n[-2:]]) if n[-2:] in ("_l", "_r") else i for i, n in enumerate(NAMES)]


def seen(q):
    """Colour and joints at a point, from this side and from the other."""
    c, w, s, g = np.zeros(3), np.zeros(len(NAMES)), 1e-9, 1e-9
    for side in (0, 1):
        for _, i, d in tree.find_n(q if not side else (-q[0], q[1], q[2]), 4):
            k = 1 / (d + .002)
            w += k * (wt[i] if not side else wt[i][PAIR])
            g += k
            k = k ** 3 * (1. if known[i] else 1e-3)
            c += k * col[i]
            s += k
    return c / s, w / g


# ---- One half, closed, smoothed where the scan is wavy, unwrapped and mirrored
me = bpy.data.meshes.new("half")
me.from_pydata(P.tolist(), [], TRI.tolist())
bm = bmesh.new()
bm.from_mesh(me)
bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .02], cuts=3, use_grid_fill=True)
bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(1, 0, 0), clear_inner=True, dist=1e-5)
for v in bm.verts:
    v.co.z = max(v.co.z, 0.)
trunk = [v for v in bm.verts if -.62 < v.co.y < .30 and v.co.z > .34]
for _ in range(25):
    bmesh.ops.smooth_vert(bm, verts=trunk, factor=.5, mirror_clip_x=True, clip_dist=1e-4, use_axis_x=True, use_axis_y=True, use_axis_z=True)
rough = [v for v in bm.verts if v not in set(trunk)]
for _ in range(3):
    bmesh.ops.smooth_vert(bm, verts=rough, factor=.5, mirror_clip_x=True, clip_dist=1e-4, use_axis_x=True, use_axis_y=True, use_axis_z=True)
bm.to_mesh(me)
bm.free()
print("HALF", len(me.vertices), "points")


def add(name, mesh):
    o = bpy.data.objects.new(name, mesh)
    S.collection.objects.link(o)
    return o


def apply(o, kind, **k):
    m = o.modifiers.new(kind, kind)
    for a, b in k.items():
        setattr(m, a, b)
    with bpy.context.temp_override(object=o, active_object=o, selected_editable_objects=[o]):
        bpy.ops.object.modifier_apply(modifier=m.name)


def points(m):
    a = np.zeros(len(m.vertices) * 3)
    m.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


dense = add("dense", me)
me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
fine = [seen(q) for q in points(me)]
low = add("hide", me.copy())
# The face keeps more points than the flanks
vg = low.vertex_groups.new(name="less")
for v in low.data.vertices:
    vg.add([v.index], float(1 - .80 * step(v.co.y, .30, .42) - .35 * (v.co.z < .10)), "REPLACE")
apply(low, "DECIMATE", ratio=FACES / 2 / len(me.polygons), vertex_group="less", vertex_group_factor=1.)
low.vertex_groups.clear()
bpy.context.view_layer.objects.active = low
bpy.ops.object.select_all(action="DESELECT")
low.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(72), island_margin=.006, area_weight=.2)
bpy.ops.object.mode_set(mode="OBJECT")
low.data.uv_layers[0].name = "map"

# ---- Eyes: where they sit, and dark lids round them
EYE = (BH["eye.L"] * (-1, 1, 1) + BH["eye.R"]) / 2
way = Vector((.62, .72, .18)).normalized()
hit, nor = FACE.ray_cast(Vector(EYE) + way * .15, -way)[:2]
EYE, LOOKS = np.array(hit), np.array((Vector(nor) + way * 1.4).normalized())
print("EYE", EYE.round(4), LOOKS.round(3))




D = points(me)
c = np.array([a for a, _ in fine])
r = np.linalg.norm(D - EYE, axis=1)
c *= (1 - .86 * step(r, .020, .0125))[:, None]
att = me.color_attributes.new("paint", "FLOAT_COLOR", "POINT")
att.data.foreach_set("color", np.c_[c, np.ones(len(c))].astype("f4").ravel())

# The fine half gives its colours and its wrinkles to the coarse one
mat = bpy.data.materials.new("bake")
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()
at_, em, out = nt.nodes.new("ShaderNodeVertexColor"), nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeOutputMaterial")
at_.layer_name = "paint"
nt.links.new(at_.outputs[0], em.inputs[0])
nt.links.new(em.outputs[0], out.inputs[0])
me.materials.append(mat)
goal = bpy.data.materials.new("hide")
goal.use_nodes = True
low.data.materials.append(goal)
tex = goal.node_tree.nodes.new("ShaderNodeTexImage")
goal.node_tree.nodes.active = tex
S.render.engine = "CYCLES"
S.cycles.samples = 1
S.render.bake.use_selected_to_active = True
S.render.bake.cage_extrusion = .012
S.render.bake.max_ray_distance = .03
S.render.bake.margin = 12
S.view_settings.view_transform = "Standard"
dense.select_set(True)
low.data.polygons.foreach_set("use_smooth", [True] * len(low.data.polygons))
for kind, name in (("EMIT", "dog_c"), ("NORMAL", "dog_n")):
    im = bpy.data.images.new(name, TEX, TEX, alpha=False, float_buffer=False)
    im.colorspace_settings.name = "Non-Color"
    tex.image = im
    bpy.ops.object.bake(type=kind)
    im.filepath_raw = str(OUT / (name + ".png"))
    im.file_format = "PNG"
    im.save()
    print("BAKED", name)
# In the alpha of the colours: how much light reaches a place, so that lips, lids and folds stay dark whatever the coat
im = bpy.data.images.new("shade", TEX, TEX, alpha=False, float_buffer=False)
im.colorspace_settings.name = "Non-Color"
tex.image = im
S.cycles.samples = 24
(S.world or bpy.data.worlds.new("w")).light_settings.distance = .05
bpy.ops.object.bake(type="AO")
shade = np.empty(TEX * TEX * 4, "f4")
im.pixels.foreach_get(shade)
im = bpy.data.images["dog_c"]
whole = np.empty(TEX * TEX * 4, "f4")
im.pixels.foreach_get(whole)
whole[3::4] = np.clip(shade[0::4], .02, 1)
done = bpy.data.images.new("dog_ca", TEX, TEX, alpha=True, float_buffer=False)
done.colorspace_settings.name = "Non-Color"
done.alpha_mode = "CHANNEL_PACKED"
done.pixels.foreach_set(whole)
done.filepath_raw = str(OUT / "dog_c.png")
done.file_format = "PNG"
done.save()
print("BAKED shade", float(shade[0::4].min()), float(np.median(shade[0::4])))
goal.node_tree.nodes.remove(tex)
bpy.data.objects.remove(dense)

apply(low, "MIRROR", use_axis=(True, False, False), use_clip=True, use_mirror_merge=True, merge_threshold=1e-4)
apply(low, "TRIANGULATE")
R = points(low.data)
norm = np.zeros(len(R) * 3)
low.data.vertices.foreach_get("normal", norm)
norm = norm.reshape(-1, 3)
G = np.array([seen(q)[1] for q in R])
best = np.argsort(-G, 1)[:, :4]
keep = np.zeros_like(G)
np.put_along_axis(keep, best, np.take_along_axis(G, best, 1), 1)
G = keep / keep.sum(1, keepdims=True)
part = lambda *names: sum(G[:, NAMES.index(n)] for n in names)
both = lambda n: part(n + "_l", n + "_r")

# ---- The coat: how long the hair is and which way it lies
head, jaw, ear = part("head"), part("jaw"), both("ear")
shank = np.clip(both("fore") + both("shin") + both("past") + both("hoof") + both("hock") + both("hpast") + both("hhoof") + .55 * both("gaskin"), 0, 1)
paw = np.clip(both("past") + both("hoof") + both("hpast") + both("hhoof"), 0, 1)
brush = part("tail_1", "tail_2", "tail_3", "tail_4")
ruff = part("neck_1", "neck_2", "neck_3")
tip = BH["nose.002"]
snout = step(R[:, 1], EYE[1] + .010, EYE[1] + .070) * np.clip(head + jaw, 0, 1)
long_ = .021 + .010 * ruff + .008 * step(R[:, 2], .42, .34) * (1 - shank) + .012 * brush
seat = both("thigh") * step(R[:, 1], np.percentile(R[both("thigh") > .5, 1], 30), R[both("thigh") > .5, 1].min())
long_ += .010 * seat
short_ = np.clip(head + jaw, 0, 1)
long_ = long_ * (1 - short_) + short_ * (.0085 - .0055 * snout + .008 * step(R[:, 1], EYE[1] - .05, EYE[1] - .11))
long_ = long_ * (1 - shank) + shank * .0075
long_ = long_ * (1 - paw) + paw * .0045
long_ = long_ * (1 - ear) + ear * .0045
nose = step(np.linalg.norm((R - tip) / (1.05, 1.0, 1.0), axis=1), .030, .021)
lids = step(np.linalg.norm(np.abs(R) * (1, 1, 1) - np.abs(EYE), axis=1), .020, .013)
long_ *= (1 - nose) * (1 - .9 * lids)
flow = np.tile((0., -1., -.30), (len(R), 1))
flow = flow * (1 - shank[:, None]) + shank[:, None] * np.array((0, -.15, -1.))
flow = flow * (1 - short_[:, None]) + short_[:, None] * np.array((0, -1., .25))
for i, q in enumerate(("tail_1", "tail_2", "tail_3", "tail_4")):
    d = BT[tail[i]] - BH[tail[i]]
    w = part(q)[:, None]
    flow = flow * (1 - w) + w * d / np.linalg.norm(d)
w = ear[:, None]
flow = flow * (1 - w) + w * np.array((0, -.3, 1.))
flow -= norm * (flow * norm).sum(1, keepdims=True)
flow /= np.linalg.norm(flow, axis=1, keepdims=True) + 1e-6
print("COAT", round(long_.max(), 4), "nose", int((nose > .5).sum()), "points")
colours = np.stack([np.clip(long_ / .05, 0, 1), np.clip(nose, 0, 1), ear, np.ones(len(R))], 1)

# ---- Our skeleton: the file's joints, the same on both sides, under names the game's gait knows
J = {}


def twin(n):
    q = n.split(".")
    a, b = ".".join([q[0], "L"] + q[1:]) if len(q) > 1 and n.startswith("ear") else n + ".L", None
    b = a.replace(".L", ".R")
    return a, b


def side(n, table):
    a, b = twin(n)
    return np.array(((table[b][0] - table[a][0]) / 2, (table[a][1] + table[b][1]) / 2, (table[a][2] + table[b][2]) / 2))


flat = lambda p: np.asarray(p) * (0, 1, 1)
hip = flat(BH["spine.005"])
J["root"] = (hip - (0, 0, .03), hip - (0, .1, .03), None)
J["pelvis"] = (hip, flat(BH["spine.004"]), "root")
J["loin"] = (hip, flat(BH["spine.007"]), "root")
J["chest"] = (flat(BH["spine.007"]), flat(BT["spine.008"]), "loin")
J["neck_1"] = (flat(BH["spine.009"]), flat(BH["spine.010"]), "chest")
J["neck_2"] = (flat(BH["spine.010"]), flat(BH["spine.011"]), "neck_1")
J["neck_3"] = (flat(BH["spine.011"]), flat(BT["spine.011"]), "neck_2")
J["head"] = (flat(BT["spine.011"]) - (0, .012, .035), flat(BH["nose.002"]), "neck_3")
J["jaw"] = (flat(BH["jaw"]), flat(BT["chin.001"]), "head")
for i, q in enumerate(tail):
    J["tail_%d" % (i + 1)] = (BH[q], BT[q], "tail_%d" % i if i else "pelvis")
for s, k in (("r", 1), ("l", -1)):
    m = lambda p: np.asarray(p) * (k, 1, 1)
    J["ear_" + s] = (m(side("ear", BH)), m(side("ear.002", BH)), "head")
    chain = [("blade", side("shoulder", BH)), ("arm", side("front_thigh", BH)), ("fore", side("front_shin", BH)), ("shin", side("front_foot", BH)), ("past", side("front_toe", BH)), ("hoof", side("f_middle.01", BH) * (0, 1, 1) + side("front_toe", BH) * (1, 0, 0)), (None, side("f_middle.03", BT))]
    up = "chest"
    for (a, p), (_, q) in zip(chain, chain[1:]):
        J[f"{a}_{s}"] = (m(p), m(q), up)
        up = f"{a}_{s}"
    chain = [("thigh", side("thigh", BH)), ("gaskin", side("shin", BH)), ("hock", side("foot", BH)), ("hpast", side("toe", BH)), ("hhoof", side("r_middle.01", BH) * (0, 1, 1) + side("toe", BH) * (1, 0, 0)), (None, side("r_middle.03", BT))]
    up = "pelvis"
    for (a, p), (_, q) in zip(chain, chain[1:]):
        J[f"{a}_{s}"] = (m(p), m(q), up)
        up = f"{a}_{s}"
arm = bpy.data.armatures.new("dog")
rig = add("dog", arm)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for q, (a, b, up) in J.items():
    e = arm.edit_bones.new(q)
    e.head, e.tail, e.roll = a, b, 0
    if up:
        e.parent = arm.edit_bones[up]
    print("BONE", q, np.round(a, 3), np.round(b, 3))
bpy.ops.object.mode_set(mode="OBJECT")


def dress(o, rest, C, shell, G):
    """Weights, colours, and where every point lay at rest."""
    m = o.data
    for q in list(m.color_attributes):
        m.color_attributes.remove(q)
    m.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.array(C, "f4").ravel())
    m.color_attributes.active_color = m.color_attributes[0]
    loop = np.zeros(len(m.loops), int)
    m.loops.foreach_get("vertex_index", loop)
    if not m.uv_layers:
        m.uv_layers.new(name="map")
    m.uv_layers.new(name="yz").data.foreach_set("uv", rest[loop][:, 1:].astype("f4").ravel())
    m.uv_layers.new(name="x").data.foreach_set("uv", np.stack([rest[loop][:, 0], shell[loop]], 1).astype("f4").ravel())
    m.uv_layers["map"].active = m.uv_layers["map"].active_render = True
    o.vertex_groups.clear()
    for k, q in enumerate(NAMES):
        g = o.vertex_groups.new(name=q)
        for i in np.nonzero(G[:, k] > .004)[0]:
            g.add([int(i)], float(G[i, k]), "REPLACE")


# ---- The hairs: the hide over and over, each time a little further out. Every third layer apart, for a dog further off
tri = np.array([list(p.vertices) for p in low.data.polygons])
hairy = tri[(long_[tri] > .0012).all(1)]
loops = np.zeros((len(tri) * 3, 2))
low.data.uv_layers["map"].data.foreach_get("uv", (flat_uv := np.zeros(len(tri) * 6)))
corner = flat_uv.reshape(-1, 3, 2)[(long_[tri] > .0012).all(1)]


def coat(name, layers):
    P, F, U, sh = [], [], [], []
    for n in layers:
        s = n / LAYERS
        lie = norm * (1 - .42 * s) + flow * (1.05 * s) + (0, 0, -.12 * s)
        lie /= np.linalg.norm(lie, axis=1, keepdims=True)
        P.append(R + lie * (long_ * s)[:, None])
        F.append(hairy + len(R) * len(F))
        U.append(corner)
        sh.append(np.full(len(R), s))
    P, F = np.concatenate(P), np.concatenate(F)
    P[:, 2] = np.maximum(P[:, 2], .001)
    m = bpy.data.meshes.new(name)
    m.from_pydata(P.tolist(), [], F.tolist())
    m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
    m.uv_layers.new(name="map").data.foreach_set("uv", np.concatenate(U).ravel())
    o = add(name, m)
    k = len(layers)
    dress(o, np.tile(R, (k, 1)), np.tile(colours, (k, 1)), np.concatenate(sh), np.tile(G, (k, 1)))
    m.normals_split_custom_set_from_vertices(np.tile(norm, (k, 1)).tolist())
    m.materials.append(bpy.data.materials.new("hair"))
    print("COAT", name, len(m.polygons), "faces")
    return o


few = [n for n in range(1, LAYERS + 1) if n % 3 == 0]
fur = [coat("fur_far", few), coat("fur_near", [n for n in range(1, LAYERS + 1) if n not in few])]
dress(low, R, colours, np.zeros(len(R)), G)

# ---- The eyes: the front of a ball between the lids
V_, F_, L_ = [], [], []
GAZE = LOOKS * .55 + np.array((.10, .60, .02))
GAZE /= np.linalg.norm(GAZE)
for s in (1, -1):
    n = LOOKS * (s, 1, 1)
    a = np.array((0, .80, -.42)) - n * (np.array((0, .80, -.42)) @ n)
    a /= np.linalg.norm(a)
    b = np.cross(n, a)
    k = len(V_)
    for i in range(10):
        t = i / 9 * 1.25
        for j in range(20):
            g = j / 20 * math.tau
            d = n * math.cos(t) * .0112 + a * math.sin(t) * math.cos(g) * .0122 + b * math.sin(t) * math.sin(g) * .0084
            V_.append(EYE * (s, 1, 1) - n * .0080 + d)
            # How far from where he looks: more forward than the eye itself stands
            L_.append(math.acos(min(d @ (GAZE * (s, 1, 1)) / np.linalg.norm(d), 1.)) / math.pi)
    for i in range(9):
        for j in range(20):
            q = (k + i * 20 + j, k + i * 20 + (j + 1) % 20, k + (i + 1) * 20 + (j + 1) % 20, k + (i + 1) * 20 + j)
            F_.append(q if s < 0 else q[::-1])
m = bpy.data.meshes.new("eyes")
m.from_pydata([tuple(q) for q in V_], [], F_)
m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
eyes = add("eyes", m)
bm = bmesh.new()
bm.from_mesh(m)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
if sum(f.normal.dot(Vector(LOOKS * (math.copysign(1, f.calc_center_median().x), 1, 1))) for f in bm.faces) < 0:
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
bm.to_mesh(m)
bm.free()
g = np.zeros((len(V_), len(NAMES)))
g[:, NAMES.index("head")] = 1
dress(eyes, np.array(V_), np.tile((0, 0, 0, 1.), (len(V_), 1)), np.array(L_), g)
m.materials.append(bpy.data.materials.new("eyes"))

half = Matrix.Rotation(math.pi, 4, "Z")
for o in (low, *fur, eyes):
    o.data.transform(half)
    o.parent = rig
    o.modifiers.new("Armature", "ARMATURE").object = rig
arm.transform(half)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action="DESELECT")
for o in (rig, low, *fur, eyes):
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT / "dog.glb"), use_selection=True, export_animations=False, export_materials="EXPORT", export_apply=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print("BUILT", len(low.data.polygons), "faces", R.min(0).round(3), R.max(0).round(3), round((OUT / "dog.glb").stat().st_size / 1e6, 2), "MB")

if LOOK:
    im = bpy.data.images.load(str(OUT / "dog_c.png"))
    nt = goal.node_tree
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = im
    nt.links.new(t.outputs[0], next(q for q in nt.nodes if q.type == "BSDF_PRINCIPLED").inputs[0])
    for o in fur:
        o.hide_render = True
    e = eyes.data.materials[0]
    e.use_nodes = True
    q = e.node_tree.nodes["Principled BSDF"]
    q.inputs[0].default_value, q.inputs["Roughness"].default_value = (.03, .015, .008, 1), .05
    S.render.engine = "BLENDER_EEVEE_NEXT"
    S.eevee.taa_render_samples = 8
    S.world = bpy.data.worlds.new("w")
    S.world.use_nodes = True
    S.world.node_tree.nodes["Background"].inputs[0].default_value = (.6, .63, .68, 1)
    sun = add("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 2.5, (.8, .2, .6)
    cam = add("cam", bpy.data.cameras.new("cam"))
    cam.data.type, S.camera = "ORTHO", cam
    S.render.resolution_x, S.render.resolution_y = 640, 480
    look = Path(skel.TOOLS) / "dog1" / "look"
    f = np.array((0, -EYE[1] - .03, EYE[2] - .02))
    for name, at, d, z in (("side", (0, 0, .38), (1, 0, .1), 1.5), ("front", (0, 0, .4), (.5, -1, .2), 1.3), ("back", (0, 0, .4), (-.6, 1, .4), 1.4), ("face", f, (.35, -1, .1), .34), ("cheek", f, (1, -.25, .1), .34), ("under", (0, 0, .3), (.4, -.2, -1), 1.4)):
        at, d = Vector(at), Vector(d).normalized()
        cam.data.ortho_scale, cam.location = z, at + d * 3
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        S.render.filepath = str(look / f"d_{name}.png")
        bpy.ops.render.render(write_still=True)
