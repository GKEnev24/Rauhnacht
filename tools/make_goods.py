"""Ink and brush for the pictures of all things he can carry: takes the raw ones that tools/blender/goods.py renders and writes game/assets/goods/<name>.png.

python tools/make_goods.py <folder with the raw pictures>
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter

OUT = Path(__file__).resolve().parent.parent / "game/assets/goods"
SIZE = 256
INK = np.array([18, 26, 38], "f4")  # blue, green, red


def brush(c, r=4):
    """Each point takes the calmest of the four corners round it: flat strokes with clean edges."""
    k = (r + 1, r + 1)
    best, out = None, np.zeros_like(c)
    for ax, ay in ((0, 0), (r, 0), (0, r), (r, r)):
        m = cv2.blur(c, k, anchor=(ax, ay), borderType=cv2.BORDER_REPLICATE)
        s = (cv2.blur(c * c, k, anchor=(ax, ay), borderType=cv2.BORDER_REPLICATE) - m * m).sum(2)
        if best is None:
            best, out = s, m
        else:
            out = np.where((s < best)[..., None], m, out)
            best = np.minimum(best, s)
    return out


def finish(path):
    im = cv2.imread(str(path), cv2.IMREAD_UNCHANGED).astype("f4")
    a, c = im[..., 3] / 255, im[..., :3]

    pad = 14
    c = cv2.copyMakeBorder(c, pad, pad, pad, pad, cv2.BORDER_CONSTANT)
    a = cv2.copyMakeBorder(a, pad, pad, pad, pad, cv2.BORDER_CONSTANT)
    # Colour runs out under the edge, so that no dark rim comes from the clear ground
    i = distance_transform_edt(a < .6, return_distances=False, return_indices=True)
    c = c[i[0], i[1]]
    c = c * .35 + brush(c) * .65
    # Lights and darks further apart, colours fuller
    l = c.mean(2, keepdims=True)
    inside = a > .6
    lo, hi = np.percentile(l[inside], [2, 98])
    aim = np.clip((l - lo) / max(hi - lo, 60), 0, 1)
    aim = (aim * .75 + (aim * aim * (3 - 2 * aim)) * .25) * 214 + 20
    c = c * (.35 + .65 * aim / np.maximum(l, 6))
    l = c.mean(2, keepdims=True)
    c = l + (c - l) * 1.16
    # Ink where one thing ends and the next begins
    soft = gaussian_filter(np.clip(c, 0, 255).mean(2), 1.6)
    line = np.clip((gaussian_filter(soft, 5) - soft - 13) / 30, 0, 1) * .55
    c = c * (1 - line[..., None]) + INK * line[..., None]
    # And a pen line round it all, thicker on the side of the shade
    out = distance_transform_edt(a < .5)
    away = gaussian_filter(np.pad(a, 6)[:-12, :-12], 3)
    rim = np.clip(6.2 + 2.2 * away - out, 0, 1)
    body = np.clip(a, 0, 1)[..., None]
    c = np.clip(c, 0, 255) * body + INK * (1 - body)
    alpha = np.maximum(a, rim)
    s = cv2.resize(np.dstack([c * alpha[..., None], alpha * 255]), (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    k = np.maximum(s[..., 3:] / 255, 1e-3)
    s[..., :3] = np.where(s[..., 3:] > 0, s[..., :3] / k, INK)
    cv2.imwrite(str(OUT / path.name), np.clip(s, 0, 255).astype("u1"), [cv2.IMWRITE_PNG_COMPRESSION, 9])


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(finish, sorted(Path(sys.argv[1]).glob("*.png"))))
    print(len(list(OUT.glob("*.png"))), "pictures")
