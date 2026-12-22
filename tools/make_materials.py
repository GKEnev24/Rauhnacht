"""Scales the ambientCG and Poly Haven source materials into the game's set: colour, normal, and AO/roughness/height in one picture."""
import math
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent
SRC, OUT = ROOT / ".tools/src/materials", ROOT / "game/assets/materials"
SET = dict(stone="rock_wall_17", paving="PavingStones070", flag="Tiles093", plaster="plaster_stone_wall_01", plank="Planks037A", plank_old="brown_planks_03", shake="roof_slates_02", siding="weathered_brown_planks", beam="Wood067", slate="RoofingTiles013A", snow="Snow006", snow_fresh="Snow010A",
           ice="Ice003", ice_pale="Ice002", rock="Rock035", rock_lichen="Rock051", rock_vein="Rock058", cliff="rock_face_03", mud="brown_mud_rocks_01", cobble="cobblestone_floor_08", needles="forest_ground_04", patchy="snow_03", drift="snow_02", gravel="Gravel022", dirt="Ground054", iron="Metal046B", rust="Metal021", steel="Metal032", marble="Marble012", bark="pine_bark", leather="Leather026", rope="Rope001", cloth="Fabric061")
SMALL = {"iron", "rust", "steel", "rope", "cloth", "leather", "ice_pale", "snow_fresh", "marble", "rock_lichen"}


def one(item):
    name, src = item
    f = lambda k: next((SRC / src).glob(f"*_{k}.jpg"), None)
    n = 1024 if name in SMALL else 2048
    Image.open(f("Color")).convert("RGB").resize((n, n), Image.LANCZOS).save(OUT / f"{name}_c.jpg", quality=92)
    Image.open(f("NormalGL")).convert("RGB").resize((n, n), Image.LANCZOS).save(OUT / f"{name}_n.jpg", quality=93)
    ch = [Image.open(p).convert("L").resize((1024, 1024)) if (p := f(k)) else Image.new("L", (1024, 1024), d) for k, d in (("AmbientOcclusion", 255), ("Roughness", 200), ("Displacement", 128))]
    Image.merge("RGB", ch).save(OUT / f"{name}_r.jpg", quality=88)


OUT.mkdir(parents=True, exist_ok=True)
with ThreadPoolExecutor(8) as ex:
    list(ex.map(one, SET.items()))
# Skin seen close: a tile of pores and fine creases, as a normal map with the height in blue
rng, n = np.random.default_rng(3), 512
pts = rng.random((2600, 2))
yy, xx = np.mgrid[0:n, 0:n] / n
d, _ = cKDTree(np.concatenate([pts + (a, b) for a in (-1, 0, 1) for b in (-1, 0, 1)])).query(np.stack([yy, xx], -1).reshape(-1, 2), k=2)
d = d.reshape(n, n, 2) * math.sqrt(2600)
h = np.clip((d[..., 1] - d[..., 0]) * 1.6, 0, 1) ** .6 * .55 + np.clip(d[..., 0] * 2.2, 0, 1) * .45
h = gaussian_filter(h, 1.0, mode="wrap") + gaussian_filter(rng.random((n, n)), 7, mode="wrap") * 1.5
gx, gy = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * 2.2, (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * 2.2
h = (h - h.min()) / np.ptp(h)
Image.fromarray((np.dstack([gx * .5 + .5, .5 - gy * .5, h]).clip(0, 1) * 255).astype("u1")).save(OUT / "pores_n.jpg", quality=93)

# Godot has to be told that new pictures are for 3D: they are packed for the graphics card
for f in OUT.glob("*.jpg"):
    i = f.with_name(f.name + ".import")
    if not i.exists():
        t = (OUT / "rock_vein_c.jpg.import").read_text().splitlines()
        i.write_text("\n".join(l for l in t if not l.startswith(("uid=", "path", "dest_files"))).replace("rock_vein_c.jpg", f.name) + "\n")
