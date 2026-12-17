"""Makes Frostbreak-Setup.exe, the Windows installer (#350), from the game tools/build_win.py exported.

    python tools/installer/build_installer.py [--out=DIR] [--iscc=PATH]

Needs Inno Setup 6.7 (GitHub's Windows machines have it): --iscc, else the ISCC environment variable, else ISCC.exe on
the PATH or in Program Files. Reads <out>/frostbreak/ and <out>/frostbreak-build.json (default: build/ in the repo),
writes <out>/Frostbreak-Setup.exe and adds it to that file as files.installer. What it does: frostbreak.iss beside this.
"""
import json
import os
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from build_win import EXE, INFO, ROOT, arg, privacy_stop, write_info  # noqa: E402

NAME = "Frostbreak-Setup.exe"   # always this: the link people share ends in it


def find_iscc():
    given = arg("iscc", os.environ.get("ISCC", "")) or shutil.which("ISCC")
    if given:
        return given
    for base in ["ProgramFiles(x86)", "ProgramFiles"]:
        p = os.path.join(os.environ.get(base, ""), "Inno Setup 6", "ISCC.exe")
        if os.path.exists(p):
            return p
    sys.exit("Can't find Inno Setup 6's ISCC.exe: pass --iscc=PATH (GitHub's Windows machines have it).")


def main():
    out = os.path.abspath(arg("out", os.path.join(ROOT, "build")))
    game = os.path.join(out, "frostbreak")
    with open(os.path.join(out, INFO)) as f:
        info = json.load(f)
    for name in [EXE, "steady_locale.dll", "README.txt", "build.txt"]:
        if not os.path.exists(os.path.join(game, name)):
            sys.exit("no %s in %s: run tools/build_win.py first" % (name, game))
    with open(os.path.join(game, "build.txt")) as f:
        if f.read().strip() != str(info["build"]):
            sys.exit("%s and %s are from two builds: run tools/build_win.py again" % (game, INFO))
    setup = os.path.join(out, NAME)
    # (ISCC replaces an older one)
    subprocess.run([find_iscc(), "/Q", "/DBuild=%d" % info["build"], "/DGame=" + game, "/O" + out,
                    os.path.join(ROOT, "tools", "installer", "frostbreak.iss")], check=True, timeout=1800)
    stamp = " ".join([str(info["build"]), info["commit"], info["date"], info.get("rules", "")]).strip()
    write_info(out, stamp, setup, "installer")
    privacy_stop([setup, os.path.join(out, INFO)], "the installer and " + INFO, remove=[setup])
    print("installer for build %d: %s (%.1f MB)" % (info["build"], setup, os.path.getsize(setup) / 1e6))


if __name__ == "__main__":
    main()
