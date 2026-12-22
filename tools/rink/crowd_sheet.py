"""One arena's painted crowd (#483): render_crowd.py's pictures packed into a crowd.png, a column a fan, a row a pose
(scripts/view/crowd_life.gd POSES says what each row is for), and for the castle the five rows again in the other team's
colour. Used by fan_assets.py, tavern_assets.py and elven_assets.py; Pillow, and Blender in the background."""
import json, os, shutil, subprocess, sys, tempfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
BLENDER = os.environ.get("BLENDER") or shutil.which("blender") or r"E:/Blender/blender-5.2.2-windows-x64/blender.exe"
LOW = 0x00004000 if os.name == "nt" else 0       # BELOW_NORMAL_PRIORITY_CLASS


def blender(args, tag):
    r = subprocess.run([BLENDER, "-b", "--factory-startup", "--python"] + args, cwd=ROOT, creationflags=LOW,
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    lines = (r.stdout + r.stderr).splitlines()
    keep = [l for l in lines if l.startswith(("PATRON", "CROWD", "SLIM", "PROP", "CAST")) or "Error" in l or "Traceback" in l]
    if r.returncode != 0 or any("Traceback" in l for l in keep):
        keep += lines[-12:]
        sys.exit("%s failed\n%s" % (tag, "\n".join(keep)))
    return keep


def make(png, blocks, size, base=0.0, px=(128, 256), fringe=(70, 50, 38)):
    """blocks: lists of cells (render_crowd.py's; each its "poses"), one under the other; size: a cell in metres.
    fringe: what the clear pixels are, so mipmaps fringe the sprites with that, not black."""
    tmp = tempfile.mkdtemp(prefix="crowd_")
    cells = []
    for b, block in enumerate(blocks):
        for i, c in enumerate(block):
            cells.append(dict(c, name="b%d_%d" % (b, i)))
    job = os.path.join(tmp, "job.json")
    json.dump({"out": tmp, "w": size[0], "h": size[1], "px": [px[0] * 2, px[1] * 2], "base": base, "cells": cells}, open(job, "w"))
    blender([os.path.join(HERE, "render_crowd.py"), "--", job], os.path.basename(os.path.dirname(png)) + " crowd")
    rows = len(blocks[0][0]["poses"])
    sheet = Image.new("RGBA", (px[0] * len(blocks[0]), px[1] * rows * len(blocks)), (0, 0, 0, 0))
    for b, block in enumerate(blocks):
        for i in range(len(block)):
            for f in range(rows):
                cell = Image.open(os.path.join(tmp, "b%d_%d_%d.png" % (b, i, f))).convert("RGBA").resize(px, Image.LANCZOS)
                sheet.paste(cell, (i * px[0], (b * rows + f) * px[1]))
    a = sheet.getchannel("A")
    rgb = Image.composite(sheet.convert("RGB"), Image.new("RGB", sheet.size, fringe), a.point(lambda v: 255 if v > 0 else 0))
    os.makedirs(os.path.dirname(png), exist_ok=True)
    Image.merge("RGBA", (*rgb.split(), a)).save(png, optimize=True)
    shutil.rmtree(tmp, ignore_errors=True)
    print("%s %d x %d: %d fans x %d poses" % (os.path.basename(png), sheet.size[0], sheet.size[1],
                                              len(blocks[0]) * len(blocks), rows))
