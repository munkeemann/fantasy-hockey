"""Recolours one band of hues in a character's texture, keeping its shading: so the Realm's skaters stop reading as
greenskins (the barbarian's green skin becomes a human tan, the rogue's green cloak the Realm's blue). Used by
build_skater.py inside Blender (--recolor <rule>); runnable alone on an image for a preview:

  blender -b --factory-startup --python tools/skaters/recolor.py -- <in.jpg> <out.jpg> <rule>

Numpy only (Blender's Python has it; the system Python may not).
"""
import sys

import numpy as np

# rule -> hue band (degrees, soft edges), the new hue, saturation = base + old * k, value scaled
RULES = {
    # green skin -> a weathered human tan (the fighter's and rogue's skin are a lighter peach)
    "green>skin": {"lo": 62.0, "hi": 175.0, "hue": 24.0, "sat": (0.34, 0.18), "val": 1.08},
    # green cloth -> the Realm's blue (the fighter's tabard and greaves); teal trims too
    "green>blue": {"lo": 62.0, "hi": 200.0, "hue": 214.0, "sat": (0.12, 1.0), "val": 1.12},
}
EDGE = 14.0            # degrees: the band fades in over this
SAT_FROM = (0.07, 0.17)  # greyish pixels (steel, shadows) are left alone, fading in between these saturations


def rgb_to_hsv(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = np.max(rgb, axis=-1)
    mn = np.min(rgb, axis=-1)
    d = mx - mn
    h = np.zeros_like(mx)
    nz = d > 1e-6
    rm = nz & (mx == r)
    gm = nz & (mx == g) & ~rm
    bm = nz & ~rm & ~gm
    h[rm] = ((g[rm] - b[rm]) / d[rm]) % 6.0
    h[gm] = (b[gm] - r[gm]) / d[gm] + 2.0
    h[bm] = (r[bm] - g[bm]) / d[bm] + 4.0
    h *= 60.0
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0.0)
    return h, s, mx


def hsv_to_rgb(h, s, v):
    c = v * s
    hp = (h / 60.0) % 6.0
    x = c * (1.0 - np.abs(hp % 2.0 - 1.0))
    z = np.zeros_like(h)
    i = np.floor(hp).astype(int)
    r = np.choose(i, [c, x, z, z, x, c], mode="clip")
    g = np.choose(i, [x, c, c, x, z, z], mode="clip")
    b = np.choose(i, [z, z, x, c, c, x], mode="clip")
    m = v - c
    return np.stack([r + m, g + m, b + m], axis=-1)


def recolor(rgb, rule):
    """rgb: float array (..., 3), 0..1, as stored (sRGB). Returns the recoloured array and the share of pixels moved."""
    p = RULES[rule]
    h, s, v = rgb_to_hsv(rgb)
    band = np.clip(np.minimum(h - p["lo"], p["hi"] - h) / EDGE, 0.0, 1.0)
    w = band * np.clip((s - SAT_FROM[0]) / (SAT_FROM[1] - SAT_FROM[0]), 0.0, 1.0)
    base, k = p["sat"]
    ns = np.clip(base + s * k, 0.0, 1.0)
    nv = np.clip(v * p["val"], 0.0, 1.0)
    new = hsv_to_rgb(np.full_like(h, p["hue"]), ns, nv)
    out = rgb * (1.0 - w[..., None]) + new * w[..., None]
    return out, float((w > 0.5).mean())


def recolor_image(img, rule):
    """Recolours a Blender image in place (its pixels as stored: sRGB for a JPEG/PNG). Returns the share moved."""
    n = img.size[0] * img.size[1]
    px = np.empty(n * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    a = px.reshape(-1, 4)
    out, share = recolor(a[:, :3].astype(np.float64), rule)
    a[:, :3] = out.astype(np.float32)
    img.pixels.foreach_set(a.ravel())
    img.update()
    return share


if __name__ == "__main__":
    import bpy
    src, dst, rule = sys.argv[sys.argv.index("--") + 1:][:3]
    im = bpy.data.images.load(src)
    share = recolor_image(im, rule)
    im.filepath_raw = dst
    im.file_format = "JPEG"
    im.save()
    print("RECOLOR %s: %.1f%% of pixels moved -> %s" % (rule, share * 100.0, dst))
