class_name GoalieDrill
extends RefCounted
## Practice's Goalie drill (#103, the owner: "add a goalie mode where the user can play as the goalie"). The person is
## their team's goalie; the other team's Ranger (the usual line-up's middle place) is a shooter with no AI: it gets the puck at one of SPOTS (a shuffled
## round of them: the slot, both faceoff circles, the high slot, the point, sharp angles), skates in a moment and shoots
## at a random spot in the net, at a random power, then waits for the next. The other skaters are off the ice (Game
## parks them as in every practice). Each shot ends as a goal (`goals`), a save (`saves`: on target and not in, or the
## goalie stopped it) or wide; HUD shows SAVES n  GOALS n. Pure maths on the Match like the other drills: Game calls
## begin(), then before_step() and after_step() round Match.step().

enum State { WAIT, CARRY, FLY }

const SPOTS := [Vector2(0.0, 9.0), Vector2(-6.5, 7.5), Vector2(6.5, 7.5), Vector2(-3.0, 13.0), Vector2(3.0, 13.0),
		Vector2(0.0, 18.0), Vector2(-8.5, 3.5), Vector2(8.5, 3.5), Vector2(-1.5, 5.5), Vector2(1.5, 5.5)]
							   # (x across from the net's middle, m out from its goal line), for any team
const FIRST_WAIT := 1.6        # s before the first shot ...
const NEXT_WAIT := 1.6         # ... and after each one ends
const CARRY_T := Vector2(0.35, 0.9)   # s it skates in before it shoots (a random time in this range)
const CARRY_STOP := 6.0        # m out from the goal line: it skates no closer
const POWER := Vector2(0.45, 0.95)    # the shot's power (a random one in this range)
const FLY_MAX := 2.2           # s after the shot the result is in (a rebound can still go in meanwhile)

var who := -1                  # the person's goalie
var team := 0
var shooter := -1              # the other team's middle skater: the Ranger
var state := State.WAIT
var t := 0.0                   # s in this state
var shots := 0
var saves := 0
var goals := 0
var wide := 0
var result := ""               # the last shot's: goal, save, wide
var spot_n := -1               # the spot of the shot under way (an index into SPOTS)
var _order: Array = []
var _carry := 0.5
var _target := Vector3.ZERO
var _power := 0.7
var _on_target := false
var _stopped := false
var _rng := RandomNumberGenerator.new()


func _init(goalie_id: int, seed_value := 103) -> void:
	who = goalie_id
	_rng.seed = seed_value


func begin(m: Match) -> void:
	team = m.skaters[who].team
	shooter = (1 - team) * 3 + 1
	state = State.WAIT
	t = FIRST_WAIT - 0.6


## Where shot spot k is on the ice, for the goalie of `team`.
static func spot_pos(k: int, team: int) -> Vector3:
	var s: Vector2 = SPOTS[k]
	var goal := Rink.own_goal(team)
	return goal + Vector3(s.x, 0.0, Rink.attack_sign(team) * s.y)


## The shooter's intent this tick (it has no AI): to its spot with the puck, skate in, shoot.
func before_step(m: Match, intents: Array) -> void:
	if shooter < 0 or shooter >= intents.size():
		return
	var s := m.skaters[shooter]
	var it := Intent.new()
	intents[shooter] = it
	var goal := Rink.own_goal(team)
	var out := Rink.attack_sign(team)
	match state:
		State.WAIT:
			if t >= NEXT_WAIT and m.phase != Match.Phase.OVER:
				_setup(m, s)
		State.CARRY:
			var ahead := (s.pos.z - goal.z) * out
			if ahead > CARRY_STOP:
				it.move = (goal - s.pos).normalized() * 0.55
				it.move.y = 0.0
			it.target = _target
			if t >= _carry:
				it.shoot = true
				it.power = _power


func _setup(m: Match, s: Skater) -> void:
	if _order.is_empty():
		for k in SPOTS.size():
			_order.append(k)
		for k in range(_order.size() - 1, 0, -1):   # (a shuffle of our own: the drill's rng)
			var j := _rng.randi_range(0, k)
			var x: int = _order[k]
			_order[k] = _order[j]
			_order[j] = x
	spot_n = int(_order.pop_back())
	var goal := Rink.own_goal(team)
	s.pos = spot_pos(spot_n, team)
	s.vel = Vector3.ZERO
	var to := goal - s.pos
	s.facing = atan2(to.x, to.z)
	s.set_state(Skater.State.SKATE)
	m.fetch_puck(s)
	_carry = _rng.randf_range(CARRY_T.x, CARRY_T.y)
	_power = _rng.randf_range(POWER.x, POWER.y)
	_target = goal + Vector3(_rng.randf_range(-Rink.NET_W * 0.5 + 0.15, Rink.NET_W * 0.5 - 0.15),
			_rng.randf_range(0.08, Rink.NET_H - 0.15), 0.0)
	_on_target = false
	_stopped = false
	state = State.CARRY
	t = 0.0


## After the step: the shot's flight and how it ended.
func after_step(m: Match, dt: float) -> void:
	t += dt
	var g := m.skaters[who]
	for e in m.events:
		var k := String(e["kind"])
		if k == "shot" and int(e["who"]) == shooter and state == State.CARRY:
			state = State.FLY
			t = 0.0
			shots += 1
			_on_target = bool(e.get("on_target", false))
		elif state == State.FLY and k == "goal":
			_end("goal")
			return
		elif state == State.FLY and k in ["save", "cover", "goalie_play"] and int(e.get("who", -1)) == who:
			_stopped = true
	if state == State.CARRY and (t > 3.0 or not m.skaters[shooter].has_puck):
		state = State.WAIT     # lost the puck before it shot (a poke from the goalie): try again
		t = 0.0
	elif state == State.FLY:
		if g.has_puck:
			_stopped = true
		if t >= FLY_MAX or m.phase == Match.Phase.WHISTLE:
			_end("save" if _stopped or _on_target else "wide")


func _end(how: String) -> void:
	result = how
	match how:
		"goal":
			goals += 1
		"save":
			saves += 1
		_:
			wide += 1
	state = State.WAIT
	t = 0.0


## The HUD's line: SAVES n  GOALS n.
func text() -> String:
	return "SAVES %d  GOALS %d" % [saves, goals]
