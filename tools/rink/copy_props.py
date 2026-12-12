"""Copies the Spoken Realms models the arena reuses into assets/rink/props/, with their embedded textures made smaller
(they're seen from 30 m and more) so the game stays lean. Needs only Pillow.

    python tools/rink/copy_props.py

brazier.glb    <- spoken-realms/assets/meshy/prop_brazier.glb   (texture 512, on the parapet all round)
tower.glb      <- spoken-realms/assets/meshy/bld_tower.glb      (texture 1024, the four corner towers)
keep.glb       <- spoken-realms/assets/meshy/bld_keep.glb       (texture 1024, behind the -z end: blue roofs)
gatehouse.glb  <- spoken-realms/assets/meshy/bld_gatehouse.glb  (texture 1024, behind the +z end: orange roofs)
"""
import io, json, os, struct, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
SRC = os.path.normpath(os.path.join(ROOT, "..", "..", "spoken-realms", "assets", "meshy"))
if not os.path.isdir(SRC):
    SRC = os.path.join(os.path.expanduser("~"), "Vibe code", "spoken-realms", "assets", "meshy")
OUT = os.path.join(ROOT, "assets", "rink", "props")

PROPS = {"brazier": ("prop_brazier.glb", 512), "tower": ("bld_tower.glb", 1024), "keep": ("bld_keep.glb", 1024),
         "gatehouse": ("bld_gatehouse.glb", 1024)}


def read_glb(path):
    b = open(path, "rb").read()
    magic, ver, total = struct.unpack("<III", b[:12])
    assert magic == 0x46546C67, path
    off = 12
    doc, binc = None, b""
    while off < total:
        ln, kind = struct.unpack("<II", b[off:off + 8])
        chunk = b[off + 8:off + 8 + ln]
        if kind == 0x4E4F534A:
            doc = json.loads(chunk)
        elif kind == 0x004E4942:
            binc = chunk
        off += 8 + ln
    return doc, binc


def write_glb(path, doc, binc):
    js = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    js += b" " * ((4 - len(js) % 4) % 4)
    binc += b"\0" * ((4 - len(binc) % 4) % 4)
    total = 12 + 8 + len(js) + 8 + len(binc)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(binc), 0x004E4942) + binc)


def shrink(doc, binc, size):
    """Rebuilds the binary chunk with every embedded image scaled to at most `size` (JPEG when it has no alpha)."""
    views = doc["bufferViews"]
    new_images = {}
    for i, im in enumerate(doc.get("images", [])):
        if "bufferView" not in im:
            continue
        bv = views[im["bufferView"]]
        data = binc[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]
        pic = Image.open(io.BytesIO(data))
        pic.load()
        if max(pic.size) > size:
            pic = pic.resize((size, size * pic.size[1] // pic.size[0]), Image.LANCZOS)
        buf = io.BytesIO()
        has_alpha = pic.mode in ("RGBA", "LA") and pic.getchannel("A").getextrema()[0] < 250
        if has_alpha:
            pic.save(buf, "PNG", optimize=True)
            im["mimeType"] = "image/png"
        else:
            pic.convert("RGB").save(buf, "JPEG", quality=88, optimize=True)
            im["mimeType"] = "image/jpeg"
        new_images[im["bufferView"]] = buf.getvalue()
    out = bytearray()
    for vi, bv in enumerate(views):
        data = new_images.get(vi)
        if data is None:
            data = binc[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]
        out += b"\0" * ((4 - len(out) % 4) % 4)
        bv["byteOffset"] = len(out)
        bv["byteLength"] = len(data)
        bv.pop("byteStride", None) if vi in new_images else None
        out += data
    doc["buffers"] = [{"byteLength": len(out)}]
    return doc, bytes(out)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (src, size) in PROPS.items():
        doc, binc = read_glb(os.path.join(SRC, src))
        doc, binc = shrink(doc, binc, size)
        dst = os.path.join(OUT, name + ".glb")
        write_glb(dst, doc, binc)
        print("%-10s %6d KB  <- %s" % (name, os.path.getsize(dst) // 1024, src))


if __name__ == "__main__":
    main()
