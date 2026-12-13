class_name IceWallView
extends Node3D
## The Sorcerer's ice wall (#126; the owner's pick, look 2 of docs/concept/sorcerer_effects.jpg): a row of jagged ice
## spikes standing on cracks in the ice. A view piece of its own so another look can take its place: SkaterView builds
## one for a skater whose ability is "wall" and calls place() every frame with the caster's wall_* fields (Match: the
## wall stands WALL_LIFE s; its foot is WALL_HALF either side of its middle line, its spikes up to about WALL_H).
##
## Built along its own +x (the wall's length, -0.5..+0.5 of LEN, scaled to the wall's length), y up. It shoots up out
## of the ice over RISE s, stands, and in its last SHATTER s cracks apart: the spikes drop and tip outward as they melt
## into the ice. The cracks on the ice show from the rise to the end.

const LEN := 3.0               # m: built for Match.WALL_LEN, scaled along x to the wall's length
const SPIKES := 13             # big spikes along it, with small ones at their feet
const RISE := 0.14             # s: up out of the ice
const SHATTER := 0.22          # s: the break-up at the end
const ICE := Color(0.62, 0.84, 1.0, 0.82)
const ICE_DEEP := Color(0.32, 0.55, 0.9, 0.9)
const CRACK := Color(0.85, 0.95, 1.0, 0.9)

var _spikes: Array = []        # [node, its rest transform, which way it tips when it shatters]
var _cracks: Node3D


func _init() -> void:
	name = "IceWall"
	var rng := RandomNumberGenerator.new()
	rng.seed = 126
	var ice := _mat(ICE, 0.25)
	var deep := _mat(ICE_DEEP, 0.15)
	for k in SPIKES:
		var x := (float(k) + rng.randf_range(-0.3, 0.3)) / float(SPIKES - 1) - 0.5
		var h := rng.randf_range(0.7, 1.25) * (1.0 - 0.35 * pow(absf(x) * 2.0, 3.0))
		_spike(x * LEN, h, rng.randf_range(0.17, 0.26), rng, ice if k % 3 else deep)
		if rng.randf() < 0.8:
			_spike(x * LEN + rng.randf_range(-0.12, 0.12), h * rng.randf_range(0.35, 0.55), rng.randf_range(0.09, 0.14),
					rng, deep if k % 3 else ice)
	_cracks = Node3D.new()
	_cracks.name = "Cracks"
	add_child(_cracks)
	var cm := _mat(CRACK, 0.0)
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 18:
		var mi := MeshInstance3D.new()
		var q := BoxMesh.new()
		var l := rng.randf_range(0.35, 0.9)
		q.size = Vector3(l, 0.004, rng.randf_range(0.015, 0.03))
		mi.mesh = q
		mi.material_override = cm
		var at := Vector3(rng.randf_range(-0.55, 0.55) * LEN, 0.004, 0.0)
		var a := rng.randf_range(0.35, 1.25) * (1.0 if k % 2 else -1.0)
		var out := Vector3(cos(a), 0.0, sin(a)) * (0.2 + l * 0.5)
		mi.position = at + Vector3(out.x * 0.3, 0.0, out.z)
		mi.rotation = Vector3(0.0, -a, 0.0)
		_cracks.add_child(mi)


func _spike(x: float, h: float, r: float, rng: RandomNumberGenerator, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r * rng.randf_range(0.0, 0.12)
	c.bottom_radius = r
	c.height = h
	c.radial_segments = rng.randi_range(4, 5)
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	var lean := Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(0.0, TAU), rng.randf_range(-0.28, 0.28))
	var b := Basis.from_euler(lean)
	var t := Transform3D(b, Vector3(x, 0.0, rng.randf_range(-0.08, 0.08)) + b * Vector3(0.0, h * 0.5, 0.0))
	mi.transform = t
	add_child(mi)
	_spikes.append([mi, t, Vector3(rng.randf_range(-0.6, 0.6), 0.0, 1.0 if rng.randf() < 0.5 else -1.0)])


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = rough
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.6
	m.emission_enabled = true
	m.emission = Color(c.r, c.g, c.b) * 0.18
	return m


## Each frame: the wall `t` s after it rose, its middle at `mid` (on the ice), along `along` (unit), `length` m long,
## all in the parent's frame; t < 0 hides it.
func place(t: float, mid: Vector3, along: Vector3, length: float) -> void:
	visible = t >= 0.0
	if not visible:
		return
	var x := along.normalized()
	var z := x.cross(Vector3.UP)
	transform = Transform3D(Basis(x * (length / LEN), Vector3.UP, z), mid)
	var up := clampf(t / RISE, 0.0, 1.0)
	up = 1.0 - pow(1.0 - up, 3.0)
	var gone := clampf((t - (Match.WALL_LIFE - SHATTER)) / SHATTER, 0.0, 1.0)
	for sp in _spikes:
		var n: MeshInstance3D = sp[0]
		var rest: Transform3D = sp[1]
		var tip: Vector3 = sp[2]
		var b := rest.basis.scaled(Vector3(1.0, maxf(up * (1.0 - gone * 0.7), 0.02), 1.0))
		if gone > 0.0:
			b = Basis.from_euler(Vector3(tip.z * gone * 0.9, 0.0, tip.x * gone)) * b
		n.transform = Transform3D(b, Vector3(rest.origin.x, rest.origin.y * up * (1.0 - gone) - gone * 0.15, rest.origin.z))
	_cracks.scale = Vector3(1.0, 1.0, clampf(t / (RISE * 1.5), 0.05, 1.0))
