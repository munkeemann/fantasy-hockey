"""A small collector of shared match logs (#555): what the game's scripts/log_share.gd posts to when its address says
"collector https://...". This one is for testing on this PC and shows exactly what a real one must do; the design is in
docs/launch/log-collection.md. It only takes files. Nothing can be read back or listed through it.

    python tools/log_collector.py --check          the whole way: a collector on 127.0.0.1, the game's own code posts to it
    python tools/log_collector.py --dir=PATH       runs one on 127.0.0.1 (--port=8765), files into PATH

What it checks: the path, the size, the name's shape, that the body is gzip of JSON lines beginning with a session line
and stays under OPEN_MAX when opened, and how many files an install and everybody sends a day. It keeps no address.
"""
import http.server
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
import time
import zlib

BODY_MAX = 8_000_000            # LogShare.PART_MAX
OPEN_MAX = 200_000_000          # bytes once opened: a small file can't fill the disk or the memory
A_DAY = 200                     # files a day from one install
A_DAY_ALL = 5000                # ... and from everybody
NAME = re.compile(r"^\d{4}-\d\d-\d\d_\d\d-\d\d-\d\d_([0-9a-f]{8})_m\d{1,5}(_p\d{1,3}of\d{1,3})?\.jsonl\.gz$")


def good_log(data):
    """Whether the bytes are a match log: gzip, not too big once opened, JSON lines, the session's first."""
    d = zlib.decompressobj(31)
    first, size, chunk = b"", 0, data
    try:
        while chunk:
            part = d.decompress(chunk, 1 << 20)
            size += len(part)
            if size > OPEN_MAX:
                return False
            if b"\n" not in first:
                first += part
            chunk = d.unconsumed_tail
            if not part and not chunk:
                break
        return d.eof and json.loads(first.split(b"\n")[0]).get("kind") == "session"
    except (zlib.error, ValueError, AttributeError):
        return False


def make(folder, port, a_day=A_DAY):
    count, day, lock = {}, [""], threading.Lock()

    class Collector(http.server.BaseHTTPRequestHandler):
        timeout = 30

        def answer(self, code):
            self.send_response(code)
            self.send_header("Content-Length", "0")
            self.send_header("Connection", "close")
            self.end_headers()
            self.close_connection = True

        def do_GET(self):
            self.answer(404)

        def do_POST(self):
            m = NAME.match(self.headers.get("X-Frostbreak-File", ""))
            size = self.headers.get("Content-Length", "")
            if self.path != "/logs":
                return self.answer(404)
            if not m or not size.isdigit():
                return self.answer(400)
            if int(size) > BODY_MAX:
                return self.answer(413)
            with lock:
                now = time.strftime("%Y-%m-%d")
                if day[0] != now:
                    day[0] = now
                    count.clear()
                if count.get(m[1], 0) >= a_day or sum(count.values()) >= A_DAY_ALL:
                    return self.answer(429)     # (the game keeps it and tries again next launch)
                count[m[1]] = count.get(m[1], 0) + 1
            data = self.rfile.read(int(size))
            if not good_log(data):
                return self.answer(422)
            try:
                with open(os.path.join(folder, m[0]), "xb") as f:
                    f.write(data)
            except FileExistsError:
                pass                            # (sent twice: the first one stays)
            self.answer(204)

        def log_message(self, *a):
            pass                                # (no addresses in a log)

    return http.server.ThreadingHTTPServer(("127.0.0.1", port), Collector)


def check():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    godot = os.environ.get("GODOT")
    if not godot:
        sys.exit("set GODOT to the console Godot 4.7.1")
    bad = 0
    with tempfile.TemporaryDirectory() as folder:
        srv = make(folder, 0, 3)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        r = subprocess.run([godot, "--headless", "--path", root, "--script", "res://tools/log_send_check.gd", "--",
                            "--port=%d" % srv.server_address[1]], capture_output=True, text=True, timeout=120)
        print("\n".join(l for l in r.stdout.splitlines() if l.startswith(("ok", "FAIL"))))
        bad += r.stdout.count("FAIL") + (0 if "log_send_check: done" in r.stdout else 1)
        got = sorted(os.listdir(folder))
        good = len(got) == 2 and all(good_log(open(os.path.join(folder, g), "rb").read()) for g in got)
        print("%s the collector has the two good files and not the broken one: %s" % ("ok  " if good else "FAIL", got))
        bad += not good
        srv.shutdown()
    print("log_collector: ALL PASS" if not bad else "log_collector: %d FAILED" % bad)
    return bad


if __name__ == "__main__":
    opt = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if "--check" in sys.argv:
        sys.exit(1 if check() else 0)
    if "dir" not in opt:
        sys.exit(__doc__)
    os.makedirs(opt["dir"], exist_ok=True)
    s = make(opt["dir"], int(opt.get("port", 8765)))
    print("collecting on 127.0.0.1:%d into the folder given; Ctrl+C stops it" % s.server_address[1])
    s.serve_forever()
