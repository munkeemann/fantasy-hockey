class_name MatchSearch
extends RefCounted
## UNRANKED's search for other parties (#553, Sean, when the party lobby was made: "When everyone ready up the start button will
## put your party into a queue where they find a match"). Party's child; Game moves it on every tick (tick), whatever is on
## the screen. Who plays whom is MatchMaker's.
##
## It is open only with a number of our own on Steam (SteamLink.own_number): on Valve's 480 why() is "closed" and nothing here
## runs. Then START plays at once, the party on one side and bots everywhere else (Party.play), and the screen says so before.
##
## How two parties that never spoke find each other, with no server of ours:
##   - LOOKING: the leader's PC keeps an invisible Steam lobby (searches find it, friends don't see it; the party's own, for
##     friends, stays as it was) whose data says what others need and no more: game, mode, key (what it can play with), n, since,
##     host (the leader's Steam id) and ids (the Steam ids in the party, so that blocked people are never met).
##     It lists the others' every LIST_SECS and asks MatchMaker. In a match that can start, everybody but its host writes the
##     host's id in "pick"; when all have picked it, the host writes "go": a token and who is meant. Only a go from a host one
##     has just picked counts, so what two leaders think can differ for a moment and nothing comes of it. Who doesn't pick, or
##     say go, within PATIENCE is left out for a while: gone, or it sees something else (a block isn't told to anybody).
##   - GATHER, the host: its door is open for those meant, with the token, for GATHER_SECS. Whole parties play; when somebody of a party is
##     missing or leaves, that party goes home. Nobody left: it looks on.
##   - SENDING, another party's leader: tells its own people where to go (Msg.MOVE) and follows (GOING). Each PC brings its people along in
##     its HELLO, so there is nothing to press. The match's START makes it PLAYING.
##   - HOME: the match is over, or something went wrong: everybody goes back to their own leader's PC, which opens the party again.
##     Went it wrong before the match, they are looking again as soon as all are back, with the time they had waited.
## The party's picture is kept meanwhile (`home`) and stands on the screen (frozen); B leaves the queue at every step.
##
## Tests: tests/match_maker_tests.gd (who plays whom), tools/net_check.py --match (several games, over tools/steam_fake.gd).

const INVISIBLE := 3          # Steam's LOBBY_TYPE_INVISIBLE
const NEARBY := 1             # LOBBY_DISTANCE_FILTER_DEFAULT: the same region
const FARTHER := 2            # ..._FAR, after MatchMaker.WIDEN
const RESULTS := 50
const LIST_SECS := 4.0        # between two lists
const LOOK_SECS := 1.0        # between two looks at those it is about
const PATIENCE := 10.0        # s somebody has to answer ...
const SKIP_SECS := 30.0       # ... else they're left out this long
const MOST := MatchMaker.FILL * 2.0   # s: bots then, whatever came between
const LONGEST := 600.0        # no party has waited longer, whatever it says
const ONCE_MORE := 10.0       # s: after a match that didn't come together, not with bots at once: others may be there
const JUST_SAW := 5.0          # s: nor when there was somebody a moment ago: a list can miss them once, or they pressed B and look again
const GATHER_SECS := 25.0
const SEND_SECS := 2.0
const GO_SECS := 20.0         # (shorter than the host waits)
const HOME_SECS := 40.0
const WHY := ["closed", "steam", "address"]   # why it isn't open: no number of our own; Steam isn't there; somebody came by address

enum At { OFF, LOOKING, GATHER, SENDING, GOING, PLAYING, HOME }

var party: Party:             # (weak: it holds this)
	get:
		return _party.get_ref()
var _party: WeakRef
var game: Node
var at := At.OFF
var fill := MatchMaker.FILL   # (--party-fill)
var blocks: Callable = Blocked.has   # (Steam id) -> bool: this person won't play with them (#551)
var home := {}                # a visitor's own party: {to: its leader's Steam id (0: here), of, token, shared, n, kind, faction, picture, people, again, why}
var hold := false             # Game goes through the menu on its way back into the match: keep it all (clear)
var _t := 0.0
var _since := 0.0             # Steam's clock: when this party began to look
var _next := 0.0              # not before this (_t): a lobby, a try
var _next_list := 0.0
var _next_look := 0.0
var _lists := 0
var _alone_at := 0.0          # with nobody but bots not before this (_t)
var _saw := -INF              # when (_t) there was somebody to play with last
var _seen := {}               # lobby -> party (_read)
var _skip := {}               # party -> left out till (_t)
var _late := {}               # party -> since when (_t) it hasn't answered
var _picked := {}             # host -> when (_t) it was picked last
var _said := {}               # what our lobby says
var _unsaid := {}             # ... and what Steam didn't take: said again (tick)
var _until := 0.0
var _token := ""
var _expect := {}             # GATHER: party -> {n, side, ids, got}
var _guests := []             # GATHER: the people who came, as Party.play wants them
var _dest := {}               # {to, token}: the match we go to
var _off := false             # somebody here left the queue on the way: turn round as soon as we're in
var _due := ""                # to be done in the next tick, not in the middle of Net's reading: "go", "host"
var _door := false            # hosting only because of this
var _listens := false
var _logged := 0


func _init(p: Party) -> void:
	_party = weakref(p)
	game = p.game
	for a in LaunchFlags.user():
		if a.begins_with("--party-fill="):
			fill = float(a.substr(13))


func _link() -> SteamLink:
	return game.net.steam


func _me() -> int:
	return int(_link().api.call("getSteamID"))


func _now() -> float:
	return float(_link().api.call("getServerRealTime"))


## Why other parties can't be looked for (one of WHY), "": they can.
func why() -> String:
	var net: Net = game.net
	if not _link().own_number():
		return "closed"
	if not _link().on:
		return "steam"
	return "address" if net.is_host() and net._peers.keys().any(func(id: int) -> bool: return net._peers[id].ok and not net._by_steam.has(id)) else ""


## Our party stands still on the screen: its people are on their way, each PC by itself.
func frozen() -> bool:
	return at == At.SENDING or at == At.GOING or (at == At.HOME and int(home.to) != 0)


func before_match() -> bool:
	return at == At.GOING


## In somebody else's match.
func visiting() -> bool:
	return at == At.PLAYING and not home.is_empty()


## What the queue's screen says: [the line under the title, the hint].
func words() -> Array:
	match at:
		At.GATHER, At.SENDING, At.GOING:
			return ["LEAVING THE QUEUE" if _off else "MATCH FOUND", UiText.PARTY_FOUND]
		At.HOME:
			return ["BACK TO YOUR PARTY", UiText.PARTY_HOME]
	return []


# --- the leader looks ---

func start(since: float = -1.0) -> void:
	home = {}
	_since = since if since > 0.0 else _now()
	_skip = {}
	_saw = -INF
	_look_on()
	_alone_at = _t + (ONCE_MORE if since > 0.0 else 0.0)


func _look_on() -> void:
	_to(At.LOOKING)
	_alone_at = _t + ONCE_MORE
	_next = 0.0
	_next_list = 0.0
	_lists = 0
	_seen = {}   # (what a party that just went home had said would open the same match again)
	_late = {}
	_picked = {}
	_expect = {}
	_guests = []
	_token = ""
	if _link().search_lobby != 0:
		for k in ["pick", "go", "with"]:
			_put(k, "")


## The party isn't in the queue any more (Party.unqueue).
func stop() -> void:
	if at != At.LOOKING and at != At.GATHER:
		return
	_send_guests_off("The other party left the queue.")
	_shut()
	_close_door("The other party left the queue.")
	_to(At.OFF)


## The party is gone from this PC (Party.close).
func clear() -> void:
	if hold:
		return
	_send_guests_off("The other party left the queue.")
	_shut()
	home = {}
	_dest = {}
	_expect = {}
	_token = ""
	_off = false
	_due = ""
	_door = false
	_to(At.OFF)


func waited() -> float:
	return clampf(_now() - _since, 0.0, LONGEST)


func tick(dt: float) -> void:
	_t += dt
	var due := _due
	_due = ""
	match due:
		"go":
			var err: String = game.net.join("%s%d" % [Net.STEAM, int(_dest.to)], 0)
			if err != "":
				go_home(err, true)
			return
		"host":
			if game.net.host(party.port()) != "":
				_home_done()
			else:
				game.net.people.keep_out(home.out)
			return
	if not _unsaid.is_empty() and _t >= _next_look and _link().search_lobby != 0:
		for k in _unsaid.keys():
			_put(k, _unsaid[k])
	match at:
		At.LOOKING:
			_looking()
		At.GATHER:
			_gather()
		At.SENDING:
			if game.net.peer_count() == 0 or _t > _until:
				_go()
		At.GOING:
			if _off and game.net.is_client() and game.net.my_id != 0:
				go_home("", false)
			elif _t > _until:
				go_home(UiText.PARTY_NO_MATCH, true)
		At.HOME:
			_homing()


func _looking() -> void:
	var shut := why()
	if shut != "":   # (Steam went, or somebody came by address)
		party.unqueue()
		game.menus.join_hint(UiText.PARTY_WHY[shut])
		return
	if not _listens:
		_listens = true
		_link().api.connect("lobby_match_list", _on_list)
		_link().api.connect("lobby_data_update", _on_data)
	if _link().search_lobby == 0:
		if _t >= _next:
			_next = _t + (SteamLink.ANSWER_SECS + 1.0 if _link().open_lobby(INVISIBLE, 4, _on_lobby) else 1.0)
	elif _t >= _next_list:
		_next_list = _t + LIST_SECS
		_ask()
	if _t >= _next_look:
		_next_look = _t + LOOK_SECS
		_decide()


func _on_lobby(how: int, id: int) -> void:
	if how != 1:
		_next = _t + 5.0
		return
	if at != At.LOOKING or _link().search_lobby != 0:
		_link().api.call("leaveLobby", id)
		return
	_link().search_lobby = id
	_link().api.call("setLobbyType", id, INVISIBLE)
	_said = {}
	_unsaid = {}
	var me := _mine()
	for x in [["game", SteamLink.GAME], ["mode", party.kind], ["key", me.key], ["n", str(me.n)], ["since", str(int(_since))], ["host", str(me.id)],
			["ids", ",".join(PackedStringArray(me.ids.map(func(i: int) -> String: return str(i))))]]:
		_put(x[0], x[1])


func _put(key: String, value: String) -> void:
	if String(_said.get(key, "")) != value or _unsaid.has(key):
		_said[key] = value
		_unsaid.erase(key)
		if not bool(_link().api.call("setLobbyData", _link().search_lobby, key, value)):
			_unsaid[key] = value


func _shut() -> void:
	if _link().search_lobby != 0 and _link().on:
		_link().api.call("leaveLobby", _link().search_lobby)
	_link().search_lobby = 0
	_said = {}
	_unsaid = {}


## What two games must have the same of to play together (Net._on_hello turns the others away).
func _key() -> String:
	var b: Dictionary = game.net.build
	return "%d-%s" % [game.net.proto, b.rules if String(b.get("rules", "")) != "" else String(b.get("commit", ""))]


## This party as MatchMaker wants it.
func _mine() -> Dictionary:
	var net: Net = game.net
	var ids := [_me()]
	for id in net._peers:
		var who := _link().id_of(net._steam_peer, id) if net._peers[id].ok and net._by_steam.has(id) else 0
		if who != 0 and not who in ids:
			ids.append(who)
	return {"id": _me(), "n": game.joined.size(), "key": _key(), "since": _since, "ids": ids}


func _ask() -> void:
	var api := _link().api
	api.call("addRequestLobbyListStringFilter", "game", SteamLink.GAME, 0)
	api.call("addRequestLobbyListStringFilter", "mode", party.kind, 0)
	api.call("addRequestLobbyListStringFilter", "key", _key(), 0)
	api.call("addRequestLobbyListDistanceFilter", NEARBY if waited() < MatchMaker.WIDEN else FARTHER)
	api.call("addRequestLobbyListResultCountFilter", RESULTS)
	api.call("requestLobbyList")


func _on_list(lobbies: Array) -> void:
	if at != At.LOOKING:
		return
	_lists += 1
	_seen = {}
	for id in lobbies:
		_look_at(int(id))


func _on_data(ok: Variant, id: int, _member: int) -> void:
	if not _seen.has(id):
		return
	if bool(ok):
		_look_at(id)
	else:
		_seen.erase(id)


func _look_at(id: int) -> void:
	_seen.erase(id)
	if id == 0 or id == _link().search_lobby:
		return
	var p := _read(id)
	if not p.is_empty() and int(p.id) != _me():
		_seen[id] = p


## Another party, out of its lobby's data, made fit to use (anybody can write anything there); {}: it is none for us.
func _read(id: int) -> Dictionary:
	var d := {}
	for k in ["game", "mode", "key", "n", "since", "host", "ids", "pick", "go", "with"]:
		d[k] = str(_link().api.call("getLobbyData", id, k)).left(400)
	var ids := Array(String(d.ids).split(",", false)).map(func(x: String) -> int: return int(x))
	var n := int(d.n)
	if int(d.host) <= 0 or d.game != SteamLink.GAME or d.mode != party.kind or d.key != _key() or n < 1 or n > Party.SIZE or not int(d.host) in ids or ids.size() > n \
			or ids.any(blocked):
		return {}
	return {"id": int(d.host), "n": n, "key": d.key, "since": clampf(float(d.since), _now() - LONGEST, _now()), "ids": ids,
			"pick": int(d.pick), "go": String(d.go), "with": int(d.with), "lobby": id}


## Blocked by this PC's person, or removed from this party (#551): no match with them.
func blocked(id: int) -> bool:
	return bool(blocks.call(id)) or game.net.people.is_out(id)


func _of(id: int) -> Dictionary:
	for p in _seen.values():
		if int(p.id) == id:
			return p
	return {}


func _decide() -> void:
	var me := _mine()
	for p in _seen.values():   # a host we picked says go
		if String(p.go) != "" and float(_picked.get(p.id, -INF)) > _t - PATIENCE - LIST_SECS and str(me.id) in String(p.go).get_slice(";", 1).split(","):
			_send(int(p.id), String(p.go).get_slice(";", 0))
			return
	if _lists < 2 and waited() < MOST:
		return   # (nobody seen yet, or only just)
	var all := _seen.values().filter(func(p: Dictionary) -> bool:
		return int(p.with) == 0 and String(p.go) == "" and float(_skip.get(p.id, -1.0)) < _t)
	var m := MatchMaker.of(MatchMaker.plan(all + [me], _now(), fill), me.id)
	var others: Array = (m.sides[0] + m.sides[1]).filter(func(id: int) -> bool: return id != me.id)
	if not others.is_empty():
		_saw = _t
	if _t >= _alone_at and (waited() >= MOST or (m.go and others.is_empty() and _t > _saw + JUST_SAW)):
		_shut()
		_close_door("")
		_to(At.OFF)
		game.net.say("seek: nobody found, bots")
		party.play()
		return
	if not m.go or others.is_empty():
		_late = {}
		_put("pick", "")
		return
	var slow := []
	if int(m.host) == int(me.id):
		_put("pick", "")
		slow = others.filter(func(id: int) -> bool: return int(_of(id).pick) != me.id)
		if slow.is_empty():
			_open(m, others)
			return
	else:
		_put("pick", str(m.host))
		_picked[int(m.host)] = _t
		slow = [int(m.host)]
	var was := _late
	_late = {}
	for id in slow:
		_late[id] = was.get(id, _t)
		if _t - float(_late[id]) > PATIENCE:
			_skip[id] = _t + SKIP_SECS
	for id in others:
		_link().api.call("requestLobbyData", int(_of(id).lobby))


## The match we hosted is over, and everybody is back in our party's lobby (Party.match_over).
func match_over() -> void:
	for id in game.net.guests():
		game.net.send_off(id, "The match is over.", false)
	_close_door("The match is over.")
	_to(At.OFF)


# --- the host gathers them ---

func _open(m: Dictionary, others: Array) -> void:
	var net: Net = game.net
	if not net.online():
		var err := net.host(party.port())
		_door = err == ""
		if err != "":
			party.unqueue()
			game.menus.join_hint(err)
			return
	_token = Net._new_id()
	_guests = []
	_expect = {}
	for id in others:
		var p := _of(id)
		_expect[id] = {"n": int(p.n), "side": 0 if id in m.sides[0] else 1, "ids": p.ids, "got": 0}
	_put("go", "%s;%s" % [_token, ",".join(PackedStringArray(others.map(func(i: int) -> String: return str(i))))])
	_until = _t + GATHER_SECS
	_to(At.GATHER)
	game.refresh_lobby()


func _gather() -> void:
	for id in _expect.keys():
		if int(_of(id).get("with", _me())) not in [0, _me()]:
			_drop_party(id, "", true)   # (gone somewhere else)
	if _t > _until:
		for id in _expect.keys():
			if int(_expect[id].got) < int(_expect[id].n):
				_skip[id] = _t + SKIP_SECS
				_drop_party(id, UiText.PARTY_NO_MATCH, true)
	if _expect.is_empty():
		_look_on()
		game.refresh_lobby()
	elif _expect.values().all(func(e: Dictionary) -> bool: return int(e.got) == int(e.n)):
		var came := _guests
		_guests = []
		_expect = {}
		_shut()
		_to(At.PLAYING)
		party.play(came)
	elif _t >= _next_look:
		_next_look = _t + LOOK_SECS
		for id in _expect:
			if not _of(id).is_empty():
				_link().api.call("requestLobbyData", int(_of(id).lobby))


## A party that was meant isn't any more: those of it who are here already go home.
func _drop_party(id: int, why_: String, again: bool) -> void:
	_expect.erase(id)
	var gone := {}
	for g in _guests.duplicate():
		if int(g.of) == id:
			_guests.erase(g)
			gone[int(String(g.device).substr(3).get_slice(":", 0))] = true
	for peer in gone:
		game.net.send_off(peer, why_, again)


func _send_guests_off(why_: String) -> void:
	for id in _expect.keys():
		_drop_party(id, why_, true)


func _close_door(why_: String) -> void:
	if _door and game.net.is_host() and not game.net._peers.values().any(func(p: Dictionary) -> bool: return p.ok and not p.get("guest", false)):
		game.net.stop(why_)
	_door = false


## Host: whether a PC that says HELLO may come in; else why not, in words. back: it was here already and dropped.
func turns_away(from: int, d: Dictionary, back: bool) -> String:
	var token := String(d.get("match", ""))
	if token != "" and token == _token and at != At.GATHER and at != At.PLAYING:
		return "The match is over."
	if back or not party.on():
		return ""
	if token != "":
		var n: int = (d.get("people", []) as Array).size()
		var who := _link().id_of(game.net._steam_peer, from) if game.net._by_steam.has(from) else 0
		if at == At.HOME and token == String(home.token):
			return "" if n >= 1 and game.joined.size() + n <= Party.SIZE else UiText.PARTY_FULL
		var e: Dictionary = _expect.get(int(d.get("of", 0)), {})
		if at != At.GATHER or token != _token or e.is_empty() or n < 1 or int(e.got) + n > int(e.n) or not who in e.ids:
			return "That match has already started."
		return ""
	if at == At.GATHER or at == At.SENDING:
		return "That party is just going into a match. Try again in a minute."
	return UiText.PARTY_FULL if party.full() else ""


## Host: one of those we wait for isn't let in (People.refuses): then the party isn't whole, and all of it goes home.
func refused(d: Dictionary) -> void:
	var id := int(d.get("of", 0))
	if at == At.GATHER and String(d.get("match", "")) == _token and _expect.has(id):
		_skip[id] = _t + SKIP_SECS
		_drop_party(id, UiText.PARTY_NO_MATCH, true)


## Host: a PC is in (turns_away let it): it brought its people with it.
func arrived(from: int, d: Dictionary) -> void:
	var token := String(d.get("match", ""))
	if token == "":
		return
	var pre := "net%d:" % from
	if at == At.HOME and token == String(home.token):
		if int(d.get("quit", 0)) != 0:   # (it left the queue on the way: that holds for all of them)
			home.again = false
			home.why = UiText.PARTY_LEFT
		for q: Dictionary in d.people:
			party.come_back(pre + String(q.dev), q, int(d.get("quit", 0)) == 0 and not bool(home.played))
	elif token == _token:
		game.net._peers[from]["guest"] = true
		var e: Dictionary = _expect.get(int(d.get("of", 0)), {})
		if at != At.GATHER or e.is_empty():
			return   # (one who dropped in the match: Net gives them their skater back)
		for q: Dictionary in d.people:
			e.got += 1
			_guests.append({"device": pre + String(q.dev), "role": q.role, "hand": q.hand, "skins": q.skins, "team": int(e.side), "of": int(d.of)})
		game.net.say("seek here: %d of %d" % [e.got, e.n])
		if int(d.get("quit", 0)) != 0:   # (B on the way here: its whole party goes home)
			_drop_party(int(d.of), UiText.PARTY_LEFT, false)


## Host: a PC went; bye: it meant to.
func peer_left(peer: int, bye: bool) -> void:
	if at != At.GATHER:
		return
	for g in _guests:
		if String(g.device).begins_with("net%d:" % peer):
			_guests = _guests.filter(func(x: Dictionary) -> bool: return x.device != g.device)
			_drop_party(int(g.of), UiText.PARTY_LEFT if bye else UiText.PARTY_NO_MATCH, not bye)
			return


# --- another party's: going there ---

## Leader: a host said go. The party's people first, then this PC.
func _send(to: int, token: String) -> void:
	_dest = {"to": to, "token": token}
	_keep_home(0)
	_put("pick", "")
	_put("with", str(to))
	_until = _t + SEND_SECS
	game.net.send_move(_dest)
	_to(At.SENDING)
	game.refresh_lobby()


## Another PC of the party: its leader says where to go (Net, NetGuard.read_move). Only out of the queue, and only over Steam.
func told(d: Dictionary) -> void:
	if at != At.OFF or d.is_empty() or not game.net.over_steam() or not party.on() or not party.queued or game.mode != game.Mode.LOBBY:
		return
	_dest = d
	_keep_home(int(String(game.net.address).substr(Net.STEAM.length())))
	_go()
	_off = blocked(int(d.to))   # (their leader doesn't know whom they blocked: they turn round, and the party with them)


func _go() -> void:
	_to(At.GOING)
	_until = _t + GO_SECS
	_due = "go"
	game.refresh_lobby()


## The party as it stands, for the screen and for the way back.
func _keep_home(to: int) -> void:
	var picture := []
	var people := []
	for j in game.joined:
		var e: Dictionary = j.duplicate(true)
		e["here"] = game.net.local_device(String(j.device))
		e["lead"] = party.leads(j)
		e["device"] = e.here if e.here != "" else "gone:%d" % picture.size()
		e["btn"] = Party.BUTTONS.find("party_start") if e.here != "" else -1
		picture.append(e)
		if e.here != "":
			people.append({"dev": e.here, "role": String(j.role), "hand": game.hand_of(j), "skins": (j.get("skins", {}) as Dictionary).duplicate()})
	home = {"to": to, "of": to if to != 0 else _me(), "token": _dest.token, "shared": to == 0 and game.net.is_host(), "n": picture.size(),
			"kind": party.kind, "since": _since, "out": game.net.people._out.duplicate(true), "faction": (game.factions as Array).duplicate(), "picture": picture, "people": people, "again": false, "why": ""}
	game.joined = picture.duplicate(true)
	_off = false


## What this PC's HELLO says more, on its way to a match or back home.
func hello() -> Dictionary:
	if home.is_empty() or people_gone():
		return {}
	var to := int(home.to) if at == At.HOME else int(_dest.get("to", 0))
	if to == 0 or game.net.address != "%s%d" % [Net.STEAM, to]:
		return {}
	var out := {"match": home.token, "of": home.of, "people": (home.people as Array).duplicate(true)}
	if _off if at == At.GOING else bool(home.get("quit", false)):
		out["quit"] = 1
	return out


func people_gone() -> bool:
	return (home.people as Array).is_empty()


## The match began (Game.net_start).
func started() -> void:
	if at == At.GOING:
		_shut()
		_to(At.PLAYING)


## Net: a join failed, or the line to a host is gone. True: it was one of ours, and this went on from there.
func lost(why_: String, again: bool) -> bool:
	match at:
		At.GOING:
			go_home(why_, again and not _off)
			return true
		At.PLAYING:
			if home.is_empty():
				return false
			go_home(why_, false)
			return true
		At.HOME:
			if int(home.to) == 0:
				return false
			if _t < _until:
				_next = _t + 1.5
				return true
			game.net.say("seek: the party is gone")
			clear()
			game.net.stop()
			game.enter_menu()
			game.menus.notice("YOUR PARTY IS GONE", UiText.PARTY_GONE)
			return true
	return false


## B, or CANCEL, with the party on its way.
func cancel_here() -> void:
	if at == At.HOME:
		clear()
		game.enter_menu("play")
	elif not _off:
		_off = true
		Audio.ui("back")


# --- home again ---

## Back to our own party, `again`: into the queue again once everybody's there.
func go_home(why_: String, again: bool) -> void:
	var h := home
	var played := at == At.PLAYING
	_to(At.HOME)
	_shut()
	if game.net.online():
		game.net.stop()
	h.again = again
	h.why = why_
	h.quit = _off
	h.played = played
	_off = false
	_due = ""
	game.factions = (h.faction as Array).duplicate()
	party.kind = h.kind
	party.queued = int(h.to) != 0
	party.queue_t = 0.0
	var list: Array = h.picture.duplicate(true)
	if int(h.to) == 0:
		list = list.filter(func(j: Dictionary) -> bool: return j.here != "" and (game.controls.has(j.here) or String(j.here).begins_with("fake")))
		for j in list:
			j.erase("here")
			j.erase("lead")
	for j in list:
		j["step"] = "class" if played else "ready"
	game.joined = list
	_until = _t + HOME_SECS
	_next = _t + 0.5
	if game.mode != game.Mode.LOBBY:
		game.enter_lobby()
	else:
		game.menus.show_screen("party")
		game.refresh_lobby()
	if int(h.to) == 0:
		if list.is_empty():   # (their gamepad went meanwhile)
			clear()
			game.enter_menu()
		elif h.shared:
			_due = "host"
			game.menus.join_hint(UiText.PARTY_WAITS)
		else:
			_home_done()


func _homing() -> void:
	if int(home.to) == 0:
		if game.joined.size() >= int(home.n) or _t > _until:
			_home_done()
	elif _t >= _next:
		_next = _until + 10.0   # (in, but never shown its lobby: no more tries after that)
		if _t > _until or game.net.join("%s%d" % [Net.STEAM, int(home.to)], 0) != "":
			lost("", false)


## The leader's PC: everybody is back, or won't come any more.
func _home_done() -> void:
	var h := home
	home = {}
	_dest = {}
	_to(At.OFF)
	var all: bool = game.joined.size() >= int(h.n)
	if h.again and all and party.start(h.since):
		return
	game.menus.join_hint(h.why if all else UiText.PARTY_SHORT)


## Another PC of the party: the leader's join screen is here (Game.net_lobby). False: not to be shown now.
func lobby_came() -> bool:
	if at == At.HOME:
		home = {}
		_dest = {}
		_to(At.OFF)
	return at == At.OFF


func _to(now: At) -> void:
	at = now
	_next_look = 0.0
	if _logged != int(at):
		_logged = int(at)
		game.net.say("seek %s" % At.keys()[at])
