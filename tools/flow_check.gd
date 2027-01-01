extends SceneTree
## Walks the whole shell headless, the way a person would, and checks each step landed where it should: the front
## menu, the join screen (#114: two pads at once, each on its own step: A joins, left / right the team, A, left / right
## through every class, A, down to START; B a step back at each; the faction pickers; two of one class on a side with
## a bot on the class left; switch the side they shoot from with H and X and the match gives them it, #44; walk their
## own cursors onto the button row; a last round, sides remembered, starts a match with down + A on START), a match played to the end by the sim
## (people's skaters get empty intents, bots play the rest), the final score, rematch, pause (settings from pause and
## back), the Developer settings (the shooting mode; Precision slows a real gamepad's right stick while LT is held,
## #33), the camera helpers (quick turn, puck cam, passing out through the boards with the wall faded), quit to menu,
## practice (its Shoots row and H; alone: the others off the ice, no clock; its controls in two columns down the
## edges, #57; the hit and the poke check on their own real buttons, #54; the body check on LB / E, #75; the stick check
## on X where the left stick points, #77, #294), practice's Shooting drill (a real shot
## with Q, its arc, back on the spot after it; #35), the Checking drill (#87: three dummies, the lap one end to end, a
## real body check floors the boards one and it gets back up in place), the puck back (#85: Back / G in practice, no
## pause), the pass on A (#86: no Directional passing row on the Developer page; in practice A / Space goes the way
## the left stick is held, LT / Q exactly at the crosshair whatever the stick; #67: also with the stick let go just
## before A), the class ability
## (#62, #63: Y on a real gamepad and V on the keyboard swing the barbarian's bat in practice; a skater without one does
## nothing; Y in a match is no longer the puck cam, L3 is), and bots-only. The arena (#51): Settings' Arena steps to the
## tavern behind the menus and the first matches are played in it; changed in a pause, the rematch is in the castle;
## the join screen's ARENA button steps it too (an online person's press does nothing). Goal replays (#89), in split
## screen: a goal starts one, it shows the seconds before the goal and ends on the puck in the net, slowing down near
## the end, the score and clock stand still, the faceoff follows; a second goal's is skipped with a key. The Developer
## overlays (#169): Off none; On the pass arrow, the shot's arc and the console in practice, each cell its own in split
## screen, gone when turned Off from the pause menu. The compendium (#284): opened, every class in both bodies, its
## chart and words, the D-pad's way round it, every How to play topic, and out again. The
## tournament (#306): a run from the menu through a win, a loss and, in a new one, the crown. Prints one line a step and
## "flow_check: N steps, M failed"; exits 1 on any failure.
##
##   Godot_console.exe --headless --path . --script res://tools/flow_check.gd -- --check

const GAME := preload("res://scripts/game.gd")
const DT := 1.0 / 60.0

var game
var _steps := 0
var _failed := 0
var _tour_horn := false         # the round was settled as the match's last look began (_tour_end_match)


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


## The first gamepad's stick or trigger, for real (Input holds it; Controls reads it as from a pad).
func _pad_axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## How fast the first gamepad's right stick, pushed all the way right, turns the camera (radians a second) with LT at
## `lt`, after `frames` frames of it (30: well past the slow-down's ease).
func _rs_rate(c: Controls, lt: float, frames: int = 30) -> float:
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, lt)
	_pad_axis(JOY_AXIS_RIGHT_X, 1.0)
	var d := Vector2.ZERO
	for i in frames:
		d = c.look(DT)
	_pad_axis(JOY_AXIS_RIGHT_X, 0.0)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	for i in 30:
		c.look(DT)   # let go of both: back to full speed
	return d.x / DT


## The smallest window shows the game's 1600 x 900 (wider or taller ones show more): a panel, centred, must clear the
## footer's prompts (the bottom 58 px) and the same at the top.
func _fits(row: Control) -> String:
	var panel := row
	while not panel is PanelContainer:
		panel = panel.get_parent() as Control
	var room := float(ProjectSettings.get_setting("display/window/size/viewport_height")) - 2.0 * 58.0
	var need := panel.get_combined_minimum_size().y
	return "" if need <= room else "the panel is %.0f px tall, room for %.0f" % [need, room]


## What the pause card shows for the puck cam on a gamepad (#109): the cap's text, or the "L3 off" label.
func _cam_pad_text(menus: Menus) -> String:
	menus._refresh_cam_pad()
	var out := []
	for c in menus._cam_pad_cell.get_children():
		if c.is_queued_for_deletion():
			continue
		var l: Label = c if c is Label else c.get_child(0)
		out.append(l.text)
	return "|".join(out)


## The arena standing (#51): "tavern" (a TavernView), "elven" (an ElvenView, #203), "castle" (a RinkView that is
## neither), else what it is.
func _arena_kind() -> String:
	var v: Node = game.rink_view
	if v is TavernView:
		return "tavern"
	if v is ElvenView:
		return "elven"
	return "castle" if v is RinkView else str(v)


## The parts of the arena a match needs, as RinkView names them, that are missing ("" when none is).
func _arena_missing() -> String:
	var miss := PackedStringArray()
	for nm in ["Ice", "Boards", "Glass"]:
		if game.rink_view.get_node_or_null(nm) == null:
			miss.append(nm)
	return ", ".join(miss)


## #399, the owner: "Collect play logs from every friend who installs (ask first)": the ask (a build that can send,
## never answered) over the front menu, YES in focus; Esc leaves it unanswered; NO saves off, not asked again; the
## Settings screen's "Share match logs" row shows it and turns it on and off. A dev run (no address)
## never asks. Nothing written (a run with user args), nothing sent.
func _share_checks(menus: Menus) -> void:
	_ok("share: a dev run (no address) never asks", not LogShare.should_ask() and menus.screen == "front")
	LogShare.testing = true
	LogShare.hook_override = "https://example.invalid/hook"
	LogShare.outbox = "user://flow_check_outbox"
	Settings.put("share_asked", false)
	Settings.put("share_logs", false)
	_ok("share: a build that can send asks", LogShare.should_ask())
	menus.ask_share()
	var st: Dictionary = menus.state()
	var words := " ".join(PackedStringArray(Menus._texts(menus._screens["share"])))
	_ok("share: the ask, YES in focus, its words", menus.screen == "share" and st.focus == "share_yes"
			and words.contains(LogShare.ASK_TEXT) and (menus._buttons["share_yes"] as Button).text == "YES"
			and (menus._buttons["share_no"] as Button).text == "NO", "%s; %s" % [st.focus, words])
	menus.back()
	_ok("share: Esc leaves it unanswered (off, asked next launch)", menus.screen == "front" and LogShare.should_ask()
			and not bool(Settings.val("share_logs")))
	menus.ask_share()
	menus.press("share_no")
	_ok("share: NO, off and not asked again", menus.screen == "front" and not LogShare.should_ask()
			and not bool(Settings.val("share_logs")) and Settings.saves == 0)
	menus.press("settings")
	var row: UiOption = menus._setting_rows["share_logs"]
	_ok("share: Settings has a Share match logs row, Off", row.value_text() == "Off"
			and Settings.ORDER.has(["share_logs", "Share match logs"]), row.value_text())
	row.stepped.emit(1)
	_ok("share: the row turns it On", row.value_text() == "On" and bool(Settings.val("share_logs")) and LogShare.on())
	row.stepped.emit(1)
	_ok("share: and Off again", row.value_text() == "Off" and not LogShare.on())
	menus.back()
	Settings.put("share_asked", false)
	LogShare.hook_override = ""
	LogShare.outbox = LogShare.OUTBOX
	LogShare.testing = false
	game.apply_settings()


## The settings screen's Arena row (#51, the owner: "Next, let's make a new arena. this is a rink in the middle of a
## giant tavern with two levels"): the castle by default; a step puts the tavern up behind the menus at once (the
## castle's node out of the tree, one "Rink"); DEFAULTS brings the castle back; stepped back from it, the elven
## galleries (#203: three arenas, the row wraps); once more, the tavern, which stays up for the matches that follow.
## Nothing is written (a run with user args).
func _arena_settings_checks(menus: Menus) -> void:
	menus.press("settings")
	var row: UiOption = menus._setting_rows["arena"]
	_ok("settings: an Arena row, the castle by default", row.value_text() == "Castle" and _arena_kind() == "castle"
			and game.arena == 1, "%s, %s" % [row.value_text(), _arena_kind()])
	var old: Node = game.rink_view
	row.stepped.emit(1)
	_ok("settings: Arena steps to Tavern, and the arena behind the menus is the tavern (#51)", row.value_text() == "Tavern"
			and _arena_kind() == "tavern" and game.arena == 2 and game.get_node_or_null("Rink") == game.rink_view
			and old.get_parent() == null and Settings.saves == 0, "%s, %s" % [row.value_text(), _arena_kind()])
	menus.press("settings_reset")
	var reset := _arena_kind()
	row.stepped.emit(-1)   # (three arenas: back round to the elven galleries, #203)
	var elven := "%s, %s, %s" % [row.value_text(), _arena_kind(), game.arena]
	row.stepped.emit(-1)
	_ok("settings: DEFAULTS puts the castle back up; stepped back, the elven galleries (#203), then the tavern",
			reset == "castle" and elven == "Elven, elven, 3" and row.value_text() == "Tavern" and _arena_kind() == "tavern",
			"after DEFAULTS %s, then %s, then %s" % [reset, elven, _arena_kind()])
	# The Ice row (#185, the owner: "let's add all 3 and have the ice selectable in settings"): Classic by default,
	# each step lays the next look on the arena standing at once (no rebuild); Frozen lake stays for the match below.
	var ice: UiOption = menus._setting_rows["ice"]
	var tav: Node = game.rink_view
	var first := "%s/%s" % [ice.value_text(), game.rink_view.call("ice_now")]
	var seen := []
	for i in 3:
		ice.stepped.emit(1)
		seen.append("%s/%s" % [ice.value_text(), game.rink_view.call("ice_now")])
	_ok("settings: an Ice row, Classic by default; it steps Polished, Worn, Frozen lake, each laid on the ice at once (#185)",
			first == "Classic/classic" and seen == ["Polished/polished", "Worn/worn", "Frozen lake/lake"]
			and game.rink_view == tav and Settings.saves == 0, "%s, then %s" % [first, str(seen)])
	# The Bot difficulty row (#271, Sean: "Add a button to select bot difficulty ... Make steps expert (current accuracy),
	# hard, normal, and easy"): after DEFAULTS above, Normal (#392); it steps Easy, round to Expert, Hard and Normal.
	var dif: UiOption = menus._setting_rows["difficulty"]
	var dif_seen := [dif.value_text()]
	for i in 4:
		dif.stepped.emit(1)
		dif_seen.append(dif.value_text())
	_ok("settings: a Bot difficulty row, Normal after DEFAULTS (#392); it steps Easy, round to Expert, Hard and Normal (#271)",
			dif_seen == ["Normal", "Easy", "Expert", "Hard", "Normal"] and int(Settings.val("difficulty")) == 3
			and Settings.saves == 0 and Settings.val("easy_pass") == true, str(dif_seen))
	Settings.put("difficulty", 1)   # (the checks after this were written for Expert bots and plain passes)
	Settings.put("easy_pass", false)
	# The Rumble row (#394, the owner: "Yes, definitely add rumble and more sounds for in-game clarity"): Full by default,
	# it steps Off, Light and round to Full; stepping it buzzes the pad that stepped it (a pad's sample: Rumble.sample).
	var rum: UiOption = menus._setting_rows["rumble"]
	var rum_seen := [rum.value_text()]
	var sent0: int = game.rumble.sent.size()
	menus.last_dev = "pad0"
	for i in 3:
		rum.stepped.emit(1)
		rum_seen.append(rum.value_text())
	var samples: int = game.rumble.sent.size() - sent0
	menus.last_dev = "kb1"
	_ok("settings: a Rumble row, Full by default; it steps Off, Light, Full, a sample on the pad at each strength (#394)",
			rum_seen == ["Full", "Off", "Light", "Full"] and int(Settings.val("rumble")) == 3 and samples == 2
			and Settings.saves == 0, "%s, %d samples" % [str(rum_seen), samples])
	# The camera's row (#572): Full by default, it steps Off and Light; a kick is none, half, all.
	var ck: UiOption = menus._setting_rows["cam_kick"]
	var ck_seen := []
	for i in 3:
		ck.stepped.emit(1)
		var kc := PlayerCam.new()
		kc.kick(0.5)
		kc.punch(1.0)
		ck_seen.append([ck.value_text(), absf(kc._tip.y), absf(kc._push.y)])
		kc.free()
	_ok("settings: Camera moves on hits: Off none of a kick or a shot's push, Light half, Full all (#572)", ck_seen[0] == ["Off", 0.0, 0.0]
			and ck_seen[1][0] == "Light" and ck_seen[2][0] == "Full" and ck_seen[2][1] > 0.0 and ck_seen[2][2] > 0.0
			and absf(ck_seen[1][1] * 2.0 - ck_seen[2][1]) < 0.0001 and absf(ck_seen[1][2] * 2.0 - ck_seen[2][2]) < 0.0001, str(ck_seen))
	# The Announcer row (#428, the owner: "let's add a few announcers"): Medieval English by default, it steps Elvish,
	# Random each match, Off and round (sound_check plays the packs).
	var ann: UiOption = menus._setting_rows["announcer"]
	var ann_seen := [ann.value_text()]
	for i in 4:
		ann.stepped.emit(1)
		ann_seen.append(ann.value_text())
	_ok("settings: an Announcer row, Medieval English by default; it steps Elvish, Random each match, Off and round (#428)",
			ann_seen == ["Medieval English", "Elvish", "Random each match", "Off", "Medieval English"]
			and int(Settings.val("announcer")) == 1 and Settings.saves == 0, str(ann_seen))
	menus.back()


## #392, the owner on the onboarding defaults ("Normal bots, Easy passing on ... two starter classes"): "Yes, but don't
## limit to 2 classes. Have two classes that are beginner friendly." A fresh Settings (no file: these runs keep none)
## has the bots on Normal and Easy passing on; the Paladin and the Cleric carry the BEGINNER FRIENDLY tag on the join
## screen's panel (one person, and three) and on practice's class card, every other class none. The checks after this
## were written for Expert bots and plain passes, so those are set back for them.
func _onboarding_checks(menus: Menus) -> void:
	Settings.begin()
	_ok("onboarding: a fresh install's bots are Normal and Easy passing is on (#392)", int(Settings.val("difficulty")) == 3
			and Settings.text_of("difficulty") == "Normal" and Settings.val("easy_pass") == true,
			"%s, easy passing %s" % [Settings.text_of("difficulty"), Settings.text_of("easy_pass")])
	var on: Array[String] = []
	var bad: Array[String] = []
	for r in UiText.classes():
		var counts := []
		for n in [1, 3]:
			var q := {"role": r, "dev": "pad0", "tag": "P1", "team": 0, "hand": 1.0, "key": "", "btn": 0, "step": "class"}
			var cell := menus._cell(q, n)
			counts.append(_tags_in(cell))
			if bool(menus._cells.back().beginner) != UiText.beginner(r):
				bad.append("%s's panel says beginner %s" % [r, menus._cells.back().beginner])
			cell.free()
		counts.append(_tags_in(menus._buttons["practice_" + r]))
		if counts.has(1) and counts != [1, 1, 1]:
			bad.append("%s: tags %s" % [r, counts])
		elif counts.max() > 1:
			bad.append("%s: tags %s" % [r, counts])
		if counts == [1, 1, 1]:
			on.append(r)
	menus._cells.clear()
	on.sort()
	_ok("onboarding: the BEGINNER FRIENDLY tag shows on the Paladin and the Cleric only, on the join screen's panel and practice's card (#392)",
			on == ["cleric", "paladin"] and bad.is_empty() and UiText.classes().size() == 12, "%s; %s" % [str(on), str(bad)])
	Settings.put("difficulty", 1)
	Settings.put("easy_pass", false)


## #465: the settings' pages, walked for real with the first gamepad (the D-pad, RB / LB) or the keyboard (S, E / Q): from
## the first row down to BACK on every page, nothing outside its box, the focus never lost, the frame one size, every ORDER
## row reached; the pages wrap; a page's name can be clicked; Practice controls steps and keeps; then the Developer page.
func _settings_page_checks(menus: Menus, pad: bool, open: String, home: String) -> void:
	var who := "%s, from %s" % ["gamepad" if pad else "keyboard", home]
	menus.last_dev = "pad0" if pad else "kb1"
	menus.press(open)
	var step := func(b: JoyButton, k: Key) -> void:
		if pad:
			await _tap_ui(b)
		else:
			_key(k, true)
			_key(k, false)
			game.step_tick(DT)
			await process_frame
	await process_frame
	var bad: Array[String] = []
	var reached := []
	var frames := {}
	var panel: Control = menus._pages[0]
	while not panel is PanelContainer:
		panel = panel.get_parent() as Control
	for i in Settings.PAGES.size():
		await process_frame
		if menus._page != i or menus.state().focus != "set_" + String(Settings.PAGES[i][1][0]):
			bad.append("page %d opens on page %d, %s" % [i, menus._page, menus.state().focus])
		frames[panel.size] = i
		for tab in menus._page_tabs:
			if not panel.get_global_rect().encloses(tab.get_global_rect()) or tab.get_minimum_size().x > tab.size.x:
				bad.append("the name %s sticks out" % tab.text)
		for key in Settings.PAGES[i][1]:
			var row: UiOption = menus._setting_rows[key]
			if menus.state().focus != "set_" + String(key) or not row.is_visible_in_tree():
				bad.append("%s: the focus is on %s" % [key, menus.state().focus])
			reached.append(key)
			var was: Variant = Settings.val(key)   # (the longest value it can show)
			for v in 8:
				bad.append_array(row.overflow())
				if Settings.SPEC[key].def is float or key in ["net_port", "share_logs"]:
					break
				Settings.put(key, Settings.stepped(key, 1))
				row.show_value(Settings.text_of(key), Settings.fraction(key))
				await process_frame
			Settings.put(key, was)
			menus._refresh_settings()
			if row.size.y < 46.0 or not panel.get_global_rect().encloses(row.get_global_rect()):
				bad.append("%s: its row is %s" % [key, row.get_global_rect()])
			await step.call(JOY_BUTTON_DPAD_DOWN, KEY_S)
		if menus.state().focus != "settings_back":
			bad.append("page %d: down from the last row is %s" % [i, menus.state().focus])
		await step.call(JOY_BUTTON_RIGHT_SHOULDER, KEY_E)
	var want := Settings.ORDER.map(func(it: Array) -> String: return it[0])
	reached.sort()
	want.sort()
	var round_to: int = menus._page
	await step.call(JOY_BUTTON_LEFT_SHOULDER, KEY_Q)
	_ok("settings (%s): every row of every page reached and inside its box, one frame size, the pages wrap both ways (#465)" % who,
			bad.is_empty() and reached == want and frames.size() == 1 and round_to == 0 and menus._page == Settings.PAGES.size() - 1,
			"%s; frames %s; then %d, %d; missing %s" % [str(bad), str(frames), round_to, menus._page,
			str(want.filter(func(k: String) -> bool: return not k in reached))])
	menus._page_tabs[1].pressed.emit()
	await process_frame
	var clicked: String = menus.state().focus
	var row: UiOption = menus._setting_rows["practice_keys"]
	row.grab_focus()
	var seen := [row.value_text()]
	for i in 3:
		await step.call(JOY_BUTTON_DPAD_RIGHT, KEY_D)
		seen.append("%s/%s" % [row.value_text(), Settings.val("practice_keys")])
	_ok("settings (%s): a click on CONTROLS opens it; Practice controls steps Fade away, Stay, Off (#465)" % who,
			clicked == "set_cam_sens" and seen == ["Fade away", "Stay/stay", "Off/off", "Fade away/fade"] and Settings.saves == 0
			and Settings._fit("practice_keys", "off") == "off" and Settings._fit("practice_keys", "windowed") == "fade",   # (as read from the file)
			"%s, %s" % [clicked, str(seen)])
	menus.press("settings_dev")
	bad.clear()
	await process_frame
	for it in Settings.DEVELOPER:
		var r: UiOption = menus._setting_rows[it[0]]
		if menus.state().focus != "set_" + String(it[0]):
			bad.append("%s: the focus is on %s" % [it[0], menus.state().focus])
		bad.append_array(r.overflow())
		await step.call(JOY_BUTTON_DPAD_DOWN, KEY_S)
	var end: String = menus.state().focus
	menus.back()
	_ok("settings (%s): the Developer page's rows the same, and back to the page it was opened from (#465)" % who, bad.is_empty()
			and end == "dev_back" and menus.screen == "settings" and menus._page == 1 and menus.state().focus == "set_cam_sens",
			"%s; %s; page %d, %s" % [str(bad), end, menus._page, menus.state().focus])
	menus.back()
	_ok("settings (%s): back where they were opened (#465)" % who, menus.screen == home, menus.screen)
	menus.last_dev = "kb1"


## #465: keyboard players were told "Y" and "the left stick". The words of the tutorial, the classes, the drills, the
## settings, the compendium and the tournament's cards name the device in use: no gamepad word with the keyboard, no key
## with a gamepad, and nothing left unfilled. The hockey stick keeps its word. Then the screens as shown.
func _device_word_checks(menus: Menus) -> void:
	var texts := []
	texts.append_array(Tutorial.ABOUT)
	for two in Tutorial.LINES:
		texts.append_array(two)
	for goals in Tutorial.GOALS:
		for g in goals:
			texts.append(g.text)
	var says := RegEx.create_from_string("_say\\(\"([^\"]+)\"")   # (the hints: in the code)
	var hints := says.search_all(FileAccess.get_file_as_string("res://scripts/sim/tutorial.gd"))
	for h in hints:
		texts.append(h.get_string(1))
	texts.append_array(Settings.DRILL_TEXT + Settings.SHOT_MODE_TEXT + [Settings.DEV_TEXT, Settings.RULES_TEXT])
	for it in Settings.ORDER + Settings.DEVELOPER:
		texts.append(it[1])
	for role in UiText.CLASSES:
		texts.append(UiText.CLASSES[role].line)
	for id in UiText.MENU_TEXT:
		texts.append(UiText.MENU_TEXT[id])
	texts.append_array(UiText.PLAY_TEXT.values())
	for id in Camp.CARDS:
		texts.append(Camp.CARDS[id].brief)
		texts.append(Camp.CARDS[id].line)
	# ("Invert Y" is the axis, "V-sync" no key, "Q, E, Z, C or X" a goalie's keys, "Space bends" the Riftweaver's.)
	var pad_words := RegEx.create_from_string("(?i)\\b(LT|RT|LB|RB|LS|RS|R3|D-pad)\\b|(left|right|the) stick (points|back|aim|centred|pulled)|(left|right) stick|(?-i:\\b[XY]\\b|(?<!gamepad )\\bL3\\b)")
	var keys := RegEx.create_from_string("W A S D|left mouse|right mouse|\\b[VQEHZ]\\b|Shift|Space")
	var bad: Array[String] = []
	var n := 0
	for pad in [false, true]:
		var said := texts.map(func(t: String) -> String: return UiText.by_device(t, pad))
		for role in UiText.classes() + ["goalie"]:
			said.append(str(CompendiumText.page(role, pad)))
		for t in CompendiumText.TOPICS:
			for l in CompendiumText.topic(t[0], pad):
				said.append(l[1])
		for t: String in said:
			n += 1
			var hit := (keys if pad else pad_words).search(t.replace("Invert Y", "").replace("V-sync", "").replace("Q, E, Z, C or X", "").replace("Space bends", ""))
			if hit != null or t.contains("{ability") or t.contains("{shoot") or (t.contains("|") and not t.begins_with("{ \"")):
				bad.append("%s: %s" % ["gamepad" if pad else "keyboard", t])
	_ok("words: no gamepad button or thumbstick said to a keyboard player, no key to a gamepad player, in %d texts (#465)" % n,
			bad.is_empty() and hints.size() >= 9, "%s; %d hints" % [str(bad), hints.size()])
	_ok("words: with a gamepad they read as before (#465)",
			UiText.by_device(Tutorial.LINES[2][0], true) == "Pass goes the way the left stick points."
			and UiText.by_device(Tutorial.LINES[3][0], true) == "Body check where the left stick points."
			and UiText.by_device(Tutorial.ABOUT[1], true) == "Aim with the crosshair; tap, hold or fill LT for snap, wrist and slap."
			and UiText.by_device(Tutorial.LINES[5][1], true) == "Too soon locks you out. Left stick back sends it to your defender."
			and UiText.class_line("ranger", true).begins_with("Y: an arrow") and UiText.class_line("ranger", false).begins_with("V: an arrow"),
			UiText.by_device(Tutorial.LINES[2][0], true))
	# As shown: practice's line turns with the device; a person's own panel on the join screen is their own device's.
	menus.last_dev = "kb1"
	menus.press("practice")
	(menus._buttons["practice_ranger"] as Control).grab_focus()
	var kb := menus._practice_text.text
	await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	await _tap_ui(JOY_BUTTON_DPAD_LEFT)
	var pd := menus._practice_text.text
	menus._hand_row.grab_focus()
	var hand := menus._practice_text.text
	menus.back()
	menus.last_dev = "kb1"
	var cells := []
	for dev in ["kb1", "pad0"]:
		var c := menus._cell({"role": "ranger", "dev": dev, "tag": "P1", "team": 0, "hand": 1.0, "key": "", "btn": 0, "step": "class"}, 1)
		cells.append(" ".join(PackedStringArray(Menus._texts(c))))
		c.free()
	menus._cells.clear()
	_ok("words: practice's line and the join screen's panel as shown: V on the keyboard, Y on the gamepad (#465)",
			kb.begins_with("V: an arrow") and pd.begins_with("Y: an arrow") and hand.ends_with("X switches.")
			and String(cells[0]).contains("V: an arrow") and String(cells[1]).contains("Y: an arrow"), "%s / %s / %s / %s" % [kb, pd, hand, str(cells)])


func _tags_in(c: Node) -> int:
	var n := 1 if c.has_meta("tag") else 0
	for k in c.get_children():
		n += _tags_in(k)
	return n


## The Developer page (#33): DEVELOPER on the settings screen opens it, both panels fit the window; the shooting mode
## switches to Precision, where a real gamepad's right stick turns the camera at "precise_aim" of its speed while LT is
## held (eased in, not a jump) and at full speed otherwise; Classic keeps the full speed with LT held; back, back.
func _developer_checks(menus: Menus) -> void:
	menus.press("settings")
	var rows: Dictionary = menus._setting_rows
	_ok("settings fit the smallest window", _fits(rows["display"]) == "", _fits(rows["display"]))
	menus.press("settings_dev")
	_ok("DEVELOPER opens its page on the shooting mode", menus.screen == "developer"
			and menus.state().focus == "set_shot_mode" and Settings.text_of("shot_mode") == "Classic", menus.state().focus)
	_ok("the Developer page fits the smallest window", _fits(rows["shot_mode"]) == "", _fits(rows["shot_mode"]))
	var c: Controls = game.controls["pad0"]
	var full := _rs_rate(c, 0.0)
	var classic := _rs_rate(c, 1.0)
	_ok("Classic: LT held, the right stick turns as fast", full > 2.0 and is_equal_approx(classic, full),
			"%.2f / %.2f rad/s" % [classic, full])
	(rows["shot_mode"] as UiOption).stepped.emit(1)
	_ok("shooting mode steps to Precision", Settings.text_of("shot_mode") == "Precision" and is_equal_approx(c.precise, 0.4),
			"%s, %.2f" % [Settings.text_of("shot_mode"), c.precise])
	var slow := _rs_rate(c, 1.0)
	var free := _rs_rate(c, 0.0)
	var first := _rs_rate(c, 1.0, 1)
	_ok("Precision: LT held, the right stick turns at 40%", is_equal_approx(slow, full * 0.4) and is_equal_approx(free, full),
			"%.2f with LT, %.2f without" % [slow, free])
	_ok("Precision: the slow-down eases in", first < full * 0.95 and first > slow * 1.05, "%.2f the first frame" % first)
	(rows["precise_aim"] as UiOption).stepped.emit(-1)
	var slower := _rs_rate(c, 1.0)
	_ok("precision aim speed steps down to 35%", is_equal_approx(slower, full * 0.35), "%.2f rad/s" % slower)
	menus.last_dev = "pad0"
	menus._refresh_settings()
	_ok("the page says what Precision does", menus._shot_mode_text.text.begins_with("Hold LT"), menus._shot_mode_text.text)
	menus.last_dev = "kb1"
	menus._refresh_settings()
	Settings.put("shot_mode", 1)
	Settings.put("precise_aim", 0.4)
	game.apply_settings()
	menus.back()
	_ok("back from Developer to settings", menus.screen == "settings")
	menus.back()
	_ok("and back to the front menu, Classic again", menus.screen == "front" and is_equal_approx(c.precise, 1.0))


## Icing and offside (#107, the owner: "add icing and offsides as toggles in developer settings"): two rows on the
## Developer page, both Off; stepped On there, a match plays by them and practice doesn't; a call shows its banner
## (ICING / OFFSIDE, the offending team under it) and blows the whistle; a delayed offside and a tag-up say so. Off again
## after (the matches later in this check play the arcade game).
func _rules_checks(menus: Menus, hud: Hud) -> void:
	menus.press("settings")
	menus.press("settings_dev")
	var rows: Dictionary = menus._setting_rows
	_ok("the Developer page has Icing and Offside rows, both Off (#107)", rows.has("icing") and rows.has("offside")
			and (rows["icing"] as UiOption).value_text() == "Off" and (rows["offside"] as UiOption).value_text() == "Off",
			"%s / %s" % [Settings.text_of("icing"), Settings.text_of("offside")])
	_ok("the Developer page still fits the smallest window with them", _fits(rows["icing"]) == "", _fits(rows["icing"]))
	(rows["icing"] as UiOption).stepped.emit(1)
	(rows["offside"] as UiOption).stepped.emit(1)
	_ok("Icing and Offside step to On", (rows["icing"] as UiOption).value_text() == "On"
			and (rows["offside"] as UiOption).value_text() == "On" and Settings.val("icing") == true
			and Settings.val("offside") == true)
	menus.back()
	menus.back()
	Settings.put("difficulty", 2)   # #271: the bots on Hard (practice keeps Expert, the match below plays at Hard)
	game.start_practice("kb1", "ranger")
	_run(0.5)
	_ok("practice ignores icing and offside, and the bots' level (#271: Expert, the setting Hard)", game.practice
			and not game.m.icing and not game.m.offside and game.m.difficulty == 1 and int(Settings.val("difficulty")) == 2)
	game.pause()
	menus.press("leave")
	game.joined.clear()
	game._start_match()   # (bots only)
	_run(0.5)
	var m: Match = game.m
	_ok("a match plays by them (both On), and at the bots' level set (#271: Hard)", not game.practice and m.icing
			and m.offside and m.difficulty == 2, "difficulty %d" % m.difficulty)
	Settings.put("difficulty", 1)
	# A call, as the sim makes it (Match._call), through Game's events: the banner and the whistle.
	_run(2.5)   # (the puck drops)
	var whistles := int(game.audio.plays.get("whistle", 0))
	m._call("offside", 1, Match.offside_dot(1, 3.0))
	for e in m.events:
		game._on_event(e)
		game.audio.event(e)
	var st := hud.match_state()
	_ok("an offside call: the banner says OFFSIDE and the offending team, the whistle blows", st.banner == "OFFSIDE"
			and st.sub == UiText.faction_name(String(m.factions[1])) and int(game.audio.plays.get("whistle", 0)) == whistles + 1
			and m.phase == Match.Phase.WHISTLE, "%s / %s, whistles %d" % [st.banner, st.sub,
			int(game.audio.plays.get("whistle", 0)) - whistles])
	_run(1.5)
	_ok("then the faceoff at the neutral-zone dot outside that blue line", m.phase != Match.Phase.WHISTLE
			and m.faceoff_pos.is_equal_approx(Match.offside_dot(1, 3.0)), str(m.faceoff_pos))
	_run(2.5)
	m._call("icing", 0, Match.end_dot(0, -3.0))
	for e in m.events:
		game._on_event(e)
	st = hud.match_state()
	_ok("an icing call: the banner says ICING", st.banner == "ICING" and st.sub == UiText.faction_name(String(m.factions[0])),
			"%s / %s" % [st.banner, st.sub])
	game._on_event({"kind": "offside_delayed", "team": 0, "pos": Vector3.ZERO})
	var t1: String = hud.match_state().toast
	game._on_event({"kind": "onside", "team": 0})
	var t2: String = hud.match_state().toast
	_ok("a delayed offside and a tag-up say so", t1 == "DELAYED OFFSIDE" and t2 == "TAGGED UP", "%s, %s" % [t1, t2])
	game.pause()
	menus.press("leave")
	Settings.put("icing", false)
	Settings.put("offside", false)
	game.apply_settings()
	_ok("back to the front menu, both Off again", menus.screen == "front" and not game.rules_wanted()["icing"]
			and not game.rules_wanted()["offside"], menus.screen)


## The Developer page's Character models (#503, Sean: "Make one option in the developer menu that switches out all of the skins at one
## time, instead of one button per character"): one row, Low poly at first (#527); every look a skater can wear has its low-poly model in
## the build, with both sides' uniforms; stepped mid-practice, everyone on the ice is drawn with theirs at once (the sim's looks and
## skins stay), a Druid's penguin and the join screen's stage too, and back again.
func _model_checks(menus: Menus) -> void:
	var short := []
	for f in ["realm", "greenskins"]:
		for role in UiText.classes() + ["medium", "light", "goalie", "penguin"]:
			for skin in Skins.listed("%s_%s" % [f, role]):
				var low := String(skin) + "_lowpoly"
				if not Skins.built(low) or not FileAccess.file_exists(Skins.file(low, ".json")) \
						or SkaterView.uniform_path(low, 0) == "" or SkaterView.uniform_path(low, 1) == "":
					short.append(low)
	_ok("models: every look has its low-poly model, its .json and both sides' uniforms (#503)", short.is_empty(), str(short))
	var row := menus._setting_rows.get("models") as UiOption
	var files := []      # (what a settings file gives: one of before #527, whatever it says; one written since, as picked)
	for f in [["original", false], ["lowpoly", false], ["original", true], ["lowpoly", true]]:
		var cf := ConfigFile.new()
		cf.set_value("developer", "models", f[0])
		if f[1]:
			cf.set_value("developer", Settings.MODELS_MARK, true)
		files.append(Settings._models_of(cf))
	_ok("models: an older settings file gets the low-poly default once, a pick made since is kept (#527)",
			files == ["lowpoly", "lowpoly", "original", "lowpoly"], str(files))
	_ok("models: one row for everybody, Low poly unless changed (#503, #527)", row != null and Settings.SPEC["models"]["def"] == "lowpoly"
			and Settings.text_of("models") == "Low poly" and Settings.DEVELOPER.filter(func(r): return String(r[0]).contains("model")).size() == 1)
	game.start_practice("kb1", "druid")
	_run(0.3)
	var worn: Array = game.m.skaters.map(func(s): return [s.look, s.drawn_skin()])
	var seen := []
	for i in 3:
		var wrong := []
		for id in game.skater_views.size():
			var v: SkaterView = game.skater_views[id]
			var s: Skater = game.m.skaters[id]
			if v.fallback or v.asked != s.drawn_look() or v.look != v.asked + ("" if i == 1 else "_lowpoly") or v._goalie != s.is_goalie():
				wrong.append([v.asked, v.look, v.fallback])
		seen.append(wrong)
		row.stepped.emit(1)
		_run(0.1)
	_ok("models: one step mid-practice draws everyone as the originals, the next everyone low poly again; the sim's looks stay", seen == [[], [], []]
			and worn == game.m.skaters.map(func(s): return [s.look, s.drawn_skin()]), str(seen))
	Settings.put("models", "lowpoly")
	var me: int = game.humans.keys()[0]
	var view: SkaterView = game.skater_views[me]
	var pen := Skater.new()
	pen.role = "druid"
	pen.look = view.base_look
	pen.pos = game.m.skaters[me].pos
	pen.penguin_t = 1.0
	view.sync(pen, 1.0 / 60.0)
	var shifted := view.look
	pen.penguin_t = 0.0
	view.sync(pen, 1.0 / 60.0)
	_ok("models: low poly, the Druid's penguin is the low-poly penguin, and he is himself again after", shifted.ends_with("_penguin_lowpoly")
			and view.look == view.base_look + "_lowpoly", "%s, then %s" % [shifted, view.look])
	_release_models(menus)
	game.pause()
	menus.press("leave")


## A release has no original models (#546): with them not there (Skins.as_release) and a settings file that asks for them, no
## Character models row, every skin still to pick and drawn low poly with its clips and uniform, on the ice, on the join screen's
## stage and as the Druid's penguin; and in the project each model is in its own folder, where the builds' presets look.
func _release_models(menus: Menus) -> void:
	var lost := []
	for f in DirAccess.get_files_at(Skins.DIR):
		if not f.contains(Skins.LOW) and f.get_extension() in ["glb", "json"]:
			lost.append(f)
	for f in DirAccess.get_files_at(Skins.ORIGINAL_DIR):
		if f.contains(Skins.LOW) or f.ends_with(".glb") and not Skins.built(f.get_basename() + Skins.LOW):
			lost.append(f)
	_ok("models: the originals in their own folder, each with a low-poly one in the game's (#546)", lost.is_empty() and Skins.has_originals(), str(lost))
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var without := range(2).filter(func(i): return "assets/skaters_original/*" in String(presets.get_value("preset.%d" % i, "exclude_filter", "")).split(","))
	_ok("models: both builds leave the originals out", without == [0, 1] and not presets.has_section("preset.2"), str(without))
	var picks := [Skins.of("greenskins_rogue"), Skins.default_of("greenskins_rogue")]
	Settings.put("models", "original")
	var here := Settings.model_of("realm_heavy")
	Skins.as_release(true)
	var bad := []
	for f in ["realm", "greenskins"]:
		for role in UiText.all_classes() + ["goalie", "penguin"]:
			for skin in Skins.of("%s_%s" % [f, role]):
				var v := SkaterView.new()
				root.add_child(v)
				v.setup(skin, 0, Color.WHITE)
				if v.look != skin + Skins.LOW or v.fallback or v._player == null or not Skins.exists(skin) \
						or SkaterView.uniform_path(v.look, 0) == "" or SkaterView.uniform_path(v.look, 1) == "":
					bad.append([skin, v.look])
				v.free()
	_ok("models: in a release a file that says Original still draws every look and skin low poly", here == "realm_heavy" and bad.is_empty(), str(bad))
	_ok("models: in a release the Goblin Rogue has both skins, the lass first", picks[0].size() == 2
			and [Skins.of("greenskins_rogue"), Skins.default_of("greenskins_rogue")] == picks, str(Skins.of("greenskins_rogue")))
	var theirs := Menus.new()
	theirs.game = game
	root.add_child(theirs)
	theirs.show_screen("developer")
	var last := theirs._setting_rows["dev_overlays"] as UiOption
	_ok("models: in a release no Character models row, and up from BACK is the row above it", not theirs._setting_rows.has("models")
			and menus._setting_rows.has("models") and theirs._buttons["dev_back"].get_node(theirs._buttons["dev_back"].focus_neighbor_top) == last)
	theirs.free()
	Skins.as_release(false)
	_ok("models: and in the project the pick holds", Settings.model_of("realm_heavy") == "realm_heavy" and Settings.val("models") == "original")
	Settings.put("models", "lowpoly")


## Settings' Developer overlays (#169, the owner: "make a developer mode toggle that turns on indicators for passing
## direction (an arrow coming from the players skates), a shooting arc, and a small console showing logs relevant to the
## players experience"): a row on the Developer page, Off; Off, practice has none of them; stepped On, practice's
## Shooting drill shows the pass arrow while carrying, longer while Space is held, a pass line in the console when let
## go; Q held draws the shot's arc, let go a shot line; split screen: each camera sees only its own person's overlay;
## turned Off mid-match (the pause menu's settings) they're gone at once.
func _dev_overlay_checks(menus: Menus) -> void:
	_model_checks(menus)
	menus.press("settings")
	menus.press("settings_dev")
	var rows: Dictionary = menus._setting_rows
	_ok("dev overlays: a Developer overlays row, Off (#169)", rows.has("dev_overlays")
			and (rows["dev_overlays"] as UiOption).value_text() == "Off", Settings.text_of("dev_overlays"))
	_ok("dev overlays: the Developer page still fits the smallest window", _fits(rows["dev_overlays"]) == "",
			_fits(rows["dev_overlays"]))
	menus.back()
	menus.back()
	Settings.put("drill", 2)
	game.start_practice("kb1", "ranger")
	_run(0.5)
	_ok("dev overlays: Off, practice has none (no arrow, no arc, no console)", game.dev.is_empty()
			and game.find_children("DevOverlay*", "", true, false).is_empty(), str(game.dev.keys()))
	game.pause()
	menus.press("leave")
	menus.press("settings")
	menus.press("settings_dev")
	(menus._setting_rows["dev_overlays"] as UiOption).stepped.emit(1)
	_ok("dev overlays: the row steps On", Settings.val("dev_overlays") == true
			and (menus._setting_rows["dev_overlays"] as UiOption).value_text() == "On")
	menus.back()
	menus.back()
	game.start_practice("kb1", "ranger")
	_run(0.5)
	var me: int = game.humans.keys()[0]
	var s: Skater = game.m.skaters[me]
	var d: Dictionary = game.dev.get(me, {})
	var ov: DevOverlay = d.get("overlay")
	var con: DevConsole = d.get("console")
	_ok("dev overlays: On, practice has the person's arrow and console", ov != null and con != null
			and con.is_visible_in_tree() and s.has_puck and ov.arrow.visible
			and is_equal_approx(ov.arrow_len, DevOverlay.ARROW_REST) and not ov.arc.visible,
			"puck %s, arrow %.1f m" % [s.has_puck, ov.arrow_len if ov != null else -1.0])
	if ov == null:
		return
	_key(KEY_SPACE, true)
	_run(0.5)
	var held := ov.arrow_len
	var way := ov.arrow_way
	_key(KEY_SPACE, false)
	_run(0.1)
	var lines := con.texts()
	_ok("dev overlays: Space held grows the arrow; let go, the console has the pass", held > DevOverlay.ARROW_REST + 2.0
			and not lines.is_empty() and lines[-1].begins_with("Pass "), "%.1f m, %s" % [held, str(lines)])
	_run(1.8)   # (back on the spot with the puck)
	_key(KEY_Q, true)
	_run(0.3)
	var pts := ov.arc_points.size()
	var on := ov.arc.visible
	var ends := ov.arc_end
	_key(KEY_Q, false)
	_run(0.1)
	lines = con.texts()
	_ok("dev overlays: Q held draws the shot's arc (%d dots, ends %s); let go, the console has the shot" % [pts, ends],
			on and pts > 3 and not ov.arc.visible and lines[-1].begins_with("Shot "), str(lines))
	_ok("dev overlays: only the person's own camera sees them", (game.split.cams[me] as Camera3D).cull_mask
			& DevOverlay.layer_of(me) != 0 and game.cam.cull_mask & DevOverlay.layer_of(me) == 0
			and ov.arrow.layers == DevOverlay.layer_of(me))
	game.pause()
	menus.press("settings_p")
	(menus._setting_rows["dev_overlays"] as UiOption).stepped.emit(1)
	_ok("dev overlays: turned Off from the pause menu, gone at once", Settings.val("dev_overlays") == false
			and game.dev.is_empty() and (not is_instance_valid(ov) or ov.is_queued_for_deletion()))
	menus.back()
	game.resume()
	game.pause()
	menus.press("leave")
	# Split screen, On: each cell its own.
	Settings.put("dev_overlays", true)
	game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1"},
			{"device": "pad0", "team": 1, "role": "rogue", "tag": "P2"}]
	game._start_match()
	_run(0.3)
	var ids: Array = game.dev.keys()
	var own := ids.size() == 2
	for id in ids:
		var c: Camera3D = game.split.cams[id]
		for other in ids:
			var sees: bool = c.cull_mask & DevOverlay.layer_of(other) != 0
			own = own and sees == (other == id)
		own = own and (game.dev[id].console as DevConsole).get_parent() == game.split.hairs[id]
	_ok("dev overlays: split screen, each cell sees its own arrow and arc and has its own console", own, str(ids))
	game.pause()
	menus.press("leave")
	Settings.put("dev_overlays", false)
	Settings.put("drill", 1)
	game.joined.clear()


## Easy passing (#212, the owner: "make a developer toggle for "Easy passing" where it aims a the teammate nearest your
## LS input, adjusting for their trajectory"): a row on the Developer page, Off; stepped On it is saved and the person's
## intent carries it into practice (Match.easy_aim reads it there); turned Off from the pause menu's settings, the next
## tick's intent is plain again.
func _easy_pass_checks(menus: Menus) -> void:
	menus.press("settings")
	menus.press("settings_dev")
	var rows: Dictionary = menus._setting_rows
	_ok("easy passing: a Developer row, Off (as _onboarding_checks set it, #212)", rows.has("easy_pass")
			and (rows["easy_pass"] as UiOption).value_text() == "Off" and Settings.val("easy_pass") == false,
			Settings.text_of("easy_pass"))
	_ok("easy passing: the Developer page still fits the smallest window", _fits(rows["dev_overlays"]) == ""
			and _fits(rows["easy_pass"]) == "", _fits(rows["dev_overlays"]) + _fits(rows["easy_pass"]))
	(rows["easy_pass"] as UiOption).stepped.emit(1)
	_ok("easy passing: the row steps On", Settings.val("easy_pass") == true
			and (rows["easy_pass"] as UiOption).value_text() == "On")
	menus.back()
	menus.back()
	game.start_practice("kb1", "ranger")
	_run(0.3)
	var me: int = game.humans.keys()[0]
	var it: Intent = game._intents.get(me)
	_ok("easy passing: On, the person's intent carries it in practice", it != null and it.easy_pass)
	game.pause()
	menus.press("settings_p")
	(menus._setting_rows["easy_pass"] as UiOption).stepped.emit(-1)
	menus.back()
	game.resume()
	_run(0.1)
	it = game._intents.get(me)
	_ok("easy passing: turned Off from the pause menu, the next intents are plain", Settings.val("easy_pass") == false
			and it != null and not it.easy_pass)
	game.pause()
	menus.press("leave")


func _ability_checks(menus: Menus, hud: Hud) -> void:
	var f0: Array = game.factions.duplicate()
	game.factions = ["realm", "greenskins"]
	# The Realm's Barbarian in practice on a gamepad: the strip has his ability; Y for real swings.
	game.start_practice("pad0", "heavy")
	_run(3.0)     # (past the faceoff: abilities are for play)
	var me: Skater = game.m.skaters[game.humans.keys()[0]]
	_ability_ready(me)
	var words: Array = hud.match_state().strip_words
	_ok("practice as the barbarian: the strip says Pass and Bat swing, no Dash (#62, #63, #86)", me.look == "realm_heavy"
			and "Pass (hold) / Block" in words and not "Dash" in words and "Bat swing" in words, "%s: %s" % [me.look, ", ".join(words)])
	var offs := 0
	for n in hud._side_grids[1].find_children("*", "Label", true, false):
		if (n as Label).text == UiText.cam_off() and not n.is_queued_for_deletion():
			offs += 1
	_ok("practice on a gamepad: the puck cam's row says \"%s\" (#109: Puck cam on L3 off)" % UiText.cam_off(), offs == 1,
			"%d" % offs)
	var pc: PlayerCam = game.split.cams[me.id]
	var n0 := int(game.event_counts.get("swing", 0))
	_tap_pad(JOY_BUTTON_Y)
	_ok("practice as the barbarian: Y on a gamepad swings the bat (#63)", me.state == Skater.State.SWING
			and int(game.event_counts.get("swing", 0)) == n0 + 1 and not pc.puck_cam,
			"state %s, swing events %d, puck cam %s" % [Skater.State.keys()[me.state], int(game.event_counts.get("swing", 0)) - n0, pc.puck_cam])
	_run(1.2)
	_tap_pad(JOY_BUTTON_Y)
	_ok("the swing's cooldown: Y again a second later does nothing", me.state != Skater.State.SWING and me.ability_cd > 0.0,
			"state %s, %.1f s to go" % [Skater.State.keys()[me.state], me.ability_cd])
	_cooldown_icon_checks(me)
	game.pause()
	menus.press("leave")
	# On the keyboard: V.
	game.start_practice("kb1", "heavy")
	_run(3.0)     # (past the faceoff: abilities are for play)
	me = game.m.skaters[game.humans.keys()[0]]
	_ability_ready(me)
	n0 = int(game.event_counts.get("swing", 0))
	_tap_key(KEY_V)
	_ok("practice as the barbarian: V on the keyboard swings the bat", me.state == Skater.State.SWING
			and int(game.event_counts.get("swing", 0)) == n0 + 1, "state %s" % Skater.State.keys()[me.state])
	game.pause()
	menus.press("leave")
	# The Ranger (#115): picked in practice (and its Checking drill), V draws and looses an arrow; the strip names it.
	for drill in [1, 3]:
		Settings.put("drill", drill)
		game.start_practice("kb1", "ranger")
		_run(3.0)
		me = game.m.skaters[game.humans.keys()[0]]
		_ability_ready(me)
		var na := int(game.event_counts.get("arrow", 0))
		_tap_key(KEY_V)
		var drew := me.state == Skater.State.BOW
		_run(0.6)
		words = hud.match_state().strip_words
		_ok("practice (%s) as the Ranger (%s): V draws (BOW) and looses an arrow, \"Bow shot\" on the strip" % [
				Settings.text_of("drill"), me.look], me.role == "ranger" and drew
				and int(game.event_counts.get("arrow", 0)) == na + 1 and "Bow shot" in words,
				"drew %s, arrows %d, %s" % [drew, int(game.event_counts.get("arrow", 0)) - na, ", ".join(words)])
		game.pause()
		menus.press("leave")
	Settings.put("drill", 1)
	# The Paladin (#123): picked in practice (Free skate and the Checking drill), V winds up and smites, the strike
	# reaching the dummies put round him in the drill; "Smite" on the strip; the HUD's ability bar fills meanwhile.
	for drill in [1, 3]:
		Settings.put("drill", drill)
		game.start_practice("kb1", "paladin")
		_run(3.0)
		me = game.m.skaters[game.humans.keys()[0]]
		_ability_ready(me)
		var near_n := 0
		if game.dummies != null:
			for o in game.m.team_skaters(1 - me.team):
				o.pos = me.pos + Vector3(1.3 + 0.5 * near_n, 0.0, 0.0).rotated(Vector3.UP, 0.5 + near_n * 2.1)
				o.vel = Vector3.ZERO
				near_n += 1
		var ns := int(game.event_counts.get("smite_strike", 0))
		var nh := int(game.event_counts.get("smite_hit", 0))
		_tap_key(KEY_V)
		var wound := me.state == Skater.State.SMITE
		_run(0.6)
		var cl: Array[Dictionary] = game.split.cells()
		var hair: CrossHair = cl[0]["hair"] if cl.size() > 0 else null
		var bar := hair != null and float(hair.debug_state().get("ability", -1.0)) >= 0.0
		words = hud.match_state().strip_words
		var hits := int(game.event_counts.get("smite_hit", 0)) - nh
		_ok("practice (%s) as the Paladin (%s): V winds up (SMITE) and strikes, reaching %d; \"Smite\" on the strip; the ability bar shows"
				% [Settings.text_of("drill"), me.look, hits], me.role == "paladin" and wound
				and int(game.event_counts.get("smite_strike", 0)) == ns + 1 and hits == near_n and "Smite" in words and bar,
				"wound %s, strikes %d, hits %d of %d, bar %s, %s" % [wound, int(game.event_counts.get("smite_strike", 0)) - ns,
				hits, near_n, bar, ", ".join(words)])
		game.pause()
		menus.press("leave")
	Settings.put("drill", 1)
	# The Sorcerer (#126, #159): picked in practice (Free skate and the Checking drill, its dummies sent down the ice), a
	# loose puck 2.7 m behind her (in her freeze range, out of her pull's): V raises the staff (CAST) and the puck
	# freezes, "Freeze" on the strip, the ability bar showing; it stays put till it thaws; then a loose puck set inside
	# her reach slides to her stick (her magic attraction) and she has it.
	for drill in [1, 3]:
		Settings.put("drill", drill)
		game.start_practice("kb1", "sorcerer")
		_run(3.0)
		me = game.m.skaters[game.humans.keys()[0]]
		for o in game.m.team_skaters(1 - me.team):
			if not o.is_goalie():
				o.pos = Vector3(-6.0 + 12.0 * float(o.id % 2), 0.0, -signf(me.pos.z + 0.01) * 18.0)
				o.vel = Vector3.ZERO
		_ability_ready(me)
		if me.has_puck:
			me.has_puck = false
			game.m.puck.holder = -1
		me.vel = Vector3.ZERO
		game.m.puck.pos = me.pos - me.forward() * 2.7
		game.m.puck.pos.y = Rink.PUCK_H * 0.5
		game.m.puck.vel = Vector3.ZERO
		var put: Vector3 = game.m.puck.pos
		var nw := int(game.event_counts.get("freeze", 0))
		_tap_key(KEY_V)
		var cast := me.state == Skater.State.CAST
		_run(0.6)
		var cl2: Array[Dictionary] = game.split.cells()
		var hair2: CrossHair = cl2[0]["hair"] if cl2.size() > 0 else null
		var bar2 := hair2 != null and float(hair2.debug_state().get("ability", -1.0)) >= 0.0
		words = hud.match_state().strip_words
		var walled: bool = int(game.event_counts.get("freeze", 0)) == nw + 1 and game.m.puck.frozen > 0.0 \
				and game.m.puck.loose() and game.m.puck.pos.distance_to(put) < 0.01
		_run(Match.FREEZE_TIME)
		walled = walled and game.m.puck.frozen <= 0.0
		me.has_puck = false   # after the thaw her pull may have drawn the frozen puck to her (#159)
		game.m.puck.holder = -1
		me.no_pick = 0.0
		me.vel = Vector3.ZERO
		game.m.puck.pos = me.blade() + me.forward() * 2.2
		game.m.puck.pos.y = Rink.PUCK_H * 0.5
		game.m.puck.vel = Vector3.ZERO
		var na2 := int(game.event_counts.get("attract", 0))
		_run(1.0)
		var drawn := int(game.event_counts.get("attract", 0)) == na2 + 1 and me.has_puck
		_ok("practice (%s) as the Sorcerer (%s): V casts (CAST), the puck 2.7 m off freezes and thaws, \"Freeze\" on the strip, the bar shows; a loose puck 2.2 m off slides to her stick"
				% [Settings.text_of("drill"), me.look], me.role == "sorcerer" and cast and walled and "Freeze" in words
				and bar2 and drawn, "cast %s, freeze %s, bar %s, drawn %s, %s" % [cast, walled, bar2, drawn, ", ".join(words)])
		game.pause()
		menus.press("leave")
	Settings.put("drill", 1)
	# The Druid (#141, #156): picked in practice (Free skate and the Checking drill). V with the puck (as practice
	# starts): his penguin (ticket 164), no roots cast. Without it, V always casts (#156), even
	# looking up over everyone: ROOTS, a line of roots bursts the way he aims and the cooldown runs; in the drill the
	# centre dummy put where the crosshair meets the ice ahead is held in place on its feet and the ability bar fills;
	# "Roots" on the strip.
	for drill in [1, 3]:
		Settings.put("drill", drill)
		game.start_practice("kb1", "druid")
		_run(3.0)
		me = game.m.skaters[game.humans.keys()[0]]
		me.ability_cd = 0.0
		if not me.has_puck:
			game.m.give_puck(me)
		var nn := int(game.event_counts.get("penguin", 0))
		_tap_key(KEY_V)
		var puck_no := me.state != Skater.State.ROOTS and me.penguin_t > 0.0 and int(game.event_counts.get("penguin", 0)) == nn + 1
		_run(0.1)
		var dial := [game.split.hairs[me.id].icons.ab_whole]   # #281: the dial runs over the wait of the one used
		me.ability_cd = 0.0      # (the penguin spent the shared cooldown: ready again for the roots)
		me.penguin_t = 0.0
		_ability_ready(me)
		me.no_pick = 3.0
		var pcd: PlayerCam = game.split.cams[me.id]
		var target: Skater = null
		if game.dummies != null:
			target = game.dummies.dummy(game.m, DummyDrill.Kind.CENTRE)
			pcd.set_look(pcd.yaw, (PlayerCam.PITCH_MIN + PlayerCam.PITCH_MAX) * 0.5)
			_run(0.2)
			var from := pcd.aim_from()
			var dir := pcd.aim_dir()
			var tt := (0.0 - from.y) / dir.y if dir.y < -0.02 else 12.0
			var at := from + dir * tt
			var way := Vector3(at.x - me.pos.x, 0.0, at.z - me.pos.z).normalized()
			target.pos = me.pos + way * 6.0
			target.pos.y = 0.0
			target.vel = Vector3.ZERO
			target.state = Skater.State.SKATE
		else:
			pcd.set_look(pcd.yaw, PlayerCam.PITCH_MAX)    # looking up over everyone: it still casts
			_run(0.2)
		var nr := int(game.event_counts.get("roots", 0))
		_tap_key(KEY_V)
		var cast := me.state == Skater.State.ROOTS and me.ability_cd > Match.ROOTS_COOLDOWN - 1.0
		_run(0.3)
		var cl2: Array[Dictionary] = game.split.cells()
		var hair2: CrossHair = cl2[0]["hair"] if cl2.size() > 0 else null
		var bar2 := hair2 != null and float(hair2.debug_state().get("ability", -1.0)) >= 0.0
		words = hud.match_state().strip_words
		var burst := int(game.event_counts.get("roots", 0)) == nr + 1 and me.roots_t >= 0.0
		dial.append(game.split.hairs[me.id].icons.ab_whole)
		var held := target == null or (target.rooted > 0.0 and target.state == Skater.State.SKATE and target.vel.length() < 1.0)
		_ok("practice (%s) as the Druid (%s): V with the puck: the penguin, no roots; V without it: ROOTS, the line bursts, the bar shows%s; \"Roots\" on the strip"
				% [Settings.text_of("drill"), me.look, "; the centre dummy on the line is held on its feet" if target != null else ""],
				me.role == "druid" and puck_no and cast and burst and bar2 and held and "Roots" in words,
				"penguin %s, cast %s, burst %s, bar %s, held %s, %s" % [puck_no, cast, burst, bar2, held, ", ".join(words)])
		_ok("#281: the cooldown icon runs over the penguin's %.0f s, then the roots' %.1f s" % [Match.PENGUIN_COOLDOWN, Match.ROOTS_COOLDOWN],
				dial == [Match.PENGUIN_COOLDOWN, Match.ROOTS_COOLDOWN], str(dial))
		game.pause()
		menus.press("leave")
	Settings.put("drill", 1)
	# #175: the Cleric in practice's Free skate (alone: no teammate to shield). V without the puck: NO TEAMMATE, no
	# cast, no cooldown; "Holy shield" on the strip. V with the puck arms a guided shot (#198), Q shoots it.
	game.start_practice("kb1", "cleric")
	_run(3.0)
	me = game.m.skaters[game.humans.keys()[0]]
	_ability_ready(me)
	_run(0.2)
	var ns := int(game.event_counts.get("shield_none", 0))
	_tap_key(KEY_V)
	var no_shield := me.state != Skater.State.BLESS and me.ability_cd == 0.0 \
			and int(game.event_counts.get("shield_none", 0)) == ns + 1
	game.m.give_puck(me)
	game.m.puck.pos = game.m.blade_spot(me)
	_run(0.2)
	var ng := int(game.event_counts.get("guided", 0))
	_tap_key(KEY_V)
	_run(0.1)
	# #198: V arms her next shot (she keeps the puck); Q held and let go shoots it, guided
	var armed: bool = me.guide_armed and me.has_puck and me.ability_cd > 0.0 and int(game.event_counts.get("guided", 0)) == ng
	_key(KEY_Q, true)
	_run(0.4)
	_key(KEY_Q, false)
	_run(0.1)
	var guided: bool = armed and int(game.event_counts.get("guided", 0)) == ng + 1 and not me.has_puck and not me.guide_armed
	words = hud.match_state().strip_words
	_ok("practice (%s) as the Cleric (%s): V alone: no shield, no cooldown; V with the puck, then Q: a guided shot; \"Holy shield\" on the strip"
			% [Settings.text_of("drill"), me.look], me.role == "cleric" and no_shield and guided and "Holy shield" in words,
			"no shield %s, guided %s (cooldown %.1f, %s), %s" % [no_shield, guided, me.ability_cd,
			Skater.State.keys()[me.state], ", ".join(words)])
	game.pause()
	menus.press("leave")
	Settings.put("drill", 1)
	# #131: a person burst (by the sim straight, as a body check or an arrow would) is back BURST_TIME later on the
	# end-zone dot of its own zone on the side where it fell, and its camera goes behind it there, facing up the ice.
	game.start_practice("kb1", "rogue")
	_run(3.0)
	me = game.m.skaters[game.humans.keys()[0]]
	var pcb: PlayerCam = game.split.cams[me.id]
	me.pos = Vector3(-4.0, 0.0, 6.0)
	me.vel = Vector3.ZERO
	pcb.set_look(pcb.yaw + 1.2, pcb.pitch)
	_run(0.3)
	game.m._explode(me, me, Vector3(1.0, 0.0, 0.0))
	_run(Match.BURST_TIME + 0.2)
	var dotb := Vector3(-Rink.END_DOT.x, 0.0, -Rink.attack_sign(me.team) * Rink.END_DOT.y)
	var yaw_off := absf(angle_difference(pcb.yaw, PlayerCam.yaw_for_team(me.team)))
	_ok("a burst (#131): the person is back on its own end-zone dot %s, the camera behind it facing up the ice" % str(dotb),
			me.state == Skater.State.SKATE and Vector2(me.pos.x - dotb.x, me.pos.z - dotb.z).length() < 1.0
			and yaw_off < 0.05 and Vector2(pcb.pivot.x - me.pos.x, pcb.pivot.z - me.pos.z).length() < 1.0,
			"at %s, state %s, camera %.2f rad off up-ice, pivot %s" % [str(me.pos), Skater.State.keys()[me.state], yaw_off,
			str(pcb.pivot)])
	game.pause()
	menus.press("leave")
	# A skater with no ability (since #254 only the hidden classes, the Sniper here): V and Y do nothing.
	game.start_practice("kb1", "medium")
	_run(3.0)     # (past the faceoff: abilities are for play)
	me = game.m.skaters[game.humans.keys()[0]]
	_ability_ready(me)
	var was := me.state
	n0 = int(game.event_counts.get("swing", 0))
	_tap_key(KEY_V)
	words = hud.match_state().strip_words
	_ok("practice as the %s: V does nothing, and no ability on the strip" % me.look, me.ability() == "" and me.state == was
			and int(game.event_counts.get("swing", 0)) == n0 and not "Bat swing" in words and not UiText.ABILITY_ROW in words,
			"state %s, %s" % [Skater.State.keys()[me.state], ", ".join(words)])
	var dicons: CooldownIcons = (game.split.hairs[me.id] as CrossHair).icons
	_ok("#165: a skater without an ability (%s) has the body check's icon only, \"E\" under it" % me.look,
			dicons.is_visible_in_tree() and dicons.plates()[0] == null and dicons.debug_state().chk_key == "E"
			and dicons.debug_state().ab_text == "", str(dicons.debug_state()))
	game.pause()
	menus.press("leave")
	# #254: the orc warlord is the Barbarian on the Greenskins: V is the bat swing.
	game.factions = ["greenskins", "realm"]
	game.start_practice("kb1", "heavy")
	_run(3.0)
	me = game.m.skaters[game.humans.keys()[0]]
	_ability_ready(me)
	n0 = int(game.event_counts.get("swing", 0))
	_tap_key(KEY_V)
	words = hud.match_state().strip_words
	_ok("practice as the orc warlord: V is the bat swing (#254)", me.look == "greenskins_heavy"
			and int(game.event_counts.get("swing", 0)) == n0 + 1 and "Bat swing" in words, ", ".join(words))
	game.pause()
	menus.press("leave")
	game.factions = f0


## #165, Sean: "a small icon for using a power with a more visible cooldown timer. I also want a cooldown timer for
## hitting." The barbarian in practice on a gamepad, a second after his swing: the bat's icon counts down (seconds in
## the middle, "Y" under it) and lights up with a flash when the swing is ready again; LB's body check starts the fist's
## second (1.0 s, "LB" under it), which lights up the same way; with the puck the icon is his blast's (what Y would do
## then). A skater with no ability has the fist only.
func _cooldown_icon_checks(me: Skater) -> void:
	var hair: CrossHair = game.split.hairs.get(me.id)
	var icons: CooldownIcons = hair.icons if hair != null else null
	if icons == null:
		_ok("#165: the cooldown icons are on the person's crosshair", false, "no overlay")
		return
	game.step_frame(DT)
	var st := icons.debug_state()
	_ok("#165: the cooldown icons show for the barbarian, the bat counting down after Y (%s s), \"Y\" and \"LB\" under them"
			% st.ab_text, st.visible and st.ability == "swing" and st.ab_text != "" and float(st.ab_left) > 0.0
			and is_equal_approx(float(st.ab_whole), Match.SWING_COOLDOWN) and st.ab_key == "Y" and st.chk_key == "LB"
			and st.chk_text == "", str(st))
	_run(me.ability_cd + 0.05)
	st = icons.debug_state()
	_ok("#165: the bat's icon lights up (a flash) when the swing is ready again", me.ability_cd <= 0.0 and st.ab_text == ""
			and float(st.ab_flash) > 0.0, str(st))
	_ability_ready(me)
	_tap_pad(JOY_BUTTON_LEFT_SHOULDER)
	var hit := me.state == Skater.State.CHECK
	game.step_frame(DT)
	st = icons.debug_state()
	_ok("#165: LB's body check starts the fist's cooldown (%s s left)" % st.chk_text, hit and st.chk_text != ""
			and float(st.chk_left) > 0.0 and is_equal_approx(float(st.chk_whole), Match.CHECK_COOLDOWN),
			"state %s, %s" % [Skater.State.keys()[me.state], str(st)])
	_run(Match.CHECK_COOLDOWN + 0.1)
	st = icons.debug_state()
	_ok("#165: the fist lights up when the body check is ready again", me.cooldown <= 0.0 and st.chk_text == ""
			and float(st.chk_flash) > 0.0, str(st))
	# What Y would do now: with the puck the barbarian's Y is his blast (Skater.PUCK_ABILITIES), and the icon says so.
	game.m.give_puck(me)
	game.step_frame(DT)
	var with_puck := icons.debug_state()
	_ability_ready(me)
	game.step_frame(DT)
	st = icons.debug_state()
	_ok("#165: with the puck the icon shows Y's with-the-puck ability (the blast), without it the swing again",
			with_puck.shown == "blast" and with_puck.holding and st.shown == "swing" and not st.holding,
			"with %s, without %s" % [with_puck.shown, st.shown])


## Practice's skater ready for the class ability: the puck off his stick (the swing needs it free) and far away.
func _ability_ready(s: Skater) -> void:
	var m: Match = game.m
	if s.has_puck:
		s.has_puck = false
		m.puck.holder = -1
	m.puck.pos = s.pos + Vector3(8.0, 0.0, 8.0)
	m.puck.vel = Vector3.ZERO
	s.vel = Vector3.ZERO
	game.step_tick(DT)


## #86, the owner: "get rid of the dash and switch it with pass. pass is based on LS input. LT is now only to shoot and
## takes no input from LS." The Developer page has no Directional passing row any more. In practice (Free skate) with
## the puck and the crosshair on the ice ahead: the left stick held right for real (D, and the gamepad's stick) with
## A / Space held and let go: the puck slides off to the skater's right, a pass. The same with LT / Q instead: a shot
## exactly at the crosshair, the stick ignored. #67: the stick let go 3 ticks before A, as a pad does: still its way.
func _pass_checks(menus: Menus) -> void:
	menus.press("settings")
	menus.press("settings_dev")
	var rows: Dictionary = menus._setting_rows
	var dev_keys := []
	for it in Settings.DEVELOPER:
		dev_keys.append(String(it[0]))
	_ok("Developer page: no Directional passing row any more (#86)", not rows.has("dir_pass")
			and not Settings.SPEC.has("dir_pass") and dev_keys == ["shot_mode", "precise_aim", "icing", "offside", "easy_pass", "dev_overlays", "models"], str(dev_keys))
	menus.back()
	menus.back()
	menus.press("practice")
	menus.press("practice_ranger")
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	_run(2.5)   # the puck drops
	m.give_puck(s)
	var pc: PlayerCam = game.split.cams[me]
	# The crosshair on the ice a few metres ahead (the first pitch, looking down, that puts it there).
	var on := ""
	for k in 120:
		pc.set_look(pc.yaw, PlayerCam.PITCH_MIN + (PlayerCam.PITCH_MAX - PlayerCam.PITCH_MIN) * float(k) / 119.0)
		var hit := Aim.resolve(m, s, pc.aim_from(), pc.aim_dir())
		if String(hit["kind"]) == "ice" and (hit["point"] as Vector3).distance_to(s.pos) > 4.0:
			on = "the ice %.1f m ahead" % (hit["point"] as Vector3).distance_to(s.pos)
			break
	# Hold the stick right and A (both devices: whichever the practice player is on), one tick at a time (no frames:
	# the camera stays where it was aimed), then let go of A with the stick still held.
	_key(KEY_D, true)
	_pad_axis(JOY_AXIS_LEFT_X, 1.0)
	_key(KEY_SPACE, true)
	_pad_btn(JOY_BUTTON_A, true)
	for i in 24:
		game.step_tick(DT)
	var right: Vector3 = s.right()   # #70: the stick right sends it to the skater's right, as the puck leaves
	var held := s.has_puck
	var meter := s.pass_charge
	_key(KEY_SPACE, false)
	_pad_btn(JOY_BUTTON_A, false)
	game.step_tick(DT)
	var passed := false
	for e in m.events:
		if e.kind == "pass" and e.who == me and e.get("stick", false):
			passed = true
	var v := Vector3(m.puck.vel.x, 0.0, m.puck.vel.z)
	var along := v.normalized().dot(right)
	_ok("the pass (#86): the stick held right, A / Space held and let go: the puck slides to the skater's right",
			on != "" and held and meter > 0.5 and passed and m.puck.holder < 0 and along > 0.999
			and v.length() > Match.PASS_MIN and absf(m.puck.vel.y) < 0.05,
			"crosshair on %s (%s); along the stick %.4f, %.1f m/s, meter %.2f (%s)" % [on if on != "" else "nothing found",
			game.humans[me], along, v.length(), meter, "a pass" if passed else "no pass"])
	# LT / Q with the stick held right: a shot exactly at the crosshair's spot.
	_run(0.5)
	m.give_puck(s)
	for i in 3:
		game.step_tick(DT)
	_key(KEY_Q, true)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	for i in 24:
		game.step_tick(DT)
	var hit2 := Aim.resolve(m, s, pc.aim_from(), pc.aim_dir())
	var from := m.blade_spot(s)
	_key(KEY_Q, false)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	game.step_tick(DT)
	var shot := false
	for e in m.events:
		if e.kind == "shot" and e.who == me:
			shot = true
	var p2: Vector3 = hit2["point"]
	var to_spot := Vector3(p2.x - from.x, 0.0, p2.z - from.z).normalized()
	var v3 := Vector3(m.puck.vel.x, 0.0, m.puck.vel.z)
	_ok("LT only shoots (#86): the stick held right, LT / Q let go: a shot exactly at the crosshair, not the stick's way",
			shot and v3.normalized().dot(to_spot) > 0.9999 and v3.normalized().dot(s.right()) < 0.9,
			"%s on %s, to the crosshair's spot %.4f" % ["a shot" if shot else "no shot", hit2["kind"], v3.normalized().dot(to_spot)])
	# #67: a pad's stick is back in the middle before its button is up: the stick let go 3 ticks before A, frames drawn
	# in between as in a real game. The puck still goes the way the stick was pushed. (Back at centre ice first: all this
	# skating right ends at the boards, and the puck would bounce straight back off them.)
	_run(0.5)
	s.pos = Vector3.ZERO
	s.vel = Vector3.ZERO
	m.give_puck(s)
	_key(KEY_SPACE, true)
	_pad_btn(JOY_BUTTON_A, true)
	_run(0.4)
	_key(KEY_D, false)
	_pad_axis(JOY_AXIS_LEFT_X, 0.0)
	for i in 3:
		game.step_tick(DT)
		game.step_frame(DT)
	var held_late := s.has_puck
	var pushed: Vector3 = s.right()
	_key(KEY_SPACE, false)
	_pad_btn(JOY_BUTTON_A, false)
	game.step_tick(DT)
	var stick_ev := false
	for e in m.events:
		if e.kind == "pass" and e.who == me and e.get("stick", false):
			stick_ev = true
	var v2 := Vector3(m.puck.vel.x, 0.0, m.puck.vel.z)
	_ok("the pass (#67, #86): the stick let go 3 ticks before A, as a pad does: still the stick's way",
			held_late and stick_ev and v2.normalized().dot(pushed) > 0.999,
			"along the stick %.4f, the pass event marked stick: %s" % [v2.normalized().dot(pushed), stick_ev])
	game.pause()
	menus.press("leave")


## A key of the keyboard, for real (Input holds it; Controls reads it as from kb1).
func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## The practice screen with the first gamepad's real D-pad (#45, the owner: "I cannot press left or right on the D pad
## to select which class I want to pick. Instead it just goes to which practice option I want."): left / right walk the
## class cards and stop at the ends without touching the rows above; up reaches the Shoots row (#44), down comes back;
## down and up move between the card rows (#151).
func _practice_dpad(menus: Menus) -> void:
	var drill_was := Settings.text_of("drill")
	var hand_was := str(menus.state().practice_hand)
	var walk: Array[String] = []
	for b in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT,
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN,
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
		for down in [true, false]:
			var e := InputEventJoypadButton.new()
			e.device = 0
			e.button_index = b
			e.pressed = down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			await process_frame
		walk.append(str(menus.state().focus))
	# (eight cards in rows of four since #151, #242: Barbarian, Ranger, Paladin, Sorcerer / Druid, Cleric, Rogue, Monk;
	# right from the Sorcerer goes on to the Druid, down from the Ranger to the Cleric)
	var want: Array[String] = ["practice_paladin", "practice_sorcerer", "practice_druid", "practice_sorcerer",
			"practice_paladin", "practice_ranger", "practice_heavy", "set_skin", "practice_ranger", "practice_cleric",
			"practice_ranger"]
	_ok("practice: no card for the Sniper or the Dangler, hidden (#242)", not menus._buttons.has("practice_" + "medium")
			and not menus._buttons.has("practice_" + "light") and menus._buttons.has("practice_rogue"))
	_ok("practice: D-pad left / right walk the class cards, up to Look (#361) and back", walk == want
			and Settings.text_of("drill") == drill_was and str(menus.state().practice_hand) == hand_was,
			"%s, drill %s, hand %s" % [", ".join(walk), Settings.text_of("drill"), menus.state().practice_hand])


## A tap of the first gamepad's button, for real, a drawn frame and a tick of the shell each way.
func _tap_ui(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		game.step_tick(DT)
		game.step_frame(DT)
		await process_frame


## The compendium's words (#286) that are less than 4.5 : 1 against the darkest spot of the book's page under them (page:
## the painted book, a quarter of its size on the screen's 1600 x 900 sheet).
func _faint(comp: Compendium, page: Image) -> Array[String]:
	var out: Array[String] = []
	for l: Label in comp._page.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text == "" or l.get_parent() is PanelContainer:   # (caps and gilt letters have their own ground)
			continue
		var r := Rect2(l.global_position - comp._page.global_position, l.size)
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:   # (the words themselves, not all of their box)
			var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			r.position.x += (r.size.x - w) * [0.0, 0.5, 1.0, 0.0][l.horizontal_alignment]
			r.size.x = w
		r = r.grow_individual(0.0, -r.size.y * 0.12, 0.0, -r.size.y * 0.12) if l.get_line_count() == 1 else r
		var dark := 1.0
		for y in range(int(r.position.y / 4.0), int(r.end.y / 4.0) + 1):
			for x in range(int(r.position.x / 4.0), int(r.end.x / 4.0) + 1):
				var c := page.get_pixel(clampi(x, 0, page.get_width() - 1), clampi(y, 0, page.get_height() - 1)).srgb_to_linear()
				dark = minf(dark, 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b)
		var i := l.get_theme_color("font_color").srgb_to_linear()
		var ratio := (dark + 0.05) / (0.2126 * i.r + 0.7152 * i.g + 0.0722 * i.b + 0.05)
		if ratio < 4.5:
			out.append("%s: '%s' %.1f" % [comp.role if comp.section == "classes" else comp.topic, l.text.left(30), ratio])
	return out


## #284, the owner: "let's also make a compendium on the main menu." Opened from the front menu with a gamepad, every
## class and both its bodies, its chart, its words (all there, all fitting), the way round it with the D-pad and the
## shortcuts, every How to play topic for both devices, and out again with the models let go. Then each class's
## with-the-puck ability is used in a match: its cooldown is the one the page says.
## The credits (#554): CREDITS on Settings with the gamepad; every page of every section inside its box, none empty; what
## the engine, the fonts and GodotSteam ask for is all there; LB / RB, E / Q, the wheel and the arrows turn the pages.
func _credits_checks(menus: Menus) -> void:
	menus.show_screen("front")
	menus.press("settings")
	menus.focus_on("settings_back")
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	var on: String = menus.state().focus
	await _tap_ui(JOY_BUTTON_A)
	var cr: Credits = menus.credits
	_ok("credits: down from Settings' BACK is CREDITS, A opens it on Frostbreak's own page (#554)", on == "settings_credits"
			and menus.screen == "credits" and menus.state().focus == "credits_game" and cr._words.text.begins_with("A 3 v 3"),
			"%s, %s, %s" % [on, menus.screen, menus.state().focus])
	var bad: Array[String] = []
	var said := {}
	for i in Credits.SECTIONS.size():
		var id: String = Credits.SECTIONS[i][0]
		if cr.section != id or cr.page != 0:
			bad.append("%s: shows %s, page %d" % [id, cr.section, cr.page])
		var all: PackedStringArray = cr.pages(id)
		var words := ""
		for k in all.size():
			var now: String = cr._words.text
			words += now + "\n"
			var need: Vector2 = cr._words.get_combined_minimum_size()
			if now.strip_edges() == "" or need.x > Credits.PAGE.x or need.y > Credits.PAGE.y or now != all[k]:
				bad.append("%s page %d: needs %s" % [id, k + 1, need])
			menus.press("credits_page_next")
		said[id] = words.replace("\n", " ").replace("  ", " ")
		menus.focus_on("credits_" + id)
		if i < Credits.SECTIONS.size() - 1:
			await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	_ok("credits: each section shows as the D-pad comes to it, every page inside its box", bad.is_empty(), str(bad))
	var gone: Array[String] = []
	var flat := func(t: String) -> String: return " ".join(t.replace("\t", " ").replace("\n", " ").split(" ", false))
	for id in said:
		said[id] = flat.call(said[id])
	for it in [["godot", Engine.get_license_text()], ["steam", Engine.get_license_info()["Expat"]], ["steam", "GP Garcia, Chris Ridenour"],
			["fonts", Engine.get_license_info()["OFL-1.1"]], ["fonts", "Mozilla Foundation"], ["fonts", "Alegreya Project Authors"],
			["fonts", "Igino Marini"], ["game", "Kay Lousberg"], ["game", "ElevenLabs"], ["game", "Meshy"], ["game", "Gemini"]]:
		if not (said[it[0]] as String).contains(flat.call(it[1])):
			gone.append("%s: %s" % [it[0], String(it[1]).left(30)])
	for k in Engine.get_license_info():
		if not (said["licenses"] as String).contains(flat.call(Engine.get_license_info()[k])):
			gone.append("license " + String(k))
	for c in Engine.get_copyright_info():
		for p in c.parts:
			for who in p.copyright:
				if not (said["parts"] as String).contains(flat.call(who)):
					gone.append("%s: %s" % [c.name, who])
	_ok("credits: every notice is there: Godot's, its parts', their licenses, the fonts', GodotSteam's", gone.is_empty(), str(gone.slice(0, 6)))
	menus.focus_on("credits_parts")
	var turned := [cr.page]
	await _tap_ui(JOY_BUTTON_RIGHT_SHOULDER)
	turned.append(cr.page)
	for k in [KEY_E, KEY_Q, KEY_PAGEDOWN]:
		_key(k, true)
		_key(k, false)
		turned.append(cr.page)
	var w := InputEventMouseButton.new()
	w.button_index = MOUSE_BUTTON_WHEEL_UP
	w.pressed = true
	Input.parse_input_event(w)
	Input.flush_buffered_events()
	turned.append(cr.page)
	(menus._buttons["credits_page_next"] as Button).pressed.emit()
	turned.append(cr.page)
	await _tap_ui(JOY_BUTTON_LEFT_SHOULDER)
	turned.append(cr.page)
	_ok("credits: RB, E, Q, Page Down, the wheel, the arrow and LB turn the pages", turned == [0, 1, 2, 1, 2, 1, 2, 1], str(turned))
	await _tap_ui(JOY_BUTTON_B)
	var back_on: String = menus.state().focus
	var home: String = menus.screen
	menus.back()
	_ok("credits: B goes back to CREDITS on Settings, and from there to the front menu", home == "settings"
			and back_on == "settings_credits" and menus.screen == "front", "%s, %s, %s" % [home, back_on, menus.screen])


func _compendium_checks(menus: Menus) -> void:
	var classes := UiText.classes()
	var now_was: bool = game.stage_now
	game.stage_now = true
	menus.show_screen("front")
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	menus.press("learn")
	(menus._buttons["compendium"] as Button).grab_focus()
	await _tap_ui(JOY_BUTTON_A)
	var comp: Compendium = menus._compendium
	var st: ClassStage = game.class_stage
	_ok("compendium: A on the front menu's COMPENDIUM opens it on the first class, its figure in a world of its own, the arena not drawn under it (#284, #286)",
			menus.screen == "compendium" and st != null and st.cam.current and st.get_viewport() != root and (st.get_viewport() as SubViewport).own_world_3d
			and root.disable_3d and comp._picture.texture == st.get_viewport().get_texture() and comp.role == classes[0]
			and str(menus.state().focus) == "comp_" + classes[0], "%s, focus %s" % [menus.screen, menus.state().focus])
	if st == null:
		return
	var bad: Array[String] = []
	var faint: Array[String] = []   # words too pale for the parchment under them
	var page := (load(CompendiumArt.TOME + "tome.webp") as Texture2D).get_image()
	if page.is_compressed():
		page.decompress()
	page.resize(int(Compendium.BOOK.size.x / 4.0), int(Compendium.BOOK.size.y / 4.0), Image.INTERPOLATE_TRILINEAR)
	var seen: Array[String] = []
	var tagged: Array[String] = []   # #392: the pages with the BEGINNER FRIENDLY tag
	for r in classes:
		for side in 2:
			game.step_tick(DT)
			game.step_frame(DT)
			await process_frame
			var look := Skins.default_of("%s_%s" % [UiText.faction_ids()[side], r])   # (#361: its default skin)
			var up: Array = st.spots.filter(func(s: Dictionary) -> bool: return s.view != null and s.view.visible)
			if comp.role != r or comp.side != side or up.size() != 1 or String(up[0].shown) != look:
				bad.append("%s: %s" % [look, up.map(func(s: Dictionary) -> String: return String(s.shown))])
			else:
				seen.append(look)
			bad.append_array(comp.overflow())
			faint.append_array(_faint(comp, page))
			if side == 0 and String(comp.state().words).contains(UiText.BEGINNER_TAG):
				tagged.append(r)
			await _tap_ui(JOY_BUTTON_Y)   # the other faction's body (and back to the Realm's after the second)
		await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	_ok("compendium: D-pad right through all %d classes, Y the other faction's body: the right one model each time, the words fit"
			% classes.size(), bad.is_empty() and seen.size() == classes.size() * 2 and comp.role == classes[0], str(bad))
	tagged.sort()
	_ok("compendium: the BEGINNER FRIENDLY tag is on the Paladin's and the Cleric's pages only (#392)",
			tagged == ["cleric", "paladin"], str(tagged))
	bad.clear()
	for r in classes:
		var c := CompendiumText.chart(r)
		if c.size() != CompendiumText.AXES.size() or c.any(func(v: float) -> bool: return not (v >= 0.0 and v <= 1.0)):
			bad.append("%s's chart %s" % [r, c])
		for pad in [false, true]:
			var d := CompendiumText.page(r, pad)
			var moves: Array = d.get("moves", [])
			if String(d.get("line", "")) == "" or moves.size() != 3 or (d.good as Array).size() != 3 or (d.watch as Array).size() != 3 \
					or moves.any(func(m: Dictionary) -> bool: return String(m.name) == "" or String(m.text) == ""):
				bad.append("%s's page" % r)
			elif String(moves[0].ability) != Skater.ABILITIES.get("realm_" + r, "") \
					or String(moves[1].ability) != Skater.PUCK_ABILITIES.get("realm_" + r, ""):
				bad.append("%s's abilities are %s and %s" % [r, moves[0].ability, moves[1].ability])
	for i in CompendiumText.AXES.size():
		var col := classes.map(func(r: String) -> float: return CompendiumText.chart(r)[i])
		if not (is_equal_approx(col.min(), 0.0) and is_equal_approx(col.max(), 1.0)):
			bad.append("%s runs %s" % [CompendiumText.AXES[i][0], col])
	_ok("compendium: every class has its page (a line, three moves, three good, three bad) and a chart in 0..1, each axis from the lowest class to the highest",
			bad.is_empty(), str(bad))
	# Turning it by hand: the right stick, and the way round with the D-pad.
	var yaw := st.yaw
	_pad_axis(JOY_AXIS_RIGHT_X, 1.0)
	for i in 10:
		game.step_tick(DT)
		game.step_frame(DT)
	_pad_axis(JOY_AXIS_RIGHT_X, 0.0)
	var turned := angle_difference(yaw, st.yaw)
	yaw = st.yaw
	game.step_frame(DT)
	_ok("compendium: the right stick turns the skater, and let go it rests a moment", turned > 0.2
			and is_equal_approx(yaw, st.yaw), "%.2f rad" % turned)
	var way: Array[String] = []
	for b in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP,
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_RIGHT_SHOULDER,
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN]:
		await _tap_ui(b)
		way.append(str(menus.state().focus).trim_prefix("comp_"))
	var want := ["faction", "faction", "faction", classes[0], "classes", "play", "topic_match", "topic_skating", classes[0],
			"topic_skating", "topic_match", "play", "back", "topic_match"]
	_ok("compendium: the D-pad and LB / RB reach the classes, the faction, both sections and BACK", way == want, ", ".join(way))
	bad.clear()
	for t in CompendiumText.TOPICS:
		for pad in [true, false]:
			comp.set_device("pad0" if pad else "kb1")
			(comp._topics[t[0]] as Button).grab_focus()
			await process_frame
			bad.append_array(comp.overflow())
			faint.append_array(_faint(comp, page))
			var rows := CompendiumText.topic(t[0], pad)
			if comp.topic != t[0] or rows.size() < 3 or rows.any(func(r: Array) -> bool: return String(r[1]) == "") \
					or rows.any(func(r: Array) -> bool: return r[0] != "" and UiText.control(String(r[0])).is_empty()):
				bad.append(String(t[0]))
	_ok("compendium: all %d How to play topics, for a gamepad and for the keyboard, fit their board" % CompendiumText.TOPICS.size(),
			bad.is_empty() and not st.shown, str(bad))
	_ok("compendium: every word on the pages is at least 4.5 : 1 against the darkest parchment behind it (#286)", faint.is_empty(),
			str(faint))
	comp._show_topic("match")
	game.step_tick(DT)
	var blank: float = comp._leaf.modulate.a
	for i in int(Compendium.TURN_T * 60.0) + 2:
		game.step_frame(DT)
	_ok("compendium: the page turns: the writing is fully there %.2f s after a topic is picked" % Compendium.TURN_T,
			blank < 0.1 and comp.topic == "match" and comp._leaf.modulate.a == 1.0, "%.2f, then %.2f" % [blank, comp._leaf.modulate.a])
	var ref: WeakRef = weakref(st)
	st = null
	await _tap_ui(JOY_BUTTON_B)
	await process_frame
	_ok("compendium: B goes back to LEARN's window, on COMPENDIUM, and the stage and its models are gone", menus.screen == "learn"
			and str(menus.state().focus) == "compendium" and game.class_stage == null and ref.get_ref() == null
			and game.cam.current and not root.disable_3d, "%s, focus %s" % [menus.screen, menus.state().focus])
	# As a player gets it, the models read in the background: usable at once, left while they are loading.
	game.stage_now = false
	menus.press("compendium")
	game.step_tick(DT)
	game.step_frame(DT)
	var early: bool = comp.role == classes[0] and game.class_stage != null and not game.class_stage.is_up(0)
	var frames := 0
	while game.class_stage != null and not game.class_stage.is_up(0) and frames < 2000:
		game.step_frame(DT)
		await process_frame
		frames += 1
	var up_later: bool = game.class_stage != null and game.class_stage.is_up(0)
	(comp._chips[classes[-1]] as Button).grab_focus()
	game.step_frame(DT)
	await _tap_ui(JOY_BUTTON_B)
	_ok("compendium: the page is there at once, the model follows from the background, and it can be left while one is loading",
			early and up_later and menus.screen == "learn" and game.class_stage == null,
			"early %s, then up %s after %d frames, left to %s" % [early, up_later, frames, menus.screen])
	game.stage_now = now_was
	bad.clear()
	for r in classes:
		var m := Match.new([[r, "ranger", "rogue"], ["heavy", "ranger", "rogue"]], ["realm", "greenskins"], {0: 0}, 3)
		m.phase = Match.Phase.PLAY
		var s: Skater = m.skaters[0]
		s.pos = Vector3.ZERO
		m.give_puck(s)
		var its: Array = []
		for i in m.skaters.size():
			its.append(Intent.new())
		if s.puck_ability() == "sneak":   # (the wrap-around, #283: only behind their net, skating across)
			s.pos = Rink.target_goal(0) + Vector3(-2.5, 0.0, 2.2 * Rink.attack_sign(0))
			s.vel = Vector3(7.0, 0.0, 0.0)
			m.give_puck(s)
		its[0].ability = true
		m.step(its, DT)
		var says := CompendiumText.cooldown(s.puck_ability())
		if says >= 0.0 and absf(s.ability_cd - says) > DT * 1.5:
			bad.append("%s: %.2f s, the page says %.2f" % [s.puck_ability(), s.ability_cd, says])
	_ok("compendium: every with-the-puck ability costs the cooldown its page says", bad.is_empty(), str(bad))


## Practice's Shooting drill (#35), from the practice screen: the Drill row steps to Shooting; the skater starts on the
## spot between the dots with the puck; a real shot (the crosshair put on the net, Q held 0.45 s and let go) is
## counted on the HUD and its arc drawn; a moment after it ends the skater is back on the spot with the puck.
func _shooting_checks(menus: Menus, hud: Hud) -> void:
	menus.press("practice")
	await _practice_dpad(menus)
	(menus._drill_row as UiOption).stepped.emit(1)
	_ok("practice: the Drill steps to Shooting", Settings.text_of("drill") == "Shooting"
			and menus._practice_text.text.begins_with("From between the dots"), Settings.text_of("drill"))
	menus.press("practice_ranger")
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	_run(0.5)
	var spot := ShotDrill.spot(s.team)
	_ok("shooting drill: on the spot between the dots, the puck on the stick", game.drill.resets
			and s.pos.distance_to(spot) < 0.1 and s.has_puck and hud.match_state().clock == "0 SHOTS",
			"%.2f m off, puck %s, HUD %s" % [s.pos.distance_to(spot), s.has_puck, hud.match_state().clock])
	var pc: PlayerCam = game.split.cams[me]
	# The crosshair on the net mouth half a metre up (of the pitches that put it on the net, the nearest that height).
	var aimed := ""
	var best := 99.0
	var best_p := pc.pitch
	for k in 120:
		var p := PlayerCam.PITCH_MIN + (PlayerCam.PITCH_MAX - PlayerCam.PITCH_MIN) * float(k) / 119.0
		pc.set_look(pc.yaw, p)
		var hit := Aim.resolve(m, s, pc.aim_from(), pc.aim_dir())
		var y := (hit["point"] as Vector3).y
		if String(hit["kind"]) == "net" and absf(y - 0.5) < best:
			best = absf(y - 0.5)
			best_p = p
			aimed = "the net at %.2f m up" % y
	pc.set_look(pc.yaw, best_p)
	# Shoot with whatever the practice player is on: Q on the keyboard, LT on a gamepad.
	var dev: String = game.humans[me]
	_key(KEY_Q, true)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_run(0.45)
	_key(KEY_Q, false)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_run(0.3)
	aimed += " (%s)" % dev
	var st: Dictionary = game.shot_arc.state()
	_ok("shooting drill: shoot held and let go with the crosshair on the net is a shot, its arc drawn", aimed != ""
			and game.drill.shots == 1 and st.arcs == 1 and int(st.points) > 4 and hud.match_state().clock == "1 SHOT",
			"%s; shots %d, arc %s, HUD %s" % [aimed, game.drill.shots, str(st), hud.match_state().clock])
	_run(2.5)
	_ok("shooting drill: back on the spot with the puck after the shot (%s)" % game.drill.result, game.drill.reset_count >= 2
			and s.pos.distance_to(spot) < 0.1 and s.has_puck and game.shot_arc.state().arcs == 1,
			"resets %d, %.2f m off, puck %s" % [game.drill.reset_count, s.pos.distance_to(spot), s.has_puck])
	Settings.put("drill", 1)
	game.pause()
	menus.press("leave")


## #458: the front menu's words under the buttons are one to three lines; three lines' room keeps the column still.
func _front_still(menus: Menus) -> void:
	var was := menus._front_text.text
	var sizes := {}
	for id in UiText.MENU_TEXT:
		menus._front_focus(String(id))
		sizes[(menus._front_text.get_parent() as Control).get_combined_minimum_size().y] = id
	menus._front_text.text = was
	_ok("the front menu stays put whichever button is in focus (#458)", sizes.size() == 1, str(sizes))


## #454 (the owner's note: "why does the UI get bigger when i select certain classes"): every class's line fits the room
## kept for it, so the practice frame is one size whichever card is in focus.
func _practice_width(menus: Menus) -> void:
	var text := menus._practice_text
	var was := text.text
	var frame: Control = text.get_parent()
	var sizes := {}
	for pad in [true, false]:   # (#465: with the keyboard's longer names too, and the drills' lines)
		for role in UiText.ROLE_ORDER:
			text.text = UiText.class_line(role, pad)
			sizes[frame.get_combined_minimum_size()] = role
		for line in Settings.DRILL_TEXT:
			text.text = UiText.by_device(line, pad)
			sizes[frame.get_combined_minimum_size()] = line
	text.text = was
	_ok("practice: the frame stays one size whichever class is in focus (#454)", sizes.size() == 1, str(sizes))


## #378 (the owner: "for the shooting drill, let's add a few more spots for me to test out myself"): on the practice
## screen the Spot row is hidden on Free skate, there under Drill on Shooting (down from Drill reaches it); left / right
## step it (Left dot); skating out puts the person on that spot facing the net, the camera with them, the HUD naming it.
func _spot_checks(menus: Menus, hud: Hud) -> void:
	menus.press("practice")
	var hidden: String = menus.state().practice_spot
	(menus._drill_row as UiOption).stepped.emit(1)
	var shown: String = menus.state().practice_spot
	var below := menus._drill_row.get_node_or_null(menus._drill_row.focus_neighbor_bottom)
	for k in 3:
		(menus._spot_row as UiOption).stepped.emit(1)
	(menus._spot_row as UiOption).stepped.emit(-1)
	(menus._spot_row as UiOption).stepped.emit(1)
	_ok("practice: the Spot row only on the Shooting drill, under Drill, stepping to Left dot (#378)", hidden == ""
			and shown == "Between the dots" and below == menus._spot_row and menus.state().practice_spot == "Left dot"
			and ShotDrill.pick == 3, "Free skate \"%s\", Shooting \"%s\", now \"%s\"" % [hidden, shown,
			menus.state().practice_spot])
	_practice_width(menus)
	_front_still(menus)
	menus.press("practice_ranger")
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	_run(0.5)
	var at := ShotDrill.spot(s.team, 3)
	var pc: PlayerCam = game.split.cams[me]
	_ok("shooting drill on Left dot: there with the puck, facing the net, the camera too, the HUD naming it (#378)",
			s.pos.distance_to(at) < 0.1 and s.has_puck and absf(angle_difference(pc.yaw, ShotDrill.spot_facing(s.team, 3))) < 0.05
			and hud.match_state().clock == "LEFT DOT  0 SHOTS", "%.2f m off, yaw %.2f / %.2f, HUD %s" % [s.pos.distance_to(at),
			pc.yaw, ShotDrill.spot_facing(s.team, 3), hud.match_state().clock])
	# Dev note 2026-12-18 (the owner: "can't ... switch to different shooting spot"): the pause menu's Spot row, there in
	# the Shooting drill, steps to the Slot; resuming puts the shooter on it, the HUD naming it.
	game.pause()
	var row: UiOption = menus._pause_spot
	var showed := row.visible and row.value_text() == "Left dot"
	row.stepped.emit(1)
	row.stepped.emit(1)
	menus.press("resume")
	_run(0.3)
	var slot := ShotDrill.spot(s.team, 5)
	_ok("shooting drill: the pause menu's Spot row picks the Slot, resuming puts the shooter there (dev note 12-18)",
			showed and ShotDrill.pick == 5 and s.pos.distance_to(slot) < 0.1 and s.has_puck
			and hud.match_state().clock == "SLOT  0 SHOTS", "row %s, pick %d, %.2f m off, HUD %s" % [showed, ShotDrill.pick,
			s.pos.distance_to(slot), hud.match_state().clock])
	ShotDrill.pick = 0
	Settings.put("drill", 1)
	game.pause()
	menus.press("leave")


## Practice's Checking drill (#87, the owner: "Put one enemy dummy against the boards so I can practice checking against
## the boards. have one skating top speed back and forth, up and down the rink in a line. have one dummy stationary near
## center ice."), from the practice screen: the Drill row steps on to Checking; three dummies of the other team are on
## the ice (seen), the HUD says CHECKING; the lap dummy goes end to end; the person skates at the boards
## dummy and body checks it with their real button (LB / E, #75): it's pinned to the boards (#76) or floored there,
## and once free it's back in its place; the puck back (#85) works here too.
func _checking_checks(menus: Menus, hud: Hud) -> void:
	menus.press("practice")
	(menus._drill_row as UiOption).stepped.emit(1)
	(menus._drill_row as UiOption).stepped.emit(1)
	_ok("practice: the Drill steps on to Checking (#87)", Settings.text_of("drill") == "Checking"
			and menus._practice_text.text.begins_with("Three dummies"), Settings.text_of("drill"))
	menus.press("practice_ranger")
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	var dm: DummyDrill = game.dummies
	_run(0.5)
	var seen := []
	for i in 6:
		if game.skater_views[i].visible and m.skaters[i].team != s.team:
			seen.append(m.skaters[i].role)
	_ok("checking drill: three dummies of the other team on the ice, the person with the puck, the HUD says CHECKING",
			dm != null and seen.size() == 3 and s.has_puck and hud.match_state().clock == "CHECKING"
			and dm.dummy(m, DummyDrill.Kind.BOARDS).pos.distance_to(dm.spots[DummyDrill.Kind.BOARDS]) < 0.3
			and dm.dummy(m, DummyDrill.Kind.CENTRE).pos.distance_to(dm.spots[DummyDrill.Kind.CENTRE]) < 0.3,
			"on the ice %s, puck %s, HUD %s" % [str(seen), s.has_puck, hud.match_state().clock])
	_run(12.0)
	_ok("checking drill: the lap dummy goes end to end and turns at each end", dm.lap_lo < -DummyDrill.LAP_END + 0.3
			and dm.lap_hi > DummyDrill.LAP_END - 0.3 and dm.turns >= 2 and dm.dummy(m, DummyDrill.Kind.BOARDS).pos.distance_to(
			dm.spots[DummyDrill.Kind.BOARDS]) < 0.3, "z %.1f to %.1f, %d turns" % [dm.lap_lo, dm.lap_hi, dm.turns])
	# The body check into the boards with the person's real button (LB or E), skating at the dummy.
	var bo := dm.dummy(m, DummyDrill.Kind.BOARDS)
	var at: Vector3 = dm.spots[DummyDrill.Kind.BOARDS]
	var dev: String = game.humans[me]
	var pad := dev.begins_with("pad")
	s.has_puck = false
	m.puck.holder = -1
	m.puck.pos = Vector3(-8.0, Rink.PUCK_H * 0.5, 0.0)
	m.puck.vel = Vector3.ZERO
	s.no_pick = 2.0
	s.pos = at + Vector3(-2.2, 0.0, 0.0)
	s.vel = Vector3(10.0, 0.0, 0.0)
	s.facing = PI * 0.5
	s.cooldown = 0.0
	s.set_state(Skater.State.SKATE)
	var downs := dm.knockdowns + dm.pins
	_press_real(pad, true, JOY_BUTTON_LEFT_SHOULDER, KEY_E, MOUSE_BUTTON_NONE)
	_press_real(pad, false, JOY_BUTTON_LEFT_SHOULDER, KEY_E, MOUSE_BUTTON_NONE)
	var down := ""
	var lowest := INF
	for k in 30:
		game.step_tick(DT)
		if bo.state == Skater.State.DOWN or bo.state == Skater.State.PINNED:
			down = "pinned" if bo.state == Skater.State.PINNED else "down"
		lowest = minf(lowest, Rink.HALF_W - bo.pos.x)
	_ok("checking drill: the %s's body check drives the boards dummy into the boards" % ("gamepad LB" if pad else "keyboard E"),
			down != "" and dm.knockdowns + dm.pins == downs + 1 and lowest < Rink.SKATER_R + 0.1, "%s, %.2f m from the boards"
			% [down if down != "" else "still up", lowest])
	s.pos = Vector3(4.0, 0.0, -10.0 * dm.sg)
	s.vel = Vector3.ZERO
	_run(5.0)
	_ok("checking drill: the dummy is free again and back in its place on the boards", bo.state == Skater.State.SKATE
			and bo.pos.distance_to(at) < DummyDrill.HOME_NEAR, "%.2f m off" % bo.pos.distance_to(at))
	# The puck back (#85) in this drill too.
	s.has_puck = false
	m.puck.holder = -1
	m.puck.pos = Vector3(8.0, Rink.PUCK_H * 0.5, 15.0 * dm.sg)
	m.puck.vel = Vector3.ZERO
	s.no_pick = 0.3
	game.step_tick(DT)
	if pad:
		_tap_pad(JOY_BUTTON_BACK)
	else:
		_tap_key(KEY_G)
	_ok("checking drill: the puck back (#85) works here too", s.has_puck and game.mode == game.Mode.MATCH)
	Settings.put("drill", 1)
	game.pause()
	menus.press("leave")


## Ticket 103 (the owner: "add a goalie mode where the user can play as the goalie"): the keyboard's person takes
## the goal in the spot step (#251), plays the match in goal with the goalie camera and the goalie's keys: a save
## move (Q, the glove), the slide (D), a cover (F), a loose puck onto the stick and a pass (Space), a clear (R); then
## practice's Goalie drill.
func _goalie_checks(menus: Menus, hud: Hud) -> void:
	game.enter_menu()
	menus.press("play_bots")
	_press("kb1", ["join"])
	_press("kb1", ["join"])   # the side step: team 0, A on
	_press("kb1", ["left"])   # the spot step: left of the side's outer skater is its goal (#251)
	var me: Dictionary = game.joined[0]
	var slots: Array = menus.state().slots
	_ok("goalie: the spot step's outside end is the side's goal: the person is its GOALIE, no hand, three bots in front "
			+ "(#103, #251)", me.role == "goalie" and int(me.spot) == 3 and slots.size() == 8 and slots[3].who == "P1"
			and slots[3].name == "GOALIE" and slots[3].hand == "" and menus.state().cells[0].bars.is_empty()
			and _card_names(menus).slice(0, 3) == ["BARBARIAN", "RANGER", "ROGUE"] and slots[0].who == "BOT",
			"%s; cards %s, step %s" % [me.role, str(_card_names(menus)), slots[3].step])
	_press("kb1", ["join"])   # no class to pick in goal: ready
	_ok("goalie: A on the goal is ready at once (#251)", GAME.step_of(me) == "ready", GAME.step_of(me))
	_press("kb1", ["start"])
	var m: Match = game.m
	var g := m.goalie(0)
	var pc: PlayerCam = game.split.cams.get(6)
	var hair: CrossHair = game.split.hairs.get(6)
	_ok("goalie match: P1 plays goalie 6 (bots the skaters), the goalie camera, no crosshair, the goalie's pause card",
			m != null and g.human == 0 and m.skaters[0].human < 0 and pc != null and pc.goalie_team == 0 and hair != null
			and not hair.marks and menus._controls_goalie and game.controls["kb1"].goalie == false,
			"goalie human %d, cam %s, marks %s, pause card %s" % [g.human, pc.goalie_team if pc else -9,
			hair.marks if hair else "-", menus._controls_goalie])
	_run(3.0)   # (#167: the countdown, the puck's fall and the draw)
	_ok("goalie match: no cooldown icons for a person in goal (#165)", hair != null and not hair.icons.is_visible_in_tree(),
			str(hair.icons.debug_state()) if hair != null else "no overlay")
	_ok("goalie match: play on, the person's goalie played by the person (Goalie.person_step)", m.phase == Match.Phase.PLAY
			and g.played and game.controls["kb1"].goalie, "%s, played %s" % [Match.Phase.keys()[m.phase], g.played])
	# The camera: behind and above the net, the goalie low in the picture, the slot and the blue line in it.
	var vs: Vector2 = pc.get_viewport().get_visible_rect().size
	var goal := Rink.own_goal(0)
	var at_g := pc.unproject_position(g.pos + Vector3(0.0, 0.8, 0.0))
	var at_slot := pc.unproject_position(goal + Vector3(0.0, 0.0, 9.0))
	var at_blue := pc.unproject_position(Vector3(Rink.HALF_W * 0.6, 0.0, -Rink.BLUE_Z))
	_ok("goalie camera: behind and over the net, the goalie in the lower half, the slot and the points in the picture",
			pc.global_position.z < goal.z and pc.global_position.y > 2.5 and at_g.y > vs.y * 0.55 and at_g.y < vs.y
			and at_slot.y > 0.0 and at_slot.y < at_g.y and at_blue.y > 0.0 and at_blue.x > 0.0 and at_blue.x < vs.x,
			"camera %s; on screen %s: goalie %s, slot %s, the point %s" % [str(pc.global_position), str(vs), str(at_g),
			str(at_slot), str(at_blue)])
	# Keep the bots out of it for the next few steps.
	var park := func() -> void:
		for s in m.team_skaters(0) + m.team_skaters(1):
			s.pos = Vector3(s.id * 2.0 - 5.0, 0.0, 20.0)
			s.vel = Vector3.ZERO
			s.no_pick = 2.0
	park.call()
	m.puck.holder = -1
	for s in m.skaters:
		s.has_puck = false
	m.puck.pos = Vector3(0.0, Rink.PUCK_H * 0.5, 15.0)
	m.puck.vel = Vector3.ZERO
	var saves_before := int(game.event_counts.get("save_move", 0))
	_tap_key(KEY_Q)
	_ok("goalie: Q starts the glove save (an event for it)", g.save_move == Goalie.Move.GLOVE and g.move_t >= 0.0
			and int(game.event_counts.get("save_move", 0)) == saves_before + 1, "move %d" % g.save_move)
	_ok("goalie: the right stick's flicks name the corners (up-left glove ... straight down the five-hole)",
			Controls.flick_move(Vector2(-0.7, -0.7)) == Goalie.Move.GLOVE and Controls.flick_move(Vector2(0.7, -0.7))
			== Goalie.Move.BLOCKER and Controls.flick_move(Vector2(-0.7, 0.7)) == Goalie.Move.PAD_L
			and Controls.flick_move(Vector2(0.7, 0.7)) == Goalie.Move.PAD_R and Controls.flick_move(Vector2(0.0, 1.0))
			== Goalie.Move.FIVE and Controls.flick_move(Vector2(0.0, -1.0)) == Goalie.Move.NONE)
	_run(0.7)
	var x0 := g.pos.x
	_key(KEY_D, true)
	for k in 30:
		park.call()
		game.step_tick(DT)
	_key(KEY_D, false)
	_ok("goalie: D slides it to the screen's right (the goalie's right), kept by the post", g.pos.x < x0 - 0.5
			and g.pos.x >= -(Rink.NET_W * 0.5 + Goalie.PERSON_WIDE) - 0.01, "x %.2f to %.2f" % [x0, g.pos.x])
	_run(0.3)
	park.call()
	m.puck.pos = g.pos + g.forward() * 0.7 + Vector3(0.0, Rink.PUCK_H * 0.5, 0.0)
	m.puck.vel = Vector3.ZERO
	_tap_key(KEY_F)
	_ok("goalie: F covers the loose puck in front of it: the whistle", m.phase == Match.Phase.WHISTLE
			and int(game.event_counts.get("cover", 0)) >= 1, Match.Phase.keys()[m.phase])
	for k in 600:
		if m.phase == Match.Phase.PLAY:
			break
		game.step_tick(DT)
	park.call()
	for s in m.skaters:
		s.has_puck = false
	m.puck.holder = -1
	m.puck.pos = g.pos + g.forward() * 0.6 + Vector3(0.2, Rink.PUCK_H * 0.5, 0.0)
	m.puck.vel = Vector3.ZERO
	var passes := int(m.stats["passes"][0])
	_key(KEY_SPACE, true)
	game.step_tick(DT)
	var got := g.has_puck
	game.step_tick(DT)
	_key(KEY_SPACE, false)
	game.step_tick(DT)
	_key(KEY_SPACE, true)
	for k in 20:
		park.call()
		game.step_tick(DT)
	var charged := g.pass_charge
	_key(KEY_SPACE, false)
	game.step_tick(DT)
	_ok("goalie: Space takes a loose puck onto the stick (no whistle), then charges and lets go of a pass",
			got and m.phase == Match.Phase.PLAY and charged > Match.PASS_TAP and not g.has_puck
			and int(m.stats["passes"][0]) == passes + 1, "took it %s, meter %.2f, passes %d to %d" % [got, charged, passes,
			int(m.stats["passes"][0])])
	_run(0.5)
	park.call()
	m.puck.holder = -1
	m.puck.pos = g.pos + g.forward() * 0.6 + Vector3(-0.2, Rink.PUCK_H * 0.5, 0.0)
	m.puck.vel = Vector3.ZERO
	_tap_key(KEY_SPACE)
	var held := g.has_puck
	_tap_key(KEY_R)
	_ok("goalie: R clears the puck high up the ice", held and not g.has_puck and m.puck.vel.z > 15.0
			and m.puck.pos.y > Rink.PUCK_H, "held %s, puck v %s" % [held, str(m.puck.vel)])
	game.pause()
	_ok("goalie: the pause card lists the goalie's controls", menus.screen == "pause" and menus._controls_goalie)
	menus.press("leave")
	# Practice's Goalie drill: the Drill row's fourth choice; any class card puts you in goal.
	menus.press("practice")
	while Settings.text_of("drill") != "Goalie":
		(menus._drill_row as UiOption).stepped.emit(1)
	menus.press("practice_ranger")
	m = game.m
	var gd: GoalieDrill = game.gdrill
	_ok("goalie drill: you in goal, the other team's Ranger shooting, the HUD counts saves and goals",
			gd != null and m.skaters[gd.shooter].role == "ranger" and game.humans.has(6) and m.goalie(0).human == 0 and hud.match_state().clock.begins_with("SAVES")
			and game.skater_views[gd.shooter].visible and not game.skater_views[0].visible,
			"drill %s, HUD %s" % [gd != null, hud.match_state().clock])
	_run(10.0)
	_ok("goalie drill: shots keep coming from different spots", gd != null and gd.shots >= 3
			and gd.saves + gd.goals + gd.wide >= 2, "shots %d, saves %d, goals %d, wide %d" % [gd.shots, gd.saves, gd.goals,
			gd.wide])
	Settings.put("drill", 1)
	game.pause()
	menus.press("leave")


## #464, the four fixes to the in-game screen. Toasts: at the top of the picture, under the score panel, clear of the
## crosshair, the banner and the draw's prompt, one, two and four people; a word about one person only in their picture; an
## answer to a press pops and stays. Name tags: two in a line on the view, the farther fades, a person's stays before a
## bot's, no flicker. Practice's columns fade and come back. The icon: lit only while Y would do something.
func _hud_round_checks(menus: Menus, hud: Hud) -> void:
	game.enter_menu()
	var f0: Array = game.factions.duplicate()
	game.factions = ["realm", "greenskins"]
	var devs := ["kb1", "pad0", "pad1", "pad2"]
	for n in [1, 2, 4]:
		_people(devs.slice(0, n), ["sorcerer", "cleric", "rogue", "bard"])
		var m: Match = game.m
		var ids: Array = game.players.map(func(p: Dictionary) -> int: return int(p.id))
		var bad := []
		# (the draw's prompts up, then the longest words there are, in play)
		for words in ["TOO SOON!", "SAVE!", "SKATE ACROSS BEHIND THE NET", "P1   DRAGON-KNIGHT WINS THE DRAW TO THE WING  0.23 s"]:
			if words != "TOO SOON!":
				_run(3.0 if m.phase == Match.Phase.FACEOFF else 0.0)
				m.phase = Match.Phase.PLAY
			game.step_frame(DT)
			hud.toast(words)
			hud.tick(DT)
			var up: Dictionary = hud.toasts_up()
			var score: Rect2 = hud.piece_rects().score
			if up.size() != n:
				bad.append("%s in %d pictures" % [words, up.size()])
			for id in up:
				var r: Rect2 = up[id][1]
				var hair: CrossHair = game.split.hairs[id]
				var cell := Rect2(hair.position, hair.size)
				var clear := cell.encloses(r) and not r.intersects(score) and not r.intersects(hair.tag_rect()) \
						and r.end.y < cell.get_center().y - cell.size.y * 0.12
				for d in hud.draw_lines():
					clear = clear and not r.intersects(d[1])
				if n == 1:
					clear = clear and r.end.y < hud._root.size.y * 0.5 + Hud.BANNER_DY
				if not clear:
					bad.append("%s %s in %s" % [words, r, cell])
		_ok("#464 toasts, %d on the screen: at the top of each picture, clear of the score, the tag, the draw's prompt and the net" % n,
				bad.is_empty(), "; ".join(bad))
		# One person's own: Y with the puck out of reach, through the event.
		hud.tick(9.0)
		game._on_event({"kind": "freeze_none", "who": ids[0], "why": "far"})
		var mine: Dictionary = hud.toasts_up()
		var ring: float = (game.split.hairs[ids[0]] as CrossHair).icons.refused
		var l: Label = hud._toasts[ids[0]].label
		var big := l.scale.x
		hud.tick(0.6)
		var later: Dictionary = hud.toasts_up()
		_ok("#464 toasts, %d on the screen: TOO FAR only in the picture of the one who pressed, popping, still up at 0.6 s, a ring on the icon" % n,
				mine.keys() == [ids[0]] and mine[ids[0]][0] == "TOO FAR" and big > 1.2 and later.size() == 1 and l.scale.x < 1.01
				and l.modulate.a > 0.99 and ring > 0.0, "%s, scale %.2f, ring %.2f" % [str(mine), big, ring])
		if n > 1:
			hud.tick(9.0)
			game._on_event({"kind": "check", "who": ids[1], "target": ids[0], "down": true, "tier": "down", "throw": 0.1})
			var two: Dictionary = hud.toasts_up()
			hud.tick(9.0)
			var bots: Array = range(6).filter(func(i: int) -> bool: return not ids.has(i))
			game._on_event({"kind": "check", "who": bots[0], "target": bots[1], "down": true, "tier": "down", "throw": 0.1})
			var none: Dictionary = hud.toasts_up()
			game._on_event({"kind": "save", "who": 7})
			_ok("#464 toasts, %d on the screen: BIG HIT! for the hitter and the hit, none for two bots', SAVE! for everybody" % n,
					two.size() == 2 and two.has(ids[0]) and two.has(ids[1]) and none.is_empty() and hud.toasts_up().size() == n,
					"%s; %s; %s" % [two.keys(), none.keys(), hud.toasts_up().keys()])
		if n == 2:
			_tag_checks(m, ids)
			_target_checks(m, ids)
		game.pause()
		menus.press("leave")
	_keys_checks(menus, hud)
	game.factions = f0


## A match with these devices' people: team 0, 1, 0, 1, each `roles`.
func _people(devs: Array, roles: Array) -> void:
	game.joined.clear()
	for k in devs.size():
		game.joined.append({"device": devs[k], "team": k % 2, "role": roles[k], "tag": "P%d" % (k + 1)})
	game._start_match()
	_run(0.3)


## The first person's tags, everyone else stood where they're asked.
func _tag_checks(m: Match, ids: Array) -> void:
	var me: Skater = m.skaters[ids[0]]
	var hair: CrossHair = game.split.hairs[me.id]
	var tags: NameTags = hair.tags
	var cam := Camera3D.new()          # (a camera of its own: the person's follows their skater about)
	root.add_child(cam)
	cam.global_position = Vector3(0.0, 3.0, -10.0)
	cam.look_at(Vector3(0.0, 1.5, 10.0))
	var was: Camera3D = tags.cam
	tags.cam = cam
	var all: Array[Skater] = []
	for s in m.skaters:
		var c := Skater.new()
		c.id = s.id
		c.pos = Vector3(200.0, 0.0, -200.0)
		all.append(c)
	var p2: int = ids[1]
	var bots: Array = range(6).filter(func(i: int) -> bool: return not ids.has(i))
	var a: int = bots[0]
	var b: int = bots[1]
	var alpha := func(id: int) -> float: return (tags._labels[id] as Label).modulate.a if (tags._labels[id] as Label).visible else -1.0
	# Two bots in a line: the nearer stays, the farther fades over a few frames.
	all[a].pos = Vector3(0.0, 0.0, 4.0)
	all[b].pos = Vector3(4.0, 0.0, 8.0)
	tags.update(all, DT)
	var apart: Array = [alpha.call(a), alpha.call(b)]
	all[b].pos = Vector3(0.2, 0.0, 8.0)
	tags.update(all, DT)
	var step: float = alpha.call(b)
	for i in 30:
		tags.update(all, DT)
	var lined: Array = [alpha.call(a), alpha.call(b)]
	# They swap places by a little, back and forth: the one that stayed keeps staying.
	var flips := 0
	for i in 60:
		all[a].pos.z = 6.0 + 0.5 * sin(i * 0.7)
		all[b].pos.z = 6.0 - 0.5 * sin(i * 0.7)
		tags.update(all, DT)
		if alpha.call(a) < 0.99 or alpha.call(b) > 0.01:
			flips += 1
	# A person further off than the bot: theirs is the one that stays.
	all[b].pos = Vector3(200.0, 0.0, -200.0)
	all[a].pos = Vector3(0.0, 0.0, 4.0)
	all[p2].pos = Vector3(0.2, 0.0, 9.0)
	for i in 30:
		tags.update(all, DT)
	var person: Array = [alpha.call(p2), alpha.call(a)]
	all[p2].pos = Vector3(-7.0, 0.0, 9.0)
	for i in 30:
		tags.update(all, DT)
	var back: float = alpha.call(a)
	tags.cam = was
	cam.queue_free()
	_ok("#464 name tags: of two in a line the farther fades (over a few frames, no flicker as they jostle), a person's stays before a bot's, back when clear",
			apart == [1.0, 1.0] and step > 0.5 and step < 1.0 and lined == [1.0, 0.0] and flips == 0 and person == [1.0, 0.0] and back == 1.0,
			"apart %s, a frame on %.2f, lined up %s, %d flips, a person and a bot %s, back %.2f" % [apart, step, lined, flips, person, back])


## The icon's light: P1 the Sorcerer (the freeze: the puck in reach or not), P2 the Cleric (the shield: a teammate or not),
## then each as another class; the light is what Y then does.
func _target_checks(m: Match, ids: Array) -> void:
	m.phase = Match.Phase.PLAY
	var p1: Skater = m.skaters[ids[0]]
	var p2: Skater = m.skaters[ids[1]]
	var seen := {}
	for s in m.skaters:                 # (out of everybody's way)
		s.pos = Vector3(-10.0 + 4.0 * s.id, 0.0, -20.0 if s.team == 0 else 20.0) if not s.is_goalie() else s.pos
		s.vel = Vector3.ZERO
		s.ability_cd = 0.0
	var free := func(at: Vector3) -> void:
		for s in m.skaters:
			s.has_puck = false
		m.puck.holder = -1
		m.puck.frozen = 0.0
		m.puck.vel = Vector3.ZERO
		m.puck.pos = at
	var look := func(who: Skater) -> bool:
		who.ability_cd = 0.0
		for i in 12:
			game.step_frame(DT)
		var ic: CooldownIcons = (game.split.hairs[who.id] as CrossHair).icons
		return ic.has_target and ic.lit > 0.99
	var rng: int = m.rng.state
	free.call(p1.pos + Vector3(Match.FREEZE_RANGE + 1.0, 0.0, 0.0))
	seen["far"] = look.call(p1)
	free.call(p1.pos + Vector3(Match.FREEZE_RANGE - 1.0, 0.0, 0.0))
	seen["near"] = look.call(p1)
	m.give_puck(p1)
	seen["mirrors"] = look.call(p1)
	free.call(Vector3.ZERO)
	var mates: Array = m.skaters.filter(func(s: Skater) -> bool: return s.team == p2.team and s != p2 and not s.is_goalie())
	seen["mate"] = look.call(p2)
	for s: Skater in mates:
		s.pos = Vector3(0.0, 0.0, -24.0)
	p2.pos = Vector3(0.0, 0.0, 24.0)
	seen["no mate"] = look.call(p2)
	# a wait is not the same as no target: the number and the sweep are the wait's only
	var ic2: CooldownIcons = (game.split.hairs[p2.id] as CrossHair).icons
	var idle := ic2.mock_shapes()
	var idle_num: String = ic2.debug_state().ab_text
	p2.ability_cd = 5.0
	game.step_frame(DT)
	var wait := ic2.mock_shapes()
	var swept := func(s: Dictionary) -> bool: return s.color == CooldownIcons.SWEEP
	var differs: bool = idle_num == "" and ic2.debug_state().ab_text == "5" and not idle.any(swept) and wait.any(swept)
	p2.ability_cd = 0.0
	# the other classes' (by the helper itself: every body's Y, with and without the puck)
	var none := {}
	var look0 := p1.look
	for lk in Skater.ABILITIES:
		if not String(lk).begins_with("realm"):
			continue
		p1.look = lk
		for holds in [false, true]:
			if holds:
				m.give_puck(p1)
			else:
				free.call(Vector3(12.0, 0.0, 26.0))
			var why := m.y_none(p1, Intent.new())
			if why != "":
				none["%s%s" % [String(lk).trim_prefix("realm_"), " + puck" if holds else ""]] = why
	p1.look = "realm_ranger"
	m.give_puck(p1)
	p1.rocket_armed = true
	var armed := m.y_none(p1, Intent.new())
	p1.rocket_armed = false
	_ok("#464 the icon goes dim with the shot charged already", armed == "armed" and m.y_none(p1, Intent.new()) == "", armed)
	p1.look = look0
	free.call(Vector3.ZERO)
	_ok("#464 the icon: lit with the puck in the freeze's reach (and for the mirrors), a teammate for the shield; else dim, unlike a wait; nothing rolled",
			not seen["far"] and seen["near"] and seen["mirrors"] and seen["mate"] and not seen["no mate"] and differs
			and m.rng.state == rng, "%s, unlike a wait %s" % [str(seen), differs])
	_ok("#464 only the freeze, the sneak attack and the Bard with the puck are ever without a use out here",
			none == {"sorcerer": "far", "rogue + puck": "behind", "bard + puck": "puck"}, str(none))


## Practice's columns (#464): up, gone after KEYS_SECS of play, back after a pause and for a new drill; the setting.
func _keys_checks(menus: Menus, hud: Hud) -> void:
	var had: Variant = Settings.values.get("practice_keys")
	Settings.values["practice_keys"] = "fade"
	Settings.put("drill", 1)
	game.start_practice("kb1", "ranger")
	var up := func() -> float: return hud._sides[0].modulate.a if hud.match_state().strip else 0.0
	var seen := [up.call()]
	hud.tick(9.0)
	seen.append(up.call())
	hud.tick(0.7)
	seen.append(up.call())              # (fading)
	hud.tick(0.5)
	seen.append(up.call())
	game.pause()
	game.resume()
	seen.append(up.call())
	hud.tick(3.0)
	seen.append(up.call())
	hud.tick(3.0)
	seen.append(up.call())
	Settings.put("drill", 2)
	game.start_practice("kb1", "ranger")   # another drill
	seen.append(up.call())
	hud.tick(11.0)
	var gone: float = up.call()
	Settings.values["practice_keys"] = "stay"
	hud.settings_changed()
	hud.tick(60.0)
	var stay: float = up.call()
	Settings.values["practice_keys"] = "off"
	hud.settings_changed()
	var off: float = up.call()
	game.pause()
	menus.press("leave")
	Settings.put("drill", 1)
	if had == null:
		Settings.values.erase("practice_keys")
	else:
		Settings.values["practice_keys"] = had
	_ok("#464 practice's columns: up at first, fading at 9.7 s, gone at 10.2, back after the pause menu for a few seconds and for a new drill; \"stay\" and \"off\"",
			seen[0] == 1.0 and seen[1] == 1.0 and seen[2] > 0.0 and seen[2] < 1.0 and seen[3] == 0.0 and seen[4] == 1.0
			and seen[5] == 1.0 and seen[6] == 0.0 and seen[7] == 1.0 and gone == 0.0 and stay == 1.0 and off == 0.0,
			"%s, then %.1f, stay %.1f, off %.1f" % [str(seen), gone, stay, off])


## Ticks for `secs`, as _run, gathering every toast the HUD showed.
func _run_toasts(secs: float, hud: Hud) -> Array:
	var seen := []
	for i in int(secs * 60.0):
		game.step_tick(DT)
		if i % 4 == 0:
			game.step_frame(DT * 4.0)
		var tt: String = hud.match_state().toast
		if tt != "" and (seen.is_empty() or seen[-1] != tt):
			seen.append(tt)
	return seen


## The person's crosshair onto the net they attack, half a metre up `off` m across (the camera's pitch and yaw).
func _aim_at_net(m: Match, s: Skater, pc: PlayerCam, off: float) -> bool:
	var goal := Rink.own_goal(1 - s.team) + Vector3(off, 0.5, 0.0)
	var to := goal - pc.aim_from()
	pc.set_look(atan2(to.x, to.z), pc.pitch)
	var best := 99.0
	var best_p := pc.pitch
	for k in 120:
		var p := PlayerCam.PITCH_MIN + (PlayerCam.PITCH_MAX - PlayerCam.PITCH_MIN) * float(k) / 119.0
		pc.set_look(pc.yaw, p)
		var hit := Aim.resolve(m, s, pc.aim_from(), pc.aim_dir())
		if String(hit["kind"]) == "net" and absf((hit["point"] as Vector3).y - 0.5) < best:
			best = absf((hit["point"] as Vector3).y - 0.5)
			best_p = p
	pc.set_look(pc.yaw, best_p)
	return best < 0.5


## The skater's name tag on the person's own view (#199: the Passing drill's target): [text, colour].
func _tag_on_view(me: int, id: int) -> Array:
	var hair: CrossHair = game.split.hairs.get(me)
	if hair == null or not hair.tags._labels.has(id):
		return ["", Color()]
	var l: Label = hair.tags._labels[id]
	return [l.text, l.get_theme_color("font_color")]


## Ticket 199, the owner: "make some quick practice modes for tip ins, passing, and one-timers. that will help me fine
## tune those parts of the game." From the practice screen, as a person: the Drill row steps on to each; Tip-ins (the
## Monk in the slot, the crosshair on the net: the point shots get tipped, the HUD counts, a toast a rep, SHOT COMING
## before each), Passing (Space / A with the skater turned to the dummy marked TARGET in gold: caught, the pass's speed,
## the puck back each time; then one at the other dummy, missed), One-timers (Q / LT let go as they come, #348: the feeds
## one-timed, a toast a rep; never held: a fumble); Back / G still brings the puck back.
func _skill_checks(menus: Menus, hud: Hud) -> void:
	menus.press("practice")
	while Settings.text_of("drill") != "Tip-ins":
		(menus._drill_row as UiOption).stepped.emit(1)
	_ok("practice: the Drill steps on to Tip-ins (#199)", menus._practice_text.text.begins_with("In the slot"),
			menus._practice_text.text)
	menus.press("practice_monk")
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	var sd: SkillDrill = game.sdrill
	var pc: PlayerCam = game.split.cams[me]
	var dev: String = game.humans[me]
	var pad := dev.begins_with("pad")
	_run(0.2)
	var shooter := int(sd.ids[0]) if sd != null else -1
	_ok("tip-ins: the Monk in the slot, a teammate on the blue line (seen, tagged Shooter), the HUD counts, the One-timer row",
			sd != null and sd.mode == SkillDrill.Mode.TIPS and s.role == "monk" and s.pos.distance_to(sd.start_spot()) < 0.5
			and game.skater_views[shooter].visible and m.skaters[shooter].team == s.team
			and _tag_on_view(me, shooter)[0] == "Shooter" and hud.match_state().clock.begins_with("IN 0")
			and "One-timer (hold)" in hud.match_state().strip_words,
			"HUD %s, tag %s" % [hud.match_state().clock, str(_tag_on_view(me, shooter)[0])])
	var aimed := _aim_at_net(m, s, pc, -1.0)
	var toasts := _run_toasts(12.0, hud)
	_ok("tip-ins: point shots keep coming (SHOT COMING first), the Monk tips them on the net, a toast a rep",
			aimed and sd.ended >= 3 and sd.good + sd.saved >= 2 and "SHOT COMING" in toasts and toasts.size() >= 2 * sd.ended
			and int(m.stats["tips"][s.team]) >= 2 and hud.match_state().clock == sd.text(),
			"%s; toasts %s; tips %d" % [sd.text(), str(toasts), int(m.stats["tips"][s.team])])
	game.pause()
	menus.press("leave")
	# Passing.
	menus.press("practice")
	(menus._drill_row as UiOption).stepped.emit(1)
	_ok("practice: then Passing (#199)", Settings.text_of("drill") == "Passing"
			and menus._practice_text.text.begins_with("Two teammates"), Settings.text_of("drill"))
	menus.press("practice_ranger")
	m = game.m
	me = game.humans.keys()[0]
	s = m.skaters[me]
	sd = game.sdrill
	_run(0.2)
	var tgt := sd.target
	var other := int(sd.ids[0]) if int(sd.ids[1]) == tgt else int(sd.ids[1])
	var tag: Array = _tag_on_view(me, tgt)
	_ok("passing: two teammates on their spots, the target's tag says TARGET in gold, the other Dummy; the puck on the stick",
			sd.ids.size() == 2 and tgt >= 0 and tag[0] == "TARGET" and tag[1] == UiTheme.GOLD
			and _tag_on_view(me, other)[0] == "Dummy" and s.has_puck and not "One-timer (hold)" in
			hud.match_state().strip_words, "tags %s / %s, puck %s" % [str(tag), _tag_on_view(me, other)[0], s.has_puck])
	var spots_seen := {}
	toasts = []
	for rep in 3:
		for k in 120:
			if s.has_puck and sd.state == SkillDrill.State.FLY and sd.target >= 0:
				break
			game.step_tick(DT)
		spots_seen[str(sd.spots)] = true
		var at := m.skaters[sd.target].blade() - m.blade_spot(s)
		s.facing = atan2(at.x, at.z)   # (turned to the target: a pass with the stick centred goes straight ahead)
		_press_real(pad, true, JOY_BUTTON_A, KEY_SPACE, MOUSE_BUTTON_NONE)
		s.facing = atan2(at.x, at.z)
		_press_real(pad, false, JOY_BUTTON_A, KEY_SPACE, MOUSE_BUTTON_NONE)
		toasts.append_array(_run_toasts(2.5, hud))
	_ok("passing: %s at the target three times: caught, the speed shown, the puck back each time, new spots each rep"
			% ("A" if pad else "Space"), sd.good == 3 and sd.missed == 0 and spots_seen.size() == 3
			and hud.match_state().clock.begins_with("CAUGHT 3  MISSED 0") and hud.match_state().clock.ends_with("mph")
			and toasts.any(func(x: String) -> bool: return x.begins_with("CAUGHT")),
			"%s; toasts %s; %d spot pairs" % [sd.text(), str(toasts), spots_seen.size()])
	for k in 180:
		if s.has_puck and sd.state == SkillDrill.State.FLY and sd.target >= 0:
			break
		game.step_tick(DT)
	other = int(sd.ids[0]) if int(sd.ids[1]) == sd.target else int(sd.ids[1])
	var at2 := m.skaters[other].blade() - m.blade_spot(s)
	s.facing = atan2(at2.x, at2.z)
	_press_real(pad, true, JOY_BUTTON_A, KEY_SPACE, MOUSE_BUTTON_NONE)
	s.facing = atan2(at2.x, at2.z)
	_press_real(pad, false, JOY_BUTTON_A, KEY_SPACE, MOUSE_BUTTON_NONE)
	toasts = _run_toasts(4.0, hud)
	_ok("passing: a pass at the other dummy slides past it: missed, and the puck comes back", sd.missed == 1
			and toasts.any(func(x: String) -> bool: return x.begins_with("MISSED")) and s.has_puck,
			"%s; toasts %s; puck %s" % [sd.text(), str(toasts), s.has_puck])
	game.pause()
	menus.press("leave")
	# One-timers.
	menus.press("practice")
	(menus._drill_row as UiOption).stepped.emit(1)
	_ok("practice: then One-timers (#199)", Settings.text_of("drill") == "One-timers"
			and menus._practice_text.text.begins_with("A teammate passes"), Settings.text_of("drill"))
	menus.press("practice_ranger")
	m = game.m
	me = game.humans.keys()[0]
	s = m.skaters[me]
	sd = game.sdrill
	pc = game.split.cams[me]
	_run(0.2)
	aimed = _aim_at_net(m, s, pc, 0.9)
	toasts = []
	var held := false
	for k in int(14.0 / DT):            # #375: Q / LT held without the puck: the feed goes as it gets to them
		var want := not s.has_puck
		if want != held:
			held = want
			_key(KEY_Q, held)
			_pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0 if held else 0.0)
		for x: String in _run_toasts(DT * 1.1, hud):
			if toasts.is_empty() or toasts[-1] != x:
				toasts.append(x)
	_key(KEY_Q, false)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var shots := sd.good + sd.saved + sd.wide
	_ok("one-timers: the feeds come across from different spots (PASS COMING), Q / LT held one-times them, a toast a rep",
			aimed and shots >= 2 and "PASS COMING" in toasts and hud.match_state().clock.begins_with("GOALS")
			and toasts.any(func(x: String) -> bool: return x.get_slice("  ", 0) in ["GOAL!", "SAVE", "WIDE", "WHISTLE"]),   # (WHISTLE: he caught it)
			"%s; toasts %s" % [sd.text(), str(toasts)])
	var fum := sd.missed
	toasts = _run_toasts(6.0, hud)
	_ok("one-timers: without LT the feed is taken on the stick: a fumble", sd.missed > fum
			and toasts.any(func(x: String) -> bool: return x.begins_with("CAUGHT: HOLD L")), "%s; toasts %s" % [sd.text(),
			str(toasts)])
	# Back / G still brings the puck back.
	for k in 300:
		if sd.state == SkillDrill.State.FLY:
			break
		game.step_tick(DT)
	if pad:
		_tap_pad(JOY_BUTTON_BACK)
	else:
		_tap_key(KEY_G)
	_ok("one-timers: the puck back (#85) works here too", s.has_puck and game.mode == game.Mode.MATCH)
	_run(4.0)
	_ok("one-timers: and the drill goes on after it", sd.ended > fum + 1 or sd.state != SkillDrill.State.WAIT,
			"%s, state %d" % [sd.text(), sd.state])
	Settings.put("drill", 1)
	game.pause()
	menus.press("leave")


## #167, the owner: "make a mini game for the faceoffs. whichever center taps X soonest after the puck hits the ice
## wins control". A person on the first gamepad plays the Ranger (team 0's centre) against bots: the puck lands, NOW!
## on the HUD, their real X wins the draw, the puck on their stick. The next faceoff they tap as the puck falls (TOO
## SOON!) and again just after it lands (still locked out): the bot centre wins it.
func _faceoff_checks(menus: Menus, hud: Hud) -> void:
	game.enter_menu()
	menus.press("play_bots")
	_press("pad0", ["join"])
	_press("pad0", ["join"])    # the team step: team 0, A on
	_press("pad0", ["right"])   # the class step: from the Barbarian to the Ranger (the centre)
	_press("pad0", ["join"])    # ready
	_press("pad0", ["start"])
	var m: Match = game.m
	var me := -1
	for s in m.skaters:
		if s.human >= 0:
			me = s.id
	_ok("faceoff: the person plays team 0's Ranger, the centre taking the draw", me >= 0 and m.centre(0).id == me
			and m.draw_c[0] == me, "person on %d (%s), centre %d" % [me, m.skaters[maxi(me, 0)].role, m.centre(0).id])
	if me < 0 or m.centre(0).id != me:
		game.pause()
		menus.press("leave")
		return
	var k := 0
	while m.draw_land_t < 0.0 and k < 400:
		game.step_tick(DT)
		k += 1
	_ok("faceoff: the puck lands on the dot, NOW! on the HUD, still the faceoff", m.phase == Match.Phase.FACEOFF
			and hud.match_state().banner == "NOW!" and m.puck.holder < 0, "%s, banner '%s'" % [Match.Phase.keys()[m.phase],
			hud.match_state().banner])
	_pad_btn(JOY_BUTTON_X, true)
	game.step_tick(DT)
	_pad_btn(JOY_BUTTON_X, false)
	game.step_tick(DT)
	_ok("faceoff: the person's real X right after the landing wins the draw: the puck on their stick, play on, the HUD "
			+ "says who and how quick", m.phase == Match.Phase.PLAY and m.puck.holder == me
			and hud.match_state().toast.contains("WINS THE DRAW"), "holder %d, toast '%s'" % [m.puck.holder,
			hud.match_state().toast])
	# The next faceoff: X as the puck falls is a jump (TOO SOON!), X just after it lands is still locked out.
	m._line_up(Vector3.ZERO)
	k = 0
	while not (m.drop and m.puck.pos.y < 0.35) and k < 400:
		game.step_tick(DT)
		k += 1
	_pad_btn(JOY_BUTTON_X, true)
	game.step_tick(DT)
	_pad_btn(JOY_BUTTON_X, false)
	var early: String = hud.match_state().toast
	k = 0
	while m.draw_land_t < 0.0 and k < 60:
		game.step_tick(DT)
		k += 1
	_pad_btn(JOY_BUTTON_X, true)
	game.step_tick(DT)
	_pad_btn(JOY_BUTTON_X, false)
	var locked := m.phase == Match.Phase.FACEOFF and int(m.draw_jumps[0]) == 2
	k = 0
	while m.phase == Match.Phase.FACEOFF and k < 120:
		game.step_tick(DT)
		k += 1
	_ok("faceoff: X before the landing says TOO SOON!, X just after it is still locked out, the bot centre wins it",
			early == "TOO SOON!" and locked and int(m.stats["draws"][1]) == 1 and hud.match_state().toast.contains("WINS THE DRAW"),
			"toast '%s', locked %s, draws %s, then '%s'" % [early, locked, str(m.stats["draws"]), hud.match_state().toast])
	# #299: the next one with the real left stick pulled back: the puck goes to the defender, and the HUD and the prompt say so.
	m._line_up(Vector3.ZERO)
	game.step_tick(DT)
	game.step_frame(DT)
	var lines: Array = hud.match_state().draws
	_pad_axis(JOY_AXIS_LEFT_Y, 1.0)
	k = 0
	while m.draw_land_t < 0.0 and k < 400:
		game.step_tick(DT)
		k += 1
	_pad_btn(JOY_BUTTON_X, true)
	game.step_tick(DT)
	_pad_btn(JOY_BUTTON_X, false)
	_pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	var sent: String = hud.match_state().toast
	var won := {}
	for e in m.events:
		if e["kind"] == "draw":
			won = e
	k = 0
	while m.puck.holder < 0 and k < 90:
		game.step_tick(DT)
		k += 1
	game.step_frame(DT)
	_ok("faceoff: the prompt (the stick aims, X on NOW!) is up till the draw's won; the real left stick pulled back with X "
			+ "sends the puck to the defender (#299)", lines.size() == 1 and String(lines[0][0]).contains("AIM THE PUCK")
			and (hud.match_state().draws as Array).is_empty() and won.get("way", "") == "back" and sent.contains("DRAW BACK")
			and m.puck.holder == int(won.get("to", -1)), "prompt %s, '%s', sent %s to %s, holder %d" % [str(lines), sent,
			won.get("way", ""), won.get("to", ""), m.puck.holder])
	game.pause()
	menus.press("leave")


## The tutorial (#398, the owner: "can you set up a quick tutorial then? Just the basics for now. Skating, shooting,
## passing, checking, defense, faceoffs. should only be like 1 minute tops for each of them."). The front menu points a
## new player at it; TUTORIAL under LEARN (#562) opens the lessons. Skating alone on the keyboard (the card shows the keys:
## Shift, Ctrl, Z), played with real keys to the end, back on the lessons with the next one in focus; SKIP LESSON on the
## pause menu. Then All in order on the first gamepad (the card shows its buttons): skating skipped from the pause menu,
## every other lesson played to the end with the real stick, triggers and buttons, one after another, under a minute of
## play each, and back on the lessons at the end.
func _tutorial_checks(menus: Menus, hud: Hud) -> void:
	game.enter_menu()
	Settings.put("tut_hint", true)
	menus.focus_on("play")
	var hint := String(menus._front_text.text)
	var tb := menus._buttons.get("tutorial") as Button
	menus.press("learn")
	_ok("tutorial: the first under LEARN, and PLAY's line points a new player at it", tb != null
			and menus.state().focus == "tutorial" and hint == UiText.TUT_HINT, hint)
	menus.press("tutorial")
	_ok("tutorial: its screen, ALL IN ORDER in focus, a button a lesson", menus.screen == "tutorial"
			and menus.state().focus == "tut_all" and range(6).all(func(i: int) -> bool: return menus._buttons.has("tut_%d" % i)),
			str(menus.state().focus))
	# Skating on the keyboard.
	menus.last_dev = "kb1"
	menus.press("tut_0")
	var tut: Tutorial = game.tut
	var lines: Array[String] = hud.tutorial_lines()
	_ok("tutorial: Skating on the keyboard, its card with the keys (Shift, Ctrl, Z), no practice columns, the hint gone",
			tut != null and tut.lesson == Tutorial.Lesson.SKATING and lines.size() >= 6 and String(lines[3]).begins_with("Shift")
			and String(lines[4]).contains("Ctrl") and String(lines[5]).begins_with("Z") and not hud.match_state().strip
			and Settings.val("tut_hint") == false, str(lines))
	# (the mouse keeps the camera looking up the ice: W is up it, S down it)
	var kpc: PlayerCam = game.split.cams[tut.who]
	var plan := [[KEY_W, "sprint", 3.0], [KEY_CTRL, "", 1.6], [KEY_S, "sprint", 2.6], [KEY_CTRL, "", 1.6], [KEY_S, "back", 3.0]]
	var shown := []
	for leg in plan:
		_key(leg[0], true)
		_key(KEY_SHIFT, leg[1] == "sprint")
		_key(KEY_Z, leg[1] == "back")
		for i in int(float(leg[2]) * 60.0):
			kpc.set_look(PlayerCam.yaw_for_team(game.m.skaters[tut.who].team), kpc.pitch)
			for x: String in _run_toasts(DT * 1.1, hud):
				if shown.is_empty() or shown[-1] != x:
					shown.append(x)
		_key(leg[0], false)
		_key(KEY_SHIFT, false)
		_key(KEY_Z, false)
	_ok("tutorial: W + Shift sprints, Ctrl stops (twice), Z + S skates backwards: each ticked on the card and in a toast, done",
			tut.done and String(hud.tutorial_lines()[3]).ends_with("DONE") and "SPRINT: DONE" in shown
			and shown.any(func(x: String) -> bool: return x.begins_with("HOCKEY STOP FROM FULL SPEED  2 / 2"))
			and hud.match_state().banner == "SKATING DONE", "%s; toasts %s" % [str(tut.have), str(shown)])
	_run(Tutorial.DONE_WAIT + 0.2)
	_ok("tutorial: a lesson on its own ends back on the lessons, the next one in focus", game.mode == game.Mode.MENU
			and menus.screen == "tutorial" and menus.state().focus == "tut_1" and game.tut == null, menus.state().focus)
	menus.press("tut_3")
	game.pause()
	var skip := menus._buttons["skip_lesson"] as Button
	var shown_skip := skip.is_visible_in_tree()
	menus.press("skip_lesson")
	_ok("tutorial: the pause menu has SKIP LESSON; it ends the lesson, back on the lessons", shown_skip
			and menus.screen == "tutorial" and menus.state().focus == "tut_4" and game.tut == null, menus.state().focus)
	# All in order on the first gamepad.
	menus.last_dev = "pad0"
	menus.press("tut_all")
	tut = game.tut
	var pad_card: Array[String] = hud.tutorial_lines()
	_ok("tutorial: All in order on a gamepad: Skating first, its card with the pad's buttons (RT, B, RB)",
			tut != null and tut.lesson == 0 and game.tut_all and String(pad_card[3]).begins_with("RT")
			and String(pad_card[4]).begins_with("B ") and String(pad_card[5]).begins_with("RB"), str(pad_card))
	game.pause()
	menus.press("skip_lesson")
	_ok("tutorial: SKIP LESSON in All in order goes on to Shooting", game.tut != null and game.tut.lesson == 1
			and game.mode == game.Mode.MATCH, str(game.tut.lesson if game.tut != null else -1))
	var took := {}
	var lesson := -1
	var t0 := 0.0
	var held := {}
	var k := 0
	var shots := 0
	var lt_t := -1.0
	var tapped := -1
	while k < 60 * 400 and not (game.mode == game.Mode.MENU and menus.screen == "tutorial"):
		k += 1
		tut = game.tut
		if tut == null:
			_run(DT)
			continue
		if tut.lesson != lesson:
			lesson = tut.lesson
			t0 = float(k) / 60.0
			shots = 0
			lt_t = -1.0
			for b in held:
				if held[b]:
					_pad_btn(b, false)
			held.clear()
			_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
		if tut.done:
			if not took.has(lesson):
				took[lesson] = float(k) / 60.0 - t0
			_pad_axis(JOY_AXIS_LEFT_X, 0.0)
			_pad_axis(JOY_AXIS_LEFT_Y, 0.0)
			_run(DT)
			continue
		var m: Match = game.m
		var me: Skater = m.skaters[tut.who]
		var pc: PlayerCam = game.split.cams[tut.who]
		var up := Vector3(0.0, 0.0, Rink.attack_sign(me.team))
		var want := Vector3.ZERO
		var press := {}   # buttons held this tick
		var tap := -1      # a button tapped this tick
		match tut.lesson:
			Tutorial.Lesson.SHOOTING:
				# A wrist shot and a slap from the spot, then skate in close and shoot again (the crosshair on the net).
				if lt_t >= 0.0:
					lt_t += DT
					if lt_t >= [0.45, 0.85, 0.45][mini(shots, 2)]:
						_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
						lt_t = -1.0
						shots += 1
				elif me.has_puck and tut._state == "":
					var net := Rink.target_goal(me.team)
					if shots >= 2 and net.distance_to(me.pos) > 6.5:
						want = (net - me.pos).normalized()
					elif _aim_at_net(m, me, pc, [1.0, -1.0, 0.9][mini(shots, 2)]):
						_pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
						lt_t = 0.0
			Tutorial.Lesson.PASSING:
				# The left stick at a teammate, A held a moment and let go (the next time at the other one).
				if lt_t < 0.0 and me.has_puck and tut._state == "":
					lt_t = 0.0
				if lt_t >= 0.0:
					var mate: Skater = m.skaters[int(tut.on_ice[shots % 2])]
					want = (mate.blade() - me.pos).normalized()
					lt_t += DT
					if lt_t < 0.1:
						press[JOY_BUTTON_A] = true
					elif lt_t > 0.15:
						lt_t = -1.0
						shots += 1
			Tutorial.Lesson.CHECKING:
				var d: Skater = m.skaters[tut._dummy]
				# (the stick check: at where the puck on his blade will be, #511)
				var to := (d.pos if tut.stage != 1 else m.puck.pos + d.vel * 0.1) - me.pos
				to.y = 0.0
				if tut.stage == 2:
					want = up
					if to.length() < 2.6 and me.has_puck and k % 20 == 0:
						tap = JOY_BUTTON_X
				else:
					want = (to if tut.stage != 1 or to.length() < 1.9 else to + d.forward() * 1.2).normalized()      # (from in front of him)
					if tut.stage == 0 and to.length() < 2.2 and k % 30 == 0:
						tap = JOY_BUTTON_LEFT_SHOULDER
					elif tut.stage == 1 and to.length() < 1.6 and me.poke_cd <= 0.0:
						tap = JOY_BUTTON_X
			Tutorial.Lesson.DEFENSE:
				var d: Skater = m.skaters[tut._dummy]
				match tut.stage:
					0:
						press[JOY_BUTTON_RIGHT_SHOULDER] = true
						want = -up * 0.35
					1:
						press[JOY_BUTTON_A] = true
					_:
						var to := m.puck.pos + (d.vel - me.vel) * 0.1 - me.pos   # (at where the puck on his blade will be, from where he will be: as Bot._stick_reaches)
						to.y = 0.0
						want = (to if to.length() < 1.9 else to + d.forward() * 1.2).normalized()
						if d.has_puck and to.length() < Match.poke_reach(me) and me.poke_cd <= 0.0:
							tap = JOY_BUTTON_X
			Tutorial.Lesson.FACEOFFS:
				if m.phase == Match.Phase.FACEOFF:
					if int(tut.have[0]) >= 1:
						want = -up   # (the second one back to the defender)
					if m.draw_land_t >= 0.05 and tapped != tut.moved:
						tap = JOY_BUTTON_X
						tapped = tut.moved   # (once a line-up)
		# The left stick as the person's camera sees the way they want to go.
		var axes := pc.ground_axes()
		_pad_axis(JOY_AXIS_LEFT_X, clampf(want.dot(axes[0]), -1.0, 1.0))
		_pad_axis(JOY_AXIS_LEFT_Y, clampf(-want.dot(axes[1]), -1.0, 1.0))
		for b in [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER]:
			var on := bool(press.get(b, false))
			if on != bool(held.get(b, false)):
				_pad_btn(b, on)
				held[b] = on
		if tap >= 0:
			_pad_btn(tap, true)
			_run(DT)
			_pad_btn(tap, false)
		_run(DT)
	_pad_axis(JOY_AXIS_LEFT_X, 0.0)
	_pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	for b in [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER]:
		_pad_btn(b, false)
	var all_done := range(1, 6).all(func(i: int) -> bool: return took.has(i))
	var slowest := 0.0
	for i in took:
		slowest = maxf(slowest, float(took[i]))
	_ok("tutorial: on the gamepad every lesson from Shooting to Faceoffs played to the end, one after another, each under a "
			+ "minute, then back on the lessons", all_done and slowest < 60.0 and game.mode == game.Mode.MENU
			and menus.screen == "tutorial", "seconds %s" % str(took))
	game.enter_menu()


## A Y press and release on the first gamepad, one shell tick each.
func _tap_y() -> void:
	_pad_y(true)
	game.step_tick(DT)
	_pad_y(false)
	game.step_tick(DT)


## A button of the first gamepad pressed and let go for real, one shell tick each (Controls reads it as from a pad).
## #529, #530, #531 on the join screen: who a stray key, an unplugged gamepad and a PC that dropped leave there. (Dropped in
## a match, over a real connection: tools/net_check.py.) Everything is put back as it was.
func _rejoin_checks(menus: Menus) -> void:
	var was: Array = game.joined
	var none: Array[Dictionary] = []
	game.joined = none if was.is_typed() else []
	game.join("pad0")
	var at := func(dev: String, t: float) -> Array:
		var pr := {dev: ["join"] as Array[String]}
		game.sure_joins(pr, t)
		return pr[dev]
	var stray: Array = at.call("kb1", 10.0)
	var hint: bool = menus._lobby_hint.visible and "again" in menus._lobby_hint.text
	var bounce: Array = at.call("kb1", 10.1)
	var late: Array = at.call("kb1", 20.0)
	var meant: Array = at.call("kb1", 21.0)
	var hint_off: bool = not menus._lobby_hint.visible
	_ok("a stray key beside a gamepad adds nobody and says how to join; pressed again on purpose it does (#531)",
			stray.is_empty() and hint and bounce.is_empty() and late.is_empty() and meant == ["join"] and hint_off,
			"first %s, bounce %s, too late %s, again %s; hint %s, gone after %s" % [stray, bounce, late, meant, hint, hint_off])
	game.mouse_press("spot12")
	var j0: Dictionary = game._person("pad0")
	_ok("a click on a spot moves the gamepad's person and adds nobody (#531)", game.joined.size() == 1 and int(j0.team) == 1
			and int(j0.spot) == 2, "%d joined, on %d %d" % [game.joined.size(), int(j0.team), int(j0.spot)])
	var twice := {"pad0": ["join"] as Array[String], "pad1": ["join"] as Array[String]}
	game.sure_joins(twice, 30.0)
	var alone := {"pad1": ["join"] as Array[String]}
	game.sure_joins(alone, 31.0)
	_ok("one gamepad shown twice is one person; a second gamepad joins at once (#530)", twice.pad0 == ["join"]
			and twice.pad1.is_empty() and alone.pad1 == ["join"], "%s, %s" % [twice, alone])
	game.join("net7:pad0")
	_press("net7:pad0", ["gone"])
	_ok("another PC's gamepad unplugged: its person goes (#530)", game._person("net7:pad0").is_empty() and game.joined.size() == 1, "")
	# A PC drops off the join screen and comes back as another connection, its gamepad under another number.
	var net: Net = game.net
	net.role = Net.Role.HOST   # (no socket: nothing is sent)
	net._peers = {7: {"ok": true, "build": {}, "kick": -1, "who": "max", "run": "a", "devs": ["kb1", "pad0"]}}
	net._hands["net7:pad0"] = -1.0
	game.join("net7:pad0")
	var np: Dictionary = game._person("net7:pad0")
	game._stand(np, 0, 1)
	np["picked"] = "monk"
	np["role"] = "monk"
	np["step"] = "ready"
	var tag: String = np.tag
	net._on_disconnected(7)
	var went: bool = game.joined.size() == 1
	net._peers[9] = {"ok": true, "build": {}, "kick": -1, "who": "max", "run": "a", "devs": ["kb1", "pad1"]}
	net._give_back(9)
	var bp: Dictionary = game._person("net9:pad1")
	_ok("a PC that dropped off the join screen gets its spot, class, side and tag back (#529)", went and not bp.is_empty()
			and int(bp.team) == 0 and int(bp.spot) == 1 and bp.role == "monk" and bp.tag == tag and bp.step == "ready"
			and float(bp.hand) == -1.0 and net.remote_hand("net9:pad1") == -1.0 and game.joined.size() == 2, str(bp))
	net._on_disconnected(9)
	game.join("net8:kb1")
	game._stand(game._person("net8:kb1"), 0, 1)
	net._peers[10] = {"ok": true, "build": {}, "kick": -1, "who": "max", "run": "b", "devs": ["kb1", "pad0"]}
	net._give_back(10)
	var bq: Dictionary = game._person("net10:pad0")
	var others: Array = game.joined.map(func(j: Dictionary) -> String: return "%d%d" % [int(j.team), int(j.spot)])
	_ok("... on another spot when somebody has theirs", not bq.is_empty() and int(bq.team) == 0 and int(bq.spot) != 1
			and others.count("%d%d" % [int(bq.team), int(bq.spot)]) == 1, "%s of %s" % [bq.get("spot"), others])
	net._on_disconnected(10, true)
	_ok("... and one that said goodbye keeps none", net._seats.is_empty() and game._person("net10:pad0").is_empty(), str(net._seats))
	net._peers.clear()
	net._hands.clear()
	net._skins.clear()
	net._presses.clear()
	net.role = Net.Role.OFF
	game.joined = was
	game._refresh_lobby()


func _tap_pad(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		game.step_tick(DT)


## A key pressed and let go for real, one shell tick each (Controls reads it as from kb1).
func _tap_key(k: Key) -> void:
	_key(k, true)
	game.step_tick(DT)
	_key(k, false)
	game.step_tick(DT)


## The puck put just in front of team 1's goal line, sliding in, last touched by team 0's first skater (as Net's
## --net-goal-at does): a goal on the next tick or two.
func _slide_in(m: Match) -> void:
	if m.puck.holder >= 0:
		m.skaters[m.puck.holder].has_puck = false
		m.puck.holder = -1
	var goal := Rink.target_goal(0)
	var s := signf(goal.z)
	m.puck.pos = Vector3(0.3, m.puck.rest_y(), goal.z - s * 0.03)
	m.puck.vel = Vector3(0.0, 0.0, s * 5.0)
	m.puck.in_goal = -1
	m.puck.last_touch = 0
	m.puck.last_team = 0
	m._last_by_team[0] = 0


## The scoreboard held (#295): the pad's Back and the keyboard's Tab, for real, in split screen: up while it is held, play
## going on under it, gone when let go; both at once stay up until the last lets go; its words are the box score; the
## views' crosshairs are away meanwhile. Then the pop-up points: in the earner's own view only, off the crosshair.
func _board_checks(m: Match, hud: Hud) -> void:
	game.step_tick(DT)
	for how in ["pad", "keyboard"]:
		var t0 := m.clock
		var at := m.skaters[2].pos
		_hold_board(how, true)
		game.step_tick(DT)
		var up := hud.board_up()
		var hairs_away: bool = game.split.hairs.values().all(func(h): return not (h as CrossHair).is_visible_in_tree())
		_run(0.5)
		game.step_frame(DT)
		var still: bool = hud.board_up() and game.mode == game.Mode.MATCH
		_hold_board(how, false)
		game.step_tick(DT)
		var gone := not hud.board_up()
		var back: bool = game.split.hairs.values().all(func(h): return (h as CrossHair).is_visible_in_tree())
		_ok("scoreboard: held on the %s (%s) it is up, play goes on, let go it is gone (#295)" % [how, "Back" if how == "pad" else "Tab"],
				up and still and gone and hairs_away and back and (m.clock < t0 or m.skaters[2].pos.distance_to(at) > 0.01),
				"up %s, still %s, gone %s; crosshairs away %s, back %s; clock %.2f to %.2f" % [up, still, gone, hairs_away, back, t0, m.clock])
	_hold_board("pad", true)
	game.step_tick(DT)
	_hold_board("keyboard", true)
	game.step_tick(DT)
	_hold_board("pad", false)
	game.step_tick(DT)
	var one_left := hud.board_up()
	m.box.add(4, BoxScore.KILLS, 1)
	game.step_tick(DT)
	game.step_frame(DT)
	var bad := _board_wrong(hud.board.state(), m)
	var popped: Array = game.split.hairs[4].pops.state()
	_hold_board("keyboard", false)
	game.step_tick(DT)
	_ok("scoreboard: two people hold it, it goes with the last; every count and score is the match's, in order, people's lines lit (#295)",
			one_left and not hud.board_up() and bad == "", bad)
	# The points popping up.
	for id in game.split.hairs:
		game.split.hairs[id].pops.clear()
	m.box.add(0, BoxScore.GOALS, 1)
	m.box.add(0, BoxScore.SHOTS, 1)
	m.box.add(0, BoxScore.ON_GOAL, 1)
	game.step_tick(DT)
	game.step_frame(DT)
	await process_frame
	game.step_frame(DT)
	var mine: Array = game.split.hairs[0].pops.state()
	var other: Array = game.split.hairs[4].pops.state()
	var hair: CrossHair = game.split.hairs[0]
	var mid := Rect2(hair.get_global_rect().get_center(), Vector2.ZERO).grow(30.0 * hair.pops.k)
	var off: bool = mine.all(func(p): return not (p[1] as Rect2).intersects(mid) and hair.get_global_rect().encloses(p[1]))
	_ok("points: a goal pops up in the scorer's own view, off the crosshair, and in nobody else's (#295)", popped.size() == 1
			and popped[0][0] == "+%d KILL" % BoxScore.POINTS["kills"] and mine.size() == 3 and mine[2][0] == "+%d GOAL" % BoxScore.POINTS["goals"]
			and other.is_empty() and off, "%s; the other %s" % [str(mine), str(other)])
	for i in int(PointPops.LIFE * 60.0) + 2:
		game.step_frame(DT)
	_ok("points: gone %.1f s later" % PointPops.LIFE, game.split.hairs[0].pops.state().is_empty())
	m.box.add(0, BoxScore.GOALS, -1)     # (made up: out again)
	m.box.add(0, BoxScore.SHOTS, -1)
	m.box.add(0, BoxScore.ON_GOAL, -1)
	m.box.add(4, BoxScore.KILLS, -1)
	game.step_tick(DT)


func _hold_board(how: String, down: bool) -> void:
	if how == "pad":
		_pad_btn(JOY_BUTTON_BACK, down)
	else:
		_key(KEY_TAB, down)


## What a board's words (ScoreBoard.state) get wrong about match `m` ("" when nothing).
func _board_wrong(st: Dictionary, m: Match) -> String:
	for t in 2:
		if String(st.teams[t][1]) != str(m.score[t]):
			return "team %d's goals say %s, %d" % [t, st.teams[t][1], m.score[t]]
		var ids := m.box.order(t)
		for i in 4:
			var id: int = ids[i]
			var row: Array = st.rows[t][i]
			var want := []
			for k in BoxScore.STATS.size():
				want.append("" if k == BoxScore.SAVES and id < 6 else str(m.box.count(id, k)))
			if row[1] != want or row[2] != str(m.box.points(id)):
				return "skater %d's line says %s %s, want %s %d" % [id, str(row[1]), row[2], str(want), m.box.points(id)]
			if bool(row[4]) != game.tags.has(id):
				return "skater %d lit %s" % [id, row[4]]
	return ""


## The final score's box score (#295): the match's own counts, adding up, one MVP on the winning side, and the buttons
## still walked to with the pad.
func _final_box_checks(m: Match, menus: Menus) -> void:
	game.step_frame(DT)
	var st := menus.over_board.state()
	var bad := _board_wrong(st, m)
	var stars := []
	for t in 2:
		for i in 4:
			if bool(st.rows[t][i][3]):
				stars.append(m.box.order(t)[i])
	var w := 0 if m.score[0] > m.score[1] else 1
	_ok("final score: the box score on it is the match's, the MVP the winners' best (#295)", bad == "" and m.box.wrong(m) == ""
			and stars == [m.box.mvp(w)] and m.box.order(w)[0] == stars[0], "%s %s; MVP %s" % [bad, m.box.wrong(m), str(stars)])
	await process_frame
	var at: Array[String] = [menus.state().focus]
	for b in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT]:
		await _tap_ui(b)
		at.append(menus.state().focus)
	_ok("final score: the D-pad walks the buttons in their row", at[0] == "rematch" and at[1] != "rematch" and at[2] == "rematch", ", ".join(at))


## Goal replays (#89, the owner: "for goals, add a brief replay with slow mo near the end"), two people in split
## screen: a frame drawn every tick.
func _replay_checks() -> void:
	game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "btn": -1, "hand": 0.0},
			{"device": "pad0", "team": 1, "role": "ranger", "tag": "P2", "btn": -1, "hand": 0.0}]
	game._start_match()
	var m: Match = game.m
	var rp: Replay = game.replay
	var vp: Viewport = game.get_viewport()
	_run(3.0)   # (#167: the countdown, the puck's fall and the draw)
	var seen: Array[Vector3] = []   # a bot's place after every tick (skater 1)
	for i in 300:
		game.step_tick(DT)
		game.step_frame(DT)
		seen.append(m.skaters[1].pos)
	_slide_in(m)
	var goal_i := -1
	for i in 30:
		game.step_tick(DT)
		game.step_frame(DT)
		seen.append(m.skaters[1].pos)
		if m.phase == Match.Phase.GOAL:
			goal_i = seen.size() - 1
			break
	_ok("replay: a goal (the puck slid in), its pause held for the replay", goal_i >= 0 and is_equal_approx(m.goal_hold,
			Replay.hold(rp.cheer)) and rp.pending and not rp.active, "goal %s, hold %.2f s (the pause %.2f s)" % [goal_i >= 0,
			m.goal_hold, Match.GOAL_TIME + m.goal_hold])
	# #434: the goal camera, full screen at once, eased in close on the scorer (skater 0) a second later.
	var gc: GoalCam = game.goal_cam
	var gc_on: bool = gc.active and game.split.replaying and vp.get_camera_3d() == gc and not game.hud.match_state().replay
	var gc_dist := -1.0
	var gc_dot := -1.0
	var waited := 0
	while not rp.active and waited < 400:
		game.step_tick(DT)
		waited += 1
		if rp.active:
			break   # (its first frame not drawn yet: the checks below see where it starts)
		game.step_frame(DT)
		if gc_dist < 0.0 and m.phase_t >= 1.0:
			var sp: Vector3 = game._draw[0].pos + Vector3(0.0, 0.9, 0.0)
			gc_dist = gc.global_position.distance_to(sp)
			gc_dot = (-gc.global_basis.z).dot((sp - gc.global_position).normalized())
			gc_on = gc_on and vp.get_camera_3d() == gc
	_ok("goal camera: full screen from the goal, in close on the scorer a second later (#434)", gc_on and gc_dist > 2.5
			and gc_dist < 6.0 and gc_dot > 0.97, "on %s, %.1f m from the scorer, looking %.3f at them" % [gc_on, gc_dist,
			gc_dot])
	var slide_len: float = game.skater_views[0].call("_clip_len", "celebrate_slide")
	_ok("goal camera: holds until the scorer's belly slide is over (#436)", m.skaters[0].cheer == Skater.CHEER_SLIDE
			and m.skaters[0].cheer_t >= slide_len, "%.2f s on the belly, the clip %.2f s" % [m.skaters[0].cheer_t, slide_len])
	var hs: Dictionary = game.hud.match_state()
	var first: Vector3 = game._draw[1].pos
	var want: Vector3 = seen[goal_i - roundi(Replay.BEFORE * 60.0)]
	_ok("replay: starts %.1f s into the goal's pause, full screen in split screen, REPLAY on the HUD" % Replay.lead(rp.cheer),
			rp.active and absf(m.phase_t - Replay.lead(rp.cheer)) < 0.05 and game.split.replaying and vp.get_camera_3d() == rp.cam
			and not vp.disable_3d and hs.replay and hs.replay_hint != "", "after %.2f s; camera %s; %s" % [m.phase_t,
			vp.get_camera_3d().name if vp.get_camera_3d() else "none", hs.replay_hint])
	_ok("replay: from %.1f s before the goal (a bot where it was then)" % Replay.BEFORE, rp.u <= -Replay.BEFORE + 0.01
			and first.distance_to(want) < 0.1, "at %.2f s, %.2f m from where it was" % [rp.u, first.distance_to(want)])
	var score: Array = [hs.score, hs.clock]
	var t := 0.0
	var slow_t := 0.0
	var speeds: Array[float] = []
	var puck_end := Vector3.ZERO
	var still := true
	var end_u := 0.0
	var end_pan := 0.0
	var end_cheer := -1.0
	var end_dist := -1.0
	var end_dot := -1.0
	while rp.active and t < 15.0:
		speeds.append(rp.speed)
		game.step_tick(DT)
		game.step_frame(DT)
		t += DT
		if rp.active:
			puck_end = game._draw_puck.pos
			if rp.u > Replay.SLOW_AT and rp.u < Replay.SLOW_END:
				slow_t += DT
			end_u = rp.u
			end_pan = rp.pan()
			end_cheer = game._draw[0].cheer_t
			var sp: Vector3 = game._draw[0].pos + Vector3(0.0, 0.9, 0.0)
			end_dist = rp.cam.global_position.distance_to(sp)
			end_dot = (-rp.cam.global_basis.z).dot((sp - rp.cam.global_position).normalized())
			var now: Dictionary = game.hud.match_state()
			still = still and [now.score, now.clock] == score
	var in_net := Rink.in_net(puck_end, Rink.target_goal(0))
	_ok("replay: runs on %.1f s after the goal, the puck still in the net" % Replay.after(rp.cheer), in_net and not rp.active
			and end_u >= Replay.after(rp.cheer) - 0.02, "at %.2f s; the drawn puck at (%.2f, %.2f, %.2f), in the net %s" % [end_u,
			puck_end.x, puck_end.y, puck_end.z, in_net])
	_ok("replay: ends panned to the scorer, in close (#434)", end_pan > 0.99 and end_dist > 2.5 and end_dist < 6.5
			and end_dot > 0.95, "panned %.2f, %.1f m from the scorer, looking %.3f at them" % [end_pan, end_dist, end_dot])
	_ok("replay: shows the belly slide to its end (#436)", end_cheer >= slide_len, "%.2f s on the belly at the end" % end_cheer)
	var slow_need := (Replay.SLOW_END - Replay.SLOW_AT) / Replay.SLOW
	_ok("replay: slows down as the puck goes in (%.1f s of play in %.1f s), full speed before and after" % [
			Replay.SLOW_END - Replay.SLOW_AT, slow_t], speeds.size() > 10 and is_equal_approx(speeds[0], 1.0)
			and speeds.min() < Replay.SLOW + 0.01 and is_equal_approx(speeds[-1], 1.0) and slow_t > slow_need * 0.9
			and absf(t - Replay.length(rp.cheer)) < 0.1, "%.2f s in all (%.2f s planned), speed %.2f at the start, %.2f slowest, %.2f at the end"
			% [t, Replay.length(rp.cheer), speeds[0], speeds.min(), speeds[-1]])
	_ok("replay: the score and the clock stand still meanwhile", still and m.phase == Match.Phase.GOAL, "%s" % str(score))
	var back: bool = not game.split.replaying and vp.disable_3d and not game.hud.match_state().replay
	var after := 0.0
	while m.phase == Match.Phase.GOAL and after < 3.0:
		game.step_tick(DT)
		game.step_frame(DT)
		after += DT
	_ok("replay: the views come back and the faceoff follows (%.2f s later)" % after, back and m.phase
			== Match.Phase.FACEOFF and after <= Replay.TAIL + 0.1, "views back %s, %s" % [back, Match.Phase.keys()[m.phase]])
	# A second goal: a key skips its replay, and (offline) the faceoff comes straight after.
	_run(3.5)   # (#167: past the draw, a person's centre not tapping: the old rule after DRAW_WAIT s)
	_slide_in(m)
	waited = 0
	while not rp.active and waited < 400:
		game.step_tick(DT)
		game.step_frame(DT)
		waited += 1
	var started := rp.active
	var knee_len: float = game.skater_views[0].call("_clip_len", "celebrate_knee")
	_ok("goal camera: holds until the scorer's fist pumps are over (#436)", rp.cheer == Skater.CHEER_KNEE
			and m.skaters[0].state_t >= knee_len and Replay.after(rp.cheer) >= knee_len, "%.2f s on the knee, the clip %.2f s" % [
			m.skaters[0].state_t, knee_len])
	_run(0.5)
	_tap_key(KEY_Q)
	var skipped: bool = started and not rp.active and not game.split.replaying and not game.hud.match_state().replay
	after = 0.0
	while m.phase == Match.Phase.GOAL and after < 10.0:
		game.step_tick(DT)
		after += DT
	_ok("replay: a button (Q) skips it, and the faceoff comes %.2f s later" % after, skipped and m.phase
			== Match.Phase.FACEOFF and after <= Replay.TAIL + 0.1 and m.score == [2, 0], "started %s, skipped %s, score %s"
			% [started, skipped, str(m.score)])
	# #300: the same skater's third goal: the hats, HAT TRICK!, a later replay without hats, hats again, then none.
	var hats: HatShower = game.hats
	var none_yet := hats != null and not hats.visible and hats.on_ice() == 0
	_run(3.5)
	_slide_in(m)
	var banners := []
	var air := 0
	waited = 0
	while not rp.active and waited < 400:
		game.step_tick(DT)
		game.step_frame(DT)
		game.hud.tick(DT)
		air = maxi(air, hats.flying())
		var bn := String(game.hud.match_state().banner)
		if bn != "" and not bn in banners:
			banners.append(bn)
		waited += 1
	_ok("hat trick: none for the first two goals, hats in the air for the third, GOAL! then HAT TRICK!", none_yet
			and m.goals_by == {0: 3} and air >= 40 and banners.has("HAT TRICK!") and banners.find("GOAL!") >= 0
			and banners.find("GOAL!") < banners.find("HAT TRICK!"), "%d in the air at once, banners %s" % [air, banners])
	_ok("hat trick: its replay waits for the hats, and shows none", rp.active and absf(m.phase_t - HatShower.lead(3, rp.cheer)) < 0.05
			and rp.u <= -Replay.BEFORE + 0.05 and not hats.visible and is_equal_approx(m.goal_hold, HatShower.hold(3, rp.cheer)),
			"after %.2f s from %.2f s, hold %.2f" % [m.phase_t, rp.u, m.goal_hold])
	_run(0.5)
	_tap_key(KEY_Q)
	game.step_frame(DT)
	var lie := hats.on_ice() if hats.visible else 0
	after = 0.0
	while m.phase == Match.Phase.GOAL and after < 10.0:
		game.step_tick(DT)
		game.step_frame(DT)
		after += DT
	_ok("hat trick: a skipped replay leaves a moment of the hats on the ice, none at the faceoff", lie > 60
			and m.phase == Match.Phase.FACEOFF and absf(after - HatShower.TAIL) < 0.1 and not hats.visible and hats.on_ice() == 0,
			"%d lying for %.2f s" % [lie, after])
	# Practice (#85, #87): a goal there, and G putting the puck back on the stick after it, start no replay.
	game.enter_menu()
	game.start_practice("kb1", "ranger")
	m = game.m
	_run(2.5)
	_slide_in(m)
	var scored := false
	var any_replay := false
	for i in 120:
		game.step_tick(DT)
		game.step_frame(DT)
		scored = scored or m.phase == Match.Phase.GOAL or m.score != [0, 0]
		any_replay = any_replay or rp.active or rp.pending
	_tap_key(KEY_G)
	for i in 120:
		game.step_tick(DT)
		game.step_frame(DT)
		any_replay = any_replay or rp.active or rp.pending
	_ok("hat trick: no hats in practice", game.hats == null)
	_ok("replay: none in practice, after a goal or G (puck back)", scored and not any_replay and m.goal_hold == 0.0
			and not game.split.replaying, "scored %s, a replay %s, hold %.2f" % [scored, any_replay, m.goal_hold])
	game.enter_menu()


## #533: the goalies' waterskins: a goal along the ice leaves them lying, a high one sends that net's flying, again in the
## replay; back on the net by the faceoff; and whatever the shot it comes down clear of the cage, inside the boards.
func _waterskin_checks(mo: ArenaMoments) -> void:
	game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "btn": -1, "hand": 0.0}]
	game._start_match()
	var m: Match = game.m
	var rp: Replay = game.replay
	var far := 1 if Rink.target_goal(0).z > 0.0 else 0
	for high in [false, true]:
		_run(3.0)
		var was := [mo.skins[0]._skin.transform, mo.skins[1]._skin.transform]
		_slide_in(m)
		if high:
			m.puck.pos.y = 1.2
		var top := [0.0, 0.0]
		var again := 0.0
		var before := true
		var t := 0.0
		while t < 0.5 or (m.phase == Match.Phase.GOAL and t < 25.0):
			game.step_tick(DT)
			game.step_frame(DT)
			t += DT
			if rp.active:
				again = maxf(again, mo.skins[far].up)
				before = before and (rp.u > 0.0 or mo.skins[far]._skin.transform == was[far])
			else:
				for i in 2:
					top[i] = maxf(top[i], mo.skins[i].up)
		_run(0.1)
		var home: bool = mo.skins[0]._skin.transform == was[0] and mo.skins[1]._skin.transform == was[1]
		_ok("waterskin: %s (#533)" % ("a high goal sends it flying, live and in the replay, and it is back by the faceoff" if high
				else "a goal along the ice leaves both on their nets"), home and before and top[1 - far] < 2.0
				and (top[far] > 4.0 and again > 4.0 if high else top[far] < 2.0 and again < 2.0),
				"up %.1f m live, %.1f m in the replay, the other's %.1f, home %s" % [top[far], again, top[1 - far], home])
	game.enter_menu()
	var wrong := ""
	for sd in [-1.0, 1.0]:
		var w := WaterSkin.new(sd)
		for v in [2.0, 12.0, 20.0, 30.0, 60.0]:
			for x in [-1.4, 0.0, 1.4]:
				w.fly(Vector3(x, 1.4, sd * (Rink.GOAL_Z + 1.0)), v, 0.05)
				for k in 300:
					w.sync(DT, true)
					var c := w._skin.transform * WaterSkin.MIDDLE
					var out := absf(c.z) - Rink.GOAL_Z
					if (w.up < Rink.NET_H and out < Rink.NET_DEPTH + 0.3) or out > Rink.HALF_L - Rink.GOAL_Z - 0.45 or w.up < 0.1:
						wrong = "net %.0f, %.0f m/s at x %.1f: (%.2f, %.2f, %.2f) after %.2f s" % [sd, v, x, c.x, c.y, out, k * DT]
		w.fly(Vector3(1.0, 1.4, sd * (Rink.GOAL_Z + 1.0)), 20.0, 0.05)     # (the pause over at once: a drill, a lost snapshot)
		var high_up := 0.0
		var aloft := 0
		while w.t >= 0.0 and aloft < 600:
			w.sync(DT, false)
			high_up = maxf(high_up, w.up)
			aloft += 1
		if high_up < 4.0 or aloft >= 600 or w.t >= 0.0:
			wrong = "cut short: up %.1f m, home after %d ticks" % [high_up, aloft]
		w.free()
	_ok("waterskin: it comes down behind the cage and inside the boards, whatever the shot", wrong == "", wrong)


## #485: a goal's answer from the net and the arena, an overtime winner called as one, the celebration cut short, the last
## look on the ice before the score, the biggest hits hanging an instant.
func _moment_checks() -> void:
	var hud: Hud = game.hud
	var mo: ArenaMoments = game.moments
	var arena_was: int = int(Settings.val("arena"))
	for a in 3:
		Settings.put("arena", a + 1)
		game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "btn": -1, "hand": 0.0}]
		game._start_match()
		var m: Match = game.m
		var rp: Replay = game.replay
		_run(3.0)
		var net := game.rink_view.get_node("NettingPlus" if Rink.target_goal(0).z > 0.0 else "NettingMinus") as MeshInstance3D
		var rest: PackedVector3Array = net.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var lamps: Array = game.rink_view.find_children("*", "OmniLight3D", false, false).map(func(l): return [l.light_energy, l.light_color])
		_slide_in(m)
		var top := 0.0
		var out := 0.0
		var flares := false
		var hint := [false, false]
		for i in 78:
			game.step_tick(DT)
			game.step_frame(DT)
			top = maxf(top, mo.level)
			out = maxf(out, mo.give)
			flares = flares or (game.rink_view._flares != null and game.rink_view._flares.visible)
			if m.phase_t > 0.3 and m.phase_t < 1.1:
				hint[0] = hint[0] or hud.match_state().replay_hint != ""
		_ok("moments: %s: the net gives where the puck went in, the arena answers in full (#485)" % _arena_kind(), top > 0.95 and top < 1.05
				and out > 0.2 and out < 0.7 and flares == (a < 2) and mo.team == 0, "level %.2f, the net %.2f m, flares %s" % [top, out, flares])
		if a == 0:   # the celebration cut short: a button too soon does nothing, a later one is the replay at once
			hint[1] = hud.match_state().replay_hint != ""
			_tap_key(KEY_Q)
			var at := m.phase_t
			game.step_frame(DT)
			var cut: bool = rp.active
			var t := 0.0
			while rp.active and t < 15.0:
				game.step_tick(DT)
				game.step_frame(DT)
				t += DT
			var after := 0.0
			while m.phase == Match.Phase.GOAL and after < 8.0:
				game.step_tick(DT)
				game.step_frame(DT)
				after += DT
			_ok("celebration: a button after %.1f s goes on to the replay, all of it, and the faceoff right after it (#485)" % game.CHEER_LEAST,
					cut and hint == [false, true] and at < 1.5 and absf(t - Replay.length(rp.cheer)) < 0.15 and after <= Replay.TAIL + 0.1
					and m.phase == Match.Phase.FACEOFF, "at %.2f s, %.2f s of replay, %.2f s after it, hint %s" % [at, t, after, str(hint)])
		else:
			while m.phase == Match.Phase.GOAL and m.phase_t < 20.0:
				game.step_tick(DT)
				game.step_frame(DT)
		game.step_frame(DT)
		var early := mo.level
		_run(0.5)
		var now: Array = game.rink_view.find_children("*", "OmniLight3D", false, false).map(func(l): return [l.light_energy, l.light_color])
		_ok("moments: %s: all as it was by the faceoff" % _arena_kind(), m.phase == Match.Phase.FACEOFF and early < 0.05 and mo.level == 0.0
				and now == lamps and net.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == rest
				and (game.rink_view._flares == null or not game.rink_view._flares.visible), "%.2f as it began" % early)
		game.enter_menu()
	Settings.put("arena", arena_was)
	_waterskin_checks(mo)
	# An overtime winner.
	game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "btn": -1, "hand": 0.0}]
	game._start_match()
	var m: Match = game.m
	_run(3.0)
	m.clock = 0.0
	m.overtime = true
	game._last_ot = true
	_slide_in(m)
	var said := {}
	var peak := 0.0
	var replayed := false
	var looked := false
	var k := 0
	while game.mode == game.Mode.MATCH and k < 60 * 30:
		game.step_tick(DT)
		game.step_frame(DT)
		said[hud.match_state().banner] = true
		peak = maxf(peak, mo.level)
		replayed = replayed or game.replay.active
		looked = looked or game.ending != null
		k += 1
	_ok("overtime: OVERTIME WINNER, the arena louder, the celebration and the replay, then the score (#485)", said.has("OVERTIME WINNER")
			and not said.has("GOAL!") and peak > 1.4 and replayed and not looked and game.mode == game.Mode.OVER and m.score == [1, 0],
			"%s, level %.2f, replay %s" % [str(said.keys()), peak, replayed])
	game.enter_menu()
	# The last look: on time, by a button, by pause; two people, then bots only.
	for way in ["time", "button", "pause", "bots"]:
		game.joined = [] if way == "bots" else [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "btn": -1, "hand": 0.0},
				{"device": "pad0", "team": 1, "role": "heavy", "tag": "P2", "btn": -1, "hand": 0.0}]
		game._start_match()
		m = game.m
		_run(3.5)
		m.score = [2, 1]
		m.clock = 0.01
		game.step_tick(DT)
		game.step_tick(DT)
		var end: Ending = game.ending
		if end == null:
			_ok("ending: %s: begins at the horn" % way, false, "%s %s" % [m.phase, game.mode])
			continue
		var still := str(NetSnap.grab(m))
		var says: String = hud.match_state().banner
		var t := 0.0
		if way == "button":
			_tap_key(KEY_Q)        # (too soon)
		while game.mode == game.Mode.MATCH and t < 6.0:
			if way == "button" and t > 1.0:
				_tap_key(KEY_Q)
			elif way == "pause" and t > 1.0:
				_tap_key(KEY_ESCAPE)
			else:
				game.step_tick(DT)
			game.step_frame(DT)
			t += DT
		var up := range(3).filter(func(i): return end.m.skaters[i].state == Skater.State.CELEBRATE).size()
		var glum := range(3, 6).filter(func(i): return end.m.skaters[i].state != Skater.State.CELEBRATE).size()
		var bowed := []
		for i in end._set:
			var most := 0.0
			for b in end._set[i].bones:
				most = maxf(most, (end._set[i].bones[b][0] as Quaternion).angle_to(end._set[i].bones[b][1]))
			if most > 0.25:
				bowed.append(i)
		var seen := true
		for id in end.cams:
			var pc: Camera3D = game.split.cams[id]
			var to: Vector3 = game._draw[id].pos + Vector3(0, 0.9, 0) - pc.global_position
			seen = seen and (t < 1.5 or (to.length() < 6.5 and (-pc.global_basis.z).dot(to.normalized()) > 0.9))
		if way == "bots":
			seen = game.split.replaying and game.get_viewport().get_camera_3d() == end.wide
		_ok("ending: %s: who won, over the ice; the winners cheer, the losers' heads hang; then the score, nothing of the match changed (#485)" % way,
				game.mode == game.Mode.OVER and game.menus.screen == "over" and says != "" and says.contains("WIN") and up == 3 and glum == 3
				and range(3, 6).all(func(i): return i in bowed) and seen and str(NetSnap.grab(m)) == still and mo.team == 0
				and (absf(t - Ending.SECS) < 0.1 if way in ["time", "bots"] else (t > 0.9 and t < 1.2)),
				"%s, %.2f s, %d up, %d glum, bowed %s, seen %s" % [says, t, up, glum, str(bowed), seen])
		_run(1.0)
		_ok("ending: %s: the ice stands still behind the score" % way, end.t < 3.4 and game.mode == game.Mode.OVER and game.ending == end)
		game.enter_menu()
		_ok("ending: %s: gone with the match" % way, game.ending == null and not game.split.replaying)
	# The biggest hits: the two bodies hang, only as drawn; not far from the person, not with the setting off.
	game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "btn": -1, "hand": 0.0}]
	game._start_match()
	m = game.m
	_run(3.5)
	var me: int = game.humans.keys()[0]
	var hs: HitStop = game.hit_stop
	var got := []
	var alpha_was: float = game.fixed_alpha
	game.fixed_alpha = 1.0   # (every drawn frame exactly at its tick)
	for how in ["near", "small", "far", "off"]:
		var a: Skater = m.skaters[4]
		var b: Skater = m.skaters[5]
		m.skaters[me].pos = Vector3(0, 0, 0)
		a.pos = Vector3(0, 0, 3.0 if how != "far" else 22.0)
		b.pos = a.pos + Vector3(0.9, 0, 0)
		a.vel = Vector3(8, 0, 0)
		b.vel = Vector3(8, 0, 0)
		game._mark_prev()
		game.step_frame(DT)
		var x0: float = game.skater_views[5].position.x
		Settings.put("hit_stop", how != "off")
		game._on_event({"kind": "check", "who": 4, "target": 5, "down": true, "tier": "down", "throw": 0.3 if how == "small" else 0.9})
		var lag := 0.0
		var hung := 0
		for i in 12:
			game.step_tick(DT)
			game.step_frame(DT)
			lag = maxf(lag, absf(game._draw[5].pos.x - game.skater_views[5].position.x))
			hung += 1 if absf(game.skater_views[5].position.x - x0) < 0.0001 else 0
		got.append([how, hung, snappedf(lag, 0.01), hs.held.is_empty()])
	Settings.put("hit_stop", true)
	game.fixed_alpha = alpha_was
	_ok("hit-stop: a throw near a person hangs its two bodies about 4 frames, as drawn only, then they have caught up (#485)", got[0][1] in [3, 4]
			and got[0][2] > 0.1 and got[0][3], str(got[0]))
	_ok("hit-stop: not for one far off, or with Freeze on big hits off", got.slice(2).all(func(g): return g[1] == 0 and g[2] < 0.001), str(got.slice(2)))
	_ok("hit-stop: an ordinary BIG HIT! hangs them about 2 frames, and they have caught up (#572)", got[1][1] in [1, 2, 3] and got[1][1] < got[0][1]
			and got[1][2] > 0.1 and got[1][3], str(got[1]))
	game.enter_menu()


## Game feel (#570): a kick never moves what the crosshair is on, and is the same at any frame rate; a light check is felt by
## the two in it, a shot by the one who shot; a taken puck comes onto the blade instead of being there, a shot leaves at
## once; the brakes tapped twice don't throw the head.
func _feel_checks() -> void:
	var ends := []
	var moved := 0.0
	var tip := 0.0
	for hz in [60, 165]:
		for way in ["kick", "punch", "goalie"]:
			var cams := [PlayerCam.new(), PlayerCam.new()]
			for c: PlayerCam in cams:
				root.add_child(c)
				c.goalie_team = 0 if way == "goalie" else -1
				c.set_look(0.4, -0.2)
				c.follow(Vector3(2, 0, 3), Vector3.ZERO, 0.0)
			if way == "punch":
				cams[1].punch(0.5)
			else:
				cams[1].kick(0.7)
			for i in hz / 10:
				for c: PlayerCam in cams:
					c.follow(Vector3(2, 0, 3), Vector3.ZERO, 1.0 / hz)
				var eye: Vector3 = cams[1].global_position - cams[0].global_position
				moved = maxf(moved, cams[0].aim_from().distance_to(cams[1].aim_from()) + cams[0].aim_dir().distance_to(cams[1].aim_dir())
						+ eye.cross(cams[0].aim_dir()).length() + (-cams[0].global_basis.z).distance_to(-cams[1].global_basis.z))
				tip = maxf(tip, rad_to_deg(cams[0].global_basis.x.angle_to(cams[1].global_basis.x)))
			for c: PlayerCam in cams:
				c.follow(Vector3(2, 0, 3), Vector3.ZERO, 0.1 - float(hz / 10) / hz)
			ends.append([cams[1]._tip.x, cams[1]._push.x])
			for c: PlayerCam in cams:
				c.follow(Vector3(2, 0, 3), Vector3.ZERO, 0.5)
				c.queue_free()
			moved = maxf(moved, absf(cams[1]._tip.x) + absf(cams[1]._push.x))
	var same := range(3).all(func(i): return absf(ends[i][0] - ends[i + 3][0]) < 0.0001 and absf(ends[i][1] - ends[i + 3][1]) < 0.0001)
	_ok("feel: a kick tips the picture about the crosshair; what it is on, and the aim, stay put; the same at 60 and 165 a second (#570)",
			moved < 0.0005 and tip > 1.0 and tip < 2.0 and same, "off %.5f, tip %.2f deg, %s" % [moved, tip, str(ends)])

	game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "btn": -1, "hand": 0.0}]
	game._start_match()
	_run(3.5)
	var me: int = game.humans.keys()[0]
	var pc: PlayerCam = game.split.cams[me]
	var m: Match = game.m
	var right := pc.ground_axes()[0]
	var felt := []
	for side in [1.0, -1.0]:
		pc._tip = Vector2.ZERO
		m.skaters[4].pos = m.skaters[me].pos - right * side
		game._on_event({"kind": "check", "who": 4, "target": me, "down": false, "tier": "stumble", "force": 5.0})
		felt.append(pc._tip.y)
	pc._tip = Vector2.ZERO
	pc._push = Vector2.ZERO
	game._on_event({"kind": "shot", "who": 4, "type": Match.SLAP, "power": 1.0})
	var others := pc._push.y
	var own := []
	for how in [Match.SNAP, Match.WRIST, Match.SLAP]:
		pc._push = Vector2.ZERO
		game._on_event({"kind": "shot", "who": me, "type": how, "power": 1.0})
		own.append(pc._push.y)
	_ok("feel: a check that leaves him up tips his picture the way it drives him; his own shot pushes it in, nobody else's (#570)",
			felt[0] < 0.0 and felt[1] > 0.0 and others == 0.0 and own.all(func(v: float) -> bool: return v < 0.0), "%s, %s, %s" % [str(felt), others, str(own)])
	game.enter_menu()

	var pv := PuckView.new()
	root.add_child(pv)
	var p := Puck.new()
	p.holder = -1
	p.pos = Vector3(0.8, Rink.PUCK_H * 0.5, 0.0)
	PuckView.carry_shift = Vector3.ZERO
	pv.sync(p, DT)
	p.holder = 0
	p.pos.x = 0.0
	var at := [0.8]
	for i in 7:
		pv.sync(p, DT)
		at.append(pv.position.x)
	p.holder = -1
	p.pos.x = 5.0
	pv.sync(p, DT)
	var steps := range(1, at.size()).map(func(i): return at[i - 1] - at[i])
	_ok("feel: a taken puck comes onto the blade within 0.1 s, never back; let go, it is at once where it is (#570)",
			steps.max() < 0.3 and steps.min() >= 0.0 and at[-1] < 0.0001 and pv.position.x == 5.0, str(at))
	pv.queue_free()

	var jump := 0.0
	var mm := Match.new()
	mm.phase = Match.Phase.PLAY
	var s: Skater = mm.skaters[1]
	var v := SkaterView.new()
	root.add_child(v)
	v.setup("realm_ranger", 0, Color.RED)
	var head := v._skel.find_bone("Head")
	var h0 := Vector3.ZERO
	s.facing = 0.0
	s.vel = Vector3.ZERO
	for i in 60:
		if i in [5, 31]:
			s.set_state(Skater.State.STOP)
		elif i == 26:
			s.set_state(Skater.State.SKATE)
		v.sync(s, DT)
		s.state_t += DT
		var h := (v._skel.global_transform * v._skel.get_bone_global_pose(head)).origin
		if i > 5:
			jump = maxf(jump, h.distance_to(h0))
		h0 = h
	_ok("feel: the brakes tapped again while he comes out of them: no jump of his head (30 cm before) (#570)", jump < 0.13, "%.3f m" % jump)
	v.queue_free()


## The skaters' stick sides, team 0's three then team 1's (+1 right, -1 left).
func _sides(m: Match) -> Array:
	var out := []
	for i in 6:
		out.append(m.skaters[i].stick_side)
	return out


## A join screen card as a line for the log: "P1 Shoots: LEFT [H]".
func _card_text(card: Dictionary) -> String:
	return "%s %s%s" % [card.who, card.hand if card.hand != "" else "-", (" [%s]" % card.key) if card.key != "" else ""]


## #57: practice's controls in two columns down the left and right edges, vertically centred, inside the screen, not on
## each other, the score panel (the drill's shot count is its clock) or the crosshair with its meter and stamina; every
## control listed once; the gamepad's buttons for a gamepad.
func _practice_sides(hud: Hud) -> void:
	await process_frame   # the columns' layout settles
	var view: Rect2 = root.get_visible_rect()
	var st: Dictionary = hud.match_state()
	var sides: Array = st.sides
	var l: Rect2 = sides[0]
	var r: Rect2 = sides[1]
	var marks: Rect2 = game.split.single_marks()
	var pieces: Dictionary = hud.piece_rects()
	var clear := not l.intersects(r) and not marks.intersects(l) and not marks.intersects(r) and marks.size.x > 0.0
	for k in pieces:
		if (pieces[k] as Rect2).intersects(l) or (pieces[k] as Rect2).intersects(r):
			clear = false
	var inside := view.encloses(l) and view.encloses(r) and l.size.y > 100.0 and r.size.y > 100.0
	var edges := l.position.x < view.size.x * 0.05 and r.end.x > view.size.x * 0.95 and l.end.x < view.size.x * 0.3 \
			and r.position.x > view.size.x * 0.7
	var centred := absf(l.get_center().y - view.get_center().y) < 2.0 and absf(r.get_center().y - view.get_center().y) < 2.0
	var lines: Array = st.side_lines
	var names := []
	for side in lines:
		for line in side:
			names.append(String(line).get_slice(": ", 1))
	# Every row once; the class ability's row by the skater's own ability's name, or left out without one (#62).
	var ability: String = game.m.skaters[game.humans.keys()[0]].ability()
	var ab_name := UiText.ability_name(ability)
	var every := names.size() == UiText.CONTROLS.size() + UiText.PRACTICE_CONTROLS.size() - (0 if ab_name != "" else 1)
	for row in UiText.CONTROLS + UiText.PRACTICE_CONTROLS:
		var want_name: String = ab_name if row[0] == UiText.ABILITY_ROW else UiText.practice_words(String(row[0]))
		if want_name != "" and names.count(want_name) != 1:
			every = false
	_ok("practice: controls in two columns down the edges, centred, inside the screen, clear of each other and the HUD",
			st.strip and inside and edges and centred and clear and every,
			"%s; left %s, right %s, screen %s, crosshair %s, HUD %s; left %s; right %s" % ["pad" if st.pad else "keyboard", l, r,
			view.size, marks, pieces, lines[0], lines[1]])
	# The other kind of device: its own buttons, still inside and clear.
	var was_pad: bool = st.pad
	hud.begin(game.m.factions, true, "kb1" if was_pad else "pad0", ability)
	await process_frame
	var st2: Dictionary = hud.match_state()
	var other: Array = st2.side_lines
	var fits := true
	for rect in st2.sides:
		if not view.encloses(rect) or (rect as Rect2).intersects(marks):
			fits = false
	var want := ["Space: Pass (hold) / Block", "Shift: Sprint"] if was_pad else ["A: Pass (hold) / Block", "RT: Sprint"]
	_ok("practice: the columns follow the device (keyboard / gamepad buttons)", st2.pad != was_pad and fits
			and want[0] in other[0] and want[1] in other[0],
			"left %s; right %s" % [other[0], other[1]])
	hud.begin(game.m.factions, true, "pad0" if was_pad else "kb1", ability)


## #75: "change LB to body check"; #77: "X becomes stick check. when you click x, use RS input to move the stick in that
## direction." In practice, the person's real buttons: with the puck X / right mouse dekes and LB / E does nothing;
## without it X / right mouse is the stick check, which since #294 goes where the left stick points (the pad: pushed right;
## the keyboard: A held, left) at once, the camera free meanwhile; RB does nothing now; LB / E throws a body check (CHECK).
## Then the other device's buttons, read for real by its Controls: LB / E the body check, X / right mouse the stick, RB
## nothing.
func _body_stick_buttons() -> void:
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	var dev: String = game.humans[me]
	var pad := dev.begins_with("pad")
	var pc: PlayerCam = game.split.cams[me]
	var kb: Controls = game.controls["kb1"]
	var body_btn := JOY_BUTTON_LEFT_SHOULDER
	var x_btn := JOY_BUTTON_X
	var rb_btn := JOY_BUTTON_RIGHT_SHOULDER
	# Right mouse counts only while the mouse is captured, as in a match; headless Godot can't capture it.
	kb.captured_for_tests = true
	var was_cam := pc.puck_cam
	pc.puck_cam = false   # (the puck cam would turn it by itself)
	_run(1.0)
	if not s.has_puck:
		m.give_puck(s)
	s.cooldown = 0.0
	_press_real(pad, true, body_btn, KEY_E, MOUSE_BUTTON_NONE)
	var no_body := s.state == Skater.State.SKATE and s.has_puck
	_press_real(pad, false, body_btn, KEY_E, MOUSE_BUTTON_NONE)
	_run(0.3)
	_press_real(pad, true, x_btn, KEY_NONE, MOUSE_BUTTON_RIGHT)
	var deke := s.state == Skater.State.DEKE and s.has_puck
	_press_real(pad, false, x_btn, KEY_NONE, MOUSE_BUTTON_RIGHT)
	_run(1.0)
	# The puck away out of reach, then the stick check with the left stick pushed right (the pad) or A held (the keyboard,
	# left), #294: it goes that way at once, and the right stick / the mouse turns the camera meanwhile.
	s.has_puck = false
	m.puck.holder = -1
	m.puck.pos = Vector3(s.pos.x, 0.0, -s.pos.z * 0.5 if absf(s.pos.z) > 8.0 else s.pos.z + 12.0 * signf(-s.pos.z + 0.01))
	m.puck.vel = Vector3.ZERO
	s.vel = Vector3.ZERO
	_run(0.5)
	var yaw0 := pc.yaw
	var ax: Array = pc.ground_axes()
	var side: Vector3 = (ax[0] as Vector3) * (1.0 if pad else -1.0)
	if pad:
		_pad_axis(JOY_AXIS_LEFT_X, 1.0)
	else:
		_key(KEY_A, true)
	_press_real(pad, true, x_btn, KEY_NONE, MOUSE_BUTTON_RIGHT)
	var went := s.state == Skater.State.STICK
	var aimed := s.stick_dir.dot(side)
	if pad:
		_pad_axis(JOY_AXIS_LEFT_X, 0.0)
		_pad_axis(JOY_AXIS_RIGHT_X, 1.0)
	else:
		_key(KEY_A, false)
	var turned := 0.0
	for i in 40:
		game.step_tick(DT)
		if s.state != Skater.State.STICK:
			break
		if not pad:
			kb.add_mouse(Vector2(-6.0, 0.0))
		game.step_frame(DT)
		turned = maxf(turned, absf(angle_difference(yaw0, pc.yaw)))
	_press_real(pad, false, x_btn, KEY_NONE, MOUSE_BUTTON_RIGHT)
	if pad:
		_pad_axis(JOY_AXIS_RIGHT_X, 0.0)
	_run(1.5)
	var rb := true
	if pad:
		_press_real(pad, true, rb_btn, KEY_NONE, MOUSE_BUTTON_NONE)
		rb = s.state == Skater.State.SKATE
		_press_real(pad, false, rb_btn, KEY_NONE, MOUSE_BUTTON_NONE)
		_run(0.5)
	_press_real(pad, true, body_btn, KEY_E, MOUSE_BUTTON_NONE)
	var hit := s.state == Skater.State.CHECK
	_press_real(pad, false, body_btn, KEY_E, MOUSE_BUTTON_NONE)
	_ok("practice (%s): with the puck LB does nothing and X dekes; without it X is the stick check, %s, the camera free; %sLB throws a body check"
			% ["gamepad LB / X / RB" if pad else "keyboard E / right mouse", "right with the left stick" if pad else "left with A",
			"RB does nothing, " if pad else ""], no_body and deke and went and aimed > 0.99 and turned > 0.05 and rb and hit,
			"LB with the puck did nothing %s, deke %s, stick check %s aimed %.2f, camera turned %.3f rad meanwhile; RB nothing %s, body check %s"
			% [no_body, deke, went, aimed, turned, rb, hit])
	pc.puck_cam = was_cam
	# The other device, through its own Controls.
	var other: Controls = game.controls["kb1" if pad else "pad0"]
	var got := []
	for which in ["body", "x", "rb"]:
		if pad and which == "rb":
			continue        # (the keyboard has no RB)
		var it := Intent.new()
		other.presses()
		if pad:   # the other is the keyboard
			if which == "body":
				_key(KEY_E, true)
			else:
				_mouse(MOUSE_BUTTON_RIGHT, true)
		else:
			_pad_btn({"body": JOY_BUTTON_LEFT_SHOULDER, "x": JOY_BUTTON_X, "rb": JOY_BUTTON_RIGHT_SHOULDER}[which], true)
		other.fill(it, other.presses(), Vector3.RIGHT, Vector3.FORWARD)
		got.append("%s: body %s check %s" % [which, it.body, it.check])
		_key(KEY_E, false)
		_mouse(MOUSE_BUTTON_RIGHT, false)
		_pad_btn(JOY_BUTTON_LEFT_SHOULDER, false)
		_pad_btn(JOY_BUTTON_X, false)
		_pad_btn(JOY_BUTTON_RIGHT_SHOULDER, false)
		other.presses()
	var want := ["body: body true check false", "x: body false check true"]
	if not pad:
		want.append("rb: body false check false")
	_ok("the %s's buttons: %s" % ["keyboard" if pad else "gamepad", "E the body check, right mouse the stick" if pad else
			"LB the body check, X the stick, RB nothing"], got == want, ", ".join(got))
	kb.captured_for_tests = false


## Practice's puck back (#85, the owner: "in practice tool, pressing select brings the puck back to you"): with the
## puck in the far goalie's glove, then loose down the ice, the person's own button (the gamepad's Back, or G) puts it
## on their stick where they stand, and the game isn't paused; Back is no pause in practice, Start and Esc still are.
func _puck_back() -> void:
	var m: Match = game.m
	var me: int = game.humans.keys()[0]
	var s: Skater = m.skaters[me]
	var dev: String = game.humans[me]
	var pad := dev.begins_with("pad")
	_run(0.5)
	var got := []
	for k in 2:
		# 0: in the far goalie's glove; 1: loose down the ice.
		s.has_puck = false
		m.puck.holder = -1
		if k == 0:
			var g := m.goalie(1 - s.team)
			m.give_puck(g)
		else:
			m.puck.pos = Vector3(-s.pos.x * 0.5 + 3.0, Rink.PUCK_H * 0.5, -s.pos.z * 0.5 + 9.0)
			m.puck.vel = Vector3(0.0, 0.0, 4.0)
		s.no_pick = 0.5
		_run(0.2)
		var at := s.pos
		var far := m.puck.pos.distance_to(at)
		var use_pad := pad
		if use_pad:
			game.controls["pad0"].presses()   # (whatever the pad held before is spent)
			_tap_pad(JOY_BUTTON_BACK)
		else:
			_tap_key(KEY_G)
		got.append("%s %s: %.1f m away, then puck %s %.2f m from the blade, mode %s" % [["glove", "loose"][k],
				"Back" if use_pad else "G", far, s.has_puck, m.puck.pos.distance_to(m.blade_spot(s)),
				["menu", "lobby", "match", "pause", "over"][game.mode]])
		if not (s.has_puck and m.puck.holder == me and far > 5.0 and game.mode == game.Mode.MATCH
				and m.phase == Match.Phase.PLAY and m.puck.pos.distance_to(m.blade_spot(s)) < 0.3):
			got.append("FAILED")
	var back_is_puck: bool = not (game.controls["pad0"] as Controls).back_pauses
	_ok("practice: the puck back (#85) on the %s's %s: out of the goalie's glove and from down the ice onto the stick, "
			% ["gamepad" if pad else "keyboard", "Back" if pad else "G"] + "no pause",
			not "FAILED" in got and back_is_puck, "; ".join(got))
	# Start (the pad) and Esc (the keyboard) still pause practice.
	if pad:
		_tap_pad(JOY_BUTTON_START)
	else:
		_tap_key(KEY_ESCAPE)
	var paused: bool = game.mode == game.Mode.PAUSE
	game.resume()
	game.step_tick(DT)
	_ok("practice: %s still pauses (#85)" % ("Start" if pad else "Esc"), paused)


## One of the practice person's buttons, pressed (down) or let go, for real, and a shell tick.
func _press_real(pad: bool, down: bool, btn: JoyButton, key: Key, mb: MouseButton) -> void:
	if pad:
		_pad_btn(btn, down)
	elif key != KEY_NONE:
		_key(key, down)
	else:
		_mouse(mb, down)
	game.step_tick(DT)


func _pad_btn(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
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


## #44 in practice (the keyboard's person picked left on the join screen): the Shoots row shows it; for a person who
## never picked it follows the class card in focus (its usual side); H for real switches it, the row steps it back.
func _practice_hand_checks(menus: Menus) -> void:
	var picked: String = menus.state().practice_hand
	Settings.hands.erase("kb1")   # (as if never picked)
	var usual := []
	for role in ["heavy", "ranger", "rogue"]:
		(menus._buttons["practice_" + role] as Button).grab_focus()
		usual.append(menus.state().practice_hand)
	Settings.set_hand("kb1", -1.0)
	(menus._buttons["practice_heavy"] as Button).grab_focus()
	var back: String = menus.state().practice_hand
	_ok("practice: the Shoots row shows the person's pick, else the class card's usual side", picked == "Left"
			and usual == ["Right", "Right", "Right"] and back == "Left" and menus.last_dev == "kb1",
			"picked %s; never picked: Barbarian / Ranger / Rogue %s; picked again, on the Barbarian %s" % [picked, usual, back])
	game.step_tick(DT)   # (nothing held: the Practice button's press is spent)
	_tap_key(KEY_H)
	var after_h: String = menus.state().practice_hand
	var text: String = menus.state().practice_text
	(menus._hand_row as UiOption).stepped.emit(1)
	_ok("practice: H switches the side (right), the Shoots row switches it back (left), kept for next time",
			after_h == "Right" and text.begins_with("You shoot right") and menus.state().practice_hand == "Left"
			and Settings.hand("kb1") == -1.0 and Settings.saves == 0,
			"after H %s (\"%s\"), after the row %s, saved %+.0f" % [after_h, text, menus.state().practice_hand,
			Settings.hand("kb1")])


## #361 (the owner: "Make it so the player can select other skins, and make hers the default for now"): on the join
## screen the keyboard's person on a Greenskins side plays the Rogue: their panel and the stage have the tavern lass (the
## default) with L beside her; L for real steps to the cutpurse, kept for next time (this run writes no file); the
## gamepad's person, on a class with one skin, steps nothing with Y; the match gives the person's Rogue the cutpurse and
## a bot Rogue the lass, the views drawing each. Then practice's Look row: the Rogue card's skin, L and the row stepping it,
## a class with one look left alone, and the practice skater wearing it. A branch without her model fakes it (the views
## stand a capsule for a model they can't find).
func _skin_checks(menus: Menus) -> void:
	var there := Skins.exists("greenskins_rogue_lass")
	Skins._there["greenskins_rogue_lass"] = true
	var picks_was: Dictionary = Settings.skin_picks.duplicate(true)
	var bots_was: Array = (game.bot_picks as Array).duplicate(true)
	var factions_was: Array = (game.factions as Array).duplicate()
	var saves_was := Settings.saves
	Settings.skin_picks = {}
	game.enter_menu()
	game.factions = ["greenskins", "realm"]
	game.bot_picks = [["", "", "rogue"], ["", "", ""]]   # team 0's third place: a bot Rogue
	var now_was: bool = game.stage_now
	game.stage_now = true
	menus.press("play_bots")
	_press("kb1", ["join"])
	_press("pad0", ["join"])
	var me: Dictionary = game._person("kb1")
	me["role"] = "rogue"
	me["picked"] = "rogue"
	game.refresh_lobby()
	var cell: Dictionary = {}
	for c in menus.state().cells:
		if String(c.tag) == String(me.tag):
			cell = c
	var first := [cell.get("skin", ""), cell.get("skin_text", ""), _stage_look(0), _stage_look(2), int(me.team)]
	game.step_tick(DT)   # (nothing held: the Play button's press is spent)
	_tap_key(KEY_L)
	_tap_pad(JOY_BUTTON_Y)
	game.refresh_lobby()
	for c in menus.state().cells:
		if String(c.tag) == String(me.tag):
			cell = c
	var after := [cell.get("skin", ""), cell.get("skin_text", ""), _stage_look(0), _stage_look(2)]
	_ok("join screen: a Greenskins Rogue's panel and the stage show the tavern lass, L / Y beside her; L steps to the "
			+ "cutpurse, kept for next time; Y on a class with one look does nothing (#361)",
			first == ["greenskins_rogue_lass", "Look 1/2", "greenskins_rogue_lass", "greenskins_rogue_lass", 0]
			and after == ["greenskins_rogue", "Look 2/2", "greenskins_rogue", "greenskins_rogue_lass"]
			and Settings.skins_of("kb1") == {"greenskins_rogue": "greenskins_rogue"} and Settings.skins_of("pad0").is_empty()
			and Settings.saves == saves_was and game.mode == game.Mode.LOBBY,
			"before %s; after L and Y %s; picks %s" % [first, after, Settings.skin_picks])
	_press("kb1", ["start"])
	var m: Match = game.m
	var views: Array = game.skater_views
	var drawn := [m.skaters[0].drawn_skin(), m.skaters[2].drawn_skin(), m.skaters[3].drawn_skin(),
			String(views[0].get("base_look")) if views.size() > 2 else "-", String(views[2].get("base_look")) if views.size() > 2 else "-"]
	_ok("join screen -> match: the person's Rogue wears the cutpurse they picked, the bot Rogue the lass, and the views draw "
			+ "them; both play the Rogue (#361)", game.mode == game.Mode.MATCH and drawn == ["greenskins_rogue",
			"greenskins_rogue_lass", "realm_heavy", "greenskins_rogue", "greenskins_rogue_lass"] and m.skaters[0].look == "greenskins_rogue"
			and m.skaters[2].look == "greenskins_rogue", "%s" % str(drawn))
	# Practice (team 0: the Greenskins here): the Look row
	game.enter_menu()
	menus.last_dev = "kb1"
	menus.press("practice")
	(menus._buttons["practice_rogue"] as Button).grab_focus()
	var row := [menus.state().practice_skin]
	game.step_tick(DT)
	_tap_key(KEY_L)
	row.append(menus.state().practice_skin)
	var picked_l: Dictionary = Settings.skins_of("kb1")
	(menus._skin_row as UiOption).stepped.emit(1)
	row.append(menus.state().practice_skin)
	(menus._skin_row as UiOption).stepped.emit(1)
	row.append(menus.state().practice_skin)
	(menus._buttons["practice_heavy"] as Button).grab_focus()
	_tap_key(KEY_L)
	row.append(menus.state().practice_skin)
	var heavy_left := Settings.skins_of("kb1")
	_ok("practice: the Look row shows the Rogue card's skin (the cutpurse, picked), L and the row step it, a class with one "
			+ "look keeps it (#361)", row == ["Goblin cutpurse", "Goblin tavern lass", "Goblin cutpurse", "Goblin tavern lass",
			"Orc warlord"] and picked_l == {"greenskins_rogue": "greenskins_rogue_lass"}
			and heavy_left == {"greenskins_rogue": "greenskins_rogue_lass"}, "%s; picks after L %s, after the Barbarian's L %s"
			% [row, picked_l, heavy_left])
	# #514 (Sean: "I can't select the Greenskin version of a character in the practice mode"): the Side row
	(menus._buttons["practice_heavy"] as Button).grab_focus()
	var sides := [menus.state().practice_side, menus.state().practice_skin]
	(menus._side_row as UiOption).stepped.emit(1)
	sides.append_array([menus.state().practice_side, menus.state().practice_skin])
	menus.press("practice_heavy")
	sides.append(game.m.skaters[game.humans.keys()[0]].drawn_skin())
	game.enter_menu()
	menus.press("practice")
	(menus._buttons["practice_heavy"] as Button).grab_focus()
	(menus._side_row as UiOption).stepped.emit(-1)
	menus.press("practice_heavy")
	sides.append(game.m.skaters[game.humans.keys()[0]].drawn_skin())
	_ok("practice: the Side row picks the Realm or the Greenskins, the Look row goes with it, and you skate out as that side's "
			+ "Barbarian (#514)", sides.slice(0, 1) == ["Greenskins"] and sides[1] == "Orc warlord" and sides[2] == "Realm"
			and sides[3] != "Orc warlord" and String(sides[4]).begins_with("realm_heavy") and String(sides[5]).begins_with("greenskins_heavy"), str(sides))
	game.enter_menu()
	menus.press("practice")
	(menus._buttons["practice_rogue"] as Button).grab_focus()
	(menus._skin_row as UiOption).stepped.emit(1)   # back to the cutpurse
	menus.press("practice_rogue")
	var pm: Match = game.m
	var pid: int = game.humans.keys()[0] if game.humans.size() == 1 else -1
	_ok("practice: the Rogue wears the skin picked on the Look row (#361)", game.practice and pid >= 0
			and pm.skaters[pid].drawn_skin() == "greenskins_rogue" and pm.skaters[pid].look == "greenskins_rogue",
			"skater %d: %s" % [pid, pm.skaters[pid].drawn_skin() if pid >= 0 else "-"])
	game.enter_menu()
	game.stage_now = now_was
	game.factions = factions_was
	game.bot_picks = bots_was
	Settings.skin_picks = picks_was
	Skins._there["greenskins_rogue_lass"] = there


func _stage_look(i: int) -> String:
	return String(game.stage.spots[i].look) if game.stage != null else ""


## #200 (the owner: "I want to be able to change the classes of bots on each team in addition to my own."): on the join
## screen with P1 (keyboard) on team 0 and P2 (gamepad) on team 1, each on their side's first spot: a click on a bot's >,
## P2's cursor up from the buttons onto the bots (the one nearest the camera first), left / right stepping their classes,
## up / down along them, LB onto the other side's, down back to the buttons; a person taking a bot's spot plays its class
## and the bot has it back when they leave (#251); then START plays the match with the picked classes, by spot.
func _bot_class_checks(menus: Menus) -> void:
	var classes := UiText.classes()
	var after := func(r: String, d: int) -> String: return classes[wrapi(classes.find(r) + d, 0, classes.size())]
	var p1: Dictionary = game._person("kb1")
	var p2: Dictionary = game._person("pad0")
	var fresh: bool = game.bot_picks == [["", "", ""], ["", "", ""]] and p1.team == 0 and p2.team == 1 \
			and p1.spot == 0 and p2.spot == 0 and _card_names(menus) == USUAL_SPOTS
	var sl: Array = menus.state().slots
	var arrows_on: bool = sl[1].arrows and sl[2].arrows and sl[5].arrows and sl[6].arrows and not sl[3].arrows \
			and not sl[7].arrows and not sl[4].arrows and sl[0].arrows   # (the keyboard's person's own: the mouse)
	# The mouse: > on team 1's third spot (slot 6: place 2), the Rogue's next class.
	menus.press("lobbybot6_next")
	var want_click: String = after.call("rogue", 1)
	var clicked: bool = game.bot_picks[1][2] == want_click and menus.state().slots[6].name \
			== UiText.class_name_of(want_click) and menus.state().slots[6].who == "BOT" \
			and _look_at(6) == Skins.default_of("%s_%s" % [game.factions[1], want_click])
	_ok("a click on a bot's > steps its class: its plank and its model change (#200, #251)", fresh and arrows_on and clicked,
			"%s; arrows %s; fresh %s; %s" % [str(game.bot_picks), arrows_on, fresh, _look_at(6)])
	# The pad: P2 ready, down to START, up onto their side's nearest bot (place 1: they have 0 themselves); left steps it;
	# up to the one behind; right steps that; LB to team 0's bot at the same place; down to its nearer one; right; down:
	# back on START.
	for i in 3:
		_press("pad0", ["join"])
	_press("pad0", ["down"])
	_press("pad0", ["up"])
	var on_near: bool = p2.btn == GAME.bot_cursor(1, 1) and menus.state().slots[5].step.contains("P2")
	_press("pad0", ["left"])
	var want_11: String = after.call("ranger", -1)
	_press("pad0", ["up"])
	var on_back: bool = p2.btn == GAME.bot_cursor(1, 2) and menus.state().slots[6].step.contains("P2")
	_press("pad0", ["right"])
	var want_12: String = after.call(want_click, 1)
	_press("pad0", ["team_prev"])
	var on_other: bool = p2.btn == GAME.bot_cursor(0, 2) and menus.state().slots[2].step.contains("P2")
	_press("pad0", ["down"])
	var on_low: bool = p2.btn == GAME.bot_cursor(0, 1)
	_press("pad0", ["right"])
	var want_01: String = after.call("ranger", 1)
	_press("pad0", ["down"])
	var back_row: bool = p2.btn == 0 and menus.state().marks.lobby_start == ["P2"]
	_ok("the pad: up from the buttons onto the bots, left / right their class, up / down along them, LB the next "
			+ "to the left, down back to START (#200)", on_near and on_back and on_other and on_low and back_row
			and game.bot_picks == [["", want_01, ""], ["", want_11, want_12]], "nearest %s, behind %s, team 0's %s, nearer %s, "
			% [on_near, on_back, on_other, on_low] + "START %s; picks %s" % [back_row, str(game.bot_picks)])
	# A third person joins (team 0 on a tie), on its first free spot, place 1, as the bot there was; P2's cursor on that
	# bot moves on to the one left. They change class, leave, and the bot is back as it was picked.
	_press("pad0", ["up"])
	for i in 3:   # (their own side's other one, then across: #539)
		_press("pad0", ["team_prev"])
	var on_01: bool = p2.btn == GAME.bot_cursor(0, 1)
	_press("pad1", ["join"])
	var p3: Dictionary = game._person("pad1")
	var took: bool = p3.team == 0 and p3.spot == 1 and p3.role == want_01 and p2.btn == GAME.bot_cursor(0, 2) \
			and game.lineups().bots[0] == [2] and menus.state().slots[1].who == "P3"
	_press("pad1", ["join"])
	_press("pad1", ["join"])
	_press("pad1", ["right"])
	var other: String = after.call(want_01, 1)
	var changed: bool = p3.role == other and menus.state().slots[1].name == UiText.class_name_of(other) \
			and game.bot_picks[0][1] == want_01 and _card_names(menus)[2] == "ROGUE"
	for i in 3:
		_press("pad1", ["cancel"])
	var gave_back: bool = game._person("pad1").is_empty() and game.lineups().cards[0][1].role == want_01 \
			and menus.state().slots[1].who == "BOT"
	_ok("a person takes a bot's spot on its class, changes theirs, leaves: the bot is back on its own (#200, #251)", on_01
			and took and changed and gave_back, "on it %s; P3 took %s, changed %s, back %s; P2's cursor %d, cards %s" % [on_01,
			took, changed, gave_back, p2.btn, str(_card_names(menus))])
	# START: the match plays the picked classes, each on its spot's skater.
	_press("pad0", ["cancel"])
	var lu: Dictionary = game.lineups()
	_press("kb1", ["start"])
	var m: Match = game.m
	var got := [[], []]
	if m != null:
		for sk in m.skaters:
			if not sk.is_goalie():
				got[sk.team].append(sk.role)
	var want := [["heavy", want_01, "rogue"], ["heavy", want_11, want_12]]
	_ok("START: the match has the bots' picked classes on both sides, spot by spot (#200, #251)", game.mode == game.Mode.MATCH
			and m != null and got == want and got == lu.lines and m.skaters[0].human == 0 and m.skaters[3].human == 1,
			"match %s; picked %s" % [str(got), str(want)])
	game.enter_menu()
	# #242: a whole round of a bot's and a person's class never lands on the Sniper or the Dangler, and a line-up asked
	# for (a command line, a host) with one of them gets the usual fill there.
	menus.press("play_bots")
	if game._person("kb1").is_empty():
		_press("kb1", ["join"])
	while GAME.step_of(game._person("kb1")) != "class":
		_press("kb1", ["join" if GAME.step_of(game._person("kb1")) in ["side", "spot"] else "cancel"])
	var met := {}
	for i in 12:
		game.step_bot(1, 2, 1)
		_press("kb1", ["right"])
		met[game.bot_picks[1][2]] = true
		met[game._person("kb1").role] = true
	var asked: Array = GAME.parse_bot_picks("heavy,medium,light/ranger,light,auto")
	_ok("#242: nobody lands on the hidden Sniper or Dangler: a bot's and a person's class walked right round, or asked for",
			met.size() == classes.size() and not met.has("medium") and not met.has("light")
			and asked == [["heavy", "", ""], ["ranger", "", ""]], "met %s; asked %s" % [", ".join(PackedStringArray(met.keys())),
			str(asked)])
	game.bot_picks = [["", "", ""], ["", "", ""]]
	game.enter_menu()


## #542: the party for RANKED and UNRANKED: one person alone, then with friends from other PCs (their presses as Net hands
## them over).
func _party_checks(menus: Menus) -> void:
	game.enter_menu("play")
	menus.last_dev = "pad0"
	game.open_party("ranked", menus.last_dev)
	game._refresh_lobby()
	var st: Dictionary = menus.state().party
	var names: Array = st.slots.map(func(s: Dictionary) -> String: return s.name)
	_ok("party: RANKED is your character in the middle, two open slots, INVITE there and START waiting for you (#542)",
			names == ["RANGER", "OPEN SLOT", "OPEN SLOT"] and st.slots[0].step == "CHOOSING" and st.buttons.party_invite.up and st.buttons.party_start.up
			and st.buttons.party_start.off and not game.net.online(), "%s, %s" % [names, st.buttons])
	var me: Dictionary = game._person("pad0")
	_press("pad0", ["right"])
	var changed: String = me.role
	_press("pad0", ["join"])
	_press("pad0", ["cancel"])
	var on_start: bool = me.step == "ready" and me.btn == -1
	_press("pad0", ["right"])
	var locked: bool = me.role == changed
	_press("pad0", ["cancel"])
	var again: bool = me.step == "class"
	_press("pad0", ["left"])
	_ok("party: left / right change your character, A readies up (then it's locked), B takes that back", changed != "ranger" and on_start and locked
			and again and me.role == "ranger", "%s %s %s %s %s" % [changed, on_start, locked, again, me.role])
	_press("pad0", ["join"])
	_press("pad0", ["join"])
	st = menus.state().party
	_ok("party: RANKED says it isn't open, before START and at it, and START doesn't start or queue anything (#553)", st.note == UiText.RANKED_CLOSED
			and st.hint == UiText.RANKED_CLOSED and st.buttons.party_start.up and st.buttons.party_start.off and not game.party.queued and game.in_lobby(), str(st))
	_party_match(menus)
	# The queue, with a stand-in for Steam (tools/steam_fake.gd): today it can't open (SteamLink.own_number).
	var dir := OS.get_cache_dir().path_join("frostbreak_flow_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	var link: SteamLink = game.net.steam
	var old := [link.fake, link.api, link.on, link.my_name]
	link.fake = "%s,%d,Me" % [dir, 100 + OS.get_process_id() % 900]
	link.api = null
	link.on = false
	link._next_begin = 0.0
	link.begin()
	link.my_name = ""
	game.enter_menu("play")
	game.open_party("unranked", menus.last_dev)
	me = game._person("pad0")
	_press("pad0", ["join"])
	var before: String = menus.state().party.note
	_press("pad0", ["join"])
	var q := "%s %s" % [game.party.queued, menus.state().party.buttons.party_start.text]
	for i in 70:
		game.party.tick(1.0 / 60.0)
	st = menus.state().party
	_ok("party: when the search is open, A on START puts you in the queue: the time runs, START is CANCEL",
			before == "" and q == "true CANCEL" and st.sub == "LOOKING FOR A MATCH   0:01" and st.hint == UiText.PARTY_LOOKS and not st.buttons.party_back.up, "%s; %s; %s; %s" % [before, q, st.sub, st.hint])
	_press("pad0", ["cancel"])
	st = menus.state().party
	_ok("party: B leaves the queue, not the party", not game.party.queued and menus.screen == "party" and st.hint == "" and me.step == "ready", str(st.sub))
	# Friends: INVITE opens it; two PCs come in, each changing its own character.
	var bind: String = game.net.bind_ip
	game.net.bind_ip = "127.0.0.1"
	var port: int = Settings.val("net_port")
	Settings.put("net_port", 21000 + OS.get_process_id() % 9000)
	menus.press("party_invite")
	var shown := "%s %s" % [menus.screen, game.net.is_host()]
	menus.back()
	var home := menus.screen
	for id in [7, 8]:
		game.net._peers[id] = {"ok": false, "build": {}, "kick": -1, "who": "w%d" % id, "run": "", "devs": [], "name": ["Max", "Brunhilda"][id - 7]}
		_press("net%d:pad0" % id, ["join"])
	_press("net7:pad0", ["right"])
	st = menus.state().party
	var max_: Dictionary = game._person("net7:pad0")
	_ok("party: INVITE opens it to friends and comes back; they stand in the open slots with their names and change their character",
			shown == "invite true" and home == "party" and game.joined.size() == 3 and st.slots[1].who == "Max" and st.slots[2].who == "Brunhilda"
			and max_.role != Party.FIRST[1] and me.step == "ready" and st.net.contains("OPEN TO FRIENDS"), "%s, %s, %s" % [shown, home, st.slots.map(func(s: Dictionary) -> String: return "%s %s" % [s.name, s.who])])
	_press("pad1", ["join"])
	_press("kb1", ["join"])
	_ok("party: three is all of it", game.party.full() and game.joined.size() == 3)
	for id in [7, 8]:
		game.net._by_steam[id] = true
	me["btn"] = Party.BUTTONS.find("party_start")
	_press("pad0", ["join"])
	_press("net7:pad0", ["party_start"])
	var early: bool = game.party.queued
	st = menus.state().party
	_press("net7:pad0", ["join"])
	_press("net8:pad0", ["join"])
	var ready: bool = game.party.all_ready() and not game.party.queued
	_press("net7:pad0", ["join"])
	_press("net7:pad0", ["party_start"])
	var theirs: bool = game.party.queued
	_press("pad0", ["join"])
	_ok("party: START waits for everyone, and only the leader's starts", not early and st.sub.contains("Max") and st.sub.contains("Brunhilda") and ready and not theirs
			and game.party.queued, "%s %s %s %s; %s" % [early, ready, theirs, game.party.queued, st.sub])
	_press("net8:pad0", ["back"])
	var stopped: bool = not game.party.queued and game._person("net8:pad0").step == "class" and max_.step == "ready"
	_press("net8:pad0", ["join"])
	_press("pad0", ["join"])
	var on_again: bool = game.party.queued
	game.net._on_disconnected(8)
	game.net._seats.clear()   # (it dropped: its place was kept)
	game.net._by_steam.clear()
	game.net._peers[7].ok = true
	var by_address: String = game.party.seek.why()
	game.net._peers[7].ok = false
	_ok("party: somebody who came by address: the search needs everyone on Steam (#553)", by_address == "address", by_address)
	_ok("party: a friend's B takes everyone out of the queue, and so does one who leaves", stopped and on_again and not game.party.queued and game.joined.size() == 2,
			"%s %s %s" % [stopped, on_again, game.joined.size()])
	_press("pad0", ["cancel"])
	_press("pad0", ["cancel"])
	_press("pad0", ["cancel"])
	var held: bool = game.mode == game.Mode.LOBBY and int(me.btn) == Party.BUTTONS.find("party_back")
	_press("pad0", ["join"])
	_ok("party: with friends in it, the leader's B goes to LEAVE first; A there ends it", held and menus.screen == "play" and not game.net.online()
			and game.joined.is_empty() and not game.party.on(), "%s %s" % [held, menus.screen])
	link.end()
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	link.fake = old[0]
	link.api = old[1]
	link.on = old[2]
	link.my_name = old[3]
	menus.press("play_bots")
	_ok("party: the bots' join screen after it is its own again", menus.screen == "lobby" and not game.stage is PartyStage and game.joined.is_empty())
	game.enter_menu()
	Settings.put("net_port", port)
	game.net.bind_ip = bind


## #553: UNRANKED today, with nobody to look for: it says so before START, plays at once with the party on one side, and comes back.
func _party_match(menus: Menus) -> void:
	game.enter_menu("play")
	game.bot_picks = [["monk", "", ""], ["", "", ""]]
	game.open_party("unranked", menus.last_dev)
	_press("kb1", ["join"])
	_press("pad0", ["right"])
	for dev in ["pad0", "kb1"]:
		_press(dev, ["join"])
	var st: Dictionary = menus.state().party
	var roles: Array = game.joined.map(func(j: Dictionary) -> String: return j.role)
	_ok("party: UNRANKED says before START that other players can't be found yet and it plays against bots", st.note == UiText.PARTY_WHY.closed
			and "isn't open" in st.note and "bots" in st.note and not st.buttons.party_start.off, str(st.note))
	_press("pad0", ["party_start"])
	var line: Array = game.m.skaters.slice(0, 6).map(func(s: Skater) -> String: return s.role) if game.m != null else []
	_ok("party: START plays at once: the party on one side as they chose, bots in every other place", game.mode == game.Mode.MATCH and not game.party.queued
			and game.humans.size() == 2 and game.humans.keys().all(func(id: int) -> bool: return id < 3 and game.m.skaters[id].role in roles) and not "monk" in line.slice(3),
			"%s %s, %s" % [line, game.humans, roles])
	game.pause()
	var out: String = menus._buttons["leave"].text
	game.resume()
	game._show_over()
	var at_end: bool = menus._buttons["over_teams"].visible and menus._buttons["over_teams"].text == "BACK TO THE PARTY" and menus._buttons["over_menu"].text == "LEAVE THE PARTY" and out == "LEAVE THE PARTY"
	menus.press("rematch")
	var again: bool = game.mode == game.Mode.MATCH and game.humans.size() == 2
	game._show_over()
	menus.press("over_teams")
	st = menus.state().party
	_ok("party: the final score leads to a rematch or back to the party, together, choosing again", at_end and again and menus.screen == "party" and game.party.on()
			and game.joined.map(func(j: Dictionary) -> Array: return [j.device, j.role, j.step, int(j.spot), int(j.team)]) == [["pad0", roles[0], "class", 0, 0], ["kb1", roles[1], "class", 1, 0]]
			and game.bot_picks[0][0] == "monk", "%s %s %s %s" % [at_end, again, menus.screen, game.joined])
	game.enter_menu()
	menus.press("play_bots")
	game.join("kb1")
	game._start_match()
	game._show_over()
	_ok("party: a match from the join screen has its own words again", menus._buttons["over_teams"].text == "CHANGE TEAMS" and menus._buttons["over_menu"].text == "MENU")
	game.enter_menu()
	game.bot_picks = [["", "", ""], ["", "", ""]]


## #562: PLAY's cards with a real gamepad: it opens on the match with bots; RANKED and UNRANKED only say they are coming (#564); B is
## the front menu, on PLAY; the match with bots the join screen, whose B comes back here; HOST FOR FRIENDS and the two tournaments
## too. LEARN's window beside it (#543). #539: LB / RB from a person's own skater through every bot, left to right and round, while they
## choose their class and once they're ready.
func _play_checks(menus: Menus) -> void:
	game.enter_menu()
	menus.last_dev = "pad0"
	var way := [menus.state().focus]
	for k in 4:
		await _tap_ui(JOY_BUTTON_DPAD_DOWN)
		way.append(menus.state().focus)
	_ok("front menu: PLAY, PRACTICE right under it, JOIN A FRIEND, LEARN, SETTINGS (#562, #565)", way.slice(0, 4) == ["play", "practice", "join", "learn"]
			and way[4] in ["settings", "quit"], str(way))
	menus.focus_on("play")
	await _tap_ui(JOY_BUTTON_A)
	var opens := "%s %s" % [menus.screen, menus.state().focus]
	var said := []
	await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	for k in 2:
		await _tap_ui([JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN][k])
		await _tap_ui(JOY_BUTTON_A)
		var id := String(menus.state().focus)
		var b: Button = menus._buttons[id]
		said.append([menus._play_lines[id].text == UiText.SOON, menus.screen, id, game.in_lobby(), game.party.on(),
				b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "SOON")])
	await _tap_ui(JOY_BUTTON_B)
	var back := "%s %s" % [menus.screen, menus.state().focus]
	_ok("PLAY opens on the match with bots; RANKED and UNRANKED wear SOON, say so and open nothing; B is the front menu, on PLAY (#540, #564)",
			opens == "play play_bots" and back == "front play" and said == [[true, "play", "play_ranked", false, false, true],
			[true, "play", "play_unranked", false, false, true]], "%s; %s; %s" % [opens, said, back])
	menus.press("play")
	var tall := []
	for id in menus._play_lines:
		var l: Label = menus._play_lines[id]
		if l.get_line_count() > 2 or not menus._root.get_global_rect().encloses((menus._buttons[id] as Control).get_global_rect()):
			tall.append(id)
	_ok("PLAY: six cards with a picture, all on the screen, two lines at most", tall.is_empty() and menus._play_lines.size() == 6, str(tall))
	menus.show_screen("front")
	menus.focus_on("learn")
	await _tap_ui(JOY_BUTTON_A)
	menus._process(0.0)
	var box: Rect2 = menus._learn_box.get_global_rect()
	var learn: Rect2 = menus._buttons["learn"].get_global_rect()
	var beside: bool = menus._screens["front"].visible and box.position.x > learn.end.x and box.position.y < learn.end.y and box.end.y > learn.position.y \
			and menus._root.get_global_rect().encloses(box) and menus.state().focus == "tutorial"
	var stack: Rect2 = menus._buttons["play"].get_global_rect().merge(menus._buttons["quit"].get_global_rect())
	beside = beside and absf(box.get_center().y - stack.get_center().y) < 2.0
	await _tap_ui(JOY_BUTTON_DPAD_LEFT)
	_ok("LEARN is a window to the right of the menu, level with the middle of its buttons, with the front menu still up, and left closes it onto LEARN (#543)", beside
			and menus.screen == "front" and menus.state().focus == "learn" and not menus._screens["learn"].visible, "%s beside %s; %s" % [box, learn, menus.state().focus])
	menus.focus_on("play")
	await _tap_ui(JOY_BUTTON_A)
	await _tap_ui(JOY_BUTTON_A)
	var lobby: bool = menus.screen == "lobby" and game.mode == game.Mode.LOBBY
	await _tap_ui(JOY_BUTTON_B)
	_ok("MATCH WITH BOTS is the join screen, and B there comes back to its card (#540)", lobby and menus.screen == "play"
			and game.mode == game.Mode.MENU and menus.state().focus == "play_bots", "%s, then %s" % [lobby, menus.screen])
	var came := []
	menus.press("player_cup")
	came.append(menus.screen)
	menus.press("cup_leave")
	came.append("%s %s" % [menus.screen, menus.state().focus])
	menus.press("tournament")
	came.append(menus.screen.begins_with("tour_"))
	menus.tour_view.back()
	came.append("%s %s" % [menus.screen, menus.state().focus])
	_ok("the two tournaments open from their cards and come back to them (#562)", came == ["cup_hall", "play player_cup", true, "play tournament"], str(came))
	menus.press("play_bots")
	for k in 3:
		_press("pad0", ["join"])
	var me: Dictionary = game._person("pad0")
	var at_class: bool = GAME.step_of(me) == "class"
	var trip := []
	for k in 6:
		_press("pad0", ["team_next"])
		trip.append(GAME.bot_at(me.btn))
	var all := trip == [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 1)]
	_press("pad0", ["team_prev"])
	var on_foe: bool = me.btn == GAME.bot_cursor(1, 0) and menus.state().slots[4].step.contains("P1")
	var was: String = game.bot_role(1, 0)
	_press("pad0", ["right"])
	var changed: bool = game.bot_role(1, 0) != was and me.role == "heavy"
	_press("pad0", ["cancel"])
	var home: bool = me.btn == -1 and GAME.step_of(me) == "class"
	_press("pad0", ["join"])
	_press("pad0", ["team_prev"])
	var on_mate: bool = GAME.step_of(me) == "ready" and me.btn == GAME.bot_cursor(1, 0)
	_ok("RB while choosing a class: through all five bots, left to right and round; LB back; left / right its class, B back to the "
			+ "class; LB when ready too (#539)", at_class and all and on_foe and changed and home and on_mate, "%s %s %s %s %s %s"
			% [at_class, trip, on_foe, changed, home, on_mate])
	game.bot_picks = [["", "", ""], ["", "", ""]]
	game.joined.clear()
	game.enter_menu()


## #251: the join screen with the mouse, four people at once, spots somebody has, and the stage itself: its models come
## in from the background, one built a frame, and are kept; nothing of it is left once the match is on.
func _stage_checks(menus: Menus) -> void:
	game.enter_menu()
	game.joined.clear()
	game.stage_now = false
	menus.press("play_bots")
	var st: JoinStage = game.stage
	_ok("stage: eight spots, the camera its own, nobody built before the first frame (#251)", st != null and st.spots.size() == 8
			and st.cam.current and st.builds == 0, "%d spots" % (st.spots.size() if st != null else 0))
	var frames := 0
	var most := 0
	while frames < 3000 and not _all_up(st):
		var was := st.builds
		game.step_frame(DT)
		most = maxi(most, st.builds - was)
		OS.delay_msec(5)
		frames += 1
	_ok("stage: the eight skaters come in from the background, at most one built a frame", _all_up(st) and st.builds == 8
			and most == 1, "%d built in %d frames, at most %d in one" % [st.builds, frames, most])
	# Then the other classes, so cycling finds them ready.
	var ready := false
	frames = 0
	while frames < 3000 and not ready:
		game.step_frame(DT)
		OS.delay_msec(5)
		frames += 1
		ready = true
		for role in UiText.classes():
			for t in 2:
				var look := Settings.model_of(Skins.default_of("%s_%s" % [game.factions[t], role]))   # (#361: a bot's skin; #527)
				ready = ready and st._files.has(Skins.file(look)) and SkaterView.has_uniform(look, t)
	_ok("stage: every class is read in the background once the eight stand", ready, "%d frames" % frames)
	# Leaving while models are still being read and pictures prepared: never a hang (the threads can't wait for the main
	# thread while it waits for them; a hang here is this check timing out), and nothing left behind.
	var left := []
	for pass_no in 3:
		SkaterView._uniform_pics.clear()
		game.enter_menu()
		menus.press("play_bots")
		var busy: JoinStage = game.stage
		for i in 400:
			if (pass_no == 0 and i == 1) or (pass_no > 0 and not busy._painting.is_empty()):
				break
			game.step_frame(DT)
			OS.delay_msec(1)
		left.append("%d read, %d prepared" % [busy._reading.size(), busy._painting.size()])
		if pass_no == 2:
			menus.press("lobby_start")
			_ok("stage: START with the stage half loaded starts the match", game.mode == game.Mode.MATCH and game.stage == null)
	game.enter_menu()
	await process_frame
	_ok("stage: the screen can be left while it's loading", game.stage == null, str(left))
	game.joined.clear()   # (START with nobody in puts whoever pressed it on a spot)
	menus.press("play_bots")
	st = game.stage
	frames = 0
	while frames < 3000 and not _all_up(st):
		game.step_frame(DT)
		OS.delay_msec(5)
		frames += 1
	# The planks: at the skaters' feet, on the screen, none across another, left to right as the spots stand.
	await process_frame
	game.step_frame(DT)
	var sl: Array = menus.state().slots
	var clear := true
	var view := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for i in 8:
		clear = clear and view.encloses(sl[i].rect)
		for k in i:
			clear = clear and not (sl[i].rect as Rect2).grow(-1.0).intersects(sl[k].rect)
	var xs := []
	for t in 2:
		for k: int in GAME.SPOT_ORDER[t]:
			xs.append((sl[t * 4 + k].rect as Rect2).get_center().x)
	var sorted := xs.duplicate()
	sorted.sort()
	_ok("the planks are at the skaters' feet: on the screen, clear of each other, in the order left / right walks them",
			clear and xs == sorted, str(xs.map(func(x): return int(x))))
	# The mouse: a click on team 1's middle skater joins the keyboard there at the class step; > on their own plank steps
	# the class; a click on the goal moves them in goal, ready; a click back keeps the class they had picked.
	menus.press("spot11")
	var p1: Dictionary = game._person("kb1")
	var by_click: bool = p1.get("team", -1) == 1 and p1.spot == 1 and p1.role == "ranger" and GAME.step_of(p1) == "class"
	menus.press("lobbybot5_next")
	var picked: String = p1.role
	menus.press("spot13")
	var in_goal: bool = p1.spot == 3 and p1.role == "goalie" and GAME.step_of(p1) == "ready" and game.lineups().goalies[1] == p1
	menus.press("spot01")
	_ok("the mouse: a click on a skater takes its spot, > on their own plank the class, kept through the goal and across "
			+ "sides (#251)", by_click and picked != "ranger" and in_goal and p1.team == 0 and p1.spot == 1 and p1.role == picked
			and _look_at(1) == Skins.default_of("%s_%s" % [game.factions[0], picked]) and _card_names(menus)[5] == "RANGER",
			"click %s, then %s, goal %s, back on %d/%d as %s" % [by_click, picked, in_goal, p1.team, p1.spot, p1.role])
	# Three pads join: each a step of its own; a spot somebody has is stepped over, and a click on one does nothing.
	for k in 3:
		_press("pad%d" % k, ["join"])
	var p2: Dictionary = game._person("pad0")
	var p3: Dictionary = game._person("pad1")
	var p4: Dictionary = game._person("pad2")
	var sides: Array = [p2.team, p3.team, p4.team]
	_press("pad1", ["join"])
	_press("pad1", ["right"])
	var over: bool = p3.team == 0 and p3.spot == 2 and p1.spot == 1   # (from place 0, over P1's 1)
	_press("pad1", ["right"])
	_press("pad1", ["left"])
	over = over and p3.spot == 0
	menus.press("spot00")
	var held: bool = p1.spot == 1 and p3.spot == 0
	var steps := [GAME.step_of(p1), GAME.step_of(p2), GAME.step_of(p3), GAME.step_of(p4)]
	_ok("four people at once, each on their own step; a spot somebody has is stepped over and can't be clicked",
			sides == [1, 0, 1] and over and held and steps == ["class", "side", "spot", "side"]
			and menus.state().cells.size() == 4, "sides %s, over %s, held %s, steps %s" % [str(sides), over, held, str(steps)])
	# Every spot taken: the ninth device gets nothing.
	for k in 4:
		game.join("fake%d" % k)
	game.join("fake9")
	var spots := {}
	for j in game.joined:
		spots["%d%d" % [j.team, j.spot]] = true
	_ok("eight people at most, each on a spot of their own", game.joined.size() == 8 and spots.size() == 8,
			"%d on %d spots" % [game.joined.size(), spots.size()])
	for j in game.joined.duplicate():
		if String(j.device).begins_with("fake"):
			game.joined.erase(j)
	# SPD / SHOT / HIT: the sim's numbers, between the lowest and the highest of the classes shown.
	var good := true
	for b in UiText.BARS:
		var key: String = UiText.BARS[b]
		for r in UiText.classes():
			for r2 in UiText.classes():
				if float(Skater.ROLES[r][key]) < float(Skater.ROLES[r2][key]):
					good = good and int(UiText.bars(r)[b]) <= int(UiText.bars(r2)[b])
		var all: Array = UiText.classes().map(func(r): return int(UiText.bars(r)[b]))
		good = good and all.min() == 1 and all.max() == UiText.BAR_MAX
	_ok("the bars follow Skater.ROLES' sprint, shot and weight for every class; the goalie has none", good
			and UiText.bars("goalie").is_empty(), "Barbarian %s, Rogue %s" % [UiText.bars("heavy"), UiText.bars("rogue")])
	# Cycling fast: the model follows, and a class seen before is not built again.
	for i in 40:
		_press("kb1", ["right"])
		game.step_frame(DT)
	for i in 400:
		game.step_frame(DT)
		OS.delay_msec(2)
	var built := st.builds
	for i in UiText.classes().size() * 2:
		_press("kb1", ["right"])
		game.step_frame(DT)
		game.step_frame(DT)
	_ok("cycling classes: the model on the ice is the class picked, and the ones put together are kept", _all_up(st)
			and st.builds - built <= UiText.classes().size(), "%d built before, %d more in two rounds" % [built, st.builds - built])
	var ref: WeakRef = weakref(st)
	st = null
	_press("kb1", ["start"])
	await process_frame
	await process_frame
	var m: Match = game.m
	_ok("the match starts from the class step, four views, each person on their spot's skater; the stage is gone",
			game.mode == game.Mode.MATCH and game.split.cams.size() == 4 and ref.get_ref() == null and game.stage == null
			and root.find_children("*", "JoinStage", true, false).is_empty() and m.skaters[1].human == 0
			and m.skaters[3 + int(p2.spot)].human == 1 and m.skaters[0].human == 2 and m.skaters[3 + int(p4.spot)].human == 3,
			"humans %s" % str(m.skaters.map(func(x): return x.human)))
	_run(3.0)
	game.enter_menu()
	game.joined.clear()
	game.stage_now = true


func _all_up(st: JoinStage) -> bool:
	for s in st.spots:
		if s.look == "" or s.shown != s.look:
			return false
	return true


## The look the stage has been asked for on a spot (team * 4 + place).
func _look_at(i: int) -> String:
	return String(game.stage.spots[i].look) if game.stage != null else ""


## The class step: right until `dev`'s person is on `role`.
func _walk_to(dev: String, role: String) -> void:
	for i in UiText.picks().size():
		if game._person(dev).get("role", "") == role:
			return
		_press(dev, ["right"])


## The join screen's planks with nobody's class changed: each side's spots 0-2, then its goal.
const USUAL_SPOTS := ["BARBARIAN", "RANGER", "ROGUE", "GOALIE", "BARBARIAN", "RANGER", "ROGUE", "GOALIE"]


## The class names on the join screen's eight planks, team * 4 + place.
func _card_names(menus: Menus) -> Array:
	var out := []
	for s in menus.state().slots:
		out.append(s.name)
	return out


## Which plank (0-7) shows this person's tag; -1 if none does.
func _tag_on(menus: Menus, tag: String) -> int:
	var slots: Array = menus.state().slots
	for i in slots.size():
		if slots[i].who == tag:
			return i
	return -1


## #88, the owner: "if the skater is left handed, the camera should be over the left should instead". Every person's
## camera in the game now: over the shoulder of their skater's stick side (right of the head, as the camera looks, for
## a right shot; left for a left one), and the middle of its picture, where the crosshair is drawn, still exactly the
## aim ray (Intent.aim / aim_from), so the puck goes where the crosshair is for either hand.
func _camera_side_checks(where: String) -> void:
	game.step_frame(DT)
	var parts: Array[String] = []
	var good: bool = game.split.cams.size() > 0
	for id in game.split.cams:
		var pc: PlayerCam = game.split.cams[id]
		var s: Skater = game.m.skaters[id]
		var off := (pc.global_position - pc.pivot - pc.lead).dot(Vector3(-cos(pc.yaw), 0.0, sin(pc.yaw)))
		var mid := pc.get_viewport().get_visible_rect().size * 0.5
		var ray := pc.project_ray_normal(mid)
		var ray_off := rad_to_deg(ray.angle_to(pc.aim_dir()))
		var from_off := pc.project_ray_origin(mid).distance_to(pc.aim_from())
		good = good and off * s.stick_side > 0.5 and mid.x > 1.0 and ray_off < 0.01 and from_off < 0.001
		parts.append("skater %d shoots %s: camera %.2f m %s of the head, the picture's middle %.4f deg / %.4f m off the aim"
				% [id, "left" if s.stick_side < 0.0 else "right", absf(off), "left" if off < 0.0 else "right", ray_off,
				from_off])
	_ok("%s: each camera over its skater's stick-side shoulder, the crosshair on the aim ray (#88)" % where, good,
			"; ".join(parts))


## #88: a pass along the ice with the crosshair on the ice ahead (a right or a left shot, as the skater is now): the
## camera over that shoulder, the puck held, shoot (Q / LT) held and let go with the camera left where it was aimed.
## The puck's path along the ice goes through the crosshair's spot (no aim help either way).
func _hand_aim_check(s: Skater, pc: PlayerCam) -> void:
	var m: Match = game.m
	m.give_puck(s)
	game.step_frame(DT)
	var spot := Vector3.INF
	for k in 120:
		pc.set_look(pc.yaw, PlayerCam.PITCH_MIN + (PlayerCam.PITCH_MAX - PlayerCam.PITCH_MIN) * float(k) / 119.0)
		game.step_frame(0.0)      # (the camera put on its boom for this pitch, as a drawn frame does)
		var hit := Aim.resolve(m, s, pc.aim_from(), pc.aim_dir())
		if String(hit["kind"]) == "ice" and (hit["point"] as Vector3).distance_to(s.pos) > 5.0:
			spot = hit["point"]
			break
	var off := (pc.global_position - pc.pivot - pc.lead).dot(Vector3(-cos(pc.yaw), 0.0, sin(pc.yaw)))
	_key(KEY_Q, true)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	for i in 18:
		game.step_tick(DT)
	var held := s.has_puck
	_key(KEY_Q, false)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var near := 99.0
	var last := m.puck.pos
	for i in 90:
		game.step_tick(DT)
		var a := Vector2(last.x, last.z)
		var b := Vector2(m.puck.pos.x, m.puck.pos.z)
		var q := Vector2(spot.x, spot.z) if spot != Vector3.INF else Vector2.INF
		if spot != Vector3.INF:
			near = minf(near, (Geometry2D.get_closest_point_to_segment(q, a, b) - q).length())
		last = m.puck.pos
	var side := "left" if s.stick_side < 0.0 else "right"
	_ok("a %s shot: the puck goes exactly through the crosshair's spot on the ice (#88: no aim help)" % side,
			spot != Vector3.INF and held and off * s.stick_side > 0.5 and near < 0.02,
			"camera %.2f m %s of the head; the crosshair on the ice %.1f m ahead; the puck passed %.3f m from it"
			% [absf(off), "left" if off < 0.0 else "right", s.pos.distance_to(spot) if spot != Vector3.INF else -1.0, near])


## #88: the camera alone (no match), the same skater and look, a right shot and a left one: mirror images of each other
## about the line the camera looks along (the same height and distance behind, the other side), each looking exactly
## along its aim; a quick turn swings toward the camera's shoulder (right shot: to the right, left shot: to the left),
## a half circle both ways.
func _camera_mirror_checks() -> void:
	var cams: Array[PlayerCam] = []
	for hand in [1.0, -1.0]:
		var c := PlayerCam.new()
		root.add_child(c)
		c.set_hand(hand)
		c.set_look(0.7, PlayerCam.PITCH_START)
		c.follow(Vector3(2.0, 0.0, -3.0), Vector3.ZERO, 0.0)
		cams.append(c)
	var r := Vector3(-cos(0.7), 0.0, sin(0.7))
	var head := cams[0].pivot
	var d0 := cams[0].global_position - head
	var d1 := cams[1].global_position - head
	var mirrored := (d0 - r * 2.0 * d0.dot(r)).distance_to(d1)
	var look_ok := true
	for c in cams:
		look_ok = look_ok and (-c.global_transform.basis.z).angle_to(c.aim_dir()) < 0.0001
	_ok("camera: a left shot's is the right shot's mirrored, over the other shoulder (#88)", d0.dot(r) > 0.5
			and d1.dot(r) < -0.5 and mirrored < 0.001 and look_ok, "right shot %.2f m right, left shot %.2f m left, %.4f m from a mirror image"
			% [d0.dot(r), -d1.dot(r), mirrored])
	var first: Array[float] = []
	var total: Array[float] = []
	for c in cams:
		var y0 := c.yaw
		c.quick_turn()
		c.steer(Vector2.ZERO, 0.05, null)
		first.append(wrapf(c.yaw - y0, -PI, PI))
		for i in 60:
			c.steer(Vector2.ZERO, 1.0 / 60.0, null)
		total.append(absf(wrapf(c.yaw - y0, -PI, PI)))
		c.queue_free()
	_ok("quick turn: toward the camera's shoulder, right for a right shot, left for a left one, 180 degrees (#88)",
			first[0] < -0.01 and first[1] > 0.01 and absf(total[0] - PI) < 0.03 and absf(total[1] - PI) < 0.03,
			"right shot %+.0f deg after 0.05 s, left shot %+.0f deg; %.0f and %.0f in all" % [rad_to_deg(first[0]),
			rad_to_deg(first[1]), rad_to_deg(total[0]), rad_to_deg(total[1])])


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
	# 8 s of play, longer if a goal cut it short; at least 400 frames with the puck away from the skater (#299: with 120, 4 s
	# of it, one fast rush across the picture decided the median: the camera glides after the puck, about 5 degrees behind)
	while tick < 60 * 8 or (off.size() < 400 and tick < 60 * 60):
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
	# #62, the owner: "remove focus on puck from Y, keep it on L3. ... "Class ability" will go to Y". Y on the gamepad,
	# for real: held, it is only factions (the join screen's) and the class ability; it fills the ability press and
	# nothing else, the puck cam stays off, and the factions, the mode and P1's camera stay. P2 plays whichever skater
	# their card is (#13: the cards stay put): here the Ranger. (A skater with no ability: _ability_checks.)
	var p2_id := -1
	for id in game.humans:
		if game.humans[id] == "pad0":
			p2_id = id
	var pc3: PlayerCam = game.split.cams[p2_id]
	var c3: Controls = game.controls["pad0"]
	var f0: Array = game.factions.duplicate()
	var p2s: Skater = m.skaters[p2_id]
	_pad_y(true)
	var held := []
	for k in c3.held():
		if c3.held()[k]:
			held.append(String(k))
	var it := Intent.new()
	c3.fill(it, ["ability", "factions", "skin"] as Array[String], Vector3.RIGHT, Vector3.FORWARD)   # (#361: skin, the join screen's)
	var only := it.ability and it.move == Vector3.ZERO and not (it.check or it.body or it.pass_held or it.shoot or it.sprint
			or it.stop)
	game.step_tick(DT)
	var on := pc3.puck_cam
	var toast: String = game.hud.match_state().toast
	_pad_y(false)
	game.step_tick(DT)
	_ok("Y on a gamepad no longer turns the puck cam on (#62)", not on and not toast.contains("PUCK CAM ON"),
			"puck cam %s, toast \"%s\"" % [on, toast])
	_ok("Y in a match is the class ability press and nothing else (P2, the %s: %s)" % [p2s.name, p2s.look],
			held == ["ability", "factions", "skin"] and only and p2s.ability() == "arrow" and game.factions == f0
			and game.mode == game.Mode.MATCH and not pc.puck_cam,
			"held %s, intent: ability only %s, factions %s" % [held, only, game.factions])
	# #109, the owner: "add a toggle for puck cam on L3. I keep hitting it by accident." Settings' "Puck cam on L3",
	# off by default: L3 for real does nothing, and the pause card says "L3 off"; F on the keyboard still toggles it.
	var row_l3: Array = UiText.control("Puck cam")
	_ok("Puck cam on L3 is off by default; the pause card and practice say \"%s\" (#109)" % UiText.cam_off(),
			Settings.val("l3_puck_cam") == false and Settings.text_of("l3_puck_cam") == "Off" and not c3.l3_cam
			and UiText.keys(row_l3, "pad0") == "" and _cam_pad_text(game.menus) == UiText.cam_off(),
			"%s, card \"%s\"" % [Settings.text_of("l3_puck_cam"), _cam_pad_text(game.menus)])
	game.hud.toast("", UiTheme.TEXT, 0.01)
	_tap_pad(JOY_BUTTON_LEFT_STICK)
	var l3_off_toast: String = game.hud.match_state().toast
	_ok("L3 with the setting off: no puck cam, no toast (#109)", not pc3.puck_cam and not l3_off_toast.contains("PUCK CAM"),
			"puck cam %s, toast \"%s\"" % [pc3.puck_cam, l3_off_toast])
	var kb_id := -1
	for id in game.humans:
		if game.humans[id] == "kb1":
			kb_id = id
	var pc_kb: PlayerCam = game.split.cams[kb_id]
	var kb_was := pc_kb.puck_cam
	_tap_key(KEY_F)
	var f_on := pc_kb.puck_cam
	_tap_key(KEY_F)
	_ok("F on the keyboard toggles the puck cam with the L3 setting off (#109)", f_on != kb_was and pc_kb.puck_cam == kb_was,
			"%s, then %s" % [f_on, pc_kb.puck_cam])
	# Switched on from the settings screen (as a person: the row stepped), L3 for real toggles it: on, then off.
	game.pause()
	game.menus.press("settings_p")
	(game.menus._setting_rows["l3_puck_cam"] as UiOption).stepped.emit(1)
	var on_text := Settings.text_of("l3_puck_cam")
	game.menus.back()
	var card_on := _cam_pad_text(game.menus)
	game.menus.press("resume")
	game.step_tick(DT)   # (the tick after a menu button drops its presses)
	_tap_pad(JOY_BUTTON_LEFT_STICK)
	var l3_on := pc3.puck_cam
	var l3_toast: String = game.hud.match_state().toast
	_tap_pad(JOY_BUTTON_LEFT_STICK)
	_ok("Puck cam on L3 On: the pause card says L3; L3 on a gamepad: puck cam on, then off (#15, #62, #109)", on_text == "On"
			and c3.l3_cam and card_on == "L3" and l3_on and not pc3.puck_cam,   # (the toast: a bot's swing can talk over it)
			"%s, card %s, %s, %s" % [on_text, card_on, l3_on, l3_toast])
	Settings.put("l3_puck_cam", false)
	game.setting_changed("l3_puck_cam")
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


## The tournament (#306), from the front menu on a real gamepad: the start screen's rows, a lord, BEGIN, the bracket, a
## first match won, the second with a teammate for the keyboard, left midway and played again, a loss that ends it, a new
## run won to the crown. Nothing is written (a run with user args).
func _tournament_checks(menus: Menus) -> void:
	game.enter_menu()
	game.controls["pad0"] = Controls.new("pad0")
	menus.last_dev = "pad0"
	var saves_was := Settings.saves
	var file_was := FileAccess.get_modified_time(Tournament.PATH) if FileAccess.file_exists(Tournament.PATH) else 0
	var factions_was: Array = game.factions.duplicate()
	var arena_was := _arena_kind()
	menus.press("play")
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	var under := str(menus.state().focus)
	await _tap_ui(JOY_BUTTON_A)
	_ok("tournament: LORDS' TOURNAMENT under the match with bots; with no run on, it opens the start screen", under == "tournament"
			and menus.screen == "tour_start" and str(menus.state().focus) == "tour_row0", "%s, %s" % [under, menus.state().focus])
	# The rows with left / right, down to the lords (the crest the cursor is on is picked), BEGIN.
	await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	var view: TournamentView = menus.tour_view
	var level_was := view.difficulty
	for k in 4:
		await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	var on_bots := str(menus.state().focus)
	await _tap_ui(JOY_BUTTON_DPAD_RIGHT)   # #330: the bots' level, one step down from the setting's
	var level := wrapi(level_was, 0, Bot.LEVEL_NAMES.size()) + 1
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	var st := view.state()
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	var on_begin := str(menus.state().focus)
	await _tap_ui(JOY_BUTTON_DPAD_UP)
	var back_up := view.lord
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	_ok("tournament: the D-pad changes your class, picks the third lord and comes to BEGIN; up again keeps the lord",
			st.rows.slice(0, 4) == ["Paladin", "Barbarian", "Rogue", "Realm"] and st.lord == 2 and on_begin == "tour_begin" and back_up == 2,
			"%s, lord %d, then %d, %s" % [str(st.rows), st.lord, back_up, on_begin])
	_ok("tournament: the start screen's Bots row (#330) begins at the setting's level and the D-pad steps it",
			level_was == int(Settings.val("difficulty")) and on_bots == "tour_row4" and st.rows[4] == TournamentView.level_name(level)
			and view.difficulty == level, "%s on %s, %s" % [str(st.rows), on_bots, TournamentView.level_name(level_was)])
	await _tap_ui(JOY_BUTTON_A)
	var t: Tournament = game.tour
	_ok("tournament: BEGIN draws the bracket: 32 teams, yours with your lord, PLAY in focus", t != null and menus.screen == "tour_bracket"
			and t.lord_of(0) == 2 and t.my_roles == ["paladin", "heavy", "rogue"] and str(menus.state().focus) == "tour_play"
			and "ROUND OF 32" in view.state().texts, str(menus.state().focus))
	_ok("tournament: the run keeps that level and the bracket says it (#330)", t.difficulty == level
			and ("Bots: %s." % TournamentView.level_name(level)) in view.state().texts and view.state().class == "Paladin",
			"%d, %s" % [t.difficulty, str(view.state().texts).left(120)])
	# The first match: you, two bots, the rival's three in the other faction; the round's arena; the rival's stars.
	var foe: Dictionary = t.teams[t.rival()]
	await _tap_ui(JOY_BUTTON_A)
	var m: Match = game.m
	_ok("tournament: PLAY starts the match: your three against theirs, the gamepad on your skater, the round's arena",
			game.mode == game.Mode.MATCH and range(3).all(func(i): return m.skaters[i].role == t.my_roles[i] and m.skaters[3 + i].role == foe.roles[i])
			and game.humans.keys() == [0] and game.factions == ["realm", "greenskins"] and m.skaters[0].form.is_empty()
			and (foe.strength == 3) == m.skaters[3].form.is_empty() and _arena_kind() == ["castle", "tavern", "elven"][Tournament.ARENAS[0] - 1]
			and is_equal_approx(m.clock, Match.LENGTH), "%s, humans %s, arena %s" % [str(m.skaters.map(func(s): return s.role)), str(game.humans.keys()), _arena_kind()])
	_ok("tournament: the match's bots play at the run's level (#330)", m.difficulty == level, str(m.difficulty))
	_tour_end_match([3, 1])
	_ok("tournament: won: the final score with CONTINUE, no rematch, and the round is settled already", game.mode == game.Mode.OVER
			and menus.screen == "over" and (menus._buttons["rematch"] as Button).text == "CONTINUE"
			and not (menus._buttons["over_menu"] as Button).visible and t.round_now() == 1 and int(t.my_game(0).w) == 0 and _tour_horn,
			"%s, %s" % [menus.screen, (menus._buttons["rematch"] as Button).text])
	await _tap_ui(JOY_BUTTON_A)
	# #312: the camp: the cursor on a card that can be had, A buys it, one a page; saved at once; B goes on to the bracket,
	# CAMP comes back.
	var focus1 := str(menus.state().focus)
	t.gold = 400
	var camp_up := menus.screen == "tour_camp" and focus1.begins_with("camp_card")
	var want: Array = t.page(0)[0]
	view.camp.open().grab_focus()
	await _tap_ui(JOY_BUTTON_A)
	var mine: Array = t.cards[0].duplicate()
	await _tap_ui(JOY_BUTTON_A)
	var again: bool = t.cards[0] == mine
	var paid := t.gold
	for k in 3:
		await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	var on_mate := str(menus.state().focus)
	await _tap_ui(JOY_BUTTON_A)
	_ok("camp: CONTINUE after a win opens it on a card; A buys one for you and one for a teammate, once each", camp_up and mine == [want[1]] and again
			and paid == 400 - Camp.price(want[1]) and on_mate == "camp_card3" and t.cards[1].size() + t.cards[2].size() == 1
			and "taken" in view.state().texts, "%s, %s, %s, %d gold" % [focus1, str(t.cards), on_mate, t.gold])
	menus.back()
	var there := menus.screen
	menus.press("tour_camp")
	var back_in := menus.screen
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	var foot := str(menus.state().focus)
	await _tap_ui(JOY_BUTTON_A)
	_ok("camp: back goes on to the bracket, CAMP returns, and the foot leads to the bracket", there == "tour_bracket" and back_in == "tour_camp"
			and foot == "camp_on" and menus.screen == "tour_bracket", "%s %s %s %s" % [there, back_in, foot, menus.screen])
	_ok("tournament: CONTINUE: the bracket with the round's 16 results, the next opponent", menus.screen == "tour_bracket"
			and (t.results[0] as Array).size() == 16 and "ROUND OF 16" in view.state().texts and game.m == null and not game.tour_on,
			menus.screen)
	# #330: YOUR CLASS under PLAY changes your class for the matches to come (the cards stay with the skater).
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	var on_class := str(menus.state().focus)
	await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	var all_classes := UiText.classes()
	var next_class: String = all_classes[wrapi(all_classes.find("paladin") + 1, 0, all_classes.size())]
	var class_row := str(view.state().class)
	var class_focus := str(menus.state().focus)
	# The keyboard takes the second teammate; the match left midway is there to play again.
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	var mates: Array = view.state().mates
	game.tour_play("pad0")
	m = game.m
	_ok("tournament: YOUR CLASS on the bracket changes your class for the next match, the cursor stays on it (#330)",
			on_class == "tour_class" and class_focus == "tour_class" and t.my_roles[0] == next_class
			and class_row == UiText.class_name_of(next_class).capitalize() and m.skaters[0].role == next_class
			and (t.teams[0].roles as Array) == t.my_roles and not t.cards[0].is_empty(),
			"%s, %s, %s, skater 0 %s" % [on_class, class_row, str(t.my_roles), m.skaters[0].role])
	var cards_on: bool = not m.skaters[0].form.is_empty() and (m.skaters[1].form.is_empty() != m.skaters[2].form.is_empty())
	_ok("camp: the next match is played with the cards", cards_on)
	var two: bool = game.humans.size() == 2 and game.humans.has(0) and game.humans.has(2)
	_run(3.0)
	game.pause()
	var note := menus._pause_note.text
	game.enter_menu()
	_ok("tournament: a teammate can be another person's; leaving a match says it starts over, and the run waits", mates == ["Bot", "Keyboard + mouse"]
			and two and "starts over" in note and t.round_now() == 1 and menus.screen == "front" and game.joined.is_empty()
			and game.factions == factions_was, "%s, humans two: %s, round %d" % [str(mates), two, t.round_now()])
	menus.press("tournament")
	var home := menus.screen
	menus.press("tour_continue")
	_ok("tournament: TOURNAMENT with a run on offers CONTINUE (to the camp) or NEW", home == "tour_home" and menus.screen == "tour_camp", home)
	game.tour_play("pad0")
	var by := t.rival()
	_tour_end_match([1, 2])
	var said := (menus._buttons["rematch"] as Button).text
	game.rematch()
	_ok("tournament: lost: out, by whom, and who took the crown", said == "CONTINUE" and menus.screen == "tour_end" and t.over() and not t.won()
			and t.out_by == by and "KNOCKED OUT" in view.state().texts and t.champion() > 0, str(view.state().texts))
	menus.press("tour_see")
	var seen := menus.screen
	menus.back()
	_ok("tournament: SEE THE BRACKET and back", seen == "tour_bracket" and menus.screen == "tour_end", seen)
	# A new run, as the Greenskins, all the way.
	menus.press("tour_new")
	view.roles = ["monk", "cleric", "druid"]
	view.faction = "greenskins"
	menus.press("tour_begin")
	t = game.tour
	var kinds := []
	for r in 5:
		game.tour_play("pad0")
		kinds.append(_arena_kind())
		_tour_end_match([2, 0])
		game.rematch()
	_ok("tournament: five wins: the crown, the final in the castle", t.won() and menus.screen == "tour_end" and "THE CROWN IS YOURS" in view.state().texts
			and kinds[4] == "castle" and kinds[0] != "castle", "%s %s" % [str(kinds), str(view.state().texts).left(160)])
	menus.back()
	menus.press("tournament")
	_ok("tournament: a finished run is over: TOURNAMENT starts a new one", menus.screen == "tour_start", menus.screen)
	menus.back()
	menus.press("play_bots")
	menus.press("lobby_back") if menus._buttons.has("lobby_back") else game.enter_menu()
	var file_now := FileAccess.get_modified_time(Tournament.PATH) if FileAccess.file_exists(Tournament.PATH) else 0
	_ok("tournament: left as it was found: the factions, the arena, nothing written", game.factions == factions_was and _arena_kind() == arena_was
			and Settings.saves == saves_was and file_now == file_was, "%s, %s" % [str(game.factions), _arena_kind()])
	_tour_online_checks(menus)
	# A match outside it is none of its business.
	game.enter_menu()
	game._start_match(true, {"lines": [["heavy", "ranger", "rogue"], ["heavy", "ranger", "rogue"]]})
	_ok("tournament: another match has nothing of it", game.tour_log == {} and range(8).all(func(i): return game.m.skaters[i].form.is_empty())
			and (game.m.wits[1] as Dictionary).is_empty())
	game.enter_menu()


## The tournament with friends online (#318), both ends of it by hand (tools/net_check.py plays it over the wire): what the
## host does with what guests ask, and what a guest's PC does with the host's run.
func _tour_online_checks(menus: Menus) -> void:
	var view: TournamentView = menus.tour_view
	game.tour = Tournament.begin(5, ["ranger", "heavy", "rogue"], 1)
	var mine: Tournament = game.tour
	menus.last_dev = "kb1"
	game.enter_menu("tour_bracket")
	game.net.role = Net.Role.HOST   # (no socket: nothing is sent)
	game.tour_asked("net5:pad0", {"take": 0})
	game.tour_asked("net6:kb1", {"take": 0})
	var first: Array = game.tour_mates.duplicate()
	game.tour_asked("net6:kb1", {"take": 1})
	game.tour_asked("net7:kb1", {"take": 7})
	_ok("online run: friends take a free teammate each, never one that's taken", first == ["net5:pad0", ""]
			and game.tour_mates == ["net5:pad0", "net6:kb1"] and view.state().mates == ["Friend online", "Friend online"], str(game.tour_mates))
	game.tour_play("kb1")
	var people: Dictionary = game.match_people.duplicate()
	game.m.box.rows[1][BoxScore.GOALS] = 3
	_tour_end_match([3, 1])
	_ok("online run: the match has all three people in it, and a friend's goals count for the gold", people.size() == 3
			and str(people.get(1, {}).get("device")) == "net5:pad0" and str(people.get(2, {}).get("device")) == "net6:kb1" and int(mine.night.get("points", 0)) >= 300,
			"%s, %s" % [str(people), str(mine.night)])
	mine.gold = 900
	game.rematch()
	var role: int = game.net.role
	var page: Array = mine.page(1)
	var his := page.filter(func(c): return int(c[0]) == 1)
	var other := page.filter(func(c): return int(c[0]) == 2)
	if not other.is_empty():
		game.tour_asked("net5:pad0", {"buy": page.find(other[0]), "card": other[0][1]})
	game.tour_asked("net5:pad0", {"buy": 0, "card": "no such card"})
	var none: bool = mine.cards == [[], [], []]
	if not his.is_empty():
		game.tour_asked("net5:pad0", {"buy": page.find(his[0]), "card": his[0][1]})
	_ok("online run: still hosting at the camp; a friend buys for their own skater only", role == Net.Role.HOST and menus.screen == "tour_camp"
			and none and (his.is_empty() or mine.cards[1] == [his[0][1]]), str(mine.cards))
	# #330: a friend picks the class of the teammate they play, nobody else's, and only a class there is.
	game.tour_asked("net6:kb1", {"role": "monk", "spot": 1})
	game.tour_asked("net6:kb1", {"role": "no such class", "spot": 2})
	var roles_mid: Array = mine.my_roles.duplicate()
	game.tour_asked("net6:kb1", {"role": "monk", "spot": 2})
	game.tour_asked("net5:pad0", {"role": "cleric", "spot": 1})
	game.tour_play("kb1")
	var lineup: Array = game.m.skaters.slice(0, 3).map(func(s): return s.role)
	var played_by := str(game.match_people.get(2, {}).get("device"))
	game.enter_menu("tour_bracket")
	_ok("online run: a friend changes the class of their own teammate only, and plays it next match (#330)",
			roles_mid == ["ranger", "heavy", "rogue"] and mine.my_roles == ["ranger", "cleric", "monk"]
			and lineup == ["ranger", "cleric", "monk"] and played_by == "net6:kb1", "%s, then %s, match %s" % [str(roles_mid), str(mine.my_roles), str(lineup)])
	game.tour_peer_left("net5:")
	_ok("online run: a friend who leaves gives the teammate back to a bot", game.tour_mates == ["", "net6:kb1"])
	var net: Net = game.net
	net._peers = {6: {"ok": true, "build": {}, "kick": -1, "who": "max", "run": "a", "devs": ["kb1"]}}
	net._on_disconnected(6)
	var dropped: Array = game.tour_mates.duplicate()
	net._peers[8] = {"ok": true, "build": {}, "kick": -1, "who": "max", "run": "a", "devs": ["kb1"]}
	net._give_back(8)
	_ok("online run: a friend whose line dropped gets the same teammate back (#529)", dropped == ["", ""]
			and game.tour_mates == ["", "net8:kb1"], "%s, then %s" % [dropped, game.tour_mates])
	net._peers.clear()
	net._seats.clear()
	# A guest: the host's run on this PC's screens, its own run untouched underneath.
	game.net.role = Net.Role.OFF
	game.tour_mates = ["", ""]
	game.enter_menu()
	var theirs := Tournament.begin(8, ["monk", "cleric", "druid"], 3)
	theirs.settle(4, 0, false, 200, false)
	theirs.gold = 900
	game.net.role = Net.Role.CLIENT
	game.net.my_id = 5
	game.net_tour({"run": theirs.to_dict(), "mates": ["net5:kb1", ""], "go": "tour_camp"})
	var camp := menus.screen
	var not_mine: bool = range(3).all(func(i): return game.tour_cannot_buy(0, i) != "")
	var kept: bool = theirs.gold == game.tour.gold and not game.tour_redeal()
	menus.back()
	var st := view.state()
	_ok("online run: a guest sees the host's camp and bracket, can't buy the host's cards, and has no PLAY", camp == "tour_camp" and not_mine
			and kept and menus.screen == "tour_bracket" and st.mates == ["You", "Bot"] and not "PLAY" in st.texts, "%s %s" % [camp, str(st.mates)])
	_ok("online run: a guest's bracket has YOUR CLASS for the teammate they play and says the host's bots' level (#330)",
			st.class == "Cleric" and ("Bots: %s (the host's).   The host starts the match. Pick a teammate to play it, again to give it up." % TournamentView.level_name(theirs.difficulty)) in st.texts,
			"%s, %s" % [st.class, str(st.texts).left(200)])
	game.net_tour({"run": "rubbish", "mates": 4})
	game.net_tour({"run": theirs.to_dict(), "mates": ["net5:kb1", ""], "go": "settings"})
	_ok("online run: nonsense from the other end does nothing", menus.screen == "tour_bracket" and game.tour.gold == 900, menus.screen)
	game.net_lost("The host left the game.")
	game.net.role = Net.Role.OFF
	_ok("online run: the host leaves: a word about it, and this PC's own run is back", menus.screen == "notice" and game.tour == mine
			and not game.tour_guest and game.tour_mates == ["", ""], menus.screen)
	menus.press("notice_ok")


## #563: a tournament between people, two of them on this PC: the hall, one match with one a side and nobody else on the ice, the
## bracket, the winner; then one whose player is gone for good.
func _cup_checks(menus: Menus) -> void:
	game.enter_menu()
	for dev in ["pad0", "kb1"]:
		if not game.controls.has(dev):
			game.controls[dev] = Controls.new(dev)
	var factions_was: Array = game.factions.duplicate()
	menus.last_dev = "pad0"
	menus.press("player_cup")
	var c: Cup = game.cup.cup
	_ok("cup: it opens with you on the first team, four teams of three, and says what is missing", menus.screen == "cup_hall" and c.teams == 4
			and c.side == 3 and c.seat_of("pad0") == Vector2i(0, 0) and "3 teams have nobody yet." in menus.cup_view.state().texts, str(menus.cup_view.state().note))
	menus.press("cup_start")
	_ok("cup: START waits for somebody on every team", menus.screen == "cup_hall" and not c.begun())
	game.cup.resize(2, 1)
	menus.last_dev = "kb1"
	menus.press("cup_seat3")
	_ok("cup: another device on this PC takes a seat of its own", c.seat_of("kb1") == Vector2i(1, 0) and c.people() == 2, str(c.seat_of("kb1")))
	var was := String(c.person("kb1").role)
	menus.cup_view._step_class(1)
	_ok("cup: the class row steps the class of whoever uses it", c.person("kb1").role != was and c.person("pad0").role == Cup.FIRST[0])
	menus.press("cup_start")
	var pair := c.pair()
	_ok("cup: START draws the bracket", menus.screen == "cup_bracket" and pair.size() == 2 and str(menus.state().focus) == "cup_play", str(menus.state().focus))
	menus.press("cup_play")
	var m: Match = game.m
	var on := m.skaters.filter(func(s: Skater) -> bool: return not s.is_goalie() and not m.sits_out(s.id)).map(func(s: Skater) -> int: return s.id)
	_ok("cup: PLAY: one skater a side, each a person's, the other four are off the ice", game.mode == game.Mode.MATCH and on == [1, 4]
			and game.humans.size() == 2 and game.humans.has(1) and game.humans.has(4), "%s %s" % [on, game.humans])
	_run(4.0)
	_ok("cup: it is played to a faceoff and on", m.phase == Match.Phase.PLAY, str(m.phase))
	_tour_end_match([1, 3])
	var winner: int = pair[1]
	_ok("cup: at the end the winners' name and the round, and CONTINUE", game.mode == game.Mode.OVER and menus._over_title.text == Cup.team_name(winner).to_upper() + " WIN THE TOURNAMENT"
			and (menus._buttons["rematch"] as Button).text == "CONTINUE" and c.champion() == winner, menus._over_title.text)
	menus.press("rematch")
	_ok("cup: CONTINUE: the bracket with who won it", menus.screen == "cup_bracket" and "THE TOURNAMENT IS WON" in menus.cup_view.state().texts and game.m == null
			and not game.cup.on and game.factions == factions_was, menus.screen)
	menus.press("cup_again")
	_ok("cup: PLAY ANOTHER: the hall, everybody in their seats", menus.screen == "cup_hall" and game.cup.cup.people() == 2 and not game.cup.cup.begun())
	menus.press("cup_start")
	menus.press("cup_play")
	_run(3.0)
	c = game.cup.cup
	pair = c.pair()
	c.seats[pair[1]][0].here = false   # (as when a PC is gone, CupRun.peer_left)
	_run(1.0)
	var gone: bool = game.m.sits_out(4)
	c.seats[pair[1]][0].here = true
	_run(4.0)
	_ok("cup: somebody whose PC is gone is off the ice, and on again once it is back", gone and not game.m.sits_out(4))
	c.seats[pair[1]][0].here = false
	_run(CupRun.AWAY_SECS + 1.0)
	_ok("cup: a team with nobody left gives the match up after a while", game.m == null and menus.screen == "cup_bracket" and c.champion() == pair[0]
			and c.results[0][0].how == "walkover", menus.screen)
	# #566: bots
	menus.press("cup_again")
	var levels := []
	for i in 6:
		menus.cup_view._bots.stepped.emit(1)
		levels.append(menus.cup_view._bots.value_text())
	_ok("cup: the Bots row: none, Easy to Expert, round again", levels == ["Easy", "Normal", "Hard", "Expert", "None", "Easy"], str(levels))
	menus.cup_view._bots.stepped.emit(-1)
	game.cup._do("kb1", {"seat": -1})
	game.cup._do("pad0", {"seat": 0})   # (one person, on the first team)
	game.cup.resize(4, 2)
	menus.focus_on("cup_seat1")
	menus.cup_view.turn(1)
	menus.press("cup_bot3_next")
	menus.press("cup_bot3_next")
	c = game.cup.cup
	_ok("cup: Q / E on a free seat, or its arrows, set that one's bot", c.bot_at(0, 1) == UiText.classes()[0] and c.bot_at(1, 0) == UiText.classes()[1] and c.bot_at(1, 1) == ""
			and str(menus.state().focus) == "cup_seat1" and (menus._buttons["cup_seat1"] as Button).text.begins_with("BOT"), (menus._buttons["cup_seat1"] as Button).text)
	menus.press("cup_start")
	_ok("cup: START still waits for a team with nobody, not even a bot", menus.screen == "cup_hall")
	game.cup.step_level(-1)
	while c.bots != 4:
		game.cup.step_level(1)
	menus.press("cup_start")
	if c.bots_only():
		c.order = c.order.slice(2) + c.order.slice(0, 2)   # (the person's match first)
	if not c.bots_only():
		menus.press("cup_play")
		m = game.m
		var plays := m.skaters.filter(func(s: Skater) -> bool: return not s.is_goalie() and not m.sits_out(s.id)).map(func(s: Skater) -> int: return s.id)
		var from := {}
		for id in plays:
			from[id] = m.skaters[id].pos
		_run(8.0)
		var still := plays.filter(func(id: int) -> bool: return not game.humans.has(id) and m.skaters[id].pos.distance_to(from[id]) < 0.5)
		_ok("cup: two a side, one of the four a person's: the bots skate, by the level picked", plays.size() == 4 and game.humans.size() == 1 and still.is_empty() and m.difficulty == 4,
				"%s, people %s, standing %s, level %d" % [plays, game.humans.keys(), still, m.difficulty])
		_tour_end_match([4, 2])
		menus.press("rematch")
	_ok("cup: a match between bots alone can be watched or skipped", c.bots_only() and "WATCH" == (menus._buttons["cup_play"] as Button).text and menus._buttons.has("cup_skip"))
	menus.press("cup_skip")
	_ok("cup: SKIP: it has a score and a winner, the final is next", menus.screen == "cup_bracket" and not c.results[0][0].is_empty() and not c.results[0][1].is_empty()
			and c.next() == [1, 0], str(c.results))
	menus.press("cup_leave")
	_ok("cup: out of it: back on its card, nothing left on", menus.screen == "play" and menus.state().focus == "player_cup" and game.cup.cup == null and not game.cup.on, menus.screen)


## The match on goes to its end with this score.
func _tour_end_match(score: Array) -> void:
	_tour_horn = false
	for k in 60 * 8:
		if game.m.phase == Match.Phase.PLAY:
			break
		game.step_tick(DT)
	game.m.score.assign(score)
	game.m.clock = 0.01
	for k in 60 * 10:
		if game.mode == game.Mode.OVER:
			break
		game.step_tick(DT)
		if game.ending != null and not _tour_horn:   # (#485: at the horn, not with the score screen)
			_tour_horn = not game._tour_end.is_empty()
	game.step_frame(DT)


## A short bots' match with a goal in it, recorded: [the bytes, per tick [the puck, the score, the clock, the events' kinds], the goal's tick].
func _recording(secs: float) -> Array:
	for with in [5, 6, 7, 8, 9, 10]:      # (one that ends at the horn, not on an overtime goal: that goes straight to the score)
		var got := _recorded(secs, with)
		if int(got[3]) != Match.Phase.GOAL:
			return got
	return _recorded(secs, 5)


func _recorded(secs: float, with: int) -> Array:
	var m := Match.new([["heavy", "ranger", "rogue"], ["heavy", "ranger", "rogue"]], ["greenskins", "realm"], {}, with)
	m.clock = secs
	var was := m.phase
	var f := MatchFile.new()
	f.begin(m, {"title": "a test"})
	var seen: Array = []
	var goal := -1
	while m.phase != Match.Phase.OVER and seen.size() < 60 * 300:    # (#360: an overtime may run long)
		was = m.phase
		if goal < 0 and m.phase == Match.Phase.PLAY and m.phase_t > 6.0:
			_slide_in(m)
		var its: Array = []
		for i in 6:
			its.append(Bot.think(m, i))
		m.step(its)
		var kinds: Array = []
		for e in m.events:
			kinds.append(String(e["kind"]))
			if kinds[-1] == "goal":
				m.goal_hold = HatShower.hold(int(e.get("n", 0)), Replay.cheer_of(m))
				goal = seen.size() if goal < 0 else goal
		f.add(m)
		seen.append([m.puck.pos, m.score.duplicate(), m.clock, kinds])
	return [f.bytes(true), seen, goal, was]


## A recorded match (#349) on a real gamepad and the keyboard: found from the front menu, the game's own recording opens; then
## a short one: what is shown is what was recorded, the goal and its replay, pause, 10 s back and on, the speeds, the
## final score, again, leave. A damaged file is refused in words. No log, no settings, nothing of the player's is written.
func _watch_checks(menus: Menus, hud: Hud) -> void:
	game.enter_menu()
	game.controls["pad0"] = Controls.new("pad0")
	var saves_was := Settings.saves
	var factions_was: Array = game.factions.duplicate()
	menus.press("learn")
	var way: Array = []
	for k in 8:
		way.append(str(menus.state().focus))
		if way[-1] == "watch":
			break
		await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	_ok("watch: WATCH A MATCH under LEARN, the d-pad gets there; under it what it is", way[-1] == "watch"
			and "Perfect team" in menus._learn_text.text, " > ".join(way))
	await _tap_ui(JOY_BUTTON_B)
	await _tap_ui(JOY_BUTTON_DPAD_DOWN)
	await _tap_ui(JOY_BUTTON_DPAD_RIGHT)
	var last := str(menus.state().focus)
	await _tap_ui(JOY_BUTTON_DPAD_LEFT)
	_ok("front menu: SETTINGS and QUIT share the last row, under LEARN", last == "quit" and str(menus.state().focus) == "settings", last)
	menus.press("learn")
	menus.focus_on("watch")
	await _tap_ui(JOY_BUTTON_A)
	game.step_tick(DT)
	var m: Match = game.m
	_ok("watch: A plays the game's own recording, two perfect teams", game.mode == game.Mode.MATCH and game.watch != null and game.humans.is_empty()
			and m != null and game.watch.file.ticks > 60 * 60, menus._notice_text.text if game.watch == null else "%s long, %s" % [
			WatchMatch.clock(game.watch.file.ticks), game.watch.file.head["score"]])
	if game.watch != null:
		_run(6.0)
		await _tap_pad(JOY_BUTTON_B)
	_ok("watch: B leaves, back on its button", game.mode == game.Mode.MENU and game.m == null and game.watch == null and game.watch_bar == null
			and str(menus.state().focus) == "watch", str(menus.state().focus))
	# The short one, tick for tick
	var rec := _recording(16.0)
	var path := OS.get_temp_dir().path_join("frostbreak_flow_%d.fbmatch" % OS.get_process_id())
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_buffer(rec[0])
	out.close()
	var seen: Array = rec[1]
	game.start_watch(path)
	game.step_tick(DT)
	await process_frame
	m = game.m
	var w: WatchMatch = game.watch
	_ok("watch: a recording's own sides, no log, its bar along the bottom", m != null and m.factions == ["greenskins", "realm"] and game._log == null
			and game.watch_bar.visible and root.get_visible_rect().encloses(game.watch_bar.state().rect), str(game.watch_bar.state()))
	var off := 0
	var replayed := false
	var goal_at: int = rec[2]
	game.event_counts.clear()
	while w.at < goal_at + 330:   # (past the longest celebration: Replay.CHEER_TIME)
		var want: Array = seen[w.at]
		if m.puck.pos.distance_to(want[0]) > 0.001 or m.score != want[1] or absf(m.clock - float(want[2])) > 0.001:
			off += 1
		game.step_tick(DT)
		if w.at % 4 == 0:
			game.step_frame(DT * 4.0)
		replayed = replayed or game.replay.active
	var goals := 0
	for k in range(1, w.at + 1):
		goals += (seen[k][3] as Array).count("goal")
	_ok("watch: the puck, the score and the clock tick for tick as recorded; the goal, its banner and its replay", off == 0 and replayed
			and int(game.event_counts.get("goal", 0)) == goals and goals == 1 and m.score == seen[w.at][1], "%d of %d ticks off, replay %s" % [
			off, w.at, replayed])
	# Pause: nothing moves, the HUD stays; again: on
	await _tap_pad(JOY_BUTTON_A)
	var at := w.at
	_run(1.0)
	var still: bool = w.at == at and w.paused and game.watch_bar.state().pause == "Play"
	await _tap_key(KEY_SPACE)
	_run(0.5)
	_ok("watch: A pauses it, Space plays on", still and w.at >= at + 29 and w.at <= at + 32, "%d > %d" % [at, w.at])
	# The same with the mouse, on the button itself
	var spot: Vector2 = (game.watch_bar._buttons["pause"] as Button).get_global_rect().get_center()
	for k in 2:
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = spot
			click.global_position = spot
			click.pressed = down
			root.push_input(click, true)
			await process_frame
		game.step_tick(DT)
		still = still and w.paused == (k == 0)
	_ok("watch: a click on Pause does the same", still)
	# The speeds
	var went: Array = []
	for k in 4:
		at = w.at
		_run(1.0)
		went.append("%s %d" % [game.watch_bar.state().speed, w.at - at])
		if k == 1:
			await _tap_key(KEY_DOWN)
			await _tap_key(KEY_DOWN)
		else:
			await _tap_pad(JOY_BUTTON_Y)
	while w.pick != 1:
		game._watch_press("speed")
	_ok("watch: Y and the arrows step the speed: half, normal, double", went == ["Normal speed 60", "Double speed 120", "Half speed 30", "Normal speed 60"], str(went))
	# Back and on 10 s: the score and the clock with it, no banners left over
	game._watch_jump(w.file.ticks / 2)
	at = w.at
	await _tap_pad(JOY_BUTTON_LEFT_SHOULDER)
	var back := w.at
	var shown: bool = m.puck.pos.distance_to(seen[back][0]) < 0.001 and m.score == seen[back][1]
	await _tap_key(KEY_RIGHT)
	_ok("watch: LB goes back 10 s, the right arrow on again; everything stands as it did then", at - back in range(596, 601) and w.at - back in range(600, 605)
			and shown and m.puck.pos.distance_to(seen[w.at][0]) < 0.001 and not hud.match_state().replay, "%d > %d > %d" % [at, back, w.at])
	game._watch_jump(goal_at - 5)
	_run(5.5)
	var mid: bool = game.replay.active
	await _tap_pad(JOY_BUTTON_LEFT_SHOULDER)
	_ok("watch: back out of a goal's replay: live again, the goal not scored yet", mid and not game.replay.active and m.score == seen[w.at][1]
			and m.score[0] + m.score[1] == 0 and hud.match_state().banner == "", "replay %s, %s" % [mid, m.score])
	# To the end: the final score, again, the menu
	game._watch_jump(w.file.ticks - 90)
	_run(2.6)
	var last_look: bool = game.ending != null and game.mode == game.Mode.MATCH and not game.watch_bar.visible
	await _tap_pad(JOY_BUTTON_A)
	var over: Dictionary = menus.state()
	_ok("watch: the last look on the ice first, a button goes on to the score (#485)", last_look and game.mode == game.Mode.OVER)
	_ok("watch: the final score as recorded, WATCH AGAIN", game.mode == game.Mode.OVER and menus.screen == "over" and not game.watch_bar.visible
			and menus._over_score.text == "%d  -  %d" % [seen[-1][1][0], seen[-1][1][1]] and (menus._buttons["rematch"] as Button).text == "WATCH AGAIN"
			and not menus._over_title.text.begins_with("THE REC"), "%s, %s" % [menus._over_title.text, over.focus])
	await _tap_ui(JOY_BUTTON_A)
	game.step_tick(DT)
	var again: bool = game.mode == game.Mode.MATCH and game.watch != null and game.watch.at < 5
	await _tap_key(KEY_ESCAPE)
	_ok("watch: again from the start; Esc leaves, the teams as they were", again and game.mode == game.Mode.MENU and game.factions == factions_was
			and Settings.saves == saves_was, str(game.factions))
	# A damaged file, one of another version, none at all
	var bad: Array = []
	for how in 4:
		var b: PackedByteArray = (rec[0] as PackedByteArray).duplicate()
		if how == 0:
			b[b.size() / 2] ^= 255
		elif how == 1:
			b.resize(b.size() / 2)
		elif how == 2:
			b.encode_u32(8, 99)
		var g := FileAccess.open(path, FileAccess.WRITE)
		g.store_buffer(b)
		g.close()
		game.start_watch(path if how < 3 else path + ".none")
		bad.append(menus._notice_text.text if menus.screen == "notice" and game.m == null else "(shown?)")
		await _tap_ui(JOY_BUTTON_A)
	_ok("watch: a damaged, cut, newer or missing file says so and goes back to the menu", bad == [MatchFile.NOT_OURS, MatchFile.NOT_OURS,
			MatchFile.TOO_NEW, "There is no recorded match here."] and menus.screen == "front", str(bad))
	DirAccess.remove_absolute(path)
	# An ordinary match after it: its pause, its REMATCH
	game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "hand": 0.0}]
	game._start_match()
	_run(0.2)
	game.m.phase = Match.Phase.OVER
	game.m.score = [1, 0]
	game._show_over()
	_ok("watch: an ordinary match after it has REMATCH back", (menus._buttons["rematch"] as Button).text == "REMATCH" and game.watch == null)
	game.enter_menu()


func _main() -> void:
	game = GAME.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	var menus: Menus = game.menus
	var hud: Hud = game.hud
	_ok("front menu", menus.screen == "front" and menus.state().focus == "play", str(menus.state().focus))
	_onboarding_checks(menus)
	# Settings and back.
	menus.press("settings")
	_ok("settings opens on Arena", menus.screen == "settings" and menus.state().focus == "set_arena")
	menus.back()
	_ok("settings back to front", menus.screen == "front")
	# Join screen: the keyboard and a gamepad take spots, pick, swap factions.
	game.stage_now = true
	game.controls["pad0"] = Controls.new("pad0")
	game.apply_settings()
	for pad in [true, false]:
		await _settings_page_checks(menus, pad, "settings", "front")
	await _device_word_checks(menus)
	_developer_checks(menus)
	_rules_checks(menus, hud)
	_dev_overlay_checks(menus)
	_easy_pass_checks(menus)
	_arena_settings_checks(menus)
	_share_checks(menus)
	await _play_checks(menus)
	_party_checks(menus)
	menus.press("play_bots")
	_ok("join screen", game.mode == game.Mode.LOBBY and menus.screen == "lobby")
	# #251, the owner: "let players enter the game, choose a side, select a spot, then cycle between classes". Two devices
	# at once (the keyboard and a gamepad), each on its own step.
	_press("kb1", ["join"])
	_press("pad0", ["join"])
	_ok("A joins: one a side, each at the side step, on its first spot as the bot there", game.joined.size() == 2
			and game.joined[0].team == 0 and game.joined[1].team == 1 and game.joined[0].role == "heavy"
			and game.joined[1].role == "heavy" and GAME.step_of(game.joined[0]) == "side"
			and GAME.step_of(game.joined[1]) == "side" and _tag_on(menus, "P1") == 0 and _tag_on(menus, "P2") == 4
			and String(menus.state().slots[0].step).contains("P1: SIDE"), "%s; spot 0 says %s" % [str(game.joined),
			menus.state().slots[0].step])
	_ok("the top plank: each device and who has it (#251)", menus.state().devices.size() == 2
			and String(menus.state().devices[0]).contains("KB+M") and String(menus.state().devices[0]).contains("P1")
			and String(menus.state().devices[1]).contains("PAD 1") and String(menus.state().devices[1]).contains("P2"),
			str(menus.state().devices))
	# #44, the owner: "Let players choose if they want to be left or right handed in the pregame screen. And make the in
	# game handedness reflect that." Each person's panel says the side they shoot from, after the button that switches
	# it (H on the keyboard, X on a gamepad); until they pick, their class's usual side (on a Barbarian: right). A bot
	# has none. (Nobody picks until the last round, so the matches in between play as they always have.)
	var cards: Array = menus.state().slots
	_ok("join screen: each person's panel says the side they shoot from and the button that switches it (#44)",
			cards[0].hand == "Shoots: RIGHT" and cards[0].key == "H" and cards[4].hand == "Shoots: RIGHT"
			and cards[4].key == "X" and cards[1].hand == "" and cards[1].key == "",
			"%s; %s; a bot's: %s" % [_card_text(cards[0]), _card_text(cards[4]), _card_text(cards[1])])
	# The side step: left / right move the person across, to the same spot there if it's free; B there leaves; A joins
	# again.
	var p2: Dictionary = game.joined[1]
	_press("pad0", ["left"])
	var on_left: bool = p2.team == 0 and p2.spot == 1 and p2.role == "ranger" and _tag_on(menus, "P2") == 1 \
			and _card_names(menus)[4] == "BARBARIAN"
	_press("pad0", ["right"])
	var on_right: bool = p2.team == 1 and p2.spot == 1 and _tag_on(menus, "P2") == 5
	_press("pad0", ["team_prev"])
	var by_lb: bool = p2.team == 0
	_press("pad0", ["team_next"])
	_press("pad0", ["cancel"])
	var left_card: bool = game.joined.size() == 1 and _tag_on(menus, "P2") == -1
	_press("pad0", ["join"])
	p2 = game.joined[1]
	_ok("side step: left / right (and LB / RB) pick the side; B leaves, A joins again", on_left and on_right
			and by_lb and left_card and p2.team == 1 and GAME.step_of(p2) == "side" and game.mode == game.Mode.LOBBY,
			"left %s, right %s, LB %s, B left %s; again team %d" % [on_left, on_right, by_lb, left_card, p2.team])
	# The spot step: left / right walk team 1's spots as they stand (inner, middle, outer, goal), stopping at the ends; the
	# person is the class the bot there was, and the bots are back on the spots they leave.
	_press("pad0", ["join"])
	var at := [int(p2.spot)]
	for d in ["left", "left", "left", "right", "right", "right", "right", "left", "left"]:
		_press("pad0", [d])
		at.append(int(p2.spot))
	_ok("spot step: left / right along the side's spots and its goal, ends stop; the bots keep their classes (#251)",
			at == [0, 1, 2, 2, 1, 0, 3, 3, 0, 1] and GAME.step_of(p2) == "spot" and p2.role == "ranger"
			and _card_names(menus) == USUAL_SPOTS and _tag_on(menus, "P2") == 5
			and String(menus.state().slots[5].step).contains("P2: SPOT"), "%s; %s" % [str(at), str(_card_names(menus))])
	# The class step: A on; left / right walk every class in the sim's class data (UiText.classes(): a new class shows up
	# by itself), round and round, the plank, the panel and the model on the ice showing it. P1 is still at the side step
	# meanwhile: each person has their own.
	_press("pad0", ["join"])
	var classes := UiText.classes()
	var from := classes.find("ranger")
	var walk := []
	var shown_ok := GAME.step_of(p2) == "class" and GAME.step_of(game.joined[0]) == "side"
	for i in classes.size():
		_press("pad0", ["right"])
		var role: String = classes[(from + i + 1) % classes.size()]
		var c: Dictionary = menus.state().slots[5]
		walk.append(c.name)
		shown_ok = (shown_ok and p2.role == role and c.name == UiText.class_name_of(role) and String(c.step).contains("CLASS")
				and menus.state().cells[1].name == c.name and menus.state().cells[1].bars == UiText.bars(role)
				and _look_at(5) == Skins.default_of("%s_%s" % [game.factions[1], role]) and game.stage.spots[5].shown == _look_at(5))
	_press("pad0", ["left"])
	var wrapped: bool = p2.role == classes[wrapi(from - 1, 0, classes.size())]
	_press("pad0", ["right"])
	_ok("class step: left / right walk all %d classes round: the plank, the bars and the model on the ice"
			% classes.size(), shown_ok and wrapped and p2.role == "ranger" and game.joined[0].team == 0
			and walk.has(UiText.class_name_of("ranger")) and walk.has(UiText.class_name_of("paladin"))     # (#115, #123)
			and walk.has(UiText.class_name_of("sorcerer")) and walk.has(UiText.class_name_of("druid"))     # (#126, #141)
			and walk.has(UiText.class_name_of("cleric")) and walk.has("BARBARIAN") and not walk.has("GOALIE")   # (#175, #251)
			and not walk.has("SNIPER") and not walk.has("DANGLER")     # (#242: hidden)
			and GAME.step_of(game.joined[0]) == "side", " > ".join(PackedStringArray(walk)))
	# B goes back a step (class -> spot -> side), A comes back; P2 confirms the Ranger: ready. P1 confirms the side, the
	# spot and the Barbarian they start on.
	_press("pad0", ["cancel"])
	var b_steps := [GAME.step_of(p2)]
	_press("pad0", ["cancel"])
	b_steps.append(GAME.step_of(p2))
	for i in 3:
		_press("pad0", ["join"])
		_press("kb1", ["join"])
	_ok("B a step back at a time (class, spot, side); A confirms each again: ready", b_steps == ["spot", "side"]
			and GAME.step_of(p2) == "ready" and p2.role == "ranger" and p2.spot == 1
			and GAME.step_of(game.joined[0]) == "ready" and game.joined[0].role == "heavy"
			and menus.state().slots[5].step == "P2 READY" and menus.state().slots[5].name == "RANGER",
			"%s; P2 %s %s, P1 %s %s" % [b_steps, GAME.step_of(p2), p2.role, GAME.step_of(game.joined[0]), game.joined[0].role])
	_ok("join screen: a person who hasn't picked shows their class's usual side (P2 on the Ranger: right)",
			menus.state().slots[5].hand == "Shoots: RIGHT" and float(p2.hand) == 0.0, _card_text(menus.state().slots[5]))
	# The owner (#14): "Make it so instead I can move down and click A on the start button". From a ready skater down is the
	# button row, on START; right to BACK; up is the bots (#200), B back to the skater.
	_press("pad0", ["down"])
	var on_start: bool = p2.btn == 0 and menus.state().marks.lobby_start == ["P2"] \
			and String(menus.state().cells[1].keys).contains("Press")
	_press("pad0", ["right"])
	_press("pad0", ["right"])
	var on_back: bool = p2.btn == Menus.LOBBY_BUTTONS.find("lobby_back") and menus.state().marks.lobby_back == ["P2"] \
			and menus.state().marks.lobby_start == [] and game.mode == game.Mode.LOBBY
	_press("pad0", ["left"])
	_press("pad0", ["up"])
	var to_bots: bool = p2.btn == GAME.bot_cursor(1, 0) and menus.state().marks.lobby_start == []   # (#200)
	_press("pad0", ["cancel"])
	var to_card: bool = p2.btn == -1 and p2.role == "ranger" and p2.team == 1 and GAME.step_of(p2) == "ready"
	_ok("down from a ready skater: the button row (START, BACK); left / right along it; up onto the side's nearest "
			+ "bot (#200), B back to the skater", on_start and on_back and to_bots and to_card
			and menus.lobby_row(false) == [0, 1], "START %s, BACK %s, bots %s, skater %s; %s" % [on_start,
			on_back, to_bots, to_card, str(menus.state().marks)])
	# The faction pickers (#114, the owner: "Realm and Greenskins should be changeable, but for now just leave those two
	# as the only options. later we'll want to add more factions"): up from a card is that side's picker, left / right
	# step it; the sides are never the same faction, so with two factions a step swaps them (SWAP FACTIONS went). A click
	# on a picker's arrow steps it too. Y / F no longer swap.
	var p1: Dictionary = game.joined[0]
	_press("kb1", ["up"])
	var on_picker: bool = p1.btn == -2 and menus.state().marks.faction0 == ["P1"] and menus.state().marks.faction1 == []
	_press("kb1", ["right"])
	var stepped: bool = game.factions == ["greenskins", "realm"] and menus.state().factions == ["GREENSKINS", "REALM"] \
			and _look_at(0) == "greenskins_heavy" and _look_at(5) == "realm_ranger"
	_press("kb1", ["down"])
	var back_on_card: bool = p1.btn == -1 and GAME.step_of(p1) == "ready" and menus.state().marks.faction0 == []
	menus.press("faction1_next")
	var clicked: bool = game.factions == ["realm", "greenskins"]
	menus.press("faction0_prev")
	var never_same: bool = game.factions[0] != game.factions[1] and UiText.faction_ids().size() >= 2
	_ok("faction pickers: up from a card, right steps it (two factions: they swap), down back; a click on an arrow too",
			on_picker and stepped and back_on_card and clicked and never_same, ("on %s, stepped %s, back %s, clicked %s, "
			+ "now %s of %s") % [on_picker, stepped, back_on_card, clicked, str(game.factions), str(UiText.faction_ids())])
	menus.press("faction0_next")   # (back to the Realm v the Greenskins)
	# Y on the gamepad for real (Controls reads it; in a match the same button is the class ability): no longer swaps.
	var dev_was: String = menus.last_dev
	game.step_tick(DT)   # a tick with nothing held: the Play button's press is spent
	var f_was: Array = game.factions.duplicate()
	_tap_y()
	_ok("Y on a gamepad changes no faction on the join screen (SWAP FACTIONS went, #114)", game.factions == f_was
			and f_was == ["realm", "greenskins"] and game.mode == game.Mode.LOBBY, "%s, then %s" % [f_was, game.factions])
	menus.last_dev = dev_was
	var lu: Dictionary = game.lineups()
	_ok("bots fill the places nobody holds: the usual line-up", lu.lines == [GAME.ROLES, GAME.ROLES]
			and lu.people[0] == [p1, null, null] and lu.people[1] == [null, p2, null] and _card_names(menus) == USUAL_SPOTS, "%s; cards %s" % [str(lu.lines), str(_card_names(menus))])
	_press("kb1", ["start"])
	_ok("match starts, split for two", game.mode == game.Mode.MATCH and game.split.cams.size() == 2 and game.split.is_split(),
			"cams %d" % game.split.cams.size())
	_ok("views: 8 skaters + puck", game.skater_views.size() == 8 and game.puck_view.visible)
	var was := {}
	var lost := ""
	for f in PuckView.MARKS:
		var v: Variant = game.m.puck.get(f)
		was[f] = v
		game.m.puck.set(f, not v if v is bool else v + 2)
	game.call("_build_draw", 1.0)
	for f in PuckView.MARKS:
		if game._draw_puck.get(f) != game.m.puck.get(f):
			lost += " " + f
		game.m.puck.set(f, was[f])
	_ok("the puck as drawn has every mark its streaks, trails, glow and ice are drawn from (#461, #460)", lost == "", lost)
	_ok("the match is in the tavern, the arena picked: its ice, boards and glass (#51)", _arena_kind() == "tavern"
			and _arena_missing() == "", "%s%s" % [_arena_kind(), ("; missing " + _arena_missing()) if _arena_missing() != ""
			else ""])
	_ok("the match is on the ice picked: the frozen lake (#185)", game.rink_view.call("ice_now") == "lake",
			str(game.rink_view.call("ice_now")))
	var m: Match = game.m
	_ok("people on the right skaters (their spots)", m.skaters[0].human == 0 and m.skaters[0].role == "heavy"
			and m.skaters[4].human == 1 and m.skaters[4].role == "ranger",
			"%d %s, %d %s" % [m.skaters[0].human, m.skaters[0].role, m.skaters[4].human, m.skaters[4].role])
	_ok("the match: nobody picked a side, so people shoot their class's usual side (right), the bots by their place (#44)",
			_sides(m) == [1.0, -1.0, 1.0, 1.0, 1.0, 1.0], str(_sides(m)))
	_ok("faceoff countdown on the HUD", hud.match_state().count != "", str(hud.match_state()))
	_run(3.0)   # (#167: the countdown, the puck's fall and the draw)
	_ok("puck dropped, play on", m.phase == Match.Phase.PLAY, Match.Phase.keys()[m.phase])
	var moved := m.skaters[1].pos.distance_to(Vector3(-6.5 * 1.0, 0, -4.0)) > 0.5 or m.skaters[2].vel.length() > 0.1
	_ok("bots skate", moved, str(m.skaters[1].pos))
	_camera_checks(m)
	_camera_side_checks("the match, split screen (a right shot and a left one)")
	_camera_mirror_checks()
	await _board_checks(m, hud)
	# Pause, settings from pause, back, resume.
	game.pause()
	_ok("pause", game.mode == game.Mode.PAUSE and menus.screen == "pause" and menus.state().focus == "resume")
	var t0: float = m.clock
	_run(1.0)
	_ok("paused: the clock holds", is_equal_approx(m.clock, t0), "%.2f %.2f" % [m.clock, t0])
	for pad in [true, false]:
		await _settings_page_checks(menus, pad, "settings_p", "pause")   # (split screen: the keyboard and a gamepad)
	menus.press("settings_p")
	_ok("settings from pause", menus.screen == "settings")
	var in_match: Node = game.rink_view
	(menus._setting_rows["arena"] as UiOption).stepped.emit(-1)   # (back from the tavern; #203 put the elven after it)
	_ok("settings from pause: Arena back to Castle; the match on keeps the tavern (#51)", Settings.text_of("arena")
			== "Castle" and game.rink_view == in_match and _arena_kind() == "tavern", "%s, %s" % [Settings.text_of("arena"),
			_arena_kind()])
	(menus._setting_rows["ice"] as UiOption).stepped.emit(1)
	_ok("settings from pause: Ice round to Classic, laid on the match's ice at once (#185)", Settings.text_of("ice")
			== "Classic" and game.rink_view == in_match and game.rink_view.call("ice_now") == "classic",
			"%s, %s" % [Settings.text_of("ice"), game.rink_view.call("ice_now")])
	menus.press("settings_dev")
	menus.back()
	menus.back()
	_ok("back to pause (by way of the Developer page)", menus.screen == "pause")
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
	await _final_box_checks(m, menus)
	print("      events: %s" % str(game.event_counts))
	menus.press("rematch")
	_ok("rematch: the box score starts over (#295)", range(8).all(func(i): return game.m.box.points(i) == 0)
			and not hud.board_up())
	_ok("rematch", game.mode == game.Mode.MATCH and game.m != m and game.m.score == [0, 0] and game.split.cams.size() == 2)
	_ok("rematch: in the castle, as picked in the pause; its ice, boards and glass (#51)", _arena_kind() == "castle"
			and game.arena == 1 and _arena_missing() == "", _arena_kind())
	game.pause()
	menus.press("leave")
	_ok("quit to menu", game.mode == game.Mode.MENU and menus.screen == "front" and game.m == null)
	# Practice: alone, no clock.
	menus.press("practice")
	_ok("practice: pick a class", menus.screen == "practice" and menus.state().focus == "practice_ranger")
	menus.press("practice_rogue")
	m = game.m
	var me: int = game.humans.keys()[0] if game.humans.size() == 1 else -1
	_ok("practice starts", game.mode == game.Mode.MATCH and game.practice and me >= 0 and m.skaters[me].role == "rogue"
			and game.split.cams.size() == 1, "skater %d %s" % [me, m.skaters[me].role if me >= 0 else "?"])
	_run(3.0)
	var hidden := 0
	for i in 6:
		if i != me and not game.skater_views[i].visible:
			hidden += 1
	var others_far := true
	for i in 6:
		if i != me and m.skaters[i].pos.distance_to(Vector3.ZERO) < 20.0:
			others_far = false
	_ok("practice: the others off the ice", hidden == 5 and others_far, "hidden %d" % hidden)
	var c0: float = m.clock
	_run(2.0)
	_ok("practice: no clock", is_equal_approx(m.clock, c0) and hud.match_state().clock == "PRACTICE", hud.match_state().clock)
	var words: Array = hud.match_state().strip_words
	_ok("practice: the strip says Shoot, Pass and Puck back (#85), no Dash, and the skater's own ability by name (#62, #86)",
			hud.match_state().strip and "Pass (hold) / Block" in words and UiText.practice_words(UiText.SHOOT_ROW) in words and not "Dash" in words
			and not "Class move" in words and not UiText.ABILITY_ROW in words and "Smoke bomb" in words
			and "Puck back" in words and words.size() == UiText.CONTROLS.size() + UiText.PRACTICE_CONTROLS.size(), ", ".join(words))
	await _practice_sides(hud)
	_body_stick_buttons()
	_puck_back()
	_ok("practice: shots followed and their arcs drawn (Free skate: no resets)", game.drill != null
			and not game.drill.resets and game.shot_arc != null)
	game.pause()
	menus.press("leave")
	await _credits_checks(menus)
	await _compendium_checks(menus)
	await _shooting_checks(menus, hud)
	_spot_checks(menus, hud)
	await _checking_checks(menus, hud)
	await _goalie_checks(menus, hud)
	await _skill_checks(menus, hud)
	_faceoff_checks(menus, hud)
	_tutorial_checks(menus, hud)
	_pass_checks(menus)
	_ability_checks(menus, hud)
	_replay_checks()
	_moment_checks()
	_feel_checks()
	# Bots only.
	game.joined.clear()
	game._start_match()
	_run(3.0)
	_ok("bots only: broadcast camera", game.split.cams.is_empty() and game.cam.current and game.m.phase == Match.Phase.PLAY)
	# #295: with nobody playing any device holds the scoreboard up; Back doesn't pause a match any more, Start does.
	_pad_btn(JOY_BUTTON_BACK, true)
	game.step_tick(DT)
	var back_board: bool = game.mode == game.Mode.MATCH and hud.board_up()
	_pad_btn(JOY_BUTTON_BACK, false)
	game.step_tick(DT)
	var back_down: bool = not hud.board_up()
	_tap_pad(JOY_BUTTON_START)
	var start_paused: bool = game.mode == game.Mode.PAUSE
	_tap_pad(JOY_BUTTON_BACK)
	_ok("bots only: the gamepad's Back holds the scoreboard up, Start pauses, and Back closes the pause (#295)", back_board
			and back_down and start_paused and game.mode == game.Mode.MATCH, "%s %s %s" % [back_board, back_down, start_paused])
	if game.mode == game.Mode.PAUSE:
		game.resume()
	# The join screen once more (#114), two people on one side, both Rogues (any mix, two the same too): both cursors on
	# the row at once, B a step back at a time (the row, then the card's class), and down + A on START starts the match.
	game.enter_menu()
	menus.press("play_bots")
	_press("kb1", ["join"])
	_press("pad0", ["join"])
	# #44 for real: H on the keyboard and X on the gamepad (in a match X is the check) switch each person's side, both
	# on a Barbarian (usually right): both left, kept for that device (the settings file would keep it; this run writes
	# none). The match below gives their Rogues (usually right too) that side.
	var before := "%s; %s" % [_card_text(menus.state().slots[0]), _card_text(menus.state().slots[4])]
	var dev_before: String = menus.last_dev
	game.step_tick(DT)   # (nothing held: the Play button's press is spent)
	_tap_key(KEY_H)
	_tap_pad(JOY_BUTTON_X)
	menus.last_dev = dev_before
	var cards_lr: Array = menus.state().slots
	_ok("join screen: H switches the keyboard person's side, X the gamepad's (#44)", before.count("Shoots: RIGHT") == 2
			and cards_lr[0].hand == "Shoots: LEFT" and cards_lr[4].hand == "Shoots: LEFT" and game.joined[0].hand == -1.0
			and game.joined[1].hand == -1.0 and Settings.hand("kb1") == -1.0 and Settings.hand("pad0") == -1.0
			and game.mode == game.Mode.LOBBY and game.joined[0].btn == -1 and game.joined[1].btn == -1,
			"before: %s; after H and X: %s; %s" % [before, _card_text(cards_lr[0]), _card_text(cards_lr[4])])
	var q1: Dictionary = game.joined[0]
	var q2: Dictionary = game.joined[1]
	_press("pad0", ["left"])                      # P2 onto P1's side: its middle spot (the Ranger), P1 having the first
	_press("pad0", ["join"])
	_press("pad0", ["right"])                     # its inner spot: the Rogue
	_press("pad0", ["join"])
	_press("kb1", ["join"])
	_press("kb1", ["right"])                      # P1 to the middle spot, then the Rogue there too
	_press("kb1", ["join"])
	_walk_to("kb1", "rogue")
	_press("kb1", ["join"])
	_press("pad0", ["join"])
	var dup: Dictionary = game.lineups()
	var two_same: bool = q1.team == 0 and q2.team == 0 and q1.role == "rogue" and q2.role == "rogue" \
			and dup.lines[0] == ["heavy", "rogue", "rogue"] and dup.people[0] == [null, q1, q2] and dup.lines[1] == GAME.ROLES \
			and _card_names(menus).slice(0, 3) == ["BARBARIAN", "ROGUE", "ROGUE"]
	_ok("one side, two Rogues: the bot on the first spot stays the Barbarian, the other side the usual line-up", two_same,
			"%s; %s; cards %s" % [str(dup.lines), str(dup.people[0].map(func(x): return x.tag if x != null else "bot")),
			str(_card_names(menus))])
	_press("kb1", ["down"])
	_press("pad0", ["join"])                      # (A on a ready card goes to the row too)
	var both: bool = q1.btn == 0 and q2.btn == 0 and menus.state().marks.lobby_start == ["P1", "P2"]
	_press("pad0", ["cancel"])
	var b_card: bool = q2.btn == -1 and GAME.step_of(q2) == "ready"
	_press("pad0", ["cancel"])
	var b_class: bool = GAME.step_of(q2) == "class" and q2.role == "rogue"
	_press("pad0", ["join"])
	_ok("two cursors on the row; B back to the card, B again back to the class; A ready again", both and b_card
			and b_class and GAME.step_of(q2) == "ready" and game.mode == game.Mode.LOBBY,
			"both on START %s, card %s, class %s" % [both, b_card, b_class])
	# #51, #271, #568: the arena's row and the bots' under it. P1's cursor goes up from their skater to the faction, onto the
	# bots' level, onto the arena; left and right and A step the one it is on, a click too (its left half back); a person on
	# another PC changes nothing (the host picks). Down through them, to the faction, the skater, START.
	var rows_were: Array = [menus.state().buttons.lobby_arena, menus.state().buttons.lobby_bots]
	for d in ["cancel", "up", "up"]:
		_press("kb1", [d])
	var on_bots: bool = q1.btn == -4 and menus.state().marks.lobby_bots == ["P1"] and menus.state().marks.lobby_arena == []
	var says: String = (menus._lobby_help.get_child(0) as Label).text if menus._lobby_help.visible else ""
	_press("kb1", ["join"])
	var bots := [menus.state().buttons.lobby_bots]
	menus.press("lobby_bots")
	bots.append(menus.state().buttons.lobby_bots)
	_press("kb1", ["left"])
	bots.append(Settings.text_of("difficulty"))
	_press("kb1", ["up"])
	var on_arena: bool = q1.btn == -3 and menus.state().marks.lobby_arena == ["P1"] and menus.state().marks.lobby_bots == []
	var arenas := []
	for d in ["join", "right", "right", "left", "right"]:
		_press("kb1", [d])
		arenas.append("%s %s" % [menus.state().buttons.lobby_arena, _arena_kind()])
	_press("kb1", ["up"])
	var top: bool = q1.btn == -3
	var still: bool = game.stage != null and game.stage.cam.current
	game.join("net9:kb1")
	var online_p: Dictionary = game.joined[-1]
	for row_btn in [-3, -4]:
		online_p["btn"] = row_btn
		_press("net9:kb1", ["join"])
	var ignored: bool = Settings.text_of("arena") == "Castle" and Settings.text_of("difficulty") == "Hard" and online_p["btn"] == -1
	game.joined.erase(online_p)
	_press("kb1", ["down"])
	_press("kb1", ["left"])
	for d in ["down", "down", "down"]:
		_press("kb1", [d])
	_ok("join screen: the arena and the bot difficulty are two rows, up through them from the faction; A, left, right and a click step them; an online person's press does nothing",
			rows_were == ["Castle", "Expert"] and on_bots and says == UiText.LOBBY_TEXT.lobby_bots and bots == ["Hard", "Normal", "Hard"] and on_arena
			and arenas == ["Tavern tavern", "Elven elven", "Castle castle", "Elven elven", "Castle castle"] and top and ignored and still
			and menus.state().buttons.lobby_bots == "Expert" and not menus._lobby_help.visible and game.difficulty_wanted() == 1 and q1.btn == 0
			and game.joined.size() == 2 and game.mode == game.Mode.LOBBY and Settings.saves == 0,
			"was %s; on bots %s (%s), %s; on arena %s, %s, top %s; online ignored %s; btn %s" % [rows_were, on_bots, says, bots, on_arena, arenas, top, ignored, q1.btn])
	# Online (#114): a person on another PC walks the same steps through the host (Net sends their presses, the host's
	# _lobby_input does them): A joins, A on the side, A on the spot, right to the next class, A, down to the row; their A on START does
	# nothing (the host starts); a click on a faction arrow comes as a press and steps it.
	var f_before: Array = game.factions.duplicate()
	_press("net9:pad0", ["join"])
	var np := game._person("net9:pad0") as Dictionary
	var n_steps := [GAME.step_of(np)]
	for i in 2:
		_press("net9:pad0", ["join"])
		n_steps.append(GAME.step_of(np))
	_press("net9:pad0", ["right"])
	_press("net9:pad0", ["join"])
	n_steps.append(GAME.step_of(np))
	_press("net9:pad0", ["down"])
	_press("net9:pad0", ["join"])
	var n_row: bool = int(np.btn) == 0 and game.mode == game.Mode.LOBBY
	_press("net9:pad0", ["faction1_next"])
	var n_faction: bool = game.factions == [f_before[1], f_before[0]]
	menus.press("faction1_next")
	_press("net9:pad0", ["up", "cancel"])
	for i in 4:
		_press("net9:pad0", ["cancel"])
	_ok("online: another PC's person walks the same steps; their A on START does nothing; a faction press steps it",
			n_steps == ["side", "spot", "class", "ready"] and np.team == 1 and np.role == "ranger" and n_row and n_faction
			and game.factions == f_before and game._person("net9:pad0").is_empty() and "faction0_next" in Net.LOBBY_PRESSES
			and not "factions" in Net.LOBBY_PRESSES, "steps %s, %s on team %d, on START %s, faction %s; left %s" % [n_steps,
			np.role, np.team, n_row, n_faction, game._person("net9:pad0").is_empty()])
	_rejoin_checks(menus)
	_press("pad0", ["down"])
	_press("kb1", ["join"])
	m = game.m
	_ok("down to START and A starts the match: both Rogues people, the Barbarian a bot", game.mode == game.Mode.MATCH
			and m != null and m.skaters[1].human == 0 and m.skaters[2].human == 1 and m.skaters[1].role == "rogue"
			and m.skaters[2].role == "rogue" and m.skaters[0].role == "heavy" and m.skaters[0].human == -1
			and game.split.cams.size() == 2, "%s, skaters 0-2: %s" % [game.Mode.keys()[game.mode], "-" if m == null
			else str([[m.skaters[0].role, m.skaters[0].human], [m.skaters[1].role, m.skaters[1].human],
			[m.skaters[2].role, m.skaters[2].human]])])
	_ok("the match from the join screen is in the castle, as ARENA left it (#51)", _arena_kind() == "castle"
			and _arena_missing() == "", _arena_kind())
	_ok("the match: both people's Rogues shoot left as they picked, the bots their usual side (#44)", m != null
			and _sides(m) == [1.0, -1.0, -1.0, 1.0, -1.0, 1.0], "%s (usual %s)" % [str(_sides(m)) if m else "-",
			str([1.0, -1.0, 1.0, 1.0, -1.0, 1.0])])
	game.rematch()
	_ok("rematch: the same sides (#44)", game.m != m and _sides(game.m) == [1.0, -1.0, -1.0, 1.0, -1.0, 1.0],
			str(_sides(game.m)))
	# Kept between matches (the join screen again: both leave, a step at a time, and join again on a Barbarian, still
	# left) and between runs (the settings file's [hands] section reads back the same, in memory: with user args no file
	# is written, which stays true).
	game.enter_menu()
	menus.press("play_bots")
	for dev in ["kb1", "pad0"]:
		for i in 4:
			_press(dev, ["back"])   # ready > class > spot > side > gone: the side comes from what was kept
	var gone: bool = game.joined.is_empty() and game.mode == game.Mode.LOBBY
	_press("kb1", ["join"])
	_press("pad0", ["join"])
	var again: Array = menus.state().slots
	var cf := ConfigFile.new()
	Settings.write_hands(cf)
	var text := cf.encode_to_text()
	Settings.hands.clear()
	var reread := ConfigFile.new()
	reread.parse(text)
	Settings.read_hands(reread)
	_ok("each device's side is kept: the join screen again, and the settings file's [hands] section; no file written",
			gone and again[0].hand == "Shoots: LEFT" and again[4].hand == "Shoots: LEFT" and Settings.hands.size() == 2
			and Settings.hand("kb1") == -1.0 and Settings.hand("pad0") == -1.0 and Settings.saves == 0
			and not Settings.keeps_file(), "left a step at a time %s; %s; %s; the file would say %s; written %d times" % [
			gone, _card_text(again[0]), _card_text(again[4]), text.strip_edges().replace("\n", "  "), Settings.saves])
	_bot_class_checks(menus)
	await _stage_checks(menus)
	_skin_checks(menus)
	# Practice, the keyboard's person (left, from the join screen): the Shoots row, H, and the skater it gives.
	game.enter_menu()
	menus.last_dev = "kb1"
	menus.press("practice")
	_practice_hand_checks(menus)
	menus.press("practice_rogue")
	m = game.m
	me = game.humans.keys()[0] if game.humans.size() == 1 else -1
	_ok("practice: the Rogue shoots left, as picked (its usual: right; #44)", game.practice and me == 2
			and m.skaters[me].stick_side == -1.0, "skater %d, %+.0f" % [me, m.skaters[me].stick_side if me >= 0 else 0.0])
	if me >= 0:
		_camera_side_checks("practice, a left shot")
		_run(2.5)   # the puck drops
		_hand_aim_check(m.skaters[me], game.split.cams[me])
		m.skaters[me].stick_side = 1.0      # (as if the Shoots row said Right: the camera follows the skater's hand)
		_run(0.5)
		_camera_side_checks("practice, the same person shooting right")
		_hand_aim_check(m.skaters[me], game.split.cams[me])
	await _tournament_checks(menus)
	await _cup_checks(menus)
	await _watch_checks(menus, hud)
	_hud_round_checks(menus, hud)
	print("flow_check: %d steps, %d failed" % [_steps, _failed])
	game.queue_free()
	await process_frame
	quit(1 if _failed > 0 else 0)
