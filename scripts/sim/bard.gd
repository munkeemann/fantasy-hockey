class_name Bard
extends RefCounted
## The Bard (#388; a light), the owner's design:
## - Passive, inspire: "Allies within 15 ft gain +10% to all stats." A teammate skater (not a goalie) within INSPIRE_R of
##   him skates, pushes, turns, shoots, lasts and weighs INSPIRE_K more (Skater.stats() through lifted), and passes that
##   much harder (let_go). Not the Bard himself.
## - Y without the puck, the power chord: "Strums a power chord on his lute, increasing his passive range by 15 ft and
##   power by an additional 10% for 3 seconds." For CHORD_TIME his reach is INSPIRE_R + CHORD_R and the lift
##   INSPIRE_K + CHORD_K.
## - Y with the puck: nothing (the owner: "Not Bard Y, i'll revisit that"); no wait is spent.
## Claude's numbers (the cooldown, the bots), first guesses.

const INSPIRE_R := 4.57          # m: the owner's 15 ft
const INSPIRE_K := 0.10          # the owner's +10%
const CHORD_R := 4.57            # m: +15 ft
const CHORD_K := 0.10            # +10% more
const CHORD_TIME := 3.0
const CHORD_COOLDOWN := 12.0
## The stats the lift multiplies (as the Druid's penguin's).
const LIFTED := ["top", "sprint", "push", "turn", "shot", "full_shot", "stamina", "weight"]


static func is_bard(s: Skater) -> bool:
	return s.role == "bard"


## How far his song reaches now, m.
static func reach(s: Skater) -> float:
	return INSPIRE_R + (CHORD_R if s.chord_t > 0.0 else 0.0)


## How much it lifts now (0.1: +10%).
static func lift(s: Skater) -> float:
	return INSPIRE_K + (CHORD_K if s.chord_t > 0.0 else 0.0)


## A class's stats `st` lifted by `k` (Skater.stats() while inspired): a copy, the stats in LIFTED times 1 + k.
static func lifted(st: Dictionary, k: float) -> Dictionary:
	var d := st.duplicate()
	for key in LIFTED:
		if d.has(key):
			d[key] = float(d[key]) * (1.0 + k)
	return d


## Y without the puck: the power chord.
static func chord(m: Match, s: Skater) -> bool:
	s.chord_t = CHORD_TIME
	s.ability_cd = CHORD_COOLDOWN
	m.stats["chords"][s.team] += 1
	m.events.append({"kind": "chord", "who": s.id, "pos": s.pos})
	return true


## Every tick: the chord's clock and who is inspired.
static func tick(m: Match, dt: float) -> void:
	var lifts := {}
	for b in m.skaters:
		if not is_bard(b):
			continue
		b.chord_t = maxf(b.chord_t - dt, 0.0)
		if b.out_of_play() or b.state == Skater.State.DOWN:
			continue
		var r := reach(b)
		var k := lift(b)
		for a in m.team_skaters(b.team):
			if a == b or a.is_goalie() or a.out_of_play():
				continue
			if Vector2(a.pos.x - b.pos.x, a.pos.z - b.pos.z).length() < r:
				lifts[a.id] = maxf(float(lifts.get(a.id, 0.0)), k)
	for s in m.skaters:
		var k := float(lifts.get(s.id, 0.0))
		if k > 0.0 and s.inspire <= 0.0:
			m.stats["inspired"][s.team] += 1
		s.inspire = k


## A pass leaves an inspired skater's stick that much harder (a shot's speed comes through his lifted stats).
static func let_go(m: Match, s: Skater, is_shot: bool) -> void:
	if not is_shot and s.inspire > 0.0:
		m.puck.vel *= 1.0 + s.inspire


# --- Bots ---------------------------------------------------------------------------------------------------------

## Without the puck: the chord when it reaches two teammates, or a teammate carrier his plain song doesn't.
static func bot_free(m: Match, s: Skater, it: Intent) -> bool:
	if not is_bard(s) or s.ability_cd > 0.0 or not s.can_act() or s.has_puck or m.phase != Match.Phase.PLAY:
		return false
	var near := 0
	var carrier := false
	for a in m.team_skaters(s.team):
		if a == s or a.is_goalie() or a.out_of_play():
			continue
		var d := Vector2(a.pos.x - s.pos.x, a.pos.z - s.pos.z).length()
		if d < INSPIRE_R + CHORD_R:
			near += 1
			if a.has_puck and d >= INSPIRE_R:
				carrier = true
	if near < 2 and not carrier:
		return false
	it.ability = true
	return true
