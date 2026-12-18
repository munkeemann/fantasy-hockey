"""End-to-end check of the in-game updater (scripts/updater.gd, scripts/update_install.gd, the front menu's UPDATE) on
real Windows builds, with a fake GitHub on this PC instead of the real one. Nothing is published. Adapted from
Slampipe's.

    python tools/update_check.py [--godot=PATH] [--scratch=DIR] [--port=8765] [--reuse]

1. Exports two real Windows builds of the checkout (build_win.export): OLD stamped as the checkout (build N) and NEW
   as build N+1 with a made-up commit, the checkout's rules (#350) and its own README line, and packs NEW as a release
   (build_win.pack and write_info: Frostbreak-windows-build-<N+1>.zip and frostbreak-build.json; beside them a
   Frostbreak-Setup.exe, which the updater must never fetch). --reuse keeps the last run's builds.
2. Serves fake "latest release" JSONs and the zip from a local server (127.0.0.1 only), some with a fault: a download
   cut short, one that stalls (a slow server), a size or checksum that doesn't match, a zip that isn't one, a zip
   without Frostbreak.exe, a missing file, an API that doesn't answer.
3. Runs OLD headless (always with arguments after --, never a window, below-normal priority) against them:
   - the version compare: a higher build number is an update, the same or a lower one isn't, a release that doesn't
     say isn't, and the tag's number counts when the build file is missing;
   - the start's own check doesn't hold up the game: with GitHub silent, the front menu is up, every frame on time,
     and nothing shows; with a newer release, the front menu offers UPDATE;
   - every failure (no network, each fault, a stalled download, a folder it may not write in) ends in plain words with
     exit 1, the folder exactly as it was (every file's SHA-256), and OLD still runs;
   - installs: from the front menu as a person would (--update-menu=press), and headless (--update-now, also through
     curl.exe and with only the build file's checksum): OLD starts NEW by itself (headless) and NEW deletes the .old
     files as it starts; Frostbreak.exe is then NEW and up to date against the release, README.txt NEW's. The game sits
     where the installer puts it (#350: AppData/Local/Programs/Frostbreak, in a folder with a space in its name), with
     an uninstaller beside it, which stays;
   - OLD's own release is gone from the fake GitHub all along (only the newest is served), which changes nothing;
   - online (#350): NEW, an exported game of another commit, joins a host running from the checkout, and a game from the
     checkout joins NEW as the host: the rules are the same (headless, 127.0.0.1, port --port + 1);
   - the settings file and a play log in the user folder (APPDATA points into the scratch folder) are untouched, and
     no request says anything about the player.
Prints PASS / FAIL lines and ALL PASS (exit 0), or FAILED: N (exit 1).
"""
import datetime
import hashlib
import http.server
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_win import EXE, INFO, LOW, ROOT, arg, export, find_godot, game_files, make_stamp, pack, sha256, \
    write_info  # noqa: E402
import privacy_check  # noqa: E402
import rules_print  # noqa: E402

DAY = datetime.date.today().isoformat()
NEW_COMMIT = "0e2e" * 10
SETUP = "Frostbreak-Setup.exe"
UNINSTALLER = ["unins000.dat", "unins000.exe"]
fails = 0


def check(what, ok, detail=""):
    global fails
    if ok:
        print("PASS  " + what)
    else:
        fails += 1
        print("FAIL  " + what + ("  --  " + detail if detail else ""))
    sys.stdout.flush()


# --- the fake GitHub ---

class Site:
    def __init__(self):
        self.routes = {}   # path -> (bytes, {cut: n bytes then hang up, stall: n bytes then silence, delay: s})
        self.hits = []

    def add(self, path, data, **how):
        self.routes[path] = (data, how)


def serve(site, port):
    class Handler(http.server.BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"   # keep-alive, as GitHub's file servers do

        def log_message(self, *a):
            pass

        def do_GET(self):
            site.hits.append((self.path, self.headers.get("User-Agent", ""), dict(self.headers)))
            if self.path not in site.routes:
                self.send_response(404)
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            data, how = site.routes[self.path]
            if how.get("delay"):
                time.sleep(how["delay"])   # a server that doesn't answer
            try:
                self.send_response(200)
                self.send_header("Content-Type", "application/octet-stream")
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                if how.get("cut") is not None:
                    self.wfile.write(data[:how["cut"]])
                    self.wfile.flush()
                    self.connection.shutdown(2)   # hang up half way
                    self.close_connection = True
                    return
                if how.get("stall") is not None:
                    self.wfile.write(data[:how["stall"]])
                    self.wfile.flush()
                    time.sleep(20)               # then nothing: a stalled download
                    self.close_connection = True
                    return
                for i in range(0, len(data), 1 << 20):
                    self.wfile.write(data[i:i + (1 << 20)])
            except OSError:
                pass

    class Server(http.server.ThreadingHTTPServer):
        daemon_threads = True

        def handle_error(self, request, client_address):
            pass   # a client hanging up on a cut or stalled download is the point, not an error

    httpd = Server(("127.0.0.1", port), Handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    return httpd


def release_json(base, tag, assets, info_url=None):
    """A "latest release" as GitHub's API gives it: assets [(name, size, url, sha256 or None)]."""
    items = [{"name": n, "size": s, "browser_download_url": u, "digest": ("sha256:" + d) if d else None,
              "content_type": "application/octet-stream", "state": "uploaded"} for n, s, u, d in assets]
    if info_url:
        items.append({"name": INFO, "size": 300, "browser_download_url": info_url, "digest": None})
    return json.dumps({"tag_name": tag, "name": "Frostbreak %s (e2e)" % tag, "target_commitish": "master",
                       "html_url": base + "/release", "published_at": DAY + "T12:00:00Z",
                       "body": "The updater, end to end.\n", "assets": items}).encode()


# --- running the game ---

def run(exe, args, env, timeout=180, engine=()):
    """The game headless with user args (and `engine` args before the --), at below-normal priority; returns (exit
    code, output)."""
    try:
        r = subprocess.run([exe, "--headless"] + list(engine) + ["--"] + args, capture_output=True, text=True, env=env, timeout=timeout,
                           encoding="utf-8", errors="replace", creationflags=LOW)
    except subprocess.TimeoutExpired as e:
        return -9, "TIMEOUT after %d s\n%s" % (timeout, (e.stdout or b"").decode("utf-8", "replace")
                                                if isinstance(e.stdout, bytes) else (e.stdout or ""))
    return r.returncode, r.stdout + r.stderr


def lines(out, prefix="update:"):
    return [l for l in out.splitlines() if l.startswith(prefix)]


def last(out):
    return (lines(out)[-1:] or ["-"])[0].replace("update: ", "")


def snapshot(folder):
    """Every file under folder (relative name -> SHA-256)."""
    snap = {}
    for base, dirs, files in os.walk(folder):
        for f in files:
            p = os.path.join(base, f)
            snap[os.path.relpath(p, folder).replace("\\", "/")] = sha256(p)
    return snap


_runs = [0]


def fresh_game(scratch, name):
    """A copy of OLD as the installer leaves it, in a folder of its own (runs/<n>-<name>/Some One/AppData/Local/
    Programs/Frostbreak/Frostbreak.exe, with an uninstaller beside it). The last runs' copies go first
    (one still in use, by a build that's closing, stays till the end)."""
    runs = os.path.join(scratch, "runs")
    if os.path.isdir(runs):
        for old in os.listdir(runs):
            shutil.rmtree(os.path.join(runs, old), ignore_errors=True)
    _runs[0] += 1
    d = os.path.join(runs, "%02d-%s" % (_runs[0], name), "Some One", "AppData", "Local", "Programs", "Frostbreak")
    shutil.copytree(os.path.join(scratch, "builds", "old"), d)
    for f in UNINSTALLER:
        with open(os.path.join(d, f), "wb") as out:
            out.write(b"the installer's own")
    return os.path.join(d, EXE)


def wait_gone(paths, secs=40.0):
    end = time.time() + secs
    while time.time() < end:
        if not any(os.path.exists(p) for p in paths):
            return True
        time.sleep(0.25)
    return False


def joins(host_cmd, client_cmd, port, env, scratch):
    """Two headless games on 127.0.0.1: the client joins the host. Returns (it got in, both their logs)."""
    both = ["--bind=127.0.0.1", "--port=%d" % port, "--net-test"]
    logs = [os.path.join(scratch, "online_%s.log" % w) for w in ("host", "client")]
    cmds = [host_cmd + ["--headless", "--", "--host", "--quit-after=45"] + both,
            client_cmd + ["--headless", "--", "--join=127.0.0.1", "--quit-after=12"] + both]
    running = []
    for cmd, log in zip(cmds, logs):
        with open(log, "wb") as f:
            running.append(subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, env=env, cwd=scratch, creationflags=LOW))
        if len(running) == 1:
            end = time.time() + 40
            while time.time() < end and b"hosting on port" not in open(log, "rb").read():
                time.sleep(0.5)
    for p in reversed(running):   # (the client first; then the host isn't needed any more)
        try:
            p.wait(timeout=70)
        except subprocess.TimeoutExpired:
            if os.name == "nt":
                subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"], capture_output=True)
            p.kill()
            p.wait()
    text = [open(l, encoding="utf-8", errors="replace").read() for l in logs]
    return "welcome, id" in text[1] and " ok (build" in text[0], "\n".join(
        l for t in text for l in t.splitlines() if l.startswith("net:"))


def main():
    godot = find_godot()
    scratch = os.path.abspath(arg("scratch", os.path.join(tempfile.gettempdir(), "frostbreak-update-check")))
    port = int(arg("port", "8765"))
    base = "http://127.0.0.1:%d" % port
    builds = os.path.join(scratch, "builds")
    old_dir = os.path.join(builds, "old")
    new_dir = os.path.join(builds, "new")
    old_stamp_path = os.path.join(builds, "old_stamp.txt")

    # 1. the builds
    t0 = time.time()
    rules = rules_print.fingerprint()
    if "--reuse" in sys.argv and os.path.exists(os.path.join(old_dir, EXE)) and os.path.exists(os.path.join(new_dir, EXE)):
        with open(old_stamp_path) as f:
            old_stamp = f.read().strip()
        print("builds: reusing %s" % builds)
    else:
        shutil.rmtree(builds, ignore_errors=True)
        os.makedirs(old_dir)
        os.makedirs(new_dir)
        old_stamp = make_stamp()
        new_stamp = "%d %s %s %s" % (int(old_stamp.split(" ")[0]) + 1, NEW_COMMIT, DAY, rules)
        export(godot, os.path.join(old_dir, EXE), old_stamp)
        export(godot, os.path.join(new_dir, EXE), new_stamp)
        with open(old_stamp_path, "w") as f:
            f.write(old_stamp)
        game_files(old_dir, build=old_stamp.split(" ")[0])
        game_files(new_dir, b"\r\n(e2e: this is the NEW build's README)\r\n", new_stamp.split(" ")[0])
        print("builds: exported OLD and NEW in %.0f s" % (time.time() - t0))
    old_n, old_commit = int(old_stamp.split(" ")[0]), old_stamp.split(" ")[1]
    new_n = old_n + 1
    new_stamp = "%d %s %s %s" % (new_n, NEW_COMMIT, DAY, rules)
    names = sorted(os.listdir(old_dir))
    check("builds: OLD (build %d, %s) and NEW (build %d) each have %s" % (old_n, old_commit[:7], new_n, ", ".join(names)),
          all(os.path.exists(os.path.join(d, n)) for d in [old_dir, new_dir]
              for n in [EXE, "steady_locale.dll", "README.txt"]))

    # the release: NEW zipped as build_win.py zips it, and its frostbreak-build.json
    rel_dir = os.path.join(scratch, "release")
    shutil.rmtree(rel_dir, ignore_errors=True)
    os.makedirs(rel_dir)
    zname = "Frostbreak-windows-build-%d.zip" % new_n
    zpath = os.path.join(rel_dir, zname)
    pack(new_dir, zpath)
    info = write_info(rel_dir, new_stamp, zpath)
    bad = privacy_check.check_files([os.path.join(old_dir, EXE), os.path.join(new_dir, EXE), zpath, info])
    check("builds: both Frostbreak.exe, the release zip and %s hold none of the builder's own details "
          "(tools/privacy_check.py, as build_win.py checks)" % INFO, not bad,
          "; ".join("%s: %s" % (os.path.basename(w), ", ".join(h)) for w, h in bad))
    zdata = open(zpath, "rb").read()
    zsha = hashlib.sha256(zdata).hexdigest()
    junk = os.urandom(300000)
    nobin = io.BytesIO()
    with zipfile.ZipFile(nobin, "w") as z:
        z.writestr("Frostbreak/README.txt", "a zip without the game in it\n")
    nobin = nobin.getvalue()

    def info_for(n):
        return json.dumps({"build": n, "commit": "1111111" * 5 + "11111", "date": DAY}).encode()

    site = Site()
    site.add("/files/" + zname, zdata)
    site.add("/files/" + INFO, open(info, "rb").read())
    site.add("/files/same.json", info_for(old_n))
    site.add("/files/older.json", info_for(old_n - 1))
    site.add("/files/newer.json", info_for(new_n))
    site.add("/files/cut.zip", zdata, cut=len(zdata) // 3)
    site.add("/files/stall.zip", zdata, stall=len(zdata) // 3)
    site.add("/files/junk.zip", junk)
    site.add("/files/nobin.zip", nobin)
    info_url = base + "/files/" + INFO
    newer = base + "/files/newer.json"
    good = [(SETUP, 80000000, base + "/files/" + SETUP, "ee" * 32), (zname, len(zdata), base + "/files/" + zname, zsha)]
    site.add("/good.json", release_json(base, "build-%d" % new_n, good, info_url))
    site.add("/nodigest.json", release_json(base, "build-%d" % new_n, [(zname, len(zdata), base + "/files/" + zname,
                                                                        None)], info_url))
    site.add("/same.json", release_json(base, "build-%d" % old_n, good, base + "/files/same.json"))
    site.add("/older.json", release_json(base, "build-%d" % (old_n - 1), good, base + "/files/older.json"))
    site.add("/tagonly.json", release_json(base, "build-%d" % new_n, good))
    site.add("/notag.json", release_json(base, "latest", good))
    site.add("/slow.json", release_json(base, "build-%d" % new_n, good, info_url), delay=8)
    site.add("/cut.json", release_json(base, "e2e-cut", [(zname, len(zdata), base + "/files/cut.zip", None)], newer))
    site.add("/stall.json", release_json(base, "e2e-stall", [(zname, len(zdata), base + "/files/stall.zip", None)],
                                         newer))
    site.add("/size.json", release_json(base, "e2e-size", [(zname, len(zdata) + 7, base + "/files/" + zname, None)],
                                        newer))
    site.add("/sha.json", release_json(base, "e2e-sha", [(zname, len(zdata), base + "/files/" + zname, "ab" * 32)],
                                       newer))
    site.add("/junk.json", release_json(base, "e2e-junk", [(zname, len(junk), base + "/files/junk.zip",
                                                            hashlib.sha256(junk).hexdigest())], newer))
    site.add("/nobin.json", release_json(base, "e2e-nobin", [(zname, len(nobin), base + "/files/nobin.zip", None)],
                                         newer))
    site.add("/gone.json", release_json(base, "e2e-gone", [(zname, len(zdata), base + "/files/missing.zip", None)],
                                        newer))
    httpd = serve(site, port)

    # every run's user folder (settings, play logs) is in the scratch folder: a settings file and a play log in it
    appdata = os.path.join(scratch, "appdata")
    shutil.rmtree(appdata, ignore_errors=True)
    user = os.path.join(appdata, "Godot", "app_userdata", "Frostbreak")
    os.makedirs(os.path.join(user, "sessions", "2026-12-12_10-00-00"))
    with open(os.path.join(user, "settings.cfg"), "w") as f:
        f.write("[video]\n\ndisplay=\"borderless\"\n\n[audio]\n\nmusic_vol=0.3\n")
    with open(os.path.join(user, "sessions", "2026-12-12_10-00-00", "log.jsonl"), "w") as f:
        f.write('{"kind": "start", "t": 0.0}\n')
    keep = {p: sha256(os.path.join(user, p)) for p in ["settings.cfg", "sessions/2026-12-12_10-00-00/log.jsonl"]}
    env = dict(os.environ, APPDATA=appdata)

    try:
        # 3. the version compare
        exe = fresh_game(scratch, "check")
        code, out = run(exe, ["--update-check", "--update-url=" + base + "/good.json"], env)
        ls = lines(out)
        print("\n".join("      " + l for l in ls))
        check("check: OLD says it's build %d and the release (build %d, %s) is an update (exit %d)" % (
            old_n, new_n, zname, code), code == 0 and ("build %d" % old_n) in (ls[:1] or [""])[0]
            and any("verdict newer, state available" in l for l in ls) and any(NEW_COMMIT in l for l in ls), out[-800:])
        check("online: OLD knows its commit, build number and the rules' fingerprint from its stamp (%s)" % (
            [l for l in ls if "online:" in l] or ["-"])[0].replace("update: online: ", ""),
            any(("%s" % old_commit[:7]) in l and ("build %d, rules %s" % (old_n, rules)) in l for l in ls if "online:" in l),
            out[-600:])
        for name, url, want in [("the same build number", "/same.json", "verdict same, state none"),
                                ("a lower build number", "/older.json", "verdict older, state older"),
                                ("no build file: the tag's number", "/tagonly.json", "verdict newer, state available"),
                                ("no build file and no number in the tag", "/notag.json", "verdict unknown, state unknown")]:
            code, out = run(exe, ["--update-check", "--update-url=" + base + url], env)
            check("version compare, %s: '%s' (exit %d)" % (name, last(out), code), code == 0 and want in out,
                  out[-600:])
        code, out = run(exe, ["--update-check", "--update-url=http://127.0.0.1:1/latest.json"], env)
        check("check offline: exit 1 and plain words (%s)" % last(out), code == 1
              and any("Couldn't connect" in l or "didn't answer in time" in l for l in lines(out)), out[-600:])

        # the start's own check, in the real game on its front menu
        t1 = time.time()
        code, out = run(exe, ["--update-menu", "--update-patience=3", "--update-url=" + base + "/slow.json"], env)
        ls = lines(out)
        print("\n".join("      " + l for l in ls))
        frame = [l for l in ls if "longest frame" in l]
        ms = int(frame[0].rsplit(": ", 1)[1].split(" ")[0]) if frame else 99999
        check("start check, GitHub silent: the front menu is up, nothing shows, the check gives up quietly after 3 s, "
              "and no frame waited for it (longest %d ms; run %.0f s)" % (ms, time.time() - t1),
              code == 0 and frame and "the front menu is up; it offers: nothing (hidden)" in frame[0] and ms < 1000
              and any("state error: The download site didn't answer in time" in l for l in ls), out[-900:])
        code, out = run(exe, ["--update-menu", "--update-url=" + base + "/good.json"], env)
        ls = lines(out)
        frame = [l for l in ls if "longest frame" in l]
        check("start check, a newer release: the front menu offers '%s'" % (
            frame[0].split("it offers: ", 1)[1].split(" / ")[0] if frame else "-"),
            code == 0 and frame and "it offers: UPDATE / One press" in frame[0], out[-900:])
        code, out = run(exe, ["--update-menu", "--update-url=" + base + "/same.json"], env,
                         engine=["--frostbreak-updated"])
        frame = [l for l in lines(out) if "longest frame" in l]
        check("start check, just updated (a windowed restart's --frostbreak-updated, before the --) and up to date: "
              "the front menu says '%s'" % (frame[0].split("it offers: ", 1)[1].split(";")[0] if frame else "-"),
              code == 0 and frame and ("it offers: (no button) / You're on the new version now (build %d)." % old_n) in frame[0], out[-900:])

        # 4. failures leave the game as it was
        failures = [
            ("no network", "http://127.0.0.1:1/latest.json", "", []),
            ("download cut short", base + "/cut.json", "", []),
            ("download stalls (a slow server)", base + "/stall.json", "nothing came for 3 s", ["--update-patience=3"]),
            ("size doesn't match", base + "/size.json", "wrong size", []),
            ("checksum doesn't match", base + "/sha.json", "The download is damaged", []),
            ("not a zip", base + "/junk.json", "isn't a zip", []),
            ("no Frostbreak.exe in it", base + "/nobin.json", "doesn't have Frostbreak.exe", []),
            ("file missing (404)", base + "/gone.json", "answered 404", []),
            ("download cut short, through curl.exe", base + "/cut.json", "", ["--update-curl"]),
        ]
        for name, url, words, extra in failures:
            exe = fresh_game(scratch, "fail")
            folder = os.path.dirname(exe)
            before = snapshot(folder)
            t1 = time.time()
            code, out = run(exe, ["--update-now", "--update-url=" + url] + extra, env)
            secs = time.time() - t1
            said = last(out)
            after = snapshot(folder)
            code2, out2 = run(exe, ["--update-check", "--update-url=" + base + "/good.json"], env)
            still = code2 == 0 and ("build %d" % old_n) in (lines(out2)[:1] or [""])[0]
            check("fails cleanly, %s: exit %d in %.0f s, '%s'; the folder as it was (%d files), OLD still runs" % (
                name, code, secs, said, len(after)),
                code == 1 and (words in out if words else any(w in out for w in [
                    "cut short", "dropped", "wrong size", "Couldn't connect", "didn't answer in time"]))
                and before == after and still,
                "changed: %s / %s" % (sorted(set(before.items()) ^ set(after.items()))[:4], out[-700:]))

        # a folder Frostbreak may not write in (as in Program Files): Windows' own permissions say no
        exe = fresh_game(scratch, "readonly")
        folder = os.path.dirname(exe)
        before = snapshot(folder)
        who = os.environ.get("USERNAME", "")
        subprocess.run(["icacls", folder, "/deny", who + ":(WD,AD)"], capture_output=True)
        try:
            code, out = run(exe, ["--update-now", "--update-url=" + base + "/good.json"], env)
        finally:
            subprocess.run(["icacls", folder, "/remove:d", who], capture_output=True)
        check("fails cleanly, a folder it may not write in: exit %d, '%s'; the folder as it was" % (code, last(out)),
              code == 1 and "isn't allowed to write in its folder" in out and snapshot(folder) == before, out[-600:])

        # 5. installs: as a person would from the front menu, then headless three ways
        for name, args in [("from the front menu's UPDATE", ["--update-menu=press", "--update-url=" + base + "/good.json"]),
                           ("headless, HTTPRequest", ["--update-now", "--update-url=" + base + "/good.json"]),
                           ("headless, curl.exe", ["--update-now", "--update-curl", "--update-url=" + base + "/good.json"]),
                           ("headless, only the build file's checksum", ["--update-now",
                                                                         "--update-url=" + base + "/nodigest.json"])]:
            exe = fresh_game(scratch, "install")
            folder = os.path.dirname(exe)
            t1 = time.time()
            code, out = run(exe, args, env)
            ls = lines(out)
            print("\n".join("      " + l for l in ls))
            olds = [os.path.join(folder, n + ".old") for n in names] + [os.path.join(folder, ".frostbreak-update")]
            gone = wait_gone(olds)
            time.sleep(1.0)
            code2, out2 = run(exe, ["--update-check", "--update-url=" + base + "/good.json"], env)
            ls2 = lines(out2)
            readme = open(os.path.join(folder, "README.txt"), "rb").read()
            files = sorted(os.listdir(folder))
            check("installs (%s): exit %d in %.0f s; NEW started by itself and deleted the .old files (%s); "
                  "the folder: %s" % (name, code, time.time() - t1, gone, ", ".join(files)),
                  code == 0 and any("installed" in l for l in ls) and gone
                  and files == sorted(names + UNINSTALLER), out[-800:])
            check("installs (%s): Frostbreak.exe is now NEW (%s), up to date against the release, README.txt NEW's" % (
                name, (ls2[:1] or ["-"])[0].replace("update: ", "")),
                code2 == 0 and ("build %d" % new_n) in (ls2[:1] or [""])[0]
                and any("verdict same, state none" in l for l in ls2)
                and b"NEW build's README" in readme
                and open(os.path.join(folder, UNINSTALLER[1]), "rb").read() == b"the installer's own" and sha256(exe) == sha256(os.path.join(new_dir, EXE)),
                out2[-600:])
        check("--update-now with nothing to install (NEW against its own release): exit 2",
              run(exe, ["--update-now", "--update-url=" + base + "/good.json"], env)[0] == 2)
        check("the installer in the release was never fetched", not any(SETUP in h[0] for h in site.hits))

        # 6. online: an exported game and the checkout, each way round (NEW's commit is made up; the rules are the same)
        here = [godot, "--path", ROOT]
        new_exe = [os.path.join(new_dir, EXE)]
        for what, host, client in [("NEW joins a host running from the checkout", here, new_exe),
                                   ("a game from the checkout joins NEW", new_exe, here)]:
            got_in, log = joins(host, client, port + 1, env, scratch)
            print("\n".join("      " + l for l in log.splitlines()
                            if "joining" in l or "hosting" in l or " ok (" in l or "refused" in l))
            check("online: " + what, got_in, log[-900:])

        check("the settings file and the play log in the user folder are untouched", all(
            sha256(os.path.join(user, p)) == h for p, h in keep.items()))
        agents = {h[1] for h in site.hits}
        heads = set()
        for h in site.hits:
            heads |= set(k.lower() for k in h[2])
        check("all %d requests of the run (Godot's and curl.exe's) said User-Agent %s and nothing else about the player "
              "(headers %s)" % (len(site.hits), ", ".join(sorted(agents)), ", ".join(sorted(heads))),
              agents == {"Frostbreak-updater"}
              and heads <= {"host", "user-agent", "accept", "accept-encoding", "connection", "content-length"})
    finally:
        httpd.shutdown()
        shutil.rmtree(os.path.join(scratch, "runs"), ignore_errors=True)
    print("ALL PASS" if fails == 0 else "FAILED: %d check(s)" % fails)
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
