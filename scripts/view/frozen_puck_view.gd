class_name FrozenPuckView
extends Node3D
## The Sorcerer's freeze (#159), as an ice flower (#257, the owner: "we need an animation for the puck being frozen in
## place by sorceress. use some meshy credits on that"; the owner's pick, look 2 of docs/concept/freeze_puck.jpg): crystal
## petals burst open out of the ice round the puck, snap shut over it into a glassy bud with the puck lifted inside,
## stand, shiver, and as it thaws spring open and break into shards. The spikes it replaced are in git history.
##
## PuckView builds one and calls place() every frame with Puck.frozen (s left; Match.FREEZE_TIME in all). All of it is
## worked out from that one number; only the break after the thaw runs on a clock of its own (BREAK s), where the flower
## stood, whatever the puck does next. `lift` (0 to 1) is how far PuckView raises and tips the drawn puck: a view only,
## the sim's puck never leaves the ice.
##
## The petal is Meshy's, bowed by tools/prep_ice_petal.py (1 m tall, its foot at the origin, its outer side +z); the frost
## on the ice is tools/make_ice_frost.py's.

const PETAL := "res://assets/fx/ice_petal.glb"
const FROST := "res://assets/fx/ice_frost.png"
const PETALS := 7
const TALL := 0.46             # m: a petal of the bud (the drawn puck is 18 cm across)
const FOOT := 0.125            # m from the middle to a petal's foot
const SEPALS := 7              # the small petals that stay splayed round the bud's foot
const SEPAL_TALL := 0.24
const GROW := 0.12             # s: up out of the ice, wide open
const SNAP := 0.24             # s: shut over the puck by now
const SETTLE := 0.38           # s: done ringing from the snap
const SHIVER := 0.45           # s left: it starts to shake and glow
const SPRING := 0.13           # s left: it springs open
const BREAK := 0.5             # s after the thaw: the petals fall away, the shards fly
const WIDE := 1.0              # rad a petal leans out, open...
const SHUT := -0.155           # ...and leans in, shut, its foot FOOT_IN from the middle
const FOOT_IN := 0.085
const FLAT := 1.45             # ...and lies, broken
const LIFT := 0.13             # m the drawn puck is raised inside the bud
const SHARDS := 18
const PUFFS := 26
const FROST_R := 0.75          # m: the frost's half-width
const ALPHA := 0.7             # the open petals...
const CLEAR := 0.34            # ...and the shut bud's, clear enough to see the puck through two of them
const ICE := Color(0.66, 0.88, 1.0)      # bluer than the rink's ice, to read on it from the player's camera

static var _mesh: Mesh
static var _tex: Texture2D

var lift := 0.0                # 0 on the ice, 1 raised in the bud (PuckView)
var _petals: Array = []        # [node, its way out (unit), size, how far behind the others it moves (s)]
var _sepals: Array = []        # [node, its way out, size]
var _shards: Array = []        # [node, velocity, spin axis, spin rad/s, size]
var _puffs: Array = []         # [node, its way out, speed, size]
var _ice: StandardMaterial3D
var _snow: StandardMaterial3D
var _frost: MeshInstance3D
var _frost_mat: StandardMaterial3D
var _spot := Vector3.ZERO     # where it stands on the ice
var _was := 0.0                # `left` last frame
var _broke := -1.0             # s since it thawed, -1 not breaking


func _init() -> void:
	name = "FrozenPuck"
	visible = false
	_load()
	var rng := RandomNumberGenerator.new()
	rng.seed = 257
	_ice = StandardMaterial3D.new()
	_ice.albedo_color = Color(ICE, ALPHA)
	_ice.albedo_texture = _tex
	_ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ice.roughness = 0.15
	_ice.metallic_specular = 0.9
	_ice.rim_enabled = true
	_ice.rim = 0.8
	_ice.emission_enabled = true
	_ice.emission = Color(0.35, 0.7, 1.0)
	_ice.emission_energy_multiplier = 0.25
	_snow = _plain(Color(0.97, 0.99, 1.0, 0.95))
	for k in PETALS:
		var a := TAU * (float(k) + rng.randf_range(-0.12, 0.12)) / float(PETALS)
		_petals.append([_piece(_mesh, _ice, "Petal"), Vector3(sin(a), 0.0, cos(a)),
				TALL * rng.randf_range(0.9, 1.08), rng.randf_range(0.0, 0.03)])
	for k in SEPALS:
		var a := TAU * (float(k) + 0.5 + rng.randf_range(-0.2, 0.2)) / float(SEPALS)
		_sepals.append([_piece(_mesh, _ice, "Sepal"), Vector3(sin(a), 0.0, cos(a)), SEPAL_TALL * rng.randf_range(0.75, 1.15)])
	for k in SHARDS:
		var a := rng.randf_range(0.0, TAU)
		var v := Vector3(sin(a), 0.0, cos(a)) * rng.randf_range(0.7, 2.2) + Vector3.UP * rng.randf_range(1.2, 2.9)
		_shards.append([_piece(_mesh, _ice, "Shard"), v, Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), 0.3).normalized(),
				rng.randf_range(6.0, 16.0), rng.randf_range(0.07, 0.15)])
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 10
	ball.rings = 5
	for k in PUFFS:
		var a := TAU * (float(k) + rng.randf_range(-0.3, 0.3)) / float(PUFFS)
		_puffs.append([_piece(ball, _snow, "Snow"), Vector3(sin(a), 0.0, cos(a)), rng.randf_range(0.7, 1.2), rng.randf_range(0.012, 0.032)])
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * FROST_R * 2.0
	_frost_mat = _plain(Color(0.62, 0.84, 1.0))
	if ResourceLoader.exists(FROST):
		_frost_mat.albedo_texture = load(FROST)
	_frost = _piece(q, _frost_mat, "Frost")


static func _load() -> void:
	if _mesh != null:
		return
	if ResourceLoader.exists(PETAL):
		var root: Node = (load(PETAL) as PackedScene).instantiate()
		var found := root.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			_mesh = (found[0] as MeshInstance3D).mesh
			var m := _mesh.surface_get_material(0) as BaseMaterial3D
			_tex = m.albedo_texture if m != null else null
		root.free()
	if _mesh == null:          # not imported yet: a plain crystal
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.2
		c.radial_segments = 5
		_mesh = c


func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _piece(mesh: Mesh, mat: Material, n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi, true)
	return mi


## Each frame: `left` s of the freeze to go (Puck.frozen), the puck at `puck` (the rink's frame, as PuckView is
## placed), `dt` s since the last. It stands where the puck froze, also while it breaks and the puck is off again (not
## top_level: the pictures' GLB can't carry that).
func place(left: float, puck: Vector3, dt: float) -> void:
	if left > 0.0:
		_broke = -1.0
		_spot = Vector3(puck.x, 0.0, puck.z)
	elif _was > 0.0 and (_was < SPRING or (puck.y < 0.1 and Vector2(puck.x - _spot.x, puck.z - _spot.z).length() < 0.6)):
		_broke = 0.0           # thawed, or cut short where it stands (#301: she was floored; a faceoff's new puck just goes)
	elif _broke >= 0.0:
		_broke += dt
	_was = left
	position = _spot - puck
	visible = left > 0.0 or (_broke >= 0.0 and _broke < BREAK)
	if not visible:
		_broke = -1.0
		lift = 0.0
		return
	if left > 0.0:
		_stand(Match.FREEZE_TIME - left, left)
	else:
		_break(_broke)


## `t` s into the freeze, `left` to go.
func _stand(t: float, left: float) -> void:
	var up := _out(t / GROW)
	var spring := _out(1.0 - left / SPRING)
	var shake := clampf(1.0 - left / SHIVER, 0.0, 1.0)
	var shut_all := smoothstep(GROW, SNAP, t) * (1.0 - spring)
	for k in _petals.size():
		var p: Array = _petals[k]
		var pt: float = maxf(t - float(p[3]), 0.0)
		var shut := clampf((pt - GROW * 0.8) / (SNAP - GROW * 0.8), 0.0, 1.0)
		var lean := lerpf(WIDE, SHUT, shut * shut)                    # speeds up all the way: it snaps
		if pt > SNAP and pt < SETTLE:                                 # and rings a little
			lean += sin((pt - SNAP) / (SETTLE - SNAP) * TAU) * 0.07 * (1.0 - (pt - SNAP) / (SETTLE - SNAP))
		lean += sin(t * 75.0 + float(k) * 2.1) * 0.035 * shake
		_pose(p[0], p[1], lerpf(lerpf(FOOT, FOOT_IN, shut), FOOT, spring), lerpf(lean, WIDE * 0.85, spring), float(p[2]) * up)
	for s in _sepals:
		_pose(s[0], s[1], FOOT * 0.95, 1.12, float(s[2]) * up)
	_still(_shards)
	_throw_snow(t / 0.4, 0.2)
	_ice.albedo_color.a = lerpf(ALPHA, CLEAR, shut_all)
	var flash := clampf(1.0 - absf(t - SNAP) / 0.12, 0.0, 1.0)        # a glint as it shuts; a glow as it goes
	_ice.emission_energy_multiplier = 0.25 + 0.7 * flash + 0.6 * shake * (0.6 + 0.4 * sin(t * 40.0))
	_frost.position = Vector3(0.0, 0.006, 0.0)
	_frost.scale = Vector3.ONE * maxf(_out(t / 0.35), 0.02)
	_frost_mat.albedo_color.a = 1.0
	lift = smoothstep(GROW * 0.5, SNAP, t) * (1.0 - smoothstep(0.0, 1.0, 1.0 - left / SPRING))


## `t` s after the thaw: the petals fall flat and go, the shards fly.
func _break(t: float) -> void:
	var k := t / BREAK
	for p in _petals:
		_pose(p[0], p[1], FOOT + 0.12 * _out(k), lerpf(WIDE * 0.85, FLAT, _out(k * 1.6)), float(p[2]) * (1.0 - k * k))
	for s in _sepals:
		_pose(s[0], s[1], FOOT * 0.95 + 0.1 * _out(k), lerpf(1.12, FLAT, k), float(s[2]) * (1.0 - k))
	for s in _shards:
		var v: Vector3 = s[1]
		var at := Vector3(v.x * 0.06, 0.15, v.z * 0.06) + v * t - Vector3.UP * 4.9 * t * t
		at.y = maxf(at.y, 0.02)
		var b := Basis(s[2] as Vector3, float(s[3]) * t)
		(s[0] as Node3D).transform = Transform3D(b.scaled(Vector3.ONE * maxf(float(s[4]) * (1.0 - k * k), 0.0005)), at)
	_throw_snow(k, 0.1)
	_ice.albedo_color.a = ALPHA * (1.0 - k * k)
	_ice.emission_energy_multiplier = 0.25 + 0.6 * (1.0 - k)
	_frost_mat.albedo_color.a = 1.0 - k
	lift = 0.0


## Snow kicked up round the foot: `k` 0 to 1 through it, from `r` m out.
func _throw_snow(k: float, r: float) -> void:
	var kk := clampf(k, 0.0, 1.0)
	for p in _puffs:
		var n: Node3D = p[0]
		n.position = (p[1] as Vector3) * (r + float(p[2]) * 0.4 * _out(kk)) + Vector3.UP * (0.02 + 0.5 * kk * (1.0 - kk))
		n.scale = Vector3.ONE * maxf(float(p[3]) * sin(PI * minf(kk * 0.9 + 0.1, 1.0)), 0.0005)
	_snow.albedo_color.a = 0.95 * (1.0 - kk)


## A petal, its foot `r` m out along `out`, leaning `lean` rad outward, `tall` m.
func _pose(n: Node3D, out: Vector3, r: float, lean: float, tall: float) -> void:
	var b := Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.RIGHT, lean)
	n.transform = Transform3D(b * Basis.from_scale(Vector3.ONE * maxf(tall, 0.0005)), out * r - Vector3.UP * 0.015)


## Shrunk to nothing, not hidden: the pictures' GLB export can't carry hidden nodes.
func _still(list: Array) -> void:
	for s in list:
		(s[0] as Node3D).scale = Vector3.ONE * 0.0005


static func _out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)
