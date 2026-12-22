"""The characters to spot in each arena (#487, scripts/view/arena_cast.gd), into assets/rink/cast/:

    python tools/rink/cast_assets.py [--props] [--drummer] [--maid] [--bearer]

With no step named it does all four, in the background ($BLENDER). Then --import and the rink check.

--props    paint.png's picture (painted here: wood, hide, rope, iron, glass, silver) on the war drum, a mallet, the
           elven lantern staff (these two into src/, which Godot ignores: they become part of who holds them); and the
           dragon (cast_props.py models them all)
--drummer  the castle's drummer: the D&D game's frost troll, his blue turned to stone grey (blue is a team's colour), a mallet
           in each fist; clips rest, slow, beat, wild (two strokes a loop, right at 0, left halfway)
--maid     the tavern's: a tray of tankards; clips tray, walk, serve, duck
--bearer   the elves': the lantern staff; clips stand, walk, raise
"""
import io, os, random, sys, tempfile

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)
import crowd_sheet                              # noqa: E402
from copy_props import read_glb                 # noqa: E402

OUT = os.path.join(ROOT, "assets", "rink", "cast")
CHARS = os.path.join(ROOT, "assets", "characters")
S = 512
GREY = 0.72             # how much of the troll's blue goes


def _grain(im, box, base, spread, long_way, n, rng):
    """Brush strokes along one way of a region."""
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = box
    d.rectangle(box, fill=base)
    for _ in range(n):
        k = 1.0 + rng.uniform(-spread, spread)
        c = tuple(max(0, min(255, int(v * k))) for v in base)
        w = rng.choice((1, 2, 3))
        if long_way == "y":
            x = rng.uniform(x0, x1 - 1)
            a = rng.uniform(y0, y1)
            d.line([(x, a), (min(max(x + rng.uniform(-3, 3), x0), x1 - 1), min(y1 - 1, a + rng.uniform(20, 120)))], fill=c, width=w)
        else:
            y = rng.uniform(y0, y1 - 1)
            a = rng.uniform(x0, x1)
            d.line([(a, y), (min(x1 - 1, a + rng.uniform(20, 120)), min(max(y + rng.uniform(-2, 2), y0), y1 - 1))], fill=c, width=w)


def paint(path):
    """The one picture every prop here is painted with (cast_props.PAINT says where what is)."""
    rng = random.Random(487)
    im = Image.new("RGB", (S, S))
    d = ImageDraw.Draw(im)
    _grain(im, (0, 0, 256, 256), (98, 64, 40), .3, "y", 900, rng)            # wood: staves
    for x in range(0, 256, 32):
        d.line([(x, 0), (x, 255)], fill=(48, 30, 20), width=3)
        d.line([(x + 3, 0), (x + 3, 255)], fill=(134, 94, 62), width=1)
    _grain(im, (256, 0, 512, 256), (212, 190, 150), .06, "x", 500, rng)      # hide: a worn middle, a dark rim, the mark
    soft = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(soft).ellipse((20, 20, 236, 236), fill=255)
    soft = soft.filter(ImageFilter.GaussianBlur(16))
    hide = im.crop((256, 0, 512, 256))
    hide = Image.composite(hide, ImageChops.multiply(hide, Image.new("RGB", (256, 256), (150, 118, 88))), soft)
    h = ImageDraw.Draw(hide)
    red = (128, 40, 30)
    h.ellipse((40, 40, 216, 216), outline=red, width=9)
    for k in range(3):                         # three claw strokes
        x = 96 + 32 * k
        h.polygon([(x + 16, 72 + abs(k - 1) * 8), (x + 9, 130), (x - 14, 186 - abs(k - 1) * 8), (x - 2, 128)], fill=red)
    im.paste(hide, (256, 0))
    _grain(im, (0, 256, 128, 384), (150, 120, 78), .22, "x", 260, rng)       # rope
    for y in range(256, 384, 10):
        d.line([(0, y), (127, y + 9)], fill=(98, 74, 46), width=2)
    _grain(im, (128, 256, 256, 384), (66, 68, 76), .2, "y", 200, rng)        # iron
    _grain(im, (256, 256, 384, 384), (255, 196, 106), .05, "y", 80, rng)     # lantern glass
    _grain(im, (384, 256, 512, 384), (196, 202, 210), .1, "y", 200, rng)     # silver, a mallet's wool
    _grain(im, (0, 384, 256, 512), (124, 42, 32), .16, "x", 300, rng)        # the drum's painted band: red, a cream zigzag
    for x in range(0, 256, 32):
        d.line([(x, 490), (x + 16, 410), (x + 32, 490)], fill=(206, 178, 128), width=8)
    d.rectangle((0, 384, 255, 395), fill=(196, 158, 84))
    d.rectangle((0, 500, 255, 511), fill=(196, 158, 84))
    _grain(im, (256, 384, 512, 512), (120, 90, 62), .22, "x", 700, rng)      # planks
    im.filter(ImageFilter.GaussianBlur(.6)).save(path)


def blender(args, tag):
    lines = crowd_sheet.blender(args, tag)
    print("\n".join(lines))


def troll(path):
    """The troll's texture, most of its blue gone to stone grey; his hide and straps as they are."""
    doc, binc = read_glb(os.path.join(CHARS, "mon_troll_anims.glb"))
    bv = doc["bufferViews"][doc["images"][0]["bufferView"]]
    o = bv.get("byteOffset", 0)
    im = Image.open(io.BytesIO(bytes(binc[o:o + bv["byteLength"]]))).convert("RGB").resize((S, S), Image.LANCZOS)
    h, s, v = im.convert("HSV").split()
    blue = h.point(lambda x: 255 if 115 <= x <= 200 else 0).filter(ImageFilter.GaussianBlur(1.5))
    grey = Image.merge("HSV", (h, s.point(lambda x: int(x * (1 - GREY))), v.point(lambda x: min(255, int(x * 1.12))))).convert("RGB")
    Image.composite(grey, im, blue).save(path, quality=90)


def main():
    steps = sys.argv[1:] or ["--props", "--drummer", "--maid", "--bearer"]
    os.makedirs(OUT, exist_ok=True)
    build = os.path.join(HERE, "build_patron.py")
    with tempfile.TemporaryDirectory(prefix="cast_") as tmp:
        png = os.path.join(tmp, "paint.png")
        paint(png)
        if "--props" in steps:
            blender([os.path.join(HERE, "cast_props.py"), "--", png, OUT], "cast props")
        if "--drummer" in steps:
            skin = os.path.join(tmp, "drummer.jpg")
            troll(skin)
            blender([build, "--", os.path.join(CHARS, "mon_troll_anims.glb"), os.path.join(OUT, "drummer.glb"), "--tris=3600",
                     "--keep=idle", "--cast=drummer", "--skin=" + skin, "--prop=" + os.path.join(OUT, "src", "mallet.glb")], "drummer")
        if "--maid" in steps:
            blender([build, "--", os.path.join(CHARS, "npc_villager_f_anims.glb"), os.path.join(OUT, "maid.glb"),
                     "--keep=idle,walk,crouch", "--cast=maid",
                     "--prop=" + os.path.join(ROOT, "assets", "rink", "tavern", "src", "tray_meshy.glb")], "maid")
        if "--bearer" in steps:
            blender([build, "--", os.path.join(CHARS, "body_elf_m_anims.glb"), os.path.join(OUT, "bearer.glb"),
                     "--keep=idle,walk", "--cast=bearer", "--prop=" + os.path.join(OUT, "src", "staff.glb")], "bearer")


if __name__ == "__main__":
    main()
