"""Nothing people have built stands in a road, and nothing stands before a door.

Run last, after make_steads.py. Measures every building, stall, well, fire and lamp in land.json and wide.json against the middle of
every road and street, and sets whatever stands in the way down on the nearest free ground, looking the way it did. With --check it only
tells, with --valley it leaves the places outside Kaltental alone. Reads and writes game/assets/land/: land.json and wide.json, and draws the map again (draw_map.py).
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

from draw_map import draw

LAND = Path(__file__).resolve().parent.parent / "game/assets/land"
# What a thing covers up to the height of a rider's head, with eaves, steps and balcony: left, right, back, front (from the models)
SIZE = {"house_a": (-4.3, 4.3, -3.5, 4.5), "house_b": (-4.2, 4.2, -4.0, 4.3), "house_c": (-5.0, 5.0, -3.8, 4.8), "house_d": (-3.8, 3.8, -4.0, 5.0), "inn": (-6.8, 6.8, -4.8, 5.8),
        "manor": (-7.8, 7.8, -5.3, 6.3), "church": (-5.1, 5.1, -11.6, 10.8), "smithy": (-4.4, 4.4, -3.7, 3.7), "farm": (-5.4, 5.4, -4.5, 4.8), "ruin": (-5.9, 4.9, -3.2, 3.2),
        "town_ruin": (-4.3, 4.3, -3.2, 3.6), "abbey": (-8.5, 8.4, -18.8, 21.4), "shrine": (-1.9, 1.6, -2.0, 2.0), "stall_0": (-1.6, 1.6, -1.0, 1.4), "stall_1": (-1.6, 1.6, -1.0, 1.4),
        "stall_2": (-1.6, 1.6, -1.0, 1.4), "well": (-1.4, 1.4, -1.2, 1.2), "tent": (-1.4, 1.4, -1.7, 1.7), "fence": (-2.1, 2.1, -.1, .1), "stone_wall": (-2.1, 2.1, -.3, .3),
        "palisade": (-2.0, 2.0, -.2, .2), "woodpile": (-1.4, 1.4, -.5, .5), "fire": (-1.6, 1.6, -1.6, 1.6),
        "wooden_barrels_01": (-1.0, 1.0, -1.0, 1.0)}
# The walls of a town and of the fortress stand at their gates on purpose, and the frames of a mine over the way into it
FIXED = {"modular_fort_01", "stone_fire_pit", "mine_frame"}
# What is left out where there is no room for it
CLUTTER = {"woodpile", "wooden_barrels_01", "wine_barrel_01", "wooden_bucket_01", "wooden_crate_01", "wooden_crate_02"}
FREE, SMALL = 2.2, 1.5          # metres from the middle of the road to a building, and to a lamp or a barrel


def fine(p, step=.5):
    p = np.array(p, float)[:, :2]
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    s = np.arange(0, t[-1] + .01, step)
    return np.c_[np.interp(s, t, p[:, 0]), np.interp(s, t, p[:, 1])]


def box(name):
    return SIZE.get(name, (-.4, .4, -.4, .4))


def gap(name, x, z, turn, tree):
    """From the edge of the thing to the nearest of the points; below 0 it lies inside."""
    a, b, c, d = box(name)
    near = tree.query_ball_point([x, z], math.hypot(max(-a, b), max(-c, d)) + 5)
    if not near:
        return 5.0
    p = tree.data[near] - (x, z)
    u, v = p @ (math.cos(turn), -math.sin(turn)), p @ (math.sin(turn), math.cos(turn))
    u, v = np.maximum(a - u, u - b), np.maximum(c - v, v - d)
    return float((np.hypot(np.maximum(u, 0), np.maximum(v, 0)) + np.minimum(np.maximum(u, v), 0)).min())


def floor(name, x, z, turn, more=0.0, front=0.0):
    """The thing's own ground as points half a metre apart."""
    a, b, c, d = box(name)
    u, v = np.meshgrid(np.linspace(a - more, b + more, max(int((b - a + 2 * more) * 2), 2)), np.linspace(c - more, d + more + front, max(int((d - c + 2 * more + front) * 2), 2)))
    return np.c_[x + u.ravel() * math.cos(turn) + v.ravel() * math.sin(turn), z - u.ravel() * math.sin(turn) + v.ravel() * math.cos(turn)]


def clear(rows, tree, trees, level, taken, only):
    """rows: [name, x, z, turn, setter]. Moves those that stand in a road; gives back what was moved."""
    moved, gone = [], []
    for i, (name, x, z, turn, put) in enumerate(rows):
        want = FREE if name in SIZE and name not in ("fence", "stone_wall", "palisade", "woodpile", "wooden_barrels_01") else SMALL
        if name in FIXED or gap(name, x, z, turn, tree) >= want - .05:
            continue
        if only:
            moved.append((name, x, z, None, None))
            continue
        house = want == FREE and name not in ("fire", "well", "shrine")
        near = [r for j, r in enumerate(rows) if j != i and math.dist((r[1], r[2]), (x, z)) < 45]
        spots = sorted((r, k) for r in np.arange(.5, 26, .5) for k in range(max(int(r * 6), 8)))
        for r, k in spots:
            a, b = x + r * math.sin(k / max(int(r * 6), 8) * math.tau), z + r * math.cos(k / max(int(r * 6), 8) * math.tau)
            if gap(name, a, b, turn, tree) < want:
                continue
            own = floor(name, a, b, turn, .5, 1.6 if house else 0.0)
            if np.ptp(level(own[:, 0], own[:, 1])) > (.6 if want == FREE else 1.0) or trees is not None and trees.query(own)[0].min() < 1.3 or taken.query([a, b])[0] < (9 if house else 4):
                continue
            mine = cKDTree(own)
            if any(math.dist((o[1], o[2]), (a, b)) < 30 and mine.query(floor(*o[:4]))[0].min() < .45 for o in near):
                continue
            rows[i] = [name, a, b, turn, put]
            put(round(a, 2), round(b, 2))
            moved.append((name, x, z, round(a, 2), round(b, 2)))
            break
        else:
            if name not in CLUTTER:
                sys.exit(f"no room for {name} at {x}, {z}")
            put(None, None)
            moved.append((name, x, z, "gone", ""))
            gone.append(i)
    for i in reversed(gone):
        del rows[i]
    return moved


# Half the depth and the width of the houses one can go into (town.gd), and how far to the side a thing reaches that leans on their wall
DOORS = {"house_a": (3.25, 8.0), "house_b": (3.0, 6.5), "house_c": (3.5, 9.5), "house_d": (3.75, 7.0), "inn": (4.5, 13.0), "manor": (5.0, 15.0), "farm": (3.5, 9.0)}
SIDE = {"woodpile": 1.4, "wooden_crate_02": .6}


def doorsteps(rows, only):
    """rows: [name, x, z, turn, setter]. What stands on the way to a door moves along the wall, or round the corner of the house."""
    moved = []
    for house in [o for o in rows if o[0] in DOORS]:
        deep, wide = DOORS[house[0]]
        n = max(1, int(wide / 2.7))
        door = (n // 2 + .5) * wide / n - wide / 2
        c, s = math.cos(house[3]), math.sin(house[3])
        inner = lambda o: ((o[1] - house[1]) * c - (o[2] - house[2]) * s, (o[1] - house[1]) * s + (o[2] - house[2]) * c)
        outer = lambda u, v: (house[1] + u * c + v * s, house[2] - u * s + v * c)
        gone = []
        for i, o in enumerate(rows):
            half = SIDE.get(o[0], .45)
            if o[0] in SIZE and o[0] not in ("woodpile", "wooden_barrels_01") or math.dist(o[1:3], house[1:3]) > 14:
                continue
            u, v = inner(o)
            if abs(u - door) > .85 + half or not deep - .2 < v < deep + 2.8:
                continue
            if only:
                moved.append((o[0], o[1], o[2], None, None))
                continue
            front = [(t, deep + .75, 0) for t in np.arange(-wide / 2 + half, wide / 2 - half + .01, .1) if abs(t - door) > .9 + half]
            spots = sorted(front, key=lambda q: abs(q[0] - u)) + [(q * (wide / 2 + .75), t, math.pi / 2) for q in (1, -1) for t in np.arange(deep - half - .3, -deep + half, -.2)]
            for a, b, turn in spots:
                x, z = outer(a, b)
                if all(q is o or q is house or cKDTree(floor(q[0], q[1], q[2], q[3])).query([[x, z], *[outer(a + (k if not turn else 0), b + (k if turn else 0)) for k in (-half, half)]])[0].min() > .5 for q in rows if math.dist(q[1:3], (x, z)) < 22):
                    rows[i] = [o[0], x, z, o[3] + turn, o[4]]
                    o[4](round(x, 2), round(z, 2), round(o[3] + turn, 3))
                    moved.append((o[0], o[1], o[2], round(x, 2), round(z, 2)))
                    break
            else:
                if o[0] not in CLUTTER:
                    sys.exit(f"no room for {o[0]} at {o[1]}, {o[2]}")
                o[4](None, None)
                moved.append((o[0], o[1], o[2], "gone", ""))
                gone.append(i)
        for i in reversed(gone):
            del rows[i]
    return moved


def main():
    only = "--check" in sys.argv
    land, wide = (json.loads((LAND / f).read_text("utf8")) for f in ("land.json", "wide.json"))
    n = 1537
    h = np.fromfile(LAND / "height.bin", "<f4").reshape(-1, n, n)[0]
    far = np.fromfile(LAND / "wide_h.bin", "<f2").reshape(3841, 3841)
    near_ = lambda x, z: h[np.clip(np.round(z + 768).astype(int), 0, n - 1), np.clip(np.round(x + 768).astype(int), 0, n - 1)]
    far_ = lambda x, z: far[np.round((z + 15360) / 8).astype(int), np.round((x + 15360) / 8).astype(int)].astype(float)
    trees = cKDTree(np.fromfile(LAND / "trees.bin", "<f4").reshape(-1, 6)[:, [0, 2]])
    # Where the horse dealers, the coachmen and the smuggler wait (stable.gd, coach.gd, smuggler.gd)
    taken = cKDTree([(27.4, 244.3), (22.0, 247.5), (-220, 2407.7), (1041.8, 5118.4), (2239.5, 8818.3), (597.5, -2784.7), (3363.3, 376.2), (5.9, 361.7), (-352.1, 2605.1), (845.3, 5070.7), (2245.3, 8984.3),
                     (805.8, -2762.2), (3364.1, 356.5), (-39.3, 259.3), (-359.7, 2583.5), (950.8, 5350.6), (2233.9, 8868.7), (642.8, -2584.7), (3248.4, 218.7)])
    roads = [fine(r) for r in wide["roads"]] + [fine(r) for r in land["paths"]]
    moved = []

    def stand(row, x="", z=3):
        """Sets a row of land.json down: its height goes with it, and the bell of a shrine too."""
        def put(a, b, turn=None):
            if a is None:
                (land["buildings"] if row in land["buildings"] else land["props"]).remove(row)
                return
            if turn is not None:
                row[4] = turn
            for s in land["shrines"]:
                if row[0] == "shrine" and (s[1], s[3]) == (row[1], row[3]):
                    s[1], s[2], s[3] = a, round(float(near_(np.array(a), np.array(b))), 2), b
            row[2] = round(row[2] + float(near_(np.array(a), np.array(b)) - near_(np.array(row[1]), np.array(row[3]))), 2)
            row[1], row[3] = a, b
        return put
    # The square of Kaltental and the fires of the camps are places, not roads through them
    rows = [[b[0], b[1], b[3], b[4], stand(b)] for b in land["buildings"] + land["props"]]
    moved += [("Kaltental", *m) for m in doorsteps(rows, only)]
    moved += [("Kaltental", *m) for m in clear(rows, cKDTree(np.vstack(roads)), trees, near_, taken, only)]
    for p in wide["places"] if "--valley" not in sys.argv else []:
        # The last two of a city are the ways between the stalls of its market (make_towns.py), and no streets
        lanes = p[8][:-2] if p[5] == "city" else p[8]
        streets = [fine(r) for r in lanes if len(r) > 1]
        tree = cKDTree(np.vstack([r for r in roads + streets if np.hypot(*(r - (p[1], p[3])).T).min() < p[4] + 40]))

        def put_in(row):
            def put(a, b, turn=None):
                if a is None:
                    p[6].remove(row)
                    return
                row[1], row[2], row[3] = a, b, row[3] if turn is None else turn
            return put
        rows = [[b[0], b[1], b[2], b[3], put_in(b)] for b in p[6]]

        def bell(a, b, turn=None, at=p[7]):
            at[0], at[1] = a, b
        rows.append(["shrine", *p[7][:2], 0.0, bell])
        moved += [(p[0], *m) for m in doorsteps(rows, only)]
        moved += [(p[0], *m) for m in clear(rows, tree, None, far_, taken, only)]
    for place, name, x, z, a, b in moved:
        print(place.encode("ascii", "replace").decode(), name, (round(x, 1), round(z, 1)), "stands in the way" if a is None else "no room, left out" if a == "gone" else f"-> ({a}, {b}), {math.dist((x, z), (a, b)):.1f} m")
    print(len(moved), "in the way" if only else "moved")
    if not only:
        (LAND / "land.json").write_text(json.dumps(land), "utf8")
        (LAND / "wide.json").write_text(json.dumps(wide, ensure_ascii=True, separators=(",", ":")), "utf8")
        draw()
    sys.exit(1 if only and moved else 0)


main()
