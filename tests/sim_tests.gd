extends SceneTree
## Sim checks: shooting goes exactly where aimed, the meter and fakes, one-timers, goals, saves, checks, the boards.
## godot --headless --path . --script tests/sim_tests.gd -- --check

var fails := 0
var passes := 0


func _init() -> void:
	_meter()
	_exact_shot()
	_exact_pass()
	_fake()
	_one_timer()
	_goal_and_save()
	_checks()
	_boards()
	_behind_net()
	_spin_keeps_puck()
	_spin_shot()
	_checks_follow_stick()
	_pokes_follow_stick()
	_open_net()
	print("sim_tests: %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 else 0)


func ok(cond: bool, what: String) -> void:
	if cond:
		passes += 1
	else:
		fails += 1
		print("FAIL: " + what)


func _empty_match() -> Match:
	var m := Match.new()
	m.phase = Match.Phase.PLAY
	m.puck = Puck.new()
	for s in m.skaters:
		s.pos = Vector3(-10.0 + s.id * 2.5, 0.0, -20.0)    # out of the way
		s.vel = Vector3.ZERO
		s.state = Skater.State.GOALIE if s.is_goalie() else Skater.State.SKATE
	return m


func _intents(m: Match) -> Array:
	var a: Array = []
	for i in m.skaters.size():
		a.append(Intent.new())
	return a


## Runs the loose puck until it crosses z = z_at; returns where it crossed.
func _fly_to_z(m: Match, z_at: float) -> Vector3:
	var prev := m.puck.pos
	for k in 3000:
		var ev: Array = []
		prev = m.puck.pos
		m.puck.sub_step(1.0 / 600.0, ev)
		if signf(m.puck.pos.z - z_at) != signf(prev.z - z_at):
			var f := (z_at - prev.z) / (m.puck.pos.z - prev.z)
			return prev.lerp(m.puck.pos, f)
	return Vector3(INF, INF, INF)


func _meter() -> void:
	ok(is_equal_approx(Match.meter(0.375), 0.5), "meter half way up")
	ok(is_equal_approx(Match.meter(0.75), 1.0), "meter top")
	ok(is_equal_approx(Match.meter(1.125), 0.5), "meter half way down")


func _exact_shot() -> void:
	var m := _empty_match()
	var s := m.skaters[1]
	s.pos = Vector3(3.0, 0.0, 12.0)
	s.facing = 0.0
	m.give_puck(s)
	var spot := Vector3(-0.8, 0.9, Rink.GOAL_Z)
	m.release(s, spot, 34.0, true)
	var hit := _fly_to_z(m, Rink.GOAL_Z)
	ok(hit.distance_to(spot) < 0.06, "a shot goes through the aimed spot (off by %.3f m)" % hit.distance_to(spot))


func _exact_pass() -> void:
	var m := _empty_match()
	var s := m.skaters[1]
	s.pos = Vector3(-5.0, 0.0, 0.0)
	m.give_puck(s)
	var spot := Vector3(6.0, 0.0, 14.0)
	m.release(s, spot, 18.0, false)
	var hit := _fly_to_z(m, 14.0)
	ok(Vector2(hit.x - spot.x, hit.z - spot.z).length() < 0.05 and hit.y < 0.05, "a pass slides through the aimed spot (off by %.3f m, %.3f up)" % [Vector2(hit.x - spot.x, hit.z - spot.z).length(), hit.y])


func _fake() -> void:
	var m := _empty_match()
	var s := m.skaters[1]
	s.pos = Vector3(0.0, 0.0, 5.0)
	m.give_puck(s)
	var its := _intents(m)
	var it: Intent = its[1]
	it.aim = Vector3(0.0, 0.1, 1.0).normalized()
	it.aim_from = s.pos + Vector3(0.6, 2.4, -3.5)
	it.shoot = true
	for k in int(Match.FILL * 2.0 * 60.0) + 5:
		m.step(its)
	ok(s.has_puck and s.charge < 0.0, "held to the bottom of the meter is a fake")
	it.shoot = false
	m.step(its)
	ok(s.has_puck, "letting go after a fake doesn't shoot")
	it.shoot = true
	for k in 20:
		m.step(its)
	ok(s.charge > 0.3, "pressing again winds up")
	it.shoot = false
	m.step(its)
	ok(not s.has_puck, "and letting go shoots")


func _one_timer() -> void:
	var m := _empty_match()
	var a := m.skaters[0]
	var b := m.skaters[1]
	a.pos = Vector3(-8.0, 0.0, 14.0)
	b.pos = Vector3(4.0, 0.0, 17.0)
	b.facing = PI * 0.5
	m.give_puck(a)
	var its := _intents(m)
	var ib: Intent = its[1]
	ib.shoot = true
	ib.target = Vector3(0.6, 0.3, Rink.GOAL_Z)
	ib.power = 1.0
	m.release(a, b.blade(), 18.0, false, b.id)
	var shot := false
	for k in 120:
		m.step(its)
		for e in m.events:
			if e["kind"] == "shot" and e["who"] == b.id and e["one_timer"]:
				shot = true
		if shot:
			break
	ok(shot, "a pass to someone holding shoot is one-timed")


func _goal_and_save() -> void:
	var m := _empty_match()
	var s := m.skaters[1]
	s.pos = Vector3(0.0, 0.0, 16.0)
	m.give_puck(s)
	var gk := m.goalie(1)
	gk.pos = Vector3(-6.0, 0.0, Rink.GOAL_Z - 1.0)    # pulled
	m.release(s, Vector3(0.3, 0.4, Rink.GOAL_Z), 30.0, true)
	var scored := false
	for k in 90:
		m.step(_intents(m))
		for e in m.events:
			if e["kind"] == "goal" and e["team"] == 0:
				scored = true
	ok(scored and m.score[0] == 1, "a shot into an empty net scores")
	var m2 := _empty_match()
	var s2 := m2.skaters[1]
	s2.pos = Vector3(0.0, 0.0, 14.0)
	m2.give_puck(s2)
	var g2 := m2.goalie(1)
	g2.pos = Vector3(0.0, 0.0, Rink.GOAL_Z - 0.8)
	g2.facing = PI
	m2.release(s2, Vector3(0.0, 0.8, Rink.GOAL_Z), 30.0, true)
	var saved := false
	for k in 90:
		m2.step(_intents(m2))
		for e in m2.events:
			if e["kind"] == "save":
				saved = true
	ok(saved and m2.score[0] == 0, "a shot into the goalie's chest is saved")


func _checks() -> void:
	for case in [["heavy", "light", 10.0, true], ["light", "heavy", 3.0, false], ["medium", "medium", 2.0, false]]:
		var m := _empty_match()
		var h := m.skaters[0]
		var t := m.skaters[3]
		h.role = case[0]
		t.role = case[1]
		h.pos = Vector3(0.0, 0.0, 0.0)
		t.pos = Vector3(0.0, 0.0, 2.0)
		h.vel = Vector3(0.0, 0.0, case[2])
		h.facing = 0.0
		var its := _intents(m)
		var ih: Intent = its[0]
		ih.check = true
		ih.move = Vector3(0, 0, 1)
		var down := false
		for k in 30:
			m.step(its)
			ih.check = false
			if t.state == Skater.State.DOWN:
				down = true
		ok(down == case[3], "%s at %.0f m/s into a %s: down %s" % [case[0], case[2], case[1], str(case[3])])


func _boards() -> void:
	var m := _empty_match()
	m.puck.pos = Vector3(0.0, Rink.PUCK_H * 0.5, 0.0)
	m.puck.vel = Vector3(30.0, 0.0, 4.0)
	var inside := true
	var back := false
	for k in 240:
		m.step(_intents(m))
		if Rink.board_sd(m.puck.pos) > 0.0:
			inside = false
		for e in m.events:
			if e["kind"] == "boards":
				back = m.puck.vel.x < 0.0
		if back:
			break
	ok(inside and back, "a puck fired at the boards comes back off them")


## Issue #1: with the puck behind its net the goalie stays facing up-ice, crouched, hugging the near post, and tracks
## the puck side to side; once the puck is back out front it stands up again.
func _behind_net() -> void:
	for team in [0, 1]:
		for side in [-1.0, 1.0]:
			var m := _empty_match()
			var gk := m.goalie(team)
			var goal := Rink.own_goal(team)
			var out := Rink.attack_sign(team)
			gk.pos = goal + Vector3(0.0, 0.0, out * 0.8)
			gk.facing = atan2(0.0, out)
			m.puck.pos = goal + Vector3(side * 3.0, Rink.PUCK_H * 0.5, -out * 1.6)    # in the corner behind the net
			m.puck.vel = Vector3.ZERO
			var worst := 0.0
			for k in 90:
				m.puck.pos = goal + Vector3(side * 3.0, Rink.PUCK_H * 0.5, -out * 1.6)
				m.puck.vel = Vector3.ZERO
				m.step(_intents(m))
				worst = maxf(worst, absf(angle_difference(gk.facing, atan2(0.0, out))))
			var post := goal + Vector3(side * (Rink.NET_W * 0.5 - Goalie.POST_IN), 0.0, out * Goalie.POST_OUT)
			var at := Vector2(gk.pos.x - post.x, gk.pos.z - post.z).length()
			ok(worst < deg_to_rad(90.0) and at < 0.15 and gk.state == Skater.State.BUTTERFLY,
				"team %d, puck behind the net (side %+d): faces within %.0f deg of up-ice, %.2f m from the near post, %s" % [team, int(side), rad_to_deg(worst), at, Skater.State.keys()[gk.state]])
			# the puck slides behind the net to the middle: the goalie follows it along the line
			for k in 60:
				m.puck.pos = goal + Vector3(side * 0.2, Rink.PUCK_H * 0.5, -out * 1.6)
				m.puck.vel = Vector3.ZERO
				m.step(_intents(m))
			ok(absf(gk.pos.x - side * 0.2) < 0.1, "team %d: the goalie tracks the puck across behind the net (x %.2f, puck %.2f)" % [team, gk.pos.x, side * 0.2])
			# back out front: stands up and faces it
			for k in 60:
				m.puck.pos = goal + Vector3(side * 2.0, Rink.PUCK_H * 0.5, out * 8.0)
				m.puck.vel = Vector3.ZERO
				m.step(_intents(m))
			ok(gk.state == Skater.State.GOALIE, "team %d: puck back out front, the goalie stands up (%s)" % [team, Skater.State.keys()[gk.state]])


## The goalie's box (what Match.saves sweeps the puck against) leaves about the share of the net open that an NHL
## goalie leaves of an NHL net (issue #11, docs/DESIGN.md "The net"): straight on, the goalie on its goal line, before
## it has had time to reach. NHL: a 1.9 m goalie in 11 in pads, boxed the same way, in a 6 x 4 ft net.
const NHL_OPEN := {"standing": 0.55, "butterfly": 0.51}


func _open_net() -> void:
	var m := _empty_match()
	var g := m.goalie(1)
	g.pos = Rink.own_goal(1)
	g.facing = PI
	var pk := m.puck
	pk.shot_by = 0
	pk.flight_t = 0.0
	var line := "open net:"
	for k in 2:
		var label: String = ["standing", "butterfly"][k]
		g.state = Skater.State.GOALIE if k == 0 else Skater.State.BUTTERFLY
		var n := 0
		var open := 0
		var x := -Rink.NET_W * 0.5 + 0.01
		while x < Rink.NET_W * 0.5:
			var y := 0.01
			while y < Rink.NET_H:
				pk.pos = g.pos + g.right() * x + Vector3(0.0, y, 0.0)
				n += 1
				if Goalie.covers(g, pk).is_empty():
					open += 1
				y += 0.02
			x += 0.02
		var share := float(open) / float(n)
		var nhl: float = NHL_OPEN[label]
		line += " %s %.1f%% (NHL %.0f%%)" % [label, share * 100.0, nhl * 100.0]
		ok(absf(share - nhl) < 0.05, "%s, the goalie leaves %.1f%% of the %.2f x %.2f m net open (an NHL goalie about %.0f%%)" % [
				label, share * 100.0, Rink.NET_W, Rink.NET_H, nhl * 100.0])
	print(line)


## A dangler that spins with the puck still holds it every tick of the spin; the puck stays within ~1 m of the skater,
## moves continuously on the blade (no jump > 0.3 m a tick beyond the skater's own glide), goes right round behind
## it, and is still on the stick after.
func _spin_keeps_puck() -> void:
	var m := _empty_match()
	var s := m.skaters[2]
	ok(s.role == "light", "skater 2 is the dangler")
	s.pos = Vector3(0.0, 0.0, -5.0)
	s.facing = 0.0
	s.vel = Vector3(0.0, 0.0, 7.0)
	m.give_puck(s)
	var its := _intents(m)
	its[2].move = Vector3(0.6, 0.0, 0.8)
	m.step(its)
	its[2].special = true
	var fwd0 := s.forward()
	var ticks := 0
	var held := true
	var far := 0.0
	var jump := 0.0
	var behind := INF
	var prev_puck := m.puck.pos
	var prev_pos := s.pos
	for k in 60:
		m.step(its)
		its[2].special = false
		if s.state != Skater.State.SPIN:
			break
		ticks += 1
		held = held and m.puck.holder == s.id and s.has_puck
		var rel := m.puck.pos - s.pos
		rel.y = 0.0
		far = maxf(far, rel.length())
		var moved := (m.puck.pos - prev_puck) - (s.pos - prev_pos)
		moved.y = 0.0
		jump = maxf(jump, moved.length())
		behind = minf(behind, rel.dot(fwd0))
		prev_puck = m.puck.pos
		prev_pos = s.pos
	ok(ticks >= int(Match.SPIN_TIME * 60.0) - 1, "the dangler spins with the puck (%d ticks of SPIN)" % ticks)
	ok(held, "a spinning dangler holds the puck every tick of the spin")
	ok(far < 1.0, "the puck stays within 1 m of the spinning dangler (max %.2f m)" % far)
	ok(jump < 0.3, "the puck moves continuously through the spin (max %.3f m a tick)" % jump)
	ok(behind < -0.8, "the puck goes round behind the dangler on the blade (%.2f m along its old facing)" % behind)
	m.step(its)
	ok(m.puck.holder == s.id and m.puck.pos.distance_to(m.blade_spot(s)) < 0.01, "the dangler still has the puck on its blade after the spin")


## #29, the owner: "When the dangler does a spin-o-rama he should be able to shoot the puck at the end if he presses
## the shoot button mid way." A tap mid-spin: the puck stays on the blade through the spin and leaves on the tick the
## spin ends, through the aimed spot, with at least a snap shot's power. No press: no shot. Held past the end: the
## meter keeps filling and the shot goes on release. A bot's press mid-spin: its shot goes at its target.
## `press`: spin ticks shoot is held (from, to; to -1: held on to the end and `hold_after` ticks beyond).
func _spin_shot_run(press: Vector2i, hold_after: int, bot: bool) -> Dictionary:
	var m := _empty_match()
	var s := m.skaters[2]
	s.pos = Vector3(1.0, 0.0, 8.0)
	s.facing = 0.0
	s.vel = Vector3(0.0, 0.0, 7.0)
	m.give_puck(s)
	var spot := Vector3(0.5, 0.6, Rink.GOAL_Z)
	var its := _intents(m)
	var it: Intent = its[2]
	it.move = Vector3(0.0, 0.0, 1.0)
	var out := {"on_blade": true, "shot_tick": -1, "spin_end": -1, "shots": 0, "charge_end": -1.0, "charge_late": -1.0,
		"held_after": true, "spot": spot}
	var spin_k := -1
	for k in 120:
		it.special = k == 0
		var in_spin := s.state == Skater.State.SPIN
		if in_spin:
			spin_k += 1
		var holding := press.x >= 0 and in_spin and spin_k >= press.x and (press.y < 0 or spin_k <= press.y)
		holding = holding or (press.y < 0 and press.x >= 0 and spin_k >= press.x and not in_spin and out["spin_end"] >= 0
			and k <= int(out["spin_end"]) + hold_after)
		it.shoot = holding
		if bot:
			it.target = spot if holding else Vector3.ZERO
			it.power = 1.0
		else:
			it.aim_from = s.pos + Vector3(0.0, 2.4, -3.5)
			it.aim = (spot - it.aim_from).normalized()
			out["spot"] = Aim.resolve(m, s, it.aim_from, it.aim)["point"]
		m.step(its)
		for e in m.events:
			if e["kind"] == "shot" and e["who"] == s.id:
				out["shots"] = int(out["shots"]) + 1
				if int(out["shot_tick"]) < 0:
					out["shot_tick"] = k
		if in_spin and s.state != Skater.State.SPIN and int(out["spin_end"]) < 0:
			out["spin_end"] = k
			out["charge_end"] = s.charge
		elif int(out["spin_end"]) >= 0 and k == int(out["spin_end"]) + hold_after - 1:
			out["charge_late"] = s.charge
			out["held_after"] = s.has_puck
		if s.state == Skater.State.SPIN and k > 0:
			var stuck := m.puck.holder == s.id and m.puck.pos.distance_to(m.blade_spot(s)) < 0.05
			out["on_blade"] = bool(out["on_blade"]) and stuck
		if int(out["shot_tick"]) >= 0:
			out["hit"] = _fly_to_z(m, Rink.GOAL_Z)
			out["speed"] = m.puck.shot_speed
			break
	return out


func _spin_shot() -> void:
	var tap := _spin_shot_run(Vector2i(6, 8), 0, false)
	ok(bool(tap["on_blade"]), "a spin with shoot tapped keeps the puck on the blade until the spin ends")
	ok(int(tap["shot_tick"]) >= 0 and tap["shot_tick"] == tap["spin_end"], "shoot tapped mid-spin shoots on the tick the spin ends (shot %d, end %d)" % [tap["shot_tick"], tap["spin_end"]])
	var off: float = (tap.get("hit", Vector3(INF, INF, INF)) as Vector3).distance_to(tap["spot"])
	ok(off < 0.1, "the shot out of the spin goes through the aimed spot (off by %.3f m)" % off)
	var floor_speed := lerpf(Match.SHOT_MIN, float(Skater.ROLES["light"]["shot"]), Match.SPIN_SHOT_FLOOR)
	ok(float(tap.get("speed", 0.0)) >= floor_speed - 0.01, "a tap in the spin still gives a snap shot's power (%.1f m/s)" % float(tap.get("speed", 0.0)))
	var none := _spin_shot_run(Vector2i(-1, -1), 0, false)
	ok(int(none["shots"]) == 0 and int(none["spin_end"]) >= 0, "a spin with no shoot press gives no shot")
	var held := _spin_shot_run(Vector2i(4, -1), 20, false)
	ok(int(held["spin_end"]) >= 0 and bool(held["held_after"]), "shoot still held as the spin ends: no shot yet, the puck stays on the stick")
	ok(float(held["charge_late"]) > float(held["charge_end"]) and float(held["charge_end"]) > 0.0, "held past the spin's end, the meter keeps filling (%.2f -> %.2f)" % [held["charge_end"], held["charge_late"]])
	ok(int(held["shot_tick"]) == int(held["spin_end"]) + 21, "and the shot goes on release (tick %d, spin ended %d)" % [held["shot_tick"], held["spin_end"]])
	var bot := _spin_shot_run(Vector2i(3, 5), 0, true)
	var boff: float = (bot.get("hit", Vector3(INF, INF, INF)) as Vector3).distance_to(bot["spot"])
	ok(bot["shot_tick"] == bot["spin_end"] and boff < 0.1, "a bot's press mid-spin shoots at its target as the spin ends (off by %.3f m)" % boff)


## A person's intent: the crosshair pointing `aim_way` (flat world direction), the camera behind and above `s`.
func _person_aim(it: Intent, s: Skater, aim_way: Vector3) -> void:
	it.aim = (aim_way + Vector3(0.0, -0.15, 0.0)).normalized()
	it.aim_from = s.pos - s.forward() * 3.5 + Vector3(0.0, 2.4, 0.0)


## #12, the owner: "change the check and hit to be relative to the LS input, not the crosshairs." A person's body check
## goes where the left stick points (stick left, crosshair right: it goes left and hits the skater on the left); with
## the stick centred it goes the way the skater faces. Opponents stand left, right and ahead, 1.6 m off.
func _checks_follow_stick() -> void:
	for case in [["left", "left"], ["centred", "ahead"]]:
		var m := _empty_match()
		var s := m.skaters[1]
		s.pos = Vector3.ZERO
		s.facing = 0.0
		var left := -s.right()
		var spots := {"left": left, "right": s.right(), "ahead": s.forward()}
		var who := {}
		var k := 3
		for w in spots:
			m.skaters[k].pos = spots[w] * 1.6
			who[k] = w
			k += 1
		var its := _intents(m)
		var it: Intent = its[1]
		_person_aim(it, s, s.right())
		it.move = left if case[0] == "left" else Vector3.ZERO
		it.check = true
		m.step(its)
		it.check = false
		var went := s.vel.normalized()
		var hit := []
		for t in 30:
			for e in m.events:
				if e.kind == "check" and e.who == s.id:
					hit.append(who.get(int(e.target), "?"))
			m.step(its)
		var want: Vector3 = spots[case[1]]
		ok(went.dot(want) > 0.95 and hit == [case[1]], "a person's check, stick %s and crosshair right, goes %s (went %s, hit %s)"
				% [case[0], case[1], str(went), str(hit)])


## #12: the Dangler's poke check too. A carrier on its left (facing it): stick left, crosshair right steals the puck;
## stick right, crosshair left doesn't. A carrier straight ahead, stick centred, crosshair right: steals it.
func _pokes_follow_stick() -> void:
	for case in [["left", "left", true], ["right", "left", false], ["centred", "ahead", true]]:
		var m := _empty_match()
		var s := m.skaters[2]
		s.pos = Vector3.ZERO
		s.facing = 0.0
		var ways := {"left": -s.right(), "right": s.right(), "centred": Vector3.ZERO, "ahead": s.forward()}
		var c := m.skaters[3]
		var at: Vector3 = ways[case[1]]
		c.pos = at * 1.2
		c.facing = atan2(-at.x, -at.z)
		m.give_puck(c)
		var its := _intents(m)
		m.step(its)
		var it: Intent = its[2]
		var stick: Vector3 = ways[case[0]]
		_person_aim(it, s, -stick if stick != Vector3.ZERO else s.right())
		it.move = stick
		it.special = true
		m.step(its)
		var stole := false
		for e in m.events:
			if e.kind == "steal" and e.who == s.id:
				stole = true
		ok(s.state == Skater.State.POKE and stole == case[2], "a person's poke, stick %s and the carrier %s: steals %s (state %s, stole %s)"
				% [case[0], case[1], str(case[2]), Skater.State.keys()[s.state], str(stole)])
