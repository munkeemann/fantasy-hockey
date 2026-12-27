"""Builds the Windows game for people without Godot: one Frostbreak.exe (the game packed inside) and the locale-fix dll,
zipped with a how-to-play note, plus the build file the in-game updater reads. Adapted from Slampipe's.

    python tools/build_win.py [--godot=PATH] [--out=DIR] [--steam]

Godot: --godot, else the GODOT environment variable (the 4.7.1 console exe), else Godot 4.7.1 on the PATH or in
Documents\\Godot (or OneDrive\\Documents\\Godot) in the home folder. It needs Godot 4.7.1's Windows export templates
(Godot's Editor > Manage Export Templates installs them). Godot runs at below-normal priority.

Uses export_presets.cfg's "Windows" preset (tools, tests, docs, the raw sound takes and the D&D cast stay out). Writes,
in <out> (default: build/ in the repo, which git ignores):
    frostbreak/                          the unzipped game (Frostbreak.exe, steady_locale.dll, README.txt, and build.txt:
                                         the build number, which the installer reads so it never puts an older build
                                         over a newer one)
    Frostbreak-windows-build-<N>.zip     the release download
    frostbreak-build.json                {build, commit, date, files: {windows: {name, size, sha256}}}
                                         (tools/build_deck.py adds the Steam Deck's archive, files.linux, and
                                         tools/installer/build_installer.py the installer, files.installer)

The version: every build carries res://build_stamp.txt, "<N> <commit>[+changes] <YYYY-MM-DD> [<rules>]", N being the
build number (the commit count of what's built: `git rev-list --count HEAD`), so a build of a later master always has a
higher one, and <rules> the fingerprint of the game's rules (tools/rules_print.py; frostbreak-build.json's "rules").
The in-game updater (scripts/updater.gd) compares its own N with the newest release's frostbreak-build.json.

--steam (#559) makes the build for Steam, which updates it itself: the stamp ends in the word "steam", and the game's own
updater stays off in it. It goes in <out>/frostbreak-steam/ alone, the folder to hand to Steam: no zip, no
frostbreak-build.json, no notes about updating, so it can't be taken for a release (docs/DESIGN.md, "The Steam build").

Releases are built and published by GitHub (.github/workflows/release.yml runs this, build_deck.py and the installer on
every push to master that changes the game, #350); a build made here is for trying things out.

The repo is public and the builds go out on GitHub Releases, so tools/privacy_check.py looks for the builder's own
details (their home folder, its name, the git email) in the tracked files before exporting, then in the exported
Frostbreak.exe, the zip and frostbreak-build.json. Anything found stops the build (and the zip is deleted, so it can't
be uploaded by mistake).
"""
import datetime
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import privacy_check  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INFO = "frostbreak-build.json"
PRESET = "Windows"
STEAM_WORD = "steam"      # the stamp's last word in a build for Steam (scripts/updater.gd STEAM_WORD)
EXE = "Frostbreak.exe"
LOW = 0x00004000 if os.name == "nt" else 0   # BELOW_NORMAL_PRIORITY_CLASS: the owner may be playing on this PC
GODOT_NAMES = ["Godot_v4.7.1-stable_win64_console.exe", "Godot_v4.7.1-stable_win64.exe", "godot"]


def arg(name, default):
    for a in sys.argv[1:]:
        if a.startswith("--" + name + "="):
            return a.split("=", 1)[1]
    return default


def find_godot():
    """--godot, $GODOT, Godot 4.7.1 on the PATH, or in (OneDrive\\)Documents\\Godot in the home folder."""
    given = arg("godot", os.environ.get("GODOT", ""))
    if given:
        return given
    for name in GODOT_NAMES:
        found = shutil.which(name)
        if found:
            return found
    for sub in ["OneDrive/Documents/Godot", "Documents/Godot"]:
        for name in GODOT_NAMES[:2]:
            p = os.path.join(os.path.expanduser("~"), sub, name)
            if os.path.exists(p):
                return p
    sys.exit("Can't find Godot 4.7.1: set GODOT to the console exe, or pass --godot=PATH.")


def git(*args):
    return subprocess.run(["git", "-C", ROOT] + list(args), capture_output=True, text=True).stdout.strip()


def rules_print():
    """The fingerprint of the game's rules, one hex word (tools/rules_print.py), or "" in a checkout without that tool.
    The build stops when the tool is there and fails: a build without it would be taken for one with other rules."""
    tool = os.path.join(ROOT, "tools", "rules_print.py")
    if not os.path.exists(tool):
        return ""
    r = subprocess.run([sys.executable, tool], capture_output=True, text=True, cwd=ROOT)
    word = r.stdout.strip()
    if r.returncode != 0 or not re.fullmatch(r"[0-9a-fA-F]{4,64}", word):
        sys.exit("build stopped: tools/rules_print.py didn't print one hex word (exit %d):\n%s"
                 % (r.returncode, (r.stdout + r.stderr)[-800:]))
    return word


def make_stamp(steam=False):
    """"<N> <commit>[+changes] <YYYY-MM-DD> [<rules>] [steam]": what res://build_stamp.txt says in a build of the checkout as
    it is."""
    dirty = git("status", "--porcelain", "--untracked-files=no")
    stamp = "%s %s%s %s" % (git("rev-list", "--count", "HEAD") or "0", git("rev-parse", "HEAD") or "unknown",
                            "+changes" if dirty else "", datetime.date.today().isoformat())
    return " ".join([stamp, rules_print()] + ([STEAM_WORD] if steam else [])).replace("  ", " ").strip()


def run_low(cmd, timeout, **kw):
    """A Godot run at below-normal priority, with a timeout (a script parse error hangs Godot instead of exiting)."""
    return subprocess.run(cmd, timeout=timeout, creationflags=LOW, **kw)


class kept:
    """`with kept(path):` puts the file back as it was afterwards. Godot's import writes default_bus_layout.tres anew, and
    a changed tracked file would make the next build of the same commit say "+changes"."""

    def __init__(self, path):
        self.path = path

    def __enter__(self):
        with open(self.path, "rb") as f:
            self.was = f.read()

    def __exit__(self, *_why):
        with open(self.path, "rb") as f:
            same = f.read() == self.was
        if not same:
            with open(self.path, "wb") as f:
                f.write(self.was)


def export(godot, target, stamp, preset=PRESET):
    """Imports, then exports the Windows preset (or `preset`: build_deck.py's Linux one) to `target` with `stamp` packed in as res://build_stamp.txt. Stops the
    build when the export fails; returns the error lines Godot printed otherwise. (tools/update_check.py uses it too.)"""
    with kept(os.path.join(ROOT, "default_bus_layout.tres")):
        return _export(godot, target, stamp, preset)


def _export(godot, target, stamp, preset):
    r = run_low([godot, "--headless", "--path", ROOT, "--import", "--", "--build"], 2700,
                capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode != 0:
        print(r.stdout[-3000:] + r.stderr[-3000:])
        sys.exit("import failed (exit %d)" % r.returncode)
    path = os.path.join(ROOT, "build_stamp.txt")   # (git ignores it: only builds carry one)
    with open(path, "w", newline="\n") as f:
        f.write(stamp + "\n")
    try:
        r = run_low([godot, "--headless", "--path", ROOT, "--export-release", preset, target, "--", "--build"], 1800,
                    capture_output=True, text=True, encoding="utf-8", errors="replace")
    finally:
        os.remove(path)
    errors = [l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l]
    if r.returncode != 0 or not os.path.exists(target):
        print("\n".join(errors) or r.stdout[-2000:] + r.stderr[-2000:])
        sys.exit("export failed")
    dev_stop(os.path.dirname(target))
    return errors


DEV_ONLY = (b"scripts/dev/", b".devnotes/", b"assets/skaters_original/")


def dev_stop(game_dir):
    """Stops the build if anything that is only for the project got into it (scripts/dev/: the F1 developer chat, #337;
    assets/skaters_original/: the original models, some 190 MB, #546): the pack's list of files is plain text. The exported
    game is deleted."""
    for name in os.listdir(game_dir):
        path = os.path.join(game_dir, name)
        if not os.path.isfile(path):
            continue
        with open(path, "rb") as f:
            data = f.read()
        found = [s.decode() for s in DEV_ONLY if s in data]
        if found:
            os.remove(path)
            sys.exit("build stopped: %s holds development-only files (%s). Check exclude_filter in export_presets.cfg."
                     % (name, ", ".join(found)))
    print("development-only files: none in the build")


def privacy_stop(paths, what, remove=()):
    """Stops the build when any of `paths` (or a member of one, for a zip) holds the builder's own details
    (tools/privacy_check.py), deleting the files in `remove` first so they can't be uploaded by mistake."""
    bad = privacy_check.check_files(list(paths))
    if not bad:
        print("privacy: %s clean (%d files)" % (what, len(paths)))
        return
    for where, found in bad:
        print("  personal detail in %s: %s" % (os.path.relpath(where, ROOT) if where.startswith(ROOT) else where,
                                                ", ".join(found)))
    for p in remove:
        if os.path.exists(p):
            os.remove(p)
    sys.exit("build stopped: %s %s the builder's own details (above: a home folder, user name or email). Take them "
             "out and build again.%s" % (what, "holds" if len(paths) == 1 else "hold",
                                         " Deleted: %s." % ", ".join(os.path.basename(p) for p in remove)
                                         if remove else ""))


def steam_stop(game_dir, names):
    """Stops the build when Steam's libraries (#532) didn't come out beside the game: it would start, without Steam."""
    gone = [n for n in names if not os.path.exists(os.path.join(game_dir, n))]
    if gone:
        sys.exit("build stopped: no %s beside the game. Check addons/godotsteam/godotsteam.gdextension." % ", ".join(gone))


def pack(game_dir, zpath):
    """The release zip: game_dir's files in a Frostbreak folder."""
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name in sorted(os.listdir(game_dir)):
            z.write(os.path.join(game_dir, name), os.path.join("Frostbreak", name))


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def write_info(out, stamp, archive, system="windows"):
    """Adds `archive` (system "windows", or "linux": the Steam Deck's, tools/build_deck.py) to
    <out>/frostbreak-build.json, which says which build the release's archives are: {build, commit, date, rules, files:
    {system: {name, size, sha256}}}. A file from another commit starts over."""
    build, commit, date, rules = (stamp.split(" ") + [""])[:4]
    path = os.path.join(out, INFO)
    info = {}
    if os.path.exists(path):
        with open(path) as f:
            try:
                info = json.load(f)
            except ValueError:
                info = {}
        if info.get("commit") != commit:
            info = {}
    info.update({"build": int(build), "commit": commit, "date": date})
    if rules:
        info["rules"] = rules
    info.setdefault("files", {})[system] = {"name": os.path.basename(archive), "size": os.path.getsize(archive),
                                           "sha256": sha256(archive)}
    with open(path, "w", newline="\n") as f:
        json.dump(info, f, indent=2, sort_keys=True)
        f.write("\n")
    return path


def game_files(game_dir, readme_extra=b"", build=""):
    """README.txt beside the exported game (tools/build_readme.txt, Windows line ends) and, given the build number,
    build.txt with it. The in-game updater swaps in every file of the zip, so build.txt always tells the truth about the
    Frostbreak.exe beside it (tools/installer/frostbreak.iss reads it)."""
    with open(os.path.join(ROOT, "tools", "build_readme.txt"), "rb") as f:
        note = f.read().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
    with open(os.path.join(game_dir, "README.txt"), "wb") as f:
        f.write(note + readme_extra)
    if build:
        with open(os.path.join(game_dir, "build.txt"), "wb") as f:
            f.write(build.encode() + b"\r\n")


def release_words(commit):
    """What a build of this checkout is good for (printed last)."""
    if privacy_check.on_github():
        return "built on GitHub from %s" % commit
    branch = git("rev-parse", "--abbrev-ref", "HEAD")
    if commit.endswith("+changes") or branch != "master" or git("rev-list", "--count", "origin/master..HEAD") != "0":
        return "for trying out only: releases are built by GitHub from master (this is %s%s)" % (
            branch, ", with uncommitted changes" if commit.endswith("+changes") else "")
    return "the same as GitHub builds from this commit (.github/workflows/release.yml publishes; nothing to upload)"


def steam_done(game_dir, stamp, errors):
    """The end of a --steam build: what's in the folder for Steam."""
    for name in sorted(os.listdir(game_dir)):
        print("  %-48s %6.1f MB" % (name, os.path.getsize(os.path.join(game_dir, name)) / 1e6))
    print("build %s for Steam, which updates it (the game's own updater is off): %s%s" % (
        stamp.split(" ")[0], game_dir, "".join("\n    " + l for l in errors[:10])))
    print("not for a release: those are made without --steam")


def main():
    godot = find_godot()
    steam = "--steam" in sys.argv[1:]
    out = os.path.abspath(arg("out", os.path.join(ROOT, "build")))
    os.makedirs(out, exist_ok=True)
    if os.path.abspath(out).startswith(ROOT + os.sep):
        open(os.path.join(out, ".gdignore"), "w").close()   # Godot never scans the build output
    game_dir = os.path.join(out, "frostbreak-steam" if steam else "frostbreak")
    shutil.rmtree(game_dir, ignore_errors=True)
    os.makedirs(game_dir)
    exe = os.path.join(game_dir, EXE)
    stamp = make_stamp(steam)
    build, commit = stamp.split(" ")[:2]
    privacy_stop(privacy_check.tracked_files(), "the repo's tracked files")
    errors = export(godot, exe, stamp)
    privacy_stop([exe], "the exported " + EXE)
    steam_stop(game_dir, ("libgodotsteam.windows.template_release.x86_64.dll", "steam_api64.dll"))
    if steam:
        steam_done(game_dir, stamp, errors)
        return
    game_files(game_dir, build=build)
    for old in os.listdir(out):
        if old.startswith("Frostbreak-windows-") and old.endswith(".zip"):
            os.remove(os.path.join(out, old))
    zpath = os.path.join(out, "Frostbreak-windows-build-%s.zip" % build)
    pack(game_dir, zpath)
    info = write_info(out, stamp, zpath)
    privacy_stop([zpath, info], "the zip and " + INFO, remove=[zpath])
    for name in sorted(os.listdir(game_dir)):
        print("  %-28s %6.1f MB" % (name, os.path.getsize(os.path.join(game_dir, name)) / 1e6))
    print("build %s (%s): %s (%.1f MB)%s" % (build, commit[:7], zpath, os.path.getsize(zpath) / 1e6,
                                            ("; %d export errors" % len(errors)) if errors else ""))
    print("       %s (the in-game updater reads it)" % info)
    for l in errors[:10]:
        print("   ", l)
    print(release_words(commit))


if __name__ == "__main__":
    main()
