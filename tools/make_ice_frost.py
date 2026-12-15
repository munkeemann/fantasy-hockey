"""The frost that races out over the ice under the Sorcerer's ice flower (#257): feathery branches like frost on a
window, white on clear. Free, drawn with Pillow.

    python tools/make_ice_frost.py      writes assets/fx/ice_frost.png, then --import
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

N = 1024         # drawn at this, saved at half
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def branch(d, rng, x, y, a, length, w, deep):
    steps = max(3, int(length / 14))
    for k in range(steps):
        a += rng.uniform(-0.09, 0.09)
        nx, ny = x + math.cos(a) * length / steps, y + math.sin(a) * length / steps
        t = k / steps
        d.line((x, y, nx, ny), fill=int(255 * (1.0 - 0.55 * t)), width=max(1, round(w * (1.0 - 0.75 * t))))
        x, y = nx, ny
        if deep and k:
            for side in (-1, 1):
                if rng.random() < 0.8:
                    branch(d, rng, x, y, a + side * rng.uniform(0.7, 1.0), length * 0.3 * (1.05 - t), w * 0.55, deep - 1)


rng = random.Random(257)
lines = Image.new("L", (N, N), 0)
d = ImageDraw.Draw(lines)
for k in range(11):
    a = math.tau * (k + rng.uniform(-0.25, 0.25)) / 11
    branch(d, rng, N / 2 + math.cos(a) * 60, N / 2 + math.sin(a) * 60, a, N * rng.uniform(0.28, 0.42), 9, 2)
haze = Image.new("L", (N, N), 0)
ImageDraw.Draw(haze).ellipse((N * 0.27, N * 0.27, N * 0.73, N * 0.73), fill=150)
haze = haze.filter(ImageFilter.GaussianBlur(70))
alpha = ImageChops.lighter(haze, ImageChops.add(lines, lines.filter(ImageFilter.GaussianBlur(7))))
out = Image.new("RGBA", (N, N), (232, 247, 255, 0))
out.putalpha(alpha)
out.resize((N // 2, N // 2), Image.LANCZOS).save(os.path.join(HERE, "assets", "fx", "ice_frost.png"), optimize=True)
