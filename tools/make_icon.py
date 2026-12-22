"""Draws the lantern icon: game/icon.png and game/icon.ico."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S, OUT = 1024, Path(__file__).resolve().parent.parent / "game"
yy, xx = np.mgrid[0:S, 0:S] / S
night = np.stack([.05 + .10 * yy, .09 + .15 * yy, .20 + .22 * yy], -1)
glow = np.exp(-((xx - .5) ** 2 + (yy - .56) ** 2) / .055)[..., None]
im = Image.fromarray((np.clip(night + glow * np.array([1.0, .55, .16]) * .85, 0, 1) * 255).astype("u1")).convert("RGBA")
d = ImageDraw.Draw(im)
for x, w, h, c in ((110, 190, 420, "#0d2030"), (905, 210, 470, "#0d2030"), (260, 130, 270, "#142c40"), (775, 130, 260, "#142c40")):  # firs
    for k in range(3):
        y = 900 - h + k * h * .24
        d.polygon([(x, y), (x - w * (.5 + .2 * k), y + h * .5), (x + w * (.5 + .2 * k), y + h * .5)], fill=c)
d.ellipse((-260, 820, 1284, 1500), fill="#dfe8f6")
rng = np.random.default_rng(4)
for x, y, r in zip(rng.uniform(30, 994, 60), rng.uniform(30, 800, 60), rng.uniform(3, 10, 60)):
    d.ellipse((x - r, y - r, x + r, y + r), fill=(235, 243, 255, 200))
brass, dark = "#c08a35", "#4a2f14"
d.arc((392, 110, 632, 350), 180, 360, fill=brass, width=30)
d.line((407, 230, 407, 300), fill=brass, width=30); d.line((617, 230, 617, 300), fill=brass, width=30)
d.polygon([(512, 190), (742, 372), (282, 372)], fill=brass); d.polygon([(512, 190), (742, 372), (512, 372)], fill="#96682a")
d.polygon([(330, 372), (694, 372), (654, 800), (370, 800)], fill="#ffcf70")
soft = Image.new("RGBA", im.size); sd = ImageDraw.Draw(soft)
sd.ellipse((400, 420, 624, 780), fill=(255, 250, 215, 255)); im.alpha_composite(soft.filter(ImageFilter.GaussianBlur(38)))
d = ImageDraw.Draw(im)
d.polygon([(512, 440), (572, 610), (566, 690), (512, 735), (458, 690), (452, 610)], fill="#ff9a2e")
d.polygon([(512, 540), (546, 640), (540, 695), (512, 722), (484, 695), (478, 640)], fill="#fff6cf")
for a, b in (((330, 372), (370, 800)), ((694, 372), (654, 800)), ((512, 372), (512, 430))): d.line((a, b), fill=dark, width=24)
d.rounded_rectangle((312, 352, 712, 396), 16, fill=dark); d.rounded_rectangle((330, 785, 694, 860), 20, fill=brass); d.rounded_rectangle((330, 830, 694, 860), 12, fill=dark)
mask = Image.new("L", im.size); ImageDraw.Draw(mask).rounded_rectangle((0, 0, S - 1, S - 1), 190, fill=255); im.putalpha(mask)
im.resize((256, 256), Image.LANCZOS).save(OUT / "icon.png")
im.resize((256, 256), Image.LANCZOS).save(OUT / "icon.ico", sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])
