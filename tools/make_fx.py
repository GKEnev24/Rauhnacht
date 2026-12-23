"""Pictures for effects: breaking ground, and the filmed fires of tools/blender/fire.py laid out as one sheet.

python tools/make_fx.py
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "game" / "assets" / "fx"
OUT.mkdir(parents=True, exist_ok=True)


def noise(rng, n, cell):
    g = rng.normal(0, 1, (n // cell + 4,) * 2)
    return zoom(g, cell, order=3)[cell:cell + n, cell:cell + n]


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ground():
    """Earth about to burst: plates of it heaving, dark cracks between them, and the glow that comes up through the cracks."""
    n = 512
    rng = np.random.default_rng(4)
    y, x = (np.mgrid[0:n, 0:n] + .5) / n * 2 - 1
    wx, wy = x + noise(rng, n, 48) * .035 + noise(rng, n, 12) * .008, y + noise(rng, n, 48) * .035 + noise(rng, n, 12) * .008
    r = np.hypot(wx, wy)
    # smaller plates towards the middle
    a, k = rng.random(170) * 2 * np.pi, rng.random(170) ** .75 * 1.15
    d, _ = cKDTree(np.stack([np.cos(a) * k, np.sin(a) * k], 1)).query(np.stack([wx.ravel(), wy.ravel()], 1), k=2)
    edge = (d[:, 1] - d[:, 0]).reshape(n, n)
    inside = smooth(1.0, .80, r + noise(rng, n, 24) * .05)
    width = .007 + .013 * (1 - r).clip(0, 1) + np.clip(noise(rng, n, 32), -1, 1) * .0025
    crack = smooth(width, width * .25, edge) * inside
    wide = smooth(width * 3.2, width * .6, edge) * inside
    dust = gaussian_filter(inside, 6) * (.20 + .16 * np.clip(noise(rng, n, 20), -1, 1.5))
    rim = np.exp(-((r - .86) / .06) ** 2) * (.45 + .35 * noise(rng, n, 16)).clip(0, 1)
    alpha = np.clip(np.maximum.reduce([wide * .85, dust, rim * .6]), 0, .92)
    tone = np.array([.055, .042, .036])
    im = np.dstack([np.broadcast_to(tone, (n, n, 3)) * (.7 + .6 * (1 - wide))[..., None], alpha])
    Image.fromarray((im.clip(0, 1) * 255).astype("u1"), "RGBA").save(OUT / "burst_c.png")
    heat = crack * (.35 + .65 * smooth(.95, .15, r)) + gaussian_filter(crack, 5) * .35
    Image.fromarray((np.dstack([heat] * 3).clip(0, 1) * 255).astype("u1")).save(OUT / "burst_e.png")


def fires():
    """64 frames, 8 by 8. Red: a torch. Green: a wood fire. The last frames melt into the first."""
    W, H = 256, 512
    sheet = np.zeros((H * 8, W * 8, 3), "f4")
    for c, what in enumerate(("torch", "pyre")):
        files = sorted((ROOT / ".tools" / "tmp" / f"fire2_{what}").glob("f_*.png"))
        assert len(files) >= 80, f"{what}: run tools/blender/fire.py first"
        f = np.stack([np.asarray(Image.open(p), "f4") / 65535 for p in files[:80]])
        for i in range(16):
            k = i / 16
            f[i] = f[i] * k + f[64 + i] * (1 - k)
        f = f[:64]
        # only as much of the picture as the flame needs
        w = {"torch": 136, "pyre": 184}[what]
        f = f[:, H - 2 * w - 2:H - 2, (W - w) // 2:(W + w) // 2]
        f = np.stack([zoom(g, (H / (2 * w), W / w), order=1) for g in f])
        # nothing may be cut off by the edge of its frame
        u, v = np.abs(np.linspace(-1, 1, W)), np.linspace(1, 0, H)
        f *= smooth(1.0, .86, u)[None, None] * (smooth(1.0, .90, v) * smooth(-.005, .05, v))[None, :, None]
        f = np.clip(f / np.percentile(f.max((1, 2)), 50), 0, 1) ** .8
        for i in range(64):
            y, x = i // 8 * H, i % 8 * W
            sheet[y:y + H, x:x + W, c] = f[i]
        print(what, "height used", round(float((f.mean(0).max(1) > .08).mean()), 2), "width", round(float((f.mean(0).max(0) > .08).mean()), 2))
    Image.fromarray((sheet * 255).astype("u1")).save(OUT / "fire.png")


if __name__ == "__main__":
    ground()
    fires()
