"""Puts frame folders side by side into one GIF (Pillow): a before / after clip of a skater (ticket 245).

  python tools/skaters/make_clip.py <out.gif> <fps> <label>=<frames dir> [<label>=<frames dir> ...] [--scale=0.8]
      [--strip=<out.jpg>:<every Nth frame>]

The frame folders are what tools/skaters/render_shot.py --frames=<dir> writes (000.png, 001.png ...), from
tools/skaters/carry_strip.gd. Each folder is a column, its label written at the top; the folders play in step.
"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

args = [a for a in sys.argv[1:] if not a.startswith("--")]
opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
out, fps = args[0], float(args[1])
cols = [a.split("=", 1) for a in args[2:]]
scale = float(opts.get("scale", "1"))


def font(size):
    for name in ("arialbd.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


sets = []
for label, d in cols:
    names = sorted(n for n in os.listdir(d) if n.endswith(".png"))
    sets.append((label, [os.path.join(d, n) for n in names]))
n = min(len(s[1]) for s in sets)
frames = []
for i in range(n):
    tiles = [Image.open(s[1][i]).convert("RGB") for s in sets]
    w, h = tiles[0].size
    sheet = Image.new("RGB", (w * len(tiles), h), (60, 64, 70))
    for k, t in enumerate(tiles):
        sheet.paste(t, (k * w, 0))
        dr = ImageDraw.Draw(sheet)
        dr.text((k * w + 10, 8), sets[k][0], fill=(20, 24, 32), font=font(max(14, h // 22)))
    if scale != 1.0:
        sheet = sheet.resize((int(sheet.width * scale), int(sheet.height * scale)), Image.LANCZOS)
    frames.append(sheet)
pal = frames[len(frames) // 2].quantize(colors=128, method=Image.MEDIANCUT)
gif = [f.quantize(palette=pal, dither=Image.NONE) for f in frames]
gif[0].save(out, save_all=True, append_images=gif[1:], duration=int(round(1000.0 / fps)), loop=0, optimize=False)
print("CLIP", out, "%d frames, %.1f s, %.1f MB" % (n, n / fps, os.path.getsize(out) / 1e6))
if "strip" in opts:
    path, every = opts["strip"].rsplit(":", 1)
    pick = frames[::int(every)]
    strip = Image.new("RGB", (pick[0].width, pick[0].height * len(pick)))
    for k, f in enumerate(pick):
        strip.paste(f, (0, k * f.height))
    strip.save(path, quality=85)
    print("STRIP", path, len(pick), "rows")
