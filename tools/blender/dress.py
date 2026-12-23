"""What makes a MakeHuman figure a person: hair that grows out of the scalp, clothes that lie over each other, shade where things touch."""
import math

import bpy
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

import skel

# How a head is combed: lengths in metres, cards, how thick the hair lies
STYLES = {
    "back": dict(L=(.07, .12), n=1662, thick=.016, w=.015), "tonsure": dict(L=(.03, .05), n=980, thick=.012, w=.013),
    "messy": dict(L=(.030, .052), n=2012, thick=.022, w=.013), "crop": dict(L=(.016, .028), n=2012, thick=.010, w=.011),
    "long": dict(L=(.30, .44), n=1575, thick=.024, w=.019), "bun": dict(L=(.10, .22), n=1330, thick=.010, w=.016),
    "crown": dict(L=(.10, .22), n=1330, thick=.010, w=.016), "braid": dict(L=(.10, .22), n=1225, thick=.010, w=.016), "braids": dict(L=(.10, .20), n=1225, thick=.010, w=.015),
}
BEARDS = {"scruffy_beard1": (.008, .017, 1300), "full_beard": (.016, .036, 1300), "beard_viking": (.045, .12, 1200), "beard_sigmund_wip": (.05, .11, 900),
          "moustache_viking": (.012, .022, 420), "grinsegold_moustache": (.008, .014, 380)}


def tree(objs):
    V, F = [], []
    for o in objs:
        k = len(V)
        V += [v.co[:] for v in o.data.vertices]
        F += [tuple(i + k for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(V, F) if F else None


def strands(picture, rng):
    """Eight locks of fine hair: four close ones to lie below, three thinner, and one of single stray hairs."""
    W, H = 1024, 1024
    a = np.zeros((H, W), "f4")
    s = np.zeros((H, W), "f4")
    y = np.arange(H)
    for lock in range(8):
        n = (84, 78, 72, 66, 40, 34, 26, 8)[lock]
        cx, half = (lock + .5) * W / 8, W / 16 - 5
        for k in range(n):
            top = rng.uniform(.72, 1.0) * H
            x0 = rng.uniform(-1, 1) * half * .96
            x1 = x0 * rng.uniform(.25, .95) + rng.normal(0, 5)
            t = np.clip(y / top, 0, 1)
            x = cx + np.clip(x0 + (x1 - x0) * t ** 1.5 + np.sin(t * rng.uniform(2, 6) + k) * 3.0 * t, -half, half)
            w = rng.uniform(.55, 1.15) * (1 - t ** 3 * .75)
            low = abs(rng.normal(0, .045)) * H
            v = rng.uniform(.34, 1.0)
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

    def add(self, pts, nor, width, lock, shade, weights, root, soft=None, roll=0.0):
        n = len(pts)
        k = len(self.V)
        for i, p in enumerate(pts):
            t = i / (n - 1)
            d = skel.unit(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)])
            side = skel.unit(np.cross(d, nor[i]))
            up = np.cross(side, d)
            side = side * math.cos(roll) + up * math.sin(roll)
            w = width * (.75, 1.0)[i > 0] * (1 - .55 * t ** 2.5) / 2
            self.V += [p - side * w, p + side * w]
            self.UV += [((lock + .03) / 8, .005 + .99 * t), ((lock + .97) / 8, .005 + .99 * t)]
            c = shade * (.42 + .62 * min(1, t * 1.8))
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
                if np.abs(d).max() < 5e-4:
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


def grow(style, tint, body, rig, scalp, solid, hat, rng, mat, new_mesh, frizz=1.0):
    """Hair for one head. scalp: which vertices bear hair; solid: everything a lock may lie on; hat: what covers it."""
    st = STYLES[style]
    B = rig.data.bones
    head, neck = np.array(B["head"].head_local), np.array(B["neck_01"].head_local)
    co = np.array([v.co for v in body.data.vertices])
    S = co[scalp]
    top = S[:, 2].max()
    mid = np.array([0, (S[:, 1].min() + S[:, 1].max()) / 2, top - .10])
    back = S[:, 1].max()
    knot = {"bun": np.array([0, back + .012, top - .085]), "braid": np.array([0, back - .004, top - .175]), "crown": np.array([0, back - .012, top - .055])}.get(style)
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
            return np.array([math.copysign(.085, x0), back - .035, top - .165]) - p
        return knot - p
    P, N, I = sample(body, scalp, st["n"], rng)
    if style in ("long", "braids"):
        # Along the parting it grows as thick as anywhere, though it falls to both sides
        near = np.where((np.abs(P[:, 0]) < .014) & (P[:, 2] > top - .07))[0]
        if len(near):
            pick = rng.choice(near, st["n"] // 7)
            P[:len(pick)], N[:len(pick)], I[:len(pick)] = P[pick] + rng.normal(0, .003, (len(pick), 3)) * np.array([1, 1, 0]), N[pick], I[pick]
    cards = Cards()
    order = rng.random(st["n"])
    for p0, n0, i, u, full in zip(P, N, I, order, rim(body, scalp, P, .012)):
        if hat is not None and hat.ray_cast(Vector(p0) + Vector(n0) * .001, Vector(n0), .08)[0] is not None:
            continue
        if style == "tonsure" and np.linalg.norm((p0 - np.array([0, back - .07, top]))[:2]) < .062 and p0[2] > top - .06:
            continue
        L = rng.uniform(*st["L"])
        clear = .0015 + st["thick"] * u ** 1.6
        steps = 11 if style == "long" else 6
        seg = L / steps
        x0 = p0[0] + rng.normal(0, .004)
        lift = {"messy": .6, "crop": .8}.get(style, .15)
        jitter = skel.unit(rng.normal(0, 1, 3)) * (.34 if style == "messy" else .16) * frizz
        d = None
        p = p0 + n0 * .0005
        pts, nor = [p], [n0]
        done = False
        for k in range(steps):
            f = flow(p, x0)
            f = f / (np.linalg.norm(f) + 1e-6)
            q = solid.find_nearest(Vector(p))
            nq = np.array(q[1]) if q[0] is not None and (np.array(p) - np.array(q[0])) @ np.array(q[1]) > -1e-4 else nor[-1]
            f = f - nq * (f @ nq) * (.9 if p[2] > chin or style != "long" else .2) + jitter + nq * lift * (1 - k / steps) ** 2
            f = skel.unit(f)
            d = f if d is None else skel.unit(d * .45 + f * .55)
            goal = knot if knot is not None else np.array([math.copysign(.085, x0), back - .035, top - .165]) if style == "braids" else None
            if goal is not None and np.linalg.norm(goal - p) < .018:
                break
            p = p + d * seg
            q = solid.find_nearest(Vector(p))
            if q[0] is not None:
                a, m = np.array(q[0]), np.array(q[1])
                h = (p - a) @ m
                c = clear * min(1, (k + 1) / 2.0)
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
        lock = rng.integers(4) if u < .55 * full else rng.integers(4, 7) if u < .95 else 7
        soft = [skel.unit((q - mid) * np.array([1, 1, .8]) if q[2] > chin else m) * .65 + m * .35 for q, m in zip(pts, nor)]
        cards.add(pts, nor, st["w"] * rng.uniform(.75, 1.25) * (.55 + .45 * full), lock, rng.uniform(.68, 1.18) * (.72 + .30 * u), weights, i, soft, rng.normal(0, .22))

    def plait(path, r0, r1, turns):
        """Three ropes over and under each other along a path."""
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
    if style == "bun":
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
            p = mid + np.array([math.sin(a) * .16, -math.cos(a) * .19, .072 - .012 * math.cos(a)])
            h = solid.ray_cast(Vector(p), Vector(mid + np.array([0, 0, .055]) - p), .3)
            path.append(np.array(h[0]) + np.array(h[1]) * .011 if h[0] is not None else p)
        plait(path, .0135, .0130, 17)
    elif style in ("braid", "braids"):
        for q in ((0,) if style == "braid" else (-1, 1)):
            a = knot if style == "braid" else np.array([q * .085, back - .035, top - .165])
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
    co = np.array([v.co for v in body.data.vertices])[mask]
    # What the asset covers of the upper lip and what of the chin
    low = co[:, 2].min()
    P, N, I = sample(body, mask, count, rng)
    cards = Cards()
    ws = lambda p: [("head", 1.0)]
    for p0, n0, i, full in zip(P, N, I, rim(body, mask, P, .014)):
        d0 = np.array([math.copysign(1.0, p0[0]) * min(1, .25 + abs(p0[0]) * 25), .15, -.55]) if lip else np.array([p0[0] * 1.2, .10 if abs(p0[0]) > .04 else -.16, -1.0])
        front = max(0.0, 1 - abs(p0[0]) / .05) * (1 if p0[2] < head[2] + .02 else .3)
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
        cards.add(pts, nor, rng.uniform(.004, .009) * (1 + b * 6) * (.5 + .5 * full), rng.integers(3 if full > .6 else 5, 8), rng.uniform(.7, 1.15), ws, i, None, rng.normal(0, .3))
    return cards.mesh("hair_beard", rig, mat, new_mesh, body)


def layers(body, wear, closed=()):
    """Whatever is wholly hidden is taken away; whatever lies just under something else is drawn in, so nothing shows through in motion.
    Where one can look in, at a collar or a sleeve, the body stays. wear: the clothes from the innermost to the outermost;
    closed: groups of the body that sit in something without an opening, a boot or a glove."""
    objs = [body] + wear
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
            inn = over.ray_cast(c, -m, .022)
            if out[0] is None:
                # It stands out through what should cover it
                if inn[0] is not None and inn[1].dot(m) > .3 and k == 0:
                    if over.ray_cast(inn[0] - m * .001, -m, .03)[0] is None or inn[3] < .010:
                        move[v.index] = -m * (inn[3] + .004)
                elif inn[0] is not None and inn[1].dot(m) > .3 and inn[3] < .014:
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


def shade(objs, blockers, stains, rays=36):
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


def felt_hat(body, rig, scalp, new_mesh, mat, rng):
    """A broad felt hat, worn and a little bent."""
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
    uv = [(v[0], v[1] + v[2]) for v in V]
    o = new_mesh("hat", V, F, rig, [mat], uv)
    g = o.vertex_groups.new(name="head")
    g.add(range(len(V)), 1, "REPLACE")
    return o
