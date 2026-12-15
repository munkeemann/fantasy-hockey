"""Builds the game for the Steam Deck (64-bit Linux, no Proton; #237, ported from Slampipe's): one Frostbreak.x86_64
(the game packed inside) and a how-to-install note, packed as a .tar.gz, which keeps the file's "may run as a program"
bit that a zip loses.

    python tools/build_deck.py [--godot=PATH] [--out=DIR]      (Godot as for tools/build_win.py)

Uses export_presets.cfg's "Linux (Steam Deck)" preset (the same files go in as for Windows, without the Windows-only
native helper) and Godot 4.7.1's Linux export templates (Godot's Editor > Manage Export Templates installs them with the
Windows ones). Writes, in <out> (default: build/ in the repo, which git ignores):
    frostbreak-deck/                            the unpacked game (Frostbreak.x86_64, README.txt)
    Frostbreak-steamdeck-build-<N>.tar.gz       the release download
    frostbreak-build.json                       build_win.py's build file, with this archive added (files.linux)
Build both from the same commit (either first) and upload both archives and the one frostbreak-build.json to the
release: the in-game updater on the Deck downloads the .tar.gz from it. The note comes from tools/build_readme_deck.txt.
Importing, the build stamp, the export and the privacy checks are build_win.py's: the tracked files before exporting,
then Frostbreak.x86_64, the .tar.gz and frostbreak-build.json; anything of the builder's own stops the build.
"""
import os
import shutil
import sys
import tarfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import privacy_check  # noqa: E402
from build_win import INFO, ROOT, arg, export, find_godot, git, make_stamp, privacy_stop, write_info  # noqa: E402

PRESET = "Linux (Steam Deck)"
BINARY = "Frostbreak.x86_64"


def for_linux(info):
    """Owned by nobody in particular, the game runnable, everything else plain files."""
    info.uid = info.gid = 0
    info.uname = info.gname = ""
    info.mode = 0o755 if info.isdir() or info.name.endswith(".x86_64") else 0o644
    return info


def pack(game_dir, tpath):
    """The release archive: game_dir's files in a Frostbreak folder, the game runnable."""
    with tarfile.open(tpath, "w:gz", compresslevel=9) as t:
        t.add(game_dir, "Frostbreak", recursive=False, filter=for_linux)
        for name in sorted(os.listdir(game_dir)):
            t.add(os.path.join(game_dir, name), "Frostbreak/" + name, filter=for_linux)


def main():
    godot = find_godot()
    out = os.path.abspath(arg("out", os.path.join(ROOT, "build")))
    os.makedirs(out, exist_ok=True)
    if os.path.abspath(out).startswith(ROOT + os.sep):
        open(os.path.join(out, ".gdignore"), "w").close()   # Godot never scans the build output
    game_dir = os.path.join(out, "frostbreak-deck")
    shutil.rmtree(game_dir, ignore_errors=True)
    os.makedirs(game_dir)
    binary = os.path.join(game_dir, BINARY)
    stamp = make_stamp()
    build, commit, _day = stamp.split(" ")
    privacy_stop(privacy_check.tracked_files(), "the repo's tracked files")
    errors = export(godot, binary, stamp, PRESET)
    privacy_stop([binary], "the exported " + BINARY)
    with open(os.path.join(ROOT, "tools", "build_readme_deck.txt"), "rb") as f:
        note = f.read().replace(b"\r\n", b"\n")   # Linux line ends
    with open(os.path.join(game_dir, "README.txt"), "wb") as f:
        f.write(note)
    for old in os.listdir(out):
        if old.startswith("Frostbreak-steamdeck-") and old.endswith(".tar.gz"):
            os.remove(os.path.join(out, old))
    tpath = os.path.join(out, "Frostbreak-steamdeck-build-%s.tar.gz" % build)
    pack(game_dir, tpath)
    info = write_info(out, stamp, tpath, "linux")
    privacy_stop([tpath, info], "the .tar.gz and " + INFO, remove=[tpath])
    with tarfile.open(tpath, "r:gz") as t:
        for i in t.getmembers():
            if i.isfile():
                print("  %-28s %6.1f MB  %s" % (i.name, i.size / 1e6, oct(i.mode)))
    print("build %s (%s): %s (%.1f MB)%s" % (build, commit[:7], tpath, os.path.getsize(tpath) / 1e6,
                                            ("; %d export errors" % len(errors)) if errors else ""))
    print("       %s (upload it with the archives: the in-game updater reads it)" % info)
    for l in errors[:10]:
        print("   ", l)
    branch = git("rev-parse", "--abbrev-ref", "HEAD")
    if commit.endswith("+changes") or branch != "master":
        print("NOT FOR RELEASE: build releases from master as pushed, with nothing uncommitted (this is %s%s)."
              % (branch, ", with uncommitted changes" if commit.endswith("+changes") else ""))


if __name__ == "__main__":
    main()
