class_name WaterSkin
extends Node3D
## The goalie's waterskin on top of the net (#533, the owner: "the goalie keeps it up there, and whenever someone scores a goal
## by shooting the puck high, the water skin goes flying into the air"): a goal that meets the netting in the upper half of the
## cage (HIGH) knocks it up, tumbling, its stopper out and its water flying; it comes down behind the net, hops, slides and
## lies there until the faceoff, when it is back on the net. A lower goal leaves it lying.
##
## A view only: ArenaMoments has one a net, and tells it of the goal. All of it is worked out as the goal goes in, and where it
## is is a function of the seconds since (pose), so the replay shows it again in slow motion and a client sees the same.
## The model: tools/rink/waterskin.py. Two small draws a net; two more (the drops, the shadow) while it is off it.

const HIGH := Rink.NET_H * 0.5     # m up the netting the puck has to meet it (12 bot matches: 13% of goals, all but a few of those over 1.1)
const AT := Vector2(0.9, 0.45)     # m from the middle of the net, and behind the goal line: where it lies ...
const TOP := Rink.NET_H + Rink.POST_R - 0.02     # ... on the netting's top, sunk in a little
const YAW := 0.6                   # rad its spout is turned from along the crossbar, toward the ice
const FALL := 9.8
const SIZE := 1.45              # drawn this much bigger than the model (0.9 m long): seen from the player's camera, as the hats
const UP := [2.8, 4.6]             # m it goes up over the net: by a puck of SPEED[0] m/s, and of SPEED[1]
const SPEED := [12.0, 30.0]
const BACK := [2.6, 3.3]           # m behind the goal line it lands (the cage ends at 1.3, the boards stand at 4.5)
const ASIDE := 0.9                 # m at most it goes sideways, away from where the puck went in
const TURNS := [2, 3]              # whole tumbles on the way
const HOP := 0.28                  # m it hops as it lands ...
const HOP_T := 2.0 * 0.239         # ... s (sqrt(2 HOP / FALL) up and the same down)
const SLIDE := 0.55                # m on along the ice ...
const SLIDE_T := 1.1               # ... s, the hop's too
const MIDDLE := Vector3(0.0, 0.15, 0.0)          # of the model: what it tumbles about
const SPOUT := Vector3(0.33, 0.246, 0.0)
const LIES := 0.3                  # s it lies there at least
const DROPS := 64
const SPILL := 0.75                # of its flight water comes out
const NEAR := 2.2                  # m from a camera: closer, it fades out

static var _body: Mesh
static var _cork: Mesh
static var _cork_at := SPOUT

var side := 1.0                # the net at +z or at -z
var t := -1.0                  # s since the goal that knocked it off, -1: it lies on the net
var up := 0.0                  # m over the ice its middle is now (the checks)
var _skin := MeshInstance3D.new()
var _stop := MeshInstance3D.new()
var _drops := MultiMeshInstance3D.new()
var _shade := MeshInstance3D.new()
var _hit_t := 0.0              # s after the goal the puck gets to the netting
var _a := Vector3.ZERO         # its middle: on the net ...
var _b := Vector3.ZERO         # ... and as it lands
var _v := 0.0                  # m/s up
var _air := 1.0                # s in the air
var _yaw := [0.0, 0.0]         # on the net, on the ice
var _axis := Vector3.RIGHT
var _turns := 2
var _cork_v := Vector3.ZERO
var _water: Array = []         # each drop: [when it leaves, where, how fast, how big]


func _init(p_side := 1.0) -> void:
	side = p_side
	name = "WaterSkin" + ("Plus" if side > 0.0 else "Minus")
	if _body == null:
		var model := (load("res://assets/rink/waterskin.glb") as PackedScene).instantiate()
		_body = (model.find_child("Skin") as MeshInstance3D).mesh
		var cork := model.find_child("Stopper") as MeshInstance3D
		_cork = cork.mesh
		_cork_at = cork.position
		model.free()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.62
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	mat.distance_fade_min_distance = 0.7
	mat.distance_fade_max_distance = NEAR
	_part(_skin, "Skin", _body, mat)
	_part(_stop, "Stopper", _cork, mat)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 6
	ball.rings = 3
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.75, 0.9, 1.0)
	water.roughness = 0.1
	water.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	water.distance_fade_min_distance = 0.7
	water.distance_fade_max_distance = NEAR
	water.emission_enabled = true          # (seen against the dark stands too)
	water.emission = Color(0.3, 0.42, 0.52)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = DROPS
	_drops.name = "Water"
	_drops.multimesh = mm
	_drops.material_override = water
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.custom_aabb = AABB(Vector3(-6.0, -1.0, side * Rink.GOAL_Z - 6.0), Vector3(12.0, 9.0, 12.0))
	add_child(_drops)
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.95, 0.8) * SIZE
	var dark := StandardMaterial3D.new()
	dark.albedo_texture = load("res://assets/rink/blob.png")
	dark.albedo_color = Color(0.1, 0.13, 0.22, 0.6)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.render_priority = -1
	_part(_shade, "Shadow", quad, dark)
	rest()


func _part(mi: MeshInstance3D, nm: String, mesh: Mesh, mat: Material) -> void:
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Would a puck that meets the netting at `hit` knock it off?
static func high(hit: Vector3) -> bool:
	return hit.y >= HIGH


## Back on the net.
func rest() -> void:
	t = -1.0
	_a = Vector3(AT.x * side, TOP, side * (Rink.GOAL_Z + AT.y)) + MIDDLE * SIZE
	_yaw[0] = PI - YAW if side > 0.0 else -YAW     # (the spout toward the middle of the net and out over the ice)
	pose(-1.0)


## A puck of `speed` m/s meets the netting at `hit`, `in_t` s after the goal.
func fly(hit: Vector3, speed: float, in_t: float) -> void:
	rest()
	var k := clampf(inverse_lerp(SPEED[0], SPEED[1], speed), 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(hit.x * 100.0) * 1000 + roundi(hit.y * 100.0)     # (the same goal, the same flight, on every PC)
	_hit_t = in_t
	_v = sqrt(2.0 * FALL * lerpf(UP[0], UP[1], k))
	_air = (_v + sqrt(_v * _v + 2.0 * FALL * (_a.y - MIDDLE.y * SIZE))) / FALL
	_b = Vector3(_a.x + clampf((_a.x - hit.x) * 0.5, -ASIDE, ASIDE), MIDDLE.y * SIZE,
			side * (Rink.GOAL_Z + lerpf(BACK[0], BACK[1], k)))
	_yaw[1] = _yaw[0] + rng.randf_range(-2.2, 2.2)
	_turns = TURNS[0] if k < 0.5 else TURNS[1]
	_axis = Vector3(side, 0.0, rng.randf_range(-0.6, 0.6)).normalized()
	_cork_v = Vector3(-signf(_a.x) * rng.randf_range(0.8, 1.4), _v * 0.8, side * 2.3)
	_water.clear()
	for i in DROPS:
		var at := _air * SPILL * (0.12 * i / 24.0 if i < 24 else float(i - 24) / (DROPS - 24))     # (a gush, then a trail)
		var q := _flight(at)
		var way := (_flight(at + 0.01).origin - q.origin) * 100.0
		_water.append([at, q * SPOUT, way * 0.75 + q.basis.x * rng.randf_range(0.4, 2.2)
				+ Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.9), rng.randf_range(-0.6, 0.6)), rng.randf_range(0.06, 0.14)])
	t = 0.0
	pose(0.0)


## A live frame, dt s on. on: the goal's pause (or the match's end) is still on. After it, back on the net, but never out of the
## air: a drill sets its next shot up sooner than it lands, and an online client can hear of the goal a tick before the pause.
func sync(dt: float, on: bool) -> void:
	if t < 0.0:
		return
	if not on and t > _hit_t + _air + LIES:
		rest()
		return
	t += dt
	pose(t)


## A frame of the goal's replay, `u` s from the goal (negative before it), dt real seconds on.
func replay(u: float, dt: float) -> void:
	if t >= 0.0:
		t += dt
		pose(u)


## Everything as it is `at` s after the goal.
func pose(at: float) -> void:
	var s := at - _hit_t if t >= 0.0 else -1.0
	var off := s > 0.0
	var q := _flight(s)
	_skin.transform = q
	up = (q * MIDDLE).y
	_stop.transform = q * Transform3D(Basis.IDENTITY, _cork_at) if not off else _cork_flight(s)
	_drops.visible = off and s < _air + 1.0
	if _drops.visible:
		for i in _water.size():
			_drops.multimesh.set_instance_transform(i, _drop(_water[i], s))
	_shade.visible = off and absf(q.origin.z) > Rink.GOAL_Z + Rink.NET_DEPTH and up < 2.5
	_shade.transform = Transform3D(Basis(Vector3.UP, _yaw[1]).scaled(Vector3.ONE * lerpf(1.0, 0.4, clampf(up / 2.5, 0.0, 1.0))),
			Vector3((q * MIDDLE).x, 0.012, (q * MIDDLE).z))


## The skin `s` s after the puck hit the netting under it.
func _flight(s: float) -> Transform3D:
	if s <= 0.0:
		return _about(_a, Basis(Vector3.UP, _yaw[0]))
	if s < _air:
		var k := s / _air
		var p := _a.lerp(_b, k)
		p.y = _a.y + _v * s - 0.5 * FALL * s * s
		return _about(p, Basis(_axis, TAU * _turns * k) * Basis(Vector3.UP, lerpf(_yaw[0], _yaw[1], k)))
	s -= _air
	var on := Vector3(_b.x - _a.x, 0.0, _b.z - _a.z).normalized() * SLIDE
	var p := _b + on * (1.0 - pow(1.0 - minf(s / SLIDE_T, 1.0), 2.0))
	var tilt := 0.0
	if s < HOP_T:
		p.y += 4.0 * HOP * (s / HOP_T) * (1.0 - s / HOP_T)
		tilt = 0.45 * sin(s / HOP_T * PI)
	return _about(p, Basis(_axis, tilt) * Basis(Vector3.UP, _yaw[1]))


static func _about(middle: Vector3, b: Basis) -> Transform3D:
	return Transform3D(b * SIZE, middle - b * MIDDLE * SIZE)


func _cork_flight(s: float) -> Transform3D:
	var from := _flight(0.0) * _cork_at
	var land := (_cork_v.y + sqrt(_cork_v.y * _cork_v.y + 2.0 * FALL * (from.y - 0.035 * SIZE))) / FALL
	var k := minf(s, land)
	return Transform3D(Basis(Vector3(0.3, 0.2, 0.9).normalized(), k * 11.0) * SIZE, from + _cork_v * k + Vector3.DOWN * 0.5 * FALL * k * k)


static func _drop(d: Array, s: float) -> Transform3D:
	var k := s - float(d[0])
	var v: Vector3 = d[2]
	var p: Vector3 = d[1] + v * k + Vector3.DOWN * 0.5 * FALL * k * k
	if k <= 0.0 or p.y < 0.0:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(p.x, -0.5, p.z))
	var big := float(d[3])
	var way := v + Vector3.DOWN * FALL * k        # drawn out along its way
	var y := way.normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK).normalized()
	return Transform3D(Basis(x * big, y * big * (1.0 + minf(way.length() * 0.12, 1.0)), x.cross(y) * big), p)
