"""Draws the runes of the magic walls over the glass (#484; scripts/view/ward_wall.gd): sixteen shapes for each arena, made
up for this game (not meant to be read), as one picture of 8 x 2 tiles.

    python tools/rink/make_ward_runes.py [--sheet=<png to look at>]

  ward_castle.png   chiselled frost runes: straight strokes, thick in the middle and pointed at the ends
  ward_tavern.png   chalk marks a regular would draw over a door: a tankard, a tally, a horseshoe, a six-petal flower ...
  ward_elven.png    leaf script: one stem runs on from tile to tile, each with its own leaves, curls and berries

assets/rink/ward_<look>.png: red the strokes, green the soft glow round them (the shader adds the two). Needs Pillow and
numpy. The same pictures every run.
"""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "rink")
TILE, COLS, ROWS, SS = 128, 8, 2, 4
N = TILE * SS

# --- castle: each a list of straight runs, x right and y down, 0..1
CASTLE = [
    [[(.5, .06), (.76, .38), (.5, .94), (.24, .38), (.5, .06)], [(.5, .27), (.5, .62)]],
    [[(.3, .07), (.3, .93)], [(.3, .18), (.74, .36)], [(.3, .43), (.74, .61)], [(.3, .68), (.74, .86)]],
    [[(.5, .08), (.73, .31), (.5, .54), (.27, .31), (.5, .08)], [(.5, .54), (.5, .93)], [(.5, .9), (.74, .7)]],
    [[(.2, .08), (.2, .92)], [(.8, .08), (.8, .92)], [(.5, .28), (.66, .5), (.5, .72), (.34, .5), (.5, .28)]],
    [[(.24, .34), (.5, .09), (.76, .34)], [(.24, .62), (.5, .37), (.76, .62)], [(.24, .9), (.5, .65), (.76, .9)]],
    [[(.5, .08), (.82, .29), (.82, .7), (.5, .92), (.18, .7), (.18, .29)], [(.5, .34), (.5, .66)]],
    [[(.5, .06), (.5, .28)], [(.5, .28), (.74, .5), (.5, .72), (.26, .5), (.5, .28)], [(.5, .72), (.5, .94)]],
    [[(.24, .1), (.76, .1), (.24, .9), (.76, .9), (.24, .1)]],
    [[(.3, .08), (.3, .9), (.76, .6)], [(.3, .46), (.62, .24)]],
    [[(.5, .07), (.68, .25), (.5, .43), (.32, .25), (.5, .07)], [(.5, .43), (.5, .57)],
     [(.5, .57), (.68, .75), (.5, .93), (.32, .75), (.5, .57)]],
    [[(.27, .1), (.73, .1), (.73, .52), (.27, .52), (.27, .1)], [(.5, .52), (.5, .93)], [(.5, .31), (.51, .32)]],
    [[(.2, .92), (.2, .64), (.5, .64), (.5, .36), (.8, .36), (.8, .08)]],
    [[(.68, .08), (.26, .5), (.68, .92)], [(.8, .3), (.6, .5), (.8, .7)]],
    [[(.64, .07), (.64, .93), (.24, .7), (.64, .48)], [(.64, .1), (.36, .27)]],
    [[(.2, .12), (.8, .12), (.5, .58), (.2, .12)], [(.5, .58), (.5, .93)]],
    [[(.12, .84), (.36, .32), (.5, .6), (.68, .14), (.88, .84), (.12, .84)]],
]


def line(d, a, b, w0, w1, wm=None):
    """A stroke from a to b (tile shares), w0 / wm / w1 wide at its start, middle and end."""
    ax, ay, bx, by = a[0] * N, a[1] * N, b[0] * N, b[1] * N
    L = math.hypot(bx - ax, by - ay) or 1.0
    nx, ny = -(by - ay) / L, (bx - ax) / L
    wm = max(w0, w1) if wm is None else wm
    mx, my = (ax + bx) / 2, (ay + by) / 2
    h = [w * N / 2 for w in (w0, wm, w1)]
    d.polygon([(ax + nx * h[0], ay + ny * h[0]), (mx + nx * h[1], my + ny * h[1]), (bx + nx * h[2], by + ny * h[2]),
               (bx - nx * h[2], by - ny * h[2]), (mx - nx * h[1], my - ny * h[1]), (ax - nx * h[0], ay - ny * h[0])], fill=255)


def castle(k):
    im = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(im)
    fit = lambda p: (0.13 + p[0] * 0.74, 0.1 + p[1] * 0.8)
    for run in CASTLE[k]:
        for a, b in zip(run, run[1:]):
            line(d, fit(a), fit(b), 0.05, 0.05, 0.085)
    return np.asarray(im, np.float32) / 255


# --- tavern: runs of points along curves, drawn with a wobbling hand
def arc(cx, cy, r, a0, a1, n=24, ry=None):
    ry = r if ry is None else ry
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
            for i in range(n + 1)]


def petals():
    out = [arc(.5, .5, .36, 0, 360, 40)]
    for i in range(6):
        a = math.radians(60 * i + 30)
        c = (.5 + .36 * math.cos(a), .5 + .36 * math.sin(a))
        b = 60 * i + 30 + 180
        out.append(arc(c[0], c[1], .36, b - 60, b + 60, 20))
    return out


TAVERN = [
    [[(.2, .15), (.2, .85)], [(.38, .15), (.37, .85)], [(.55, .15), (.56, .85)], [(.73, .15), (.73, .85)], [(.1, .72), (.86, .28)]],
    [[(.22, .3), (.26, .88), (.64, .88), (.68, .3)], arc(.45, .27, .24, 180, 360, 16, .14), arc(.68, .55, .18, -80, 80, 14)],
    [arc(.5, .5, .36, 0, 360, 40), [(.3, .2), (.3, .8)], [(.5, .14), (.5, .86)], [(.7, .2), (.7, .8)]],
    [[(.25, .88)] + arc(.5, .42, .3, 160, 380, 26) + [(.75, .88)], [(.14, .88), (.34, .88)], [(.66, .88), (.86, .88)]],
    [[(.18, .12), (.72, .8), (.9, .82)], [(.82, .12), (.28, .8), (.1, .82)]],
    [[(.2, .2), (.8, .2), (.8, .8), (.2, .8), (.2, .2)]] + [arc(x, y, .035, 0, 360, 8) for x, y in ((.36, .36), (.64, .36), (.5, .5), (.36, .64), (.64, .64))],
    [[(.5, .1), (.5, .9)], [(.15, .3), (.85, .7)], [(.15, .7), (.85, .3)]],
    [[(.5 + .037 * t * math.cos(t), .5 + .037 * t * math.sin(t)) for t in [i * .3 for i in range(2, 36)]]],
    [arc(.52, .5, .37, 60, 300, 26), arc(.68, .5, .3, 105, 255, 20)],
    [arc(.5, .26, .16, 0, 360, 20), [(.5, .42), (.5, .9)], [(.5, .72), (.7, .72)], [(.5, .88), (.74, .88)]],
    [[(.36, .9), (.36, .46), (.64, .46), (.64, .9), (.36, .9)], [(.5, .46), (.5, .36)], arc(.5, .22, .09, 0, 360, 14, .13)],
    [arc(.42, .5, .3, 25, 335, 26, .2), [(.69, .42), (.9, .26)], [(.69, .58), (.9, .74)], [(.9, .26), (.9, .74)], arc(.26, .46, .02, 0, 360, 6)],
    petals(),
    [[(.1 + .8 * i / 24, y + .06 * math.sin(i / 24 * 12.6)) for i in range(25)] for y in (.28, .5, .72)],
    [[(.16, .8), (.12, .28), (.34, .52), (.5, .18), (.66, .52), (.88, .28), (.84, .8), (.16, .8)]],
    [[(.16, .76), (.28, .62), (.3, .36)] + arc(.5, .36, .2, 180, 360, 14) + [(.72, .62), (.84, .76), (.16, .76)], arc(.5, .82, .06, 0, 360, 10)],
]


def tavern(k):
    rnd = random.Random(840 + k)
    im = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(im)
    for run in TAVERN[k]:
        ph = [rnd.uniform(0, 6.3) for _ in range(4)]
        pts = []
        for a, b in zip(run, run[1:]):
            m = max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) * 60))
            pts += [(a[0] + (b[0] - a[0]) * i / m, a[1] + (b[1] - a[1]) * i / m) for i in range(m)]
        pts.append(run[-1])
        for i, (x, y) in enumerate(pts):
            x = 0.12 + (x + .012 * math.sin(i * .23 + ph[0]) + .006 * math.sin(i * .71 + ph[1])) * .76
            y = 0.12 + (y + .012 * math.sin(i * .19 + ph[2]) + .006 * math.sin(i * .63 + ph[3])) * .76
            r = (.03 + .007 * math.sin(i * .31 + ph[1])) * N
            d.ellipse([x * N - r, y * N - r, x * N + r, y * N + r], fill=255)
    a = np.asarray(im, np.float32) / 255
    # the board's grain takes some of the chalk away
    g = np.random.default_rng(900 + k)
    fine = np.asarray(Image.fromarray((g.random((N // 5, N // 5)) * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC), np.float32) / 255
    wide = np.asarray(Image.fromarray((g.random((N // 40, N // 14)) * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC), np.float32) / 255
    return a * np.clip((fine * .6 + wide * .5 - .22) * 3.2, 0.12, 1)


# --- elven: a stem at the same height at both edges of every tile
STEM = 0.66


def leaf(d, x, y, ang, size, fat=0.34):
    a = math.radians(ang)
    pts = []
    for i in range(21):
        t = i / 20
        pts.append((t * size, math.sin(math.pi * t ** 0.8) * size * fat * .5))
    pts += [(px, -py) for px, py in reversed(pts)]
    ca, sa = math.cos(a), math.sin(a)
    d.polygon([((x + px * ca - py * sa) * N, (y + px * sa + py * ca) * N) for px, py in pts], fill=255)
    e = (x + size * .86 * ca, y + size * .86 * sa)
    s = (x + size * .16 * ca, y + size * .16 * sa)
    d.line([s[0] * N, s[1] * N, e[0] * N, e[1] * N], fill=0, width=int(.011 * N))   # its vein


def curl(d, x, y, ang, size, turn):
    a, step = math.radians(ang), size / 26
    for i in range(44):
        r = (.02 - .009 * i / 44) * N
        d.ellipse([x * N - r, y * N - r, x * N + r, y * N + r], fill=255)
        x += step * math.cos(a)
        y += step * math.sin(a)
        a += math.radians(turn) * (.3 + 1.5 * (i / 44) ** 1.4)


def elven(k):
    rnd = random.Random(203 + k * 31)
    im = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(im)
    amp = rnd.choice([-.035, .035, .05, -.05])
    y_at = lambda x: STEM + amp * math.sin(2 * math.pi * x) * math.sin(math.pi * x)
    for i in range(N // 2 + 1):
        x = i / (N / 2)
        r = .019 * N
        d.ellipse([x * N - r, y_at(x) * N - r, x * N + r, y_at(x) * N + r], fill=255)
    kind = k % 8
    up = lambda x, ang, s: leaf(d, x, y_at(x), -ang, s)
    if kind == 0:
        up(.5, 90, .5); up(.38, 135, .27); up(.62, 45, .27)
    elif kind == 1:
        curl(d, .3, y_at(.3), -75, .62, 13); up(.72, 60, .3); up(.6, -50, .22)
    elif kind == 2:
        up(.26, 70, .36); up(.5, 70, .46); up(.74, 70, .36)
    elif kind == 3:
        curl(d, .66, y_at(.66), -105, .62, -13); up(.3, 110, .34); up(.45, -120, .22)
    elif kind == 4:
        up(.5, 125, .44); up(.5, 55, .44); up(.5, -90, .22)
    elif kind == 5:
        up(.3, 55, .42)
        for bx, by in ((.66, .4), (.78, .3), (.8, .47)):
            d.line([.62 * N, y_at(.62) * N, bx * N, by * N], fill=255, width=int(.022 * N))
            d.ellipse([(bx - .05) * N, (by - .05) * N, (bx + .05) * N, (by + .05) * N], fill=255)
    elif kind == 6:
        curl(d, .5, y_at(.5), -90, .56, 15); curl(d, .46, y_at(.46), -92, .56, -15); up(.5, -90, .22)
    else:
        up(.3, 95, .5); up(.56, 60, .34); up(.76, 35, .24); up(.4, -55, .2)
    a = np.asarray(im, np.float32) / 255
    if k >= 8:      # the second row: the same hand, read from the other side
        a = a[:, ::-1]
    return a


def picture(draw):
    big = np.zeros((ROWS * TILE, COLS * TILE, 3), np.float32)
    for k in range(COLS * ROWS):
        a = draw(k)
        s = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((TILE, TILE), Image.LANCZOS), np.float32) / 255
        wide = np.tile(s, (1, 3)) if draw is elven else np.pad(s, ((0, 0), (TILE, TILE)))
        im = Image.fromarray((np.clip(wide, 0, 1) * 255).astype(np.uint8))
        glow = np.asarray(im.filter(ImageFilter.GaussianBlur(TILE * .055)), np.float32) / 255 * 1.6
        r, c = divmod(k, COLS)
        t = big[r * TILE:(r + 1) * TILE, c * TILE:(c + 1) * TILE]
        t[..., 0], t[..., 1] = s, np.clip(glow[:, TILE:2 * TILE], 0, 1)
        edge = np.minimum(np.arange(TILE), np.arange(TILE)[::-1]) / 5.0
        t[..., 1] *= np.clip(edge, 0, 1)[:, None]
        if draw is not elven:
            t[..., 1] *= np.clip(edge, 0, 1)[None, :]
    return Image.fromarray((np.clip(big, 0, 1) * 255 + .5).astype(np.uint8))


def main():
    rows = []
    for look, draw in (("castle", castle), ("tavern", tavern), ("elven", elven)):
        im = picture(draw)
        im.save(os.path.join(OUT, "ward_%s.png" % look), optimize=True)
        print("WARD ward_%s.png %d x %d" % (look, *im.size))
        rows.append(np.asarray(im))
    for a in sys.argv[1:]:
        if a.startswith("--sheet="):
            a = a[8:]
            v = np.concatenate(rows).astype(np.float32)
            Image.fromarray(np.clip(v[..., 0] + .35 * v[..., 1], 0, 255).astype(np.uint8)).save(a)


if __name__ == "__main__":
    main()
