"""What Matthias can buy and wear over his tunic: each piece is cut from the tunic's own shape, so that it fits him in every move.

blender -b -P tools/blender/armor.py -- [look]     "look" also renders pictures into .tools/armor
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.geometry import intersect_point_line
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).parent))
import skel

PEOPLE = skel.GAME / "assets" / "people"
ARM = ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb")


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(PEOPLE / "matthias.gltf"), merge_vertices=True)
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
tunic = next(o for o in bpy.data.objects if o.type == "MESH" and any("tunic" in m.name for m in o.data.materials))
names = [g.name for g in tunic.vertex_groups]
bones = {b.name: rig.matrix_world @ b.head_local for b in rig.data.bones}
inv = tunic.matrix_world
co = np.array([inv @ v.co for v in tunic.data.vertices])
W = [{names[g.group]: g.weight for g in v.groups} for v in tunic.data.vertices]
arm = np.array([sum(w for n, w in q.items() if n.startswith(ARM)) for q in W])
fore = np.array([sum(w for n, w in q.items() if n.startswith(ARM[1:])) for q in W])
colour = tunic.data.color_attributes[0] if tunic.data.color_attributes else None
tint = np.ones((len(co), 4))
if colour:
    if colour.domain == "POINT":
        tint = np.array([c.color[:] for c in colour.data])
    else:
        for l in tunic.data.loops:
            tint[l.vertex_index] = colour.data[l.index].color[:]
under = BVHTree.FromPolygons([Vector(c) for c in co], [tuple(p.vertices) for p in tunic.data.polygons])
made = []


def material(name, color, rough, metal):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = (*color, 1), rough, metal
    return m


def along(p, side):
    """How far down the forearm a point is (0 elbow, 1 wrist), and how far round."""
    a, b = bones["lowerarm_" + side], bones["hand_" + side]
    d = b - a
    q = Vector(p) - a
    t = q.dot(d) / d.length_squared
    r = q - d * t
    x = d.normalized().cross(Vector((0, 0, 1))).normalized()
    return t, math.atan2(r.dot(x), r.dot(x.cross(d.normalized()))), d.length


def on_arm(p, side):
    q = "l" if side > 0 else "r"
    j = [bones[f"{b}_{q}"] for b in ("upperarm", "lowerarm", "hand")]
    return any((intersect_point_line(p, a, b)[0] - p).length < .12 and -.1 < intersect_point_line(p, a, b)[1] < 1.6 for a, b in zip(j, j[1:]))


def limb(bone, end, t):
    """A cut straight across both arms: one plane for each side."""
    out = []
    for q, s in (("l", 1), ("r", -1)):
        a, b = bones[f"{bone}_{q}"], bones[f"{end}_{q}"]
        out.append((a.lerp(b, t), (b - a).normalized(), s))
    return out


def shell(name, mat, keep, gap, thick, soft=12, rigid=None, shape=None, rim=0.0, cuts=()):
    """Takes the chosen part of the tunic, trims it along planes (a point, the way that falls off, the side or 0), irons it,
    lifts it clear of the tunic and gives it thickness."""
    ok = keep
    bm = bmesh.new()
    vs = {}
    for p in tunic.data.polygons:
        if all(ok[i] for i in p.vertices):
            for i in p.vertices:
                if i not in vs:
                    vs[i] = bm.verts.new(co[i])
            try:
                bm.faces.new([vs[i] for i in p.vertices])
            except ValueError:
                pass
    for at, way, side in cuts:
        fs = [f for f in bm.faces if side == 0 or on_arm(f.calc_center_median(), side)]
        geo = {v for f in fs for v in f.verts} | {e for f in fs for e in f.edges} | set(fs)
        bmesh.ops.bisect_plane(bm, geom=list(geo), plane_co=at, plane_no=way, clear_outer=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    # Crumbs that hang on by a corner
    bm.faces.ensure_lookup_table()
    left, groups = set(bm.faces), []
    while left:
        todo, g = [left.pop()], []
        while todo:
            f = todo.pop()
            g.append(f)
            for e in f.edges:
                for h in e.link_faces:
                    if h in left:
                        left.remove(h)
                        todo.append(h)
        groups.append(g)
    big = max(map(len, groups))
    bmesh.ops.delete(bm, geom=[f for g in groups if len(g) < big * .3 for f in g], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum((f.calc_center_median() - Vector((f.calc_center_median().x * .5, -.03, f.calc_center_median().z))).dot(f.normal) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=1, use_grid_fill=True)
    edge = {v for v in bm.verts if v.is_boundary}
    for step in range(4):
        for _ in range(soft // 4):
            new = {v: v.co.lerp(sum((e.other_vert(v).co for e in v.link_edges if v not in edge or e.is_boundary), Vector()) / max(sum(1 for e in v.link_edges if v not in edge or e.is_boundary), 1), .5) for v in bm.verts}
            for v, c in new.items():
                v.co = c
        bm.normal_update()
        for v in bm.verts:
            for _ in range(2):
                hit = under.ray_cast(v.co + v.normal * .10, -v.normal, .16)
                if hit[0] is not None and (v.co - hit[0]).dot(v.normal) < gap:
                    v.co += v.normal * (gap - (v.co - hit[0]).dot(v.normal))
    if shape:
        for v in bm.verts:
            v.co = shape(v.co.copy())
        bm.normal_update()
    if rim:
        for v in edge:
            v.co += v.normal * rim
        bm.normal_update()
    # The inside, and the edge between the two
    out = list(bm.faces)
    twin = {v: bm.verts.new(v.co - v.normal * thick) for v in list(bm.verts)}
    for f in out:
        bm.faces.new([twin[v] for v in reversed(f.verts)])
    for e in [e for e in bm.edges if len(e.link_faces) == 1 and e.verts[0] in twin and e.verts[1] in twin]:
        a, b = e.verts
        if e.link_loops[0].vert is a:
            a, b = b, a
        bm.faces.new((a, b, twin[b], twin[a]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return dress(name, me, mat, rigid)


def dress(name, me, mat, rigid=None):
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    kd = [None] * len(me.vertices)
    for v in me.vertices:
        p, _, i, _ = under.find_nearest(v.co)
        vi = min(tunic.data.polygons[i].vertices, key=lambda k: (Vector(co[k]) - v.co).length)
        kd[v.index] = vi
        q = rigid(v.co) if rigid else W[vi]
        for n, w in q.items():
            if w > .01:
                (o.vertex_groups.get(n) or o.vertex_groups.new(name=n)).add([v.index], w, "REPLACE")
    # Laid out in metres: round the body, or round the arm
    me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.array([tint[i] for i in kd], "f4").ravel())
    for layer in ("UVMap", "metric"):
        me.uv_layers.new(name=layer)
    uv, uv2 = me.uv_layers["UVMap"], me.uv_layers["metric"]
    for p in me.polygons:
        c = p.center
        side = "l" if c.x > 0 else "r"
        on = arm[kd[p.vertices[0]]] > .5
        q = []
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            if on:
                t, a, L = along(v, side)
                q.append([a * .055, t * L])
            else:
                q.append([math.atan2(v.x, -(v.y + .03)) * .165, v.z])
        r = .055 if on else .165
        for k in q:
            if k[0] - q[0][0] > math.pi * r:
                k[0] -= math.tau * r
            elif k[0] - q[0][0] < -math.pi * r:
                k[0] += math.tau * r
        for li, k in zip(p.loop_indices, q):
            uv.data[li].uv = (k[0] * 4, k[1] * 4)
            uv2.data[li].uv = k
    o.parent = rig
    o.modifiers.new("Armature", "ARMATURE").object = rig
    made.append(o)
    return o


def studs(name, mat, points, r, rigid=None, flat=.5):
    """Rivets and clasps: (place, outward) on the outside of a piece."""
    bm = bmesh.new()
    for p, n in points:
        q = Vector(n).to_track_quat("Z", "Y").to_matrix().to_4x4()
        q.translation = Vector(p)
        tmp = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=r)["verts"]
        for v in tmp:
            v.co.z *= flat
            v.co = q @ v.co
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return dress(name, me, mat, rigid)


def outside(o, p, d):
    """Where a line from the middle of the body leaves a piece."""
    t = BVHTree.FromPolygons([v.co for v in o.data.vertices], [tuple(q.vertices) for q in o.data.polygons])
    d = Vector(d).normalized()
    h = t.ray_cast(Vector(p) + d * .6, -d, .8)
    return (h[0], h[1]) if h[0] is not None else None


def belt(piece, coat, z, high=.044):
    """A belt drawn tight over a coat, with a brass buckle in front."""
    t = BVHTree.FromPolygons([v.co for v in coat.data.vertices], [tuple(q.vertices) for q in coat.data.polygons])
    n, prof = 72, [(-.5, .000), (-.46, .006), (.46, .006), (.5, .000)]
    r = []
    for i in range(n):
        d = Vector((math.sin(i / n * math.tau), -math.cos(i / n * math.tau), 0))
        r.append(max((h[0] - Vector((0, -.03, h[0].z))).length for h in (t.ray_cast(Vector((0, -.03, z + q)) + d * .5, -d, .5) for q in (-.02, 0, .02)) if h[0]))
    for _ in range(4):
        r = [max(r[i], (r[i - 1] + r[(i + 1) % n]) / 2) for i in range(n)]
    vs = [(math.sin(i / n * math.tau) * (r[i] + o_), -math.cos(i / n * math.tau) * (r[i] + o_) - .03, z + h * high) for i in range(n) for h, o_ in prof]
    k = len(prof)
    me = bpy.data.meshes.new(piece + "_belt")
    me.from_pydata(vs, [], [(i * k + j, (i + 1) % n * k + j, (i + 1) % n * k + j + 1, i * k + j + 1) for i in range(n) for j in range(k - 1)])
    dress(piece + "_belt", me, STRAP)["piece"] = piece
    # The buckle: a square ring and its tongue
    y, w, bm = -.03 - r[0] - .009, .031, bmesh.new()
    for a, b in (((-w, -w), (w, -w)), ((w, -w), (w, w)), ((w, w), (-w, w)), ((-w, w), (-w, -w)), ((-w, 0), (w, 0))):
        m, l = Vector(((a[0] + b[0]) / 2, y, z + (a[1] + b[1]) / 2)), Vector((b[0] - a[0], 0, b[1] - a[1]))
        q = l.to_track_quat("Z", "Y").to_matrix().to_4x4()
        q.translation = m
        bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=.0036, radius2=.0036, depth=l.length + .006, matrix=q)
    me = bpy.data.meshes.new(piece + "_buckle")
    bm.to_mesh(me)
    bm.free()
    dress(piece + "_buckle", me, BRASS)["piece"] = piece


QUILT, BUFF = material("cloth_quilt", (.30, .27, .21), .9, 0), material("cloth_leather_buff", (.36, .23, .11), .7, 0)
STRAP, STEEL, BRASS = material("cloth_leather_strap", (.10, .06, .035), .6, 0), material("plate_steel", (.55, .56, .58), .35, 1), material("plate_brass", (.55, .36, .14), .4, 1)
X, Y, Z = co.T
rib = Y + .03
hem = Z.min()

# ---- A quilted jack: to the middle of the thigh, sleeves to above the elbow
DOWN = Vector((0, 0, -1))
o = shell("jack", QUILT, fore < .9, .010, .007, 16, cuts=[((0, 0, hem + .030), DOWN, 0)] + limb("upperarm", "lowerarm", .66))
o["piece"] = "jack"
belt("jack", o, 1.02)

# ---- A buff coat: thick ox hide, no sleeves, clasped down the front
o = shell("buff", BUFF, arm < .8, .011, .006, 20, cuts=[((0, 0, hem + .022), DOWN, 0)] + limb("upperarm", "lowerarm", .16))
o["piece"] = "buff"
belt("buff", o, 1.02)
row = [outside(o, (0, -.03, z), (0, -1, 0)) for z in np.linspace(1.085, 1.42, 8)]
s = studs("buff_clasps", BRASS, [(p + n * .001, n) for h in row if h for p, n in [h]], .0085)
s["piece"] = "buff"


# ---- A breastplate with its back, a short skirt of steel, and two straps
def hard(v):
    k = float(smooth(1.03, 1.17, v.z))
    return {"spine_03": k, "spine_01": 1 - k}


def ridge(v):
    front = float(smooth(.02, -.10, v.y))
    up = float(smooth(1.02, 1.14, v.z) * smooth(1.46, 1.32, v.z))
    v.y -= front * up * max(0.0, 1 - abs(v.x) / .13) * .022
    low = float(smooth(1.075, 1.01, v.z))
    c = Vector((0, -.03, v.z))
    return c + (v - c) * (1 + .13 * low)


trim = [((0, 0, 1.012), DOWN, 0), ((0, 0, 1.462), -DOWN, 0)] + [((s * .175, 0, 1.30), Vector((s, 0, .30)).normalized(), 0) for s in (1, -1)]
o = shell("plate", STEEL, (arm < .9) & (Z > .9), .014, .003, 40, hard, ridge, .004, trim)
o["piece"] = "plate"
rivets = []
for x in (-.12, -.06, .06, .12):
    for d in (-1, 1):
        h = outside(o, (x, -.03, 1.075), (x * 2, d, 0))
        if h:
            rivets.append((h[0], h[1]))
s = studs("plate_rivets", BRASS, rivets, .006, hard)
s["piece"] = "plate"

# ---- Forearms: laced leather, or steel
fa = np.array([along(c, "l" if c[0] > 0 else "r")[0] if f > .5 else -1 for c, f in zip(co, fore)])
for name, mat, lo, hi, gap, th, so in (("bracers", STRAP, .20, .93, .006, .004, 20), ("vambraces", STEEL, .12, .95, .009, .003, 40)):
    ends = limb("lowerarm", "hand", hi) + [(a, -n, q) for a, n, q in limb("lowerarm", "hand", lo)]
    o = shell(name, mat, (fa > lo - .3) & (fa < hi + .3), gap, th, so, lambda v: {"lowerarm_" + ("l" if v.x > 0 else "r"): 1.0}, None, .002 if mat is STEEL else 0, ends)
    o["piece"] = name


def under_it(piece, gone):
    """The tunic without what the piece hides, or it would come through in a deep bend."""
    o = tunic.copy()
    o.data = tunic.data.copy()
    o.name = piece + "_under"
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.clear()
    o.data.materials.append(material("under", (.1, .1, .1), .9, 0))
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(gone[v.index] for v in f.verts)], context="FACES")
    bm.to_mesh(o.data)
    bm.free()
    o["piece"] = piece
    made.append(o)


down = np.array([intersect_point_line(Vector(c), bones["upperarm_" + ("l" if c[0] > 0 else "r")], bones["lowerarm_" + ("l" if c[0] > 0 else "r")])[1] for c in co])
under_it("jack", (Z < 1.44) & ((arm < .5) | (down < .50)))
under_it("buff", (Z < 1.44) & (arm < .10))
under_it("plate", (Z > 1.055) & (Z < 1.38) & (arm < .10) & (np.abs(X) < .165))

for o in made:
    print("ARMOR", o.name, len(o.data.polygons), [tuple(round(f(v.co[i] for v in o.data.vertices), 2) for f in (min, max)) for i in range(3)])

if "look" in sys.argv:
    out = skel.TOOLS / "armor"
    out.mkdir(exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x, sc.render.resolution_y = 420, 640
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.35, .38, .42, 1)
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    sun.data.energy, sun.rotation_euler = 3, (.9, .2, -.5)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    cam.data.lens = 60
    for q in (sun, cam):
        sc.collection.objects.link(q)
    sc.camera = cam
    for q in bpy.data.objects:
        if q.name.startswith("Icosphere") or q.type == "MESH" and "mantle" in q.name and "bare" in sys.argv:
            q.hide_render = True
    for piece in sorted({o["piece"] for o in made}):
        for q in made:
            q.hide_render = q["piece"] != piece
        tunic.hide_render = any(q["piece"] == piece and q.name.endswith("_under") for q in made)
        for i, a in enumerate((-.35, 1.4, 2.8)):
            cam.location = (math.sin(a) * 2.6, -math.cos(a) * 2.6 - .05, 1.25)
            cam.rotation_euler = (Vector((0, -.05, 1.12)) - cam.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = str(out / f"{piece}_{i}.png")
            bpy.ops.render.render(write_still=True)

for o in list(bpy.data.objects):
    if o is not rig and o not in made:
        bpy.data.objects.remove(o, do_unlink=True)
for piece in sorted({o["piece"] for o in made}):
    bpy.ops.object.select_all(action="DESELECT")
    for q in [rig] + [o for o in made if o["piece"] == piece]:
        q.hide_render = False
        q.select_set(True)
    f = PEOPLE / f"wear_{piece}.gltf"
    bpy.ops.export_scene.gltf(filepath=str(f), use_selection=True, export_animations=False, export_yup=True, export_def_bones=False, export_format="GLTF_SEPARATE", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print("WEAR", f.name, (f.with_suffix(".bin").stat().st_size) // 1024, "KB")
