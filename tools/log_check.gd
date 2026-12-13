extends SceneTree
## The play log (#68), end to end: practice played headless through the game the way a person plays it (real keys, the
## camera aimed by hand), the log written by the game itself into a folder of its own (PlayLog.log_dir, not the
## sessions folder), read back and checked line by line: the session line; each match's start and end; a release
## record for every scripted shot and pass with what the crosshair was on, the meter, the left stick (as the sim got it
## and as the keyboard had it) and how the puck went (the stick's way or the crosshair's, and why: setting off,
## crosshair on a goal, no stick), the puck's heading agreeing with it; the input edges at their ticks; a fake, a deke,
## a body check, sprinting; Directional passing switched off mid-session (a "set" line); the screens (pause, the menu); the
## Shooting drill's shots, results and resets; practice's puck back (#85); snapshots and states. Then a 60 s bot match
## with skater 1 marked as a person (no game node: a tool stepping the match by hand, as tools/selfplay.gd does), and
## last practice's Checking drill (#87: a hit on a dummy, the dummies on the end line). Prints a line a step,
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
## left stick held right and shoot held only 3 ticks and let go: the body is still turning toward the crosshair as the
## puck leaves, so the skater's frame and the camera's differ. The directional passing ticket's rule (70) is the
## skater's frame as the release was made; the record has to say the same, to the degree.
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
	_key(KEY_Q, true)
	_ticks(3)
	_key(KEY_Q, false)
	game.step_tick(DT)
	_key(KEY_D, false)
	_ticks(30)
	return on


## With the puck, the crosshair on `kind`, the left stick held right (D) or not, shoot held `hold` ticks and let go.
func _release(kind: String, stick: bool, hold: int = 24) -> String:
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
	_key(KEY_Q, true)
	_ticks(hold)
	_key(KEY_Q, false)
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
	Settings.put("dir_pass", true)   # (after the game's start: it reads the settings afresh)
	Settings.put("drill", 1)
	var menus: Menus = game.menus
	# Match 1: practice, Free skate, the Sniper, Directional passing on.
	game.start_practice("kb1", "medium")
	await process_frame   # (the log's watcher joins the tree)
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	_run(2.5)   # the puck drops
	var r_stick := _release("ice", true)
	var r_none := _release("ice", false)
	var r_turn := _release_turning()
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	_ticks(30)
	_key(KEY_SHIFT, false)
	_key(KEY_W, false)
	_ticks(10)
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
	# Directional passing off mid-session, then a release with the stick held: the crosshair's, "setting off".
	Settings.put("dir_pass", false)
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
	Settings.put("dir_pass", true)   # in the menus, between matches (the log's watcher sees it within a frame)
	Settings.put("drill", 2)
	await process_frame
	# Match 2: the Shooting drill: a shot at the net with the stick held (crosshair on a goal), then a release at the
	# ice with the stick held (the drill keeps the skater still: the record shows what the stick did).
	game.start_practice("kb1", "medium")
	await process_frame
	_run(0.5)
	var r_net := _release("net", true, 27)
	_run(2.5)
	var r_drill := _release("ice", true)
	_run(2.5)
	game.pause()
	menus.press("leave")
	await process_frame
	Settings.put("drill", 1)
	# Match 3: a bot match with skater 1 marked as a person, stepped by hand (no game node, no devices).
	var m3 := Match.new([["heavy", "medium", "light"], ["heavy", "medium", "light"]], ["realm", "greenskins"], {1: 0}, 5)
	m3.clock = 60.0
	var log3 := PlayLog.open(m3, {1: "fake0"})
	while log3 != null and m3.phase != Match.Phase.OVER and m3.phase_t < 200.0:
		var its: Array = []
		for i in m3.skaters.size():
			its.append(Bot.think(m3, i))
		m3.step(its)
		log3.tick(m3, its)
	if log3 != null:
		log3.close(m3)
	# Match 4: practice's Checking drill (#87): the person (no puck) body checks the boards dummy with E (#75) into the
	# boards: pinned there (#76) or down.
	Settings.put("drill", 3)
	await process_frame
	game.start_practice("kb1", "medium")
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
	game.pause()
	menus.press("leave")
	await process_frame
	Settings.put("drill", 1)
	# Read it back.
	var path := PlayLog.session_dir().path_join("log.jsonl")
	var lines := _lines(path)
	var session := _of(lines, "session")
	var starts := _of(lines, "start")
	var ends := _of(lines, "end")
	_ok("a session line first, with the version, git or build, and the sim's constants", not lines.is_empty()
			and lines[0].get("kind") == "session" and int(lines[0].get("v", 0)) == 2 and lines[0].has("match")
			and (lines[0]["match"] as Dictionary).has("FILL") and lines[0].has("controls") and lines[0].has("git"),
			"%d lines, first %s" % [lines.size(), lines[0].get("kind") if not lines.is_empty() else "-"])
	_ok("four matches in one session: starts 1-4 and their ends (left, left, over, left)", starts.size() == 4
			and ends.size() == 4 and starts.map(func(d): return int(d.n)) == [1, 2, 3, 4]
			and ends.map(func(d): return d.how) == ["left", "left", "over", "left"],
			"starts %s, ends %s" % [starts.map(func(d): return d.n), ends.map(func(d): return d.how)])
	var st1: Dictionary = starts[0] if starts.size() > 0 else {}
	var lu: Array = st1.get("lineup", [])
	var p1: Dictionary = lu[me] if lu.size() > me else {}
	_ok("the start line: practice, the drill, every setting, the person's device, tag, control and hand",
			st1.get("practice") == true and st1.get("drill") == "Free skate" and st1.get("settings", {}).size() == Settings.SPEC.size()
			and st1.get("settings", {}).get("dir_pass") == true and p1.get("person") == "kb1" and p1.get("ctrl") == "keyboard"
			and p1.get("tag") == "P1" and float(p1.get("hand", 0)) == s.stick_side, "%s; %s" % [st1.get("drill"), p1])
	var played := _match_lines(lines, 1) + _match_lines(lines, 2)   # the practice matches (the person: skater `me`)
	var rel := _of(played, "release")
	var mine := rel.filter(func(d): return int(d.who) == me)
	var rel3 := _of(_match_lines(lines, 3), "release")
	_ok("a release record for each scripted release (6), and for the bot-driven person's (no aim)", mine.size() == 6
			and rel.size() == 6 and not rel3.is_empty() and rel3.all(func(d): return d.why == "no aim"),
			"%d releases, %s; bot-driven %d" % [rel.size(), mine.map(func(d): return "%s/%s" % [d.ev, d.how]), rel3.size()])
	var a: Dictionary = mine[0] if mine.size() > 0 else {}
	_ok("release 1 (%s, the stick held right, Directional passing on): a pass along the stick" % r_stick,
			a.get("ev") == "pass" and a.get("how") == "stick" and a.get("why") == "" and a.get("dir_pass") == true
			and a.get("on", {}).get("kind") == "ice" and a.get("via") == "press" and a.get("off") != null
			and float(a.off) < 3.0 and a.get("stick") == [1.0, 0.0] and float(a.get("raw", 0)) > 0.9,
			_rel_text(a))
	_ok("release 1: the meter at release (24 ticks held), its power, held 0.4 s, the stick's and puck's headings agree",
			a.has("meter") and float(a.meter) > 0.45 and float(a.meter) < 0.6 and is_equal_approx(float(a.power), float(a.meter))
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
	_ok("release 2 (%s, the stick centred): the crosshair's way, why \"no stick\", the puck where the crosshair is" % r_none,
			b.get("how") == "crosshair" and b.get("why") == "no stick" and b.get("off") != null and float(b.off) < 3.0
			and b.get("move") == [0.0, 0.0] and b.get("ls") == [0.0, 0.0] and b.get("ls_rel") == null, _rel_text(b))
	var tr: Dictionary = mine[2] if mine.size() > 2 else {}
	var turned: Variant = absf(wrapf(float(tr.facing) - float(tr.yaw), -180.0, 180.0)) if tr.has("facing") and tr.has("yaw") \
			else null
	_ok("release 3 (%s, the camera 57 degrees off the skater, LT held 3 ticks so the body is still turning, the stick " % r_turn
			+ "right): the skater's right as it let go (70), the stick's heading within 0.5 degrees of the puck's",
			tr.get("how") == "stick" and tr.get("hd") != null and tr.get("stick_hd") != null
			and absf(wrapf(float(tr.hd) - float(tr.stick_hd), -180.0, 180.0)) < 0.5 and tr.get("ls_rel") != null
			and absf(float(tr.ls_rel) - 90.0) < 0.5 and tr.get("ls_off") != null and float(tr.ls_off) < 0.5
			and turned != null and float(turned) > 10.0,
			"%s; the skater %s deg off the camera" % [_rel_text(tr), turned])
	var c: Dictionary = mine[3] if mine.size() > 3 else {}
	_ok("release 4 (%s, the stick held, Directional passing switched off mid-session): \"setting off\"" % r_off,
			c.get("how") == "crosshair" and c.get("why") == "setting off" and c.get("dir_pass") == false
			and float(c.get("raw", 0)) > 0.9 and c.get("off") != null and float(c.off) < 3.0, _rel_text(c))
	var d4: Dictionary = mine[4] if mine.size() > 4 else {}
	_ok("release 5 (Shooting drill, %s, the stick held): a shot, \"crosshair on a goal\"" % r_net, d4.get("ev") == "shot"
			and d4.get("how") == "crosshair" and d4.get("why") == "crosshair on a goal" and d4.get("on", {}).get("kind") == "net"
			and float(d4.get("raw", 0)) > 0.9, _rel_text(d4))
	var e5: Dictionary = mine[5] if mine.size() > 5 else {}
	_ok("release 6 (Shooting drill, %s, the stick held; the drill keeps the skater still): along the stick, read from "
			% r_drill + "Intent.stick (ls right), the device's stick logged", e5.get("ev") == "pass"
			and float(e5.get("raw", 0)) > 0.9 and e5.get("move") == [0.0, 0.0] and e5.get("how") == "stick"
			and e5.get("ls") == [1.0, 0.0] and e5.get("off") != null and float(e5.off) < 0.5, _rel_text(e5))
	var ins := _of(played, "in").filter(func(d): return int(d.who) == me)
	var shoot_in := ins.filter(func(d): return d.k == "shoot")
	var up_at_release := true
	for r in mine:
		if r.via == "press" and not shoot_in.any(func(i): return i.down == false and is_equal_approx(float(i.t), float(r.t))):
			up_at_release = false
	_ok("input edges: shoot pressed and let go (let go on the release's own tick, with meter and held), sprint on / off",
			shoot_in.size() >= 12 and up_at_release and ins.any(func(d): return d.k == "sprint" and d.on == true)
			and ins.any(func(d): return d.k == "sprint" and d.on == false)
			and shoot_in.filter(func(d): return d.down == false).all(func(d): return d.has("meter") and d.has("held"))
			and shoot_in.all(func(d): return d.has("aim") and d.has("stick")), "%d shoot edges, kinds %s" % [shoot_in.size(),
			ins.map(func(d): return d.k)])
	var fetch_in := ins.filter(func(d): return d.k == "fetch")
	var fetch_ev := _of(played, "fetch").filter(func(d): return int(d.who) == me)
	_ok("practice's puck back (#85): G logged as an input edge that fetched, and the fetch event", fetch_in.size() == 1
			and fetch_in[0].did == "fetch" and fetch_in[0].puck == false and fetch_ev.size() == 1
			and is_equal_approx(float(fetch_ev[0].t), float(fetch_in[0].t)), "%s; %s" % [str(fetch_in), str(fetch_ev)])
	var fakes := _of(played, "fake").filter(func(d): return int(d.who) == me)
	_ok("a fake: the meter ran out with the puck, about 1.5 s after the press", fakes.size() == 1 and fakes[0].puck == true
			and absf(float(fakes[0].held) - Match.FILL * 2.0) < 0.05, str(fakes))
	var checks := ins.filter(func(d): return d.k == "check" or d.k == "body")
	_ok("the stick's button dekes with the puck, the body check (#75) checks without it", checks.size() == 2
			and checks[0].k == "check" and checks[0].did == "deke" and checks[0].puck == true and checks[1].k == "body"
			and checks[1].did == "check" and checks[1].puck == false
			and _of(lines, "act").any(func(d): return int(d.who) == me and d.s == "deke"), str(checks))
	var sets := _of(lines, "set")
	_ok("settings changed mid-session: Directional passing off (match 1), on and the drill (between matches)",
			sets.any(func(d): return d.key == "dir_pass" and d.value == false and d.was == true and float(d.t) > 5.0)
			and sets.any(func(d): return d.key == "dir_pass" and d.value == true)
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
			and ends.size() > 1 and ends[1].has("drill") and int(ends[1].drill.shots) == 1, str(drill))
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
	var size := FileAccess.get_file_as_bytes(path).size()
	var secs := 0.0
	for d in ends:
		secs += float(d.dur)
	_ok("the file stays a reasonable size: under 4 KB a second of play (Slampipe's: about 3)", size < secs * 4000.0,
			"%d KB for %.0f s of play" % [size / 1024, secs])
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
	return "%s via %s, on %s, how %s%s, dir_pass %s, move %s, stick %s, puck hd %s, stick hd %s, aim hd %s, off %s" % [
			d.get("ev"), d.get("via"), d.get("on", {}).get("kind"), d.get("how"),
			(" (" + String(d.why) + ")") if String(d.get("why", "")) != "" else "", d.get("dir_pass"), d.get("move"),
			d.get("stick"), d.get("hd"), d.get("stick_hd"), d.get("aim_hd"), d.get("off")]
