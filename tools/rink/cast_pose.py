"""What the arenas' own characters do (#487), for build_patron.py --cast=: their clips, posed on fan_pose.py's rig.

drummer  two strokes a loop (the right fist at 0, the left halfway), so the game's beat and the picture stay together:
         "slow" (a heavy stroke now and then), "beat", "wild" (the whole body in it); "rest": the mallets lie on the drum
maid     a tray of tankards by her shoulder: "tray" (standing), "walk", "serve" (held out to somebody), "duck" (down, an arm
         over her head, the tray still level)
bearer   a lantern on a staff: "stand", "walk", "raise" (held high in both hands)
"""
import math

import bpy
from mathutils import Matrix, Vector

from fan_pose import RIGHT, FWD, UP, SIDE

# the drum as cast_props.py builds it: the head's middle, its tip toward the ice
DRUM_AT, DRUM_TIP = Vector((0, -1.62, 1.22)), 24.0
MALLET = 0.96            # its length; the fist holds it GRIP from its end
GRIP = 0.14


def ease(a, b, x):
    x = max(0.0, min(1.0, (x - a) / (b - a)))
    return x * x * (3 - 2 * x)


def hold(R, name, rot):
    """A posed bone's turn in the world set outright, about its head."""
    pb = R.rig.pose.bones[name]
    m = Matrix.Translation(R.world_head(name)) @ rot.to_4x4()
    loc, q, s = (R.W_INV @ m).decompose()
    old = pb.matrix.to_scale()
    pb.matrix = Matrix.LocRotScale(loc, q, old)
    bpy.context.view_layer.update()


STRIDE = 1.15            # m/s the ground goes by under a planted foot, at the clip's own pace (ArenaCast.STRIDE)


def steady(R, src="walk", v=STRIDE):
    """A walk's planted foot goes back at one speed (the clips' own hurries and lingers, which slides on a floor that goes by
    evenly): what to add to each ankle, m along the way, by the frame. Returns step(t), which puts the legs there for the
    moment t (0..1) of the walk being baked, and how long its loop is, s."""
    act = bpy.data.actions[src]
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    n = f1 - f0
    sc = bpy.context.scene
    R.rig.animation_data.action = act
    if len(act.slots):
        R.rig.animation_data.action_slot = act.slots[0]
    at = []
    for f in range(f0, f1):
        sc.frame_set(f)
        bpy.context.view_layer.update()
        at.append({s: R.world_head(s + "Foot") for s in SIDE})
    fps = sc.render.fps / sc.render.fps_base
    add = {}
    for s, o in (("Left", "Right"), ("Right", "Left")):
        down = [at[i][s].z < at[i][o].z for i in range(n)]
        first = next(i for i in range(n) if down[i] and not down[i - 1])
        k = next(i for i in range(1, n + 1) if not down[(first + i) % n])       # frames it stands
        mid = sum(at[(first + i) % n][s].y for i in range(k)) / k
        c = [0.0] * n
        for i in range(k):
            c[(first + i) % n] = mid + (i - (k - 1) / 2) * v / fps - at[(first + i) % n][s].y
        a, b = c[(first + k - 1) % n], c[first]
        for i in range(k, n):
            c[(first + i) % n] = a + (b - a) * ease(k - 1, n, i)
        add[s] = c

    def step(t):
        i = int(round(t * n)) % n
        for s in SIDE:
            up, lo, foot = s + "UpLeg", s + "Leg", s + "Foot"
            flat = R.bone_world(foot).to_3x3()
            H, K, A = R.world_head(up), R.world_head(lo), R.world_head(foot)
            a, b = (K - H).length, (A - K).length
            w = A + Vector((0, add[s][i], 0)) - H
            d = min(w.length, (a + b) * 0.998)
            u = w.normalized()
            bend = (K - H) - u * (K - H).dot(u) + FWD * 0.02
            bend = (bend - u * bend.dot(u)).normalized()
            ang = math.acos(max(-1.0, min(1.0, (a * a + d * d - b * b) / (2 * a * d))))
            E = H + (u * math.cos(ang) + bend * math.sin(ang)) * a
            R.aim(up, E - H)
            R.aim(lo, H + u * d - E)
            hold(R, foot, flat)

    return step, n / fps


def make(who, R, bake, add_prop, prop, drop):
    {"drummer": drummer, "maid": maid, "bearer": bearer}[who](R, bake, add_prop, prop, drop)


def drummer(R, bake, add_prop, prop, drop):
    tip = Matrix.Rotation(math.radians(DRUM_TIP), 3, "X")
    reach_ = MALLET - GRIP - 0.12           # from the fist to the middle of the mallet's head
    hits = {s: DRUM_AT + tip @ Vector((d.x * 0.34, 0.2, 0.17)) for s, d in SIDE.items()}

    def arms(lifts, wide):
        """lifts: how far up each mallet is, 0 on the drum to 1 over his head."""
        for s, d in SIDE.items():
            k = lifts[s]
            low = (FWD * 0.86 - UP * 0.5 - d * 0.12).normalized()
            high = (UP * 0.9 - FWD * 0.22 + d * (0.12 + wide)).normalized()
            way = (low * (1 - k) + (FWD * 0.6 + UP * 0.6) * (4 * k * (1 - k)) * 0.5 + high * k).normalized()
            a = hits[s] - low * reach_
            b = R.world_head(s + "Arm") + UP * R.arm() * 0.62 + FWD * R.arm() * 0.28 + d * R.arm() * (0.22 + wide)
            R.reach(s, a.lerp(b, k) + FWD * 0.12 * math.sin(math.pi * k), d - UP * 0.35 + FWD * 0.1)
            R.aim(s + "Hand", way)

    def trunk(lean, sway, look):
        for b in ("Spine", "Spine01"):
            y = R.bone_world(b).to_3x3() @ Vector((0, 1, 0))
            R.aim(b, y + FWD * lean + RIGHT * sway)
        R.bow(look)

    def lift(u, up, down):
        """One fist's way through a loop from its stroke (u 0): up by `up`, held, down in the last `down`."""
        return ease(0.02, up, u) * (1.0 - max(0.0, (u - (1 - down)) / down) ** 2.2 if u > 1 - down else 1.0)

    def pose(t, high, up, down, lean, sway, wide):
        r, l = lift(t % 1.0, up, down), lift((t + 0.5) % 1.0, up, down)
        trunk(lean * (1 - 0.8 * max(r, l)) + 0.05, sway * (l - r), 0.2 - 0.25 * max(r, l) * high)
        arms({"Right": r * high, "Left": l * high}, wide)

    def rest(t):
        trunk(0.08 + 0.02 * math.sin(math.tau * t), 0.0, 0.12)
        arms({"Right": 0.0, "Left": 0.0}, 0.0)

    def setup():
        rest(0.0)
        for s in SIDE:
            y = (R.bone_world(s + "Hand").to_3x3() @ Vector((0, 1, 0))).normalized()
            q = Vector((0, 0, 1)).rotation_difference(y)
            mid = R.world_head(s + "Hand") + y * (0.12 + MALLET / 2 - GRIP)
            add_prop(prop, s + "Hand", Matrix.Translation(mid) @ q.to_matrix().to_4x4(), MALLET)

    bake("rest", rest, setup=setup)
    bake("slow", lambda t: pose(t, 0.72, 0.5, 0.09, 0.16, 0.05, 0.0), frames_=60)
    bake("beat", lambda t: pose(t, 0.8, 0.5, 0.22, 0.16, 0.07, 0.04), frames_=30)
    bake("wild", lambda t: pose(t, 1.0, 0.45, 0.3, 0.3, 0.14, 0.14), frames_=30)
    drop.append("idle")
    print("CAST drummer: arm %.2f m, hands %s" % (R.arm(), [tuple(round(x, 2) for x in hits[s]) for s in SIDE]))


def maid(R, bake, add_prop, prop, drop):
    way = (RIGHT * 0.25 + UP).normalized()
    keep = {}

    def tray(off=Vector((0, 0, 0))):
        S = R.world_head("RightArm")
        R.reach("Right", S + RIGHT * 0.17 + FWD * 0.08 + UP * 0.10 + off, RIGHT * 0.5 - FWD * 0.3 - UP)
        if "rot" in keep:
            hold(R, "RightHand", keep["rot"])
        else:
            R.aim("RightHand", way)

    def setup():
        tray()
        keep["rot"] = R.bone_world("RightHand").to_3x3()
        add_prop(prop, "RightHand", Matrix.Translation(R.world_head("RightHand") + UP * 0.11 + RIGHT * 0.03), 0.58)

    def serve(t):
        k = ease(0.0, 0.25, t) * (1 - ease(0.75, 1.0, t))
        tray((FWD * 0.3 - RIGHT * 0.14 - UP * 0.2) * k)
        R.bow(0.18 * k)

    def duck(t):
        R.on_head(("Left",))
        R.bow(0.25)
        tray(RIGHT * 0.05 + UP * 0.02 * math.sin(math.tau * t))

    bake("tray", lambda t: tray(), setup=setup)
    step, long_ = steady(R)
    bake("walk_", lambda t: (step(t), tray()), src="walk")
    bake("serve", serve, frames_=60)
    bake("duck", duck, src="crouch")
    drop += ["idle", "walk", "crouch"]
    print("CAST maid: her walk goes %.2f m/s over the ground, a loop %.2f s" % (STRIDE, long_))


def bearer(R, bake, add_prop, prop, drop):
    keep = {}

    def staff(up, both=0.0):
        """The staff upright in the right fist, `up` m higher than carried; both: the left hand on it too."""
        S = R.rest_head("RightArm")
        body = R.world_head("Hips") - R.rest_head("Hips")
        at = S + body * 0.6 + RIGHT * 0.1 + FWD * 0.34 - UP * 0.26 + UP * up - RIGHT * 0.12 * both
        R.reach("Right", at, RIGHT * 0.6 - UP * 0.8)
        if "rot" in keep:
            hold(R, "RightHand", keep["rot"])
        else:
            R.aim("RightHand", (FWD * 0.75 - RIGHT * 0.6 + UP * 0.1).normalized())
        if both > 0.0:
            R.reach("Left", R.world_head("RightHand") - RIGHT * 0.1 - FWD * 0.0 - UP * 0.24, -RIGHT * 0.6 - UP * 0.8)
            R.aim("LeftHand", FWD * 0.6 + RIGHT * 0.6 + UP * 0.2)

    def setup():
        staff(0.0)
        keep["rot"] = R.bone_world("RightHand").to_3x3()
        y = keep["rot"] @ Vector((0, 1, 0))
        fist = R.world_head("RightHand") + y.normalized() * 0.07
        lo, hi = bounds(prop)
        size = max(hi - lo)
        mid = Vector((fist.x, fist.y, 0.1)) + (lo + hi) * 0.5 - Vector((0, 0, lo.z))
        add_prop(prop, "RightHand", Matrix.Translation(mid), size)

    bake("stand", lambda t: staff(0.012 * math.sin(math.tau * t)), setup=setup)
    step, long_ = steady(R)
    bake("walk_", lambda t: (step(t), staff(0.0)), src="walk")
    bake("raise", lambda t: (staff(0.52 + 0.03 * math.sin(math.tau * t), 1.0), R.bow(-0.25)))
    drop += ["idle", "walk"]
    print("CAST bearer: the walk goes %.2f m/s over the ground, a loop %.2f s" % (STRIDE, long_))


def bounds(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for o in new:
        if o.type == "MESH":
            for v in o.data.vertices:
                lo, hi = Vector(map(min, lo, v.co)), Vector(map(max, hi, v.co))
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    return lo, hi
