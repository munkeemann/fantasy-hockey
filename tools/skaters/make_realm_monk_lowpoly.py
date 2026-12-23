"""The Realm Monk, low poly (#503): shaven-headed, a cream gi over bare arms, the team's sash and tabard with a gold sun, wrapped
forearms and shins; and his plain dark stick, rope at the grip and the heel. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_monk_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("realm_monk", "realm_monk")
GI, FOLD, WRAP, BROW = "ecdfc0", "d3c29c", "d8c6a0", "5a3a28"
TANNED, FLUSH = "e0a47a", "cf8a66"

P.legs(GI, thigh=.112, knee=.090, calf=.088, low=.42)                 # loose trousers, gathered under the knee
for side in ("Left", "Right"):                                      # the shins wrapped, a team band at the top
    kn, an = P.J[side + "Leg"], P.J[side + "Foot"]
    P.tube(P.limb(kn, an, [(.34, .070), (.55, .066), (.75, .061), (1.0, .056)]), [WRAP, FOLD, WRAP], P.leg(side), 7)
    for t in (.40, .62):
        P.tube(P.limb(kn, an, [(t - .035, .074 - .010 * t), (t + .035, .073 - .010 * t)]), CLOTH, P.leg(side), 7)
P.boots(LEATHER, top=.80, r=.070, strap=None, cuff=("fold", TAN))
P.trunk([(.1, .120, .100), (1, .150, .118), (2, .128, .100)], GI)
P.trunk([(1.8, .130, .102), (2.6, .140, .108), (3.4, .160, .122), (4.1, .172, .118), (4.75, .130, .088), (5.05, .066, .062)], GI)
P.neck(TANNED, .056)
# the gi's collar: two team-coloured bands crossing on the chest
for s in (1, -1):
    P.strap((4.95, .072 * s), (2.3, -.070 * s), (.076, .124, .130 - .004 * s, .124, .112), CLOTH if s > 0 else PALE, .024)
P.skirt([(1.7, .146, .112), (.9, .176, .142), (-.6, .206, .168)], lambda r, c: GI if (c // 2) % 2 else FOLD, FOLD, points=.012)
P.belt(1.75, .142, .110, CLOTH, None, wide=.085)
P.belt(1.75, .146, .114, LEATHER, None, wide=.030)
P.flap([(1.7, .060, .150), (.4, .066, .176), (-1.2, .074, .196), (-2.6, .079, .200), (-2.9, .080, .200)], CLOTH, DEEP, tip=.07, trim=GOLD)
c = P.at(-1.6, 0, .214)                                              # its sun
P.gem(c, (.030 * P.k, .010 * P.k, .030 * P.k), GOLD, P.hang(1.6, -2.9), 8, (0, 0, 1))
P.arms(TANNED, up=.062, mid=.066, elbow=.052, low=.056, to=.98)
P.bracers(WRAP, None, r=.060, a=.30, b=.96)
for side in ("Left", "Right"):                                      # short sleeves
    sh, el = P.al[side][:2]
    P.tube(P.limb(sh, el, [(-.36, .060), (.02, .080), (.30, .092), (.27, .066)]), [GI, FOLD, CLOTH], P.arm(side), 8)
P.hands(TANNED)
P.head(TANNED, FLUSH, jaw=1.04)
P.eyes("6b4a2a", BROW, angry=.007, size=.94)
P.mouth(z=1.507)
P.cap("b98a6c", z=1.665, out=1.012, tall=.8)                       # shaven
P.ears("human", TANNED, FLUSH)
P.done()

K = Stick("realm_monk", "realm_monk_stick")
WOOD, WOOD2, ROPE = "8a4a2c", "6f3922", "e0cda2"
K.shaft([(1.094, .013), (1.02, .015), (.70, .0135), (.38, .0135), (.26, .016), (.16, .022, .014), (.05, .026, .012, .010)], [WOOD2, WOOD, WOOD, WOOD, WOOD2, WOOD])
for z0, z1 in ((.90, .935), (.94, .975), (.98, 1.015), (1.02, 1.055), (.365, .390), (.395, .420)):
    K.wrap(z0, z1, .0185, ROPE)
slab = [(-.016, .046, .150, .0120), (.030, .016, .104, .0115), (.095, .002, .078, .0100), (.155, .000, .070, .0090), (.197, .014, .056, .0070)]
K.blade(slab, WOOD)
K.tape([(.070, .0085, .087, .0110), (.120, .0030, .076, .0100)], TEAM)
K.done()
