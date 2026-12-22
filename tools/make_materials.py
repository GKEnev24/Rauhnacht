"""Scales the ambientCG source materials into the game's set: colour, normal, and AO/roughness/height in one picture."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC, OUT = ROOT / ".tools/src/materials", ROOT / "game/assets/materials"
SET = dict(stone="Bricks076A", paving="PavingStones070", flag="Tiles093", plaster="Plaster003", plank="Planks037A", plank_old="Planks012", shake="WoodSiding013", siding="WoodSiding008", beam="Wood067", slate="RoofingTiles013A", snow="Snow006", snow_fresh="Snow010A",
           ice="Ice003", ice_pale="Ice002", rock="Rock035", rock_lichen="Rock051", rock_vein="Rock058", gravel="Gravel022", dirt="Ground054", iron="Metal046B", rust="Metal021", steel="Metal032", marble="Marble012", bark="Bark007", leather="Leather026", rope="Rope001", cloth="Fabric061")
BIG = {"snow", "rock", "rock_vein", "ice", "stone"}


def one(item):
    name, src = item
    f = lambda k: next((SRC / src).glob(f"*_{k}.jpg"), None)
    n = 2048 if name in BIG else 1024
    Image.open(f("Color")).convert("RGB").resize((n, n), Image.LANCZOS).save(OUT / f"{name}_c.jpg", quality=87)
    Image.open(f("NormalGL")).convert("RGB").resize((n, n), Image.LANCZOS).save(OUT / f"{name}_n.jpg", quality=90)
    ch = [Image.open(p).convert("L").resize((512, 512)) if (p := f(k)) else Image.new("L", (512, 512), d) for k, d in (("AmbientOcclusion", 255), ("Roughness", 200), ("Displacement", 128))]
    Image.merge("RGB", ch).save(OUT / f"{name}_r.jpg", quality=88)


OUT.mkdir(parents=True, exist_ok=True)
with ThreadPoolExecutor(8) as ex:
    list(ex.map(one, SET.items()))
