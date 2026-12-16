"""The compendium's old book (#286), painted with numpy and Pillow: no bought or downloaded pictures.

    python tools/make_tome.py      writes assets/ui/tome/*, then --import (needs numpy)

  tome.webp     the open book (parchment, gutter, ruled margins, leather cover, brass corners), clear round it
  desk.jpg      the candlelit table it lies on
  arch.webp     the gilded arch the class's figure stands in
  ribbon*.png   the section bookmarks: _blue (there), _red (the one that is open), _gold (the focus)
  leaf.png      gold leaf in an ink border: what has the focus, 9-slice
  shade.png     the soft shadow at the figure's feet
  flourish.png  the pen stroke between two parts of a page
The same picture every time (one seed). Sizes are the screen's 1600 x 900 units times S.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 1.28                        # 1600 units -> 2048 px
W, H = 1600, 836                # the book, in the screen's units
RIM = 11                        # the cover, seen round the pages
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui", "tome")
INK = (58, 34, 20)
RED = (122, 26, 18)
rng = np.random.default_rng(286)


def noise(w, h, cell, octaves=4, stretch=(1.0, 1.0)):
    """Soft noise, 0..1, its largest lumps `cell` px across."""
    out, amp, total = np.zeros((h, w), np.float32), 1.0, 0.0
    for _ in range(octaves):
        gw, gh = max(2, int(w / cell / stretch[0]) + 2), max(2, int(h / cell / stretch[1]) + 2)
        g = Image.fromarray((rng.random((gh, gw)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        out += np.asarray(g, np.float32) / 255.0 * amp
        total += amp
        amp *= 0.55
        cell = max(1.5, cell / 2.1)
    out /= total
    return np.clip((out - 0.5) * 1.7 + 0.5, 0.0, 1.0)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a * (1 - t[..., None]) + np.array(b, np.float32) * t[..., None]


def parchment(w, h):
    """Old calfskin: warm cream, cloudy, fibres and pores, a few stains."""
    img = np.zeros((h, w, 3), np.float32) + np.array((233, 211, 166), np.float32)
    img = mix(img, (222, 194, 142), noise(w, h, 420) * 0.75)
    img = mix(img, (243, 226, 188), smooth(0.5, 0.95, noise(w, h, 260)) * 0.7)
    fib = noise(w, h, 5, 2, (14, 1)) - 0.5
    img += fib[..., None] * 9 + (noise(w, h, 3, 1) - 0.5)[..., None] * 9
    img = mix(img, (186, 150, 98), smooth(0.86, 1.0, noise(w, h, 7, 2)) * 0.14)     # foxing
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    for _ in range(11):     # water and wine: a pale middle, a darker rim
        cx, cy, r = rng.random() * w, rng.random() * h, (40 + 130 * rng.random()) * S
        d = np.hypot(xx - cx, (yy - cy) * 1.1) + (noise(w, h, 90, 3) - 0.5) * r * 0.8
        img = mix(img, (178, 138, 84), (np.exp(-((d - r) / (5 * S)) ** 2) * 0.24 + smooth(r, r * 0.6, d) * 0.07))
    return img


def curl(d, x, y, a, size, turn, w, col):
    """A pen curl: a line that tightens into a spiral, thinning as it goes."""
    pts, n = [], 46
    for i in range(n):
        t = i / n
        a += turn * (0.05 + 0.26 * t)
        x += math.cos(a) * size / n * (1.9 - 1.5 * t)
        y += math.sin(a) * size / n * (1.9 - 1.5 * t)
        pts.append((x, y))
        r = w * (1.0 - 0.6 * t)
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)
    d.ellipse((x - w * 1.5, y - w * 1.5, x + w * 1.5, y + w * 1.5), fill=col)
    return pts


def leafy(d, x, y, a, size, col):
    tip = (x + math.cos(a) * size, y + math.sin(a) * size)
    b = [(x + math.cos(a + s) * size * 0.55, y + math.sin(a + s) * size * 0.55) for s in (0.5, -0.5)]
    d.polygon([(x, y), b[0], tip, b[1]], fill=col)


def book():
    w, h = round(W * S), round(H * S)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / S
    v = yy / S
    img = parchment(w, h)
    mid = np.abs(u - W / 2)
    # Each leaf swells up beside the fold and dives into it.
    img *= (1.0 + 0.05 * np.exp(-((mid - 105) / 60) ** 2))[..., None]
    img = mix(img, (70, 40, 20), 0.80 * np.exp(-mid / 9.0) + 0.30 * np.exp(-(mid / 20.0) ** 2))
    # Worn darker toward the outside.
    edge = np.minimum(np.minimum(u, W - u), np.minimum(v, H - v))
    wob = (noise(w, h, 70, 5) - 0.5)
    img = mix(img, (150, 104, 56), smooth(46, 14, edge + wob * 34) * 0.58)
    img = mix(img, (74, 42, 20), smooth(26, 12, edge + wob * 14) * 0.62)
    # Candlelight from the upper left.
    light = 1.05 - 0.09 * np.hypot((u - 560) / 1100, (v - 260) / 700)
    img *= np.stack([light, light * 0.995, light * 0.97], -1)
    page = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))

    # Pen work: the ruled margins and the curls at their corners, drawn big and brought down.
    k = 2
    pen = Image.new("L", (w * k, h * k), 0)
    d = ImageDraw.Draw(pen)
    q = S * k
    for x0, x1 in ((26, W / 2 - 22), (W / 2 + 22, W - 26)):
        for off, pw in ((0, 2.0), (5, 0.9)):
            a = [(x0 + off) * q, (25 + off) * q, (x1 - off) * q, (H - 25 - off) * q]
            d.rectangle(a, outline=255, width=max(1, round(pw * q)))
        for cx, sx in ((x0, 1), (x1, -1)):
            for cy, sy in ((25, 1), (H - 25, -1)):
                # a little knot over the corner
                for r, pw in ((9, 1.8), (4.5, 1.8)):
                    d.ellipse([(cx - r) * q, (cy - r) * q, (cx + r) * q, (cy + r) * q], outline=255, width=round(pw * q))
                d.ellipse([(cx - 2) * q, (cy - 2) * q, (cx + 2) * q, (cy + 2) * q], fill=255)
    worn = Image.fromarray((np.clip(0.45 + noise(w, h, 60, 3) * 0.6, 0, 1) * 200).astype(np.uint8))
    pen = pen.resize((w, h), Image.LANCZOS)
    pen = Image.composite(pen, Image.new("L", (w, h), 0), worn)
    page.paste(Image.new("RGB", (w, h), RED), (0, 0), pen)

    # The cover under it, the block of leaves between.
    lea = noise(w, h, 26, 4)
    cover = np.zeros((h, w, 3), np.float32) + np.array((74, 36, 20), np.float32)
    cover = cover * (0.55 + 0.8 * lea)[..., None]
    cover = mix(cover, (30, 14, 8), smooth(4, 0, edge) * 0.8)
    inner = edge + wob * 7 - RIM
    stack = 0.72 + 0.22 * np.sin(inner * 2.6)       # the edges of the leaves below
    leaves = np.stack([stack * 190, stack * 154, stack * 100], -1)
    res = np.where((inner > 0)[..., None], leaves, cover)
    top = inner - 5 + (noise(w, h, 16, 3) - 0.5) * 6   # the ragged edge of the open leaf
    res = mix(res, (20, 10, 4), smooth(-4, 0, top) * smooth(4, 0, top) * 0.55)
    a = smooth(0, 1.2, top)[..., None]
    res = res * (1 - a) + np.asarray(page, np.float32) * a
    res = mix(res, (14, 8, 4), smooth(3, 0, inner) * (inner < 3) * (inner > -3) * 0.5)

    # Round corners, brass on them.
    r = 18.0
    cx = np.minimum(u, W - u)
    cy = np.minimum(v, H - v)
    out = np.where((cx < r) & (cy < r), np.hypot(r - cx, r - cy) - r, -np.minimum(cx, cy))
    alpha = smooth(0.8, -0.8, out)
    brass = (cx + cy) < 58 + 5 * np.sin(np.arctan2(cy, cx) * 8)
    shine = 0.55 + 0.75 * noise(w, h, 40, 3) + 0.25 * np.sin((u - v) * 0.16)
    metal = np.stack([shine * 178, shine * 132, shine * 62], -1)
    rim_b = smooth(6, 0, np.abs((cx + cy) - 58 - 5 * np.sin(np.arctan2(cy, cx) * 8)))
    metal = mix(metal, (60, 36, 12), rim_b * 0.8 + smooth(3, 0, np.minimum(cx, cy)) * 0.5)
    stud = np.hypot(cx - 17, cy - 17)
    metal = mix(metal, (250, 220, 150), smooth(5, 2, np.hypot(cx - 15.5, cy - 15.5)) * 0.8)
    metal = mix(metal, (50, 28, 10), smooth(1.6, 0, np.abs(stud - 6.5)) * 0.8)
    res = np.where(brass[..., None], metal, res)
    shade = smooth(8, 0, (cx + cy) - 60) * ~brass
    res = mix(res, (20, 10, 4), shade * 0.45)
    rgba = np.dstack([np.clip(res, 0, 255), alpha * 255]).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "tome.webp"), quality=90, method=6)


def desk():
    w, h = 1280, 800
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    grain = noise(w, h, 10, 4, (40, 1))
    img = np.zeros((h, w, 3), np.float32) + np.array((66, 40, 24), np.float32)
    img *= (0.45 + 0.9 * grain)[..., None]
    for y in (0, 168, 330, 505, 668):     # planks
        img = mix(img, (8, 4, 2), smooth(5, 0, np.abs(yy - y + (noise(w, h, 80, 2) - 0.5) * 5)) * 0.9)
    img *= (0.5 + 0.55 * np.exp(-((xx - w * 0.3) / 520) ** 2))[..., None]
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "desk.jpg"), quality=86)


def gold(w, h):
    g = 0.72 + 0.4 * noise(w, h, 34, 4) + 0.1 * (noise(w, h, 4, 2) - 0.5)
    return np.stack([g * 226, g * 172, g * 74], -1)


def arch():
    """400 x 610 units: an arched window in gold leaf and ink; inside, a faint wash of sky and the ground's hatching."""
    aw, ah = 400, 610
    w, h = round(aw * S), round(ah * S)
    k = 3
    q = S * k

    def shape(grow):
        m = Image.new("L", (w * k, h * k), 0)
        d = ImageDraw.Draw(m)
        x0, x1 = (34 - grow) * q, (aw - 34 + grow) * q
        r = (x1 - x0) / 2
        top = (32 - grow) * q
        d.ellipse([x0, top, x1, top + 2 * r], fill=255)
        d.rectangle([x0, top + r, x1, (ah - 34 + grow) * q], fill=255)
        return np.asarray(m.resize((w, h), Image.LANCZOS), np.float32) / 255.0

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / S, yy / S
    col = np.zeros((h, w, 3), np.float32) + np.array(INK, np.float32)
    a = np.zeros((h, w), np.float32)
    # the wash inside
    ins = shape(0)
    cloud = noise(w, h, 130, 4)
    sky = np.exp(-((v - 120) / 220) ** 2) * (0.35 + 0.65 * cloud)
    wash = np.zeros((h, w, 3), np.float32) + np.array((88, 112, 126), np.float32)
    wash = mix(wash, (120, 84, 44), smooth(380, 520, v))
    col, a = wash, ins * (0.10 + 0.42 * sky + 0.26 * smooth(430, 560, v) * (0.6 + 0.6 * cloud))
    # the ground's pen strokes
    pen = Image.new("L", (w * k, h * k), 0)
    d = ImageDraw.Draw(pen)
    for i in range(86):
        y = 532 + 40 * (i / 86) ** 0.8 + rng.random() * 6
        x = 44 + rng.random() * 312
        ln = 14 + rng.random() * 44
        d.line([(x * q, y * q), ((x + ln) * q, (y + rng.random() * 2 - 1) * q)], fill=190, width=round(1.1 * q))
    p = np.asarray(pen.resize((w, h), Image.LANCZOS), np.float32) / 255.0 * ins
    # ink, gold, ink
    lines = np.clip(shape(1.4) - shape(-1.0), 0, 1) + np.clip(shape(16) - shape(13.6), 0, 1) + np.clip(shape(21) - shape(20), 0, 1) * 0.8
    band = np.clip(shape(14) - shape(1), 0, 1)
    beads = (np.sin(np.where(v > 210, v, np.arctan2(v - 200, u - 200) * 170) * 0.30) > 0.72) * band
    leaf = gold(w, h)
    col = col * (1 - band[..., None]) + leaf * band[..., None]
    a = np.maximum(a, band)
    ink = np.clip(lines + p * 0.6 + beads * 0.55, 0, 1)
    col = mix(col, INK, ink)
    a = np.maximum(a, ink)
    Image.fromarray(np.dstack([np.clip(col, 0, 255), a * 255]).astype(np.uint8), "RGBA").save(os.path.join(OUT, "arch.webp"), quality=90, method=6)


def ribbons():
    """96 x 72 px: a silk bookmark hanging from the top of the book, swallow-tailed. 9-slice: the tail stays."""
    for name, base in (("blue", (62, 84, 104)), ("red", (134, 26, 20)), ("gold", (0, 0, 0))):
        w, h, k = 96, 72, 4
        m = Image.new("L", (w * k, h * k), 0)
        ImageDraw.Draw(m).polygon([(3 * k, 0), ((w - 3) * k, 0), ((w - 3) * k, (h - 3) * k), (w // 2 * k, (h - 13) * k), (3 * k, (h - 3) * k)], fill=255)
        small = np.asarray(m.resize((w, h), Image.LANCZOS), np.float32) / 255.0
        ins = np.asarray(m.filter(ImageFilter.MinFilter(13)).resize((w, h), Image.LANCZOS), np.float32) / 255.0
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        weave = 0.94 + 0.06 * np.sin(yy * 2.1) + 0.05 * np.sin(xx * 1.7)
        col = gold(w, h) * 1.08 if name == "gold" else np.zeros((h, w, 3), np.float32) + np.array(base, np.float32)
        col = col * (weave * (0.72 + 0.4 * smooth(0, 22, yy)))[..., None]
        rim = INK if name == "gold" else tuple(int(c * 0.45) for c in base)
        col = mix(col, rim, 1 - ins)
        if name != "gold":     # a gold thread down each side
            col = mix(col, (206, 160, 84), ((np.abs(xx - 9) < 1) | (np.abs(xx - (w - 10)) < 1)) * 0.75)
        blur = np.asarray(Image.fromarray((small * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2)), np.float32) / 255.0
        a = np.maximum(small, blur * 0.5)
        col = mix(col, (24, 12, 6), 1 - small)
        Image.fromarray(np.dstack([np.clip(col, 0, 255), a * 255]).astype(np.uint8), "RGBA").save(os.path.join(OUT, "ribbon_%s.png" % name))


def leaf():
    w, h = 96, 64
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    e = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) + (noise(w, h, 12, 2) - 0.5) * 1.6
    col = gold(w, h) * 1.1
    col = mix(col, INK, smooth(5.2, 4.0, e) + smooth(1.2, 0.3, np.abs(e - 7.6)) * 0.7)
    a = smooth(0.4, 1.6, e)
    Image.fromarray(np.dstack([np.clip(col, 0, 255), a * 255]).astype(np.uint8), "RGBA").save(os.path.join(OUT, "leaf.png"))


def shade():
    n = 128
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    a = smooth(1.0, 0.1, np.hypot(xx - (n - 1) / 2, yy - (n - 1) / 2) / (n / 2)) * 190
    Image.fromarray(np.dstack([np.full((n, n), c, np.float32) for c in (26, 13, 6)] + [a]).astype(np.uint8), "RGBA").save(os.path.join(OUT, "shade.png"))


def flourish():
    w, h, k = 360, 28, 4
    m = Image.new("L", (w * k, h * k), 0)
    d = ImageDraw.Draw(m)
    y = h * k / 2
    for s in (1, -1):
        x0 = w * k / 2 + s * 14 * k
        for i in range(120):     # a stroke that swells and thins
            t = i / 119
            x = x0 + s * t * (w / 2 - 20) * k
            r = (0.45 + 1.1 * math.sin(math.pi * min(1, t * 1.25)) ** 2 * (1 - t)) * k
            yy = y + math.sin(t * math.pi * 2) * 3.0 * k * (1 - t)
            d.ellipse([x - r, yy - r, x + r, yy + r], fill=255)
        for o in (-1, 1):
            curl(d, x0 + s * 26 * k, y, (0 if s > 0 else math.pi) - s * o * 0.5, 30 * k, s * o, 0.9 * k, 255)
        leafy(d, x0 + s * 2 * k, y, 0 if s > 0 else math.pi, 13 * k, 255)
    d.polygon([(w * k / 2 + a * k, y + b * k) for a, b in ((0, -8), (7, 0), (0, 8), (-7, 0))], fill=255)
    d.ellipse([w * k / 2 - 2 * k, y - 2 * k, w * k / 2 + 2 * k, y + 2 * k], fill=0)
    m = m.resize((w, h), Image.LANCZOS)
    img = Image.new("RGBA", (w, h), RED + (0,))
    img.putalpha(m)
    img.save(os.path.join(OUT, "flourish.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for part in (book, desk, arch, ribbons, leaf, shade, flourish):
        part()
    for f in sorted(os.listdir(OUT)):
        if f.endswith((".webp", ".jpg", ".png")):
            print("%-14s %5d KB  %s" % (f, os.path.getsize(os.path.join(OUT, f)) // 1024, Image.open(os.path.join(OUT, f)).size))
