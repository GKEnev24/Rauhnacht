"""Downloads the CC0 source assets (Poly Haven models, ambientCG materials) into .tools/src.

Run: python tools/fetch_assets.py
"""
import json
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

SRC = Path(__file__).resolve().parent.parent / ".tools" / "src"
MODELS = """fir_tree_01 fir_sapling fir_sapling_medium pine_tree_01 pine_sapling_medium dead_tree_trunk dead_tree_trunk_02 tree_stump_01
tree_stump_02 root_cluster_01 pine_roots dry_branches_medium_01 boulder_01 rock_07 rock_09 rock_face_01 rock_face_02 rock_moss_set_01 rock_moss_set_02
mountainside namaqualand_cliff_02 namaqualand_boulder_02 namaqualand_boulder_04 namaqualand_boulder_05 stone_fire_pit bark_debris_01 wooden_axe wooden_axe_02 wooden_axe_03 hatchet
antique_estoc ornate_medieval_dagger ornate_medieval_mace ornate_war_hammer kite_shield wooden_handle_saber cannon_01 wooden_lantern_01 Lantern_01
vintage_oil_lamp brass_candleholders wooden_candlestick lantern_chandelier_01 GothicBed_01 GothicCabinet_01 GothicCommode_01 gothic_statue bull_head horse_head
marble_bust_01 wooden_crate_01 wooden_crate_02 wine_barrel_01 wooden_barrels_01 wooden_bucket_01 wooden_bucket_02 wicker_basket_01 treasure_chest book_encyclopedia_set_01
decorative_book_set_01 WoodenTable_01 WoodenTable_02 wooden_table_02 WoodenChair_01 painted_wooden_bench wooden_stool_01 wooden_bookshelf_worn spinning_wheel_01
scandinavian_masonry_heater vintage_grandfather_clock_01 street_rat wooden_ladder large_castle_door large_iron_gate modular_fort_01 modular_wooden_pier
wooden_bowl_01 brass_goblets wine_bottles_01 jug_01 brass_pot_01 picke_dirty_01 sledgehammer_01 wooden_hammer_01 rusted_spade_01 stone_01 dining_table
hanging_picture_frame_01 fancy_picture_frame_01 ornate_mirror_01 horse_statue_01 carved_wooden_plate grass_medium_01 grass_medium_02 shrub_02 fern_02 namaqualand_stones_01
round_wooden_table_01 wooden_display_shelves_01 cross_pein_hammer handsaw_wood wooden_broom brass_pan_01 brass_pot_02 wooden_cutting_board wooden_spoon yellow_onion food_apple_01 wicker_basket_02 wooden_bowl_02""".split()
MATERIALS = """Snow010A Snow006 Snow003 Footsteps004 Ice002 Ice003 Rock035 Rock051 Rock058 Ground037 Ground054 Gravel022 PavingStones070 PavingStones128 Planks012 Planks021
Planks037A WoodSiding008 WoodSiding013 Wood049 Wood067 Bark007 Plaster003 Plaster001 RoofingTiles006 RoofingTiles013A Bricks076A Tiles093 Leather026 Leather037 Fabric048 Fabric061
Metal032 Metal046B Metal021 Rust004 Moss002 Lava004 Rope001 Fur001 Marble012 Candle001""".split()
# Poly Haven surfaces for the open ground
GROUND = "snow_02 snow_03 snow_field_aerial brown_mud_leaves_01 brown_mud_rocks_01 muddy_tracks rocky_trail forrest_ground_01 forest_ground_04 cliff_side rock_face_03 rock_wall_17 medieval_wall_01 plaster_stone_wall_01 white_plaster_rough_01 pine_bark weathered_brown_planks brown_planks_03 cobblestone_floor_08 roof_slates_02".split()
UA = {"User-Agent": "asset-fetch/1.0"}


def get(url, path):
    if path.exists() and path.stat().st_size:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".part")
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r, open(tmp, "wb") as f:
        while b := r.read(1 << 20):
            f.write(b)
    tmp.replace(path)


def model(name):
    try:
        with urllib.request.urlopen(urllib.request.Request(f"https://api.polyhaven.com/files/{name}", headers=UA), timeout=60) as r:
            files = json.load(r)["gltf"]
        g = files.get("2k", files.get("1k"))["gltf"]
        root = (SRC / "models" / name).resolve()
        get(g["url"], root / f"{name}.gltf")
        for rel, f in g["include"].items():
            dst = (root / rel).resolve()
            assert dst.is_relative_to(root), rel
            get(f["url"], dst)
        return None
    except Exception as e:
        return f"model {name}: {e}"


def material(name):
    try:
        z = SRC / "zips" / f"{name}.zip"
        get(f"https://ambientcg.com/get?file={name}_2K-JPG.zip", z)
        with zipfile.ZipFile(z) as f:
            f.extractall(SRC / "materials" / name)
        return None
    except Exception as e:
        return f"material {name}: {e}"


def ground(name):
    try:
        with urllib.request.urlopen(urllib.request.Request(f"https://api.polyhaven.com/files/{name}", headers=UA), timeout=60) as r:
            files = json.load(r)
        for k, out in (("Diffuse", "Color"), ("nor_gl", "NormalGL"), ("AO", "AmbientOcclusion"), ("Rough", "Roughness"), ("Displacement", "Displacement")):
            if k in files:
                get(files[k]["2k"]["jpg"]["url"], SRC / "materials" / name / f"{name}_{out}.jpg")
        return None
    except Exception as e:
        return f"ground {name}: {e}"


def cutout(name):
    """Leaf shapes: the plants' glTF files come without them."""
    try:
        with urllib.request.urlopen(urllib.request.Request(f"https://api.polyhaven.com/files/{name}", headers=UA), timeout=60) as r:
            files = json.load(r)
        k = next(k for k in files if k.lower().endswith("alpha"))
        get(files[k]["2k"]["png"]["url"], SRC / "models" / name / "textures" / f"{name}_alpha.png")
        return None
    except Exception as e:
        return f"cutout {name}: {e}"


with ThreadPoolExecutor(6) as ex:
    bad = [r for r in (*ex.map(cutout, ("grass_medium_01", "grass_medium_02", "fern_02")), *ex.map(ground, GROUND), *ex.map(model, MODELS), *ex.map(material, MATERIALS)) if r]
print("\n".join(bad) or "all assets fetched")
