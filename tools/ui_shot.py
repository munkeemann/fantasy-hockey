"""Draws tools/ui_shot.gd's layout dumps as flat mock-ups: every box in its colours, every line of text at its size,
place and face (serif or not), the gold glow on whatever has focus, the crosshair overlays, and under it all each
camera's view of the 3D scene as the wireframe ui_shot.gd projected (ice, lines, boards, nets, skaters as blocks, the
puck). Not a screenshot: no real lighting, models or font rendering. Good for checking layout and framing: overlap,
clipping, text past its box, things off the screen, where the skaters and tags sit in each view.

    python tools/ui_shot.py <dir with the .json dumps> [--only=front]

Writes <name>.png beside each <name>.json, at the window's real pixel size. Needs Pillow.
"""
import glob
import json
import os
import re
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, features

SANS = ["C:/Windows/Fonts/seguisb.ttf", "C:/Windows/Fonts/segoeuib.ttf", "C:/Windows/Fonts/arialbd.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]
SERIF = ["C:/Windows/Fonts/palab.ttf", "C:/Windows/Fonts/BKANT.TTF", "C:/Windows/Fonts/cambriab.ttf",
         "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"] + SANS
_fonts = {}
LINING = {"features": ["lnum"]} if features.check("raqm") else {}   # the compendium's figures (#286)


REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def res(path):
    """A res:// path as a file in the repo."""
    return os.path.join(REPO, path[6:]) if path.startswith("res://") else path


def font(px, serif=False, face="", weight=0):
    px = max(6, int(round(px)))
    key = (px, serif, face, weight)
    if key not in _fonts:
        if face and os.path.exists(res(face)):
            _fonts[key] = ImageFont.truetype(res(face), px)
            if weight:
                _fonts[key].set_variation_by_axes([weight])
            return _fonts[key]
        for f in (SERIF if serif else SANS):
            if os.path.exists(f):
                _fonts[key] = ImageFont.truetype(f, px)
                break
        else:
            _fonts[key] = ImageFont.load_default()
    return _fonts[key]


def rgba(c, alpha=1.0):
    return (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), int(max(0.0, min(1.0, c[3] * alpha)) * 255))


def backdrop(w, h, views, k):
    """Each camera's view: the dark arena, then the projected scene, clipped to its cell."""
    img = Image.new("RGBA", (w, h), (8, 13, 24, 255))
    for v in views:
        x, y, cw, ch = [c * k for c in v["rect"]]
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        d.rectangle([x, y, x + cw, y + ch], fill=(10, 16, 30, 255))
        for s in v["shapes"]:
            if "poly" in s:
                pts = [(p[0] * k, p[1] * k) for p in s["poly"]]
                fill = rgba(s["fill"])
                d.polygon(pts, fill=fill if fill[3] > 0 else None)
                edge = rgba(s["edge"])
                if edge[3] > 0:
                    d.line(pts + [pts[0]], fill=edge, width=max(1, int(k)))
            else:
                x0, y0, x1, y1 = [c * k for c in s["seg"]]
                d.line([(x0, y0), (x1, y1)], fill=rgba(s["color"]), width=max(1, int(s["width"] * k)))
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rectangle([x, y, x + cw - 1, y + ch - 1], fill=255)
        img.paste(layer, (0, 0), Image.composite(layer.getchannel("A"), Image.new("L", (w, h), 0), mask))
    return img


def layer_draw(img, fn):
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    fn(ImageDraw.Draw(over), over)
    return Image.alpha_composite(img, over)


_tex = {}


def nine_slice(path, margins, w, h, k):
    """The picture stretched to w x h pixels the way Godot's StyleBoxTexture does: corners as painted (scaled by k,
    the canvas-to-window factor), edges stretched one way, the middle both."""
    if path not in _tex:
        _tex[path] = Image.open(res(path)).convert("RGBA")
    src = _tex[path]
    sw, sh = src.size
    ml, mt, mr, mb = [int(m) for m in margins]
    dl, dt, dr, db = [int(round(m * k)) for m in margins]
    if dl + dr > w:
        f = w / max(1, dl + dr); dl, dr = int(dl * f), w - int(dl * f)
    if dt + db > h:
        f = h / max(1, dt + db); dt, db = int(dt * f), h - int(dt * f)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    xs = [(0, ml, 0, dl), (ml, sw - mr, dl, w - dr), (sw - mr, sw, w - dr, w)]
    ys = [(0, mt, 0, dt), (mt, sh - mb, dt, h - db), (sh - mb, sh, h - db, h)]
    for sx0, sx1, dx0, dx1 in xs:
        for sy0, sy1, dy0, dy1 in ys:
            if sx1 > sx0 and sy1 > sy0 and dx1 > dx0 and dy1 > dy0:
                out.paste(src.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0), Image.LANCZOS), (dx0, dy0))
    return out


def draw_box(img, r, box, k, alpha):
    x0, y0, x1, y1 = r[0] * k, r[1] * k, (r[0] + r[2]) * k, (r[1] + r[3]) * k
    if x1 - x0 < 1 or y1 - y0 < 1 or not box:
        return img
    if box.get("tex"):
        piece = nine_slice(box["tex"], box["margins"], int(round(x1 - x0)), int(round(y1 - y0)), k)
        m = box.get("mod", [1, 1, 1, 1])
        if m[:3] != [1, 1, 1] or m[3] * alpha < 0.999:
            bands = [b.point(lambda v, f=f: min(255, int(v * f))) for b, f in zip(piece.split(), m[:3] + [m[3] * alpha])]
            piece = Image.merge("RGBA", bands)
        over = Image.new("RGBA", img.size, (0, 0, 0, 0))
        over.paste(piece, (int(round(x0)), int(round(y0))))
        return Image.alpha_composite(img, over)
    rad = min(box.get("radius", 0) * k, (x1 - x0) / 2, (y1 - y0) / 2)
    bw = box.get("width", 0) * k
    if box.get("glow"):
        g = box["glow"]
        grow = box.get("glow_size", 8) * k
        over = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(over).rounded_rectangle([x0 - grow * 0.5, y0 - grow * 0.5, x1 + grow * 0.5, y1 + grow * 0.5],
                                               radius=rad + grow * 0.5, outline=rgba(g, alpha), width=max(2, int(grow * 0.7)))
        img = Image.alpha_composite(img, over.filter(ImageFilter.GaussianBlur(max(1.0, grow * 0.45))))

    def body(d, over):
        fill = rgba(box["fill"], alpha) if box.get("fill") else None
        if fill and fill[3] == 0:
            fill = None
        outline = rgba(box["border"], alpha) if bw > 0 else None
        d.rounded_rectangle([x0, y0, x1, y1], radius=rad, fill=fill, outline=outline, width=max(1, int(round(bw))) if outline else 0)
        wb = box.get("width_bottom", 0) * k
        if wb > bw + 0.5:   # (an entry of the compendium, #286, has only this one)
            d.rectangle([x0 + rad, y1 - wb, x1 - rad, y1], fill=rgba(box["border"], alpha))
    return layer_draw(img, body)


def wrap(text, f, max_w, squeeze):
    lines = []
    for para in text.split("\n"):
        cur = ""
        for word in para.split(" "):
            trial = (cur + " " + word) if cur else word
            if f.getlength(trial) * squeeze <= max_w or not cur:
                cur = trial
            else:
                lines.append(cur)
                cur = word
        lines.append(cur)
    return lines


def draw_text(img, n, k, alpha):
    r = n["rect"]
    size = n["font"] * k
    f = font(size * 0.98, n.get("serif", False), n.get("face", ""), n.get("weight", 0))
    text = n["text"]
    longest = max(text.split("\n"), key=lambda s: f.getlength(s))
    pil_w = max(f.getlength(longest), 1.0)
    squeeze = (n["text_w"] * k) / pil_w if n["text_w"] > 0 else 1.0
    lines = wrap(text, f, r[2] * k, squeeze) if n.get("wrap") else text.split("\n")
    line_h = (n.get("line_h") or n["text_h"] / max(1, text.count("\n") + 1)) * k
    total_h = line_h * len(lines)
    y = (r[1] - n.get("lift", 0)) * k
    va = n.get("valign", 0)
    if va == 1:
        y += (r[3] * k - total_h) / 2
    elif va == 2:
        y += r[3] * k - total_h
    col = rgba(n["color"], alpha)
    out_w = n.get("outline", 0) * k * 0.5
    out_c = rgba(n.get("outline_color", [0, 0, 0, 0.85]), alpha)
    asc, desc = f.getmetrics()
    for i, line in enumerate(lines):
        if not line:
            continue
        w = f.getlength(line)
        if n.get("weight"):   # (the compendium's: drawn 4 times larger and reduced, as small letters round their widths here)
            exact = font(size * 0.98 * 4, False, n.get("face", ""), n["weight"])
            starts = [m.start() for m in re.finditer(r"\S+", line)]
            along = lambda i: exact.getlength(line[:i]) / 4 + line[:i].count(" ") * n.get("gap", 0) * k
            w, squeeze = along(len(line)), 1.0
        pad = int(out_w) + 4
        tile = Image.new("RGBA", (int(w) + pad * 2 + 2, asc + desc + pad * 2), (0, 0, 0, 0))
        td = ImageDraw.Draw(tile)
        if out_w >= 1 and out_c[3] > 0:
            td.text((pad, pad), line, font=f, fill=col, stroke_width=int(round(out_w)), stroke_fill=out_c)
        elif n.get("weight"):
            big = Image.new("L", (tile.width * 4, tile.height * 4), 0)
            for at, word in zip(starts, line.split()):
                ImageDraw.Draw(big).text(((pad + along(at)) * 4, (pad + asc) * 4), word, font=exact, fill=255, anchor="ls", **LINING)
            ink = Image.new("RGBA", tile.size, col[:3] + (255,))
            ink.putalpha(big.resize(tile.size, Image.BOX).point(lambda v: v * col[3] // 255))
            tile = ink
        else:
            td.text((pad, pad), line, font=f, fill=col)
            if n.get("bold"):   # (Godot's embolden, roughly: the same letters a little to the side)
                side = Image.new("RGBA", tile.size, (0, 0, 0, 0))
                ImageDraw.Draw(side).text((pad + 1, pad), line, font=f, fill=col[:3] + (int(col[3] * 0.5),))
                tile = Image.alpha_composite(side, tile)
        if abs(squeeze - 1.0) > 0.02:
            tile = tile.resize((max(1, int(round(tile.width * squeeze))), tile.height), Image.LANCZOS)
        line_w = w * squeeze
        x = (r[0] + n.get("inset", 0)) * k
        ha = n.get("halign", 0)
        if ha == 1:
            x += (r[2] * k - line_w) / 2
        elif ha == 2:
            x += r[2] * k - line_w
        ty = y + i * line_h + (line_h - (asc + desc)) / 2
        px, py = int(x - pad * squeeze), int(ty - pad)
        over = Image.new("RGBA", img.size, (0, 0, 0, 0))
        over.paste(tile, (px, py))
        img = Image.alpha_composite(img, over)
    return img


def engraved(path, w, h):
    """The compendium's 3D figure as assets/ui/tome/engraving.gdshader draws it (#286): colours worn toward sepia, an ink
    line round it and along its edges, pen strokes in its shadows, faded out at the picture's rim."""
    ink, paper = (43, 23, 13), (1.0, 0.94, 0.82)
    c = Image.open(path).convert("RGBA").resize((w, h), Image.LANCZOS)
    a = c.getchannel("A")
    rgb = c.convert("RGB")
    y = rgb.convert("L")
    old = Image.merge("RGB", [y.point(lambda v, f=f: min(255, int(v * f))) for f in (1.08, 0.94, 0.74)])
    col = Image.blend(old, rgb, 0.72)
    col = Image.merge("RGB", [b.point(lambda v, f=f: int(v * f)) for b, f in zip(col.split(), paper)])
    pen = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(pen)
    for t in range(0, w + h, 5):
        d.line([(t, 0), (t - h, h)], fill=255, width=2)
    dark = y.point(lambda v: int(max(0.0, min(1.0, (87 - v) / 61.0)) * 115))
    col.paste(ink, (0, 0), ImageChops.multiply(pen, dark))
    edge = rgb.convert("L").filter(ImageFilter.FIND_EDGES).point(lambda v: int(max(0.0, min(1.0, (v - 60) / 110.0)) * 140))
    col.paste(ink, (0, 0), ImageChops.multiply(edge, a))
    out = Image.new("RGB", (w, h), ink)
    out.paste(col, (0, 0), a)
    rim = Image.new("L", (w, h), 0)
    ImageDraw.Draw(rim).rectangle([8, 8, w - 9, h - 9], fill=255)
    wide = ImageChops.lighter(a, a.filter(ImageFilter.MaxFilter(3)).point(lambda v: int(v * 0.9)))
    out.putalpha(ImageChops.multiply(wide, rim.filter(ImageFilter.GaussianBlur(4))))
    return out


def render(path):
    data = json.load(open(path, encoding="utf-8"))
    w, h = data["window"]
    k = w / data["canvas"][0]
    behind = os.path.splitext(path)[0] + "_stage.png"   # the join screen's 3D, rendered (#251: ui_shot.gd --stage)
    figure = any(n.get("figure") for n in data["nodes"])   # the compendium's goes on its page instead (#286)
    if os.path.exists(behind) and not figure:
        img = Image.open(behind).convert("RGBA").resize((w, h), Image.LANCZOS)
    else:
        img = backdrop(w, h, data.get("views", []), k)
    for n in data["nodes"]:
        alpha = n.get("alpha", 1.0)
        if alpha < 0.02 or n.get("view"):
            continue
        if n.get("figure"):
            if os.path.exists(behind):
                x, y, fw, fh = [int(round(v * k)) for v in n["rect"]]
                over = Image.new("RGBA", img.size, (0, 0, 0, 0))
                over.paste(engraved(behind, fw, fh), (x, y))
                img = Image.alpha_composite(img, over)
            continue
        if n.get("shapes"):
            def shapes(d, over, n=n):
                for s in n["shapes"]:
                    c = rgba(s["color"], alpha)
                    if "poly" in s:   # the cooldown icons (#165)
                        d.polygon([(q[0] * k, q[1] * k) for q in s["poly"]], fill=c)
                    elif "pline" in s:
                        d.line([(q[0] * k, q[1] * k) for q in s["pline"]], fill=c, width=max(1, int(round(s["width"] * k))),
                               joint="curve")
                    elif "rect" in s:
                        x, y, rw, rh = [v * k for v in s["rect"]]
                        if s.get("outline", 0) > 0:
                            d.rectangle([x, y, x + rw - 1, y + rh - 1], outline=c, width=max(1, int(s["outline"] * k)))
                        elif rw >= 1 and rh >= 1:
                            d.rectangle([x, y, x + rw, y + rh], fill=c)
                    else:
                        x0, y0, x1, y1 = [v * k for v in s["line"]]
                        d.line([(x0, y0), (x1, y1)], fill=(0, 0, 0, 180), width=max(2, int(s["width"] * k * 2)))
                        d.line([(x0, y0), (x1, y1)], fill=c, width=max(1, int(s["width"] * k)))
            if any("poly" in s or "pline" in s for s in n["shapes"]):
                # see-through shapes over each other (the cooldown icons' sweep, #165): blended one at a time
                for one in n["shapes"]:
                    img = layer_draw(img, lambda d, over, one=one: shapes(d, over, {"shapes": [one]}))
            else:
                img = layer_draw(img, shapes)
        if n.get("box"):
            img = draw_box(img, n["rect"], n["box"], k, alpha)
        if n.get("bar"):
            r = n["rect"]
            bar = {"fill": n["bar"]["fill"], "border": [0, 0, 0, 0], "width": 0, "radius": 2}
            img = draw_box(img, [r[0], r[1], r[2] * n["bar"]["value"], r[3]], bar, k, alpha)
        if n.get("focus"):   # (Godot draws a button's focus box under its words)
            img = draw_box(img, n["rect"], n["focus"], k, alpha)
        if n.get("icon") and n.get("text"):
            ic = Image.open(res(n["icon"])).convert("RGBA")
            ic = ic.resize((max(1, int(ic.width * k)), max(1, int(ic.height * k))), Image.LANCZOS)
            r = n["rect"]
            tw = n["text_w"] * k + ic.width + 4 * k
            ix = int(r[0] * k + (r[2] * k - tw) / 2)
            iy = int(r[1] * k + (r[3] * k - ic.height) / 2)
            over = Image.new("RGBA", img.size, (0, 0, 0, 0))
            over.paste(ic, (ix, iy))
            img = Image.alpha_composite(img, over)
            n = dict(n, rect=[r[0] + (ic.width / k + 4) / 2, r[1], r[2], r[3]])
        if n.get("text"):
            img = draw_text(img, n, k, alpha)
    out = os.path.splitext(path)[0] + ".png"
    img.convert("RGB").save(out)
    return out, data.get("problems", [])


def render_icons(path):
    """ui_shot.gd --icons' icons.json (#165): every ability's symbol on its plate, drawn 2x on the HUD's ice blue."""
    data = json.load(open(path, encoding="utf-8"))
    k = 2
    img = Image.new("RGBA", (data["size"][0] * k, data["size"][1] * k), (196, 218, 236, 255))
    for one in data["shapes"]:
        def draw(d, over, s=one):
            c = rgba(s["color"])
            if "poly" in s:
                d.polygon([(q[0] * k, q[1] * k) for q in s["poly"]], fill=c)
            else:
                d.line([(q[0] * k, q[1] * k) for q in s["pline"]], fill=c, width=max(1, int(round(s["width"] * k))),
                       joint="curve")
        img = layer_draw(img, draw)
    out = os.path.splitext(path)[0] + ".png"
    img.convert("RGB").save(out)
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    only = [a[7:].split(",") for a in sys.argv[1:] if a.startswith("--only=")]
    if not args:
        print(__doc__)
        return 1
    files = sorted(f for f in glob.glob(os.path.join(args[0], "*.json")) if not f.endswith("_stage.json"))
    icons = os.path.join(args[0], "icons.json")
    if icons in files:
        files.remove(icons)
        print("ok    %s" % render_icons(icons))
    if only:
        files = [f for f in files if any(os.path.basename(f).startswith(o + "_") for o in only[0])]
    bad = 0
    for f in files:
        out, problems = render(f)
        bad += len(problems)
        print("%s  %s" % ("LOOK" if problems else "ok  ", out))
    print("ui_shot.py: %d pictures, %d problems noted by ui_shot.gd" % (len(files), bad))
    return 0


if __name__ == "__main__":
    sys.exit(main())
