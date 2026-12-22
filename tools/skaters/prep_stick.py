"""Fits raw Meshy stick models to the STICK_MODELS contract (#406, one script for every modelled stick; it replaced
seven copied prep_<class>_stick.py files). Each stick is one row in STICKS below.

blender -b --factory-startup --python tools/skaters/prep_stick.py -- [<stick>|<class>|<faction> ...]
        [--profile] [--raw <dir>] [--preview <dir>] [--out <dir>] [--loose <size>]

  <stick>    a STICKS key (realm_paladin); <class> (paladin) or <faction> (realm, orc ...) picks every matching row;
             nothing picks them all
  --profile  print the raw model's slices (z, the middle and width in x) and its loose pieces, to measure a row from
  --raw      render the raw model front and edge on over a 0.05 grid (the 0.0 lines thicker), to read a row off
  --preview  render the fitted stick front (the blade's profile, toward +X) and edge on, marks at the hand and bend
  --out      write the fitted GLBs there instead of assets/sticks (to compare against the committed ones)
  --loose    drop loose pieces smaller than this in every picked stick (see `loose` below), overriding the row

In:  assets/sticks/<key>_stick_meshy.glb   (Meshy image-to-3D of the concept; its texture cut to 1024 px by
     tools/skaters/shrink_glb_texture.py)
Out: assets/sticks/<key>_stick.glb         (named in build_all.STICK_MODELS, read by build_skater.fit_stick_model)

A Meshy stick is not a sword: the build would take the widest slice of its upper part (a hammer head, a staff's knot,
an orb) for a crossguard, put the top hand above it and stretch the straight middle. So for each row this
- loads the model as one mesh (several parts joined), drops loose pieces below `loose` if the row asks;
- stands it up: an optional turn about Y (`stand`, a model Meshy laid on its side), a half turn about Z if its blade
  bends toward -X (`flip`), then leaned in X-Z so the top hand's grip stands straight above the heel (the shaft the
  hands slide along), on x = 0, standing on z = 0;
- names its landmarks (glTF extras): fb_hand_z (the top hand), fb_bend_z (the shaft bends into the blade below it),
  fb_shaft_x/y (the shaft's line), fb_guard_w (unused with fb_fit_ice), fb_fit_ice (size the whole model so the blade
  lies on the ice, nothing stretched) and, for a bow, fb_grip_z (the bow hand; the arrow rests just above it);
- for a bow (`string`), deletes the string Meshy baked in and its knots and puts a plain one in its place (material
  fb_bow_string, 25 rings so build_skater can bend it at the nock, the fb_string bone);
- embeds the texture as a JPEG, at most 1024 px.

Adding a stick: put the raw model at assets/sticks/<key>_stick_meshy.glb, shrink its texture
(`python tools/skaters/shrink_glb_texture.py`), measure it (--profile, --raw), add one STICKS row, run this with the
key and --preview, then name the output in build_all.STICK_MODELS.
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector, bvhtree

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
HERE = (os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])) if "--python" in sys.argv
        else os.getcwd())
ROOT = os.path.dirname(os.path.dirname(HERE))
STICK_DIR = os.path.join(ROOT, "assets", "sticks")


def _opt(flag):
    return argv[argv.index(flag) + 1] if flag in argv else ""


PREVIEW, RAW, OUT, LOOSE = _opt("--preview"), _opt("--raw"), _opt("--out"), _opt("--loose")

# One row per stick, in the raw model's units (about 0.95-1.0 across, centred on the origin) as Meshy made it, measured
# off it (--profile, --raw); x is before any flip (the row reads the raw picture), after `stand`.
#   hand     (x, z) the top hand's grip                    heel  (x, z) where the shaft meets the blade
#   bend     z the shaft bends into the blade below; None: at the heel, less `drop` (stood-up units)
#   flip     the blade bends toward -X: turn it half round about Z first          (default False)
#   stand    degrees about Y before anything else, for a model lying on its side (default 0; -90 takes +X up)
#   line     how a raw z maps to a stood-up height: "upright", straight up through the hand's x; "shaft", along the
#            leaning line from the heel to the hand (a model Meshy made at a slant)          (default "upright")
#   guard_w  fb_guard_w (unused with fb_fit_ice)                                  (default 0.25)
#   mid_x    fb_shaft_y is the middle in y of the straight shaft (from 0.1 above the heel to 0.1 below the hand)
#            within this of x = 0; None leaves it 0                               (default 0.03)
#   join     join every mesh in the file (False: the first only)                 (default True)
#   loose    drop pieces floating apart from the rest of the model (islands of connected faces, seams welded; those
#            holding on to each other, `clusters`, go together) smaller across than this, raw units; the biggest always
#            stays. For a stray fragment Meshy left in the air (--profile lists the pieces and marks the floating
#            ones)                                                                 (default None)
#   string   a bow: dict(top=(x, z) the upper limb's tie, low=(x, z) the lower tie, colour=(linear RGB) the string's,
#            grip=z the bow grip's middle); the baked string between the ties is replaced. The hands slide along a
#            straight line and a bow isn't one (#463, the owner: "rangers top hand is too low, it should be near the top
#            of the shaft", "she's holding the string instead of the stick"), so: wood=[(z, x), ...] the middle of the
#            wood from the heel up to the hand, which is drawn onto that line (all the way where the hands hold it, half
#            the way further down); tip=(x, z) the upper limb above the hand made that much narrower and shorter
STICKS = {
    # #122, the Rangers' hunter's-yew bow-sticks (docs/concept/ranger_bow_<faction>.jpg): the stick is the bow, its
    # upper limb above the bow grip, its lower limb the shaft down to the blade; Meshy baked a straight string into it
    "orc_bow": dict(hand=(0.045, 0.205), heel=(-0.040, -0.37), bend=-0.345, mid_x=None, join=False,
                    string=dict(top=(-0.082, 0.352), low=(-0.104, -0.318), colour=(0.30, 0.22, 0.13), grip=0.010, tip=(0.75, 0.32),
                                wood=[(-0.37, -0.040), (-0.26, -0.049), (-0.156, -0.040), (-0.05, -0.023), (0.054, -0.010),
                                      (0.128, 0.006), (0.16, 0.018), (0.205, 0.045)])),
    "elf_bow": dict(hand=(0.018, 0.19), heel=(-0.036, -0.36), bend=-0.345, mid_x=None, join=False,
                    string=dict(top=(-0.110, 0.338), low=(-0.058, -0.324), colour=(0.07, 0.17, 0.32), grip=-0.035, tip=(0.75, 0.32),
                                wood=[(-0.36, -0.036), (-0.30, -0.020), (-0.26, 0.011), (-0.22, 0.033), (-0.16, 0.050), (-0.10, 0.036),
                                      (-0.04, 0.026), (0.04, 0.026), (0.16, 0.028), (0.19, 0.018)])),
    # #123, the Paladins' hammer-sticks (docs/concept/paladin_stick_<faction>.jpg)
    # white steel and gold, a blue-wrapped grip at the top, a sun-marked warhammer head just above the blade
    "realm_paladin": dict(hand=(-0.009, 0.38), heel=(-0.030, -0.35), bend=-0.35, flip=True),
    # a bronze-plated shaft, a red-wrapped grip under a war hammer on top, an iron-plated blade
    "greenskins_paladin": dict(hand=(0.055, 0.30), heel=(0.062, -0.30), bend=-0.30, flip=True),
    # #126, the Sorcerers' staff-sticks (docs/concept/sorcerer_stick_<faction>.jpg): the Realm's ice orb in brass
    # coils, the Greenskins' green ice shard lashed to crooked wood, over a shaft bending into an ice blade
    "realm_sorcerer": dict(hand=(0.035, 0.215), heel=(0.040, -0.415), bend=-0.33, flip=True, guard_w=0.12,
                           mid_x=None, join=False),
    "greenskins_sorcerer": dict(hand=(-0.045, 0.200), heel=(-0.020, -0.400), bend=-0.37, guard_w=0.12, mid_x=None,
                                join=False),
    # #141, the Druids' staff-sticks (docs/concept/druid_stick_<faction>.jpg)
    # gnarled swamp wood with moss, mushrooms and a glowing green eye at the head, a blade of tangled roots
    # (raw: the red-wrapped grip near the top leans out to +x; the root blade toward -X)
    "greenskins_druid": dict(hand=(0.150, 0.31), heel=(-0.035, -0.345), bend=-0.34, flip=True),
    # peeling birch with an antler blade (raw: a straight shaft, the green-wrapped grip at the top, the antler blade
    # toward -X below a vine lashing)
    "realm_druid": dict(hand=(0.064, 0.34), heel=(0.062, -0.36), bend=-0.36, flip=True),
    # #174, the Rogues' sticks (docs/concept/rogue.jpg), measured after `stand`
    # the halfling's: a wooden shaft, a blue-wrapped grip, a knife on the end; Meshy laid it on its side (the shaft
    # along +X, the grip at +X). The knife's cutting edge is the blade's bottom (about 125 degrees off the shaft, a
    # hockey blade's lie): the grip's wrap 0.32..0.47 along the shaft, the knife's ferrule at -0.21, its edge to -0.50
    "realm_rogue": dict(stand=-90, hand=(0.012, 0.42), heel=(0.012, -0.215), bend=-0.225, flip=True, line="shaft",
                        guard_w=0.12, mid_x=0.04),
    # the goblin's: a crooked branch ending in an iron hook whose outer curve lies on the ice, the curl rising from
    # the toe; the grip near the top end (0.48, 0.35), the wood meeting the hook at (-0.22, -0.34)
    "greenskins_rogue": dict(hand=(0.40, 0.29), heel=(-0.215, -0.33), bend=-0.31, flip=True, line="shaft",
                             guard_w=0.12, mid_x=0.04),
    # #175, the Clerics' sticks (made with the characters): Meshy laid them across the frame, the shaft leaning up to
    # the left, the blade already toward +X; the censer and ribbons hang the way Meshy made them, about straight down
    # once the stick is carried at its lie. Hand just under the knob's ring or the top wrap
    # white wood with a gold-edged blade, a knob on top and a silver censer on a chain from the ring under it
    "realm_cleric": dict(hand=(-0.400, 0.255), heel=(0.085, -0.170), bend=-0.170, line="shaft"),
    # dark wood wrapped in prayer cloth with rune ribbons, a copper blade bound in cloth
    "greenskins_cleric": dict(hand=(-0.450, 0.228), heel=(0.195, -0.112), bend=-0.112, line="shaft"),
    # #173, the Monks' sticks (docs/concept/monk.jpg): lying across the picture, the shaft about 60 degrees off
    # upright; the hand a hand's width below the butt, the bend at the heel
    # a plain dark-brown wooden stick, the butt up to the left, the blade down to the right
    "realm_monk": dict(hand=(-0.440, 0.205), heel=(0.095, -0.140), bend=None, line="shaft"),
    # green-mottled bamboo with leather wraps, the butt up to the right, the blade down to the left (the shaft runs
    # straight on into the blade: the bend 0.15 below the heel point)
    "greenskins_monk": dict(hand=(0.430, 0.255), heel=(-0.090, -0.160), bend=None, drop=0.15, flip=True,
                            line="shaft"),
    # the December classes' sticks (Meshy, look 1 for each, bought with the bodies; every blade toward -X)
    # #387, the Bulwarks': the Realm's a blue crystal in gold claws over a blue-wrapped grip, a steel-and-blue shaft and
    # a gold-trimmed blue blade; the Greenskins' a green crystal in iron claws on crooked wood, an iron-shod blade (a chip
    # of it floated off the toe: `loose`)
    "realm_bulwark": dict(hand=(0.055, 0.30), heel=(0.050, -0.36), bend=-0.36, flip=True),
    "greenskins_bulwark": dict(hand=(-0.035, 0.25), heel=(0.000, -0.34), bend=-0.34, flip=True, mid_x=None,
                               loose=0.15),
    # #389, the Riftweavers': the Realm's a gold sun over a blue rune-written shaft and blade; the Greenskins' a horned
    # skull bound in leather on black wood with green and violet runes, an orange-wrapped blade
    "realm_riftweaver": dict(hand=(0.050, 0.30), heel=(0.045, -0.35), bend=-0.35, flip=True),
    "greenskins_riftweaver": dict(hand=(0.060, 0.27), heel=(0.050, -0.36), bend=-0.36, flip=True, mid_x=None),
    # #388, the Bards': lutes whose body runs down into the blade, the hand on the neck under the peg box. The Realm's
    # pale wood with a blue and gold rose-painted blade; the Greenskins' a patched, rag-bound lute hung with jester's
    # bells (a second peg box floated beside its neck: `loose`)
    "realm_bard": dict(hand=(0.057, 0.28), heel=(0.050, -0.36), bend=-0.36, flip=True),
    "greenskins_bard": dict(hand=(0.042, 0.29), heel=(0.030, -0.37), bend=-0.37, flip=True, mid_x=None, loose=0.2),
}
DEFAULTS = dict(bend=None, drop=0.0, flip=False, stand=0, line="upright", guard_w=0.25, mid_x=0.03, join=True,
                loose=None, string=None)

STRING_R = 0.0028        # a bow string's radius (model units; the build scales the model by about 1.6)
KNOT_R = 0.030           # pieces wholly this close to the string's line, between the ties, are the string and its knots
TIE_CLEAR = -0.008       # ... and wholly between the ties, give or take (the ties themselves reach off the line: they stay)


def row(key):
    cfg = dict(DEFAULTS)
    cfg.update(STICKS[key])
    return cfg


def load(key, join):
    """The raw model as one mesh object, the scene and every datablock cleared first (so a stick's output never
    depends on the sticks fitted before it in the same run: no Material_0.001)."""
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.textures,
                 bpy.data.cameras, bpy.data.lights, bpy.data.worlds):
        for d in list(coll):
            coll.remove(d)
    bpy.ops.import_scene.gltf(filepath=os.path.join(STICK_DIR, "%s_stick_meshy.glb" % key))
    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    if not join:
        ms = ms[:1]
    for o in ms:
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix()
    if len(ms) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in ms:
            o.select_set(True)
        bpy.context.view_layer.objects.active = ms[0]
        bpy.ops.object.join()
    ob = ms[0]
    for o in list(bpy.data.objects):
        if o is not ob:
            bpy.data.objects.remove(o, do_unlink=True)
    return ob


def islands(bm, welded=False):
    """The mesh's loose pieces: lists of BMVerts joined by edges. welded: vertices at the same spot count as joined
    too (Meshy splits its meshes along every UV seam, so by edges alone one stick is hundreds of pieces)."""
    bm.verts.ensure_lookup_table()
    twins = {}
    if welded:
        for v in bm.verts:
            twins.setdefault((round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5)), []).append(v)
    seen, out = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, isl = [v], []
        seen.add(v.index)
        while stack:
            x = stack.pop()
            isl.append(x)
            near = [e.other_vert(x) for e in x.link_edges]
            if welded:
                near += twins[(round(x.co.x, 5), round(x.co.y, 5), round(x.co.z, 5))]
            for y in near:
                if y.index not in seen:
                    seen.add(y.index)
                    stack.append(y)
        out.append(isl)
    return out


def box(isl):
    lo = Vector((min(v.co.x for v in isl), min(v.co.y for v in isl), min(v.co.z for v in isl)))
    hi = Vector((max(v.co.x for v in isl), max(v.co.y for v in isl), max(v.co.z for v in isl)))
    return lo, hi


def size(isl):
    """A piece's size: its bounding box's diagonal."""
    lo, hi = box(isl)
    return (hi - lo).length


INSIDE_DEPTH = 0.02      # ... or lies this far under it (a stud sunk into the shaft)
LOOSE_GAP = 0.005        # a piece whose vertex comes within this of another's surface holds on to it (raw units)


def clusters(isls):
    """For each piece, the number of the cluster it belongs to: two pieces hold together when a vertex of one comes
    within LOOSE_GAP of the other's surface (or inside it), and a cluster is everything joined that way. A wrap, a stud
    or a head Meshy made as its own piece sits on (or in) the shaft; a broken-off peg box with its own strings floats as
    one cluster, even inside the stick's own box (beside the neck, above a wide blade)."""
    boxes = [box(i) for i in isls]
    g = Vector((LOOSE_GAP,) * 3)
    trees = []
    for isl in isls:
        idx = {v.index: n for n, v in enumerate(isl)}
        faces = {f for v in isl for f in v.link_faces}
        trees.append(bvhtree.BVHTree.FromPolygons([v.co.copy() for v in isl],
                                                  [[idx[v.index] for v in f.verts] for f in faces]) if faces else None)
    up = list(range(len(isls)))

    def root(i):
        while up[i] != i:
            up[i] = up[up[i]]
            i = up[i]
        return i

    def meet(a, b):
        return all(a[0][k] - g[k] <= b[1][k] and b[0][k] <= a[1][k] + g[k] for k in range(3))

    def touches(i, j):      # a vertex of i on or in j
        t = trees[j]
        if t is None:
            return False
        for v in isls[i]:
            hit = t.find_nearest(v.co, LOOSE_GAP)
            if hit[0] is not None:
                return True
            loc, nrm, _f, _d = t.find_nearest(v.co, INSIDE_DEPTH)
            if loc is not None and (v.co - loc).dot(nrm) < 0:      # just behind the surface: sunk into j
                return True
        return False
    for i in range(len(isls)):
        for j in range(i + 1, len(isls)):
            if root(i) != root(j) and meet(boxes[i], boxes[j]) and (touches(i, j) or touches(j, i)):
                up[root(i)] = root(j)
    return [root(i) for i in range(len(isls))]


def floating(isls):
    """For each piece: (True when its cluster floats apart from the biggest piece's, the cluster's size across)."""
    cl = clusters(isls)
    big = cl[max(range(len(isls)), key=lambda i: len(isls[i]))]
    across = {}
    for c in set(cl):
        across[c] = size([v for i, isl in enumerate(isls) if cl[i] == c for v in isl])
    return [(cl[i] != big, across[cl[i]]) for i in range(len(isls))]


def drop_loose(me, limit):
    """Delete every cluster of pieces that floats apart from the biggest piece's and is smaller across than limit;
    returns (pieces, verts) dropped."""
    bm = bmesh.new()
    bm.from_mesh(me)
    isls = islands(bm, welded=True)
    fl = floating(isls)
    gone = [i for i in range(len(isls)) if fl[i][0] and fl[i][1] < limit]
    verts = [v for i in gone for v in isls[i]]
    if verts:
        bmesh.ops.delete(bm, geom=verts, context="VERTS")
        bm.to_mesh(me)
    bm.free()
    return len(gone), len(verts)


HELD = 0.28              # raw units below the top hand: both hands hold the bow within this
TIP_EASE = 0.04          # raw units above the hand over which a bow's upper limb goes over to its shorter size


def drawn(p, hand, heel, s):
    """Where a point of a bow goes: its wood onto the straight line from the heel to the top hand (x, z), and above the
    hand the limb made smaller."""
    up = p.z - hand[1]
    if up > 0.0:
        e = min(1.0, up / TIP_EASE)
        k = 1.0 + (s["tip"][0] - 1.0) * e * e * (3 - 2 * e)
        z = up * s["tip"][1] if up > TIP_EASE else up * (1.0 + (s["tip"][1] - 1.0) * up / TIP_EASE)
        return Vector((hand[0] + (p.x - hand[0]) * k, p.y * (1.0 + k) * 0.5, hand[1] + z))
    w = s["wood"]
    if p.z <= w[0][0]:
        return p.copy()
    (z0, x0), (z1, x1) = next((a, b) for a, b in zip(w, w[1:]) if p.z <= b[0])
    mid = x0 + (x1 - x0) * (p.z - z0) / (z1 - z0)
    line = heel[0] + (hand[0] - heel[0]) * (p.z - heel[1]) / (hand[1] - heel[1])
    u = max(0.0, min(1.0, (p.z - (hand[1] - HELD - 0.1)) / 0.1))
    return Vector((p.x + (line - mid) * (0.5 + 0.5 * u * u * (3 - 2 * u)), p.y, p.z))


def restring(ob, s, hand, heel):
    """A bow: the baked string and its knots out (whole pieces close to the line between the ties), a plain string in
    (material fb_bow_string, 25 rings of 6). Returns (verts gone, the string's length)."""
    me = ob.data
    a, b = Vector((s["low"][0], 0, s["low"][1])), Vector((s["top"][0], 0, s["top"][1]))
    ab = b - a

    def near(p):
        t = (p - a).dot(ab) / ab.length_squared
        q = a + ab * max(0.0, min(1.0, t))
        dy = p.y
        return (Vector((p.x - q.x, 0, p.z - q.z)).length ** 2 + dy * dy) ** 0.5 <= KNOT_R and \
            a.z + TIE_CLEAR <= p.z <= b.z - TIE_CLEAR

    bm = bmesh.new()
    bm.from_mesh(me)
    gone = []
    for isl in islands(bm):
        if all(near(x.co) for x in isl):
            gone.extend(isl)
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    for v in bm.verts:
        v.co = drawn(v.co, hand, heel, s)
    a, b = drawn(a, hand, heel, s), drawn(b, hand, heel, s)
    ab = b - a

    smat = bpy.data.materials.new("fb_bow_string")
    smat.use_nodes = True
    bsdf = next(n for n in smat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*s["colour"], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.75
    me.materials.append(smat)
    si = len(me.materials) - 1
    d = ab.normalized()
    xa = Vector((0, 1, 0)).cross(d).normalized()
    ya = d.cross(xa)
    rings, seg = [], 6
    for i in range(25):
        c = a.lerp(b, i / 24)
        rings.append([bm.verts.new(c + (xa * math.cos(2 * math.pi * j / seg) + ya * math.sin(2 * math.pi * j / seg))
                                   * STRING_R) for j in range(seg)])
    faces = []
    for r0, r1 in zip(rings, rings[1:]):
        for j in range(seg):
            faces.append(bm.faces.new((r0[j], r0[(j + 1) % seg], r1[(j + 1) % seg], r1[j])))
    faces += [bm.faces.new(list(reversed(rings[0]))), bm.faces.new(rings[-1])]
    for f in faces:
        f.material_index = si
        f.smooth = True
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    return len(gone), ab.length


def prep(key):
    cfg = row(key)
    out = os.path.join(OUT or STICK_DIR, "%s_stick.glb" % key)
    ob = load(key, cfg["join"])
    me = ob.data
    notes = []
    limit = float(LOOSE) if LOOSE else cfg["loose"]
    if limit:
        n, nv = drop_loose(me, limit)
        notes.append("%d loose pieces (%d verts) under %.3f dropped" % (n, nv, limit))
    if cfg["string"]:
        nv, ln = restring(ob, cfg["string"], cfg["hand"], cfg["heel"])
        notes.append("the baked string and its knots: %d verts gone; string %.3f" % (nv, ln))

    if cfg["stand"]:
        me.transform(Matrix.Rotation(math.radians(cfg["stand"]), 4, "Y"))
    hx, hz = cfg["hand"]
    ex, ez = cfg["heel"]
    if cfg["flip"]:
        me.transform(Matrix.Rotation(math.pi, 4, "Z"))     # the blade toward +X
        hx, ex = -hx, -ex
    ang = math.atan2(hx - ex, hz - ez)                     # the shaft's lean toward +X
    R = Matrix.Rotation(-ang, 4, "Y")                      # turned about Y to stand it straight
    hand = R @ Vector((hx, 0, hz))
    heel = R @ Vector((ex, 0, ez))
    assert abs(hand.x - heel.x) < 1e-4, (key, hand, heel)
    me.transform(R)
    zmin = min(v.co.z for v in me.vertices)
    me.transform(Matrix.Translation((-hand.x, 0, -zmin)))  # the shaft's line on x = 0, standing on the ice at z = 0
    lift = -zmin

    def z_of(z):     # a raw height -> its stood-up height, on the row's line
        x = ex + (hx - ex) * (z - ez) / (hz - ez) if cfg["line"] == "shaft" else hx
        return (R @ Vector((x, 0, z))).z + lift

    hand_z = hand.z + lift
    ob["fb_hand_z"] = hand_z
    ob["fb_bend_z"] = (z_of(ez) if cfg["bend"] is None else z_of(cfg["bend"])) - cfg["drop"]
    if cfg["string"]:
        ob["fb_grip_z"] = z_of(cfg["string"]["grip"])
    ob["fb_guard_w"] = cfg["guard_w"]
    ob["fb_shaft_x"] = 0.0
    shaft_y = 0.0
    if cfg["mid_x"] is not None:      # the shaft's middle in y, from the straight part between the heel and the hand
        mid = [v.co for v in me.vertices if z_of(ez) + 0.1 < v.co.z < hand_z - 0.1 and abs(v.co.x) < cfg["mid_x"]]
        shaft_y = (min(v.y for v in mid) + max(v.y for v in mid)) * 0.5 if mid else 0.0
    ob["fb_shaft_y"] = shaft_y
    ob["fb_fit_ice"] = 1.0
    for img in bpy.data.images:
        if img.size[0] > 1024:
            img.scale(1024, 1024)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_extras=True,
                              export_image_format="JPEG", export_jpeg_quality=88)
    zs = [v.co.z for v in me.vertices]
    low = [v.co for v in me.vertices if v.co.z < 0.03]
    print("STICKPREP %s: %d verts, %d faces; %s%sstood up %.1f deg; %.3f tall; hand %.3f, bend %.3f%s, shaft y %+.3f; "
          "on the ice x %.3f..%.3f -> %s" % (
              key, len(me.vertices), len(me.polygons), "".join(n + "; " for n in notes),
              "turned half round, " if cfg["flip"] else "", math.degrees(ang), max(zs) - min(zs), ob["fb_hand_z"],
              ob["fb_bend_z"], ", grip %.3f" % ob["fb_grip_z"] if cfg["string"] else "", ob["fb_shaft_y"],
              min(v.x for v in low), max(v.x for v in low), out))
    if PREVIEW:
        preview(ob, os.path.join(PREVIEW, "prep_%s.png" % key))


def profile(key):
    cfg = row(key)
    ob = load(key, cfg["join"])
    if cfg["stand"]:
        ob.data.transform(Matrix.Rotation(math.radians(cfg["stand"]), 4, "Y"))
    vs = [v.co for v in ob.data.vertices]
    for i in range(48):
        z0 = -0.475 + i * 0.95 / 48
        sl = [v for v in vs if z0 <= v.z < z0 + 0.95 / 48]
        if sl:
            x0, x1 = min(v.x for v in sl), max(v.x for v in sl)
            y0, y1 = min(v.y for v in sl), max(v.y for v in sl)
            print("PROFILE %s z %+.3f  x %+.3f..%+.3f (mid %+.3f, w %.3f)  y %+.3f..%+.3f" % (
                key, z0, x0, x1, (x0 + x1) / 2, x1 - x0, y0, y1))
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    isls = sorted(islands(bm, welded=True), key=size, reverse=True)
    fl = floating(isls)
    print("PIECES %s: %d loose pieces, %d floating apart from the rest" % (key, len(isls), sum(f[0] for f in fl)))
    for i, isl in enumerate(isls):
        if i < 12 or fl[i][0]:
            c = sum((v.co for v in isl), Vector()) / len(isl)
            print("PIECE %s %6d verts, %.3f across, at (%+.3f, %+.3f, %+.3f)%s" % (
                key, len(isl), size(isl), c.x, c.y, c.z, "  FLOATS (with its cluster %.3f across)" % fl[i][1]
                if fl[i][0] else ""))
    bm.free()


def _render(path, ortho, cam_loc, res):
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = ortho
    cam.location = cam_loc
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return cam


def preview(ob, path):
    """Front (the blade's profile, toward +X) and edge on beside it, flat-lit with the texture; marks at the hand and
    the bend."""
    sc = bpy.context.scene
    ob2 = ob.copy()
    sc.collection.objects.link(ob2)
    ob2.rotation_mode = "XYZ"
    xs = [v.co.x for v in ob.data.vertices]
    ob2.location.x = max(xs) + 0.25
    ob2.rotation_euler.z = math.radians(90)
    marks = []
    for z in (ob["fb_hand_z"], ob["fb_bend_z"]):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(ob2.location.x * 0.5, 0.2, z))
        m = bpy.context.active_object
        m.scale = (ob2.location.x + 0.4, 0.002, 0.004)
        marks.append(m)
    top = max(v.co.z for v in ob.data.vertices)
    cam = _render(path, max(1.05, top + 0.1, ob2.location.x + 0.5), (ob2.location.x * 0.5, -5, top * 0.5), (900, 1000))
    for o in [ob2, cam] + marks:
        bpy.data.objects.remove(o, do_unlink=True)
    print("PREVIEW", path)


def raw(key, out_dir):
    """The raw model front on (x-z) and edge on (y-z), over a 0.05 grid (the 0.0 lines thicker), to read a row off."""
    cfg = row(key)
    ob = load(key, cfg["join"])
    if cfg["stand"]:
        ob.data.transform(Matrix.Rotation(math.radians(cfg["stand"]), 4, "Y"))
    sc = bpy.context.scene
    ob2 = ob.copy()
    sc.collection.objects.link(ob2)
    ob2.rotation_mode = "XYZ"
    ob2.location.x = 0.6
    ob2.rotation_euler.z = math.radians(90)
    for i in range(-10, 11):
        for horiz in (True, False):
            if not horiz and abs(i) > 4:
                continue
            w = 0.003 if i == 0 else 0.0012
            bpy.ops.mesh.primitive_cube_add(size=1, location=(0.0 if horiz else i * 0.05, 0.3, i * 0.05 if horiz else 0.0))
            m = bpy.context.active_object
            m.scale = (0.5, 0.001, w) if horiz else (w, 0.001, 1.0)
    path = os.path.join(out_dir, "raw_%s.png" % key)
    _render(path, 1.1, (0.3, -5, 0.0), (1000, 1000))
    print("RAW", path)


def picked():
    words = [a for i, a in enumerate(argv) if not a.startswith("--") and (i == 0 or argv[i - 1] not in
                                                                          ("--preview", "--raw", "--out", "--loose"))]
    if not words:
        return list(STICKS)
    keys = [k for k in STICKS if any(w == k or w in k.split("_") for w in words)]
    unknown = [w for w in words if not any(w == k or w in k.split("_") for k in STICKS)]
    if unknown:
        raise SystemExit("prep_stick: no stick matches %s (rows: %s)" % (", ".join(unknown), ", ".join(STICKS)))
    return keys


for d in (PREVIEW, RAW, OUT):
    if d:
        os.makedirs(d, exist_ok=True)
for k in picked():
    if "--profile" in argv:
        profile(k)
    elif RAW:
        raw(k, RAW)
    else:
        prep(k)
