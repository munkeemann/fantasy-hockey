"""Portraits for the design page (docs/design/portraits/<look>.webp): every skater and goalie, drawn by the page's own
3D viewer in a headless Chrome or Edge, on a clear background.

Run after a body is added or rebuilt:  python tools/design_portraits.py [look ...]     (no look: all of them)
Needs Pillow, and Chrome or Edge (CHROME can name the program). The PC's own network only; three.js comes from the CDN.
"""
import base64
import http.server
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "design" / "portraits"

PAGE = """<!DOCTYPE html><meta charset="utf-8">%(importmap)s<div id="box" style="width:420px;height:480px"></div>
<script>%(viewer)s</script>
<script>
const files = %(files)s, send = (name, body) => fetch('http://127.0.0.1:%(port)d/' + name, { method: 'POST', mode: 'no-cors', body });
(async () => {
  for (const look of %(looks)s) {
    let msg;
    try {
      const v = await FBV.open(document.getElementById('box'), { look, team: look.startsWith('green') ? 1 : 0, offscreen: true, at: .35,
        start: look.endsWith('goalie') ? 'goalie_stance' : 'skate_glide', asset: p => files[p] });
      msg = v.picture(); v.close();
    } catch (e) { msg = 'ERR ' + e; }
    await send(look, msg);
  }
  await send('done', 'done');
})();
</script>"""


def browser():
    spots = [os.environ.get("CHROME", "")]
    for base in (os.environ.get("ProgramFiles", ""), os.environ.get("ProgramFiles(x86)", "")):
        spots += [base + "/Google/Chrome/Application/chrome.exe", base + "/Microsoft/Edge/Application/msedge.exe"]
    spots += [shutil.which(n) or "" for n in ("google-chrome", "chromium", "chrome", "msedge")]
    for s in spots:
        if s and Path(s).is_file():
            return s
    sys.exit("No Chrome or Edge found: set CHROME to its path.")


def main():
    looks = sys.argv[1:] or sorted(p.stem for p in (ROOT / "assets" / "skaters_original").glob("*.glb"))
    OUT.mkdir(parents=True, exist_ok=True)
    done, bad = threading.Event(), []

    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, *a):
            pass

        def do_POST(self):
            body = self.rfile.read(int(self.headers["Content-Length"])).decode()
            look = self.path.rsplit("/", 1)[-1]
            if look == "done":
                done.set()
            elif look not in looks or not body.startswith("data:image/png"):
                bad.append(look)
                print("FAIL ", look, body[:200])
            else:
                im = Image.open(io.BytesIO(base64.b64decode(body.split(",", 1)[1]))).convert("RGBA")
                im = im.crop(im.getbbox())
                im.thumbnail((360, 400), Image.LANCZOS)
                im.save(OUT / (look + ".webp"), quality=86, method=6)
                print("ok   ", look, im.size, flush=True)
            self.send_response(204)
            self.end_headers()

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as home:
        # The models go inside the page: some antivirus programs stall a GLB over plain local http.
        def data(path, kind):
            return "data:%s;base64,%s" % (kind, base64.b64encode(path.read_bytes()).decode())
        skaters, files = ROOT / "assets" / "skaters_original", {}
        for look in looks:
            team = int(look.startswith("greenskins"))
            files["assets/skaters_original/%s.glb" % look] = data(skaters / (look + ".glb"), "model/gltf-binary")
            files["assets/skaters_original/%s_team%d.jpg" % (look, team)] = data(skaters / ("%s_team%d.jpg" % (look, team)), "image/jpeg")
        page = Path(home) / "portraits.html"
        design = (ROOT / "docs" / "design" / "index.html").read_text(encoding="utf-8")
        importmap = design[design.index('<script type="importmap">'):].split("</script>")[0] + "</script>"
        page.write_text(PAGE % {"importmap": importmap, "viewer": (ROOT / "docs" / "design" / "viewer.js").read_text(encoding="utf-8"),
                                "files": json.dumps(files), "looks": json.dumps(looks), "port": server.server_port}, encoding="utf-8")
        p = subprocess.Popen([browser(), "--headless=new", "--no-first-run", "--user-data-dir=" + home + "/chrome", "--use-angle=swiftshader",
                              "--enable-unsafe-swiftshader", "--window-size=900,700",
                              page.as_uri()],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        ok = done.wait(60 + 20 * len(looks))
        p.terminate()
        p.wait(20)
    server.shutdown()
    print("ALL DONE" if ok and not bad else "NOT FINISHED")
    sys.exit(0 if ok and not bad else 1)


if __name__ == "__main__":
    main()
