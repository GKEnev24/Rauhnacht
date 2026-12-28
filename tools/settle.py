"""What people have built in a village: used by make_wide.py and make_sides.py."""
import math

import numpy as np
from scipy.spatial import cKDTree


def lay(P, name, x, z, r, kind, seed):
    """Houses along the roads with their doors to them, what belongs to such a place in the middle, and the bell at the way in.
    P holds the points of the roads, four metres apart. Rows are [name, x, z, turn], and [name, x, z, turn, size, child] for scanned things."""
    q = np.random.default_rng(seed)
    out, taken = [], []
    here = P[np.hypot(P[:, 0] - x, P[:, 1] - z) < r + 30]
    road_ = cKDTree(here)
    face = lambda a, b, c, d: round(math.atan2(c - a, d - b), 3)

    def put(n, a, b, turn, wide=8., gap=4., *more):
        if road_.query([a, b])[0] < gap or any(math.hypot(a - t[0], b - t[1]) < wide + t[2] for t in taken):
            return False
        taken.append((a, b, wide))
        out.append([n, round(a, 2), round(b, 2), round(turn, 3), *more])
        return True

    def at_road(n, wide, gap, lo=0., hi=1.):
        """The free place beside a road that lies nearest to the middle."""
        for k in np.argsort(np.hypot(here[:, 0] - x, here[:, 1] - z) + q.uniform(0, 14, len(here))):
            a, b = here[k]
            if not lo * r <= math.hypot(a - x, b - z) <= hi * r:
                continue
            t = here[min(k + 1, len(here) - 1)] - here[max(k - 1, 0)]
            if np.hypot(*t) > 20 or np.hypot(*t) < .1:
                continue
            t = t / np.hypot(*t)
            for side in q.permutation([-1, 1]):
                c, d = a - t[1] * side * gap, b + t[0] * side * gap
                if math.hypot(c - x, d - z) < r + 4 and put(n, c, d, face(c, d, a, b) + q.normal(0, .05), wide, gap - 3):
                    return True
        return False

    # The bell first: somebody who comes looks for it
    at_road("bell", 5, 7.5, .5, 1.)
    bell = [out[-1][1], out[-1][2]]
    out.clear()
    many = {"town": 40, "village": 19, "hamlet": 9, "mine": 9, "farm": 3, "burnt": 5, "abbey": 4, "fort": 0, "ruin": 0}[kind]
    if kind in ("town", "village"):
        at_road("inn", 11, 14, 0, .6)
        at_road("church", 15, 21, 0, .9)
        at_road("smithy", 9, 12, 0, .8)
    if kind == "town":
        at_road("manor", 11, 15, 0, .7)
    if kind == "farm":
        at_road("farm", 11, 16)
    if kind == "abbey":
        a, b = x + 26, z - 30
        for turn in range(12):
            c, d = x + math.cos(turn * .52) * 40, z + math.sin(turn * .52) * 40
            if put("abbey", c, d, face(c, d, x, z), 24, 14):
                break
    if kind == "mine":
        at_road("smithy", 9, 12)
        for k in range(3):
            out.append(["mine_frame", round(x - 40, 2), round(z - 34 - k, 2), 0])
        taken.append((x - 40, z - 35, 6))
    if kind == "burnt":
        for k in range(13):
            at_road("ruin", 7.5, 11.5)
    if kind in ("fort", "ruin"):
        c = here[np.argmin(np.hypot(here[:, 0] - x, here[:, 1] - z))]
        n, stand = 10 if kind == "fort" else 7, []
        for k in range(n):
            a = k / 10 * math.tau + .16
            e, f = x + math.cos(a) * 40, z + math.sin(a) * 40
            if road_.query([e, f])[0] > 13:
                # Its long side lies along the ring. The piece has its zero at one end, 11.1 m from its middle
                turn = math.pi - a
                out.append(["modular_fort_01", round(x + math.cos(a) * 41.9 - math.sin(turn) * 11.1, 2), round(z + math.sin(a) * 41.9 - math.cos(turn) * 11.1, 2), round(turn, 3), 1.5, 6])
                taken.append((e, f, 11))
                stand.append(k)
        # A palisade in the gap between two walls, open where the road goes through or a wall has fallen
        for k in stand if kind == "fort" else []:
            a = (k + .5) / 10 * math.tau + .16
            e, f = x + math.cos(a) * 41.6, z + math.sin(a) * 41.6
            if (k + 1) % 10 in stand and road_.query([e, f])[0] > 5:
                out.append(["palisade", round(e, 2), round(f, 2), round(math.pi / 2 - a, 3)])
        for k in range(7):
            a = q.uniform(0, math.tau)
            put("tent" if kind == "fort" else "ruin", x + math.cos(a) * 24, z + math.sin(a) * 24, face(x + math.cos(a) * 24, z + math.sin(a) * 24, x, z), 5.5, 6)
    for k in range(many):
        n = str(q.choice(["house_a", "house_b", "house_c", "house_d"]))
        if not at_road(n, 8.2, 12.5 + q.uniform(-1, 1.5)):
            # No room beside the road: a second row behind the first
            for turn in range(60):
                a, e = q.uniform(0, math.tau), r * math.sqrt(q.uniform(.05, .95))
                c, d = x + math.cos(a) * e, z + math.sin(a) * e
                near = here[road_.query([c, d])[1]]
                if put(n, c, d, face(c, d, *near), 9.5, 11):
                    break
    for k in range(400):
        a, e = q.uniform(0, math.tau), q.uniform(3, 15)
        if put("fire", x + math.cos(a) * e, z + math.sin(a) * e, 0, 2.5, 4.5):
            break
    for k in range(5, len(here) - 1, 8 if kind in ("town", "village") else 15):
        a, b = here[k]
        t = here[k + 1] - here[k - 1]
        if .1 < np.hypot(*t) < 20 and math.hypot(a - x, b - z) < r + 12:
            t = t / np.hypot(*t) * (3.6 if (k // 8) % 2 else -3.6)
            put("torch", a - t[1], b + t[0], 0, .8, 3.0)
    small = [("woodpile", 1.8, None), ("wooden_barrels_01", 1.3, 1.), ("wine_barrel_01", .8, 1.), ("wooden_crate_02", .9, 1.), ("wooden_crate_01", .9, 1.), ("wooden_bucket_01", .5, 1.), ("fence", 2.4, None), ("stone_wall", 2.4, None), ("grave", 1.2, None)]
    homes = [o for o in out if o[0].startswith("house") or o[0] in ("inn", "smithy", "farm")]
    for h_ in homes:
        for k in range(3):
            n, w_, s_ = small[int(q.integers(0, 8))]
            a = h_[3] + q.choice([-1, 1]) * q.uniform(1.1, 2.0)
            e = q.uniform(7.2, 9.6)
            c, d = h_[1] + math.sin(a) * e, h_[2] + math.cos(a) * e
            if road_.query([c, d])[0] > 3.6 and all(math.hypot(c - t[0], d - t[1]) > w_ + (t[2] * .72 if t[2] > 4 else t[2]) for t in taken):
                taken.append((c, d, w_))
                out.append([n, round(c, 2), round(d, 2), round(float(q.uniform(0, 6.28)) if s_ else round(h_[3] + math.pi / 2 * int(q.integers(0, 2)), 3), 3)] + ([1., -1] if s_ else []))
    return out, bell
