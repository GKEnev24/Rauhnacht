"""The finishers, and his work with the axe. The finishers are made in pairs: "kill_n" for him and "die_n" for whoever is on his knees before him, equally long and made for each other.

Everything is said for a man who stands at (0, 0) and looks along -Y; whoever dies stands FAR metres before him and looks back at him.
The axe is led by its keys (where the grip is, which way the haft points, which way the edge looks) and the arms follow it; the feet
stand where they are told to and the legs follow the hips. So nothing glides and no hand lets go."""
import numpy as np
from scipy_free import slerp

FAR = 1.45
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def curve(keys, n):
    """Keys (time, value...) as a smooth line through all of them that never swings past one."""
    k = np.array(keys, float)
    t, v = k[:, 0], k[:, 1:]
    s = np.arange(n) / 30
    if len(t) == 1:
        return np.repeat(v, n, 0)
    h = np.diff(t)[:, None]
    d = np.diff(v, axis=0) / h
    m = np.zeros_like(v)
    a, b = d[:-1], d[1:]
    with np.errstate(divide="ignore", invalid="ignore"):
        m[1:-1] = np.where(a * b > 0, 2 * a * b / (a + b), 0)
    i = np.searchsorted(t, s, "right").clip(1, len(t) - 1) - 1
    f = ((s - t[i]) / h[i, 0]).clip(0, 1)[:, None]
    return (2 * f ** 3 - 3 * f ** 2 + 1) * v[i] + (f ** 3 - 2 * f ** 2 + f) * h[i] * m[i] + (3 * f ** 2 - 2 * f ** 3) * v[i + 1] + (f ** 3 - f ** 2) * h[i] * m[i + 1]


def author(out, C, Clip, turned, heads, TR, parents):
    TR = {k: np.array(v) for k, v in TR.items()}
    heads = {k: np.array(v) for k, v in heads.items()}
    local = lambda b, v: TR[b].T @ v

    def at(c, bone):
        """Where a bone's head is in every frame."""
        chain, b = [], bone
        while b and b != "Root":
            chain.append(b)
            b = parents[b]
        chain = chain[::-1]
        p = c.h.copy()
        for a, b in zip(chain, chain[1:]):
            p = p + c.r[a] @ local(a, heads[b] - heads[a])
        return p

    def swing(R, a, b):
        """Turns R by the shortest way that brings direction a to b."""
        a, b = unit(a), unit(b)
        v, c = np.cross(a, b), np.einsum("ni,ni->n", a, b)[:, None, None]
        K = np.zeros((len(a), 3, 3))
        K[:, 0, 1], K[:, 0, 2], K[:, 1, 0], K[:, 1, 2], K[:, 2, 0], K[:, 2, 1] = -v[:, 2], v[:, 1], v[:, 2], -v[:, 0], -v[:, 1], v[:, 0]
        return (np.eye(3) + K + K @ K / np.maximum(1 + c, 1e-6)) @ R

    def limb(c, up, low, end, to, pole, w=None):
        """Two bones reach for a place; the joint between them points towards the pole."""
        a = at(c, up)
        l1, l2 = np.linalg.norm(heads[low] - heads[up]), np.linalg.norm(heads[end] - heads[low])
        if w is not None:
            to = at(c, end) * (1 - w) + to * w
        d = to - a
        far = np.linalg.norm(d, axis=1).clip(.05, (l1 + l2) * .999)
        d = unit(d)
        side = unit(pole - np.einsum("ni,ni->n", pole, d)[:, None] * d)
        x = (l1 ** 2 - l2 ** 2 + far ** 2) / (2 * far)
        y = np.sqrt(np.maximum(l1 ** 2 - x ** 2, 0))
        mid = a + d * x[:, None] + side * y[:, None]
        r = dict(c.r)
        new = swing(c.r[up], at(c, low) - a, mid - a)
        c2 = Clip({**r, up: new}, c.h)
        # What hangs on the upper bone goes with it
        turn = new @ np.transpose(c.r[up], (0, 2, 1))
        for k in c.kids(up)[1:]:
            c2.r[k] = turn @ c.r[k]
        was = at(c2, end) - at(c2, low)
        new = swing(c2.r[low], was, a + d * far[:, None] - mid)
        turn = new @ np.transpose(c2.r[low], (0, 2, 1))
        c3 = Clip(dict(c2.r), c.h)
        for k in c2.kids(low):
            c3.r[k] = turn @ c2.r[k]
        return c3

    def set_bone(c, bone, R):
        turn = R @ np.transpose(c.r[bone], (0, 2, 1))
        r = dict(c.r)
        for k in c.kids(bone):
            r[k] = turn @ r[k]
        return Clip(r, c.h)

    # The closed right fist of the swordsman, and the same one mirrored for the left; the haft lies where the bent fingers are
    FINGERS = [f"{f}_0{i}" for f in ("thumb", "index", "middle", "ring", "pinky") for i in "123"]
    M = np.diag([-1., 1, 1])
    held = C["Sword_Idle"]
    fist = {}
    for b in FINGERS:
        d = lambda n: held.r[n][10] @ TR[n].T
        fist[b + "_r"] = held.r["hand_r"][10].T @ held.r[b + "_r"][10]
        fist[b + "_l"] = (M @ d("hand_r") @ M @ TR["hand_l"]).T @ (M @ d(b + "_r") @ M @ TR[b + "_l"])

    def tube(q):
        at_ = {}
        for f in ("index", "middle", "ring", "pinky"):
            p, R, was = np.zeros(3), np.eye(3), f"hand_{q}"
            for i in "123":
                b = f"{f}_0{i}_{q}"
                p = p + R @ local(was, heads[b] - heads[was])
                R, was = fist[b], b
                at_.setdefault(f, []).append(p)
        mean = {f: np.mean(v, 0) for f, v in at_.items()}
        return np.mean(list(mean.values()), 0), mean["index"] - mean["pinky"]
    base = turned.cut(0, 0)

    def body(secs, hips, lean, twist, left, right, head=((0, 0, 0),)):
        """hips: keys (t, x, y, z); lean, twist: the back in degrees forward and to the left; left, right: the feet (t, x, y, z of the
        ankle, turned out, heel up); head: (t, up and down, to the side)."""
        n = int(round(secs * 30)) + 1
        c = Clip({k: np.repeat(v[:1], n, 0) for k, v in base.r.items()}, curve(hips, n))
        # The legs begin straight under the hips
        for k in c.kids("pelvis"):
            if k.split("_")[0] in ("thigh", "calf", "foot", "ball"):
                c.r[k] = np.repeat(TR[k][None], n, 0)
        tw, le = curve(twist, n)[:, 0], curve(lean, n)[:, 0]
        c = c.turn("pelvis", Z, tw * .25).turn("pelvis", X, le * .22)
        for b in ("spine_01", "spine_02", "spine_03"):
            c = c.turn(b, X, le * .26).turn(b, Z, tw * .25)
        he = curve(head, n)
        c = c.turn("neck_01", Z, he[:, 1] - tw * .8).turn("neck_01", X, he[:, 0] - le * .6)
        for q, keys in (("l", left), ("r", right)):
            f = curve(keys, n)
            out_, heel = f[:, 3] * (1 if q == "l" else -1), f[:, 4]
            pole = np.stack([np.sin(np.radians(out_)), -np.cos(np.radians(out_)), np.zeros(n)], 1)
            c = limb(c, f"thigh_{q}", f"calf_{q}", f"foot_{q}", f[:, :3], pole)
            R = np.repeat(TR[f"foot_{q}"][None], n, 0)
            c = set_bone(c, f"foot_{q}", R).turn(f"foot_{q}", X, heel).turn(f"foot_{q}", Z, out_)
            c = c.turn(f"ball_{q}", X, -np.maximum(heel, 0) * .8)
        return c

    def axe(c, grip, haft, edge, left=((0, 1),), elbows=(-.75, .3, -.6)):
        """grip: keys of the right fist; haft: which way the axe's head lies; edge: which way it cuts; left: whether the left hand is on it."""
        n = len(c)
        g, d, e = curve(grip, n), unit(curve(haft, n)), curve(edge, n)
        e = unit(e - np.einsum("ni,ni->n", e, d)[:, None] * d)
        w = curve(left, n)
        for q, s, k in (("r", 1, 0.0), ("l", -1, .125)):
            h = f"hand_{q}"
            palm, line = tube(q)
            line /= np.linalg.norm(line)
            ahead = local(h, heads[f"middle_01_{q}"] - heads[h])
            ahead -= line * (ahead @ line)
            ahead /= np.linalg.norm(ahead)
            L = np.stack([line, ahead, np.cross(line, ahead)], 1)
            R = np.stack([d, e, np.cross(d, e)], 2) @ L.T
            to = g - d * k - R @ palm
            pole = np.repeat(np.array([[elbows[0] * s, elbows[1], elbows[2]]]), n, 0)
            much = None if q == "r" else w
            c = limb(c, f"upperarm_{q}", f"lowerarm_{q}", h, to, pole, much)
            if q == "l":
                R = slerp(c.r[h], R, w[:, 0])
            c = set_bone(c, h, R)
            if q == "l":
                for b in FINGERS:
                    c.r[b + "_l"] = c.r[h] @ np.repeat(fist[b + "_l"][None], n, 0)
        return c

    def through(keys, secs):
        """From pose to pose: (time, one frame of a clip, where its hips are or None)."""
        n = int(round(secs * 30)) + 1
        s = np.arange(n) / 30
        t = np.array([k[0] for k in keys])
        i = np.searchsorted(t, s, "right").clip(1, len(t) - 1) - 1
        f = ((s - t[i]) / (t[i + 1] - t[i])).clip(0, 1)
        ease = np.array([k[2] if len(k) > 2 else 0 for k in keys])[i + 1]   # 0: starts and ends softly; 1: falls, faster and faster; -1: thrown, and slowing down
        f = np.where(ease == 0, f * f * (3 - 2 * f), np.where(ease > 0, f * f, 1 - (1 - f) ** 2))
        r = {b: slerp(np.stack([keys[a][1].r[b][0] for a in i]), np.stack([keys[a + 1][1].r[b][0] for a in i]), f) for b in keys[0][1].r}
        h = np.stack([k[1].h[0] for k in keys])
        return Clip(r, h[i] * (1 - f)[:, None] + h[i + 1] * f[:, None])

    # ---- Whoever dies ----
    one = lambda c, t: Clip({k: v[min(int(round(t * 30)), len(c) - 1)][None].copy() for k, v in c.r.items()}, c.h[min(int(round(t * 30)), len(c) - 1)][None].copy())
    down, up, fall = one(out["broken"], 0), one(out["broken_say"], 0).turn("spine_01", X, -26).turn("neck_01", X, 8), C["Death01"]
    sat, back_, lies = one(fall, .93), one(fall, 1.16), one(fall, 2.4)
    for p in (sat, back_, lies):
        p.h[:, :2] -= fall.h[0, :2]
    # Sat back on his heels and lying: the hips stay over the knees he had, and go on from there
    sat.h[0, 1] = .16
    back_.h[0, 1] = .24
    lies.h[0, 1] = .30

    def whole(p, axis, deg, hips=None):
        """The whole body turned about an axis through the hips."""
        q = p.turn("pelvis", axis, deg)
        return Clip(q.r, np.array([hips], float) if hips is not None else q.h)
    face = whole(whole(lies, Y, 180), Z, 180)      # on his face, the head towards the other
    prone = lambda turn, hips: whole(face, Z, turn, hips)
    kills = {}
    stance = dict(left=[(0, .13, -.20, .09, 12, 0)], right=[(0, -.16, .24, .10, 32, 8)])

    # 0  Quietly, from behind: between neck and shoulder of someone who stands there and hears nothing
    a = body(1.5, [(0, 0, 0, .93), (.30, -.02, .06, .95), (.44, -.02, -.10, .90), (.52, -.02, -.16, .86), (.80, -.02, -.12, .87), (1.5, 0, 0, .95)],
             [(0, 14), (.30, 0), (.52, 32), (.80, 30), (1.5, 10)], [(0, -8), (.30, -40), (.52, 26), (.80, 20), (1.5, -6)],
             [(0, .13, -.20, .09, 12, 0), (.28, .13, -.20, .09, 12, 0), (.38, .13, -.36, .13, 12, -8), (.46, .13, -.46, .09, 12, 0), (1.5, .13, -.46, .09, 12, 0)],
             [(0, -.16, .24, .10, 32, 8), (.52, -.16, .22, .14, 28, 30), (.85, -.16, .22, .14, 28, 30), (1.15, -.16, .08, .10, 28, 8), (1.5, -.16, .08, .10, 28, 8)], [(0, 10, 0), (.30, 10, 0), (.52, 8, 0), (.95, 20, 0), (1.5, 6, 0)])
    kills["kill_0"] = axe(a, [(0, -.14, -.34, 1.06), (.16, -.34, -.10, 1.30), (.30, -.38, .02, 1.62), (.42, -.24, -.42, 1.62), (.52, -.04, -.70, 1.34), (.72, .02, -.68, 1.16), (.95, -.04, -.52, 1.02), (1.2, -.14, -.36, 1.04), (1.5, -.14, -.36, 1.04)],
                        [(0, .35, -.75, .55), (.16, -.30, .20, .93), (.30, -.35, .72, .60), (.42, -.20, -.40, .88), (.52, .12, -.98, .16), (.72, .20, -.96, -.20), (.95, .30, -.90, .10), (1.2, .35, -.78, .50), (1.5, .35, -.78, .50)],
                        [(0, 0, -.6, -.8), (.16, .3, -.9, 0), (.30, .4, -.6, .7), (.42, .5, -.8, -.2), (.52, .5, -.1, -.86), (.72, .4, -.2, -.88), (1.2, 0, -.6, -.8), (1.5, 0, -.6, -.8)])
    idle = one(C["Idle_Loop"], 0)
    kills["die_0"] = through([(0, idle), (.48, idle), (.58, idle.turn("spine_01", X, 14).turn("neck_01", X, -22).turn("neck_01", Y, -16).turn("upperarm_l", X, -20).turn("upperarm_r", X, -24).shift((0, -.02, -.06)), -1),
                              (.90, Clip(up.r, up.h + (0, -.06, 0)), 1), (1.02, down, -1), (1.30, prone(12, (.02, -.18, .28)), 1), (1.38, prone(12, (.02, -.20, .145)), 1), (1.44, prone(12, (.02, -.20, .16)), -1), (1.5, prone(12, (.02, -.20, .145)), 1)], 1.5)

    # 1  Over the head with both hands, and down
    a = body(1.9, [(0, 0, 0, .95), (.36, 0, .07, .99), (.56, 0, -.06, .93), (.66, 0, -.14, .82), (.78, 0, -.17, .72), (.95, 0, -.16, .72), (1.25, 0, -.05, .88), (1.9, 0, 0, .95)],
             [(0, 10), (.36, -14), (.50, -8), (.66, 44), (.95, 46), (1.25, 20), (1.9, 8)], [(0, -8), (.36, -22), (.66, 10), (1.0, 8), (1.9, -6)],
             [(0, .13, -.20, .09, 12, 0), (.30, .13, -.20, .09, 12, 0), (.44, .13, -.38, .15, 12, -8), (.56, .13, -.48, .09, 12, 0), (1.9, .13, -.48, .09, 12, 0)],
             [(0, -.16, .24, .10, 32, 8), (.36, -.16, .24, .09, 32, 0), (.66, -.16, .22, .14, 28, 30), (1.1, -.16, .22, .14, 28, 30), (1.45, -.16, .06, .10, 28, 8), (1.9, -.16, .06, .10, 28, 8)], [(0, 12, 0), (.36, 14, 0), (.66, 10, 0), (1.3, 18, 0), (1.9, 6, 0)])
    kills["kill_1"] = axe(a, [(0, -.14, -.34, 1.06), (.18, -.20, -.18, 1.46), (.36, -.08, .04, 1.96), (.48, -.05, -.18, 2.02), (.58, -.03, -.62, 1.56), (.66, -.03, -.80, 1.06), (.78, -.03, -.82, .80), (.95, -.03, -.81, .79), (1.10, -.05, -.66, 1.06), (1.35, -.14, -.42, 1.04), (1.9, -.14, -.36, 1.04)],
                        [(0, .35, -.75, .55), (.18, -.25, .10, .95), (.36, .06, .85, -.10), (.48, .04, .60, .60), (.58, 0, -.60, .75), (.66, 0, -.99, -.05), (.78, 0, -.95, -.28), (.95, 0, -.95, -.30), (1.10, .08, -.90, .25), (1.35, .35, -.78, .40), (1.9, .35, -.78, .50)],
                        [(0, 0, -.6, -.8), (.18, 0, -1, .1), (.36, 0, -.1, 1), (.48, 0, -.7, .6), (.58, 0, -.8, -.6), (.66, 0, -.18, -1), (.95, 0, -.2, -1), (1.35, 0, -.6, -.8), (1.9, 0, -.6, -.8)])
    kills["die_1"] = through([(0, down), (.36, up), (.65, up), (.80, down.turn("spine_01", X, 22).turn("neck_01", X, 18).shift((0, 0, -.05)), -1), (1.02, down.turn("spine_01", X, 16).turn("neck_01", X, 26).turn("upperarm_l", X, 14).turn("upperarm_r", X, 18).shift((0, .02, -.06))),
                              (1.30, prone(58, (.06, -.02, .30)), 1), (1.40, prone(60, (.07, -.03, .15)), 1), (1.47, prone(60, (.07, -.03, .17)), -1), (1.56, prone(61, (.07, -.03, .145)), 1), (1.9, prone(61, (.07, -.03, .145)))], 1.9)
    kills["jolt_1"] = through([(0, down), (.36, up), (.65, up), (.80, down.turn("spine_01", X, 20).turn("neck_01", X, 18), -1), (1.0, down.turn("spine_01", X, 12)), (1.9, down)], 1.9)

    # 2  The haft into the face, and back round with the edge
    a = body(2.0, [(0, 0, 0, .95), (.20, -.02, .05, .93), (.36, .03, -.10, .91), (.62, .06, -.06, .90), (.84, .02, -.12, .87), (1.05, -.04, -.12, .88), (1.5, 0, -.02, .95), (2.0, 0, 0, .95)],
             [(0, 10), (.20, 6), (.36, 28), (.62, 14), (.84, 30), (1.05, 24), (1.5, 10), (2.0, 8)], [(0, -8), (.20, -44), (.36, 22), (.62, 50), (.74, 34), (.86, -26), (1.05, -44), (1.5, -20), (2.0, -6)],
             [(0, .13, -.20, .09, 12, 0), (.18, .13, -.20, .09, 12, 0), (.28, .13, -.30, .14, 12, -8), (.36, .13, -.38, .09, 12, 0), (2.0, .13, -.38, .09, 12, 0)],
             [(0, -.16, .24, .10, 32, 8), (.62, -.16, .24, .15, 30, 26), (.84, -.18, .20, .10, 36, 10), (2.0, -.18, .20, .10, 36, 8)], [(0, 12, 0), (.36, 12, 0), (.86, 14, 0), (2.0, 6, 0)])
    kills["kill_2"] = axe(a, [(0, -.14, -.34, 1.06), (.20, -.42, -.08, 1.24), (.30, -.24, -.54, 1.10), (.36, .02, -.70, 1.04), (.50, .28, -.46, 1.14), (.64, .34, -.22, 1.34), (.74, .26, -.44, 1.28), (.82, .04, -.72, 1.05), (.90, -.28, -.62, .96), (1.06, -.52, -.24, .94), (1.5, -.22, -.34, 1.02), (2.0, -.14, -.36, 1.04)],
                        [(0, .35, -.75, .55), (.20, -.45, .30, .84), (.30, -.80, -.40, .30), (.36, -.45, -.86, .16), (.50, .30, -.60, .70), (.64, .72, .30, .62), (.74, .85, -.40, .30), (.82, .45, -.88, .04), (.90, -.45, -.88, -.12), (1.06, -.90, -.10, -.42), (1.5, .10, -.85, .50), (2.0, .35, -.78, .50)],
                        [(0, 0, -.6, -.8), (.20, -.6, -.8, 0), (.36, .8, -.6, 0), (.50, .9, -.2, -.1), (.64, .3, -.9, .2), (.74, -.5, -.85, 0), (.82, -.88, -.45, 0), (.90, -.85, .45, 0), (1.06, .1, .95, 0), (1.5, 0, -.5, -.85), (2.0, 0, -.6, -.8)],
                        elbows=(-.8, .1, -.55))
    struck = up.turn("spine_01", Z, -26).turn("spine_02", Z, -16).turn("neck_01", Z, -30).turn("spine_01", Y, 14)
    kills["die_2"] = through([(0, down), (.26, up), (.34, up), (.44, struck, -1), (.70, struck.turn("spine_01", X, 12).turn("neck_01", X, 14)), (.82, up.turn("spine_01", Z, -14).turn("spine_01", X, 6)),
                              (.94, up.turn("spine_01", Z, 34).turn("spine_02", Z, 18).turn("neck_01", Z, 34).turn("spine_01", X, -8), -1), (1.12, sat.turn("spine_01", Z, 24)), (1.34, whole(back_, Z, -28, (-.08, .24, .16)), 1), (1.46, whole(back_, Z, -30, (-.08, .27, .17))), (1.66, whole(lies, Z, -32, (-.08, .30, lies.h[0, 2])), 1), (2.0, whole(lies, Z, -32, (-.08, .30, lies.h[0, 2])))], 2.0)
    kills["jolt_2"] = through([(0, down), (.26, up), (.34, up), (.44, struck, -1), (.70, struck.turn("spine_01", X, 12)), (.82, up.turn("spine_01", Z, -14)), (.94, up.turn("spine_01", Z, 30).turn("neck_01", Z, 26), -1), (1.4, down.turn("spine_01", Z, 10)), (2.0, down)], 2.0)

    # 3  The boot against his chest, two steps after him, and down on him where he lies
    a = body(2.4, [(0, 0, 0, .95), (.22, .07, .02, .97), (.36, .08, -.06, .98), (.46, .08, -.10, .97), (.70, .02, -.30, .92), (.95, .02, -.68, .95), (1.18, 0, -.92, .99), (1.32, 0, -1.02, .88), (1.42, 0, -1.10, .68), (1.76, 0, -1.10, .68), (2.05, 0, -1.02, .88), (2.4, 0, -1.0, .95)],
             [(0, 10), (.22, -4), (.40, -20), (.55, -8), (.80, 8), (1.16, -14), (1.29, 6), (1.42, 54), (1.76, 56), (2.05, 22), (2.4, 8)], [(0, -8), (.40, 10), (.80, -14), (1.16, -18), (1.42, 8), (2.4, -6)],
             [(0, .13, -.20, .09, 12, 0), (.62, .13, -.20, .09, 14, 6), (.74, .15, -.30, .17, 14, 26), (.90, .24, -.86, .20, 12, 4), (1.04, .27, -1.24, .09, 14, 0), (2.4, .27, -1.24, .09, 14, 0)],
             [(0, -.16, .24, .10, 32, 8), (.12, -.15, .20, .16, 26, 30), (.26, -.08, -.22, .62, 6, 6), (.40, -.05, -.88, .86, 0, -52), (.48, -.05, -.90, .84, 0, -50), (.60, -.10, -.66, .42, 6, -20), (.72, -.22, -.62, .09, 18, 0), (1.05, -.24, -.62, .10, 22, 8), (1.42, -.25, -.64, .16, 26, 40), (1.76, -.25, -.64, .16, 26, 40), (2.05, -.25, -.68, .10, 28, 8), (2.4, -.25, -.68, .10, 28, 8)], [(0, 12, 0), (.40, 14, 0), (1.16, 24, 0), (1.42, 6, 0), (1.76, 4, 0), (2.4, 6, 0)])
    kills["kill_3"] = axe(a, [(0, -.14, -.34, 1.06), (.30, -.22, -.22, 1.18), (.50, -.24, -.20, 1.16), (.74, -.20, -.42, 1.36), (.98, -.10, -.70, 1.78), (1.15, -.06, -.90, 1.98), (1.26, -.04, -1.18, 1.94), (1.35, -.02, -1.66, 1.28), (1.42, -.02, -1.76, .62), (1.76, -.02, -1.76, .60), (1.93, -.04, -1.62, .82), (2.12, -.12, -1.40, 1.0), (2.4, -.14, -1.36, 1.04)],
                        [(0, .35, -.75, .55), (.30, .50, -.55, .68), (.50, .50, -.50, .70), (.74, .10, -.10, .98), (.98, -.05, .45, .88), (1.15, .06, .88, -.05), (1.26, .04, .40, .85), (1.35, 0, -.80, .55), (1.42, 0, -.86, -.50), (1.76, 0, -.85, -.52), (1.93, .08, -.92, .05), (2.12, .30, -.82, .38), (2.4, .35, -.78, .50)],
                        [(0, 0, -.6, -.8), (.30, 0, -.8, -.6), (.74, 0, -1, .1), (.98, 0, -.9, .4), (1.15, 0, -.05, 1), (1.26, 0, -.9, .4), (1.35, 0, -.6, -.8), (1.42, 0, .5, -.86), (1.76, 0, .5, -.86), (2.12, 0, -.4, -.9), (2.4, 0, -.6, -.8)])
    kills["die_3"] = through([(0, down), (.26, up), (.40, up), (.52, up.turn("spine_01", X, -26).turn("neck_01", X, 30).turn("upperarm_l", X, -34).turn("upperarm_r", X, -30).shift((0, .08, .02)), -1), (.70, Clip(sat.r, sat.h + (0, .10, 0))), (.84, Clip(back_.r, back_.h + (0, .16, 0)), 1), (.96, Clip(back_.r, back_.h + (0, .18, .03)), -1),
                              (1.10, Clip(lies.r, lies.h + (0, .14, 0)), 1), (1.40, Clip(lies.turn("neck_01", X, 16).turn("upperarm_l", X, -30).turn("lowerarm_l", X, -30).r, lies.h + (0, .14, 0))),
                              (1.48, Clip(lies.turn("spine_01", X, 18).turn("neck_01", X, 24).turn("thigh_l", X, -26).turn("calf_l", X, 34).turn("thigh_r", X, -16).turn("calf_r", X, 22).r, lies.h + (0, .14, -.01)), -1), (1.80, Clip(lies.r, lies.h + (0, .14, 0))), (2.4, Clip(lies.r, lies.h + (0, .14, 0)))], 2.4)

    # 4  The head of the axe into his chest, a moment eye to eye, and the boot to get it out again
    a = body(2.3, [(0, 0, 0, .95), (.18, -.02, .08, .92), (.34, .02, -.20, .88), (.90, .02, -.19, .89), (1.08, .06, -.10, .96), (1.22, .08, -.08, .97), (1.34, .08, .02, .95), (1.62, .02, .02, .93), (2.3, 0, 0, .95)],
             [(0, 10), (.18, 12), (.34, 24), (.90, 22), (1.10, 6), (1.24, -6), (1.36, -14), (1.65, 8), (2.3, 8)], [(0, -8), (.18, -40), (.34, 26), (.90, 22), (1.24, 6), (1.36, -18), (1.7, -10), (2.3, -6)],
             [(0, .13, -.20, .09, 12, 0), (.18, .13, -.20, .09, 12, 0), (.27, .13, -.38, .14, 10, -8), (.34, .13, -.50, .09, 10, 0), (.95, .13, -.50, .09, 10, 0), (2.3, .13, -.50, .09, 10, 0)][:5] + [(2.3, .13, -.50, .09, 10, 0)],
             [(0, -.16, .24, .10, 32, 8), (.34, -.16, .22, .15, 28, 34), (.86, -.16, .22, .15, 28, 34), (1.04, -.08, -.20, .60, 6, 8), (1.18, -.06, -.80, .84, 0, -46), (1.28, -.06, -.92, .84, 0, -48), (1.42, -.10, -.42, .46, 8, -10), (1.62, -.16, .12, .10, 26, 8), (2.3, -.16, .12, .10, 26, 8)], [(0, 12, 0), (.34, 10, 0), (.90, 14, 0), (1.3, 12, 0), (2.3, 6, 0)])
    kills["kill_4"] = axe(a, [(0, -.14, -.34, 1.06), (.18, -.30, .02, 1.04), (.34, -.04, -.62, 1.08), (.60, -.04, -.60, 1.05), (.90, -.04, -.62, 1.02), (1.18, -.04, -.56, 1.04), (1.28, -.06, -.44, 1.08), (1.38, -.20, -.16, 1.14), (1.70, -.16, -.34, 1.04), (2.3, -.14, -.36, 1.04)],
                        [(0, .35, -.75, .55), (.18, .22, -.97, .06), (.34, .02, -1, .06), (.90, .02, -1, .02), (1.28, .04, -1, .06), (1.38, .20, -.94, .28), (1.70, .35, -.80, .45), (2.3, .35, -.78, .50)],
                        [(0, 0, -.6, -.8), (.18, 0, -.1, -1), (.90, .1, 0, -1), (1.28, 0, 0, -1), (1.70, 0, -.4, -.9), (2.3, 0, -.6, -.8)])
    speared = up.turn("spine_01", X, 16).turn("neck_01", X, 8).turn("upperarm_l", X, -46).turn("upperarm_r", X, -46).turn("lowerarm_l", X, -30).turn("lowerarm_r", X, -30).turn("upperarm_l", Z, 14).turn("upperarm_r", Z, -14)
    kills["die_4"] = through([(0, down), (.24, up), (.32, up), (.40, Clip(speared.r, speared.h + (0, .06, 0)), -1), (.62, Clip(speared.turn("neck_01", X, -20).r, speared.h + (0, .05, .01))), (1.0, Clip(speared.turn("neck_01", X, 22).turn("spine_01", X, 6).r, speared.h + (0, .05, -.02))), (1.22, Clip(speared.turn("neck_01", X, 26).turn("upperarm_l", X, 30).turn("upperarm_r", X, 30).r, speared.h + (0, .05, -.02))),
                              (1.34, up.turn("spine_01", X, -20).turn("neck_01", X, 24).turn("upperarm_l", X, -30).turn("upperarm_r", X, -36).shift((0, .12, 0)), -1), (1.50, Clip(sat.r, sat.h + (0, .10, 0))), (1.66, Clip(back_.r, back_.h + (0, .16, 0)), 1), (1.78, Clip(back_.r, back_.h + (0, .18, .02)), -1), (1.94, Clip(lies.r, lies.h + (0, .14, 0)), 1), (2.3, Clip(lies.r, lies.h + (0, .14, 0)))], 2.3)

    # ---- Work: "hew" down onto something that lies there, "fell" into something that stands there. Both go round and round. ----
    def round_(c, by):
        k = int(round(by * 30))
        cut = lambda v: np.concatenate([np.roll(v[:-1], -k, 0), v[k][None]])
        return Clip({b: cut(v) for b, v in c.r.items()}, cut(c.h))
    a = body(1.2, [(0, 0, .05, .97), (.18, 0, -.04, .93), (.30, 0, -.12, .74), (.44, 0, -.12, .74), (.66, 0, -.03, .88), (1.2, 0, .05, .97)],
             [(0, -10), (.18, 6), (.30, 56), (.44, 58), (.66, 28), (.95, -2), (1.2, -10)], [(0, -14), (.30, 6), (.44, 6), (.8, -12), (1.2, -14)],
             [(0, .17, -.30, .09, 14, 0)], [(0, -.19, .26, .10, 30, 6), (.30, -.19, .26, .14, 30, 26), (.44, -.19, .26, .14, 30, 26), (.8, -.19, .26, .10, 30, 6), (1.2, -.19, .26, .10, 30, 6)],
             [(0, 16, 0), (.30, 10, 0), (.44, 8, 0), (.8, 18, 0), (1.2, 16, 0)])
    out["hew"] = round_(axe(a, [(0, -.10, .02, 1.90), (.12, -.07, -.18, 1.96), (.22, -.04, -.62, 1.46), (.30, -.02, -.74, .61), (.44, -.02, -.74, .60), (.58, -.05, -.62, .84), (.78, -.22, -.32, 1.26), (1.0, -.18, -.08, 1.66), (1.2, -.10, .02, 1.90)],
                            [(0, .08, .86, .05), (.12, .05, .50, .75), (.22, 0, -.70, .70), (.30, 0, -.96, -.28), (.44, 0, -.95, -.30), (.58, .06, -.96, .10), (.78, .25, -.55, .80), (1.0, .05, .45, .90), (1.2, .08, .86, .05)],
                            [(0, 0, -.05, 1), (.12, 0, -.8, .5), (.22, 0, -.7, -.7), (.30, 0, .28, -.96), (.44, 0, .30, -.95), (.58, 0, -.1, -1), (.78, 0, -.85, -.5), (1.0, 0, -.9, .45), (1.2, 0, -.05, 1)]), 4 / 30)
    a = body(1.2, [(0, -.05, .03, .95), (.18, 0, 0, .92), (.30, .04, -.05, .88), (.44, .04, -.05, .88), (.7, 0, 0, .92), (1.2, -.05, .03, .95)],
             [(0, 6), (.18, 14), (.30, 30), (.44, 31), (.7, 18), (1.2, 6)], [(0, -52), (.14, -40), (.30, 16), (.44, 18), (.7, -18), (1.0, -48), (1.2, -52)],
             [(0, .20, -.28, .09, 16, 0)], [(0, -.21, .24, .09, 34, 0), (.30, -.21, .24, .13, 28, 22), (.44, -.21, .24, .13, 28, 22), (.8, -.21, .24, .09, 34, 0), (1.2, -.21, .24, .09, 34, 0)],
             [(0, 8, 14), (.30, 8, 0), (.44, 8, 0), (1.2, 8, 14)])
    out["fell"] = round_(axe(a, [(0, -.46, .10, 1.36), (.12, -.46, -.10, 1.32), (.22, -.30, -.50, 1.08), (.30, -.08, -.66, .84), (.44, -.08, -.66, .83), (.62, -.20, -.52, .92), (.90, -.42, -.10, 1.24), (1.2, -.46, .10, 1.36)],
                             [(0, -.50, .55, .68), (.12, -.75, .20, .62), (.22, -.70, -.68, .10), (.30, .05, -.97, -.22), (.44, .06, -.97, -.22), (.62, -.20, -.97, -.05), (.90, -.62, -.10, .76), (1.2, -.50, .55, .68)],
                             [(0, .2, -.7, .6), (.12, .4, -.85, .2), (.22, .75, -.6, -.35), (.30, .92, .0, -.38), (.44, .92, .0, -.38), (.62, .85, -.2, -.45), (.90, .4, -.85, .2), (1.2, .2, -.7, .6)], elbows=(-.8, .2, -.5)), 4 / 30)
    # Where he walks, the man himself has to go along in the game, or he would glide back at the end: (time, metres)
    go = {"kill_3": [(0, 0), (.55, 0), (1.25, 1.0), (2.4, 1.0)]}
    for k, keys in go.items():
        kills[k].h[:, 1] += curve(keys, len(kills[k]))[:, 0]
    out |= kills
    # The moments at which something strikes, for the sound, the blood and the picture
    hits = {"kill_0": [.52], "kill_1": [.70], "kill_2": [.36, .86], "kill_3": [.44, 1.42], "kill_4": [.34, 1.26]}
    return {k: {"strikes": v} | ({"go": [go[k][1][0], go[k][2][0], go[k][2][1]]} if k in go else {}) for k, v in hits.items()}
