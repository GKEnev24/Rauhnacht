"""Rigged, animated characters. One parametric body builds the whole cast."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from kit import *

FPS = 30


def clamp01(x):
    return max(0.0, min(1.0, x))


def smooth(a, b, x):
    t = clamp01((x - a) / (b - a))
    return t * t * (3 - 2 * t)


class Rig:
    """Collects bones and skinned parts, then builds one armature + one mesh + baked actions."""

    def __init__(self, name):
        self.name, self.bones, self.parts = name, {}, []

    def bone(self, name, head, tail, parent=None):
        self.bones[name] = (Vector(head), Vector(tail), parent)

    def bind(self, ob, weights):
        """weights: a bone name, or fn(vertex position) -> {bone: weight}."""
        self.parts.append((ob, weights))
        return ob

    def build(self):
        arm = bpy.data.armatures.new(self.name + "_rig")
        self.ob = bpy.data.objects.new("rig", arm)
        bpy.context.collection.objects.link(self.ob)
        bpy.context.view_layer.objects.active = self.ob
        bpy.ops.object.mode_set(mode="EDIT")
        for n, (h, t, p) in self.bones.items():
            b = arm.edit_bones.new(n)
            b.head, b.tail = h, t
            if p:
                b.parent = arm.edit_bones[p]
        bpy.ops.object.mode_set(mode="OBJECT")
        for ob, weights in self.parts:
            groups = {}
            for v in ob.data.vertices:
                w = {weights: 1.0} if isinstance(weights, str) else weights(v.co)
                total = sum(w.values())
                for b, k in w.items():
                    if k > 0.001:
                        if b not in groups:
                            groups[b] = ob.vertex_groups.new(name=b)
                        groups[b].add([v.index], k / total, "REPLACE")
        self.mesh = join([o for o, _ in self.parts], self.name)
        self.mesh.parent = self.ob
        m = self.mesh.modifiers.new("Armature", "ARMATURE")
        m.object = self.ob
        self.rest = {b.name: b.matrix_local.to_3x3() for b in arm.bones}
        for pb in self.ob.pose.bones:
            pb.rotation_mode = "QUATERNION"

    def action(self, name, seconds, pose, step=2):
        """pose(t in 0..1) -> {bone: (rx, ry, rz)} in armature axes, or (rx, ry, rz, (dx, dy, dz))."""
        act = bpy.data.actions.new(name)
        self.ob.animation_data_create()
        self.ob.animation_data.action = act
        n = max(1, round(seconds * FPS))
        frames = sorted(set(list(range(0, n + 1, step)) + [n]))
        for f in frames:
            p = pose(f / n)
            for b in self.bones:
                pb = self.ob.pose.bones[b]
                v = p.get(b, (0, 0, 0))
                M = self.rest[b]
                pb.rotation_quaternion = (M.inverted() @ Euler(v[:3], "XYZ").to_matrix() @ M).to_quaternion()
                pb.location = M.inverted() @ Vector(v[3]) if len(v) > 3 else (0, 0, 0)
                pb.keyframe_insert("rotation_quaternion", frame=f)
                if len(v) > 3 or b == "hips":
                    pb.keyframe_insert("location", frame=f)
        track = self.ob.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, act)
        self.ob.animation_data.action = None
        for pb in self.ob.pose.bones:
            pb.rotation_quaternion, pb.location = (1, 0, 0, 0), (0, 0, 0)

    def export(self):
        bpy.context.scene.render.fps = FPS
        export(self.name, "characters", export_animations=True, export_animation_mode="NLA_TRACKS",
               export_force_sampling=True, export_skins=True, export_def_bones=False, export_optimize_animation_size=True,
               export_vertex_color="ACTIVE", export_all_vertex_colors=False)


ADULT = dict(ankle=.09, hip=.80, waist=.92, chest=1.16, neck=1.40, head=1.60, hr=.175, shoulder=.185, arm=.56, girth=.20, foot=1.0, thigh=.075)
CHILD = dict(ankle=.08, hip=.47, waist=.56, chest=.74, neck=.90, head=1.085, hr=.18, shoulder=.125, arm=.37, girth=.145, foot=.86, thigh=.058)


def person(name, P, skin="skin_e8b18c", coat="cloth_a5302c", coat_len=.52, trousers="cloth_3a3f55", boots="gloss_4a2f22",
           mitten="knit_e8dcc0", scarf=None, scarf_tail=False, hat=None, hat_col="knit_b3202a", hair="fur_5a3825", hair_style="short",
           beard=None, brows=None, glasses=False, apron=None, shawl=None, fur="fur_efe8da", belt="gloss_3b2519", buttons=True,
           nose=1.0, eye="gloss_16110f", lashes=False, stoop=0.0):
    r = Rig(name)
    hz, wz, cz, nz, kz, hr, sw = (P[k] for k in ("hip", "waist", "chest", "neck", "head", "hr", "shoulder"))
    g, arm = P["girth"], P["arm"]
    knee, ank = (hz + P["ankle"]) / 2 + .01, P["ankle"]
    lx = g * .47
    r.bone("root", (0, 0, 0), (0, 0, .1))
    r.bone("hips", (0, 0, hz), (0, 0, wz), "root")
    r.bone("spine", (0, 0, wz), (0, 0, cz), "hips")
    r.bone("chest", (0, 0, cz), (0, 0, nz), "spine")
    r.bone("head", (0, 0, nz), (0, 0, kz + hr), "chest")
    r.bone("eyes", (0, -hr * .9, kz), (0, -hr * .9, kz + .05), "head")
    r.bone("mouth", (0, -hr * .9, kz - hr * .47), (0, -hr * .9, kz - hr * .47 + .03), "head")
    A = {}
    for s, S in ((-1, "R"), (1, "L")):  # facing -Y, so the figure's right hand is at -X
        sh = Vector((s * sw, 0, nz - .055))
        d = Vector((s * .46, 0, -.89)).normalized()
        el, wr = sh + d * arm * .5, sh + d * arm
        r.bone("upper_arm." + S, sh, el, "chest")
        r.bone("forearm." + S, el, wr, "upper_arm." + S)
        r.bone("hand." + S, wr, wr + d * .1, "forearm." + S)
        r.bone("thigh." + S, (s * lx, 0, hz), (s * lx, 0, knee), "hips")
        r.bone("shin." + S, (s * lx, 0, knee), (s * lx, 0, ank), "thigh." + S)
        r.bone("foot." + S, (s * lx, 0, ank), (s * lx, -.12, .03), "shin." + S)
        A[S] = (s, sh, el, wr, d)

    # Legs -------------------------------------------------------------------
    for s, S in ((-1, "R"), (1, "L")):
        x = s * lx
        th = P["thigh"]
        leg = tube([(x, 0, hz + .02), (x, 0, (hz + knee) / 2), (x, 0, knee + .04), (x, 0, knee), (x, 0, knee - .04), (x, .005, ank + .1), (x, .005, ank)],
                   [th * 1.15, th * 1.05, th * .95, th * .92, th * .9, th * .85, th * .8], trousers, 14)
        r.bind(leg, lambda c, S=S: {"thigh." + S: smooth(knee - .05, knee + .05, c.z), "shin." + S: 1 - smooth(knee - .05, knee + .05, c.z)})
        f = P["foot"]
        shaft = lathe([(.062 * f, 0), (.068 * f, .05), (.066 * f, .12 * f), (.078 * f, .19 * f), (.08 * f, .2 * f), (.06 * f, .2 * f)], boots, 16, (x, .01, .05))
        r.bind(shaft, "shin." + S)
        cuff = torus(.073 * f, .02 * f, (x, .01, .05 + .195 * f), fur, segs=16, sides=8)
        r.bind(displace(cuff, .008, 18), "shin." + S)
        toe = ball(.075 * f, (0, 0, 0), boots, (1, 1.72, .82), 18, 12)
        for v in toe.data.vertices:
            v.co.z = max(v.co.z, -.04 * f)
        place(toe, (x, -.052 * f, .058 * f))
        r.bind(toe, "foot." + S)
        sole = box((.125 * f, .225 * f, .028), (x, -.050 * f, .014), "gloss_1c1512", bevel=.012)
        r.bind(sole, "foot." + S)

    # Coat: one lathe from collar to hem, softly following the legs below the hips
    hem = hz - coat_len * (hz - ank)
    G = g * 1.0
    prof = [(G * 1.22, hem + .015), (G * 1.27, hem), (G * 1.29, hem + .02), (G * 1.14, (hem + hz) / 2), (G * 1.02, hz), (G * .93, wz),
            (G * 1.0, (wz + cz) / 2), (G * 1.04, cz), (sw * 1.02, cz + (nz - cz) * .45), (sw * .86, nz - .055), (sw * .56, nz - .012), (hr * .40, nz + .02), (hr * .3, nz + .03)]
    if stoop:
        prof = [(a * (1 + stoop * .12), z) for a, z in prof]
    body = lathe(prof, coat, 30, squash=.80, sharp=70, wave=lambda a, t: 1 + (.035 * math.sin(a * 8) * (1 - t * 3) if t < .33 else 0))

    def coat_w(c):
        w = {}
        if c.z >= hz:
            a, b = smooth(wz - .05, wz + .06, c.z), smooth(cz - .08, cz + .05, c.z)
            return {"hips": 1 - a, "spine": a * (1 - b), "chest": a * b}
        k = .80 * smooth(hz, hem, c.z)
        side = smooth(-lx, lx, c.x)
        w["hips"], w["thigh.L"], w["thigh.R"] = 1 - k, k * side, k * (1 - side)
        return w

    r.bind(body, coat_w)
    if fur:
        def ring(rad, z, th):
            t = place(torus(rad, th, (0, 0, 0), fur, segs=34, sides=8), (0, 0, z))
            for v in t.data.vertices:
                v.co.y *= .80
            return displace(t, th * .45, 16)
        r.bind(ring(G * 1.27, hem + .012, .026), coat_w)
        if not scarf:
            r.bind(ring(hr * .5, nz + .012, .03), "chest")
    if belt:
        t = torus(G * .955, .016, (0, 0, wz), belt, segs=30, sides=6)
        for v in t.data.vertices:
            v.co.y *= .81
            v.co.z = wz + (v.co.z - wz) * 1.7
        r.bind(t, coat_w)
        r.bind(box((.065, .02, .055), (0, -G * .79, wz), "gloss_d8b04a", bevel=.007), coat_w)
    if buttons and not apron:
        for z in (wz + (cz - wz) * .55, cz + .01, wz - (wz - hem) * .3, wz - (wz - hem) * .58):
            i = min(range(len(prof) - 1), key=lambda j: abs((prof[j][1] + prof[j + 1][1]) / 2 - z))
            (r0, z0), (r1, z1) = prof[i], prof[i + 1]
            rad = r0 + (r1 - r0) * clamp01((z - z0) / ((z1 - z0) or 1))
            r.bind(ball(.016, (0, -rad * .80, z), "gloss_d8b04a", (1, .5, 1), 10, 6), coat_w)
    if apron:
        vs, fs, n, m = [], [], 10, 8
        for j in range(m + 1):
            z = cz + .03 + (hem + .05 - cz - .03) * j / m
            wdt = (.30 if j < 3 else .62)
            i = max(k for k in range(len(prof) - 1) if prof[k][1] <= z or k == 2)
            (r0, z0), (r1, z1) = prof[i], prof[i + 1]
            rad = (r0 + (r1 - r0) * clamp01((z - z0) / ((z1 - z0) or 1))) * 1.045
            for q in range(n + 1):
                a = -math.pi / 2 + (q / n * 2 - 1) * wdt * 1.25
                vs.append((math.cos(a) * rad, math.sin(a) * rad * .80, z))
        for j in range(m):
            for q in range(n):
                k = j * (n + 1) + q
                fs.append((k, k + n + 1, k + n + 2, k + 1))
        r.bind(from_data(vs, fs, apron), coat_w)

    # Arms ------------------------------------------------------------------
    for S, (s, sh, el, wr, d) in A.items():
        ar = P["thigh"] * .92
        L = arm
        pts = [sh - d * .042 + Vector((-s * .03, 0, -.012)), sh - d * .030 + Vector((-s * .02, 0, -.006)), sh - d * .008, sh + d * .035, sh + d * L * .25, el - d * .035, el, el + d * .035, sh + d * L * .8, wr - d * .01]
        sleeve = tube(pts, [ar * .25, ar * .72, ar * 1.0, ar * 1.08, ar * 1.02, ar * .95, ar * .93, ar * .92, ar * .92, ar * .98], coat, 14)

        def arm_w(c, S=S, sh=sh, d=d, L=L):
            t = (c - sh).dot(d)
            e = smooth(L * .5 - .045, L * .5 + .045, t)
            ch = (1 - smooth(-.03, .045, t)) * .55
            return {"chest": ch, "upper_arm." + S: (1 - e) * (1 - ch), "forearm." + S: e}

        r.bind(sleeve, arm_w)
        rot = Vector((0, 0, 1)).rotation_difference(d).to_euler()
        if fur:
            c = displace(torus(ar * .92, .022, segs=14, sides=8, mat=fur), .009, 18)
            r.bind(place(c, wr - d * .012, rot), "forearm." + S)
        hs = P["thigh"] * .84
        m = ball(hs, (0, 0, 0), mitten, (.86, 1.0, 1.28), 16, 12)
        r.bind(place(m, wr + d * hs * 1.05, rot), "hand." + S)
        tb = ball(hs * .42, (0, 0, 0), mitten, (.9, .9, 1.6), 10, 8)
        r.bind(place(tb, wr + d * hs * .8 + Vector((0, -hs * .95, 0)), (.5, 0, 0)), "hand." + S)

    # Head --------------------------------------------------------------------
    H = lambda x, y, z: Vector((x * hr, y * hr, kz + z * hr))
    hd = "head"
    r.bind(cyl(hr * .36, hr * .34, .12, (0, .01, nz - .05), skin, segs=14), hd)
    head = ball(hr, (0, 0, 0), skin, (1, .96, 1.02), 32, 22)
    for v in head.data.vertices:  # chin, cheeks and a flatter face plane
        x, y, z = v.co / hr
        if z < 0:
            v.co.x *= 1 - .16 * z * z
            v.co.y *= 1 - .05 * z * z
        front = clamp01(-y)
        v.co.y += front * front * .05 * hr
        ck = math.exp(-((abs(x) - .52) ** 2 + (z + .30) ** 2) * 9) * front
        v.co += Vector((x, y, z)) * hr * ck * .10
        sock = math.exp(-((abs(x) - .36) ** 2 + (z - .06) ** 2) * 22) * front
        v.co.y += sock * .05 * hr
    weld_normals(head)
    r.bind(place(head, (0, 0, kz)), hd)
    for s in (-1, 1):
        ex = .345
        e = ball(hr * .135, H(s * ex, -.865, .05), eye, (.82, .50, 1.22), 16, 12)
        r.bind(e, "eyes")
        r.bind(ball(hr * .038, H(s * ex + .045, -.945, .13), "bulb_ffffff", segs=8, rings=6), "eyes")
        r.bind(ball(hr * .018, H(s * ex - .035, -.938, -.01), "bulb_ffffff", segs=6, rings=4), "eyes")
        if lashes:
            r.bind(tube([H(s * (ex - .12), -.905, .185), H(s * (ex - .06), -.915, .225), H(s * (ex + .05), -.90, .232), H(s * (ex + .13), -.855, .185), H(s * (ex + .20), -.80, .165)],
                        [hr * .006, hr * .018, hr * .022, hr * .018, hr * .005], "gloss_2a1a14", 6), "eyes")
        bc = brows or hair
        bz = .40
        thick = .05 if beard else .034
        r.bind(tube([H(s * .2, -.90, bz - .01), H(s * .35, -.88, bz + .045), H(s * .52, -.80, bz - .02)], [hr * thick, hr * thick * 1.15, hr * thick * .5], bc, 7), hd)
        ck = ball(hr * .17, (0, 0, 0), "blush", (1, .16, .72), 14, 8)
        r.bind(place(ck, H(s * .545, -.835, -.27), (.25, 0, s * .60)), hd)
        ear = ball(hr * .19, (0, 0, 0), skin, (.42, .7, 1), 12, 8)
        r.bind(place(ear, H(s * .97, .05, .0), (0, 0, s * .3)), hd)
    r.bind(ball(hr * .105 * nose, H(0, -.985, -.13), skin.replace("skin_", "skin_") if nose < 1.2 else "skin_e39a86", (1, .95, .85), 14, 10), hd)
    r.bind(tube([H(-.17, -.90, -.44), H(-.08, -.925, -.495), H(0, -.93, -.51), H(.08, -.925, -.495), H(.17, -.90, -.44)],
                [hr * .010, hr * .022, hr * .025, hr * .022, hr * .010], "gloss_6e2b26", 6), "mouth")
    if glasses:
        for s in (-1, 1):
            r.bind(torus(hr * .23, hr * .022, H(s * .345, -1.02, .04), "gloss_d8b04a", (math.pi / 2, 0, 0), 22, 6), hd)
            r.bind(tube([H(s * .57, -1.0, .06), H(s * .9, -.5, .08), H(s * 1.0, .0, .07)], hr * .016, "gloss_d8b04a", 5), hd)
        r.bind(tube([H(-.12, -1.03, .06), H(0, -1.05, .10), H(.12, -1.03, .06)], hr * .018, "gloss_d8b04a", 5), hd)

    # Hair --------------------------------------------------------------------
    def tuft(p, d, l, w, mat=hair, bone=hd, curl=.25):
        d = d.normalized()
        pts = [p + d * l * t + Vector((0, 0, -curl * l * t * t)) for t in (0, .3, .65, 1)]
        return r.bind(tube(pts, [w * .8, w, w * .72, w * .12], mat, 7), bone)

    if hair_style != "none":
        cap = ball(hr * 1.055, (0, 0, 0), hair, (1, 1, 1), 28, 18)
        for v in cap.data.vertices:  # keep the face clear
            x, y, z = v.co / hr
            if y < 0.12 and z < .52 + .25 * x * x:
                k = smooth(.12, -.25, y)
                v.co *= 1 - .22 * k
            v.co += v.normal * .02 * hr * math.sin(x * 22 + z * 6)
        r.bind(place(cap, H(0, .05, .06)), hd)
        for i in range(7):  # fringe
            a = -.75 + i * .25
            tuft(H(a * .9, -.70 + abs(a) * .25, .74 - abs(a) * .2), Vector((a * .5 + .25, -.45, -.65)), hr * .42, hr * .13)
        for s in (-1, 1):
            for k in range(3):
                tuft(H(s * .93, -.25 + k * .28, .35), Vector((s * .10, -.12, -1)), hr * (.75 if hair_style == "short" else 1.05), hr * .15)
    if hair_style == "braids":
        for s in (-1, 1):
            p = H(s * .88, .02, -.45)
            for k in range(11):  # plaited: beads alternate sides and overlap
                q = p + Vector((s * (.004 * k + .010 * (-1) ** k), -.0165 * k, -.027 * k))
                w = min(1.0, .15 + k * .14)
                bd = ball(hr * (.175 - k * .005), (0, 0, 0), hair, (1, .85, 1.15), 10, 8)
                r.bind(place(bd, q, (0, s * (-1) ** k * .5, 0)), lambda c, w=w: {"head": 1 - w, "chest": w})
            q = p + Vector((s * .046, -.18, -.302))
            r.bind(torus(hr * .1, hr * .045, q, hat_col, segs=10, sides=6), "chest")
            tb = lathe([(0, .02), (hr * .11, -.02), (hr * .08, -.06), (0, -.085)], hair, 8, q)
            r.bind(tb, "chest")
    if hair_style == "bun":
        r.bind(ball(hr * .42, H(0, 1.0, .35), hair, segs=16, rings=10), hd)
    if beard:
        n = {"full": 1.0, "long": 1.55, "moustache": 0}[beard]
        if n:
            for ring_i, (yy, zz, ln) in enumerate([(-.62, -.42, .75), (-.80, -.55, .8), (-.55, -.74, .85)]):
                for i in range(9):
                    a = -1.2 + i * .3
                    p = H(math.sin(a) * .86, -math.cos(a) * .55 + yy * .42, zz + abs(a) * .28)
                    tuft(p, Vector((math.sin(a) * .35, -.36, -1)), hr * ln * n * (1 - abs(a) * .28), hr * .21, hair, hd, -.05)
        for s in (-1, 1):
            r.bind(tube([H(0, -1.0, -.30), H(s * .2, -1.03, -.33), H(s * .42, -.93, -.44), H(s * .56, -.80, -.42)],
                        [hr * .07, hr * .12, hr * .08, hr * .01], hair, 8), hd)

    # Hats ----------------------------------------------------------------------
    if hat == "beanie":
        b = lathe([*[(1.15 * hr * math.cos(a), .34 * hr + 1.10 * hr * math.sin(a)) for a in [math.pi / 2 * i / 12 for i in range(12)]], (0, 1.44 * hr)], hat_col, 36, sharp=80)
        r.bind(place(b, (0, .02, kz), (-.13, 0, 0)), hd)
        t = torus(1.10 * hr, .135 * hr, (0, 0, .38 * hr), mitten, segs=28, sides=8)
        r.bind(place(t, (0, .02, kz), (-.13, 0, 0)), hd)
        r.bind(displace(ball(hr * .33, H(0, .30, 1.55), fur or mitten, segs=18, rings=12), .025, 14), hd)
    elif hat == "flaps":  # ushanka
        b = lathe([(1.12 * hr, .35 * hr), (1.12 * hr, .85 * hr), (.98 * hr, 1.15 * hr), (.5 * hr, 1.3 * hr), (0, 1.32 * hr)], hat_col, 24, sharp=80)
        r.bind(place(b, (0, .015, kz), (-.08, 0, 0)), hd)
        band = displace(torus(1.08 * hr, .16 * hr, (0, 0, .5 * hr), fur or "fur_8a6a4c", segs=28, sides=8), .014, 14)
        r.bind(place(band, (0, .015, kz), (-.08, 0, 0)), hd)
        for s in (-1, 1):
            f = displace(ball(hr * .42, (0, 0, 0), fur or "fur_8a6a4c", (.36, .8, 1.25), 14, 10), .012, 14)
            r.bind(place(f, H(s * 1.06, .08, -.05)), hd)
    elif hat == "cap":  # the lamplighter's peaked cap
        b = lathe([(1.08 * hr, .42 * hr), (1.10 * hr, .62 * hr), (1.30 * hr, .92 * hr), (1.18 * hr, 1.08 * hr), (.6 * hr, 1.18 * hr), (0, 1.2 * hr)], hat_col, 26, sharp=80)
        r.bind(place(b, (0, .01, kz), (-.05, 0, 0)), hd)
        r.bind(place(torus(1.09 * hr, .05 * hr, (0, 0, .5 * hr), "gloss_d8b04a", segs=28, sides=6), (0, .01, kz), (-.05, 0, 0)), hd)
        pk = ball(hr * .8, (0, 0, 0), "gloss_1c1512", (1, .62, .09), 20, 8)
        r.bind(place(pk, H(0, -.88, .46), (.28, 0, 0)), hd)
        r.bind(ball(hr * .13, H(0, -1.12, .72), "gloss_d8b04a", (1, .5, 1.2), 10, 8), hd)
    elif hat == "top":  # toymaker's tall felt hat
        b = lathe([(0, .42 * hr), (1.55 * hr, .42 * hr), (1.58 * hr, .46 * hr), (1.05 * hr, .52 * hr), (.98 * hr, 1.0 * hr), (1.08 * hr, 1.62 * hr), (0, 1.66 * hr)], hat_col, 28, sharp=45)
        r.bind(place(b, (0, .015, kz), (-.06, .05, 0)), hd)
        r.bind(place(torus(1.03 * hr, .07 * hr, (0, 0, .62 * hr), "cloth_b3202a", segs=28, sides=6), (0, .015, kz), (-.06, .05, 0)), hd)
        r.bind(tube([H(1.0, 0, .75), H(1.2, .1, 1.3), H(1.12, .25, 1.75)], [.004, .022, .004], "cloth_efe6d0", 6), hd)
    elif hat == "kerchief":
        b = ball(hr * 1.17, (0, 0, 0), hat_col, (1, 1.02, 1.04), 28, 18)
        for v in b.data.vertices:
            x, y, z = v.co / hr
            if y < 0 and z < .66 + .1 * x * x:
                v.co *= 1 - .32 * smooth(0, -.35, y)
        r.bind(place(b, H(0, .06, .03)), hd)
        for s in (-1, 1):
            k = lathe([(0, 0), (.035, .03), (.045, .08), (0, .10)], hat_col, 8, (0, 0, 0), (0, math.pi * .72 * s, 0))
            r.bind(place(k, H(0, -.62, -.98)), hd)

    # Scarf / shawl ---------------------------------------------------------------
    if scarf:
        for k, (rad, th, z, tilt) in enumerate([(.62, .20, .035, .10), (.58, .18, .085, -.12)]):
            t = torus(rad * hr, th * hr, (0, 0, 0), scarf, (tilt, 0, 0), 26, 10)
            for v in t.data.vertices:
                v.co.y *= .92
            r.bind(place(t, (0, 0, nz + z - .02)), "chest")
        # Tails: in front for most people, streaming behind for Wren
        back = 1 if scarf_tail else -1
        base = Vector((hr * .35, back * hr * .62, nz + .02))
        segs = 9
        ln = .50 if scarf_tail else .30
        if scarf_tail:
            prev = "chest"
            for i in range(3):
                h = base + Vector((0, .02 + .02 * i, -ln * i / 3))
                r.bone(f"scarf.{i}", h, base + Vector((0, .04 + .02 * i, -ln * (i + 1) / 3)), prev)
                prev = f"scarf.{i}"
        vs, fs = [], []
        for i in range(segs + 1):
            t = i / segs
            for y in (-.011, .011):
                for x in (-1, 1):
                    vs.append(base + Vector((x * hr * (.20 + .06 * t), y + back * (.055 * math.sin(t * 2.0) + (.05 if not scarf_tail else .06) * t), -ln * t)))
        for i in range(segs):
            q = i * 4
            fs += [(q, q + 1, q + 5, q + 4), (q + 3, q + 2, q + 6, q + 7), (q + 1, q + 3, q + 7, q + 5), (q + 2, q, q + 4, q + 6)]
        q = segs * 4
        fs += [(0, 2, 3, 1), (q, q + 1, q + 3, q + 2)]
        tail = from_data(vs, fs, scarf)
        soften(tail, 60)

        def tail_w(c):
            if not scarf_tail:
                return {"chest": 1}
            t = clamp01((base.z - c.z) / ln) * 3
            w = {}
            for i in range(3):
                w[f"scarf.{i}"] = max(0, 1 - abs(t - (i + .5)))
            w["chest"] = max(0, .5 - t)
            return w
        r.bind(tail, tail_w)
        for k in range(5):  # fringe
            x = (k / 4 - .5) * hr * .46
            p = base + Vector((x, back * .11, -ln))
            r.bind(tube([p, p + Vector((0, 0, -.045))], [.007, .005], scarf, 5), "scarf.2" if scarf_tail else "chest")
    if shawl:
        sp = [(sw * 1.42, cz + (nz - cz) * .02), (sw * 1.45, cz + (nz - cz) * .06), (sw * 1.32, cz + (nz - cz) * .5), (sw * .95, nz - .01), (hr * .55, nz + .035), (hr * .42, nz + .03)]
        t = lathe(sp, shawl, 28, squash=.84, sharp=80, wave=lambda a, t: 1 + .05 * math.sin(a * 7) * (1 - t))
        r.bind(t, lambda c: {"chest": 1 - .35 * smooth(sw * .7, sw * 1.3, abs(c.x)), "upper_arm.L": .35 * smooth(sw * .7, sw * 1.3, c.x), "upper_arm.R": .35 * smooth(sw * .7, sw * 1.3, -c.x)})
        r.bind(ball(.022, (0, -sw * 1.10, nz - .055), "gloss_d8b04a", (1, .5, 1), 10, 8), "chest")

    r.build()
    r.stoop = stoop
    r.scale = hz / ADULT["hip"]
    r.tail = scarf_tail
    return r


def animate(r):
    """Shared motion library. Angles in radians; negative X swings a limb forward (towards -Y)."""
    k, stoop = r.scale, r.stoop
    s, c = math.sin, math.cos

    def base(breathe=0.0, lean=0.0):
        # Arms come in from the A-pose to hang naturally; +Y rotation lowers the left arm.
        p = {
            "hips": (0, 0, 0, (0, 0, 0)), "spine": (-(lean + stoop) * .5 * -1, 0, 0), "chest": ((lean + stoop) * .5 + breathe, 0, 0),
            "head": (-(lean + stoop) * .7 - breathe * .6, 0, 0),
            "upper_arm.L": (0, .32, 0), "upper_arm.R": (0, -.32, 0), "forearm.L": (-.28, 0, 0), "forearm.R": (-.28, 0, 0),
        }
        return p

    def scarf(p, sway, amp, phase):
        if r.tail:
            for i in range(3):
                p[f"scarf.{i}"] = (sway + amp * s(phase - i * 1.1), 0, amp * .5 * s(phase * 1 - i))

    def idle(t):
        a = t * TAU
        p = base(.018 * s(a), .02)
        p["hips"] = (0, .012 * s(a), 0, (.006 * s(a), 0, -.006 * k * (1 + s(a))))
        p["head"] = (p["head"][0] + .02 * s(a + 1), .0, .09 * s(a) * c(a * .5) if False else .05 * s(a))
        p["thigh.L"], p["thigh.R"] = (-.02, -.05, 0), (-.02, .05, 0)
        scarf(p, -.03, .05, a)
        return p

    def gait(stride, bounce, lean, arm, elbow, knee_lift, lift):
        def f(t):
            a = t * TAU
            p = base(0, lean)
            p["hips"] = (0, .035 * s(a), .10 * stride * s(a), (.012 * s(a), 0, k * (bounce * abs(c(a)) - bounce * .8 - .012)))
            p["chest"] = (p["chest"][0], -.03 * s(a), -.17 * stride * s(a))
            p["head"] = (p["head"][0] + .02 * c(2 * a), 0, .07 * stride * s(a))
            for S, ph in (("L", 0), ("R", math.pi)):
                w = a + ph
                p["thigh." + S] = (-stride * s(w) - lift * max(0, c(w)), 0, 0)
                p["shin." + S] = (knee_lift * max(0, c(w)) ** 1.3 + .10 * (1 + s(w - .6)), 0, 0)
                p["foot." + S] = (-.32 * stride * s(w) * -.9 - .22 * max(0, s(w)) + .30 * max(0, -s(w + .5)), 0, 0)
                q = 1 if S == "L" else -1
                p["upper_arm." + S] = (arm * s(w), .28 * q, 0)
                p["forearm." + S] = (-elbow - .25 * arm * (1 - s(w)), 0, 0)
            scarf(p, .55 + lean * 2.2, .16, a * 2)
            return p
        return f

    # The lantern arm: laid over the other clips on the right arm only.
    HOLD = {"upper_arm.R": (-.62, -.16, .10), "forearm.R": (-1.02, 0, -.10), "hand.R": (.1, 0, 0)}

    def hold(t):
        return {**base(.0, .02), **HOLD}

    def lift(t):
        e = smooth(0, .3, t) * (1 - smooth(.72, 1, t))
        p = {**base(0, .02), **HOLD}
        mix = lambda a, b: tuple(x + (y - x) * e for x, y in zip(a, b))
        p["upper_arm.R"] = mix(HOLD["upper_arm.R"], (-2.25, -.12, .05))
        p["forearm.R"] = mix(HOLD["forearm.R"], (-.38, 0, 0))
        p["hand.R"] = mix(HOLD["hand.R"], (.35, 0, 0))
        p["chest"] = (p["chest"][0] - .10 * e, 0, .16 * e)
        p["head"] = (p["head"][0] - .20 * e, 0, 0)
        return p

    def talk(t):
        a = t * TAU
        p = idle(t)
        g1, g2 = max(0, s(a * 2)), max(0, s(a * 3 + 1.7))
        p["upper_arm.R"] = (-.35 - .45 * g1, -.22, .1)
        p["forearm.R"] = (-.95 - .45 * g1, 0, -.25)
        p["upper_arm.L"] = (-.28 - .38 * g2, .22, -.1)
        p["forearm.L"] = (-.85 - .4 * g2, 0, .25)
        p["head"] = (p["head"][0] + .06 * s(a * 3), .04 * s(a * 2), .10 * s(a))
        p["chest"] = (p["chest"][0], 0, .06 * s(a))
        return p

    def sit(t):
        a = t * TAU
        p = base(.02 * s(a), .04)
        p["hips"] = (0, 0, 0, (0, 0, SEAT - r.bones["hips"][0].z))
        for S, q in (("L", 1), ("R", -1)):
            p["thigh." + S] = (-1.45, 0, .10 * q)
            p["shin." + S] = (1.40, 0, 0)
            p["upper_arm." + S] = (-.55 - .05 * s(a + q), .20 * q, 0)
            p["forearm." + S] = (-.85, 0, .28 * -q)
        p["head"] = (p["head"][0] + .04 * s(a * 2), 0, .22 * s(a))
        scarf(p, -.03, .04, a)
        return p

    def cheer(t):
        a = t * TAU
        p = base(0, -.05)
        b = abs(s(a * 2))
        p["hips"] = (0, 0, .06 * s(a * 2), (0, 0, .05 * k * b - .01))
        for S, q in (("L", 1), ("R", -1)):
            p["upper_arm." + S] = (-2.5 - .2 * s(a * 4 + q), .35 * q, 0)
            p["forearm." + S] = (-.3 - .25 * b, 0, 0)
            p["shin." + S] = (.18 * (1 - b), 0, 0)
            p["thigh." + S] = (-.09 * (1 - b), 0, 0)
        p["head"] = (-.22, .05 * s(a * 2), 0)
        scarf(p, .2, .15, a * 2)
        return p

    def shiver(t):
        a = t * TAU
        j = .018 * s(a * 14)
        p = base(.02 * s(a), .16)
        p["chest"] = (p["chest"][0], 0, j)
        p["head"] = (p["head"][0] + .12, j, -j)
        for S, q in (("L", 1), ("R", -1)):
            p["upper_arm." + S] = (-.62 + j, .30 * q, 0)
            p["forearm." + S] = (-1.75, 0, .78 * -q)
        scarf(p, .3, .1, a * 2)
        return p

    SEAT = .50
    r.action("idle", 3.4, idle, 4)
    r.action("walk", .96, gait(.50, .030, .05, .40, .22, .62, .10))
    r.action("run", .62, gait(.86, .060, .20, .85, .95, 1.25, .34), 1)
    r.action("hold", .1, hold)
    r.action("lift", 1.5, lift)
    r.action("talk", 4.0, talk, 3)
    r.action("sit", 4.0, sit, 4)
    r.action("cheer", 1.6, cheer)
    r.action("shiver", 2.0, shiver, 1)


CAST = {
    "wren": dict(P=CHILD, coat="cloth_b5342c", coat_len=.50, trousers="cloth_39425c", scarf="knit_e0a93a", scarf_tail=True, hat="beanie", hat_col="knit_2f6157",
                 hair="fur_7a4224", hair_style="braids", mitten="knit_efe4cc", lashes=True),
    "anselm": dict(P=ADULT, coat="cloth_2f4a63", coat_len=.78, trousers="cloth_3a3a40", hat="cap", hat_col="cloth_24384c", hair="fur_dcdcd8", beard="long",
                   scarf="knit_8c2f2a", mitten="knit_6b5a48", nose=1.45, stoop=.16),
    "marta": dict(P={**ADULT, "girth": .235, "hip": .74, "waist": .87, "chest": 1.09, "neck": 1.31, "head": 1.50}, coat="cloth_7a4a6a", coat_len=.86, apron="cloth_efe6d0",
                  hat="kerchief", hat_col="cloth_c9503c", hair="fur_8a5a3a", shawl="knit_d9a441", mitten="knit_c9503c", lashes=True, belt=None, nose=1.1),
    "osric": dict(P={**ADULT, "girth": .172, "hip": .86, "waist": .98, "chest": 1.24, "neck": 1.48, "head": 1.68}, coat="cloth_3f6b4a", coat_len=.42, trousers="cloth_6a4a32",
                  hat="top", hat_col="cloth_4a3428", hair="fur_c9c4ba", beard="moustache", glasses=True, scarf="knit_c98a3a", mitten="knit_7a3b2a", nose=1.55),
    "bram": dict(P={**ADULT, "girth": .24, "shoulder": .215, "thigh": .085}, coat="cloth_3a4148", coat_len=.55, trousers="cloth_2b3440", hat="flaps", hat_col="cloth_7a5a3a",
                 hair="fur_8c8a86", beard="full", scarf="knit_3d6f86", mitten="knit_d8c8a0", fur="fur_a58a68", nose=1.4),
    "pip": dict(P={**CHILD, "hip": .40, "waist": .48, "chest": .64, "neck": .78, "head": .955, "arm": .32}, coat="cloth_3d6f9a", coat_len=.45, trousers="cloth_7a4a32", hat="flaps",
                hat_col="cloth_b3202a", hair="fur_d9a75a", scarf="knit_efe4cc", mitten="knit_b3202a"),
    "ines": dict(P={**ADULT, "girth": .18, "shoulder": .165}, coat="cloth_2f6157", coat_len=.88, hat="beanie", hat_col="knit_8c2f4a", hair="fur_2a1c18", hair_style="braids",
                 skin="skin_b98062", mitten="knit_8c2f4a", scarf="knit_d8b04a", lashes=True),
    "tomas": dict(P={**ADULT, "girth": .205}, coat="cloth_8a5a2c", coat_len=.5, hat="beanie", hat_col="knit_3d5f86", hair="fur_3a2a20", skin="skin_d9a07c", scarf="knit_b3202a", mitten="knit_3d5f86",
                  nose=1.2),
}


def reindeer():
    r = Rig("juniper")
    B, V = "furpaint", Vector
    r.bone("root", (0, 0, 0), (0, 0, .1))
    r.bone("body", (0, .35, .92), (0, -.35, .95), "root")
    r.bone("neck", (0, -.42, 1.0), (0, -.72, 1.36), "body")
    r.bone("head", (0, -.72, 1.36), (0, -1.08, 1.30), "neck")
    r.bone("tail", (0, .62, 1.0), (0, .74, .92), "body")
    legs = {}
    for S, s in (("L", 1), ("R", -1)):
        for F, y in (("f", -.36), ("b", .42)):
            n = F + S
            x = s * .15
            hip, knee, hoof = V((x, y, .80)), V((x, y + (.02 if F == "f" else .06), .44)), V((x, y + (0 if F == "f" else .03), .06))
            r.bone("up." + n, hip, knee, "body")
            r.bone("lo." + n, knee, hoof, "up." + n)
            legs[n] = (hip, knee, hoof)
    # Block in the form, then fuse it into one skin with a voxel remesh.
    form = [
        tube([(0, .66, .98), (0, .50, .98), (0, .2, .93), (0, -.15, .92), (0, -.40, .97), (0, -.56, 1.03)], [.08, .235, .25, .26, .245, .12], B, 20),
        tube([(0, -.38, .98), (0, -.55, 1.13), (0, -.68, 1.30), (0, -.76, 1.40)], [.21, .155, .118, .115], B, 16),
        tube([(0, -.66, 1.42), (0, -.78, 1.415), (0, -.92, 1.35), (0, -1.04, 1.295), (0, -1.10, 1.28)], [.07, .125, .095, .078, .05], B, 16),
        tube([(0, .60, 1.04), (0, .70, 1.02), (0, .76, .92)], [.05, .055, .02], B, 10),
    ]
    for n, (hip, knee, hoof) in legs.items():
        up = V((hip.x * .85, hip.y, hip.z + .12))
        form.append(tube([up, hip, (hip + knee) / 2, knee, (knee + hoof) / 2, hoof + V((0, 0, .03)), hoof + V((0, 0, -.04))], [.13, .115, .078, .056, .042, .046, .046], B, 12))
    for s in (-1, 1):
        ear = ball(.09, (0, 0, 0), B, (.38, .22, 1), 12, 8)
        form.append(place(ear, (s * .15, -.70, 1.50), (.2, s * 1.05, 0)))
    skin = join(form, "skin")
    skin.data.materials.clear()
    skin.data.materials.append(material(B))
    modify(skin, "REMESH", mode="VOXEL", voxel_size=.022)
    modify(skin, "SMOOTH", factor=.6, iterations=9)
    modify(skin, "DECIMATE", ratio=.3)
    # Two-tone coat painted into vertex colours: pale ruff, belly, rump and muzzle.
    skin.data.materials.clear()
    skin.data.materials.append(material("furpaint"))
    paint = skin.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    dark, pale = V((.23, .115, .055)), V((.72, .55, .37))
    for v in skin.data.vertices:
        c = v.co
        ruff = smooth(.30, .12, (V((c.x * .8, c.y, c.z)) - V((0, -.60, 1.03))).length)
        belly = smooth(.80, .70, c.z) * smooth(.60, .66, c.z) * smooth(.20, .10, abs(c.x))
        muzzle = smooth(-.95, -1.03, c.y)
        rump = smooth(.24, .10, (c - V((0, .72, .96))).length)
        socks = smooth(.30, .20, c.z) * .55
        k = max(ruff, belly, muzzle, rump, socks)
        k = clamp01(k + noise.noise(c * 14) * .22 * (1 if .02 < k < .98 else 0))
        col = dark.lerp(pale, k) * (1 + .18 * noise.noise(c * 7))
        paint.data[v.index].color = (*col, 1)
    skin.data.color_attributes.active_color = paint
    for p in skin.data.polygons:
        p.use_smooth = True
    box_uv(skin)

    def seg_dist(c, a, b):
        ab = b - a
        t = clamp01((c - a).dot(ab) / ab.length_squared)
        return (c - a - ab * t).length

    def weights(c):
        if c.z < .82:
            n = min(legs, key=lambda k: (V((legs[k][0].x, legs[k][0].y)) - V((c.x, c.y))).length)
            kn = legs[n][1].z
            up = smooth(kn - .05, kn + .05, c.z)
            bd = smooth(.62, .84, c.z)
            if abs(c.x) < .05:
                return {"body": 1}
            return {"lo." + n: (1 - up), "up." + n: up * (1 - bd), "body": up * bd + 1e-4}
        d = {"body": seg_dist(c, V((0, .5, .95)), V((0, -.35, .97))) - .22, "neck": seg_dist(c, V((0, -.52, 1.1)), V((0, -.68, 1.30))) - .12,
             "head": seg_dist(c, V((0, -.76, 1.42)), V((0, -1.08, 1.29))) - .1, "tail": seg_dist(c, V((0, .66, 1.02)), V((0, .76, .92))) - .03}
        m = min(d.values())
        return {b: math.exp(-(x - m) * 26) for b, x in d.items()}

    r.bind(skin, weights)
    for n, (_, _, hoof) in legs.items():
        r.bind(lathe([(0, 0), (.055, 0), (.05, .05), (.038, .085), (0, .09)], "gloss_1f1814", 12, (hoof.x, hoof.y - .01, 0)), "lo." + n)
    for s in (-1, 1):
        r.bind(ball(.030, (s * .108, -.845, 1.425), "gloss_16110f", (.6, 1, 1.15), 12, 8), "head")
        r.bind(ball(.008, (s * .125, -.862, 1.44), "bulb_ffffff", segs=6, rings=4), "head")
        A = "bark_9a7a5c"
        beam = [V((s * .06, -.70, 1.50)), V((s * .15, -.58, 1.68)), V((s * .30, -.48, 1.88)), V((s * .37, -.52, 2.08)), V((s * .33, -.64, 2.24))]
        r.bind(tube(beam, [.03, .026, .023, .018, .006], A, 8), "head")
        for i, d, l in ((0, V((.1 * s, -1, .55)), .26), (1, V((.5 * s, .5, .8)), .20), (2, V((.9 * s, .15, .7)), .24), (3, V((.7 * s, .3, .9)), .22), (3, V((-.3 * s, -.3, 1)), .2)):
            p = beam[i]
            d.normalize()
            r.bind(tube([p, p + d * l * .5 + V((0, 0, .02)), p + d * l + V((0, 0, .05))], [.019, .015, .004], A, 6), "head")
    r.bind(ball(.043, (0, -1.112, 1.315), "gloss_3a1f1c", (1, .7, .8), 12, 8), "head")
    # Harness
    red = "cloth_b3202a"
    def strap(R, y, z, tilt, sx=1.0, bone="body", th=.02):
        t = torus(R, th, (0, 0, 0), red, segs=30, sides=6)
        for v in t.data.vertices:
            v.co.x *= sx
            v.co.z *= 1.8
        r.bind(place(t, (0, y, z), (math.pi / 2 + tilt, 0, 0)), bone)
    strap(.258, -.10, .925, 0)
    strap(.232, -.47, 1.045, -.62, .93)
    strap(.104, -.93, 1.345, -.45, 1.02, "head", .012)
    M = Matrix.Translation((0, -.47, 1.045)) @ Euler((math.pi / 2 - .62, 0, 0)).to_matrix().to_4x4()
    for i in range(9):
        a = -math.pi / 2 + (i / 8 - .5) * 2.5
        r.bind(ball(.030, M @ V((math.cos(a) * .262 * .93, math.sin(a) * .262, .012)), "gloss_d8b04a", segs=10, rings=7), "body")
    vs, fs, nx, ny = [], [], 16, 6
    for layer in (0, 1):
        for j in range(ny + 1):
            for i in range(nx + 1):
                a = math.pi / 2 + (i / nx - .5) * 2.7
                rad = .272 + layer * .016
                vs.append((math.cos(a) * rad * (1 + .04 * layer * (i in (0, nx))), .02 + .42 * j / ny, .93 + math.sin(a) * rad))
    q0 = (nx + 1) * (ny + 1)
    for j in range(ny):
        for i in range(nx):
            q = j * (nx + 1) + i
            fs += [(q, q + 1, q + nx + 2, q + nx + 1), (q0 + q, q0 + q + nx + 1, q0 + q + nx + 2, q0 + q + 1)]
    bl = from_data(vs, fs, "knit_2f5d50")
    r.bind(bl, "body")
    r.build()

    def idle(t):
        a = t * TAU
        return {"body": (.008 * math.sin(a), 0, 0), "neck": (.07 * math.sin(a), 0, .05 * math.sin(a)), "head": (.06 * math.sin(a + .8), 0, .16 * math.sin(a)),
                "tail": (0, 0, .25 * math.sin(a * 6) * max(0, math.sin(a)))}

    def gait(st, kn, bob):
        def f(t):
            a = t * TAU
            p = {"body": (.02 * math.sin(2 * a), .02 * math.sin(a), 0, (0, 0, bob * math.sin(2 * a))), "neck": (.07 * math.sin(2 * a), 0, 0),
                 "head": (-.05 * math.sin(2 * a), 0, 0), "tail": (.2, 0, .1 * math.sin(a))}
            for n, ph in (("fL", 0), ("bR", .25), ("fR", math.pi), ("bL", math.pi + .25)):
                w = a + ph
                lift = max(0, math.cos(w))
                p["up." + n] = (-st * math.sin(w) - .15 * lift, 0, 0)
                p["lo." + n] = ((1 if n[0] == "f" else .75) * kn * lift, 0, 0)
            return p
        return f

    def graze(t):
        a = t * TAU
        return {"neck": (.85 + .04 * math.sin(a * 2), 0, .1 * math.sin(a)), "head": (.25 + .06 * math.sin(a * 5), 0, 0), "tail": (0, 0, .2 * math.sin(a * 4))}

    r.action("idle", 4.0, idle, 4)
    r.action("walk", 1.05, gait(.40, .75, .012))
    r.action("run", .60, gait(.72, 1.15, .035), 1)
    r.action("graze", 4.0, graze, 4)
    r.export()


def hush():
    """The Hush: a stooping shawl of snow and night. Its shader dissolves the hem."""
    reset(200)
    robe = lathe([(1.55, 0), (1.28, .35), (1.0, 1.0), (.80, 1.8), (.70, 2.5), (.78, 2.95), (.62, 3.25), (.34, 3.42), (.2, 3.5)], "hush", 64, sharp=180,
                 wave=lambda a, t: 1 + (.10 * math.sin(a * 9) + .05 * math.sin(a * 17 + 1)) * (1 - t) ** .7)
    for v in robe.data.vertices:
        v.co.y -= .10 * (v.co.z / 3.5) ** 3
    hood = ball(.52, (0, 0, 0), "hush", (.92, 1.02, 1.12), 40, 28)
    for v in hood.data.vertices:
        x, y, z = v.co
        d = math.hypot(x / .34, (z + .02) / .42)
        if y < 0 and d < 1:
            v.co.y = -.40 + (1 - d * d) ** .5 * .22
        if z > .3:
            v.co.y += (z - .3) * .7
    place(hood, (0, -.22, 3.66))
    for s in (-1, 1):
        ball(.052, (s * .135, -.50, 3.70), "husheye", (1, .5, .8), 14, 10)
        pts = [(s * .62, -.05, 3.02), (s * .92, -.25, 2.45), (s * .86, -.62, 1.95), (s * .72, -.92, 1.75)]
        tube(pts, [.20, .17, .15, .20], "hush", 20, caps=False)
        for k in range(4):
            f = V3 = Vector((s * (.72 - .05 + k * .035), -.95, 1.72))
            tube([f, f + Vector((s * .01, -.16, -.05)), f + Vector((0, -.27, -.17 - .02 * k))], [.03, .024, .008], "hush", 7)
    # The shawl: two ragged layers over the shoulders. Elin's, if you look closely.
    for r0, z0, k in ((1.12, 2.02, 9), (.98, 2.42, 7)):
        sh = lathe([(r0, z0), (r0 * .97, z0 + .12), (r0 * .86, z0 + .5), (r0 * .66, z0 + .9), (.40, 3.42), (.30, 3.5)], "hush", 72, sharp=180, squash=.92,
                   wave=lambda a, t, k=k: 1 + .05 * math.sin(a * k) * (1 - t))
        for v in sh.data.vertices:
            low = clamp01((z0 + .5 - v.co.z) / .5)
            a = math.atan2(v.co.y, v.co.x)
            v.co.z -= low * (.16 * abs(math.sin(a * 13)) + .10 * math.sin(a * 5 + k))
            v.co.y -= .10 * (v.co.z / 3.5) ** 3 + .05
    export("hush", "characters")
    reset(201)
    w = lathe([(0, -.75), (.05, -.6), (.13, -.35), (.23, -.05), (.24, .12), (.17, .27), (0, .34)], "hush", 26, sharp=180, wave=lambda a, t: 1 + .10 * math.sin(a * 5) * (1 - t))
    for v in w.data.vertices:
        if v.co.z < 0:
            v.co.y += v.co.z ** 2 * .5
    for s in (-1, 1):
        ball(.028, (s * .075, -.215, .12), "husheye", (1, .5, 1.3), 10, 8)
    export("wisp", "characters")


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [*CAST, "juniper", "hush"]
    for n in names:
        reset(sum(map(ord, n)))
        if n == "juniper":
            reindeer()
        elif n == "hush":
            hush()
        else:
            r = person(n, **CAST[n])
            animate(r)
            r.export()


if __name__ == "__main__":
    main()
