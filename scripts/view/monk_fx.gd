class_name MonkFx
extends Node3D
## The Monk's moves, drawn (#173): his flurry's blade trail, his burst's wind and his tip's flash, in one jade "ki"
## colour. A view piece of its own so the look can be swapped: SkaterView makes one while any of them shows and drops it
## after; everything is worked out from the skater's fields (state, state_t, flurry_dir, burst_t, tip_t, tip_at), so a
## client, a replay and the picture tools all see the same.
##
## - the flurry (Skater.State.FLURRY): a trail of pale light behind the blade along its path across the half circle
##   (Match.flurry_at, the sim's own blade), the last TRAIL_T s of it, fading toward its tail; a faint fan on the ice
##   over the half circle it covers;
## - the burst (Skater.burst_t): jade wind streaks trailing off him (stretched along his speed, flickering), a ring of
##   light on the ice under him, a light on him; it flickers over the last FLICKER s and fades out at the end;
## - the tip (Skater.tip_t): a quick flash and ring where his stick met the puck (tip_at).
## Meshes only (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const KI := Color(0.45, 1.0, 0.78)        # jade
const KI_CORE := Color(0.85, 1.0, 0.94)   # near white
const TRAIL := 10              # pieces in the blade's trail
const TRAIL_T := 0.07          # s of the blade's path it shows
const STREAKS := 9             # the burst's wind streaks
const STREAK_LEN := 1.6        # m at top speed
const FADE_IN := 0.1           # s
const FADE_OUT := 0.3          # s at the end
const FLICKER := 0.4           # s before the end it flickers
const RING_R := 0.75           # m: the burst's ring on the ice
const TIP_RING := 0.55         # m: the tip's ring at its widest

var _trail: Array = []         # MeshInstance3D: a flat bar each, from one sample of the blade's path to the next
var _fan: MeshInstance3D
var _streaks: Array = []       # [node, angle, height, phase]
var _ring: MeshInstance3D
var _light: OmniLight3D
var _tip_flash: MeshInstance3D
var _tip_ring: MeshInstance3D


## Builds the pieces; `seed_id` keeps each Monk's streaks the same every time (the skater's id).
func build(seed_id: int) -> void:
	name = "MonkFx"
	for i in TRAIL:
		var mi := MeshInstance3D.new()
		mi.name = "Trail%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(1.0, 1.0, 1.0)
		mi.mesh = bm
		mi.material_override = _mat(KI_CORE if i < 3 else KI)
		add_child(mi)
		_trail.append(mi)
	_fan = MeshInstance3D.new()
	_fan.name = "Fan"
	_fan.mesh = _half_disc()
	_fan.material_override = _mat(KI)
	add_child(_fan)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17317 + seed_id * 6151
	for i in STREAKS:
		var mi := MeshInstance3D.new()
		mi.name = "Streak%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(1.0, 1.0, 1.0)
		mi.mesh = bm
		mi.material_override = _mat(KI if i % 3 else KI_CORE)
		add_child(mi)
		_streaks.append([mi, rng.randf_range(-PI, PI), rng.randf_range(0.25, 1.75), rng.randf()])
	_ring = MeshInstance3D.new()
	_ring.name = "BurstRing"
	var tm := TorusMesh.new()
	tm.inner_radius = RING_R - 0.06
	tm.outer_radius = RING_R + 0.06
	tm.rings = 40
	tm.ring_segments = 6
	_ring.mesh = tm
	_ring.material_override = _mat(KI)
	add_child(_ring)
	_light = OmniLight3D.new()
	_light.name = "KiLight"
	_light.light_color = KI
	_light.omni_range = 3.5
	add_child(_light)
	_tip_flash = MeshInstance3D.new()
	_tip_flash.name = "TipFlash"
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 12
	sp.rings = 6
	_tip_flash.mesh = sp
	_tip_flash.material_override = _mat(KI_CORE)
	add_child(_tip_flash)
	_tip_ring = MeshInstance3D.new()
	_tip_ring.name = "TipRing"
	var tr := TorusMesh.new()
	tr.inner_radius = 0.9
	tr.outer_radius = 1.0
	tr.rings = 32
	tr.ring_segments = 6
	_tip_ring.mesh = tr
	_tip_ring.material_override = _mat(KI)
	add_child(_tip_ring)


## True while any of the three shows (SkaterView keeps one only then).
static func showing(s: Skater) -> bool:
	return s.state == Skater.State.FLURRY or s.bursting() or s.tip_t >= 0.0


## How bright the burst is `t` s in (0..1): up over FADE_IN, flickering over the last FLICKER, out over FADE_OUT.
static func burst_strength(t: float) -> float:
	var k := clampf(t / FADE_IN, 0.0, 1.0)
	var left := Match.MONK_BURST_TIME - t
	if left < FADE_OUT:
		k *= clampf(left / FADE_OUT, 0.0, 1.0)
	if left < FLICKER:
		k *= 0.65 + 0.35 * cos(t * 40.0)
	return k


## Each frame: `s` the Monk, `owner_xf` the owner view's transform this frame (this node sits in that frame, so
## everything is placed from the world back into it).
func update(s: Skater, owner_xf: Transform3D) -> void:
	var inv := owner_xf.affine_inverse()
	_update_flurry(s, inv)
	_update_burst(s, inv)
	_update_tip(s, inv)


func _update_flurry(s: Skater, inv: Transform3D) -> void:
	var on := s.state == Skater.State.FLURRY
	var t := s.state_t
	# how strong: in over the first jab's start, out after the last
	var k := 0.0
	if on:
		k = clampf((t - Match.FLURRY_FROM * 0.5) / (Match.FLURRY_FROM * 0.5), 0.0, 1.0) \
				* clampf((Match.FLURRY_TIME - t) / (Match.FLURRY_TIME - Match.FLURRY_TO), 0.0, 1.0)
	for i in TRAIL:
		var mi: MeshInstance3D = _trail[i]
		mi.visible = on and k > 0.01
		if not mi.visible:
			continue
		var t0 := t - TRAIL_T * float(i) / TRAIL
		var t1 := t - TRAIL_T * float(i + 1) / TRAIL
		var a := s.pos + Match.flurry_at(s, t0) + Vector3(0.0, 0.05, 0.0)
		var b := s.pos + Match.flurry_at(s, t1) + Vector3(0.0, 0.05, 0.0)
		var d := b - a
		var len := maxf(d.length(), 0.02)
		var x := d / len if d.length() > 0.001 else Vector3.RIGHT
		var z := x.cross(Vector3.UP).normalized()
		var w := lerpf(0.16, 0.05, float(i) / TRAIL)
		var basis := Basis(x * len * 1.35, Vector3.UP * 0.02, z * w)   # (a little long: the pieces overlap)
		mi.transform = inv * Transform3D(basis, (a + b) * 0.5)
		_set_alpha(mi, k * (1.0 - float(i) / TRAIL) * 0.85)
	_fan.visible = on and k > 0.01
	if _fan.visible:
		var d := s.flurry_dir if s.flurry_dir != Vector3.ZERO else s.forward()
		# the half circle it covers, out to the reach, on the ice in front of him
		var r := Match.FLURRY_REACH + Match.FLURRY_R * 0.5
		var fb := Basis(Vector3.UP, atan2(d.x, d.z)).scaled(Vector3(r, 1.0, r))
		_fan.transform = inv * Transform3D(fb, Vector3(s.pos.x, 0.015, s.pos.z))
		_set_alpha(_fan, 0.10 * k)


func _update_burst(s: Skater, inv: Transform3D) -> void:
	var on := s.bursting()
	var t := maxf(s.burst_t, 0.0)
	var k := burst_strength(t) if on else 0.0
	var at := Vector3(s.pos.x, 0.0, s.pos.z)
	var v := Vector3(s.vel.x, 0.0, s.vel.z)
	var speed := v.length()
	var back := -v / speed if speed > 0.5 else -s.forward()
	var side := back.cross(Vector3.UP).normalized()
	var stretch := clampf(speed / 12.0, 0.35, 1.3)
	for st in _streaks:
		var mi: MeshInstance3D = st[0]
		mi.visible = on and k > 0.01
		if not mi.visible:
			continue
		var u := fmod(t * 3.5 + float(st[3]), 1.0)            # each streak runs back off him and fades
		var off := side * sin(float(st[1])) * 0.45 + Vector3(0.0, float(st[2]), 0.0)
		var len := STREAK_LEN * stretch * (0.5 + 0.5 * u)
		var p := at + off + back * (0.3 + u * 1.2 + len * 0.5)
		var basis := Basis(side * 0.025, Vector3.UP * 0.025, back * len)
		mi.transform = inv * Transform3D(basis, p)
		_set_alpha(mi, k * 0.75 * sin(PI * u))
	_ring.visible = on and k > 0.01
	_light.visible = on
	if on:
		var pulse := 1.0 + 0.08 * sin(t * 18.0)
		_ring.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(pulse, 0.12, pulse)), at + Vector3(0.0, 0.02, 0.0))
		_set_alpha(_ring, 0.8 * k)
		_light.position = inv * (at + Vector3(0.0, 1.0, 0.0))
		_light.light_energy = 1.8 * k


func _update_tip(s: Skater, inv: Transform3D) -> void:
	var on := s.tip_t >= 0.0
	_tip_flash.visible = on
	_tip_ring.visible = on
	if not on:
		return
	var u := clampf(s.tip_t / Match.TIP_FX, 0.0, 1.0)
	var at := s.tip_at + Vector3(0.0, 0.03, 0.0)
	var fr := 0.08 + 0.25 * u
	_tip_flash.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * fr), at)
	_set_alpha(_tip_flash, 0.9 * (1.0 - u))
	var rr := lerpf(0.1, TIP_RING, sqrt(u))
	_tip_ring.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(rr, 0.2, rr)), at)
	_set_alpha(_tip_ring, 0.8 * (1.0 - u))


## A flat half disc of radius 1 on y = 0, its round edge toward +z (the flurry's half circle in front of him).
static func _half_disc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for i in n:
		var a0 := -PI * 0.5 + PI * float(i) / n
		var a1 := -PI * 0.5 + PI * float(i + 1) / n
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a0), 0.0, cos(a0)))
		st.add_vertex(Vector3(sin(a1), 0.0, cos(a1)))
	return st.commit()


func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _set_alpha(mi: MeshInstance3D, a: float) -> void:
	var m := mi.material_override as StandardMaterial3D
	var c := m.albedo_color
	c.a = clampf(a, 0.0, 1.0)
	m.albedo_color = c
