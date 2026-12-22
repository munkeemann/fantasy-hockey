"""The fans (#483): the castle's painted crowd and the animated fans in team colours that stand in its front row and
at the glass of every arena, from the characters in assets/characters, into assets/rink/fans/:

    python tools/rink/fan_assets.py [--crowd] [--fans[=orc_m,elf_f]] [--preview=<folder>]

With no step named it does both. Blender runs in the background ($BLENDER). Then --import and the rink check.

--crowd  crowd.png: 16 fans, the Realm's eight and then the Greenskins' eight (the last of each with a hand banner), in
         five poses (sit, stand, arms up, arms up, hands on the head); the five rows in blue, then in orange.
--fans   <kind>.glb: a character made lean by build_patron.py (its clips plus "roar", "slump" and "bang") wearing blue
         and a scarf; orange/<kind>.jpg: the same painted orange.

Team colour is shading on their own clothes, as on the skaters (tools/skaters/team_shade.py's mask and shade): BANDS
says which colours of each character are cloth. --preview writes the two textures of each to look at.
"""
import io, json, os, struct, sys, tempfile

from PIL import Image, ImageChops, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.dont_write_bytecode = True
sys.path[:0] = [HERE, os.path.join(ROOT, "tools", "skaters")]
import crowd_sheet   # noqa: E402
import team_shade    # noqa: E402

OUT = os.path.join(ROOT, "assets", "rink", "fans")
CHARS = os.path.join(ROOT, "assets", "characters")
TEAMS = [(0.16, 0.42, 0.85), (1.0, 0.56, 0.08)]     # the teams' colours; orange yellower than on the ice, for the stands' blue shade turns it red
LIFT = [0.06, 0.36]
# kind -> (character, its cloth: hue from, to, saturation from, value from, to; as team_shade.UNIFORM's bands, hue edge)
KINDS = {
    "human_m": ("body_human_m", [(340, 10, 0.45, 0.12, 1.0)], 4.0),
    "human_f": ("body_human_f", [(160, 200, 0.25, 0.08, 1.0)], 8.0),
    "guard": ("npc_guard", [(345, 10, 0.60, 0.25, 1.0)], 4.0),
    "dwarf_m": ("body_dwarf_m", [(335, 8, 0.40, 0.10, 0.80)], 4.0),
    "dwarf_f": ("body_dwarf_f", [(195, 235, 0.35, 0.10, 1.0)], 8.0),
    "elf_f": ("body_elf_f", [(80, 150, 0.30, 0.08, 1.0)], 8.0),
    "villager_f": ("npc_villager_f", [(80, 150, 0.30, 0.08, 1.0)], 8.0),
    "elf_m": ("body_elf_m", [(240, 290, 0.30, 0.10, 1.0)], 8.0),
    "orc_m": ("body_orc_m", [(190, 235, 0.20, 0.15, 1.0)], 8.0),
    "orc_f": ("body_orc_f", [(18, 36, 0.45, 0.42, 1.0)], 4.0),
    "goblin_m": ("body_goblin_m", [(215, 260, 0.20, 0.06, 1.0)], 8.0),
    "goblin_f": ("body_goblin_f", [(250, 300, 0.20, 0.08, 1.0)], 8.0),
    "mon_goblin": ("mon_goblin", [(15, 40, 0.40, 0.25, 0.75)], 4.0),
    "mon_orc": ("mon_orc", [(8, 34, 0.30, 0.10, 0.70)], 5.0),
    "shaman": ("mon_goblin_shaman", [(250, 340, 0.15, 0.08, 1.0), (8, 34, 0.35, 0.15, 0.80)], 5.0),
}
POSES = ["sit", "stand", "up", "up2", "slump"]
CROWD = ["human_m", "human_f", "guard", "dwarf_m", "dwarf_f", "elf_f", "villager_f", "human_f:banner",
         "orc_m", "orc_f", "goblin_m", "goblin_f", "mon_goblin", "mon_orc", "shaman", "orc_m:banner"]
SIZE = (1.5, 3.0)       # a cell, metres (crowd_life.gd CASTLE_CELL)
BASE = 0.5              # a standing fan's feet above its bottom: a seated one's legs hang down a step (RinkView.ROW_RISE)
FANS = ["human_m", "human_f", "guard", "dwarf_m", "elf_f", "elf_m", "orc_m", "orc_f", "goblin_m", "goblin_f"]
CLIPS = "idle,idle_b,talk,wave"


def texture(ch):
    b = open(os.path.join(CHARS, ch + "_anims.glb"), "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    bv = j["bufferViews"][j["images"][0]["bufferView"]]
    start = 20 + n + 8 + bv.get("byteOffset", 0)
    return Image.open(io.BytesIO(b[start:start + bv["byteLength"]])).convert("RGB").resize((512, 512), Image.LANCZOS)


def patch(score):
    """The middle (u, v; v up) of the best even patch of a 0..255 picture."""
    s = score.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.BoxBlur(3))
    data = s.tobytes()
    k = max(range(len(data)), key=data.__getitem__)
    x, y = k % s.size[0], k // s.size[0]
    return [(x + 0.5) / s.size[0], 1.0 - (y + 0.5) / s.size[1]]


def dress(kind, folder):
    """The kind's blue and orange textures in `folder`, and where the scarf finds the team's cloth and something pale."""
    ch, bands, edge = KINDS[kind]
    im = texture(ch)
    m = team_shade.mask(im, {"bands": bands, "strength": 0.92, "edge": edge})
    paths = []
    for t in (0, 1):
        p = os.path.join(folder, "%s_%s.jpg" % (kind, ("blue", "orange")[t]))
        team_shade.shade(im, m, TEAMS[t], LIFT[t]).save(p, quality=88)
        paths.append(p)
    h, s, v = im.convert("HSV").split()
    cloth = ImageChops.multiply(m, v.point(lambda x: min(255, 90 + x)))
    pale = ImageChops.multiply(v, s.point(lambda x: max(0, 255 - 2 * x)))
    green = h.point(lambda x: 0 if 45 <= x <= 120 else 255)          # (never an orc's own skin)
    pale = ImageChops.multiply(pale, green)
    share = sum(i * c for i, c in enumerate(m.histogram())) / (255.0 * 512 * 512)
    print("DRESS %-10s cloth %.0f%% of the texture" % (kind, share * 100.0))
    return paths, patch(cloth) + patch(pale)


def lin(c):
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def main():
    steps = [a for a in sys.argv[1:] if not a.startswith("--preview=")]
    shown = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--preview=")), "")
    os.makedirs(os.path.join(OUT, "orange"), exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="fans_") as tmp:
        folder = shown or tmp
        os.makedirs(folder, exist_ok=True)
        worn = {k: dress(k, folder) for k in KINDS}
        if not steps or "--crowd" in steps:
            blocks = []
            for t in (0, 1):
                block = []
                for c in CROWD:
                    k, _, held = c.partition(":")
                    cell = {"glb": os.path.join(CHARS, KINDS[k][0] + "_anims.glb"), "tex": worn[k][0][t], "scarf": worn[k][1],
                            "poses": POSES}
                    if held:
                        cell["banner"] = lin(TEAMS[t])
                    block.append(cell)
                blocks.append(block)
            crowd_sheet.make(os.path.join(OUT, "crowd.png"), blocks, SIZE, BASE)
        for a in steps or ["--fans"]:
            if not a.startswith("--fans"):
                continue
            for k in a.split("=", 1)[1].split(",") if "=" in a else FANS:
                lines = crowd_sheet.blender([os.path.join(HERE, "build_patron.py"), "--",
                                             os.path.join(CHARS, KINDS[k][0] + "_anims.glb"), os.path.join(OUT, k + ".glb"),
                                             "--tris=2400", "--keep=" + CLIPS, "--fan=" + worn[k][0][0],
                                             "--scarf=" + ",".join("%.4f" % x for x in worn[k][1])], k)
                Image.open(worn[k][0][1]).save(os.path.join(OUT, "orange", k + ".jpg"), quality=86)
                print("\n".join(lines))


if __name__ == "__main__":
    main()
