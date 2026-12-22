extends "res://tools/balance/kit.gd"
## The balance suite: tip-ins, one-timers and passing (ticket 243).
##
## KEYS (class = one of EVERYONE):
##   tip|<class>|top           a low point shot past his blade in the slot, LT held at the meter's top. The Monk's passive
##                             tips it; everyone else one-times it (the sim has no other tip). The meter's middle gave the
##                             same goals in a pilot, so it isn't played
##   tip|monk|aim, tip|sniper|aim   the same, no LT: only aiming at the net (the Monk's passive alone; "sniper": anyone else)
##   tip|monk|lifted, tip|sniper|lifted   as top, the shot passing 0.6 to 0.95 m up (over any stick but the Monk's)
##   tip|nobody|top            the same point shots, nobody there
##   tip|nobody|direct         the point man shoots at the net's open side instead, nobody there
##     touch     he sent it on before the goalie or anyone else had it
##     touch_60 / touch_90 / touch_far   touch, for shots passing within 0.6 m of his blade (or 0.5 m of his middle: the
##               sim's reach), 0.6 to 0.9 m (the Monk's reach only) and further
##     goal      the shot or his touch on it went in (off the goalie too), without him playing it again
##     goal_any  a goal in the rep at all: also his own putting in of a rebound (LT still held), within 0.75 s of the save
##     goal_if_touched   goal, over the reps with touch
##   onetimer|<class>|top, |mid    a feed across at 15 m/s, one-timed from 6.5 to 10 m out; |catch: caught and snapped 0.15 s later
##     off (the shot got away), goal, goal_any as above; speed (m/s as it left) and on_net (on target), of those that left
##   pass|<class>|standing     both still, 8 to 26 m, the aim up to PASS_ERR off: how far off a pass may be and still be taken
##   pass|<class>|moving       both at full speed, led by the game's own easy passing (Match.easy_aim), the aim up to PASS_ERR
##                             off; REACT s after it leaves the receiver bends his run to meet it (_meet)
##   pass|<class>|pressed      a Sniper bot coming at the passer from 5 to 8 m, another in the lane; the passer skates away from the press and passes
##                             on the first clear lane after 0.3 to 0.8 s, at 1.5 s whatever the lane; the receiver skates as a bot
##                             until it leaves, then meets it as in moving
##   pass|<class>|pressed_y    the same, with the Y a person would press then (PRESS_Y: only where there is one that helps)
##     complete  the receiver had it, whatever it touched on the way, before anyone else; clean: without the boards
##     lost_first   the puck gone before the pass; picked: an opponent had it first after the pass
## --trace prints a line a rep.

const PARTS := {"tips": "_part_tips", "pass": "_part_pass"}
const TIPS := 600              # reps a class and a way of doing it
const ONETIMERS := 550
const CATCHES := 150
const PASSES := {"standing": 200, "moving": 500, "pressed": 600, "pressed_y": 600}
# How far off the aim is, degrees either side at most: so that some miss (a perfectly led pass is nearly always caught)
const PASS_ERR := {"standing": 8.0, "moving": 15.0, "pressed": 8.0, "pressed_y": 8.0}
const REACT := 0.25            # s before the receiver goes for a pass
# Y under pressure: the passer's own with-the-puck Y, or ("mate") the receiver's on the passer. The others' Y with the puck
# (blast, rocket, guided, fire puck) only arms a shot, or needs the net (the wrap-around). The Bard's chord isn't here: a
# receiver starts 10 m off or more, and it reaches 9.
const PRESS_Y := {"paladin": "own", "monk": "own", "druid": "own", "sorcerer": "own", "cleric": "mate",
	"bulwark": "own", "riftweaver": "own"}


func _part_tips() -> void:
	for k in reps(TIPS):
		for c in EVERYONE:
			if wants(c) and mine(k, 2):
				_tip_rep(c, "top")
		for c in ["monk", "sniper"]:
			for how in ["aim", "lifted"]:
				if wants(c) and mine(k, 2):
					_tip_rep(c, how)
		for how in ["top", "direct"]:
			if only.is_empty() and mine(k, 2):
				_tip_rep("", how)
	for k in reps(ONETIMERS):
		for c in EVERYONE:
			for how in ["top", "mid", "catch"]:
				if how == "catch" and k >= reps(CATCHES):
					continue
				if wants(c) and mine(k, 3):
					_one_timer_rep(c, how)


## Follows the shot: what skater `who` (-1: nobody) did with it, then the goal. `drive` fills in the intents.
## {touch, goal, goal_any, off, speed, on_net}
func _watch(m: Match, who: int, drive: Callable) -> Dictionary:
	var r := {"touch": false, "goal": false, "goal_any": false, "off": false, "speed": 0.0, "on_net": false}
	var other := false          # the goalie (or the boards behind it) had it: what he does now is a rebound
	var again := false          # ... and he played that
	var saved_at := -1
	var gone := false
	for i in 200:
		var its := _none(m)
		drive.call(its, saved_at >= 0)
		_step(m, its)
		for e in m.events:
			match str(e["kind"]):
				"shot":
					gone = true
					if int(e["who"]) == who:
						if other or r["off"]:
							again = true
						else:
							r["touch"] = true
							r["off"] = true
							r["on_net"] = bool(e["on_target"])
							r["speed"] = float(e["power"]) * 38.0 if float(e["power"]) < 1.0 else m.puck.vel.length()
				"goal":
					r["goal_any"] = int(e["team"]) == 0
					r["goal"] = r["goal_any"] and not again
				"save", "cover":
					other = true
					if saved_at < 0:
						saved_at = i
				"boards":
					if gone:
						other = true
		if r["goal_any"] or m.phase != Match.Phase.PLAY:
			break
		if saved_at >= 0 and i - saved_at > AFTER_SAVE:
			break
		if gone and m.puck.vel.length() < 1.0 and m.puck.holder < 0:
			break
	return r


## A low shot from the point passing within 1.2 m of the blade of class `c`, 4.5 m in front of the net.
func _tip_rep(c: String, how: String) -> void:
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
	var up := rr.randf_range(0.6, 0.95)
	var ready := func(its: Array) -> void:     # LT held, or only the aim on the net
		its[0].swing = how != "aim" and Match.let_go_now(s, m.puck)   # (#348: let go in time)
		its[0].shoot = how != "aim" and not its[0].swing
		its[0].target = Bot._shot_spot(m, s)
		its[0].power = 1.0
	for i in 40:
		var its := _none(m)
		if c != "":
			ready.call(its)
		_step(m, its)
	var b := s.blade() if c != "" else spot + Vector3(-0.35, 0.0, 0.85)
	var line := _flat(b - p.pos).normalized()
	var aim := _flat(b) + Vector3(-line.z, 0.0, line.x) * off
	if how == "lifted":
		aim.y = up
	if how == "direct":
		aim = Bot._shot_spot(m, p)
	var r := _watch(m, 0 if c != "" else -1, func(its: Array, _saved: bool) -> void:
		if p.has_puck:
			its[1].shoot = true
			its[1].target = aim
			its[1].power = SkillDrill.TIP_POWER
			its[1].shot_type = Match.WRIST
		if c != "" and not s.has_puck:
			ready.call(its))
	var key := "tip|%s|%s" % [c if c != "" else "nobody", how]
	if args.has("trace"):
		print("%s off his blade by %.2f: %s" % [key, off, r])
	if c != "":
		var way := _flat(aim - p.blade()).normalized()
		var body := absf(_flat(s.pos - aim).cross(way).y)
		var near := minf(absf(off), body + 0.1)
		add(key, "touch", b01(r["touch"]))
		add(key, "touch_60" if near < 0.6 else ("touch_90" if near < 0.9 else "touch_far"), b01(r["touch"]))
	add(key, "goal", b01(r["goal"]))
	add(key, "goal_any", b01(r["goal_any"]))
	if r["touch"]:
		add(key, "goal_if_touched", b01(r["goal"]))


## A pass across from one of the drill's feed spots, one-timed (or caught and snapped) from in front of the net.
func _one_timer_rep(c: String, how: String) -> void:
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
	var r := _watch(m, 0, func(its: Array, _saved: bool) -> void:
		if f.has_puck:
			its[1].pass_held = true
			its[1].target = _flat(s.blade()) + err
			its[1].power = SkillDrill.FEED_POWER
		elif how == "catch":
			if s.has_puck and s.had_t >= 0.15:
				its[0].shoot = true
				its[0].target = Bot._shot_spot(m, s)
				its[0].shot_type = Match.SNAP
		elif not s.has_puck:
			its[0].swing = Match.let_go_now(s, m.puck)   # (#348: let go in time)
			its[0].shoot = not its[0].swing
			its[0].target = Bot._shot_spot(m, s)
			its[0].power = 1.0 if how == "top" else 0.7)
	var key := "onetimer|%s|%s" % [c, how]
	if args.has("trace"):
		print("%s: %s" % [key, r])
	add(key, "off", b01(r["off"]))
	add(key, "goal", b01(r["goal"]))
	add(key, "goal_any", b01(r["goal_any"]))
	if r["off"]:
		add(key, "speed", r["speed"])
		add(key, "on_net", b01(r["on_net"]))


## Passes between two of class `c`, the same small error for everyone.
func _part_pass() -> void:
	for how in PASSES:
		for k in reps(PASSES[how]):
			for c in EVERYONE:
				if how == "pressed_y" and not PRESS_Y.has(c):
					continue
				if wants(c) and mine(k, 5):
					_pass_rep(c, how)


## The stick of a receiver who bends his run to a pass on its way: where the puck and his blade would come nearest if he
## held his line, and the speed that makes up the gap by then (the sliding puck slows as Match.puck_run says).
func _meet(m: Match, r: Skater) -> Vector3:
	var b := _flat(r.blade())
	var v := _flat(r.vel)
	var p := _flat(m.puck.pos)
	var pv := _flat(m.puck.vel)
	var gap := Vector3.ZERO
	var at := 0.0
	var best := INF
	for i in range(1, 41):
		var t := 0.05 * i
		var g := p + pv.normalized() * Match.puck_run(pv.length(), t) - (b + v * t)
		if g.length() < best:
			best = g.length()
			gap = g
			at = t
	var want := (v + gap / maxf(at, 0.15)) / float(r.stats()["top"])
	return want.limit_length(1.0)


func _pass_rep(c: String, how: String) -> void:
	var pressed := how.begins_with("pressed")
	var m := _mk([c, c, "sniper"], ["sniper", "sniper", "sniper"], [2, 5] if pressed else [2, 3, 4, 5])
	var s := m.skaters[0]
	var r := m.skaters[1]
	s.pos = Vector3(rr.randf_range(-6.0, 6.0), 0.0, rr.randf_range(-20.0, -10.0))
	var a := rr.randf_range(-1.2, 1.2)
	r.pos = s.pos + Vector3(sin(a), 0.0, cos(a)) * rr.randf_range(10.0 if pressed else 8.0, 26.0 if how == "standing" else 16.0)
	r.pos = Rink.keep_in(r.pos, 1.5)["pos"]
	_face(s, r.pos)
	_face(r, s.pos)
	var hs := Vector3(rr.randf_range(-0.6, 0.6), 0.0, 1.0).normalized()
	var hr := Vector3(rr.randf_range(-1.0, 1.0), 0.0, rr.randf_range(0.2, 1.0)).normalized()
	for i in 50:         # not into the boards before a pass could reach him (at 11 m/s for every class: the same runs)
		if how != "moving" or not bool(Rink.keep_in(r.pos + hr * 27.0, 1.0)["hit"]):
			break
		hr = Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, rr.randf_range(-PI, PI))
	var err := deg_to_rad(rr.randf_range(-1.0, 1.0)) * float(PASS_ERR[how])
	var lag := rr.randf_range(0.3, 0.8) if pressed else rr.randf_range(0.2, 0.6)
	if how != "standing":
		s.vel = hs * _top(c) * (0.6 if pressed else 1.0)
		r.vel = hr * _top(c)
		s.facing = atan2(hs.x, hs.z)
		r.facing = atan2(hr.x, hr.z)
	m.give_puck(s)
	if pressed:
		var f := m.skaters[3]
		var fa := rr.randf_range(-PI, PI)
		f.pos = Rink.keep_in(s.pos + Vector3(sin(fa), 0.0, cos(fa)) * rr.randf_range(5.0, 8.0), 1.0)["pos"]
		f.vel = _flat(s.pos - f.pos).normalized() * 6.0
		_face(f, s.pos)
		m.skaters[4].pos = s.pos.lerp(r.pos, 0.7) + Vector3(rr.randf_range(-2.0, 2.0), 0.0, rr.randf_range(-2.0, 2.0))
	var passed := -1.0
	var boards := false
	var end := ""
	var t := 0.0
	while t < 5.0 and end == "":
		var its := _none(m)
		t += Match.DT
		var i := roundi(t / Match.DT)
		if how != "standing":
			its[0].move = hs
			its[1].move = hr
			if passed < 0.0 and pressed:
				its[1] = _think(m, 1, BOT)
				its[1].ability = false
			elif passed >= 0.0 and t - passed >= REACT:
				its[1].move = _meet(m, r)
		if pressed:
			its[3] = Bot.think(m, 3)
			its[4] = Bot.think(m, 4)
			its[0].move = (hs + _flat(s.pos - m.skaters[3].pos).normalized() * 0.8).normalized()
			its[0].sprint = true
			if how == "pressed_y" and i == 6:
				if PRESS_Y[c] == "own":
					its[0].ability = true
				else:
					its[1].ability = true
					its[1].target = _flat(s.pos)
		if s.has_puck and passed < 0.0 and t >= lag and (not pressed or t >= 1.5 or Bot._lane_clear(m, s, s.blade(), r.blade(), false)):
			Bot._pass_to(s, r, its[0])
			var ez := m.easy_aim(s, _flat(r.blade() - s.blade()), its[0].power)
			if ez.has("at"):
				its[0].target = ez["at"]
			var from := _flat(m.blade_spot(s))
			its[0].target = from + (_flat(its[0].target) - from).rotated(Vector3.UP, err)
		_step(m, its)
		for e in m.events:
			if e["kind"] == "pass" and int(e["who"]) == 0:
				passed = t
			if e["kind"] == "boards" and passed >= 0.0:
				boards = true
		var h := m.puck.holder
		if passed < 0.0:
			if h != 0:
				end = "lost"
		elif h == 1:
			end = "complete"
		elif h >= 0:
			end = "picked" if m.skaters[h].team == 1 else "other"
		elif t - passed > 2.5 or (how == "standing" and (boards or m.puck.vel.length() < 0.8)):
			end = "missed"
		if end == "" and m.phase != Match.Phase.PLAY:
			end = "whistle"
	var key := "pass|%s|%s" % [c, how]
	add(key, "complete", b01(end == "complete"))
	add(key, "clean", b01(end == "complete" and not boards))
	if pressed:
		add(key, "lost_first", b01(end == "lost"))
		add(key, "picked", b01(end == "picked"))
	if args.has("trace"):
		print("%s aim off %.1f passed at %.2f, over at %.2f: %s%s" % [key, rad_to_deg(err), passed, t, end, " (boards)" if boards else ""])
