extends SceneTree
## The Steam library in addons/godotsteam against what scripts/net/steam_link.gd uses of it (#532), and tools/steam_fake.gd, the
## stand-in the other checks play with, against the same: every function called is there, takes as many arguments and gives
## back the same kind of thing, every signal listened to carries as many. Never starts Steam. Then the game's own screens with the
## stand-in: hosting, the invite list, names, an invitation, joining and everything that can go wrong on the way. After a
## change to online play or its menus, and after a new version of the library:
##   $GODOT --headless --path . --script res://tools/steam_check.gd -- --check

const LINKS := ["res://scripts/net/steam_link.gd", "res://scripts/net/match_search.gd"]
const LINES := {"create_host": 1, "create_client": 2, "get_peer": 1, "get_steam_id_for_peer_id": 1}   # SteamMultiplayerPeer's, and how many arguments
var _bad := 0
var _n := 0
var game: Node
var dir := ""


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	_library()
	await _screens()
	print("STEAM %d checks, %d failed" % [_n, _bad])
	quit(1 if _bad > 0 else 0)


func _tick(secs: float = 0.1) -> void:
	for i in ceili(secs * 60.0):
		game.step_tick(1.0 / 60.0)
	game.step_frame(1.0 / 60.0)


## A friend in the stand-in's folder.
func _friend(id: int, called: String, app: int, lobby: int = 0, state: int = 1) -> void:
	var f := FileAccess.open(dir.path_join("p_%d" % id), FileAccess.WRITE)
	f.store_string(var_to_str({"name": called, "state": state, "app": app, "lobby": lobby}))


func _lobby(id: int, data: Dictionary) -> void:
	var f := FileAccess.open(dir.path_join("l_%d" % id), FileAccess.WRITE)
	f.store_string(var_to_str({"owner": 2, "data": data}))


func _screens() -> void:
	dir = OS.get_cache_dir().path_join("frostbreak_steam_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	game = (load("res://scripts/game.gd") as GDScript).new()
	root.add_child(game)
	await process_frame
	var menus: Menus = game.menus
	var net: Net = game.net
	var link: SteamLink = net.steam
	net.bind_ip = "127.0.0.1"
	menus.show_screen("join")
	_ok("a run without Steam: nothing about it on JOIN, HOST or in names", not link.on and not menus._friends_row.visible)
	_ok("off unless the person turns it on: never even looked for (#536)", not bool(Settings.SPEC["steam"].def) and not link.wanted()
			and link.api == null and link._next_begin == 0.0)
	menus.press("settings")
	menus._show_page(Settings.PAGES.size() - 1)   # (ONLINE, the last)
	_ok("... Settings, ONLINE, says what it does to a gamepad", menus._page_text.text == Settings.STEAM_TEXT
			and (menus._setting_rows["steam"] as UiOption).value_text() == "Off", menus._page_text.text)
	menus._setting_step(1, "steam")
	_ok("... turned on, it is looked for at once", link.wanted() and link._next_begin > 0.0
			and (menus._setting_rows["steam"] as UiOption).value_text() == "On")
	Settings.put("steam", false)
	link._next_begin = 0.0
	menus.show_screen("join")
	game.host_game(7991)
	_tick()
	game.join("kb1")
	game.refresh_lobby()
	_ok("... hosting as ever: the address, no INVITE, P1", not (menus._buttons["lobby_invite"] as Button).visible
			and "Port 7991" in menus.state().online_line and menus.state().slots.any(func(s: Dictionary) -> bool: return s.who == "P1"), menus.state().online_line)
	game.enter_menu()

	_friend(2, "Max", SteamLink.APP_ID)
	_friend(3, "Abe", 0)
	_friend(4, "Asleep", 0, 0, 0)
	link.fake = dir + ",1,Se\u202ean\n"
	link.api = null
	link._next_begin = 0.0
	game.host_game(7991)
	_tick()
	var fake: Object = link.api
	_ok("Steam is there: a lobby for friends says whose game it is", link.on and link.lobby != 0 and net._steam_peer != null
			and fake.getLobbyData(link.lobby, "game") == "frostbreak" and fake.getLobbyData(link.lobby, "host") == "1")
	_ok("a name that turns the text round is cleaned", link.my_name == "Sean", link.my_name)
	game.join("kb1")
	game.join("pad0")
	game.refresh_lobby()
	var who: Array = menus.state().slots.map(func(s: Dictionary) -> String: return s.who)
	_ok("people show by their Steam names, the second on a PC as 2", "Sean" in who and "Sean 2" in who and not "P1" in who, str(who))
	_ok("their panels keep hand and buttons", menus.state().slots.filter(func(s: Dictionary) -> bool: return s.who == "Sean" and s.hand != "").size() == 1)
	_ok("the line says Steam, the address under it", "STEAM" in menus.state().online_line and "Port 7991" in menus._lobby_online_sub.text, menus.state().online_line)
	var me: Dictionary = game._person("pad0")
	me["btn"] = 0
	for i in 2:
		game._lobby_input({"pad0": ["right"] as Array[String]})
	var last: int = me.btn
	game._lobby_input({"pad0": ["join"] as Array[String]})
	_ok("a gamepad walks to INVITE and opens the list", last == Menus.LOBBY_BUTTONS.find("lobby_invite") and menus.screen == "invite", "%d, %s" % [last, menus.screen])
	_ok("friends online, those with the game open first", menus._friends_box.get_children().map(func(b: Node) -> String: return (b as Button).text)
			== ["Max  -  IN THE GAME", "Abe  -  ONLINE"] and menus._focus_id() == "ask_2", menus._focus_id())
	menus.press("ask_2")
	_ok("a press invites", fake.asked == [2] and "INVITED" in (menus._buttons["ask_2"] as Button).text and menus._focus_id() == "ask_2", str(fake.asked))
	net._presses["net9:kb1"] = [["join"]]
	_tick()
	_ok("others go on joining while the list is up", not game._person("net9:kb1").is_empty() and menus.screen == "invite" and game.mode == game.Mode.LOBBY)
	menus.back()
	_ok("back to the join screen", menus.screen == "lobby" and game.in_lobby())
	game._start_match()
	_tick(0.3)
	var shown: Array = game.names.values()
	_ok("the match has the names, the play log still P1", "Sean" in shown and "Sean 2" in shown and "P1" in game.tags.values(), str(shown))
	fake.lobby_invite.emit(2, 5, SteamLink.APP_ID)
	_tick()
	_ok("an invitation during a match leaves it on", game.mode == game.Mode.MATCH and not link.invite.is_empty())
	link.invite = {}
	fake.steam_server_disconnected.emit(3)
	var none := link.lobby == 0
	_tick(4.0)
	_ok("signed out and in again: a new lobby by itself", none and link.lobby != 0)
	var old := link.lobby
	game.enter_menu()
	_tick()
	_ok("stop hosting: no lobby left behind", link.lobby == 0 and not FileAccess.file_exists(dir.path_join("l_%d" % old)))

	fake.deaf = true
	game.host_game(7991)
	_tick(1.0)
	var open := link.lobby
	fake.deaf = false
	_tick(13.0)
	_ok("a lobby Steam never answered about is asked for again", open == 0 and link.lobby != 0)
	game.enter_menu()
	_tick()

	_lobby(77, {"game": "frostbreak", "host": "2"})
	fake.lobby_invite.emit(2, 77, SteamLink.APP_ID)
	_tick()
	_ok("an invitation on the front menu: one press away", menus.screen == "join" and menus._focus_id() == "steamgame_77"
			and "Max INVITES YOU" == (menus._buttons["steamgame_77"] as Button).text, menus._focus_id())
	link.invite = {}
	_friend(2, "Max", SteamLink.APP_ID, 77)
	_lobby(78, {"game": "somebody else's test"})
	_friend(3, "Abe", SteamLink.APP_ID, 78)
	_tick(0.2)
	menus._show_games()
	_tick(0.2)
	menus._show_games()
	var games: Array = menus._friends_row.get_children().map(func(b: Node) -> String: return (b as Control).get("text"))
	_ok("JOIN lists the friend who hosts Frostbreak, not the one in another game", games == ["JOIN Max"], str(games))
	menus.press("steamgame_77")
	_tick()
	_ok("picking it goes for the host's line", net.is_client() and net.address == "steam:2" and "Connecting" in net.status, net.status)
	menus.back()
	_ok("back gives up", not net.online() and menus.screen == "front")
	link.join_lobby(78)
	_tick()
	_ok("a lobby that isn't ours: told, nothing joined", not net.online() and net.status_bad and "isn't a Frostbreak game" in net.status and menus.screen == "join", net.status)
	link.join_lobby(99)
	_tick()
	_ok("a game that's over: told", net.status == "That game is over.", net.status)
	fake.deaf = true
	link.join_lobby(77)
	_tick(1.0)
	var waits: bool = not net.status_bad and link.joining()
	_tick(12.0)
	_ok("Steam that never answers: told after a while", waits and net.status_bad and not link.joining() and "didn't answer" in net.status, net.status)
	fake.deaf = false
	link.join_lobby(77)
	menus.back()
	_tick()
	_ok("back while Steam looks: nothing comes of it later", not net.online() and menus.screen == "front")
	game.host_game(7991)
	_tick()
	fake.join_requested.emit(77, 2)
	_tick()
	_ok("an invitation taken in Steam while hosting: the old game closes, the new one is joined", net.is_client() and net.address == "steam:2" and link.lobby == 0)
	game.enter_menu()
	_ok("the invitation Steam starts the game with is read", SteamLink.lobby_in(["--x", "+connect_lobby", "123456789012345678"]) == 123456789012345678
			and SteamLink.lobby_in(["+connect_lobby"]) == 0 and SteamLink.lobby_in([]) == 0)
	_ok("a long name is cut", SteamLink.clean_name("The Very Longest Name On Steam").length() <= SteamLink.NAME_MAX, SteamLink.clean_name("The Very Longest Name On Steam"))
	_search(fake, link)
	game.queue_free()
	await process_frame
	_ok("closing the game lets go of Steam", not FileAccess.file_exists(dir.path_join("p_1")))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## #553: what UNRANKED's search makes of others' lobbies, which anybody can write anything in. (Two games finding each other: net_check --match.)
func _search(fake: Object, link: SteamLink) -> void:
	var seek: MatchSearch = game.party.seek
	var was := link.fake
	link.fake = ""
	var shut := [seek.why(), link.own_number()]
	link.fake = was
	link.on = false
	shut.append(seek.why())
	link.on = true
	_ok("on Valve's number nobody is looked for; without Steam neither", shut == ["closed", false, "steam"] and seek.why() == "", str(shut))
	game.open_party("unranked")
	game.party.input({"kb1": ["party_ready"]})
	game.party.input({"kb1": ["party_start"]})
	_tick(0.5)
	var ours := link.search_lobby
	var l: Dictionary = fake.take("l_%d" % ours)
	_ok("START looks: a lobby friends don't see, with only what others need in it", game.party.queued and ours != 0 and int(l.type) == MatchSearch.INVISIBLE
			and l.data.size() == 7 and l.data.has_all(["game", "mode", "key", "n", "since", "host", "ids"]) and int(fake.take("p_1").lobby) != ours, str(l))
	var good := {"game": "frostbreak", "mode": "unranked", "key": seek._key(), "n": "1", "since": "0", "host": "9", "ids": "9"}
	var no := [{"game": "x"}, {"mode": "ranked"}, {"key": "74-x"}, {"n": "0"}, {"n": "4"}, {"n": "-1"}, {"host": "0", "ids": "0"}, {"host": "8"}, {"ids": "9,10"}, {"ids": ""}]
	var at := 9000
	seek.blocks = func(id: int) -> bool: return id == 55
	for d in no + [{"n": "2", "ids": "9,55"}]:
		at += 1
		_lobby(at, good.merged(d, true))
	var none := range(9001, at + 1).filter(func(id: int) -> bool: return not seek._read(id).is_empty())
	_lobby(9900, good)
	var there := seek._read(9900)
	_ok("others' lobbies: another game, version, mode, or nonsense is none; nor one with somebody blocked in it", none.is_empty() and there.get("id") == 9
			and seek._now() - float(there.get("since", 0)) <= MatchSearch.LONGEST + 1.0, "%s %s" % [none, there])
	seek.blocks = Blocked.has
	Blocked.add(9, "Nine")
	var shut_out := seek._read(9900).is_empty()
	Blocked.remove(9)
	game.net.people._out.append({"sid": 9, "who": "", "run": ""})
	shut_out = shut_out and seek._read(9900).is_empty()
	game.net.people._out.clear()
	_ok("nor one with somebody on PLAYERS' blocked list, or removed from this party (#551)", shut_out and not seek._read(9900).is_empty())
	# A party of two on its way here, one of them refused at the door.
	seek._token = "t"
	seek._expect = {9: {"n": 2, "side": 1, "ids": [9, 10], "got": 1}}
	seek._guests = [{"device": "net44:pad0", "of": 9}]
	seek.at = MatchSearch.At.GATHER
	seek.refused({"match": "other", "of": 9})
	var still := seek._expect.size() == 1
	seek.refused({"match": "t", "of": 9})
	_ok("one of a party isn't let in: none of it plays, and it isn't asked again at once", still and seek._expect.is_empty() and seek._guests.is_empty() and seek._skip.has(9))
	seek._look_on()
	seek._skip = {}
	_lobby(9900, good.merged({"go": "%s;1" % "a".repeat(32)}))
	seek._seen = {9900: seek._read(9900)}
	seek._decide()
	var stayed := seek.at == MatchSearch.At.LOOKING
	seek.told({"to": 9, "token": "a".repeat(32)})
	_ok("a host nobody here picked can't call us, nor can MOVE without a leader", stayed and seek.at == MatchSearch.At.LOOKING, str(seek.at))
	seek._look_on()
	_ok("looking on starts from a fresh list, not from what a party said before it went", seek._seen.is_empty() and seek._lists == 0)
	game.party.input({"kb1": ["cancel"]})
	_tick()
	_ok("CANCEL takes the lobby away", not game.party.queued and link.search_lobby == 0 and not FileAccess.file_exists(dir.path_join("l_%d" % ours))
			and game.menus.screen == "party", game.menus.screen)
	fake.deaf = true
	game.party.input({"kb1": ["party_start"]})
	_tick(1.0)
	var looks: bool = game.party.queued and link.search_lobby == 0
	seek._since -= MatchSearch.MOST
	_tick(1.1)
	_ok("Steam that never answers: a match with bots all the same", looks and game.mode == game.Mode.MATCH and game.humans.size() == 1 and not game.net.online(), str(game.mode))
	fake.deaf = false
	seek.blocks = Blocked.has
	game.enter_lobby()
	_ok("after it the party is back in its lobby", game.menus.screen == "party" and game.party.on() and not game.party.playing and game.joined.size() == 1
			and int(game.joined[0].spot) == 0 and game.joined[0].step == "class", game.party.text())
	game.enter_menu()


func _library() -> void:
	if not Engine.has_singleton("Steam"):
		_ok("the library loads", false)
		return
	var real := _methods(Engine.get_singleton("Steam"))
	var fake: Object = (load("res://tools/steam_fake.gd") as GDScript).new("", 1, "x")
	var stand := _methods(fake)
	var src := "\n".join(PackedStringArray(LINKS.map(func(f: String) -> String: return FileAccess.get_file_as_string(f))))
	var seen := {}
	var re := RegEx.create_from_string("api\\.call\\(\"(\\w+)\"")
	for hit in re.search_all(src):
		var f := hit.get_string(1)
		var given := _args(src, hit.get_end())
		if f.begins_with("fake_") or seen.get(f, -1) == given:
			continue
		seen[f] = given
		_ok("%s(%d)" % [f, given], real.has(f) and stand.has(f) and _takes(real[f], given) and _takes(stand[f], given)
				and real[f].return.type == stand[f].return.type, "library %s, stand-in %s" % [_say(real.get(f)), _say(stand.get(f))])
	_ok("found the calls", seen.size() >= 24, str(seen.size()))
	var sig := RegEx.create_from_string("api\\.connect\\(\"(\\w+)\"")
	var real_s := _signals(Engine.get_singleton("Steam"))
	var stand_s := _signals(fake)
	for hit in sig.search_all(src):
		var s := hit.get_string(1)
		_ok("signal %s" % s, real_s.has(s) and real_s[s] == stand_s.get(s, -1), "library %s, stand-in %s arguments" % [real_s.get(s), stand_s.get(s)])
	var line: Object = ClassDB.instantiate("SteamMultiplayerPeer")
	_ok("SteamMultiplayerPeer is a MultiplayerPeer", line is MultiplayerPeer)
	var has := _methods(line)
	for f in LINES:
		_ok("line %s(%d)" % [f, LINES[f]], has.has(f) and _takes(has[f], LINES[f]), _say(has.get(f)))
	_ok("line no_nagle", "no_nagle" in line)
	_ok("SteamPacketPeer get_connection_handle", ClassDB.class_has_method("SteamPacketPeer", "get_connection_handle"))
	for c in [["LOBBY_TYPE_FRIENDS_ONLY", SteamLink.LOBBY_FRIENDS], ["LOBBY_TYPE_INVISIBLE", MatchSearch.INVISIBLE],
			["LOBBY_COMPARISON_EQUAL", 0], ["LOBBY_DISTANCE_FILTER_DEFAULT", MatchSearch.NEARBY], ["LOBBY_DISTANCE_FILTER_FAR", MatchSearch.FARTHER], ["FRIEND_FLAG_IMMEDIATE", SteamLink.FRIENDS], ["PERSONA_STATE_OFFLINE", 0],
			["PERSONA_STATE_INVISIBLE", 7], ["STEAM_API_INIT_RESULT_OK", 0], ["CHAT_ROOM_ENTER_RESPONSE_SUCCESS", 1],
			["CHAT_ROOM_ENTER_RESPONSE_DOESNT_EXIST", 2], ["CHAT_ROOM_ENTER_RESPONSE_FULL", 4]]:
		_ok(c[0], ClassDB.class_get_integer_constant("Steam", c[0]) == c[1])


func _ok(what: String, good: bool, more: String = "") -> void:
	_n += 1
	if not good:
		_bad += 1
	print("%s %s%s" % ["ok  " if good else "FAIL", what, "" if good else "   " + more])


func _methods(o: Object) -> Dictionary:
	var out := {}
	for m in o.get_method_list():
		out[m.name] = m
	return out


func _signals(o: Object) -> Dictionary:
	var out := {}
	for s in o.get_signal_list():
		out[s.name] = (s.args as Array).size()
	return out


func _takes(m: Dictionary, n: int) -> bool:
	return n <= (m.args as Array).size() and n >= (m.args as Array).size() - (m.default_args as Array).size()


## How many arguments follow the function's name, up to call's own closing bracket.
func _args(src: String, at: int) -> int:
	var depth := 1
	var n := 0
	while depth > 0:
		var c := src[at]
		if c in "([":
			depth += 1
		elif c in ")]":
			depth -= 1
		elif c == "," and depth == 1:
			n += 1
		at += 1
	return n


func _say(m: Variant) -> String:
	return "none" if m == null else "%d arguments (%d optional) -> %s" % [m.args.size(), m.default_args.size(), type_string(m.return.type)]
