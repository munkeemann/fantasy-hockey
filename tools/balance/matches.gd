extends "res://tools/balance/kit.gd"
## The balance suite: whole 3v3 bot matches, and skating (ticket 243).
##
## THE SETS (part match; every line-up is played from both ends with one seed, so the ends cancel):
## - single: a team of one class against a team of another, all 28 pairs. Three of a kind each side, so it's the most
##   sensitive a game, but it measures three of a class together, not one among others;
## - mixed: half with six different classes (ABC v DEF), half with doubles (AAB v CCD). _deal picks the line-ups so that
##   each class plays, plays beside and plays against every other about equally often;
##   (the ranking, `fit` in tools/balance_suite.py, uses these two sets and nothing else)
## - orc: the orc warlord and two others (never a Barbarian: one faction a team) against three of the eight;
## - mirror: a class against itself, with its Y on against off (bot_v_off) and eager against on (eager_v_bot). Clerics
##   silence each other, so hers are against three Danglers, who have no Y (cleric_off, cleric_bot, cleric_eager: take
##   one from the other; twice the seeds, because a difference of two sets is noisier). And barb_v_orc;
## - single_new, mixed_new, mirror_new (#447): the same for the December classes (NEW), beside the old sets so that these
##   stay the matches they were: each new class against the eight and the other new ones; line-ups of new and old classes
##   together (six different ones, three of them new, and doubles, two of the four new); and Y on against off (the
##   mirror's names, bot_v_off and eager_v_bot: eager only where a bot throws dice for it, NEW_DICE). `fit` ranks them in a
##   second go, against the same average of the eight, whose own ranking they don't touch;
## - selfplay: not in the run; seeds 1, 2 ... exactly as tools/selfplay.gd --lineup=prd,kcg plays them, to compare.
## Everyone is of the Realm but the orc's team: part `factions` shows that this changes nothing but the heavy.
## A match still level after OT_MAX s of overtime is a draw (half a win); one won in overtime is a win by one goal.

const PARTS := {"match": "_part_match_sets", "skate": "_part_skate", "factions": "_part_factions"}
# How much of each, at --scale=1: 948 matches, about 12 s of one process each. The ranking's two sets get 580 of them: a
# one-class match says three times as much about a class as one with six different classes (its worth counts three
# times over) and doubles 1.7 times, so five rounds of the pairs and 150 mixed line-ups give the ranking about +-3 points
# of win share a skater and can still be told apart from each other. The Ys' 336 can only show a big effect of one class
# (about +-1.3 goals a match for three of it); the drills in abilities.gd are what measures them.
const SINGLE_SEEDS := 5        # seeds a pair of one-class teams (each from both ends)
const MIXED := 150             # mixed line-ups (each from both ends)
const ORC_MIXED := 16
# The December classes' own, 524 more matches: 11 pairs a class and 3 seeds are as many one-class match-ups as an old class
# has (7 and 5), and 100 mixed line-ups put each in about 62, so their win shares are good to about +-4 points (an old one's: 3; `fitcheck`).
const SINGLE_NEW_SEEDS := 3
const MIXED_NEW := 100
const NEW_DICE := ["dragon", "bulwark"]     # the blink and the chord are pressed at once: eager would be the same match
const MIRROR := 8              # seeds a class and contrast, each from both ends
const OT_MAX := 120.0          # s of overtime before a match counts as a draw (as tools/balance_check.gd)
const AFTER := 8.0             # s after a Y in which a goal either way is counted ("use|" keys)
const HELD_AFTER := 2.0        # ... and when it's asked whose puck it is


func _part_match_sets() -> void:
	_part_match(str(args.get("sets", "single,mixed,orc,mirror,single_new,mixed_new,mirror_new")).split(","))


## The list of matches: [set, team A (3 classes), team B, A's modes, B's modes, seed]. Each is played from both ends.
func _fixtures(sets: PackedStringArray) -> Array:
	var out: Array = []
	var bot := [BOT, BOT, BOT]
	var off := [OFF, OFF, OFF]
	var eager := [EAGER, EAGER, EAGER]
	if "single" in sets:
		for k in _few(SINGLE_SEEDS):
			for i in EIGHT.size():
				for j in range(i + 1, EIGHT.size()):
					out.append(["single", _three(EIGHT[i]), _three(EIGHT[j]), bot, bot, k])
	if "mixed" in sets:
		_deal(out, "mixed", reps(MIXED), 12)
	if "orc" in sets:
		_deal(out, "orc", reps(ORC_MIXED), 13)
	if "mirror" in sets:
		for k in _few(MIRROR):
			for c in EIGHT:
				if c == "cleric":
					for twice in 2:
						out.append(["cleric_off", _three(c), _three("dangler"), off, bot, 2 * k + twice])
						out.append(["cleric_bot", _three(c), _three("dangler"), bot, bot, 2 * k + twice])
						out.append(["cleric_eager", _three(c), _three("dangler"), eager, bot, 2 * k + twice])
					continue
				out.append(["bot_v_off", _three(c), _three(c), bot, off, k])
				out.append(["eager_v_bot", _three(c), _three(c), eager, bot, k])
			out.append(["barb_v_orc", _three("barbarian"), _three("orc"), bot, bot, k])
	if "single_new" in sets:
		for k in _few(SINGLE_NEW_SEEDS):
			for i in NEW.size():
				for d in EIGHT + NEW.slice(i + 1):
					out.append(["single_new", _three(NEW[i]), _three(d), bot, bot, k])
	if "mixed_new" in sets:
		_deal(out, "mixed_new", reps(MIXED_NEW), 14)
	if "mirror_new" in sets:
		for k in _few(MIRROR):
			for c in NEW:
				out.append(["bot_v_off", _three(c), _three(c), bot, off, k])
				if c in NEW_DICE:
					out.append(["eager_v_bot", _three(c), _three(c), eager, bot, k])
	for f in out:
		f[5] = hash([seed0, f[0], f[1], f[2], f[5]]) % 1000000000      # every match-up its own seed
	if "selfplay" in sets:
		for k in reps(6):
			out.append(["selfplay", ["paladin", "ranger", "druid"], ["monk", "cleric", "rogue"], bot, bot, 1 + k])
	return out


## reps(), but down to one: a round of these is dozens of matches.
func _few(n: int) -> int:
	return maxi(roundi(n * scale), 1)


func _three(c: String) -> Array:
	return [c, c, c]


## `n` line-ups, balanced: each time the one of 40 random candidates that keeps how often each class has played, played
## beside and played against every other the most even. Mixed: six different classes and doubles in turn, each evened
## out by itself. The places in the line (hand, who takes the draws) are shuffled.
func _deal(out: Array, set_name: String, n: int, salt: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed0, salt])
	var names: Array = RANKED
	var seen := [{}, {}]
	for g in n:
		var shape := g % 2 if set_name != "orc" else 0
		var count: Dictionary = seen[shape]
		var best: Array = []
		var best_cost := INF
		var best_adds := {}
		for t in 40:
			var p: Array = EIGHT.duplicate()
			_shuffle(p, r)
			if set_name == "mixed_new":      # half of them the new classes, anywhere in the two teams
				var fresh: Array = NEW.duplicate()
				_shuffle(fresh, r)
				p = fresh.slice(0, 2) + p.slice(0, 2) if shape == 1 else fresh.slice(0, 3) + p.slice(0, 3)
				_shuffle(p, r)
			var a: Array = p.slice(0, 3)
			var b: Array = p.slice(3, 6)
			if set_name == "orc":
				a[0] = "orc"
				if "barbarian" in a:
					continue
			elif shape == 1:
				a = [p[0], p[0], p[1]]
				b = [p[2], p[2], p[3]]
			var adds := {}
			for i in names.size():
				var ai := a.count(names[i])
				var bi := b.count(names[i])
				if ai + bi == 0:
					continue
				adds["p%d" % i] = (ai + bi) * (ai + bi)
				for j in range(i + 1, names.size()):
					var aj := a.count(names[j])
					var bj := b.count(names[j])
					if aj + bj > 0:
						adds["%s%d_%d" % ["w" if ai * aj + bi * bj > 0 else "v", i, j]] = (ai + bi) * (aj + bj)
			var cost := r.randf() * 0.01
			for x in adds:
				var was := float(count.get(x, 0))
				cost += (was + adds[x]) * (was + adds[x]) - was * was
			if cost < best_cost:
				best_cost = cost
				best = [a, b]
				best_adds = adds
		for x in best_adds:
			count[x] = int(count.get(x, 0)) + int(best_adds[x])
		_shuffle(best[0], r)
		_shuffle(best[1], r)
		out.append([set_name, best[0], best[1], [BOT, BOT, BOT], [BOT, BOT, BOT], g])


func _shuffle(a: Array, r: RandomNumberGenerator) -> void:
	for k in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, k)
		var x = a[k]
		a[k] = a[j]
		a[j] = x


## --list=1: only the line-ups, no play (`fitcheck` in tools/balance_suite.py takes them as the design to test).
func _part_match(sets: PackedStringArray) -> void:
	var list := _fixtures(sets)
	for k in list.size():
		if k % chunks != chunk:
			continue
		var f: Array = list[k]
		if not only.is_empty() and not (f[1] + f[2]).any(wants):
			continue
		for end in 2:
			var row := {"set": f[0], "a": f[1], "b": f[2], "end": end, "seed": f[5]}
			if args.has("list"):
				row.merge({"ga": 0, "gb": 0, "draw": true})
				games.append(row)
				continue
			var g := _game(f[1] if end == 0 else f[2], f[2] if end == 0 else f[1], f[3] if end == 0 else f[4],
				f[4] if end == 0 else f[3], f[5], f[0])
			row.merge({"ga": g["score"][end], "gb": g["score"][1 - end], "ot": g["ot"], "ot_s": g["ot_s"], "draw": g["draw"],
				"sa": g["shots"][end], "sb": g["shots"][1 - end], "saved": g["saved"], "let_in": g["let_in"]})
			games.append(row)


## One whole bot match. Per skater and match it counts what its class did (key "play|set|class|mode"):
## uses, puck_uses: Y spent in all, and with the puck (a press for nothing, silenced say, isn't one);
## armed_shots, armed_goals: shots its ability was on (the blast, the rocket, the guided shot, a wrap-around, the fire puck, any shot read late through its smoke) and those that went in as that shot;
## hits, loose: opponents its Y struck or held (the freeze, the flurry and the ward: pucks; the blast's defenders too), and how often that
## took the puck off a carrier; out_s: s of play those opponents were then down, getting up, pinned, rooted or out;
## shrugs: hits its holy light (the Paladin's own, the Cleric's shield) turned away;
## on: shots on target; downs, downed: knockdowns by body checks; pick, thorns, attracts, tips, silenced: the passives
## (silenced: opponents' presses it blocked. Bots don't press near a Cleric, so it stays near 0);
## puck_s, dist, play_s: s with the puck, m skated, s of play.
## And per Y (key "use|set|class|mode|puck" or "|free", with or without the puck): ours: its team has the puck 2 s later
## (or had it last); goal_for, goal_against: a goal within 8 s.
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
			"tips": 0, "pick": 0, "thorns": 0, "silenced": 0, "attracts": 0, "shrugs": 0, "puck_s": 0.0, "dist": 0.0, "play_s": 0.0})
	var armed: Array = []           # whose abilities are on the shot in flight
	var pend: Array = []            # ... on the one about to be ("smoke_shot" comes just before its "shot")
	var open: Array = []            # Ys spent in the last AFTER s: [key, team, s since, asked whose puck]
	var vict := {}                  # skater put out of the play by an ability -> whose
	var fire := [0, 0]              # fire pucks shot so far, by team (they send no event as they leave)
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
				open.append(["use|%s|%s|%s|%s" % [set_name, cls[i], MODE[modes[i]], "puck" if cd[i][1] else "free"],
					m.skaters[i].team, 0.0, false])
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
		open = _after(m, open, playing)
		for e in m.events:
			var w := int(e.get("who", -1))
			if w < 0 or w > 5:
				continue
			match str(e["kind"]):
				"shot":
					per[w]["shots"] += 1
					per[w]["on"] += 1 if e["on_target"] else 0
					armed = pend
					pend = []
					if e.get("blast", false) or int(m.stats["fire_shots"][m.skaters[w].team]) > fire[m.skaters[w].team]:
						armed.append(w)
						fire[m.skaters[w].team] = int(m.stats["fire_shots"][m.skaters[w].team])
					for x in armed:
						per[x]["armed_shots"] += 1
				"rocket", "guided", "wrap_shot":          # (these come after their "shot")
					armed.append(w)
					per[w]["armed_shots"] += 1
				"smoke_shot":
					pend.append(int(e["by"]))
				"shot_end":
					if e["result"] == "goal":
						for x in armed:
							per[x]["armed_goals"] += 1 if m.skaters[x].team == m.skaters[w].team else 0
					armed = []
				"goal":
					per[w]["goals"] += 1
				"holy_block":
					_shrugged(m, per, w)
				"steal":
					per[w]["steals"] += 1
					per[int(e["from"])]["stolen"] += 1
				"check":
					per[w]["checks"] += 1
					if e["tier"] == "holy":
						_shrugged(m, per, int(e["target"]))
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
				"breath_hit":
					per[w]["hits"] += 1
					per[w]["loose"] += 1 if e["puck"] else 0
					vict[int(e["target"])] = w
				"ward_hit":
					per[w]["hits"] += 1
				"absorb":
					per[w]["blocks"] += 1 if e["shot"] else 0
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
	for u in open:
		_close(m, u, -1)
	return {"score": [m.score[0], m.score[1]], "ot": m.overtime, "ot_s": ot_t, "draw": draw,
		"shots": [m.stats["shots"][0], m.stats["shots"][1]], "saved": m.stats["ot_saved"][0] + m.stats["ot_saved"][1],
		"let_in": m.stats["ot_goals"][0] + m.stats["ot_goals"][1]}


## `who`'s holy light turned a hit away: the Cleric's doing if it's her shield, else his own.
func _shrugged(m: Match, per: Array, who: int) -> void:
	var by := m.skaters[who].shield_by
	if who < 6:
		per[by if by >= 0 else who]["shrugs"] += 1


## The Ys still being watched, a tick on: those whose time is up, or ended by a goal, are counted and go.
func _after(m: Match, open: Array, playing: bool) -> Array:
	var scored := -1
	for e in m.events:
		if e["kind"] == "goal":
			scored = int(e["team"])
	var left: Array = []
	for u in open:
		u[2] += Match.DT if playing else 0.0
		if not u[3] and (u[2] >= HELD_AFTER or scored >= 0):
			u[3] = true
			var h := m.puck.holder
			add(u[0], "ours", b01((m.skaters[h].team if h >= 0 else m.puck.last_team) == u[1]))
		if u[2] >= AFTER or scored >= 0:
			_close(m, u, scored)
		else:
			left.append(u)
	return left


func _close(_m: Match, u: Array, scored: int) -> void:
	add(u[0], "goal_for", b01(scored == u[1]))
	add(u[0], "goal_against", b01(scored == 1 - int(u[1])))


## The factions are looks only, the heavy aside: the same minute of play with them swapped comes out the same, every
## position every tick, the score and every stat. "same" is 1 for every class but one; the Barbarian's must be 0 (swapped he is
## the orc), which shows that the test can see a difference.
func _part_factions() -> void:
	for c in EIGHT + NEW:
		if not wants(c):
			continue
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
				sig.append("%.9f %s %s" % [x, str(m.score), str(m.stats)])
			add("factions|%s" % c, "same", b01(sig[0] == sig[1]))


# --- Skating ---

## Numbers, not chances: one run each, the same every time. "puck": with the puck; "y": the Monk's burst, the penguin (the
## blink is 3 m every 6 s at any speed: nothing to measure).
func _part_skate() -> void:
	if chunk != 0:
		return
	var up := Intent.new()
	up.move = Vector3(0, 0, 1)
	for c in EVERYONE:
		if not wants(c):
			continue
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
