class_name Puck
extends RefCounted
## The puck: on someone's stick (holder >= 0, Match puts it at their blade), sliding on the ice, or in the air.
## advance() moves a loose puck: ice friction, gravity and bounces in the air, the boards and glass, the posts and the
## crossbar, the outside of the nets. Crossing a goal line between the posts and under the bar is reported to Match
## (a "goal_line" event); Match decides the goal.

const GRAVITY := 9.8
const ICE_DRAG := 0.9          # m/s/s sliding
const AIR_DRAG := 0.002       # x v^2, sliding or flying
# #526, Sean: "When the puck is moving very quickly, it can sometimes bounce way too far and end up in your own zone. I
# think the puck should be a bit less bouncy in general." The boards, the glass and the posts give back a share that
# falls the harder the puck comes (give): a soft one nearly as before, a hard shot dies about centre at the furthest.
const BOARD_BOUNCE := 0.58     # the boards and glass give back this much of a soft puck's speed into them (0.62 before) ...
const BOARD_SLIDE := 0.9       # ... and keep this much along them ...
const BOARD_RUB := 0.3         # ... less this much of the speed into them
const POST_BOUNCE := 0.6       # (0.7 before) ...
const POST_RUB := 0.25         # ... and a glancing one loses this much of the speed into it off its way past
const GIVE_HALF := 22.0        # m/s into them that halves what comes back
const NET_BOUNCE := 0.25       # the netting and the cage's outside are dead
const ICE_BOUNCE := 0.3        # a lifted puck landing
const SUBSTEP := 0.08          # metres a puck may move per sub-step (the posts are 12 cm across)
const ROCKET_DRAG := 0.2       # the Ranger's rocket (ticket 162): ICE_DRAG and AIR_DRAG times this while it flies

var pos := Vector3(0.0, Rink.PUCK_H * 0.5, 0.0)   # VIEW: its centre
var vel := Vector3.ZERO                           # VIEW
var spin := 0.0                                   # VIEW: radians/s about the vertical (looks only)
var holder := -1                                  # VIEW: index in Match.skaters, -1 when loose
var last_team := -1                               # VIEW: the team that touched it last (-1: nobody yet)
var last_touch := -1                              # the skater who touched it last
var in_goal := -1                                 # the team whose net it's in (-1: not in a net)
var flight_t := 0.0                               # seconds since it was last shot, passed or knocked (goalies' reaction)
var shot_by := -1                                 # who shot it last (-1: not a shot)
var shot_speed := 0.0
var read_late := 0.0                               # this shot: s the goalie is late reading it (#99: Goalie.late_read)
var read_err := 0.0                               # this shot: m more the goalie misreads where it crosses (#174: smoke)
var shot_type := ""                             # VIEW: this shot's type (#217: Match.SNAP / WRIST / SLAP, "one_timer";
                                                  # "" for a tip, a goalie's clear or no shot)
var warn := 0.0                                   # this shot: s of wind-up the goalie saw before it left (#217; 0
                                                  # through a screen): Goalie.ai_move reads it that much sooner
var perfect := false                              # VIEW: a perfect shot in flight (#329), till anything touches it
var fool := 0.0                                   # this shot: m across the goalie thinks it goes from where it does (#329:
var fool_t := 0.0                                 # Goalie.fool_by), till this long after it left
var frozen := 0.0                                 # VIEW: s left frozen by a Sorcerer (#159: Match._freeze); 0: not
var frozen_by := -1                               # the Sorcerer who froze it (#301: it thaws if she's floored), -1: not frozen
var guide_t := -1.0                               # VIEW: s since a Cleric's guided shot left (#175: Match._guided), -1: not guided
var guide_at := Vector3.ZERO                      # VIEW: the net's corner it's bound for (Match.guide_corner)
var guide_by := -1                                # the Cleric who shot it
var flown := {}                                   # a guided puck's way to the net, flown ahead once (#347:
                                                  # Goalie.guided_path): "t" the flight_t it starts at, "pos" and "vel"
                                                  # a tick apart from there. Never changed once made; not sent
                                                  # online (NetSnap takes no dictionaries: only the host's goalies read)
var curve_miss := Vector2.ZERO                    # a guided shot's: how the goalie misjudges its curve, across and up, a
                                                  # share drawn as it leaves (#347: Goalie.curve_off; not sent either)
var rocket := false                               # VIEW: the Ranger's rocket in flight (ticket 162: Match._rocket):
var drag := 1.0                                   # its drag factor (ICE_DRAG, AIR_DRAG) till anything touches it
var drag_t := 0.0                                 # flight_t as this puck last saw it (a touch resets flight_t)
var blast := -1                                   # VIEW: a barbarian's charged shot (#160: Match._blast_through): its
                                                  # shooter; -1: an ordinary puck
var through := -1                                 # the skater a blast shot just burst or floored: it's past his body
                                                  # (#338: Match._body_hits), till a stick has it again
var fire := -1                                    # VIEW: a Dragon-Knight's fire shot (#386: DragonKnight): its shooter,
                                                  # till anything touches it; -1: not burning
var rift_turn := 0.0                              # VIEW: radians a Riftweaver's well has turned it so far on this way past him
                                                  # (#460: Riftweaver.bend), 0 out of every well
var wells := PackedVector3Array()                 # the wells bending it this tick (x, z the middle, y how much faster it
                                                  # gets per radian; Riftweaver.tick; not sent online)
var rift_lock := {}                               # a shot or pass let go with a Riftweaver on the ice, till anything touches
                                                  # it (Riftweaver.let_go: "at", "live", "t", "to"; not sent)


func loose() -> bool:
	return holder < 0


func rest_y() -> float:
	return Rink.PUCK_H * 0.5


func airborne() -> bool:
	return pos.y > rest_y() + 0.01


## One tick of a loose puck. `events` gets boards / post / goal_line.
func advance(dt: float, events: Array) -> void:
	fly(dt)
	var dist := vel.length() * dt
	var n := maxi(1, ceili(dist / SUBSTEP))
	var h := dt / float(n)
	for k in n:
		sub_step(h, events)
	spin = move_toward(spin, 0.0, 2.0 * dt)


## A loose puck's clock, once a tick (advance, Match._puck): flight_t on by dt; a rocket that was touched since the last
## tick (a save, a block, a stick: they reset flight_t) is over.
func fly(dt: float) -> void:
	if (rocket or perfect) and not is_equal_approx(flight_t, drag_t):
		end_rocket()
	flight_t += dt
	drag_t = flight_t
	if not rift_lock.is_empty():
		rift_lock["t"] = flight_t
	if rift_turn != 0.0 and not Riftweaver.inside(self):
		rift_turn = 0.0


## The Ranger's rocket (ticket 162): from now this puck loses speed at `k` times the usual drag, till it is touched or
## bounces (end_rocket).
func start_rocket(k: float) -> void:
	rocket = true
	drag = k
	drag_t = flight_t


## Back to the usual drag: a touch, a bounce off the boards, a post or a net, a new release. (A perfect shot's glow too.)
func end_rocket() -> void:
	rocket = false
	perfect = false
	drag = 1.0
	rift_lock = {}


## The on-target test for a shot (#55, the owner: "a on target puck that would go in if the goalie is not in the way"):
## a copy of a puck let go at `from` with `v` flies on with the same physics as advance() (gravity, drag, the ice, the
## posts and the crossbar) and nobody on the ice. Returns the team whose net it crosses the goal line into (between
## the posts, under the bar), or -1: wide, over, off the boards first (a hard hit), or stopped or still out after
## `max_t` s. Deterministic and cheap (at most max_t * 60 ticks).
## `rift`: the wells it is locked to (#460: Puck.wells).
static func would_score(from: Vector3, v: Vector3, max_t := 3.0, drag_k := 1.0, guide := Vector3.INF,
		rift := PackedVector3Array()) -> int:
	var p := Puck.new()
	p.wells = rift
	p.pos = from
	p.vel = v
	if drag_k < 1.0:
		p.start_rocket(drag_k)
	if guide != Vector3.INF:     # a Cleric's guided shot (#175): steered as Match._puck steers it, till the magic ends
		p.guide_at = guide
		p.guide_t = 0.0
	var ev: Array = []
	var t := 0.0
	while t < max_t:
		ev.clear()
		if p.guide_t >= 0.0:
			p.guide_t = p.guide_t + 1.0 / 60.0 if p.guide_t < Match.GUIDE_MAX else -1.0
			if p.guide_t >= 0.0:
				p.steer(1.0 / 60.0)
		p.advance(1.0 / 60.0, ev)
		t += 1.0 / 60.0
		if p.in_goal >= 0:
			return p.in_goal
		for e in ev:
			if e["kind"] == "boards":
				return -1
			if e["kind"] == "post":
				p.guide_t = -1.0
		if p.vel.length() < 0.5 and not p.airborne():
			return -1
	return -1


## The Cleric's guided shot (#175), one tick: its way turns toward guide_at along a circle's arc (at 2 v sin(a) / d
## rad/s: a the angle between its way and the corner, d the distance; the arc through the corner that leaves the way it
## goes now), its speed kept, gravity held off; lifted off the ice when the corner is above it. Past the goal line or
## right at the corner it flies on straight.
func steer(dt: float) -> void:
	var to := guide_at - pos
	var d := to.length()
	var sp := vel.length()
	if d < 0.05 or sp < 0.5:
		return
	var a := vel.angle_to(to)
	if a > 1e-4:
		var turn := minf(a, 2.0 * sp * sin(minf(a, PI * 0.5)) / d * dt)
		var ax := vel.cross(to)
		if ax.length() > 1e-6:
			vel = vel.rotated(ax.normalized(), turn)
	if airborne() or vel.y > 0.0:
		vel.y += GRAVITY * dt          # the magic carries it: no drop (sub_step takes GRAVITY off again)
	if not airborne() and vel.y > 0.05:
		pos.y = rest_y() + 0.011       # off the ice (sub_step leaves a puck on it alone while it's flat)


## The way a Cleric's guided puck goes from here (#347), as Match._puck will take it with nobody in the way: a copy
## steered till GUIDE_MAX and flown on with the puck's own physics, to the goal line, a post or the boards, at most
## FLOWN_MAX s. {"pos", "vel"}: where it is and how fast, a tick apart, the first one now. Costs what would_score does.
const FLOWN_MAX := 4.0
func fly_ahead() -> Dictionary:
	var p := Puck.new()
	p.pos = pos
	p.vel = vel
	p.guide_at = guide_at
	p.guide_t = guide_t
	p.wells = wells            # #460: a shot whipped round a Riftweaver
	p.rift_turn = rift_turn
	if rocket:
		p.start_rocket(drag)
		p.flight_t = flight_t
		p.drag_t = flight_t
	var at := PackedVector3Array([p.pos])
	var v := PackedVector3Array([p.vel])
	var ev: Array = []
	for k in roundi(FLOWN_MAX / Match.DT):
		if p.guide_t >= 0.0:
			p.guide_t = p.guide_t + Match.DT if p.guide_t < Match.GUIDE_MAX else -1.0
			if p.guide_t >= 0.0:
				p.steer(Match.DT)
		p.advance(Match.DT, ev)
		at.append(p.pos)
		v.append(p.vel)
		if p.in_goal >= 0 or not ev.is_empty():
			break
	return {"pos": at, "vel": v}


func sub_step(h: float, events: Array) -> void:
	var prev := pos
	glide(h)
	_walls(prev, events)


## One sub-step of its flight with nothing in the way: a Riftweaver's pull, the ice, the air (sub_step; Riftweaver's solve
## flies this alone).
func glide(h: float) -> void:
	if not wells.is_empty():
		Riftweaver.bend(self, h)
	var on_ice := not airborne() and absf(vel.y) < 0.5
	if on_ice:
		vel.y = 0.0
		pos.y = rest_y()
		var sp := Vector2(vel.x, vel.z).length()
		var slow := (ICE_DRAG + AIR_DRAG * sp * sp) * drag * h
		if sp > 0.0:
			var k := maxf(sp - slow, 0.0) / sp
			vel.x *= k
			vel.z *= k
	else:
		vel.y -= GRAVITY * h
		var sp3 := vel.length()
		if sp3 > 0.0:
			vel *= maxf(sp3 - AIR_DRAG * drag * sp3 * sp3 * h, 0.0) / sp3
	pos += vel * h
	# The ice.
	if pos.y < rest_y():
		pos.y = rest_y()
		if vel.y < -1.2:
			vel.y = -vel.y * ICE_BOUNCE
			vel.x *= 0.85
			vel.z *= 0.85
		else:
			vel.y = 0.0


## ... and what it meets: the boards, the posts, the nets.
func _walls(prev: Vector3, events: Array) -> void:
	# The boards and the glass (and the netting above the glass: nothing leaves the rink).
	var kept := Rink.keep_in(pos, Rink.PUCK_R)
	if kept["hit"]:
		var nrm: Vector3 = kept["normal"]
		var into := vel.dot(nrm)
		if into < 0.0:
			end_rocket()
			var along := vel - nrm * into
			along = along.limit_length(maxf(along.length() * BOARD_SLIDE + into * BOARD_RUB, 0.0))
			vel = along - nrm * into * give(BOARD_BOUNCE, -into)
			spin += into * 3.0
			if -into > 2.0:
				events.append({"kind": "boards", "pos": pos, "speed": -into, "glass": pos.y > Rink.BOARD_H})
		pos = kept["pos"]
	for t in 2:
		var goal := Rink.own_goal(t)
		_posts(goal, events)
		_cage(prev, goal, t, events)


## The posts (upright cylinders) and the crossbar (a level one between them).
func _posts(goal: Vector3, events: Array) -> void:
	var r := Rink.POST_R + Rink.PUCK_R
	for post in Rink.posts(goal):
		if pos.y > Rink.NET_H + Rink.POST_R:
			continue
		var d := Vector3(pos.x - post.x, 0.0, pos.z - post.z)
		if d.length() < r and d.length() > 1e-5:
			var nrm := d.normalized()
			_bounce(nrm, POST_BOUNCE, events, "post")
			pos = Vector3(post.x, pos.y, post.z) + nrm * r + Vector3(0.0, 0.0, 0.0)
			pos.y = maxf(pos.y, rest_y())
	if absf(pos.x) < Rink.NET_W * 0.5:
		var d2 := Vector2(pos.z - goal.z, pos.y - Rink.NET_H)
		if d2.length() < r and d2.length() > 1e-5:
			var nn := d2.normalized()
			var nrm2 := Vector3(0.0, nn.y, nn.x)
			_bounce(nrm2, POST_BOUNCE, events, "post")
			pos = Vector3(pos.x, Rink.NET_H + nn.y * r, goal.z + nn.x * r)


## The share of its speed into something hard a puck comes back with (#526): `k` of a soft one's, less the harder it hits.
static func give(k: float, into: float) -> float:
	return k / (1.0 + into / GIVE_HALF)


func _bounce(nrm: Vector3, k: float, events: Array, kind: String) -> void:
	var into := vel.dot(nrm)
	if into < 0.0:
		end_rocket()
		var along := vel - nrm * into
		if kind == "post":
			along = along.limit_length(maxf(along.length() + into * POST_RUB, 0.0))
		vel = along - nrm * into * give(k, -into)
		if kind != "" and -into > 1.0:
			events.append({"kind": kind, "pos": pos, "speed": -into})


## The cage behind the goal line: the mouth (the goal line face between the posts, under the bar) lets the puck in,
## the rest is a dead outside. Once in, it stays in.
func _cage(prev: Vector3, goal: Vector3, team: int, events: Array) -> void:
	var box := Rink.net_box(goal)
	var lo: Vector3 = box[0]
	var hi: Vector3 = box[1]
	var r := Rink.PUCK_R
	var inside := pos.x > lo.x - r and pos.x < hi.x + r and pos.y < hi.y + r and pos.z > lo.z - r and pos.z < hi.z + r
	var s := signf(goal.z)
	if in_goal == team:
		# In the net: keep it inside the cage and kill it.
		pos.x = clampf(pos.x, -Rink.NET_W * 0.5 + r, Rink.NET_W * 0.5 - r)
		pos.y = clampf(pos.y, rest_y(), Rink.NET_H - r)
		var past := clampf((pos.z - goal.z) * s, r, Rink.NET_DEPTH - r)
		pos.z = goal.z + past * s
		vel *= 0.85
		return
	if not inside:
		return
	var was_past := (prev.z - goal.z) * s > 0.0
	var now_past := (pos.z - goal.z) * s > 0.0
	if not was_past and now_past and absf(prev.x) < Rink.NET_W * 0.5 - r and prev.y < Rink.NET_H - r:
		in_goal = team
		events.append({"kind": "goal_line", "team_net": team, "pos": pos, "speed": vel.length()})
		return
	if not now_past:
		return              # in front of the goal line: the mouth is open (the posts and the bar are _posts')
	# Hit the outside: push it out the nearest face (not the mouth's).
	var outs := [
		[pos.x - (lo.x - r), Vector3(-1, 0, 0)], [(hi.x + r) - pos.x, Vector3(1, 0, 0)], [(hi.y + r) - pos.y, Vector3(0, 1, 0)],
	]
	var back := Vector3(0, 0, s)
	var back_d := (pos.z - goal.z) * s
	outs.append([(Rink.NET_DEPTH + r) - back_d, back])
	if not was_past:
		outs.append([-back_d + r, -back])
	var best: Array = outs[0]
	for o in outs:
		if float(o[0]) < float(best[0]):
			best = o
	var nrm: Vector3 = best[1]
	pos += nrm * maxf(float(best[0]), 0.0)
	_bounce(nrm, NET_BOUNCE, events, "")
