extends SceneTree
## What the bots do wrong, counted (#331): bots play whole matches and this looks at every bot every tick.
## godot --headless --path . --script res://tools/bot_probe.gd -- --games=6 --seed=1 [--lineup=hrg,hrg] [--difficulty=1..4] [--versus=1,4] [--say]
## STUCK: it pushes its stick and hardly moves. DITHER: its stick swings more than 100 degrees one way and back within
## 0.5 s. STOPS: hockey stops. JOBS: the jobs the team hands out (press, chase, point, front) going A > B > A in 1 s.
## CARRIES: how each possession ended. SHOTS: how they were taken. REACT: from the puck changing hands to the others' sticks changing.
const CODES := {"h": "heavy", "r": "ranger", "p": "paladin", "s": "sorcerer", "d": "druid", "c": "cleric", "g": "rogue", "k": "monk", "f": "dragon", "b": "bulwark", "w": "riftweaver", "n": "bard"}

func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var games := int(args.get("games", "4"))
	var lineup := [Match.USUAL.duplicate(), Match.USUAL.duplicate()]
	if args.has("lineup"):
		var parts: PackedStringArray = str(args["lineup"]).split(",")
		for t in 2:
			lineup[t] = []
			for ch in parts[t]:
				lineup[t].append(CODES[ch])
	var secs := 0.0
	var stuck := {}            # context -> [times, seconds, longest]
	var dither := {}           # job -> count
	var job_t := {}            # job -> bot seconds
	var stops := {}
	var line_stops := 0
	var swaps := {}
	var ends := {}
	if args.has("versus"):
		_versus(lineup, games, int(args.get("seed", "1")), str(args["versus"]))
		quit()
		return
	var lost_where := {}
	var carry_t: Array = []
	var pass_res := {}
	var pass_press := {}
	var shots: Array = []      # each: had, off angle, dist, near, corner gap, speed
	var react: Array = []
	var both := 0.0            # seconds two or more mates went for the same loose puck (within 3 m, pushing at it)
	var crowd := 0.0           # seconds all three of a team within 5 m of the carrier they defend against
	var open_net := 0.0        # seconds an opponent carrier in our zone has nobody of ours goal side
	var gifts := {}            # puck lost in the own zone, by how; and goals within 6 s
	var gift_goals := 0
	var pass_at := {}          # the pass in flight: the receiver meant, how far, how open
	var why := {}
	for gi in games:
		var m := Match.new(lineup, ["realm", "greenskins"], {}, int(args.get("seed", "1")) + gi)
		m.difficulty = int(args.get("difficulty", "1"))
		var ticks := 0
		var mem := {}          # id -> its memory
		for s in m.skaters:
			mem[s.id] = {"st": 0.0, "from": s.pos, "turn": -999, "was": Vector3.ZERO, "swung": -999, "dir": Vector3.ZERO, "stop": false, "prev": Vector3.ZERO}
		var jobs := [{}, {}]
		var holder := -1
		var had := 0.0
		var pass_by := -1
		var pass_t := 0
		var changed := -999
		var waiting := {}
		var last_gift := [-9999, -9999]
		while m.phase != Match.Phase.OVER and ticks < int((Match.LENGTH + 120.0) * 60.0):
			var its: Array = []
			for i in m.skaters.size():
				its.append(Bot.think(m, i))
			var pre := {"holder": m.puck.holder, "pos": m.puck.pos}
			if m.phase == Match.Phase.PLAY:
				secs += Match.DT
				for s in m.skaters:
					if s.is_goalie():
						continue
					_one(m, s, its[s.id], mem[s.id], ticks, stuck, dither, job_t, stops)
					if mem[s.id].get("line", false):
						line_stops += 1
						mem[s.id].line = false
				# jobs
				for t in 2:
					var now := _jobs(m, t)
					for j in now:
						var h: Array = jobs[t].get_or_add(j, [])
						if h.is_empty() or int(h[-1][0]) != int(now[j]):
							if h.size() >= 2 and int(h[-2][0]) == int(now[j]) and ticks - int(h[-1][1]) <= 60 and int(now[j]) >= 0 and int(h[-1][0]) >= 0:
								swaps[j] = int(swaps.get(j, 0)) + 1
							h.append([now[j], ticks])
				_team(m, its)
				both += _both
				crowd += _crowd
				open_net += _open
				# reaction: others' sticks after the puck changes hands
				if waiting.size() > 0:
					for id in waiting.keys():
						var mv: Vector3 = (its[id] as Intent).move
						var w: Vector3 = waiting[id]
						if mv.length() > 0.3 and (w.length() < 0.2 or mv.angle_to(w) > deg_to_rad(45)):
							react.append(ticks - changed)
							waiting.erase(id)
						elif ticks - changed > 60:
							waiting.erase(id)
			# shots, as asked: where from
			var shot_pre := {}
			if pre.holder >= 0 and not m.skaters[pre.holder].is_goalie():
				var c := m.skaters[pre.holder]
				var near := Bot._nearest_opponent(m, c)
				shot_pre = {"had": c.had_t, "f": c.forward(), "near": near.pos.distance_to(c.pos) if near else 99.0, "z": c.pos.z * Rink.attack_sign(c.team), "x": c.pos.x}
			m.step(its)
			ticks += 1
			for e in m.events:
				match e.kind:
					"shot":
						var s := m.skaters[e.who]
						pass_by = -1
						if s.is_goalie():
							continue
						var g := Rink.target_goal(s.team)
						var v := Vector3(m.puck.vel.x, 0, m.puck.vel.z)
						var f: Vector3 = shot_pre.get("f", s.forward()) if not bool(e.one_timer) else s.forward()
						var u := (g.z - m.puck.pos.z) / v.z if absf(v.z) > 0.1 else 0.0
						var cross := m.puck.pos.x + v.x * u
						shots.append({"ot": e.one_timer, "had": shot_pre.get("had", 0.0), "off": rad_to_deg(absf(f.signed_angle_to(v, Vector3.UP))),
							"dist": Vector2(s.pos.x - g.x, s.pos.z - g.z).length(), "near": Bot._nearest_opponent(m, s).pos.distance_to(s.pos) if Bot._nearest_opponent(m, s) else 99.0,
							"post": Rink.NET_W * 0.5 - absf(cross), "on": e.on_target, "type": e.type, "res": "", "run": Vector2(s.vel.x, s.vel.z).length()})
					"shot_end":
						if shots.size() > 0 and shots[-1].res == "":
							shots[-1].res = e.result
					"pass":
						var s := m.skaters[e.who]
						if not s.is_goalie():
							pass_by = s.id
							pass_t = ticks
							pass_at = {}
							var md := INF
							var pw := Vector3(m.puck.vel.x, 0, m.puck.vel.z).normalized()
							for o in m.team_skaters(s.team):
								if o != s:
									var to := Vector3(o.pos.x - m.puck.pos.x, 0, o.pos.z - m.puck.pos.z)
									var a := pw.angle_to(to)
									if a < md:
										md = a
										pass_at = {"d": to.length(), "open": Bot._open_by(m, o)}
							mem["press"] = shot_pre.get("near", 99.0)
					"receive", "steal":
						if pass_by >= 0:
							var r := m.skaters[e.who]
							var k := "goalie" if r.is_goalie() else ("self" if r.id == pass_by else ("mate" if r.team == m.skaters[pass_by].team else "theirs"))
							var dk := ("short" if float(pass_at.get("d", 0.0)) < 8.0 else ("middle" if float(pass_at.get("d", 0.0)) < 15.0 else "long")) + (", mate marked" if float(pass_at.get("open", 9.0)) < 2.5 else ", mate free")
							var wy: Array = why.get_or_add(dk, [0, 0])
							wy[0] += 1
							wy[1] += 1 if k == "theirs" else 0
							pass_res[k] = int(pass_res.get(k, 0)) + 1
							var pr := ("pressed " if float(mem.get("press", 99.0)) < 3.2 else "free ") + k
							pass_press[pr] = int(pass_press.get(pr, 0)) + 1
							pass_by = -1
					"whistle", "faceoff":
						pass_by = -1
					"goal":
						pass_by = -1
						if ticks - int(last_gift[1 - int(e.team)]) < 360:
							gift_goals += 1
			# possessions
			if m.puck.holder != int(pre.holder):
				if int(pre.holder) >= 0:
					var c := m.skaters[int(pre.holder)]
					if not c.is_goalie():
						carry_t.append(had)
						var how := ""
						for e in m.events:
							if e.kind in ["shot", "pass", "steal", "goal", "whistle"] or e.kind in ["check", "stick", "freeze", "smite", "swing_hit", "stick_hit"]:
								how = e.kind if how == "" else how
						if how == "" or how == "check" or how == "steal" or how.begins_with("st"):
							how = "lost it"
						ends[how] = int(ends.get(how, 0)) + 1
						if how == "lost it":
							var z := float(shot_pre.get("z", 0.0))
							var wh := "own zone" if z < -Rink.BLUE_Z else ("middle" if z < Rink.BLUE_Z else "their zone")
							lost_where[wh] = int(lost_where.get(wh, 0)) + 1
							if wh == "own zone":
								last_gift[c.team] = ticks
				had = 0.0
				changed = ticks
				waiting.clear()
				if m.puck.holder >= 0:
					for s in m.skaters:
						if not s.is_goalie() and s.id != m.puck.holder:
							waiting[s.id] = (its[s.id] as Intent).move
			elif m.puck.holder >= 0:
				had += Match.DT
			m.events.clear()
	print("PROBE ", args.get("lineup", "usual"), " ", games, " games, ", snappedf(secs / 60.0, 0.1), " min of play")
	var sm := secs / 60.0
	print("STUCK (a minute of play, all six bots): times / seconds / longest")
	for k in stuck:
		print("  %-34s %5.2f  %5.2f s  %4.1f s" % [k, stuck[k][0] / sm, stuck[k][1] / sm, stuck[k][2]])
	print("DITHER a minute of that job: ")
	for k in job_t:
		print("  %-10s %5.1f   hockey stops %5.1f   (%.0f bot seconds)" % [k, dither.get(k, 0) / (job_t[k] / 60.0), stops.get(k, 0) / (job_t[k] / 60.0), job_t[k]])
	print("  stops within 3 m of a blue line: %.1f a minute of play" % (line_stops / sm))
	print("JOBS flip-flops a minute: ", _per(swaps, sm))
	print("TEAM seconds a minute: two chase one puck %.1f, all three on the carrier %.1f, carrier in our zone with nobody goal side %.1f" % [both / sm * 1.0, crowd / sm, open_net / sm])
	carry_t.sort()
	print("CARRIES a minute %.1f, median %.2f s, 90%% under %.2f s, over 6 s %d; ended: %s" % [carry_t.size() / sm, carry_t[carry_t.size() / 2], carry_t[int(carry_t.size() * 0.9)], carry_t.filter(func(x): return x > 6.0).size(), ends])
	print("  lost it in: ", lost_where, ", goals against within 6 s of losing it in the own zone: ", gift_goals)
	print("PASSES to: ", pass_res, "  ", pass_press)
	print("  given away by [passes, to them]: ", why)
	react.sort()
	if react.size() > 0:
		print("REACT ticks: median %d, under 3 ticks %.0f%%" % [react[react.size() / 2], 100.0 * react.filter(func(x): return x <= 2).size() / react.size()])
	_shots("all", shots)
	_shots("one-timers", shots.filter(func(x): return x.ot))
	_shots("carried, opponent within 2 m", shots.filter(func(x): return not x.ot and x.near < 2.0))
	_shots("carried, nobody within 4 m", shots.filter(func(x): return not x.ot and x.near >= 4.0))
	_shots("facing over 90 deg away", shots.filter(func(x): return x.off > 90.0))
	_shots("from 10 m and more", shots.filter(func(x): return x.dist >= 10.0))
	quit()

## --versus=1,4 (#333): the first level's bots against the second's, changing ends and sides every game; --versus=*5,*1 a
## tournament's five-star team against a one-star one (the bots' part of the stars only: the skaters' stats are the same).
func _versus(lineup: Array, games: int, seed0: int, what: String) -> void:
	var who := what.split(",")
	var won := [0, 0, 0]
	var goals := [0, 0]
	for gi in games:
		var m := Match.new(lineup, ["realm", "greenskins"], {}, seed0 + gi)
		for k in 2:
			var n := int(who[k].trim_prefix("*"))
			var w: Dictionary = Tournament.WITS[n - 1].duplicate() if who[k].begins_with("*") else BotMind.LEVELS[n - 1].duplicate()
			if not who[k].begins_with("*"):
				w["aim"] = Bot.AIM_ERROR[n - 1]
			m.wits[(k + gi) % 2] = w
		var ticks := 0
		while m.phase != Match.Phase.OVER and ticks < int((Match.LENGTH + 120.0) * 60.0):
			var its: Array = []
			for i in m.skaters.size():
				its.append(Bot.think(m, i))
			m.step(its)
			ticks += 1
		var a: int = m.score[gi % 2]
		var b: int = m.score[(gi + 1) % 2]
		goals[0] += a
		goals[1] += b
		won[0 if a > b else 1 if b > a else 2] += 1
	print("VERSUS %s: %d games, won %d, lost %d, level %d; goals %d to %d (%+.2f a game)" % [what, games, won[0], won[1], won[2],
			goals[0], goals[1], float(int(goals[0]) - int(goals[1])) / games])


func _per(d: Dictionary, sm: float) -> String:
	var out := ""
	for k in d:
		out += "%s %.1f  " % [k, d[k] / sm]
	return out

func _shots(name: String, a: Array) -> void:
	if a.is_empty():
		return
	var n := a.size()
	var md := func(k: String) -> float:
		var v: Array = a.map(func(x): return float(x[k]))
		v.sort()
		return v[v.size() / 2]
	var sh := func(f: Callable) -> float: return 100.0 * a.filter(f).size() / n
	print("SHOTS %-30s %3d: on target %3.0f%%, scored %3.0f%%, within 40 cm of a post %3.0f%%, had it %.2f s (median), %.0f%% within 0.3 s, facing %.0f deg off (median), over 60 deg %.0f%%, %.1f m out, at %.1f m/s" % [
		name, n, sh.call(func(x): return x.on), sh.call(func(x): return x.res == "goal"), sh.call(func(x): return x.post > 0.0 and x.post < 0.4),
		md.call("had"), sh.call(func(x): return x.had < 0.3), md.call("off"), sh.call(func(x): return x.off > 60.0), md.call("dist"), md.call("run")])

var _both := 0.0
var _crowd := 0.0
var _open := 0.0

func _team(m: Match, its: Array) -> void:
	_both = 0.0
	_crowd = 0.0
	_open = 0.0
	var pk := m.puck
	for t in 2:
		if pk.holder < 0:
			var n := 0
			for s in m.team_skaters(t):
				var d := Vector3(pk.pos.x - s.pos.x, 0, pk.pos.z - s.pos.z)
				if d.length() < 4.0 and (its[s.id] as Intent).move.length() > 0.5 and (its[s.id] as Intent).move.normalized().dot(d.normalized()) > 0.8:
					n += 1
			if n >= 2:
				_both += Match.DT
		else:
			var c := m.skaters[pk.holder]
			if c.team == t or c.is_goalie():
				continue
			var near := 0
			var goal_side := 0
			var own := Rink.own_goal(t)
			for s in m.team_skaters(t):
				if s.pos.distance_to(c.pos) < 5.0:
					near += 1
				if not s.out_of_play() and s.pos.distance_to(own) < c.pos.distance_to(own):
					goal_side += 1
			if near == 3:
				_crowd += Match.DT
			if goal_side == 0 and c.pos.z * Rink.attack_sign(t) < -Rink.BLUE_Z:
				_open += Match.DT

func _jobs(m: Match, t: int) -> Dictionary:
	var pk := m.puck
	var out := {}
	if pk.holder < 0:
		var q := Bot._quickest_to_puck(m, t)
		out["chase"] = q.id if q else -1
	elif m.skaters[pk.holder].team != t and not m.skaters[pk.holder].is_goalie():
		var c := m.skaters[pk.holder]
		var safe := Bot.safety_man(m, t, c)
		var best: Skater = null
		for s in m.team_skaters(t):
			if s != safe and (best == null or Bot._press_d(s, c) < Bot._press_d(best, c)):
				best = s
		out["press"] = best.id if best else -1
		out["last man"] = safe.id if safe else -1
	var p := Bot.point_man(m, t)
	var f := Bot.front_man(m, t)
	out["point"] = p.id if p else -1
	out["front"] = f.id if f else -1
	return out

func _job(m: Match, s: Skater) -> String:
	var pk := m.puck
	if s.has_puck:
		return "carrier"
	var j := _jobs(m, s.team)
	for k in ["chase", "press", "last man", "point", "front"]:
		if int(j.get(k, -1)) == s.id:
			return k
	if pk.holder >= 0 and m.skaters[pk.holder].team == s.team:
		return "support"
	return "cover" if pk.holder >= 0 else "wait"

func _one(m: Match, s: Skater, it: Intent, w: Dictionary, tick: int, stuck: Dictionary, dither: Dictionary, job_t: Dictionary, stops: Dictionary) -> void:
	var job := _job(m, s)
	job_t[job] = float(job_t.get(job, 0.0)) + Match.DT
	var v := Vector2(s.vel.x, s.vel.z).length()
	if s.can_act() and it.move.length() > 0.4 and not it.stop and v < 0.6 and s.rooted <= 0.0:
		w.st += Match.DT
	else:
		if w.st >= 0.6:
			var where := "by a net" if minf(s.pos.distance_to(Rink.own_goal(0)), s.pos.distance_to(Rink.own_goal(1))) < 3.5 else ("at the boards" if Rink.board_sd(s.pos) > -1.2 else "open ice")
			var body := ""
			for o in m.skaters:
				if o != s and o.pos.distance_to(s.pos) < 1.5:
					body = ", against a body"
			var k := "%s, %s%s" % [w.get("job", job), where, body]
			var r: Array = stuck.get_or_add(k, [0, 0.0, 0.0])
			r[0] += 1
			r[1] += w.st
			r[2] = maxf(r[2], w.st)
		w.st = 0.0
	w["job"] = job
	if it.move.length() > 0.3 and not it.check and not it.body:
		var d := it.move.normalized()
		if (w.dir as Vector3).length() > 0.1 and d.angle_to(w.dir) > deg_to_rad(100):
			if tick - int(w.swung) <= 30:
				dither[job] = int(dither.get(job, 0)) + 1
				w.swung = -999
			else:
				w.swung = tick
		w.dir = d
	if it.stop and not bool(w.stop):
		stops[job] = int(stops.get(job, 0)) + 1
		if absf(absf(s.pos.z) - Rink.BLUE_Z) < 3.0:
			w["line"] = true
	w.stop = it.stop
