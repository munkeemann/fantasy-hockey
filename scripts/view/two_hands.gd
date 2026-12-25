class_name TwoHands
extends RefCounted
## Both hands on the stick (ticket 463, the owner: "He shouldn't take his hand off his stick unless poking"). The clips
## let the lower hand go for a whole move wherever a look's short arms did not reach the shaft once (build_skater.py
## solve_in_reach): standing, curving left, stopping, a deke to one side. Last of all, over every other layer, this lays a
## hand that has come off back on the shaft, for every look without the skating made for it (SkateLegs keeps those):
##  - it takes hold the way this look holds the stick in its own glide (the place, the palm, the elbow: `_ref`), slid up
##    the shaft to where the arm reaches;
##  - still short: the chest turns that shoulder toward the stick (CHEST_MAX), then the stick comes in, tilting about its
##    blade, which stays where it is: on the puck;
##  - the stick's top (a staff's crystal too) comes no nearer his face than the clip has it: the hands go closer together,
##    the chest turns more, the top is tilted away, and only then a hand holds looser.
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
const STRETCH := 0.9995        # ... which a hand hardly off the shaft may still be (_limb_to's most): bent to REACH at once, the chest and
                               # the elbow jumped there and back every other frame, a stretched arm at its limit (#513)
const APART := 0.27            # of the stick's length: the hands stay at least this far apart (a third is the hold: skate_poses.HIP_GAP)
const LOW := 0.5               # ... and the lower one goes no further down than this
const NARROW := 0.05           # ... nearer by this much, the lower one is brought all the way down to there
const APART_LEAST := 0.3       # m (a 1.8 m body): ... or this, when the stick would come to his face
const CHEST_MAX := 24.0        # degrees the chest turns at most
const CHEST_TIGHT := 36.0      # ... and when the stick would come to his face
const HEAD_CLEAR := 0.3        # m (a 1.8 m body): the stick comes no nearer his face than this, or than the clip has it
const HEAD_EASE := 0.05        # m too near: from here on all of that
const ROUNDS_TIGHT := 3
const ROUNDS := 3
const SWING := 4.0             # m/s (a 1.8 m body): the fastest an elbow swings round between the shoulder and the hand
const CALM_EASE := 0.05        # s: skating, an elbow's way and the roll of an arm's halves follow over this long ...
const CALM_SPIN := 5.0         # rad/s: ... and no faster than this
const SLIDE := 2.4             # m/s (a 1.8 m body): the fastest a hand slides along the shaft, where its arm reaches (#513: it skipped 15 cm in a frame)
const SLIDE_LOOSE := 0.03       # m (a 1.8 m body): ... holding this much looser at most while it does, its arm at full stretch
const SWING_LEAST := 0.1      # ... of it, however far the hand itself has taken it that frame
const SWING_NEAR := 0.17       # m (a 1.8 m body)

static var _refs := {}         # look -> its grip in the glide

var _rig: DekeHands
var _hung := {}                # "r" / "l": how far its grip is the glide's now
var _bent := {}                # "r" / "l": where its elbow was from its shoulder, the frame before
var _arms := {}                # "r" / "l": which way its elbow pointed and how its two halves lay, the frame before (_calm)
var _skated := false           # nothing but skating showed, the frame before
var _grip := {}                # "r" / "l": how far along the shaft it held, the frame before, m
var _ref := {}                 # "r" / "l": {at (along the shaft, share of it), off (from the shaft, in the stick's turn), hand, up, lo, tip}


static func make(look: String, rig: DekeHands, glide: Animation, model: Node3D) -> TwoHands:
	if rig == null or glide == null:
		return null
	var t := TwoHands.new()
	t._rig = rig
	if not _refs.has(look):
		_refs[look] = t._measure(glide)
		_refs[look]["top"] = t._top_end(model)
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


## Every frame, last of the layers. `w`: held(). `skating`: nothing but skating shows (no action, no deke or dangle).
func apply(w: float, dt: float, skating := false) -> void:
	if w <= 0.001:
		_hung = {}
		_bent = {}
		_grip = {}
		_arms = {}
		return
	_hold(w, dt)
	if skating:                 # (an action's own slide along the stick is its clip's)
		_grips(w, dt)
		_calm(dt)
	else:
		_grip = {}
		_elbows(w, dt, _skated)
	_skated = skating
	# how the arms lie now, for the frame after: skating or not, the one goes on from the other
	var sk := _rig._skel
	for h in ["r", "l"]:
		var c: Dictionary = _rig._arm[h]
		var sh := sk.get_bone_global_pose(c.up).origin
		var el := sk.get_bone_global_pose(c.lo).origin
		var hand := sk.get_bone_global_pose(c.hand).origin
		var way := _square(el - sh, (hand - sh).normalized())
		if way == Vector3.ZERO and _arms.has(h):
			way = _arms[h].way
		_bent[h] = el - sh     # all of it: a hand passing his shoulder turns the arm's line right round, and what was along it counts
		_arms[h] = {"way": way, "up": DekeHands._quat(sk.get_bone_global_pose(c.up).basis), "lo": DekeHands._quat(sk.get_bone_global_pose(c.lo).basis),
				"up along": (el - sh).normalized(), "lo along": (hand - el).normalized()}


## No hand along the shaft faster than SLIDE: it slides there, it doesn't skip. Only as far as its arm reaches,
## give or take SLIDE_LOOSE: a hand stays on.
func _grips(w: float, dt: float) -> void:
	var sk := _rig._skel
	var m := sk.global_transform.basis.y.length()
	var bp := sk.get_bone_global_pose(_rig._stick)
	var d := bp.basis.y.normalized()
	for h in ["r", "l"]:
		var c: Dictionary = _rig._arm[h]
		var hp := sk.get_bone_global_pose(c.hand)
		var at := (hp.origin - bp.origin).dot(d)
		if _grip.has(h):
			var to := move_toward(float(_grip[h]) / m, at, SLIDE * _rig._size * dt / (m * w))
			if absf(to - at) * m > 1e-3:
				var from := hp.origin - d * at - sk.get_bone_global_pose(c.up).origin      # (the shoulder to its place at the top end)
				var near := -from.dot(d)
				var r := (float(c.a) + float(c.b)) * REACH + SLIDE_LOOSE * _rig._size / m
				var span := sqrt(maxf(r * r - (from + d * near).length_squared(), 0.0))
				to = clampf(to, minf(near - span, at), maxf(near + span, at))
				_rig._limb_to(c, hp.origin + d * (to - at), hp.basis)
				at = to
		_grip[h] = at * m


## Skating, the arms are calm (#513, Sean: "the lower arms of some characters is spinning around a bit or twitching"): the hands
## hold the stick where they hold it; which way an elbow points, and how each half of the arm is rolled about its own length, follow
## smoothly (CALM_EASE) and no faster than CALM_SPIN.
func _calm(dt: float) -> void:
	var sk := _rig._skel
	var share := 1.0 - exp(-dt / CALM_EASE)
	var most := CALM_SPIN * dt
	for h in ["r", "l"]:
		var c: Dictionary = _rig._arm[h]
		var sh := sk.get_bone_global_pose(c.up).origin
		var hand := sk.get_bone_global_pose(c.hand)
		var ax := (hand.origin - sh).normalized()
		var way := _square(sk.get_bone_global_pose(c.lo).origin - sh, ax)
		var was: Dictionary = _arms.get(h, {})
		if not was.is_empty() and way != Vector3.ZERO:
			# the whole arm round the line from the shoulder to the hand
			var from := _square(was.way, ax)
			if from != Vector3.ZERO:
				var to := from.rotated(ax, clampf(from.signed_angle_to(way, ax) * share, -most, most))
				var turn := Basis(ax, way.signed_angle_to(to, ax))
				var lo := turn * sk.get_bone_global_pose(c.lo).basis
				DekeHands.face_to(sk, c.up, turn * sk.get_bone_global_pose(c.up).basis)
				DekeHands.face_to(sk, c.lo, lo)
				way = to
			# each half about its own length: from how it was, carried along as the arm moved
			for b: String in ["up", "lo"]:
				var bone: int = c[b]
				var end := sk.get_bone_global_pose(c.lo if b == "up" else c.hand).origin
				var along := (end - sk.get_bone_global_pose(bone).origin).normalized()
				var now := sk.get_bone_global_pose(bone).basis
				var q := DekeHands._quat(DekeHands._turn_from(was[b + " along"], along) * Basis(was[b] as Quaternion)).inverse()
				q = (DekeHands._quat(now) * q).normalized()
				var roll := wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(along), q.w), -PI, PI)
				var keep := sk.get_bone_global_pose(c.lo).basis
				DekeHands.face_to(sk, bone, Basis(along, clampf(roll * share, -most, most) - roll) * now)
				if b == "up":
					DekeHands.face_to(sk, c.lo, keep)
			DekeHands.face_to(sk, c.hand, hand.basis)


## The way `v` points square to `ax`, or zero.
static func _square(v: Vector3, ax: Vector3) -> Vector3:
	var p := v - ax * v.dot(ax)
	return p.normalized() if p.length() > 1e-6 else Vector3.ZERO


## No elbow round its arm faster than SWING. `first`: an action's first frame: an elbow this near its clip's (SWING_NEAR) starts there,
## or a bend the skating had the other way swung round all through the action.
func _elbows(w: float, dt: float, first: bool) -> void:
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
			if first and (el - (_bent[h] as Vector3)).length() < SWING_NEAR * step * w / (SWING * dt + 1e-9):
				continue
			if ring > step * SWING_LEAST and was.length() > 0.05 * ring:
				var ang := was.signed_angle_to(now, ax)
				# what the hand's own way has moved it already comes off the step
				var least := (ax * el.dot(ax) + was.normalized() * ring - (_bent[h] as Vector3)).length()
				var left := maxf(step - least, step * SWING_LEAST)
				if absf(ang) * ring > left:
					_rig._limb_to(c, wr.origin, wr.basis, was.rotated(ax, signf(ang) * left / ring))


## The chest and the stick, till both arms reach: [the chest's turn, the stick's, the way the shaft goes]; how far along it each hand
## holds goes into `arm`. `tight` 0..1: how much it has to mind his face (`clear`: how far the stick stays from it).
func _solve(arm: Dictionary, on: Dictionary, chest: Vector3, b0: Basis, heel: Vector3, d: Vector3, k: float, up: Vector3,
		head_at: Vector3, clear: float, tight: float) -> Array:
	var L := _rig._len * k
	var apart := lerpf(APART * L, minf(APART_LEAST * _rig._size * k, APART * L), tight)
	var most := deg_to_rad(lerpf(CHEST_MAX, CHEST_TIGHT, tight))
	var turn := Quaternion.IDENTITY
	var stick := Basis.IDENTITY
	var t := heel - d * L
	for i in ROUNDS if tight <= 0.0 else ROUNDS_TIGHT:
		var reached := true
		for h in ["l", "r"]:
			var a: Dictionary = arm[h]
			var sh := chest + turn * (a.sh as Vector3)
			var side := stick * b0 * (a.off as Vector3)
			_slide(arm, h, maxf(on[h], _hung[h]), t + side - sh, d, L, apart)
			var gap := t + d * float(a.at) + side - sh
			var short := gap.length() - float(a.r)
			if short <= 0.0:
				continue
			reached = false
			if h == "l" or i > 0:
				var lever := sh - chest
				var ax := lever.cross(gap)
				if ax.length() > 1e-5:
					ax = ax.normalized()
					ax = (ax + up * (ax.dot(up) * 2.0 * tight)).normalized()      # (about his own length: over, his face goes to the stick)
					var way := ax.cross(lever)      # how that shoulder moves, a radian
					var toward := way.dot(gap.normalized())
					var next := (Quaternion(ax, clampf(short / maxf(toward, 0.3 * lever.length()), 0.0, 0.25)) * turn).normalized()
					var ang := next.get_angle()
					turn = next if ang <= most else Quaternion.IDENTITY.slerp(next, most / ang)
					sh = chest + turn * (a.sh as Vector3)
					gap = t + d * float(a.at) + side - sh
					short = gap.length() - float(a.r)
			if short > 0.0:
				var d1 := (heel - (t - gap.normalized() * (short / maxf(1.0 - float(a.at) / L, 0.4)))).normalized()
				stick = DekeHands._turn_from(d, d1) * stick
				d = d1
				t = heel - d * L
		if tight > 0.0:
			# the stick's top away from his face, about the blade; the hands along it to where they reach then
			var face := chest + turn * head_at
			var off := _clear(face, heel, d, k)
			if off.length() < clear and off.length() > 1e-5:
				var d2 := (heel - (face + off.normalized() * clear)).normalized()
				stick = DekeHands._turn_from(d, d2) * stick
				d = d2
				t = heel - d * L
				reached = false
				for h in ["r", "l"]:
					_slide(arm, h, maxf(on[h], _hung[h]), t + stick * b0 * (arm[h].off as Vector3) - chest - turn * (arm[h].sh as Vector3), d, L, apart)
		if reached:
			break
	return [turn, stick, d]


## A hand along the shaft to the nearest its arm reaches (`from`: from its shoulder to its place at the shaft's top end).
func _slide(arm: Dictionary, h: String, u: float, from: Vector3, d: Vector3, L: float, apart: float) -> void:
	if u <= 0.0:
		return
	var a: Dictionary = arm[h]
	var near := -from.dot(d)
	var span := sqrt(maxf(a.r * a.r - (from + d * near).length_squared(), 0.0))
	var to := clampf(float(a.at), near - span, near + span)
	to = clampf(to, float(arm.r.at) + apart, LOW * L) if h == "l" else clampf(to, 0.0, 0.2 * L)
	a.at = lerpf(float(a.at), to, u)


## From his face to the nearest of the stick (its modelled top end too), a stick with its heel at `heel`, going along `d`.
func _clear(face: Vector3, heel: Vector3, d: Vector3, k: float) -> Vector3:
	return heel - d * clampf((heel - face).dot(d), 0.0, (_rig._len + float(_ref.top)) * k) - face


## How far the stick's own mesh goes past the shaft's top end, m (the Greenskins Bulwark's crystal 0.58).
func _top_end(model: Node3D) -> float:
	var sk := _rig._skel
	var low := 0.0
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.skin == null or m.mesh == null:
			continue
		var bind := -1
		for i in m.skin.get_bind_count():
			if m.skin.get_bind_name(i) == "fb_stick" or m.skin.get_bind_bone(i) == _rig._stick:
				bind = i
		if bind < 0:
			continue
		var to := m.skin.get_bind_pose(bind)
		for su in m.mesh.get_surface_count():
			var ar := m.mesh.surface_get_arrays(su)
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var bo: PackedInt32Array = ar[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
			var per := bo.size() / maxi(1, vs.size())
			for i in vs.size():      # (the stick is all its own bone's, the first a corner names)
				if bo[i * per] == bind and we[i * per] > 0.5:
					low = minf(low, (to * vs[i]).y)
	return -low * sk.global_transform.basis.y.length()


func _hold(w: float, dt: float) -> void:
	var sk := _rig._skel
	var bp := sk.get_bone_global_pose(_rig._stick)
	var t := bp.origin
	var d := bp.basis.y.normalized()
	var k := 1.0 / maxf(sk.global_transform.basis.y.length(), 1e-6)
	var on := {}
	var at := {}
	var most := 0.0
	for h in ["r", "l"]:
		var p := sk.get_bone_global_pose(_rig._arm[h].hand).origin - t
		var along := p.dot(d)
		var off := (p - d * along).length() - (_ref[h].off as Vector3).length() * OFF_FROM
		on[h] = smoothstep(0.0, OFF_FULL * _rig._size * k, off) * w
		var to := smoothstep(HANG_FROM, HANG_FULL, (p - d * along).length() / (_rig._size * k)) * w
		_hung[h] = minf(move_toward(float(_hung[h]), to, dt * EASE), w) if _hung.has(h) else to
		most = maxf(most, maxf(on[h], _hung[h]))
		at[h] = along / (_rig._len * k)
	# both on it but slid together (the lower arm short of its place): that is no hold either
	on.l = maxf(on.l, smoothstep(0.0, NARROW, APART - (float(at.l) - float(at.r))) * w)
	most = maxf(most, on.l)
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
				"sh": sk.get_bone_global_pose(c.up).origin - cp.origin, "r": (float(c.a) + float(c.b)) * lerpf(STRETCH, REACH, minf(most, 1.0))}
	# the stick's top no nearer his face than the clip has it (or than HEAD_CLEAR)
	var hp := sk.get_bone_global_pose(_rig._head).origin
	if _rig._face >= 0:
		hp = (hp + sk.get_bone_global_pose(_rig._face).origin) * 0.5
	var head_at := hp - cp.origin
	var up := (sk.global_transform.basis.inverse() * Vector3.UP).normalized()
	var clear := minf(_clear(hp, heel, d, k).length(), HEAD_CLEAR * _rig._size * k)
	var a0 := {"r": float(arm.r.at), "l": float(arm.l.at)}
	var got := _solve(arm, on, cp.origin, b0, heel, d, k, up, head_at, clear, 0.0)
	var close := clear - _clear(cp.origin + (got[0] as Quaternion) * head_at, heel, got[2], k).length()
	if close > 1e-4 * k:
		# too near: again, the hands closer together, more of the turn in the chest, the stick's top kept away
		arm.r.at = a0.r
		arm.l.at = a0.l
		got = _solve(arm, on, cp.origin, b0, heel, d, k, up, head_at, clear, smoothstep(0.0, HEAD_EASE, close / (_rig._size * k)))
	var turn: Quaternion = got[0]
	var stick: Basis = got[1]
	d = got[2]
	t = heel - d * L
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
