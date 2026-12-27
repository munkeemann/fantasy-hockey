class_name Party
extends RefCounted
## The party for RANKED and UNRANKED (#542, Sean: "add a "lobby" screen with your character and two empty slots and an
## invite button. When people join they should show up in the lobby and be able to change their character. When everyone
## ready up the start button will put your party into a queue where they find a match").
##
## It is the join screen's other kind (Game.Mode.LOBBY while `kind` is set), so its people are Game.joined, and names, drops
## (#529), Steam and other PCs' presses work as there. Everybody is on side 0, "spot" is their slot (0..2) and "step" is
## "class" (choosing) or "ready". The PC that opened it holds it (the host, once INVITE has opened it to friends); the first
## person on that PC leads: START, INVITE and the faction are theirs. The others' presses come through Net (LOBBY_PRESSES)
## and everyone sees the result in LOBBY ("party": the kind, "queued"). A PC that comes in joins by itself.
##
## START, with everyone ready (#553): UNRANKED looks for other parties when that is open (MatchSearch, `seek`), and is in the queue
## till somebody cancels, comes or goes; else it plays at once, the party on one side and bots everywhere else (play). After the
## match the party is back here. RANKED has no matches yet, says so and doesn't start.
##
## Drawn by PartyView (scripts/view/party_view.gd) over PartyStage.

const SIZE := 3
const KINDS := ["ranked", "unranked"]
const BUTTONS := ["party_ready", "party_start", "party_invite", "party_back", "party_people"]   # (party_people: #551, with friends in it)
const FIRST := ["ranger", "heavy", "rogue"]   # what each slot starts as (Claude's pick)

var game: Node                 # scripts/game.gd
var kind := ""                 # "ranked", "unranked"; "": no party (the bots' join screen)
var queued := false
var queue_t := 0.0             # s in the queue, counted on each PC
var last_role := ""            # what the leader played last, for the next party
var seek: MatchSearch          # #553: finding other parties
var playing := false           # the PC that holds the party: its match is on (Game.joined is the match's then)
var found := false             # ... with people of other parties in it
var far_search := ""           # a client: what the leader's PC says of the search (search_says)
var _picks_was := []           # the join screen's bot picks, put aside for the match
var _asked := false            # a client: its person was sent in
var _shown := []
var _test_t := 0.0             # --net-test's stand-ins (_test_tick)
var _test_n := 0
var _said := ""
var _count := 0                # people when it was last looked at
var _test_party := 2           # --party-size=N: people the stand-ins wait for before they start
var _test_cancel := PackedStringArray()   # --party-cancel=looking,gather,...: B once in each of these (MatchSearch.At), in this order
var _test_vanish := ""         # --party-vanish=<one of them>: this game is gone, no goodbye
var _test_done := false        # a match was played
var _test_over := 0.0


func _init(g: Node) -> void:
	game = g
	seek = MatchSearch.new(self)
	for a in LaunchFlags.user():
		if a.begins_with("--party-size="):
			_test_party = int(a.substr(13))
		elif a.begins_with("--party-cancel="):
			_test_cancel = a.substr(15).split(",")
		elif a.begins_with("--party-vanish="):
			_test_vanish = a.substr(15)


func on() -> bool:
	return kind != ""


## The screen opens (Game.enter_lobby).
func entered() -> void:
	_shown = []
	_asked = false


func close() -> void:
	kind = "" if not seek.hold else kind
	queued = false
	queue_t = 0.0
	if playing and not seek.hold:
		game.bot_picks = _picks_was
		playing = false
	seek.clear()


## Whoever leads: the first person on the PC that holds the party. {}: nobody there just now (their gamepad went).
func leader() -> Dictionary:
	if seek.frozen():
		return game.joined.filter(func(j: Dictionary) -> bool: return j.get("lead", false)).reduce(func(_a: Dictionary, j: Dictionary) -> Dictionary: return j, {})
	for j in game.joined:
		if not String(j.device).begins_with("net"):
			return j
	return {}


func leads(j: Dictionary) -> bool:
	return not j.is_empty() and is_same(j, leader())


## This PC may start, invite and pick the faction.
func leads_here() -> bool:
	return int(seek.home.to) == 0 if seek.frozen() else not game.net.is_client()


## This PC's device of a person, "" when they're on another.
func _here(j: Dictionary) -> String:
	return String(j.get("here", "")) if seek.frozen() else game.net.local_device(String(j.device))


func port() -> int:
	return game.flag_port if game.flag_port > 0 else int(Settings.val("net_port"))


func is_ready(j: Dictionary) -> bool:
	return String(j.get("step", "")) == "ready"


func all_ready() -> bool:
	return not game.joined.is_empty() and game.joined.all(is_ready)


func full() -> bool:
	return game.joined.filter(func(j: Dictionary) -> bool: return not j.get("guest", false)).size() >= SIZE


## A device takes the first free slot. False: it has one, or the party is full.
func join(dev: String) -> bool:
	if full() or not game._person(dev).is_empty():
		return false
	var role := last_role if game.joined.is_empty() and last_role != "" else ""
	_add({"device": dev, "role": role, "tag": game._free_tag(), "hand": game.saved_hand(dev), "skins": game.saved_skins(dev)})
	return true


func _add(me: Dictionary) -> void:
	var slot := 0
	while game.joined.any(func(j: Dictionary) -> bool: return int(j.spot) == slot):
		slot += 1
	if not String(me.get("role", "")) in UiText.classes():
		me["role"] = FIRST[slot]
	me.merge({"team": 0, "spot": slot, "step": "class", "btn": -1, "picked": me.role}, true)
	game.joined.append(me)
	unqueue()


## A dropped PC is back (Game.person_back): their person as they were, if there's room; they ready up again.
func back_in(j: Dictionary, dev: String) -> void:
	if playing:   # (their skater is theirs again already: this is for the lobby after it, or a rematch)
		var it := j.duplicate(true)
		it["device"] = dev
		if game.holder(int(it.team), int(it.spot)).is_empty() and game._person(dev).is_empty():
			game.joined.append(it)
		return
	if j.get("guest", false):
		return
	if full() or not game._person(dev).is_empty():
		return
	var me := j.duplicate(true)
	me["device"] = dev
	if game.joined.any(func(q: Dictionary) -> bool: return q.tag == me.tag):
		me["tag"] = game._free_tag()
	_add(me)
	game.refresh_lobby()


## Somebody of this party is back from another party's match (MatchSearch).
func come_back(dev: String, q: Dictionary, ready: bool) -> void:
	_add({"device": dev, "role": q.role, "tag": game._free_tag(), "hand": q.hand, "skins": q.skins})
	game.joined.back()["step"] = "ready" if ready else "class"


# --- the queue ---

## `since`: when they began to look, for a party that is back from a match that never came.
func start(since: float = -1.0) -> bool:
	if queued or not all_ready() or kind == "ranked":
		return false
	if seek.why() != "":
		play()
		return true
	queued = true
	seek.start(since)
	queue_t = seek.waited()
	_count = game.joined.size()
	for j in game.joined:
		j["btn"] = BUTTONS.find("party_start") if leads(j) else -1
	Audio.ui("select")
	return true


func unqueue() -> void:
	queued = false
	queue_t = 0.0
	seek.stop()


## The match (#553): this party on the first side, `guests` (MatchSearch: other parties' people, each with their "team") where they
## belong, bots everywhere else. Everybody stands where their class usually does, as far as that is free. The bots' level, the arena and the
## ice are this PC's, as in any match it hosts; the bots' classes the usual ones.
func play(guests: Array = []) -> void:
	queued = false
	playing = true
	found = not guests.is_empty()
	_picks_was = game.bot_picks
	game.bot_picks = [["", "", ""], ["", "", ""]]
	for j in game.joined:
		j["slot"] = int(j.spot)
		j.erase("spot")
	for g in guests:
		var j: Dictionary = g.duplicate(true)
		j.merge({"tag": game._free_tag(), "guest": true, "picked": g.role, "btn": -1}, true)
		game.joined.append(j)
	for j in game.joined:
		j["step"] = "ready"
	for usual in [true, false]:
		for j in game.joined:
			if (String(j.role) in game.ROLES) == usual:
				game.spot_of(j)
	game.name_people()
	game.net.say("party plays: %d people, %d of other parties" % [game.joined.size(), guests.size()])
	game._start_match()


## Game.enter_lobby: back from the match, the others' parties to theirs.
func match_over() -> void:
	if not playing:
		return
	playing = false
	found = false
	game.bot_picks = _picks_was
	game.joined = game.joined.filter(func(j: Dictionary) -> bool: return not j.get("guest", false))
	for j in game.joined:
		var slot := int(j.get("slot", 0))
		j.erase("slot")
		j.merge({"team": 0, "spot": slot, "step": "class", "btn": -1}, true)
	seek.match_over()


## What the search is, for the party's screens on every PC: one of MatchSearch.WHY, "" (it can look), "found".
func search_says() -> String:
	if game.net.is_client() and not seek.frozen():
		return far_search
	return "found" if seek.at == MatchSearch.At.GATHER else seek.why()


## ... from the leader's PC (Game.net_lobby).
func told_search(s: String) -> void:
	far_search = s if s in MatchSearch.WHY or s == "found" else ""


## The queue's words: [the line under the title, the hint].
func words() -> Array:
	var said := seek.words()
	if not said.is_empty():
		return said
	if search_says() == "found":
		return ["MATCH FOUND", UiText.PARTY_FOUND]
	var t := int(queue_t)
	return ["LOOKING FOR A MATCH   %d:%02d" % [t / 60, t % 60], UiText.PARTY_LOOKS]


## Somebody wants out of the queue. One of the leader's friends has to ready up again before it can start.
func _cancel(me: Dictionary) -> void:
	unqueue()
	if not leads(me):
		me["step"] = "class"
		me["btn"] = -1
	Audio.ui("back")


func tick(dt: float) -> void:
	if queued:
		queue_t += dt
	game.menus.party_view.show_queue(queued)
	if game.net.test:
		_test_tick(dt)


# --- presses ---

## The buttons a person's cursor can be on now, in the row's order.
func buttons_of(me: Dictionary) -> Array:
	if queued:
		return ["party_start"]   # (CANCEL)
	var row := BUTTONS if leads(me) else ["party_ready", "party_back", "party_people"]
	return row if game.net.people.any() else row.slice(0, -1)


## The PC that holds the party: everybody's presses, a batch a device (Game._lobby_input).
func input(presses: Dictionary) -> void:
	if seek.frozen():
		_frozen_input(presses)
		return
	for dev in presses:
		var p: Array = presses[dev]
		if p.is_empty():
			continue
		var far := String(dev).begins_with("net")
		var me: Dictionary = game._person(dev)
		var out := "back" in p or "cancel" in p
		if "gone" in p:   # #530
			game.joined.erase(me)
			continue
		if me.is_empty():
			if out and not far:
				game.leave_lobby()
				return
			if "join" in p and join(dev):
				Audio.ui("select")
			continue
		if queued:
			if out or "party_start" in p or ("join" in p and int(me.btn) >= 0):
				_cancel(me)
			continue
		if "party_start" in p or "start" in p:
			if leads(me) and "start" in p:
				me["step"] = "ready"
			_try_start(me)
			continue
		if "party_ready" in p:
			_toggle(me)
			continue
		if leads(me) and ("team_prev" in p or "team_next" in p):
			game.step_faction(0, 1 if "team_next" in p else -1)
			continue
		if int(me.btn) >= 0:
			if _on_button(me, p, out, far):
				return
			continue
		if not is_ready(me):   # (ready: what they play stands till they take it back)
			if "hand" in p:
				game._switch_hand(me)
			if "skin" in p:
				game._step_skin(me)
			var dir := int("right" in p or "class_next" in p) - int("left" in p or "class_prev" in p)
			if dir != 0:
				step_class(me, dir)
		if "join" in p:
			if not is_ready(me):
				me["step"] = "ready"
			if leads(me):
				me["btn"] = BUTTONS.find("party_start")
		elif "down" in p:
			me["btn"] = BUTTONS.find("party_start" if leads(me) and is_ready(me) else "party_ready")
		elif out:
			if is_ready(me):
				me["step"] = "class"
			elif not leads(me):
				game.joined.erase(me)
			elif game.joined.size() > 1:
				me["btn"] = BUTTONS.find("party_back")   # (it ends the party for everyone: one more press)
			else:
				game.leave_lobby()
				return
	game.refresh_lobby()


## On the way to a match or back: there is only B, or CANCEL.
func _frozen_input(presses: Dictionary) -> void:
	for dev in presses:
		if not String(dev).begins_with("net") and presses[dev].any(func(x: String) -> bool: return x in ["back", "cancel", "party_start", "join"]):
			seek.cancel_here()
			return


## A press with their cursor on the button row. True: the screen was left.
func _on_button(me: Dictionary, p: Array, out: bool, far: bool) -> bool:
	var row := buttons_of(me)
	var at := maxi(row.find(BUTTONS[int(me.btn)]), 0)
	if "left" in p:
		at = posmod(at - 1, row.size())
	elif "right" in p:
		at = posmod(at + 1, row.size())
	me["btn"] = BUTTONS.find(row[at])
	if out or "up" in p:
		me["btn"] = -1
	elif "join" in p:
		match String(row[at]):
			"party_ready":
				_toggle(me)
			"party_start":
				_try_start(me)
			"party_back":
				if not leads(me):
					game.joined.erase(me)   # (a PC's only person: that PC has left by itself, client_input)
				else:
					game.menus.press("party_back")
					return true
			"party_invite", "party_people":
				if not far:   # (another PC's person: their own game opens it, client_input)
					game.menus.press(String(row[at]))
	return false


func _toggle(me: Dictionary) -> void:
	me["step"] = "class" if is_ready(me) else "ready"
	if is_ready(me) and leads(me):
		me["btn"] = BUTTONS.find("party_start")
	elif not is_ready(me):
		me["btn"] = -1


func _try_start(me: Dictionary) -> void:
	if not leads(me):
		return
	if kind == "ranked":
		game.menus.join_hint(UiText.RANKED_CLOSED)
		return
	if start():
		game.menus.join_hint("")
	else:
		game.menus.join_hint("Everyone has to be ready first")


func step_class(me: Dictionary, dir: int) -> void:
	var list := UiText.classes()
	me["role"] = list[wrapi(maxi(list.find(String(me.role)), 0) + dir, 0, list.size())]
	me["picked"] = me.role
	if leads(me):
		last_role = me.role


## Another PC's own presses: they go to the leader's (Game._client_lobby_input). True: not these (this PC left, or opened PLAYERS).
func client_input(presses: Dictionary) -> bool:
	if seek.frozen():
		_frozen_input(presses)
		return true
	var here := mine()
	for dev in presses:
		var p: Array = presses[dev]
		var me: Dictionary = game._person(game.net.my_device(dev))
		if int(me.get("btn", -1)) == BUTTONS.find("party_people") and "join" in p and not queued:   # #551
			game.menus.press("party_people")
			return true
		if queued or here.size() > 1 or me.is_empty():
			continue
		var btn := int(me.btn)
		if (btn < 0 and not is_ready(me) and ("back" in p or "cancel" in p)) or (btn == BUTTONS.find("party_back") and "join" in p):
			game.enter_menu()
			return true
	return false


## INVITE: opens the party to friends the first time, then the list of them.
func invite() -> void:
	if not leads_here() or queued:
		return
	if not game.net.online():
		var err: String = game.net.host(port())
		if err != "":
			game.menus.join_hint(err)
			return
		game.refresh_lobby()
	game.menus.show_screen("invite")


# --- showing ---

## This PC's people, in slot order.
func mine() -> Array:
	var out: Array = game.joined.filter(func(j: Dictionary) -> bool: return _here(j) != "")
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.spot) < int(b.spot))
	return out


## Who stands where in the picture: [middle, left, right], {}: an open slot. This PC's (first) person is in the middle.
func places() -> Array:
	var here := mine()
	var out := here.slice(0, 1) if not here.is_empty() else []
	var rest: Array = game.joined.filter(func(j: Dictionary) -> bool: return out.is_empty() or not is_same(j, out[0]))
	rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.spot) < int(b.spot))
	out.append_array(rest)
	while out.size() < SIZE:
		out.append({})
	return out.slice(0, SIZE)


## Anything changed (Game._refresh_lobby).
func refresh() -> void:
	var net: Net = game.net
	if not seek.frozen():
		game.name_people()
	if seek.frozen():
		pass
	elif leads_here():
		if queued and not all_ready():
			unqueue()
		_check_count()
		net.lobby_changed()
	elif mine().is_empty() and not _asked and not full() and game.fake_humans == 0:
		_asked = true   # in by itself: whoever pressed JOIN here
		var dev: String = game.menus.last_dev if game.controls.has(game.menus.last_dev) else "kb1"
		net.send_press(dev, ["join"], Settings.hand(dev), Settings.skins_of(dev))
	_say()
	var spots := []
	var ice := []
	for j in places():
		if j.is_empty():
			spots.append({"tag": ""})
			ice.append({"look": "", "light": 0.3})
			continue
		var lit := int(j.btn) < 0 and _here(j) != ""
		spots.append({"tag": j.tag, "called": game.called(j), "role": String(j.role), "ready": is_ready(j), "lit": lit,
				"dev": _here(j), "leads": leads(j)})
		ice.append({"look": game.skin_of(j), "hand": game.hand_of(j), "light": 1.0 if is_ready(j) else 0.6})
	var cells := []
	for j in mine():
		cells.append({"tag": String(j.tag), "called": game.called(j), "team": 0, "place": int(j.spot), "role": String(j.role),
				"dev": _here(j), "step": String(j.step), "btn": int(j.btn), "hand": game.hand_of(j),
				"key": game._hand_key(j), "skin": game.skin_of(j), "skins": Skins.of(game.look_of(j)).size(),
				"skin_key": game._skin_key(j), "party": "queued" if queued else ("leader" if leads(j) else "member")})
	var marks := {}
	for id in BUTTONS:
		marks[id] = []
	for j in game.joined:
		if int(j.btn) >= 0:
			marks[BUTTONS[int(j.btn)]].append({"tag": j.tag, "called": game.called(j), "team": 0})
	var waits: Array = game.joined.filter(func(j: Dictionary) -> bool: return not is_ready(j)).map(func(j: Dictionary) -> String: return game.called(j))
	var d := {"kind": kind, "queued": queued, "spots": spots, "cells": cells, "marks": marks, "faction": String(game.factions[0]),
			"leads": leads_here(), "all": all_ready(), "waits": waits, "ready": not mine().is_empty() and is_ready(mine()[0]), "n": game.joined.size(),
			"search": search_says(), "people": net.people.any(), "online": game.online_info(), "away": net.turned_away.duplicate(true)}
	if [d] == _shown:
		return
	_shown = [d.duplicate(true)]
	game.menus.party_view.update(d)
	if game.stage != null:
		game.stage.set_spots(ice)


## The party isn't the one that queued any more (somebody left): out of the queue.
func _check_count() -> void:
	if queued and game.joined.size() != _count:
		unqueue()
	_count = game.joined.size()


# --- tools ---

## What the party is, a line in the log when it changes: "ranked P1 ranger ready, P2 heavy class, queued".
func text() -> String:
	var who: Array = game.joined.map(func(j: Dictionary) -> String: return "%s %s %s" % [j.tag, j.role, j.step])
	return "%s: %s%s" % [kind, ", ".join(PackedStringArray(who)), ", queued" if queued else ""]


func _say() -> void:
	if text() != _said:
		_said = text()
		game.net.say("party " + _said)


## --net-test: this PC's stand-in changes its class and readies up; the leader's starts once --party-size people are ready, and starts
## again after a --party-cancel. Once a match was played and everybody is back, the game ends.
func _test_tick(dt: float) -> void:
	_test_t += dt
	if _test_t < 0.5 or seek.frozen():
		return
	_test_t = 0.0
	var here := mine()
	if here.is_empty() or game.joined.size() < _test_party:
		return
	if _test_done:
		if _test_n < 9:
			_test_n = 9
			game.net.say("test: the party is together again: %s" % text())
			game.quit_soon(5.0)
		return
	if queued:
		return
	var me: Dictionary = here[0]
	for j in here:
		if not is_ready(j) and is_ready(me):
			me = j
	var p := ""
	if _test_n == 0:
		_test_n = 1
		p = "right"
	elif not is_ready(me) or (leads_here() and all_ready()):
		p = "join"
	if p == "":
		return
	if leads_here():
		input({String(me.device): [p]})
	else:
		game.net.send_press(game.net.local_device(String(me.device)), [p])


## --net-test, every tick whatever is on (Game.step_tick): --party-cancel, --party-vanish, and on from the final score.
func test_any(dt: float) -> void:
	var now: String = MatchSearch.At.keys()[seek.at].to_lower()
	if _test_vanish == now:
		print("net: test: gone")
		OS.kill(OS.get_process_id())
	if not _test_cancel.is_empty() and _test_cancel[0] == now and in_queue_screen():
		_test_cancel.remove_at(0)
		game.net.say("test: B while %s" % now)
		game._lobby_input({String(mine()[0].device): ["cancel"]})
	if game.at_score():
		_test_done = true
		_test_over += dt
		if _test_over > 1.0 and playing:
			_test_over = 0.0
			game.enter_lobby()


func in_queue_screen() -> bool:
	return game.in_lobby() and queued and not mine().is_empty()
