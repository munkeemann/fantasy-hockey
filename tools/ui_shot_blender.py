"""tools/ui_shot.py's mock-ups without Pillow: draws tools/ui_shot.gd's layout dumps inside background Blender (its
numpy for the boxes, lines and the wireframe scene, its font drawing, blf, for the text). Same picture, a little plainer
(no glow blur, outlines drawn as offset copies). For a PC with Blender but no Pillow.

    $BLENDER -b --factory-startup --python tools/ui_shot_blender.py -- <dir with the .json dumps> [--only=practice_hud]

Writes <name>.png beside each <name>.json, at the window's real pixel size.
"""
import glob
import json
import os
import sys

import blf
import imbuf
import numpy as np

SANS = ["C:/Windows/Fonts/seguisb.ttf", "C:/Windows/Fonts/segoeuib.ttf", "C:/Windows/Fonts/arialbd.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]
SERIF = ["C:/Windows/Fonts/palab.ttf", "C:/Windows/Fonts/BKANT.TTF", "C:/Windows/Fonts/cambriab.ttf",
         "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"] + SANS
_fonts = {}


def font(serif):
    if serif not in _fonts:
        _fonts[serif] = 0
        for f in (SERIF if serif else SANS):
            if os.path.exists(f):
                _fonts[serif] = blf.load(f)
                break
    return _fonts[serif]


def over(img, mask, color, alpha=1.0):
    """Paints color (r, g, b, a in 0..1) over img where mask (0..1, img's shape[:2]) is."""
    a = np.clip(mask * color[3] * alpha, 0.0, 1.0)[..., None]
    img[..., :3] = img[..., :3] * (1.0 - a) + np.array(color[:3]) * a


def poly_mask(h, w, pts):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x0, x1 = max(0, int(min(xs))), min(w, int(max(xs)) + 2)
    y0, y1 = max(0, int(min(ys))), min(h, int(max(ys)) + 2)
    m = np.zeros((h, w))
    if x1 <= x0 or y1 <= y0:
        return m
    yy, xx = np.mgrid[y0:y1, x0:x1] + 0.5
    inside = np.zeros(xx.shape, bool)
    n = len(pts)
    for i in range(n):
        ax, ay = pts[i]
        bx, by = pts[(i + 1) % n]
        if ay == by:
            continue
        cross = ((ay > yy) != (by > yy)) & (xx < (bx - ax) * (yy - ay) / (by - ay) + ax)
        inside ^= cross
    m[y0:y1, x0:x1] = inside
    return m


def line_mask(h, w, a, b, width):
    d = np.array(b, float) - np.array(a, float)
    ln = np.hypot(*d)
    if ln < 1e-6:
        return np.zeros((h, w))
    nx, ny = -d[1] / ln * width * 0.5, d[0] / ln * width * 0.5
    return poly_mask(h, w, [(a[0] + nx, a[1] + ny), (b[0] + nx, b[1] + ny), (b[0] - nx, b[1] - ny), (a[0] - nx, a[1] - ny)])


def rrect_mask(h, w, x0, y0, x1, y1, rad):
    m = np.zeros((h, w))
    X0, X1, Y0, Y1 = max(0, int(x0)), min(w, int(np.ceil(x1))), max(0, int(y0)), min(h, int(np.ceil(y1)))
    if X1 <= X0 or Y1 <= Y0:
        return m
    yy, xx = np.mgrid[Y0:Y1, X0:X1] + 0.5
    cx = np.clip(xx, x0 + rad, x1 - rad)
    cy = np.clip(yy, y0 + rad, y1 - rad)
    dist = np.hypot(xx - cx, yy - cy) - rad
    m[Y0:Y1, X0:X1] = np.clip(0.5 - dist, 0.0, 1.0)
    return m


def draw_box(img, r, box, k, alpha):
    h, w = img.shape[:2]
    x0, y0, x1, y1 = r[0] * k, r[1] * k, (r[0] + r[2]) * k, (r[1] + r[3]) * k
    if x1 - x0 < 1 or y1 - y0 < 1 or not box:
        return
    rad = min(box.get("radius", 0) * k, (x1 - x0) / 2, (y1 - y0) / 2)
    bw = box.get("width", 0) * k
    if box.get("glow"):
        g = box["glow"]
        grow = box.get("glow_size", 8) * k
        outer = rrect_mask(h, w, x0 - grow, y0 - grow, x1 + grow, y1 + grow, rad + grow)
        over(img, outer * 0.5, g, alpha)
    full = rrect_mask(h, w, x0, y0, x1, y1, rad)
    if bw > 0 and box.get("border"):
        wb = max(bw, box.get("width_bottom", 0) * k)
        inner = rrect_mask(h, w, x0 + bw, y0 + bw, x1 - bw, y1 - wb, max(0.0, rad - bw))
        if box.get("fill"):
            over(img, inner, box["fill"], alpha)
        over(img, np.clip(full - inner, 0.0, 1.0), box["border"], alpha)
    elif box.get("fill"):
        over(img, full, box["fill"], alpha)


def text_tile(fid, line, px, color, out_w, out_c):
    """The line drawn on its own transparent tile: (rgba float array y-down, baseline offset from the tile's top)."""
    blf.size(fid, px)
    tw, th = blf.dimensions(fid, line)
    pad = int(out_w) + 4
    desc = int(px * 0.3) + pad
    tw_i, th_i = int(tw) + pad * 2 + 2, int(px * 1.3) + pad * 2
    ib = imbuf.new((tw_i, th_i))
    with blf.bind_imbuf(fid, ib):
        blf.size(fid, px)
        if out_w >= 1 and out_c[3] > 0:
            blf.color(fid, *out_c)
            r = int(round(out_w))
            for dx in range(-r, r + 1):
                for dy in range(-r, r + 1):
                    if dx * dx + dy * dy <= r * r + r:
                        blf.position(fid, pad + dx, desc + dy, 0)
                        blf.draw_buffer(fid, line)
        blf.color(fid, *color)
        blf.position(fid, pad, desc, 0)
        blf.draw_buffer(fid, line)
    with ib.with_buffer() as b:
        a = np.array(b, dtype=np.float32)[::-1] / 255.0
    return a, th_i - desc, pad, tw


def draw_text(img, n, k, alpha):
    h, w = img.shape[:2]
    r = n["rect"]
    px = n["font"] * k * 0.98
    fid = font(n.get("serif", False))
    blf.size(fid, px)
    text = n["text"]
    lines = text.split("\n")
    longest = max(blf.dimensions(fid, s)[0] for s in lines) or 1.0
    squeeze = (n["text_w"] * k) / longest if n["text_w"] > 0 else 1.0
    line_h = (n.get("line_h") or n["text_h"] / max(1, len(lines))) * k
    total_h = line_h * len(lines)
    y = r[1] * k
    va = n.get("valign", 0)
    if va == 1:
        y += (r[3] * k - total_h) / 2
    elif va == 2:
        y += r[3] * k - total_h
    col = list(n["color"])
    col[3] *= alpha
    out_w = n.get("outline", 0) * k * 0.5
    out_c = list(n.get("outline_color", [0, 0, 0, 0.85]))
    out_c[3] *= alpha
    for i, line in enumerate(lines):
        if not line:
            continue
        tile, base, pad, tw = text_tile(fid, line, px, col, out_w, out_c)
        if abs(squeeze - 1.0) > 0.02:
            nw = max(1, int(round(tile.shape[1] * squeeze)))
            idx = np.clip((np.arange(nw) / squeeze).astype(int), 0, tile.shape[1] - 1)
            tile = tile[:, idx]
        line_w = tw * squeeze
        x = r[0] * k
        ha = n.get("halign", 0)
        if ha == 1:
            x += (r[2] * k - line_w) / 2
        elif ha == 2:
            x += r[2] * k - line_w
        # baseline at about 0.8 of the line's height
        by = y + i * line_h + (line_h + px * 0.7) / 2
        tx, ty = int(round(x - pad * squeeze)), int(round(by - base))
        th, tw_ = tile.shape[:2]
        sx0, sy0 = max(0, -tx), max(0, -ty)
        dx0, dy0 = max(0, tx), max(0, ty)
        dx1, dy1 = min(w, tx + tw_), min(h, ty + th)
        if dx1 <= dx0 or dy1 <= dy0:
            continue
        t = tile[sy0:sy0 + dy1 - dy0, sx0:sx0 + dx1 - dx0]
        a = t[..., 3:4]
        img[dy0:dy1, dx0:dx1, :3] = img[dy0:dy1, dx0:dx1, :3] * (1 - a) + t[..., :3] * a


def backdrop(w, h, views, k):
    img = np.zeros((h, w, 4), np.float32)
    img[...] = (8 / 255, 13 / 255, 24 / 255, 1.0)
    for v in views:
        x, y, cw, ch = [c * k for c in v["rect"]]
        clip = np.zeros((h, w))
        clip[max(0, int(y)):min(h, int(y + ch)), max(0, int(x)):min(w, int(x + cw))] = 1.0
        over(img, clip, (10 / 255, 16 / 255, 30 / 255, 1.0))
        for s in v["shapes"]:
            if "poly" in s:
                pts = [(p[0] * k, p[1] * k) for p in s["poly"]]
                if s["fill"][3] > 0:
                    over(img, poly_mask(h, w, pts) * clip, s["fill"])
                if s["edge"][3] > 0:
                    for i in range(len(pts)):
                        over(img, line_mask(h, w, pts[i], pts[(i + 1) % len(pts)], max(1.0, k)) * clip, s["edge"])
            else:
                x0, y0, x1, y1 = [c * k for c in s["seg"]]
                over(img, line_mask(h, w, (x0, y0), (x1, y1), max(1.0, s["width"] * k)) * clip, s["color"])
    return img


def render(path):
    data = json.load(open(path, encoding="utf-8"))
    w, h = data["window"]
    k = w / data["canvas"][0]
    img = backdrop(w, h, data.get("views", []), k)
    for n in data["nodes"]:
        alpha = n.get("alpha", 1.0)
        if alpha < 0.02 or n.get("view"):
            continue
        for s in n.get("shapes", []):
            if "rect" in s:
                x, y, rw, rh = [v * k for v in s["rect"]]
                if s.get("outline", 0) > 0:
                    t = max(1.0, s["outline"] * k)
                    m = rrect_mask(h, w, x, y, x + rw, y + rh, 0) - rrect_mask(h, w, x + t, y + t, x + rw - t, y + rh - t, 0)
                    over(img, np.clip(m, 0, 1), s["color"], alpha)
                elif rw >= 1 and rh >= 1:
                    over(img, rrect_mask(h, w, x, y, x + rw, y + rh, 0), s["color"], alpha)
            elif "line" in s:
                x0, y0, x1, y1 = [v * k for v in s["line"]]
                over(img, line_mask(h, w, (x0, y0), (x1, y1), max(2.0, s["width"] * k * 2)), (0, 0, 0, 0.7), alpha)
                over(img, line_mask(h, w, (x0, y0), (x1, y1), max(1.0, s["width"] * k)), s["color"], alpha)
            elif "dot" in s:
                cx, cy = s["dot"][0] * k, s["dot"][1] * k
                rr = s["r"] * k
                over(img, rrect_mask(h, w, cx - rr, cy - rr, cx + rr, cy + rr, rr), s["color"], alpha)
        if n.get("box"):
            draw_box(img, n["rect"], n["box"], k, alpha)
        if n.get("bar"):
            r = n["rect"]
            bar = {"fill": n["bar"]["fill"], "width": 0, "radius": 2}
            draw_box(img, [r[0], r[1], r[2] * n["bar"]["value"], r[3]], bar, k, alpha)
        if n.get("text"):
            draw_text(img, n, k, alpha)
        if n.get("focus"):
            draw_box(img, n["rect"], n["focus"], k, alpha)
    out = os.path.splitext(path)[0] + ".png"
    ib = imbuf.new((w, h))
    with ib.with_buffer(write=True) as b:
        arr = np.asarray(b)
        arr[...] = (np.clip(img[::-1], 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
        arr[..., 3] = 255
    imbuf.write(ib, filepath=out)
    return out, data.get("problems", [])


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    args = [a for a in argv if not a.startswith("--")]
    only = [a[7:].split(",") for a in argv if a.startswith("--only=")]
    if not args:
        print(__doc__)
        return
    files = sorted(glob.glob(os.path.join(args[0], "*.json")))
    if only:
        files = [f for f in files if any(os.path.basename(f).startswith(o + "_") for o in only[0])]
    bad = 0
    for f in files:
        out, problems = render(f)
        bad += len(problems)
        print("%s  %s" % ("LOOK" if problems else "ok  ", out))
    print("ui_shot_blender.py: %d pictures, %d problems noted by ui_shot.gd" % (len(files), bad))


main()
