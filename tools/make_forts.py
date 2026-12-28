"""What the walls of the forts are for: a hall for the captain, barracks, a stable, a smithy, a well, stores, guns at the gate and a
palisade that leaves only the road open. In the ruined ones, what is left of all that.

Run once after make_towns.py; changes game/assets/land/wide.json. New things go to the end of a place's list, and a fort that has its
hall already is left as it is.
"""
import json
import math
import re
from pathlib import Path

import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent
LAND = ROOT / "game/assets/land"
RING = 40.0
# Name, half its front, half its depth, and whether it has a door that has to stay free
SIZE = {"manor": (8.4, 6.4), "house_c": (5.8, 5.0), "house_a": (5.0, 4.7), "farm": (5.5, 5.0), "smithy": (4.5, 3.8), "town_ruin": (4.4, 3.5), "ruin": (5.6, 3.3)}
read = lambda n: json.loads((LAND / n).read_text("utf8"))
wide = read("wide.json")
h = np.fromfile(LAND / "wide_h.bin", "<f2").reshape(3841, 3841).astype("f4")
height = lambda x, z: map_coordinates(h, [(np.asarray(z) + 15360) / 8, (np.asarray(x) + 15360) / 8], order=1)
lines = []
for r in wide["roads"] + [s for p in wide["places"] for s in (p[8] if len(p) > 8 else [])]:
    r = np.array([[q[0], q[-1]] for q in r], float)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(r, axis=0).T))])
    t = np.arange(0, s[-1] + .1, 1.5)
    lines.append(np.stack([np.interp(t, s, r[:, k]) for k in (0, 1)], -1))
road = cKDTree(np.vstack(lines))
small = [(q[0], q[1]) for q in read("country.json") + read("herbs.json")]
for f in ("carter", "stable", "smuggler"):
    small += [(float(a), float(b)) for a, b in re.findall(r": \[(-?[\d.]+), (-?[\d.]+)", (ROOT / f"game/scripts/world/{f}.gd").read_text("utf8"))]


def fill(p, rng):
    x, z, rows, whole = p[1], p[3], p[6], p[5] == "fort"
    bell = p[7][:2]
    # x, z, how much room it keeps
    full = [(*bell, 3.6)] + [(b[1], b[2], {"fire": 8.0, "tent": 2.6, "torch": 1.0, "ruin": 6.0}.get(b[0], 2.0)) for b in rows if b[0] not in ("modular_fort_01", "palisade")]
    full += [(a, b, 3.5) for a, b in small if math.hypot(a - x, b - z) < 60]
    walls = [(b[1] + math.sin(b[3]) * 11.1, b[2] + math.cos(b[3]) * 11.1, b[3]) for b in rows if b[0] == "modular_fort_01"]
    way = min((q for q in road.data[road.query_ball_point((x, z), RING + 6)] if math.hypot(q[0] - x, q[1] - z) > RING - 4), key=lambda q: abs(math.hypot(q[0] - x, q[1] - z) - RING))
    gate = math.atan2(way[0] - x, way[1] - z)
    free = lambda a, b, r: all(math.hypot(a - u, b - v) > r + k for u, v, k in full)

    def house(name, near):
        """As close to that side of the ring as there is room, its back to the wall and its door to the yard."""
        w, d = SIZE[name]
        for off in sorted(np.arange(-math.pi, math.pi, .05), key=abs):
            for back in (RING - 3.4 - d, RING - 5.5 - d, RING - 8 - d):
                a = near + off
                e, f = x + math.sin(a) * back, z + math.cos(a) * back
                turn = a + math.pi
                along, ahead = np.array([math.cos(turn), -math.sin(turn)]), np.array([math.sin(turn), math.cos(turn)])
                feet = [np.array([e, f]) + along * u * w + ahead * v * d for u in (-1, -.5, 0, .5, 1) for v in (-1, 0, 1)]
                yard = np.array([e, f]) + ahead * (d + 3.0)
                y = height([q[0] for q in feet], [q[1] for q in feet])
                if all(free(*q, .9) and road.query(q)[0] > 3.4 for q in feet) and free(*yard, 1.2) and y.max() - y.min() < 1.7:
                    rows.append([name, round(e, 2), round(f, 2), round(turn % math.tau, 3)])
                    full.extend([(*q, 2.4) for q in feet] + [(*yard, 1.6)])
                    return along, ahead, np.array([e, f]), w, d
        print("   no room for", name)

    def thing(name, at, turn, r, *more):
        if free(*at, r) and road.query(at)[0] > 2.6 + r * .5:
            rows.append([name, round(float(at[0]), 2), round(float(at[1]), 2), round(float(turn) % math.tau, 3), *more])
            full.append((*at, r))
            return True

    built = 0
    if whole:
        for name, side, beside in (("manor", math.pi, ["wooden_crate_01", "wine_barrel_01"]), ("house_c", 2.1, ["woodpile", "wooden_barrels_01"]), ("house_c", -2.1, ["woodpile", "wooden_crate_02"]),
                ("farm", 1.1, ["wagon", "wooden_bucket_01"]), ("smithy", -1.1, ["woodpile", "wooden_barrels_01"]), ("house_a", -1.6, ["wine_barrel_01"])):
            got = house(name, gate + side)
            if not got:
                continue
            built += 1
            along, ahead, at, w, d = got
            for k, what in enumerate(beside):
                s = 1 if k else -1
                more = () if what in ("woodpile", "wagon") else (1.0, 0 if what == "wooden_barrels_01" else -1)
                spot = at + along * s * (w + (2.4 if what == "wagon" else .4)) + ahead * (d + (.3 if what == "wagon" else 1.0))
                full_ = full[:]
                full[:] = [q for q in full if math.hypot(q[0] - spot[0], q[1] - spot[1]) > 3.1 or q[2] != 2.4]
                thing(what, spot, math.atan2(*ahead), 1.6 if what == "wagon" else .7, *more)
                full[:] = full_ + full[-1:]
        for r in (15, 18, 12, 21):
            if any(thing("well", (x + math.sin(gate + a) * r, z + math.cos(gate + a) * r), gate + a + math.pi, 2.2) for a in (math.pi * .8, -math.pi * .8, math.pi * .5, -math.pi * .5)):
                break
    else:
        for name, side in (("town_ruin", math.pi), ("ruin", 2.0), ("town_ruin", -2.0), ("ruin", 1.0)):
            built += house(name, gate + side) is not None
        for k in range(26):
            a, r = rng.uniform(0, math.tau), rng.uniform(12, 34)
            thing(["debris_0", "debris_1", "grave", "grave"][k % 4], (x + math.sin(a) * r, z + math.cos(a) * r), rng.uniform(0, math.tau), 2.4 if k % 4 < 2 else 1.0)
    # The gate: guns that look down the road, spikes outside, lights on both sides
    out, across = np.array([math.sin(gate), math.cos(gate)]), np.array([math.cos(gate), -math.sin(gate)])
    here = np.array(way)
    for s in (-1, 1) if whole else ():
        for far in (7.0, 9.5, 12.0):
            if thing("cannon_01", here - out * 7.5 + across * s * far, gate, 1.1, 1.5, -1):
                break
        thing("torch", here - out * 1.6 + across * s * 4.6, 0, .4)
        for far in (8.0, 12.5, 17.0):
            thing("spikes", here + out * 11 + across * s * far, gate, 1.6)
    # Palisades wherever the ring is still open, but for the road
    n = 0
    rows[:] = [b for b in rows if b[0] != "palisade"]
    for k in range(int(math.tau * (RING + .8) / 3.8)) if whole else ():
        a = k * 3.8 / (RING + .8) + gate + 4.8 / RING
        e, f = x + math.sin(a) * (RING + .8), z + math.cos(a) * (RING + .8)
        def off(q):
            u = (e - q[0]) * math.sin(q[2]) + (f - q[1]) * math.cos(q[2])
            return abs(u) > 11.1 or math.hypot(e - q[0], f - q[1]) > 13
        if all(off(q) for q in walls) and road.query((e, f))[0] > 4.2 and math.hypot(e - bell[0], f - bell[1]) > 3.4:
            rows.append(["palisade", round(e, 2), round(f, 2), round(a % math.tau, 3)])
            n += 1
    print(p[0].encode("ascii", "replace").decode(), p[5], built, "houses,", n, "palisades,", sum(b[0] == "cannon_01" for b in rows), "guns,", len(rows), "things")


for i, p in enumerate(wide["places"]):
    if p[5] in ("fort", "ruin") and not any(b[0] in ("manor", "town_ruin") for b in p[6]):
        fill(p, np.random.default_rng(400 + i))
(LAND / "wide.json").write_text(json.dumps(wide, separators=(",", ":"), ensure_ascii=False), "utf8")
