class_name ClericBot
extends RefCounted
## How a bot Cleric uses her guided shot (#481, the owner: "for both cleric and rift maker give bots strategies to take
## advantage of the curve"). Three things: WHERE she aims it (aim: which post, how wide, how high), WHEN it beats her
## plain shot (good_moment: only then does she arm it, and shoot it), and SETTING IT UP (_set_up: with Y ready and
## room she carries the puck to a spot it works from). Match._guided_shot flies it; Bot._guided_at calls this. Every draw
## is the match's RNG. The numbers are Claude's, measured one shooter against the goalie (docs/classes/cleric.md).

# Where. The goalie takes a bending puck to have come round further than it has (Goalie.curve_off), so the wide way is out
# past the post on the side AWAY from her, back across him: he slides the way it turns, off the post it is bound for.
const CENTRE := 1.5            # m either side of the middle: no far post there; the side the goalie leaves (Bot._shot_spot)
const WIDE_NEAR := 0.45        # rad outside the corner she aims at NEAR m and closer (26 degrees) ...
const WIDE_FAR := 0.8          # ... and from FAR m on (46; Match.GUIDE_OFF is the most that counts)
const NEAR := 8.0
const FAR := 11.0
const LANE := 1.0              # m: an opponent skater this close to the curve, now or in LANE_T s, is in its way
const LANE_T := 0.35
const LANE_MATE := 0.7         # m: ... and a mate this close (their man in front of the net)
# Her misses (the corner is the magic's, so shaky hands alone cost a guided shot nothing): how wide she means to go is off by
# this much (rad, a normal spread), and this often she reads the goalie wrong and takes the other post. By level, Expert first.
const WIDE_OFF := [0.18, 0.22, 0.27, 0.33]
const WRONG := [0.15, 0.22, 0.31, 0.42]
# When. From NEAREST to FURTHEST m, no sharper than SHARP: the drill's plain shot is as good closer in and in front of the net
# (within PLAIN m and PLAIN_A of straight out, the lane open), and past FURTHEST he has the time to read the curve.
const NEAREST := 7.0
const FURTHEST := 16.0
const PLAIN := 9.0
const PLAIN_A := 0.35          # rad (20 degrees)
const SHARP := 1.05            # rad off straight out (60 degrees)
const CHANCE := 0.5            # a tick in a good moment: Y
# Setting it up: with Y ready, nobody within ROOM m and the puck had under PATIENCE s, she carries it to SPOT_R m out, SPOT_A rad
# off straight out, on the side she is on, instead of to the slot.
const ROOM := 2.5
const PATIENCE := 3.0
const LOOK := 19.0             # m from the net: from here in
const SPOT_R := 9.0
const SPOT_A := 0.4            # (23 degrees)
const AT := 1.5                # m: this near it is there


## Where she aims the armed shot: a point on the goal line, wide of the post, low (it curves in to that low corner).
static func aim(m: Match, s: Skater) -> Vector3:
	var w := _mind(m, s)
	var way := path(m, s, far_side(m, s))
	if way.is_empty():
		way = [far_side(m, s), width(s.pos.distance_to(Rink.target_goal(s.team)))]    # (no way free: into traffic)
	var side: float = way[0]
	var wide: float = way[1]
	if bool(w["wrong"]) and curve_clear(m, s, -side, wide):
		side = -side
	return spot(m, s, side, wide + float(w["off"]))


## The curve she would shoot: [side, how wide]: the post on side `far` before the other, and the widest curve when a man
## is in the way of the usual one; [] when somebody is in the way of all four.
static func path(m: Match, s: Skater, far: float) -> Array:
	var w := width(s.pos.distance_to(Rink.target_goal(s.team)))
	for way in [[far, w], [far, WIDE_FAR], [-far, w], [-far, WIDE_FAR]]:
		if curve_clear(m, s, way[0], way[1]):
			return way
	return []


## The post the curve works for: the one away from her; in the middle, the one the goalie leaves more of.
static func far_side(m: Match, s: Skater) -> float:
	var x := s.pos.x - Rink.target_goal(s.team).x
	if absf(x) >= CENTRE:
		return -signf(x)
	return 1.0 if Bot._shot_spot(m, s).x >= Rink.target_goal(s.team).x else -1.0


## How far outside the corner she aims from `dist` m, radians: the further, the wider.
static func width(dist: float) -> float:
	return lerpf(WIDE_NEAR, WIDE_FAR, clampf(inverse_lerp(NEAR, FAR, dist), 0.0, 1.0))


## The point on the goal line `wide` radians outside the low corner on side `side` (+1 / -1 in x), as seen from her blade.
static func spot(m: Match, s: Skater, side: float, wide: float) -> Vector3:
	var c := corner(s, side)
	var from := m.blade_spot(s)
	var sg := Rink.attack_sign(s.team)
	var ahead := maxf((c.z - from.z) * sg, 0.1)
	var a := clampf(atan2((c.x - from.x) * side, ahead) + wide, -1.4, 1.4)
	var x := from.x + side * tan(a) * ahead
	if (x - Rink.target_goal(s.team).x) * side < 0.1:
		x = Rink.target_goal(s.team).x + side * 0.1      # (never past the middle: that would be the other corner)
	return Vector3(x, Match.GUIDE_LOW, c.z)


static func corner(s: Skater, side: float) -> Vector3:
	var g := Rink.target_goal(s.team)
	return Vector3(g.x + side * (Rink.NET_W * 0.5 - Match.GUIDE_IN), Match.GUIDE_LOW, g.z)


## Whether nobody (opponent or mate, the goalie aside) is in the way of the curve that leaves `wide` radians outside the corner on side `side`.
static func curve_clear(m: Match, s: Skater, side: float, wide: float) -> bool:
	var from := m.blade_spot(s)
	var c := corner(s, side)
	var way := Vector3(c.x - from.x, 0.0, c.z - from.z)
	var out := Vector3(-way.z, 0.0, way.x)                # square to it, toward the side it leaves on
	if out.x * side < 0.0:
		out = -out
	var bulge := 0.5 * tan(clampf(wide, 0.0, Match.GUIDE_OFF) * 0.5)   # the arc's height, as a share of the way
	var a := from
	for k in range(1, 6):
		var u := k / 5.0
		var b := from + way * u + out * bulge * 4.0 * u * (1.0 - u)
		for o in m.skaters:
			if o == s or o.is_goalie() or o.out_of_play():
				continue
			var room := LANE_MATE if o.team == s.team else LANE
			if Bot._seg_dist(o.pos, a, b) < room or Bot._seg_dist(o.pos + o.vel * LANE_T, a, b) < room:
				return false
		a = b
	return true


## Is this a moment her guided shot beats her plain one? In range, not too sharp, the curve free; and, close in and straight in
## front, only when somebody stands in the plain shot's lane.
static func good_moment(m: Match, s: Skater) -> bool:
	var g := Rink.target_goal(s.team)
	var depth := (g.z - s.pos.z) * Rink.attack_sign(s.team)
	var x := absf(s.pos.x - g.x)
	var dist := Vector2(x, depth).length()
	if depth < 3.0 or dist < NEAREST or dist > FURTHEST or atan2(x, depth) > SHARP:
		return false
	if dist < PLAIN and atan2(x, depth) < PLAIN_A and Bot._lane_clear(m, s, s.blade(), Vector3(g.x, 0.0, g.z), true):
		return false
	return not path(m, s, -signf(s.pos.x - g.x) if x >= CENTRE else 1.0).is_empty()


## With the puck, after Bot._carry has said what else she would do. True when it is about the guided shot.
static func carry(m: Match, s: Skater, it: Intent) -> bool:
	if s.puck_ability() != "guided" or not s.has_puck or not s.can_act() or s.had_t < 0.2 \
			or m.phase != Match.Phase.PLAY:
		return false
	if s.guide_armed:
		return _shoot(m, s, it)
	if s.ability_cd > 0.0 or BotMind.mind(m, s).has("wind") or m.silencer(s) != null:
		return false                       # (a plain shot already winding up is seen through)
	if _set_up(m, s, it):
		return true
	if not good_moment(m, s) or m.rng.randf() >= CHANCE:
		return false
	it.shoot = false
	it.power = 0.0
	it.pass_held = false
	it.check = false
	it.ability = true
	return true


## Armed: she shoots it from anywhere it can score.
static func _shoot(m: Match, s: Skater, it: Intent) -> bool:
	var g := Rink.target_goal(s.team)
	var depth := (g.z - s.pos.z) * Rink.attack_sign(s.team)
	var x := absf(s.pos.x - g.x)
	if depth < 3.0 or Vector2(x, depth).length() > Bot.GUIDE_FAR or x > depth * 1.9 + 2.0:
		if it.shoot:
			it.target = aim(m, s)
		return false
	it.pass_held = false
	it.check = false
	it.ability = false
	it.shoot = true
	it.shot_type = Match.WRIST
	it.power = Match.GUIDE_POWER
	it.target = aim(m, s)
	return true


## Y ready, the puck in their end and room: on to a spot the curve works from, on her side of the middle, no pass and no
## plain shot meanwhile. Not once she is there (AT m from it, or closer in than it), pressed or out of patience.
static func _set_up(m: Match, s: Skater, it: Intent) -> bool:
	var g := Rink.target_goal(s.team)
	var sg := Rink.attack_sign(s.team)
	var x := s.pos.x - g.x
	var depth := (g.z - s.pos.z) * sg
	var dist := Vector2(x, depth).length()
	if m.practice or depth < 3.0 or dist < SPOT_R or dist > LOOK or s.had_t > PATIENCE:
		return false
	var near := Bot._nearest_opponent(m, s)
	if near != null and near.pos.distance_to(s.pos) < ROOM:
		return false
	var side := signf(x) if absf(x) > 0.5 else (signf(s.vel.x) if absf(s.vel.x) > 0.5 else 1.0)
	var to := Vector3(g.x + side * SPOT_R * sin(SPOT_A), 0.0, g.z - sg * SPOT_R * cos(SPOT_A)) - s.pos
	to.y = 0.0
	if to.length() < AT:
		return false
	it.shoot = false
	it.power = 0.0
	it.pass_held = false
	it.check = false
	it.move = to.normalized()
	it.sprint = false
	return true


## What she has made up her mind about this armed shot (drawn once): {off: rad, wrong: the other post}.
static func _mind(m: Match, s: Skater) -> Dictionary:
	var w := BotMind.mind(m, s)
	if not w.has("guide") or int((w["guide"] as Dictionary)["n"]) != int(m.stats["guide_arms"][s.team]):
		var lv := clampi(m.difficulty, 1, WRONG.size()) - 1
		var miss := float(m.wits[s.team].get("miss", 1.0))       # (#306: a tournament team's)
		var off := 0.0 if m.practice else m.rng.randfn(0.0, float(WIDE_OFF[lv]) * miss)
		w["guide"] = {"n": int(m.stats["guide_arms"][s.team]), "off": off,
			"wrong": not m.practice and m.rng.randf() < float(WRONG[lv]) * miss}
	return w["guide"]
