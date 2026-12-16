"""The design page with saving on (design.bat starts this): http://127.0.0.1:8532/docs/design/index.html

A page opened as a file can't write to disk, so this small server, on this PC only, hands out the project's files and
saves two things the page sends, both in the project folder and out of git:
    sound_picks.json      the favourite sounds; the game plays them (scripts/sound_picks.gd), a running one too
    design_answers.json   the answers on the Decisions part, for Claude to read

    python tools/design_server.py [--port=8532] [--no-open] [--dir=FOLDER to save in]
"""
import http.server
import json
import os
import re
import sys
import urllib.request
import webbrowser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
opt = dict(a.lstrip("-").split("=", 1) if "=" in a else (a.lstrip("-"), "1") for a in sys.argv[1:])
PORT = int(opt.get("port", 8532))
SAVE = Path(opt.get("dir", ROOT))
HOSTS = {"127.0.0.1:%d" % PORT, "localhost:%d" % PORT}
FILES = {"sounds": "sound_picks.json", "answers": "design_answers.json"}
PAGE = "http://127.0.0.1:%d/docs/design/index.html" % PORT


def clean(what, d):
    """Only what the page is meant to save, or ValueError."""
    if not isinstance(d, dict):
        raise ValueError("not an object")
    if what == "answers":
        ok = {}
        for k, v in d.items():
            if re.fullmatch(r"q[0-9a-z]{1,12}", k) and isinstance(v, dict):
                ok[k] = {f: str(v[f])[:4000] for f in ("a", "n", "q") if v.get(f)}
        return ok
    sfx = {k: v for k, v in dict(d.get("sfx") or {}).items() if re.fullmatch(r"\w{1,40}", k) and v in (1, 2, 3, 4)}
    out = {"sfx": sfx, "voices_off": sorted({f for f in d.get("voices_off") or [] if re.fullmatch(r"[\w.-]{1,120}", str(f))})}
    if d.get("music") in (1, 2, 3, 4, 5):
        out["music"], out["music_at"] = d["music"], int(d.get("music_at") or 0)
    return out


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a):
        super().__init__(*a, directory=str(ROOT))

    def log_message(self, *a):
        pass

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def reply(self, code, d):
        body = json.dumps(d).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def what(self):
        # Another site's page must not read or write here: its Host or Origin gives it away.
        origin = self.headers.get("Origin")
        if self.headers.get("Host") not in HOSTS or (origin and origin.replace("http://", "") not in HOSTS):
            return None
        return FILES.get(self.path[6:]) and self.path[6:] if self.path.startswith("/save/") else ""

    def do_GET(self):
        w = self.what()
        if w is None or "/." in self.path:
            return self.reply(403, {"error": "this PC only"})
        if not w:
            return super().do_GET()
        f = SAVE / FILES[w]
        try:
            self.reply(200, json.loads(f.read_text(encoding="utf-8")) if f.exists() else {})
        except ValueError:
            self.reply(200, {})

    def do_POST(self):
        w = self.what()
        n = int(self.headers.get("Content-Length") or 0)
        if not w or n > 500000 or not (self.headers.get("Content-Type") or "").startswith("application/json"):
            return self.reply(403, {"error": "refused"})
        try:
            d = clean(w, json.loads(self.rfile.read(n)))
        except (ValueError, TypeError) as e:
            return self.reply(400, {"error": str(e)})
        f = SAVE / FILES[w]
        tmp = f.with_suffix(".tmp")
        tmp.write_text(json.dumps(d, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
        os.replace(tmp, f)
        print("saved", FILES[w], flush=True)
        self.reply(200, d)


def running():
    try:
        with urllib.request.urlopen("http://127.0.0.1:%d/save/sounds" % PORT, timeout=2) as r:
            return r.status == 200
    except OSError:
        return False


def main():
    show = "no-open" not in opt
    if running():
        print("It is already running; opening the page.")
        if show:
            webbrowser.open(PAGE)
        return
    server = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    print("The design page is at " + PAGE)
    print("What you pick there is saved while this window is open. Close it when you're done.", flush=True)
    if show:
        webbrowser.open(PAGE)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
