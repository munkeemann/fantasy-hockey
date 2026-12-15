class_name FrozenPuckView
extends Node3D
## The Sorcerer's freeze (#159; it took the place of #126's ice wall, and keeps its look: the owner's pick, look 2 of
## docs/concept/sorcerer_effects.jpg): the puck locked in a clump of jagged ice, a frosty patch and cracks on the ice
## round it. A view piece of its own so another look can take its place: PuckView builds one and calls place() every
## frame with Puck.frozen (s left; Match.FREEZE_TIME in all).
##
## Built round its own origin on the ice, y up. It bursts up over RISE s, stands, and in its last THAW s the spikes sink
## and tip outward as they melt, the frost fading with them.

const SPIKES := 9              # round the puck, leaning out, with small ones at their feet
const RING := 0.17             # m from the middle to a spike's foot (the drawn puck is 9 cm across its radius)
const RISE := 0.12             # s: up out of the ice
const THAW := 0.3              # s: the melt at the end
const ICE := Color(0.62, 0.84, 1.0, 0.82)
const ICE_DEEP := Color(0.32, 0.55, 0.9, 0.9)
const SHELL := Color(0.75, 0.9, 1.0, 0.42)
const FROST := Color(0.85, 0.95, 1.0, 0.55)
const CRACK := Color(0.85, 0.95, 1.0, 0.9)

var _spikes: Array = []        # [node, its rest transform, which way it tips as it melts]
var _shell: MeshInstance3D     # the glassy lump the puck sits in
var _frost: MeshInstance3D
var _frost_mat: StandardMaterial3D
var _cracks: Node3D


func _init() -> void:
	name = "FrozenPuck"
	var rng := RandomNumberGenerator.new()
	rng.seed = 159
	var ice := _mat(ICE, 0.25)
	var deep := _mat(ICE_DEEP, 0.15)
	for k in SPIKES:
		var a := TAU * (float(k) + rng.randf_range(-0.25, 0.25)) / float(SPIKES)
		var r := RING * rng.randf_range(0.85, 1.2)
		var h := rng.randf_range(0.2, 0.42)
		_spike(a, r, h, rng.randf_range(0.05, 0.08), rng, ice if k % 3 else deep)
		if rng.randf() < 0.7:
			_spike(a + rng.randf_range(-0.3, 0.3), r * rng.randf_range(1.2, 1.5), h * rng.randf_range(0.35, 0.55),
					rng.randf_range(0.03, 0.05), rng, deep if k % 3 else ice)
	# The lump: a squat glassy dome over the puck (it shows through).
	_shell = MeshInstance3D.new()
	_shell.name = "Shell"
	var sm := SphereMesh.new()
	sm.radius = 0.15
	sm.height = 0.16
	sm.is_hemisphere = true
	sm.radial_segments = 10
	sm.rings = 4
	_shell.mesh = sm
	_shell.material_override = _mat(SHELL, 0.05)
	add_child(_shell)
	# The frost: a pale patch on the ice under it all.
	_frost = MeshInstance3D.new()
	_frost.name = "Frost"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.003
	disc.radial_segments = 14
	_frost.mesh = disc
	_frost_mat = _mat(FROST, 0.6)
	_frost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_frost.material_override = _frost_mat
	_frost.position = Vector3(0.0, 0.003, 0.0)
	add_child(_frost)
	_cracks = Node3D.new()
	_cracks.name = "Cracks"
	add_child(_cracks)
	var cm := _mat(CRACK, 0.0)
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 10:
		var mi := MeshInstance3D.new()
		var q := BoxMesh.new()
		var l := rng.randf_range(0.25, 0.55)
		q.size = Vector3(l, 0.004, rng.randf_range(0.012, 0.022))
		mi.mesh = q
		mi.material_override = cm
		var a := TAU * (float(k) + rng.randf_range(-0.3, 0.3)) / 10.0
		var out := Vector3(cos(a), 0.0, sin(a))
		mi.position = out * (0.2 + l * 0.5) + Vector3(0.0, 0.005, 0.0)
		mi.rotation = Vector3(0.0, -a, 0.0)
		_cracks.add_child(mi)


## A spike at angle `a`, `r` from the middle, `h` tall and `w` wide at its foot, leaning out.
func _spike(a: float, r: float, h: float, w: float, rng: RandomNumberGenerator, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = w * rng.randf_range(0.0, 0.12)
	c.bottom_radius = w
	c.height = h
	c.radial_segments = rng.randi_range(4, 5)
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	var out := Vector3(cos(a), 0.0, sin(a))
	var lean := rng.randf_range(0.25, 0.55)
	# Tip outward: about the horizontal axis across `out`.
	var b := Basis(out.cross(Vector3.UP).normalized(), -lean) * Basis(Vector3.UP, rng.randf_range(0.0, TAU))
	var t := Transform3D(b, out * r + b * Vector3(0.0, h * 0.5, 0.0))
	mi.transform = t
	add_child(mi)
	_spikes.append([mi, t, out])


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


## Each frame: `left` s of the freeze to go (Puck.frozen; 0 hides it), its middle on the ice at `at` in the parent's
## frame.
func place(left: float, at: Vector3) -> void:
	visible = left > 0.0
	if not visible:
		return
	position = at
	var t := Match.FREEZE_TIME - left
	var up := clampf(t / RISE, 0.0, 1.0)
	up = 1.0 - pow(1.0 - up, 3.0)
	var gone := clampf(1.0 - left / THAW, 0.0, 1.0)
	for sp in _spikes:
		var n: MeshInstance3D = sp[0]
		var rest: Transform3D = sp[1]
		var out: Vector3 = sp[2]
		var b := rest.basis.scaled(Vector3(1.0, maxf(up * (1.0 - gone * 0.7), 0.02), 1.0))
		if gone > 0.0:
			b = Basis(out.cross(Vector3.UP).normalized(), -gone * 0.8) * b
		n.transform = Transform3D(b, Vector3(rest.origin.x, rest.origin.y * up * (1.0 - gone), rest.origin.z) + out * gone * 0.06)
	_shell.scale = Vector3.ONE * maxf(up * (1.0 - gone), 0.01)
	_frost.scale = Vector3(up, 1.0, up)
	_frost_mat.albedo_color.a = FROST.a * (1.0 - gone)
	_cracks.scale = Vector3.ONE * clampf(t / (RISE * 1.5), 0.05, 1.0)
	_cracks.visible = gone < 0.9
