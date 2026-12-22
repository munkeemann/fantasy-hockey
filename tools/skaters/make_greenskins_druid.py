"""The Greenskins' Druid (#468, the owner: "Let's make a new model for the greenskin Druid. He looks too much like a regular
orc right now"), modelled in code after the owner's pick, docs/concept/druid_greenskins.jpg: a stout frog man in a hooded
poncho of woven orange reed, a lily pad for a hat, gourds and herb pouches at his belt. How and the flags: body_kit.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_druid.py -- [--preview <dir>] [--draft]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from body_kit import *

J = Joints(hips=(0, 0, .74), spine2=(0, 0, .84), spine1=(0, 0, .94), spine=(0, 0, 1.05), neck=(0, -.01, 1.25),
           head=(0, -.02, 1.37), top=(0, -.02, 1.72), shoulder=(.30, .01, 1.13), elbow=(.536, .025, .945),
           wrist=(.81, .01, .73), thigh=(.17, 0, .67), knee=(.20, -.03, .42), ankle=(.215, .02, .16), toe=(.235, -.11, .07),
           face_y=-.30)
ARM = unit(J.wrist - J.shoulder)
FORE = unit(J.wrist - J.elbow)
FROG, FROG2, PALE = "a09a55", "77743c", "c6ba80"
REED, REED2, REED3, HIDE, MOSS, MOSS2 = "dc7a26", "b9501c", "eda04c", "8f4327", "7f8a34", "586428"

BODY = Lathe([(.70, .37, .335, .285), (.80, .405, .390, .305), (.90, .435, .430, .315), (1.0, .440, .415, .315), (1.09, .415, .355, .30), (1.17, .35, .285, .27),
              (1.25, .25, .215, .22), (1.31, .19, .18, .18)], p=2.2)
SLEEVE = curve([(.18, .01, 1.10, .180), (.30, .01, 1.10, .170), (.42, .018, 1.03, .152), (.53, .025, .945, .158)], 5)
OPEN = .285           # along the arm from the shoulder: where the poncho's sleeve ends


def around(P):
    return np.arctan2(P[:, 0], -P[:, 1])


def weave(u, v, n=14):
    """Plaited reed: strips over and under each other on the slant, 0..1 high."""
    s, t = (u + v) * n * .707, (v - u) * n * .707
    i, j = np.floor(s), np.floor(t)
    fs, ft = s - i, t - j
    bs, bt = 1 - (2 * fs - 1) ** 2, 1 - (2 * ft - 1) ** 2
    over = np.mod(i + j, 2) < 1
    fine = .10 * np.where(over, np.cos(ft * 18), np.cos(fs * 18))
    return np.where(over, np.sqrt(bt) * (.45 + .55 * bs), np.sqrt(bs) * (.45 + .55 * bt)) + fine, over, i, j


def reeds(P):
    Q = sym(P)
    t = (Q - J.shoulder) @ ARM
    arm = step(-.01, .05, t) * step(.30, .24, np.sqrt(np.maximum(((Q - J.shoulder) ** 2).sum(1) - t * t, 0)))
    out = arm > .5
    u = np.where(out, Q[:, 1] * np.where(P[:, 0] > 0, 1, -1) * 1.0, around(P) * .41)
    v = np.where(out, -t * 1.0, P[:, 2])
    h, over, i, j = weave(u, v)
    return h * (.35 + .65 * np.abs(arm * 2 - 1)), over, i, j


# ---------------------------------------------------------------- the reed poncho
def poncho_solid(P):
    Q = sym(P)
    return BODY.side(P), tube(Q, SLEEVE), (Q - J.shoulder) @ ARM


def poncho(P):
    Q = sym(P)
    b, s, t = poncho_solid(P)
    d = smin(smax(b, P[:, 2] - 1.29, .03), s, .06) - .014 * reeds(P)[0]
    end = OPEN - .035 * rag(Q[:, 1], 14, 1.0)
    d = smax(d, t - end, .008)
    d = smax(d, -np.maximum(s + .020, .15 - t), .007)
    return smax(d, .74 - P[:, 2], .02)


def paint_reed(c):
    h, over, i, j = reeds(c.P)
    r = np.mod(np.sin(i * 12.99 + j * 78.2) * 437.5, 1.0)
    col = mix(hexc(REED), hexc(REED2), np.clip(r * 1.1 - .1, 0, 1) * .8)
    col = mix(col, hexc(REED3), .5 * (r > .8) + .35 * step(.7, 1.0, h))
    col = mix(col, hexc("6e2a10"), .75 * step(.42, .12, h))
    b, s, t = poncho_solid(c.P)
    Q = sym(c.P)
    col = mix(col, hexc(HIDE), step(OPEN - .085, OPEN - .075, t) * (Q[:, 0] > .3))
    return mix(col, hexc("3a180c"), (s < -.014) * (t > .15) * 1.0)


def w_cloth(P):
    z = P[:, 2]
    body = blend(J.torso(P, .13), J.skirt(P, .72, .50, .90, .4), step(.79, .68, z))
    w, on_ = J.arm(P, .26, -.08, .09)
    return blend(body, w, on_)


# ---------------------------------------------------------------- the hood's leather collar, moss on it
def collar(P):
    Q = sym(P)
    b, s, t = poncho_solid(P)
    x, z, a = Q[:, 0], P[:, 2], np.abs(around(P))
    d = smin(smax(b, z - 1.30, .04), s, .07) - .032 - .006 * noise(P, 9, 21)
    moss = step(.34, .52, noise(P, 9, 23)) * step(1.09, 1.12, z)
    d = np.abs(d - .011 * moss * (1 + .8 * noise(P, 34, 24))) - .013
    low = np.where(P[:, 1] < 0, 1.135 + .085 * step(.02, .20, x) - .07 * step(.20, .33, x), 1.05) - .045 * rag(P[:, 0] + .7 * P[:, 1], 11, 2.0)
    d = smax(d, low - z, .009)
    d = smax(d, t - .075 - .03 * rag(P[:, 1], 14, 3.0), .009)
    d = smax(d, (.010 + .20 * np.maximum(1.18 - z, 0)) - x - (P[:, 1] > 0) * 1.0, .010)          # split at the throat
    # two turns of cord lace it
    for h in (1.165, 1.19):
        y = -np.interp(h, BODY.z, BODY.c[:, 2]) - .050
        d = smin(d, cap(P, (-.045, y + .004, h - .004), (.045, y + .004, h + .006), .011), .004)
    return d


def paint_collar(c):
    P = c.P
    col = mix(hexc("a5512f"), hexc("7d3820"), step(-.4, .6, fbm(P, 8, 3, 25)))
    col = mix(col, hexc("c06c3e"), .35 * step(.2, .6, fbm(P, 20, 2, 26)))
    moss = mix(hexc(MOSS), hexc(MOSS2), step(-.3, .5, fbm(P, 15, 3, 27)))
    col = mix(col, moss, step(.30, .42, noise(P, 9, 23) + .10 * noise(P, 34, 28)) * step(1.08, 1.12, P[:, 2]))
    cord = (np.abs(P[:, 0]) < .058) * (np.abs(P[:, 2] - 1.178) < .028) * (P[:, 1] < -np.interp(P[:, 2], BODY.z, BODY.c[:, 2]) - .046)
    return mix(col, hexc("c9a35c"), cord * 1.0)


# ---------------------------------------------------------------- under the belt: the poncho's point, a ragged skirt
SKIRT = Lathe([(.36, .405, .365, .345), (.50, .395, .365, .325), (.66, .380, .355, .295), (.80, .385, .365, .295), (.86, .39, .37, .30)], p=2.15)


def hem(P):
    return .40 + .085 * rag(around(P) / (2 * math.pi), 15, 2.0) + .02 * np.sin(around(P) * 3)


def skirt(P):
    z = P[:, 2]
    a = around(P)
    low = step(.75, .45, z)
    d = SKIRT.side(P) - .014 * low * folds(a, 13, 1.4, 2.2) - .004 * low * folds(a, 29, 1.2, 1.0)
    d = smax(d, (hem(P) - z) * .6, .008)
    d = smax(d, z - .84, .02)
    return smax(d, -smax(SKIRT.side(P) + .028, z - .58, .03), .010)


def paint_skirt(c):
    P, z = c.P, c.P[:, 2]
    col = mix(hexc("95826a"), hexc("6c5a47"), step(-.4, .6, fbm(P, (12, 12, 5), 3, 31)))
    col = mix(col, hexc("6f7038"), .35 * step(.0, .5, fbm(P, 9, 3, 33)))
    col = mix(col, hexc("4a442f"), .55 * step(.06, .0, z - hem(P)))
    return mix(col, hexc("2c271a"), (SKIRT.side(P) < -.016) * (z < .58) * 1.0)


def point_low(P):
    x = np.abs(P[:, 0])
    return .475 + 1.05 * x * (1 - .25 * step(.1, .3, x)) + .012 * np.sin(x * 60)


def point(P):
    z = P[:, 2]
    e = z - point_low(P)
    h = weave(P[:, 0], z)[0]
    d = np.abs(SKIRT.side(P) - .022 - .014 * step(.75, .5, z)) - .013 - .009 * h * step(.035, .05, e) - .004 * step(.045, .035, e)
    return smax(smax(d, -e * .7, .008), z - .82, .01)


def paint_point(c):
    P = c.P
    e = P[:, 2] - point_low(P)
    h, over, i, j = weave(P[:, 0], P[:, 2])
    r = np.mod(np.sin(i * 12.99 + j * 78.2) * 437.5, 1.0)
    col = mix(hexc("cf5b1c"), hexc("a83d16"), r * .8)
    col = mix(col, hexc("e88a34"), .3 * step(.7, 1.0, h))
    col = mix(col, hexc("5e220e"), .75 * step(.42, .12, h))
    trim = mix(hexc("96472a"), hexc(MOSS2), .8 * step(.1, .4, fbm(P, 18, 3, 35)))
    return mix(col, trim, step(.048, .042, e))


# ---------------------------------------------------------------- the belt of bound reeds
def belt(P):
    z = P[:, 2]
    a = around(P)
    s = np.minimum(BODY.side(P), SKIRT.side(P)) - .008
    m = .785 + .006 * np.sin(a * 2 + 1)
    strands = np.abs(np.sin((z - m) / .0235 * math.pi + math.pi / 2))
    d = smax(s - .018 - .012 * np.sqrt(np.clip(1 - strands ** 2, 0, 1)), np.abs(z - m) - .047, .008)
    for h in (-.062, .062):
        d = smin(d, smax(s - .022 - .004 * noise(P, 14, 41), np.abs(z - m - h - .004 * np.sin(a * 9)) - .015, .008), .004)
    y = -np.interp(.785, BODY.z, BODY.c[:, 2]) - .040
    k = 1.0
    for i in range(7):                    # a sheaf of reeds bound across the front of it
        x = (i - 3) * .0165
        k = np.minimum(k, cap(P, (x * 1.5, y - .010 + .004 * (i % 2), .865 - .006 * (i % 3)), (x * .8, y - .018, .785), .0115))
        k = np.minimum(k, cap(P, (x * .8, y - .018, .785), (x * 1.7, y - .012, .655 + .016 * (i % 3) - .05 * (i == 5)), .0115))
    d = np.minimum(d, k)
    q = P - V(0, y - .020, .785)
    wrap = np.sqrt((q[:, 0] / .068) ** 2 + (q[:, 1] / .034) ** 2)
    return np.minimum(d, smax((wrap - 1) * .034 - .005 * np.abs(np.sin(q[:, 2] / .0165 * math.pi + q[:, 0] * 12)), np.abs(q[:, 2]) - .030, .006))


def paint_belt(c):
    P, z = c.P, c.P[:, 2]
    col = mix(hexc("d3b066"), hexc("a5803f"), step(-.4, .6, fbm(P, (14, 14, 40), 3, 43)))
    m = .785 + .006 * np.sin(around(P) * 2 + 1)
    y = -np.interp(.785, BODY.z, BODY.c[:, 2]) - .040
    front = (np.abs(P[:, 0]) < .085) * (P[:, 1] < y + .012)
    col = mix(col, hexc("7c3a22"), step(.044, .049, np.abs(z - m)) * (1 - front))
    return mix(col, hexc("6a4c22"), .55 * np.clip(c.cave * 1.6, 0, 1))


# ---------------------------------------------------------------- gourds, pouches and a carved charm on the belt
G1, G2 = V(-.285, -.300, .600), V(-.195, -.375, .555)
P1, P2, CH = V(.185, -.372, .600), V(.325, -.285, .625), V(.268, -.345, .540)


def gourd(P, c, k=1.0):
    d = smin(ell(P, c, (.066 * k, .064 * k, .066 * k)), ell(P, c + V(.004, 0, .085 * k), (.034 * k, .034 * k, .036 * k)), .022)
    return smin(d, cap(P, c + V(.004, 0, .11 * k), c + V(-.004, 0, .150 * k), .013, .010), .012)


def pouch(P, c):
    d = ell(P, c, (.054, .050, .058)) - .004 * np.sin(np.arctan2(P[:, 0] - c[0], P[:, 1] - c[1]) * 9) * step(-.01, .05, P[:, 2] - c[2])
    return smin(d, cap(P, c + V(0, 0, .055), c + V(0, 0, .092), .017, .036), .016)


def hung(P):
    d = np.minimum(np.minimum(gourd(P, G1), gourd(P, G2, .95)), np.minimum(pouch(P, P1), pouch(P, P2)))
    q = P - CH
    m = smax(ell(P, CH, (.042, .020, .062)), -smin(ell(P, CH + V(-.017, -.020, .012), (.010, .012, .006)), ell(P, CH + V(.017, -.020, .012), (.010, .012, .006)), .002), .003)
    m = smax(m, -ell(P, CH + V(0, -.022, -.026), (.018, .010, .005)), .003)
    d = np.minimum(smin(m, cap(P, CH + V(0, -.018, .012), CH + V(0, -.022, -.008), .006), .006), d)
    for a in (G1 + V(-.004, 0, .15), G2 + V(-.004, 0, .143), P1 + V(0, 0, .08), P2 + V(0, 0, .08), CH + V(0, 0, .055)):
        d = np.minimum(d, cap(P, a, (a[0] * .97, a[1] * .97, .765), .008))
    for c, z, r in ((G1, .115, .017), (G2, .110, .017), (P1, .062, .021), (P2, .062, .021)):
        d = np.minimum(d, np.hypot(np.hypot(P[:, 0] - c[0], P[:, 1] - c[1]) - r, P[:, 2] - c[2] - z) - .0065)
    return d


def paint_hung(c):
    P = c.P
    n = c.n
    col = flat("7a5a30", n)
    g = np.minimum(gourd(P, G1), gourd(P, G2, .95)) < .003
    gc = mix(hexc("c9913a"), hexc("96652a"), step(-.2, .5, fbm(P, 12, 3, 51)))
    gc = mix(gc, hexc("6b4a20"), .6 * step(.45, .6, noise(P, 34, 52)))
    col = mix(col, gc, g * 1.0)
    p1 = mix(hexc("7f8a3c"), hexc("5c662a"), step(-.3, .5, fbm(P, 14, 3, 53)))
    d, st = patch(P[:, 0], P[:, 2], P1[0] - .012, P1[2] - .01, .017, .016, 15)
    p1 = mix(p1, hexc("97a24e"), step(.002, -.002, d))
    p1 = mix(p1, hexc("2c2c14"), .7 * st)
    col = mix(col, p1, (pouch(P, P1) < .003) * 1.0)
    p2 = mix(hexc("86626a"), hexc("624650"), step(-.3, .5, fbm(P, 14, 3, 54)))
    q = P - P2
    leaf = np.minimum.reduce([np.hypot((q[:, 0] - x) * 1.0, (q[:, 2] - z) * k) - .014 for x, z, k in ((-.014, -.006, 1.6), (.014, -.006, 1.6), (0, .010, .8))])
    p2 = mix(p2, hexc("6f9a34"), step(.002, -.002, leaf))
    col = mix(col, p2, (pouch(P, P2) < .003) * 1.0)
    ch = mix(hexc("9a7440"), hexc("70502a"), step(-.3, .4, np.sin(P[:, 2] * 190 + 3 * noise(P, 20, 55))))
    return mix(col, ch, (ell(P, CH, (.046, .034, .066)) < .002) * 1.0)


# ---------------------------------------------------------------- the frog
def skin(c, seed=0):
    P = c.P
    col = mix(hexc(FROG), hexc(FROG2), step(-.3, .6, fbm(P, 7, 3, 61 + seed)))
    col = mix(col, hexc("a9a65a"), .5 * step(.15, .6, fbm(P, 15, 2, 63 + seed)))
    return mix(col, hexc("565a2c"), .5 * step(.40, .55, noise(P, 26, 65 + seed)))


EYE = V(.158, -.205, 1.650)
ER = .049
FWARTS = [(.09, -.225, 1.62, .012), (-.06, -.262, 1.60, .010), (.0, -.225, 1.645, .011), (-.10, -.215, 1.625, .010), (.215, -.165, 1.56, .014), (-.225, -.150, 1.555, .015),
          (.235, -.10, 1.47, .014), (-.20, -.205, 1.465, .012), (-.245, -.085, 1.49, .013), (.16, -.255, 1.44, .012), (.185, -.225, 1.40, .010), (-.12, -.285, 1.42, .011),
          (.05, -.215, 1.665, .009), (-.17, -.235, 1.405, .009), (.115, -.285, 1.47, .008)]


def mouth_z(x):
    x = np.abs(x)
    return 1.520 + .012 * np.cos(x * 26) + 1.1 * np.maximum(x - .13, 0) ** 2 * 2.2


def head(P):
    Q = sym(P)
    d = ell(Q, (0, -.05, 1.505), (.274, .210, .178))
    d = smin(d, ell(Q, (0, -.155, 1.545), (.205, .140, .085)), .05)                      # the broad snout
    d = smin(d, ell(Q, (0, -.120, 1.415), (.230, .175, .108)), .05)                      # the full throat
    d = smin(d, ell(Q, (.155, -.150, 1.640), (.076, .078, .072)), .03)                   # the eyes' domes
    d = smin(d, ell(Q, (.036, -.262, 1.598), (.020, .018, .013)), .012)
    d = smax(d, -ell(Q, (.036, -.280, 1.603), (.009, .010, .0065)), .004)                # nostrils
    lip = P[:, 2] - mouth_z(P[:, 0])
    f = step(-.06, -.12, P[:, 1]) * step(.272, .245, Q[:, 0])
    d = d - f * (.009 * np.exp(-((lip - .017) / .013) ** 2) + .008 * np.exp(-((lip + .017) / .014) ** 2)) + f * .013 * np.exp(-(lip / .0055) ** 2)
    d = smin(d, warts(P, FWARTS), .012)
    d = d - .0025 * noise(P, 22, 67)
    d = smax(d, -ell(Q, EYE + V(0, -.016, 0), (.050, .04, .040)), .012)
    lid = np.sqrt(((Q - EYE) ** 2).sum(1)) - (ER + .009)
    up = smax(lid, -(Q[:, 2] - EYE[2] - .030 + 3 * (Q[:, 0] - EYE[0]) ** 2), .005)
    dn = smax(lid + .001, Q[:, 2] - EYE[2] + .028 - 4 * (Q[:, 0] - EYE[0]) ** 2, .005)
    return smin(smin(d, up, .008), dn, .010)


def paint_head(c):
    P, Q = c.P, sym(c.P)
    col = skin(c)
    low = P[:, 2] - mouth_z(P[:, 0])
    col = mix(col, hexc(PALE), .85 * step(.004, -.06, low) * step(.0, -.12, P[:, 1]))
    col = mix(col, hexc("b98f5a"), .5 * step(.026, .010, np.abs(low)) * step(-.10, -.16, P[:, 1]))
    col = mix(col, hexc("4c3a20"), .85 * step(.007, .0025, np.abs(low)) * step(-.06, -.10, P[:, 1]) * step(.268, .248, Q[:, 0]))
    col = mix(col, hexc("c8bd80"), .6 * step(.006, -.003, warts(P, FWARTS)))
    near = lambda p, r: np.exp(-((Q - V(*p)) ** 2).sum(1) / (r * r))
    col = mix(col, hexc("3a331c"), .85 * near((.036, -.276, 1.603), .010))
    lid = np.abs(np.sqrt(((Q - EYE) ** 2).sum(1)) - ER - .006) < .008
    return mix(col, hexc("b08a48"), .55 * lid * (Q[:, 2] > EYE[2]))


def eyes(P):
    return np.sqrt(((sym(P) - EYE) ** 2).sum(1)) - ER


def paint_eyes(c):
    s = np.where(c.P[:, 0] >= 0, 1.0, -1.0)
    q = c.P - np.stack([EYE[0] * s, 0 * s + EYE[1], 0 * s + EYE[2]], 1)
    f = np.stack([.16 * s, 0 * s - 1, 0 * s - .02], 1)
    f /= np.linalg.norm(f, axis=1, keepdims=True)
    o = q - (q * f).sum(1)[:, None] * f
    r = np.sqrt((o ** 2).sum(1))
    ang = np.arctan2(o[:, 2], o[:, 0])
    col = mix(hexc("f2b531"), hexc("c97a14"), step(.018, .036, r + .003 * np.sin(ang * 17)))
    col = mix(col, hexc("ffe07a"), .6 * step(.024, .014, r))
    col = mix(col, hexc("5a3a10"), step(.034, .040, r))
    col = mix(col, hexc("140e06"), step(1.06, .94, np.sqrt((o[:, 0] / .021) ** 2 + (o[:, 2] / .0125) ** 2)))
    g = step(.0085, .006, np.sqrt(((q - (f * ER + V(-.013, 0, .013))) ** 2).sum(1)))
    c.bare = np.maximum(g, .35)
    return mix(col, hexc("fffbe8"), g)


RIM = curve([(math.sin(t) * .292, -.105 + .02 * math.cos(t), 1.500 + math.cos(t) * .250, .021) for t in np.linspace(math.pi, -math.pi, 25)], 3)


def hood(P):
    e = ell(P, (0, .0, 1.50), (.316, .262, .272)) - .006 * np.sin(np.arctan2(P[:, 0], P[:, 2] - 1.5) * 11 + P[:, 1] * 12)
    d = smax(np.abs(e) - .014, -(P[:, 1] + .105), .010)
    d = smax(d, 1.255 - P[:, 2], .02)
    q = (P - V(*PAD)) @ TILT                                    # nothing of it above the lily pad
    d = smax(d, q[:, 2] - pad_h(np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 0], -q[:, 1])), .008)
    return smin(d, tube(P, RIM) - .003 * noise(P, 20, 71), .010)


def paint_hood(c):
    P = c.P
    col = mix(hexc("cc6224"), hexc("a5431c"), step(-.4, .6, fbm(P, 8, 3, 73)))
    col = mix(col, hexc("e58a40"), .5 * step(.030, .018, np.abs(tube(P, RIM) + .003)) * step(-.09, -.12, P[:, 1]))
    inner = ell(P, (0, .0, 1.50), (.316, .262, .272)) < -.004
    return mix(col, hexc("4c1c0e"), inner * (P[:, 1] > -.10) * 1.0)


# ---------------------------------------------------------------- the lily pad
PAD, TILT = (0, .075, 1.725), turn(-50, 3, 0)


def pad_r(a):
    r = .478 + .014 * np.sin(3 * a + .5) + .010 * np.sin(7 * a + 1.0)
    r = r - .20 * step(.17, .0, np.abs(a - .33))                                      # the pad's own cleft, toward its front
    return r - .07 * step(.07, .0, np.abs(a + 1.75)) - .05 * step(.06, .0, np.abs(a - 2.3))


VEINS = 13


def vein(a):
    x = (a - .33) / (2 * math.pi) * VEINS + .5
    return np.abs(x - np.floor(x) - .5) / VEINS * 2 * math.pi


def pad_h(rho, a):
    k = step(.12, .47, rho)
    h = .030 - .22 * rho ** 2 + k * (.030 * np.sin(3 * a + 1.2) + .014 * np.sin(5 * a))
    return h + .05 * step(.40, .49, rho) * (.6 + .4 * np.sin(2 * a))            # its rim turned up


def pad(P):
    q = (P - V(*PAD)) @ TILT
    rho, a = np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 0], -q[:, 1])
    v = np.exp(-(vein(a) * rho / .008) ** 2) * step(.02, .08, rho) * step(.47, .36, rho)
    d = disc(P, PAD, TILT, pad_r, pad_h, .0125)
    return d - .007 * v * (q[:, 2] < pad_h(rho, a)) + .003 * v * (q[:, 2] > pad_h(rho, a)) - .002 * noise(P, 18, 81)


def paint_pad(c):
    q = (c.P - V(*PAD)) @ TILT
    rho, a = np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 0], -q[:, 1])
    top = q[:, 2] > pad_h(rho, a)
    col = mix(hexc("7f9c34"), hexc("4f7428"), step(-.35, .6, fbm(c.P, 7, 3, 83)))
    col = mix(col, hexc("9db748"), .55 * step(.25, .46, rho))
    under = mix(hexc("8a9a3c"), hexc("61752e"), step(-.35, .6, fbm(c.P, 7, 3, 84)))
    under = mix(under, hexc("a09a3e"), .4 * step(.2, .45, rho) * step(-.2, .5, fbm(c.P, 5, 2, 85)))
    col = np.where(top[:, None], col, under)
    side = np.abs(np.mod(rho * 26 - vein(a) * rho * 40, 1.0) - .5) * step(.02, .05, vein(a) * rho)       # the small veins between
    v = step(.012, .004, vein(a) * rho) * step(.02, .07, rho)
    col = mix(col, hexc("b9d466"), .75 * v)
    col = mix(col, hexc("a8c858"), .30 * step(.40, .48, side))
    col = mix(col, hexc("c2cf62"), .7 * step(.018, .006, pad_r(a) - rho))
    under_hood = (ell(c.P, (0, .0, 1.50), (.316, .262, .272)) < .004) * ~top
    col = mix(col, hexc("4c1c0e"), under_hood * 1.0)
    return mix(col, hexc("9a6a2c"), .55 * step(.35, .6, noise(c.P, 13, 86)) * step(.10, .02, pad_r(a) - rho))


# ---------------------------------------------------------------- arms, webbed hands, legs and boots
PALM = unit(V(0, 0, -1) - FORE * float(V(0, 0, -1) @ FORE))
LIMB = curve([tuple(J.shoulder) + (.118,), tuple(J.shoulder * .5 + J.elbow * .5) + (.108,), tuple(J.elbow) + (.096,), tuple(J.elbow * .45 + J.wrist * .55) + (.094,), tuple(J.wrist - FORE * .02) + (.070,)], 5)
AW = [(.50, -.060, 1.00, .013), (.58, -.055, .93, .015), (.64, .03, .945, .012), (.67, -.05, .86, .011), (.60, .06, .955, .013), (.73, .02, .855, .010), (.55, -.01, 1.025, .012), (.70, -.03, .885, .009)]


def hands(P):
    Q = sym(P)
    d = tube(Q, LIMB)
    d = smin(d, hand(Q, J.wrist, FORE, PALM, V(0, -1, 0), .350, 1.15, digits=3, tips=.088, web=1), .03)
    d = smin(d, warts(Q, AW), .012)
    return smax(d, .34 - Q[:, 0], .01)


def paint_hands(c):
    Q = sym(c.P)
    u = dot(Q - J.wrist, FORE)
    col = skin(c, 9)
    col = mix(col, hexc(PALE), .6 * step(.2, .8, c.N @ PALM) * step(-.05, .05, u))
    col = mix(col, hexc("c98a52"), .8 * step(.275, .32, u))
    web = step(.15, .20, u) * step(.29, .25, u) * step(.75, .95, np.abs(c.D @ PALM))
    col = mix(col, hexc("c07e4a"), .35 * web)
    return mix(col, hexc("bdb274"), .6 * step(.006, -.003, warts(Q, AW)))


def boots(P):
    Q = sym(P)
    a, k = J.ankle, J.knee
    z = Q[:, 2]
    ang = np.arctan2(Q[:, 0] - a[0], -(Q[:, 1] - .02))
    top = .345 + .020 * np.cos(ang * 2) - .055 * step(.35, .0, np.abs(np.abs(ang) - .5))
    shaft = tube(Q, curve([(a[0], .025, .06, .100), (a[0], .025, .16, .098), (a[0], .02, .26, .110), (a[0], .015, .35, .128)], 5))
    shaft = shaft - .007 * np.sin(z * 65 + 3 * noise(Q, 8, 2)) * step(.10, .15, z) * step(.30, .24, z)
    shaft = smax(shaft, z - top, .010)
    shaft = smax(shaft, -np.maximum(np.hypot(Q[:, 0] - a[0], Q[:, 1] - .017) - .108, .29 - z), .006)
    foot = smin(ell(Q, (.240, -.110, .068), (.102, .165, .068)), ell(Q, (a[0], .03, .065), (.096, .096, .070)), .05)
    d = smin(shaft, foot, .04)
    strap = smax(np.abs(smin(ell(Q, (.240, -.110, .068), (.102, .165, .068)), ell(Q, (a[0], .03, .10), (.100, .100, .09)), .05)) - .012,
                 np.abs((Q[:, 1] + .055) * .8 + (z - .12) * .6) - .026, .006)
    d = smin(d, strap, .004)
    d = smin(d, smax(ell(Q, (.236, -.068, .02), (.110, .220, .09)), np.abs(z - .015) - .015, .008), .006)
    leg = tube(Q, curve([(.175, 0, .62, .150), (k[0], k[1], .46, .125), (a[0], .01, .30, .092)], 5))
    leg = smin(leg, warts(Q, ((.24, -.145, .47, .016), (.17, -.150, .42, .013), (.285, -.085, .44, .014))), .012)
    return smax(smin(d, leg, .006), -z, .004)


def paint_boots(c):
    P, z, Q = c.P, c.P[:, 2], sym(c.P)
    col = mix(hexc("6f4c31"), hexc("4d331f"), step(-.5, .6, fbm(P, 9, 3, 4)))
    col = mix(col, hexc("8d6846"), .4 * step(.06, .10, z) * step(.13, .10, z) * step(-.16, -.22, P[:, 1]))
    col = mix(col, hexc("2b1c11"), step(.034, .028, z))
    r = np.hypot(Q[:, 0] - J.ankle[0], Q[:, 1] - .017)
    leg = np.maximum(step(.355, .372, z), (r < .106) * (z > .285))
    return mix(col, mix(skin(c, 5), hexc("5c6230"), .35), leg)


HEAD, HIPS = on("Head"), on("Hips")
PARTS = [
    Part("poncho", poncho, ((-.64, -.48, .72), (.64, .38, 1.34)), .0075, 2900, paint_reed, w_cloth, 1.15, rough_edge=.7),
    Part("collar", collar, ((-.52, -.42, .98), (.52, .36, 1.36)), .007, 1300, paint_collar, w_cloth, 1.1),
    Part("skirt", skirt, ((-.45, -.42, .36), (.45, .39, .86)), .008, 1300, paint_skirt, w_cloth, .9),
    Part("point", point, ((-.43, -.47, .42), (.43, .42, .86)), .0065, 800, paint_point, w_cloth, 1.1),
    Part("belt", belt, ((-.46, -.50, .63), (.46, .36, .90)), .0055, 1500, paint_belt, HIPS, 1.2),
    Part("hung", hung, ((-.38, -.46, .46), (.40, -.21, .79)), .0045, 1500, paint_hung, HIPS, 1.3),
    Part("head", head, ((-.31, -.35, 1.27), (.31, .20, 1.75)), .0055, 2600, paint_head, HEAD, 1.75, ao=.5, shade=.85),
    Part("eyes", eyes, ((-.23, -.27, 1.58), (.23, -.14, 1.72)), .0045, 420, paint_eyes, HEAD, 3.4, ao=.25),
    Part("hood", hood, ((-.35, -.16, 1.22), (.35, .29, 1.80)), .007, 1100, paint_hood, HEAD, .95),
    Part("pad", pad, ((-.55, -.40, 1.15), (.55, .52, 2.26)), .007, 2200, paint_pad, HEAD, 1.1, ao=.6),
    Part("hands", hands, ((-1.15, -.25, .42), (1.15, .22, 1.26)), .0055, 2700, paint_hands, lambda P: J.arm(P, 9, -9, -8)[0], 1.3, ao=.8),
    Part("boots", boots, ((-.38, -.32, -.01), (.38, .19, .78)), .0065, 1700, paint_boots, J.leg, .95),
]
Body("greenskins_druid", J, PARTS).build(args())
