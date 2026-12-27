"""Team colour as shading on each skater's uniform (#50, the owner: "if anything, color should be shading on the
uniforms, not blobs"). For every built skater it takes the character's own painted texture out of
assets/skaters/<look>.glb, finds its uniform (the cloth: tunic, tabard, cloak, kilt, sash; never skin, hair, steel or
the face) by colour, and writes one texture per team colour with that cloth shaded toward it:

    assets/skaters/<look>_team0.jpg    the blue side's (scripts/view/rink_view.gd TEAM_COLORS[0])
    assets/skaters/<look>_team1.jpg    the orange side's (TEAM_COLORS[1])

Shading, not paint: each uniform pixel keeps its own brightness (the painted light and dark; dark cloth as a whole brightened,
LIT) and takes the team's hue, its saturation pulled toward the team's. skater_view.gd puts the side's texture on the body (team colour belongs to
the side, not the faction: swap factions puts the Realm in orange). Pillow only.

    python tools/skaters/team_shade.py [looks...]          all looks when none given
    python tools/skaters/team_shade.py --preview=<dir>     also writes <dir>/<look>_mask.png and a side-by-side sheet

Run it after tools/skaters/build_all.py (which calls it at the end). The cloth is picked per look in UNIFORM below:
hue bands (degrees) with saturation and value ranges, and a strength; look at the preview masks and a render after
changing one.
"""
import colorsys, glob, io, json, math, os, shutil, struct, subprocess, sys, tempfile

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skater_files import LOW_DIR, skater_file      # noqa: E402

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
# Blender (only for a look with an "islands" rule): $BLENDER, else on the PATH, else where it is on the first dev PC
BLENDER = os.environ.get("BLENDER") or shutil.which("blender") or r"E:\Blender\blender-5.2.2-windows-x64\blender.exe"
TEAMS = [(0.2, 0.55, 1.0), (1.0, 0.45, 0.1)]     # keep equal to rink_view.gd TEAM_COLORS
LIFT = [0.10, 0.26]  # per team: dark cloth brightened this far toward white, so orange reads orange, not brown
SAT_PULL = 0.65      # how far uniform pixels' saturation moves toward the team colour's
# Dark cloth is brightened until its middle brightness is this (per team), its light and dark kept in proportion (#486: from
# behind, at the player camera's distance, the dark cloaks read black in blue and brown in orange), by an exponent no lower
# than LIT_LEAST: black cloth stays a dark cloth of the team's colour. A rule's "lit": False leaves a look as painted.
LIT = [0.54, 0.76]
LIT_LEAST = 0.36
SAT_LIT = 0.85       # ... and SAT_PULL for cloth brightened that way

# look -> its uniform: colour bands (hue from, hue to, saturation from, value from, value to[, saturation to[, weight]];
# hues wrap, 335..8),
# how far those pixels go toward the team's shade, and how soft the hue edge is (degrees; narrow where skin is near).
# "islands" adds whole pieces of the model (UV islands, tools/skaters/uv_islands.py) whose average colour falls in a
# hue range above a saturation, at their own strength: for cloth the same colour as the skin around it. "keep" (ticket
# 164) leaves alone the islands whose middle, in the built model's rest pose (Blender's axes: -y forward, z up, metres),
# is within r of a point: a part painted the uniform's colour (the Greenskins penguin's orange beak).
UNIFORM = {
    # the barbarian's maroon kilt and loin straps (his tan skin sits just past 15 degrees: hard edge), and his fur
    # cape: the same hue as his skin pixel by pixel, but every fur island averages a yellower, deeper brown (hue
    # 26-30, saturation 0.49-0.63) than every skin island (hue 23-25, saturation 0.40-0.45); dyed lighter
    "realm_heavy": {"bands": [(338, 6, 0.35, 0.04, 0.42)], "strength": 1.0, "edge": 5.0,
                    "islands": {"hue": (25.5, 38.0), "sat": 0.47, "strength": 0.8}},   # (0.6 till #486)
    # the fighter's blue tabard, sleeves and greaves (his steel is a greyer blue: saturation keeps it out)
    "realm_medium": {"bands": [(190, 240, 0.32, 0.06, 1.0)], "strength": 0.85, "edge": 10.0},
    # the rogue's cloak and hood (recoloured blue by recolor.py)
    "realm_light": {"bands": [(192, 245, 0.30, 0.05, 1.0)], "strength": 0.85, "edge": 10.0},
    # the dark knight's purple plate and trim, and half as much the slate of the plates between (#486; all of him at 0.6 before,
    # which read black, or brown)
    "realm_goalie": {"bands": [(256, 292, 0.22, 0.04, 1.0), (222, 256, 0.22, 0.04, 1.0, 1.0, 0.5)], "strength": 0.95, "edge": 6.0},
    # the warlord wears steel, not cloth: his plate enamelled in the team colour, lightly (green skin left alone)
    # (0.5 till #486: brown from behind)
    "greenskins_heavy": {"bands": [(190, 260, 0.04, 0.10, 0.75)], "strength": 0.75, "edge": 10.0},
    # the orc's dark purple vest and sash
    "greenskins_medium": {"bands": [(285, 345, 0.15, 0.04, 0.55), (350, 22, 0.35, 0.04, 0.45)], "strength": 0.85,
                          "edge": 6.0},   # and his red-brown trousers and straps (his skin is green: no clash)
    # the goblin's undyed shirt and wraps (his yellow-green skin starts near 55 degrees: hard edge)
    # (#486: and his brown leathers less: the jerkin is all of his back)
    "greenskins_light": {"bands": [(22, 44, 0.12, 0.45, 0.95), (4, 26, 0.35, 0.16, 0.50, 1.0, 0.75)], "strength": 0.85, "edge": 5.0},
    # the troll's leather loincloth and straps and the furs on his shoulders and hips (#486: his skin a bog green and his mane
    # straw since then, recolor.py: left alone)
    "greenskins_goalie": {"bands": [(338, 34, 0.14, 0.10, 0.72)], "strength": 0.9, "edge": 3.0},
    # the Ranger (#115): the elf's hooded cloak and leathers (recoloured blue by recolor.py; her brown leather left)
    "realm_ranger": {"bands": [(192, 245, 0.30, 0.05, 1.0)], "strength": 0.85, "edge": 10.0},
    # the orc huntress's leather jerkin, and the cloak and hood the build cuts from the same painted leather (her
    # boots and belts are the same hue, darker: value keeps them out)
    "greenskins_ranger": {"bands": [(14, 40, 0.35, 0.40, 0.85)], "strength": 0.85, "edge": 6.0},
    # the Sorcerers (#126): the gnome sorceress's blue hooded robe, and the goblin's purple tunic (her yellow trims,
    # skin and red hair left)
    "realm_sorcerer": {"bands": [(195, 245, 0.30, 0.06, 1.0)], "strength": 0.85, "edge": 10.0},
    "greenskins_sorcerer": {"bands": [(250, 300, 0.20, 0.08, 1.0)], "strength": 0.85, "edge": 10.0},
    # the Paladin (#123): the knight's blue tabard and cloth, as the fighter's; and his white plate, any hue but nearly
    # grey (a band's sixth number caps the saturation, so the gold trim and the face stay out), a third as strongly
    # (its seventh) so it reads white steel touched with the team colour
    "realm_paladin": {"bands": [(195, 240, 0.35, 0.08, 1.0), (0, 360, 0.0, 0.45, 1.0, 0.18, 0.35)], "strength": 0.85,
                      "edge": 10.0},
    # the orc berserker's blackened plate (a purple-grey; his green skin and bone spikes left alone), enamelled lightly
    # as the warlord's is, and his dark red-brown leather kilt and straps
    "greenskins_paladin": {"bands": [(215, 295, 0.05, 0.12, 0.80), (352, 28, 0.25, 0.10, 0.50)], "strength": 0.78,   # (0.55 till #486)
                           "edge": 8.0},
    # the Druid (#141): the elf's purple tunic and sleeves (his dark grey-blue trousers have too little saturation, and
    # his skin, white trim and the brown leather cloak are other hues: left alone)
    # ... and since #486 his cloak dyed too (all of him there is from behind), darker than the tunic
    "realm_druid": {"bands": [(235, 290, 0.35, 0.10, 1.0), (350, 22, 0.25, 0.08, 0.44, 1.0, 0.95)], "strength": 0.85, "edge": 10.0},
    # the frog's woven orange poncho, hood and collar (#468; his olive skin and lily pad start past 45 degrees, his gourds and
    # reed belt are yellower, his boots darker: left alone)
    # (#486: its redder, darker weave and torn edges too: on the blue side half of him stayed orange)
    "greenskins_druid": {"lit": False, "bands": [(6, 31, 0.55, 0.30, 1.0)], "strength": 0.85, "edge": 5.0},
    # the Rogue (#174): the halfling's blue cloak and the blue trim of his jerkin (his brown leathers, cap and skin left)
    "realm_rogue": {"bands": [(195, 245, 0.30, 0.06, 1.0)], "strength": 0.85, "edge": 10.0},
    # the goblin cutpurse's patched orange tunic (his green skin starts past 60 degrees, his brown boots are darker)
    "greenskins_rogue": {"bands": [(12, 42, 0.45, 0.30, 1.0)], "strength": 0.85, "edge": 6.0},
    # #361, the goblin lass: her ragged rust skirt (hue 10-17, saturation 0.55-0.75; her brown corset, belts and boots are
    # greyer and darker, her tan pouch a yellower brown, her skin green: left alone)
    "greenskins_rogue_lass": {"bands": [(2, 19, 0.48, 0.38, 1.0)], "strength": 0.85, "edge": 5.0},
    # the Druid's penguins (ticket 164): the Realm's bright blue scarf and cuffs (his navy feathers are darker and
    # greyer: value and saturation keep them out), the Greenskins' orange tabard and shoulder cloth
    # ... and since #486 the navy of his back, less: from behind there is nothing else, a blue bird on the orange side
    "realm_penguin": {"bands": [(188, 218, 0.45, 0.42, 1.0), (195, 246, 0.14, 0.12, 0.80, 1.0, 0.75)], "strength": 0.85, "edge": 8.0},
    # (his beak is the tabard's orange: "keep" leaves the pieces of the model round it alone)
    "greenskins_penguin": {"bands": [(10, 34, 0.55, 0.35, 1.0)], "strength": 0.85, "edge": 5.0,
                           "keep": {"near": (0.0, -0.44, 1.24), "r": 0.13}},
    # the Cleric (#175): the halfling's blue robe, and the goblin monk's orange robe (their skin, book and trims left)
    "realm_cleric": {"bands": [(195, 245, 0.25, 0.08, 1.0)], "strength": 0.85, "edge": 10.0},
    "greenskins_cleric": {"bands": [(14, 42, 0.40, 0.25, 1.0)], "strength": 0.85, "edge": 8.0},
    # the Monk (#173): the human's blue sash, tabard and trim (his cream gi, tan skin and brown wraps left alone); the
    # orc's orange robe and trousers (his grey-green skin, brown beads and leather wraps left alone)
    # (#486: and the gi itself, whose back shows no blue at all; dyed right through: a weaker wash of orange looked like bare skin)
    "realm_monk": {"bands": [(195, 240, 0.30, 0.08, 1.0), (24, 54, 0.08, 0.40, 1.0, 0.30, 0.95),
                                (31, 56, 0.08, 0.16, 1.0, 0.52, 0.95)], "strength": 0.85, "edge": 5.0},
    "greenskins_monk": {"bands": [(14, 40, 0.55, 0.40, 1.0)], "strength": 0.85, "edge": 6.0},
    # the December classes (#386-#389)
    # the Dragon-Knights: the Realm's blue tabard and cape (his scaled head is the same blue: "keep" leaves it alone);
    # the Greenskins' orange plate and skull tabard (his green scales and brown leather left alone)
    "realm_dragon": {"bands": [(195, 240, 0.35, 0.08, 1.0)], "strength": 0.85, "edge": 10.0,
                     "keep": {"near": (0.0, -0.05, 1.95), "r": 0.24}},
    "greenskins_dragon": {"bands": [(6, 34, 0.45, 0.25, 1.0)], "strength": 0.85, "edge": 6.0},
    # the Bulwarks (#469): the wizard's blue robe, sash and hat (his gold stars, beard and face left alone); the goblin's rust
    # robe and hat (his skin, moss, rope and umber patches are other hues or greyer)
    "realm_bulwark": {"lit": False, "bands": [(195, 245, 0.35, 0.08, 1.0)], "strength": 0.85, "edge": 10.0},
    "greenskins_bulwark": {"lit": False, "bands": [(4, 29, 0.55, 0.22, 1.0)], "strength": 0.85, "edge": 5.0},
    # the Realm's Riftweaver: the blue of her robe, and since #486 its white panels washed with it
    "realm_riftweaver": {"bands": [(195, 240, 0.30, 0.08, 1.0), (195, 250, 0.03, 0.45, 1.0, 0.36, 0.75), (0, 360, 0.0, 0.50, 1.0, 0.20, 0.65)], "strength": 0.85, "edge": 10.0},
    "greenskins_riftweaver": {"bands": [(14, 40, 0.40, 0.25, 1.0)], "strength": 0.85, "edge": 6.0},
    # the Realm's Bard: his blue doublet and cap, and since #486 his white cape (its gold hem left alone)
    "realm_bard": {"bands": [(195, 240, 0.30, 0.08, 1.0), (195, 270, 0.0, 0.50, 1.0, 0.36, 0.90), (0, 360, 0.0, 0.60, 1.0, 0.10, 0.90)], "strength": 0.85, "edge": 10.0},
    "greenskins_bard": {"bands": [(14, 40, 0.50, 0.35, 1.0)], "strength": 0.85, "edge": 6.0},
}
# the low-poly models (<look>_lowpoly, #501, #503): on both sides the uniform is modelled in flat bright blues, and nothing else is blue
LOW = {"lit": False, "bands": [(195, 245, 0.35, 0.05, 1.0)], "strength": 0.95, "edge": 10.0}
for _f in sorted(glob.glob(os.path.join(LOW_DIR, "*_lowpoly.glb"))):
    UNIFORM.setdefault(os.path.basename(_f)[:-4], LOW)
EDGE_SV = 0.06       # saturation and value edges fade over this


def texture(look):
    """The character's painted texture (the GLB's body material's, Material_0)."""
    b = open(skater_file(look), "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    body = 20 + n + 8
    mat = next((m for m in j["materials"] if not m["name"].startswith("fb_")), None)      # (not a goalie's gear, #486)
    tex = mat["pbrMetallicRoughness"].get("baseColorTexture") if mat else None
    img = j["images"][j["textures"][tex["index"]]["source"] if tex else 0]
    bv = j["bufferViews"][img["bufferView"]]
    start = body + bv.get("byteOffset", 0)
    return Image.open(io.BytesIO(b[start:start + bv["byteLength"]])).convert("RGB")


def _ramp(x, lo, hi, edge):
    """1 inside [lo, hi], fading to 0 over `edge` outside it."""
    if x < lo:
        return max(0.0, 1.0 - (lo - x) / edge)
    if x > hi:
        return max(0.0, 1.0 - (x - hi) / edge)
    return 1.0


def _hue_in(h, lo, hi, edge):
    if lo <= hi:
        return max(_ramp(h, lo, hi, edge), _ramp(h + 360.0, lo, hi, edge), _ramp(h - 360.0, lo, hi, edge))
    return max(_ramp(h, lo, 360.0 + edge, edge), _ramp(h, -edge, hi, edge))   # wraps past 0


def _read_islands(look):
    """The look's body islands, read by Blender (tools/skaters/uv_islands.py)."""
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "islands.json")
        subprocess.run([BLENDER, "-b", "--factory-startup", "--python", os.path.join(ROOT, "tools", "skaters",
                        "uv_islands.py"), "--", skater_file(look), out], capture_output=True,
                       creationflags=0x00004000 if os.name == "nt" else 0)
        return json.load(open(out))["islands"]


def _islands(look, im, rule):
    """0..255 over the islands of the look's body whose average colour passes the rule, at the rule's strength."""
    islands = _read_islands(look)
    small = im.resize((256, 256))
    w = im.size[0]
    out = Image.new("L", im.size, 0)
    draw = ImageDraw.Draw(out)
    picked = 0
    for isl in islands:
        m = Image.new("L", (256, 256), 0)
        d = ImageDraw.Draw(m)
        for t in isl["tris"]:
            d.polygon([(u * 256, (1 - v) * 256) for u, v in t], fill=255)
        flat = lambda img: getattr(img, "get_flattened_data", img.getdata)()   # (Pillow 12 renamed it)
        px = [p for p, k in zip(flat(small), flat(m)) if k]
        if not px:
            continue
        r, g, b = (sum(p[c] for p in px) / len(px) / 255.0 for c in range(3))
        h, s, _v = colorsys.rgb_to_hsv(r, g, b)
        if rule["hue"][0] <= h * 360.0 <= rule["hue"][1] and s >= rule["sat"]:
            picked += 1
            for t in isl["tris"]:
                draw.polygon([(u * w, (1 - v) * w) for u, v in t], fill=255)
    print("ISLANDS %s: %d of %d islands" % (look, picked, len(islands)))
    return out.point(lambda x: int(x * rule["strength"]))


def _keep(look, im, rule):
    """255 everywhere but the islands of the look's body whose middle is within rule["r"] of rule["near"] (0 there)."""
    out = Image.new("L", im.size, 255)
    draw = ImageDraw.Draw(out)
    w = im.size[0]
    n = 0
    for isl in _read_islands(look):
        if sum((a - b) ** 2 for a, b in zip(isl["c"], rule["near"])) <= rule["r"] ** 2:
            n += 1
            for t in isl["tris"]:
                draw.polygon([(u * w, (1 - v) * w) for u, v in t], fill=0)
    print("KEEP %s: %d islands left alone" % (look, n))
    return out


def mask(im, rule):
    """0..255 where the uniform is (the bands' union), softened a little."""
    h, s, v = im.convert("HSV").split()
    out = Image.new("L", im.size, 0)
    for band in rule["bands"]:
        lo, hi, s0, v0, v1 = band[:5]
        s1 = band[5] if len(band) > 5 else 1.0      # a saturation cap (#123: white cloth, any hue)
        wt = band[6] if len(band) > 6 else 1.0      # this band shaded less than the rule's strength (#123: white plate)
        mh = h.point([int(255 * _hue_in(i * 360.0 / 256.0, lo, hi, rule["edge"])) for i in range(256)])
        ms = s.point([int(255 * min(1.0, max(0.0, (i / 255.0 - s0) / EDGE_SV + 1.0),
                                    max(0.0, (s1 - i / 255.0) / EDGE_SV + 1.0))) for i in range(256)])
        mv = v.point([int(255 * _ramp(i / 255.0, v0, v1, EDGE_SV)) for i in range(256)])
        mb = ImageChops.multiply(ImageChops.multiply(mh, ms), mv)
        out = ImageChops.lighter(out, mb if wt >= 1.0 else mb.point(lambda x: int(x * wt)))
    # open up speckle (single pixels of the right hue in skin or steel), then soften the edge
    out = out.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(1.2))
    return out.point(lambda x: int(x * rule["strength"]))


def middle(im, m):
    """The middle brightness (0..1) of the pixels under the mask."""
    hist = im.convert("HSV").split()[2].histogram(m.point(lambda x: 255 if x > 100 else 0))
    half, n = sum(hist) / 2.0, 0
    for i, c in enumerate(hist):
        n += c
        if n >= half:
            return max(i, 1) / 255.0
    return 1.0


def shade(im, m, rgb, lift, lit=0.0):
    """The image with masked pixels taking the team's hue at their own brightness (dark ones lifted a little; `lit`: the
    middle one of them brought up to this)."""
    team = Image.new("RGB", (1, 1), tuple(int(c * 255) for c in rgb)).convert("HSV").getpixel((0, 0))
    h, s, v = im.convert("HSV").split()
    mid = middle(im, m) if lit > 0.0 else 1.0
    k, pull = 1.0, SAT_PULL
    if mid + (1.0 - mid) * lift < lit:
        k, pull = max(LIT_LEAST, math.log(lit) / math.log(mid)), SAT_LIT
    h2 = Image.new("L", im.size, team[0])
    s2 = s.point([int(i + (max(i, team[1]) - i) * pull) for i in range(256)])
    v2 = v.point([int(max(i + (255 - i) * lift, 255 * (i / 255.0) ** k) if k < 1.0 else i + (255 - i) * lift) for i in range(256)])
    tinted = Image.merge("HSV", (h2, s2, v2)).convert("RGB")
    return Image.composite(tinted, im, m)


def main(argv):
    preview = ""
    looks = []
    for a in argv:
        if a.startswith("--preview="):
            preview = a.split("=", 1)[1]
        else:
            looks.append(a)
    looks = looks or list(UNIFORM)
    for look in looks:
        if look not in UNIFORM or not os.path.exists(skater_file(look)):
            print("SKIP %s (no rule or no model)" % look)
            continue
        im = texture(look)
        m = mask(im, UNIFORM[look])
        if "islands" in UNIFORM[look]:
            m = ImageChops.lighter(m, _islands(look, im, UNIFORM[look]["islands"]))
        if "keep" in UNIFORM[look]:
            m = ImageChops.multiply(m, _keep(look, im, UNIFORM[look]["keep"]))
        share = sum(i * c for i, c in enumerate(m.histogram())) / (255.0 * im.size[0] * im.size[1])   # (by strength)
        outs = []
        for t, rgb in enumerate(TEAMS):
            out = shade(im, m, rgb, LIFT[t], LIT[t] if UNIFORM[look].get("lit", True) else 0.0)
            out.save(skater_file(look, "_team%d.jpg" % t), quality=90)
            outs.append(out)
        print("TEAMSHADE %s: uniform %.0f%% of the texture" % (look, share * 100.0))
        if preview:
            os.makedirs(preview, exist_ok=True)
            m.save(os.path.join(preview, look + "_mask.png"))
            w = 384
            sheet = Image.new("RGB", (w * 4, w), (0, 0, 0))
            for i, p in enumerate([im, m.convert("RGB")] + outs):
                sheet.paste(p.resize((w, w)), (i * w, 0))
            sheet.save(os.path.join(preview, look + "_shade.jpg"), quality=85)


if __name__ == "__main__":
    main(sys.argv[1:])
