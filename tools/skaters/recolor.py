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
    # the Druids (#141): the orc's gold trim -> a dark moss (a hard edge: his brown leather sits below 24 degrees, his
    # green skin from 56)
    "gold>moss": {"lo": 24.0, "hi": 56.0, "edge": 6.0, "hue": 78.0, "sat": (0.25, 0.35), "val": 0.62},
    # the elf's white trim -> a pale birch-bark tan: picked by brightness, not hue ("grey": saturation below the first
    # number, value above the second), so his skin, purple tunic and grey-blue trousers stay out
    "white>bark": {"grey": (0.16, 0.58), "hue": 32.0, "sat": (0.30, 0.0), "val": 0.82},
    # the troll in goal (#486, the Greenskins' goalie read as the blue side's): his blue skin a bog green, then his pale
    # blue mane, which is too grey for the first, the colour of old straw ("then": a second rule on the first's result)
    "blue>bog": {"lo": 170.0, "hi": 262.0, "hue": 94.0, "sat": (0.12, 0.42), "val": 0.70, "from": (0.30, 0.42),
                 "then": {"lo": 170.0, "hi": 290.0, "hue": 42.0, "sat": (0.12, 0.75), "val": 0.90, "from": (0.02, 0.05)}},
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
    p = RULES[rule] if isinstance(rule, str) else rule
    h, s, v = rgb_to_hsv(rgb)
    if "grey" in p:      # white or grey cloth, any hue (#141)
        s1, v0 = p["grey"]
        w = np.clip((s1 - s) / 0.06, 0.0, 1.0) * np.clip((v - v0) / 0.08, 0.0, 1.0)
    else:
        band = np.clip(np.minimum(h - p["lo"], p["hi"] - h) / p.get("edge", EDGE), 0.0, 1.0)
        s0, s1 = p.get("from", SAT_FROM)
        w = band * np.clip((s - s0) / (s1 - s0), 0.0, 1.0)
    base, k = p["sat"]
    ns = np.clip(base + s * k, 0.0, 1.0)
    nv = np.clip(v * p["val"], 0.0, 1.0)
    new = hsv_to_rgb(np.full_like(h, p["hue"]), ns, nv)
    out = rgb * (1.0 - w[..., None]) + new * w[..., None]
    if "then" in p:
        out, more = recolor(out, p["then"])
        return out, float((w > 0.5).mean()) + more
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
