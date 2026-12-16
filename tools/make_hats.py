"""The paint for the hats the crowd throws on a hat trick (#300): one sheet, a row a hat, in the skaters' soft,
hand-painted look. Free, drawn with Pillow. The shapes are built in code (scripts/view/hat_shower.gd, KINDS): across a
row is once round the hat, down it from the brim's edge to the top.

    python tools/make_hats.py      writes assets/fx/hats.png, then --import
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

W, ROW = 512, 192         # one row: HatShower.ROWS of them (wizard, cap, straw, jester, kettle, lining and trim)
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rng = random.Random(300)


def noise(w, h, cx, cy, lo=0, hi=255):
    """Soft blotches, the same at both ends (it goes round the hat)."""
    small = Image.new("L", (cx + 3, cy))
    for y in range(cy):
        row = [rng.randint(lo, hi) for _ in range(cx)]
        for x in range(cx + 3):
            small.putpixel((x, y), row[x % cx])
    big = small.resize((round(w * (cx + 3) / cx), h), Image.BICUBIC)
    off = round(w / cx)
    return big.crop((off, 0, off + w, h))


def mix(a, b, t):
    return tuple(round(p + (q - p) * t) for p, q in zip(a, b))


def cloth(base, dark, light, strokes=160, up=True):
    """Painted cloth: the base colour, darker blotches, light brush strokes, darker toward the brim side."""
    im = Image.new("RGB", (W, ROW), base)
    im = Image.composite(Image.new("RGB", (W, ROW), dark), im, noise(W, ROW, 9, 4, 0, 150))
    im = Image.composite(Image.new("RGB", (W, ROW), light), im, noise(W, ROW, 14, 5, 0, 120))
    m = Image.new("L", (W * 2, ROW * 2), 0)
    d = ImageDraw.Draw(m)
    for _ in range(strokes):
        x, y = rng.uniform(0, W * 2), rng.uniform(0, ROW * 2)
        n = rng.uniform(10, 34)
        d.line((x, y, x + rng.uniform(-7, 7), y + n) if up else (x, y, x + n * 2, y + rng.uniform(-3, 3)),
               fill=rng.randint(30, 85), width=rng.randint(2, 5))
    m = m.filter(ImageFilter.GaussianBlur(1.2)).resize((W, ROW), Image.LANCZOS)
    return Image.composite(Image.new("RGB", (W, ROW), light), im, m)


def band(im, v0, v1, col, dark, light):
    """A band round it from v0 to v1 (0 the brim's edge, 1 the top): an edge of shade, a painted highlight."""
    y0, y1 = v0 * ROW, v1 * ROW
    d = ImageDraw.Draw(im)
    d.rectangle((0, y0 - 2, W, y1 + 2), fill=dark)
    d.rectangle((0, y0, W, y1), fill=col)
    for _ in range(26):
        x = rng.uniform(0, W)
        d.line((x, y0 + (y1 - y0) * 0.35, x + rng.uniform(8, 26), y0 + (y1 - y0) * 0.35), fill=mix(col, light, 0.6), width=2)


def star(d, x, y, r, col):
    """(Wide on the sheet: a row is stretched about 2.6 times as tall as wide up the cone.)"""
    pts = []
    for k in range(10):
        a = -math.pi / 2 + math.pi * k / 5
        q = r if k % 2 == 0 else r * 0.42
        pts.append((x + math.cos(a) * q * 2.6, y + math.sin(a) * q))
    d.polygon(pts, fill=col)


rows = []
# wizard: plum wool, an old gold band, gold stars up the cone
im = cloth((104, 62, 122), (62, 36, 84), (148, 102, 160))
band(im, 0.34, 0.43, (206, 160, 74), (70, 40, 60), (250, 220, 150))
d = ImageDraw.Draw(im)
for k in range(6):
    star(d, W * (k + 0.5) / 6, ROW * (0.56 if k % 2 else 0.7), 13 - 2 * (k % 2 == 0), (238, 198, 108))
d.rectangle((0, 0, W, 5), fill=(74, 44, 92))
rows.append(im)
# feathered cap: russet felt, a dark cord
im = cloth((150, 78, 56), (98, 46, 40), (194, 122, 88))
band(im, 0.37, 0.46, (72, 44, 38), (52, 30, 28), (150, 110, 80))
ImageDraw.Draw(im).rectangle((0, 0, W, 4), fill=(196, 130, 92))
rows.append(im)
# straw: plaited rounds, a wine ribbon
im = cloth((222, 184, 104), (176, 130, 62), (246, 218, 150), 60)
d = ImageDraw.Draw(im)
for y in range(0, ROW, 12):
    d.line((0, y, W, y), fill=(168, 124, 62), width=1)
    for x in range((y // 12 % 2) * 6, W, 12):
        d.line((x, y + 1, x + 5, y + 11), fill=(196, 150, 78) if (x // 12) % 3 else (250, 226, 164), width=2)
im = im.filter(ImageFilter.GaussianBlur(0.6))
band(im, 0.49, 0.62, (138, 48, 56), (92, 60, 40), (196, 100, 100))
rows.append(im)
# jester: panels of wine and mustard all the way round (each horn crosses two)
im = cloth((216, 168, 70), (170, 118, 46), (244, 208, 122))
wine = cloth((146, 44, 62), (96, 26, 48), (190, 86, 96))
m = Image.new("L", (W, ROW), 0)
d = ImageDraw.Draw(m)
for k in range(0, 6, 2):
    d.rectangle((W * k / 6, 0, W * (k + 1) / 6 - 1, ROW), fill=255)
im.paste(wine, (0, 0), m)
d = ImageDraw.Draw(im)
for k in range(6):
    d.line((W * k / 6, 0, W * k / 6, ROW), fill=(84, 40, 36), width=2)
band(im, 0.02, 0.2, (232, 214, 178), (110, 70, 50), (255, 246, 220))
rows.append(im)
# kettle helm: worn iron, rivets, a dent or two, a little rust under the ridge
im = cloth((132, 138, 148), (84, 88, 100), (186, 192, 202), 120, up=False)
rust = Image.new("L", (W, ROW), 0)
ImageDraw.Draw(rust).rectangle((0, ROW * 0.36, W, ROW * 0.5), fill=110)
rust = ImageChops.multiply(rust.filter(ImageFilter.GaussianBlur(6)), noise(W, ROW, 16, 4))
im = Image.composite(Image.new("RGB", (W, ROW), (126, 84, 60)), im, rust)
d = ImageDraw.Draw(im)
d.rectangle((0, 0, W, 6), fill=(176, 182, 192))
d.line((0, 8, W, 8), fill=(78, 80, 92), width=2)
d.line((0, ROW * 0.4, W, ROW * 0.4), fill=(70, 72, 84), width=3)
for k in range(12):
    x, y = W * (k + 0.5) / 12, ROW * 0.49
    d.ellipse((x - 7, y - 5, x + 7, y + 8), fill=(70, 72, 84))
    d.ellipse((x - 6, y - 7, x + 6, y + 5), fill=(206, 210, 218))
for k in range(4):     # the skull's four ribs, hammered
    x = W * (k + 0.5) / 4
    d.rectangle((x - 9, ROW * 0.56, x + 9, ROW), fill=(112, 116, 128))
    d.line((x - 9, ROW * 0.56, x - 9, ROW), fill=(196, 200, 210), width=2)
    d.line((x + 9, ROW * 0.56, x + 9, ROW), fill=(72, 74, 86), width=2)
rows.append(im.filter(ImageFilter.GaussianBlur(0.5)))
# lining (0-0.5 across), a cream feather (0.5-0.75), a brass bell (0.75-1)
im = cloth((74, 56, 50), (44, 34, 36), (104, 82, 68))
f = cloth((238, 226, 198), (206, 184, 150), (255, 250, 236), 40)
d = ImageDraw.Draw(f)
for x in range(0, W, 9):
    d.line((x, ROW * 0.5, x + 14, 0), fill=(206, 188, 156), width=1)
    d.line((x, ROW * 0.5, x + 14, ROW), fill=(206, 188, 156), width=1)
d.line((0, ROW * 0.5, W, ROW * 0.5), fill=(150, 112, 78), width=4)
im.paste(f.crop((0, 0, W // 4, ROW)), (W // 2, 0))
b = cloth((220, 176, 82), (156, 110, 44), (255, 236, 160), 40)
im.paste(b.crop((0, 0, W // 4, ROW)), (W * 3 // 4, 0))
rows.append(im)

out = Image.new("RGB", (W, ROW * len(rows)))
for k, r in enumerate(rows):
    out.paste(r, (0, ROW * k))
path = os.path.join(HERE, "assets", "fx", "hats.png")
out.save(path, optimize=True)
print("assets/fx/hats.png", out.size, os.path.getsize(path) // 1024, "KB")
