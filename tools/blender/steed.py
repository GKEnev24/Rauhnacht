"""The horse, from its bones outwards: muscles, tendons and hide as one smooth volume over a real skeleton, with mane, tail and harness.

blender -b -P tools/blender/steed.py -- [folder] [look]     writes game/assets/animals/steed.glb; look: pictures of it as well
y is forward, z up, +x its right side, metres; turned round at the very end so that it looks along +z in the engine.
Skinning moves the points before a shader sees them, so each carries where it lay at rest: UV = (y, z), UV2 = (x, along a hair).
Vertex colours: hide: red bare skin, green lower leg, blue hoof, alpha shade. hair: red how loosely it hangs. harness: red what it is made of.
"""
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
import openvdb
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
import skel

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
LOOK = "look" in ARGS
ARGS = [a for a in ARGS if a != "look"]
OUT = Path(ARGS[0]) if ARGS else skel.GAME / "assets" / "animals"
bpy.ops.wm.read_homefile(use_empty=True)

# ---- The volume: distances to the skin on a grid of the right half, melted into each other
H = .0055
LO, HI = np.array((-.022, -1.06, -.03)), np.array((.42, 1.56, 2.12))
N = np.ceil((HI - LO) / H).astype(int)
AX = [np.float32(LO[i] + H * np.arange(N[i])) for i in range(3)]
D = np.full(N, .5, "f4")


def box(lo, hi, pad):
    s = []
    for i in range(3):
        a = int(np.clip((lo[i] - pad - LO[i]) / H, 0, N[i] - 1))
        b = int(np.clip((hi[i] + pad - LO[i]) / H + 2, a + 1, N[i]))
        s.append(slice(a, b))
    return tuple(s), np.meshgrid(*(AX[i][s[i]] for i in range(3)), indexing="ij", sparse=True)


def melt(s, d, k):
    """Smooth union; a negative k cuts away instead."""
    a = D[s]
    if k > 0:
        h = np.clip(.5 + .5 * (a - d) / k, 0, 1)
        D[s] = a * (1 - h) + d * h - k * h * (1 - h)
    else:
        k = -k
        h = np.clip(.5 - .5 * (a + d) / k, 0, 1)
        D[s] = a * (1 - h) - d * h + k * h * (1 - h)


def ell(c, r, pitch=0., k=.03, yaw=0.):
    """pitch turns it in the plane the horse walks in, nose up; yaw turns its front outwards."""
    R = max(r)
    s, (x, y, z) = box(np.array(c) - R, np.array(c) + R, abs(k) + .03)
    x, y, z = x - c[0], y - c[1], z - c[2]
    if yaw:
        g = math.radians(yaw)
        x, y = x * math.cos(g) - y * math.sin(g), x * math.sin(g) + y * math.cos(g)
    g = math.radians(pitch)
    y, z = y * math.cos(g) + z * math.sin(g), -y * math.sin(g) + z * math.cos(g)
    q = np.sqrt((x / r[0]) ** 2 + (y / r[1]) ** 2 + (z / r[2]) ** 2)
    g = np.sqrt((x / r[0] ** 2) ** 2 + (y / r[1] ** 2) ** 2 + (z / r[2] ** 2) ** 2) + 1e-6
    melt(s, np.float32(q * (q - 1) / g), k)


def cap(a, b, ra, rb, k=.02, flat=1.):
    """A tapering limb from a to b; flat below 1: thinner from side to side."""
    a, b = np.array(a, float), np.array(b, float)
    R = max(ra, rb)
    s, (x, y, z) = box(np.minimum(a, b) - R, np.maximum(a, b) + R, abs(k) + .03)
    d = b - a
    t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1] + (z - a[2]) * d[2]) / (d @ d), 0, 1)
    q = np.sqrt(((x - a[0] - t * d[0]) / flat) ** 2 + (y - a[1] - t * d[1]) ** 2 + (z - a[2] - t * d[2]) ** 2)
    melt(s, np.float32((q - (ra + (rb - ra) * t)) * (flat if flat < 1 else 1)), k)


def smooth(rows, n):
    """Catmull-Rom through a table of numbers."""
    r = np.array(rows, float)
    t = np.linspace(0, len(r) - 1, n)
    i = np.clip(t.astype(int), 0, len(r) - 2)
    f = (t - i)[:, None]
    p = lambda k: r[np.clip(k, 0, len(r) - 1)]
    a, b, c, d = p(i - 1), p(i), p(i + 1), p(i + 2)
    return b + .5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))


def tube(rows, k, n=46, low=0.):
    """rows: (y, z, half width, half depth). low: how much narrower it is below than above."""
    R = smooth(rows, n)
    m = R[:, 3].max()
    s, (x, y, z) = box((0, R[:, 0].min() - m, R[:, 1].min() - m), (R[:, 2].max(), R[:, 0].max() + m, R[:, 1].max() + m), abs(k) + .02)
    y, z = y[0], z[0]
    yy, zz = np.broadcast_arrays(y, z)
    best, w, h, v = np.full(yy.shape, 1e9), np.zeros(yy.shape), np.zeros(yy.shape), np.zeros(yy.shape)
    for i in range(n - 1):
        a, d = R[i, :2], R[i + 1, :2] - R[i, :2]
        t = np.clip(((yy - a[0]) * d[0] + (zz - a[1]) * d[1]) / (d @ d), 0, 1)
        q = (yy - a[0] - t * d[0]) ** 2 + (zz - a[1] - t * d[1]) ** 2
        on = q < best
        best[on] = q[on]
        w[on] = (R[i, 2] + (R[i + 1, 2] - R[i, 2]) * t)[on]
        h[on] = (R[i, 3] + (R[i + 1, 3] - R[i, 3]) * t)[on]
        v[on] = np.where(((yy - a[0]) * -d[1] + (zz - a[1]) * d[0]) > 0, 1, -1)[on]
    off = np.sqrt(best)
    w = w * (1 - low * np.clip(-v * off / h, 0, 1))
    q = np.sqrt((x / w) ** 2 + (off / h) ** 2)
    g = np.sqrt((x / w ** 2) ** 2 + (off / h ** 2) ** 2) + 1e-6
    melt(s, np.float32(q * (q - 1) / g), k)


def trunk(rows, k):
    """rows: (y, top, bottom, half width, how high up it is widest)."""
    R = np.array(rows, float)
    fine = smooth(R, 200)
    s, (x, y, z) = box((0, R[:, 0].min(), R[:, 2].min()), (R[:, 3].max(), R[:, 0].max(), R[:, 1].max()), k + .02)
    o = fine[:, 0].argsort()
    g = lambda j: np.interp(y, fine[o, 0], fine[o, j])
    top, bot, w, mid = g(1), g(2), g(3), g(4)
    c = bot + (top - bot) * mid
    h = np.where(z > c, top - c, c - bot)
    # An egg in cross-section, not a barrel
    q = (np.abs(x / w) ** 2.15 + np.abs((z - c) / h) ** 2.15) ** (1 / 2.15)
    ends = np.maximum(R[:, 0].min() - y, y - R[:, 0].max())
    melt(s, np.float32(np.maximum((q - 1) * np.minimum(w, h) * .92, ends)), k)


# Bones, joint by joint; those with an s stand once on each side
HEAD_A, HEAD_D, HEAD_N = np.array((1.000, 2.000)), np.array((.640, -.768)), np.array((.768, .640))
hd = lambda x, u, v: (x, *(HEAD_A + HEAD_D * u + HEAD_N * v)) # along the face from the poll, and out of the forehead
J = {
    "root": ((0, -.30, 1.30), (0, -.45, 1.30), None),
    "pelvis": ((0, -.36, 1.37), (0, -.70, 1.36), "root"),
    "loin": ((0, -.30, 1.37), (0, -.05, 1.35), "root"),
    "chest": ((0, -.05, 1.35), (0, .36, 1.32), "loin"),
    "neck_1": ((0, .40, 1.27), (0, .59, 1.42), "chest"),
    "neck_2": ((0, .59, 1.42), (0, .76, 1.60), "neck_1"),
    "neck_3": ((0, .76, 1.60), (0, .88, 1.77), "neck_2"),
    "neck_4": ((0, .88, 1.77), (0, .985, 1.945), "neck_3"),
    "head": ((0, .985, 1.945), (0, 1.38, 1.50), "neck_4"),
    "jaw": (hd(0, .14, -.06), hd(0, .58, -.095), "head"),
    "tail_1": ((0, -.83, 1.43), (0, -.93, 1.38), "pelvis"),
    "tail_2": ((0, -.93, 1.38), (0, -.985, 1.25), "tail_1"),
    "tail_3": ((0, -.985, 1.25), (0, -1.00, 1.05), "tail_2"),
    "tail_4": ((0, -1.00, 1.05), (0, -1.00, .80), "tail_3"),
    "tail_5": ((0, -1.00, .80), (0, -.99, .50), "tail_4"),
}
for q, s in (("r", 1), ("l", -1)):
    J |= {
        f"ear_{q}": (hd(s * .042, .015, .030), hd(s * .060, -.115, .070), "head"),
        f"blade_{q}": ((s * .085, .30, 1.47), (s * .165, .575, 1.10), "chest"),
        f"arm_{q}": ((s * .165, .575, 1.10), (s * .155, .400, .90), f"blade_{q}"),
        f"fore_{q}": ((s * .155, .400, .90), (s * .140, .432, .475), f"arm_{q}"),
        f"shin_{q}": ((s * .140, .432, .475), (s * .134, .420, .195), f"fore_{q}"),
        f"past_{q}": ((s * .134, .420, .195), (s * .134, .482, .080), f"shin_{q}"),
        f"hoof_{q}": ((s * .134, .482, .080), (s * .134, .560, .004), f"past_{q}"),
        f"thigh_{q}": ((s * .130, -.600, 1.16), (s * .180, -.415, .935), "pelvis"),
        f"gaskin_{q}": ((s * .180, -.415, .935), (s * .142, -.755, .575), f"thigh_{q}"),
        f"hock_{q}": ((s * .142, -.755, .575), (s * .132, -.715, .210), f"gaskin_{q}"),
        f"hpast_{q}": ((s * .132, -.715, .210), (s * .132, -.650, .083), f"hock_{q}"),
        f"hhoof_{q}": ((s * .132, -.650, .083), (s * .132, -.575, .004), f"hpast_{q}"),
    }

print("SCULPT")
trunk([(-.93, 1.34, 1.17, .02, .5), (-.88, 1.40, 1.12, .085, .5), (-.78, 1.475, 1.06, .165, .55), (-.64, 1.520, 1.00, .225, .58), (-.50, 1.538, .965, .262, .56), (-.36, 1.530, .915, .284, .52), (-.18, 1.510, .855, .300, .47), (0, 1.502, .815, .300, .45), (.16, 1.526, .795, .276, .44), (.30, 1.566, .800, .240, .42), (.44, 1.540, .840, .205, .42), (.56, 1.440, .900, .168, .45), (.66, 1.300, .985, .110, .5), (.70, 1.24, 1.05, .04, .5)], .05)
# The withers are a ridge, the back has a shallow gutter, the ribs show where the light is low
cap((0, .10, 1.490), (0, .42, 1.530), .035, .045, .09)
cap((0, -.66, 1.545), (0, -.34, 1.548), .008, .008, -.026)
for i in range(5):
    y = .06 - i * .070
    cap((.262, y + .030, 1.22), (.284, y - .020, 1.06), .0070, .0070, .040)
# Croup, thigh and buttock
ell((.125, -.46, 1.360), (.135, .240, .150), 6, .08)
ell((.120, -.67, 1.290), (.115, .200, .165), 32, .07)
cap((.215, -.375, 1.335), (.215, -.385, 1.300), .036, .036, .06)            # point of the hip
cap((.115, -.800, 1.230), (.165, -.600, .900), .118, .070, .06, .82)        # hamstrings
cap((.165, -.700, 1.180), (.185, -.520, .920), .080, .060, .05)
cap((.185, -.400, 1.260), (.188, -.425, 1.015), .115, .070, .08, .80)        # quadriceps
ell((.182, -.420, .985), (.046, .056, .062), 0, .08)                        # stifle
cap((.10, -.27, .96), (.165, -.40, .965), .070, .062, .10)                    # fold of the flank
cap((.205, -.655, 1.260), (.195, -.560, .960), .010, .010, -.024)           # the groove between the hams
# Gaskin, hock, hind cannon
cap((.174, -.490, .915), (.146, -.715, .625), .084, .042, .07, .78)
ell((.170, -.555, .800), (.050, .080, .125), 48, .04)
ell((.150, -.655, .790), (.036, .052, .110), 40, .035)
cap((.150, -.725, .800), (.142, -.812, .640), .018, .021, .030, .8)         # the great tendon
cap((.152, -.690, .780), (.142, -.780, .640), .026, .022, .024, .45)
cap((.142, -.805, .642), (.140, -.790, .560), .025, .026, .02, .9)          # point of the hock
ell((.142, -.758, .572), (.036, .050, .062), 14, .022)
ell((.160, -.750, .560), (.018, .030, .030), 0, .02)
cap((.139, -.750, .545), (.133, -.716, .235), .0275, .0245, .016, .92)
cap((.139, -.786, .550), (.133, -.748, .240), .0145, .0145, .014, .85)      # flexor tendons
cap((.139, -.770, .550), (.133, -.733, .235), .017, .017, .012, .62)
ell((.132, -.722, .208), (.033, .040, .037), 0, .018)
cap((.132, -.752, .200), (.132, -.748, .188), .016, .013, .014)
cap((.132, -.712, .180), (.132, -.660, .100), .0275, .0305, .016)
# Shoulder, arm, breast
cap((.100, .300, 1.450), (.158, .550, 1.130), .080, .098, .07, .62)
cap((.150, .335, 1.420), (.186, .530, 1.150), .012, .014, .035)             # spine of the shoulder blade
ell((.150, .582, 1.085), (.075, .085, .092), 0, .05)
ell((.176, .415, 1.085), (.070, .150, .130), 28, .05)                       # triceps
cap((.205, .500, 1.060), (.200, .330, 1.030), .010, .008, -.026)
ell((.075, .625, 1.050), (.080, .075, .130), 0, .08)                        # breast
cap((0, .715, 1.16), (0, .700, .95), .006, .006, -.035)
ell((.080, .500, .890), (.080, .110, .070), 0, .06)
# Forearm, knee, cannon
ell((.158, .395, .905), (.046, .055, .060), 0, .035)
cap((.156, .425, .900), (.143, .432, .545), .073, .0385, .035, .80)
ell((.160, .458, .790), (.042, .050, .125), -3, .03)
ell((.150, .388, .800), (.034, .042, .110), 5, .03)
cap((.176, .425, .880), (.160, .432, .590), .006, .006, -.016)
ell((.140, .437, .487), (.040, .044, .055), 0, .022)
ell((.140, .455, .468), (.030, .026, .030), 0, .018)
cap((.140, .392, .505), (.140, .394, .478), .017, .014, .018)
cap((.139, .434, .450), (.134, .424, .220), .0255, .0238, .016, .92)
cap((.139, .399, .455), (.134, .392, .215), .0138, .0138, .013, .85)
cap((.139, .416, .455), (.134, .407, .215), .0165, .0165, .012, .62)
ell((.134, .418, .193), (.033, .039, .036), 0, .018)
cap((.134, .388, .185), (.134, .392, .174), .015, .012, .014)
cap((.134, .426, .168), (.134, .470, .098), .0268, .0300, .016)
# Neck: deep at the shoulder, clean at the throat, a crest above and the big muscle to the arm below
tube([(.30, 1.22, .125, .300), (.42, 1.29, .132, .285), (.56, 1.405, .114, .243), (.70, 1.545, .097, .205), (.82, 1.690, .083, .172), (.92, 1.825, .074, .143), (.985, 1.920, .066, .115), (1.01, 1.975, .040, .060)], .06, low=.18)
cap((.052, .40, 1.500), (.040, .92, 1.920), .062, .040, .05, .7)
cap((.115, .560, 1.160), (.062, .960, 1.720), .058, .032, .045, .72)
cap((.112, .640, 1.270), (.082, .860, 1.560), .004, .003, -.022)            # the groove of the great vein
ell((.095, .470, 1.330), (.055, .100, .130), 40, .06)
# Head
rows = [(.000, .030, -.075, .050), (.055, .044, -.130, .074), (.110, .050, -.165, .088), (.165, .050, -.180, .093), (.230, .046, -.172, .079), (.300, .040, -.148, .063), (.380, .033, -.118, .052), (.460, .029, -.097, .0465), (.530, .027, -.088, .0480), (.590, .021, -.083, .0480), (.632, .004, -.074, .0400), (.655, -.020, -.060, .0240)]
tube([(*(HEAD_A + HEAD_D * u + HEAD_N * (t + b) / 2), w, (t - b) / 2) for u, t, b, w in rows], .022, 60, low=.30)
at = lambda x, u, v: np.array(hd(x, u, v))
FACE = -math.degrees(math.atan2(.768, .640))
ell(at(.034, .185, -.100), (.044, .098, .078), FACE, .024)                  # cheek
cap(at(.076, .215, -.040), at(.052, .370, -.044), .0105, .0070, .016)       # the crest below the eye
cap(at(.030, .250, -.140), at(.018, .560, -.088), .024, .017, .022)         # lower jaw
cap(at(.048, .055, .024), at(.070, .140, .024), .018, .015, .030)           # brow
ell(at(.074, .165, .012), (.020, .036, .025), FACE, .024)                   # the rim of the eye
ell(at(.066, .100, .046), (.012, .026, .010), FACE, -.024)                  # the hollow above it
ell(at(0, .585, -.004), (.040, .046, .026), FACE, .020)
ell(at(.036, .592, -.012), (.021, .031, .024), FACE - 14, .012)             # nostril and its rim
ell(at(.050, .600, -.016), (.0125, .0195, .0095), FACE - 26, -.007, yaw=16)
ell(at(0, .622, -.036), (.036, .032, .026), FACE, .014)                     # upper lip
ell(at(0, .610, -.078), (.030, .030, .016), FACE, .012)                     # lower lip
ell(at(0, .575, -.092), (.026, .026, .017), FACE, .014)                     # chin
cap(at(.034, .500, -.062), at(.030, .645, -.060), .0022, .0026, -.007)      # mouth
cap(at(0, .640, -.060), at(.032, .632, -.060), .0026, .0026, -.007)
ell(at(.0830, .166, .008), (.0150, .0200, .0140), FACE, -.007)              # where the eye lies
# Dock
cap((0, -.80, 1.430), (0, -.93, 1.375), .046, .028, .03)
cap((0, -.93, 1.375), (0, -.985, 1.23), .028, .016, .02)

# Hooves: a slanting cone, cut flat below
for top, low in ((.478, .507), (-.654, -.624)):
    s, (x, y, z) = box((.06, top - .10, 0), (.21, low + .10, .10), .03)
    t = np.clip(z / .088, -.4, 1)
    c, w, l = low + (top - low) * t, .061 - .015 * t, .067 - .018 * t
    q = np.sqrt(((x - .133) / w) ** 2 + ((y - c) / l) ** 2)
    d = np.maximum(np.maximum((q - 1) * .052, -z), z - .092)
    melt(s, np.float32(d), .006)

# ---- Into a mesh, both halves
print("MESH")
k = int(round(-LO[0] / H))
right = D[k:]
full = np.concatenate([right[:0:-1], right])
grid = openvdb.FloatGrid(.5)
grid.copyFromArray(np.clip(full, -.02, .02))
P, T, Q = grid.convertToPolygons(0.0, 0.0)
P = np.array(P, float)
P = np.stack([(P[:, 0] - (len(right) - 1)) * H, P[:, 1] * H + LO[1], P[:, 2] * H + LO[2]], 1)


def add(name, V, F):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in V], [], [tuple(int(i) for i in f) for f in F])
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def do(o, kind, **values):
    m = o.modifiers.new(kind, kind)
    for a, v in values.items():
        setattr(m, a, v)
    with bpy.context.temp_override(object=o, active_object=o, selected_editable_objects=[o]):
        bpy.ops.object.modifier_apply(modifier=m.name)


def points(o):
    a = np.zeros(len(o.data.vertices) * 3, "f4")
    o.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def clean(o):
    with bpy.context.temp_override(object=o, active_object=o, selected_editable_objects=[o]):
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")


hide = add("hide", P, list(Q) + list(T))
do(hide, "SMOOTH", factor=.5, iterations=3)
# Fewer points on the broad parts, all of them in the face and at the joints
co = points(hide)
u = (co[:, 1] - HEAD_A[0]) * HEAD_D[0] + (co[:, 2] - HEAD_A[1]) * HEAD_D[1]
broad = np.where((co[:, 1] > .93) & (u > .05), .35, np.where(co[:, 2] < .70, .65, 1.0))
g = hide.vertex_groups.new(name="broad")
for w in np.unique(broad):
    g.add([int(i) for i in np.nonzero(broad == w)[0]], float(w), "REPLACE")
do(hide, "DECIMATE", ratio=min(46000 / (len(hide.data.polygons) * 2), 1), vertex_group="broad", vertex_group_factor=1.0, use_symmetry=False)
hide.vertex_groups.clear()
clean(hide)
co = points(hide)
print("HIDE", len(hide.data.polygons), "faces", co.min(0).round(3), co.max(0).round(3))


def inside(p):
    """The distance to the skin at a point."""
    q = [(abs(p[0]) - LO[0]) / H, (p[1] - LO[1]) / H, (p[2] - LO[2]) / H]
    i = [int(np.clip(v, 0, N[a] - 2)) for a, v in enumerate(q)]
    f = [np.clip(v - w, 0, 1) for v, w in zip(q, i)]
    c = D[i[0]:i[0] + 2, i[1]:i[1] + 2, i[2]:i[2] + 2]
    for a in f:
        c = c[0] * (1 - a) + c[1] * a
    return float(c)


def skin(from_, way, out=0.):
    """The outermost point of the hide along a ray, and a little further."""
    from_, way = np.array(from_, float), np.array(way, float)
    way /= np.linalg.norm(way)
    last = 0.
    for i in range(110):
        if inside(from_ + way * i * .005) < 0:
            last = i * .005
        elif i * .005 - last > .06:
            break
    a, b = last, last + .005
    for _ in range(8):
        m = (a + b) / 2
        a, b = (m, b) if inside(from_ + way * m) < 0 else (a, m)
    return from_ + way * (a + out)


def paint(o, C, rest, along=None):
    me = o.data
    me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.array(C, "f4").ravel())
    me.color_attributes.active_color = me.color_attributes[0]
    loop = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", loop)
    rest = np.array(rest, "f4")
    along = np.zeros(len(rest), "f4") if along is None else np.array(along, "f4")
    me.uv_layers.new(name="yz").data.foreach_set("uv", rest[loop][:, 1:].ravel())
    me.uv_layers.new(name="x").data.foreach_set("uv", np.stack([rest[loop][:, 0], along[loop]], 1).ravel())


step = lambda v, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
low = np.where(co[:, 1] > 0, step(co[:, 2], .66, .40), step(co[:, 2], .74, .48)) * (np.abs(co[:, 0]) > .05) * (co[:, 1] < .8)
u = (co[:, 1] - HEAD_A[0]) * HEAD_D[0] + (co[:, 2] - HEAD_A[1]) * HEAD_D[1]
v = (co[:, 1] - HEAD_A[0]) * HEAD_N[0] + (co[:, 2] - HEAD_A[1]) * HEAD_N[1]
face = co[:, 1] > .93
bare = step(u, .52, .60) * face + step(np.linalg.norm((np.abs(co[:, 0]) - .081, u - .166, (v - .008) * 1.2), axis=0), .040, .024) * face
hoof = step(co[:, 2], .094, .084) * (np.abs(co[:, 0]) > .05)
# Shade: how much of what lies round a point is horse
nor = np.zeros(len(co) * 3, "f4")
hide.data.vertices.foreach_get("normal", nor)
nor = nor.reshape(-1, 3)
shade = np.zeros(len(co))
for r in (.03, .07, .13):
    q = co + nor * r
    i = np.clip(((np.abs(q[:, 0]) - LO[0]) / H).astype(int), 0, N[0] - 1), np.clip(((q[:, 1] - LO[1]) / H).astype(int), 0, N[1] - 1), np.clip(((q[:, 2] - LO[2]) / H).astype(int), 0, N[2] - 1)
    shade += np.clip(1 - D[i] / r, 0, 1) / 3
paint(hide, np.stack([np.clip(bare, 0, 1), low, hoof, 1 - .85 * np.clip(shade, 0, 1)], 1), co)


class Parts:
    def __init__(self):
        self.V, self.F, self.C, self.L, self.G = [], [], [], [], []

    def sheet(self, P, C, L, bone, thick=0.):
        n, m = P.shape[:2]
        for z in ((thick, -thick) if thick else (0.,)):
            k = len(self.V)
            off = np.zeros(3)
            if thick:
                a = np.gradient(P, axis=0)
                b = np.gradient(P, axis=1)
                off = np.cross(b, a)
                off = off / (np.linalg.norm(off, axis=2, keepdims=True) + 1e-9) * z
            self.V += list((P + off).reshape(-1, 3))
            self.C += list(C.reshape(-1, 4))
            self.L += list(L.reshape(-1))
            self.G += [bone] * (n * m) if isinstance(bone, str) else list(bone)
            for i in range(n - 1):
                for j in range(m - 1):
                    q = (k + i * m + j, k + i * m + j + 1, k + (i + 1) * m + j + 1, k + (i + 1) * m + j)
                    self.F.append(q if z >= 0 else tuple(reversed(q)))
        if thick:
            # A rim, so that cloth and leather have an edge
            a, e = k - n * m, n * m
            rim = [i * m for i in range(n)] + [(n - 1) * m + j for j in range(1, m)] + [i * m + m - 1 for i in range(n - 2, -1, -1)] + [j for j in range(m - 2, 0, -1)]
            for i in range(len(rim)):
                x, y = rim[i], rim[(i + 1) % len(rim)]
                self.F.append((a + x, a + y, a + e + y, a + e + x))

    def rope(self, P, wide, thick, what, bone, seg=8, closed=False, out=None):
        """A strap along points; out: which way its face looks."""
        P = np.array(P, float)
        n = len(P)
        k = len(self.V)
        for i in range(n):
            w = P[(i + 1) % n if closed else min(i + 1, n - 1)] - P[i - 1 if closed or i else 0]
            w /= np.linalg.norm(w) + 1e-9
            f = np.array(out(P[i]) if out else (1., 0, 0), float)
            f -= w * (f @ w)
            f /= np.linalg.norm(f) + 1e-9
            a = np.cross(w, f)
            for s in range(seg):
                g = (s + .5) / seg * math.tau
                e = np.array((math.cos(g), math.sin(g)))
                e = e / max(abs(e[0]), abs(e[1])) * (.75 + .25 * max(abs(e[0]), abs(e[1])))
                self.V.append(P[i] + a * e[0] * wide + f * e[1] * thick)
                self.C.append((what, 0, 0, 1))
                self.L.append(i / n)
                self.G.append(bone)
        for i in range(n if closed else n - 1):
            for s in range(seg):
                e, b = (s + 1) % seg, (i + 1) % n
                self.F.append((k + i * seg + s, k + i * seg + e, k + b * seg + e, k + b * seg + s))
        if not closed:
            self.F += [tuple(k + s for s in reversed(range(seg))), tuple(k + (n - 1) * seg + s for s in range(seg))]

    def done(self, name):
        o = add(name, self.V, self.F)
        paint(o, self.C, self.V, self.L)
        for b in sorted(set(x for g in self.G for x in ([g] if isinstance(g, str) else g))):
            vg = o.vertex_groups.new(name=b)
            for i, g in enumerate(self.G):
                if g == b:
                    vg.add([i], 1.0, "REPLACE")
                elif not isinstance(g, str) and b in g:
                    vg.add([i], g[b], "REPLACE")
        print("PART", name, len(self.F), "faces")
        return o


# ---- Ears: thin leaves, set on
def ear(s):
    root, tip = np.array(hd(s * .043, .020, .024)), np.array(hd(s * .063, -.135, .062))
    way = tip - root
    open_ = np.array((s * .55, .80, .10))
    open_ -= way * (open_ @ way) / (way @ way)
    open_ /= np.linalg.norm(open_)
    across = np.cross(way / np.linalg.norm(way), open_)
    n, m = 16, 13
    e = Parts()
    for lay in (0, 1):
        P, C = np.zeros((n, m, 3)), np.zeros((n, m, 4))
        for i in range(n):
            t = i / (n - 1)
            w = .031 * max(math.sin(math.pi * (.20 + .80 * t) ** .72), 0) ** .75 + .001
            for j in range(m):
                q = j / (m - 1) * 2 - 1
                deep = .95 * w * (1 - q * q) * (1.15 - .75 * t)
                P[i, j] = root + way * t + across * q * w - open_ * (deep + .0035 * lay * (1 - q * q)) + open_ * .010 * math.sin(t * math.pi)
                C[i, j] = (.0 if lay else .35, 0, 0, .95 if lay else .35 + .5 * abs(q))
        e.sheet(P if lay else P[:, ::-1], C, np.zeros((n, m)), "ear_r" if s > 0 else "ear_l")
    return e.done("ear_%d" % s)


ears = [ear(s) for s in (1, -1)]
# Eyes: a ball each, wet and dark
eyes = Parts()
for s in (1, -1):
    c = np.array(hd(s * .0705, .166, .008))
    P = np.zeros((15, 20, 3))
    for i in range(15):
        a = i / 14 * math.pi
        for j in range(20):
            g = j / 19 * math.tau
            P[i, j] = c + np.array((math.cos(a) * s, math.sin(a) * math.cos(g), math.sin(a) * math.sin(g))) * (.0215, .0225, .0225)
    eyes.sheet(P if s > 0 else P[:, ::-1], np.tile((0, 0, 0, 1.), (15, 20, 1)), np.tile(np.linspace(0, 1, 15)[:, None], (1, 20)), "head")
eyes = eyes.done("eyes")

# ---- Mane, forelock, tail
random.seed(4)
hair = Parts()
NECK = ["neck_1", "neck_2", "neck_3", "neck_4", "head"]
crest = [(.40, 1.50), (.52, 1.60), (.66, 1.70), (.80, 1.83), (.92, 1.955), (1.000, 2.035)]
crest = np.array([(y, skin((0, y - .10, z - .12), (0, .5, .6))[2] if False else z) for y, z in crest])
for i, (y, z) in enumerate(crest):
    # Onto the skin itself: straight out of the neck
    d = np.array((0, -.68, .73))
    p = skin(np.array((0, y, z)) - d * .16, d)
    crest[i] = p[1:]
for _ in range(6):
    crest[1:-1] = (crest[:-2] + crest[1:-1] * 2 + crest[2:]) / 4
fine = smooth(crest, 400)


def lock(root, dirs, L, w, bones, n=9, side=(0, 1, 0), stiff=.8, lift=0., off=None):
    P, C, A = np.zeros((n, 3, 3)), np.zeros((n, 3, 4)), np.zeros((n, 3))
    p = np.array(root, float)
    g = []
    for i in range(n):
        v = i / (n - 1)
        d = dirs(v, p)
        d = np.array(d, float) / (np.linalg.norm(d) + 1e-9)
        if i:
            p = p + d * L / (n - 1)
            # Hair lies on the skin and never in it
            for _ in range(14):
                if v < .10 or inside(p) > .010 + lift:
                    break
                p = p + np.array((math.copysign(.006, p[0]), 0, 0) if off is None else off)
        x = np.cross(d, side)
        x /= np.linalg.norm(x) + 1e-9
        across = np.cross(x, d)
        ww = w * (1 - v ** 2.2) + .0012
        for j in (-1, 0, 1):
            P[i, j + 1] = p + across * j * ww + x * (.0035 * (1 - abs(j)))
            C[i, j + 1] = (v * stiff, random.random() * .0 + (j + 1) / 2, 0, .45 + .55 * min(v * 2.2, 1))
            A[i, j + 1] = v
            g.append(bones(p, v))
    hair.sheet(P, C, A, g)


def neck_bone(t):
    q = np.clip(t * 4.2 - .2, 0, 4)
    i = int(min(q, 3))
    return {NECK[i]: float(1 - (q - i)), NECK[i + 1]: float(q - i)} if 0 < q - i < 1 else {NECK[int(round(q))]: 1.}


for k in range(620):
    t = random.random() * .97
    y, z = fine[int(t * 399)]
    side = 1 if random.random() < .93 else -1
    L = random.uniform(.26, .42) * (1 - .28 * t) * (.55 if t < .06 else 1)
    lean, start = random.uniform(-.16, .10), random.uniform(-.010, .012)
    wave = random.uniform(0, 6.3)
    b = neck_bone(t)

    def dirs(v, p, side=side, lean=lean, wave=wave):
        # Up out of the crest, over, and down along the neck without going into it
        d = np.array((side * (.9 * math.exp(-v * 7) + .10), lean + .10 * math.sin(v * 5 + wave), .55 * math.exp(-v * 9) - .95 * min(v * 5, 1)))
        return d
    lock((start, y + random.uniform(-.008, .008), z - .012), dirs, L, random.uniform(.007, .014), lambda p, v, b=b: b, side=(0, 1, 0), lift=random.uniform(0, .016))
for k in range(90): # forelock
    a = random.uniform(-1, 1)

    def dirs(v, p, a=a):
        d = np.array((a * .16, HEAD_D[0] + .55 * math.exp(-v * 6), HEAD_D[1] * min(.2 + v * 4, 1) + .5 * math.exp(-v * 8)))
        return d
    lock(hd(a * .030, -.012 + random.uniform(-.012, .02), .030), dirs, random.uniform(.13, .24), .008, lambda p, v: "head", side=(1, 0, 0), stiff=.5, off=(0, HEAD_N[0] * .006, HEAD_N[1] * .006))
TAIL = [np.array(J["tail_%d" % i][0]) for i in range(1, 6)] + [np.array(J["tail_5"][1])]


def tail_bone(p):
    z = [q[2] for q in TAIL]
    i = int(np.clip(np.searchsorted([-a for a in z], -p[2]) - 1, 0, 4))
    f = float(np.clip((z[i] - p[2]) / max(z[i] - z[i + 1], .01), 0, 1))
    return {"tail_%d" % (i + 1): 1 - f * .5, "tail_%d" % min(i + 2, 5): f * .5} if i < 4 else {"tail_5": 1.}


for k in range(520):
    t = random.random() ** 1.6 * .85
    root = TAIL[0] * (1 - t) + TAIL[1] * t if t < .5 else TAIL[1] * (1 - (t - .5) * 1.4) + TAIL[2] * (t - .5) * 1.4
    a = random.uniform(0, math.tau)
    out = np.array((math.cos(a), min(math.sin(a) * .6, .1), 0))
    root = root + out * .018 + (0, 0, .015)
    L = random.uniform(.62, 1.02) * (1 - .25 * t)
    wave = random.uniform(0, 6.3)

    def dirs(v, p, out=out, wave=wave, k=k):
        full = math.sin(min(v * 1.15, 1) * math.pi)
        return np.array((out[0] * (.42 * math.exp(-v * 3) + .16 * full - .20 * v) + .05 * math.sin(v * 6 + wave), -.75 * math.exp(-v * 4.5) + out[1] * (.35 * full + .15) + .04 * math.sin(v * 5 + wave), -.25 - min(v * 5, 1)))
    lock(root, dirs, L, random.uniform(.007, .014), lambda p, v: tail_bone(p), n=12, side=(math.sin(a), math.cos(a), 0))
hair = hair.done("hair")

# ---- Harness: a felted blanket, a deep war saddle, girth, breast strap, stirrups; bridle and bit. red: 0 wool, .5 leather, 1 metal
tack = Parts()
MID = lambda y: 1.16


def over(y, a, out):
    """On the barrel, a from the spine downwards, over whatever muscle lies there."""
    return skin((0, y, MID(y)), (math.sin(a), 0, math.cos(a)), out)


def cloth(y0, y1, a0, a1, out, what, n=16, m=41, thick=.004, wave=0., curve=0., round_=0.):
    P, C = np.zeros((n, m, 3)), np.zeros((n, m, 4))
    for i in range(n):
        for j in range(m):
            q = j / (m - 1)
            a = a0 + (a1 - a0) * q * (1 - round_ * abs(2 * i / (n - 1) - 1) ** 4)
            y = y0 + (y1 - y0) * i / (n - 1)
            y += curve * abs(a / max(abs(a0), abs(a1))) ** 2
            P[i, j] = over(y, a, out + wave * math.sin(j * 1.1 + i * .5) * abs(a / max(abs(a0), abs(a1))) ** 3)
            C[i, j] = (what, 0, 0, 1)
    # A hanging edge does not follow every muscle
    for _ in range(3):
        P[1:-1, 1:-1] = (P[1:-1, 1:-1] * 2 + P[:-2, 1:-1] + P[2:, 1:-1] + P[1:-1, :-2] + P[1:-1, 2:]) / 6
    tack.sheet(P, C, np.zeros((n, m)), "chest", thick)


cloth(-.42, .30, -1.52, 1.52, .013, 0., wave=.004)
cloth(-.17, .17, -1.02, 1.02, .026, .5, n=12, thick=.006)
for s in (1, -1):
    cloth(-.10, .19, s * .80, s * 1.86, .036, .5, n=12, m=20, thick=.004, curve=.03, round_=.16)
# The seat, between a high pommel and a cantle that holds him
seat = [(-.300, .165, .070, 1.0), (-.270, .160, .150, 1.0), (-.225, .150, .118, 1.0), (-.150, .132, .074, 1.0), (-.050, .118, .058, 1.0), (.050, .108, .064, 1.0), (.115, .098, .096, 1.0), (.160, .084, .158, 1.0), (.195, .060, .172, 1.0), (.215, .030, .120, 1.0)]
R = smooth(seat, 34)
P, C = np.zeros((34, 25, 3)), np.zeros((34, 25, 4))
for i, (y, w, h, _) in enumerate(R):
    for j in range(25):
        q = j / 24 * 2 - 1
        base = over(y, q * w / .33, .030)
        lift = h * (1 - abs(q) ** 2.6) - .012 * abs(q) ** 6
        P[i, j] = base + np.array((0, 0, max(lift - .028, 0.)))
        C[i, j] = (.5, 0, 0, .75 + .25 * abs(q))
tack.sheet(P, C, np.zeros((34, 25)), "chest", .007)
flat = lambda p: np.array((p[0], 0, p[2] - 1.16))
for y, w in ((.06, .030), (-.02, .026)):
    tack.rope([over(y + .10 * min(abs(math.sin(a)), 1) * 0, a, .008) for a in np.linspace(1.35, math.tau - 1.35, 26)], w, .0032, .5, "chest", out=flat)
# Breast strap and crupper hold it on a mountain road
ring = []
for t in np.linspace(-1, 1, 33):
    a = t * 1.42
    y = .20 + .50 * math.cos(a) ** .8
    ring.append(skin((0, .20, 1.17 + .02 * abs(t)), (math.sin(a), math.cos(a) * 1.15, 0), .007))
tack.rope(ring, .019, .003, .5, "chest", out=lambda p: np.array((p[0], p[1] - .2, 0)))
for s in (1, -1):
    tack.rope([skin((s * .02, y, 1.30), (s * .22, 0, 1), .006) for y in np.linspace(-.40, -.78, 14)] + [np.array((s * .035, -.845, 1.425)), np.array((0, -.880, 1.385))], .010, .003, .5, "pelvis", out=lambda p: np.array((p[0], 0, 1)))
    # Stirrup leather and iron, a hand's breadth clear of the ribs
    foot = np.array((s * .385, .060, .790))
    tack.rope([over(.03, s * .95, .044), over(.045, s * 1.35, .046), over(.055, s * 1.70, .050), foot + (0, -.004, .17), foot + (0, 0, .125)], .013, .0028, .5, "chest", out=lambda p, s=s: np.array((s, 0, 0)))
    tack.rope([foot + np.array((math.sin(g) * .063, 0, .058 + math.cos(g) * .066 if math.cos(g) > -.55 else .058 - .55 * .066)) for g in np.linspace(0, math.tau, 25)[:-1]], .010, .0045, 1., "chest", closed=True, out=lambda p, f=foot: p - f - (0, 0, .058))
    tack.rope([foot + (-.052, 0, .021), foot + (0, 0, .020), foot + (.052, 0, .021)], .024, .0045, 1., "chest", out=lambda p: np.array((0, 0, 1)))
FOOT = [.385, .060, .790]


def on_head(u, v, out=.005):
    """On the side of the head."""
    return skin(hd(0, u, v), (1, 0, 0), out)


def round_head(u0, u1, n=30, out=.005):
    """A band round the head; it lies u0 along at the top and u1 at the bottom."""
    r = []
    for g in np.linspace(0, math.tau, n + 1)[:-1]:
        u = (u0 + u1) / 2 + (u0 - u1) / 2 * math.cos(g)
        c = np.array(hd(0, u, -.045))
        p = skin(c, (math.sin(g), HEAD_N[0] * math.cos(g), HEAD_N[1] * math.cos(g)), out)
        r.append(c + (p - c) * min(1, .128 / np.linalg.norm(p - c)))
    return r


out_of = lambda p: np.array((p[0], *(HEAD_N * ((np.array(p[1:]) - HEAD_A) @ HEAD_N + .045))))
tack.rope(round_head(.355, .385), .011, .0028, .5, "head", closed=True, out=out_of)
tack.rope(round_head(.045, .150), .010, .0028, .5, "head", closed=True, out=out_of)
for s in (1, -1):
    m = np.array((s, 1, 1))
    tack.rope([p * m for p in (on_head(.045, .000), on_head(.115, -.045), on_head(.200, -.062), on_head(.290, -.060), on_head(.370, -.058), on_head(.470, -.060), on_head(.515, -.060))], .0095, .0026, .5, "head", out=lambda p, s=s: np.array((s, 0, 0)))
    c = on_head(.525, -.060, .006) * m
    tack.rope([c + np.array((0, *(HEAD_D * math.cos(g) * .024 + HEAD_N * math.sin(g) * .024))) for g in np.linspace(0, math.tau, 17)[:-1]], .0035, .0035, 1., "head", closed=True, out=lambda p, s=s: np.array((s, 0, 0)))
    for u, v in ((.045, -.005), (.355, -.058)):
        c = on_head(u, v, .009) * m
        tack.rope([c + np.array((0, *(HEAD_D * math.cos(g) * .008 + HEAD_N * math.sin(g) * .008))) for g in np.linspace(0, math.tau, 11)[:-1]], .006, .003, 1., "head", closed=True, out=lambda p, s=s: np.array((s, 0, 0)))
BIT = on_head(.545, -.062, .008)
tack.rope([on_head(.528, -.061, .002) * (-1, 1, 1), np.array(hd(0, .53, -.061)), on_head(.528, -.061, .002)], .005, .005, 1., "head")
tack = tack.done("tack")

# ---- Skeleton and skin
arm = bpy.data.armatures.new("steed")
rig = bpy.data.objects.new("steed", arm)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for n, (a, b, up) in J.items():
    e = arm.edit_bones.new(n)
    e.head, e.tail = a, b
    e.roll = 0
    if up:
        e.parent = arm.edit_bones[up]
bpy.ops.object.mode_set(mode="OBJECT")

# Weights: how near a point lies to each bone, among those of its own part of the body, passed on smoothly along the skin
print("WEIGHTS")
names = [n for n in J if n not in ("root", "jaw") and not n.startswith("ear")]
A, B = np.array([J[n][0] for n in names]), np.array([J[n][1] for n in names])
W = np.zeros((len(co), len(names)), "f4")
for i, n in enumerate(names):
    d = B[i] - A[i]
    t = np.clip(((co - A[i]) @ d) / (d @ d), 0, 1)
    r = np.linalg.norm(co - A[i] - t[:, None] * d, axis=1)
    thick = {"chest": .24, "loin": .22, "pelvis": .19, "neck_1": .15, "neck_2": .12, "neck_3": .10, "neck_4": .08, "head": .08, "blade": .07, "arm": .07, "thigh": .20, "gaskin": .075, "fore": .05}.get(n if n in ("chest", "loin", "pelvis", "head") or n.startswith("neck") else n.split("_")[0], .028)
    w = 1 / np.maximum(r / thick, .25) ** 5
    side = {"r": 1, "l": -1}.get(n[-1], 0) if n[-2] == "_" else 0
    if side:
        w *= step(co[:, 0] * side, -.01, .045)
    fore = n.split("_")[0] in ("blade", "arm", "fore", "shin", "past", "hoof")
    hind = n.split("_")[0] in ("thigh", "gaskin", "hock", "hpast", "hhoof")
    if fore:
        w *= step(co[:, 1], .10, .26)
        if not n.startswith("blade"):
            w *= step(co[:, 2], 1.22, 1.00) if n.startswith("arm") else step(co[:, 2], 1.0, .88)
        w *= step(np.abs(co[:, 0]), .02, .09)
    if hind:
        w *= step(co[:, 1], -.20, -.34)
        w *= step(co[:, 2], 1.36, 1.12) if n.startswith("thigh") else step(co[:, 2], 1.06, .92)
        w *= step(np.abs(co[:, 0]), .015, .08)
    if not fore and not hind:
        w *= step(co[:, 2], .66, .80) if not n.startswith("tail") else step(co[:, 1], -.80, -.88) * (np.abs(co[:, 0]) < .055) * step(co[:, 2], 1.16, 1.26)
        if n == "head":
            w *= step(u, -.06, .05) * face
        if n == "pelvis":
            # The buttock goes with the thigh, or it tears when the leg reaches back
            w *= 1 - .97 * step(co[:, 2], 1.27, 1.06) * step(np.abs(co[:, 0]), .03, .10)
        if n.startswith("neck"):
            w *= step(co[:, 1], .28, .55) * (1 - step(u, .06, .16) * face)
    W[:, i] = w
W /= W.sum(1, keepdims=True) + 1e-9
edges = np.zeros(len(hide.data.edges) * 2, int)
hide.data.edges.foreach_get("vertices", edges)
edges = edges.reshape(-1, 2)
n_ = np.bincount(edges.ravel(), minlength=len(co))[:, None]
for lap in range(26):
    S = np.zeros_like(W)
    np.add.at(S, edges[:, 0], W[edges[:, 1]])
    np.add.at(S, edges[:, 1], W[edges[:, 0]])
    # The lower legs stay crisp, the trunk becomes soft
    soft = np.where(co[:, 2] < .62, .5 if lap < 7 else 0., .6)[:, None]
    W = W * (1 - soft) + S / np.maximum(n_, 1) * soft
best = np.argsort(-W, 1)[:, :4]
for i, n in enumerate(names):
    vg = hide.vertex_groups.new(name=n)
    on = np.nonzero((best == i).any(1) & (W[:, i] > .004))[0]
    top = np.take_along_axis(W, best, 1).sum(1)
    for q in on:
        vg.add([int(q)], float(W[q, i] / top[q]), "REPLACE")

# Everything that is hide becomes one mesh, with its own material for the eyes
MAT = {n: bpy.data.materials.new(n) for n in ("hide", "eyes", "hair", "tack")}
for o, n in ((hide, "hide"), (ears[0], "hide"), (ears[1], "hide"), (eyes, "eyes"), (hair, "hair"), (tack, "tack")):
    o.data.materials.append(MAT[n])
with bpy.context.temp_override(object=hide, active_object=hide, selected_editable_objects=[hide, *ears, eyes], selected_objects=[hide, *ears, eyes]):
    bpy.ops.object.join()
turn = Matrix.Rotation(math.pi, 4, "Z")
for o in (hide, hair, tack):
    o.data.transform(turn)
    o.parent = rig
    o.modifiers.new("Armature", "ARMATURE").object = rig
arm.transform(turn)
bpy.context.view_layer.update()
import json
print("STEED", json.dumps({"foot": FOOT, "bit": [round(float(x), 4) for x in BIT]}))
bpy.ops.object.select_all(action="DESELECT")
for o in (rig, hide, hair, tack):
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT / "steed.glb"), use_selection=True, export_animations=False, export_materials="EXPORT", export_apply=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print("BUILT", round((OUT / "steed.glb").stat().st_size / 1e6, 2), "MB")

if LOOK:
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.show_cavity = True
    sc.display.shading.color_type = "MATERIAL"
    for n, c in {"hide": (.42, .25, .15, 1), "eyes": (.02, .02, .02, 1), "hair": (.08, .06, .05, 1), "tack": (.35, .12, .10, 1)}.items():
        MAT[n].diffuse_color = c
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = 1100, 900
    look = Path(skel.TOOLS) / "steed"
    look.mkdir(exist_ok=True)
    for name, at_, from_, lens, harness in (("side", (0, -.22, 1.05), (4.6, -.22, 1.25), 50, 1), ("bare", (0, -.22, 1.05), (4.6, -.22, 1.25), 50, 0), ("front", (0, -.3, 1.10), (2.3, -4.2, 1.5), 50, 1), ("back", (0, .2, 1.05), (2.6, 3.8, 1.6), 50, 0), ("face", (0, -1.2, 1.76), (1.15, -1.95, 1.85), 50, 1), ("legs", (0, -.1, .45), (2.6, -.9, .6), 50, 0)):
        tack.hide_render = not harness
        cam.location = from_
        cam.data.lens = lens
        cam.rotation_euler = (Vector(at_) - Vector(from_)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = str(look / f"{name}.png")
        bpy.ops.render.render(write_still=True)
