"""The forest: Norway spruce, and bare oak, beech and birch, grown branch by branch.

First every kind of twig is modelled needle by needle and bud by bud and photographed into one sheet; then the trees are grown,
real wood down to finger thickness and photographed twigs beyond. A light middle version and a flat far one follow from each.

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

UP = np.array([0, 0, 1.0])


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def turn(v, axis, a):
    axis = unit(axis)
    return v * math.cos(a) + np.cross(axis, v) * math.sin(a) + axis * (axis @ v) * (1 - math.cos(a))


class Shape:
    """Triangles in the making."""

    def __init__(self):
        self.V, self.F, self.UV, self.M, self.N, self.C = [], [], [], [], [], []

    def tube(self, line, radii, seg, m=0, shade=1.0, lobes=0.0, wrap=1.0, sock=False):
        """A limb along a line of points."""
        line = np.asarray(line, float)
        d = np.gradient(line, axis=0)
        s = unit(np.cross(d[0], (.31, .87, .12)))
        along = 0.0
        base = len(self.V)
        for i, (p, r) in enumerate(zip(line, radii)):
            t = unit(d[i])
            s = unit(s - t * (s @ t))
            q = np.cross(t, s)
            along += np.linalg.norm(line[i] - line[i - 1]) if i else 0
            for k in range(seg + 1):
                a = k / seg * math.tau
                n = s * math.cos(a) + q * math.sin(a)
                flare = 1 + lobes * math.exp(-along / .35) * (.75 + .5 * math.sin(a * 5 + 1) * math.sin(a * 2 + .4))
                self.V.append(p + n * r * flare)
                self.N.append(n)
                self.UV.append((k / seg * wrap, along / 1.5))
                self.C.append(shade)
        w = seg + 1
        for i in range(len(line) - 1):
            for k in range(seg):
                a = base + i * w + k
                self.F.append((a, a + 1, a + w + 1, a + w))
                self.M.append(m)

    def card(self, p, along, side, length, slot, out, c0, c1, bend=0.0, rows=2, m=1, flip=False):
        """A photographed twig: root in the middle of the lower edge, tip at the top."""
        size = SPAN[slot]
        x, y = unit(along), unit(side - unit(along) * (side @ unit(along)))
        z = np.cross(y, x)
        if z[2] < 0:
            z = -z
        base = len(self.V)
        u0, v0 = slot % 4 / 4, slot // 4 / 4
        for j in range(rows + 1):
            s = j / rows
            q = p + x * length * s - UP * bend * length * s * s
            for e in (-1, 1):
                self.V.append(q + y * e * length * .5 * size)
                self.UV.append((u0 + (.5 + (-e if flip else e) * .49) / 4, v0 + (.005 + .99 * s) / 4))
                self.N.append(unit(out * .7 + z * .8 + y * e * .25))
                self.C.append(c0 + (c1 - c0) * s)
        for j in range(rows):
            a = base + j * 2
            self.F.append((a, a + 1, a + 3, a + 2))
            self.M.append(m)

    def mesh(self, name, mats):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(map(float, v)) for v in self.V], [], self.F)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([self.UV[i] for f in self.F for i in f], "f4").ravel())
        me.color_attributes.new("Col", "BYTE_COLOR", "POINT").data.foreach_set("color", np.array([(c, c, c, 1) for c in self.C], "f4").ravel())
        for q in mats:
            me.materials.append(q)
        me.polygons.foreach_set("material_index", self.M)
        me.polygons.foreach_set("use_smooth", [True] * len(self.F))
        me.normals_split_custom_set_from_vertices([tuple(map(float, n)) for n in self.N])
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        return o


# ---- Twigs, needle by needle ----

def flat_mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
    n = t.nodes.new("ShaderNodeVertexColor")
    n.layer_name = "Col"
    t.links.new(n.outputs[0], b.inputs["Base Color"])
    return m


class Twig:
    def __init__(self):
        self.V, self.F, self.C = [], [], []

    def stick(self, line, r0, r1, color, seg=5):
        line = np.asarray(line, float)
        d = np.gradient(line, axis=0)
        s = unit(np.cross(d[0], (.3, .2, .9)))
        b = len(self.V)
        for i, p in enumerate(line):
            t = unit(d[i])
            s = unit(s - t * (s @ t))
            q = np.cross(t, s)
            r = r0 + (r1 - r0) * i / (len(line) - 1)
            for k in range(seg):
                a = k / seg * math.tau
                self.V.append(p + (s * math.cos(a) + q * math.sin(a)) * r)
                self.C.append(color)
        for i in range(len(line) - 1):
            for k in range(seg):
                self.F.append((b + i * seg + k, b + i * seg + (k + 1) % seg, b + (i + 1) * seg + (k + 1) % seg, b + (i + 1) * seg + k))

    def needle(self, p, d, n, l, w, c):
        s = unit(np.cross(d, n))
        b = len(self.V)
        self.V += [p - s * w * .5, p + s * w * .5, p + d * l * .6 + s * w * .5 + n * w * .3, p + d * l, p + d * l * .6 - s * w * .5 + n * w * .3]
        self.C += [c * .7, c * .7, c, c * 1.25, c]
        self.F.append((b, b + 1, b + 2, b + 3, b + 4))

    def leaf(self, p, d, n, l, w, c):
        """A dead leaf, curled along its middle."""
        s = unit(np.cross(d, n))
        b = len(self.V)
        for t in np.linspace(0, 1, 6):
            ww = w * math.sin(math.pi * min(t * .92 + .05, 1)) ** .8
            q = p + d * l * t + n * l * .22 * math.sin(t * 3)
            for e in (-1, 0, 1):
                self.V.append(q + s * e * ww * .5 + n * abs(e) * ww * .28)
                self.C.append(c * (.72 if e == 0 else 1.0) * (.85 + .3 * t))
        for j in range(5):
            for e in range(2):
                a = b + j * 3 + e
                self.F.append((a, a + 1, a + 4, a + 3))

    def object(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(map(float, v)) for v in self.V], [], self.F)
        me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.array([(*np.clip(c, 0, 1), 1) for c in self.C], "f4").ravel())
        me.materials.append(TWIG)
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        return o


def shoot_line(p, d, l, n, rng, wander, pull=(0, 0, 0)):
    out = [np.array(p, float)]
    d = unit(np.array(d, float))
    for i in range(n):
        d = unit(d + rng.normal(0, wander, 3) * (1, 1, .5) + np.array(pull))
        out.append(out[-1] + d * l / n)
    return np.array(out)


def spruce(rng, bare):
    """A flat spray 1 long: a stem, side shoots in pairs, all of it set with needles."""
    t = Twig()
    wood = np.array([.16, .095, .055])
    main = shoot_line((0, 0, 0), (rng.normal(0, .05), 1, 0), .92, 14, rng, .035)
    t.stick(main, .0085, .0028, wood)
    shoots = [(main, 1.0)]
    # Few long side shoots with air between them: packed close they melt into a paddle as soon as one steps back
    for i in range(1, 13, 2):
        k = i / 13
        for e in (-1, 1):
            if rng.random() < .06:
                continue
            l = (.50 * (1 - k) ** .7 + .08) * rng.uniform(.62, 1.12)
            q = shoot_line(main[i + (e > 0)], (e * rng.uniform(.8, 1.15), rng.uniform(.55, .95), rng.normal(0, .16)), l, 8, rng, .06, (0, .06, 0))
            t.stick(q, .0045, .0018, wood * 1.1, 4)
            shoots.append((q, .95))
            if l > .16:
                for j, f in ((2, 1), (3, -1), (5, 1), (6, -1)):
                    r = shoot_line(q[j], unit(q[j + 1] - q[j]) + np.array([f * .75, .55, rng.normal(0, .2)]), l * rng.uniform(.26, .42), 5, rng, .06)
                    t.stick(r, .003, .0015, wood * 1.2, 4)
                    shoots.append((r, .85))
    if bare:
        return t
    for line, s in shoots:
        for m, (a, b) in enumerate(zip(line, line[1:])):
            d, l = unit(b - a), np.linalg.norm(b - a)
            young = 1 + .55 * (m / (len(line) - 1)) ** 2
            for i in range(int(l * 2300)):
                n = unit(turn(unit(np.cross(d, (0, 0, 1))), d, rng.random() * math.tau))
                g = rng.uniform(.65, 1.3) * young
                c = np.array([.043, .066, .038]) * g + np.array([.02, .018, 0]) * (rng.random() < .15)
                t.needle(a + d * l * rng.random(), unit(d * rng.uniform(.75, 1.2) + n + np.array([0, 0, .15])), n, .025 * s * rng.uniform(.7, 1.25), .0042, c)
    return t


def bare_twig(rng, wood, fork, leaves=0, zig=.10):
    """A winter twig 1 long: forks, knuckles and buds, and on some the brown leaves that never fell."""
    t = Twig()
    wood = np.array(wood)

    def grow(p, d, l, r, deep):
        n = max(4, int(l * 20))
        q = shoot_line(p, d, l, n, rng, zig, (0, .035, 0))
        t.stick(q, max(r, .0042), max(r * .5, .0030), wood * rng.uniform(.8, 1.2), 5)
        for i in range(1, n):
            if deep < 3 and rng.random() < fork:
                e = 1 if (i + deep) % 2 else -1
                grow(q[i], unit(q[i] - q[i - 1]) + np.array([e * rng.uniform(.5, 1.0), 0, rng.normal(0, .35)]), l * (1 - i / n * .6) * rng.uniform(.38, .62), r * .55, deep + 1)
            elif rng.random() < .5:
                s = np.array([rng.choice([-1, 1]) * .8, .8, rng.normal(0, .3)])
                t.stick([q[i], q[i] + unit(s) * .010, q[i] + unit(s) * .020], .0032, .0008, np.array([.24, .13, .07]), 4)
            if leaves and rng.random() < leaves:
                a = unit(np.array([rng.choice([-1, 1]) * rng.uniform(.5, 1), rng.uniform(-.2, .9), rng.normal(0, .5)]))
                t.leaf(q[i], a, unit(np.cross(a, (rng.normal(0, .4), .2, 0)) + (0, 0, 1e-3)), rng.uniform(.06, .10), rng.uniform(.035, .055), np.array([.185, .115, .066]) * rng.uniform(.6, 1.35))
    grow((0, 0, 0), (rng.normal(0, .08), 1, 0), .9, .0125, 0)
    return t


bpy.ops.wm.read_homefile(use_empty=True)
s = scene()
s.cycles.samples = 64
TWIG = flat_mat("twig")
A = 4096
Q = A // 4
SPAN = [1.0] * 16
if "keep" not in sys.argv:  # -- keep: use the sheet of twigs that is there
    sheet_c, sheet_n = np.zeros((A, A, 4), "f4"), np.zeros((A, A, 4), "f4")
    OAK, BEECH, BIRCH = (.085, .065, .048), (.13, .115, .10), (.075, .045, .035)
    KIND = [("spruce", 0)] * 5 + [("spruce", 1)] + [("oak", 0)] * 2 + [("beech", 0)] * 2 + [("leaf", 0)] * 3 + [("birch", 0)] * 3
    rng = np.random.default_rng(7)
    for k, (kind, bare) in enumerate(KIND):
        if kind == "spruce":
            t = spruce(rng, bare)
        else:
            t = bare_twig(rng, dict(oak=OAK, beech=BEECH, leaf=BEECH, birch=BIRCH)[kind], dict(oak=.62, beech=.62, leaf=.55, birch=.70)[kind], .55 if kind == "leaf" else 0, dict(oak=.20, beech=.08, leaf=.08, birch=.07)[kind])
        o = t.object(f"twig{k}")
        c, n = shoot([o], (0, .5, 0), (1, 0, 0), (0, 1, 0), 1, 1, (Q, Q), "twig")
        o.hide_render = True
        # B of the normal picture says how high snow would lie: most in the thick of the twig, in clumps
        a = c[..., 3]
        thick = a.copy()
        for r in (3, 7, 13):
            for ax in (0, 1):
                thick = (thick + np.roll(thick, r, ax) + np.roll(thick, -r, ax)) / 3
        g = rng.normal(0, 1, (Q // 16 + 2, Q // 16 + 2))
        yy, xx = np.mgrid[0:Q, 0:Q] / 16
        iy, ix, fy, fx = yy.astype(int), xx.astype(int), yy % 1, xx % 1
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        noise = (g[iy, ix] * (1 - fx) + g[iy, ix + 1] * fx) * (1 - fy) + (g[iy + 1, ix] * (1 - fx) + g[iy + 1, ix + 1] * fx) * fy
        n[..., 2] = np.where(a > .2, np.clip(thick / max(np.percentile(thick[a > .3], 90), .01) * .62 + noise * .16 + (n[..., 2] - .5) * .25, 0, 1), 0)
        v, u = k // 4, k % 4
        sheet_c[v * Q:(v + 1) * Q, u * Q:(u + 1) * Q], sheet_n[v * Q:(v + 1) * Q, u * Q:(u + 1) * Q] = c, n
        print("TWIG", k, kind, "cover", round(float((a > .4).mean()), 3), "faces", len(t.F))
    save(bleed(sheet_c), "bough_c", True)
    sheet_n[..., :2] = np.where(sheet_n[..., 3:] > .3, sheet_n[..., :2], .5)
    sheet_n[..., 3] = 1
    save(sheet_n, "bough_n", False)


# ---- Trees ----

def stem_line(h, rng, lean, wander, n):
    p, d = np.array([0, 0, -.25]), unit(np.array([rng.normal(0, lean), rng.normal(0, lean), 1]))
    out = [p]
    for i in range(n):
        d = unit(d + rng.normal(0, wander, 3) + UP * .06)
        out.append(out[-1] + d * (h + .25) / n)
    return np.array(out)


def at_height(line, k):
    k = np.clip(k, 0, 1) * (len(line) - 1)
    i = min(int(k), len(line) - 2)
    return line[i] + (line[i + 1] - line[i]) * (k - i)


def conifer(name, h, near, seed, skirt, wide, dense):
    rng = np.random.default_rng(seed)
    g = Shape()
    r0 = h * .0115 + .04
    stem = stem_line(h, rng, .012, .008, 16)
    g.tube(stem, [r0 * (1 - .97 * (i / 16) ** 1.05) for i in range(17)], 12 if near else 6, lobes=.75, wrap=2)
    z, k = skirt * h, 0
    limbs = 0
    while z < h * .985:
        t = z / h
        reach = (h * wide * (1 - t) ** 1.06 + .09) * rng.uniform(.82, 1.12)
        small = min(1, .40 + reach / 1.3) # towards the top everything gets finer, down to the leader
        # a dead lower storey: bare sticks under the living crown
        n = rng.integers(5, 7) if near else 5
        for i in range(n):
            a = k * 1.1 + i / n * math.tau + rng.normal(0, .18)
            out = np.array([math.cos(a), math.sin(a), 0])
            l = reach * rng.uniform(.68, 1.14)
            rise = .42 * t ** 1.5 - .30 * (1 - t) + rng.normal(0, .07)
            p = at_height(stem, (z + rng.normal(0, .06) + .25) / (h + .25))
            line, d = [p], unit(out + UP * (rise + .12))
            m = 6 if near else 4
            for j in range(m):
                q = (j + .5) / m
                d = unit(d + UP * (-.17 * (1 - t) if q < .55 else .20) + rng.normal(0, .03, 3))
                line.append(line[-1] + d * l / m)
            line = np.array(line)
            limbs += 1
            if near or l > .9:
                g.tube(line, np.linspace(.010 + l * .0105, .004, m + 1), 4 if near else 3, shade=.6)
            step = (.17 if near else .36) / dense
            big = 1.0 if near else 1.55
            s = .10 + .10 * rng.random()
            e = 1
            while s < 1:
                e = -e
                p = at_height(line, s)
                f = unit(at_height(line, min(s + .1, 1)) - at_height(line, max(s - .1, 0)))
                side = unit(np.cross(f, UP)) * e
                ll = (.30 + .34 * min(l / 2.4, 1) * (1 - .55 * s)) * rng.uniform(.8, 1.2) * big * small
                dirn = unit(f * rng.uniform(.55, .95) + side * .85 - UP * rng.uniform(.05, .42) * (1 - .5 * t))
                roll = rng.normal(0, .45)
                sd = turn(np.cross(dirn, UP), dirn, roll)
                dead = near and s < .28 and t < .5 and rng.random() < .5
                shade = .30 + .70 * min(1, s * .85 + .25 * t)
                g.card(p, dirn, sd, ll, 5 if dead else int(rng.integers(0, 5)), out, shade * .8, shade, .16, 2 if near else 1, flip=rng.random() < .5)
                s += step / max(l, .3) * rng.uniform(.8, 1.2) * .5
            tip = unit(line[-1] - line[-2])
            for w in ((0, .8) if near else (0,)):
                g.card(line[-2], tip, turn(np.cross(tip, UP), tip, w), (.42 + .10 * l) * big ** .5 * small, int(rng.integers(0, 5)), out, .8, 1.0, .05, 2 if near else 1)
        z += (.27 + .20 * (1 - t)) * (1 if near else 1.35) / dense
        k += 1
    for w in (0, 1.05, 2.1):
        g.card(stem[-2] + UP * .1, UP, np.array([math.cos(w), math.sin(w), 0]), h / 40 + .10, 1, np.array([math.sin(w), -math.cos(w), .3]), .9, 1, 0)
    # snapped dry sticks on the clear stem
    for i in range(int(skirt * h * 5) if near and skirt * h > 1.5 else 0):
        zz = rng.uniform(.9, skirt * h)
        a = rng.random() * math.tau
        p = at_height(stem, (zz + .25) / (h + .25))
        d = np.array([math.cos(a), math.sin(a), rng.normal(-.1, .2)])
        q = shoot_line(p, d, rng.uniform(.3, 1.5), 4, rng, .12)
        g.tube(q, np.linspace(.018, .004, 5), 3, shade=.6)
    print("TREE", name, "limbs", limbs, "triangles", sum(len(f) - 2 for f in g.F))
    return g.mesh(name, [BARK, BOUGH])


def broadleaf(name, h, near, seed, style):
    rng = np.random.default_rng(seed)
    g = Shape()
    st = dict(oak=dict(r=.030, clear=.20, spread=1.05, gnarl=.17, up=.030, limbs=11, slots=(6, 7, 6, 7, 6, 10), kids=(7, 4), droop=0.0),
              beech=dict(r=.021, clear=.28, spread=.80, gnarl=.075, up=.075, limbs=15, slots=(8, 9, 9, 8, 9, 9, 12), kids=(7, 4), droop=0.0),
              birch=dict(r=.013, clear=.32, spread=.55, gnarl=.07, up=.05, limbs=17, slots=(13, 14, 15), kids=(6, 4), droop=.55))[style]
    r0 = h * st["r"] * .5 + .05
    n0 = 14
    top = h * (.62 if style == "oak" else .86)
    stem = stem_line(top, rng, .05 if style != "beech" else .02, st["gnarl"] * .28, n0)
    g.tube(stem, [r0 * (1 - .82 * (i / n0) ** 1.1) for i in range(n0 + 1)], 14 if near else 7, lobes=.9, wrap=3)
    count = [0]

    def twigs(line, l, out):
        """Photographed twigs along the last wood."""
        many = 4 if near else 3
        for i in range(many):
            s = .25 + .75 * (i + rng.random() * .6) / many
            p = at_height(line, s)
            f = unit(line[-1] - line[0])
            e = 1 if i % 2 else -1
            side = unit(np.cross(f, UP) + rng.normal(0, .5, 3)) * e
            d = unit(f * .9 + side * (.75 if s < .95 else .1) + UP * (.18 - st["droop"] * 1.1))
            size = rng.uniform(.75, 1.2) * (1.0 if near else 1.08) * (.9 + h * .012)
            g.card(p, d, np.cross(d, rng.normal(0, 1, 3)), size, int(rng.choice(st["slots"])), out, .85, 1.0, .10 + st["droop"] * .5, 2 if near else 1, flip=rng.random() < .5)
            count[0] += 1

    def limb(p, d, l, r, deep, out):
        n = (7, 5, 3)[deep]
        line, q = [p], unit(d)
        for i in range(n):
            q = unit(q + rng.normal(0, st["gnarl"], 3) + UP * (st["up"] if deep < 2 else -st["droop"] * .25))
            line.append(line[-1] + q * l / n)
        line = np.array(line)
        seg = ((9, 5, 3) if near else (4, 3, 3))[deep]
        if near or deep < 2:
            g.tube(line, r * (1 - .72 * np.linspace(0, 1, n + 1) ** .9), seg, shade=.9, wrap=(2, 1, 1)[deep])
        if deep == 2:
            twigs(line, l, out)
            return
        kids = st["kids"][deep]
        for i in range(kids):
            s = .22 + .78 * (i + .6 * rng.random()) / kids
            b = at_height(line, s)
            f = unit(at_height(line, min(1, s + .1)) - at_height(line, max(0, s - .1)))
            a = 2.4 * i + rng.normal(0, .5)
            side = turn(unit(np.cross(f, UP + .01)), f, a)
            limb(b, f * .75 + side * rng.uniform(.6, .95), l * rng.uniform(.34, .52) * (1.15 - .5 * s), r * (1 - .72 * s) * .55, deep + 1, unit(out + side * .4))
        twigs(line[-3:], l, out)

    for i in range(st["limbs"]):
        t = (i + rng.random() * .7) / st["limbs"]
        k = st["clear"] / (top / h) + (1 - st["clear"] / (top / h)) * t
        p = at_height(stem, min(k, .985))
        a = i * 2.4 + rng.normal(0, .3)
        out = np.array([math.cos(a), math.sin(a), 0])
        l = h * .36 * st["spread"] * (1 - .52 * t ** 1.4) * rng.uniform(.8, 1.15) + .5
        rise = (.35 if style == "oak" else .75) + .9 * t ** 1.3
        limb(p, out + UP * rise, l, r0 * (1 - .82 * min(k, 1) ** 1.1) * rng.uniform(.50, .68), 0, out)
    print("TREE", name, "twigs", count[0], "triangles", sum(len(f) - 2 for f in g.F))
    return g.mesh(name, [WHITE if style == "birch" else BARK, BOUGH])


def hazel(name, near, seed):
    """Undergrowth: a clump of thin bare rods."""
    rng = np.random.default_rng(seed)
    g = Shape()
    for i in range(11 if near else 6):
        a = rng.random() * math.tau
        out = np.array([math.cos(a), math.sin(a), 0])
        l = rng.uniform(1.3, 2.7)
        q = shoot_line(out * rng.uniform(.02, .16) - UP * .1, UP + out * rng.uniform(.15, .65), l, 6, rng, .07)
        g.tube(q, np.linspace(.015, .005, 7), 4 if near else 3, shade=.9)
        for s in (.35, .5, .64, .78, .9, 1.0) if near else (.5, .8, 1.0):
            p = at_height(q, s)
            f = unit(q[-1] - q[-2])
            e = turn(unit(np.cross(f, (0, 1, .1))), f, rng.random() * 6.3)
            d = unit(f + e * (.7 if s < 1 else 0))
            g.card(p, d, np.cross(d, rng.normal(0, 1, 3)), rng.uniform(.45, .8) * (1 if near else 1.4), int(rng.choice([8, 9, 13, 14])), out, .8, 1, .08, 2 if near else 1)
    print("TREE", name, "triangles", sum(len(f) - 2 for f in g.F))
    return g.mesh(name, [BARK, BOUGH])


def mat(name, color, normal, alpha):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
    n = t.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(str(color))
    t.links.new(n.outputs[0], b.inputs["Base Color"])
    if name in ("bark", "birch"):
        # the game tints its bark dark; so must the photograph for the far trees
        k = t.nodes.new("ShaderNodeVectorMath")
        k.operation, k.inputs[1].default_value = "MULTIPLY", (.42, .35, .29) if name == "bark" else (1.1, 1.08, 1.02)
        t.links.new(n.outputs[0], k.inputs[0])
        t.links.new(k.outputs[0], b.inputs["Base Color"])
    if alpha:
        t.links.new(n.outputs[1], b.inputs["Alpha"])
    return m

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
BOUGH = mat("bough", OUT / "bough_c.png", None, True)
BARK = mat("bark", next((SRC / "materials" / "Bark007").glob("*_Color.jpg")), None, False)
WHITE = mat("birch", next((SRC / "materials" / "Bark007").glob("*_Color.jpg")), None, False)
# height, how it is grown, width of the far picture against its height
KINDS = {
    "fir_a": (21, .5, lambda n, near: conifer(n, 21, near, 1, .16, .20, 1.0)), "fir_b": (25, .5, lambda n, near: conifer(n, 25, near, 2, .28, .18, 1.0)),
    "fir_c": (12, .5, lambda n, near: conifer(n, 12, near, 3, .05, .23, 1.0)), "fir_d": (4.6, .7, lambda n, near: conifer(n, 4.6, near, 4, .04, .26, 1.0)),
    "oak": (15, 1.2, lambda n, near: broadleaf(n, 15, near, 5, "oak")), "beech": (20, .8, lambda n, near: broadleaf(n, 20, near, 6, "beech")),
    "birch": (16, .6, lambda n, near: broadleaf(n, 16, near, 8, "birch")), "hazel": (2.6, 1.2, lambda n, near: hazel(n, near, 9))}
near, low = {}, {}
for k, (h, wide, make) in KINDS.items():
    near[k], low[k] = make(k, True), make(k + "_mid", False)
N_ = len(KINDS)
far_c, far_n = np.zeros((S, S * 2, 4), "f4"), np.zeros((S, S * 2, 4), "f4")
cell = S * 2 // N_
for i, k in enumerate(KINDS):
    for o in bpy.data.objects:
        o.hide_render = o is not near[k]
    h, wide = KINDS[k][:2]
    big = max(h, h * wide)
    px, py = int(S * h * wide / big), int(S * h / big)
    c, n = shoot([near[k]], (0, 0, h / 2), (1, 0, 0), (0, 0, 1), h * wide, h, (px, py), "far_" + k)
    # fitted into its strip of the sheet; the quad stretches it out again
    ax, ay = np.linspace(0, px, cell + 1).astype(int), np.linspace(0, py - 1, S).astype(int)
    c, n = [np.stack([x[:, a:max(b, a + 1)].mean(1) for a, b in zip(ax, ax[1:])], 1)[ay] for x in (c, n)]
    far_c[:, i * cell:(i + 1) * cell], far_n[:, i * cell:(i + 1) * cell] = c, n
save(bleed(far_c), "far_c", True)
far_n[..., :3] = np.where(far_n[..., 3:] > .3, far_n[..., :3], (.5, .5, 1))
far_n[..., 3] = 1
save(far_n, "far_n", False)
FAR = mat("far", OUT / "far_c.png", None, True)
for i, k in enumerate(KINDS):
    h, wide = KINDS[k][:2]
    V, F, UV, N = [], [], [], []
    for a in (0, math.pi / 3, math.pi * 2 / 3):
        d = np.array([math.cos(a), math.sin(a), 0]) * h * wide * .5
        b = len(V)
        V += [-d, d, d + (0, 0, h), -d + (0, 0, h)]
        UV += [(i / N_, 0), ((i + 1) / N_, 0), ((i + 1) / N_, 1), (i / N_, 1)]
        F.append((b, b + 1, b + 2, b + 3))
        for v in V[b:]:
            q = np.array(v) * (1, 1, 0) + (0, 0, h * .12)
            N.append(tuple(q / np.linalg.norm(q)))
    me = bpy.data.meshes.new(k + "_far")
    me.from_pydata([tuple(v) for v in V], [], F)
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([UV[q] for f in F for q in f], "f4").ravel())
    me.materials.append(FAR)
    me.normals_split_custom_set_from_vertices(N)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(k + "_far", me))
for m in bpy.data.materials:
    m.node_tree.nodes.clear()
bpy.ops.export_scene.gltf(filepath=str(OUT / "trees.glb"), export_animations=False, export_vertex_color="ACTIVE", export_materials="EXPORT", use_visible=False)
print("TREE done", (OUT / "trees.glb").stat().st_size)
