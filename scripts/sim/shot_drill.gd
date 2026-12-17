class_name ShotDrill
extends RefCounted
## Practice's shots (#35). The owner: "make a practice mode which is just shooting from a spot between the dots and you
## reset after each shot. In the practice mode also show the arc of the shot".
##
## In every practice it follows the person's shots: from the blade to where each one ended (in the net, saved, off the
## post or the boards, picked up, stopped) `arc` holds the puck's path, a point a tick, for the view to draw
## (scripts/view/shot_arc.gd), and `shots` / `goals` count them. With `resets` on (the Shooting drill) the person
## stands at the spot between the two faceoff dots in front of the net they attack, facing it, with the puck: they
## can aim and shoot but not skate, and a moment after each shot ends they, the puck and the goalie are put back.
## Pure maths on the Match, like the sim: Game calls before_step() and after_step() around Match.step().

const SETTLE := 1.0            # seconds the end of a shot (a save, a miss) stays to be seen before the reset
const GOAL_WAIT := 1.6         # after a goal (the GOAL banner)
const FLIGHT_MAX := 4.0        # a shot still going after this long is over
const STOPPED := 0.8           # m/s: a puck on the ice slower than this has stopped

enum State { READY, FLYING, OVER }

var who := -1                  # the person's skater (index in Match.skaters)
var resets := false            # the Shooting drill: back to the spot after each shot
var state := State.READY
var shots := 0
var goals := 0
var perfects := 0              # #329: of the shots, let go in a gold band
var result := ""               # the last shot: "goal", "save", "post" (off the post and out), "wide" (the boards),
                               # "short" (stopped on the ice), "kept" (picked up), "pass" (the Shooting drill: a
                               # pass, over; #67), "" (none yet, or still flying)
var arc := PackedVector3Array()   # the last (or flying) shot's path: the puck's centre each tick
var arc_id := 0                # counts the shots: a new number means a new arc
var reset_count := 0           # how many times the drill put everyone back (the cameras go behind the shooter)
var _t := 0.0                  # seconds in this state
var _passing := false          # the Shooting drill: what's flying is a pass, not a shot (#67)


func _init(skater: int, p_resets: bool) -> void:
	who = skater
	resets = p_resets


## Where the Shooting drill's shooter stands: on the line between the end-zone faceoff dots of the end `team` attacks.
static func spot(team: int) -> Vector3:
	return Vector3(0.0, 0.0, Rink.END_DOT.y * Rink.attack_sign(team))


## The drill begins: everyone in place, the puck on the shooter's stick, play on (no faceoff).
func begin(m: Match) -> void:
	if resets:
		reset(m)


## Before the match's tick: the shooter stays on the spot (skating, sprint, checks, dekes and class abilities are off;
## aiming, shooting and passing on A, #86, are theirs).
func before_step(m: Match, intents: Array) -> void:
	if not resets or who < 0 or who >= intents.size() or intents[who] == null:
		return
	var it: Intent = intents[who]
	it.stick = it.move   # (the pass on A still reads the stick, #67, #86)
	it.move = Vector3.ZERO
	it.sprint = false
	it.body = false
	it.check = false
	it.stop = false
	it.ability = false


## After the match's tick: follow the shot (its path, how it ended), and in the drill put everyone back after it.
func after_step(m: Match, dt: float) -> void:
	_t += dt
	for e in m.events:
		var passed: bool = e["kind"] == "pass" and resets   # the Shooting drill follows a pass too, to put them back
		if (e["kind"] == "shot" or passed) and int(e["who"]) == who:   # after it (#67), but it isn't a shot
			state = State.FLYING
			_t = 0.0
			if not passed:
				shots += 1
				perfects += int(bool(e.get("perfect", false)))
			_passing = passed
			arc_id += 1
			result = ""
			arc = PackedVector3Array([m.puck.pos])
			return
	match state:
		State.FLYING:
			arc.append(m.puck.pos)
			var end := _ended(m)
			if end != "":
				result = "pass" if _passing and end != "goal" else end
				if end == "goal":
					goals += 1
				state = State.OVER
				_t = 0.0
		State.OVER:
			if not resets:
				state = State.READY
			elif _t >= (GOAL_WAIT if result == "goal" else SETTLE):
				reset(m)
		State.READY:
			if resets and m.phase != Match.Phase.PLAY:
				reset(m)   # (never left: the drill has no faceoffs)


## How the flying shot ended this tick ("" while it's still going).
func _ended(m: Match) -> String:
	var post := false
	for e in m.events:
		match String(e["kind"]):
			"goal":
				return "goal"
			"save":
				return "save"
			"boards":
				return "wide"
			"post":
				post = true
	if post:
		result = "post"   # off the post: it may still go in
	var pk := m.puck
	if pk.holder >= 0:
		return "kept"
	if not pk.airborne() and pk.vel.length() < STOPPED:
		return "post" if result == "post" else "short"
	if _t >= FLIGHT_MAX:
		return "post" if result == "post" else "short"
	return ""


## The shooter back on the spot facing the net with the puck, the goalie back in the crease, play on.
func reset(m: Match) -> void:
	var s := m.skaters[who]
	var sg := Rink.attack_sign(s.team)
	m.phase = Match.Phase.PLAY
	m.phase_t = 0.0
	m.puck = Puck.new()
	s.pos = spot(s.team)
	s.vel = Vector3.ZERO
	s.facing = 0.0 if sg > 0.0 else PI
	s.has_puck = false
	s.set_state(Skater.State.SKATE)
	s.charge = -1.0
	s.charge_t = -1.0
	s.one_timer = false
	s.pass_t = -1.0
	s.pass_charge = -1.0
	s.cooldown = 0.0
	s.no_pick = 0.0
	s.stamina = 1.0
	m.give_puck(s)
	m.puck.pos = m.blade_spot(s)
	var gt := 1 - s.team
	var g := m.goalie(gt)
	var gs := Rink.attack_sign(gt)
	g.pos = Rink.own_goal(gt) + Vector3(0.0, 0.0, 0.6 * gs)
	g.vel = Vector3.ZERO
	g.facing = 0.0 if gs > 0.0 else PI
	g.has_puck = false
	g.hold_t = 0.0
	g.set_state(Skater.State.GOALIE)
	state = State.READY
	_t = 0.0
	reset_count += 1
