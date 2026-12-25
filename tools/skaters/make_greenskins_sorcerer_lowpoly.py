"""The Greenskins' Sorceress, low poly (#503): short tousled red hair over long ears, a team-coloured tunic with a yellow neckerchief,
hem and patches, a belt with a pouch and keys; and her gnarled stick, a shard of jade at the top and for a blade. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_sorcerer_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_goblins import *

P = Person("greenskins_sorcerer", "body_goblin_f", size=1.2, head=.92)
SKIN_, CHEEK, YELLOW, YELLOW2, HAIR, HAIR2, TROUSER, BOOT = "86bd4c", "a3c65a", "ebb02f", "c98d20", "b23a22", "8f2a1b", "4a4046", "6a4028"

sit_low(P)
P.legs(TROUSER, thigh=.096, knee=.084, calf=.082, low=.6)
P.boots(BOOT, top=.42, r=.084, cuff=("fold", "8a5836"), strap=None)
body = [(.6, .150, .124), (1.6, .142, .116), (3.0, .166, .130), (4.1, .180, .126), (4.7, .130, .096), (5.1, .070, .066)]
P.trunk(body, [CLOTH, CLOTH, "3a7ad0", CLOTH, CLOTH])
skirt = [(1.7, .148, .122), (.5, .214, .172), (-1.1, .256, .208), (-1.8, .270, .220)]
P.skirt(skirt, lambda r, c: YELLOW if r == 2 else (CLOTH if (c // 2) % 2 else "3a7ad0"), points=.020, most=.93)
P.belt(1.65, .152, .126, DARK, STEEL, wide=.055)
P.strap((1.7, .050), (-.3, .066), (.140, .150, .164, .176, .186), DARK, .017, P.hang(1.7, -1.8, .93))              # the belt's end
P.pouch(.9, -.150, .125, "7d4a2a", TAN, 1.15)
key(P, P.at(1.5, -.072, front(skirt, -.4, -.072) + .010), .150, "a5a3a0", P.hang(1.7, -1.8, .93))
hem = P.hang(1.7, -1.8, .93)
patch(P, body, [(3.35, .075), (3.1, .112), (2.55, .110), (2.3, .070), (2.7, .040)], YELLOW, P.torso)
patch(P, skirt, [(.55, -.120), (.3, -.070), (-.6, -.075), (-.7, -.130)], YELLOW2, hem, back=True)
P.neck(SKIN_, .050)
P.mantle(.172, .176, .150, lambda r, c: YELLOW2 if (c + r) % 2 else YELLOW, YELLOW2, points=.030, top=5.35, low=3.4, C=10)
P.arms(SKIN_, up=.050, mid=.054, elbow=.046, low=.050, to=.98)
for side in ("Left", "Right"):
    sh, el, wr = P.al[side][:3]
    P.tube(P.limb(sh, el, [(-.40, .058), (.0, .076), (.50, .082), (.92, .078)]), CLOTH, P.arm(side), 8)
    P.tube(P.limb(sh, el, [(.70, .074), (.72, .094), (1.02, .092), (1.04, .064)]), PALE, P.arm(side), 8)             # rolled up
P.hands(SKIN_, size=1.25)

P.head(SKIN_, CHEEK, jaw=.88, cheek=1.0, brow=1.0, nose=0)
nose(P, [(.004, 1.632, .011), (.022, 1.596, .016), (.046, 1.560, .024), (.006, 1.540, .019)], SKIN_, "9cb556")
P.eyes("8fae22", None, size=1.24, lash="33140f", dx=.002)
for s in (1, -1):
    P.patch([(.022 * s, 1.655), (.026 * s, 1.668), (.066 * s, 1.684), (.100 * s, 1.668), (.066 * s, 1.669)], .010, HAIR2)
    for x, z in ((.068, 1.558), (.084, 1.566), (.080, 1.546)):                                                    # freckles
        P.patch([(x * s, z + .005), ((x + .005) * s, z), (x * s, z - .005), ((x - .005) * s, z)], .003, "5f8f35")
P.mouth("7a3a30", wide=.95, smile=.004, z=1.508)
ears(P, [(.100, .000, 1.595, .046, .046, .014), (.165, .010, 1.628, .058, .054, .022), (.235, .030, 1.655, .044, .040, .018), (.330, .055, 1.690, .004, .004, .002)], SKIN_, "b5a052")
# the hair: a cap, a swept fringe, tufts at the crown and all round the nape
P.cap(HAIR, z=1.645, out=1.10, tall=1.25, nape=1.50)
for r, m, t, w, c in (((.050, -.125, 1.765), (-.010, -.176, 1.730), (-.092, -.158, 1.672), .040, HAIR), ((.030, -.120, 1.775), (.064, -.165, 1.735), (.116, -.140, 1.660), .036, HAIR2),
                      ((-.060, -.090, 1.760), (-.112, -.125, 1.700), (-.126, -.118, 1.600), .034, HAIR2), ((.080, -.080, 1.750), (.128, -.110, 1.680), (.120, -.112, 1.570), .032, HAIR),
                      ((-.105, -.060, 1.700), (-.130, -.085, 1.590), (-.112, -.098, 1.500), .026, HAIR), ((.105, -.050, 1.690), (.128, -.075, 1.570), (.104, -.092, 1.480), .026, HAIR2),
                      ((-.050, -.060, 1.765), (.030, -.050, 1.812), (.128, -.020, 1.770), .046, HAIR), ((.030, .010, 1.765), (-.050, .030, 1.800), (-.140, .050, 1.740), .042, HAIR2),
                      ((-.020, -.110, 1.745), (-.050, -.160, 1.722), (-.040, -.166, 1.668), .036, HAIR), ((.010, -.060, 1.775), (-.060, -.060, 1.800), (-.136, -.040, 1.735), .040, HAIR),
                      ((.0, .050, 1.755), (.020, .115, 1.750), (.010, .165, 1.690), .046, HAIR), ((.060, .060, 1.740), (.110, .090, 1.730), (.165, .105, 1.690), .034, HAIR2)):
    P.lock(r, m, t, w, c)
for s in (1, -1):
    P.lock((.092 * s, -.070, 1.745), (.130 * s, -.078, 1.665), (.124 * s, -.062, 1.575), .036, HAIR2 if s > 0 else HAIR)
    P.lock((.060 * s, -.110, 1.752), (.100 * s, -.128, 1.710), (.122 * s, -.100, 1.645), .032, HAIR if s > 0 else HAIR2)
for i, x in enumerate((-.105, -.060, -.020, .024, .066, .108)):
    y = .118 - 3.2 * x * x
    P.lock((x * .95, y - .020, 1.660), (x * 1.08, y + .022, 1.570), (x * 1.18, y + .020 + .010 * (i % 2), 1.462 - .018 * (i % 2)), .034, HAIR2 if i % 2 else HAIR)
P.done()

K = Stick("greenskins_sorcerer", "greenskins_sorcerer_stick")
K.end(.062)
WOOD, WOOD2, JADE, JADE2, CORD = "5d5040", "473c31", "58dcb0", "8ff0cf", "a89c86"
K.shaft([(.960, .004, .004, -.026), (.900, .015, .014, -.018), (.830, .022, .019, -.004), (.770, .021, .019, .002), (.715, .0165, .0165, .010), (.650, .017, .0165, .014), (.580, .016, .016, .004),
         (.510, .0175, .0165, -.004), (.440, .017, .017, .004), (.340, .018, .018, -.004), (.200, .019, .018, .002), (.110, .020, .015, .006)], [WOOD2, WOOD, WOOD2, WOOD, WOOD, WOOD2, WOOD, WOOD, WOOD2, WOOD, WOOD2])
K.leaf((-.016, .800), (-.054, .872), .013, WOOD2)
K.leaf((.004, .845), (.030, .915), .012, WOOD)
two = lambda f, m, n: JADE2 if f % 2 else JADE
K.gem((.006, 0, .838), (.118, .024, .034), two, NONE, 6, (.68, 0, .74))                                          # the shard through its head
for z in (.772, .790):
    K.wrap(z - .006, z + .006, .0245, CORD, .0)
K.wrap(.200, .335, .0215, TEAM, -.001)
for z in (.205, .268, .330):
    K.wrap(z - .006, z + .006, .0240, CORD, -.001)
K.leaf((-.012, .322), (-.050, .225), .012, TEAM, .005)
for i, (x, z) in enumerate(((-.056, .665), (-.034, .620))):                                                      # beads and feathers on two cords
    K.tube([(-.016, -.006, .780, .003), (x, -.010, z, .003)], CORD, NONE, 4)
    K.gem((x * .86, -.010, z + .026), (.012, .011, .011), ("c8804a", "e3d4b0")[i], NONE, 5)
    K.gem((x, -.010, z), (.013, .012, .012), ("e3d4b0", "c8804a")[i], NONE, 5)
    K.leaf((x, -.010, z - .008), (x - .030, -.010, z - .100), .015, ("6a6560", "8b847a")[i], .004)
slab = [(-.014, .060, .172, .0135), (.022, .026, .134, .0150), (.066, .008, .102, .0140), (.112, .000, .090, .0115), (.140, .006, .062, .0080), (.166, .020, .030, .0030)]
K.shaft([(.120, .0200, .0150, .005), (.062, .0230, .0140, 0)], WOOD2)
K.lay(slab, 27)      # (#512: flat on the ice)
K.blade(slab, lambda f, m, n: JADE2 if (f * 7) % 5 < 2 else JADE)
for a, b in (((-.006, .062), (.036, .124)), ((.032, .030), (.012, .146)), ((.052, .012), (.082, .100))):
    for y in (1, -1):
        K.tube([(a[0], .0172 * y, a[1], .0035), (b[0], .0172 * y, b[1], .0035)], WOOD2, NONE, 4)
K.done()
