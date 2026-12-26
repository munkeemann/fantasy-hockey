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
## The queue: from START, with everyone ready, till somebody cancels, comes or goes. Nothing looks for a match yet: that goes
## in search(), called every tick on the leader's PC while the party is queued.
##
## Drawn by PartyView (scripts/view/party_view.gd) over PartyStage.

const SIZE := 3
const KINDS := ["ranked", "unranked"]
const BUTTONS := ["party_ready", "party_start", "party_invite", "party_back"]
const FIRST := ["ranger", "heavy", "rogue"]   # what each slot starts as (Claude's pick)

var game: Node                 # scripts/game.gd
var kind := ""                 # "ranked", "unranked"; "": no party (the bots' join screen)
var queued := false
var queue_t := 0.0             # s in the queue, counted on each PC
var last_role := ""            # what the leader played last, for the next party
var _asked := false            # a client: its person was sent in
var _shown := []
var _test_t := 0.0             # --net-test's stand-ins (_test_tick)
var _test_n := 0
var _said := ""
var _count := 0                # people when it was last looked at


func _init(g: Node) -> void:
	game = g


func on() -> bool:
	return kind != ""


## The screen opens (Game.enter_lobby).
func entered() -> void:
	_shown = []
	_asked = false


func close() -> void:
	kind = ""
	queued = false
	queue_t = 0.0


## Whoever leads: the first person on the PC that holds the party. {}: nobody there just now (their gamepad went).
func leader() -> Dictionary:
	for j in game.joined:
		if not String(j.device).begins_with("net"):
			return j
	return {}


func leads(j: Dictionary) -> bool:
	return not j.is_empty() and is_same(j, leader())


## This PC may start, invite and pick the faction.
func leads_here() -> bool:
	return not game.net.is_client()


func is_ready(j: Dictionary) -> bool:
	return String(j.get("step", "")) == "ready"


func all_ready() -> bool:
	return not game.joined.is_empty() and game.joined.all(is_ready)


func full() -> bool:
	return game.joined.size() >= SIZE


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
	if full() or not game._person(dev).is_empty():
		return
	var me := j.duplicate(true)
	me["device"] = dev
	if game.joined.any(func(q: Dictionary) -> bool: return q.tag == me.tag):
		me["tag"] = game._free_tag()
	_add(me)
	game.refresh_lobby()


# --- the queue ---

func start() -> bool:
	if queued or not all_ready():
		return false
	queued = true
	queue_t = 0.0
	for j in game.joined:
		j["btn"] = BUTTONS.find("party_start") if leads(j) else -1
	Audio.ui("select")
	return true


func unqueue() -> void:
	queued = false
	queue_t = 0.0


## Somebody wants out of the queue. One of the leader's friends has to ready up again before it can start.
func _cancel(me: Dictionary) -> void:
	unqueue()
	if not leads(me):
		me["step"] = "class"
		me["btn"] = -1
	Audio.ui("back")


## The leader's PC, every tick in the queue. Finding a match goes here (its own ticket).
func search(_dt: float) -> void:
	pass


func tick(dt: float) -> void:
	if queued:
		queue_t += dt
		if leads_here():
			search(dt)
	game.menus.party_view.show_queue(queued, queue_t)
	if game.net.test:
		_test_tick(dt)


# --- presses ---

## The buttons a person's cursor can be on now, in the row's order.
func buttons_of(me: Dictionary) -> Array:
	if queued:
		return ["party_start"]   # (CANCEL)
	return BUTTONS if leads(me) else ["party_ready", "party_back"]


## The PC that holds the party: everybody's presses, a batch a device (Game._lobby_input).
func input(presses: Dictionary) -> void:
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


## A press with their cursor on the button row. True: the screen was left.
func _on_button(me: Dictionary, p: Array, out: bool, far: bool) -> bool:
	var row := buttons_of(me)
	var at := maxi(row.find(BUTTONS[int(me.btn)]), 0)
	if "left" in p:
		at = maxi(at - 1, 0)
	elif "right" in p:
		at = mini(at + 1, row.size() - 1)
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
			"party_invite":
				if not far:
					game.menus.press("party_invite")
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


## Another PC's own presses: they go to the leader's (Game._client_lobby_input). True: this PC left.
func client_input(presses: Dictionary) -> bool:
	var here := mine()
	for dev in presses:
		var p: Array = presses[dev]
		var me: Dictionary = game._person(game.net.my_device(dev))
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
		var err: String = game.net.host(int(Settings.val("net_port")))
		if err != "":
			game.menus.join_hint(err)
			return
		game.refresh_lobby()
	game.menus.show_screen("invite")


# --- showing ---

## This PC's people, in slot order.
func mine() -> Array:
	var out: Array = game.joined.filter(func(j: Dictionary) -> bool: return game.net.local_device(String(j.device)) != "")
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
	game.name_people()
	var net: Net = game.net
	if leads_here():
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
		var lit := int(j.btn) < 0 and net.local_device(String(j.device)) != ""
		spots.append({"tag": j.tag, "called": game.called(j), "role": String(j.role), "ready": is_ready(j), "lit": lit,
				"dev": net.local_device(String(j.device)), "leads": leads(j)})
		ice.append({"look": game.skin_of(j), "hand": game.hand_of(j), "light": 1.0 if is_ready(j) else 0.6})
	var cells := []
	for j in mine():
		cells.append({"tag": String(j.tag), "called": game.called(j), "team": 0, "place": int(j.spot), "role": String(j.role),
				"dev": net.local_device(String(j.device)), "step": String(j.step), "btn": int(j.btn), "hand": game.hand_of(j),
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
			"online": game.online_info(), "away": net.turned_away.duplicate(true)}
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


## --net-test: this PC's stand-in changes its class, readies up; the leader's starts once two are ready; the friend's takes the
## party out of the queue after 2 s, readies up again, and it's started again.
func _test_tick(dt: float) -> void:
	_test_t += dt
	if _test_t < 0.5:
		return
	_test_t = 0.0
	var here := mine()
	if here.is_empty() or game.joined.size() < 2:
		return
	var me: Dictionary = here[0]
	var p := ""
	if queued:
		if not leads_here() and queue_t > 2.0 and _test_n < 2:
			_test_n = 2
			p = "back"
	elif _test_n == 0:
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
