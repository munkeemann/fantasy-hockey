class_name Riftweaver
extends RefCounted
## The Riftweaver (#389; a light), the owner's design:
## - Y, with or without the puck, the blink: "quickly teleport 10 ft in direction of LS. This can be used to get ahead,
##   avoid a check, or even teleport from behind the net to shoot." He is gone from where he stood and is BLINK_DIST
##   further the way the left stick points (straight ahead when it's centred), the same tick, his speed and the puck kept.
##   Never into the boards, a net (or the cage behind it) or a goalie's crease: the blink is cut short to the last spot
##   that is clear, and with less than BLINK_MIN of it, nothing happens and no wait is spent.
## - Passive, the warp: "warps the space around him like a black hole, altering vision and puck trajectories. Make it
##   visual distortion too. But a very small area, like 2 ft radius." A loose puck within WARP_R of his middle is bent
##   toward him (its way turned at up to WARP_TURN, its speed kept); the view bends the picture round him
##   (scripts/view/class_fx.gd).
## Claude's numbers, first guesses: tuned lightly with selfplay.

const BLINK_COOLDOWN := 6.0
const BLINK_DIST := 3.05        # m: the owner's 10 ft
const BLINK_MIN := 1.0          # m: shorter than this and it doesn't go
const BLINK_STEP := 0.15        # m: how finely a blocked blink is cut back
const BLINK_FX := 0.4           # s the shimmer shows where he was and where he is (Skater.blink_t)
const BOARD_ROOM := 0.55        # m his middle stays inside the boards
const CREASE_ROOM := 0.3        # m he stays out of a crease (its rim, Rink.CREASE_R, plus this)
const WARP_R := 0.61            # m: the owner's 2 ft
const WARP_TURN := 3.0          # rad/s a puck's way turns toward him at most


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


## Every tick: the shimmer's clock, and the warp's pull on a loose puck near him.
static func tick(m: Match, dt: float) -> void:
	var pk := m.puck
	for s in m.skaters:
		if not is_riftweaver(s):
			continue
		if s.blink_t >= 0.0:
			s.blink_t += dt
			if s.blink_t >= BLINK_FX:
				s.blink_t = -1.0
		var near := false
		if pk.holder < 0 and pk.in_goal < 0 and pk.frozen <= 0.0 and not s.out_of_play() and m.phase == Match.Phase.PLAY \
				and not (pk.last_touch == s.id and pk.flight_t < 0.2):
			var d := Vector3(s.pos.x - pk.pos.x, 0.0, s.pos.z - pk.pos.z)
			var flat := Vector3(pk.vel.x, 0.0, pk.vel.z)
			if d.length() < WARP_R and d.length() > 0.05 and flat.length() > 1.0:
				near = true
				var a := flat.signed_angle_to(d, Vector3.UP)
				var turned := flat.rotated(Vector3.UP, clampf(a, -WARP_TURN * dt, WARP_TURN * dt))
				pk.vel = Vector3(turned.x, pk.vel.y, turned.z)
		if near and not s.warp_in:
			m.stats["warps"][s.team] += 1
		s.warp_in = near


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
