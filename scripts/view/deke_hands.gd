class_name DekeHands
extends RefCounted
## The dekes and dangles, drawn on the real puck (#390, the owner: "when you do deke, it looks weird. the puck hardly
## moves and the animation doesn't track that movement"), each with its own body (#414, the owner: "Current ones only":
## the moves the game has, each moved as a real skater moves it, legs included). A layer on top of the clips, for every
## look (they share one rig). The blade is laid on Skater.blade() every frame, wherever the sim has the puck, and the
## body follows it:
##  - the hips carry the weight: they shift over the knee on the puck's side and drop (or rise), and both legs are solved
##    back onto the skates the clip put on the ice (two bones, the knee where the clip bent it), so the puck-side knee
##    bends deeper and the other leg straightens: the push. A wide move sets the skates wider too;
##  - the chest turns toward the puck (CHEST_TURN of the angle between where the clip's blade is and the puck, at most
##    CHEST_MAX), the shoulder on the puck's side dips and the chest leans into the reach or comes up out of it;
##  - the head either reads the play (square up the ice, as in a deke) or looks down at the blade (the toe drag and the
##    backhand), as the move does;
##  - the stick turns about the top hand so its heel sits BLADE_HALF behind the puck (the puck on the blade's middle);
##    when the puck is further out than the stick is long from the top hand, the top hand goes out after it; on the
##    backhand the top hand comes across the chest and up (the shaft steeper), and the toe drag rolls the blade over,
##    toe down, to cup the puck;
##  - both hands go with the stick (each keeps its place on the shaft and its grip as the clip had it) and each arm is
##    solved onto its hand (two bones, the elbow where the clip bent it).
## The moves (#414, from reference footage of each: Claude's reading, numbers in MOVES below):
##  - the deke (X), either way: the forehand-backhand deke's sweep with a shoulder fake's push. The weight rides over the
##    knee on the side the puck goes, the lead shoulder dips into it, the trailing leg pushes off long, the head stays up
##    reading the defender; to the backhand the top hand pushes across the chest. Over the deke clip's legs (its step).
##  - the toe drag (RB, stick back): the blade rolls toe down and snaps the puck in; the body starts bent over it with the
##    weight on the forehand leg and comes up centred as the puck arrives, the head down on the puck throughout.
##  - the puck across (RB to a side), held on the backhand and back: the shoulders turn to the side the puck is on, the
##    top hand comes across and up, the torso tilts to the puck and the weight goes over that knee; the head turned down
##    to the blade. Back to the forehand it all unwinds the same way.
##  - the shield (RB held, no reference: Claude's): low and wide, the puck-side shoulder away and the other one dipped
##    toward the checker, the weight over the puck's side.
## Between the legs keeps the deke clip held as before (#218; the owner left that move out of #414).
##  - the stick check (#524, Sean: "the poke checks do not reach very far compared to how long the new sticks are"): the
##    poke clip's jab, the blade laid where the sim's is (Match.sweep_at) with the top hand alone (poke): the arm out
##    straight, and the hips after it over the front knee as far as that takes.
## Worked out from the skater's fields every frame after the clips (SkaterView.sync), nothing kept in the sim: online
## and replays need nothing new; the mirrored left shot is the same maths in the skeleton's own space.

const CLIP_REACH := 0.50       # m: the deke clip's own puck past the stick side (skate_poses.DEKE_REACH, as baked)
const CLIP_BACK := 0.15        # m: and across to the backhand (skate_poses.DEKE_BACK)
const CHEST_TURN := 0.6        # of the angle (seen from the chest) from the clip's blade to the puck, the chest turns
const CHEST_MAX := 38.0        # degrees at most
const HEAD_ON := 1.0           # the head turned to look at the puck (its yaw over the ice, at most HEAD_MAX) ...
const HEAD_SQUARE := 0.0       # ... or square up the ice, reading the play
const HEAD_MAX := 50.0         # degrees the head turns off up-ice at most
const BLADE_HALF := 0.14       # m: the puck sits this far along the blade from its heel (StickHands.BLADE_HALF)
const FOLD := 0.12             # of the arm: the top hand comes no nearer its own shoulder than this; it goes out in front of him instead (#463)
const FADE := 0.1              # s in and out
const TOE_FADE := 0.05         # s in for the toe drag: its snap is only Match.TOE_TIME long, the lean has to be there
const DANGLE_OFF := 0.02       # m: the puck this far off its carry spot is a dangle's (SkaterView: the same test)

const SQUARE_MAX := 0.7        # rad the blade is rolled to face a shot's way, at most (ShotStick)

const POKE_IN := 0.06          # s for the stick check's blade to come onto the sim's ...
const POKE_OUT := 0.12         # ... and off it, back to the clip, before the check ends
const POKE_ARM := 0.97         # of the arm's length: how straight it goes
const POKE_LUNGE := 0.55       # m at most the hips go after the blade (a 1.8 m skater)
const POKE_LOW := 0.22         # of that they go down, too
const POKE_WIDE := Vector2(60.0, 100.0)   # degrees off the way the body faces: from here the reach fades, to none (behind him)

# Each move's body at its fullest (metres for a 1.8 m skater, degrees). shift: the hips over toward the puck's side;
# drop: the hips down (knees deeper); spread: each skate further out; pitch: the chest leans forward (+) or comes up
# (-); roll: the shoulder on the puck's side dips; head: how much the head turns with the chest (HEAD_ON / HEAD_SQUARE)
# and nods down (+) (1 looks at the puck, 0 faces up the ice); top: the top hand up and across the chest toward the backhand; blade: the blade rolled, toe down.
const MOVES := {
	"deke": {"shift": 0.07, "drop": 0.07, "spread": 0.0, "pitch": 6.0, "roll": 10.0, "head": HEAD_SQUARE, "nod": -6.0,
			"top_up": 0.0, "top_across": 0.0, "blade": 0.0},
	"deke_back": {"shift": 0.07, "drop": 0.06, "spread": 0.0, "pitch": 4.0, "roll": 12.0, "head": HEAD_SQUARE,
			"nod": -6.0, "top_up": 0.07, "top_across": 0.12, "blade": 0.0},
	"toe_reach": {"shift": 0.08, "drop": 0.07, "spread": 0.03, "pitch": 16.0, "roll": 8.0, "head": HEAD_ON, "nod": 16.0,
			"top_up": 0.0, "top_across": 0.0, "blade": 30.0},
	"toe_in": {"shift": 0.0, "drop": 0.02, "spread": 0.03, "pitch": -10.0, "roll": 0.0, "head": HEAD_ON, "nod": 26.0,
			"top_up": 0.03, "top_across": 0.0, "blade": 30.0},
	"across": {"shift": 0.10, "drop": 0.05, "spread": 0.02, "pitch": 4.0, "roll": 20.0, "head": HEAD_ON, "nod": 16.0,
			"top_up": 0.10, "top_across": 0.10, "blade": 0.0},
	"shield": {"shift": 0.06, "drop": 0.10, "spread": 0.06, "pitch": 8.0, "roll": -10.0, "head": HEAD_SQUARE, "nod": 0.0,
			"top_up": 0.0, "top_across": 0.0, "blade": 0.0},
}

var _skel: Skeleton3D
var _stick := -1
var _chest := -1
var _head := -1
var _face := -1                # headfront: a point ahead of the face
var _hips := -1
var _arm := {}                 # "r" / "l": {up, lo, hand, a, b}
var _leg := {}                 # "r" / "l": {up, lo, hand (the ankle), a, b}
var _len := 1.3                # the stick's length, m
var _size := 1.0
var weight := 0.0
var _body := {}                # the body this frame (MOVES, blended), kept while it fades out
var _spot := Vector3.ZERO      # where the puck was on the blade (the skater's own frame: right, up, ahead), kept too:
                               # a puck lost or shot mid-move doesn't drag the fading blade after a new spot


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
	h._hips = h._skel.find_bone("Hips")
	h._face = h._skel.find_bone("headfront")
	if h._stick < 0 or h._chest < 0 or h._head < 0:
		return null
	for side in [["r", "Right"], ["l", "Left"]]:
		var c := h._limb(side[1] + "Arm", side[1] + "ForeArm", side[1] + "Hand")
		if c.is_empty():
			return null
		h._arm[side[0]] = c
		var g := h._limb(side[1] + "UpLeg", side[1] + "Leg", side[1] + "Foot")
		if not g.is_empty():
			h._leg[side[0]] = g
	if h._hips < 0 or h._leg.size() < 2:
		h._leg = {}            # (no legs to carry the weight: the upper body only)
	var f := FileAccess.open("res://assets/skaters/%s.json" % look, FileAccess.READ)
	if f != null:
		var j: Variant = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			h._len = float((j as Dictionary).get("stick_len", 1.3))
			h._size = float((j as Dictionary).get("height", 1.8)) / 1.8
	return h


func _limb(a: String, b: String, c: String) -> Dictionary:
	var up := _skel.find_bone(a)
	var lo := _skel.find_bone(b)
	var end := _skel.find_bone(c)
	if up < 0 or lo < 0 or end < 0:
		return {}
	var ru := _skel.get_bone_global_rest(up).origin
	var rl := _skel.get_bone_global_rest(lo).origin
	var rh := _skel.get_bone_global_rest(end).origin
	return {"up": up, "lo": lo, "hand": end, "a": ru.distance_to(rl), "b": rl.distance_to(rh)}


## Which move this frame, and its body (MOVES blended by where the move is): {} for none. `free`: no action clip plays
## (SkaterView: a dangle is drawn over the skating, the deke over its own clip).
static func body_of(s: Skater, free: bool) -> Dictionary:
	if not s.has_puck:
		return {}
	if s.state == Skater.State.DEKE:
		var a := s.deke_out()
		var fore := s.deke_dir * s.stick_side > 0.0
		return _scaled(MOVES.deke if fore else MOVES.deke_back, a, 1.0 if fore else -1.0)
	if s.state != Skater.State.SKATE or not free or s.dangle == Skater.DANGLE_LEGS:
		return {}
	var df := s.hand_f - Skater.HAND_F
	var dz := s.hand_z - s.carry_z()
	if absf(df) <= DANGLE_OFF and absf(dz) <= DANGLE_OFF:
		return {}
	var kind := s.dangle
	if kind == 0:              # (coming back from one, or set by a picture tool: read it off where the puck is)
		kind = Skater.DANGLE_TOE if dz < -0.2 and s.hand_f > -0.25 and s.hand_z > Match.shield_z(s) + 0.15 \
				else (Skater.DANGLE_SHIELD if s.hand_z < Match.shield_z(s) + 0.15 else Skater.DANGLE_ACROSS)
	match kind:
		Skater.DANGLE_TOE:
			# the snap: from bent over it on the forehand leg (the reach) up to centred as it arrives, then held; how far
			# in it is says how much of the move is on (the way back out unwinds it)
			var u := clampf(s.dangle_t / Match.TOE_TIME, 0.0, 1.0) if s.dangle == Skater.DANGLE_TOE else 1.0
			var e := u * u * (3.0 - 2.0 * u)
			var b := _blend(MOVES.toe_reach, MOVES.toe_in, e)
			var k := clampf(-dz / (Match.TOE_BACK * 0.7), 0.0, 1.0) if u >= 1.0 else 1.0
			return _scaled(b, k, 1.0)
		Skater.DANGLE_SHIELD:
			var k := clampf(-dz / (s.carry_z() - Match.shield_z(s)), 0.0, 1.0)
			return _scaled(MOVES.shield, k, 1.0 if s.hand_f >= 0.0 else -1.0)
		_:
			# the puck across (and between the legs' way back): by how far over to the backhand it is
			var k := clampf(-df / (Skater.HAND_F + Match.BACKHAND + Match.BACKHAND_REACH), 0.0, 1.0)
			return _scaled(MOVES.across, k, -1.0)


static func _blend(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = lerpf(float(a[key]), float(b[key]), u)
	return out


## A move's body at `k` of its fullest, on side `side` (+1 the forehand, -1 the backhand). The head's turn isn't scaled.
static func _scaled(m: Dictionary, k: float, side: float) -> Dictionary:
	var out := {}
	for key in m:
		out[key] = float(m[key]) * (k if key != "head" else 1.0)
	out["side"] = side
	out["k"] = k
	return out


## Every frame, after the clips (and before StickHands, which only draws while skating). `free`: no action clip plays.
func apply(s: Skater, dt: float, free := false) -> void:
	if s.state == Skater.State.STICK and s.stick_dir != Vector3.ZERO:
		poke(s)
	var body := body_of(s, free)
	var want := not body.is_empty()
	if want:
		_body = body
		var off := s.blade() - s.pos
		_spot = Vector3(off.dot(s.right()), off.y, off.dot(s.forward()))
	var fade := TOE_FADE if s.dangle == Skater.DANGLE_TOE and want else FADE
	weight = move_toward(weight, 1.0 if want else 0.0, dt / fade) if dt > 0.0 else (1.0 if want else 0.0)
	if weight <= 0.001:
		_body = {}
		return
	lay(s, _body, s.pos + s.right() * _spot.x + Vector3.UP * _spot.y + s.forward() * _spot.z, weight)


## The blade's middle on `at` (in the world; `high` m off the ice there), the body as `body` has it (MOVES, _scaled), `weight`
## of it. `square`: a shot's way (ShotStick): the blade's face is turned to it.
func lay(s: Skater, body: Dictionary, at: Vector3, weight: float, high := 0.0, square := Vector3.ZERO) -> void:
	var X := _skel.global_transform
	var Xi := X.affine_inverse()
	var k := 1.0 / maxf(X.basis.y.length(), 1e-6)               # metres -> skeleton units
	var up := (Xi.basis * Vector3.UP).normalized()
	var fwd := Xi.basis * s.forward()
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var fore := Xi.basis * (s.right() * s.stick_side)          # the forehand's side, in the skeleton
	fore = (fore - up * fore.dot(up)).normalized()
	var sd: float = body.side
	var side_v := fore * sd                                     # toward the side the move puts the puck
	var w := weight * _size * k                                 # metres of a move, in skeleton units, faded
	var L := _len * k
	var puck := Xi * at
	puck -= up * puck.dot(up)
	puck += up * ((Xi * s.pos).dot(up) + high * k)              # on the ice under the sim's puck
	# the weight: the hips over the puck's side and down, the legs back onto the skates (and the skates wider)
	if not _leg.is_empty():
		var feet := {}
		for g in ["r", "l"]:
			var c: Dictionary = _leg[g]
			feet[g] = _skel.get_bone_global_pose(c.hand)
		var hp := _skel.get_bone_global_pose(_hips)
		place(_skel, _hips, Transform3D(hp.basis, hp.origin + side_v * float(body.shift) * w - up * float(body.drop) * w))
		for g in ["r", "l"]:
			var c: Dictionary = _leg[g]
			var ft: Transform3D = feet[g]
			var out := ft.origin - _skel.get_bone_global_pose(_hips).origin
			var way := signf(out.dot(fore)) if absf(out.dot(fore)) > 1e-4 else (1.0 if g == "l" else -1.0)
			_limb_to(c, ft.origin + fore * way * float(body.spread) * w, ft.basis)
	# the chest (and the head on it) turns toward the puck from where the clip's blade is, dips the puck-side shoulder
	# and leans in (or comes up)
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
	var pitch_ax := up.cross(fwd).normalized()                  # turning about this leans forward
	var dip := -signf(fwd.cross(side_v).dot(up))                # turning about fwd by +dip lowers the puck's side
	var turn := Basis(up, ang) * Basis(fwd, dip * deg_to_rad(float(body.roll)) * weight) \
			* Basis(pitch_ax, deg_to_rad(float(body.pitch)) * weight)
	face_to(_skel, _chest, turn * cp.basis)
	# the head: turned over the ice to the puck (on the blade) or up the ice (reading the play), and nodded
	var hb2 := _skel.get_bone_global_pose(_head)
	var yaw := 0.0
	if _face >= 0:
		var face := _skel.get_bone_global_pose(_face).origin - hb2.origin
		face -= up * face.dot(up)
		var to_puck := puck - hb2.origin
		to_puck -= up * to_puck.dot(up)
		if square != Vector3.ZERO:      # (a shooter looks where he shoots)
			to_puck = Xi.basis * square
			to_puck -= up * to_puck.dot(up)
		var want_dir := to_puck.normalized() if square != Vector3.ZERO else fwd.slerp(to_puck.normalized(), clampf(float(body.head), 0.0, 1.0)) if to_puck.length() > 1e-4 else fwd
		var lim := deg_to_rad(HEAD_MAX)
		var aim := clampf(fwd.signed_angle_to(want_dir, up), -lim, lim)
		if face.length() > 1e-4:
			yaw = angle_difference(fwd.signed_angle_to(face.normalized(), up), aim) * weight
	var look := Basis(up, yaw) * Basis(pitch_ax, deg_to_rad(float(body.nod)) * weight)
	face_to(_skel, _head, look * hb2.basis)
	# where the clip's hands are on the stick now that the body has moved (the arms hang off it)
	bp = _skel.get_bone_global_pose(_stick)
	var t_b := bp.origin
	var d_b := bp.basis.y.normalized()
	var held := {}
	for h in ["r", "l"]:
		var c: Dictionary = _arm[h]
		var hp := _skel.get_bone_global_pose(c.hand)
		held[h] = [hp.origin - t_b, hp.basis]
	# the top hand up and across the chest (the backhand), then the heel BLADE_HALF behind the puck along the blade's
	# toe (the shaft's way over the ice), from the top hand
	var t0 := t_b + up * float(body.top_up) * w - fore * float(body.top_across) * w
	var heel := puck
	var d := d_b
	var t := t0
	for i in 3:
		var toe := d - up * d.dot(up)
		toe = toe.normalized() if toe.length() > 1e-4 else d_b
		if square != Vector3.ZERO:
			toe = Basis(up, _across(toe, up, Xi.basis * square)) * toe
		heel = puck - toe * (BLADE_HALF * _size * k)
		var span := heel - t
		if span.length() > L:                                   # out of the stick's reach: the top hand goes out too
			t = heel - span.normalized() * L
		d = (heel - t).normalized()
	var t_f := t_b.lerp(heel - d * L, weight)
	var heel_f := (t_b + d_b * L).lerp(heel, weight)
	var d_f := (heel_f - t_f).normalized()
	t_f = heel_f - d_f * L
	# bent low over it, his shoulder can come right down to the hand: the stick's top goes out in front of him
	var top: Dictionary = _arm.r
	var from := t_f + _turn_from(d_b, d_f) * (held.r[0] as Vector3) - _skel.get_bone_global_pose(top.up).origin
	var least := (float(top.a) + float(top.b)) * FOLD
	if from.length() < least:
		var ahead := from.dot(fwd)
		t_f += fwd * (sqrt(ahead * ahead + least * least - from.length_squared()) - ahead)
		d_f = (heel_f - t_f).normalized()
		t_f = heel_f - d_f * L
	# the blade rolled over, toe down (about the shaft: the toe of the blade is the way the puck's side is)
	var rot := Basis(d_f, -dip * deg_to_rad(float(body.blade)) * weight) * _turn_from(d_b, d_f)
	if square != Vector3.ZERO:
		# the blade lies along the shaft's way over the ice: rolled about the shaft toward lying across the shot's
		rot = Basis(d_f, _across(d_f - up * d_f.dot(up), up, Xi.basis * square) * weight * signf(d_f.dot(up))) * rot
	place(_skel, _stick, Transform3D(rot * bp.basis, t_f))
	# the hands with the stick, the arms onto them
	for h in ["r", "l"]:
		var c: Dictionary = _arm[h]
		var off: Vector3 = held[h][0]
		var hand_b: Basis = held[h][1]
		_limb_to(c, t_f + rot * off, rot * hand_b)


## How far (about up) a blade lying along `lies` is turned to lie across the way `way`, SQUARE_MAX at most.
static func _across(lies: Vector3, up: Vector3, way: Vector3) -> float:
	way -= up * way.dot(up)
	if lies.length() < 1e-4 or way.length() < 1e-4:
		return 0.0
	var a := up.cross(way.normalized())
	return clampf(lies.normalized().signed_angle_to(a if a.dot(lies) >= 0.0 else -a, up), -SQUARE_MAX, SQUARE_MAX)


## The stick check drawn as far as it goes: the blade's middle on the sim's (Match.sweep_at), over the poke clip.
func poke(s: Skater) -> void:
	var w := clampf(minf(s.state_t / POKE_IN, (Match.STICK_TIME - s.state_t) / POKE_OUT), 0.0, 1.0)
	var X := _skel.global_transform
	var Xi := X.affine_inverse()
	var up := (Xi.basis * Vector3.UP).normalized()
	var way := Xi.basis * s.stick_dir
	way = (way - up * way.dot(up)).normalized()
	var face := _skel.get_bone_global_pose(_hips).basis.z
	face = (face - up * face.dot(up)).normalized()
	w *= 1.0 - smoothstep(deg_to_rad(POKE_WIDE.x), deg_to_rad(POKE_WIDE.y), way.angle_to(face))
	if w <= 0.001 or _leg.is_empty():
		return
	var k := 1.0 / maxf(X.basis.y.length(), 1e-6)
	var L := _len * k
	var heel := Xi * (s.pos + Match.sweep_at(s, s.state_t / Match.STICK_SWEEP) - s.stick_dir * (BLADE_HALF * _size))
	var top: Dictionary = _arm.r
	var arm := (float(top.a) + float(top.b)) * POKE_ARM
	var bp := _skel.get_bone_global_pose(_stick)
	var d_b := bp.basis.y.normalized()
	var hand := _skel.get_bone_global_pose(top.hand)
	var hold := hand.origin - bp.origin
	# the stick's top a stick's length behind the heel, along the ice at the height it has, held ... then the hips after it
	# as far as the arm falls short
	var high := clampf((bp.origin - heel).dot(up), L * 0.2, L * 0.6)
	var t := heel - way * sqrt(L * L - high * high) + up * high
	t = bp.origin.lerp(t, w)
	var d := (d_b.lerp((heel - t).normalized(), w)).normalized()
	var rot := _turn_from(d_b, d)
	var sh := _skel.get_bone_global_pose(top.up).origin
	var gap := t + rot * hold - sh
	var flat := gap.dot(way)
	var side := gap - way * flat
	var go := maxf(flat - sqrt(maxf(arm * arm - side.length_squared(), 0.0)), 0.0)
	go = minf(go, POKE_LUNGE * _size * k)
	if go > 0.0:
		var feet := {}
		for g in ["r", "l"]:
			feet[g] = _skel.get_bone_global_pose((_leg[g] as Dictionary).hand)
		var hp := _skel.get_bone_global_pose(_hips)
		place(_skel, _hips, Transform3D(hp.basis, hp.origin + way * go - up * (go * POKE_LOW)))
		for g in ["r", "l"]:
			_limb_to(_leg[g], (feet[g] as Transform3D).origin, (feet[g] as Transform3D).basis)
	place(_skel, _stick, Transform3D(rot * bp.basis, t))
	_limb_to(top, t + rot * hold, rot * hand.basis)


## Where a goalie's catching hand has the puck (#525), in the world: in the palm, just past the wrist.
func glove() -> Vector3:
	var c: Dictionary = _arm.l
	var wr := _skel.get_bone_global_pose(c.hand).origin
	var el := _skel.get_bone_global_pose(c.lo).origin
	return _skel.global_transform * (wr + (wr - el).normalized() * (0.13 * _size / maxf(_skel.global_transform.basis.y.length(), 1e-6)))


## Turns `bone` to `b` (the skeleton's space), and only turns it. The clips write no place or size for a bone that never
## changes them, so set_bone_global_pose, which writes all three, would leave its rounding on the bone for the next frame
## to start from: at a high frame rate an arm or a head was soon squashed flat (#453). A size a clip does move (a
## scaled arm's, #38; the Ranger's arrow) stays the clip's.
static func face_to(skel: Skeleton3D, bone: int, b: Basis) -> void:
	var par := skel.get_bone_parent(bone)
	var pb := skel.get_bone_global_pose(par).basis if par >= 0 else Basis.IDENTITY
	if absf(pb.determinant()) < 1e-9 or absf(b.determinant()) < 1e-9 or not (b.x.is_finite() and b.y.is_finite() and b.z.is_finite()):
		return
	skel.set_bone_pose_rotation(bone, _quat(pb.inverse() * b))


## Puts a bone every clip moves (the hips, the stick) at `at`, in the skeleton's space: its place and its turn, no size.
static func place(skel: Skeleton3D, bone: int, at: Transform3D) -> void:
	var par := skel.get_bone_parent(bone)
	skel.set_bone_pose_position(bone, skel.get_bone_global_pose(par).affine_inverse() * at.origin if par >= 0 else at.origin)
	face_to(skel, bone, at.basis)


## The smallest rotation taking direction a to b.
static func _turn_from(a: Vector3, b: Vector3) -> Basis:
	var ax := a.cross(b)
	if ax.length() < 1e-6:
		return Basis.IDENTITY
	return Basis(ax.normalized(), a.angle_to(b))


## One limb (two bones: an arm or a leg) onto its end at `wrist` with the end bone's basis `hb`; the elbow (the knee)
## keeps the side the clip bent it to, or goes toward `bend`.
func _limb_to(c: Dictionary, wrist: Vector3, hb: Basis, bend := Vector3.ZERO) -> void:
	var sh := _skel.get_bone_global_pose(c.up).origin
	var el0 := _skel.get_bone_global_pose(c.lo).origin
	var wr0 := _skel.get_bone_global_pose(c.hand).origin
	var a: float = c.a
	var b: float = c.b
	var to := wrist - sh
	var dist := clampf(to.length(), absf(a - b) + 1e-4, (a + b) * 0.9995)
	var dhat := to.normalized() if to.length() > 1e-6 else (wr0 - sh).normalized()
	var pole := el0 - (sh + wr0) * 0.5 if bend == Vector3.ZERO else bend
	var pp := pole - dhat * pole.dot(dhat)
	pp = pp.normalized() if pp.length() > 1e-5 else dhat.cross(Vector3(0, 0, 1)).normalized()
	var cos_a := clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
	var el := sh + (dhat * cos_a + pp * sqrt(maxf(0.0, 1.0 - cos_a * cos_a))) * a
	var wn := sh + dhat * dist
	var up_p := _skel.get_bone_global_pose(c.up)
	var lo_p := _skel.get_bone_global_pose(c.lo)
	face_to(_skel, c.up, _turn_from((el0 - sh).normalized(), (el - sh).normalized()) * up_p.basis)
	face_to(_skel, c.lo, _turn_from((wr0 - el0).normalized(), (wn - el).normalized()) * lo_p.basis)
	face_to(_skel, c.hand, hb)


## A basis's rotation as a quaternion, built from its axes (Basis.get_rotation_quaternion() refuses a basis a few
## millionths off square, as a float rotation chain makes it).
static func _quat(b: Basis) -> Quaternion:
	var y := b.y.normalized()
	var q := Quaternion(Vector3.UP, y) if y.dot(Vector3.UP) > -0.9999 else Quaternion(Vector3.RIGHT, PI)
	var z0 := q * Vector3.BACK
	var z := b.z - y * b.z.dot(y)
	if z.length() < 1e-6:
		return q.normalized()
	return (Quaternion(y, z0.signed_angle_to(z.normalized(), y)) * q).normalized()
