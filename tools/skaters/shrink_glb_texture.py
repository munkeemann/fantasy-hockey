"""Shrinks the pictures inside a .glb to at most N pixels a side, as JPEGs (#122): Meshy's models come with a 2K PNG,
four times what the build keeps (build_skater --tex 1024), and the repo is public. Geometry is left byte for byte.

    python tools/skaters/shrink_glb_texture.py assets/sticks/<model>.glb [...] [--max=1024] [--quality=90]

Needs Pillow. A picture already that small (and a JPEG) is left as it is, so running it twice changes nothing.
"""
import io, json, struct, sys

from PIL import Image


def shrink(path, most=1024, quality=90):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    bin_at = 20 + n
    bn = struct.unpack("<I", b[bin_at:bin_at + 4])[0]
    data = b[bin_at + 8:bin_at + 8 + bn]
    views = j["bufferViews"]
    new = {}
    for im in j.get("images", []):
        v = views[im["bufferView"]]
        raw = data[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]
        pic = Image.open(io.BytesIO(raw))
        if max(pic.size) <= most and im.get("mimeType") == "image/jpeg":
            continue
        k = min(1.0, most / max(pic.size))
        pic = pic.convert("RGB").resize((round(pic.size[0] * k), round(pic.size[1] * k)), Image.LANCZOS)
        out = io.BytesIO()
        pic.save(out, "JPEG", quality=quality)
        new[im["bufferView"]] = out.getvalue()
        im["mimeType"] = "image/jpeg"
        print("SHRINK %s: %s -> %dx%d JPEG, %d -> %d bytes" % (path, "x".join(map(str, Image.open(io.BytesIO(raw)).size)),
                                                              pic.size[0], pic.size[1], len(raw), len(new[im["bufferView"]])))
    if not new:
        print("SHRINK %s: nothing to do" % path)
        return
    # lay the buffer out again in the same order, each view 4-byte aligned
    blob = bytearray()
    for i, v in enumerate(views):
        if v.get("buffer", 0) != 0:
            continue
        chunk = new.get(i, data[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])
        while len(blob) % 4:
            blob.append(0)
        v["byteOffset"] = len(blob)
        v["byteLength"] = len(chunk)
        blob += chunk
    while len(blob) % 4:
        blob.append(0)
    j["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    total = 12 + 8 + len(js) + 8 + len(blob)
    with open(path, "wb") as fh:
        fh.write(b"glTF" + struct.pack("<II", 2, total))
        fh.write(struct.pack("<I", len(js)) + b"JSON" + js)
        fh.write(struct.pack("<I", len(blob)) + b"BIN\x00" + bytes(blob))


if __name__ == "__main__":
    opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    for p in [a for a in sys.argv[1:] if not a.startswith("--")]:
        shrink(p, int(opts.get("max", 1024)), int(opts.get("quality", 90)))
