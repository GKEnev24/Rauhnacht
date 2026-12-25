"""Turns the scanned Poly Haven models into game props: fewer triangles, 1K textures, one glTF each.

blender -b -P tools/blender/props.py -- [part/parts] or [only=name,name]
"""
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import skel

SRC, OUT = skel.TOOLS / "src" / "models", skel.GAME / "assets" / "props"
OUT.mkdir(parents=True, exist_ok=True)
BIG = {"namaqualand_cliff_02": (14000, 2048), "mountainside": (12000, 2048), "rock_face_01": (7000, 2048), "rock_face_02": (6000, 1024), "modular_fort_01": (28000, 1024), "modular_wooden_pier": (9000, 1024), "rock_moss_set_01": (9000, 1024), "rock_moss_set_02": (9000, 1024), "gothic_statue": (9000, 1024),
       "horse_head": (8000, 1024), "treasure_chest": (9000, 1024), "root_cluster_01": (8000, 1024), "kite_shield": (4000, 1024), "scandinavian_masonry_heater": (6000, 1024), "GothicBed_01": (7000, 1024), "wooden_bookshelf_worn": (5000, 1024)}


def shrink(img, limit, folder, stem):
    if max(img.size) > limit:
        k = limit / max(img.size)
        img.scale(max(4, int(img.size[0] * k)), max(4, int(img.size[1] * k)))
    img.name = stem
    img.file_format = "JPEG"


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def prop(name):
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(next((SRC / name).glob("*.gltf"))))
    budget, res = BIG.get(name, (4000, 1024))
    objs = [o for o in bpy.data.objects if o.type == "MESH"]
    total = sum(map(tris, objs))
    for o in objs:
        if total > budget:
            m = o.modifiers.new("d", "DECIMATE")
            m.ratio = max(budget / total, 60 / max(tris(o), 1)) if tris(o) > 60 else 1
            with bpy.context.temp_override(object=o, active_object=o):
                bpy.ops.object.modifier_apply(modifier="d")
    for img in bpy.data.images:
        if img.size[0]:
            shrink(img, res, OUT, img.name.split(".")[0])
    f = OUT / f"{name}.gltf"
    bpy.ops.export_scene.gltf(filepath=str(f), export_format="GLTF_SEPARATE", export_texture_dir="tex", export_image_format="JPEG", export_jpeg_quality=88, export_animations=False)
    print(f"PROP {name}: {total} -> {sum(map(tris, objs))} tris, {[o.name for o in objs][:8]}")
    c = np.array([o.matrix_world @ v.co for o in objs for v in o.data.vertices])
    print(f"SIZE {name}: x {c[:, 0].min():.2f}..{c[:, 0].max():.2f}  y {c[:, 1].min():.2f}..{c[:, 1].max():.2f}  z {c[:, 2].min():.2f}..{c[:, 2].max():.2f}")


# Only what the game places
USED = """boulder_01 brass_candleholders cannon_01 dead_tree_trunk gothic_statue kite_shield modular_fort_01 mountainside namaqualand_boulder_04 namaqualand_cliff_02 picke_dirty_01 rock_face_01 rock_face_02 rock_moss_set_01 rock_moss_set_02 stone_fire_pit treasure_chest wicker_basket_01 wine_barrel_01 wooden_barrels_01 wooden_bowl_01 wooden_bucket_01 wooden_bucket_02 wooden_crate_01 wooden_crate_02 wooden_handle_saber wooden_ladder wooden_lantern_01 wooden_stool_01
WoodenTable_01 brass_pot_01 carved_wooden_plate jug_01 painted_wooden_bench scandinavian_masonry_heater spinning_wheel_01 wooden_bookshelf_worn wooden_candlestick GothicCommode_01 antique_estoc ornate_medieval_mace ornate_war_hammer brass_goblets
tree_stump_01 tree_stump_02 root_cluster_01 dry_branches_medium_01 WoodenChair_01 round_wooden_table_01 cross_pein_hammer wooden_hammer_01 handsaw_wood wooden_axe wooden_broom brass_pan_01 brass_pot_02 wooden_cutting_board wooden_spoon yellow_onion food_apple_01 wicker_basket_02 wooden_bowl_02 book_encyclopedia_set_01""".split()
names = sorted(d.name for d in SRC.iterdir() if d.name in USED)
only = [a[5:].split(",") for a in sys.argv if a.startswith("only=")]
names = only[0] if only else names
part, parts = (map(int, sys.argv[-1].split("/"))) if "/" in sys.argv[-1] else (0, 1)
for n in names[part::parts]:
    try:
        prop(n)
    except Exception as e:
        print("PROP FAILED", n, e)
