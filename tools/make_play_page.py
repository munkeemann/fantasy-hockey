"""The pictures of the players' page, docs/play/index.html (#350): the page people get sent to download the game.
Everything is cut from the game's own art, so run it again when that art changes. Needs Pillow.

  python tools/make_play_page.py [--hero=RENDER.png]

--hero: a new 1920 x 1080 render of the join screen's skaters without its planks (else docs/play/img/hero.jpg is kept):
  $GODOT --headless --path . --script res://tools/ui_shot.gd -- OUT --stage --arena=tavern --size=1920x1080 --only=lobby_bots
  $BLENDER -b --factory-startup --python tools/rink/render_shot.py -- OUT/lobby_bots_stage.glb \
      OUT/lobby_bots_1920x1080_stage.json OUT/hero.png

Writes docs/play/img/: hero.jpg, hero_phone.jpg (the same picture cut for a phone), share.jpg (1200 x 630, the card
Discord shows), a hat trick from docs/match, the planks and frames as
.webp, and one portrait a class.
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "play", "img")
FONT = os.path.join(ROOT, "assets", "fonts", "FiraSans-Bold.ttf")
UI = ["beam", "plank_lit", "panel"]
# A class a portrait, the two sides by turns (docs/design/portraits, named by look).
CLASSES = ["realm_heavy", "greenskins_paladin", "realm_ranger", "greenskins_druid", "realm_monk", "greenskins_rogue",
           "realm_sorcerer", "greenskins_cleric"]
PHONE = (465, 330, 1465, 900)     # hero.jpg's part a phone shows
CARD = (0, 0, 1920, 1034)     # and the share card's
CARVED = (61, 33, 15)             # the title, as if cut into the beam (UiTheme.CARVED)
EDGE = (222, 170, 110)
SNOW = (247, 240, 219)            # words on a plank (UiTheme.WOOD_TEXT)


def ui(name):
    return Image.open(os.path.join(ROOT, "assets", "ui", name + ".png")).convert("RGBA")


def words(im, at, text, size, fill, edge, width):
    f = ImageFont.truetype(FONT, size)
    ImageDraw.Draw(im).text(at, text, font=f, fill=fill, anchor="mm", stroke_width=width, stroke_fill=edge)


def stretched(name, w, cap):
    """A plank made w wide: its painted ends kept, its middle stretched (as the menus do)."""
    p = ui(name)
    out = Image.new("RGBA", (w, p.height))
    out.paste(p.crop((0, 0, cap, p.height)), (0, 0))
    out.paste(p.crop((cap, 0, p.width - cap, p.height)).resize((w - 2 * cap, p.height), Image.LANCZOS), (cap, 0))
    out.paste(p.crop((p.width - cap, 0, p.width, p.height)), (w - cap, 0))
    return out


def card(hero):
    """The picture in a chat: the skaters, the title's icy beam, and what it is."""
    x0, y0, x1, y1 = CARD
    h = round((x1 - x0) * 630 / 1200)
    im = hero.crop((x0, y1 - h, x1, y1)).resize((1200, 630), Image.LANCZOS).convert("RGBA")
    shade = Image.new("L", (1, 630))
    for y in range(630):
        shade.putpixel((0, y), max(0, int(150 * (1 - y / 260))) if y < 260 else 0)
    im.paste(Image.new("RGBA", im.size, (10, 8, 8, 255)), (0, 0), shade.resize(im.size))
    beam = ui("beam").resize((560, 220), Image.LANCZOS)
    words(beam, (280, 68), "FROSTBREAK", 82, CARVED, EDGE, 2)
    glow = Image.new("RGBA", im.size)
    glow.paste((0, 0, 0, 150), (320, 14), beam.getchannel("A"))
    im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(14)))
    im.alpha_composite(beam, (320, 2))
    plank = stretched("plank", 800, 90)
    words(plank, (400, 52), "Free fantasy ice hockey for Windows", 38, SNOW, (30, 18, 10), 3)
    im.alpha_composite(plank, (200, 524))
    return im.convert("RGB")


def main():
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "hero.jpg")
    for a in sys.argv[1:]:
        if a.startswith("--hero="):
            Image.open(a[7:]).convert("RGB").resize((1920, 1080), Image.LANCZOS).save(path, quality=84, progressive=True)
    hero = Image.open(path).convert("RGB")
    hero.crop(PHONE).resize((1000, 570), Image.LANCZOS).save(os.path.join(OUT, "hero_phone.jpg"), quality=82, progressive=True)
    card(hero).save(os.path.join(OUT, "share.jpg"), quality=88, progressive=True)
    for name in UI:
        ui(name).save(os.path.join(OUT, name + ".webp"), quality=86, method=6)
    for look in CLASSES:
        Image.open(os.path.join(ROOT, "docs", "design", "portraits", look + ".webp")).save(
            os.path.join(OUT, look + ".webp"), quality=86, method=6)
    Image.open(os.path.join(ROOT, "assets", "icon", "icon.png")).convert("RGBA").resize((64, 64), Image.LANCZOS).save(
        os.path.join(OUT, "icon.png"))
    Image.open(os.path.join(ROOT, "assets", "rink", "boards.jpg")).convert("RGB").resize((512, 128), Image.LANCZOS).save(
        os.path.join(OUT, "boards.jpg"), quality=80)
    hats = Image.open(os.path.join(ROOT, "docs", "match", "hats_air.jpg")).convert("RGB")
    hats.crop((0, 40, 1280, 707)).resize((960, 500), Image.LANCZOS).save(os.path.join(OUT, "hats.jpg"), quality=80, progressive=True)
    total = 0
    for f in sorted(os.listdir(OUT)):
        n = os.path.getsize(os.path.join(OUT, f))
        total += n
        print("%-28s %6.1f KB" % (f, n / 1024))
    print("all of it %.0f KB" % (total / 1024))


if __name__ == "__main__":
    main()
