"""The Dragon-Knight's fire (#439): a real fire simulation baked into a flipbook for the game's fire puffs.

Blender (background, no window) simulates one puff of fire with Mantaflow: a ball of fuel thrown out from a small
sphere for a few frames, burning, rolling up and breaking into smoke. Each frame is rendered (Cycles, orthographic,
emission only) into three numbers per pixel, summed through the volume: the flame, the smoke's density and the heat.
This script then crops them to the puff and packs the 64 frames (SHEET_FRAMES) into two GRID x GRID flipbooks:
  assets/fx/fire_puff.png (1024 px, RGBA): the flame through a deep red - orange - yellow - white-hot ramp (RAMP), its
    cover the flame plus a faint red glow of the hot gas round it; the game blends it (added on the white ice it would wash out).
  assets/fx/smoke_puff.png (512 px, RGBA): the smoke, dark grey-brown, warm where still hot, hidden under the flame;
    the game blends it.
scripts/view/dragon_fire.gd draws every puff with both, the same frame, played over the puff's life. It also writes
assets/fx/scorch.png (256 px, the burnt ice the trail leaves: a soft black-brown blot, ragged at its edge; RGBA).

Free. Run: python tools/make_fire_flipbook.py [--frames-only|--pack-only] [--seed=N]
($BLENDER, else blender on the PATH. Raw frames go to build/fire_frames/, ignored, so --pack-only re-packs for free.)
"""
import math
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
RAW = os.environ.get("FIRE_RAW") or os.path.join(ROOT, "build", "fire_frames")
OUT = os.path.join(ROOT, "assets", "fx", "fire_puff.png")
SMOKE = os.path.join(ROOT, "assets", "fx", "smoke_puff.png")
SCORCH = os.path.join(ROOT, "assets", "fx", "scorch.png")
GRID = 8                # 8 x 8 frames ...
FRAMES = GRID * GRID
CELL = 128              # ... of 128 px: a 1024 px sheet (the smoke's SCELL: 512 px, it is soft)
SCELL = 64
RENDER = 192            # px each frame is rendered at (scaled down to CELL)
SIM_START, SIM_END = 2, 66   # the simulation's frames that become the sheet's (one each)
# the simulation's frames that become the sheet's: from the 5th (before it the fuel is a hollow shell), the last held;
# the flame burns through about the first 24 (0.38 of the sheet)
SHEET_FRAMES = list(range(5, SIM_END + 1)) + [SIM_END] * (FRAMES - (SIM_END - 4))
EMIT_FRAMES = 10        # the fuel flows this many frames, then the puff is on its own


def in_blender():
    import bpy
    import numpy as np
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    seed = int(next((a.split("=")[1] for a in argv if a.startswith("--seed=")), "3"))
    os.makedirs(RAW, exist_ok=True)
    cache = os.path.join(RAW, "cache")
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, SIM_END
    scene.render.fps = 24

    # the domain: 2 m, the puff starting low in it so its roll upward stays in the frame
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=(0.0, 0.0, 1.0))
    dom = bpy.context.object
    dom.name = "Domain"
    mod = dom.modifiers.new("Fluid", "FLUID")
    mod.fluid_type = "DOMAIN"
    ds = mod.domain_settings
    ds.domain_type = "GAS"
    ds.resolution_max = 128
    ds.cache_type = "REPLAY"
    ds.cache_directory = cache
    ds.use_adaptive_domain = False
    ds.vorticity = 0.6
    ds.alpha = -0.2          # smoke a little heavy: the puff rolls rather than shooting up
    ds.beta = 0.5            # heat lifts it, slowly: it billows out as a ball before it rises
    ds.burning_rate = 0.45
    ds.flame_smoke = 0.9
    ds.flame_vorticity = 1.4
    ds.flame_ignition = 1.25
    ds.flame_max_temp = 3.0
    ds.use_dissolve_smoke = True
    ds.dissolve_speed = 34
    ds.use_dissolve_smoke_log = True
    for attr, val in (("use_noise", True), ("noise_scale", 2), ("noise_strength", 1.4), ("noise_pos_scale", 1.6)):
        try:
            setattr(ds, attr, val)
        except (AttributeError, TypeError):
            pass
    # the fuel: a small ball thrown outward and up, flowing EMIT_FRAMES frames, then moved out of the domain
    bpy.ops.mesh.primitive_ico_sphere_add(radius=0.3, subdivisions=3, location=(0.0, 0.0, 0.7))
    em = bpy.context.object
    em.name = "Fuel"
    fm = em.modifiers.new("Fluid", "FLUID")
    fm.fluid_type = "FLOW"
    fs = fm.flow_settings
    fs.flow_type = "BOTH"
    fs.flow_behavior = "INFLOW"
    fs.flow_source = "MESH"
    fs.fuel_amount = 2.2
    fs.temperature = 2.0
    fs.surface_distance = 1.2
    fs.subframes = 2
    fs.use_initial_velocity = True
    fs.velocity_normal = 3.6
    fs.velocity_coord = (0.0, 0.0, 0.5)
    fs.smoke_color = (0.25, 0.25, 0.25)
    try:
        fs.texture_type = "AUTO"
    except (AttributeError, TypeError):
        pass
    # a little lopsided so the billow isn't a perfect ball (seeded)
    import random
    rng = random.Random(seed)
    em.scale = (1.0 + rng.uniform(-0.2, 0.2), 1.0 + rng.uniform(-0.2, 0.2), 1.0 + rng.uniform(-0.2, 0.2))
    em.location = (0.0, 0.0, 0.7)
    em.keyframe_insert("location", frame=1)
    em.keyframe_insert("location", frame=EMIT_FRAMES)
    em.location = (0.0, 0.0, -5.0)
    em.keyframe_insert("location", frame=EMIT_FRAMES + 1)
    for fc in (em.animation_data.action.fcurves if hasattr(em.animation_data.action, "fcurves") else []):
        for k in fc.keyframe_points:
            k.interpolation = "CONSTANT"
    try:
        for layer in em.animation_data.action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for fc in bag.fcurves:
                        for k in fc.keyframe_points:
                            k.interpolation = "CONSTANT"
    except AttributeError:
        pass
    em.hide_render = True

    # the domain's look: emission only, its colour (flame, density, heat), so a render sums each through the volume
    mat = bpy.data.materials.new("FireSum")
    mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    info = nt.nodes.new("ShaderNodeVolumeInfo")
    comb = nt.nodes.new("ShaderNodeCombineColor")
    emis = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(info.outputs["Flame"], comb.inputs[0])
    nt.links.new(info.outputs["Density"], comb.inputs[1])
    nt.links.new(info.outputs["Temperature"], comb.inputs[2])
    nt.links.new(comb.outputs[0], emis.inputs["Color"])
    emis.inputs["Strength"].default_value = 1.0
    nt.links.new(emis.outputs[0], out.inputs["Volume"])
    dom.data.materials.append(mat)

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.0
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (0.0, -6.0, 1.0)
    cam.rotation_euler = (math.pi / 2, 0.0, 0.0)
    scene.camera = cam
    scene.world = bpy.data.worlds.new("Black")
    scene.world.use_nodes = True
    bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)

    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "CYCLES" if "CYCLES" in engines else engines[0]
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.cycles.volume_step_rate = 0.5
    scene.cycles.volume_max_steps = 512
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 4             # (the PC is shared)
    scene.render.resolution_x = scene.render.resolution_y = RENDER
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.image_settings.color_depth = "32"
    for f in range(1, SIM_END + 1):
        scene.frame_set(f)
        if f < SIM_START:
            continue
        path = os.path.join(RAW, "f%03d.exr" % f)
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        px = np.array(img.pixels[:], dtype=np.float32).reshape(RENDER, RENDER, 4)[::-1, :, :3]
        np.save(os.path.join(RAW, "f%03d.npy" % f), px)
        bpy.data.images.remove(img)
        os.remove(path)
        print("FRAME", f, "max flame %.2f density %.2f heat %.2f" % tuple(px.reshape(-1, 3).max(axis=0)))
    print("FRAMES DONE")


# the flame's colours by its strength (0-1): deep red at its thin edges, orange, yellow, a white-hot core
RAMP = [(0.0, (0.45, 0.04, 0.0)), (0.2, (0.8, 0.12, 0.01)), (0.42, (1.0, 0.36, 0.03)), (0.65, (1.0, 0.62, 0.12)),
        (0.85, (1.0, 0.86, 0.45)), (1.0, (1.0, 0.98, 0.85))]


def ramp(x):
    import numpy as np
    out = np.zeros(x.shape + (3,), np.float32)
    for (a, ca), (b, cb) in zip(RAMP, RAMP[1:]):
        m = (x >= a) & (x <= b)
        u = ((x - a) / (b - a))[..., None]
        out[m] = (np.array(ca) * (1 - u) + np.array(cb) * u)[m]
    return out


def pack():
    import numpy as np
    from PIL import Image, ImageFilter
    frames = [np.load(os.path.join(RAW, "f%03d.npy" % f)) for f in SHEET_FRAMES]
    # one exposure for the whole puff, from its brightest frames: the start is bright, the end dim and smoky
    fmax = max(float(np.percentile(fr[..., 0], 99.7)) for fr in frames) or 1.0
    dmax = max(float(np.percentile(fr[..., 1], 99.5)) for fr in frames) or 1.0
    hmax = max(float(np.percentile(fr[..., 2], 99.7)) for fr in frames) or 1.0
    # one square crop round all the flame of the puff's life (the smoke spreads wider and is cut by the cells' soft
    # edge), so the cells are filled rather than mostly black
    seen = np.zeros(frames[0].shape[:2], bool)
    for fr in frames:
        seen |= fr[..., 0] > 0.03 * fmax
    ys, xs = np.nonzero(seen)
    cy, cx = (ys.min() + ys.max()) / 2.0, (xs.min() + xs.max()) / 2.0
    half = max(ys.max() - ys.min(), xs.max() - xs.min()) / 2.0 * 1.08 + 2
    half = min(half, cx, cy, RENDER - cx, RENDER - cy)
    box = (cx - half, cy - half, cx + half, cy + half)
    print("CROP", [round(v) for v in box], "of", RENDER)

    def crop(fr):
        chans = [np.asarray(Image.fromarray(fr[..., c].astype(np.float32), "F").resize(
            (RENDER, RENDER), Image.BICUBIC, box=box)) for c in range(3)]
        return np.clip(np.stack(chans, axis=-1), 0.0, None)
    frames = [crop(fr) for fr in frames]
    fire = np.zeros((GRID * CELL, GRID * CELL, 4), dtype=np.float32)
    smoke = np.zeros((GRID * SCELL, GRID * SCELL, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:RENDER, 0:RENDER].astype(np.float32)
    r = np.hypot(xx - RENDER / 2 + 0.5, yy - RENDER / 2 + 0.5) / (RENDER / 2)
    edge = np.clip((1.0 - r) / 0.12, 0.0, 1.0)    # nothing reaches the cell's edge (no seams on the quad)
    # fine detail the simulation's grid is too coarse for: a few octaves of value noise, rising through the frames like
    # the flame's own tongues, eat into the flame (more at its thin edges, more as it dies), so it breaks into licks
    rng = np.random.default_rng(11)
    detail = []
    for k, amp in ((5, 0.5), (10, 0.3), (20, 0.2)):
        g = rng.random((k * 3 + 1, k + 1)).astype(np.float32)
        detail.append((np.asarray(Image.fromarray((g * 255).astype(np.uint8), "L").resize(
            (RENDER, RENDER * 3), Image.BICUBIC), np.float32) / 255.0, amp))
    for i, fr in enumerate(frames):
        f = (1.0 - np.exp(-3.4 * fr[..., 0] / fmax)) * edge
        rise = int(i * RENDER * 2 / FRAMES)          # the noise climbs two frame-heights over the sheet
        nz = sum(a * d[RENDER * 2 - rise:RENDER * 3 - rise] for d, a in detail)
        life = i / FRAMES
        f = np.clip(f * (0.85 + 0.6 * (nz - 0.5)) - (0.08 + 0.2 * life) * (1.0 - f) * nz, 0.0, 1.0)
        f = f ** 1.1
        d = (1.0 - np.exp(-2.2 * fr[..., 1] / dmax)) * edge
        h = (1.0 - np.exp(-2.0 * fr[..., 2] / hmax)) * edge
        # the fire: the flame's colour, its cover the flame plus a faint red glow of the hot gas round it
        glow = np.clip(h - f, 0.0, 1.0) * 0.35
        rgb = ramp(np.clip(f, 0, 1)) * (f > 0.0)[..., None] + np.array([0.6, 0.08, 0.0]) * glow[..., None] * (f < 0.05)[..., None]
        a = np.clip(f * 1.5, 0.0, 1.0) ** 1.2 + glow * 0.6
        a = np.clip(a, 0.0, 1.0)
        cell = np.concatenate([np.clip(rgb, 0, 1), a[..., None]], axis=-1)
        # the smoke: dark grey-brown, lit warm from below where it is still hot, hidden where the flame is
        sc = np.stack([0.16 + 0.25 * h, 0.13 + 0.08 * h, 0.11 + 0.02 * h], axis=-1)
        sa = np.clip(d * (1.0 - f * 0.9), 0.0, 1.0)
        scell = np.concatenate([np.clip(sc, 0, 1), sa[..., None]], axis=-1)
        gx, gy = i % GRID, i // GRID
        for sheet, c, n in ((fire, cell, CELL), (smoke, scell, SCELL)):
            im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8), "RGBA").resize((n, n), Image.LANCZOS)
            sheet[gy * n:(gy + 1) * n, gx * n:(gx + 1) * n] = np.asarray(im, dtype=np.float32) / 255.0
    Image.fromarray((fire * 255).astype(np.uint8), "RGBA").save(OUT, optimize=True)
    Image.fromarray((smoke * 255).astype(np.uint8), "RGBA").save(SMOKE, optimize=True)
    for path in (OUT, SMOKE):
        print("SHEET", path, "%.0f KB" % (os.path.getsize(path) / 1024))
    # the scorch mark: a soft dark blot, its rim ragged (value noise at a few scales), brown-black, a faint warm middle
    rng = np.random.default_rng(7)
    n = 256
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    noise = np.zeros((n, n), np.float32)
    for k, amp in ((4, 0.5), (8, 0.3), (16, 0.15), (32, 0.08)):
        g = rng.random((k + 1, k + 1)).astype(np.float32)
        gi = Image.fromarray((g * 255).astype(np.uint8), "L").resize((n, n), Image.BICUBIC)
        noise += amp * (np.asarray(gi, np.float32) / 255.0 - 0.5)
    rr = np.hypot(xx - 0.5, yy - 0.5) * 2.0
    cover = np.clip((0.82 - rr + noise * 0.55) / 0.35, 0.0, 1.0) ** 1.3
    cover *= 0.75 + 0.5 * np.clip(noise + 0.5, 0, 1) * 0.5
    col = np.stack([0.10 + 0.10 * (1 - rr), 0.07 + 0.04 * (1 - rr), 0.05 + 0.0 * rr], axis=-1)
    rgba = np.concatenate([np.clip(col, 0, 1), np.clip(cover, 0, 1)[..., None]], axis=-1)
    im = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(1.2))
    im.save(SCORCH, optimize=True)
    print("SCORCH", SCORCH)


def main():
    args = sys.argv[1:]
    if "--pack-only" not in args:
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            sys.exit("set BLENDER to blender.exe")
        seed = next((a for a in args if a.startswith("--seed=")), "--seed=3")
        p = subprocess.run([blender, "-b", "--factory-startup", "--python", os.path.abspath(__file__), "--", seed])
        if p.returncode != 0:
            sys.exit("blender failed")
    if "--frames-only" not in args:
        pack()


if __name__ == "__main__":
    try:
        import bpy  # noqa: F401
        in_blender()
    except ImportError:
        main()
