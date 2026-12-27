"""How much of the net each goalie covers as built (#102; the measurement #11 made by hand).

    $BLENDER -b --factory-startup --python tools/skaters/goalie_cover.py -- <out.json> [look ...]

Background Blender: loads the look's model (skater_files.py), poses it in goalie_stance (its first frame) and goalie_butterfly
(its last), and writes every triangle of the body and the gear seen straight on (x across, z up, metres, the goalie's
middle at x 0) to <out.json>. `python tools/skaters/goalie_cover.py --report <out.json>` (plain Python with Pillow)
then fills them in over the net's mouth (Rink.NET_W x NET_H, read from scripts/sim/rink.gd) with the goalie standing on
its goal line, and prints for each look and pose: the share of the mouth left open, the top of the head against the
crossbar, the width at the ice, and the box (half width x height, as in goalie.gd) that covers as much below its top.
"""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def rink_net():
    src = open(os.path.join(ROOT, "scripts", "sim", "rink.gd"), encoding="utf-8").read()
    w = float(re.search(r"^const NET_W := ([\d.]+)", src, re.M).group(1))
    h = float(re.search(r"^const NET_H := ([\d.]+)", src, re.M).group(1))
    return w, h


def blender_main(argv):
    import bpy
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from skater_files import skater_file
    out = argv[0]
    looks = argv[1:] or ["realm_goalie", "greenskins_goalie"]
    res = {}
    for look in looks:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=skater_file(look))
        arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        # the body and the gear; not the bare helper sphere the source files carry (no material, never drawn)
        meshes = [o for o in bpy.data.objects if o.type == "MESH" and len(o.data.materials) > 0]
        res[look] = {}
        for clip, at_end in (("goalie_stance", False), ("goalie_butterfly", True)):
            act = next(a for a in bpy.data.actions if a.name == clip or a.name.startswith(clip + "_") and "save" not in a.name
                       or a.name.split("|")[-1] == clip)
            if arm.animation_data is None:
                arm.animation_data_create()
            for t in arm.animation_data.nla_tracks:
                t.mute = True
            arm.animation_data.action = act
            f0, f1 = act.frame_range
            bpy.context.scene.frame_set(int(f1 if at_end else f0))
            dg = bpy.context.evaluated_depsgraph_get()
            tris = []
            for o in meshes:
                ev = o.evaluated_get(dg)
                me = ev.to_mesh()
                me.calc_loop_triangles()
                mw = ev.matrix_world
                vs = [mw @ v.co for v in me.vertices]
                for lt in me.loop_triangles:
                    tris.append([[round(vs[i].x, 4), round(vs[i].z, 4)] for i in lt.vertices])
                ev.to_mesh_clear()
            res[look][clip] = tris
    json.dump(res, open(out, "w"))
    print("wrote", out)


def report(path):
    from PIL import Image, ImageDraw
    nw, nh = rink_net()
    data = json.load(open(path))
    px = 100                      # pixels a metre
    W, H = int(nw * px), int(nh * px)
    for look, poses in data.items():
        for clip, tris in poses.items():
            xs = [p[0] for t in tris for p in t]
            mid = (min(xs) + max(xs)) * 0.5
            top = max(p[1] for t in tris for p in t)
            big = Image.new("L", (int(8 * px), int(4 * px)), 0)
            d = ImageDraw.Draw(big)
            for t in tris:
                d.polygon([((p[0] - mid + 4) * px, (4 - p[1]) * px) for p in t], fill=255)
            mouth = big.crop((int((4 - nw / 2) * px), int((4 - nh) * px), int((4 + nw / 2) * px), int(4 * px)))
            cov = sum(1 for v in mouth.getdata() if v) / float(W * H)
            row = big.crop((0, int((4 - 0.15) * px), big.size[0], int(4 * px)))
            cols = [x for x in range(row.size[0]) if any(row.getpixel((x, y)) for y in range(row.size[1]))]
            ice_w = (max(cols) - min(cols)) / px if cols else 0.0
            box_h = min(top, nh)
            half = cov * W * H / px / px / (2.0 * box_h)
            print("%-18s %-17s open %4.1f%%  head %.2f m (%.2f x the bar)  %.2f m wide at the ice  box %.2f x %.2f" % (
                look, clip, (1 - cov) * 100, top, top / nh, ice_w, half, top))


if __name__ == "__main__":
    if "--report" in sys.argv:
        report(sys.argv[sys.argv.index("--report") + 1])
    else:
        blender_main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
