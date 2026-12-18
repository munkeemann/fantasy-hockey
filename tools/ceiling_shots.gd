extends SceneTree
## The best shots there are (ticket 334, the owner: "really figure out how this game would be played at the highest
## level"): searches for shots a person could make with every class, strange ones too (off the boards, off either net's
## outside, from behind the net), and re-tests what it finds on fresh seeds, with a person's misses. It shoots as a
## person does: the crosshair's ray from where the game's camera would be (Intent.aim, aim_from), LT really held and
## let go, never a bot's Intent.target. Only Match.step decides what happens. The report: docs/ceiling/shots.md.
##
##   $GODOT --headless --path . --script res://tools/ceiling_shots.gd -- --job=search --minutes=20 --seed=1 --out=a.jsonl
##       [--classes=cleric,monk] [--modes=carry,ot,tip]       MAP-Elites: one best shot a cell (class, ability, route,
##       zone, shot, move), each tried with a steady hand's jitter so needles don't win
##   ... --job=test --in=picks.jsonl --out=b.jsonl --n=200 [--seed=9000] [--what=plain,aim,time,pos,trio]
##       each line's shot n times on fresh seeds: as found, aim off, timing off, start off, against six Bot.think
## python tools/ceiling_shots.py runs both, picks and prints the tables. About 5 ms a try.

const CLASSES := {"barbarian": "heavy", "paladin": "paladin", "monk": "monk", "ranger": "ranger", "druid": "druid",
	"sorcerer": "sorcerer", "cleric": "cleric", "rogue": "rogue"}
const LEAD := 30               # ticks skating with the puck before anything else (the goalie gets set, or follows)
const PRES := ["none", "deke_l", "deke_r", "across", "toe", "fake"]
const KINDS := ["snap", "wrist", "slap"]
const JITTER := 0.4            # degrees: a steady hand, in the search and in "as found"
const FLIGHT := 260            # ticks a shot is followed at most
const DOWN := Vector3(-11.0, 0.0, -31.0)

var args := {}
var rr := RandomNumberGenerator.new()
var ticks := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	rr.seed = hash(["ceiling", int(args.get("seed", "1"))])
	match str(args.get("job", "search")):
		"search":
			_search()
		"test":
			_test()
		"guided":
			_guided()
		"sky":
			_sky()
		"trace":
			var fi := FileAccess.open(str(args["in"]), FileAccess.READ)
			while not fi.eof_reached():
				var t := fi.get_line()
				if t != "":
					var g: Dictionary = JSON.parse_string(t)
					g = g.get("g", g)
					print(JSON.stringify(g))
					print(play(g, int(args.get("seed", "1")), {"trace": true}))
	quit()


# --- One try ---------------------------------------------------------------------------------------------------------

## The camera's ray for a person looking at world point `at`: PlayerCam's boom (its constants and its way of staying off
## the ice and out of the stands), `pivot` the point it orbits (lagging as in PlayerCam.follow). [from, dir]
func _look(pivot: Vector3, side: float, at: Vector3) -> Array:
	var from := pivot + Vector3.UP
	var dir := Vector3.FORWARD
	for k in 5:
		var d := at - from
		var yaw := atan2(d.x, d.z)
		var pitch := clampf(atan2(d.y, Vector2(d.x, d.z).length()), PlayerCam.PITCH_MIN, PlayerCam.PITCH_MAX)
		dir = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		var bp := pitch if pitch <= PlayerCam.BOOM_UP else PlayerCam.BOOM_UP + (pitch - PlayerCam.BOOM_UP) * PlayerCam.BOOM_FOLLOW
		var back := Vector3(sin(yaw) * cos(bp), sin(bp), cos(yaw) * cos(bp))
		var anchor := PlayerCam.safe(pivot + Vector3(-cos(yaw), 0.0, sin(yaw)) * PlayerCam.SHOULDER * side
				+ Vector3.UP * PlayerCam.RISE)
		var far := PlayerCam.DIST
		if not _ok(anchor - back * far, far, bp):
			var lo := 0.0
			var hi := far
			for i in 7:
				var mid := (lo + hi) * 0.5
				if _ok(anchor - back * mid, mid, bp):
					lo = mid
				else:
					hi = mid
			far = lo
		from = PlayerCam.safe(anchor - back * far)
	return [from, dir]


func _ok(p: Vector3, t: float, bp: float) -> bool:
	return PlayerCam.is_clear(p) and (bp <= 0.0 or t <= PlayerCam.BOOM_MIN or p.y >= PlayerCam.CAM_MIN_UP)


## The ray turned off by `deg` degrees toward `way` (radians round it).
func _off(dir: Vector3, deg: float, way: float) -> Vector3:
	if deg == 0.0:
		return dir
	var u := dir.cross(Vector3.UP).normalized()
	var v := u.cross(dir)
	return dir.rotated((u * cos(way) + v * sin(way)).normalized(), deg_to_rad(deg))


func _world(g: Dictionary, key: String) -> Vector3:
	var a: Array = g[key]
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _near_cage(p: Vector3, goal: Vector3) -> bool:
	return absf(p.x) < Rink.NET_W * 0.5 + 0.6 and p.y < Rink.NET_H + 0.5 and (p.z - goal.z) * signf(goal.z) > -0.35 \
			and (p.z - goal.z) * signf(goal.z) < Rink.NET_DEPTH + 0.8


## Plays shot `g` once. opt: aim (degrees off), dt (ticks let go late, - early), pos (m the start is off), trio (six bots
## on the ice, the three opponents between him and their net). Returns {goal, gone, saved, route, at, from, warn ...}.
func play(g: Dictionary, sd: int, opt := {}) -> Dictionary:
	var r2 := RandomNumberGenerator.new()
	r2.seed = sd
	var trio: bool = opt.get("trio", false)
	var mode: String = g["mode"]
	var role: String = CLASSES[g["c"]]
	var m := Match.new([[role, "ranger", "rogue"], ["heavy", "ranger", "rogue"]], ["realm", "greenskins"], {}, sd, {0: 1.0})
	m.phase = Match.Phase.PLAY
	m.clock = 3000.0
	m.puck = Puck.new()
	var s := m.skaters[0]
	var mate := m.skaters[1]
	s.human = 0
	for o in m.skaters:
		o.vel = Vector3.ZERO
		if o.is_goalie():
			o.state = Skater.State.GOALIE
			o.pos = Rink.own_goal(o.team) + Vector3(0.0, 0.0, 0.8 * Rink.attack_sign(o.team))
			o.facing = 0.0 if o.team == 0 else PI
		else:
			o.state = Skater.State.SKATE
	var goal := Rink.target_goal(0)
	var own := Rink.own_goal(0)
	var start := _world(g, "p")
	if float(opt.get("pos", 0.0)) > 0.0:
		var w := r2.randf() * TAU
		start += Vector3(cos(w), 0.0, sin(w)) * float(opt["pos"])
	start = Rink.keep_in(start, 0.5)["pos"]
	s.pos = start
	var vel := Vector3(sin(float(g["vh"])), 0.0, cos(float(g["vh"]))) * float(g["vv"])
	s.vel = vel
	s.facing = float(g["vh"]) if vel.length() > 1.0 else atan2(goal.x - start.x, goal.z - start.z)
	var at := _world(g, "a")
	var stop := float(opt.get("stop", 1.0))
	var parked := [] if trio else [2, 3, 4, 5]
	if mode in ["carry", "pass"]:
		if not trio:
			parked.append(1)
		m.give_puck(s)
	else:
		mate.pos = Rink.keep_in(_world(g, "q"), 0.5)["pos"]
		mate.facing = atan2(s.pos.x - mate.pos.x, s.pos.z - mate.pos.z)
		m.give_puck(mate)
	for k in parked:      # off the ice, out of play (as practice's bench)
		var o: Skater = m.skaters[k]
		m.benched[k] = true
		o.pos = DOWN + Vector3(2.0 * k, 0.0, 0.0)
	var gk := m.goalie(1)
	var pk0 := Vector3(m.puck.pos.x, 0.0, m.puck.pos.z) - goal
	if (goal.z - m.puck.pos.z) > 0.3:
		gk.pos = goal + pk0.normalized() * Goalie.home_depth(pk0.length())
		gk.facing = atan2(pk0.x, pk0.z)
	if trio:
		_defend(m, s, mate, goal, r2, mode in ["carry", "pass"])
	var pivot := Vector3(s.pos.x, PlayerCam.HEAD, s.pos.z)
	var lead := (vel * PlayerCam.LEAD).limit_length(PlayerCam.LEAD_MAX)
	# the presses, by tick
	var pre: String = g["pre"] if mode == "carry" else "none"
	var lt := LEAD + int({"none": 0, "deke_l": 25, "deke_r": 25, "across": 12, "toe": 12, "fake": 106}[pre])
	var hold := int(g["hold"])
	var go := lt + hold + int(opt.get("dt", 0))
	if mode == "carry":
		go = maxi(go, lt + 1)
	var aim_deg := float(opt.get("aim", 0.0))
	var aim_way := r2.randf() * TAU
	var jit := absf(r2.randfn(0.0, JITTER))
	var jit_way := r2.randf() * TAU
	var mv := Vector3(sin(float(g["mh"])), 0.0, cos(float(g["mh"])))
	var res := {"goal": false, "gone": -1, "saved": false, "route": "direct", "at": Vector3.ZERO, "speed": 0.0, "set": false,
			"t": 0, "lost": false, "touch": false, "armed": false, "high": 0.0}
	var seen := {}
	var saved_i := -1
	var was := Vector3.ZERO
	var shots := 0
	for i in 420:
		var its: Array = []
		for k in m.skaters.size():
			its.append(Bot.think(m, k) if trio and k != 0 and k < 6 and not (mode in ["ot", "tip"] and k == 1) else Intent.new())
		var it: Intent = its[0]
		# the camera
		var want_lead := (Vector3(s.vel.x, 0.0, s.vel.z) * PlayerCam.LEAD).limit_length(PlayerCam.LEAD_MAX)
		lead = lead.lerp(want_lead, 1.0 - exp(-PlayerCam.LEAD_EASE * Match.DT))
		var tgt := Vector3(s.pos.x, PlayerCam.HEAD, s.pos.z)
		pivot = pivot.lerp(tgt, 1.0 - exp(-PlayerCam.FOLLOW * Match.DT))
		if pivot.distance_to(tgt) > PlayerCam.MAX_LAG:
			pivot = tgt + (pivot - tgt).normalized() * PlayerCam.MAX_LAG
		if int(res["gone"]) < 0:
			var ray := _look(pivot + lead, s.stick_side, at)
			it.aim_from = ray[0]
			it.aim = _off(_off(ray[1], jit, jit_way), aim_deg, aim_way)
		else:
			it.aim_from = pivot
			it.aim = Vector3(0.0, 0.0, 1.0)
		if int(res["gone"]) < 0 and float(g["mm"]) > 0.0:
			it.move = mv
			it.sprint = bool(g["sprint"])
		if bool(g["y"]) and i == int(g["yt"]):
			it.ability = true
		if mode == "carry":
			if pre.begins_with("deke") and i == LEAD:
				it.check = true
				it.move = s.right() * (-1.0 if pre == "deke_l" else 1.0)
			elif pre in ["across", "toe"] and i >= LEAD and i < LEAD + 3:
				it.backward = true
				it.stick = _stick(s, it, -s.forward()) if pre == "toe" else Vector3.ZERO
			elif pre == "fake":
				if i >= LEAD and i < LEAD + 93:
					it.shoot = true
				elif i >= LEAD + 95 and i < LEAD + 98:
					it.backward = true
			if i >= lt and i < go:
				it.shoot = true
		elif mode == "pass":      # A, the stick pushed at the spot on the goal line
			if i >= lt and i < go:
				it.pass_held = true
			if i >= lt and int(res["gone"]) < 0:
				var w := Vector3(at.x - m.puck.pos.x, 0.0, at.z - m.puck.pos.z).normalized()
				it.stick = _stick(s, it, w.rotated(Vector3.UP, deg_to_rad(aim_deg * signf(cos(aim_way)) + jit * 2.0 * signf(cos(jit_way)))))
		elif mode == "ot":
			if i >= LEAD - hold and int(res["gone"]) < 0:
				it.shoot = not Match.let_go_now(s, m.puck)   # (#348: let go in time)
			if mate.has_puck and i >= LEAD + int(opt.get("dt", 0)):
				Bot._pass_to(mate, s, its[1])
		else:      # tip: a teammate's shot at his blade, his crosshair on the net
			if mate.has_puck and i >= LEAD:
				its[1].shoot = true
				its[1].target = s.blade()
				its[1].power = 1.0
				its[1].shot_type = KINDS[int(g["mk"])]
		for k in parked:
			var o: Skater = m.skaters[k]
			o.state = Skater.State.EXPLODED
			o.state_t = 0.0
		was = m.puck.vel
		var before := m.puck.pos
		m.step(its)
		ticks += 1
		if int(res["gone"]) >= 0:
			res["high"] = maxf(res["high"], m.puck.pos.y)
			if opt.has("trace") and i % 6 == 0:
				print("  %5.2f s  puck (%6.2f, %5.2f, %6.2f)  v (%5.1f, %5.1f, %5.1f)  %s" % [(i - int(res["gone"])) / 60.0,
						m.puck.pos.x, m.puck.pos.y, m.puck.pos.z, m.puck.vel.x, m.puck.vel.y, m.puck.vel.z,
						"guided" if m.puck.guide_t >= 0.0 else ""])
		for e in m.events:
			match str(e["kind"]):
				"shot":
					shots += 1
					if int(e["who"]) == 0:
						if int(res["gone"]) < 0:
							res["gone"] = i
							res["at"] = m.puck.pos
							res["speed"] = m.puck.shot_speed
							res["set"] = gk.set_t >= Goalie.SET_TIME
							res["type"] = e["type"]
				"pass":
					if int(e["who"]) == 0 and mode == "pass" and int(res["gone"]) < 0:
						res["gone"] = i
						res["at"] = m.puck.pos
						res["speed"] = m.puck.vel.length()
						res["set"] = gk.set_t >= Goalie.SET_TIME
						res["type"] = "pass"
				"rocket", "guided":
					res["armed"] = true
				"wrap_shot":
					res["armed"] = true
					res["gone"] = i
					res["at"] = m.puck.pos
				"boards":
					if int(res["gone"]) >= 0 and i > int(res["gone"]):
						seen["boards"] = true
				"post":
					if int(res["gone"]) >= 0:
						seen["post"] = true
				"save", "cover":
					if int(e["who"]) == gk.id and saved_i < 0 and int(res["gone"]) >= 0:
						saved_i = i
						res["saved"] = true
						seen["rebound"] = true
				"block", "receive":
					if int(res["gone"]) >= 0 and int(e["who"]) != 0:
						res["touch"] = true
				"goal":
					if int(e["team"]) == 0 and int(res["gone"]) >= 0:
						res["goal"] = true
						res["t"] = i - int(res["gone"])
		if m.phase != Match.Phase.PLAY:
			break
		if int(res["gone"]) >= 0 and i > int(res["gone"]) and saved_i < 0 and m.puck.loose():
			# the nets' outside says nothing when it's hit (Puck._cage): seen here by the puck's turn
			var turned := was.length() > 3.0 and (m.puck.vel - was).length() > 2.5
			if turned and _near_cage(before, own):
				seen["own_net"] = true
			elif turned and _near_cage(before, goal) and not seen.has("boards_now") and not seen.has("post"):
				seen["net"] = true
		if saved_i >= 0 and i - saved_i > 45:
			break
		if int(res["gone"]) >= 0:
			if i - int(res["gone"]) > FLIGHT or (i - int(res["gone"]) > 20 and (m.puck.vel.length() < stop or m.puck.holder >= 0)):
				break
		elif i > go + 45 and mode in ["carry", "pass"] and s.state != Skater.State.WRAP:
			res["lost"] = true
			break
		elif mode in ["carry", "pass"] and not s.has_puck:
			res["lost"] = true
			break
		elif i > 190:
			res["lost"] = true
			break
	for k: String in ["rebound", "own_net", "net", "boards", "post"]:
		if seen.has(k):
			res["route"] = k
			break
	return res


## The left stick for `way` on the ice, as the sim reads it: relative to the skater, carried in the intent turned by the
## camera (Match.left_stick undoes that).
func _stick(s: Skater, it: Intent, way: Vector3) -> Vector3:
	var f := Vector3(it.aim.x, 0.0, it.aim.z).normalized()
	return f.cross(Vector3.UP) * way.dot(s.right()) + f * way.dot(s.forward())


## Six bots' places as he sets up for it: one opponent on him, one in the lane, one wide; his own two spread out.
func _defend(m: Match, s: Skater, mate: Skater, goal: Vector3, r2: RandomNumberGenerator, move_mate: bool) -> void:
	var to := Vector3(goal.x - s.pos.x, 0.0, goal.z - s.pos.z)
	var d := to.length()
	var u := to / maxf(d, 0.1)
	var w := u.cross(Vector3.UP)
	var spots := [s.pos + u * minf(5.0, d * 0.5) + w * r2.randf_range(-1.5, 1.5),
		goal + Vector3(r2.randf_range(-3.0, 3.0), 0.0, -r2.randf_range(3.5, 7.0)),
		s.pos + u * r2.randf_range(2.0, 9.0) + w * (6.0 if r2.randf() < 0.5 else -6.0)]
	for k in 3:
		var o := m.skaters[3 + k]
		o.pos = Rink.keep_in(spots[k], 1.0)["pos"]
		o.facing = atan2(s.pos.x - o.pos.x, s.pos.z - o.pos.z)
	for k in [1, 2]:
		if k == 1 and not move_mate:
			continue
		var o := m.skaters[k]
		o.pos = Rink.keep_in(s.pos + Vector3(r2.randf_range(4.0, 8.0) * (1.0 if k == 1 else -1.0), 0.0, r2.randf_range(-6.0, 4.0)), 1.0)["pos"]
		o.facing = 0.0


# --- A quick guess (the search only) ---------------------------------------------------------------------------------

var _gm: Match = null          # a match to ask the game's own shot_velocity with


## Would carry shot `g` go in with nobody on the ice, about? The puck flown in big steps from about where it would leave
## the stick: the search doesn't play what can't score. (What it plays, Match.step decides.) "": no, else the route.
func guess(g: Dictionary) -> String:
	if _gm == null:
		_gm = Match.new()
		_gm.phase = Match.Phase.PLAY
	var s := _gm.skaters[0]
	s.role = CLASSES[g["c"]]
	s.look = "realm_" + s.role
	s.stick_side = 1.0
	var t := (int(g["hold"]) + int({"none": 0, "deke_l": 25, "deke_r": 25, "across": 12, "toe": 12, "fake": 106}[g["pre"]]) + LEAD) / 60.0
	var h := float(g["vh"])
	var v := Vector3(sin(h), 0.0, cos(h)) * float(g["vv"])
	s.pos = Rink.keep_in(_world(g, "p") + v * t, 0.5)["pos"]
	s.vel = v
	var at := _world(g, "a")
	var ray := _look(Vector3(s.pos.x, PlayerCam.HEAD, s.pos.z), 1.0, at)
	s.facing = atan2(ray[1].x, ray[1].z)
	s.rocket_armed = bool(g["y"]) and g["c"] == "ranger"
	s.charge_t = maxf((int(g["hold"]) - 1) / 60.0, 0.0)
	var hs := Match.held_shot(s.charge_t)
	var p := Puck.new()
	p.pos = _gm.blade_spot(s)
	p.vel = _gm.shot_velocity(s, ray[0], ray[1], float(hs[1]))
	if s.rocket_armed:
		p.start_rocket(Puck.ROCKET_DRAG)
	if bool(g["y"]) and g["c"] == "cleric":
		var corner := Match.guide_corner(0, ray[0], ray[0] + ray[1] * 60.0)
		var to_c := (corner - p.pos).normalized()
		if p.vel.angle_to(to_c) > Match.GUIDE_OFF:
			var ax := to_c.cross(p.vel)
			if ax.length() > 1e-5:
				p.vel = to_c.rotated(ax.normalized(), Match.GUIDE_OFF) * p.vel.length()
		p.guide_at = corner
		p.guide_t = 0.0
	var ev: Array = []
	var route := "direct"
	for i in 200:
		if p.guide_t >= 0.0:
			p.guide_t = p.guide_t + Match.DT if p.guide_t < Match.GUIDE_MAX else -1.0
			if p.guide_t >= 0.0:
				p.steer(Match.DT)
		ev.clear()
		var n := maxi(1, ceili(p.vel.length() * Match.DT / 0.25))
		var was := p.vel
		var before := p.pos
		for k in n:
			p.sub_step(Match.DT / n, ev)
		for e in ev:
			p.guide_t = -1.0
			route = str(e["kind"]) if route in ["direct", "post"] and e["kind"] != "goal_line" else route
		if p.in_goal >= 0:
			return route if p.in_goal == 1 else ""
		if ev.is_empty() and (p.vel - was).length() > 2.5:
			if _near_cage(before, Rink.own_goal(0)):
				route = "own_net"
			elif _near_cage(before, Rink.target_goal(0)):
				route = "net"
		if p.vel.length() < 5.0:
			return ""
	return ""


## Is this shot worth playing: would it go in, by a route the run asked for (--routes=boards,own_net,net; any without)?
func _worth(g: Dictionary) -> bool:
	var route := guess(g)
	return route != "" and (not args.has("routes") or route in str(args["routes"]).split(","))


# --- The search ------------------------------------------------------------------------------------------------------

func _pick(a: Array) -> Variant:
	return a[rr.randi() % a.size()]


func _v3(x: float, y: float, z: float) -> Array:
	return [snappedf(x, 0.01), snappedf(y, 0.01), snappedf(z, 0.01)]


## Somewhere to put the crosshair: their net's mouth or the net's outside, the boards, his own net, anywhere.
func _aim_spot() -> Array:
	var u := rr.randf()
	var gz := Rink.GOAL_Z
	if u < 0.4:
		return _v3(rr.randf_range(-1.7, 1.7), rr.randf_range(0.0, 1.7), gz)
	if u < 0.5:
		return _v3(rr.randf_range(-2.0, 2.0), rr.randf_range(0.0, 1.6), gz + rr.randf_range(0.0, 1.5))
	if u < 0.62:
		return _v3(rr.randf_range(-2.0, 2.0), rr.randf_range(0.0, 1.6), -gz - rr.randf_range(0.0, 1.5))
	if u < 0.92:
		var ang := rr.randf() * TAU
		var p: Vector3 = Rink.keep_in(Vector3(sin(ang) * 40.0, 0.0, cos(ang) * 60.0 if rr.randf() < 0.5 else rr.randf_range(-30.0, 34.0)), 0.05)["pos"]
		return _v3(p.x, rr.randf_range(0.0, 2.6), p.z)
	return _v3(rr.randf_range(-14.0, 14.0), rr.randf_range(0.0, 3.0), rr.randf_range(-33.0, 33.0))


func _hold(kind: int) -> int:
	return [rr.randi_range(2, 9), rr.randi_range(11, 45), rr.randi_range(47, 75)][kind]


func _spot(c: String) -> Array:
	var p := Vector3.ZERO
	while true:
		var z := rr.randf_range(-33.0, 33.0) if rr.randf() < 0.45 else rr.randf_range(5.0, 33.0)
		p = Vector3(rr.randf_range(-14.0, 14.0), 0.0, z)
		if Rink.board_sd(p) < -0.6 and not (absf(p.x) < 2.1 and absf(p.z) > 28.6 and absf(p.z) < 31.2):
			break
	return _v3(p.x, 0.0, p.z)


func _fresh(c: String, mode: String) -> Dictionary:
	var k := rr.randi() % 3
	var moving := rr.randf() < 0.65
	var top := float(Skater.ROLES[CLASSES[c]]["top"])
	var h := rr.randf() * TAU
	var g := {"c": c, "mode": mode, "p": _spot(c), "vh": snappedf(h, 0.01),
		"vv": snappedf(rr.randf_range(2.0, top), 0.1) if moving else 0.0, "mh": snappedf(h, 0.01), "mm": 1.0 if moving else 0.0,
		"sprint": false, "a": _aim_spot(), "kind": k, "hold": _hold(k), "pre": _pick(PRES) if rr.randf() < 0.4 else "none",
		"y": rr.randf() < 0.5, "yt": 2, "q": _spot(c), "mk": rr.randi() % 3}
	if args.has("ownnet"):      # round their own net, the crosshair on its outside, the ability armed
		var w := rr.randf() * TAU
		var d := rr.randf_range(1.5, 6.0)
		g["p"] = _v3(sin(w) * d, 0.0, clampf(-Rink.GOAL_Z - 0.6 + cos(w) * d, -32.9, -22.0))
		g["a"] = _v3(rr.randf_range(-1.6, 1.6), rr.randf_range(0.0, 1.7), -Rink.GOAL_Z - rr.randf_range(0.0, 1.5))
		g["y"] = true
	if mode == "pass":
		g["y"] = false
		g["pre"] = "none"
		g["a"] = _v3(rr.randf_range(-1.5, 1.5), 0.0, Rink.GOAL_Z)
		g["hold"] = rr.randi_range(4, 60)
	elif mode != "carry":
		g["y"] = false
		g["pre"] = "none"
		g["p"] = _v3(rr.randf_range(-9.0, 9.0), 0.0, rr.randf_range(16.0, 32.0))
		g["q"] = _v3(rr.randf_range(-13.0, 13.0), 0.0, rr.randf_range(8.0, 32.0))
		g["a"] = _v3(rr.randf_range(-1.6, 1.6), rr.randf_range(0.0, 1.6), Rink.GOAL_Z)
		g["hold"] = rr.randi_range(-30, 25)
		if rr.randf() < 0.5:
			g["mm"] = 0.0
			g["vv"] = 0.0
	return g


func _mutate(g0: Dictionary) -> Dictionary:
	var g := g0.duplicate(true)
	var big := 3.0 if rr.randf() < 0.25 else 1.0
	for n in 1 + rr.randi() % 3:
		match rr.randi() % 8:
			0, 1:
				g["a"] = _v3(float(g["a"][0]) + rr.randfn(0.0, 0.35) * big, clampf(float(g["a"][1]) + rr.randfn(0.0, 0.2) * big, 0.0, 3.3),
						float(g["a"][2]) + (rr.randfn(0.0, 0.35) * big if absf(float(g["a"][2]) - Rink.GOAL_Z) > 0.01 else 0.0))
			2, 3:
				var p := Vector3(float(g["p"][0]) + rr.randfn(0.0, 0.8) * big, 0.0, float(g["p"][2]) + rr.randfn(0.0, 0.8) * big)
				p = Rink.keep_in(p, 0.6)["pos"]
				g["p"] = _v3(p.x, 0.0, p.z)
			4:
				g["vh"] = snappedf(float(g["vh"]) + rr.randfn(0.0, 0.3) * big, 0.01)
				g["mh"] = g["vh"] if rr.randf() < 0.7 else snappedf(float(g["mh"]) + rr.randfn(0.0, 0.5) * big, 0.01)
				g["vv"] = snappedf(clampf(float(g["vv"]) + rr.randfn(0.0, 1.5), 0.0, float(Skater.ROLES[CLASSES[g["c"]]]["top"])), 0.1)
				g["mm"] = 1.0 if float(g["vv"]) > 0.5 else 0.0
			5:
				if g["mode"] == "carry":
					if rr.randf() < 0.3:
						g["kind"] = rr.randi() % 3
						g["hold"] = _hold(g["kind"])
					else:
						var lims: Array = [[2, 9], [11, 45], [47, 80]][int(g["kind"])]
						g["hold"] = clampi(int(g["hold"]) + roundi(rr.randfn(0.0, 4.0)), lims[0], lims[1])
				else:
					g["hold"] = int(g["hold"]) + roundi(rr.randfn(0.0, 5.0))
					g["mk"] = rr.randi() % 3 if rr.randf() < 0.3 else int(g["mk"])
			6:
				if g["mode"] == "carry":
					g["pre"] = _pick(PRES)
			7:
				if g["mode"] in ["ot", "tip"]:
					var q := Vector3(float(g["q"][0]) + rr.randfn(0.0, 1.2) * big, 0.0, float(g["q"][2]) + rr.randfn(0.0, 1.2) * big)
					q = Rink.keep_in(q, 0.6)["pos"]
					g["q"] = _v3(q.x, 0.0, q.z)
				elif g["mode"] == "pass":
					pass
				elif rr.randf() < 0.4:
					g["y"] = not bool(g["y"])
				elif rr.randf() < 0.5:
					g["sprint"] = not bool(g["sprint"])
	return g


## Where on the rink a puck at `p` left from.
static func zone(p: Vector3) -> String:
	var out := Rink.GOAL_Z - p.z
	if out <= 0.0:
		return "behind"
	var d := Vector2(p.x, out).length()
	if p.z < -Rink.GOAL_Z:
		return "own_end"
	if p.z < 0.0:
		return "own_half"
	if d > 20.0:
		return "centre"
	if d > 12.0:
		return "point"
	var flat := rad_to_deg(atan2(absf(p.x), out)) > 55.0
	if d > 6.0:
		return "wide" if flat else "slot"
	return "sharp" if flat else "close"


func _search() -> void:
	var cl := str(args.get("classes", ",".join(CLASSES.keys()))).split(",")
	var modes := str(args.get("modes", "carry")).split(",")
	var until := Time.get_ticks_msec() + int(float(args.get("minutes", "10")) * 60000.0)
	var first := Time.get_ticks_msec() + int(float(args.get("minutes", "10")) * 60000.0 * 0.3)
	var arch := {}
	var keys: Array = []
	var tries := 0
	var saved := Time.get_ticks_msec()
	var plays := 0
	while Time.get_ticks_msec() < until:
		if Time.get_ticks_msec() > saved + 60000:      # (a run that is stopped keeps what it has)
			saved = Time.get_ticks_msec()
			_save(arch)
		var c: String = cl[tries % cl.size()]
		tries += 1
		var g: Dictionary
		if keys.is_empty() or rr.randf() < (0.6 if Time.get_ticks_msec() < first else 0.12):
			var md: String = _pick(Array(modes))
			g = _fresh(c, md)
			if c == "rogue" and md == "carry" and rr.randf() < 0.1:      # his wrap-around: behind their net, across, Y
				var sd := 1.0 if rr.randf() < 0.5 else -1.0
				g["p"] = _v3(-sd * rr.randf_range(0.0, 7.0), 0.0, rr.randf_range(30.6, 32.8))
				g["vh"] = sd * PI * 0.5
				g["mh"] = g["vh"]
				g["mm"] = 1.0
				g["vv"] = rr.randf_range(2.0, 10.0)
				g["y"] = true
				g["pre"] = "none"
				md = "wrap"
			while md == "carry" and not _worth(g):
				g = _fresh(c, md)
		else:
			var from: Dictionary = arch[_pick(keys)]["g"]
			g = _mutate(from)
			for k in 12:
				if g["mode"] != "carry" or _worth(g):
					break
				g = _mutate(from)
		# two goes; more as long as it scores
		var goals := 0
		var n := 0
		var routes := {}
		var last := {}
		for k in 16:
			var r := play(g, rr.randi(), {"stop": 5.0})
			plays += 1
			n += 1
			if r["goal"]:
				goals += 1
				routes[r["route"]] = int(routes.get(r["route"], 0)) + 1
				last = r
			if n >= 2 and goals == 0 or n >= 5 and goals * 4 < n or n >= 8 and goals * 2 < n:
				break
		if goals == 0:
			continue
		var route := "direct"
		var most := 0
		for k in routes:
			if int(routes[k]) > most:
				most = routes[k]
				route = k
		var fit := (goals + 0.5) / (n + 2.0)      # (a lucky 2 of 2 isn't a sure thing)
		var fam := "none" if g["pre"] == "none" else "move"
		var kind: String = KINDS[int(g["kind"])] if g["mode"] == "carry" else g["mode"]
		if str(last.get("type", "")) == "wrap":
			kind = "wrap"
		var key := "%s|%s|%s|%s|%s|%s" % [g["c"], "Y" if bool(g["y"]) else "-", route, zone(last["at"]), kind, fam]
		if not arch.has(key):
			keys.append(key)
		if not arch.has(key) or float(arch[key]["fit"]) < fit:
			arch[key] = {"g": g, "fit": fit, "goals": goals, "n": n}
	_save(arch)
	print("SEARCH tries %d plays %d ticks %d cells %d" % [tries, plays, ticks, arch.size()])


func _save(arch: Dictionary) -> void:
	var f := FileAccess.open(str(args["out"]), FileAccess.WRITE)
	for key in arch:
		f.store_line(JSON.stringify({"key": key, "fit": arch[key]["fit"], "goals": arch[key]["goals"], "n": arch[key]["n"],
				"g": arch[key]["g"]}))
	f.close()


# --- The Cleric's guided shot from everywhere ------------------------------------------------------------------------

## Standing still on a grid over the whole rink, her armed shot let go with the crosshair on their net's low corner, or
## turned 30, 50 and 90 degrees wide of the net to either side, or straight back the other way: a line a cell.
func _guided() -> void:
	var n := int(args.get("n", "20"))
	var part := str(args.get("part", "0/1")).split("/")
	var f := FileAccess.open(str(args["out"]), FileAccess.WRITE)
	var line := -1
	for z: float in [-32.0, -31.95, -24.0, -12.0, 0.0, 10.0, 16.0, 20.0, 24.0, 27.0, 31.5]:
		for x: float in [0.0, 4.0, 9.0, 13.0]:
			for yaw: float in [0.0, 30.0, -30.0, 50.0, -50.0, 90.0, -90.0, 180.0]:
				for kind in 3:
					line += 1
					if line % int(part[1]) != int(part[0]) or (z == -31.95 and yaw != 0.0):
						continue
					if Rink.board_sd(Vector3(x, 0.0, z)) > -0.6:
						continue
					var to := Vector3(signf(x + 0.01) * 1.3 - x, 0.0, Rink.GOAL_Z - z).rotated(Vector3.UP, deg_to_rad(yaw))
					var a := Vector3(x, 0.0, z) + to.normalized() * (to.length() if yaw == 0.0 else 45.0)
					a.y = 0.3 if yaw == 0.0 else 1.2
					if z == -31.95:          # the crosshair on the back of his own net
						a = Vector3(x * 0.1, 0.6, -Rink.GOAL_Z - Rink.NET_DEPTH)
					var g := {"c": "cleric", "mode": "carry", "p": [x, 0.0, z], "vh": 0.0, "vv": 0.0, "mh": 0.0, "mm": 0.0,
						"sprint": false, "a": [a.x, a.y, a.z], "kind": kind, "hold": [6, 40, 50][kind], "pre": "none", "y": true, "yt": 2}
					var goals := 0
					var routes := {}
					for k in n:
						var r := play(g, hash([line, k, 77]), {"stop": 3.0})
						if r["goal"]:
							goals += 1
							routes[r["route"]] = int(routes.get(r["route"], 0)) + 1
					f.store_line(JSON.stringify({"x": x, "z": z, "yaw": yaw, "kind": KINDS[kind], "n": n, "goals": goals, "routes": routes}))
					f.flush()
	f.close()


## The same from a few spots with the crosshair swung all the way round and up and down: how wide the window is.
func _sky() -> void:
	var n := int(args.get("n", "10"))
	var part := str(args.get("part", "0/1")).split("/")
	var f := FileAccess.open(str(args["out"]), FileAccess.WRITE)
	var line := -1
	for z: float in [-24.0, -10.0, 5.0, 15.0, 22.0]:
		for x: float in [0.5, 8.0]:
			for yaw: float in [0.0, 20.0, -20.0, 45.0, -45.0, 70.0, -70.0, 100.0, -100.0, 130.0, -130.0, 160.0, -160.0, 175.0]:
				for pitch: float in [-0.3, -0.1, 0.05, 0.2, 0.35, 0.55]:
					for kind: int in [0, 2]:
						line += 1
						if line % int(part[1]) != int(part[0]):
							continue
						var to := Vector3(-x, 0.0, Rink.GOAL_Z - z).normalized().rotated(Vector3.UP, deg_to_rad(yaw))
						var a := Vector3(x, 2.4, z) + to * 45.0 + Vector3(0.0, 45.0 * tan(pitch), 0.0)
						var g := {"c": "cleric", "mode": "carry", "p": [x, 0.0, z], "vh": 0.0, "vv": 0.0, "mh": 0.0, "mm": 0.0,
							"sprint": false, "a": [a.x, a.y, a.z], "kind": kind, "hold": [6, 40, 50][kind], "pre": "none", "y": true, "yt": 2}
						var goals := 0
						var high := 0.0
						for k in n:
							var r := play(g, hash([line, k, 78]), {"stop": 3.0})
							goals += int(r["goal"])
							high += float(r["high"]) / n
						f.store_line(JSON.stringify({"x": x, "z": z, "yaw": yaw, "pitch": pitch, "kind": KINDS[kind], "n": n,
								"goals": goals, "high": snappedf(high, 0.1)}))
						f.flush()
	f.close()


# --- The re-test -----------------------------------------------------------------------------------------------------

func _test() -> void:
	var n := int(args.get("n", "200"))
	var what := str(args.get("what", "plain")).split(",")
	var fi := FileAccess.open(str(args["in"]), FileAccess.READ)
	var fo := FileAccess.open(str(args["out"]), FileAccess.WRITE)
	var part := str(args.get("part", "0/1")).split("/")
	var line := -1
	while not fi.eof_reached():
		var t := fi.get_line()
		if t == "":
			continue
		line += 1
		if line % int(part[1]) != int(part[0]):
			continue
		var d: Dictionary = JSON.parse_string(t)
		var sets := {"plain": [{}], "aim": [{"aim": 0.5}, {"aim": 1.0}, {"aim": 2.0}, {"aim": 4.0}],
			"time": [{"dt": 3}, {"dt": 6}, {"dt": 9}, {"dt": -3}, {"dt": -6}, {"dt": -9}], "pos": [{"pos": 0.3}, {"pos": 1.0}],
			"trio": [{"trio": true}]}
		var out := {"key": d["key"], "g": d["g"], "r": {}}
		for w in what:
			for opt: Dictionary in sets[w]:
				var a := {"n": 0, "goal": 0, "gone": 0, "set": 0, "armed": 0, "saved": 0, "touch": 0, "speed": 0.0, "t": 0.0, "high": 0.0,
						"routes": {}}
				var x := 0.0
				var z := 0.0
				for k in n:
					var r := play(d["g"], hash([int(args.get("seed", "9000")), line, k, str(opt)]), opt)
					a["n"] += 1
					a["goal"] += int(r["goal"])
					a["armed"] += int(r["armed"])
					a["saved"] += int(r["saved"])
					a["touch"] += int(r["touch"])
					if int(r["gone"]) >= 0:
						a["gone"] += 1
						a["set"] += int(r["set"])
						a["speed"] += float(r["speed"])
						a["high"] += float(r["high"])
						x += (r["at"] as Vector3).x
						z += (r["at"] as Vector3).z
					if r["goal"]:
						a["t"] += float(r["t"]) / 60.0
						a["routes"][r["route"]] = int(a["routes"].get(r["route"], 0)) + 1
				a["speed"] = snappedf(a["speed"] / maxf(a["gone"], 1.0), 0.1)
				a["high"] = snappedf(a["high"] / maxf(a["gone"], 1.0), 0.1)
				a["t"] = snappedf(a["t"] / maxf(a["goal"], 1.0), 0.01)
				a["x"] = snappedf(x / maxf(a["gone"], 1.0), 0.1)
				a["z"] = snappedf(z / maxf(a["gone"], 1.0), 0.1)
				out["r"][w if opt.is_empty() or w == "trio" else w + str(opt.values()[0])] = a
		fo.store_line(JSON.stringify(out))
		fo.flush()
	fo.close()
