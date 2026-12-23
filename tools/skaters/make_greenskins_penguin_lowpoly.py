"""The Greenskins Druid's penguin, low poly (#503): a scruffy grey-brown rockhopper, an orange crest, antlers and dry leaves, mushrooms on
his mossy shoulders, the team's ragged collar and tabard front and back, iron at his ankles. He carries the Greenskins Druid's stick
(make_greenskins_druid_lowpoly.py saves it for him). How: lowpoly_penguin.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_penguin_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_penguin import *

P = Penguin("greenskins_penguin", back="5c5a4c", back2="504f43", white="e2d9c4", grey="b9ae98", lean=.042)
P.bird(iris="a8c832", brow="f0a030", beak="d8762a", beak2="b2561c", foot="a06a3c", tail="a8862e")
P.crest([(.150, .02, 1.165, .170, .04, .070, .024, "e07a24"), (.135, .05, 1.190, .150, .06, .125, .024, "b85a1c"), (.160, .05, 1.125, .165, .07, .000, .026, "4b4a40"), (.155, .01, 1.140, .150, .03, .025, .020, "f0a030"),
         (.165, .06, 1.085, .110, .07, -.045, .022, "5c5a4c")])
P.antlers("a5937a", "84725a")
P.crown(9, ("6f9a34", "a8622a", "7fae45", "8a4c24"), "6b4a30")
S = P.torso

# the ragged collar, and the tabard torn at its ends, front and back
C = 16
P.shell([(.800, .030), (.865, .040), (.930, .044), (.975, .034), (.992, .004)], lambda b, i: (CLOTH if i % 2 else DEEP) if b < 2 else PALE if b == 2 else CLOTH, S, C, wall=.018, jag=lambda i: .055 if i % 2 else -.012, turn=.5, deep=.05)
for back, x0, lens in ((False, .055, (.545, .470, .560)), (True, .060, (.420, .330, .440))):
    for j, z1 in enumerate(lens):
        x = (j - 1) * x0 * 2
        zs = [.880 + (z1 - .880) * t for t in (0, .3, .65, 1)]
        P.strip([(z, x * (1 + .18 * t), .062 * (1 - .30 * (t == 1)), .026 + .004 * (j == 1) + .006 * t) for z, t in zip(zs, (0, .3, .65, 1))], (CLOTH, PALE, CLOTH)[j] if not back else (PALE, CLOTH, DEEP)[j], DEEP,
                lambda p: mix(S(p), {"Hips": 1.0}, step(.75, .35, p[2]) * .4), back=back, tip=.050, thick=.013)
x, z = -.020, .700                                                     # a patch sewn on
P.decal([(x - .034, z - .030), (x + .030, z - .036), (x + .036, z + .030), (x - .028, z + .034)], .042, "8a5a34", S)
# moss and mushrooms on the shoulders
for side, s in (("Left", 1), ("Right", -1)):
    sh = P.J[side + "Arm"]
    w = lambda p, side=side: {"Spine": .35, side + "Shoulder": .40, side + "Arm": .25}
    c = V(sh[0] * .88, sh[1], sh[2] + .034)
    P.gem(c, (.056, .088, .090), "7f8f34", w, 7)
    P.gem(c + V(.050 * s, .010, -.010), (.046, .070, .060), "6b7a2c", w, 6)
    for dx, dy, r, h, cap in ((0, -.030, .036, .030, "b5673a"), (.052, .015, .026, .016, "c98a52"), (-.030, .040, .022, .024, "b5673a")):
        P.shroom(c + V(dx * s, dy, h), r, cap, CREAM, w, (.25 * s, 0, 1))
# iron at the ankles
for side in ("Left", "Right"):
    an = P.J[side + "Foot"]
    P.tube([(an[0], an[1], .120, .064), (an[0], an[1], .165, .068)], "7c7672", P.leg(side), 8)
    for a in (-.7, 0, .7):
        P.gem((an[0] + math.sin(a) * .066, an[1] - math.cos(a) * .066, .143), (.011, .011, .011), "9a5a34", P.leg(side), 4)
P.done()
