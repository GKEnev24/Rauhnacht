"""The small things of the country outside the valley: beside the roads wherever they were empty, and out where no road goes.

Run after make_wide.py, make_steads.py and make_herbs.py. Reads what those have written and the lists in waysides.gd,
writes game/assets/land/country.json: rows of [x, z, kind, turned by] and for a signpost
[name, km, name, km, side on which the first one lies]. The game remembers what is done by the number of a row:
new rows go to the end. With --sides it leaves the rows there are and fills the west and the east; an old row whose ground
the new valleys have made steep goes to the nearest place that suits it.
"""
import json
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, maximum_filter
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent
LAND = ROOT / "game/assets/land"
M, W, H, HX, HZ = 8.0, 3841, 3841, 15360.0, 15360.0
rng = np.random.default_rng(3107)
read = lambda n: json.loads((LAND / n).read_text("utf8"))
wide, steads, stages = read("wide.json"), read("steads.json"), read("stages.json")
h = np.fromfile(LAND / "wide_h.bin", "<f2").reshape(H, W).astype("f4")
wet = np.asarray(Image.open(LAND / "wide_m.bin"))[..., 2].astype("f4")
grid = lambda a, x, z: map_coordinates(a, [(np.asarray(z, float) + HZ) / M, (np.asarray(x, float) + HX) / M], order=1, mode="nearest")

BESIDE = 95.0   # metres from the nearest other thing before a road counts as empty
ROADS = ["lantern", "sign", "cache", "cart", "snare", "robbers", "cairn", "well", "logs", "lantern", "feeder", "cache", "sign", "robbers", "snare", "logs"]
WILD = ["cache", "snare", "feeder", "cairn", "robbers", "logs", "cache", "well", "snare", "cairn"]
OPEN = 330.0
ROOM = {"cart": 5.0, "robbers": 7.0, "feeder": 4.0, "logs": 4.0, "view": 3.0}

roads = []
for r in wide["roads"]:
    r = np.array(r, float)[:, [0, -1]]
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(r, axis=0).T))])
    t = np.arange(0, s[-1], 4.0)
    roads.append(np.stack([np.interp(t, s, r[:, 0]), np.interp(t, s, r[:, 1])], -1))
every = np.vstack(roads)

# x, z, how much room it keeps for itself
src = (ROOT / "game/scripts/world/waysides.gd").read_text("utf8")
keep = [(s[1], s[3], s[4] + 8) for s in steads] + [(p[1], p[3], p[4] + 12) for p in wide["places"]]
for name, far in (("CAMPS", 45), ("WAGONS", 14), ("SEAMS", 10), ("HOLES", 14), ("RINKS", 60), ("BUTTS", 60), ("BOUTS", 20), ("TRAILS", 10)):
    block = re.search(r"const " + name + r" := \[(.*?)\]\n(?=const|##|\n)", src, re.S).group(1)
    keep += [(float(a), float(b), far) for a, b in re.findall(r'\[(?:"[^"]*", )?(-?\d+(?:\.\d+)?), (-?\d+(?:\.\d+)?)', block)]
keep += [(q["to"][0], q["to"][1], max(q["r"], 40) + 40) for q in stages.values()] + [(p[0], p[1], 70) for p in stages["march"]["line"]]
keep += [(a[0], a[1], 4) for a in read("herbs.json")]
# The posts where rides and sledge runs begin
for name in ("RIDES", "RUNS"):
    for a, b in re.findall(r'\["[^"]*", (\d+), (\d+)', re.search(r"const " + name + r" := (\[.*?\]\])", src, re.S).group(1)):
        q = wide["roads"][int(a)][int(b)]
        keep.append((q[0], q[-1], 16))
found = []


class Kept:
    """The same rows as one array that grows, so that a question costs no copy of them all."""
    def __init__(self, rows):
        self.a, self.n = np.zeros((40000, 3)), 0
        for r in rows:
            self.append(r)

    def append(self, r):
        self.a[self.n] = r
        self.n += 1

    all = property(lambda self: self.a[:self.n])

    # Herbs are too small to fill a road
    def off(self, x, z):
        k = self.all
        return np.hypot(k[:, 0] - x, k[:, 1] - z)[k[:, 2] != 4].min()


keep = Kept(keep)
ways = cKDTree(every)


def fits(x, z, kind, road):
    if max(abs(x), abs(z)) < 768 + 40 or abs(x) > HX * .93 or abs(z) > HZ * .94:
        return False
    k = keep.all
    r = ROOM.get(kind, 2.5)
    if np.any(np.hypot(k[:, 0] - x, k[:, 1] - z) < k[:, 2] + r) or ways.query((x, z))[0] < road:
        return False
    a = np.arange(0, 6.28, .7)
    y = grid(h, x + np.cos(a) * r * 1.4, z + np.sin(a) * r * 1.4)
    return y.max() - y.min() < (1.1 if kind in ("cart", "well", "feeder", "robbers", "logs") else 1.8) and grid(wet, x + np.cos(a) * 16, z + np.sin(a) * 16).min() > 126


def put(x, z, kind, turn, more=()):
    found.append([round(float(x), 1), round(float(z), 1), kind, round(float(turn) % (2 * math.pi), 3), *more])
    keep.append((x, z, 6))


def end_of(p):
    """The place a road's end belongs to, and how far that still is."""
    near = min(wide["places"] + [["Kaltental", 0, 0, 0]], key=lambda q: math.hypot(q[1] - p[0], q[3] - p[1]))
    return near[0], math.hypot(near[1] - p[0], near[3] - p[1])


SIDES = "--sides" in sys.argv
if SIDES:
    found = read("country.json")
    for r in found:
        keep.append((r[0], r[1], 6))
    moved = 0
    for i, r in enumerate(found):
        room, a = ROOM.get(r[2], 2.5), np.arange(0, 6.28, .7)
        y = grid(h, r[0] + np.cos(a) * room * 1.4, r[1] + np.sin(a) * room * 1.4)
        if r[2] == "sign" or y.max() - y.min() < 2.4:
            continue
        for far in range(12, 700, 12):
            spots = [(r[0] + math.cos(t) * far, r[1] + math.sin(t) * far) for t in np.arange(0, 6.28, min(12 / far, .8))]
            spot = next((p for p in spots if fits(*p, r[2], 14)), None)
            if spot:
                r[0], r[1] = round(float(spot[0]), 1), round(float(spot[1]), 1)
                keep.append((*spot, 6))
                moved += 1
                break
    print("moved to better ground", moved)
old = len(found)
turn_i = 0
for line in roads[24:] if SIDES else roads:
    a, b = end_of(line[0]), end_of(line[-1])
    k = 6
    while k < len(line) - 6:
        p = line[k]
        if keep.off(*p) < BESIDE:
            k += 2
            continue
        t = line[k + 2] - line[k - 2]
        t /= np.hypot(*t)
        done = False
        for kind in (ROADS[(turn_i + j) % len(ROADS)] for j in range(4)):
            for s in ((1, -1) if turn_i % 2 else (-1, 1)):
                side = np.array([-t[1], t[0]]) * s
                for away in ((5.2, 6.5) if kind in ("sign", "lantern") else (9.0, 12.0, 16.0) if kind != "robbers" else (17.0, 22.0)):
                    x, z = p + side * away
                    if not done and fits(x, z, kind, 4.6 if kind in ("sign", "lantern") else 6.0 + ROOM.get(kind, 2.5) * .5):
                        look = math.atan2(-side[0], -side[1])
                        more = ()
                        if kind == "sign":
                            # Whoever reads it has its own right hand on his right
                            first = 1 if -t[0] * math.cos(look) + t[1] * math.sin(look) > 0 else -1
                            more = ([a[0], round((k * 4 + a[1]) / 1000, 1), b[0], round(((len(line) - k) * 4 + b[1]) / 1000, 1), first],)
                        put(x, z, kind, look, more)
                        done = True
            if done:
                break
        turn_i += 1
        k += 8 if done else 3
beside = len(found)

# Heights from which one sees far: higher than everything for a quarter of a mile round
top = (h == maximum_filter(h, 51))
zz, xx = np.nonzero(top)
order = rng.permutation(len(zz))
views = 0
for i in order:
    x, z = xx[i] * M - HX, zz[i] * M - HZ
    if SIDES and abs(x) < 4300:
        continue
    if fits(x, z, "view", 25) and all(math.hypot(q[0] - x, q[1] - z) > 700 for q in found if q[2] == "view"):
        put(x, z, "view", rng.uniform(0, 6.28))
        views += 1
# And everything else where nobody has trodden a path
for _ in range(48000):
    x, z = rng.uniform(-HX * .92, HX * .92), rng.uniform(-HZ * .93, HZ * .93)
    if SIDES and abs(x) < 4300:
        continue
    if keep.off(x, z) < OPEN:
        continue
    kind = WILD[len(found) % len(WILD)]
    if fits(x, z, kind, 60):
        put(x, z, kind, rng.uniform(0, 6.28))

json.dump(found, open(LAND / "country.json", "w", encoding="utf8"), separators=(",", ":"), ensure_ascii=False)
k = keep.all[keep.all[:, 2] != 4]
worst, share = 0, []
for line in roads:
    run = 0
    for p in line:
        run = 0 if np.min(np.hypot(k[:, 0] - p[0], k[:, 1] - p[1]) - np.where(k[:, 2] > 60, k[:, 2], 0)) < 45 or max(abs(p)) < 768 else run + 4
        worst = max(worst, run)
print("beside the roads", beside - old, "views", views, "in the open", len(found) - beside - views, "longest empty stretch of road", worst, "m")
print({q: sum(f[2] == q for f in found) for q in sorted({f[2] for f in found})})
