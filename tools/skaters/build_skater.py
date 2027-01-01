"""Builds one Frostbreak skater (background Blender, no window): a Spoken Realms character on skates with a stick held
in its own hands, and every skating clip of skate_poses.py solved on its own skeleton.

blender -b --factory-startup --python tools/skaters/build_skater.py -- <in.glb> <out.glb> --height 1.95
        [--rig meshy|kaykit] [--goalie] [--tex 1024] [--recolor green>skin] [--frames <dir> --clips a,b --at 0.25]
        [--like <look>.json] [--stick-model <glb>] [--bow] [--cloak] [--cloak-cloth earth] [--no-quiver] [--tail cape|own]

<in.glb>: the character's <name>_anims.glb (assets/characters, copied from Spoken Realms assets/meshy) or KayKit's
Rig_Medium_General.glb (--rig kaykit: the mannequin the clips were authored on). Its old clips are dropped.
--recolor: a rule of recolor.py for the character's texture (the Realm's barbarian and rogue lose their greens).
--bow (#115, the Ranger): the stick model's string (material fb_bow_string) is skinned to an fb_string bone that the
bow clip draws back to the bottom hand, and an arrow (the Gear's fb_arrow bone) is nocked; its scale is keyed to
ARROW_HIDDEN in every frame but the draw. --cloak: a hooded cloak (in a patch of the character's own painted cloth, so
team_shade.py shades it as the uniform) and a quiver modelled onto a body that has neither (make_cloak).
--cloak-cloth earth (#141, the Druids): the cloak cut from the character's brown leather instead (a druid's earthy
cloak, left out of the uniform rule); --no-quiver: the cloak alone.
--tail (#457, the Dragon-Knights): three bones of its own for the tail and how it moves (dragon_tail.py).

How (an adaptation of Spoken Realms' tools/blender/retarget.py): retarget.py copies each KayKit bone's turn onto the
Meshy bone; here the clips are poses written as where things go (skate_poses.py: the skates on the ice, the stick's
blade at the puck, the hands on the stick, the body's lean), so they are solved on each skeleton directly: the body
bones turn by the pose's angles from their own rest (as retarget.py lines rests up, by world-space directions), and
arms and legs are bent by a two-bone solver (Spoken Realms' make_emotes.py) to reach the skate and grip points measured
on this body. A goblin's skates stay on the ice and its hands on its stick as a troll's do.

Out: the mesh and rig scaled to --height metres, a `fb_stick` bone (head at the top hand's grip, +Y down the shaft to
the blade's heel) carrying the stick, and one `Gear` mesh skinned to the rig: skate blades under the boots and the stick
(for --goalie also a goalie stick and, from goalie_gear.py, leg pads, a catching glove and a blocker). Its `fb_team` material is the team colour
(the view tints it): only the stick's tape and the stripes on a goalie's pads. No mitts, cuffs or shoulder caps (#49,
the owner: "if anything, color should be shading on the uniforms, not blobs"): each character's own hand is closed
round the shaft (curl_hand); a goalie's gear is goalie_gear.py's. Textures are shrunk to --tex and saved as JPEG.
"""
import bpy, bmesh, math, os, sys, json
from mathutils import Matrix, Quaternion, Vector, Euler

HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in dir() else os.getcwd()
if "--python" in sys.argv:
    HERE = os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1]))
sys.path.insert(0, HERE)
import importlib
import skate_poses as SP
importlib.reload(SP)
if "--carry-z" in sys.argv:          # where the sim has this one's puck (Skater.CARRY_Z, #511)
    SP.PUCK = (SP.PUCK[0], float(sys.argv[sys.argv.index("--carry-z") + 1]))

argv = sys.argv[sys.argv.index("--") + 1:]


def opt(name, default=""):
    return argv[argv.index(name) + 1] if name in argv else default


SRC, OUT = argv[0], argv[1]
RIG = opt("--rig", "meshy")
HEIGHT = float(opt("--height", "1.8"))
GOALIE = "--goalie" in argv
GOALIE_STYLE = opt("--goalie-style", "realm") if GOALIE else ""     # whose gear (#486, goalie_gear.py)
TEX = int(opt("--tex", "1024"))
RECOLOR = opt("--recolor")
UPRIGHT = float(opt("--upright", "0"))   # degrees less forward lean for a body that reads hunched (#31)
ARM_SCALE = float(opt("--arm-scale", "1"))     # longer arms, for a body too short in the arm to carry low (#38)
# a fat body (#469): the hip carry's top hand this much further out to the side and ahead (of a 1.8 m body), round the
# belly: else the hands and the shaft sink into it
HOLD_OUT = [float(v) for v in opt("--hold-out", "0,0").split(",")]
BLADE_AHEAD = float(opt("--blade-ahead", "0"))  # m: a modelled stick's blade drawn out this far along the ice (build_all.BLADE_AHEAD)
BEND_LEAST = float(opt("--bend-least", "-25"))   # degrees: the least a modelled stick's blade is bent to lie flat
BEND_MOST = float(opt("--bend-most", "40"))      # ... and the most: + folds it up toward the shaft, - straightens it out (build_all.BEND_MOST)
CARRY = opt("--carry")                  # "low": the top hand at the hip, the owner's photo (#38)
STICK_MODEL = opt("--stick-model")     # a modelled stick (assets/sticks/*.glb) in place of the built one (#27)
FRAMES = opt("--frames")
UNDER = "--grip-under" in argv    # the hip carry with the top hand beneath the stick (skate_poses.UNDER_OUT_*)
BOW = "--bow" in argv          # the Ranger (#115): fb_string and fb_arrow bones, the string drawn and an arrow nocked
CLOAK = "--cloak" in argv      # a hooded cloak and a quiver modelled onto the body (#115: the Greenskins' ranger)
CLOAK_CLOTH = opt("--cloak-cloth")     # "earth": the cloak in the body's brown leather, not its uniform cloth (#141)
QUIVER = "--no-quiver" not in argv     # the Druids (#141) wear the cloak without the ranger's quiver
TAIL = opt("--tail")           # "cape" / "own": a tail on bones of its own (#457, dragon_tail.py)
FPS = 30
STICK_BONES = ("fb_stick", "fb_string", "fb_arrow") if BOW else ("fb_stick",)
BOW_NOCK = Vector((0.0, 0.6, 0.1))     # the string's nock point in fb_stick's frame (fit_stick_model measures it)
ARROW_HIDDEN = 0.001           # the arrow bone's scale while no arrow is in the hand (every frame but the bow's draw)

BONES = {
    "meshy": dict(hips="Hips", spine=["Spine02"], chest=["Spine01", "Spine"], neck="neck", head="Head",
                  up_l="LeftArm", lo_l="LeftForeArm", hand_l="LeftHand", up_r="RightArm", lo_r="RightForeArm", hand_r="RightHand",
                  th_l="LeftUpLeg", sh_l="LeftLeg", ft_l="LeftFoot", to_l="LeftToeBase",
                  th_r="RightUpLeg", sh_r="RightLeg", ft_r="RightFoot", to_r="RightToeBase"),
    "kaykit": dict(hips="hips", spine=["spine"], chest=["chest"], neck=None, head="head",
                   up_l="upperarm.l", lo_l="lowerarm.l", hand_l="hand.l", up_r="upperarm.r", lo_r="lowerarm.r", hand_r="hand.r",
                   th_l="upperleg.l", sh_l="lowerleg.l", ft_l="foot.l", to_l="toes.l",
                   th_r="upperleg.r", sh_r="lowerleg.r", ft_r="foot.r", to_r="toes.r"),
}[RIG]


def c2b(v):
    """Skater space (x left, y forward, z up) -> Blender world (the character faces -y, its left is +x)."""
    return Vector((v[0], -v[1], v[2]))


def euler_q(p, r, y):
    """(pitch + forward, roll + to its left, yaw + to its left), degrees -> a world rotation: turn, then tilt."""
    qy = Quaternion((0, 0, 1), math.radians(y))
    qp = Quaternion((1, 0, 0), math.radians(p))
    qr = Quaternion((0, 1, 0), math.radians(r))
    return qr @ qp @ qy


# ---------------------------------------------------------------- load
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(SRC))
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
if rig.animation_data:
    rig.animation_data.action = None
skins = [o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() == rig]
for o in list(bpy.data.objects):
    if o.type == "MESH" and o not in skins:
        bpy.data.objects.remove(o, do_unlink=True)
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = Quaternion()
    pb.location = Vector()
bpy.context.view_layer.update()


def stretch_arms(k):
    """Longer arms (#38): each upper arm and forearm is stretched along its own length by k (the hand and fingers keep
    their size), the stretched mesh is kept as the character's own and the pose becomes its rest pose."""
    def arm_len():
        H = {b.name: rig.matrix_world @ b.head_local for b in rig.data.bones}
        return [(H[BONES["up_" + s]] - H[BONES["lo_" + s]]).length + (H[BONES["lo_" + s]] - H[BONES["hand_" + s]]).length
                for s in ("l", "r")]
    before = arm_len()
    keep = {}
    for s in ("l", "r"):
        for n in (BONES["lo_" + s], BONES["hand_" + s]):
            keep[n] = rig.data.bones[n].inherit_scale
            rig.data.bones[n].inherit_scale = "NONE"
        for n in (BONES["up_" + s], BONES["lo_" + s]):
            rig.pose.bones[n].scale = (1.0, k, 1.0)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    for o in skins:
        if o.data.shape_keys:
            raise SystemExit("ARMS can't stretch a mesh with shape keys: " + o.name)
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        co = [v.co.copy() for v in me.vertices]
        ev.to_mesh_clear()
        if len(co) != len(o.data.vertices):
            raise SystemExit("ARMS the evaluated mesh changed its vertex count: " + o.name)
        for v, c in zip(o.data.vertices, co):
            v.co = c
        o.data.update()
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.select_all(action="SELECT")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    for n, v in keep.items():
        rig.data.bones[n].inherit_scale = v
    for pb in rig.pose.bones:
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()
    print("ARMS stretched x%.2f: %s m -> %s m (before the body is sized)" % (
        k, "/".join("%.3f" % a for a in before), "/".join("%.3f" % a for a in arm_len())))


if ARM_SCALE != 1.0:
    stretch_arms(ARM_SCALE)


def mesh_bounds():
    lo, hi = Vector((1e9, 1e9, 1e9)), Vector((-1e9, -1e9, -1e9))
    for o in skins:
        m = o.matrix_world
        for v in o.data.vertices:
            p = m @ v.co
            for i in range(3):
                lo[i], hi[i] = min(lo[i], p[i]), max(hi[i], p[i])
    return lo, hi


lo, hi = mesh_bounds()
k = HEIGHT / (hi.z - lo.z)
if opt("--like"):            # as big as another built skater on the same skeleton (its .json), whatever hat or antlers this one wears (#503)
    _h = lambda n: rig.matrix_world @ rig.data.bones[BONES[n] if isinstance(BONES[n], str) else BONES[n][0]].head_local
    k = json.load(open(opt("--like")))["L"] / ((_h("th_l") - _h("sh_l")).length + (_h("sh_l") - _h("ft_l")).length)
tops = [o for o in bpy.data.objects if o.parent is None]
for o in tops:
    o.matrix_world = Matrix.Scale(k, 4) @ o.matrix_world
bpy.context.view_layer.update()
lo, hi = mesh_bounds()
S = HEIGHT / 1.8
BLADE_H = 0.075 * S          # how far the skate lifts the boot off the ice
for o in tops:
    o.matrix_world = Matrix.Translation((-(lo.x + hi.x) * 0 - 0, 0, BLADE_H - lo.z)) @ o.matrix_world
bpy.context.view_layer.update()

AW = rig.matrix_world.copy()
AW_ROT = AW.to_quaternion()
AW_INV = AW.inverted()
bones = rig.data.bones
order = []


def _walk(b):
    order.append(b)
    for c in b.children:
        _walk(c)


for b in bones:
    if b.parent is None:
        _walk(b)
R0 = {b.name: AW_ROT @ b.matrix_local.to_quaternion() for b in bones}       # rest rotation, world
H0 = {b.name: AW @ b.head_local for b in bones}                             # rest head, world


def head(n):
    return H0[BONES[n]] if isinstance(BONES[n], str) else H0[BONES[n][0]]


# ---------------------------------------------------------------- measure
class Body:
    pass


P = Body()
P.s = S
P.goalie = GOALIE
P.L = (head("th_l") - head("sh_l")).length + (head("sh_l") - head("ft_l")).length
P.W = (head("th_l").x - head("th_r").x) * 0.5
P.hip_z = (head("th_l").z + head("th_r").z) * 0.5
P.ank_z = (head("ft_l").z + head("ft_r").z) * 0.5
P.sh_z = (head("up_l").z + head("up_r").z) * 0.5
P.arm = (head("up_l") - head("lo_l")).length + (head("lo_l") - head("hand_l")).length
P.top_x = -0.10 * S
P.upright = UPRIGHT
P.sh_x = (head("up_l").x - head("up_r").x) * 0.5
P.top_y = 0.30 * S
P.carry = CARRY
if CARRY == "low":         # the top hand out at the side of the hip, a little ahead of it, at the belt (#38)
    P.top_x, P.top_y, P.low_z = -0.20 * S, 0.08 * S, 0.10 * S
if CARRY == "hip":         # the top hand out beside the hip, daylight between the arm and the body (ticket 245)
    P.top_x, P.top_y, P.low_z = -(0.28 + HOLD_OUT[0]) * S, (0.21 + HOLD_OUT[1]) * S, 0.04 * S
print("BODY height %.2f k %.4f L %.3f W %.3f hip %.3f ankle %.3f shoulder %.3f arm %.3f" % (HEIGHT, k, P.L, P.W, P.hip_z,
                                                                                         P.ank_z, P.sh_z, P.arm))

# limb chains: rest directions in world space
FWD = Vector((0, -1, 0))
UP = Vector((0, 0, 1))


def chain(up, lo, end, pole0):
    a = (head(lo) - head(up)).length
    b = (head(end) - head(lo)).length
    d0u = (head(lo) - head(up)).normalized()
    d0f = (head(end) - head(lo)).normalized()
    return dict(up=BONES[up], lo=BONES[lo], end=BONES[end], a=a, b=b, d0u=d0u, d0f=d0f, h0=pole0.cross(d0u).normalized(),
                pole0=pole0)


CH = {"leg.l": chain("th_l", "sh_l", "ft_l", FWD), "leg.r": chain("th_r", "sh_r", "ft_r", FWD),
      "arm.l": chain("up_l", "lo_l", "hand_l", Vector((0, 1, 0))), "arm.r": chain("up_r", "lo_r", "hand_r", Vector((0, 1, 0)))}
for s in "lr":
    d = CH["arm." + s]["d0f"]
    palm = Vector((0, 0, -1))
    CH["arm." + s]["palm0"] = (palm - d * palm.dot(d)).normalized()
HAND_OFF = 0.065 * S          # wrist -> the middle of the hand


def frame_map(a0, b0, a1, b1):
    def fr(a, b):
        x = a.normalized()
        y = (b - x * b.dot(x)).normalized()
        return Matrix((x, y, x.cross(y))).transposed()
    return (fr(a1, b1) @ fr(a0, b0).transposed()).to_quaternion()


def ik(Sv, W, a, b, pole):
    D = W - Sv
    dist = D.length
    dhat = D.normalized() if dist > 1e-6 else Vector((0, 0, -1))
    dist = min(max(dist, abs(a - b) + 1e-4), (a + b) * 0.9995)
    pp = pole - dhat * pole.dot(dhat)
    if pp.length < 1e-6:
        pp = dhat.orthogonal()
    pp.normalize()
    cos_a = (a * a + dist * dist - b * b) / (2 * a * dist)
    sin_a = math.sqrt(max(0.0, 1 - cos_a * cos_a))
    E = Sv + (dhat * cos_a + pp * sin_a) * a
    return E, Sv + dhat * dist, pp, dhat


def level_elbow(Sv, W, a, b, pole, most):
    """`pole` turned down by as little as keeps the elbow no more than `most` above the shoulder (StickHands has the same)."""
    if ik(Sv, W, a, b, pole)[0].z - Sv.z <= most:
        return pole
    down = Vector((pole.x, pole.y, -1.0))
    lo, hi = 0.0, 1.0
    for _ in range(12):
        mid = (lo + hi) * 0.5
        if ik(Sv, W, a, b, pole.lerp(down, mid))[0].z - Sv.z > most:
            lo = mid
        else:
            hi = mid
    return pole.lerp(down, hi)


# ---------------------------------------------------------------- the stick: length and lie from this body's glide
def stick_ref():
    pose = SP.glide(0, P)
    st = pose["stick"]
    return Vector(st["T"]), Vector(st["B"])


T_ref, B_ref = stick_ref()
STICK_LEN = (T_ref - B_ref).length if not GOALIE else 0.0
LIE = math.asin((T_ref.z - B_ref.z) / (T_ref - B_ref).length)
if GOALIE:
    gp = SP.goalie_stance(0, P)["stick"]
    gT, gB = Vector(gp["T"]), Vector(gp["B"])
    STICK_LEN = (gT - gB).length
    LIE = math.asin((gT.z - gB.z) / STICK_LEN)
P.stick_len = STICK_LEN
print("STICK length %.3f lie %.1f deg" % (STICK_LEN, math.degrees(LIE)))


def stick_frame(T, d):
    """World rotation of the stick: +Y along the shaft (to the blade), +X level across it, +Z = X x Y."""
    y = d.normalized()
    x = y.cross(UP)
    if x.length < 1e-4:
        x = Vector((1, 0, 0))
    x.normalize()
    z = x.cross(y)
    return Matrix((x, y, z)).transposed().to_quaternion()


def resolve_stick(st):
    """-> (T world, shaft direction world)."""
    if "placed" in st:                   # (T, d) in world, before the spin: see solve_in_reach()
        return st["placed"][0].copy(), st["placed"][1].copy()
    if "blend" in st:
        a, b, u = st["blend"]
        Ta, da = resolve_stick(a)
        Tb, db = resolve_stick(b)
        d = da.slerp(db, u) if hasattr(da, "slerp") else (da.lerp(db, u)).normalized()
        return Ta.lerp(Tb, u), d.normalized()
    T, B = c2b(st["T"]), c2b(st["B"])
    if st.get("anchor") == "reach":      # T kept, the blade put down on the ice in B's direction
        hd = Vector((B.x - T.x, B.y - T.y, 0)).normalized()
        sa = min(0.98, max(0.0, (T.z - 0.01) / STICK_LEN))
        return T, (hd * math.sqrt(1 - sa * sa) + Vector((0, 0, -sa))).normalized()
    if st.get("anchor", "blade") == "blade":
        d = (T - B).normalized()
        return B + d * STICK_LEN, -d
    return T, (B - T).normalized()


# ---------------------------------------------------------------- solve a pose
REACH = {}     # filled by solve(): per arm (how far the wrist target is beyond the arm's reach, shoulder, target, on stick)
SHOULDER_CLEAR = 0.30      # m (a 1.8 m body): see solve_in_reach()
LET_GO = [False]   # set by solve_in_reach() when the bottom hand let go of a stick the pose holds in both hands (#38)


def solve_in_reach(pose, force_go=False):
    """solve(), with both hands on the stick where these arms reach it (#31). The poses put the hands where a person's
    would be (the top hand on the butt, the bottom hand a third of the way down the shaft); these characters' arms are
    shorter than a person's, and their hands used to stop short and hang off the stick. So, per frame: the bottom hand
    slides up the shaft to a grip it reaches; the top hand slides down from the butt; if the top hand still can't reach,
    a stick resting on the ice tilts about its blade toward the shoulder (the blade stays on the puck) and a stick held
    up moves toward the shoulders. force_go: the bottom hand lets go whether or not it reaches (see the bake loop).
    -> (solution, (T, d), what is still out of reach in metres: {arm: m})."""
    st = pose.get("stick", {})
    held = st.get("anchor") in ("hand", "reach")         # a stick in the air, or fired out in a poke: it moves
    spin = pose.get("spin", 0.0)
    qs = Quaternion((0, 0, 1), math.radians(spin))
    full = STICK_LEN if not GOALIE else 1.0
    pose = dict(pose)
    pose["carry_w"] = SP.carry_weight(st)          # kept while the stick below is moved to where the hands reach
    want_gap = pose.get("grip_gap", 0.36) * full
    LET_GO[0] = False
    sol, td = solve(pose)
    bot = REACH.get("l")
    if force_go and bot and bot[3] and pose.get("grip", "both") == "both" and "hand_l" not in pose:
        pose = dict(pose)
        _let_go(pose, bot, qs)
        sol, td = solve(pose)
    bot = REACH.get("l")
    if UNDER and held and bot and bot[3]:
        # (#509) a Dragon-Knight's lower hand went by within 5 cm of his shoulder on the way up, and its elbow whipped round:
        # the stick goes up far enough in front of him
        v, fw = bot[2] - bot[1], qs @ c2b((0.0, 0.94, -0.34))
        clear = SHOULDER_CLEAR * S
        if v.length < clear:
            along = v.dot(fw)
            pose["stick"] = {"placed": (qs.inverted() @ (td[0] + fw * (math.sqrt(along * along - v.length_squared + clear * clear) - along)),
                                        qs.inverted() @ td[1])}
            sol, td = solve(pose)
    top_tries = 0
    for _ in range(18):
        T, d = td
        L = STICK_LEN if STICK_LEN > 0 else 1.0
        top, bot = REACH.get("r"), REACH.get("l")
        top_short = top and top[3] and top[0] > 0.002 and top_tries < 8     # the top hand gets 8 goes, then the bottom
        bot_short = bot and bot[3] and bot[0] > 0.002
        if not top_short and not bot_short:
            break
        pose = dict(pose)
        if top_short:
            top_tries += 1
            e, S0, W, _ = top
            R = (W - S0).length - e
            off = W - (T + d * pose.get("top_slide", 0.0))       # the wrist sits off the shaft by this much
            # slide down the shaft: the reachable grip nearest the butt (up to a fifth of the stick)
            C = T + off - S0
            cd = C.dot(d)
            disc = cd * cd - C.length_squared + (R * 0.985) ** 2
            if not pose.get("bow_hold") and disc >= 0 and -cd + math.sqrt(disc) >= 0 and -cd - math.sqrt(disc) <= 0.2 * L:
                pose["top_slide"] = max(0.0, -cd - math.sqrt(disc))
            elif held or (T + d * L - S0).length > L + R * 0.95:     # held up, or the blade too far to tilt about
                T = T + (S0 - W).normalized() * (e + 0.012)
                pose["stick"] = {"placed": (qs.inverted() @ T, qs.inverted() @ d)}
            else:
                B = T + d * L                                     # keep the blade, tilt the butt toward the shoulder
                aim = S0 + (W - S0).normalized() * R * 0.9 - off
                dn = (B - aim).normalized()
                dn = d.slerp(dn, 0.6) if hasattr(d, "slerp") else d.lerp(dn, 0.6).normalized()
                T = B - dn * L
                pose["stick"] = {"placed": (qs.inverted() @ T, qs.inverted() @ dn)}
        else:
            e, S0, W, _ = bot
            R = (W - S0).length - e
            g0 = pose.get("grip_gap_m", want_gap)
            C = W - d * g0 - S0
            cd = C.dot(d)
            disc = cd * cd - C.length_squared + (R * 0.985) ** 2
            lo = pose.get("top_slide", 0.0) + 0.14 * full        # the hands a fist or two apart at least
            # carrying the puck, closer still (a fist apart) before letting go (#38: the barbarian's bottom hand came off
            # once a stride); a stop or a goalie keeps letting go where it always did
            near = (pose.get("top_slide", 0.0) + 0.10 * full if pose.get("carry_w", 0.0) > 0.0 and not GOALIE
                    and not pose.get("lets_go") else lo)
            g_hi = -cd + math.sqrt(disc) if disc >= 0 else None   # the lowest grip it reaches
            if g_hi is not None and g_hi >= lo:
                g = min(want_gap, g_hi)
            elif g_hi is not None and g_hi >= near:
                g = g_hi
            else:
                g = max(lo, min(want_gap, -cd))
            if abs(g - g0) < 0.003 or g_hi is None or g_hi < near:
                can_go = (g_hi is None or g_hi < near) and pose.get("grip", "both") == "both" and "hand_l" not in pose
                if held and not (can_go and d.z < -0.3):
                    # a stick held up moves toward the shoulder; one still pointing down at the ice (the start of a
                    # windup) doesn't: pulling it up put the top hand at the chin
                    T = T + (S0 - W).normalized() * (e + 0.012)
                    pose["stick"] = {"placed": (qs.inverted() @ T, qs.inverted() @ d)}
                elif can_go:
                    # it can't reach the shaft at all: the bottom hand lets go and rests at the side, as a player
                    # stands holding the stick in the top hand, instead of reaching into the air
                    _let_go(pose, bot, qs)
                else:
                    break
            pose["grip_gap_m"] = g
        sol, td = solve(pose)
    return sol, td, {a: r[0] for a, r in REACH.items() if r[3] and r[0] > 0.005}


def _let_go(pose, bot, qs):
    """The bottom hand off the stick, resting at the side below its shoulder (bot: REACH["l"])."""
    e, S0, W, _ = bot
    R = (W - S0).length - e
    fw = qs @ c2b((0.0, 1.0, 0.0))
    rest = S0 + Vector((0, 0, -1)) * (R * 0.88) + fw * (0.10 * S)
    v = qs.inverted() @ rest
    LET_GO[0] = True
    pose["grip"] = "top"
    pose["hand_l"] = {"pos": (v.x, -v.y, v.z), "f": (0.05, 0.25, -1.0), "p": (-1.0, 0.0, 0.0),
                      "pole": (0.4, -1.0, -0.2)}


def solve(pose):
    """-> {bone: (world head, world rotation)} for every bone."""
    pose = SP.flat_back(pose, P)
    pose = SP.carry_body(pose, P, pose.get("carry_w", SP.carry_weight(pose.get("stick", {}))))
    spin = pose.get("spin", 0.0)
    qs = Quaternion((0, 0, 1), math.radians(spin))

    def cs(v):      # skater space -> world, turned by the spin
        return qs @ c2b(v)

    E = {}
    E[BONES["hips"]] = qs @ euler_q(*pose.get("hips_rot", (0, 0, 0)))
    for key, names in (("spine", BONES["spine"]), ("chest", BONES["chest"])):
        p, r, y = pose.get(key, (0, 0, 0))
        n = len(names)
        for nm in names:
            E[nm] = euler_q(p / n, r / n, y / n)
    neck = BONES["neck"]
    hp, hr, hy = pose.get("head", (0, 0, 0))
    if neck:
        E[neck] = euler_q(hp * 0.4, hr * 0.4, hy * 0.4)
        E[BONES["head"]] = euler_q(hp * 0.6, hr * 0.6, hy * 0.6)
    else:
        E[BONES["head"]] = euler_q(hp, hr, hy)

    # the stick and where the hands go on it
    T, d = resolve_stick(pose["stick"])
    T = qs @ T if spin else T
    d = qs @ d if spin else d
    grip = pose.get("grip", "both")
    gb = pose.get("grip_blend")
    gap = pose.get("grip_gap_m", pose.get("grip_gap", 0.36) * (STICK_LEN if not GOALIE else 1.0))
    slide = pose.get("top_slide", 0.0)          # the top hand slid down from the butt (solve_in_reach)
    hands = {}
    side_r = Vector((-1, 0, 0))

    def grip_hand(at, out_dir, s):
        f = out_dir - d * out_dir.dot(d)
        f = f.normalized() if f.length > 1e-4 else d.orthogonal().normalized()
        p = (d.cross(f) if s == "l" else f.cross(d)).normalized()
        if CARRY == "hip":
            p = -p          # both thumbs toward the blade: the top hand over the stick, the bottom one under it
        return {"W": at - f * HAND_OFF, "f": f, "p": p, "on_stick": True}

    hands["r"] = grip_hand(T + d * slide, qs @ c2b((SP.UNDER_OUT_TOP if UNDER else SP.HIP_OUT_TOP) if CARRY == "hip" else (-0.35, 0.6, -0.6)), "r")
    both_hand = grip_hand(T + d * gap, qs @ c2b((SP.UNDER_OUT_BOTTOM if UNDER else SP.HIP_OUT_BOTTOM) if CARRY == "hip" else (0.3, 0.7, -0.6)), "l")
    free = None
    if "hand_l" in pose:
        h = pose["hand_l"]
        f = cs(h["f"]).normalized()
        free = {"W": cs(h["pos"]) - f * HAND_OFF, "f": f, "p": cs(h["p"]).normalized(), "pole": cs(h["pole"])}
    w_free = 0.0
    if gb:
        ga, gbb, u = gb
        w_free = (1 - u if ga == "top" else 0.0) + (u if gbb == "top" else 0.0)
    elif grip == "top":
        w_free = 1.0
    if free is None or w_free <= 0.0:
        hands["l"] = both_hand
    elif w_free >= 1.0:
        hands["l"] = free
    else:
        hands["l"] = {"W": both_hand["W"].lerp(free["W"], w_free), "f": both_hand["f"].lerp(free["f"], w_free).normalized(),
                      "p": both_hand["p"].lerp(free["p"], w_free).normalized(), "pole": free["pole"]}
    if GOALIE and grip == "top" and free is None:
        hands["l"] = both_hand

    out = {}
    for b in order:
        n = b.name
        if n in STICK_BONES:
            continue
        if n in out:
            continue
        par = b.parent.name if b.parent else None
        if par is None:
            pos = H0[n]
            D = Quaternion()
            if n == BONES["hips"]:
                pos = H0[n] + cs(pose.get("hips", (0, 0, 0))) if spin else H0[n] + c2b(pose.get("hips", (0, 0, 0)))
                D = E[n]
            out[n] = (pos, D)
            continue
        pp, pD = out[par]
        pos = pp + pD @ (H0[n] - H0[par])
        D = pD @ E[n] if n in E else pD
        if n == BONES["hips"]:
            pos = H0[n] + (cs(pose.get("hips", (0, 0, 0))))
            D = E[n]
        out[n] = (pos, D)
        for ch in ("leg.l", "leg.r", "arm.l", "arm.r"):
            c = CH[ch]
            if n != c["up"]:
                continue
            s = ch[-1]
            S0 = pos
            if ch.startswith("leg"):
                f = pose["foot_" + s]
                W = cs(f["pos"])
                W = Vector((W.x, W.y, P.ank_z + W.z))
                pole = cs(f["pole"]).normalized()
                Rend = qs @ euler_q(*f["rot"])
                # the skate's runner never goes through the ice: a tipped skate lifts its ankle
                low = min((Rend @ (bp - H0[c["end"]])).z for bp in BLADE_PTS.get(s, []) or [H0[c["end"]]])
                if W.z + low < 0.0:
                    W.z -= W.z + low
            else:
                h = hands[s]
                W = h["W"]
                pole = h.get("pole")
                if pole is None:
                    pole = qs @ c2b((0.6 if s == "l" else -0.6, -0.3, -0.7))
                    if CARRY == "hip":
                        # the hip carry's elbows up and out from the body (#509)
                        cw = pose.get("carry_w", SP.carry_weight(pose.get("stick", {})))
                        if s == "r" and h.get("on_stick"):
                            cw = max(cw, SP.ELBOW_HELD)      # still up through a deke and a shot: it doesn't drop and come back
                        if s == "r" or not UNDER:
                            pole = pole.lerp(qs @ c2b(SP.HIP_ELBOW if s == "r" else SP.HIP_ELBOW_LOW), max(0.0, min(1.0, cw)))
                        if s == "r" and cw > 0.0:
                            pole = level_elbow(S0, W, c["a"], c["b"], pole, SP.ELBOW_LEVEL * S + (1.0 - min(1.0, cw)) * 0.5)
                pole = pole.normalized()
                Rend = frame_map(c["d0f"], c["palm0"], h["f"], h["p"])
            if ch.startswith("arm"):
                REACH[s] = ((W - S0).length - (c["a"] + c["b"]) * 0.9995, S0.copy(), W.copy(),
                            bool(hands[s].get("on_stick")))
            Ev, Wn, ppv, dhat = ik(S0, W, c["a"], c["b"], pole)
            nrm = ppv.cross(dhat).normalized()
            Ru = frame_map(c["d0u"], c["h0"], (Ev - S0).normalized(), nrm)
            Rf = frame_map(c["d0f"], c["h0"], (Wn - Ev).normalized(), nrm)
            out[c["up"]] = (S0, Ru)
            out[c["lo"]] = (Ev, Rf)
            # bones between the forearm and the hand (KayKit's wrist) ride the forearm
            lo_b = bones[c["lo"]]
            for cb in lo_b.children:
                if cb.name != c["end"]:
                    out[cb.name] = (Ev + Rf @ (H0[cb.name] - H0[c["lo"]]), Rf)
            out[c["end"]] = (Wn, Rend)
    # the stick bone
    # a pose may turn the stick about its own shaft (degrees; the bow, #115: its blade out of the body)
    Rst = Quaternion(d, math.radians(pose.get("stick_roll", 0.0))) @ stick_frame(T, d)
    out["fb_stick"] = (T, Rst @ R0["fb_stick"].inverted() @ R0["fb_stick"])
    if BOW:
        # the bow-stick's string (#115): fb_string rests where fb_stick does and carries the string's middle; drawn
        # (pose "draw" 0..1) it moves by how far the string's nock point goes toward the drawing (bottom) hand
        rest_nock = T + Rst @ BOW_NOCK
        hl = out[BONES["hand_l"]][0] + hands["l"]["f"] * HAND_OFF
        nock = rest_nock.lerp(hl, max(0.0, min(1.0, pose.get("draw", 0.0))))
        out["fb_string"] = (T + (nock - rest_nock), Rst)
        # the nocked arrow (pose "arrow" 1): its nock in the drawing hand, pointing past the shaft beside the bow grip;
        # otherwise shrunk to nothing on its bone
        rest_on = T + Rst @ Vector((0.0, BOW_NOCK.y, 0.0))
        aim = rest_on - hl
        aim = aim.normalized() if aim.length > 1e-4 else Rst @ Vector((0, 0, -1))
        Q = (Rst @ Vector((0, 0, -1))).rotation_difference(aim) @ Rst
        out["fb_arrow"] = (hl - Q @ BOW_NOCK, Q)
        out["_arrow_scale"] = 1.0 if pose.get("arrow", 0.0) > 0.5 else ARROW_HIDDEN
    return out, (T, d)


# ---------------------------------------------------------------- carry the stick where these arms reach it (#31)
# The skating poses carry the stick's top in front of the belly, where a person's would be; these characters' arms are
# shorter than a person's, and their bottom hand hung off the stick. So the top of the stick is lifted for this body
# (P.lift, used by skate_poses.carry) until, gliding, both hands reach it a hand's width or more apart; the stick's
# length and lie are then measured from that glide, so its blade still lies flat.
BLADE_PTS = {}
P.lift = 0.0


def hands_short():
    """How far, m, the worse of the two hands is from its hold on the stick, gliding (0 or less: both reach)."""
    global STICK_LEN, T_ref, B_ref
    T_ref, B_ref = stick_ref()
    STICK_LEN = (T_ref - B_ref).length
    probe = dict(SP.glide(0, P))
    probe["grip_gap"] = 0.22 * S / STICK_LEN           # two fists apart (a person holds it wider; these arms are short)
    if CARRY == "hip":
        probe["grip_gap"] = SP.HIP_GAP                 # a third of the way down the shaft, as a person holds it
    solve(probe)
    return max([r[0] for r in REACH.values() if r[3]] or [0.0])


def hold_at(x, z, want):
    """The top hand `x` out from the middle and `z` over the hips (of a 1.8 m body), as far back along the hip as makes the
    stick `want` long. -> how far back that is, or None when it would be out of SP.TOP_FRONT .. SP.TOP_BACK."""
    P.top_x, P.low_z = -x * S, z * S
    k = SP.TOP_FRONT
    while k >= (SP.TOP_BACK_FAT if HOLD_OUT[1] > 0 else SP.TOP_BACK):
        P.top_y = k * S
        T, B = stick_ref()
        if (T - B).length >= want:
            return k
        k -= 0.01
    return None


TRIED = []
BODY = []           # [pose, its shape: a BVH of the body as it stands in it, arms and legs left out]


def body_shapes():
    """The body, skinned by hand into the poses it carries the puck in: its belly, its robe and its apron as they are there."""
    from mathutils.bvhtree import BVHTree
    arm = {n for s in "lr" for limb in ("arm.", "leg.") for n in (CH[limb + s]["up"], CH[limb + s]["lo"], CH[limb + s]["end"])}
    for b in order:             # (parents first) the fingers too
        if b.parent and b.parent.name in arm:
            arm.add(b.name)
    parts = []
    for ob in skins:
        names = {g.index: g.name for g in ob.vertex_groups}
        W = ob.matrix_world
        lead = []
        for v in ob.data.vertices:
            g = max(v.groups, key=lambda e: e.weight, default=None)
            lead.append(names.get(g.group) if g else None)
        ob.data.calc_loop_triangles()
        tris = [tuple(t.vertices) for t in ob.data.loop_triangles if not any(lead[i] is None or lead[i] in arm for i in t.vertices)]
        parts.append(([W @ v.co for v in ob.data.vertices], lead, tris))
    for fn in (lambda: SP.glide(0, P), lambda: SP.stride(0.0, P), lambda: SP.stride(0.5, P)):
        sol, _ = solve(fn())
        vs, ts = [], []
        for co, lead, tris in parts:
            n0 = len(vs)
            for c, n in zip(co, lead):
                vs.append(sol[n][0] + sol[n][1] @ (c - H0[n]) if n in sol else c)
            ts += [tuple(i + n0 for i in t) for t in tris]
        BODY.append((fn, BVHTree.FromPolygons(vs, ts)))


def shaft_in_body():
    """How deep, m, the shaft goes into the body, the worst of those poses, the puck and the top hand to either side as
    StickHands swings them."""
    deep = 0.0
    ahead = c2b((0.0, 1.0, 0.0))
    for fn, tree in BODY:
        st = fn()["stick"]
        T0, B0 = c2b(st["T"]), c2b(st["B"])
        for sw in (-1.0, 0.0, 1.0):
            B = B0 + c2b((0.11 * sw, 0.0, 0.0))
            T = T0 - c2b((0.05 * S * sw, 0.0, 0.0))
            for i in range(1, 15):
                q = T.lerp(B, i / 18.0)
                co, no, _, dist = tree.find_nearest(q, 0.35)
                # (behind its nearest skin, and something of him in front of it: not just near the back of a cape)
                if co is not None and (q - co).dot(no) < 0.0 and tree.ray_cast(q, ahead, 0.8)[0] is not None:
                    deep = max(deep, dist)
    return deep


def fit_hold():
    """The hip carry's top hand (#509): where the stick is as long as SP.stick_for says and both hands reach it, the nearest
    to SP.TOP_LIKE (Sean's drawings: at the belt, out beside the hip), the shaft in front of the body and not through it, the
    hand under its shoulder. No such place (the short-armed, the fat): a stick a little shorter, and again."""
    full = SP.stick_for(HEIGHT)
    at = [float(v) for v in opt("--top-at", "").split(",") if v]       # (build_all.TOP_AT)
    first = round((1.0 - float(opt("--stick-most", "1"))) / 0.025)       # (build_all.STICK_MOST)
    best = None
    for cut in range(first, first + 12):
        if best and 0.04 * (cut - first) >= best[0]:
            break
        for gap in (0.37, 0.33):           # the hands a little closer together where that lets the top one be further out
            SP.HIP_GAP = gap
            for i in range(108):
                x, z = 0.28 + HOLD_OUT[0] + 0.025 * (i // 9), 0.04 + 0.025 * (i % 9)
                y = hold_at(x, z, full * (1 - 0.025 * cut))
                if y is None:
                    continue
                cost = sum(w * (v - t) ** 2 for v, t, w in zip((x - (0.0 if at else HOLD_OUT[0]), y, z), at or SP.TOP_LIKE, (8.0, 8.0, 8.0) if at else (1.0, 0.7, 1.5)))
                cost += (0.015 if gap < 0.37 else 0.0) + 0.04 * (cut - first)
                if best and cost >= best[0]:
                    continue
                if hands_short() > -SP.LOW_BEND * S or REACH["r"][0] > -SP.TOP_BEND * S:
                    continue
                cost += 1.5 * max(0.0, REACH["r"][2].z - REACH["r"][1].z + 0.12 * S) / S
                if not BODY:
                    body_shapes()
                deep = shaft_in_body() if best is None or cost < best[0] else 0.0
                cost += 1.5 * max(0.0, deep - 0.03 * S) / S          # (brushing the cloth is nothing)
                TRIED.append((round(deep, 3), round(x, 3), round(y, 2), round(z, 3), gap, cut))
                if best is None or cost < best[0]:
                    best = (cost, x, z, y, gap, cut, deep)
    if not best:
        print("CARRY hip: no hold found")
        return
    print("CARRY hip: %d holds looked at against the body; the least deep:" % len(TRIED), *sorted(TRIED)[:3])
    SP.HIP_GAP = best[4]
    hold_at(best[1], best[2], full * (1 - 0.025 * best[5]))
    hands_short()
    print("CARRY hip: the stick %.2f m, %d%% of the chart's %.2f; the top hand %.2f out, %.2f ahead, %.2f up (of 1.8 m); gap %.2f; %.0f cm in the body" % (
        STICK_LEN, round(STICK_LEN / full * 100), full, best[1], best[3], best[2], best[4], best[6] * 100))


if not GOALIE:
    R0["fb_stick"] = Quaternion()
    if CARRY == "hip":
        fit_hold()
    else:
        for i in range(36):
            if CARRY == "low":       # the low carry rises from the belt only as far as the hands need (#38)
                P.low_z = 0.10 * S + i * 0.02 * S
            else:
                P.lift = i * 0.02 * S
            if hands_short() <= 0.0:
                break
    T_ref, B_ref = stick_ref()
    STICK_LEN = (T_ref - B_ref).length
    LIE = math.asin((T_ref.z - B_ref.z) / STICK_LEN)
    P.stick_len = STICK_LEN
    if CARRY in SP.LOW_CARRIES:
        print("CARRY %s:" % CARRY + " the top hand %.2f m above the hips, %.2f m to the side; reach %s" % (
            P.low_z, -P.top_x, {k: round(v[0], 3) for k, v in REACH.items()}))
    print("CARRY the stick's top lifted %.2f m for these arms: stick length %.3f lie %.1f deg" % (P.lift, STICK_LEN,
                                                                                                math.degrees(LIE)))


# ---------------------------------------------------------------- add the stick bone
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
eb = rig.data.edit_bones.new("fb_stick")
T0w, d0w = resolve_stick(SP.glide(0, P)["stick"] if not GOALIE else SP.goalie_stance(0, P)["stick"])
Rst = stick_frame(T0w, d0w)
eb.head = AW_INV @ T0w
eb.tail = AW_INV @ (T0w + d0w * max(STICK_LEN, 0.3))
eb.align_roll(AW_ROT.inverted() @ (Rst @ Vector((0, 0, 1))))
eb.use_deform = True
for nm in STICK_BONES[1:]:       # the bow's string and arrow bones rest where the stick does (#115)
    e2 = rig.data.edit_bones.new(nm)
    e2.head, e2.tail, e2.roll = eb.head.copy(), eb.tail.copy(), eb.roll
    e2.use_deform = True
tail = None
if TAIL:
    import dragon_tail
    tail = dragon_tail.Tail(TAIL, rig, skins[0], BONES, H0, BLADE_PTS)
    tail.add_bones(AW_INV, AW_ROT.inverted())
bpy.ops.object.mode_set(mode="OBJECT")
bpy.context.view_layer.update()
bones = rig.data.bones
order = []
for b in bones:
    if b.parent is None and b.name not in STICK_BONES:
        _walk(b)
for nm in dragon_tail.BONES if tail else ():
    R0[nm] = AW_ROT @ bones[nm].matrix_local.to_quaternion()
    H0[nm] = AW @ bones[nm].head_local
stick_b = bones["fb_stick"]
R0["fb_stick"] = AW_ROT @ stick_b.matrix_local.to_quaternion()
H0["fb_stick"] = AW @ stick_b.head_local
STICK_REST = Matrix.Translation(H0["fb_stick"]) @ R0["fb_stick"].to_matrix().to_4x4()      # world
order.append(stick_b)
for nm in STICK_BONES[1:]:
    R0[nm], H0[nm] = R0["fb_stick"], H0["fb_stick"]
    order.append(bones[nm])
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"


def key_pose(sol, frame):
    M = {}
    for b in order:
        n = b.name
        pos, D = sol[n]
        if n in STICK_BONES:
            q_world = D
        else:
            q_world = D @ R0[n]
        M[n] = Matrix.Translation(AW_INV @ pos) @ (AW_ROT.inverted() @ q_world).to_matrix().to_4x4()
    for b in order:
        n = b.name
        if b.parent:
            base = M[b.parent.name] @ (b.parent.matrix_local.inverted() @ b.matrix_local)
        else:
            base = b.matrix_local
        basis = base.inverted() @ M[n]
        loc, q, _ = basis.decompose()
        pb = rig.pose.bones[n]
        prev = pb.rotation_quaternion.copy()
        if prev.dot(q) < 0:
            q = -q
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        if b.parent is None or n in (BONES["hips"],) + STICK_BONES or n.startswith("fb_tail"):
            pb.location = loc
            pb.keyframe_insert("location", frame=frame)
        if n == "fb_arrow":          # the nocked arrow shows only while the bow is drawn (#115)
            pb.scale = (sol.get("_arrow_scale", ARROW_HIDDEN),) * 3
            pb.keyframe_insert("scale", frame=frame)


def set_action(obj, act):
    if obj.animation_data is None:
        obj.animation_data_create()
    obj.animation_data.action = act
    if act is not None and hasattr(obj.animation_data, "action_slot") and len(getattr(act, "slots", [])) > 0:
        obj.animation_data.action_slot = act.slots[0]


# ---------------------------------------------------------------- gear
def mat(name, color, metal=0.0, rough=0.6):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except (AttributeError, TypeError):
        pass
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    return m


MATS = [mat("fb_team", (0.92, 0.92, 0.92), 0.0, 0.55), mat("fb_wood", (0.42, 0.24, 0.10), 0.0, 0.6),
        mat("fb_grip", (0.10, 0.07, 0.05), 0.0, 0.8), mat("fb_steel", (0.80, 0.82, 0.86), 1.0, 0.25),
        mat("fb_holder", (0.07, 0.07, 0.08), 0.0, 0.5), mat("fb_pad", (0.86, 0.82, 0.72), 0.0, 0.7),
        mat("fb_leather", (0.30, 0.17, 0.08), 0.0, 0.75), mat("fb_feather", (0.80, 0.76, 0.66), 0.0, 0.8)]
MI = {m.name: i for i, m in enumerate(MATS)}
bm = bmesh.new()
groups = []          # per face-run: bone name
vgroup_of = {}       # vert index -> bone


def box(M, size, matname, bone, bevel=0.0):
    """A box of `size` (x, y, z) at world matrix M, skinned to `bone`."""
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    for v in vs:
        v.co = M @ Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        vgroup_of[v] = bone
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = MI[matname]
    return vs


def blob(M, size, matname, bone, seg=10, rings=6):
    """An ellipsoid of `size` (x, y, z: full widths) at world matrix M, skinned to `bone`."""
    ret = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=0.5)
    vs = ret["verts"]
    for v in vs:
        v.co = M @ Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        vgroup_of[v] = bone
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = MI[matname]
    return vs


def tube(M, r, h, matname, bone, seg=12, r2=None, cap=False):
    """A ring / cylinder along local z (0..h), radius r (to r2 at the top), at world matrix M."""
    r2 = r if r2 is None else r2
    ret = bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=seg, radius1=r, radius2=r2, depth=h)
    for v in ret["verts"]:
        v.co = M @ (v.co + Vector((0, 0, h * 0.5)))
        vgroup_of[v] = bone
    for f in {f for v in ret["verts"] for f in v.link_faces}:
        f.material_index = MI[matname]
    return ret["verts"]


def frame(origin, x, y):
    """World matrix with +Y along y, +X along x (made square), at origin."""
    y = y.normalized()
    x = (x - y * x.dot(y)).normalized()
    z = x.cross(y)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = origin
    return m


def bone_verts(names, wmin=0.4):
    """World positions of the skin's vertices weighted to any of `names`."""
    out = []
    for o in skins:
        idx = {vg.index for vg in o.vertex_groups if vg.name in names}
        if not idx:
            continue
        m = o.matrix_world
        for v in o.data.vertices:
            if any(g.group in idx and g.weight >= wmin for g in v.groups):
                out.append(m @ v.co)
    return out


def descendants(n):
    b = bones[n]
    return [n] + [c.name for c in b.children_recursive]


# skates: a steel runner under each boot, on a dark holder
BLADE_PTS = {}
for s in "lr":
    ft, to = BONES["ft_" + s], BONES["to_" + s]
    vs = bone_verts(descendants(ft), 0.3)
    sole = min(v.z for v in vs)
    low = [v for v in vs if v.z < sole + 0.06 * S]
    cx = sum(v.x for v in low) / len(low)
    heel_y = max(v.y for v in low)
    toe_y = min(v.y for v in low)
    ln = (heel_y - toe_y) * 1.02
    cy = (heel_y + toe_y) * 0.5
    BLADE_PTS[s] = [Vector((cx, cy + ln * 0.5, 0.0)), Vector((cx, cy - ln * 0.5, 0.0)),
                    Vector((cx, cy - ln * 0.55, BLADE_H * 0.4))]
    box(frame(Vector((cx, cy - 0.01 * S, BLADE_H * 0.30)), Vector((1, 0, 0)), Vector((0, 1, 0))),
        (0.011 * S, ln * 1.05, BLADE_H * 0.60), "fb_steel", ft)
    box(frame(Vector((cx, cy - ln * 0.53, BLADE_H * 0.55)), Vector((1, 0, 0)), Vector((0, 1, 0.9))),
        (0.011 * S, 0.035 * S, BLADE_H * 0.5), "fb_steel", ft)          # the toe's curl
    box(frame(Vector((cx, cy, BLADE_H * 0.78)), Vector((1, 0, 0)), Vector((0, 1, 0))),
        (0.04 * S, ln * 0.92, BLADE_H * 0.5), "fb_holder", ft)
    box(frame(Vector((cx, heel_y - 0.05 * S, BLADE_H + 0.005)), Vector((1, 0, 0)), Vector((0, 1, 0))),
        (0.075 * S, 0.10 * S, 0.02 * S), "fb_holder", ft)
    box(frame(Vector((cx, toe_y + 0.06 * S, BLADE_H + 0.005)), Vector((1, 0, 0)), Vector((0, 1, 0))),
        (0.075 * S, 0.11 * S, 0.02 * S), "fb_holder", ft)

def hand_verts(hb):
    """The skin's vertices that ride the hand `hb` (weight over 0.05), past the wrist: (object, vertex, weight, world)."""
    in_hand = set(descendants(hb))
    out = []
    for o in skins:
        idx = {vg.index for vg in o.vertex_groups if vg.name in in_hand}
        if not idx:
            continue
        mw = o.matrix_world
        for v in o.data.vertices:
            w = sum(g.weight for g in v.groups if g.group in idx)
            pw = mw @ v.co
            if w > 0.05 and (pw - H0[hb]).dot(CH["arm." + ("l" if hb == BONES["hand_l"] else "r")]["d0f"]) >= -0.01 * S:
                out.append((o, v, w, pw))
    return out


def move_vert(o, v, w, pw, to):
    """Moves a skin vertex (and its shape keys) from world pw toward `to` by its weight on the hand."""
    delta = o.matrix_world.inverted() @ pw.lerp(to, min(1.0, w)) - v.co
    v.co += delta
    for kb in (o.data.shape_keys.key_blocks if o.data.shape_keys else []):
        kb.data[v.index].co += delta


def squeeze_hand(hb, m, semi):
    """The character's own hand squeezed inside the ellipsoid of half-widths `semi` at world matrix m (#31: the hands
    are open and have no finger bones; big ones stuck out beside the stick). -> vertices moved."""
    m_inv = m.inverted()
    moved = 0
    for o, v, w, pw in hand_verts(hb):
        q = m_inv @ pw
        r = math.sqrt((q.x / semi.x) ** 2 + (q.y / semi.y) ** 2 + (q.z / semi.z) ** 2)
        if r > 1.0:
            move_vert(o, v, w, pw, m @ (q / r))
            moved += 1
    return moved


CURL_MAX = math.radians(290)   # how far round the shaft the fingers go at most (long fingers are shortened to fit)
SHAFT_R = 0.02 * S        # the shaft's half-thickness at the grip (stick_geo: the leather grip is 0.03 x 0.04 * S)


def curl_hand(hb, F, Pm):
    """The character's own open hand closed round the stick (#49): solve() puts the shaft across the palm, HAND_OFF
    along the hand from the wrist (in the rest pose: the line through wrist + F * HAND_OFF along F x Pm). The palm
    eases back off that line, and the hand past it (the fingers) wraps round it toward the palm side, up to CURL_MAX;
    longer fingers are shortened to fit. A fist round the shaft. -> (vertices moved, the curl's radius, its angle)."""
    wr = H0[hb]
    A = F.cross(Pm)
    hv = hand_verts(hb)
    loc = [((pw - wr).dot(F), (pw - wr).dot(Pm), (pw - wr).dot(A)) for _, _, _, pw in hv]
    core = [l for l, (_, _, w, _) in zip(loc, hv) if w >= 0.5]
    u0 = HAND_OFF
    fingers = [l for l in core if l[0] > u0]
    if len(fingers) < 8:
        return 0, 0.0, 0.0
    tip = sorted(u for u, _, _ in core)[int(len(core) * 0.97)]
    # the hand's middle (between its back and its palm) along its length, in steps of 2 cm (big hands are thick at the
    # thumb and their fingers bend off the line of the palm)
    bw = 0.02 * S
    mids = {}
    for u, v, _ in core:
        mids.setdefault(int(math.floor(u / bw)), []).append(v)
    mids = {i: sorted(vs)[len(vs) // 2] for i, vs in mids.items()}
    keys = sorted(mids)

    def mid_v(u):
        x = u / bw - 0.5
        i0 = max(keys[0], min(keys[-1], int(math.floor(x))))
        a0 = mids.get(i0, mids[min(keys, key=lambda i: abs(i - i0))])
        a1 = mids.get(i0 + 1, a0)
        f = min(1.0, max(0.0, x - i0))
        return a0 + (a1 - a0) * f
    thick = sorted(abs(v - mid_v(u)) for u, v, _ in fingers)[int(len(fingers) * 0.75)]
    thick = min(max(thick, 0.008 * S), 0.035 * S)
    rc = SHAFT_R + thick              # the middle of the fingers, round the shaft
    across = sorted(a for _, _, a in fingers)[len(fingers) // 2]
    narrow = 0.8                      # spread fingers drawn together, as in a fist
    k = min(1.0, CURL_MAX * rc / max(tip - u0, 1e-4))
    G = wr + F * u0
    for (o, v, w, pw), (u, pv, a) in zip(hv, loc):
        c = mid_v(u)
        dv = pv - c                   # + toward the palm side
        if u <= u0:
            t = min(1.0, max(0.0, (u - 0.2 * u0) / (0.8 * u0)))
            ease = t * t * (3 - 2 * t)
            to = wr + F * u + Pm * (pv - (rc + c) * ease) + A * a
        else:
            th = (u - u0) * k / rc
            t = min(1.0, (u - u0) / (0.04 * S))
            a2 = across + (a - across) * (1.0 - (1.0 - narrow) * t)
            to = G + (-Pm * math.cos(th) + F * math.sin(th)) * max(rc - dv, 0.3 * rc) + A * a2
        move_vert(o, v, w, pw, to)
    return len(hv), rc, math.degrees((tip - u0) * k / rc)


# hands (#49, the owner: "players now have these weird colored blobs on them and idk why they're there. if anything,
# color should be shading on the uniforms, not blobs. please get rid of them."): no team-coloured mitts, wrist cuffs or
# shoulder caps any more; each character's own hand closes round the stick. Goalies keep a catching glove (left) and a
# blocker (right).
GEAR_D, GEAR_AT = {}, {}     # a goalie's gear (#486): its sizes and where each piece goes (goalie_gear.py models it, below)
for s in "lr":
    hb = BONES["hand_" + s]
    c = CH["arm." + s]
    F, Pm = c["d0f"], c["palm0"]
    vs = [v for v in bone_verts(descendants(hb), 0.6) if (v - H0[hb]).length < 0.2 * S and (v - H0[hb]).dot(F) > -0.02 * S]
    vs = vs or [H0[hb] + F * 0.07 * S]
    ctr = sum(vs, Vector()) / len(vs)
    side3 = F.cross(Pm)
    ext = [sorted(abs((v - ctr).dot(a)) for v in vs)[int(len(vs) * 0.9)] for a in (F, Pm, side3)]
    clamp = lambda x, a, b: min(max(x, a * S), b * S)
    mitt = (clamp(ext[0] * 2.2, 0.12, 0.19), clamp(ext[1] * 2.4, 0.08, 0.12), clamp(ext[2] * 2.2, 0.10, 0.155))
    wr = H0[hb]
    if GOALIE and s == "l":
        # the catching glove: a big mitt, its palm a pocket, the hand squeezed flat inside its back (goalie_gear.py)
        mitt = (mitt[0] * 2.8, mitt[1] * 1.1, mitt[2] * 2.9)   # x1.9 / x2.0 before #102's bigger gear
        # (a little to the palm's side: the wrist, bent in the stance, came through the pocket)
        m = frame(ctr + F * (0.01 * S) + Pm * (0.04 * S), Pm.cross(F), F)        # local y along the fingers, z out of the back
        full = Vector((mitt[2] * 1.15, mitt[0] * 1.15, mitt[1] * 1.2))
        GEAR_D["glove"] = (full.x, full.z, full.y)
        GEAR_AT["glove"] = [(hb, m, False)]
        # its cuff goes round the end of the forearm, as wide as that is (on the hand it stuck out under the glove when he bends his wrist)
        fb = BONES["lo_" + s]
        A = (wr - H0[fb]).normalized()
        ring = [(v - wr) - A * (v - wr).dot(A) for v in bone_verts([fb, hb], 0.3) if -0.18 * S < (v - wr).dot(A) < -0.05 * S]
        c = frame(wr - A * 0.115 * S, Pm.cross(A), A)
        wide = [2.14 * sorted(abs(v.dot(c.col[k].xyz)) for v in ring)[int(len(ring) * 0.96)] for k in (0, 2)] if ring else (0.15 * S,) * 2
        GEAR_D["cuff"] = (*(min(max(k, 0.11 * S), 0.28 * S) for k in wide), 0.11 * S)
        GEAR_AT["cuff"] = [(fb, c, False)]
        semi = Vector((full.x * 0.36, full.y * 0.38, full.z * 0.17))
        print("GLOVE %s: %d hand vertices pulled inside the catching glove (%.2f x %.2f x %.2f m)" % (
            s, squeeze_hand(hb, m @ Matrix.Translation((0, -0.04 * full.y, full.z * 0.26)), semi), *full))
    else:
        # the character's own hand closed round the stick; squeezing it into a ball as the mitt did (#31) read as
        # a skin-coloured lump, a tighter squeeze as a smaller one
        n, rc, deg = curl_hand(hb, F, Pm)
        print("GRIP %s: %d hand vertices closed round the shaft (the fingers %.0f deg round it, %.1f cm out)" % (
            s, n, deg, rc * 100))
    if GOALIE and s == "r":     # the blocker: a board on the back of the hand
        GEAR_D["blocker"] = (0.38 * S, 0.035 * S, 0.54 * S)      # 0.22 x 0.34 before #102
        back = sorted((ctr - v[3]).dot(Pm) for v in hand_verts(hb) if v[2] > 0.5)      # (just behind the knuckles: a big fist came through it)
        off = min(max(mitt[1] * 0.7, back[int(len(back) * 0.98)] + 0.022 * S), mitt[1] * 0.7 + 0.06 * S)
        print("GEAR blocker %.1f cm behind the hand's middle (%.1f before #486)" % (off * 100, mitt[1] * 70))
        GEAR_AT["blocker"] = [(hb, frame(ctr - Pm * off, Pm.cross(F), F), False)]

# goalie pads on the shins (and over the knees); #102 made them wider, as in Sean's photo (0.30 before)
PAD_W = 0.30   # #102 made them 0.55; back to 0.30 (#150, Sean: "Reduce the size of the goalie's pads back")
if GOALIE:
    for s in "lr":
        sb = BONES["sh_" + s]
        kn, an = H0[sb], H0[BONES["ft_" + s]]
        ax = (kn - an)
        ln = ax.length
        ax.normalize()
        ctr = an.lerp(kn, 0.5) + FWD * 0.06 * S
        m = frame(ctr + ax * 0.05 * S, Vector((1, 0, 0)), ax)
        GEAR_D.setdefault("pad", (PAD_W * S, 0.17 * S, ln * 1.25 + 0.10 * S))
        GEAR_D.setdefault("bands", [f * ln for f in (-0.32, 0.0, 0.32)])       # the team's bands: their middles, half their height
        GEAR_D["band_h"] = 0.03 * S
        GEAR_AT.setdefault("pad", []).append((sb, m, s == "r"))
        th = BONES["th_" + s]
        GEAR_D["knee"] = ((PAD_W - 0.03) * S, 0.12 * S, 0.22 * S)
        GEAR_AT.setdefault("knee", []).append((th, frame(kn + ax * 0.12 * S + FWD * 0.08 * S, Vector((1, 0, 0)), ax), s == "r"))


# the stick, in fb_stick's rest frame: +Y down the shaft from the butt (0) to the heel (L)
def stick_geo():
    L = STICK_LEN
    R = STICK_REST

    def lm(o, x, y):
        return R @ frame(Vector(o), Vector(x), Vector(y))
    toe = Vector((0, math.cos(LIE), math.sin(LIE)))
    up = Vector((0, -math.sin(LIE), math.cos(LIE)))
    if not GOALIE:
        w, t = 0.032 * S, 0.022 * S
        box(lm((0, L * 0.5, 0), (1, 0, 0), (0, 1, 0)), (t, L, w), "fb_wood", "fb_stick")
        box(lm((0, 0.13 * S, 0), (1, 0, 0), (0, 1, 0)), (t * 1.35, 0.26 * S, w * 1.25), "fb_grip", "fb_stick")
        box(lm((0, -0.01 * S, 0), (1, 0, 0), (0, 1, 0)), (t * 1.8, 0.03 * S, w * 1.6), "fb_team", "fb_stick")   # knob
        bl = 0.30 * S
        hgt = 0.075 * S
        o = Vector((0, L, 0)) + toe * (bl * 0.5) + up * (hgt * 0.5)
        box(R @ frame(o, Vector((1, 0, 0)), toe), (0.012 * S, bl, hgt), "fb_team", "fb_stick")      # taped blade
        box(R @ frame(Vector((0, L, 0)) + up * 0.02 * S - toe * 0.0, Vector((1, 0, 0)), Vector((0, 1, 0))),
            (t * 1.05, 0.10 * S, w * 1.05), "fb_wood", "fb_stick")
        for f in (0.62, 0.70):
            box(lm((0, L * f, 0), (1, 0, 0), (0, 1, 0)), (t * 1.15, 0.03 * S, w * 1.12), "fb_team", "fb_stick")
    else:
        w, t = 0.034 * S, 0.024 * S
        top = -0.45 * S
        box(lm((0, (top + L * 0.62) * 0.5, 0), (1, 0, 0), (0, 1, 0)), (t, L * 0.62 - top, w), "fb_wood", "fb_stick")
        box(lm((0, top + 0.12 * S, 0), (1, 0, 0), (0, 1, 0)), (t * 1.3, 0.24 * S, w * 1.25), "fb_grip", "fb_stick")
        box(lm((0, top, 0), (1, 0, 0), (0, 1, 0)), (t * 1.8, 0.03 * S, w * 1.6), "fb_team", "fb_stick")
        GEAR_D["paddle"] = (t * 1.1, 0.085 * S, L * 0.38)
        GEAR_AT["paddle"] = [("fb_stick", lm((0, L * 0.81, 0), (1, 0, 0), (0, 1, 0)), False)]
        bl = 0.40 * S
        hgt = 0.10 * S
        o = Vector((0, L, 0)) + toe * (bl * 0.45) + up * (hgt * 0.5)
        box(R @ frame(o, Vector((1, 0, 0)), toe), (0.014 * S, bl, hgt), "fb_team", "fb_stick")


BLADE_PAST = 0.15           # m past the puck's middle the toe goes, as the Realm Bard's does (#516)
BLADE_LONG = 0.40           # m: a blade shorter than this is drawn out to it at most; what it is still short by the shaft gives
BLADE_NECK = 0.45           # of the stick from the top: from here down (under the lower hand) the shaft goes out to it


def blade_to_puck(Q, polys, strings, toe, up, flat):
    """#516, Sean: "flatten the rest of the blades", "the Realm Paladin needs to extend the blade (it looks very short), and the Realm
    Rogue's blade is large, so I think extending the shaft is better in that case". Q: the stick's points in its own frame, m.
    The blade's underside is laid along the ice (`flat`), then its toe goes BLADE_PAST beyond the puck: a short blade is made
    longer, and the shaft below the lower hand gives the rest."""
    y_ice, t_heel = STICK_LEN * math.sin(LIE), STICK_LEN * math.cos(LIE)
    T = [q.dot(toe) - t_heel for q in Q]
    U = [q.dot(up) + y_ice for q in Q]
    low = [q.y > 0.6 * STICK_LEN for q in Q]
    step = 0.02
    under = {}
    for f in polys:
        if any(v in strings or not low[v] for v in f):
            continue
        for a, b in zip(f, f[1:] + f[:1]):
            for i in range(9):
                w = i / 8.0
                j = math.floor((T[a] + (T[b] - T[a]) * w) / step)
                under[j] = min(under.get(j, 9.0), U[a] + (U[b] - U[a]) * w)
    js = sorted(under)
    back = next(j for j in js if under[j] < 0.02)           # where the blade comes down onto the ice
    back = max(back, round(float(opt("--blade-from", "-9")) / step))
    front = js[-1]
    prof = [min(under.get(j, 9.0), 9.0) for j in range(back, front + 1)]
    for i, u in enumerate(prof):
        if u >= 9.0:
            prof[i] = prof[i - 1]
    prof = [sum(prof[max(0, i - 1):i + 2]) / len(prof[max(0, i - 1):i + 2]) for i in range(len(prof))]
    t0, t1 = back * step, max(t for t, l in zip(T, low) if l)

    def lift(t):
        x = min(max(t / step - 0.5 - back, 0.0), len(prof) - 1.0)
        i = min(int(x), len(prof) - 2) if len(prof) > 1 else 0
        u = prof[i] + (prof[min(i + 1, len(prof) - 1)] - prof[i]) * (x - i)
        return u * min(1.0, max(0.0, (t - t0) / 0.04))
    want = SP.BLADE_HALF * S + BLADE_PAST
    long = max(t1 - t0, min(BLADE_LONG * max(S, 0.8), t1 - t0 + max(0.0, want - t1))) if flat else t1 - t0
    k = long / (t1 - t0)
    out = max(0.0, want - (t0 + long))
    y0, y1 = BLADE_NECK * STICK_LEN, min(q.y for q, t, l in zip(Q, T, low) if l and t >= t0)
    y1 = max(y1, y0 + 0.2 * STICK_LEN)
    fat = max(abs(q.x) for q, t, l in zip(Q, T, low) if l and t > t0)
    thin = min(1.0, float(opt("--blade-thin", "9")) / fat)
    got = []
    for q, t, l in zip(Q, T, low):
        r = q.copy()
        if l and t > t0:
            r.x *= 1.0 + (thin - 1.0) * min(1.0, (t - t0) / 0.08)
            if flat:
                r -= up * lift(t)
            r += toe * ((t - t0) * (k - 1.0))
        got.append(r + toe * (out * min(1.0, max(0.0, (q.y - y0) / (y1 - y0)))))
    print("STICKBLADE %.2f m long from %.2f behind the heel, its toe %+.2f of the puck, its underside up to %.0f cm off the ice, %.0f cm to a side -> %.2f m "
          "long, the shaft %.2f m further out" % (t1 - t0, -t0, t1 - SP.BLADE_HALF * S, max(prof) * 100.0, fat * 100.0, long, out))
    return got


def fit_stick_model(path):
    """Puts a modelled stick (a Meshy GLB: standing on its blade, Z up, the shaft straight down from the hilt, the
    hockey blade bending toward +X, thin in Y) on fb_stick (#27). The top hand holds the hilt's grip at the bone's head;
    the hockey blade is bent a little more or less so it lies flat on the ice at this body's lie; the size is set so its
    bottom touches the ice where the built stick's heel does. One mesh skinned to fb_stick, its own texture."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    # a model may name its own landmarks (glTF extras; tools/skaters/prep_stick.py names them): a bow is not a sword
    marks = {k: float(o[k]) for o in new for k in o.keys() if k.startswith("fb_")}
    for o in meshes:
        o.data.transform(o.matrix_world)
    me = meshes[0].data
    if len(meshes) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            o.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.object.join()
        me = meshes[0].data
    for o in new:
        if o is not meshes[0]:
            bpy.data.objects.remove(o, do_unlink=True)
    ob = meshes[0]
    ob.parent = None
    ob.matrix_world = Matrix()
    V = [v.co.copy() for v in me.vertices]
    zs = [v.z for v in V]
    zmin, zmax = min(zs), max(zs)
    H = zmax - zmin

    def slice_(z0, z1):
        return [v for v in V if z0 <= v.z < z1]

    mid = slice_(zmin + 0.30 * H, zmin + 0.55 * H)
    xc = (min(v.x for v in mid) + max(v.x for v in mid)) * 0.5
    yc = (min(v.y for v in mid) + max(v.y for v in mid)) * 0.5
    half_w = (max(v.x for v in mid) - min(v.x for v in mid)) * 0.5
    xc, yc = marks.get("fb_shaft_x", xc), marks.get("fb_shaft_y", yc)
    # the crossguard: the widest slice of the upper part; the top hand a little above it, on the grip
    n = 60
    dz = H / n
    best, z_guard = -1.0, zmax
    for i in range(n):
        z0 = zmin + i * dz
        if z0 < zmin + 0.6 * H:
            continue
        sl = slice_(z0, z0 + dz)
        if sl:
            wd = max(v.x for v in sl) - min(v.x for v in sl)
            if wd > best:
                best, z_guard = wd, z0 + dz
    z_hand = z_guard + 0.55 * (zmax - z_guard)
    if "fb_hand_z" in marks:
        best, z_hand = marks.get("fb_guard_w", best), marks["fb_hand_z"]
        z_guard = min(z_hand - 0.01, zmax - 0.02)
    # where the shaft starts to bend: going down, the first slice whose middle leaves the shaft's line
    z_b = zmin + 0.30 * H
    for i in range(n, 0, -1):
        z0 = zmin + (i - 1) * dz
        if z0 > zmin + 0.30 * H:
            continue
        sl = slice_(z0, z0 + dz)
        if sl and abs((max(v.x for v in sl) + min(v.x for v in sl)) * 0.5 - xc) > 0.25 * half_w:
            z_b = z0 + dz
            break
    z_b = marks.get("fb_bend_z", z_b)
    ramp = 0.06 * H
    toe = Vector((0, math.cos(LIE), math.sin(LIE)))
    up = Vector((0, -math.sin(LIE), math.cos(LIE)))

    def place(v, bend):
        u, w = v.x - xc, v.z - z_b
        if w < 0:
            f = min(1.0, -w / ramp)
            a = bend * f * f * (3 - 2 * f)          # eased in over the first few centimetres of the bend
            u, w = u * math.cos(a) - w * math.sin(a), u * math.sin(a) + w * math.cos(a)
        # mesh -> stick frame: down the shaft (-z) is +Y, the bend (+x) is +Z, the thickness (y) is -X
        return Vector((-(v.y - yc), (z_hand - z_b) - w, u))

    blade = [v for v in V if v.z < z_b - 0.02 * H]

    def flatness(bend):
        ps = [place(v, bend) for v in blade]
        ts = [p.dot(toe) for p in ps]
        t0, t1 = min(ts), max(ts)
        lo_a = min(p.dot(up) for p, t in zip(ps, ts) if t < t0 + (t1 - t0) * 0.5)
        lo_b = min(p.dot(up) for p, t in zip(ps, ts) if t >= t0 + (t1 - t0) * 0.5)
        return abs(lo_a - lo_b)

    bend = min((math.radians(d * 0.5) for d in range(round(BEND_LEAST * 2), round(BEND_MOST * 2) + 1)), key=flatness)
    P_all = [place(v, bend) for v in V]
    # sized for the hands (the crossguard about two fists wide), then the sword's straight middle lengthened or
    # shortened so its blade's bottom touches the ice where the built stick's heel does (#31: the stick is longer
    # for short arms, and the whole sword scaled up with it looked oversized)
    k = 0.25 * S / max(best, 1e-4)
    z_top, z_bot = zmin + 0.55 * H, z_b + 0.03 * H
    h_min = min(p.dot(up) for p in P_all) * k
    grow = (STICK_LEN * math.sin(LIE) + h_min) / math.sin(LIE) / k        # along the shaft, in model units
    if marks.get("fb_fit_ice"):     # a bow is not a sword (#122): sized whole to touch the ice, its limbs unstretched
        grow = 0.0
    for i, (v, p) in enumerate(zip(V, P_all)):
        f = 1.0 if v.z <= z_bot else (0.0 if v.z >= z_top else (z_top - v.z) / (z_top - z_bot))
        P_all[i] = p + Vector((0, grow * f, 0))
    k_fix = STICK_LEN * math.sin(LIE) / -min(p.dot(up) for p in P_all)
    print("STICKMODEL sword middle %+.2f m longer; size %.3f (a hair's correction %.4f)" % (grow * k, k, k_fix / k))
    k = k_fix
    if BLADE_AHEAD:            # eased in over the upper half of the blade, so the neck reaches out to it
        for i, v in enumerate(V):
            f = max(0.0, min(1.0, (z_b - v.z) / (0.5 * (z_b - zmin))))
            P_all[i] = P_all[i] + toe * (BLADE_AHEAD / k * f * f * (3 - 2 * f))
    if "--blade-flat" in argv or "--blade-reach" in argv:
        strings = {vi for p in me.polygons if me.materials and me.materials[p.material_index].name.startswith("fb_bow_string") for vi in p.vertices}
        P_all = [q / k for q in blade_to_puck([p * k for p in P_all], [tuple(p.vertices) for p in me.polygons], strings, toe, up,
                                              "--blade-flat" in argv)]
    lows = [p * k for p in P_all if (p * k).dot(up) < -STICK_LEN * math.sin(LIE) + 0.01]
    print("STICKMODEL %s scale %.3f bend %+.1f deg, grip at %.2f of the hilt, bend from %.2f; blade on the ice %.2f..%.2f m"
          " along the toe from the heel; crossguard %.2f m wide" % (os.path.basename(path), k, math.degrees(bend),
          (z_hand - z_guard) / (zmax - z_guard), (z_b - zmin) / H, min(p.dot(toe) for p in lows) - STICK_LEN * math.cos(LIE),
          max(p.dot(toe) for p in lows) - STICK_LEN * math.cos(LIE), best * k))
    R = STICK_REST
    inv = skins[0].matrix_world.inverted()
    for v, p in zip(me.vertices, P_all):
        v.co = inv @ (R @ (p * k))
    me.update()
    ob.name = me.name = "Stick"
    for m in me.materials:
        if m.name.startswith("fb_"):      # fb_team (the tape: the game tints it) and a bow-stick's own parts keep theirs
            continue
        m.name = "fb_stick_model"
        for nd in m.node_tree.nodes if m.node_tree else []:
            if nd.type == "TEX_IMAGE" and nd.image:
                nd.image.name = "fb_stick_model"
    ob.parent = rig
    ob.matrix_world = skins[0].matrix_world.copy()
    ob.vertex_groups.clear()
    ob.vertex_groups.new(name="fb_stick").add(list(range(len(me.vertices))), 1.0, "REPLACE")
    ob.modifiers.new("Armature", "ARMATURE").object = rig
    si = [i for i, m in enumerate(me.materials) if m.name.startswith("fb_bow_string")]
    if BOW and si:
        # the string (#115): its nock point a little above the middle (the arrow rests on the bow hand); fb_string
        # carries it whole, fading to the ends, which stay on the stick, so a drawn string makes a V
        sv = sorted({vi for p in me.polygons if p.material_index in si for vi in p.vertices})
        lp = {vi: P_all[vi] * k for vi in sv}
        y0, y1 = min(p.y for p in lp.values()), max(p.y for p in lp.values())
        yn = (y0 + y1) * 0.5 - 0.04 * S
        if "fb_grip_z" in marks:      # the bow grip named by the model (#122): the arrow rests on the bow hand there
            yn = (z_hand - marks["fb_grip_z"]) * k - 0.07 * S
        BOW_NOCK.x, BOW_NOCK.y = 0.0, yn
        BOW_NOCK.z = sum(p.z for p in lp.values()) / len(lp)
        # a string on the far side from the blade (#122, the owner: "the bow string beneath the stick"): the raised
        # stick turns half round instead (skate_poses.bow), so the string still faces the archer, the blade away
        P.bow_nock, P.bow_grip, P.bow_brace = yn, yn + 0.07 * S, abs(BOW_NOCK.z)
        P.bow_under = BOW_NOCK.z < 0.0
        gs, gstr = ob.vertex_groups["fb_stick"], ob.vertex_groups.new(name="fb_string")
        for vi, p in lp.items():
            w = (p.y - y0) / max(yn - y0, 1e-4) if p.y < yn else (y1 - p.y) / max(y1 - yn, 1e-4)
            w = max(0.0, min(1.0, w))
            gs.add([vi], 1.0 - w, "REPLACE")
            gstr.add([vi], w, "REPLACE")
        print("BOW string %.2f m, nock %.2f m down the shaft, %.2f m off it (%s); the bow hand at %.2f m" % (
            y1 - y0, yn, BOW_NOCK.z, "under: the bow turns half round" if P.bow_under else "on the blade's side",
            P.bow_grip))


if STICK_MODEL and not GOALIE:
    fit_stick_model(STICK_MODEL)
else:
    stick_geo()


def arrow_geo(M, ln, bone, fletch="fb_team"):
    """An arrow along local -Z from its nock at M's origin, `ln` long: a wooden shaft, a steel head, three vanes."""
    a = Vector((0, 0, -1))
    box(M @ frame(a * (ln * 0.5), Vector((1, 0, 0)), a), (0.009 * S, ln, 0.009 * S), "fb_wood", bone)
    for x in (Vector((1, 0, 0)), Vector((0, 1, 0))):
        box(M @ frame(a * (ln + 0.02 * S), x, a), (0.026 * S, 0.06 * S, 0.004 * S), "fb_steel", bone)
    for ang in (0, 120, 240):
        x = Vector((math.cos(math.radians(ang)), math.sin(math.radians(ang)), 0))
        box(M @ frame(a * (0.07 * S) + x * 0.012 * S, x, a), (0.022 * S, 0.10 * S, 0.003 * S), fletch, bone)


if BOW and not GOALIE:
    # the nocked arrow (#115) on its own bone, built where it lies on the string at rest (fb_arrow rests where the stick
    # does); shown only during the bow clip's draw, fletched in the team colour like the stick's tape
    arrow_geo(STICK_REST @ Matrix.Translation(BOW_NOCK), 0.80 * S, "fb_arrow")

goalie_gear = None
banded = []         # faces of the team's bands on it: smooth, where the rest of the gear is flat
if GOALIE:
    if opt("--like"):           # a low-poly goalie's is in facets, as his body is (#570)
        import lowpoly_gear as GG
    else:
        import goalie_gear as GG
    goalie_gear, bands = GG.make(GOALIE_STYLE, GEAR_D, GEAR_AT)
    for pts, faces, bone in bands:
        vs = [bm.verts.new(p) for p in pts]
        for v in vs:
            vgroup_of[v] = bone
        for f in faces:
            face = bm.faces.new([vs[i] for i in f])
            face.material_index = MI["fb_team"]
            if not getattr(GG, "FLAT", False):
                banded.append(face)
gear_me = bpy.data.meshes.new("Gear")
body0 = skins[0]
inv = body0.matrix_world.inverted()
for v in bm.verts:
    v.co = inv @ v.co
bm.to_mesh(gear_me)
gear = bpy.data.objects.new("Gear", gear_me)
bpy.context.scene.collection.objects.link(gear)
for m in MATS:
    gear_me.materials.append(m)
gear.parent = rig
gear.matrix_world = body0.matrix_world.copy()
vg = {}
bm.verts.index_update()
bm.faces.index_update()
banded = {f.index for f in banded}
for v in bm.verts:
    n = vgroup_of[v]
    if n not in vg:
        vg[n] = gear.vertex_groups.new(name=n)
    vg[n].add([v.index], 1.0, "REPLACE")
bm.free()
mod = gear.modifiers.new("Armature", "ARMATURE")
mod.object = rig
for poly in gear_me.polygons:
    poly.use_smooth = poly.index in banded
print("GEAR verts", len(gear_me.vertices))
if goalie_gear:
    goalie_gear.data.transform(inv)
    goalie_gear.parent = rig
    goalie_gear.matrix_world = body0.matrix_world.copy()
    goalie_gear.modifiers.new("Armature", "ARMATURE").object = rig


# ---------------------------------------------------------------- a hooded cloak and a quiver (#115)
def make_cloak():
    """A hooded cloak modelled onto the body (the Greenskins' ranger, the owner: "an elf with a cloak"; its orc
    counterpart): a shell hanging from the shoulders behind the arms to mid-thigh and a hood round the back of the head,
    both a little off the body's own surface (measured per direction), double-sided, skinned like the body under them
    (the hood to the head and neck). Its texture is a patch of the character's own painted cloth, so team_shade.py's
    uniform rule shades the cloak as the uniform. And a leather quiver of arrows on the back, on the chest bone.
    -> (the cloak's mesh object, its back's distance behind the spine at the shoulder blades)."""
    from mathutils.kdtree import KDTree
    body = skins[0]
    mw = body.matrix_world
    me = body.data
    gname = {g.index: g.name for g in body.vertex_groups}
    arms = set(descendants(BONES["up_l"]) + descendants(BONES["up_r"]))
    legs = set(descendants(BONES["th_l"]) + descendants(BONES["th_r"]))
    headb = set(descendants(BONES["head"]))
    W = [mw @ v.co for v in me.vertices]
    wts = [{gname[g.group]: g.weight for g in v.groups if g.weight > 0.0} for v in me.vertices]

    def share(i, names):
        return sum(w for n, w in wts[i].items() if n in names)
    torso = [i for i in range(len(W)) if share(i, arms | legs | headb) < 0.3]
    head_v = [i for i in range(len(W)) if share(i, headb) >= 0.5]
    hx, hy = H0[BONES["hips"]].x, H0[BONES["hips"]].y
    kd = KDTree(len(torso))
    for j, i in enumerate(torso):
        kd.insert(W[i], j)
    kd.balance()
    # the patch of painted cloth: the biggest back-facing torso face whose colour is cloth (saturated, not skin-green,
    # not too dark or light)
    img = next((nd.image for m in me.materials if m and m.node_tree for nd in m.node_tree.nodes
                if nd.type == "TEX_IMAGE" and nd.image), None)
    uvl = me.uv_layers.active.data
    import numpy as np
    px = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(img.size[1], img.size[0], 4)
    tset = set(torso)
    best, patch = -1.0, None
    import colorsys
    seen = []
    earth = CLOAK_CLOTH == "earth"
    for poly in me.polygons:
        # the earth cloak (#141) takes its leather from anywhere on the torso (belts, straps, a jerkin), front too
        if not all(vi in tset for vi in poly.vertices) or (
                not earth and (mw.to_3x3() @ poly.normal).normalized().y < 0.3):
            continue
        uvs = [uvl[li].uv.copy() for li in poly.loop_indices]
        c = sum(uvs, Vector((0, 0))) / len(uvs)
        r, g, b, _ = px[int(min(0.999, c.y % 1.0) * img.size[1]), int(min(0.999, c.x % 1.0) * img.size[0])]
        h, sa, va = colorsys.rgb_to_hsv(float(r), float(g), float(b))
        seen.append((round(h * 360), round(sa, 2), round(va, 2)))
        if earth:
            if sa < 0.30 or not 0.28 < va < 0.58 or not 5 < h * 360 < 40:     # mid brown leather, not skin
                continue
        elif sa < 0.25 or not 0.15 < va < 0.8 or 55 < h * 360 < 175:
            continue
        area = abs((uvs[1] - uvs[0]).cross(uvs[2] - uvs[0]))
        if area > best:
            best, patch = area, (uvs[:3], c, (h * 360, sa, va))
    if patch is None:
        raise SystemExit("CLOAK found no cloth on the back to take its colour from; back faces (hue, sat, val): %s"
                         % sorted(seen)[::max(1, len(seen) // 40)])
    tri, cen, hsv = patch

    def uv_at(u, v):
        A, B, C = tri
        return cen + ((A - cen) * ((1 - u) * (1 - v)) + (B - cen) * (u * (1 - v)) + (C - cen) * v) * 0.6
    verts, faces, vw, uvs = [], [], [], []

    def weights_near(p, blend=None):
        _, j, _ = kd.find(p)
        w = {n: x for n, x in wts[torso[j]].items() if n not in arms | legs | headb}
        tot = sum(w.values())
        return {n: x / tot for n, x in w.items()} if tot > 0 else {BONES["hips"]: 1.0}

    def sheet(grid, wfn, uvfn, gap_in):
        """grid[r][c]: world points (outer layer); adds it and an inner layer facing in, joined at the rim."""
        R, C = len(grid), len(grid[0])
        base = len(verts)
        for layer in (0, 1):
            for r in range(R):
                for c in range(C):
                    p = grid[r][c]
                    if layer:
                        p = p - gap_in(r, c)
                    verts.append(p)
                    vw.append(wfn(r, c, grid[r][c]))
                    uvs.append(uvfn(r, c))
        for layer in (0, 1):
            o = base + layer * R * C
            for r in range(R - 1):
                for c in range(C - 1):
                    q = (o + r * C + c, o + r * C + c + 1, o + (r + 1) * C + c + 1, o + (r + 1) * C + c)
                    faces.append(q if layer else tuple(reversed(q)))

    def reach(pts, cen_, dirv, cone):
        """The farthest the body reaches from cen_ along dirv, among points within `cone` (cosine) of it."""
        far = None
        for q in pts:
            dq = q - cen_
            ln = dq.length
            if ln > 1e-6 and dq.dot(dirv) / ln > cone:
                far = dq.dot(dirv) if far is None else max(far, dq.dot(dirv))
        return far

    # the cloak: rows from the neck down to mid-thigh, columns round the back (+y is behind the character)
    tw = [W[i] for i in torso]
    z_top = H0[BONES["neck"]].z if BONES["neck"] else head("up_l").z + 0.05 * S
    z_bot = P.hip_z - 0.42 * P.L
    rows, cols = 16, 19
    grid, prev = [], None
    for r in range(rows):
        f = r / (rows - 1)
        z = z_top + (z_bot - z_top) * (f ** 0.85)
        span = 112 - 42 * min(1.0, f / 0.3)            # over the shoulders at the top, behind the arms lower down
        slab = [q for q in tw if abs(q.z - z) < 0.045 * S]
        row = []
        for c in range(cols):
            ph = math.radians(-span + 2 * span * c / (cols - 1))
            dv = Vector((math.sin(ph), math.cos(ph), 0.0))
            far = reach(slab, Vector((hx, hy, z)), dv, math.cos(math.radians(14))) if slab else None
            rad = (far if far is not None else 0.0) + 0.03 * S
            if prev is not None:
                rad = max(rad, prev[c] + 0.004 * S * (1.0 if r > 2 else 0.0))   # it drapes: never in under the row above
            row.append(rad)
        prev = row
        grid.append([Vector((hx + math.sin(math.radians(-span + 2 * span * c / (cols - 1))) * row[c],
                             hy + math.cos(math.radians(-span + 2 * span * c / (cols - 1))) * row[c], z))
                     for c in range(cols)])
    back = max(p.y for p in grid[rows // 3]) - hy
    sheet(grid, lambda r, c, p: weights_near(p), lambda r, c: uv_at(c / (cols - 1), r / (rows - 1)),
          lambda r, c: Vector((grid[r][c].x - hx, grid[r][c].y - hy, 0)).normalized() * 0.012 * S)
    # the hood: round the back, top and sides of the head, open at the face
    hc = sum((W[i] for i in head_v), Vector()) / len(head_v)
    hw = [W[i] for i in head_v]
    hrows, hcols = 11, 17
    hgrid, rads = [], []
    for r in range(hrows):
        th = math.radians(4 + 121 * r / (hrows - 1))
        row = []
        for c in range(hcols):
            ph = math.radians(-128 + 256 * c / (hcols - 1))
            dv = Vector((math.sin(th) * math.sin(ph), math.sin(th) * math.cos(ph), math.cos(th)))
            far = reach(hw, hc, dv, math.cos(math.radians(16)))
            row.append((dv, far))
        hgrid.append(row)
    med = sorted(f for row in hgrid for _, f in row if f is not None)
    med = med[len(med) // 2]
    hg = [[hc + dv * (min(f if f is not None else med, med * 1.35) + 0.03 * S) for dv, f in row] for row in hgrid]
    neck = BONES["neck"] or BONES["head"]

    def hood_w(r, c, p):
        th = 4 + 121 * r / (hrows - 1)
        u = max(0.0, min(1.0, (th - 95) / 30))
        return {BONES["head"]: 1 - u * 0.6, neck: u * 0.6} if neck != BONES["head"] else {neck: 1.0}
    sheet(hg, hood_w, lambda r, c: uv_at(c / (hcols - 1), r / (hrows - 1)),
          lambda r, c: (hg[r][c] - hc).normalized() * 0.010 * S)
    cm = bpy.data.meshes.new("Cloak")
    inv = mw.inverted()
    cm.from_pydata([inv @ v for v in verts], [], faces)
    cm.update()
    uvd = cm.uv_layers.new(name=me.uv_layers.active.name).data
    for poly in cm.polygons:
        poly.use_smooth = True
        for li in poly.loop_indices:
            uvd[li].uv = uvs[cm.loops[li].vertex_index]
    for m in me.materials:
        cm.materials.append(m)
    mi = next(i for i, m in enumerate(me.materials) if m and m.node_tree and any(nd.type == "TEX_IMAGE" and nd.image is img
                                                                                for nd in m.node_tree.nodes))
    for poly in cm.polygons:
        poly.material_index = mi
    ob = bpy.data.objects.new("Cloak", cm)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = rig
    ob.matrix_world = mw.copy()
    groups = {}
    for i, w in enumerate(vw):
        for n, x in w.items():
            if x <= 0:
                continue
            if n not in groups:
                groups[n] = ob.vertex_groups.new(name=n)
            groups[n].add([i], x, "REPLACE")
    ob.modifiers.new("Armature", "ARMATURE").object = rig
    skins.append(ob)
    print("CLOAK %d verts (cloak to %.2f m above the ice, %.2f m behind the spine; hood %.2f m round the head); cloth "
          "from the texture at hue %.0f sat %.2f val %.2f" % (len(verts), z_bot, back, med + 0.03 * S, *hsv))
    return back, z_top


if CLOAK and not GOALIE:
    back, z_top = make_cloak()
if CLOAK and not GOALIE and QUIVER:
    # the quiver: a leather tube slung across the back over the cloak, its mouth behind the left shoulder (the drawing
    # hand's), a few arrows' fletching out of it; on the highest spine bone
    spines = [n for n in BONES["spine"] + BONES["chest"] if n in H0]
    top = max(spines, key=lambda n: H0[n].z)
    hx, hy = H0[BONES["hips"]].x, H0[BONES["hips"]].y
    ax = Vector((0.30, 0.0, 1.0)).normalized()          # up and over toward its left (+x)
    ql, qr = 0.46 * S, 0.042 * S
    mouth = Vector((hx + 0.11 * S, hy + back + qr - 0.01 * S, z_top))
    base = mouth - ax * ql
    bm = bmesh.new()
    vgroup_of = {}
    M = frame(base, Vector((1, 0, 0)), ax) @ Matrix.Rotation(-math.pi / 2, 4, "X")     # local z along the axis
    tube(M, qr * 0.9, ql, "fb_leather", top, seg=12, r2=qr, cap=True)
    tube(M @ Matrix.Translation((0, 0, ql * 0.86)), qr * 1.08, 0.035 * S, "fb_grip", top, seg=12, cap=False)
    tube(M @ Matrix.Translation((0, 0, ql * 0.15)), qr * 1.02, 0.03 * S, "fb_grip", top, seg=12, cap=False)
    for j, (dx, dy) in enumerate(((0.0, 0.0), (0.45, 0.3), (-0.45, 0.25), (0.2, -0.45), (-0.25, -0.4))):
        o = mouth + Vector((dx * qr, dy * qr, 0.0)) + ax * (0.10 * S + 0.012 * S * j)
        ra = (ax + Vector((dx, dy, 0)) * 0.12).normalized()
        xa = ra.orthogonal().normalized()
        Mz = Matrix((xa, ra.cross(xa), ra)).transposed().to_4x4()     # local z along ra: the arrow points down into it
        Mz.translation = o
        arrow_geo(Mz @ Matrix.Rotation(math.radians(37 * j), 4, "Z"), 0.24 * S, top, fletch="fb_feather")
    qm = bpy.data.meshes.new("Quiver")
    for v in bm.verts:
        v.co = inv @ v.co
    bm.to_mesh(qm)
    q = bpy.data.objects.new("Quiver", qm)
    bpy.context.scene.collection.objects.link(q)
    for m in MATS:
        qm.materials.append(m)
    q.parent = rig
    q.matrix_world = body0.matrix_world.copy()
    q.vertex_groups.new(name=top).add(list(range(len(qm.vertices))), 1.0, "REPLACE")
    q.modifiers.new("Armature", "ARMATURE").object = rig
    bm.free()
    print("QUIVER on %s, %.2f m long, its mouth %.2f m above the ice" % (top, ql, mouth.z))

if tail:
    tail.blades = BLADE_PTS          # (measured since)
    print("TAIL", tail.make(skins))

# ---------------------------------------------------------------- bake the clips
clips = dict(SP.CLIPS)
if "--classic" in sys.argv:          # the skating before ticket 442 (skate_classic.py)
    import skate_classic
    clips = dict(skate_classic.CLIPS)
if GOALIE:
    clips = {k: v for k, v in clips.items() if k in ("idle", "skate_stride", "skate_glide", "fall", "getup", "celebrate",
                                                      "hockey_stop", "crossover", "crossover_r", "shoot_release", "check",
                                                      "poke", "deke", "deke_l", "spin", "spin_r", "shoot_windup",
                                                      "one_timer_ready")}
    clips.update(SP.GOALIE_CLIPS)
def stick_in_body(sol, td):
    """How deep (metres) the shaft (butt to the blade's bend) goes inside the chest or the head, roughly: the chest a
    capsule round the spine from above the belt to the neck, the head a ball; both sized from the shoulders (#31)."""
    T, d = td
    hp, hd = sol[BONES["hips"]][0], sol[BONES["head"]][0]
    hp = hp + (hd - hp) * 0.3
    ax = hd - hp
    head_c = hd + ax.normalized() * (0.5 * P.sh_x)
    rt, rh = 0.55 * P.sh_x, 0.45 * P.sh_x
    deep = 0.0
    for i in range(1, 17):
        q = T + d * (STICK_LEN * 0.8 * i / 16)
        u = max(0.0, min(1.0, (q - hp).dot(ax) / ax.length_squared))
        deep = max(deep, rt - (q - (hp + ax * u)).length, rh - (q - head_c).length)
    return deep


made = []
tail_deep = {}
worst = {}
inside = {}
let_go = {}
for name, spec in clips.items():
    fn, secs, loop = spec[:3]
    fps = spec[3] if len(spec) > 3 else FPS     # a clip may be baked finer (#173: the Monk's flurry, 60)
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    set_action(rig, act)
    for pb in rig.pose.bones:
        pb.rotation_quaternion = Quaternion()
    nfr = max(2, int(round(secs * fps)))
    frames = []
    for f in range(nfr + 1):
        t = f / nfr * secs if loop else min(secs, f / fps)
        frames.append((t, solve_in_reach(fn(t, P)), LET_GO[0]))
    gone = [f for f, fr in enumerate(frames) if fr[2]]
    if gone and not loop and not GOALIE:
        # in a move, once the bottom hand lets go it stays off until its last let-go frame: a hand that takes hold
        # for a few frames in between reads as popping off and on in a match (#42: the barbarian's wide deke); and a
        # short let-go late in the move stays off to the end, the hand taking hold again as the move blends out
        last = nfr if gone[-1] - gone[0] < 2 and gone[0] >= nfr // 2 else gone[-1]
        for f in range(gone[0], last + 1):
            if not frames[f][2]:
                frames[f] = (frames[f][0], solve_in_reach(fn(frames[f][0], P), force_go=True), True)
    if tail:
        deep, swing_deg = tail.pose([fr[1][0] for fr in frames], fps, loop)
        tail_deep[name] = " ".join(["%s %.0f" % (k, v * 100) for k, v in deep.items() if v > 0.005] + ["swing %.0f" % swing_deg])
    for f, (t, (sol, _, short), gone_f) in enumerate(frames):
        if gone_f:
            let_go.setdefault(name, []).append(f)
        for a, e in short.items():
            worst[(name, a)] = max(worst.get((name, a), 0.0), e)
        sb = stick_in_body(sol, _)
        if sb > 0.01:
            inside[name] = max(inside.get(name, (0.0, 0))[0], sb), f if sb >= inside.get(name, (0.0, 0))[0] else inside[name][1]
        key_pose(sol, f)
    made.append(name)
    print("CLIP", name, "frames", nfr + 1, "loop" if loop else "once")
if tail:
    print("TAILFIT how deep it still is in anything (cm), and its swing (degrees):", ", ".join(
        "%s: %s" % kv for kv in tail_deep.items()))
print("REACH hands short of their grip on the stick:", ", ".join("%s %s %.0f cm" % (c, a, e * 100) for (c, a), e in
                                                                 sorted(worst.items())) or "none")
print("LETGO the bottom hand lets go, out of reach of the shaft (frames):", ", ".join(
    "%s %s" % (c, ",".join(str(f) for f in fs)) for c, fs in sorted(let_go.items())) or "none")
print("INSIDE the stick through the body (deepest, at frame):", ", ".join("%s %.0f cm @%d" % (c, e * 100, fr) for c, (e, fr)
                                                                         in sorted(inside.items())) or "none")

# ---------------------------------------------------------------- check contacts (feet on the ice, blade at the puck)
dg = bpy.context.evaluated_depsgraph_get()


def lowest_gear_z(names):
    return None


report = {}
for name in made:
    act = bpy.data.actions[name]
    set_action(rig, act)
    fr = act.frame_range
    vals = []
    for f in (int(fr[0]), int((fr[0] + fr[1]) / 2), int(fr[1])):
        bpy.context.scene.frame_set(f)
        bpy.context.view_layer.update()
        pbs = rig.pose.bones["fb_stick"]
        Mst = rig.matrix_world @ pbs.matrix
        heel = Mst @ Vector((0, STICK_LEN / (rig.matrix_world.to_scale()[0]), 0))
        vals.append((round(heel.x, 3), round(-heel.y, 3), round(heel.z, 3)))
    report[name] = vals
print("HEEL", json.dumps(report))

# ---------------------------------------------------------------- textures, export
for img in bpy.data.images:
    if img.size[0] > TEX or img.size[1] > TEX:
        img.scale(min(TEX, img.size[0]), min(TEX, img.size[1]))
if RECOLOR:
    import recolor
    for img in bpy.data.images:
        if img.type == "IMAGE" and img.size[0] > 0 and not img.name.startswith("fb_"):   # (not the compositor's
            # Viewer Node, nor a modelled stick's texture, nor a goalie's gear)
            print("RECOLOR %s %s: %.1f%% of pixels moved" % (img.name, RECOLOR, recolor.recolor_image(img, RECOLOR) * 100))
set_action(rig, bpy.data.actions[made[0]])
bpy.context.scene.frame_set(0)
os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT), export_format="GLB", export_animations=True,
                          export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False,
                          export_def_bones=False, export_optimize_animation_size=True,
                          export_image_format="JPEG", export_jpeg_quality=86)
info = {"height": HEIGHT, "stick_len": STICK_LEN, "lie_deg": math.degrees(LIE), "L": P.L, "W": P.W, "hip_z": P.hip_z,
        "clips": made}
if CARRY:
    if opt("--blade-wide"):
        info["blade_wide"] = float(opt("--blade-wide"))     # stick_hands.gd: a fat blade stands further from the puck
    if CARRY == "hip":
        info["grip_gap"] = SP.HIP_GAP       # stick_hands.gd: how far apart this body's hands are, a share of the stick
    info["carry"] = CARRY       # skater_view.gd: a look with the hip carry gets the stickhandling layer (ticket 245)
    if UNDER:
        info["top_grip"] = "under"      # stick_hands.gd: the top hand beneath the stick
with open(os.path.splitext(os.path.abspath(OUT))[0] + ".json", "w") as fh:
    json.dump(info, fh, indent=1)
print("SKATER saved", OUT, "clips", len(made))
