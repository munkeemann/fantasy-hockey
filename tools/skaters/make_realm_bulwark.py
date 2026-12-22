"""The Realm's Bulwark (#469, the owner: "redo the bulwark model too. Get rid of his armor and just make him a big fat
mage"), modelled in code after the owner's pick, docs/concept/bulwark_realm.jpg: a hugely fat old wizard, a white beard, a
blue robe with gold stars at the hem and cuffs, a tall bent hat. How and the flags: body_kit.py.

    blender -b --factory-startup --python tools/skaters/make_realm_bulwark.py -- [--preview <dir>] [--draft]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from body_kit import *

J = Joints(hips=(0, 0, .90), spine2=(0, 0, 1.02), spine1=(0, 0, 1.15), spine=(0, 0, 1.29), neck=(0, -.01, 1.50),
           head=(0, -.02, 1.58), top=(0, -.02, 1.90), shoulder=(.32, .02, 1.43), elbow=(.58, .035, 1.227),
           wrist=(.882, .015, .99), thigh=(.17, 0, .82), knee=(.20, -.03, .47), ankle=(.21, .02, .15), toe=(.225, -.10, .07),
           face_y=-.19)
BLUE, DEEP, NAVY, GOLD = "2f62c4", "2447a8", "1c3285", "e0a63a"
HEM, BAND = .20, .40            # the hem, and the top of its starred band
ARM = unit(J.wrist - J.shoulder)
FORE = unit(J.wrist - J.elbow)
CUFF = J.wrist - FORE * .015      # where the sleeve ends

# ---------------------------------------------------------------- the robe
BODY = Lathe([(HEM, .450, .405, .365), (.30, .430, .385, .345), (.40, .420, .385, .330), (.50, .450, .440, .330), (.62, .500, .525, .340),
              (.76, .525, .570, .350), (.90, .505, .540, .345), (1.02, .445, .450, .325), (1.13, .378, .345, .305), (1.26, .375, .325, .305), (1.38, .335, .285, .275), (1.47, .25, .215, .22),
              (1.55, .15, .15, .16), (1.60, .12, .13, .13)], p=2.15)
SLEEVE = curve([(.17, .02, 1.40, .185), (.32, .02, 1.40, .172), (.45, .03, 1.32, .150), (.58, .035, 1.215, .148), (.74, .025, 1.10, .150),
                tuple(CUFF) + (.158,)], 5)


def cuff_t(Q):
    """How far a point is short of the sleeve's end, along the forearm."""
    return dot(CUFF - Q, FORE)


def hang(P):
    """The skirt's folds: under the belly, dying out at the hem."""
    q, a = BODY.polar(P)
    low = step(.55, .34, P[:, 2]) * (1 - .75 * step(.40, .24, P[:, 2]))      # (shallow at the hem: a straight edge)
    return .015 * low * folds(a, 11, 1.4, .7) + .005 * low * folds(a, 23, 1.2, 2.0)


def robe(P):
    Q = sym(P)
    q, a = BODY.polar(P)
    z = P[:, 2]
    fold = hang(P)
    d = smax(smax(BODY.side(P) - fold, z - 1.60, .03), HEM - z, .008)
    # cloth pulled over the belly from the sash: short creases that die out down it
    d = d - .007 * step(.86, 1.04, z) * step(1.12, 1.05, z) * np.sin(a * 26 + 2 * np.sin(a * 5))
    d = d - .006 * step(1.20, 1.26, z) * step(1.40, 1.27, z) * np.sin(a * 21 + 1.5 * np.sin(a * 4))
    s, t = tube(Q, SLEEVE, want_t=True)
    k = cuff_t(Q)
    wr = np.sin(k * 42 + 3.2 * noise(Q, 6, 1) + 6 * Q[:, 1] + 4 * Q[:, 2]) * step(.58, .40, k) * step(.17, .24, k)
    s = s - .0085 * wr * (.6 + .4 * noise(Q, 5, 7))
    s = smax(s, -k, .012)                                                   # cut off at the cuff ...
    s = smax(s, -np.maximum(tube(Q, SLEEVE * V(1, 1, 1, 1) - V(0, 0, 0, .022)), k - .10), .008)      # ... and hollow
    d = smin(d, s, .07)
    # the cuff's cord and the hem's
    r = np.sqrt(np.maximum(((Q - CUFF) ** 2).sum(1) - k * k, 0))
    d = smin(d, np.hypot(k - .125, r - np.interp(k, (0, .2), (.158, .151))) - .010, .006)
    d = smin(d, np.where(np.abs(z - BAND) < .05, np.hypot(z - BAND, BODY.side(P) - fold) - .011, 1), .006)
    # hollow under the hem
    return smax(d, -smax(BODY.side(P) - fold + .032, z - .34, .03), .010)


def stars(u, v, n, r):
    """n stars round u in 0..1, at heights v: -> the distance to the nearest's outline (metres), its middle."""
    return u, v


def paint_robe(c):
    P, Q, z = c.P, sym(c.P), c.P[:, 2]
    q, a = BODY.polar(P)
    k = cuff_t(Q)
    arm = step(.02, .06, tube(Q, SLEEVE) * -1 + .06) * (Q[:, 0] > .45)
    col = mix(hexc(BLUE), hexc("3a74d6"), step(-.3, .9, fbm(P, (5, 5, 3), 3, 2)))
    col = mix(col, hexc(DEEP), .55 * step(.75, .42, z) * (1 - arm))
    # the starred band at the hem
    band = step(BAND + .004, BAND - .004, z) * (1 - arm)
    col = mix(col, hexc(NAVY), band)
    n, w = 16, 2 * math.pi / 16
    u = (np.mod(a + w / 2, w) - w / 2) * .43
    s = star(u, z - .30, .058)
    gold = mix(hexc(GOLD), hexc("f6cf6a"), step(-.03, .03, z - .30 + .6 * u))
    col = mix(col, hexc("142566"), step(.012, .002, s) * band * .6)
    col = mix(col, gold, step(.002, -.002, s) * band)
    # ... and round each cuff
    cuff = arm * step(.129, .121, k)
    col = mix(col, hexc(NAVY), cuff)
    e1 = unit(np.cross(FORE, V(0, 1, 0)))
    e2 = np.cross(FORE, e1)
    b = np.arctan2(dot(Q - CUFF, e1), dot(Q - CUFF, e2))
    w = 2 * math.pi / 7
    u = (np.mod(b + w / 2, w) - w / 2) * .158
    s = star(u, k - .063, .048)
    gold2 = mix(hexc(GOLD), hexc("f6cf6a"), step(-.03, .03, u))
    col = mix(col, gold2, step(.002, -.002, s) * cuff)
    cord = np.maximum(step(.013, .009, np.abs(z - BAND)) * (1 - arm), arm * step(.013, .009, np.abs(k - .125)))
    col = mix(col, hexc("e8b448"), cord)
    # the sleeves' and the hem's insides
    ins = np.maximum(step(.004, .010, -tube(Q, SLEEVE) - .010) * (k < .11) * arm, (BODY.side(P) < -.022) * (z < .38) * 1.0)
    return mix(col, hexc("16255e"), ins)


def w_robe(P):
    z = P[:, 2]
    body = blend(J.torso(P, .11), J.skirt(P, .86, .54, .94, .5), step(1.0, .86, z))
    w, on_ = J.arm(P, .30, -.09, .10)
    return blend(body, w, on_)


# ---------------------------------------------------------------- the sash, and its end hanging down the belly
def sash(P):
    z = P[:, 2]
    q, a = BODY.polar(P)
    mid = 1.135 + .012 * np.sin(a + .4)
    ridges = np.sin((z - mid) * 95 + 1.4 * np.sin(a * 2 + 1) + 2 * noise(P, (6, 6, 3), 4))
    return smax(BODY.side(P) - .024 - .0065 * ridges, np.abs(z - mid) - .082, .022)


TAIL_X = .115              # on the blade's side: on the other it hides the hands and the shaft


def tail(P):
    z = P[:, 2]
    x = P[:, 0] - TAIL_X - .05 * step(1.0, .2, z)
    d = np.abs(BODY.side(P) - .026 - .010 * np.sin(x * 55 + z * 5) * step(1.1, .6, z) - .012 * step(.45, .2, z)) - .009
    w = .072 + .030 * step(1.1, .3, z)
    return smax(smax(smax(d, np.abs(x) - w, .012), z - 1.12, .01), .235 - .05 * x - z, .01) + (P[:, 1] > 0) * .5


def paint_sash(c):
    col = mix(hexc("27409f"), hexc("3455bd"), step(-.4, .8, fbm(c.P, (6, 6, 14), 3, 6)))
    return col


def paint_tail(c):
    x = c.P[:, 0] - TAIL_X - .05 * step(1.0, .2, c.P[:, 2])
    w = .072 + .030 * step(1.1, .3, c.P[:, 2])
    col = paint_sash(c)
    return mix(col, hexc("5a7fe0"), .55 * step(.012, .009, np.abs(np.abs(x) - w + .020)))


# ---------------------------------------------------------------- the hat
HAT = curve([(0, .005, 1.84, .178), (0, .015, 1.93, .148), (.012, .03, 2.02, .112), (.045, .04, 2.10, .080), (.110, .035, 2.150, .058),
             (.180, .02, 2.160, .042), (.235, .0, 2.110, .025), (.262, -.01, 2.035, .004)], 6)
TILT = turn(-11, 7, 0)
BRIM = (0, .0, 1.870)


def brim_h(rho, a):
    return .012 - .40 * rho ** 2 + rho * .11 * np.cos(2 * a + .5) * step(.1, .34, rho) + .018 * np.sin(3 * a + 1) * step(.15, .34, rho)


def slope(P):
    """Height along the hat, from the plane of its tilted brim."""
    return P[:, 2] + .12 * P[:, 0] + .19 * P[:, 1]


def hat(P):
    d, t = tube(P, HAT, want_t=True)
    for at, deep in ((.40, .016), (.53, .013), (.70, .009)):          # three soft creases where it bends
        d = d + deep * np.exp(-((t - at - .03 * noise(P, 6, 2)) / .030) ** 2)
    d = d - .008 * noise(P, (8, 8, 11), 8) * step(.9, .6, t)
    d = smax(d, 1.845 - slope(P), .01)
    # its band
    q = np.abs(slope(P) - 1.900) - .022
    d = smin(d, smax(d - .009, q, .008), .003)
    b = disc(P, BRIM, TILT, lambda a: .345 + .015 * np.sin(2 * a + 1) + .008 * np.sin(5 * a), brim_h, .0115)
    return smin(d, b, .03)


def paint_hat(c):
    P = c.P
    col = mix(hexc(BLUE), hexc("3b76da"), step(-.3, .9, fbm(P, 7, 3, 12)))
    band = step(.025, .020, np.abs(slope(P) - 1.900)) * (np.hypot(P[:, 0], P[:, 1]) < .185)
    col = mix(col, hexc(NAVY), band * .9)
    q = (P - V(*BRIM)) @ TILT
    rho, a = np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 0], -q[:, 1])
    rim = .345 + .015 * np.sin(2 * a + 1) + .008 * np.sin(5 * a) - rho
    onb = (rho > .19) * (P[:, 2] < 1.97)
    col = mix(col, hexc("24439f"), .8 * onb * step(.022, .018, rim))
    under = onb * step(.1, -.3, c.D[:, 2])
    return mix(col, hexc("1d3790"), .75 * under)


# ---------------------------------------------------------------- the face
EYE = V(.068, -.158, 1.765)
ER = .032


def face(P):
    Q = sym(P)
    d = ell(Q, (0, 0, 1.72), (.170, .168, .195))
    d = smin(d, ell(Q, (.095, -.128, 1.708), (.062, .052, .052)), .03)                      # cheeks
    d = smin(d, ell(Q, (0, -.150, 1.80), (.13, .035, .030)), .035)                          # the brow
    d = smin(d, ell(Q, (0, -.17, 1.735), (.026, .04, .05)), .02)                            # the nose's bridge
    d = smin(d, ell(Q, (0, -.208, 1.706), (.052, .048, .043)), .012)                        # a round red nose
    d = smin(d, ell(Q, (.040, -.185, 1.698), (.022, .026, .022)), .012)
    d = smin(d, ell(Q, (.0, -.150, 1.632), (.055, .035, .022)), .015)                       # the lower lip
    ear = smin(ell(Q, (.182, .0, 1.735), (.026, .034, .052)), ell(Q, (.178, -.005, 1.70), (.018, .022, .024)), .01)
    ear = smax(ear, -ell(Q, (.200, -.022, 1.74), (.012, .018, .032)), .008)
    d = smin(d, ear, .012)
    d = smax(d, -ell(Q, EYE + V(0, -.012, 0), (.040, .03, .032)), .014)                     # the sockets
    lid = np.sqrt(((Q - EYE) ** 2).sum(1)) - (ER + .0065)
    up = smax(lid, -(Q[:, 2] - EYE[2] - .019 + 6 * (Q[:, 0] - EYE[0] - .006) ** 2), .004)
    dn = smax(lid + .001, Q[:, 2] - EYE[2] + .018 - .18 * (Q[:, 0] - EYE[0]) - 5 * (Q[:, 0] - EYE[0]) ** 2, .004)
    return smin(smin(d, up, .006), dn, .008)


def paint_face(c):
    Q = sym(c.P)
    col = mix(hexc("f8cdaa"), hexc("eeb592"), step(-.4, .8, fbm(c.P, 11, 3, 1)))
    near = lambda p, r: np.exp(-((Q - V(*p)) ** 2).sum(1) / (r * r))
    col = mix(col, hexc("ee7f6c"), .9 * near((.105, -.17, 1.708), .050))
    col = mix(col, hexc("e8705f"), .9 * near((0, -.245, 1.700), .056))
    col = mix(col, hexc("d8705c"), .5 * near((.2, 0, 1.75), .035))
    col = mix(col, hexc("b5504a"), .85 * near((0, -.185, 1.632), .032))
    col = mix(col, hexc("d08c6c"), .3 * near(EYE + V(0, -.02, -.028), .022))
    col = mix(col, hexc("9c5a48"), .5 * near((.018, -.235, 1.672), .011))
    col = mix(col, hexc("fbdcc0"), .5 * near((.012, -.258, 1.722), .014))
    under = step(1.66, 1.63, c.P[:, 2]) * step(-.12, -.09, c.P[:, 1])       # his jaw in the beard's white: it shows as he turns
    return mix(col, hexc("f1eee8"), under)


def eyes(P):
    return np.sqrt(((sym(P) - EYE) ** 2).sum(1)) - ER


def eye_paint(c, iris, pupil, look, r_iris=.0155, r_pupil=.0085, white="f3efe6", slit=None):
    """An eye looking along `look` (from its own middle, the left one's), with a glint."""
    s = np.where(c.P[:, 0] >= 0, 1.0, -1.0)[:, None]
    q = c.P - EYE * np.concatenate([s, 0 * s + 1, 0 * s + 1], 1)
    f = unit(look)
    off = q - (q @ f)[:, None] * f
    r = np.sqrt((off ** 2).sum(1)) + (q @ f < 0) * 1.0
    col = mix(hexc(white), hexc("c9b9ae"), step(.003, .016, q[:, 2]))
    col = mix(col, hexc(iris), step(r_iris + .001, r_iris - .001, r))
    col = mix(col, hexc(pupil), step(r_iris - .0025, r_iris, r) * (r < r_iris + .002) * .7)
    col = mix(col, hexc(pupil), step(r_pupil + .001, r_pupil - .001, r))
    g = np.sqrt(((q - (f * ER + V(-.006, 0, .007))) ** 2).sum(1))
    glint = step(.0055, .0038, g)
    c.bare = np.maximum(glint, .25)
    return mix(col, hexc("ffffff"), glint)


BROW = curve([(.030, -.194, 1.826, .009), (.064, -.188, 1.856, .018), (.107, -.166, 1.858, .017), (.150, -.130, 1.828, .005)], 5)


def brows(P):
    Q = sym(P)
    d, t = tube(Q, BROW, want_t=True)
    return d - .0025 * np.sin(t * 24 - Q[:, 2] * 170)


# ---------------------------------------------------------------- the beard
LOCKS = [curve(p, 5) for p in (                  # big soft locks, each to its own tip, the middle one longest
    [(0, -.15, 1.60, .08), (.0, -.245, 1.50, .105), (-.010, -.280, 1.37, .082), (.004, -.285, 1.26, .042), (.022, -.275, 1.165, .003)],
    [(.07, -.14, 1.60, .08), (.105, -.225, 1.50, .092), (.112, -.252, 1.39, .066), (.090, -.262, 1.305, .032), (.062, -.266, 1.235, .003)],
    [(-.07, -.14, 1.60, .08), (-.105, -.225, 1.50, .092), (-.112, -.252, 1.39, .066), (-.098, -.260, 1.30, .032), (-.070, -.264, 1.225, .003)],
    [(.13, -.08, 1.64, .06), (.190, -.155, 1.53, .078), (.206, -.178, 1.44, .052), (.196, -.185, 1.375, .026), (.176, -.195, 1.32, .003)],
    [(-.13, -.08, 1.64, .06), (-.190, -.155, 1.53, .078), (-.206, -.178, 1.44, .052), (-.200, -.185, 1.37, .026), (-.184, -.192, 1.31, .003)],
    [(.16, -.03, 1.72, .036), (.225, -.075, 1.61, .058), (.256, -.090, 1.53, .038), (.285, -.082, 1.48, .018), (.322, -.066, 1.46, .003)],
    [(-.16, -.03, 1.72, .036), (-.225, -.075, 1.61, .058), (-.256, -.090, 1.53, .038), (-.288, -.080, 1.475, .018), (-.326, -.062, 1.45, .003)])]


JAW = [curve(p, 5) for p in (
    [(.150, .030, 1.68, .05), (.178, .010, 1.58, .056), (.180, -.020, 1.49, .038), (.196, -.035, 1.42, .003)],
    [(.07, .02, 1.60, .06), (.088, .000, 1.53, .060), (.092, -.040, 1.45, .040), (.100, -.075, 1.385, .003)])]


def strands(P, k=1.0):
    a = np.arctan2(P[:, 0], -(P[:, 1] - .10)) + .10 * noise(P, 6, 3)
    a = a + .20 * np.sin(P[:, 2] * 15 + 3 * a)                 # wavy, not combed straight
    return k * (.0045 * np.sin(a * 19 + 3 * noise(P, (5, 5, 6), 5)) + .0012 * np.sin(a * 53 + 4 * noise(P, (6, 6, 8), 6)))


def beard(P):
    d = many(.014, *[tube(P, l) for l in LOCKS])
    # under the jaw and back to the ears: it shows as he turns his head
    d = many(.02, d, ell(P, (0, -.02, 1.612), (.186, .155, .105)), *[tube(sym(P), l) for l in JAW])
    d = d - strands(P)
    return smax(d, -ell(P, (0, -.20, 1.638), (.042, .06, .018)), .015)            # the mouth


MOUST = curve([(.008, -.222, 1.668, .022), (.045, -.230, 1.662, .039), (.095, -.212, 1.640, .036), (.145, -.182, 1.642, .021), (.182, -.152, 1.676, .003)], 6)


def moustache(P):
    Q = sym(P)
    d, t = tube(Q, MOUST, want_t=True)
    return d - .0020 * np.sin(Q[:, 2] * 210 + t * 7)


HAIR = [curve(p, 5) for p in (
    [(.11, .10, 1.80, .06), (.150, .115, 1.68, .065), (.165, .12, 1.58, .04), (.205, .12, 1.50, .005)],
    [(.16, .03, 1.80, .03), (.192, .05, 1.69, .045), (.212, .06, 1.61, .03), (.262, .055, 1.565, .004)],
    [(.165, -.005, 1.79, .030), (.205, -.012, 1.69, .042), (.226, -.004, 1.60, .032), (.262, .004, 1.52, .004)],     # over the ear, to the beard
    [(.05, .14, 1.80, .06), (.060, .165, 1.68, .072), (.065, .185, 1.57, .045), (.075, .215, 1.475, .005)])]


def hair(P):
    Q = P.copy()
    Q[:, 0] = np.abs(Q[:, 0])
    d = many(.03, ell(Q, (0, .05, 1.74), (.175, .150, .13)), *[tube(Q, l) for l in HAIR])
    d = d - strands(P * V(1, -1, 1))
    return smax(d, -(P[:, 1] + .050), .02)


def paint_white(c):
    P = c.P
    a = np.arctan2(P[:, 0], -(P[:, 1] - .10))
    v = .5 + .5 * np.sin(a * 34 + 5 * noise(P, (5, 5, 6), 5))
    col = mix(hexc("f1eee8"), hexc("fffdf7"), v)
    return mix(col, hexc("cdd1dd"), .4 * np.clip(c.cave * 1.3, 0, 1))


# ---------------------------------------------------------------- hands, legs and boots
PALM = unit(V(0, 0, -1) - FORE * float(V(0, 0, -1) @ FORE))
THUMB = V(0, -1, 0)


def hands(P):
    d = hand(sym(P), J.wrist, FORE, PALM, THUMB, .320, 1.36, stub=.80)
    return d


def paint_hands(c):
    Q = sym(c.P)
    u = dot(Q - J.wrist, FORE)
    col = mix(hexc("f3c4a0"), hexc("e4aa88"), step(-.4, .8, fbm(c.P, 13, 3, 1)))
    col = mix(col, hexc("dc8468"), .5 * step(.15, .24, u))
    kn = np.exp(-((u - .115) / .012) ** 2) * step(0, .6, -(c.N @ PALM))
    return mix(col, hexc("cf7c62"), .45 * kn)


def boots(P):
    Q = sym(P)
    a, k = J.ankle, J.knee
    shaft = tube(Q, curve([(a[0], .025, .06, .100), (a[0], .025, .16, .103), (a[0], .02, .25, .116), (a[0] - .005, .01, .300, .130)], 5))
    shaft = shaft - .006 * np.sin(Q[:, 2] * 75 + 3 * noise(Q, 8, 2)) * step(.10, .15, Q[:, 2]) * step(.30, .25, Q[:, 2])
    shaft = smax(shaft, Q[:, 2] - .310, .012)
    foot = smin(ell(Q, (.228, -.105, .066), (.100, .158, .066)), ell(Q, (a[0], .03, .06), (.096, .095, .068)), .05)
    d = smin(shaft, foot, .04)
    sole = smax(ell(Q, (.224, -.065, .02), (.108, .212, .09)), np.abs(Q[:, 2] - .014) - .014, .008)
    d = smin(d, sole, .006)
    leg = tube(Q, curve([(k[0], k[1], .46, .130), (a[0], .0, .38, .128), (a[0], .01, .28, .112)], 5))
    return smax(smin(d, leg, .008), -Q[:, 2], .004)


def paint_boots(c):
    P, z = c.P, c.P[:, 2]
    col = mix(hexc("7a4a28"), hexc("5e361d"), step(-.5, .7, fbm(P, 9, 3, 4)))
    col = mix(col, hexc("97643a"), .4 * step(.05, .10, z) * step(.13, .09, z) * step(-.15, -.22, P[:, 1]))
    col = mix(col, hexc("3a2216"), step(.032, .026, z))
    return mix(col, hexc(DEEP), step(.306, .316, z))


HEAD = on("Head")
PARTS = [
    Part("robe", robe, ((-.98, -.62, .17), (.98, .44, 1.62)), .0085, 4600, paint_robe, w_robe, 1.0),
    Part("sash", sash, ((-.45, -.46, 1.02), (.45, .40, 1.25)), .007, 900, paint_sash, lambda P: J.torso(P, .11), 1.0),
    Part("tail", tail, ((-.03, -.65, .20), (.30, -.10, 1.15)), .006, 520, paint_tail, w_robe, 1.0),
    Part("hat", hat, ((-.40, -.40, 1.70), (.40, .40, 2.24)), .007, 2300, paint_hat, HEAD, 1.15),
    Part("face", face, ((-.23, -.28, 1.52), (.23, .19, 1.93)), .0045, 1900, paint_face, HEAD, 2.1, ao=.25, shade=.65),
    Part("eyes", eyes, ((-.11, -.20, 1.72), (.11, -.12, 1.80)), .0035, 300, lambda c: eye_paint(c, "5a3a22", "1a100c", (-.06, -1, -.05)), HEAD, 2.8, ao=.5),
    Part("brows", brows, ((-.17, -.23, 1.76), (.17, -.10, 1.87)), .0035, 320, paint_white, HEAD, 1.6, ao=.35, shade=.6),
    Part("beard", beard, ((-.35, -.39, 1.14), (.35, .16, 1.78)), .0055, 3000, paint_white, HEAD, 1.3, ao=.45, shade=.6),
    Part("moust", moustache, ((-.19, -.28, 1.60), (.19, -.12, 1.71)), .004, 620, paint_white, HEAD, 1.6, ao=.35, shade=.6),
    Part("hair", hair, ((-.29, -.08, 1.45), (.29, .25, 1.90)), .0065, 900, paint_white, HEAD, 1.0, ao=.6, shade=.6),
    Part("hands", hands, ((-1.19, -.23, .68), (1.19, .19, 1.28)), .0048, 2600, paint_hands,
         lambda P: J.arm(P, 9, -9, -8, wrist=(-.075, .035))[0], 1.4, ao=.2, shade=.5),
    Part("boots", boots, ((-.37, -.30, -.01), (.37, .16, .62)), .0065, 1500, paint_boots, J.leg, .9),
]
Body("realm_bulwark", J, PARTS).build(args())
