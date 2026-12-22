class_name Wraparound
extends RefCounted
## The Rogue's sneak attack (#283, the owner: "Change the sneak attack to be sort of an automated wrap-around attempt ...
## as long as he's behind the opposing net and moving laterally, pressing y will cause him to wrap around the goal and try
## to sneak it into the close corner. ignore crosshair aim for this one."): Y with the puck behind the goal line he
## attacks, skating across. From there it runs by itself (Skater.State.WRAP): he skates along the back of the net and
## round the post he is heading for (_path), the puck on his stick; REACH_T before he is round it he lets go with the
## bottom hand and reaches the blade round the post (Skater.wrap_t from 0; the clips `wrap` and `wrap_b`), and at
## REACH_T slides the puck in low just inside that post. Where he aims has no say.
##
## The goalie hugs the post on the puck's side (Goalie.step), but with its own net between them it follows the puck only
## LOST s late (seen_x), give or take LOST_MORE: skated fast from the far side, the puck is round before the goalie is
## across; started slowly or close to the post, the goalie is there already. A body check, a stick check, roots, the
## whistle: anything that takes his puck or his feet ends it.
##
## Not behind the net, past the post or not moving across: nothing happens and no cooldown is spent (a "wrap_none"
## event, "why": the HUD says it). Events: "wrap" (who, side: the post's x, +1 or -1), "wrap_shot", "wrap_lost" (why).
## Numbers chosen by Claude. Only `wrap_side` and `wrap_t` live on the skater (online, replays); the path is the sim's.

const DEEP := 0.3              # m behind the goal line, at least
const FAR := 4.5               # m outside the far post he can start from (he skates the whole way behind the net)
const PAST := 0.7              # m outside the post he is heading for at most: further and he has skated past it
const MOVING := 1.5            # m/s across the rink, at least
const SPEED := 9.5             # m/s along the back of the net ...
const TURN_SPEED := 8.0        # ... and round the post
const SLOWEST := 4.0
const PUSH := 12.0             # m/s/s he gets up to them with
const LANE := Rink.NET_DEPTH + Rink.SKATER_R + 0.2   # m behind the goal line: his path along the back of the net
const END := Vector2(1.2, 0.15)      # where he lets it go from: m outside the post, m behind the goal line
const PUCK_AT := Vector2(0.02, -0.45)   # ... and the puck, round the post in front of the goal line
const IN := 0.3                # m inside the post the puck goes in
const REACH_T := 0.22          # s from the stick starting round the post to the shot (the clips')
const TIME := 0.62             # s: the clips' length; back to skating then
const SHOT_SPEED := 20.47      # m/s: a tuck, not a shot from range (16 + Match.SHOT_EXTRA, #365)
const TURN := 14.0             # rad/s the body turns
const TURN_IN := 0.5           # rad it turns in toward the net as he reaches
const LOST := 0.36             # s late the goalie follows the puck behind its net during a wrap-around ...
const LOST_MORE := 0.20        # ... up to this much more or less, rolled once
const OFF_PATH := 1.2          # m off his path (bumped): it's over


## Is the net on his stick side as he comes round the post (the clip `wrap`), or across his body, the backhand (`wrap_b`)?
static func forehand(s: Skater) -> bool:
	return s.wrap_side * Rink.attack_sign(s.team) * s.stick_side < 0.0


## Why `s` can't start one now: "" he can, "behind" (not behind the net he attacks, or past the post), "moving" (not
## skating across).
static func why_not(s: Skater) -> String:
	var at := _local(s, s.pos, signf(s.vel.x) if s.vel.x != 0.0 else 1.0)
	if at.y < DEEP or absf(at.x) > Rink.NET_W * 0.5 + FAR:
		return "behind"
	if absf(s.vel.x) < MOVING:
		return "moving"
	return "behind" if at.x > Rink.NET_W * 0.5 + PAST else ""


## Y with the puck (Match._puck_ability). Returns whether it started.
static func start(m: Match, s: Skater) -> bool:
	var why := why_not(s)
	if why != "":
		m.events.append({"kind": "wrap_none", "who": s.id, "why": why})
		m.stats["wrap_none"][s.team] += 1
		return false
	s.wrap_side = signf(s.vel.x)
	s.wrap_t = -1.0
	s.charge_t = -1.0
	s.slap_t = -1.0
	s.pass_t = -1.0
	s.set_state(Skater.State.WRAP)
	s.ability_cd = Match.SMOKE_COOLDOWN
	m.wraps[s.id] = {"path": _path(s), "at": 0.0, "v": clampf(Vector2(s.vel.x, s.vel.z).length(), SLOWEST, SPEED * 1.25),
			"late": LOST + m.rng.randf_range(-LOST_MORE, LOST_MORE), "xs": []}
	m.events.append({"kind": "wrap", "who": s.id, "side": s.wrap_side})
	m.stats["wraps"][s.team] += 1
	return true


## Each tick for a skater in State.WRAP (Match.step, after its skate): his velocity, the way he faces, the puck on the
## reaching stick, the shot.
static func step(m: Match, s: Skater, dt: float) -> void:
	var w: Dictionary = m.wraps.get(s.id, {})
	if w.is_empty():
		_over(m, s, "")
		return
	var shot := s.wrap_t >= REACH_T
	if s.wrap_t >= 0.0:
		s.wrap_t += dt
	if not shot and (not s.has_puck or s.rooted > 0.0 or m.phase != Match.Phase.PLAY):
		_over(m, s, "puck" if not s.has_puck else "held")
		return
	var out := Vector3(0.0, 0.0, -Rink.attack_sign(s.team))      # from that net toward centre ice
	var inward := Vector3(-s.wrap_side, 0.0, 0.0)
	if shot:
		# the puck is away: he glides on past the post, the stick coming back
		s.vel = s.vel.move_toward(out * 3.0 - inward * 0.5, 14.0 * dt)
		s.facing = wrapf(rotate_toward(s.facing, atan2(out.x, out.z), 5.0 * dt), -PI, PI)
		if s.wrap_t >= TIME - 0.0001:
			_over(m, s, "")
		return
	var path: PackedVector3Array = w["path"]
	var length := _length(path)
	var was := _point(path, w["at"])
	if Vector2(s.pos.x - was.x, s.pos.z - was.z).length() > OFF_PATH:
		_over(m, s, "bumped")
		return
	var left := length - float(w["at"])
	w["v"] = move_toward(float(w["v"]), TURN_SPEED if left < 3.0 else SPEED, PUSH * dt)
	w["at"] = minf(float(w["at"]) + float(w["v"]) * dt, length)
	var to := _point(path, w["at"])
	var go := Vector3(to.x - s.pos.x, 0.0, to.z - s.pos.z) / dt
	s.vel = go.limit_length(float(w["v"]) * 1.6)
	s.push = 1.0
	s.stride = fmod(s.stride + dt * Skater.STRIDE_RATE_TOP, 1.0)
	s.beat = fmod(s.beat + dt * Skater.BEAT_TOP, 1.0)
	var way := _point(path, minf(float(w["at"]) + 0.3, length)) - _point(path, maxf(float(w["at"]) - 0.1, 0.0))
	way.y = 0.0
	way = way.normalized()
	left = length - float(w["at"])
	if s.wrap_t < 0.0 and left <= float(w["v"]) * REACH_T:
		s.wrap_t = 0.0
		w["hand"] = Vector2(s.hand_f, s.hand_z)
		w["way"] = way
	if s.wrap_t >= 0.0:
		way = way.rotated(Vector3.UP, way.signed_angle_to(inward, Vector3.UP) * TURN_IN / (PI * 0.5)
				* smoothstep(0.0, REACH_T, s.wrap_t))
	s.facing = wrapf(rotate_toward(s.facing, atan2(way.x, way.z), TURN * dt), -PI, PI)
	s.lean = move_toward(s.lean, clampf(s.right().dot(inward), -1.0, 1.0) * 0.7, dt * 5.0)
	if s.wrap_t < 0.0:
		return
	# the blade goes round the post: the puck from where it rode to PUCK_AT (from where he will be this tick)
	var k := clampf(s.wrap_t / REACH_T, 0.0, 1.0)
	var spot := _world(s, Vector2(Rink.NET_W * 0.5 + PUCK_AT.x, PUCK_AT.y), s.wrap_side) - (s.pos + s.vel * dt)
	var from: Vector2 = w["hand"]
	s.hand_f = lerpf(from.x, spot.dot(s.right()) * s.stick_side, k * k)
	s.hand_z = lerpf(from.y, spot.dot(s.forward()), k)
	if s.wrap_t >= REACH_T - 0.0001:
		_shoot(m, s)


static func _shoot(m: Match, s: Skater) -> void:
	var t := s.wrap_t
	var goal := _world(s, Vector2(Rink.NET_W * 0.5 - IN, 0.0), s.wrap_side)
	var late := float((m.wraps[s.id] as Dictionary)["late"])
	m._shoot_as(Match.WRAP, 0.0)
	m.release(s, goal, SHOT_SPEED, true)
	s.state = Skater.State.WRAP        # (release sets SHOOT: his follow-through is the wrap's)
	s.wrap_t = maxf(t, REACH_T)
	m.events.append({"kind": "wrap_shot", "who": s.id, "side": s.wrap_side, "late": late})
	m.stats["wrap_shots"][s.team] += 1


## It ends: skating again (unless something already put him in another state), `why` for one that never got its shot.
static func _over(m: Match, s: Skater, why: String) -> void:
	m.wraps.erase(s.id)
	if why != "":
		m.events.append({"kind": "wrap_lost", "who": s.id, "why": why})
		m.stats["wrap_lost"][s.team] += 1
	s.wrap_t = -1.0
	s.wrap_side = 0.0
	m._dangle_clear(s)                  # the puck's spot on the blade back where it rides
	if s.state == Skater.State.WRAP:
		s.set_state(Skater.State.SKATE)


## Every tick, for all (Match.step): a wrap-around whose skater was knocked into another state is over; the goalie's
## late sight of the puck is kept.
static func upkeep(m: Match) -> void:
	for id in m.wraps.keys():
		var s := m.skaters[id]
		if s.state != Skater.State.WRAP:
			_over(m, s, "hit" if s.wrap_t < REACH_T else "")
		elif s.has_puck:
			((m.wraps[id] as Dictionary)["xs"] as Array).append(m.puck.pos.x)


## Where team `team`'s goalie thinks the puck is across its net (x) while an opponent wraps it round: where it was
## LOST s before. INF when nobody is.
static func seen_x(m: Match, team: int) -> float:
	for id in m.wraps:
		var s := m.skaters[id]
		var w: Dictionary = m.wraps[id]
		var xs: Array = w["xs"]
		if s.team != team and s.has_puck and not xs.is_empty():
			return float(xs[maxi(xs.size() - 1 - int(float(w["late"]) / Match.DT), 0)])
	return INF


# --- The path ---------------------------------------------------------------------------------------------------------

## World to (m toward the post on side `side` from the net's middle, m behind the goal line), and back.
static func _local(s: Skater, p: Vector3, side: float) -> Vector2:
	var g := Rink.target_goal(s.team)
	return Vector2(p.x * side, (p.z - g.z) * Rink.attack_sign(s.team))


static func _world(s: Skater, at: Vector2, side: float) -> Vector3:
	var g := Rink.target_goal(s.team)
	return Vector3(at.x * side, 0.0, g.z + at.y * Rink.attack_sign(s.team))


## From where he is, along the back of the net (LANE) and round the post to END, in one curve.
static func _path(s: Skater) -> PackedVector3Array:
	var half := Rink.NET_W * 0.5
	var at := _local(s, s.pos, s.wrap_side)
	var pts: Array[Vector2] = [at]
	if at.x < -half - 0.4 and at.y < LANE:
		pts.append(Vector2(-half - 0.7, LANE))      # beside the far post: round the cage's far corner first
	var turn := Vector2(half - 0.6, LANE)
	if at.x < turn.x - 0.3:
		pts.append(turn)
	var a: Vector2 = pts[-1]
	var b := Vector2(half + END.x, END.y)
	var c := Vector2(half + END.x, maxf(minf(a.y, LANE + 0.6), LANE) if a.x < half + 0.2 else a.y)
	for k in range(1, 13):
		var u := k / 12.0
		pts.append(a.lerp(c, u).lerp(c.lerp(b, u), u))
	var out := PackedVector3Array()
	for p in pts:
		out.append(_world(s, p, s.wrap_side))
	return out


static func _length(path: PackedVector3Array) -> float:
	var l := 0.0
	for k in path.size() - 1:
		l += path[k].distance_to(path[k + 1])
	return l


static func _point(path: PackedVector3Array, along: float) -> Vector3:
	for k in path.size() - 1:
		var d := path[k].distance_to(path[k + 1])
		if along <= d and d > 0.0001:
			return path[k].lerp(path[k + 1], along / d)
		along -= d
	return path[path.size() - 1]
