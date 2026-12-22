class_name Rink
extends RefCounted
## The rink's shape, in metres. x runs across the ice (side to side), z along it (end to end), y up; the ice is y = 0.
## Team 0 defends the net at -z and attacks +z; team 1 the other way. Every view and the sim read these.
##
## The boards are a rounded rectangle (HALF_W x HALF_L with CORNER_R corners) with glass on top: nothing leaves the rink.
## Each net sits on its goal line, its mouth facing centre ice, its cage NET_DEPTH deep behind the line.
##
## The rink's size is one number, SCALE (#56, the owner: "scale up the whole rink by around 10% or 15%" / "We can
## continue to refine this"): the length, width, corners, lines, faceoff circles and dots are an NHL-sized rink (60 x 26 m)
## times SCALE, and everything placed from them (faceoff line-ups, bots, cameras, the arena, the ice texture) follows.
## The nets, creases, goalies and skaters are sized to the characters and do not scale.

const SCALE := 1.125          # the rink's size against 60 x 26 m (#56): change this one number to resize it
const HALF_W := 13.0 * SCALE   # 29.25 m wide
const HALF_L := 30.0 * SCALE   # 67.5 m long
const CORNER_R := 8.5 * SCALE
const BOARD_H := 1.1           # the boards' top; the glass goes on above them
const GLASS_H := 3.4           # top of the glass above the ice (the puck bounces off the wall over it too, at any height: Puck._walls)
const GOAL_Z := 26.0 * SCALE   # the goal lines (4.5 m in from each end)
## The net was the NHL's scaled to our goalies (issue #11: 1.28 times 6 x 4 ft, 40 in deep); #102 (Sean: "the size of
## the goal and the size of the goalie are not right ... The net should extend to about 6 inches from the edge of the
## goal crease. The height of the goal seems okay"; he picked meeting in the middle) widened it to 3.0 m, about twice
## as wide as tall, and gave the crease the NHL's straight sides, CREASE_SIDE 15 cm outside each post. The goalies leave
## about the share of it open that an NHL goalie leaves of his (docs/DESIGN.md, "The net").
const NET_W := 3.0             # between the posts (inside; 2.35 before #102)
const NET_H := 1.55            # crossbar height (inside)
const NET_DEPTH := 1.3         # how far the cage reaches behind the goal line
const POST_R := 0.06
const CREASE_R := 2.35         # the goalie's crease: a half circle this far out in front of the net ...
const CREASE_SIDE := NET_W * 0.5 + 0.15   # ... cut by straight sides this far either side of the middle (#102: 6 in out from the posts)
const BLUE_Z := 8.5 * SCALE    # the blue lines (|z|)
const FACEOFF_R := 4.5 * SCALE # faceoff circles' radius
const END_DOT := Vector2(7.0, 20.0) * SCALE   # end-zone faceoff dots at (+-x, +-z)
const NEUTRAL_DOT := Vector2(7.0, 7.0) * SCALE  # neutral-zone dots at (+-x, +-z), 1.5 m (x SCALE) inside the blue lines

const PUCK_R := 0.0381         # 3 inches across
const PUCK_H := 0.0254         # 1 inch thick
const SKATER_R := 0.45         # a skater's body, for contact and the boards
const GOALIE_R := 0.7


## Which way team `team` attacks along z: +1 or -1.
static func attack_sign(team: int) -> float:
	return 1.0 if team == 0 else -1.0


## The centre of the goal line of the net team `team` defends.
static func own_goal(team: int) -> Vector3:
	return Vector3(0.0, 0.0, -GOAL_Z * attack_sign(team))


## The centre of the goal line of the net team `team` attacks.
static func target_goal(team: int) -> Vector3:
	return Vector3(0.0, 0.0, GOAL_Z * attack_sign(team))


## Signed distance from the boards on the ice plane: < 0 inside the rink, > 0 outside. `p` uses x and z.
static func board_sd(p: Vector3) -> float:
	var qx := absf(p.x) - (HALF_W - CORNER_R)
	var qz := absf(p.z) - (HALF_L - CORNER_R)
	var out := Vector2(maxf(qx, 0.0), maxf(qz, 0.0)).length()
	return out + minf(maxf(qx, qz), 0.0) - CORNER_R


## The boards' inward normal nearest `p` (on the ice plane, y = 0).
static func board_normal(p: Vector3) -> Vector3:
	var qx := absf(p.x) - (HALF_W - CORNER_R)
	var qz := absf(p.z) - (HALF_L - CORNER_R)
	var n := Vector3.ZERO
	if qx > 0.0 and qz > 0.0:
		n = Vector3(qx * signf(p.x), 0.0, qz * signf(p.z))
	elif qx > qz:
		n = Vector3(signf(p.x), 0.0, 0.0)
	else:
		n = Vector3(0.0, 0.0, signf(p.z))
	if n.length_squared() < 1e-9:
		n = Vector3(0.0, 0.0, 1.0)
	return -n.normalized()


## Keeps a body of radius `r` inside the boards. Returns {"pos", "normal", "hit"}: when it was through them, pos is moved
## back and normal is the boards' inward normal there.
static func keep_in(p: Vector3, r: float) -> Dictionary:
	var d := board_sd(p) + r
	if d <= 0.0:
		return {"pos": p, "normal": Vector3.ZERO, "hit": false}
	var n := board_normal(p)
	return {"pos": p + n * d, "normal": n, "hit": true}


## The net cage of the goal at `goal` (own_goal / target_goal) as an axis-aligned box on the ice: the mouth is the face
## on the goal line; the rest (sides, back, top) is solid. Returns [min, max].
static func net_box(goal: Vector3) -> Array:
	var s := signf(goal.z)            # the cage reaches toward the end boards (away from centre ice)
	var z0 := goal.z
	var z1 := goal.z + s * NET_DEPTH
	return [Vector3(-NET_W * 0.5 - POST_R, 0.0, minf(z0, z1)), Vector3(NET_W * 0.5 + POST_R, NET_H + POST_R, maxf(z0, z1))]


## Is a point inside the goal (past the goal line, between the posts, under the bar, inside the cage)?
static func in_net(p: Vector3, goal: Vector3, r := 0.0) -> bool:
	var s := signf(goal.z)
	var past := (p.z - goal.z) * s
	return past > r and past < NET_DEPTH and absf(p.x) < NET_W * 0.5 - r and p.y < NET_H - r


## The posts' positions (x, z) for the goal at `goal`.
static func posts(goal: Vector3) -> Array:
	return [Vector3(-NET_W * 0.5, 0.0, goal.z), Vector3(NET_W * 0.5, 0.0, goal.z)]
