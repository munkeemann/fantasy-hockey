extends SceneTree
## PLAYERS, as a person uses it (#551): the real game with made-up PCs in it and tools/steam_fake.gd for Steam: removing somebody from
## the join screen, a party and a match, blocking and unblocking, invitations and games of blocked friends, a report; by gamepad,
## keyboard and mouse. After changes to online play, its menus or scripts/net/people.gd:
##   $GODOT --headless --path . --script res://tools/people_check.gd -- --check
## The rules without screens: tests/people_tests.gd; over real lines: python tools/net_check.py --people.

const DT := 1.0 / 60.0

var game: Node
var menus: Menus
var net: Net
var view: PeopleView
var dir := ""
var _n := 0
var _bad := 0


func _initialize() -> void:
	_main.call_deferred()


func _ok(what: String, good: bool, more: Variant = "") -> void:
	_n += 1
	if not good:
		_bad += 1
	print("%s %s%s" % ["ok  " if good else "FAIL", what, "" if good else "   " + str(more)])


func _tick(secs := 0.1) -> void:
	for i in ceili(secs * 60.0):
		game.step_tick(DT)
	game.step_frame(DT)


func _pad(b: JoyButton, times := 1) -> void:
	for i in times:
		for down in [true, false]:
			var e := InputEventJoypadButton.new()
			e.device = 0
			e.button_index = b
			e.pressed = down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			game.step_tick(DT)


func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		game.step_tick(DT)


## A click on a button, where it is.
func _click(id: String) -> void:
	var b: Button = menus._buttons[id]
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = b.get_global_rect().get_center()
		e.global_position = e.position
		e.pressed = down
		root.push_input(e, true)
	game.step_tick(DT)


func _press(dev: String, p: Array) -> void:
	var a: Array[String] = []
	a.assign(p)
	game._lobby_input({dev: a})


## Another PC at the door, as Net hears it; sid: it came through Steam. What it was told: the message types.
func _come(id: int, called: String, sid := 0, who := "", run := "") -> Array:
	net._peers[id] = {"ok": false, "build": {}, "kick": -1, "who": "", "run": "", "devs": [], "name": "", "at": Time.get_ticks_msec()}
	if sid > 0:
		net._by_steam[id] = true
		net.steam.api.ids[id] = sid
	net._line.clear()
	net._from_client(id, Net.Msg.HELLO, net._pack(Net.Msg.HELLO, {"proto": net.proto, "build": net.build, "who": who if who != "" else "who %d" % id,
			"run": run if run != "" else "run %d" % id, "devs": ["pad0"], "name": called}))
	return _told(id)


## What waits to go to a PC (the line is held back: --net-lag's way): [[type, message], ...].
func _told(id: int) -> Array:
	var out := []
	for x in net._line:
		if int(x[1]) == id and bool(x[3]):
			out.append([x[2][0], bytes_to_var((x[2] as PackedByteArray).slice(1))])
	return out


func _friend(id: int, called: String, lobby := 0) -> void:
	net.steam.api.put("p_%d" % id, {"name": called, "state": 1, "app": SteamLink.APP_ID, "lobby": lobby})


func _host() -> void:
	game.host_game(21000 + OS.get_process_id() % 9000)
	net._lag[0] = 100000000.0
	_tick()


func _over() -> void:
	net._line.clear()
	net._peers.clear()
	net._by_steam.clear()
	net._lag[0] = 0.0
	game.enter_menu()
	_tick()


func _main() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(1600, 900)
	root.size = Vector2i(1600, 900)
	dir = OS.get_cache_dir().path_join("frostbreak_players_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	Blocked.path = dir.path_join("blocked.txt")
	Reports.dir = dir.path_join("reports")
	game = (load("res://scripts/game.gd") as GDScript).new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	menus = game.menus
	net = game.net
	view = menus.people_view
	net.bind_ip = "127.0.0.1"
	game.controls["pad0"] = Controls.new("pad0")
	net.steam.fake = "%s,%d,Sean" % [dir, 100 + OS.get_process_id() % 900]
	net.steam._next_begin = 0.0
	await _lobby()
	await _party()
	await _match()
	_guest()
	_steam()
	await _join_screen()
	game.queue_free()
	await process_frame
	Blocked.path = ""
	_empty(dir)
	print("PEOPLE %d checks, %d failed" % [_n, _bad])
	quit(1 if _bad > 0 else 0)


func _empty(d: String) -> void:
	for sub in DirAccess.get_directories_at(d):
		_empty(d.path_join(sub))
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	DirAccess.remove_absolute(d)


func _lobby() -> void:
	_host()
	game.join("pad0")
	game.refresh_lobby()
	var alone: bool = (menus._buttons["lobby_people"] as Button).visible
	_come(5, "Max", 22)
	_come(6, "")
	_press("net5:pad0", ["join"])
	_press("net6:pad0", ["join"])
	net.people.look()
	game.refresh_lobby()
	_ok("PLAYERS is on the join screen once somebody is there", not alone and (menus._buttons["lobby_people"] as Button).visible)
	var all := _told(5).filter(func(x: Array) -> bool: return x[0] == Net.Msg.PEOPLE)
	_ok("the others are told who is there, with the Steam id Steam's line says", all[-1][1].pcs.map(func(x: Dictionary) -> Array: return [x.pc, x.name, x.sid])
			== [["", "Sean", net.steam.my_id()], ["net5", "Max", 22], ["net6", "", 0]], all[-1])
	# with the gamepad alone
	var me: Dictionary = game._person("pad0")
	me["step"] = "ready"
	me["btn"] = 0
	_tick()
	_pad(JOY_BUTTON_DPAD_LEFT)
	_pad(JOY_BUTTON_A)
	await process_frame
	var st := view.state()
	_ok("a gamepad gets to it from START: everybody by name, one with none by their tag", menus.screen == "people" and st.buttons.get("people_p0") == "Max  -  THROUGH STEAM"
			and st.buttons.get("people_p1") == "P3  -  BY ADDRESS" and menus._focus_id() == "people_p0", [menus.screen, st, menus._focus_id()])
	_pad(JOY_BUTTON_A)
	await process_frame
	st = view.state()
	_ok("... A picks one: REMOVE, BLOCK, SAVE A REPORT, with BACK in focus", view.page == "one" and st.buttons.keys() == ["people_remove", "people_block", "people_report", "people_back"]
			and menus._focus_id() == "people_back", [st, menus._focus_id()])
	_pad(JOY_BUTTON_DPAD_UP, 3)
	_pad(JOY_BUTTON_A)
	await process_frame
	var asks: bool = view.page == "remove" and menus._focus_id() == "people_no"
	_pad(JOY_BUTTON_A)
	await process_frame
	_ok("REMOVE asks first, and pressing on does nothing", asks and view.page == "one" and net._peers[5].ok and not game._person("net5:pad0").is_empty(), [asks, view.page])
	net._line.clear()
	menus.focus_on("people_remove")
	_pad(JOY_BUTTON_A)
	await process_frame
	_pad(JOY_BUTTON_DPAD_RIGHT)
	_pad(JOY_BUTTON_A)
	await process_frame
	var bye := _told(5).filter(func(x: Array) -> bool: return x[0] == Net.Msg.BYE)
	_ok("removed from the join screen: told politely, their person gone, the list says REMOVED", bye.size() == 1 and bye[0][1].why == People.REMOVED
			and game._person("net5:pad0").is_empty() and not net._peers[5].ok and view.state().text.begins_with("Removed") and net._seats.is_empty(), [bye, view.state()])
	_ok("the other one stays", net._peers[6].ok and not game._person("net6:pad0").is_empty())
	var again := _come(7, "Max", 22, "a new one", "a new one")
	var game_again := _come(8, "Other", 0, "who 5", "x")
	_ok("they try again, by the same Steam account or the same game: not let in, told not to go on trying", [again, game_again].all(func(x: Array) -> bool:
			return x.size() == 1 and x[0][0] == Net.Msg.REFUSE and x[0][1].final == true and x[0][1].why == People.STILL_OUT), [again, game_again])
	_pad(JOY_BUTTON_B)
	_pad(JOY_BUTTON_B)
	_ok("B goes back a page at a time, then to the join screen", menus.screen == "lobby" and game.in_lobby(), menus.screen)
	var stranger := _come(9, "Abe", 33)
	_ok("anybody else still gets in", net._peers[9].ok and stranger[0][0] == Net.Msg.WELCOME)
	_over()
	_host()
	_come(5, "Max", 22)
	_ok("the next game the host opens starts afresh", net._peers[5].ok)
	_over()


func _party() -> void:
	menus.last_dev = "pad0"
	game.open_party("ranked", menus.last_dev)
	net.host(21000 + OS.get_process_id() % 9000)
	net._lag[0] = 100000000.0
	_tick()
	_come(5, "Max", 22)
	_press("net5:pad0", ["join"])
	_press("net5:pad0", ["join"])
	_press("pad0", ["join"])
	_press("pad0", ["join"])
	net.people.look()
	game.refresh_lobby()
	var queued: bool = game.party.queued
	_press("pad0", ["cancel"])
	var me: Dictionary = game._person("pad0")
	me["btn"] = Party.BUTTONS.find("party_ready")
	_press("pad0", ["left"])
	_press("pad0", ["join"])
	await process_frame
	_ok("the party's leader opens PLAYERS from the row (RANKED queues nobody, #553)", not queued and menus.screen == "people" and view.state().buttons.get("people_p0") == "Max  -  THROUGH STEAM", [queued, menus.screen, view.state()])
	_tick()
	_click("people_p0")
	await process_frame
	_click("people_remove")
	await process_frame
	_click("people_remove_yes")
	_ok("removed from a party with the mouse: their slot is open again", game.joined.size() == 1 and not net._peers[5].ok and _come(6, "Max", 22)[0][0] == Net.Msg.REFUSE, game.joined.size())
	menus.back()
	menus.back()
	_ok("... and back to the party", menus.screen == "party" and game.party.on(), menus.screen)
	_over()


func _match() -> void:
	_host()
	game.join("kb1")
	_come(5, "Max", 22)
	_come(6, "Abe", 33)
	_press("net5:pad0", ["join"])
	_press("net6:pad0", ["join"])
	game._start_match()
	_tick(0.5)
	var sid := -1
	for id in net._remote:
		if net._remote[id].peer == 5:
			sid = id
	_key(KEY_ESCAPE)
	await process_frame
	_ok("a match's pause menu has PLAYERS with other PCs in it", menus.screen == "pause" and (menus._buttons["pause_people"] as Button).is_visible_in_tree())
	menus.focus_on("pause_people")
	_key(KEY_ENTER)
	await process_frame
	menus.focus_on("people_p0")
	_key(KEY_ENTER)
	await process_frame
	menus.focus_on("people_report")
	_key(KEY_ENTER)
	await process_frame
	var honest: bool = "isn't sent to anyone" in view.state().text and view.state().buttons.size() == Reports.WHY.size() + 1
	_key(KEY_ENTER)
	await process_frame
	var files := DirAccess.get_files_at(Reports.dir)
	var text := FileAccess.get_file_as_string(Reports.dir.path_join(files[0])) if files.size() == 1 else ""
	_ok("a report by keyboard: says first that it stays here, then writes who, why and what was on", honest and view.page == "saved" and "wasn't sent" in view.state().text
			and "Max" in text and "Steam:   22" in text and Reports.WHY[0] in text and "a match" in text, [honest, view.state(), files, text])
	_key(KEY_ESCAPE)
	await process_frame
	view.press("people_remove")
	view.press("people_remove_yes")
	_ok("removed in a match: a bot takes the skater for good, nothing is kept for them", sid >= 0 and net._remote[sid].gone and net._seats.is_empty() and not net._peers[5].ok, sid)
	_come(7, "Max", 22, "who 5", "run 5")
	net._from_client(7, Net.Msg.HELLO, net._pack(Net.Msg.HELLO, {"proto": net.proto, "build": net.build, "who": "who 5", "run": "run 5", "devs": ["pad0"], "name": "Max"}))
	_ok("... not even through coming back after a drop", net._remote[sid].gone and not net._peers[7].ok)
	net._on_disconnected(6)
	var kept: bool = net._seats.has("who 6")
	_come(8, "Abe", 33, "who 6")
	_ok("somebody whose line just dropped still gets their skater back", kept and net._peers[8].ok and net._remote.values().any(func(r: Dictionary) -> bool: return r.peer == 8 and not r.gone))
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_ok("Esc, Esc: the pause menu again", menus.screen == "pause" and game.in_pause(), menus.screen)
	_over()


## On somebody else's PC: what the host's messages do.
func _guest() -> void:
	game.enter_menu()
	net.role = Net.Role.CLIENT
	net._peer = OfflineMultiplayerPeer.new()
	net.my_id = 5
	net.address = "127.0.0.1"
	net.people.opened()
	var j := {"device": "net5:pad0", "team": 0, "spot": 0, "role": "ranger", "tag": "P2", "step": "ready", "btn": Menus.LOBBY_BUTTONS.find("lobby_people"), "hand": 1.0, "skins": {}}
	var host := {"device": "kb1", "team": 1, "spot": 0, "role": "ranger", "tag": "P1", "step": "ready", "btn": -1, "hand": 1.0, "skins": {}, "name": "Boss"}
	game.net_lobby({"joined": [host, j], "factions": ["realm", "greenskins"]})
	Blocked.add(44, "Trick")
	net.people.told({"pcs": [{"pc": "", "name": "Boss", "tags": "P1", "sid": 77}, {"pc": "net5", "name": "Me", "tags": "P2", "sid": 1},
			{"pc": "net6", "name": "Tri\u202eck", "tags": "P3", "sid": 44}, {"pc": 7}, "junk", {"pc": "net8", "sid": "x"}]})
	var got := net.people.here()
	_ok("a guest hears who is there; a host by address is nobody known, junk is left out", got.size() == 2 and got[0].sid == 0 and got[1].name == "Trick" and got[1].sid == 44, got)
	_ok("... and is told that somebody they blocked is", "TRICK IS HERE" in menus._lobby_hint.text.to_upper(), menus._lobby_hint.text)
	game._client_lobby_input({"pad0": ["join"] as Array[String]})
	view.press("people_p1")
	_ok("a guest's own gamepad opens PLAYERS; no REMOVE there", menus.screen == "people" and not view.state().buttons.has("people_remove") and view.state().buttons.has("people_unblock"), view.state())
	view.back()
	view.press("people_p0")
	_ok("the host by address: no BLOCK, and it says why", not view.state().buttons.has("people_block") and "Not through Steam" in view.state().text, view.state())
	menus.show_screen("lobby")
	net._retry = {}
	net._on_packet(1, net._pack(Net.Msg.BYE, {"why": People.REMOVED, "removed": true}))
	_ok("removed: a plain message, and no trying again by itself", menus.screen == "notice" and menus._notice_title.text == "REMOVED FROM THE GAME" and menus._notice_text.text == People.REMOVED
			and net._retry.is_empty() and not net.online(), [menus.screen, menus._notice_title.text])
	net._retry = {"addr": "x", "port": 1, "until": net._t + 60.0, "at": net._t + 1.0}
	net._on_refused({"why": People.STILL_OUT, "final": true})
	_ok("turned away while getting back in: it stops trying and says why", net._retry.is_empty() and menus.screen == "join" and net.status == People.STILL_OUT, net.status)
	net._retry = {"addr": "x", "port": 1, "until": net._t + 60.0, "at": net._t + 1.0}
	net._on_refused({"why": "That game is full."})
	_ok("... full: it goes on trying, as before", not net._retry.is_empty())
	net.stop()
	Blocked.remove(44)


func _steam() -> void:
	game.enter_menu()
	net.steam.begin()
	_tick()
	var link: SteamLink = net.steam
	_friend(22, "Max", 77)
	_friend(33, "Abe")
	link.api.put("l_77", {"owner": 22, "data": {"game": "frostbreak", "host": "22"}})
	var before := link.friends().map(func(f: Dictionary) -> String: return f.name)
	link.api.lobby_invite.emit(22, 77, SteamLink.APP_ID)
	var asked: bool = not link.invite.is_empty()
	_ok("the friends list and an invitation, before", before == ["Abe", "Max"] and asked, [before, asked])
	view.opened("front")
	view._of = PeopleView._only({"id": 22, "name": "Max", "day": ""})
	view.press("people_block")
	var sure: bool = view.page == "block" and not Blocked.has(22)
	view.press("people_block_yes")
	_ok("BLOCK asks first; then the invitation that waits is gone too", sure and Blocked.has(22) and link.invite.is_empty(), [sure, link.invite])
	link.api.lobby_invite.emit(22, 77, SteamLink.APP_ID)
	_ok("a blocked friend's invitations don't show, nor they on the friends lists", link.invite.is_empty() and link.friends().map(func(f: Dictionary) -> String: return f.name) == ["Abe"], link.invite)
	link.api.lobby_invite.emit(33, 78, SteamLink.APP_ID)
	_ok("... another friend's do", link.invite.get("name") == "Abe", link.invite)
	link.invite = {}
	link.api.join_requested.emit(77, 22)
	_tick()
	_ok("their invitation taken in Steam itself: asked first, not put in", not net.online() and menus.screen == "people" and view.page == "warn" and "MAX HOSTS" in view.state().title
			and menus._focus_id() == "people_no", [menus.screen, view.state()])
	menus.back()
	_ok("... NO: nothing happens", menus.screen == "join" and not net.online(), menus.screen)
	link.api.join_requested.emit(77, 22)
	_tick()
	menus.press("people_join_yes")
	_ok("... JOIN ANYWAY goes there", net.is_client() and net.address == "steam:22", net.address)
	game.enter_menu()
	_host()
	var told := _come(5, "Max", 22)
	_ok("a blocked person can't join a game you host, and isn't told they're blocked", not net._peers[5].ok and told.size() == 1 and told[0][0] == Net.Msg.REFUSE
			and told[0][1].why == People.NOT_OPEN and told[0][1].final == true, told)
	_come(6, "Abe", 33)
	net.people.look()
	menus.show_screen("people")
	view.press("people_p0")
	view.press("people_block")
	view.press("people_block_yes")
	_ok("blocking somebody in your own game puts them out as well", Blocked.has(33) and not net._peers[6].ok, view.state())
	view.press("people_unblock")
	var still := _come(7, "Abe", 33)
	view.press("people_let_back")
	var now := _come(8, "Abe", 33)
	_ok("unblocked, they stay out of this game until they're let back in", still[0][0] == Net.Msg.REFUSE and net._peers[8].ok and now[0][0] == Net.Msg.WELCOME, [still, now])
	_over()


func _join_screen() -> void:
	menus.show_screen("join")
	menus.press("join_people")
	await process_frame
	_ok("JOIN's PLAYERS has who was in the last game, and the blocked list", menus.screen == "people" and "LEFT" in view.state().buttons.get("people_p0", "")
			and view.state().buttons.people_blocked == "BLOCKED PEOPLE (1)", view.state())
	menus.focus_on("people_blocked")
	_pad(JOY_BUTTON_A)
	await process_frame
	var listed: String = view.state().buttons.get("people_p0", "")
	_pad(JOY_BUTTON_A)
	await process_frame
	_pad(JOY_BUTTON_DPAD_UP)
	_pad(JOY_BUTTON_A)
	await process_frame
	_ok("unblocked with a gamepad", listed == "Max" and Blocked.list().is_empty(), [listed, view.state()])
	_pad(JOY_BUTTON_B, 3)
	_ok("B, B, B: JOIN again", menus.screen == "join", menus.screen)
	for i in 20:
		Blocked.add(1000 + i, "Somebody %d" % i)
	menus.press("join_people")
	menus.press("people_blocked")
	var first: String = view.state().buttons.people_p0
	menus.press("people_more")
	_ok("a long list has pages", first == "Somebody 19" and view.state().buttons.people_p0 == "Somebody 11", view.state())
	menus.press("people_p0")
	menus.press("people_unblock")
	_ok("... the right one is unblocked", not Blocked.has(1011) and Blocked.list().size() == 19)
	menus.show_screen("front")
