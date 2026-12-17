extends RefCounted
## What made each shot and each goal (#130, the owner: "right now most of the goals are either scored off of rebounds,
## or slap shots on a breakaway. we want to reward players for putting goalies in a position with little time to
## react."). selfplay feeds it every tick (`tick`, after Match.step) and prints `report()`: the GOAL KINDS table.
##
## Each shot gets one kind, the first that fits:
## - rebound: within REBOUND_T s of a save by the goalie it's shot at, or of a post, with no whistle between;
## - pass: a one-timer, or a shot within QUICK_T s of taking a teammate's pass;
## - deke: within DEKE_T s of the shooter's own deke starting;
## - breakaway: no defending skater between the shooter and the net (within LANE m of the line to its middle);
## - point: from POINT_D m out or more;
## - other.
## For each it also notes the time the goalie had: from the last change of the puck's owner (a release, a pick-up, a
## save) or of its direction (TURN or more since the last change: a pass across, a deke, a carrier cutting across) to
## the shot; and whether the goalie was set as it left: sliding across the puck's line (from the middle of its net)
## slower than SET_SPEED, and facing within SET_FACE of the puck from the middle of its net (the way it faces to square
## up). Stepping out or back along that line (cutting the angle) still counts as set.
##
## "breakaway" above only says nobody stood in the way: an open look after ten seconds of passing is one too. So each shot
## and goal also gets the play it came from (#346, `rush_report()`: the RUSH OR ZONE table), by how and how long ago the
## shooting team got the puck into the end it attacks, with no loss since. A loss is the other team having the puck (a
## skater or the goalie holding or playing it); a save, a block or a poke that the attackers pick up again is none.
## - rush: they brought it over the blue line (carried, passed or sent in) less than RUSH_T s before;
## - forecheck: they won it inside that end less than RUSH_T s before;
## - faceoff: they won a draw in that end less than RUSH_T s before;
## - zone: RUSH_T s or more after any of those: settled in their end;
## - outside: shot from before the blue line; other: a goal off the other team's own play.
## A rebound shot (REBOUND_T) counts to the play of the shot it came off. The puck must come DIP m back out over the line
## to have left, so a carrier walking the line doesn't start a new rush.
## RUSH_T: public hockey analytics call a shot within about 4-5 s of the puck coming from the neutral or own zone a rush
## shot; our end is as deep as the NHL's (19.7 m from the blue line to the goal line against 19.5). At 5 s the puck has had
## time to go in deep once and come back. The report also gives the shares at other limits.

const REBOUND_T := 2.0
const QUICK_T := 1.0
const DEKE_T := 1.0
const POINT_D := 12.0
const LANE := 2.0
const TURN := 0.52             # rad (30 degrees)
const SET_SPEED := 1.0         # m/s across the puck's line
const SET_FACE := 0.26         # rad (15 degrees)
const OWN_SET := 0.3            # Goalie.SET_TIME (spelt out so the tool also runs on code from before #130)
const KINDS := ["rebound", "pass", "deke", "breakaway", "point", "other"]

var t := 0.0
var change_t := 0.0            # the last change of the puck's owner or direction
var _holder := -2
var _head := Vector3.ZERO      # the puck's heading at the last change
var _rebound_t := -INF         # the last save or post, and the net it was at (-1 a post: any net)
var _rebound_net := -1
var _pass := {}                # the last pass: {"who", "team", "t"}
var _got := {}                 # skater id -> [t, from a teammate's pass]
var _deke := {}                # skater id -> t its deke started
var shots: Array = []          # {"kind", "react", "set", "speed", "dist", "open", "goal", "one_timer"}
var no_shot_goals := 0
var _shot_t := {}              # skater id -> when he last shot (#342: his own rebound)
var _saved := -1               # whose shot the last save stopped
var _saved_kind := ""          # ... and what kind of shot that was
var _was := Vector3.ZERO       # the puck's velocity a tick ago, and each skater's facing: what a one-timer met (#343)
var _faced := {}
# --- Rush or zone (#346) ---
const RUSH_T := 5.0
const DIP := 1.0               # m
const PLAYS := ["rush", "zone", "forecheck", "faceoff", "outside", "other"]
const ENDS := ["goal", "shot", "lost", "out", "stopped"]
var game := 0                  # selfplay's game number, kept with each shot and stay
var stays: Array = []          # each time a team had the puck in the end it attacks: {"game", "team", "how", "secs", "end", "shots", "passes", "again"}
var bare_goals: Array = []     # goals no shot was credited with: {"game", "play", ...}
var _team := -1                # whose puck it is (the last team to have it; -1: nobody since the whistle)
var _draw := false             # nobody has had it since a draw was left open
var _passes := 0               # passes received in this possession ...
var _in := false               # the puck is in the end _team attacks, since _in_t, got there _how ("rush", "forecheck", "faceoff")
var _in_t := 0.0
var _how := ""
var _in_passes := 0            # ... and since _in_t
var _in_shots := 0
var _shot_open := false        # their last touch was a shot, at _shot_at
var _shot_at := 0.0
var _end_t := [INF, INF]       # since when the puck has been in the end each team attacks (INF: it isn't), whoever has it
var _lost_stay := [-1, -1]     # each team's last stay if it was lost and the puck hasn't left since


## Call once per tick after Match.step (its events are this tick's).
func tick(m: Match) -> void:
	t += Match.DT
	if m.phase != Match.Phase.PLAY:
		_rebound_t = -INF
		_pass = {}
	for s in m.skaters:
		if s.state == Skater.State.DEKE and s.state_t <= Match.DT * 1.01:
			_deke[s.id] = t
	var last_goal_shot := false
	for e in m.events:
		_play_event(m, e)
		match String(e["kind"]):
			"save":
				_rebound_t = t
				_rebound_net = m.skaters[int(e["who"])].team
				_saved = -1
				if not shots.is_empty() and m.skaters[int(shots[-1]["who"])].team != _rebound_net:
					_saved = int(shots[-1]["who"])
					_saved_kind = String(shots[-1]["kind"])
			"post":
				_rebound_t = t
				_rebound_net = -1
			"pass":
				_pass = {"who": int(e["who"]), "team": m.skaters[int(e["who"])].team, "t": t}
			"receive":
				var r: Skater = m.skaters[int(e["who"])]
				var fp := not _pass.is_empty() and int(_pass["team"]) == r.team and int(_pass["who"]) != r.id
				_got[r.id] = [t, fp]
				_pass = {}
			"shot":
				_shot(m, e)
			"shot_end":
				if String(e["result"]) == "goal" and not shots.is_empty():
					shots[-1]["goal"] = true
					last_goal_shot = true
			"goal":
				if not last_goal_shot:
					no_shot_goals += 1
					_bare_goal(m, int(e["team"]))
	_play_tick(m)
	_was = m.puck.vel
	for s in m.skaters:
		_faced[s.id] = s.forward()
	# The puck's owner or its heading changed: the goalie has something new to read.
	var pk := m.puck
	var v := Vector3(pk.vel.x, 0.0, pk.vel.z)
	if pk.holder != _holder:
		_holder = pk.holder
		change_t = t
		_head = v.normalized() if v.length() > 1.0 else Vector3.ZERO
	elif v.length() > 1.0:
		var h := v.normalized()
		if _head == Vector3.ZERO:
			_head = h
		elif _head.angle_to(h) >= TURN:
			_head = h
			change_t = t


func _shot(m: Match, e: Dictionary) -> void:
	var s: Skater = m.skaters[int(e["who"])]
	var goal := Rink.target_goal(s.team)
	var g := m.goalie(1 - s.team)
	var at := Vector3(s.pos.x, 0.0, s.pos.z)
	var dist := at.distance_to(goal)
	# Anyone of theirs in the way?
	var open := true
	var line := goal - at
	for o in m.team_skaters(1 - s.team):
		if o.out_of_play():
			continue
		var op := Vector3(o.pos.x, 0.0, o.pos.z) - at
		var k := op.dot(line) / maxf(line.length_squared(), 0.01)
		if k > 0.05 and k < 1.0 and (op - line * k).length() < LANE:
			open = false
	var got: Array = _got.get(s.id, [-INF, false])
	var kind := "other"
	if t - _rebound_t <= REBOUND_T and (_rebound_net == -1 or _rebound_net == 1 - s.team):
		kind = "rebound"
	elif e.get("one_timer", false) or (bool(got[1]) and t - float(got[0]) <= QUICK_T):
		kind = "pass"
	elif t - float(_deke.get(s.id, -INF)) <= DEKE_T:
		kind = "deke"
	elif open:
		kind = "breakaway"
	elif dist >= POINT_D:
		kind = "point"
	# The goalie as the puck left: sliding? squared to the puck?
	var gg := Rink.own_goal(g.team)
	var look := Vector3(m.puck.pos.x - gg.x, 0.0, m.puck.pos.z - gg.z)
	var face := g.forward().angle_to(look.normalized()) if look.length() > 0.2 else 0.0
	var gv := Vector3(g.vel.x, 0.0, g.vel.z)
	var across := (gv - look.normalized() * gv.dot(look.normalized())).length() if look.length() > 0.2 else gv.length()
	var gset := across < SET_SPEED and face < SET_FACE
	var own := float(g.get("set_t")) >= OWN_SET if g.get("set_t") != null else false   # the goalie's own quick read (#130)
	var rush := _play_of(m, s, kind == "rebound")
	shots.append({"kind": kind, "react": t - change_t, "set": gset, "own": own, "speed": m.puck.shot_speed, "dist": dist,
		"open": open, "goal": false, "one_timer": e.get("one_timer", false), "type": ("perfect_" if e.get("perfect", false) else "") + String(e.get("type", "")),
		"warn": float(e.get("warn", 0.0)), "hidden": bool(e.get("hidden", false)),
		"who": s.id, "role": s.role, "since": t - _rebound_t, "own_reb": kind == "rebound" and _saved == s.id,
		"first": _saved_kind, "turn": _turn_to(s, goal - s.pos), "puck_turn": _turn_to(s, -_was)})
	shots[-1].merge(rush)


## Degrees between the way `s` faced the tick before and `way`.
func _turn_to(s: Skater, way: Vector3) -> float:
	var f: Vector3 = _faced.get(s.id, s.forward())
	var d := Vector3(way.x, 0.0, way.z)
	return rad_to_deg(f.angle_to(d.normalized())) if d.length() > 0.1 else 0.0


## #342, #343: how many goals are rebounds, the shooter's own apart, how soon after the save; and one-timers: how far the
## shooter had to turn from where he faced to the net, and to where the puck came from.
func put_backs() -> String:
	var goals := 0
	var n := {}
	var reb_t: Array = []
	var own_t: Array = []
	var turn: Array = []
	var pturn: Array = []
	var roles := {}
	for sh in shots:
		var g := 1 if sh["goal"] else 0
		goals += g
		var ks := []
		if sh["kind"] == "rebound":
			ks.append("rebound")
			reb_t.append(sh["since"])
			if sh["own_reb"]:
				ks.append("own")
				own_t.append(sh["since"])
				if sh["first"] == "breakaway":
					ks.append("own_rush")
		if sh["one_timer"]:
			ks.append("ot_reb" if sh["kind"] == "rebound" else "ot_pass")
			turn.append(sh["turn"])
			pturn.append(sh["puck_turn"])
			var ro: Array = roles.get_or_add(sh["role"], [0, 0])
			ro[0] += 1
			ro[1] += g
			if sh["turn"] > 80.0:
				ks.append("ot_back")
			if sh["puck_turn"] > 100.0:
				ks.append("ot_blind")
		for k in ks:
			var a: Array = n.get_or_add(k, [0, 0])
			a[0] += 1
			a[1] += g
	var out := PackedStringArray()
	for k in [["rebound", "rebounds"], ["own", "... the shooter's own"], ["own_rush", "... of those off his breakaway"], ["ot_reb", "one-timed rebounds"],
			["ot_pass", "one-timed passes"], ["ot_back", "one-timers facing over 80 degrees off the net"], ["ot_blind", "one-timers on a puck he wasn't looking at"]]:
		var a: Array = n.get(k[0], [0, 0])
		out.append("%s %d of goals %.1f%% (%d shots, %.0f%% in)" % [k[1], a[1], 100.0 * a[1] / maxf(goals, 1), a[0], 100.0 * a[1] / maxf(a[0], 1)])
	var by := PackedStringArray()
	for ro in roles:
		by.append("%s %d/%d" % [ro, roles[ro][1], roles[ro][0]])
	return "PUT-BACKS (#342, #343): " + "; ".join(out) + "\n  after the save, median s: rebounds %.2f, his own %.2f; a one-timer's turn to the net median %.0f deg, to the puck %.0f deg; one-timers in / shot by class: %s" % [
		_median(reb_t), _median(own_t), _median(turn), _median(pturn), ", ".join(by)]


# --- Rush or zone (#346) ---------------------------------------------------------------------------------------------

## Team `tm` has the puck now. If it was the other's (or nobody's since the whistle) a new possession starts, and a new
## stay if it's already in the end they attack.
func _has_it(m: Match, tm: int, drawn := false) -> void:
	if tm == _team:
		return
	_leave("lost")
	var drew := drawn or (_draw and _team < 0)
	_team = tm
	_draw = false
	_passes = 0
	_shot_open = false
	if m.puck.pos.z * Rink.attack_sign(tm) > Rink.BLUE_Z:
		_arrive("faceoff" if drew else "forecheck")


func _arrive(how: String) -> void:
	_in = true
	_in_t = t
	_how = how
	_in_passes = 0
	_in_shots = 0
	if int(_lost_stay[_team]) >= 0:
		stays[int(_lost_stay[_team])]["again"] = true
		_lost_stay[_team] = -1


## Their stay in that end is over. A shot they never got back ended it, when it left the stick, whatever came after.
func _leave(end: String) -> void:
	if not _in:
		return
	_in = false
	if _shot_open and end != "goal":
		end = "shot"
	stays.append({"game": game, "team": _team, "how": _how, "secs": maxf((_shot_at if _shot_open else t) - _in_t, 0.0), "end": end,
		"shots": _in_shots, "passes": _in_passes, "again": false})
	if end == "lost":
		_lost_stay[_team] = stays.size() - 1


func _play_event(m: Match, e: Dictionary) -> void:
	match String(e["kind"]):
		"draw":
			_leave("stopped")
			_team = -1
			_draw = true
			_lost_stay = [-1, -1]
			if int(e["who"]) >= 0:
				_has_it(m, int(e["team"]), true)
		"receive":
			var s: Skater = m.skaters[int(e["who"])]
			_has_it(m, s.team)
			_shot_open = false
			# (tick's own match, after this, forgets _pass)
			if not _pass.is_empty() and int(_pass["team"]) == s.team and int(_pass["who"]) != s.id:
				_passes += 1
				_in_passes += 1
		"pass", "shot", "goalie_play":
			_has_it(m, m.skaters[int(e["who"])].team)
			_shot_open = String(e["kind"]) == "shot"
			_shot_at = t


## After the tick's events: who holds it, the blue line, and the whistle.
func _play_tick(m: Match) -> void:
	if m.phase != Match.Phase.PLAY:
		var scored := false
		for e in m.events:
			scored = scored or (String(e["kind"]) == "goal" and int(e["team"]) == _team)
		_leave("goal" if scored else "stopped")
		_team = -1
		_draw = false
		_end_t = [INF, INF]
		return
	if m.puck.holder >= 0:
		_has_it(m, m.skaters[m.puck.holder].team)
		_shot_open = false
	for tm in 2:
		var z := m.puck.pos.z * Rink.attack_sign(tm)
		if z > Rink.BLUE_Z:
			_end_t[tm] = minf(float(_end_t[tm]), t)
			if tm == _team and not _in:
				_arrive("rush")
		elif z < Rink.BLUE_Z - DIP:
			_end_t[tm] = INF
			_lost_stay[tm] = -1
			if tm == _team and _in:
				_leave("out" if m.puck.last_team == tm else "lost")


## The play `s`'s shot comes from; `second`: it's a rebound, so the play of the shot before it, if that was his team's.
func _play_of(m: Match, s: Skater, second: bool) -> Dictionary:
	var since := t - _in_t
	var play := "outside"
	if _in:
		_in_shots += 1
		play = _how if since < RUSH_T else "zone"
	var goal := Rink.target_goal(s.team)
	var clear := true
	for o in m.team_skaters(1 - s.team):
		if not o.out_of_play() and o.pos.distance_to(goal) < s.pos.distance_to(goal):
			clear = false
	var out := {"game": game, "team": s.team, "t": t, "play": play, "clear": clear, "how": _how if _in else "", "in_t": since if _in else -1.0,
		"passes": _passes, "in_passes": _in_passes if _in else 0, "second": false,
		"puck_in": maxf(t - float(_end_t[s.team]), 0.0)}
	if second:
		for i in range(shots.size() - 1, -1, -1):
			var f: Dictionary = shots[i]
			if int(f["game"]) != game or t - float(f["t"]) > REBOUND_T * 2.0:
				break
			if int(f["team"]) == s.team:
				for k in ["play", "how", "in_t", "passes", "in_passes", "puck_in"]:
					out[k] = f[k]
				out["second"] = true
				break
	return out


## A goal no shot was credited with (off a body, a pass that went in, an own goal): the play of the scorers' shot within
## REBOUND_T before it, else the one they're in.
func _bare_goal(m: Match, tm: int) -> void:
	var g := {"game": game, "team": tm, "play": "other"}
	if not shots.is_empty() and int(shots[-1]["game"]) == game and int(shots[-1]["team"]) == tm and t - float(shots[-1]["t"]) <= REBOUND_T:
		g["play"] = shots[-1]["play"]
	elif _team == tm:
		g["play"] = "outside" if not _in else (_how if t - _in_t < RUSH_T else "zone")
	bare_goals.append(g)


## The RUSH OR ZONE table (#346) and the settled possessions.
func rush_report(games: int) -> String:
	var gm := float(maxi(games, 1))
	var goals := bare_goals.size()
	for sh in shots:
		goals += 1 if sh["goal"] else 0
	var out := PackedStringArray()
	out.append("RUSH OR ZONE (#346; %d goals, %d of them with no shot credited; rush under %.0f s after the blue line): play | goals (a game, share) | shots (a game, scored) | second chances, goals / shots | passes before it, mean, goals / shots (in that end) | none at all, shots | nobody in the way, goals / shots (scored) | no defender nearer the net than him, goals / shots | puck in that end %.0f s already, whoever had it (so not pressure), shots" % [
		goals, bare_goals.size(), RUSH_T, RUSH_T])
	for p in PLAYS:
		var n := {"g": 0, "s": 0, "g2": 0, "s2": 0, "pg": 0, "ps": 0, "zg": 0, "zs": 0, "p0": 0, "og": 0, "os": 0, "cg": 0, "cs": 0, "long": 0}
		var bare := 0
		for b in bare_goals:
			bare += 1 if b["play"] == p else 0
		for sh in shots:
			if sh["play"] != p:
				continue
			n["s"] += 1
			n["s2"] += 1 if sh["second"] else 0
			n["ps"] += int(sh["passes"])
			n["zs"] += int(sh["in_passes"])
			n["p0"] += 1 if int(sh["passes"]) == 0 else 0
			n["os"] += 1 if sh["open"] else 0
			n["cs"] += 1 if sh["clear"] else 0
			n["long"] += 1 if float(sh["puck_in"]) >= RUSH_T else 0
			if sh["goal"]:
				n["g"] += 1
				n["g2"] += 1 if sh["second"] else 0
				n["pg"] += int(sh["passes"])
				n["zg"] += int(sh["in_passes"])
				n["og"] += 1 if sh["open"] else 0
				n["cg"] += 1 if sh["clear"] else 0
		if n["s"] + bare == 0:
			continue
		var g1 := maxf(n["g"], 1.0)
		var s1 := maxf(n["s"], 1.0)
		out.append("  %-9s | %3d (%.2f, %4.1f%%) | %4d (%.1f, %4.1f%%) | %d / %d | %.1f / %.1f (%.1f / %.1f) | %3.0f%% | %d / %d (%.0f%%) | %d / %d | %3.0f%%" % [p,
			n["g"] + bare, (n["g"] + bare) / gm, 100.0 * (n["g"] + bare) / maxf(goals, 1), n["s"], n["s"] / gm, 100.0 * n["g"] / s1,
			n["g2"], n["s2"], n["pg"] / g1, n["ps"] / s1, n["zg"] / g1, n["zs"] / s1, 100.0 * n["p0"] / s1,
			n["og"], n["os"], 100.0 * n["og"] / maxf(n["os"], 1.0), n["cg"], n["cs"], 100.0 * n["long"] / s1])
	# Each kind of the table above, by play: how many of the "breakaways" are rushes
	for k in KINDS:
		var by := PackedStringArray()
		for p in PLAYS:
			var a := [0, 0]
			for sh in shots:
				if sh["kind"] == k and sh["play"] == p:
					a[0] += 1 if sh["goal"] else 0
					a[1] += 1
			if a[1] > 0:
				by.append("%s %d/%d" % [p, a[0], a[1]])
		out.append("  %s, goals / shots by play: %s" % [k, ", ".join(by)])
	# How much the limit matters: the goals (with a shot) from that end under x s after it came in, whatever way
	var lim := PackedStringArray()
	for x in [3.0, 4.0, 5.0, 6.0, 8.0]:
		var r := 0
		var z := 0
		for sh in shots:
			if sh["goal"] and float(sh["in_t"]) >= 0.0:
				r += 1 if sh["how"] == "rush" and float(sh["in_t"]) < x else 0
				z += 1 if float(sh["in_t"]) >= x else 0
		lim.append("%.0f s: %d / %d" % [x, r, z])
	out.append("  rush / zone goals with another limit: " + ", ".join(lim))
	out.append(_stay_line("in their end", stays, gm))
	for how in ["rush", "forecheck", "faceoff"]:
		out.append(_stay_line("... from a " + how, stays.filter(func(st: Dictionary) -> bool: return st["how"] == how), gm))
	var long := stays.filter(func(st: Dictionary) -> bool: return float(st["secs"]) >= RUSH_T)
	out.append(_stay_line("SETTLED (%.0f s or more)" % RUSH_T, long, gm))
	# Is it the time there, or what they do with it: goals and shots for each minute with the puck in there, before and after RUSH_T
	var had := [0.0, 0.0]
	for st in stays:
		had[0] += minf(float(st["secs"]), RUSH_T) / 60.0
		had[1] += maxf(float(st["secs"]) - RUSH_T, 0.0) / 60.0
	var did := [[0, 0], [0, 0]]
	for sh in shots:
		if sh["play"] in ["rush", "forecheck", "faceoff", "zone"]:
			var x: Array = did[int(sh["play"] == "zone")]
			x[0] += 1 if sh["goal"] else 0
			x[1] += 1
	for k in 2:
		out.append("  %s %.0f s in there: %.1f min with the puck (%.0f%%), %.1f goals and %.1f shots a minute" % [["under", "after"][k], RUSH_T, had[k],
				100.0 * had[k] / maxf(had[0] + had[1], 0.01), did[k][0] / maxf(had[k], 0.01), did[k][1] / maxf(had[k], 0.01)])
	var late := 0
	for sh in shots:
		late += 1 if sh["play"] == "zone" and not sh["second"] else 0
	out.append("  settled: %.2f first shots for each settled possession; %d of %d had no shot at all, before or after the %.0f s" % [
		late / maxf(long.size(), 1.0), long.filter(func(st: Dictionary) -> bool: return int(st["shots"]) == 0).size(), long.size(), RUSH_T])
	return "\n".join(out)


static func _stay_line(title: String, xs: Array, gm: float) -> String:
	var secs: Array = []
	var by := {}
	var passes := 0
	var again := 0
	for st in xs:
		secs.append(st["secs"])
		by[st["end"]] = int(by.get(st["end"], 0)) + 1
		passes += int(st["passes"])
		again += 1 if st["again"] and st["end"] == "lost" else 0
	var n := maxf(xs.size(), 1.0)
	var ends := PackedStringArray()
	for e in ENDS:
		ends.append("%s %.0f%%" % [e, 100.0 * int(by.get(e, 0)) / n])
	return "  possessions %s: %.1f a game, median %.1f s, %.1f passes each; ended: %s; of the lost, won back before the puck left %.0f%%" % [
		title, xs.size() / gm, _median(secs), passes / n, ", ".join(ends), 100.0 * again / maxf(int(by.get("lost", 0)), 1.0)]


## The GOAL KINDS table: per kind, goals and their share, shots and the share scored, the goalie's time (median, on
## goals and on all shots), how often it was set, and the shots' mean speed.
func report(games: int) -> String:
	var out := PackedStringArray()
	var goals := 0
	for sh in shots:
		goals += 1 if sh["goal"] else 0
	out.append("GOAL KINDS (#130; %d games, %d goals from shots, %d with no shot): kind | goals (share) | shots (scored) | goalie time median s, goals / all | goalie set %%, goals / all | its quick read %%, all | shot m/s" % [
		games, goals, no_shot_goals])
	for k in KINDS:
		var g_n := 0
		var s_n := 0
		var g_t: Array = []
		var s_t: Array = []
		var g_set := 0
		var s_set := 0
		var sp := 0.0
		var own := 0
		for sh in shots:
			if sh["kind"] != k:
				continue
			s_n += 1
			s_t.append(sh["react"])
			s_set += 1 if sh["set"] else 0
			sp += float(sh["speed"])
			own += 1 if sh["own"] else 0
			if sh["goal"]:
				g_n += 1
				g_t.append(sh["react"])
				g_set += 1 if sh["set"] else 0
		out.append("  %-9s | %3d (%4.1f%%) | %4d (%4.1f%%) | %4.2f / %4.2f | %3.0f%% / %3.0f%% | %3.0f%% | %4.1f" % [k, g_n,
			100.0 * g_n / maxf(goals, 1), s_n, 100.0 * g_n / maxf(s_n, 1), _median(g_t), _median(s_t),
			100.0 * g_set / maxf(g_n, 1), 100.0 * s_set / maxf(s_n, 1), 100.0 * own / maxf(s_n, 1), sp / maxf(s_n, 1)])
	var quick := 0
	var g_all: Array = []
	var s_all: Array = []
	var open_g := 0
	for sh in shots:
		s_all.append(sh["react"])
		if sh["goal"]:
			g_all.append(sh["react"])
			quick += 1 if sh["kind"] in ["pass", "deke"] else 0
			open_g += 1 if sh["open"] else 0
	out.append("  quick plays (pass, deke) %.1f%% of goals; goals with nobody in the way (any kind) %d; goalie time median %.2f s on goals, %.2f on all shots" % [
		100.0 * quick / maxf(goals, 1), open_g, _median(g_all), _median(s_all)])
	# #217: the three shots (Match.SNAP / WRIST / SLAP; one_timer; "" a tip or anything else)
	out.append("SHOT TYPES (#217): type | goals (share) | shots (scored) | the goalie's warning mean s | screened | shot m/s | of them by kind")
	for ty in ["snap", "wrist", "slap", "perfect_wrist", "perfect_slap", "wrap", "one_timer", ""]:
		var g_n := 0
		var s_n := 0
		var warn := 0.0
		var hid := 0
		var sp := 0.0
		var by := {}
		for sh in shots:
			if String(sh.get("type", "")) != ty:
				continue
			s_n += 1
			warn += float(sh.get("warn", 0.0))
			hid += 1 if sh.get("hidden", false) else 0
			sp += float(sh["speed"])
			by[sh["kind"]] = int(by.get(sh["kind"], 0)) + 1
			g_n += 1 if sh["goal"] else 0
		if s_n == 0:
			continue
		var parts := PackedStringArray()
		for k in KINDS:
			if by.has(k):
				parts.append("%s %d" % [k, by[k]])
		out.append("  %-9s | %3d (%4.1f%%) | %4d (%4.1f%%) | %4.2f | %3d | %4.1f | %s" % [ty if ty != "" else "other", g_n,
			100.0 * g_n / maxf(goals, 1), s_n, 100.0 * g_n / maxf(s_n, 1), warn / s_n, hid, sp / s_n, ", ".join(parts)])
	return "\n".join(out)


static func _median(xs: Array) -> float:
	if xs.is_empty():
		return 0.0
	var s := xs.duplicate()
	s.sort()
	return float(s[s.size() / 2])
