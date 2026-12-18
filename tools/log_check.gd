extends SceneTree
## The play log (#68), end to end: practice played headless through the game the way a person plays it (real keys, the
## camera aimed by hand), the log written by the game itself into a folder of its own (PlayLog.log_dir, not the
## sessions folder), read back and checked line by line: the session line; each match's start and end; a release
## record for every scripted shot and pass with what the crosshair was on, the meter, the left stick (as the sim got it
## and as the keyboard had it) and how the puck went (#86: a pass on Space the stick's way or straight ahead, a shot
## on Q exactly at the crosshair; and why), the puck's heading agreeing with it; the input edges at their ticks (A's
## too: charge, block, let go); a fake, a deke, a body check, the block on one knee (#154), sprinting; a setting changed
## mid-session (a "set" line); the screens (pause, the menu); the
## Shooting drill's shots, results and resets; practice's puck back (#85); snapshots and states. Then a 60 s bot match
## with skater 1 marked as a person (no game node: a tool stepping the match by hand, as tools/selfplay.gd does), and
## practice's Checking drill (#87: a hit on a dummy, the dummies on the end line; #131: a burst dummy logged coming back
## on its own end-zone dot), and last a match with icing and
## offside on (#107: the rules on the start line, an icing call logged). Prints a line a step,
## "log_check: N steps, M failed" and the log's path (python tools/session_report.py <that folder>).
##
##   Godot_console.exe --headless --path . --script res://tools/log_check.gd -- --check

const GAME := preload("res://scripts/game.gd")
const DT := 1.0 / 60.0
const DIR := "user://log_check"

var game
var _steps := 0
var _failed := 0


func _initialize() -> void:
	_main.call_deferred()


func _ok(what: String, cond: bool, detail: String = "") -> void:
	_steps += 1
	if not cond:
		_failed += 1
	print("%s  %s%s" % ["ok  " if cond else "FAIL", what, ("   (" + detail + ")") if detail != "" else ""])


func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _mouse(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_RIGHT if down and b == MOUSE_BUTTON_RIGHT else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _ticks(n: int) -> void:
	for i in n:
		game.step_tick(DT)


## secs of game with frames (the cameras follow), as flow_check does.
func _run(secs: float) -> void:
	for i in int(secs * 60.0):
		game.step_tick(DT)
		if i % 4 == 0:
			game.step_frame(DT * 4.0)


## The camera's pitch that puts the crosshair on `kind` (the ice a few metres ahead, or the net half a metre up);
## returns what it found ("" nothing).
func _aim_at(kind: String) -> String:
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	var pc: PlayerCam = game.split.cams[me]
	var found := ""
	var best := 99.0
	var best_p := pc.pitch
	for k in 120:
		var p := PlayerCam.PITCH_MIN + (PlayerCam.PITCH_MAX - PlayerCam.PITCH_MIN) * float(k) / 119.0
		pc.set_look(pc.yaw, p)
		var hit := Aim.resolve(m, s, pc.aim_from(), pc.aim_dir())
		var pt: Vector3 = hit["point"]
		if kind == "ice" and String(hit["kind"]) == "ice" and pt.distance_to(s.pos) > 4.0:
			return "the ice %.1f m ahead" % pt.distance_to(s.pos)
		if kind == "net" and String(hit["kind"]) == "net" and absf(pt.y - 0.5) < best:
			best = absf(pt.y - 0.5)
			best_p = p
			found = "the net at %.2f m up" % pt.y
	pc.set_look(pc.yaw, best_p)
	return found


## With the puck, the camera turned 1 rad (57 degrees) off the skater's heading and the crosshair on the ice there, the
## left stick held right and A (Space) held only 3 ticks and let go: the body is still turning toward the crosshair as
## the puck leaves, so the skater's frame and the camera's differ. Ticket 70's rule (kept for the pass, #86) is the
## skater's frame as the pass was made; the record has to say the same, to the degree.
func _release_turning() -> String:
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	var pc: PlayerCam = game.split.cams[me]
	var k := 0
	while m.phase != Match.Phase.PLAY and k < 400:
		game.step_tick(DT)
		k += 1
	_take(m, s)
	game.step_tick(DT)
	pc.set_look(s.facing + 1.0, pc.pitch)
	var on := _aim_at("ice")
	_key(KEY_D, true)
	_key(KEY_SPACE, true)
	_ticks(3)
	_key(KEY_SPACE, false)
	game.step_tick(DT)
	_key(KEY_D, false)
	_ticks(30)
	return on


## With the puck, the crosshair on `kind`, the left stick held right (D) or not, `button` (Q shoots, Space passes) held
## `hold` ticks and let go.
func _release(kind: String, stick: bool, hold: int = 24, button: Key = KEY_Q) -> String:
	var m: Match = game.m
	var s: Skater = m.skaters[game.humans.keys()[0]]
	var k := 0
	while m.phase != Match.Phase.PLAY and k < 400:   # (a goalie froze the puck: the faceoff first)
		game.step_tick(DT)
		k += 1
	_take(m, s)
	game.step_tick(DT)
	var on := _aim_at(kind)
	if stick:
		_key(KEY_D, true)
	_key(button, true)
	_ticks(hold)
	_key(button, false)
	game.step_tick(DT)
	_key(KEY_D, false)
	_ticks(30)
	return on


## The puck on `s`'s stick (off anyone else's).
func _take(m: Match, s: Skater) -> void:
	for o in m.skaters:
		o.has_puck = false
	m.give_puck(s)


func _lines(path: String) -> Array:
	var out := []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "":
			continue
		var v: Variant = JSON.parse_string(line)
		if v is Dictionary:
			out.append(v)
	return out


func _of(lines: Array, kind: String) -> Array:
	return lines.filter(func(d): return d.get("kind", "") == kind)


## The previous runs' logs out of the way (only this check's folder).
func _clear() -> void:
	var d := DirAccess.open(DIR)
	if d == null:
		return
	for sub in d.get_directories():
		DirAccess.remove_absolute(DIR.path_join(sub).path_join("log.jsonl"))
		DirAccess.remove_absolute(DIR.path_join(sub))


func _main() -> void:
	_clear()
	PlayLog.log_dir = DIR
	game = GAME.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	Settings.put("drill", 1)
	Settings.put("easy_pass", false)   # (#392 made it On by default; the plain passes below are logged as they were)
	var menus: Menus = game.menus
	# Match 1: practice, Free skate, the Ranger.
	game.start_practice("kb1", "ranger")
	await process_frame   # (the log's watcher joins the tree)
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	_run(2.5)   # the puck drops
	var r_stick := _release("ice", true, 24, KEY_SPACE)
	var r_none := _release("ice", false, 24, KEY_SPACE)
	var r_turn := _release_turning()
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	_ticks(30)
	_key(KEY_SHIFT, false)
	_key(KEY_W, false)
	_ticks(10)
	# Backwards (#216): Z held without the puck, the stick back (S): the skater backs off facing the other team's end
	# (#344; the puck beside him turns him toward it, Skater.BACK_LEAN at most).
	s.has_puck = false
	s.no_pick = 3.0
	m.puck.holder = -1
	m.puck.pos = s.pos + Vector3(8.0, Rink.PUCK_H * 0.5, 0.0)
	m.puck.vel = Vector3.ZERO
	_ticks(60)
	_key(KEY_Z, true)
	_key(KEY_S, true)
	_ticks(40)
	var back_held := s.backward and s.forward().z * Rink.attack_sign(s.team) > cos(Skater.BACK_LEAN) - 0.01 and s.vel.length() > 1.0
	_key(KEY_Z, false)
	_key(KEY_S, false)
	_ticks(10)
	# A dangle (#218): Z tapped with the puck and the stick back (S): the toe drag, the sim's dangle event in the log.
	_take(m, s)
	_ticks(5)
	_key(KEY_S, true)
	_key(KEY_Z, true)
	_ticks(3)
	_key(KEY_Z, false)
	_ticks(2)
	_key(KEY_S, false)
	_ticks(40)
	# A fake: shoot held with the puck past the meter's bottom (2 x FILL), then let go.
	_take(m, s)
	_ticks(2)
	_key(KEY_Q, true)
	_ticks(100)
	_key(KEY_Q, false)
	_ticks(5)
	# A deke (right mouse, the stick's button, with the puck and the stick right) and a body check (E, #75) without it.
	# Right mouse counts only while the mouse is captured, as in a match; headless Godot can't capture it.
	(game.controls["kb1"] as Controls).captured_for_tests = true
	_take(m, s)
	_ticks(30)
	_key(KEY_D, true)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	game.step_tick(DT)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	_key(KEY_D, false)
	(game.controls["kb1"] as Controls).captured_for_tests = false
	_ticks(70)
	s.has_puck = false
	s.no_pick = 3.0
	m.puck.holder = -1
	m.puck.pos = s.pos + Vector3(8.0, Rink.PUCK_H * 0.5, 0.0)
	m.puck.vel = Vector3.ZERO
	_ticks(70)
	_key(KEY_E, true)
	game.step_tick(DT)
	_key(KEY_E, false)
	_ticks(30)
	# The block on one knee (#154): Space held without the puck.
	_key(KEY_SPACE, true)
	_ticks(10)
	_key(KEY_SPACE, false)
	_ticks(30)   # (up off the knee, Match.BLOCK_RISE, before the next shot winds up)
	# A setting changed mid-session, then a shot on Q with the stick held: exactly at the crosshair (#86).
	Settings.put("shot_mode", 2)
	_ticks(2)
	var r_off := _release("ice", true)
	# Practice's puck back (#85): G with the puck away down the ice brings it to the stick.
	_ticks(20)
	_key(KEY_G, true)
	game.step_tick(DT)
	_key(KEY_G, false)
	_ticks(5)
	game.pause()
	await process_frame
	menus.press("leave")
	await process_frame
	Settings.put("shot_mode", 1)   # in the menus, between matches (the log's watcher sees it within a frame)
	Settings.put("drill", 2)
	await process_frame
	# Match 2: the Shooting drill: a shot at the net with the stick held (crosshair on a goal), then a release at the
	# ice with the stick held (the drill keeps the skater still: the record shows what the stick did).
	game.start_practice("kb1", "ranger")
	await process_frame
	_run(0.5)
	var r_net := _release("net", true, 27)
	_run(2.5)
	var r_drill := _release("ice", true, 24, KEY_SPACE)
	_run(2.5)
	# #217: a tap of Q (a snap shot) and Q held to the meter's top (a slap) at the net
	var r_snap := _release("net", false, 5)
	_run(2.5)
	var r_slap := _release("net", false, 50)
	_run(2.5)
	game.pause()
	menus.press("leave")
	await process_frame
	Settings.put("drill", 1)
	# Match 3: a bot match with skater 1 marked as a person, stepped by hand (no game node, no devices).
	var m3 := Match.new([["heavy", "medium", "light"], ["heavy", "medium", "light"]], ["realm", "greenskins"], {1: 0}, 5)
	m3.clock = 90.0      # (#412: 60 s, and with that seed the bot-driven person released nothing in open play)
	var log3 := PlayLog.open(m3, {1: "fake0"})
	while log3 != null and m3.phase != Match.Phase.OVER and m3.phase_t < 600.0:   # (sudden death can run long: #104's goalies)
		var its: Array = []
		for i in m3.skaters.size():
			its.append(Bot.think(m3, i))
		m3.step(its)
		log3.tick(m3, its)
	if log3 != null:
		log3.close(m3)
	# Match 4: practice's Checking drill (#87): the person (no puck) body checks the boards dummy with E (#75) into the
	# boards: pinned there (#76) or down. Played as the Ranger (#115), who then looses an arrow (V) at the centre dummy.
	Settings.put("drill", 3)
	await process_frame
	game.start_practice("kb1", "ranger")
	await process_frame
	var m4: Match = game.m
	var dm: DummyDrill = game.dummies
	var s4: Skater = m4.skaters[game.humans.keys()[0]]
	_run(1.0)
	var bo := dm.dummy(m4, DummyDrill.Kind.BOARDS)
	s4.has_puck = false
	m4.puck.holder = -1
	m4.puck.pos = Vector3(-8.0, Rink.PUCK_H * 0.5, 0.0)
	m4.puck.vel = Vector3.ZERO
	s4.no_pick = 2.0
	s4.pos = bo.pos + Vector3(-2.2, 0.0, 0.0)
	s4.vel = Vector3(10.0, 0.0, 0.0)
	s4.facing = PI * 0.5
	s4.cooldown = 0.0
	_key(KEY_E, true)
	game.step_tick(DT)
	_key(KEY_E, false)
	_run(2.0)
	# #115: the arrow, at the centre dummy (the Barbarian: it stumbles), the crosshair on its body.
	var ce := dm.dummy(m4, DummyDrill.Kind.CENTRE)
	s4.pos = ce.pos + Vector3(0.0, 0.0, -10.0 * signf(ce.pos.z if ce.pos.z != 0.0 else 1.0))
	s4.vel = Vector3.ZERO
	s4.state = Skater.State.SKATE
	s4.ability_cd = 0.0
	var to4 := ce.pos - s4.pos
	s4.facing = atan2(to4.x, to4.z)
	var pc4: PlayerCam = game.split.cams[s4.id]
	pc4.set_look(s4.facing, pc4.pitch)
	_run(0.5)     # the camera catches up with the skater put there
	var on_ce := false
	for k in 600:
		var p := PlayerCam.PITCH_MIN + (PlayerCam.PITCH_MAX - PlayerCam.PITCH_MIN) * float(k % 60) / 59.0
		pc4.set_look(s4.facing + (float(k / 60) - 4.5) * 0.02, p)
		var hit4 := Aim.resolve(m4, s4, pc4.aim_from(), pc4.aim_dir())
		if String(hit4["kind"]) == "skater" and int(hit4["who"]) == ce.id:
			on_ce = true
			break
	_key(KEY_V, true)
	game.step_tick(DT)
	_key(KEY_V, false)
	_run(1.5)
	# #131: a burst skater's way back in the log: the lap dummy burst (by the sim straight, as a check or an arrow
	# would; between ticks, so no burst line) comes back BURST_TIME later on an end-zone dot in its own zone, on the
	# side of the ice where it fell.
	var la := dm.dummy(m4, DummyDrill.Kind.LAP)
	var la_dot := Vector3((1.0 if la.pos.x >= 0.0 else -1.0) * Rink.END_DOT.x, 0.0,
			-Rink.attack_sign(la.team) * Rink.END_DOT.y)
	m4._explode(s4, la, Vector3(1.0, 0.0, 0.0))
	_run(Match.BURST_TIME + 0.3)
	game.pause()
	menus.press("leave")
	await process_frame
	Settings.put("drill", 1)
	# Match 5 (#107): icing and offside on, stepped by hand (as match 3): after the drop, a puck from behind team 0's red
	# line down past team 1's goal line, untouched: the icing call, logged as a whistle with why "icing".
	var m5 := Match.new([["heavy", "medium", "light"], ["heavy", "medium", "light"]], ["realm", "greenskins"], {1: 0}, 7)
	m5.icing = true
	m5.offside = true
	var log5 := PlayLog.open(m5, {1: "fake0"})
	var none: Array = []
	for i in m5.skaters.size():
		none.append(Intent.new())
	while m5.phase != Match.Phase.PLAY:
		m5.step(none)
		log5.tick(m5, none)
	for o in m5.team_skaters(0) + m5.team_skaters(1):
		o.pos = Vector3(-3.0 + o.id * 1.2, 0.0, 0.0)
		o.has_puck = false
	var a5 := m5.team_skaters(0)[0]
	a5.pos = Vector3(9.0, 0.0, -10.0)
	m5.puck.holder = -1
	m5.give_puck(a5)
	m5.release(a5, Vector3(9.0, 0.0, Rink.GOAL_Z + 4.0), 26.0, false)
	for k in 240:
		m5.step(none)
		log5.tick(m5, none)
		if m5.phase != Match.Phase.PLAY:
			break
	log5.close(m5)
	# Match 6 (#103): practice's Goalie drill, the person in goal with the goalie's keys: Q the glove, Space a loose puck
	# onto the stick and a pass, Space and R a clear, F a cover; then the drill's shooter fires.
	Settings.put("drill", 4)
	game.start_practice("kb1", "ranger")
	await process_frame
	var m6: Match = game.m
	var g6 := m6.goalie(0)
	var gd: GoalieDrill = game.gdrill
	_run(2.5)
	gd.state = GoalieDrill.State.WAIT
	gd.t = -100.0   # (the shooter waits until the scripted inputs are done)
	var put := func() -> void:
		for o in m6.skaters:
			o.has_puck = false
		m6.puck.holder = -1
		m6.puck.pos = g6.pos + g6.forward() * 0.6 + Vector3(0.0, Rink.PUCK_H * 0.5, 0.0)
		m6.puck.vel = Vector3.ZERO
	_key(KEY_Q, true)
	game.step_tick(DT)
	_key(KEY_Q, false)
	_ticks(45)
	put.call()
	_key(KEY_SPACE, true)
	game.step_tick(DT)
	_key(KEY_SPACE, false)
	game.step_tick(DT)
	_key(KEY_SPACE, true)
	_ticks(20)
	_key(KEY_SPACE, false)
	_ticks(30)
	put.call()
	_key(KEY_SPACE, true)
	game.step_tick(DT)
	_key(KEY_SPACE, false)
	game.step_tick(DT)
	_key(KEY_R, true)
	game.step_tick(DT)
	_key(KEY_R, false)
	_ticks(30)
	put.call()
	_key(KEY_F, true)
	game.step_tick(DT)
	_key(KEY_F, false)
	_run(3.0)
	gd.t = GoalieDrill.NEXT_WAIT
	_run(5.0)
	game.pause()
	menus.press("leave")
	await process_frame
	Settings.put("drill", 1)
	# Match 7 (#123): practice's Checking drill as the Paladin: the boards dummy and the centre dummy brought in round
	# him, then V: the smite (the wind-up, the strike, a hit on each in reach).
	Settings.put("drill", 3)
	await process_frame
	game.start_practice("kb1", "paladin")
	await process_frame
	var m7: Match = game.m
	var dm7: DummyDrill = game.dummies
	var s7: Skater = m7.skaters[game.humans.keys()[0]]
	_run(1.0)
	s7.has_puck = false
	m7.puck.holder = -1
	m7.puck.pos = Vector3(-8.0, Rink.PUCK_H * 0.5, 0.0)
	m7.puck.vel = Vector3.ZERO
	s7.pos = Vector3(0.0, 0.0, 0.0)
	s7.vel = Vector3.ZERO
	s7.facing = 0.0      # #155: the strike lands 1.2 m ahead; both dummies out past the kill ring
	s7.state = Skater.State.SKATE
	s7.ability_cd = 0.0
	var near7: Array[Skater] = [dm7.dummy(m7, DummyDrill.Kind.BOARDS), dm7.dummy(m7, DummyDrill.Kind.CENTRE)]
	near7[0].pos = s7.pos + Vector3(2.0, 0.0, 0.5)
	near7[1].pos = s7.pos + Vector3(-2.5, 0.0, 0.5)
	for d7 in near7:
		d7.vel = Vector3.ZERO
		d7.state = Skater.State.SKATE
	_key(KEY_V, true)
	game.step_tick(DT)
	_key(KEY_V, false)
	_run(1.0)
	game.pause()
	menus.press("leave")
	await process_frame
	Settings.put("drill", 1)
	# Match 8 (#126, #159): practice's Checking drill as the Sorcerer (the dummies sent off down the ice): a loose puck
	# 2.7 m behind her, V: the freeze (the cast, the puck frozen, then thawed), then a loose puck set inside her reach:
	# her magic draws it to her stick.
	Settings.put("drill", 3)
	await process_frame
	game.start_practice("kb1", "sorcerer")
	await process_frame
	var m8: Match = game.m
	var dm8: DummyDrill = game.dummies
	var s8: Skater = m8.skaters[game.humans.keys()[0]]
	_run(1.0)
	s8.has_puck = false
	m8.puck.holder = -1
	s8.pos = Vector3(0.0, 0.0, 0.0)
	s8.vel = Vector3.ZERO
	m8.puck.pos = s8.pos - s8.forward() * 2.7 + Vector3(0.0, Rink.PUCK_H * 0.5, 0.0)
	m8.puck.vel = Vector3.ZERO
	s8.state = Skater.State.SKATE
	s8.ability_cd = 0.0
	s8.no_pick = 0.0
	for k8 in [DummyDrill.Kind.BOARDS, DummyDrill.Kind.CENTRE]:
		var d8 := dm8.dummy(m8, k8)
		d8.pos = Vector3(-6.0 if k8 == DummyDrill.Kind.BOARDS else 6.0, 0.0, 18.0)
		d8.vel = Vector3.ZERO
	_key(KEY_V, true)
	game.step_tick(DT)
	_key(KEY_V, false)
	_run(Match.FREEZE_TIME + 1.0)
	s8.vel = Vector3.ZERO
	m8.puck.pos = s8.blade() + s8.forward() * 2.2
	m8.puck.pos.y = Rink.PUCK_H * 0.5
	m8.puck.vel = Vector3.ZERO
	_run(1.0)
	game.pause()
	menus.press("leave")
	await process_frame
	Settings.put("drill", 1)
	# Match 9 (#141, #156): practice's Checking drill as the Druid: V with the puck (his penguin, ticket 164: no cast), then without it aimed at
	# the centre dummy (the line of roots holds it); then the boards dummy stick checks his puck loose (thorns tangle its stick).
	Settings.put("drill", 3)
	await process_frame
	game.start_practice("kb1", "druid")
	await process_frame
	var m9: Match = game.m
	var dm9: DummyDrill = game.dummies
	var s9: Skater = m9.skaters[game.humans.keys()[0]]
	_run(1.0)
	var ce9 := dm9.dummy(m9, DummyDrill.Kind.CENTRE)
	s9.pos = ce9.pos + Vector3(0.0, 0.0, -10.0 * signf(ce9.pos.z if ce9.pos.z != 0.0 else 1.0))
	s9.vel = Vector3.ZERO
	s9.state = Skater.State.SKATE
	s9.ability_cd = 0.0
	var to9 := ce9.pos - s9.pos
	s9.facing = atan2(to9.x, to9.z)
	var pc9: PlayerCam = game.split.cams[s9.id]
	pc9.set_look(s9.facing, pc9.pitch)
	if not s9.has_puck:
		m9.give_puck(s9)
	_key(KEY_V, true)        # with the puck: the penguin (ticket 164), no cast
	game.step_tick(DT)
	_key(KEY_V, false)
	game.step_tick(DT)
	s9.ability_cd = 0.0      # (the penguin spent the shared cooldown: ready again for the roots)
	s9.penguin_t = 0.0
	s9.has_puck = false
	m9.puck.holder = -1
	m9.puck.pos = Vector3(-8.0, Rink.PUCK_H * 0.5, 0.0)
	m9.puck.vel = Vector3.ZERO
	s9.no_pick = 2.0
	_run(0.5)
	var on_ce9 := false
	for k in 600:
		var p9 := PlayerCam.PITCH_MIN + (PlayerCam.PITCH_MAX - PlayerCam.PITCH_MIN) * float(k % 60) / 59.0
		pc9.set_look(s9.facing + (float(k / 60) - 4.5) * 0.02, p9)
		var hit9 := Aim.resolve(m9, s9, pc9.aim_from(), pc9.aim_dir())
		if String(hit9["kind"]) == "skater" and int(hit9["who"]) == ce9.id:
			on_ce9 = true
			break
	_key(KEY_V, true)
	game.step_tick(DT)
	_key(KEY_V, false)
	_run(1.0)
	var bo9 := dm9.dummy(m9, DummyDrill.Kind.BOARDS)
	s9.no_pick = 0.0
	s9.state = Skater.State.SKATE
	m9.give_puck(s9)
	var pk9 := s9.blade()
	bo9.pos = Vector3(pk9.x, 0.0, pk9.z) + s9.right() * s9.stick_side * 1.2
	bo9.vel = Vector3.ZERO
	bo9.state = Skater.State.SKATE
	bo9.facing = atan2(-s9.right().x * s9.stick_side, -s9.right().z * s9.stick_side)
	bo9.poke_cd = 0.0
	m9._stick_check(bo9, Bot._stick_at(bo9, pk9))
	_run(0.6)
	game.pause()
	menus.press("leave")
	await process_frame
	Settings.put("drill", 1)
	# Match 10 (#212): Easy passing on, practice's Passing drill: facing the TARGET dummy (the camera too), Space tapped
	# with the stick centred: an easy pass at it, logged with who and why.
	Settings.put("easy_pass", true)
	Settings.put("drill", 6)
	await process_frame
	game.start_practice("kb1", "ranger")
	await process_frame
	var m10: Match = game.m
	var s10: Skater = m10.skaters[game.humans.keys()[0]]
	var sd10: SkillDrill = game.sdrill
	for k in 600:
		if sd10.target >= 0 and s10.has_puck and m10.phase == Match.Phase.PLAY:
			break
		game.step_tick(DT)
		if k % 4 == 0:
			game.step_frame(DT * 4.0)
	var tg10 := sd10.target
	var to10 := m10.skaters[tg10].blade() - m10.blade_spot(s10) if tg10 >= 0 else Vector3.FORWARD
	s10.facing = atan2(to10.x, to10.z)
	var pc10: PlayerCam = game.split.cams[s10.id]
	pc10.set_look(s10.facing, pc10.pitch)
	_key(KEY_SPACE, false)   # (Space let go first: a test before may have left it down, held off since)
	_ticks(2)
	_key(KEY_SPACE, true)
	_ticks(3)
	_key(KEY_SPACE, false)
	_run(1.5)
	var res10 := sd10.result
	game.pause()
	menus.press("leave")
	await process_frame
	Settings.put("easy_pass", false)
	Settings.put("drill", 1)
	# Read it back.
	var path := PlayLog.session_dir().path_join("log.jsonl")
	var lines := _lines(path)
	var session := _of(lines, "session")
	var starts := _of(lines, "start")
	var ends := _of(lines, "end")
	_ok("a session line first, with the version, git or build, and the sim's constants", not lines.is_empty()
			and lines[0].get("kind") == "session" and int(lines[0].get("v", 0)) == 3 and lines[0].has("match")
			and (lines[0]["match"] as Dictionary).has("FILL") and lines[0].has("controls") and lines[0].has("git"),
			"%d lines, first %s" % [lines.size(), lines[0].get("kind") if not lines.is_empty() else "-"])
	_ok("ten matches in one session: starts 1-10 and their ends (left, left, over, left, left, left, left, left, left, left)", starts.size() == 10
			and ends.size() == 10 and starts.map(func(d): return int(d.n)) == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
			and ends.map(func(d): return d.how) == ["left", "left", "over", "left", "left", "left", "left", "left", "left", "left"],
			"starts %s, ends %s" % [starts.map(func(d): return d.n), ends.map(func(d): return d.how)])
	var boxes := ends.filter(func(d): return d.has("box"))
	var real_n := starts.filter(func(d): return d.practice == false).map(func(d): return int(d.n))
	_ok("every real match's end line has its box score (#295): eight lines, their points, the MVP; practice's has none",
			real_n.size() >= 1 and boxes.map(func(d): return int(d.n)) == real_n
			and boxes[0].box.size() == 8 and boxes[0].has("mvp")
			and boxes[0].box.all(func(b): return b.has("on_goal") and b.has("points")), "real matches %s, with one %s" % [real_n, boxes.map(func(d): return int(d.n))])
	var st1: Dictionary = starts[0] if starts.size() > 0 else {}
	var lu: Array = st1.get("lineup", [])
	var p1: Dictionary = lu[me] if lu.size() > me else {}
	_ok("the start line: practice, the drill, every setting, the person's device, tag, control and hand",
			st1.get("practice") == true and st1.get("drill") == "Free skate" and st1.get("settings", {}).size() == Settings.SPEC.size()
			and not st1.get("settings", {}).has("dir_pass") and p1.get("person") == "kb1" and p1.get("ctrl") == "keyboard"
			and p1.get("tag") == "P1" and float(p1.get("hand", 0)) == s.stick_side, "%s; %s" % [st1.get("drill"), p1])
	var played := _match_lines(lines, 1) + _match_lines(lines, 2)   # the practice matches (the person: skater `me`)
	var rel := _of(played, "release")
	var mine := rel.filter(func(d): return int(d.who) == me)
	var rel3 := _of(_match_lines(lines, 3), "release")
	_ok("a release record for each scripted release (8), and for the bot-driven person's (no aim; a pass through its "
			+ "target, #86)", mine.size() == 8 and rel.size() == 8 and not rel3.is_empty()
			and rel3.all(func(d): return d.why == "no aim" and d.how == ("target" if d.ev == "pass" else "crosshair")),
			"%d releases, %s; bot-driven %d" % [rel.size(), mine.map(func(d): return "%s/%s" % [d.ev, d.how]), rel3.size()])
	var a: Dictionary = mine[0] if mine.size() > 0 else {}
	_ok("release 1 (%s, the stick held right, Space held and let go, #86): a pass along the stick" % r_stick,
			a.get("ev") == "pass" and a.get("how") == "stick" and a.get("why") == "stick pushed" and not a.has("dir_pass")
			and a.get("on", {}).get("kind") == "ice" and a.get("via") == "pass" and a.get("off") != null
			and float(a.off) < 3.0 and a.get("stick") == [1.0, 0.0] and float(a.get("raw", 0)) > 0.9,
			_rel_text(a))
	var pm := Match.pass_meter(23.0 / 60.0)
	_ok("release 1: the pass's meter at release (24 ticks held), its power, held 0.4 s, the stick's and puck's headings agree",
			a.has("meter") and absf(float(a.meter) - pm) < 0.02 and is_equal_approx(float(a.power), float(a.meter))
			and absf(float(a.get("held", 0)) - 0.4) < 0.02 and a.get("hd") != null and a.get("stick_hd") != null
			and absf(wrapf(float(a.hd) - float(a.stick_hd), -180.0, 180.0)) < 3.0 and a.has("yaw") and a.has("aim_from"),
			"meter %s, power %s, held %s, hd %s, stick_hd %s" % [a.get("meter"), a.get("power"), a.get("held"), a.get("hd"),
			a.get("stick_hd")])
	var lsl := _of(_match_lines(lines, 1), "ls").filter(func(d): return int(d.who) == me)
	_ok("the left stick (ls, Godot's stick axes): release 1 pushed right, +90 degrees from the skater, the puck within 3 "
			+ "degrees of that way; ls lines as it moved, the push before the release", a.get("ls") == [1.0, 0.0]
			and a.get("ls_rel") != null and absf(float(a.ls_rel) - 90.0) < 0.5 and a.get("ls_off") != null
			and float(a.ls_off) < 3.0 and a.has("facing") and lsl.size() >= 2
			and lsl.any(func(d): return d.ls == [1.0, 0.0] and float(d.t) < float(a.t))
			and _of(played, "p").all(func(d): return d.has("ls")),
			"ls %s, ls_rel %s, ls_off %s, facing %s; ls lines %s" % [a.get("ls"), a.get("ls_rel"), a.get("ls_off"),
			a.get("facing"), lsl.map(func(d): return "%s at %s" % [d.ls, d.t])])
	var b: Dictionary = mine[1] if mine.size() > 1 else {}
	_ok("release 2 (%s, the stick centred, Space): a pass straight ahead, why \"stick centred\", the puck that way" % r_none,
			b.get("ev") == "pass" and b.get("how") == "ahead" and b.get("why") == "stick centred" and b.get("off") != null
			and float(b.off) < 3.0
			and b.get("move") == [0.0, 0.0] and b.get("ls") == [0.0, 0.0] and b.get("ls_rel") == null, _rel_text(b))
	var tr: Dictionary = mine[2] if mine.size() > 2 else {}
	var turned: Variant = absf(wrapf(float(tr.facing) - float(tr.yaw), -180.0, 180.0)) if tr.has("facing") and tr.has("yaw") \
			else null
	_ok("release 3 (%s, the camera 57 degrees off the skater, Space held 3 ticks so the body is still turning, the stick " % r_turn
			+ "right): the skater's right as it let go (70), the stick's heading within 0.5 degrees of the puck's",
			tr.get("how") == "stick" and tr.get("hd") != null and tr.get("stick_hd") != null
			and absf(wrapf(float(tr.hd) - float(tr.stick_hd), -180.0, 180.0)) < 0.5 and tr.get("ls_rel") != null
			and absf(float(tr.ls_rel) - 90.0) < 0.5 and tr.get("ls_off") != null and float(tr.ls_off) < 0.5
			and turned != null and float(turned) > 10.0,
			"%s; the skater %s deg off the camera" % [_rel_text(tr), turned])
	var c: Dictionary = mine[3] if mine.size() > 3 else {}
	_ok("release 4 (%s, the stick held, Q: #86, LT only shoots): a shot exactly at the crosshair, \"shoot only shoots\"" % r_off,
			c.get("ev") == "shot" and c.get("how") == "crosshair" and c.get("why") == "shoot only shoots"
			and c.get("via") == "press" and float(c.get("raw", 0)) > 0.9 and c.get("off") != null and float(c.off) < 3.0,
			_rel_text(c))
	var d4: Dictionary = mine[4] if mine.size() > 4 else {}
	_ok("release 5 (Shooting drill, %s, the stick held, Q): a shot at the crosshair" % r_net, d4.get("ev") == "shot"
			and d4.get("how") == "crosshair" and d4.get("why") == "shoot only shoots" and d4.get("on", {}).get("kind") == "net"
			and float(d4.get("raw", 0)) > 0.9, _rel_text(d4))
	# #217: the shot's type in every shot's release record, and the power that type left with
	var sn: Dictionary = mine[6] if mine.size() > 6 else {}
	var sl: Dictionary = mine[7] if mine.size() > 7 else {}
	_ok("#217: the release records say which shot: release 4 and 5 (Q held 0.4 s) wrist shots at the meter's power up to "
			+ "WRIST_TOP; a tap (%s) a snap at SNAP_POWER; Q held to the top (%s) a slap at full power, the goalie warned "
			% [r_snap, r_slap] + "for its wind-up", c.get("shot") == "wrist" and d4.get("shot") == "wrist"
			and absf(float(c.get("power", 0)) - Match.wrist_power(Match.meter(23.0 * DT))) < 0.02
			and sn.get("ev") == "shot" and sn.get("shot") == "snap" and absf(float(sn.get("power", 0)) - Match.SNAP_POWER) < 0.001
			and float(sn.get("warn", -1)) == 0.0 and sl.get("ev") == "shot" and sl.get("shot") == "slap"
			and float(sl.get("power", 0)) == 1.0 and float(sl.get("warn", 0)) >= Match.SLAP_WINDUP - 0.001,
			"%s %s %s; %s %s %s; %s %s %s; %s %s %s" % [c.get("shot"), c.get("power"), c.get("warn"), d4.get("shot"),
			d4.get("power"), d4.get("warn"), sn.get("shot"), sn.get("power"), sn.get("warn"), sl.get("shot"), sl.get("power"),
			sl.get("warn")])
	_ok("#329: a shot's release record says whether it was let go in a gold band (only the slap held to the top: #364, PERFECT at the meter's peak)",
			[c, d4, sn].all(func(d: Dictionary) -> bool: return d.get("perfect") == false) and sl.get("perfect") == true,
			"%s" % [[c.get("perfect"), d4.get("perfect"), sn.get("perfect"), sl.get("perfect")]])
	var wind := _of(_match_lines(lines, 2), "slap_windup")
	var shots3 := rel3.filter(func(d): return d.ev == "shot")
	_ok("#217: the slap's wind-up is logged (a slap_windup event); the bot-driven person's shots carry their type too",
			wind.size() == 1 and shots3.all(func(d): return String(d.get("shot", "")) in ["snap", "wrist", "slap", "wrap", "one_timer"]),
			"%d wind-ups; %s" % [wind.size(), shots3.map(func(d): return d.get("shot"))])
	var e5: Dictionary = mine[5] if mine.size() > 5 else {}
	_ok("release 6 (Shooting drill, %s, the stick held, Space; the drill keeps the skater still): along the stick, read from "
			% r_drill + "Intent.stick (ls right), the device's stick logged", e5.get("ev") == "pass"
			and float(e5.get("raw", 0)) > 0.9 and e5.get("move") == [0.0, 0.0] and e5.get("how") == "stick"
			and e5.get("ls") == [1.0, 0.0] and e5.get("off") != null and float(e5.off) < 0.5, _rel_text(e5))
	var ins := _of(played, "in").filter(func(d): return int(d.who) == me)
	var shoot_in := ins.filter(func(d): return d.k == "shoot")
	var pass_in := ins.filter(func(d): return d.k == "pass")
	var up_at_release := true
	for r in mine:
		# (#217: a slap leaves when its wind-up is long enough, at most SLAP_WINDUP after the let-go)
		if r.via == "press" and not shoot_in.any(func(i): return i.down == false and (is_equal_approx(float(i.t), float(r.t))
				or (r.get("shot") == "slap" and float(i.t) <= float(r.t) and float(r.t) - float(i.t) <= Match.SLAP_WINDUP + 0.001))):
			up_at_release = false
		if r.via == "pass" and not pass_in.any(func(i): return i.down == false and is_equal_approx(float(i.t), float(r.t))):
			up_at_release = false
	_ok("input edges: shoot and A pressed and let go (let go on the release's own tick, with meter and held), sprint on / off",
			shoot_in.size() >= 6 and pass_in.size() >= 10 and up_at_release
			and pass_in.filter(func(d): return d.down == false).all(func(d): return d.has("meter") and d.has("held"))
			and pass_in.filter(func(d): return d.down == true and d.puck == true).all(func(d): return d.did == "charge") and ins.any(func(d): return d.k == "sprint" and d.on == true)
			and ins.any(func(d): return d.k == "sprint" and d.on == false)
			and shoot_in.filter(func(d): return d.down == false).all(func(d): return d.has("meter") and d.has("held"))
			and shoot_in.all(func(d): return d.has("aim") and d.has("stick")), "%d shoot edges, kinds %s" % [shoot_in.size(),
			ins.map(func(d): return d.k)])
	var back_in := ins.filter(func(d): return d.k == "backward")
	var back_p := _of(played, "p").filter(func(d): return int(d.id) == me and String(d.btn).contains("W"))
	_ok("backwards (#216): Z held logged as an input edge on and off, W in the p lines' buttons, the skater backing off facing up-ice",
			back_held and back_in.any(func(d): return d.on == true and d.puck == false)
			and back_in.any(func(d): return d.on == false) and back_p.size() >= 1,
			"%s; %d p lines with W" % [str(back_in), back_p.size()])
	var dangles := _of(played, "dangle").filter(func(d): return int(d.who) == me)
	_ok("dangles (#218): Z tapped with the puck and the stick back logged as a backward edge with the puck and a toe_drag dangle line",
			back_in.any(func(d): return d.on == true and d.puck == true) and dangles.size() == 1
			and dangles[0].dangle == "toe_drag" and dangles[0].has("from") and dangles[0].has("to"), str(dangles))
	var fetch_in := ins.filter(func(d): return d.k == "fetch")
	var fetch_ev := _of(played, "fetch").filter(func(d): return int(d.who) == me)
	_ok("practice's puck back (#85): G logged as an input edge that fetched, and the fetch event", fetch_in.size() == 1
			and fetch_in[0].did == "fetch" and fetch_in[0].puck == false and fetch_ev.size() == 1
			and is_equal_approx(float(fetch_ev[0].t), float(fetch_in[0].t)), "%s; %s" % [str(fetch_in), str(fetch_ev)])
	var fakes := _of(played, "fake").filter(func(d): return int(d.who) == me)
	_ok("a fake: the meter ran out with the puck, about 1.5 s after the press", fakes.size() == 1 and fakes[0].puck == true
			and absf(float(fakes[0].held) - Match.FILL * 2.0) < 0.05, str(fakes))
	var checks := ins.filter(func(d): return d.k == "check" or d.k == "body")
	var calls := pass_in.filter(func(d): return d.down == true and d.puck == false)
	var call_t := float(calls[0].t) if calls.size() > 0 else -1.0
	var call_ev := _of(played, "kneel").filter(func(d): return int(d.who) == me and is_equal_approx(float(d.t), call_t))
	var up_ev := _of(played, "kneel_up").filter(func(d): return int(d.who) == me and float(d.t) > call_t)
	_ok("A without the puck (#154): an in edge with did \"block\", a kneel event at its tick and a kneel_up after",
			calls.size() == 1 and calls[0].did == "block" and call_ev.size() == 1 and up_ev.size() == 1, str(calls))
	_ok("the stick's button dekes with the puck, the body check (#75) checks without it", checks.size() == 2
			and checks[0].k == "check" and checks[0].did == "deke" and checks[0].puck == true and checks[1].k == "body"
			and checks[1].did == "check" and checks[1].puck == false
			and _of(lines, "act").any(func(d): return int(d.who) == me and d.s == "deke"), str(checks))
	var sets := _of(lines, "set")
	_ok("settings changed mid-session: the shooting mode to Precision (match 1), back and the drill (between matches)",
			sets.any(func(d): return d.key == "shot_mode" and int(d.value) == 2 and int(d.was) == 1 and float(d.t) > 5.0)
			and sets.any(func(d): return d.key == "shot_mode" and int(d.value) == 1)
			and sets.any(func(d): return d.key == "drill" and int(d.value) == 2 and d.text == "Shooting"),
			str(sets.map(func(d): return "%s=%s at %s" % [d.key, d.value, d.t])))
	var screens := _of(lines, "screen").map(func(d): return "%s>%s" % [d.from, d.to])
	_ok("screens: the match, paused, back to the menu", screens.has("match>pause")
			and screens.any(func(x): return String(x).begins_with("pause>menu")), str(screens))
	var drill := _of(lines, "drill")
	var dos := drill.map(func(d): return d.do)
	var res := drill.filter(func(d): return d.do == "result")
	_ok("the Shooting drill: the shot, how it ended, the reset", dos.has("shot") and dos.has("reset") and res.size() >= 1
			and String(res[0].result) in ["goal", "save", "post", "wide", "short", "kept"]
			and ends.size() > 1 and ends[1].has("drill") and int(ends[1].drill.shots) == 3, str(drill))
	var snaps := _of(lines, "snap")
	var ok_snaps := snaps.all(func(d): return (d.r as Array).size() == 8 and (d.r[0] as Array).size() == 9)
	var ev := lines.filter(func(d): return d.kind in ["shot", "pass", "receive", "faceoff"])
	_ok("snapshots every 0.25 s with a row per skater; events with everyone's position; states; people's samples",
			snaps.size() > 100 and ok_snaps and ev.size() > 5 and ev.all(func(d): return d.has("@p") and d.has("@k"))
			and _of(lines, "act").size() > 10 and _of(lines, "p").size() > 50 and not lines.any(func(d): return d.kind == "stride"),
			"%d snaps, %d events, %d acts, %d p" % [snaps.size(), ev.size(), _of(lines, "act").size(), _of(lines, "p").size()])
	var e3: Dictionary = ends[2] if ends.size() > 2 else {}
	_ok("the bot match's end: score, winner, possession, time on the stick, stats", e3.get("how") == "over"
			and e3.has("possession") and float(e3.possession[0]) + float(e3.possession[1]) > 20.0 and e3.has("held")
			and e3.has("stats") and int(e3.get("winner", -2)) >= -1, "%s" % str(e3.get("score")))
	var st4: Dictionary = starts[3] if starts.size() > 3 else {}
	var e4: Dictionary = ends[3] if ends.size() > 3 else {}
	var on_bo := func(d): return d.kind == "check" and int(d.target) == bo.id and (d.down == true or d.tier == "pin")
	var hits4 := _match_lines(lines, 4).filter(on_bo)
	_ok("the Checking drill (#87): the start line names it, the check on the boards dummy is logged, the end line has the "
			+ "dummies and the pin or knockdown", st4.get("practice") == true and st4.get("drill") == "Checking" and hits4.size() == 1
			and e4.has("dummies") and int(e4.dummies.knockdowns) + int(e4.dummies.pins) == 1
			and (e4.dummies.ids as Array).has(float(bo.id)),
			"%s; %d hits; %s" % [st4.get("drill"), hits4.size(), str(e4.get("dummies"))])
	# #115: the Ranger's arrow in the log: the draw, the loose (where from, how fast) and the hit on the centre dummy.
	var m4l := _match_lines(lines, 4)
	var bows4 := m4l.filter(func(d): return d.kind == "bow")
	var arrows4 := m4l.filter(func(d): return d.kind == "arrow")
	var ahits4 := m4l.filter(func(d): return d.kind == "arrow_hit")
	_ok("the Ranger's arrow (#115): the start line has the Ranger, the draw, the loose and the hit (a stumble on the centre "
			+ "dummy) are logged", on_ce and str(st4.get("people", st4)).contains("ranger") and bows4.size() == 1
			and arrows4.size() == 1 and ahits4.size() == 1 and int(ahits4[0].target) == ce.id
			and ahits4[0].tier == "stumble" and ahits4[0].has("@p"),
			"crosshair on it %s; bows %d, arrows %d, hits %s" % [on_ce, bows4.size(), arrows4.size(), str(ahits4)])
	# #123: the Paladin's smite in the log: the start line has the Paladin, V's "in" line started SMITE, the wind-up, the
	# strike (where, how many) and a hit on each dummy in reach (the Ranger knocked back, the Barbarian shoved).
	var m7l := _match_lines(lines, 7)
	var st7: Dictionary = starts[6] if starts.size() > 6 else {}
	var in7 := m7l.filter(func(d): return d.kind == "in" and d.get("k", "") == "ability")
	var sm7 := m7l.filter(func(d): return d.kind == "smite")
	var ss7 := m7l.filter(func(d): return d.kind == "smite_strike")
	var sh7 := m7l.filter(func(d): return d.kind == "smite_hit")
	var tiers7 := sh7.map(func(d): return String(d.tier))
	tiers7.sort()
	_ok("the Paladin's smite (#123): the start line has the Paladin; V started SMITE; the wind-up, the strike and a hit on "
			+ "each dummy (back, push) are logged", str(st7.get("people", st7)).contains("paladin") and in7.size() == 1
			and in7[0].get("did", "") == "smite" and sm7.size() == 1 and ss7.size() == 1 and int(ss7[0].hits) == 2
			and tiers7 == ["back", "push"] and sh7[0].has("@p"),
			"in %s; smites %d, strikes %s, hits %s" % [str(in7), sm7.size(), str(ss7), str(tiers7)])
	# #126, #159: the Sorcerer in the log: the start line has her; V's "in" line started CAST; the freeze (where, off
	# nobody), the thaw, and her magic drawing the loose puck (then she has it).
	var m8l := _match_lines(lines, 8)
	var st8: Dictionary = starts[7] if starts.size() > 7 else {}
	var in8 := m8l.filter(func(d): return d.kind == "in" and d.get("k", "") == "ability")
	var wl8 := m8l.filter(func(d): return d.kind == "freeze")
	var we8 := m8l.filter(func(d): return d.kind == "thaw")
	var at8 := m8l.filter(func(d): return d.kind == "attract")
	_ok("the Sorcerer's freeze and pull (#126, #159): the start line has the Sorcerer; V started CAST; the freeze, the "
			+ "thaw and the pull are logged", str(st8.get("people", st8)).contains("sorcerer") and in8.size() == 1
			and in8[0].get("did", "") == "cast" and wl8.size() == 1 and int(wl8[0].get("from", 0)) == -1
			and we8.size() == 1 and at8.size() >= 1 and wl8[0].has("@p") and wl8[0].has("pos"),
			"in %s; freezes %s, thaws %s, pulls %d" % [str(in8), str(wl8), str(we8), at8.size()])
	# #141, #156: the Druid in the log: the start line has the Druid; V with the puck is his penguin (ticket 164: a
	# "penguin" line, no cast), V aimed at the centre dummy started ROOTS (roots_cast) and the line of roots held it; a
	# stick check that knocked his puck loose is a thorns line on the boards dummy.
	var m9l := _match_lines(lines, 9)
	var st9: Dictionary = starts[8] if starts.size() > 8 else {}
	var in9 := m9l.filter(func(d): return d.kind == "in" and d.get("k", "") == "ability")
	var none9 := m9l.filter(func(d): return d.kind == "penguin")
	var cast9 := m9l.filter(func(d): return d.kind == "roots_cast")
	var r9 := m9l.filter(func(d): return d.kind == "roots")
	var th9 := m9l.filter(func(d): return d.kind == "thorns")
	var held9: Array = (r9[0].get("held", []) as Array).map(func(h): return int(h)) if r9.size() > 0 else []   # (JSON: floats)
	_ok("the Druid's roots and thorns (#141, #156): the start line has the Druid; V with the puck logged his penguin and no "
			+ "cast; V at the centre dummy logged the cast and the line of roots holding it (held %s); the stick check's thorns" % str(held9),
			on_ce9 and str(st9.get("people", st9)).contains("druid") and in9.size() == 2 and in9[0].get("did", "") == ""
			and in9[1].get("did", "") == "roots" and none9.size() == 1 and cast9.size() == 1 and r9.size() == 1
			and held9.has(ce9.id) and r9[0].has("@p") and th9.size() == 1 and int(th9[0].target) == bo9.id,
			"crosshair on it %s; in %s; penguins %d, casts %d, roots %s, thorns %s" % [on_ce9, str(in9), none9.size(), cast9.size(),
			str(r9), str(th9)])
	var backs4 := m4l.filter(func(d): return d.kind == "respawn" and int(d.who) == la.id)
	var bp: Array = backs4[0].pos if backs4.size() == 1 else []
	_ok("a respawn (#131): the burst lap dummy's way back is logged on its own end-zone dot %s, on the side where it fell (the log rounds to 1 cm)"
			% str(la_dot), bp.size() == 3
			and Vector2(float(bp[0]) - la_dot.x, float(bp[2]) - la_dot.z).length() < 0.05 and backs4[0].has("@p"),
			"respawns %s" % str(backs4))
	# #107: the rules on the start line, the call as a whistle line, the counts in the end line's stats.
	var st5: Dictionary = starts[4] if starts.size() > 4 else {}
	var end5: Dictionary = ends[4] if ends.size() > 4 else {}
	var calls5 := _match_lines(lines, 5).filter(func(d): return d.kind == "whistle" and d.get("why") == "icing")
	_ok("icing and offside (#107): the start line has the rules, the icing call is logged (team, the dot), the end line counts it",
			st5.get("rules", {}).get("icing") == true and st5.get("rules", {}).get("offside") == true and calls5.size() == 1
			and int(calls5[0].get("team", -1)) == 0 and calls5[0].has("dot") and calls5[0].has("@p")
			and int(end5.get("stats", {}).get("icings", [0, 0])[0]) == 1,
			"%s; %s; %s" % [st5.get("rules"), str(calls5), str(end5.get("stats", {}).get("icings"))])
	# #103: the person in goal (match 6).
	var l6 := _match_lines(lines, 6)
	var st6: Dictionary = starts[5] if starts.size() > 5 else {}
	var lu6: Array = st6.get("lineup", [])
	var in6 := _of(l6, "in").filter(func(d): return int(d.who) == 6)
	var sv6 := in6.filter(func(d): return d.k == "save")
	var cv6 := in6.filter(func(d): return d.k == "cover")
	var pl6 := in6.filter(func(d): return d.k == "pass" and d.get("did", "") == "play")
	var rl6 := _of(l6, "release").filter(func(d): return int(d.who) == 6)
	_ok("the Goalie drill (#103): the start line names it and the person plays goalie 6", st6.get("drill") == "Goalie"
			and lu6.size() > 6 and lu6[6].get("person") == "kb1", "%s; %s" % [st6.get("drill"), lu6[6] if lu6.size() > 6 else "-"])
	var glove := func(d): return int(d.who) == 6 and d.move == "glove"
	_ok("a person in goal: Q logged as a save input that started the glove, and the save_move event", sv6.size() == 1
			and sv6[0].move == "glove" and sv6[0].did == true and _of(l6, "save_move").any(glove), str(sv6))
	_ok("a person in goal: Space played two loose pucks onto the stick; a pass (A) and a clear (LT / R) released, both "
			+ "marked goalie", pl6.size() == 2 and _of(l6, "goalie_play").size() == 2 and rl6.size() == 2
			and rl6[0].get("goalie") == true and rl6[0].via == "pass" and rl6[1].via == "clear" and rl6[1].ev == "pass"
			and rl6.all(func(d): return d.how == "ahead" and d.off != null and float(d.off) < 3.0),
			"plays %d; releases %s" % [pl6.size(), rl6.map(func(d): return "%s/%s off %s" % [d.via, d.how, d.get("off")])])
	_ok("a person in goal: F logged as a cover that covered, the cover event and the whistle", cv6.size() == 1
			and cv6[0].did == "cover" and _of(l6, "cover").size() == 1 and _of(l6, "whistle").size() >= 1, str(cv6))
	var dr6 := _of(l6, "drill").filter(func(d): return d.get("goalie", false) == true)
	var e6e: Dictionary = ends[5] if ends.size() > 5 else {}
	_ok("the Goalie drill: each shot's result logged; the end line counts them", dr6.size() >= 1
			and String(dr6[0].result) in ["goal", "save", "wide"] and e6e.has("goalie_drill")
			and int(e6e.goalie_drill.shots) >= 1, "%s; %s" % [str(dr6), str(e6e.get("goalie_drill"))])
	# #212: Easy passing (match 10).
	var st10: Dictionary = starts[9] if starts.size() > 9 else {}
	var rl10 := _of(_match_lines(lines, 10), "release").filter(func(d): return d.ev == "pass")
	var e10: Dictionary = rl10[0] if rl10.size() > 0 else {}
	var ez10: Dictionary = e10.get("easy_pass", {})
	_ok("easy passing (#212): the start line has it On; the pass's release line says easy, aimed at the TARGET dummy, why, "
			+ "how \"easy\" and the puck the way it was sent; the drill says caught", st10.get("easy_pass") == true
			and st10.get("settings", {}).get("easy_pass") == true and e10.get("easy") == true and int(ez10.get("to", -2)) == tg10
			and String(ez10.get("why", "")).begins_with("nearest straight ahead") and e10.get("how") == "easy"
			and e10.get("off") != null and float(e10.off) < 3.0 and res10 == "caught",
			"start %s; release %s, easy %s; drill %s" % [st10.get("easy_pass"), _rel_text(e10), str(ez10), res10])
	var size := FileAccess.get_file_as_bytes(path).size()
	var secs := 0.0
	for d in ends:
		secs += float(d.dur)
	# The session, start and end lines are written once a launch or a match, whatever its length (about 50 KB here, the
	# rink and every setting): they are left out of the rate, which is a second of play's (the combined #154-#165 run's
	# 172 s with them came to 4.04 KB a second, 3.75 without).
	var fixed := 0
	for ln in FileAccess.get_file_as_string(path).split("\n", false):
		if ln.begins_with("{\"kind\":\"session\"") or ln.begins_with("{\"kind\":\"start\"") or ln.begins_with("{\"kind\":\"end\""):
			fixed += ln.to_utf8_buffer().size() + 1
	_ok("the file stays a reasonable size: under 4 KB a second of play (Slampipe's: about 3), the once-a-match lines aside",
			size - fixed < secs * 4000.0,
			"%d KB for %.0f s of play, %d KB of it once-a-match lines" % [size / 1024, secs, fixed / 1024])
	print("log_check: %d steps, %d failed" % [_steps, _failed])
	print("log_check: the log is %s" % ProjectSettings.globalize_path(path).get_base_dir().get_file())
	game.queue_free()
	await process_frame
	quit(1 if _failed > 0 else 0)


## The lines of match `n` (1, 2 ...): from its start line to the next.
func _match_lines(lines: Array, n: int) -> Array:
	var out := []
	var cur := 0
	for d in lines:
		if d.kind == "start":
			cur = int(d.n)
		elif cur == n:
			out.append(d)
	return out


func _rel_text(d: Dictionary) -> String:
	if d.is_empty():
		return "no record"
	return "%s via %s, on %s, how %s%s, move %s, stick %s, puck hd %s, stick hd %s, aim hd %s, off %s" % [
			d.get("ev"), d.get("via"), d.get("on", {}).get("kind"), d.get("how"),
			(" (" + String(d.why) + ")") if String(d.get("why", "")) != "" else "", d.get("move"),
			d.get("stick"), d.get("hd"), d.get("stick_hd"), d.get("aim_hd"), d.get("off")]
