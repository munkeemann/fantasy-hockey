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

var weight := 0.0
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
func onto_stick(clip: String) -> void:
	if not clip in HELD or _off.is_empty():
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
	sk.set_bone_global_pose(_rig._hips, Transform3D(hp.basis, hp.origin + go))
	# a stick held up goes with the body; one with its blade on the ice stays on the puck
	var heel := bp.origin + bp.basis.y.normalized() * (_rig._len * k)
	var high := clampf((heel - ice).dot(up) / (0.35 * k), 0.0, 1.0)
	var carry := go * high
	sk.set_bone_global_pose(_rig._stick, Transform3D(bp.basis, bp.origin + carry))
	for g in ["r", "l"]:
		_rig._limb_to(_rig._leg[g], feet[g].origin, feet[g].basis)
	for h in ["r", "l"]:
		var t: Transform3D = held[h]
		if (clip in KEEP or clip in HELD) and not clip in ONE_HAND:       # one clip blending into the next must not lift a hand off the shaft
			var d := bp.basis.y.normalized()
			var foot := bp.origin + d * (t.origin - bp.origin).dot(d)
			var out := t.origin - foot
			if out.length() > float(_off[h]):
				t.origin = foot + out.normalized() * float(_off[h])
		_rig._limb_to(_rig._arm[h], t.origin + carry, t.basis)
	if clip in KEEP or clip == "hockey_stop":
		on_ice()
