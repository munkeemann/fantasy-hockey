extends "res://tools/balance/kit.gd"
## The balance suite: body checks, stick checks and blocking shots (ticket 243).
##
## KEYS AND METRICS
## "check|attacker|defender|open or boards|plain or armed", "stick|attacker|defender|open|plain or armed". Armed: the
## defender presses Y with the puck as the attacker gets within ARM_AT (the Paladin's holy light, the Druid's penguin, the
## Riftweaver's blink, straight on the way he skates).
## - tried: the attacker got near enough to check within 2.5 s. Everything below is out of those that did (so the blink's
##   worth is in "tried" too: checks that never came).
## - check: missed, nothing, stumble, back, down, explode, pin, brace (the Paladin against the boards), holy: which one
##   it was. closing: the impact, m/s (landed ones only); score: the same weighed by size (what picks the tier).
## - loose: the puck knocked off the carrier. won: the attacker is the first on it afterwards, both chasing it (3 s);
##   regained: the carrier is.
## - out_s: s the carrier can't act (down and getting up, pinned, gone until the respawn); slow_s: s he is on his feet but
##   slowed after it. own_s: s from the attacker's press until he is free and unslowed again.
## - tangled (stick): the Druid's thorns caught the checker's stick. lit (armed): the ability was on at the check (a
##   Cleric near enough silences it; the holy light can run out); the blink: he had blinked.
## "after|outcome": the same times, loose and won by how the body check ended, every plain pair of the NINE together
## ("after_new|outcome": the pairs with a December class in them, so the first stays what it was).
## "block|class|how": blocked (the blocker is the first thing the shot touches), goal, and for "race" kneeling (down in
## time to count when the shot left). how: "race" skating into the lane from 2 to 6 m off and dropping to a knee with the
## slide, "dash" the same but staying up, "ward" (the Bulwark) staying up with his shield raised WARD_AT s before the shot
## can leave, toward the puck. "block|any|set" kneeling and "block|any|stand" standing up to 1.5 m off the
## shot's line: one skater for all, since every class gave the same result shot for shot (nothing in the code's block
## looks at the class), and "side" kneeling side-on to the shot. "block|nobody|none": no blocker.
## "cover|set, stand or side|how far the shot's line is off his middle|its height there": the same shots, where he stops
## them. low: under 0.55 m (standing stops no higher), mid: under 0.95 m (kneeling stops no higher), high.

const PARTS := {"check": "_part_check_body", "stick": "_part_check_stick", "block": "_part_block"}
const CHECKS := 75             # an attacker, a defender and a setting (x 8 for a class's average)
const STICKS := 75
const RACES := 420             # a class racing into the lane (and the shots at one already in it, or at nobody)
const DASHES := 160            # a class racing into it and staying up
const ARM_AT := 5.0            # m
const WARD_AT := 0.5           # s
const AIM_ERR := 0.25          # rad: the check goes up to this far off the perfect way
const TIERS := ["missed", "nothing", "stumble", "back", "down", "explode", "pin", "brace", "holy"]


func _part_check_body() -> void:
	_part_check(false)


func _part_check_stick() -> void:
	_part_check(true)


## Every class's body check (or stick check) on every class carrying the puck. The attacker skates at him from 3 to 9 m
## with some speed already, from any side, sprinting and leading him, and checks as he comes in reach; the carrier skates
## on at 0 to all of his top speed. "boards": the carrier along the side boards, the attacker from the ice side.
## Each rep number is nine set-ups, dealt so that every attacker over the nine carriers, and every carrier over the nine
## attackers, meets all nine once: a class's average is then over 9 x as many different moments as a pair's (with one
## set-up for all the pairs its interval would be far too narrow). The December classes (NEW) are dealt in on top: the
## nine's own pairs keep their set-ups, and a new class meets the nine with all nine once too.
func _part_check(stick: bool) -> void:
	for k in reps(STICKS if stick else CHECKS):
		for where in (["open"] if stick else ["open", "boards"]):
			for a in RANKED.size():
				for d in RANKED.size():
					if not (wants(RANKED[a]) or wants(RANKED[d])):
						continue
					var n := k * 9 + (a + d) % 9
					if mine(n, 6 if where == "open" else 7):
						_check_rep(RANKED[a], RANKED[d], where, stick, false)
					# the with-the-puck abilities a carrier would meet the hit with
					if RANKED[d] in ["paladin", "druid", "riftweaver"] and mine(n, 6 if where == "open" else 7):
						_check_rep(RANKED[a], RANKED[d], where, stick, true)


func _check_rep(a: String, d: String, where: String, stick: bool, armed: bool) -> void:
	var m := _mk([a, "sniper", "sniper"], [d, "sniper", "sniper"], [1, 2, 4, 5])
	var h := m.skaters[0]
	var c := m.skaters[3]
	# (the Rogue's pickpocket is a passive of its own, not a check: off here)
	h.pick_from = c.id
	h.pick_cd = 99.0
	c.pick_from = h.id
	c.pick_cd = 99.0
	var way := rr.randf_range(-PI, PI)
	var frac := rr.randf()
	var from := rr.randf_range(-PI, PI)
	var gap := rr.randf_range(3.0, 9.0)
	var run := rr.randf_range(0.2, 0.9)
	var aim_err := rr.randf_range(-AIM_ERR, AIM_ERR)
	c.pos = Vector3(rr.randf_range(-2.0, 2.0), 0.0, rr.randf_range(-3.0, 3.0))
	if where == "boards":
		var wall := 1.0 if from > 0.0 else -1.0
		c.pos = Vector3((Rink.HALF_W - 0.9) * wall, 0.0, c.pos.z * 2.5)
		way = 0.0 if way > 0.0 else PI
		from = -PI * 0.5 * wall + rr.randf_range(-0.7, 0.7)
	c.facing = way
	c.vel = c.forward() * _top(d) * Skater.PUCK_SLOW * frac
	m.give_puck(c)
	h.pos = c.pos + Vector3(sin(from), 0.0, cos(from)) * gap
	_face(h, c.pos)
	h.vel = h.forward() * _top(a) * run
	var key := "%s|%s|%s|%s|%s" % ["stick" if stick else "check", a, d, where, "armed" if armed else "plain"]
	var ev := {}                   # the landed check's event
	var done := false
	var loose := false
	var tangled := false
	var lit := false
	var pressed := -1              # the tick he checked
	var i := 0
	while i < 150 or pressed >= 0:
		var its := _none(m)
		its[3].move = Vector3(sin(way), 0.0, cos(way)) * frac if frac > 0.2 else Vector3.ZERO
		var dist := _flat(c.pos - h.pos).length()
		its[3].ability = armed and dist < ARM_AT and c.ability_cd <= 0.0
		var lead := clampf(dist / maxf(h.vel.length(), 4.0), 0.0, 0.8)
		its[0].move = _flat(c.pos + c.vel * lead - h.pos).normalized()
		its[0].sprint = dist > 3.0
		if h.can_act() and pressed < 0:
			if stick:
				if Bot._stick_reaches(m, h, c):
					its[0].check = true
					its[0].move = Bot._stick_at(h, m.puck.pos + (c.vel - h.vel) * Bot.STICK_LEAD).rotated(Vector3.UP, aim_err)
					pressed = i
			elif dist < 2.3:
				its[0].body = true
				its[0].move = its[0].move.rotated(Vector3.UP, aim_err)
				pressed = i
		if pressed < 0 or not done:
			lit = c.holy() or c.penguin_t > 0.0 or d == "riftweaver" and c.ability_cd > 0.0
		_step(m, its)
		i += 1
		for e in m.events:
			if e["kind"] == "check" and int(e["who"]) == 0:
				ev = e
				loose = e.get("loose", false)
				done = true
			elif e["kind"] == "steal" and int(e["who"]) == 0 and e["by"] == "stick":
				loose = true
				done = true
			elif e["kind"] == "thorns":
				tangled = true
			elif e["kind"] in ["stick_hit", "holy_block"]:
				done = true
		if done or (pressed >= 0 and h.can_act()):
			break
	add(key, "tried", b01(pressed >= 0))
	if pressed < 0:
		return
	# Afterwards both go for a loose puck; how long each is out of it, up to 5 s.
	var won := -1
	var own := -1.0
	var out := -1.0
	var slow := 0.0
	var t := 0
	while t <= 300:
		if own < 0.0 and h.can_act() and h.stun <= 0.0:
			own = (i - pressed + t) * Match.DT
		if out < 0.0 and c.can_act():
			out = t * Match.DT
		var freed := out >= 0.0 and c.stun <= 0.0
		if not freed and out >= 0.0:
			slow += Match.DT
		if loose and won < 0 and m.puck.holder >= 0:
			won = m.puck.holder
		if own >= 0.0 and freed and (not loose or won >= 0 or t >= 180):
			break
		var its := _none(m)
		if loose and won < 0:
			for s: Skater in [h, c]:
				var to := _flat(m.puck.pos - s.pos)
				var ahead := clampf(to.length() / maxf(s.vel.length(), 6.0), 0.0, 0.8)
				its[s.id].move = (to + _flat(m.puck.vel) * ahead).normalized()
				its[s.id].sprint = to.length() > 2.0
		_step(m, its)
		t += 1
	add(key, "loose", b01(loose))
	add(key, "won", b01(won == 0))
	add(key, "regained", b01(won == 3))
	if stick:
		add(key, "tangled", b01(tangled))
	else:
		var tier := str(ev.get("tier", "missed"))
		for tn in TIERS:
			add(key, tn, b01(tier == tn))
		if not armed:
			var worth := "%s|%s" % ["after_new" if a in NEW or d in NEW else "after", tier]
			add(worth, "loose", b01(loose))
			add(worth, "won", b01(won == 0))
			add(worth, "regained", b01(won == 3))
			add(worth, "out_s", out if out >= 0.0 else 5.0)
			add(worth, "slow_s", slow)
			add(worth, "own_s", own if own >= 0.0 else 5.0)
		if not ev.is_empty():
			add(key, "closing", ev["closing"])
			add(key, "score", ev["force"])
		add(key, "out_s", out if out >= 0.0 else 5.0)
		add(key, "slow_s", slow)
	if armed:
		add(key, "lit", b01(lit))
	add(key, "own_s", own if own >= 0.0 else 5.0)


# --- Blocking shots ---

## A Sniper (the one with the hardest plain shot) shoots at class `c`'s net from 8 to 18 m: a wrist shot or a slap, at
## any spot in the net, at a goalie who plays it; `c` is the one skater in front of him, 2.5 to 6 m away
## and never back in the goalie's crease (the two push each other about there, and the save comes first).
func _part_block() -> void:
	for k in reps(RACES):
		for c in RANKED:
			if not wants(c):
				continue
			if mine(k, 4):
				_block_rep(c, "race")
			if k < reps(DASHES) and mine(k, 4):
				_block_rep(c, "dash")
			if c == "bulwark" and mine(k, 4):
				_block_rep(c, "ward")
		if not only.is_empty():
			continue      # (the rest looks at no class)
		for how in ["set", "stand", "side"]:
			if mine(k, 4):
				_block_rep("sniper", how)
		if mine(k, 4):
			_block_rep("", "none")


func _block_rep(c: String, how: String) -> void:
	var m := _mk([c if c != "" else "sniper", "sniper", "sniper"], ["sniper", "sniper", "sniper"],
		[1, 2, 4, 5] if c != "" else [0, 1, 2, 4, 5])
	var s := m.skaters[0]
	var sh := m.skaters[3]
	var goal := Rink.own_goal(0)
	var ang := deg_to_rad(rr.randf_range(-35.0, 35.0))
	var from := rr.randf_range(8.0, 18.0)
	sh.pos = goal + Vector3(sin(ang), 0.0, cos(ang)) * from
	var spot := goal + Vector3(rr.randf_range(-1.0, 1.0) * (Rink.NET_W * 0.5 - 0.15), rr.randf_range(0.05, Rink.NET_H - 0.1), 0.0)
	_face(sh, spot)
	m.give_puck(sh)
	m.puck.pos = m.blade_spot(sh)
	var slap := rr.randf() < 0.4
	var power := rr.randf_range(0.5, 1.0)
	var wait := roundi(rr.randf_range(0.5, 1.2) * 60.0)      # ticks until the puck leaves (a slap's wind-up in it)
	# The shot's own line, from the blade to its spot, and where on it the blocker goes.
	var way := _flat(spot - m.puck.pos).normalized()
	var side := Vector3(-way.z, 0.0, way.x) * (1.0 if rr.randf() < 0.5 else -1.0)
	var lane := _flat(m.puck.pos) + way * rr.randf_range(2.5, minf(6.0, from - 4.0))
	var off := rr.randf_range(0.0, 1.5)
	var turned := rr.randf_range(-0.4, 0.4)
	var start := rr.randf_range(2.0, 6.0)
	var run := rr.randf_range(0.0, 0.6)
	var moving: bool = how in ["race", "dash", "ward"]
	if c != "":
		s.pos = lane + side * (start if moving else off)
		_face(s, sh.pos)
		if moving:
			_face(s, lane)
		else:
			s.facing += turned + (PI * 0.5 * (1.0 if rr.randf() < 0.5 else -1.0) if how == "side" else 0.0)
	for i in 30:                                               # (the goalie gets set; a kneeler gets down)
		var its := _none(m)
		its[0].pass_held = how in ["set", "side"]
		_step(m, its)
	if moving:
		s.vel = s.forward() * _top(c) * run
	var tick := [0, -1.0, false]       # ticks, the puck's height as it got to him, kneeling as it left
	var res := _fly(m, sh, func(its: Array) -> void:
		tick[0] += 1
		if sh.has_puck and tick[0] >= wait - (roundi(Match.SLAP_WINDUP * 60.0) if slap else 0):
			its[3].shoot = true
			its[3].target = spot
			its[3].power = power
			its[3].shot_type = Match.SLAP if slap else Match.WRIST
		if c == "":
			return
		if sh.has_puck:
			tick[2] = s.state == Skater.State.BLOCK and s.state_t >= Match.BLOCK_DOWN - 0.001
		elif tick[1] < 0.0 and _flat(m.puck.pos - s.pos).dot(way) > -1.4:
			tick[1] = m.puck.pos.y
		if how == "stand" or s.has_puck:
			return
		its[0].ability = how == "ward" and s.ability_cd <= 0.0 and tick[0] >= wait - roundi(WARD_AT / Match.DT)
		var to := _flat(lane - s.pos)
		var v := s.vel.length()
		# Down when the slide on the knee carries him the rest of the way (BLOCK_DRAG), or stopping when the stop does.
		if how in ["set", "side"] or how == "race" and (s.state == Skater.State.BLOCK or to.length() < 0.2
				or to.dot(s.vel) < 0.0 or v * v / (2.0 * Match.BLOCK_DRAG) >= to.length() - 0.1):
			its[0].pass_held = true
			if how != "side":
				its[0].move = _flat(sh.pos - s.pos).normalized()
		elif how in ["dash", "ward"] and (to.length() < 0.2 or to.dot(s.vel) < 0.0
				or v * v / (2.0 * float(Skater.STOP_DECEL[s.role])) >= to.length() - 0.1):
			its[0].stop = v > 0.6
		else:
			its[0].move = to.normalized(), wait + 100)
	var blocked := false
	for e in res["seen"]:                # the first thing the shot touches
		var kind := str(e["kind"])
		if kind in ["block", "receive", "absorb", "ward_hit"]:      # (absorb: the Bulwark's big body)
			blocked = int(e["who"]) == 0 and c != ""
			break
		if kind in ["save", "cover", "goal", "post", "boards"]:
			break
	var key := "block|%s|%s" % ["nobody" if c == "" else (c if moving else "any"), how]
	add(key, "blocked", b01(blocked))
	add(key, "goal", b01(res["goal"]))
	if how == "race":
		add(key, "kneeling", b01(tick[2]))
	if not moving and c != "":
		var y: float = tick[1]
		add("cover|%s|%.1f-%.1f m off|%s" % [how, floorf(off / 0.3) * 0.3, floorf(off / 0.3) * 0.3 + 0.3,
			"low" if y < Match.PICK_HIGH else ("mid" if y < Match.BLOCK_HIGH else "high")], "blocked", b01(blocked))
