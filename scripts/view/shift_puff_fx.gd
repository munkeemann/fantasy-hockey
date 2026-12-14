class_name ShiftPuffFx
extends Node3D
## The Druid's shape shift, drawn (ticket 164): as he turns into his penguin, and back, a puff of leaves and feathers
## bursts out round him and drifts down while a soft green-white cloud swells and fades. A view piece of its own:
## SkaterView makes one while its skater's shift_t is showing (Match.SHIFT_FX) and drops it after; worked out from
## shift_t alone (so replays and online draw it). Meshes only, placed in the owner view's frame.

const LEAF := Color(0.36, 0.62, 0.2)
const LEAF_DARK := Color(0.2, 0.42, 0.12)
const FEATHER := Color(0.93, 0.94, 0.96)
const FEATHER_DARK := Color(0.2, 0.24, 0.34)
const CLOUD := Color(0.82, 0.95, 0.78)
const LEAVES := 14
const FEATHERS := 12
const MID := 0.85              # m: the burst's middle, about his chest
const OUT := 1.6               # m/s out (each bit a share of it)
const UP := 1.8                # m/s up at the start
const FALL := 3.2              # m/s/s down: they drift, not drop

var _bits: Array = []          # [node, way out (unit), speed share, spin axis, spin rate, size]
var _cloud: MeshInstance3D
var _cloud_mat: StandardMaterial3D


func build(seed_id: int) -> void:
	name = "ShiftPuffFx"
	var rng := RandomNumberGenerator.new()
	rng.seed = 9164 + seed_id * 577
	var mats := []
	for c in [LEAF, LEAF_DARK, FEATHER, FEATHER_DARK]:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9
		mats.append(m)
	for i in LEAVES + FEATHERS:
		var leaf := i < LEAVES
		var mi := MeshInstance3D.new()
		mi.name = ("Leaf%d" % i) if leaf else ("Feather%d" % i)
		if leaf:
			var pm := PrismMesh.new()
			pm.size = Vector3(0.11, 0.16, 0.012)      # a pointed leaf
			mi.mesh = pm
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.035, 0.17, 0.008)     # a long, thin feather
			mi.mesh = bm
		mi.material_override = mats[(0 if leaf else 2) + (1 if rng.randf() < 0.4 else 0)]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var a := rng.randf() * TAU
		var way := Vector3(cos(a), rng.randf_range(-0.2, 0.6), sin(a)).normalized()
		var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		_bits.append([mi, way, rng.randf_range(0.55, 1.0), axis, rng.randf_range(6.0, 14.0), rng.randf_range(0.8, 1.25)])
	_cloud_mat = StandardMaterial3D.new()
	_cloud_mat.albedo_color = CLOUD
	_cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cloud = MeshInstance3D.new()
	_cloud.name = "ShiftCloud"
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 12
	sp.rings = 6
	_cloud.mesh = sp
	_cloud.material_override = _cloud_mat
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cloud)


## Each frame: `s` the Druid (shift_t >= 0), `owner_xf` the owner view's transform this frame.
func update(s: Skater, owner_xf: Transform3D) -> void:
	var t := maxf(s.shift_t, 0.0)
	var inv := owner_xf.affine_inverse()
	var at := Vector3(s.pos.x, MID, s.pos.z)
	var k := clampf(1.0 - t / Match.SHIFT_FX, 0.0, 1.0)
	for b in _bits:
		var way: Vector3 = b[1]
		var v := OUT * float(b[2])
		var p := at + Vector3(way.x * v * t, way.y * v * t + UP * t - 0.5 * FALL * t * t, way.z * v * t)
		p.y = maxf(p.y, 0.02)
		var sc := float(b[5]) * clampf(k * 2.5, 0.01, 1.0)
		var bs := Basis(b[3], float(b[4]) * t).scaled(Vector3.ONE * sc)
		(b[0] as MeshInstance3D).transform = inv * Transform3D(bs, p)
	var r := 0.35 + 0.75 * sqrt(clampf(t / Match.SHIFT_FX, 0.0, 1.0))
	_cloud.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(r, r * 0.85, r)), at)
	var col := CLOUD
	col.a = 0.5 * k * k
	_cloud_mat.albedo_color = col
