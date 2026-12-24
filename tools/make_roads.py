"""How far every metre of the valley lies from the middle of the nearest road, with a sign for left and right, so that the ground
shader can press two wheel ruts into it; and the same without the sign. Reads land.json; run after make_land.py. Writes pairs of
half floats: metres, +-8 and 0 to 8."""
import json
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parent.parent / "game/assets/land"
N, HALF = 1537, 768


def curve(p, gap=.25):
    p = np.array(p, float)
    p = p[np.r_[True, np.hypot(*np.diff(p, axis=0).T) > .5]]
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    s = np.arange(0, t[-1], gap)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    i = np.minimum(np.searchsorted(t, s, "right") - 1, len(p) - 2)
    u = ((s - t[i]) / (t[i + 1] - t[i]))[:, None]
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3)


z, x = np.mgrid[0:N, 0:N]
at = np.stack([x.ravel() - HALF, z.ravel() - HALF], -1).astype(float)
best = np.full(N * N, 8.0)
for line in json.load(open(OUT / "land.json"))["paths"]:
    c = curve(line)
    way = np.gradient(c, axis=0)
    d, i = cKDTree(c).query(at, distance_upper_bound=8)
    near = np.isfinite(d)
    off = at[near] - c[i[near]]
    w = way[i[near]]
    side = np.sign(w[:, 0] * off[:, 1] - w[:, 1] * off[:, 0])
    # Where a road joins another, the one laid first keeps its ruts
    take = np.abs(d[near]) < np.abs(best[near]) - .01
    k = np.flatnonzero(near)[take]
    best[k] = (d[near] * np.where(side == 0, 1, side))[take]
np.stack([best, np.abs(best)], -1).reshape(N, N, 2).astype("<f2").tofile(OUT / "road.bin")
print("near a road:", int((np.abs(best) < 3).sum()), "square metres")
