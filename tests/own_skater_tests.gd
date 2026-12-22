extends RefCounted
## #448: a client's own skater, worked out ahead of the host's snapshots (scripts/net/own_skater.gd). A host here is a
## Match stepped with intents that come GAP ticks after they were sent; what a client draws at the tick it sends intent n
## is held against where the host has the skater once it has used n. Run by tests/sim_tests.gd (`t`: its ok and helpers).

const ME := 1
const GAP := 6                 # ticks from an intent sent to the host's step that uses it
const HEAR := 6                # ticks a snapshot takes to come back
const BEHIND := 4              # ticks the mirror is drawn behind the newest snapshot (Net.DELAY_START)

var t: SceneTree


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	_same_end()
	_jitter()
	_settles()
	_host_decides()
	_puck()


## One skater on the ice with room, the others on the bench.
func _match(puck := false) -> Match:
	var m := Match.new([Match.USUAL, Match.USUAL], ["realm", "greenskins"], {ME: 0})
	m.phase = Match.Phase.PLAY
	for s in m.skaters:
		if s.id != ME:
			m.benched[s.id] = true
			s.pos = Match.bench_spot(s.id, 1.0)
			s.no_pick = 999.0
	m.skaters[ME].pos = Vector3(-4.0, 0.0, -12.0)
	m.skaters[ME].vel = Vector3.ZERO
	m.puck.pos = Vector3(12.0, m.puck.rest_y(), 20.0)
	if puck:
		m.give_puck(m.skaters[ME])
		m.puck.pos = m.blade_spot(m.skaters[ME])
	return m


## Plays `ticks` ticks: `plan` (tick -> Intent) sent by the client, the host using intent n - GAP at its tick n (`uses`:
## another number for that tick), `meddle` (host tick, match) before each host step. Returns {off: [m from the host's
## place for the same input, per tick], turn: [rad], move: [m moved past its speed, per tick], own, mirror, m,
## clean (the mirror never written to), drawn: {tick: Pose}, at: {tick: m off}}.
func _play(m: Match, plan: Callable, ticks: int, uses := Callable(), meddle := Callable()) -> Dictionary:
	var own := OwnSkater.new()
	var mirror := Match.new([Match.USUAL, Match.USUAL], ["realm", "greenskins"], {ME: 0})
	own.begin(mirror, [ME])
	var states := {0: NetSnap.grab(m)}
	var useds := {0: 0}
	var places := {}
	var sent := {}
	var drawn := {}
	var out := {"off": [], "turn": [], "stride": [], "move": [], "at": {}, "own": own, "mirror": mirror, "m": m, "clean": true, "drawn": drawn, "cuts": [], "mirror_cuts": []}
	for k in range(1, ticks + GAP + 2):
		var n: int = uses.call(k) if uses.is_valid() else k - GAP
		if meddle.is_valid():
			meddle.call(k, m)
		var its: Array = []
		for s in m.skaters:
			its.append(Intent.new())
		if n > 0:
			sent[n] = sent.get(n, plan.call(n))
			its[ME] = sent[n]
		m.step(its)
		states[k] = NetSnap.grab(m)
		useds[k] = maxi(n, 0)
		var s := m.skaters[ME]
		places[k] = [s.pos, s.facing, s.stride]
	var was := Vector3.INF
	var mir_was := Vector3.INF
	for n in range(1, ticks + 1):
		var it: Intent = plan.call(n)
		own.sent(n, ME, it, false)
		var k := n + GAP - GAP - HEAR
		if k > 0:
			own.heard(k, {ME: useds[k]}, states[k])
			NetSnap.apply(mirror, states[maxi(k - BEHIND, 0)])
		var before := var_to_bytes(NetSnap.grab(mirror))
		own.step(mirror, false)
		out.clean = out.clean and before == var_to_bytes(NetSnap.grab(mirror))
		var o: OwnSkater.One = own.ones[ME]
		if o.now == null:
			continue
		drawn[n] = o.now
		if o.was == o.now:
			out.cuts.append(n)
		if mirror.skaters[ME].pos.distance_to(mir_was) > 2.0 and n > 1 and mir_was != Vector3.INF:
			out.mirror_cuts.append(n)
		mir_was = mirror.skaters[ME].pos
		if was != Vector3.INF:
			out.move.append((o.now.pos - was - o.now.vel * Match.DT).length() if o.was != o.now else 0.0)
		was = o.now.pos
		if o.mine and n > 45:     # (level by then: it starts from the mirror's)
			var h: Array = places[n + GAP]
			out.off.append(o.now.pos.distance_to(h[0]))
			out.at[n] = out.off[-1]
			out.turn.append(absf(angle_difference(o.now.facing, h[1])))
			out.stride.append(absf(OwnSkater._cycle(o.now.stride - float(h[2]))))
	return out


static func _most(xs: Array) -> float:
	var w := 0.0
	for x in xs:
		w = maxf(w, float(x))
	return w


## A person's stick: a start, a carve, a hard stop, a sprint back, backwards, then LT held up to the slap and let go.
func _tour(n: int) -> Intent:
	var it := Intent.new()
	it.aim = Vector3(0.2, -0.1, 1.0).normalized()
	it.aim_from = Vector3(-4.0, 2.2, -18.0)
	if n < 60:
		it.move = Vector3(0, 0, 1)
	elif n < 100:
		it.move = Vector3(1, 0, 0.3)
	elif n < 120:
		it.stop = true
	elif n < 170:
		it.move = Vector3(-0.8, 0, -0.6)
		it.sprint = true
	elif n < 210:
		it.move = Vector3(0, 0, -1)
		it.backward = true
	else:
		it.move = Vector3(0.6, 0, 0.8)
		it.shoot = n >= 230 and n < 290
	return it


func _same_end() -> void:
	for puck in [false, true]:
		var r := _play(_match(puck), _tour, 330)
		t.ok(r.off.size() > 280 and _most(r.off) < 0.001 and _most(r.turn) < 0.001 and _most(r.stride) < 0.001,
				"#448: the same start and intents end where the host does, %s the puck (%.4f m, %.4f rad, stride %.4f at the most, %d ticks)" % [
				"with" if puck else "without", _most(r.off), _most(r.turn), _most(r.stride), r.off.size()])
		t.ok(r.clean, "#448: the mirror match is never written to")
	# the boards and a net: into the corner, along the end boards behind the net, up against its back
	var into := func(n: int) -> Intent:
		var it := Intent.new()
		it.aim = Vector3(0, 0, 1)
		it.move = Vector3(-0.7, 0, -0.7) if n < 150 else Vector3(1, 0, 0.0) if n < 260 else Vector3(0.1, 0, 1)
		it.sprint = true
		return it
	var rb := _play(_match(), into, 330)
	t.ok(rb.off.size() > 280 and _most(rb.off) < 0.001, "#448: into the boards and a net too (%.4f m)" % _most(rb.off))
	# at once: from a stand, the drawn skater's first step is the tick the stick is pushed; the mirror's a round trip later
	var go := func(n: int) -> Intent:
		var it := Intent.new()
		it.aim = Vector3(0, 0, 1)
		it.move = Vector3(0, 0, 1) if n >= 40 else Vector3.ZERO
		return it
	var rg := _play(_match(), go, 80)
	var first := -1
	for n in range(30, 81):
		if first < 0 and (rg.drawn[n] as OwnSkater.Pose).vel.length() > 0.01:
			first = n
	t.ok(first == 40, "#448: it moves the tick the stick does (pushed at 40, moving at %d)" % first)


## Packets late now and then: the host uses an intent twice, then skips one. The drawn skater stays level and smooth.
func _jitter() -> void:
	var late := func(k: int) -> int: return k - GAP - (1 if k % 7 == 0 or k % 11 == 0 else 0)
	var sprint := func(n: int) -> Intent:
		var it := Intent.new()
		it.aim = Vector3(0, 0, 1)
		it.move = Vector3(0, 0, 1)
		return it
	var r := _play(_match(), sprint, 150, late)
	t.ok(_most(r.off) < 0.1 and _most(r.move) < 0.03 and r.own.jumps == 0, "#448: late packets don't shake it (%.3f m off, %.3f m a tick at the most)" % [_most(r.off), _most(r.move)])


## A shove on the host: the drawn skater goes over to it without a break, and is level again soon.
func _settles() -> void:
	var at := 60
	var shove := func(k: int, m: Match) -> void:
		if k == at:
			m.skaters[ME].vel += Vector3(5.0, 0.0, 0.0)
	var sprint := func(n: int) -> Intent:
		var it := Intent.new()
		it.aim = Vector3(0, 0, 1)
		it.move = Vector3(0, 0, 1)
		return it
	var r := _play(_match(), sprint, 140, Callable(), shove)
	var worst := 0.0
	for n in range(at + HEAR + 24, 141):
		worst = maxf(worst, float(r.at[n]))
	t.ok(_most(r.off) > 0.3 and _most(r.off) < 1.2 and _most(r.move) < 0.125 and worst < 0.03 and r.own.jumps == 0,
			"#448: a shove it didn't know of: %.2f m off as it hears, never more than %.2f m in a tick past its speed, %.3f m 0.4 s later" % [
			_most(r.off), _most(r.move), worst])
	# a blink (or anything past JUMP): there at once
	var blink := func(k: int, m: Match) -> void:
		if k == at:
			m.skaters[ME].pos += Vector3(3.05, 0.0, 0.0)
			m.skaters[ME].blink_t = 0.0
	var rb := _play(_match(), sprint, 100, Callable(), blink)
	t.ok(rb.own.jumps == 1 and float(rb.off[-1]) < 0.001, "#448: a blink is jumped, not slid (%d jumps)" % rb.own.jumps)


## What the host decides isn't guessed at: the drawn skater goes over to the mirror's.
func _host_decides() -> void:
	var sprint := func(n: int) -> Intent:
		var it := Intent.new()
		it.aim = Vector3(0, 0, 1)
		it.move = Vector3(0, 0, 1)
		return it
	var fell := func(k: int, m: Match) -> void:
		if k == 60:
			m.skaters[ME].vel = Vector3(3.0, 0.0, -4.0)
			m.skaters[ME].hold_t = 0.8
			m.skaters[ME].set_state(Skater.State.DOWN)
	var r := _play(_match(), sprint, 105, Callable(), fell)
	var o: OwnSkater.One = r.own.ones[ME]
	t.ok(not o.apart() and o.now.pos.distance_to(r.mirror.skaters[ME].pos) < 0.0001 and _most(r.move) < 0.125,
			"#448: floored, it's the host's again (%.2f m in a tick past its speed at the most)" % _most(r.move))
	var up := _play(_match(), sprint, 220, Callable(), fell)
	t.ok((up.own.ones[ME] as OwnSkater.One).mine and float(up.off[-1]) < 0.001, "#448: ... and up again it's worked out as before")
	# out of play and back on a dot: never slid over from where it went
	var gone := func(k: int, m: Match) -> void:
		if k == 60:
			m.skaters[ME].set_state(Skater.State.EXPLODED)
	var rg := _play(_match(), sprint, 60 + int(Match.BURST_TIME * 60.0) + 60, Callable(), gone)
	t.ok(rg.cuts == rg.mirror_cuts and rg.cuts.size() == 1 and rg.own.jumps == 1 and _most(rg.move) < 0.125 and (rg.own.ones[ME] as OwnSkater.One).mine,
			"#448: back in play on a dot, it's there at once with the mirror (%d jump, %.2f m a tick else)" % [rg.own.jumps, _most(rg.move)])
	# a whistle, a face-off, the host paused, a bot playing for this PC, its pause menu
	for what in ["whistle", "faceoff", "hold", "bot", "away"]:
		var m := _match()
		var res := _play(m, sprint, 60)
		var own: OwnSkater = res.own
		var st := NetSnap.grab(m)
		if what == "whistle":
			st[0][4] = int(Match.Phase.WHISTLE)
		elif what == "faceoff":
			st[0][4] = int(Match.Phase.FACEOFF)
		for n in range(61, 110):
			own.sent(n, ME, sprint.call(n), what == "away")
			own.heard(n, {ME: 0 if what == "bot" else n - 12}, st)
			own.step(res.mirror, what == "hold")
		t.ok(not (own.ones[ME] as OwnSkater.One).apart(), "#448: nothing guessed: %s" % what)
	# a person in goal has none
	var og := OwnSkater.new()
	og.begin(_match(), [6])
	t.ok(og.ones.is_empty(), "#448: goalies aren't worked out ahead")
	# a press isn't guessed, but once a snapshot shows the check begun it's carried on from there: level with the host
	var check := func(n: int) -> Intent:
		var it := Intent.new()
		it.aim = Vector3(0, 0, 1)
		it.move = Vector3(0, 0, 1)
		it.body = n == 50
		return it
	var rc := _play(_match(), check, 50 + GAP + HEAR + 30)
	t.ok(float(rc.at[49]) < 0.001 and _most(rc.off) > 0.1 and _most(rc.off) < 1.0 and _most(rc.move) < 0.125 and rc.at.size() == 50 + GAP + HEAR + 30 - 45
			and float(rc.off[-1]) < 0.01, "#448: a body check is the host's from its press on, carried on once it's seen (%.2f m off, %.2f m a tick at the most)" % [
			_most(rc.off), _most(rc.move)])


## The puck: on the drawn blade while carried; taken or let go it goes over from where it was drawn.
func _puck() -> void:
	var m := _match(true)
	var r := _play(m, _tour, 60)
	var own: OwnSkater = r.own
	var mirror: Match = r.mirror
	var drawn: Array[Skater] = []
	for s in mirror.skaters:
		var c := Skater.new()
		c.pos = s.pos
		c.facing = s.facing
		c.id = s.id
		c.stick_side = s.stick_side
		drawn.append(c)
	var other := drawn[2].pos
	own.draw(drawn, 1.0)
	var me := drawn[ME]
	t.ok(me.pos.distance_to(mirror.skaters[ME].pos) > 0.5 and drawn[2].pos == other, "#448: only this PC's skater is drawn ahead (%.2f m)" % me.pos.distance_to(mirror.skaters[ME].pos))
	var p := Puck.new()
	var frame := func(holder: int, loose: Vector3) -> Vector3:
		p.holder = holder
		p.pos = drawn[holder].blade() if holder >= 0 else loose
		own.ease_puck(p, drawn, 1.0 / 60.0)
		return p.pos
	var a: Vector3 = frame.call(-1, mirror.skaters[ME].blade())      # loose, by the mirror's blade
	var b: Vector3 = frame.call(ME, Vector3.ZERO)                    # taken
	t.ok(a.distance_to(b) < 0.001, "#448: the puck it takes doesn't jump to the drawn blade (%.3f m)" % a.distance_to(b))
	var most := 0.0
	for k in 20:
		var c: Vector3 = frame.call(ME, Vector3.ZERO)
		most = maxf(most, c.distance_to(b))
		b = c
	t.ok(b.distance_to(me.blade()) < 0.02 and own.puck_gap < 0.02 and most < 0.4, "#448: ... and is on it 0.33 s later (%.3f m, %.2f m a frame at the most)" % [
			b.distance_to(me.blade()), most])
	var c2: Vector3 = frame.call(-1, mirror.skaters[ME].blade())     # off the host's blade: stolen, or shot
	t.ok(c2.distance_to(b) < 0.001, "#448: let go, it leaves from the blade it was drawn on (%.3f m)" % c2.distance_to(b))
	for k in 20:
		c2 = frame.call(-1, mirror.skaters[ME].blade())
	t.ok(c2.distance_to(mirror.skaters[ME].blade()) < 0.02, "#448: ... and is the host's puck soon after")
	var c3: Vector3 = frame.call(2, Vector3.ZERO)
	t.ok(c3.distance_to(drawn[2].blade()) < 0.02, "#448: somebody else's puck is left alone")
