extends SceneTree
## Walks the whole shell headless, the way a person would, and checks each step landed where it should: the front
## menu, the join screen (two devices take cards, pick team and class, swap factions), a match played to the end by
## the sim (people's skaters get empty intents, bots play the rest), the final score, rematch, pause (settings from
## pause and back), the camera helpers (quick turn, puck cam, passing out through the boards with the wall faded), quit
## to menu, practice (alone: the others off the ice, no clock), and bots-only. Prints one line a
## step and "flow_check: N steps, M failed"; exits 1 on any failure.
##
##   Godot_console.exe --headless --path . --script res://tools/flow_check.gd -- --check

const GAME := preload("res://scripts/game.gd")
const DT := 1.0 / 60.0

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


## secs of game: ticks every 1/60 s, a drawn frame every 4th tick (views and cameras get exercised too).
func _run(secs: float) -> void:
	for i in int(secs * 60.0):
		game.step_tick(DT)
		if i % 4 == 0:
			game.step_frame(DT * 4.0)


## A device's press as the shell sees it: straight into the join screen's handling (no real input devices headless).
func _press(dev: String, what: Array) -> void:
	var p: Array[String] = []
	p.assign(what)
	game._lobby_input({dev: p})


## The first gamepad's Y, pressed or let go, for real: Input holds it, so Controls reads it as from a pad, and a tick
## of the shell turns it into presses the way a person's would.
func _pad_y(down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = JOY_BUTTON_Y
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## A Y press and release on the first gamepad, one shell tick each.
func _tap_y() -> void:
	_pad_y(true)
	game.step_tick(DT)
	_pad_y(false)
	game.step_tick(DT)


## Quick turn: about 180 degrees in about QT_TIME, eased (part way at half time). Puck cam: the puck (or its carrier)
## stays near the middle of the picture while play goes on. Walls: the camera passes out through the boards; the game
## puts the fading shader on the boards and glass.
func _camera_checks(m: Match) -> void:
	var pc: PlayerCam = game.split.cams[0]
	var y0 := pc.yaw
	game._camera_presses(0, pc, ["quick_turn"] as Array[String])
	var f := 0
	var half := 0.0
	while pc.turning() and f < 120:
		game.step_frame(1.0 / 120.0)
		f += 1
		if f == int(PlayerCam.QT_TIME * 60.0):
			half = absf(wrapf(pc.yaw - y0, -PI, PI))
	var turned := absf(wrapf(pc.yaw - y0, -PI, PI))
	_ok("quick turn: 180 degrees, eased", absf(turned - PI) < 0.03 and f <= int(PlayerCam.QT_TIME * 120.0) + 2
			and half > 0.6 and half < 2.6, "%.1f deg in %.2f s, %.0f deg at half time" % [rad_to_deg(turned), f / 120.0,
			rad_to_deg(half)])
	game._camera_presses(0, pc, ["puck_cam"] as Array[String])
	_ok("puck cam on", pc.puck_cam and game.hud.match_state().toast.contains("PUCK CAM"), game.hud.match_state().toast)
	var off: Array[float] = []
	var tick := 0
	while tick < 60 * 8 or (off.size() < 120 and tick < 60 * 20):    # 8 s of play, longer if a goal cut it short
		game.step_tick(DT)
		if tick % 2 == 0:
			game.step_frame(DT * 2.0)
			var tv: Variant = game.cam_target(0)
			if tick > 60 and tv != null and m.phase == Match.Phase.PLAY:
				var tp: Vector3 = tv
				var flat := Vector2(tp.x - pc.pivot.x, tp.z - pc.pivot.z).length()
				if flat > PlayerCam.TRACK_FULL + 1.0:
					off.append(rad_to_deg(pc.forward().angle_to(tp - pc.global_position)))
		tick += 1
	off.sort()
	var med := off[off.size() / 2] if off.size() > 0 else 99.0
	var p90 := off[int(off.size() * 0.9)] if off.size() > 0 else 99.0
	_ok("puck cam: the puck near the middle of the picture", off.size() > 40 and med < 5.0 and p90 < 15.0,
			"%d frames, off centre median %.1f deg, 90%% within %.1f deg" % [off.size(), med, p90])
	# The owner: "If you move the camera with your right stick it should go back to the puck when you release, and
	# puck cam should turn off when you press the button to activate puck cam again." Turn away with the stick, let go:
	# still on, and back on the puck; a quick turn doesn't switch it off either.
	# On a bare camera with the puck held still 10 m off (in a match the puck may come to you, which pauses it anyway).
	var pc2 := PlayerCam.new()
	var tp2 := Vector3(8.0, 0.5, 6.0)
	pc2.toggle_puck_cam()
	for what in ["stick", "quick turn"]:
		for i in 120:
			pc2.steer(Vector2.ZERO, DT, tp2)
		if what == "stick":
			for i in 30:
				pc2.steer(Vector2(0.05, 0.0), DT, tp2)
		else:
			pc2.quick_turn()
		var away := 0.0
		var back := 99.0
		for i in 120:
			pc2.steer(Vector2.ZERO, DT, tp2)
			var to := tp2 - pc2.pivot
			back = rad_to_deg(absf(wrapf(atan2(to.x, to.z) - pc2.yaw, -PI, PI)))
			if i < 30:
				away = maxf(away, back)
		_ok("puck cam: after a %s it is still on and back on the puck 2 s later" % what, pc2.puck_cam and away > 20.0
				and back < 2.0, "%.0f deg away at most, %.1f deg off 2 s later" % [away, back])
	pc2.free()
	game._camera_presses(0, pc, ["quick_turn"] as Array[String])
	_ok("puck cam: a quick turn in a match leaves it on", pc.puck_cam)
	game._camera_presses(0, pc, ["puck_cam"] as Array[String])
	_ok("puck cam off", not pc.puck_cam)
	# #15, the owner: "have Y mapped to "focus on puck"". Y on the gamepad, for real: P2's (skater 3's) puck cam on, then
	# off. Y does nothing else in a match: held, it is only factions (the join screen's) and puck cam, it fills no
	# intent, and the factions, the mode and P1's camera stay.
	var pc3: PlayerCam = game.split.cams[3]
	var c3: Controls = game.controls["pad0"]
	var f0: Array = game.factions.duplicate()
	_pad_y(true)
	var held := []
	for k in c3.held():
		if c3.held()[k]:
			held.append(String(k))
	var it := Intent.new()
	c3.fill(it, ["factions", "puck_cam"] as Array[String], Vector3.RIGHT, Vector3.FORWARD)
	var idle := it.move == Vector3.ZERO and not (it.check or it.special or it.shoot or it.sprint or it.stop)
	game.step_tick(DT)
	var on := pc3.puck_cam
	var toast: String = game.hud.match_state().toast
	_pad_y(false)
	game.step_tick(DT)
	_tap_y()
	_ok("Y on a gamepad: puck cam on, then off", on and toast.contains("PUCK CAM ON") and not pc3.puck_cam, "%s, %s" % [on, toast])
	_ok("Y in a match does nothing else", held == ["factions", "puck_cam"] and idle and game.factions == f0
			and game.mode == game.Mode.MATCH and not pc.puck_cam, "held %s, intent idle %s, factions %s" % [held, idle, game.factions])
	# Out through the boards: a skater by the side boards, the camera looking at centre ice from behind it.
	var cam := PlayerCam.new()
	root.add_child(cam)
	var by := Vector3(Rink.HALF_W - 0.6, 0.0, 0.0)
	cam.set_look(-PI * 0.5, PlayerCam.PITCH_START)
	cam.follow(by, Vector3.ZERO, 0.0)
	var sd := Rink.board_sd(cam.global_position)
	_ok("camera passes out through the boards", sd > 1.0 and sd <= PlayerCam.out_limit() + 0.01 and cam.reach > 3.0,
			"%.2f m past the boards (limit %.2f), boom %.2f m" % [sd, PlayerCam.out_limit(), cam.reach])
	cam.queue_free()
	var faded := 0
	for nm in ["Boards", "BoardTrim", "Glass", "GlassPosts"]:
		var mi := game.rink_view.get_node_or_null(nm) as MeshInstance3D
		if mi != null and mi.material_override is ShaderMaterial:
			faded += 1
	_ok("boards and glass fade in front of a camera outside", faded == 4, "%d of 4" % faded)


func _main() -> void:
	game = GAME.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	var menus: Menus = game.menus
	var hud: Hud = game.hud
	_ok("front menu", menus.screen == "front" and menus.state().focus == "play", str(menus.state().focus))
	# Settings and back.
	menus.press("settings")
	_ok("settings opens on Display", menus.screen == "settings" and menus.state().focus == "set_display")
	menus.back()
	_ok("settings back to front", menus.screen == "front")
	# Join screen: the keyboard and a gamepad take cards, pick, swap factions.
	game.controls["pad0"] = Controls.new("pad0")
	menus.press("play")
	_ok("join screen", game.mode == game.Mode.LOBBY and menus.screen == "lobby")
	_press("kb1", ["join"])
	_press("pad0", ["join"])
	_ok("two cards taken, one a team", game.joined.size() == 2 and game.joined[0].team == 0 and game.joined[1].team == 1,
			str(game.joined))
	_press("pad0", ["up"])
	_ok("class pick", game.joined[1].role == "heavy", str(game.joined[1].role))
	_press("pad0", ["team_prev"])
	_ok("team pick", game.joined[1].team == 0, str(game.joined[1].team))
	_press("pad0", ["team_next"])
	_press("kb1", ["factions"])
	_ok("factions swapped", game.factions == ["greenskins", "realm"] and menus.state().factions == ["GREENSKINS", "REALM"],
			str(menus.state().factions))
	# Y on the gamepad for real (Controls reads it; in a match the same button is the puck cam, #15): still swaps them.
	var dev_was: String = menus.last_dev
	game.step_tick(DT)   # a tick with nothing held: the Play button's press is spent
	_tap_y()
	var once: Array = game.factions.duplicate()
	_tap_y()
	_ok("Y on a gamepad swaps the factions on the join screen", once == ["realm", "greenskins"]
			and game.factions == ["greenskins", "realm"] and game.mode == game.Mode.LOBBY, "%s, then %s" % [once, game.factions])
	menus.last_dev = dev_was
	var lu: Dictionary = game.lineups()
	_ok("bots fill the classes left", lu.lines[0].size() == 3 and lu.lines[1].size() == 3 and lu.lines[1][0] == "heavy",
			str(lu.lines))
	_press("kb1", ["start"])
	_ok("match starts, split for two", game.mode == game.Mode.MATCH and game.split.cams.size() == 2 and game.split.is_split(),
			"cams %d" % game.split.cams.size())
	_ok("views: 8 skaters + puck", game.skater_views.size() == 8 and game.puck_view.visible)
	var m: Match = game.m
	_ok("people on the right skaters", m.skaters[0].human == 0 and m.skaters[3].human == 1 and m.skaters[3].role == "heavy",
			"%d %d %s" % [m.skaters[0].human, m.skaters[3].human, m.skaters[3].role])
	_ok("faceoff countdown on the HUD", hud.match_state().count != "", str(hud.match_state()))
	_run(2.5)
	_ok("puck dropped, play on", m.phase == Match.Phase.PLAY, Match.Phase.keys()[m.phase])
	var moved := m.skaters[1].pos.distance_to(Vector3(-6.5 * 1.0, 0, -4.0)) > 0.5 or m.skaters[2].vel.length() > 0.1
	_ok("bots skate", moved, str(m.skaters[1].pos))
	_camera_checks(m)
	# Pause, settings from pause, back, resume.
	game.pause()
	_ok("pause", game.mode == game.Mode.PAUSE and menus.screen == "pause" and menus.state().focus == "resume")
	var t0: float = m.clock
	_run(1.0)
	_ok("paused: the clock holds", is_equal_approx(m.clock, t0), "%.2f %.2f" % [m.clock, t0])
	menus.press("settings_p")
	_ok("settings from pause", menus.screen == "settings")
	menus.back()
	_ok("back to pause", menus.screen == "pause")
	menus.press("resume")
	_ok("resume", game.mode == game.Mode.MATCH and menus.screen == "")
	# Play it out (the clock cut to 20 s; in overtime past 60 s a goal is put in by hand: sudden death can run long).
	m.clock = minf(m.clock, 20.0)
	var goals := 0
	var forced := false
	var limit := 0
	while game.mode == game.Mode.MATCH and limit < 60 * 200:
		if m.overtime and limit > 60 * 60 and m.phase == Match.Phase.PLAY and not forced:
			forced = true
			m._goal(1)
		game.step_tick(DT)
		if limit % 6 == 0:
			game.step_frame(DT * 6.0)
		for e in m.events:
			if e.kind == "goal":
				goals += 1
		limit += 1
	_ok("match ends", game.mode == game.Mode.OVER and m.phase == Match.Phase.OVER,
			"%s after %.0f s, score %s, goals %d, overtime %s%s" % [Match.Phase.keys()[m.phase], limit / 60.0, str(m.score), goals,
			m.overtime, ", the winner put in by hand" if forced else ""])
	_ok("final score screen", menus.screen == "over" and menus.state().focus == "rematch" and menus.state().over_score != "",
			"%s / %s" % [menus.state().over, menus.state().over_score])
	print("      events: %s" % str(game.event_counts))
	menus.press("rematch")
	_ok("rematch", game.mode == game.Mode.MATCH and game.m != m and game.m.score == [0, 0] and game.split.cams.size() == 2)
	game.pause()
	menus.press("leave")
	_ok("quit to menu", game.mode == game.Mode.MENU and menus.screen == "front" and game.m == null)
	# Practice: alone, no clock.
	menus.press("practice")
	_ok("practice: pick a class", menus.screen == "practice" and menus.state().focus == "practice_medium")
	menus.press("practice_light")
	m = game.m
	_ok("practice starts", game.mode == game.Mode.MATCH and game.practice and m.skaters[0].role == "light"
			and game.split.cams.size() == 1, "%s" % m.skaters[0].role)
	_run(3.0)
	var hidden := 0
	for i in 6:
		if i != 0 and not game.skater_views[i].visible:
			hidden += 1
	var others_far := true
	for i in range(1, 6):
		if m.skaters[i].pos.distance_to(Vector3.ZERO) < 20.0:
			others_far = false
	_ok("practice: the others off the ice", hidden == 5 and others_far, "hidden %d" % hidden)
	var c0: float = m.clock
	_run(2.0)
	_ok("practice: no clock", is_equal_approx(m.clock, c0) and hud.match_state().clock == "PRACTICE", hud.match_state().clock)
	_ok("practice: the controls strip", hud.match_state().strip)
	game.pause()
	menus.press("leave")
	# Bots only.
	game.joined.clear()
	game._start_match()
	_run(3.0)
	_ok("bots only: broadcast camera", game.split.cams.is_empty() and game.cam.current and game.m.phase == Match.Phase.PLAY)
	print("flow_check: %d steps, %d failed" % [_steps, _failed])
	game.queue_free()
	await process_frame
	quit(1 if _failed > 0 else 0)
