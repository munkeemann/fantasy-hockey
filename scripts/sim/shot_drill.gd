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
##
## #378 (the owner: "for the shooting drill, let's add a few more spots for me to test out myself", with a picture of
## seven): the Spot row on the practice screen picks where (SPOT_NAMES; `pick`, this run only, not saved): between the
## dots (the default), the two goal-line corners low by the boards, the two faceoff dots, the slot, the two tops of the
## circles toward the blue line, or Cycle (the next spot after each shot). Left and right are the shooter's, facing the
## net they attack; on a spot off the middle they face the net, and so do the cameras after each reset.
##
## Dev note 2026-12-18 (the owner: "can't activate Y in drill mode, or switch to different shooting spot"): Y with the
## puck works when it changes the shot (ARMS: the Ranger's bow shot, the Cleric's guided shot, the Barbarian's blast),
## its cooldown cleared at each reset so every shot can be one; the pause menu has the Spot row too (repick).

const SETTLE := 1.0            # seconds the end of a shot (a save, a miss) stays to be seen before the reset
const GOAL_WAIT := 1.6         # after a goal (the GOAL banner)
const FLIGHT_MAX := 4.0        # a shot still going after this long is over
const STOPPED := 0.8           # m/s: a puck on the ice slower than this has stopped

enum State { READY, FLYING, OVER }

const SPOT_NAMES := ["Between the dots", "Left goal line", "Right goal line", "Left dot", "Right dot", "Slot",
		"Left point", "Right point", "Cycle"]
const CYCLE := 8               # SPOT_NAMES' last: each spot in turn
## The with-the-puck abilities (Skater.puck_ability) the shooter may use on the spot: the ones that arm the next shot.
## The others move the skater or the puck off the spot (the wrap-around, the burst, the penguin, the mirrors) or mean
## nothing with nobody to check him (the holy light): left out, as the drill keeps him on the spot (Claude's choice).
const ARMS := ["rocket", "guided", "blast"]
## The spots in the shooter's frame: x across (+ the shooter's right as they face the net), y metres up the ice from
## centre, measured off the owner's picture and built from the Rink so they follow its SCALE: the goal-line corners
## 1.75 m out from the goal line, 11.4 m out from the middle (about 2.5 m from the boards there); the dots; the slot
## between the circles (18.7 m up, 10.5 m out from the goal line); the points between the circles' tops and the blue
## line (13.5 m up), a little inside the dots.
static var SPOTS: Array[Vector2] = [
	Vector2(0.0, Rink.END_DOT.y),                                                     # between the dots
	Vector2(-(Rink.END_DOT.x + Rink.FACEOFF_R * 0.7), Rink.GOAL_Z - 1.75),           # left goal line
	Vector2(Rink.END_DOT.x + Rink.FACEOFF_R * 0.7, Rink.GOAL_Z - 1.75),              # right goal line
	Vector2(-Rink.END_DOT.x, Rink.END_DOT.y),                                         # left dot
	Vector2(Rink.END_DOT.x, Rink.END_DOT.y),                                          # right dot
	Vector2(0.0, Rink.END_DOT.y - Rink.FACEOFF_R * 0.75),                             # slot
	Vector2(-Rink.END_DOT.x * 0.75, (Rink.END_DOT.y - Rink.FACEOFF_R + Rink.BLUE_Z) * 0.5),   # left point
	Vector2(Rink.END_DOT.x * 0.75, (Rink.END_DOT.y - Rink.FACEOFF_R + Rink.BLUE_Z) * 0.5),    # right point
]

static var pick := 0           # #378: SPOT_NAMES index, picked on the practice screen (or --spot=); this run only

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
var spot_now := 0              # #378: the spot (SPOTS index) the shooter is on; Cycle moves it on after each shot
var _cycle := false            # #378: Cycle picked
var _began := false            # the first reset done (Cycle starts on the first spot)


func _init(skater: int, p_resets: bool, p_pick: int = -1) -> void:
	who = skater
	resets = p_resets
	var k := pick if p_pick < 0 else p_pick
	_cycle = k == CYCLE
	spot_now = 0 if _cycle else clampi(k, 0, SPOTS.size() - 1)


## Where the Shooting drill's shooter stands on spot `k` (SPOTS; 0, the default: on the line between the end-zone
## faceoff dots) in the end `team` attacks.
static func spot(team: int, k: int = 0) -> Vector3:
	var sg := Rink.attack_sign(team)
	var v: Vector2 = SPOTS[clampi(k, 0, SPOTS.size() - 1)]
	return Vector3(-v.x * sg, 0.0, v.y * sg)   # (the shooter's right is -x for team 0, Skater.right)


## Which way a shooter on that spot faces: at the middle of the net.
static func spot_facing(team: int, k: int = 0) -> float:
	var d := Rink.target_goal(team) - spot(team, k)
	return atan2(d.x, d.z)


## The spot's name (for the HUD).
func spot_name() -> String:
	return String(SPOT_NAMES[spot_now])


## A spot's name from SPOT_NAMES, any case, spaces or dashes or underscores alike ("left-dot", "cycle"); -1 if none.
static func spot_of(name: String) -> int:
	var key := name.to_lower().replace("-", " ").replace("_", " ").strip_edges()
	for k in SPOT_NAMES.size():
		if String(SPOT_NAMES[k]).to_lower() == key:
			return k
	return -1


## The drill begins: everyone in place, the puck on the shooter's stick, play on (no faceoff).
func begin(m: Match) -> void:
	if resets:
		reset(m)


## Before the match's tick: the shooter stays on the spot (skating, sprint, checks and dekes are off; aiming, shooting,
## passing on A, #86, and Y with the puck when it arms the shot, ARMS, are theirs).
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
	var s := m.skaters[who]
	it.ability = it.ability and s.has_puck and s.puck_ability() in ARMS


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


## The spot picked again mid-drill (the pause menu's Spot row): `k` a SPOT_NAMES index. Another spot (or Cycle on or
## off): the shooter goes there at once, the count kept; the same one: nothing.
func repick(m: Match, k: int) -> void:
	var cyc := k == CYCLE
	var to := 0 if cyc else clampi(k, 0, SPOTS.size() - 1)
	if cyc == _cycle and (cyc or to == spot_now):
		return
	_cycle = cyc
	spot_now = to
	_began = false
	if resets:
		reset(m)


## The shooter back on the spot facing the net with the puck, the goalie back in the crease, play on.
func reset(m: Match) -> void:
	if _cycle and _began:
		spot_now = (spot_now + 1) % SPOTS.size()
	_began = true
	var s := m.skaters[who]
	m.phase = Match.Phase.PLAY
	m.phase_t = 0.0
	m.puck = Puck.new()
	s.pos = spot(s.team, spot_now)
	s.vel = Vector3.ZERO
	s.facing = spot_facing(s.team, spot_now)
	s.has_puck = false
	s.set_state(Skater.State.SKATE)
	s.charge = -1.0
	s.charge_t = -1.0
	s.one_timer = false
	s.pass_t = -1.0
	s.pass_charge = -1.0
	s.cooldown = 0.0
	s.ability_cd = 0.0   # (dev note 12-18: Y, ARMS, ready for every shot)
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
