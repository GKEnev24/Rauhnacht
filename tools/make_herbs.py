"""Where winter herbs grow: juniper, mugwort, Christmas roses and stumps that bleed resin, in the valley and beside the roads of the wide country.

Run after make_steads.py; with --sides it adds only what grows beside the roads of the west and the east. Reads land.json, trees.bin, rocks.bin, wide.json, wide_h.bin, wide_m.bin and steads.json, writes game/assets/land/herbs.json: rows of [x, z, kind].
"""
import json
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent
LAND = ROOT / "game/assets/land"
M, W, H, HX, HZ = 8.0, 3841, 3841, 15360.0, 15360.0
KINDS = 4
rng = np.random.default_rng(1212)
read = lambda n: json.loads((LAND / n).read_text("utf8"))
land, wide, steads = read("land.json"), read("wide.json"), read("steads.json")


def along(lines, step=3.0):
    out = []
    for r in lines:
        r = np.array(r, float)[:, [0, -1]]
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(r, axis=0).T))])
        t = np.arange(0, s[-1], step)
        out.append(np.stack([np.interp(t, s, r[:, 0]), np.interp(t, s, r[:, 1])], -1))
    return np.vstack(out)


found = []


def grow(want, roads, near, far, apart, fits):
    """Points beside the roads, far enough from each other, the kinds in turn."""
    tree, made, tries = cKDTree(roads), [], 0
    while len(made) < want and tries < 30000:
        tries += 1
        p = roads[rng.integers(len(roads))] + rng.uniform(-far, far, 2)
        if not near < tree.query(p)[0] < far or not fits(*p):
            continue
        if made and np.min(np.hypot(*(np.array(made) - p).T)) < apart:
            continue
        found.append([round(float(p[0]), 1), round(float(p[1]), 1), len(made) % KINDS])
        made.append(p)
    print("grown", len(made), "of", want, "in", tries, "tries")


# ---- The valley, where every tree is known
trunks = np.fromfile(LAND / "trees.bin", "<f4").reshape(-1, 6)
stones = np.fromfile(LAND / "rocks.bin", "<f4").reshape(-1, 6)
stones, trunks = cKDTree(stones[:, [0, 2]]), cKDTree(trunks[:, [0, 2]])
things = np.array([[b[1], b[3]] for b in land["buildings"] + land["props"]] + [[l[0], l[2]] for l in land["lamps"]] + [[56, 540]])
houses = cKDTree(things)
flat = np.array([[a[0], a[1], a[2] + 8] for a in land["arenas"]] + [[c[1], c[3], 26] for c in land["camps"]])
mask = np.asarray(Image.open(LAND / "mask.png").convert("RGB")) if (LAND / "mask.png").exists() else None


def in_valley(x, z):
    if max(abs(x), abs(z)) > 620 or trunks.query([x, z])[0] < 2.6 or stones.query([x, z])[0] < 3.5 or houses.query([x, z])[0] < 13 or np.any(np.hypot(flat[:, 0] - x, flat[:, 1] - z) < flat[:, 2]):
        return False
    if mask is not None:
        c = mask[int(z + 768) * mask.shape[0] // 1536, int(x + 768) * mask.shape[1] // 1536]
        return c[0] < 60 and c[2] < 60
    return True


SIDES = "--sides" in sys.argv
if SIDES:
    found = read("herbs.json")
else:
    grow(28, along(land["paths"]), 7, 30, 70, in_valley)

# ---- The country outside
h = np.fromfile(LAND / "wide_h.bin", "<f2").reshape(H, W).astype("f4")
wet = np.asarray(Image.open(LAND / "wide_m.bin"))[..., 2].astype("f4")
height = lambda x, z: map_coordinates(h, [(np.asarray(z) + HZ) / M, (np.asarray(x) + HX) / M], order=1, mode="nearest")
src = (ROOT / "game/scripts/world/waysides.gd").read_text("utf8")
keep = [(s[1], s[3], s[4] + 6) for s in steads] + [(p[1], p[3], p[4] + 25) for p in wide["places"]]
for name, far in (("CAMPS", 30), ("WAGONS", 12), ("SEAMS", 8), ("HOLES", 14), ("RINKS", 60), ("BUTTS", 70), ("BOUTS", 20), ("TRAILS", 8)):
    block = re.search(r"const " + name + r" := \[(.*?)\]\n(?=const|##|\n)", src, re.S).group(1)
    keep += [(float(a), float(b), far) for a, b in re.findall(r'\[(?:"[^"]*", )?(-?\d+(?:\.\d+)?), (-?\d+(?:\.\d+)?)', block)]
keep = np.array(keep)


def outside(x, z):
    if max(abs(x), abs(z)) < 768 + 20 or abs(x) > HX * .94 or abs(z) > HZ * .94 or np.any(np.hypot(keep[:, 0] - x, keep[:, 1] - z) < keep[:, 2]):
        return False
    a = np.arange(0, 6.28, .7)
    y = height(x + np.cos(a) * 5, z + np.sin(a) * 5)
    w = map_coordinates(wet, [(z + np.sin(a) * 14 + HZ) / M, (x + np.cos(a) * 14 + HX) / M], order=1)
    return y.max() - y.min() < 3.0 and w.min() > 126


grow(330 if SIDES else 172, along(wide["roads"][24:] if SIDES else wide["roads"], 5.0), 8, 32, 260, outside)
json.dump(found, open(LAND / "herbs.json", "w"), separators=(",", ":"))
