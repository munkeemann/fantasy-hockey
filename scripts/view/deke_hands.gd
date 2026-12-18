class_name DekeHands
extends RefCounted
## The deke, drawn on the real puck (#390, the owner: "when you do deke, it looks weird. the puck hardly moves and the
## animation doesn't track that movement"). A layer on top of the deke clip, for every look (they share one rig): the
## clip moves the legs, the hips and, roughly, the stick (baked for a puck CLIP_REACH / CLIP_BACK out); this lays the
## blade on Skater.blade() every frame, wherever the sim has the puck, and the body follows it:
##  - the chest turns toward the puck (CHEST_TURN of the angle between where the clip's blade is and the puck, at most
##    CHEST_MAX) and tips into the reach (CHEST_ROLL), the head turns on with it (HEAD_TURN), eyes on the puck;
##  - the stick turns about the top hand so its heel sits BLADE_HALF behind the puck (the puck on the blade's middle);
##    when the puck is further out than the stick is long from the top hand, the top hand goes out after it;
##  - both hands go with the stick (each keeps its place on the shaft and its grip as the clip had it) and each arm is
##    solved onto its hand (two bones, the elbow where the clip bent it).
## Worked out from the skater's fields every frame after the clips (SkaterView.sync), nothing kept in the sim: online
## and replays need nothing new; the mirrored left shot is the same maths in the skeleton's own space.

const CLIP_REACH := 0.50       # m: the deke clip's own puck past the stick side (skate_poses.DEKE_REACH, as baked)
const CLIP_BACK := 0.15        # m: and across to the backhand (skate_poses.DEKE_BACK)
const CHEST_TURN := 0.6        # of the angle (seen from the chest) from the clip's blade to the puck, the chest turns
const CHEST_MAX := 38.0        # degrees at most
const CHEST_ROLL := 0.25       # of that turn the chest also tips toward the puck (the shoulder drops into the reach)
const HEAD_TURN := 0.5         # of the chest's turn the head turns on past it
const BLADE_HALF := 0.14       # m: the puck sits this far along the blade from its heel (StickHands.BLADE_HALF)
const FADE := 0.1              # s in and out

var _skel: Skeleton3D
var _stick := -1
var _chest := -1
var _head := -1
var _arm := {}                 # "r" / "l": {up, lo, hand, a, b}
var _len := 1.3                # the stick's length, m
var _size := 1.0
var weight := 0.0


## The layer for a model, or null without the rig's bones.
static func make(look: String, model: Node3D) -> DekeHands:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	var h := DekeHands.new()
	h._skel = found[0] as Skeleton3D
	h._stick = h._skel.find_bone("fb_stick")
	h._chest = h._skel.find_bone("Spine01")
	h._head = h._skel.find_bone("Head")
	if h._stick < 0 or h._chest < 0 or h._head < 0:
		return null
	for side in [["r", "Right"], ["l", "Left"]]:
		var up := h._skel.find_bone(side[1] + "Arm")
		var lo := h._skel.find_bone(side[1] + "ForeArm")
		var hand := h._skel.find_bone(side[1] + "Hand")
		if up < 0 or lo < 0 or hand < 0:
			return null
		var ru := h._skel.get_bone_global_rest(up).origin
		var rl := h._skel.get_bone_global_rest(lo).origin
		var rh := h._skel.get_bone_global_rest(hand).origin
		h._arm[side[0]] = {"up": up, "lo": lo, "hand": hand, "a": ru.distance_to(rl), "b": rl.distance_to(rh)}
	var f := FileAccess.open("res://assets/skaters/%s.json" % look, FileAccess.READ)
	if f != null:
		var j: Variant = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			h._len = float((j as Dictionary).get("stick_len", 1.3))
			h._size = float((j as Dictionary).get("height", 1.8)) / 1.8
	return h


## Every frame, after the clips (and before StickHands, which only draws while skating).
func apply(s: Skater, dt: float) -> void:
	var want := s.state == Skater.State.DEKE and s.has_puck
	weight = move_toward(weight, 1.0 if want else 0.0, dt / FADE) if dt > 0.0 else (1.0 if want else 0.0)
	if weight <= 0.001:
		return
	var X := _skel.global_transform
	var Xi := X.affine_inverse()
	var k := 1.0 / maxf(X.basis.y.length(), 1e-6)               # metres -> skeleton units
	var up := (Xi.basis * Vector3.UP).normalized()
	var L := _len * k
	var puck := Xi * s.blade()
	puck -= up * puck.dot(up)
	puck += up * (Xi * s.pos).dot(up)                           # on the ice under the sim's puck
	# the chest (and the head on it) turns toward the puck from where the clip's blade is
	var bp := _skel.get_bone_global_pose(_stick)
	var heel_clip := bp.origin + bp.basis.y.normalized() * L
	var cp := _skel.get_bone_global_pose(_chest)
	var a0 := heel_clip - cp.origin
	var a1 := puck - cp.origin
	a0 -= up * a0.dot(up)
	a1 -= up * a1.dot(up)
	var ang := 0.0
	if a0.length() > 1e-4 and a1.length() > 1e-4:
		ang = clampf(a0.signed_angle_to(a1, up) * CHEST_TURN, -deg_to_rad(CHEST_MAX), deg_to_rad(CHEST_MAX)) * weight
	var fwd := a1.normalized() if a1.length() > 1e-4 else Vector3.FORWARD
	var head_b := _skel.get_bone_global_pose(_head)
	var turn := Basis(up, ang) * Basis(fwd, -ang * CHEST_ROLL)
	_skel.set_bone_global_pose(_chest, Transform3D(turn * cp.basis, cp.origin))
	var hb2 := _skel.get_bone_global_pose(_head)
	_skel.set_bone_global_pose(_head, Transform3D(Basis(up, ang * (1.0 + HEAD_TURN)) * head_b.basis, hb2.origin))
	# where the clip's hands are on the stick now that the chest has turned (the arms hang off it)
	bp = _skel.get_bone_global_pose(_stick)
	var t_b := bp.origin
	var d_b := bp.basis.y.normalized()
	var held := {}
	for w in ["r", "l"]:
		var c: Dictionary = _arm[w]
		var hp := _skel.get_bone_global_pose(c.hand)
		held[w] = [hp.origin - t_b, hp.basis]
	# the heel BLADE_HALF behind the puck along the blade's toe (the shaft's way over the ice), from the top hand
	var heel := puck
	var d := d_b
	var t := t_b
	for i in 3:
		var toe := d - up * d.dot(up)
		toe = toe.normalized() if toe.length() > 1e-4 else d_b
		heel = puck - toe * (BLADE_HALF * _size * k)
		var span := heel - t
		if span.length() > L:                                   # out of the stick's reach: the top hand goes out too
			t = heel - span.normalized() * L
		d = (heel - t).normalized()
	var t_f := t_b.lerp(heel - d * L, weight)
	var heel_f := (t_b + d_b * L).lerp(heel, weight)
	var d_f := (heel_f - t_f).normalized()
	t_f = heel_f - d_f * L
	var rot := _turn_from(d_b, d_f)
	_skel.set_bone_global_pose(_stick, Transform3D(rot * bp.basis, t_f))
	# the hands with the stick, the arms onto them
	for w in ["r", "l"]:
		var c: Dictionary = _arm[w]
		var off: Vector3 = held[w][0]
		var hand_b: Basis = held[w][1]
		_arm_to(c, t_f + rot * off, rot * hand_b)


## The smallest rotation taking direction a to b.
static func _turn_from(a: Vector3, b: Vector3) -> Basis:
	var ax := a.cross(b)
	if ax.length() < 1e-6:
		return Basis.IDENTITY
	return Basis(ax.normalized(), a.angle_to(b))


## One arm (two bones) onto a wrist at `wrist` with the hand's basis `hb`; the elbow keeps the side the clip bent it to.
func _arm_to(c: Dictionary, wrist: Vector3, hb: Basis) -> void:
	var sh := _skel.get_bone_global_pose(c.up).origin
	var el0 := _skel.get_bone_global_pose(c.lo).origin
	var wr0 := _skel.get_bone_global_pose(c.hand).origin
	var a: float = c.a
	var b: float = c.b
	var to := wrist - sh
	var dist := clampf(to.length(), absf(a - b) + 1e-4, (a + b) * 0.9995)
	var dhat := to.normalized() if to.length() > 1e-6 else (wr0 - sh).normalized()
	var pole := el0 - (sh + wr0) * 0.5
	var pp := pole - dhat * pole.dot(dhat)
	pp = pp.normalized() if pp.length() > 1e-5 else dhat.cross(Vector3(0, 0, 1)).normalized()
	var cos_a := clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
	var el := sh + (dhat * cos_a + pp * sqrt(maxf(0.0, 1.0 - cos_a * cos_a))) * a
	var wn := sh + dhat * dist
	var up_p := _skel.get_bone_global_pose(c.up)
	var lo_p := _skel.get_bone_global_pose(c.lo)
	_skel.set_bone_global_pose(c.up, Transform3D(_turn_from((el0 - sh).normalized(), (el - sh).normalized()) * up_p.basis, sh))
	_skel.set_bone_global_pose(c.lo, Transform3D(_turn_from((wr0 - el0).normalized(), (wn - el).normalized()) * lo_p.basis, el))
	_skel.set_bone_global_pose(c.hand, Transform3D(hb, wn))
