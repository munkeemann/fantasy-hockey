class_name GoalCam
extends Camera3D
## The goal camera (#434, the owner: "after scoring a goal, the camera zooms in on the shooter so we can see the
## celebration"). Right after a goal (not an own goal, not in practice) Game puts it full screen (SplitScreen.show_replay)
## until the replay starts: it eases in from where the person's camera was to a close-up of the scorer, a little from
## the front and side, the whole body in the picture, and follows them (their drawn copy, so it works the same on an
## online client) while they celebrate. Replay uses frame() too, for the pan to the scorer at the end of its replay.
## A view only: it never changes the sim.

const FOV := 50.0              # vertical, degrees
const EASE_IN := 0.9           # s from the person's camera to the close-up
const DIST := 4.0              # m out from the scorer: a body about 2 m tall fills half the picture
const HIGH := 1.5              # m over the ice
const AIM_UP := 1.0            # m: looks a little over the middle of the body (room for a stick held up)
const HIGH_DOWN := 2.6         # m over the ice while the scorer is down (the belly slide, the knee, #433): looking
const AIM_DOWN := 0.4          # down on them, over any skater between
const ANGLE := 0.65            # rad off the scorer's front (about 37 degrees): their face and a side
const DIR_FOLLOW := 2.5        # 1/s: how fast the picture turns with the way the scorer goes (a spin doesn't swing it)
const FOLLOW := 6.0            # 1/s: how fast the camera follows
const MOVING := 1.5            # m/s: faster than this the scorer's front is the way they go, slower the way they face
const IN_W := 0.8              # m: the camera stays this far inside the side boards ...
const IN_L := 1.8              # ... and the end boards

var active := false
var _t := 0.0
var _from := Transform3D.IDENTITY
var _from_fov := FOV
var _yaw := 0.0                # the way the scorer goes, smoothed (atan2(x, z), as Skater.facing)
var _side := 1.0
var _pos := Vector3.ZERO
var _aim := Vector3.ZERO


func _init() -> void:
	name = "GoalCam"
	fov = FOV
	near = 0.1
	far = 500.0


## The way a skater's front is: where they skate when moving, else where they face (flat, unit).
static func heading(s: Skater) -> Vector3:
	var v := Vector3(s.vel.x, 0.0, s.vel.z)
	if v.length() > MOVING:
		return v.normalized()
	return s.forward()


## Whether a skater is down on the ice celebrating (#433: on the belly once dived, or on one knee).
static func down(s: Skater) -> bool:
	return s.state == Skater.State.CELEBRATE and (s.cheer == Skater.CHEER_KNEE or (s.cheer == Skater.CHEER_SLIDE and s.cheer_t >= 0.0))


## Where a camera framing a skater at pos, going dir, goes ([place, the point it looks at]): DIST out, ANGLE round to
## `side` (+1 or -1) from their front, kept inside the boards; higher and looking lower while they're `low` (down()).
static func frame(pos: Vector3, dir: Vector3, side: float, low := false) -> Array:
	var off := dir.rotated(Vector3.UP, ANGLE * side)
	var at := pos + off * DIST
	at.x = clampf(at.x, -Rink.HALF_W + IN_W, Rink.HALF_W - IN_W)
	at.z = clampf(at.z, -Rink.HALF_L + IN_L, Rink.HALF_L - IN_L)
	at.y = HIGH_DOWN if low else HIGH
	return [at, Vector3(pos.x, AIM_DOWN if low else AIM_UP, pos.z)]


## Which side of the front to frame from: the one with more room before the boards (kept for the whole shot).
static func pick_side(pos: Vector3, dir: Vector3) -> float:
	var room := [0.0, 0.0]
	for i in 2:
		var at := pos + dir.rotated(Vector3.UP, ANGLE * (1.0 if i == 0 else -1.0)) * DIST
		room[i] = minf(Rink.HALF_W - absf(at.x), Rink.HALF_L - absf(at.z))
	return 1.0 if room[0] >= room[1] else -1.0


## Starts the shot: from `from` (the camera the person was looking through; null: straight to the close-up) to s.
func begin(from: Camera3D, s: Skater) -> void:
	active = true
	_t = 0.0 if from != null else EASE_IN
	var dir := heading(s)
	_yaw = atan2(dir.x, dir.z)
	_side = pick_side(s.pos, dir)
	var f := frame(s.pos, dir, _side, down(s))
	_pos = f[0]
	_aim = f[1]
	_from = from.global_transform if from != null else Transform3D(Basis.IDENTITY, _pos).looking_at(_aim, Vector3.UP)
	_from_fov = from.fov if from != null else FOV
	_place()


## dt seconds on, following s (the scorer's drawn copy).
func follow(s: Skater, dt: float) -> void:
	_t += dt
	var dir := heading(s)
	_yaw = lerp_angle(_yaw, atan2(dir.x, dir.z), 1.0 - exp(-DIR_FOLLOW * dt))
	var f := frame(s.pos, Vector3(sin(_yaw), 0.0, cos(_yaw)), _side, down(s))
	var k := 1.0 - exp(-FOLLOW * dt)
	_pos = _pos.lerp(f[0], k)
	_aim = _aim.lerp(f[1], k)
	_place()


func stop() -> void:
	active = false


func _place() -> void:
	var close := Transform3D(Basis.IDENTITY, _pos).looking_at(_aim, Vector3.UP)
	var e := smoothstep(0.0, EASE_IN, _t)
	if is_inside_tree():
		global_transform = _from.interpolate_with(close, e)
	else:
		transform = _from.interpolate_with(close, e)
	fov = lerpf(_from_fov, FOV, e)
