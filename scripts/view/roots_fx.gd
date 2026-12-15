class_name RootsFx
extends Node3D
## The vines round a skater held by a Druid's roots (#141's look, the owner's pick, look 2 of
## docs/concept/druid_roots.jpg: glowing green vines with leaves bursting up through cracked ice and wrapping the
## skates, leaf and ice bits flying; #156: now they hold a skater in place, on its feet). A view piece of its own so
## the look can be swapped: SkaterView makes one while its skater's root_t is showing (Skater.rooted: the hold) and
## drops it after; everything here is worked out from root_t, root_for and the skater's place alone (no particles, no
## state of its own), so a client, a replay and the picture tools all see the same. The line of roots the Druid casts
## is scripts/view/roots_line_fx.gd.
##
## - the cracked ice: dark rays cut round its feet with a green glow in them, out to CRACK_R;
## - the vines: VINES of them burst up from the crack in GROW s, curling round and in toward the skates, up to the
##   shins; green wood lit from inside (emissive: no see-through sleeve, which drew as pale slabs in the pictures),
##   leaves along them; they hold through the hold (root_for) and sink back into the ice over Match.ROOTS_SINK s;
## - bits of ice and leaves thrown up at the burst, falling back (BIT_TIME); a green light, brief.
## Meshes only (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const GLOW := Color(0.38, 1.0, 0.35)
const WOOD := Color(0.07, 0.3, 0.04)
const LEAF := Color(0.3, 0.72, 0.2)
const VINE_LIT := Color(0.06, 0.45, 0.03)   # the vines' own light: a deep green glow (a pale one reads white)
const ICE := Color(0.85, 0.93, 1.0)
const CRACK_DARK := Color(0.05, 0.12, 0.06)
const VINES := 7
const SEGS := 9
const VINE_R := 0.065          # m: a vine's thickness at its root (it tapers)
const RING_IN := 0.62          # m: where the vines come up, from the target's middle ...
const RING_OUT := 0.2          # ... and how close in they curl at their tips (round the skates)
const RISE_MIN := 0.45         # m: how high the tips reach (shins to knees)
const RISE_MAX := 0.85
const TWIST := 2.4             # radians each vine winds round on its way up
const GROW := 0.14             # s for the vines to burst up to full length (the owner's "instantly")
const CRACK_R := 1.1           # m
const CRACKS := 9
const LEAVES := 2              # a vine
const BITS := 14
const CHIPS := 10
const BIT_TIME := 0.75
const G := 9.8

var _vines: Array = []         # per vine: [segments (MeshInstance3D), base angle, rise, twist, phase]
var _leaves: Array = []        # [node, vine, u along it, side]
var _cracks: Array = []        # [node, angle, length]
var _bits: Array = []          # [node, launch velocity, spin axis, life]
var _light: OmniLight3D
var _glow_mat: StandardMaterial3D
var _mats: Array = []


## Builds the pieces; `seed_id` keeps each Druid's roots the same every time (the skater's id).
func build(seed_id: int) -> void:
	name = "RootsFx"
	var rng := RandomNumberGenerator.new()
	rng.seed = 14141 + seed_id * 3301
	var dark := _mat(CRACK_DARK, false)
	_glow_mat = _mat(GLOW, true)   # the cracks' glow, pulsing
	var glow_line := _glow_mat
	for i in CRACKS:
		var a := TAU * float(i) / CRACKS + rng.randf_range(-0.25, 0.25)
		var l := CRACK_R * rng.randf_range(0.6, 1.0)
		for j in 2:
			var mi := MeshInstance3D.new()
			mi.name = "Crack%d_%d" % [i, j]
			var bm := BoxMesh.new()
			bm.size = Vector3(0.035 if j == 0 else 0.014, 0.005, 1.0)
			mi.mesh = bm
			mi.material_override = dark if j == 0 else glow_line
			add_child(mi)
			_cracks.append([mi, a, l, 0.01 + 0.002 * j])
	var wood := _mat(WOOD, false)
	for v in VINES:
		var segs: Array = []
		for k in SEGS:
			for layer in 1:
				var mi := MeshInstance3D.new()
				mi.name = "Vine%d_%d" % [v, k]
				var cm := CylinderMesh.new()
				cm.top_radius = 1.0
				cm.bottom_radius = 1.0
				cm.height = 1.0
				cm.radial_segments = 6
				cm.rings = 1
				mi.mesh = cm
				mi.material_override = wood
				add_child(mi)
				segs.append(mi)
		_vines.append([segs, TAU * float(v) / VINES + rng.randf_range(-0.3, 0.3), rng.randf_range(RISE_MIN, RISE_MAX),
				TWIST * rng.randf_range(0.7, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0), rng.randf() * TAU])
		for l in LEAVES:
			var lf := MeshInstance3D.new()
			lf.name = "Leaf%d_%d" % [v, l]
			var pm := SphereMesh.new()
			pm.radius = 1.0
			pm.height = 2.0
			pm.radial_segments = 6
			pm.rings = 3
			lf.mesh = pm
			lf.material_override = _mat(LEAF.lightened(rng.randf_range(0.0, 0.25)), false)
			add_child(lf)
			_leaves.append([lf, v, rng.randf_range(0.35, 0.9), 1.0 if l % 2 == 0 else -1.0])
	for i in BITS + CHIPS:
		var chip := i >= BITS
		var mi := MeshInstance3D.new()
		mi.name = ("Chip%d" if chip else "LeafBit%d") % i
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.035, 0.045) if chip else Vector3(0.09, 0.012, 0.06)
		mi.mesh = bm
		mi.material_override = _mat(ICE if chip else LEAF.lightened(rng.randf_range(0.0, 0.3)), false)
		add_child(mi)
		var a := rng.randf() * TAU
		var out := rng.randf_range(1.0, 2.6)
		var up := rng.randf_range(2.2, 4.5) if chip else rng.randf_range(2.5, 5.0)
		_bits.append([mi, Vector3(cos(a) * out, up, sin(a) * out), Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(),
				rng.randf_range(0.6, 1.0) * BIT_TIME])
	_light = OmniLight3D.new()
	_light.name = "RootsLight"
	_light.light_color = GLOW
	_light.omni_range = 4.0
	add_child(_light)


## How far the vines are out of the ice at `t` s since the burst, for a hold of `life` s: up in GROW s, held, sunk
## over Match.ROOTS_SINK s after the hold.
static func grown(t: float, life: float) -> float:
	var up := clampf(t / GROW, 0.0, 1.0)
	up = 1.0 - (1.0 - up) * (1.0 - up)
	var down := clampf((life + Match.ROOTS_SINK - t) / Match.ROOTS_SINK, 0.0, 1.0)
	return minf(up, down)


## A vine's point `u` (0 its root in the ice .. 1 its tip) round `c`.
static func vine_point(c: Vector3, base: float, rise: float, twist: float, u: float) -> Vector3:
	var a := base + twist * u
	var r := lerpf(RING_IN, RING_OUT, u)
	var y := rise * (u * (1.6 - 0.6 * u)) - 0.04
	return c + Vector3(cos(a) * r, y, sin(a) * r)


## Each frame: `s` the held skater (root_t >= 0), `owner_xf` the owner view's transform this frame (this node sits in
## that frame, so everything is placed from the world back into it).
func update(s: Skater, owner_xf: Transform3D) -> void:
	var t := maxf(s.root_t, 0.0)
	var inv := owner_xf.affine_inverse()
	var c := Vector3(s.pos.x, 0.0, s.pos.z)
	var g := grown(t, s.root_for)
	var pulse := 0.75 + 0.25 * sin(t * 11.0)
	# the cracked ice, spreading out with the burst, fading as the vines sink
	var spread := clampf(t / (GROW * 0.8), 0.05, 1.0)
	var fade := clampf((s.root_for + Match.ROOTS_SINK - t) / Match.ROOTS_SINK, 0.0, 1.0)
	for cr in _cracks:
		var n: MeshInstance3D = cr[0]
		var a: float = cr[1]
		var l: float = cr[2] * spread
		var mid := c + Vector3(cos(a), 0.0, sin(a)) * (l * 0.5) + Vector3(0.0, cr[3], 0.0)
		var b := Basis(Vector3.UP, atan2(cos(a), sin(a))).scaled_local(Vector3(1.0, 1.0, maxf(l, 0.01)) * maxf(fade, 0.01))
		n.transform = inv * Transform3D(b, mid)
	# the vines: a chain of tapering segments (wood, and a glowing sleeve over it), as far out of the ice as g
	for v in _vines:
		var segs: Array = v[0]
		for k in SEGS:
			var u0 := g * float(k) / SEGS
			var u1 := g * float(k + 1) / SEGS
			var p0 := vine_point(c, v[1], v[2], v[3], u0)
			var p1 := vine_point(c, v[1], v[2], v[3], u1)
			var d := p1 - p0
			var len := maxf(d.length(), 0.001)
			var r := VINE_R * lerpf(1.0, 0.35, float(k) / SEGS) * maxf(g, 0.05)
			var up := d / len
			var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
			var basis := Basis(side, up, side.cross(up)).orthonormalized()
			(segs[k] as MeshInstance3D).transform = inv * Transform3D(basis.scaled_local(Vector3(r, len * 1.08, r)), (p0 + p1) * 0.5)
	_set_alpha(_glow_mat, 0.8 * pulse * fade)
	# leaves along the vines, flat ovals turned out from them
	for lf in _leaves:
		var v2: Array = _vines[lf[1]]
		var u: float = lf[2] * g
		var p := vine_point(c, v2[1], v2[2], v2[3], u)
		var out := Vector3(p.x - c.x, 0.0, p.z - c.z).normalized()
		var sz := 0.12 * clampf(g * 1.3 - 0.3, 0.0, 1.0)
		var lb := Basis(Vector3.UP, atan2(out.x, out.z) + 0.6 * float(lf[3])).scaled_local(Vector3(sz * 0.55, sz * 0.18, sz))
		(lf[0] as MeshInstance3D).transform = inv * Transform3D(lb, p + out * 0.05)
	# ice chips and leaf bits thrown up from the burst, falling back, shrinking away
	for bt in _bits:
		var n2: MeshInstance3D = bt[0]
		var life: float = bt[3]
		var vel: Vector3 = bt[1]
		var k2 := clampf(1.0 - t / life, 0.0, 1.0)
		var q := c + Vector3(0.0, 0.05, 0.0) + vel * t + Vector3(0.0, -0.5 * G * t * t, 0.0)
		q.y = maxf(q.y, 0.03)
		n2.transform = inv * Transform3D(Basis(bt[2], t * 10.0).scaled(Vector3.ONE * maxf(k2, 0.01)), q)
	_light.position = inv * (c + Vector3(0.0, 0.6, 0.0))
	_light.light_energy = 1.2 * clampf(1.0 - t / 0.6, 0.0, 1.0) + 0.3 * fade * g


func _mat(col: Color, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if add:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	else:
		m.roughness = 0.85
		m.emission_enabled = col == WOOD or col == CRACK_DARK
		m.emission = VINE_LIT if col == WOOD else GLOW * 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats.append([m, col])
	return m


func _set_alpha(m: StandardMaterial3D, a: float) -> void:
	var c := m.albedo_color
	c.a = clampf(a, 0.0, 1.0)
	m.albedo_color = c
