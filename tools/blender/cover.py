"""What grows and lies on the open ground: dead grass, ferns, bare brush, fallen branches, stones.

blender -b -P tools/blender/cover.py
"""
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import skel

SRC, OUT = skel.TOOLS / "src" / "models", skel.GAME / "assets" / "cover"
OUT.mkdir(parents=True, exist_ok=True)
# scan: pieces (part of their name), triangles each, size
TAKE = {"grass_medium_02": (["_c", "_d", "_e"], 900, 1.35), "grass_medium_01": (["tall_a", "tall_b", "tall_c"], 500, 1.9), "fern_02": (["_a", "_b"], 1100, 1.0), "shrub_02": (["_a", "_b", "_d"], 3600, .9),
        "dry_branches_medium_01": (["_a", "_b", "_c"], 700, 1.3), "namaqualand_stones_01": (["_a", "_b", "_c", "_e"], 260, 2.2)}


def picture(name, kind, size):
    f = next(f for f in (SRC / name / "textures").iterdir() if kind in f.name)
    im = bpy.data.images.load(str(f), check_existing=False)
    im.scale(size, size)
    a = np.empty(size * size * 4, "f4")
    im.pixels.foreach_get(a)
    return a.reshape(size, size, 4)


bpy.ops.wm.read_homefile(use_empty=True)
done = []
for name, (parts, budget, scale) in TAKE.items():
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(SRC / name / f"{name}.gltf"))
    m = bpy.data.materials.new(name)
    for o in [o for o in bpy.data.objects if o not in old]:
        if o.type != "MESH" or not any(o.name.replace("_LOD0", "").endswith(p) for p in parts):
            bpy.data.objects.remove(o)
            continue
        n = sum(len(p.vertices) - 2 for p in o.data.polygons)
        if n > budget:
            d = o.modifiers.new("d", "DECIMATE")
            d.ratio = budget / n
            with bpy.context.temp_override(object=o, active_object=o):
                bpy.ops.object.modifier_apply(modifier="d")
        me = o.data
        v = np.array([o.matrix_world @ q.co for q in me.vertices])
        v = (v - [(v[:, 0].min() + v[:, 0].max()) / 2, (v[:, 1].min() + v[:, 1].max()) / 2, v[:, 2].min()]) * scale
        o.matrix_world.identity()
        o.parent = None
        me.vertices.foreach_set("co", v.astype("f4").ravel())
        while me.color_attributes:
            me.color_attributes.remove(me.color_attributes[0])
        me.materials.clear()
        me.materials.append(m)
        me.polygons.foreach_set("material_index", [0] * len(me.polygons))
        o.name = o.name.replace("_LOD0", "").replace("_medium", "")
        me.name = o.name
        done.append(o)
        print("COVER", o.name, sum(len(p.vertices) - 2 for p in me.polygons), v.max(0).round(2))
    c = picture(name, "diff", 1024)
    cut = [f for f in (SRC / name / "textures").iterdir() if "alpha" in f.name]
    c[..., 3] = picture(name, "alpha", 1024)[..., 0] if cut else 1
    for a, tag in ((c, "c"), (picture(name, "nor_gl", 1024), "n")):
        im = bpy.data.images.new(tag, 1024, 1024, alpha=tag == "c")
        im.pixels.foreach_set(a.ravel())
        im.file_format = "PNG" if tag == "c" else "JPEG"
        im.filepath_raw = str(OUT / f"{name}_{tag}.{'png' if tag == 'c' else 'jpg'}")
        im.save()
for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT / "cover.glb"), export_animations=False, export_materials="EXPORT")
