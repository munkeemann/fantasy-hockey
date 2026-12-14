class_name BlastFx
extends Node3D
## The barbarian's blast, drawn (#160, the owner: "it makes his next shot explode through the first defender it hits").
## A view piece of its own so the look can be swapped: SkaterView makes one while its skater's shot is charged
## (Skater.blast) or its fireball shows (blast_t >= 0) and drops it after. Worked out from blast, blast_t, blast_at and
## the blade alone (the charge's flicker from the clock), so a client, a replay and the picture tools see the same.
##
## - the charge: an ember-orange glow round his blade, pulsing, with sparks circling and rising off it;
## - the blast: where the shot burst through a defender, a fireball (an orange ball swelling and fading round a white-hot
##   core), a flash of light and sparks thrown out every way, falling (Match.BLAST_FX). A light or medium defender's own
##   burst (SkaterView's, as a huge body check) goes off on top of it.
## Meshes only (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const EMBER := Color(1.0, 0.45, 0.08)
const HOT := Color(1.0, 0.85, 0.5)
const CHARGE_R := 0.22         # m: the glow round the blade
const CHARGE_SPARKS := 8
const BALL_R := 1.3            # m: the fireball at its biggest
const BALL_TIME := 0.45        # s it swells and fades
const SPARKS := 22
const G := 9.8

var _glow: MeshInstance3D
var _glow_core: MeshInstance3D
var _orbit: Array = []         # [node, angle offset, radius, rise speed]
var _ball: MeshInstance3D
var _core: MeshInstance3D
var _light: OmniLight3D
var _bits: Array = []          # [node, launch velocity (world), life]


## Builds the pieces; `seed_id` keeps each barbarian's sparks the same every time (the skater's id).
func build(seed_id: int) -> void:
	name = "BlastFx"
	_glow = _sphere("ChargeGlow", EMBER)
	_glow_core = _sphere("ChargeCore", HOT)
	_ball = _sphere("Fireball", EMBER)
	_core = _sphere("FireCore", HOT)
	_light = OmniLight3D.new()
	_light.name = "BlastLight"
	_light.light_color = EMBER
	_light.omni_range = 7.0
	add_child(_light)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91733 + seed_id * 6151
	for i in CHARGE_SPARKS:
		var mi := _spark("ChargeSpark%d" % i, Vector3(0.03, 0.03, 0.03))
		_orbit.append([mi, TAU * i / CHARGE_SPARKS + rng.randf_range(-0.3, 0.3), rng.randf_range(0.18, 0.32),
				rng.randf_range(0.5, 1.1)])
	for i in SPARKS:
		var mi := _spark("BlastSpark%d" % i, Vector3(0.04, 0.04, 0.14))
		var a := rng.randf() * TAU
		var out := rng.randf_range(3.0, 7.0)
		_bits.append([mi, Vector3(cos(a) * out, rng.randf_range(1.5, 5.5), sin(a) * out),
				rng.randf_range(0.5, 1.0) * Match.BLAST_FX])


## Each frame: `s` the barbarian, `owner_xf` the owner view's transform this frame (this node sits in that frame).
func update(s: Skater, owner_xf: Transform3D) -> void:
	var inv := owner_xf.affine_inverse()
	# the charge, round the blade
	var on := s.blast
	var clock := Time.get_ticks_msec() / 1000.0
	var blade := s.blade() + Vector3(0.0, 0.08, 0.0)
	if on:
		var pulse := 0.85 + 0.15 * sin(clock * 14.0)
		_glow.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * CHARGE_R * pulse), blade)
		_glow_core.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * CHARGE_R * 0.45 * pulse), blade)
		_set_alpha(_glow, 0.55)
		_set_alpha(_glow_core, 0.9)
	else:
		_off(_glow)
		_off(_glow_core)
	for o in _orbit:
		var n: MeshInstance3D = o[0]
		if not on:
			_off(n)
			continue
		var ph := fposmod(clock * float(o[3]), 1.0)        # each spark rises off the blade and is gone, again and again
		var a: float = float(o[1]) + clock * 6.0
		var r: float = float(o[2]) * (1.0 - ph * 0.5)
		var p := blade + Vector3(cos(a) * r, ph * 0.7, sin(a) * r)
		n.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(1.0 - ph, 0.05)), p)
	# the blast, where it went through
	var t := s.blast_t
	var boom := t >= 0.0
	_light.light_energy = 0.0
	if on and not boom:
		_light.position = inv * blade
		_light.light_energy = 1.2
		_light.omni_range = 2.5
	if not boom:
		_off(_ball)
		_off(_core)
		for b in _bits:
			_off(b[0])
		return
	var at := s.blast_at
	at.y = maxf(at.y, 0.3)
	var k := clampf(t / BALL_TIME, 0.0, 1.0)
	var grow := 1.0 - (1.0 - k) * (1.0 - k)
	var r2 := BALL_R * (0.25 + 0.75 * grow)
	_ball.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r2), at)
	_core.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r2 * 0.5 * (1.0 - k)), at)
	_set_alpha(_ball, 0.75 * (1.0 - k))
	_set_alpha(_core, 1.0 - k)
	_light.position = inv * (at + Vector3(0.0, 0.8, 0.0))
	_light.omni_range = 7.0
	_light.light_energy = 7.0 * (1.0 - k)
	for b in _bits:
		var n2: MeshInstance3D = b[0]
		var life: float = b[2]
		var v: Vector3 = b[1]
		var f := clampf(1.0 - t / life, 0.0, 1.0)
		var p2 := at + v * t + Vector3(0.0, -0.5 * G * t * t, 0.0)
		p2.y = maxf(p2.y, 0.03)
		var look := v.normalized()
		var bs := Basis.looking_at(look, Vector3.UP if absf(look.y) < 0.95 else Vector3.RIGHT)
		n2.transform = inv * Transform3D(bs.scaled(Vector3.ONE * maxf(f, 0.01)), p2)


func _sphere(n: String, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 16
	sp.rings = 8
	mi.mesh = sp
	mi.material_override = _mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_off(mi)
	return mi


func _spark(n: String, size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(HOT)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_off(mi)
	return mi


## A piece not showing now: shrunk to nothing and see-through (not hidden: a hidden node breaks the picture tools'
## GLB import, as SkaterView's flying head notes).
func _off(mi: MeshInstance3D) -> void:
	mi.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3.ZERO)
	_set_alpha(mi, 0.0)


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
