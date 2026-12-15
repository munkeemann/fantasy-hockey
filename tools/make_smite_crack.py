"""The Paladin's smite crack (#123): a sun-shaped crack in the ice, jagged rays out from the middle to the edge of the
reach, some forking, dark in the ice with a gold glow along them and a burst of light in the middle. #155: the long
rays end exactly on a thin jagged rim crack at EDGE of the half-width, so the marks have one clear outer edge;
scripts/view/smite_fx.gd (its CRACK_EDGE, the same number) lays that edge at Match.SMITE_R, the smite's reach. Writes
assets/fx/smite_crack.png (RGBA, 512 px).
Free (Pillow only). Run: python tools/make_smite_crack.py [--seed=N]"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "fx", "smite_crack.png")
N = 512
RAYS = 16
EDGE = 0.96          # the rim, a share of the half-width (smite_fx.gd CRACK_EDGE must match)


def ray(lines, rng, p, a, length, w, depth=0, rim=None):
    """A jagged ray from p at angle a. With rim=(cx, cy, r) it walks on until it reaches that circle, its last step
    ending exactly on it (#155: the long rays touch the rim)."""
    steps = max(int(length / 10), 1)
    x, y = p
    for k in range(steps * 3 if rim else steps):
        u = min(k / steps, 1.0) if not rim else min(math.hypot(x - rim[0], y - rim[1]) / rim[2], 1.0)
        aa = a + rng.uniform(-0.35, 0.35)
        nx, ny = x + math.cos(aa) * 10, y + math.sin(aa) * 10
        if rim:
            cx, cy, r = rim
            if math.hypot(nx - cx, ny - cy) >= r:
                ang = math.atan2(ny - cy, nx - cx)
                lines.append(((x, y), (cx + math.cos(ang) * r, cy + math.sin(ang) * r), max(w * (1 - u) + 1.5 * u, 1.2)))
                return
        lines.append(((x, y), (nx, ny), max(w * (1 - u) + 1.5 * u, 1.2)))
        x, y = nx, ny
        if depth < 2 and w > 2.5 and 0.25 < u < 0.8 and rng.random() < 0.12:
            ray(lines, rng, (x, y), a + rng.uniform(0.35, 0.7) * rng.choice((-1, 1)), length * (1 - u) * 0.6, w * 0.7,
                depth + 1)


def main():
    seed = 123
    for a in sys.argv[1:]:
        if a.startswith("--seed="):
            seed = int(a.split("=")[1])
    rng = random.Random(seed)
    c = N / 2
    full = N / 2 * EDGE
    lines = []
    for i in range(RAYS):
        a = math.tau * (i + rng.uniform(-0.25, 0.25)) / RAYS
        if i % 2 == 0:
            ray(lines, rng, (c, c), a, full, 10.0, rim=(c, c, full))
        else:
            ray(lines, rng, (c, c), a, full * rng.uniform(0.6, 0.82), 10.0)
    # the rim (#155): a thin jagged crack all the way round at the reach, so the edge reads at a glance
    segs = 120
    first = prev = None
    for k in range(segs):
        ang = math.tau * k / segs
        rr = full - rng.uniform(0.0, 4.0)
        pt = (c + math.cos(ang) * rr, c + math.sin(ang) * rr)
        if prev is not None:
            lines.append((prev, pt, 4.0))
        else:
            first = pt
        prev = pt
    lines.append((prev, first, 4.0))
    glow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for p, q, w in lines:
        gd.line([p, q], fill=(255, 170, 40, 235), width=int(w + 12))
    glow = glow.filter(ImageFilter.GaussianBlur(6))
    core = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core)
    for p, q, w in lines:
        cd.line([p, q], fill=(70, 40, 5, 245), width=int(w + 4))
    for p, q, w in lines:
        cd.line([p, q], fill=(255, 225, 120, 255), width=max(int(w), 1))
    sun = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sun)
    for r in range(80, 0, -2):
        k = (1 - r / 80) ** 1.2
        sd.ellipse([c - r, c - r, c + r, c + r], fill=(255, 190, 70, int(245 * k)))
    out = Image.alpha_composite(Image.alpha_composite(glow, sun), core)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    out.save(OUT)
    print("wrote", os.path.relpath(OUT, ROOT), "(%d rays, %d strokes)" % (RAYS, len(lines)))


if __name__ == "__main__":
    main()
