class_name RootsLineFx
extends Node3D
## The Druid's line of roots, drawn (#156, Sean: "make it a line ability where he is aiming"): at the stamp glowing
## green vines burst up through the ice in a wave running out from him along the line (roots_from .. roots_at), across
## its whole width (Match.ROOTS_HALF either side), so a person sees where it went and how wide it reaches; a glowing
## band and a crack down the middle mark the ice, ice chips fly at the wave's front; it all sinks back by
## Match.ROOTS_FX. The look is #141's (docs/concept/druid_roots.jpg, the owner's look 2), spread along a line. The vines
## round each held skater's feet are scripts/view/roots_fx.gd. A view piece of its own: SkaterView makes one while its
## skater's roots_t is showing and drops it after; worked out from roots_t, roots_from and roots_at alone, so a client,
## a replay and the picture tools all see the same. Meshes only, placed in the owner view's frame.

const GLOW := Color(0.38, 1.0, 0.35)
const WOOD := Color(0.07, 0.3, 0.04)
const LEAF := Color(0.3, 0.72, 0.2)
const VINE_LIT := Color(0.06, 0.45, 0.03)
const ICE := Color(0.85, 0.93, 1.0)
const CRACK_DARK := Color(0.05, 0.12, 0.06)
const SWEEP := 0.16            # s for the wave of vines to run the line's whole length (#141's "instantly")
const GAP := 0.6               # m between stations of vines along the line
const PER := 3                 # vines a station, spread across the band
const SEGS := 4
const VINE_R := 0.05           # m: a vine's thickness at its root (it tapers)
const RISE_MIN := 0.25         # m: how high a vine's tip reaches
const RISE_MAX := 0.6
const GROW := 0.12             # s for a vine to come up once the wave reaches it
const SINK := 0.3              # s to sink back at the end of Match.ROOTS_FX
const CHIPS := 18
const BIT_TIME := 0.6
const G := 9.8

var _vines: Array = []         # [segments, along (0..1 of the max length), across (-1..1), rise, lean angle, twist]
var _leaves: Array = []        # [node, vine index]
var _chips: Array = []         # [node, along (0..1), launch velocity (side, up), spin axis]
var _band: MeshInstance3D
var _crack: MeshInstance3D
var _crack_glow: MeshInstance3D
var _band_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _light: OmniLight3D


## Builds the pieces for the longest line (Match.ROOTS_LEN); `seed_id` keeps each Druid's the same every time.
func build(seed_id: int) -> void:
	name = "RootsLineFx"
	var rng := RandomNumberGenerator.new()
	rng.seed = 15656 + seed_id * 2711
	_band_mat = _mat(GLOW, true)
	_glow_mat = _mat(GLOW, true)
	_band = _box("Band", Vector3(1.0, 0.004, 1.0), _band_mat)
	_crack = _box("Crack", Vector3(0.07, 0.006, 1.0), _mat(CRACK_DARK, false))
	_crack_glow = _box("CrackGlow", Vector3(0.025, 0.008, 1.0), _glow_mat)
	var wood := _mat(WOOD, false)
	var stations := int(ceil(Match.ROOTS_LEN / GAP))
	for k in stations:
		for j in PER:
			var segs: Array = []
			for q in SEGS:
				var mi := MeshInstance3D.new()
				mi.name = "Vine%d_%d_%d" % [k, j, q]
				var cm := CylinderMesh.new()
				cm.top_radius = 1.0
				cm.bottom_radius = 1.0
				cm.height = 1.0
				cm.radial_segments = 5
				cm.rings = 1
				mi.mesh = cm
				mi.material_override = wood
				add_child(mi)
				segs.append(mi)
			var across := (float(j) / float(PER - 1) * 2.0 - 1.0) * 0.85 + rng.randf_range(-0.12, 0.12)
			var along := (float(k) + 0.5 + rng.randf_range(-0.3, 0.3)) * GAP / Match.ROOTS_LEN
			_vines.append([segs, clampf(along, 0.0, 1.0), clampf(across, -1.0, 1.0), rng.randf_range(RISE_MIN, RISE_MAX),
					rng.randf() * TAU, rng.randf_range(1.2, 2.6) * (1.0 if rng.randf() < 0.5 else -1.0)])
			var lf := MeshInstance3D.new()
			lf.name = "Leaf%d_%d" % [k, j]
			var pm := SphereMesh.new()
			pm.radius = 1.0
			pm.height = 2.0
			pm.radial_segments = 6
			pm.rings = 3
			lf.mesh = pm
			lf.material_override = _mat(LEAF.lightened(rng.randf_range(0.0, 0.25)), false)
			add_child(lf)
			_leaves.append([lf, _vines.size() - 1])
	for i in CHIPS:
		var mi := _box("Chip%d" % i, Vector3(0.05, 0.035, 0.045), _mat(ICE, false))
		_chips.append([mi, rng.randf(), Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(2.0, 4.0)),
				Vector3(rng.randf(), rng.randf(), rng.randf()).normalized()])
	_light = OmniLight3D.new()
	_light.name = "RootsLineLight"
	_light.light_color = GLOW
	_light.omni_range = 4.5
	add_child(_light)


## Each frame: `s` the Druid (roots_t >= 0), `owner_xf` the owner view's transform this frame.
func update(s: Skater, owner_xf: Transform3D) -> void:
	var t := maxf(s.roots_t, 0.0)
	var inv := owner_xf.affine_inverse()
	var a := Vector3(s.roots_from.x, 0.0, s.roots_from.z)
	var b := Vector3(s.roots_at.x, 0.0, s.roots_at.z)
	var len := a.distance_to(b)
	var way := (b - a) / len if len > 0.01 else s.forward()
	var side := Vector3(way.z, 0.0, -way.x)
	var yaw := atan2(way.x, way.z)
	var front := len * clampf(t / SWEEP, 0.0, 1.0)     # how far out the wave has run
	var fade := clampf((Match.ROOTS_FX - t) / SINK, 0.0, 1.0)
	var lit := clampf(1.0 - t / 0.5, 0.0, 1.0)
	# the band on the ice (the reach, its full width) and the crack down its middle, out as far as the wave
	var l := maxf(front, 0.01)
	var mid := a + way * (l * 0.5)
	_band.transform = inv * Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(Match.ROOTS_HALF * 2.0, 1.0, l)),
			mid + Vector3(0.0, 0.012, 0.0))
	_set_alpha(_band_mat, (0.16 + 0.3 * lit) * fade)
	_crack.transform = inv * Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(1.0, 1.0, l)), mid + Vector3(0.0, 0.016, 0.0))
	_crack_glow.transform = inv * Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(1.0, 1.0, l)), mid + Vector3(0.0, 0.02, 0.0))
	_set_alpha(_glow_mat, (0.5 + 0.5 * lit) * fade)
	# the vines: each comes up once the wave reaches it, leaning and curling, and sinks at the end
	for vi in _vines.size():
		var v: Array = _vines[vi]
		var segs: Array = v[0]
		var d: float = float(v[1]) * Match.ROOTS_LEN
		var on := d <= len
		var g := 0.0
		if on:
			var since := t - SWEEP * (d / maxf(len, 0.01))
			g = clampf(since / GROW, 0.0, 1.0)
			g = (1.0 - (1.0 - g) * (1.0 - g)) * fade
		var base := a + way * d + side * (float(v[2]) * Match.ROOTS_HALF)
		for q in SEGS:
			var n: MeshInstance3D = segs[q]
			n.visible = on and g > 0.01
			if not n.visible:
				continue
			var p0 := _vine_point(base, v, g * float(q) / SEGS)
			var p1 := _vine_point(base, v, g * float(q + 1) / SEGS)
			var dd := p1 - p0
			var dl := maxf(dd.length(), 0.001)
			var up := dd / dl
			var sd := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
			var basis := Basis(sd, up, sd.cross(up)).orthonormalized()
			var r := VINE_R * lerpf(1.0, 0.35, float(q) / SEGS) * maxf(g, 0.05)
			n.transform = inv * Transform3D(basis.scaled_local(Vector3(r, dl * 1.08, r)), (p0 + p1) * 0.5)
		var lf: MeshInstance3D = _leaves[vi][0]
		lf.visible = on and g > 0.3
		if lf.visible:
			var tip := _vine_point(base, v, g * 0.8)
			var sz := 0.1 * g
			lf.transform = inv * Transform3D(Basis(Vector3.UP, float(v[4])).scaled_local(Vector3(sz * 0.55, sz * 0.18, sz)), tip)
	# ice chips thrown up as the wave passes
	for c in _chips:
		var n2: MeshInstance3D = c[0]
		var d2: float = float(c[1]) * len
		var since2 := t - SWEEP * float(c[1])
		n2.visible = since2 >= 0.0 and since2 < BIT_TIME and len > 0.3
		if not n2.visible:
			continue
		var lv: Vector2 = c[2]
		var q2 := a + way * d2 + side * (lv.x * since2) + Vector3(0.0, 0.05 + lv.y * since2 - 0.5 * G * since2 * since2, 0.0)
		q2.y = maxf(q2.y, 0.03)
		var k2 := clampf(1.0 - since2 / BIT_TIME, 0.01, 1.0)
		n2.transform = inv * Transform3D(Basis(c[3], since2 * 10.0).scaled(Vector3.ONE * k2), q2)
	_light.position = inv * (a + way * front + Vector3(0.0, 0.6, 0.0))
	_light.light_energy = 1.5 * lit + 0.2 * fade


## A vine's point `u` (0 its root .. 1 its tip) from `base`: up and leaning out, curling round as it rises.
static func _vine_point(base: Vector3, v: Array, u: float) -> Vector3:
	var ang: float = float(v[4]) + float(v[5]) * u
	var r := 0.12 * u
	var y: float = float(v[3]) * (u * (1.6 - 0.6 * u)) - 0.03
	return base + Vector3(cos(ang) * r, y, sin(ang) * r)


func _box(nm: String, size: Vector3, m: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	add_child(mi)
	return mi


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
	return m


func _set_alpha(m: StandardMaterial3D, a: float) -> void:
	var c := m.albedo_color
	c.a = clampf(a, 0.0, 1.0)
	m.albedo_color = c
