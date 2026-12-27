extends SceneTree
## The options a player sets for this PC, tried on the real game headless.
## The graphics options (#549): what each quality really changes, in every arena, in the split-screen cells and in the snow;
## High the game exactly as before; the 3D resolution, the frame limit (the match's 60 steps a second whatever the picture
## does), a Steam Deck's own defaults, an old or damaged settings file.
## The buttons (#550): the usual ones as they always were, pressed for real; the buttons screen with a gamepad and with the
## keyboard (a pick, a swap, calling it off, a refusal, RESET); picks at random never clash; in play; every prompt names the
## person's own; two people each with theirs; the menus by gamepad with every button moved; the settings file.
##
##   Godot_console.exe --headless --path . --script res://tools/options_check.gd -- --check
##
## Prints a line a check, then "OPTIONS N checks, M failed"; exits 1 on any failure. It writes no settings file.

const GAME := preload("res://scripts/game.gd")
const DT := 1.0 / 60.0

var game
var menus: Menus
var _n := 0
var _failed := 0


func _initialize() -> void:
	_main.call_deferred()


func _ok(what: String, cond: bool, detail: String = "") -> void:
	_n += 1
	if not cond:
		_failed += 1
	print("%s  %s%s" % ["ok  " if cond else "FAIL", what, ("   (" + detail + ")") if detail != "" else ""])


func _run(secs: float) -> void:
	for i in int(secs * 60.0):
		game.step_tick(DT)
		if i % 4 == 0:
			game.step_frame(DT * 4.0)


## A row of the settings stepped, as a person does.
func _step(key: String, dir: int = 1) -> void:
	(menus._setting_rows[key] as UiOption).stepped.emit(dir)


# --- the picture ---

## What the arena standing has: [lights casting shadows, glow, moving fans drawn, moving fans moving].
func _arena() -> Array:
	var casts := 0
	for l: Light3D in game.rink_view.find_children("*", "Light3D", true, false):
		casts += int(l.shadow_enabled)
	var life: CrowdLife = game.rink_view.life
	var drawn := life.fans.filter(func(f: Dictionary) -> bool: return (f.node as Node3D).visible).size()
	var moving := life.fans.filter(func(f: Dictionary) -> bool: return (f.ap as AnimationPlayer).active).size()
	return [casts, (game.rink_view.env_node as WorldEnvironment).environment.glow_enabled, drawn, moving]


func _view(v: Viewport) -> Array:
	return [v.msaa_3d, v.screen_space_aa, v.scaling_3d_mode, snappedf(v.scaling_3d_scale, 0.001)]


func _snow() -> int:
	var s := SnowSpray.new(1)
	s.throw(Vector3.ZERO, Vector3.FORWARD, 1.0)
	var n := s.flying()
	s.free()
	return n


func _storm() -> int:
	var b := BlizzardFx.new()
	b.build(1)
	var n := (b.get_node("Snow") as MultiMeshInstance3D).multimesh.instance_count
	b.free()
	return n


func _video() -> void:
	var as_was := [Viewport.MSAA_4X, Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCALING_3D_MODE_BILINEAR, 1.0]
	_ok("a PC starts on High: 4x edges, the whole resolution, no frame limit, V-sync on", _view(root) == as_was
			and Settings.text_of("quality") == "High" and Settings.val("vsync") == true and Engine.max_fps == 0, str(_view(root)))
	var full := {}
	for a in [1, 2, 3]:
		Settings.put("arena", a)
		game.build_arena(a)
		full[a] = _arena()
	_ok("High: every arena has its shadow light, its glow and all its fans, as before", full.values().all(func(x: Array) -> bool:
			return x[0] == 1 and x[1] and x[2] == x[3] and x[2] >= CrowdLife.GLASS), str(full))
	var snow := [_snow(), _storm()]
	_ok("High: all the snow, as before", snow == [SnowSpray.MAX, BlizzardFx.FLAKES + BlizzardFx.GUSTS], str(snow))
	menus.press("settings")
	menus.press("settings_page2")
	var line := menus._page_text.text
	_step("quality")
	_ok("Quality steps round to Low, and the line under the rows says what it leaves out", Settings.text_of("quality") == "Low"
			and line.begins_with("High") and menus._page_text.text.begins_with("Low"), menus._page_text.text)
	_ok("Low at once: no edge samples but the cheap filter", _view(root) == [Viewport.MSAA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA,
			Viewport.SCALING_3D_MODE_BILINEAR, 1.0], str(_view(root)))
	var low := [_arena()]   # (the arena standing, then each one built on Low)
	for a in [1, 2, 3]:
		Settings.put("arena", a)
		game.build_arena(a)
		low.append(_arena())
	_ok("Low: no shadow light, no glow, no moving fans, in the arena standing and every one built", low.all(func(x: Array) -> bool:
			return x == [0, false, 0, 0]), str(low))
	_ok("Low: the painted crowd stays", game.rink_view.get_node_or_null("Crowd") != null)
	var less := [_snow(), _storm()]
	_ok("Low: less snow", less[0] < snow[0] * 0.5 and less[1] < snow[1] * 0.5, "%s of %s" % [less, snow])
	_step("quality")
	var mid := _arena()
	_ok("Medium: 2x edges, a shadow, the glow, half the fans", _view(root)[0] == Viewport.MSAA_2X and mid[0] == 1 and mid[1]
			and mid[2] == mid[3] and absi(mid[2] * 2 - full[3][2]) <= 1, "%s; %s" % [_view(root), mid])
	_step("quality")
	_ok("High again: just as it was", _view(root) == as_was and _arena() == full[3] and [_snow(), _storm()] == snow, str(_arena()))
	# split screen: the options changed from the pause menu
	menus.back()
	game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "hand": 0.0},
			{"device": "pad0", "team": 1, "role": "heavy", "tag": "P2", "hand": 0.0}]
	game._start_match()
	_run(0.2)
	game.pause()
	menus.press("settings_p")
	for k in 4:
		_step("render_scale", -1)
	_step("quality")
	var cells: Array = game.split.cells().map(func(c: Dictionary) -> Array: return _view(c.vp))
	var want := [Viewport.MSAA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCALING_3D_MODE_FSR, 0.8]
	_ok("split screen: Low and 80% from the pause menu, in both views at once", cells == [want, want] and _view(root) == want
			and Settings.text_of("render_scale") == "80%", str(cells))
	menus.press("settings_reset")
	cells = game.split.cells().map(func(c: Dictionary) -> Array: return _view(c.vp))
	_ok("DEFAULTS: both views as they were", cells == [as_was, as_was], str(cells))
	game.enter_menu()
	menus.press("settings")
	for i in 20:
		_step("render_scale", -1)
	var least := Settings.text_of("render_scale")
	for i in 20:
		_step("render_scale")
	_ok("the 3D resolution stops at 50% and 100%", least == "50%" and Settings.text_of("render_scale") == "100%", least)
	menus.back()


## The frame limit for real: the engine's own loop for a while, the steps and the frames it does counted.
func _frame_limit() -> void:
	menus.press("settings")
	_step("fps_cap")
	_ok("Frame limit steps to 30 and the engine has it", Settings.val("fps_cap") == "30" and Engine.max_fps == 30)
	var f0 := Engine.get_process_frames()
	var p0 := Engine.get_physics_frames()
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < 2000000:
		await process_frame
	var secs := (Time.get_ticks_usec() - t0) / 1000000.0
	var frames := (Engine.get_process_frames() - f0) / secs
	var steps := (Engine.get_physics_frames() - p0) / secs
	_ok("30 pictures a second, still 60 steps of the match", frames < 33.0 and absf(steps - 60.0) < 4.0, "%.1f and %.1f" % [frames, steps])
	_step("fps_cap", -1)
	_ok("and back to none", Settings.text_of("fps_cap") == "None" and Engine.max_fps == 0)
	menus.back()


func _files() -> void:
	var all := func() -> Array: return Graphics.KEYS.map(func(k: String) -> Variant: return Settings.val(k))
	Settings.deck_test = 1
	Settings.begin()
	_ok("a Steam Deck starts on Medium, 60 a second", all.call() == [2, 1.0, "60", true], str(all.call()))
	Settings.put("quality", 3)
	Settings.reset()
	_ok("... and DEFAULTS there gives the Deck's", all.call() == [2, 1.0, "60", true])
	var picked := ConfigFile.new()
	picked.set_value("video", "quality", 3)
	Settings.read(picked)
	_ok("... what its player picked is kept", Settings.val("quality") == 3 and Settings.val("fps_cap") == "60")
	Settings.deck_test = 0
	Settings.begin()
	var old := ConfigFile.new()   # (a file of before #549)
	for it in [["video", "display", "borderless"], ["video", "arena", 2], ["audio", "master_vol", 0.3], ["audio", "music_list", 2]]:
		old.set_value(it[0], it[1], it[2])
	Settings.read(old)
	_ok("an old settings file: its own values, and the picture as it was", all.call() == [3, 1.0, "off", true] and Settings.val("arena") == 2
			and Settings.val("display") == "borderless" and is_equal_approx(Settings.val("master_vol"), 0.3) and Settings.val("window_size") == "1600x900",
			str(all.call()))
	var bad := ConfigFile.new()
	for it in [["quality", 9], ["render_scale", 0.01], ["fps_cap", "7"], ["vsync", "yes"], ["window_size", "0x0"]]:
		bad.set_value("video", it[0], it[1])
	Settings.read(bad)
	_ok("a damaged one: inside the ranges, or the default", all.call() == [3, 0.5, "off", true] and Settings.val("window_size") == "1600x900",
			str(all.call()))
	var room := Rect2i(0, 0, 1920, 1040)
	_ok("a window larger than the screen is made to fit it, in the middle", Settings.window_box(Vector2i(2560, 1440), room) == room
			and Settings.window_box(Vector2i(1280, 720), room) == Rect2i(320, 160, 1280, 720))
	Settings.deck_test = -1
	Settings.begin()
	game.apply_graphics()


# --- the buttons (#550) ---

func _pad(b: int, down: bool, dev := 0) -> void:
	var e := InputEventJoypadButton.new()
	e.device = dev
	e.button_index = b as JoyButton
	e.pressed = down
	_send(e)


func _axis(a: int, v: float, dev := 0) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = dev
	e.axis = a as JoyAxis
	e.axis_value = v
	_send(e)


func _key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k as Key
	e.keycode = k as Key
	e.pressed = down
	_send(e)


func _mouse(b: int, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b as MouseButton
	e.position = Vector2(4, 4)
	e.pressed = down
	_send(e)


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(b: int, dev := 0) -> void:
	for down in [true, false]:
		_pad(b, down, dev)
		game.step_tick(DT)


func _tap_key(k: int) -> void:
	for down in [true, false]:
		_key(k, down)
		game.step_tick(DT)


## Every button of a device as [action, codes], to compare.
func _all(dev: String) -> Dictionary:
	var out := {}
	for a in Binds.actions(dev):
		out[a] = Binds.codes(dev, a).duplicate()
	return out


func _cell(id: String) -> void:
	(menus._buttons["bind_" + id] as Button).grab_focus()


func _usual() -> void:
	var bad := []
	for row in UiText.CONTROLS + UiText.MATCH_CONTROLS + UiText.GOALIE_CONTROLS + UiText.DRILL_CONTROLS + UiText.PRACTICE_CONTROLS:
		for pad in [false, true]:
			var said := UiText.keys(row, pad)
			if said != String(row[2 if pad else 1]) and not (row[0] == "Puck cam" and pad and said == ""):
				bad.append([row[0], said])
	_ok("the usual buttons are the ones there were, by name in every row", bad.is_empty(), str(bad))
	_ok("no two of them clash", Binds.clashes("kb1").is_empty() and Binds.clashes("pad0").is_empty(), str(Binds.clashes("kb1") + Binds.clashes("pad0")))
	# Pressed for real, one after the other: which of a match's actions each does.
	var c: Controls = game.controls["kb1"]
	c.captured_for_tests = true
	var want := {KEY_Q: ["shoot", "g_glove"], KEY_SPACE: ["pass_btn"], KEY_SHIFT: ["sprint"], KEY_E: ["body", "g_blocker"], KEY_CTRL: ["stop"],
			KEY_C: ["stop", "g_pad_r"], KEY_Z: ["backward", "g_pad_l"], KEY_V: ["ability"], KEY_R: ["quick_turn", "g_clear"], KEY_F: ["puck_cam", "g_cover"],
			KEY_TAB: ["scores"], KEY_G: ["fetch"], KEY_X: ["g_five"], KEY_W: ["skate_up"], KEY_A: ["skate_left"], KEY_S: ["skate_down"], KEY_D: ["skate_right"]}
	bad.clear()
	for k in want:
		_key(k, true)
		var on := _on(c, "kb1")
		_key(k, false)
		if on != want[k]:
			bad.append([OS.get_keycode_string(k), on])
	for b in {MOUSE_BUTTON_LEFT: 0, MOUSE_BUTTON_RIGHT: 0, MOUSE_BUTTON_MIDDLE: 0, MOUSE_BUTTON_XBUTTON1: 0}:
		_mouse(b, true)
		var on := _on(c, "kb1")
		_mouse(b, false)
		if on != {MOUSE_BUTTON_LEFT: ["shoot", "g_clear"], MOUSE_BUTTON_RIGHT: ["check"], MOUSE_BUTTON_MIDDLE: ["quick_turn"], MOUSE_BUTTON_XBUTTON1: ["backward"]}[b]:
			bad.append([b, on])
	var p: Controls = game.controls["pad0"]
	want = {JOY_BUTTON_A: ["pass_btn"], JOY_BUTTON_B: ["stop"], JOY_BUTTON_X: ["check", "g_cover"], JOY_BUTTON_Y: ["ability"], JOY_BUTTON_LEFT_SHOULDER: ["body"],
			JOY_BUTTON_RIGHT_SHOULDER: ["backward"], JOY_BUTTON_RIGHT_STICK: ["quick_turn"], JOY_BUTTON_LEFT_STICK: [], JOY_BUTTON_BACK: ["scores", "fetch"]}
	for b in want:
		_pad(b, true)
		var on := _on(p, "pad0")
		_pad(b, false)
		if on != want[b]:
			bad.append([b, on])
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.5)
	if _on(p, "pad0") != ["shoot", "g_clear"]:
		bad.append(["LT", _on(p, "pad0")])
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.5)
	if _on(p, "pad0") != ["shoot", "sprint", "g_clear", "g_five"]:
		bad.append(["LT + RT", _on(p, "pad0")])
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_ok("each key and button pressed for real does what it always did", bad.is_empty(), str(bad))


func _on(c: Controls, dev: String) -> Array:
	var h := c.held()
	var out := Binds.actions(dev).filter(func(a: String) -> bool: return h[a])
	if h.get("g_five", false) and not "g_five" in out:
		out.append("g_five")
	return out


func _screen() -> void:
	menus.last_dev = "pad0"
	menus.press("settings")
	menus.press("settings_buttons")
	game.step_tick(DT)
	await process_frame
	_ok("Settings, BUTTONS opens on the gamepad's page when a gamepad opened it", menus.screen == "buttons" and menus.buttons_view.dev == "pad0"
			and menus.state().focus == "bind_sprint/0", str(menus.state().focus))
	_tap(JOY_BUTTON_A)
	var asks := menus.buttons_view.asking == "bind_sprint/0" and Controls.listening and menus.buttons_view.line().contains("Start calls it off")
	_tap(JOY_BUTTON_START)
	_ok("A asks for the new button; Start calls it off, nothing changed", asks and menus.buttons_view.asking == "" and not Controls.listening
			and not Binds.changed("pad0") and menus.screen == "buttons")
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_X)
	_ok("Sprint on X: the stick check, X's old action, gets RT, and the line says both", Binds.codes("pad0", "sprint") == ["b2"]
			and Binds.codes("pad0", "check") == ["t5"] and menus.buttons_view.line() == "Sprint: X.   Stick check / deke: RT.   Cover / freeze: RT."
			and (menus._buttons["bind_check/0"] as Button).text == "RT", menus.buttons_view.line())
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_B)
	_ok("B can be picked and doesn't leave the screen", Binds.codes("pad0", "sprint") == ["b1"] and Binds.codes("pad0", "stop") == ["b2"]
			and menus.screen == "buttons")
	_tap(JOY_BUTTON_A)
	var at: String = menus.state().focus
	_tap(JOY_BUTTON_DPAD_DOWN)
	_ok("so can the D-pad, without moving the picker", Binds.codes("pad0", "sprint") == ["b12"] and menus.state().focus == at)
	_tap(JOY_BUTTON_A)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.9)
	game.step_tick(DT)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_ok("and a trigger: Shoot and Clear move to the D-pad", Binds.codes("pad0", "sprint") == ["t4"] and Binds.codes("pad0", "shoot") == ["b12"]
			and Binds.codes("pad0", "g_clear") == ["b12"] and Binds.clashes("pad0").is_empty(), str(_all("pad0")))
	_tap(JOY_BUTTON_A)
	menus.buttons_view.tick(ButtonsView.ASK_SECS + 0.1)
	_ok("nobody presses anything: it gives up", menus.buttons_view.asking == "" and not Controls.listening)
	_tap(JOY_BUTTON_A)
	_key(KEY_T, true)
	_key(KEY_T, false)
	_pad(JOY_BUTTON_Y, true, 1)
	_pad(JOY_BUTTON_Y, false, 1)
	_ok("another device's press isn't taken for it", menus.buttons_view.asking != "" and Binds.codes("pad0", "sprint") == ["t4"])
	_tap(JOY_BUTTON_START)
	var pad_now := _all("pad0")
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	_ok("LB turns to the keyboard's page", menus.buttons_view.dev == "kb1" and menus.screen == "buttons", menus.buttons_view.dev)
	# The keyboard's: Enter, then a key.
	_cell("shoot/1")
	_tap_key(KEY_ENTER)
	_tap_key(KEY_T)
	_ok("keyboard: Shoot's second button on T; the mouse still shoots; Glove keeps Q", Binds.codes("kb1", "shoot") == ["m1", "k%d" % KEY_T]
			and Binds.codes("kb1", "g_glove") == ["k%d" % KEY_Q], menus.buttons_view.line())
	_cell("pass_btn/0")
	_tap_key(KEY_ENTER)
	_tap_key(KEY_SHIFT)
	_ok("Pass on Shift: Sprint gets Space", Binds.codes("kb1", "pass_btn") == ["k%d" % KEY_SHIFT] and Binds.codes("kb1", "sprint") == ["k%d" % KEY_SPACE])
	_cell("body/0")
	_tap_key(KEY_ENTER)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	_ok("Body check on the right mouse button", Binds.codes("kb1", "body") == ["m2"] and Binds.codes("kb1", "check") == ["k%d" % KEY_E])
	var was := _all("kb1")
	_cell("ability/1")
	_tap_key(KEY_ENTER)
	_tap_key(KEY_G)
	_ok("a second button that is another action's only one is refused, with why", _all("kb1") == was
			and menus.buttons_view.line() == "G is the only button for Puck back (practice).", menus.buttons_view.line())
	_cell("shoot/0")
	_tap_key(KEY_ENTER)
	_tap_key(KEY_F1)
	var still := menus.buttons_view.asking != ""
	_mouse(MOUSE_BUTTON_WHEEL_UP, true)
	still = still and menus.buttons_view.asking != ""
	_tap_key(KEY_ESCAPE)
	_ok("F1 and the wheel can't be used; Esc calls it off and stays on the screen", still and _all("kb1") == was and menus.screen == "buttons"
			and menus.buttons_view.asking == "")
	_cell("shoot/1")
	_tap_key(KEY_ENTER)
	_tap_key(KEY_BACKSPACE)
	_ok("Backspace empties a second place", Binds.codes("kb1", "shoot") == ["m1"] and (menus._buttons["bind_shoot/1"] as Button).text == "-")
	_ok("the gamepad's stayed as they were all along", _all("pad0") == pad_now)
	menus.buttons_view.show_device("pad0")
	var off := (menus._buttons["bind_puck_cam/0"] as Button).text
	menus.press("bind_puck_cam/0")
	_tap(JOY_BUTTON_LEFT_STICK)
	_ok("the gamepad's puck cam says it is off; picking its own button again turns it on", off == "L3 off" and Settings.val("l3_puck_cam") == true
			and (menus._buttons["bind_puck_cam/0"] as Button).text == "L3" and menus.buttons_view.line().contains("turned on"), menus.buttons_view.line())
	Settings.put("l3_puck_cam", false)
	menus.buttons_view.show_device("kb1")
	menus.press("buttons_reset")
	_ok("RESET: this device's usual ones, the other device's kept", not Binds.changed("kb1") and _all("pad0") == pad_now
			and menus.buttons_view.line().begins_with("Keyboard + mouse"), menus.buttons_view.line())
	game.step_tick(DT)
	_tap(JOY_BUTTON_B)
	_ok("B goes back to the settings, on BUTTONS", menus.screen == "settings" and menus.state().focus == "settings_buttons", str(menus.state().focus))
	menus.back()
	Binds.clear()
	game.buttons_changed()


## Whatever is picked in whatever order: nothing clashes, nothing is ever without a button.
func _any_order() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 550
	var bad := []
	var done := 0
	for dev in ["kb1", "pad0"]:
		var all := []
		for a in Binds.actions(dev):
			all.append_array(Binds.usual(dev, a))
		for k in ([KEY_T, KEY_Y, KEY_1, KEY_UP, KEY_ALT].map(func(x: int) -> String: return "k%d" % x) if dev == "kb1" else ["b11", "b12", "b16"]):
			all.append(k)
		for i in 1500:
			var a: String = Binds.actions(dev)[rng.randi() % Binds.actions(dev).size()]
			var code: String = all[rng.randi() % all.size()]
			var slot := 0 if dev == "pad0" else rng.randi() % 2
			var got := Binds.assign(dev, a, slot, code)
			done += int(got.ok)
			if got.ok and not code in Binds.codes(dev, a):
				bad.append("%s isn't on %s" % [a, code])
			if not Binds.clashes(dev).is_empty() or Binds.actions(dev).any(func(x: String) -> bool: return Binds.codes(dev, x).is_empty()):
				bad.append(str(_all(dev)))
				break
	_ok("3000 picks at random (%d taken): never a clash, never an action without a button" % done, bad.is_empty() and done > 2000, str(bad.slice(0, 2)))
	Binds.clear()


func _in_a_match() -> void:
	for it in [["shoot", "b10"], ["sprint", "b0"], ["puck_cam", "b11"]]:
		Settings.set_button("pad0", it[0], 0, it[1])
	Settings.set_button("kb1", "skate_up", 0, "k%d" % KEY_UP)
	Settings.set_button("kb1", "skate_left", 0, "k%d" % KEY_LEFT)
	Settings.set_button("kb1", "skate_down", 0, "k%d" % KEY_DOWN)
	Settings.set_button("kb1", "skate_right", 0, "k%d" % KEY_RIGHT)
	Settings.set_button("kb1", "ability", 0, "k%d" % KEY_B)
	Settings.set_button("pad1", "ability", 0, "b9")
	game.apply_settings()
	game.buttons_changed()
	_ok("picking a button for the gamepad's puck cam turns it on (#109's switch)", Settings.val("l3_puck_cam") == true and game.controls["pad0"].l3_cam)
	var p: Controls = game.controls["pad0"]
	var it := Intent.new()
	_pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	_pad(JOY_BUTTON_A, true)
	p.fill(it, p.presses(), Vector3.RIGHT, Vector3.FORWARD)
	_ok("in play: RB shoots, A sprints, and neither does its old job", it.shoot and it.sprint and not it.backward and not it.pass_held)
	p.precise = 0.4
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	p.look(0.0)
	var slow := p.look(DT).x
	_pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	p.look(0.0)
	var fast := p.look(DT).x
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_pad(JOY_BUTTON_A, false)
	p.precise = 1.0
	_ok("the Precision aim slows with the button Shoot is on now", fast > 0.0 and is_equal_approx(slow, fast * 0.4), "%.4f of %.4f" % [slow, fast])
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.6)
	p.fill(it, p.presses(), Vector3.RIGHT, Vector3.FORWARD)
	_ok("a trigger does whatever moved onto it: skating backwards", it.backward and not it.shoot)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var k: Controls = game.controls["kb1"]
	_key(KEY_UP, true)
	k.fill(it, k.presses(), Vector3.RIGHT, Vector3.FORWARD)
	_ok("the arrows skate, and the play log writes the same", it.move.is_equal_approx(Vector3.FORWARD) and Controls.skate_keys() == Vector2(0, -1), str(it.move))
	Controls.muted = true
	_ok("the developer chat open: still nothing gets through (#337)", k.held().values().count(true) == 0 and k.stick() == Vector2.ZERO)
	Controls.muted = false
	_key(KEY_UP, false)
	# Two people on one PC, each with their own.
	game.controls["pad1"] = Controls.new("pad1")
	game.joined = [{"device": "pad0", "team": 0, "role": "ranger", "tag": "P1", "hand": 0.0}, {"device": "pad1", "team": 1, "role": "heavy", "tag": "P2", "hand": 0.0}]
	game._start_match()
	_run(0.2)
	var hint := []
	for id in game.humans:
		hint.append((game.split.hairs[id] as CrossHair).icons._ab_key.text)
	_ok("two people, two gamepads: each one's icon names their own ability button", hint == ["Y", "LB"], str(hint))
	Settings.set_button("pad0", "ability", 0, "b14")
	game.buttons_changed()
	_ok("... and follows a change at once", (game.split.hairs[game.humans.keys()[0]] as CrossHair).icons._ab_key.text == "D-right")
	var prompts: Array = game.hud.draw_lines().map(func(x: Array) -> String: return str(x[0]))
	_run(0.1)
	_tap(JOY_BUTTON_START)
	var card := " ".join(PackedStringArray(Menus._texts(menus._controls_grid)))
	_ok("Start pauses, and the pause card has their buttons", menus.screen == "pause" and card.contains("Arrows") and card.contains("D-pad right")
			and card.contains("Sprint Shift A"), card)
	_tap(JOY_BUTTON_START)
	_ok("Start resumes", game.mode == game.Mode.MATCH, str(prompts))
	game.enter_menu()


func _words() -> void:
	var said := [UiText.class_line("ranger", "kb1"), UiText.class_line("ranger", "pad0"), UiText.by_device(Tutorial.ABOUT[1], "pad0"),
			UiText.by_device(Tutorial.LINES[2][0], "kb1"), CompendiumText.button(UiText.SHOOT_ROW, "pad0"), str(CompendiumText.topic("passing", "kb1")[0][1]),
			UiText.by_device(Settings.SHOT_MODE_TEXT[1], "pad0"), UiText.by_device("Puck cam on {{puck_cam}|gamepad {puck_cam}}", "kb1")]
	_ok("the words follow: a class's line, the tutorial, the compendium, the settings", said[0].begins_with("B: an arrow") and said[1].begins_with("D-pad right: an arrow")
			and said[2].contains("fill RB for") and said[3] == "Pass goes the way you hold Arrows." and said[4] == "RB" and said[5].contains("you hold Arrows")
			and said[6].begins_with("Hold RB") and said[7] == "Puck cam on gamepad D-pad up", str(said))
	game.start_practice("pad0", "ranger")
	var side: Array = game.hud.match_state().side_lines
	_ok("practice's columns too", str(side).contains("RB") and str(side).contains("D-pad right"), str(side).left(300))
	game.enter_menu()


## Every button of a gamepad moved: the menus still work by it, from the front menu to a match and back, and to RESET.
func _menus_after() -> void:
	Binds.clear()
	var order := Binds.actions("pad0")
	for i in order.size():
		Binds.assign("pad0", order[i], 0, String(Binds.codes("pad0", order[(i + 5) % order.size()])[0]))
	game.buttons_changed()
	menus.last_dev = "pad0"
	menus.show_screen("front")
	(menus._buttons["settings"] as Control).grab_focus()
	var went := []
	for b in [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_B]:
		_tap(b)
		await process_frame
		went.append([menus.screen, menus._page])
	(menus._buttons["settings"] as Control).grab_focus()
	_tap(JOY_BUTTON_A)
	(menus._buttons["settings_buttons"] as Control).grab_focus()
	_tap(JOY_BUTTON_A)
	await process_frame
	var here := menus.screen
	(menus._buttons["buttons_reset"] as Control).grab_focus()
	_tap(JOY_BUTTON_A)
	_ok("every button moved: a gamepad still opens, turns, leaves and resets", went == [["settings", 0], ["settings", 1], ["settings", 1], ["front", 1]]
			and here == "buttons" and not Binds.changed("pad0"), "%s, %s" % [went, here])
	_tap(JOY_BUTTON_B)
	_tap(JOY_BUTTON_B)


func _buttons_file() -> void:
	Binds.clear()
	Binds.assign("kb1", "pass_btn", 0, "k%d" % KEY_SHIFT)
	Binds.assign("kb1", "shoot", 1, "k%d" % KEY_T)
	Binds.assign("pad1", "sprint", 0, "b2")
	var had := [_all("kb1"), _all("pad0"), _all("pad1")]
	var cf := ConfigFile.new()
	Binds.write(cf)
	var back := ConfigFile.new()
	back.parse(cf.encode_to_text())
	Binds.clear()
	Settings.read(back)
	_ok("kept in the settings file, only what was changed, each device's own", [_all("kb1"), _all("pad0"), _all("pad1")] == had
			and cf.get_section_keys("buttons").size() == 6, str(cf.get_section_keys("buttons")))
	Settings.read(ConfigFile.new())
	_ok("a settings file of before: the usual buttons", Binds.custom.is_empty())
	var bad := ConfigFile.new()
	for it in [["kb1/shoot", 7], ["kb1/pass_btn", "k%d" % KEY_ESCAPE], ["kb1/fly", "k65"], ["kb1/sprint", ""], ["pad0/sprint", "b6"], ["pad0/shoot", "k65"],
			["net7/shoot", "b1"], ["kb1/ability", "kx"], ["kb1/body", "k84"], ["pad1/pass_btn", "b1"]]:
		bad.set_value("buttons", it[0], it[1])
	Settings.read(bad)
	_ok("a damaged one: what means nothing is left out, a device whose buttons clash gets the usual ones", Binds.custom == {"kb1": {"body": ["k84"]}}, str(Binds.custom))
	Settings.begin()
	_ok("DEFAULTS leaves the buttons alone (they have a RESET of their own)", _defaults_keep())


func _defaults_keep() -> bool:
	Binds.assign("kb1", "body", 0, "k84")
	Settings.reset()
	var kept := Binds.codes("kb1", "body") == ["k84"]
	Settings.begin()
	return kept


func _main() -> void:
	game = GAME.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	menus = game.menus
	game.controls["pad0"] = Controls.new("pad0")
	game.apply_settings()
	_video()
	await _frame_limit()
	_files()
	_usual()
	await _screen()
	_any_order()
	_in_a_match()
	_words()
	await _menus_after()
	_buttons_file()
	_ok("no settings file was written", Settings.saves == 0)
	print("OPTIONS %d checks, %d failed" % [_n, _failed])
	game.queue_free()
	await process_frame
	quit(1 if _failed > 0 else 0)
