extends "res://tools/balance/kit.gd"
## The balance suite: tip-ins, one-timers and passing (ticket 243).

const PARTS := {"tips": "_part_tips", "pass": "_part_pass"}
const TIPS := 700              # a class, for tips and for one-timers, each way of holding the meter
const PASSES := 700


func _part_tips() -> void:
	for k in reps(TIPS):
		for c in TEN:
			for power in [1.0, 0.7]:
				if mine(k, 2):
					_tip_rep(c, power)
				if mine(k, 3):
					_one_timer_rep(c, power)
		if mine(k, 2):
			_tip_rep("", 1.0)                  # the same point shot with nobody in front


## A low shot from the point passing within 1.2 m of the blade of class `c`, 4.5 m in front of the net: LT held (a
## one-timer; the Monk's passive tips it instead when it comes by his blade).
func _tip_rep(c: String, power: float) -> void:
	var m := _mk([c if c != "" else "sniper", "sniper", "sniper"], ["sniper", "sniper", "sniper"],
		[2, 3, 4, 5] if c != "" else [0, 2, 3, 4, 5])
	var s := m.skaters[0]
	var goal := Rink.target_goal(0)
	var p := m.skaters[1]
	var spot := Vector3(rr.randf_range(-1.0, 1.0), 0.0, goal.z - 4.5 + rr.randf_range(-0.5, 0.5))
	if c != "":
		s.pos = spot
	p.pos = Vector3(SkillDrill.TIP_POINTS[rr.randi() % 4], 0.0, SkillDrill.TIP_Z)
	_face(p, goal)
	m.give_puck(p)
	var off := rr.randf_range(-1.2, 1.2)
	for i in 40:
		_step(m, _none(m))
	var b := s.blade() if c != "" else spot + Vector3(-0.35, 0.0, 0.85)
	var line := _flat(b - p.pos).normalized()
	var aim := _flat(b) + Vector3(-line.z, 0.0, line.x) * off
	var res := _fly(m, p, func(its: Array) -> void:
		if p.has_puck:
			its[1].shoot = true
			its[1].target = aim
			its[1].power = SkillDrill.TIP_POWER
			its[1].shot_type = Match.WRIST
		elif c != "" and not s.has_puck and m.puck.last_touch != s.id:
			its[0].shoot = true
			its[0].target = Bot._shot_spot(m, s)
			its[0].power = power)
	var touched := false
	for e in res["seen"]:
		if e["kind"] == "tip" or (e["kind"] == "shot" and bool(e.get("one_timer", false))):
			touched = true
	var key := "tip|%s|%s" % [c if c != "" else "nobody", "top" if power >= 1.0 else "mid"]
	add(key, "touch", b01(touched))
	add(key, "goal", b01(res["goal"]))
	if touched:
		add(key, "goal_if_touched", b01(res["goal"]))


## A pass across from one of the drill's feed spots, one-timed from in front of the net.
func _one_timer_rep(c: String, power: float) -> void:
	var m := _mk([c, "sniper", "sniper"], ["sniper", "sniper", "sniper"], [2, 3, 4, 5])
	var s := m.skaters[0]
	var f := m.skaters[1]
	var goal := Rink.target_goal(0)
	s.pos = Vector3(rr.randf_range(-3.0, 3.0), 0.0, goal.z - rr.randf_range(6.5, 10.0))
	_face(s, goal)
	var fs: Vector2 = SkillDrill.FEED_SPOTS[rr.randi() % SkillDrill.FEED_SPOTS.size()]
	f.pos = Vector3(fs.x, 0.0, goal.z - fs.y)
	_face(f, s.pos)
	m.give_puck(f)
	var err := Vector3(rr.randf_range(-0.3, 0.3), 0.0, rr.randf_range(-0.3, 0.3))
	for i in 40:
		_step(m, _none(m))
	var res := _fly(m, f, func(its: Array) -> void:
		if f.has_puck:
			its[1].pass_held = true
			its[1].target = _flat(s.blade()) + err
			its[1].power = SkillDrill.FEED_POWER
		elif not s.has_puck and m.puck.last_touch != s.id:
			its[0].shoot = true
			its[0].target = Bot._shot_spot(m, s)
			its[0].power = power)
	var key := "onetimer|%s|%s" % [c, "top" if power >= 1.0 else "mid"]
	add(key, "goal", b01(res["goal"]))
	add(key, "speed", res["speed"])


## Passes between two of class `c` (led as the game's bots lead them, the same small error for everyone): "standing",
## "moving" (both skating, their own speeds), and "pressed" (a Sniper bot on the passer and another in the way, the
## passer carrying it away from him for up to 1.2 s first; "pressed_y": the passer presses Y as the press comes).
func _part_pass() -> void:
	for k in reps(PASSES):
		for c in TEN:
			for how in ["standing", "moving", "pressed", "pressed_y"]:
				if how == "pressed_y" and c in ["orc", "sniper"]:
					continue
				if mine(k, 5):
					_pass_rep(c, how)


func _pass_rep(c: String, how: String) -> void:
	var pressed := how.begins_with("pressed")
	var m := _mk([c, c, "sniper"], ["sniper", "sniper", "sniper"], [2, 5] if pressed else [2, 3, 4, 5])
	var s := m.skaters[0]
	var r := m.skaters[1]
	s.pos = Vector3(rr.randf_range(-6.0, 6.0), 0.0, rr.randf_range(-12.0, -2.0))
	var a := rr.randf_range(-1.2, 1.2)
	r.pos = s.pos + Vector3(sin(a), 0.0, cos(a)) * rr.randf_range(8.0, 18.0)
	r.pos = Rink.keep_in(r.pos, 1.5)["pos"]
	_face(s, r.pos)
	_face(r, s.pos)
	var hs := Vector3(rr.randf_range(-0.6, 0.6), 0.0, 1.0).normalized()
	var hr := Vector3(rr.randf_range(-1.0, 1.0), 0.0, rr.randf_range(0.2, 1.0)).normalized()
	var err := Vector3(rr.randf_range(-0.5, 0.5), 0.0, rr.randf_range(-0.5, 0.5))
	var lag := rr.randf_range(0.5, 1.2) if pressed else rr.randf_range(0.2, 0.6)
	if how != "standing":
		s.vel = hs * _top(c) * 0.6
		r.vel = hr * _top(c) * 0.6
		s.facing = atan2(hs.x, hs.z)
		r.facing = atan2(hr.x, hr.z)
	m.give_puck(s)
	if pressed:
		var f := m.skaters[3]
		var fa := rr.randf_range(-PI, PI)
		f.pos = Rink.keep_in(s.pos + Vector3(sin(fa), 0.0, cos(fa)) * rr.randf_range(3.0, 5.0), 1.0)["pos"]
		f.vel = _flat(s.pos - f.pos).normalized() * 6.0
		_face(f, s.pos)
		m.skaters[4].pos = s.pos.lerp(r.pos, 0.6) + Vector3(rr.randf_range(-3.0, 3.0), 0.0, rr.randf_range(-3.0, 3.0))
	var passed := false
	var caught := false
	var lost := false
	var t := 0.0
	for i in 210:
		var its := _none(m)
		t += Match.DT
		if how != "standing":
			its[0].move = hs
			its[1].move = hr
		if pressed:
			its[3] = Bot.think(m, 3)
			its[4] = Bot.think(m, 4)
			its[0].move = (hs + _flat(s.pos - m.skaters[3].pos).normalized() * 0.8).normalized()
			its[0].sprint = true
			if how == "pressed_y" and i == 6:
				its[0].ability = true
		if s.has_puck and not passed and t >= lag:
			Bot._pass_to(s, r, its[0])
			its[0].target += err
		_step(m, its)
		for e in m.events:
			if e["kind"] == "pass" and int(e["who"]) == 0:
				passed = true
		if r.has_puck and passed:
			caught = true
			break
		if not passed and not s.has_puck:
			lost = true
			break
		if passed and m.puck.holder >= 0 and m.puck.holder != 1:
			break
		if m.phase != Match.Phase.PLAY or (passed and m.puck.vel.length() < 0.8 and m.puck.loose()):
			break
	var key := "pass|%s|%s" % [c, how]
	add(key, "complete", b01(caught))
	add(key, "lost_first", b01(lost))
