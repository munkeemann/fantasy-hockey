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
## perfect: the chance a wrist shot or slap from PERFECT_FROM m or more is a perfect one (#329). hands: the miss times this. dangle: the chance a tick a carrier pulls the puck from a stick check.
## timing (#348): s his let-go of a one-timer is off the puck's arrival (a normal spread; early he whiffs, late he just takes it).
## A tournament team's stars (Tournament.WITS) say their own, key by key.
const LEVELS := [
	{"react": 0.18, "risk": 0.0, "bite": 0.3, "keen": 1.0, "hands": 1.0, "dangle": 0.15, "perfect": 0.3, "timing": 0.075},
	{"react": 0.24, "risk": 0.08, "bite": 0.42, "keen": 0.7, "hands": 1.0, "dangle": 0.12, "perfect": 0.18, "timing": 0.092},
	{"react": 0.31, "risk": 0.16, "bite": 0.55, "keen": 0.45, "hands": 1.0, "dangle": 0.08, "perfect": 0.09, "timing": 0.12},
	{"react": 0.4, "risk": 0.26, "bite": 0.7, "keen": 0.25, "hands": 1.0, "dangle": 0.04, "perfect": 0.02, "timing": 0.157},
]
# Hands: a shot's stray, radians as seen from the puck (a normal spread across and up and down; the parts add up).
const HAND := 0.0145           # set, nobody near, facing it
const HAND_PRESSED := 0.026    # more with an opponent at PRESS_IN m or closer, none from PRESS_OUT on
const PRESS_IN := 1.4
const PRESS_OUT := 3.2
const HAND_ACROSS := 0.03      # more for a shot straight across the body (90 degrees off the way he faces; half at 45)
const HAND_FRESH := 0.012      # more with the puck had no longer than HAD_FRESH
const HAD_FRESH := 0.45
const HAND_ONE_TIMER := 0.018  # more for a one-timer
const HAND_RUN := 0.005        # more at RUN m/s or faster
const RUN := 10.0
# The wind-up (s): he turns to the net with the stick drawn back, then shoots. A slap has its own (Match.SLAP_WINDUP).
const WIND_SNAP := 0.14
const WIND_WRIST := 0.3
const WIND_MORE := 0.08        # up to this much more, at random
const WIND_FACE := 0.8         # rad: not before the body faces within this of the shot ...
const WIND_TURN := 0.35        # ... or this long past the wind-up's end (it goes across the body then)
const WIND_WRIST_POWER := 0.85 # the meter a wrist shot of that length is worth at most
const PERFECT_FROM := 10.0     # m: #329, closer in a perfect shot is no better than a plain one
# Passes: how long an opponent has (s) to get to the puck's path before it does
const PASS_REACT := 0.2        # s before he sets off
const PASS_REACH := 1.2        # m: his stick and body
const PASS_RIFT := 2.0         # ... a Riftweaver's: a pass nearer than this is whipped off its line (#460)
const PASS_SPARE := 0.12       # s to spare a pass nobody forces needs ...
const PASS_FAR := 0.012        # ... and this much more for every metre beyond PASS_FAR_FROM
const PASS_FAR_FROM := 12.0
const PASS_PERSON := 0.35      # added to a person's spot value: a bot looks for them first
const PASS_END := 1.4          # m (#360): the end of a pass's way, the receiver's and his marker's: not counted
const LEAD_RUN := 2.5          # m/s (#360): a mate skating slower than this gets the pass on his stick, not led
# Deciding
const LEFT_T := 0.35           # s a person may leave a puck (or its carrier) that is theirs to go to before a bot goes
const KEEP_CHASE := 0.18       # s: the one already going for a loose puck counts as this much sooner
const KEEP_PRESS := 1.2        # m: ... and the one already on the carrier as this much nearer
const BITE_NEAR := 3.5         # m from a deke to fall for it
const BITE_T := 0.38           # s he goes the wrong way
# Eyes (#342, #343): what he needs before he can one-time a puck, and how long a bounce takes him to read
const SEES := 1.75             # rad either side of the way he faces: his head turns, not all the way round
const SEEN_MORE := 0.08        # s on top of the level's react: the puck's way (since it was last shot, passed or bounced) in his view ...
const SEEN_FULL := 0.32        # ... and this long for a full one-timer; sooner a snap (Match.SNAP_POWER)
const PUT_BACK := 0.5          # the power of a one-timed rebound at most (a snap is Match.SNAP_POWER, 0.3)
const FACE_NET := 1.05         # rad: the body no further than this off the shot ...
const FACED := 0.15            # ... for this long (s): turned to it and aimed
const OPEN_UP := 0.6           # rad off the net at most he stands while he waits, opened up to the puck
const BOUNCE := 1.4            # times the level's react before a puck off a goalie, a post or a body is followed ...
const SHOOTER := 0.22           # ... and this much more (s) for the one who shot it: his follow-through ...
const SHOOTER_T := 1.5         # ... this long after the shot at most

## The habits to learn (step 6): hold (how long he hangs on to the puck, times the usual), range (m further out he shoots
## from), long (the chance a tick from out there), hit (m/s less of a run-up a body check needs), chase (s sooner he counts for
## a loose puck), home (m nearer his own end he counts when the last man back is picked), eyes (how long he needs to see and
## read a puck, times the usual), wide (rad more
## he sees either side), open (rad more he may be turned off the net to one-time it), quick (a one-timer's miss, times the usual),
## calm (all of a one-timer's stray, times the usual), time (the one-timer's timing error, times the usual), put_back (a one-timed rebound's power).
const HABITS := {
	"heavy": {"hit": 1.4},
	"paladin": {"home": 4.0},
	"ranger": {"range": 6.0, "long": 0.035},
	"rogue": {"hold": 1.9},
	"sorcerer": {"hold": 0.75},
	"cleric": {"hold": 0.7},
	"druid": {"chase": 0.15},
	"dragon": {"hit": 1.2},   # #386: a heavy who goes looking for bodies, a touch less than the Barbarian
	"bulwark": {"home": 3.0},   # #387: a wall at home, like the Paladin, a little less
	"riftweaver": {"chase": 0.1},   # #389: after loose pucks, a little (the Druid's 0.15)
	"bard": {"home": 1.0},   # #388: keeps near the play behind his mates, a little
	"monk": {"eyes": 0.4, "wide": 1.1, "open": 0.4, "quick": 0.0, "calm": 0.45, "time": 0.7, "put_back": 0.8},     # #343: the best there is in front of the net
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
		out += HAND_ONE_TIMER * habit(s, "quick", 1.0)
	elif s.had_t < HAD_FRESH:
		out += HAND_FRESH
	out += HAND_RUN * clampf(s.vel.length() / RUN, 0.0, 1.0)
	if not s.has_puck:
		out *= habit(s, "calm", 1.0)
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
		if not it.shoot or it.target == Vector3.ZERO:
			return
		it.perfect = perfect(m, s, it)
		if it.shot_type == Match.SLAP:
			return
		var need := (WIND_SNAP if it.shot_type == Match.SNAP else WIND_WRIST) + m.rng.randf() * WIND_MORE
		w["wind"] = {"t": 0.0, "need": need, "target": it.target, "power": minf(it.power, WIND_WRIST_POWER), "type": it.shot_type, "perfect": it.perfect}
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
	var late := float(k.t) - float(k.need)     # (#443: a Monk in his burst would be past the net before he faced it: he shoots across his body)
	it.ability = false
	it.pass_held = false
	it.check = false
	it.stop = false
	it.backward = false
	it.target = target
	if late >= 0.0 and (across(s, target) < (Skater.SHOT_SIDE if s.bursting() else WIND_FACE) or late > WIND_TURN):
		it.shoot = true
		it.power = float(k.power)
		it.shot_type = String(k.type)
		it.perfect = bool(k.perfect)
		w.erase("wind")
		return
	it.shoot = false
	it.sprint = false
	it.windup = clampf(float(k.t) / float(k.need), 0.05, 1.0)
	it.shot_type = String(k.type)      # (which one: the view draws a snap's wind-up short, ticket 446)
	it.move = to.normalized() * (1.0 if to.length() > 7.0 else 0.5)


## Does he hit the meter's gold band with the shot `it` asks for (#329): by his level, from PERFECT_FROM out, never a snap;
## a guided shot too since #364.
static func perfect(m: Match, s: Skater, it: Intent) -> bool:
	return it.shot_type != Match.SNAP and s.pos.distance_to(Rink.target_goal(s.team)) >= PERFECT_FROM \
			and m.rng.randf() < level(m, s, "perfect")


# --- Passes ----------------------------------------------------------------------------------------------------------

## Where a pass from `s` to `mate` goes (his stick, led by where he will be) and the seconds it takes: [point, s]. #360: led
## only when he is skating (LEAD_RUN m/s or more); a mate easing onto a spot gets it on his stick, not past it.
static func pass_point(s: Skater, mate: Skater) -> Array:
	var from := s.blade()
	var v0 := lerpf(Match.PASS_MIN, Match.PASS_MAX, Bot.PASS_POWER)
	var at := Vector3(mate.blade().x, 0.0, mate.blade().z)
	var run := Vector3(mate.vel.x, 0.0, mate.vel.z)
	if run.length() < LEAD_RUN:
		run = Vector3.ZERO
	var t := 0.0
	for k in 3:
		t = run_time(v0, Vector2(at.x - from.x, at.z - from.z).length())
		at = Vector3(mate.blade().x, 0.0, mate.blade().z) + run * minf(t, 0.9)
		at = Rink.keep_in(at, 0.5)["pos"]
		var sg := Rink.attack_sign(s.team)
		var line := Rink.BLUE_Z + Match.BLUE_HALF + Bot.POINT_IN - 0.5
		if mate.blade().z * sg > line and at.z * sg < line:
			at.z = line * sg               # #360: a mate inside their zone gets it inside, not led out over the line
	return [at, t]


## The seconds a puck let go along the ice at `v0` needs for `d` metres (Match.puck_run the other way round).
static func run_time(v0: float, d: float) -> float:
	var t := d / v0
	for k in 3:
		t += (d - Match.puck_run(v0, t)) / maxf(v0 - Puck.ICE_DRAG * t, 4.0)
	return maxf(t, 0.0)


## By how many seconds the pass beats the quickest of them to every spot on its way (below 0: one of them gets there first);
## #360: not the last PASS_END of it (the goalie counts, sliding at 4 m/s).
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
		var run := minf(Match.puck_run(v0, t), d.length())
		if run > d.length() - PASS_END:
			break                          # #360: the last of it is his and his marker's: what the catch is for
		var p := from + way * run
		for o in m.skaters:
			if o.team == s.team or o.out_of_play() or o.state == Skater.State.DOWN:
				continue
			var at := o.pos + o.vel * minf(t, PASS_REACT)
			var gap := maxf(Vector2(p.x - at.x, p.z - at.z).length() - (PASS_RIFT if Riftweaver.is_riftweaver(o) else PASS_REACH), 0.0)
			var go := 4.0 if o.is_goalie() else maxf(o.top_speed(false) * 0.8, 4.0)     # (a goalie slides at 4 m/s)
			var need := gap / go + (PASS_REACT if gap > 0.0 else 0.0)
			spare = minf(spare, need - t)
	return spare


## Whether `s` would risk the pass to `mate`: nobody forcing him, only a comfortable one; pressed, what his level risks.
static func pass_ok(m: Match, s: Skater, mate: Skater, forced: bool) -> bool:
	var far := maxf(mate.pos.distance_to(s.pos) - PASS_FAR_FROM, 0.0) * PASS_FAR
	return pass_spare(m, s, mate) > (0.0 if forced else PASS_SPARE) + far - level(m, s, "risk")


# --- Eyes, and a mind made up ----------------------------------------------------------------------------------------

## Each tick before he decides: how long he has had the puck's way in view (a pass, a shot, a bounce starts it again), how long he has
## faced their net, and whose shot a goalie, a post or a body just turned away.
static func look(m: Match, s: Skater) -> void:
	if m.practice or s.is_goalie():
		return
	if m.phase != Match.Phase.PLAY:
		if m.bot_minds.has(s.id):
			(m.bot_minds[s.id] as Dictionary).erase("pass_to")    # #360: a whistle ends any pass
		return
	var w := mind(m, s)
	w["shot_t"] = float(w.get("shot_t", INF)) + Match.DT
	for e in m.events:
		match String(e["kind"]):
			"shot":
				w["seen"] = 0.0
				w["pass_to"] = -1
				w.erase("late")            # (#348: a new way, timed anew)
				if int(e["who"]) == s.id:
					w["shot_t"] = 0.0
			"pass", "tip", "stick_hit":
				w["seen"] = 0.0
				w.erase("late")
				w["pass_to"] = int(e.get("to", -1)) if String(e["kind"]) == "pass" else -1    # #360: whose pass it is ...
				w["pass_from"] = int(e.get("who", -1))       # ... and who it is from (Bot._meet_pass: still his last touch)
			"save", "post", "block":
				w["seen"] = 0.0
				w["pass_to"] = -1
				w.erase("late")
				var late := level(m, s, "react") * BOUNCE * habit(s, "eyes", 1.0)
				if float(w["shot_t"]) < SHOOTER_T:
					late += SHOOTER
				w["bounce"] = late
				if float(w["shot_t"]) < SHOOTER_T and not s.has_puck:
					s.no_pick = maxf(s.no_pick, late)      # #342: his own rebound isn't on his stick before he has found it
	var d := Vector3(m.puck.pos.x - s.pos.x, 0.0, m.puck.pos.z - s.pos.z)
	if d.length() > 0.3 and absf(s.forward().signed_angle_to(d, Vector3.UP)) > SEES + habit(s, "wide", 0.0):
		w["seen"] = 0.0
	else:
		w["seen"] = float(w.get("seen", 0.0)) + Match.DT
	if across(s, Rink.target_goal(s.team)) < FACE_NET + habit(s, "open", 0.0):
		w["faced"] = float(w.get("faced", 0.0)) + Match.DT
	else:
		w["faced"] = 0.0


## A bot's one-timer, timed (#348; a person's just holds LT since #375): he holds the stick back while he wants it (it.shoot, Bot._ready_one_timer)
## and lets go as the puck gets to him, give or take his level's "timing", drawn once a puck's way. Early, the swing may meet
## nothing (Match._whiff); late, he has taken it first and still gets it away, or is too late and just has it. Only a puck he can
## one-time (can_one_time); a Monk leaves a mate's shot to his tip. True: the one-timer has this tick, nothing else does.
static func swing(m: Match, s: Skater, it: Intent) -> bool:
	if s.is_goalie() or m.phase != Match.Phase.PLAY:
		return false
	if s.swing_t < 0.0 and s.catch_t < 0.0 and (not it.shoot or s.has_puck):
		return false
	var w := mind(m, s)
	if s.has_puck:
		if not bool(w.get("can", false)):
			return false                   # (he never had the one-timer: he has the puck, and looks again)
		_swing_now(m, s, it, w, s.catch_t + Match.DT * 1.5 > float(w.get("late", INF)))   # (past the window: held too long)
		return true
	if s.swing_t >= 0.0:
		_swing_now(m, s, it, w, true)
		return true
	w["pw"] = it.power
	if not w.has("late"):
		w["late"] = 0.0 if m.practice else m.rng.randfn(0.0, level(m, s, "timing") * habit(s, "time", 1.0))
	var pk := m.puck
	if pk.holder >= 0 or (Match.tip_reach(s) > 0.0 and pk.shot_by >= 0 and m.skaters[pk.shot_by].team == s.team \
			and Vector2(pk.vel.x, pk.vel.z).length() >= Match.TIP_MIN):
		w["can"] = false
		return false
	w["can"] = can_one_time(m, s, it)
	if bool(w["can"]) and s.wind_t >= Match.SWING_HOLD - 0.0001 and float(Match.puck_comes(s, pk)[0]) - Match.DT <= -float(w["late"]):
		_swing_now(m, s, it, w, true)
		return true
	return false


## Nothing but the one-timer this tick: the shot he wants, and the button let go or still held.
static func _swing_now(m: Match, s: Skater, it: Intent, w: Dictionary, go: bool) -> void:
	it.shoot = not go
	it.swing = go
	it.target = Bot._shot_spot(m, s)
	it.power = float(w.get("pw", 1.0))
	it.face = open_up(m, s) if not s.has_puck else Vector3.ZERO
	it.pass_held = false
	it.ability = false
	it.check = false
	it.body = false
	it.stop = false
	it.backward = false


## Whether a bot waiting with the stick up can one-time the puck as it gets there (#343, the owner: "bots need to view the puck as
## its shot to do this, and they need to turn to face the net and aim"); else he only takes it.
static func can_one_time(m: Match, s: Skater, it: Intent) -> bool:
	if m.practice or not m.bot_minds.has(s.id) or not (m.bot_minds[s.id] as Dictionary).has("seen"):
		return true
	var w := mind(m, s)
	var from := Vector3(-m.puck.vel.x, 0.0, -m.puck.vel.z)     # #360: where it comes from, in view the way he faces
	if from.length() > 1.0 and absf(s.forward().signed_angle_to(from, Vector3.UP)) > SEES + habit(s, "wide", 0.0):
		return false
	return float(w["seen"]) >= (level(m, s, "react") + SEEN_MORE) * habit(s, "eyes", 1.0) and float(w["faced"]) >= FACED \
			and across(s, it.target) < FACE_NET + habit(s, "open", 0.0)


## How hard he can one-time it: a full one with time to draw the stick back, else a snap.
static func one_timer_power(m: Match, s: Skater) -> float:
	if m.practice or habit(s, "quick", 1.0) < 1.0:
		return 1.0                         # (the Monk's hands: no need to draw it back)
	return 1.0 if float(mind(m, s).get("seen", 0.0)) >= SEEN_FULL else Match.SNAP_POWER


## How he stands as he waits for it: to the net, opened up to the puck by OPEN_UP at most, so he has both in view.
static func open_up(m: Match, s: Skater) -> Vector3:
	var net := Rink.target_goal(s.team) - s.pos
	var pk := Vector3(m.puck.pos.x - s.pos.x, 0.0, m.puck.pos.z - s.pos.z)
	net.y = 0.0
	if net.length() < 0.1 or pk.length() < 0.1:
		return net
	var a := net.signed_angle_to(pk, Vector3.UP)
	return net.normalized().rotated(Vector3.UP, clampf(a * 0.5, -OPEN_UP, OPEN_UP))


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
	if float(w.get("bounce", 0.0)) > 0.0:
		w.t = maxf(float(w.t), float(w["bounce"]))     # #342: a puck off the goalie: he has to find it first
		w["bounce"] = 0.0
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
