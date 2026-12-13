class_name ThornsFx
extends Node3D
## The Druid's Thorns, drawn (#141): a stick check that touched her has its stick tangled, and for a moment a knot of
## thorny green tendrils flickers round the checker's blade. A view piece of its own: SkaterView makes one while its
## skater's thorn_t is showing (Match.THORNS_FX) and drops it after; worked out from thorn_t and thorn_at alone.
## Meshes only, placed in the owner view's frame.

const GLOW := Color(0.45, 1.0, 0.35)
const THORN := Color(0.14, 0.24, 0.07)
const SPIKES := 9
const CURLS := 3
const FLICKER := 22.0          # Hz the glow flickers at

var _spikes: Array = []        # [node, direction (unit), length]
var _curls: Array = []         # [node, tilt axis, phase]
var _flash: MeshInstance3D
var _glow_mat: StandardMaterial3D


func build(seed_id: int) -> void:
	name = "ThornsFx"
	var rng := RandomNumberGenerator.new()
	rng.seed = 7141 + seed_id * 911
	var thorn := StandardMaterial3D.new()
	thorn.albedo_color = THORN
	thorn.emission_enabled = true
	thorn.emission = GLOW * 0.4
	for i in SPIKES:
		var mi := MeshInstance3D.new()
		mi.name = "Thorn%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.025
		cm.height = 1.0
		cm.radial_segments = 5
		mi.mesh = cm
		mi.material_override = thorn
		add_child(mi)
		var a := TAU * float(i) / SPIKES + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), rng.randf_range(0.2, 0.9), sin(a)).normalized()
		_spikes.append([mi, d, rng.randf_range(0.14, 0.26)])
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = GLOW
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in CURLS:
		var mi := MeshInstance3D.new()
		mi.name = "Curl%d" % i
		var tm := TorusMesh.new()
		tm.inner_radius = 0.16
		tm.outer_radius = 0.2
		tm.rings = 16
		tm.ring_segments = 4
		mi.mesh = tm
		mi.material_override = _glow_mat
		add_child(mi)
		_curls.append([mi, Vector3(rng.randf_range(-1, 1), 0.3, rng.randf_range(-1, 1)).normalized(), rng.randf() * TAU])
	_flash = MeshInstance3D.new()
	_flash.name = "ThornFlash"
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 10
	sp.rings = 5
	_flash.mesh = sp
	_flash.material_override = _glow_mat
	add_child(_flash)


## Each frame: `s` the Druid (thorn_t >= 0), `owner_xf` the owner view's transform this frame.
func update(s: Skater, owner_xf: Transform3D) -> void:
	var t := maxf(s.thorn_t, 0.0)
	var inv := owner_xf.affine_inverse()
	var at := Vector3(s.thorn_at.x, 0.08, s.thorn_at.z)
	var k := clampf(1.0 - t / Match.THORNS_FX, 0.0, 1.0)
	var pop := clampf(t / 0.06, 0.05, 1.0)
	var flick := 0.55 + 0.45 * signf(sin(t * TAU * FLICKER))
	for sp in _spikes:
		var d: Vector3 = sp[1]
		var l: float = float(sp[2]) * pop * (0.4 + 0.6 * k)
		var side := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var b := Basis(side, d, side.cross(d)).orthonormalized().scaled_local(Vector3(1.0, maxf(l, 0.01), 1.0))
		(sp[0] as MeshInstance3D).transform = inv * Transform3D(b, at + d * l * 0.5)
	for c in _curls:
		var r := (0.6 + 0.6 * pop) * (0.5 + 0.5 * k)
		var b2 := Basis(c[1], float(c[2]) + t * 9.0).scaled(Vector3.ONE * maxf(r, 0.01))
		(c[0] as MeshInstance3D).transform = inv * Transform3D(b2, at + Vector3(0.0, 0.05, 0.0))
	var fr := 0.18 * maxf(k, 0.01)
	_flash.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(fr, fr * 0.7, fr)), at)
	var col := GLOW
	col.a = 0.85 * k * flick
	_glow_mat.albedo_color = col
