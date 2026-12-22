class_name Ragdoll
extends RefCounted
## The fall of a skater sent flying (#455, the owner: "make the 'goes flying' do ragdoll physics instead of a set spin"):
## a small ragdoll of our own, for HitReact. 18 points (hips, waist, shoulders, neck, head, face, elbows, wrists, knees,
## ankles, both ends of the stick) held together by the body's own lengths, thrown over the way the hit drove him, loose
## in the air, crumpling as he lands, lying where he fell. Drawing only: where he is, how high and how long are the sim's.
##
## The same fall for everyone: it runs in fixed steps of H on Skater.state_t from what every game has (down_dir, hit_force,
## hold_t, the skater's id) and a start pose read from the fall clip, never from the live pose, in the skater's own frame
## (x his model's left, z ahead, his spot the origin). So a replay, slow motion, a client and a late joiner step from 0 to
## state_t and have it, at any frame rate (drawn between two steps). Only the boards and the nets are in the rink's frame:
## a fall joined half way has them from where he must have come from (_came_from).
##
## It writes only turns, and a place for the bones that hang on nothing (the hips, the stick): never a size.

const H := 1.0 / 120.0         # s a step
const PASSES := 7              # over the bones' lengths, a step (the limits every other one)
const RIGID := 23              # of the lengths are the bones' and the stick's, the first ones
const LH := 0                  # the points: hips, waist, shoulders, neck, head, face ...
const RH := 1
const W := 2
const LS := 3
const RS := 4
const NK := 5
const HD := 6
const HF := 7
const LE := 8                  # ... elbows, wrists, knees, ankles, the stick's top and its heel
const RE := 9
const LW := 10
const RW := 11
const LK := 12
const RK := 13
const LA := 14
const RA := 15
const ST := 16
const SH := 17
const N := 18
const BODY := 16               # (the points before the stick's)
const BONES := ["LeftUpLeg", "RightUpLeg", "Spine01", "LeftArm", "RightArm", "neck", "head_end", "headfront", "LeftForeArm",
		"RightForeArm", "LeftHand", "RightHand", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "fb_stick"]
const RADIUS := [0.12, 0.12, 0.12, 0.09, 0.09, 0.09, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.07, 0.07, 0.08, 0.08, 0.03, 0.03]   # m, x his size
const LIGHT := [0.6, 0.6, 0.5, 0.7, 0.7, 0.8, 1.2, 1.2, 2.0, 2.0, 2.5, 2.5, 1.2, 1.2, 1.6, 1.6, 4.0, 4.0]   # 1 / weight
const GRAVITY := 14.0
const SPIN := [4.0, 12.0]      # rad/s he goes over, at a hit_force of 0 and of 1
const TWIST := 3.0             # rad/s at most round his own length, either way
const LOOSE := 2.0             # m/s his arms and legs are flung about
const FAST := 15.0             # m/s a point goes at most
const WAIST := 0.8             # radians his back bends at most ...
const NECK := 0.75             # ... and his neck
const PAST := 0.35             # radians past those he is ever drawn
const FLAT_IN := 0.42          # s after landing all of him is down (never left kneeling, on a side or doubled up)
const LEASH := [0.04, 0.3]     # of the way back to the sim's spot, a step: near it, and from LEASH_FAR
const LEASH_FAR := 0.5         # m
const OWN := 0.5               # of the way from the clips to the ragdoll: under it the clips' own twist comes in
const STILL := 0.12            # m/s: slower than this (every point, for STILL_FOR steps) he has come to rest
const STILL_FOR := 10
const TURNED := 0.05           # s into a fall till which it starts over if he turns out to be turned another way
const LIMBS := [["LeftArm", LS, LE, "LeftForeArm", LW, "LeftHand"], ["RightArm", RS, RE, "RightForeArm", RW, "RightHand"],
		["LeftUpLeg", LH, LK, "LeftLeg", LA, "LeftFoot"], ["RightUpLeg", RH, RK, "RightLeg", RA, "RightFoot"]]
const MID := [Vector3(1.0, 0.0, 0.6), Vector3(0.6, 0.0, 1.0), Vector3(-1.0, 0.0, 0.6), Vector3(-0.6, 0.0, 1.0),   # the way round a limb
		Vector3(0.3, 0.0, 1.0), Vector3(0.2, -1.0, 0.3), Vector3(-0.3, 0.0, 1.0), Vector3(-0.2, -1.0, 0.3), Vector3(-0.3, -0.3, 1.0)]   # goes, LIMBS' order, x his left

var front := false             # he lies on his front ...
var lies := Vector3.FORWARD    # ... his head this way (flat, his own frame)
var steps := 0                 # taken in this fall
var cost := 0                  # microseconds, all falls, and ...
var ran := 0                   # ... the steps they took (tools)

var _skel: Skeleton3D
var _size := 1.0
var _len := 1.3                # the stick's length, m
var _clip := []                # every bone in the skeleton's space at the start of the fall clip
var _up0 := Basis.IDENTITY     # the hips' turn at the start of the getup clip
var _b := PackedInt32Array()   # the points' bones
var _hips := -1
var _hand := -1                # the top hand's bone
var _key := []                 # the fall these points are (what it was started from) ...
var _way := 0                  # ... and which way it drove him, as he was turned (_way_of)
var _p := PackedVector3Array()     # where the points are, ...
var _q := PackedVector3Array()     # ... were a step ago (what moves them), ...
var _was := PackedVector3Array()   # ... and were drawn a step ago
var _side := 0.0               # the mirror (+-1) the start was read for
var _p0 := PackedVector3Array()    # the start pose's points
var _w0 := []                  # its bones, the skater's frame
var _pel0 := Basis.IDENTITY    # its hips', chest's and head's own frames, and the way each limb pointed
var _chest0 := Basis.IDENTITY
var _head0 := Basis.IDENTITY
var _way0 := {}
var _fore := 1.0
var _ci := PackedInt32Array()  # the lengths: from, to, at least, at most
var _cj := PackedInt32Array()
var _lo := PackedFloat32Array()
var _hi := PackedFloat32Array()
var _fold := 0                 # which of them are knee to shoulder (two), at least this far apart in the air, and lying
var _folded := [0.0, 0.0]
var _flat := 0.0
var _com0 := 1.0
var _air := 0.0
var _high := 0.0
var _hold := 1.0
var _axis := Vector3.RIGHT     # what he goes over about, and how fast (rad/s)
var _spin := 0.0
var _down := false             # he has landed
var _roof := 99.0
var _quiet := 0
var _rest := false
var _pos := Vector3.ZERO       # the sim's spot and clock at the last frame
var _pos_t := 0.0
var _near := false             # the boards or a net are in reach
var _to_rink := Transform3D.IDENTITY
var _nets := []


## The ragdoll of a model with `skel`, `clip` its fall and `up` its getup, or null without the bones it needs.
static func make(skel: Skeleton3D, clip: Animation, up: Animation, size: float, stick_len: float) -> Ragdoll:
	if skel == null or clip == null or up == null:
		return null
	var r := Ragdoll.new()
	r._skel = skel
	r._size = size
	r._len = stick_len
	for b in BONES:
		var i := skel.find_bone(b)
		if i < 0:
			return null
		r._b.append(i)
	for b in ["Hips", "Head", "Spine", "Spine02", "LeftShoulder", "RightShoulder"]:
		if skel.find_bone(b) < 0:
			return null
	r._hips = skel.find_bone("Hips")
	r._hand = skel.find_bone("RightHand")
	var local := r._start_of(clip)
	r._clip.resize(local.size())
	for b in local.size():       # (Godot keeps a bone after its parent)
		var over := skel.get_bone_parent(b)
		r._clip[b] = (r._clip[over] as Transform3D) * (local[b] as Transform3D) if over >= 0 else local[b]
	r._up0 = (r._start_of(up)[r._hips] as Transform3D).basis
	return r


## Every bone (under its parent) as a clip starts, worked out here: the live skeleton is whatever he was doing.
func _start_of(clip: Animation) -> Array:
	var local := []
	for b in _skel.get_bone_count():
		local.append(_skel.get_bone_rest(b))
	for t in clip.get_track_count():
		var b := _skel.find_bone(clip.track_get_path(t).get_concatenated_subnames())
		if b < 0:
			continue
		var x: Transform3D = local[b]
		match clip.track_get_type(t):
			Animation.TYPE_ROTATION_3D:
				x.basis = Basis(clip.rotation_track_interpolate(t, 0.0)).scaled_local(x.basis.get_scale())
			Animation.TYPE_POSITION_3D:
				x.origin = clip.position_track_interpolate(t, 0.0)
		local[b] = x
	return local


# ---------------------------------------------------------------- the start
func _span(i: int, j: int, k: float) -> float:
	return _skel.get_bone_global_rest(_b[i]).origin.distance_to(_skel.get_bone_global_rest(_b[j]).origin) * k


func _length(i: int, j: int, lo: float, hi: float) -> void:
	_ci.append(i)
	_cj.append(j)
	_lo.append(lo)
	_hi.append(hi)


## A limit, never one the start pose breaks already (that would throw him by itself).
func _limit(i: int, j: int, lo: float, hi: float) -> void:
	var d := _p0[i].distance_to(_p0[j])
	_length(i, j, minf(lo, d * 0.99), maxf(hi, d * 1.01))


## The start pose, its lengths and limits, for a skeleton that stands at `at` in the skater's frame.
func _stand(at: Transform3D) -> void:
	_side = signf(at.basis.determinant())
	_w0.clear()
	for x: Transform3D in _clip:
		_w0.append(at * x)
	_p0.resize(N)
	for i in SH:
		_p0[i] = (_w0[_b[i]] as Transform3D).origin
	_p0[SH] = _p0[ST] + (_w0[_b[ST]] as Transform3D).basis.y.normalized() * _len
	for l in [_ci, _cj, _lo, _hi]:
		l.clear()
	var k := _p0[LH].distance_to(_p0[LK]) / _span(LH, LK, 1.0)
	for e in [[LH, RH], [LH, W], [RH, W], [LS, RS], [LS, W], [RS, W], [NK, W], [NK, LS], [NK, RS], [HD, NK], [HF, HD], [HF, NK],
			[LS, LE], [RS, RE], [LE, LW], [RE, RW], [LH, LK], [RH, RK], [LK, LA], [RK, RA]]:
		var d := _span(e[0], e[1], k)
		_length(e[0], e[1], d, d)
	for e in [[ST, SH], [RW, ST], [RW, SH]]:      # the stick, in his top hand
		var d := _p0[e[0]].distance_to(_p0[e[1]])
		_length(e[0], e[1], d, d)
	for e in [[LH, LS, 0.72, 1.06], [RH, RS, 0.72, 1.06], [LH, RS, 0.8, 1.1], [RH, LS, 0.8, 1.1], [HD, W, 0.86, 1.02],
			[HD, LS, 0.72, 1.25], [HD, RS, 0.72, 1.25], [HF, LS, 0.72, 1.3], [HF, RS, 0.72, 1.3], [HF, W, 0.72, 1.1]]:
		var d := _span(e[0], e[1], k)
		_limit(e[0], e[1], d * float(e[2]), d * float(e[3]))
	for e in [[LS, LE, LW, 0.35], [RS, RE, RW, 0.35], [LH, LK, LA, 0.42], [RH, RK, RA, 0.42]]:
		var l := _span(e[0], e[1], k) + _span(e[1], e[2], k)
		_limit(e[0], e[2], l * float(e[3]), l * 0.985)
	var th := _span(LH, LK, k)
	_limit(LK, RK, 0.16 * _size, th * 1.45)
	_limit(LA, RA, 0.16 * _size, th * 2.4)
	_fold = _lo.size()            # (the next two: knee to shoulder, each side)
	_flat = 0.75 * (_span(LH, LS, k) + th)
	for e in [[LK, LS, 0.62], [RK, RS, 0.62], [LK, NK, 0.7], [RK, NK, 0.7], [LW, W, 0.5], [RW, W, 0.5], [LE, W, 0.5], [RE, W, 0.5],
			[SH, W, 0.9], [SH, HD, 0.7]]:
		_limit(e[0], e[1], th * float(e[2]), 99.0)
	_folded = [_lo[_fold], _lo[_fold + 1]]
	_pel0 = _frame(_p0[LH], _p0[RH], _p0[W])
	_chest0 = _frame(_p0[LS], _p0[RS], _p0[W])
	_head0 = _face(_p0)
	_fore = -1.0 if _pel0.z.z < 0.0 else 1.0
	_way0.clear()
	for e in [[LS, LE], [RS, RE], [LE, LW], [RE, RW], [LH, LK], [RH, RK], [LK, LA], [RK, RA], [ST, SH]]:
		_way0[e[0] * N + e[1]] = (_p0[e[1]] - _p0[e[0]]).normalized()


## The fall `s` is in, as every game has it: a client's numbers come rounded, so they are rounded here. The way of the hit is
## the rink's, not his: how he is turned as drawn can be off for a moment (_way_of).
static func _fall_of(s: Skater) -> Array:
	return [s.id, _deg(s.down_dir), roundi(s.hit_force * 100.0), roundi(s.hold_t * 100.0)]


## Which way the hit drives him, as he is turned. Drawn between two ticks he is still turning at the start, and a person's
## own skater online is drawn turned a little off, less and less (OwnSkater): it is taken anew until TURNED only.
static func _way_of(s: Skater) -> int:
	return _deg(HitReact.way(s))


## Degrees / 2, one number for straight back whichever side of it.
static func _deg(d: Vector3) -> int:
	return posmod(roundi(rad_to_deg(atan2(d.x, d.z)) / 2.0), 180)


func _begin(s: Skater, key: Array, at: Transform3D) -> void:
	_stand(at)
	_key = key
	_way = _way_of(s)
	var force := clampf(float(key[2]) * 0.01, 0.0, 1.0)
	_hold = float(key[3]) * 0.01
	_air = s.air_time()
	_high = lerpf(Match.FLY_HIGH[0], Match.FLY_HIGH[1], (force - Match.FLY_FROM) / (1.0 - Match.FLY_FROM)) if _air > 0.0 else 0.0
	_p = _p0.duplicate()
	_was = _p0.duplicate()
	_q = _p0.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(key[0]) * 7919 + int(key[2]) * 31 + int(key[1]) * 977
	var d := Vector3(sin(deg_to_rad(_way * 2.0)), 0.0, cos(deg_to_rad(_way * 2.0)))
	var com := _middle()
	_com0 = com.y
	_axis = Vector3.UP.cross(d)
	_spin = lerpf(SPIN[0], SPIN[1], force) * rng.randf_range(0.85, 1.15)
	var loose := 0.4 + force
	var turn := _axis * _spin + Vector3.UP * rng.randf_range(-TWIST, TWIST) * loose + d * rng.randf_range(-1.5, 1.5) * loose
	for i in N:
		var lag := 1.0
		if i in [LW, RW, LA, RA, ST, SH]:
			lag = 0.55
		elif i == HD or i == HF:
			lag = 0.3          # the head whips
		var v := turn.cross(_p[i] - com) * lag
		if i in [LE, RE, LW, LK, RK, LA, RA]:
			v += Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 1.0), rng.randf_range(-1.0, 1.0)) * LOOSE * loose
		_q[i] = _p[i] - v * H
	steps = 0
	_down = _air <= 0.0
	_quiet = 0
	_rest = false
	_pos_t = 0.0
	_pos = _came_from(s)


## Where he was hit, for a fall joined on the way: back along his slide (it loses 6 m/s a second: Skater.skate), inside the boards.
static func _came_from(s: Skater) -> Vector3:
	if s.state != Skater.State.DOWN or s.state_t < 0.03:
		return s.pos
	var v := Vector3(s.vel.x, 0.0, s.vel.z)
	var back := v * s.state_t + (v.normalized() if v.length() > 0.01 else Vector3(s.down_dir.x, 0.0, s.down_dir.z)) * 3.0 * s.state_t * s.state_t
	return Rink.keep_in(s.pos - back, Rink.SKATER_R)["pos"]


# ---------------------------------------------------------------- the steps
## On to the skater's clock: DOWN his own, getting up the end of the fall. `at`: his skeleton in his own frame.
func run(s: Skater, at: Transform3D) -> void:
	var t0 := Time.get_ticks_usec()
	var key := _fall_of(s)
	var t := s.hold_t if s.state == Skater.State.GETUP else minf(s.state_t, s.hold_t)
	if key != _key or signf(at.basis.determinant()) != _side or t < (steps - 2) * H \
			or (t < TURNED and _way_of(s) != _way):
		_begin(s, key, at)
	var to := ceili(t / H - 0.001)
	var from := steps
	var turned := Basis(Vector3.UP, s.facing)
	while steps < to:
		steps += 1
		if _rest:
			continue
		var where := _pos.lerp(s.pos, clampf((steps * H - _pos_t) / maxf(t - _pos_t, 0.0001), 0.0, 1.0))
		_to_rink = Transform3D(turned, where)
		_near = Rink.board_sd(where) > -2.6 * _size
		_nets.clear()
		for goal in [Rink.own_goal(0), Rink.own_goal(1)]:
			if absf(where.z - goal.z) < 4.0 and absf(where.x) < 4.5:
				_nets.append(Rink.net_box(goal))
		_step(steps * H)
		ran += 1
	_pos = s.pos
	_pos_t = t
	if to != from or t <= 0.0:
		var up := _frame(_p[LS], _p[RS], _p[W]).z * _fore
		front = up.y < 0.0
		lies = _p[NK] - (_p[LH] + _p[RH]) * 0.5
		lies.y = 0.0
		lies = lies.normalized() if lies.length() > 0.01 else Vector3.FORWARD
	cost += Time.get_ticks_usec() - t0


func _middle() -> Vector3:
	var c := Vector3.ZERO
	var m := 0.0
	for i in BODY:
		var w: float = 1.0 / LIGHT[i]
		c += _p[i] * w
		m += w
	return c / m


func _step(t: float) -> void:
	_was = _p.duplicate()
	var flying := t < _air
	var kick := 0.0
	if not flying and not _down:
		_down = true
		kick = -minf(4.0 * _high / _air, 7.0)      # he comes down as fast as the sim's arc does
	var settle := smoothstep(_hold - 0.38, _hold - 0.14, t)
	var keep := 0.999 if flying else lerpf(0.992, 0.9, settle)
	var fall := 0.0 if flying else GRAVITY * H * H
	for i in N:
		var v := (_p[i] - _q[i]) * keep
		v.y += kick * H - fall
		_q[i] = _p[i]
		_p[i] += v.limit_length(FAST * H)
	# held on the sim's path: in the air on its arc, on the ice by a leash
	var com := _middle()
	var by := Vector3(-com.x, 0.0, -com.z)
	if _near:       # (lying along the boards he is longer than the sim's round body)
		var off := Rink.board_sd(_to_rink.origin) + 0.75 * _size
		if off > 0.0:
			by += Rink.board_normal(_to_rink.origin).rotated(Vector3.UP, -_to_rink.basis.get_euler().y) * off
	if flying:
		var u := t / _air
		by.y = lerpf(_com0, 0.25 * _size, smoothstep(0.0, 1.0, u)) + _high * 4.0 * u * (1.0 - u) - com.y
		by *= 0.25
		_spun(com)
	else:
		by *= lerpf(LEASH[0], LEASH[1], clampf(by.length() / LEASH_FAR, 0.0, 1.0))
	for i in N:
		_p[i] += by
		_q[i] += by
	_roof = 99.0 if flying else lerpf(1.3, 0.2, smoothstep(0.0, minf(FLAT_IN, (_hold - _air) * 0.7), t - _air)) * _size
	# (and he sprawls: knees no nearer his shoulders than this, or he would lie doubled up)
	var fold := 0.0 if flying else smoothstep(0.0, FLAT_IN, t - _air)
	for n in 2:
		_lo[_fold + n] = lerpf(_folded[n], maxf(_folded[n], _flat), fold)
	for pass_ in PASSES:
		_lengths(_ci.size() if pass_ % 2 == 0 else RIGID)
		if pass_ % 2 == 0:
			_joints()
		_solid()
	_lengths(RIGID)
	_solid()
	# no point is ever thrown by a limit: only so far in a step, less and less as he comes to rest
	var most := lerpf(FAST, 0.6, settle) * H
	var fastest := 0.0
	var slide := lerpf(0.94, 0.8, settle)
	for i in N:
		var v := _p[i] - _was[i]
		var l := v.length()
		if l > most:
			_p[i] = _was[i] + v * (most / l)
			_q[i] = _p[i] - (_p[i] - _q[i]).limit_length(most)
		if i < BODY:
			fastest = maxf(fastest, minf(l, most))
		if _p[i].y <= RADIUS[i] * _size + 0.004:
			v = _p[i] - _q[i]
			_q[i] = _p[i] - Vector3(v.x * slide, v.y * (0.0 if v.y > 0.0 and settle > 0.0 else 0.35), v.z * slide)
	_quiet = _quiet + 1 if _down and fastest < STILL * H else 0
	_rest = _quiet >= STILL_FOR and t > _air + FLAT_IN


## In the air he keeps going over: what his joints took out of the spin is put back.
func _spun(com: Vector3) -> void:
	var l := 0.0
	var m := 0.0
	for i in BODY:
		var r := _p[i] - com
		var arm := _axis.cross(r)
		var w: float = 1.0 / LIGHT[i]
		l += arm.dot(_p[i] - _q[i]) * w
		m += arm.length_squared() * w
	var more := (_spin * H - l / maxf(m, 0.01)) * 0.1
	if more > 0.0:
		for i in BODY:
			_q[i] -= _axis.cross(_p[i] - com) * more


## The first `count` lengths (the bones', then the limits) put right once.
func _lengths(count: int) -> void:
	for n in count:
		var i := _ci[n]
		var j := _cj[n]
		var d := _p[j] - _p[i]
		var l := d.length()
		var e := 0.0
		if l < _lo[n]:
			e = l - _lo[n]
		elif l > _hi[n]:
			e = l - _hi[n]
		if e == 0.0 or l < 1e-5:
			continue
		var wi: float = LIGHT[i]
		var wj: float = LIGHT[j]
		d *= e / (l * (wi + wj))
		_p[i] += d * wi
		_p[j] -= d * wj


## The back and the neck bend so far and no further, any way (lengths alone let him fold inside out); a knee bends one way.
func _joints() -> void:
	var pel := _frame(_p[LH], _p[RH], _p[W])
	_cone(pel * _pel0.inverse(), _frame(_p[LS], _p[RS], _p[W]) * _chest0.inverse(), WAIST, _p[W], [LS, RS, NK, HD, HF], [LH, RH], 0.42, 0.55)
	_cone(_frame(_p[LS], _p[RS], _p[W]) * _chest0.inverse(), _face(_p) * _head0.inverse(), NECK, _p[NK], [HD, HF], [], 1.0, 0.0)
	var f := pel.z * _fore
	for g in [[LH, LK, LA], [RH, RK, RA]]:
		var h: int = g[0]
		var k: int = g[1]
		var a: int = g[2]
		var thigh := _p[k] - _p[h]
		var back := thigh.dot(f) + 0.45 * thigh.length()
		if back < 0.0:
			_move(k, -f * back * 0.5)
			_move(h, f * back * 0.2)
		var ahead := (_p[a] - _p[h]).normalized().cross(pel.x) * _fore
		if ahead.length() < 0.35:
			continue
		ahead = ahead.normalized()
		var off := (_p[k] - _p[h]).dot(ahead)
		if off < 0.02 * _size:
			var by := ahead * (0.02 * _size - off) * 0.4
			_move(k, by)
			_move(a, -by * 0.5)
			_move(h, -by * 0.3)


## A limit's push moves a point and most of where it was: it stops the turn, it never throws him.
func _move(i: int, by: Vector3) -> void:
	_p[i] += by
	_q[i] += by * 0.85


## Turns `b`'s points back about `about` (and `a`'s the other way) when they are turned more than `most` from each other.
func _cone(a: Basis, b: Basis, most: float, about: Vector3, bs: Array, as_: Array, kb: float, ka: float) -> void:
	var r := DekeHands._quat(b * a.inverse())
	if r.w < 0.0:
		r = -r
	var ang := r.get_angle()
	if ang <= most:
		return
	var e := minf(ang - most, 0.5)
	var ax := r.get_axis()
	var back := Basis(ax, -e * kb)
	for i: int in bs:
		_move(i, about + back * (_p[i] - about) - _p[i])
	var on := Basis(ax, e * ka)
	for i: int in as_:
		_move(i, about + on * (_p[i] - about) - _p[i])


## Out of the ice, under the falling roof, inside the boards, out of the nets.
func _solid() -> void:
	for i in N:
		var r: float = RADIUS[i] * _size
		var y := _p[i].y
		if y < r:
			_p[i].y = r
		elif y > _roof and i < BODY:
			_move(i, Vector3(0.0, (_roof - y) * 0.8, 0.0))
		if _near:
			var at := _to_rink * _p[i]
			var over := Rink.board_sd(at) + r
			if over > 0.0:
				_p[i] += (Rink.board_normal(at) * over) * _to_rink.basis
		for box: Array in _nets:
			var lo: Vector3 = box[0]
			var hi: Vector3 = box[1]
			var at := _to_rink * _p[i]
			if at.x <= lo.x - r or at.x >= hi.x + r or at.z <= lo.z - r or at.z >= hi.z + r:
				continue
			# out by the side the sim has him on (its body never goes in), however high: he is not to come down in the net
			var c := (lo + hi) * 0.5
			var from := _to_rink.origin - c
			var out := Vector3.ZERO
			if absf(from.x) - (hi.x - c.x) > absf(from.z) - (hi.z - c.z):
				out.x = (hi.x + r - at.x) if from.x > 0.0 else (lo.x - r - at.x)
			else:
				out.z = (hi.z + r - at.z) if from.z > 0.0 else (lo.z - r - at.z)
			_p[i] += out * _to_rink.basis


# ---------------------------------------------------------------- the pose
## x from b to a, y toward up.
static func _frame(a: Vector3, b: Vector3, up: Vector3) -> Basis:
	var x := (a - b).normalized()
	var y := up - (a + b) * 0.5
	y = (y - x * y.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


static func _face(p: PackedVector3Array) -> Basis:
	var y := (p[HD] - p[NK]).normalized()
	var z := p[HF] - p[HD]
	z = (z - y * z.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


## `base` and on, so that the limb from point `i` to `j` points `to`.
func _limb(base: Basis, to: Vector3, i: int, j: int) -> Basis:
	var was: Vector3 = base * (_way0[i * N + j] as Vector3)
	return DekeHands._turn_from(was.normalized(), to.normalized()) * base


## How far the getup clip has turned his hips since he lay there: the ragdoll goes round with them as it gives way. `at`: the
## skeleton in the skater's frame; `back`: from how he is turned now to how he was laid.
func risen(at: Transform3D, back: Basis) -> Basis:
	var now := at.basis * _skel.get_bone_global_pose(_hips).basis
	return Basis(DekeHands._quat(now * (back * at.basis * _up0).inverse()))


## Lays the skeleton on the ragdoll at `t` s into the fall, `k` of the way there from the pose it is in (its clips'). `at`: the
## skeleton in the skater's frame; `swung`: turned about his hips since he lay there (getting up: risen).
## Part of the way, the hips, chest and head are turned between the two, and each limb points between where the two have
## it, an arm half a turn off coming round by his side (_between). Under OWN of the way the clip's own twist of each
## bone comes in, so at 0 he is exactly as the clip has him.
func pose(t: float, k: float, at: Transform3D, swung := Basis.IDENTITY) -> void:
	var f := clampf(t / H - (steps - 1), 0.0, 1.0) if steps > 0 else 1.0
	var p := _p.duplicate()
	if f < 1.0:
		for i in N:
			p[i] = _was[i].lerp(p[i], f)
	var back := at.affine_inverse()
	var b := _body(p)
	b.chest = _within(b.chest, WAIST + PAST)       # (a hard landing can bend the points past their limits for a moment)
	b.head = _within(b.head, NECK + PAST)
	b.hip += swung * (b.pel as Basis) * _hip_off()
	b.pel = swung * (b.pel as Basis)
	var own := 0.0
	var clip := {}
	var grip: Vector3 = b.grip
	if k < 1.0:
		own = 1.0 - smoothstep(0.0, OWN, k)
		for i in _skel.get_bone_count():
			clip[i] = _skel.get_bone_global_pose(i)
		for i in N:
			var live := at * (clip[_b[mini(i, ST)]] as Transform3D)
			p[i] = live.origin + (live.basis.y.normalized() * _len if i == SH else Vector3.ZERO)
		var c := _body(p)
		c.hip = (at * (clip[_hips] as Transform3D)).origin
		b.hip = (c.hip as Vector3).lerp(b.hip, k)
		for part in ["pel", "chest", "head"]:
			b[part] = Basis(DekeHands._quat(c[part]).slerp(DekeHands._quat(b[part]), k))
		for l in MID.size():
			b.way[l] = _between(c.way[l], b.way[l], MID[l], k)
		grip = (c.grip as Vector3).lerp(grip, k)
	var pel: Basis = b.pel
	var chest: Basis = pel * (b.chest as Basis)
	var head: Basis = chest * (b.head as Basis)
	var qp := DekeHands._quat(pel)
	var qc := DekeHands._quat(chest)
	var turn := {"Hips": pel, "Spine02": Basis(qp.slerp(qc, 0.35)), "Spine01": Basis(qp.slerp(qc, 0.75)), "Spine": chest,
			"LeftShoulder": chest, "RightShoulder": chest, "neck": Basis(qc.slerp(DekeHands._quat(head), 0.4)), "Head": head}
	for n in LIMBS.size():
		var e: Array = LIMBS[n]
		var body := pel if n >= 2 else chest
		var up := _limb(body, body * (b.way[n * 2] as Vector3), e[1], e[2])
		var lo := _limb(up, body * (b.way[n * 2 + 1] as Vector3), e[2], e[4])
		turn[e[0]] = up
		turn[e[3]] = lo
		turn[e[5]] = lo
	turn["fb_stick"] = _limb(chest, chest * (b.way[8] as Vector3), ST, SH)
	# every bone's turn in the skeleton's space, then under its parent's (parents first)
	var set_ := {}
	for name: String in turn:
		var i := _skel.find_bone(name)
		var to := DekeHands._quat(back.basis * (turn[name] as Basis) * (_w0[i] as Transform3D).basis)
		if own > 0.0:
			to = to.slerp(DekeHands._quat((clip[i] as Transform3D).basis), own)
		set_[i] = to
		var over := _skel.get_bone_parent(i)
		_skel.set_bone_pose_rotation(i, ((set_[over] as Quaternion).inverse() * to).normalized() if over >= 0 else to)
	# a place only for the hips and the stick, which hang on nothing; the stick stays in the top hand
	_skel.set_bone_pose_position(_hips, back * (b.hip as Vector3))
	var held := back.basis * (turn["fb_stick"] as Basis) * grip
	if own > 0.0:       # (each from the stick as it was turned there: the hand keeps its place on the shaft)
		var stick: Transform3D = clip[_b[ST]]
		var now := Basis(set_[_b[ST]])
		var solved := DekeHands._quat(back.basis * (turn["fb_stick"] as Basis) * (_w0[_b[ST]] as Transform3D).basis)
		held = now * (Basis(solved.inverse()) * held).lerp(Basis(DekeHands._quat(stick.basis).inverse()) * (stick.origin - (clip[_hand] as Transform3D).origin), own)
	_skel.set_bone_pose_position(_b[ST], _skel.get_bone_global_pose(_hand).origin + held)


## The middle of his hips' points to the hips' bone, as he stood.
func _hip_off() -> Vector3:
	return (_w0[_hips] as Transform3D).origin - (_p0[LH] + _p0[RH]) * 0.5


## How a set of points has him: his hips turned (from the start pose), his chest from them, his head from it; the way each limb
## and the stick point (LIMBS' order, each its upper then its lower part; as if his chest, or his hips, were not turned), and the stick's top from the top hand, as if the stick were not turned either.
func _body(p: PackedVector3Array) -> Dictionary:
	var pel := _frame(p[LH], p[RH], p[W]) * _pel0.inverse()
	var chest := _frame(p[LS], p[RS], p[W]) * _chest0.inverse()
	var way := []
	for n in LIMBS.size():
		var e: Array = LIMBS[n]
		var body := pel if n >= 2 else chest
		way.append((p[e[2]] - p[e[1]]).normalized() * body)
		way.append((p[e[4]] - p[e[2]]).normalized() * body)
	way.append((p[SH] - p[ST]).normalized() * chest)
	return {"hip": (p[LH] + p[RH]) * 0.5, "pel": pel, "chest": pel.inverse() * chest, "head": chest.inverse() * _face(p) * _head0.inverse(),
			"way": way, "grip": (p[ST] - p[RW]) * _limb(chest, p[SH] - p[ST], ST, SH)}


static func _within(b: Basis, most: float) -> Basis:
	var q := DekeHands._quat(b)
	var ang := q.angle_to(Quaternion.IDENTITY)
	return Basis(Quaternion.IDENTITY.slerp(q, most / ang)) if ang > most else b


## `k` of the way from pointing `a` to pointing `b`, by `mid` the more they are opposite.
func _between(a: Vector3, b: Vector3, mid: Vector3, k: float) -> Vector3:
	mid.x *= _side
	var w := (1.0 - a.dot(b)) * 0.5
	var v := a * (1.0 - k) + b * k + mid.normalized() * (2.0 * w * k * (1.0 - k))
	return v.normalized() if v.length() > 0.001 else mid.normalized()


# ---------------------------------------------------------------- for the check
## The fall as it stands: the worst length off (m), the lowest point's underside (m), the neck and the waist (degrees), the middle's distance from the sim's spot (m).
func measure() -> Dictionary:
	var off := 0.0
	for n in RIGID:
		off = maxf(off, absf(_p[_ci[n]].distance_to(_p[_cj[n]]) - _lo[n]))
	var low := INF
	for i in N:
		low = minf(low, _p[i].y - RADIUS[i] * _size)
	var chest := _frame(_p[LS], _p[RS], _p[W]) * _chest0.inverse()
	var neck := DekeHands._quat(chest.inverse() * _face(_p) * _head0.inverse()).get_angle()
	var waist := DekeHands._quat(chest.inverse() * _frame(_p[LH], _p[RH], _p[W]) * _pel0.inverse()).get_angle()
	var com := _middle()
	return {"off": off, "low": low, "neck": rad_to_deg(minf(neck, TAU - neck)), "waist": rad_to_deg(minf(waist, TAU - waist)),
			"far": Vector2(com.x, com.z).length()}


## The points, in the skater's frame.
func points() -> PackedVector3Array:
	return _p
