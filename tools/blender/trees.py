"""Fir trees rebuilt from scans: every bough of the scanned tree keeps its place, length and droop, but is drawn as curved cards
that carry a photograph of one of eight scanned boughs. A light middle version and a flat far one follow from it.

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
S = 2048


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
    s.cycles.transparent_max_bounces = 128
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


A = 4096
SLOTS = 8


def islands(F, n):
    lab = np.arange(n)
    E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]]])
    while True:
        m = np.minimum(lab[E[:, 0]], lab[E[:, 1]])
        new = lab.copy()
        np.minimum.at(new, E[:, 0], m)
        np.minimum.at(new, E[:, 1], m)
        new = new[new]
        if (new == lab).all():
            return lab
        lab = new


def read(o):
    """Vertices (weld by place), triangles, material of each, uv of each corner; the stem stands on the origin."""
    me = o.data
    V = np.empty(len(me.vertices) * 3, "f4")
    me.vertices.foreach_get("co", V)
    M = np.array(o.matrix_world)
    V = V.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    me.calc_loop_triangles()
    n = len(me.loop_triangles)
    T, L, mi = np.empty(n * 3, "i4"), np.empty(n * 3, "i4"), np.empty(n, "i4")
    me.loop_triangles.foreach_get("vertices", T)
    me.loop_triangles.foreach_get("loops", L)
    me.loop_triangles.foreach_get("material_index", mi)
    return V, T.reshape(-1, 3), L.reshape(-1, 3), mi


def boughs(V, T):
    """The limbs that leave the stem: each a line of points from the stem outwards."""
    K = np.round(V * 1e4).astype("i8")
    _, first, inv = np.unique(K, axis=0, return_index=True, return_inverse=True)
    W, F = V[first], inv.reshape(-1)[T]
    lab = islands(F, len(W))
    out, twigs = [], []
    for u in np.unique(lab[F[:, 0]]):
        p = W[np.unique(F[lab[F[:, 0]] == u])]
        r = np.hypot(p[:, 0], p[:, 1])
        if np.ptp(p[:, 2]) > 3 or len(p) < 6:
            continue
        base, tip = p[r.argmin()], p[r.argmax()]
        d = tip - base
        l = np.linalg.norm(d)
        t = (p - base) @ d / max(l * l, 1e-6)
        line = np.array([p[np.abs(t - q).argsort()[:4]].mean(0) for q in np.linspace(0, 1, 6)])
        line[0], line[-1] = base, tip
        (out if r.min() < .42 and l > .35 else twigs).append(line)
    return out, twigs


def part(o, V, T, L, mi, keep, name):
    """A new object from some of the triangles, with uv and materials."""
    f = T[keep]
    u, inv = np.unique(f, return_inverse=True)
    me = bpy.data.meshes.new(name)
    me.from_pydata(V[u].tolist(), [], inv.reshape(-1, 3).tolist())
    uv = np.empty(len(o.data.loops) * 2, "f4")
    o.data.uv_layers[0].data.foreach_get("uv", uv)
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.reshape(-1, 2)[L[keep].ravel()].ravel())
    for m in o.data.materials:
        me.materials.append(plain(m))
    me.polygons.foreach_set("material_index", mi[keep])
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    q = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(q)
    return q


def plain(m):
    """The scan's materials multiply in vertex colours these pieces do not carry: only the picture is wanted."""
    n = m.node_tree.nodes
    pic = next((q for q in n if q.type == "TEX_IMAGE" and q.image and "diff" in q.image.name), None)
    b = next(q for q in n if q.type == "BSDF_PRINCIPLED")
    if pic:
        m.node_tree.links.new(pic.outputs[0], b.inputs["Base Color"])
    for l in list(b.inputs["Alpha"].links):
        m.node_tree.links.remove(l)
    return m


def frame(line):
    """Along the bough, across it, and up through it."""
    x = line[-1] - line[0]
    x = x / np.linalg.norm(x)
    y = np.cross((0, 0, 1), x)
    y /= np.linalg.norm(y)
    return x, y, np.cross(x, y)


bpy.ops.wm.read_homefile(use_empty=True)
s = scene()
s.cycles.samples = 48
TREES = {}
for model in ("fir_tree_01", "fir_sapling_medium"):
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(SRC / "models" / model / f"{model}.gltf"))
    for o in [o for o in bpy.data.objects if o not in old and o.type == "MESH"]:
        o.hide_render = True
        V, T, L, mi = read(o)
        names = [m.name for m in o.data.materials]
        stem = [i for i, n in enumerate(names) if "trunk" in n]
        limb = next(i for i, n in enumerate(names) if n.endswith("bark") or n.endswith("branches"))
        low = V[T[np.isin(mi, stem or [limb])]].reshape(-1, 3)
        foot = low[low[:, 2] < .5]
        V = V - np.array([foot[:, 0].mean(), foot[:, 1].mean(), 0], "f4")
        lines, twigs = boughs(V, T[mi == limb])
        TREES[o.name[:-5]] = dict(o=o, V=V, T=T, L=L, mi=mi, names=names, stem=stem, limb=limb, lines=lines, twigs=twigs)
        print("TREE scan", o.name, "boughs", len(lines), "side limbs", len(twigs), "height", V[:, 2].max())

# Eight boughs, long and short, photographed from above
sheet_c, sheet_n = np.zeros((A, A, 4), "f4"), np.zeros((A, A, 4), "f4")
CARD = []
W_, H_ = A // 4, A // 2
picks = [("fir_tree_01_a", q) for q in (.97, .9, .8, .55, .35)] + [("fir_tree_01_b", .9), ("fir_tree_01_b", .5), ("fir_sapling_medium_a", .6)]
for k, (name, q) in enumerate(picks):
    t = TREES[name]
    size = lambda l: np.linalg.norm(l[-1] - l[0])
    order = sorted(range(len(t["lines"])), key=lambda i: size(t["lines"][i]))
    me_ = order[int(q * (len(order) - 1))]
    line = t["lines"][me_]
    x, y, z = frame(line)
    ln = size(line)
    # its share of the needles: those nearer to it than to any other bough
    c = t["V"][t["T"]].mean(1)
    rel = c - line[0]
    u, v, w = rel @ x, rel @ y, rel @ z
    near = np.where((u > -.05) & (u < ln + .7) & (np.abs(v) < .3 + ln * .5) & (np.abs(w) < .55) & ~np.isin(t["mi"], t["stem"]))[0]
    best, who = np.full(len(near), 9., "f4"), np.zeros(len(near), int)
    for i, l in enumerate(t["lines"]):
        if np.linalg.norm(l.mean(0) - line.mean(0)) > 2.5:
            continue
        a, b = l[0], l[-1]
        h_ = np.clip((c[near] - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1.0)
        d = np.linalg.norm(c[near] - (a + h_[:, None] * (b - a)), axis=1)
        m = d < best
        best[m], who[m] = d[m], i
    keep = near[who == me_]
    ob = part(t["o"], t["V"], t["T"], t["L"], t["mi"], keep, f"bough{k}")
    cc = c[keep] - line[0]
    full, half = np.percentile(cc @ x, 99.7) + .04, np.percentile(np.abs(cc @ y), 99.5) + .04
    mid = line[0] + x * full / 2
    half = full / 4
    col, nor = shoot([ob], mid, y, x, half * 2, full, (W_, H_), "bough")
    ob.hide_render = True
    CARD.append((full / ln, half / ln))
    r, q_ = k // 4, k % 4
    sheet_c[r * H_:(r + 1) * H_, q_ * W_:(q_ + 1) * W_], sheet_n[r * H_:(r + 1) * H_, q_ * W_:(q_ + 1) * W_] = col, nor
    print("BOUGH", k, name, "length", round(ln, 2), "card", round(full, 2), round(half * 2, 2), "cover", round(float((col[..., 3] > .4).mean()), 2))
save(bleed(sheet_c), "bough_c", True)
nn = sheet_n.copy()
nn[..., :3] = np.where(nn[..., 3:] > .3, nn[..., :3], (.5, .5, 1))
nn[..., 3] = 1
save(nn, "bough_n", False)


def build(name, src, height, detail, seed, more, skirt):
    """detail 2: near; 1: middle distance. more: how many times each scanned bough is repeated round the stem; skirt: how low they reach."""
    rng = np.random.default_rng(seed)
    t = TREES[src]
    scale = height / t["V"][:, 2].max()
    V, F, UV, M, N, C = [], [], [], [], [], []

    # The stem: rings fitted to the scan
    stem = t["V"][t["T"][np.isin(t["mi"], t["stem"] or [t["limb"]])]].reshape(-1, 3)
    if not t["stem"]:
        stem = stem[np.hypot(stem[:, 0], stem[:, 1]) < .28]
    top = stem[:, 2].max()
    seg, rings = (14, 22) if detail == 2 else (7, 9)
    mids = []
    chest = stem[np.abs(stem[:, 2] - 1.3) < .3]
    most = 1.45 * float(np.median(np.hypot(chest[:, 0] - np.median(chest[:, 0]), chest[:, 1] - np.median(chest[:, 1])))) if len(chest) > 5 else .2
    for i in range(rings):
        z = top * (i / (rings - 1)) ** 1.35
        p = stem[np.abs(stem[:, 2] - z) < max(.12, top * .02)]
        c = np.median(p[:, :2], 0) if len(p) > 5 else mids[-1][:2]
        ang = np.arctan2(p[:, 1] - c[1], p[:, 0] - c[0]) if len(p) else np.zeros(0)
        dist = np.hypot(p[:, 0] - c[0], p[:, 1] - c[1]) if len(p) else np.zeros(0)
        mids.append((*c, z))
        base = float(np.median(dist)) if len(p) > 5 else .02
        for k in range(seg + 1):
            a = k / seg * math.tau
            near = np.abs((ang - a + math.pi) % math.tau - math.pi) < .5
            r = float(np.median(dist[near])) if near.sum() > 3 else base
            r = min(r, base * 1.6, most)
            V.append(((c[0] + math.cos(a) * r) * scale, (c[1] + math.sin(a) * r) * scale, (z - (.25 if i == 0 else 0)) * scale))
            UV.append((k / seg * 2, z * scale / 1.6))
            N.append((math.cos(a), math.sin(a), 0))
            C.append(1)
    for i in range(rings - 1):
        for k in range(seg):
            q = i * (seg + 1) + k
            F.append((q, q + 1, q + seg + 2, q + seg + 1))
            M.append(0)

    grow = np.random.default_rng(seed + 50)
    lines = []
    low_, high_ = (f(l[0][2] for l in t["lines"]) / top for f in (min, max))
    for k in range(more):
        for l in t["lines"]:
            a = 2.4 * k + (grow.normal(0, .25) if k else 0)
            r = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
            q = l @ r.T * (1 if k == 0 else grow.uniform(.82, 1.08))
            h_ = l[0][2] / top
            # spread the crown down the stem, so the forest closes at eye level
            z_ = (skirt + (h_ - low_) * (.965 - skirt) / (high_ - low_)) * top + (grow.normal(0, .12) if k else 0)
            q[:, 2] += min(z_, top * .985) - q[0, 2]
            # keep the outline of a fir: longer below, short at the tip
            want = (.10 + .90 * (1 - z_ / top) ** .85) * height / scale * .20
            have = np.linalg.norm(l[-1] - l[0])
            q = q[0] + (q - q[0]) * np.clip(.55 * want / have + .45, .5, 1.7)
            lines.append(q)
    # the leader: the upright shoot at the very top
    for lean in (.02, .5, -.45):
        a = np.array([mids[-1][0], mids[-1][1], top * .93])
        lines.append(np.array([a + np.array([lean * .2, abs(lean) * .1, 1]) * q * top * .085 for q in np.linspace(0, 1, 6)]))
    size = [np.linalg.norm(l[-1] - l[0]) for l in lines]
    for i, line in enumerate(lines):
        ln = size[i]
        if detail == 1 and (ln < .6 and i % 2 or i % 3 == 2):
            continue
        x, y, z = frame(line)
        slot = int(rng.choice([0, 0, 1, 4, 2, 7]) if ln > .9 else rng.choice([0, 1, 7, 4, 4]))
        fx, fy = CARD[slot]
        full, half = ln * fx, ln * fy
        half = max(half, .24)
        u0, v0 = slot % 4 / 4, slot // 4 / 2
        flip = rng.random() < .5
        height_here = line[0][2] / top
        n_ = 5 if detail == 2 else 3
        # flat across, and two leaning ones that give it body
        for roll, wide in (((0, 1.0), (.75, .72), (-.75, .72)) if detail == 2 else ((.35, 1.15), (-.5, .9))):
            base = len(V)
            sd = y * math.cos(roll) + z * math.sin(roll)
            up_ = z * math.cos(roll) - y * math.sin(roll)
            for j in range(n_):
                s_ = j / (n_ - 1)
                q = s_ * (fx) * 5
                k0 = min(int(q), 4)
                p = line[k0] + (line[k0 + 1] - line[k0]) * (q - k0) if q < 5 else line[-1] + x * (s_ * full - ln)
                # snow bends the ends down
                p = p - np.array([0, 0, 1]) * .16 * ln * s_ * s_
                for e in (-1, 0, 1) if detail == 2 else (-1, 1):
                    V.append(tuple((p + sd * e * half * wide - up_ * abs(e) * half * .34) * scale))
                    e_ = -e if flip else e
                    UV.append((u0 + (.5 + e_ * .496) / 4, v0 + (.004 + s_ * .992) / 2))
                    d = (p - np.array([mids[0][0], mids[0][1], line[0][2] - .5 * ln])) + up_ * .35 * ln + sd * e * half * .6
                    N.append(tuple(d / np.linalg.norm(d)))
                    C.append(.35 + .65 * s_)
            w = 3 if detail == 2 else 2
            for j in range(n_ - 1):
                for e in range(w - 1):
                    q = base + j * w + e
                    F.append((q, q + 1, q + w + 1, q + w))
                    M.append(1)
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, v)) for v in V], [], F)
    uv = me.uv_layers.new(name="UVMap")
    uv.data.foreach_set("uv", np.array([UV[i] for f in F for i in f], "f4").ravel())
    ca = me.color_attributes.new("Col", "BYTE_COLOR", "POINT")
    ca.data.foreach_set("color", np.array([(c, c, c, 1) for c in C], "f4").ravel())
    me.materials.append(BARK)
    me.materials.append(BOUGH)
    me.polygons.foreach_set("material_index", M)
    me.polygons.foreach_set("use_smooth", [True] * len(F))
    me.normals_split_custom_set_from_vertices([tuple(map(float, n)) for n in N])
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    print("TREE", name, "triangles", sum(len(f) - 2 for f in F), "boughs", len(lines))
    return ob


def mat(name, color, normal, alpha):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
    n = t.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(str(color))
    t.links.new(n.outputs[0], b.inputs["Base Color"])
    if name == "bark":
        # the game tints its bark dark; so must the photograph for the far trees
        k = t.nodes.new("ShaderNodeVectorMath")
        k.operation, k.inputs[1].default_value = "MULTIPLY", (.30, .25, .21)
        t.links.new(n.outputs[0], k.inputs[0])
        t.links.new(k.outputs[0], b.inputs["Base Color"])
    if alpha:
        t.links.new(n.outputs[1], b.inputs["Alpha"])
    return m


for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
BOUGH = mat("bough", OUT / "bough_c.png", None, True)
BARK = mat("bark", next((SRC / "materials" / "Bark007").glob("*_Color.jpg")), None, False)
# scan, height, repeats, lowest boughs, width of the far picture
KINDS = {"fir_a": ("fir_tree_01_a", 19, 2, .10, .5), "fir_b": ("fir_tree_01_b", 22, 4, .20, .5), "fir_c": ("fir_sapling_medium_a", 11.5, 3, .05, .6), "fir_d": ("fir_sapling_medium_c", 5, 4, .04, .7)}
far_c, far_n = np.zeros((S, S, 4), "f4"), np.zeros((S, S, 4), "f4")
near, low = {}, {}
for i, (k, (src, h, more, skirt, _)) in enumerate(KINDS.items()):
    near[k] = build(k, src, h, 2, i, more, skirt)
    low[k] = build(k + "_mid", src, h, 1, i, more, skirt)
for i, k in enumerate(KINDS):
    for o in bpy.data.objects:
        o.hide_render = o is not near[k]
    h, wide = KINDS[k][1], KINDS[k][4]
    px = int(S * wide)
    c, n = shoot([near[k]], (0, 0, h / 2), (1, 0, 0), (0, 0, 1), h * wide, h, (px, S), "far_" + k)
    # squeezed into its quarter of the sheet; the quad stretches it out again
    at_ = np.linspace(0, px, S // 4 + 1).astype(int)
    c, n = [np.stack([x[:, a:b].mean(1) for a, b in zip(at_, at_[1:])], 1) for x in (c, n)]
    far_c[:, i * S // 4:(i + 1) * S // 4], far_n[:, i * S // 4:(i + 1) * S // 4] = c, n
save(bleed(far_c), "far_c", True)
far_n[..., :3] = np.where(far_n[..., 3:] > .3, far_n[..., :3], (.5, .5, 1))
far_n[..., 3] = 1
save(far_n, "far_n", False)
FAR = mat("far", OUT / "far_c.png", None, True)
for i, k in enumerate(KINDS):
    h, wide, V, F, UV, N = KINDS[k][1], KINDS[k][4], [], [], [], []
    for a in (0, math.pi / 3, math.pi * 2 / 3):
        d = np.array([math.cos(a), math.sin(a), 0]) * h * wide * .5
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
