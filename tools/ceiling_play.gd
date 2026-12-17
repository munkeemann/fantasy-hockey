extends SceneTree
## The ceiling, whole matches (#335): a player that controls skaters the way a PERSON does (a camera ray for the aim, real
## LT and A holds, the left stick for passes), driven by a small trained network, in real matches against the bots.
## docs/ceiling/play.md has what it found; tools/ceiling_play.py trains and scores it (this file only plays matches).
##
##   godot --headless --path . --script tools/ceiling_play.gd -- --jobs=jobs.json --out=results.jsonl [--roll=steps.bin]
##   ... -- --demo            four matches of the kept network (tools/ceiling_play.bin) and their scores
##
## jobs.json: a list of matches: {seed, team (0/1: the side the player's on), slots ([0], [0,1,2] ...), mine, theirs (line-ups,
## "hrg"), kind, net (file), human (limits on), temp, sub_m, sub_b (habits switched off: these choices become "as the bot
## does"), draw ("bot": a bot's reaction at the draw), aim (degrees of error), delay (s)}. kind: "bot" (the plain bot,
## only measured), "hands" (the bot's choices through a person's hands), "net" (the trained player).
##
## THE PLAYER. Every STEP ticks it picks one of 15 presses, and every three steps (or when the puck changes hands) one of 15 ways
## to skate. Choice 0 of both is "as the bot does", where training starts. Nothing here reaches into the match but through
## Intent, and it reads no more than the rink (with human limits: as it was DELAY s ago, carried on at the speeds it had).

const MOVES := ["bot", "slot", "lane_l", "lane_r", "cut_l", "cut_r", "back_off", "chase", "goal_side", "own_net", "far_post",
	"net_front", "high_slot", "behind_net", "stop"]
const BTNS := ["bot", "none", "hold_lt", "low_open", "high_open", "low_other", "high_other", "five", "pass_a", "pass_b",
	"x", "rb", "y", "body", "kneel"]
const CODES := {"h": "heavy", "m": "medium", "l": "light", "r": "ranger", "p": "paladin", "s": "sorcerer", "d": "druid",
	"c": "cleric", "g": "rogue", "k": "monk"}
const CLASSES := ["heavy", "ranger", "rogue", "paladin", "sorcerer", "druid", "cleric", "monk"]
const FEATS := 112
const OT_MAX := 120.0
const GAMMA := 0.985

var nets := {}


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var jobs: Array = []
	if args.has("demo"):
		for k in 4:
			jobs.append({"seed": 7000 + k, "team": k % 2, "slots": [k % 3], "mine": "hrg", "theirs": "hrg", "kind": "net",
				"net": "res://tools/ceiling_play.bin"})
	elif args.has("jobs"):
		jobs = JSON.parse_string(FileAccess.get_file_as_string(args["jobs"]))
	else:
		print("needs --jobs=FILE or --demo")
	var out: FileAccess = FileAccess.open(args["out"], FileAccess.WRITE) if args.has("out") else null
	var roll: FileAccess = FileAccess.open(args["roll"], FileAccess.WRITE) if args.has("roll") else null
	for j: Dictionary in jobs:
		var r := play(j, roll)
		if out:
			out.store_line(JSON.stringify(r))
			out.flush()
		else:
			print(JSON.stringify(r))
	if out:
		out.close()
	if roll:
		roll.close()
	print("DONE %d" % jobs.size())
	quit()


## A bot's intent without its one-tick presses, to hold till it thinks again.
func _keep(it: Intent) -> Intent:
	var k := Intent.new()
	k.move = it.move
	k.sprint = it.sprint
	k.stop = it.stop
	k.backward = it.backward
	if it.shoot and it.target != Vector3.ZERO:     # (a one-timer readied)
		k.shoot = true
		k.target = it.target
		k.power = it.power
	if it.pass_held and it.target == Vector3.ZERO:
		k.pass_held = true
	return k


func lineup(code: String) -> Array:
	var l: Array = []
	for ch in code:
		l.append(CODES[ch])
	return l


## One match; returns its result and what the player's skater (the first of `slots`) did.
func play(j: Dictionary, roll: FileAccess) -> Dictionary:
	var t := int(j.get("team", 0))
	var kind := str(j.get("kind", "net"))
	var mine := lineup(str(j.get("mine", "hrg")))
	var theirs := lineup(str(j.get("theirs", "hrg")))
	var ids: Array[int] = []
	var humans := {}
	for sl in j.get("slots", [0]):
		ids.append(t * 3 + int(sl))
		if kind != "bot" and not j.has("as_bot"):      # (as_bot: the two bots beside him count him in for the bots' jobs)
			humans[t * 3 + int(sl)] = 0
	var m := Match.new([mine, theirs] if t == 0 else [theirs, mine], ["realm", "greenskins"], humans, int(j["seed"]))
	m.goal_hold = -Match.GOAL_TIME + 0.1     # no celebration: more play a second of computing
	var players: Array[Player] = []
	if kind != "bot":
		var net: Brain = null
		if kind == "net":
			var path := str(j["net"])
			if not nets.has(path):
				nets[path] = Brain.new(path)
			net = nets[path]
		for id in ids:
			players.append(Player.new(m, id, net, j, roll != null))
	var tallies: Array[Tally] = [Tally.new(m, ids)]
	if kind == "bot" and j.has("all"):       # the plain bots: all six, each counted as its own
		tallies.clear()
		for i in 6:
			var one: Array[int] = [i]
			tallies.append(Tally.new(m, one))
	var ot := 0.0
	var ticks := 0
	var lazy := int(j.get("lazy", 1))
	var held: Array = [null, null, null, null, null, null]
	var cost := [0, 0, 0]
	while m.phase != Match.Phase.OVER and ot < OT_MAX:
		if m.phase == Match.Phase.FACEOFF and not m.drop:
			m.faceoff_t = minf(m.faceoff_t, 0.2)
		var intents: Array = []
		for i in 8:
			intents.append(null)
		var t0 := Time.get_ticks_usec()
		for i in 6:
			var pl: Player = null
			for p in players:
				if p.id == i:
					pl = p
			if pl:
				var t1 := Time.get_ticks_usec()
				intents[i] = pl.tick()
				cost[1] += Time.get_ticks_usec() - t1
			elif lazy > 1 and (ticks + i) % lazy != 0 and m.phase == Match.Phase.PLAY and held[i] != null:
				intents[i] = held[i]       # (training only, for speed: a bot thinks every few ticks and holds its stick between)
			else:
				intents[i] = Bot.think(m, i)
				if lazy > 1:
					held[i] = _keep(intents[i])
		cost[0] += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		m.step(intents)
		cost[2] += Time.get_ticks_usec() - t0
		for p in players:
			p.after()
		for x in tallies:
			x.tick()
		ticks += 1
		if m.overtime and m.phase == Match.Phase.PLAY:
			ot += Match.DT
	var r := {"kind": kind, "seed": j["seed"], "team": t, "slots": j.get("slots", [0]), "mine": j.get("mine", "hrg"),
		"theirs": j.get("theirs", "hrg"), "gf": m.score[t], "ga": m.score[1 - t], "tag": j.get("tag", ""), "ot": m.overtime, "cost": cost}
	if tallies.size() > 1:
		r["all"] = []
		for x in tallies:
			var q := x.result()
			q["role"] = m.skaters[x.id].role
			q["gf"] = m.score[x.team]
			q["ga"] = m.score[1 - x.team]
			r["all"].append(q)
	else:
		r.merge(tallies[0].result())
	for p in players:
		if roll:
			p.write(roll)
		if not r.has("hist_m"):
			r["hist_m"] = p.hist_m
			r["hist_b"] = p.hist_b
	return r


# --- The network: features -> two hidden layers (ReLU) -> scores for each way to skate and each press ----------------------

class Brain:
	var mean := PackedFloat32Array()
	var inv := PackedFloat32Array()
	var w: Array[PackedFloat32Array] = []     # by output row
	var sizes: Array[int] = []
	var rows: Array = []                      # per layer: an Array of PackedFloat32Array (weights, the bias last)

	func _init(path: String) -> void:
		var f := FileAccess.open(path, FileAccess.READ)
		var head := f.get_buffer(20).to_int32_array()
		for k in 5:
			sizes.append(head[k])
		mean = f.get_buffer(sizes[0] * 4).to_float32_array()
		inv = f.get_buffer(sizes[0] * 4).to_float32_array()
		var dims := [[sizes[0], sizes[1]], [sizes[1], sizes[2]], [sizes[2], sizes[3] + sizes[4]]]
		for d in dims:
			var layer: Array = []
			for o in int(d[1]):
				layer.append(f.get_buffer((int(d[0]) + 1) * 4).to_float32_array())
			rows.append(layer)

	func run(x: PackedFloat32Array) -> PackedFloat32Array:
		var a := PackedFloat32Array()
		a.resize(x.size())
		for i in x.size():
			a[i] = clampf((x[i] - mean[i]) * inv[i], -5.0, 5.0)
		for l in 3:
			var layer: Array = rows[l]
			var idx := PackedInt32Array()        # only the inputs that aren't zero (a ReLU layer's are about half)
			for i in a.size():
				if a[i] != 0.0:
					idx.append(i)
			var b := PackedFloat32Array()
			b.resize(layer.size())
			var n := a.size()
			for o in layer.size():
				var row: PackedFloat32Array = layer[o]
				var sum := row[n]
				for i in idx:
					sum += row[i] * a[i]
				b[o] = sum if l == 2 or sum > 0.0 else 0.0
			a = b
		return a


# --- The player -------------------------------------------------------------------------------------------------------

class Player:
	var m: Match
	var id: int
	var s: Skater
	var net: Brain
	var sg: float
	var human := false
	var delay := 0                # ticks: how old what it sees of the others is
	var aim_err := 0.0            # rad
	var step_n := 8
	var temp := 1.0
	var sub_m: Array = []
	var sub_b: Array = []
	var draw_bot := false
	var rule := ""                # a hand-built way to play instead of a network (kind "rule")
	var rng := RandomNumberGenerator.new()
	var rec := false
	# what it sees
	var pos: Array[Vector3] = []
	var vel: Array[Vector3] = []
	var st: Array[int] = []
	var holder := -1
	var pk := Vector3.ZERO
	var pv := Vector3.ZERO
	var ring: Array = []
	# what it's doing
	var mv := 0
	var mv_age := 99
	var bt := 1
	var count := 0
	var lt := false               # LT is down
	var macro := ""               # "", "shot", "pass", "press"
	var mac := {}
	var mac_t := 0
	var yaw_dir := Vector3.ZERO    # where the camera looks (unit)
	var last_holder := -2
	var hist_m: Array = []
	var hist_b: Array = []
	var bot_it: Intent = null
	var draw_react := 0.0
	var noise := Vector2.ZERO
	# recording
	var buf := PackedFloat32Array()
	var reward := 0.0
	var phi := 0.0
	var open_row := false
	var draws := 0

	func _init(mm: Match, i: int, n: Brain, j: Dictionary, r: bool) -> void:
		m = mm
		id = i
		s = m.skaters[i]
		net = n
		rec = r
		sg = Rink.attack_sign(s.team)
		human = bool(j.get("human", false))
		delay = roundi(float(j.get("delay", 0.25 if human else 0.0)) * 60.0)
		aim_err = deg_to_rad(float(j.get("aim", 1.2 if human else 0.0)))
		step_n = int(j.get("step", 12 if human else 8))
		temp = float(j.get("temp", 1.0))
		rule = str(j.get("rule", ""))
		for x in j.get("sub_m", []):
			sub_m.append(int(x))
		for x in j.get("sub_b", []):
			sub_b.append(int(x))
		draw_bot = str(j.get("draw", "")) == "bot"
		rng.seed = hash([j["seed"], i, "player"])
		for k in 8:
			pos.append(Vector3.ZERO)
			vel.append(Vector3.ZERO)
			st.append(0)
		for k in 15:
			hist_m.append(0)
			hist_b.append(0)
		yaw_dir = Vector3(0, 0, sg)

	# What it sees: live, or as it was `delay` ticks ago carried on at the same speed (itself always live).
	func look() -> void:
		var p: Array[Vector3] = []
		var v: Array[Vector3] = []
		var q: Array[int] = []
		for o in m.skaters:
			p.append(o.pos)
			v.append(o.vel)
			q.append(o.state)
		var now := [p, v, q, m.puck.holder, m.puck.pos, m.puck.vel]
		if m.puck_hidden() and m.puck.holder != id:
			now[3] = m.seen_holder if m.seen_holder != id else -1
			now[4] = m.seen_pos
			now[5] = Vector3.ZERO
		var was: Array = now
		if delay > 0:
			ring.append(now)
			if ring.size() > delay + 1:
				ring.pop_front()
			was = ring[0]
		var back := (ring.size() - 1) * Match.DT if delay > 0 else 0.0
		holder = was[3]
		for i in 8:
			vel[i] = was[1][i]
			st[i] = was[2][i]
			pos[i] = was[0][i] + vel[i] * back
			if back > 0.0:
				pos[i] = Rink.keep_in(pos[i], 0.45)["pos"]
		pos[id] = s.pos
		vel[id] = s.vel
		pk = was[4]
		pv = was[5]
		if holder == id and not s.has_puck:
			holder = -1
		if s.has_puck:
			holder = id
			pk = m.puck.pos
			pv = s.vel
		elif back > 0.0:
			var hv: Vector3 = vel[holder] if holder >= 0 else pv
			pk = Rink.keep_in(pk + Vector3(hv.x, 0.0, hv.z) * back, 0.1)["pos"]

	func foes() -> Array[int]:
		var out: Array[int] = [3, 4, 5]
		if s.team == 1:
			out = [0, 1, 2]
		return out

	func mates() -> Array[int]:
		var out: Array[int] = []
		for i in ([0, 1, 2] if s.team == 0 else [3, 4, 5]):
			if i != id:
				out.append(i)
		if pos[out[0]].z * sg < pos[out[1]].z * sg:
			out.reverse()                     # a: the one further up the ice
		return out

	func gone(i: int) -> bool:
		return st[i] == Skater.State.DOWN or st[i] == Skater.State.HEADLESS or st[i] == Skater.State.EXPLODED or st[i] == Skater.State.PINNED

	func near_foe(at: Vector3) -> int:
		var b := -1
		var bd := INF
		for i in foes():
			var d := pos[i].distance_to(at)
			if d < bd and not gone(i):
				bd = d
				b = i
		return b

	func tick() -> Intent:
		look()
		var it := Intent.new()
		bot_it = null
		if m.phase == Match.Phase.FACEOFF:
			_draw(it)
			lt = false
			macro = ""
			mv_age = 99
			_aim_at(it, Vector3(0, 0.5, Rink.GOAL_Z * sg), true)
			return it
		if m.phase != Match.Phase.PLAY:
			lt = false
			macro = ""
			_aim_at(it, Vector3(0, 0.5, Rink.GOAL_Z * sg), true)
			return it
		if s.faked:
			lt = false
		if macro == "" and count <= 0:
			_decide()
			count = step_n
		count -= 1
		if mv == 0 or bt == 0:
			_think()
		_skate(it)
		_hands(it)
		return it

	func _think() -> void:
		if bot_it == null:
			var was := s.human
			s.human = -1               # (the bots' jobs, the net front, the point, the last man back, go to no person)
			bot_it = Bot.think(m, id)
			s.human = was

	# The draw: X as the puck lands (a person: about a quarter second later), sent where a bot would send it.
	func _draw(it: Intent) -> void:
		if int(m.draw_c[s.team]) != id:
			return
		if m.draw_land_t < 0.0:
			draw_react = rng.randf_range(0.2, 0.3) if human else 0.0
			if draw_bot:
				draw_react = Match.bot_react(s.role, rng.randf())
			return
		if m.draw_land_t + Match.DT >= draw_react:
			it.check = true
			it.move = Bot.draw_way(m, s)

	# --- choosing ---

	func _decide() -> void:
		var changed := holder != last_holder
		last_holder = holder
		mv_age += 1
		var pick_m := mv_age >= 3 or changed
		var bm := _mask_b()
		if net == null:
			mv = 0
			bt = 0 if bm & 1 else (2 if lt else 1)
			if rule != "":
				_rule(bm)
				hist_m[mv] += 1
				hist_b[bt] += 1
				_start()
			return
		var x := feats()
		var o: PackedFloat32Array = net.run(x)
		var lpm := 0.0
		var lpb := 0.0
		var am := -1
		var mm := (1 << 15) - 1
		if s.has_puck:
			mm &= ~((1 << 8) | (1 << 9))
		if pick_m:
			var r := _sample(o, 0, 15, mm)
			am = int(r[0])
			lpm = r[1]
			mv = am if not am in sub_m else 0
			mv_age = 0
			hist_m[mv] += 1
		var rb := _sample(o, 15, 15, bm)
		bt = int(rb[0])
		lpb = rb[1]
		if rec:
			_close(false)
			buf.append_array(x)
			buf.append_array(PackedFloat32Array([mm, bm, am, bt, lpm, lpb]))
			open_row = true
		if bt in sub_b:
			bt = 0 if bm & 1 else (2 if lt else 1)
		hist_b[bt] += 1
		_start()

	## Hand-built ways to play (kind "rule"), to test an idea the same way as the trained player; as the bot does in all else.
	func _rule(bm: int) -> void:
		var z := s.pos.z * sg
		var out := Rink.GOAL_Z - z
		var gd := Vector3(s.pos.x, 0, z).distance_to(Vector3(0, 0, Rink.GOAL_Z))
		var mine := s.has_puck
		var foe := near_foe(s.pos)
		var fd := pos[foe].distance_to(s.pos) if foe >= 0 else 99.0
		var ours := holder in mates()
		var clear := _lane(m.blade_spot(s), Rink.target_goal(s.team)) > 0.9 if mine else false
		for r in rule.split("+"):
			match r:
				"charge":                        # LT held on the way in, let go from close with a clear line
					if mine and out > 1.5 and gd < 20.0:
						mv = 1
						bt = 2
						if gd < 9.0 and clear and s.charge_t > 0.35 or s.charge_t > 1.2 or gd < 5.0 and s.charge_t > 0.1:
							bt = 4 if rng.randf() < 0.5 else 3
				"cut":                           # in close: across the front, then back against the goalie's slide
					if mine and out > 1.5 and gd < 12.0:
						var side := signf(s.pos.x * sg)
						mv = 4 if side > 0.0 else 5
						bt = 2
						if gd < 9.0 and s.vel.length() > 4.0 and absf(s.vel.x) > 3.0 and s.charge_t > 0.2 and clear:
							bt = 6 if rng.randf() < 0.5 else 5
				"camp":                          # at the far post, LT down, waiting for the pass across
					if not mine and (ours or holder < 0 and pk.z * sg > 8.0):
						mv = 10
						bt = 2 if bm >> 2 & 1 else 1
				"hog":                           # never passes: skates it himself
					if mine and bt == 0:
						_think()
						if bot_it.pass_held:
							bt = 1
							mv = 1
				"goon":                          # a body check whenever one is in reach
					if not mine and bm >> 13 & 1 and foe >= 0 and fd < 3.0:
						bt = 13
				"stall":                         # ahead: keeps it away from them and never shoots
					if mine and m.score[s.team] > m.score[1 - s.team]:
						mv = 6 if fd < 5.0 else 13
						bt = 1
						if fd < 2.5 and bm >> 10 & 1:
							bt = 10
				"wrap":                          # the Rogue: behind the net, then Y
					if mine and s.role == "rogue" and s.ability_cd <= 0.0 and z > 10.0:
						mv = 13
						bt = 1
						if out < -0.4 and absf(s.vel.x) > 2.0 and Wraparound.why_not(s) == "":
							bt = 12
				"far":                           # the Ranger: the rocket armed on the way up, a slap from 20-27 m
					if mine and s.role == "ranger" and z > -5.0:
						if s.rocket_armed:
							bt = 2
							if s.charge_t > 0.8 and clear or s.charge_t > 1.2:
								bt = 3
						elif s.ability_cd <= 0.0:
							bt = 12
		if bm >> bt & 1 == 0:
			bt = 2 if lt else 1

	func _sample(o: PackedFloat32Array, at: int, n: int, mask: int) -> Array:
		var top := -INF
		for k in n:
			if mask >> k & 1:
				top = maxf(top, o[at + k])
		var p := PackedFloat32Array()
		var sum := 0.0
		for k in n:
			var e := exp((o[at + k] - top) / temp) if mask >> k & 1 else 0.0
			p.append(e)
			sum += e
		var u := rng.randf() * sum
		var got := -1
		for k in n:
			if p[k] > 0.0:
				got = k
				u -= p[k]
				if u <= 0.0:
					break
		return [got, log(p[got] / sum)]

	## Which presses make sense now (a bit each).
	func _mask_b() -> int:
		if not s.can_act():
			return 1 << 1
		var out := (Rink.GOAL_Z - s.pos.z * sg)         # m out from their goal line
		if s.has_puck:
			var shots := 0
			if out > 0.8 and s.slap_t < 0.0 or lt and out > 0.0:
				shots = 0b11111000
			if lt:
				return (1 << 2) | shots
			var b := 0b11 | shots | (1 << 8) | (1 << 9) | (1 << 11)
			if out > 0.8 and out < 40.0:
				b |= 1 << 2
			if s.cooldown <= 0.0:
				b |= 1 << 10
			if s.ability_cd <= 0.0 and s.puck_ability() != "":
				b |= 1 << 12
			return b
		var q := 0b11 | (1 << 11)
		if out < 18.0 and out > 0.5:
			q |= 1 << 2
		if s.poke_cd <= 0.0:
			q |= 1 << 10
		if s.cooldown <= 0.0:
			q |= 1 << 13
		if s.ability_cd <= 0.0 and s.ability() != "":
			q |= 1 << 12
		if holder in foes() or holder < 0:
			q |= 1 << 14
		return q

	# --- skating ---

	func _goto(it: Intent, p: Vector3, avoid: bool, fast := true) -> void:
		p = Rink.keep_in(p, 0.8)["pos"]
		var to := p - s.pos - s.vel * 0.15
		to.y = 0.0
		var d := to.length()
		if d < 0.6 and s.vel.length() < 2.0:
			return
		var want := to / maxf(d, 0.01)
		if avoid:
			for i in foes():
				var e := pos[i] + vel[i] * 0.2 - s.pos
				e.y = 0.0
				var dl := e.length()
				if dl < 6.0 and dl > 0.05 and e.dot(want) > 0.0 and not gone(i):
					want -= (e / dl) * (6.0 - dl) / 6.0 * 1.3
		it.move = want.normalized() * clampf(d / 1.5, 0.3, 1.0)
		it.sprint = fast and d > 5.0 and s.stamina > 0.25

	func _skate(it: Intent) -> void:
		var gz := Rink.GOAL_Z
		var me := s.pos * sg          # as if it always attacked +z
		var p := pk * sg
		var w := Vector3.ZERO
		match mv:
			0:
				_think()
				it.move = bot_it.move
				it.sprint = bot_it.sprint
				it.stop = bot_it.stop
				if not s.has_puck:
					it.backward = bot_it.backward
				return
			1:
				w = Vector3(clampf(me.x, -2.5, 2.5), 0, gz - 5.0)
			2:
				w = Vector3(-9.0, 0, minf(me.z + 10.0, gz - 5.0))
			3:
				w = Vector3(9.0, 0, minf(me.z + 10.0, gz - 5.0))
			4:
				w = me + Vector3(-5.0, 0, 1.2)
			5:
				w = me + Vector3(5.0, 0, 1.2)
			6:
				var n := near_foe(s.pos)
				var away := Vector3(0, 0, -1)
				if n >= 0:
					away = (me - pos[n] * sg).normalized() * 1.5 + Vector3(-signf(me.x) * 0.3, 0, -0.4)
				w = me + away.normalized() * 5.0
			7:
				if s.has_puck:
					w = Vector3(0, 0, gz - 1.5)
				else:
					var t := clampf(me.distance_to(p) / maxf(s.top_speed(true), 1.0), 0.0, 1.2)
					var v := (vel[holder] if holder >= 0 else pv) * sg
					w = p + Vector3(v.x, 0, v.z) * t
			8:
				var own := Vector3(0, 0, -gz)
				var c := p + (vel[holder] * sg * 0.3 if holder >= 0 else Vector3.ZERO)
				w = c + (own - c).normalized() * 2.0
			9:
				var own2 := Vector3(0, 0, -gz)
				w = own2 + (p - own2).normalized() * 4.0
			10:
				w = Vector3((-2.7 if p.x > 0.0 else 2.7), 0, gz - 2.6)
			11:
				var g := Vector3(0, 0, gz)
				var dir := (p - g).normalized()
				dir.z = minf(dir.z, -0.4)
				w = g + dir.normalized() * 3.1
			12:
				w = Vector3((-4.5 if p.x > 0.0 else 4.5), 0, gz - 9.5)
			13:
				w = Vector3((3.2 if me.x < 0.0 else -3.2), 0, gz + 2.2)
			14:
				it.stop = s.vel.length() > 2.0
				return
		_goto(it, w * sg, s.has_puck and mv <= 3)
		Bot._round_net(s, it)

	# --- the hands ---

	## A spot in their net: `which` a release of BTNS (3 .. 7).
	func hole(which: int) -> Vector3:
		var g := Rink.target_goal(s.team)
		var k := pos[6 + 1 - s.team]
		var from := m.blade_spot(s) if s.has_puck else s.blade()
		var inn := 0.3 if human else 0.17
		var best := 1.0
		var bg := -INF
		for side in [-1.0, 1.0]:
			var c := Vector3(side * (Rink.NET_W * 0.5 - inn), 0, g.z)
			var gap := absf((c - from).signed_angle_to(k - from, Vector3.UP))
			if gap > bg:
				bg = gap
				best = side
		var low := 0.2 if human else 0.1
		var high := Rink.NET_H - (0.32 if human else 0.17)
		match which:
			4:
				return Vector3(best * (Rink.NET_W * 0.5 - inn), high, g.z)
			5:
				return Vector3(-best * (Rink.NET_W * 0.5 - inn), low, g.z)
			6:
				return Vector3(-best * (Rink.NET_W * 0.5 - inn), high, g.z)
			7:
				var d := g.z - from.z
				var t := d / (k.z - from.z) if absf(k.z - from.z) > 0.3 else 1.0
				return Vector3(clampf(from.x + (k.x - from.x) * t, -1.3, 1.3), low * 0.6, g.z)
		return Vector3(best * (Rink.NET_W * 0.5 - inn), low, g.z)

	## The camera's ray through `p`: the boom hangs behind a spot over the shoulder (PlayerCam), so it looks along the line
	## from there to `p`. With human limits the camera turns no faster than a thumb turns it. Returns whether it's on `p`.
	func _aim_at(it: Intent, p: Vector3, free := false) -> bool:
		var head := s.pos + Vector3(0, 1.55, 0) + Vector3(s.vel.x, 0, s.vel.z).limit_length(10.0) * 0.14
		var flat := Vector3(p.x - head.x, 0, p.z - head.z).normalized()
		var rt := flat.cross(Vector3.UP)
		var anchor := head + rt * s.stick_side + Vector3(0, 0.65, 0)
		var want := (p - anchor).normalized()
		var on := true
		if human and yaw_dir != Vector3.ZERO:
			var ang := yaw_dir.angle_to(want)
			var most := (6.0 if free else 4.0) * Match.DT          # rad/s: puck cam, or the right stick at a high setting
			if ang > most:
				want = yaw_dir.slerp(want, most / ang).normalized() if ang < 3.1 else yaw_dir.rotated(Vector3.UP, most)
				on = ang < 0.05
		yaw_dir = want
		var from := anchor - want * 5.4
		if from.y < 0.32:
			from = anchor - want * ((anchor.y - 0.32) / maxf(want.y, 0.01))
		var d := want
		if noise != Vector2.ZERO:
			d = want.rotated(Vector3.UP, noise.x)
			d = d.rotated(Vector3(-d.z, 0, d.x).normalized(), noise.y)
		it.aim = d.normalized()
		it.aim_from = from
		return on

	func _new_noise() -> void:
		noise = Vector2(rng.randfn(0.0, aim_err), rng.randfn(0.0, aim_err * 0.7)) if aim_err > 0.0 else Vector2.ZERO

	func _start() -> void:
		macro = ""
		match bt:
			2:
				lt = true
			3, 4, 5, 6, 7:
				_shot_macro(bt, 0 if lt else 2)
			8, 9:
				_pass_macro(mates()[bt - 8])
			10, 11, 12, 13:
				macro = "press"
				mac_t = 0
				mac = {"b": bt, "wait": 0}

	func _shot_macro(which: int, hold: int) -> void:
		macro = "shot"
		mac_t = 0
		mac = {"hole": which, "hold": hold}
		lt = true
		_new_noise()

	func _pass_macro(to: int, hold := -1) -> void:
		macro = "pass"
		mac_t = 0
		if hold < 0:
			var d := pos[to] - s.pos
			hold = 20 if d.length() > 16.0 else 2
			if d.normalized().dot(s.forward()) < -0.7:
				hold = maxi(hold, 14)            # a quick tap straight back would be the drop pass
		mac = {"to": to, "hold": hold, "err": rng.randfn(0.0, deg_to_rad(4.0)) if human else 0.0}

	func _hands(it: Intent) -> void:
		match macro:
			"shot":
				_do_shot(it)
				return
			"pass":
				_do_pass(it)
				return
			"press":
				_do_press(it)
				return
		noise = Vector2.ZERO
		if bt == 0:
			_bot_hands(it)
			if macro != "":
				return
		if bt == 14 and not s.has_puck:
			it.pass_held = true
			it.move = (pk - s.pos).normalized()
		if bt == 11 and not s.has_puck:
			it.backward = true
		if not s.has_puck and bt != 2 and not (bt == 0 and it.shoot):
			lt = false
		if lt:
			it.shoot = true
		if s.has_puck or it.shoot:
			_aim_at(it, hole(3), not it.shoot)
		else:
			_aim_at(it, Vector3(pk.x, 0.3, pk.z), true)

	func _do_shot(it: Intent) -> void:
		mac_t += 1
		if not s.has_puck or not s.can_act() or mac_t > 90:
			macro = ""
			lt = false
			_aim_at(it, hole(3), true)
			return
		var on := _aim_at(it, hole(int(mac["hole"])))
		if s.slap_go:
			return                               # let go: the slap leaves when its wind-up is done, at the crosshair
		it.shoot = mac_t <= int(mac["hold"]) or not on and mac_t < int(mac["hold"]) + 24
		if not it.shoot:
			lt = false

	## The left stick that sends a pass the world's way `way`: the game reads it by the camera, relative to the skater.
	func _stick_for(it: Intent, way: Vector3) -> Vector3:
		var f := Vector3(it.aim.x, 0, it.aim.z).normalized()
		var r := f.cross(Vector3.UP)
		return (r * way.dot(s.right()) + f * way.dot(s.forward())).normalized()

	func _do_pass(it: Intent) -> void:
		mac_t += 1
		var to: int = mac["to"]
		_aim_at(it, Vector3(0, 0.5, Rink.GOAL_Z * sg), true)
		if not s.has_puck or not s.can_act():
			macro = ""
			return
		var hold: int = mac["hold"]
		it.pass_held = mac_t <= hold
		if mac_t > hold - (4 if human else 0):
			var mate: Skater = m.skaters[to]
			var v := Match.PASS_MAX * Match.pass_meter(hold * Match.DT)
			v = lerpf(Match.PASS_MIN, Match.PASS_MAX, Match.pass_meter(hold * Match.DT))
			var from := m.blade_spot(s)
			var at := pos[to] + (mate.blade() - mate.pos)
			var t := 0.0
			for k in 3:
				t = (at + vel[to] * t - from).length() / (v * 0.93)
			var way := at + vel[to] * t - from
			way.y = 0.0
			it.move = _stick_for(it, way.normalized().rotated(Vector3.UP, float(mac["err"])))
		if mac_t > hold:
			macro = ""

	func _do_press(it: Intent) -> void:
		mac_t += 1
		var foe := near_foe(s.pos)
		var b: int = mac["b"]
		var held := s.has_puck
		_aim_at(it, hole(3) if held else Vector3(pk.x, 0.3, pk.z), true)
		if mac_t <= int(mac["wait"]):
			return
		match b:
			10:
				if held:                        # the deke: to the side away from the nearest of them
					var side := -1.0 if rng.randf() < 0.5 else 1.0
					if foe >= 0:
						side = -signf((pos[foe] - s.pos).dot(s.right()))
					it.move = (s.forward() * 0.5 + s.right() * side).normalized()
				else:
					var v := vel[holder] if holder >= 0 else pv
					var at := pk + (v - s.vel) * 0.1 - s.pos
					at.y = 0.0
					if at.length() > 0.1:
						it.move = at.normalized()
				it.check = true
			11:
				it.backward = mac_t <= int(mac["wait"]) + 2
				if held and foe >= 0:
					var away := (s.pos - pos[foe]).normalized()
					if (pos[foe] - s.pos).normalized().dot(s.forward()) > 0.6:
						away = -s.forward()         # one right in front: the toe drag
					it.move = _stick_for(it, away)
				if it.backward and held:
					return
				it.backward = not held
			12:
				var on := true
				var y := s.puck_ability() if held else s.ability()
				if y == "arrow" or y == "roots" or y == "shield" or y == "smoke":
					var tgt := foe
					if holder >= 0 and holder in foes():
						tgt = holder
					var p := pk
					if y == "shield":
						tgt = mates()[0] if holder != mates()[1] else holder
					if tgt >= 0:
						var far := pos[tgt].distance_to(s.pos)
						var lead := 0.25 + far / 45.0 if y == "arrow" else (0.35 if y == "roots" else 0.0)
						p = pos[tgt] + vel[tgt] * lead + Vector3(0, 1.0 if y == "arrow" else 0.0, 0)
					if y == "smoke" and holder in mates():
						p = Rink.target_goal(s.team) - Vector3(0, 0, sg * 3.5)
					on = _aim_at(it, p)
				it.ability = on
				if not on and mac_t < 25:
					return
			13:
				var tg := holder if holder in foes() else foe
				if tg >= 0:
					var d := pos[tg] + (vel[tg] - s.vel) * 0.12 - s.pos
					d.y = 0.0
					it.move = d.normalized()
				it.body = true
		macro = ""

	## What the bot would press, through a person's hands: a shot is wound up on LT, a pass goes by the stick, and with human
	## limits the press comes `delay` late.
	func _bot_hands(it: Intent) -> void:
		_think()
		var b := bot_it
		if b.shoot and s.has_puck and b.target != Vector3.ZERO:
			var hold := 18
			if b.shot_type == Match.SNAP:
				hold = 2
			elif b.shot_type == Match.SLAP:
				hold = 46
			_shot_macro(4 if b.target.y > 0.5 else 3, hold + (delay if b.shot_type != Match.SLAP else 0))
			_do_shot(it)
		elif b.shoot:
			it.shoot = true
		elif b.pass_held and s.has_puck and b.target != Vector3.ZERO:
			var best := mates()[0]
			for o: int in mates():
				if pos[o].distance_to(b.target) < pos[best].distance_to(b.target):
					best = o
			_pass_macro(best, 14 + delay)
			_do_pass(it)
		elif b.pass_held:
			it.pass_held = true
			it.move = b.move
		elif b.body or b.check or b.ability:
			if delay > 0:
				macro = "press"
				mac_t = 0
				mac = {"b": 13 if b.body else (10 if b.check else 12), "wait": delay}
				_do_press(it)
				return
			it.body = b.body
			it.check = b.check
			it.ability = b.ability
			it.move = b.move
			if b.ability and b.target != Vector3.ZERO:
				_aim_at(it, b.target)
				macro = "done"
		elif b.backward and s.has_puck:
			it.backward = true
			it.move = b.move
		if macro == "done":
			macro = ""

	# --- what the network is told ---

	func _seg(p: Vector3, a: Vector3, b: Vector3) -> float:
		return Bot._seg_dist(p, a, b)

	func _lane(a: Vector3, b: Vector3) -> float:
		var d := 9.0
		for i in foes():
			if not gone(i):
				d = minf(d, _seg(pos[i] + vel[i] * 0.15, a, b))
		return d

	func feats() -> PackedFloat32Array:
		var x := PackedFloat32Array()
		var gz := Rink.GOAL_Z
		var me := s.pos * sg
		var v := s.vel * sg
		var ms := mates()
		var mine := s.has_puck
		var ours := holder in ms
		var opp := holder in foes()
		x.append_array([float(mine), float(ours), float(opp), float(not mine and not ours and not opp)])
		for c in CLASSES:
			x.append(float(s.role == c))
		x.append_array([me.x / 10.0, me.z / 10.0, v.x / 10.0, v.z / 10.0, sin(s.facing) * sg, cos(s.facing) * sg, s.stamina,
			s.cooldown, s.poke_cd, s.ability_cd / 5.0, float(s.can_act()), minf(s.had_t, 3.0), s.charge_t, float(lt),
			s.stun, float(s.slap_t >= 0.0), float(s.blast or s.rocket_armed or s.guide_armed), s.stick_side])
		var p := pk * sg
		var w := (vel[holder] if holder >= 0 else pv) * sg
		x.append_array([(p.x - me.x) / 10.0, (p.z - me.z) / 10.0, p.x / 10.0, p.z / 10.0, w.x / 10.0, w.z / 10.0, pk.y,
			minf(p.distance_to(me), 20.0) / 10.0])
		var g := Vector3(0, 0, gz)
		var gd := me.distance_to(g)
		x.append_array([gd / 10.0, atan2(me.x, gz - me.z), float(gz - me.z > 0.0), me.distance_to(Vector3(0, 0, -gz)) / 10.0])
		# their goalie: how far off the line from the puck to the middle of its net it is, how far out, how it moves, is it set
		var k := m.goalie(1 - s.team)
		var kp := pos[k.id] * sg
		var kv := vel[k.id] * sg
		var hl := hole(3) * sg
		var bl := p
		var a_open := absf((hl - bl).signed_angle_to(kp - bl, Vector3.UP))
		var other := Vector3(-hl.x, 0, hl.z)
		var a_oth := absf((other - bl).signed_angle_to(kp - bl, Vector3.UP))
		x.append_array([kp.x, (gz - kp.z), kv.x / 5.0, float(k.set_t >= 0.3), float(k.move_t >= 0.0), minf(a_open, 1.5), minf(a_oth, 1.5),
			signf(hl.x), float(k.tight)])
		for i in ms:
			var q := pos[i] * sg
			var qv := vel[i] * sg
			var f := near_foe(pos[i])
			x.append_array([(q.x - me.x) / 10.0, (q.z - me.z) / 10.0, q.z / 10.0, qv.x / 10.0, qv.z / 10.0, float(holder == i), float(gone(i)),
				_lane(m.blade_spot(s) if mine else pk, pos[i]) / 3.0, (pos[f].distance_to(pos[i]) if f >= 0 else 9.0) / 5.0])
		var fs := foes()
		fs.sort_custom(func(a: int, b: int) -> bool: return pos[a].distance_to(s.pos) < pos[b].distance_to(s.pos))
		for i in fs:
			var q := pos[i] * sg
			var qv := vel[i] * sg
			x.append_array([(q.x - me.x) / 10.0, (q.z - me.z) / 10.0, qv.x / 10.0, qv.z / 10.0, float(holder == i), float(gone(i)),
				float(m.skaters[i].size()), float(st[i] == Skater.State.STICK or st[i] == Skater.State.CHECK)])
		x.append(_lane(pk, Rink.target_goal(s.team)) / 3.0)
		x.append(minf(pos[fs[0]].distance_to(s.pos), 10.0) / 5.0)
		var ts: Array[float] = []
		for grp in [[id], ms, fs]:
			var b := 5.0
			for i in grp:
				if not gone(i):
					b = minf(b, pos[i].distance_to(pk) / 11.0)
			ts.append(b)
		x.append_array([ts[0], ts[1], ts[2]])
		x.append_array([clampf(float(m.score[s.team] - m.score[1 - s.team]), -3.0, 3.0), m.clock / 180.0, float(m.overtime)])
		_think()
		x.append_array([float(bot_it.shoot), float(bot_it.pass_held), float(bot_it.check), float(bot_it.body), float(bot_it.ability)])
		x.append(float(bt == 14))
		while x.size() < FEATS:
			x.append(0.0)
		if x.size() != FEATS:
			push_error("features: %d" % x.size())
		return x

	# --- the score training learns from: goals, and a potential that only moves credit in time (it adds nothing to the best play) ---

	func _phi() -> float:
		if m.phase != Match.Phase.PLAY:
			return phi
		var h := m.puck.holder
		var poss := 0.0
		if h >= 0:
			poss = 1.0 if m.skaters[h].team == s.team else -1.0
		return 0.05 * poss + 0.1 * m.puck.pos.z * sg / Rink.GOAL_Z

	func after() -> void:
		if not rec:
			return
		for e in m.events:
			if e["kind"] == "goal":
				reward += 1.0 if int(e["team"]) == s.team else -1.0
				_close(true)

	func _close(done: bool) -> void:
		if not open_row:
			phi = _phi()
			reward = 0.0
			return
		var now := 0.0 if done else _phi()
		buf.append_array(PackedFloat32Array([reward + GAMMA * now - phi, float(done)]))
		phi = now
		reward = 0.0
		open_row = false

	func write(f: FileAccess) -> void:
		_close(true)
		f.store_buffer(buf.to_byte_array())


# --- What a skater did, counted the same way for the bot and for the player -------------------------------------------------

class Tally:
	var m: Match
	var ids: Array[int]
	var id: int
	var team: int
	var sg: float
	var c := {}
	var held := 0.0
	var spans: Array = []
	var shots: Array = []
	var last := {}
	var wait_pass := false
	var play := 0.0
	var third := [0.0, 0.0, 0.0]
	var near_net := 0.0
	var team_poss := [0.0, 0.0]
	var last_pos: Array = []
	var goals := []

	func _init(mm: Match, i: Array[int]) -> void:
		m = mm
		ids = i
		id = i[0]
		team = m.skaters[id].team
		sg = Rink.attack_sign(team)
		for k in ["pass", "pass_ok", "pass_lost", "body", "stick", "deke", "y", "goals", "assists", "stick_loose", "hit", "floored",
				"draw", "draw_lost", "kills", "dead", "steals", "dangle", "kneel", "lost"]:
			c[k] = 0

	func inc(k: String) -> void:
		c[k] = int(c.get(k, 0)) + 1

	func tick() -> void:
		var s := m.skaters[id]
		if m.phase == Match.Phase.PLAY:
			play += Match.DT
			var z := s.pos.z * sg
			third[0 if z < -Rink.BLUE_Z else (2 if z > Rink.BLUE_Z else 1)] += Match.DT
			if s.pos.distance_to(Rink.target_goal(team)) < 6.0:
				near_net += Match.DT
			if m.puck.holder >= 0:
				team_poss[0 if m.skaters[m.puck.holder].team == team else 1] += Match.DT
		if s.has_puck and m.phase == Match.Phase.PLAY:
			held += Match.DT
		elif held > 0.0:
			spans.append(snappedf(held, 0.01))
			held = 0.0
		if wait_pass and m.puck.holder >= 0 and m.puck.holder != id:
			wait_pass = false
			inc("pass_ok" if m.skaters[m.puck.holder].team == team else "pass_lost")
		for e in m.events:
			var who := int(e.get("who", -1))
			match str(e["kind"]):
				"shot":
					if who == id:
						var g := Rink.target_goal(team)
						var near := 99.0
						for o in m.team_skaters(1 - team):
							near = minf(near, o.pos.distance_to(s.pos))
						last = {"x": snappedf(s.pos.x * sg, 0.1), "out": snappedf((g.z - s.pos.z) * sg, 0.1),
							"d": snappedf(Vector3(s.pos.x, 0, s.pos.z).distance_to(g), 0.1), "type": e.get("type", ""), "on": e["on_target"], "near": snappedf(near, 0.1),
							"v": snappedf(m.puck.vel.length(), 0.1), "goal": false, "t": m.clock,
							"rush": snappedf(absf(s.vel.x), 0.1), "set": m.goalie(1 - team).set_t >= 0.3,
							"yy": snappedf(m.puck.vel.y, 0.1), "armed": m.puck.blast >= 0}
						shots.append(last)
					else:
						last = {}
				"goal":
					goals.append([int(e["team"]) == team, m.last_scorer, snappedf(m.clock, 0.1)])
					if m.last_scorer == id and int(e["team"]) == team:
						inc("goals")
						if not last.is_empty():
							last["goal"] = true
					wait_pass = false
				"pass":
					if who == id and not e.get("draw", false):
						inc("pass")
						wait_pass = true
				"draw":
					if who == id:
						inc("draw")
					elif int(e.get("lost", -1)) == id:
						inc("draw_lost")
				"whistle":
					wait_pass = false
				"stick":
					if who == id:
						inc("stick")
				"check":
					if who == id:
						inc("hit")
				"kneel":
					if who == id:
						inc("kneel")
				"dangle":
					if who == id:
						inc("dangle")
		if s.state_t <= Match.DT * 1.01:
			if s.state == Skater.State.DEKE:
				inc("deke")
			elif s.state == Skater.State.CHECK:
				inc("body")
			elif s.state == Skater.State.DOWN:
				inc("floored")
		if s.ability_cd > float(s.get_meta("cd_was", 0.0)) + 0.5:
			inc("y")
		s.set_meta("cd_was", s.ability_cd)

	func result() -> Dictionary:
		if held > 0.0:
			spans.append(snappedf(held, 0.01))
		c["assists"] = m.box.count(id, BoxScore.ASSISTS)
		c["kills"] = m.box.count(id, BoxScore.KILLS)
		c["steals"] = m.box.count(id, BoxScore.STEALS)
		return {"c": c, "spans": spans, "shots": shots, "play": play, "third": third, "near_net": near_net, "poss": team_poss,
			"goal_log": goals, "points": m.box.points(id)}
