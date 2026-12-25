class_name StickHands
extends RefCounted
## Stickhandling, drawn (ticket 245, the owner: "skating with the puck, so the handler moves slightly side to side in
## front of them, moving the stick over the puck to switch sides"). A layer on top of a skater's baked clips, for looks
## built with the hip carry (tools/skaters/build_all.py CARRY "hip"; the look's .json says "carry": "hip"). Other looks
## get none and are drawn exactly as before.
##
## The baked clips move the body, the legs and, roughly, the stick. While the skater carries the puck and no action
## clip plays, this layer takes the stick and the arms over, the other way round from the clips: the PUCK drives.
##  - the puck is drawn a little to either side of where the sim has it (puck_shift, at most SWING metres: a view
##    thing only, the sim's puck never moves; SkaterView hands it to PuckView), once over and back per stride cycle
##    while striding (Skater.stride, so it keeps the stride's rhythm), slower and smaller gliding, still when standing;
##  - the blade goes with it: on the outside of the puck as it pushes it across, lifted over it half way, set down on
##    its far side to catch it, cupped over it (rolled about the shaft) each time;
##  - the stick is laid from the blade to the top hand (which swings the other way a little: it drives the stick, the
##    bottom hand is the pivot), and both arms are solved onto the shaft: two-bone IK, the top hand by the butt, the
##    bottom hand two fifths of the way down, slid to where that arm reaches;
##  - the chest turns and tips with the puck, the head stays on the play.
## Everything is worked out from the skater's fields and this view's own clock, every frame, after the clips: nothing
## is kept in the sim, so online play and replays need nothing new, and the mirrored left shot is the same code (the
## maths is done in the skeleton's own space, under the mirror).
##
## Its weight follows the action clips' fade (SkaterView hands it 1 - the action weight), so a shot, a pass, a deke, a
## dangle or a check blends in and out of it as it does out of the skating clips: no hand jumps.

const SWING := 0.11            # m: the drawn puck goes this far either side of the sim's (Match.STICK_R is 0.3)
const GLIDE_SWING := 0.6       # of it while gliding ...
const GLIDE_RATE := 1.0        # ... at this many times over and back a second
const PHASE := 0.5             # of a stride cycle: where in the stride the puck is furthest out on the forehand (0.5: as
                               # the off-side skate starts its push; the puck goes against the hips' sway)
const CATCH := 0.5             # swings a second: the swing comes back into the stride's step this much faster or slower than the
                               # stride itself (#513: it raced there at three a second as a turn began or ended: the stick
                               # flicked across)
const RATE_EASE := 0.12        # s: ... and its speed follows over this long
const FACE := 0.15              # m: the blade's middle sits this far outside the puck's middle (the puck is drawn big: 9 cm
                               # round, 6 cm high), so the blade, cupped, stands beside it and not in it
# The hop (ticket 261, the owner: "make sure the stick goes over the puck instead of through it"), by how far out the
# puck is (1 its furthest, 0 the middle): up before the blade moves across, across only while it is up, then down.
const HOP_UP := 0.72           # the blade starts up
const HOP_OVER := 0.45         # ... is all the way up, and goes across
const LIFT := 0.115            # m: how high the blade's heel goes: its bottom edge clears the drawn puck's top
const CUP := 14.0              # degrees the blade rolls over the puck on each side
const TOP_SWING := 0.05        # m: the top hand swings the other way (the lever about the bottom hand)
const GAP := 0.37              # the bottom hand this share of the stick below the top (skate_poses.HIP_GAP), or the .json's "grip_gap"
const GAP_LEAST := 0.85        # ... and never nearer it than this much of that, however far down the top one rides (#463)
const GAP_SLIDE := 0.045       # ... sliding this much up and down the shaft as the stick swings: apart out on the forehand, closer across
const CHEST_YAW := 5.0         # degrees the chest turns with the puck
const CHEST_ROLL := 2.5        # ... and tips
const FADE := 0.15             # s to take over after picking the puck up
const BLADE_HALF := 0.14       # skate_poses.BLADE_HALF: the puck sits this far along the blade from its heel
const HAND_OFF := 0.065        # build_skater.HAND_OFF: the wrist to the middle of the hand, for a 1.8 m body
# where the elbows point, model space (x its left, y up, z ahead): skate_poses.HIP_ELBOW, HIP_ELBOW_LOW. The top one up and
# out, the lower one out from his side (#509, Sean: "the elbows need to be up, not bent inwards"; with the short sticks
# before it the top arm was folded so tight that up it flapped like a wing, #453)
const ELBOW_TOP := Vector3(-0.9, 0.75, -0.15)
const ELBOW_BOTTOM := Vector3(0.9, -0.1, -0.45)
const UNDER_ELBOW := Vector3(0.6, -0.7, -0.3)    # ... a Dragon-Knight's lower one (build_skater.solve's default)
const ELBOW_LEVEL := 0.05      # m (a 1.8 m body): the top one no higher than this over its shoulder (skate_poses.ELBOW_LEVEL)
const ELBOW_EASE := 0.3        # s: an elbow comes round to there, it doesn't snap
# the top hand under the hop (#453)
const TOP_GRIP := 0.06         # m: it holds the stick this far down from the butt, room for the shaft to run through it
const HOP_EASE := 0.4          # of the swing's cycle: its place is eased over this much of it ...
const HOP_SAMPLES := 7         # ... looked at this many times
const RIDE_EASE := 0.08        # s: ... and over this long while the swing is only starting
const WRIST_SHARE := 0.5       # of the lower hand's turn on the shaft, the forearm takes this much
const ELBOW_SPIN := 5.0        # rad/s: an elbow goes round its arm no faster than this (#513)
const TWIST_MOST := 14.0       # rad/s: ... and the hand's turn the forearm shares, no faster than this
const TWIST_OVER := 1.2        # rad: how far past its range (_twist) that is let run on before it is counted afresh
const TWIST_FROM := -1.5 * PI  # (see _twist)
# which way each hand's fingers point off the shaft: skate_poses.HIP_OUT_*. Both thumbs toward the blade, as on a bat:
# the top hand over the stick, its palm down; the bottom hand on the shaft's outer side, the back of the hand outside, its
# palm across (ticket 263, the owner, with a photo: "the bottom hand is too far under. Use this as your gold standard")
# (#509, Sean, a close-up: "Notice now the wrist also points outward": the top hand is angled in and down from a wrist outside
# and above the shaft, its back outward)
const OUT_TOP := Vector3(-0.05, -0.65, -0.75)
const OUT_BOTTOM := Vector3(0.0, -0.62, -0.78)
# ... and the Dragon-Knights' (the look's .json says "top_grip": "under"): skate_poses.UNDER_OUT_*, the lower hand over
# the shaft, the top hand beneath it, palm up
const UNDER_TOP := Vector3(0.87, -0.40, -0.20)
const UNDER_BOTTOM := Vector3(0.45, -0.62, -0.62)

static var _info := {}         # look -> its .json (or {})
static var try_phase := PHASE  # the picture tools' knob (carry_strip.gd --phase=): the game never changes it

var puck_shift := Vector3.ZERO # world: where the puck is drawn, from the sim's
var weight := 0.0              # how much of the pose is this layer's now

var _skel: Skeleton3D
var _stick := -1
var _chest := -1
var _head := -1
var _arm := {}                 # "r" (top) / "l" (bottom): {up, lo, hand, a, b, d0u, d0f, h0, palm0, rest_*}
var _under := false             # the top hand holds the stick from beneath
var wide := 0.0                # m further out than FACE it stands: a fat blade (the .json's "blade_wide", #463)
var _len := 1.0                # the stick's length, m
var _gap := GAP                # the hands this far apart on it: closer for short arms (#509)
var _size := 1.0               # the body against a 1.8 m person
var _carry := 0.0              # 0..1: carrying, faded
var _amp := 0.0                # 0..1: how wide it swings now
var _hop := 0.0                # 0..1: how much the blade changes sides (1 moving, 0 standing: it rests outside)
var _fresh := true             # nothing drawn yet since it took over: the elbows start where the clip has them
var _ride := 0.0               # m from the blade's heel to the top hand, eased over the hop
var _rate := 0.0               # ... and how fast it goes, cycles a second
var _stride := 0.0             # the stride the frame before
var _phase := 0.0              # the swing's cycle, 0..1 (0: the puck furthest out on the forehand)
var _stick_rest := Basis.IDENTITY
var _ms := Basis.IDENTITY      # model space (x its left, y up, z ahead) -> the skeleton's own space, directions


## The layer for a look, or null when the look isn't built for it.
static func make(look: String, model: Node3D) -> StickHands:
	if not _info.has(look):
		var d := {}
		var f := FileAccess.open("res://assets/skaters/%s.json" % look, FileAccess.READ)
		if f != null:
			var j: Variant = JSON.parse_string(f.get_as_text())
			if j is Dictionary:
				d = j
		_info[look] = d
	var info: Dictionary = _info[look]
	if String(info.get("carry", "")) != "hip":
		return null
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	var h := StickHands.new()
	h._skel = found[0] as Skeleton3D
	h._under = String(info.get("top_grip", "")) == "under"
	h.wide = float(info.get("blade_wide", 0.0))
	h._len = float(info.get("stick_len", 1.3))
	h._size = float(info.get("height", 1.8)) / 1.8
	h._gap = float(info.get("grip_gap", GAP))
	var rel := Transform3D.IDENTITY     # the skeleton in the model's space (walking up to the model's root)
	var n: Node = h._skel
	while n != null and n != model:
		if n is Node3D:
			rel = (n as Node3D).transform * rel
		n = n.get_parent()
	h._ms = rel.basis.orthonormalized().inverse()
	if not h._measure():
		return null
	return h


func _measure() -> bool:
	_stick = _skel.find_bone("fb_stick")
	_chest = _skel.find_bone("Spine01")
	_head = _skel.find_bone("Head")
	if _stick < 0 or _chest < 0 or _head < 0:
		return false
	_stick_rest = _skel.get_bone_global_rest(_stick).basis
	var back := _ms * Vector3(0, 0, -1)
	var down := _ms * Vector3(0, -1, 0)
	for side in [["r", "Right"], ["l", "Left"]]:
		var up := _skel.find_bone(side[1] + "Arm")
		var lo := _skel.find_bone(side[1] + "ForeArm")
		var hand := _skel.find_bone(side[1] + "Hand")
		if up < 0 or lo < 0 or hand < 0:
			return false
		var ru := _skel.get_bone_global_rest(up)
		var rl := _skel.get_bone_global_rest(lo)
		var rh := _skel.get_bone_global_rest(hand)
		var d0u := (rl.origin - ru.origin).normalized()
		var d0f := (rh.origin - rl.origin).normalized()
		_arm[side[0]] = {"up": up, "lo": lo, "hand": hand, "a": (rl.origin - ru.origin).length(),
				"b": (rh.origin - rl.origin).length(), "d0u": d0u, "d0f": d0f, "h0": back.cross(d0u).normalized(),
				"palm0": (down - d0f * down.dot(d0f)).normalized(), "rest_up": ru.basis, "rest_lo": rl.basis,
				"rest_hand": rh.basis}
	return true


## The rotation that takes the frame (a0 along, b0 beside) to (a1, b1): build_skater.frame_map.
static func _frame_map(a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3) -> Basis:
	return _frame(a1, b1) * _frame(a0, b0).transposed()


static func _frame(a: Vector3, b: Vector3) -> Basis:
	var x := a.normalized()
	var y := b - x * b.dot(x)
	if y.length() < 1e-5:
		y = x.cross(Vector3(0.3, 0.9, 0.2))
	y = y.normalized()
	return Basis(x, y, x.cross(y))


## The stick's frame for a shaft along d (build_skater.stick_frame): y along the shaft, x level across it.
static func _stick_frame(d: Vector3, up: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(up)
	if x.length() < 1e-4:
		x = Vector3(1, 0, 0)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## The swing at phase ph (0..1): [the puck's way out toward the forehand -1..1, the blade's side of it -1..1 (+ outside
## on the forehand), the blade's lift 0..1]. A pure function: the checks and the pictures use it too.
static func swing_at(ph: float) -> Array:
	var c := cos(TAU * ph)
	return [c, sin(clampf(c / HOP_OVER, -1.0, 1.0) * PI * 0.5), 1.0 - smoothstep(HOP_OVER, HOP_UP, absf(c))]


## Every frame, after the clips: lays the stick on the drawn puck and the hands on the stick. `free`: 1 with no action
## clip showing, down to 0 as one fades in (SkaterView's action weight, the other way up). Returns puck_shift.
func apply(s: Skater, dt: float, free: float) -> Vector3:
	var want := s.has_puck and s.state == Skater.State.SKATE
	_carry = move_toward(_carry, 1.0 if want else 0.0, dt / FADE) if dt > 0.0 else (1.0 if want else _carry)
	weight = _carry * clampf(free, 0.0, 1.0)
	# the swing's clock: the stride's while it strides, its own while it glides
	var speed := Vector2(s.vel.x, s.vel.z).length()
	var way := -1.0 if s.backward else 1.0
	if dt > 0.0:
		var rate := GLIDE_RATE
		if s.push > 0.05:
			var step := (fposmod(s.stride - _stride + 0.5, 1.0) - 0.5) * way
			var gap := fposmod(s.stride * way + try_phase - _phase - step + 0.5, 1.0) - 0.5
			if _carry <= dt / FADE:           # (only now picking the puck up: in step from the start)
				_phase += gap
				gap = 0.0
			rate = (step if absf(step) < 0.1 else 0.0) / dt + clampf(gap / RATE_EASE, -CATCH, CATCH)
		_rate = lerpf(_rate, rate, 1.0 - exp(-dt / RATE_EASE)) if _carry > dt / FADE else rate
		_phase = fposmod(_phase + dt * _rate, 1.0)
	_stride = s.stride
	var amp_to := 0.0
	if speed > 0.8:
		amp_to = 1.0 if s.push > 0.05 else GLIDE_SWING
	_amp = move_toward(_amp, amp_to, dt * 2.5)
	_hop = move_toward(_hop, 1.0 if amp_to > 0.0 else 0.0, dt * 2.5)
	puck_shift = Vector3.ZERO
	if weight <= 0.001:
		_fresh = true
		return puck_shift
	var sw := swing_at(_phase)
	var out: float = sw[0] * _amp
	var side: float = lerpf(1.0, sw[1], _hop)     # standing still the blade rests outside the puck, cupped over it
	# up whenever it isn't beside the puck, starting and stopping too: never through it
	var lift: float = maxf(sw[2] * _hop, smoothstep(0.0, 0.12, 1.0 - absf(side)))
	var fore := s.right() * s.stick_side                       # world: toward the forehand
	puck_shift = fore * (out * SWING * weight)
	# from here on in the skeleton's own space (under the mirror and the lean)
	var X := _skel.global_transform
	var Xi := X.affine_inverse()
	var k := 1.0 / maxf(X.basis.y.length(), 1e-6)               # metres -> skeleton units
	var up := (Xi.basis * Vector3.UP).normalized()
	var L := _len * k
	var bp := _skel.get_bone_global_pose(_stick)
	var t_b := bp.origin
	var d_b := bp.basis.y.normalized()
	var heel_b := t_b + d_b * L
	# the chest turns and tips with the puck; the head stays where it looked
	var head_b := _skel.get_bone_global_pose(_head).basis
	var cp := _skel.get_bone_global_pose(_chest)
	var turn := Basis(up, deg_to_rad(CHEST_YAW) * out * weight) * Basis((_ms * Vector3(0, 0, 1)).normalized(), deg_to_rad(-CHEST_ROLL) * out * weight)
	DekeHands.face_to(_skel, _chest, turn * cp.basis)
	DekeHands.face_to(_skel, _head, head_b)
	# the top hand swings against the blade; the blade's heel beside the drawn puck, lifted as it crosses over it
	var t_des := t_b + _ms * Vector3(-TOP_SWING * out, 0.0, 0.02 * (1.0 - out)) * (k * _size)
	var puck := Xi * (s.blade() + puck_shift)
	puck -= up * puck.dot(up)                                   # on the ice
	puck += up * (Xi * s.pos).dot(up)
	var side_x := (Xi.basis * fore).normalized()               # skeleton space: toward the forehand
	var heel := _heel(puck, t_des, d_b, up, side_x, side, lift, k)
	var d := (heel - t_des).normalized()
	# the hop pushes the stick's butt up and back along the shaft in three or four frames; the top hand rides it out
	# (#453: it threw his elbow about): it lets the shaft run through it a little and goes where the butt is on average
	# over that part of the swing. `slip`: how far down the shaft from the butt that is, now.
	var ride := 0.0
	for i in HOP_SAMPLES:
		var sj := swing_at(_phase + (float(i) / (HOP_SAMPLES - 1) - 0.5) * HOP_EASE)
		var oj: float = sj[0] * _amp
		var bj: float = lerpf(1.0, sj[1], _hop)
		var lj: float = maxf(sj[2] * _hop, smoothstep(0.0, 0.12, 1.0 - absf(bj)))
		var tj := t_des - _ms * Vector3(TOP_SWING * (oj - out), 0.0, 0.02 * (oj - out)) * (k * _size)
		var hj := _heel(puck + side_x * ((oj - out) * SWING * weight * k), tj, d_b, up, side_x, bj, lj, k)
		ride += (hj - tj).length() / HOP_SAMPLES
	ride /= k
	_ride = ride if _fresh or _hop >= 1.0 else lerpf(_ride, ride, 1.0 - exp(-dt / (RIDE_EASE * (1.0 - _hop))))
	var slip := clampf(_ride * k - (heel - t_des).length() + TOP_GRIP * _size * k, 0.0, 0.2 * L)
	# blended with the clips' own stick by this layer's weight; the blade's end is kept, the butt follows
	var heel_f := heel_b.lerp(heel, weight)
	var t_f := t_b.lerp(heel - d * L, weight)
	var d_f := (heel_f - t_f).normalized()
	t_f = heel_f - d_f * L
	var roll := deg_to_rad(CUP) * side * weight
	var rest_d := _stick_rest.y.normalized()
	var sb := Basis(d_f, roll) * _stick_frame(d_f, up) * _stick_frame(rest_d, _ms * Vector3.UP).transposed() * _stick_rest
	DekeHands.place(_skel, _stick, Transform3D(sb, t_f))
	# the hands onto the shaft
	var off := HAND_OFF * _size * k
	var want_gap := maxf((_gap + GAP_SLIDE * out) * L, slip + GAP_LEAST * _gap * L)
	_hand("r", t_f, d_f, slip, 0.0, 0.2 * L, _ms * (UNDER_TOP if _under else OUT_TOP), _ms * ELBOW_TOP, off, dt)
	_hand("l", t_f, d_f, want_gap, 0.14 * L, 0.5 * L, _ms * (UNDER_BOTTOM if _under else OUT_BOTTOM), _ms * (UNDER_ELBOW if _under else ELBOW_BOTTOM), off, dt)
	_fresh = false
	return puck_shift


## How far `hand` is turned from `arm` about `along` (both turns from the rest pose), radians. The lower hand always goes
## over the same way, up to and past half a turn, so it is counted that way round: the forearm never flips.
static func _twist(hand: Basis, arm: Basis, along: Vector3) -> float:
	var q := DekeHands._quat(hand) * DekeHands._quat(arm).inverse()
	var a := 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(along), q.w)
	return wrapf(a, TWIST_FROM, TWIST_FROM + TAU)


## The way `from`, `share` of the way round `ax` to `to`, no faster than ELBOW_SPIN (both square to `ax`).
static func _swing(from: Vector3, to: Vector3, ax: Vector3, share: float, dt: float) -> Vector3:
	var most := ELBOW_SPIN * dt
	return from.rotated(ax, clampf(from.signed_angle_to(to, ax) * share, -most, most)).normalized()


## The way `v` points square to `dhat`.
static func _across(v: Vector3, dhat: Vector3) -> Vector3:
	var p := v - dhat * v.dot(dhat)
	return p.normalized() if p.length() > 1e-5 else dhat.cross(Vector3(0, 0, 1)).normalized()


## The blade's heel beside a puck at `puck`, `side` of it and `lift` of a hop up, for a stick held at `top` (d_b: the way
## the clip holds it).
func _heel(puck: Vector3, top: Vector3, d_b: Vector3, up: Vector3, side_x: Vector3, side: float, lift: float, k: float) -> Vector3:
	var heel := puck
	var d := d_b
	for i in 2:
		var toe := d - up * d.dot(up)
		toe = toe.normalized() if toe.length() > 1e-4 else _ms * Vector3(0, 0, 1)
		# the blade's face looks across its toe: "outside the puck" is along that, not straight to the side (the shaft
		# comes down across the body, so the blade lies at a slant)
		var face := up.cross(toe).normalized()
		if face.dot(side_x) < 0.0:
			face = -face
		heel = puck - toe * (BLADE_HALF * _size * k) + face * (side * (FACE + wide) * k) + up * (lift * LIFT * k)
		d = (heel - top).normalized()
	return heel


## One arm onto the shaft (top end t, along d): the grip `want` along it, slid within [lo, hi] to where the arm reaches;
## blended with the clips' own arm by this layer's weight.
func _hand(which: String, t: Vector3, d: Vector3, want: float, lo: float, hi: float, out_dir: Vector3, elbow: Vector3,
		off: float, dt: float) -> void:
	var c: Dictionary = _arm[which]
	var f := out_dir - d * out_dir.dot(d)
	f = f.normalized() if f.length() > 1e-4 else d.cross(Vector3.UP).normalized()
	var p := (f.cross(d) if which == "l" else d.cross(f)).normalized()      # the thumb toward the blade
	var sh := _skel.get_bone_global_pose(c.up).origin
	var a: float = c.a
	var b: float = c.b
	var reach := (a + b) * 0.985
	# the wrist for a grip g along the shaft is t + d g - f off: the grips within reach are between two roots
	var cv := t - f * off - sh
	var cd := cv.dot(d)
	var disc := cd * cd - cv.length_squared() + reach * reach
	var g := clampf(want, lo, hi)
	if disc >= 0.0:
		g = clampf(g, maxf(lo, -cd - sqrt(disc)), maxf(lo, minf(hi, -cd + sqrt(disc))))
	else:
		g = clampf(-cd, lo, hi)
	var wrist := t + d * g - f * off
	var hand_basis := _frame_map(c.d0f, c.palm0, f, p) * (c.rest_hand as Basis)
	if weight < 0.999:
		var hb := _skel.get_bone_global_pose(c.hand)
		wrist = hb.origin.lerp(wrist, weight)
		hand_basis = hb.basis.orthonormalized().slerp(hand_basis.orthonormalized(), weight)
	# two bones: the elbow toward `elbow`, easing there on the circle it can swing on
	var to := wrist - sh
	var dist := clampf(to.length(), absf(a - b) + 1e-4, (a + b) * 0.9995)
	var dhat := to.normalized() if to.length() > 1e-6 else Vector3(0, -1, 0)
	var cos_a := clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
	var mid := sh + dhat * (cos_a * a)
	var ring := sqrt(maxf(0.0, 1.0 - cos_a * cos_a)) * a
	var clip_el := _skel.get_bone_global_pose(c.lo).origin
	var el := mid + _across(elbow, dhat) * ring
	if which == "r":           # level with the shoulder at most, as in Sean's drawings (#509): turned down by as little as that takes
		var up := (_ms * Vector3.UP).normalized()
		var most := ELBOW_LEVEL * off / HAND_OFF
		if (el - sh).dot(up) > most:
			var down := elbow - up * (elbow.dot(up) + 1.0)
			var least := 0.0
			var enough := 1.0
			for i in 12:
				var part := (least + enough) * 0.5
				if (mid + _across(elbow.lerp(down, part), dhat) * ring - sh).dot(up) > most:
					least = part
				else:
					enough = part
			el = mid + _across(elbow.lerp(down, enough), dhat) * ring
	# which way the elbow points off the line shoulder to wrist: kept as a way, not a place. An arm almost straight has its
	# elbow a hair off that line, and a place eased there ends up on any side of it: the whole arm spun round (#513)
	var aim := _across(el - mid, dhat)
	var hw := _skel.get_bone_global_pose(c.hand).origin - sh
	var clip_aim := _across(clip_el - sh - hw * ((clip_el - sh).dot(hw) / maxf(hw.length_squared(), 1e-9)), dhat)
	if _fresh:                 # (a still picture, no time passing: there at once; a paused game: it stays where it is)
		c["aim"] = clip_aim if dt > 0.0 else aim
	aim = _swing(_across(c.aim, dhat), aim, dhat, 1.0 - exp(-dt / ELBOW_EASE), dt)
	c["aim"] = aim
	var pp := _swing(clip_aim, aim, dhat, weight, INF)
	if not _fresh:
		pp = _swing(_across(c.pp, dhat), pp, dhat, 1.0, dt)
	c["pp"] = pp
	el = mid + pp * ring
	var wn := sh + dhat * dist
	var nrm := pp.cross(dhat).normalized()
	var ru := _frame_map(c.d0u, c.h0, (el - sh).normalized(), nrm) * (c.rest_up as Basis)
	var rf := _frame_map(c.d0f, c.h0, (wn - el).normalized(), nrm) * (c.rest_lo as Basis)
	if which == "l" and not _under:
		# the lower hand is turned right over on the shaft: the forearm takes its share of that (as a forearm does), so the
		# wrist isn't wrung (#453)
		var fd := (wn - el).normalized()
		var tw := _twist(hand_basis * (c.rest_hand as Basis).inverse(), rf * (c.rest_lo as Basis).inverse(), fd)
		if not _fresh:         # on from where it was, not round the other way as the count starts over (half of a full turn: the forearm flipped, #513)
			var on: float = float(c.tw) + wrapf(tw - float(c.tw), -PI, PI)
			if on > TWIST_FROM - TWIST_OVER and on < TWIST_FROM + TAU + TWIST_OVER:
				tw = on
			tw = move_toward(float(c.tw), tw, TWIST_MOST * dt)
		c["tw"] = tw
		rf = Basis(fd, WRIST_SHARE * weight * tw) * rf
	DekeHands.face_to(_skel, c.up, ru)
	DekeHands.face_to(_skel, c.lo, rf)
	DekeHands.face_to(_skel, c.hand, hand_basis)
