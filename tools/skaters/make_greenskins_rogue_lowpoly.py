"""The Greenskins' Rogue, low poly (#503): a bald old goblin cutpurse, very wide notched ears, a hooked nose and heavy eyelids; a ragged
team-coloured tunic, patched, hung with what he has lifted: coins, keys, a jewel; wrapped wrists, strapped shoes. His stick is a
crooked branch with an iron hook. How: lowpoly_people.py, lowpoly_goblins.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_rogue_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_goblins import *

P = Person("greenskins_rogue", "greenskins_rogue", size=1.1, head=1.14)
SKIN_, SKIN2, FOLD, RAG, RAG2, WRAP, WRAP2 = "7a9443", "93a653", "566c30", "94866c", "7a6d57", "c2ae8a", "9f8c6c"

sit_low(P)
P.legs(SKIN_, thigh=.086, knee=.064, calf=.060, low=.6)
P.boots(LEATHER, top=.42, r=.078, cuff=("fold", "93623c"), strap=DARK, toe="6a6058")
body = [(.4, .140, .112), (1.6, .134, .108), (2.8, .160, .120), (4.0, .182, .122), (4.7, .128, .092), (5.0, .080, .072)]
P.trunk(body, [CLOTH, CLOTH, "3a7ad0", CLOTH, CLOTH])
skirt = [(1.6, .138, .112), (.3, .218, .166), (-1.3, .256, .200), (-2.7, .282, .216)]
P.skirt(skirt, lambda r, c: RAG if c in (7, 8) else (RAG2 if c == 2 else (CLOTH if (c // 2) % 2 else "3a7ad0")), points=.085, most=.93)
hem = P.hang(1.6, -2.7, .93)
patch(P, body, [(3.7, -.045), (3.6, -.105), (2.6, -.112), (2.4, -.060)], RAG, P.torso)
patch(P, body, [(2.7, .050), (2.5, .110), (1.9, .105), (2.0, .045)], "7f9150", P.torso)
patch(P, body, [(3.6, .020), (3.4, .095), (2.4, .080), (2.6, .010)], RAG, P.torso, back=True)
patch(P, skirt, [(.0, .030), (-.1, .100), (-1.2, .110), (-1.0, .040)], RAG2, hem, back=True)
for lv in (2.5, 3.1, 3.7):                                          # the laces
    for a in (1, -1):
        P.strap((lv - .20, -.030 * a), (lv + .20, .030 * a), front(body, lv, 0) + .008, "d8c49a", .006)
P.neck(SKIN_, .046)
# ragged shoulders and a turned-up collar
rag_sleeve(P, [(-.40, .062), (-.04, .086), (.24, .092), (.46, .090)], (RAG, RAG2), tear=.24)
P.mantle(.212, .166, .158, lambda r, c: RAG if c in (3, 9) and r else (PALE if (c + r) % 2 else CLOTH), points=.055, top=5.0, low=3.95, C=14)
g = []
for lv, r, up in ((4.75, .082, 0), (5.35, .098, .012), (5.75, .112, .022)):
    g.append([p + V(0, 0, (up if p[1] > P.y(5) else -up * 1.6) * P.k) for p in P.ring(lv, r, r * .95, 10, 0)])
P.cloth(g, lambda r, c: unit(V(0, P.y(5), g[r][c][2]) - g[r][c]) * .010, CLOTH, DEEP, P.torso, wrap=True)
P.belt(1.6, .146, .120, DARK, STEEL, wide=.050)
# the loot
w = P.hang(1.6, -2.7, .93)
f = lambda lv, x: front(skirt, lv, x) + .014
P.gem(P.at(.7, -.165, .075), (.062 * P.k, .046 * P.k, .046 * P.k), "6b2f3a", w, 6)
P.gem(P.at(1.35, -.160, .072), (.018 * P.k, .026 * P.k, .026 * P.k), GOLD, w, 6)
for i, (lv, x, r, c) in enumerate(((.75, -.105, .025, "c9ccd0"), (.20, -.075, .027, GOLD), (-.45, -.100, .026, GOLD))):
    coin(P, P.at(lv, x, f(lv, x)), r, c, w)
key(P, P.at(1.35, .050, f(.2, .050)), .140, "a5a3a0", w)
key(P, P.at(1.35, .098, f(.2, .098)), .115, GOLD, w)
P.gem(P.at(.75, .148, .095), (.034 * P.k, .024 * P.k, .026 * P.k), "3fd0a0", w, 5)
P.arms(SKIN_, up=.044, mid=.050, elbow=.043, low=.044, to=.98)
P.bracers(WRAP2, None, r=.056, a=.30, b=.92)
for side in ("Left", "Right"):
    el, wr = P.al[side][1:3]
    for t, q in ((.40, .062), (.60, .059), (.80, .055)):
        P.tube(P.limb(el, wr, [(t - .06, q), (t + .06, q * .97)]), WRAP, P.arm(side), 7)
P.hands(SKIN_, size=1.22)

P.head(SKIN_, SKIN2, jaw=.86, cheek=1.0, brow=1.04, chin=.012, nose=0)
nose(P, [(.004, 1.640, .014), (.040, 1.612, .021), (.070, 1.580, .030), (.076, 1.548, .032), (.066, 1.520, .020), (.026, 1.526, .014)], SKIN_, "a9804e")
P.eyes("c98a2c", None, size=1.06, white="efe6c4", lash="33401e", dx=.004)
for s in (1, -1):
    X = lambda pts: [((x + .004) * s, z) for x, z in pts]
    P.patch(X([(.018, 1.606), (.022, 1.628), (.054, 1.640), (.092, 1.628), (.094, 1.612), (.056, 1.612)]), .0145, "8ba04c")       # heavy lids
    P.patch(X([(.014, 1.624), (.016, 1.646), (.056, 1.660), (.100, 1.654), (.058, 1.638)]), .0170, FOLD)                              # a scowl
    P.patch(X([(.030, 1.578), (.056, 1.572), (.086, 1.584), (.060, 1.562)]), .0040, FOLD)                                              # bags
    P.patch(X([(.028, 1.546), (.034, 1.548), (.058, 1.512), (.050, 1.508)]), .0035, FOLD)                                              # lines by the mouth
for z, a in ((1.690, .046), (1.708, .034)):
    P.patch([(-a, z), (0, z + .004), (a, z), (0, z - .004)], .0035, FOLD)
P.patch([(-.040, 1.494), (0, 1.505), (.040, 1.494), (.036, 1.489), (0, 1.497), (-.036, 1.489)], .0045, "3f3020")                       # his mouth, turned down
for x in (-.026,):
    P.patch([(x - .007, 1.496), (x + .007, 1.500), (x, 1.516)], .0085, "e8d79a")                                                      # one tooth up
ears(P, [(.100, .000, 1.590, .048, .050, .014), (.170, .008, 1.630, .066, .068, .026), (.225, .018, 1.655, .064, .040, .026), (.250, .022, 1.664, .058, .058, .024), (.320, .036, 1.700, .034, .030, .016), (.415, .055, 1.742, .004, .004, .002)],
     SKIN_, "b4784e")
earring(P, .170, -.002, 1.545, .020, STEEL, (-1,))
P.done()

if __name__ == "__main__":
    crooked_branch("greenskins_rogue")
