"""The horse Krampus scratched into the ice for his children: one outline, gone over several times with a nail."""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

random.seed(4)
S = 1024
im = Image.new("L", (S, S * 3 // 4), 0)
d = ImageDraw.Draw(im)
BODY = [(150, 330), (175, 300), (230, 285), (330, 290), (450, 300), (560, 285), (640, 250), (700, 170), (735, 120), (745, 85), (765, 112), (800, 125),
        (850, 190), (890, 235), (880, 262), (845, 265), (800, 240), (775, 250), (745, 320), (715, 385), (700, 430), (712, 520), (735, 600), (725, 690),
        (700, 690), (695, 610), (660, 520), (640, 450), (560, 455), (440, 450), (380, 440), (360, 500), (372, 580), (350, 690), (322, 690), (328, 590),
        (300, 510), (270, 430), (235, 400), (222, 470), (180, 560), (150, 690), (122, 690), (135, 560), (165, 470), (175, 390)]


def stroke(points, width, times):
    for _ in range(times):
        q = [(x + random.gauss(0, 4), y + random.gauss(0, 4)) for x, y in points]
        for a, b in zip(q, q[1:]):
            d.line([a, b], fill=random.randint(150, 255), width=max(1, int(random.gauss(width, 1.5))))


stroke(BODY + BODY[:1], 6, 3)
stroke([(170, 310), (120, 380), (105, 470), (118, 540)], 5, 4)  # tail
for k in range(9):  # mane
    stroke([(735 - k * 13, 125 + k * 20), (700 - k * 14, 150 + k * 20), (690 - k * 13, 185 + k * 19)], 4, 2)
for _ in range(26):
    x = random.randint(230, 640)
    stroke([(x, 310 + random.randint(0, 30)), (x - 30, 400 + random.randint(0, 30))], 2, 1)
d.ellipse((800, 165, 814, 179), fill=255)
out = Image.new("RGBA", im.size, (255, 255, 255, 0))
out.putalpha(im.filter(ImageFilter.GaussianBlur(1.3)))
out.resize((512, 384), Image.LANCZOS).save(Path(__file__).parent.parent / "game/assets/fx/horse.png")
