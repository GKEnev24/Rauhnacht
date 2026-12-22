"""Procedurally generates every tileable PBR texture used by the game.

Each surface produces two files in game/assets/textures:
  <name>_a.png  RGB = albedo, A = roughness
  <name>_n.png  OpenGL-style tangent normal map

Run:  python tools/make_textures.py
"""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parent.parent / "game" / "assets" / "textures"
N = 1024
Y, X = np.mgrid[0:N, 0:N] / N


def norm(a):
    return (a - a.min()) / (np.ptp(a) + 1e-9)


def noise(seed, freq=4.0, falloff=1.8, stretch=(1.0, 1.0)):
    """Periodic fractal noise, made by shaping white noise in the frequency domain."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((N, N)))
    fy = np.fft.fftfreq(N, 1 / N)[:, None] * stretch[1]
    fx = np.fft.fftfreq(N, 1 / N)[None, :] * stretch[0]
    r = np.sqrt(fx**2 + fy**2)
    amp = np.where(r < 0.5, 0, 1.0 / (1.0 + (r / freq) ** 2) ** (falloff / 2 + 0.25))
    a = np.fft.ifft2(f * amp).real
    a = (a - a.mean()) / a.std()
    return np.clip(a * 0.18 + 0.5, 0, 1)


def voronoi(seed, count, jitter=0.45, aspect=1.0):
    """Periodic Voronoi on a jittered grid: distance to edge, cell id, nearest distance."""
    rng = np.random.default_rng(seed)
    nx, ny = count, int(count * aspect)
    gy, gx = np.mgrid[0:ny, 0:nx]
    px = (gx + 0.5 * (gy % 2) + 0.5 + rng.uniform(-jitter, jitter, gx.shape)) / nx
    py = (gy + 0.5 + rng.uniform(-jitter, jitter, gx.shape)) / ny
    pts = np.stack([px.ravel() % 1, py.ravel() % 1], 1)
    tiled = np.concatenate([pts + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    ids = np.tile(np.arange(len(pts)), 9)
    scale = np.array([nx, ny])
    d, i = cKDTree(tiled * scale).query(np.stack([X.ravel(), Y.ravel()], 1) * scale, k=2)
    return (d[:, 1] - d[:, 0]).reshape(N, N), ids[i[:, 0]].reshape(N, N), d[:, 0].reshape(N, N)


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(t, *cols):
    t = np.clip(t, 0, 1)[..., None] * (len(cols) - 1)
    c = np.array(cols, float)
    i = np.clip(t.astype(int), 0, len(cols) - 2)
    return c[i[..., 0]] * (1 - (t - i)) + c[i[..., 0] + 1] * (t - i)


def save(name, height, albedo, rough, strength=6.0):
    OUT.mkdir(parents=True, exist_ok=True)
    h = gaussian_filter(height, 0.7, mode="wrap") * strength * N / 256
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).round().astype("u1")).save(OUT / f"{name}_n.png")
    rgba = np.dstack([np.clip(albedo, 0, 1), np.clip(rough, 0.03, 1)])
    Image.fromarray((rgba * 255).round().astype("u1")).save(OUT / f"{name}_a.png")
    return name


# Wood grain runs along V. ---------------------------------------------------
def wood():
    warp = noise(1, 2) * 0.10
    g = noise(2, 26, 1.4, (1, 14))
    rings = 0.5 + 0.5 * np.sin((X + warp) * np.pi * 2 * 9 + noise(3, 3, 2, (1, 5)) * 9)
    h = g * 0.65 + rings * 0.35
    col = ramp(h, (0.20, 0.115, 0.065), (0.36, 0.215, 0.125), (0.50, 0.325, 0.20))
    return save("wood", h, col * (0.85 + 0.3 * noise(4, 3))[..., None], 0.62 + 0.25 * (1 - h), 2.2)


def planks():
    rows = 6
    k = np.floor(X * rows).astype(int)
    u = X * rows - k
    offs = np.random.default_rng(5).random(rows)
    ends = np.abs(((Y + offs[k]) % 1) - 0.5)
    gap = np.minimum(smooth(np.minimum(u, 1 - u), 0.012, 0.05), smooth(ends, 0.002, 0.007))
    g = noise(6, 30, 1.4, (1, 16))
    rings = 0.5 + 0.5 * np.sin(u * 14 + offs[k] * 20 + noise(7, 3, 2, (1, 4)) * 10)
    h = g * 0.5 + rings * 0.25
    tone = 0.75 + 0.45 * offs[k]
    col = ramp(h * 1.3, (0.19, 0.11, 0.065), (0.34, 0.21, 0.13), (0.45, 0.30, 0.19)) * tone[..., None]
    return save("planks", h * 0.35 + gap, col * (0.25 + 0.75 * gap)[..., None], 0.72 + 0.2 * (1 - h), 3.0)


def stone():
    e, i, _ = voronoi(8, 7, 0.32, 1.3)
    e = e + (noise(9, 16) - 0.5) * 0.16
    body = smooth(e, 0.05, 0.28)
    r = np.random.default_rng(10).random((i.max() + 1, 2))
    fine = noise(11, 40, 1.2)
    h = body * (0.75 + 0.25 * r[i, 0]) + fine * 0.22
    col = ramp(r[i, 0] * 0.7 + fine * 0.3, (0.27, 0.27, 0.30), (0.40, 0.385, 0.38), (0.52, 0.48, 0.44))
    col = col * body[..., None] + np.array([0.17, 0.165, 0.17]) * (1 - body[..., None])
    return save("stone", h, col * (0.8 + 0.4 * noise(12, 6))[..., None], 0.78 + 0.18 * (1 - body), 5.0)


def plaster():
    b, f = noise(13, 5), noise(14, 60, 1.0)
    h = b * 0.5 + f * 0.35
    col = ramp(b * 0.75 + f * 0.25, (0.62, 0.55, 0.45), (0.80, 0.73, 0.62), (0.88, 0.83, 0.73))
    return save("plaster", h, col, 0.88 + 0.1 * f, 1.6)


def shingles():
    rows, cols = 10, 8
    r = np.floor(Y * rows).astype(int)
    v = Y * rows - r
    sx = X * cols + 0.5 * (r % 2)
    c = np.floor(sx).astype(int) % cols
    u = sx - np.floor(sx)
    rnd = np.random.default_rng(15).random((rows, cols, 2))
    tone = rnd[r, c, 0]
    edge = smooth(np.minimum(u, 1 - u), 0.01, 0.06) * smooth(v, 0.0, 0.05)
    lip = (1 - v) * 0.55 + 0.25 * rnd[r, c, 1]
    f = noise(16, 24, 1.3, (1, 5))
    col = ramp(tone * 0.7 + f * 0.4, (0.20, 0.10, 0.085), (0.34, 0.17, 0.13), (0.45, 0.26, 0.19))
    return save("shingles", lip * edge + f * 0.16, col * (0.35 + 0.65 * edge)[..., None], 0.8 + 0.12 * f, 6.0)


def bark():
    w = noise(17, 5) * 0.12
    ridge = np.abs(noise(18, 11, 1.7, (1, 5)) - 0.5 + (w - 0.06) * 0.5) * 4
    f = noise(19, 50, 1.1)
    h = np.clip(ridge, 0, 1) * 0.8 + f * 0.25
    return save("bark", h, ramp(h, (0.105, 0.075, 0.06), (0.24, 0.175, 0.135), (0.37, 0.29, 0.235)), 0.9 - 0.08 * f, 5.0)


def needles():
    h = np.zeros((N, N))
    for s, sh in ((20, 0.6), (21, -0.6), (22, 0.0)):
        n = noise(s, 40, 1.0, (1, 9))
        # A sinusoidal shear wraps, so the texture stays seamless.
        roll = np.rint(np.sin(Y * np.pi * 2) * sh * 60).astype(int)
        h = np.maximum(h, n[np.arange(N)[:, None], (np.arange(N)[None] + roll) % N])
    h = norm(h)
    col = ramp(h, (0.018, 0.055, 0.042), (0.055, 0.135, 0.085), (0.135, 0.245, 0.135))
    return save("needles", h, col * (0.8 + 0.4 * noise(23, 4))[..., None], 0.75 + 0.2 * (1 - h), 5.0)


def rock():
    a = np.abs(noise(24, 5, 1.6) - 0.5) * 2
    b = np.abs(noise(25, 14, 1.4) - 0.5) * 2
    strata = 0.5 + 0.5 * np.sin(Y * np.pi * 2 * 7 + noise(26, 3) * 10)
    h = a * 0.9 + b * 0.5 + strata * 0.18
    return save("rock", h, ramp(norm(h), (0.15, 0.155, 0.185), (0.31, 0.31, 0.34), (0.45, 0.435, 0.44)), 0.86 - 0.1 * b, 5.0)


def snow():
    h = noise(27, 5, 1.9) * 0.8 + noise(28, 70, 0.9) * 0.10
    col = ramp(noise(29, 6), (0.80, 0.86, 0.95), (0.92, 0.95, 0.99))
    return save("snow", h, col, 0.72 + 0.2 * noise(30, 60, 0.8), 2.2)


def packed():
    """Trodden path snow: pressed, dirty and lumpy."""
    e, _, d = voronoi(31, 13, 0.48)
    h = noise(32, 14) * 0.7 + smooth(d, 0.1, 0.6) * 0.18
    col = ramp(noise(33, 9) * 0.7 + h * 0.4, (0.44, 0.44, 0.49), (0.66, 0.69, 0.76), (0.82, 0.85, 0.91))
    return save("packed", h, col, 0.62 + 0.25 * h, 3.2)


def ice():
    warp = [(noise(s, 5) - 0.5) * 0.1 for s in (34, 35)]
    cracks = np.zeros((N, N))
    for s, c, w, k in ((36, 4, 0.022, 1.0), (37, 9, 0.02, 0.45)):
        e, _, _ = voronoi(s, c, 0.49)
        ix = ((X + warp[0]) % 1 * N).astype(int) % N
        iy = ((Y + warp[1]) % 1 * N).astype(int) % N
        cracks = np.maximum(cracks, k * (1 - smooth(e[iy, ix], 0, w * c / 4)))
    cloud = noise(38, 5)
    col = ramp(cloud, (0.07, 0.17, 0.26), (0.17, 0.33, 0.43), (0.42, 0.58, 0.67))
    col = col + cracks[..., None] * np.array([0.38, 0.42, 0.44])
    return save("ice", cloud * 0.15 - cracks * 0.18, col, 0.10 + 0.28 * norm(cloud) + cracks * 0.3, 1.6)


# Fabrics are neutral so materials can tint them. ----------------------------
def knit():
    n = 24
    u, v = X * n % 1, Y * n % 1
    side = np.abs(u - 0.5) * 2
    vv = (v + side * 0.55) % 1
    h = np.sqrt(np.clip(1 - (2 * vv - 1) ** 2, 0, 1)) * np.sin(np.pi * np.clip(side, 0, 1)) ** 0.6
    h = h * 0.85 + noise(39, 90, 0.8) * 0.2
    c = 0.52 + 0.44 * norm(h)
    return save("knit", h, np.repeat(c[..., None], 3, -1), 0.95 - 0.05 * h, 2.4)


def cloth():
    n = 64
    a = np.sin(X * np.pi * 2 * n) * 0.5 + 0.5
    b = np.sin(Y * np.pi * 2 * n) * 0.5 + 0.5
    chk = ((np.floor(X * n) + np.floor(Y * n)) % 2)
    h = np.where(chk > 0, a, b) * 0.35 + noise(40, 8) * 0.5
    c = 0.72 + 0.26 * norm(h) * (0.8 + 0.4 * noise(41, 4))
    return save("cloth", h, np.repeat(c[..., None], 3, -1), 0.9 + 0.05 * h, 1.2)


def metal():
    s, b = noise(42, 40, 1.0, (1, 10)), noise(43, 7)
    c = 0.62 + 0.3 * b + 0.12 * (s - 0.5)
    return save("metal", s * 0.4 + b * 0.5, np.repeat(c[..., None], 3, -1), 0.28 + 0.4 * b, 0.9)


ALL = [wood, planks, stone, plaster, shingles, bark, needles, rock, snow, packed, ice, knit, cloth, metal]


def _run(i):
    return ALL[i]()


if __name__ == "__main__":
    with ProcessPoolExecutor(6) as ex:
        for name in ex.map(_run, range(len(ALL))):
            print("texture", name)
