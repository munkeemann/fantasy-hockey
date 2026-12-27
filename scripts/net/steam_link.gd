class_name SteamLink
extends Node
## Steam (#532, Sean: "We are going to need to add Steam online integration, including showing player names and inviting.
## That really needs to work seamlessly"): the only script that talks to it (addons/godotsteam). Net's child, moved on by
## Net.begin_tick.
##
## A host has two doors open at once: its port, as ever (Net._peer), and Steam's (Net._steam_peer), which needs no address, no
## port and no Tailscale: Valve carries it. So a friend with Steam and one without can join the same game.
##
## The Steam lobby is only how a friend finds the host: friends-only, the host alone in it, its data says whose game it is.
## Joining: into the lobby, read the host's Steam id, out again, and Net.join("steam:<id>"): from there on it's Net's
## as any other join (the version check, a drop and coming back). Nothing here is kept by hand: whenever Net hosts, _tend
## sees to it that there is a lobby, and whenever it doesn't, that there is none, whatever happened in between (Steam
## started late, signed out, a lobby that never came).
##
## Everything here works with no Steam, no library or no answer: `on` stays false and online play is by address.
##
## Until Frostbreak has a number of its own on Steam it goes by APP_ID 480, Valve's example game ("Spacewar"), which everybody
## has: friends see "Playing Spacewar", and an invite works only for a friend whose Frostbreak is already open (Steam would
## start Spacewar for the others). Lobbies of other people's tests share that number, so ours say so in their data.
##
## Only for who turns on Settings' "Steam invites" (#536): from the moment we say we're Spacewar, Steam lays Spacewar's
## controller layout over the pad whenever our window is in front, and the game gets nothing from it, menus or match, till it
## is closed. A number of our own (its layout "Gamepad") ends that.
##
## Finding strangers to play (#553) is MatchSearch's (match_search.gd), which talks to Steam through `api` here; it stays shut as long as
## the number is Valve's (own_number).
##
## Flags: --no-steam (leave it alone), --steam-fake=DIR,ID,NAME (tools/steam_fake.gd stands in for Steam, in tests). A
## headless run never touches the real one.

const APP_ID := 480
const VALVES := 480              # Valve's example's: a number everybody's tests share, so nobody is looked for on it (own_number)
const GAME := "frostbreak"       # what our lobbies say they are
const FAKE := "res://tools/steam_fake.gd"
const LOBBY_FRIENDS := 1         # Steam's LOBBY_TYPE_FRIENDS_ONLY
const LOBBY_SLOTS := 16          # (people pass through it: more than can play)
const FRIENDS := 4               # Steam's FRIEND_FLAG_IMMEDIATE: the friends list
const ANSWER_SECS := 12.0        # Steam gets this long to answer (some calls just never do)
const AGAIN_SECS := 15.0         # ... and is asked again this long after it didn't
const LOOK_SECS := 5.0           # how often a friend's lobby is asked what it is
const NAME_MAX := 16
const ENTER_WORDS := {2: "That game is over.", 4: "That game is full."}   # why Steam didn't let us in (ChatRoomEnterResponse)

var net: Net
var api: Object                  # Steam's singleton (or the stand-in); null: none
var on := false                  # Steam is up and somebody's signed in
var my_name := ""
var lobby := 0                   # the host's lobby (0: none yet)
var invite := {}                 # the last invitation that came: {lobby, name}
var _t := 0.0
var _opening := -1.0             # when a lobby was asked for (_t; -1: none on its way)
var _opened := Callable()        # ... for whom (open_lobby); none: the host's own
var search_lobby := 0            # MatchSearch's lobby (0: none): not one to leave as it is entered
var _next := 0.0                 # not before this (_t) again
var _next_begin := 0.0
var fake := ""                   # --steam-fake's DIR,ID,NAME (flow_check sets it)
var _want := 0                   # the lobby being joined
var _want_at := 0.0
var _started := false            # looked at what Steam started the game with (once)
var _seen := {}                  # a friend's lobby -> {at: when it was last asked about, ours: bool}


## Starts Steam if it can be. Cheap to call again: it asks at most every AGAIN_SECS.
func begin() -> void:
	if on or _t < _next_begin:
		return
	if not wanted():
		return
	_next_begin = _t + AGAIN_SECS
	if api == null:
		api = _find()
		if api == null:
			_next_begin = INF
			return
		api.connect("lobby_created", _on_created)
		api.connect("lobby_joined", _on_joined)
		api.connect("lobby_invite", _on_invite)
		api.connect("lobby_data_update", _on_data)
		api.connect("join_requested", func(id: int, _friend: int) -> void: join_lobby(id))
		api.connect("join_game_requested", func(_user: int, how: String) -> void: join_lobby(lobby_in(how.split(" "))))
		api.connect("steam_server_disconnected", func(_why: int) -> void: _lost_lobby())
	var got: Dictionary = api.call("steamInitEx", APP_ID, false)
	on = int(got.get("status", 1)) == 0
	if not on:
		return   # (Steam isn't running, or nobody's signed in)
	my_name = clean_name(str(api.call("getPersonaName")))
	api.call("initRelayNetworkAccess")   # (Valve's network takes a few seconds to warm up: before anybody joins)


## Whether Steam may be started: the person's setting (the tests' stand-in always).
func wanted() -> bool:
	return bool(Settings.val("steam")) or fake != "" or Array(LaunchFlags.user()).any(func(a: String) -> bool: return a.begins_with("--steam-fake="))


## Whether the game goes by a number of its own on Steam (the tests' stand-in counts as one).
func own_number() -> bool:
	return APP_ID != VALVES or fake != ""


## Settings' "Steam invites" was changed.
func wanted_changed() -> void:
	_next_begin = 0.0
	begin()


## Lets go of Steam as the game closes (Net, once its lines are shut).
func end() -> void:
	if not on:
		return
	for id in [lobby, search_lobby]:
		if id != 0:
			api.call("leaveLobby", id)
	lobby = 0
	search_lobby = 0
	on = false
	api.call("steamShutdown")


func _find() -> Object:
	for a in LaunchFlags.user():
		if a == "--no-steam":
			return null
		if a.begins_with("--steam-fake="):
			fake = a.substr(13)
	if fake != "":
		var f := fake.split(",")
		return (load(FAKE) as GDScript).new(f[0], int(f[1]), f[2])
	if DisplayServer.get_name() == "headless" or not Engine.has_singleton("Steam") or not ClassDB.class_exists("SteamMultiplayerPeer"):
		return null
	return Engine.get_singleton("Steam")


## Every tick (Net.begin_tick, after what came over the line was read: a goodbye goes before its hang-up).
func pump(dt: float) -> void:
	_t += dt
	if not on:
		return
	api.call("run_callbacks")
	if not _started:
		_started = true
		join_lobby(lobby_in(OS.get_cmdline_args()))   # (an invitation taken with the game closed)
	_tend()
	if _want != 0 and _t > _want_at + ANSWER_SECS:
		_give_up("Steam didn't answer. Try again in a moment.")


## A lobby whenever we host, none when we don't.
func _tend() -> void:
	if not net.is_host():
		if lobby != 0:
			api.call("leaveLobby", lobby)
			lobby = 0
		return
	if lobby != 0 or _t < _next:
		return
	if _opening >= 0.0 and _t < _opening + ANSWER_SECS:
		return
	_opening = _t
	_opened = Callable()
	api.call("createLobby", LOBBY_FRIENDS, LOBBY_SLOTS)


## MatchSearch's: a lobby of another type. `then` gets (how, id) as from Steam. One is made at a time, since Steam doesn't say
## which of them it made; false: another is on its way.
func open_lobby(type: int, slots: int, then: Callable) -> bool:
	if not on or (_opening >= 0.0 and _t < _opening + ANSWER_SECS):
		return false
	_opening = _t
	_opened = then
	api.call("createLobby", type, slots)
	return true


func _on_created(how: int, id: int) -> void:
	_opening = -1.0
	if _opened.is_valid():
		var then := _opened
		_opened = Callable()
		then.call(how, id)
		return
	if how != 1:
		_next = _t + AGAIN_SECS
		return
	if not net.is_host() or lobby != 0:
		api.call("leaveLobby", id)   # (it stopped hosting meanwhile, or an earlier one came after all)
		return
	lobby = id
	api.call("setLobbyType", id, LOBBY_FRIENDS)   # (should it be one asked for by open_lobby that came late)
	api.call("setLobbyData", id, "game", GAME)
	api.call("setLobbyData", id, "host", str(api.call("getSteamID")))
	api.call("setLobbyData", id, "name", my_name)
	api.call("setLobbyJoinable", id, true)
	net.steam_changed()


func _lost_lobby() -> void:
	if lobby == 0:
		return
	api.call("leaveLobby", lobby)
	lobby = 0
	_next = _t + 3.0
	net.steam_changed()


# --- the line itself (Net's) ---

## A host's door for Steam friends. null when it can't be.
func host_peer() -> MultiplayerPeer:
	if not on:
		return null
	if api.has_method("fake_host"):
		return api.call("fake_host")
	var p := _new_peer()
	return p if p != null and int(p.call("create_host", 0)) == OK else null


## The line to a host, by its Steam id. null when it can't be.
func join_peer(id: int) -> MultiplayerPeer:
	if not on or id <= 0:
		return null
	if api.has_method("fake_join"):
		return api.call("fake_join", id)
	var p := _new_peer()
	return p if p != null and int(p.call("create_client", id, 0)) == OK else null


func _new_peer() -> MultiplayerPeer:
	var p := ClassDB.instantiate("SteamMultiplayerPeer") as MultiplayerPeer
	if p != null:
		p.set("no_nagle", true)   # (what a tick sends goes at once, not 5 ms later with the next)
	return p


## This PC's person's Steam id (0: no Steam).
func my_id() -> int:
	return int(api.call("getSteamID")) if on else 0


## Whose Steam account is at the other end of a host's Steam line (0: not known): Steam's own word, not the other game's.
func id_of(line: MultiplayerPeer, peer: int) -> int:
	if not on or line == null:
		return 0
	return int(api.call("fake_id", line, peer) if api.has_method("fake_id") else line.call("get_steam_id_for_peer_id", peer))


## The round trip to somebody on the other end of a Steam line, s.
func rtt(peer: MultiplayerPeer, id: int) -> float:
	var one: Object = peer.call("get_peer", id)
	if one == null or not one.has_method("get_connection_handle"):
		return 0.0
	var got: Dictionary = api.call("getConnectionRealTimeStatus", int(one.call("get_connection_handle")), 0, true)
	return maxf(float((got.get("connection_status", {}) as Dictionary).get("ping", 0)), 0.0) / 1000.0


# --- friends ---

## The friends who are on Steam now, those with the game open first, then by name: [{id, name, here (its game is open),
## game (the lobby of the Frostbreak game they host, else 0)}].
func friends() -> Array:
	var out := []
	if not on:
		return out
	for i in int(api.call("getFriendCount", FRIENDS)):
		var id := int(api.call("getFriendByIndex", i, FRIENDS))
		if id <= 0 or Blocked.has(id) or int(api.call("getFriendPersonaState", id)) in [0, 7]:   # (#551; offline, invisible)
			continue
		var plays: Dictionary = api.call("getFriendGamePlayed", id)
		var here := int(plays.get("id", 0)) == APP_ID
		var at := int(plays.get("lobby", 0)) if here else 0
		out.append({"id": id, "name": _friend_name(id), "here": here, "game": at if at != 0 and _is_ours(at) else 0})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.here if a.here != b.here else String(a.name).naturalnocasecmp_to(b.name) < 0)
	return out


func _friend_name(id: int) -> String:
	var n := clean_name(str(api.call("getFriendPersonaName", id)))
	return n if n != "" else "A friend"


## Whether a friend's lobby is a Frostbreak game: asked of Steam (now and then again), false till it has answered.
func _is_ours(id: int) -> bool:
	var s: Dictionary = _seen.get(id, {"at": -INF, "ours": false})
	if _t > float(s.at) + LOOK_SECS:
		s.at = _t
		_seen[id] = s
		api.call("requestLobbyData", id)
	return s.ours


func _on_data(ok: Variant, id: int, _member: int) -> void:
	if _seen.has(id):
		_seen[id].ours = bool(ok) and str(api.call("getLobbyData", id, "game")) == GAME


## The host asks a friend in. false: it couldn't be sent (no lobby yet).
func ask(friend: int) -> bool:
	return on and lobby != 0 and bool(api.call("inviteUserToLobby", lobby, friend))


func _on_invite(who: int, id: int, _game: int) -> void:
	if id == 0 or id == lobby or Blocked.has(who):
		return
	invite = {"lobby": id, "name": _friend_name(who), "from": who}
	net.game.steam_invited(String(invite.name))


# --- joining ---

## Into a friend's game: an invitation taken (in Steam or in the game), or a friend picked on the JOIN screen.
func join_lobby(id: int) -> void:
	if not on or id == 0 or id == lobby or id == _want:
		return
	net.game.steam_joining()   # (whatever was on is left first; that also lets go of any other join: cancel)
	invite = {}
	_want = id
	_want_at = _t
	api.call("joinLobby", id)


## Stops waiting for a friend's lobby (Net.stop).
func cancel() -> void:
	_want = 0


func joining() -> bool:
	return _want != 0


func _on_joined(id: int, _permissions: int, _locked: bool, how: int) -> void:
	if id == lobby or id == search_lobby or (_want != id and _opening >= 0.0):
		return   # (the one we just made)
	var wanted := id == _want
	var ours := how == 1 and str(api.call("getLobbyData", id, "game")) == GAME
	var host := int(str(api.call("getLobbyData", id, "host"))) if ours else 0
	if how == 1:
		api.call("leaveLobby", id)
	if not wanted:
		return
	_want = 0
	if how != 1:
		_give_up(ENTER_WORDS.get(how, "Steam wouldn't let you into that game. Ask for a new invite."))
	elif not ours or host <= 0:
		_give_up("That isn't a Frostbreak game any more. Ask for a new invite.")
	elif host == int(api.call("getSteamID")):
		_give_up("That's your own game.")
	elif Blocked.has(host):
		net.game.steam_blocked_host(host)   # (#551: they're asked first)
	else:
		var err: String = net.game.join_game("%s%d" % [Net.STEAM, host], 0)
		if err != "":
			_give_up(err)


func _give_up(why: String) -> void:
	_want = 0
	net.game.net_failed(why)


## The lobby in the words Steam starts or wakes the game with ("+connect_lobby <id>"), 0: none.
static func lobby_in(words: PackedStringArray) -> int:
	var i := words.find("+connect_lobby")
	return int(words[i + 1]) if i >= 0 and i + 1 < words.size() and words[i + 1].is_valid_int() else 0


# --- names ---

## A name as it can be shown: one line, nothing that turns the text round, no longer than fits over a skater.
static func clean_name(s: String) -> String:
	var out := ""
	for c in s:
		var u := c.unicode_at(0)
		if u < 32 or (u >= 127 and u < 160) or (u >= 0x200B and u <= 0x200F) or (u >= 0x2028 and u <= 0x202E) \
				or (u >= 0x2060 and u <= 0x206F) or u == 0xFEFF or u == 0x061C:
			continue
		out += c
	out = out.strip_edges()
	return out if out.length() <= NAME_MAX else out.left(NAME_MAX - 1).strip_edges() + "…"
