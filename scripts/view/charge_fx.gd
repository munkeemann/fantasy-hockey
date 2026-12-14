class_name ChargeFx
extends Node3D
## An armed next shot, drawn (#198, the owner: "make it power up the next shot rather than actually shooting"): the
## Ranger's rocket (Skater.rocket_armed, green, as the rocket's streak) and the Cleric's guided shot (guide_armed, gold,
## as its trail). SkaterView makes one while either is armed and drops it after; worked out from the flags and the
## blade alone (the flicker from the clock), so a client, a replay and the picture tools see the same. The barbarian's
## charge is BlastFx's own.
##
## A glow round the blade, pulsing, a brighter core, and motes circling it and rising off it; a small light. Meshes only
## (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const ROCKET := Color(0.35, 1.0, 0.3)
const ROCKET_HOT := Color(0.85, 1.0, 0.75)
const GUIDE := Color(1.0, 0.8, 0.25)
const GUIDE_HOT := Color(1.0, 0.95, 0.7)
const R := 0.2                 # m: the glow round the blade
const MOTES := 6

var _glow: MeshInstance3D
var _core: MeshInstance3D
var _light: OmniLight3D
var _motes: Array = []         # [node, angle offset, radius, rise speed]
var _col := Color.WHITE


## Builds the pieces; `seed_id` keeps each skater's motes the same every time (the skater's id).
func build(seed_id: int) -> void:
	name = "ChargeFx"
	_glow = _sphere("ChargeGlow")
	_core = _sphere("ChargeCore")
	_light = OmniLight3D.new()
	_light.name = "ChargeLight"
	_light.omni_range = 2.5
	add_child(_light)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40117 + seed_id * 7919
	for i in MOTES:
		var mi := _sphere("ChargeMote%d" % i)
		_motes.append([mi, TAU * i / MOTES + rng.randf_range(-0.3, 0.3), rng.randf_range(0.16, 0.28),
				rng.randf_range(0.6, 1.2)])


## Each frame: `s` the skater, `owner_xf` the owner view's transform this frame (this node sits in that frame).
func update(s: Skater, owner_xf: Transform3D) -> void:
	var inv := owner_xf.affine_inverse()
	var rocket := s.rocket_armed
	var col := ROCKET if rocket else GUIDE
	var hot := ROCKET_HOT if rocket else GUIDE_HOT
	_tint(col, hot)
	var clock := Time.get_ticks_msec() / 1000.0
	var blade := s.blade() + Vector3(0.0, 0.08, 0.0)
	var pulse := 0.85 + 0.15 * sin(clock * 12.0)
	_glow.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * R * pulse), blade)
	_core.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * R * 0.45 * pulse), blade)
	_set_alpha(_glow, 0.5)
	_set_alpha(_core, 0.9)
	for o in _motes:
		var n: MeshInstance3D = o[0]
		var ph := fposmod(clock * float(o[3]), 1.0)
		var a: float = float(o[1]) + clock * (7.0 if rocket else 4.0)
		var r: float = float(o[2]) * (1.0 - ph * 0.4)
		var p := blade + Vector3(cos(a) * r, ph * 0.6, sin(a) * r)
		n.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.03 * maxf(1.0 - ph, 0.1)), p)
		_set_alpha(n, 0.9)
	_light.position = inv * blade
	_light.light_color = col
	_light.light_energy = 1.2


func _tint(col: Color, hot: Color) -> void:
	if col == _col:
		return
	_col = col
	(_glow.material_override as StandardMaterial3D).albedo_color = col
	(_core.material_override as StandardMaterial3D).albedo_color = hot
	for o in _motes:
		((o[0] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = hot


func _sphere(n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 12
	sp.rings = 6
	mi.mesh = sp
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _set_alpha(mi: MeshInstance3D, a: float) -> void:
	var m := mi.material_override as StandardMaterial3D
	var c := m.albedo_color
	c.a = clampf(a, 0.0, 1.0)
	m.albedo_color = c
