"""How deep every skater's stick goes into his body, move by move, as the game draws him (#511).

python tools/skaters/body_check.py [looks ...] [--save=<file.json>] [--against=<file.json>] [--low]
(no looks: every one but the goalies and the low-poly models; --low: those too; --save: the numbers, to compare
with later; --against: prints them beside these)

tools/skaters/body_export.gd plays the moves through SkaterView; background Blender (no window) then skins the body into
each frame and looks where the shaft, from the top hand to just over the blade, is behind the skin: the arms left out
(they hold it), the legs counted apart. Centimetres, the deepest in the move, and the share of its frames over 3 cm.
BODY_FRAMES=1 in the environment: every frame over 3 cm, and how far down the shaft it is.
"""
import json, os, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
DEEP = 0.03            # m: brushing the cloth is nothing
AT_ONCE = 6


def measure(path):
    """(in Blender) one look -> {move: [deepest in the body, share of frames over DEEP, deepest in the legs]}, metres."""
    import numpy as np
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    info = json.load(open(path + ".json"))
    raw = open(path + ".bin", "rb").read()
    at = 0

    def take(kind, n):
        nonlocal at
        a = np.frombuffer(raw, kind, n, at)
        at += n * 4
        return a
    names, par = info["bones"], info["parents"]
    low = [n.lower() for n in names]

    def under(roots):
        s = set(roots)
        for i, p in enumerate(par):        # (parents come first)
            if p in s:
                s.add(i)
        return s
    arm = under(info["arm"].values())
    legs = under(i for i, n in enumerate(low) if ("upleg" in n or "upperleg" in n or "thigh" in n))
    meshes = []
    for m in info["meshes"]:
        n, per = m["verts"], m["per"]
        binds = take("<f4", m["binds"] * 12).reshape(-1, 4, 3)
        v = take("<f4", n * 3).reshape(-1, 3)
        b = take("<i4", n * per).reshape(n, per)
        w = take("<f4", n * per).reshape(n, per)
        ix = take("<i4", m["index"]).reshape(-1, 3)
        to = np.array(m["to"])
        lead = to[b[np.arange(n), w.argmax(1)]]
        isarm = np.isin(lead, list(arm))
        isleg = np.isin(lead, list(legs))
        body = ix[~(isarm | isleg)[ix].any(1)]
        leg = ix[isleg[ix].all(1)]
        meshes.append((binds, v, b, w, to, body, leg))
    nb = len(names)
    out = {}
    for fr in info["frames"]:
        pose = take("<f4", nb * 12).reshape(-1, 4, 3)
        vs, tb, tl, k = [], [], [], 0
        for binds, v, b, w, to, body, leg in meshes:
            P = pose[to]
            # rows are the basis' columns: x' = x @ B + o
            M = np.einsum("nij,njk->nik", binds[:, :3], P[:, :3])
            O = np.einsum("nj,njk->nk", binds[:, 3], P[:, :3]) + P[:, 3]
            r = np.zeros_like(v)
            for i in range(b.shape[1]):
                r += w[:, i:i + 1] * (np.einsum("nj,njk->nk", v, M[b[:, i]]) + O[b[:, i]])
            vs.append(r); tb.append(body + k); tl.append(leg + k)
            k += len(v)
        vs = np.concatenate(vs).tolist()
        got = []
        T, d, fw = (Vector(fr[x]) for x in ("T", "d", "fw"))
        for tris in (tb, tl):
            t = np.concatenate(tris)
            if not len(t):
                got.append(0.0)
                continue
            tree = BVHTree.FromPolygons(vs, t[:, ::-1].tolist())      # (Godot's triangles turn the other way)
            deep, where = 0.0, 0
            for i in range(0, 15):
                q = T + d * (i / 18.0)
                co, no, _, dist = tree.find_nearest(q, 0.4 / fr["m"])
                # behind its nearest skin, with some of him before it and behind it
                if co is not None and (q - co).dot(no) < 0.0 and tree.ray_cast(q, fw, 0.9 / fr["m"])[0] is not None \
                        and tree.ray_cast(q, -fw, 0.9 / fr["m"])[0] is not None:
                    if dist * fr["m"] > deep:
                        deep, where = dist * fr["m"], i
            got.append(deep)
            if os.environ.get("BODY_FRAMES") and deep > DEEP:
                print("DEEP %s %s, frame %d: %.0f cm in the %s, %.0f%% down the shaft" % (info["look"], fr["move"], fr["f"], deep * 100, "legs" if tris is tl else "body", where / 0.18))
        o = out.setdefault(fr["move"], [0.0, 0, 0.0, 0])
        o[0] = max(o[0], got[0]); o[1] += got[0] > DEEP; o[2] = max(o[2], got[1]); o[3] += 1
    lie = [fr for fr in info["frames"] if fr["move"] in ("glide", "stride")]
    import math
    ang = [math.degrees(math.asin(min(1.0, -Vector(f["d"]).normalized().dot(Vector(f["up"]))))) for f in lie]
    return {"weight": info["weight"], "stick": info["stick"], "lie": sum(ang) / len(ang), "moves": {k: [a, b / n, c] for k, (a, b, c, n) in out.items()}}


def main():
    sys.path.insert(0, HERE)
    import build_all as BA
    opts = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--"))
    looks = [a for a in sys.argv[1:] if not a.startswith("--")] or \
        [k for k, x in BA.LOOKS.items() if not x[2] and ("low" in opts or not k.endswith(BA.LOW))]
    godot = os.environ.get("GODOT") or shutil.which("godot")
    tmp = tempfile.mkdtemp(prefix="body_check_")

    def one(some):
        if not some:
            return {}
        subprocess.run([godot, "--headless", "--path", ROOT, "--script", "res://tools/skaters/body_export.gd", "--", "--out=" + tmp.replace("\\", "/"),
                        "--looks=" + ",".join(some)], capture_output=True, creationflags=getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0))
        p = subprocess.run([BA.BLENDER, "-b", "--factory-startup", "--python", os.path.abspath(__file__), "--", "--measure", tmp] + some,
                           capture_output=True, text=True, encoding="utf-8", errors="replace", creationflags=getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0))
        got = {}
        for l in p.stdout.splitlines():
            if l.startswith("DEEP "):
                print(l)
            if l.startswith("MEASURED "):
                got.update(json.loads(l[9:]))
        if len(got) < len(some):
            print("FAILED:", set(some) - set(got), p.stdout[-1500:], p.stderr[-1500:])
        return got
    res = {}
    with ThreadPoolExecutor(AT_ONCE) as pool:
        for r in pool.map(one, [looks[i::AT_ONCE] for i in range(AT_ONCE)]):
            res.update(r)
    shutil.rmtree(tmp, ignore_errors=True)
    if "save" in opts:
        json.dump(res, open(opts["save"], "w"), indent=1, sort_keys=True)
    old = json.load(open(opts["against"])) if "against" in opts else {}
    moves = list(next(iter(res.values()))["moves"]) if res else []
    print("cm in the body (the deepest; * over 3 cm in a third of the move or more)" + ("; before > now" if old else ""))
    print("%-26s %-6s %5s %4s  " % ("", "", "stick", "lie") + " ".join("%-*s" % (max(9, len(m)), m) for m in moves) + "  legs")
    for k in sorted(res, key=lambda k: -max(x[0] for x in res[k]["moves"].values())):
        r = res[k]
        cells = []
        for m in moves:
            a, share, _ = r["moves"][m]
            c = "%.0f%s" % (a * 100, "*" if share >= 1 / 3 else "")
            if k in old and m in old[k]["moves"]:
                c = "%.0f>%s" % (old[k]["moves"][m][0] * 100, c)
            cells.append("%-*s" % (max(9, len(m)), c))
        print("%-26s %-6s %5.2f %3.0f%s " % (k, r["weight"], r["stick"], r["lie"], (" (%.0f)" % old[k]["lie"]) if k in old else " ") + " ".join(cells) +
              "  %.0f" % (100 * max(x[2] for x in r["moves"].values())))
    return 0 if len(res) == len(looks) else 1


if __name__ == "__main__":
    if "--measure" in sys.argv:
        i = sys.argv.index("--measure")
        for look in sys.argv[i + 2:]:
            print("MEASURED " + json.dumps({look: measure(os.path.join(sys.argv[i + 1], look))}), flush=True)
    else:
        sys.exit(main())
