"""Tries the finished downloads the way a friend gets them (#350), on a machine that has never seen the game:
release.yml runs it before anything is published.

    python tools/installer/try_build.py setup --dir=DIR     Windows: installs DIR/Frostbreak-Setup.exe silently, runs
                                                            the installed game, installs over an older, a newer, an
                                                            updated and a running one, then uninstalls
    python tools/installer/try_build.py deck --dir=DIR      Linux: unpacks the Steam Deck's .tar.gz and runs the game
    python tools/installer/try_build.py game --dir=FOLDER   only the running part, on an unpacked Windows build

DIR holds the release's files and frostbreak-build.json. `setup` installs for the person running it and removes it
again, so it only runs on GitHub's machines (or with --yes). The game always runs headless, with a user arg, and asks a
pretend GitHub on 127.0.0.1 about updates, so nothing here depends on the network. Prints PASS / FAIL lines; exit 1 when
anything failed.
"""
import hashlib
import http.server
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import zipfile

WINDOWS = os.name == "nt"
INFO = "frostbreak-build.json"
KEY = r"Software\Microsoft\Windows\CurrentVersion\Uninstall\{3BD1160E-3F66-4D12-BA73-0A44E3C7629C}_is1"
LOW = 0x00004000 if WINDOWS else 0   # below-normal priority
fails = 0


def arg(name, default=""):
    for a in sys.argv[1:]:
        if a.startswith("--" + name + "="):
            return a.split("=", 1)[1]
    return default


def check(what, ok, detail=""):
    global fails
    print(("PASS  " if ok else "FAIL  ") + what)
    if not ok:
        fails += 1
        if detail:
            print("      " + str(detail).strip().replace("\n", "\n      "))
    sys.stdout.flush()


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


# --- the game itself ---

class PretendGitHub:
    """Answers "the latest release" with a build number of our choosing: /<n>."""

    def __init__(self):
        class Handler(http.server.BaseHTTPRequestHandler):
            def log_message(self, *a):
                pass

            def do_GET(self):
                tag = "build-" + self.path.strip("/")
                body = json.dumps({"tag_name": tag, "name": tag, "html_url": "http://127.0.0.1/", "body": "",
                                   "assets": [{"name": n % tag, "size": 1000, "digest": "sha256:" + "0" * 64,
                                               "browser_download_url": "http://127.0.0.1:1/" + n % tag}
                                              for n in ["Frostbreak-windows-%s.zip", "Frostbreak-steamdeck-%s.tar.gz"]]
                                   }).encode()
                self.send_response(200)
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
        self.httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.httpd.daemon_threads = True
        threading.Thread(target=self.httpd.serve_forever, daemon=True).start()

    def url(self, n):
        return "http://127.0.0.1:%d/%d" % (self.httpd.server_port, n)


def run(cmd, timeout):
    """(exit code, output); -9 after the timeout."""
    with tempfile.TemporaryFile() as f:
        p = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, creationflags=LOW)
        try:
            code = p.wait(timeout)
        except subprocess.TimeoutExpired:
            p.kill()
            p.wait()
            code = -9
        f.seek(0)
        return code, f.read().decode("utf-8", "replace")


def bad_lines(out):
    """The lines that say a script or a file is broken."""
    return [l for l in out.splitlines() if re.search(
        r"SCRIPT ERROR|Parse Error|Failed to load|Cannot open file|Can't open|No loader found|couldn't load|handle_crash", l)]


def modules(pid):
    out = subprocess.run(["tasklist", "/m", "/fi", "PID eq %d" % pid, "/fo", "csv"], capture_output=True, text=True).stdout
    return out.lower()


def try_game(exe, build, rules=""):
    """The game as it stands on the disk: it knows its build (and its rules' fingerprint, which online play compares),
    looks for updates and plays a match of bots."""
    web = PretendGitHub()
    for n, want in [(build, "state none"), (build + 1, "state available")]:
        code, out = run([exe, "--headless", "--", "--update-check", "--update-url=" + web.url(n)], 120)
        said = [l for l in out.splitlines() if l.startswith("update:")]
        check("the game is build %d and, asked about build %d, says '%s'" % (build, n, want),
              code == 0 and any("this build build %d " % build in l for l in said) and any(want in l for l in said),
              "exit %d\n%s" % (code, out[-1500:]))
    if rules:
        check("online play knows its rules: %s" % rules, any("rules %s" % rules in l for l in said), "\n".join(said))
    loaded = {"dll": not WINDOWS}
    with tempfile.TemporaryFile() as f:
        p = subprocess.Popen([exe, "--headless", "--", "--bots", "--quit-after=25"], stdout=f, stderr=subprocess.STDOUT,
                             creationflags=LOW)
        end = time.time() + 300
        while p.poll() is None and time.time() < end:
            if not loaded["dll"]:
                loaded["dll"] = "steady_locale.dll" in modules(p.pid)
            time.sleep(1)
        timed_out = p.poll() is None
        if timed_out:
            p.kill()
        code = p.wait()
        f.seek(0)
        out = f.read().decode("utf-8", "replace")
    smoke = re.search(r"smoke: mode MATCH, (\d+) ticks, (\d+) frames", out)
    check("a match of bots runs for 25 s and ends by itself (%s)" % (smoke.group(0) if smoke else "no report"),
          code == 0 and not timed_out and smoke is not None and int(smoke.group(1)) > 300, "exit %d\n%s" % (code, out[-2500:]))
    check("no script errors or missing files in it", not bad_lines(out), "\n".join(bad_lines(out)[:20]))
    if WINDOWS:
        check("the game loaded steady_locale.dll (without it Windows can close the game while shaders compile)", loaded["dll"])


# --- the installer ---

def find(folder, pattern):
    hits = [f for f in os.listdir(folder) if re.fullmatch(pattern, f)]
    if len(hits) != 1:
        sys.exit("expected one %s in %s, found %s" % (pattern, folder, hits))
    return os.path.join(folder, hits[0])


def tree(folder):
    """relative name -> SHA-256 of every file but the uninstaller's own."""
    out = {}
    for base, _dirs, files in os.walk(folder):
        for f in files:
            rel = os.path.relpath(os.path.join(base, f), folder).replace("\\", "/")
            if not re.fullmatch(r"unins\d+\.(exe|dat|msg)", rel):
                out[rel] = sha256(os.path.join(base, f))
    return out


def differ(have, want):
    return "\n".join("%s: %s" % (k, "missing" if k not in have else "extra" if k not in want else "different")
                     for k in sorted(set(have) | set(want)) if have.get(k) != want.get(k))


def reg_values(root, key):
    import winreg
    try:
        with winreg.OpenKey(root, key, 0, winreg.KEY_READ | winreg.KEY_WOW64_64KEY) as k:
            return {winreg.EnumValue(k, i)[0]: winreg.EnumValue(k, i)[1] for i in range(winreg.QueryInfoKey(k)[1])}
    except OSError:
        return None


def known_folder(name):
    import winreg
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders") as k:
        return winreg.QueryValueEx(k, name)[0]


def try_setup(folder):
    import winreg
    if os.environ.get("GITHUB_ACTIONS") != "true" and "--yes" not in sys.argv:
        sys.exit("setup installs and removes the game on this PC: pass --yes if that's really wanted")
    with open(os.path.join(folder, INFO)) as f:
        info = json.load(f)
    build = int(info["build"])
    setup = os.path.join(folder, "Frostbreak-Setup.exe")
    check("the installer is the one %s names" % INFO, sha256(setup) == info["files"]["installer"]["sha256"])
    app = os.path.join(os.environ["LOCALAPPDATA"], "Programs", "Frostbreak")
    exe = os.path.join(app, "Frostbreak.exe")
    log = os.path.join(tempfile.gettempdir(), "frostbreak-setup.log")
    links = [os.path.join(known_folder("Desktop"), "Frostbreak.lnk"), os.path.join(known_folder("Programs"), "Frostbreak.lnk")]
    with zipfile.ZipFile(find(folder, r"Frostbreak-windows-build-\d+\.zip")) as z:
        want = {n.split("/", 1)[1]: hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist() if not n.endswith("/")}

    def install():
        r = subprocess.run([setup, "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/LOG=" + log], timeout=600)
        with open(log, "rb") as f:
            said = f.read().decode("utf-8", "replace")
        return r.returncode, said

    if os.path.exists(app):
        sys.exit("%s exists already: this try wants a machine without the game" % app)

    code, said = install()
    have = tree(app) if os.path.isdir(app) else {}
    check("installs silently (exit %d) into the person's own programs folder" % code, code == 0 and os.path.exists(exe), said[-3000:])
    for l in said.splitlines():
        if "dministrat" in l or "Install mode root key" in l or "User privileges" in l:
            print("      log: " + l.strip())
    check("the installed files are the zip's, every one and no more: %s" % ", ".join(sorted(have)), have == want, differ(have, want))
    check("a desktop and a Start menu icon", all(os.path.exists(p) for p in links), links)
    entry = reg_values(winreg.HKEY_CURRENT_USER, KEY)
    check("in Windows' list of apps as Frostbreak, for this person only, without a build number that would go stale",
          entry is not None and entry.get("DisplayName") == "Frostbreak" and "DisplayVersion" not in entry
          and reg_values(winreg.HKEY_LOCAL_MACHINE, KEY) is None, entry)
    if code != 0 or not os.path.exists(exe):
        return

    try_game(exe, build, info.get("rules", ""))
    mine = os.path.join(os.environ["APPDATA"], "Godot", "app_userdata", "Frostbreak")
    os.makedirs(mine, exist_ok=True)
    keep = os.path.join(mine, "try-build-keep.txt")
    with open(keep, "w") as f:
        f.write("settings stand-in\n")

    # over the same build, and over an older one that the in-game updater put there (with everything it can leave behind)
    code, said = install()
    check("over the same build: exit %d, the same files" % code, code == 0 and tree(app) == want, differ(tree(app), want))

    def dirty(number):
        with open(os.path.join(app, "build.txt"), "w") as f:
            f.write("%d\r\n" % number)
        with open(exe, "ab") as f:
            f.write(b"another build")
        for name in ["other.dll", "Frostbreak.exe.old", "steady_locale.dll.old"]:
            with open(os.path.join(app, name), "wb") as f:
                f.write(b"left over")
        os.makedirs(os.path.join(app, ".frostbreak-update", "new"), exist_ok=True)
        with open(os.path.join(app, ".frostbreak-update", "old.txt"), "w") as f:
            f.write("Frostbreak.exe.old\n")

    dirty(build - 1)
    code, said = install()
    check("over an older, updated build with leftovers: exit %d, exactly this build's files" % code,
          code == 0 and tree(app) == want, differ(tree(app), want))
    dirty(build + 1)
    before = tree(app)
    code, said = install()
    check("over a newer build (the game updated itself since): exit %d, nothing touched" % code,
          code != 0 and tree(app) == before and "newer than this installer" in said, differ(tree(app), before) + "\n" + said[-1500:])
    dirty(build - 1)
    install()

    # while the game is open
    p = subprocess.Popen([exe, "--headless", "--", "--bots", "--quit-after=600"], stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, creationflags=LOW)
    try:
        time.sleep(8)
        before = tree(app)
        code, said = install()
        check("while the game is open: exit %d, nothing touched, the game still runs" % code,
              code != 0 and p.poll() is None and tree(app) == before, "%s\n%s" % (differ(tree(app), before), said[-1500:]))
    finally:
        p.kill()
        p.wait()
    code, said = install()
    check("once it's closed: exit %d, this build's files" % code, code == 0 and tree(app) == want, differ(tree(app), want))

    # away again, also what the updater added
    dirty(build)
    subprocess.run([os.path.join(app, "unins000.exe"), "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART"], timeout=300)
    end = time.time() + 60
    while time.time() < end and (os.path.exists(app) or reg_values(winreg.HKEY_CURRENT_USER, KEY) is not None):
        time.sleep(1)
    check("uninstalls: the folder, the icons and the entry are gone", not os.path.exists(app)
          and not any(os.path.exists(p) for p in links) and reg_values(winreg.HKEY_CURRENT_USER, KEY) is None,
          os.listdir(app) if os.path.exists(app) else "")
    check("and the settings folder is still there", os.path.exists(keep))
    if os.path.exists(keep):
        os.remove(keep)


def try_deck(folder):
    with open(os.path.join(folder, INFO)) as f:
        info = json.load(f)
    path = find(folder, r"Frostbreak-steamdeck-build-\d+\.tar\.gz")
    check("the .tar.gz is the one %s names" % INFO, sha256(path) == info["files"]["linux"]["sha256"])
    to = tempfile.mkdtemp(prefix="frostbreak-deck-")
    with tarfile.open(path, "r:gz") as t:
        t.extractall(to, filter="data")
    exe = os.path.join(to, "Frostbreak", "Frostbreak.x86_64")
    check("it unpacks to a program that may run", os.access(exe, os.X_OK))
    try_game(exe, int(info["build"]), info.get("rules", ""))
    shutil.rmtree(to, ignore_errors=True)


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    folder = os.path.abspath(arg("dir", "."))
    if what == "setup" and WINDOWS:
        try_setup(folder)
    elif what == "deck" and not WINDOWS:
        try_deck(folder)
    elif what == "game":
        with open(os.path.join(folder, "build.txt")) as f:
            build = int(f.read())
        try_game(os.path.join(folder, "Frostbreak.exe"), build)
    else:
        sys.exit(__doc__)
    print("ALL PASS" if fails == 0 else "FAILED: %d" % fails)
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
