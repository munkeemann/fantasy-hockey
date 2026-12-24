extends "res://tools/balance/kit.gd"
## The balance suite: what each ability wins, on and off (ticket 243): one on one, two on two, loose pucks.

const PARTS := {"duel": "_part_duel", "twos": "_part_twos", "loose": "_part_loose", "uses": "_part_uses"}
const DUELS := 36              # an attacker, a defender and a mode
const TWOS := 100              # a class, a side and a mode (by hand only: a use is too rare in it, see USES)
const LOOSE := 300


## A rush by team `att`, bots playing it, with goalies: {goal, shot, on, lost (the defenders got it), uses}.
func _rush(m: Match, att: int, modes: Dictionary, most: int) -> Dictionary:
	var r := {"goal": false, "shot": false, "on": false, "lost": false, "uses": {}}
	var held := 0
	for i in most:
		var its := _none(m)
		for id in modes:
			its[id] = _think(m, id, modes[id])
		var cd := {}
		for id in modes:
			cd[id] = m.skaters[id].ability_cd
		_step(m, its)
		for id in modes:
			if cd[id] <= 0.0 and m.skaters[id].ability_cd > 1.0 and modes[id] != OFF:
				r["uses"][id] = int(r["uses"].get(id, 0)) + 1
		for e in m.events:
			if e["kind"] == "shot" and m.skaters[int(e["who"])].team == att:
				r["shot"] = true
				r["on"] = r["on"] or bool(e["on_target"])
			elif e["kind"] == "goal":
				r["goal"] = int(e["team"]) == att
		if m.phase != Match.Phase.PLAY:
			break
		if m.puck.holder >= 0 and m.skaters[m.puck.holder].team != att:
			held += 1
			if held >= 15 or m.skaters[m.puck.holder].is_goalie():
				r["lost"] = true
				break
		else:
			held = 0
	return r


## Places a rush for team `att`: the first of `who` has the puck near centre ice going forward, the defenders between
## him and their net.
func _rush_start(m: Match, att: int, who: Array, foes: Array) -> void:
	var sg := Rink.attack_sign(att)
	var x0 := rr.randf_range(-7.0, 7.0)
	var away := 1.0 if x0 < 0.0 else -1.0
	for j in who.size():
		var s := m.skaters[who[j]]
		s.pos = Vector3(x0 + 9.0 * away * j, 0.0, (-2.0 + rr.randf_range(-1.5, 1.5)) * sg)
		s.facing = 0.0 if sg > 0.0 else PI
		s.vel = Vector3(0.0, 0.0, 6.0 * sg)
	for j in foes.size():
		var f := m.skaters[foes[j]]
		f.pos = Vector3(x0 * 0.6 + rr.randf_range(-2.0, 2.0) + 6.0 * away * j, 0.0, rr.randf_range(8.0, 12.0) * sg)
		f.facing = PI if sg > 0.0 else 0.0
	m.give_puck(m.skaters[who[0]])


func _part_duel() -> void:
	for k in reps(DUELS):
		for a in RANKED:
			for d in RANKED:
				if not (wants(a) or wants(d)):
					continue
				for mode in [OFF, BOT]:
					if not mine(k, 9):
						continue
					var m := _mk([a, "sniper", "sniper"], [d, "sniper", "sniper"], [1, 2, 4, 5])
					_rush_start(m, 0, [0], [3])
					var r := _rush(m, 0, {0: mode, 3: mode}, 600)
					for x in ["goal", "shot", "on", "lost"]:
						add("duel|%s|%s|%s" % [a, d, MODE[mode]], x, b01(r[x]))
					if mode != OFF:
						add("duel|%s|%s|%s" % [a, d, MODE[mode]], "uses_att", float(r["uses"].get(0, 0)))
						add("duel|%s|%s|%s" % [a, d, MODE[mode]], "uses_def", float(r["uses"].get(3, 0)))


## Class `c` and a Sniper against two Snipers, with goalies: `c`'s pair on the rush ("attack": c starts with the puck half
## the time) or stopping one ("defend").
func _part_twos() -> void:
	for k in reps(TWOS):
		for c in RANKED:
			for mode in [OFF, BOT, EAGER]:
				if not wants(c) or mode != OFF and not has_y(c):
					continue
				for side in ["attack", "defend"]:
					if not mine(k, 10 if side == "attack" else 11):
						continue
					var m := _mk([c, "sniper", "sniper"], ["sniper", "sniper", "sniper"], [2, 5])
					var pair := [0, 1] if rr.randf() < 0.5 else [1, 0]
					if side == "attack":
						_rush_start(m, 0, pair, [3, 4])
					else:
						_rush_start(m, 1, [3, 4], pair)
					var r := _rush(m, 0 if side == "attack" else 1, {0: mode, 1: OFF, 3: OFF, 4: OFF}, 720)
					var key := "twos|%s|%s|%s" % [c, side, MODE[mode]]
					for x in ["goal", "shot", "on", "lost"]:
						add(key, x, b01(r[x]))
					add(key, "uses", float(r["uses"].get(0, 0)))


## A loose puck between class `c` and a Sniper bot, both the same distance (4 to 8 m) from it: who has it first.
func _part_loose() -> void:
	for k in reps(LOOSE):
		for c in EVERYONE:
			for mode in [OFF, BOT, EAGER]:
				if not wants(c) or mode != OFF and not has_y(c):
					continue
				if not mine(k, 8):
					continue
				var m := _mk([c, "sniper", "sniper"], ["sniper", "sniper", "sniper"], [1, 2, 4, 5])
				m.puck.pos = Vector3(rr.randf_range(-6.0, 6.0), m.puck.rest_y(), rr.randf_range(-8.0, 8.0))
				var pa := rr.randf_range(-PI, PI)
				m.puck.vel = Vector3(sin(pa), 0.0, cos(pa)) * rr.randf_range(0.0, 6.0)
				var d := rr.randf_range(4.0, 8.0)
				for i in [0, 3]:
					var an := rr.randf_range(-PI, PI)
					var s := m.skaters[i]
					s.pos = Rink.keep_in(_flat(m.puck.pos) + Vector3(sin(an), 0.0, cos(an)) * d, 1.0)["pos"]
					_face(s, m.puck.pos)
				var won := 0.5
				for i in 480:
					var its := _none(m)
					its[0] = _think(m, 0, mode)
					its[3] = Bot.think(m, 3)
					_step(m, its)
					if m.puck.holder >= 0:
						won = 1.0 if m.puck.holder == 0 else 0.0
						break
				add("loose|%s|%s" % [c, MODE[mode]], "won", won)


# --- One use at a time ----------------------------------------------------------------------------------------------

## USES: each ability pressed on purpose in a staged moment, against the same moment without it (the same seed, so the
## same spots, speeds, sizes and goalies; the class's body and passive are in both). Two a side with goalies: class c (its
## ability) and a neutral mate against two neutral opponents, light, medium and heavy in turn (Dangler, Sniper, orc).
## Everyone is a bot; c presses Y once, with a bot's aim, never again, and plays on (an armed shot is shot
## when its bot sees the moment). WINDOW s of play from the press, less when a goal, a whistle or the other side's holding
## the puck (OVER) ends the rush.
## Three stages, each the same for every ability in it but for the distance (BANDS): "stop" (an opponent carries at our
## net, c off the puck), "help" (the mate carries at theirs), "carry" (c carries at theirs). And one for the blink off the
## puck: "loose" (a loose puck, an opponent nearer to it than c).
## In "help" and "carry" the press is on the first tick; in "stop" the rush runs first (WARM) and the press comes when
## the carrier is in the band and in front, as the bots ask, and no further than a distance drawn from its outer 60%
## (up to WAIT; "used" is how often that came): a press at the cold start missed, in the pilot, far more than the same
## bots' do in play (the swing 9% against 62%, 16 of 26), for the carrier turns at once.
## The swing's and the flurry's fair moment is the bots' own test instead (EAGER: the first tick it is true): the carrier
## alone rarely comes that close, and the swing also takes anyone by a loose puck. So is the ward's: he has to stand in the
## lane as the carrier comes at him or shoots.
## Two bands: "fair" is inside the ability's reach, spread evenly over it, not its best spot; "far" is past it or spoilt
## (a near miss, a worse aim, a worse spot). The numbers are what is drawn:
## - swing (far), smite, breath: m between c and the carrier when the blow lands, both skating on; flurry (far), freeze: to
##   his puck; ward (far): m to the carrier, wherever c stands: too soon, or out of the lane;
## - arrow, roots: m to the carrier now, and "off": rad the aim is off at most;
## - shield: m from the carrier to the checker coming at him; smoke: m from the carrier to the net;
## - holy_light, mirrors, blast: m from c to the defender coming / ahead / in his lane (blast, far: beside the lane);
## - rocket, guided, penguin, burst: m from c to the net (burst, far: a defender ahead);
## - sneak (the wrap-around, #283): m across the rink from c to the post he wraps it round, behind the net;
## - fire_puck: m from c to the net; storm, blink: m from c to the defender coming (blink, far: with nobody near yet);
## - chord: m from c to the mate who carries (past his plain song's reach; far, past the chord's too);
## - blink_loose: m from c to the loose puck (the opponent is 60 to 95% as far).
## "hit" is the ability doing its work: for one that only starts something (the burst, the penguin, the blink) that it did,
## for an armed shot or pass that it left that way, for the ward a puck off it, for the chord that it lifted the mate.
const WINDOW := 6.0
const WARM := 20               # ticks a rush at our net runs before a press: the carrier is skating his own way by then
const WAIT := 240              # ... and the latest the moment may come (else the rep has no use)
const OVER := 90               # ticks the defending side has had the puck: the rush is over, if 3 s are up and nobody is down
const USES := 300              # an ability and band "fair"; "far" plays every fourth of them
const MORE := {"swing": 4, "flurry": 4, "smite": 2, "freeze": 2, "arrow": 2, "roots": 2, "breath": 2, "ward": 4}      # x USES: the moment comes in some only
const BOTS_OWN := ["swing", "flurry", "ward"]
const KIT_NAME := {"blink_loose": "blink"}      # BANDS' name -> the game's, where they differ (Kits.cooldown)
# The flurry's "far" press: the carrier's puck no more than this off the way he faces (the jabs sweep the half circle in
# front, Match.FLURRY_SWEEPS; the bots themselves have no cone since #333: Bot.flurry_meets).
const FLURRY_CONE := PI * 0.5
const SIZES := ["dangler", "sniper", "orc"]
const SIZE_NAMES := ["light", "medium", "heavy"]
const BANDS := {
	"swing": ["barbarian", "stop", 0.55, [0.5, 1.9], [1.9, 3.0]],
	"smite": ["paladin", "stop", 0.4, [0.5, 4.5], [4.5, 6.5]],
	"flurry": ["monk", "stop", 0.25, [0.8, 1.9], [1.9, 3.2]],
	"freeze": ["sorcerer", "stop", 0.0, [1.2, 4.0], [4.0, 6.0]],
	"arrow": ["ranger", "stop", 0.0, [5.0, 20.0], [5.0, 28.0], 0.06],
	"roots": ["druid", "stop", 0.0, [1.5, 12.0], [1.5, 14.0], 0.2],
	"smoke": ["rogue", "help", 0.0, [5.0, 16.0], [16.0, 22.0]],
	"shield": ["cleric", "help", 0.0, [1.5, 3.5], [3.5, 8.0]],
	"blast": ["barbarian", "carry", 0.0, [2.5, 7.0], [2.5, 7.0]],
	"holy_light": ["paladin", "carry", 0.0, [1.5, 3.5], [3.5, 8.0]],
	"burst": ["monk", "carry", 0.0, [14.0, 40.0], [14.0, 40.0]],
	"rocket": ["ranger", "carry", 0.0, [18.0, 32.0], [9.0, 18.0]],
	"penguin": ["druid", "carry", 0.0, [8.0, 21.0], [21.0, 35.0]],
	"mirrors": ["sorcerer", "carry", 0.0, [2.0, 5.0], [5.0, 9.0]],
	"sneak": ["rogue", "carry", 0.0, [2.0, 6.0], [0.5, 2.0]],
	"guided": ["cleric", "carry", 0.0, [7.0, 20.0], [20.0, 28.0]],
	"breath": ["dragon", "stop", DragonKnight.BREATH_HIT, [0.5, DragonKnight.BREATH_LEN], [DragonKnight.BREATH_LEN, DragonKnight.BREATH_LEN + 2.0]],
	"fire_puck": ["dragon", "carry", 0.0, [6.0, 16.0], [16.0, 26.0]],
	"ward": ["bulwark", "stop", 0.0, [1.5, 12.0], [6.0, 16.0]],
	"storm": ["bulwark", "carry", 0.0, [1.5, 5.0], [Bulwark.STORM_R + 1.0, 12.0]],
	"blink": ["riftweaver", "carry", 0.0, [1.5, 3.5], [5.0, 9.0]],
	"blink_loose": ["riftweaver", "loose", 0.0, [2.5, 5.0], [5.0, 8.0]],
	"chord": ["bard", "help", 0.0, [Bard.INSPIRE_R, Bard.INSPIRE_R + Bard.CHORD_R], [Bard.INSPIRE_R + Bard.CHORD_R, 14.0]],
}


func _part_uses() -> void:
	for k in reps(USES) * 4:
		for ab in BANDS:
			if not wants(BANDS[ab][0]) or str(args.get("ability", ab)) != ab:
				continue
			if k >= reps(USES) * int(MORE.get(ab, 1)):
				continue
			for far in [false, true]:
				if far and (k % 4 != 0 or ab == "freeze"):     # (the freeze out of reach: no cast, no cooldown spent)
					continue
				if not mine(k, 13 if far else 12):
					continue
				_use(k, ab, far)


func _use(k: int, ab: String, far: bool) -> void:
	var b: Array = BANDS[ab]
	var size := (k / 4 if far else k) % 3
	var seed_was := rr.state
	var on := _use_arm(ab, far, size, true)
	var key := "uses|%s|%s|%s" % [b[0], ab, "far" if far else "fair"]
	add(key, "used", b01(on["used"]))
	if not on["used"]:
		return      # (no such moment came in this rush)
	rr.state = seed_was
	var off := _use_arm(ab, far, size, false)
	add(key, "hit", b01(on["hit"]))
	for x in ["gf", "ga", "puck"]:
		add(key, "on_" + x, float(on[x]))
		add(key, "off_" + x, float(off[x]))
	var net: float = (on["gf"] - on["ga"]) - (off["gf"] - off["ga"])
	add(key, "d_net", net)
	for x in ["gf", "ga", "puck", "out", "held"]:
		add(key, "d_" + x, on[x] - off[x])
	# (the two abilities of a December class don't share one wait's length: its own)
	var wait := Kits.cooldown(str(KIT_NAME.get(ab, ab)))
	var a_min := 60.0 / (wait if wait > 0.0 else Match.ability_cooldown(str(Skater.ABILITIES["realm_" + str(C[b[0]][0])])))
	add(key, "min_net", net * a_min)
	add(key, "min_puck", (on["puck"] - off["puck"]) * a_min)
	add(key, "min_out", (on["out"] - off["out"]) * a_min)
	var sk := "usesize|%s|%s|%s|%s" % [b[0], ab, "far" if far else "fair", SIZE_NAMES[size]]
	add(sk, "hit", b01(on["hit"]))
	add(sk, "d_net", net)
	add(sk, "d_puck", on["puck"] - off["puck"])
	add(sk, "d_out", on["out"] - off["out"])
	if on["hit"] and on["whole"]:     # (not one cut short by a goal, a whistle or the window's end)
		add(sk, "first_out", on["first_out"])
		add(sk, "first_held", on["first_held"])


## One play of it: {used, hit, gf, ga (a goal for, against), puck (1: ours 3 s on; a goal for counts as ours, against as
## theirs), out, held (s the two opponents spent down, getting up, pinned or out of play; held by roots), first_out,
## first_held: the one hit, without a break from the hit}.
func _use_arm(ab: String, far: bool, size: int, press: bool) -> Dictionary:
	var b: Array = BANDS[ab]
	var foe: String = SIZES[size]
	var m := _mk([b[0], "sniper", "sniper"], [foe, foe, foe], [2, 5])
	var stage: String = b[1]
	var it0 := _stage(m, ab, b, far, foe)
	var r := {"used": false, "hit": false, "gf": 0.0, "ga": 0.0, "puck": 0.0, "out": 0.0, "held": 0.0,
		"first_out": 0.0, "first_held": 0.0}
	var s := m.skaters[0]
	var start := 0 if stage != "stop" else 1      # the side on the rush
	var ours := 1.0 if start == 0 else 0.0
	if stage == "loose":
		ours = 0.5
	var lost := 0                 # ticks the other side has had it
	var struck := -1              # whom it hit, for first_*
	var counting := true
	var most := roundi(WINDOW / Match.DT)
	var at3 := roundi(3.0 / Match.DT)
	var i := -1                   # ticks since the press; before it, the rush runs on just the same in both arms
	for tick in most + WAIT:
		var its := _none(m)
		for j in [0, 1, 3, 4]:
			its[j] = _think(m, j, OFF)
		if i < 0 and stage == "stop":
			if tick >= WARM and ab in BOTS_OWN and not far:
				s.ability_cd = 0.0
				var want := _think(m, 0, EAGER)
				it0 = want if want.ability and not s.has_puck else null
				s.ability_cd = 99.0
			else:
				it0 = _moment(m, ab, b, far) if tick >= WARM else null
			if it0 == null and tick >= WAIT:
				return r
		if i >= 0 or it0 != null:
			i += 1
		if i == 0 and press:
			it0.ability = true
			s.ability_cd = 0.0
			its[0] = it0
		_step(m, its)
		if i == 0 and press:
			r["used"] = s.ability_cd > 1.0
		if i < 0:
			if m.phase != Match.Phase.PLAY:
				return r
			continue
		for e in m.events:
			if str(e["kind"]) == "goal":
				r["gf" if int(e["team"]) == 0 else "ga"] = 1.0
				ours = 1.0 if int(e["team"]) == 0 else 0.0
			var h := _hit_of(ab, e)
			if h > -2 and press and not r["hit"]:
				r["hit"] = true
				struck = h
		if press and not r["hit"] and _worked(ab, m):
			r["hit"] = true
		if m.puck.holder >= 0:
			ours = 1.0 if m.skaters[m.puck.holder].team == 0 else 0.0
			lost = lost + 1 if m.skaters[m.puck.holder].team != start else 0
		if i <= at3:
			r["puck"] = ours
		var busy := false
		for j in [3, 4]:
			var o := m.skaters[j]
			if _gone(o):
				r["out"] += Match.DT
			busy = busy or _gone(o) or o.rooted > 0.0
			if o.rooted > 0.0:
				r["held"] += Match.DT
		if struck >= 3 and counting:
			var o := m.skaters[struck]
			if _gone(o):
				r["first_out"] += Match.DT
			elif o.rooted > 0.0:
				r["first_held"] += Match.DT
			else:
				counting = false
		if m.phase != Match.Phase.PLAY or i >= most - 1 or (i > at3 and lost > OVER and not busy):
			break
	r["whole"] = not counting
	return r


## Whether ability `ab` of skater 0 has done its job by now, for those that send no event of it.
func _worked(ab: String, m: Match) -> bool:
	match ab:
		"fire_puck":
			return int(m.stats["fire_shots"][0]) > 0
		"storm":
			return int(m.stats["chills"][0]) > 0
		"chord":
			return m.skaters[1].inspire > Bard.INSPIRE_K + 0.001
	return false


func _gone(o: Skater) -> bool:
	return o.out_of_play() or o.state in [Skater.State.DOWN, Skater.State.GETUP, Skater.State.PINNED]


## Whether event `e` is ability `ab` of skater 0 doing its work: -2 no, else whom it did it to (-1: nobody to name).
func _hit_of(ab: String, e: Dictionary) -> int:
	var kind := str(e["kind"])
	if ab in ["holy_light", "shield"]:
		# a blow shrugged off: a "holy_block", or a check that bounces
		var on := 0 if ab == "holy_light" else 1
		if kind == "holy_block" and int(e["who"]) == on:
			return -1
		return -1 if kind == "check" and str(e.get("tier", "")) == "holy" and int(e["target"]) == on else -2
	if ab == "smoke":
		return -1 if kind == "smoke_shot" and int(e["by"]) == 0 else -2
	if int(e.get("who", -1)) != 0:
		return -2
	match ab:
		"swing":
			return int(e["target"]) if kind == "head_off" else -2
		"smite":
			return int(e["target"]) if kind == "smite_hit" else -2
		"arrow":
			return int(e["target"]) if kind == "arrow_hit" else -2
		"blast":
			return int(e["target"]) if kind == "blast_hit" else -2
		"freeze":
			return -1 if kind == "freeze" and int(e["from"]) >= 3 else -2
		"flurry":
			return -1 if kind == "flurry_hit" and int(e["from"]) >= 3 else -2
		"roots":
			return int(e["held"][0]) if kind == "roots" and not e["held"].is_empty() else -2
		"rocket":
			return -1 if kind == "rocket" else -2
		"guided":
			return -1 if kind == "guided" else -2
		"sneak":
			return -1 if kind == "wrap_shot" else -2
		"mirrors":
			return -1 if kind == "mirror_pop" else -2
		"breath":
			return int(e["target"]) if kind == "breath_hit" else -2
		"ward":
			return -1 if kind == "ward_hit" else -2
		"blink", "blink_loose":
			return -1 if kind == "blink" else -2
		"penguin", "burst":
			return -1 if kind in ["shift", "penguin", "monk_burst"] else -2
	return -2


## Sets the moment and returns c's intent for the press (its aim).
func _stage(m: Match, ab: String, b: Array, far: bool, foe_is: String) -> Intent:
	var it := Intent.new()
	var s := m.skaters[0]
	var mate := m.skaters[1]
	var foe := m.skaters[3]
	var foe2 := m.skaters[4]
	var lo: float = b[4 if far else 3][0]
	var hi: float = b[4 if far else 3][1]
	if b[1] == "stop":
		var net := Rink.own_goal(0)
		# the same rushes for all six: the carrier 12 to 26 m out at speed, c 4 to 12 m from him on our side of him
		foe.pos = _out_from(net, 1.0, rr.randf_range(12.0, 26.0))
		_go(foe, net, rr.randf_range(0.6, 1.0) * _top(foe_is) * Skater.PUCK_SLOW)
		for n in 50:
			var an := rr.randf_range(-1.4, 1.4)
			s.pos = foe.pos + foe.forward().rotated(Vector3.UP, an) * rr.randf_range(4.0, 12.0)
			if Rink.board_sd(s.pos) < -1.0 and s.pos.distance_to(net) > 4.0 and s.pos.z > net.z + 2.0:
				break
		_go(s, foe.pos, rr.randf_range(0.0, 4.0))
		mate.pos = net.lerp(foe.pos, 0.45) + Vector3(rr.randf_range(-3.0, 3.0), 0.0, 0.0)
		_face(mate, foe.pos)
		var away := 1.0 if foe.pos.x < 0.0 else -1.0
		foe2.pos = _in(foe.pos + Vector3(away * rr.randf_range(5.0, 8.0), 0.0, rr.randf_range(-3.0, 3.0)))
		_go(foe2, net, 5.0)
		_apart(m)
		_give(m, foe)
		m.set_meta("from", lerpf(lo, hi, rr.randf_range(0.4, 1.0)))
		m.set_meta("aim_off", rr.randf_range(-1.0, 1.0) * (float(b[5]) if far and b.size() > 5 else 0.0))
		return it
	if b[1] == "loose":
		# a loose puck in the open, sliding or not; c `lo` to `hi` m off it, a defender nearer, the two others further back
		m.puck.pos = Vector3(rr.randf_range(-8.0, 8.0), m.puck.rest_y(), rr.randf_range(-16.0, 16.0))
		var pa := rr.randf_range(-PI, PI)
		m.puck.vel = Vector3(sin(pa), 0.0, cos(pa)) * rr.randf_range(0.0, 5.0)
		var pk := _flat(m.puck.pos)
		var from := rr.randf_range(lo, hi)
		var an := rr.randf_range(-PI, PI)
		s.pos = _in(pk + Vector3(sin(an), 0.0, cos(an)) * from)
		var bn := an + rr.randf_range(0.8, TAU - 0.8)      # (not on top of each other)
		foe.pos = _in(pk + Vector3(sin(bn), 0.0, cos(bn)) * from * rr.randf_range(0.6, 0.95))
		_go(s, pk, rr.randf_range(0.0, 6.0))
		_go(foe, pk, rr.randf_range(0.0, 6.0))
		mate.pos = _in(pk + Vector3(rr.randf_range(-6.0, 6.0), 0.0, -12.0))
		foe2.pos = _in(pk + Vector3(rr.randf_range(-6.0, 6.0), 0.0, 12.0))
		_go(mate, pk, 3.0)
		_go(foe2, pk, 3.0)
		_apart(m)
		it.move = _flat(pk - s.pos).normalized()
		return it
	# attacking: `c0` carries; the first defender's place is the ability's, the second's the same for all
	var goal := Rink.target_goal(0)
	var c0 := mate if b[1] == "help" else s
	var other := s if b[1] == "help" else mate
	var by_net := ab in ["smoke", "rocket", "guided", "sneak", "penguin", "burst", "fire_puck"]
	var out := rr.randf_range(lo, hi) if by_net else (rr.randf_range(8.0, 15.0) if ab == "blast" else rr.randf_range(10.0, 28.0))
	c0.pos = _out_from(goal, -1.0, out)
	_go(c0, goal, rr.randf_range(0.6, 1.0) * _top(b[0] if c0 == s else "sniper") * Skater.PUCK_SLOW)
	var way := (goal - c0.pos).normalized()
	var across := Vector3(way.z, 0.0, -way.x)
	var sd := 1.0 if c0.pos.x < 0.0 else -1.0       # (toward the middle)
	if across.x * sd < 0.0:
		across = -across
	if ab in ["blast", "holy_light", "mirrors", "shield", "storm", "blink"]:
		var d := rr.randf_range(lo, hi)
		var beside := rr.randf_range(1.2, 3.0) if ab == "blast" and far else rr.randf_range(-0.6, 0.6)
		foe.pos = c0.pos + way * d + across * beside
		_go(foe, c0.pos, rr.randf_range(1.0, 5.0))
	elif ab == "burst" and not far:
		foe.pos = c0.pos - way * rr.randf_range(2.0, 5.0) + across * rr.randf_range(-2.0, 2.0)
		_go(foe, c0.pos, c0.vel.length())
	else:
		foe.pos = c0.pos + way * clampf(out * 0.4, 2.5, 8.0) + across * rr.randf_range(1.6, 4.0)
		_go(foe, c0.pos, rr.randf_range(0.0, 3.0))
	if ab == "sneak":
		# the wrap-around (#283): behind the net, skating across toward a post
		var to_post := 1.0 if rr.randf() < 0.5 else -1.0
		c0.pos = goal + Vector3(to_post * (Rink.NET_W * 0.5 - out), 0.0, rr.randf_range(Wraparound.LANE, 2.8))
		_go(c0, c0.pos + Vector3(to_post * 5.0, 0.0, 0.0), rr.randf_range(4.0, 9.0))
	other.pos = _in(c0.pos + across * rr.randf_range(5.0, 9.0) - way * rr.randf_range(0.0, 3.0))
	if ab == "chord":
		other.pos = _in(c0.pos + (other.pos - c0.pos).normalized() * rr.randf_range(lo, hi))
	_go(other, goal, 5.0)
	if ab == "burst" and not far:
		foe2.pos = _in(other.pos - way * 4.0)
	else:
		foe2.pos = _in(other.pos + way * rr.randf_range(2.0, 5.0))
	_go(foe2, other.pos, 2.0)
	_apart(m)
	_give(m, c0)
	c0.had_t = 0.5
	it.move = way
	if ab == "shield":
		it.target = c0.pos
	elif ab == "smoke":
		it.target = goal - (goal - c0.pos).normalized() * 3.5
	elif ab == "mirrors":
		it.move = [way, across, -across][rr.randi() % 3]
	elif ab == "blink":       # past him, on the side away from him, as the bots do
		var beside := across * signf(across.dot(c0.pos - foe.pos) + 0.001)
		it.move = (way + beside * 0.6).normalized()
	return it


## A rush at our net, now: c's press (its aim, as the bots') if the carrier is as far off as the band says, else null.
func _moment(m: Match, ab: String, b: Array, far: bool) -> Intent:
	var s := m.skaters[0]
	var foe := m.skaters[3]
	if not s.can_act() or m.puck.holder != 3 or not foe.can_act():
		return null
	var lead: float = b[2]
	var at := m.puck.pos if ab in ["freeze", "flurry"] else foe.pos
	var now := _flat(at - s.pos)
	var gap := now + foe.vel * lead - s.vel * lead * 0.6     # (c slows through the move: Bot.SWING_LEAD's 0.6)
	var band: Array = b[4 if far else 3]
	if gap.length() < float(band[0]) or gap.length() > float(m.get_meta("from")):
		return null
	var turn := absf(s.forward().signed_angle_to(now, Vector3.UP))
	if ab == "swing" and (now.length() > Match.SWING_REACH + 1.5 or gap.dot(s.forward()) < 0.0):
		return null
	if (ab == "flurry" and turn > FLURRY_CONE) or (ab == "arrow" and turn > Bot.ARROW_CONE):
		return null
	var it := Intent.new()
	it.move = gap.normalized()
	var off := float(m.get_meta("aim_off"))
	if ab == "arrow":
		var to := now + foe.vel * (Match.BOW_LOOSE + now.length() / Match.ARROW_SPEED)
		it.target = s.pos + to.rotated(Vector3.UP, off) + Vector3(0.0, Match.body_h(foe) * 0.55, 0.0)
	elif ab == "roots":
		it.target = s.pos + now.rotated(Vector3.UP, off)
	elif ab == "breath":
		it.target = s.pos + gap
	return it


## A spot `d` m out from `net` (`sg`: the way out, +1 or -1 in z), within 50 degrees of straight in front.
func _out_from(net: Vector3, sg: float, d: float) -> Vector3:
	var an := rr.randf_range(-0.87, 0.87)
	var p := net + Vector3(sin(an) * d, 0.0, cos(an) * d * sg)
	p.x = clampf(p.x, -11.0, 11.0)
	return p


## The puck on his stick now (give_puck alone leaves it where it was until the next tick: out of the freeze's reach).
func _give(m: Match, s: Skater) -> void:
	m.give_puck(s)
	m.puck.pos = m.blade_spot(s)


func _go(s: Skater, to: Vector3, v: float) -> void:
	_face(s, to)
	s.vel = s.forward() * v


func _in(p: Vector3) -> Vector3:
	var q: Vector3 = Rink.keep_in(p, 1.0)["pos"]
	q.z = clampf(q.z, -Rink.GOAL_Z + 2.5, Rink.GOAL_Z - 2.5)
	return q


## The two others step back from anyone they would start on top of (c and the carrier stay where they were put).
func _apart(m: Match) -> void:
	for j in [1, 4, 3, 0]:
		for i in [0, 3, 1, 4]:
			if i == j or (j in [0, 3] and i in [0, 3]):
				continue
			var d := m.skaters[j].pos - m.skaters[i].pos
			if d.length() < 1.2 and j in [1, 4]:
				m.skaters[j].pos = _in(m.skaters[i].pos + (d.normalized() if d.length() > 0.1 else Vector3.RIGHT) * 1.6)
