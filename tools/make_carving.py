"""Carves the frames of the menus and the display: gilded oak, parchment, cloth, shields, gold leaf, bone keys.
Run: python tools/make_carving.py            writes game/assets/carving/*.png
     python tools/make_carving.py sheet.png  also lays them all out on one picture
Nothing is painted: every piece is a relief (how high it stands above the ground) and what it is made of, lit from the upper left."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

OUT = Path(__file__).resolve().parent.parent / "game/assets/carving"
S = 3  # everything is made three times as large
MADE = {}
rng = np.random.default_rng(1648)

OAK = np.array([0.215, 0.135, 0.070])
GILT = np.array([0.66, 0.47, 0.20])
DARK = np.array([0.060, 0.042, 0.030])


def noise(h, w, sx, sy, seed=0, wrap=True):
    """Soft noise, stretched, that can be laid side by side."""
    r = np.random.default_rng(seed)
    n = nd.gaussian_filter(r.standard_normal((h, w)), (sy, sx), mode="wrap" if wrap else "reflect")
    return n / (np.abs(n).max() + 1e-9)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mask(w, h, draw):
    im = Image.new("L", (int(w * S), int(h * S)), 0)
    d = ImageDraw.Draw(im)
    draw(d, S)
    return np.asarray(im) > 127


def depth(m):
    """How far inside a shape each point lies, in pixels of the finished picture."""
    return nd.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1] / S


def dome(m, r):
    """A shape with a rounded edge."""
    t = np.clip(depth(m) / r, 0, 1)
    return np.sqrt(1 - (1 - t) ** 2)


def lit(height, color, gloss=0.5, tile=(False, False), power=22, ao=1.0):
    """The relief in the light of a lamp at the upper left. height is in pixels of the finished picture."""
    H = height * S
    mode = "wrap" if tile[0] else "nearest"
    gy = nd.correlate1d(H, [-0.5, 0, 0.5], axis=0, mode="wrap" if tile[1] else "nearest")
    gx = nd.correlate1d(H, [-0.5, 0, 0.5], axis=1, mode=mode)
    n = np.dstack([-gx, -gy, np.ones_like(H)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    L = np.array([-0.42, -0.66, 0.62])
    L /= np.linalg.norm(L)
    light = np.clip(n @ L, 0, 1)
    half = L + np.array([0, 0, 1.0])
    half /= np.linalg.norm(half)
    shine = np.clip(n @ half, 0, 1) ** power
    # What stands lower than its surroundings lies in their shade
    m = ["wrap" if tile[1] else "nearest", "wrap" if tile[0] else "nearest"]
    near = nd.gaussian_filter(height, 3.5 * S, mode=m) - height
    shade = np.clip(1.0 - 0.16 * ao * np.clip(near, 0, 5), 0.25, 1)
    c = color if color.ndim == 3 else np.broadcast_to(color, H.shape + (3,))
    gloss = gloss if np.ndim(gloss) else np.full(H.shape, gloss)
    warm = np.array([1.0, 0.90, 0.68])
    return (c * (0.26 + 1.12 * light[..., None]) * shade[..., None] + gloss[..., None] * shine[..., None] * warm * (0.35 + c * 1.3))


def save(name, rgb, alpha=None):
    a = np.ones(rgb.shape[:2]) if alpha is None else np.clip(alpha, 0, 1)
    # Colour bleeds under the edge, or it would show dark
    pre = np.dstack([np.clip(rgb, 0, 1) * a[..., None], a]).astype(np.float32)
    h, w = a.shape
    small = pre[:h // S * S, :w // S * S].reshape(h // S, S, w // S, S, 4).mean((1, 3))
    a2 = small[..., 3:4]
    out = np.where(a2 > 0.002, small[..., :3] / np.maximum(a2, 0.002), 0)
    im = np.dstack([out ** (1 / 1.0), a2[..., 0]])
    MADE[name] = Image.fromarray((np.clip(im, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def wood(h, w, along=True, seed=3):
    """Oak in brown, with its grain."""
    g = noise(h, w, 60 * S, 1.1 * S, seed) if along else noise(h, w, 1.1 * S, 60 * S, seed)
    f = noise(h, w, 9 * S, 0.5 * S, seed + 1) if along else noise(h, w, 0.5 * S, 9 * S, seed + 1)
    k = 1.0 + 0.34 * g + 0.20 * f
    return OAK * k[..., None], 0.25 * f + 0.2 * g


def gild(color, height, lo, hi, much=1.0, seed=9):
    """Gold where the relief stands high, rubbed off here and there."""
    worn = 0.5 + 0.5 * noise(*height.shape, 3 * S, 3 * S, seed)
    k = smooth(lo, hi, height) * much * (0.62 + 0.5 * worn)
    k = np.clip(k, 0, 1)[..., None]
    return color * (1 - k) + GILT * (0.86 + 0.25 * worn[..., None]) * k, k[..., 0]


def grid(w, h):
    y, x = np.mgrid[0:int(h * S), 0:int(w * S)]
    return (x + 0.5) / S, (y + 0.5) / S


def edge_profile(d, wide):
    """A moulding seen in section: d runs from its outer edge to its inner one."""
    t = d / wide
    out = 5.0 * smooth(0, 0.10, t) * (1 - smooth(0.24, 0.30, t))
    cove = 2.4 * smooth(0.30, 0.38, t) * (1 - 0.7 * np.sin(np.clip((t - 0.38) / 0.30, 0, 1) * np.pi))
    bead = 4.6 * np.sqrt(np.clip(1 - ((t - 0.80) / 0.13) ** 2, 0, 1))
    return np.maximum(np.maximum(out, np.where(t < 0.70, cove, 0)), bead)


# ---- The wall ----

def frame(name, size, wide, inner=14, corner=True):
    """Moulding round a panel, for nine pieces: empty in the middle, with its own shadow on what it holds."""
    x, y = grid(size, size)
    d = np.minimum(np.minimum(x, size - x), np.minimum(y, size - y))
    side = np.minimum(x, size - x) < np.minimum(y, size - y)
    h = edge_profile(d, wide)
    a, ga = wood(*d.shape, True, 21)
    b, gb = wood(*d.shape, False, 23)
    c = np.where(side[..., None], b, a)
    h = h + np.where(side, gb, ga) * 0.5
    if corner:
        # A little carved square over every mitre
        cx, cy = np.minimum(x, size - x), np.minimum(y, size - y)
        q = np.maximum(np.abs(cx - wide / 2), np.abs(cy - wide / 2))
        r = np.abs(cx - wide / 2) + np.abs(cy - wide / 2)
        block = 5.6 * smooth(wide / 2 + 0.5, wide / 2 - 1.0, q) - 2.4 * smooth(wide * 0.40, wide * 0.36, q) + 3.2 * np.clip(1 - r / (wide * 0.32), 0, 1)
        h = np.where(q < wide / 2 + 0.5, np.maximum(block, 0), h)
    c, k = gild(c, h, 3.4, 5.2, 0.80)
    rgb = lit(h, c, 0.10 + 0.55 * k)
    a_ = (d < wide).astype(float)
    dark = 0.62 * np.exp(-np.clip(d - wide, 0, None) / (inner * 0.42)) * (d >= wide) * smooth(wide + inner * 1.9, wide + inner * 0.8, d)
    save(name, np.where(a_[..., None] > 0, rgb, 0), np.maximum(a_, dark))


def cornice():
    """Along the top of the wall: teeth, a row of four-leaved flowers in rings, mouldings. Sets side by side."""
    w, h = 336, 84
    x, y = grid(w, h)
    H = np.zeros_like(x)
    H += 7.0 * (y < 12) + 5.0 * smooth(14, 12, y) * (y >= 12)
    H = np.maximum(H, 6.0 * np.sqrt(np.clip(1 - ((y - 15) / 3.5) ** 2, 0, 1)))
    # Teeth
    t = np.abs(((x + 7) % 14) - 7)
    H = np.maximum(H, np.where((y > 20) & (y < 31), 5.0 * smooth(4.6, 3.4, t) * smooth(20, 21.4, y) * smooth(31, 29.6, y), 0))
    H = np.maximum(H, 5.4 * np.sqrt(np.clip(1 - ((y - 35) / 3.0) ** 2, 0, 1)))
    # Flowers in rings
    cx = ((x + 14) % 28) - 14
    cy = y - 52
    r = np.hypot(cx, cy)
    ring = 4.4 * np.sqrt(np.clip(1 - ((r - 11.4) / 2.0) ** 2, 0, 1))
    leaf = np.zeros_like(r)
    for i in range(4):
        a = i * np.pi / 2 + np.pi / 4
        q = np.hypot(cx - np.cos(a) * 4.7, cy - np.sin(a) * 4.7)
        leaf = np.maximum(leaf, 3.4 * np.sqrt(np.clip(1 - (q / 4.0) ** 2, 0, 1)))
    leaf = np.maximum(leaf, 4.2 * np.sqrt(np.clip(1 - (r / 2.4) ** 2, 0, 1)))
    link = 3.2 * np.sqrt(np.clip(1 - ((np.abs(cx) - 14) / 2.4) ** 2 - (cy / 5.0) ** 2, 0, 1))
    H = np.maximum(H, np.where((y > 38) & (y < 66), np.maximum(np.maximum(ring, leaf), link), 0))
    H = np.maximum(H, 5.8 * np.sqrt(np.clip(1 - ((y - 69.5) / 3.4) ** 2, 0, 1)))
    H = np.maximum(H, 6.6 * smooth(73, 75, y) * smooth(84, 81.5, y))
    c, g = wood(*x.shape, True, 31)
    H = H + g * 0.5
    c, k = gild(c, H, 2.6, 5.4, 0.62)
    hole = (H < 0.6)[..., None]
    rgb = lit(H, np.where(hole, DARK * 1.4, c), 0.08 + 0.5 * k, (True, False))
    save("cornice", rgb * (0.62 + 0.38 * smooth(0, 60, y))[..., None])


def sill():
    """Below the panels: a red strip between two mouldings, for sums. Three pieces wide."""
    w, h = 192, 38
    x, y = grid(w, h)
    d = np.minimum(y, h - y)
    H = np.maximum(5.0 * np.sqrt(np.clip(1 - ((d - 3.4) / 3.4) ** 2, 0, 1)), 3.0 * np.sqrt(np.clip(1 - ((d - 8.6) / 1.8) ** 2, 0, 1)))
    ex = np.minimum(x, w - x)
    q = np.maximum(np.abs(ex - 19), np.abs(y - 19))
    r = np.abs(ex - 19) + np.abs(y - 19)
    end = ex < 38
    block = 5.4 * smooth(19.4, 18, q) - 2.2 * smooth(14, 13, q) + 4.4 * np.clip(1 - np.abs(r - 9.5) / 3.6, 0, 1) + 3.6 * np.clip(1 - r / 4.5, 0, 1)
    H = np.where(end, np.maximum(block, 0), H)
    c, g = wood(*x.shape, True, 41)
    H = H + g * 0.5
    red = (~end) & (d > 10.2)
    cloth = np.array([0.33, 0.028, 0.030]) * (1.0 + 0.22 * noise(*x.shape, 26 * S, 2 * S, 5) + 0.10 * noise(*x.shape, 0.6 * S, 0.6 * S, 6))[..., None]
    c, k = gild(c, H, 2.6, 4.8, 0.74)
    c = np.where(red[..., None], cloth, c)
    save("sill", lit(H, c, np.where(red, 0.05, 0.10 + 0.5 * k)))


def plinth():
    """Dark oak that carries the wall and hangs behind it. Sets side by side."""
    w, h = 384, 96
    x, y = grid(w, h)
    H = 4.0 * smooth(0, 3, y) * smooth(18, 15, y) + 3.0 * np.sqrt(np.clip(1 - ((y - 25) / 4.0) ** 2, 0, 1)) + 2.0 * smooth(34, 36, y)
    c, g = wood(*x.shape, True, 51)
    H = H + g * 0.8
    c, k = gild(c * 0.62, H, 2.8, 4.6, 0.30)
    save("plinth", lit(H, c, 0.05 + 0.3 * k, (True, False)) * (1.0 - 0.45 * smooth(30, 96, y))[..., None])


def oak():
    """The plain boards behind it all. Sets on every side."""
    n = 256
    x, y = grid(n, n)
    c, g = wood(*x.shape, True, 55)
    save("oak", lit(g * 1.2 - 2.0 * (np.abs(y % 64) < 0.8), c * 0.55, 0.03, (True, True)))


def post():
    """Between two panels, from the cornice down. Sets below itself."""
    w, h = 20, 256
    x, y = grid(w, h)
    u = np.abs(x - w / 2)
    H = 3.4 * np.sqrt(np.clip(1 - ((u - 7.4) / 2.4) ** 2, 0, 1)) + 1.0
    # A cord twists up its middle
    t = ((y + x * 0.9) % 10.667) / 10.667
    H = np.maximum(H, np.sqrt(np.clip(1 - (u / 4.6) ** 2, 0, 1)) * (4.4 + 1.6 * np.sin(t * 2 * np.pi)))
    c, g = wood(*x.shape, False, 61)
    c, k = gild(c, H, 3.0, 5.6, 0.75)
    save("post", lit(H + g * 0.3, c, 0.08 + 0.5 * k, (False, True)))


def quatrefoil(d, s, cx, cy, r, fill):
    for q in ((0, -1), (0, 1), (-1, 0), (1, 0)):
        x, y = cx + q[0] * r * 0.62, cy + q[1] * r * 0.62
        d.ellipse([(x - r * 0.62) * s, (y - r * 0.62) * s, (x + r * 0.62) * s, (y + r * 0.62) * s], fill=fill)


def niche():
    """Tracery in which a shield hangs: a pointed arch over a dark hollow. One for the open page, warm with candle light."""
    w, h = 104, 84

    def arch(d, s, grow, fill):
        cx, base, half = w / 2, h + 6, 38 + grow
        pts = []
        for i in range(41):
            t = i / 40
            pts.append((cx - half + (half * 2) * 0.5 * (1 - np.cos(t * np.pi / 2)) ** 0.9, base - 30 - (h - 26 + grow) * np.sin(t * np.pi / 2) ** 0.85))
        left = pts
        right = [(2 * cx - x, y) for x, y in reversed(pts)]
        d.polygon([(x * s, y * s) for x, y in [(cx - half, base)] + left + right + [(cx + half, base)]], fill=fill)

    x, y = grid(w, h)
    out = mask(w, h, lambda d, s: arch(d, s, 6, 255))
    inn = mask(w, h, lambda d, s: arch(d, s, 0, 255))
    holes = mask(w, h, lambda d, s: [quatrefoil(d, s, cx, 14, 8.6, 255) for cx in (13, w - 13)])
    rib = out & ~inn
    H = np.full(x.shape, 2.4)
    H = np.where(rib, 2.4 + 3.6 * dome(rib, 3.0), H)
    rim = nd.binary_dilation(holes, iterations=int(2.2 * S)) & ~holes
    H = np.where(rim & ~out, 2.4 + 2.4 * dome(rim, 1.1), H)
    H = np.where(inn | (holes & ~out), 0, H)
    # Tracery in the hollow, behind the shield
    ribs = np.minimum(np.abs(((x - w / 2 + y * 0.55) % 22) - 11), np.abs(((x - w / 2 - y * 0.55) % 22) - 11))
    H = np.where(inn, 1.3 * np.sqrt(np.clip(1 - (ribs / 1.8) ** 2, 0, 1)), H)
    side = np.minimum(x, w - x)
    H = np.maximum(H, 5.0 * np.sqrt(np.clip(1 - ((side - 2.6) / 2.6) ** 2, 0, 1)))
    c, g = wood(*x.shape, False, 71)
    c, k = gild(c, H, 2.9, 5.2, 0.72)
    c = np.where((H < 0.05)[..., None], DARK * 0.8, c)
    low = nd.gaussian_filter((inn | holes).astype(float), 3 * S)
    rgb = lit(H + g * 0.3, c, 0.08 + 0.5 * k) * (1 - 0.30 * low)[..., None]
    save("niche", rgb)
    glow = np.exp(-(((x - w / 2) / 34) ** 2 + ((y - h * 0.86) / 46) ** 2))
    save("niche_on", rgb * (1.15 + 1.1 * glow)[..., None] + np.array([0.62, 0.23, 0.045]) * (glow * (0.35 + 0.65 * low))[..., None])


def heater(d, s, w, h, grow=0.0, notch=0.0, fill=255):
    """The outline of a shield."""
    cx = w / 2
    half = w / 2 - 3 + grow
    top, tip = 3 - grow, h - 3 + grow * 1.3
    pts = [(cx - half, top)]
    if notch:
        pts += [(cx - half * 0.5, top + notch), (cx, top), (cx + half * 0.5, top + notch)]
    pts.append((cx + half, top))
    for i in range(41):
        t = i / 40
        pts.append((cx + half * np.cos(t * np.pi / 2) ** 0.72, top + (tip - top) * (0.34 + 0.66 * np.sin(t * np.pi / 2) ** 1.0)))
    for i in range(40, -1, -1):
        t = i / 40
        pts.append((cx - half * np.cos(t * np.pi / 2) ** 0.72, top + (tip - top) * (0.34 + 0.66 * np.sin(t * np.pi / 2) ** 1.0)))
    d.polygon([(x * s, y * s) for x, y in pts], fill=fill)


TINCT = {"red": (0.60, 0.060, 0.045), "blue": (0.085, 0.165, 0.40), "green": (0.085, 0.235, 0.120), "orange": (0.70, 0.215, 0.050), "gold": (0.78, 0.55, 0.13), "white": (0.80, 0.775, 0.69), "black": (0.085, 0.080, 0.085), "slate": (0.17, 0.215, 0.27), "wine": (0.32, 0.055, 0.10)}
# Two colours and how the field is parted
ARMS = {"all": ("red", "red", ""), "arms": ("slate", "blue", "bend"), "armor": ("orange", "red", "pale"), "food": ("green", "black", "pale"), "herbs": ("white", "green", "pale"), "game": ("green", "slate", "fess"), "book": ("orange", "white", "fess"), "keep": ("white", "blue", "bend"), "power": ("blue", "black", "chevron"),
        "main": ("red", "wine", "pale"), "side": ("slate", "slate", ""), "task": ("gold", "gold", ""), "past": ("black", "slate", "bend"), "blade": ("red", "black", "bend"), "road": ("green", "gold", "chevron"), "idle": ("blue", "white", "pale"), "man": ("wine", "gold", "fess"), "buy": ("blue", "blue", ""), "sell": ("gold", "red", "pale"), "play": ("green", "white", "bend")}


def shield(name, w, h, one, two, how, plain=False):
    x, y = grid(w, h)
    m = mask(w, h, lambda d, s: heater(d, s, w, h))
    u, v = (x - w / 2) / w, (y - h * 0.46) / h
    part = {"": np.zeros_like(x) > 1, "pale": u > 0, "fess": v > 0, "bend": u * 1.1 + v * -1.0 > 0, "chevron": v - np.abs(u) * 0.8 > -0.08}[how]
    c = np.where(part[..., None], np.array(TINCT[two]), np.array(TINCT[one]))
    d = depth(m)
    wear = noise(*x.shape, 5 * S, 5 * S, hash(name) % 1000)
    fine = noise(*x.shape, 0.8 * S, 0.8 * S, 5)
    c = c * (1.0 + 0.20 * wear + 0.10 * fine)[..., None]
    # Paint that has come off along the edge
    chip = smooth(0.35, 0.6, noise(*x.shape, 1.4 * S, 1.4 * S, 77) + 0.55 * np.exp(-d / 3.0))
    c = c * (1 - 0.55 * chip[..., None]) + OAK * 0.55 * chip[..., None]
    rim = d < (2.2 if not plain else 1.6)
    c = np.where(rim[..., None], GILT * (0.8 + 0.2 * wear[..., None]) if not plain else c * 0.45, c)
    H = 3.2 * dome(m, 3.2) + 2.6 * np.sqrt(np.clip(1 - (u * 1.75) ** 2, 0, 1)) + np.where(rim, 1.2, 0)
    line = np.zeros_like(x)
    if how:
        line = np.abs(nd.gaussian_filter(part.astype(float), 0.5 * S) - 0.5) < 0.38
        c = np.where((line & ~rim)[..., None], c * 0.55, c)
    rgb = lit(H, c, np.where(rim, 0.6, 0.22), power=14)
    # It throws a shadow on what it hangs before
    soft = nd.gaussian_filter(np.roll(m, (int(3 * S), int(1.5 * S)), (0, 1)).astype(float), 2.4 * S) * 0.62
    save(name, np.where(m[..., None], rgb, 0), np.maximum(m, soft))


# ---- What lies in the frames ----

def paper():
    n = 768 // 1
    x, y = grid(n // 3 * 2, n // 3 * 2)
    hh, ww = x.shape
    big = noise(hh, ww, 46 * S, 46 * S, 81)
    mid = noise(hh, ww, 9 * S, 9 * S, 82)
    fine = noise(hh, ww, 0.7 * S, 0.7 * S, 83)
    fib = noise(hh, ww, 5 * S, 0.5 * S, 84)
    H = 0.5 * mid + 0.13 * fine + 0.16 * fib
    c = np.array([0.760, 0.700, 0.555]) * (1 + 0.085 * big + 0.05 * mid)[..., None]
    c = c * (1 - 0.10 * smooth(0.25, 0.7, noise(hh, ww, 2.0 * S, 2.0 * S, 85)))[..., None]
    save("paper", lit(H, c, 0.0, (True, True), ao=0.4) * 0.90)


def cloth():
    """A dark blue hanging, woven with small lozenges."""
    n = 192
    x, y = grid(n, n)
    a, b = (x + y) % 24, (x - y) % 24
    net = np.minimum(np.minimum(a, 24 - a), np.minimum(b, 24 - b))
    fl = np.hypot(((x + 12) % 24) - 12, ((y) % 24) - 12)
    pat = smooth(1.5, 0.6, net) * 0.6 + smooth(3.4, 2.4, fl)
    weave = noise(*x.shape, 0.35 * S, 0.35 * S, 91)
    big = noise(*x.shape, 30 * S, 30 * S, 92)
    c = np.array([0.050, 0.068, 0.084]) * (1 + 0.16 * weave + 0.18 * big)[..., None] + np.array([0.012, 0.017, 0.020]) * pat[..., None]
    save("cloth", c)


def band():
    """The blue strip over a list."""
    w, h = 256, 40
    x, y = grid(w, h)
    c = np.array([0.120, 0.150, 0.235]) * (1 + 0.16 * noise(*x.shape, 20 * S, 3 * S, 95) + 0.10 * noise(*x.shape, 0.8 * S, 0.8 * S, 96))[..., None]
    save("band", c * (1.25 - 0.5 * np.abs(y / h * 2 - 1) ** 2)[..., None])


def torn(name, w, h, color, end, seed, gold=False):
    """A strip with ragged ends: faded blue over a heading, or gold leaf over the chosen line. The middle stretches."""
    x, y = grid(w, h)
    ex = np.minimum(x, w - x)
    rag = noise(1, y.shape[0], 1, 1, seed)[0]
    rag = nd.gaussian_filter1d(np.random.default_rng(seed).standard_normal(y.shape[0]), 1.6 * S)
    rag2 = nd.gaussian_filter1d(np.random.default_rng(seed + 1).standard_normal(y.shape[0]), 1.6 * S)
    left = end * 0.5 + rag / np.abs(rag).max() * end * 0.42
    right = end * 0.5 + rag2 / np.abs(rag2).max() * end * 0.42
    edge = np.where(x < w / 2, x - left[:, None], w - x - right[:, None])
    topw = nd.gaussian_filter1d(np.random.default_rng(seed + 2).standard_normal(x.shape[1]), 5 * S, mode="wrap")
    topw = topw / np.abs(topw).max() * 1.0
    m = (edge > 0) & (y > 1.4 + topw[None]) & (y < h - 1.4 + np.roll(topw, 60 * S)[None])
    d = depth(m)
    fold = noise(*x.shape, 4 * S, 4 * S, seed + 5)
    fine = noise(*x.shape, 1.0 * S, 1.0 * S, seed + 6)
    crack = np.abs(noise(*x.shape, 3.0 * S, 3.0 * S, seed + 7))
    cr = smooth(0.035, 0.0, crack) * smooth(end * 2.4, end * 0.6, ex)
    H = (0.65 if gold else 1.1) * fold + 0.30 * fine + 1.0 * np.clip(d / 1.5, 0, 1)
    c = np.array(color) * (1 + 0.10 * fold + 0.10 * fine)[..., None]
    c = c * (1 - 0.5 * cr[..., None])
    rgb = lit(H, c, 0.30 if gold else 0.0, ao=0.3, power=9)
    save(name, np.where(m[..., None], rgb, 0), m * (1.0 if gold else 0.62) * (1 - 0.6 * cr))


def fleur():
    """Gold leaf cut out at both ends like the hinges of a chest: under the chosen word of a menu."""
    w, h = 220, 50
    x, y = grid(w, h)

    def cut(d, s):
        d.rectangle([22 * s, 5 * s, (w - 22) * s, (h - 5) * s], fill=255)
        for q in (0, 1):
            f = (lambda v: v) if q == 0 else (lambda v: w - v)
            e = lambda cx, cy, r, c: d.ellipse([(f(cx) - r) * s, (cy - r) * s, (f(cx) + r) * s, (cy + r) * s], fill=c)
            for cy in (14.5, h - 14.5):
                e(22, cy, 5.4, 0)
            for cy in (5.5, h / 2, h - 5.5):
                b = sorted([f(10), f(24)])
                d.rectangle([b[0] * s, (cy - 1.9) * s, b[1] * s, (cy + 1.9) * s], fill=255)
                e(8.5, cy, 3.5, 255)
                e(12.5, cy - 2.7, 2.0, 255)
                e(12.5, cy + 2.7, 2.0, 255)
                e(3.8, cy, 1.7, 255)
    m = mask(w, h, cut)
    fold = noise(*x.shape, 5 * S, 4 * S, 101)
    fine = noise(*x.shape, 1.0 * S, 1.0 * S, 102)
    c = np.array([0.80, 0.63, 0.23]) * (1 + 0.10 * fold + 0.12 * fine)[..., None]
    save("fleur", lit(0.7 * fold + 0.32 * fine + 1.2 * np.clip(depth(m) / 1.6, 0, 1), c, 0.32, ao=0.3, power=9), m)


def scroll(name="scroll"):
    """A small banderole for the name of a place. Its middle stretches."""
    w, h = 168, 44
    x, y = grid(w, h)

    def cut(d, s):
        up = lambda t: 11 + 3.0 * np.sin(t * 2.4)
        pts = [(16 + i * (w - 38) / 40, 10 + 2.2 * np.sin(i / 40 * np.pi)) for i in range(41)]
        low = [(px, py + 23) for px, py in reversed(pts)]
        d.polygon([(px * s, py * s) for px, py in pts + low], fill=255)
        # It runs out to the lower left, and rolls up on the right
        d.polygon([(px * s, py * s) for px, py in [(2, 42), (8, 24), (17, 10), (22, 33), (12, 36)]], fill=255)
    m = mask(w, h, cut)
    roll = mask(w, h, lambda d, s: d.rounded_rectangle([(w - 24) * s, 3 * s, (w - 9) * s, 37 * s], 7 * s, fill=255))
    fine = noise(*x.shape, 1.0 * S, 1.0 * S, 111)
    c = np.array([0.78, 0.72, 0.58]) * (1 + 0.06 * fine + 0.05 * noise(*x.shape, 8 * S, 8 * S, 112))[..., None]
    c = np.where(roll[..., None], np.array([0.80, 0.63, 0.46]) * (1 + 0.06 * fine)[..., None], c)
    rx = (x - (w - 16.5)) / 7.5
    H = np.where(roll, 6.5 * np.sqrt(np.clip(1 - rx ** 2, 0, 1)), 1.0 * np.sin(x / 13.0))
    al = m | roll
    d = depth(al)
    c = np.where((d < 1.1)[..., None], np.array([0.12, 0.08, 0.05]), c)
    inner = nd.binary_erosion(roll, iterations=int(1 * S))
    c = np.where((roll & ~inner)[..., None], np.array([0.20, 0.13, 0.08]), c)
    soft = nd.gaussian_filter(np.roll(al, (3 * S, 1 * S), (0, 1)).astype(float), 2 * S) * 0.5
    save(name, np.where(al[..., None], lit(H, c, 0.0, ao=0.3), 0), np.maximum(al, soft))


def key():
    """A key of bone. Nine pieces."""
    n = 40
    x, y = grid(n, n)
    base = mask(n, n, lambda d, s: d.rounded_rectangle([1 * s, 1 * s, (n - 1) * s, (n - 1) * s], 5 * s, fill=255))
    top = mask(n, n, lambda d, s: d.rounded_rectangle([3 * s, 2.4 * s, (n - 3) * s, (n - 6.5) * s], 4 * s, fill=255))
    H = 2.4 * dome(base, 3) + 1.5 * dome(top, 1.8)
    c = np.where(top[..., None], np.array([0.88, 0.86, 0.80]), np.array([0.44, 0.41, 0.35])) * (1 + 0.05 * noise(*x.shape, 3 * S, 3 * S, 121))[..., None]
    save("key", lit(H, c, 0.10), base)


def slot():
    """A square of the cupboard beside the figure: empty stone, blue cloth behind a thing that is worn, gold round the chosen one."""
    n = 76
    x, y = grid(n, n)
    d = np.minimum(np.minimum(x, n - x), np.minimum(y, n - y))
    H = edge_profile(np.clip(d, 0, None), 9.0) * 0.72
    side = np.minimum(x, n - x) < np.minimum(y, n - y)
    a, _ = wood(*x.shape, True, 131)
    b, _ = wood(*x.shape, False, 132)
    c0, k = gild(np.where(side[..., None], b, a), H, 2.3, 3.8, 0.74)
    m = noise(*x.shape, 6 * S, 6 * S, 133)
    f = noise(*x.shape, 1.1 * S, 1.1 * S, 134)
    inn = d > 8.6
    mid = np.hypot(x - n / 2, y - n / 2) / (n / 2)
    for name, col in (("slot", (0.085, 0.080, 0.075)), ("slot_blue", (0.105, 0.195, 0.335))):
        c = np.array(col) * (1.28 - 0.62 * mid ** 1.6 + 0.20 * m + 0.14 * f)[..., None]
        HH = np.where(inn, (0.8 * m + 0.4 * f) * (name == "slot"), H)
        save(name, lit(HH, np.where(inn[..., None], c, c0), np.where(inn, 0.02, 0.10 + 0.5 * k)) * np.where(inn, 1 - 0.55 * np.exp(-(d - 8.6) / 3.0), 1)[..., None])
    ring = (d > 7.4) & (d < 11.6)
    save("slot_on", lit(3 * dome(ring, 1.8), np.array([0.92, 0.72, 0.22]) * (1 + 0.1 * f)[..., None], 0.5), ring)


def canopy():
    """Where he stands in his armour: a hollow under a pointed arch, with pinnacles, and a pedestal with three small shields."""
    w, h = 372, 660
    x, y = grid(w, h)
    cx = w / 2

    def arch(d, s, grow, foot, fill=255):
        half, spring, top = 122 + grow, 196, 66 - grow
        pts = []
        for i in range(61):
            t = i / 60 * np.pi / 2
            pts.append((cx - half * np.cos(t) ** 0.9, spring - (spring - top) * np.sin(t) ** 1.05))
        pts = [(cx - half, foot)] + pts + [(2 * cx - a, b) for a, b in reversed(pts)] + [(cx + half, foot)]
        d.polygon([(a * s, b * s) for a, b in pts], fill=fill)

    hollow = mask(w, h, lambda d, s: arch(d, s, 0, 566))
    rib = mask(w, h, lambda d, s: arch(d, s, 13, 566)) & ~hollow
    gable = mask(w, h, lambda d, s: d.polygon([(a * s, b * s) for a, b in [(cx - 150, 176), (cx, 10), (cx + 150, 176)]], fill=255))
    gable_in = mask(w, h, lambda d, s: d.polygon([(a * s, b * s) for a, b in [(cx - 128, 170), (cx, 29), (cx + 128, 170)]], fill=255))
    H = np.zeros_like(x) + 1.0
    # Panels of the back wall
    ribs = np.abs(((x - cx + 23) % 46) - 23)
    H = np.maximum(H, 1.0 + 2.4 * np.sqrt(np.clip(1 - ((23 - ribs) / 2.6) ** 2, 0, 1)))
    H = np.where(gable, 3.0 + 3.4 * dome(gable & ~gable_in, 4.0), H)
    foil = mask(w, h, lambda d, s: quatrefoil(d, s, cx, 49, 8.5, 255))
    H = np.where(foil & gable, 0.4, H)
    # Leaves that climb along the gable
    crock = np.zeros_like(x)
    for q in (-1, 1):
        for i in range(8):
            px, py = cx + q * (146 - i * 18.4), 171 - i * 20.4
            crock = np.maximum(crock, 6.4 * np.sqrt(np.clip(1 - ((x - px - q * 5) / 7.0) ** 2 - ((y - py + 5) / 6.0) ** 2, 0, 1)))
    crock = np.maximum(crock, 8.0 * np.sqrt(np.clip(1 - ((x - cx) / 6.5) ** 2 - ((y - 8) / 7.5) ** 2, 0, 1)))
    H = np.maximum(H, crock)
    H = np.where(rib, 3.0 + 4.6 * dome(rib, 6.0), H)
    # Columns, twisted, with pinnacles
    for q in (-1, 1):
        px = cx + q * 162
        u = np.abs(x - px)
        t = ((y + q * (x - px) * 0.95) % 22) / 22
        H = np.where((u < 12) & (y > 196) & (y < 590), np.sqrt(np.clip(1 - (u / 12) ** 2, 0, 1)) * (7.5 + 2.2 * np.sin(t * 2 * np.pi)), H)
        cap = (u < 18) & ((np.abs(y - 189) < 9) | (np.abs(y - 583) < 9))
        H = np.where(cap, 9.0 * np.sqrt(np.clip(1 - (((np.abs(np.where(y < 380, y - 189, y - 583))) - 3) / 7.0).clip(0, 1) ** 2, 0, 1)), H)
        spire = (y < 180) & (y > 62) & (u < 3 + (y - 62) * 0.085)
        H = np.where(spire, 8.0 * np.sqrt(np.clip(1 - (u / (3 + np.clip(y - 62, 0, None) * 0.085)) ** 2, 0, 1)) + 1.4 * (np.abs((y % 20) - 10) < 3), H)
        H = np.maximum(H, 7.0 * np.sqrt(np.clip(1 - (u / 6.0) ** 2 - ((y - 58) / 7.0) ** 2, 0, 1)))
    # The pedestal
    ped = (np.abs(x - cx) < 142) & (y > 560)
    H = np.where(ped, 3.0 + 5.0 * np.sqrt(np.clip(1 - ((y - 570) / 9.0) ** 2, 0, 1)) + 4.0 * np.sqrt(np.clip(1 - ((y - 650) / 8.0) ** 2, 0, 1)), H)
    for i in (-1, 0, 1):
        pan = mask(w, h, lambda d, s: d.rounded_rectangle([(cx + i * 92 - 38) * s, 586 * s, (cx + i * 92 + 38) * s, 638 * s], 3 * s, fill=255))
        H = np.where(pan, 1.0 + 3.0 * (depth(pan) < 3), H)
    c, g = wood(*x.shape, False, 141)
    c, k = gild(c, H, 4.6, 8.0, 0.78)
    in_ = hollow & ~ped
    # Behind him the wood lies in the dark, lit a little from above
    back = np.array([0.120, 0.048, 0.034]) * (0.30 + 1.15 * np.exp(-(((x - cx) / 96) ** 2 + ((y - 270) / 190) ** 2)))[..., None]
    fold = 0.75 + 0.25 * np.cos((x - cx) / 7.0 + 1.6 * np.sin(y / 60))
    c = np.where(in_[..., None], back * fold[..., None], c)
    rgb = lit(np.where(in_, 0, H + g * 0.4), c, np.where(in_, 0, 0.08 + 0.5 * k))
    deep = depth(hollow)
    rgb = np.where(in_[..., None], back * fold[..., None] * (1 - 0.72 * np.exp(-deep / 14))[..., None], rgb)
    save("canopy", rgb)


# ---- While playing ----

def plate():
    """The compass: a strip of parchment behind a gilded frame with a pin at each end."""
    w, h = 372, 48
    x, y = grid(w, h)
    d = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y))
    H = edge_profile(d, 9.0) * 0.80
    side = np.minimum(x, w - x) < np.minimum(y, h - y)
    a, _ = wood(*x.shape, True, 151)
    b, _ = wood(*x.shape, False, 152)
    c, k = gild(np.where(side[..., None], b, a), H, 2.2, 4.0, 0.95)
    inn = d > 8.8
    pc = np.array([0.80, 0.765, 0.66]) * (1 + 0.06 * noise(*x.shape, 8 * S, 6 * S, 153) + 0.05 * noise(*x.shape, 0.8 * S, 0.8 * S, 154))[..., None]
    pc = pc * (0.72 + 0.34 * smooth(0, 1, (y - 8) / 30) * smooth(1, 0, (y - 30) / 26))[..., None]
    pc = pc * (1 - 0.65 * smooth(110, 172, np.abs(x - w / 2)))[..., None]
    pc = pc * (1 - 0.55 * np.exp(-(d - 8.8) / 2.2))[..., None]
    c = np.where(inn[..., None], pc, c)
    H = np.where(inn, 0, H)
    for q in (20, w - 20):
        r = np.hypot(x - q, y - h / 2)
        ball = 9.0 * np.sqrt(np.clip(1 - (r / 9.5) ** 2, 0, 1)) + 1.6 * (np.abs(r - 11) < 1.8)
        H = np.maximum(H, ball)
        c = np.where((r < 12.8)[..., None], GILT * 0.95, c)
        k = np.where(r < 12.8, 1, k)
    rgb = np.where((inn & (np.minimum(np.abs(x - 20), np.abs(x - w + 20)) > 13))[..., None], c * 1.12, lit(H, c, np.where(inn, 0.45, 0.15 + 0.6 * k)))
    # The needle
    tick = (np.abs(x - w / 2) < (h - y) * 0.16 - 0.6) & (y > h - 17)
    save("plate", np.where(tick[..., None], GILT * 0.75, rgb))


def bar():
    """Life, breath and what he holds: one gilded frame with a cell at each end, a cross over the right one. Its openings are cut out."""
    w, h = 430, 74
    top = 18  # above it stands only the cross
    x, y = grid(w, h)
    yy = y - top
    hh = h - top
    cells = {"left": (7, 7, 49, 49), "slip": (58, 7, 118, 29), "life": (127, 7, 372, 29), "wind": (58, 37, 372, 48), "right": (381, 7, 423, 49)}
    hole = np.zeros_like(x, bool)
    for a, b, c_, d_ in cells.values():
        hole |= (x > a) & (x < c_) & (yy > b) & (yy < d_)
    body = (yy > 0)
    d = depth(body & ~hole)
    H = np.where(body & ~hole, 4.2 * np.clip(d / 2.6, 0, 1) - 1.8 * smooth(2.8, 3.8, d), 0)
    # The cross on the post before the right cell
    px = 376.5
    cross = mask(w, h, lambda dr, s: [dr.rectangle([(px - 2.6) * s, 3 * s, (px + 2.6) * s, h * s], fill=255), dr.rectangle([(px - 7) * s, 8.4 * s, (px + 7) * s, 12.8 * s], fill=255)] + [dr.ellipse([(a - 3.4) * s, (b - 3.4) * s, (a + 3.4) * s, (b + 3.4) * s], fill=255) for a, b in ((px - 7.4, 10.6), (px + 7.4, 10.6), (px, 4.2))] + [dr.ellipse([(px - 5) * s, (18.5) * s, (px + 5) * s, 28 * s], fill=255)])
    H = np.where(cross, 4.0 + 4.0 * dome(cross, 2.6), H)
    al = (body & ~hole) | cross
    c, g = wood(*x.shape, True, 161)
    c, k = gild(c, H, 2.0, 3.8, 0.95)
    c = np.where(cross[..., None], GILT, c)
    rgb = lit(H + g * 0.3, c, 0.15 + 0.55 * np.where(cross, 1, k))
    # The dark behind the openings, a little shadow round the whole
    deep = np.where(hole, 0.0, 0)
    shadow = nd.gaussian_filter((body).astype(float), 1.2 * S) * 0.0
    save("bar", np.where(al[..., None], rgb, 0), np.maximum(al, np.maximum(deep, shadow)))


def fills():
    """What shows in the openings: blood, breath, wrath, the mare's wind. Each is cut to length by the game."""
    for name, col, h in (("life", (0.60, 0.070, 0.050), 24), ("wind", (0.70, 0.50, 0.15), 14), ("wrath", (0.20, 0.36, 0.60), 24), ("mare", (0.13, 0.42, 0.33), 24)):
        x, y = grid(248, h)
        c = np.array(col) * (1 + 0.20 * noise(*x.shape, 14 * S, 4 * S, 171) + 0.14 * noise(*x.shape, 1.2 * S, 1.2 * S, 172))[..., None]
        t = y / h
        save("fill_" + name, c * (0.62 + 0.75 * np.exp(-((t - 0.34) / 0.30) ** 2))[..., None])
    # Carving where nothing is measured
    w, h = 62, 24
    x, y = grid(w, h)
    H = np.zeros_like(x)
    for i in range(4):
        cx = 8 + i * 15.4
        a = np.hypot(x - cx, (y - 12))
        H = np.maximum(H, 2.6 * np.sqrt(np.clip(1 - ((a - 5.6) / 1.6) ** 2, 0, 1)))
        H = np.maximum(H, 2.8 * np.sqrt(np.clip(1 - (np.hypot(x - cx - 7.7, y - 12) / 2.2) ** 2, 0, 1)))
    c, k = gild(np.broadcast_to(OAK * 0.55, x.shape + (3,)), H, 1.2, 2.6, 0.45)
    save("fill_none", lit(H, c, 0.05 + 0.3 * k) * 0.75)


def medal():
    """Round pieces for what works in him: blue for what he can do, gold for what he has taken, grey for what is not ready."""
    n = 56
    x, y = grid(n, n)
    r = np.hypot(x - n / 2, y - n / 2)
    m = r < 26.5
    for name, col in (("medal_blue", (0.10, 0.20, 0.37)), ("medal_gold", (0.62, 0.45, 0.15)), ("medal_grey", (0.16, 0.155, 0.15)), ("medal_red", (0.42, 0.05, 0.04))):
        rim = r > 23.4
        c = np.where(rim[..., None], np.array([0.30, 0.27, 0.22]), np.array(col) * (1.15 - 0.45 * (r / 26)[..., None] ** 2)) * (1 + 0.14 * noise(*x.shape, 2 * S, 2 * S, 181))[..., None]
        H = np.where(rim, 2.4 * np.sqrt(np.clip(1 - ((r - 25) / 1.7) ** 2, 0, 1)), 0.6 * noise(*x.shape, 3 * S, 3 * S, 182))
        save(name, lit(H, c, np.where(rim, 0.4, 0.1)), m)


def pointer():
    """The hand that points: a small gold arrow with a dark edge."""
    n = 34
    out = mask(n, n, lambda d, s: d.polygon([(a * s, b * s) for a, b in [(1, 1), (29, 13), (17, 17.5), (13, 30)]], fill=255))
    d = depth(out)
    x, y = grid(n, n)
    c = np.where((d < 1.3)[..., None], np.array([0.12, 0.07, 0.03]), np.array([0.95, 0.70, 0.20]))
    save("pointer", lit(4 * np.clip(d / 6, 0, 1), c, 0.4), out)


def main():
    frame("frame", 160, 26)
    frame("frame_thin", 96, 12, 8)
    cornice(); sill(); plinth(); oak(); post(); niche(); paper(); cloth(); band()
    torn("strip", 256, 28, (0.50, 0.545, 0.55), 12, 201)
    torn("leaf", 320, 48, (0.80, 0.625, 0.21), 12, 211, True)
    fleur(); scroll(); key(); slot(); canopy(); plate(); bar(); fills(); medal(); pointer()
    for n, (a, b, how) in ARMS.items():
        shield("arms_" + n, 64, 74, a, b, how)
    for n in ("red", "blue", "gold", "white", "slate", "green", "black"):
        shield("pin_" + n, 40, 46, n, n, "", True)
    for n in ("red", "blue", "gold"):
        shield("great_" + n, 132, 158, n, n, "")
    OUT.mkdir(parents=True, exist_ok=True)
    for n, im in MADE.items():
        im.save(OUT / (n + ".png"), optimize=True)
    print(len(MADE), "pieces,", sum(f.stat().st_size for f in OUT.glob("*.png")) // 1024, "kB")
    if len(sys.argv) > 1:
        W, x, y, row = 1500, 10, 10, 0
        sheet = Image.new("RGB", (W, 2400), (70, 74, 78))
        for n, im in sorted(MADE.items(), key=lambda q: -q[1].height):
            if x + im.width > W - 10:
                x, y, row = 10, y + row + 10, 0
            sheet.paste(im, (x, y), im)
            x += im.width + 10
            row = max(row, im.height)
        sheet.crop((0, 0, W, y + row + 10)).save(sys.argv[1])


if __name__ == "__main__":
    main()
