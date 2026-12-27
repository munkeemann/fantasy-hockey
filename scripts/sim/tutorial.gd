class_name Tutorial
extends RefCounted
## The tutorial (#398, the owner: "can you set up a quick tutorial then? Just the basics for now. Skating, shooting,
## passing, checking, defense, faceoffs. should only be like 1 minute tops for each of them."). Six short lessons, each
## a practice match with a few goals ticked off as the person does the real thing: the sim's own rules decide every
## touch, check, block and draw; this only puts skaters and the puck where a lesson wants them, plays the dummies (no AI:
## they glide on a line, stand, shoot or pass when told) and reads the match's events. Game runs it round Match.step
## like the practice drills (begin, before_step, after_step) and shows card() on the HUD.
##   SKATING   no puck. Sprint (held, skating fast) SPRINT_NEED s, a hockey stop from STOP_FAST m/s down to a stop
##             STOP_NEED times, skating backwards BACK_NEED s.
##   SHOOTING  the puck on the stick just inside the blue line, back on it a moment after each shot ends: shots on net,
##             a wrist shot, a slap shot, one on net from within CLOSE m of the net.
##   PASSING   two teammates standing ahead: passes they take (A, the left stick's way), passes back the person takes.
##   CHECKING  in turn: a dummy gliding across to body check; the same dummy with the puck to stick check it loose; a
##             defender standing ahead to deke (X with the puck within Match.DEKE_BEAT_R: the sim's deke_beat).
##   DEFENSE   in turn: a carrier coming at the person's net to skate backwards in front of (the gap, GAP_NEED s); a
##             point shot at them to kneel and block (A held: the block event's kneel); a carrier to take the puck off.
##   FACEOFFS  draws at centre ice, the person the centre: won (X as the puck lands: NOW!), and one won back to the
##             defender (the left stick back). The other centre taps DUMMY_REACT s after the landing. Match.practice opens
##             a draw at once (nobody taps in practice), so it's off for the faceoff's ticks only.
## Goals are counted in any order within a stage; stages come in order (a goal's "stage"). Numbers, spots and words are
## Claude's (constants below).

enum Lesson { SKATING, SHOOTING, PASSING, CHECKING, DEFENSE, FACEOFFS }

const NAMES := ["Skating", "Shooting", "Passing", "Checking", "Defense", "Faceoffs"]
## One line a lesson for the menu. (Words in {}, here, in LINES and in _say's: the device in use, gamepad first, filled in
## where they are shown, UiText.by_device, #465.)
const ABOUT := [
	"Sprint, stop hard, and skate backwards.",
	"Aim with the crosshair; {tap, hold or fill {shoot}|tap or hold {shoot}} for snap, wrist and slap.",
	"{Point the left stick at|Hold {skate} toward} a teammate and pass. Take one back.",
	"Body check, knock the puck loose, and deke past a defender.",
	"Stay in front of a carrier, block a shot, and take the puck back.",
	"Tap the moment the puck lands to win the draw.",
]
## Two short lines a lesson, at the top of its card.
const LINES := [
	["Hold sprint to go fast; it uses stamina.", "Stop hard to turn on a dime. Skate backwards to face the play."],
	["The puck goes exactly where the crosshair is.", "Tap for a snap, hold for a wrist shot, fill it for a slap. Close in scores."],
	["Pass goes the way {the left stick points|you hold {skate}}.", "A pass to you is taken by your stick: just be there."],
	["Body check {where the left stick points|the way you hold {skate}}.", "Stick check to knock a puck loose. With the puck, deke past a defender."],
	["Skate backwards in front of a carrier: keep the gap.", "Hold pass without the puck to kneel and block a shot."],
	["The centre who taps first after the puck lands wins it.", "Too soon locks you out. {Left stick back|Holding {back}} sends it to your defender."],
]
## Each lesson's goals: id, the words, the controls rows it uses (UiText.CONTROLS names; "Shoot" is LT's row), how many
## (or seconds, unit "s"), and its stage.
const GOALS := [
	[{"id": "sprint", "text": "Sprint", "keys": ["Sprint"], "need": 2.0, "unit": "s", "stage": 0},
	 {"id": "stop", "text": "Hockey stop from full speed", "keys": ["Hockey stop"], "need": 2, "stage": 0},
	 {"id": "back", "text": "Skate backwards", "keys": ["Backwards (no puck)"], "need": 2.0, "unit": "s", "stage": 0}],
	[{"id": "on_net", "text": "Shoot on net", "keys": ["Aim", "Shoot"], "need": 2, "stage": 0},
	 {"id": "wrist", "text": "Wrist shot: hold, let go part way", "keys": ["Shoot"], "need": 1, "stage": 0},
	 {"id": "slap", "text": "Slap shot: hold it to the top", "keys": ["Shoot"], "need": 1, "stage": 0},
	 {"id": "close", "text": "Skate in close, shoot on net", "keys": ["Skate", "Shoot"], "need": 1, "stage": 0}],
	[{"id": "pass", "text": "Pass to a teammate", "keys": ["Skate", "Pass (hold) / Block"], "need": 3, "stage": 0},
	 {"id": "catch", "text": "Take a pass back", "keys": [], "need": 2, "stage": 0}],
	[{"id": "body", "text": "Body check the dummy", "keys": ["Body check"], "need": 2, "stage": 0},
	 {"id": "stick", "text": "Stick check the puck loose", "keys": ["Stick check / deke"], "need": 1, "stage": 1},
	 {"id": "deke", "text": "Deke past the defender, close to him", "keys": ["Stick check / deke"], "need": 1, "stage": 2}],
	[{"id": "gap", "text": "Skate backwards in front of the carrier", "keys": ["Backwards (no puck)"], "need": 2.0, "unit": "s",
	  "stage": 0},
	 {"id": "kneel", "text": "Kneel and block the shot", "keys": ["Pass (hold) / Block"], "need": 1, "stage": 1},
	 {"id": "take", "text": "Take the puck off the carrier", "keys": ["Body check", "Stick check / deke"], "need": 1, "stage": 2}],
	[{"id": "draw", "text": "Win the draw: tap as the puck lands", "keys": ["Stick check / deke"], "need": 2, "stage": 0},
	 {"id": "draw_back", "text": "Win it back to your defender", "keys": ["Skate", "Stick check / deke"], "need": 1, "stage": 0}],
]

const SPRINT_FAST := 4.0       # m/s: sprinting counts from this speed
const STOP_FAST := 5.5         # m/s: a hockey stop counts when it began at least this fast ...
const STOPPED := 1.2           # ... and got down to this
const BACK_FAST := 1.0         # m/s: skating backwards counts from this speed
const SHOT_FROM := Rink.BLUE_Z + 2.0   # SHOOTING: the person starts here (x 0), about 18 m out: too far to score much
const CLOSE := 8.0             # m from the middle of the net: "in close" (the slot)
const NEXT_PUCK := 0.8         # s after a shot (or a pass) is over the puck is back on the person's stick
const FLY_MAX := 3.0           # s: a shot or pass still going after this long is over
const SLOW := 0.8              # m/s: a loose puck slower than this has stopped
const RETURN_HOLD := 0.6       # s a teammate holds a pass before passing it back
const RETURN_POWER := 0.4
const MATES := [Vector2(-8.0, 6.0), Vector2(8.0, 6.0)]      # PASSING: the teammates (x, z up the ice from centre)
const GLIDE_Z := 2.0           # CHECKING: the gliding dummy's line, this far up the ice ...
const GLIDE_X := 7.0           # ... from x -7 to +7 and back ...
const GLIDE_MOVE := 0.35       # ... at this much of its stick
const DEFENDER_Z := 6.0        # CHECKING: the defender to deke, standing here (x 0)
const GAP_FROM := 10.0         # DEFENSE: the carrier starts this far up the ice, the person GAP_START in front of him
const GAP_START := 6.0
const GAP_MOVE := 0.4          # the carrier's stick, coming at the person's net
const GAP_MIN := 1.2           # m: in front of the carrier, between these ...
const GAP_MAX := 7.5
const GAP_SIDE := 3.0          # ... and within this across
const GAP_END := 12.0          # m from the goal line: the rush starts again
const BLOCK_AT := 6.0          # DEFENSE: the person this far out from their own goal line ...
const SHOOT_AT := 16.0         # ... the shooter this far
const WINDUP := 1.2            # s the shooter winds up
const BLOCK_POWER := 0.5
const TAKE_Z := -4.0           # DEFENSE: the carrier's line to take the puck from (in the person's half)
const TAKE_START := -12.0
const DUMMY_REACT := 0.6       # s after the landing the other centre taps
const NEXT_DRAW := 1.6         # s after a draw the next line-up
const RESET_LOOSE := 2.5       # s a loose puck nobody has lies before the stage starts again
const DONE_WAIT := 3.0         # s from the last goal to the next lesson (Game)

var lesson := Lesson.SKATING
var who := -1                  # the person's skater
var team := 0
var sg := 1.0                  # the way the person attacks
var have: Array = []           # each goal's count (or seconds)
var stage := 0                 # the stage on now
var on_ice: Array = []         # the other skaters (not goalies) this stage uses; Game benches the rest
var moved := 0                 # times the person was put somewhere new (Game: the camera behind them again)
var ticks := 0                 # goals' counts gone up (Game: a toast each)
var tick_text := ""            # the last one's words
var says := 0                  # hints given (Game: a toast each) ...
var say_text := ""             # ... the last one: words, with "%s" for say_row's button ...
var say_row := ""              # ... (a CONTROLS row; "" none)
var done := false
var done_t := 0.0
var t := 0.0                   # s in the stage's current state
var _state := ""               # the stage's own step: "", "fly", "wait", "windup", "hold" ...
var _stop_v := -1.0            # the speed a hockey stop began at (-1: not stopping)
var _carrier := -1             # the dummy with the puck (CHECKING 1, DEFENSE 0 and 2) ...
var _dummy := -1               # ... the dummy (CHECKING, DEFENSE: the other team's) ...
var _glide := 1.0              # ... its way along its line
var _mate_hold := {}           # PASSING: s each teammate has held the puck
var _loose_t := 0.0


func _init(p_lesson: int, person: int) -> void:
	lesson = p_lesson
	who = person
	for g in GOALS[lesson]:
		have.append(0.0)


## The spot (x across, z up the ice from centre) for the person's team.
func at(x: float, z: float) -> Vector3:
	return Vector3(x * sg, 0.0, z * sg)


func goal_index(id: String) -> int:
	for i in GOALS[lesson].size():
		if GOALS[lesson][i]["id"] == id:
			return i
	return -1


func goal_done(i: int) -> bool:
	return float(have[i]) >= float(GOALS[lesson][i]["need"]) - 0.0001


## Whether skater `id` is one the lesson uses (Game leaves it on the ice).
func uses(id: int) -> bool:
	return id in on_ice


func begin(m: Match) -> void:
	var p := m.skaters[who]
	team = p.team
	sg = Rink.attack_sign(team)
	var opp := m.team_skaters(1 - team)
	_dummy = opp[mini(1, opp.size() - 1)].id   # (the other team's middle skater: the medium in the usual line-up)
	m.phase = Match.Phase.PLAY
	m.phase_t = 0.0
	stage = 0
	_setup(m)


## The stage's skaters and puck where it wants them.
func _setup(m: Match) -> void:
	var p := m.skaters[who]
	t = 0.0
	_state = ""
	_loose_t = 0.0
	_carrier = -1
	on_ice.clear()
	if lesson == Lesson.FACEOFFS:
		for o in m.team_skaters(team):
			if o.id != who:
				on_ice.append(o.id)
		on_ice.append(m.centre(1 - team).id)
		_line_up(m)
		return
	m.phase = Match.Phase.PLAY
	m.phase_t = 0.0
	m.puck = Puck.new()
	match lesson:
		Lesson.SKATING:
			_place(p, at(0.0, -6.0), 0.0)
			m.puck.pos = Vector3((Rink.HALF_W - 3.0) * sg, m.puck.rest_y(), -(Rink.GOAL_Z - 3.0) * sg)   # in a corner, out of the way
		Lesson.SHOOTING:
			var from := at(0.0, SHOT_FROM)
			var to := Rink.target_goal(team) - from
			_place(p, from, atan2(to.x, to.z))
			m.fetch_puck(p)
		Lesson.PASSING:
			_place(p, at(0.0, -4.0), 0.0)
			var mates := m.team_skaters(team).filter(func(o: Skater) -> bool: return o.id != who)
			for k in mini(2, mates.size()):
				on_ice.append(mates[k].id)
				_put(mates[k], at(MATES[k].x, MATES[k].y), p.pos)
			m.fetch_puck(p)
		Lesson.CHECKING:
			on_ice.append(_dummy)
			var d := m.skaters[_dummy]
			match stage:
				0, 1:
					_place(p, at(0.0, -6.0), 0.0)
					_put(d, at(-GLIDE_X * _glide, GLIDE_Z), p.pos)
					if stage == 1:
						_carrier = _dummy
						m.fetch_puck(d)
					else:
						m.puck.pos = Vector3((Rink.HALF_W - 3.0) * sg, m.puck.rest_y(), -(Rink.GOAL_Z - 3.0) * sg)
				_:
					_place(p, at(0.0, -8.0), 0.0)
					_put(d, at(0.0, DEFENDER_Z), p.pos)
					m.fetch_puck(p)
		Lesson.DEFENSE:
			on_ice.append(_dummy)
			var d := m.skaters[_dummy]
			match stage:
				0:
					_place(p, at(0.0, GAP_FROM - GAP_START), 0.0)
					_put(d, at(0.0, GAP_FROM), p.pos)
					_carrier = _dummy
					m.fetch_puck(d)
				1:
					_place(p, at(0.0, -Rink.GOAL_Z + BLOCK_AT), 0.0)
					_put(d, at(0.0, -Rink.GOAL_Z + SHOOT_AT), Rink.own_goal(team))
					_carrier = _dummy
					m.fetch_puck(d)
					_state = "windup"
				_:
					_place(p, at(0.0, TAKE_START), 0.0)
					_put(d, at(-GLIDE_X * _glide, TAKE_Z), p.pos)
					_carrier = _dummy
					m.fetch_puck(d)
	_goalie_home(m, 1 - team)
	_goalie_home(m, team)


## The person onto `spot`, still, facing `yaw` (0: up the ice for team 0; turned round for the other).
func _place(p: Skater, spot: Vector3, yaw: float) -> void:
	p.pos = spot
	p.vel = Vector3.ZERO
	p.facing = yaw if lesson == Lesson.SHOOTING else (yaw if sg > 0.0 else yaw + PI)
	p.has_puck = false
	p.set_state(Skater.State.SKATE)
	p.stamina = 1.0
	moved += 1


## A dummy onto `spot`, still, facing `look`.
func _put(d: Skater, spot: Vector3, look: Vector3) -> void:
	d.pos = spot
	d.vel = Vector3.ZERO
	var to := look - spot
	d.facing = atan2(to.x, to.z)
	d.has_puck = false
	d.set_state(Skater.State.SKATE)
	d.no_pick = 1.0


func _goalie_home(m: Match, gt: int) -> void:
	var g := m.goalie(gt)
	var gs := Rink.attack_sign(gt)
	g.pos = Rink.own_goal(gt) + Vector3(0.0, 0.0, 0.6 * gs)
	g.vel = Vector3.ZERO
	g.facing = 0.0 if gs > 0.0 else PI
	g.has_puck = false
	g.hold_t = 0.0
	g.set_state(Skater.State.GOALIE)


## A faceoff at centre ice with the person taking it (the sim picks a team's medium: swapped in if it isn't them).
func _line_up(m: Match) -> void:
	m._line_up(Vector3.ZERO)
	var c := m.centre(team)
	if c.id != who:
		var p := m.skaters[who]
		var at_was := p.pos
		p.pos = c.pos
		c.pos = at_was
		m.draw_c[team] = who
	moved += 1


## Before the match's tick: the dummies' intents.
func before_step(m: Match, intents: Array) -> void:
	if lesson == Lesson.FACEOFFS:
		m.practice = m.phase != Match.Phase.FACEOFF   # (a real draw: in practice the puck is open at once)
		var oc := int(m.draw_c[1 - team])
		if m.phase == Match.Phase.FACEOFF and oc >= 0 and oc < intents.size() and m.draw_land_t >= DUMMY_REACT:
			var it := Intent.new()
			it.check = true
			intents[oc] = it
		return
	if lesson == Lesson.SKATING or (lesson == Lesson.CHECKING and stage == 0):
		m.skaters[who].no_pick = 0.5   # (no puck for them here: backwards and the body check are without it)
	for id in on_ice:
		var d := m.skaters[id]
		var it := Intent.new()
		intents[id] = it
		if d.out_of_play() or d.state != Skater.State.SKATE:
			continue
		match lesson:
			Lesson.PASSING:
				var k := on_ice.find(id)
				it.move = _home(d, at(MATES[k].x, MATES[k].y))
				d.no_pick = 0.0
				if d.has_puck and float(_mate_hold.get(id, 0.0)) >= RETURN_HOLD:
					var p := m.skaters[who]
					it.pass_held = true
					it.target = Vector3(p.blade().x, 0.0, p.blade().z)
					it.power = RETURN_POWER
			Lesson.CHECKING:
				d.no_pick = 1.0
				if stage == 2:
					it.move = _home(d, at(0.0, DEFENDER_Z))
				else:
					it.move = _glide_move(d, GLIDE_Z)
			Lesson.DEFENSE:
				d.no_pick = 1.0
				match stage:
					0:
						it.move = Vector3(0.0, 0.0, -sg) * GAP_MOVE if d.has_puck else Vector3.ZERO
					1:
						if d.has_puck and _state == "windup" and t >= WINDUP:
							var p := m.skaters[who]
							it.shoot = true
							it.target = Vector3(p.pos.x, 0.3, p.pos.z)   # (low, through the person's middle)
							it.power = BLOCK_POWER
							_state = "fly"
							t = 0.0
					_:
						it.move = _glide_move(d, TAKE_Z) if d.has_puck else Vector3.ZERO


## A dummy's stick back to `spot` (still once there).
func _home(d: Skater, spot: Vector3) -> Vector3:
	var to := spot - d.pos
	to.y = 0.0
	return Vector3.ZERO if to.length() < 0.5 else to.normalized() * clampf(to.length() / 3.0, 0.3, 1.0)


## A dummy gliding across the ice on its line `z`, x -GLIDE_X to +GLIDE_X and back.
func _glide_move(d: Skater, z: float) -> Vector3:
	var x := d.pos.x * sg
	if x > GLIDE_X:
		_glide = -1.0
	elif x < -GLIDE_X:
		_glide = 1.0
	var aim := at(x + 3.0 * _glide, z) - d.pos
	aim.y = 0.0
	return aim.normalized() * GLIDE_MOVE


## After the match's tick: what the person did, counted; the stage's own steps.
func after_step(m: Match, dt: float, intents: Array) -> void:
	if lesson == Lesson.FACEOFFS:
		m.practice = true
	t += dt
	if done:
		done_t += dt
		return
	var p := m.skaters[who]
	var it: Intent = intents[who] if who < intents.size() and intents[who] != null else Intent.new()
	if lesson != Lesson.FACEOFFS and m.phase == Match.Phase.FACEOFF:
		_setup(m)   # the sim lined everyone up (a whistle, a goal): the stage again
		return
	var ev := {}
	for e in m.events:
		var k := String(e["kind"])
		if int(e.get("who", -1)) == who:
			ev[k] = e
		elif k in ["receive", "pass", "shot"]:
			ev["other_" + k] = e
		if k in ["goal", "save", "cover", "whistle", "draw", "stick_hit", "steal"]:
			ev["any_" + k] = e
	match lesson:
		Lesson.SKATING:
			_skating(p, it, dt)
		Lesson.SHOOTING:
			_shooting(m, p, ev, dt)
		Lesson.PASSING:
			_passing(m, p, ev, dt)
		Lesson.CHECKING:
			_checking(m, p, ev, dt)
		Lesson.DEFENSE:
			_defense(m, p, it, ev, dt)
		Lesson.FACEOFFS:
			_faceoffs(m, ev)
	if not done and _stage_done():
		var all := true
		for i in have.size():
			all = all and goal_done(i)
		if all:
			done = true
			done_t = 0.0
		else:
			stage += 1
			_setup(m)


func _stage_done() -> bool:
	for i in have.size():
		if int(GOALS[lesson][i]["stage"]) == stage and not goal_done(i):
			return false
	return true


## A goal's count up (by `by`; seconds count quietly, a tick only when they're all there).
func _count(id: String, by: float = 1.0) -> void:
	var i := goal_index(id)
	if i < 0 or goal_done(i) or int(GOALS[lesson][i]["stage"]) != stage:
		return
	have[i] = minf(float(have[i]) + by, float(GOALS[lesson][i]["need"]))
	var g: Dictionary = GOALS[lesson][i]
	if g.get("unit", "") == "s":
		if goal_done(i):
			ticks += 1
			tick_text = String(g["text"]).to_upper() + ": DONE"
		return
	ticks += 1
	tick_text = "%s  %d / %d" % [String(g["text"]).get_slice(":", 0).to_upper(), int(have[i]), int(g["need"])]


func _say(text: String, row: String = "") -> void:
	says += 1
	say_text = text
	say_row = row


func _skating(p: Skater, it: Intent, dt: float) -> void:
	var v := Vector2(p.vel.x, p.vel.z).length()
	if it.sprint and v >= SPRINT_FAST and not p.backward:
		_count("sprint", dt)
	if p.backward and v >= BACK_FAST:
		_count("back", dt)
	if it.stop:
		if _stop_v < 0.0:
			_stop_v = v
			if v < STOP_FAST and goal_index("stop") >= 0 and not goal_done(goal_index("stop")):
				_say("GET UP TO SPEED FIRST: HOLD %s", "Sprint")
		elif _stop_v >= STOP_FAST and v <= STOPPED:
			_count("stop")
			_stop_v = 0.0   # (one a press)
	else:
		_stop_v = -1.0


func _shooting(m: Match, p: Skater, ev: Dictionary, dt: float) -> void:
	if ev.has("shot"):
		var e: Dictionary = ev["shot"]
		var on := bool(e.get("on_target", false))
		if on:
			_count("on_net")
			if Rink.target_goal(team).distance_to(Vector3(p.pos.x, 0.0, p.pos.z)) <= CLOSE:
				_count("close")
		match String(e.get("type", "")):
			Match.WRIST:
				_count("wrist")
			Match.SLAP:
				_count("slap")
		if not on:
			_say("WIDE: PUT THE CROSSHAIR ON THE NET")
		_state = "fly"
		t = 0.0
	_puck_back(m, p, ev, dt)


## After a shot or pass is over (in, saved, stopped, too long): the puck back on the person's stick a moment later.
func _puck_back(m: Match, p: Skater, ev: Dictionary, dt: float) -> void:
	match _state:
		"fly":
			var pk := m.puck
			if ev.has("any_goal") or ev.has("any_save") or ev.has("any_cover") or t >= FLY_MAX \
					or (pk.holder >= 0 and pk.holder != who) or (pk.holder < 0 and not pk.airborne() and pk.vel.length() < SLOW):
				_state = "wait"
				t = 0.0
		"wait":
			if t >= NEXT_PUCK:
				_state = ""   # (after a goal too: fetch_puck puts play back on at once)
				if not p.has_puck:
					m.fetch_puck(p)
		_:
			if not p.has_puck and m.puck.holder < 0 and m.phase == Match.Phase.PLAY:
				_loose_t += dt
				if _loose_t >= RESET_LOOSE:
					_loose_t = 0.0
					m.fetch_puck(p)
			else:
				_loose_t = 0.0


func _passing(m: Match, p: Skater, ev: Dictionary, dt: float) -> void:
	for id in on_ice:
		_mate_hold[id] = float(_mate_hold.get(id, 0.0)) + dt if m.skaters[id].has_puck else 0.0
	if ev.has("pass"):
		_state = "pass"
		t = 0.0
	if ev.has("other_receive") and int(ev["other_receive"]["who"]) in on_ice and _state == "pass":
		_count("pass")
		_state = "back"
		t = 0.0
	elif ev.has("receive") and _state == "back":
		_count("catch")
		_state = ""
	elif ev.has("other_pass") and int(ev["other_pass"]["who"]) in on_ice:
		_state = "back"
		t = 0.0
	match _state:
		"pass", "back":
			var pk := m.puck
			if t >= FLY_MAX or (pk.holder < 0 and not pk.airborne() and pk.vel.length() < SLOW and t > 0.3):
				if _state == "pass":
					_say("MISSED: {POINT THE LEFT STICK AT|HOLD {skate} TOWARD} HIM")
				_state = "wait"
				t = 0.0
		"wait":
			if t >= NEXT_PUCK:
				_state = ""
				if not p.has_puck:
					m.fetch_puck(p)
		_:
			if not p.has_puck and m.puck.holder < 0:
				_loose_t += dt
				if _loose_t >= RESET_LOOSE:
					_loose_t = 0.0
					m.fetch_puck(p)
			else:
				_loose_t = 0.0


func _checking(m: Match, p: Skater, ev: Dictionary, dt: float) -> void:
	var d := m.skaters[_dummy]
	match stage:
		0:
			if ev.has("check") and int(ev["check"].get("target", -1)) == _dummy:
				_count("body")
		1:
			var hit := (ev.has("stick_hit") and int(ev["stick_hit"].get("from", -1)) == _dummy) \
					or (ev.has("steal") and int(ev["steal"].get("from", -1)) == _dummy)
			if hit:
				_count("stick")
			elif not d.has_puck and m.puck.holder != who:
				_loose_t += dt
				if _loose_t >= RESET_LOOSE:
					_loose_t = 0.0
					m.fetch_puck(d)   # (knocked loose some other way: his again)
		_:
			if ev.has("deke_beat"):
				_count("deke")
				return
			var ahead := (p.pos.z - d.pos.z) * sg
			if ahead > 3.0 and p.has_puck:
				_say("DEKE (%s) AS YOU REACH HIM", "Stick check / deke")
				_setup(m)
			elif not p.has_puck:
				_loose_t += dt
				if _loose_t >= RESET_LOOSE:
					_setup(m)


func _defense(m: Match, p: Skater, it: Intent, ev: Dictionary, dt: float) -> void:
	var d := m.skaters[_dummy]
	match stage:
		0:
			var gap := (d.pos.z - p.pos.z) * sg
			if p.backward and d.has_puck and gap >= GAP_MIN and gap <= GAP_MAX and absf(d.pos.x - p.pos.x) <= GAP_SIDE:
				_count("gap", dt)
			var near_goal := (d.pos.z * sg) <= -(Rink.GOAL_Z - GAP_END)
			if near_goal or not d.has_puck:
				if near_goal:
					_say("HOLD %s AND STAY IN FRONT OF HIM", "Backwards (no puck)")
				_setup(m)
		1:
			if ev.has("block") and bool(ev["block"].get("kneel", false)):
				_count("kneel")
				return
			if _state == "fly":
				if ev.has("block"):
					_say("KNEEL FIRST: HOLD %s", "Pass (hold) / Block")
					_state = "wait"
					t = 0.0
				elif t >= 2.0 or ev.has("any_goal") or ev.has("any_save") or ev.has("any_cover"):
					_say("HOLD %s AS THE SHOT COMES", "Pass (hold) / Block")
					_state = "wait"
					t = 0.0
			elif _state == "wait" and t >= 1.2:
				_setup(m)
		_:
			if p.has_puck:
				_count("take")
				return
			if not d.has_puck and m.puck.holder < 0:
				_loose_t += dt
				if _loose_t >= RESET_LOOSE + 1.0:
					_setup(m)
			else:
				_loose_t = 0.0


func _faceoffs(m: Match, ev: Dictionary) -> void:
	if ev.has("any_draw"):
		var e: Dictionary = ev["any_draw"]
		if int(e.get("who", -1)) == who:
			_count("draw")
			if String(e.get("way", "")) == "back":
				_count("draw_back")
		elif int(e.get("who", -1)) >= 0:
			_say("TAP %s THE MOMENT IT LANDS", "Stick check / deke")
		_state = "next"
		t = 0.0
	elif ev.has("draw_jump"):
		_say("TOO SOON: WAIT FOR IT TO LAND")
	if _state == "next" and t >= NEXT_DRAW:
		_state = ""
		if not _stage_done():
			_line_up(m)


## The card on the HUD: {title, lesson, lines, goals: [{text, keys, have, need, unit, done, now}]}.
func card() -> Dictionary:
	var goals := []
	for i in GOALS[lesson].size():
		var g: Dictionary = GOALS[lesson][i]
		goals.append({"text": g["text"], "keys": g["keys"], "have": float(have[i]), "need": float(g["need"]),
				"unit": g.get("unit", ""), "done": goal_done(i), "now": int(g["stage"]) == stage and not goal_done(i)})
	return {"title": String(NAMES[lesson]).to_upper(), "lesson": lesson, "lines": LINES[lesson], "goals": goals}
