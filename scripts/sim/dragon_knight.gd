class_name DragonKnight
extends RefCounted
## The Dragon-Knight (#386; a heavy), the owner's design:
## - Y with the puck, the fire puck: "Sets puck on fire, which briefly staggers goalie if it makes the save. Rebound is
##   uncontrolled and goalie is slower to react to shots for next 1 second." Y arms his next shot (Skater.fire_armed, as
##   the Barbarian's blast; lost with the puck or a pass). Shot, the puck burns (Puck.fire) till anything touches it; a
##   goalie who stops it can't catch or smother it: it comes off him hot (FIRE_KEEP of its speed, a wide random way), and
##   for STAGGER_TIME he reads every shot STAGGER_LATE s later (Skater.stagger_t; Goalie._start_read).
## - Y without the puck, the fire breath. At first "a 45 degree cone towards cursor. Explodes lights and mediums, knocks
##   down heavies."; since #508, Sean: "significantly larger, but instead of just killing people I want it to have the
##   light hit stagger and slow them by 30%". A cone BREATH_LEN long, BREATH_HALF either side of the way he aims
##   (Match.roots_way: the crosshair on the ice, a bot's target), lands BREATH_HIT s after the press: every opponent in
##   it is staggered as by a light body check (Match._reel: nothing but skating for REEL s; he keeps the puck) and
##   skates BREATH_SLOW slower for BREATH_SLOW_TIME, his legs aflame (Skater.singe_t); one in holy light shrugs it off.
##   Never a goalie or a teammate.
## - Passive, scorched ice (the owner: "I like the scorched ice passive a lot!"): skating faster than TRAIL_SPEED he leaves
##   a trail of fire on the ice that burns TRAIL_LIFE s; an opponent who crosses it (within TRAIL_R of it) loses
##   SCORCH_SLOW of the speed he has over the first BITE_TIME, whatever it is, skating or gliding (bite, #456: "it seems
##   like the dragon's trail doesn't slow people"), and his top speed is lowered as much for SCORCH_TIME
##   (Skater.scorch_t, Skater.top_speed via Kits.speed_k), braked SCORCH_BRAKE while still above it. Holy light and a
##   Cleric's shield shrug it off (Match.untouchable), and put it out.
## Claude's numbers, first guesses: tuned lightly with selfplay.

const BREATH_COOLDOWN := 15.0   # (9 first, then 12; 20 for a day, #475, and back: #495)
const FIRE_COOLDOWN := 9.0
const BREATH_LEN := 6.0         # m (4 first, then 3.5; #508)
const BREATH_HALF := PI / 6.0   # 30 degrees either side: a 60 degree cone (45 till #508): four times the ice it was
const BREATH_HIT := 0.18        # s after the press the flames reach out
const BREATH_FX := 0.7          # s the flames show (Skater.breath_t)
const BREATH_SLOW := 0.3        # of his speed, and of his top speed, one caught in it loses (Sean's, #508) ...
const BREATH_SLOW_TIME := 2.0   # ... for this long (s; Claude's, as are the cone's numbers)
const BREATH_DRAG := 4.0        # m/s/s: he slows while he breathes fire ...
const STAGGER_TIME := 1.0       # s a goalie who stopped the fire puck is staggered ...
const STAGGER_LATE := 0.12      # ... reading every shot this much later
const FIRE_KEEP := 0.5          # of its speed the burning puck keeps off the goalie (a plain rebound keeps 0.27-0.32)
const FIRE_WIDE := 1.4          # how far to either side of straight out it may come off him (x his right)
const FIRE_MIN := 5.0           # m/s: slower than this the puck's fire goes out
const TRAIL_SPEED := 2.5        # m/s: faster than this he leaves fire behind
const TRAIL_GAP := 0.35         # m between the trail's points
const TRAIL_LIFE := 1.0         # s each point burns
const TRAIL_R := 0.55           # m: an opponent's middle this close to a point is in the fire
const TRAIL_SKIP := 0.25        # s: the points he laid this recently don't count (they are under his own skates)
const SCORCH_SLOW := 0.25       # of his speed, and of his top speed, a scorched skater loses ...
const SCORCH_TIME := 0.8        # ... for this long (s; 0.5 first: too short to feel, #456)
const BITE_TIME := 0.25         # s: the share of the speed he had goes over this, and his skates don't push (#456)
const SCORCH_BRAKE := 9.0       # m/s/s more he loses while above that lowered top speed (none first: he coasted on, #456)


static func is_dragon(s: Skater) -> bool:
	return s.ability() == "breath"


## Y with the puck: arms the fire puck. False when it's armed already.
static func arm(m: Match, s: Skater) -> bool:
	if s.fire_armed:
		return false
	s.fire_armed = true
	s.ability_cd = FIRE_COOLDOWN
	m.stats["fire_arms"][s.team] += 1
	m.events.append({"kind": "fire_arm", "who": s.id})
	return true


## Y without the puck: the breath starts (it lands BREATH_HIT later, tick).
static func breath(m: Match, s: Skater, it: Intent) -> bool:
	if s.breath_t >= 0.0:
		return false
	s.breath_dir = Match.roots_way(s, it)
	s.facing = atan2(s.breath_dir.x, s.breath_dir.z)
	s.breath_t = 0.0
	s.breath_hit = false
	s.ability_cd = BREATH_COOLDOWN
	s.charge_t = -1.0
	s.charge = -1.0
	m.stats["breaths"][s.team] += 1
	m.events.append({"kind": "breath", "who": s.id, "pos": s.pos, "dir": s.breath_dir})
	return true


## Whether `o`'s body is in a breath from `from` along unit `way` (the bots' look-ahead too).
static func in_cone(from: Vector3, way: Vector3, o: Skater) -> bool:
	var d := Vector3(o.pos.x - from.x, 0.0, o.pos.z - from.z)
	var along := d.dot(way)
	if along < -Rink.SKATER_R or along > BREATH_LEN + Rink.SKATER_R:
		return false
	var off := (d - way * along).length()
	return off <= maxf(along, 0.0) * tan(BREATH_HALF) + Rink.SKATER_R


## The opponents a breath from `s` along `way` would reach now.
static func burned_by(m: Match, s: Skater, way: Vector3) -> Array[Skater]:
	var out: Array[Skater] = []
	for o in m.skaters:
		if o.team == s.team or o.is_goalie() or o.out_of_play() or o.state == Skater.State.DOWN \
				or o.state == Skater.State.GETUP:
			continue
		if in_cone(s.pos, way, o):
			out.append(o)
	return out


static func _breath_lands(m: Match, s: Skater) -> void:
	s.breath_hit = true
	var n := 0
	for o in burned_by(m, s, s.breath_dir):
		if Match.untouchable(o):
			m._shrug(o, s, "breath", o.pos)
			continue
		var dir := Vector3(o.pos.x - s.pos.x, 0.0, o.pos.z - s.pos.z)
		dir = dir.normalized() if dir.length() > 0.05 else s.breath_dir
		n += 1
		m._reel(o, dir, Match.STUMBLE_WOBBLE)
		o.singe_t = BREATH_SLOW_TIME
		m.stats["breath_hits"][s.team] += 1
		m.events.append({"kind": "breath_hit", "who": s.id, "target": o.id, "tier": "stagger", "pos": o.pos, "puck": o.has_puck})
	m.events.append({"kind": "breath_fire", "who": s.id, "pos": s.pos, "dir": s.breath_dir, "hits": n})


## Every tick: the breath's clock and its landing, the armed shot lost, the burning puck's end, the goalies' stagger,
## the fire trail and who it scorches.
static func tick(m: Match, dt: float) -> void:
	var pk := m.puck
	if pk.fire >= 0 and (pk.holder >= 0 or pk.shot_by != pk.fire or pk.in_goal >= 0 or pk.frozen > 0.0
			or m.phase != Match.Phase.PLAY or Vector2(pk.vel.x, pk.vel.z).length() < FIRE_MIN):
		if pk.in_goal >= 0 and pk.shot_by == pk.fire:
			m.stats["fire_goals"][m.skaters[pk.fire].team] += 1
		pk.fire = -1
	for s in m.skaters:
		s.stagger_t = maxf(s.stagger_t - dt, 0.0)
		cool(s, dt)
		if not is_dragon(s):
			continue
		s.fire_out = pk.fire == s.id
		if s.fire_armed and not s.has_puck:
			s.fire_armed = false
			m.events.append({"kind": "charge_lost", "who": s.id, "what": "fire"})
			m.stats["charge_lost"][s.team] += 1
		if s.breath_t >= 0.0:
			s.breath_t += dt
			if s.out_of_play() or s.state == Skater.State.DOWN:
				s.breath_t = -1.0
			else:
				if not s.breath_hit and s.breath_t >= BREATH_HIT - 0.0001 and m.phase == Match.Phase.PLAY:
					_breath_lands(m, s)
				var v := s.vel.length()
				if v > 0.0 and s.breath_t < BREATH_HIT + 0.2:
					s.vel = s.vel * (maxf(v - BREATH_DRAG * dt, 0.0) / v)
				if s.breath_t >= BREATH_FX:
					s.breath_t = -1.0
		_trail(m, s)


## The clocks of the scorch and the breath's slow, a tick (also a client's own skater worked out ahead, OwnSkater): holy
## light puts them out.
static func cool(s: Skater, dt: float) -> void:
	s.scorch_t = 0.0 if Match.untouchable(s) else maxf(s.scorch_t - dt, 0.0)
	s.singe_t = 0.0 if Match.untouchable(s) else maxf(s.singe_t - dt, 0.0)


## The share of his speed his fire takes off `s` now: the breath's (#508) or the scorched ice's, the larger, never both.
static func slowed(s: Skater) -> float:
	return BREATH_SLOW if s.singe_t > 0.0 else (SCORCH_SLOW if s.scorch_t > 0.0 else 0.0)


## Whether `s` was caught by the fire less than BITE_TIME ago (from its clocks alone, so a client works out the same).
## The breath bites once; his trail doesn't bite one the breath has slowed already.
static func biting(s: Skater) -> bool:
	if s.singe_t > 0.0:
		return s.singe_t > BREATH_SLOW_TIME - BITE_TIME + 0.001
	return s.scorch_t > SCORCH_TIME - BITE_TIME + 0.001


## The scorched ice, or the breath (#508), biting (#456; Skater._skate): the speed `v` of `s` after this tick. First a share of the speed it has,
## however slow (half of those caught are already below the lowered top speed); then the brake down to `top`, its lowered
## top speed. Not one who isn't skating: down, thrown, pinned, on the wrap-around's path or celebrating.
static func bite(s: Skater, v: float, top: float, dt: float) -> float:
	if slowed(s) <= 0.0 or s.tied_up() or s.out_of_play() or s.state == Skater.State.WRAP \
			or s.state == Skater.State.CELEBRATE:
		return v
	if biting(s):
		return v * pow(1.0 - slowed(s), dt / BITE_TIME)
	return maxf(v - SCORCH_BRAKE * dt, top) if v > top else v


static func _trail(m: Match, s: Skater) -> void:
	var now := m._time
	while s.trail_t.size() > 0 and now - s.trail_t[0] > TRAIL_LIFE:
		s.trail.remove_at(0)
		s.trail_t.remove_at(0)
	if s.out_of_play() or m.phase != Match.Phase.PLAY:
		s.trail.clear()
		s.trail_t.clear()
		return
	var flat := Vector3(s.pos.x, 0.0, s.pos.z)
	if Vector2(s.vel.x, s.vel.z).length() > TRAIL_SPEED and (s.trail.is_empty()
			or s.trail[s.trail.size() - 1].distance_to(flat) >= TRAIL_GAP):
		s.trail.append(flat)
		s.trail_t.append(now)
	if s.trail.is_empty():
		return
	for o in m.skaters:
		if o.team == s.team or o.is_goalie() or o.out_of_play() or o.scorch_t > 0.0:
			continue
		for k in s.trail.size():
			if now - s.trail_t[k] < TRAIL_SKIP:
				continue
			if Vector2(o.pos.x - s.trail[k].x, o.pos.z - s.trail[k].z).length() <= TRAIL_R:
				if Match.untouchable(o):
					m._shrug(o, s, "scorch", o.pos)
					break
				o.scorch_t = SCORCH_TIME
				m.stats["scorches"][s.team] += 1
				m.events.append({"kind": "scorched", "who": o.id, "by": s.id, "pos": o.pos})
				break


## A shot leaves: an armed one burns.
static func let_go(m: Match, s: Skater, is_shot: bool) -> void:
	m.puck.fire = -1
	if is_shot and s.fire_armed:
		m.puck.fire = s.id
		s.fire_armed = false
		m.stats["fire_shots"][s.team] += 1


## A goalie stops the burning puck (Match._saves, its save counted): no catch, no smother, it comes off him hot and
## wide, and he is staggered. True: done (Goalie.save isn't called).
static func on_save(m: Match, g: Skater, hit: Dictionary) -> bool:
	var pk := m.puck
	if pk.fire < 0:
		return false
	var by := pk.fire
	pk.fire = -1
	var sp := pk.vel.length()
	if g.move_t < 0.0:
		Goalie.start_move(g, Goalie.move_for(float(hit.get("x", 0.0)), float(hit.get("y", 0.3))), Goalie.MOVE_OUT * 0.8)
	g.set_state(Skater.State.SAVE)
	g.stagger_t = STAGGER_TIME
	m.dead_by = -1
	m.stats["fire_saves"][m.skaters[by].team] += 1
	m.events.append({"kind": "save", "who": g.id, "pos": pk.pos, "speed": sp, "part": String(hit.get("part", "torso")),
			"move": Goalie.MOVE_NAMES[g.save_move], "reflex": true, "fire": true})
	m.events.append({"kind": "fire_save", "who": g.id, "by": by, "pos": pk.pos})
	var out := g.forward()
	var dir := (out + g.right() * m.rng.randf_range(-FIRE_WIDE, FIRE_WIDE)).normalized()
	pk.vel = dir * sp * FIRE_KEEP + Vector3(0.0, m.rng.randf_range(0.5, 3.0), 0.0)
	pk.pos = g.pos + out * 0.6 + g.right() * float(hit.get("x", 0.0)) * 0.5 + Vector3(0.0, maxf(pk.pos.y, Rink.PUCK_H), 0.0)
	pk.flight_t = 0.0
	pk.shot_by = -1
	pk.last_touch = g.id
	pk.last_team = g.team
	return true


## How much later a goalie reads a shot now (Goalie._start_read): staggered by a fire puck.
static func late(g: Skater) -> float:
	return STAGGER_LATE if g.stagger_t > 0.0 else 0.0


# --- Bots ---------------------------------------------------------------------------------------------------------

const BOT_FIRE_RANGE := 16.0   # m from the net: arms the fire puck inside this, with a decent angle
const BOT_FIRE_CHANCE := 0.04  # a tick


## With the puck: armed, shoot from a good spot; not, arm it now and then on the way in.
static func bot_carry(m: Match, s: Skater, it: Intent) -> void:
	if s.puck_ability() != "fire_puck" or not s.can_act() or m.phase != Match.Phase.PLAY or it.shoot or it.pass_held:
		return
	var g := Rink.target_goal(s.team)
	var to_g := Vector3(g.x - s.pos.x, 0.0, g.z - s.pos.z)
	var dist := to_g.length()
	var depth := (g.z - s.pos.z) * Rink.attack_sign(s.team)
	if s.fire_armed:
		if dist < 11.0 and depth > 2.0 and absf(s.pos.x) < 7.0 and s.had_t > 0.2:
			it.shoot = true
			it.target = Bot._shot_spot(m, s)
			it.power = 1.0
			it.shot_type = Match.WRIST
		return
	if s.ability_cd <= 0.0 and dist < BOT_FIRE_RANGE and depth > 3.0 and m.rng.randf() < BOT_FIRE_CHANCE:
		it.ability = true


## Without the puck: breathe fire when the cone would reach the carrier, or two opponents.
static func bot_free(m: Match, s: Skater, it: Intent) -> bool:
	if s.ability() != "breath" or s.ability_cd > 0.0 or not s.can_act() or s.has_puck or m.phase != Match.Phase.PLAY:
		return false
	var best := Vector3.ZERO
	var best_n := 0
	for o in m.team_skaters(1 - s.team):
		if o.out_of_play() or Match.untouchable(o):
			continue
		var d := Vector3(o.pos.x - s.pos.x, 0.0, o.pos.z - s.pos.z)
		if d.length() > BREATH_LEN or d.length() < 0.2:
			continue
		var way := d.normalized()
		var n := 0
		var carrier := false
		for t in burned_by(m, s, way):
			n += 1
			carrier = carrier or t.has_puck
		var score := n + (2 if carrier else 0)
		if score > best_n:
			best_n = score
			best = way
	if best_n < 2:
		return false
	it.ability = true
	it.target = s.pos + best * 3.0
	it.move = best
	return true
