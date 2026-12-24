"""What makes a MakeHuman figure a person: hair that grows out of the scalp, clothes that lie over each other, shade where things touch."""
import math

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

import skel

# How a head is combed: lengths in metres, cards, how thick the hair lies
STYLES = {
    "back": dict(L=(.08, .15), n=2300, thick=.013, w=.012), "tonsure": dict(L=(.03, .05), n=1500, thick=.010, w=.010),
    "messy": dict(L=(.045, .085), n=2500, thick=.020, w=.010), "crop": dict(L=(.016, .028), n=2600, thick=.008, w=.008),
    "long": dict(L=(.30, .44), n=2000, thick=.022, w=.015), "bun": dict(L=(.10, .22), n=2000, thick=.008, w=.012),
    "crown": dict(L=(.10, .22), n=2000, thick=.008, w=.012), "braid": dict(L=(.10, .22), n=1900, thick=.008, w=.012), "braids": dict(L=(.10, .20), n=1900, thick=.008, w=.012),
}
BEARDS = {"scruffy_beard1": (.007, .015, 3600), "full_beard": (.014, .034, 3400), "beard_viking": (.040, .11, 3000), "beard_sigmund_wip": (.05, .11, 2400),
          "moustache_viking": (.012, .024, 1500), "grinsegold_moustache": (.011, .017, 3000)}


def tree(objs):
    V, F = [], []
    for o in objs:
        k = len(V)
        V += [v.co[:] for v in o.data.vertices]
        F += [tuple(i + k for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(V, F) if F else None


def skull(body, ears):
    """What hair is combed over: the head with its ears drawn in. Locks go behind an ear, they do not lie on it like a flap."""
    co = np.array([v.co for v in body.data.vertices])
    e = np.array([x.vertices[:] for x in body.data.edges])
    for _ in range(80):
        s, k = np.zeros_like(co), np.zeros((len(co), 1))
        for i, j in ((0, 1), (1, 0)):
            np.add.at(s, e[:, i], co[e[:, j]])
            np.add.at(k, e[:, i], 1)
        co[ears] = (s / np.maximum(k, 1))[ears]
    return co


def around(body, co, wear):
    V, F = list(map(tuple, co)), [tuple(p.vertices) for p in body.data.polygons]
    for o in wear:
        n = len(V)
        V += [v.co[:] for v in o.data.vertices]
        F += [tuple(i + n for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(V, F)


def strands(picture, rng):
    """Eight locks of fine hair: four close ones to lie below, three thinner, and one of single stray hairs."""
    W, H = 1024, 1024
    a = np.zeros((H, W), "f4")
    s = np.zeros((H, W), "f4")
    y = np.arange(H)
    for lock in range(8):
        n = (150, 135, 120, 105, 60, 44, 26, 9)[lock]
        cx, half = (lock + .5) * W / 8, W / 16 - 5
        for k in range(n):
            top = (rng.uniform(.38, 1.0) ** .8 if 0 < lock < 6 else rng.uniform(.72, 1.0)) * H # hairs end one by one, not as if cut
            x0 = rng.uniform(-1, 1) * half * .96
            x1 = x0 * rng.uniform(.25, .95) + rng.normal(0, 5)
            t = np.clip(y / top, 0, 1)
            x = cx + np.clip(x0 + (x1 - x0) * t ** 1.5 + np.sin(t * rng.uniform(2, 6) + k) * 3.0 * t, -half, half)
            w = rng.uniform(.45, .85) * (1 - t ** 3 * .75)
            low = abs(rng.normal(0, .045)) * H
            v = rng.uniform(.62, 1.0)
            for d in range(-2, 3):
                xi = np.floor(x).astype(int) + d
                c = np.clip(w + .5 - np.abs(xi + .5 - x), 0, 1) * (y < top) * np.clip((y - low) / 30, 0, 1)
                c = np.where((xi >= 0) & (xi < W), c, 0)
                xi = xi.clip(0, W - 1)
                front = c > .3
                s[y[front], xi[front]] = v
                a[y, xi] = np.maximum(a[y, xi], c)
    im = np.dstack([np.where(a > .05, s, .72)] * 3 + [a])
    return picture("strands", im, True)


class Cards:
    """Narrow strips along curves, with a shade per strip and the bones they hang on."""

    def __init__(self):
        self.V, self.F, self.UV, self.C, self.N, self.W, self.root = [], [], [], [], [], [], []

    def add(self, pts, nor, width, lock, shade, weights, root, soft=None, roll=0.0, dark=.42, base=.75):
        n = len(pts)
        k = len(self.V)
        for i, p in enumerate(pts):
            t = i / (n - 1)
            d = skel.unit(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)])
            side = skel.unit(np.cross(d, nor[i]))
            up = np.cross(side, d)
            side = side * math.cos(roll) + up * math.sin(roll)
            w = width * (base, 1.0)[i > 0] * (1 - .55 * t ** 2.5) / 2
            self.V += [p - side * w, p + side * w]
            self.UV += [((lock + .03) / 8, .005 + .99 * t), ((lock + .97) / 8, .005 + .99 * t)]
            c = shade * (dark + (1.04 - dark) * min(1, t * 1.8))
            self.C += [(c, c, c, 1)] * 2
            m = skel.unit(soft[i]) if soft is not None else nor[i]
            self.N += [skel.unit(m - side * .45), skel.unit(m + side * .45)]
            self.W += [weights(p)] * 2
            self.root += [root] * 2
        self.F += [(k + 2 * i, k + 2 * i + 1, k + 2 * i + 3, k + 2 * i + 2) for i in range(n - 1)]

    def tube(self, pts, radius, lock, shade, weights, root, seg=6):
        k = len(self.V)
        n = len(pts)
        for i, p in enumerate(pts):
            t = i / (n - 1)
            d = Vector(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            q = np.array(d.to_track_quat("Z", "Y").to_matrix())
            r = radius if isinstance(radius, (int, float)) else radius[i]
            for j in range(seg + 1):
                a = j / seg * math.tau
                o = q @ np.array([math.cos(a), math.sin(a), 0])
                self.V.append(p + o * r)
                self.UV.append(((lock + .08 + .84 * j / seg) / 8, (i * .11) % .62 if False else .06 + .5 * t))
                self.C.append((shade * .9,) * 3 + (1,))
                self.N.append(o)
                self.W.append(weights(p))
                self.root.append(root)
        for i in range(n - 1):
            for j in range(seg):
                a = k + i * (seg + 1) + j
                self.F.append((a, a + 1, a + seg + 2, a + seg + 1))

    def mesh(self, name, rig, mat, new_mesh, body=None):
        o = new_mesh(name, self.V, self.F, rig, [mat], self.UV)
        at = o.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", np.array(self.C, "f4").ravel())
        groups = {}
        for i, ws in enumerate(self.W):
            for b, w in ws:
                groups.setdefault(b, []).append((i, w))
        for b, l in groups.items():
            g = o.vertex_groups.new(name=b)
            for i, w in l:
                g.add([i], w, "REPLACE")
        o.data.normals_split_custom_set_from_vertices([tuple(n) for n in self.N])
        # A beard moves with the jaw it grows on
        if body is not None and body.data.shape_keys:
            keys = body.data.shape_keys.key_blocks
            n = len(body.data.vertices)
            base = np.empty(n * 3, "f4")
            keys[0].data.foreach_get("co", base)
            root, V = np.array(self.root), np.array(self.V, "f4")
            o.shape_key_add(name="Basis")
            for k in keys[1:]:
                c = np.empty(n * 3, "f4")
                k.data.foreach_get("co", c)
                d = (c - base).reshape(-1, 3)[root]
                if np.abs(d).max() < 1e-3:
                    continue
                q = o.shape_key_add(name=k.name)
                q.data.foreach_set("co", (V + d).ravel())
                q.value = 0
        return o


def region(body, asset, reach=.05):
    """The vertices of the body that lie under something fitted to it: where that hair would grow."""
    bvh = tree([asset])
    out = np.zeros(len(body.data.vertices), bool)
    for v in body.data.vertices:
        for s in (1, -1):
            h = bvh.ray_cast(v.co - v.normal * .002 * s, v.normal * s, reach if s > 0 else .012)
            if h[0] is not None:
                out[v.index] = True
                break
    return out


def sample(body, mask, count, rng):
    me = body.data
    me.calc_loop_triangles()
    co = np.array([v.co for v in me.vertices])
    T = np.array([t.vertices for t in me.loop_triangles])
    T = T[mask[T].sum(1) >= 2]
    A, B, C = co[T[:, 0]], co[T[:, 1]], co[T[:, 2]]
    N = np.cross(B - A, C - A)
    ar = np.linalg.norm(N, axis=1)
    N /= np.maximum(ar, 1e-9)[:, None]
    i = rng.choice(len(T), count, p=ar / ar.sum())
    r1, r2 = np.sqrt(rng.random(count))[:, None], rng.random(count)[:, None]
    return A[i] * (1 - r1) + B[i] * r1 * (1 - r2) + C[i] * r1 * r2, N[i], T[i, 0]


def rim(body, mask, points, wide):
    """0 where the hair begins, 1 where it stands full: hair thins out towards bare skin."""
    bare = np.array([v.co for v in body.data.vertices])[~mask]
    kd = KDTree(len(bare))
    for i, p in enumerate(bare):
        kd.insert(Vector(p), i)
    kd.balance()
    return np.array([min(1, max(0, kd.find(Vector(p))[2] - .003) / wide) for p in points])


def grow(style, tint, body, rig, scalp, solid, hat, rng, mat, new_mesh, frizz=1.0, burn=(0, 0, False)):
    """Hair for one head. scalp: which vertices bear hair; solid: everything a lock may lie on; hat: what covers it.
    burn: height and depth below and before which hair stands in front of the ear and falls straight down, if the person has any there."""
    st = STYLES[style]
    B = rig.data.bones
    head, neck = np.array(B["head"].head_local), np.array(B["neck_01"].head_local)
    co = np.array([v.co for v in body.data.vertices])
    S = co[scalp]
    top = S[:, 2].max()
    mid = np.array([0, (S[:, 1].min() + S[:, 1].max()) / 2, top - .10])
    back = S[:, 1].max()
    size = (top - head[2]) / .185 # a child's head is smaller, and so is everything measured on it
    knot = {"bun": np.array([0, back + .012, top - .085 * size]), "braid": np.array([0, back - .004, top - .175 * size]), "crown": np.array([0, back - .012, top - .055 * size])}.get(style)
    side = lambda x: np.array([math.copysign(.066 * size, x), back - .035 * size, top - .165 * size])
    whorl = np.array([.012, back - .045, top + .01])
    chin = head[2] - .005

    def weights(p):
        k = min(max((chin + .02 - p[2]) / .13, 0), 1)
        return [("head", 1.0)] if k <= 0 else [("head", 1 - k), ("spine_03", k)] if k < 1 else [("spine_03", 1.0)]

    def flow(p, x0):
        if style in ("back", "tonsure"):
            return np.array([p[0] * 1.6, 1.0, -.10 - max(0, p[1] - mid[1]) * 9])
        if style in ("messy", "crop"):
            d = p - whorl
            return d / (np.linalg.norm(d) + 1e-6) + np.array([p[0] * 7, .9 * max(0, 1 - (p[1] - S[:, 1].min()) / .07), -.25])
        if style == "long":
            # Drawn to the side, out of the face
            veil = max(0.0, .088 - abs(p[0])) * 24 * (p[1] < mid[1] + .01) * (p[2] > chin - .10)
            return np.array([math.copysign(.9, x0) * (p[2] > top - .06) + math.copysign(veil, x0), .32 if p[2] > chin else .05, -1.0 if p[2] < top - .03 else -.35])
        if style == "braids":
            # In front it is drawn to the side first, clear of the forehead
            return side(x0) - p + np.array([math.copysign(.05, x0), 0, .13]) * min(1, max(0, (mid[1] - p[1]) / .06))
        return knot - p + np.array([0, 0, .13 if style == "braid" else 0]) * min(1, max(0, (mid[1] - p[1]) / .06))
    P, N, I = sample(body, scalp, st["n"], rng)
    if style in ("long", "braids"):
        # Along the parting it grows as thick as anywhere, though it falls to both sides
        near = np.where((np.abs(P[:, 0]) < .016) & (P[:, 2] > top - .10))[0]
        if len(near):
            pick = rng.choice(near, st["n"] // 5)
            P[:len(pick)], N[:len(pick)], I[:len(pick)] = P[pick] + rng.normal(0, .003, (len(pick), 3)) * np.array([1, 1, 0]), N[pick], I[pick]
    cards = Cards()
    order = rng.random(st["n"])
    for p0, n0, i, u, full in zip(P, N, I, order, rim(body, scalp, P, .014)):
        if hat is not None and hat.ray_cast(Vector(p0) + Vector(n0) * .001, Vector(n0), .08)[0] is not None:
            continue
        if style == "tonsure" and np.linalg.norm((p0 - np.array([0, back - .07, top]))[:2]) < .062 and p0[2] > top - .06:
            continue
        q = solid.find_nearest(Vector(p0))
        if style != "long" and p0[2] < burn[0] and p0[1] > burn[1] - .01 and np.linalg.norm(p0 - np.array(q[0])) > .009:
            continue # that is the rim of the ear
        if full < .08:
            continue # a single lock out in front looks like a stain
        L = rng.uniform(*st["L"])
        clear = .0015 + st["thick"] * u ** 1.6
        whisker = burn[2] and style != "long" and p0[2] < burn[0] and p0[1] < burn[1]
        if whisker:
            L, clear = rng.uniform(.014, .030), .001 + .003 * u
        steps = 11 if style == "long" else 8 if L > .06 else 6
        seg = L / steps
        x0 = p0[0] + rng.normal(0, .004)
        lift = .05 if whisker else {"messy": .45, "crop": .8}.get(style, .15)
        # Neighbours fall alike: waves run through the whole head of hair, and only a little is left to the single lock
        wave = np.array([math.sin(p0[2] * 95 + p0[1] * 60 + 1), math.sin(p0[0] * 90 + p0[2] * 70), math.sin(p0[1] * 85 + p0[0] * 75 + 2)])
        jitter = (skel.unit(rng.normal(0, 1, 3)) * (.13 if style == "messy" else .09) + wave * (.34 if style == "messy" else .07)) * frizz
        d = None
        p = p0 + n0 * .0005
        pts, nor = [p], [n0]
        under = 0
        for k in range(steps):
            f = np.array([0, .30, -1.0]) if whisker else flow(p, x0)
            f = f / (np.linalg.norm(f) + 1e-6)
            q = solid.find_nearest(Vector(p))
            nq = np.array(q[1]) if q[0] is not None and (np.array(p) - np.array(q[0])) @ np.array(q[1]) > -1e-4 else nor[-1]
            f = f - nq * (f @ nq) * (.9 if p[2] > chin or style != "long" else .2) + jitter + nq * lift * (1 - k / steps) ** 2
            f = skel.unit(f)
            d = f if d is None else skel.unit(d * .45 + f * .55)
            goal = knot if knot is not None else side(x0) if style == "braids" else None
            if goal is not None and np.linalg.norm(goal - p) < .018:
                break
            p = p + d * seg
            # Under a cap or a veil the hair lies flat, and ends where nobody sees it
            if hat is not None and hat.ray_cast(Vector(p) - Vector(nor[-1]) * .004, Vector(nor[-1]), .08)[0] is not None:
                under += 1
                if under > 2:
                    break
            if hat is not None and hat.ray_cast(Vector(p), -Vector(nor[-1]), .03)[0] is not None:
                break # it would come out on top of the cloth
            # No lock hangs over the eyes or the cheeks
            if abs(p[0]) < .056 and p[1] < S[:, 1].min() + .035 and p[2] < head[2] + .088 * size:
                break
            q = solid.find_nearest(Vector(p))
            if q[0] is not None:
                a, m = np.array(q[0]), np.array(q[1])
                h = (p - a) @ m
                c = min(clear * min(1, (k + 1) / 2.0), .002 if under else 1)
                if np.linalg.norm(p - a) < .06:
                    if h < c:
                        p = a + m * c
                    elif style != "long" or p[2] > chin:
                        p = p - m * (h - c) * .8 # hair is heavy: it lies down
                nq = m if h > -.03 else nq
            pts.append(p)
            nor.append(nq)
        if len(pts) < 3:
            continue
        # Towards the bare skin the locks are few hairs each, and their roots no darker than the rest
        lock = rng.integers(4) if u < .55 * full else rng.integers(4, 7) if u < .95 and full > .35 else rng.integers(6, 8)
        soft = [skel.unit((q - mid) * np.array([1, 1, .8]) if q[2] > chin else m) * .65 + m * .35 for q, m in zip(pts, nor)]
        cards.add(pts, nor, st["w"] * rng.uniform(.75, 1.25) * (.40 + .60 * full), lock, rng.uniform(.80, 1.12) * (.72 + .30 * u), weights, i, soft, rng.normal(0, .15), .72 - .30 * full)

    # The hairline: thin short hairs in front of the first locks, so that the skin does not simply end
    if hat is None:
        E, M, J = sample(body, scalp, 4200, rng)
        edge = rim(body, scalp, E, .010)
        for p0, n0, i, full in zip(E, M, J, edge):
            down = burn[2] and style != "long" and p0[2] < burn[0] and p0[1] < burn[1]
            if not .08 < full < .8 or p0[2] < chin + .02:
                continue
            p, d = p0 + n0 * .0003, None
            pts, nor = [p], [n0]
            L = rng.uniform(.012, .034) * (.5 + full)
            for k in range(4):
                f = np.array([0, .30, -1.0]) if down else flow(p, p0[0])
                f = skel.unit(f / (np.linalg.norm(f) + 1e-6) - n0 * (f @ n0) / (np.linalg.norm(f) + 1e-6) + rng.normal(0, .16, 3) + n0 * (.10, .04, 0, -.03)[k])
                d = f if d is None else skel.unit(d * .5 + f * .5)
                p = p + d * L / 4
                pts.append(p)
                nor.append(n0)
            pts, nor = pts[::2], nor[::2]
            cards.add(pts, nor, rng.uniform(.0025, .005), rng.integers(6, 8), rng.uniform(.85, 1.1), weights, i, [skel.unit((q - mid)) for q in pts], rng.normal(0, .3), .8)

    def plait(path, r0, r1, turns):
        """Three ropes over and under each other along a path."""
        for _ in range(4):
            path = [path[0]] + [(a + b * 2 + c) / 4 for a, b, c in zip(path, path[1:], path[2:])] + [path[-1]]
        k = np.linspace(0, len(path) - 1, int(turns * 11))
        path = [np.array([np.interp(j, range(len(path)), [q[a] for q in path]) for a in range(3)]) for j in k]
        n = len(path)
        for j in range(3):
            pts, rad = [], []
            for i, p in enumerate(path):
                t = i / (n - 1)
                d = skel.unit(path[min(i + 1, n - 1)] - path[max(i - 1, 0)])
                q = solid.find_nearest(Vector(p))
                m = np.array(q[1]) if q[0] is not None else np.array([0, 1, 0])
                side = skel.unit(np.cross(d, m))
                m = np.cross(side, d)
                r = r0 + (r1 - r0) * t
                a = t * turns * math.tau + j * math.tau / 3
                pts.append(p + side * math.sin(a) * r * .95 + m * math.sin(2 * a) * r * .5)
                rad.append(r * .74)
            cards.tube(pts, rad, j, 1.0, weights, 0)
        tip = path[-1]
        for k in range(14 if r1 < r0 * .9 else 0):
            e = tip + np.array([rng.normal(0, .006), rng.normal(0, .006), 0])
            cards.add([e, e + np.array([0, 0, -.02]), e + np.array([rng.normal(0, .006), rng.normal(0, .006), -.05])], [np.array([0, 1, 0])] * 3, .010, 5, .95, weights, 0)

    def lying(p, c):
        q = solid.find_nearest(Vector(p))
        a, m = np.array(q[0]), np.array(q[1])
        return a + m * c if (p - a) @ m < c else p
    if hat is not None and style in ("bun", "crown"):
        pass # put up under the cloth
    elif style == "bun":
        ax = skel.unit(np.array([0, 1.0, .25]))
        e1, e2 = np.array([1.0, 0, 0]), np.cross(ax, np.array([1.0, 0, 0]))
        for k in range(210):
            a0, el = rng.uniform(0, math.tau), rng.uniform(-.5, 1.35)
            r = .040 * math.cos(el) + .004
            pts, nor = [], []
            for s in range(7):
                a = a0 + s * .30
                o = e1 * math.cos(a) + e2 * math.sin(a)
                e = el + .10 * math.sin(s * .9 + k)
                m = skel.unit(o * math.cos(e) + ax * math.sin(e))
                pts.append(knot + ax * (.010 + .030 * math.sin(e)) + o * .040 * math.cos(e) + m * rng.uniform(0, .003))
                nor.append(m)
            cards.add(pts, nor, .015, rng.integers(5), rng.uniform(.75, 1.15), weights, 0)
    elif style == "crown":
        path = []
        for a in np.linspace(0, math.tau, 58):
            # A wreath: over the top of the head like a ribbon, above the ears, low at the back
            el = .52 + .46 * math.cos(a)
            d = np.array([math.sin(a) * math.cos(el), -math.cos(a) * math.cos(el), math.sin(el)])
            h = solid.ray_cast(Vector(mid + d * .3), Vector(-d), .3)
            path.append(np.array(h[0]) + np.array(h[1]) * .009 if h[0] is not None else mid + d * .1)
        plait(path, .0088, .0086, 25)
    elif style in ("braid", "braids"):
        for q in ((0,) if style == "braid" else (-1, 1)):
            a = knot if style == "braid" else side(q)
            path = [a]
            p = a.copy()
            for i in range(30):
                g = np.array([0, .02, -1.0]) if style == "braid" else np.array([q * .10, -.62 if i < 13 else 0.0, -1.0])
                p = lying(p + skel.unit(g) * .0125, .014)
                path.append(p)
            plait(path, .0145, .0075, 8)
    return cards.mesh("hair", rig, mat, new_mesh)


def beard(kind, body, rig, mask, rng, mat, new_mesh, solid):
    a, b, count = BEARDS[kind]
    lip = "moustache" in kind
    head = np.array(rig.data.bones["head"].head_local)
    P, N, I = sample(body, mask, count, rng)
    cards = Cards()
    ws = lambda p: [("head", 1.0)]
    for p0, n0, i, full in zip(P, N, I, rim(body, mask, P, .014)):
        d0 = np.array([math.copysign(1.0, p0[0]) * min(1, .25 + abs(p0[0]) * 25), .15, -.55]) if lip else np.array([p0[0] * 1.2, .10 if abs(p0[0]) > .04 else -.16, -1.0])
        front = max(0.0, 1 - abs(p0[0]) / .05) * (1 if p0[2] < head[2] + .02 else .3)
        if kind == "grinsegold_moustache" and full < rng.random() * .45:
            continue # it thins out towards the cheek
        L = (a + (b - a) * front) * rng.uniform(.75, 1.2) * (.45 + .55 * full)
        p, d = p0.copy(), None
        pts, nor = [p], [n0]
        for k in range(4):
            f = skel.unit(d0 - n0 * (d0 @ n0) * (.8 if k < 2 else .2) + n0 * (.42 if k == 0 else .12) + rng.normal(0, .10, 3))
            d = f if d is None else skel.unit(d * .5 + f * .5)
            p = p + d * L / 4
            q = solid.find_nearest(Vector(p))
            if q[0] is not None and (p - np.array(q[0])) @ np.array(q[1]) < .001:
                p = np.array(q[0]) + np.array(q[1]) * .0015
            pts.append(p)
            nor.append(skel.unit(n0 * .7 + np.array([0, -.3, 0])))
        if L < .035: # a short hair needs one bend, and every point is stored once for each expression
            pts, nor = pts[::2], nor[::2]
        cards.add(pts, nor, rng.uniform(.0030, .0055) * (1 + b * 9) * (.22 + .78 * full if kind == "grinsegold_moustache" else .5 + .5 * full), rng.integers(4 if full > .6 else 6, 8), rng.uniform(.8, 1.12), ws, i, None, rng.normal(0, .5), .68, .25)
    return cards.mesh("hair_beard", rig, mat, new_mesh, body)


def brows(asset, alpha, body, rig, rng, mat, new_mesh, count=620):
    """Single hairs where the ready-made brow is painted: up at the root of the nose, then out along the arch."""
    me = asset.data
    me.calc_loop_triangles()
    co = np.array([v.co for v in me.vertices])
    uv = np.empty(len(me.loops) * 2, "f4")
    me.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    T, Q = np.array([t.vertices for t in me.loop_triangles]), np.array([t.loops for t in me.loop_triangles])
    ar = np.linalg.norm(np.cross(co[T[:, 1]] - co[T[:, 0]], co[T[:, 2]] - co[T[:, 0]]), axis=1)
    i = rng.choice(len(T), count * 12, p=ar / ar.sum())
    r1, r2 = np.sqrt(rng.random(len(i)))[:, None], rng.random(len(i))[:, None]
    w = (1 - r1, r1 * (1 - r2), r1 * r2)
    P, U = (sum(a[k[i, j]] * w[j] for j in range(3)) for a, k in ((co, T), (uv, Q)))
    h, n = alpha.shape
    keep = alpha[(U[:, 1] % 1 * (h - 1)).astype(int), (U[:, 0] % 1 * (n - 1)).astype(int)] > rng.uniform(.25, .9, len(U))
    P = P[keep][:count]
    if not len(P):
        return None
    skin = tree([body])
    near = KDTree(len(body.data.vertices))
    for v in body.data.vertices:
        near.insert(v.co, v.index)
    near.balance()
    inner, outer = np.abs(P[:, 0]).min(), np.abs(P[:, 0]).max()
    cards = Cards()
    for p in P:
        q = skin.find_nearest(Vector(p))
        p, m = np.array(q[0]), np.array(q[1])
        s = math.copysign(1, p[0])
        t = (abs(p[0]) - inner) / (outer - inner)
        d = np.array([s * (.25 + 1.1 * min(1, t * 2.2)), 0, .95 - 1.35 * t]) + rng.normal(0, .16, 3)
        L = rng.uniform(.006, .0095) * (1 - .3 * t)
        pts, nor = [p - m * .0004], [m]
        for k in range(3):
            f = skel.unit(d - m * (d @ m) + m * (.34, .12, -.05)[k])
            pts.append(pts[-1] + f * L / 3)
            nor.append(m)
        cards.add(pts, nor, rng.uniform(.0016, .0028), rng.integers(6, 8), rng.uniform(.8, 1.1), lambda _: [("head", 1.0)], near.find(Vector(p))[1], None, rng.normal(0, .4))
    return cards.mesh("hair_arch", rig, mat, new_mesh, body)


def layers(body, wear, closed=(), long=()):
    """Whatever is wholly hidden is taken away; whatever lies just under something else is drawn in, so nothing shows through in motion.
    Where one can look in, at a collar or a sleeve, the body stays. wear: the clothes from the innermost to the outermost;
    closed: groups of the body that sit in something without an opening, a boot or a glove. long: skirts and robes; the legs
    inside them end a hand above the hem, or a bent knee would come through the cloth."""
    objs = [body] + wear
    hem = min((float(np.quantile([v.co.z for v in o.data.vertices], .02)) for o in long), default=9)
    waist = max((max(v.co.z for v in o.data.vertices) for o in long), default=0)
    for k, o in enumerate(objs[:-1]):
        over = tree(objs[k + 1:])
        me = o.data
        n = len(me.vertices)
        hidden, move = np.zeros(n, bool), np.zeros((n, 3), "f4")
        for v in me.vertices:
            c, m = v.co, v.normal
            t = m.orthogonal().normalized()
            u = m.cross(t)
            out = over.ray_cast(c + m * .0005, m, .45)
            inn = over.ray_cast(c, -m, .022 if k == 0 else .05)
            if out[0] is None:
                # It stands out through what should cover it
                if inn[0] is not None and inn[1].dot(m) > .3 and k == 0:
                    if over.ray_cast(inn[0] - m * .001, -m, .03)[0] is None or inn[3] < .010:
                        move[v.index] = -m * (inn[3] + .004)
                elif inn[0] is not None and inn[1].dot(m) > .3:
                    move[v.index] = -m * (inn[3] + .003)
                continue
            if out[3] < .012:
                move[v.index] = -m * min(.006, .012 - out[3])
            ok = True
            for j in range(8):
                a = j * math.tau / 8
                d = m * .42 + (t * math.cos(a) + u * math.sin(a)) * .91
                if over.ray_cast(c + m * .0005, d, .45)[0] is None:
                    ok = False
                    break
            hidden[v.index] = ok
        if hem < waist * .42 and o not in long:
            bones = {b.name for b in body.parent.data.bones}
            bone = {g.index for g in o.vertex_groups if g.name in bones}
            leg = {g.index for g in o.vertex_groups if g.name.split("_")[0] in ("thigh", "calf", "pelvis")}
            for v in me.vertices:
                if hem + .13 < v.co.z < waist - .07 and sum(g.weight for g in v.groups if g.group in leg) > .5 * sum(g.weight for g in v.groups if g.group in bone):
                    hidden[v.index] = True
        if k == 0:
            # The face and the hands are never pushed about
            names = {g.index: g.name for g in o.vertex_groups}
            shut = {i for i, q in names.items() if q in closed}
            for v in me.vertices:
                if any(g.group in shut and g.weight > .01 for g in v.groups):
                    hidden[v.index] = True
                    continue
                w = max(v.groups, key=lambda g: g.weight if names[g.group] in KEEP or names[g.group].split("_")[0] in ("thigh", "calf", "foot", "ball", "spine", "pelvis", "clavicle", "upperarm", "lowerarm", "neck") else 0, default=None)
                if w is not None and names[w.group] in KEEP:
                    move[v.index] = 0
                    hidden[v.index] = False
        keys = me.shape_keys.key_blocks if me.shape_keys else []
        for d in ([q.data for q in keys] or [me.vertices]):
            a = np.empty(n * 3, "f4")
            d.foreach_get("co", a)
            d.foreach_set("co", a + move.ravel())
        if keys:
            a = np.empty(n * 3, "f4")
            keys[0].data.foreach_get("co", a)
            me.vertices.foreach_set("co", a)
        bm = bmesh.new()
        bm.from_mesh(me)
        gone = [f for f in bm.faces if all(hidden[v.index] for v in f.verts)]
        bmesh.ops.delete(bm, geom=gone, context="FACES")
        bm.to_mesh(me)
        bm.free()
        me.update()
        print(f"LAYER {o.name}: {hidden.sum()} of {n} hidden, {int((np.abs(move).sum(1) > 0).sum())} drawn in")


KEEP = ("head", "hand_l", "hand_r")


def loose(o, body):
    """How free each spot of a garment is to move: 0 where it lies on the body, 1 where it stands a hand's breadth off."""
    skin = tree([body])
    d = np.array([skin.find_nearest(v.co)[3] or 0 for v in o.data.vertices])
    t = np.clip((d - .018) / .11, 0, 1)
    return t * t * (3 - 2 * t)


def shade(objs, blockers, stains, rays=36, body=None):
    """Bakes into the vertex colours how much of the sky each spot sees, and stains: {object: (n, 4)}, a factor on the
    colour where the last number is 1, the colour itself where it is 0."""
    bvh = tree(blockers)
    rng = np.random.default_rng(1)
    z = np.sqrt(1 - (np.arange(rays) + .5) / rays)
    a = np.arange(rays) * 2.39996
    D = np.stack([np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z], 1)
    for o in objs:
        me = o.data
        out = np.ones((len(me.vertices), 4), "f4")
        for v in me.vertices:
            m = v.normal
            t = m.orthogonal().normalized()
            R = np.array([t, m.cross(t), m])
            c = v.co + m * .003
            s = 0.0
            for d in D @ R:
                h = bvh.ray_cast(c, d, .22)
                if h[0] is not None:
                    s += 1 - h[3] / .22
            out[v.index, :3] = max(.16, 1 - s / rays) ** 1.15
        if o in stains and len(stains[o]) == len(out):
            out[:, :3] *= stains[o][:, :3]
            out[:, 3] = stains[o][:, 3]
        if body is not None and o is not body:
            out[:, 3] = loose(o, body)
        for old in list(me.color_attributes):
            me.color_attributes.remove(old)
        at = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", out.ravel())
        me.color_attributes.active_color = at


def metric(o):
    """A second layout in metres, so that a weave has the same size on every garment."""
    me = o.data
    if not me.uv_layers:
        return
    uv = np.empty(len(me.loops) * 2, "f4")
    me.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    r = []
    for p in me.polygons:
        q = uv[list(p.loop_indices)]
        e = q - q[0]
        area = abs(sum(e[i, 0] * e[i + 1, 1] - e[i, 1] * e[i + 1, 0] for i in range(1, len(e) - 1))) / 2
        if p.area > 1e-7 and area > 1e-10:
            r.append(math.sqrt(p.area / area))
    l = me.uv_layers.new(name="metric", do_init=False)
    l.data.foreach_set("uv", (uv * (np.median(r) if r else 1.0)).ravel())
    me.uv_layers[0].active_render = True


def drape(name, body, wear, rig, new_mesh, mat, rng, low=.30, thick=.022, seg=84, rows=20, W=None):
    """A heavy cloth laid over the shoulders: it follows whatever carries it, then hangs. low: how far below the neck it ends."""
    B = rig.data.bones
    # The figure is modelled with its arms held out; a shawl is laid on with the arms down
    M = {x.name: np.eye(4) for x in B}
    for s, q in (("l", 1), ("r", -1)):
        arm = B[f"upperarm_{s}"]
        d = (B[f"lowerarm_{s}"].head_local - arm.head_local).normalized()
        turn = d.rotation_difference(Vector((q * .20, d.y * .5, -1)).normalized()).to_matrix().to_4x4()
        T = np.array(Matrix.Translation(arm.head_local) @ turn @ Matrix.Translation(-arm.head_local))
        for x in [arm] + arm.children_recursive:
            M[x.name] = T

    def lowered(co, ws):
        return np.array([sum((w * (M[b] @ np.r_[p, 1])[:3] for b, w in l), np.zeros(3)) / max(sum(w for _, w in l), 1e-6) if l else p for p, l in zip(co, ws)])
    VV, FF = [], []
    for o in [body] + wear:
        ws = W if o is body else [[(o.vertex_groups[g.group].name, g.weight) for g in v.groups if o.vertex_groups[g.group].name in M] for v in o.data.vertices]
        off = [bool(l) and max(l, key=lambda e: e[1])[0].startswith(("head", "hand", "thumb", "index", "middle", "ring", "pinky", "lowerarm", "thigh", "calf")) for l in ws]
        i0 = len(VV)
        VV += list(lowered(np.array([v.co for v in o.data.vertices]), ws))
        FF += [tuple(i + i0 for i in f.vertices) for f in o.data.polygons if not any(off[i] for i in f.vertices)]
    down = VV[:len(body.data.vertices)]
    solid = BVHTree.FromPolygons([tuple(v) for v in VV], FF)
    n = np.array(B["neck_01"].head_local)
    k = n[2] / 1.55
    c = n + np.array([0, .012, -.16]) * k
    kd = KDTree(len(body.data.vertices))
    for i, v in enumerate(down):
        kd.insert(Vector(v), i)
    kd.balance()
    R, D = np.zeros((rows, seg)), np.zeros((rows, seg, 3))
    for i in range(rows):
        f = .30 + (math.pi * .5 + math.atan2(low - .16, .24) - .30) * i / (rows - 1)
        for j in range(seg):
            a = j / seg * math.tau
            # it hangs lower in front and behind than over the arms
            g = f + (.16 + .10 * math.cos(a) ** 2) * (i / (rows - 1)) ** 2 * math.cos(2 * a)
            d = np.array([math.sin(a) * math.sin(g), -math.cos(a) * math.sin(g), math.cos(g)])
            D[i, j] = d
            h = solid.ray_cast(Vector(c + d * .75), Vector(-d), .74)
            R[i, j] = .75 - h[3] if h[0] is not None else 0
    R = np.maximum(R, .06 * k)
    # What hangs free does not go back in under what holds it up
    out = R * np.linalg.norm(D[..., :2], axis=2)
    out = np.maximum.accumulate(out - .010 * np.arange(rows)[:, None] * k, axis=0)
    R = np.maximum(R, np.minimum(out / np.maximum(np.linalg.norm(D[..., :2], axis=2), .2), R + .10))
    for _ in range(3):
        S = (R + np.roll(R, 1, 1) + np.roll(R, -1, 1) + np.vstack([R[:1], R[:-1]]) + np.vstack([R[1:], R[-1:]])) / 5
        R = np.maximum(R - .004, S)
    a = np.arange(seg) / seg * math.tau
    ph = rng.uniform(0, 6, 5)
    fold = .5 * np.sin(a * 9 + ph[0] + .8 * np.sin(a * 2 + ph[1])) + .3 * np.sin(a * 17 + ph[2]) + .3 * np.sin(a * 5 + ph[3])
    t = np.linspace(0, 1, rows)[:, None]
    R = R + thick + fold[None] * .020 * t ** 1.3 + .008 * np.sin(t * 16 + 2 * np.sin(a * 3 + ph[4])[None]) * (1 - t) ** 1.5
    V = (c + D * R[..., None])
    # rolled at the neck, turned in at the hem
    V = np.concatenate([V[:1] * np.array([.90, .90, 1]) + np.array([0, .1 * c[1], -.020]), V[:1] * np.array([.97, .97, 1]) + np.array([0, .03 * c[1], .008]), V, V[-1:] - D[-1:] * .012 + np.array([0, 0, .004])])
    m = len(V)
    F = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(m - 1) for j in range(seg)]
    P = V.reshape(-1, 3)
    path = np.concatenate([np.zeros((1, seg)), np.cumsum(np.linalg.norm(np.diff(V, axis=0), axis=2), axis=0)])
    UV = np.stack([np.repeat((np.arange(seg) / seg * 1.5)[None], m, 0), np.repeat(path.mean(1)[:, None], seg, 1)], -1).reshape(-1, 2)
    # The strip that closes the ring would run the layout backwards; mirror it instead
    UV[:, 0] = np.where(UV[:, 0] > .75, 1.5 - UV[:, 0], UV[:, 0])
    o = new_mesh(name, P, F, rig, [mat], UV)
    groups, back = {}, []
    for i, p in enumerate(P):
        acc = {}
        for _, v, dist in kd.find_n(Vector(p - (p - c) / np.linalg.norm(p - c) * .03), 10):
            for b, w in W[v]:
                # the forearm does not pull a shawl along, and it follows the arm only half
                b2, q = (b, 1.0) if not b.startswith(("lowerarm", "hand", "head")) else ("spine_03", 1.0)
                acc[b2] = acc.get(b2, 0) + w * q / (dist + .01)
        for b in list(acc):
            if b.startswith("upperarm"):
                acc["spine_03"] = acc.get("spine_03", 0) + acc[b] * .35
                acc[b] *= .65
        z = sum(acc.values())
        for b, w in acc.items():
            groups.setdefault(b, []).append((i, w / z))
        # and back into the pose of the model
        back.append((np.linalg.inv(sum(M[b] * (w / z) for b, w in acc.items())) @ np.r_[p, 1])[:3])
    o.data.vertices.foreach_set("co", np.array(back, "f4").ravel())
    o.data.update()
    V = np.array(back).reshape(V.shape)
    for b, l in groups.items():
        g = o.vertex_groups.new(name=b)
        for i, w in l:
            g.add([i], w, "REPLACE")
    return o, V


def fringe(edge, o, rig, mat, new_mesh, rng, L=.055):
    """Knotted threads along the hem of a shawl."""
    cards = Cards()
    names = [g.name for g in o.vertex_groups]
    seg = len(edge)
    first = len(o.data.vertices) - seg
    for j in range(seg):
        ws = [(names[g.group], g.weight) for g in o.data.vertices[first + j].groups]
        a, b = edge[j], edge[(j + 1) % seg]
        for k in range(3):
            p = a + (b - a) * (k + rng.uniform(.2, .8)) / 3
            out = skel.unit((p - edge.mean(0)) * np.array([1, 1, 0]))
            d = np.array([0, 0, -1.0]) + rng.normal(0, .10, 3)
            l = L * rng.uniform(.8, 1.15)
            cards.add([p + np.array([0, 0, .006]), p + d * l * .5, p + d * l], [out] * 3, .013, rng.integers(5, 7), rng.uniform(.75, 1.1), lambda _, w=ws: w, 0, None, rng.normal(0, .3))
    return cards.mesh("fur_fringe", rig, mat, new_mesh)


def scarf(body, wear, rig, new_mesh, mat, rng):
    """Wound twice round the neck, one end hanging in front."""
    n, h = np.array(rig.data.bones["neck_01"].head_local), np.array(rig.data.bones["head"].head_local)
    k = n[2] / 1.55
    solid = tree([body] + wear)
    V, F, UV, bone = [], [], [], []
    turns, seg, m = 2.15, 96, 12
    base = n + np.array([0, -.004, -.006]) * k
    for i in range(seg + 1):
        t = i / seg
        a = t * turns * math.tau + .5
        d = np.array([math.sin(a), -math.cos(a) * 1.05, 0])
        z = (-.012 + .040 * t + .010 * math.sin(a * 1.0 + 1)) * k - .018 * max(0, math.cos(a)) * k
        o = base + np.array([0, 0, z])
        q = solid.ray_cast(Vector(o + d * .30), Vector(-d), .29)
        r = min(.30 - q[3] if q[0] is not None else .06, .105 * k) + .017 + .010 * t
        p = o + d * r
        for j in range(m):
            b = j / m * math.tau
            w = 1 + .16 * math.sin(3 * b + a * 2.3) + .10 * math.sin(5 * b - a * 3.1)
            V.append(p + d * math.cos(b) * .017 * w + np.array([0, 0, 1]) * math.sin(b) * .034 * w * k)
            UV.append((abs(j / m - .5) * .18, t * 1.5))
            bone.append(.5)
    F += [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(seg) for j in range(m)]
    k0 = len(V)
    top = np.array([.045, 0, n[2] - .005])
    for i in range(15):
        z = top[2] - i * .024
        q = solid.ray_cast(Vector((top[0], -.6, z)), Vector((0, 1, 0)), .9)
        y = (q[0].y if q[0] is not None else V[k0 - 1][1]) - .016 - .012 * (i < 3)
        for j in range(5):
            u = (j - 2) / 2
            V.append(np.array([top[0] + u * .042 + .006 * math.sin(i * .5), y - .007 * math.cos(u * 5 + i * .35), z]))
            UV.append((.09 + u * .045, i * .024))
            bone.append(0)
    F += [(k0 + i * 5 + j, k0 + (i + 1) * 5 + j, k0 + (i + 1) * 5 + j + 1, k0 + i * 5 + j + 1) for i in range(14) for j in range(4)]
    o = new_mesh("scarf", V, F, rig, [mat], UV)
    a, b = o.vertex_groups.new(name="spine_03"), o.vertex_groups.new(name="neck_01")
    for i, w in enumerate(bone):
        a.add([i], 1 - w, "REPLACE")
        b.add([i], w, "REPLACE")
    return o


def apron(skirt, rig, new_mesh, mat, band):
    """Linen tied round the waist: cut from the front of the skirt itself, a finger's breadth above it, so it moves as the skirt does.
    Its outline is drawn in the picture of mat, laid out by the angle round the body and the height."""
    me = skirt.data
    co, no = np.array([v.co for v in me.vertices]), np.array([v.normal for v in me.vertices])
    top, low, cy = co[:, 2].max(), co[:, 2].min(), co[:, 1].mean()
    out = (co - np.array([0, cy, 0])) * np.array([1, 1, 0])
    out /= np.maximum(np.linalg.norm(out, axis=1), 1e-6)[:, None]
    no = no * np.sign(np.einsum("ij,ij->i", no, out) + 1e-9)[:, None]
    t = (top - co[:, 2]) / (top - low)
    # The angle, evened out over the pleats
    e = np.array([x.vertices[:] for x in me.edges])
    way = out.copy()
    for _ in range(25):
        q, k = way.copy(), np.ones((len(co), 1))
        for i, j in ((0, 1), (1, 0)):
            np.add.at(q, e[:, i], way[e[:, j]])
            np.add.at(k, e[:, i], 1)
        way = q / k
    ang = np.arctan2(way[:, 0], -way[:, 1])
    made = []
    for ok, lift, m, uv in ((np.abs(ang) < 1.25, .006, mat, np.stack([.5 + ang / 3, 1 - t], 1)), (t < .06, .010, band, np.stack([ang / 6.3 + .5, t], 1))):
        faces = [p.vertices[:] for p in me.polygons if all(ok[i] for i in p.vertices) and np.ptp(ang[list(p.vertices)]) < 2]
        use = sorted({i for f in faces for i in f})
        new = {i: k for k, i in enumerate(use)}
        o = new_mesh("apron", (co + no * .003 + out * lift)[use], [tuple(new[i] for i in f) for f in faces], rig, [m], uv[use])
        groups = {g.index: o.vertex_groups.new(name=g.name) for g in skirt.vertex_groups}
        for i in use:
            for g in me.vertices[i].groups:
                groups[g.group].add([new[i]], g.weight, "REPLACE")
        made.append(o)
    # What lies under it is never seen, and could only show through in a stride
    bm = bmesh.new()
    bm.from_mesh(me)
    gone = [f for f in bm.faces if all(abs(ang[v.index]) < .74 and t[v.index] < .73 for v in f.verts)]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(me)
    bm.free()
    return made


def felt_hat(body, rig, scalp, new_mesh, mat, rng, back=0.0):
    """A broad felt hat, worn and a little bent. back: how far it is pushed back from the forehead."""
    co = np.array([v.co for v in body.data.vertices])[scalp]
    top, y0, y1, wx = co[:, 2].max(), co[:, 1].min(), co[:, 1].max(), np.abs(co[:, 0]).max()
    cy, ry, rx = (y0 + y1) / 2 - .004, (y1 - y0) / 2 + .017, wx + .012
    base = top - .062
    prof = [(1.0, .0), (.985, .035), (.94, .075), (.88, .105), (.74, .118), (.45, .112), (.0, .100)]
    brim = [(1.0, .0), (1.25, -.004), (1.6, -.006), (1.95, -.002), (2.12, .006), (2.14, .000), (1.95, -.010), (1.6, -.014), (1.02, -.010)]
    V, F, n = [], [], 40
    def put(rows, droop):
        k = len(V)
        for r, z in rows:
            for j in range(n):
                a = j / n * math.tau
                out = max(0, r - 1)
                bend = droop * out ** 1.5 * (.007 * math.cos(2 * a) + .010 * math.sin(a) + .010 * math.sin(a + 2.2) + .004 * math.sin(5 * a + 1) - .010)
                dent = -.012 * math.exp(-(math.sin(a) / .35) ** 2) * (z > .06) * (r > .4)
                V.append((math.cos(a) * rx * r if r <= 1 else math.cos(a) * (rx + (r - 1) * .085), cy + (math.sin(a) * ry * r if r <= 1 else math.sin(a) * (ry + (r - 1) * .085)), base + z + bend + dent))
        F.extend([(k + i * n + j, k + i * n + (j + 1) % n, k + (i + 1) * n + (j + 1) % n, k + (i + 1) * n + j) for i in range(len(rows) - 1) for j in range(n)])
    put(prof, 0)
    put(brim, 1)
    put([(1.012, .004), (1.012, .026)], 0)
    s, q = math.sin(back), math.cos(back)
    V = [(x, cy + (y - cy) * q + (z - base) * s, base + (z - base) * q - (y - cy) * s + back * .05) for x, y, z in V]
    uv = [(v[0], v[1] + v[2]) for v in V]
    o = new_mesh("hat", V, F, rig, [mat], uv)
    g = o.vertex_groups.new(name="head")
    g.add(range(len(V)), 1, "REPLACE")
    return o
