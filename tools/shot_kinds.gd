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
	shots.append({"kind": kind, "react": t - change_t, "set": gset, "own": own, "speed": m.puck.shot_speed, "dist": dist,
		"open": open, "goal": false, "one_timer": e.get("one_timer", false), "type": String(e.get("type", "")),
		"warn": float(e.get("warn", 0.0)), "hidden": bool(e.get("hidden", false)),
		"who": s.id, "role": s.role, "since": t - _rebound_t, "own_reb": kind == "rebound" and _saved == s.id,
		"first": _saved_kind, "turn": _turn_to(s, goal - s.pos), "puck_turn": _turn_to(s, -_was)})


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
	for ty in ["snap", "wrist", "slap", "wrap", "one_timer", ""]:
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
