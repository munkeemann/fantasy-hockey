class_name CrossCheck
extends RefCounted
## The body check, drawn (#505, Sean: "When a character uses a basic hit, I want an animation to play where they push
## forward while holding the stick and do a cross check"). A layer on top of the "check" clip, for every look (one rig):
## the clip has the legs, low and driving; here the shoulders come square to the way he lunges, the stick comes up level
## across the chest with a hand either side of it, and as he meets his man (or, meeting nobody, at PUNCH_AT) both arms
## shove it out in front of him. The sim's lunge (Skater.State.CHECK) and when it lands (Skater.hit_any) are all it
## reads, so online and replays need nothing more.

const PUNCH_AT := 0.14         # s into a lunge that has met nobody yet, he shoves anyway
const PUNCH := 0.07            # s the arms take to go out
const RISE := 0.14             # s the stick takes to come up across the chest
const HOLD := 0.10             # s he keeps the arms out after the lunge
const HOME := 0.20             # s back to the way he carries it (CUT, when he has something else to do)
const CUT := 0.17
const NEAR := 0.46             # of the arm's length: how far ahead of the shoulders the stick is held ...
const FAR := 0.90              # ... and shoved out to
const DROP := [0.32, 0.13]     # of the arm: how far below the shoulders, held and shoved out
const WIDE := 0.62             # of the shoulders' width: each hand this far to the side of the middle
const TILT := 0.10             # the blade's end a little higher than the butt
const BEND := [-26.0, -14.0]   # degrees the back bends forward (the clip has him bent double: he comes up), held and shoved out
const ELBOW := Vector3(0.75, -0.65, -0.15)   # the way they bend: out, down, a little back
const HEAD_UP := 0.8           # of all that turning the head doesn't follow: he looks at the one he hits

var weight := 0.0              # how much of the pose is this layer's now
var out := 0.0                 # 0 the stick at the chest .. 1 the arms out
var _t := 0.0                  # Skater.state_t the frame before (a new lunge starts it over)
var _on := false
var _since := 9.0              # s since the lunge ended
var _h: HitReact               # its bones and how to put them somewhere


static func make(hit: HitReact) -> CrossCheck:
	if hit == null:
		return null
	var c := CrossCheck.new()
	c._h = hit
	return c


## Every frame, last of the layers over the clips. `view`: the SkaterView.
func apply(s: Skater, dt: float, view: Node3D) -> void:
	var on := s.state == Skater.State.CHECK
	if on:
		if not _on or s.state_t < _t:
			out = 0.0
		_t = s.state_t
		_since = 0.0
	else:
		_since += dt
	_on = on
	var rest := s.state == Skater.State.SKATE and not s.has_puck and not s.one_timer and s.wobble <= 0.0
	if on or (rest and _since < HOLD):
		weight = move_toward(weight, 1.0, dt / RISE)
	else:
		weight = move_toward(weight, 0.0, dt / (HOME if rest else CUT))
	if on and not s.hit_any and s.state_t < PUNCH_AT:
		out = 0.0
	elif weight > 0.0:
		out = move_toward(out, 1.0, dt / PUNCH)
	if weight > 0.0:
		_pose(view, pow(weight, 1.35), 1.0 - pow(1.0 - out, 2.0))


func _pose(view: Node3D, w: float, e: float) -> void:
	var ik := _h._ik
	var skel := _h._skel
	var size := ik._size
	var to_view := _h._skeleton_in(view)
	var inv := to_view.affine_inverse()
	# the stick and the hands on it as the clips have them
	var stick := to_view * skel.get_bone_global_pose(ik._stick)
	var dir0 := stick.basis.y.normalized()
	var hands := {}
	for h in ["r", "l"]:
		hands[h] = to_view * skel.get_bone_global_pose(ik._arm[h].hand)
	# the shoulders square to the lunge, the back into it, the eyes on his man
	var across := _h._at(view, ik._arm["l"].up) - _h._at(view, ik._arm["r"].up)
	var left := signf(across.x) if absf(across.x) > 0.01 else 1.0      # (+1: his left is the view's +x, -1 in the mirror)
	across.y = 0.0
	var yaw := clampf(across.signed_angle_to(Vector3(left, 0.0, 0.0), Vector3.UP), -1.2, 1.2) * w
	var bend := deg_to_rad(lerpf(BEND[0], BEND[1], e)) * w
	var n := maxf(_h._back.size(), 1.0)
	for b in _h._back:
		_h._turn(view, b, Basis(Vector3.RIGHT, bend / n) * Basis(Vector3.UP, yaw / n))
	_h._turn(view, ik._head, Basis(Vector3.UP, -yaw * HEAD_UP) * Basis(Vector3.RIGHT, -bend * HEAD_UP))
	# where the stick goes: level across him, out ahead of the shoulders' middle
	var sh := {"r": _h._at(view, ik._arm["r"].up), "l": _h._at(view, ik._arm["l"].up)}
	var arm: float = (sh.r as Vector3).distance_to(_h._at(view, ik._arm["r"].lo)) \
			+ _h._at(view, ik._arm["r"].lo).distance_to(_h._at(view, ik._arm["r"].hand))
	var mid: Vector3 = ((sh.r as Vector3) + (sh.l as Vector3)) * 0.5
	var half := maxf((sh.r as Vector3).distance_to(sh.l) * WIDE, 0.17 * size)
	var to := mid + (Vector3.BACK * lerpf(NEAR, FAR, e) + Vector3.DOWN * lerpf(DROP[0], DROP[1], e)) * arm
	var level := Vector3(left, TILT, 0.0).normalized()
	var dir := dir0.slerp(level, w).normalized()
	var rot := DekeHands._turn_from(dir0, dir)
	# each hand: how far down the shaft it holds, and how it sits off the shaft
	var along := {}
	for h in ["r", "l"]:
		along[h] = ((hands[h] as Transform3D).origin - stick.origin).dot(dir0)
	var hold: float = along.r
	var low: float = lerpf(along.l, minf(hold + 2.0 * half, ik._len * 0.8), w)
	var top := stick.origin.lerp(to - level * (hold + half), w)
	var grip := {}
	for h in ["r", "l"]:
		var hand: Transform3D = hands[h]
		var off := rot * (hand.origin - stick.origin - dir0 * float(along[h]))
		var at: Vector3 = top + dir * (hold if h == "r" else low)
		# the wrist comes round the shaft to the shoulder's side of it: knuckles to his man, not bent back on the arm
		var want: Vector3 = (sh[h] as Vector3) - at
		want -= dir * want.dot(dir)
		var turn := Basis.IDENTITY
		if off.length() > 0.005 and want.length() > 0.01:
			turn = Basis(dir, off.signed_angle_to(want, dir) * w)
		grip[h] = Transform3D(turn * rot * hand.basis, at + turn * off)
	for i in 4:      # (within both arms' reach: the stick comes with the hands)
		var short := Vector3.ZERO
		for h in ["r", "l"]:
			short += _h._short(view, h, (grip[h] as Transform3D).origin) * 0.6
		if short.length() < 0.003:
			break
		short *= w
		top += short
		for h in ["r", "l"]:
			grip[h] = Transform3D((grip[h] as Transform3D).basis, (grip[h] as Transform3D).origin + short)
	_h._place(ik._stick, inv * Transform3D(rot * stick.basis, top))
	for h in ["r", "l"]:
		var g := inv * (grip[h] as Transform3D)
		# the elbow out to his side and down, wherever the clip under it has it
		var c: Dictionary = ik._arm[h]
		var root := skel.get_bone_global_pose(c.up).origin
		var way := (skel.get_bone_global_pose(c.hand).origin - root).normalized()
		var bent := skel.get_bone_global_pose(c.lo).origin - root
		bent = (bent - way * bent.dot(way)).normalized()
		var side := left if h == "l" else -left
		var elbow := (inv.basis * Vector3(side * ELBOW.x, ELBOW.y, ELBOW.z)).normalized()
		ik._limb_to(c, g.origin, g.basis, bent.lerp(elbow, smoothstep(0.2, 0.9, w)))
