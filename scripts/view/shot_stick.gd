class_name ShotStick
extends RefCounted
## The snap and the wrist shot, drawn on the way the puck really goes (#443, Sean: "the stick should wind up to hit the puck
## from the direction the puck is actually going to go ... Basically the stick moves opposite to actually hit the puck").
## No clip: he skates on underneath, body and all, and the blade alone is drawn back from the puck, straight away from
## where the shot will go (Skater.shot_way), so on the forehand it goes back to his stick side and on the backhand the
## other way, across him. A snap has next to none of it, a wrist shot a little, hardly off the ice (Sean: "a wrist shot
## should not have much stick "windup" they won't raise the stick much, and for a snap it will be basically none"). Let go,
## the blade comes through where the puck was and out after it, low, and home to the carry. Past the GREAT band the
## slap's clip has him (SkaterView), squared up (Skater.square_up).
## The chest, the arms and the stick are laid by DekeHands.lay, as a deke's are. View only, from the skater's fields.

const SNAP_BACK := 0.05        # m the blade is drawn back from the puck by the end of a snap ...
const WRIST_BACK := 0.22       # ... and at the wrist shot's best (the GREAT band)
const WRIST_UP := 0.05         # m off the ice there (a snap's stays on it)
const HIT := 0.035             # s after the puck has gone: the blade is through where it was ...
const OUT := 0.13              # ... out after it (the follow-through) ...
const HOLD := 0.18             # ... held to here, then home by the end of Match.SHOOT_TIME
const REACH := {"snap": 0.34, "wrist": 0.52}     # m the blade follows the puck
const HIGH := {"snap": 0.06, "wrist": 0.20}      # m up it ends
const FADE := 0.07             # s in and out ...
const TO_SLAP := 0.15          # ... and into the slap's wind-up, as long as its clip takes to come in
const EASE := 14.0             # a second: the way drawn follows the aim this quickly
## The body (DekeHands.MOVES' numbers): wound up, and following through.
const BACK := {"shift": 0.03, "drop": 0.04, "spread": 0.02, "pitch": 6.0, "roll": 4.0, "head": 0.0, "nod": 0.0,
		"top_up": 0.0, "top_across": 0.0, "blade": 0.0}
const THROUGH := {"shift": 0.05, "drop": 0.03, "spread": 0.02, "pitch": 9.0, "roll": 6.0, "head": 0.0, "nod": -6.0,
		"top_up": 0.02, "top_across": 0.0, "blade": 0.0}

var weight := 0.0
var _rig: DekeHands
var _way := Vector3.ZERO       # the shot's, eased
var _along := 0.0              # m the blade is off the puck's spot along it (minus: drawn back)
var _up := 0.0
var _back := 0.0               # how far it was drawn as the puck went
var _body := {}


static func make(rig: DekeHands) -> ShotStick:
	if rig == null:
		return null
	var l := ShotStick.new()
	l._rig = rig
	return l


## How far back (x) and up (y), m, the blade is `t` s into the hold.
static func drawn(t: float) -> Vector2:
	if t <= Match.SNAP_T:
		return Vector2(SNAP_BACK * clampf(t / Match.SNAP_T, 0.0, 1.0), 0.0)
	var k := smoothstep(Match.SNAP_T, (Match.PERFECT[Match.WRIST] as Vector2).x, t)
	return Vector2(lerpf(SNAP_BACK, WRIST_BACK, k), WRIST_UP * k)


## How long he has held it, s: a bot holds no meter, it says how far through its wind-up it is.
static func held(s: Skater) -> float:
	if s.charge_t >= 0.0:
		return s.charge_t
	return clampf(s.charge, 0.0, 1.0) * (Match.SNAP_T if s.shot_kind == Match.SNAP else (Match.PERFECT[Match.WRIST] as Vector2).x)


## Winding up a snap or a wrist shot now?
static func winding(s: Skater) -> bool:
	return s.state == Skater.State.SKATE and s.has_puck and s.charge >= 0.0 and not s.square_up()


## A snap or a wrist shot just gone, its follow-through?
static func going(s: Skater) -> bool:
	return s.state == Skater.State.SHOOT and s.shot_kind in [Match.SNAP, Match.WRIST] and s.swing_t < 0.0 and s.whiff <= 0.0


static func wants(s: Skater) -> bool:
	return s.shot_way != Vector3.ZERO and (winding(s) or going(s))


## Every frame, after the clips and the dangles. Gives how much of him it has.
func apply(s: Skater, dt: float) -> float:
	var want := wants(s)
	if want:
		if weight <= 0.0 or _way == Vector3.ZERO:
			_way = s.shot_way
			_along = 0.0
			_up = 0.0
			_back = 0.0
		else:
			_way = _way.rotated(Vector3.UP, _way.signed_angle_to(s.shot_way, Vector3.UP) * clampf(dt * EASE, 0.0, 1.0)).normalized()
		if winding(s):
			var d := drawn(held(s))
			_along = -d.x
			_up = d.y
			_back = d.x
			_body = DekeHands._scaled(BACK, d.x / WRIST_BACK, 1.0)
		else:
			_through(s)
	var fade := TO_SLAP if not want and s.has_puck and s.square_up() else FADE
	weight = move_toward(weight, 1.0 if want else 0.0, dt / fade) if dt > 0.0 else (1.0 if want else 0.0)
	if weight <= 0.001:
		_way = Vector3.ZERO
		return 0.0
	var m := _rig._size
	# the hips and the dipped shoulder go to the side the blade is on
	var off := s.blade() - s.pos + _way * (_along * m)
	_body["side"] = 1.0 if off.dot(s.right()) * s.stick_side >= 0.0 else -1.0
	var at := s.blade() + _way * (_along * m)
	_rig.lay(s, _body, at, weight, _up * m, _way)
	return weight


## The swing: from drawn back through the puck's spot, out after it and home.
func _through(s: Skater) -> void:
	var t := s.state_t
	var kind := "snap" if s.shot_kind == Match.SNAP else "wrist"
	var reach: float = REACH[kind]
	var high: float = HIGH[kind]
	var k := 1.0
	if t < HIT:
		_along = lerpf(-_back, 0.06, t / HIT)
		_up = 0.0
		k = t / HIT * 0.3
	elif t < OUT:
		var u := sin((t - HIT) / (OUT - HIT) * PI * 0.5)
		_along = lerpf(0.06, reach, u)
		_up = high * u * u
		k = lerpf(0.3, 1.0, u)
	elif t > HOLD:
		k = 1.0 - smoothstep(HOLD, Match.SHOOT_TIME, t)
		_along = reach * k
		_up = high * k
	else:
		_along = reach
		_up = high
	_body = DekeHands._scaled(THROUGH, k * (1.0 if kind == "wrist" else 0.6), 1.0)
