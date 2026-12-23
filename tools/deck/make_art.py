"""Frostbreak's pictures for Steam's library (#492), from the scenes tools/deck/poster.py renders, into docs/play/deck/:
background.jpg 3840 x 1240 (the page behind PLAY; Steam lays logo.png over its bottom left: logo.json), cover.jpg 600 x 900,
wide.jpg 920 x 430, logo.png, icon.png. on-steam.sh there puts them on a Steam Deck.

    $GODOT --headless --path . --script res://tools/rink/rink_shot.gd -- <work>/arena "--cam=wall:0,2.5,8:-6,11,52:32" --arena=castle --cast=goal:2 --fly=470
    $GODOT --headless --path . --script res://tools/skaters/scene_shot.gd -- <work>/sk/<name> --sheet=poses --look=<look> --cells=<cells>
        barb realm_heavy slap,slapgo@0.06,stride@0.1     orc greenskins_heavy check,stride@0.1    pal realm_paladin stride@0.6,smite_top
        rogue realm_rogue deke@0.18,stride@0.6           goblin greenskins_rogue stride@0.35,stick  drag greenskins_dragon stride@0.1,wind@0.25
    $BLENDER -b --factory-startup --python tools/deck/poster.py -- <work> tools/deck/scenes/<hero|tall|wide>.json <work>/<hero|tall|wide>.png
    python tools/deck/make_art.py <work>
"""
import os, sys
import numpy as np
from PIL import Image, ImageEnhance, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "play", "deck")
work = sys.argv[1]


def grade(i, dark):
    """More depth than Blender's flat curve gives, and a darkening: dark(x, y) in 0..1, x and y 0..1 across the picture."""
    i = ImageEnhance.Color(ImageEnhance.Contrast(i.convert("RGB")).enhance(1.18)).enhance(1.15)
    a = np.asarray(i).astype(np.float32)
    y, x = np.mgrid[0:i.height, 0:i.width].astype(np.float32)
    k = np.clip(dark(x / i.width, y / i.height), 0.0, 1.0)[..., None]
    night = np.array([14, 12, 34], np.float32)
    return Image.fromarray(np.clip(a * (1 - k) + night * k, 0, 255).astype(np.uint8))


def edges(x, y):
    return 0.45 * np.clip(((x - 0.5) * 2) ** 2 * 0.6 + ((y - 0.5) * 2) ** 4 * 0.5, 0, 1)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def with_logo(i, width, cx, top):
    lg = LOGO.resize((width, LOGO.height * width // LOGO.width), Image.LANCZOS)
    at = (int(cx - width / 2), top)
    sh = Image.new("L", i.size, 0)
    sh.paste(lg.getchannel("A").point(lambda v: v * 3 // 4), (at[0], at[1] + width // 60))
    i = Image.composite(Image.new("RGB", i.size, (6, 5, 16)), i, sh.filter(ImageFilter.GaussianBlur(width // 50)))
    i.paste(lg, at, lg)
    return i


LOGO = Image.open(os.path.join(ROOT, "assets", "ui", "logo.png")).convert("RGBA")
os.makedirs(OUT, exist_ok=True)
hero = Image.open(os.path.join(work, "hero.png"))
# the logo's corner darker: the crowd and the ice are both bright there
hero = grade(hero, lambda x, y: edges(x, y) + 0.5 * smooth(0.46, 0.12, x) * smooth(0.22, 0.6, y))
hero.save(os.path.join(OUT, "background.jpg"), quality=88, optimize=True)
tall = grade(Image.open(os.path.join(work, "tall.png")), edges)
with_logo(tall, 1080, tall.width / 2, 70).resize((600, 900), Image.LANCZOS).save(os.path.join(OUT, "cover.jpg"), quality=92, optimize=True)
wide = grade(Image.open(os.path.join(work, "wide.png")), edges)
with_logo(wide, 900, wide.width / 2, 16).resize((920, 430), Image.LANCZOS).save(os.path.join(OUT, "wide.jpg"), quality=92, optimize=True)
LOGO.save(os.path.join(OUT, "logo.png"), optimize=True)
Image.open(os.path.join(ROOT, "assets", "icon", "icon_256.png")).save(os.path.join(OUT, "icon.png"), optimize=True)
for n in sorted(os.listdir(OUT)):
    print(n, os.path.getsize(os.path.join(OUT, n)) // 1024, "KB")
