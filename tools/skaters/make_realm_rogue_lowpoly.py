"""The Realm Rogue, low poly (#503): a halfling in a feathered brown cap, brown leathers over a blue shirt, a big hooded cloak; and
his plain shaft with a curved knife for a blade. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_rogue_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("realm_rogue", "realm_rogue", head=.95, size=1.28)
k, hs = P.k, P.hs
HAIR, HAIR2, FELT, FELT2, HOSE, HIDE, SHIRT = "7a4322", "5d3018", "8a5a34", "6b4426", "54402f", "8a5430", "e6d6b4"
FOLD = "2b67b8"

P.legs(HOSE, thigh=.104, knee=.080, calf=.078, low=.6)
P.boots(LEATHER, top=.34, r=.082, cuff=("fold", TAN), foot=1.08, buckle=STEEL)
P.trunk([(.1, .130, .110), (1, .156, .126), (2, .140, .114)], HOSE)
P.trunk([(1.6, .148, .118), (2.6, .152, .122), (3.4, .172, .130), (4.2, .176, .120), (4.75, .130, .092), (5.05, .064, .062)], [LEATHER, HIDE, LEATHER, LEATHER, CLOTH])
P.flap([(4.5, .046, .116), (3.2, .038, .140), (1.7, .034, .130)], CLOTH, tip=0, thick=.006)                       # the shirt between
P.skirt([(1.7, .152, .124), (.4, .182, .150), (-.75, .205, .172), (-1.35, .216, .182)], lambda r, c: CLOTH if r == 2 else (LEATHER if c % 2 else HIDE), DARK, points=.045)
P.strap((4.5, .115), (1.9, -.130), (.118, .150, .154, .146, .132), DARK, .024)
P.belt(1.65, .170, .142, DARK, STEEL, wide=.052, big=1.15)
P.pouch(.9, -.165, .105, size=1.15)

P.arms(SHIRT, up=.062, mid=.074, elbow=.060, low=.056, to=.5)
for side in ("Left", "Right"):                                      # the jerkin's short sleeves, blue at the edge
    sh, el = P.al[side][:2]
    P.tube(P.limb(sh, el, [(-.36, .052), (.02, .072), (.34, .088), (.50, .092), (.46, .066)]), [LEATHER, LEATHER, CLOTH, CLOTH], P.arm(side), 8)
P.bracers(LEATHER, TAN, r=.074, a=.30, b=.98)
P.hands(SKIN, size=1.02)

def cowl(rows, cols):
    """A hood lying round the neck: rows (level, half-width, half-depth, back, how much higher behind), out, up and in again."""
    g = [[p + V(0, 0, up * k * math.sin(2 * math.pi * (i + .5) / 12)) for i, p in enumerate(P.ring(lv, rx, ry, 12, .5, dy))] for lv, rx, ry, dy, up in rows]
    P.loft(g, cols, P.torso, caps=(False, False), away=P.at(4.9, 0, -.03))


# the cloak: a cape, a mantle and the hood lying round his neck
P.cape(bottom=-3.5, wide=.40, top=4.75, start=.200, off=.155, ragged=.035)
P.mantle(.262, .185, .222, points=.02, low=3.75, top=5.1, col=lambda r, c: (PALE if c % 2 else CLOTH) if r else CLOTH)
cowl(((4.4, .150, .130, .01, 0), (4.85, .186, .170, .035, .015), (5.35, .176, .166, .045, .045), (5.45, .136, .130, .038, .045), (4.9, .095, .092, .02, 0)), [CLOTH, PALE, CLOTH, DEEP])
P.gem(P.at(4.35, 0, .172), (.030 * k, .018 * k, .030 * k), GOLD, "Spine", 7)

P.neck(SKIN, .054)
P.head(SKIN, BLUSH, jaw=1.06, cheek=1.0, chin=.006, nose=1.15, nose_wide=1.35, nose_col=BLUSH)
P.eyes("7a4a22", HAIR2, size=1.02, angry=.006, brow_big=1.35)
P.patch([(-.030, 1.508), (.006, 1.506), (.036, 1.517), (.026, 1.503), (.002, 1.498), (-.018, 1.502)], .0042, "9c4a3c")          # half a smile
P.ears("elf", SKIN, BLUSH, size=.62)
P.cap(HAIR, z=1.60, out=1.05, nape=1.50)
for a in (((.060, -.120, 1.700), (.092, -.142, 1.670), (.112, -.128, 1.622), .026, HAIR), ((-.040, -.130, 1.700), (-.078, -.152, 1.672), (-.108, -.136, 1.625), .028, HAIR2),
          ((.108, -.076, 1.670), (.126, -.094, 1.610), (.116, -.112, 1.530), .024, HAIR2), ((-.108, -.076, 1.670), (-.126, -.094, 1.610), (-.116, -.112, 1.530), .024, HAIR)):
    P.lock(*a)
# the cap: a peaked crown, the brim turned up at the sides and down to a point in front
P.hat([(0, -.026, 1.678, .134, .146), (0, -.026, 1.705, .136, .148), (0, -.018, 1.756, .108, .118), (0, -.004, 1.806, .046, .050), (0, .004, 1.822, .010, .010)], [FELT2, FELT, FELT, FELT], n=10)
rim = []
for f, dz in ((.96, .012), (1.50, .004), (1.50, -.010), (.96, -.012)):
    row = []
    for i in range(12):
        a = 2 * math.pi * i / 12
        x, y = math.cos(a), math.sin(a)
        up = .062 * abs(x) ** 2 - (.026 if y < -.9 else 0) + (.010 if y > .5 else 0)
        row.append(P.h(.134 * f * x, -.026 + .146 * (f + (.16 if y < -.9 and f > 1 else 0)) * y, 1.680 + dz + up * (f - .96) / .54))
    rim.append(row)
P.loft(rim, [FELT, FELT2, FELT2], "Head")


def plume(path, col, col2):
    """A feather along (x, y, z, half-width): flat, a spine down the middle."""
    rows = []
    for i, (x, y, z, r) in enumerate(path):
        d = unit(V(*path[min(i + 1, len(path) - 1)][:3]) - V(*path[max(i - 1, 0)][:3]))
        a = unit(np.cross(d, V(0, 1, 0)))
        c = V(x, y, z)
        rows.append([P.h(q) for q in (c + a * r, c - V(0, .010, 0), c - a * r, c + V(0, .010, 0))])
    P.loft(rows, lambda f, m, n: col if f % 4 in (0, 3) else col2, "Head", rough=1.4)


plume([(-.112, -.080, 1.700, .008), (-.140, -.076, 1.760, .030), (-.178, -.070, 1.805, .040), (-.232, -.064, 1.806, .038), (-.270, -.060, 1.768, .026), (-.282, -.058, 1.725, .003)], PALE, CLOTH)
P.done()

K = Stick("realm_rogue", "realm_rogue_stick")
WOOD, WOOD2, BLADE, BLADE2 = "c98a3c", "a96f2b", "bfc3c6", "a3a8ac"
K.shaft([(1.000, .010), (.985, .0165), (.80, .0160), (.60, .0150), (.42, .0155), (.262, .0175)], [WOOD2, WOOD, WOOD, WOOD2, WOOD])
K.wrap(.800, .975, .0185, TEAM)
for z in (.800, .860, .920, .978):
    K.wrap(z - .006, z + .006, .0205, TAN)
K.wrap(.262, .300, .0215, IRON)
K.gem((0, 0, .300), (.012, .026, .026), IRON, NONE, 6)
# the knife: a broad curved blade, its edge below, the point at the toe
rows = [(-.150, .196, .226, .003), (-.120, .118, .226, .007), (-.070, .058, .238, .010), (-.020, .024, .270, .012), (.022, .009, .262, .012), (.040, .005, .168, .012), (.080, .001, .110, .010), (.130, .000, .064, .007), (.172, .008, .030, .003)]
K.loft([[V(x, 0, lo), V(x, t * .7, lo + (hi - lo) * .22), V(x, t, hi - (hi - lo) * .12), V(x, 0, hi), V(x, -t, hi - (hi - lo) * .12), V(x, -t * .7, lo + (hi - lo) * .22)] for x, lo, hi, t in rows],
       lambda f, m, n: "e2e4e4" if f % 6 in (0, 5) else (BLADE if f % 6 in (1, 4) else BLADE2), NONE)
K.done()
