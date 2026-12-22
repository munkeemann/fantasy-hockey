"""Everything the elven arena (#203, scripts/view/elven_view.gd) loads, into assets/rink/elven/:

    python tools/rink/elven_assets.py [--props] [--patrons[=elf_m,ranger,...]] [--crowd]

With no step named it does all three. Blender runs in the background at below-normal priority ($BLENDER, else on the
PATH, else the first dev PC's). Unlike the tavern it needs nothing from Spoken Realms.

--props    the eight Meshy props bought for this arena (assets/rink/elven/src, their textures already cut to 1024 px;
           Godot ignores that folder) copied into props/ with smaller textures, the ones placed many times decimated
           to the triangle count given (tools/rink/slim_prop.py).
--patrons  the elves in PATRONS below (assets/characters) made lean by tools/rink/build_patron.py, each with the
           clip "lantern" (holding the hanging lantern's model out in front, the owner: "120, no hand held lantern"),
           into patrons/.
--crowd    crowd.png: the elves drawn flat (tools/rink/crowd_sheet.py), five poses each, half of them holding their
           lantern, for the crowds behind the animated ones.
"""
import os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
from copy_props import read_glb, write_glb, shrink   # noqa: E402
import crowd_sheet   # noqa: E402

BLENDER = os.environ.get("BLENDER") or shutil.which("blender") or r"E:/Blender/blender-5.2.2-windows-x64/blender.exe"
OUT = os.path.join(ROOT, "assets", "rink", "elven")
MESHY = os.path.join(OUT, "src")
CHARS = os.path.join(ROOT, "assets", "characters")
LOW = 0x00004000 if os.name == "nt" else 0       # BELOW_NORMAL_PRIORITY_CLASS

# name in props/ -> (file in src/, texture size, triangles to decimate to or 0 to keep them all). All Meshy, #203.
PROPS = {
    "gallery_bay": ("gallery_bay_meshy.glb", 1024, 3500),       # the two-tier arcade round the ends, repeated
    "gallery_corner": ("gallery_corner_meshy.glb", 1024, 0),    # a rotunda at each corner
    "balustrade": ("balustrade_meshy.glb", 512, 1200),          # the balconies' and the terraces' rails
    "archway": ("archway_meshy.glb", 1024, 0),                  # over the stream at the opening to the woods
    "footbridge": ("footbridge_meshy.glb", 1024, 0),            # over the stream in the tree avenue
    "hanging_lantern": ("hanging_lantern_meshy.glb", 512, 600),  # in every gallery arch; the spectators hold it too
    "lantern_post": ("lantern_post_meshy.glb", 512, 1200),      # down the avenue
    "great_tree": ("great_tree_meshy.glb", 1024, 3000),         # the avenue and the woods round the arena
}
# patron -> character in assets/characters (the elves of the D&D game; the rogue is a half-elf)
PATRONS = {"elf_m": "body_elf_m", "elf_f": "body_elf_f", "ranger": "hero_ranger", "wizard": "hero_wizard",
           "rogue": "hero_rogue"}
CLIPS = "idle,idle_b,cheer,talk,wave"
# the crowd sprites (elven_view.gd's CROWD_CELLS counts them): each elf plain, then each with a lantern


def props():
    os.makedirs(os.path.join(OUT, "props"), exist_ok=True)
    slim = []
    for name, (src, size, tris) in PROPS.items():
        doc, binc = read_glb(os.path.join(MESHY, src))
        if size > 0:
            doc, binc = shrink(doc, binc, size)
        dst = os.path.join(OUT, "props", name + ".glb")
        write_glb(dst, doc, binc)
        print("%-16s %6d KB  <- %s" % (name, os.path.getsize(dst) // 1024, src))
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
    lantern = os.path.join(OUT, "props", "hanging_lantern.glb")
    if not os.path.exists(lantern):
        sys.exit("run --props first (the patrons hold props/hanging_lantern.glb)")

    def one(n):
        return blender([os.path.join(HERE, "build_patron.py"), "--", os.path.join(CHARS, PATRONS[n] + "_anims.glb"),
                        os.path.join(OUT, "patrons", n + ".glb"), "--keep=" + CLIPS, "--lantern=" + lantern], n)

    with ThreadPoolExecutor(3) as pool:
        for tag, code, lines in pool.map(one, names):
            print("\n".join(lines) if lines else "%s: no output (exit %d)" % (tag, code))
            if code != 0:
                sys.exit("patron %s failed" % tag)


def crowd():
    plain = ["stand", "talk", "up", "up2", "slump"]
    lit = ["lantern", "lantern2", "lantern_up", "lantern_up", "lantern_slump"]
    crowd_sheet.make(os.path.join(OUT, "crowd.png"),
                     [[{"glb": os.path.join(OUT, "patrons", n + ".glb"), "poses": p} for p in (plain, lit) for n in PATRONS]],
                     (1.25, 2.5), fringe=(52, 58, 72))      # (the night's cool grey-blue)


def main():
    steps = sys.argv[1:]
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
