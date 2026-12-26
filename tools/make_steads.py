"""What stands beside the roads between the places: farms, cottages, chapels, fires, woodcutters, diggings, graveyards, burnt farms, barricades, towers.

Run after make_wide.py; with --stages only the places of the story are written anew. Reads wide_h.bin, wide.json and land.json, writes game/assets/land/steads.json (what stands there)
and stages.json (where the chapters of the story that leave Kaltental are played), and draws wide_map.jpg again, sharper and with everything on it.
A row is [name, x, y, z, radius, kind, things, bell-less turn, [x, z] of what can be used there]; things are written as in wide.json.
"""
import json
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/assets/land"
M, W, H, HX, HZ = 8.0, 1281, 3841, 5120.0, 15360.0
EVERY = 430.0        # metres of road from one to the next
land = json.loads((OUT / "wide.json").read_text("utf8"))
h = np.fromfile(OUT / "wide_h.bin", "<f2").reshape(H, W).astype("f4")
mask = np.asarray(Image.open(OUT / "wide_m.bin"))
rng = np.random.default_rng(24)
height = lambda x, z: map_coordinates(h, [(np.asarray(z) + HZ) / M, (np.asarray(x) + HX) / M], order=1, mode="nearest")
water = lambda x, z: map_coordinates(mask[..., 2].astype("f4"), [[(z + HZ) / M], [(x + HX) / M]], order=1)[0] < 122

roads = []
for r in land["roads"]:
    r = np.array(r)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(r, axis=0).T))])
    t = np.arange(0, s[-1], 4.0)
    roads.append(np.stack([np.interp(t, s, r[:, 0]), np.interp(t, s, r[:, 1])], -1))
near_road = cKDTree(np.vstack(roads))

# What Waysides keeps for itself
src = (ROOT / "game/scripts/world/waysides.gd").read_text("utf8")
keep = []
for name, far in (("CAMPS", 190), ("WAGONS", 110), ("SEAMS", 40), ("HOLES", 40), ("RINKS", 90), ("BUTTS", 110), ("TRAILS", 60)):
    block = re.search(r"const " + name + r" := \[(.*?)\]\n(?=const|##|\n)", src, re.S).group(1)
    keep += [(float(a), float(b), far) for a, b in re.findall(r'\[(?:"[^"]*", )?(-?\d+(?:\.\d+)?), (-?\d+(?:\.\d+)?)', block)]
keep += [(p[1], p[3], p[4] + 170) for p in land["places"]]

# ---- Chapters that leave the valley: where their scene lay when it was written, where it is played, how much room it needs, and the way there
STAGES = {
    "kennels": [(-420, 262), (-812, 3116), 34, ["Unterau", "Moosheim"]], "crow": [(264, 354), (3024, 40), 34, ["Lindtal"]], "salt": [(556, -66), (448, 4744), 34, ["Unterau", "Salzbrück"]],
    "moor": [(458, 358), (-928, -7088), 88, ["Obergmünd", "Eisenau", "Windisch"]], "mine": [(-470, -226), (526, -2025), 0, ["Obergmünd"]], "march": [(0, 0), (0, 0), 0, ["Wolfsgrund", "Moosheim"]],
}
places = {p[0]: (p[1], p[3]) for p in land["places"]}
valley = json.loads((OUT / "land.json").read_text("utf8"))
def way_to(names):
    """The road from the edge of Kaltental through these places, one point every four metres."""
    out, last = [], None
    for n in names:
        best, least = None, 900
        for r in roads:
            for q in (r, r[::-1]):
                # A road may leave another one some way outside the place
                begins = max(abs(q[0][0]), abs(q[0][1])) < 700 if last is None else np.hypot(*(q[0] - last)) < 900
                off = np.hypot(*(q[-1] - places[n])) + (0 if last is None else np.hypot(*(q[0] - last)))
                if len(q) > 60 and begins and off < least:
                    best, least = q, off
        assert best is not None, n
        out.append(best)
        last = np.array(places[n])
    return np.vstack(out)
stages = {}
for name, (frm, to, r, names) in STAGES.items():
    path = way_to(names)
    if name == "march":
        # Along the road beside the Alder water, down to where it comes nearest to the shore
        end = int(np.argmin(np.hypot(path[:, 0] + 3040, path[:, 1] - 2080)))
        line = path[end - 96:end + 1:16]
        to, path = path[end], path[:end - 96]
    end = int(np.argmin(np.hypot(*(path - to).T)))
    path = path[:end + 1]
    back = lambda m: [round(float(v), 1) for v in path[max(len(path) - 1 - m // 4, 0)]]
    stages[name] = {"from": frm, "to": [float(to[0]), float(to[1])], "r": r, "way": [back(int(len(path) * 4 * .5)), back(900), back(380), back(120)], "things": []}
    if name == "march":
        stages[name]["line"] = [[round(float(v), 1) for v in p] for p in line]
    if r and name != "moor":
        dx, dz = to[0] - frm[0], to[1] - frm[1]
        for b in valley["buildings"] + valley["props"]:
            if math.hypot(b[1] - frm[0], b[3] - frm[1]) < r and b[0] != "road":
                stages[name]["things"].append([b[0], round(b[1] + dx, 2), round(b[3] + dz, 2), *b[4:]])
    print(name, "way", len(path) * 4, "m,", len(stages[name]["things"]), "things", stages[name]["way"])
    keep.append((*stages[name]["to"], max(r, 40) + 70))
    if name == "march":
        keep += [(*p, 90) for p in stages[name]["line"]]
json.dump(stages, open(OUT / "stages.json", "w"), separators=(",", ":"))
if "--stages" in sys.argv:
    # The steads keep their places and numbers: old saves know them by those
    sys.exit()
keep = np.array(keep)

# Things of a kind, seen from the road: across, back from the road, turned (0 faces the road); a size and a child for scanned things
HOMES = ["house_a", "house_b", "house_c", "house_d"]
def farm(q):
    s = q.choice([-1, 1])
    return [["farm", 0, 6, 0], ["fence", -9, -5.5, 0], ["fence", -4.6, -5.5, 0], ["fence", 9, -5.5, 0], ["fence", 11.2, -3.2, 1.571], ["fence", -11.2, -3.2, 1.571], ["woodpile", s * 7.6, 3, 1.571], ["wooden_barrels_01", -s * 7.2, 4, .4, 1., -1], ["wooden_bucket_01", -s * 3.2, -.6, 1., 1., -1],
            ["wine_barrel_01", s * 6.4, .2, .2, 1., -1], ["torch", 3.4, -4.6, 0, .8, 3.], ["wagon", -s * 14, 4, .5]], (0, -1.6), 15
def cottage(q):
    s = q.choice([-1, 1])
    return [[str(q.choice(HOMES)), 0, 5, 0], ["woodpile", s * 7.4, 4, 1.571], ["wooden_crate_01", -s * 6.6, 2, .5, .9, -1], ["wooden_bucket_01", -s * 2.6, -1.4, 1., 1., -1], ["stone_wall", -7, -5, 0], ["stone_wall", 7, -5, 0], ["torch", 3.0, -4.8, 0, .8, 3.]], (0, -2.2), 12
def chapel(q):
    return [["shrine", 0, 3, 0], ["grave", -4.6, 2, 0], ["grave", 4.8, 3.4, .1], ["grave", 6.6, 1.2, -.1], ["painted_wooden_bench", -4.0, -1.6, .3, 1., -1], ["torch", 2.7, -1.6, 0, .8, 3.], ["torch", -2.7, -1.6, 0, .8, 3.]], (0, -.6), 9
def fire(q):
    return [["fire", 0, 0, 0], ["tent", -5.4, 3.2, .7], ["tent", 5.2, 3.6, -.7], ["wagon", 1, 9, 1.4], ["dead_tree_trunk", -.4, 3.4, 1.571, .7, -1], ["wooden_crate_02", 3.4, 2.4, .4, .9, -1], ["wine_barrel_01", -3.2, 4.6, .4, .9, -1]], (0, -1.9), 11
def wood(q):
    return [["woodpile", -5, 3, .2], ["woodpile", -5.2, 5.2, .1], ["woodpile", 5.6, 5, -.3], ["tree_stump_01", 0, .6, .4, 1., -1], ["tree_stump_02", 3.4, -1.6, 2., 1., -1], ["tree_stump_01", -2.8, -2.4, 3., .9, -1], ["dead_tree_trunk", 1.5, 7.5, 1.5, 1., -1], ["tent", 8.6, .4, -1.2], ["fire", 5.2, .2, 0]], (0, -1.0), 12
def digging(q):
    return [["mine_frame", 0, 5.6, 0], ["mine_frame", 0, 7.2, 0], ["rails", 0, 3.4, 0], ["rails", 0, -.6, 0], ["ore_cart", 0, 1.4, 0], ["boulder_01", -5, 7, 1., 1.1, -1], ["boulder_01", 5.2, 6.8, 3., 1., -1], ["wooden_crate_01", 3.4, 2, .4, 1., -1], ["picke_dirty_01", 2.3, 1.2, .5, 1., -1], ["wooden_barrels_01", -4, 2.4, 1., .9, -1], ["torch", 2.4, 4.6, 0, .8, 3.]], (1.4, .4), 11
def graves(q):
    out = [["grave", -6 + 3 * i + float(q.uniform(-.4, .4)), 1 + 3.6 * j, float(q.uniform(-.15, .15))] for j in range(3) for i in range(5) if q.random() < .8]
    return out + [["stone_wall", -7.8, -2.6, 0], ["stone_wall", -3.7, -2.6, 0], ["stone_wall", 5.4, -2.6, 0], ["stone_wall", 9.2, 0, 1.571], ["stone_wall", 9.2, 5, 1.571], ["stone_wall", -9.8, 0, 1.571], ["stone_wall", -9.8, 5, 1.571], ["shrine", 0, 14, 0]], (0, 11.2), 15
def burnt(q):
    return [["town_ruin" if q.random() < .5 else "ruin", 0, 6, 0], ["debris_0", -6, 0, .4], ["debris_1", 7, 2, 1.2], ["effigy", 5.4, -3.2, 0], ["wooden_barrels_01", -7.4, 4.4, 2., 1., -1], ["fence", -9, -5, .15]], (-3.0, -.4), 13
def barricade(q):
    return [["palisade", -6, 2, 0], ["palisade", -2, 2, 0], ["palisade", 6, 2, 0], ["spikes", -4, -2.6, 0], ["spikes", 4, -2.6, 0], ["cage", 8, -1.6, 0], ["tent", -4.5, 8, 0], ["tent", 4.5, 8.4, 0], ["fire", 0, 6, 0]], (2.2, 9.6), 13
def tower(q):
    return [["modular_fort_01", 0, 7, 0, 1.5, 6], ["stone_wall", -8, -1, 0], ["stone_wall", 8, -1, 0], ["spikes", -5, -4, 0], ["spikes", 5, -4, 0], ["debris_0", 7, 4, .6], ["torch", 3.2, -1, 0, .8, 3.]], (-3.2, 0), 14
KINDS = {"farm": farm, "cottage": cottage, "chapel": chapel, "fire": fire, "wood": wood, "digging": digging, "graves": graves, "burnt": burnt, "barricade": barricade, "tower": tower}
# In turn, so that two of a kind never follow each other
TURN = ["farm", "chapel", "barricade", "fire", "cottage", "burnt", "wood", "farm", "graves", "tower", "cottage", "digging", "fire"]
FARMS = "Huber Moser Lechner Steiner Gruber Reiter Hofer Aigner Brandl Eder Falkner Gassner Haslinger Innerebner Kofler Lindner Mair Niederer Oberer Pichler Rainer Sattler Thaler Unterer Wieser Zirler Ameis Birk Egger Fichter Greimel Holzer Krainer Leitner Mooser".split()
SAINTS = "Barbara,Leonard,Martin,Ursula,Kathrein,Florian,Notburga,Wolfgang,Ruprecht,Thekla,Veit,Margaret,Oswald,Agatha,Blaise,Walburga,Gertrude,Sebastian,Apollonia,Koloman,Lucy,Odile".split(",")
OTHER = {"fire": ["A travellers' fire"], "wood": ["The woodcutters"], "digging": ["An old digging"], "graves": ["A plague field"], "burnt": ["A burnt farm"], "barricade": ["A barricade"], "tower": ["A watchtower"]}


def set_down(x, z, turn, kind, q):
    """Rows for a place at x, z that looks along turn, or None if something is in its way."""
    rows, use, r = KINDS[kind](q)
    # Thing coordinates: across to the left of the look, back away from the road
    f, a = np.array([math.sin(turn), math.cos(turn)]), np.array([math.cos(turn), -math.sin(turn)])
    at = lambda u, v: np.array([x, z]) + a * u - f * v
    out = []
    for t in rows:
        p = at(t[1], t[2])
        if near_road.query(p)[0] < 6.0:
            return None
        size = [t[4], t[5]] if len(t) > 4 else []
        out.append([t[0], round(float(p[0]), 2), round(float(p[1]), 2), round(float(turn + t[3]) % (2 * math.pi), 3), *size])
    return out, at(*use), r


found, spots = [], []
used = {k: 0 for k in KINDS}
turn_i = 0
def try_at(x, z, turn, kind, gap):
    if np.any(np.hypot(keep[:, 0] - x, keep[:, 1] - z) < keep[:, 2]) or max(abs(x), abs(z)) < 768 + 60 or max(abs(x) / HX, abs(z) / HZ) > .93:
        return False
    if spots and min(math.hypot(x - a, z - b) for a, b in spots) < gap:
        return False
    q = np.random.default_rng(int(abs(x) * 7 + abs(z) * 13))
    r = KINDS[kind](q)[2]
    ring = np.array([(x + math.cos(t) * e, z + math.sin(t) * e) for e in (r * .5, r) for t in np.arange(0, 6.28, .52)] + [(x, z)])
    y = height(ring[:, 0], ring[:, 1])
    if y.max() - y.min() > (2.6 if kind in ("farm", "cottage", "graves", "tower") else 3.4) or any(water(*p) for p in ring):
        return False
    made = set_down(x, z, turn, kind, np.random.default_rng(len(spots) + 5))
    if made is None:
        return False
    n = used[kind]
    name = f"{FARMS[n % len(FARMS)]}hof" if kind == "farm" else (f"{FARMS[(n * 3 + 7) % len(FARMS)]}'s cottage" if kind == "cottage" else (f"Chapel of Saint {SAINTS[n % len(SAINTS)]}" if kind == "chapel" else OTHER[kind][0]))
    used[kind] += 1
    spots.append((x, z))
    found.append([name, round(float(x), 1), round(float(height([x], [z])[0]), 1), round(float(z), 1), made[2], kind, made[0], round(float(turn) % (2 * math.pi), 3), [round(float(v), 2) for v in made[1]]])
    return True


for line in roads:
    n = len(line)
    want = max(int(n * 4 / EVERY), 1)
    for i in range(want):
        mid = int((i + .5) * n / want)
        kind = TURN[turn_i % len(TURN)]
        done = False
        for off in sorted(range(-44, 45, 4), key=abs):
            k = mid + off
            if not 3 < k < n - 4 or done:
                continue
            t = line[k + 2] - line[k - 2]
            t = t / np.hypot(*t)
            for s in ((1, -1) if (i + k // 9) % 2 else (-1, 1)):
                side = np.array([-t[1], t[0]]) * s
                for away in (17, 21, 27, 34):
                    x, z = line[k] + side * away
                    if try_at(x, z, math.atan2(-side[0], -side[1]), kind, 230):
                        done = True
                        break
                if done:
                    break
        turn_i += 1
beside = len(found)
# And some that no road leads to, for whoever leaves it
for _ in range(9000):
    if len(found) - beside >= 46:
        break
    x, z = rng.uniform(-HX * .9, HX * .9), rng.uniform(-HZ * .93, HZ * .93)
    d, i = near_road.query([x, z])
    if 130 < d < 520:
        p = near_road.data[i]
        try_at(x, z, math.atan2(p[0] - x, p[1] - z), ["cottage", "wood", "digging", "tower", "burnt", "chapel", "fire"][len(found) % 7], 420)
for row in found: # a torch is planted, not placed like a scanned thing
    row[6] = [b[:4] if b[0] == "torch" else b for b in row[6]]
json.dump(found, open(OUT / "steads.json", "w"), separators=(",", ":"))
P = cKDTree(np.array(spots + [(a, b) for a, b, _ in keep]))
gaps = []
for line in roads:
    run = 0
    for p in line:
        run = run + 4 if P.query(p)[0] > 150 else 0
        gaps.append(run)
print("beside", beside, "off", len(found) - beside, used, "longest empty stretch", max(gaps), "m; share empty", round(np.mean(np.array(gaps) > 0), 2))


# ---- The drawn map, four metres to the point: slopes, forest in single trees, water, roads with an edge, houses as they stand
K = 2
X, Z = np.meshgrid(np.arange(W * K) * M / K - HX, np.arange(H * K) * M / K - HZ)
up = lambda a: zoom(a.astype("f4"), K, order=1)
g = gaussian_filter(h, .7)
sx, sz = np.gradient(g, M, axis=1), np.gradient(g, M, axis=0)
light = up(.72 - .30 * np.tanh((sx * .62 + sz * .5) * 1.1))
wood, wet = up(mask[..., 1]) / 255, gaussian_filter(up(mask[..., 2]), 1.2) < 122
ink = np.zeros(light.shape, bool)
for line in roads:
    p = np.concatenate([np.linspace(a, b, 5) for a, b in zip(line, line[1:])])
    ink[np.clip(((p[:, 1] + HZ) * K / M).astype(int), 0, H * K - 1), np.clip(((p[:, 0] + HX) * K / M).astype(int), 0, W * K - 1)] = True
far = distance_transform_edt(~ink)
m = light * 215
# Trees: a dark crown and a light side, one to a cell, where the forest is
c = 11
dots = np.random.default_rng(4)
for z0 in range(0, H * K - c, c):
    row = np.arange(0, W * K - c, c)
    zz, xx = z0 + dots.integers(2, c - 5, len(row)), row + dots.integers(2, c - 2, len(row))
    ok = (wood[zz, xx] > dots.uniform(.25, .75, len(row))) & (far[zz, xx] > 7) & ~wet[zz, xx]
    zz, xx = zz[ok], xx[ok]
    # A little fir: narrow above, wide below, light from the left
    for dz, dx, v in ((-3, 0, .55), (-2, 0, .40), (-1, -1, .75), (-1, 0, .42), (-1, 1, .36), (0, -1, .62), (0, 0, .40), (0, 1, .34), (1, -2, .74), (1, -1, .55), (1, 0, .38), (1, 1, .32), (1, 2, .45), (2, 0, .40), (2, 1, .75), (2, 2, .82)):
        a, b = np.clip(zz + dz, 0, H * K - 1), np.clip(xx + dx, 0, W * K - 1)
        m[a, b] = np.minimum(m[a, b], light[a, b] * 215 * v)
m = np.repeat(m[..., None], 3, 2)
m[wet] = (120, 146, 162)
edge = (far > 1.3) & (far < 2.9)
m[edge] = m[edge] * .30
m[far <= 1.3] = (226, 214, 190)
Image.fromarray(np.clip(m, 0, 255).astype("u1")).save(OUT / "wide_map.jpg", quality=88)
