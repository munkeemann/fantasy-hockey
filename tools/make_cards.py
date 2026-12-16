"""The camp's cards (#312): Gemini's pictures made ready for the game.

    python tools/make_cards.py <dir with the drawings>      writes assets/ui/cards/*.webp, then --import

The drawings (tools/make_image.py; gemini-3.1-flash-image, about $0.07 each): scroll.jpg, a blank scroll on magenta, and one
square picture a card on plain cream parchment, named as in Camp.CARDS, every one drawn with boots.jpg as its --ref so they
are all by one hand (the words they were asked for with: docs/DESIGN.md, "The camp").
  scroll.webp   the scroll cut out, its middle stretched to the card's shape
  <card>.webp   the drawing alone: the parchment it was drawn on is taken out (what is darker than it stays, as ink), so it
                sits on the scroll's own
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui", "cards")
CARD = (520, 1000)     # px: twice the card on the 1600 x 900 canvas
ART = 440


def scroll(path):
    img = np.asarray(Image.open(path).convert("RGB"), np.float32)
    r, g, b = img[..., 0], img[..., 1], img[..., 2]
    pink = np.clip((np.minimum(r, b) - g - 40.0) / 120.0, 0.0, 1.0)      # how magenta: the background 1, parchment 0
    a = 1.0 - pink
    img[..., 0] = np.where(pink > 0.0, np.minimum(r, g * 1.25 + 12), r)  # no pink rim
    img[..., 2] = np.where(pink > 0.0, np.minimum(b, g), b)
    out = Image.fromarray(np.dstack([img, a * 255.0]).clip(0, 255).astype(np.uint8), "RGBA")
    out = out.crop(out.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox())
    w, h = out.size
    k = CARD[0] / w
    out = out.resize((CARD[0], round(h * k)), Image.LANCZOS)
    top = round(out.height * 0.24)      # the rolls and the corner flourishes keep their shape
    card = Image.new("RGBA", CARD)
    card.paste(out.crop((0, 0, CARD[0], top)), (0, 0))
    card.paste(out.crop((0, top, CARD[0], out.height - top)).resize((CARD[0], CARD[1] - 2 * top), Image.BICUBIC), (0, top))
    card.paste(out.crop((0, out.height - top, CARD[0], out.height)), (0, CARD[1] - top))
    # The knobs slimmer and the sheet as much wider.
    side, slim = round(CARD[0] * 0.095), round(CARD[0] * 0.06)
    wide = Image.new("RGBA", CARD)
    wide.paste(card.crop((0, 0, side, CARD[1])).resize((slim, CARD[1]), Image.LANCZOS), (0, 0))
    wide.paste(card.crop((side, 0, CARD[0] - side, CARD[1])).resize((CARD[0] - 2 * slim, CARD[1]), Image.LANCZOS), (slim, 0))
    wide.paste(card.crop((CARD[0] - side, 0, CARD[0], CARD[1])).resize((slim, CARD[1]), Image.LANCZOS), (CARD[0] - slim, 0))
    card = wide
    card.save(os.path.join(OUT, "scroll.webp"), quality=88, method=6)


def drawing(path, name):
    im = Image.open(path).convert("RGB")
    img = np.asarray(im, np.float32)
    # The parchment: the brightest there is round about, smoothed wide.
    small = im.resize((128, 128), Image.BOX).filter(ImageFilter.MaxFilter(25)).filter(ImageFilter.GaussianBlur(14))
    page = np.asarray(small.resize(im.size, Image.BICUBIC), np.float32)
    rel = np.clip(img / np.maximum(page, 1.0), 0.0, 1.0)                  # 1: bare page
    yy, xx = np.mgrid[0:im.height, 0:im.width].astype(np.float32)
    edge = np.minimum.reduce([xx, yy, im.width - 1 - xx, im.height - 1 - yy]) / im.width
    fade = np.clip(edge / 0.045, 0.0, 1.0)[..., None]
    rel = 1.0 - (1.0 - rel) * fade
    a = np.clip((1.0 - rel.min(axis=2) - 0.035) / 0.965, 0.0, 1.0)        # colour to alpha, over white
    col = np.where(a[..., None] > 0.002, 1.0 - (1.0 - rel) / np.maximum(a, 0.002)[..., None], 0.0)
    out = np.dstack([col.clip(0.0, 1.0), np.minimum(a * 1.04, 1.0)]) * 255.0
    out = Image.fromarray(out.astype(np.uint8), "RGBA")
    box = out.getchannel("A").point(lambda v: 255 if v > 90 else 0).getbbox()
    cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
    half = max(box[2] - box[0], box[3] - box[1]) / 2 * 1.08               # every object as large on its card
    out = out.crop((round(cx - half), round(cy - half), round(cx + half), round(cy + half))).resize((ART, ART), Image.LANCZOS)
    out.save(os.path.join(OUT, name + ".webp"), quality=90, method=6)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    os.makedirs(OUT, exist_ok=True)
    for f in sorted(os.listdir(sys.argv[1])):
        if f.endswith(".jpg"):
            n = f[:-4]
            scroll(os.path.join(sys.argv[1], f)) if n == "scroll" else drawing(os.path.join(sys.argv[1], f), n)
            print(n)
