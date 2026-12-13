"""The Ranger's bow-stick (#115, the owner: "their hockey stick, which is also a bow (sort of like the barbarian's
sword stick)"): a wooden hockey stick with a bow lashed to its shaft, two horn limbs and a string, modelled here in
background Blender and saved as assets/sticks/bow_stick.glb.

blender -b --factory-startup --python tools/skaters/make_bow_stick.py -- [<out.glb>] [--preview <out.png>]

The STICK_MODELS contract (CLAUDE.md, "A modelled stick"): it stands on its blade, Z up, the blade bending toward +X,
thin in Y. The bow is the "D" of a braced bow with the shaft as its back: the limbs leave the shaft at the bow grip (the
shaft's middle, between the top hand's grip and the blade) and sweep out toward +X, the side the blade bends to, and the
string runs straight between their tips. Held up as a bow (skate_poses.bow) that side faces the archer.

Units are metres for a 1.8 m skater; build_skater.fit_stick_model sizes it for each body. Because a bow is not a sword,
the model names its own landmarks as custom properties (glTF extras) instead of having them measured:
  fb_hand_z   the top hand's grip (the butt end)       fb_guard_w  the width that means "two fists" (sizes the model)
  fb_bend_z   where the shaft bends into the blade     fb_shaft_x / fb_shaft_y  the shaft's middle line
Materials: fb_team is the stick's tape (tinted in the team colour by the game, as on the built stick); fb_bow_string
is the string (build_skater skins its middle to the fb_string bone so the draw pulls it back); the rest plain colours.
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
HERE = os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])) if "--python" in sys.argv else os.getcwd()
ROOT = os.path.dirname(os.path.dirname(HERE))
pos = [a for i, a in enumerate(argv) if not a.startswith("--") and (i == 0 or argv[i - 1] != "--preview")]
OUT = pos[0] if pos else os.path.join(ROOT, "assets", "sticks", "bow_stick.glb")
PREVIEW = argv[argv.index("--preview") + 1] if "--preview" in argv else ""

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)

# ---------------------------------------------------------------- measurements (metres, a 1.8 m skater)
TOP = 1.22            # the butt
HAND_Z = 1.16         # the top hand's grip
BEND_Z = 0.10         # the shaft bends into the blade below here
GRIP_Z = 0.66         # the bow grip: the middle of the shaft above the bend, where the limbs leave it
LIMB = 0.45           # each limb's reach along the shaft from the grip
BRACE = 0.10          # how far the string stands off the shaft (toward +X)
SW, ST = 0.032, 0.022  # the shaft: wide in X, thin in Y (as the built stick: 0.032 x 0.022)


def mat(name, color, rough=0.6, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


MATS = [mat("fb_bow_wood", (0.50, 0.32, 0.15)), mat("fb_bow_horn", (0.20, 0.11, 0.06), 0.45),
        mat("fb_bow_grip", (0.11, 0.07, 0.045), 0.85), mat("fb_bow_string", (0.86, 0.80, 0.66), 0.7),
        mat("fb_team", (0.92, 0.92, 0.92), 0.55)]
MI = {m.name: i for i, m in enumerate(MATS)}
bm = bmesh.new()


def section(path, rad, matname, seg=8, cap=True):
    """A tube along a polyline `path` (points), elliptical section rad(i) -> (rx along X-ish, ry along Y)."""
    rings = []
    n = len(path)
    for i, p in enumerate(path):
        t = (path[min(n - 1, i + 1)] - path[max(0, i - 1)]).normalized()
        y = Vector((0, 1, 0))
        x = y.cross(t).normalized()
        rx, ry = rad(i)
        ring = []
        for j in range(seg):
            a = 2 * math.pi * j / seg
            ring.append(bm.verts.new(p + x * (math.cos(a) * rx) + y * (math.sin(a) * ry)))
        rings.append(ring)
    faces = []
    for r0, r1 in zip(rings, rings[1:]):
        for j in range(seg):
            faces.append(bm.faces.new((r0[j], r0[(j + 1) % seg], r1[(j + 1) % seg], r1[j])))
    if cap:
        faces.append(bm.faces.new(list(reversed(rings[0]))))
        faces.append(bm.faces.new(rings[-1]))
    for f in faces:
        f.material_index = MI[matname]
    return rings


def box(c, size, matname, rot=None):
    r = bmesh.ops.create_cube(bm, size=1.0)
    M = Matrix.Translation(c) @ (rot or Matrix()) @ Matrix.Diagonal((*size, 1.0))
    for v in r["verts"]:
        v.co = M @ v.co
    for f in {f for v in r["verts"] for f in v.link_faces}:
        f.material_index = MI[matname]


# ---------------------------------------------------------------- the hockey stick
# the shaft, straight from the bend to the butt, a little rounded
shaft = [Vector((0, 0, BEND_Z + (TOP - BEND_Z) * i / 24)) for i in range(25)]
section(shaft, lambda i: (SW * 0.5, ST * 0.5), "fb_bow_wood", seg=10)
# the top hand's leather grip and the taped knob (team colour), as on the built stick
section([Vector((0, 0, z)) for z in (0.98, 1.08, 1.205)], lambda i: (SW * 0.62, ST * 0.66), "fb_bow_grip", seg=10)
section([Vector((0, 0, z)) for z in (1.205, 1.235)], lambda i: (SW * 0.85, ST * 0.85), "fb_team", seg=10)
# the hosel: the shaft curves into the blade toward +X
hosel = []
for i in range(9):
    u = i / 8
    a = math.radians(70) * u * u
    hosel.append(Vector((0.06 * (1 - math.cos(a)) / (1 - math.cos(math.radians(70))) * u, 0, BEND_Z - 0.065 * u)))
section(hosel, lambda i: (SW * 0.5 * (1 - 0.15 * i / 8), ST * 0.5), "fb_bow_wood", seg=10)
# the blade, flat on the ice along +X, taped in the team colour (the built stick's blade is all tape)
blade = [Vector((0.03 + 0.30 * i / 10, 0, 0.040 + 0.006 * math.sin(math.pi * i / 10))) for i in range(11)]
section(blade, lambda i: (0.036 * (1 - 0.12 * abs(i - 4) / 6), 0.0065), "fb_team", seg=8)

# ---------------------------------------------------------------- the bow
# the riser: a horn block lashed to the shaft at the bow grip, with leather on the grip
box(Vector((0.012, 0, GRIP_Z)), (0.030, 0.030, 0.20), "fb_bow_horn")
section([Vector((0, 0, GRIP_Z + d)) for d in (-0.055, 0.0, 0.055)], lambda i: (SW * 0.75, ST * 0.85), "fb_bow_grip", seg=10)


def limb_pt(u, sgn):
    """u 0 (the grip) .. 1 (the tip); sgn +1 up, -1 down: out toward +X like a braced bow's limb, a recurve at the tip."""
    x = 0.022 + (BRACE - 0.015) * (u ** 1.5) + 0.018 * max(0.0, (u - 0.85) / 0.15) ** 2
    z = GRIP_Z + sgn * (0.07 + (LIMB - 0.07) * u)
    return Vector((x, 0, z))


tips = []
for sgn in (1, -1):
    pts = [limb_pt(i / 16, sgn) for i in range(17)]
    section(pts, lambda i: (0.015 * (1 - 0.5 * i / 16), 0.019 * (1 - 0.35 * i / 16)), "fb_bow_horn", seg=8)
    tips.append(pts[-1])
    # lashings binding the limb's root to the shaft (team colour, like tape)
    for k in (0.10, 0.17):
        z = GRIP_Z + sgn * k
        box(Vector((0.012, 0, z)), (0.052, 0.036, 0.014), "fb_team")
# the string between the tips, a little in from them (the nocks); many rings so the draw can bend it at the nock point
nock_hi, nock_lo = tips[0] + Vector((-0.004, 0, -0.012)), tips[1] + Vector((-0.004, 0, 0.012))
section([nock_lo.lerp(nock_hi, i / 24) for i in range(25)], lambda i: (0.0035, 0.0035), "fb_bow_string", seg=6)

me = bpy.data.meshes.new("BowStick")
bm.normal_update()
bm.to_mesh(me)
bm.free()
for m in MATS:
    me.materials.append(m)
ob = bpy.data.objects.new("BowStick", me)
bpy.context.scene.collection.objects.link(ob)
for p in me.polygons:
    p.use_smooth = True
ob["fb_hand_z"] = HAND_Z
ob["fb_guard_w"] = 0.25           # build_skater sizes "two fists" (0.25 m for a 1.8 m skater) to this: about 1:1
ob["fb_bend_z"] = BEND_Z
ob["fb_shaft_x"] = 0.0
ob["fb_shaft_y"] = 0.0
os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
bpy.ops.object.select_all(action="DESELECT")
ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT), export_format="GLB", use_selection=True, export_extras=True)
print("BOWSTICK saved %s: %d verts, %d faces, string %.2f m standing %.2f m off the shaft" % (
    OUT, len(me.vertices), len(me.polygons), (nock_hi - nock_lo).length, BRACE))

if PREVIEW:      # a close-up: the stick from the side (the bow's profile) and from its edge
    sc = bpy.context.scene
    ob2 = ob.copy()
    sc.collection.objects.link(ob2)
    ob2.location.x = 0.75
    ob2.rotation_euler.z = math.radians(90)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.8
    cam.location = (0.45, -5, 0.80)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sc.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(40), math.radians(20), math.radians(30))
    eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else ("BLENDER_EEVEE" if "BLENDER_EEVEE" in eng else eng[0])
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.35, 0.38, 0.42)
    sc.render.resolution_x, sc.render.resolution_y = 700, 1100
    sc.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)
    print("PREVIEW", PREVIEW)
