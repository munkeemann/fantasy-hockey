class_name PlayerCam
extends Camera3D
## One person's third-person camera: over the right shoulder of their skater, turned by their mouse or right stick.
## yaw / pitch are the person's aim and go straight onto the camera (no smoothing: aim must feel direct). The crosshair
## is the middle of the picture, so the aim ray (aim_dir from aim_from: Game copies it into Intent.aim / aim_from
## every tick) passes exactly through it. No aim help of any kind.
##
## The point the camera orbits glides after the skater (it skates: no snapping, no jitter), a little ahead of it along
## its velocity so you see where you're going. The boom pulls in when the boards would come between it and the skater,
## and stays above the ice.

const DIST := 4.6              # boom length, metres
const SHOULDER := 0.85         # boom starts this far right of the head...
const RISE := 0.55             # ...and this far above it (the skater sits low left, the aim point stays clear)
const HEAD := 1.55             # the point it orbits: this high over the ice
const PITCH_MIN := -0.8        # about -46 degrees: looking down
const PITCH_MAX := 0.62        # about 35 degrees up (lifted shots)
const PITCH_START := -0.16     # a little down: the crosshair on the ice some metres ahead
const BOOM_UP := 0.1           # looking up past this the boom swings down only BOOM_FOLLOW as fast as the view tilts,
const BOOM_FOLLOW := 0.45      # and it never takes the camera under CAM_MIN_UP: it comes in instead (no closer than
const CAM_MIN_UP := 0.9        # BOOM_MIN past the shoulder)
const BOOM_MIN := 1.4
const BOARD_GAP := 0.45        # keep this far inside the boards and glass
const FLOOR_GAP := 0.3
const FOLLOW := 9.0            # 1/s: how fast the orbit point catches up with the skater (exponential)
const MAX_LAG := 1.6           # never further behind than this (a big hit, a sprint)
const LEAD := 0.14             # s of velocity to look ahead ...
const LEAD_MAX := 1.4          # ... up to this far (m)
const LEAD_EASE := 3.0         # 1/s: the look-ahead eases in and out (turns don't swing the view)
const BOOM_OUT := 3.0          # 1/s: easing back out after a pull-in
const BOOM_STEP := 0.1
const SNAP := 6.0              # further than this from the skater (a faceoff line-up): jump there
const HFOV := 92.0             # horizontal field of view to aim for; vertical is kept within VFOV_MIN..VFOV_MAX
const VFOV_MIN := 42.0
const VFOV_MAX := 70.0

var skater_id := -1
var yaw := 0.0                 # 0 looks down +z; turning right lowers it
var pitch := PITCH_START       # up is positive
var pivot := Vector3.ZERO      # the smoothed orbit point
var lead := Vector3.ZERO       # the smoothed look-ahead
var reach := 99.0              # how far out along the boom the camera is (pulled in when blocked)
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var _first := true


func _ready() -> void:
	_rng.seed = 7919 + skater_id
	near = 0.08
	far = 400.0
	fit_aspect(16.0 / 9.0)


## Picks the vertical field of view for a screen (or split cell) of this width / height.
func fit_aspect(aspect: float) -> void:
	keep_aspect = Camera3D.KEEP_HEIGHT
	var v := rad_to_deg(2.0 * atan(tan(deg_to_rad(HFOV) * 0.5) / maxf(aspect, 0.1)))
	fov = clampf(v, VFOV_MIN, VFOV_MAX)


static func yaw_for_team(team: int) -> float:
	return 0.0 if Rink.attack_sign(team) > 0.0 else PI


## The aim's direction (yaw, pitch): through the crosshair.
func forward() -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))


## The camera's right and forward directions on the ice, for turning stick / WASD input into skating.
func ground_axes() -> Array[Vector3]:
	return [Vector3(-cos(yaw), 0.0, sin(yaw)), Vector3(sin(yaw), 0.0, cos(yaw))]


## The aim ray: through the crosshair (the middle of the picture), from the camera.
func aim_dir() -> Vector3:
	return forward()


func aim_from() -> Vector3:
	return global_position


## Turn by d radians: x to the right, y up.
func turn(d: Vector2) -> void:
	yaw = wrapf(yaw - d.x, -PI, PI)
	pitch = clampf(pitch + d.y, PITCH_MIN, PITCH_MAX)


func set_look(p_yaw: float, p_pitch: float) -> void:
	yaw = wrapf(p_yaw, -PI, PI)
	pitch = clampf(p_pitch, PITCH_MIN, PITCH_MAX)


## A faceoff: behind the skater, looking down the ice the way its team attacks; the next follow() jumps there.
func reset_behind(s: Skater) -> void:
	set_look(yaw_for_team(s.team), PITCH_START)
	_first = true
	lead = Vector3.ZERO
	reach = 99.0


func kick(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Move the camera with its skater (every rendered frame, after turning it). pos / vel: the skater's drawn position
## (interpolated between ticks) and velocity.
func follow(pos: Vector3, vel: Vector3, dt: float) -> void:
	var flat := Vector3(vel.x, 0.0, vel.z)
	var want_lead := (flat * LEAD).limit_length(LEAD_MAX)
	var target := Vector3(pos.x, HEAD, pos.z)
	if _first or pivot.distance_to(target) > SNAP:
		pivot = target
		lead = want_lead
		_first = false
	else:
		lead = lead.lerp(want_lead, 1.0 - exp(-LEAD_EASE * dt))
		pivot = pivot.lerp(target, 1.0 - exp(-FOLLOW * dt))
		if pivot.distance_to(target) > MAX_LAG:
			pivot = target + (pivot - target).normalized() * MAX_LAG
	place(dt)


## Puts the camera on its boom, looking along yaw / pitch. The boom runs from the orbit point out to the shoulder
## anchor, then DIST back from there; where the boards are in the way the camera comes in along it.
func place(dt: float) -> void:
	var f := forward()
	var bp := pitch if pitch <= BOOM_UP else BOOM_UP + (pitch - BOOM_UP) * BOOM_FOLLOW
	var back := Vector3(sin(yaw) * cos(bp), sin(bp), cos(yaw) * cos(bp))
	var right := Vector3(-cos(yaw), 0.0, sin(yaw))
	var head := pivot + lead
	var anchor := safe(head + right * SHOULDER + Vector3.UP * RISE)
	var s0 := head.distance_to(anchor)
	var total := s0 + DIST
	var free := total
	var t := BOOM_STEP
	while t <= total + 0.001:
		if not _boom_ok(head, anchor, back, t, s0, bp):
			var lo := maxf(t - BOOM_STEP, 0.0)
			var hi := t
			for i in 6:
				var mid := (lo + hi) * 0.5
				if _boom_ok(head, anchor, back, mid, s0, bp):
					lo = mid
				else:
					hi = mid
			free = lo
			break
		t += BOOM_STEP
	if free < reach or dt <= 0.0:
		reach = free
	else:
		reach = minf(lerpf(reach, free, 1.0 - exp(-BOOM_OUT * dt)), free)
	var p := _boom(head, anchor, back, reach)
	if _shake > 0.0:
		p += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake * 0.15
		_shake = maxf(_shake - dt * 3.0, 0.0)
	global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), safe(p))


func _boom_ok(head: Vector3, anchor: Vector3, back: Vector3, t: float, s0: float, bp: float) -> bool:
	var p := _boom(head, anchor, back, t)
	if not is_clear(p):
		return false
	return bp <= 0.0 or t <= s0 + BOOM_MIN or p.y >= CAM_MIN_UP


## The point t metres along the boom: head -> anchor, then back from the anchor along -back.
func _boom(head: Vector3, anchor: Vector3, back: Vector3, t: float) -> Vector3:
	var arm := anchor - head
	var s0 := arm.length()
	if t <= s0:
		return head + (arm / s0 * t if s0 > 0.0001 else Vector3.ZERO)
	return anchor - back * (t - s0)


## Inside the boards and glass with room to spare (or up over the glass), and off the ice.
static func is_clear(p: Vector3) -> bool:
	if p.y < FLOOR_GAP:
		return false
	return p.y > Rink.GLASS_H + 0.3 or Rink.board_sd(p) < -BOARD_GAP


## p moved into the clear (inside the boards, off the ice).
static func safe(p: Vector3) -> Vector3:
	var q := Vector3(p.x, maxf(p.y, FLOOR_GAP + 0.02), p.z)
	if q.y <= Rink.GLASS_H + 0.3:
		var d := Rink.board_sd(q) + BOARD_GAP + 0.02
		if d > 0.0:
			q += Rink.board_normal(q) * d
	return q
