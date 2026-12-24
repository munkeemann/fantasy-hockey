class_name StickClear
extends RefCounted
## The stick goes round his body, not through it (#511, Sean: "some classes' sticks go inside their bodies"). The clips and
## the layers over them hold the top hand where a person's belly would leave room; a fat mage's, a penguin's or a plated
## knight's does not, in a wind-up and the puck shield most of all. After DekeHands and StickHands, before TwoHands: where
## the shaft would be inside him it is swung out, about its blade while that is on the ice (the puck stays where it is), the
## whole stick up in the air; the hands go with it, the arms after them.
##
## His shape is measured once a look, off his own model: how far the skin comes out from the line hips to neck, at each
## height along it and each way round (`_out`, his arms and legs left out). It turns with his hips at the bottom and with
## his shoulders at the top, so it bends and twists as he does.
## View only, from the pose alone: online and replays need nothing new; the mirrored shot is the same maths.

const HIGH := 14               # rows of the shape, from LOW_END to HIGH_END along the line hips (0) to neck (1)
const ROUND := 24              # ... and columns, round it from straight ahead
const LOW_END := -0.5
const HIGH_END := 1.0
const ROOM := 0.03             # m (a 1.8 m body): the middle of the shaft stays this far off the skin
const SIDE_FROM := 95.0        # degrees round from straight ahead: from here a stick may be nearer (a cape, his back) ...
const SIDE_FULL := 125.0       # ... and from here it is left alone
const POINTS := 15             # places on the shaft, from the top hand to just over the blade
const SHAFT := 0.78            # ... of its length
const ROUNDS := 4
const MOST := 0.34             # m (a 1.8 m body): the stick's top is swung out this far at most
const ICE_LOW := 0.12          # m: a blade lower than this is on the ice, the stick turns about it ...
const ICE_HIGH := 0.4          # ... and higher than this it is up in the air, the stick goes out as it is
const FOLD := 0.39               # of the arm: swinging it out brings the top hand no nearer its own shoulder than this; it goes out ahead instead
const FOLD_FULL := 0.06        # m swung out by which that holds in full
const FOLD_STEP := 5.0         # m/s (a 1.8 m body): ... as fast as this at most, or the elbow snaps over
const EASE := 12.0             # a second: how fast what it is swung out by follows

static var _shapes := {}       # look -> its _out

var push := 0.0                # m the stick's top was swung out this frame (the checks read it)
var _rig: DekeHands
var _out: PackedFloat32Array
var _neck := -1
var _thigh := [-1, -1]
var _fresh := true             # not drawn yet: straight to where it goes
var _ahead := 0.0              # m the guard over the folded arm has it out ahead (FOLD)
var _was := Vector3.ZERO       # the way out and how far, in the body's own frame, the frame before


static func make(look: String, rig: DekeHands, model: Node3D) -> StickClear:
	if rig == null or rig._arm.is_empty() or rig._leg.is_empty():
		return null
	var c := StickClear.new()
	c._rig = rig
	c._neck = rig._skel.get_bone_parent(rig._head)
	c._thigh = [rig._leg.r.up, rig._leg.l.up]
	if not _shapes.has(look):
		_shapes[look] = c._measure(model)
	c._out = _shapes[look]
	return c


## The body's frame, in the skeleton's space: [the hips, the line to the neck, his right at the hips, at the shoulders].
func _frame(rest: bool) -> Array:
	var sk := _rig._skel
	var at := func(b: int) -> Vector3: return (sk.get_bone_global_rest(b) if rest else sk.get_bone_global_pose(b)).origin
	var hips: Vector3 = (at.call(_thigh[0]) + at.call(_thigh[1])) * 0.5
	var line: Vector3 = (at.call(_rig._arm.r.up) + at.call(_rig._arm.l.up)) * 0.5 - hips
	return [hips, line, at.call(_thigh[0]) - at.call(_thigh[1]), at.call(_rig._arm.r.up) - at.call(_rig._arm.l.up)]


## Where `p` is in that frame: (how far along the line, round it from straight ahead, how far out).
func _where(fr: Array, p: Vector3) -> Vector3:
	var q: Vector3 = p - fr[0]
	var line: Vector3 = fr[1]
	var h := q.dot(line) / line.length_squared()
	var ax := line.normalized()
	var right := _right(fr, h)
	var off := q - ax * q.dot(ax)
	return Vector3(h, atan2(off.dot(right), off.dot(ax.cross(right))), off.length())


func _right(fr: Array, h: float) -> Vector3:
	var ax: Vector3 = (fr[1] as Vector3).normalized()
	var r: Vector3 = (fr[2] as Vector3).normalized().lerp((fr[3] as Vector3).normalized(), clampf(h, 0.0, 1.0))
	return (r - ax * r.dot(ax)).normalized()


## His shape, off the model at rest: metres out, a row for each height, a column for each way round.
func _measure(model: Node3D) -> PackedFloat32Array:
	var sk := _rig._skel
	var m := sk.global_transform.basis.y.length()
	var limb := {}
	for b in sk.get_bone_count():
		var p := sk.get_bone_parent(b)
		if b in [_rig._arm.r.up, _rig._arm.l.up, _rig._leg.r.up, _rig._leg.l.up, _rig._stick, _rig._head] or limb.has(p):
			limb[b] = true
	var fr := _frame(true)
	var out := PackedFloat32Array()
	out.resize(HIGH * ROUND)
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin == null or mi.mesh == null or not mi.visible:
			continue
		var to: Array[Transform3D] = []
		var is_limb: Array[bool] = []
		for i in mi.skin.get_bind_count():
			var nm := mi.skin.get_bind_name(i)
			var b := sk.find_bone(nm) if nm != &"" else mi.skin.get_bind_bone(i)
			to.append(sk.get_bone_global_rest(b) * mi.skin.get_bind_pose(i) if b >= 0 else Transform3D.IDENTITY)
			is_limb.append(b < 0 or limb.has(b))
		for su in mi.mesh.get_surface_count():
			var ar := mi.mesh.surface_get_arrays(su)
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var bo: PackedInt32Array = ar[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
			var per := bo.size() / maxi(1, vs.size())
			for i in vs.size():
				var lead := 0
				for j in range(1, per):
					if we[i * per + j] > we[i * per + lead]:
						lead = j
				var b := bo[i * per + lead]
				if is_limb[b]:
					continue
				var w := _where(fr, to[b] * vs[i])
				var row := roundi((w.x - LOW_END) / (HIGH_END - LOW_END) * (HIGH - 1))
				if row < 0 or row >= HIGH:
					continue
				var at := row * ROUND + posmod(roundi(w.y / TAU * ROUND), ROUND)
				out[at] = maxf(out[at], w.z * m)
	return out


## How far out his skin is there, m.
func _skin(h: float, way: float) -> float:
	var r := (h - LOW_END) / (HIGH_END - LOW_END) * (HIGH - 1)
	if r <= -1.0 or r >= HIGH:
		return 0.0
	var c := fposmod(way / TAU * ROUND, ROUND)
	var r0 := floori(r)
	var c0 := floori(c)
	var got := 0.0
	for i in 2:
		var row := r0 + i
		if row < 0 or row >= HIGH:
			continue
		var wr := (r - r0) if i == 1 else 1.0 - (r - r0)
		for j in 2:
			var wc := (c - c0) if j == 1 else 1.0 - (c - c0)
			got += _out[row * ROUND + (c0 + j) % ROUND] * wr * wc
	return got


## Every frame. `w`: how much of him holds the stick (TwoHands.held()); `less`: how much of it another layer holds out
## itself (CrossCheck), 0..1: what it is swung out by stays as it was under that.
func apply(w: float, dt: float, less := 0.0) -> void:
	push = 0.0
	if w <= 0.001 and _was.length() < 1e-3:
		_was = Vector3.ZERO
		return
	var sk := _rig._skel
	var X := sk.global_transform
	var m := X.basis.y.length()
	var L := _rig._len / m
	var bp := sk.get_bone_global_pose(_rig._stick)
	var t := bp.origin
	var d := bp.basis.y.normalized()
	var fr := _frame(false)
	var up := (X.basis.inverse() * Vector3.UP).normalized()
	var air := smoothstep(ICE_LOW, ICE_HIGH, (X * (t + d * L)).y)
	var out := Vector3.ZERO                    # what the stick's top is moved by; its blade by `air` of it
	var most := MOST * _rig._size / m
	for i in ROUNDS:
		var t1 := t + out
		var h1 := t + d * L + out * air
		var worst := 0.0
		var step := Vector3.ZERO
		for j in POINTS:
			var u := SHAFT * j / (POINTS - 1)
			var p := t1.lerp(h1, u)
			var at := _where(fr, p)
			var round_ := absf(rad_to_deg(at.y))
			if round_ >= SIDE_FULL or at.x > HIGH_END or at.x < LOW_END:
				continue
			var ends := smoothstep(LOW_END, LOW_END + 0.15, at.x) * (1.0 - smoothstep(HIGH_END - 0.15, HIGH_END, at.x))
			var skin := _skin(at.x, at.y)
			var deep := ((skin + ROOM * _rig._size) / m - at.z) * (1.0 - smoothstep(SIDE_FROM, SIDE_FULL, round_)) * ends
			if skin > 0.0 and deep > worst:
				worst = deep
				# straight out from the line there, and forward the more it is in the middle of him
				var side := _right(fr, at.x)
				var way := ((fr[1] as Vector3).normalized().cross(side) * maxf(cos(at.y), 0.35) + side * sin(at.y)).normalized()
				step = way * deep / maxf(lerpf(1.0, air, u), 0.35)
		if worst <= 1e-4 / m:
			break
		out += step
		out -= up * minf(out.dot(up), 0.0)     # never down into the ice
		out = out.limit_length(most)
	# followed, not jumped to, in his own frame
	var ax := (fr[1] as Vector3).normalized()
	var right := _right(fr, 0.5)
	var own := Basis(right, ax, ax.cross(right))
	var want := own.inverse() * out * m * w
	_was = want if _fresh else _was.lerp(want, 1.0 - exp(-maxf(dt, 0.0) * EASE * (1.0 - less)))     # (paused, it stays)
	_fresh = false
	out = own * _was / m
	push = out.length() * m
	if push < 1e-3:
		_ahead = 0.0
		return
	var arm: Dictionary = _rig._arm.r
	var hand := sk.get_bone_global_pose(arm.hand).origin + out - sk.get_bone_global_pose(arm.up).origin
	var least := (float(arm.a) + float(arm.b)) * FOLD * smoothstep(0.0, FOLD_FULL, push)
	var ahead := (fr[1] as Vector3).normalized().cross(_right(fr, 1.0))
	var more := 0.0
	if hand.length() < least:
		var f := hand.dot(ahead)
		more = sqrt(maxf(f * f + least * least - hand.length_squared(), 0.0)) - f
	_ahead = move_toward(_ahead, more * m, FOLD_STEP * _rig._size * dt)
	out += ahead * _ahead / m
	var t2 := t + out
	var heel := t + d * L + out * air
	var d2 := (heel - t2).normalized()
	t2 = heel - d2 * L
	var rot := DekeHands._turn_from(d, d2)
	var held := {}
	for g in ["r", "l"]:
		var hp := sk.get_bone_global_pose(_rig._arm[g].hand)
		held[g] = [hp.origin - t, hp.basis]
	DekeHands.place(sk, _rig._stick, Transform3D(rot * bp.basis, t2))
	for g in ["r", "l"]:
		_rig._limb_to(_rig._arm[g], t2 + rot * (held[g][0] as Vector3), rot * (held[g][1] as Basis))
