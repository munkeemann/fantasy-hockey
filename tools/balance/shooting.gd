extends "res://tools/balance/kit.gd"
## The balance suite: shooting (ticket 243). One shooter against the goalie: goals and save % by class, shot type, spot
## and what the goalie is doing, plain and with Y. Every class plays the same reps from the same seeds: where two classes'
## shots are alike (the Barbarian, the Paladin, the Sorcerer and the Cleric all shoot 30) they give the very same goals,
## and a difference between classes is surer than their intervals say. For the same reason don't add classes up for one
## figure: ten classes' n is not ten times the evidence.
##
## THE DRILLS AND THEIR KEYS
## - shoot|class|snap/wrist/slap|spot|set/moving/cross|how: the bots' aim (Bot._shot_spot: just inside the post the
##   goalie leaves more open, low two times in three). how: plain; armed (Y with the puck first: RISE, below); smoke
##   (class "sniper": a neutral shooter through a Rogue's cloud, to set against the sniper's plain).
## - person|...: the same key with a person's aim (_person_spot: the same side, mostly high, two in five off the net).
## - through|class|spot|plain/armed: a wrist shot with an opponent standing 3.5 m ahead of him in the lane.
##
## THE GOALIE: "set": he stands still with the puck a second, and shoots. "moving": he skates across the spot as he
## shoots, the goalie sliding with him. "cross": a teammate at the other side has it, passes it across, and he shoots
## 0.15 s after the catch, the goalie on its way over. The reps aren't as many a type (SLAP_EVERY) or a goalie: add up
## snaps and wrists, moving and cross, and keep the slaps and the set goalie apart.
##
## THE METRICS
## - goal: the puck went in, straight or off the goalie within 0.75 s; only the one shot counts (never his own rebound);
## - on: the sim's own on-target test as it left (Puck.would_score); save: of those that were a goal or a save, saved;
## - speed: m/s off the stick; time: s from a bot's decision to shoot (with the slap's 0.3 s wind-up) until it is saved
##   or in. A person first holds LT: up to 0.15 s for a snap, 0.75 s for a slap or a wrist at its top;
## - gk_set: the goalie was set as it left (Goalie.SET_TIME: then it reads the shot twice as fast);
## - armed: Y was really on this shot as it left; opening: a sneak attack that caught the goalie sliding;
## - blocked (through): the defender stopped or took it; foe_out: the blast put him out or down;
## - no_shot: a rep that went wrong (none should).

const PARTS := {"shoot": "_part_shoot"}
# Spots as (angle off straight out, degrees, + to the goalie's glove side; metres from the goal's middle). SIDES: the
# reps take turns, one side and the other.
const SPOTS := {"close": [0.0, 5.0], "slot": [0.0, 7.5], "wing_glove": [45.0, 7.0], "wing_blocker": [-45.0, 7.0],
	"high": [0.0, 12.0], "sharp": [68.0, 6.5], "point": [20.0, 20.0], "long": [0.0, 27.0]}
const SIDES := ["sharp", "point"]
const MOVING_SPOTS := ["close", "slot", "wing_glove", "wing_blocker"]
const TYPES := ["snap", "wrist", "slap"]
const ASKS := {"snap": Match.SNAP, "wrist": Match.WRIST, "slap": Match.SLAP}
const GOALIE := ["set", "moving", "cross"]
const CATCH := 9              # ticks from the catch to the shot (0.15 s: a bot's; Y on the first of them)
# Reps a cell at scale 1. A set goalie lets in next to nothing and a slap next to nothing from anyone (so few reps say
# it); the reps go where shots score: snaps and wrists at a goalie on the move (SLAP_EVERY: a slap there only every 4th).
const SET_N := 15
const MOVING_N := 80
const SLAP_EVERY := 4
const PERSON_N := 40
const THROUGH_N := 50
# RISE: whose Y with the puck changes his own shot: the Ranger's rocket, the Cleric's guided shot, the Rogue's sneak
# attack, the Druid's penguin (15% on his shot's power too) and the Sorcerer's mirrors (at a set goalie only: they slide
# her 1.75 m to a side in 0.2 s and she shoots from there, the same spot as her plain shot; the goalie itself never sees
# a mirror). The Barbarian's blast does nothing without a defender, so it is only in `through`; holy light and the burst
# don't touch the shot.
const RISE := ["ranger", "cleric", "rogue", "druid"]
const SETTLE := [60, 20]       # ticks against the carrier standing still first: a set goalie's, a moving one's


func _part_shoot() -> void:
	var job := 0
	for goalie in GOALIE:
		for k in reps(SET_N if goalie == "set" else MOVING_N):
			for spot in (SPOTS.keys() if goalie == "set" else MOVING_SPOTS):
				for ty in TYPES:
					job += 1
					if mine(job, 1) and (ty != "slap" or goalie == "set" or k % SLAP_EVERY == 0):
						_shots(job, 1, k, ty, spot, goalie, false)
	job = 0
	for k in reps(PERSON_N):
		for goalie in ["moving", "cross"]:
			for spot in ["close", "slot"]:
				for ty in ["snap", "wrist"]:
					job += 1
					if mine(job, 3):
						_shots(job, 3, k, ty, spot, goalie, true)
	job = 0
	for k in reps(THROUGH_N):
		for spot in ["slot", "wing_glove", "point"]:
			job += 1
			if not mine(job, 2):
				continue
			for c in NINE:
				if not wants(c):
					continue
				for how in ["plain", "armed"]:
					if how == "plain" or c in RISE or c == "barbarian":
						mine(job, 2)
						_shot_rep(c, "wrist", spot, k, "set", how, true)


## One rep of a cell for everyone, from the same seed.
func _shots(job: int, salt: int, k: int, ty: String, spot: String, goalie: String, person: bool) -> void:
	for c in TEN:
		if not wants(c):
			continue
		mine(job, salt)
		_shot_rep(c, ty, spot, k, goalie, "plain", false, person)
		if c in RISE or c == "sorcerer" and goalie == "set":
			mine(job, salt)
			_shot_rep(c, ty, spot, k, goalie, "armed", false, person)
	if not wants("rogue"):
		return      # (the smoke is the Rogue's)
	mine(job, salt)
	_shot_rep("sniper", ty, spot, k, goalie, "smoke", false, person)


func _shot_rep(c: String, ty: String, spot: String, k: int, goalie: String, how: String, through := false,
		person := false) -> void:
	# Who is where: the shooter skater 0, his teammate 1 (the passer of "cross", the Rogue of "smoke"), the defender 3.
	var moving := goalie == "moving"
	var cross := goalie == "cross"
	var key := "%s|%s|%s|%s|%s|%s" % ["person" if person else "shoot", c, ty, spot, goalie, how]
	if through:
		key = "through|%s|%s|%s" % [c, spot, how]
	var m := _mk([c, "rogue" if how == "smoke" else "sniper", "sniper"], ["sniper", "sniper", "sniper"],
		[1, 2, 4, 5] if through else ([2, 3, 4, 5] if cross else [1, 2, 3, 4, 5]))
	var s := m.skaters[0]
	var gk := m.goalie(1)
	var goal := Rink.target_goal(0)
	var ang := deg_to_rad(float(SPOTS[spot][0])) * (-1.0 if spot in SIDES and k % 2 == 1 else 1.0)
	var d := float(SPOTS[spot][1])
	var at := Vector3(-sin(ang) * d + rr.randf_range(-0.5, 0.5), 0.0, goal.z - cos(ang) * d + rr.randf_range(-0.5, 0.5))
	var turn := 1.0 if rr.randf() < 0.5 else -1.0
	var across := Vector3(cos(ang), 0.0, -sin(ang)) * turn
	var start := at - across * 5.0 if moving else at
	if moving and Rink.board_sd(start) > -1.0:
		across = -across
		start = at - across * 5.0
	var mirrors := c == "sorcerer" and how == "armed"
	if mirrors:
		_face(s, goal)
		across = Vector3(-cos(atan2(goal.x - at.x, goal.z - at.z)), 0.0, sin(atan2(goal.x - at.x, goal.z - at.z))) * turn
		start = at - across * Mirrors.GAP      # she ends up on the spot
	s.pos = start
	_face(s, goal)
	var mate := m.skaters[1]
	if cross:      # his teammate has it on the other side, and passes it across
		var x := at.x if absf(at.x) > 2.0 else turn * 0.1
		mate.pos = Vector3(-signf(x) * maxf(absf(at.x), 5.5), 0.0, at.z)
		_face(mate, s.pos)
		m.give_puck(mate)
	else:
		m.give_puck(s)
	var out := _flat(m.puck.pos - goal)
	gk.pos = goal + out.normalized() * Goalie.home_depth(out.length())    # about where it would be by now
	_face(gk, m.puck.pos)
	var foe := m.skaters[3]
	if through:
		foe.pos = s.pos + _flat(goal - s.pos).normalized() * 3.5 + Vector3(rr.randf_range(-0.25, 0.25), 0.0, 0.0)
		_face(foe, s.pos)
	# The person's misses: thrown here, so every class gets the same.
	var off := Vector2(rr.randfn(0.85, 0.4), rr.randfn(1.05, 0.4))
	for i in SETTLE[1 if moving else 0]:
		_step(m, _none(m))
	if cross and not _feed(m, mate, s):
		add(key, "no_shot", 1.0)     # the pass never got to him
		return
	if how == "armed":
		var its := _none(m)
		its[0].ability = true
		if mirrors:
			its[0].move = across
		_step(m, its)
	elif cross:
		_step(m, _none(m))
	for i in (CATCH - 1 if cross else (ceili(Mirrors.SPREAD / Match.DT) if mirrors else 0)):
		_step(m, _none(m))
	if moving:
		s.vel = across * _top(c) * 0.6
		for i in 120:
			var lead := maxf(s.vel.dot(across) * Match.SLAP_WINDUP - 0.3, 0.3) if ty == "slap" else 0.3   # it leaves at the spot
			if (at - s.pos).dot(across) <= lead:
				break
			var its := _none(m)
			its[0].move = across
			_step(m, its)
	if how == "smoke":
		var r := m.skaters[1]
		r.smoke_at = goal + _flat(s.pos - goal).normalized() * Bot.SMOKE_OUT
		r.smoke_t = 0.0
	var st := {"i": 0, "away": false, "end": -1, "set": false, "speed": 0.0}
	var res := _fly(m, s, func(its: Array) -> void:
		if not st["away"] and not s.has_puck:
			st["away"] = true          # it left last tick: the goalie as it was then
			st["set"] = gk.set_t >= Goalie.SET_TIME
			st["speed"] = m.puck.shot_speed
		for e in m.events:
			if st["end"] < 0 and e["kind"] in ["save", "cover"]:
				st["end"] = st["i"]
		st["i"] += 1
		if moving:
			its[0].move = across
		if s.has_puck and not st["away"]:
			its[0].shoot = true
			its[0].target = _person_spot(m, s, off) if person else Bot._shot_spot(m, s)
			its[0].power = 1.0
			its[0].shot_type = ASKS[ty])
	var shot := {}
	var on := {"armed": how == "armed" and (c == "druid" and s.penguin_t > 0.0 or mirrors and s.mirror_spot != 0)}
	for e in res["seen"]:
		match str(e["kind"]):
			"shot":
				if shot.is_empty():
					shot = e
			"rocket", "guided", "smoke_shot":
				on["armed"] = true
			"sneak":
				on["armed"] = true
				on["opening"] = e["hit"]
			"blast_hit":
				on["blast"] = true
			"block", "receive":
				if int(e["who"]) == foe.id:
					on["blocked"] = true
	if through:
		add(key, "blocked", b01(on.has("blocked")))
		add(key, "foe_out", b01(on.has("blast")))
	if shot.is_empty():
		add(key, "no_shot", 1.0)     # never seen: a rep that went wrong
		return
	add(key, "goal", b01(res["goal"]))
	add(key, "on", b01(shot["on_target"]))
	if shot["on_target"] and (res["goal"] or res["saved"]):
		add(key, "save", b01(not res["goal"]))
		add(key, "time", (st["end"] if st["end"] >= 0 else st["i"]) * Match.DT)
	add(key, "speed", st["speed"])
	add(key, "gk_set", b01(st["set"]))
	if how != "plain":
		add(key, "armed", b01(on["armed"] or shot["blast"]))
	if on.has("opening"):
		add(key, "opening", b01(on["opening"]))


## `mate` passes it across to `s`'s blade, at a bot's speed; true once he has it.
func _feed(m: Match, mate: Skater, s: Skater) -> bool:
	for i in 120:
		var its := _none(m)
		if mate.has_puck:
			Bot._pass_to(mate, s, its[mate.id])
		_step(m, its)
		if s.has_puck:
			return true
	return false


## Where a person puts it, from the owner's session logs of 14 Dec (tools/shot_review.py, 59 shots in matches): nearly
## always at a side, 87% of them high, a third wide of the post and about half on the net. The side is the bot's pick
## (the one the goalie leaves more open); `off`: across as a share of half the net, and the height.
func _person_spot(m: Match, s: Skater, off: Vector2) -> Vector3:
	var p := Bot._shot_spot(m, s)
	return Vector3(signf(p.x) * off.x * Rink.NET_W * 0.5, maxf(off.y, 0.03), p.z)
