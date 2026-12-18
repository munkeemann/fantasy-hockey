extends SceneTree
## Offensive-zone attempts (#346, the owner: "Let's set up tests where a perfect team vs hard bots starts on offense until
## either they score or the ball pick leaves the offensive zone"). One attempt: the attackers have the puck, settled, in their
## offensive zone, the Hard bots and their AI goalie are set up in front of them, and it plays until
##   goal   the attackers score
##   left   the whole puck is out over the blue line (Rink.BLUE_Z less half the line's width: on the line it's still in)
##   held   a whistle: their goalie caught or covered it
##   time   30 s (--limit)
##
##   godot --headless --path . --script res://tools/zone_play.gd -- --arm=expert --n=40 [--from=0] [--seed=1] [--out=a.jsonl]
##   ... -- --report=a.jsonl,b.jsonl       the ZONE tables of results already played
##   ... -- --selftest                     the end conditions (scripted pucks), the mirrored starts, the same start for every arm
##   python tools/zone_play.py --arm=perfect --n=60    the same in three processes
##
## Who attacks (--arm); the defenders are always Hard (Match.wits for their side only):
##   expert, hard   today's bots at that level
##   perfect        three look-ahead players (tools/ceiling_play.gd), all sharing their plans (Crew, below)
##   human          the same three with a person's limits: 0.25 s late, aim 1 degree off, the camera turned by a thumb
## For the last two: --horizon=1.4 (s each copy is played on), --judge=zone|net (below, Head._judge), --joint=0 (no set
## one-timers), --every=0.25 and --off=0.5 (s between looks, with and without the puck), --delay, --aim.
## --lineup=hrg --theirs=hrg --level=2 (the defenders') --tag=NAME (the arm's name in the results) --trace (positions ten
## times a second in the results: [t, puck, who has it, each of the eight], [x, m out from the goal line], as if attacking +z;
## and every event that matters, "said").
## --may=shoot,pass,onetimer,carry,off: those three may only choose among these kinds of plan, and do what the Expert bot would
## for the rest (GROUPS, below; --may=none is the bot through the same hands, what to hold the others against). --ban=onetimer
## is the other way round: everything but.
##
## The starts (place, start): ten set-ups by number, each played twice in a row, the second time mirrored left for right; who
## has the puck goes round the three classes, the side of the rink changes every ten set-ups. Attempt n is the same to the tick for
## every arm: 1.5 s of skating with no button pressed (Expert attackers, Hard defenders, the one on the carrier keeping his
## distance) comes before the clock, so everyone is where his job puts him and has seen the puck. Sixty attempts are one whole round.
## A set-up's name says where it was drawn: in that second and a half the carrier glides 2-4 m, so about half the attempts begin 12 m
## or more from the net. Where each one really began is its "start" in the results.
##
##   ... -- --matches=12 [--mine=1] [--out=real.jsonl]    a check on the drawn starts: whole matches of Expert (--mine, a level)
## against Hard, both ways round; an attempt begins whenever the first side has had the puck in the zone for 1.5 s together with
## a second man of theirs in it and two defenders goal side, and ends as above.

const Ceil := preload("res://tools/ceiling_play.gd")
const Kinds := preload("res://tools/shot_kinds.gd")

const ARMS := ["expert", "hard", "perfect", "human"]
const LIMIT := 30.0
const RUN_IN := 90             # ticks
const HAD := 0.35              # s the carrier counts as having had it as the clock starts (a bot looks for a pass from 0.7 s on)
const QUICK := 1.5             # s from taking a pass to the shot that still makes it the pass's shot
const CROSS := 3.0             # m across, from one side of the middle to the other: a pass that crossed the middle
const BEHIND := -0.3           # m out from the goal line: a pass from lower than this is a feed from behind the net
const KINDS := ["one-timer", "off a mate's shot", "cross-slot pass, shot", "other pass, shot", "behind-net feed", "carry and shoot", "point shot", "rebound", "tip", "class ability"]

# The set-ups as if they attack +z, the puck on the +x side: [x, metres out from the goal line], the carrier first.
# "front": which of the other two stands in front of the net, the Barbarian's place if he hasn't the puck (0: either).
const SETUPS := [
	{"nm": "half wall", "at": [[11.5, 8.0], [0.5, 2.9], [-1.0, 16.0]], "front": 1},
	{"nm": "point, middle", "at": [[3.0, 16.5], [-0.5, 3.0], [10.0, 8.0]], "front": 1},
	{"nm": "behind the net", "at": [[3.6, -2.0], [-1.0, 4.5], [1.0, 15.0]], "front": 1},
	{"nm": "low slot side", "at": [[5.5, 5.0], [-3.2, 3.2], [-2.0, 15.0]], "front": 1},
	{"nm": "half wall, high", "at": [[11.5, 11.5], [0.0, 3.0], [-7.0, 7.0]], "front": 1},
	{"nm": "corner", "at": [[11.0, 1.8], [0.8, 3.0], [-2.0, 10.0]], "front": 1},
	{"nm": "point, wide", "at": [[8.5, 16.0], [-8.0, 8.0], [0.5, 3.0]], "front": 2},
	{"nm": "behind, far side", "at": [[-1.5, -2.3], [5.0, 6.0], [-6.0, 8.0]], "front": 0},
	{"nm": "circle", "at": [[7.5, 8.0], [-6.0, 5.0], [0.0, 16.0]], "front": 0},
	{"nm": "high slot side", "at": [[4.0, 11.0], [-0.5, 3.0], [-9.0, 7.0]], "front": 1},
]

# What each of the look-ahead players' plans is (tools/ceiling_play.gd, Search._cand; Head._cand), for --may and --ban
const GROUPS := {"shoot now": "shoot", "hold LT on": "shoot", "wind up, then shoot": "shoot", "slap": "shoot", "pass": "pass",
	"carry, then pass": "pass", "pass + one-timer": "onetimer", "one-timer": "onetimer", "carry": "carry", "deke": "carry",
	"dangle": "carry", "go": "off", "body check": "off", "stick check": "off", "kneel": "off", "Y": "Y"}

var args := {}
var brain: Ceil.Brain = null


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("selftest"):
		_selftest()
	elif args.has("matches"):
		_matches()
	elif args.has("report"):
		var rows: Array = []
		for f in str(args["report"]).split(","):
			for l in FileAccess.get_file_as_string(f).split("\n"):
				if l.strip_edges().ends_with("}"):
					rows.append(JSON.parse_string(l))
		report(rows)
	else:
		_play()
	quit()


func _play() -> void:
	var arm := str(args.get("arm", "expert"))
	if not arm in ARMS:
		print("--arm: one of %s" % [ARMS])
		return
	var out: FileAccess = FileAccess.open(args["out"], FileAccess.WRITE) if args.has("out") else null
	var rows: Array = []
	var from := int(args.get("from", "0"))
	var parts := int(args.get("parts", "1"))          # (the runner's: this process plays every third pair)
	for k in int(args.get("n", "40")):
		if (k / 2) % parts != int(args.get("part", "0")):
			continue
		var r := attempt(from + k, arm)
		rows.append(r)
		if out:
			out.store_line(JSON.stringify(r))
			out.flush()
	if out:
		out.close()
	if not args.has("quiet"):
		report(rows)
	print("DONE %d" % rows.size())


## Settled possessions as they come up in whole matches (--matches), to hold the drawn starts against.
func _matches() -> void:
	var rows: Array = []
	var out: FileAccess = FileAccess.open(args["out"], FileAccess.WRITE) if args.has("out") else null
	for g in int(args["matches"]):
		var t := g % 2
		var sg := Rink.attack_sign(t)
		var m := Match.new([lineup("hrg"), lineup("hrg")], ["realm", "greenskins"], {}, 9000 + int(args.get("seed", "1")) * 100 + g)
		m.goal_hold = -Match.GOAL_TIME + 0.1
		m.wits[t] = level_wits(int(args.get("mine", "1")))
		m.wits[1 - t] = level_wits(int(args.get("level", "2")))
		var w: Watch = null
		var held := 0.0
		var t0 := 0
		var car := ""
		while m.phase != Match.Phase.OVER and not m.overtime:
			var its: Array = []
			for i in 6:
				its.append(Bot.think(m, i))
			var was: int = m.score[t]
			m.step(its)
			if w != null:
				w.tick()
				var end := ended(m, t)
				if end == "goal" and m.score[t] == was:
					end = "left"
				if end == "" and w.t >= LIMIT:
					end = "time"
				if end != "":
					var r := w.result(end)
					r.merge({"arm": "real matches", "n": rows.size(), "seed": g, "setup": "a match", "team": t, "carrier": car, "cpu": (Time.get_ticks_usec() - t0) / 1e6})
					rows.append(r)
					if out:
						out.store_line(JSON.stringify(r))
					w = null
					held = 0.0
				continue
			var h := m.puck.holder
			if m.phase != Match.Phase.PLAY or not m.puck_in_zone(t) or h >= 0 and m.skaters[h].team != t:
				held = 0.0
				continue
			held += Match.DT
			if held < 1.5 or h < 0:
				continue
			var goal := Rink.target_goal(t)
			var up := 0
			var back := 0
			for s in m.team_skaters(t):
				up += int(s.pos.z * sg > Rink.BLUE_Z)
			for s in m.team_skaters(1 - t):
				back += int(s.pos.distance_to(goal) < m.skaters[h].pos.distance_to(goal) or m.skaters[h].pos.z * sg > Rink.GOAL_Z - 0.5)
			if up >= 2 and back >= 2:
				w = Watch.new(m, t, false)
				car = m.skaters[h].role
				t0 = Time.get_ticks_usec()
	report(rows)
	print("DONE %d possessions in %s matches" % [rows.size(), args["matches"]])


# --- The start ----------------------------------------------------------------------------------------------------------------------

func level_wits(level: int) -> Dictionary:
	var w: Dictionary = BotMind.LEVELS[level - 1].duplicate()
	w["aim"] = Bot.AIM_ERROR[level - 1]
	return w


func lineup(code: String) -> Array:
	var l: Array = []
	for ch in code:
		l.append(Ceil.CODES[ch])
	return l


## Attempt `n`'s match, standing as drawn, before the run-in: {m, n, team, setup, mirror, carrier}.
func place(n: int, salt := 0) -> Dictionary:
	var pair := n / 2
	var mirror := -1.0 if n % 2 == 1 else 1.0
	var team := (pair / SETUPS.size()) % 2
	var sg := Rink.attack_sign(team)
	var sd := int(args.get("seed", "1"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sd, pair, salt, "zone"])
	var mine := lineup(str(args.get("lineup", "hrg")))
	var theirs := lineup(str(args.get("theirs", "hrg")))
	var m := Match.new([mine, theirs] if team == 0 else [theirs, mine], ["realm", "greenskins"], {}, 1)
	m.phase = Match.Phase.PLAY
	m.phase_t = 5.0
	m.clock = 100.0
	m.puck = Puck.new()
	m.rng.seed = hash([sd, n, salt, "dice"])
	m.difficulty = 1
	m.wits[1 - team] = level_wits(int(args.get("level", "2")))
	var su: Dictionary = SETUPS[pair % SETUPS.size()]
	# as if attacking +z, the puck's side +x; turned and mirrored at the end
	var at: Array[Vector3] = []
	for q: Array in su["at"]:
		at.append(Vector3(float(q[0]) + rng.randf_range(-1.0, 1.0), 0.0, Rink.GOAL_Z - float(q[1]) + rng.randf_range(-0.7, 0.7)))
	var net := Vector3(0.0, 0.0, Rink.GOAL_Z)
	var c := pair % 3
	var mates: Array[int] = []
	for i in 3:
		if i != c:
			mates.append(i)
	var front := int(su["front"])
	if front > 0:                                     # the heavy to the front of the net
		var there: int = mates[front - 1]
		var other: int = mates[2 - front]
		if Skater.weight_of(mine[other]) == "heavy" and Skater.weight_of(mine[there]) != "heavy":
			mates.reverse()
	elif rng.randf() < 0.5:
		mates.reverse()
	var who := {c: at[0], mates[0]: at[1], mates[1]: at[2]}
	# Their three: one on the carrier, goal side; one tight on the man nearest the net; the last between the other and the net,
	# sagging into the middle of the zone
	var first_low := at[1].distance_to(net) < at[2].distance_to(net)
	var low: Vector3 = at[1] if first_low else at[2]
	var high: Vector3 = at[2] if first_low else at[1]
	var side := signf(at[0].x)
	var posts: Array[Vector3] = []
	var goal_side := net - at[0]
	if at[0].z > Rink.GOAL_Z - 0.5:                   # the carrier behind the net: he waits off the post on that side
		posts.append(Vector3(side * 2.5, 0.0, Rink.GOAL_Z - 1.2))
	else:
		posts.append(at[0] + goal_side.normalized() * minf(rng.randf_range(2.2, 3.4), goal_side.length() * 0.5))
	posts.append(low + (net - low).normalized() * 0.9 + Vector3(side * 0.7, 0.0, 0.0))
	posts.append(high + (net - high) * rng.randf_range(0.35, 0.5) + Vector3(side, 0.0, 0.0))
	var d0 := rng.randi() % 3
	for i in 3:
		var s: Skater = m.skaters[team * 3 + i]
		s.pos = _turned(who[i], mirror, sg)
		s.vel = _turned(Vector3(rng.randf_range(-1.5, 1.5), 0.0, rng.randf_range(-1.5, 1.5)), mirror, sg)
		var o: Skater = m.skaters[(1 - team) * 3 + (d0 + i) % 3]
		o.pos = _turned(posts[i], mirror, sg)
		o.vel = _turned(Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)), mirror, sg)
	_apart(m)
	var car: Skater = m.skaters[team * 3 + c]
	for s in m.skaters:
		s.set_state(Skater.State.GOALIE if s.is_goalie() else Skater.State.SKATE)
		if s.is_goalie():
			continue
		s.pos = Rink.keep_in(s.pos, 0.6)["pos"]
		s.stamina = 0.85
		var look := car.pos - s.pos if s != car else Rink.target_goal(team) - s.pos
		s.facing = atan2(look.x, look.z)
	var g := m.goalie(1 - team)
	var to := car.pos - Rink.own_goal(1 - team)
	if to.z * sg > -0.5:
		to = Vector3(signf(to.x) * 1.2, 0.0, -sg)
	g.pos = Rink.own_goal(1 - team) + to.normalized() * 1.1
	g.facing = atan2(to.x, to.z)
	m.give_puck(car)
	m.puck.pos = m.blade_spot(car)
	m._rules_reset()
	m.events.clear()
	return {"m": m, "n": n, "team": team, "setup": str(su["nm"]), "mirror": n % 2, "carrier": car.id, "presser": (1 - team) * 3 + d0}


func _turned(p: Vector3, mirror: float, sg: float) -> Vector3:
	return Vector3(p.x * mirror, 0.0, p.z) * sg


## Nobody starts inside anybody.
func _apart(m: Match) -> void:
	for round in 8:
		for a in 6:
			var s := m.skaters[a]
			for b in range(a + 1, 6):
				var o := m.skaters[b]
				var d := o.pos - s.pos
				if d.length() < 1.3:
					var n := d.normalized() if d.length() > 0.01 else Vector3.RIGHT
					s.pos -= n * (1.35 - d.length()) * 0.5
					o.pos += n * (1.35 - d.length()) * 0.5


## Attempt `n` as its clock starts: place(), then RUN_IN ticks in which everybody skates as his bot would and nobody presses a
## button; the carrier keeps the puck, gliding, and the man on him goes as he goes. A start the puck was bumped loose from is drawn again.
func start(n: int) -> Dictionary:
	var a := {}
	for salt in 12:
		a = place(n, salt)
		a["salt"] = salt
		var m: Match = a["m"]
		var c := m.skaters[int(a["carrier"])]
		var way := c.vel.normalized()
		for k in RUN_IN:
			var its: Array = []
			for i in 6:
				var it := Bot.think(m, i)
				it.shoot = false
				it.pass_held = false
				it.check = false
				it.body = false
				it.ability = false
				it.backward = false
				it.windup = 0.0
				it.target = Vector3.ZERO
				if i == c.id or i == int(a["presser"]):
					it.move = way * 0.2
					it.sprint = false
					it.stop = false
				its.append(it)
			m.step(its)
		for i in 6:
			if m.bot_minds.has(i):
				(m.bot_minds[i] as Dictionary).erase("wind")
		c.had_t = HAD
		m.rng.seed = hash([int(args.get("seed", "1")), n, "go"])
		m.events.clear()
		if m.puck.holder == c.id and m.phase == Match.Phase.PLAY and m.puck_in_zone(int(a["team"])):
			return a
	push_error("attempt %d: no start with the puck held" % n)
	return a


# --- An attempt ---------------------------------------------------------------------------------------------------------------------

func attempt(n: int, arm: String) -> Dictionary:
	var a := start(n)
	var m: Match = a["m"]
	var t: int = a["team"]
	var t0 := Time.get_ticks_usec()
	var c0 := m.skaters[int(a["carrier"])]
	var near := 99.0
	for o in m.team_skaters(1 - t):
		near = minf(near, o.pos.distance_to(c0.pos))
	var first := {"d": snappedf(c0.pos.distance_to(Rink.target_goal(t)), 0.1), "near": snappedf(near, 0.1), "set": m.goalie(1 - t).set_t >= Kinds.OWN_SET}
	var crew: Crew = null
	var drive := func() -> Array:
		var its: Array = []
		for i in 6:
			its.append(Bot.think(m, i))
		return its
	if arm == "hard":
		m.wits[t] = level_wits(2)
	elif arm != "expert":
		if brain == null:
			brain = Ceil.Brain.new(str(args.get("value", "res://tools/ceiling_play.bin")))
		crew = Crew.new(m, t, brain, arm == "human", n, args)
		drive = crew.intents
	var r := run(a, drive)
	r["arm"] = str(args.get("tag", arm))
	r["start"] = first
	r["cpu"] = snappedf((Time.get_ticks_usec() - t0) / 1e6, 0.01)
	if crew:
		r["picks"] = crew.picks()
		r["sims"] = crew.sims()
		r["plans"] = crew.plans
		for h: Head in crew.heads:
			h.crew = null              # (they hold each other: let go)
	return r


## Plays `a` on till it ends, `drive` giving each tick's intents.
func run(a: Dictionary, drive: Callable) -> Dictionary:
	var m: Match = a["m"]
	var team: int = a["team"]
	var w := Watch.new(m, team, args.has("trace"))
	var end := ""
	for k in roundi(float(args.get("limit", LIMIT)) * 60.0):
		m.step(drive.call())
		w.tick()
		end = ended(m, team)
		if end != "":
			break
	var r := w.result(end if end != "" else "time")
	for k in ["n", "setup", "mirror", "team", "salt"]:
		r[k] = a.get(k, 0)
	r["seed"] = int(args.get("seed", "1"))
	r["carrier"] = m.skaters[int(a["carrier"])].role
	return r


## How the attempt is over now, "" if it isn't.
static func ended(m: Match, team: int) -> String:
	if m.phase == Match.Phase.GOAL:
		return "goal" if m.score[team] > 0 else "left"
	if m.phase != Match.Phase.PLAY:
		return "held"
	return "left" if gone(m, team) else ""


static func gone(m: Match, team: int) -> bool:
	return m.puck.pos.z * Rink.attack_sign(team) < Rink.BLUE_Z - Match.BLUE_HALF - Rink.PUCK_R


# --- Three look-ahead players as one team ---------------------------------------------------------------------------------------------
## tools/ceiling_play.gd drives one skater; here are three. They share their plans, each in turn: the carrier makes up his mind
## first, then the others, and in everyone's copies of the match the other two do what they are set on now (after that, and with
## no plan, as bots). The carrier may also choose for a mate: "pass + one-timer" sends him to a spot with LT down for it. So it
## is one mind with three pairs of hands, the best case for a team that talks. All three count as bots in the match
## (Skater.human -1), or each would think the bots' jobs (the net front, the point) were his alone.

class Hand extends Ceil.Player:
	func _start() -> void:
		if (bt == 8 or bt == 9) and int(plan.get("to", -1)) >= 0:
			macro = ""
			_pass_macro(int(plan["to"]), int(plan.get("firm", -1)))
			return
		super()

	func busy() -> bool:
		return not plan.is_empty() or macro != "" or lt


class Crew:
	var m: Match
	var hands: Array = []
	var heads: Array = []
	var human := false
	var ids: Array[int] = []
	var t := 0
	var plans: Array = []          # each plan begun: [s, who, what, with the puck, what its copies were worth]

	func _init(mm: Match, team: int, value: Ceil.Brain, limits: bool, n: int, o: Dictionary) -> void:
		m = mm
		human = limits
		for k in 3:
			var j := {"seed": n, "human": limits}
			for key in ["delay", "aim"]:
				if o.has(key):
					j[key] = float(o[key])
			var p := Hand.new(m, team * 3 + k, null, j, false)
			p.look_back = false          # (as ceiling_play: what it decides on now happens `delay` later, Search.tick)
			ids.append(p.id)
			hands.append(p)
		for p: Hand in hands:
			var h := Head.new(m, p, value, {"seed": n + 100000 * (int(o.get("seed", "1")) - 1), "off_puck": true})
			h.crew = self
			h.ahead = roundi(float(o.get("horizon", "1.4")) * 60.0)
			h.judge = str(o.get("judge", "zone"))
			h.joint = str(o.get("joint", "1")) != "0"
			for key in ["may", "ban"]:
				if o.has(key):
					h.set("may" if key == "may" else "never", Array(str(o[key]).split(",")))
			h.every_on = roundi(float(o.get("every", "0.25")) * 60.0)
			h.every_off = roundi(float(o.get("off", "0.5")) * 60.0)
			h.next_at = p.id % 3 * 5
			heads.append(h)

	func intents() -> Array:
		t += 1
		var order := heads.duplicate()
		for h: Head in heads:
			if h.p.s.has_puck:
				order.erase(h)
				order.push_front(h)
		for h: Head in order:
			h.tick()
		var its: Array = []
		for i in 6:
			if i in ids:
				if not human and m.bot_minds.has(i):      # (what he does as the bot would, he does at once)
					m.bot_minds[i]["has"] = m.puck.holder
					m.bot_minds[i]["t"] = 0.0
				its.append(hand(i).tick())
			else:
				its.append(Bot.think(m, i))
		return its

	func hand(id: int) -> Hand:
		return hands[ids.find(id)]

	func picks() -> Dictionary:
		var out := {}
		for h: Head in heads:
			for k in h.picks:
				var x: Array = out.get_or_add(k, [0, 0.0])
				x[0] += h.picks[k][0]
				x[1] = snappedf(x[1] + h.picks[k][1], 0.001)
		return out

	func sims() -> int:
		var n := 0
		for h: Head in heads:
			n += h.sims
		return n


class Head extends Ceil.Search:
	var crew: Crew
	var judge := "zone"
	var joint := true
	var may: Array = []           # the only kinds of plan he may choose (none here: any)
	var never: Array = []

	func _cand() -> Array:
		var all := _cands()
		if may.is_empty() and never.is_empty():
			return all
		if p.lt and p.s.has_puck and not allowed("shoot"):
			p.lt = false              # (LT still down from waiting for a one-timer: he may not go on with the shot)
		return all.filter(func(c: Dictionary) -> bool: return c["nm"] == "bot" or allowed(GROUPS[str(c["nm"]).split(":")[0]]))

	func allowed(g: String) -> bool:
		return (may.is_empty() or g in may) and not g in never

	func _cands() -> Array:
		var out: Array = super._cand()
		var s := p.s
		if not s.has_puck or p.lt:
			return out
		for o in p.mates():
			out.append(_pass_plan("carry, then pass", [4, 5, 6, 1][rng.randi() % 4], o, 18))
			var mate := m.skaters[o]
			if not joint or Rink.GOAL_Z - mate.pos.z * p.sg < 0.8 or mate.pos.distance_to(Rink.target_goal(s.team)) > 14.0 or not mate.can_act():
				continue
			for mv in [14, 10, 12]:                  # where he is, the far post, the high slot
				var c := _pass_plan("pass + one-timer", 0 if mv == 14 else 6, o, 0 if mv == 14 else 18)
				c["firm"] = 14 if rng.randf() < 0.5 else 4
				c["with"] = {"nm": "wait for it", "mv": mv, "act": 2, "at": 80, "hold": true, "dur": 80, "t": 0, "fired": false, "puck": false}
				out.append(c)
		return out

	func _pass_plan(nm: String, mv: int, to: int, at: int) -> Dictionary:
		return {"nm": nm, "mv": mv, "act": 8 + p.mates().find(to), "at": at, "hold": false, "dur": 36, "t": 0, "fired": false, "puck": true, "r": [], "to": to}

	func _hand_in(w: Match, pl: Hand) -> Hand:
		var q := Hand.new(w, pl.id, null, {"seed": rng.randi(), "human": pl.human, "aim": rad_to_deg(pl.aim_err), "delay": 0.0}, false)
		q.lt = pl.lt
		q.macro = pl.macro
		q.mac = pl.mac.duplicate()
		q.mac_t = pl.mac_t
		q.yaw_dir = pl.yaw_dir
		q.mv = pl.mv
		q.bt = pl.bt
		q.plan = pl.plan.duplicate()
		return q

	## Ceil.Search's, but for the mates' plans, the zone's end and the judge.
	func _try(c: Dictionary) -> float:
		sims += 1
		var w := clone(m, rng.randi())
		var qs: Array = [null, null, null, null, null, null]
		for h: Hand in crew.hands:
			if h == p or h.busy():
				qs[h.id] = _hand_in(w, h)
		var q: Hand = qs[p.id]
		var lead := p.delay
		var held: Array = [null, null, null, null, null, null]
		var sc := w.score.duplicate()
		var t := 0
		var its: Array = [null, null, null, null, null, null, null, null]
		while t < ahead + lead:
			if t == lead and bool(c["puck"]) == q.s.has_puck and (lead == 0 or q.macro == ""):
				q.plan = c.duplicate()
				if c.has("with"):
					var o := int(c["to"])
					if qs[o] == null:
						qs[o] = _hand_in(w, crew.hand(o))
					(qs[o] as Hand).plan = (c["with"] as Dictionary).duplicate()
			for i in 6:
				var h: Hand = qs[i]
				if h != null and (h == q or h.busy()):
					its[i] = h.tick()
					held[i] = null
				elif (t + i) % 4 == 0 or held[i] == null:
					its[i] = Bot.think(w, i)
					held[i] = Ceil.Ceiling.keep(its[i])
				else:
					its[i] = held[i]
			w.step(its)
			t += 1
			if w.phase != Match.Phase.PLAY:
				break
			if judge == "zone" and w.puck.pos.z * p.sg < Rink.BLUE_Z - Match.BLUE_HALF - Rink.PUCK_R:
				return 0.0
		return _judge(w, q, sc, t)

	## What the end of a copy is worth. "net": as tools/ceiling_play.gd, goals for and against in a whole match, worth less the
	## later. "zone": this test's own question: a goal is 1 (hardly less for coming later: there is no hurry in here), the puck
	## out of the zone or in the goalie's glove 0, and play still going on what the value network says, never below 0 (what the
	## others might do at the far end doesn't count).
	func _judge(w: Match, q: Hand, sc: Array, t: int) -> float:
		var k := pow(0.998 if judge == "zone" else Ceil.GAMMA, t / 8.0)
		if w.score[0] != sc[0] or w.score[1] != sc[1]:
			return k if w.score[p.s.team] > sc[p.s.team] else (0.0 if judge == "zone" else -k)
		if w.phase != Match.Phase.PLAY:
			return 0.0
		q.look()
		q.bot_it = null
		var v: float = value.run(q.feats())[0] + q._phi()
		return k * (clampf(v, 0.0, 0.9) if judge == "zone" else v)

	func _do(c: Dictionary) -> void:
		super(c)
		crew.plans.append([snappedf(crew.t / 60.0, 0.01), p.s.role, c["nm"] + (": " + MOVES[int(c["mv"])] if c["nm"] in ["pass + one-timer", "carry, then pass"] else ""),
				int(p.s.has_puck), snappedf(_mean(c["r"]), 0.01)])
		p.plan.erase("with")
		if not c.has("with"):
			return
		var o := crew.hand(int(c["to"]))
		if o.macro == "" and not o.s.has_puck:
			o.plan = (c["with"] as Dictionary).duplicate()
			for h: Head in crew.heads:
				if h.p == o:
					h.next_at = maxi(h.next_at, h.tick_n + 20)      # (he does it, he doesn't think again at once)


# --- What happened ------------------------------------------------------------------------------------------------------------------

class Watch:
	var m: Match
	var team: int
	var sg: float
	var t := 0.0
	var trace := false
	var frames: Array = []
	var passes: Array = []
	var shots: Array = []
	var sent := -1                 # who has a pass on its way
	var got := {}                  # who -> the feed he took last, {t, cross, behind, shot: it was a mate's shot}
	var chain := 0                 # feeds completed since the attackers last won the puck (or the start): passes, and shots a mate took
	var said: Array = []
	var reb_t := -INF              # the last save, block or post
	var ours := true               # the attackers had it last
	var had := -1                  # who had it last tick
	var why := ""                  # how the attackers last let go of it
	var lost: Array = []           # each time the others got it: [t, how]
	var tip := false               # an attacker's body or stick turned the last shot
	var poss := 0.0

	func _init(mm: Match, tm: int, tr: bool) -> void:
		m = mm
		team = tm
		trace = tr
		sg = Rink.attack_sign(team)
		had = m.puck.holder

	func mine(i: int) -> bool:
		return i >= 0 and m.skaters[i].team == team and not m.skaters[i].is_goalie()

	func spot(p: Vector3) -> Array:         # [x, m out from the goal line], as if they attacked +z
		return [snappedf(p.x * sg, 0.1), snappedf(Rink.GOAL_Z - p.z * sg, 0.1)]

	func crosses(a: Array, b: Array) -> bool:
		return float(a[0]) * float(b[0]) < 0.0 and absf(float(a[0]) - float(b[0])) >= CROSS

	## Skater `i` has the puck now.
	func took(i: int) -> void:
		# A shot nobody has stopped that a mate takes is a feed too: fired at the net for the stick in front of it
		if sent < 0 and mine(i) and why == "shot" and not shots.is_empty() and shots[-1]["how"] == "" and not shots[-1].has("post") \
				and int(shots[-1]["id"]) != i:
			shots[-1]["how"] = "mate"
			got[i] = {"t": t, "cross": crosses(shots[-1]["at"], spot(m.skaters[i].blade())), "behind": false, "shot": true}
			chain += 1
		if sent >= 0:
			var ps: Dictionary = passes[-1]
			if i == sent:
				ps["ok"] = "own"
			elif mine(i):
				var at := spot(m.skaters[i].blade())
				var cross := crosses(ps["from"], at)
				ps["ok"] = "yes"
				ps["to"] = at
				ps["by"] = m.skaters[i].role
				ps["cross"] = cross
				ps["got"] = snappedf(t, 0.01)
				got[i] = {"t": t, "cross": cross, "behind": float(ps["from"][1]) < BEHIND, "shot": false}
				chain += 1
			else:
				ps["ok"] = "lost"
			sent = -1
		if mine(i):
			ours = true
		elif ours:
			ours = false
			chain = 0
			lost.append([snappedf(t, 0.01), why if why != "" else "bumped loose"])

	func tick() -> void:
		t += Match.DT
		var now := m.puck.holder
		if sent >= 0:                  # how near the pass comes to a mate's blade, and where he is then
			for s in m.team_skaters(team):
				var d := s.blade().distance_to(Vector3(m.puck.pos.x, 0.0, m.puck.pos.z))
				if s.id != sent and d < float(passes[-1]["miss"]):
					passes[-1]["miss"] = snappedf(d, 0.1)
					passes[-1]["mate"] = spot(s.pos)
		for e in m.events:
			var who := int(e.get("who", -1))
			if trace and String(e["kind"]) in ["pass", "receive", "shot", "save", "post", "block", "tip", "steal", "stick_hit", "check", "deke", "dangle", "body_puck", "down", "goal"]:
				said.append([snappedf(t, 0.02), e["kind"], ("" if who < 0 else ("" if m.skaters[who].team == team else "their ") + m.skaters[who].role), spot(m.puck.pos)])
			match String(e["kind"]):
				"pass":
					sent = -1
					if mine(who):
						sent = who
						passes.append({"t": snappedf(t, 0.01), "who": m.skaters[who].role, "from": spot(m.puck.pos), "ok": "no", "miss": 99.0})
						why = "pass"
				"receive":
					took(who)
				"steal":
					if mine(int(e.get("from", -1))):
						why = {"stick": "stick check", "hit": "body check"}.get(str(e["by"]), str(e["by"]))
				"stick_hit":
					if mine(int(e.get("from", -1))):
						why = "stick check"
				"check":
					if mine(had) and int(e["target"]) == had and now != had:
						why = "body check"
				"save":
					if m.skaters[who].team != team:
						reb_t = t
						if not shots.is_empty() and shots[-1]["how"] == "":
							shots[-1]["how"] = "saved"
				"post":
					reb_t = t
					if not shots.is_empty() and shots[-1]["how"] == "":
						shots[-1]["post"] = true
				"block":
					if not shots.is_empty() and shots[-1]["how"] == "":
						if mine(who):
							tip = true
							shots[-1]["deflected"] = true
						else:
							shots[-1]["how"] = "blocked"
							reb_t = t
				"tip":
					tip = mine(who)
				"shot":
					sent = -1
					if mine(who):
						_shot(e)
						why = "shot"
				"shot_end":
					if not shots.is_empty() and mine(who) and str(e["result"]) == "goal":
						shots[-1]["how"] = "goal"
		if now >= 0 and now != had:
			took(now)
		if mine(now):
			poss += Match.DT
			why = ""
		elif now < 0 and mine(had) and why == "":
			why = "bumped loose"
		had = now
		if trace and roundi(t * 60.0) % 6 == 0:
			var f: Array = [snappedf(t, 0.1), spot(m.puck.pos), now]
			for s in m.skaters:
				f.append(spot(s.pos))
			frames.append(f)

	## Its kind is the first that fits: a class ability (the blast, the rocket, the wrap-around), a rebound (within 2 s of a
	## save, block or post, with no feed taken since), a shot off a team-mate's shot he took at the net, a feed from behind the net,
	## a one-timer, a shot off a pass across the middle, a point shot (12 m or more), a shot off another pass (all but the point
	## shot within QUICK of taking it), else carried and shot.
	## Its "how": goal, saved, blocked, mate (a team-mate took it: a feed, not a miss), "" wide or still going.
	func _shot(e: Dictionary) -> void:
		var id := int(e["who"])
		var s := m.skaters[id]
		var net := Rink.target_goal(team)
		var g := m.goalie(1 - team)
		var d := Vector2(s.pos.x, s.pos.z - net.z).length()
		var near := 99.0
		var open := true
		var line := net - s.pos
		for o in m.team_skaters(1 - team):
			near = minf(near, o.pos.distance_to(s.pos))
			var k := (o.pos - s.pos).dot(line) / maxf(line.length_squared(), 0.01)
			if k > 0.05 and k < 1.0 and (o.pos - s.pos - line * k).length() < Kinds.LANE:
				open = false
		var arm := bool(e.get("blast", false)) or str(e.get("type", "")) == Match.WRAP
		for x in m.events:
			if String(x["kind"]) in ["rocket", "guided", "wrap_shot"] and int(x["who"]) == id:
				arm = true
		var p: Dictionary = got.get(id, {"t": -INF, "cross": false, "behind": false, "shot": false})
		var quick := t - float(p["t"]) <= QUICK
		var kind := "carry and shoot"
		if arm:
			kind = "class ability"
		elif t - reb_t <= Kinds.REBOUND_T and float(p["t"]) < reb_t:
			kind = "rebound"
		elif quick and bool(p["shot"]):
			kind = "off a mate's shot"
		elif quick and bool(p["behind"]):
			kind = "behind-net feed"
		elif bool(e.get("one_timer", false)) and quick:
			kind = "one-timer"
		elif quick and bool(p["cross"]):
			kind = "cross-slot pass, shot"
		elif d >= Kinds.POINT_D:
			kind = "point shot"
		elif quick:
			kind = "other pass, shot"
		tip = false
		shots.append({"t": snappedf(t, 0.01), "id": id, "who": s.role, "kind": kind, "type": e.get("type", ""), "at": spot(s.pos), "d": snappedf(d, 0.1),
			"on": e["on_target"], "one_timer": e.get("one_timer", false), "cross": quick and bool(p["cross"]), "passed": quick,
			"set": g.set_t >= Kinds.OWN_SET, "slide": snappedf(absf(g.vel.x), 0.1), "near": snappedf(near, 0.1), "open": open, "chain": chain,
			"v": snappedf(m.puck.vel.length(), 0.1), "how": ""})

	func result(end: String) -> Dictionary:
		var r := {"end": end, "t": snappedf(t, 0.01), "poss": snappedf(poss, 0.01), "passes": passes, "shots": shots, "lost": lost}
		if end == "goal":
			var fresh := not shots.is_empty() and t - float(shots[-1]["t"]) < 3.0 \
					and (passes.is_empty() or float(passes[-1]["t"]) <= float(shots[-1]["t"]))
			var kind := "no shot"                  # (a pass that went in, or one of theirs put it in)
			if fresh:
				kind = "tip" if tip else str(shots[-1]["kind"])
				shots[-1]["how"] = "goal"
			r["goal"] = {"kind": kind, "passes": int(shots[-1]["chain"]) if fresh else chain, "first_time": fresh and bool(shots[-1]["one_timer"]),
				"by": m.skaters[m.last_scorer].role if m.last_scorer >= 0 else "own goal"}
		elif end == "held":
			r["how"] = "shot, whistle" if ours and why == "shot" or not ours and str(lost[-1][1]) == "shot" else "loose puck, whistle"
		elif end == "left":
			if not ours:
				r["how"] = str(lost[-1][1])
			elif m.puck.last_team != team:
				r["how"] = (why if why != "" else "bumped loose") + ", knocked out"
			else:
				r["how"] = "own %s over the line" % (why if why != "" else "carry")
		else:
			r["how"] = "time"
		if trace:
			r["trace"] = frames
			r["said"] = said
		return r


# --- The tables ----------------------------------------------------------------------------------------------------------------------

static func wilson(k: int, n: int) -> Array:
	var z := 1.96
	var p := float(k) / n
	var d := 1.0 + z * z / n
	var mid := (p + z * z / (2.0 * n)) / d
	var half := z * sqrt(p * (1.0 - p) / n + z * z / (4.0 * n * n)) / d
	return [100.0 * p, 100.0 * maxf(mid - half, 0.0), 100.0 * minf(mid + half, 1.0)]


static func share(k: int, n: int) -> String:
	if n == 0:
		return "-"
	var w := wilson(k, n)
	return "%.0f%% [%.0f-%.0f] (%d/%d)" % [w[0], w[1], w[2], k, n]


static func mean(a: Array) -> String:
	if a.is_empty():
		return "-"
	var s := 0.0
	for x in a:
		s += float(x)
	var mu := s / a.size()
	var v := 0.0
	for x in a:
		v += pow(float(x) - mu, 2.0)
	return "%.2f +-%.2f" % [mu, 1.96 * sqrt(v / maxf(a.size() - 1, 1.0) / a.size())]


static func tally(a: Array) -> String:          # names, commonest first
	var c := {}
	for x in a:
		c[x] = int(c.get(x, 0)) + 1
	var ks := c.keys()
	ks.sort_custom(func(x: String, y: String) -> bool: return c[x] > c[y] or c[x] == c[y] and x < y)
	var out: Array = []
	for k in ks:
		out.append("%s %d" % [k, c[k]])
	return ", ".join(out) if not out.is_empty() else "-"


static func count(a: Array, f: Callable) -> int:
	return a.filter(f).size()


## The shots of `a` that fit `f`: how many, and the share of them that went in.
static func part(a: Array, f: Callable) -> String:
	var b := a.filter(f)
	return "%d, in %s" % [b.size(), share(count(b, func(s: Dictionary) -> bool: return s["how"] == "goal"), b.size())] if not b.is_empty() else "0"


static func report(all: Array) -> void:
	var arms: Array = []
	for r in all:
		if not r["arm"] in arms:
			arms.append(r["arm"])
	for arm in arms:
		_report(str(arm), all.filter(func(r: Dictionary) -> bool: return r["arm"] == arm))


static func _report(arm: String, rs: Array) -> void:
	var n := rs.size()
	var sh: Array = []
	var ps: Array = []
	var lost: Array = []
	var goals: Array = []
	var late := [0, 0, 0, 0]       # shots from 12 m or more; in, to a mate's stick, a goal within 2 s
	for r in rs:
		sh.append_array(r["shots"])
		for s in r["shots"]:
			if float(s["d"]) >= Kinds.POINT_D:
				late[0] += 1
				late[1] += int(s["how"] == "goal")
				late[2] += int(s["how"] == "mate")
				late[3] += int(s["how"] != "goal" and r["end"] == "goal" and float(r["t"]) - float(s["t"]) <= 2.0)
		ps.append_array(r["passes"])
		if r.has("how"):
			lost.append(r["how"])
		if r.has("goal"):
			goals.append(r["goal"])
	var ends: Array = []
	for e in ["goal", "left", "held", "time"]:
		ends.append("%s %s" % [e, share(count(rs, func(r: Dictionary) -> bool: return r["end"] == e), n)])
	print("ZONE %s: %d attempts" % [arm, n])
	print("  %s" % "   ".join(ends))
	print("  in the zone %s s, with the puck %s s; %s s of computing each" % [mean(rs.map(func(r: Dictionary) -> float: return r["t"])),
			mean(rs.map(func(r: Dictionary) -> float: return r["poss"])), mean(rs.map(func(r: Dictionary) -> float: return r["cpu"]))])
	print("  shots each %s, in %s, on target %s" % [mean(rs.map(func(r: Dictionary) -> int: return r["shots"].size())),
			share(count(sh, func(s: Dictionary) -> bool: return s["how"] == "goal"), sh.size()), share(count(sh, func(s: Dictionary) -> bool: return s["on"]), sh.size())])
	print("  passes each %s, completed %s, to the others %s" % [mean(rs.map(func(r: Dictionary) -> int: return r["passes"].size())),
			share(count(ps, func(p: Dictionary) -> bool: return p["ok"] == "yes"), ps.size()), share(count(ps, func(p: Dictionary) -> bool: return p["ok"] == "lost"), ps.size())])
	print("  %d of the shots were taken by a mate in front (feeds); passes and such feeds in the move before a goal: %s; hit first time %s" % [
			count(sh, func(s: Dictionary) -> bool: return s["how"] == "mate"), mean(goals.map(func(g: Dictionary) -> int: return g["passes"])),
			share(count(goals, func(g: Dictionary) -> bool: return g.get("first_time", false)), goals.size())])
	print("  from 12 m or more: %d shots, %d in, %d to a mate's stick, %d more followed by a goal within 2 s (some of those the mates')" % late)
	print("  goals by: %s" % tally(goals.map(func(g: Dictionary) -> String: return g["kind"])))
	print("  shots by kind:")
	for k in KINDS:
		var b := part(sh, func(s: Dictionary) -> bool: return s["kind"] == k)
		if b != "0":
			print("    %-22s %s" % [k, b])
	print("  within 1.5 s of a pass across the middle: %s; of any pass: %s" % [part(sh, func(s: Dictionary) -> bool: return s["cross"]), part(sh, func(s: Dictionary) -> bool: return s["passed"])])
	sh = sh.filter(func(s: Dictionary) -> bool: return s["how"] != "mate")
	print("  without the feeds: goalie set: %s; not set: %s" % [part(sh, func(s: Dictionary) -> bool: return s["set"]), part(sh, func(s: Dictionary) -> bool: return not s["set"])])
	var spots: Array = []
	for b: Array in [["under 5 m", 0.0, 5.0], ["5-9 m", 5.0, 9.0], ["9-14 m", 9.0, 14.0], ["further", 14.0, 99.0]]:
		spots.append("%s: %s" % [b[0], part(sh, func(s: Dictionary) -> bool: return float(s["d"]) >= b[1] and float(s["d"]) < b[2])])
	print("  from %s" % "; ".join(spots))
	print("  no goal, how it ended: %s" % tally(lost))
	var by: Array = []
	for u in SETUPS:
		var b := rs.filter(func(r: Dictionary) -> bool: return r["setup"] == u["nm"])
		if not b.is_empty():
			by.append("%s %d/%d" % [u["nm"], count(b, func(r: Dictionary) -> bool: return r["end"] == "goal"), b.size()])
	print("  goals by set-up (where it was drawn): %s" % ", ".join(by))
	var pk := {}
	for r in rs:
		for k in r.get("picks", {}):
			var x: Array = pk.get_or_add(k, [0, 0.0])
			x[0] += int(r["picks"][k][0])
			x[1] += float(r["picks"][k][1])
	if not pk.is_empty():
		var ks := pk.keys()
		ks.sort_custom(func(a: String, b: String) -> bool: return pk[a][0] > pk[b][0])
		print("  chose (times, each worth over the bot's choice): %s" % ", ".join(ks.map(func(k: String) -> String: return "%s %d %+.2f" % [k, pk[k][0], pk[k][1] / pk[k][0]])))


# --- Does it do what it says -------------------------------------------------------------------------------------------------------

var _bad := 0


func _ok(nm: String, good: bool, more := "") -> void:
	print("%s %s%s" % ["ok  " if good else "FAIL", nm, ": " + more if more != "" else ""])
	_bad += 0 if good else 1


func _selftest() -> void:
	# The ends: scripted pucks, everyone sent to the far end (the goalie stays when the fourth says so). As if attacking +z.
	var still := func() -> Array: return []
	for team in 2:
		var sg := Rink.attack_sign(team)
		for w: Array in [["goal", Vector3(0.0, 0.5, Rink.GOAL_Z - 6.0), Vector3(0.0, 2.0, 25.0), false],
				["left", Vector3(3.0, 0.02, Rink.BLUE_Z + 2.0), Vector3(0.0, 0.0, -9.0), false],
				["held", Vector3(0.1, 0.6, Rink.GOAL_Z - 9.0), Vector3(0.0, 2.0, 22.0), true],
				["time", Vector3(9.0, 0.02, Rink.BLUE_Z), Vector3.ZERO, true]]:
			var a := place(team * SETUPS.size() * 2)
			var m: Match = a["m"]
			for s in m.skaters:
				s.has_puck = false
				s.vel = Vector3.ZERO
				s.pos = Vector3(-10.0 + s.id * 2.5, 0.0, -20.0 * sg)
			if w[3]:
				var g := m.goalie(1 - team)
				g.pos = Rink.own_goal(1 - team) + Vector3(0.0, 0.0, -1.0 * sg)
				g.facing = 0.0 if sg < 0.0 else PI
			var from: Vector3 = w[1]
			var v: Vector3 = w[2]
			m.puck.holder = -1
			m.puck.pos = Vector3(from.x * sg, from.y, from.z * sg)
			m.puck.vel = Vector3(v.x * sg, v.y, v.z * sg)
			m.puck.last_team = team
			m.puck.last_touch = team * 3
			if w[0] == "held":
				m.puck.shot_by = team * 3
			var r := run(a, still)
			var z := m.puck.pos.z * sg
			_ok("a scripted puck, team %d, ends as %s" % [team, w[0]], r["end"] == w[0], "%s after %.2f s, the puck %.2f m from the line's middle" % [r["end"], r["t"], z - Rink.BLUE_Z])
			if w[0] == "left":
				_ok("  ... on the tick the whole puck is out", z + 9.0 / 60.0 >= Rink.BLUE_Z - Match.BLUE_HALF - Rink.PUCK_R - 0.001)
	# The starts
	var worst := 0.0
	var loose := 0
	var near := 99.0
	var out := 0
	var sides := 0
	var salts := 0
	for n in 120:
		var p := place(n)
		var m: Match = p["m"]
		if n % 2 == 0:
			var q: Match = place(n + 1)["m"]
			for i in 8:
				var a := m.skaters[i]
				var b := q.skaters[i]
				worst = maxf(worst, Vector3(-b.pos.x, 0.0, b.pos.z).distance_to(a.pos) + Vector3(-b.vel.x, 0.0, b.vel.z).distance_to(a.vel)
						+ absf(angle_difference(a.facing, -b.facing)))
		var team: int = p["team"]
		var goal := Rink.target_goal(team)
		var c := m.skaters[int(p["carrier"])]
		if (goal.z - c.pos.z) * Rink.attack_sign(team) > 0.5:
			var between := 0
			for o in m.team_skaters(1 - team):
				between += int(o.pos.distance_to(goal) < c.pos.distance_to(goal))
			sides += int(between < 2)
		var st := start(n)
		salts += int(st["salt"])
		m = st["m"]
		loose += int(m.puck.holder != int(st["carrier"]))
		for i in 6:
			out += int(Rink.board_sd(m.skaters[i].pos) > 0.0)
			for k in range(i + 1, 6):
				near = minf(near, m.skaters[i].pos.distance_to(m.skaters[k].pos))
	_ok("120 starts: each second one is the first mirrored", worst < 0.001, "worst %.5f" % worst)
	_ok("as the clock starts the carrier has the puck", loose == 0, "%d without, %d drawn again" % [loose, salts])
	_ok("nobody outside the boards or inside another", out == 0 and near > 0.6, "the nearest two %.2f m apart" % near)
	_ok("two of their three or more nearer the net than the carrier", sides == 0, "%d not" % sides)
	var same := 0
	for n in 20:
		var h: Array = []
		for k in 2:
			var m: Match = start(n)["m"]
			var l: Array = [m.puck.pos, m.rng.state]
			for s in m.skaters:
				l.append_array([s.pos, s.vel, s.facing, s.set_t])
			h.append(hash(l))
		same += int(h[0] == h[1])
	_ok("attempt n starts the same every time, whoever plays it", same == 20)
	var b0: Match = place(0)["m"]
	_ok("only the defenders are Hard", (b0.wits[0] as Dictionary).is_empty() and BotMind.level(b0, b0.skaters[0], "react") == BotMind.LEVELS[0]["react"]
			and BotMind.level(b0, b0.skaters[3], "react") == BotMind.LEVELS[1]["react"] and float(b0.wits[1]["aim"]) == float(Bot.AIM_ERROR[1]))
	# A mate who takes a shot at the net and scores: a feed, whoever scores off his own pick-up isn't one
	for k in 2:
		var m: Match = place(0)["m"]
		var w := Watch.new(m, 0, false)
		var shot := {"kind": "shot", "who": 0, "on_target": true, "type": "wrist", "one_timer": false}
		m.puck.holder = -1
		m.events.assign([shot])
		w.tick()
		m.events.assign([{"kind": "save", "who": m.goalie(1).id}] if k == 1 else [])
		w.tick()
		m.events.assign([{"kind": "shot_end", "who": 0, "result": "other"}, {"kind": "receive", "who": 1}, {"kind": "shot", "who": 1, "on_target": true, "type": "one_timer", "one_timer": true}])
		w.tick()
		m.last_scorer = 1
		var g: Dictionary = w.result("goal")["goal"]
		_ok("a goal off %s" % ["a mate's shot is a feed", "a save is a rebound"][k], g["kind"] == ["off a mate's shot", "rebound"][k] and g["passes"] == 1 - k and g["first_time"], str(g))
	print("SELFTEST %s" % ("all good" if _bad == 0 else "%d FAILED" % _bad))
