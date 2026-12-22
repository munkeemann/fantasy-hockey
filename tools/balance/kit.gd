extends RefCounted
## The balance suite's shared kit (ticket 243): the classes, the seeds, the counting, setting up a moment of play, the
## bots with their Y off / as they use it / eager, and following a shot. Every part (tools/balance/*.gd) extends it.
##
## THE CONTRACT. A part file has `const PARTS := {"<part>": "<method>"}` (tools/balance_suite.gd lists which file runs
## which part), and each method plays its reps and counts them with add(key, metric, value):
## - for every rep number k that mine(k, salt) says is this chunk's. mine() seeds `rr` from the suite's seed, the salt and
##   k: call it again before each class, so every class gets the same reps. Give each drill its own salt. All of a rep's
##   chance comes from `rr` (the setup) and m.rng (the match's own, seeded from rr by _mk): then a run repeats exactly and
##   doesn't depend on how many chunks it was cut into;
## - reps(N) gives N times --scale (1 the full run, about 0.12 the quick one);
## - skip a class the run didn't ask for: `if not wants(c): continue`, before anything else of its rep;
## - keys are "drill|class|...", a yes/no is b01(x). The runner (tools/balance_suite.py) adds the chunks up and works out
##   Wilson intervals for yes/no metrics and normal ones for the rest;
## - only the game's own code decides what happens (Match.step); the tools never touch scripts/.
##
## ABILITY MODES (Y): OFF (its cooldown never runs out), BOT (as the game's bots use it) and EAGER (the bot's own test for
## a good moment, but pressed the first tick it is true instead of "now and then": the bots' chances a tick are there to
## keep abilities rare, so this is nearer what a person who looks for the moment gets). Passives are always on.
## "orc" is the Greenskins' heavy (the Barbarian's body with no ability and no rebuff); "sniper" (the old `medium`) is the
## drills' one fixed, neutral opponent or teammate (no ability, no passive) and is never ranked.

const C := {"barbarian": ["heavy", "realm"], "paladin": ["paladin", "realm"], "monk": ["monk", "realm"],
	"ranger": ["ranger", "realm"], "druid": ["druid", "realm"], "sorcerer": ["sorcerer", "realm"],
	"cleric": ["cleric", "realm"], "rogue": ["rogue", "realm"], "orc": ["heavy", "greenskins"],
	"sniper": ["medium", "realm"], "dangler": ["light", "realm"], "dragon": ["dragon", "realm"],
	"bulwark": ["bulwark", "realm"], "riftweaver": ["riftweaver", "realm"], "bard": ["bard", "realm"]}
const EIGHT := ["barbarian", "paladin", "monk", "ranger", "druid", "sorcerer", "cleric", "rogue"]
const NINE := ["barbarian", "paladin", "monk", "ranger", "druid", "sorcerer", "cleric", "rogue", "orc"]
const TEN := ["barbarian", "paladin", "monk", "ranger", "druid", "sorcerer", "cleric", "rogue", "orc", "sniper"]
# The December classes (#447). They play beside the others and change nothing for them: each drill's reps are seeded one by
# one, and their matches are sets of their own (matches.gd), so runs saved before them still compare to the last digit.
# Keep it so with the next class: add it here, at the end, never to EIGHT, NINE or TEN.
const NEW := ["dragon", "bulwark", "riftweaver", "bard"]
const RANKED := NINE + NEW     # everyone a drill compares ...
const EVERYONE := TEN + NEW    # ... and with the neutral Sniper

const OFF := 0
const BOT := 1
const EAGER := 2
const MODE := ["off", "bot", "eager"]
const PARK := Vector3(-11.0, 0.0, -31.0)
const AFTER_SAVE := 45         # ticks: a rebound that trickles in within 0.75 s counts

var only: PackedStringArray = []  # --classes=monk,druid: play only the reps these are in (empty: everyone)
var acc := {}                  # {key: {metric: [n, sum, sum of squares]}}
var games: Array = []          # matches: a row each
var args := {}                 # the run's flags
var seed0 := 1
var chunk := 0
var chunks := 1
var scale := 1.0
var rr := RandomNumberGenerator.new()


# --- Counting --------------------------------------------------------------------------------------------------------

func add(key: String, metric: String, v: float) -> void:
	if not acc.has(key):
		acc[key] = {}
	var d: Dictionary = acc[key]
	if not d.has(metric):
		d[metric] = [0, 0.0, 0.0]
	var a: Array = d[metric]
	a[0] += 1
	a[1] += v
	a[2] += v * v


func reps(n: int) -> int:
	return maxi(roundi(n * scale), 2)


## Whether rep `k` is this chunk's; if so the rep's own seed is set. `salt` keeps different drills' reps apart.
func mine(k: int, salt: int) -> bool:
	if k % chunks != chunk:
		return false
	rr.seed = hash([seed0, salt, k])
	return true


## Whether class `c` is asked for (--classes=). A skipped class changes nothing for the others: every class's rep starts
## again from its own seed, so what is played with the filter on is number for number what the full run plays of it.
func wants(c: String) -> bool:
	return only.is_empty() or c in only


## Whether class `c` has a Y at all (asked of the game, so an ability given to the orc is measured without a change here).
func has_y(c: String) -> bool:
	return Skater.ABILITIES.has("%s_%s" % [C[c][1], C[c][0]])


func b01(x: bool) -> float:
	return 1.0 if x else 0.0


# --- Setting up ------------------------------------------------------------------------------------------------------

## A match in play with these three a side (class names), the skaters in `out` parked out of play.
func _mk(a: Array, b: Array, out: Array) -> Match:
	var l := [[], []]
	var fac := ["realm", "realm"]
	for t in 2:
		for c in [a, b][t]:
			l[t].append(C[c][0])
			if c == "orc":
				fac[t] = "greenskins"
	var m := Match.new(l, fac, {}, rr.randi())
	m.phase = Match.Phase.PLAY
	m.clock = 3000.0 + rr.randi_range(0, 900)     # (never runs out in a drill; bots pick high or low by it)
	m.puck = Puck.new()
	for s in m.skaters:
		s.vel = Vector3.ZERO
		s.facing = 0.0 if s.team == 0 else PI
		if s.is_goalie():
			s.state = Skater.State.GOALIE
			s.pos = Rink.own_goal(s.team) + Vector3(0.0, 0.0, 0.8 * Rink.attack_sign(s.team))
		else:
			s.state = Skater.State.SKATE
	m.set_meta("out", out)
	_park(m)
	return m


## Those parked stay out of play (as a skater waiting to respawn: nothing bumps into them, bots don't count them).
func _park(m: Match) -> void:
	for i in m.get_meta("out"):
		var s := m.skaters[i]
		s.state = Skater.State.EXPLODED
		s.state_t = 0.0
		s.vel = Vector3.ZERO
		s.pos = PARK + Vector3(2.0 * i, 0.0, 0.0)


func _none(m: Match) -> Array:
	var a: Array = []
	for i in m.skaters.size():
		a.append(Intent.new())
	return a


func _step(m: Match, its: Array) -> void:
	_park(m)
	m.step(its)


func _face(s: Skater, p: Vector3) -> void:
	s.facing = atan2(p.x - s.pos.x, p.z - s.pos.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _top(c: String) -> float:
	return float(Skater.ROLES[C[c][0]]["top"])


## What skater `i` does this tick: the game's bot, its Y as `mode` says.
func _think(m: Match, i: int, mode: int) -> Intent:
	var s := m.skaters[i]
	if mode == OFF:
		s.ability_cd = 99.0
	var it := Bot.think(m, i)
	if mode == EAGER and not it.ability and s.ability_cd <= 0.0 and s.can_act() and m.phase == Match.Phase.PLAY \
			and m.silencer(s) == null:
		_eager(m, s, it)
	return it


## The bot's own test for each ability, asked again and again until its dice say yes (it stops at once when the moment
## isn't there: then no die is thrown).
func _eager(m: Match, s: Skater, it: Intent) -> void:
	var g := Rink.target_goal(s.team)
	var dist := _flat(g - s.pos).length()
	var depth := (s.pos.z - g.z) * -Rink.attack_sign(s.team)
	var wide := maxf(absf(s.pos.x) - Rink.NET_W * 0.5, 0.0)
	var placed := depth > 1.0 and absf(s.pos.x) < Rink.NET_W * 0.5 + 1.9 + dist * 0.55 and wide < depth * 1.9 + 0.5
	if s.has_puck and (it.shoot or it.pass_held) and s.puck_ability() != "guided":
		return
	for k in 80:
		var was := m.rng.state
		if s.has_puck:
			match s.puck_ability():
				"blast":
					if s.blast:
						return
					Bot._blast_at(m, s, it, dist, placed)
				"rocket":
					if s.rocket_armed:
						return
					Bot._rocket_at(m, s, it, dist, placed)
				"holy_light":
					Bot._holy_at(m, s, it)
				"burst":
					Bot._burst_at(m, s, it)
				"guided":
					if s.guide_armed:
						return
					Bot._guided_at(m, s, it)
				"fire_puck":
					if s.fire_armed:
						return
					DragonKnight.bot_carry(m, s, it)
				"ward_pass":
					Bulwark.bot_carry(m, s, it)
				"mirrors":
					var near := Bot._nearest_opponent(m, s)
					if near == null or near.pos.distance_to(s.pos) >= Bot.MIRRORS_NEAR or (near.pos - s.pos).dot(g - s.pos) <= 0.0:
						return
					Bot._mirrors_at(m, s, it, _flat(g - s.pos))
				_:
					return      # the penguin and the blink have no dice, the wrap-around is a whole carry's plan (Bot._wrap_at)
		else:
			match s.ability():
				"swing":
					Bot._swing_at(m, s, it)
				"arrow":
					Bot._arrow_at(m, s, it)
				"freeze":
					Bot._freeze_at(m, s, it)
				"smite":
					Bot._smite_at(m, s, it)
				"roots":
					Bot._roots_at(m, s, it)
				"smoke":
					Bot._smoke_at(m, s, it)
				"flurry":
					Bot._flurry_at(m, s, it)
				"shield":
					if m.puck.holder < 0 or m.skaters[m.puck.holder].team != s.team:
						return
					Bot._shield_at(m, s, m.skaters[m.puck.holder], it)
				_:
					return      # (nor have the breath, the ward, the blink and the chord: the bots press at once)
		if it.ability or m.rng.state == was:
			return


## Steps the match until the shot is over (`drive` fills in the intents): {goal (for `s`'s team), saved, speed (as it
## left), blocked, seen: the events}.
func _fly(m: Match, s: Skater, drive: Callable, most := 200) -> Dictionary:
	var r := {"goal": false, "saved": false, "speed": 0.0, "seen": [], "blocked": false}
	var saved_at := -1
	var gone := -1
	for i in most:
		var its := _none(m)
		drive.call(its)
		_step(m, its)
		for e in m.events:
			r["seen"].append(e)
			match str(e["kind"]):
				"shot":
					gone = i
					r["speed"] = m.puck.vel.length()
				"goal":
					r["goal"] = int(e["team"]) == s.team
				"save", "cover":
					if saved_at < 0:
						saved_at = i
						r["saved"] = true
				"block":
					r["blocked"] = true
		if r["goal"] or m.phase != Match.Phase.PLAY:
			break
		if saved_at >= 0 and i - saved_at > AFTER_SAVE:
			break
		if gone >= 0 and i - gone > 20 and m.puck.vel.length() < 1.0:
			break
	return r
