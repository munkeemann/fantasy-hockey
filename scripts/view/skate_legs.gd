class_name SkateLegs
extends RefCounted
## The legs go on skating under a shot, a pass or a poke (ticket 443, the owner: "I want them to move like real hockey
## players"). An action clip is a whole body, so a wind-up at full speed froze the skates under him. For the actions in
## KEEP, once he is moving, this puts the skates back where the skating has them: the hips go most of the way with the
## stride, each leg is laid onto its skate, and the arms are laid back onto the stick, both hands where the clip holds it.
## View only. A look gets it with the skating clips made for it ("skate_start"): the others are as before.

const KEEP := ["shoot_windup", "shoot_release", "one_timer_ready", "wrist_windup", "wrist_release", "snap_release",
		"pass_windup", "pass_release", "poke", "breath"]
const SLOW := 1.2              # m/s: below this he stands in the clip's own stance ...
const FULL := 3.5              # ... and from here the skates are all the stride's
const HIPS := 0.75             # of the way the hips go with the stride's
const FADE := 7.0              # a second
const LOWEST := 0.90           # of an ankle's height at rest: a skate tipped onto its edge gets this low
const ONE_HAND := ["poke", "breath"]   # the clips whose hands stay where they are: a poke is the one move with one hand on the stick

const HELD := ["deke", "deke_l", "hockey_stop"]   # what a wind-up can turn into with both hands still on it (not a fall)

# The skates go on the way he is going while his body turns to a shot or a pass (#443, Sean: "The player's skates should
# continue in the direction they are going"): the legs and most of the hips turned back under him, the chest where it is.
# Squared up for a slap his chest is side-on to it already (the clip's), so his skates can go further round to the stick's
# side: past AWAY on the backhand's he has pivoted to skate backwards ("the player would be skating backwards during a slap
# shot that would have gone as a back hand"), the same way round as his body and never more than half a turn.
const AWAY := 0.6              # rad: a slap's aim this far to the backhand's side is one he pivots to skate backwards for
const SLAP_ROUND := Vector2(-0.6, 2.0)     # rad the skates go round under a slap (+ to the stick's side), at most
const ROUND := Vector2(-1.2, 1.2)          # ... and under the others
const HIPS_ROUND := 0.45       # of it the hips turn
const ROUND_RATE := 9.0        # rad/s

var round := 0.0               # how far they are turned now, + to the stick's side
var backwards := false         # ... and he skates backwards on them
var _off_facing := 0.0
var weight := 0.0
var tight := true              # both hands are on the stick in his skating (the clips made for it; TwoHands sees to the others')
var _rig: DekeHands
var _feet := {}                # "r" / "l": the skate's pose as the skating has it
var _hips := Vector3.ZERO
var _off := {}                 # "r" / "l": how far that wrist sits from the shaft while he skates, both hands on it
var _ankle := 0.0              # how high an ankle sits over the ice at rest (skeleton units), and which way is up
var _up := Vector3.UP


static func make(rig: DekeHands) -> SkateLegs:
	if rig == null or rig._leg.size() < 2:
		return null
	var l := SkateLegs.new()
	l._rig = rig
	var foot := rig._skel.get_bone_global_rest(rig._leg.l.hand).origin
	var to_hips := rig._skel.get_bone_global_rest(rig._hips).origin - foot
	l._up = Vector3.UP if absf(to_hips.y) > absf(to_hips.z) else Vector3(0, 0, signf(to_hips.z))
	l._ankle = foot.dot(l._up)
	return l


## No skate through the ice: two clips blending into each other can drop an ankle under where a skate standing on its
## blade has it (a stride into a stop); the leg folds that much more instead.
func on_ice() -> void:
	for g in ["r", "l"]:
		var c: Dictionary = _rig._leg[g]
		var ft := _rig._skel.get_bone_global_pose(c.hand)
		var deep := _ankle * LOWEST - ft.origin.dot(_up)
		if deep > 0.0:
			_rig._limb_to(c, ft.origin + _up * deep, ft.basis)


## Whether the legs are taken over at all this frame (the skating's own pose has to be read first: `read`).
func wants(clip: String, act: float, speed: float, dt: float) -> bool:
	var to := smoothstep(SLOW, FULL, speed) if clip in KEEP else 0.0
	if act < 0.02:
		weight = to            # nothing shows yet: start where it belongs
	else:
		weight = move_toward(weight, to, dt * FADE)
	return act > 0.001 and (clip in KEEP or weight > 0.001)      # (into any other move the skating fades out, no snap)


## Which way the skates point under him this frame. `on`: he winds up, shoots or passes; `slap`: squared up to a slap.
func track(s: Skater, on: bool, slap: bool, dt: float) -> void:
	var to := 0.0
	var v := Vector3(s.vel.x, 0.0, s.vel.z)
	var turned := wrapf(s.facing - _off_facing, -PI, PI) * _side(s)
	_off_facing = s.facing
	if on and v.length() > SLOW:
		var off := s.forward().signed_angle_to(v, Vector3.UP) * _side(s)      # his way, off the way he faces
		var lim := SLAP_ROUND if slap else ROUND
		var from := -AWAY if slap else -PI * 0.5       # (the half turn he skates forwards in; a little more, once he does)
		var by := (s.shot_way.signed_angle_to(v, Vector3.UP) * _side(s)) if slap and s.shot_way != Vector3.ZERO else off
		var slack := -0.15 if backwards else 0.15      # (... so he doesn't flick to and fro at its edge)
		backwards = fposmod(by - from + slack, TAU) > PI + 2.0 * slack
		var mid := (lim.x + lim.y) * 0.5
		off = wrapf(off + (PI if backwards else 0.0) - mid, -PI, PI) + mid
		to = clampf(off, lim.x, lim.y) * smoothstep(SLOW, FULL, v.length())
	else:
		backwards = false
	if on:
		round -= turned            # the body turns over them: they stay as they were on the ice
	round = clampf(move_toward(round, to, dt * ROUND_RATE), -2.2, 2.2)


## Which way round the ice (+ about up) the stick's side is.
static func _side(s: Skater) -> float:
	return signf(s.forward().cross(s.right() * s.stick_side).y)


## The legs turned `round` under him, in place: the chest, the arms and the stick stay.
func turn_under(s: Skater) -> void:
	if absf(round) < 0.01:
		return
	var sk := _rig._skel
	var Xi := sk.global_transform.affine_inverse()
	var up := (Xi.basis * Vector3.UP).normalized()
	var a := round * _side(s) * (1.0 if Xi.basis.determinant() > 0.0 else -1.0)
	var R := Basis(up, a)
	var hp := sk.get_bone_global_pose(_rig._hips)
	var mid := hp.origin
	var feet := {}
	for g in ["r", "l"]:
		var c: Dictionary = _rig._leg[g]
		var ft := sk.get_bone_global_pose(c.hand)
		var hip := sk.get_bone_global_pose(c.up).origin
		var pole := sk.get_bone_global_pose(c.lo).origin - (hip + ft.origin) * 0.5
		feet[g] = [Transform3D(R * ft.basis, mid + R * (ft.origin - mid)), R * pole]
	var keep := {}
	for b in sk.get_bone_children(_rig._hips):
		if b != int(_rig._leg.r.up) and b != int(_rig._leg.l.up):
			keep[b] = sk.get_bone_global_pose(b).basis
	var stick := sk.get_bone_global_pose(_rig._stick)
	DekeHands.face_to(sk, _rig._hips, Basis(up, a * HIPS_ROUND) * hp.basis)
	for b in keep:
		DekeHands.face_to(sk, b, keep[b])
	DekeHands.place(sk, _rig._stick, stick)
	for g in ["r", "l"]:
		var t: Transform3D = feet[g][0]
		_rig._limb_to(_rig._leg[g], t.origin, t.basis, feet[g][1])


## The skating's own pose, while the tree shows only that.
func read() -> void:
	_hips = _rig._skel.get_bone_global_pose(_rig._hips).origin
	for g in ["r", "l"]:
		_feet[g] = _rig._skel.get_bone_global_pose(_rig._leg[g].hand)
	var bp := _rig._skel.get_bone_global_pose(_rig._stick)
	for h in ["r", "l"]:
		var at := _rig._skel.get_bone_global_pose(_rig._arm[h].hand).origin - bp.origin
		_off[h] = (at - bp.basis.y.normalized() * at.dot(bp.basis.y.normalized())).length()


## Last of all, in a move of HELD: a hand whose arm is too short for where the stick has swung to (a deke straight out of a
## wind-up) slides along the shaft to where it reaches, as a player's does, instead of coming off it.
func onto_stick(clip: String, shot := false) -> void:
	if not (clip in HELD or shot) or _off.is_empty():
		return
	var sk := _rig._skel
	var bp := sk.get_bone_global_pose(_rig._stick)
	var d := bp.basis.y.normalized()
	for h in ["r", "l"]:
		var c: Dictionary = _rig._arm[h]
		var hand := sk.get_bone_global_pose(c.hand)
		var along := (hand.origin - bp.origin).dot(d)
		var out := hand.origin - bp.origin - d * along
		var off: float = _off[h]
		if out.length() <= off * 1.02:
			continue
		var from := bp.origin + out.normalized() * off - sk.get_bone_global_pose(c.up).origin   # the shaft's line, from his shoulder
		var near := -from.dot(d)
		var reach := (float(c.a) + float(c.b)) * 0.998
		var span := sqrt(maxf(reach * reach - (from + d * near).length_squared(), 0.0))
		along = maxf(clampf(along, near - span, near + span), 0.0)
		_rig._limb_to(c, bp.origin + d * along + out.normalized() * off, hand.basis)


## After the action is blended in: the hips, the legs, the stick and the arms.
func apply(ice: Vector3, up: Vector3, k: float, clip: String) -> void:
	var sk := _rig._skel
	var hp := sk.get_bone_global_pose(_rig._hips)
	var feet := {}
	for g in ["r", "l"]:
		var now := sk.get_bone_global_pose(_rig._leg[g].hand)
		var to: Transform3D = _feet[g]
		feet[g] = Transform3D(Basis(DekeHands._quat(now.basis).slerp(DekeHands._quat(to.basis), weight)),
				now.origin.lerp(to.origin, weight))
	var bp := sk.get_bone_global_pose(_rig._stick)
	var held := {}
	for h in ["r", "l"]:
		held[h] = sk.get_bone_global_pose(_rig._arm[h].hand)
	# (on the way into a deke or a stop the body goes over sooner than the legs, or the top hand can't reach the stick)
	var go := (_hips - hp.origin) * (HIPS * (weight if clip in KEEP else weight * weight * weight))
	DekeHands.place(sk, _rig._hips, Transform3D(hp.basis, hp.origin + go))
	# a stick held up goes with the body; one with its blade on the ice stays on the puck
	var heel := bp.origin + bp.basis.y.normalized() * (_rig._len * k)
	var high := clampf((heel - ice).dot(up) / (0.35 * k), 0.0, 1.0)
	var carry := go * high
	DekeHands.place(sk, _rig._stick, Transform3D(bp.basis, bp.origin + carry))
	for g in ["r", "l"]:
		_rig._limb_to(_rig._leg[g], feet[g].origin, feet[g].basis)
	for h in ["r", "l"]:
		var t: Transform3D = held[h]
		if tight and (clip in KEEP or clip in HELD) and not clip in ONE_HAND:       # one clip blending into the next must not lift a hand off the shaft
			var d := bp.basis.y.normalized()
			var foot := bp.origin + d * (t.origin - bp.origin).dot(d)
			var out := t.origin - foot
			if out.length() > float(_off[h]):
				t.origin = foot + out.normalized() * float(_off[h])
		_rig._limb_to(_rig._arm[h], t.origin + carry, t.basis)
	if clip in KEEP or clip == "hockey_stop":
		on_ice()
