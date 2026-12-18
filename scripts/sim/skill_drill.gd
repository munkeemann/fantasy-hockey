class_name SkillDrill
extends RefCounted
## Practice's three quick skill drills (#199, the owner: "make some quick practice modes for tip ins, passing, and
## one-timers. that will help me fine tune those parts of the game."). Each loops by itself, no menus: a rep, a toast
## saying how it went, the count on the HUD (text()), the next rep. The person's teammates are the dummies (no AI: they
## stand on their spots, like DummyDrill's, and never take the puck unless the drill wants them to); the other team's
## goalie is the AI. Only the sim's own rules decide what happens to the puck: the receive (Match._pickups), the
## one-timer (LT held without the puck and let go as the pass arrives, #348), the Monk's tips (Match._tips; nobody
## else tips yet: a shot that reaches anyone else is taken, one-timed with LT let go in time, or bounces off them).
##   TIPS       the person starts in the slot in front of the net they attack. A teammate at the point (one of
##              TIP_POINTS on the blue line, shuffled) winds up for WINDUP s (its shot wind-up, and a "SHOT COMING"
##              toast: the shooter is behind the person's camera) and shoots low, along the ice, at the person's blade
##              (give or take TIP_JITTER m across). The person's touch on it (a Monk's tip; anyone's one-timer, LT
##              held; a bounce off them) is followed: IN, SAVED, or missed (wide, caught without LT, or not touched).
##   PASSING    the person starts at centre ice with the puck. Both teammates stand at two of PASS_SPOTS (shuffled
##              each rep); one is the target (its name tag says TARGET). The person passes (A; a shot counts too);
##              the target taking it is CAUGHT, anything else MISSED. The pass's speed is shown. After a catch the
##              target passes it back; after a miss (or a return the person didn't take) the puck comes back by itself.
##   ONETIMERS  the person starts on the spot between the faceoff dots (ShotDrill.spot). A teammate at one of
##              FEED_SPOTS (shuffled) winds up and passes across to the person's stick (where it will be: led by their
##              skating). LT let go in time one-times it: GOAL, SAVE or WIDE, with how early or late it was; a whiff
##              (EARLY, LATE, TOO FAR: #348), taken with LT still held (LATE) or without LT, bounced or missed: a FUMBLE.
## Pure maths on the Match, like the other drills: Game calls begin(), then before_step() and after_step() round
## Match.step(). Numbers and spots are Claude's (constants below).

enum Mode { TIPS, PASSING, ONETIMERS }
enum State { WAIT, WINDUP, FLY, FOLLOW, RETURN }

const NAMES := ["Tip-ins", "Passing", "One-timers"]
# Spots for a person attacking +z (turned round for the other way): x across, z up the ice.
const TIP_SPOT := Vector2(0.0, Rink.GOAL_Z - 4.5)          # the slot, 4.5 m out from the goal line
const TIP_POINTS := [-8.5, -3.0, 3.0, 8.5]                  # the shooter's x on the blue line (just inside it)
const TIP_Z := Rink.BLUE_Z + 0.8
const TIP_JITTER := 0.45       # m: the point shot aims this far either side of the person's blade at most
const TIP_POWER := 0.55        # the point shot's power (about 28 m/s for a Barbarian or a Ranger: under RECEIVE_MAX)
const PASS_START := Vector2(0.0, -4.0)                      # the person at centre ice
const PASS_SPOTS := [Vector2(-9.0, 3.0), Vector2(9.0, 3.0), Vector2(-12.0, 10.0), Vector2(12.0, 10.0),
		Vector2(-5.0, 13.0), Vector2(5.0, 13.0), Vector2(0.0, 8.0), Vector2(-7.0, 7.0), Vector2(7.0, 7.0)]
const RETURN_POWER := 0.4      # the pass back (about 15 m/s)
const RETURN_HOLD := 0.5       # s the target holds a caught pass before passing it back
const FEED_SPOTS := [Vector2(-10.0, 12.0), Vector2(10.0, 12.0), Vector2(-9.0, 3.5), Vector2(9.0, 3.5),
		Vector2(-7.0, 19.0), Vector2(7.0, 19.0), Vector2(-11.0, 7.0), Vector2(11.0, 7.0)]   # (x, m out from the goal line)
const FEED_POWER := 0.4        # the feed's power: about 15 m/s along the ice
const WINDUP := 0.8            # s the shooter (or feeder) winds up before the shot (or pass)
const FIRST_WAIT := 2.4        # s before the first rep (the drill's banner is up 2.2 s) ...
const NEXT_WAIT := 1.4         # ... and between reps
const FLY_MAX := 2.0           # s: a shot (or pass) still going after this long is over
const STOPPED := 0.8           # m/s: a puck on the ice slower than this has stopped
const WHISTLE_GO := 0.8        # s into a whistle the next rep starts (before the sim lines everyone up, WHISTLE_TIME)
const HOME_NEAR := 0.4         # m from its spot a dummy stands still

var mode := Mode.TIPS
var who := -1                  # the person's skater
var team := 0
var sg := 1.0                  # the way the person attacks
var ids: Array = []            # the dummies (the person's teammates) in use: [0] the shooter / feeder / first passer
var spots: Array = []          # each dummy's spot now
var target := -1               # PASSING: the dummy (skater id) to pass to; -1 between reps
var state := State.WAIT
var t := 0.0                   # s in this state
var reps := 0                  # reps begun
var good := 0                  # TIPS: tips in; PASSING: caught; ONETIMERS: goals
var saved := 0                 # TIPS: tips saved; ONETIMERS: saves
var wide := 0                  # ONETIMERS: one-timers wide
var missed := 0                # TIPS: missed (not touched, caught, or tipped wide); PASSING: missed; ONETIMERS: fumbles
var result := ""               # the last rep: in, saved, wide, caught_tip, none (TIPS); caught, missed (PASSING);
                               # goal, save, wide, fumble (ONETIMERS)
var why := ""                  # more on a miss: "held" (taken without LT), "bounce", "none" (never reached them); #348: a
                               # whiff's "early", "late", "far", "late" too when LT was still held past the window
var off := 0.0                 # #348: the last one-timer's or whiff's s off perfect (below 0 early) ...
var far := 0.0                 # ... and how far the puck was from the blade as LT was let go on a whiff, m
var speed := 0.0               # PASSING: the last pass's speed, m/s
var ended := 0                 # reps ended (Game's toast fires when this changes)
var restarts := 0              # times everyone was put back on their spots after the sim lined them up
var spot_n := -1
var _order: Array = []
var _aim := Vector3.ZERO       # where the shot or feed goes
var _touched := false          # TIPS: the person touched the shot
var _on_target := false
var _stopped := false
var _rng := RandomNumberGenerator.new()


func _init(p_mode: int, person: int, seed_value := 199) -> void:
	mode = p_mode
	who = person
	_rng.seed = seed_value


## The spot (x across, z up the ice for a person attacking +z) on the ice for a person on `p_team`.
static func at(v: Vector2, p_team: int) -> Vector3:
	var s := Rink.attack_sign(p_team)
	return Vector3(v.x * s, 0.0, v.y * s)


## A FEED_SPOTS / TIP-style spot given as (x, m out from the goal line the person attacks).
static func from_goal(v: Vector2, p_team: int) -> Vector3:
	return at(Vector2(v.x, Rink.GOAL_Z - v.y), p_team)


## Where the person starts (and is put back after a line-up).
func start_spot() -> Vector3:
	match mode:
		Mode.TIPS:
			return at(TIP_SPOT, team)
		Mode.PASSING:
			return at(PASS_START, team)
	return ShotDrill.spot(team)


## How many dummies the drill uses.
func dummy_count() -> int:
	return 2 if mode == Mode.PASSING else 1


## Whether skater `id` is one of the drill's dummies.
func is_dummy(id: int) -> bool:
	return id in ids


## The drill begins: the dummies (the person's teammates) chosen, the person on the start spot facing up the ice (with
## the puck in PASSING), play on (no faceoff).
func begin(m: Match) -> void:
	var p := m.skaters[who]
	team = p.team
	sg = Rink.attack_sign(team)
	ids.clear()
	spots.clear()
	for o in m.team_skaters(team):
		if o.id != who and ids.size() < dummy_count():
			ids.append(o.id)
			spots.append(o.pos)
	m.phase = Match.Phase.PLAY
	m.phase_t = 0.0
	m.puck = Puck.new()
	_place_person(m)
	if mode == Mode.PASSING:
		m.give_puck(p)
		m.puck.pos = m.blade_spot(p)
		_setup(m)
	else:
		for k in ids.size():
			spots[k] = at(Vector2(0.0, TIP_Z), team) if mode == Mode.TIPS else from_goal(FEED_SPOTS[0], team)
			_put(m.skaters[ids[k]], spots[k], m)
		state = State.WAIT
		t = NEXT_WAIT - FIRST_WAIT


func _place_person(m: Match) -> void:
	var p := m.skaters[who]
	p.pos = start_spot()
	p.vel = Vector3.ZERO
	p.facing = 0.0 if sg > 0.0 else PI
	p.set_state(Skater.State.SKATE)


## A dummy onto `spot`, standing, facing the person.
func _put(d: Skater, spot: Vector3, m: Match) -> void:
	d.pos = spot
	d.vel = Vector3.ZERO
	var to := m.skaters[who].pos - spot
	d.facing = atan2(to.x, to.z)
	d.set_state(Skater.State.SKATE)
	d.no_pick = 1.0


## The next index from a shuffled round of `n` spots (the drill's own rng: deterministic).
func _next_spot(n: int) -> int:
	if _order.is_empty():
		for k in n:
			_order.append(k)
		for k in range(_order.size() - 1, 0, -1):
			var j := _rng.randi_range(0, k)
			var x: int = _order[k]
			_order[k] = _order[j]
			_order[j] = x
	return int(_order.pop_back())


## The other team's goalie back in its crease, facing out, empty-handed.
func _goalie_home(m: Match) -> void:
	var gt := 1 - team
	var g := m.goalie(gt)
	var gs := Rink.attack_sign(gt)
	g.pos = Rink.own_goal(gt) + Vector3(0.0, 0.0, 0.6 * gs)
	g.vel = Vector3.ZERO
	g.facing = 0.0 if gs > 0.0 else PI
	g.has_puck = false
	g.hold_t = 0.0
	g.set_state(Skater.State.GOALIE)


## A new rep: the dummies to their spots, the puck to whoever starts with it.
func _setup(m: Match) -> void:
	reps += 1
	_touched = false
	_on_target = false
	_stopped = false
	why = ""
	t = 0.0
	var p := m.skaters[who]
	match mode:
		Mode.TIPS, Mode.ONETIMERS:
			var d := m.skaters[ids[0]]
			if mode == Mode.TIPS:
				spot_n = _next_spot(TIP_POINTS.size())
				spots[0] = at(Vector2(TIP_POINTS[spot_n], TIP_Z), team)
			else:
				spot_n = _next_spot(FEED_SPOTS.size())
				spots[0] = from_goal(FEED_SPOTS[spot_n], team)
			_put(d, spots[0], m)
			if mode == Mode.TIPS:
				var to := Rink.own_goal(1 - team) - d.pos
				d.facing = atan2(to.x, to.z)   # the shooter faces the net
			_goalie_home(m)
			m.fetch_puck(d)
			state = State.WINDUP
		Mode.PASSING:
			var a := _next_spot(PASS_SPOTS.size())
			var b := _next_spot(PASS_SPOTS.size())
			if b == a:
				b = (a + 1) % PASS_SPOTS.size()
			spots[0] = at(PASS_SPOTS[a], team)
			spots[1] = at(PASS_SPOTS[b], team)
			for k in 2:
				_put(m.skaters[ids[k]], spots[k], m)
			target = int(ids[_rng.randi_range(0, 1)])
			if not p.has_puck:
				m.fetch_puck(p)
			state = State.FLY   # waiting for the person's pass (t counts from the pass)
			_on_target = false   # (here: a pass is on its way)


## Before the match's tick: the dummies' intents (standing on their spots; the shot, the feed or the pass back).
func before_step(m: Match, intents: Array) -> void:
	for k in ids.size():
		var d := m.skaters[ids[k]]
		if d.id >= intents.size():
			continue
		var it := Intent.new()
		d.no_pick = 0.0 if d.id == target and mode == Mode.PASSING and state == State.FLY else 1.0
		var to: Vector3 = spots[k] - d.pos
		to.y = 0.0
		if to.length() > HOME_NEAR and d.state == Skater.State.SKATE:
			it.move = to.normalized() * clampf(to.length() / 3.0, 0.3, 1.0)
		intents[d.id] = it
		if not d.has_puck or m.phase != Match.Phase.PLAY:
			continue
		if k == 0 and state == State.WINDUP and t >= WINDUP:
			var p := m.skaters[who]
			if mode == Mode.TIPS:
				# Low, along the ice, at the person's blade give or take a little across the shot's line.
				var b := p.blade()
				var line := Vector3(b.x - d.pos.x, 0.0, b.z - d.pos.z).normalized()
				var across := Vector3(-line.z, 0.0, line.x)
				_aim = Vector3(b.x, 0.0, b.z) + across * _rng.randf_range(-TIP_JITTER, TIP_JITTER)
				it.shoot = true
				it.target = _aim
				it.power = TIP_POWER
			else:
				# Across to where the person's stick will be when it gets there.
				var b := p.blade()
				var sp := lerpf(Match.PASS_MIN, Match.PASS_MAX, FEED_POWER)
				var lead := p.vel * (Vector3(b.x - d.pos.x, 0.0, b.z - d.pos.z).length() / sp)
				_aim = Vector3(b.x + lead.x, 0.0, b.z + lead.z)
				it.pass_held = true
				it.target = _aim
				it.power = FEED_POWER
		elif mode == Mode.PASSING and state == State.RETURN and d.id == target and t >= RETURN_HOLD:
			var p := m.skaters[who]
			it.pass_held = true
			it.target = Vector3(p.blade().x, 0.0, p.blade().z)
			it.power = RETURN_POWER


## After the match's tick: the rep's flight and how it ended; the next rep after a moment.
func after_step(m: Match, dt: float) -> void:
	t += dt
	var p := m.skaters[who]
	if m.phase == Match.Phase.FACEOFF:
		# The sim lined everyone up (a whistle went on too long): everyone back in place, a new rep.
		restarts += 1
		m.phase = Match.Phase.PLAY
		m.phase_t = 0.0
		_place_person(m)
		if state != State.WAIT:
			_end("none" if mode == Mode.TIPS else ("missed" if mode == Mode.PASSING else "fumble"))
		_setup(m)
		return
	var ev := {}
	for e in m.events:
		var k := String(e["kind"])
		var by := int(e.get("who", -1))
		if k in ["shot", "pass", "receive", "tip", "block", "whiff", "swing_held"] and by == who:
			ev[k] = e
		elif k == "shot" and by != who and is_dummy(by):
			ev["dummy_shot"] = e
		elif k == "pass" and by != who and is_dummy(by):
			ev["dummy_pass"] = e
		elif k == "receive" and is_dummy(by):
			ev["dummy_receive"] = by
		elif k == "goal":
			ev["goal"] = e
		elif k in ["save", "cover", "goalie_play"] and by == m.goalie(1 - team).id:
			ev["save"] = e
	match mode:
		Mode.TIPS:
			_tips_step(m, p, ev)
		Mode.PASSING:
			_pass_step(m, p, ev)
		Mode.ONETIMERS:
			_onetimer_step(m, p, ev)
	# The wind-up, for the view: the shooter's (or feeder's) stick goes back as the drill counts down.
	if state == State.WINDUP and not ids.is_empty():
		var d := m.skaters[ids[0]]
		if d.has_puck:
			var f := clampf(t / WINDUP, 0.0, 1.0)
			if mode == Mode.TIPS:
				d.charge = f
			else:
				d.pass_charge = f


func _tips_step(m: Match, p: Skater, ev: Dictionary) -> void:
	match state:
		State.WAIT:
			if _gap_over(m):
				_setup(m)
		State.WINDUP:
			if ev.has("dummy_shot"):
				state = State.FLY
				t = 0.0
			elif t > WINDUP + 1.0:
				state = State.WAIT   # (it lost the puck somehow: again)
				t = 0.0
		State.FLY:
			# The point shot on its way: the person tips it (the Monk), one-times it (LT), takes it or it bounces off.
			if ev.has("shot") and (ev.has("tip") or bool(ev["shot"].get("one_timer", false))):
				_touched = true
				_on_target = bool(ev["shot"].get("on_target", false))
				state = State.FOLLOW
				t = 0.0
			elif _mistimed(ev):
				_end("none")
			elif ev.has("receive") and p.has_puck and p.catch_t >= 0.0:
				pass                # (LT held: let go now, it's still the one-timer)
			elif ev.has("receive") and p.has_puck:
				why = "held"
				_end("caught")
			elif ev.has("block"):
				_touched = true
				_on_target = false
				state = State.FOLLOW
				t = 0.0
			elif ev.has("goal"):
				_end("none")
			elif ev.has("save") or _puck_over(m) or m.phase == Match.Phase.WHISTLE:
				_end("none")
		State.FOLLOW:
			_follow(m, ev, "in", "saved", "wide")


func _onetimer_step(m: Match, p: Skater, ev: Dictionary) -> void:
	match state:
		State.WAIT:
			if _gap_over(m):
				_setup(m)
		State.WINDUP:
			if ev.has("dummy_pass"):
				state = State.FLY
				t = 0.0
			elif t > WINDUP + 1.0:
				state = State.WAIT
				t = 0.0
		State.FLY:
			if ev.has("shot") and bool(ev["shot"].get("one_timer", false)):
				_on_target = bool(ev["shot"].get("on_target", false))
				off = float(ev["shot"].get("timing", 0.0))
				state = State.FOLLOW
				t = 0.0
			elif _mistimed(ev):
				_end("fumble")
			elif ev.has("receive") and p.has_puck and p.catch_t >= 0.0:
				pass                # (LT held: let go now, it's still the one-timer)
			elif ev.has("receive") and p.has_puck:
				why = "held"
				_end("fumble")
			elif ev.has("block"):
				why = "bounce"
				_end("fumble")
			elif _puck_over(m) or m.phase != Match.Phase.PLAY or (m.puck.holder >= 0 and m.puck.holder != who):
				why = "none"
				_end("fumble")
		State.FOLLOW:
			_follow(m, ev, "goal", "save", "wide")


## #348: whether the person swung at nothing, or held LT too long with the puck on the stick.
func _mistimed(ev: Dictionary) -> bool:
	if ev.has("whiff"):
		why = String(ev["whiff"]["why"])
		off = float(ev["whiff"]["t"])
		far = float(ev["whiff"]["d"])
		return true
	if ev.has("swing_held"):
		why = "late"
		off = 0.0
		return true
	return false


## How the timing was: "PERFECT", or "0.05 S EARLY".
func _off_text() -> String:
	return "PERFECT" if absf(off) <= Match.SWING_SWEET else "%.2f S %s" % [absf(off), "EARLY" if off < 0.0 else "LATE"]


## A touched shot (a tip, a one-timer) on its way: in, stopped by the goalie, or wide. A rebound can still go in
## meanwhile (the goal wins).
func _follow(m: Match, ev: Dictionary, goal: String, save: String, miss: String) -> void:
	if ev.has("goal"):
		_end(goal)
		return
	if ev.has("save") or m.goalie(1 - team).has_puck:
		_stopped = true
	if t >= FLY_MAX or m.phase == Match.Phase.WHISTLE or (_puck_over(m) and t > 0.3):
		_end(save if _stopped or _on_target else miss)


func _pass_step(m: Match, p: Skater, ev: Dictionary) -> void:
	match state:
		State.WAIT:
			if _gap_over(m) or (t >= 0.2 and p.has_puck and why == "returned"):
				_setup(m)
		State.FLY:
			if not _on_target:
				# Waiting for the person's pass (or shot).
				if ev.has("pass") or ev.has("shot"):
					_on_target = true
					t = 0.0
					speed = Vector2(m.puck.vel.x, m.puck.vel.z).length()
				return
			if ev.has("dummy_receive"):
				if int(ev["dummy_receive"]) == target:
					_end("caught")
					state = State.RETURN
				else:
					_end("missed")
			elif ev.has("receive") or ev.has("goal") or ev.has("save") or _puck_over(m) \
					or m.phase != Match.Phase.PLAY or (m.puck.holder >= 0 and m.puck.holder != target):
				_end("missed")
		State.RETURN:
			# The target passes it back (before_step); the person takes it, or it comes back by itself.
			if p.has_puck:
				why = "returned"
				state = State.WAIT
				t = 0.0
			elif t > RETURN_HOLD + 2.0:
				state = State.WAIT
				t = NEXT_WAIT


## Whether the puck in flight is done: stopped on the ice, or on its way too long.
func _puck_over(m: Match) -> bool:
	var pk := m.puck
	return t >= FLY_MAX or (pk.holder < 0 and not pk.airborne() and pk.vel.length() < STOPPED)


## Whether the wait between reps is over (sooner during a whistle: before the sim lines everyone up).
func _gap_over(m: Match) -> bool:
	return t >= NEXT_WAIT or (m.phase == Match.Phase.WHISTLE and m.phase_t >= WHISTLE_GO)


func _end(how: String) -> void:
	if how == "caught" and mode == Mode.TIPS:
		how = "caught_tip"   # (taken on the stick: no tip)
	result = how
	match how:
		"in", "caught", "goal":
			good += 1
		"saved", "save":
			saved += 1
		"wide":
			if mode == Mode.ONETIMERS:
				wide += 1
			else:
				missed += 1
		_:
			missed += 1
	if mode == Mode.PASSING:
		target = -1 if how != "caught" else target
	ended += 1
	state = State.WAIT
	t = 0.0


## The HUD's line, where the clock is.
func text() -> String:
	match mode:
		Mode.TIPS:
			return "IN %d  SAVED %d  MISSED %d" % [good, saved, missed]
		Mode.PASSING:
			return "CAUGHT %d  MISSED %d" % [good, missed] + ("  " + Units.mph(speed) if speed > 0.0 else "")
	return "GOALS %d  SAVES %d  WIDE %d  FUMBLES %d" % [good, saved, wide, missed]


## The toast for the rep that just ended: [text, kind] (kind: good, saved, miss).
func toast() -> Array:
	if mode == Mode.ONETIMERS and result in ["goal", "save", "wide"]:
		return [{"goal": "GOAL!", "save": "SAVE", "wide": "WIDE"}[result] + "  " + _off_text(),
				{"goal": "good", "save": "saved", "wide": "miss"}[result]]
	match why if result in ["none", "fumble"] else "":     # #348
		"early":
			return ["EARLY  %.2f S" % absf(off), "miss"]
		"late":
			return ["LATE  %.2f S" % off if off > 0.0 else "LATE: LET GO SOONER", "miss"]
		"far":
			return ["TOO FAR  %s FT" % Units.feet_num(far), "miss"]
	match result:
		"in":
			return ["TIP IN!", "good"]
		"caught":
			return ["CAUGHT  " + Units.mph(speed), "good"]
		"caught_tip":
			return ["CAUGHT, NO TIP (HOLD LT, LET GO)", "miss"]
		"saved", "save":
			return ["SAVED", "saved"]
		"wide":
			return ["WIDE", "miss"]
		"missed":
			return ["MISSED  " + Units.mph(speed), "miss"]
	if why == "held":
		return ["CAUGHT: HOLD LT, LET GO AS IT COMES", "miss"]
	if why == "bounce":
		return ["FUMBLE: OFF THE STICK", "miss"]
	return ["NO TOUCH" if mode == Mode.TIPS else "FUMBLE: MISSED IT", "miss"]


## The cue as a shot or feed winds up (the shooter at the point is behind the person's camera): "" for none. Game
## shows it when `reps` goes up.
func cue() -> String:
	match mode:
		Mode.TIPS:
			return "SHOT COMING"
		Mode.ONETIMERS:
			return "PASS COMING"
	return ""


## Each dummy's name tag: the shooter, the feeder, the target and the other one.
func tag_of(id: int) -> String:
	match mode:
		Mode.TIPS:
			return "Shooter"
		Mode.ONETIMERS:
			return "Feeder"
	return "TARGET" if id == target else "Dummy"
