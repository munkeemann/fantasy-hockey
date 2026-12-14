"""Paints the rink's and the arena's textures into assets/rink/ (scripts/view/rink_view.gd, puck_view.gd). Procedural
and seeded, so a rerun writes the same pictures; needs only Pillow. Every size on the ice comes from
scripts/sim/rink.gd (read from the file, so the markings move when the rink does); layout.json records what was used
and tools/rink/rink_check.gd compares it with Rink's constants.

    python tools/rink/make_rink_textures.py [--only=ice,crowd,...]

ice.jpg        2048 x 4096, the whole ice (x across = u, z along = v, z = -HALF_L at the top): a faintly cloudy white
               with skate marks, the red centre line and goal lines, blue lines, the faceoff circles, dots and hash
               marks, the blue creases, the goalie trapezoids and the Frostbreak crest at centre ice.
ice_detail.png 512 x 512 tiling fine scratches (multiplied over the ice up close, 4 m a tile).
ice_marks.png  2048 x 4096, the markings and crest of ice.jpg alone (alpha), for the ice looks (#185,
               assets/rink/ice.gdshader); ice_layers.png 1024 x 1024 tiling: R skate scratches, G cracks, B trapped
               bubbles, A cloud; ice_snow.png 256 x 512 over the ice: where snow builds up (boards, corners, creases).
crest.png      the Frostbreak crest with its white background keyed out (from docs/rink/concepts/crest_src.jpg, a
               Gemini picture); also on the banners and the puck.
boards.jpg     1024 x 256 tiling board face, 4 m x 1.1 m: upright oak planks, an iron band with rivets near the top.
stone.jpg      1024 x 1024 tiling ashlar (4 m): the stands, the walls, the towers' stand-ins.
flags.jpg      1024 x 1024 tiling flagstones (6 m): the walkway round the boards and the courtyard floor.
crowd.png      2048 x 256 strip of seated fans (alpha), 16 m x 2 m, tiling left to right: orcs, goblins, dwarves and
               folk in the two team colours, some with arms or scarves up.
banner.png     1024 x 1024: a blue banner (left half) and an orange one (right), the crest on each, swallowtail (alpha).
flame.png      128 x 256 flame (alpha) for the braziers' fire cards (drawn unshaded and additive).
sky.jpg        4096 x 2048 equirectangular dusk: indigo overhead, stars, a pink-orange glow on the horizon behind two
               ranges of snowy peaks (up to about 25 degrees, so they show over the fortress walls).
net.png        128 x 128 tiling white netting (alpha), 0.4 m a tile.
blob.png       64 x 64 soft round shadow (alpha) for the puck.
streak.png     128 x 32 streak (alpha): opaque at the left, fading to the right and to both edges.
puck_top.png   128 x 128 vulcanised rubber with the crest pressed in, so the spin shows.
tavern/floor.jpg  1024 x 1024 tiling floorboards (4 m) for the tavern (#51): worn dark oak, 0.25 m boards with
               staggered ends and nails, a few old ale stains.
elven/sky.jpg  4096 x 2048 equirectangular moonlit night for the elven arena (#203): deep blue, stars, a big soft moon
               toward +z (team 0's view up the ice) and up, a ring of dark woods and misty hills on the horizon.
elven/stone.jpg   1024 x 1024 tiling pale ashlar (4 m): white marble with silver-grey joints (terraces, walls, floors).
elven/grass.jpg   1024 x 1024 tiling night grass (4 m) for the lawns between the galleries and the woods.
elven/water.jpg   512 x 512 tiling ripples (4 m), the stream's colour; the game scrolls it twice in a shader.
elven/fall.png    256 x 512 falling-water streaks (alpha) for the falls' cards.
elven/glow.png    64 x 64 soft round glow (alpha) for the lanterns' halos (drawn additive).
"""
import json, math, os, random, re, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "rink")
SEED = 20261212

RED = (200, 22, 44)
BLUE = (16, 70, 180)
CREASE = (120, 186, 240)
ICE = (236, 242, 248)
TEAM = [(51, 140, 255), (255, 115, 26)]     # Color(0.2, 0.55, 1.0) and Color(1.0, 0.45, 0.1)


def rink_constants():
    """Reads the `const NAME := ...` lines of numbers and Vector2s from scripts/sim/rink.gd, working out expressions
    such as `13.0 * SCALE` or `Vector2(7.0, 20.0) * SCALE` from the constants above them (#56)."""
    src = open(os.path.join(ROOT, "scripts", "sim", "rink.gd"), encoding="utf-8").read()
    c = {}

    def vec2(x, y):
        return (float(x), float(y))

    for m in re.finditer(r"^const (\w+) := ([^#\n]+)", src, re.M):
        expr = m.group(2).strip()
        if not re.fullmatch(r"[\w\s.*/+()\-,]+", expr):
            continue
        v = re.match(r"Vector2\(([^)]*)\)\s*(?:\*\s*(.+))?$", expr)
        try:
            if v:
                x, y = (eval(a, {"__builtins__": {}}, dict(c)) for a in v.group(1).split(","))
                k = eval(v.group(2), {"__builtins__": {}}, dict(c)) if v.group(2) else 1.0
                c[m.group(1)] = [float(x) * k, float(y) * k]
            else:
                val = eval(expr, {"__builtins__": {}}, dict(c))
                if isinstance(val, (int, float)):
                    c[m.group(1)] = float(val)
        except Exception:
            pass
    return c


R = rink_constants()


def tile_noise(w, h, cx, cy, rng):
    small = Image.new("L", (cx, cy))
    small.putdata([rng.randrange(256) for _ in range(cx * cy)])
    big = Image.new("L", (cx * 3, cy * 3))
    for i in range(3):
        for j in range(3):
            big.paste(small, (i * cx, j * cy))
    big = big.resize((w * 3, h * 3), Image.BICUBIC)
    return big.crop((w, h, w * 2, h * 2))


def fbm(w, h, bx, by, octaves, rng):
    acc, total, weight = None, 0.0, 1.0
    for o in range(octaves):
        n = tile_noise(w, h, bx * 2 ** o, by * 2 ** o, rng)
        acc = n if acc is None else Image.blend(acc, n, weight / (total + weight))
        total += weight
        weight *= 0.5
    lo, hi = acc.getextrema()
    return acc.point(lambda v: int((v - lo) * 255 / max(1, hi - lo)))


def tint(gray, dark, light):
    """A grey picture mapped from colour `dark` (0) to `light` (255)."""
    return ImageOps.colorize(gray, dark, light)


def mul(c, k):
    return tuple(max(0, min(255, int(round(v * k)))) for v in c[:3])


# --- the ice ----------------------------------------------------------------------------------------------------------

def ice(marks_only=False):
    W, H = 2048, 4096
    S = 2                                   # markings drawn at twice the size, then scaled down (smooth edges)
    HW, HL = R["HALF_W"], R["HALF_L"]
    K = R.get("SCALE", 1.0)                 # the rink's scale (#56): the markings' layout grows with it, line widths don't
    sx, sy = W * S / (2 * HW), H * S / (2 * HL)

    def px(x, z):
        return ((x + HW) * sx, (z + HL) * sy)

    rng = random.Random(SEED)
    base = tint(fbm(W // 4, H // 4, 6, 12, 4, rng).resize((W, H), Image.BICUBIC), (222, 230, 240), (246, 249, 252))
    # Skate marks: long faint arcs, a little greyer than the ice; more of them near the nets and the dots.
    marks = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(marks)
    for _ in range(800):
        if rng.random() < 0.5:
            cx = rng.uniform(-HW, HW)
            cz = rng.uniform(-HL, HL)
        else:
            cx = rng.gauss(0, 5)
            cz = rng.choice([-1, 1]) * rng.uniform(15, 27) * K
        r = rng.uniform(1.5, 9.0)
        a0 = rng.uniform(0, 360)
        a1 = a0 + rng.uniform(15, 70)
        x0, y0 = ((cx - r + HW) * W / (2 * HW), (cz - r + HL) * H / (2 * HL))
        x1, y1 = ((cx + r + HW) * W / (2 * HW), (cz + r + HL) * H / (2 * HL))
        d.arc((x0, y0, x1, y1), a0, a1, fill=rng.randrange(6, 20), width=1)
    marks = marks.filter(ImageFilter.GaussianBlur(0.6))
    base = ImageChops.subtract(base, Image.merge("RGB", (marks, marks, ImageChops.multiply(marks, Image.new("L", (W, H), 200)))))

    lay = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)

    def rect(x0, z0, x1, z1, col):
        a, b = px(x0, z0), px(x1, z1)
        d.rectangle((min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])), fill=col + (255,))

    def disc(x, z, r, col, alpha=255):
        a, b = px(x - r, z - r), px(x + r, z + r)
        d.ellipse((a[0], a[1], b[0], b[1]), fill=col + (alpha,))

    def ring(x, z, r, w, col):
        a, b = px(x - r, z - r), px(x + r, z + r)
        d.ellipse((a[0], a[1], b[0], b[1]), outline=col + (255,), width=max(1, int(round(w * sx))))

    LINE = 0.30           # the red and blue lines
    THIN = 0.09           # circles, goal lines, hash marks (wider than the NHL's 5 cm: it has to read from afar)
    # Blue lines, centre line.
    for s in (-1, 1):
        rect(-HW, s * R["BLUE_Z"] - LINE / 2, HW, s * R["BLUE_Z"] + LINE / 2, BLUE)
    rect(-HW, -LINE / 2, HW, LINE / 2, RED)
    # Goal lines, creases, trapezoids.
    G = R["GOAL_Z"]
    for s in (-1, 1):
        rect(-HW, s * G - THIN / 2, HW, s * G + THIN / 2, RED)
        # Crease: a half disc toward centre ice cut by straight sides CREASE_SIDE out from the middle (the NHL's shape;
        # #102: 6 in outside the posts), light blue, red edge. Drawn on its own layer, then cut to the sides.
        cr, cs = R["CREASE_R"], R.get("CREASE_SIDE", R["CREASE_R"])
        start, end = (0, 180) if s < 0 else (180, 360)
        for inset, col in ((0.0, RED), (THIN, CREASE)):
            cl = Image.new("RGBA", lay.size, (0, 0, 0, 0))
            dc = ImageDraw.Draw(cl)
            a, b = px(-cr + inset, s * G - cr + inset), px(cr - inset, s * G + cr - inset)
            dc.pieslice((a[0], a[1], b[0], b[1]), start, end, fill=col + (255,))
            x0, x1 = int(round(px(-cs + inset, 0)[0])), int(round(px(cs - inset, 0)[0]))
            cl.paste((0, 0, 0, 0), (0, 0, max(x0, 0), cl.size[1]))
            cl.paste((0, 0, 0, 0), (min(x1, cl.size[0]), 0, cl.size[0], cl.size[1]))
            lay.alpha_composite(cl)
        rect(-HW, s * G - THIN / 2, HW, s * G + THIN / 2, RED)
        # Goalie trapezoid behind the net: from the goal line out to the end boards.
        for side in (-1, 1):
            p0 = px(side * 3.3, s * G)
            p1 = px(side * 4.4, s * HL)
            d.line((p0, p1), fill=RED + (255,), width=int(round(THIN * sx)))
    # Faceoff circles: centre (blue, with the crest inside), four in the end zones (red, hash marks, L marks).
    FR = R["FACEOFF_R"]
    ring(0, 0, FR, THIN * 1.2, BLUE)
    ex, ez = R["END_DOT"]
    for sxn in (-1, 1):
        for szn in (-1, 1):
            cx, cz = sxn * ex, szn * ez
            ring(cx, cz, FR, THIN, RED)
            # The dot, filled in fully (#56, the owner: "Fill in the red dots fully"): 2 ft (0.61 m) across in the NHL.
            disc(cx, cz, 0.32 * K, RED)
            # Hash marks off both sides of the circle (toward the side boards and toward the middle), running across
            # the rink: 2 ft (0.61 m) long and, as in the NHL since 2014-15 (thefaceoff.net, "History of the Rink"),
            # 5 ft 7 in (1.70 m) apart between their inside edges.
            for side in (-1, 1):
                xr = cx + side * FR
                for qz in (-1, 1):
                    zc = cz + qz * (0.85 * K + THIN / 2)
                    rect(xr, zc - THIN / 2, xr + side * 0.61 * K, zc + THIN / 2, RED)
            # The inner hash marks (the L marks round the dot), as in the NHL rink diagrams (#56, the owner: "make the
            # separation of the inner hash marks closer together"): the long legs, 4 ft (1.22 m), run along the rink
            # either side of the dot, their inside edges 18 in (0.46 m) apart, from 2 ft (0.61 m) to 6 ft out along z;
            # the short legs, 3 ft (0.91 m) less the long leg's width, run across the rink, out from the long legs'
            # inner ends. (Before #56 they were turned the other way: 1.2 m apart across the rink.)
            for qx in (-1, 1):
                for qz in (-1, 1):
                    xl = cx + qx * (0.23 * K + THIN / 2)          # the long leg's centre line
                    z0 = cz + qz * 0.61 * K
                    rect(xl - THIN / 2, z0, xl + THIN / 2, z0 + qz * 1.22 * K, RED)
                    rect(xl, z0 - THIN / 2 * qz, xl + qx * 0.91 * K, z0 + THIN / 2 * qz, RED)
    # Neutral zone dots (Rink.NEUTRAL_DOT), filled in, the size of the end-zone ones.
    nx, nz = R["NEUTRAL_DOT"]
    for sxn in (-1, 1):
        for szn in (-1, 1):
            disc(sxn * nx, szn * nz, 0.32 * K, RED)
    # The crest over the centre line, the centre dot in its middle.
    crest_path = os.path.join(OUT, "crest.png")
    if not os.path.exists(crest_path):
        crest()
    # Turned so its top points to +x: it reads upright from the broadcast side (-x), as centre-ice logos do.
    cimg = Image.open(crest_path).convert("RGBA").transpose(Image.Transpose.ROTATE_270)
    CD = 3.9 * K
    cw, ch = int(CD * sx), int(CD * sy)
    cimg = cimg.resize((cw, ch), Image.LANCZOS)
    c0 = px(-CD / 2, -CD / 2)
    lay.alpha_composite(cimg, (int(c0[0]), int(c0[1])))
    disc(0, 0, 0.15, BLUE)
    lay = lay.resize((W, H), Image.LANCZOS)
    # Painted lines sit under the ice: a touch of the ice's cloudiness and scratches shows through them.
    a = lay.getchannel("A").point(lambda v: int(v * 0.93))
    lay.putalpha(a)
    if marks_only:
        ice_marks_save(lay)
        return
    out = base.convert("RGBA")
    out.alpha_composite(lay)
    out = out.convert("RGB")
    out = ImageChops.subtract(out, Image.merge("RGB", (marks.point(lambda v: v // 2),) * 3))
    out.save(os.path.join(OUT, "ice.jpg"), quality=90, subsampling=0, optimize=True)
    json.dump({"HALF_W": HW, "HALF_L": HL, "BLUE_Z": R["BLUE_Z"], "GOAL_Z": G, "CREASE_R": R["CREASE_R"],
               "CREASE_SIDE": R.get("CREASE_SIDE", 0.0), "NET_W": R["NET_W"],
               "FACEOFF_R": FR, "END_DOT": R["END_DOT"], "ice_size": [W, H], "line_w": LINE, "thin_w": THIN},
              open(os.path.join(OUT, "layout.json"), "w"), indent=1)


def ice_detail():
    W = 512
    rng = random.Random(SEED + 2)
    img = Image.new("L", (W, W), 255)
    d = ImageDraw.Draw(img)
    for _ in range(260):
        r = rng.uniform(60, 700)
        cx, cy = rng.uniform(0, W), rng.uniform(0, W)
        a0 = rng.uniform(0, 360)
        a1 = a0 + rng.uniform(4, 22)
        v = rng.randrange(200, 238)
        for ox in (-W, 0, W):
            for oy in (-W, 0, W):
                d.arc((cx - r + ox, cy - r + oy, cx + r + ox, cy + r + oy), a0, a1, fill=v, width=1)
    for _ in range(900):       # specks of snow dust
        x, y = rng.randrange(W), rng.randrange(W)
        img.putpixel((x, y), rng.randrange(215, 240))
    img = img.filter(ImageFilter.GaussianBlur(0.5))
    Image.merge("RGB", (img, img, img)).save(os.path.join(OUT, "ice_detail.png"), optimize=True)


# --- crest ------------------------------------------------------------------------------------------------------------

# --- the ice looks (#185): the layers ice.gdshader puts together (RinkView.ICE_LOOKS) -------------------------------

def ice_marks_save(lay):
    """ice_marks.png: the markings alone (alpha), so a look can paint them over its own ice. The colour under the
    transparent part is bled out from the lines, so mipmaps and filtering never pull a white or black fringe in."""
    from PIL import ImageMath
    W, H = lay.size
    a = lay.getchannel("A")
    rgb = lay.convert("RGB")
    solid = a.point(lambda v: 255 if v > 0 else 0)
    bleed = Image.new("RGB", (W, H), RED)
    for r in (24, 8, 2):
        prem = ImageChops.multiply(rgb, Image.merge("RGB", (solid,) * 3)).filter(ImageFilter.BoxBlur(r))
        cov = solid.filter(ImageFilter.BoxBlur(r))
        norm = [ImageMath.lambda_eval(lambda e: e["convert"](e["min"](e["float"](e["n"]) * 255.0 / e["max"](
            e["float"](e["d"]), 1.0), 255.0), "L"), n=b, d=cov) for b in prem.split()]
        bleed.paste(Image.merge("RGB", norm), (0, 0), cov.point(lambda v: 255 if v > 3 else 0))
    bleed.paste(rgb, (0, 0), solid)
    bleed.putalpha(a)
    bleed.save(os.path.join(OUT, "ice_marks.png"), optimize=True)


def _wrap_arc(d, cx, cy, r, a0, a1, fill, width, W):
    for ox in (-W, 0, W):
        for oy in (-W, 0, W):
            d.arc((cx - r + ox, cy - r + oy, cx + r + ox, cy + r + oy), a0, a1, fill=fill, width=width)


def ice_layers():
    """ice_layers.png, 1024 x 1024, tiling (RinkView.ICE_LOOKS says how many metres a tile covers):
    R skate scratches (dense short arcs, bright = a cut), G cracks (branching, with a soft halo), B trapped bubbles
    (little discs with a bright rim, in clusters), A cloudy noise."""
    W = 1024
    rng = random.Random(SEED + 185)
    scr = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(scr)
    for _ in range(1400):
        r = rng.uniform(80, 900)
        cx, cy = rng.uniform(0, W), rng.uniform(0, W)
        a0 = rng.uniform(0, 360)
        _wrap_arc(d, cx, cy, r, a0, a0 + rng.uniform(3, 16), rng.randrange(70, 255), 1, W)
    for _ in range(120):        # hockey stops: short bundles of parallel cuts
        cx, cy, r = rng.uniform(0, W), rng.uniform(0, W), rng.uniform(150, 400)
        a0 = rng.uniform(0, 360)
        for k in range(rng.randrange(3, 8)):
            _wrap_arc(d, cx, cy, r + k * 2.2, a0, a0 + rng.uniform(2, 6), rng.randrange(120, 255), 1, W)
    scr = scr.filter(ImageFilter.GaussianBlur(0.45))
    crk = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(crk)

    def crack(x, y, ang, length, width, depth):
        pts = [(x, y)]
        for _ in range(int(length / 6)):
            ang += rng.gauss(0, 0.08) + (rng.choice([-1, 1]) * rng.uniform(0.3, 0.7) if rng.random() < 0.05 else 0.0)
            x, y = x + math.cos(ang) * 6, y + math.sin(ang) * 6
            pts.append((x, y))
            if depth < 2 and rng.random() < 0.035:
                crack(x, y, ang + rng.choice([-1, 1]) * rng.uniform(0.5, 1.2), length * 0.45, max(1, width - 1), depth + 1)
        for ox in (-W, 0, W):
            for oy in (-W, 0, W):
                d.line([(px + ox, py + oy) for px, py in pts], fill=255, width=width)

    for _ in range(4):
        crack(rng.uniform(0, W), rng.uniform(0, W), rng.uniform(0, 6.283), rng.uniform(250, 600), 2, 0)
    halo = crk.filter(ImageFilter.GaussianBlur(4)).point(lambda v: min(255, v * 2))
    crk = ImageChops.lighter(crk.filter(ImageFilter.GaussianBlur(0.6)), halo.point(lambda v: v // 5))
    bub = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(bub)
    for _ in range(18):
        cx, cy = rng.uniform(0, W), rng.uniform(0, W)
        for _ in range(rng.randrange(5, 22)):
            x, y = cx + rng.gauss(0, 40), cy + rng.gauss(0, 40)
            r = rng.choice([2.0, 3.0, 4.0, 6.0, 8.0]) * rng.uniform(0.8, 1.2)
            for ox in (-W, 0, W):
                for oy in (-W, 0, W):
                    d.ellipse((x - r + ox, y - r + oy, x + r + ox, y + r + oy), fill=90, outline=255, width=2)
    bub = bub.filter(ImageFilter.GaussianBlur(0.5))
    cloud = fbm(W, W, 4, 4, 5, rng)
    Image.merge("RGBA", (scr, crk, bub, cloud)).save(os.path.join(OUT, "ice_layers.png"), optimize=True)


def ice_snow():
    """ice_snow.png, 256 x 512 over the whole ice (as ice.jpg): where shaved snow builds up, 1 = thick: along the
    boards (thickest in the corners), in the creases and behind the nets."""
    W, H = 256, 512
    HW, HL, CR = R["HALF_W"], R["HALF_L"], R["CORNER_R"]
    G, CRR = R["GOAL_Z"], R["CREASE_R"]
    img = Image.new("L", (W, H), 0)
    px = img.load()
    for j in range(H):
        z = ((j + 0.5) / H * 2 - 1) * HL
        for i in range(W):
            x = ((i + 0.5) / W * 2 - 1) * HW
            qx, qz = abs(x) - (HW - CR), abs(z) - (HL - CR)
            out = math.hypot(max(qx, 0), max(qz, 0)) + min(max(qx, qz), 0) - CR    # <= 0 inside, the boards at 0
            dist = -out
            corner = 1.0 if qx > 0 and qz > 0 else 0.0
            v = max(0.0, 1.0 - dist / (2.4 + 2.0 * corner))
            # the creases: a patch in front of each net, and behind it
            for s in (-1, 1):
                dz = (z - s * G) * -s                                  # > 0 toward centre ice
                dc = math.hypot(x, max(dz, 0) * 1.0)
                if -2.0 < dz < CRR + 1.0:
                    v = max(v, 0.75 * max(0.0, 1.0 - max(dc - CRR * 0.4, 0) / (CRR * 1.1)))
            px[i, j] = int(255 * min(1.0, v) ** 1.3)
    img.filter(ImageFilter.GaussianBlur(1.5)).save(os.path.join(OUT, "ice_snow.png"), optimize=True)


def crest():
    src = os.path.join(ROOT, "docs", "rink", "concepts", "crest_src.jpg")
    img = Image.open(src).convert("RGB")
    key = (255, 0, 255)
    w, h = img.size
    for p in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 2), (w // 2, h - 3), (2, h // 2), (w - 3, h // 2)):
        if img.getpixel(p) != key:
            ImageDraw.floodfill(img, p, key, thresh=60)
    r, g, b = img.split()
    is_key = ImageChops.multiply(ImageChops.multiply(r.point(lambda v: 255 if v > 250 else 0),
                                                     g.point(lambda v: 255 if v < 5 else 0)),
                                 b.point(lambda v: 255 if v > 250 else 0))
    alpha = ImageOps.invert(is_key).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.0))
    out = Image.open(src).convert("RGBA")
    out.putalpha(alpha)
    out = out.crop(alpha.getbbox()).resize((512, 512), Image.LANCZOS)
    out.save(os.path.join(OUT, "crest.png"), optimize=True)


# --- boards, stone, flags ---------------------------------------------------------------------------------------------

def boards():
    W, H = 1024, 256                       # 4 m x 1.1 m
    rng = random.Random(SEED + 3)
    grain = tile_noise(W, H, 64, 4, rng).filter(ImageFilter.GaussianBlur(1))
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    plank = W // 16                        # 0.25 m planks
    for i in range(16):
        base = mul((150, 104, 64), rng.uniform(0.85, 1.12))
        light = mul(base, 1.25)
        col = tint(grain.crop((i * plank, 0, (i + 1) * plank, H)), mul(base, 0.75), light)
        img.paste(col, (i * plank, 0))
        d.line(((i * plank, 0), (i * plank, H)), fill=(60, 38, 22), width=3)
        # A knot now and then.
        if rng.random() < 0.35:
            kx, ky = i * plank + rng.randrange(12, plank - 12), rng.randrange(30, H - 60)
            d.ellipse((kx - 5, ky - 8, kx + 5, ky + 8), fill=mul(base, 0.55))
    # Iron band near the top with rivets, a darker cap line at the very top.
    by0, by1 = int(H * 0.10), int(H * 0.19)
    d.rectangle((0, by0, W, by1), fill=(58, 60, 66))
    d.line(((0, by0), (W, by0)), fill=(110, 112, 120), width=2)
    for x in range(8, W, 32):
        d.ellipse((x - 4, (by0 + by1) // 2 - 4, x + 4, (by0 + by1) // 2 + 4), fill=(140, 142, 150))
    d.rectangle((0, 0, W, 5), fill=(50, 32, 20))
    img.save(os.path.join(OUT, "boards.jpg"), quality=88, optimize=True)


def ashlar(W, rows, minlen, maxlen, dark, light, mortar, rng, jitter=0.12):
    """Tiling block wall: `rows` courses, blocks between minlen and maxlen pixels long."""
    img = Image.new("RGB", (W, W), mortar)
    d = ImageDraw.Draw(img)
    noise = fbm(W, W, 8, 8, 4, rng)
    rh = W / rows
    for r in range(rows):
        x = rng.uniform(0, maxlen)
        start = x
        while x < start + W:
            ln = rng.uniform(minlen, maxlen)
            if x + ln > start + W - minlen * 0.6:
                ln = start + W - x
            k = rng.uniform(1 - jitter, 1 + jitter)
            c0 = mul(dark, k)
            c1 = mul(light, k)
            y0, y1 = r * rh + 3, (r + 1) * rh - 3
            for ox in (-W, 0, W):
                x0, x1 = x + 3 + ox, x + ln - 3 + ox
                if x1 < 0 or x0 > W:
                    continue
                mask = Image.new("L", (W, W), 0)
                ImageDraw.Draw(mask).rounded_rectangle((x0, y0, x1, y1), radius=6, fill=255)
                img.paste(tint(noise, c0, c1), (0, 0), mask)
                # Light top edge, dark bottom edge: a bit of relief.
                d.line(((x0 + 4, y0 + 1), (x1 - 4, y0 + 1)), fill=mul(c1, 1.15), width=2)
                d.line(((x0 + 4, y1 - 1), (x1 - 4, y1 - 1)), fill=mul(c0, 0.7), width=2)
            x += ln
    return img


def stone():
    rng = random.Random(SEED + 4)
    img = ashlar(1024, 8, 160, 340, (88, 88, 98), (150, 148, 156), (52, 50, 56), rng)
    img.save(os.path.join(OUT, "stone.jpg"), quality=86, optimize=True)


def flags():
    rng = random.Random(SEED + 5)
    img = ashlar(1024, 6, 120, 260, (70, 72, 82), (118, 118, 128), (40, 40, 46), rng, 0.18)
    # Frost in the joints.
    snow = fbm(1024, 1024, 10, 10, 3, rng).point(lambda v: 255 if v > 215 else 0).filter(ImageFilter.GaussianBlur(8))
    img = Image.composite(Image.new("RGB", img.size, (214, 222, 236)), img, snow.point(lambda v: v * 0.55))
    img.save(os.path.join(OUT, "flags.jpg"), quality=86, optimize=True)


def tavern_floor():
    W = 1024                               # 4 m: 16 boards of 0.25 m, each made of lengths ending at staggered joints
    rng = random.Random(SEED + 21)
    grain = tile_noise(W, W, 192, 5, rng).filter(ImageFilter.GaussianBlur(0.8))     # long grain along the boards
    img = Image.new("RGB", (W, W))
    d = ImageDraw.Draw(img)
    board = W // 16
    for i in range(16):
        x0 = i * board
        y = rng.randrange(W)
        left = W
        while left > 0:
            ln = min(left, rng.randrange(260, 700))
            base = mul((112, 76, 48), rng.uniform(0.78, 1.12))
            piece = tint(grain.crop((x0, 0, x0 + board, W)), mul(base, 0.72), mul(base, 1.22))
            for oy in (y - W, y):
                img.paste(piece.crop((0, 0, board, ln)), (x0, oy)) if oy + ln > 0 else None
            for oy in (y + ln - W, y + ln):            # the joint at the end of this length, nailed both sides
                d.line(((x0, oy), (x0 + board, oy)), fill=(42, 28, 18), width=3)
                for nx in (x0 + 10, x0 + board - 10):
                    for ny in (oy - 9, oy + 9):
                        d.ellipse((nx - 3, ny - 3, nx + 3, ny + 3), fill=(34, 32, 32))
            y = (y + ln) % W
            left -= ln
        d.line(((x0, 0), (x0, W)), fill=(38, 25, 16), width=4)
    # a few old ale stains, darker and soft
    stains = fbm(W, W, 6, 6, 3, rng).point(lambda v: 255 if v > 200 else 0).filter(ImageFilter.GaussianBlur(14))
    img = Image.composite(Image.new("RGB", img.size, (52, 34, 22)), img, stains.point(lambda v: v * 0.45))
    os.makedirs(os.path.join(OUT, "tavern"), exist_ok=True)
    img.save(os.path.join(OUT, "tavern", "floor.jpg"), quality=86, optimize=True)


# --- crowd ------------------------------------------------------------------------------------------------------------

SKIN = [(236, 190, 160), (214, 160, 120), (170, 112, 80), (120, 80, 56), (110, 160, 80), (128, 176, 92),
        (150, 176, 70), (176, 186, 120), (150, 150, 160)]
CLOTH = [(120, 90, 60), (90, 70, 50), (70, 80, 60), (110, 60, 50), (60, 60, 70), (140, 120, 90), (100, 110, 120)]


def crowd():
    W, H = 2048, 256
    S = 2
    rng = random.Random(SEED + 6)
    img = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ppm = W * S / 16.0                      # pixels a metre
    floor = H * S - 2
    x = 0.0
    people = []
    while x < 16.0:
        people.append(x)
        x += rng.uniform(0.42, 0.62)
    for i, x in enumerate(people):
        team = rng.random()
        shirt = TEAM[0] if team < 0.22 else TEAM[1] if team < 0.44 else rng.choice(CLOTH)
        shirt = mul(shirt, rng.uniform(0.75, 1.0))
        skin = rng.choice(SKIN)
        big = rng.uniform(0.85, 1.25)       # orcs and trolls big, goblins small
        cx = x * ppm
        sh = 0.42 * big * ppm               # shoulders' width
        top = floor - (0.95 + rng.uniform(-0.08, 0.12)) * big * ppm
        for ox in (-W * S, 0, W * S):       # wrap: whoever crosses the edge shows on the other side too
            c = cx + ox
            if c < -sh * 2 or c > W * S + sh * 2:
                continue
            d.rounded_rectangle((c - sh / 2, top + 0.2 * big * ppm, c + sh / 2, floor + 20), radius=int(sh * 0.35),
                                fill=shirt + (255,))
            hr = 0.13 * big * ppm
            hy = top + 0.08 * big * ppm
            d.ellipse((c - hr, hy - hr, c + hr, hy + hr), fill=skin + (255,))
            kind = rng.random()
            if kind < 0.18:                 # hood or helmet
                d.chord((c - hr * 1.1, hy - hr * 1.2, c + hr * 1.1, hy + hr * 0.9), 180, 360, fill=mul(rng.choice(CLOTH), 0.8) + (255,))
            elif kind < 0.32:               # big beard (dwarves)
                d.ellipse((c - hr * 0.8, hy, c + hr * 0.8, hy + hr * 1.6), fill=rng.choice([(150, 90, 50), (200, 200, 205), (90, 60, 40)]) + (255,))
            elif kind < 0.45 and skin[1] > skin[0]:    # goblin and orc ears
                d.polygon([(c - hr * 0.9, hy - hr * 0.1), (c - hr * 2.0, hy - hr * 0.7), (c - hr * 0.8, hy + hr * 0.3)], fill=skin + (255,))
                d.polygon([(c + hr * 0.9, hy - hr * 0.1), (c + hr * 2.0, hy - hr * 0.7), (c + hr * 0.8, hy + hr * 0.3)], fill=skin + (255,))
            # Eyes: two dark dots, so the faces read as faces.
            d.ellipse((c - hr * 0.45, hy - hr * 0.1, c - hr * 0.15, hy + hr * 0.2), fill=(30, 24, 30, 255))
            d.ellipse((c + hr * 0.15, hy - hr * 0.1, c + hr * 0.45, hy + hr * 0.2), fill=(30, 24, 30, 255))
            r2 = rng.random()
            if r2 < 0.3:                    # arms up
                for side in (-1, 1):
                    ax = c + side * sh * 0.45
                    d.line(((ax, top + 0.3 * big * ppm), (ax + side * 0.12 * ppm, top - 0.25 * big * ppm)), fill=shirt + (255,), width=int(0.1 * ppm))
                    d.ellipse((ax + side * 0.12 * ppm - 0.06 * ppm, top - 0.31 * big * ppm, ax + side * 0.12 * ppm + 0.06 * ppm,
                               top - 0.19 * big * ppm), fill=skin + (255,))
            elif r2 < 0.42:                 # a scarf held up in a team colour
                col = TEAM[0] if rng.random() < 0.5 else TEAM[1]
                y0 = top - 0.3 * ppm
                d.rectangle((c - sh * 0.9, y0, c + sh * 0.9, y0 + 0.12 * ppm), fill=col + (255,))
                for k in range(-3, 4, 2):
                    d.rectangle((c + k * sh * 0.12, y0, c + (k + 1) * sh * 0.12, y0 + 0.12 * ppm), fill=(240, 240, 240, 255))
    img = img.resize((W, H), Image.LANCZOS)
    img.save(os.path.join(OUT, "crowd.png"), optimize=True)


# --- banners, flame ---------------------------------------------------------------------------------------------------

def banner():
    W, H = 1024, 1024
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cimg = Image.open(os.path.join(OUT, "crest.png")).convert("RGBA").resize((340, 340), Image.LANCZOS)
    for i, col in enumerate(TEAM):
        x0 = i * 512
        body = Image.new("RGBA", (512, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(body)
        deep = mul(col, 0.62)
        d.polygon([(24, 0), (488, 0), (488, 900), (256, 790), (24, 900)], fill=(212, 170, 70, 255))      # gold edge
        d.polygon([(44, 0), (468, 0), (468, 862), (256, 760), (44, 862)], fill=deep + (255,))
        d.polygon([(64, 0), (448, 0), (448, 820), (256, 728), (64, 820)], fill=col + (255,))
        d.rectangle((44, 30, 468, 70), fill=(212, 170, 70, 255))
        body.alpha_composite(cimg, (86, 230))
        # Folds: soft vertical light and shade.
        folds = Image.new("L", (512, H))
        fd = ImageDraw.Draw(folds)
        for x in range(512):
            v = 0.5 + 0.5 * math.sin(x / 512 * math.tau * 2.5 + 0.6)
            fd.line(((x, 0), (x, H)), fill=int(150 + 105 * v))
        rgb = ImageChops.multiply(body.convert("RGB"), Image.merge("RGB", (folds,) * 3))
        out = Image.merge("RGBA", (*rgb.split(), body.getchannel("A")))
        img.alpha_composite(out, (x0, 0))
    img.save(os.path.join(OUT, "banner.png"), optimize=True)


def flame():
    W, H = 128, 256
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for layer, (col, scale) in enumerate([((255, 80, 20), 1.0), ((255, 150, 40), 0.78), ((255, 220, 120), 0.52), ((255, 250, 220), 0.3)]):
        m = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(m)
        pts = []
        for k in range(41):
            t = k / 40.0
            y = H - 8 - t * (H - 20) * scale
            wdt = (W * 0.42) * scale * math.sin(math.pi * min(1.0, t * 1.05 + 0.02)) ** 0.8 * (1.0 - t * 0.55)
            pts.append((W / 2 + wdt, y))
        pts += [(W - x, y) for x, y in reversed(pts)]
        d.polygon(pts, fill=255)
        m = m.filter(ImageFilter.GaussianBlur(5 + 3 * (3 - layer)))
        img.alpha_composite(Image.merge("RGBA", (Image.new("L", (W, H), col[0]), Image.new("L", (W, H), col[1]),
                                                  Image.new("L", (W, H), col[2]), m)))
    img.save(os.path.join(OUT, "flame.png"), optimize=True)


# --- sky --------------------------------------------------------------------------------------------------------------

def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def sky():
    W, H = 4096, 2048
    rng = random.Random(SEED + 7)
    grad = Image.new("RGB", (1, H))
    stops = [(0.0, (12, 10, 34)), (0.22, (30, 22, 66)), (0.36, (78, 44, 108)), (0.44, (168, 86, 120)),
             (0.48, (236, 140, 108)), (0.5, (250, 178, 120)), (0.5001, (44, 36, 62)), (1.0, (22, 18, 34))]
    for y in range(H):
        t = y / (H - 1)
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t0 <= t <= t1:
                grad.putpixel((0, y), lerp(c0, c1, (t - t0) / max(1e-6, t1 - t0)))
                break
    img = grad.resize((W, H))
    d = ImageDraw.Draw(img)
    for _ in range(1600):                 # stars, fewer toward the glow
        y = int(abs(rng.gauss(0, 0.15)) * H)
        if y > H * 0.30:
            continue
        x = rng.randrange(W)
        b = rng.randrange(120, 255) * max(0.45, 1.0 - y / (H * 0.36))
        s = 1 if rng.random() < 0.9 else 2
        d.ellipse((x, y, x + s, y + s), fill=(int(b), int(b), int(min(255, b * 1.1))))
    # Thin clouds lit from below near the horizon.
    cl = fbm(W // 4, H // 8, 16, 4, 4, rng).resize((W, H // 2), Image.BICUBIC)
    band = Image.new("L", (W, H // 2))
    bd = ImageDraw.Draw(band)
    for y in range(H // 2):
        t = y / (H // 2)
        v = max(0.0, 1.0 - abs(t - 0.78) / 0.14)
        bd.line(((0, y), (W, y)), fill=int(255 * v))
    cmask = ImageChops.multiply(cl.point(lambda v: max(0, v - 120) * 2), band)
    top = img.crop((0, 0, W, H // 2))
    top = Image.composite(Image.new("RGB", top.size, (250, 160, 150)), top, cmask.point(lambda v: int(v * 0.5)))
    img.paste(top, (0, 0))

    def ridge(base_v, amp_v, col_rock, col_snow, seed, haze, peaks):
        """A ring of peaks round the horizon: each peak a steep triangle (the skyline is the highest of them), a little
        jagged; snow on the top part, lit pink on the slopes facing the sunset glow, blue-grey on the far slopes."""
        r2 = random.Random(seed)
        tops = [(r2.uniform(0, W), r2.uniform(0.35, 1.0), r2.uniform(1.1, 2.4), r2.uniform(1.1, 2.4)) for _ in range(peaks)]
        ph1, ph2 = r2.uniform(0, 6.3), r2.uniform(0, 6.3)
        jag = [r2.uniform(-1, 1) for _ in range(W // 8 + 1)]
        hts = []
        for x in range(W):
            h = 0.2 + 0.07 * math.sin(x / W * math.tau * 5 + ph1) + 0.05 * math.sin(x / W * math.tau * 13 + ph2)   # foothills
            for px_, ph, sl, sr in tops:
                dx = (x - px_ + W / 2) % W - W / 2            # wraps round the panorama
                dxn = dx / W * 24.0
                h = max(h, ph - (sl if dx < 0 else sr) * abs(dxn))
            j = jag[x // 8] * (1 - (x % 8) / 8) + jag[min(len(jag) - 1, x // 8 + 1)] * ((x % 8) / 8)
            hts.append(max(0.04, h + 0.025 * j))
        rock = lerp(col_rock, (168, 86, 120), haze)
        snow_lit = lerp(col_snow, (236, 160, 150), haze)
        snow_dark = lerp(mul(col_snow, 0.72), (150, 110, 150), haze)
        d2 = ImageDraw.Draw(img)
        for x in range(W):
            h = hts[x]
            y_top = H * (base_v - amp_v * h)
            d2.line(((x, y_top), (x, H * 0.5 + 4)), fill=rock)
            if h > 0.42:
                depth = H * amp_v * (h - 0.42) * 0.75
                lit = hts[(x + 1) % W] >= hts[x - 1]
                d2.line(((x, y_top), (x, y_top + depth)), fill=snow_lit if lit else snow_dark)

    ridge(0.475, 0.075, (64, 50, 92), (232, 206, 222), SEED + 8, 0.5, 46)
    ridge(0.5, 0.045, (36, 30, 54), (200, 186, 208), SEED + 9, 0.15, 44)
    img.save(os.path.join(OUT, "sky.jpg"), quality=86, optimize=True)


# --- small ones -------------------------------------------------------------------------------------------------------

def net():
    W = 128
    S = 4
    m = Image.new("L", (W * S, W * S), 0)
    d = ImageDraw.Draw(m)
    step = W * S / 4
    for k in range(-4, 9):
        o = k * step
        d.line(((o, 0), (o + W * S, W * S)), fill=255, width=4 * S)
        d.line(((o + W * S, 0), (o, W * S)), fill=255, width=4 * S)
    m = m.resize((W, W), Image.LANCZOS)
    Image.merge("RGBA", (Image.new("L", (W, W), 245),) * 3 + (m,)).save(os.path.join(OUT, "net.png"), optimize=True)


def blob():
    W = 64
    m = Image.new("L", (W, W), 0)
    for y in range(W):
        for x in range(W):
            r = math.hypot(x - W / 2 + 0.5, y - W / 2 + 0.5) / (W / 2)
            m.putpixel((x, y), int(255 * max(0.0, 1.0 - r) ** 1.6))
    Image.merge("RGBA", (Image.new("L", (W, W), 0),) * 3 + (m,)).save(os.path.join(OUT, "blob.png"), optimize=True)


def streak():
    W, H = 128, 32
    m = Image.new("L", (W, H), 0)
    for y in range(H):
        v = max(0.0, 1.0 - abs(y - H / 2 + 0.5) / (H / 2)) ** 1.5
        for x in range(W):
            m.putpixel((x, y), int(255 * v * (1.0 - x / W) ** 1.4))
    Image.merge("RGBA", (Image.new("L", (W, H), 255),) * 3 + (m,)).save(os.path.join(OUT, "streak.png"), optimize=True)


def puck_top():
    W = 128
    img = Image.new("RGB", (W, W), (22, 22, 24))
    c = Image.open(os.path.join(OUT, "crest.png")).convert("RGBA").resize((92, 92), Image.LANCZOS)
    g = ImageOps.grayscale(c.convert("RGB")).point(lambda v: 30 + v // 6)
    img.paste(Image.merge("RGB", (g, g, g)), (18, 18), c.getchannel("A"))
    d = ImageDraw.Draw(img)
    d.ellipse((4, 4, W - 5, W - 5), outline=(44, 44, 48), width=3)
    img.save(os.path.join(OUT, "puck_top.png"), optimize=True)


# --- the elven arena (#203) -----------------------------------------------------------------------------------------

ELVEN = os.path.join(OUT, "elven")


def elven_stone():
    rng = random.Random(SEED + 31)
    img = ashlar(1024, 8, 180, 360, (196, 200, 210), (238, 240, 245), (150, 156, 170), rng, 0.05)
    os.makedirs(ELVEN, exist_ok=True)
    img.save(os.path.join(ELVEN, "stone.jpg"), quality=86, optimize=True)


def elven_grass():
    rng = random.Random(SEED + 32)
    W = 1024
    base = tint(fbm(W, W, 6, 6, 5, rng), (30, 52, 40), (74, 104, 72))
    blades = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(blades)
    for _ in range(26000):
        x, y = rng.uniform(0, W), rng.uniform(0, W)
        ln = rng.uniform(5, 14)
        a = rng.uniform(-0.5, 0.5) - math.pi / 2
        d.line(((x, y), (x + math.cos(a) * ln, y + math.sin(a) * ln)), fill=rng.randrange(60, 200), width=1)
    img = Image.composite(Image.new("RGB", (W, W), (112, 142, 104)), base, blades.point(lambda v: v // 3))
    os.makedirs(ELVEN, exist_ok=True)
    img.save(os.path.join(ELVEN, "grass.jpg"), quality=84, optimize=True)


def elven_water():
    rng = random.Random(SEED + 33)
    W = 512
    n = fbm(W, W, 4, 4, 5, rng)
    img = tint(n, (22, 58, 88), (70, 124, 150))
    # bright ripple lines: the noise's contours
    lines = n.point(lambda v: 255 if (v // 9) % 4 == 0 else 0).filter(ImageFilter.GaussianBlur(1.2))
    img = Image.composite(Image.new("RGB", (W, W), (170, 210, 226)), img, lines.point(lambda v: v // 2))
    os.makedirs(ELVEN, exist_ok=True)
    img.save(os.path.join(ELVEN, "water.jpg"), quality=86, optimize=True)


def elven_fall():
    rng = random.Random(SEED + 34)
    W, H = 256, 512
    a = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(a)
    for _ in range(420):
        x = rng.uniform(0, W)
        y0 = rng.uniform(-H, H)
        ln = rng.uniform(H * 0.2, H * 0.9)
        w = rng.uniform(2, 7)
        for oy in (-H, 0, H):     # tiles top to bottom
            d.line(((x, y0 + oy), (x + rng.uniform(-2, 2), y0 + ln + oy)), fill=rng.randrange(90, 230), width=int(w))
    a = a.filter(ImageFilter.GaussianBlur(1.5))
    edge = Image.new("L", (W, H), 0)
    ed = ImageDraw.Draw(edge)
    for x in range(W):
        ed.line(((x, 0), (x, H)), fill=int(255 * min(1.0, min(x, W - 1 - x) / (W * 0.12))))
    a = ImageChops.multiply(a, edge)
    rgb = tint(fbm(W, H, 4, 8, 3, rng), (150, 196, 220), (240, 250, 255))
    os.makedirs(ELVEN, exist_ok=True)
    Image.merge("RGBA", (*rgb.split(), a)).save(os.path.join(ELVEN, "fall.png"), optimize=True)


def elven_glow():
    W = 64
    m = Image.new("L", (W, W), 0)
    for y in range(W):
        for x in range(W):
            r = math.hypot(x - W / 2 + 0.5, y - W / 2 + 0.5) / (W / 2)
            m.putpixel((x, y), int(255 * max(0.0, 1.0 - r) ** 2.2))
    os.makedirs(ELVEN, exist_ok=True)
    Image.merge("RGBA", (Image.new("L", (W, W), 255), Image.new("L", (W, W), 190), Image.new("L", (W, W), 110), m)).save(
        os.path.join(ELVEN, "glow.png"), optimize=True)


MOON = (0.06, 0.33)     # the moon's place on elven/sky.jpg (u, v): toward +z and a little +x, 30 degrees up


def elven_sky():
    W, H = 4096, 2048
    rng = random.Random(SEED + 35)
    grad = Image.new("RGB", (1, H))
    stops = [(0.0, (6, 10, 30)), (0.3, (14, 26, 62)), (0.44, (34, 56, 98)), (0.5, (58, 82, 120)), (0.5001, (14, 20, 30)),
             (1.0, (8, 10, 16))]
    for y in range(H):
        t = y / (H - 1)
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t0 <= t <= t1:
                grad.putpixel((0, y), lerp(c0, c1, (t - t0) / max(1e-6, t1 - t0)))
                break
    img = grad.resize((W, H))
    d = ImageDraw.Draw(img)
    for _ in range(2600):
        y = int(abs(rng.gauss(0, 0.2)) * H)
        if y > H * 0.44:
            continue
        x = rng.randrange(W)
        b = rng.randrange(110, 255) * max(0.35, 1.0 - y / (H * 0.5))
        s = 1 if rng.random() < 0.92 else 2
        d.ellipse((x, y, x + s, y + s), fill=(int(b * 0.92), int(b * 0.96), int(min(255, b * 1.08))))
    # wisps of cloud, silver where the moon is
    cl = fbm(W // 4, H // 8, 12, 3, 4, rng).resize((W, H // 2), Image.BICUBIC)
    band = Image.new("L", (W, H // 2))
    bd = ImageDraw.Draw(band)
    for y in range(H // 2):
        t = y / (H // 2)
        bd.line(((0, y), (W, y)), fill=int(255 * max(0.0, 1.0 - abs(t - 0.66) / 0.2)))
    cmask = ImageChops.multiply(cl.point(lambda v: max(0, v - 130) * 2), band)
    top = img.crop((0, 0, W, H // 2))
    top = Image.composite(Image.new("RGB", top.size, (120, 140, 176)), top, cmask.point(lambda v: int(v * 0.35)))
    img.paste(top, (0, 0))
    # the moon: a soft halo, then the disc with faint grey seas
    mx, my = MOON[0] * W, MOON[1] * H
    halo = Image.new("L", (W, H), 0)
    hd = ImageDraw.Draw(halo)
    for k in range(40, 0, -1):
        r = 26 + k * 9
        hd.ellipse((mx - r, my - r, mx + r, my + r), fill=int(150 * (1.0 - k / 40.0) ** 2))
    halo = halo.filter(ImageFilter.GaussianBlur(18))
    img = Image.composite(Image.new("RGB", (W, H), (190, 206, 230)), img, halo)
    disc = Image.new("L", (W, H), 0)
    R = 46
    ImageDraw.Draw(disc).ellipse((mx - R, my - R, mx + R, my + R), fill=255)
    disc = disc.filter(ImageFilter.GaussianBlur(1.5))
    seas = fbm(256, 256, 3, 3, 3, rng).resize((2 * R, 2 * R))
    face = Image.new("RGB", (W, H), (244, 246, 236))
    face.paste(tint(seas, (196, 202, 200), (250, 252, 244)), (int(mx - R), int(my - R)))
    img = Image.composite(face, img, disc)
    # the woods on the horizon: two rows of round crowns, the far one hazy blue, the near one dark
    for base_v, amp, col, seed, size in ((0.5, 0.045, (34, 52, 70), SEED + 36, 34), (0.5, 0.03, (16, 26, 30), SEED + 37, 22)):
        r2 = random.Random(seed)
        d2 = ImageDraw.Draw(img)
        x = 0.0
        while x < W + size:
            r = size * r2.uniform(0.7, 1.4)
            top = H * base_v - H * amp * r2.uniform(0.35, 1.0)
            for ox in (-W, 0, W):
                d2.ellipse((x + ox - r, top, x + ox + r, top + r * 2.2), fill=col)
                d2.rectangle((x + ox - r * 0.9, min(top + r, H * 0.5), x + ox + r * 0.9, H * 0.5 + 6), fill=col)
            x += r * r2.uniform(0.8, 1.3)
    img.paste(grad.resize((W, H)).crop((0, H // 2 + 8, W, H)), (0, H // 2 + 8))   # the ground under the woods
    os.makedirs(ELVEN, exist_ok=True)
    img.save(os.path.join(ELVEN, "sky.jpg"), quality=86, optimize=True)


JOBS = {"crest": crest, "ice": ice, "ice_detail": ice_detail, "ice_marks": lambda: ice(marks_only=True),
        "ice_layers": ice_layers, "ice_snow": ice_snow, "boards": boards, "stone": stone, "flags": flags,
        "crowd": crowd, "banner": banner, "flame": flame, "sky": sky, "net": net, "blob": blob, "streak": streak,
        "puck_top": puck_top, "tavern_floor": tavern_floor, "elven_sky": elven_sky,
        "elven_stone": elven_stone, "elven_grass": elven_grass, "elven_water": elven_water, "elven_fall": elven_fall,
        "elven_glow": elven_glow}


def main():
    os.makedirs(OUT, exist_ok=True)
    only = None
    for a in sys.argv[1:]:
        if a.startswith("--only="):
            only = a[7:].split(",")
    for name, job in JOBS.items():
        if only and name not in only:
            continue
        job()
        print("made", name)


if __name__ == "__main__":
    main()
