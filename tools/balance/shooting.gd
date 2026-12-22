extends "res://tools/balance/kit.gd"
## The balance suite: shooting (ticket 243). One shooter against the goalie: goals and save % by class, shot type, spot
## and what the goalie is doing, plain and with Y. Every class plays the same reps from the same seeds: where two classes'
## shots are alike (the Barbarian, the Paladin, the Sorcerer and the Cleric all shoot 30) they give the very same goals,
## and a difference between classes is surer than their intervals say. For the same reason don't add classes up for one
## figure: fourteen classes' n is not fourteen times the evidence.
##
## THE DRILLS AND THEIR KEYS
## - shoot|class|snap/wrist/slap|spot|set/moving/cross|how: the bots' aim (Bot._shot_spot: just inside the post the
##   goalie leaves more open, low two times in three). how: plain; armed (Y with the puck first: ARMED, below); smoke
##   (class "sniper": a neutral shooter through a Rogue's cloud, to set against the sniper's plain).
## - person|...: the same key with a person's aim (_person_spot: the same side, mostly high, two in five off the net).
## - through|class|spot|plain/armed: a wrist shot with an opponent standing 3.5 m ahead of him in the lane.
## - kneel|barbarian|spot|plain/armed (#400): the same with that opponent down on a knee to block it, as bots do when a
##   shooter winds up (the owner: the blast "isn't blowing people up, it just bounces off").
##
## THE SPOTS: SPOTS (eight, from 5 to 27 m) and PLACES (#377: the owner's picture, seven more from the rink's marks).
## Every spot is shot at a set and a moving goalie; "cross" only from the four close in (MOVING_SPOTS: the pass would
## go through the net from a corner).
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
## - armed: Y was really on this shot as it left (the blink: he had blinked);
## - blocked (through): the defender stopped or took it; foe_out: the blast put him out or down;
## - no_shot: a rep that went wrong (none should).

const PARTS := {"shoot": "_part_shoot"}
# Spots as (angle off straight out, degrees, + to the goalie's glove side; metres from the goal's middle). SIDES: the
# reps take turns, one side and the other.
const SPOTS := {"close": [0.0, 5.0], "slot": [0.0, 7.5], "wing_glove": [45.0, 7.0], "wing_blocker": [-45.0, 7.0],
	"high": [0.0, 12.0], "sharp": [68.0, 6.5], "point": [20.0, 20.0], "long": [0.0, 27.0]}
const SIDES := ["sharp", "point"]
const MOVING_SPOTS := ["close", "slot", "wing_glove", "wing_blocker"]
# The owner's picture (#377, "make sure we're shooting from different spots as well"): spots as (across, + to the
# goalie's glove side; metres out from the goal line), from the rink's own marks. Both end-zone faceoff dots, the slot
# between the circles, the tops of both circles (toward the blue line), and both corners low by the goal line, a metre
# out and about two metres off the boards.
const LOW := 1.0
const PLACES := {
	"dot_glove": Vector2(Rink.END_DOT.x, Rink.GOAL_Z - Rink.END_DOT.y),
	"dot_blocker": Vector2(-Rink.END_DOT.x, Rink.GOAL_Z - Rink.END_DOT.y),
	"between": Vector2(0.0, Rink.GOAL_Z - Rink.END_DOT.y),
	"top_glove": Vector2(Rink.END_DOT.x, Rink.GOAL_Z - Rink.END_DOT.y + Rink.FACEOFF_R),
	"top_blocker": Vector2(-Rink.END_DOT.x, Rink.GOAL_Z - Rink.END_DOT.y + Rink.FACEOFF_R),
	"corner_glove": Vector2(Rink.END_DOT.x + Rink.FACEOFF_R * 0.75, LOW),
	"corner_blocker": Vector2(-Rink.END_DOT.x - Rink.FACEOFF_R * 0.75, LOW)}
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
# RISE: whose Y with the puck changes his own shot: the Ranger's rocket, the Cleric's guided shot, the Druid's penguin (15% on his shot's power too) and the Sorcerer's mirrors (in ARMED: they slide
# her 1.75 m to a side in 0.2 s and she shoots from there, the same spot as her plain shot; the goalie itself never sees
# a mirror). RISE (and the Barbarian) are also shot through a defender (`through`); holy light and the burst don't
# touch the shot, and the Rogue's wrap-around (#283) is a shot of its own (abilities.gd, "sneak").
const RISE := ["ranger", "cleric", "druid"]
# ARMED (#377, the owner: "make sure we're testing all shooting abilities in the shooting tests"): whose Y with the puck
# is shot in the shooting drills, from every spot at a set and a moving goalie: RISE, the Barbarian's blast (straight at
# the net, no defender: what it does to a plain shot, if anything) and the Sorcerer's mirrors (not at "cross": she slides
# across before she has it). The Rogue's smoke is her teammate's shot ("smoke", above); the Paladin's holy light, the
# Monk's burst and the Rogue's wrap-around aren't a shot (README, "Shooting"). Of the December classes the Dragon-Knight's
# fire puck (a goal off the rebound in 0.75 s counts, as ever; what the staggered goalie lets in after that is in
# abilities.gd) and the Riftweaver's blink: as the mirrors, he goes BLINK_DIST across to the spot and shoots at once.
const ARMED := ["ranger", "cleric", "druid", "barbarian", "sorcerer", "dragon", "riftweaver"]
const SIDESTEP := ["sorcerer", "riftweaver"]     # ... of them, those whose Y moves them to the spot: not at "cross"
# THE HOLES (#377, the owner: "make sure you're taking a statistically significant number of shots from each position
# ... with and without Y active. Make sure you're also aiming them at every opening. Finally have some skating shots
# too."): every spot (SPOTS and PLACES), at a set goalie, a moving one (he skates across) and "skating" (he skates in at
# the net, RUN_IN m, at 80% of his top speed, and shoots at the spot), HOLE_N reps a cell, each aimed at one of
# tools/shot_sim.gd's nine openings in turn (HOLES; _hole_point, the same maths), a snap and a wrist shot by turns, for
# every class plain and, if he has one, with Y first (ARMED; the Rogue's smoke as in the drill above). HOLE_N 100: about
# +-10 points a spot, class and goalie, pooled over the holes. The Cleric's armed shot is aimed GUIDE_WIDE outside the
# post on the hole's side (at its height: low or high corner), so it curves in (her guided shot goes to the corner
# nearest the crosshair).
const HOLES := ["five", "glove_high", "glove_low", "blocker_high", "blocker_low", "pad_l", "pad_r", "short", "long"]
const HOLE_N := 100
const RUN_IN := 6.0
const NET_EDGE := 0.1          # m: aims stay this far inside the posts and the bar (shot_sim's)
const GUIDE_WIDE := 2.0        # m outside the post: the Cleric's armed aim (18 Dec, the "guided" drill, below: 0 to 3 m all about 20%, against 9% for her plain shot aimed the same way; 2-3 m low the best, 22-23%)
# THE GUIDED AIM (#377, the owner: "I'm guessing the cleric bot isn't trying to take advantage of the curve ... let's
# have the cleric bot aim further from the net"): the Cleric alone, armed, a wrist shot from GUIDE_SPOTS at a set and a
# moving goalie, aimed as a bot ("bot": since #400 Bot.guided_spot, wide of the post on Bot._shot_spot's side, low;
# before #400 it left at the net's middle whatever it aimed at), or as a person (LT held HOLD s) along a crosshair's ray
# through the bot's spot just inside the post ("p_post") or w m outside the post on that side at a low or a high corner's height ("w<m>_low|high");
# beside them her plain shot, a bot's ("plain") and a person's at the bot's spot ("p_plain").
const GUIDE_SPOTS := ["slot", "wing_glove", "high", "dot_glove", "top_glove", "point"]
const HOLD := 0.42             # s a person's LT is held for these (a wrist shot, short of the great band)
const GUIDE_AIMS := ["bot", "p_post", "w0_low", "w0_high", "w0.5_low", "w0.5_high", "w1_low", "w1_high", "w2_low", "w2_high",
	"w3_low", "w3_high"]
const GUIDE_N := 40
const SETTLE := [60, 20]       # ticks against the carrier standing still first: a set goalie's, a moving one's


func _part_shoot() -> void:
	var job := 0
	for goalie in (GOALIE if _drill("shoot") else []):
		for k in reps(SET_N if goalie == "set" else MOVING_N):
			for spot in (SPOTS.keys() if goalie == "set" else MOVING_SPOTS):
				for ty in TYPES:
					job += 1
					if mine(job, 1) and (ty != "slap" or goalie == "set" or k % SLAP_EVERY == 0):
						_shots(job, 1, k, ty, spot, goalie, false)
	job = 0
	for k in (reps(HOLE_N) if _drill("holes") else 0):
		for spot in SPOTS.keys() + PLACES.keys():
			for goalie in ["set", "moving", "skating"]:
				job += 1
				if mine(job, 5):
					_holes(job, k, spot, goalie)
	job = 0
	for k in (reps(GUIDE_N) if _drill("guided") else 0):
		for spot in GUIDE_SPOTS:
			for goalie in ["set", "moving"]:
				job += 1
				if not wants("cleric") or not mine(job, 6):
					continue
				_shot_rep("cleric", "wrist", spot, k, goalie, "plain", false, false, "bot",
					"guided|cleric|%s|%s|plain" % [spot, goalie])
				mine(job, 6)
				_shot_rep("cleric", "wrist", spot, k, goalie, "plain", false, false, "p_post",
					"guided|cleric|%s|%s|p_plain" % [spot, goalie])
				for a in GUIDE_AIMS:
					mine(job, 6)
					_shot_rep("cleric", "wrist", spot, k, goalie, "armed", false, false, a,
						"guided|cleric|%s|%s|%s" % [spot, goalie, a])
	job = 0
	for k in (reps(PERSON_N) if _drill("person") else 0):
		for goalie in ["moving", "cross"]:
			for spot in ["close", "slot"]:
				for ty in ["snap", "wrist"]:
					job += 1
					if mine(job, 3):
						_shots(job, 3, k, ty, spot, goalie, true)
	job = 0
	for k in (reps(THROUGH_N) if _drill("through") else 0):
		for spot in ["slot", "wing_glove", "point"]:
			job += 1
			if not mine(job, 2):
				continue
			for c in RANKED:
				if not wants(c):
					continue
				for how in ["plain", "armed"]:
					if how == "plain" or c in RISE or c == "barbarian":
						mine(job, 2)
						_shot_rep(c, "wrist", spot, k, "set", how, true)
					if c == "barbarian":
						mine(job, 2)
						_shot_rep(c, "wrist", spot, k, "set", how, true, false, "", "kneel|%s|%s|%s" % [c, spot, how], true)


## The kit's tick, with a kneeling defender's A held (#400, the "kneel" reps).
func _step(m: Match, its: Array) -> void:
	if m.has_meta("kneel"):
		(its[int(m.get_meta("kneel"))] as Intent).pass_held = true
	super(m, its)


## Whether drill `d` (shoot, holes, guided, person, through) is played: --drills=a,b plays only those (#400: a
## measurement of one change); every drill without it. The reps and their seeds are the same either way.
func _drill(d: String) -> bool:
	return not args.has("drills") or d in str(args["drills"]).split(",")


## One rep of the holes drill for everyone, from the same seed: hole and shot type by turns.
func _holes(job: int, k: int, spot: String, goalie: String) -> void:
	var hole: String = HOLES[k % HOLES.size()]
	var ty := "snap" if k % 2 == 0 else "wrist"
	for c in EVERYONE:
		if not wants(c):
			continue
		for how in ["plain", "armed"]:
			if how == "armed" and not c in ARMED:
				continue
			mine(job, 5)
			_shot_rep(c, ty, spot, k, goalie, how, false, false, "hole:" + hole,
				"holes|%s|%s|%s|%s|%s" % [c, spot, goalie, hole, how])
	if wants("rogue"):
		mine(job, 5)
		_shot_rep("sniper", ty, spot, k, goalie, "smoke", false, false, "hole:" + hole,
			"holes|sniper|%s|%s|%s|smoke" % [spot, goalie, hole])


## One rep of a cell for everyone, from the same seed.
func _shots(job: int, salt: int, k: int, ty: String, spot: String, goalie: String, person: bool) -> void:
	for c in EVERYONE:
		if not wants(c):
			continue
		mine(job, salt)
		_shot_rep(c, ty, spot, k, goalie, "plain", false, person)
		if c in ARMED and not (c in SIDESTEP and goalie == "cross"):
			mine(job, salt)
			_shot_rep(c, ty, spot, k, goalie, "armed", false, person)
	if not wants("rogue"):
		return      # (the smoke is the Rogue's)
	mine(job, salt)
	_shot_rep("sniper", ty, spot, k, goalie, "smoke", false, person)


func _shot_rep(c: String, ty: String, spot: String, k: int, goalie: String, how: String, through := false,
		person := false, aim := "", key0 := "", kneel := false) -> void:
	# Who is where: the shooter skater 0, his teammate 1 (the passer of "cross", the Rogue of "smoke"), the defender 3.
	var moving := goalie in ["moving", "skating"]     # (skating: in at the net, below)
	var cross := goalie == "cross"
	var key := "%s|%s|%s|%s|%s|%s" % ["person" if person else "shoot", c, ty, spot, goalie, how]
	if through:
		key = "through|%s|%s|%s" % [c, spot, how]
	if key0 != "":
		key = key0
	var m := _mk([c, "rogue" if how == "smoke" else "sniper", "sniper"], ["sniper", "sniper", "sniper"],
		[1, 2, 4, 5] if through else ([2, 3, 4, 5] if cross else [1, 2, 3, 4, 5]))
	var s := m.skaters[0]
	var gk := m.goalie(1)
	var goal := Rink.target_goal(0)
	var ang := 0.0
	var at := Vector3.ZERO
	if PLACES.has(spot):
		var p: Vector2 = PLACES[spot]
		var base := Vector3(-p.x, 0.0, goal.z - signf(goal.z) * p.y)
		ang = atan2(-base.x, goal.z - base.z)
		at = base + Vector3(rr.randf_range(-0.5, 0.5), 0.0, rr.randf_range(-0.5, 0.5))
	else:
		ang = deg_to_rad(float(SPOTS[spot][0])) * (-1.0 if spot in SIDES and k % 2 == 1 else 1.0)
		var d := float(SPOTS[spot][1])
		at = Vector3(-sin(ang) * d + rr.randf_range(-0.5, 0.5), 0.0, goal.z - cos(ang) * d + rr.randf_range(-0.5, 0.5))
	var turn := 1.0 if rr.randf() < 0.5 else -1.0
	var across := Vector3(cos(ang), 0.0, -sin(ang)) * turn
	var start := at - across * 5.0 if moving else at
	if goalie == "skating":
		across = _flat(goal - at).normalized()
		var back := RUN_IN
		while back > 1.0 and Rink.board_sd(at - across * back) > -1.0:
			back -= 0.5
		start = at - across * back
	elif moving and Rink.board_sd(start) > -1.0:
		across = -across
		start = at - across * 5.0
	var mirrors := c == "sorcerer" and how == "armed"
	var blinks := c == "riftweaver" and how == "armed"
	if (mirrors or blinks) and not moving:     # (moving: she slides across from his start, then skates on to the spot)
		_face(s, goal)
		across = Vector3(-cos(atan2(goal.x - at.x, goal.z - at.z)), 0.0, sin(atan2(goal.x - at.x, goal.z - at.z))) * turn
		start = at - across * Mirrors.GAP      # she ends up on the spot
		if blinks:
			for way in [across, -across]:      # (from the side he can stand on)
				start = at - way * Riftweaver.BLINK_DIST
				across = way
				if Riftweaver.clear(start):
					break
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
		if kneel:
			m.set_meta("kneel", foe.id)     # (_step: A held, down on a knee in the lane)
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
		if mirrors or blinks:
			its[0].move = across
		_step(m, its)
	elif cross:
		_step(m, _none(m))
	for i in (CATCH - 1 if cross else (ceili(Mirrors.SPREAD / Match.DT) if mirrors else 0)):
		_step(m, _none(m))
	if moving:
		s.vel = across * _top(c) * (0.8 if goalie == "skating" else 0.6)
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
	var st := {"i": 0, "away": false, "end": -1, "set": false, "speed": 0.0, "screen": false, "hold": 0}
	var res := _fly(m, s, func(its: Array) -> void:
		if not st["away"] and not s.has_puck:
			st["away"] = true          # it left last tick: the goalie as it was then
			st["set"] = gk.set_t >= Goalie.SET_TIME
			st["speed"] = m.puck.shot_speed
			st["screen"] = Goalie.screen(m, gk, m.puck)
		for e in m.events:
			if st["end"] < 0 and e["kind"] in ["save", "cover"]:
				st["end"] = st["i"]
		st["i"] += 1
		if moving:
			its[0].move = across
		if s.has_puck and not st["away"]:
			its[0].shoot = true
			its[0].target = _person_spot(m, s, off) if person else _aimed(m, s, gk, aim)
			its[0].power = 1.0
			its[0].shot_type = ASKS[ty]
			if aim.begins_with("p_") or aim.begins_with("w") or aim.begins_with("hole:") and s.guide_armed:
				# Aimed wide by hand, it is a person's, LT held HOLD s (a wrist shot) along a crosshair's ray from behind and above
				# him through the point, then let go.
				its[0].aim_from = s.pos + Vector3(0.0, 1.6, 0.0) - _flat(goal - s.pos).normalized() * 2.5
				its[0].aim = (its[0].target - its[0].aim_from).normalized()
				its[0].shoot = st["hold"] < roundi(HOLD / Match.DT)
				st["hold"] += 1)
	var shot := {}
	var on := {"armed": how == "armed" and (c == "druid" and s.penguin_t > 0.0 or mirrors and s.mirror_spot != 0)}
	if m.stats["fire_shots"][0] > 0 or m.stats["blinks"][0] > 0:
		on["armed"] = true
	for e in res["seen"]:
		match str(e["kind"]):
			"shot":
				if shot.is_empty():
					shot = e
			"rocket", "guided", "smoke_shot":
				on["armed"] = true
			"blast_hit":
				on["blast"] = true
			"block", "receive":
				if int(e["who"]) == foe.id:
					on["blocked"] = true
	if through:
		add(key, "blocked", b01(on.has("blocked")))
		add(key, "foe_out", b01(on.has("blast")))
		add(key, "screened", b01(st["screen"]))     # the goalie's screen test (Goalie.screen) as it left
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


## Where a bot-like shooter aims: "" or "bot" the bots' spot (Bot._shot_spot; the Cleric armed: Bot.guided_spot, #400); "hole:<name>" that opening as it is now
## (the Cleric armed: GUIDE_WIDE outside the post on its side, at its height); "w<m>_low|high" m outside the post on the
## bots' side, at the low or the high corner's height (the guided drill).
func _aimed(m: Match, s: Skater, gk: Skater, aim: String) -> Vector3:
	var goal := Rink.target_goal(0)
	if aim.begins_with("hole:"):
		var p := _on_goal(m.blade_spot(s), _hole_point(m, gk, s, aim.substr(5)), Rink.NET_H)
		if s.guide_armed:
			return _wide(goal, signf(p.x - goal.x), GUIDE_WIDE, p.y >= Rink.NET_H * 0.5)
		return p
	if aim == "p_post":
		return Bot._shot_spot(m, s)
	if s.guide_armed and aim in ["", "bot"]:
		return Bot.guided_spot(m, s)     # #400: a bot's guided shot is aimed wide and leaves that way
	if aim.begins_with("w"):
		var bits := aim.substr(1).split("_")
		return _wide(goal, signf(Bot._shot_spot(m, s).x - goal.x), float(bits[0]), bits[1] == "high")
	return Bot._shot_spot(m, s)


## A point on the goal line `w` m outside the post on side `side` (+1 / -1 in x), at a low or a high corner's height.
func _wide(goal: Vector3, side: float, w: float, high: bool) -> Vector3:
	var sd := side if side != 0.0 else 1.0
	return Vector3(goal.x + sd * (Rink.NET_W * 0.5 + w), Rink.NET_H - Match.GUIDE_IN if high else Match.GUIDE_LOW, goal.z)


## tools/shot_sim.gd's openings (#170), the same maths: where hole `hole` is, in the world, past the goalie's parts as it
## stands now (Goalie.parts), or for the short and long sides the middle of the gap between its outer edge and the post.
func _hole_point(m: Match, g: Skater, sh: Skater, hole: String) -> Vector3:
	var ps := Goalie.parts(g)
	var gl: Array = ps["glove"]
	var bl: Array = ps["blocker"]
	var pl: Array = ps["pad_l"]
	var pr: Array = ps["pad_r"]
	var stk: Array = ps["stick"]
	var at := Vector2.ZERO
	match hole:
		"five":
			at = Vector2((float(pl[1]) + float(pr[0])) * 0.5, (float(stk[3]) + minf(pl[3], pr[3])) * 0.5)
		"glove_high":
			at = Vector2((float(gl[0]) + float(gl[1])) * 0.5, float(gl[3]) + 0.15)
		"glove_low":
			at = Vector2((float(gl[0]) + float(gl[1])) * 0.5, float(gl[2]) - 0.1)
		"blocker_high":
			at = Vector2((float(bl[0]) + float(bl[1])) * 0.5, float(bl[3]) + 0.15)
		"blocker_low":
			at = Vector2((float(bl[0]) + float(bl[1])) * 0.5, float(bl[2]) - 0.1)
		"pad_l":
			at = Vector2(float(pl[0]) - 0.2, 0.05)
		"pad_r":
			at = Vector2(float(pr[1]) + 0.2, 0.05)
		"short", "long":
			at = _side_gap(m, g, sh, ps, hole == "short")
	return g.pos + g.right() * at.x + Vector3(0.0, at.y, 0.0)


## The point on the goal line the shot is aimed at: the line from the blade through the hole carried on to the goal line,
## kept inside the net (shot_sim's _on_goal).
func _on_goal(from: Vector3, hole: Vector3, lift: float) -> Vector3:
	var goal_z := Rink.target_goal(0).z
	var f := (goal_z - from.z) / maxf(hole.z - from.z, 0.01)
	var p := from.lerp(hole, f) if absf(hole.z - from.z) > 0.01 else hole
	var lim := Rink.NET_W * 0.5 - NET_EDGE
	p.x = clampf(p.x, -lim, lim)
	p.y = clampf(p.y, Rink.PUCK_H * 0.5, minf(Rink.NET_H - NET_EDGE, lift))
	p.z = goal_z
	return p


## shot_sim's _side_gap: the short or long side's gap at 0.85 m up, halfway between the goalie's outer edge there and
## where the line from the puck to just inside that post crosses its plane.
func _side_gap(m: Match, g: Skater, sh: Skater, ps: Dictionary, short: bool) -> Vector2:
	var y := 0.85
	var from := m.blade_spot(sh)
	var rel := (from - g.pos).dot(g.right())
	var near := 1.0 if rel > 0.3 else -1.0
	var side := near if short else -near
	var goal := Rink.own_goal(g.team)
	var along := Vector3(signf(g.right().x), 0.0, 0.0)
	var post := goal + along * side * (Rink.NET_W * 0.5 - 0.15) + Vector3(0.0, y, 0.0)
	var fw := g.forward()
	var a := (from - g.pos).dot(fw)
	var b := (post - g.pos).dot(fw)
	var f := a / maxf(a - b, 0.01)
	var cross := from.lerp(post, f)
	var post_x := (cross - g.pos).dot(g.right())
	var edge := 0.0
	for n in ps:
		var r: Array = ps[n]
		if y >= float(r[2]) and y <= float(r[3]):
			edge = minf(edge, float(r[0])) if side < 0.0 else maxf(edge, float(r[1]))
	var x := (edge + post_x) * 0.5 if (post_x - edge) * side > 0.0 else post_x
	return Vector2(x, y)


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
