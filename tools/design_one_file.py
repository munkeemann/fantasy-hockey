"""Packs the design page (docs/design/) and what it shows into one HTML file to send to people (#320, the owner: "is there a
way i can make the design html one shareable page?", "Make one file instead").

    python tools/design_one_file.py [--offline] [--out=FILE]        (needs numpy and Pillow, and the internet)

Writes build/frostbreak_design.html: the text as it is in this checkout, the pictures (WebP, at most 1280 wide), three.js and
the fonts, small enough to email. The 3D skaters and props come from GitHub when one is opened. --offline writes
build/frostbreak_design_offline.html, with those inside too (three times the size). Sounds are too big for either (about 47 MB)
and play from GitHub. It is a copy: it doesn't follow the document, and says on its foot the day it was made. The picking of sounds and
the Decisions part, which are for the owner, are left out of it.

Models are made smaller on the way: the body's own texture goes (the page always puts a team's on), the others are halved,
normals, weights, texture coordinates and turns take fewer bytes (KHR_mesh_quantization, which three.js reads), and all is gzipped.
docs/design/app.js reads the pack (window.FBPACK)."""
import base64
import datetime
import gzip
import io
import json
import os
import re
import struct
import sys
import urllib.request

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CDN = "https://cdn.jsdelivr.net/npm/three@%s/"
UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36"}
WIDE = 1280
TYPES = {"f4": 5126, "u2": 5123, "u1": 5121, "i1": 5120}
KINDS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
BACK = {5126: "<f4", 5123: "<u2", 5121: "u1", 5125: "<u4", 5122: "<i2", 5120: "i1"}


def path(p):
    return os.path.join(ROOT, p)


def text(p):
    with open(path(p), encoding="utf-8") as f:
        return f.read()


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return r.read()


def webp(data, wide, quality):
    im = Image.open(io.BytesIO(data))
    im = im.convert("RGBA" if "A" in im.getbands() or "transparency" in im.info else "RGB")
    if im.width > wide:
        im = im.resize((wide, round(im.height * wide / im.width)), Image.LANCZOS)
    out = io.BytesIO()
    im.save(out, "WEBP", quality=quality, method=6)
    return out.getvalue()


def model(data, skater):
    """A .glb made smaller."""
    n = struct.unpack("<I", data[12:16])[0]
    j = json.loads(data[20:20 + n])
    blob = data[20 + n + 8:]
    views = j["bufferViews"]

    def raw(v):
        at = views[v].get("byteOffset", 0)
        return blob[at:at + views[v]["byteLength"]]

    def read(a):
        a = j["accessors"][a]
        if "sparse" in a or "bufferView" not in a:
            return None
        v = views[a["bufferView"]]
        t, k = np.dtype(BACK[a["componentType"]]), KINDS[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = v.get("byteStride", t.itemsize * k)
        if step == t.itemsize * k:
            return np.frombuffer(blob, t, a["count"] * k, at).reshape(-1, k)
        rows = np.lib.stride_tricks.as_strided(np.frombuffer(blob, "u1", offset=at), (a["count"], t.itemsize * k), (step, 1))
        return np.frombuffer(rows.tobytes(), t).reshape(-1, k)

    out, new = bytearray(), []

    def add(b, **more):
        while len(out) % 4:
            out.append(0)
        new.append(dict({"buffer": 0, "byteOffset": len(out), "byteLength": len(b)}, **more))
        out.extend(b)
        return len(new) - 1

    small = {}
    for mesh in j.get("meshes", []):
        for p in mesh["primitives"]:
            for name, a in p["attributes"].items():
                if name in ("NORMAL", "WEIGHTS_0") or name == "TEXCOORD_0":
                    small[a] = name
    for anim in j.get("animations", []):
        for c in anim["channels"]:
            if c["target"]["path"] == "rotation":
                small[anim["samplers"][c["sampler"]]["output"]] = "TURN"
    for i, a in enumerate(j["accessors"]):
        d = read(i)
        if d is None:
            sys.exit("design_one_file: a model with sparse data: not handled")
        kind, more = small.get(i), {}
        if kind and a["componentType"] == 5126:
            if kind == "NORMAL":
                d = np.pad(np.round(np.clip(d, -1, 1) * 127).astype("i1"), ((0, 0), (0, 1)))
                a.update(componentType=5120, normalized=True)
                more["byteStride"] = 4
            elif kind == "WEIGHTS_0":
                w = np.round(d * 255)
                w[np.arange(len(w)), w.argmax(1)] += 255 - w.sum(1)   # (they still add up to one)
                d = w.astype("u1")
                a.update(componentType=5121, normalized=True)
            elif kind == "TURN":
                d = np.round(np.clip(d, -1, 1) * 32767).astype("<i2")
                a.update(componentType=5122, normalized=True)
            elif d.min() >= 0 and d.max() <= 1:
                d = np.round(d * 65535).astype("<u2")
                a.update(componentType=5123, normalized=True)
            a.pop("min", None), a.pop("max", None)
        a["bufferView"] = add(d.tobytes(), **more)
        a.pop("byteOffset", None)
    body = None
    if skater:
        for m in j["materials"]:
            t = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
            if t and not m["name"].startswith("fb_") and body is None:
                body = j["textures"][t["index"]]["source"]
    for i, im in enumerate(j.get("images", [])):
        src = raw(im["bufferView"])
        w = Image.open(io.BytesIO(src)).width
        im["bufferView"] = add(webp(src, 16 if i == body else max(w // 2, 256), 76))
        im["mimeType"] = "image/webp"
    j["bufferViews"], j["buffers"] = new, [{"byteLength": len(out)}]
    for key in ("extensionsUsed", "extensionsRequired"):
        j[key] = sorted(set(j.get(key, [])) | {"KHR_mesh_quantization"})
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    out += b"\0" * (-len(out) % 4)
    glb = struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(out)) + struct.pack("<II", len(js), 0x4E4F534A) + js \
        + struct.pack("<II", len(out), 0x004E4942) + bytes(out)
    return gzip.compress(glb, 9)


def three():
    """The import map: three.js and the two add-ons viewer.js uses, as data: addresses."""
    page = text("docs/design/index.html")
    ver = re.search(r"three@([\d.]+)/", page).group(1)
    want = {"three": "build/three.module.min.js", "three/addons/loaders/GLTFLoader.js": "examples/jsm/loaders/GLTFLoader.js",
            "three/addons/controls/OrbitControls.js": "examples/jsm/controls/OrbitControls.js",
            "three/addons/utils/BufferGeometryUtils.js": "examples/jsm/utils/BufferGeometryUtils.js"}
    out = {}
    for name, at in want.items():
        js = get(CDN % ver + at).decode()
        js = js.replace("'../utils/BufferGeometryUtils.js'", "'three/addons/utils/BufferGeometryUtils.js'")
        left = re.findall(r"from\s*[\"'](\.[^\"']+)", js)
        if left:
            sys.exit("design_one_file: %s needs %s, which isn't packed" % (name, left))
        out[name] = "data:text/javascript;base64," + base64.b64encode(js.encode()).decode()
    return out


def fonts():
    css = get(re.search(r'href="(https://fonts\.googleapis\.com/[^"]+)"', text("docs/design/index.html")).group(1)
              .replace("&amp;", "&")).decode()
    out = []
    for name, face in re.findall(r"/\* ([\w-]+) \*/\s*(@font-face \{.*?\})", css, re.S):
        if name in ("latin", "latin-ext"):
            url = re.search(r"url\((https://[^)]+)\)", face).group(1)
            out.append(face.replace(url, "data:font/woff2;base64," + base64.b64encode(get(url)).decode()))
    return "\n".join(out)


def main():
    offline = "--offline" in sys.argv
    out = next((a[6:] for a in sys.argv[1:] if a.startswith("--out=")),
               path("build/frostbreak_design%s.html" % ("_offline" if offline else "")))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    classes = sorted(f for f in os.listdir(path("docs/classes")) if f.endswith(".md"))
    texts = {p: text(p) for p in ["docs/GAME_DESIGN.md", "scripts/sim/rink.gd", "docs/sound_board.html",
                                  "assets/audio/voices/voices.json"] + ["docs/classes/" + f for f in classes]}
    js = {f: text("docs/design/" + f) for f in ("parse.js", "diagrams.js", "viewer.js", "sounds.js", "app.js")}
    style = text("docs/design/style.css")
    # What the documents and the page name.
    files, sizes = {}, {}
    for src, where in [(t, os.path.dirname(p)) for p, t in texts.items() if p.endswith(".md")] \
            + [(js["app.js"] + js["diagrams.js"] + style, "docs/design")]:
        for m in re.finditer(r"[\w./-]+\.(?:jpe?g|png|webp|glb)\b", src):
            for p in (m.group(0), os.path.normpath(os.path.join(where, m.group(0))).replace("\\", "/")):
                if re.match(r"(docs|assets)/", p) and os.path.isfile(path(p)):
                    files[p] = None
    looks = sorted(f[:-5] for f in os.listdir(path("docs/design/portraits")) if f.endswith(".webp"))
    named = " ".join(t for p, t in texts.items() if "/classes/" in p) + " realm_goalie greenskins_goalie"
    for look in looks:
        files["docs/design/portraits/%s.webp" % look] = None
        if re.search(r"\b%s\b" % look, named):
            for p in ["assets/skaters_original/%s%s" % (look, x) for x in (".glb", "_team0.jpg", "_team1.jpg")]:
                if os.path.isfile(path(p)):
                    files[p] = None
    pack = {}
    for p in sorted(files):
        if not offline and (p.endswith(".glb") or "_team" in p and p.startswith("assets/")):
            continue
        with open(path(p), "rb") as f:
            data = f.read()
        if p.endswith(".glb"):
            made, kind = model(data, p.startswith("assets/skaters_original/")), "glb"
        elif p.endswith(".webp"):
            made, kind = data, "image/webp"
        else:
            made, kind = webp(data, 768 if "_team" in p else WIDE, 72 if "_team" in p else 74), "image/webp"
        what = "models" if kind == "glb" else ("team colours" if "_team" in p else "pictures")
        sizes[what] = sizes.get(what, 0) + len(made) * 4 // 3
        pack[p] = [kind, base64.b64encode(made).decode()]
    boards = "assets/rink/boards.jpg"
    style = re.sub(r"url\(\.\./\.\./(assets/rink/boards\.jpg)\)", lambda m: "url(data:image/webp;base64,%s)" % pack[boards][1], style)
    today = datetime.date.today()
    body = {"made": "%d %s" % (today.day, today.strftime("%B %Y")), "texts": texts, "files": pack}
    page = text("docs/design/index.html")
    page = re.sub(r"<!-- The design document as a page.*?-->\n", "<!-- Frostbreak's design document, packed into one file by tools/design_one_file.py. -->\n", page, flags=re.S)
    page = re.sub(r'<link rel="preconnect"[^>]*>\n', "", page)
    page = re.sub(r'<link rel="stylesheet" href="https://fonts[^>]*>', lambda m: "<style>" + fonts() + "</style>", page)
    page = page.replace('<link rel="stylesheet" href="style.css">', "<style>" + style + "</style>")
    page = re.sub(r'<script type="importmap">.*?</script>', lambda m: '<script type="importmap">%s</script>' % json.dumps({"imports": three()}), page)
    safe = lambda s: re.sub(r"</(script)", r"<\\/\1", s, flags=re.I)
    data = json.dumps(body, ensure_ascii=False).replace("<", "\\u003c")
    page = page.replace('<script src="parse.js"></script>', '<script type="application/json" id="pack">' + data
                        + '</script>\n<script>window.FBPACK = JSON.parse(document.getElementById("pack").textContent);</script>\n<script src="parse.js"></script>')
    for f, src in js.items():
        page = page.replace('<script src="%s"></script>' % f, "<script>" + safe(src) + "</script>")
    left = re.findall(r'<(?:script|link)[^>]+(?:src|href)="[^"]+"', page[:page.index('id="pack"')]) + re.findall(r'<script src="[^"]+"', page)
    if left:
        sys.exit("design_one_file: still outside the file: %s" % left)
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        f.write(page)
    print("design_one_file: %s, %.1f MB (%d files; %s)" % (out, os.path.getsize(out) / 1e6, len(pack),
                                                       ", ".join("%s %.1f" % (k, v / 1e6) for k, v in sorted(sizes.items()))))


if __name__ == "__main__":
    main()
