"""A picture of every thing he can carry, buy or cook: builds each one, sets it in the light of a window and renders it alone.

blender -b -P tools/blender/goods.py -- <folder> [part/parts] [only=name,name]
Raw pictures, 512 across, with a clear ground; tools/make_goods.py gives them ink and brush and puts them into the game.
"""
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "game/assets"
rng = random.Random(3)
made = {}
V = Vector


def thing(f):
    made[f.__name__.rstrip("_")] = f
    return f


# ---- Stuff

def stuff(name, color=(.5, .5, .5), rough=.6, metal=0.0, tex=None, scale=4.0, spots=None, grain=0.0, bump=.0, glow=0.0, clear=0.0, soft=0.0, coat=0.0, by_vertex=False):
    """color: linear. tex: one of the game's materials, laid on from all sides and tinted. spots: (colour, size, how many 0-1). grain: how uneven it is."""
    name = "g_" + name
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    at = n.new("ShaderNodeTexCoord")
    last = None

    def mixed(kind, fac, a, c):
        q = n.new("ShaderNodeMix")
        q.data_type, q.blend_type = "RGBA", kind
        for sock, v in ((q.inputs[0], fac), (q.inputs[6], a), (q.inputs[7], c)):
            if hasattr(v, "links"):
                l.new(v, sock)
            else:
                sock.default_value = v if not isinstance(v, tuple) else (*v[:3], 1)
        return q.outputs[2]

    if by_vertex:
        q = n.new("ShaderNodeVertexColor")
        q.layer_name = "Col"
        last = q.outputs[0]
    else:
        q = n.new("ShaderNodeRGB")
        q.outputs[0].default_value = (*color, 1)
        last = q.outputs[0]
    high = None
    if tex:
        place = n.new("ShaderNodeMapping")
        place.inputs[3].default_value = (scale,) * 3
        l.new(at.outputs["Object"], place.inputs[0])
        for suffix in ("c", "n"):
            f = ASSETS / f"materials/{tex}_{suffix}.jpg"
            q = n.new("ShaderNodeTexImage")
            q.image = bpy.data.images.load(str(f), check_existing=True)
            q.projection, q.projection_blend = "BOX", .3
            l.new(place.outputs[0], q.inputs[0])
            if suffix == "c":
                last = mixed("MULTIPLY", 1.0, last, q.outputs[0])
                k = n.new("ShaderNodeVectorMath")
                k.operation = "SCALE"
                k.inputs[3].default_value = 2.2
                l.new(last, k.inputs[0])
                last = k.outputs[0]
                high = q.outputs[0]
    if grain:
        q = n.new("ShaderNodeTexNoise")
        q.inputs["Scale"].default_value, q.inputs["Detail"].default_value = 7.0 * scale, 6
        l.new(at.outputs["Object"], q.inputs[0])
        r = n.new("ShaderNodeMapRange")
        r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = .3, .7, 1 - grain, 1 + grain
        l.new(q.outputs[0], r.inputs[0])
        k = n.new("ShaderNodeVectorMath")
        k.operation = "SCALE"
        l.new(last, k.inputs[0])
        l.new(r.outputs[0], k.inputs[3])
        last, high = k.outputs[0], high or q.outputs[0]
    if spots:
        q = n.new("ShaderNodeTexVoronoi")
        q.inputs["Scale"].default_value = spots[1]
        l.new(at.outputs["Object"], q.inputs[0])
        r = n.new("ShaderNodeMapRange")
        r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = spots[2] * .55, spots[2] * .55 + .08, 1, 0
        l.new(q.outputs["Distance"], r.inputs[0])
        last = mixed("MIX", r.outputs[0], last, spots[0])
    # Dirt and shade in every cleft, light on what sticks out
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = .25
    ao.samples = 6
    p = n.new("ShaderNodeMath")
    p.operation = "POWER"
    p.inputs[1].default_value = 1.5
    l.new(ao.outputs["AO"], p.inputs[0])
    q = n.new("ShaderNodeVectorMath")
    q.operation = "SCALE"
    l.new(last, q.inputs[0])
    l.new(p.outputs[0], q.inputs[3])
    l.new(q.outputs[0], b.inputs["Base Color"])
    if high is not None and bump:
        q = n.new("ShaderNodeBump")
        q.inputs["Strength"].default_value = bump
        q.inputs["Distance"].default_value = .05
        l.new(high, q.inputs["Height"])
        l.new(q.outputs[0], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Transmission Weight"].default_value = clear
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Coat Roughness"].default_value = .12
    if soft:
        b.inputs["Subsurface Weight"].default_value = soft
        b.inputs["Subsurface Radius"].default_value = (.12, .06, .03)
    if glow:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


steel = lambda: stuff("steel", (.60, .63, .68), .27, 1, "steel", 1.2, bump=.15)
dark = lambda: stuff("dark", (.30, .30, .33), .42, 1, "iron", 1.5, bump=.5)
gold = lambda: stuff("gold", (.95, .58, .16), .26, 1, grain=.18, bump=.1)
brass = lambda: stuff("brass", (.80, .50, .17), .32, 1, grain=.25, bump=.1)
silver = lambda: stuff("silver", (.88, .89, .92), .22, 1, grain=.1)
wood = lambda: stuff("wood", (.62, .36, .17), .55, tex="beam", scale=1.2, bump=.5)
pale = lambda: stuff("pale", (.95, .68, .38), .6, tex="plank", scale=1.0, bump=.4)
leather = lambda: stuff("leather", (1.7, .85, .40), .5, tex="leather", scale=1.5, bump=.6)
linen = lambda: stuff("linen", (.78, .66, .46), .85, tex="cloth", scale=2, bump=.6)
rope = lambda: stuff("rope", (.80, .60, .34), .85, tex="rope", scale=3, bump=.8)
bone = lambda: stuff("bone", (.80, .68, .47), .42, grain=.22, bump=.25, soft=.15)
paper = lambda: stuff("paper", (.82, .66, .41), .85, grain=.16, scale=.6, bump=.1)
ink = lambda: stuff("ink", (.045, .022, .015), .8)
red = lambda: stuff("red", (.55, .025, .02), .45, grain=.12)
wax = lambda: stuff("wax", (.92, .78, .50), .42, soft=.5, grain=.06)
flame = lambda: stuff("flame", (1.0, .50, .08), .5, glow=5.0)
bark = lambda: stuff("bark", (.44, .30, .20), .85, tex="bark", scale=1.6, bump=1.0)


# ---- Shapes

def mesh(verts, faces, mat, smooth=True, solid=0.0, bevel=0.0, sub=0, colors=None):
    me = bpy.data.meshes.new("m")
    me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    me.validate()
    if colors is not None:
        layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(colors):
            layer.data[i].color = (*c, 1)
    o = bpy.data.objects.new("m", me)
    bpy.context.collection.objects.link(o)
    me.materials.append(mat)
    if solid:
        k = o.modifiers.new("s", "SOLIDIFY")
        k.thickness, k.offset = solid, 0
    if bevel:
        k = o.modifiers.new("b", "BEVEL")
        k.width, k.segments, k.limit_method = bevel, 3, "ANGLE"
    if sub:
        k = o.modifiers.new("u", "SUBSURF")
        k.levels = k.render_levels = sub
    for p in me.polygons:
        p.use_smooth = smooth
    import bmesh
    b = bmesh.new()
    b.from_mesh(me)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.to_mesh(me)
    b.free()
    return o


def put(o, at=(0, 0, 0), turn=(0, 0, 0), size=1.0):
    """turn in degrees: about the axis to the right, the one into the picture, the one upwards."""
    k = size if isinstance(size, tuple) else (size,) * 3
    for q in o if isinstance(o, (list, tuple)) else [o]:
        q.matrix_world = Matrix.LocRotScale(V(at), Euler([math.radians(a) for a in turn]), V(k)) @ q.matrix_world
    return o


def lathe(rows, mat, seg=48, sub=0):
    """rows: radius and height, from below upwards."""
    v, f = [], []
    for r, z in rows:
        v += [(r * math.cos(a * math.tau / seg), r * math.sin(a * math.tau / seg), z) for a in range(seg)]
    for i in range(len(rows) - 1):
        f += [(i * seg + a, i * seg + (a + 1) % seg, (i + 1) * seg + (a + 1) % seg, (i + 1) * seg + a) for a in range(seg)]
    f += [tuple(range(seg)), tuple(range((len(rows) - 1) * seg, len(rows) * seg))]
    o = mesh(v, f, mat, sub=sub)
    k = o.modifiers.new("e", "EDGE_SPLIT")
    k.split_angle = math.radians(50)
    return o


def smooth(points, n):
    """A soft line through points of any number of values."""
    p = np.array(points, float)
    t = np.linspace(0, len(p) - 1, n)
    i = np.clip(t.astype(int), 0, len(p) - 2)
    u = (t - i)[:, None]
    a, b, c, d = p[np.maximum(i - 1, 0)], p[i], p[i + 1], p[np.minimum(i + 2, len(p) - 1)]
    return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)


def tube(points, mat, r=.05, n=40, seg=14, flat=1.0, colors=None):
    """points: x, y, z and, if there is a fourth value, how thick it is there."""
    p = np.array(points, float)
    if p.shape[1] == 3:
        p = np.hstack([p, np.full((len(p), 1), r)])
    p = smooth(p, n)
    v, f = [], []
    side = V((0, 1, 0))
    for i in range(n):
        d = (V(p[min(i + 1, n - 1), :3]) - V(p[max(i - 1, 0), :3])).normalized()
        a = side - d * side.dot(d)
        a = a.normalized() if a.length > .05 else d.orthogonal().normalized()
        side, b = a, d.cross(a)
        w = max(p[i, 3], .0005)
        v += [V(p[i, :3]) + (a * math.cos(q * math.tau / seg) * flat + b * math.sin(q * math.tau / seg)) * w for q in range(seg)]
    for i in range(n - 1):
        f += [(i * seg + a, i * seg + (a + 1) % seg, (i + 1) * seg + (a + 1) % seg, (i + 1) * seg + a) for a in range(seg)]
    f += [tuple(range(seg)), tuple(range((n - 1) * seg, n * seg))]
    return mesh(v, f, mat, colors=None if colors is None else [c for c in colors(p) for _ in range(seg)])


def slab(outline, mat, thick=.1, bevel=.02, soft=False):
    """An outline in the plane of the picture, cut out of a board."""
    n = len(outline)
    v = [(x, y, z) for y in (-thick / 2, thick / 2) for x, z in outline]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    o = mesh(v, f, mat, smooth=soft, bevel=bevel)
    return o


def ring(n, *radii, turn=0.0):
    """An outline that goes round and touches the radii in turn: ring(5, 1, .5) is a star."""
    m = n * len(radii)
    return [(radii[i % len(radii)] * math.sin(i * math.tau / m + turn), radii[i % len(radii)] * math.cos(i * math.tau / m + turn)) for i in range(m)]


def ball(mat, size=(1, 1, 1), rough=0.0, cell=1.6, seed=0, sub=5, sharp=False):
    """A lump. rough: how far it is from round."""
    from mathutils import noise
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1)
    o = bpy.context.object
    for v in o.data.vertices:
        d = noise.noise(v.co * cell + V((seed * 7.3, seed, 0))) if not sharp else noise.cell(v.co * cell + V((seed * 7.3, seed, 0))) - .5
        v.co *= 1 + rough * (d + (0 if sharp else .4 * noise.noise(v.co * cell * 3 + V((seed, 0, 0)))))
        v.co = V((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    o.data.materials.append(mat)
    for p in o.data.polygons:
        p.use_smooth = not sharp
    return o


def rock(mat, size=(1, 1, 1), seed=0, cuts=16):
    """A broken stone: a ball with flat pieces struck off."""
    r = random.Random(seed)
    o = ball(mat, (1, 1, 1), .12, 1.5, seed, 5)
    for _ in range(cuts):
        d = V((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized()
        w = r.uniform(.68, .92)
        for v in o.data.vertices:
            over = v.co.dot(d) - w
            if over > 0:
                v.co -= d * over
    for v in o.data.vertices:
        v.co = V((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    k = o.modifiers.new("e", "EDGE_SPLIT")
    k.split_angle = math.radians(22)
    return o


def leaf(mat, long=1.0, wide=.3, teeth=0, deep=.0, bend=.25, fold=.12, tip=.6, n=26, wave=0.0):
    """Grows from the origin upwards. teeth and deep: how its edge is cut."""
    v, f = [], []
    for i in range(n + 1):
        t = i / n
        w = wide * math.sin(math.pi * t ** tip) ** .85 if 0 < t < 1 else .004
        if teeth:
            w *= 1 - deep * (.5 + .5 * math.cos(t * teeth * math.tau))
        y = -bend * long * t * t + wave * math.sin(t * 9)
        for s in (-1, -.5, 0, .5, 1):
            v.append((s * w, y - abs(s) * fold * w * 2 + wave * .5 * math.sin(t * 14 + s * 2), t * long))
    for i in range(n):
        f += [(i * 5 + k, i * 5 + k + 1, i * 5 + k + 6, i * 5 + k + 5) for k in range(4)]
    o = mesh(v, f, mat, solid=.012)
    rib = tube([(0, -bend * long * t * t - .012, t * long, .022 * long * (1.05 - t)) for t in (0, .33, .66, .97)], mat, n=12, seg=6)
    return [o, rib]


def cord(at, r, mat, turns=3, thick=.035, tilt=0.0):
    """Wound round something that stands upright."""
    return [put(tube([(r * math.cos(a), r * math.sin(a), 0) for a in np.linspace(0, math.tau, 25)], mat, thick, 60, 8), (at[0], at[1], at[2] + (i - turns / 2) * thick * 1.9), (0, tilt, 0)) for i in range(turns)]


# ---- Models the game has

GAME_STUFF = {"beam": wood, "leather": leather, "iron": dark, "steel": steel, "edge": lambda: stuff("edge", (.85, .87, .92), .15, 1), "horn": lambda: stuff("horn", (.20, .13, .09), .35, grain=.4, coat=.4),
              "bone": bone, "black_steel": lambda: stuff("black_steel", (.16, .17, .21), .3, 1, "steel", 1.2), "rune": lambda: stuff("rune", (.25, .65, 1), glow=3.0), "rune_edge": lambda: stuff("rune_edge", (.55, .85, 1), .2, 1, glow=.5),
              "bark": bark, "rust": lambda: stuff("rust", (.42, .22, .13), .8, .5, "rust", 1.5, bump=.6), "brass": brass, "holy": gold, "rope": rope}


def model(file, names=None, dress=None):
    """names: the parts to keep."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(ASSETS / file))
    new = [o for o in bpy.data.objects if o not in before]
    keep = []
    for o in new:
        if o.type == "MESH" and not o.name.startswith("Icosphere") and (names is None or o.name.split(".")[0] in names or o.name in names):
            o.modifiers.clear()
            w = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = w
            keep.append(o)
    for o in new:
        if o not in keep:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in keep:
        o.hide_render = False
        for s in o.material_slots:
            k = s.material.name.split(".")[0] if s.material else ""
            if dress and k in dress:
                s.material = dress[k]()
    assert keep, (file, names)
    return keep


def fit(objs, size=2.0, long=None):
    """Its middle to the origin, its longest side made so long. long: an angle to lay its longest axis at in the plane of the picture; the heavier end goes up."""
    bpy.context.view_layer.update()
    p = np.array([o.matrix_world @ v.co for o in objs for v in o.data.vertices])
    if long is not None:
        q = p - p.mean(0)
        _, axes = np.linalg.eigh(np.cov(q.T))
        a, b = axes[:, 2], axes[:, 1]
        along, across = q @ a, q @ (axes[:, 1])
        if np.abs(across[along > 0]).max() < np.abs(across[along < 0]).max():
            a = -a
        if np.linalg.det(np.stack([b, np.cross(a, b), a])) < 0:
            b = -b
        t = math.radians(long)
        turn = Matrix((b, np.cross(a, b), a)).to_4x4()
        put_ = Matrix.Rotation(math.radians(90) - t, 4, "Y") @ turn
        for o in objs:
            o.matrix_world = put_ @ o.matrix_world
        p = np.array([put_.to_3x3() @ V(v) for v in p])
    lo, hi = p.min(0), p.max(0)
    m = Matrix.Scale(size / (hi - lo).max(), 4) @ Matrix.Translation(-V((lo + hi) / 2))
    for o in objs:
        o.matrix_world = m @ o.matrix_world
    return objs


prop = lambda name, size=2.0, names=None: fit(model(f"props/{name}.gltf", names), size)


def arm(name):
    return lambda: put(fit(model("weapons/weapons.glb", [name], GAME_STUFF), 2.6, 52), turn=(0, 0, 12))


for i in range(1, 6):
    made[f"axe_{i}"] = arm(f"axe_{i}")
made["rod"] = arm("birch_rod")
made["beak"] = arm("shears")
made["crossbow"] = lambda: put(fit(model("weapons/weapons.glb", ["crossbow"], GAME_STUFF), 2.4), turn=(62, -40, 0))
made["estoc"] = lambda: fit(model("props/antique_estoc.gltf"), 2.8, 48)
made["mace"] = lambda: fit(model("props/ornate_medieval_mace.gltf"), 2.6, 52)
made["hammer"] = lambda: fit(model("props/ornate_war_hammer.gltf"), 2.6, 52)


@thing
def bolt():
    for i, (x, t) in enumerate(((-.22, -9), (0, 0), (.22, 9))):
        put(fit(model("weapons/weapons.glb", ["bolt"], GAME_STUFF), 2.3, 90), (x, i * .05, 0), (0, 40 + t, 0))


# ---- What he wears

QUILTED = {"cloth_quilt": lambda: stuff("quilt", (.95, .74, .46), .9, tex="cloth", scale=3, bump=.8), "cloth_leather_buff": lambda: stuff("buffed", (2.2, 1.2, .50), .62, tex="leather", scale=3, bump=.6),
           "cloth_leather_strap": lambda: stuff("strap", (1.6, .8, .38), .5, tex="leather", scale=4, bump=.5), "plate_steel": lambda: stuff("bright", (.62, .65, .70), .24, 1, "steel", 2, bump=.1), "plate_brass": brass}


def worn(name, turn=0):
    """As it sits on him, without the shirt; what belongs on two arms is brought together."""
    o = [q for q in model(f"people/wear_{name}.gltf", None, QUILTED) if q.active_material.name.split(".")[0] != "under" or bpy.data.objects.remove(q, do_unlink=True)]
    if name in ("bracers", "vambraces"):
        for q in o:
            for v in q.data.vertices:
                w = q.matrix_world @ v.co
                w.x -= math.copysign(PAIR, w.x)
                v.co = q.matrix_world.inverted() @ w
    return put(fit(o, 2.2), turn=(0, 0, turn))


PAIR = .37


# ---- To eat and to drink

def crumb():
    return stuff("crust", (.48, .20, .055), .75, spots=((.80, .55, .28), 9, .25), grain=.35, bump=.5)


@thing
def bread():
    o = ball(crumb(), (1.05, .62, .52), .10, 1.4, 2)
    for i in range(4):
        put(ball(stuff("inner", (.86, .62, .34), .9, grain=.2, bump=.5), (.30, .06, .045), .15, 3, i, 3), (-.60 + i * .38, -.40, .37), (45, 28, 0))
    cheese = stuff("cheese", (.95, .60, .14), .45, soft=.3, grain=.08)
    put(slab([(0, 0), (.95, 0), (.95, .42), (0, .12)], cheese, .55, .03), (.10, -.75, -.52), (0, 0, 8))
    for x, z, r in ((.35, .10, .07), (.68, .20, .10), (.60, .06, .05)):
        put(ball(stuff("hole", (.62, .33, .06), .6), (r, .03, r), sub=3), (.10 + x, -1.03, -.52 + z))
    put(prop("yellow_onion", .55), (-.72, -.62, -.36))


@thing
def gingerbread():
    dough = stuff("dough", (.36, .13, .045), .7, grain=.3, scale=.8, bump=.4)
    put(slab(ring(6, 1.1, .62), dough, .22, .08, True), turn=(0, 10, 0))
    icing = stuff("icing", (.95, .90, .82), .4, soft=.2)
    p = [(.86 * x / 1.1, -.15, .86 * z / 1.1) for x, z in ring(6, 1.1, .62)]
    put(tube([*p, p[0]], icing, .035, 130, 8), turn=(0, 10, 0))
    for i in range(6):
        a = i * math.tau / 6
        put(ball(stuff("almond", (.72, .42, .18), .5, grain=.2), (.09, .05, .17), sub=3), (.30 * math.sin(a), -.15, .30 * math.cos(a)), (0, math.degrees(a), 0))
    put(ball(stuff("cherry", (.6, .02, .03), .15, coat=1), (.12, .1, .12), sub=4), (0, -.17, 0))


def bowl(o_mat, liquid, r=1.0, h=.62):
    lathe([(.42 * r, 0), (.45 * r, .06), (.80 * r, .22 * h / .62), (1.0 * r, h), (.94 * r, h + .02), (.90 * r, h - .03), (.72 * r, .26), (0.01, .2)], o_mat)
    put(lathe([(.01, 0), (.90 * r, 0), (.90 * r, .01), (.01, .012)], liquid), (0, 0, h - .13))


@thing
def soup():
    bowl(wood(), stuff("broth", (.62, .34, .09), .15, grain=.35, scale=.7, coat=.6))
    r = random.Random(1)
    for i in range(34):
        a, d = r.uniform(0, 6.28), .78 * math.sqrt(r.random())
        kind = [stuff("barley", (.88, .70, .42), .5), stuff("carrot", (.88, .26, .03), .4), stuff("leek", (.22, .42, .07), .5), stuff("smoked", (.50, .10, .06), .4)][min(int(r.random() * 5.5), 3) if r.random() < .55 else 0]
        put(ball(kind, (r.uniform(.05, .10),) * 2 + (.045,), .2, sub=3), (d * math.cos(a), d * math.sin(a), .51), (0, 0, r.uniform(0, 90)))
    put(prop("wooden_spoon", 1.5), (.62, .25, .82), (0, 48, 0))
    put([o for o in bpy.context.scene.objects], turn=(26, 0, 0))


@thing
def ham():
    skin = stuff("rind", (.40, .12, .035), .38, grain=.4, scale=.5, bump=.3, coat=.4)
    tube([(-.95, 0, .42, .02), (-.92, 0, .40, .50), (-.45, 0, .22, .72), (.10, 0, -.02, .58), (.55, 0, -.30, .27), (.78, 0, -.46, .16)], skin, n=60, seg=40, flat=.8)
    tube([(.70, 0, -.42, .10), (1.05, 0, -.66, .085), (1.12, 0, -.70, .12), (1.24, 0, -.72, .11), (1.30, 0, -.80, .02)], bone(), n=30)
    put(lathe([(.01, .05), (.36, .06), (.50, .03), (.55, -.05)], stuff("fat", (.92, .72, .58), .35, soft=.3)), (-.96, 0, .425), (0, -66, 0), (1, .8, 1))
    put(lathe([(.01, .05), (.40, .07), (.43, .04)], stuff("lean", (.62, .10, .07), .3, grain=.35, scale=.6, soft=.2)), (-.965, 0, .425), (0, -66, 0), (1, .8, 1))
    put(lathe([(.01, .09), (.10, .10), (.12, .06)], bone()), (-.975, 0, .44), (0, -66, 0))
    put([o for o in bpy.context.scene.objects], turn=(0, 0, 32))


def tankard(brew, foam):
    for i in range(12):
        a = i * math.tau / 12
        put(slab([(-.19, 0), (.19, 0), (.165, 1.5), (-.165, 1.5)], pale() if i % 2 else wood(), .10, .03), (.66 * math.sin(a), -.66 * math.cos(a), 0), (0, 0, math.degrees(a)))
    for z in (.22, 1.18):
        put(lathe([(.755, 0), (.76, .02), (.745, .16), (.72, .17)], dark()), (0, 0, z))
    put(lathe([(.01, 0), (.62, 0)], brew), (0, 0, 1.36))
    tube([(.60, 0, 1.22, .08), (1.12, 0, 1.18, .085), (1.20, 0, .70, .085), (.62, 0, .32, .08)], wood(), n=40)
    r = random.Random(4)
    for i in range(46 if foam else 0):
        a, d = r.uniform(0, 6.28), .58 * math.sqrt(r.random())
        put(ball(foam, (r.uniform(.12, .22),) * 3, .1, sub=3), (d * math.cos(a), d * math.sin(a), 1.44 + .16 * (1 - d) + r.uniform(0, .05)))
    put([o for o in bpy.context.scene.objects], turn=(14, 0, 0))


@thing
def ale():
    foam = stuff("foam", (.95, .82, .60), .5, soft=.4)
    tankard(stuff("brew", (.10, .035, .01), .1), foam)
    tube([(-.60, -.45, 1.5, .10), (-.62, -.52, 1.25, .09), (-.62, -.53, 1.05, .11), (-.62, -.53, .98, .02)], foam, n=20)


@thing
def wine():
    glaze = stuff("glaze", (.13, .22, .20), .25, grain=.3, coat=1)
    lathe([(.42, 0), (.48, .05), (.56, .4), (.60, 1.0), (.64, 1.12), (.58, 1.12), (.54, 1.0)], glaze)
    put(lathe([(.01, 0), (.57, 0)], stuff("red_wine", (.28, .008, .015), .05, coat=1)), (0, 0, 1.0))
    tube([(.52, 0, .95, .07), (.98, 0, .92, .075), (1.0, 0, .45, .075), (.52, 0, .28, .07)], glaze, n=40)
    peel = stuff("orange", (.95, .32, .02), .4, grain=.12, bump=.2)
    put(lathe([(.01, -.03), (.28, -.03), (.30, 0), (.28, .03), (.01, .03)], peel), (-.22, -.10, 1.12), (64, 24, 0))
    for i in range(8):
        a = i * math.tau / 8
        put(ball(stuff("pulp", (1, .50, .08), .25, soft=.4), (.045, .03, .10), sub=3), (-.22 + .15 * math.cos(a), -.145, 1.13 + .15 * math.sin(a)), (0, 90 - math.degrees(a), 0))
    put(tube([(0, 0, 0), (0, 0, 1.1)], stuff("cinnamon", (.34, .11, .03), .7, grain=.4, bump=.4), .07), (.16, .08, .72), (0, 24, 0))
    star = stuff("anise", (.22, .07, .02), .5)
    put(slab(ring(8, .17, .06), star, .05), (.16, -.38, 1.03), (70, 0, 0))
    put([o for o in bpy.context.scene.objects], turn=(24, 0, 0))


def bottle(glass, label, fill=None):
    lathe([(.40, 0), (.46, .04), (.47, .5), (.46, 1.05), (.36, 1.28), (.17, 1.46), (.15, 1.78), (.19, 1.80), (.19, 1.88), (.14, 1.88)], glass)
    put(lathe([(.12, 0), (.14, .18), (.13, .24)], pale()), (0, 0, 1.85))
    if label:
        v = [(.478 * math.sin(a), -.478 * math.cos(a), z) for z in (.32, .92) for a in np.linspace(-.9, .9, 13)]
        mesh(v, [(i, i + 1, i + 14, i + 13) for i in range(12)], paper())


@thing
def schnapps():
    bottle(stuff("green_glass", (.10, .24, .09), .08, grain=.1, coat=1), True)
    # A gentian on the label
    for i in range(5):
        a = i * math.tau / 5
        put(leaf(stuff("gentian", (.04, .08, .55), .5), .20, .06, bend=0), (0, -.49, .64), (0, math.degrees(a), 0))
    put(ball(gold(), (.035, .02, .035), sub=3), (0, -.51, .64))
    cord((0, 0, 1.44), .185, rope(), 3, .03)
    put([o for o in bpy.context.scene.objects], turn=(8, 18, 0))


@thing
def tea():
    clay = stuff("clay", (.40, .20, .11), .5, grain=.2, coat=.5)
    lathe([(.32, 0), (.36, .04), (.60, .28), (.68, .75), (.62, .75), (.56, .4)], clay)
    put(lathe([(.01, 0), (.62, 0)], stuff("brewed", (.55, .26, .03), .05, coat=1)), (0, 0, .62))
    tube([(.60, 0, .62, .05), (.98, 0, .60, .055), (.96, 0, .28, .055), (.52, 0, .22, .05)], clay, n=40)
    for x, t in ((-.12, -20), (.06, 6), (.2, 30)):
        sprig((x, -.05, .55), t, .75)
    put([o for o in bpy.context.scene.objects], turn=(22, 0, 0))


def sprig(at, tilt, long, green=(.17, .28, .08)):
    g = stuff("thyme" + str(green), green, .6, grain=.3)
    parts = [tube([(0, 0, 0), (.03, 0, long / 2), (0, 0, long)], g, .014, 12, 6)]
    for i in range(16):
        for s in (-1, 1):
            parts += put(leaf(g, .13, .035, bend=.1, n=6), (0, 0, long * (.25 + .75 * i / 16)), (rng.uniform(-30, 30), s * 62, 0))
    put(parts, at, (0, tilt, 0))


@thing
def refill():
    lathe([*map(tuple, smooth([(.24, 0), (.58, .08), (.76, .44), (.64, .82), (.34, 1.05), (.20, 1.18), (.18, 1.42)], 40)), (.24, 1.46), (.24, 1.52), (.16, 1.52)], stuff("red_glass", (.62, .02, .02), .05, grain=.15, coat=1))
    put(lathe([(.15, 0), (.17, .16), (.15, .26)], pale()), (0, 0, 1.48))
    cord((0, 0, 1.14), .215, rope(), 3, .035)
    put([o for o in bpy.context.scene.objects], turn=(6, 16, 0))


made["flask"] = refill


# ---- Meat, pelts, bones

def cut(lean, fat, done=False):
    p = smooth([(-1.0, .1), (-.7, .62), (0, .70), (.62, .48), (1.0, .05), (.78, -.42), (.1, -.52), (-.6, -.50), (-1.0, .1)], 48)[:-1]
    o = slab([tuple(q) for q in p], fat, .42, .12, True)
    q = slab([tuple(k * .86 + np.array([.02, 0])) for k in p], lean, .44, .05, True)
    r = random.Random(3)
    for i in range(9):
        x, z = r.uniform(-.6, .6), r.uniform(-.25, .35)
        tube([(x, -.225, z, .008), (x + .10, -.228, z + .05, .022), (x + .24, -.225, z + r.uniform(-.05, .12), .006)], fat, n=10, seg=6)
    put(lathe([(.01, -.27), (.13, -.27), (.16, -.22), (.16, .22)], bone()), (.52, 0, .05), (90, 0, 0))
    put(lathe([(.01, -.29), (.07, -.285)], stuff("marrow", (.55, .20, .12), .6)), (.52, -.55, .05), (90, 0, 0))


@thing
def venison():
    cut(stuff("raw", (.42, .025, .03), .28, grain=.35, scale=.5, coat=.5, soft=.15), stuff("tallow", (.90, .72, .60), .35, soft=.3))
    put([o for o in bpy.context.scene.objects], turn=(-12, -14, 14))


@thing
def roast():
    cut(stuff("roasted", (.30, .09, .03), .35, grain=.5, scale=.6, bump=.4, coat=.6), stuff("seared", (.52, .22, .06), .35, grain=.4, bump=.3, coat=.5))
    put([o for o in bpy.context.scene.objects], (0, 0, .25), (-32, -10, 8))
    put(prop("carved_wooden_plate", 2.7), (0, .45, -.25), (62, 0, 0))
    sprig((-.75, -.75, -.42), 70, .9)
    for x in (.45, .75):
        put(ball(stuff("cranberry", (.6, .01, .02), .15, coat=1), (.09,) * 3, sub=3), (x, -.75, -.42 + (x - .45)))


@thing
def stew():
    iron = dark()
    lathe([(.35, 0), (.75, .10), (.98, .45), (.92, .82), (1.02, .90), (.95, .92), (.86, .80)], iron)
    put(lathe([(.01, 0), (.88, 0)], stuff("gravy", (.24, .07, .015), .12, grain=.3, coat=.8)), (0, 0, .74))
    r = random.Random(2)
    kinds = [stuff("chunk", (.32, .11, .05), .4, grain=.4), stuff("carrot", (.88, .26, .03), .4), stuff("turnip", (.90, .72, .42), .45), stuff("chunk", (.32, .11, .05))]
    for i in range(26):
        a, d = r.uniform(0, 6.28), .74 * math.sqrt(r.random())
        put(rock(kinds[i % 4], (r.uniform(.12, .19),) * 2 + (.12,), i, 8), (d * math.cos(a), d * math.sin(a), .78), (0, 0, r.uniform(0, 90)))
    tube([(-.98, 0, .84), (-.9, 0, 1.5), (0, 0, 1.85), (.9, 0, 1.5), (.98, 0, .84)], iron, .05, 60)
    put([o for o in bpy.context.scene.objects], turn=(24, 0, 0))


def pelt(tones, belly=None, tail=None, ears=False, wide=.62, long=2.2, hair=.16, legs=.42):
    """A skin stretched flat, head up: the tones from the spine to the edge."""
    half = [(0, 1.20), (.16, 1.16), (.20, .98), (.17, .84), (wide * .62, .70), (wide * .9 + legs * .5, .80), (wide + legs, .70), (wide + legs * .8, .52), (wide * .86, .38), (wide * .76, 0), (wide * .92, -.40), (wide + legs, -.78),
            (wide + legs * .72, -.95), (wide * .62, -.78), (.10, -.90)]
    line = half + [(-x, z) for x, z in half[::-1] if x > .01]
    p = smooth(line + [line[0]], 110)[:-1]
    n = 9
    v, c, f = [], [], []
    for k in range(n + 1):
        t = k / n
        for x, z in p:
            sx, sz = 0, min(max(z, -.75), .95)
            v.append((sx + (x - sx) * t, -.16 * (1 - t ** 2), sz + (z - sz) * t))
            c.append(tones(t, x, z))
    m = len(p)
    for k in range(n):
        f += [(k * m + i, k * m + (i + 1) % m, (k + 1) * m + (i + 1) % m, (k + 1) * m + i) for i in range(m)]
    o = mesh(v, f, stuff("fur", rough=.75, by_vertex=True), colors=c)
    if tail:
        tube([(0, 0, -.80, .06), (.05, -.05, -1.05, .14), (.16, -.05, -1.40, .17), (.34, -.05, -1.72, .10), (.42, -.05, -1.84, .01)], stuff("fur", by_vertex=True), n=40, colors=lambda q: [tail(i / len(q)) for i in range(len(q))])
    if ears:
        for s in (-1, 1):
            put(leaf(stuff("fur", by_vertex=True), .22, .08, bend=.1, n=8), (s * .11, -.05, 1.08), (0, s * 24, 0))
    for q in [q for q in bpy.context.scene.objects if q.type == "MESH"]:
        if not q.data.color_attributes:
            layer = q.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
            for i in range(len(q.data.vertices)):
                layer.data[i].color = (*tones(.3, 0, 1), 1)
        # Hair by the thousand, each a thin blade that leans down the back
        me = q.data
        bm_v, bm_f, bm_c = [], [], []
        r = random.Random(5)
        polys = [(p_, p_.area) for p_ in me.polygons]
        total = sum(a for _, a in polys)
        normal = q.matrix_world.to_3x3()
        for p_, area in polys:
            want = area / total * (15000 if len(me.vertices) > 800 else 2600)
            for _ in range(int(want) + (r.random() < want % 1)):
                w = [r.random() for _ in p_.vertices]
                s = sum(w)
                at = sum((me.vertices[i].co * (k / s) for i, k in zip(p_.vertices, w)), V())
                col = np.array(sum((np.array(me.color_attributes["Col"].data[i].color[:3]) * (k / s) for i, k in zip(p_.vertices, w)), np.zeros(3))) * r.uniform(.72, 1.35)
                out = p_.normal.copy()
                if out.y > 0:
                    out = -out
                d = (V((at.x * .35 + r.uniform(-.25, .25), 0, -1)) * .85 + out * r.uniform(.2, .5)).normalized() * hair * r.uniform(.6, 1.15)
                side = d.cross(V((0, 1, 0))).normalized() * .0065
                k = len(bm_v)
                bm_v += [at - side, at + side, at + d * .55 + side * .8, at + d * .55 - side * .8, at + d + V((0, .02, -.01))]
                bm_c += [col * .55] * 2 + [col] * 2 + [np.minimum(col * 1.45, 1)]
                bm_f += [(k, k + 1, k + 2, k + 3), (k + 3, k + 2, k + 4)]
        h = mesh(bm_v, bm_f, stuff("fur", by_vertex=True), colors=bm_c)
        h.matrix_world = q.matrix_world


mixc = lambda a, b, t: tuple(x + (y - x) * min(max(t, 0), 1) for x, y in zip(a, b))


@thing
def hide():
    pelt(lambda t, x, z: mixc((.16, .075, .035), mixc((.36, .19, .09), (.72, .58, .42), t * 3 - 2), t * 1.6), hair=.09, wide=.72)


@thing
def fox():
    pelt(lambda t, x, z: mixc((.42, .11, .02), mixc((.62, .20, .04), (.85, .74, .60), t * 4 - 2.6), t * 1.5) if abs(x) < .72 else (.06, .03, .025), tail=lambda t: (.52, .16, .03) if t < .74 else (.90, .84, .74), ears=True, wide=.46, legs=.36)


@thing
def blackfox():
    pelt(lambda t, x, z: mixc((.018, .018, .024), (.09, .09, .115), t * 1.3), tail=lambda t: (.03, .03, .04) if t < .78 else (.75, .75, .78), ears=True, wide=.46, legs=.36)


@thing
def wolf():
    pelt(lambda t, x, z: mixc((.075, .068, .065), mixc((.26, .235, .21), (.62, .56, .48), t * 3 - 1.8), t * 1.5), tail=lambda t: mixc((.20, .18, .16), (.05, .045, .045), t * 1.6 - .6), ears=True, wide=.60, hair=.19)


@thing
def hare():
    o = model("animals/animals.glb", ["hare"])
    for q in o:
        for s in q.material_slots:
            s.material = stuff("hare_fur", (.27, .15, .075), .8, grain=.6, scale=6, bump=.6)
    fit(o, 2.3)
    put(o, turn=(0, 0, HARE[0]))
    put(o, turn=(0, HARE[1], 0))
    cord((0, 0, 0), .01, rope(), 1, .01)


HARE = (90, 0)


def antler(mat, s=1, size=1.0):
    parts = [tube([(0, 0, 0, .115), (s * .10, 0, .10, .085), (s * .42, .05, .45, .075), (s * .62, .05, .95, .065), (s * .52, 0, 1.45, .05), (s * .30, -.05, 1.85, .008)], mat, n=60)]
    for a, b, c, r in (((.10, .15), (.26, .20), (.42, .52), .05), ((.36, .38), (.66, .44), (.80, .80), .05), ((.60, .88), (.86, 1.0), (1.02, 1.34), .05), ((.56, 1.30), (.74, 1.46), (.80, 1.76), .04)):
        parts.append(tube([(s * a[0], .02, a[1], r), (s * b[0], -.12, b[1], r * .85), (s * c[0], -.16, c[1], .006)], mat, n=26))
    parts.append(put(ball(mat, (.17, .15, .07), .4, 4, 2, 4), (0, 0, .02)))
    return put(parts, size=size)


def pair(mat, skull):
    for s in (-1, 1):
        put(antler(mat, s), (s * .16, 0, 0), (0, s * 6, 0))
    put(ball(skull, (.34, .22, .22), .15, 1.5, 1, 4), (0, .02, -.10))
    put(ball(skull, (.20, .18, .32), .12, 1.5, 2, 4), (0, -.02, -.34))


@thing
def antlers():
    pair(stuff("antler", (.42, .23, .10), .5, grain=.5, scale=.8, bump=.5), bone())


@thing
def crown():
    pair(stuff("white_antler", (.90, .87, .80), .35, grain=.12, scale=.8, bump=.2, soft=.2, coat=.3), stuff("white_skull", (.86, .84, .80), .4, grain=.1))


@thing
def fang():
    tube([(-.62, 0, .80, .30), (-.42, 0, .30, .29), (-.05, 0, -.30, .21), (.50, 0, -.80, .10), (.95, 0, -.98, .008)], stuff("tooth", (.86, .72, .46), .25, grain=.2, scale=.5, coat=.6, soft=.2), n=60, seg=28)
    put(ball(silver(), (.36, .36, .17), .05, 2, 1, 4), (-.66, 0, .88), (0, -16, 0))
    tube([(-.70, 0, 1.0), (-.95, .1, 1.35), (-.55, .15, 1.62), (-.35, .1, 1.35), (-.66, 0, 1.0)], leather(), .035, 60, 8)


# ---- Fish: length against height, colours of back, side and belly, what is on the side, and what makes it this fish

def fish(tall, back, side, belly, mark=None, tail=.42, nose=.0, dorsal=((.42, .62, .22),), low=((.36, .22),), bend=.16, thick=.52, spike=False, fin=None, whisk=False, adipose=False, cooked=False, eel=False):
    N, S = 90, 36
    spine = lambda t: V((2.3 * (t - .5), 0, bend * math.sin(t * math.pi * (2 if eel else 1)) * (1.6 if eel else 1)))
    def high(t):
        head = min(1, (t + .012) / (.20 - nose * .1)) ** (.62 + nose * .9)
        rear = 1 if t < .45 else max(1 - ((t - .45) / .55) ** 1.35 * (.80 if not eel else .92), .05)
        return tall * head * rear
    v, c, f = [], [], []
    r = random.Random(7)
    dots = [(r.uniform(.14, .92), r.uniform(-.15, 1)) for _ in range(150)]
    for i in range(N):
        t = i / (N - 1)
        m, h = spine(t), high(t)
        for k in range(S):
            a = k * math.tau / S
            up = math.sin(a)
            v.append((m.x, h * thick * math.cos(a) * (1 - .15 * up), m.z + h * up))
            col = mixc(belly, side, (up + .72) * 2.4)
            col = mixc(col, back, (up - .12) * 1.9)
            if mark and t > .15:
                kind, tone = mark[0], mark[1]
                on = 0
                if kind == "dots":
                    on = max((1 - math.hypot((t - x) * 2.3, (up - y) * tall * .8) / mark[2]) * 3 for x, y in dots)
                elif kind == "bars":
                    on = (math.cos(t * math.tau * mark[2]) - .15 - max(-up, 0) * .9) * 2.2
                elif kind == "blur":
                    from mathutils import noise
                    on = noise.noise(V((t * 11, up * 2.2, 0))) * 4 + .1
                elif kind == "line":
                    on = 1 - abs(up - .10) * 5
                col = mixc(col, tone, min(max(on, 0), 1) * .85)
            if t < .035 + .02 * abs(up):
                col = mixc(col, (.30, .14, .10), .5)
            c.append(col)
    for i in range(N - 1):
        f += [(i * S + a, i * S + (a + 1) % S, (i + 1) * S + (a + 1) % S, (i + 1) * S + a) for a in range(S)]
    f += [tuple(range(S)), tuple(range((N - 1) * S, N * S))]
    wet = stuff("scales", rough=.45 if cooked else .20, metal=0 if cooked else .15, by_vertex=True, coat=.3 if cooked else .8, grain=.25 if cooked else .14, scale=4 if not cooked else 1.5, bump=.12)
    mesh(v, f, wet, colors=c)
    fc = fin or mixc(side, back, .4)

    def sheet(points, rays):
        """points: pairs from the root to the edge."""
        pv, pf, pc = [], [], []
        for j, (p0, p1) in enumerate(points):
            for q in range(6):
                pv.append(V(p0).lerp(V(p1), q / 5) + V((0, .018 * (-1) ** j, 0)))
                pc.append(mixc(fc, tuple(x * .55 for x in fc), (j % 2) * .8))
        for j in range(len(points) - 1):
            pf += [(j * 6 + q, j * 6 + q + 1, j * 6 + q + 7, j * 6 + q + 6) for q in range(5)]
        mesh(pv, pf, wet, solid=.012, colors=pc)
    end = spine(1)
    if not eel:
        lift = -(spine(.99) - spine(.9)).normalized()
        sheet([((end.x - .03, 0, end.z + high(1) * (1 - 2 * j / 12)), (end.x + .16 + tail * .75 * abs(1 - j / 6) ** 1.2 + .06, 0, end.z - .12 + tail * (1 - j / 6))) for j in range(13)], 12)
    for a, b, h in dorsal:
        sheet([(tuple(spine(t) + V((0, 0, high(t) * .93))), tuple(spine(t) + V((.10 + .08 * u, 0, high(t) + h * (math.sin(math.pi * min(u * .85 + .22, 1)) if not eel else math.sin(math.pi * u) ** .3) * (1.0 if not spike or j % 2 == 0 else .72)))))
               for j in range(17) for u in (j / 16,) for t in (a + (b - a) * u,)], 16)
    for a, h in low:
        w = .11 if not eel else .5
        sheet([(tuple(spine(t) - V((0, .02, high(t) * .90))), tuple(spine(t) - V((-.12 - .05 * u, .05, high(t) + h * math.sin(math.pi * min(u * .8 + .25, 1))))))
               for j in range(11) for u in (j / 10,) for t in (a + w * u,)], 10)
    if adipose:
        sheet([(tuple(spine(t) + V((0, 0, high(t) * .9))), tuple(spine(t) + V((.09, 0, high(t) + .09)))) for t in (.80, .815, .83, .845)], 3)
    # Fin at the breast, gill, eye and mouth
    q = spine(.245)
    sheet([((q.x, -high(.245) * thick * .93, q.z - tall * .30 - .02 * j), (q.x + .30 - .02 * j, -high(.3) * thick - .10, q.z - tall * .22 - .06 * j)) for j in range(6)], 6)
    line = stuff("line" + str(cooked), tuple(x * .35 for x in side), .5)
    g = .20
    tube([(spine(g).x + .05 * math.cos(a) - .02, -high(g) * thick * math.cos(a * .82) * 1.0 - .006, spine(g).z + high(g) * math.sin(a * .82)) for a in np.linspace(-1.35, 1.25, 9)], line, .013, 30, 6)
    e = .085 + nose * .10
    eye = (spine(e).x, -high(e) * thick * .86, spine(e).z + high(e) * .36)
    if cooked:
        put(ball(stuff("blind", (.9, .86, .74), .4), (.05, .025, .05), sub=3), eye)
    else:
        put(ball(stuff("iris", (.85, .58, .12), .1, .4), (.062, .03, .062), sub=4), eye)
        put(ball(stuff("pupil", (.005, .005, .006), .05), (.034, .025, .034), sub=3), (eye[0], eye[1] - .014, eye[2]))
    tube([(spine(0).x + .015, -.05 * tall, spine(0).z - .02), (spine(.03).x, -high(.03) * thick * .95, spine(.03).z - .06 * tall), (spine(.07 + nose * .08).x, -high(.06) * thick * .98, spine(.06).z - tall * .16)], line, .012, 14, 6)
    if whisk:
        for s, l in ((-1, .75), (1, .6)):
            tube([(spine(.02).x + .04, -.10, .02, .020), (spine(0).x - .22 * l, -.18, .16 * s - .05, .014), (spine(0).x - .30 * l, -.1, .42 * s - .12, .004)], stuff("whisker", tuple(x * .7 for x in back)), n=24)
    put([o for o in bpy.context.scene.objects], turn=(8, 24, 10))


made["char"] = lambda: fish(.27, (.05, .09, .08), (.25, .20, .13), (.80, .11, .03), ("dots", (.88, .52, .30), .030), adipose=True, fin=(.62, .14, .05))
made["trout"] = lambda: fish(.27, (.10, .13, .10), (.56, .56, .50), (.88, .86, .78), ("dots", (.03, .03, .03), .026), adipose=True, fin=(.24, .22, .16))
made["whitefish"] = lambda: fish(.27, (.10, .17, .20), (.70, .76, .78), (.95, .95, .92), None, tail=.46, adipose=True, fin=(.30, .36, .38))
made["burbot"] = lambda: fish(.22, (.09, .06, .03), (.34, .25, .11), (.74, .64, .44), ("blur", (.06, .04, .02)), tail=.18, dorsal=((.38, .46, .10), (.50, .93, .12)), low=((.52, .12), (.66, .11), (.78, .10)), whisk=True)
made["perch"] = lambda: fish(.36, (.07, .11, .03), (.42, .42, .10), (.86, .78, .52), ("bars", (.04, .07, .02), 7), dorsal=((.28, .56, .30), (.60, .74, .18)), spike=True, fin=(.72, .12, .02), tail=.36)
made["grayling"] = lambda: fish(.27, (.10, .12, .15), (.42, .44, .46), (.80, .78, .74), ("line", (.58, .44, .50)), dorsal=((.30, .62, .48),), adipose=True, fin=(.40, .13, .28))
made["zander"] = lambda: fish(.235, (.08, .10, .06), (.42, .43, .30), (.86, .84, .74), ("bars", (.08, .10, .05), 10), nose=.5, dorsal=((.30, .53, .24), (.57, .75, .19)), spike=True, fin=(.30, .28, .16))
made["eel"] = lambda: fish(.125, (.035, .04, .025), (.16, .15, .07), (.78, .68, .38), None, bend=.30, dorsal=((.34, .99, .07),), low=((.45, .06),), eel=True, thick=.85)
made["huchen"] = lambda: fish(.235, (.13, .07, .04), (.56, .28, .15), (.88, .70, .56), ("dots", (.05, .02, .02), .020), nose=.4, adipose=True, fin=(.46, .13, .05), tail=.44)
made["pike"] = lambda: fish(.21, (.06, .10, .03), (.26, .33, .10), (.84, .80, .54), ("dots", (.72, .72, .34), .034), nose=1.0, dorsal=((.70, .86, .24),), low=((.46, .16), (.72, .22)), fin=(.42, .20, .05), bend=.08)
made["waller"] = lambda: fish(.27, (.04, .045, .045), (.15, .15, .13), (.64, .58, .48), ("blur", (.05, .05, .05)), tail=.20, dorsal=((.30, .36, .12),), low=((.40, .10), (.50, .10), (.60, .10), (.70, .10), (.80, .09)), whisk=True, thick=.72, bend=.20)


@thing
def fried():
    fish(.28, (.16, .05, .015), (.42, .18, .045), (.66, .38, .12), ("bars", (.045, .018, .008), 6), cooked=True, fin=(.20, .07, .02), bend=.10)
    put([o for o in bpy.context.scene.objects], (0, 0, .22), (-20, -14, 0), .95)
    put(prop("carved_wooden_plate", 2.75), (0, .45, -.22), (60, 0, 0))
    put(lathe([(.01, -.04), (.30, -.04), (.32, 0), (.30, .04), (.01, .04)], stuff("onion_ring", (.86, .80, .62), .35, soft=.3)), (.70, -.85, -.42), (62, 0, 0))
    sprig((-.60, -.85, -.55), 68, .75)


# ---- Herbs and what is smoked

def green(name, c, **k):
    return stuff(name, c, .55, grain=.30, scale=.9, bump=.15, **k)


def stem(points, mat, r=.03):
    return tube([(*p, r * (1.15 - .7 * i / len(points))) for i, p in enumerate(points)], mat, n=40, seg=8)


@thing
def juniper():
    n = green("needle", (.10, .22, .10))
    b = stuff("berry", (.045, .060, .17), .5, grain=.35, scale=1.5, coat=.2)
    r = random.Random(4)
    main = [(-.75, 0, -.95), (-.30, 0, -.35), (.15, 0, .30), (.35, 0, 1.0)]
    arms = [main, [(-.40, 0, -.48), (.20, -.1, -.35), (.80, -.1, .02)], [(-.10, 0, -.05), (-.50, -.1, .25), (-.72, -.1, .75)], [(.05, 0, .15), (.50, -.05, .32), (.88, 0, .72)]]
    for a in arms:
        stem(a, bark(), .045)
        for p in smooth(a, 34 if a is main else 24)[5:]:
            for k in range(5):
                put(leaf(n, r.uniform(.22, .32), .022, bend=.05, n=4), tuple(p), (r.uniform(-70, 40), r.uniform(-75, 105), 0))
    for a in arms:
        q = smooth(a, 12)
        for p in q[3::2] if a is main else q[4::2]:
            put(ball(b, (r.uniform(.12, .155),) * 3, .05, sub=4), tuple(p + np.array([r.uniform(-.12, .12), -.26, r.uniform(-.14, .08)])))


@thing
def mugwort():
    g, w = green("mug", (.15, .24, .10)), stuff("under_leaf", (.42, .48, .36), .7, grain=.2)
    r = random.Random(2)
    red_ = stuff("stem_red", (.30, .10, .07), .6)
    main = [(-.15, 0, -1.25), (.05, 0, -.4), (0, 0, .4), (.12, 0, 1.2)]
    stem(main, red_, .045)
    for i, p in enumerate(smooth(main, 13)[1:-1]):
        s = 1 if i % 2 else -1
        for k, (t, l) in enumerate(((52, .62), (78, .46), (28, .48), (100, .30))):
            put(leaf(g if k != 1 else w, l * (1.25 - i * .06), .085, 4, .45, .25), tuple(p), (r.uniform(-25, 5), s * t, 0))
    for p in smooth(main, 40)[24:]:
        for k in range(3):
            put(ball(stuff("bud", (.56, .46, .26), .7, grain=.3), (.045, .045, .06), sub=2), tuple(p + np.array([r.uniform(-.17, .17), -.06, r.uniform(-.05, .05)])))


@thing
def xrose():
    petal = stuff("petal", (.93, .90, .84), .5, soft=.35, grain=.05)
    g = green("hellebore", (.06, .17, .06), coat=.3)
    for t in (-150, -115, 115, 150, 60, -70):
        put(leaf(g, 1.25, .24, 9, .12, .10), (0, .22, -.10), (-10, t, 0))
    stem([(0, .1, 0), (.05, .15, -.7), (-.12, .1, -1.35)], green("stalk", (.30, .30, .12)), .06)
    for i in range(5):
        put(leaf(petal, .88, .43, bend=.10, fold=-.10, tip=.80), (0, -.02 * i, 0), (-14, i * 72 + 8, 0))
    r = random.Random(1)
    for i in range(46):
        a, l = r.uniform(0, 360), r.uniform(.20, .36)
        q = [tube([(0, 0, 0), (0, -.06, l)], stuff("thread", (.80, .78, .42), .5), .010, 5, 5), put(ball(stuff("pollen", (.95, .62, .06), .5), (.028, .028, .045), sub=2), (0, -.06, l))]
        put(q, (0, -.16, 0), (r.uniform(0, 45), a, 0))
    put(ball(green("carpel", (.35, .45, .12)), (.10, .10, .10), .2, sub=3), (0, -.18, 0))


@thing
def resin():
    put(slab([(-.95, -.75), (.72, -.90), (.95, .55), (.35, .92), (-.70, .80)], bark(), .30, .06), turn=(0, 0, 0))
    amber = stuff("amber", (.95, .36, .03), .08, coat=1, soft=.5, grain=.12)
    for x, z, s, k in ((-.25, .25, .34, 1), (.12, -.05, .42, 2), (.05, -.48, .28, 3), (.45, .30, .20, 4), (-.42, -.25, .18, 5)):
        put(ball(amber, (s, s * .7, s * 1.15), .25, 1.2, k), (x, -.18, z))
    tube([(.10, -.24, -.30, .16), (.06, -.26, -.80, .10), (.05, -.26, -1.05, .13), (.05, -.26, -1.20, .01)], amber, n=30, seg=20)


def bundle(mat, n=9, long=1.7, wide=.28, tie=None, **k):
    r = random.Random(6)
    for i in range(n):
        t = (i / (n - 1) - .5) * 2
        put(leaf(mat[i % len(mat)], long * r.uniform(.88, 1.08), wide * r.uniform(.85, 1.15), bend=.08, wave=.015, **k), (t * .10, -.05 * (n / 2 - abs(i - n / 2)), -.95), (r.uniform(-8, 8), t * 34, 0))
    tube([(-.02, 0, -1.40, .12), (0, 0, -.92, .15), (0, 0, -.60, .13)], mat[0], n=16)
    cord((0, -.03, -.84), .185, tie or rope(), 4, .038)


@thing
def tobacco():
    bundle([stuff("tob1", (.40, .17, .045), .6, grain=.4, scale=.6, bump=.4), stuff("tob2", (.29, .11, .03), .6, grain=.4, scale=.6, bump=.4), stuff("tob3", (.52, .25, .07), .6, grain=.4, scale=.6, bump=.4)], 7, 1.95, .40)


@thing
def sage():
    bundle([stuff("sage1", (.30, .37, .27), .85, grain=.2, bump=.4), stuff("sage2", (.42, .48, .37), .85, grain=.2, bump=.4), stuff("sage3", (.22, .30, .20), .85, grain=.2, bump=.4)], 15, 1.35, .15, tie=red())


@thing
def coltsfoot():
    y, g = stuff("ray", (.98, .62, .03), .5, soft=.2), green("hoof", (.20, .34, .10))
    s = stuff("scale_stalk", (.46, .26, .14), .7, grain=.3)
    hoof = [(.0, -.55)] + [(math.sin(a) * (.62 + .06 * math.cos(a * 9)), .62 * -math.cos(a) * (1 if math.cos(a) < 0 else .8)) for a in np.linspace(.45, 5.83, 60)]
    for x, z, t, k in ((-.62, -.45, 24, 1.0), (.68, -.60, -30, .9)):
        put(slab(hoof, g, .05, .02, True), (x, .3, z), (-14, t, 0), k)
        for a in (-60, -28, 0, 28, 60):
            put(tube([(0, 0, 0, .022), (0, -.02, .5, .006)], stuff("vein", (.45, .55, .28)), n=6, seg=6), (x + .1 * (x < 0), .25, z - .4 * k), (-14, t + a, 0), k)
    for x, z, t in ((-.32, .55, -14), (.42, .72, 12), (.06, .10, 4)):
        stem([(x, 0, z), (x * .6, .05, z - .7), (0, .1, -1.35)], s, .075)
        parts = []
        for i in range(44):
            parts += put(leaf(y, .40 - .06 * (i % 2), .032, bend=.12, n=5), (0, -.02 - .03 * (i % 2), 0), (-12 + 16 * (i % 2), i * 360 / 44, 0))
        parts.append(put(ball(stuff("disc", (.86, .40, .02), .7, grain=.5, scale=3, bump=.8), (.14, .07, .14), .1, sub=4), (0, -.07, 0)))
        put(parts, (x, -.10, z), (-10, 0, t))


@thing
def witchleaf():
    m = [stuff("witch1", (.10, .20, .09), .4, grain=.35, bump=.2, coat=.3), stuff("witch2", (.17, .07, .19), .4, grain=.35, bump=.2, coat=.3)]
    stem([(0, .1, -1.35), (.05, .1, -.7), (0, .05, -.25)], stuff("witch_stem", (.24, .05, .16), .5), .06)
    for i, (t, l) in enumerate(((0, 1.35), (-34, 1.20), (34, 1.20), (-70, .98), (70, .98), (-108, .66), (108, .66))):
        put(leaf(m[i in (3, 4, 0)], l, .17, 9, .22, .12), (0, -.02 * (6 - i), -.25), (-4, t, 0))
    for x, z in ((-.10, -.22), (.10, -.20), (0, -.33)):
        put(ball(stuff("nightberry", (.02, .01, .04), .06, coat=1), (.11,) * 3, sub=4), (x, -.24, z))


def clay_pipe(at=(0, 0, 0), size=1.0, herb=None):
    clay, soot = stuff("white_clay", (.84, .76, .62), .45, grain=.12, scale=.8, coat=.3), stuff("soot", (.05, .03, .02), .9)
    before = set(bpy.context.scene.objects)
    put(lathe([(.10, -.42), (.20, -.36), (.29, -.12), (.31, .15), (.27, .42), (.21, .42), (.23, .2)], clay), (-.85, 0, 0), (0, -10, 0))
    put(lathe([(.265, .415), (.275, .43), (.21, .425)], stuff("burnt_rim", (.24, .13, .07), .7)), (-.85, 0, 0), (0, -10, 0))
    put(ball(clay, (.09, .09, .12), sub=3), (-.79, 0, -.46))
    tube([(-.84, 0, -.32, .13), (-.62, 0, -.30, .095), (0, 0, -.08, .072), (.75, 0, .18, .058), (1.35, 0, .34, .055)], clay, n=50)
    tube([(1.28, 0, .322, .062), (1.40, 0, .352, .058)], stuff("mouth", (.42, .15, .06), .4), n=6)
    if herb:
        put(ball(herb, (.21, .21, .10), .5, 5, 3), (-.92, 0, .42))
    else:
        put(lathe([(.01, 0), (.22, 0)], soot), (-.91, 0, .36), (0, -10, 0))
    return put([o for o in bpy.context.scene.objects if o not in before], at, (0, 0, 0), size)


@thing
def pipe():
    clay_pipe()
    put([o for o in bpy.context.scene.objects], turn=(14, -12, 0))


def smoked(mat):
    def go():
        clay_pipe(herb=mat())
        r = random.Random(3)
        for i in range(5):
            put(ball(stuff("ember", (1, .10, .01), glow=2.5), (.045,) * 3, sub=2), (-.92 + r.uniform(-.13, .13), -.06 + r.uniform(-.1, .05), .50))
        put([o for o in bpy.context.scene.objects], turn=(14, -12, 0))
    return go


for k, m in {"juniper": lambda: stuff("f1", (.10, .22, .10), .8, grain=.5), "mugwort": lambda: stuff("f2", (.34, .38, .20), .8, grain=.5), "resin": lambda: stuff("f3", (.95, .36, .03), .2, coat=1), "xrose": lambda: stuff("f4", (.90, .86, .78), .6, grain=.2),
             "tobacco": lambda: stuff("f5", (.40, .17, .045), .8, grain=.6), "coltsfoot": lambda: stuff("f6", (.95, .58, .03), .7, grain=.4), "sage": lambda: stuff("f7", (.42, .50, .38), .8, grain=.4), "witchleaf": lambda: stuff("f8", (.24, .06, .28), .7, grain=.5)}.items():
    made["pipe_" + k] = smoked(m)


@thing
def root():
    skin = stuff("root_skin", (.50, .27, .11), .85, grain=.5, scale=.7, bump=.9)
    tube([(0, 0, .75, .20), (.03, 0, .45, .34), (0, 0, 0, .27), (-.10, 0, -.50, .15), (.05, 0, -1.0, .07), (.22, 0, -1.35, .008)], skin, n=60, seg=26)
    for p in ([(.10, -.1, .25, .13), (.50, -.15, -.10, .10), (.62, -.1, -.60, .05), (.85, 0, -.90, .006)], [(-.10, -.1, .15, .12), (-.48, -.1, -.10, .09), (-.72, 0, -.55, .04), (-.62, 0, -.95, .006)], [(-.05, -.15, -.30, .08), (.22, -.2, -.65, .05), (.42, -.1, -1.15, .006)], [(-.14, -.1, -.55, .06), (-.35, -.1, -.95, .035), (-.32, 0, -1.30, .005)]):
        tube(p, skin, n=36)
    for i in range(6):
        put(put(ball(skin, (.30, .28, .035), .1, sub=3), (0, 0, 0)), (.01 * i, 0, .30 + i * .075), (0, 3 * (-1) ** i, 0), 1 - .03 * i)
    g = green("root_leaf", (.20, .34, .08))
    for t in (-42, -16, 10, 38):
        put(leaf(g, .75, .15, 6, .2, .2), (0, -.02, .78), (-8, t, 0))


# ---- Tools, and what hangs on the tree

@thing
def whetstone():
    put(slab([(-1.1, -.22), (1.1, -.22), (1.1, .22), (-1.1, .22)], stuff("hone", (1.1, 1.2, 1.3), .7, tex="slate", scale=1.4, bump=.4, grain=.2), .62, .05), turn=(26, -24, 12))
    put(slab([(-.95, -.225), (.6, -.225), (.6, .23), (-.95, .23)], stuff("oiled", (.55, .65, .72), .2, tex="slate", scale=1.4, coat=1), .34, .03), (-.02, -.02, .02), (26, -24, 12))
    for x in (.62, .74):
        put(tube([(.0, -.34, -.25), (0, .34, -.25), (0, .34, .25), (0, -.34, .25), (0, -.34, -.25)], leather(), .045, 60, 8), turn=(0, 0, 0)).matrix_world = Euler([math.radians(a) for a in (26, -24, 12)]).to_matrix().to_4x4() @ Matrix.Translation((x, 0, 0))


def candle_(at=(0, 0, 0), h=1.6, r=.22, lit=True, mat=None, seed=1):
    m = mat or wax()
    k = random.Random(seed)
    parts = [lathe([(r * 1.02, 0), (r, .04), (r * .98, h - .06), (r * .88, h), (r * .5, h - .05), (.01, h - .06)], m)]
    for i in range(6):
        a, l = k.uniform(0, 6.28), k.uniform(.2, .6) * h * .6
        parts.append(tube([(r * math.cos(a), r * math.sin(a), h - .02, .03), (r * 1.06 * math.cos(a), r * 1.06 * math.sin(a), h - l * .6, .035), (r * 1.06 * math.cos(a), r * 1.06 * math.sin(a), h - l, .05), (r * math.cos(a), r * math.sin(a), h - l - .07, .005)], m, n=20))
    parts.append(tube([(0, 0, h - .1), (.01, 0, h + .10)], ink(), .018, 8, 6))
    if lit:
        parts.append(put(lathe([(.012, 0), (.075, .10), (.085, .18), (.05, .33), (.004, .52)], flame()), (0, 0, h + .05), size=r / .2))
        parts.append(put(lathe([(.01, 0), (.035, .08), (.03, .16), (.004, .26)], stuff("core", (1, .88, .55), glow=9)), (0, -.075, h + .07), size=r / .2))
    return put(parts, at)


@thing
def candle():
    candle_(h=1.7, r=.30)
    put(lathe([(.315, 0), (.325, .02), (.325, .16), (.315, .18)], red()), (0, 0, .55))
    put(slab([(-.045, -.20), (.045, -.20), (.045, .04), (.13, .04), (.13, .12), (.045, .12), (.045, .24), (-.045, .24), (-.045, .12), (-.13, .12), (-.13, .04), (-.045, .04)], gold(), .05, .01), (0, -.33, 1.08))
    lathe([(.60, -.10), (.68, -.06), (.70, .02), (.62, 0), (.30, -.03)], brass())
    tube([(.62, 0, -.05), (.98, 0, -.02), (1.0, 0, .26), (.66, 0, .0)], brass(), .045, 40)
    put([o for o in bpy.context.scene.objects], turn=(14, 0, 0))


@thing
def candles():
    for i, (x, y, h) in enumerate(((-.78, .1, .75), (-.48, -.15, 1.0), (-.18, .15, .62), (.10, -.12, 1.25), (.38, .15, .82), (.64, -.15, .55), (.90, .1, 1.05))):
        candle_((x, y, -.6), h, .16, i == 3, [wax(), stuff("old_wax", (.72, .50, .24), .5, soft=.4)][i % 2], i)
        for k in range(i % 3 + 2):
            put(tube([(-.09, 0, 0), (.09, 0, .02)], ink(), .010, 4, 5), (x, y - .162, -.45 + k * .07))
    put([o for o in bpy.context.scene.objects], turn=(12, 0, 0))


@thing
def tapers():
    for i, t in enumerate((-22, -8, 7, 21)):
        put(candle_(h=1.65, r=.10, mat=[red(), wax()][i % 2], seed=i), (0, .06 * i, -.9), (0, t, 0))
    cord((0, .08, -.42), .30, stuff("ribbon", (.05, .20, .08), .4), 2, .06)


@thing
def hook():
    s = stuff("bright_hook", (.70, .72, .76), .2, 1)
    tube([(.12, 0, 1.05), (.12, 0, .2), (.10, 0, -.55), (-.22, 0, -.98), (-.62, 0, -.72), (-.66, 0, -.30, )], s, .062, 80)
    put(lathe([(.10, 0), (.06, .10), (.004, .36)], s), (-.655, 0, -.34), (0, 8, 0))
    put(lathe([(.045, 0), (.004, .26)], s), (-.60, 0, -.28), (0, 158, 0))
    put(tube([(.11 * math.cos(a), 0, .11 * math.sin(a)) for a in np.linspace(0, math.tau, 17)], s, .035, 40, 8), (.12, 0, 1.14))
    tube([(.12, 0, 1.22), (.30, 0, 1.55), (.75, .1, 1.35), (.95, .1, .70), (.70, .1, .10), (1.0, .1, -.50), (.80, .1, -1.0)], linen(), .024, 90, 8)
    cord((.12, 0, .55), .085, red(), 9, .026)
    for t, c in ((14, (.32, .12, .04)), (30, (.62, .36, .12)), (-8, (.10, .07, .05))):
        put(leaf(stuff("feather" + str(t), c, .7, grain=.4), .75, .085, bend=.1), (.12, -.08, .62), (0, 180 + t, 0))


@thing
def horseshoe():
    p = [(math.sin(a) * (.80 - .10 * max(-math.cos(a), 0)), math.cos(a) * .95) for a in np.linspace(-2.55, 2.55, 50)]
    q = [(x * .60, z * .62 + .0) for x, z in p]
    put(slab(p + q[::-1], dark(), .20, .035), turn=(0, 14, 0))
    for a in (-2.1, -1.6, -1.1, 1.1, 1.6, 2.1):
        put(slab([(-.05, -.07), (.05, -.07), (.05, .07), (-.05, .07)], steel(), .16, .02), (math.sin(a) * .64, -.08, math.cos(a) * .77), (0, math.degrees(a), 0)).matrix_world = Euler((0, math.radians(14), 0)).to_matrix().to_4x4() @ Matrix.LocRotScale(V((math.sin(a) * .64, -.08, math.cos(a) * .77)), Euler((0, a, 0)), None)
    for x, z in ((-.40, -.80), (.40, -.80), (0, .80)):
        o = put(lathe([(.09, 0), (.08, .10), (.02, .22)], steel()), (0, 0, 0), (90, 0, 0))
        o.matrix_world = Euler((0, math.radians(14), 0)).to_matrix().to_4x4() @ Matrix.Translation((x * .95, -.08, z)) @ o.matrix_world


@thing
def chart():
    v, f = [], []
    n = 40
    for i in range(n + 1):
        t = i / n * 2 - 1
        x = t * 1.05
        y = -.10 * math.sin(t * 5)
        for z in np.linspace(-.72, .72, 9):
            v.append((x + .02 * math.sin(z * 9), y, z + .02 * math.sin(t * 11)))
    for i in range(n):
        f += [(i * 9 + k, i * 9 + k + 1, i * 9 + k + 10, i * 9 + k + 9) for k in range(8)]
    mesh(v, f, paper(), solid=.02)
    surf = lambda x: -.10 * math.sin(x / 1.05 * 5) - .03
    for s in (-1, 1):
        tube([(s * 1.10, -.05, -.78), (s * 1.10, -.05, .78)], paper(), .14, 20, 24)
        for z in (-.79, .79):
            put(lathe([(.09, 0), (.10, .12), (.05, .20)], wood()), (s * 1.10, -.05, z), (180 if z < 0 else 0, 0, 0))
    road = [(-.85, -.45), (-.45, -.20), (-.20, .10), (.25, .05), (.50, .35), (.80, .42)]
    tube([(x, surf(x), z) for x, z in road], red(), .022, 60, 6)
    for x, z in ((-.60, .28), (-.35, .45), (.35, -.35), (.60, -.22), (.72, -.45)):
        put(slab([(-.13, 0), (0, .24), (.13, 0)], stuff("map_green", (.13, .22, .09), .8), .03, .005), (x, surf(x), z - .1))
    for x, z in ((-.05, -.42), (.02, .42)):
        put(slab([(-.17, 0), (-.04, .24), (.04, .14), (.09, .19), (.20, 0)], stuff("map_rock", (.26, .16, .11), .8), .03, .005), (x, surf(x), z - .1))
    put(slab(ring(4, .13, .04), gold(), .03, .005), (.82, surf(.82) - .02, .44))
    put([o for o in bpy.context.scene.objects], turn=(-10, -9, 0))


@thing
def apples():
    for x, y, z, t in ((-.52, .15, -.25, -14), (.52, .1, -.25, 16), (0, -.25, -.36, 4), (.02, .1, .42, -8)):
        put(prop("food_apple_01", 1.05), (x, y, z), (6, t, 60 * x))
    g = green("apple_leaf", (.13, .28, .06))
    put(leaf(g, .55, .15, bend=.2), (.06, .05, .92), (-10, 62, 0))


@thing
def brass_star():
    for i in range(8):
        l = 1.15 if i % 2 == 0 else .72
        a = math.radians(i * 45)
        w = .17
        c, s = math.cos(a), math.sin(a)
        at = lambda x, z: (x * c + z * s, z * c - x * s)
        pts = [at(0, l), at(w, .22), at(0, 0), at(-w, .22)]
        v = [(p[0], 0, p[1]) for p in pts] + [(*[(at(0, .30))[0]], -.16, at(0, .30)[1]), (0, -.16, 0)]
        mesh(v, [(0, 1, 4), (0, 4, 3), (1, 2, 5, 4), (3, 4, 5, 2)], gold(), smooth=False, solid=.02)
    put(ball(gold(), (.13, .09, .13), sub=4), (0, -.17, 0))
    put(tube([(.10 * math.cos(a), 0, .10 * math.sin(a)) for a in np.linspace(0, math.tau, 17)], brass(), .025, 40, 8), (0, 0, 1.22))


@thing
def straws():
    s = stuff("straw", (.92, .62, .20), .45, grain=.25, scale=1.5)
    for i in range(12):
        for d in (-.05, 0, .05):
            put(tube([(d, -.006 * i, -1.1 + abs(d) * 2), (d * .4, -.006 * i, 0), (d, -.006 * i, 1.1 - abs(d) * 2)], s, .030, 14, 8, flat=.5), turn=(0, i * 15, 0))
    for r in (.34, .72):
        for i in range(12):
            a = i * math.tau / 12
            put(ball(red(), (.05, .05, .05), sub=3), (r * math.sin(a), -.08, r * math.cos(a)))
        tube([(r * math.sin(a), -.08 + .02 * math.cos(a * 12), r * math.cos(a)) for a in np.linspace(0, math.tau, 60)], red(), .020, 160, 6)


@thing
def wafers():
    w = stuff("wafer", (.92, .72, .42), .65, grain=.14, scale=.8, bump=.15, soft=.15)
    for x, y, z, t in ((-.48, .25, .30, -12), (.52, .15, .22, 14), (0, -.12, -.28, 2)):
        parts = [put(lathe([(.01, -.06), (.70, -.06), (.74, 0), (.70, .06), (.01, .06)], w), (0, 0, 0), (90, 0, 0)),
                 put(tube([(.60 * math.cos(a), -.07, .60 * math.sin(a)) for a in np.linspace(0, math.tau, 41)], w, .028, 80, 6)),
                 put(slab(ring(8, .46, .20), w, .10, .03), (0, -.05, 0)), put(ball(w, (.12, .06, .12), sub=3), (0, -.10, 0))]
        for i in range(16):
            a = i * math.tau / 16
            parts.append(put(ball(w, (.035,) * 3, sub=2), (.52 * math.cos(a), -.065, .52 * math.sin(a))))
        put(parts, (x, y, z), (-8, t, x * 20))


@thing
def nuts():
    from mathutils import noise
    for x, y, z, t, s in ((-.48, .1, -.22, 20, 1), (.50, 0, -.26, -25, 2), (.02, -.05, .42, 5, 3)):
        o = ball(gold(), (1, 1, 1), 0, sub=6)
        for v in o.data.vertices:
            c = v.co
            d = .06 * abs(noise.noise(c * 4 + V((s * 5, 0, 0)))) + .035 * noise.noise(c * 9 + V((0, s, 0)))
            seam = max(0, 1 - abs(c.x) * 9)
            v.co = c * (.50 * (1 - d * 2.2 + seam * .09))
            v.co.z *= 1.12 + .10 * (c.z > .9)
        put(o, (x, y, z), (0, t, 24))
    tube([(.02, -.05, .98), (.15, 0, 1.25), (-.12, 0, 1.30), (.02, -.05, .98)], red(), .03, 50, 8)


@thing
def roses():
    p = stuff("rose_paper", (.66, .02, .03), .75, grain=.12, scale=.7)
    w = stuff("rose_white", (.90, .84, .72), .75, grain=.08)
    for x, z, m, k in ((-.42, .15, p, 1.0), (.48, .30, w, .82), (.15, -.50, p, .85)):
        parts = []
        for row, (n, l, tilt) in enumerate(((7, .60, -62), (6, .50, -44), (5, .40, -28), (4, .30, -14), (3, .22, -5))):
            for i in range(n):
                parts += put(leaf(m, l, l * .48, bend=-.35, fold=-.25, tip=.85, n=10), (0, -.09 * row, 0), (90 + tilt - 14, 0, 0))[:1]
                parts[-1].matrix_world = Matrix.Translation((0, -.05 * row, 0)) @ Matrix.Rotation((i + row * .5) * math.tau / n, 4, "Y") @ Matrix.Rotation(math.radians(8 + row * 14), 4, "X") @ Matrix.Identity(4)
        parts.append(put(ball(m, (.08, .10, .08), .3, 4, 1, 3), (0, -.26, 0)))
        put(parts, (x, 0, z), (6, 0, -x * 16), k * 1.12)
    g = stuff("paper_leaf", (.07, .20, .08), .75, grain=.15)
    for x, z, t in ((-.75, -.25, -110), (.85, -.10, 105), (-.15, .65, 15), (.55, -.80, 130), (-.35, -.75, -150)):
        put(leaf(g, .62, .16, bend=.1), (x * .7, .2, z * .7), (-5, t, 0))


@thing
def beads():
    c = [stuff(f"bead{i}", q, .06, coat=1, grain=.05) for i, q in enumerate(((.60, .01, .02), (.02, .12, .45), (.90, .50, .03), (.02, .30, .12), (.80, .82, .86)))]
    line = smooth([(-1.0, 0, .75), (-.9, -.05, 0), (-.35, -.1, -.55), (.35, -.1, -.40), (.80, 0, .10), (.35, .1, .55), (-.25, .1, .35), (-.15, 0, -.05), (.45, -.15, -.95), (1.05, -.1, -.80)], 400)
    d, last = 0, line[0]
    i = 0
    for q in line:
        if np.linalg.norm(q - last) > .235:
            put(ball(c[i % 5], (.125 if i % 3 else .15,) * 3, sub=4), tuple(q))
            last, i = q, i + 1
    tube([tuple(q) for q in line[::12]], linen(), .02, 200, 6)


@thing
def ore():
    rock(stuff("ore_rock", (.22, .21, .23), .8, tex="rock_vein", scale=1.0, bump=.8, grain=.3), (1.0, .8, .85), 5, 20)
    s = stuff("native", (.90, .92, .97), .16, 1, grain=.1)
    r = random.Random(8)
    for i in range(30):
        a, b = r.uniform(-1.1, 1.1), r.uniform(-.9, 1.0)
        d = V((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b)))
        k = r.uniform(.05, .17)
        put(rock(s, (k * r.uniform(.7, 1.6), k, k), i, 9), tuple(V((d.x, d.y * .8, d.z * .85)) * .86), (r.uniform(0, 90), r.uniform(0, 90), 0))


@thing
def coins():
    r = random.Random(3)
    def coin(m, at, t):
        q = [put(lathe([(.01, -.04), (.40, -.04), (.42, -.02), (.42, .02), (.40, .04), (.36, .04), (.35, .025), (.01, .025)], m))]
        q.append(put(slab(ring(4, .22, .07), m, .035, .008), (0, 0, .035), (90, 0, 0)))
        put(q, at, t)
    for i in range(6):
        coin(gold(), (-.38 + r.uniform(-.04, .04), 0, -.55 + i * .085), (r.uniform(-3, 3), r.uniform(-3, 3), 40 * i))
    for i in range(3):
        coin(silver(), (.50 + r.uniform(-.04, .04), .05, -.55 + i * .085), (r.uniform(-3, 3), r.uniform(-3, 3), 40 * i))
    coin(gold(), (.20, -.55, -.32), (62, 14, 0))
    coin(silver(), (-.30, -.75, -.52), (10, -6, 20))
    put([o for o in bpy.context.scene.objects], turn=(24, 0, 0))


@thing
def smudge():
    sage()
    for i in range(13):
        a = math.radians((i / 6 - 1) * 30)
        put(ball(stuff("ember", (1, .10, .01), glow=2.5), (.045, .045, .08), .3, sub=2), (1.24 * math.sin(a), -.24, -.95 + 1.24 * math.cos(a)), (0, math.degrees(a), 0))
    put([o for o in bpy.context.scene.objects], turn=(0, 28, 0))


@thing
def snare():
    w = stuff("wire", (.62, .36, .20), .3, 1)
    put(tube([(.62 * math.cos(a), 0, .70 * math.sin(a)) for a in np.linspace(-1.5, 4.72, 40)], w, .038, 140, 8), (-.15, 0, .15))
    put(tube([(.09 * math.cos(a), 0, .09 * math.sin(a)) for a in np.linspace(0, math.tau, 17)], w, .035, 40, 8), (-.12, 0, -.58))
    tube([(-.12, 0, -.50), (.25, 0, -.70), (.80, 0, -.62)], w, .035, 40, 8)
    put(tube([(0, 0, -1.0, .13), (0, 0, .5, .12), (0, 0, .95, .10)], bark(), n=20), (.86, .05, -.30), (0, 8, 0))
    put(lathe([(.12, 0), (.01, .40)], pale()), (.72, .05, -1.26), (180, 0, 0))
    cord((.845, .05, -.62), .15, rope(), 5, .035)


# ---- What he keeps

@thing
def broken():
    m = stuff("chain_rust", (.40, .30, .26), .6, .8, "rust", 1.4, bump=.6)
    link = lambda cut=False: tube([(.20 * math.cos(a), 0, .34 * math.sin(a)) for a in np.linspace(.9 if cut else 0, 6.0 if cut else math.tau, 33)], m, .078, 70, 12)
    for i in range(5):
        put(put(link(i == 4), turn=(0, 0, 14 if i % 2 else 78)), (-.88 + .40 * i, 0, .72 - .34 * i), (0, 130, 0))


@thing
def half():
    top = [(-.80, 1.1), (.80, 1.1), (.78, .1)]
    r = random.Random(4)
    torn = [(x, -.28 + .22 * math.sin(x * 5) + r.uniform(-.09, .09)) for x in np.linspace(.76, -.76, 26)]
    put(slab(top + torn, paper(), .03, .005), turn=(0, -8, 0))
    burnt = stuff("burnt", (.035, .018, .010), .95)
    line = smooth([(x, -.02, z) for x, z in torn], 60)
    put(tube([(*p, .035 + .025 * math.sin(i * 1.7)) for i, p in enumerate(line)], burnt, n=120, seg=8, flat=.5), turn=(0, -8, 0))
    for i in range(6):
        z = .86 - i * .16
        n = 9 if i else 5
        put(tube([(-.62 + (1.22 * (n / 9)) * k / 40, -.022, z + .022 * math.sin(k * 1.9) * (1 + .5 * math.sin(k * .7))) for k in range(41)], ink(), .010, 160, 5), turn=(0, -8, 0))
    put(put(ball(stuff("seal", (.50, .015, .015), .3, coat=.6), (.17, .05, .17), .18, 2, 1, 4), (.52, -.04, .22)), turn=(0, -8, 0))
    for x, z in ((-.35, -.75), (.10, -.92), (.42, -.70)):
        put(slab(ring(5, .07, .04), burnt, .02, .003), (x, 0, z), (0, x * 200, 0))


@thing
def ledger():
    cover = leather()
    for y in (-.23, .23):
        put(slab([(-.80, -1.05), (.80, -1.05), (.80, 1.05), (-.80, 1.05)], cover, .07, .03), (0, y, 0))
    put(slab([(-.74, -.98), (.73, -.98), (.73, .98), (-.74, .98)], stuff("pages", (.80, .66, .42), .9, grain=.3, scale=3), .38, .01))
    tube([(-.80, 0, -1.05), (-.80, 0, 1.05)], cover, .245, 8, 20)
    for z in (-.65, 0, .65):
        put(tube([(-.80, 0, z - .001), (-.80, 0, z + .001)], cover, .27, 4, 20))
        put(slab([(-.95, -.05), (.55, -.05), (.60, 0), (.55, .05), (-.95, .05)], dark(), .03, .01), (.10, -.275, z))
    for x in (-.62, .68):
        for z in (-.92, .92):
            put(ball(brass(), (.06, .04, .06), sub=3), (x, -.28, z))
    put(slab([(-.05, -.30), (.05, -.30), (.05, .05), (.17, .05), (.17, .14), (.05, .14), (.05, .32), (-.05, .32), (-.05, .14), (-.17, .14), (-.17, .05), (-.05, .05)], brass(), .04, .01), (.02, -.29, .32))
    put(slab([(.60, -.10), (.98, -.10), (.98, .10), (.60, .10)], dark(), .56, .03), (0, 0, 0))
    put([o for o in bpy.context.scene.objects], turn=(10, 0, 26))


@thing
def hunthorn():
    h = stuff("blow_horn", (.38, .20, .09), .28, grain=.6, scale=.35, coat=.7)
    p = [(-1.05, 0, .62, .36), (-.70, 0, .05, .30), (-.10, 0, -.42, .22), (.55, 0, -.38, .14), (.95, 0, .05, .08), (1.08, 0, .40, .05)]
    tube(p, h, n=70, seg=30)
    q = smooth(p, 70)
    for a, b, m in ((0, 7, brass()), (30, 34, brass()), (62, 69, brass())):
        tube([(*r[:3], r[3] * 1.10) for r in q[a:b + 1]], m, n=20, seg=30)
    d = V((q[0] - q[3])[:3]).normalized()
    o = lathe([(.01, 0), (.30, .01)], stuff("inside", (.03, .015, .01), .9))
    o.matrix_world = Matrix.Translation(V(q[0, :3]) + d * .012) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    tube([(-.35, 0, -.05), (-.55, .1, .70), (.10, .15, 1.05), (.70, .1, .70), (.93, 0, .12)], leather(), .045, 80, 8)
    put([o for o in bpy.context.scene.objects], turn=(0, 0, -20))


@thing
def bishop():
    put(tube([(.72 * math.cos(a), 0, .72 * math.sin(a), .11 + .07 * max(math.sin(a), 0) ** 3) for a in np.linspace(0, math.tau, 49)], gold(), n=140, seg=20, flat=1.5), (0, 0, -.25))
    lathe_ = lathe([(.16, 0), (.34, .12), (.38, .26), (.33, .28)], gold(), 8)
    put(lathe_, (0, 0, .45))
    put(lathe([(.33, 0), (.35, .05), (.22, .20), (.01, .21)], stuff("amethyst", (.22, .02, .42), .03, coat=1), 8), (0, 0, .70)).data.polygons.foreach_set("use_smooth", [False] * 34)
    for i in range(8):
        a = i * math.tau / 8 + .2
        put(ball(gold(), (.045, .045, .09), sub=3), (.33 * math.cos(a), .33 * math.sin(a), .73))
    for s in (-1, 1):
        put(slab([(-.03, -.10), (.03, -.10), (.03, .02), (.08, .02), (.08, .07), (.03, .07), (.03, .14), (-.03, .14), (-.03, .07), (-.08, .07), (-.08, .02), (-.03, .02)], silver(), .04, .008), (s * .52, -.20, .30), (0, s * 48, 0))
    put([o for o in bpy.context.scene.objects], turn=(22, -12, 24))


@thing
def father():
    fit(model("people/percht_reaver.gltf", ["percht_reaver_mask", "percht_reaver_mask_teeth", "percht_reaver_mask_tongue", "minotaur_horns"]), 2.3)


@thing
def marta():
    """Limewood, a woman's face: carved out of a flattened ball."""
    lime = stuff("limewood", (.80, .50, .24), .45, tex="plank", scale=.9, bump=.3, coat=.4)
    o = ball(lime, (1, 1, 1), 0, sub=6)
    bump_ = lambda x, z, a, b, w, h: math.exp(-(((x - a) / w) ** 2 + ((z - b) / h) ** 2))
    for v in o.data.vertices:
        x, y, z = v.co
        w = .74 * (1 - .24 * max(-z, 0) ** 1.5)
        X, Z = x * w, z * 1.0
        Y = -.42 * max(-y, 0) ** .8 if y < 0 else 0
        s = abs(X)
        Y -= .20 * bump_(X, Z, 0, .02, .075, .26) * (1 + .5 * (Z < .05)) + .10 * bump_(X, Z, 0, -.16, .10, .07)
        Y += .13 * bump_(s, Z, .27, .16, .15, .085)
        Y -= .055 * bump_(s, Z, .27, .30, .20, .045) + .05 * bump_(s, Z, .36, -.12, .16, .13)
        Y -= .075 * bump_(X, Z, 0, -.41, .15, .035) + .07 * bump_(X, Z, 0, -.50, .11, .035)
        Y += .05 * bump_(X, Z, 0, -.455, .16, .014)
        Y -= .06 * bump_(X, Z, 0, -.72, .13, .10)
        v.co = V((X, Y, Z))
    for s in (-1, 1):
        put(ball(stuff("eye_hole", (.012, .008, .006), .9), (.115, .03, .048), sub=4), (s * .27, -.255, .165), (0, -s * 6, 0))
        tube([(s * .10, -.385, .34), (s * .27, -.40, .40), (s * .46, -.30, .33)], stuff("brow_paint", (.12, .05, .025), .7), .017, 24, 6)
        put(ball(stuff("cheek", (.72, .20, .10), .6), (.11, .015, .085), sub=3), (s * .37, -.375, -.13), (0, 0, s * 32))
        tube([(s * .72, 0, .15), (s * 1.02, .05, .32), (s * 1.10, .1, .05), (s * 1.02, .1, -.30)], leather(), .04, 30, 8, flat=.5)
    tube([(-.13, -.462, -.452), (0, -.475, -.462), (.13, -.462, -.452)], stuff("lip_paint", (.40, .05, .04), .5), .020, 16, 6)
    put([o for o in bpy.context.scene.objects], turn=(0, 0, 14))


# ---- The light, the picture

def shoot(name, out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    rng.seed(3)
    made[name]()
    bpy.context.view_layer.update()
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    tilt = math.radians(12)
    turn = Euler((math.radians(90) - tilt, 0, 0)).to_matrix()
    dep = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in sc.objects:
        if o.type == "MESH":
            e = o.evaluated_get(dep)
            m = e.to_mesh()
            a = np.empty(len(m.vertices) * 3)
            m.vertices.foreach_get("co", a)
            w = np.array(o.matrix_world)
            pts.append(a.reshape(-1, 3) @ w[:3, :3].T + w[:3, 3])
    p = np.vstack(pts) @ np.array(turn)
    lo, hi = p.min(0), p.max(0)
    mid, big = (lo + hi) / 2, max((hi - lo)[:2])
    cam.data.ortho_scale = big * 1.09
    cam.matrix_world = Matrix.Translation(turn @ V((mid[0], mid[1], hi[2] + 5))) @ turn.to_4x4()
    centre = turn @ V(mid)
    k = big / 2.4
    for at, power, size, col in (((-3.2, -3.6, 4.2), 520, 2.0, (1.0, .90, .74)), ((3.6, -3.0, .6), 95, 3.5, (.62, .76, 1.0)), ((2.4, 3.0, 3.2), 520, 1.6, (1.0, .86, .66)), ((-3.0, 2.5, -1.0), 130, 2.0, (.60, .74, 1.0))):
        l = bpy.data.lights.new("l", "AREA")
        l.energy, l.size, l.color = power * k * k, size * k, col
        o = bpy.data.objects.new("l", l)
        sc.collection.objects.link(o)
        o.location = centre + V(at) * k
        o.rotation_euler = (centre - o.location).to_track_quat("-Z", "Y").to_euler()
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    # Something for metal to mirror: a bright window above, dark ground below
    co, ramp = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeValToRGB")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(co.outputs["Generated"], sep.inputs[0])
    wave = n.new("ShaderNodeMath")
    wave.operation = "MULTIPLY_ADD"
    wave.inputs[1].default_value, wave.inputs[2].default_value = .5, .5
    l.new(sep.outputs[2], wave.inputs[0])
    l.new(wave.outputs[0], ramp.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = .30, (.05, .04, .035, 1)
    e[1].position, e[1].color = .95, (.50, .52, .56, 1)
    for at, c in ((.50, (.16, .14, .13, 1)), (.60, (.75, .70, .62, 1)), (.70, (.22, .22, .24, 1))):
        q = e.new(at)
        q.color = c
    l.new(ramp.outputs[0], n["Background"].inputs[0])
    n["Background"].inputs[1].default_value = .85
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 40
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 5
    sc.render.threads_mode, sc.render.threads = "FIXED", THREADS
    sc.render.resolution_x = sc.render.resolution_y = 512
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.filepath = str(Path(out) / f"{name}.png")
    bpy.ops.render.render(write_still=True)


args = sys.argv[sys.argv.index("--") + 1:]
THREADS = 3
for q, t in (("jack", 14), ("buff", 14), ("plate", 14), ("bracers", 0), ("vambraces", 0)):
    made[q] = lambda q=q, t=t: worn(q, t)
part, parts, only = 0, 1, None
for a in args[1:]:
    if a.startswith("only="):
        only = a[5:].split(",")
    else:
        part, parts = map(int, a.split("/"))
for i, name in enumerate(only or sorted(made)):
    if i % parts == part:
        try:
            shoot(name, args[0])
            print("GOOD", name, flush=True)
        except Exception as e:
            import traceback
            traceback.print_exc()
            print("BAD", name, repr(e), flush=True)
