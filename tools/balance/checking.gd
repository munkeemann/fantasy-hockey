extends "res://tools/balance/kit.gd"
## The balance suite: body checks, stick checks and blocking shots (ticket 243).

const PARTS := {"check": "_part_check_body", "stick": "_part_check_stick", "block": "_part_block"}
const CHECKS := 120            # an attacker, a defender and a setting
const STICKS := 120
const BLOCKS := 500


func _part_check_body() -> void:
	_part_check(false)


func _part_check_stick() -> void:
	_part_check(true)


## Every class's body check (or stick check) on every class carrying the puck. The attacker skates at him from 3 to 9 m
## with some speed already, from any side, sprinting and leading him, and checks as he comes in reach; the carrier skates
## on at 0 to all of his top speed. "boards": the carrier along the side boards, the attacker from the ice side.
func _part_check(stick: bool) -> void:
	for k in reps(STICKS if stick else CHECKS):
		for where in (["open"] if stick else ["open", "boards"]):
			for a in TEN:
				for d in TEN:
					if mine(k, 6 if where == "open" else 7):
						_check_rep(a, d, where, stick, false)
				for d in ["paladin", "druid"]:     # the with-the-puck abilities a carrier would meet the hit with
					if mine(k, 6 if where == "open" else 7):
						_check_rep(a, d, where, stick, true)


func _check_rep(a: String, d: String, where: String, stick: bool, armed: bool) -> void:
	var m := _mk([a, "sniper", "sniper"], [d, "sniper", "sniper"], [1, 2, 4, 5])
	var h := m.skaters[0]
	var c := m.skaters[3]
	var way := rr.randf_range(-PI, PI)
	var frac := rr.randf()
	var from := rr.randf_range(-PI, PI)
	var gap := rr.randf_range(3.0, 9.0)
	var run := rr.randf_range(0.2, 0.9)
	var aim_err := rr.randf_range(-0.25, 0.25)
	c.pos = Vector3(rr.randf_range(-2.0, 2.0), 0.0, rr.randf_range(-3.0, 3.0))
	if where == "boards":
		var wall := 1.0 if from > 0.0 else -1.0
		c.pos = Vector3((Rink.HALF_W - 0.9) * wall, 0.0, c.pos.z * 2.5)
		way = 0.0 if way > 0.0 else PI
		from = -PI * 0.5 * wall + rr.randf_range(-0.7, 0.7)
	c.facing = way
	c.vel = c.forward() * _top(d) * 0.93 * frac
	m.give_puck(c)
	h.pos = c.pos + Vector3(sin(from), 0.0, cos(from)) * gap
	_face(h, c.pos)
	h.vel = h.forward() * _top(a) * run
	if armed:
		var its := _none(m)
		its[3].ability = true
		_step(m, its)
	var key := "%s|%s|%s|%s|%s" % ["stick" if stick else "check", a, d, where, "armed" if armed else "plain"]
	var done := false
	var tier := "missed"
	var loose := false
	var tangled := false
	var tried := false
	for i in 150:
		var its := _none(m)
		its[3].move = Vector3(sin(way), 0.0, cos(way)) * frac if frac > 0.2 else Vector3.ZERO
		var dist := _flat(c.pos - h.pos).length()
		var lead := clampf(dist / maxf(h.vel.length(), 4.0), 0.0, 0.8)
		its[0].move = _flat(c.pos + c.vel * lead - h.pos).normalized()
		its[0].sprint = dist > 3.0
		if h.can_act() and not tried:
			if stick:
				if Bot._stick_reaches(m, h, c):
					its[0].check = true
					its[0].rs = Bot._rs_at(h, m.puck.pos + (c.vel - h.vel) * Bot.STICK_LEAD).rotated(aim_err)
					tried = true
			elif dist < 2.3:
				its[0].body = true
				tried = true
		_step(m, its)
		for e in m.events:
			if e["kind"] == "check" and int(e["who"]) == 0:
				tier = e["tier"]
				loose = e.get("loose", false)
				done = true
			elif e["kind"] == "steal" and int(e["who"]) == 0:
				loose = true
				done = true
			elif e["kind"] == "thorns":
				tangled = true
			elif e["kind"] in ["stick_hit", "holy_block"]:
				done = true
		if done or (tried and h.can_act() and h.state_t > 0.05):
			break
	add(key, "tried", b01(tried))
	if not tried:
		return
	add(key, "loose", b01(loose))
	if stick:
		add(key, "tangled", b01(tangled))
		return
	for tn in ["missed", "nothing", "stumble", "back", "down", "explode", "pin", "brace", "holy"]:
		add(key, tn, b01(tier == tn))
	# How long the target is out of the play (down, getting up, pinned, gone), up to 5 s.
	var gone := 0.0
	for i in 300:
		if c.can_act():
			break
		_step(m, _none(m))
		gone += Match.DT
	add(key, "out_s", gone)


# --- Blocking shots ---

## A Sniper shoots at class `c`'s net from 12 m; `c` blocks: "set" already kneeling in the lane, "stand" standing in it,
## "race" 4 m off the lane when the shooter starts winding up (0.6 to 1.1 s), so the skating counts.
func _part_block() -> void:
	for k in reps(BLOCKS):
		for c in TEN:
			for how in ["set", "stand", "race"]:
				if mine(k, 4):
					_block_rep(c, how)
		if mine(k, 4):
			_block_rep("", "none")


func _block_rep(c: String, how: String) -> void:
	var m := _mk([c if c != "" else "sniper", "sniper", "sniper"], ["sniper", "sniper", "sniper"],
		[1, 2, 4, 5] if c != "" else [0, 1, 2, 4, 5])
	var s := m.skaters[0]
	var sh := m.skaters[3]
	var goal := Rink.own_goal(0)
	var ang := deg_to_rad(rr.randf_range(-35.0, 35.0))
	sh.pos = goal + Vector3(sin(ang), 0.0, cos(ang)) * 12.0
	_face(sh, goal)
	m.give_puck(sh)
	var way := _flat(goal - sh.pos).normalized()
	var side := Vector3(-way.z, 0.0, way.x) * (1.0 if rr.randf() < 0.5 else -1.0)
	var lane := sh.pos + way * rr.randf_range(3.5, 5.5)
	var off := rr.randf_range(-0.4, 0.4)
	var wait := roundi(rr.randf_range(0.6, 1.1) * 60.0)
	if c != "":
		s.pos = lane + side * (4.0 if how == "race" else off)
		_face(s, sh.pos)
	for i in 30:
		_step(m, _none(m))
	var tick := [0]
	var res := _fly(m, sh, func(its: Array) -> void:
		tick[0] += 1
		if sh.has_puck and tick[0] >= wait:
			its[3].shoot = true
			its[3].target = Bot._shot_spot(m, sh)
			its[3].power = 1.0
			its[3].shot_type = Match.WRIST
		if c == "" or how == "stand":
			return
		var to := _flat(lane - s.pos)
		if how == "set" or to.length() < 0.6 or s.state == Skater.State.BLOCK:
			its[0].pass_held = true
			its[0].move = _flat(sh.pos - s.pos).normalized()
		else:
			its[0].move = to.normalized()
			its[0].stop = s.vel.length() > 5.0 and to.length() < s.vel.length() * 0.2)
	var key := "block|%s|%s" % [c if c != "" else "nobody", how]
	add(key, "blocked", b01(res["blocked"] or (c != "" and s.has_puck)))
	add(key, "goal", b01(res["goal"]))
