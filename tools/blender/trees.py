"""Fir trees: boughs photographed from the scanned saplings, arranged on trunks, with a flat far version.

blender -b -P tools/blender/trees.py
"""
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
import skel

SRC, OUT = skel.TOOLS / "src", skel.GAME / "assets" / "trees"
OUT.mkdir(parents=True, exist_ok=True)
S = 1024


def scene():
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    p = bpy.context.preferences.addons["cycles"].preferences
    p.compute_device_type = "OPTIX"
    p.get_devices()
    for d in p.devices:
        d.use = True
    s.cycles.device = "GPU"
    s.cycles.samples = 24
    s.cycles.use_denoising = False
    s.render.film_transparent = True
    s.view_settings.view_transform = "Standard"
    s.world = bpy.data.worlds.new("w")
    return s


def shoot(objs, center, right, up, w, h, res, path):
    """Orthographic colour + alpha and normal pictures of some objects."""
    s = bpy.context.scene
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = max(w, h)
    cam.clip_end = 200
    c = bpy.data.objects.new("c", cam)
    s.collection.objects.link(c)
    fwd = Vector(right).cross(Vector(up))
    m = Matrix((Vector(right), Vector(up), fwd)).transposed().to_4x4()
    m.translation = Vector(center) + fwd * 60
    c.matrix_world = m
    s.camera = c
    s.render.resolution_x, s.render.resolution_y = res
    keep = {}
    out = []
    for kind in ("c", "n"):
        for mat in bpy.data.materials:
            if not mat.use_nodes:
                continue
            t = mat.node_tree
            b = next((n for n in t.nodes if n.type == "BSDF_PRINCIPLED"), None)
            o = next((n for n in t.nodes if n.type == "OUTPUT_MATERIAL"), None)
            if not b or not o:
                continue
            for n in [n for n in t.nodes if n.name.startswith("shoot")]:
                t.nodes.remove(n)
            e, tr, mx = t.nodes.new("ShaderNodeEmission"), t.nodes.new("ShaderNodeBsdfTransparent"), t.nodes.new("ShaderNodeMixShader")
            e.name, tr.name, mx.name = "shoot1", "shoot2", "shoot3"
            col, al = b.inputs["Base Color"], b.inputs["Alpha"]
            if kind == "c":
                if col.links:
                    t.links.new(col.links[0].from_socket, e.inputs[0])
                else:
                    e.inputs[0].default_value = col.default_value
            else:
                g, v, a = t.nodes.new("ShaderNodeNewGeometry"), t.nodes.new("ShaderNodeVectorTransform"), t.nodes.new("ShaderNodeVectorMath")
                g.name, v.name, a.name = "shoot4", "shoot5", "shoot6"
                v.vector_type, v.convert_from, v.convert_to = "NORMAL", "WORLD", "CAMERA"
                a.operation = "MULTIPLY_ADD"
                a.inputs[1].default_value, a.inputs[2].default_value = (.5, .5, -.5), (.5, .5, .5)
                t.links.new(g.outputs["Normal"], v.inputs[0])
                t.links.new(v.outputs[0], a.inputs[0])
                t.links.new(a.outputs[0], e.inputs[0])
            if al.links:
                t.links.new(al.links[0].from_socket, mx.inputs[0])
            else:
                mx.inputs[0].default_value = 1
            t.links.new(tr.outputs[0], mx.inputs[1])
            t.links.new(e.outputs[0], mx.inputs[2])
            t.links.new(mx.outputs[0], o.inputs[0])
        s.view_settings.view_transform = "Standard" if kind == "c" else "Raw"
        f = str(skel.TOOLS / "tmp" / f"{path}_{kind}.png")
        s.render.filepath = f
        s.render.image_settings.color_mode = "RGBA"
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(f, check_existing=False)
        a = np.empty(res[0] * res[1] * 4, "f4")
        im.pixels.foreach_get(a)
        out.append(a.reshape(res[1], res[0], 4))
        bpy.data.images.remove(im)
    bpy.data.objects.remove(c)
    return out


def bleed(a):
    """Push colour out under the transparent pixels, so mipmaps don't go dark at the edges."""
    c, w = a[..., :3] * a[..., 3:], a[..., 3:].copy()
    fc, fw = c.copy(), w.copy()
    acc, wacc = c.copy(), w.copy()
    for k in range(7):
        r = 2 ** k
        for ax in (0, 1):
            fc = (fc + np.roll(fc, r, ax) + np.roll(fc, -r, ax)) / 3
            fw = (fw + np.roll(fw, r, ax) + np.roll(fw, -r, ax)) / 3
        acc += fc * 10.0 ** -(k + 1)
        wacc += fw * 10.0 ** -(k + 1)
    a = a.copy()
    a[..., :3] = np.where(a[..., 3:] > .9, a[..., :3], acc / np.maximum(wacc, 1e-9))
    return np.clip(a, 0, 1)


def save(a, name, alpha):
    im = bpy.data.images.new(name, a.shape[1], a.shape[0], alpha=alpha)
    im.pixels.foreach_set(a.astype("f4").ravel())
    im.file_format = "PNG" if alpha else "JPEG"
    im.filepath_raw = str(OUT / (name + (".png" if alpha else ".jpg")))
    im.save()


def bounds(objs):
    c = np.array([o.matrix_world @ Vector(v) for o in objs for v in o.bound_box])
    return c.min(0), c.max(0)


bpy.ops.wm.read_homefile(use_empty=True)
s = scene()
bpy.ops.import_scene.gltf(filepath=str(next((SRC / "models" / "fir_sapling").glob("*.gltf"))))
objs = [o for o in bpy.data.objects if o.type == "MESH"]
print("TREE saplings", [(o.name, [round(x, 2) for x in o.dimensions], len(o.data.polygons)) for o in objs])
objs.sort(key=lambda o: -o.dimensions.z)
sheet_c, sheet_n = np.zeros((S, S, 4), "f4"), np.zeros((S, S, 4), "f4")
sheet_n[..., :3] = (.5, .5, 1)
# four boughs side by side, stems at the bottom
for k in range(4):
    o = objs[k % len(objs)]
    for q in objs:
        q.hide_render = q is not o
    lo, hi = bounds([o])
    a = k * 1.35
    r = (math.cos(a), math.sin(a), 0)
    H = hi[2] - lo[2]
    W = H / 4 * 1.75
    c, n = shoot([o], (*((lo + hi) / 2),), r, (0, 0, 1), W, H, (S // 4, S), "bough")
    # two more views laid behind make the bough as dense as a grown tree's
    for q in (1.1, 2.3):
        c2, n2 = shoot([o], (*((lo + hi) / 2),), (math.cos(a + q), math.sin(a + q), 0), (0, 0, 1), W, H, (S // 4, S), "bough")
        f = c[..., 3:]
        c = np.dstack([np.where(f > .4, c[..., :3], c2[..., :3] * .82), np.maximum(f, c2[..., 3:])])
        n = np.dstack([np.where(f > .4, n[..., :3], n2[..., :3]), np.maximum(f, n2[..., 3:])])
    sheet_c[:, k * S // 4:(k + 1) * S // 4], sheet_n[:, k * S // 4:(k + 1) * S // 4] = c, n
save(bleed(sheet_c), "bough_c", True)
nn = sheet_n.copy()
nn[..., :3] = np.where(nn[..., 3:] > .3, nn[..., :3], (.5, .5, 1))
nn[..., 3] = 1
save(nn, "bough_n", False)


def build(name, seed, height, spread, whorls, per, bare):
    rng = np.random.default_rng(seed)
    V, F, UV, M, N, C = [], [], [], [], [], []
    seg = 9
    rad = height * .0135
    lean = rng.normal(0, .012, 2)
    axis = lambda t: np.array([lean[0] * height * t * t, lean[1] * height * t * t, height * t])
    for i in range(9):
        t = i / 8
        r = rad * (1 - t) ** .8 + .015 + (rad * .7 * max(0, 1 - t * 14) if i == 0 else 0)
        for k in range(seg + 1):
            a = k / seg * math.tau
            V.append(axis(t) + np.array([math.cos(a) * r, math.sin(a) * r, 0]))
            UV.append((k / seg * 2, height * t / 1.6))
            N.append((math.cos(a), math.sin(a), 0))
            C.append(1)
    for i in range(8):
        for k in range(seg):
            q = i * (seg + 1) + k
            F.append((q, q + 1, q + seg + 2, q + seg + 1))
            M.append(0)
    turn = 0
    for w in range(whorls):
        t = bare + (1 - bare) * (w / whorls) ** .92
        L = spread * (1 - t) ** .78 * (1 if t > bare + .08 else .72) + .35
        turn += rng.uniform(.4, .9)
        for b in range(per if t < .85 else max(3, per - 2)):
            a = turn + b / per * math.tau + rng.normal(0, .16)
            l = L * rng.uniform(.78, 1.15)
            out = np.array([math.cos(a), math.sin(a), 0])
            side0 = np.array([-out[1], out[0], 0])
            rise = .10 + .75 * t ** 2 + rng.normal(0, .05)
            droop = (.42 - .35 * t) * rng.uniform(.8, 1.25)
            o = axis(min(.995, t + rng.uniform(-.012, .012)))
            u0 = rng.integers(4) / 4
            wide = l * rng.uniform(.36, .46)
            pts = []
            for j in range(4):
                s_ = j / 3
                pts.append(o + out * l * s_ * (1 - .08 * s_) + np.array([0, 0, 1]) * l * (rise * s_ - droop * s_ * s_ * 1.5))
            for roll in ((0.0, 1.0), (1.15, .75)) if t < .9 else ((0.4, 1.0),):
                base = len(V)
                sd = side0 * math.cos(roll[0]) + np.array([0, 0, 1]) * math.sin(roll[0])
                for j in range(4):
                    for q in (-1, 1):
                        V.append(pts[j] + sd * q * wide * .5 * roll[1] - np.array([0, 0, 1]) * abs(q) * wide * .10 * (1 - roll[0]))
                        UV.append((u0 + (.005 if q < 0 else .245), .01 + j / 3 * .98))
                        d = pts[j] - axis(t) + np.array([0, 0, .55 * l])
                        N.append(tuple(d / np.linalg.norm(d)))
                        C.append(.35 + .65 * j / 3)
                for j in range(3):
                    F.append((base + 2 * j, base + 2 * j + 1, base + 2 * j + 3, base + 2 * j + 2))
                    M.append(1)
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in V], [], F)
    uv = me.uv_layers.new(name="UVMap")
    uv.data.foreach_set("uv", np.array([UV[i] for f in F for i in f], "f4").ravel())
    ca = me.color_attributes.new("Col", "BYTE_COLOR", "POINT")
    ca.data.foreach_set("color", np.array([(c, c, c, 1) for c in C], "f4").ravel())
    me.materials.append(BARK)
    me.materials.append(BOUGH)
    me.polygons.foreach_set("material_index", M)
    me.polygons.foreach_set("use_smooth", [True] * len(F))
    me.normals_split_custom_set_from_vertices(N)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    print("TREE", name, sum(len(f) - 2 for f in F))
    return ob


def mat(name, color, normal, alpha):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
    n = t.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(str(color))
    t.links.new(n.outputs[0], b.inputs["Base Color"])
    if alpha:
        t.links.new(n.outputs[1], b.inputs["Alpha"])
    return m


for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
BOUGH = mat("bough", OUT / "bough_c.png", None, True)
BARK = mat("bark", next((SRC / "materials" / "Bark007").glob("*_Color.jpg")), None, False)
KINDS = {"fir_a": (1, 17, 3.3, 30, 7, .07), "fir_b": (2, 21, 3.0, 36, 7, .16), "fir_c": (3, 11, 2.7, 22, 7, .03), "fir_d": (4, 5, 1.7, 13, 6, .02)}
far_c, far_n = np.zeros((S, S, 4), "f4"), np.zeros((S, S, 4), "f4")
near, low = {}, {}
for i, (k, (seed, h, sp, wh, per, bare)) in enumerate(KINDS.items()):
    near[k] = build(k, seed, h, sp, wh, per, bare)
    low[k] = build(k + "_mid", seed + 10, h, sp * 1.12, max(8, wh // 2), 5, bare)
for i, k in enumerate(KINDS):
    for o in bpy.data.objects:
        o.hide_render = o is not near[k]
    h = KINDS[k][1]
    c, n = shoot([near[k]], (0, 0, h / 2), (1, 0, 0), (0, 0, 1), h * .5, h * 1.0, (S // 2, S), "far_" + k)
    c, n = [x[:, ::2] * .5 + x[:, 1::2] * .5 for x in (c, n)]
    far_c[:, i * S // 4:(i + 1) * S // 4], far_n[:, i * S // 4:(i + 1) * S // 4] = c, n
save(bleed(far_c), "far_c", True)
far_n[..., :3] = np.where(far_n[..., 3:] > .3, far_n[..., :3], (.5, .5, 1))
far_n[..., 3] = 1
save(far_n, "far_n", False)
FAR = mat("far", OUT / "far_c.png", None, True)
for i, k in enumerate(KINDS):
    h, V, F, UV, N = KINDS[k][1], [], [], [], []
    for a in (0, math.pi / 3, math.pi * 2 / 3):
        d = np.array([math.cos(a), math.sin(a), 0]) * h * .25
        b = len(V)
        V += [-d, d, d + (0, 0, h), -d + (0, 0, h)]
        UV += [(i / 4, 0), ((i + 1) / 4, 0), ((i + 1) / 4, 1), (i / 4, 1)]
        F.append((b, b + 1, b + 2, b + 3))
        for v in V[b:]:
            q = np.array(v) * (1, 1, 0) + (0, 0, h * .12)
            N.append(tuple(q / np.linalg.norm(q)))
    me = bpy.data.meshes.new(k + "_far")
    me.from_pydata([tuple(v) for v in V], [], F)
    uv = me.uv_layers.new(name="UVMap")
    uv.data.foreach_set("uv", np.array([UV[q] for f in F for q in f], "f4").ravel())
    me.materials.append(FAR)
    me.normals_split_custom_set_from_vertices(N)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(k + "_far", me))
for m in bpy.data.materials:
    m.node_tree.nodes.clear()
bpy.ops.export_scene.gltf(filepath=str(OUT / "trees.glb"), export_animations=False, export_vertex_color="ACTIVE", export_materials="EXPORT", use_visible=False)
print("TREE done", (OUT / "trees.glb").stat().st_size)
