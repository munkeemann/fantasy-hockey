class_name Riftweaver
extends RefCounted
## The Riftweaver (#389; a light), the owner's design:
## - Y, with or without the puck, the blink: "quickly teleport 10 ft in direction of LS. This can be used to get ahead,
##   avoid a check, or even teleport from behind the net to shoot." He is gone from where he stood and is BLINK_DIST
##   further the way the left stick points (straight ahead when it's centred), the same tick, his speed and the puck kept.
##   Never into the boards, a net (or the cage behind it) or a goalie's crease: the blink is cut short to the last spot
##   that is clear, and with less than BLINK_MIN of it, nothing happens and no wait is spent.
## - Passive, the warp: "warps the space around him like a black hole, altering vision and puck trajectories", and since
##   #460 "I want the puck to curve when it passes near him like it's slingshotting off his gravitational orbit": a puck
##   going by within WARP_R of his middle swings round him and leaves faster (bend, run each puck sub-step by
##   Puck.glide). Loose pucks, rebounds and the other side's passes bend for real. A shot, anyone's, and his own side's
##   passes are solved as they leave (let_go): sent off to the side by just what the bend brings back, so they still go
##   where they were sent; with no such way they fly straight. As he skates on the pull goes with him, and the puck is
##   steered back each tick by what that changes (_follow). His own shots and passes don't bend round himself. The view bends the picture round him (scripts/view/class_fx.gd).
## Claude's numbers, first guesses: tuned lightly with selfplay.

const BLINK_COOLDOWN := 9.0    # (#478; 6 at first)
const BLINK_DIST := 3.05        # m: the owner's 10 ft
const BLINK_MIN := 1.0          # m: shorter than this and it doesn't go
const BLINK_STEP := 0.15        # m: how finely a blocked blink is cut back
const BLINK_FX := 0.4           # s the shimmer shows where he was and where he is (Skater.blink_t)
const BOARD_ROOM := 0.55        # m his middle stays inside the boards
const CREASE_ROOM := 0.3        # m he stays out of a crease (its rim, Rink.CREASE_R, plus this)
const WARP_R := 3.0             # m: his well's edge (#460: it was the owner's 2 ft, less than the reach he takes a puck in)
const WARP_RIM := 0.8           # m: coming in, a puck is never bent to pass nearer than this (it would be on his stick) ...
const WARP_K := 0.32            # rad a metre travelled its way turns at the rim, straight across him, at WARP_V m/s ...
const WARP_FALL := 1.2          # ... falling to nothing at the edge by this power ...
const WARP_V := 20.0            # ... and less for a faster puck (the square root)
const WARP_SLOW := Vector2(2.0, 5.0)   # m/s: no pull on a puck slower than the first, all of it from the second
const WARP_MOST := 2.6          # rad it turns at most on one way past him
const WARP_GAIN := 0.35         # how much faster it gets for each radian it turns ...
const WARP_FASTER := 1.25       # ... this much at most ...
const WARP_VMAX := 32.0         # m/s: ... and never past this (Match.RECEIVE_MAX: a mate can still take it)
const WARP_OWN := 0.2           # s a puck he has just touched himself isn't bent
const WARP_SHOW := 0.05         # rad turned before the hum and the glow start
const SLING := 0.15             # rad turned that make a "sling" event as it leaves
# The solve (#460):
const SOLVE_OFF := 0.45         # rad off its line a shot or pass leaves at most
const SOLVE_NEAR := 0.003       # m off its spot, across and up, that is close enough at once ...
const SOLVE_CHECK := 0.025      # ... and at most, flown past the posts and boards as well: the last word
const SOLVE_WALL := 0.12       # (... and against the boards, where it comes in at another angle)
const SOLVE_STEP := 0.3         # m a sub-step of its rough flights (the real ones: Puck.SUBSTEP)
const SOLVE_T := 2.5            # s it looks ahead
const FOLLOW := 0.4             # m a tick a solved shot's well follows him (faster than he skates; after a blink it slides over)
const FOLLOW_TURN := 0.12       # rad a tick it is steered back at most


static func is_riftweaver(s: Skater) -> bool:
	return s.ability() == "blink"


## Where a blink from `s` the way `way` (flat, unit) ends, or s.pos when it can't go BLINK_MIN.
static func blink_to(s: Skater, way: Vector3) -> Vector3:
	var d := BLINK_DIST
	while d >= BLINK_MIN - 0.0001:
		var p := Vector3(s.pos.x + way.x * d, s.pos.y, s.pos.z + way.z * d)
		if clear(p):
			return p
		d -= BLINK_STEP
	return s.pos


## Whether a skater may stand at `p`: inside the boards, out of both nets (their cages) and both creases.
static func clear(p: Vector3) -> bool:
	if Rink.board_sd(p) > -BOARD_ROOM:
		return false
	for t in 2:
		var g := Rink.own_goal(t)
		if (p.z - g.z) * -signf(g.z) > -0.2 and Vector2(p.x - g.x, p.z - g.z).length() < Rink.CREASE_R + CREASE_ROOM:
			return false
		var b: Array = Rink.net_box(Rink.own_goal(t))
		var lo: Vector3 = b[0]
		var hi: Vector3 = b[1]
		if p.x > lo.x - Rink.SKATER_R and p.x < hi.x + Rink.SKATER_R and p.z > lo.z - Rink.SKATER_R and p.z < hi.z + Rink.SKATER_R:
			return false
	return true


## Y, with or without the puck: the blink.
static func blink(m: Match, s: Skater, it: Intent) -> bool:
	var way := Vector3(it.move.x, 0.0, it.move.z) if it != null else Vector3.ZERO
	way = way.normalized() if way.length() > 0.2 else s.forward()
	var to := blink_to(s, way)
	if to == s.pos:
		return false
	s.blink_from = s.pos
	s.pos = to
	s.blink_t = 0.0
	s.ability_cd = BLINK_COOLDOWN
	if s.has_puck:
		m.puck.pos = m.blade_spot(s)
		m.stats["blink_puck"][s.team] += 1
	m.stats["blinks"][s.team] += 1
	m.events.append({"kind": "blink", "who": s.id, "from": s.blink_from, "pos": to, "puck": s.has_puck})
	return true


## Every tick, before the puck moves: the shimmer's clock, the wells that pull at the puck this tick (Puck.wells), and
## whether it is swinging round him (warp_in; "warp" as it starts, "sling" as it leaves with who, pos, vel, turn).
static func tick(m: Match, dt: float) -> void:
	var pk := m.puck
	var here := any(m)
	if here:
		_set_wells(m)
	elif not pk.wells.is_empty():
		pk.wells = PackedVector3Array()
	if not here:
		return
	var on := absf(pk.rift_turn) > WARP_SHOW and not pk.wells.is_empty()
	var by := -1
	var best := INF
	for s in m.skaters:
		if not is_riftweaver(s):
			continue
		if s.blink_t >= 0.0:
			s.blink_t += dt
			if s.blink_t >= BLINK_FX:
				s.blink_t = -1.0
		var d := Vector2(s.pos.x - pk.pos.x, s.pos.z - pk.pos.z).length()
		if on and d < best and not s.out_of_play() and not m.benched.has(s.id):
			best = d
			by = s.id
	for s in m.skaters:
		if not is_riftweaver(s):
			continue
		var near := s.id == by and inside(pk)
		if near and not s.warp_in:
			m.stats["warps"][s.team] += 1
			m.events.append({"kind": "warp", "who": s.id, "pos": pk.pos})
		elif s.warp_in and not near and absf(pk.rift_turn) >= SLING and pk.holder < 0:
			m.events.append({"kind": "sling", "who": s.id, "pos": pk.pos, "vel": pk.vel, "turn": pk.rift_turn})
		s.warp_in = near


# --- The slingshot (#460) -------------------------------------------------------------------------------------------

## Is there a Riftweaver on the ice?
static func any(m: Match) -> bool:
	for s in m.skaters:
		if is_riftweaver(s):
			return true
	return false


## Can `s`'s well pull at the puck now?
static func _pulls(m: Match, s: Skater) -> bool:
	return is_riftweaver(s) and not s.out_of_play() and not m.benched.has(s.id)


## This tick's wells: none on a puck held, in a net, frozen or out of play; round where the Riftweavers stand now for a loose
## one; for one let go and not touched since, the ones it was solved round, which follow them (_follow; and for a pass,
## the other side's as they stand).
static func _set_wells(m: Match) -> void:
	var pk := m.puck
	var w := PackedVector3Array()
	if not pk.rift_lock.is_empty() and not is_equal_approx(float(pk.rift_lock["t"]), pk.flight_t):
		pk.rift_lock = {}
	if pk.holder >= 0:
		pk.rift_turn = 0.0
		pk.rift_lock = {}
	elif pk.in_goal < 0 and pk.frozen <= 0.0 and m.phase == Match.Phase.PLAY:
		var side := 2                      # whose pull at it: 2 both, -1 nobody's but the lock's
		if not pk.rift_lock.is_empty():
			_follow(m)
			w = (pk.rift_lock["at"] as PackedVector3Array).duplicate()
			side = pk.rift_lock["live"]
		for s in m.skaters:
			if (side == 2 or side == s.team) and _pulls(m, s) and not (pk.last_touch == s.id and pk.flight_t < WARP_OWN):
				w.append(Vector3(s.pos.x, WARP_GAIN, s.pos.z))
	pk.wells = w


## Is the puck in one of its wells?
static func inside(pk: Puck) -> bool:
	for w in pk.wells:
		if Vector2(w.x - pk.pos.x, w.z - pk.pos.z).length_squared() < WARP_R * WARP_R:
			return true
	return false


## One sub-step of `h` s in the puck's wells: its way over the ice turns toward the middle, more the nearer and the more
## squarely it goes by; coming in never so much that it would pass inside WARP_RIM, going away never past a circle round him; faster
## by WARP_GAIN a radian. Its height is gravity's.
static func bend(pk: Puck, h: float) -> void:
	for w in pk.wells:
		var tx := w.x - pk.pos.x
		var tz := w.z - pk.pos.z
		var d := sqrt(tx * tx + tz * tz)
		if d >= WARP_R or d < 0.05:
			continue
		var vx := pk.vel.x
		var vz := pk.vel.z
		var v := sqrt(vx * vx + vz * vz)
		if v <= WARP_SLOW.x:
			continue
		vx /= v
		vz /= v
		tx /= d
		tz /= d
		var c := vx * tx + vz * tz
		var s := vx * tz - vz * tx
		var a := atan2(s, c)
		# (coming in, no further than the step that brings it abreast of him: the turn is the same however the steps fall)
		var run := minf(v * h, d * c) if c > 0.0 else v * h
		var q := WARP_K * pow(minf((WARP_R - d) / (WARP_R - WARP_RIM), 1.0), WARP_FALL) * sqrt(WARP_V / v) * run * absf(s)
		q *= minf((v - WARP_SLOW.x) / (WARP_SLOW.y - WARP_SLOW.x), 1.0)
		var room := absf(a) - PI * 0.5
		if c > 0.0:
			room = absf(a) - asin(WARP_RIM / d) if d > WARP_RIM else 0.0
		q = minf(q, minf(room, WARP_MOST - absf(pk.rift_turn)))
		if q <= 0.0:
			continue
		q = signf(a) * q
		var was := minf(1.0 + w.y * absf(pk.rift_turn), WARP_FASTER)
		pk.rift_turn += q
		if v < WARP_VMAX:
			v = minf(v * maxf(minf(1.0 + w.y * absf(pk.rift_turn), WARP_FASTER) / was, 1.0), WARP_VMAX)
		pk.vel.x = (vx * cos(q) - vz * sin(q)) * v
		pk.vel.z = (vx * sin(q) + vz * cos(q)) * v


## Is this a shot or a pass still on the bent way it was solved for?
static func bent(pk: Puck) -> bool:
	return pk.rift_lock.get("bent", false) and is_equal_approx(float(pk.rift_lock["t"]), pk.flight_t)


## The puck flies on straight, no well pulling at it, till something touches it.
static func straight(pk: Puck) -> void:
	pk.wells = PackedVector3Array()
	pk.rift_turn = 0.0
	pk.rift_lock = {"at": PackedVector3Array(), "live": -1, "t": pk.flight_t}


## Where a person's shot is meant to go: the crosshair's point (as Match.shot_velocity has it), INF on open air (the
## solve takes the end of its straight flight then).
static func crosshair_point(m: Match, s: Skater, it: Intent) -> Vector3:
	if not any(m):
		return Vector3.INF
	var res := Aim.resolve(m, s, it.aim_from, it.aim)
	match String(res["kind"]):
		"air":
			return Vector3.INF
		"skater":
			return it.aim_from + it.aim.normalized() * float(res["t"])
	return res["point"]


## Where a pass from `from` at `v` meets skater `to` as he skates now, INF without one.
static func meet_point(m: Match, from: Vector3, v: Vector3, to: int) -> Vector3:
	if to < 0 or not any(m):
		return Vector3.INF
	var o := m.skaters[to]
	var r := Vector3(o.blade().x - from.x, 0.0, o.blade().z - from.z)
	var w := v - Vector3(o.vel.x, 0.0, o.vel.z)
	var t := clampf(r.dot(w) / maxf(w.length_squared(), 0.01), 0.0, SOLVE_T)
	return from + v * t


## A shot or a pass has just left (Kits.let_go, the puck's fields set): the wells it will swing round on its way, and
## the way it has to leave to end up where it was sent (Match.aim_pt; the end of its straight flight without one). A shot: every
## Riftweaver's but the shooter's own. A pass: his own side's (they keep its speed, so it is there when the man it is for
## is), not the passer's or the one it is for; the other side's pull at it for real. A Cleric's guided shot has her own magic.
static func let_go(m: Match, s: Skater, is_shot: bool) -> void:
	var pk := m.puck
	var pt := m.aim_pt
	m.aim_pt = Vector3.INF
	pk.rift_turn = 0.0
	pk.rift_lock = {}
	pk.wells = PackedVector3Array()
	if not any(m):
		return
	straight(pk)
	if is_shot and s.guide_armed:
		return
	if not is_shot:
		pk.rift_lock["live"] = 1 - s.team
	var at := PackedVector3Array()
	var who := PackedInt32Array()
	for o in m.skaters:
		if o == s or not _pulls(m, o) or not is_shot and o.team != s.team:
			continue
		if not is_shot and pt != Vector3.INF and o.blade().distance_to(pt) < 1.5:
			continue
		at.append(Vector3(o.pos.x, WARP_GAIN if is_shot else 0.0, o.pos.z))
		who.append(o.id)
	if at.is_empty():
		return
	var way := solve(pk, at, pt)
	if way.is_empty():
		return
	pk.vel = way["vel"]
	pk.wells = at
	pk.rift_lock["at"] = at
	pk.rift_lock["who"] = who
	pk.rift_lock["to"] = way["to"]
	if way["bent"]:
		_mark_bent(m)


## The puck in flight swings round a well on its way: the goalie reads it so, and misjudges it by a share drawn here
## (Goalie.curve_off).
static func _mark_bent(m: Match) -> void:
	m.puck.rift_lock["bent"] = true
	m.puck.curve_miss = Vector2(m.rng.randf(), 0.0)


## Each tick of a solved flight: its wells follow the Riftweavers, at most FOLLOW a tick, and the puck is steered by what
## that changes, so it still ends where it was sent. When that takes more than FOLLOW_TURN, or there is no way (he skates
## across its line), the well stays where it was this tick: the way it is on still gets there.
static func _follow(m: Match) -> void:
	var pk := m.puck
	var lock := pk.rift_lock
	if not lock.has("who"):
		return
	var to: Vector3 = lock["to"]
	var u := Vector3(to.x - pk.pos.x, 0.0, to.z - pk.pos.z)
	var d := u.length()
	if d < 0.5 or u.x * pk.vel.x + u.z * pk.vel.z <= 0.0:
		lock.erase("who")
		return
	u /= d
	var was: PackedVector3Array = lock["at"]
	var at := was.duplicate()
	var moved := false
	var close := false
	for i in at.size():
		var s := m.skaters[lock["who"][i]]
		if _pulls(m, s):
			at[i] = was[i].move_toward(Vector3(s.pos.x, was[i].y, s.pos.z), FOLLOW)
			moved = moved or at[i].distance_squared_to(was[i]) > 1e-8
		for w: Vector3 in [was[i], at[i]]:
			var on := clampf((w.x - pk.pos.x) * u.x + (w.z - pk.pos.z) * u.z, 0.0, d)
			close = close or Vector2(pk.pos.x + u.x * on - w.x, pk.pos.z + u.z * on - w.z).length() < WARP_R + 0.3
	if lock["live"] >= 0:                  # a pass the other side's well has hold of isn't steered back out of it
		for s in m.skaters:
			if s.team == lock["live"] and _pulls(m, s) and Vector2(s.pos.x - pk.pos.x, s.pos.z - pk.pos.z).length() < WARP_R:
				lock.erase("who")
				return
	if not moved:
		return
	if not close:
		lock["at"] = at
		return
	var up := pk.vel.y > 0.5 or pk.airborne()
	var k: float = lock.get("k", 1.0)      # how far its end moves for each radian it is steered, times d: kept from tick to tick
	var a := 0.0
	var b := 0.0
	var a0 := 0.0
	var e0 := 0.0
	for n in 6:
		if absf(a) > FOLLOW_TURN or absf(b) > FOLLOW_TURN:
			return
		var r := _flight(pk, _way(pk.vel, a, b), at, u, d, false, at)
		if not r["there"]:
			return
		var p: Vector3 = r["pos"]
		var e := Vector3(p.x - to.x, 0.0, p.z - to.z).dot(Vector3.UP.cross(u))
		var h := p.y - to.y if up else 0.0
		if n > 0 and absf(a - a0) > 1e-6 and (e - e0) / (a - a0) > d * 0.2:
			k = (e - e0) / (a - a0) / d
		if absf(e) < SOLVE_NEAR * 2.0 and absf(h) < SOLVE_NEAR * 2.0:
			pk.vel = _way(pk.vel, a, b)
			lock["at"] = at
			lock["k"] = k
			if not lock.get("bent", false) and float(r["near"]) < WARP_R:
				_mark_bent(m)
			return
		a0 = a
		e0 = e
		a -= e / (k * d)
		b -= h / d


## The way puck `pk` has to leave to go round the wells `at` and still pass where it would have gone straight: through `pt`,
## or the first thing its straight flight meets (`pt` INF, or behind that). {"vel", "to", "bent"} (not bent: it goes by no
## well as they stand); {} when there is no way: it flies straight then. Pure.
static func solve(pk: Puck, at: PackedVector3Array, pt := Vector3.INF) -> Dictionary:
	var v0 := pk.vel
	var u := Vector3(v0.x, 0.0, v0.z)
	if u.length() < WARP_SLOW.x:
		return {}
	u = u.normalized()
	var reach := INF
	if pt != Vector3.INF:
		reach = (Vector3(pt.x - pk.pos.x, 0.0, pt.z - pk.pos.z)).dot(u)
		if reach < 0.3:
			reach = INF
	var by := false                    # (does its straight line pass a well at all? Most don't)
	for w in at:
		var on := clampf((w.x - pk.pos.x) * u.x + (w.z - pk.pos.z) * u.z, 0.0, minf(reach, v0.length() * SOLVE_T))
		by = by or Vector2(pk.pos.x + u.x * on - w.x, pk.pos.z + u.z * on - w.z).length() < WARP_R
	var ref := _flight(pk, v0, PackedVector3Array(), u, reach, reach == INF, at)
	var to: Vector3 = ref["pos"]
	var d := Vector3(to.x - pk.pos.x, 0.0, to.z - pk.pos.z).dot(u)
	if d < 0.5:
		return {}
	if not by or float(ref["near"]) >= WARP_R:
		return {"vel": v0, "to": to, "bent": false}
	var f := func(a: float, b: float, step := Puck.SUBSTEP) -> Array:
		var r := _flight(pk, _way(v0, a, b), at, u, d, false, at, step)
		var p: Vector3 = r["pos"]
		return [Vector3(p.x - to.x, 0.0, p.z - to.z).dot(Vector3.UP.cross(u)), p.y - to.y, bool(r["there"])]
	var up := v0.y > 0.5 or pk.airborne()
	var got := _aim_off(f, d, up)
	if got.is_empty():
		return {}
	var v := _way(v0, got[0], got[1])
	var last := _flight(pk, v, at, u, d, true, at)      # the last word: the whole puck, posts and boards
	var ok := SOLVE_CHECK if reach != INF else SOLVE_WALL
	if (last["pos"] as Vector3).distance_to(to) > ok or float(last["near"]) < Match.PICK_BODY and float(ref["near"]) >= Match.PICK_BODY:
		return {}
	return {"vel": v, "to": to, "bent": true}


## `v` turned `a` rad across and `b` up, its speed kept.
static func _way(v: Vector3, a: float, b: float) -> Vector3:
	var flat := Vector3(v.x, 0.0, v.z).rotated(Vector3.UP, a)
	if b == 0.0:
		return Vector3(flat.x, v.y, flat.z)
	var e := atan2(v.y, flat.length()) + b
	return flat.normalized() * cos(e) * v.length() + Vector3(0.0, sin(e) * v.length(), 0.0)


## How far across and up to leave: [across, up], [] when there is no way. Straight at it (0) the bend carries the puck past it to
## his side; SOLVE_OFF the other way it passes it on the other: between the two lies the way round. First roughly (each new
## try where the line between the ends crosses, the ends never let go of), then in the puck's own steps.
static func _aim_off(f: Callable, d: float, up: bool) -> Array:
	var b := 0.0
	var r: Array = f.call(0.0, b, SOLVE_STEP)
	var hi := 0.0
	var ehi: float = r[0]
	if not bool(r[2]):
		return []
	var lo := -signf(ehi) * SOLVE_OFF
	r = f.call(lo, b, SOLVE_STEP)
	var elo: float = r[0]
	if not bool(r[2]) or elo * ehi > 0.0:
		return []
	var a := hi
	var e := ehi
	var slope := d
	var kept := 0                          # (which end the last try left standing: its error halved, so both close in)
	for k in 16:
		if absf(e) < 0.02:
			break
		slope = (ehi - elo) / (hi - lo)
		a = clampf(hi - ehi / slope, minf(lo, hi), maxf(lo, hi))
		r = f.call(a, b, SOLVE_STEP)
		if not bool(r[2]):
			return []
		e = r[0]
		if up:
			b -= float(r[1]) / d
		if e * ehi > 0.0:
			slope = (e - ehi) / (a - hi) if absf(a - hi) > 1e-6 else slope
			hi = a
			ehi = e
			elo *= 0.5 if kept == 1 else 1.0
			kept = 1
		else:
			slope = (e - elo) / (a - lo) if absf(a - lo) > 1e-6 else slope
			lo = a
			elo = e
			ehi *= 0.5 if kept == -1 else 1.0
			kept = -1
	var a0 := INF
	var e0 := 0.0
	var best := []                         # (its steps change with its speed: the last few mm can jump)
	var off := SOLVE_CHECK
	for k in 7:
		r = f.call(a, b, Puck.SUBSTEP)
		e = r[0]
		var h: float = r[1] if up else 0.0
		if not bool(r[2]) or absf(a) > SOLVE_OFF or absf(b) > SOLVE_OFF:
			break
		if absf(e) < SOLVE_NEAR and absf(h) < SOLVE_NEAR:
			return [a, b]
		if maxf(absf(e), absf(h)) < off:
			off = maxf(absf(e), absf(h))
			best = [a, b]
		if a0 != INF and absf(a - a0) > 1e-6 and (e - e0) / (a - a0) > d * 0.2:
			slope = (e - e0) / (a - a0)
		a0 = a
		e0 = e
		a -= e / maxf(slope, d * 0.2)
		b -= h / d
	return best


## Puck `pk` let go at `v` through the wells `at`, tick by tick as Match._puck flies it (a tick in one step once every
## well is behind it, and with `walls` nothing else near; with rough steps also before), till it has gone `reach` m along
## `u` ("there"), or with `walls` till it meets anything. {"pos", "near": how close it came to the nearest of `by`, "there"}.
static func _flight(pk: Puck, v: Vector3, at: PackedVector3Array, u: Vector3, reach: float, walls: bool,
		by: PackedVector3Array, step := Puck.SUBSTEP) -> Dictionary:
	var p := Puck.new()
	p.pos = pk.pos
	p.vel = v
	p.wells = at
	p.drag = pk.drag
	p.rift_turn = pk.rift_turn
	var ev: Array = []
	var near := INF
	var gone := 0.0
	for t in roundi(SOLVE_T / Match.DT):
		var go := p.vel.length() * Match.DT
		var n := maxi(1, ceili(go / step))
		var walled := walls and (absf(p.pos.z) > Rink.GOAL_Z - 0.3 - go or Rink.board_sd(p.pos) > -0.3 - go)
		var m := n
		if not walled:
			var free := true
			for w in at:
				free = free and Vector2(w.x - p.pos.x, w.z - p.pos.z).length() > WARP_R + go \
						and (step != Puck.SUBSTEP or (w.x - p.pos.x) * p.vel.x + (w.z - p.pos.z) * p.vel.z < 0.0)
			if free:
				m = 1
				if p.airborne():      # (one long step falls further than n short ones: made up for)
					p.pos.y += 0.5 * Puck.GRAVITY * Match.DT * Match.DT * (1.0 - 1.0 / n)
		if p.rift_turn != 0.0 and not inside(p):
			p.rift_turn = 0.0
		for k in m:
			var was := p.pos
			var g0 := gone
			if walled:
				p.sub_step(Match.DT / m, ev)
			else:
				p.glide(Match.DT / m)
			for w in by:
				near = minf(near, Vector2(p.pos.x - w.x, p.pos.z - w.z).length())
			gone = (p.pos.x - pk.pos.x) * u.x + (p.pos.z - pk.pos.z) * u.z
			if gone >= reach:
				return {"pos": was.lerp(p.pos, (reach - g0) / maxf(gone - g0, 1e-6)), "near": near, "there": true}
			if not ev.is_empty():
				return {"pos": p.pos, "near": near, "there": false}
		if p.vel.length() < 0.5:
			break
	return {"pos": p.pos, "near": near, "there": false}


# --- Bots ---------------------------------------------------------------------------------------------------------

## With the puck: blink past an opponent closing on him in front, toward their net, when it is clear.
static func bot_carry(m: Match, s: Skater, it: Intent) -> void:
	if s.ability() != "blink" or s.ability_cd > 0.0 or not s.can_act() or it.shoot or it.pass_held:
		return
	var g := Rink.target_goal(s.team)
	var to_g := Vector3(g.x - s.pos.x, 0.0, g.z - s.pos.z)
	if to_g.length() < 5.0:
		return
	for o in m.team_skaters(1 - s.team):
		if o.is_goalie() or o.out_of_play():
			continue
		var d := Vector3(o.pos.x - s.pos.x, 0.0, o.pos.z - s.pos.z)
		if d.length() < 2.6 and d.normalized().dot(to_g.normalized()) > 0.3:
			var way := to_g.normalized()
			var side := way.cross(Vector3.UP) * signf(way.cross(Vector3.UP).dot(-d) + 0.001)
			way = (way + side * 0.6).normalized()           # past him, on the side away from him
			if s.pos.distance_to(blink_to(s, way)) >= 2.0:
				it.ability = true
				it.move = way
			return


## Without the puck: blink to a loose puck 2.5-5 m off that an opponent is closer to.
static func bot_free(m: Match, s: Skater, it: Intent) -> bool:
	if s.ability() != "blink" or s.ability_cd > 0.0 or not s.can_act() or s.has_puck or m.phase != Match.Phase.PLAY:
		return false
	var pk := m.puck
	if pk.holder >= 0:
		return false
	var d := Vector3(pk.pos.x - s.pos.x, 0.0, pk.pos.z - s.pos.z)
	if d.length() < 2.5 or d.length() > 5.0:
		return false
	var nearer := false
	for o in m.team_skaters(1 - s.team):
		if not o.is_goalie() and not o.out_of_play() and o.pos.distance_to(pk.pos) < d.length():
			nearer = true
	if not nearer or s.pos.distance_to(blink_to(s, d.normalized())) < 2.0:
		return false
	it.ability = true
	it.move = d.normalized()
	return true
