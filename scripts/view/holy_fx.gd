class_name HolyFx
extends Node3D
## The Paladin's holy light, drawn (#161, the owner: "cannot be knocked down, exploded, poke checked, or bumped for 2
## seconds as he's filled with holy light"). The smite's gold (scripts/view/smite_fx.gd's GOLD and CORE) as a soft aura
## round him for Match.HOLY_TIME. A view piece of its own so the look can be swapped: SkaterView makes one while its
## skater's holy_t is showing and drops it after; everything is worked out from holy_t and where he is, so a client, a
## replay and the picture tools all see the same.
##
## - a flash of light round him as it starts (FLASH_TIME);
## - the aura: two soft shells of gold light round his body, breathing slowly; a halo ring on the ice under him;
## - motes of gold rising round him all the while;
## - a gold light on him; all of it flickers over the last FLICKER s (it's about to end) and fades out at the end.
## Meshes only (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const GOLD := SmiteFx.GOLD
const CORE := SmiteFx.CORE
const AURA_R := 0.62           # m: the outer shell's radius (a skater is Rink.SKATER_R, 0.4)
const AURA_H := 2.3            # m tall: just over a heavy's head (Match.body_h 2.15)
const RING_R := 1.15           # m: the halo on the ice
const FADE_IN := 0.15          # s
const FADE_OUT := 0.3          # s at the end
const FLICKER := 0.5           # s before the end it flickers
const FLASH_TIME := 0.3
const MOTES := 14
const MOTE_RISE := 1.1         # s for a mote to rise from the ice over his head

var _outer: MeshInstance3D
var _inner: MeshInstance3D
var _ring: MeshInstance3D
var _flash: MeshInstance3D
var _light: OmniLight3D
var _motes: Array = []         # [node, angle, radius, phase]


## Builds the pieces; `seed_id` keeps each Paladin's motes the same every time (the skater's id).
func build(seed_id: int) -> void:
	name = "HolyFx"
	_outer = _cyl("Aura", AURA_R, GOLD)
	_inner = _cyl("AuraCore", AURA_R * 0.72, CORE)
	_ring = MeshInstance3D.new()
	_ring.name = "Halo"
	var tm := TorusMesh.new()
	tm.inner_radius = RING_R - 0.07
	tm.outer_radius = RING_R + 0.07
	tm.rings = 48
	tm.ring_segments = 8
	_ring.mesh = tm
	_ring.material_override = _mat(GOLD.lightened(0.2))
	add_child(_ring)
	_flash = MeshInstance3D.new()
	_flash.name = "Flash"
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 16
	sp.rings = 8
	_flash.mesh = sp
	_flash.material_override = _mat(CORE)
	add_child(_flash)
	_light = OmniLight3D.new()
	_light.name = "HolyLight"
	_light.light_color = GOLD
	_light.omni_range = 4.5
	add_child(_light)
	var rng := RandomNumberGenerator.new()
	rng.seed = 16161 + seed_id * 7717
	for i in MOTES:
		var mi := MeshInstance3D.new()
		mi.name = "Mote%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.12, 0.04)
		mi.mesh = bm
		mi.material_override = _mat(GOLD.lightened(0.35))
		add_child(mi)
		_motes.append([mi, rng.randf() * TAU, rng.randf_range(0.45, 0.85), rng.randf()])


## How bright it is `t` s in (0..1): up over FADE_IN, flickering over the last FLICKER, out over the last FADE_OUT.
static func strength(t: float) -> float:
	var k := clampf(t / FADE_IN, 0.0, 1.0)
	var left := Match.HOLY_TIME - t
	if left < FADE_OUT:
		k *= clampf(left / FADE_OUT, 0.0, 1.0)
	if left < FLICKER:
		k *= 0.65 + 0.35 * cos(t * 40.0)
	return k


## Each frame: `s` the Paladin (holy_t >= 0), `owner_xf` the owner view's transform this frame (this node sits in that
## frame, so everything is placed from the world back into it).
func update(s: Skater, owner_xf: Transform3D) -> void:
	var t := maxf(s.holy_t, 0.0)
	var inv := owner_xf.affine_inverse()
	var at := Vector3(s.pos.x, 0.0, s.pos.z)
	var k := strength(t)
	var breathe := 1.0 + 0.06 * sin(t * 7.0)
	for pair in [[_outer, 1.0, 0.18], [_inner, 0.9, 0.14]]:
		var n: MeshInstance3D = pair[0]
		var h := AURA_H * float(pair[1])
		n.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(breathe, h, breathe)), at + Vector3(0.0, h * 0.5, 0.0))
		_set_alpha(n, float(pair[2]) * k)
	_ring.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(breathe, 0.15, breathe)), at + Vector3(0.0, 0.02, 0.0))
	_set_alpha(_ring, 0.85 * k)
	var fk := clampf(1.0 - t / FLASH_TIME, 0.0, 1.0)
	var fr := 0.6 + 1.0 * (1.0 - fk)
	_flash.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(fr, fr * 1.4, fr) * maxf(fk, 0.01)), at + Vector3(0.0, 1.1, 0.0))
	_set_alpha(_flash, 0.7 * fk)
	_light.position = inv * (at + Vector3(0.0, 1.3, 0.0))
	_light.light_energy = 2.5 * k + 4.0 * fk
	for m in _motes:
		var mi: MeshInstance3D = m[0]
		var u := fmod(t / MOTE_RISE + float(m[3]), 1.0)
		var a := float(m[1]) + t * 1.2
		var r := float(m[2]) * (1.0 - 0.3 * u)
		var p := at + Vector3(cos(a) * r, 0.1 + u * AURA_H, sin(a) * r)
		mi.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(1.0 - u, 0.05)), p)
		_set_alpha(mi, k * sin(PI * u))


func _cyl(n: String, r: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.8
	cm.bottom_radius = r
	cm.height = 1.0
	cm.radial_segments = 20
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	mi.material_override = _mat(col)
	add_child(mi)
	return mi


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
