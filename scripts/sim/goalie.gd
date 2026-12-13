class_name Goalie
extends RefCounted
## The goalies (bots, never people in the first build). A goalie slides across its crease to stay between the puck and
## the net, at a limited speed, so moving the puck beats it: a pass across the slot and a one-timer arrive before it gets
## over. What stops the puck is where its body and limbs really are (#104, the owner: "goalies can try to make saves top
## right, bottom right, top left, bottom left, or "5 hole" by moving their limbs in that direction"): Match._saves
## sweeps the puck against its parts (`parts`: the torso, the two pads, the glove, the blocker and the stick's paddle,
## rectangles seen straight on), standing (STAND) or dropped in the butterfly (FLY). A save move (Move: the glove high
## on its left, the blocker high on its right, a pad kicked out low on either side, or the pads closed on the five-hole)
## swings one limb out that way over MOVE_OUT, holds it to MOVE_HOLD and brings it back over MOVE_BACK (`move_k`), and
## the others give way (a kicked pad drops the body; the five-hole drop opens the top corners). It can't start another
## until it's done, so a wrong guess is a goal. The AI picks its move toward where it reads the shot will cross it
## (`ai_move`), REACT (plus a little either way, READ_JITTER) after the shot and with READ_ERR of error in its read, so
## a quick shot from close in or one to a corner it misjudges still goes in. The glove catches (CATCH_MAX), the chest
## smothers a softer one (CHEST_MAX); the blocker and the pads only stop.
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

const SPEED := 5.55            # m/s across the crease (5.2 before the net grew; x1.07 with its width, #11)
const ACCEL := 32.0
const REACT := 0.17            # s before it moves for a shot (#104: its save move; #99: it slides to the shot)
# The goalie's parts (#104), seen straight on: {name: [x from, x to, y from, y to]}, x to its right, y up, metres from
# the middle of its skates. Standing they leave about the NHL's share of the net open, as the one box did before
# (issue #11; docs/DESIGN.md, "The net"); the glove is on its left (both goalies catch left: the clips hold it there).
const STAND := {
	"glove": [-0.74, -0.36, 0.70, 1.15], "blocker": [0.36, 0.64, 0.55, 1.00], "torso": [-0.34, 0.34, 0.55, 1.70],
	"pad_l": [-0.55, -0.07, 0.0, 0.62], "pad_r": [0.07, 0.55, 0.0, 0.62], "stick": [-0.15, 0.30, 0.0, 0.10],
}
const FLY := {                 # dropped in the butterfly (behind its net, covering): wide pads on the ice, lower
	"glove": [-0.75, -0.38, 0.50, 1.00], "blocker": [0.38, 0.68, 0.38, 0.82], "torso": [-0.38, 0.38, 0.38, 1.25],
	"pad_l": [-0.90, 0.0, 0.0, 0.38], "pad_r": [0.0, 0.90, 0.0, 0.38], "stick": [-0.15, 0.30, 0.0, 0.10],
}
enum Move { NONE, GLOVE, BLOCKER, PAD_L, PAD_R, FIVE }
const MOVE_NAMES := ["none", "glove", "blocker", "pad_l", "pad_r", "five"]   # (play logs, events)
# Each move's parts at full stretch (the parts it doesn't name stay where they stand). The glove and the blocker reach
# the top corners; a pad kicks out flat along the ice to the post, the body dropping that way; the five-hole drop
# closes the pads in the middle and brings the shoulders down.
const OUT := {
	Move.GLOVE: {"glove": [-1.10, -0.42, 0.70, 1.60], "torso": [-0.44, 0.30, 0.55, 1.70]},
	Move.BLOCKER: {"blocker": [0.42, 1.05, 0.62, 1.55], "torso": [-0.30, 0.44, 0.55, 1.70]},
	Move.PAD_L: {"pad_l": [-1.15, -0.05, 0.0, 0.48], "pad_r": [0.05, 0.50, 0.0, 0.50], "torso": [-0.44, 0.30, 0.45, 1.50],
		"glove": [-0.80, -0.40, 0.55, 1.00]},
	Move.PAD_R: {"pad_r": [0.05, 1.15, 0.0, 0.48], "pad_l": [-0.50, -0.05, 0.0, 0.50], "torso": [-0.30, 0.44, 0.45, 1.50],
		"blocker": [0.40, 0.72, 0.45, 0.88]},
	Move.FIVE: {"pad_l": [-0.85, 0.02, 0.0, 0.42], "pad_r": [-0.02, 0.85, 0.0, 0.42], "torso": [-0.38, 0.38, 0.35, 1.30],
		"glove": [-0.72, -0.38, 0.52, 1.00], "blocker": [0.38, 0.66, 0.40, 0.84], "stick": [-0.20, 0.20, 0.0, 0.10]},
}
const MOVE_OUT := 0.12         # s from the start of a move to the limb all the way out ...
const MOVE_HOLD := 0.45        # ... held out until this long after the start ...
const MOVE_BACK := 0.2         # ... then back to the stance over this
const MOVE_SLIDE := [1.0, 0.6, 0.6, 0.35, 0.35, 0.3]   # of SPEED it can still slide during each move (none first)
const READ_JITTER := 0.05      # s: the AI's reaction is REACT give or take this, a fresh roll each shot
const READ_ERR := 0.10         # m: how far off the AI reads where the shot will cross it (the spread of a normal roll)
const HIGH_Y := 0.55           # m: the AI goes with a hand for a shot crossing it higher than this ...
const MIDDLE_X := 0.3          # ... unless it's this close to its middle (the chest takes it) ...
const FIVE_X := 0.18           # ... and with the pads closed for a low one this close to its middle
const CATCH_MAX := 33.0        # m/s: the glove catches a shot slower than this (any part a puck slower than 7) ...
const CHEST_MAX := 33.0        # ... and one into its chest (higher than CHEST_Y) slower than this is smothered there
const CHEST_Y := 0.85
const LOOSE_GROW := 0.15       # m: a puck that isn't a shot (a rebound, a pass) is stopped this much wider of its parts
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
# A person in goal (#103, the owner: "add a goalie mode where the user can play as the goalie"; person_step).
const HOLD_MAX := 3.0          # s a person's goalie may hold a caught puck before the whistle goes by itself
const PERSON_RANGE := 3.0      # m: how far from the middle of its goal line a person can take it ...
const PERSON_WIDE := 0.6       # ... and how far past either post (x), always in front of the goal line ...
const PERSON_AHEAD := 0.3      # ... by at least this much
const CLEAR_SPEED := 26.0      # m/s: LT's clear, a hard lifted puck up the ice ...
const CLEAR_LIFT := 0.22       # ... this many radians above the ice (about 13 degrees: under the glass, over sticks)
const PLAY_SPEED := 4.0        # m/s: A takes a loose puck slower than this within COVER_REACH onto the stick


static func step(m: Match, g: Skater, dt: float, it: Intent = null) -> void:
	g.state_t += dt
	if g.move_t >= 0.0:
		g.move_t += dt
		if g.move_t >= MOVE_HOLD + MOVE_BACK:
			g.move_t = -1.0
			g.save_move = Move.NONE
	# #103: a person's goalie (an intent with an aim ray: a person's camera) plays from their intent; without one (a
	# bot's goalie, a person gone or away online) the AI below plays it exactly as before.
	g.played = g.human >= 0 and it != null and it.aim != Vector3.ZERO
	if g.played:
		person_step(m, g, dt, it)
		return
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
		var depth := clampf(0.45 + 0.05 * dist, 0.5, 1.3)
		tgt = goal + dir * depth
	else:
		var post_x := Rink.NET_W * 0.5 - POST_IN
		tgt = goal + Vector3(clampf(p.x, -post_x, post_x), 0.0, out * POST_OUT)
	if not go:
		tgt.x = clampf(tgt.x, -Rink.NET_W * 0.5 - 0.3, Rink.NET_W * 0.5 + 0.3)
	var want := (tgt - g.pos) * 8.0
	want.y = 0.0
	var top := SPEED * (float(MOVE_SLIDE[g.save_move]) if g.move_t >= 0.0 else 1.0)
	if want.length() > top:
		want = want.normalized() * top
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
	if m.phase == Match.Phase.PLAY:
		ai_move(m, g)
	if g.move_t >= 0.0:
		return
	if g.state == Skater.State.CELEBRATE:
		return
	var low := behind and m.phase == Match.Phase.PLAY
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
	var depth := minf(clampf(0.45 + 0.05 * dist, 0.5, 1.3), ahead)
	var t := (ahead - depth) / come         # s until the puck is that far out
	var at := Vector3(pk.pos.x + v.x * t, 0.0, goal.z + out * depth)
	return {"at": at, "face": -v}


## The chance the goalie reads a shot from `dist` m out at `speed` m/s late (#99): none from close in or for a soft
## shot, up to LATE_MAX for a hard one from far out.
static func late_read(dist: float, speed: float) -> float:
	var far := clampf((dist - LATE_FAR.x) / (LATE_FAR.y - LATE_FAR.x), 0.0, 1.0)
	var hard := clampf((speed - LATE_HARD.x) / (LATE_HARD.y - LATE_HARD.x), 0.0, 1.0)
	return LATE_MAX * far * hard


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


## The AI's save move (#104): REACT (give or take READ_JITTER) after a shot it reads where the puck will cross it, off
## by READ_ERR, and starts the move toward there (`move_for`), once a shot. A shot it reads late (#99) it moves for late.
static func ai_move(m: Match, g: Skater) -> void:
	var pk := m.puck
	if g.played or not pk.loose() or pk.shot_by < 0 or pk.in_goal >= 0:
		g.read_at = -1.0
		return
	if pk.flight_t <= 0.0:
		g.read_at = REACT + pk.read_late + m.rng.randf_range(-READ_JITTER, READ_JITTER)   # a new shot
		return
	if g.read_at < 0.0 or pk.flight_t < g.read_at or g.move_t >= 0.0:
		return
	g.read_at = -1.0
	var at := cross(g, pk)
	if at.x == INF:
		return
	at += Vector2(m.rng.randfn(0.0, READ_ERR), m.rng.randfn(0.0, READ_ERR))
	var mv := move_for(at.x, at.y)
	if mv != Move.NONE:
		start_move(g, mv)


## Where a puck flying on (gravity, no drag) crosses the goalie's front, in its own terms (x to its right, y up), or
## Vector2(INF, INF) when it isn't coming at it.
static func cross(g: Skater, pk: Puck) -> Vector2:
	var fw := g.forward()
	var ahead := (pk.pos - g.pos).dot(fw)
	var come := -pk.vel.dot(fw)
	if come < 2.0 or ahead < -0.2:
		return Vector2(INF, INF)
	var t := maxf(ahead, 0.0) / come
	var at := pk.pos + pk.vel * t
	if pk.airborne() or pk.vel.y > 0.5:
		at.y = maxf(pk.pos.y + pk.vel.y * t - 0.5 * Puck.GRAVITY * t * t, pk.rest_y())
	return Vector2((at - g.pos).dot(g.right()), at.y)


## The move for a puck crossing at (x, y): a hand high, a pad low, the five-hole low in the middle; none for one at the
## chest.
static func move_for(x: float, y: float) -> int:
	if y > HIGH_Y:
		if absf(x) < MIDDLE_X:
			return Move.NONE
		return Move.GLOVE if x < 0.0 else Move.BLOCKER
	if absf(x) < FIVE_X:
		return Move.FIVE
	return Move.PAD_L if x < 0.0 else Move.PAD_R


## Starts save move `mv` (`at` s into it), unless one is under way. Returns whether it did.
static func start_move(g: Skater, mv: int, at := 0.0) -> bool:
	if g.move_t >= 0.0 or mv <= Move.NONE or mv > Move.FIVE or g.has_puck:
		return false
	g.save_move = mv
	g.move_t = at
	g.save_dir = -1.0 if mv in [Move.GLOVE, Move.PAD_L] else (1.0 if mv in [Move.BLOCKER, Move.PAD_R] else 0.0)
	g.save_high = mv in [Move.GLOVE, Move.BLOCKER]
	g.set_state(Skater.State.SAVE)
	return true


## How far out a move's limb is `t` s into it: 0 (in the stance) .. 1 (all the way out).
static func move_k(t: float) -> float:
	if t < 0.0 or t >= MOVE_HOLD + MOVE_BACK:
		return 0.0
	if t < MOVE_OUT:
		return smoothstep(0.0, 1.0, t / MOVE_OUT)
	if t < MOVE_HOLD:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (t - MOVE_HOLD) / MOVE_BACK)


## The goalie's parts now: {name: [x from, x to, y from, y to]} (STAND or FLY, a move's limbs part way out).
static func parts(g: Skater) -> Dictionary:
	var base: Dictionary = FLY if g.state == Skater.State.BUTTERFLY and g.move_t < 0.0 else STAND
	var k := move_k(g.move_t)
	var to: Dictionary = OUT.get(g.save_move, {}) if k > 0.0 else {}
	var out := {}
	for n in base:
		var a: Array = base[n]
		if to.has(n):
			var b: Array = to[n]
			out[n] = [lerpf(a[0], b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k)]
		else:
			out[n] = a
	return out


## Is the puck at a part of the goalie (local: x to the goalie's right, y up, z ahead)? Returns {} or {"x": local x,
## "y": height, "part": which}. A puck that isn't a shot is stopped LOOSE_GROW wider.
static func covers(g: Skater, pk: Puck) -> Dictionary:
	if g.has_puck:
		return {}
	var d := pk.pos - g.pos
	var lx := d.dot(g.right())
	var lz := d.dot(g.forward())
	if lz < -0.25 or lz > 0.45:
		return {}
	var grow := 0.0 if pk.shot_by >= 0 else LOOSE_GROW
	var y := pk.pos.y
	var ps := parts(g)
	for n in ps:
		var r: Array = ps[n]
		if lx >= float(r[0]) - grow and lx <= float(r[1]) + grow and y >= float(r[2]) and y <= float(r[3]) + grow:
			return {"x": lx, "y": y, "part": n}
	return {}


## Stops the puck: the glove catches a shot slower than CATCH_MAX, the chest smothers one slower than CHEST_MAX, any
## part holds a puck slower than 7 m/s (held: the whistle); the rest rebound: off the blocker out to its side, off the pads and the body out in front. A save with
## no move under way swings the limb that took it (only the look: the puck is already stopped).
static func save(m: Match, g: Skater, hit: Dictionary) -> void:
	var pk := m.puck
	var sp := pk.vel.length()
	var part: String = hit.get("part", "torso")
	if g.move_t < 0.0:
		start_move(g, move_for(float(hit["x"]), float(hit["y"])), MOVE_OUT * 0.8)
	g.set_state(Skater.State.SAVE)
	m.events.append({"kind": "save", "who": g.id, "pos": pk.pos, "speed": sp, "part": part,
			"move": MOVE_NAMES[g.save_move]})
	if sp < 7.0 or (part == "glove" and sp < CATCH_MAX) or (part == "torso" and pk.pos.y > CHEST_Y and sp < CHEST_MAX):
		m.give_puck(g)
		g.hold_t = 0.0
		if g.played:
			g.pass_t = -1.0   # #103: a person holds the catch (person_step): pass, clear or freeze it, HOLD_MAX at most
			return
		m.whistle(g, "catch")
		return
	var out := g.forward()
	var side := 0.0
	if part == "blocker":
		side = 1.3                          # turned away to the corner on its right
	elif part in ["pad_l", "pad_r", "glove"]:
		side = 0.6 * signf(float(hit["x"]))
	var dir := (out + g.right() * (side + m.rng.randf_range(-0.6, 0.6))).normalized()
	pk.vel = dir * sp * 0.28 + Vector3(0.0, m.rng.randf_range(0.0, 2.5), 0.0)
	pk.pos = g.pos + out * 0.55 + g.right() * float(hit["x"]) * 0.5 + Vector3(0.0, maxf(pk.pos.y, Rink.PUCK_H), 0.0)
	pk.flight_t = 0.0
	pk.shot_by = -1
	pk.last_touch = g.id
	pk.last_team = g.team

# --- A person in goal (#103) -------------------------------------------------------------------------------------------

## A person plays the goalie (#103, the owner: "add a goalie mode where the user can play as the goalie"): the left stick
## (`it.move`, turned by their camera) slides it round its crease at SPEED (MOVE_SLIDE of it during a save move), kept in
## front of its goal line, within PERSON_RANGE of the line's middle and PERSON_WIDE past the posts; it faces out from its
## net toward the puck as the AI does. `it.save` (a Move) starts a save move; `it.cover` drops on a loose puck in reach
## (the cover and the whistle, as the AI's) or freezes the one it holds. A catch is held (Goalie.save), not whistled:
## A (pass_held) charges a pass the left stick's way (straight up the ice with it centred) on the skaters' meter, LT
## (`it.shoot`, its press) clears it high up the ice that way, and after HOLD_MAX the whistle goes by itself. A on a slow
## loose puck in reach takes it onto the stick, play on.
static func person_step(m: Match, g: Skater, dt: float, it: Intent) -> void:
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var p := m.puck.pos
	var play := m.phase == Match.Phase.PLAY
	var lt_down := it.shoot and not g.lt_was
	var a_down := it.pass_held and not g.a_was
	g.lt_was = it.shoot
	g.a_was = it.pass_held
	if it.save > Move.NONE and start_move(g, it.save):
		m.events.append({"kind": "save_move", "who": g.id, "move": MOVE_NAMES[it.save]})
	if g.has_puck:
		g.vel = Vector3.ZERO
		if g.move_t < 0.0 and g.state == Skater.State.SAVE:
			g.set_state(Skater.State.GOALIE)
		if not play:
			g.pass_t = -1.0
			g.pass_charge = -1.0
			return
		g.hold_t += dt
		var way := person_way(it, out)
		g.facing = rotate_toward(g.facing, atan2(way.x, way.z), 8.0 * dt)
		if it.cover:
			m.events.append({"kind": "freeze", "who": g.id, "pos": p})
			m.whistle(g, "cover")
		elif lt_down:
			clear_puck(m, g, way)
		elif it.pass_held and (g.pass_t >= 0.0 or a_down):
			g.pass_t = g.pass_t + dt if g.pass_t >= 0.0 else 0.0
		elif not it.pass_held and g.pass_t >= 0.0:
			m.pass_puck(g, way, Match.pass_meter(g.pass_t), it.move.length() > 0.3)
			m.events[-1]["goalie"] = true
			g.pass_t = -1.0
		elif g.hold_t >= HOLD_MAX:
			m.whistle(g, "held")
		g.pass_charge = Match.pass_meter(g.pass_t) if g.has_puck and g.pass_t >= 0.0 else -1.0
		return
	g.pass_t = -1.0
	g.pass_charge = -1.0
	if play and (it.cover or a_down) and in_reach(m, g):
		if it.cover:
			_cover(m, g)
		else:
			m.give_puck(g)
			g.hold_t = 0.0
			m.events.append({"kind": "goalie_play", "who": g.id, "pos": p})
		return
	var top := SPEED * (float(MOVE_SLIDE[g.save_move]) if g.move_t >= 0.0 else 1.0)
	var want := Vector3(it.move.x, 0.0, it.move.z).limit_length(1.0) * top
	g.vel = g.vel.move_toward(want, ACCEL * dt)
	g.pos += g.vel * dt
	g.pos.y = 0.0
	keep_in_crease(g)
	var behind := (p.z - goal.z) * out <= BEHIND
	if behind:
		var side := clampf((p.x - g.pos.x) / 1.5, -1.0, 1.0)
		g.facing = wrapf(rotate_toward(g.facing, atan2(0.0, out) + side * out * POST_TURN, 10.0 * dt), -PI, PI)
	else:
		var look := Vector3(p.x - goal.x, 0.0, p.z - goal.z)
		if look.length() > 0.2:
			g.facing = rotate_toward(g.facing, atan2(look.x, look.z), 10.0 * dt)
	g.stride = fmod(g.stride + dt * 1.6 * g.vel.length() / SPEED, 1.0)
	if g.move_t >= 0.0 or g.state == Skater.State.CELEBRATE:
		return
	var want_state := Skater.State.BUTTERFLY if behind and play else Skater.State.GOALIE
	if g.state != want_state:
		g.set_state(want_state)


## Keeps a person's goalie in its crease (#103): in front of its goal line by PERSON_AHEAD, no further than PERSON_WIDE
## past either post, within PERSON_RANGE of the middle of the goal line. Its speed into a limit goes.
static func keep_in_crease(g: Skater) -> void:
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var half := Rink.NET_W * 0.5 + PERSON_WIDE
	if absf(g.pos.x - goal.x) > half:
		g.pos.x = goal.x + signf(g.pos.x - goal.x) * half
		g.vel.x = 0.0
	if (g.pos.z - goal.z) * out < PERSON_AHEAD:
		g.pos.z = goal.z + out * PERSON_AHEAD
		g.vel.z = 0.0
	var d := Vector3(g.pos.x - goal.x, 0.0, g.pos.z - goal.z)
	if d.length() > PERSON_RANGE:
		var n := d.normalized()
		g.pos = goal + n * PERSON_RANGE
		g.pos.y = 0.0
		g.vel -= n * maxf(g.vel.dot(n), 0.0)


## Which way a person's goalie passes or clears (#103): the left stick's way on the ice (`it.move`, already turned by
## the camera behind the goalie: up is up the ice), straight up the ice when it's centred; never back at its own goal
## line (turned to run along it at worst).
static func person_way(it: Intent, out: float) -> Vector3:
	var mv := Vector3(it.move.x, 0.0, it.move.z)
	if mv.length() < 0.3:
		return Vector3(0.0, 0.0, out)
	mv = mv.normalized()
	if mv.z * out < 0.15:
		mv.z = 0.15 * out
		mv = mv.normalized()
	return mv


## A loose puck a person's goalie can cover or play (#103): coverable from COVER_REACH, or any loose puck on the ice
## slower than PLAY_SPEED within COVER_REACH of its middle.
static func in_reach(m: Match, g: Skater) -> bool:
	if coverable(m, g, COVER_REACH):
		return true
	var pk := m.puck
	if not pk.loose() or pk.in_goal >= 0 or pk.pos.y > 0.3 or Vector3(pk.vel.x, 0.0, pk.vel.z).length() >= PLAY_SPEED:
		return false
	return g.pos.distance_to(Vector3(pk.pos.x, 0.0, pk.pos.z)) < COVER_REACH


## LT with the puck (#103): a hard lifted clear `way` at CLEAR_SPEED, CLEAR_LIFT above the ice. The pass event with
## "clear" and "goalie".
static func clear_puck(m: Match, g: Skater, way: Vector3) -> void:
	var v := way * CLEAR_SPEED * cos(CLEAR_LIFT) + Vector3(0.0, CLEAR_SPEED * sin(CLEAR_LIFT), 0.0)
	m._let_go(g, v, false, -1, false, 1.0)
	m.events[-1]["way"] = way
	m.events[-1]["clear"] = true
	m.events[-1]["goalie"] = true
	g.pass_t = -1.0
