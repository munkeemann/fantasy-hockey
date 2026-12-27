class_name HostWatch
extends RefCounted
## A client's notes on what the host sends (#548): whether the match it is shown can have happened. The host runs the match, so a
## client can't put anything right; it can count along and write down what doesn't add up, in its own play log ("fair" lines,
## side "client"; tools/session_report.py shows them). Never on the screen, and nothing is done about it.
##
## It counts every event it gets and adds them up as the host does (BoxScore on this PC's mirror of the match), and holds the
## score and the box score at the end against that; and it looks at every tick drawn: the clock, the score, where the puck is
## when a goal is called, and how far the puck and the skaters came since the last. The limits are over anything bot matches of
## every class do (tests/host_watch_tests.gd plays some and sees nothing).

const DT := Match.DT
const PUCK_FAST := 90.0        # m/s: the fastest shot is under 80
const PUCK_SLACK := 3.0        # m: from a stick to another, off a body or a post, round to the other side of the blade
const SKATER_FAST := 25.0      # m/s (a body sent flying)
const SKATER_SLACK := 2.0      # m
const GOAL_NEAR := 2.5         # m from the net the puck is as a goal is called, at most
const CLOCK_SLACK := 0.06      # s
const COUNTS := 6              # what the box scores may differ by in all (shots and saves whose events came out of order)
const JUMPS := 2               # times something came too far before it is written down
const MOVERS := ["respawn", "faceoff", "draw", "fetch", "blink", "warp", "sling", "wrap"]
const LATE := 90               # ticks a goal's event may come after its score

var seen := {}                 # what was noticed -> how often
var first := {}                # ... and the host tick of the first
var _m: Match
var _box := BoxScore.new()     # counted here
var _box0: Array = []          # the host's as this PC came in
var _goals := [0, 0]           # goal events, from _score0 on
var _score0 := [0, 0]
var _k := -1                   # the last tick looked at
var _phase := -1
var _clock := 0.0
var _score := [0, 0]
var _puck := Vector3.ZERO
var _pos: Array[Vector3] = []
var _out: Array[bool] = []
var _scored := -1000           # the last tick the score changed
var _free := -1000             # the last tick with an event that may put somebody or the puck elsewhere at once
var done := false


## A match starts here, `m` this PC's mirror of it with the host's first picture (of tick `k`) in it.
func begin(m: Match, k: int) -> void:
	seen = {}
	first = {}
	_m = m
	_box = BoxScore.new()
	_box0 = m.box.pack()
	_box.unpack(_box0)
	_goals = [0, 0]
	_score0 = [m.score[0], m.score[1]]
	_free = k
	_scored = -1000
	done = false
	_keep(k)


func _keep(k: int) -> void:
	_k = k
	_phase = int(_m.phase)
	_clock = _m.clock
	_score = [_m.score[0], _m.score[1]]
	_puck = _m.puck.pos
	_pos.clear()
	_out.clear()
	for s in _m.skaters:
		_pos.append(s.pos)
		_out.append(s.out_of_play())


func _note(what: String, k: int) -> void:
	seen[what] = int(seen.get(what, 0)) + 1
	if not first.has(what):
		first[what] = k


## Tick `k` is drawn into the mirror; `evs`: the events that came with it (and late ones).
func step(k: int, evs: Array) -> void:
	if _m == null or done or k <= _k:
		return
	var typed: Array[Dictionary] = []
	for e: Variant in evs:
		if e is Dictionary and int(e.get("who", 0)) < _m.skaters.size() and e.has("kind"):
			typed.append(e)
	_count(typed)
	var n := float(k - _k)
	var same := _phase == int(_m.phase) and _phase == Match.Phase.PLAY
	for e in typed:
		if String(e.kind) in MOVERS:
			_free = k
		elif e.kind == "goal":
			var net := Rink.target_goal(int(e.get("team", 0)))
			if Vector2(maxf(absf(_m.puck.pos.x) - Rink.NET_W * 0.5, 0.0), _m.puck.pos.z - net.z).length() > GOAL_NEAR and n < 5.0:
				_note("goal far from the net", k)
	if _m.score[0] != _score[0] or _m.score[1] != _score[1]:
		_scored = k
	if _m.score[0] < _score[0] or _m.score[1] < _score[1]:
		_note("the score went down", k)
	if same and not _m.practice:
		var went := _clock - _m.clock
		if went < -CLOCK_SLACK or went > n * DT + CLOCK_SLACK:
			_note("the clock jumped", k)
	if same and k - _free > 30:
		if _m.puck.pos.distance_to(_puck) > PUCK_FAST * n * DT + PUCK_SLACK:
			_note("the puck jumped", k)
		for s in _m.skaters:
			if not _out[s.id] and not s.out_of_play() and s.pos.distance_to(_pos[s.id]) > SKATER_FAST * n * DT + SKATER_SLACK:
				_note("a skater jumped", k)
	_keep(k)


## The box score, counted from the events alone.
func _count(evs: Array[Dictionary]) -> void:
	var was := _m.events
	_m.events = evs
	_box.step(_m)
	_m.events = was
	for e in evs:
		if e.kind == "goal":
			_goals[clampi(int(e.get("team", 0)), 0, 1)] += 1


## The match is over, or this PC leaves it: what stood out ({} nothing): {score, counted (from the goals seen), box_off, flags
## (what -> how often), first (what -> the host tick)}.
func finish() -> Dictionary:
	if _m == null or done:
		return {}
	done = true
	var out := {}
	var counted := [int(_score0[0]) + int(_goals[0]), int(_score0[1]) + int(_goals[1])]
	if counted != [_m.score[0], _m.score[1]] and _k - _scored > LATE:   # (left just after one: its event is on its way)
		out["the score isn't the goals seen"] = 1
	var off := 0
	for id in BoxScore.ROWS:
		for i in [BoxScore.GOALS, BoxScore.SHOTS, BoxScore.ON_GOAL, BoxScore.KILLS, BoxScore.STEALS, BoxScore.SAVES]:
			off += absi(_box.rows[id][i] - _m.box.rows[id][i])
	if off > COUNTS:
		out["the box score isn't what was seen"] = off
	for what: String in seen:
		if int(seen[what]) >= (JUMPS if what.ends_with("jumped") else 1):
			out[what] = seen[what]
	if out.is_empty():
		return {}
	return {"score": [_m.score[0], _m.score[1]], "counted": counted, "box_off": off, "flags": out, "first": first}
