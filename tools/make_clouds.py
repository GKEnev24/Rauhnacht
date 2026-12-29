"""The clouds over what he has not seen of the map, by the pen of an illuminator: game/assets/land/clouds.png.

Six of them on one sheet, three across. Above, those for the depth of the unknown: great scrolls that curl into themselves. Below, the
ones for its edge, heaps of smaller curls. Each has a hem of shells, and covers without a gap the oval that world/fog.gd counts as
under it: CORE of the width and of the height of its picture. Grey only: clouds.gdshader gives them their colour.
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "game/assets/land/clouds.png")
W, H, F, CORE = 1536, 960, 2, .82
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def head(tone, cover, x, y, r, turns, flip=1, start=0.0, body=1.0):
    """A curl: ink round it, flat paint, a line that winds into it with shade under each fold, and fine strokes away from the light.
    Without turns it is a shell with two arcs in it."""
    pad = 8
    x0, x1, y0, y1 = (int(v) for v in (max(x - r - pad, 0), min(x + r + pad, W * F), max(y - r - pad, 0), min(y + r + pad, H * F)))
    yy, xx = np.mgrid[y0:y1, x0:x1].astype("f4")
    dx, dy = (xx - x) / r, (yy - y) / r
    d = np.hypot(dx, dy)
    away = dx * .5 + dy * .86
    pen = max(1.9 * F, min(r * .030, 4.2 * F))
    t = body * (.88 - .09 * away)
    fine = step(.45, .95, np.sin(d * r / F * .95 + np.sin(np.arctan2(dy, dx) * 3 + x)))
    t = t * (1 - .15 * fine * step(-.1, .7, away))
    if turns:
        a = np.arctan2(dy, dx * flip)
        for k in range(int(turns) + 2):
            u = (np.mod(a - start, 2 * np.pi) + 2 * np.pi * k) / (2 * np.pi * turns)
            line = np.clip(1 - u, 0, 1) ** .85 * .96 + .09
            on = step(1.03, .97, u)
            inside = (line - d) * r
            t = t * (1 - .30 * on * (inside > 0) * step(min(r * .24, 34 * F), 0, inside))
            t = t * (1 - .70 * on * np.clip(1 - (np.abs(inside) - pen * (.62 - .30 * np.clip(u, 0, 1))), 0, 1))
    else:
        for q in (.46, .74):
            t = t * (1 - .48 * np.clip(1 - (np.abs(np.hypot(dx, dy - .75) - q * 1.6) * r - pen * .3), 0, 1))
    t = t * (1 - .76 * np.clip((d - 1) * r + pen + .5, 0, 1))
    over = np.clip((1 - d) * r + .5, 0, 1)
    b = (slice(y0, y1), slice(x0, x1))
    tone[b] = tone[b] * (1 - over) + t * over
    cover[b] = np.maximum(cover[b], over)


def cloud(size, seed):
    """Curls from the back to the front within an oval, the larger ones behind; then the hem. size: how large the curls are."""
    global rng
    rng = np.random.default_rng(seed)
    tone, cover = np.zeros((H * F, W * F), "f4"), np.zeros((H * F, W * F), "f4")
    w, h = W * F / 2, H * F / 2
    wide, high = w * CORE, h * CORE
    yy, xx = np.ogrid[:H * F, :W * F]
    under = ((xx - w) / wide) ** 2 + ((yy - h) / high) ** 2 < 1
    tone[under], cover[under] = .50, 1
    every, big = [], h * size
    # The rim behind all others
    a = np.pi * .97
    while a < 2.04 * np.pi:
        r = h * min(size, .34) * rng.uniform(.62, .84)
        x, y = w + np.cos(a) * wide * .90, h + np.sin(a) * high * .84
        every.append((0, x, y, r))
        a += 1.12 * r / np.hypot(np.sin(a) * wide * .9, np.cos(a) * high * .84)
    rng.shuffle(every)
    rows = max(int(round(1.9 / size)), 4)
    for j in range(rows):
        v = -.62 + 1.32 * j / (rows - 1)
        half = np.sqrt(max(1 - v * v, .10))
        r0 = big * (1.05 - .45 * j / (rows - 1))
        many = max(int(round(2 * wide * half / (r0 * 1.32))), 2)
        for i in range(many):
            u = ((i + .5) / many * 2 - 1) * half
            r = r0 * rng.uniform(.80, 1.16) * (1 - .22 * abs(u))
            every.append((j, w + u * wide * 1.0, h + v * high + rng.uniform(-.10, .10) * r0, r))
    for j, x, y, r in every:
        r = min(r, x - 10, 2 * w - x - 10, y - 10)
        head(tone, cover, x, y, r, rng.uniform(1.5, 2.3) if r > h * .16 else rng.uniform(1.1, 1.5), 1 if x < w else -1, rng.uniform(-3.0, -1.4), .90 + .10 * j / (rows - 1) + rng.uniform(-.03, .03))
        # A small curl that rolls off its shoulder
        if rng.random() < .55 and r > h * .12:
            q, k = rng.uniform(-2.6, -.5), r * rng.uniform(.34, .48)
            a, b = x + np.cos(q) * r * .80, y + np.sin(q) * r * .74
            if k + 10 < min(a, 2 * w - a, b):
                head(tone, cover, a, b, k, 1.3, rng.choice([-1, 1]), rng.uniform(-3.0, -1.4), .97)
    for row, (r, out) in enumerate(((.105, .86), (.080, .955), (.058, 1.035))):
        a, stop = .10 * row - .10, np.pi - .10 * row + .10
        while a < stop:
            k = h * r * rng.uniform(.88, 1.12)
            x, y = w + np.cos(a) * wide * out, h + np.sin(a) * high * out
            head(tone, cover, x, y, min(k, 2 * w - x - 10, x - 10), 1.2 if row == 0 else 0, rng.choice([-1, 1]), rng.uniform(-3.0, -1.4), (.97, 1.0, 1.05)[row])
            a += 1.45 * k / np.hypot(np.sin(a) * wide * out, np.cos(a) * high * out)
    yy, xx = np.mgrid[:H * F, :W * F]
    assert cover[((xx / w - 1) / CORE) ** 2 + ((yy / h - 1) / CORE) ** 2 < .98].min() > .99, "a gap in the cloud"
    small = np.stack([tone * cover, cover], 2).reshape(H, F, W, F, 2).mean((1, 3))
    small[..., 0] = np.where(small[..., 1] > 0, small[..., 0] / np.maximum(small[..., 1], 1e-3), .25)
    return (np.clip(small, 0, 1) * 255).astype("u1")


if __name__ == "__main__":
    with ProcessPoolExecutor(6) as pool:
        six = list(pool.map(cloud, (.50, .42, .46, .24, .27, .22), range(12, 18)))
    sheet = np.vstack([np.hstack(six[:3]), np.hstack(six[3:])])
    Image.fromarray(np.dstack([sheet[..., 0]] * 3 + [sheet[..., 1]]), "RGBA").save(OUT, optimize=True)
