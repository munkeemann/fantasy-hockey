extends RefCounted
## #563: matches with fewer than three skaters a side (Match.sit_out). Run by tests/sim_tests.gd.

var t: SceneTree


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	_faceoffs()
	_short_matches()
	_carrier_leaves()
	_leaves_the_draw()
	_comes_back()
	_everything_ends()
	_not_there()
	_wire()
	_own_skater()
	_drawn()


static func _match(out: Array, seed_n := 1) -> Match:
	var m := Match.new([["heavy", "medium", "light"], ["heavy", "medium", "light"]], ["realm", "greenskins"], {}, seed_n)
	for id in out:
		m.sit_out(id, true)
	return m


## Bots on both sides, as the game asks them.
static func _bots(m: Match) -> Array:
	var its := []
	for s in m.skaters:
		its.append(Bot.think(m, s.id) if not s.is_goalie() else null)
	return its


static func _none(m: Match) -> Array:
	return m.skaters.map(func(_s: Skater) -> Intent: return Intent.new())


## To play, loose or not, with nobody doing anything.
static func _to_play(m: Match) -> void:
	for k in 1200:
		if m.phase == Match.Phase.PLAY:
			return
		m.step(_none(m))


## Every way of having skaters missing (64), at centre ice and at an end-zone dot: whoever is left lines up in places of their
## own with one of them on the dot, the usual one if he's there, and the draw is played.
func _faceoffs() -> void:
	var bad := []
	for mask in 64:
		var out := range(6).filter(func(i: int) -> bool: return mask & (1 << i) != 0)
		for spot: Vector3 in [Vector3.ZERO, Match.end_dot(0, 1.0)]:
			var m := _match(out)
			m._line_up(spot)
			var places := {}
			for side in 2:
				var on := m.team_skaters(side)
				var c := m.centre(side)
				if (c == null) != on.is_empty() or int(m.draw_c[side]) != (c.id if c != null else -1):
					bad.append([mask, "centre"])
					continue
				if c == null:
					continue
				var want := side * 3 + 1
				if not want in out and c.id != want:
					bad.append([mask, "not the usual centre"])
				if Vector2(c.pos.x - spot.x, c.pos.z - spot.z).length() > 2.5:
					bad.append([mask, "nobody on the dot"])
				for s in on:
					places[s.pos.snapped(Vector3.ONE * 0.1)] = true
					if s.sitting or absf(s.pos.z) > Rink.HALF_L:
						bad.append([mask, "off the ice"])
			if places.size() != 6 - out.size():
				bad.append([mask, "two in one place"])
			var won := {}
			for k in 900:
				m.step(_bots(m))
				for e in m.events:
					if e["kind"] == "draw" and won.is_empty():
						won = e
				if not won.is_empty():
					break
			if won.is_empty() or m.phase != Match.Phase.PLAY:
				bad.append([mask, "no draw"])
			elif int(won["who"]) in out:
				bad.append([mask, "won by one who isn't there"])
			elif out.size() < 6 and int(won["who"]) < 0:
				bad.append([mask, "nobody took it"])
	t.ok(bad.is_empty(), "#563: faceoffs with every mix of skaters missing, centre ice and an end dot (%s)" % [bad.slice(0, 4)])


## Whole stretches of play, 1v1 to 3v1, bots on the ice: those out never move, never have the puck, are in nobody's
## events, and the rest play: they shoot, and goals go in.
func _short_matches() -> void:
	for sizes: Array in [[1, 1], [2, 2], [3, 1], [1, 2]]:
		var out := range(int(sizes[0]), 3) + range(3 + int(sizes[1]), 6)
		var bad := []
		var shots := 0
		var goals := 0
		var held := {}
		for seed_n in 3:
			var m := _match(out, seed_n + 1)
			m.icing = true
			m.offside = true
			var at := out.map(func(id: int) -> Vector3: return m.skaters[id].pos)
			for k in 60 * 100:
				m.step(_bots(m))
				if m.puck.holder >= 0:
					held[m.puck.holder] = true
				for i in out.size():
					var s := m.skaters[out[i]]
					if s.pos != at[i] or s.vel != Vector3.ZERO or s.has_puck or s.state != Skater.State.SKATE:
						bad.append([seed_n, k, s.id])
				for e in m.events:
					if e.get("who", -1) in out or e.get("target", -1) in out or e.get("to", -1) in out:
						bad.append(e)
			shots += m.stats["shots"][0] + m.stats["shots"][1]
			goals += m.score[0] + m.score[1]
			for id in out:
				for key in m.control[id]:
					if float(m.control[id][key]) != 0.0:
						bad.append([id, key])
		var played := range(6).filter(func(i: int) -> bool: return not i in out).all(func(i: int) -> bool: return held.has(i))
		t.ok(bad.is_empty() and played and shots >= 10 and goals >= 1, "#563: %dv%d, five minutes: nobody who isn't there takes part, all the others have the puck (%d shots, %d goals; %s)" % [
				sizes[0], sizes[1], shots, goals, bad.slice(0, 2)])


## Three a side to two in mid-play, the one who leaves carrying the puck.
func _carrier_leaves() -> void:
	var m := _match([])
	_to_play(m)
	var s := m.skaters[2]
	s.pos = Vector3(3.0, 0.0, 2.0)
	s.vel = Vector3(0.0, 0.0, 6.0)
	m.give_puck(s)
	m.step(_none(m))
	var at := m.blade_spot(s)
	m.sit_out(2, true)
	t.ok(m.sits_out(2) and m.puck.holder == -1 and not s.has_puck and m.puck.pos.distance_to(at) < 0.3 and m.puck.vel.z > 1.0,
			"#563: the carrier leaves: the puck is loose where he had it, still sliding (%.1f m/s)" % m.puck.vel.z)
	t.ok(absf(s.pos.z) > Rink.HALF_L + 2.0 and s.out_of_play() and not s.can_act() and m.team_skaters(0).size() == 2 and m.phase == Match.Phase.PLAY,
			"#563: ... he is off the ice and play goes on, two against three")
	var took := -1
	for k in 600:
		m.step(_bots(m))
		if took < 0 and m.puck.holder >= 0:
			took = m.puck.holder
	t.ok(took >= 0 and took != 2 and absf(s.pos.z) > Rink.HALF_L, "#563: ... and somebody else has it (%d)" % took)


## The centre leaves during the faceoff: before the puck drops and once it has.
func _leaves_the_draw() -> void:
	var ok := true
	for late in [false, true]:
		var m := _match([])
		while late and not m.drop:
			m.step(_none(m))
		m.sit_out(1, true)
		var c := m.centre(0)
		ok = ok and c.id == 2 and int(m.draw_c[0]) == 2 and Vector2(c.pos.x, c.pos.z).length() < 2.5 and int(m.draw_c[1]) == 4
		m.sit_out(1, false)      # and straight back: his place again before the drop, not the dot after it
		ok = ok and int(m.draw_c[0]) == (2 if late else 1) and absf(m.skaters[1].pos.z) < Rink.HALF_L
		for k in 900:
			if m.phase == Match.Phase.PLAY:
				break
			m.step(_bots(m))
		ok = ok and m.phase == Match.Phase.PLAY
	t.ok(ok, "#563: the centre leaves during a faceoff: the next one takes it")
	var e := _match([0, 1, 2])
	while not e.drop:
		e.step(_none(e))
	e.sit_out(0, false)
	t.ok(int(e.draw_c[0]) == 0 and Vector2(e.skaters[0].pos.x, e.skaters[0].pos.z).length() < 2.5,
			"#563: the first of an empty side to come on takes the draw")


## Let back in during play: by the boards at his own blue line, onside, clear of everybody, skating at once.
func _comes_back() -> void:
	var bad := []
	for id in 6:
		for x in [-8.0, 8.0]:
			var m := _match([id])
			_to_play(m)
			m.puck.pos = Vector3(x, m.puck.rest_y(), 0.0)
			var s := m.skaters[id]
			var sg := Rink.attack_sign(s.team)
			var o := m.skaters[(id + 1) % 3 + 3 * s.team]
			o.pos = Vector3(-signf(x) * (Rink.HALF_W - 1.5), 0.0, -sg * (Rink.BLUE_Z + 1.0))     # (one is standing there)
			m.sit_out(id, false)
			var p := s.pos
			if m.sits_out(id) or s.out_of_play() or Match.over_line(s) or p.z * sg > -Rink.BLUE_Z or p.z * sg < -Rink.BLUE_Z - 3.0 \
					or p.x * x > 0.0 or p.distance_to(o.pos) < 1.2 or Rink.keep_in(p, Rink.SKATER_R)["hit"]:
				bad.append([id, x, p])
			var its := _none(m)
			(its[id] as Intent).move = Vector3(0.0, 0.0, sg)
			for k in 60:
				m.step(its)
			if s.pos.distance_to(p) < 1.0:
				bad.append([id, "stuck"])
	t.ok(bad.is_empty(), "#563: back in during play: at his own blue line, clear and onside, and he skates (%s)" % [bad.slice(0, 3)])
	var g := _match([])
	g.sit_out(6, true)
	g.sit_out(-1, true)
	g.sit_out(9, true)
	t.ok(not g.sits_out(6) and not g.sits_out(-1) and not g.sits_out(9), "#563: a goalie never sits out")


## Whatever he was doing or holding up ends as he goes, and he comes back with none of it.
func _everything_ends() -> void:
	var m := Match.new([["druid", "cleric", "rogue"], ["bulwark", "ranger", "sorcerer"]], ["realm", "greenskins"], {}, 1)
	_to_play(m)
	m.skaters[4].rooted = 2.0                 # the Druid's roots on the Ranger
	m.skaters[4].root_by = 0
	m.skaters[2].holy_t = 0.0                 # the Cleric's shield on the Rogue
	m.skaters[2].shield_by = 1
	m.skaters[2].smoke_t = 1.0                # the Rogue's smoke
	m.skaters[3].storm_t = 3.0                # the Bulwark's blizzard
	m.skaters[1].chill_t = 2.0
	m.skaters[1].chill_by = 3
	m.puck.frozen = 2.0                       # the Sorcerer's ice
	m.puck.frozen_by = 5
	m.skaters[4].arrow_t = 0.1
	for s in m.skaters.slice(0, 6):
		s.charge_t = 0.3
		s.stun = 1.0
	m.skaters[0].set_state(Skater.State.HEADLESS)
	for id in 6:
		m.sit_out(id, true)
	var clean := m.skaters.slice(0, 6).all(func(s: Skater) -> bool:
		return s.state == Skater.State.SKATE and s.charge_t < 0.0 and s.stun == 0.0 and s.rooted == 0.0 and s.holy_t < 0.0 \
				and s.smoke_t < 0.0 and s.storm_t == 0.0 and s.chill_t == 0.0 and s.arrow_t < 0.0)
	t.ok(clean and m.puck.frozen == 0.0, "#563: roots, shield, smoke, blizzard, ice, arrow and wind-up all end with whoever leaves")
	for k in 600:
		m.step(_bots(m))
	t.ok(m.skaters[0].sitting and m.skaters[0].out_of_play() and m.phase == Match.Phase.PLAY, "#563: one who was headless as he left doesn't come back by himself")


## Nothing aims at, passes to or counts one sitting out, wherever he is put.
func _not_there() -> void:
	var m := _match([])
	_to_play(m)
	for s in m.skaters.slice(0, 6):
		s.pos = Vector3(-10.0 + s.id * 2.0, 0.0, -20.0)
	var me := m.skaters[1]
	var mate := m.skaters[2]
	me.pos = Vector3.ZERO
	me.facing = 0.0
	m.give_puck(me)
	mate.pos = Vector3(0.0, 0.0, Rink.BLUE_Z + 3.0)
	var from := Vector3(0.0, 1.0, -3.0)
	var dir := (mate.pos + Vector3(0.0, 1.0, 0.0) - from).normalized()
	var seen := [int(Aim.resolve(m, me, from, dir).get("who", -1)), m.offside_skaters(0).size()]
	m.sit_out(2, true)
	mate.pos = Vector3(0.0, 0.0, Rink.BLUE_Z + 3.0)          # (put back on the ice by hand: still nobody)
	var now := [int(Aim.resolve(m, me, from, dir).get("who", -1)), m.offside_skaters(0).size()]
	t.ok(seen == [2, 1] and now == [-1, 0], "#563: the crosshair and the offside rule see him before he sits out, not after (%s, %s)" % [seen, now])
	mate.pos = me.pos + Vector3(0.3, 0.0, 0.3)
	var its := _none(m)
	var p := me.pos
	m.step(its)
	t.ok(me.pos.distance_to(p) < 0.02 and m.puck.holder == 1, "#563: ... and nobody bumps into him")


## The state over the wire: what a mid-match joiner's keyframe and the snapshots after it carry, there and back again.
func _wire() -> void:
	var host := _match([0, 5])
	for k in 400:
		host.step(_bots(host))
	host.sit_out(4, true)
	var client := _match([])
	var snap := NetSnap.new()
	var known: Array = []
	var ok := true
	var send := func(seq: int, full: bool) -> void:
		var b := StreamPeerBuffer.new()
		b.data_array = snap.encode(NetSnap.grab(host), seq, full)
		ok = NetSnap.decode(b, known) and ok
		NetSnap.apply(client, known)
	send.call(0, true)
	var out := client.skaters.map(func(s: Skater) -> bool: return s.sitting)
	t.ok(out == [true, false, false, false, true, true, false, false] and client.centre(1).id == 3 and client.sits_out(4)
			and client.skaters[4].pos.distance_to(host.skaters[4].pos) < 0.05, "#563: a keyframe tells a PC that joins mid-match who is out")
	host.sit_out(0, false)
	send.call(1, false)
	t.ok(not client.sits_out(0) and client.sits_out(5) and client.skaters[0].pos.distance_to(host.skaters[0].pos) < 0.05,
			"#563: ... and the next snapshot who came back")


## On his own PC a skater isn't guessed ahead while he sits out (he would be drawn skating off along the bench), and is
## again once he's back.
func _own_skater() -> void:
	var os: RefCounted = preload("res://tests/own_skater_tests.gd").new(t)
	var go := func(_n: int) -> Intent:
		var it := Intent.new()
		it.aim = Vector3(0, 0, 1)
		it.move = Vector3(0, 0, 1)
		return it
	var r: Dictionary = os._play(os._match(), go, 200, Callable(), func(k: int, m: Match) -> void:
		if k == 60 or k == 120:
			m.sit_out(1, k == 60))
	var bench := Match.bench_spot(1, -Rink.attack_sign(0))
	var off := 0.0
	for n in range(80, 118):
		off = maxf(off, r.drawn[n].pos.distance_to(bench))
	var own: OwnSkater = r.own
	t.ok(off < 0.01 and own.ones[1].mine and r.drawn[200].pos.distance_to(bench) > 10.0,
			"#563: on his own PC he stays on the bench till he's back (%.2f m)" % off)


## Drawn: his model goes with him, and his row on the scoreboard unless he did something.
func _drawn() -> void:
	var m := _match([2])
	var v := SkaterView.new()
	var hid := v.absent(m.skaters[2]) and not v.visible
	var board := ScoreBoard.new()
	t.root.add_child(board)
	board.show_match(m, {})
	var rows: Array = board._rows[0].map(func(r: Dictionary) -> bool: return r.panel.visible)
	m.sit_out(2, false)
	hid = hid and not v.absent(m.skaters[2])
	board.show_match(m, {})
	var all: bool = board._rows[0].all(func(r: Dictionary) -> bool: return r.panel.visible)
	t.ok(hid and v.visible and rows.count(false) == 1 and all, "#563: he isn't drawn, nor his empty row on the scoreboard, till he's back")
	v.free()
	board.free()
