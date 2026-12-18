extends SceneTree
## The tip-in simulator (ticket 267, the owner: "Can you make some shooting tests for tip ins and check the monk?").
## shot_sim.gd is a lone shooter; the balance suite's tips drill is one tipper 4.5 m out, squared up and aiming at the
## net. This one puts a tipper at SPOTS in front of the net, turned each of FACES, while a teammate (the neutral Sniper)
## shoots from one of FROM with one of SHOTS, against the match's own goalie:
##   at=blade   the shot goes past the tipper's blade, up to PAST m either side of it (meant for him)
##   at=net     the shot goes where a bot would shoot (the net's open side), whoever stands there
## and plays the very same shots with each of TIPPERS there: the Monk and a plain Ranger who press nothing, the same two
## holding LT (a one-timer, what any class can do), and nobody. A tipper's crosshair is a person's: straight ahead of
## him, so it is on the net only when he faces it: "middle" at the middle of the net, "corner" at its open side. "side"
## and "away" (his back to the net, toward the shooter) are somebody not aiming at all.
##
## godot --headless --path . --script res://tools/tip_sim.gd -- [--reps=150] [--seed=1] [--tippers=monk,nobody]
##   [--at=blade|net] [--md=PATH] (the tables as markdown) [--trace]
## Each rep draws its shooter's spot, shot and errors; every tipper, spot and facing plays the same draws, so two
## versions of the game compare like for like with the same --seed. A report, no pass mark: docs/shots/tip_sim.md.
##
## tipped  his touch sent the teammate's shot on (a "tip", or the LT one-timer)   on net  of those, the share on target
## goal  it went in, rebounds that trickle in within 0.75 s of the save too       taken  it ended on his own stick

const TIPPERS := ["monk", "monk_lt", "ranger", "ranger_lt", "nobody"]
const SAY := {"monk": "Monk", "monk_lt": "Monk, LT held", "ranger": "Ranger", "ranger_lt": "Ranger, LT held", "nobody": "nobody"}
const SPOTS := {"doorstep 2.2 m": [0.0, 2.2], "beside the post": [2.6, 1.6], "slot 4.5 m": [0.0, 4.5],
	"slot's edge": [3.5, 5.0], "high slot 8 m": [0.0, 8.0], "far 12.5 m": [0.0, 12.5]}   # x, metres out
const FACES := ["middle", "corner", "side", "away"]
const FROM := {"point left": [-8.5, 17.0], "point middle": [1.5, 17.5], "point right": [8.5, 17.0],
	"left circle": [-7.5, 9.0], "right circle": [7.5, 9.0], "sharp angle": [9.0, 4.0]}
const SHOTS := {"snap": [Match.SNAP, 1.0], "wrist": [Match.WRIST, 0.7], "slap": [Match.SLAP, 1.0]}
const AT := ["blade", "net"]
const PAST := 0.9
const NUDGE := 0.3             # m: where he stands, either way


class Drill extends "res://tools/balance/kit.gd":
	var trace := false

	## One shot. `t` the tipper; {tipped, on_net, goal, taken}.
	func play(t: String, spot: Array, face: String, at: String, from: Array, shot: Array) -> Dictionary:
		var there := t != "nobody"
		var c := t.get_slice("_", 0) if there else "sniper"
		var m := _mk([c, "sniper", "sniper"], ["sniper", "sniper", "sniper"], [2, 3, 4, 5] if there else [0, 2, 3, 4, 5])
		var goal := Rink.target_goal(0)
		var s := m.skaters[0]
		var p := m.skaters[1]
		var stand := Vector3(float(spot[0]) + rr.randf_range(-NUDGE, NUDGE), 0.0,
				goal.z - float(spot[1]) + rr.randf_range(-NUDGE, NUDGE))
		var off := rr.randf_range(-PAST, PAST)
		s.pos = stand
		p.pos = Vector3(float(from[0]), 0.0, goal.z - float(from[1]))
		_face(p, goal)
		if face == "middle" or face == "corner":
			_face(s, goal)
		elif face == "away":
			_face(s, p.pos)
		else:
			_face(s, goal)
			s.facing += PI * 0.5 * (1.0 if rr.randf() < 0.5 else -1.0)
		var blade := _flat(s.blade())         # (the same for every tipper's shot: the Ranger and the Monk reach alike)
		m.give_puck(p)
		var r := {"tipped": false, "on_net": false, "goal": false, "taken": false}
		var gone := -1
		var saved_at := -1
		for i in 320:
			var its := _none(m)
			if there:
				_hold(m, s, its[0], t.ends_with("_lt"), goal, face == "corner")
			if p.has_puck and i >= 40 and gone < 0:
				its[1].shoot = true
				its[1].shot_type = shot[0]
				its[1].power = float(shot[1])
				var way := _flat(blade - p.pos).normalized()
				its[1].target = blade + Vector3(-way.z, 0.0, way.x) * off if at == "blade" else Bot._shot_spot(m, p)
			_step(m, its)
			for e in m.events:
				match str(e["kind"]):
					"shot":
						if int(e["who"]) == 0 and saved_at < 0:
							r["tipped"] = true
							r["on_net"] = bool(e["on_target"])
						if gone < 0:
							gone = i
					"goal":
						r["goal"] = int(e["team"]) == 0
					"save", "cover":
						if saved_at < 0:
							saved_at = i
			if r["goal"] or m.phase != Match.Phase.PLAY:
				break
			if there and s.has_puck and not t.ends_with("_lt"):
				r["taken"] = saved_at < 0
				break
			if saved_at >= 0 and i - saved_at > AFTER_SAVE:
				break
			if gone >= 0 and (i - gone > 150 or (i - gone > 20 and m.puck.vel.length() < 1.0)):
				break
		return r

	## A person who stands there: the crosshair's ray from over his shoulder, straight ahead of him (LT held: on the
	## net's open side, his aim a bot's).
	func _hold(m: Match, s: Skater, it: Intent, lt: bool, goal: Vector3, corner: bool) -> void:
		if lt:
			if not s.has_puck:
				it.shoot = not Match.let_go_now(s, m.puck)   # (#348: let go in time)
				it.swing = not it.shoot
				it.power = 1.0
				it.target = Bot._shot_spot(m, s)
			return
		it.aim_from = s.pos - s.forward() * 4.0 + Vector3(0.0, 2.6, 0.0)
		var ahead := s.pos + s.forward() * maxf(_flat(goal - s.pos).length(), 3.0) + Vector3(0.0, 0.6, 0.0)
		if corner:
			ahead = Bot._shot_spot(m, s)
		it.aim = (ahead - it.aim_from).normalized()


var flags := {}
var sums := {}                 # "cut|tipper|value" -> [n, tipped, on_net, goal, taken]
var md := PackedStringArray()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		flags[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	var reps := int(flags.get("reps", "150"))
	var who: Array = Array(str(flags["tippers"]).split(",")) if flags.has("tippers") else TIPPERS
	var ats: Array = [str(flags["at"])] if flags.has("at") else AT
	var d := Drill.new()
	var seed0 := int(flags.get("seed", "1"))
	for at in ats:
		for spot in SPOTS:
			for face in FACES:
				for k in reps:
					for t in who:
						d.rr.seed = hash([seed0, at, spot, face, k])
						var from: String = FROM.keys()[k % FROM.size()]
						var shot: String = SHOTS.keys()[(k / FROM.size()) % SHOTS.size()]
						var r := d.play(t, SPOTS[spot], face, at, FROM[from], SHOTS[shot])
						for cut in ["all", "spot/" + spot, "face/" + face, "from/" + from, "shot/" + shot,
								"cell/%s/%s" % [spot, face]]:
							_count("%s|%s|%s" % [at, cut, t], r)
						if flags.has("trace"):
							print(at, " ", spot, " ", face, " ", from, " ", shot, " ", t, " ", r)
	_say("%d shots for each tipper, seed %d." % [reps * SPOTS.size() * FACES.size() * ats.size(), seed0])
	for at in ats:
		_say("")
		_say("## %s" % ("Shots meant for him (past his blade)" if at == "blade" else "Shots at the net"))
		_table(at, "Everything", ["all"], who)
		_table(at, "Where he stands", SPOTS.keys().map(func(x): return "spot/" + x), who)
		_table(at, "Which way he faces", FACES.map(func(x): return "face/" + x), who)
		_table(at, "Where the shot comes from", FROM.keys().map(func(x): return "from/" + x), who)
		_table(at, "The shot", SHOTS.keys().map(func(x): return "shot/" + x), who)
		var cells := []
		for spot in SPOTS:
			for face in FACES:
				cells.append("cell/%s/%s" % [spot, face])
		_table(at, "Spot and facing", cells, who)
	if flags.has("md"):
		var f := FileAccess.open(str(flags["md"]), FileAccess.WRITE)
		f.store_string("\n".join(md) + "\n")
		f.close()
	print("TIP SIM done")
	quit()


func _count(key: String, r: Dictionary) -> void:
	if not sums.has(key):
		sums[key] = [0, 0, 0, 0, 0]
	var a: Array = sums[key]
	a[0] += 1
	a[1] += int(r["tipped"])
	a[2] += int(r["on_net"])
	a[3] += int(r["goal"])
	a[4] += int(r["taken"])


func _say(s: String) -> void:
	print(s)
	md.append(s)


## Goals for every tipper, how often the shot was touched on (and on net) or ended on his stick for those who can.
func _table(at: String, title: String, cuts: Array, who: Array) -> void:
	_say("")
	var head := "| %s | shots |" % title
	var line := "|---|---|"
	for t in who:
		head += " %s: goal |" % SAY.get(t, t)
		line += "---|"
	for t in who:
		if t != "nobody":
			head += " %s: tipped (on net), taken |" % SAY.get(t, t)
			line += "---|"
	_say(head)
	_say(line)
	for cut in cuts:
		if not sums.has("%s|%s|%s" % [at, cut, who[0]]):
			continue                          # (a small --reps never got to this spot or shot)
		var n: int = sums["%s|%s|%s" % [at, cut, who[0]]][0]
		var row := "| %s | %d |" % [str(cut).trim_prefix("cell/").trim_prefix("spot/").trim_prefix("face/") \
				.trim_prefix("from/").trim_prefix("shot/").replace("/", ", facing "), n]
		for t in who:
			var a: Array = sums["%s|%s|%s" % [at, cut, t]]
			row += " %.0f%% |" % (100.0 * a[3] / a[0])
		for t in who:
			if t != "nobody":
				var a: Array = sums["%s|%s|%s" % [at, cut, t]]
				row += " %.0f%% (%.0f%%), %.0f%% |" % [100.0 * a[1] / a[0], 100.0 * a[2] / maxi(a[1], 1), 100.0 * a[4] / a[0]]
		_say(row)
