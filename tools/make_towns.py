"""The four walled cities of the country: Salzbrück in the south, Obergmünd in the north, Silberach in the west and Marktau in the east.

Run after make_sides.py and before make_steads.py; with --sides it leaves the seventeen old places as they are. Levels the ground they stand on (wide_h.bin), draws their streets into the road
mask (wide_m.bin) and lays them out anew in wide.json: a market square with stalls and a well, streets round and across, houses wall
beside wall with their doors to the street, and the town wall with a gate on every road. The bell of a place stays where it was.
Every place in wide.json gets one more entry: its streets, along which the people who live there walk (game/scripts/world/town.gd).
Running it twice changes nothing.
"""
import io
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parent.parent / "game/assets/land"
M, W, H, HX, HZ = 8.0, 3841, 3841, 15360.0, 15360.0
CITIES = {"Salzbrück": 118, "Obergmünd": 100, "Silberach": 112, "Marktau": 108}
OLD = 17 if "--sides" in sys.argv else 0
# name: width along the street, depth, both without the eaves
HOUSES = {"house_a": (8, 6.5), "house_b": (6.5, 6), "house_c": (9.5, 7), "house_d": (7, 7.5), "inn": (13, 9), "manor": (15, 10), "church": (9, 21), "smithy": (7.6, 6)}

land = json.loads((OUT / "wide.json").read_text("utf8"))
h = np.fromfile(OUT / "wide_h.bin", "<f2").reshape(H, W).astype("f4")
mask = np.array(Image.open(io.BytesIO((OUT / "wide_m.bin").read_bytes())))
X, Z = np.meshgrid(np.arange(W) * M - HX, np.arange(H) * M - HZ)
fine = lambda l, step=2.0: (lambda q, t: np.stack([np.interp(np.arange(0, t[-1] + .01, step), t, q[:, k]) for k in (0, 1)], -1))(np.array(l, float), np.r_[0, np.cumsum(np.hypot(*np.diff(np.array(l, float), axis=0).T))])
roads = [fine(r) for r in land["roads"]]


def box(x, z, turn, w, d):
    """Corners of a house; its door looks along turn."""
    f, s = np.array([math.sin(turn), math.cos(turn)]), np.array([math.cos(turn), -math.sin(turn)])
    return np.array([[x, z] + f * a * d / 2 + s * b * w / 2 for a, b in ((1, 1), (1, -1), (-1, -1), (-1, 1))])


def apart(a, b):
    for p in (a, b):
        for i in range(2):
            n = p[i + 1] - p[i]
            n = np.array([-n[1], n[0]])
            u, v = a @ n, b @ n
            if u.max() < v.min() or v.max() < u.min():
                return True
    return False


def city(place, r, seed):
    q = np.random.default_rng(seed)
    x, z, bell = place[1], place[3], place[7]
    mid = np.array([x, z], float)
    near = np.vstack([l[np.hypot(*(l - mid).T) < r + 30] for l in roads])
    c = near[np.argmin(np.hypot(*(near - mid).T))]
    lines = [l[np.hypot(*(l - mid).T) < r - 2] for l in roads]
    lines = [l for l in lines if len(l) > 3]
    k = min(range(len(near) - 1), key=lambda i: np.hypot(*(near[i] - c)))
    t = near[min(k + 3, len(near) - 1)] - near[max(k - 3, 0)]
    t = t / max(np.hypot(*t), .01)
    s = np.array([-t[1], t[0]])
    # ---- Streets: two rings, and ways out from the square between the roads
    old = cKDTree(near)
    new = []
    for part in (.44, .76):
        ring = np.array([mid + r * part * np.array([math.sin(a), math.cos(a)]) * (1 + .05 * math.sin(3 * a + seed)) for a in np.linspace(0, math.tau, 90)])
        run = []
        for p in ring:
            run.append(p)
            if old.query(p)[0] < 3.0 and len(run) > 4:
                new.append(np.array(run))
                run = [p]
        if len(run) > 3:
            new.append(np.array(run))
    out = sorted(math.atan2(*(l[-1 if np.hypot(*(l[-1] - mid)) > np.hypot(*(l[0] - mid)) else 0] - mid)) for l in lines)
    for a in np.arange(0, math.tau, math.tau / 9) + .3:
        if min(abs((a - b + math.pi) % math.tau - math.pi) for b in out) > .42:
            d = np.array([math.sin(a), math.cos(a)])
            new.append(np.array([c + d * 14, mid + d * r * .30, mid + d * r * .56, mid + d * r * .80]))
    new = [fine(l) for l in new]
    streets = lines + new
    every = np.vstack(streets)
    tree = cKDTree(every)
    # ---- The square: along the road, open on both sides of it
    SQ = (23.0, 17.0)
    inside = lambda p, more=0.0: np.all(np.abs(np.stack([(p - c) @ t, (p - c) @ s], -1)) < np.array(SQ) + more, axis=-1)
    things, taken = [], [box(*(c), math.atan2(*t), 2 * SQ[1], 2 * SQ[0]), box(bell[0], bell[1], 0, 6, 6)]
    row = lambda n, p, turn, *more: things.append([n, round(float(p[0]), 2), round(float(p[1]), 2), round(float(turn), 3), *more])
    at = lambda a, b: c + t * a + s * b

    def build(n, p, turn, room=.8):
        w, d = HOUSES[n]
        me = box(*p, turn, w + room, d + room)
        edge = np.vstack([me[i] + (me[(i + 1) % 4] - me[i]) * u for i in range(4) for u in (np.linspace(0, 1, 6)[:, None],)])
        if tree.query(np.vstack([edge, [p]]))[0].min() < 3.3 or np.hypot(*(edge - mid).T).max() > r - 9 or any(not apart(me, o) for o in taken):
            return False
        taken.append(me)
        row(n, p, turn)
        return True

    # What stands round the square
    for n, side, along in (("church", 1, 0), ("inn", -1, -9), ("manor", -1, 9), ("smithy", 1, 17)):
        done = False
        for off in np.arange(0, 26, 1.0):
            for e in (1, -1):
                p = at(along + off * e, side * (SQ[1] + HOUSES[n][1] / 2 + 1.0 + off * .15))
                if not done and build(n, p, math.atan2(*(-s * side))):
                    done = True
        for off in range(4, len(every), 3) if not done else []:
            for side_ in (1, -1):
                u = every[min(off + 1, len(every) - 1)] - every[off - 1]
                if done or not .1 < np.hypot(*u) < 8:
                    continue
                u = np.array([-u[1], u[0]]) / np.hypot(*u) * side_
                done = build(n, every[off] + u * (HOUSES[n][1] / 2 + 4.6), math.atan2(*-u))
        print("  ", n, "stands" if done else "HAS NO ROOM")
    # Houses, nearest to the square first
    spots = []
    for l in streets:
        for i in range(1, len(l) - 1):
            u = l[i + 1] - l[i - 1]
            u = u / max(np.hypot(*u), .01)
            for e in (1, -1):
                spots.append((np.hypot(*(l[i] - c)), *l[i], -u[1] * e, u[0] * e))
    for _, a, b, u, v in sorted(spots):
        for n in q.permutation(["house_a", "house_b", "house_c", "house_d"])[:2]:
            if build(str(n), (a + u * (HOUSES[n][1] / 2 + q.uniform(4.2, 5.2)), b + v * (HOUSES[n][1] / 2 + 4.6)), math.atan2(-u, -v) + q.normal(0, .02), .7):
                break
    homes = sum(o[0].startswith("house") for o in things)
    # The market: stalls along both sides of the square with their counters to the road, a well and a fire
    for i, (a, b) in enumerate([(-15, 11), (-7.5, 11.5), (0, 11), (7.5, 11.5), (-15, -11), (-7.5, -11.5), (0, -11)]):
        row("stall_%d" % (i % 3), at(a, b), math.atan2(*(-s * np.sign(b))))
    row("well", at(8.0, -9.5), .4)
    row("fire", at(16, -9), 0)
    for a, b in ((-20, 6), (-20, -6), (20, 6), (20, -4.5), (-3.7, 13.5), (3.7, 13.5)):
        row("torch", at(a, b), 0)
    for a, b, n in ((-11, 13, "wooden_crate_02"), (-3.8, 14.6, "wine_barrel_01"), (4, 14.4, "wooden_barrels_01"), (-11, -13.4, "wooden_crate_01"), (-3.6, -14, "wine_barrel_01"), (11, 13.6, "woodpile")):
        row(n, at(a, b), q.uniform(0, 6), *([] if n == "woodpile" else [1.0, -1]))
    # Lights along the streets, and what leans against the houses
    lit = [np.array(o[1:3]) for o in things if o[0] == "torch"]
    for l in streets:
        for i in range(8, len(l) - 2, 6):
            u = l[i + 1] - l[i - 1]
            u = np.array([-u[1], u[0]]) / max(np.hypot(*u), .01) * (3.3 if (i // 6) % 2 else -3.3)
            p = l[i] + u
            if not inside(p, 3) and all(np.hypot(*(p - o)) > 21 for o in lit) and tree.query(p)[0] > 2.9 and all(not apart(box(*p, 0, .6, .6), o) for o in taken):
                lit.append(p)
                row("torch", p, 0)
    small = ["wooden_barrels_01", "wine_barrel_01", "wooden_crate_02", "wooden_crate_01", "wooden_bucket_01", "woodpile"]
    for o in [o for o in things if o[0].startswith("house") or o[0] == "inn"]:
        w, d = HOUSES[o[0]]
        for e in (1, -1):
            n = small[int(q.integers(0, 6))]
            f, g = np.array([math.sin(o[3]), math.cos(o[3])]), np.array([math.cos(o[3]), -math.sin(o[3])])
            p = np.array(o[1:3]) + f * (d / 2 + .75) + g * e * w * .33
            if q.random() < .55 and tree.query(p)[0] > 3.0:
                row(n, p, o[3] if n == "woodpile" else q.uniform(0, 6), *([] if n == "woodpile" else [1.0, -1]))
    # ---- The wall, open where a road goes through, with a tower on either side
    S, L = .62, 14.8 * .62
    gate = cKDTree(near)
    n = int(math.tau * r / L)
    for i in range(n):
        a, b = [mid + r * np.array([math.sin(u), math.cos(u)]) for u in (i / n * math.tau, (i + 1) / n * math.tau)]
        if gate.query((a + b) / 2)[0] > 8.6 and min(gate.query(a)[0], gate.query(b)[0]) > 4.5:
            row("modular_fort_01", a, math.atan2(*(b - a)), S, 6 if i % 3 else 9)
        else:
            for p in (a, b):
                if 5.6 < gate.query(p)[0] and all(np.hypot(p[0] - o[1], p[1] - o[2]) > 5 for o in things if o[-1] == 1 and len(o) > 5):
                    row("modular_fort_01", p, i, .42, 1)
    # ---- Level ground, streets in the snow, no trees
    e = np.hypot(X - x, Z - z)
    near_ = e < r + 220
    y = place[2]
    h[near_] = np.clip(h[near_], y - .42 * np.maximum(e[near_] - r - 8, 0), y + .42 * np.maximum(e[near_] - r - 8, 0))
    near_ = e < r + 70
    mask[..., 1][near_] = np.minimum(mask[..., 1][near_], np.clip((e[near_] - r - 14) * 5, 0, 255))
    near_ = e < r
    P = np.stack([X[near_], Z[near_]], -1)
    d, i = tree.query(P)
    d = np.where(inside(P, -2), 1.2, d)
    T = np.vstack([np.gradient(l, axis=0) for l in streets])
    side = np.where(T[i, 0] * (P - every[i])[:, 1] - T[i, 1] * (P - every[i])[:, 0] < 0, -1, 1)
    less = d * 4 < mask[..., 3][near_]
    for ch, v in ((0, np.clip(128 + d * side * 2, 0, 255)), (3, np.clip(d * 4, 0, 255))):
        m = mask[..., ch][near_]
        m[less] = v[less].round().astype("u1")
        mask[..., ch][near_] = m
    print(ascii(place[0]), "houses", homes, "wall", sum(o[0].startswith("modular") for o in things), "things", len(things))
    place[6] = things
    return [[[round(float(a), 1), round(float(b), 1)] for a, b in l[::3]] for l in streets] + [[[round(float(v), 1) for v in at(a, b)] for a, b in ((-20, b_), (-10, b_), (0, b_), (10, b_), (20, b_))] for b_ in (-6, 6)]


for i, p in enumerate(land["places"]):
    if i < OLD:
        continue
    if p[0] in CITIES:
        p[4] = CITIES[p[0]]
        p[5] = "city"
        streets = city(p, CITIES[p[0]], 11 + i)
    else:
        mid = np.array([p[1], p[3]], float)
        streets = [[[round(float(a), 1), round(float(b), 1)] for a, b in l[np.hypot(*(l - mid).T) < p[4] + 15][::3]] for l in roads]
        streets = [l for l in streets if len(l) > 1]
    p[8:] = [streets]
json.dump(land, open(OUT / "wide.json", "w"))
h.astype("<f2").tofile(OUT / "wide_h.bin")
b = io.BytesIO()
Image.fromarray(mask, "RGBA").save(b, "PNG")
(OUT / "wide_m.bin").write_bytes(b.getvalue())
