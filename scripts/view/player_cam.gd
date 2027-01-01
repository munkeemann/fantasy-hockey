class_name PlayerCam
extends Camera3D
## One person's third-person camera: over the shoulder of their skater's stick side (#88, the owner: "if the skater is
## left handed, the camera should be over the left shoulder instead": `side`, from Skater.stick_side, the right shoulder
## for a right shot), turned by their mouse or right stick.
## yaw / pitch are the person's aim and go straight onto the camera (no smoothing: aim must feel direct). The crosshair
## is the middle of the picture, so the aim ray (aim_dir from aim_from: Game copies it into Intent.aim / aim_from
## every tick) passes exactly through it. No aim help of any kind.
##
## The point the camera orbits glides after the skater (it skates: no snapping, no jitter), a little ahead of it along
## its velocity so you see where you're going. The boom passes through the boards and glass (RinkView fades the stretch
## of wall between a camera outside and the ice: set_wall_fade); it only pulls in to stay above the ice and out of the
## stands (no further out than the walkway).
##
## Two helpers, both only turning yaw / pitch (the aim is still exactly the crosshair):
##   quick turn  (R3 / R or middle mouse) swings the view 180 degrees in QT_TIME with an ease in and out, turning
##               toward the shoulder the camera is over (to the right over the right shoulder, to the left over the left).
##   puck cam    (L3 / F) a toggle: the view glides onto the puck (or onto whoever carries it) by itself. Turning the
##               camera yourself takes over at once; TRACK_IDLE s after you let go it glides back onto the puck. It
##               leaves the view alone while you carry the puck yourself or the puck is right by you. Only its own
##               button switches it off (the owner: "puck cam should turn off when you press the button to activate
##               puck cam again"); a quick turn pauses it like the stick does, then it glides back.
##
## A hit is felt as a kick (#570: kick, answer): the picture tips about its own middle and the camera is pushed back along
## the way it looks, then both spring home within about a quarter of a second. Nothing else moves, so whatever the crosshair
## is on stays exactly under it all the while, and the aim ray (aim_from) is as if there were no kick.

const DIST := 5.4              # boom length, metres
const SHOULDER := 1.0          # boom starts this far to the side of the head (right, or left for a left shot: side)...
const RISE := 0.65             # ...and this far above it (the skater sits low on the other side, the aim point clear)
const HEAD := 1.55             # the point it orbits: this high over the ice
const PITCH_MIN := -0.8        # about -46 degrees: looking down
const PITCH_MAX := 0.62        # about 35 degrees up (lifted shots)
const PITCH_START := -0.16     # a little down: the crosshair on the ice some metres ahead
const BOOM_UP := 0.1           # looking up past this the boom swings down only BOOM_FOLLOW as fast as the view tilts,
const BOOM_FOLLOW := 0.45      # and it never takes the camera under CAM_MIN_UP: it comes in instead (no closer than
const CAM_MIN_UP := 0.9        # BOOM_MIN past the shoulder)
const BOOM_MIN := 1.4
const OUT_GAP := 0.45          # outside the rink the camera may go out over the walkway, but stays this far off the
                               # stands' parapet (RinkView.WALK from the boards' face)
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
const QT_TIME := 0.22          # s: a quick turn's half circle
const TRACK_YAW := 9.0         # 1/s: puck cam's glide onto the puck (exponential) ...
const TRACK_YAW_MAX := 6.0     # ... never faster than this, rad/s
const TRACK_PITCH := 5.0       # 1/s: pitch follows more gently ...
const TRACK_PITCH_MIN := -0.45 # ... and only within these (moderate: no staring at the ice or the sky)
const TRACK_PITCH_MAX := 0.15
const TRACK_NEAR := 2.0        # m: closer than this to the skater the puck cam lets go (puck at your feet) ...
const TRACK_FULL := 5.0        # ... and from here out it tracks at full strength
const TRACK_IDLE := 0.2        # s after the player stops turning the camera before puck cam takes over again
const TRACK_EASE := 0.4        # s to ease back in
const LOOK_EPS := 0.0005       # rad: any turn bigger than this in a frame counts as the player turning
# A person in goal (#103): a fixed camera behind and above their net looking up the ice (the goalie and the crease low
# in the picture, the slot and the points in it), sliding a little with the goalie side to side. It doesn't turn.
const G_BACK := 2.6            # m behind the goal line (inside the end boards, over the back of the net) ...
const G_UP := 5.2              # ... this high: the goalie's body clears the net's top in the picture
const G_PITCH := -0.52         # rad (about 30 degrees) down: the crease low in the picture, the points near the top
const G_SIDE := 0.45           # of the goalie's distance from the middle of its net the camera follows ...
const G_EASE := 4.0            # ... easing at this rate (1/s)
# The kick (#570), for an amount of 1 (the hardest in the game is 0.7): a spring, worked out exactly for any frame rate.
const KICK_TIP := 0.035        # rad the picture tips (2 degrees), the way the hit drives ...
const KICK_PUSH := 0.14        # m the camera is pushed back along the way it looks (below 0: in)
const KICK_HZ := 5.5           # swings a second ...
const KICK_DAMP := 0.42        # ... of critical damping: one small swing past, then still
const KICK_PEAK := 0.591       # how far that spring gets for its speed (times its rad/s)
const KICK_NAMES := ["Off", "Light", "Full"]      # Settings "cam_kick" 1-3 (#572) ...
const KICK_LEVELS := [0.0, 0.5, 1.0]               # ... and how much of every kick and punch that is
const SHOT_KICK := {"slap": 0.45, "one_timer": 0.5, "wrist": 0.22, "snap": 0.2, "wrap": 0.2}      # a person's own shot, at full power: pushed in, no tip

var skater_id := -1
var side := 1.0                # +1 over the right shoulder, -1 over the left: the skater's stick_side (#88)
var yaw := 0.0                 # 0 looks down +z; turning right lowers it
var pitch := PITCH_START       # up is positive
var pivot := Vector3.ZERO      # the smoothed orbit point
var lead := Vector3.ZERO       # the smoothed look-ahead
var reach := 99.0              # how far out along the boom the camera is (pulled in when blocked)
var struck := 0.0              # the next kick's side: +1 the hit drives to the right of the picture, -1 to the left, 0 not said
var _tip := Vector2.ZERO       # the kick's tip (rad) and how fast it goes ...
var _push := Vector2.ZERO      # ... and its push (m)
var _off := Vector3.ZERO       # where the push has the camera now, from where it aims
var _first := true
var puck_cam := false          # the toggle (Game flips it on L3 / F)
var _qt_t := -1.0              # time into a quick turn (< 0: none)
var _qt_dir := 1.0             # +1 turns to the right (yaw goes down), -1 to the left
var _manual := 0.0             # s left before puck cam resumes after the player turned the camera
var _track_w := 1.0            # 0..1: puck cam's strength, easing back in after the player let go
var goalie_team := -1          # #103: the team whose goalie this camera's person plays (the goalie camera), -1 a skater


func _ready() -> void:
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
	return global_position - _off


## Turn by d radians: x to the right, y up.
func turn(d: Vector2) -> void:
	yaw = wrapf(yaw - d.x, -PI, PI)
	pitch = clampf(pitch + d.y, PITCH_MIN, PITCH_MAX)


func set_look(p_yaw: float, p_pitch: float) -> void:
	yaw = wrapf(p_yaw, -PI, PI)
	pitch = clampf(p_pitch, PITCH_MIN, PITCH_MAX)


## Start a quick turn: half a circle in QT_TIME. Ignored while one is running. Puck cam stays on: it pauses for the
## turn and TRACK_IDLE s after, like after the player turned the camera, then glides back onto the puck. dir: +1 to the
## right, -1 to the left; 0 (the button) toward the camera's shoulder, so a left shot's turn is the mirror of a right's.
func quick_turn(dir: float = 0.0) -> void:
	if _qt_t >= 0.0:
		return
	if dir == 0.0:
		dir = side
	_qt_t = 0.0
	_qt_dir = 1.0 if dir >= 0.0 else -1.0
	_manual = QT_TIME + TRACK_IDLE
	_track_w = 0.0


func turning() -> bool:
	return _qt_t >= 0.0


func toggle_puck_cam() -> bool:
	puck_cam = not puck_cam
	_manual = 0.0
	_track_w = 0.0      # ease onto the puck, don't snap
	return puck_cam


static func _qt_ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## Every rendered frame, in place of turn(): the player's own turn d (radians, x right, y up), then a quick turn in
## progress, then puck cam towards `target` (the puck, or its carrier; null: nothing to track, e.g. you carry it).
func steer(d: Vector2, dt: float, target: Variant = null) -> void:
	if goalie_team >= 0:
		return   # the goalie camera doesn't turn (#103)
	turn(d)
	if absf(d.x) > LOOK_EPS or absf(d.y) > LOOK_EPS:
		_manual = TRACK_IDLE
		_track_w = 0.0
	else:
		_manual = maxf(_manual - dt, 0.0)
	if _qt_t >= 0.0:
		var t0 := _qt_t
		_qt_t += dt
		var step := PI * (_qt_ease(_qt_t / QT_TIME) - _qt_ease(t0 / QT_TIME))
		yaw = wrapf(yaw - step * _qt_dir, -PI, PI)
		if _qt_t >= QT_TIME:
			_qt_t = -1.0
		return
	if not puck_cam or target == null or _manual > 0.0 or dt <= 0.0:
		return
	_track_w = minf(_track_w + dt / TRACK_EASE, 1.0)
	var tp: Vector3 = target
	var flat := Vector2(tp.x - pivot.x, tp.z - pivot.z).length()
	var w := smoothstep(TRACK_NEAR, TRACK_FULL, flat) * _track_w
	if w <= 0.0:
		return
	var from := aim_from() if is_inside_tree() else pivot
	var to := tp - from
	var h := Vector2(to.x, to.z).length()
	if h < 0.01:
		return
	var want_yaw := atan2(to.x, to.z)
	var want_pitch := clampf(atan2(to.y, h), TRACK_PITCH_MIN, TRACK_PITCH_MAX)
	var dy := wrapf(want_yaw - yaw, -PI, PI)
	var step_y := clampf(dy * (1.0 - exp(-TRACK_YAW * dt)), -TRACK_YAW_MAX * dt, TRACK_YAW_MAX * dt) * w
	var step_p := (want_pitch - pitch) * (1.0 - exp(-TRACK_PITCH * dt)) * w
	set_look(yaw + step_y, pitch + step_p)


## Which shoulder: over the left for a left shot (stick_side < 0), else the right (#88).
func set_hand(stick_side: float) -> void:
	side = -1.0 if stick_side < 0.0 else 1.0


## The boom's start beside the head: SHOULDER to the camera's side, RISE up (yaw as now).
func shoulder_offset() -> Vector3:
	return Vector3(-cos(yaw), 0.0, sin(yaw)) * SHOULDER * side + Vector3.UP * RISE


## A faceoff: behind the skater, looking down the ice the way its team attacks; the next follow() jumps there.
func reset_behind(s: Skater, facing := false) -> void:
	set_hand(s.stick_side)
	# (facing, #378: the way the skater faces, the Shooting drill's shooter looking at the net from a spot off the middle)
	set_look(s.facing if facing else yaw_for_team(s.team), G_PITCH if goalie_team >= 0 else PITCH_START)
	_qt_t = -1.0
	_manual = 0.0
	_first = true
	_tip = Vector2.ZERO
	_push = Vector2.ZERO
	lead = Vector3.ZERO
	reach = 99.0


## Settings "cam_kick" as a strength (#572): 0 (Off), 0.5 (Light), 1 (Full).
static func kick_level() -> float:
	return float(KICK_LEVELS[clampi(int(Settings.val("cam_kick")) - 1, 0, KICK_LEVELS.size() - 1)])


## A jolt: `amount` 0..1 tips the picture and pushes the camera back (never more than the hardest one on now).
func kick(amount: float) -> void:
	var to := struck if struck != 0.0 else side
	struck = 0.0
	amount *= kick_level()
	_tip.y = _harder(_tip.y, -to * amount * KICK_TIP)
	_push.y = _harder(_push.y, amount * KICK_PUSH)


## Only the push, in along the way it looks and back: the person's own shot.
func punch(amount: float) -> void:
	_push.y = _harder(_push.y, -amount * kick_level() * KICK_PUSH)


static func _harder(speed: float, peak: float) -> float:
	var v := peak * TAU * KICK_HZ / KICK_PEAK
	return v if absf(v) > absf(speed) else speed


## What the people's cameras (skater id -> PlayerCam) do about a match event, beside SplitScreen.kick_near's for the big ones: a
## check that leaves him up is felt by the two in it, by how hard it was; a shot by the one who shot.
static func answer(e: Dictionary, cams: Dictionary, m: Match) -> void:
	var who := int(e.get("who", -1))
	match String(e.get("kind", "")):
		"shot":
			if cams.has(who):
				var how := "one_timer" if bool(e.get("one_timer", false)) else String(e.get("type", ""))
				(cams[who] as PlayerCam).punch(float(SHOT_KICK.get(how, 0.0)) * clampf(float(e.get("power", 0.0)), 0.0, 1.0))
		"check", "rebuff", "burst", "head_off", "pin":
			var target := int(e.get("target", -1))
			if who < 0 or target < 0 or who >= m.skaters.size() or target >= m.skaters.size():
				return
			var way := m.skaters[target].pos - m.skaters[who].pos
			var big := String(e.kind) != "check" or bool(e.get("down", false)) or String(e.get("tier", "")) in ["explode", "pin"]
			var force := clampf(float(e.get("force", Match.STUMBLE_AT)) / Match.KNOCKDOWN, 0.0, 1.0)
			for id in [who, target]:
				if cams.has(id):
					var pc := cams[id] as PlayerCam
					pc.struck = 1.0 if way.dot(pc.ground_axes()[0]) >= 0.0 else -1.0
					if not big or String(e.kind) == "rebuff":
						pc.kick(lerpf(0.12, 0.4, force) * (1.0 if id == target else 0.6))


## The kick's spring dt s on, then the camera put at `eye`, looking along yaw / pitch, as the kick has it.
func _stand(eye: Vector3, dt: float) -> void:
	_tip = spring(_tip, dt, KICK_HZ, KICK_DAMP)
	_push = spring(_push, dt, KICK_HZ, KICK_DAMP)
	_off = -forward() * _push.x
	if _push.x != 0.0 and goalie_team < 0 and not is_clear(eye + _off):
		var far := _off          # (by the stands or the ice: only as far as there is room)
		_off = Vector3.ZERO
		for i in 6:
			far *= 0.5
			if is_clear(eye + _off + far):
				_off += far
	global_transform = Transform3D(Basis.looking_at(forward(), Vector3.UP) * Basis(Vector3.BACK, _tip.x), eye + _off)


## A spring let go at x (x.x from home, x.y its speed), `dt` s later: exact, so the same at any frame rate. `hz`: its swings a
## second, `damp` (under 1): 1 never goes past home.
static func spring(x: Vector2, dt: float, hz: float, damp: float) -> Vector2:
	if dt <= 0.0 or x == Vector2.ZERO:
		return x
	var w := TAU * hz
	var d := damp * w
	var wd := w * sqrt(1.0 - damp * damp)
	var b := (x.y + d * x.x) / wd
	var e := exp(-d * dt)
	var c := cos(wd * dt)
	var s := sin(wd * dt)
	var out := Vector2(e * (x.x * c + b * s), e * ((b * wd - d * x.x) * c - (x.x * wd + d * b) * s))
	return out if absf(out.x) > 0.00002 or absf(out.y) > 0.002 else Vector2.ZERO


## Move the camera with its skater (every rendered frame, after turning it). pos / vel: the skater's drawn position
## (interpolated between ticks) and velocity.
func follow(pos: Vector3, vel: Vector3, dt: float) -> void:
	if goalie_team >= 0:
		_goalie_place(pos, dt)
		return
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
## anchor, then DIST back from there. It goes straight through the boards and glass; it comes in along it only to stay
## above the ice and out of the stands.
func place(dt: float) -> void:
	var bp := pitch if pitch <= BOOM_UP else BOOM_UP + (pitch - BOOM_UP) * BOOM_FOLLOW
	var back := Vector3(sin(yaw) * cos(bp), sin(bp), cos(yaw) * cos(bp))
	var head := pivot + lead
	var anchor := safe(head + shoulder_offset())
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
	_stand(safe(_boom(head, anchor, back, reach)), dt)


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


## How far out past the boards' face the camera may go (over the walkway, short of the stands).
static func out_limit() -> float:
	return RinkView.WALK - OUT_GAP


## Off the ice and short of the stands. The boards and glass don't count: the camera passes through them.
static func is_clear(p: Vector3) -> bool:
	if p.y < FLOOR_GAP:
		return false
	return Rink.board_sd(p) < out_limit()


## p moved into the clear (off the ice, back in from the stands).
static func safe(p: Vector3) -> Vector3:
	var q := Vector3(p.x, maxf(p.y, FLOOR_GAP + 0.02), p.z)
	var d := Rink.board_sd(q) - out_limit() + 0.02
	if d > 0.0:
		q += Rink.board_normal(q) * d
	return q


## The goalie camera (#103): behind and above the net of `goalie_team`, looking up the ice at G_PITCH, sliding G_SIDE of
## the goalie's way side to side (pos: the goalie's drawn position).
func _goalie_place(pos: Vector3, dt: float) -> void:
	var goal := Rink.own_goal(goalie_team)
	var out := Rink.attack_sign(goalie_team)
	var want_x := goal.x + (pos.x - goal.x) * G_SIDE
	if _first or dt <= 0.0:
		pivot = Vector3(want_x, 0.0, goal.z)
		_first = false
	else:
		pivot.x = lerpf(pivot.x, want_x, 1.0 - exp(-G_EASE * dt))
	yaw = yaw_for_team(goalie_team)
	pitch = G_PITCH
	_stand(Vector3(pivot.x, G_UP, goal.z - out * G_BACK), dt)
