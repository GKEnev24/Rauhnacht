"""The clerk's eight drawings: photographs of the places, turned into pen and ink on old paper, with a cross where he dug.

  godot --path game --resolution 1440x900 -- --sandbox --mission=6 --sheets --draw --shots=raw/      takes the pictures and marks.json
  python tools/make_sheets.py raw/                                                       writes game/assets/land/sheet_N.jpg
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

OUT = Path(__file__).resolve().parent.parent / "game" / "assets" / "land"
W, H = 1168, 760
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def smooth(rng, s, amp):
    n = nd.gaussian_filter(rng.standard_normal((H, W)), s)
    return n / n.std() * amp


def draw(i, raw, mark):
    rng = np.random.default_rng(1640 + i)
    im = Image.open(raw).convert("RGB")
    k = max(W / im.width, H / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    dx, dy = (im.width - W) // 2, (im.height - H) // 2
    a = np.asarray(im.crop((dx, dy, dx + W, dy + H)), float) / 255
    g = nd.gaussian_filter(a @ [.3, .59, .11], .8)
    y, x = np.mgrid[0:H, 0:W].astype(float)
    # A hand is not a ruler
    g = nd.map_coordinates(g, [y + smooth(rng, 26, 1.6), x + smooth(rng, 26, 1.6)], order=1, mode="nearest")
    local = g - nd.gaussian_filter(g, 26)
    g = np.clip(.5 + (g - np.median(g)) * .9 + local * .5, 0, 1)
    # Outlines: where it is darker than what lies round it, thick and thin
    line = np.maximum(step(.006, .032, nd.gaussian_filter(g, 3.0) - nd.gaussian_filter(g, 1.0)), .8 * step(.012, .05, nd.gaussian_filter(g, 6.5) - nd.gaussian_filter(g, 2.4)))
    # Shadows are hatched, the deeper the more ways
    dark = nd.gaussian_filter(g, 2.0)
    wob = smooth(rng, 40, 5.0)
    ink = line * .85
    for ang, gap, lim in ((.72, 7.0, .40), (-.55, 7.5, .30), (.10, 6.5, .20)):
        s = (x * np.sin(ang) + y * np.cos(ang) + wob) / gap
        stroke = step(.30, .12, np.abs(s - np.round(s)))
        ink = np.maximum(ink, stroke * step(lim + .05, lim - .06, dark) * .62)
    ink *= .72 + .28 * step(-1.2, .8, smooth(rng, 5, 1.0))
    # The drawing stops before the paper does
    edge = np.minimum(np.minimum(x, W - x), np.minimum(y, H - y)) + smooth(rng, 18, 12)
    ink *= step(34, 78, edge)
    # The cross, in another ink
    mx, my = mark[0] * im.width - dx, mark[1] * im.height - dy
    red = np.zeros((H, W))
    for ang in (.70, -.82):
        u, v = (x - mx) * np.cos(ang) + (y - my) * np.sin(ang), -(x - mx) * np.sin(ang) + (y - my) * np.cos(ang)
        red = np.maximum(red, step(4.6, 2.2, np.abs(v + 1.2 * np.sin(u * .12))) * step(25, 20, np.abs(u)))
    paper = np.array([.80, .70, .52]) * (1 + smooth(rng, 60, .035) + smooth(rng, 2, .012))[..., None]
    paper *= (1 - .32 * step(60, 0, np.minimum(np.minimum(x, W - x), np.minimum(y, H - y)) + smooth(rng, 14, 9)))[..., None]
    for f in (W * .335, W * .668):  # it has been folded twice
        paper *= (1 - .13 * np.exp(-((x - f) / 2.4) ** 2) + .05 * np.exp(-((x - f - 6) / 4) ** 2))[..., None]
    c = paper * (1 - ink[..., None]) + np.array([.13, .085, .05]) * ink[..., None]
    c = c * (1 - .9 * red[..., None]) + np.array([.42, .07, .04]) * .9 * red[..., None]
    Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1")).save(OUT / f"sheet_{i}.jpg", quality=84)
    print("SHEET", i, round(mx), round(my), (OUT / f"sheet_{i}.jpg").stat().st_size // 1024, "KB")


if __name__ == "__main__":
    raw = Path(sys.argv[1])
    for k, m in json.loads((raw / "marks.json").read_text()).items():
        draw(int(k), raw / f"raw_{k}.jpg", m)
