class_name TwoHands
extends RefCounted
## Both hands on the stick (ticket 463, the owner: "He shouldn't take his hand off his stick unless poking"). The clips
## let the lower hand go for a whole move wherever a look's short arms did not reach the shaft once (build_skater.py
## solve_in_reach): standing, curving left, stopping, a deke to one side. Last of all, over every other layer, this lays a
## hand that has come off back on the shaft, for every look without the skating made for it (SkateLegs keeps those):
##  - it takes hold the way this look holds the stick in its own glide (the place, the palm, the elbow: `_ref`), slid up
##    the shaft to where the arm reaches;
##  - still short: the chest turns that shoulder toward the stick (CHEST_MAX), then the stick comes in, tilting about its
##    blade, which stays where it is: on the puck.
## A hand that is on the shaft is left alone, and a frame with both hands on it costs a look at two bones: the carry with
## the puck is as it was. How far a hand has come off says how much of this shows; all it keeps is how far each hand's
## grip has gone over (EASE), so nothing pops. FREE are the clips he may let go in.
## And an elbow never snaps round from one side of the arm to the other (a toe drag folds the top arm so tight that it did,
## half a metre in a frame): it swings there at SWING, the hand staying where it is.
## View only, from the pose alone: online and replays need nothing new; the mirrored shot is the same maths.

const FREE := ["poke", "celebrate", "celebrate_slide", "celebrate_knee", "swing", "bow", "cast", "smite", "roots", "throw",
		"wrap", "wrap_b", "bless", "flurry", "breath", "block", "fall", "getup", "spin", "spin_r"]
const OFF_FROM := 1.12         # of its distance from the shaft in the glide: a hand further off than this has come off ...
const OFF_FULL := 0.05         # m (a 1.8 m body): ... and this much further, it is brought all the way in to the shaft
const HANG_FROM := 0.08        # m from the shaft: from here on the hand hangs, it doesn't hold: its place along the shaft,
const HANG_FULL := 0.38        # ... its palm, its elbow and its wrist go over to the glide's, all of them by here (slowly:
                               # a hand coming back in a clip is as far off as this for a few frames only)
const EASE := 7.0              # ... and no faster than this a second: a clip can change in one frame (a turn into the other one)
const REACH := 0.985           # of the arm, straight
const APART := 0.15            # of the stick's length: the hands stay at least this far apart
const LOW := 0.5               # ... and the lower one goes no further down than this
const CHEST_MAX := 24.0        # degrees the chest turns at most
const ROUNDS := 3
const SWING := 5.0             # m/s (a 1.8 m body): the fastest an elbow swings round between the shoulder and the hand

static var _refs := {}         # look -> its grip in the glide

var _rig: DekeHands
var _hung := {}                # "r" / "l": how far its grip is the glide's now
var _bent := {}                # "r" / "l": where its elbow was from its shoulder, the frame before
var _ref := {}                 # "r" / "l": {at (along the shaft, share of it), off (from the shaft, in the stick's turn), hand, up, lo, tip}


static func make(look: String, rig: DekeHands, glide: Animation) -> TwoHands:
	if rig == null or glide == null:
		return null
	var t := TwoHands.new()
	t._rig = rig
	if not _refs.has(look):
		_refs[look] = t._measure(glide)
	t._ref = _refs[look]
	return t


## How much of him has to hold on: all, less what shows of a clip in FREE.
static func held(slots: Array, slot_w: float, act: float) -> float:
	return 1.0 - act * lerpf(1.0 if slots[0] in FREE else 0.0, 1.0 if slots[1] in FREE else 0.0, slot_w)


## The grip at the glide clip's start, read off the skeleton.
func _measure(glide: Animation) -> Dictionary:
	var sk := _rig._skel
	for i in glide.get_track_count():
		var b := sk.find_bone(String(glide.track_get_path(i).get_concatenated_subnames()))
		if b < 0:
			continue
		if glide.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(b, glide.rotation_track_interpolate(i, 0.0))
		elif glide.track_get_type(i) == Animation.TYPE_POSITION_3D:
			sk.set_bone_pose_position(b, glide.position_track_interpolate(i, 0.0))
	var bp := sk.get_bone_global_pose(_rig._stick)
	var turn := Basis(DekeHands._quat(bp.basis)).inverse()
	var d := bp.basis.y.normalized()
	var k := 1.0 / maxf(sk.global_transform.basis.y.length(), 1e-6)
	var out := {}
	for h in ["r", "l"]:
		var c: Dictionary = _rig._arm[h]
		var p := sk.get_bone_global_pose(c.hand)
		var along := (p.origin - bp.origin).dot(d)
		out[h] = {"at": along / (_rig._len * k), "off": turn * (p.origin - bp.origin - d * along),
				"hand": DekeHands._quat(turn * Basis(DekeHands._quat(p.basis))),
				"up": sk.get_bone_pose_rotation(c.up), "lo": sk.get_bone_pose_rotation(c.lo),
				"tip": sk.get_bone_pose_rotation(c.hand)}
	sk.reset_bone_poses()
	return out


## Every frame, last of the layers. `w`: held().
func apply(w: float, dt: float) -> void:
	if w <= 0.001:
		_hung = {}
		_bent = {}
		return
	_hold(w, dt)
	_elbows(w, dt)


## No elbow round its arm faster than SWING.
func _elbows(w: float, dt: float) -> void:
	var sk := _rig._skel
	var step := SWING * _rig._size * dt / (maxf(sk.global_transform.basis.y.length(), 1e-6) * w)
	for h in ["r", "l"]:
		var c: Dictionary = _rig._arm[h]
		var sh := sk.get_bone_global_pose(c.up).origin
		var el := sk.get_bone_global_pose(c.lo).origin - sh
		if _bent.has(h):
			var wr := sk.get_bone_global_pose(c.hand)
			var ax := (wr.origin - sh).normalized()
			var now := el - ax * el.dot(ax)
			var was: Vector3 = _bent[h]
			was -= ax * was.dot(ax)
			var ring := now.length()
			if ring > step and was.length() > 0.2 * ring:
				var ang := was.signed_angle_to(now, ax)
				if absf(ang) * ring > step:
					_rig._limb_to(c, wr.origin, wr.basis, was.rotated(ax, signf(ang) * step / ring))
					el = sk.get_bone_global_pose(c.lo).origin - sh
		_bent[h] = el


func _hold(w: float, dt: float) -> void:
	var sk := _rig._skel
	var bp := sk.get_bone_global_pose(_rig._stick)
	var t := bp.origin
	var d := bp.basis.y.normalized()
	var k := 1.0 / maxf(sk.global_transform.basis.y.length(), 1e-6)
	var on := {}
	var most := 0.0
	for h in ["r", "l"]:
		var p := sk.get_bone_global_pose(_rig._arm[h].hand).origin - t
		var along := p.dot(d)
		var off := (p - d * along).length() - (_ref[h].off as Vector3).length() * OFF_FROM
		on[h] = smoothstep(0.0, OFF_FULL * _rig._size * k, off) * w
		var to := smoothstep(HANG_FROM, HANG_FULL, (p - d * along).length() / (_rig._size * k)) * w
		_hung[h] = minf(move_toward(float(_hung[h]), to, dt * EASE), w) if _hung.has(h) else to
		most = maxf(most, maxf(on[h], _hung[h]))
	if most <= 0.001:
		return
	var L := _rig._len * k
	var heel := t + d * L
	var b0 := Basis(DekeHands._quat(bp.basis))
	var cp := sk.get_bone_global_pose(_rig._chest)
	# each hand against the stick: where it is, and where it takes hold
	var arm := {}
	for h in ["r", "l"]:
		var c: Dictionary = _rig._arm[h]
		var p := sk.get_bone_global_pose(c.hand)
		var along := (p.origin - t).dot(d)
		var u: float = _hung[h]
		var ref: Dictionary = _ref[h]
		var off := b0.inverse() * (p.origin - t - d * along)
		var far := lerpf(off.length(), (ref.off as Vector3).length(), on[h])
		arm[h] = {"at": lerpf(along, float(ref.at) * L, u),
				"off": off.normalized().lerp((ref.off as Vector3).normalized(), u).normalized() * far,
				"hand": DekeHands._quat(b0.inverse() * Basis(DekeHands._quat(p.basis))).slerp(ref.hand, u),
				"sh": sk.get_bone_global_pose(c.up).origin - cp.origin, "r": (float(c.a) + float(c.b)) * REACH}
	# the chest and the stick, till both arms reach
	var turn := Quaternion.IDENTITY
	var stick := Basis.IDENTITY
	for i in ROUNDS:
		var reached := true
		for h in ["l", "r"]:
			var a: Dictionary = arm[h]
			var sh := cp.origin + turn * (a.sh as Vector3)
			var side := stick * b0 * (a.off as Vector3)
			var u := maxf(on[h], _hung[h])
			if u > 0.0:
				# along the shaft to the nearest it reaches
				var from := t + side - sh
				var near := -from.dot(d)
				var span := sqrt(maxf(a.r * a.r - (from + d * near).length_squared(), 0.0))
				var to := clampf(float(a.at), near - span, near + span)
				to = clampf(to, float(arm.r.at) + APART * L, LOW * L) if h == "l" else clampf(to, 0.0, 0.2 * L)
				a.at = lerpf(float(a.at), to, u)
			var gap := t + d * float(a.at) + side - sh
			var short := gap.length() - float(a.r)
			if short <= 0.0:
				continue
			reached = false
			if h == "l" or i > 0:
				var lever := sh - cp.origin
				var ax := lever.cross(gap)
				if ax.length() > 1e-5:
					ax = ax.normalized()
					var way := ax.cross(lever)      # how that shoulder moves, a radian
					var toward := way.dot(gap.normalized())
					var next := (Quaternion(ax, clampf(short / maxf(toward, 0.3 * lever.length()), 0.0, 0.25)) * turn).normalized()
					var ang := next.get_angle()
					turn = next if ang <= deg_to_rad(CHEST_MAX) else Quaternion.IDENTITY.slerp(next, deg_to_rad(CHEST_MAX) / ang)
					sh = cp.origin + turn * (a.sh as Vector3)
					gap = t + d * float(a.at) + side - sh
					short = gap.length() - float(a.r)
			if short > 0.0:
				var d1 := (heel - (t - gap.normalized() * (short / maxf(1.0 - float(a.at) / L, 0.4)))).normalized()
				stick = DekeHands._turn_from(d, d1) * stick
				d = d1
				t = heel - d * L
		if reached:
			break
	# onto the bones
	if turn.get_angle() > 1e-5:
		var head := sk.get_bone_global_pose(_rig._head).basis
		DekeHands.face_to(sk, _rig._chest, Basis(turn) * cp.basis)
		DekeHands.face_to(sk, _rig._head, head)
	DekeHands.place(sk, _rig._stick, Transform3D(stick * bp.basis, t))
	for h in ["r", "l"]:
		var a: Dictionary = arm[h]
		var c: Dictionary = _rig._arm[h]
		var u: float = _hung[h]
		if u > 0.0:                # from the arm as it is in the glide: its elbow and its wrist are a hold's
			for b in [["up", c.up], ["lo", c.lo], ["tip", c.hand]]:
				sk.set_bone_pose_rotation(b[1], sk.get_bone_pose_rotation(b[1]).slerp(_ref[h][b[0]], u))
		_rig._limb_to(c, t + d * float(a.at) + stick * b0 * (a.off as Vector3), stick * b0 * Basis(a.hand as Quaternion))
