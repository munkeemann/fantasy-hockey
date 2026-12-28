extends SceneTree
## Every menu, walked with a gamepad alone (#539, Sean: "review all of the UI elements and make sure that players can get to
## them easily with a controller"): on each screen the D-pad is pressed for real from everything it has reached so far, until
## nothing new turns up. Each button, row and text box that shows has to be reached, within MOST presses of where the screen
## opens; something has to be in focus as it opens; B has to leave it; and a button that can't take the focus has to be one
## with a button of its own on the pad (OWN). The join screen has no focus (every device has a cursor): there the cursor is
## walked, to every bot of both sides, the factions, the arena, the bots' level and the buttons.
##
##   Godot_console.exe --headless --path . --script res://tools/pad_check.gd -- --check
##
## --size=WxH: the window (1600x900); where the D-pad goes hangs on the layout, so the Deck's 1280x800 is worth a run too.
## One line a screen, then "PAD N checks, M failed"; exits 1 on any failure.

const GAME := preload("res://scripts/game.gd")
const DT := 1.0 / 60.0
const DIRS := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const MOST := 9                # presses to the furthest thing on a screen
const MOST_LONG := {"join": 16, "compendium": 24, "practice": 11, "tour_start": 13}   # (a keypad; a book whose halves LB / RB turn; a row of lords)
const OWN := ["cup_bot", "settings_page", "buttons_dev", "credits_page"]   # LB / RB turn the pages
const MOST_LOBBY := 3          # presses from a person's own skater to anything on the join screen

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


func _tap(b: JoyButton, tick := false) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		if tick:
			game.step_tick(DT)


func _id(c: Control) -> String:
	return String(c.get_meta("id", c.name)) if c != null else "nothing"


func _all(n: Node, out: Array) -> Array:
	for c in n.get_children():
		if c is Control and (c as Control).is_visible_in_tree():
			out.append(c)
		_all(c, out)
	return out


## The screen as it shows now: where the D-pad gets to. back: where B goes ("" : not tried here).
func _walk(what: String, back := "") -> void:
	await process_frame
	await process_frame
	var name := menus.screen
	var top: Control = menus._screens[name]
	var want := []
	var stuck := []
	for c in _all(top, []):
		var b := c as BaseButton
		if b == null and not c is LineEdit:
			continue
		if b != null and b.disabled:
			continue
		if (c as Control).focus_mode == Control.FOCUS_NONE:
			if not OWN.any(func(o: String) -> bool: return _id(c).begins_with(o)):
				stuck.append(_id(c))
		else:
			want.append(c)
	var first := root.gui_get_focus_owner()
	_ok("%s: opens with something in focus" % what, first != null and top.is_ancestor_of(first), _id(first))
	if first == null:
		return
	var far := {first: 0}
	var next := [first]
	while not next.is_empty():
		var at: Control = next.pop_front()
		for d in DIRS:
			if is_instance_valid(at) and not at.is_visible_in_tree() and name == "compendium":
				menus.compendium_press("team_next")   # (a tab in focus turned to the other half of the book)
			if not is_instance_valid(at) or not at.is_visible_in_tree():
				break
			if at is UiOption and d in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
				continue   # (they change the row)
			at.grab_focus()
			_tap(d)
			if name == "learn" and menus.screen == "front" and d == JOY_BUTTON_DPAD_LEFT:
				menus.show_screen(name)   # (#543: left closes the window beside LEARN)
				continue
			var to := root.gui_get_focus_owner()
			if to != null and not far.has(to):
				far[to] = int(far[at]) + 1
				next.append(to)
	var missed := want.filter(func(c: Control) -> bool: return is_instance_valid(c) and not far.has(c)).map(_id)
	var out := far.keys().filter(func(c) -> bool: return is_instance_valid(c) and not top.is_ancestor_of(c)).map(_id)
	_ok("%s: the D-pad reaches all %d" % [what, want.size()], missed.is_empty() and stuck.is_empty() and out.is_empty(),
			"missed %s, no way with a pad %s, off the screen %s" % [missed, stuck, out] if missed.size() + stuck.size() + out.size() > 0 else "")
	var most := 0
	var who := ""
	for c in far:
		if int(far[c]) > most:
			most = far[c]
			who = _id(c) if is_instance_valid(c) else "?"
	_ok("%s: the furthest is near enough" % what, most <= int(MOST_LONG.get(name, MOST)), "%s, %d presses" % [who, most])
	if back != "":
		game.step_tick(DT)   # (the press that opened it is spent)
		_tap(JOY_BUTTON_B, true)
		_ok("%s: B goes back" % what, menus.screen == back, menus.screen)


func _press(what: String) -> void:
	game._lobby_input({"pad0": [what] as Array[String]})


## The join screen from a person's own skater, chosen to the end: how many presses to everything else.
func _walk_lobby(what: String, want: Dictionary) -> void:
	var me: Dictionary = game._person("pad0")
	var step := String(me.step)
	var picks: Array = game.bot_picks.duplicate(true)
	var sides: Array = game.factions.duplicate()
	var arena: int = Settings.val("arena")
	var level: int = Settings.val("difficulty")
	var far := {-1: 0}
	var next := [-1]
	while not next.is_empty():
		var at: int = next.pop_front()
		for d in ["up", "down", "left", "right", "team_prev", "team_next"]:
			me["btn"] = at
			me["step"] = step
			_press(d)
			var to := int(me.btn)
			if not far.has(to):
				far[to] = int(far[at]) + 1
				next.append(to)
	me["btn"] = -1
	me["step"] = step
	game.bot_picks = picks
	game.factions = sides
	Settings.put("arena", arena)
	Settings.put("difficulty", level)
	game._refresh_lobby()
	var said := PackedStringArray()
	var good := true
	for id in want:
		var n := int(far.get(id, 99))
		said.append("%s %s" % [want[id], n if n < 99 else "never"])
		good = good and n <= MOST_LOBBY
	_ok("join screen, %s: everything within %d presses of your skater" % [what, MOST_LOBBY], good, ", ".join(said))


func _lobby() -> void:
	game.enter_lobby()
	_press("join")
	for i in 3:
		_press("join")
	var bots := {}
	for t in 2:
		for k in 3:
			if t == 1 or k > 0:
				bots[GAME.bot_cursor(t, k)] = "%s bot %d" % ["their" if t == 1 else "your", k + 1]
	var want := {-2: "faction", -3: "arena", -4: "bots' level", 0: "START", 1: "BACK"}
	want.merge(bots)
	var me: Dictionary = game._person("pad0")
	_ok("join screen: A four times and you're ready", String(me.step) == "ready", String(me.step))
	_walk_lobby("ready", want)
	me["step"] = "class"
	_walk_lobby("choosing a class", bots)
	me["step"] = "ready"


## #542: the party's buttons from the person's own character, choosing and ready, alone and as a friend on another PC.
func _party() -> void:
	game.open_party("ranked", "pad0")
	game.net._peers[7] = {"ok": false, "build": {}, "kick": -1, "who": "", "run": "", "devs": [], "name": ""}
	_others()
	for dev in ["pad0", "net7:pad0"]:
		game._lobby_input({dev: ["join"] as Array[String]})
		var me: Dictionary = game._person(dev)
		for step in ["class", "ready"]:
			var far := {-1: 0}
			var next := [-1]
			while not next.is_empty():
				var at: int = next.pop_front()
				for d in ["up", "down", "left", "right"]:
					me["btn"] = at
					me["step"] = step
					game._lobby_input({dev: [d] as Array[String]})
					if not far.has(int(me.btn)):
						far[int(me.btn)] = int(far[at]) + 1
						next.append(int(me.btn))
			var want: Array = Party.BUTTONS if dev == "pad0" else ["party_ready", "party_back", "party_people"]   # (#551: the last)
			var said := want.map(func(id: String) -> String: return "%s %d" % [id, far.get(Party.BUTTONS.find(id), 99)])
			_ok("party, %s, %s: every button within %d presses of your character" % ["leading" if dev == "pad0" else "a friend", step, MOST_LOBBY + 1],
					want.all(func(id: String) -> bool: return int(far.get(Party.BUTTONS.find(id), 99)) <= MOST_LOBBY + 1), ", ".join(PackedStringArray(said)))
		me["btn"] = -1
	game.net._peers.erase(7)
	game.net.role = Net.Role.OFF
	game.net.people.list.clear()
	game.enter_menu()


## #563: a tournament between people, as its host with friends in, at its smallest and its largest.
func _cup() -> void:
	game.menus.last_dev = "pad0"
	game.cup.open("pad0")
	await _walk("player tournament, alone")
	for size: Vector2i in [Vector2i(2, 1), Vector2i(8, 3)]:
		_others()
		game.cup.resize(size.x, size.y)
		while game.cup.cup.free_seat().x >= 0:
			var at: Vector2i = game.cup.cup.free_seat()
			game.cup._do("net%d:pad0" % (100 + at.x * 3 + at.y), {"seat": at.x * 3 + at.y})
		game.menus.show_screen("cup_hall")
		await _walk("player tournament, %d teams of %d" % [size.x, size.y])
		if size.x == 8:
			var had: Dictionary = game.cup.cup.seats[7][2]
			game.cup.cup.seats[7][2] = {}
			game.menus.focus_on("cup_seat23")
			game.cup.cup.set_bots(3)
			game.cup.tell()
			await _walk("player tournament, with a bot")   # (#566)
			game.menus.focus_on("cup_seat23")
			var bot: String = game.cup.cup.fill[7][2]
			_tap(JOY_BUTTON_LEFT_SHOULDER)
			var next: String = game.cup.cup.fill[7][2]
			_tap(JOY_BUTTON_RIGHT_SHOULDER)
			_ok("player tournament: LB and RB step the bot of the seat in focus", next != bot and game.cup.cup.fill[7][2] == bot and game.menus._focus_id() == "cup_seat23", next)
			game.cup.cup.seats[7][2] = had
		game.cup.begin()
		await _walk("player tournament, bracket of %d" % size.x)
		while not game.cup.cup.over():
			game.cup.cup.settle(2, 1, false)
		game.menus.show_screen("cup_bracket")
		await _walk("player tournament, won, %d teams" % size.x)
		if size.x == 2:
			game.cup.again()
	game.net.role = Net.Role.OFF
	game.net.people.list.clear()
	game.enter_menu()


## #551: hosting (no socket), with this many other PCs, every second one through Steam.
func _others(n := 1) -> void:
	game.net.role = Net.Role.HOST
	for i in n:
		var e := {"pc": "net%d" % (7 + i), "name": "Player %d" % (i + 1) if i % 2 == 0 else "", "tags": "P%d" % (i + 2), "sid": (i + 1) * (1 - i % 2), "who": "", "run": "",
				"here": true, "removed": false, "round": game.net.people._round}
		game.net.people.list.append(e)


## #551: PLAYERS, page by page, and the join screen with its button.
func _people() -> void:
	_others(12)
	for i in 10:
		Blocked.add(100 + i, "Somebody %d" % i)
	var view: PeopleView = menus.people_view
	menus.show_screen("people")
	await _walk("players")
	view.press("people_p0")
	await _walk("players, one of them")
	for p in ["remove", "block", "report", "saved", "blocked"]:
		view._saved = "report.txt"
		view._go(p)
		await _walk("players, %s" % p)
	view.warn(100)
	await _walk("players, a blocked host's game")
	menus.show_screen("front")
	game.enter_lobby()
	game.join("pad0")
	game._person("pad0")["step"] = "ready"
	game._lobby_shown = []
	game._refresh_lobby()
	_walk_lobby("others online", {0: "START", 1: "BACK", Menus.LOBBY_BUTTONS.find("lobby_people"): "PLAYERS"})
	game.net.role = Net.Role.OFF
	game.net.people.list.clear()
	Blocked.again()
	game.joined.clear()
	game.enter_menu()


## The Steam friends list, with a stand-in for Steam (tools/steam_check.gd's): two pages of friends.
func _invite() -> void:
	var dir := OS.get_cache_dir().path_join("frostbreak_pad_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	for i in range(2, 14):
		var f := FileAccess.open(dir.path_join("p_%d" % i), FileAccess.WRITE)
		f.store_string(var_to_str({"name": "Friend %d" % i, "state": 1, "app": SteamLink.APP_ID, "lobby": 0}))
		f.close()
	var link: SteamLink = game.net.steam
	game.net.bind_ip = "127.0.0.1"
	link.fake = "%s,%d,Me" % [dir, 100 + OS.get_process_id() % 900]   # (its port goes by the id: two runs at once)
	link._next_begin = 0.0
	game.host_game(7000 + OS.get_process_id() % 900)
	for k in 30:
		game.step_tick(DT)
		game.step_frame(DT)
	menus.press("lobby_invite")
	await _walk("invite")
	game.enter_menu()
	link.fake = ""
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _main() -> void:
	var size := Vector2i(1600, 900)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var wh := a.substr(7).split("x")
			size = Vector2i(int(wh[0]), int(wh[1]))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Vector2i(1600, 900)
	root.size = size
	game = GAME.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	menus = game.menus
	game.controls["pad0"] = Controls.new("pad0")
	game.apply_settings()
	menus.last_dev = "pad0"
	menus.show_screen("front")
	await _walk("front menu")
	var up: UpdateButton = menus._update
	up.visible = true
	up.button.visible = true
	up.button.text = "UPDATE"
	menus._link_update()
	menus.show_screen("front")
	await _walk("front menu with UPDATE")
	up.visible = false
	menus._link_update()
	menus.press("play")
	await _walk("play", "front")
	menus.press("learn")
	await _walk("learn", "front")
	for drill in ["free", "shooting"]:
		menus.show_screen("practice")
		if drill == "shooting":
			while menus._spot_row.visible == false:
				menus._drill_step(1)
			menus.show_screen("practice")
		await _walk("practice, %s" % drill, "front")
	menus.show_screen("tutorial")
	await _walk("tutorial", "learn")
	menus.show_screen("compendium")
	await _walk("compendium", "learn")
	menus.show_screen("compendium")
	menus.compendium_press("team_next")
	await _walk("compendium, after RB", "learn")
	menus.show_screen("front")
	for i in Settings.PAGES.size():
		menus.show_screen("settings")
		for k in i:
			_tap(JOY_BUTTON_RIGHT_SHOULDER)
		await _walk("settings, %s" % Settings.PAGES[i][0], "front")
	menus.show_screen("settings")
	menus.show_screen("developer")
	await _walk("developer", "settings")
	for d in ["the gamepad's", "the keyboard's"]:   # #550
		menus.show_screen("settings")
		menus.press("settings_buttons")
		if d == "the keyboard's":
			_tap(JOY_BUTTON_LEFT_SHOULDER)
		await _walk("buttons, %s" % d, "settings")
	menus.show_screen("credits")
	await _walk("credits", "settings")
	menus.show_screen("join")
	await _walk("join", "front")
	await _invite()
	menus.notice("Title", "Words")
	await _walk("notice", "front")
	menus.ask_share()
	await _walk("share", "front")
	Settings.saves = false
	game.tour_open()
	await _walk("tournament, start", "play")
	menus.show_screen("tour_start")
	menus.tour_view.press("tour_begin")
	await _walk("tournament, bracket")
	var t: Tournament = game.tour
	menus.show_screen("tour_home")
	await _walk("tournament, home")
	t.night = {}
	t.gold = 400
	game.tour_play("pad0")
	for k in 60 * 8:
		if game.m.phase == Match.Phase.PLAY:
			break
		game.step_tick(DT)
	game.pause()
	await _walk("pause, tournament")
	game.resume()
	game.m.score.assign([3, 1])
	game.m.clock = 0.01
	for k in 60 * 14:
		if game.mode == game.Mode.OVER:
			break
		game.step_tick(DT)
	await _walk("final score, tournament")
	menus.press("rematch")
	await _walk("tournament, camp", "tour_bracket")
	await _walk("tournament, bracket after a win")
	menus.show_screen("tour_end")
	await _walk("tournament, end")
	game.enter_menu()
	game.tour = null
	await _cup()
	_party()
	await _people()
	_lobby()
	_press("start")
	game.step_tick(DT)
	game.pause()
	await _walk("pause")
	menus.press("settings_p")
	await _walk("settings from pause", "pause")
	menus.pause_spot_row(true)
	menus.pause_tutorial(true)
	menus.pause_people(true)
	menus.show_screen("pause")
	await _walk("pause with every row")
	menus.pause_spot_row(false)
	menus.pause_tutorial(false)
	menus.pause_people(false)
	for role in ["", "host", "client"]:
		menus.tour_labels(false)
		menus.update_online({"role": role})
		menus.show_screen("over")
		await _walk("final score%s" % (", " + role if role != "" else ""))
	print("PAD %d checks, %d failed" % [_n, _failed])
	quit(1 if _failed > 0 else 0)
