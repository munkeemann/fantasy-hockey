"""The Realm Druid's penguin, low poly (#503): a stocky charcoal rockhopper, yellow brows and an orange beak, an antler-and-leaf crown, the
team's big scarf with two long tails down his back. He carries the Realm Druid's stick. How: lowpoly_penguin.py.

    blender -b --factory-startup --python tools/skaters/make_realm_penguin_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_penguin import *

P = Penguin("realm_penguin", back="45434a", back2="3a383f", white="f6f3ec", grey="d3d0cf")
P.bird(iris="f08a24", brow="f4cf4a", tail="6b4a30")
P.crest([(.150, .02, 1.165, .150, .05, .075, .020, "f4cf4a"), (.140, .05, 1.185, .130, .07, .110, .020, "45434a"), (.160, .05, 1.130, .150, .08, .015, .022, "3a383f"), (.155, .00, 1.140, .135, .03, .020, .015, "f7dc78")])
P.antlers("a98560", "8a6844")
P.crown(9, ("7fae45", "5f8f35", "94c455"), "7a5636")

# the scarf: a thick roll round the neck, a knot at the side, its tails down the back
S = P.torso
P.shell([(.880, .010), (.900, .050), (.945, .066), (.985, .050), (1.000, .006)], [DEEP, CLOTH, PALE, CLOTH], S, 14)
P.shell([(.835, .012), (.850, .038), (.890, .050), (.915, .030)], [DEEP, CLOTH, DEEP], S, 14, turn=.5)
for x, z1, c, tr in ((-.085, .300, CLOTH, PALE), (.095, .400, PALE, CLOTH)):
    zs = [.930 + (z1 - .930) * t for t in (0, .2, .45, .72, .88, 1)]
    P.strip([(z, x * (1 + .25 * t), .062 + .022 * t, g) for z, t, g in zip(zs, (0, .2, .45, .72, .88, 1), (.050, .046, .034, .034, .040, .048))], lambda r, k, c=c, tr=tr: tr if r in (2, 4) else c, DEEP, lambda p: mix(S(p), {"Hips": 1.0}, step(.75, .35, p[2]) * .5), back=True, tip=.045, thick=.016)
P.gem(P.front(0, .925, .072, back=True), (.070, .034, .044), CLOTH, S, 6, (1, 0, 0))
P.strip([(.900, .085, .046, .052), (.780, .100, .054, .022), (.690, .108, .060, .020), (.655, .110, .062, .022)], lambda r, k: PALE if r == 1 else CLOTH, DEEP, S, tip=.035, thick=.016)     # a short end in front
P.gem(P.front(.080, .905, .066), (.042, .026, .036), DEEP, S, 6)
# straps at the ankles
for side in ("Left", "Right"):
    an = P.J[side + "Foot"]
    for z in (.150, .110):
        P.tube([(an[0], an[1], z - .015, .058), (an[0], an[1], z + .015, .060)], LEATHER, P.leg(side), 7)
P.done()
