extends "res://tools/balance/kit.gd"
## The balance suite: whole 3v3 bot matches, and skating (ticket 243).

const PARTS := {"match": "_part_match_sets", "skate": "_part_skate", "factions": "_part_factions"}
const SINGLE_SEEDS := 8        # matches: seeds a pair of one-class teams (each from both ends)
const MIXED := 560             # ... mixed line-ups (each from both ends)
const ORC_MIXED := 90
const MIRROR := 34             # ... seeds a class and contrast, each from both ends
const OT_MAX := 120.0          # s of overtime before a match counts as a draw (as tools/balance_check.gd)


func _part_match_sets() -> void:
	_part_match(str(args.get("sets", "single,mixed,orc,mirror")).split(","))


## The list of matches: [set, team A (3 classes), team B, A's modes, B's modes, seed]. Each is played from both ends.
func _fixtures(sets: PackedStringArray) -> Array:
	var out: Array = []
	var bot := [BOT, BOT, BOT]
	if "single" in sets:
		for k in reps(SINGLE_SEEDS):
			for i in EIGHT.size():
				for j in range(i + 1, EIGHT.size()):
					out.append(["single", _three(EIGHT[i]), _three(EIGHT[j]), bot, bot, 1000 + k])
	if "mixed" in sets:
		_deal(out, "mixed", reps(MIXED), 12)
	if "orc" in sets:
		# the orc warlord in mixed teams: one on side A each time, the other five dealt from the eight
		var list: Array = []
		_deal(list, "orc", reps(ORC_MIXED), 13)
		for f in list:
			f[1][0] = "orc"
			for x in range(1, 3):
				if f[1][x] == "barbarian":
					f[1][x] = "ranger"     # (one faction a team: an orc's team has no Barbarian)
			out.append(f)
	if "mirror" in sets:
		for k in reps(MIRROR):
			for c in EIGHT:
				if c == "cleric":
					# Clerics silence each other: hers is measured against a team of Danglers, Y off, on and eager.
					for md in [OFF, BOT, EAGER]:
						out.append(["cleric_" + MODE[md], _three(c), _three("dangler"), [md, md, md], bot, 3000 + k])
					continue
				out.append(["bot_v_off", _three(c), _three(c), bot, [OFF, OFF, OFF], 3000 + k])
				out.append(["eager_v_bot", _three(c), _three(c), [EAGER, EAGER, EAGER], bot, 3000 + k])
			out.append(["barb_v_orc", _three("barbarian"), _three("orc"), bot, bot, 3000 + k])
	return out


func _three(c: String) -> Array:
	return [c, c, c]


## Random mixed line-ups dealt from shuffled decks, so every class plays as often as any other.
func _deal(out: Array, set_name: String, n: int, salt: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed0, salt])
	var deck: Array = []
	for g in n:
		var six: Array = []
		while six.size() < 6:
			if deck.is_empty():
				deck = EIGHT.duplicate()
				_shuffle(deck, r)
			six.append(deck.pop_back())
		_shuffle(six, r)
		out.append([set_name, six.slice(0, 3), six.slice(3, 6), [BOT, BOT, BOT], [BOT, BOT, BOT], 5000 + g])


func _shuffle(a: Array, r: RandomNumberGenerator) -> void:
	for k in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, k)
		var x = a[k]
		a[k] = a[j]
		a[j] = x


func _part_match(sets: PackedStringArray) -> void:
	var list := _fixtures(sets)
	for k in list.size():
		if k % chunks != chunk:
			continue
		var f: Array = list[k]
		for end in 2:
			var g := _game(f[1] if end == 0 else f[2], f[2] if end == 0 else f[1], f[3] if end == 0 else f[4],
				f[4] if end == 0 else f[3], hash([seed0, f[5]]) % 1000000, f[0])
			games.append({"set": f[0], "a": f[1], "b": f[2], "end": end, "seed": f[5], "ga": g["score"][end],
				"gb": g["score"][1 - end], "ot": g["ot"], "draw": g["draw"], "sa": g["shots"][end], "sb": g["shots"][1 - end]})


## One whole bot match. Per skater it counts what its class did (key "play|set|class|mode"; "puck_" the ability with the
## puck). out_s: seconds opponents spent down, getting up, out of play or rooted because of its ability.
func _game(a: Array, b: Array, ma: Array, mb: Array, seed_value: int, set_name: String) -> Dictionary:
	var l := [[], []]
	var fac := ["realm", "realm"]
	for t in 2:
		for c in [a, b][t]:
			l[t].append(C[c][0])
			if c == "orc":
				fac[t] = "greenskins"
	var m := Match.new(l, fac, {}, seed_value)
	var cls: Array = a + b
	var modes: Array = ma + mb
	var per: Array = []
	for i in 6:
		per.append({"uses": 0, "puck_uses": 0, "hits": 0, "out_s": 0.0, "loose": 0, "armed_goals": 0, "armed_shots": 0,
			"goals": 0, "shots": 0, "on": 0, "steals": 0, "stolen": 0, "downs": 0, "downed": 0, "checks": 0, "blocks": 0,
			"tips": 0, "pick": 0, "thorns": 0, "silenced": 0, "attracts": 0, "puck_s": 0.0, "dist": 0.0, "play_s": 0.0})
	var armed := -1                 # whose ability is on the shot in flight
	var vict := {}                  # skater put out of the play by an ability -> whose
	var ot_t := 0.0
	var draw := false
	var ticks := 0
	while m.phase != Match.Phase.OVER:
		var playing := m.phase == Match.Phase.PLAY
		if m.overtime and playing:
			ot_t += Match.DT
		if ot_t > OT_MAX or ticks > 72000:
			draw = true
			break
		ticks += 1
		var its: Array = []
		for i in m.skaters.size():
			its.append(_think(m, i, modes[i]) if i < 6 else Intent.new())
		var cd := []
		for i in 6:
			cd.append([m.skaters[i].ability_cd, m.skaters[i].has_puck])
		m.step(its)
		for i in 6:
			if cd[i][0] <= 0.0 and m.skaters[i].ability_cd > 1.0 and modes[i] != OFF:
				per[i]["uses"] += 1
				per[i]["puck_uses"] += 1 if cd[i][1] else 0
			if playing:
				per[i]["play_s"] += Match.DT
				per[i]["dist"] += _flat(m.skaters[i].vel).length() * Match.DT
		if playing and m.puck.holder >= 0 and m.puck.holder < 6:
			per[m.puck.holder]["puck_s"] += Match.DT
		for v in vict.keys():
			var o := m.skaters[v]
			if o.out_of_play() or o.tied_up() or o.rooted > 0.0:
				per[vict[v]]["out_s"] += Match.DT if playing else 0.0
			else:
				vict.erase(v)
		for e in m.events:
			var w := int(e.get("who", -1))
			if w < 0 or w > 5:
				continue
			match str(e["kind"]):
				"shot":
					per[w]["shots"] += 1
					per[w]["on"] += 1 if e["on_target"] else 0
					armed = -1
					if e.get("blast", false):
						armed = w
						per[w]["armed_shots"] += 1
				"rocket", "guided":
					armed = w
					per[w]["armed_shots"] += 1
				"sneak":
					if e["hit"]:
						armed = w
						per[w]["armed_shots"] += 1
				"smoke_shot":
					armed = int(e["by"])
					per[armed]["armed_shots"] += 1
				"goal":
					per[w]["goals"] += 1
					if armed >= 0 and m.skaters[armed].team == m.skaters[w].team:
						per[armed]["armed_goals"] += 1
					armed = -1
				"steal":
					per[w]["steals"] += 1
					per[int(e["from"])]["stolen"] += 1
				"check":
					per[w]["checks"] += 1
					if e.get("down", false):
						per[w]["downs"] += 1
						per[int(e["target"])]["downed"] += 1
				"block":
					per[w]["blocks"] += 1
				"tip":
					per[w]["tips"] += 1
				"pickpocket":
					per[w]["pick"] += 1
				"thorns":
					per[w]["thorns"] += 1
				"attract":
					per[w]["attracts"] += 1
				"silenced":
					per[int(e["by"])]["silenced"] += 1
				"head_off":
					if m.skaters[w].ability() == "swing":       # (a smite's kill comes as smite_hit too)
						per[w]["hits"] += 1
						per[w]["loose"] += 1 if e["puck"] else 0
						vict[int(e["target"])] = w
				"arrow_hit":
					per[w]["hits"] += 1
					per[w]["loose"] += 1 if e["puck"] and e["tier"] != "stumble" else 0
					vict[int(e["target"])] = w
				"smite_hit":
					per[w]["hits"] += 1
					per[w]["loose"] += 1 if e["loose"] else 0
					vict[int(e["target"])] = w
				"blast_hit":
					per[w]["hits"] += 1
					vict[int(e["target"])] = w
				"roots":
					for h in e["held"]:
						per[w]["hits"] += 1
						vict[int(h)] = w
				"freeze", "flurry_hit":
					per[w]["hits"] += 1
					per[w]["loose"] += 1 if int(e["from"]) >= 0 else 0
	for i in 6:
		for x in per[i]:
			add("play|%s|%s|%s" % [set_name, cls[i], MODE[modes[i]]], x, float(per[i][x]))
	return {"score": [m.score[0], m.score[1]], "ot": m.overtime, "draw": draw,
		"shots": [m.stats["shots"][0], m.stats["shots"][1]]}


## The factions are looks only, the heavy aside: the same minute of play with them swapped comes out the same, every
## position every tick.
func _part_factions() -> void:
	for c in EIGHT:
		for k in reps(2):
			if k % chunks != chunk:
				continue
			var sig := []
			for fac in [["realm", "greenskins"], ["greenskins", "realm"]]:
				var role: String = C[c][0]
				var m := Match.new([[role, "medium", "light"], ["medium", role, "light"]], fac, {}, 70 + k)
				m.clock = 60.0
				var x := 0.0
				for i in 6000:
					if m.phase == Match.Phase.OVER:
						break
					var its: Array = []
					for j in m.skaters.size():
						its.append(Bot.think(m, j))
					m.step(its)
					for s in m.skaters:
						x += s.pos.x * 1.37 + s.pos.z * 0.71
				sig.append(x)
			add("factions|%s" % c, "same", b01(sig[0] == sig[1]))


# --- Skating ---

## Numbers, not chances: one run each, the same every time. "puck": with the puck; "y": the Monk's burst, the penguin.
func _part_skate() -> void:
	if chunk != 0:
		return
	var up := Intent.new()
	up.move = Vector3(0, 0, 1)
	for c in TEN:
		for form in ["plain", "y"]:
			if form == "y" and not c in ["monk", "druid"]:
				continue
			for puck in [false, true]:
				if form == "y" and not puck:
					continue
				var key := "skate|%s|%s|%s" % [c, "puck" if puck else "free", form]
				for job in [["to_8", 8.0], ["m10", 10.0], ["m25", 25.0], ["end_to_end", Rink.GOAL_Z * 2.0]]:
					var s := _solo(c, puck, form)
					var it := Intent.new()
					it.move = Vector3(0, 0, 1)
					it.sprint = true
					var t := 0.0
					while t < 20.0:
						_glide(s, it)
						t += Match.DT
						if (job[0] == "to_8" and s.vel.length() >= 8.0) or (job[0] != "to_8" and s.pos.z >= job[1]):
							break
					add(key, job[0], t)
				var s2 := _cruise(c, puck, form, up)
				add(key, "cruise", s2.vel.length())
				# Turn back: going at its top speed, the stick pulled straight back: s until it does 6 m/s the other way.
				var it3 := Intent.new()
				it3.move = Vector3(0, 0, -1)
				var t3 := 0.0
				while t3 < 8.0 and s2.vel.z > -6.0:
					_glide(s2, it3)
					t3 += Match.DT
				add(key, "turn_back", t3)
				# A right angle at its top speed: s until it goes within 10 degrees of the new way.
				var s4 := _cruise(c, puck, form, up)
				var it4 := Intent.new()
				it4.move = Vector3(1, 0, 0)
				var t4 := 0.0
				while t4 < 8.0 and s4.vel.normalized().dot(it4.move) < cos(deg_to_rad(10.0)):
					_glide(s4, it4)
					t4 += Match.DT
				add(key, "corner", t4)


## A skater at its top speed (not sprinting), the burst or the penguin still fresh.
func _cruise(c: String, puck: bool, form: String, up: Intent) -> Skater:
	var s := _solo(c, puck, form)
	for i in 300:
		_glide(s, up)
		if form == "y" and c == "monk":
			s.burst_t = 0.0
		elif form == "y":
			s.penguin_t = Match.PENGUIN_TIME
	return s


func _solo(c: String, puck: bool, form: String) -> Skater:
	var s := Skater.new()
	s.role = C[c][0]
	s.look = "%s_%s" % [C[c][1], s.role]
	s.state = Skater.State.SKATE
	s.has_puck = puck
	if form == "y" and c == "monk":
		s.burst_t = 0.0
	elif form == "y":
		s.penguin_t = Match.PENGUIN_TIME
	return s


func _glide(s: Skater, it: Intent) -> void:
	s.skate(it, Match.DT, [])
	s.pos += s.vel * Match.DT
	if s.burst_t >= 0.0:
		s.burst_t = s.burst_t + Match.DT if s.burst_t + Match.DT < Match.MONK_BURST_TIME else -1.0
	if s.penguin_t > 0.0:
		s.penguin_t = maxf(s.penguin_t - Match.DT, 0.0)
