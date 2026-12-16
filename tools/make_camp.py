"""The camp's campfire (#313): Gemini's paintings made ready for the game.

    python tools/make_camp.py <dir with the paintings>      writes assets/ui/camp/*, then --import (numpy, Pillow)

  cart.jpg       the night, the goblin and his cart (its rail empty: the cards hang there), nobody at the fire
  campers.jpg    three skaters on their log from behind, on magenta      -> campers.webp
  firepit.jpg    the ring of stones and its embers, on magenta           -> firepit.webp
  flames.jpg     the flames alone, on black                              -> flames.webp
How they were asked for: docs/DESIGN.md, "The campfire".
"""
import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui", "camp")


def cut(img):
    """Magenta taken out, with no pink rim."""
    a = np.asarray(img.convert("RGB"), np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    pink = np.clip((np.minimum(r, b) - g - 45.0) / 110.0, 0.0, 1.0)
    edge = pink > 0.0
    # (the gnome's ears are pink too, but a paler, yellower one: blue well under red)
    skin = (r - b) > 45.0
    pink = np.where(skin, 0.0, pink)
    out = a.copy()
    out[..., 0] = np.where(edge & ~skin, np.minimum(r, g * 1.3 + 10), r)
    out[..., 2] = np.where(edge & ~skin, np.minimum(b, g * 1.2 + 10), b)
    return Image.fromarray(np.dstack([out, (1.0 - pink) * 255.0]).clip(0, 255).astype(np.uint8), "RGBA")


def trim(img):
    return img.crop(img.getchannel("A").point(lambda v: 255 if v > 100 else 0).getbbox())


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    os.makedirs(OUT, exist_ok=True)
    src = lambda n: Image.open(os.path.join(sys.argv[1], n + ".jpg"))
    src("cart").convert("RGB").resize((2048, 1152), Image.LANCZOS).save(os.path.join(OUT, "cart.jpg"), quality=88)
    c = trim(cut(src("campers")))
    c.resize((1200, round(1200 * c.height / c.width)), Image.LANCZOS).save(os.path.join(OUT, "campers.webp"), quality=90)
    f = trim(cut(src("firepit")))
    f.resize((480, round(480 * f.height / f.width)), Image.LANCZOS).save(os.path.join(OUT, "firepit.webp"), quality=90)
    a = np.asarray(src("flames").convert("RGB"), np.float32)
    alpha = np.clip((a.max(axis=2) - 18.0) / 90.0, 0.0, 1.0)
    fl = trim(Image.fromarray(np.dstack([a, alpha * 255.0]).astype(np.uint8), "RGBA"))
    w, h = fl.size
    pad = Image.new("RGBA", (round(w * 1.4), round(h * 1.12)))     # room to sway
    pad.paste(fl, (round(w * 0.2), round(h * 0.12)))
    pad.resize((320, round(320 * pad.height / pad.width)), Image.LANCZOS).save(os.path.join(OUT, "flames.webp"), quality=90)
    for n in sorted(os.listdir(OUT)):
        if not n.endswith(".import"):
            print(n, os.path.getsize(os.path.join(OUT, n)) // 1024, "KB")
