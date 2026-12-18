"""The front menu's logo (#379): assets/ui/src/logo_src.jpg (Gemini, the owner's pick B of three) cut out of its black
background into assets/ui/logo.png. Needs Pillow and numpy. Then run Godot's --import."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "ui", "src", "logo_src.jpg")
OUT = os.path.join(ROOT, "assets", "ui", "logo.png")
DARK = 26       # a pixel this dark or darker, joined to the edge, is background
WIDTH = 1200    # px wide when written


def main():
    im = Image.open(SRC).convert("RGB")
    a = np.asarray(im).astype(np.int16)
    dark = (a.max(axis=2) <= DARK).astype(np.uint8) * 255
    m = Image.fromarray(dark, "L").copy()   # (a writable copy: floodfill on the array's view does nothing)
    w, h = m.size
    for xy in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        if m.getpixel(xy) == 255:
            ImageDraw.floodfill(m, xy, 128)
    bg = np.asarray(m) == 128
    alpha = np.where(bg, 0, 255).astype(np.uint8)
    # soft edge: grow the background by a pixel and fade the rim by how dark it is
    rim = Image.fromarray(alpha, "L").filter(ImageFilter.MinFilter(3))
    rim = np.asarray(rim)
    lum = a.max(axis=2)
    soft = np.clip((lum - 6) * 255 // 40, 0, 255).astype(np.uint8)
    alpha = np.where((alpha == 255) & (rim == 0), np.minimum(soft, 255), alpha).astype(np.uint8)
    rgba = np.dstack([np.asarray(im), alpha])
    out = Image.fromarray(rgba, "RGBA")
    box = out.getbbox()
    out = out.crop(box)
    out = out.resize((WIDTH, round(out.height * WIDTH / out.width)), Image.LANCZOS)
    out.save(OUT, optimize=True)
    print("wrote", os.path.relpath(OUT, ROOT), out.size)


if __name__ == "__main__":
    main()
