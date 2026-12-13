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

# #102 (Sean: "the size of the goal and the size of the goalie are not right"): the net is 3.0 m wide (2.35 before) and
# both goalies are built one height (2.05 m: the head 1.2 times the crossbar, as in his photo) with wider pads and
# stance. Measured straight on with tools/skaters/goalie_cover.py (knight / troll): standing 0.70 / 0.73 m either side
# up to 1.86 m, butterfly 0.66 / 0.73 up to 1.45 m, the pads reaching 1.0-1.1 m either side along the ice. A wider net
# is, to the goalie, every shooter standing closer: the bots' hard shots just inside the posts went in nearly every
# time (save % 10). So it slides and reaches NET_GREW times faster and further, and plays OUT_MORE times further out
# from its goal line (the top of its crease, cutting the angle as an NHL goalie does): save % 78 (docs/DESIGN.md,
# "The net").
const NET_GREW := 3.0 / 2.35   # the net's width against #11's
const OUT_MORE := 1.45         # how much further out than before it plays in front of its net (Claude's tuning, #102)
const SPEED := 5.55 * NET_GREW # m/s across the crease (5.2 before #11's net; x1.07 with its width, then x NET_GREW)
const ACCEL := 32.0
# The box is the goalies as drawn (#11; #102 measured again): their silhouettes straight on, one box for both.
const BODY_W := 0.72           # half widths: standing (0.54 in the 2.35 m net) ...
const FLY_W := 0.93            # ... in the butterfly, the pads flared (0.73)
const BODY_H := 1.86           # standing: the top of the head, over the crossbar (1.7)
const FLY_H := 1.2             # the butterfly: where the shoulders and the glove stop (the head 1.45)
const REACT := 0.17            # s before it starts reaching for a shot
const REACH_RATE := 2.78 * NET_GREW   # m/s of reach after that (these two grew with the net's width: 2.6, 0.38 before #11)
const REACH_MAX := 0.41 * NET_GREW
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
	if go:
		tgt = Vector3(p.x, 0.0, p.z) - (Vector3(p.x, 0.0, p.z) - goal).normalized() * 0.4   # its body over the puck
	elif not line.is_empty():
		tgt = line["at"]
	elif not behind:
		var dir := Vector3(p.x, 0.0, p.z) - goal
		var dist := dir.length()
		dir /= maxf(dist, 0.01)
		var depth := clampf(0.45 + 0.05 * dist, 0.5, 1.3) * OUT_MORE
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
	var depth := minf(clampf(0.45 + 0.05 * dist, 0.5, 1.3) * OUT_MORE, ahead)
	var t := (ahead - depth) / come         # s until the puck is that far out
	var at := Vector3(pk.pos.x + v.x * t, 0.0, goal.z + out * depth)
	return {"at": at, "face": -v}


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
