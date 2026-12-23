"""Paints what a face needs when seen close, in real millimetres on the common head: pores, creases of age, lip lines, veins, freckles, stubble.
Every body shares one texture layout, so one set of maps serves all. The strength is chosen per person in skin.gdshader.

tools/blender/facegeo.npz holds the head the maps are laid out on (points, texture layout, triangles of the MakeHuman base mesh).
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/assets/materials"
N = 2048
U0, U1, V0, V1 = .70, 1.0, .335, .695 # the part of the layout that is the face; skin.gdshader has the same numbers
rng = np.random.default_rng(12)
g = np.load(ROOT / "tools/blender/facegeo.npz")
co, uv, T, L = g["co"] * 1000, g["uv"].copy(), g["T"], g["L"]
uv[:, 1] = 1 - uv[:, 1]
px = np.stack([(uv[:, 0] - U0) / (U1 - U0), (uv[:, 1] - V0) / (V1 - V0)], 1) * N

# Where each texel lies on the head
P = np.full((N, N, 3), np.nan, "f4")
for t, l in zip(T, L):
    q = px[l]
    a, b = np.floor(q.min(0)).astype(int) - 1, np.ceil(q.max(0)).astype(int) + 1
    if b.min() < 0 or a.max() >= N or (q[:, 0] < -200).any():
        continue
    a, b = a.clip(0, N - 1), b.clip(1, N)
    X, Y = np.meshgrid(np.arange(a[0], b[0]) + .5, np.arange(a[1], b[1]) + .5)
    m = np.array([[q[1, 0] - q[0, 0], q[2, 0] - q[0, 0]], [q[1, 1] - q[0, 1], q[2, 1] - q[0, 1]]])
    if abs(np.linalg.det(m)) < 1e-6:
        continue
    w = np.linalg.inv(m) @ np.stack([X.ravel() - q[0, 0], Y.ravel() - q[0, 1]])
    k = (w[0] > -.02) & (w[1] > -.02) & (w.sum(0) < 1.02)
    p = co[t[0]] * (1 - w[0] - w[1])[:, None] + co[t[1]] * w[0][:, None] + co[t[2]] * w[1][:, None]
    P[Y.ravel()[k].astype(int), X.ravel()[k].astype(int)] = p[k]
on = ~np.isnan(P[..., 0])
P = np.where(on[..., None], P, 0)
su = gaussian_filter(np.linalg.norm(np.gradient(P, axis=1), axis=2), 6).clip(.05, .6)
sv = gaussian_filter(np.linalg.norm(np.gradient(P, axis=0), axis=2), 6).clip(.05, .6)
at = lambda u, v: P[int((v - V0) / (V1 - V0) * N), int((u - U0) / (U1 - U0) * N)]
eye, nose, mouth = (at(.8365, .482) + at(.8365, .554)) / 2, at(.8755, .515), (at(.9000, .516) + at(.9170, .516)) / 2
ex = abs(at(.8365, .482)[0])
print("mm per texel", np.median(su[on]), np.median(sv[on]), "eye", eye, "x", ex, "nose", nose, "mouth", mouth)
x, y, z = P[..., 0], P[..., 1], P[..., 2]
ax = np.abs(x)


def noise(mm, seed):
    """Smooth noise in the space of the head, so that nothing is stretched by the layout. Roughly -1..1."""
    r = np.random.default_rng(seed).normal(0, 1, (64, 64, 64)).astype("f4")
    r = gaussian_filter(r, .8, mode="wrap")
    r /= r.std() * 2
    out = np.zeros((N, N), "f4")
    out[on] = map_coordinates(r, P[on].T[::-1] / mm, order=1, mode="grid-wrap")
    return out


def line(pts, width, seed):
    """A crease along points given as seen from the front (side, height): 0..1, uneven in depth as creases are."""
    pts = np.array(pts, "f4")
    out = np.zeros((N, N), "f4")
    lo, hi = pts.min(0) - 5 * width, pts.max(0) + 5 * width
    k = on & (x > lo[0]) & (x < hi[0]) & (z > lo[1]) & (z < hi[1]) & (y < eye[1] + 75)
    q, best = np.stack([x[k], z[k]], -1), 0
    ln = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        d = b - a
        t = ((q - a) @ d / (d @ d)).clip(0, 1)
        r = np.linalg.norm(q - a - d * t[..., None], axis=-1)
        s = (ln[i] + t * (ln[i + 1] - ln[i])) / ln[-1]
        fade = np.clip(np.minimum(s, 1 - s) * 5, 0, 1) ** .7
        w = width * (.55 + .45 * fade)
        best = np.maximum(best, np.exp(-(r / w) ** 1.5) * fade)
    out[k] = best
    return out * uneven


def curve(f, a, b, n=40):
    return [(t, f(t)) for t in np.linspace(a, b, n)]


wave = lambda k: (lambda t: 1.0 * np.sin(t * .085 + k * 2.1) + .35 * np.sin(t * .23 + k))
uneven = np.clip(.75 + .5 * noise(6, 20), .1, 1.1)
# --- creases of age
age = np.zeros((N, N), "f4")
for k, (h, w, d) in enumerate([(27, 34, .35), (34, 44, .75), (41.5, 44, .85), (49, 36, .6), (56, 26, .3)]):
    f = wave(k)
    age += d * line(curve(lambda t: eye[2] + h + f(t) - 5 * (t / 46) ** 2 + 3 * np.exp(-(t / 11) ** 2) * -1, -w + 4 * np.sin(k * 3), w - 5 * np.cos(k * 2)), 1.05, 20 + k)
for s in (-1, 1):
    age += .95 * line([(s * 6.5, eye[2] + 7), (s * 8.5, eye[2] + 15), (s * 7.5, eye[2] + 26)], 1.1, 30 + s)
    age += .4 * line([(s * 13, eye[2] + 12), (s * 14, eye[2] + 20)], .9, 32 + s)
    o = ex + 17.5
    for k, (dz, ez) in enumerate([(4, 15), (1.5, 7), (-1.5, -2), (-4.5, -11), (-7.5, -18)]):
        age += (.7, .95, 1.0, .8, .5)[k] * line([(s * (o + 1), eye[2] + dz), (s * (o + 9), eye[2] + (dz + ez) / 2 + 1), (s * (o + 18 - abs(k - 2) * 2), eye[2] + ez)], .8, 40 + k + 7 * s)
    for k in range(4):
        r = 11.5 + 3.4 * k
        age += (.7, .8, 1.0, .45)[k] * line([(s * (ex - 15 * np.cos(a)), eye[2] - 1 - r * np.sin(a) * .95) for a in np.linspace(.25, 2.5 - .1 * k, 12)], .8 + .15 * k, 50 + k + 9 * s)
    # from the wing of the nose past the corner of the mouth
    age += 1.7 * line([(s * 18, nose[2] + 7), (s * 23, nose[2] - 2), (s * 29, nose[2] - 13), (s * 33, mouth[2] + 1), (s * 33.5, mouth[2] - 6)], 1.8, 60 + s)
    age += .8 * line([(s * 28, mouth[2] - 3), (s * 30, mouth[2] - 12), (s * 29, mouth[2] - 21)], 1.4, 62 + s)
    age += .45 * line([(s * 38, mouth[2] + 9), (s * 42, mouth[2] - 2), (s * 41, mouth[2] - 13)], 1.2, 64 + s)
age += .6 * line(curve(lambda t: mouth[2] - 17 - 2 * (t / 14) ** 2 + 2, -15, 15), 1.6, 66)
lips = np.exp(-((ax / 27) ** 4)) * np.exp(-(((z - mouth[2]) / 9) ** 4)) * (y < nose[1] + 45)
# --- the fine structure of skin
ij = np.stack(np.mgrid[0:N, 0:N], -1).reshape(-1, 2)[on.ravel()] + .5
mmp = P[on]
flat = np.stack([ij[:, 0] * np.median(sv[on]), ij[:, 1] * np.median(su[on])], 1)


def cells(step):
    """Distances to the two nearest points of a scatter with this mean spacing, in units of the spacing."""
    hi = flat.max(0)
    n = int(hi[0] * hi[1] / step ** 2)
    k = cKDTree(rng.random((n, 2)) * hi)
    d, i = k.query(flat, k=2, workers=-1)
    a, b, c = (np.zeros((N, N), "f4") for _ in range(3))
    a[on], b[on], c[on] = d[:, 0] / step, d[:, 1] / step, (i[:, 0] * 7919 % 1000) / 1000
    return a, b, c


near = lambda cx, cz, rx, rz: np.exp(-((ax - cx) / rx) ** 2 - ((z - cz) / rz) ** 2) * (y < eye[1] + 60)
big = np.clip(near(0, nose[2] + 6, 17, 15) + .85 * near(24, nose[2] + 4, 16, 17) + .45 * near(0, eye[2] + 38, 30, 20) + .6 * near(0, mouth[2] - 24, 16, 9), 0, 1)
a, b, c = cells(1.25)
pore = np.exp(-(a / .21) ** 2) * (.35 + .65 * c)
a2, b2, _ = cells(.62)
hatch = np.clip((b2 - a2) * 2.2, 0, 1)
soft = np.clip(1 - .8 * lips - near(ex, eye[2], 15, 7), 0, 1)
fine = -.085 * pore * (.35 + 1.1 * big) * soft - .020 * (1 - hatch) * (1 - .6 * lips) + .030 * noise(1.6, 5) * soft + .05 * noise(5, 6)
# lines across the lips
fine += lips * (-.13 * np.clip(np.sin(x * 2.9 + 1.6 * noise(7, 9) + .05 * x * x * .2) - .1, 0, 1) ** 1.5 * (.6 + .4 * noise(9, 10)))
fine -= .16 * line([(-24, mouth[2] + .2), (-10, mouth[2] + .4), (0, mouth[2] - .3), (10, mouth[2] + .4), (24, mouth[2] + .2)], .9, 70)
fine[~on] = 0
age[~on] = 0
age_h = -.42 * age.clip(0, 2.2) + .12 * gaussian_filter(age, 14)


def normal(h):
    s = gaussian_filter(h, .7)
    gx, gy = np.gradient(s, axis=1) / su, np.gradient(s, axis=0) / sv
    return .5 - gx * .5, .5 + gy * .5


def cavity(h, r):
    return .5 + (h - gaussian_filter(h, r)) * 3.0


def save(name, *ch):
    Image.fromarray((np.dstack(ch).clip(0, 1) * 255).astype("u1")).save(OUT / name, quality=94)


save("face_fine_n.jpg", *normal(fine), cavity(fine, 5))
save("face_age_n.jpg", *normal(age_h), cavity(age_h, 12))
# --- colour: blood, freckles, stubble
veins = np.clip(1 - np.abs(noise(4.2, 11) + .5 * noise(1.9, 12)) * 7, 0, 1) * np.clip(noise(12, 13) + .3, 0, 1)
blood = .45 + .16 * noise(7, 14) + .10 * noise(2.2, 15) + .28 * veins * near(21, nose[2] + 5, 16, 14) + .22 * near(0, nose[2] + 2, 11, 9)
fa, _, fc = cells(4.4)
spots = np.exp(-(fa / (.10 + .13 * fc)) ** 4) * (fc > .45) * np.clip(.7 + .5 * noise(20, 16), 0, 1)
brown = .45 + .18 * noise(10, 17) + .10 * noise(3, 18)
sa, _, sc = cells(.82)
# Only where a beard grows: lip, chin, jaw and a hand's breadth down the throat
grows = np.clip((mouth[2] + 10 + np.clip(ax - 26, 0, 60) * .75 - z) / 7, 0, 1) * (1 - np.clip(lips * 1.6, 0, 1)) * np.clip((z - mouth[2] + 78) / 20, 0, 1) * np.clip((eye[1] + 105 - y) / 15, 0, 1)
stub = grows * np.exp(-(sa / .17) ** 2) * (.4 + .6 * sc)
save("face_tone.jpg", blood, np.clip(brown + .5 * spots, 0, 1), stub)
