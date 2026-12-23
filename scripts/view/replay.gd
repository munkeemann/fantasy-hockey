class_name Replay
extends Node3D
## The goal replay (#89, the owner: "for goals, add a brief replay with slow mo near the end").
##
## Every sim tick Game hands the match to record(): each skater's plain fields (as Game's drawn copies take them) and
## the puck's view fields go into a ring of KEEP ticks, written in place (no meshes, no new objects: a few hundred
## numbers a tick). A goal marks its tick (mark_goal). lead() seconds into the goal's pause (the GOAL! banner on the live
## ice first) Game starts the replay: the views are posed from the ring, from BEFORE seconds before the goal to AFTER
## seconds after it, at full speed until it eases down to SLOW (a third) for the last second, the puck going in, then
## back up to full speed for the scorer's celebration. A camera of its own (cam) watches from low on the side of the
## ice, a little up the rink from the net, following the puck, and moves in closer as it slows; once the puck is in it
## pans to the scorer and frames them as GoalCam does (#434, the owner: "the replay goes on a little longer, panning to
## the shooters celebration as well"). Nothing reruns the sim: the replay only reads what was recorded, and the
## recording goes on after the goal (also while the replay plays) until AFTER seconds of it are in.
##
## The sim's goal pause is GOAL_TIME + Match.goal_hold; Game sets goal_hold to hold() on the PC that steps the match
## (offline or hosting), so the faceoff comes TAIL seconds after the replay ends. A client's mirror is the host's, so
## its pause is the host's too; each PC replays its own recording through its own views.
##
## Also used by tools/match_shot.gd (--moment=replay) without a Game: setup, record, mark_goal, start, advance, pose.

const KEEP := 480              # ticks remembered (8 s): BEFORE + the longest celebration and some room
const BEFORE := 2.8            # s of play before the goal
const AFTER := 2.2             # s after it, a goal nobody celebrates (an own goal); a celebrated one: CHEER_TIME
## s from the goal until the scorer's celebration is over (by Skater.cheer; #436, the owner: "hold the replay until we see
## the player finish celebrating, and extend the replay for the same"): the live goal is held this long before the
## replay, and the replay runs on this long after the goal. The slide: Skater.SLIDE_RUN_MAX and its clip as built
## (3.25 s); the knee: its clip (3.0 s).
const CHEER_TIME := {Skater.CHEER_SLIDE: 4.8, Skater.CHEER_KNEE: 3.2}
const READY := 0.4             # s recorded after the goal before the replay may start (it records on while it plays)
const SLOW_AT := -0.5          # s before the goal: slow from here on (about the last second shown)
const EASE := 0.35             # s of play over which it eases from full speed down to SLOW
const SLOW := 0.3              # the slow motion's speed
const SLOW_END := 0.3          # s after the goal: back up to full speed from here (#434) ...
const EASE_UP := 0.4           # ... over this much play
const PAN_FROM := 0.3          # s after the goal the camera starts panning from the puck to the scorer (#434) ...
const PAN_TIME := 0.8          # ... over this much play
const LEAD := 1.2              # s of the live goal (GOAL!) before the replay starts; a celebrated one: CHEER_TIME
const TAIL := 0.3              # s of live ice after it before the faceoff line-up
const TELEPORT := 4.0          # m in one tick: a line-up, not skating (not slid there; a respawn never is, #131)
const FOV := 48.0
const CAM_FOLLOW := 5.0        # 1/s: how fast the camera's aim and place follow the puck

var cam: Camera3D
var active := false            # playing now
var pending := false           # a goal is recorded, its replay not started yet
var u := 0.0                   # where the replay is: seconds of play from the goal (negative before it)
var speed := 1.0               # its speed there (the views' animations step by dt * speed)
var _props: Array[String] = []
var _ring: Array = []          # KEEP slots, each [skater 0's values, ..., the puck's values]
var _n := 0                    # ticks recorded in all (the next one goes in slot _n % KEEP)
var _goal_at := -1             # the goal's tick (an index into _n's count)
var _from := 0.0               # the first u shown (BEFORE, or less when less was recorded)
var _net := Vector3.ZERO       # the net it went into
var _focus := Vector3.ZERO
var _cam_pos := Vector3.ZERO
var scorer := -1               # who scored the marked goal (an index in the skaters; -1 an own goal: no pan)
var cheer := 0                 # how they celebrate (Skater.cheer): how long the live goal and the replay last
var _scorer: Skater = null     # their drawn copy, as pose() left it
var _pan_yaw := 0.0            # the scorer's way, smoothed, and the side it frames them from (GoalCam)
var _pan_side := 0.0           # (0: not panning yet)


func _init() -> void:
	cam = Camera3D.new()
	cam.name = "ReplayCam"
	cam.fov = FOV
	cam.near = 0.1
	cam.far = 500.0
	add_child(cam)


## The Skater fields to record, in the order Game copies them.
func setup(props: Array[String]) -> void:
	_props = props
	reset()


## A new match: nothing recorded.
func reset() -> void:
	_ring.clear()
	_n = 0
	_goal_at = -1
	pending = false
	active = false


## The replay's length in real seconds (from its first frame to its last, BEFORE seconds of play shown).
static func length(how: int) -> float:
	var t := 0.0
	var x := -BEFORE
	var step := 1.0 / 240.0
	var end := after(how)
	while x < end:
		x += step * speed_at(x)
		t += step
	return t


## How much longer than Match.GOAL_TIME the goal pause must be for the live goal, the replay and the tail.
static func hold(how: int) -> float:
	return maxf(lead(how) + length(how) + TAIL - Match.GOAL_TIME, 0.0)


## How the match's last scorer celebrates (Skater.cheer; CHEER_TEAM for an own goal).
static func cheer_of(m: Match) -> int:
	return m.skaters[m.last_scorer].cheer if m.last_scorer >= 0 and m.last_scorer < m.skaters.size() else Skater.CHEER_TEAM


## The live goal before the replay, and the play after the goal in it, for that celebration (#436).
static func lead(how: int) -> float:
	return CHEER_TIME.get(how, LEAD)


static func after(how: int) -> float:
	return CHEER_TIME.get(how, AFTER)


## The replay's speed at x seconds of play from the goal: 1 until it eases down to SLOW by SLOW_AT, SLOW until
## SLOW_END, then easing back up to 1 by SLOW_END + EASE_UP (the celebration at full speed).
static func speed_at(x: float) -> float:
	var k := clampf((x - (SLOW_AT - EASE)) / EASE, 0.0, 1.0)
	var s := lerpf(1.0, SLOW, k * k * (3.0 - 2.0 * k))
	var j := clampf((x - SLOW_END) / EASE_UP, 0.0, 1.0)
	return lerpf(s, 1.0, j * j * (3.0 - 2.0 * j))


## After every sim tick (not while the replay plays: what it shows stays put).
func record(m: Match) -> void:
	if (active or pending) and recorded_all():   # (all of this goal: a late start, #300, keeps all of BEFORE)
		return
	var n := m.skaters.size()
	if _ring.is_empty():
		for k in KEEP:
			var slot := []
			for i in n:
				var vals := []
				vals.resize(_props.size())
				slot.append(vals)
			var pv := []
			pv.resize(6 + PuckView.MARKS.size())
			slot.append(pv)
			_ring.append(slot)
	var slot: Array = _ring[_n % KEEP]
	for s in m.skaters:
		var vals: Array = slot[s.id]
		for k in _props.size():
			vals[k] = s.get(_props[k])
	var p := m.puck
	var pv: Array = slot[n]
	pv[0] = p.pos
	pv[1] = p.vel
	pv[2] = p.spin
	pv[3] = p.holder
	pv[4] = p.last_team
	pv[5] = p.last_touch
	for k in PuckView.MARKS.size():
		pv[6 + k] = p.get(PuckView.MARKS[k])
	_n += 1


## Ticks recorded so far (one that comes now is recorded as this), and the one the replay is at (#484: the magic walls
## show their hits again by it).
func ticks() -> int:
	return _n


func at_tick() -> float:
	return float(_goal_at) + u * 60.0


## The tick just recorded scored (by `who`, an index in the skaters, -1 an own goal; `how` they celebrate): its replay waits for start().
func mark_goal(who: int = -1, how: int = 0) -> void:
	if _n <= 0:
		return
	scorer = who
	cheer = how
	_goal_at = _n - 1
	pending = true
	var pv: Array = _ring[_goal_at % KEEP][_ring[0].size() - 1]
	var at: Vector3 = pv[0]
	_net = Vector3(0.0, 0.0, signf(at.z) * Rink.GOAL_Z) if absf(at.z) > 0.1 else Vector3(0.0, 0.0, Rink.GOAL_Z)


## Whether the goal's replay can start: READY s recorded after the goal (the rest comes in while it plays).
func ready_to_start() -> bool:
	return pending and _goal_at >= 0 and _n - 1 >= _goal_at + roundi(READY * 60.0)


## Whether all after(cheer) s after the goal are recorded (then the recording stops until the replay is over).
func recorded_all() -> bool:
	return _goal_at >= 0 and _n - 1 >= _goal_at + roundi(after(cheer) * 60.0) + 1


## Starts the replay of the marked goal (from as far back as was recorded, up to BEFORE).
func start() -> void:
	pending = false
	if _goal_at < 0:
		return
	var oldest := maxi(_n - KEEP, 0)
	_from = maxf(-BEFORE, float(oldest - _goal_at) / 60.0)
	u = _from
	speed = speed_at(u)
	active = true
	_focus = Vector3.INF
	_scorer = null
	_pan_side = 0.0


## Ends it (time up, skipped, the pause over).
func stop() -> void:
	active = false
	pending = false


## dt real seconds on. False when it reached its end.
func advance(dt: float) -> bool:
	if not active:
		return false
	speed = speed_at(u)
	u += dt * speed
	if u >= after(cheer):
		u = after(cheer)
		return false   # (still active: the caller ends it, stop())
	return true


## Out of play in a recorded state (headless or exploded): its respawn is a jump, never slid (#131).
static func _out(state: int) -> bool:
	return state == Skater.State.HEADLESS or state == Skater.State.EXPLODED


## How far through it is, 0..1 (tools).
func progress() -> float:
	return clampf((u - _from) / maxf(after(cheer) - _from, 0.001), 0.0, 1.0)


## Poses the drawn skaters and puck (Game's copies) at the replay's moment, interpolated between its two ticks.
func pose(draw: Array, puck: Puck) -> void:
	var f := float(_goal_at) + u * 60.0
	var i0 := clampi(floori(f), maxi(_n - KEEP, 0), _n - 1)
	var i1 := mini(i0 + 1, _n - 1)
	var a := clampf(f - float(i0), 0.0, 1.0)
	var s0: Array = _ring[i0 % KEEP]
	var s1: Array = _ring[i1 % KEEP]
	var n := draw.size()
	var at_pos := _props.find("pos")
	var at_facing := _props.find("facing")
	var at_state := _props.find("state")
	var at_state_t := _props.find("state_t")
	var runs_down := [_props.find("storm_t"), _props.find("chill_t")]   # (#476: the blizzard is drawn from its clock)
	for i in n:
		var d: Skater = draw[i]
		var v0: Array = s0[i]
		var v1: Array = s1[i]
		for k in _props.size():
			d.set(_props[k], v0[k])
		var p0: Vector3 = v0[at_pos]
		var p1: Vector3 = v1[at_pos]
		var back := _out(int(v0[at_state])) and not _out(int(v1[at_state]))   # a respawn (#131): at its dot at once
		if p0.distance_to(p1) < TELEPORT and not back:
			d.pos = p0.lerp(p1, a)
			d.facing = lerp_angle(float(v0[at_facing]), float(v1[at_facing]), a)
			if int(v0[at_state]) == int(v1[at_state]) and float(v1[at_state_t]) >= float(v0[at_state_t]):
				d.state_t = lerpf(float(v0[at_state_t]), float(v1[at_state_t]), a)   # (slow motion: no stepped clips)
			for k: int in runs_down:
				if k >= 0 and float(v1[k]) > 0.0 and float(v1[k]) <= float(v0[k]):
					d.set(_props[k], lerpf(float(v0[k]), float(v1[k]), a))
	_scorer = draw[scorer] if scorer >= 0 and scorer < n else null
	var q0: Array = s0[n]
	var q1: Array = s1[n]
	puck.vel = q0[1]
	puck.spin = q0[2]
	puck.holder = q0[3]
	puck.last_team = q0[4]
	puck.last_touch = q0[5]
	for k in PuckView.MARKS.size():
		puck.set(PuckView.MARKS[k], q0[6 + k])
	var h := int(q0[3])
	if h >= 0 and h < n:
		puck.pos = (draw[h] as Skater).blade()
	elif (q0[0] as Vector3).distance_to(q1[0]) < TELEPORT:
		puck.pos = (q0[0] as Vector3).lerp(q1[0], a)
	else:
		puck.pos = q0[0]


## The camera, after pose(): low on the side of the ice a little up the rink from the net, looking at the puck (and,
## as it slows, the net too), in closer as it slows; after the goal, panning over to the scorer (#434). dt 0 puts it
## straight there.
func place_cam(puck_pos: Vector3, dt: float) -> void:
	var s := signf(_net.z) if _net.z != 0.0 else 1.0
	var slow := 1.0 if u > 0.0 else clampf((1.0 - speed) / (1.0 - SLOW), 0.0, 1.0)   # (stays in close after the goal)
	var aim := puck_pos.lerp(_net + Vector3(0.0, 0.7, 0.0), 0.3 * slow)
	aim.y = clampf(aim.y, 0.4, 1.6)
	var back := lerpf(8.0, 4.5, slow)          # up the rink from the play
	var side := lerpf(9.0, 5.5, slow)          # out to the side
	var high := lerpf(5.0, 2.3, slow)
	var want := Vector3(aim.x - side, high, aim.z - s * back)
	want.x = maxf(want.x, -Rink.HALF_W + 1.0)
	want.z = clampf(want.z, -Rink.HALF_L + 2.0, Rink.HALF_L - 2.0)
	var w := pan()
	if w > 0.0 and _scorer != null:
		var dir := GoalCam.heading(_scorer)
		if _pan_side == 0.0:
			_pan_yaw = atan2(dir.x, dir.z)
			_pan_side = GoalCam.pick_side(_scorer.pos, dir)
		else:
			_pan_yaw = lerp_angle(_pan_yaw, atan2(dir.x, dir.z), 1.0 - exp(-GoalCam.DIR_FOLLOW * maxf(dt, 0.0)))
		var f := GoalCam.frame(_scorer.pos, Vector3(sin(_pan_yaw), 0.0, cos(_pan_yaw)), _pan_side, GoalCam.down(_scorer))
		aim = aim.lerp(f[1], w)
		want = want.lerp(f[0], w)
	if dt <= 0.0 or _focus == Vector3.INF:
		_focus = aim
		_cam_pos = want
	else:
		var k := 1.0 - exp(-CAM_FOLLOW * dt)
		_focus = _focus.lerp(aim, k)
		_cam_pos = _cam_pos.lerp(want, k)
	cam.global_position = _cam_pos
	cam.look_at(_focus, Vector3.UP)


## How far the camera has panned from the puck to the scorer, 0..1 (0 for an own goal).
func pan() -> float:
	if scorer < 0:
		return 0.0
	var k := clampf((u - PAN_FROM) / PAN_TIME, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)
