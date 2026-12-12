class_name Match
extends RefCounted
## A match: six skaters and two goalies on the rink, the puck, the clock and the score. step() advances it one tick
## from everyone's Intent. Pure maths: no nodes, no physics engine, so it runs headless and bots play whole matches.
##
## (First-build stub: the fields and calls below are the contract in docs/CONTRACTS.md. The sim behind them is being
## written; until it lands, step() only ticks the clock.)

enum Phase { FACEOFF, PLAY, GOAL, OVER }

const DT := 1.0 / 60.0
const LENGTH := 180.0          # seconds of play
const FACEOFF_TIME := 2.0      # the countdown before the puck drops
const GOAL_TIME := 3.5         # the celebration before the next faceoff

var skaters: Array[Skater] = []   # skaters first (team 0's three, team 1's three), then the two goalies (team 0, team 1)
var puck := Puck.new()
var score := [0, 0]
var clock := LENGTH            # seconds left; counts down in PLAY only
var overtime := false          # tied at 0:00: the next goal wins
var phase := Phase.FACEOFF
var phase_t := 0.0             # seconds since the phase began
var faceoff_t := FACEOFF_TIME  # FACEOFF: seconds until the puck drops
var last_scorer := -1          # GOAL: who scored (index in skaters), -1 for an own goal
var events: Array[Dictionary] = []   # this tick's events (cleared at the start of every step), see docs/CONTRACTS.md
var factions := ["realm", "greenskins"]   # team 0's, team 1's


## lineup: for each team an Array of 3 role names ("heavy", "medium", "light"); humans: {skater index: person index}.
func _init(lineup := [["heavy", "medium", "light"], ["heavy", "medium", "light"]], team_factions := ["realm", "greenskins"],
		humans := {}) -> void:
	factions = team_factions
	for t in 2:
		for i in 3:
			var s := Skater.new()
			s.id = skaters.size()
			s.team = t
			s.role = lineup[t][i]
			s.look = "%s_%s" % [factions[t], s.role]
			s.name = Skater.ROLES[s.role]["name"]
			s.human = int(humans.get(s.id, -1))
			skaters.append(s)
	for t in 2:
		var g := Skater.new()
		g.id = skaters.size()
		g.team = t
		g.role = "goalie"
		g.look = "%s_goalie" % factions[t]
		g.name = "Goalie"
		g.state = Skater.State.GOALIE
		skaters.append(g)
	_line_up()


## One tick. intents[i] is skaters[i]'s (goalies' entries are ignored: they play themselves).
func step(intents: Array, dt := DT) -> void:
	events.clear()
	phase_t += dt
	if phase == Phase.PLAY and not overtime:
		clock = maxf(clock - dt, 0.0)


## Skaters (not goalies) of a team.
func team_skaters(t: int) -> Array[Skater]:
	var out: Array[Skater] = []
	for s in skaters:
		if s.team == t and not s.is_goalie():
			out.append(s)
	return out


func goalie(t: int) -> Skater:
	return skaters[6 + t]


func _line_up() -> void:
	for s in skaters:
		var sg := Rink.attack_sign(s.team)
		s.vel = Vector3.ZERO
		s.facing = 0.0 if sg > 0.0 else PI
		if s.is_goalie():
			s.pos = Rink.own_goal(s.team) + Vector3(0.0, 0.0, 0.6 * sg)
		else:
			var spots := {"medium": Vector3(0.0, 0.0, -1.2), "light": Vector3(-6.0, 0.0, -5.0), "heavy": Vector3(5.0, 0.0, -7.0)}
			var p: Vector3 = spots.get(s.role, Vector3(0.0, 0.0, -6.0))
			s.pos = Vector3(p.x * sg, 0.0, p.z * sg)
	puck = Puck.new()
