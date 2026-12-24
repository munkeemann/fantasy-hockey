"""The skating clips, as poses: what every skater does, written once and solved on any skeleton (build_skater.py).

A pose is a dict, in the skater's own space: x to its LEFT, y FORWARD, z UP, metres, the origin on the ice between
the skates (Skater.pos). Angles in degrees.

  hips:      (x, y, z) offset of the hips from where they stand at rest (z < 0 crouches)
  hips_rot, spine, chest, head: (pitch, roll, yaw): pitch + leans forward, roll + tilts to its left, yaw + turns to its
             left. hips_rot is in the skater's axes; the others bend from the bone below them.
  foot_l, foot_r: {"pos": (x, y, z) of the ankle (z: how far the ankle is lifted from where it stands on the ice),
             "rot": (pitch, roll, yaw) of the skate (pitch + toe down, roll + tips it to its left, yaw + toe turned
             to its left), "pole": where the knee points}
  stick:     {"T": the top hand's grip (the butt end), "B": the blade's heel, "anchor": "blade" (B is kept, on the
             ice: the stick turns about it and T slides along the shaft) or "hand" (T is kept, the stick points at B)}
  grip:      "both" (top hand at the butt, bottom hand down the shaft), "top" (only the top hand holds it)
  hand_l / hand_r: a free hand {"pos", "f" (where the fingers point), "p" (where the palm faces), "pole" (elbow)}
  spin:      degrees the whole pose turns about the vertical (spin-o-rama)

The stick blade is on the skater's LEFT (+x, a left-handed shot: right hand on top). Godot's model space has the
character's left at +x and its front at +z, so with this side the sim's blade() point (0.85 ahead, 0.35 to +x) is
where the blade lies; the view mirrors the model for the other side.

P (the body, measured by build_skater.py): L leg length (hip joint to ankle), W half the distance between the hip
joints, s the body's size against a 1.8 m person, hip_z the hip joints' height standing on skates, sh_z the
shoulders', goalie (bool), BLADE (x, y) where the puck sits on the blade (Skater.blade()), stick_len, lift (how
much higher than a person this body carries its stick's top, so its shorter arms reach it with both hands; #31).
"""
import math

PUCK = (0.35, 0.85)        # Skater.blade(): 0.35 m to the stick side, and ahead what build_skater --carry-z says (#511:
                           # by size, Skater.CARRY_Z)
BLADE_HALF = 0.14          # the puck sits this far along the blade from its heel


def lerp(a, b, u):
    if isinstance(a, (tuple, list)):
        return tuple(x + (y - x) * u for x, y in zip(a, b))
    return a + (b - a) * u


def ease(u):
    u = min(1.0, max(0.0, u))
    return u * u * (3 - 2 * u)


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def scale(a, k):
    return tuple(x * k for x in a)


def norm(v):
    l = math.sqrt(sum(x * x for x in v))
    return tuple(x / l for x in v) if l > 1e-9 else v


# How long a stick is for a body's height, both in inches (#509, Sean's chart: the middle of each row's
# heights and its shortest stick: the puck rides nearer the skates here than a person's, and a longer one puts the top
# hand far behind the hip).
STICK_CHART = [(41.0, 38.0), (49.0, 45.0), (57.0, 50.0), (63.5, 55.0), (71.0, 57.0)]
# where the top hand holds it, of a 1.8 m body: (out from the middle, ahead of the hips, over them), and how far along the hip it may be
TOP_LIKE = (0.46, 0.0, 0.05)
TOP_FRONT, TOP_BACK = 0.36, -0.12
TOP_BACK_FAT = 0.10      # ... and of the fat ones (build_all.HOLD_OUT): beside the belly, the arm not flung out behind it
TOP_BEND = 0.08          # m (a 1.8 m body): the top hand's this much inside the arm's reach at least: its elbow is bent
LOW_BEND = 0.03          # ... and the lower hand's: an arm at full stretch snaps its elbow about as he strides


def stick_for(height):
    """The stick's length, m, for a body `height` m tall: the chart's, on along its last rows' line for the giants."""
    h = height / 0.0254
    c = STICK_CHART
    for i in range(1, len(c)):
        if h <= c[i][0] or i == len(c) - 1:
            (a, la), (b, lb) = c[i - 1], c[i]
            inches = la + (lb - la) * (max(h, c[0][0]) - a) / (b - a)
            return inches * 0.0254


def heel(P, at=None, toe=None):
    """The blade's heel on the ice, for the puck at `at` (x, y), the blade's toe pointing along the shaft's line."""
    x, y = at if at is not None else PUCK
    tx, ty = toe if toe is not None else norm((x - P.top_x, y - P.top_y))
    return (x - tx * BLADE_HALF * P.s, y - ty * BLADE_HALF * P.s, 0.0)


def feet(P, xl, xr, yl=0.0, yr=0.0, zl=0.0, zr=0.0, rl=(0, 0, 0), rr=(0, 0, 0), pl=None, pr=None):
    return {"foot_l": {"pos": (xl, yl, zl), "rot": rl, "pole": pl or (0.25, 1, 0)},
            "foot_r": {"pos": (xr, yr, zr), "rot": rr, "pole": pr or (-0.25, 1, 0)}}


def carry(P, hz, dx=0.0, dy=0.0, dz=0.0, at=None):
    """The stick carried with its blade on the ice at the puck: the top hand in front of the belly or, for a body
    built with a low carry (P.carry "low", #38), down at the side of the hip. The stick is marked as carried, so
    carry_body() can set the body for it."""
    rise = P.low_z if getattr(P, "carry", "") in LOW_CARRIES else 0.06 * P.s + getattr(P, "lift", 0.0)
    T = (P.top_x + dx * P.s, P.top_y + dy * P.s, P.hip_z + hz + rise + dz * P.s)
    return {"stick": {"T": T, "B": heel(P, at), "anchor": "blade", "carry": 1.0}, "grip": "both"}


def carry_weight(st):
    """How much a pose's stick is the carry (0..1): a blend between the carry and a shot counts part way."""
    if "blend" in st:
        a, b, u = st["blend"]
        return (1 - u) * carry_weight(a) + u * carry_weight(b)
    return st.get("carry", 0.0)


# The low carry (#38). The owner, with a photo of a skater: "Idk why they're hunched over like that. I want them to hold
# the stick like this": chest up, the top hand low at the hip, the bottom arm long down the shaft, the blade out front.
# A skater carrying like that turns the chest toward the stick and drops the bottom hand's shoulder (which is also how
# these short arms reach the shaft), and bends the knees more instead of the back.
LOW_YAW = -20        # the chest turns this far, bringing the bottom hand's shoulder forward (- turns it to its right)
LOW_ROLL = 8         # and tips that shoulder down
LOW_CROUCH = 0.10    # deeper knees, of the leg's length


# The hip carry (ticket 245). The owner, with a photo of a skater carrying the puck: "have the dominant hand about 1/3 of
# the way down the shaft and the other hand near the top. today they hold the stick near the top with both hands around
# their sternum". The top hand at the stick's butt, out beside the hip with daylight between the arm and the body; the
# bottom hand a third of the way down, in front of the thigh, its arm nearly straight; the stick slanting across the
# body; knees bent, the chest open. It is the low carry with the top hand further out and the hands further apart.
HIP_YAW = -16        # the chest turns less than the low carry's: open, toward the play
HIP_ROLL = 8
HIP_CROUCH = 0.12
HIP_LEAN = 12        # degrees the body tips over the stick from the hips, and the chest again (ticket 263: the photo)
HIP_LOOK = 0.6       # of that lean the head takes back: the eyes a little down, toward the puck
HIP_GAP = 0.37       # the bottom hand this share of the stick's length below the top one (#509, Sean's drawings over two photos:
                     # 0.41 with the puck out on the forehand, 0.3 with it in front of him; StickHands slides between them)
# The hip carry's grip (tickets 261 and 263, the owner, with a photo of a skater carrying the puck: "the bottom hand is too
# far under. Use this as your gold standard"): both thumbs toward the blade, the top hand over the stick, the bottom one on
# its outer side with the back of the hand outside; which way each hand's fingers point off the shaft (x its left, ahead,
# up). StickHands has the same (OUT_TOP, OUT_BOTTOM).
# The top hand (#509, Sean, a close-up: "Notice now the wrist also points outward"): the forearm comes straight down, the wrist
# outside and above the shaft, the hand angled in from it, its back outward. (It lay over the stick, fingers out, before.)
HIP_OUT_TOP = (-0.05, -0.75, -0.65)
HIP_OUT_BOTTOM = (0.0, -0.78, -0.62)
# The Dragon-Knights' (the owner, 21 Dec: "make sure his dominant hand is lower on the shaft, with the hand on top. his off
# hand is near the top of the shaft, beneath the stick"): the lower hand rolled further over the shaft, the top hand's
# palm up under it, the fingers coming round from outside. StickHands has the same (UNDER_TOP, UNDER_BOTTOM).
UNDER_OUT_TOP = (0.87, -0.20, -0.40)
UNDER_OUT_BOTTOM = (0.45, -0.62, -0.62)
# where the elbows point (#509, Sean: "the elbows need to be up, not bent inwards"): the top arm's up and out,
# as in his drawing: the upper arm level, straight out from the shoulder, the forearm straight down from it to the hand at
# the hip; the lower one's out from his side, the forearm coming across to the stick. StickHands has the same (ELBOW_TOP, ELBOW_BOTTOM).
HIP_ELBOW = (-0.9, -0.15, 0.75)
HIP_ELBOW_LOW = (0.9, -0.45, -0.1)
ELBOW_HELD = 0.35        # of that the top elbow keeps in every other move with the hand on the stick
ELBOW_LEVEL = 0.05       # m (a 1.8 m body): the top elbow no higher than this over its shoulder: turned down until it isn't
LOW_CARRIES = ("low", "hip")


def carry_body(pose, P, w):
    """A body with the low or the hip carry sets its chest and knees for the stick while it carries it (w:
    carry_weight)."""
    kind = getattr(P, "carry", "")
    if w <= 0.0 or kind not in LOW_CARRIES:
        return pose
    yaw, roll, crouch = (HIP_YAW, HIP_ROLL, HIP_CROUCH) if kind == "hip" else (LOW_YAW, LOW_ROLL, LOW_CROUCH)
    out = dict(pose)
    p, r, y = out.get("chest", (0, 0, 0))
    out["chest"] = (p, r + roll * w, y + yaw * w)
    hp, hr, hy = out.get("head", (0, 0, 0))
    out["head"] = (hp, hr - roll * w, hy - yaw * w)        # the eyes stay on the play
    x, yy, z = out.get("hips", (0, 0, 0))
    out["hips"] = (x, yy, z - crouch * P.L * w)
    if kind == "hip":
        p, r, y = out["chest"]
        out["chest"] = (p + HIP_LEAN * w, r, y)
        p, r, y = out.get("hips_rot", (0, 0, 0))
        out["hips_rot"] = (p + HIP_LEAN * w, r, y)
        p, r, y = out["head"]
        out["head"] = (p - 2 * HIP_LEAN * HIP_LOOK * w, r, y)
    if kind == "hip" and "grip_gap" not in out and w > 0.5:
        out["grip_gap"] = HIP_GAP
    return out


BACK = 0.45      # how much of a pose's forward bend in the spine and chest is kept (#31: "hunched over while gliding")
HINGE = 0.7      # of the bend taken out of the back, this much tips the hips forward instead: a flat back


def flat_back(pose, P=None):
    """The skater bends at the hips with a flat back instead of curling over: most of the spine's and chest's forward
    bend moves to the hips, a little of it is dropped, and the head lifts by what was dropped so the eyes stay level.
    A body with P.upright (degrees) also leans that much less, its head lowered to match (a skater whose model reads
    hunched: the barbarian). Applied to every pose when it is solved (build_skater.solve)."""
    out = dict(pose)
    taken = 0.0
    for k in ("spine", "chest"):
        if k in out and out[k][0] > 0:
            p, r, y = out[k]
            out[k] = (p * BACK, r, y)
            taken += p * (1 - BACK)
    if taken:
        hp, hr, hy = out.get("hips_rot", (0, 0, 0))
        out["hips_rot"] = (hp + taken * HINGE, hr, hy)
        hd = out.get("head", (0, 0, 0))
        out["head"] = (hd[0] + taken * (1 - HINGE), hd[1], hd[2])
    up = getattr(P, "upright", 0.0) if P is not None else 0.0
    hp0 = out.get("hips_rot", (0, 0, 0))[0]
    if up and hp0 > 0:
        cut = min(up, hp0 * 0.8) * (1.0 - out.get("prone", 0.0))   # (#433: not on the belly)
        hp, hr, hy = out["hips_rot"]
        out["hips_rot"] = (hp - cut, hr, hy)
        hd = out.get("head", (0, 0, 0))
        out["head"] = (hd[0] + cut, hd[1], hd[2])
    return out


def merge(*ds):
    out = {}
    for d in ds:
        out.update(d)
    return out


# ---------------------------------------------------------------- skating
def skate_base(P, crouch=0.2):
    hz = -crouch * P.L
    return merge({"hips": (0, -0.05 * P.L, hz), "hips_rot": (20, 0, 0), "spine": (14, 0, 0), "chest": (10, 0, 0),
                  "head": (-32, 0, 0)}, carry(P, hz))


def idle(t, P):
    hz = -0.07 * P.L
    br = math.sin(t / 2.0 * 2 * math.pi)
    if getattr(P, "carry", "") == "hip":
        # standing with the stick at the hip (ticket 245, the owner's photo): a ready stance, not a soldier's: the skates
        # wide and a little split, the knees bent, the weight forward over them, breathing
        hz = -0.19 * P.L
        return merge({"hips": (0.01 * P.L, -0.02 * P.L, hz + 0.005 * P.L * br), "hips_rot": (20, 0, 0),
                      "spine": (13 + br, 0, 0), "chest": (10 + br, 5, -6), "head": (-30, -5, 6)},
                     feet(P, P.W + 0.15 * P.L, -P.W - 0.15 * P.L, yl=0.09 * P.L, yr=-0.07 * P.L, rl=(0, 0, 10),
                          rr=(0, 0, -12)),
                     carry(P, hz, dz=0.012 * br))
    return merge({"hips": (0, -0.02 * P.L, hz + 0.004 * P.L * br), "hips_rot": (8, 0, 0), "spine": (5 + br, 0, 0),
                  "chest": (3 + br, 0, 0), "head": (-10, 0, 0)},
                 feet(P, P.W + 0.06 * P.L, -P.W - 0.06 * P.L, rl=(0, 0, 8), rr=(0, 0, -8)),
                 carry(P, hz, dz=0.02 * br))


def glide(t, P):
    hz = -0.22 * P.L
    br = math.sin(t / 1.5 * 2 * math.pi)
    return merge(skate_base(P, 0.22), {"hips": (0, -0.05 * P.L, hz + 0.006 * P.L * br)},
                 feet(P, P.W * 0.95, -P.W * 0.95, yl=0.10 * P.L, yr=-0.05 * P.L), carry(P, hz, dz=0.01 * br))


# The stride (ticket 442, the owner: "I want them to move like real hockey players"), and both hands on the stick through all
# of it (ticket 444: "He shouldn't take his hand off his stick unless poking"). One cycle: the left skate's push (t 0..0.5), then
# the right's. A skate is set down under the body, carries the weight, is driven out to the side and back, the knee
# still bent, flicks off its toe and comes home low over the ice. The hips ride over the skate that carries,
# the shoulders turn against them, and the hands swing the stick across with the shoulders.
PUSH_END = 0.50      # of the cycle: the push is done, the skate leaves the ice
SET_DOWN = 0.86      # ... and it is back on the ice under the body, gliding, until its next push
# How far the push goes: the owner, seeing the leg driven out nearly straight (21 Dec): "he's extending way too hard lol.
# Undo that". The old stride's length, then: the knee stays bent.
PUSH_OUT, PUSH_BACK = 0.50, -0.30      # of the leg's length, from under the body


def push_foot(u, P, x1, y1, yaw=16.0, x0=None, y0=None, lift=0.09, knee=0.10):
    """One skate through its stride, u 0..1 from the start of its push: (x out from the middle, y, z lift, yaw out,
    pitch, roll in). x1, y1: where the push ends; yaw: how far the toe turns out in it; lift, knee: how high it comes
    home and how far ahead of the body the knee drives it, of the leg's length."""
    x0 = P.W * 0.30 if x0 is None else x0
    y0 = 0.10 * P.L if y0 is None else y0
    if u < PUSH_END:
        a = u / PUSH_END
        e = a ** 1.6                                    # the weight stays over it, then the drive
        flick = max(0.0, (a - 0.88) / 0.12)
        return (lerp(x0, x1, e), lerp(y0, y1, e), 0.03 * P.L * flick, lerp(yaw * 0.4, yaw, min(1.0, a * 1.6)),
                24 * flick, lerp(-3, 30, e))
    if u < SET_DOWN:
        b = (u - PUSH_END) / (SET_DOWN - PUSH_END)
        e = ease(b)
        z = 0.03 * P.L * max(0.0, 1 - b * 4) + math.sin(math.pi * b) * lift * P.L
        return (lerp(x1, x0, ease(min(1.0, b * 1.1))), lerp(y1, y0 + knee * P.L, e), z, lerp(yaw, yaw * 0.4, e),
                lerp(24, -4, ease(min(1.0, b * 1.6))), lerp(30, -3, ease(min(1.0, b * 1.15))))
    b = (u - SET_DOWN) / (1 - SET_DOWN)
    return (x0, lerp(y0 + knee * P.L, y0, b), 0.0, yaw * 0.4, lerp(-4, 0, min(1.0, b * 3)), -3)


def swing_carry(P, hz, side, k=1.0):
    """The stick in both hands, swung across the body with the shoulders: side +1 to its left, -1 to its right. The
    blade slides over the ice ahead of the hands."""
    return carry(P, hz, dx=0.07 * k * side, dy=0.05 * k * side, dz=0.015 * k * abs(side),
                 at=(PUCK[0] + 0.17 * k * side - 0.04 * k, PUCK[1] + 0.02 * k * side))


def stride(t, P):
    """The long stride at speed: the skates glide, so the blades turn out only a little."""
    w = 2 * math.pi * t
    c = math.cos(w)
    late = math.cos(w - 0.45)                       # the shoulders and the hands come after the hips
    hz = -0.20 * P.L - 0.03 * P.L * math.cos(2 * w + 0.5)
    sway = 0.09 * P.L
    x1, y1 = P.W * 0.55 + PUSH_OUT * P.L, PUSH_BACK * P.L
    lx, ly, lz, lyaw, lp, lr = push_foot(t % 1.0, P, x1, y1)
    rx, ry, rz, ryaw, rp, rr = push_foot((t + 0.5) % 1.0, P, x1, y1)
    return merge({"hips": (sway * c, (-0.06 + 0.015 * math.cos(2 * w)) * P.L, hz), "hips_rot": (24, -6 * c, -9 * late),
                  "spine": (16, 5 * c, 7 * late), "chest": (12, 5 * c, 11 * late), "head": (-40, -3 * c, -9 * late)},
                 feet(P, lx, -rx, yl=ly, yr=ry, zl=lz, zr=rz, rl=(lp, -lr, lyaw), rr=(rp, rr, -ryaw)),
                 swing_carry(P, hz, late, 0.75))


def start(t, P):
    """The first steps from a standstill: short, quick, nearly running on the toes: the toes turned well out, the push
    back more than sideways, the knee driven up and through, the body thrown forward over it."""
    w = 2 * math.pi * t
    c = math.cos(w)
    late = math.cos(w - 0.35)
    hz = -0.17 * P.L - 0.025 * P.L * math.cos(2 * w + 0.5)
    sway = 0.05 * P.L
    x1, y1 = P.W * 0.7 + 0.24 * P.L, -0.38 * P.L
    lx, ly, lz, lyaw, lp, lr = push_foot(t % 1.0, P, x1, y1, 44.0, x0=P.W * 0.7, y0=0.06 * P.L, lift=0.17, knee=0.12)
    rx, ry, rz, ryaw, rp, rr = push_foot((t + 0.5) % 1.0, P, x1, y1, 44.0, x0=P.W * 0.7, y0=0.06 * P.L, lift=0.17, knee=0.12)
    return merge({"hips": (sway * c, 0.02 * P.L, hz), "hips_rot": (31, -4 * c, -12 * late),
                  "spine": (18, 3 * c, 9 * late), "chest": (13, 3 * c, 14 * late), "head": (-50, -2 * c, -11 * late)},
                 feet(P, lx, -rx, yl=ly, yr=ry, zl=lz, zr=rz, rl=(lp, -lr * 0.6, lyaw), rr=(rp, rr * 0.6, -ryaw)),
                 swing_carry(P, hz, late, 1.25))


def c_cut(u, P, x1):
    """One skate through a C-cut going backwards, u 0..1: from under the body the heel turns out and the skate carves
    out to the side and forward, then hooks back in under it; the rest of the time it glides, carrying the weight."""
    x0, y0 = P.W * 0.85, -0.04 * P.L
    if u < 0.56:
        a = u / 0.56
        out = math.sin(math.pi * a) ** 0.9
        return (lerp(x0, x1, out), y0 + 0.30 * P.L * math.sin(math.pi * min(1.0, a * 1.15) * 0.9) * out ** 0.5, 0.0,
                lerp(-30, 22, ease(a)) * math.sin(math.pi * min(1.0, a * 1.02)) ** 0.4 if 0 < a < 0.98 else 0.0, 0.0, 22 * out)
    return (x0, y0, 0.0, 0.0, 0.0, 0.0)


def back(t, P):
    """Skating backwards: sat down on it, chest and head up facing the play, one skate after the other carving its C
    while the other carries, the hips swinging from side to side. The left skate cuts from t 0, the right from 0.5."""
    w = 2 * math.pi * t
    sw = math.sin(w - 0.3)
    hz = -0.25 * P.L - 0.012 * P.L * math.cos(2 * w)
    x1 = P.W * 0.85 + 0.36 * P.L
    lx, ly, lz, lyaw, lp, lr = c_cut(t % 1.0, P, x1)
    rx, ry, rz, ryaw, rp, rr = c_cut((t + 0.5) % 1.0, P, x1)
    return merge({"hips": (-0.07 * P.L * sw, -0.14 * P.L, hz), "hips_rot": (12, 4 * sw, 9 * sw),
                  "spine": (9, -3 * sw, -5 * sw), "chest": (6, -2 * sw, -5 * sw), "head": (-20, 0, 1 * sw)},
                 feet(P, lx, -rx, yl=ly, yr=ry, zl=lz, zr=rz, rl=(lp, -lr, lyaw), rr=(rp, rr, -ryaw)),
                 swing_carry(P, hz, -0.5 * sw, 0.8))


def crossover(t, P, side=1):
    """Turning to its left (side 1; -1: to its right), one cycle: the outside skate swings over in front of the inside
    one and sets down past it (t 0..0.45) while the inside one drives under and out behind; then the
    inside skate comes back round and the outside one pushes away to the side. The body leans in, the hands and the stick
    with it."""
    t %= 1.0
    w = 2 * math.pi * t
    hz = -0.23 * P.L + 0.02 * P.L * math.cos(2 * w)
    hipx, hipy = 0.10 * P.L, -0.05 * P.L
    wide = P.W + 0.38 * P.L                                   # the outside skate at the end of its push
    under = 0.24 * P.L                                        # how far the inside one goes past the middle
    if t < 0.45:
        a = t / 0.45
        e = ease(a)
        ox, oy, oz = lerp(-wide, P.W * 1.3, e), lerp(-0.16 * P.L, 0.20 * P.L, e), math.sin(math.pi * a) * 0.13 * P.L
        oroll, oyaw, op = lerp(26, 16, e), lerp(-10, 14, e), lerp(16, -3, ease(min(1.0, a * 2)))
    else:
        a = (t - 0.45) / 0.55
        e = a ** 1.5
        ox, oy, oz = lerp(P.W * 1.3, -wide, e), lerp(0.20 * P.L, -0.16 * P.L, e), 0.0
        oroll, oyaw, op = lerp(16, 26, e), lerp(14, -10, e), 16 * max(0.0, (a - 0.9) / 0.1)
    if t < 0.50:
        a = t / 0.50
        e = a ** 1.4
        ix, iy, iz = lerp(P.W * 1.5, -under, e), lerp(0.04 * P.L, -0.24 * P.L, e), 0.0
        iroll, iyaw, ip = lerp(16, 34, e), lerp(8, 16, e), 18 * max(0.0, (a - 0.85) / 0.15)
    else:
        a = (t - 0.50) / 0.50
        e = ease(a)
        ix, iy, iz = lerp(-under, P.W * 1.5, e), lerp(-0.24 * P.L, 0.04 * P.L, ease(min(1.0, a * 1.2))), math.sin(math.pi * a) * 0.08 * P.L
        iroll, iyaw, ip = lerp(34, 16, e), lerp(16, 8, e), lerp(18, 0, ease(min(1.0, a * 2)))
    sw = math.sin(w)
    pose = merge({"hips": (hipx, hipy, hz), "hips_rot": (20, 12, 8 + 7 * sw), "spine": (13, -2, -3 - 3 * sw),
                  "chest": (10, -3, -3 - 4 * sw), "head": (-32, -6, 14)},
                 feet(P, ix, ox, yl=iy, yr=oy, zl=iz, zr=oz, rl=(ip, iroll, iyaw), rr=(op, oroll, oyaw),
                      pl=(0.35, 1, 0), pr=(0.15, 1, 0)))
    pose = pose if side > 0 else mirror_legs(pose)
    # the hands go with the body into the turn, as far as both keep hold of the stick
    return merge(pose, carry(P, hz, dx=0.08 * side, dy=0.03, at=(PUCK[0] + 0.03 * side - 0.03, PUCK[1])))


def mirror_legs(pose):
    """The body and the skates mirrored left for right (the stick and the hands stay where they are)."""
    out = dict(pose)
    for k in ("hips_rot", "spine", "chest", "head"):
        if k in pose:
            p, r, y = pose[k]
            out[k] = (p, -r, -y)
    if "hips" in pose:
        x, y, z = pose["hips"]
        out["hips"] = (-x, y, z)
    fl, fr = pose["foot_l"], pose["foot_r"]

    def flip(f):
        x, y, z = f["pos"]
        p, r, yw = f["rot"]
        px, py, pz = f["pole"]
        return {"pos": (-x, y, z), "rot": (p, -r, -yw), "pole": (-px, py, pz)}
    out["foot_l"], out["foot_r"] = flip(fr), flip(fl)
    return out


def hockey_stop(t, P):
    """Both skates snapped across (toes to its right), shoulder width apart and dug in on their edges out in front, the
    hips swung round and sat back and down against the slide, the chest over the knees and still facing the way it was
    going, both hands on the stick."""
    a = ease(t / 0.15)
    sink = ease(min(1.0, t / 0.24)) - 0.35 * ease((t - 0.30) / 0.30)      # deepest as the edges bite, then up out of it
    hz = -lerp(0.14, 0.34, max(0.0, sink)) * P.L
    shake = math.sin(t * 60) * 0.005 * P.L * a * max(0.0, 1.0 - t / 0.45)
    return merge({"hips": (lerp(0, 0.02, a) * P.L, lerp(-0.05, -0.30, a) * P.L, hz + shake),
                  "hips_rot": (lerp(20, 6, a), lerp(0, 6, a), lerp(0, -62, a)), "spine": (lerp(14, 20, a), 0, lerp(0, 20, a)),
                  "chest": (lerp(10, 16, a), 0, lerp(0, 24, a)), "head": (lerp(-32, -30, a), 0, lerp(0, 22, a))},
                 feet(P, lerp(P.W, 0.12 * P.L, a), lerp(-P.W, -0.14 * P.L, a), yl=lerp(0.05, 0.40, a) * P.L,
                      yr=lerp(-0.05, -0.02, a) * P.L, rl=(0, lerp(0, -32, a), lerp(0, -80, a)),
                      rr=(0, lerp(0, -28, a), lerp(0, -76, a)), pl=(lerp(0.25, -1.0, a), lerp(1, 0.75, a), 0),
                      pr=(lerp(-0.25, -1.0, a), lerp(1, 0.75, a), 0)),
                 carry(P, hz, dx=0.05 * a, dy=-0.10 * a, dz=0.05 * a, at=(PUCK[0] + 0.02 * a, PUCK[1] - 0.10 * a)))


# ---------------------------------------------------------------- shooting
def shot_stance(P, hz, w=0.0):
    """Feet wide, side by side, the weight on the back (left) skate when w = 0, on the front (right) when w = 1."""
    return feet(P, P.W + 0.20 * P.L, -P.W - 0.16 * P.L, yl=-0.04 * P.L, yr=0.08 * P.L,
                zl=lerp(0, 0.02 * P.L, w), zr=0.0, rl=(lerp(0, 18, w), 0, 18), rr=(0, 0, -6))


def windup_pose(P, a):
    """a 0: addressing the puck; 1: the slapshot's backswing, the blade up high behind its left shoulder."""
    hz = -lerp(0.18, 0.24, a) * P.L
    T0 = carry(P, hz)["stick"]["T"]
    # the top hand low in front of the right of the belly, the shaft up across the chest and over the left shoulder
    # (#31: with the top hand at the chest, the shaft ran through the left shoulder and the short bottom arm let go)
    T1 = (0.05 * P.s, 0.45 * P.s, P.sh_z - 0.45 * P.s)
    B0 = heel(P)
    B1 = (0.85 * P.s, -0.25 * P.s, P.sh_z + 0.75 * P.s)
    return merge({"hips": (lerp(0, 0.06, a) * P.L, -0.06 * P.L, hz), "hips_rot": (14, lerp(0, 6, a), lerp(0, 24, a)),
                  "spine": (10, 0, lerp(0, 14, a)), "chest": (lerp(9, 4, a), lerp(0, 6, a), lerp(0, 20, a)),
                  "head": (-24, 0, lerp(0, -40, a))},
                 shot_stance(P, hz),
                 {"stick": {"T": lerp(T0, T1, a), "B": lerp(B0, B1, a), "anchor": "blade" if a < 0.05 else "hand",
                            "blade_on_ice": a < 0.05, "carry": 1.0 - a},     # starts from the carry, body and all (#38)
                  "grip": "both"})


def shoot_windup(t, P):
    return windup_pose(P, ease(t / 0.9))


def one_timer_ready(t, P):
    pose = windup_pose(P, 0.62)
    br = math.sin(t / 1.0 * 2 * math.pi)
    pose["hips"] = add(pose["hips"], (0, 0, 0.006 * P.L * br))
    pose["head"] = (-24, 0, -6)
    return pose


def shoot_release(t, P):
    """From the top of the backswing down through the puck (t 0.14) and up into the follow-through, the weight
    onto the front skate."""
    top = windup_pose(P, 1.0)
    if t < 0.14:
        a = ease(t / 0.14)
        hit = merge(windup_pose(P, 0.0), {"hips_rot": (16, -4, -8), "chest": (12, -4, -16), "head": (-22, 0, -4)})
        return blend(top, hit, a)
    hz = -0.18 * P.L
    a = ease((t - 0.14) / 0.30)
    hit = merge(windup_pose(P, 0.0), {"hips_rot": (16, -4, -8), "chest": (12, -4, -16), "head": (-22, 0, -4)})
    T2 = (-0.22 * P.s, 0.36 * P.s, P.sh_z - 0.30 * P.s)
    B2 = (-1.10 * P.s, 1.25 * P.s, P.sh_z - 0.05 * P.s)
    follow = merge({"hips": (-0.06 * P.L, 0.02 * P.L, hz), "hips_rot": (12, -6, -26), "spine": (8, -4, -14),
                    "chest": (6, -6, -22), "head": (-18, 0, 30)},
                   shot_stance(P, hz, 1.0),
                   {"stick": {"T": T2, "B": B2, "anchor": "hand"}, "grip": "both"})
    return blend(hit, follow, a)


# The snap, the wrist shot and the pass (ticket 446: they all shared the slap's wind-up). The puck is really drawn back:
# the view draws it this far from the sim's at the top of the wind-up (skater_view.gd WRIST_BACK and PASS_BACK: keep
# equal), the blade square behind it, both hands on the stick all the way through.
WRIST_BACK = (0.12, -0.38)     # m: out to the stick side, back beside the rear skate
PASS_BACK = (0.05, -0.24)
SWEEP = 0.07                   # s: from the drawn-back blade to where the puck was, in both releases


def low_shot(P, back, load, turn):
    """The puck drawn back by `back` (m) with the blade on the ice, the weight sat down on the rear skate by `load` 0..1,
    the shoulders turned away by `turn` degrees."""
    hz = -(0.17 + 0.05 * load) * P.L
    k = max(0.0, min(1.0, -back[1] / 0.38))
    st = carry(P, hz, dx=0.10 * k, dy=0.13 * k, dz=0.02 * k, at=(PUCK[0] + back[0], PUCK[1] + back[1]))
    return merge({"hips": (0.09 * load * P.L, -0.08 * P.L, hz), "hips_rot": (18, 4 * load, 0.35 * turn),
                  "spine": (14, 6 * load, 0.15 * turn), "chest": (13, 11 * load, 0.1 * turn), "head": (-34, -16 * load, -0.55 * turn)},
                 feet(P, P.W + 0.20 * P.L, -P.W - 0.13 * P.L, yl=-0.10 * P.L, yr=0.14 * P.L, rl=(0, 0, 24), rr=(0, 0, -4)),
                 st, {"grip_gap": HIP_GAP})


def low_follow(P, high, reach, turn):
    """The follow-through of a low shot: the blade up `high` m, pointing where the puck went, the weight on the front
    skate, the rear one trailing on its toe, the shoulders come round by `turn` degrees."""
    hz = -0.27 * P.L
    T = (-0.20 * P.s, 0.42 * P.s, P.hip_z + hz + 0.08 * P.s + 0.30 * high)
    B = (T[0] + 0.30 * P.s, T[1] + reach * P.s, high * P.s)
    return merge({"hips": (-0.07 * P.L, 0.04 * P.L, hz), "hips_rot": (22, -4, -0.4 * turn), "spine": (13, -2, -0.25 * turn),
                  "chest": (10, -3, -0.35 * turn), "head": (-34, 2, 0.9 * turn)},
                 feet(P, P.W + 0.14 * P.L, -P.W - 0.10 * P.L, yl=-0.42 * P.L, yr=0.16 * P.L, zl=0.03 * P.L, rl=(24, -10, 26),
                      rr=(0, 0, -4)),
                 {"stick": {"T": T, "B": B, "anchor": "hand"}, "grip": "both", "grip_gap": 0.36})


def wrist_windup(t, P):
    a = ease(t)
    return low_shot(P, scale(WRIST_BACK, a), a, 34 * a)


def pass_windup(t, P):
    a = ease(t)
    return low_shot(P, scale(PASS_BACK, a), 0.4 * a, 18 * a)


def low_release(t, P, back, load, turn, high, reach, round_, length):
    """Swept along the ice from drawn back to where the puck was, then up and out after it, held, and home to the
    carry."""
    through = low_shot(P, (-0.02, 0.10), 0.0, -8.0)
    if t < SWEEP:
        a = t / SWEEP
        return low_shot(P, lerp(back, (-0.02, 0.10), a), load * (1 - a), lerp(turn, -8.0, a))
    follow = low_follow(P, high, reach, round_)
    if t < SWEEP + 0.13:
        return blend(through, follow, ease((t - SWEEP) / 0.13))
    home = SWEEP + 0.13 + 0.10
    return follow if t < home else blend(follow, glide(0, P), ease((t - home) / (length - home)))


def wrist_release(t, P):
    return low_release(t, P, WRIST_BACK, 1.0, 34.0, 0.62, 0.95, 30.0, 0.55)


def snap_release(t, P):
    """No draw to speak of: the puck shot off the blade as it lies, all hands."""
    return low_release(t, P, (0.03, -0.14), 0.4, 10.0, 0.36, 0.92, 20.0, 0.45)


def pass_release(t, P):
    """The blade stays low, square to the pass, and points after it."""
    return low_release(t, P, PASS_BACK, 0.4, 18.0, 0.10, 0.74, 22.0, 0.45)


# ---------------------------------------------------------------- contact and moves
def check(t, P):
    """A shoulder lunge: low and driving forward, the right shoulder leading, the stick in close."""
    if t < 0.14:
        a = ease(t / 0.14)
    elif t < 0.34:
        a = 1.0
    else:
        a = 1.0 - ease((t - 0.34) / 0.22)
    base = glide(0, P)
    hz = -0.30 * P.L
    T = (-0.05 * P.s, 0.22 * P.s, P.hip_z + hz + 0.30 * P.s)
    B = (0.55 * P.s, 0.45 * P.s, 0.25 * P.s)
    hit = merge({"hips": (0, 0.08 * P.L, hz), "hips_rot": (26, -6, -18), "spine": (14, -4, -10), "chest": (10, -6, -14),
                 "head": (-34, 6, 14)},
                feet(P, P.W + 0.05 * P.L, -P.W - 0.10 * P.L, yl=0.32 * P.L, yr=-0.34 * P.L, rl=(0, 0, 10),
                     rr=(0, 8, -30)),
                {"stick": {"T": T, "B": B, "anchor": "hand"}, "grip": "both"})
    return blend(base, hit, a)


DEKE_REACH = 0.50     # m: keep equal to deke_hands.gd's CLIP_REACH (#42; the sim's DEKE_REACH is wider since #390: the
DEKE_BACK = 0.15      # m: keep equal to deke_hands.gd's CLIP_BACK    game's DekeHands lays the blade on the real puck)


def deke(t, P, side=-1):
    """A side-step with the puck: the body drops and shoves to its right (side -1) or left (+1), the puck pulled
    out on the blade, then back: wide on the stick's own side (+1), or across the body to the backhand (-1)."""
    a = math.sin(math.pi * min(1.0, t / 0.42)) if t < 0.42 else 0.0
    base = glide(0, P)
    hz = -0.28 * P.L
    sx = side
    # the puck to DEKE_REACH past the stick side toward the move and back, as the sim puts it (Skater.blade; #42, #44)
    far = PUCK[0] + DEKE_REACH if sx > 0 else -DEKE_BACK
    at = (PUCK[0] + (far - PUCK[0]) * a, PUCK[1] + 0.05 * a)
    shift = merge({"hips": (sx * 0.20 * P.L, -0.04 * P.L, hz), "hips_rot": (18, sx * 20, sx * 14), "spine": (12, sx * 6, 0),
                   "chest": (8, sx * 6, -sx * 12), "head": (-26, -sx * 14, -sx * 8)},
                  feet(P, P.W + (0.42 if sx > 0 else -0.05) * P.L, -P.W - (0.42 if sx < 0 else -0.05) * P.L,
                       yl=0.04 * P.L, yr=-0.02 * P.L, zl=0.0 if sx > 0 else 0.05 * P.L, zr=0.0 if sx < 0 else 0.05 * P.L,
                       rl=(0, sx * 14, 0), rr=(0, sx * 14, 0)),
                  carry(P, hz, dx=sx * 0.10, at=at))
    return blend(base, shift, a)


def spin(t, P, side=1):
    """Spin-o-rama: a full turn on the skates (to its left with side 1), the puck kept on the blade, round and on."""
    L = 0.62
    a = ease(min(1.0, t / L))
    pose = glide(0, P)
    pose = merge(pose, {"hips": (0, -0.02 * P.L, -0.26 * P.L), "spin": side * 360.0 * a,
                        "head": (-20, 0, side * 20 * math.sin(math.pi * a))})
    pose["foot_l"] = dict(pose["foot_l"], pos=(P.W * 0.7, 0.06 * P.L, 0.0))
    pose["foot_r"] = dict(pose["foot_r"], pos=(-P.W * 0.7, -0.02 * P.L, 0.03 * P.L * math.sin(math.pi * a)))
    return pose


def poke(t, P):
    """Poke check: the top hand fires the stick straight out along the ice, the bottom hand lets go."""
    if t < 0.12:
        a = ease(t / 0.12)
    elif t < 0.26:
        a = 1.0
    else:
        a = 1.0 - ease((t - 0.26) / 0.22)
    base = glide(0, P)
    hz = -0.30 * P.L
    out = merge({"hips": (0, 0.06 * P.L, hz), "hips_rot": (26, 4, -10), "spine": (14, 2, -8), "chest": (10, 4, -16),
                 "head": (-34, 0, 8)},
                feet(P, P.W + 0.06 * P.L, -P.W - 0.10 * P.L, yl=0.30 * P.L, yr=-0.30 * P.L, rr=(0, 6, -24)),
                {"stick": {"T": (-0.06 * P.s, 0.60 * P.s, P.hip_z + hz + 0.22 * P.s), "B": (0.30 * P.s, 2.1 * P.s, 0.0),
                           "anchor": "reach"},
                 "grip": "top",
                 "hand_l": {"pos": (0.62 * P.s, 0.05 * P.s, P.hip_z + hz + 0.22 * P.s), "f": (0.6, 0.2, -0.6), "p": (0, 0, -1),
                            "pole": (0.5, -1, -0.3)}})
    return blend(base, out, a) if a < 0.999 else out


# ---------------------------------------------------------------- down and up
def lying(P, k=1.0):
    """On its back, sliding: legs out in front, arms thrown out, the stick still in the right hand."""
    hz = -(P.hip_z - 0.13 * P.s)
    return {"hips": (0, -0.25 * P.L, hz), "hips_rot": (-78, 6, 0), "spine": (-6, 0, 0), "chest": (-4, 0, 0),
            "head": (28, 0, 12),
            "foot_l": {"pos": (P.W + 0.18 * P.L, 0.62 * P.L, 0.10 * P.L), "rot": (-60, 10, 20), "pole": (0.3, 0.2, 1)},
            "foot_r": {"pos": (-P.W - 0.10 * P.L, 0.70 * P.L, 0.18 * P.L), "rot": (-55, -10, -15), "pole": (-0.3, 0.2, 1)},
            "stick": {"T": (-0.55 * P.s, -0.25 * P.s, 0.12 * P.s), "B": (-0.9 * P.s, 1.0 * P.s, 0.0), "anchor": "blade"},
            "grip": "top",
            "hand_l": {"pos": (0.70 * P.s, -0.55 * P.s, 0.10 * P.s), "f": (1, -0.3, 0), "p": (0, 0, -1), "pole": (0.2, 0.3, 1)}}


def fall(t, P):
    """Knocked over: the skates go out from under it (0.35 s), then it slides on its back."""
    a = ease(t / 0.38)
    start = glide(0, P)
    mid = merge(glide(0, P), {"hips": (0, -0.12 * P.L, -0.30 * P.L), "hips_rot": (-30, 10, 10), "spine": (-6, 4, 0),
                              "chest": (-6, 4, 0), "head": (10, 0, 0)},
                feet(P, P.W + 0.1 * P.L, -P.W - 0.05 * P.L, yl=0.35 * P.L, yr=0.20 * P.L, zl=0.12 * P.L, zr=0.04 * P.L,
                     rl=(-30, 0, 10), rr=(-20, 0, -10)))
    if a < 0.5:
        return blend(start, mid, a * 2)
    end = lying(P)
    sl = math.sin(t * 9) * 0.01 * P.L * min(1.0, (t - 0.38) * 3) if t > 0.38 else 0.0
    end["hips"] = add(end["hips"], (0, 0, sl))
    return blend(mid, end, (a - 0.5) * 2)


def getup(t, P):
    """From its back to its knees (0.35 s), a skate under it, and up into a glide."""
    a = t / 0.8
    down = lying(P)
    kT, kB = (-0.10 * P.s, 0.40 * P.s, P.hip_z - 0.50 * P.L + 0.25 * P.s), heel(P)
    # the stick is longer than the hands-to-blade span here: the top hand grips it lower down, the butt standing up
    # past the hand, instead of the hand going up to the butt beside the head (#31)
    L = getattr(P, "stick_len", 1.0)
    slide = max(0.0, L - math.dist(kT, kB))
    kneel = {"hips": (0, -0.02 * P.L, -(P.hip_z - 0.46 * P.L - 0.07 * P.s)), "hips_rot": (24, 0, 0), "spine": (10, 0, 0),
             "chest": (8, 0, 0), "head": (-20, 0, 0),
             "foot_l": {"pos": (P.W + 0.05 * P.L, 0.30 * P.L, 0.0), "rot": (0, 0, 0), "pole": (0.2, 1, 0.3)},
             "foot_r": {"pos": (-P.W - 0.02 * P.L, -0.55 * P.L, 0.10 * P.L), "rot": (70, 0, 0), "pole": (-0.1, 0.3, -1)},
             "stick": {"T": kT, "B": kB, "anchor": "blade"},
             "grip": "both", "top_slide": slide, "grip_gap": min(0.9, (slide + 0.24 * P.s) / L)}
    up = glide(0, P)
    if a < 0.45:
        return blend(down, kneel, ease(a / 0.45))
    return blend(kneel, up, ease((a - 0.45) / 0.55))


# ---------------------------------------------------------------- the block (#154)
KNEEL_AT = 0.2      # s: down on the knee by here, held after (skater_view.gd KNEEL_AT; the sim's Match.BLOCK_DOWN is the
                    # time it takes in play: the view plays this part of the clip over it)


BLOCK_ROLL = -90.0   # degrees the stick turns about its shaft: the blade laid flat on the ice, toe out, not standing up off it


def block_pose(P):
    """Down on one knee to block a shot (#154, Sean: "crouches your character down to one knee in order to block shots
    easier"): the right knee on the ice with its skate behind, the left skate planted ahead, the body square to the
    shooter and leaning over the stick, the stick laid low across the front in the top hand: the blade flat on the ice
    out on the stick side, the shaft running across in front of the knees to the top hand low on the other side (these
    short arms can't take the shaft that low in both hands). The free hand is up in front of the chest, the palm to
    the shooter: a glove to stop the puck too."""
    hz = -(P.hip_z - 0.46 * P.L - 0.07 * P.s)
    hk = P.hip_z + hz                                   # the hips' height, kneeling
    B = (0.62 * P.s, 0.62 * P.s, 0.0)                   # the heel, the blade's toe out toward +x along the shaft's line
    T = (-0.34 * P.s, 0.42 * P.s, hk - 0.12 * P.s)      # the top hand, low in front of the right knee
    L = getattr(P, "stick_len", 1.0)
    slide = max(0.0, L - math.dist(T, B))
    sx = getattr(P, "sh_x", 0.2 * P.s)
    glove = (sx + 0.02 * P.s, 0.42 * P.s, hk + 0.30 * P.s)
    return merge({"hips": (0, 0.02 * P.L, hz), "hips_rot": (34, 0, 0), "spine": (6, 0, 0), "chest": (2, 0, 0),
                  "head": (-40, 0, 0)},
                 {"foot_l": {"pos": (P.W + 0.10 * P.L, 0.38 * P.L, 0.0), "rot": (0, 0, 12), "pole": (0.25, 1, 0.3)},
                  "foot_r": {"pos": (-P.W - 0.04 * P.L, -0.52 * P.L, 0.10 * P.L), "rot": (70, 0, 0),
                             "pole": (-0.1, 0.3, -1)}},
                 {"stick": {"T": T, "B": B, "anchor": "blade"}, "grip": "top", "top_slide": slide, "stick_roll": BLOCK_ROLL,
                  "hand_l": {"pos": glove, "f": (0.1, 0.2, 1.0), "p": (0.0, 1.0, 0.0), "pole": (0.8, -0.2, -0.6)}})


def block(t, P):
    """From the glide down to the knee over KNEEL_AT, then held (the view plays it back up for BLOCK_UP)."""
    return blend(glide(0, P), block_pose(P), ease(t / KNEEL_AT))


def celebrate(t, P):
    """Gliding on, the stick thrust up high in the top hand, out to that side, and the other fist pumped at the sky,
    twice. (Held across over the head in both hands, these short arms put the shaft over the face; #31.)"""
    w = 2 * math.pi * t / 0.6
    pump = 0.5 - 0.5 * math.cos(w)
    hz = -0.12 * P.L
    sx = getattr(P, "sh_x", 0.2 * P.s)
    T = (-(sx + 0.10 * P.s), 0.06 * P.s, P.sh_z + lerp(0.34, 0.46, pump) * P.s)
    B = add(T, (-0.45 * P.s, 0.12 * P.s, 0.88 * P.s))
    fist = (sx + 0.16 * P.s, 0.10 * P.s, P.sh_z + lerp(0.30, 0.44, pump) * P.s)
    return merge({"hips": (0, -0.02 * P.L, hz - 0.02 * P.L * pump), "hips_rot": (2, 0, 0), "spine": (-4, 0, 0),
                  "chest": (-8, 0, 0), "head": (-18, 0, 0)},
                 feet(P, P.W * 0.95, -P.W * 0.95, yl=0.12 * P.L, yr=-0.08 * P.L),
                 {"stick": {"T": T, "B": B, "anchor": "hand"}, "grip": "top",
                  "hand_l": {"pos": fist, "f": (0.25, 0.1, 1.0), "p": (0.0, 1.0, 0.0), "pole": (0.7, -0.3, -1.0)}})


# ---------------------------------------------------------------- the scorer's celebrations (#433)
# The owner: "make me some animations for celebrating a score. one will be skating towards center ice and sliding on
# the belly like a penguin. the other is dropping to one knee and pumping a fist."
# References read (#433): Theo Fleury's 1991 overtime goal, the classic centre-ice belly slide (Calgary v Edmonton, game
# 6), copied by Nail Yakupov in 2013, and Ovechkin's head-first slide after goal 895: a few hard strides, a dive with
# the arms thrown forward, then a long slide on the belly, chest and head up, legs straight out behind. Penguins
# toboggan the same way: on the belly, flippers held back at the sides, little kicks of the feet. Ovechkin's one-knee
# celebration ("drops to one knee, glides a few feet while giving a little fist pump"): down on the back knee at
# speed, the front skate planted, the stick kept in one hand, the other fist cocked and yanked down two or three times,
# then raised. The sim (Skater._cheer) skates him in and starts the slide's clip at the dive (cheer_t); the knee's
# clip runs from the goal. Both fit Match.GOAL_TIME (3.5 s) and are held at their end through a longer pause.
SLIDE_DIVE = 0.40      # s: from the skate into the dive, flat on the belly by here
SLIDE_LEN = 2.6        # s: the clip; the wiggle settles by its end, held after
KNEE_DOWN = 0.30       # s: down on the knee by here
KNEE_PULLS = (0.62, 1.07, 1.52)   # s: each fist pump's yank down
KNEE_LEN = 2.4         # s: the clip, the fist raised high at its end and held


def belly_pose(P, flap=0.0, kick=0.0, roll=0.0, arms=1.0):
    """Flat on the belly, sliding head first: the hips just off the ice, the chest and head up, the legs straight out
    behind, the skates' toes down. arms 1: the flippers back at the sides (a penguin), the free hand palm down, the
    stick in the top hand trailing back along the body; 0: both arms thrown forward (the dive). flap lifts the flippers
    (m, x s), kick the skates (one up, the other down), roll tips the body (degrees)."""
    s = P.s
    hz = -(P.hip_z - 0.15 * s)
    sx = getattr(P, "sh_x", 0.2 * s)
    L = getattr(P, "stick_len", 1.4)
    back_l = (sx + 0.14 * s, 0.02 * s, 0.20 * s + flap * s)            # the free flipper, out and back by the hips
    back_r = (-(sx + 0.14 * s), 0.02 * s, 0.20 * s + flap * s)         # the top hand, the stick in it
    fore_l = (sx * 0.8, 0.95 * s, 0.30 * s)
    fore_r = (-sx * 0.8, 0.95 * s, 0.30 * s)
    hl, hr = lerp(fore_l, back_l, arms), lerp(fore_r, back_r, arms)
    d_back = norm((-0.22, -1.0, -0.10))                                 # the stick trailing back, out a little
    d_fore = norm((-0.10, 1.0, -0.30))                                  # the stick thrown ahead, its blade to the ice
    d = norm(lerp(d_fore, d_back, arms))
    B = add(hr, scale(d, L))
    if B[2] < 0.03 * s:                                                 # never through the ice
        B = (B[0], B[1], 0.03 * s)
    # the ankles a little above the hips' height, the skates' toes down on the ice, their blades out behind; the target
    # past the legs' reach (the thighs swing back with the hips), so they lie straight
    az = 0.19 * s - getattr(P, "ank_z", 0.1 * s)
    return {"prone": 1.0, "hips": (0, 0.0, hz), "hips_rot": (88, roll, 0), "spine": (-7, -roll * 0.4, 0),
            "chest": (-10, 0, 0), "head": (-50, 0, 0),
            "foot_l": {"pos": (P.W + 0.04 * P.L, -1.15 * P.L, az + kick * P.L), "rot": (85, 0, 4), "pole": (0.1, 0.0, -1)},
            "foot_r": {"pos": (-P.W - 0.04 * P.L, -1.15 * P.L, az - kick * P.L), "rot": (85, 0, -4), "pole": (-0.1, 0.0, -1)},
            "stick": {"T": hr, "B": B, "anchor": "hand"}, "grip": "top",
            "hand_l": {"pos": hl, "f": lerp((0.1, 1.0, 0.0), (0.25, -1.0, 0.0), arms), "p": (0.0, 0.0, -1.0),
                       "pole": lerp((0.6, -0.2, -0.6), (0.6, 0.3, 1.0), arms)}}


def dive_pose(P):
    """Halfway into the dive: low over the knees, the body tipping forward past the skates, one skate kicking back,
    both arms reaching ahead."""
    hz = -0.50 * P.L
    sx = getattr(P, "sh_x", 0.2 * P.s)
    L = getattr(P, "stick_len", 1.4)
    T = (-sx * 0.9, 0.70 * P.s, P.hip_z + hz + 0.25 * P.s)
    return merge({"prone": 1.0, "hips": (0, 0.10 * P.L, hz), "hips_rot": (62, 0, 0), "spine": (0, 0, 0),
                  "chest": (0, 0, 0), "head": (-48, 0, 0)},
                 {"foot_l": {"pos": (P.W + 0.05 * P.L, 0.10 * P.L, 0.0), "rot": (10, 0, 6), "pole": (0.1, 1, -0.2)},
                  "foot_r": {"pos": (-P.W - 0.05 * P.L, -0.75 * P.L, 0.25 * P.L), "rot": (40, 0, -6),
                             "pole": (-0.1, 0.2, -1)}},
                 {"stick": {"T": T, "B": add(T, scale(norm((-0.1, 1.0, -0.55)), L)), "anchor": "hand"}, "grip": "top",
                  "hand_l": {"pos": (sx * 0.9, 0.70 * P.s, P.hip_z + hz + 0.25 * P.s), "f": (0.1, 1.0, -0.2),
                             "p": (0.0, 0.0, -1.0), "pole": (0.6, -0.2, -0.6)}})


def celebrate_slide(t, P):
    """The belly slide (#433), from the dive (the sim's cheer_t): skating, low, the dive with the arms thrown ahead,
    flat on the belly by SLIDE_DIVE, the arms swept back to the sides like a penguin's flippers, then sliding on with
    little kicks, flaps and a wiggle that settle by SLIDE_LEN."""
    if t < SLIDE_DIVE * 0.45:
        return blend(glide(0, P), dive_pose(P), ease(t / (SLIDE_DIVE * 0.45)))
    if t < SLIDE_DIVE:
        return blend(dive_pose(P), belly_pose(P, arms=0.0), ease((t - SLIDE_DIVE * 0.45) / (SLIDE_DIVE * 0.55)))
    arms = ease(min(1.0, (t - SLIDE_DIVE) / 0.35))
    k = max(0.0, 1.0 - max(0.0, t - 1.9) / (SLIDE_LEN - 1.9 - 0.05))   # the wiggle settles at the end
    w = 2 * math.pi * (t - SLIDE_DIVE) / 0.45
    on = min(1.0, (t - SLIDE_DIVE) / 0.3) * k
    return belly_pose(P, flap=0.05 * on * (0.5 - 0.5 * math.cos(w)), kick=0.05 * on * math.sin(w),
                      roll=6.0 * on * math.sin(w * 0.5), arms=arms)


def knee_pose(P, fist, chest=0.0, head=0.0, bounce=0.0):
    """Down on the back (right) knee, the front skate planted, the stick held in the top hand like a cane, its blade on
    the ice ahead out to that side, the butt standing up past the hand; the free fist at `fist` (0 down at the hip,
    1 cocked by the head, 2 punched high at the sky). chest: degrees more forward (the yank), head: degrees down."""
    hz = -(P.hip_z - 0.46 * P.L - 0.07 * P.s) - bounce * P.s
    hk = P.hip_z + hz
    sx = getattr(P, "sh_x", 0.2 * P.s)
    shz = P.sh_z - (P.hip_z - hk)                          # the shoulders' height kneeling
    B = (-0.58 * P.s, 0.62 * P.s, 0.0)
    T = (-(sx + 0.10 * P.s), 0.26 * P.s, hk + 0.06 * P.s)
    L = getattr(P, "stick_len", 1.0)
    slide = max(0.0, L - math.dist(T, B))
    low = (sx + 0.02 * P.s, 0.26 * P.s, shz - 0.32 * P.s)
    cock = (sx + 0.14 * P.s, 0.12 * P.s, shz + 0.22 * P.s)
    sky = (sx + 0.10 * P.s, 0.10 * P.s, shz + 0.50 * P.s)
    if fist <= 1.0:
        f_pos = lerp(low, cock, fist)
        f_f, f_p, f_pole = lerp((-0.3, 0.6, 0.5), (0.1, 0.2, 1.0), fist), (-1.0, 0.0, 0.0), \
            lerp((0.4, -1.0, -0.5), (1.0, -0.2, -0.5), fist)
    else:
        u = fist - 1.0
        f_pos = lerp(cock, sky, u)
        f_f, f_p, f_pole = (0.1, 0.2, 1.0), lerp((-1.0, 0.0, 0.0), (0.0, 1.0, 0.0), u), \
            lerp((1.0, -0.2, -0.5), (0.8, -0.3, -0.4), u)
    return merge({"hips": (0, 0.02 * P.L, hz), "hips_rot": (14 + chest * 0.4, 0, -6), "spine": (2 + chest * 0.3, 0, -4),
                  "chest": (chest * 0.3, -3, -4), "head": (-22 + head, 0, 4)},
                 {"foot_l": {"pos": (P.W + 0.10 * P.L, 0.40 * P.L, 0.0), "rot": (0, 0, 12), "pole": (0.25, 1, 0.3)},
                  "foot_r": {"pos": (-P.W - 0.04 * P.L, -0.52 * P.L, 0.10 * P.L), "rot": (70, 0, 0),
                             "pole": (-0.1, 0.3, -1)}},
                 {"stick": {"T": T, "B": B, "anchor": "blade"}, "grip": "top", "top_slide": slide,
                  "hand_l": {"pos": f_pos, "f": f_f, "p": f_p, "pole": f_pole}})


def celebrate_knee(t, P):
    """Down on one knee (#433) over KNEE_DOWN, the fist cocked on the way down, yanked down to the hip at each of
    KNEE_PULLS with the chest crunching over it and the head dropping (a yell), then punched high and held."""
    fist_keys = [(0.0, 0.0), (KNEE_DOWN, 1.0)]
    chest_keys = [(0.0, 0.0), (KNEE_DOWN, 0.0)]
    head_keys = [(0.0, 0.0), (KNEE_DOWN, -8.0)]
    for pt in KNEE_PULLS:
        fist_keys += [(pt - 0.14, 1.0), (pt, 0.0), (pt + 0.16, 0.6)]
        chest_keys += [(pt - 0.14, -4.0), (pt, 16.0), (pt + 0.16, 4.0)]
        head_keys += [(pt - 0.14, -12.0), (pt, 14.0), (pt + 0.16, 0.0)]
    end = KNEE_PULLS[-1]
    fist_keys += [(end + 0.42, 2.0), (KNEE_LEN, 2.0)]
    chest_keys += [(end + 0.42, -6.0), (KNEE_LEN, -6.0)]
    head_keys += [(end + 0.42, -18.0), (KNEE_LEN, -18.0)]
    pose = knee_pose(P, smooth_keys(t, fist_keys), smooth_keys(t, chest_keys), smooth_keys(t, head_keys),
                     bounce=0.015 * max(0.0, 1.0 - abs(t - KNEE_DOWN) / 0.12))
    if t < KNEE_DOWN:
        return blend(glide(0, P), pose, ease(t / KNEE_DOWN))
    return pose


# ---------------------------------------------------------------- the barbarian's swing (#63)
def smooth_keys(t, keys):
    """A smooth curve through keys [(t, value), ...] that never overshoots them (monotone cubic: a key where the curve
    turns back, and the first and last keys, are held for a moment); held flat outside them."""
    if t <= keys[0][0]:
        return keys[0][1]
    if t >= keys[-1][0]:
        return keys[-1][1]
    i = next(j for j in range(len(keys) - 1) if t <= keys[j + 1][0])

    def slope(j):
        if j <= 0 or j >= len(keys) - 1:
            return 0.0
        (ta, va), (tb, vb), (tc, vc) = keys[j - 1], keys[j], keys[j + 1]
        h0, h1 = tb - ta, tc - tb
        d0, d1 = (vb - va) / h0, (vc - vb) / h1
        if d0 * d1 <= 0.0:
            return 0.0
        return 3 * (h0 + h1) / ((2 * h1 + h0) / d0 + (h1 + 2 * h0) / d1)
    (t0, v0), (t1, v1) = keys[i], keys[i + 1]
    h = t1 - t0
    u = (t - t0) / h
    u2, u3 = u * u, u * u * u
    return ((2 * u3 - 3 * u2 + 1) * v0 + (u3 - 2 * u2 + u) * h * slope(i) + (-2 * u3 + 3 * u2) * v1
            + (u3 - u2) * h * slope(i + 1))


def keyed(t, keys):
    """Poses keyed in time [(t, pose), ...], every number in them along its own smooth_keys curve (the poses must have
    the same parts; text, like "both", is taken from the first)."""
    times = [k[0] for k in keys]

    def walk(vals):
        v0 = vals[0]
        if isinstance(v0, dict):
            return {k: walk([v[k] for v in vals]) for k in v0}
        if isinstance(v0, (tuple, list)):
            return tuple(walk([v[i] for v in vals]) for i in range(len(v0)))
        if isinstance(v0, (int, float)) and not isinstance(v0, bool):
            return smooth_keys(t, list(zip(times, vals)))
        return v0
    return walk([k[1] for k in keys])


def aim_dir(yaw, el):
    """A direction from its turn round the vertical (degrees: 0 straight ahead, + to its left) and its elevation."""
    y, e = math.radians(yaw), math.radians(el)
    return (math.cos(e) * math.sin(y), math.cos(e) * math.cos(y), math.sin(e))


SWING_START, SWING_HIT, SWING_END = 0.45, 0.55, 0.65     # s into "swing": the sweep starts, passes ahead, is past


def swing(t, P):
    """The barbarian's class ability, on Y (#63, the owner: "take a slow, hard swing with it's stick like a baseball bat"):
    a two-handed level swing with the hips turning, as a left-handed batter swings (the stick on its left, as in
    every clip; the view mirrors it for the other hand). The sim times its hits on the same numbers (SWING_*):
    0-0.45 s the wind-up, slow and big so others see it coming: both hands come up together by the butt, as a bat is
    held, and load the stick back over the left shoulder, its end up behind the head; the hips and chest coil to the
    left, the weight goes onto the back (left) skate and the front one lifts.
    0.45-0.65 s the swing (0.2 s): the front skate plants, the hips whip round to the right with the chest after them,
    and the stick sweeps round level at shoulder height, the arms reaching out: its far end points to the left at
    0.45 s, passes straight ahead at 0.55 s (the moment of contact, some 1.7 m out in front, about head high) and
    points to the right at 0.65 s.
    0.65-1.0 s (0.35 s): the follow-through wraps the stick up over the right shoulder, the chest turned right (to
    0.8 s), then everything comes back to the glide, the blade down at the puck, for the game's short fade to skating.
    The stick is keyed by where the top hand is and which way the stick points; the body by its angles."""
    if t <= 0.0 or t >= 1.0:
        return glide(0, P)
    g = glide(0, P)
    L, W, s = P.L, P.W, P.s
    gf = {k: g[k] for k in ("hips", "hips_rot", "spine", "chest", "head", "foot_l", "foot_r")}

    def body(hips, hips_rot, spine, chest, head, fl, fr):
        return {"hips": hips, "hips_rot": hips_rot, "spine": spine, "chest": chest, "head": head,
                "foot_l": {"pos": fl[0], "rot": fl[1], "pole": fl[2]}, "foot_r": {"pos": fr[0], "rot": fr[1], "pole": fr[2]}}

    back = (W + 0.26 * L, -0.06 * L, 0.0)        # the left skate, the back foot, takes the weight in the wind-up
    front = (-W - 0.34 * L, 0.06 * L, 0.0)       # the right skate steps out to here as the swing starts
    pl, pr = (0.30, 1, 0), (-0.30, 1, 0)
    pose = keyed(t, [
        (0.0, gf),
        (0.32, body((0.10 * L, -0.04 * L, -0.25 * L), (16, 4, 24), (6, 0, 10), (4, 4, 16), (-22, -4, -44),
                    (back, (0, 0, 22), pl), ((-W - 0.08 * L, 0.04 * L, 0.07 * L), (10, 0, -8), pr))),
        (0.40, body((0.11 * L, -0.04 * L, -0.26 * L), (16, 5, 28), (6, 0, 12), (4, 5, 18), (-22, -5, -50),
                    (back, (0, 0, 22), pl), ((-W - 0.16 * L, 0.06 * L, 0.06 * L), (6, 0, -10), pr))),
        (0.45, body((0.04 * L, -0.03 * L, -0.28 * L), (16, 2, 12), (6, 0, 10), (4, 2, 16), (-22, -2, -34),
                    (back, (4, 0, 14), pl), (front, (0, 0, -12), pr))),
        (0.55, body((-0.06 * L, -0.01 * L, -0.28 * L), (16, -4, -32), (6, 0, 0), (4, -4, 6), (-22, 4, 22),
                    (add(back, (-0.02 * L, 0, 0.02 * L)), (14, 0, -20), (-0.2, 1, 0)), (front, (0, 0, -28), pr))),
        (0.65, body((-0.09 * L, 0.0, -0.27 * L), (16, -5, -50), (6, 0, -6), (4, -5, -8), (-22, 5, 50),
                    (add(back, (-0.04 * L, 0.02 * L, 0.03 * L)), (18, 0, -34), (-0.4, 1, 0)), (front, (0, 0, -34), pr))),
        (0.80, body((-0.09 * L, -0.01 * L, -0.25 * L), (16, -4, -55), (6, 0, -12), (4, -4, -18), (-20, 4, 60),
                    (add(back, (-0.04 * L, 0.02 * L, 0.03 * L)), (18, 0, -36), (-0.4, 1, 0)), (front, (0, 0, -34), pr))),
        (1.0, gf),
    ])
    # the stick: the top hand (at the butt) round the body (its turn, its distance out from the middle, its height) and
    # the way the stick points from it (turn, elevation); the bottom hand just below it, as on a bat
    T0, B0 = g["stick"]["T"], g["stick"]["B"]
    d0 = norm(tuple(b - a for a, b in zip(T0, B0)))
    psi0, r0 = math.degrees(math.atan2(T0[0], T0[1])), math.hypot(T0[0], T0[1])
    yaw0, el0 = math.degrees(math.atan2(d0[0], d0[1])), math.degrees(math.asin(d0[2]))
    st = keyed(t, [
        (0.0, {"hand": (psi0, r0, T0[2]), "aim": (yaw0, el0), "carry": 1.0, "gap": 0.36}),
        (0.16, {"hand": (10, 0.42, lerp(T0[2], P.sh_z - 0.12 * s, 0.5)), "aim": (lerp(yaw0, 142, 0.5), lerp(el0, 48, 0.5)),
                "carry": 0.0, "gap": 0.20}),
        (0.32, {"hand": (86, 0.35, P.sh_z - 0.12 * s), "aim": (142, 48), "carry": 0.0, "gap": 0.14}),
        (0.40, {"hand": (90, 0.35, P.sh_z - 0.10 * s), "aim": (148, 52), "carry": 0.0, "gap": 0.14}),
        (0.45, {"hand": (48, 0.35, P.sh_z - 0.15 * s), "aim": (90, 14), "carry": 0.0, "gap": 0.14}),
        (0.55, {"hand": (-15, 0.44, P.sh_z - 0.17 * s), "aim": (0, 7), "carry": 0.0, "gap": 0.14}),
        (0.65, {"hand": (-55, 0.40, P.sh_z - 0.16 * s), "aim": (-90, 10), "carry": 0.0, "gap": 0.14}),
        (0.80, {"hand": (-88, 0.34, P.sh_z - 0.10 * s), "aim": (-158, 48), "carry": 0.0, "gap": 0.14}),
        (1.0, {"hand": (psi0, r0, T0[2]), "aim": (yaw0, el0), "carry": 1.0, "gap": 0.36}),
    ])
    psi, r, z = st["hand"]
    T = (r * math.sin(math.radians(psi)), r * math.cos(math.radians(psi)), z)
    pose["stick"] = {"T": T, "B": add(T, aim_dir(*st["aim"])), "anchor": "hand", "carry": st["carry"]}
    pose["grip"] = "both"
    pose["grip_gap"] = st["gap"]
    return pose


# ---------------------------------------------------------------- the Ranger's arrow (#115)
BOW_ROLL = -50.0     # degrees the bow-stick turns about its shaft when raised: its blade out to the bow arm's side, not
#                      into the body (the string still faces the skater enough to be drawn to the cheek)
BOW_ROLL_UNDER = 180.0   # a bow-stick strung on the far side from its blade (#122): half round, the string toward the
#                          skater and the blade toward the target, clear of the body
BOW_REACH, BOW_NOCKED, BOW_FULL, BOW_LOOSE, BOW_TIME = 0.15, 0.28, 0.40, 0.45, 0.75   # Match.BOW_LOOSE, BOW_TIME


def bow(t, P):
    """The Ranger's class ability, on Y (#115, the owner: "Their active is drawing an arrow from their quiver and shooting
    an enemy with their hockey stick, which is also a bow"). The stick is the bow-stick (#122, tools/skaters/prep_stick.py:
    the stick itself the bow, strung on the side away from the blade), held by the top hand at its bow grip. The
    sim looses the arrow at BOW_LOOSE (Match.BOW_LOOSE) and the view draws its flight; the arrow in the hands (the
    fb_arrow bone, build_skater.py) shows from BOW_REACH to the loose.
    0-0.15 s the bottom hand lets go and reaches back over its shoulder to the quiver; the chest starts to turn.
    0.15-0.40 s it brings an arrow forward while the top hand lifts the stick upright in front of the body, the arm out
    straight ahead at shoulder height, the bow's string facing the skater; the arrow is nocked (0.28 s) and the string
    drawn back to the cheek (0.40 s). 0.40-0.45 s held at full draw. 0.45 s the loose: the string snaps back, the
    drawing hand springs back and open. 0.45-0.75 s the follow-through, then back to the glide, the bottom hand taking
    the shaft again as the clip blends back into skating."""
    g = glide(0, P)
    if t <= 0.0 or t >= BOW_TIME:
        return g
    L, W, s = P.L, P.W, P.s
    sx = getattr(P, "sh_x", 0.2 * s)
    arm = getattr(P, "arm", 0.55 * s)
    crouch = -0.10 * L
    shz = P.sh_z + crouch * 0.9
    turn = 38.0                                           # the hips, spine and chest together turn the bow arm forward
    # the bow hand: straight ahead of the drawing cheek, as far out as the arm reaches
    srx, sry = -sx * math.cos(math.radians(turn)), sx * math.sin(math.radians(turn))
    gx, gz = 0.03 * s, shz + 0.08 * s
    out = 0.93 * arm + 0.065 * s
    gy = sry + math.sqrt(max(0.04 * s * s, out * out - (gx - srx) ** 2 - (gz - shz) ** 2))
    G = (gx, gy, gz)
    cheek = (0.055 * s, 0.07 * s, shz + 0.17 * s)
    grip = getattr(P, "bow_grip", 0.55 * getattr(P, "stick_len", 1.5))
    brace = getattr(P, "bow_brace", 0.11 * s)
    roll = BOW_ROLL_UNDER if getattr(P, "bow_under", False) else BOW_ROLL
    nock_y = getattr(P, "bow_nock", grip - 0.07 * s)
    d_bow = aim_dir(180, -80)                              # butt to blade: down, the top leaning toward the target
    T_bow = add(G, scale(d_bow, -grip))
    string = (gx, gy - brace, gz + (grip - nock_y) * 0.98)  # the string's nock point at rest, in front of the face

    gf = {k: g[k] for k in ("hips", "hips_rot", "spine", "chest", "head", "foot_l", "foot_r")}

    def body(hips, hips_rot, spine, chest, head, fl, fr):
        return {"hips": hips, "hips_rot": hips_rot, "spine": spine, "chest": chest, "head": head,
                "foot_l": {"pos": fl[0], "rot": fl[1], "pole": fl[2]}, "foot_r": {"pos": fr[0], "rot": fr[1], "pole": fr[2]}}
    fl = ((W + 0.12 * L, -0.10 * L, 0.0), (0, 0, 18), (0.3, 1, 0))
    fr = ((-W - 0.10 * L, 0.10 * L, 0.0), (0, 0, -4), (-0.25, 1, 0))
    aimed = body((0, -0.02 * L, crouch), (6, 0, 14), (4, 0, 10), (2, 0, 14), (-6, 0, -38), fl, fr)
    pose = keyed(t, [
        (0.0, gf),
        (0.15, body((0, -0.03 * L, crouch), (8, 0, 8), (5, 0, 6), (3, 0, 8), (-8, 0, -22), fl, fr)),
        (0.30, aimed),
        (0.45, aimed),
        (0.55, body((0, -0.03 * L, crouch), (6, 0, 12), (4, 0, 8), (0, 0, 12), (-4, 0, -32), fl, fr)),
        (BOW_TIME, gf),
    ])
    T0, B0 = g["stick"]["T"], g["stick"]["B"]
    d0 = norm(tuple(b - a for a, b in zip(T0, B0)))
    yaw0, el0 = math.degrees(math.atan2(d0[0], d0[1])), math.degrees(math.asin(d0[2]))
    lift = add(lerp(T0, T_bow, 0.5), (0.0, 0.0, 0.15 * s))
    st = keyed(t, [
        (0.0, {"T": T0, "aim": (yaw0, el0), "slide": 0.0, "carry": 1.0, "roll": 0.0}),
        (0.15, {"T": lift, "aim": (110, -55), "slide": grip * 0.6, "carry": 0.0, "roll": roll * 0.6}),
        (0.28, {"T": T_bow, "aim": (180, -80), "slide": grip, "carry": 0.0, "roll": roll}),
        (0.45, {"T": T_bow, "aim": (180, -80), "slide": grip, "carry": 0.0, "roll": roll}),
        (0.55, {"T": add(T_bow, (0.0, -0.03 * s, -0.06 * s)), "aim": (180, -78), "slide": grip, "carry": 0.0,
                "roll": roll}),
        (BOW_TIME, {"T": T0, "aim": (yaw0, el0), "slide": 0.0, "carry": 1.0, "roll": 0.0}),
    ])
    pose["stick_roll"] = st["roll"]
    pose["stick"] = {"T": st["T"], "B": add(st["T"], aim_dir(*st["aim"])), "anchor": "hand", "carry": st["carry"]}
    pose["top_slide"] = st["slide"]
    pose["bow_hold"] = 0.12 <= t <= 0.62
    rest_l = (0.14 * s, 0.32 * s, P.sh_z - 0.30 * s)
    quiver = (0.03 * s, -0.15 * s, shz + 0.26 * s)
    hold = {"f": (-0.3, 1.0, 0.0), "p": (-1.0, 0.0, 0.0), "pole": (1.0, -0.6, 0.3)}
    hand = keyed(t, [
        (0.0, {"pos": rest_l, "f": (0.2, 0.6, -0.7), "p": (-0.5, 0.0, -0.5), "pole": (0.8, -0.4, -0.4)}),
        (0.11, {"pos": quiver, "f": (-0.1, -0.5, 1.0), "p": (-0.3, -1.0, 0.0), "pole": (0.7, 0.4, 0.8)}),
        (BOW_REACH, {"pos": add(quiver, (0.0, 0.0, 0.03 * s)), "f": (-0.1, -0.3, 1.0), "p": (-0.3, -1.0, 0.0),
                     "pole": (0.7, 0.4, 0.8)}),
        (0.22, {"pos": lerp(quiver, string, 0.6), "f": (-0.3, 0.8, 0.4), "p": (-1.0, 0.0, 0.0), "pole": (1.0, -0.3, 0.4)}),
        (BOW_NOCKED, dict(hold, pos=string)),
        (BOW_FULL, dict(hold, pos=cheek)),
        (BOW_LOOSE, dict(hold, pos=add(cheek, (0.0, -0.01 * s, 0.0)))),
        (0.52, {"pos": add(cheek, (0.12 * s, -0.12 * s, 0.03 * s)), "f": (0.5, 0.2, 0.7), "p": (1.0, 0.2, 0.0),
                "pole": (1.0, -0.4, 0.0)}),
        (BOW_TIME, {"pos": rest_l, "f": (0.2, 0.6, -0.7), "p": (-0.5, 0.0, -0.5), "pole": (0.8, -0.4, -0.4)}),
    ])
    pose["hand_l"] = hand
    pose["grip"] = "top"
    pose["draw"] = 0.0 if t < BOW_NOCKED or t >= BOW_LOOSE else ease((t - BOW_NOCKED) / (BOW_FULL - BOW_NOCKED))
    pose["arrow"] = 1.0 if BOW_REACH <= t < BOW_LOOSE else 0.0
    # in and out of the glide, the bottom hand leaving and taking the shaft
    if t < 0.08:
        return blend(g, pose, ease(t / 0.08))
    if t > 0.62:
        return blend(pose, g, ease((t - 0.62) / (BOW_TIME - 0.62)))
    return pose


# ---------------------------------------------------------------- the Sorcerer's ice wall (#126)
CAST_UP, CAST_AT, CAST_TIME = 0.22, 0.35, 0.7   # s into "cast": the staff is up, strikes the ice (Match.CAST_AT, CAST_TIME)


def cast(t, P):
    """The Sorcerer's class ability, on Y (#126, the owner: "I like ice wall for the active"): the stick held as a staff,
    raised, then swept down to strike the ice in front of her, where the wall rises.
    0-0.22 s both hands bring the stick up in front of the face, the blade high over the head, the chest leaning back a
    little; 0.22-0.28 s held up there; 0.28-0.35 s swept down and forward, the blade striking the ice ahead of the
    skates at CAST_AT (the sim raises the wall then: Match.CAST_AT); held to 0.45 s, the chest over it; then back to the
    glide by CAST_TIME. The stick is keyed like the swing's: the top hand (round the body, out, up) and its aim."""
    if t <= 0.0 or t >= CAST_TIME:
        return glide(0, P)
    g = glide(0, P)
    L, W, s = P.L, P.W, P.s
    gf = {k: g[k] for k in ("hips", "hips_rot", "spine", "chest", "head", "foot_l", "foot_r")}

    def body(hips, hips_rot, spine, chest, head):
        return {"hips": hips, "hips_rot": hips_rot, "spine": spine, "chest": chest, "head": head,
                "foot_l": g["foot_l"], "foot_r": g["foot_r"]}
    up = body((0, -0.06 * L, -0.12 * L), (6, 0, 0), (0, 0, 0), (-6, 0, 0), (-4, 0, 0))
    down = body((0, -0.02 * L, -0.24 * L), (22, 0, 0), (10, 0, 0), (8, 0, 0), (-34, 0, 0))
    pose = keyed(t, [(0.0, gf), (CAST_UP, up), (0.28, up), (CAST_AT, down), (0.45, down), (CAST_TIME, gf)])
    T0, B0 = g["stick"]["T"], g["stick"]["B"]
    d0 = norm(tuple(b - a for a, b in zip(T0, B0)))
    psi0, r0 = math.degrees(math.atan2(T0[0], T0[1])), math.hypot(T0[0], T0[1])
    yaw0, el0 = math.degrees(math.atan2(d0[0], d0[1])), math.degrees(math.asin(d0[2]))
    z_up = P.sh_z + 0.02 * s
    z_dn = P.sh_z - 0.30 * s
    sl = getattr(P, "stick_len", 1.5 * s)
    el_dn = -math.degrees(math.asin(min(0.98, max(0.2, (z_dn - 0.03) / sl))))   # the blade just reaches the ice
    st = keyed(t, [
        (0.0, {"hand": (psi0, r0, T0[2]), "aim": (yaw0, el0), "carry": 1.0, "gap": 0.36}),
        (CAST_UP, {"hand": (12, 0.30, z_up), "aim": (4, 72), "carry": 0.0, "gap": 0.22}),
        (0.28, {"hand": (12, 0.30, z_up + 0.04 * s), "aim": (4, 80), "carry": 0.0, "gap": 0.22}),
        (CAST_AT, {"hand": (6, 0.42, z_dn), "aim": (2, el_dn), "carry": 0.0, "gap": 0.22}),
        (0.45, {"hand": (6, 0.42, z_dn), "aim": (2, el_dn), "carry": 0.0, "gap": 0.22}),
        (CAST_TIME, {"hand": (psi0, r0, T0[2]), "aim": (yaw0, el0), "carry": 1.0, "gap": 0.36}),
    ])
    psi, r, z = st["hand"]
    T = (r * math.sin(math.radians(psi)), r * math.cos(math.radians(psi)), z)
    pose["stick"] = {"T": T, "B": add(T, aim_dir(*st["aim"])), "anchor": "hand", "carry": st["carry"]}
    pose["grip"] = "both"
    pose["grip_gap"] = st["gap"]
    return pose


# ---------------------------------------------------------------- the Cleric's shield (#175)
BLESS_UP, BLESS_HOLD, BLESS_TIME = 0.15, 0.36, 0.6   # s into "bless": the stick is up, still up, back (Match.BLESS_TIME)


def bless(t, P):
    """The Cleric's class ability without the puck (#175, the owner: "place holy shield around ally"): the stick raised
    high in both hands toward the teammate she shields, like a priest lifting a holy staff, then back to the carry.
    0-0.15 s both hands bring the stick up and out in front, the blade high over her head pointing ahead and up (the
    sim turns her to the teammate meanwhile), the chest lifting and leaning back a little; held to 0.36 s, rising a
    touch; back to the glide by BLESS_TIME. Keyed like the cast's: the top hand (round the body, out, up) and its aim."""
    if t <= 0.0 or t >= BLESS_TIME:
        return glide(0, P)
    g = glide(0, P)
    L, s = P.L, P.s
    gf = {k: g[k] for k in ("hips", "hips_rot", "spine", "chest", "head", "foot_l", "foot_r")}

    def body(hips, hips_rot, spine, chest, head):
        return {"hips": hips, "hips_rot": hips_rot, "spine": spine, "chest": chest, "head": head,
                "foot_l": g["foot_l"], "foot_r": g["foot_r"]}
    up = body((0, -0.04 * L, -0.10 * L), (4, 0, 0), (-4, 0, 0), (-10, 0, 0), (-14, 0, 0))
    pose = keyed(t, [(0.0, gf), (BLESS_UP, up), (BLESS_HOLD, up), (BLESS_TIME, gf)])
    T0, B0 = g["stick"]["T"], g["stick"]["B"]
    d0 = norm(tuple(b - a for a, b in zip(T0, B0)))
    psi0, r0 = math.degrees(math.atan2(T0[0], T0[1])), math.hypot(T0[0], T0[1])
    yaw0, el0 = math.degrees(math.atan2(d0[0], d0[1])), math.degrees(math.asin(d0[2]))
    z_up = P.sh_z + 0.10 * s
    st = keyed(t, [
        (0.0, {"hand": (psi0, r0, T0[2]), "aim": (yaw0, el0), "carry": 1.0, "gap": 0.36}),
        (BLESS_UP, {"hand": (8, 0.34, z_up), "aim": (2, 58), "carry": 0.0, "gap": 0.24}),
        (BLESS_HOLD, {"hand": (8, 0.36, z_up + 0.03 * s), "aim": (2, 62), "carry": 0.0, "gap": 0.24}),
        (BLESS_TIME, {"hand": (psi0, r0, T0[2]), "aim": (yaw0, el0), "carry": 1.0, "gap": 0.36}),
    ])
    psi, r, z = st["hand"]
    T = (r * math.sin(math.radians(psi)), r * math.cos(math.radians(psi)), z)
    pose["stick"] = {"T": T, "B": add(T, aim_dir(*st["aim"])), "anchor": "hand", "carry": st["carry"]}
    pose["grip"] = "both"
    pose["grip_gap"] = st["gap"]
    return pose


# ---------------------------------------------------------------- the Paladin's smite (#123)
SMITE_LOAD, SMITE_TOP, SMITE_STRIKE, SMITE_SQUASH, SMITE_HOLD, SMITE_TIME = 0.25, 0.30, 0.40, 0.45, 0.52, 0.85   # Match.SMITE_WINDUP, SMITE_TIME
SMITE_SPOT = (0.25, 1.2)   # m: Match.smite_spot, the pillar of light, 0.25 m to the stick side and 1.2 m ahead of his middle
SMITE_HEAD = 0.08          # m: the hammer-stick's head lands its middle this far past the blade's heel (B)


def pose_lerp(a, b, w):
    """Every number of pose a toward pose b by w (the two must have the same parts; text is a's)."""
    if isinstance(a, dict):
        return {k: pose_lerp(a[k], b[k], w) for k in a}
    if isinstance(a, (tuple, list)):
        return tuple(pose_lerp(x, y, w) for x, y in zip(a, b))
    if isinstance(a, (int, float)) and not isinstance(a, bool):
        return a + (b - a) * w
    return a


def smite(t, P):
    """The Paladin's class ability (#123; #143, the owner: "Can you do a better animation for the smite?"): an overhead
    hammer slam, the hammer-stick's head hitting the ice in front of him where the light rises (Match.smite_spot). The
    sim strikes at SMITE_STRIKE (Match.SMITE_WINDUP) and the move lasts SMITE_TIME (Match.SMITE_TIME).
    0-0.08 s he sinks, knees bending, as both hands start the stick up in front.
    0.08-0.25 s the load anyone can read: he rises and the stick swings up past his face and back over his head, the
    hammer-head high behind it, the back arched and the chest open, his weight on the back (right) skate and the front
    one lifting for the step; 0.25-0.30 s it hangs there a moment, still easing back.
    0.30-0.40 s the slam, fast and accelerating all the way down: the front skate lunges forward, the hips drive through
    and the shoulders go over, the arms reach out, and the hammer-head hits the ice at 0.40 s, 1.2 m ahead.
    0.40-0.52 s the impact: the stick stops dead on the ice while the body's momentum sinks him a little further (a
    deep knee bend, the head down; a squash to 0.45 s) and holds.
    0.52-0.85 s back up to the glide and the carry.
    The stick is keyed by the top hand (its butt) and the way it points (turn, elevation: past 90 degrees it points
    back over the head). Before the top and after the strike everything runs on smooth keys (slow at the top); the slam
    itself is a straight blend toward the strike that speeds up all the way, so it lands hard."""
    g = glide(0, P)
    if t <= 0.0 or t >= SMITE_TIME:
        return g
    L, W, s = P.L, P.W, P.s
    gf = {k: g[k] for k in ("hips", "hips_rot", "spine", "chest", "head", "foot_l", "foot_r")}

    def body(hips, hips_rot, spine, chest, head, fl, fr):
        return {"hips": hips, "hips_rot": hips_rot, "spine": spine, "chest": chest, "head": head,
                "foot_l": {"pos": fl[0], "rot": fl[1], "pole": fl[2]}, "foot_r": {"pos": fr[0], "rot": fr[1], "pole": fr[2]}}

    # the feet: the left skate (the stick side) steps forward into the slam, the right one takes the weight in the load
    pl, pr = (0.3, 1, 0), (-0.3, 1, 0)
    fl_set = ((W + 0.12 * L, 0.0, 0.0), (0, 0, 10), pl)
    fr_set = ((-W - 0.12 * L, -0.04 * L, 0.0), (0, 0, -10), pr)
    fl_up = ((W + 0.10 * L, -0.02 * L, 0.07 * L), (14, 0, 6), pl)          # light, lifting for the step
    fr_back = ((-W - 0.14 * L, -0.12 * L, 0.0), (0, 0, -16), pr)           # the weight on it
    fl_lunge = ((W + 0.12 * L, 0.42 * L, 0.0), (0, 0, 6), (0.2, 1, 0.1))
    fr_drive = ((-W - 0.12 * L, -0.26 * L, 0.03 * L), (18, 0, -14), (-0.3, 1, 0))
    sink = body((0, -0.04 * L, -0.30 * L), (24, 0, 0), (10, 0, 0), (6, 0, 0), (-30, 0, 0), fl_set, fr_set)
    rise = body((0.02 * L, -0.08 * L, -0.16 * L), (6, 0, 2), (-4, 0, 2), (-6, 0, 2), (-4, 0, 0), fl_set, fr_back)
    load = body((0.04 * L, -0.03 * L, -0.12 * L), (-12, 2, 6), (-14, 0, 4), (-22, 0, 6), (22, -2, -8), fl_up, fr_back)
    top = body((0.045 * L, -0.04 * L, -0.12 * L), (-14, 2, 7), (-15, 0, 4), (-24, 0, 7), (24, -2, -9), fl_up, fr_back)
    squash = body((-0.02 * L, 0.12 * L, -0.44 * L), (36, 0, -6), (16, 0, -2), (14, 0, -3), (-22, 0, 6), fl_lunge,
                  fr_drive)
    held = body((-0.02 * L, 0.11 * L, -0.42 * L), (35, 0, -6), (15, 0, -2), (13, 0, -3), (-26, 0, 6), fl_lunge,
                fr_drive)
    back = body((0, 0.04 * L, -0.30 * L), (30, 0, -2), (14, 0, 0), (10, 0, 0), (-30, 0, 2),
                ((W + 0.10 * L, 0.18 * L, 0.0), (0, 0, 8), pl), ((-W - 0.10 * L, -0.12 * L, 0.0), (0, 0, -10), pr))

    # the stick
    T0, B0 = g["stick"]["T"], g["stick"]["B"]
    d0 = norm(tuple(b - a for a, b in zip(T0, B0)))
    yaw0, el0 = math.degrees(math.atan2(d0[0], d0[1])), math.degrees(math.asin(d0[2]))
    # the strike: the blade's heel short of the light's spot by the head's middle, the hands out in front at the belly,
    # arms reaching; their height follows from the stick's length
    sx, sy = SMITE_SPOT
    Bk = (sx - SMITE_HEAD * 0.2, sy - SMITE_HEAD)
    Th = (0.09 * s, 0.54 * s)
    hz = math.hypot(Bk[0] - Th[0], Bk[1] - Th[1])
    tz = math.sqrt(max(0.04, P.stick_len ** 2 - hz * hz)) + 0.01
    Tk = (Th[0], Th[1], tz)
    yaw_k = math.degrees(math.atan2(Bk[0] - Th[0], Bk[1] - Th[1]))
    el_k = -math.degrees(math.asin(min(0.99, (tz - 0.01) / P.stick_len)))
    st_glide = {"T": T0, "aim": (yaw0, el0), "carry": 1.0, "gap": 0.36}
    st_sink = {"T": (0.05 * s, 0.30 * s, P.sh_z - 0.40 * s), "aim": (6, 48), "carry": 0.0, "gap": 0.24}
    st_rise = {"T": (0.04 * s, 0.18 * s, P.sh_z + 0.22 * s), "aim": (8, 104), "carry": 0.0, "gap": 0.20}
    st_load = {"T": (0.03 * s, -0.02 * s, P.sh_z + 0.34 * s), "aim": (10, 146), "carry": 0.0, "gap": 0.20}
    st_top = {"T": (0.03 * s, -0.04 * s, P.sh_z + 0.35 * s), "aim": (10, 151), "carry": 0.0, "gap": 0.20}
    st_hit = {"T": Tk, "aim": (yaw_k, el_k), "carry": 0.0, "gap": 0.22}
    # coming back the hands stay out in front until the blade is near the carry's (else the shaft cuts the chest)
    st_back = {"T": add(lerp(Tk, T0, 0.5), (0.0, 0.06 * s, 0.0)), "aim": (lerp(yaw_k, yaw0, 0.5), lerp(el_k, el0, 0.5)),
               "carry": 0.5, "gap": 0.30}

    if t <= SMITE_TOP:
        pose = keyed(t, [(0.0, gf), (0.08, sink), (0.17, rise), (SMITE_LOAD, load), (SMITE_TOP, top)])
        st = keyed(t, [(0.0, st_glide), (0.08, st_sink), (0.17, st_rise), (SMITE_LOAD, st_load), (SMITE_TOP, st_top)])
    elif t <= SMITE_STRIKE:
        # the slam: speeding up all the way down (the stick hits at full speed), the body most of the way to the squash
        u = (t - SMITE_TOP) / (SMITE_STRIKE - SMITE_TOP)
        pose = pose_lerp(top, squash, 0.82 * u ** 1.1)     # the body leads, the stick whips after it
        st = pose_lerp(st_top, st_hit, u ** 1.6)
    else:
        # the impact: the stick stops dead; the body's momentum carries it down the rest of the way and stops it there
        if t <= SMITE_SQUASH:
            v = (t - SMITE_STRIKE) / (SMITE_SQUASH - SMITE_STRIKE)
            pose = pose_lerp(top, squash, 0.82 + 0.18 * (1 - (1 - v) ** 2))
        else:
            pose = keyed(t, [(SMITE_SQUASH, squash), (SMITE_HOLD, held), (0.68, back), (SMITE_TIME, gf)])
        st = keyed(t, [(SMITE_STRIKE, st_hit), (SMITE_HOLD, st_hit), (0.68, st_back), (SMITE_TIME, st_glide)])
    pose["stick"] = {"T": st["T"], "B": add(st["T"], aim_dir(*st["aim"])), "anchor": "hand", "carry": st["carry"]}
    pose["grip"] = "both"
    pose["grip_gap"] = st["gap"]
    return pose


# ---------------------------------------------------------------- the Druid's roots (#141)
ROOTS_HIT, ROOTS_TIME = 0.12, 0.5     # Match.ROOTS_HIT, ROOTS_TIME
# the keys sit on the 30 fps frames the build bakes (frames 2 and 3), so the blade is down on the ice by ROOTS_HIT
# however the view blends between frames
ROOTS_POINT, ROOTS_STAMP, ROOTS_DOWN = 2.0 / 30, 3.0 / 30, 0.28


def roots(t, P):
    """The Druid's class ability (#141, the owner: "Active is roots that instantly trip player in crosshairs"): the
    stick swung up to point at the target and its blade stamped down on the ice, glowing roots bursting up under the
    target (the view's). The sim trips the target at ROOTS_HIT (Match.ROOTS_HIT) and the move lasts ROOTS_TIME
    (Match.ROOTS_TIME); "instantly", so the whole cast is quick and readable rather than a wind-up.
    0-0.07 s the stick swings up and forward to POINT: both arms out in front, the stick level at chest height,
    straight ahead along the skater's forward (where the crosshair is), the blade its far end.
    0.07-0.10 s the STAMP: the blade brought down hard onto the ice in front, the knees giving and the chest over,
    on the ice before ROOTS_HIT (0.12 s).
    0.10-0.28 s held down there. 0.28-0.5 s back up to the glide and the carry.
    Both hands stay on the stick throughout."""
    g = glide(0, P)
    if t <= 0.0 or t >= ROOTS_TIME:
        return g
    L, W, s = P.L, P.W, P.s
    gf = {k: g[k] for k in ("hips", "hips_rot", "spine", "chest", "head", "foot_l", "foot_r")}

    def body(hips, hips_rot, spine, chest, head, fl, fr):
        return {"hips": hips, "hips_rot": hips_rot, "spine": spine, "chest": chest, "head": head,
                "foot_l": {"pos": fl[0], "rot": fl[1], "pole": fl[2]}, "foot_r": {"pos": fr[0], "rot": fr[1], "pole": fr[2]}}

    # feet set apart for the stamp, the stick side's skate a little ahead
    fl = ((W + 0.12 * L, 0.06 * L, 0.0), (0, 0, 8), (0.3, 1, 0))
    fr = ((-W - 0.12 * L, -0.08 * L, 0.0), (0, 0, -10), (-0.3, 1, 0))
    point = body((0, 0.0, -0.14 * L), (10, 0, 0), (2, 0, 0), (0, 0, 0), (-12, 0, 0), fl, fr)        # tall, square on
    stamp = body((0, 0.04 * L, -0.30 * L), (32, 0, -3), (12, 0, -2), (10, 0, -2), (-34, 0, 3), fl, fr)   # knees give
    pose = keyed(t, [
        (0.0, gf),
        (ROOTS_POINT, point),
        (ROOTS_STAMP, stamp),
        (ROOTS_DOWN, body((0, 0.04 * L, -0.29 * L), (31, 0, -3), (12, 0, -2), (10, 0, -2), (-33, 0, 3), fl, fr)),
        (ROOTS_TIME, gf),
    ])
    # the stick: the top hand's place and the way the stick points from it (turn, elevation)
    T0, B0 = g["stick"]["T"], g["stick"]["B"]
    d0 = norm(tuple(b - a for a, b in zip(T0, B0)))
    yaw0, el0 = math.degrees(math.atan2(d0[0], d0[1])), math.degrees(math.asin(d0[2]))
    # pointing: the top hand out in front of the chest, a little to its own side, the stick level and straight ahead
    Tp = (-0.03 * s, 0.30 * s, P.sh_z - 0.14 * s)
    # the stamp: the top hand out in front at the belly, the blade on the ice ahead (its elevation from the length)
    Tk = (0.04 * s, 0.32 * s, 0.0)
    Bk = (0.20 * s, 0.98 * s)
    hz = math.hypot(Bk[0] - Tk[0], Bk[1] - Tk[1])
    tz = math.sqrt(max(0.04, P.stick_len ** 2 - hz * hz)) + 0.01
    Tk = (Tk[0], Tk[1], tz)
    yaw_k = math.degrees(math.atan2(Bk[0] - Tk[0], Bk[1] - Tk[1]))
    el_k = -math.degrees(math.asin(min(0.99, (tz - 0.01) / P.stick_len)))
    st = keyed(t, [
        (0.0, {"T": T0, "aim": (yaw0, el0), "carry": 1.0, "gap": 0.36}),
        (ROOTS_POINT, {"T": Tp, "aim": (3, 2), "carry": 0.0, "gap": 0.30}),
        (ROOTS_STAMP, {"T": Tk, "aim": (yaw_k, el_k), "carry": 0.0, "gap": 0.30}),
        (ROOTS_DOWN, {"T": add(Tk, (0.0, -0.01 * s, 0.01 * s)), "aim": (yaw_k, el_k), "carry": 0.0, "gap": 0.30}),
        # coming back the hands stay out in front until the blade is near the carry's (else the shaft cuts the chest)
        (0.40, {"T": add(lerp(Tk, T0, 0.5), (0.0, 0.05 * s, 0.0)), "aim": (lerp(yaw_k, yaw0, 0.5), lerp(el_k, el0, 0.5)),
                "carry": 0.5, "gap": 0.33}),
        (ROOTS_TIME, {"T": T0, "aim": (yaw0, el0), "carry": 1.0, "gap": 0.36}),
    ])
    pose["stick"] = {"T": st["T"], "B": add(st["T"], aim_dir(*st["aim"])), "anchor": "hand", "carry": st["carry"]}
    pose["grip"] = "both"
    pose["grip_gap"] = st["gap"]
    return pose


# ---------------------------------------------------------------- the Dragon-Knight's breath (#439)
BREATH_REAR, BREATH_THRUST, BREATH_HOLD, BREATH_TIME = 0.10, 0.18, 0.48, 0.7   # DragonKnight.BREATH_HIT, BREATH_FX


def breath(t, P):
    """The Dragon-Knight's fire breath (#386, #439, the owner: "Fire breath in a 45 degree cone towards cursor"): he
    rears back to draw breath, then throws his head and chest forward and down the way he aims as the fire pours out,
    timed on the sim: the flames land at BREATH_THRUST (DragonKnight.BREATH_HIT, 0.18 s) and show until BREATH_TIME
    (DragonKnight.BREATH_FX, 0.7 s). Only the body moves: the legs glide and the stick stays in his carry (his
    under-hand grip and the battle-axe as they are).
    0-0.10 s rearing back: the chest lifts and opens, the head tipped back, the hips a little down.
    0.10-0.18 s the thrust: chest and head driven forward and down, the hips pushing in behind them.
    0.18-0.48 s held there, the head shaking a little as the fire pours. 0.48-0.7 s back to the glide."""
    g = glide(0, P)
    if t <= 0.0 or t >= BREATH_TIME:
        return g
    L = P.L
    base = {k: g[k] for k in ("hips", "hips_rot", "spine", "chest", "head")}

    def body(dh, hr, sp, ch, hd):
        return {"hips": add(g["hips"], (0.0, dh[0] * L, dh[1] * L)), "hips_rot": add(g["hips_rot"], hr),
                "spine": add(g["spine"], sp), "chest": add(g["chest"], ch), "head": add(g["head"], hd)}
    rear = body((-0.02, -0.03), (-6, 0, 0), (-6, 0, 0), (-10, 0, 0), (-20, 0, 0))
    thrust = body((0.07, -0.05), (8, 0, 0), (8, 0, 0), (16, 0, 0), (30, 0, 0))
    hold = body((0.06, -0.05), (7, 0, 0), (7, 0, 0), (14, 0, 0), (27, 0, 0))
    pose = keyed(t, [(0.0, base), (BREATH_REAR, rear), (BREATH_THRUST, thrust), (BREATH_HOLD, hold), (BREATH_TIME, base)])
    if BREATH_THRUST < t < BREATH_HOLD:
        u = (t - BREATH_THRUST) / (BREATH_HOLD - BREATH_THRUST)
        shake = math.sin(u * math.pi) * 3.0
        pose["head"] = add(pose["head"], (shake * math.sin(t * 90.0), shake * math.sin(t * 70.0 + 1.0), 0.0))
    out = dict(g)
    out.update(pose)
    return out


# ---------------------------------------------------------------- the Rogue's smoke bomb (#174)
THROW_POUCH, THROW_BACK, THROW_AT, THROW_TIME = 0.10, 0.22, 0.30, 0.6   # Match.SMOKE_THROW, SMOKE_TIME


def throw(t, P):
    """The Rogue's class ability without the puck (#174, the owner: "Throw a smoke bomb that obscures vision for 2
    seconds"): the stick kept in the top hand, its blade on the ice, the bottom hand takes a bomb from the belt pouch
    and throws it overhand toward the crosshair. The sim lets go of it at THROW_AT (Match.SMOKE_THROW) and the view
    draws its flight and the cloud.
    0-0.10 s the bottom hand lets go of the shaft and drops to the pouch at the hip.
    0.10-0.22 s it winds back up behind the shoulder, the chest turning that shoulder back.
    0.22-0.30 s the throw: the arm whips over and forward, letting go out in front and above the head at 0.30 s, the
    chest turning through. 0.30-0.6 s the follow-through, then back to the glide, the hand taking the shaft again."""
    g = glide(0, P)
    if t <= 0.0 or t >= THROW_TIME:
        return g
    L, W, s = P.L, P.W, P.s
    gf = {k: g[k] for k in ("hips", "hips_rot", "spine", "chest", "head", "foot_l", "foot_r")}

    def body(hips, hips_rot, spine, chest, head):
        return {"hips": hips, "hips_rot": hips_rot, "spine": spine, "chest": chest, "head": head,
                "foot_l": g["foot_l"], "foot_r": g["foot_r"]}
    hz = g["hips"][2]
    pose = keyed(t, [
        (0.0, gf),
        (THROW_POUCH, body((0, -0.04 * L, hz), (20, 0, 6), (12, 0, 4), (8, -2, 6), (-28, 0, -8))),
        (THROW_BACK, body((0, -0.06 * L, hz), (14, 0, 16), (8, 0, 12), (2, -4, 16), (-22, 0, -26))),
        (THROW_AT, body((0, 0.02 * L, hz - 0.02 * L), (24, 0, -10), (16, 0, -10), (14, 2, -12), (-34, 0, 18))),
        (0.42, body((0, 0.01 * L, hz - 0.02 * L), (24, 0, -8), (16, 0, -6), (12, 2, -8), (-32, 0, 10))),
        (THROW_TIME, gf),
    ])
    # the stick stays where the glide carries it, in the top hand only
    pose["stick"] = dict(g["stick"])
    rest_l = (0.14 * s, 0.32 * s, P.sh_z - 0.30 * s)
    pouch = (0.20 * s, 0.06 * s, P.hip_z + hz + 0.04 * s)
    back = (0.34 * s, -0.30 * s, P.sh_z + hz + 0.30 * s)
    let_go = (0.16 * s, 0.85 * s, P.sh_z + hz + 0.22 * s)
    after = (0.0, 0.75 * s, P.sh_z + hz - 0.12 * s)
    hand = keyed(t, [
        (0.0, {"pos": rest_l, "f": (0.2, 0.6, -0.7), "p": (-0.5, 0.0, -0.5), "pole": (0.8, -0.4, -0.4)}),
        (THROW_POUCH, {"pos": pouch, "f": (0.1, 0.3, -1.0), "p": (1.0, 0.0, 0.0), "pole": (1.0, -0.5, 0.0)}),
        (THROW_BACK, {"pos": back, "f": (0.1, -0.6, 0.8), "p": (0.0, 0.2, 1.0), "pole": (1.0, -0.3, -0.6)}),
        (THROW_AT, {"pos": let_go, "f": (0.0, 1.0, 0.3), "p": (0.0, 0.3, -1.0), "pole": (1.0, 0.0, -0.6)}),
        (0.42, {"pos": after, "f": (-0.3, 0.8, -0.5), "p": (-0.3, 0.0, -1.0), "pole": (1.0, -0.4, -0.3)}),
        (THROW_TIME, {"pos": rest_l, "f": (0.2, 0.6, -0.7), "p": (-0.5, 0.0, -0.5), "pole": (0.8, -0.4, -0.4)}),
    ])
    pose["hand_l"] = hand
    pose["grip"] = "top"
    if t < 0.06:
        return blend(g, pose, ease(t / 0.06))
    if t > 0.48:
        return blend(pose, g, ease((t - 0.48) / (THROW_TIME - 0.48)))
    return pose


# The Rogue's wrap-around (#283): Wraparound.REACH_T, TIME and the puck's way round the post (keep them the same): from
# where it rides (PUCK) to WRAP_TO at the shot, across by the square of the time, out by the time.
WRAP_REACH, WRAP_OUT, WRAP_TIME = 0.22, 0.32, 0.62
WRAP_TO = (0.78, 1.07)


def wrap(t, P, side):
    """Round the post (#283, the owner: "wrap around the goal and try to sneak it into the close corner ... look up images
    for wrap around goal in hockey as reference"). In the pictures the skater comes round low beside the post, leaning
    over the near knee with the far leg driving out behind, and reaches the stick round the post at full stretch in one
    hand, the blade flat on the ice in front of the goal line, the eyes on the corner, the other arm out for balance.
    side +1: the net on the stick side (the forehand), -1: across the body (the backhand).
    0-0.22 s the bottom hand lets go and the blade goes round the post; the puck leaves it at 0.22 s; on through the
    crease to 0.32 s; back up to the glide by 0.62 s."""
    g = glide(0, P)
    if t <= 0.0 or t >= WRAP_TIME:
        return g
    s, L = P.s, P.L
    k = min(1.0, t / WRAP_REACH)
    on = ease(max(0.0, t - WRAP_REACH) / (WRAP_OUT - WRAP_REACH))          # the follow-through
    bx = lerp(PUCK[0], side * WRAP_TO[0], k * k) + side * 0.22 * on
    by = lerp(PUCK[1], WRAP_TO[1], k) - 0.16 * on
    e = ease(k)
    low = -0.34 * L
    near, far = P.W + 0.10 * L, P.W + 0.46 * L
    # the near skate (the net's side) under him, the far one driven out and back
    if side > 0:
        legs = feet(P, near, -far, yl=0.30 * L, yr=-0.42 * L, rl=(0, 10, 22), rr=(6, 16, -30))
    else:
        legs = feet(P, far, -near, yl=-0.42 * L, yr=0.30 * L, rl=(6, -16, 30), rr=(0, -10, -22))
    body = merge({"hips": (side * 0.05 * L, 0.05 * L, low), "hips_rot": (30, side * 10, side * 20),
                  "spine": (12, side * 5, side * 12), "chest": (10, side * 4, side * 18 - 6),
                  "head": (-34, 0, side * 10)}, legs)
    # the top hand (the right) goes out after the blade: across the chest to the forehand, straight out to the backhand
    T = (bx * 0.46 - (0.04 if side > 0 else 0.06) * s, 0.34 * s + 0.16 * s * e, 0.0)
    h = math.hypot(bx - T[0], by - T[1])
    tz = math.sqrt(max(0.09, P.stick_len ** 2 - h * h)) + 0.01
    T = (T[0], T[1], min(max(tz, 0.34 * s), P.sh_z - 0.18 * s))
    free = {"pos": (0.52 * s, -0.22 * s, P.hip_z + low + 0.34 * s) if side < 0 else
            (0.40 * s, -0.34 * s, P.hip_z + low + 0.30 * s), "f": (0.5, -0.5, -0.5), "p": (0, 0, -1), "pole": (0.6, -1, 0.2)}
    out = merge(body, {"stick": {"T": T, "B": (bx, by, 0.0), "anchor": "reach"}, "grip": "top", "hand_l": free})
    if t < 0.12:
        return blend(g, out, ease(t / 0.12))
    if t > 0.36:
        return blend(out, g, ease((t - 0.36) / (WRAP_TIME - 0.36)))
    return out


# The Monk's flurry (#173): Match.FLURRY_* (keep them the same). The clip is baked at FLURRY_FPS so the jabs it shows
# are the sim's (Match.flurry_at): the blade drawn where the sim checks it.
FLURRY_TIME, FLURRY_FROM, FLURRY_TO = 0.6, 0.06, 0.5
FLURRY_SWEEPS, FLURRY_JABS = 4, 9
FLURRY_NEAR, FLURRY_REACH = 0.9, 1.65
FLURRY_FPS = 60


def flurry_at(t):
    """Match.flurry_at: (side, metres out, jab) of the blade t s in; side +1 the stick side (the model's +x)."""
    u = min(1.0, max(0.0, (t - FLURRY_FROM) / (FLURRY_TO - FLURRY_FROM)))
    k = min(int(u * FLURRY_SWEEPS), FLURRY_SWEEPS - 1)
    f = u * FLURRY_SWEEPS - k
    side = lerp(1.0, -1.0, f) if k % 2 == 0 else lerp(-1.0, 1.0, f)
    jab = math.sin(math.pi * ((u * FLURRY_JABS) % 1.0))
    return side, lerp(FLURRY_NEAR, FLURRY_REACH, jab), jab


def flurry(t, P):
    """The Monk's class ability (#173, the owner: "A flurry of poke checks in a 180 degree arc in front of him"): one
    hand on the stick (the top hand), the blade jabbed out along the ice and swept across the half circle in front and
    back, four sweeps, nine jabs (flurry_at: where the sim's blade is); low and square, the chest turning after the
    blade, the free hand out for balance. Into it from the glide by FLURRY_FROM, back out after FLURRY_TO."""
    g = glide(0, P)
    if t <= 0.0 or t >= FLURRY_TIME:
        return g
    s = P.s
    side, r, jab = flurry_at(t)
    a = side * math.pi * 0.5                       # + toward the model's +x (the stick side)
    far = max(0.0, side)                           # how far round to the stick side
    hz = -0.30 * P.L
    body = merge({"hips": (0, 0.05 * P.L, hz), "hips_rot": (26, 0, side * 12 + far * 18), "spine": (12, 0, side * 10),
                  "chest": (8, -side * 4, side * (22 + 14 * far)), "head": (-30, 0, -side * 14)},
                 feet(P, P.W + 0.10 * P.L, -P.W - 0.10 * P.L, yl=0.12 * P.L, yr=-0.16 * P.L, rl=(0, 0, 10),
                      rr=(0, 0, -14)))
    # the top hand goes out after the blade, lower and further out the further the jab; to the stick side it has to
    # reach across the body (the top hand is the other one), so there it goes further round and further out
    ha = a * 0.8
    rt = lerp(0.30, 0.78, jab) * s
    T = (math.sin(ha) * rt - 0.08 * s * (1.0 - far), math.cos(ha) * rt + 0.05 * s, 0.0)
    B = (math.sin(a) * r, math.cos(a) * r, 0.0)
    h = math.hypot(B[0] - T[0], B[1] - T[1]) * (1.0 + 0.3 * jab)   # (out at full stretch the arm can't hold the
    # hand quite where the stick wants it: aimed long, the blade lands at the sim's point; skater_check measures it)
    tz = math.sqrt(max(0.09, P.stick_len ** 2 - h * h)) + 0.01
    T = (T[0], T[1], min(max(tz, 0.35 * s), P.sh_z - 0.15 * s))
    out = merge(body, {"stick": {"T": T, "B": B, "anchor": "reach"}, "grip": "top",
                       "hand_l": {"pos": (-side * 0.35 * s + 0.25 * s, -0.10 * s, P.hip_z + hz + 0.30 * s),
                                  "f": (0.3, -0.2, -0.8), "p": (0, 0, -1), "pole": (0.5, -1, -0.3)}})
    if t < FLURRY_FROM:
        return blend(g, out, ease(t / FLURRY_FROM))
    if t > FLURRY_TO:
        return blend(out, g, ease((t - FLURRY_TO) / (FLURRY_TIME - FLURRY_TO)))
    return out


# ---------------------------------------------------------------- goalies
def goalie_body(P, hz):
    return {"hips": (0, -0.06 * P.L, hz), "hips_rot": (24, 0, 0), "spine": (6, 0, 0), "chest": (2, 0, 0), "head": (-30, 0, 0)}


def goalie_hands(P, hz, glove=(0.0, 0.0, 0.0), stick_x=0.0):
    """Glove (left) up and open at the side, blocker (right) holding the stick with its paddle on the ice in front."""
    g = add((0.72 * P.s, 0.36 * P.s, P.hip_z + hz + 0.22 * P.s), scale(glove, P.s))   # 0.52 out before #102
    return {"hand_l": {"pos": g, "f": (0.25, 0.4, 0.9), "p": (0.1, 1, -0.1), "pole": (0.8, -0.3, -0.6)},
            "stick": {"T": (-0.40 * P.s + stick_x * P.s, 0.40 * P.s, P.hip_z + hz + 0.02 * P.s),
                      "B": (-0.05 * P.s + stick_x * P.s, 0.78 * P.s, 0.0), "anchor": "blade"},
            "grip": "top"}


def goalie_stance(t, P):
    br = math.sin(t / 2.0 * 2 * math.pi)
    hz = -0.26 * P.L + 0.008 * P.L * br
    return merge(goalie_body(P, hz),
                 feet(P, P.W + 0.34 * P.L, -P.W - 0.34 * P.L, rl=(0, -12, 18), rr=(0, 12, -18),   # 0.56 in #102, back to 0.34 with the pads (#150)
                      pl=(-0.35, 1, 0), pr=(0.35, 1, 0)),
                 goalie_hands(P, hz, glove=(0, 0, 0.02 * br)))


def butterfly_pose(P):
    hz = -(P.hip_z - 0.50 * P.L)
    return merge({"hips": (0, 0.0, hz), "hips_rot": (12, 0, 0), "spine": (4, 0, 0), "chest": (0, 0, 0), "head": (-22, 0, 0)},
                 {"foot_l": {"pos": (P.W + 0.62 * P.L, -0.20 * P.L, -P.ank_z + 0.06 * P.s), "rot": (-80, -70, 30), "pole": (-0.5, 0.6, -0.9)},
                  "foot_r": {"pos": (-P.W - 0.62 * P.L, -0.20 * P.L, -P.ank_z + 0.06 * P.s), "rot": (-80, 70, -30), "pole": (0.5, 0.6, -0.9)}},
                 goalie_hands(P, hz, glove=(0.08, 0.05, 0.05)))


def goalie_butterfly(t, P):
    a = ease(t / 0.22)
    return blend(goalie_stance(0, P), butterfly_pose(P), a)


def goalie_save(t, P, side=1):
    """A big reach to its left (side 1: the glove high, the left pad kicked out along the ice) or its right (-1: the
    blocker side, the right pad stacked out and the stick paddle sweeping across)."""
    a = ease(t / 0.2) if t < 0.42 else 1.0 - 0.15 * ease((t - 0.42) / 0.3)
    hz = -0.36 * P.L
    if side > 0:
        reach = merge({"hips": (0.30 * P.L, 0.02 * P.L, hz), "hips_rot": (16, 22, 6), "spine": (6, 10, 0), "chest": (0, 10, 0),
                       "head": (-24, -10, 10)},
                      {"foot_l": {"pos": (P.W + 0.95 * P.L, 0.10 * P.L, 0.0), "rot": (-40, 70, 30), "pole": (0.3, 0.2, 1)},
                       "foot_r": {"pos": (-P.W - 0.08 * P.L, -0.05 * P.L, 0.0), "rot": (0, 20, -25), "pole": (0.3, 1, 0)}},
                      {"hand_l": {"pos": (1.05 * P.s, 0.28 * P.s, P.sh_z + 0.38 * P.s), "f": (0.4, 0.2, 1), "p": (0, 1, 0),
                                  "pole": (0.3, -0.5, -1)},
                       "stick": {"T": (-0.30 * P.s, 0.36 * P.s, P.hip_z + hz + 0.05 * P.s), "B": (0.05 * P.s, 0.75 * P.s, 0.0),
                                 "anchor": "blade"}, "grip": "top"})
    else:
        reach = merge({"hips": (-0.32 * P.L, 0.0, -(P.hip_z - 0.42 * P.L)), "hips_rot": (10, -30, -6), "spine": (4, -8, 0),
                       "chest": (0, -6, 0), "head": (-20, 14, -10)},
                      {"foot_r": {"pos": (-P.W - 0.98 * P.L, 0.05 * P.L, -P.ank_z + 0.10 * P.s), "rot": (-80, 80, -10),
                                  "pole": (-0.2, 0.2, 1)},
                       "foot_l": {"pos": (P.W + 0.10 * P.L, -0.10 * P.L, 0.0), "rot": (0, -18, 25), "pole": (0.2, 1, -0.2)}},
                      {"hand_l": {"pos": (0.15 * P.s, 0.45 * P.s, P.hip_z - 0.42 * P.L + 0.65 * P.s), "f": (0.3, 0.4, 0.9),
                                  "p": (0, 1, 0), "pole": (0.8, -0.3, -0.6)},
                       "stick": {"T": (-0.50 * P.s, 0.30 * P.s, 0.55 * P.s), "B": (-0.90 * P.s, 0.95 * P.s, 0.0),
                                 "anchor": "blade"}, "grip": "top"})
    return blend(goalie_stance(0, P), reach, a)


# The five save moves (#104, the owner: "goalies can try to make saves top right, bottom right, top left, bottom left,
# or "5 hole" by moving their limbs in that direction"). Timed as goalie.gd's moves: the limb all the way out by
# MOVE_OUT (0.1 s), held to MOVE_HOLD (0.45 s), back in the stance by 0.65 s; the view plays them at the sim's move_t.
MOVE_OUT, MOVE_HOLD, MOVE_BACK = 0.10, 0.45, 0.2


def move_k(t):
    if t < MOVE_OUT:
        return ease(t / MOVE_OUT)
    if t < MOVE_HOLD:
        return 1.0
    return 1.0 - ease((t - MOVE_HOLD) / MOVE_BACK)


def save_glove(P):
    """Top left: the catching glove (left hand) shoots up and out to the top corner on its left, the body leaning
    after it, the blocker and the stick staying down in the stance."""
    hz = -0.24 * P.L
    return merge({"hips": (0.10 * P.L, -0.04 * P.L, hz), "hips_rot": (18, 10, 8), "spine": (4, 8, 0), "chest": (0, 8, 6),
                  "head": (-26, -10, 14)},
                 feet(P, P.W + 0.42 * P.L, -P.W - 0.26 * P.L, rl=(0, -16, 20), rr=(0, 18, -14),
                      pl=(-0.35, 1, 0), pr=(0.35, 1, 0)),
                 {"hand_l": {"pos": (1.00 * P.s, 0.30 * P.s, P.sh_z + 0.34 * P.s), "f": (0.45, 0.15, 1), "p": (0, 1, 0),
                             "pole": (0.3, -0.5, -1)},
                  "stick": {"T": (-0.40 * P.s, 0.40 * P.s, P.hip_z + hz + 0.02 * P.s), "B": (-0.05 * P.s, 0.78 * P.s, 0.0),
                            "anchor": "blade"}, "grip": "top"})


def save_blocker(P):
    """Top right: the blocker (right hand, on the stick) punches up and out to the top corner on its right, the stick
    hanging from it; the glove stays at the side."""
    hz = -0.24 * P.L
    T = (-0.92 * P.s, 0.32 * P.s, P.sh_z + 0.22 * P.s)
    return merge({"hips": (-0.10 * P.L, -0.04 * P.L, hz), "hips_rot": (18, -10, -8), "spine": (4, -8, 0),
                  "chest": (0, -8, -6), "head": (-26, 10, -14)},
                 feet(P, P.W + 0.26 * P.L, -P.W - 0.42 * P.L, rl=(0, -18, 14), rr=(0, 16, -20),
                      pl=(-0.35, 1, 0), pr=(0.35, 1, 0)),
                 {"hand_l": {"pos": (0.52 * P.s, 0.36 * P.s, P.hip_z + hz + 0.22 * P.s), "f": (0.25, 0.4, 0.9),
                             "p": (0.1, 1, -0.1), "pole": (0.8, -0.3, -0.6)},
                  "stick": {"T": T, "B": add(T, (-0.25 * P.s, 0.45 * P.s, -1.0 * P.s)), "anchor": "hand"}, "grip": "top"})


def save_pad(P, side=1):
    """Bottom left (side 1) / bottom right (-1): that pad kicks out flat along the ice to the post, the body dropping
    over the other knee, the hand on that side down by the pad (the glove, or the stick's paddle sweeping across)."""
    hz = -(P.hip_z - 0.46 * P.L)
    k = side
    kick = {"pos": (k * (P.W + 1.00 * P.L), 0.06 * P.L, -P.ank_z + 0.08 * P.s), "rot": (-80, k * 78, k * 12),
            "pole": (k * 0.2, 0.2, 1)}
    knee = {"pos": (-k * (P.W + 0.18 * P.L), -0.30 * P.L, -P.ank_z + 0.06 * P.s), "rot": (-80, -k * 60, -k * 30),
            "pole": (-k * 0.4, 0.7, -0.6)}
    body = {"hips": (k * 0.26 * P.L, 0.0, hz), "hips_rot": (12, k * 24, k * 6), "spine": (4, k * 8, 0), "chest": (0, k * 6, 0),
            "head": (-20, -k * 12, k * 10)}
    feet_ = {"foot_l": kick, "foot_r": knee} if side > 0 else {"foot_r": kick, "foot_l": knee}
    if side > 0:
        hands = {"hand_l": {"pos": (0.95 * P.s, 0.40 * P.s, 0.42 * P.s), "f": (0.5, 0.3, 0.8), "p": (0, 1, 0),
                            "pole": (0.6, -0.2, -0.8)},
                 "stick": {"T": (-0.30 * P.s, 0.40 * P.s, P.hip_z + hz + 0.06 * P.s), "B": (0.05 * P.s, 0.80 * P.s, 0.0),
                           "anchor": "blade"}, "grip": "top"}
    else:
        hands = {"hand_l": {"pos": (0.30 * P.s, 0.45 * P.s, P.hip_z + hz + 0.30 * P.s), "f": (0.3, 0.4, 0.9),
                            "p": (0, 1, 0), "pole": (0.8, -0.3, -0.6)},
                 "stick": {"T": (-0.55 * P.s, 0.32 * P.s, 0.50 * P.s), "B": (-1.00 * P.s, 0.90 * P.s, 0.0), "anchor": "blade"},
                 "grip": "top"}
    return merge(body, feet_, hands)


def save_five(P):
    """The five-hole: dropped to the knees with the pads closed together in the middle (the butterfly, knees touching),
    the stick's paddle flat on the ice in front of them, the hands in close."""
    hz = -(P.hip_z - 0.50 * P.L)
    return merge({"hips": (0, 0.02 * P.L, hz), "hips_rot": (14, 0, 0), "spine": (4, 0, 0), "chest": (0, 0, 0), "head": (-22, 0, 0)},
                 {"foot_l": {"pos": (P.W + 0.56 * P.L, -0.24 * P.L, -P.ank_z + 0.06 * P.s), "rot": (-80, -70, 34),
                             "pole": (-0.7, 0.6, -0.9)},
                  "foot_r": {"pos": (-P.W - 0.56 * P.L, -0.24 * P.L, -P.ank_z + 0.06 * P.s), "rot": (-80, 70, -34),
                             "pole": (0.7, 0.6, -0.9)}},
                 {"hand_l": {"pos": (0.42 * P.s, 0.42 * P.s, P.hip_z + hz + 0.16 * P.s), "f": (0.2, 0.5, 0.8),
                             "p": (0.1, 1, -0.1), "pole": (0.8, -0.3, -0.6)},
                  "stick": {"T": (-0.30 * P.s, 0.42 * P.s, P.hip_z + hz + 0.02 * P.s), "B": (0.10 * P.s, 0.72 * P.s, 0.0),
                            "anchor": "blade"}, "grip": "top"})


def goalie_move(pose_fn):
    return lambda t, P: blend(goalie_stance(0, P), pose_fn(P), move_k(t))


# ---------------------------------------------------------------- blending
BLEND_DEFAULT = {"top_slide": 0.0, "grip_gap": 0.36, "stick_roll": 0.0, "prone": 0.0}     # what a pose without these keys means (build_skater.solve)


def blend(a, b, u):
    """Pose a toward pose b by u (positions lerp; the stick by its two ends)."""
    if u <= 0.0:
        return a
    if u >= 1.0:
        return b
    out = {}
    for k in set(a) | set(b):
        va, vb = a.get(k, BLEND_DEFAULT.get(k)), b.get(k, BLEND_DEFAULT.get(k))
        if va is None or vb is None:
            out[k] = vb if u >= 0.5 and vb is not None else (va if va is not None else vb)
            continue
        if k in ("foot_l", "foot_r"):
            out[k] = {"pos": lerp(va["pos"], vb["pos"], u), "rot": lerp(va["rot"], vb["rot"], u),
                      "pole": lerp(va["pole"], vb["pole"], u)}
        elif k in ("hand_l", "hand_r"):
            out[k] = {kk: lerp(va[kk], vb[kk], u) for kk in ("pos", "f", "p", "pole")}
        elif k == "stick":
            out[k] = {"blend": (va, vb, u)}
        elif k in ("grip", "anchor"):
            out[k] = vb if u >= 0.5 else va
        elif isinstance(va, (tuple, list)) or isinstance(va, (int, float)):
            out[k] = lerp(va, vb, u)
        else:
            out[k] = vb if u >= 0.5 else va
    if a.get("grip") != b.get("grip"):
        # one hand lets go / takes hold: the free hand's spec comes from whichever pose has it
        for h in ("hand_l", "hand_r"):
            if h not in out:
                continue
        out["grip_blend"] = (a.get("grip", "both"), b.get("grip", "both"), u)
    return out


# name -> (function, seconds, loop, frames per second)
CLIPS = {
    "idle": (idle, 2.0, True),
    "skate_stride": (stride, 1.0, True),
    "skate_start": (start, 1.0, True),       # the first quick steps (ticket 442); same clock as the stride
    "skate_back": (back, 1.0, True),         # backwards, C-cuts; same clock
    "skate_glide": (glide, 1.5, True),
    "crossover": (lambda t, P: crossover(t, P, 1), 1.0, True),
    "crossover_r": (lambda t, P: crossover(t, P, -1), 1.0, True),
    "hockey_stop": (hockey_stop, 0.6, False),
    "shoot_windup": (shoot_windup, 1.0, False),
    "shoot_release": (shoot_release, 0.6, False),
    "wrist_windup": (wrist_windup, 1.0, False),      # the wrist shot's draw, the snap and the pass (ticket 446)
    "wrist_release": (wrist_release, 0.55, False, 60),
    "snap_release": (snap_release, 0.45, False, 60),
    "pass_windup": (pass_windup, 1.0, False),
    "pass_release": (pass_release, 0.45, False, 60),
    "one_timer_ready": (one_timer_ready, 1.0, True),
    "check": (check, 0.56, False),
    "deke": (lambda t, P: deke(t, P, -1), 0.45, False),
    "deke_l": (lambda t, P: deke(t, P, 1), 0.45, False),
    "spin": (lambda t, P: spin(t, P, 1), 0.7, False),
    "spin_r": (lambda t, P: spin(t, P, -1), 0.7, False),
    "poke": (poke, 0.5, False),
    "fall": (fall, 0.9, False),
    "getup": (getup, 0.8, False),
    "celebrate": (celebrate, 1.2, True),
    "celebrate_slide": (celebrate_slide, SLIDE_LEN, False),   # the scorer's belly slide (#433), from the dive
    "celebrate_knee": (celebrate_knee, KNEE_LEN, False),      # the scorer's one-knee fist pump (#433)
    "swing": (swing, 1.0, False),
    "bow": (bow, BOW_TIME, False),
    "cast": (cast, CAST_TIME, False),   # the Sorcerer's ice wall (#126)
    "smite": (smite, SMITE_TIME, False),     # the Paladin (#123)
    "roots": (roots, ROOTS_TIME, False),     # the Druid (#141)
    "throw": (throw, THROW_TIME, False),     # the Rogue's smoke bomb (#174)
    "breath": (breath, BREATH_TIME, False),  # the Dragon-Knight's fire breath (#439)
    "wrap": (lambda t, P: wrap(t, P, 1), WRAP_TIME, False, 60),      # the Rogue's wrap-around (#283), forehand ...
    "wrap_b": (lambda t, P: wrap(t, P, -1), WRAP_TIME, False, 60),   # ... and backhand
    "bless": (bless, BLESS_TIME, False),     # the Cleric (#175)
    "flurry": (flurry, FLURRY_TIME, False, FLURRY_FPS),   # the Monk (#173), baked at 60 fps: the sim's jabs
    "block": (block, 0.4, False),            # the block on one knee (#154), every skater
}
GOALIE_CLIPS = {
    "goalie_stance": (goalie_stance, 2.0, True),
    "goalie_butterfly": (goalie_butterfly, 0.4, False),
    "goalie_save": (lambda t, P: goalie_save(t, P, 1), 0.7, False),
    "goalie_save_r": (lambda t, P: goalie_save(t, P, -1), 0.7, False),
    # the save moves (#104): model +x is the goalie's left (the glove); the view mirrors them for the other side
    "goalie_glove": (goalie_move(save_glove), 0.65, False),
    "goalie_blocker": (goalie_move(save_blocker), 0.65, False),
    "goalie_pad_l": (goalie_move(lambda P: save_pad(P, 1)), 0.65, False),
    "goalie_pad_r": (goalie_move(lambda P: save_pad(P, -1)), 0.65, False),
    "goalie_five": (goalie_move(save_five), 0.65, False),
}
