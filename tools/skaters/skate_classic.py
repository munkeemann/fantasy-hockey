"""The skating every look but the Monk has until the owner is happy with his (ticket 442): the stride, the crossovers and
the stop as they were before it, and none of the clips made for it. Its hands are everybody's (ticket 463: the hip carry).
build_all.py gives a look the real skating by adding it to REAL; once every look has it, this file goes.
"""
import math

import skate_poses as SP
from skate_poses import *  # noqa: F401,F403  (the poses' own small helpers)

NEW = ("skate_start", "skate_back", "wrist_windup", "wrist_release", "snap_release", "pass_windup", "pass_release")


def push_foot(u, P):
    """One skate through its stride, u 0..1 from the start of its push: (x out from the middle, y, z lift, yaw out,
    pitch, roll in). Push: out to the side and back on the inside edge, toe turned out; release with a toe flick;
    recovery low and back under the body."""
    x0, y0 = P.W * 0.55, 0.06 * P.L
    x1, y1 = P.W * 0.55 + 0.50 * P.L, -0.30 * P.L
    if u < 0.46:
        a = u / 0.46
        e = a * a * (3 - 2 * a) * 0.6 + a * 0.4
        flick = max(0.0, (a - 0.82) / 0.18)
        return (lerp(x0, x1, e), lerp(y0, y1, e), 0.035 * P.L * flick * flick, lerp(12, 38, e), 22 * flick,
                lerp(4, 16, e) * (1 - flick * 0.5))
    b = (u - 0.46) / 0.54
    e = ease(b)
    lift = math.sin(math.pi * min(1.0, b * 1.08)) * 0.11 * P.L + 0.035 * P.L * max(0.0, 1 - b * 6)
    return (lerp(x1, x0, e), lerp(y1, y0, ease(b * 1.1)), max(0.0, lift), lerp(38, 12, ease(b * 1.4)),
            lerp(22, -6, ease(b * 2.5)) if b < 0.6 else lerp(-6, 0, (b - 0.6) / 0.4), lerp(8, 4, b))


def stride(t, P):
    """One cycle = the left skate's push (t 0) then the right's (t 0.5). The skate that pushes carries the weight;
    the other recovers low and sets down under the body as the push ends."""
    w = 2 * math.pi * t
    hz = -0.22 * P.L - 0.02 * P.L * (0.5 - 0.5 * math.cos(2 * w))
    lx, ly, lz, lyaw, lp, lr = push_foot(t % 1.0, P)
    rx, ry, rz, ryaw, rp, rr = push_foot((t + 0.5) % 1.0, P)
    return merge({"hips": (0.09 * P.L * math.cos(w), -0.06 * P.L, hz), "hips_rot": (22, -4 * math.cos(w), 7 * math.sin(w)),
                  "spine": (14, 2 * math.cos(w), -4 * math.sin(w)), "chest": (10, 2 * math.cos(w), -6 * math.sin(w)),
                  "head": (-34, 0, 3 * math.sin(w))},
                 feet(P, lx, -rx, yl=ly, yr=ry, zl=lz, zr=rz, rl=(lp, -lr, lyaw), rr=(rp, rr, -ryaw)),
                 carry(P, hz, dx=0.05 * math.cos(w), dz=0.03 * math.sin(2 * w)))


def crossover(t, P, side=1):
    """Turning to its left (side 1; -1: to its right): the outside skate steps over in front of the inside one while
    the inside one pushes under the body; everything leans into the turn."""
    w = 2 * math.pi * t
    hz = -0.24 * P.L
    # outside foot (right when turning left): over the top in the first half, then pushes out
    if t < 0.42:
        a = ease(t / 0.42)
        ox, oy, oz = lerp(-P.W - 0.40 * P.L, P.W * 0.4, a), lerp(-0.12 * P.L, 0.16 * P.L, a), math.sin(math.pi * a) * 0.14 * P.L
    else:
        a = ease((t - 0.42) / 0.58)
        ox, oy, oz = lerp(P.W * 0.4, -P.W - 0.40 * P.L, a), lerp(0.16 * P.L, -0.12 * P.L, a), 0.0
    # inside foot: pushes under (crossunder) in the first half, then comes back round
    if t < 0.5:
        a = ease(t / 0.5)
        ix, iy, iz = lerp(P.W * 1.4, -P.W * 0.6, a), lerp(0.02 * P.L, -0.10 * P.L, a), 0.0
    else:
        a = ease((t - 0.5) / 0.5)
        ix, iy, iz = lerp(-P.W * 0.6, P.W * 1.4, a), lerp(-0.10 * P.L, 0.02 * P.L, a), math.sin(math.pi * a) * 0.09 * P.L
    edge = 18
    pose = merge({"hips": (0.10 * P.L, -0.05 * P.L, hz), "hips_rot": (16, 10, 6 + 4 * math.sin(w)), "spine": (11, 4, 4),
                  "chest": (9, 3, 6), "head": (-26, -8, 10)},
                 feet(P, ix, ox, yl=iy, yr=oy, zl=iz, zr=oz, rl=(0, edge, 10), rr=(0, edge, 14),
                      pl=(0.4, 1, 0), pr=(0.2, 1, 0)),
                 carry(P, hz, dx=0.04 * math.sin(w)))
    return pose if side > 0 else mirror_legs(pose)


def hockey_stop(t, P):
    """Both skates turned across (toes to its right) out in front of it, the hips swung round, sunk and leaning back
    against the slide, the shoulders still facing the way it was going."""
    a = ease(t / 0.16)
    hz = -lerp(0.12, 0.31, a) * P.L
    shake = math.sin(t * 60) * 0.004 * P.L * a
    return merge({"hips": (lerp(0, -0.02, a) * P.L, lerp(-0.04, -0.24, a) * P.L, hz + shake),
                  "hips_rot": (lerp(14, -14, a), 0, lerp(0, -80, a)), "spine": (lerp(10, 0, a), 0, lerp(0, 22, a)),
                  "chest": (lerp(8, 0, a), 0, lerp(0, 26, a)), "head": (lerp(-24, -8, a), 0, lerp(0, 18, a))},
                 feet(P, lerp(P.W, 0.04 * P.L, a), lerp(-P.W, -0.06 * P.L, a), yl=lerp(0.05, 0.36, a) * P.L,
                      yr=lerp(-0.05, 0.04, a) * P.L, rl=(0, lerp(0, -24, a), lerp(0, -85, a)),
                      rr=(0, lerp(0, -22, a), lerp(0, -82, a)), pl=(lerp(0.25, -1.0, a), lerp(1, 0.5, a), 0),
                      pr=(lerp(-0.25, -1.0, a), lerp(1, 0.5, a), 0)),
                 carry(P, hz, dx=-0.05 * a, dz=0.08 * a, at=(PUCK[0] + 0.05 * a, PUCK[1] - 0.05 * a)))


CLIPS = {k: v for k, v in SP.CLIPS.items() if k not in NEW}
CLIPS.update({
    "skate_stride": (stride, 1.0, True),
    "crossover": (lambda t, P: crossover(t / 0.8, P, 1), 0.8, True),
    "crossover_r": (lambda t, P: crossover(t / 0.8, P, -1), 0.8, True),
    "hockey_stop": (hockey_stop, 0.6, False),
})
