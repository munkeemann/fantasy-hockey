"""Makes the JPEGs inside a .glb readable by Godot 4.7 (#102).

Blender 5.3's glTF exporter writes an ICC colour profile (an APP2 block) into every JPEG it embeds, and Godot 4.7's
JPEG loader refuses those pictures (the skater comes in untextured, white). This turns each APP2 block into a comment
block of the same length, so nothing else in the file moves:

    python tools/skaters/glb_jpeg_fix.py assets/skaters/<look>.glb [...]

build_all.py runs it after every build; a file built by Blender 5.2 has no APP2 and is left as it was.
"""
import json, struct, sys


def fix(path):
    b = bytearray(open(path, "rb").read())
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(bytes(b[20:20 + n]))
    base = 20 + n + 8
    changed = 0
    for im in j.get("images", []):
        if im.get("mimeType") != "image/jpeg" or "bufferView" not in im:
            continue
        bv = j["bufferViews"][im["bufferView"]]
        i = base + bv.get("byteOffset", 0) + 2
        end = i - 2 + bv["byteLength"]
        while i < end - 4 and b[i] == 0xFF and b[i + 1] != 0xDA:
            seg = struct.unpack(">H", bytes(b[i + 2:i + 4]))[0]
            if b[i + 1] == 0xE2:
                b[i + 1] = 0xFE
                changed += 1
            i += 2 + seg
    if changed:
        open(path, "wb").write(bytes(b))
    return changed


if __name__ == "__main__":
    for p in sys.argv[1:]:
        print("JPEGFIX %s: %d colour profile block(s) made comments" % (p, fix(p)))
