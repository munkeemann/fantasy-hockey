class_name Goalie
extends RefCounted
## The goalies (bots, never people in the first build). A goalie slides across its crease to stay between the puck and
## the net, at a limited speed, so moving the puck beats it: a pass across the slot and a one-timer arrive before it gets
## over. Its body stops what hits it (Match.saves sweeps the puck against it): standing it covers BODY_W either side and
## BODY_H up; dropped into the butterfly (for low shots coming at it) wider and lower. Given time after a shot (REACT) it
## reaches further with a pad or the glove (REACH_RATE), up to REACH_MAX: a quick shot from close in gets less.
## With the puck behind its net (issue #1) it never turns round to the back boards: it drops low (the butterfly, a
## reverse-VH), hugs the post on the puck's side, keeps facing up-ice (turned at most POST_TURN toward the puck) and
## slides along the goal line to track the puck side to side, ready for a wraparound or a pass out front.
## A loose puck lying slow in front of it (a soft rebound, a dribbler; #7, the owner: "the goalie should try to cover the
## puck if they stop it and it is slow enough to be within reach") it goes for and covers: drops on it and holds it.
## A held puck goes out as a soft, short pass to a near open teammate (#7: "throws the puck way too far after a catch").

const SPEED := 5.55            # m/s across the crease (5.2 before the net grew; x1.07 with its width, #11)
const ACCEL := 32.0
# The box is the goalies as drawn (issue #11): the dark knight's and the troll's silhouettes, straight on, averaged
# (each box covers as much as they do below its top), then 1 to 3 cm wider, which leaves the NHL's share of the net
# open and keeps bot scoring near the baseline (docs/DESIGN.md, "The net"). One box for both; the troll fills more
# of it, the knight less.
const BODY_W := 0.54           # half widths: standing ...
const FLY_W := 0.73            # ... in the butterfly
const BODY_H := 1.7            # standing: over the crossbar (their shoulders)
const FLY_H := 1.2             # the butterfly: where the shoulders and the glove stop
const REACT := 0.17            # s before it starts reaching for a shot
const REACH_RATE := 2.78       # m/s of reach after that (these two grew with the net's width too: 2.6, 0.38)
const REACH_MAX := 0.41
const HOLD := 0.8              # s it holds a covered puck before passing it out
const OUTLET_MIN := 8.0        # m/s: the outlet is a soft pass, quicker the further it goes (it was 17 m/s flat, #7) ...
const OUTLET_MAX := 12.0       # ... up to this
const OUTLET_RANGE := 14.0     # m: teammates further away than this are only passed to when nobody is nearer
const COVER_SPEED := 2.5       # m/s: a loose puck on the ice slower than this can be covered (#7) ...
const COVER_REACH := 1.1       # ... when it is this close to the goalie's middle (its body and a pad or glove) ...
const COVER_GO := 1.9          # ... and it goes for one this close, if the puck is in front of the net ...
const COVER_ZONE := 3.0        # ... no further than this from the middle of the goal line (the crease and a bit)
const BEHIND := 0.2            # m: a puck less than this far out in front of the goal line counts as behind the net
const POST_IN := 0.3           # m: hugging a post, its middle is this far inside the post
const POST_OUT := 0.35         # m: and this far out in front of the goal line
const POST_TURN := 0.5         # rad (about 29 degrees): the most it turns from up-ice toward the puck behind the net


static func step(m: Match, g: Skater, dt: float) -> void:
	g.state_t += dt
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)        # +z for team 0: out from its net toward centre ice
	var p := m.puck.pos
	if g.has_puck:
		g.hold_t += dt
		g.vel = Vector3.ZERO
		if g.hold_t >= HOLD and m.phase == Match.Phase.PLAY:
			_outlet(m, g)
		return
	var tgt: Vector3
	var behind := (p.z - goal.z) * out <= BEHIND
	var go := m.phase == Match.Phase.PLAY and coverable(m, g, COVER_GO)
	if go and g.pos.distance_to(Vector3(p.x, 0.0, p.z)) < COVER_REACH and not (g.state == Skater.State.SAVE and g.state_t < 0.2):
		_cover(m, g)
		return
	if go:
		tgt = Vector3(p.x, 0.0, p.z) - (Vector3(p.x, 0.0, p.z) - goal).normalized() * 0.4   # its body over the puck
	elif not behind:
		var dir := Vector3(p.x, 0.0, p.z) - goal
		var dist := dir.length()
		dir /= maxf(dist, 0.01)
		var depth := clampf(0.45 + 0.05 * dist, 0.5, 1.3)
		tgt = goal + dir * depth
	else:
		var post_x := Rink.NET_W * 0.5 - POST_IN
		tgt = goal + Vector3(clampf(p.x, -post_x, post_x), 0.0, out * POST_OUT)
	if not go:
		tgt.x = clampf(tgt.x, -Rink.NET_W * 0.5 - 0.3, Rink.NET_W * 0.5 + 0.3)
	var want := (tgt - g.pos) * 8.0
	want.y = 0.0
	if want.length() > SPEED:
		want = want.normalized() * SPEED
	g.vel = g.vel.move_toward(want, ACCEL * dt)
	g.pos += g.vel * dt
	g.pos.y = 0.0
	var look := Vector3(p.x - g.pos.x, 0.0, p.z - g.pos.z)
	if behind:
		var up_ice := atan2(0.0, out)
		var side := clampf((p.x - g.pos.x) / 1.5, -1.0, 1.0)
		g.facing = wrapf(rotate_toward(g.facing, up_ice + side * out * POST_TURN, 10.0 * dt), -PI, PI)
	elif look.length() > 0.2:
		g.facing = rotate_toward(g.facing, atan2(look.x, look.z), 10.0 * dt)
	g.stride = fmod(g.stride + dt * 1.6 * g.vel.length() / SPEED, 1.0)
	if g.state == Skater.State.SAVE and g.state_t < 0.45:
		return
	if g.state == Skater.State.CELEBRATE:
		return
	var low := _low_shot_coming(m, g, goal) or (behind and m.phase == Match.Phase.PLAY)
	var want_state := Skater.State.BUTTERFLY if low else Skater.State.GOALIE
	if g.state != want_state:
		g.set_state(want_state)


## A loose puck coming at the net low and fast enough to get there within half a second.
static func _low_shot_coming(m: Match, g: Skater, goal: Vector3) -> bool:
	var pk := m.puck
	if not pk.loose() or pk.in_goal >= 0:
		return false
	var to := goal - pk.pos
	to.y = 0.0
	var dist := to.length()
	var sp := Vector3(pk.vel.x, 0.0, pk.vel.z).dot(to / maxf(dist, 0.01))
	return sp > 9.0 and dist / sp < 0.55 and pk.pos.y < 0.6 and pk.flight_t > 0.12


## A loose puck the goalie can cover from `reach` m away: on the ice, slow, out in front of its goal line and near the
## net.
static func coverable(m: Match, g: Skater, reach: float) -> bool:
	var pk := m.puck
	if g.has_puck or not pk.loose() or pk.in_goal >= 0 or pk.pos.y > 0.3:
		return false
	if Vector3(pk.vel.x, 0.0, pk.vel.z).length() >= COVER_SPEED:
		return false
	var goal := Rink.own_goal(g.team)
	var flat := Vector3(pk.pos.x, 0.0, pk.pos.z)
	if (flat.z - goal.z) * Rink.attack_sign(g.team) <= BEHIND or flat.distance_to(goal) > COVER_ZONE:
		return false
	return g.pos.distance_to(flat) < reach


## Drops on a slow loose puck and holds it (then, after HOLD, the outlet).
static func _cover(m: Match, g: Skater) -> void:
	var pk := m.puck
	m.events.append({"kind": "cover", "who": g.id, "pos": pk.pos})
	m.stats["covers"][g.team] += 1
	g.set_state(Skater.State.BUTTERFLY)
	g.vel = Vector3.ZERO
	m.give_puck(g)
	g.hold_t = 0.0


## The goalie's box for a puck at `p` (local: x to the goalie's right, y up, z ahead): is it a save?
## Returns {} or {"x": local x, "y": height}.
static func covers(g: Skater, pk: Puck) -> Dictionary:
	if g.has_puck:
		return {}
	var fly := g.state == Skater.State.BUTTERFLY
	var w := FLY_W if fly else BODY_W
	var h := FLY_H if fly else BODY_H
	var extra := 0.22
	if pk.shot_by >= 0:
		extra = clampf((pk.flight_t - REACT) * REACH_RATE, 0.0, REACH_MAX)
	var d := pk.pos - g.pos
	var fw := g.forward()
	var lx := d.dot(g.right())
	var lz := d.dot(fw)
	if lz < -0.25 or lz > 0.45:
		return {}
	if absf(lx) > w + extra or pk.pos.y > h + extra * 0.6:
		return {}
	return {"x": lx, "y": pk.pos.y}


## Stops the puck: a high, not too hard shot is caught (held, then passed out), a slow puck is covered, the rest rebound.
static func save(m: Match, g: Skater, hit: Dictionary) -> void:
	var pk := m.puck
	var sp := pk.vel.length()
	var high := float(hit["y"]) > 0.85
	g.set_state(Skater.State.SAVE)
	g.save_dir = signf(float(hit["x"])) if absf(float(hit["x"])) > 0.15 else 0.0
	g.save_high = high
	m.events.append({"kind": "save", "who": g.id, "pos": pk.pos, "speed": sp})
	if sp < 7.0 or (high and sp < 33.0):
		m.give_puck(g)
		g.hold_t = 0.0
		return
	var out := g.forward()
	var spread := m.rng.randf_range(-1.0, 1.0)
	var dir := out.rotated(Vector3.UP, spread)
	pk.vel = dir * sp * 0.28 + Vector3(0.0, m.rng.randf_range(0.0, 2.5), 0.0)
	pk.pos = g.pos + out * 0.55 + Vector3(float(hit["x"]) * 0.5, maxf(pk.pos.y, Rink.PUCK_H), 0.0)
	pk.flight_t = 0.0
	pk.shot_by = -1
	pk.last_touch = g.id
	pk.last_team = g.team


## Passes a held puck out, softly, to an open teammate nearby (one in OUTLET_RANGE if there is one).
static func _outlet(m: Match, g: Skater) -> void:
	var best: Skater = null
	var best_score := -INF
	for s in m.team_skaters(g.team):
		if s.state == Skater.State.DOWN or s.state == Skater.State.GETUP:
			continue
		var open := 99.0
		for o in m.team_skaters(1 - g.team):
			open = minf(open, o.pos.distance_to(s.pos))
		var d := s.pos.distance_to(g.pos)
		var sc := minf(open, 6.0) - 0.3 * d - (100.0 if d > OUTLET_RANGE else 0.0)
		if sc > best_score:
			best_score = sc
			best = s
	if best == null:
		return
	var to := best.blade() + best.vel * 0.25
	to.y = 0.0
	var dist := Vector3(to.x - g.pos.x, 0.0, to.z - g.pos.z).length()
	m.release(g, to, clampf(4.0 + dist * 0.6, OUTLET_MIN, OUTLET_MAX), false)
