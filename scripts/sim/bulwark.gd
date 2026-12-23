class_name Bulwark
extends RefCounted
## The Bulwark (#387; a heavy), the owner's design:
## - Y without the puck, the ward: "Creates a magic shield held in front of him (tracks with crosshairs) for 2 seconds. The
##   shield has a wider hitbox and is used to deflect pucks." For WARD_TIME a wall of light WARD_HALF either side of a
##   point WARD_OUT in front of him, turning toward the crosshair (a bot's: toward the puck) at WARD_TURN; a loose puck
##   coming at it from in front (a shot, a pass, either side's, below WARD_HIGH) bounces off it (WARD_KEEP of its speed).
##   He skates on (Skater.ward_t, ward_dir).
## - Y with the puck, the blizzard (#476, the owner: "let's have him slow everyone in a wide area around him when he has the
##   puck. make it a blizzard animation, and reduce enemy speed by 50% for 3S if they're in the area"): for STORM_TIME a
##   storm STORM_R round him goes where he goes (Skater.storm_t), the puck his or not. An opponent it touches, not a
##   goalie, skates at CHILL_SLOW less while in it (Skater.chill_t; Kits.speed_k, chilled); he himself skates STORM_SPEED times
##   as fast while it blows (#499, the owner: "Buff it now").
##   Floored or killed, he loses it, and everyone it slowed is free (Match.concentration, "storm").
## - Passive, big body (Claude's; the owner: "maybe a sound effect when the puck hits him that shows it he absorbed the
##   impact"): standing still or gliding slowly (under BIG_STILL), a loose puck that hits him within BIG_R of his middle
##   (wider than any skater's body) dies at his feet: it keeps none of its own speed, only his. The "absorb" event.
## Claude's numbers, first guesses: tuned lightly with selfplay.

const WARD_COOLDOWN := 9.0
const STORM_COOLDOWN := 12.0
const WARD_TIME := 2.0          # s the shield stands, the owner's
const WARD_OUT := 0.75          # m in front of his middle
const WARD_HALF := 2.0          # m either side: 4 m wide (#470, the owner: "about twice the width for now"; 1.0 before)
const WARD_DEPTH := 0.3         # m: the slab a puck is caught in, either side of the plane
const WARD_HIGH := 1.9          # m: pucks higher than this fly over
const WARD_KEEP := 0.7          # of its speed a puck keeps off the shield
const WARD_MIN := 2.0           # m/s: slower pucks just stop against it
const WARD_TURN := 7.0          # rad/s the shield turns toward the crosshair
const WARD_NO_PICK := 0.2       # s his own stick leaves a teammate's puck that came off it (#470)
const STORM_TIME := 3.0         # s the blizzard blows, and the longest it slows anyone: the owner's
const STORM_R := 7.0            # m round him (the rink is 29 across)
const STORM_SPEED := 1.25       # times his own top speed while it blows (#499)
const CHILL_OUT := 0.5          # m past its edge an opponent is out of it, and free (so nobody flickers on the edge)
const CHILL_SLOW := 0.5         # of an opponent's top speed gone, the owner's
const CHILL_BRAKE := 20.0       # m/s/s: how hard one going faster than that is slowed (from a sprint in about 0.3 s)
const BIG_STILL := 2.0          # m/s: slower than this, his big body absorbs pucks
const BIG_R := 0.75             # m: his body's reach for a puck when absorbing (a skater's is Rink.SKATER_R + PUCK_R)
const BIG_MIN := 3.0            # m/s: a puck slower than this at him is just a loose puck at his feet


static func is_bulwark(s: Skater) -> bool:
	return s.ability() == "ward"


## Y without the puck: the shield goes up toward the crosshair.
static func ward(m: Match, s: Skater, it: Intent) -> bool:
	if s.ward_t > 0.0:
		return false
	s.ward_t = WARD_TIME
	s.ward_dir = _aim(m, s, it)
	s.ability_cd = WARD_COOLDOWN
	m.stats["wards"][s.team] += 1
	m.events.append({"kind": "ward", "who": s.id, "pos": s.pos, "dir": s.ward_dir})
	return true


## Y with the puck: the blizzard.
static func storm(m: Match, s: Skater) -> bool:
	if s.storm_t > 0.0:
		return false
	s.storm_t = STORM_TIME
	s.ability_cd = STORM_COOLDOWN
	m.stats["storms"][s.team] += 1
	m.events.append({"kind": "storm", "who": s.id, "pos": s.pos})
	for o in m.team_skaters(1 - s.team):
		if Match.untouchable(o) and in_storm(s, o):
			m._shrug(o, s, "storm", o.pos)
	return true


## Whether opponent `o` stands in the blizzard of `s`.
static func in_storm(s: Skater, o: Skater) -> bool:
	return not o.is_goalie() and not o.out_of_play() and Vector2(o.pos.x - s.pos.x, o.pos.z - s.pos.z).length() <= STORM_R


## The blizzard of `s` is over before its time: whoever it slowed is free.
static func calm(m: Match, s: Skater) -> void:
	s.storm_t = 0.0
	for o in m.skaters:
		if o.chill_by == s.id:
			o.chill_t = 0.0


## A tick of the blizzards: every one's clock, who got out of one, then whom each touches: slowed
## till it ends or they are out of it.
static func _storms(m: Match, dt: float) -> void:
	for s in m.skaters:
		thaw(s, dt)
		if s.storm_t > 0.0 and m.phase != Match.Phase.PLAY:
			calm(m, s)
	for o in m.skaters:
		if o.chill_t > 0.0:
			var by: Skater = m.skaters[o.chill_by]
			if Vector2(o.pos.x - by.pos.x, o.pos.z - by.pos.z).length() > STORM_R + CHILL_OUT:
				o.chill_t = 0.0
	for s in m.skaters:
		if s.storm_t <= 0.0:
			continue
		for o in m.skaters:
			if o.team == s.team or m.benched.has(o.id) or o.chill_t >= s.storm_t or not in_storm(s, o) or Match.untouchable(o):
				continue
			if o.chill_t <= 0.0:
				m.stats["chills"][s.team] += 1
				m.events.append({"kind": "chilled", "who": o.id, "by": s.id, "pos": o.pos})
			o.chill_t = s.storm_t
			o.chill_by = s.id


## The storm's clock and the slow's, a tick (also a client's own skater worked out ahead, OwnSkater): holy light ends it.
static func thaw(s: Skater, dt: float) -> void:
	s.storm_t = maxf(s.storm_t - dt, 0.0)
	s.chill_t = 0.0 if Match.untouchable(s) else maxf(s.chill_t - dt, 0.0)


## The blizzard's slow (Skater.skate): the speed `v` of `s` after this tick, braked down to `top`, its halved top speed,
## skating or gliding. Not one who isn't skating (as the scorch, DragonKnight.bite).
static func chilled(s: Skater, v: float, top: float, dt: float) -> float:
	if s.chill_t <= 0.0 or v <= top or s.tied_up() or s.out_of_play() or s.state == Skater.State.WRAP \
			or s.state == Skater.State.CELEBRATE:
		return v
	return maxf(v - CHILL_BRAKE * dt, top)


## Where the shield wants to face: a person's crosshair on the ice; a bot's, the way that turns a mate's wide shot on
## net (_net_way), else the puck.
static func _aim(m: Match, s: Skater, it: Intent) -> Vector3:
	if it != null and it.aim != Vector3.ZERO:
		return Match.roots_way(s, it)
	var net := _net_way(m, s)
	if net != Vector3.ZERO:
		return net
	var to := Vector3(m.puck.pos.x - s.pos.x, 0.0, m.puck.pos.z - s.pos.z)
	if to.length() > 0.3:
		return to.normalized()
	return s.forward()


## Every tick: the shield turns with the crosshair and comes down; the blizzards.
static func tick(m: Match, dt: float) -> void:
	_storms(m, dt)
	for s in m.skaters:
		if not is_bulwark(s):
			continue
		s.absorb_t = maxf(s.absorb_t - dt, 0.0)
		if s.ward_t > 0.0:
			if s.out_of_play() or s.state == Skater.State.DOWN or m.phase != Match.Phase.PLAY:
				s.ward_t = 0.0
				continue
			s.ward_t = maxf(s.ward_t - dt, 0.0)
			var it: Intent = m._its[s.id] if s.id < m._its.size() and m._its[s.id] != null else null
			var want := _aim(m, s, it)
			var a := s.ward_dir.signed_angle_to(want, Vector3.UP)
			s.ward_dir = s.ward_dir.rotated(Vector3.UP, clampf(a, -WARD_TURN * dt, WARD_TURN * dt)).normalized()


## Whether `s` may not touch the puck now: a mate's shot his own shield is about to turn.
static func cant_take(m: Match, s: Skater) -> bool:
	return _leaves_to_ward(m, s)


## A teammate's shot coming at the front of his shield is the shield's (#470: "have him deflect shots on goal"), not his
## stick's: the blade, out in front of it, took every one that came in where he faces. Not while he winds up a one-timer.
static func _leaves_to_ward(m: Match, s: Skater) -> bool:
	var pk := m.puck
	if s.ward_t <= 0.0 or pk.shot_by < 0 or pk.shot_by == s.id or m.skaters[pk.shot_by].team != s.team \
			or s.one_timer or s.swing_t >= 0.0 or pk.pos.y > WARD_HIGH:
		return false
	var d := Vector3(pk.pos.x - s.pos.x, 0.0, pk.pos.z - s.pos.z)
	var v := Vector3(pk.vel.x - s.vel.x, 0.0, pk.vel.z - s.vel.z)
	var gap := d.dot(s.ward_dir) - WARD_OUT
	var into := v.dot(s.ward_dir)
	if gap < -WARD_DEPTH or into >= 0.0:
		return false
	var across := s.ward_dir.cross(Vector3.UP)      # (where along it: as it comes to its front face, and to its middle)
	var a := (d + v * (maxf(gap - WARD_DEPTH, 0.0) / -into)).dot(across)
	var b := (d + v * (maxf(gap, 0.0) / -into)).dot(across)
	return minf(a, b) <= WARD_HALF and maxf(a, b) >= -WARD_HALF


## Each puck substep, before the goalies: a shield in its way, or his big body. True ends the substep.
static func puck_sub(m: Match) -> bool:
	var pk := m.puck
	if pk.holder >= 0 or pk.in_goal >= 0 or pk.frozen > 0.0:
		return false
	for s in m.skaters:
		if not is_bulwark(s) or s.out_of_play():
			continue
		if s.ward_t > 0.0 and _shield(m, s):
			return false
		if _absorb(m, s):
			return false
	return false


static func _shield(m: Match, s: Skater) -> bool:
	var pk := m.puck
	if pk.pos.y > WARD_HIGH:
		return false
	if pk.last_touch == s.id and pk.flight_t < 0.15:
		return false                       # (his own pass or shot leaving through it)
	var d := Vector3(pk.pos.x - s.pos.x, 0.0, pk.pos.z - s.pos.z)
	var n := s.ward_dir
	var along := d.dot(n)
	if absf(along - WARD_OUT) > WARD_DEPTH or absf(d.dot(n.cross(Vector3.UP))) > WARD_HALF:
		return false
	var flat := Vector3(pk.vel.x - s.vel.x, 0.0, pk.vel.z - s.vel.z)
	var into := flat.dot(n)
	if into >= 0.0:
		return false                       # (going away from him: it passed through from behind, or bounced already)
	var sp := flat.length()
	var out: Vector3
	if sp < WARD_MIN:
		out = s.vel
	else:
		out = s.vel + (flat - n * 2.0 * into) * WARD_KEEP
	pk.vel = Vector3(out.x, pk.vel.y * WARD_KEEP, out.z)
	var clear := pk.pos + n * (WARD_OUT + WARD_DEPTH + 0.02 - along)
	if _open_ice(clear):
		pk.pos = clear
	pk.flight_t = 0.0
	pk.end_rocket()
	pk.blast = -1
	pk.fire = -1
	var mates := pk.last_team == s.team and pk.last_touch != s.id
	var was_shot := pk.shot_by >= 0 and pk.last_team != s.team
	if was_shot:
		m.stats["blocks"][s.team] += 1
	m._shot_touch(s, false)
	pk.shot_by = -1
	pk.last_touch = s.id
	pk.last_team = s.team
	m._last_by_team[s.team] = s.id         # (#470: it goes in off his shield: his goal, as a tip is)
	m.stats["ward_deflects"][s.team] += 1
	m.events.append({"kind": "ward_hit", "who": s.id, "pos": pk.pos, "speed": sp, "shot": was_shot})
	if mates:
		s.no_pick = maxf(s.no_pick, WARD_NO_PICK)
	if mates and Puck.would_score(pk.pos, pk.vel) == 1 - s.team:
		_tipped_in(m, s)
	return true


## Whether a puck in the shield may be put down at `b`, clear of its front (#470: 4 m wide, it reaches into the
## boards and the nets): not through the boards, nor over a goal line into or through a net. Else it leaves from where it is.
static func _open_ice(b: Vector3) -> bool:
	if Rink.board_sd(b) > -Rink.PUCK_R:
		return false
	for t in 2:
		var box := Rink.net_box(Rink.own_goal(t))
		var r := Rink.PUCK_R
		if b.x > box[0].x - r and b.x < box[1].x + r and b.z > box[0].z - r and b.z < box[1].z + r:
			return false
	return true


## A teammate's shot or pass turned on their net by his shield (#470): his shot now, on goal, as the Monk's tip is his
## (Match._tips): the goalie reads it as one, a save counts, a goal is his and the shooter's the assist. One that isn't
## on net stays a loose puck (the teammate's shot, missed).
static func _tipped_in(m: Match, s: Skater) -> void:
	var pk := m.puck
	pk.shot_by = s.id
	pk.shot_speed = pk.vel.length()
	pk.shot_type = ""
	pk.warn = 0.0
	pk.read_late = 0.0
	pk.read_err = 0.0
	pk.fool = 0.0
	m.stats["shots"][s.team] += 1
	m.stats["on_target"][s.team] += 1
	m.stats["ward_shots"][s.team] += 1
	m._shot = {"who": s.id, "team": s.team, "on_target": true, "saved": false}
	m.events.append({"kind": "shot", "who": s.id, "power": clampf(pk.shot_speed / 38.0, 0.0, 1.0), "speed": pk.shot_speed,
			"lifted": pk.vel.y > 1.0, "one_timer": false, "on_target": true, "blast": false, "type": "", "warn": 0.0,
			"hidden": false, "perfect": false, "ward": true})


static func _absorb(m: Match, s: Skater) -> bool:
	var pk := m.puck
	if Vector2(s.vel.x, s.vel.z).length() >= BIG_STILL or pk.blast >= 0 or pk.through == s.id:
		return false
	if pk.pos.y > Match.puck_body_h(s) or (pk.last_touch == s.id and pk.flight_t < Match.BODY_OWN):
		return false
	var d := Vector3(pk.pos.x - s.pos.x, 0.0, pk.pos.z - s.pos.z)
	if d.length() > BIG_R or d.length() < 1e-4:
		return false
	var n := d.normalized()
	var flat := Vector3(pk.vel.x - s.vel.x, 0.0, pk.vel.z - s.vel.z)
	if flat.dot(n) >= 0.0 or flat.length() < BIG_MIN:
		return false
	var sp := flat.length()
	pk.vel = Vector3(s.vel.x, 0.0, s.vel.z)
	pk.pos = Vector3(pk.pos.x, Rink.PUCK_H, pk.pos.z)
	pk.flight_t = 0.0
	pk.fire = -1
	var was_shot := pk.shot_by >= 0 and pk.last_team != s.team
	if was_shot:
		m.stats["blocks"][s.team] += 1
		m.stats["body_blocks"][s.team] += 1
	m._shot_touch(s, false)
	pk.shot_by = -1
	pk.last_touch = s.id
	pk.last_team = s.team
	m.stats["absorbs"][s.team] += 1
	s.absorb_t = 0.35
	m.events.append({"kind": "absorb", "who": s.id, "pos": pk.pos, "speed": sp, "shot": was_shot})
	return true


# --- Bots ---------------------------------------------------------------------------------------------------------

const BOT_NET_T := 0.6          # s: a mate's wide shot meets the shield within this (#470)
const BOT_NET_SPEED := 10.0     # m/s: ... going at least this fast ...
const BOT_NET_NEAR := 11.0      # m: ... with him this near their net
const BOT_STORM_IN := 1.5       # m inside the blizzard's edge an opponent must be to count (#476) ...
const BOT_STORM_NEAR := 4.0     # m: ... one this near is enough, else two
const BOT_STORM_CHANCE := 0.06  # a tick, once they are


## With the puck: the blizzard, with an opponent close or two in it.
static func bot_carry(m: Match, s: Skater, it: Intent) -> void:
	if s.puck_ability() != "storm" or s.ability_cd > 0.0 or not s.can_act() or it.shoot:
		return
	var near := 0
	for o in m.team_skaters(1 - s.team):
		if o.is_goalie() or o.out_of_play() or Match.untouchable(o):
			continue
		var d := o.pos.distance_to(s.pos)
		near += 2 if d < BOT_STORM_NEAR else 1 if d < STORM_R - BOT_STORM_IN else 0
	if near >= 2 and m.rng.randf() < BOT_STORM_CHANCE:
		it.ability = true


## The way a bot's shield must face to turn a teammate's shot that is going wide onto their net (#470): halfway between
## where it comes from and the middle of the net, seen from where it meets the shield. ZERO when there is no such shot, or
## it won't meet the shield's front (well inside its ends) in BOT_NET_T.
static func _net_way(m: Match, s: Skater) -> Vector3:
	var pk := m.puck
	if pk.holder >= 0 or pk.shot_by < 0 or pk.shot_by == s.id or m.skaters[pk.shot_by].team != s.team \
			or m._shot.is_empty() or bool(m._shot["on_target"]) or pk.pos.y > WARD_HIGH or s.human >= 0:
		return Vector3.ZERO
	var goal := Rink.target_goal(s.team)
	var v := Vector3(pk.vel.x, 0.0, pk.vel.z)
	if v.length() < BOT_NET_SPEED or (goal.z - s.pos.z) * Rink.attack_sign(s.team) < 1.0 \
			or s.pos.distance_to(goal) > BOT_NET_NEAR:
		return Vector3.ZERO
	var l := v.normalized()
	var at := s.pos
	var n := Vector3.ZERO
	var t := 0.0
	for k in 4:                            # (where it meets the shield moves with the way it faces)
		n = (Vector3(goal.x - at.x, 0.0, goal.z - at.z).normalized() - l).normalized()
		var into := v.dot(n)
		if into > -0.12 * v.length():      # (too flat along it to turn)
			return Vector3.ZERO
		t = (Vector3(pk.pos.x - s.pos.x, 0.0, pk.pos.z - s.pos.z).dot(n) - WARD_OUT - WARD_DEPTH) / -into
		at = Vector3(pk.pos.x, 0.0, pk.pos.z) + v * t
	if t < 0.0 or t > BOT_NET_T or absf((at - s.pos).dot(n.cross(Vector3.UP))) > WARD_HALF - 0.2:
		return Vector3.ZERO
	return n


## Without the puck: the shield up when an opponent carrier near his net is coming at him or shooting through him,
## or a shot is on its way at him; in front of theirs, when a mate's shot going wide can be turned on net (#470).
static func bot_free(m: Match, s: Skater, it: Intent) -> bool:
	if s.ward_t > 0.0 and _net_way(m, s) != Vector3.ZERO:
		return true                        # (it is on its way off his shield: he stands, his stick out of it)
	if s.ability() != "ward" or s.ability_cd > 0.0 or s.ward_t > 0.0 or not s.can_act() or s.has_puck \
			or m.phase != Match.Phase.PLAY:
		return false
	var pk := m.puck
	var own := Rink.own_goal(s.team)
	if pk.holder >= 0:
		var c := m.skaters[pk.holder]
		if c.team == s.team or c.is_goalie():
			return false
		var cd := Vector3(c.pos.x - s.pos.x, 0.0, c.pos.z - s.pos.z).length()
		if cd > 12.0 or cd < 1.5 or c.pos.distance_to(own) > 18.0:
			return false
		# in the lane: he is between the carrier and his net, near the line
		var line := own - c.pos
		var t := clampf((s.pos - c.pos).dot(line) / line.length_squared(), 0.0, 1.0)
		if t < 0.1 or (c.pos + line * t - s.pos).length() > 1.6:
			return false
		if c.charge_t < 0.0 and cd > 6.0:
			return false
	elif pk.shot_by >= 0 and m.skaters[pk.shot_by].team != s.team:
		var to := Vector3(s.pos.x - pk.pos.x, 0.0, s.pos.z - pk.pos.z)
		var v := Vector3(pk.vel.x, 0.0, pk.vel.z)
		if to.length() > 10.0 or v.length() < 8.0 or v.normalized().dot(to.normalized()) < 0.9:
			return false
	elif _net_way(m, s) != Vector3.ZERO:
		if not m.practice and float(BotMind.mind(m, s).get("seen", 0.0)) < BotMind.level(m, s, "react"):
			return false                   # (he hasn't taken in where it goes yet)
	else:
		return false
	it.ability = true
	return true
