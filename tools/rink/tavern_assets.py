"""Everything the Rowdy Alehouse arena (#51, scripts/view/tavern_view.gd) loads, into assets/rink/tavern/:

    python tools/rink/tavern_assets.py [--props] [--patrons[=maid,bard,...]] [--crowd] [--sr=<spoken-realms folder>]

With no step named it does all three. Blender runs in the background at below-normal priority ($BLENDER, else on the
PATH, else the first dev PC's); the Spoken Realms folder comes from --sr, $SPOKEN_REALMS, or beside this repo.

--props    the Spoken Realms props (tables, benches, bar counters, barrels, kegs, crates, fireplace ...) and the five
           Meshy props bought for this arena (assets/rink/tavern/src, kept as Meshy made them; Godot ignores that
           folder), copied into props/ with their textures made smaller (they are seen from 5 m and more), and
           the ones placed many times decimated to the triangle count given (tools/rink/slim_prop.py).
--patrons  the patrons in PATRONS below: Spoken Realms characters (assets/characters) made lean by
           tools/rink/build_patron.py (about 3000 triangles, a 512 px texture, the clips in CLIPS), into patrons/.
           The maids carry a tray of tankards (their clip "tray"), the bard a lute ("lute").
--crowd    crowd.png: the patrons drawn flat (tools/rink/render_crowd.py), two frames each, for the crowds behind the
           animated ones (each sprite flips between its frames in the game).
"""
import os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
from copy_props import read_glb, write_glb, shrink   # noqa: E402

BLENDER = os.environ.get("BLENDER") or shutil.which("blender") or r"E:/Blender/blender-5.2.2-windows-x64/blender.exe"
OUT = os.path.join(ROOT, "assets", "rink", "tavern")
MESHY = os.path.join(OUT, "src")
CHARS = os.path.join(ROOT, "assets", "characters")
LOW = 0x00004000 if os.name == "nt" else 0       # BELOW_NORMAL_PRIORITY_CLASS

# name in props/ -> (file under the Spoken Realms assets folder, or "meshy:<file in src/>", texture size,
#                    triangles to decimate to or 0 to keep them all)
PROPS = {
    "bar_counter": ("meshy/prop_bar_counter.glb", 512, 0),
    "barrels": ("meshy/prop_barrels.glb", 512, 0),
    "keg": ("meshy/prop_keg.glb", 512, 0),
    "crates": ("meshy/prop_crates.glb", 512, 1200),
    "long_table": ("meshy/prop_long_table.glb", 512, 1500),
    "table": ("meshy/prop_table.glb", 512, 1500),
    "bench": ("meshy/prop_bench.glb", 256, 700),
    "chair": ("meshy/prop_chair.glb", 256, 800),
    "fireplace": ("meshy/prop_fireplace.glb", 512, 0),
    "mug": ("diorama/mug.glb", 0, 0),
    "lantern": ("meshy:lantern_meshy.glb", 512, 1000),           # Meshy, #51: hung on chains from the beams
    "barrel_rack": ("meshy:barrel_rack_meshy.glb", 1024, 2500),  # Meshy, #51: stacked high against the walls
    "sconce": ("meshy:sconce_meshy.glb", 512, 1000),             # Meshy, #51: torches on the posts and walls
}
# patron -> (character in assets/characters, extra build_patron.py arguments)
PATRONS = {
    "human_m": ("body_human_m", []), "human_f": ("body_human_f", []), "dwarf_m": ("body_dwarf_m", []),
    "dwarf_f": ("body_dwarf_f", []), "elf_m": ("body_elf_m", []), "elf_f": ("body_elf_f", []),
    "orc_m": ("body_orc_m", []), "orc_f": ("body_orc_f", []), "goblin_m": ("body_goblin_m", []),
    "halfling_f": ("body_halfling_f", []), "gnome_m": ("body_gnome_m", []), "tiefling_f": ("body_tiefling_f", []),
    "tiefling_m": ("body_tiefling_m", []), "dragonborn": ("body_dragonborn", []), "villager_m": ("npc_villager_m", []),
    "bandit": ("npc_bandit", []), "guard": ("npc_guard", []), "cleric": ("hero_cleric", []),
    "innkeeper": ("npc_innkeeper", []),
    "maid": ("npc_villager_f", ["--tray=" + os.path.join(MESHY, "tray_meshy.glb")]),
    "maid_b": ("body_halfling_f", ["--tray=" + os.path.join(MESHY, "tray_meshy.glb")]),
    "bard": ("npc_merchant", ["--lute=" + os.path.join(MESHY, "lute_meshy.glb")]),   # patchwork coat, feathered hat
}
CLIPS = "idle,idle_b,cheer,drink,talk,wave,sit,interact"
# the crowd sprites: these patrons, in this order (tavern_view.gd's CROWD_CELLS counts them)
CROWD = ["human_m", "dwarf_m", "elf_f", "orc_m", "goblin_m", "human_f", "dwarf_f", "tiefling_m", "villager_m",
         "orc_f", "halfling_f", "elf_m", "bandit", "dragonborn", "gnome_m", "tiefling_f"]


def spoken_realms():
    for a in sys.argv[1:]:
        if a.startswith("--sr="):
            return a[5:]
    if os.environ.get("SPOKEN_REALMS"):
        return os.environ["SPOKEN_REALMS"]
    for p in (os.path.join(ROOT, "..", "spoken-realms"), os.path.join(ROOT, "..", "..", "spoken-realms")):
        if os.path.isdir(p):
            return os.path.normpath(p)
    sys.exit("Spoken Realms not found: pass --sr=<folder> or set SPOKEN_REALMS")


def props():
    sr = None
    os.makedirs(os.path.join(OUT, "props"), exist_ok=True)
    slim = []
    for name, (src, size, tris) in PROPS.items():
        if src.startswith("meshy:"):
            path = os.path.join(MESHY, src[6:])
        else:
            sr = sr or spoken_realms()
            path = os.path.join(sr, "assets", src)
        doc, binc = read_glb(path)
        if size > 0:
            doc, binc = shrink(doc, binc, size)
        dst = os.path.join(OUT, "props", name + ".glb")
        write_glb(dst, doc, binc)
        print("%-12s %6d KB  <- %s" % (name, os.path.getsize(dst) // 1024, src))
        if tris > 0:
            slim.append((dst, tris))
    with ThreadPoolExecutor(3) as pool:
        jobs = [pool.submit(blender, [os.path.join(HERE, "slim_prop.py"), "--", d, d, str(t)], os.path.basename(d))
                for d, t in slim]
        for j in jobs:
            tag, code, lines = j.result()
            print("\n".join(lines) if lines else "%s: no output (exit %d)" % (tag, code))
            if code != 0:
                sys.exit("slimming %s failed" % tag)


def blender(args, tag):
    r = subprocess.run([BLENDER, "-b", "--factory-startup", "--python"] + args, cwd=ROOT, creationflags=LOW,
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    lines = (r.stdout + r.stderr).splitlines()
    keep = [l for l in lines if l.startswith(("PATRON", "CROWD", "SLIM")) or "Error" in l or "Traceback" in l]
    if r.returncode != 0:
        keep += lines[-12:]
    return tag, r.returncode, keep


def patrons(names):
    os.makedirs(os.path.join(OUT, "patrons"), exist_ok=True)

    def one(n):
        ch, extra = PATRONS[n]
        return blender([os.path.join(HERE, "build_patron.py"), "--", os.path.join(CHARS, ch + "_anims.glb"),
                        os.path.join(OUT, "patrons", n + ".glb"), "--keep=" + CLIPS] + extra, n)

    with ThreadPoolExecutor(3) as pool:
        for tag, code, lines in pool.map(one, names):
            print("\n".join(lines) if lines else "%s: no output (exit %d)" % (tag, code))
            if code != 0:
                sys.exit("patron %s failed" % tag)


def crowd():
    import tempfile
    from PIL import Image
    tmp = tempfile.mkdtemp(prefix="tavern_crowd_")
    args = [os.path.join(HERE, "render_crowd.py"), "--", tmp] + [os.path.join(OUT, "patrons", n + ".glb") for n in CROWD]
    tag, code, lines = blender(args, "crowd")
    print("\n".join(lines))
    if code != 0:
        sys.exit("crowd render failed")
    cw, ch = 128, 256
    sheet = Image.new("RGBA", (cw * len(CROWD), ch * 2), (0, 0, 0, 0))
    for i, n in enumerate(CROWD):
        for f in range(2):
            cell = Image.open(os.path.join(tmp, "%s_%d.png" % (n, f))).convert("RGBA").resize((cw, ch), Image.LANCZOS)
            sheet.paste(cell, (i * cw, f * ch))
    # the clear pixels take a dark warm brown (the crowd's average), so mipmaps fringe the sprites with that, not black
    a = sheet.getchannel("A")
    rgb = Image.composite(sheet.convert("RGB"), Image.new("RGB", sheet.size, (70, 50, 38)), a.point(lambda v: 255 if v > 0 else 0))
    out = Image.merge("RGBA", (*rgb.split(), a))
    out.save(os.path.join(OUT, "crowd.png"), optimize=True)
    shutil.rmtree(tmp, ignore_errors=True)
    print("crowd.png %d x %d, %d patrons x 2 frames" % (out.size[0], out.size[1], len(CROWD)))


def main():
    steps = [a for a in sys.argv[1:] if not a.startswith("--sr=")]
    every = not steps
    if every or "--props" in steps:
        props()
    for a in steps + (["--patrons"] if every else []):
        if a.startswith("--patrons"):
            names = a.split("=", 1)[1].split(",") if "=" in a else list(PATRONS)
            patrons(names)
    if every or "--crowd" in steps:
        crowd()


if __name__ == "__main__":
    main()
