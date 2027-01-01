class_name OwnSkater
extends RefCounted
## Online, a client's own people's skaters drawn at once (#448, the owner: "I like the rest of your suggestions, go
## ahead"): without it a joined person's skater answers the stick only after the round trip to the host plus the few ticks
## the client draws behind it (Net's DELAY).
##
## The host stays the only one that decides anything. This only works out where the person's own skater will be on the
## host once it has used the intents already on their way: it takes the newest snapshot of that skater, and steps it on by
## the intents the host hasn't used yet (each snapshot's packet says which one it last used), through the match's own
## code: Match._actions (the meter's slow-down and turn, the pass's, the puck shield's), Skater.skate, Match._move_bodies
## (the boards and the nets), Match._timers. All of it on a match of its own (`_sim`), thrown back onto the newest snapshot
## every tick: the mirror match, which the log, the sounds, the HUD and the box score read, is never written to.
##
## Drawn only: Game's drawn copy of that skater gets the place, facing, speed, stride and lean from here (draw), so the
## camera, the crosshair and the puck on its blade follow; whatever else it shows (the meter, the clips of its moves, its
## waits) is the mirror's still.
##
## When the host turns out to have it elsewhere (a check's shove, a bot in the way, a press this doesn't guess), what is
## drawn runs on without a break and the difference dies away over some ticks (SETTLE, SLIDE); past JUMP, or after a blink,
## it's there at once. What the host decides is not guessed at: floored, getting up, pinned, out of play, celebrating, the
## wrap-around, face-offs, whistles, goals, a bot playing for a PC that's quiet or in its pause menu, and goalies. Then the
## mirror's skater is drawn, gone over to in the same way. The presses (body check, stick check or deke,
## ability, the kneel) aren't guessed either; but once a snapshot shows such a move begun, it's carried on from there, so a
## check at full speed doesn't pull the person back by the lag.
##
## How far ahead: the host uses the newest intent it has each tick, so one lost or late packet has it use the one before
## again. Counting on from the last one used would shift the skater a tick (0.17 m at full speed) with every such packet;
## instead `_gap`, the host's tick less the intent used in it, is followed slowly (GAP_EASE), and the intent of now is
## taken to be used at its number + _gap.

const KEEP := 96               # intents remembered
const AHEAD := 30              # ticks: never guessed further than this past the newest snapshot (0.5 s)
const SETTLE := 0.85           # x the difference, each tick (gone to a fifth in 10) ...
const SLIDE := 0.12            # m: ... but no more of it than this in a tick, over what the skater itself moves ...
const SWING := 0.12            # rad: ... or turns
const LEAST := 0.01            # m, rad: ... and no less, so it ends
const JUMP := 2.5              # m: a difference this big isn't settled but jumped
const GAP_EASE := 0.05         # a snapshot's say in the gap
const GAP_STEP := 0.7          # ticks: how far off the gap's average must be to move it by one
const GAP_LOST := 8.0          # ticks: off by more than this for GAP_SURE snapshots (a PC that stood still): taken at once
const GAP_SURE := 10
const PUCK_EASE := 14.0        # 1/s: the puck, going from its own flight to the drawn blade or back
const TELEPORT := 4.0          # m in a tick (Game's): not slid between ticks; nor a puck this far from the blade eased
const PHASE := 4                 # where a snapshot's match object has it (NetSnap.MATCH_FIELDS)
const HOST_ONLY := [Skater.State.DOWN, Skater.State.GETUP, Skater.State.PINNED, Skater.State.HEADLESS,
		Skater.State.EXPLODED, Skater.State.CELEBRATE, Skater.State.WRAP]
const LEGS := [Skater.State.SKATE, Skater.State.STOP]      # the states drawn from here


## What is drawn of a skater from here.
class Pose:
	var pos := Vector3.ZERO
	var facing := 0.0
	var vel := Vector3.ZERO
	var stride := 0.0
	var lean := 0.0
	var push := 0.0
	var crossover := false
	var backward := false
	var state := Skater.State.SKATE
	var state_t := 0.0

	static func of(s: Skater) -> Pose:
		var p := Pose.new()
		p.pos = s.pos
		p.facing = s.facing
		p.vel = s.vel
		p.stride = s.stride
		p.lean = s.lean
		p.push = s.push
		p.crossover = s.crossover
		p.backward = s.backward
		p.state = s.state
		p.state_t = s.state_t
		return p


## One of this PC's people's skaters.
class One:
	var id := -1
	var mine := false          # drawn from what's worked out here (true) or from the mirror
	var off := Vector3.ZERO    # what's left of the differences: the place, the facing, the stride's cycle
	var turn := 0.0
	var foot := 0.0
	var mir: Pose = null       # the mirror's at the last tick
	var gone := false          # ... and whether it was out of play
	var blink := -1.0          # the Skater.blink_t of the last one worked out
	var was: Pose = null       # drawn at the last tick and at this one
	var now: Pose = null
	var ahead := 0             # (tools) how many intents this tick's was worked out from

	## Whether it's drawn anywhere but where the mirror has it.
	func apart() -> bool:
		return mine or off != Vector3.ZERO or turn != 0.0 or foot != 0.0


var ones := {}                 # skater id -> One
var on := true                 # (tools: --net-no-own: as before #448)
var usec := 0                  # (tools) time spent, and the ticks it was spent in
var steps := 0
var jumps := 0                 # (tools) differences jumped, not settled
var puck_gap := 0.0            # (tools) how far the drawn puck was from the drawn blade of the one of them carrying it, -1: none

var _sim: Match = null
var _sent := {}                # intent number -> {skater id: Intent, as the host will have it}
var _seq := 0                  # the newest one sent
var _away := false
var _state: Array = []         # the newest snapshot (NetSnap.grab's shape) ...
var _tick := -1                # ... its host tick ...
var _used := {}                # ... and the intent the host used for each skater in it (0: none, or a bot played it)
var _gap := 0                  # host tick - intent used in it
var _avg := 0.0
var _odd := 0
var _gapped := false
var _before: Pose = null       # _replay: where it was a tick before its end
var _poff := Vector3.ZERO      # what's left of the puck's way over to (or from) the drawn blade
var _pp := Vector3.ZERO        # the puck as last drawn, and whose it was
var _ph := -1
var _pknown := false


## A match starts: `ids` are this PC's people's skaters.
func begin(m: Match, ids: Array) -> void:
	clear()
	if not on:
		return
	var lines := [[], []]
	for s in m.skaters:
		if not s.is_goalie():
			lines[s.team].append(s.role)
	for id in ids:
		if not m.skaters[int(id)].is_goalie():
			var o := One.new()
			o.id = int(id)
			ones[o.id] = o
	if ones.is_empty():
		return
	_sim = Match.new(lines, (m.factions as Array).duplicate())
	for s in m.skaters:
		var c: Skater = _sim.skaters[s.id]
		c.boon = s.boon          # (a tournament's cards and strengths: not in the snapshots, #306, #312)
		c.form = s.form


func clear() -> void:
	ones.clear()
	_sim = null
	_sent.clear()
	_seq = 0
	_away = false
	_state = []
	_tick = -1
	_used = {}
	_gapped = false
	_odd = 0
	_poff = Vector3.ZERO
	_pknown = false


## An intent that went to the host (Net.send_intents): number `seq`, of skater `id`; `held` as INTENT's power byte says it.
func sent(seq: int, id: int, it: Intent, away: bool, held := -1.0) -> void:
	_seq = seq
	_away = away
	if not ones.has(id):
		return
	var c := Intent.new()          # (the presses left out: not guessed)
	c.move = it.move.limit_length(1.0)
	c.sprint = it.sprint
	c.shoot = it.shoot
	c.stop = it.stop
	c.backward = it.backward
	c.pass_held = it.pass_held
	c.easy_pass = it.easy_pass
	c.aim = it.aim
	c.aim_from = it.aim_from
	c.target = it.target
	c.power = it.power
	c.held = held
	if not _sent.has(seq):
		_sent[seq] = {}
		_sent.erase(seq - KEEP)
	_sent[seq][id] = c


## A snapshot came: host tick `k`, the intents used in it ({skater id: number}), the state (kept, never written to).
func heard(k: int, used: Dictionary, state: Array) -> void:
	if ones.is_empty() or k <= _tick:
		return
	_tick = k
	_used = used
	_state = state
	var u := 0
	for id in used:
		if ones.has(id):
			u = maxi(u, int(used[id]))
	if u <= 0:
		return
	var d := float(k - u)
	_odd = _odd + 1 if absf(d - _avg) > GAP_LOST else 0
	if not _gapped or _odd >= GAP_SURE:
		_gapped = true
		_odd = 0
		_avg = d
		_gap = k - u
		return
	_avg = lerpf(_avg, d, GAP_EASE)
	if absf(_avg - _gap) > GAP_STEP:
		_gap = roundi(_avg)


## Each tick of the client's match, after its intents went out: where its people's skaters are drawn. `m`: the mirror, only
## read. `hold`: the host isn't stepping.
func step(m: Match, hold: bool) -> void:
	if ones.is_empty() or _state.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	for id in ones:
		_step_one(ones[id], m, hold)
	if _sim.phase != Match.Phase.PLAY:
		_pknown = false          # (a line-up puts the puck elsewhere: nothing to ease)
	usec += Time.get_ticks_usec() - t0
	steps += 1


func _step_one(o: One, m: Match, hold: bool) -> void:
	var ms := m.skaters[o.id]
	var mir := Pose.of(ms)
	var mir_was := o.mir if o.mir != null else mir
	var cut := o.gone and not ms.out_of_play() or mir_was.pos.distance_to(mir.pos) >= TELEPORT   # (put somewhere: a dot)
	o.mir = mir
	o.gone = ms.out_of_play()
	_load(o.id)
	var s := _sim.skaters[o.id]
	var n := _seq + _gap - _tick
	var guess := not hold and not _away and _gapped and int(_used.get(o.id, 0)) > 0 and n <= AHEAD \
			and _sim.phase == Match.Phase.PLAY and not s.state in HOST_ONLY and not ms.sitting
	# (just put on a dot by the host, and the mirror not there yet: wait for it, no sliding over)
	if guess and not o.mine and (o.gone or s.pos.distance_to(mir.pos) >= TELEPORT):
		guess = false
	var base := mir              # the skater drawn, but for the differences, and where it was a tick ago
	var before := mir_was
	if guess:
		o.ahead = clampi(n, 0, AHEAD)
		var blinked := s.blink_t >= 0.0 and (o.blink < 0.0 or s.blink_t < o.blink)
		o.blink = s.blink_t
		_replay(s, o.ahead)
		base = Pose.of(s)
		before = _before
		cut = cut if not o.mine else blinked or o.now.pos.distance_to(before.pos) > JUMP
	o.mine = guess
	o.was = o.now if o.now != null else before
	if cut:
		jumps += 1
	# As if nothing had come between, it goes on from where it was drawn the way the skater goes; the difference dies away.
	var d := Vector3.ZERO if cut else o.was.pos - before.pos
	o.off = d.move_toward(Vector3.ZERO, clampf(d.length() * (1.0 - SETTLE), LEAST, SLIDE))
	o.turn = 0.0 if cut else _less(angle_difference(before.facing, o.was.facing))
	o.foot = 0.0 if cut else _less(_cycle(o.was.stride - before.stride))
	var p := Pose.of(s) if guess else Pose.of(ms)
	p.pos = base.pos + o.off
	p.facing = wrapf(base.facing + o.turn, -PI, PI)
	p.stride = fposmod(base.stride + o.foot, 1.0)
	o.now = p
	if cut:
		o.was = p                # (nothing slid between the ticks)


## A tick's less of a turn that is off by `x`.
static func _less(x: float) -> float:
	return move_toward(x, 0.0, clampf(absf(x) * (1.0 - SETTLE), LEAST, SWING))


## The short way round the stride's cycle (0..1).
static func _cycle(x: float) -> float:
	return wrapf(x, -0.5, 0.5)


## The newest snapshot onto the match here: the phase, the puck, whoever has it and skater `id`, every time (the last
## replay moved them). The others stay as they were: nothing a skater's own step reads (Match.puck_shown: a Sorcerer with
## the puck and her mirrors up; a Rogue's smoke is left out).
func _load(id: int) -> void:
	_sim.set("phase", int(_state[0][PHASE]))
	NetSnap.write_puck(_sim.puck, _state[1])
	NetSnap.write_skater(_sim.skaters[id], _state[2 + id])
	var h := _sim.puck.holder
	if h >= 0 and h != id:
		NetSnap.write_skater(_sim.skaters[h], _state[2 + h])


## Steps skater `s` of the match here on by the last `n` intents sent.
func _replay(s: Skater, n: int) -> void:
	_before = Pose.of(s)
	_before.pos -= s.vel * Match.DT      # (n = 0: the newest snapshot is now)
	var first := _intent(_seq - n, s.id)
	_sim._a_was[s.id] = first.pass_held
	_sim._a_block[s.id] = s.state == Skater.State.BLOCK
	_sim._rb_was[s.id] = first.backward
	_sim._early_a.erase(s.id)          # (#572: nothing remembered from the last time round)
	for i in n:
		if i == n - 1:
			_before = Pose.of(s)
		_tick_one(s, _intent(_seq - n + 1 + i, s.id))
	_sim.events.clear()


## A tick of skater `s` alone, as Match.step has it.
func _tick_one(s: Skater, it: Intent) -> void:
	if it.pass_held and not s.has_puck and s.state != Skater.State.BLOCK:
		_sim._a_was[s.id] = true         # A without the puck is a press too (the kneel, #154)
	_sim._actions(s, it, Match.DT)
	s.skate(it, Match.DT, _sim.events, _sim.puck_shown())
	_sim._timers(s)
	DragonKnight.cool(s, Match.DT)       # (#456: the scorch ends in the same tick as on the host)
	Bulwark.thaw(s, Match.DT)            # (#476: and a blizzard's slow, and his own storm)
	var all := _sim.skaters
	_sim.skaters = [s]
	_sim._move_bodies(Match.DT)          # the boards and the nets
	_sim.skaters = all
	_sim.puck.pos += _sim.puck.vel * Match.DT   # (skating backwards leans toward it)


func _intent(seq: int, id: int) -> Intent:
	var d: Dictionary = _sent.get(seq, {})
	return d[id] if d.has(id) else Intent.new()


## Each drawn frame (Game._build_draw): the drawn copies of this PC's people's skaters, `alpha` of the way from the last
## tick to this one.
func draw(drawn: Array[Skater], alpha: float) -> void:
	for id in ones:
		var o: One = ones[id]
		if o.now == null or not o.apart():
			continue
		var d := drawn[id]
		var a := o.was
		var b := o.now
		d.pos = a.pos.lerp(b.pos, alpha)
		d.facing = lerp_angle(a.facing, b.facing, alpha)
		d.stride = b.stride
		if not o.mine:
			continue
		d.vel = b.vel
		d.lean = b.lean
		d.push = b.push
		d.crossover = b.crossover
		d.backward = b.backward
		if d.state in LEGS and b.state in LEGS:
			d.state = b.state
			d.state_t = b.state_t


## Each drawn frame, once the drawn puck is where the mirror has it (on a stick: the drawn skater's blade): taken or let
## go by one of this PC's people, it goes over from where it was drawn, not at once (the drawn blade is ahead of the
## mirror's by the lag).
func ease_puck(p: Puck, drawn: Array[Skater], dt: float) -> void:
	if ones.is_empty():
		return
	_poff *= exp(-PUCK_EASE * dt)
	if _pknown and p.holder != _ph and (_mine(p.holder) or _mine(_ph)):
		_poff = _pp - p.pos
		if _poff.length() >= TELEPORT:
			_poff = Vector3.ZERO
	p.pos += _poff
	_pp = p.pos
	_ph = p.holder
	_pknown = true
	puck_gap = p.pos.distance_to(drawn[p.holder].blade()) if _mine(p.holder) else -1.0


func _mine(id: int) -> bool:
	return ones.has(id) and (ones[id] as One).apart()
