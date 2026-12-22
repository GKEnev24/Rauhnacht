"""Small modelling kit on top of bpy: every asset in the game is assembled from these helpers.

Conventions
* Blender is Z-up, metres. An asset's front faces -Y, which becomes +Z in Godot.
* UVs are in metres with V along the grain, so tiling is set once per material in Godot.
* A material is only a name: "<surface>" or "<surface>_<rrggbb>" (a tint). The game's
  materials.gd turns that name into the real shared material.
* Objects named "*-colonly" / "*-convcolonly" become physics bodies when Godot imports them.
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector, noise

ROOT = Path(__file__).resolve().parents[2]
MODELS = ROOT / "game" / "assets" / "models"
TAU = math.tau
rng = random.Random(7)


def reset(seed=7):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng.seed(seed)


def material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        parts = name.split("_")
        rgb = PREVIEW.get(parts[0], (0.6, 0.6, 0.6))
        if len(parts) > 1:
            rgb = tuple(int(parts[1][i:i + 2], 16) / 255 for i in (0, 2, 4))
        rgb = tuple(c ** 2.2 for c in rgb)
        m.diffuse_color = (*rgb, 1)
        bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = (*rgb, 1)
        bsdf.inputs["Roughness"].default_value = 0.3 if parts[0] in ("gloss", "metal", "ice") else 0.85
    return m


PREVIEW = {
    "wood": (.45, .3, .2), "planks": (.4, .27, .18), "stone": (.45, .44, .45), "plaster": (.85, .78, .66),
    "shingles": (.4, .2, .16), "bark": (.3, .22, .17), "needles": (.1, .26, .17), "rock": (.35, .35, .4),
    "snow": (.95, .97, 1), "ice": (.45, .65, .75), "window": (1, .75, .35), "metal": (.25, .25, .28),
    "skin": (.95, .75, .62),
}


def link(mesh, name, mat, smooth=True):
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(ob)
    if mat:
        mesh.materials.append(material(mat))
    for p in mesh.polygons:
        p.use_smooth = smooth
    return ob


def from_data(verts, faces, mat, uvs=None, smooth=True, name="part"):
    """uvs: one (u, v) per vertex, or None for box projection."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    ob = link(me, name, mat, smooth)
    if uvs:
        lay = me.uv_layers.new(name="UVMap")
        for loop in me.loops:
            lay.data[loop.index].uv = uvs[loop.vertex_index]
    else:
        box_uv(ob)
    return ob


def box_uv(ob, grain=2):
    """Box projection in object space. V follows the grain axis wherever it lies in the face."""
    me = ob.data
    lay = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    off = Vector((rng.random() * 3, rng.random() * 3))
    for p in me.polygons:
        n = max(range(3), key=lambda i: abs(p.normal[i]))
        axes = [i for i in range(3) if i != n]
        v = grain if grain in axes else axes[1]
        u = axes[0] if axes[1] == v else axes[1]
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            lay.data[li].uv = (co[u] + off.x, co[v] + off.y)


def place(ob, loc=(0, 0, 0), rot=(0, 0, 0)):
    """Bake a transform into the mesh, so every part ends in asset space."""
    ob.data.transform(Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4())
    return ob


def modify(ob, kind, **kw):
    m = ob.modifiers.new(kind, kind)
    for k, v in kw.items():
        setattr(m, k, v)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old, ob.data = ob.data, me
    bpy.data.meshes.remove(old)
    return ob


def box(size, loc=(0, 0, 0), mat="wood", rot=(0, 0, 0), bevel=0.02, grain=None, wobble=0.0, taper=1.0):
    """Box centred on loc. taper scales the top face; wobble gives a hand-hewn look."""
    x, y, z = (s / 2 for s in size)
    vs = [Vector((sx * x * (taper if sz > 0 else 1), sy * y * (taper if sz > 0 else 1), sz * z))
          for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
    if wobble:
        vs = [v + Vector([rng.uniform(-wobble, wobble) for _ in range(3)]) for v in vs]
    fs = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    ob = from_data(vs, fs, mat, smooth=False)
    if bevel:
        modify(ob, "BEVEL", width=min(bevel, min(size) * 0.45), segments=2, harden_normals=False)
        soften(ob)
    box_uv(ob, max(range(3), key=lambda i: size[i]) if grain is None else grain)
    return place(ob, loc, rot)


def soften(ob, angle=50):
    """Smooth shading with weighted normals: flat faces stay flat, bevels catch the light."""
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.data.set_sharp_from_angle(angle=math.radians(angle))
    modify(ob, "WEIGHTED_NORMAL", keep_sharp=True, weight=80)
    return ob


def lathe(profile, mat, segs=24, loc=(0, 0, 0), rot=(0, 0, 0), squash=1.0, wave=None, sharp=40, name="part"):
    """Revolve [(radius, z), ...]. wave(angle, t) optionally scales the radius."""
    verts, uvs, faces = [], [], []
    length = 0.0
    rmax = max(r for r, _ in profile)
    for i, (r, z) in enumerate(profile):
        if i:
            length += math.hypot(r - profile[i - 1][0], z - profile[i - 1][1])
        for s in range(segs + 1):
            a = TAU * s / segs
            k = wave(a, i / (len(profile) - 1)) if wave else 1.0
            verts.append((math.cos(a) * r * k, math.sin(a) * r * k * squash, z))
            uvs.append((s / segs * TAU * rmax, length))
    w = segs + 1
    for i in range(len(profile) - 1):
        for s in range(segs):
            q = (i * w + s, i * w + s + 1, (i + 1) * w + s + 1, (i + 1) * w + s)
            if profile[i][0] < 1e-6:
                q = (q[0], q[2], q[3])
            elif profile[i + 1][0] < 1e-6:
                q = (q[0], q[1], q[2])
            faces.append(q)
    ob = from_data(verts, faces, mat, uvs, name=name)
    ob.data.set_sharp_from_angle(angle=math.radians(sharp))
    weld_normals(ob)
    return place(ob, loc, rot)


def weld_normals(ob):
    """Average normals over the UV seam, where vertices are doubled, so it does not show."""
    me = ob.data
    acc = {}
    ns = [n.vector.copy() for n in me.corner_normals]
    key = lambda li: tuple(round(c, 4) for c in me.vertices[me.loops[li].vertex_index].co)
    for li, n in enumerate(ns):
        acc.setdefault(key(li), []).append(n)
    out = []
    for li, n in enumerate(ns):
        s = Vector()
        for m in acc[key(li)]:
            if m.dot(n) > 0.75:
                s += m
        out.append(s.normalized() if s.length > 0 else n)
    me.normals_split_custom_set(out)


def cyl(r1, r2, h, loc=(0, 0, 0), mat="wood", rot=(0, 0, 0), segs=16, bevel=0.015):
    b = min(bevel, r1 * 0.4 + 1e-4, h * 0.4)
    b2 = min(bevel, r2 * 0.4 + 1e-4, h * 0.4)
    prof = [(0, 0), (max(r1 - b, 0), 0), (r1, b), (r2, h - b2), (max(r2 - b2, 0), h), (0, h)]
    return lathe(prof, mat, segs, loc, rot)


def ball(r, loc=(0, 0, 0), mat="snow", scale=(1, 1, 1), segs=20, rings=12, rot=(0, 0, 0), rough=0.0, name="part"):
    prof = [(math.sin(math.pi * i / rings) * r, -math.cos(math.pi * i / rings) * r) for i in range(rings + 1)]
    prof[0], prof[-1] = (0, -r), (0, r)
    ob = lathe(prof, mat, segs, sharp=180, name=name)
    ob.data.transform(Matrix.Diagonal((*scale, 1)))
    if rough:
        displace(ob, rough, 1.3 / r)
    weld_normals(ob)
    return place(ob, loc, rot)


def tube(points, radii, mat, segs=10, caps=True, name="part"):
    """Sweep a circle along points. radii is a number or one per point."""
    pts = [Vector(p) for p in points]
    if not hasattr(radii, "__len__"):
        radii = [radii] * len(pts)
    verts, uvs, faces, length = [], [], [], 0.0
    up = Vector((0.13, 0.21, 0.97)).normalized()
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(up)
        side = side.normalized() if side.length > 0.05 else Vector((1, 0, 0))
        up = side.cross(d).normalized()
        length += (p - pts[i - 1]).length if i else 0
        for s in range(segs + 1):
            a = TAU * s / segs
            verts.append(p + (side * math.cos(a) + up * math.sin(a)) * radii[i])
            uvs.append((s / segs * TAU * max(radii), length))
    w = segs + 1
    for i in range(len(pts) - 1):
        faces += [(i * w + s, i * w + s + 1, (i + 1) * w + s + 1, (i + 1) * w + s) for s in range(segs)]
    if caps:
        faces.append(tuple(range(segs - 1, -1, -1)))
        faces.append(tuple((len(pts) - 1) * w + s for s in range(segs)))
    ob = from_data(verts, faces, mat, uvs, name=name)
    ob.data.set_sharp_from_angle(angle=math.radians(60))
    weld_normals(ob)
    return ob


def torus(R, r, loc=(0, 0, 0), mat="metal", rot=(0, 0, 0), segs=24, sides=8, arc=1.0):
    n = max(3, int(segs * arc))
    pts = [(math.cos(TAU * arc * i / n) * R, math.sin(TAU * arc * i / n) * R, 0) for i in range(n + 1)]
    return place(tube(pts, r, mat, sides, caps=arc < 1), loc, rot)


def displace(ob, amount, freq=1.0, seed=None):
    off = Vector((rng.random() * 50,) * 3) if seed is None else Vector((seed,) * 3)
    me = ob.data
    me.update()
    normals = [v.normal.copy() for v in me.vertices]
    for v, n in zip(me.vertices, normals):
        v.co += n * noise.fractal(v.co * freq + off, 1.0, 2.0, 3) * amount
    me.update()
    return ob


def snow_sheet(w, l, t=0.16, loc=(0, 0, 0), rot=(0, 0, 0), nx=14, ny=8, droop=0.12):
    """A soft slab of settled snow lying on XY with an uneven, rounded rim."""
    off = Vector((rng.random() * 90, rng.random() * 90, 0))
    verts, faces = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            u, v = i / nx * 2 - 1, j / ny * 2 - 1
            # Crowd rows towards the rim so it rounds off instead of creasing.
            u, v = math.sin(u * math.pi / 2), math.sin(v * math.pi / 2)
            x, y = u * w / 2, v * l / 2
            k = noise.fractal(Vector((x, y, 0)) * 0.9 + off, 1, 2, 2)
            rim = (1 - abs(u) ** 9) * (1 - abs(v) ** 7)
            if v < -0.99:
                y += k * droop
            verts.append((x, y, (0.72 + 0.4 * k) * t * max(rim, 0) ** 0.5 - 0.02))
    w1 = nx + 1
    for j in range(ny):
        for i in range(nx):
            faces.append((j * w1 + i, j * w1 + i + 1, (j + 1) * w1 + i + 1, (j + 1) * w1 + i))
    return place(from_data(verts, faces, "snow"), loc, rot)


def collider(size, loc=(0, 0, 0), rot=(0, 0, 0), name="body"):
    ob = box(size, loc, None, rot, bevel=0)
    ob.name = f"{name}{len(bpy.data.objects)}-convcolonly"
    return ob


def collider_cyl(r, h, loc=(0, 0, 0), segs=10, name="body"):
    ob = lathe([(0, 0), (r, 0), (r, h), (0, h)], None, segs, loc)
    ob.name = f"{name}{len(bpy.data.objects)}-convcolonly"
    return ob


def marker(name, loc):
    ob = bpy.data.objects.new(name, None)
    ob.location = loc
    bpy.context.collection.objects.link(ob)
    return ob


def join(obs, name):
    obs = [o for o in obs if o is not None]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name
    obs[0].data.name = name
    return obs[0]


def is_collider(ob):
    return ob.name.endswith("colonly")


def export(name, folder="props", keep=(), **kw):
    """Join the visible parts into one mesh (objects in keep stay separate) and write a .glb."""
    parts = [o for o in bpy.data.objects if o.type == "MESH" and not is_collider(o) and o not in keep]
    if parts and not kw.get("export_animations"):
        join(parts, name)
    out = MODELS / folder
    out.mkdir(parents=True, exist_ok=True)
    opts = dict(export_format="GLB", export_yup=True, export_apply=False, export_animations=False,
                export_materials="EXPORT", export_image_format="NONE", export_tangents=False)
    opts.update(kw)
    bpy.ops.export_scene.gltf(filepath=str(out / f"{name}.glb"), **opts)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" and not is_collider(o)
               for p in o.data.polygons)
    print(f"ASSET {folder}/{name}: {tris} tris")


def render(path, size=(900, 700), target=(0, 0, 1), dist=6.0, yaw=30, pitch=15, lens=50):
    """Quick EEVEE preview used while authoring; not part of the build."""
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.eevee.taa_render_samples = 16
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.38, 0.5, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    sc.world = w
    a, b = math.radians(yaw), math.radians(pitch)
    t = Vector(target)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = lens
    cam.location = t + Vector((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b))) * dist
    cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.data.angle = 0.1
    sun.rotation_euler = (math.radians(50), 0, a + math.radians(40))
    for o in (cam, sun):
        sc.collection.objects.link(o)
    sc.camera = cam
    for o in bpy.data.objects:
        if is_collider(o):
            o.hide_render = True
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
