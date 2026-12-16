class_name DummyDrill
extends RefCounted
## Practice's Checking drill (#87). The owner: "make a practice scenario for testing. Put one enemy dummy against the
## boards so I can practice checking against the boards. have one skating top speed back and forth, up and down the
## rink in a line. have one dummy stationary near center ice."
##
## Three of the other team's skaters stay on the ice as dummies; the person has the puck and both goalies are in.
## Dummies have no AI: they never chase, check or take the puck (it slides through them, as past anyone who can't pick
## it up). They are ordinary skaters to the sim, so the body check (LB / E), the stick check (X / right mouse) and
## anything else that hits a skater lands on them: a shove moves them, a hard check knocks them down (or bursts them:
## they come back on an end-zone dot in their own zone, #131), a check into the boards pins the boards dummy there (#76), and once they are free
## they skate back to their place (the lap dummy back onto its line). Where they are, for the person attacking +z (it all
## turns round for the other way):
##   BOARDS  the medium (the Ranger), standing with its back against the right-hand side boards (+x) in the zone the person attacks,
##           facing centre ice: hit it and it goes into the glass
##   LAP     the light (the Rogue), flat out (sprinting, never out of breath) along a line down the left half of the rink, end
##           zone to end zone, turning round toward the middle at each end
##   CENTRE  the heavy (the Barbarian), standing just past centre ice toward the net the person attacks, facing them
## Pure maths on the Match, like ShotDrill: Game calls begin(), then before_step() and after_step() around Match.step().

enum Kind { BOARDS, LAP, CENTRE }

const ROLE_OF := {Kind.BOARDS: "medium", Kind.LAP: "light", Kind.CENTRE: "heavy"}   # by weight (Skater.weight_of)
const NAMES := ["boards", "lap", "centre"]
const BOARDS_Z := Rink.BLUE_Z + 5.0      # how far up the ice the boards dummy stands (on the straight boards)
const CENTRE_Z := 3.0                     # the centre dummy: this far past the red line
const LAP_X := -Rink.HALF_W * 0.45        # the lap dummy's line (left of the person going up the ice)
const LAP_END := Rink.GOAL_Z - 7.0        # it turns round once this far up or down the ice (at top speed the turn
                                          # carries it about 8 m on: to the goal line, clear of the end boards)
const LOOK_AHEAD := 6.0                   # m along its line the lap dummy steers at (keeps it on the line)
const HOME_SLOW := 3.0                    # m from its place a standing dummy starts slowing to stop there
const HOME_NEAR := 0.6                    # m from its place: standing (it brakes and eases the rest of the way)
const SETTLE := 1.0                       # m/s a standing dummy eases home at
const BRAKE := 6.0                        # m/s per s a standing dummy brakes at once home

var who := -1                  # the person's skater
var ids := [-1, -1, -1]        # the dummies' skater ids, by Kind
var spots := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]   # where the standing ones stand; LAP: a point on its line
var faces := [0.0, 0.0, 0.0]   # the way the standing ones face (yaw)
var sg := 1.0                  # the way the person attacks (Rink.attack_sign of their team)
var lap_dir := 1.0             # the lap dummy's way along its line: +1 up the ice (+z), -1 down
var turns := 0                 # how many times the lap dummy has turned round at an end
var lap_lo := INF              # the lowest and highest z the lap dummy reached (tests: end to end)
var lap_hi := -INF
var knockdowns := 0            # times a dummy was knocked down (or burst)
var pins := 0                  # times a dummy was pinned to the boards (#76)


func _init(person: int) -> void:
	who = person


## Where each dummy stands (LAP: where it starts) for a person on `team`.
static func spot(kind: int, team: int) -> Vector3:
	var s := Rink.attack_sign(team)
	match kind:
		Kind.BOARDS:
			return Vector3(Rink.HALF_W - Rink.SKATER_R - 0.02, 0.0, BOARDS_Z * s)
		Kind.LAP:
			return Vector3(LAP_X, 0.0, -LAP_END * s)
	return Vector3(0.0, 0.0, CENTRE_Z * s)


## The drill begins: the dummies (the other team's skaters, by weight) in their places, the person a little behind
## centre ice with the puck, facing up the ice, play on (no faceoff).
func begin(m: Match) -> void:
	var p := m.skaters[who]
	sg = Rink.attack_sign(p.team)
	for o in m.team_skaters(1 - p.team):
		for k in ROLE_OF:
			if Skater.weight_of(o.role) == ROLE_OF[k] and ids[k] < 0:
				ids[k] = o.id
	for k in 3:
		spots[k] = spot(k, p.team)
	faces[Kind.BOARDS] = -PI * 0.5          # facing -x: centre ice, its back to the boards
	faces[Kind.CENTRE] = PI if sg > 0.0 else 0.0   # facing the person coming up the ice
	faces[Kind.LAP] = 0.0 if sg > 0.0 else PI
	lap_dir = sg
	m.phase = Match.Phase.PLAY
	m.phase_t = 0.0
	m.puck = Puck.new()
	for k in 3:
		var d := dummy(m, k)
		if d == null:
			continue
		d.pos = spots[k]
		d.vel = Vector3.ZERO
		d.facing = faces[k]
		d.has_puck = false
		d.set_state(Skater.State.SKATE)
	p.pos = Vector3(0.0, 0.0, -Rink.BLUE_Z * sg)
	p.vel = Vector3.ZERO
	p.facing = 0.0 if sg > 0.0 else PI
	p.set_state(Skater.State.SKATE)
	m.give_puck(p)
	m.puck.pos = m.blade_spot(p)


func dummy(m: Match, kind: int) -> Skater:
	var id: int = ids[kind]
	return m.skaters[id] if id >= 0 and id < m.skaters.size() else null


## Whether skater `id` is one of the dummies.
func is_dummy(id: int) -> bool:
	return id in ids


## Before the match's tick: each dummy's intent (only skating: to its place, or the lap). Nothing else, ever.
func before_step(m: Match, intents: Array) -> void:
	for k in 3:
		var d := dummy(m, k)
		if d == null or d.id >= intents.size():
			continue
		var it := Intent.new()
		d.no_pick = 1.0   # never takes the puck
		if k == Kind.LAP:
			_lap(d, it)
		else:
			var to: Vector3 = spots[k] - d.pos
			to.y = 0.0
			var dist := to.length()
			if dist > HOME_NEAR:
				it.move = to / dist * clampf(dist / HOME_SLOW, 0.35, 1.0)
		intents[d.id] = it


## The lap dummy's way: along its line toward the end it's heading for, flat out; past the end, round toward the middle
## of the rink and back the other way.
func _lap(d: Skater, it: Intent) -> void:
	d.stamina = 1.0          # top speed all the way: never out of breath
	d.sprint_lock = false
	it.sprint = true
	if d.pos.z * lap_dir >= LAP_END:
		lap_dir = -lap_dir
		turns += 1
	var way := Vector3(0.0, 0.0, lap_dir)
	var v := Vector2(d.vel.x, d.vel.z)
	var heading := Vector3(v.x, 0.0, v.y) / v.length() if v.length() > 1.0 else d.forward()
	if heading.dot(way) < 0.5:
		# Turning round: toward the middle of the rink (away from the side boards), then back along the way.
		it.move = (way + Vector3(signf(-LAP_X), 0.0, 0.0)).normalized()
	else:
		var ahead := Vector3(LAP_X - d.pos.x, 0.0, LOOK_AHEAD * lap_dir)
		it.move = ahead.normalized()


## After the match's tick: the standing dummies settle in their places facing their way; knockdowns counted.
func after_step(m: Match, dt: float) -> void:
	for e in m.events:
		if e["kind"] == "check" and is_dummy(int(e["target"])):
			if bool(e["down"]) or String(e.get("tier", "")) == "explode":
				knockdowns += 1
			elif String(e.get("tier", "")) == "pin":
				pins += 1
	for k in 3:
		var d := dummy(m, k)
		if d == null:
			continue
		if k == Kind.LAP:
			lap_lo = minf(lap_lo, d.pos.z)
			lap_hi = maxf(lap_hi, d.pos.z)
			continue
		if d.state != Skater.State.SKATE:
			continue   # down, getting up, pinned, out of play: the ice (or the sim) has it
		var to: Vector3 = spots[k] - d.pos
		to.y = 0.0
		if to.length() < HOME_NEAR:
			d.vel = d.vel.move_toward(Vector3.ZERO, BRAKE * dt)
			if d.vel.length() < SETTLE:
				d.pos += to.limit_length(SETTLE * dt)
			d.facing = wrapf(rotate_toward(d.facing, faces[k], 4.0 * dt), -PI, PI)


## Whether every dummy is up and in its place (the lap dummy: on its line), for tests.
func settled(m: Match) -> bool:
	for k in 3:
		var d := dummy(m, k)
		if d == null or d.state != Skater.State.SKATE:
			return false
		if k == Kind.LAP:
			if absf(d.pos.x - LAP_X) > 1.5:
				return false
		elif d.pos.distance_to(spots[k]) > HOME_NEAR:
			return false
	return true
