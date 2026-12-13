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
## A catch or a cover blows the whistle (Match.whistle): it holds the puck until the faceoff in its zone (#28).
## A shot on its way (#99, Sean: "if you aim the puck at the space between his foot and the goal it will go in 100% of
## the time, no matter how slow the puck is going or from how far away"): after REACT it slides to where the shot will
## cross its crease (`shot_line`) and squares up to it, facing back along the puck's path, instead of following the
## puck and turning to keep facing it (which turned its side to a puck sliding past its pad). Otherwise it faces out
## from the middle of its net toward the puck, so it never spins round as a puck goes by close. Its slide speed is the
## limit: a slow or far shot gives it time to get across, a hard one from close in beats it. A hard shot from far out
## it sometimes reads late (`late_read`, rolled once per shot in Match._let_go: Sean agreed long shots should sometimes go
## in), sliding and reaching LATE_T later, so a hard one to a corner from the point can still beat it.
## Cutting the angle (#105, the owner: "goalies can move further out of the paint towards the shooter to cut off the angle
## where beneficial"): with an opponent carrying the puck in shooting range, it steps out along the line from the puck to
## the middle of its net (`cut_angle`), up to CUT_MAX, further the more that line is the threat: no further than it
## could get back from to face a pass across to an open shooter (the pass, his catch and shot against its slide), nor
## than it could track a carrier skating across, nor within CUT_GAP of him. So it shuffles back in as the carrier
## closes, skates by or passes (the puck no longer on his stick, it goes back to its usual depth).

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
const COVER_SPEED := 2.5       # m/s: a loose puck on the ice slower than this can be covered (#7) ...
const COVER_REACH := 1.1       # ... when it is this close to the goalie's middle (its body and a pad or glove) ...
const COVER_GO := 1.9          # ... and it goes for one this close, if the puck is in front of the net ...
const COVER_ZONE := 3.0        # ... no further than this from the middle of the goal line (the crease and a bit)
const BEHIND := 0.2            # m: a puck less than this far out in front of the goal line counts as behind the net
const POST_IN := 0.3           # m: hugging a post, its middle is this far inside the post
const POST_OUT := 0.35         # m: and this far out in front of the goal line
const LATE_MAX := 0.6          # #99: the most likely it is to read a shot late (a hard one from far out) ...
const LATE_FAR := Vector2(8.0, 20.0)    # ... m from the net: never late from closer than the first, most from the second
const LATE_HARD := Vector2(18.0, 34.0)  # ... m/s: never late below the first, most from the second
const LATE_T := 0.3            # ... and how late, s on top of REACT before it slides to the shot
const POST_TURN := 0.5         # rad (about 29 degrees): the most it turns from up-ice toward the puck behind the net
# Cutting the angle (#105; Claude's numbers, see docs/DESIGN.md "Goalies"):
const CUT_MAX := 2.4           # m out from the middle of the goal line at most: to the crease's edge (2.35); 2.8 or
                               # more covers every shot and lifts save % to 83 (docs/DESIGN.md, "Goalies")
const CUT_NEAR := 4.0          # m: a carrier closer than this gets no step out (he would walk round it) ...
const CUT_FULL := Vector2(7.0, 12.0)    # ... the full step from the first to the second ...
const CUT_FAR := 16.0          # ... none from further out than this (time to get set again)
const CUT_GAP := 2.2           # m: it stays at least this far off the carrier
const CUT_PASS := 18.0         # m/s: the pass across it must get back from (a bot's pass is about 18) ...
const CUT_SHOT := 0.15         # ... s on top: the receiver's catch and shot (a one-timer goes at once)
const CUT_OPEN := 14.0         # m: an opponent this close to its net, in front of it, is a shooter a pass could reach
const CUT_LANE := 1.4          # m: a teammate this close to the pass's line blocks it (Bot.LANE_CLEAR)
const CUT_TRACK := 0.8         # of SPEED: it may need at most this to follow a carrier skating across


static func step(m: Match, g: Skater, dt: float) -> void:
	g.state_t += dt
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)        # +z for team 0: out from its net toward centre ice
	var p := m.puck.pos
	if g.has_puck:
		g.hold_t += dt
		g.vel = Vector3.ZERO
		return
	var tgt: Vector3
	var behind := (p.z - goal.z) * out <= BEHIND
	var go := m.phase == Match.Phase.PLAY and coverable(m, g, COVER_GO)
	if go and g.pos.distance_to(Vector3(p.x, 0.0, p.z)) < COVER_REACH and not (g.state == Skater.State.SAVE and g.state_t < 0.2):
		_cover(m, g)
		return
	var line := {} if go or behind else shot_line(m, g)
	var cut := {} if go or behind or not line.is_empty() else cut_angle(m, g)
	if go:
		tgt = Vector3(p.x, 0.0, p.z) - (Vector3(p.x, 0.0, p.z) - goal).normalized() * 0.4   # its body over the puck
	elif not line.is_empty():
		tgt = line["at"]
	elif not cut.is_empty():
		tgt = cut["at"]
	elif not behind:
		var dir := Vector3(p.x, 0.0, p.z) - goal
		var dist := dir.length()
		dir /= maxf(dist, 0.01)
		tgt = goal + dir * home_depth(dist)
	else:
		var post_x := Rink.NET_W * 0.5 - POST_IN
		tgt = goal + Vector3(clampf(p.x, -post_x, post_x), 0.0, out * POST_OUT)
	if not go and cut.is_empty():
		tgt.x = clampf(tgt.x, -Rink.NET_W * 0.5 - 0.3, Rink.NET_W * 0.5 + 0.3)
	var want := (tgt - g.pos) * 8.0
	want.y = 0.0
	if want.length() > SPEED:
		want = want.normalized() * SPEED
	g.vel = g.vel.move_toward(want, ACCEL * dt)
	g.pos += g.vel * dt
	g.pos.y = 0.0
	var look := Vector3(p.x - goal.x, 0.0, p.z - goal.z)   # out from the net's middle toward the puck (#99)
	if not line.is_empty():
		look = line["face"]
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


## A shot on its way to the goalie's net, once it has had REACT to read it: {"at": where on the shot's path to stand
## (as far out as it would stand for a puck there, at least SQUARE_MIN), "face": back along the path}; {} otherwise.
static func shot_line(m: Match, g: Skater) -> Dictionary:
	var pk := m.puck
	if not pk.loose() or pk.in_goal >= 0 or pk.shot_by < 0 or pk.flight_t < REACT + pk.read_late:
		return {}
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var v := Vector3(pk.vel.x, 0.0, pk.vel.z)
	var come := -v.z * out                  # m/s toward the goal line
	if come < 2.0:
		return {}
	var ahead := (pk.pos.z - goal.z) * out  # m out in front of the goal line
	if ahead <= BEHIND:
		return {}
	var cross_x := pk.pos.x + v.x * ahead / come
	if absf(cross_x - goal.x) > Rink.NET_W * 0.5 + 0.6:
		return {}                           # going wide
	var dist := Vector3(pk.pos.x - goal.x, 0.0, ahead).length()
	var depth := minf(home_depth(dist), ahead)
	var now := (g.pos.z - goal.z) * out
	if now > 1.4:
		depth = minf(now, ahead)              # out cutting the angle (#105): it squares up where it is
	var t := (ahead - depth) / come         # s until the puck is that far out
	var at := Vector3(pk.pos.x + v.x * t, 0.0, goal.z + out * depth)
	return {"at": at, "face": -v}


## How far out from the middle of its goal line a goalie stands for a puck `dist` m away, in its crease.
static func home_depth(dist: float) -> float:
	return clampf(0.45 + 0.05 * dist, 0.5, 1.3)


## Cutting the angle (#105): where team g.team's goalie should stand against the opponent carrying the puck, or {} when
## it should stay at home (nobody of theirs has it, he is out of range or too close, or he is behind the goal line).
## {"at": the spot, "depth": m out along the line from the middle of the goal line to the puck, "home": its usual depth
## there, "limit": what held it back ("full", "pass", "track", "gap")}. Pure: a person's goalie (a later ticket) can ask
## it too.
static func cut_angle(m: Match, g: Skater) -> Dictionary:
	var pk := m.puck
	if m.phase != Match.Phase.PLAY or pk.holder < 0:
		return {}
	var c := m.skaters[pk.holder]
	if c.team == g.team or c.is_goalie():
		return {}
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var at_c := Vector3(pk.pos.x, 0.0, pk.pos.z)
	if (at_c.z - goal.z) * out < 1.5:
		return {}                               # at the goal line or behind it: the post (step())
	var dir := at_c - goal
	var dist := dir.length()
	dir /= dist
	if dist < CUT_NEAR or dist > CUT_FAR:
		return {}
	var home := home_depth(dist)
	var ramp := minf(clampf((dist - CUT_NEAR) / (CUT_FULL.x - CUT_NEAR), 0.0, 1.0),
		clampf((CUT_FAR - dist) / (CUT_FAR - CUT_FULL.y), 0.0, 1.0))
	var want := lerpf(home, CUT_MAX, ramp)
	var limit := "full"
	if want > dist - CUT_GAP:
		want = dist - CUT_GAP
		limit = "gap"
	# A carrier skating across: at depth d it has to slide d / dist times his speed across to stay on his line.
	var across := (c.vel - dir * c.vel.dot(dir)).length()
	var track := CUT_TRACK * SPEED * dist / maxf(across, 0.1)
	if want > track:
		want = track
		limit = "track"
	# A pass across to an open shooter: from out there it must get to where it would stand for him in time.
	var d := want
	while d > home:
		if _back_in_time(m, g, c, goal, dir, d):
			break
		d -= 0.1
		limit = "pass"
	d = maxf(d, home)
	if d <= home + 0.05:
		return {}
	return {"at": goal + dir * d, "depth": d, "home": home, "limit": limit}


## From `depth` out on the carrier's line, can the goalie get to its spot for each open opponent a pass could reach before
## that pass arrives and he shoots?
static func _back_in_time(m: Match, g: Skater, c: Skater, goal: Vector3, dir: Vector3, depth: float) -> bool:
	var out := Rink.attack_sign(g.team)
	var from := goal + dir * depth
	for o in m.team_skaters(c.team):
		if o == c or o.out_of_play() or o.tied_up():
			continue
		var op := Vector3(o.pos.x, 0.0, o.pos.z)
		if (op.z - goal.z) * out < 1.0 or op.distance_to(goal) > CUT_OPEN:
			continue
		if _lane_blocked(m, g.team, c.pos, op):
			continue
		var od := op.distance_to(goal)
		var spot := goal + (op - goal) / od * home_depth(od)
		var need := from.distance_to(spot) / SPEED + SPEED / ACCEL
		if need > c.pos.distance_to(op) / CUT_PASS + CUT_SHOT:
			return false
	return true


## Is one of team `team`'s skaters within CUT_LANE of the line from a to b (on the ice)?
static func _lane_blocked(m: Match, team: int, a: Vector3, b: Vector3) -> bool:
	var ab := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var l2 := ab.length_squared()
	for s in m.team_skaters(team):
		if s.out_of_play() or s.tied_up():
			continue
		var ap := Vector3(s.pos.x - a.x, 0.0, s.pos.z - a.z)
		var t := clampf(ap.dot(ab) / maxf(l2, 0.01), 0.0, 1.0)
		if (ap - ab * t).length() < CUT_LANE:
			return true
	return false


## The chance the goalie reads a shot from `dist` m out at `speed` m/s late (#99): none from close in or for a soft
## shot, up to LATE_MAX for a hard one from far out.
static func late_read(dist: float, speed: float) -> float:
	var far := clampf((dist - LATE_FAR.x) / (LATE_FAR.y - LATE_FAR.x), 0.0, 1.0)
	var hard := clampf((speed - LATE_HARD.x) / (LATE_HARD.y - LATE_HARD.x), 0.0, 1.0)
	return LATE_MAX * far * hard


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


## Drops on a slow loose puck and holds it: the whistle.
static func _cover(m: Match, g: Skater) -> void:
	var pk := m.puck
	m.events.append({"kind": "cover", "who": g.id, "pos": pk.pos})
	m.stats["covers"][g.team] += 1
	g.set_state(Skater.State.BUTTERFLY)
	g.vel = Vector3.ZERO
	m.give_puck(g)
	g.hold_t = 0.0
	m.whistle(g, "cover")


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
		extra = clampf((pk.flight_t - REACT - pk.read_late) * REACH_RATE, 0.0, REACH_MAX)   # a late read reaches late too (#99)
	var d := pk.pos - g.pos
	var fw := g.forward()
	var lx := d.dot(g.right())
	var lz := d.dot(fw)
	if lz < -0.25 or lz > 0.45:
		return {}
	if absf(lx) > w + extra or pk.pos.y > h + extra * 0.6:
		return {}
	return {"x": lx, "y": pk.pos.y}


## Stops the puck: a high, not too hard shot or a slow puck is caught (held: the whistle), the rest rebound.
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
		m.whistle(g, "catch")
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
