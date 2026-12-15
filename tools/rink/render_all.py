"""Renders the rink's pictures headless: exports the scene with tools/rink/rink_shot.gd (Godot, no window) and renders
every camera in one background Blender session (tools/rink/render_shot.py), both at below-normal priority so a game
running on the same PC keeps its frames. Pictures go to docs/rink/<camera>.jpg (docs/rink has a .gdignore, so Godot
neither imports nor exports them).

    python tools/rink/render_all.py [--cams=broadcast,skater] [--out=docs/rink] [--small] [--arena=tavern|elven]

--small renders at half size (quicker looks while iterating). --arena=tavern renders the tavern (#51) to
docs/rink/tavern_<camera>.png (its own cameras by default: TAVERN_CAMS); --arena=elven the elven galleries (#203) to
docs/rink/elven_<camera>.png (ELVEN_CAMS).
"""
import os, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
# Godot (console build): $GODOT, else where it is on the first dev PC
GODOT = os.environ.get("GODOT") or os.path.expanduser("~/OneDrive/Documents/Godot/Godot_v4.7.1-stable_win64_console.exe")
BLENDER = os.environ.get("BLENDER", r"E:/Blender/blender-5.2.2-windows-x64/blender.exe")
CAMS = ["broadcast", "behind", "skater", "skater_back", "net", "puck", "corner", "top", "circle"]
TAVERN_CAMS = ["game_broadcast", "hall", "floor", "skater"]
ELVEN_CAMS = ["game_broadcast", "skater", "skater_back", "elven_end", "elven_above", "elven_falls", "elven_avenue"]
LOW = 0x00004000 if os.name == "nt" else 0       # BELOW_NORMAL_PRIORITY_CLASS


def run(cmd):
    print(">", " ".join(cmd[:4]), "...")
    # (a timeout: a script that fails to parse makes Godot hang instead of exiting)
    r = subprocess.run(cmd, cwd=ROOT, creationflags=LOW, capture_output=True, text=True, encoding="utf-8", errors="replace",
                       timeout=900)
    tail = "\n".join((r.stdout + r.stderr).splitlines()[-12:])
    if r.returncode != 0:
        print(tail)
        sys.exit("failed: %s" % cmd[0])
    return r.stdout


def main():
    cams = None
    out = os.path.join(ROOT, "docs", "rink")
    small = False
    arena = "castle"
    for a in sys.argv[1:]:
        if a.startswith("--arena="):
            arena = a[8:]
        elif a.startswith("--cams="):
            cams = a[7:].split(",")
        elif a.startswith("--out="):
            out = os.path.abspath(a[6:])
        elif a == "--small":
            small = True
    if cams is None:
        cams = TAVERN_CAMS if arena == "tavern" else (ELVEN_CAMS if arena == "elven" else CAMS)
    os.makedirs(out, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="rink_shot_")
    run([GODOT, "--headless", "--path", ROOT, "--script", "res://tools/rink/rink_shot.gd", "--", tmp, "--cams=" + ",".join(cams),
         "--arena=" + arena])
    args = [BLENDER, "-b", "--factory-startup", "--python", os.path.join(HERE, "render_shot.py"), "--", os.path.join(tmp, "rink.glb")]
    for c in cams:
        args += [os.path.join(tmp, c + ".json"), os.path.join(tmp, c + ".png")]
    env_small = dict(os.environ, RINK_SMALL="1") if small else None
    r = subprocess.run(args, cwd=ROOT, creationflags=LOW, capture_output=True, text=True, encoding="utf-8", errors="replace", env=env_small)
    for line in (r.stdout + r.stderr).splitlines():
        if line.startswith("RENDERED") or "Error" in line or "Traceback" in line:
            print(line)
    if r.returncode != 0:
        print("\n".join((r.stdout + r.stderr).splitlines()[-15:]))
        sys.exit("blender failed")
    from PIL import Image
    for c in cams:
        im = Image.open(os.path.join(tmp, c + ".png")).convert("RGB")
        if arena in ("tavern", "elven"):
            dst = os.path.join(out, arena + "_" + c.replace("elven_", "") + ".png")
            im.save(dst, optimize=True)
        else:
            dst = os.path.join(out, c + ".jpg")
            im.save(dst, quality=90, optimize=True)
        print("wrote", dst)
    shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
