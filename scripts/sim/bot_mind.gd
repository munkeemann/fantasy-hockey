class_name BotMind
extends RefCounted
## What makes a bot play like a person (#333, docs/BOTS.md): hands that miss under pressure, a wind-up you can read, eyes
## that need a moment, a decision kept, a pass looked at before it goes, and class habits. Bot (bot.gd) decides what it
## wants; this says how well and how soon it gets it. What a bot keeps in mind sits in the match (Match.bot_minds), every
## draw comes from the match's RNG: a seed plays the same every time. Not in practice, never a goalie.
## Claude's numbers, set on tools/bot_probe.gd against what people do in the play logs (docs/BOTS.md, "Targets").

## The four levels (Match.difficulty 1-4), the head first (the owner: "do all of those"), the aim's 5-point steps as before
## (#271, Bot.AIM_ERROR). react: s before a puck changing hands is noticed. risk: s by which a pass may be too late and still be tried.
## bite: the chance a defender goes for a deke. keen: the chance a tick a check or Y it wants is pressed.
## hands: the miss times this. dangle: the chance a tick a carrier pulls the puck from a stick check.
## A tournament team's stars (Tournament.WITS) say their own, key by key.
const LEVELS := [
	{"react": 0.18, "risk": 0.0, "bite": 0.3, "keen": 1.0, "hands": 1.0, "dangle": 0.15},
	{"react": 0.24, "risk": 0.08, "bite": 0.42, "keen": 0.7, "hands": 1.0, "dangle": 0.12},
	{"react": 0.31, "risk": 0.16, "bite": 0.55, "keen": 0.45, "hands": 1.0, "dangle": 0.08},
	{"react": 0.4, "risk": 0.26, "bite": 0.7, "keen": 0.25, "hands": 1.0, "dangle": 0.04},
]
# Hands: a shot's stray, radians as seen from the puck (a normal spread across and up and down; the parts add up).
const HAND := 0.0145           # set, nobody near, facing it
const HAND_PRESSED := 0.026    # more with an opponent at PRESS_IN m or closer, none from PRESS_OUT on
const PRESS_IN := 1.4
const PRESS_OUT := 3.2
const HAND_ACROSS := 0.03      # more for a shot straight across the body (90 degrees off the way he faces; half at 45)
const HAND_FRESH := 0.012      # more with the puck had no longer than HAD_FRESH
const HAD_FRESH := 0.45
const HAND_ONE_TIMER := 0.030  # more for a one-timer
const HAND_RUN := 0.005        # more at RUN m/s or faster
const RUN := 10.0
# The wind-up (s): he turns to the net with the stick drawn back, then shoots. A slap has its own (Match.SLAP_WINDUP).
const WIND_SNAP := 0.14
const WIND_WRIST := 0.3
const WIND_MORE := 0.08        # up to this much more, at random
const WIND_FACE := 0.8         # rad: not before the body faces within this of the shot ...
const WIND_TURN := 0.35        # ... or this long past the wind-up's end (it goes across the body then)
const WIND_WRIST_POWER := 0.85 # the meter a wrist shot of that length is worth at most
# Passes: how long an opponent has (s) to get to the puck's path before it does
const PASS_REACT := 0.2        # s before he sets off
const PASS_REACH := 1.2        # m: his stick and body
const PASS_SPARE := 0.12       # s to spare a pass nobody forces needs ...
const PASS_FAR := 0.012        # ... and this much more for every metre beyond PASS_FAR_FROM
const PASS_FAR_FROM := 12.0
const PASS_PERSON := 0.35      # added to a person's spot value: a bot looks for them first
# Deciding
const LEFT_T := 0.35           # s a person may leave a puck (or its carrier) that is theirs to go to before a bot goes
const KEEP_CHASE := 0.18       # s: the one already going for a loose puck counts as this much sooner
const KEEP_PRESS := 1.2        # m: ... and the one already on the carrier as this much nearer
const BITE_NEAR := 3.5         # m from a deke to fall for it
const BITE_T := 0.38           # s he goes the wrong way

## The habits to learn (step 6): hold (how long he hangs on to the puck, times the usual), range (m further out he shoots
## from), long (the chance a tick from out there), hit (m/s less of a run-up a body check needs), chase (s sooner he counts for
## a loose puck), home (m nearer his own end he counts when the last man back is picked).
const HABITS := {
	"heavy": {"hit": 1.4},
	"paladin": {"home": 4.0},
	"ranger": {"range": 6.0, "long": 0.035},
	"rogue": {"hold": 1.9},
	"sorcerer": {"hold": 0.75},
	"cleric": {"hold": 0.7},
	"druid": {"chase": 0.15},
	"monk": {},
}


static func habit(s: Skater, key: String, usual: float) -> float:
	return float((HABITS.get(s.role, {}) as Dictionary).get(key, usual))


## Level `key` for `s`: its tournament team's own, else the match's difficulty's.
static func level(m: Match, s: Skater, key: String) -> float:
	return float((m.wits[s.team] as Dictionary).get(key, LEVELS[clampi(m.difficulty, 1, LEVELS.size()) - 1][key]))


static func mind(m: Match, s: Skater) -> Dictionary:
	return m.bot_minds.get_or_add(s.id, {"has": -2, "t": 0.0, "full": 0.0, "move": Vector3.ZERO, "sprint": false, "bite": 0.0, "deke": -1})


# --- Hands -----------------------------------------------------------------------------------------------------------

## The stray of `s`'s shot at `target` as he stands now, radians (0 in practice).
static func hands(m: Match, s: Skater, target: Vector3) -> float:
	if m.practice or s.is_goalie():
		return 0.0
	var out := HAND
	var near := Bot._nearest_opponent(m, s)
	if near != null:
		out += HAND_PRESSED * clampf(inverse_lerp(PRESS_OUT, PRESS_IN, near.pos.distance_to(s.pos)), 0.0, 1.0)
	out += HAND_ACROSS * clampf(across(s, target) / (PI * 0.5), 0.0, 1.4)
	if not s.has_puck:
		out += HAND_ONE_TIMER
	elif s.had_t < HAD_FRESH:
		out += HAND_FRESH
	out += HAND_RUN * clampf(s.vel.length() / RUN, 0.0, 1.0)
	return out * level(m, s, "hands")


## How far off the way he faces `target` is, radians.
static func across(s: Skater, target: Vector3) -> float:
	var d := Vector3(target.x - s.pos.x, 0.0, target.z - s.pos.z)
	return absf(s.forward().signed_angle_to(d, Vector3.UP)) if d.length() > 0.1 else 0.0


## The wind-up: `it` wants a shot and he has the puck, so first he draws the stick back and turns to it (Intent.windup, the
## view's and the body's), then it goes; meanwhile he can be hit, poked and read. Once begun it is seen through.
static func wind(m: Match, s: Skater, it: Intent) -> void:
	if m.practice or s.is_goalie():
		return
	var w := mind(m, s)
	if not s.has_puck or not s.can_act() or m.phase != Match.Phase.PLAY or s.slap_t >= 0.0:
		w.erase("wind")
		return
	if not w.has("wind"):
		if not it.shoot or it.target == Vector3.ZERO or it.shot_type == Match.SLAP:
			return
		var need := (WIND_SNAP if it.shot_type == Match.SNAP else WIND_WRIST) + m.rng.randf() * WIND_MORE
		w["wind"] = {"t": 0.0, "need": need, "target": it.target, "power": minf(it.power, WIND_WRIST_POWER), "type": it.shot_type}
	var k: Dictionary = w["wind"]
	k.t = float(k.t) + Match.DT
	if it.shoot:
		k.target = it.target               # (he still sees where the goalie is)
	var target: Vector3 = k.target
	if (Rink.target_goal(s.team).z - s.pos.z) * Rink.attack_sign(s.team) < 0.3:
		w.erase("wind")                    # past the goal line: no shot there
		it.shoot = false
		return
	var to := Vector3(target.x - s.pos.x, 0.0, target.z - s.pos.z)
	var late := float(k.t) - float(k.need)
	it.ability = false
	it.pass_held = false
	it.check = false
	it.stop = false
	it.backward = false
	it.target = target
	if late >= 0.0 and (across(s, target) < WIND_FACE or late > WIND_TURN):
		it.shoot = true
		it.power = float(k.power)
		it.shot_type = String(k.type)
		w.erase("wind")
		return
	it.shoot = false
	it.sprint = false
	it.windup = clampf(float(k.t) / float(k.need), 0.05, 1.0)
	it.move = to.normalized() * (1.0 if to.length() > 7.0 else 0.5)


# --- Passes ----------------------------------------------------------------------------------------------------------

## Where a pass from `s` to `mate` goes (his stick, led by where he will be) and the seconds it takes: [point, s].
static func pass_point(s: Skater, mate: Skater) -> Array:
	var from := s.blade()
	var v0 := lerpf(Match.PASS_MIN, Match.PASS_MAX, Bot.PASS_POWER)
	var at := Vector3(mate.blade().x, 0.0, mate.blade().z)
	var t := 0.0
	for k in 3:
		t = run_time(v0, Vector2(at.x - from.x, at.z - from.z).length())
		at = Vector3(mate.blade().x, 0.0, mate.blade().z) + Vector3(mate.vel.x, 0.0, mate.vel.z) * minf(t, 0.9)
		at = Rink.keep_in(at, 0.5)["pos"]
	return [at, t]


## The seconds a puck let go along the ice at `v0` needs for `d` metres (Match.puck_run the other way round).
static func run_time(v0: float, d: float) -> float:
	var t := d / v0
	for k in 3:
		t += (d - Match.puck_run(v0, t)) / maxf(v0 - Puck.ICE_DRAG * t, 4.0)
	return maxf(t, 0.0)


## By how many seconds the pass beats the quickest of them to every spot on its way (below 0: one of them gets there first).
static func pass_spare(m: Match, s: Skater, mate: Skater) -> float:
	var pp := pass_point(s, mate)
	var to: Vector3 = pp[0]
	var whole: float = pp[1]
	var from := Vector3(s.blade().x, 0.0, s.blade().z)
	var d := to - from
	var way := d.normalized()
	var v0 := lerpf(Match.PASS_MIN, Match.PASS_MAX, Bot.PASS_POWER)
	var spare := INF
	var n := maxi(int(ceilf(d.length() / 1.2)), 1)
	for k in n + 1:
		var t := whole * k / n
		var p := from + way * minf(Match.puck_run(v0, t), d.length())
		for o in m.skaters:
			if o.team == s.team or o.out_of_play() or o.state == Skater.State.DOWN:
				continue
			var at := o.pos + o.vel * minf(t, PASS_REACT)
			var gap := maxf(Vector2(p.x - at.x, p.z - at.z).length() - PASS_REACH, 0.0)
			var run := 4.0 if o.is_goalie() else maxf(o.top_speed(false) * 0.8, 4.0)
			var need := gap / run + (PASS_REACT if gap > 0.0 else 0.0)
			spare = minf(spare, need - t)
	return spare


## Whether `s` would risk the pass to `mate`: nobody forcing him, only a comfortable one; pressed, what his level risks.
static func pass_ok(m: Match, s: Skater, mate: Skater, forced: bool) -> bool:
	var far := maxf(mate.pos.distance_to(s.pos) - PASS_FAR_FROM, 0.0) * PASS_FAR
	return pass_spare(m, s, mate) > (0.0 if forced else PASS_SPARE) + far - level(m, s, "risk")


# --- Eyes, and a mind made up ----------------------------------------------------------------------------------------

## The last word on a bot's intent: the puck changed hands and he hasn't taken it in yet (he goes on as he was, half as long
## when his own side did it: he saw it coming); or a deke took him the wrong way.
static func notice(m: Match, s: Skater, it: Intent) -> void:
	if m.practice or s.is_goalie():
		return
	if m.phase != Match.Phase.PLAY:
		m.bot_minds.erase(s.id)
		return
	var w := mind(m, s)
	var has := m.puck.holder
	if has != int(w.has):
		var ours := has >= 0 and m.skaters[has].team == s.team or has < 0 and m.puck.last_team == s.team
		if int(w.has) != -2:
			w.t = level(m, s, "react") * (0.5 if ours else 1.0)
		w.has = has
	_bite(m, s, w)
	if s.has_puck or m.draw_to == s.id:
		w.t = 0.0
		w.bite = 0.0
	if float(w.bite) > 0.0:
		w.bite = float(w.bite) - Match.DT
		it.move = w.way
		it.sprint = false
		it.stop = false
		it.check = false
		it.body = false
		it.backward = false
		return
	if float(w.t) > 0.0:
		w.t = float(w.t) - Match.DT
		it.move = w.move
		it.sprint = bool(w.sprint)
		it.stop = false
		it.check = false
		it.body = false
		it.ability = false
		return
	w.move = it.move
	w.sprint = it.sprint


## The carrier dekes, or a dangle moves the puck, right in front of him: now and then (the level's bite) he goes with the
## body's first move, the other way from where the puck goes.
static func _bite(m: Match, s: Skater, w: Dictionary) -> void:
	if m.puck.holder < 0 or m.skaters[m.puck.holder].team == s.team:
		w.deke = -1
		return
	var c := m.skaters[m.puck.holder]
	if c.state != Skater.State.DEKE:
		w.deke = -1
		return
	if int(w.deke) == c.id:
		return
	w.deke = c.id
	var d := c.pos - s.pos
	if Vector2(d.x, d.z).length() > BITE_NEAR or s.forward().dot(d.normalized()) < 0.0:
		return
	if m.rng.randf() >= level(m, s, "bite"):
		return
	w.bite = BITE_T
	w["way"] = -c.right() * c.deke_dir


## Whether `o`, a person, leaves what is at `at` to others: not near it and not coming, for LEFT_T s (kept under `key`).
static func left_it(m: Match, o: Skater, at: Vector3, key: String) -> bool:
	if o.human < 0 or m.practice:
		return false
	var k := "%s%d" % [key, o.team]
	var d := Vector3(at.x - o.pos.x, 0.0, at.z - o.pos.z)
	if d.length() < 2.0 or o.vel.dot(d.normalized()) > 1.5:
		m.bot_minds.erase(k)
		return false
	var since: float = m.bot_minds.get_or_add(k, m.phase_t)
	if since > m.phase_t:
		m.bot_minds[k] = m.phase_t         # (a new faceoff: the clock of the phase began again)
		return false
	return m.phase_t - since >= LEFT_T
