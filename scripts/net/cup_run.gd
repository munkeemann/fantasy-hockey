class_name CupRun
extends RefCounted
## A tournament between people (#563) as it is played. The rules of it are Cup's, the screens CupView's ("cup_hall": who is on which
## team; "cup_bracket": who meets whom).
##
## The PC that opened it holds it and hosts every match, one after the other; everybody else in the game watches those they aren't in.
## A seat nobody has, or whose PC is gone, is a skater less (Match.sit_out), till that PC is back in; with bots (#566, the host's
## pick) one of them plays it. The goalies are the AI's, as when nobody takes the goal in any match. A team with nobody left for
## AWAY_SECS gives the match up.
##
## Between PCs: the host sends the whole Cup when anything in it changes (Net.Msg.CUP, and with START); the others ask (CUP_ASK: a seat,
## a class). Several people on one PC each take a seat with their own device.

const AWAY_SECS := 30.0

var game: Node                 # scripts/game.gd
var cup: Cup = null            # null: none is on
var guest := false             # `cup` is that of the host this PC joined
var on := false                # a match of it is on, or its final score
var end := []                  # that match's result for its final score (Menus.show_end's)
var at_start := {}             # message() as that match began (START's)
var _pair := []                # its teams
var _at := []                  # which it is (Cup.next)
var _seat_of := {}             # host: its skaters: id -> [team, seat]; the ones not here sit out
var _was := []                 # the join screen's factions, put back after it
var _claimed := false          # a guest was given a seat, or has asked for one
var _away := [0.0, 0.0]        # host: how long each side of the match has had nobody
var _test := false             # --cup: tools/net_check.py's
var _test_t := 0.0


func _init(g: Node) -> void:
	game = g


func is_open() -> bool:
	return cup != null and not guest and game.net.is_host()


## Hosting one, between its matches.
func shared() -> bool:
	return is_open() and game.mode == game.Mode.MENU


# --- the hall ---

## A new one, this device's person on the first team.
func open(dev: String) -> void:
	close()
	cup = Cup.new()
	guest = false
	if dev != "":
		_do(dev, {"seat": 0})
	game.enter_menu("cup_hall")


## It is over for this PC (Game.enter_menu, to anywhere else).
func close() -> void:
	cup = null
	guest = false
	_claimed = false


func port() -> int:
	return game.flag_port if game.flag_port > 0 else int(Settings.val("net_port"))


## INVITE: opens it to other PCs the first time, then the list of friends (or the address to read out).
func invite() -> void:
	if guest or cup == null:
		return
	if not game.net.online():
		var err: String = game.net.host(port())
		if err != "":
			game.menus.cup_view.say(err)
			return
	game.menus.show_screen("invite")


func resize(teams: int, side: int) -> void:
	if guest or cup == null or cup.begun():
		return
	cup.resize(teams, side)
	tell()


## The host's Bots row: none, or how good they are.
func step_level(dir: int) -> void:
	if guest or cup == null or cup.begun():
		return
	cup.set_bots(Cup.LEVELS[wrapi(Cup.LEVELS.find(cup.bots) + dir, 0, Cup.LEVELS.size())])
	tell()


## One free seat's bot (the host's to set). False: nothing to set there.
func step_bot(t: int, k: int, dir: int) -> bool:
	if guest or cup == null or not cup.step_bot(t, k, dir, int(Settings.val("difficulty"))):
		return false
	tell()
	return true


## The people on this PC, as [team, seat].
func mine() -> Array:
	var out := []
	if cup != null:
		for t in cup.teams:
			for k in cup.side:
				if not cup.seats[t][k].is_empty() and cup.seats[t][k].here and game.net.local_device(String(cup.seats[t][k].dev)) != "":
					out.append(Vector2i(t, k))
	return out


## Whose class this device changes: its own person, else the first on this PC. {}: nobody here has a seat.
func whose(dev: String) -> Dictionary:
	var p := cup.person(game.net.my_device(dev)) if cup != null else {}
	if p.is_empty() and not mine().is_empty():
		var at: Vector2i = mine()[0]
		p = cup.seats[at.x][at.y]
	return p


## A press on a seat: a free one is taken, one's own is given up. The host frees one whose PC is gone.
func press_seat(t: int, k: int, dev: String) -> void:
	if cup == null or cup.begun() or t >= cup.teams or k >= cup.side:
		return
	var p: Dictionary = cup.seats[t][k]
	if p.is_empty():
		_ask(dev, {"seat": t * Cup.MAX_SIDE + k})
	elif String(p.dev) == game.net.my_device(dev):
		_ask(dev, {"seat": -1})
	elif not guest and not p.here:
		cup.seats[t][k] = {}
		tell()


func step_role(dir: int, dev: String) -> void:
	var p := whose(dev)
	if p.is_empty():
		return
	var all := UiText.classes()
	_ask(game.net.local_device(String(p.dev)), {"role": all[wrapi(all.find(p.role) + dir, 0, all.size())]})


## Something this PC's person wants: done here, or asked of the host.
func _ask(dev: String, d: Dictionary) -> void:
	if guest:
		d.merge({"hand": Settings.hand(dev), "skins": Settings.skins_of(dev)})
		game.net.ask_cup(dev, d)
	else:
		_do(dev, d)
		tell()


## Net (the host): another PC's device asks.
func asked(dev: String, d: Dictionary) -> void:
	if shared():
		_do(dev, d)
		tell()


func _do(dev: String, d: Dictionary) -> void:
	if d.has("seat"):
		var i := int(d.seat)
		if i < 0:
			cup.leave(dev)
			return
		var p := cup.person(dev).duplicate()
		if p.is_empty():
			p = {"dev": dev, "name": _name_for(dev), "role": "", "here": true, "who": game.net.who_of(dev)}
		p["hand"] = game.saved_hand(dev)
		p["skins"] = game.saved_skins(dev)
		if not cup.sit(p, i / Cup.MAX_SIDE, i % Cup.MAX_SIDE) and cup.person(dev).is_empty():
			var at := cup.free_seat()   # (somebody was quicker)
			cup.sit(p, at.x, at.y)
	elif d.has("role") and String(d.role) in UiText.classes() and not cup.person(dev).is_empty():
		cup.person(dev)["role"] = String(d.role)


## A name nobody else here has: the PC's Steam name, else what they are to the host.
func _name_for(dev: String) -> String:
	var nm: String = game.net.pc_name(dev)
	if nm == "":
		nm = "Friend" if dev.begins_with("net") else "Host"
	var had := []
	for t in cup.seats:
		for p in t:
			had.append(p.get("name", ""))
	var out := nm
	var n := 1
	while out in had:
		n += 1
		out = "%s %d" % [nm.left(SteamLink.NAME_MAX - 3), n]
	return out


## START: the bracket is drawn.
func begin() -> void:
	if guest or cup == null or cup.begun():
		return
	if cup.why_not() != "":
		game.menus.cup_view.say(cup.why_not())
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if _test:
		rng.seed = 563
	cup.begin(rng)
	game.menus.show_screen("cup_bracket")
	tell("cup_bracket")


## Another one with the same teams.
func again() -> void:
	if guest or cup == null:
		return
	var next := Cup.new()
	next.resize(cup.teams, cup.side)
	next.bots = cup.bots
	next.fill = cup.fill
	for t in Cup.MAX_TEAMS:
		for k in Cup.MAX_SIDE:
			if cup.seats[t][k].get("here", false):
				next.seats[t][k] = cup.seats[t][k]
	cup = next
	game.menus.show_screen("cup_hall")
	tell("cup_hall")


# --- its matches ---

## PLAY: the next one. One that can't be played goes to the team that is here.
func play() -> void:
	if guest or cup == null or on or cup.next().is_empty():
		return
	if cup.walks() >= 0:
		cup.walkover(cup.walks())
		tell()
		return
	_pair = cup.pair()
	_at = cup.next()
	_away = [0.0, 0.0]
	_seat_of = {}
	_was = game.factions.duplicate()
	game.factions = ["realm", "greenskins"]
	game.joined.clear()
	var lines := [Cup.FIRST.duplicate(), Cup.FIRST.duplicate()]
	var people := {}
	for s in 2:
		for k in cup.side:
			var p: Dictionary = cup.seats[_pair[s]][k]
			var spot: int = Cup.SPOTS[k]
			if p.is_empty():
				if cup.bot_at(_pair[s], k) != "":
					lines[s][spot] = cup.bot_at(_pair[s], k)
					_seat_of[s * 3 + spot] = [_pair[s], k]
				continue
			var j := {"device": p.dev, "team": s, "spot": spot, "role": p.role, "picked": p.role, "tag": "P%d" % (game.joined.size() + 1),
					"hand": p.hand, "skins": p.skins, "name": p.name}
			people[s * 3 + spot] = {"device": j.device, "tag": j.tag, "name": j.name, "index": game.joined.size(), "hand": game.hand_of(j), "skin": game.skin_of(j)}
			_seat_of[s * 3 + spot] = [_pair[s], k]
			lines[s][spot] = p.role
			game.joined.append(j)
	on = true
	at_start = message()
	game._start_match(false, {"lines": lines, "people": people, "rules": game.rules_wanted(), "difficulty": cup.bots if cup.bots > 0 else int(Settings.val("difficulty"))})


## SKIP: a match between bots alone, without playing it.
func skip() -> void:
	if guest or cup == null or on:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if cup.toss(rng):
		tell()


## Host: a bot plays this skater of the match on.
func bot_on(id: int) -> bool:
	return _seat_of.has(id) and cup.bot_at(_seat_of[id][0], _seat_of[id][1]) != ""


## Net (a guest): the host's match begins (Game.net_start); {}: it is none of a tournament's.
func started(d: Variant) -> void:
	var c: Cup = Cup.from_dict(d.get("cup")) if d is Dictionary else null
	if c == null or c.next().is_empty():
		on = false
		return
	cup = c
	guest = true
	if not on:
		_was = game.factions.duplicate()
	on = true
	_pair = c.pair()
	_at = c.next()


## The words a match opens with (Game._start_match).
func opening() -> Array:
	return [Cup.round_name(_at[0], cup.rounds()).to_upper(), "%s  v  %s" % [Cup.team_name(_pair[0]), Cup.team_name(_pair[1])]]


## Game._start_match, as the match is made (every PC): seats nobody has are off the ice from the start; those of PCs that are gone
## as well (the others hear it with the snapshots).
func prepare(m: Match) -> void:
	if not guest:
		_sit_out(m)


func _sit_out(m: Match) -> void:
	for s in m.skaters:
		if not s.is_goalie():
			var out: bool = not _seat_of.has(s.id) or not (cup.seats[_seat_of[s.id][0]][_seat_of[s.id][1]].get("here", false) or bot_on(s.id))
			if out != m.sits_out(s.id):
				m.sit_out(s.id, out)
				game.net.say("cup: skater %d %s" % [s.id, "sits out" if out else "is on"])


## Host, before each tick of a match. False: it is given up, and this PC is at the bracket.
func before_step(m: Match, dt: float) -> bool:
	_sit_out(m)
	if m.phase == Match.Phase.OVER:
		return true
	for s in 2:
		if cup.manned(_pair[s], true) > 0:
			_away[s] = 0.0
			continue
		if _away[s] == 0.0:
			game.hud.toast("%s HAVE NOBODY LEFT  -  %d SECONDS TO COME BACK" % [Cup.team_name(_pair[s]).to_upper(), int(AWAY_SECS)], UiTheme.GOLD, 4.0)
		_away[s] += dt
	if maxf(_away[0], _away[1]) < AWAY_SECS:
		return true
	cup.walkover(0 if _away[0] < _away[1] else 1)
	next()
	return false


## The match is over: its result, at once, on every PC.
func settle(m: Match) -> void:
	if not on or not end.is_empty():
		return
	var w := 0 if m.score[0] > m.score[1] else 1
	var last: bool = _at[0] == cup.rounds() - 1
	if cup.next() == _at and not cup.settle(m.score[0], m.score[1], m.overtime):
		return
	end = ["%s WIN%s" % [Cup.team_name(_pair[w]).to_upper(), " THE TOURNAMENT" if last else ""], UiTheme.team(w), "%d  -  %d" % [m.score[0], m.score[1]],
			"%s%s:  %s  v  %s" % [Cup.round_name(_at[0], cup.rounds()), ", after overtime" if m.overtime else "", Cup.team_name(_pair[0]), Cup.team_name(_pair[1])]]


## CONTINUE on the final score: back to the bracket, everybody.
func next() -> void:
	game.enter_menu("cup_bracket")
	tell("cup_bracket")


## Game.enter_menu, first thing: a match of it is left. True: it was the way on from the final score, all done.
func leaving(screen: String) -> bool:
	if not on:
		return false
	if game.at_score() and screen == "front" and not guest:
		next()
		return true
	on = false
	end = []
	game.factions = _was.duplicate()
	game.joined.clear()
	game.menus.cup_labels(false, false)
	return false


# --- between PCs ---

func message(go: String = "") -> Dictionary:
	var d := cup.to_dict()
	for t in d.seats:
		for p in t:
			p.erase("who")   # (how the host knows a PC again: nobody else's to see)
	return {"cup": d, "go": go}


## The host: something changed. go: the screen everybody should be on now.
func tell(go: String = "") -> void:
	if cup == null or guest:
		return
	if game.net.is_host():
		game.net.send_cup(message(go))
	_say(go)
	game.menus.cup_view.refresh()


## Net (a guest): the host's tournament as it is now.
func told(d: Dictionary) -> void:
	var c := Cup.from_dict(d.get("cup"))
	if c == null:
		return
	var go := str(d.get("go", ""))
	cup = c
	guest = true
	if not go in ["cup_hall", "cup_bracket"]:
		if game.mode != game.Mode.MENU:
			return   # (somebody came or went while a match is on)
		go = "cup_bracket" if c.begun() else "cup_hall"
	_say(go)
	if game.mode != game.Mode.MENU or not game.menus.screen.begins_with("cup_"):
		if game.menus.screen != "people" or game.mode != game.Mode.MENU:
			game.enter_menu(go)
	elif game.menus.screen != go:
		game.menus.show_screen(go)
	else:
		game.menus.cup_view.refresh()
	if not _claimed and not c.begun():
		_claimed = true
		if mine().is_empty():
			var devs := [game.menus.last_dev if game.controls.has(game.menus.last_dev) else "kb1"]
			if game.fake_humans > 0:
				devs = range(game.fake_humans).map(func(k: int) -> String: return "fake%d" % k)
			for dev in devs:
				var at := c.free_seat()
				if at.x >= 0:
					_ask(dev, {"seat": at.x * Cup.MAX_SIDE + at.y})


## Net (the host): a PC left. bye: it said so; removed: the host sent it away.
func peer_left(pre: String, bye: bool, removed: bool) -> void:
	if cup == null or guest:
		return
	var n := 0
	for t in Cup.MAX_TEAMS:
		for k in Cup.MAX_SIDE:
			var p: Dictionary = cup.seats[t][k]
			if not String(p.get("dev", "")).begins_with(pre):
				continue
			n += 1
			if not cup.begun() and (bye or removed):
				cup.seats[t][k] = {}   # (their seat is free again)
				continue
			p.here = false
			if removed:
				p.who = ""
	if n > 0:
		tell()


## Net (the host): a PC is in. If it was here before, its people have their seats again, each on the device it had or another of that PC's.
func back(peer: int, who: String, devs: Array) -> void:
	if cup == null or guest or who == "":
		return
	var had := {}
	for t in Cup.MAX_TEAMS:
		for k in Cup.MAX_SIDE:
			var p: Dictionary = cup.seats[t][k]
			if not p.is_empty() and not p.here and String(p.who) == who:
				had[String(p.dev).get_slice(":", 1)] = p
	if had.is_empty():
		return
	var now := Net.match_devices(had.keys(), devs)
	for old in had:
		var p: Dictionary = had[old]
		p.dev = "net%d:%s" % [peer, now[old]]
		p.here = true
		game.net.keep_picks(p.dev, p.hand, p.skins)
		if on:
			for id in _seat_of:
				if is_same(cup.seats[_seat_of[id][0]][_seat_of[id][1]], p):
					game.net.seat_again(id, peer, p.dev)
	tell()


func _say(go: String) -> void:
	var who := []
	for t in cup.teams:
		who.append(",".join(PackedStringArray(range(Cup.MAX_SIDE).map(func(k: int) -> String:
			var p: Dictionary = cup.seats[t][k]
			if p.is_empty():
				return "-" if k >= cup.side or cup.bot_at(t, k) == "" else "bot/" + cup.bot_at(t, k)
			return "%s/%s%s" % [String(p.name).replace(" ", "_"), p.role, "" if p.here else "/away"]))))
	var res := []
	for r in cup.results:
		for g in r:
			res.append("-" if g.is_empty() else "%d>%d:%s" % [g.w, g.a if g.w == g.b else g.b, Cup.score_text(g).replace(" ", "")])
	game.net.say("cup: go %s, teams %s, order %s, results %s" % [go if go != "" else "-", "|".join(PackedStringArray(who)),
			str(cup.order).replace(" ", ""), " ".join(PackedStringArray(res)) if not res.is_empty() else "none"])


# --- tools ---

## --host --cup=<teams>,<a side>[,<bots' level>]: opened with the --humans stand-ins; begins once --start-when people have seats and every team somebody,
## plays every match and ends.
func test_begin(p_port: int, a: String) -> void:
	_test = true
	open("")
	cup.resize(int(a.get_slice(",", 0)), int(a.get_slice(",", 1)))
	cup.set_bots(int(a.get_slice(",", 2)) if a.get_slice_count(",") > 2 else 0)
	for k in game.fake_humans:
		var at := cup.free_seat()
		_do("fake%d" % k, {"seat": at.x * Cup.MAX_SIDE + at.y})
	if game.net.host(p_port) != "":
		print("net: can't host")
	tell()


func test_tick(dt: float, start_when: int) -> void:
	if not _test or cup == null:
		return
	_test_t += dt
	if game.mode == game.Mode.MATCH:
		_test_t = 0.0
	elif _test_t < 1.5:
		return
	elif game.at_score():
		_test_t = 0.0
		next()
	elif not cup.begun():
		if cup.people() >= maxi(start_when, 1) and cup.why_not() == "":
			_test_t = 0.0
			begin()
	elif not cup.over():
		_test_t = 0.0
		play()
	else:
		_test = false
		game.quit_soon(3.0)
