class_name HitReact
extends RefCounted
## How a body takes a hit, drawn (#445, the owner: "Let's add some animations for the direction and force of impact for
## checks. Like if it barely doesnt kill you it sends you flying. It would be fun to see barbarian yeet someone"). A
## layer on top of a skater's baked clips, for every look (one rig), worked out from the skater's fields each frame:
##  - floored (DOWN, then GETUP): he goes over the way the hit drove him (Skater.down_dir) as he stood: struck from the
##    front onto his back (the fall clip as it was baked), from behind onto his front, from a side over the other side,
##    rolling onto his back before he gets up. The whole body turns in the view (the fall and getup clips are of a
##    skater on his back: this turns them), never sinks in the ice, and the stick and the hands come to lie on it.
##  - launched (Skater.air_time > 0: Skater.hit_force, how near the hit was to killing him): he leaves the ice in an arc
##    (Skater.air_h, the sim's clock) as a ragdoll (#455: Ragdoll), spinning loosely, lands in a heap and a puff of snow,
##    slides on as the sim has him, and gets up from the way he lies. (Without a ragdoll, a view with no fall clip: legs and
##    arm flailing, over once from TUMBLE_AT.)
##  - rocked (Skater.wobble with a down_dir: a stumble, a knock-back, a shove): the upper body tips away from the hit, the
##    head whipping after it, one skate stepping out to catch him, and comes back. (A wobble with no direction, a whiffed
##    one-timer, is still SkaterView's own.)
## The sim's skater slides along the ice under him all the while: where he is, how long he is down and who can touch him
## are the sim's. Nothing is kept here but the clock of a stagger, so online and replays need nothing more than the
## skater's fields. HEADLESS and EXPLODED keep their own look.

const FALL_DOWN := 0.38        # s: the fall clip lies flat by here (skate_poses.fall) ...
const FALL_PITCH := 78.0       # degrees back: its hips lying (skate_poses.lying) ...
const FALL_MID := 30.0         # ... and half way there
const FLY_POSE := 0.24         # s into the fall clip he hangs at in the air: legs kicked up, an arm coming off the stick
const PRONE := 0.35            # down_dir this much (or more) the way he faces: he ends on his front, else on his back
const TUMBLE_AT := 0.55        # hit_force from which he turns right over once on the way
const FLAIL_HZ := 15.0         # rad/s his legs kick in the air ...
const FLAIL := 32.0            # ... this many degrees
const SPLAY := 18.0            # ... spread this many apart
const HOP := 0.16              # m he bounces as he lands, at full force ...
const HOP_TIME := 0.22         # s
const ROLL_FROM := 0.15        # of his time on the ice: he starts to roll off his side
const STAGGER_TIP := 15.0      # degrees the upper body tips from a stagger, and ...
const STAGGER_AMP := 62.0      # ... this many more a radian of Skater.wobble_amp (a stumble 26, a knock-back 40; a jolt far less)
const STAGGER_BODY := 0.3      # of it the whole body leans, the rest bends the back
const STAGGER_TWIST := 0.9     # of the tip: one shoulder is thrown back further than the other
const STEP := 0.22             # m the skate steps out, at a stumble; a knock-back's goes 1.5 times as far
const RISE := 3.0              # m/s at most he is lifted (or let down) getting up: a leg of that clip swings low for a frame
const LEGS_DOWN := 0.25        # s his legs take to sink onto the ice, once he is down
const LET_GO := 0.2            # s a ragdoll takes to give way when his fall is cut short (his side scored: up he gets)
const GO_LIMP := 0.12          # s he takes to go over to the ragdoll from what he was at (a shot, a check, getting up)
const RAG_ROUND := 0.8         # of GETUP_TIME one sent flying takes to come round (his head may lie any way) ...
const RAG_FADE := 0.8          # ... and to go from lying as he fell to the getup clip
const LIE_STICK := 0.05        # m the stick's butt lies above the ice

var _ik: DekeHands             # its bones and its two-bone limbs
var _skel: Skeleton3D
var _toe := {}                 # "r" / "l"
var _back := []                # the back's bones, low to high
var _on := false
var _rock := 0.0               # s this stagger lasts, all of it
var _was := 0.0                # Skater.wobble the frame before
var _landed := true
var _y := 0.0                  # m he was lifted the frame before, down or getting up ...
var _y_t := 0.0                # ... Skater.state_t then
var _lead := ""                # the skate that steps out in this stagger
var _rag: Ragdoll              # the fall of one sent flying (#455), null without the bones for it
var _limp := 0.0               # how much of the ragdoll was drawn the frame before (getting up, it gives way to the clip)
var _limp_at := Vector3.ZERO   # and where
var _rose := []                # getting up: as last drawn: the lean, the hips' place, the hand on the stick and every bone's turn (_again)


## The layer over a model's `ik` (its DekeHands, which every look has), or null without one. `fall`, `up`: its fall and getup clips.
static func make(ik: DekeHands, fall: Animation = null, up: Animation = null) -> HitReact:
	if ik == null or ik._leg.is_empty():
		return null
	var h := HitReact.new()
	h._ik = ik
	h._skel = ik._skel
	h._toe = {"r": h._skel.find_bone("RightToeBase"), "l": h._skel.find_bone("LeftToeBase")}
	for b in ["Spine02", "Spine01", "Spine"]:
		var i := h._skel.find_bone(b)
		if i >= 0:
			h._back.append(i)
	h._rag = Ragdoll.make(h._skel, fall, up, ik._size, ik._len)
	return h


## Where the fall clip is for a DOWN skater: on its own time dropping where he stands; in the air held at FLY_POSE, flat as he lands.
static func fall_at(s: Skater) -> float:
	var air := s.air_time()
	if air <= 0.0:
		return s.state_t
	if s.state_t >= air:
		return FALL_DOWN + s.state_t - air
	var into := minf(s.state_t / 0.16, 1.0) * FLY_POSE
	return lerpf(into, FALL_DOWN, smoothstep(air * 0.72, air, s.state_t))


## How far over the fall clip has tipped him at `at` s, 0..1 (skate_poses.fall: two halves, eased).
static func _tipped(at: float) -> float:
	var a := smoothstep(0.0, 1.0, clampf(at / FALL_DOWN, 0.0, 1.0))
	var deg := FALL_MID * a * 2.0 if a < 0.5 else lerpf(FALL_MID, FALL_PITCH, a * 2.0 - 1.0)
	return deg / FALL_PITCH


## Turns a head-up body so its head goes toward `d` (on the ice), by `ang` radians.
static func _tip(d: Vector3, ang: float) -> Basis:
	return Basis(Vector3.UP.cross(d).normalized(), ang)


## The way the hit drove him, in his own frame (x his model's left, z ahead); straight back when the sim has none.
static func way(s: Skater) -> Vector3:
	var d := s.down_dir
	d.y = 0.0
	return d.normalized().rotated(Vector3.UP, -s.facing) if d.length() > 0.01 else Vector3.FORWARD


## How the body is turned from the clip's own while DOWN or getting up (`tipped`: how far the fall clip has gone, 0..1).
static func turned(s: Skater, tipped: float) -> Basis:
	var d := way(s)
	var front := d.z > PRONE                       # he ends on his front
	var yaw := atan2(d.x, d.z) if front else atan2(-d.x, -d.z)
	var pitch := (90.0 if front else -90.0) + FALL_PITCH
	if s.state == Skater.State.GETUP:
		return _rising(d, front, s.state_t)
	var air := s.air_time()
	var over := tipped * PI * 0.5
	var land := 0.35
	if air > 0.0:
		land = air
		var u := clampf(s.state_t / air, 0.0, 1.0)
		over = (PI * 0.5 + (TAU if s.hit_force >= TUMBLE_AT else 0.0)) * (u * (1.6 - 0.6 * u))
	var out := _tip(d, over)
	# off his side: he rolls about his own length onto his back (or his front)
	var rest := maxf(s.hold_t - land, 0.05)
	var roll := smoothstep(ROLL_FROM, 0.95, (s.state_t - land) / rest)
	if roll > 0.0:
		var face := _tip(d, PI * 0.5) * Vector3.BACK
		var to := face.signed_angle_to(Vector3.DOWN if front else Vector3.UP, d)
		out = Basis(d, to * roll) * out
	return out * Basis(Vector3.RIGHT, deg_to_rad(FALL_PITCH) * tipped)


## Getting up, `t` s into it, from lying with his head toward `d`, on his front or his back: whichever way he lay, round to
## the way he faces as he gets a knee under him.
static func _rising(d: Vector3, front: bool, t: float) -> Basis:
	var e := 1.0 - smoothstep(0.0, 0.6, t / Match.GETUP_TIME)
	var yaw := atan2(d.x, d.z) if front else atan2(-d.x, -d.z)
	return Basis(Vector3.UP, yaw * e) * Basis(Vector3.RIGHT, deg_to_rad((90.0 if front else -90.0) + FALL_PITCH) * e)


## Every frame, after the clips. `lean`: SkaterView's node the whole body hangs on; `acting`: how much of an action
## clip shows (0..1); `spray`: its snow.
func apply(s: Skater, lean: Node3D, acting: float, spray: SnowSpray) -> void:
	if _on:
		lean.position = Vector3.ZERO
		_on = false
	_rock = maxf(_rock, s.wobble) if s.wobble > 0.0 and s.wobble <= _was + 0.001 else s.wobble
	if s.wobble > _was + 0.001 or s.wobble <= 0.0:
		_lead = ""
	_was = s.wobble
	if s.state == Skater.State.DOWN or s.state == Skater.State.GETUP:
		if _rag != null and s.air_time() > 0.0:
			_thrown(s, lean, acting)
		else:
			_floored(s, lean, acting)
		_again(s, lean)
		var land := s.air_time()
		var down := s.state == Skater.State.GETUP or land <= 0.0 or s.state_t >= land
		if down and not _landed and spray != null:
			spray.throw(s.pos, s.vel, lerpf(0.45, 1.0, s.hit_force), PI, s.vel * 0.5)   # all round him, on along his slide
		_landed = down
		return
	_landed = true
	_rose = []
	_let_go(s, lean)
	if s.wobble > 0.0 and s.down_dir != Vector3.ZERO and s.state == Skater.State.SKATE:
		_stagger(s, lean)


## Floored again while he was getting up: he goes down from how he was drawn, over GO_LIMP, not from a standing start.
func _again(s: Skater, lean: Node3D) -> void:
	if s.state == Skater.State.GETUP:
		_rose = [lean.transform, _skel.get_bone_pose_position(_ik._hips), _grip()]
		for b in _skel.get_bone_count():
			_rose.append(_skel.get_bone_pose_rotation(b))
		return
	if _rose.is_empty() or s.state_t >= GO_LIMP:
		_rose = []
		return
	var k := smoothstep(0.0, GO_LIMP, s.state_t)
	lean.transform = (_rose[0] as Transform3D).interpolate_with(lean.transform, k)
	var grip := (_rose[2] as Vector3).lerp(_grip(), k)
	_skel.set_bone_pose_position(_ik._hips, (_rose[1] as Vector3).lerp(_skel.get_bone_pose_position(_ik._hips), k))
	for b in _skel.get_bone_count():
		_skel.set_bone_pose_rotation(b, (_rose[3 + b] as Quaternion).slerp(_skel.get_bone_pose_rotation(b), k))
	_skel.set_bone_pose_position(_ik._stick, _skel.get_bone_global_pose(_ik._arm["r"].hand).origin
			+ _skel.get_bone_pose_rotation(_ik._stick) * grip)


## The stick (which hangs on no bone) from the top hand, as if the stick were not turned.
func _grip() -> Vector3:
	return _skel.get_bone_pose_rotation(_ik._stick).inverse() * (_skel.get_bone_pose_position(_ik._stick)
			- _skel.get_bone_global_pose(_ik._arm["r"].hand).origin)


# ---------------------------------------------------------------- sent flying: the ragdoll (#455)
func _thrown(s: Skater, lean: Node3D, acting: float) -> void:
	_on = true
	var view := lean.get_parent() as Node3D
	var getup := s.state == Skater.State.GETUP
	var stood := lean.basis
	lean.transform = Transform3D.IDENTITY
	_rag.run(s, _skeleton_in(view))
	_limp_at = s.pos
	if not getup:
		# (hit in the middle of a move, or getting up, the clips' fade is not to be cut short: he snapped into the fall)
		acting *= smoothstep(0.0, GO_LIMP, s.state_t)
		_limp = acting
		lean.basis = Basis(stood.get_rotation_quaternion().slerp(Quaternion.IDENTITY, acting))
		_rag.pose(s.state_t, acting, _skeleton_in(view))
		# (his fingers hang past the wrist's point: never a hand well under the ice)
		lean.position.y += maxf(-minf(_at(view, _ik._arm["r"].hand).y, _at(view, _ik._arm["l"].hand).y) - 0.03, 0.0)
		return
	# up from the way he lies: the clip laid that way, the ragdoll giving way to it
	var size := _ik._size
	# (he may lie any way: the shortest way round. And the further round he lies, the less he sits up as the clip does, from his
	# back, and the more his hips go straight from how they lay to how the clip has them: else he'd go over on his head)
	var laid := _rising(_rag.lies, _rag.front, 0.0)
	var lay := laid.get_rotation_quaternion()
	var sat := _rag.risen(_skeleton_in(view), Basis.IDENTITY).get_rotation_quaternion()
	var e := smoothstep(0.0, RAG_ROUND, s.state_t / Match.GETUP_TIME)
	# (each turn's sign settled once, and slerpni: half a turn apart, slerp would change its mind about the way round)
	if sat.w < 0.0:
		sat = -sat
	if lay.w < 0.0:
		lay = -lay
	var hips := (lay.slerpni(Quaternion.IDENTITY, e) * sat).slerpni(lay.slerpni(sat, e), 2.0 * acos(minf(lay.w, 1.0)) / PI).normalized()
	var turn := Basis(hips * sat.inverse())
	var hip := _at(view, _ik._hips)
	lean.transform = Transform3D(turn, hip - turn * hip)
	_limp = 1.0 - smoothstep(0.0, RAG_FADE, s.state_t / Match.GETUP_TIME)
	if _limp > 0.0:
		var in_view0 := _skeleton_in(view)
		_rag.pose(s.hold_t, _limp, in_view0, _rag.risen(in_view0, laid * turn.inverse()))
	_on_ice(view, lean, size, maxf(_limp, clampf(turn.get_rotation_quaternion().get_angle() / 0.5, 0.0, 1.0)))
	_skates_up(view, size)
	_on_ice(view, lean, size, 0.0)
	# the stick never through the ice: tipped up in his top hand
	var in_view := _skeleton_in(view)
	var stick := in_view * _skel.get_bone_global_pose(_ik._stick)
	var dir := stick.basis.y.normalized()
	if stick.origin.y + dir.y * _ik._len < 0.02:
		var held := _at(view, _ik._arm["r"].hand)
		var out := DekeHands._turn_from(dir, _laid(stick.origin, Vector3(stick.origin.x + dir.x, 0.02, stick.origin.z + dir.z), _ik._len))
		_place(_ik._stick, in_view.affine_inverse() * Transform3D(out * stick.basis, held + out * (stick.origin - held)))


## Something else ended his fall (his side scored, a faceoff): the ragdoll lets go over LET_GO, not in a frame.
func _let_go(s: Skater, lean: Node3D) -> void:
	if _limp <= 0.0:
		return
	var k := _limp * (1.0 - s.state_t / LET_GO)
	if k <= 0.0 or s.out_of_play() or s.pos.distance_to(_limp_at) > 1.0:
		_limp = 0.0
		return
	_on = true
	var view := lean.get_parent() as Node3D
	_rag.pose(INF, smoothstep(0.0, 1.0, k), _skeleton_in(view))
	_on_ice(view, lean, _ik._size, k)
	_limp_at = s.pos


## The skeleton in the view's own frame.
func _skeleton_in(view: Node3D) -> Transform3D:
	return view.global_transform.affine_inverse() * _skel.global_transform


## His lowest part put on the ice, `k` of the way (all of it when he is well under).
func _on_ice(view: Node3D, lean: Node3D, size: float, k: float) -> void:
	var low := INF
	for p in _parts(view, size):
		low = minf(low, float(p))
	for g in ["r", "l"]:
		low = minf(low, minf(_at(view, _ik._arm[g].hand).y, _at(view, _ik._arm[g].lo).y) - 0.04 * size)
	lean.position.y += maxf(-low * k, -low - 0.04 * size)


# ---------------------------------------------------------------- floored and launched
func _floored(s: Skater, lean: Node3D, acting: float) -> void:
	_on = true
	var view := lean.get_parent() as Node3D
	var size := _ik._size
	var getup := s.state == Skater.State.GETUP
	var air := s.air_time()
	var tipped := 1.0 if getup else _tipped(fall_at(s)) * acting
	var turn := turned(s, tipped)
	var lying := (1.0 - smoothstep(0.0, 0.5, s.state_t / Match.GETUP_TIME)) if getup \
			else (smoothstep(0.6, 1.0, tipped) if air <= 0.0 else smoothstep(air - 0.08, air + 0.06, s.state_t))
	# as the clip has him: his middle, about which he turns
	var hip := _at(view, _ik._hips)
	var base := lean.basis
	lean.transform = Transform3D(turn * base, hip - turn * hip)
	if air > 0.0 and not getup:
		_flail(s, view, air)
	var legs := 0.0
	if way(s).z > PRONE:
		_on_front(view, way(s), lying)
	elif air <= 0.0:
		legs = lying if getup else smoothstep(FALL_DOWN, FALL_DOWN + LEGS_DOWN, s.state_t)
		_legs_down(view, way(s), legs)
	# up out of the ice, or down onto it: his lowest part on it, whichever way up he is
	var low := INF
	for p in _parts(view, size):
		low = minf(low, float(p))
	var y := -low
	var off := clampf(turn.get_rotation_quaternion().get_angle() / 0.5, 0.0, 1.0)   # (his back as baked: as it was)
	if getup or air <= 0.0:
		y *= maxf(off, legs) if y > 0.0 else off
	else:
		var u := s.state_t / air
		if u < 1.0:
			# his middle on its arc; near the ice at both ends no lower than it lets him
			var middle := lerpf(hip.y, 0.22 * size, smoothstep(0.0, 1.0, u)) + s.air_h()
			y = maxf(y, middle - hip.y)
		else:
			var v := (s.state_t - air) / HOP_TIME
			if v < 1.0:
				y += HOP * s.hit_force * 4.0 * v * (1.0 - v)
			y *= lerpf(1.0, off, smoothstep(HOP_TIME, HOP_TIME + 0.2, s.state_t - air))
	if getup:
		if s.state_t >= _y_t:
			y = maxf(move_toward(_y, y, RISE * (s.state_t - _y_t)), y - 0.11 * size)
		_y_t = s.state_t
	else:
		_y_t = 0.0
	_y = y
	lean.position.y += y
	_off_boards(s, view, lean, size, 1.0 if not getup else lying)
	if getup:
		_skates_up(view, size)
	_stick_down(view, turn, lying, size)


## Getting up: a skate that swings lower than the ice is drawn up onto it, that knee bent.
func _skates_up(view: Node3D, size: float) -> void:
	var to_view := view.global_transform.affine_inverse() * _skel.global_transform
	var inv := to_view.affine_inverse()
	for g in ["r", "l"]:
		var ft := to_view * _skel.get_bone_global_pose(_ik._leg[g].hand)
		var knee := _at(view, _ik._leg[g].lo).y
		if ft.origin.y < 0.07 * size or knee < 0.04 * size:
			ft.origin.y = maxf(ft.origin.y, 0.07 * size)
			var want := inv * ft
			_limb(_ik._leg[g], want.origin, want.basis, inv * Plane(Vector3.UP, 0.04 * size))


## In the air: the legs kick out of step, the free (stick-side) arm goes round.
func _flail(s: Skater, view: Node3D, air: float) -> void:
	var u := clampf(s.state_t / air, 0.0, 1.0)
	var k := sin(u * PI) * clampf(s.hit_force * 1.5, 0.4, 1.0)
	var side := (view.global_basis.inverse() * (_skel.global_basis * Vector3.RIGHT)).normalized()
	for g in ["r", "l"]:
		var way_ := 1.0 if g == "r" else -1.0
		var leg: Dictionary = _ik._leg[g]
		var open := (_at(view, _ik._head) - _at(view, _ik._hips)).cross(side).normalized()
		_turn(view, leg.up, Basis(open, deg_to_rad(SPLAY) * way_ * k) * Basis(side, deg_to_rad(FLAIL) * way_ * sin(s.state_t * FLAIL_HZ) * k))
		_turn(view, leg.lo, Basis(side, deg_to_rad(FLAIL) * (0.5 + 0.5 * way_ * cos(s.state_t * FLAIL_HZ)) * k))
	var arm: Dictionary = _ik._arm["l"]
	_turn(view, arm.up, Basis(side, deg_to_rad(-70.0) * k + deg_to_rad(25.0) * sin(s.state_t * FLAIL_HZ * 0.8) * k))


## Lying on his front (`k` 0..1): the clip's skater lies on his back, so his legs are drawn out straight behind him, the
## skates pointed back, and his chin comes up off the ice.
func _on_front(view: Node3D, d: Vector3, k: float) -> void:
	if k <= 0.0:
		return
	for g in ["r", "l"]:
		var leg: Dictionary = _ik._leg[g]
		for part in [[leg.up, leg.lo, 0.12], [leg.lo, leg.hand, 0.0], [leg.hand, _toe[g], -0.25]]:
			if int(part[1]) < 0:
				continue
			var along := (_at(view, part[1]) - _at(view, part[0])).normalized()
			var to := along.lerp((-d + Vector3.DOWN * float(part[2]) + along * 0.25).normalized(), k * 0.85).normalized()
			_turn(view, part[0], DekeHands._turn_from(along, to))
	_turn(view, _ik._head, _tip(d, deg_to_rad(-38.0) * k))


## Lying on his back or a side (`k` 0..1): his legs, up off the ice in the clip, sink onto it, still a little apart (#455).
func _legs_down(view: Node3D, d: Vector3, k: float) -> void:
	if k <= 0.0:
		return
	for g in ["r", "l"]:
		var leg: Dictionary = _ik._leg[g]
		for part in [[leg.up, leg.lo, 0.1], [leg.lo, leg.hand, 0.05]]:
			var along := (_at(view, part[1]) - _at(view, part[0])).normalized()
			var to := (Vector3(along.x, 0.0, along.z) * 0.6 - d + Vector3.DOWN * float(part[2])).normalized()
			_turn(view, part[0], DekeHands._turn_from(along, along.lerp(to, k * 0.95).normalized()))


## The stick and the hands: never under the ice, and lying on it once he is down (`lying` 0..1). The top hand stays on
## the stick (each hand keeps its place on it, if it was holding it).
func _stick_down(view: Node3D, turn: Basis, lying: float, size: float) -> void:
	var sk := _ik._stick
	var to_view := view.global_transform.affine_inverse() * _skel.global_transform
	var bp := to_view * _skel.get_bone_global_pose(sk)
	var top := bp.origin
	var dir := bp.basis.y.normalized()
	var length := _ik._len
	var heel := top + dir * length
	# on his side the clip's stick is under him: out in front of him instead
	var face := turn * Vector3.UP                 # (the clip's skater lies on his back: his face is up)
	face.y = 0.0
	var out := face * 0.38 * size * lying
	var floor_y := LIE_STICK * size
	var t2 := top + out
	var h2 := heel + out
	t2.y = lerpf(maxf(t2.y, floor_y), floor_y, lying)
	h2.y = lerpf(maxf(h2.y, 0.02), 0.02, lying)
	var d2 := _laid(t2, h2, length)
	var held := {}
	for h in ["r", "l"]:
		held[h] = to_view * _skel.get_bone_global_pose(_ik._arm[h].hand)
	var rot := DekeHands._turn_from(dir, d2)
	# the top hand's arm is only so long: the stick comes with the hand, not out of it
	for i in 3:
		var short := _short(view, "r", t2 + rot * ((held["r"] as Transform3D).origin - top))
		if short == Vector3.ZERO:
			break
		t2 += short
		h2.y = maxf(heel.y, 0.02) if lying <= 0.0 else h2.y
		d2 = _laid(t2, h2, length)
		rot = DekeHands._turn_from(dir, d2)
	var inv := to_view.affine_inverse()
	_place(sk, inv * Transform3D(rot * bp.basis, t2))
	for h in ["r", "l"]:
		var hand: Transform3D = held[h]
		var along := clampf((hand.origin - top).dot(dir), 0.0, length)
		var on := (hand.origin - (top + dir * along)).length() < 0.16 * size
		var at := hand.origin
		var b := hand.basis
		if on:
			at = t2 + rot * (hand.origin - top)
			b = rot * hand.basis
		at.y = maxf(at.y, 0.05 * size)
		if not on:
			at.y = lerpf(at.y, 0.06 * size, lying)
		var want := inv * Transform3D(b, at)
		_limb(_ik._arm[h], want.origin, want.basis, inv * Plane(Vector3.UP, 0.04 * size))


## How far (and which way) `to` must come for the hand of arm `h` to reach it.
func _short(view: Node3D, h: String, to: Vector3) -> Vector3:
	var arm: Dictionary = _ik._arm[h]
	var sh := _at(view, arm.up)
	var elbow := _at(view, arm.lo)
	var reach := (sh.distance_to(elbow) + elbow.distance_to(_at(view, arm.hand))) * 0.99
	return sh + (to - sh).normalized() * reach - to if to.distance_to(sh) > reach else Vector3.ZERO


## The way a stick `length` long points with its top at `top` and its heel as high as `heel` is, toward it.
static func _laid(top: Vector3, heel: Vector3, length: float) -> Vector3:
	var flat := Vector3(heel.x - top.x, 0.0, heel.z - top.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector3.BACK
	var dy := clampf(heel.y - top.y, -length, length)
	return (flat * sqrt(maxf(length * length - dy * dy, 0.0)) + Vector3.UP * dy) / length


## The height of the underside of each part of him that can touch the ice.
func _parts(view: Node3D, size: float) -> Array:
	var out := [_at(view, _ik._hips).y - 0.14 * size, _at(view, _ik._head).y - 0.02 * size,
			_at(view, _ik._chest).y - 0.13 * size]
	if _ik._face >= 0:
		out.append(_at(view, _ik._face).y)
	for g in ["r", "l"]:
		out.append(_at(view, _ik._arm[g].up).y - 0.08 * size)
		out.append(_at(view, _ik._leg[g].lo).y - 0.07 * size)
		out.append(_at(view, _ik._leg[g].hand).y - 0.07 * size)
		if int(_toe[g]) >= 0:
			out.append(_at(view, _toe[g]).y - 0.05 * size)
	return out


## Lying or flying along the boards he is longer than the sim's round body: kept on the ice's side of them.
func _off_boards(s: Skater, view: Node3D, lean: Node3D, size: float, k: float) -> void:
	var worst := 0.0
	var at := Vector3.ZERO
	for b in [_ik._head, _ik._leg["r"].hand, _ik._leg["l"].hand]:
		var p := view.global_transform * _at(view, b)
		var over := Rink.board_sd(p) + 0.14 * size
		if over > worst:
			worst = over
			at = p
	if worst > 0.0:
		lean.position += (Rink.board_normal(at) * worst * k).rotated(Vector3.UP, -s.facing)


# ---------------------------------------------------------------- rocked
## How far over a stagger is at `u` of its way (0..1): thrown over fast, held a moment, and back upright once, not past it
## (#505, Sean: "Right now they kind of just wobble back and forth and it looks strange").
static func sway(u: float) -> float:
	if u < 0.13:
		return smoothstep(0.0, 0.13, u)
	return 1.0 - smoothstep(0.3, 0.95, u)


func _stagger(s: Skater, lean: Node3D) -> void:
	var view := lean.get_parent() as Node3D
	var size := _ik._size
	var u := clampf(1.0 - s.wobble / maxf(_rock, 0.01), 0.0, 1.0)
	var k := sway(u)
	var d := way(s)
	var tip := deg_to_rad(STAGGER_TIP * minf(s.wobble_amp / 0.12, 1.0) + STAGGER_AMP * s.wobble_amp)
	# (struck from behind he is already bent that way: shoved on by the hips, not folded double)
	var behind := maxf(d.z, 0.0)
	tip *= 1.0 - 0.4 * behind
	_on = true
	var to_view := view.global_transform.affine_inverse() * _skel.global_transform
	var inv := to_view.affine_inverse()
	# the skates and the stick as the clips have them
	var feet := {}
	for g in ["r", "l"]:
		feet[g] = to_view * _skel.get_bone_global_pose(_ik._leg[g].hand)
	var stick := to_view * _skel.get_bone_global_pose(_ik._stick)
	var chest := _at(view, _ik._chest)
	var hands := {}
	for h in ["r", "l"]:
		hands[h] = to_view * _skel.get_bone_global_pose(_ik._arm[h].hand)
	# the hips go with the hit and down; the back bends the same way; the head is thrown back against it, then follows
	var hp := _skel.get_bone_global_pose(_ik._hips)
	var lean_by := _tip(d, tip * STAGGER_BODY * k)
	var hips := to_view * hp
	hips.origin += (d * (0.10 + 0.08 * behind) * k + Vector3.DOWN * 0.07 * absf(k)) * size
	hips.basis = lean_by * hips.basis
	_place(_ik._hips, inv * hips)
	for b in _back:
		_turn(view, b, _tip(d, tip * (1.0 - STAGGER_BODY) * k / _back.size()))
	# one skate steps out the way he is going to catch him, off the ice on the way, then the other comes after it
	if _lead == "":
		_lead = "l" if (feet["l"].origin - feet["r"].origin).dot(d) > 0.0 else "r"
	# (the shoulder over that skate goes back with it)
	var out := (feet[_lead] as Transform3D).origin - (feet["l" if _lead == "r" else "r"] as Transform3D).origin
	var twist := tip * STAGGER_TWIST * k * (-signf(out.x) if d.z > 0.0 else signf(out.x)) * absf(d.z)
	for b in _back:
		_turn(view, b, Basis(Vector3.UP, twist / _back.size()))
	var whip := -0.7 * sin(clampf(u / 0.2, 0.0, 1.0) * PI) + 0.45 * sway(clampf(u - 0.06, 0.0, 1.0))
	_turn(view, _ik._head, _tip(d, tip * whip) * Basis(Vector3.UP, -twist * 0.8))
	var far := STEP * size * (1.0 + clampf((s.wobble_amp - Match.STUMBLE_WOBBLE) / 0.22, -0.4, 1.0) * 0.5)
	var step := smoothstep(0.02, 0.2, u) * (1.0 - smoothstep(0.36, 0.7, u))
	var up := sin(clampf((u - 0.02) / 0.18, 0.0, 1.0) * PI) * 0.09
	var after := smoothstep(0.3, 0.5, u) * (1.0 - smoothstep(0.62, 0.98, u)) * 0.6
	var up2 := sin(clampf((u - 0.3) / 0.2, 0.0, 1.0) * PI) * 0.06
	for g in ["r", "l"]:
		var ft: Transform3D = feet[g]
		if g == _lead:
			ft.origin += d * far * step + Vector3.UP * up * size
		else:
			ft.origin += d * far * after + Vector3.UP * up2 * size
		var want := inv * ft
		_limb(_ik._leg[g], want.origin, want.basis)
	# the stick and both hands on it go with the chest, the blade never into the ice
	var by := _tip(d, tip * 0.75 * k)
	var moved := _at(view, _ik._chest)
	var top := moved + by * (stick.origin - chest)
	var dir0 := stick.basis.y.normalized()
	var heel := top + by * dir0 * _ik._len
	var heel0 := stick.origin + dir0 * _ik._len
	heel.y = maxf(heel.y, minf(heel0.y, 0.03))
	var dir := (heel - top).normalized()
	var rot := DekeHands._turn_from(dir0, dir)
	for i in 4:      # (within both arms' reach: the stick comes with the hands)
		var short := Vector3.ZERO
		for h in ["r", "l"]:
			short += _short(view, h, top + rot * ((hands[h] as Transform3D).origin - stick.origin)) * 0.7
		if short.length() < 0.003:
			break
		top += short
		dir = (heel - top).normalized()
		rot = DekeHands._turn_from(dir0, dir)
	_place(_ik._stick, inv * Transform3D(rot * stick.basis, top))
	for h in ["r", "l"]:
		var hand: Transform3D = hands[h]
		var want := inv * Transform3D(rot * hand.basis, top + rot * (hand.origin - stick.origin))
		_limb(_ik._arm[h], want.origin, want.basis)


# ---------------------------------------------------------------- bones, in the view's own frame (y up, z ahead)
func _at(view: Node3D, bone: int) -> Vector3:
	return view.global_transform.affine_inverse() * (_skel.global_transform * _skel.get_bone_global_pose(bone).origin)


## Turns `bone` (and all that hangs on it) about its own joint by `by`, a turn in the view's frame.
func _turn(view: Node3D, bone: int, by: Basis) -> void:
	var m := (view.global_transform.affine_inverse() * _skel.global_transform).basis
	_face_to(bone, m.inverse() * by * m * _skel.get_bone_global_pose(bone).basis)


## Turns `bone` to `b` (the skeleton's space). Only ever its rotation: the clips write no place or scale for a bone that
## never changes them, so one written here would stay and, frame on frame, build up.
func _face_to(bone: int, b: Basis) -> void:
	var par := _skel.get_bone_parent(bone)
	_skel.set_bone_pose_rotation(bone, DekeHands._quat((_skel.get_bone_global_pose(par).basis.inverse() * b) if par >= 0 else b))


## Puts a bone that hangs on nothing (the hips, the stick: every clip moves them) at `at`, in the skeleton's space.
func _place(bone: int, at: Transform3D) -> void:
	_skel.set_bone_pose_position(bone, at.origin)
	_face_to(bone, at.basis)


## An arm or a leg (DekeHands' limb `c`) onto its end at `end`, the elbow or the knee bent the way the clip has it, but not
## under `ice` (the skeleton's space).
func _limb(c: Dictionary, end: Vector3, basis: Basis, ice := Plane()) -> void:
	var a0 := _skel.get_bone_global_pose(c.up).origin
	var b0 := _skel.get_bone_global_pose(c.lo).origin
	var c0 := _skel.get_bone_global_pose(c.hand).origin
	var a := a0.distance_to(b0)
	var b := b0.distance_to(c0)
	var to := end - a0
	var dist := clampf(to.length(), absf(a - b) + 1e-4, (a + b) * 0.9995)
	var way_ := to.normalized() if to.length() > 1e-5 else (c0 - a0).normalized()
	var pole := b0 - (a0 + c0) * 0.5
	pole -= way_ * pole.dot(way_)
	pole = pole.normalized() if pole.length() > 1e-4 else way_.cross(Vector3(0.3, 0.9, 0.2)).normalized()
	var cos_a := clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
	var out := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var mid := a0 + (way_ * cos_a + pole * out) * a
	if ice.normal != Vector3.ZERO and ice.distance_to(mid) < 0.0:
		var up := ice.normal.normalized() - way_ * ice.normal.normalized().dot(way_)
		for i in 5:
			pole = (pole + up * 0.5).normalized()
			mid = a0 + (way_ * cos_a + pole * out) * a
			if ice.distance_to(mid) >= 0.0:
				break
	_face_to(c.up, DekeHands._turn_from((b0 - a0).normalized(), (mid - a0).normalized()) * _skel.get_bone_global_pose(c.up).basis)
	var b1 := _skel.get_bone_global_pose(c.lo).origin
	var c1 := _skel.get_bone_global_pose(c.hand).origin
	var last := a0 + way_ * dist
	_face_to(c.lo, DekeHands._turn_from((c1 - b1).normalized(), (last - b1).normalized()) * _skel.get_bone_global_pose(c.lo).basis)
	_face_to(c.hand, basis)
