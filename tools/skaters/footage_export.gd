extends SceneTree
## Dev tool (headless): writes where a skater's joints are through our own moves, as the game draws them (its SkaterView),
## for tools/skaters/footage.py to compare with a real skater's (#450; docs/skaters/footage.md).
##   Godot_console --headless --path . --script res://tools/skaters/footage_export.gd -- <out.json> [--look=realm_monk]
##       [--moves=stride,crossover,hockey_stop] [--puck=1] [--samples=48]
## Out: {"look", "leg" (hip joint to ankle, m), "rate" (Skater's strides a second, slowest and at top speed), "moves":
## {name: {"cyclic", "seconds", "joints": {joint: [[x, y, z] ...]}}}}, metres in the skater's own frame: x to its left,
## y up, z ahead (the stick on its left).

const DT := 1.0 / 60.0
## name -> [cyclic, seconds (a loop's length at the speed below), fields, state]
const MOVES := {
	"stride": [true, 0.0, {"vel": Vector3(0, 0, 7), "push": 1.0}, Skater.State.SKATE],
	"glide": [true, 1.5, {"vel": Vector3(0, 0, 6), "push": 0.0}, Skater.State.SKATE],
	"crossover": [true, 0.8, {"vel": Vector3(0, 0, 7), "push": 0.4, "lean": -0.9, "crossover": true}, Skater.State.SKATE],
	"hockey_stop": [false, 0.6, {"vel": Vector3(0, 0, 5)}, Skater.State.STOP],
	"check": [false, 0.56, {"vel": Vector3(0, 0, 6)}, Skater.State.CHECK],
}
const BONES := {"l_shoulder": "LeftArm", "l_elbow": "LeftForeArm", "l_wrist": "LeftHand", "l_hip": "LeftUpLeg",
	"l_knee": "LeftLeg", "l_ankle": "LeftFoot", "l_toe": "LeftToeBase", "r_shoulder": "RightArm",
	"r_elbow": "RightForeArm", "r_wrist": "RightHand", "r_hip": "RightUpLeg", "r_knee": "RightLeg",
	"r_ankle": "RightFoot", "r_toe": "RightToeBase"}
const HEEL_BACK := 0.05        # m: our feet have no heel bone; it is put this far behind the ankle, level with the toe

var _done := false
var skel: Skeleton3D


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_run()
	quit(0)
	return false


func _flag(name: String, default: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.get_slice("=", 1)
	return default


func _bone(b: String) -> Transform3D:
	return skel.global_transform * skel.get_bone_global_pose(skel.find_bone(b))


## The heel, fixed to the foot bone: behind the ankle and down at the toe joint's height, measured once at rest.
func _heel_offset(side: String) -> Vector3:
	var foot := skel.global_transform * skel.get_bone_global_rest(skel.find_bone(side + "Foot"))
	var toe := skel.global_transform * skel.get_bone_global_rest(skel.find_bone(side + "ToeBase"))
	return foot.affine_inverse() * Vector3(foot.origin.x, toe.origin.y, foot.origin.z - HEEL_BACK)


func _sample(heels: Dictionary) -> Dictionary:
	var out := {}
	for j in BONES:
		out[j] = _bone(BONES[j]).origin
	out["l_heel"] = _bone("LeftFoot") * (heels["Left"] as Vector3)
	out["r_heel"] = _bone("RightFoot") * (heels["Right"] as Vector3)
	out["nose"] = _bone("headfront").origin if skel.find_bone("headfront") >= 0 else _bone("Head").origin
	return out


func _run() -> void:
	Settings.put("models", "original")     # (each look as it is asked for: <look> the original, <look>_lowpoly the low-poly one, #527)
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 and not args[0].begins_with("--") else "user://own_clips.json"
	var look := _flag("look", "realm_monk")
	var root := Node3D.new()
	get_root().add_child(root)
	var v := SkaterView.new()
	root.add_child(v)
	v.setup(look, 0, Color(0.2, 0.55, 1.0))
	if v.fallback:
		print("FOOTAGE no such look ", look)
		return
	skel = v._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	if skel.find_bone("LeftUpLeg") < 0:
		print("FOOTAGE ", look, " has another skeleton (no LeftUpLeg bone)")
		return
	var heels := {"Left": _heel_offset("Left"), "Right": _heel_offset("Right")}
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/skaters/%s.json" % look))
	var n := int(_flag("samples", "48"))
	var moves := {}
	for m in _flag("moves", "stride,crossover,hockey_stop").split(","):
		if not MOVES.has(m):
			print("FOOTAGE no such move ", m, "; there are ", ", ".join(MOVES.keys()))
			continue
		var row: Array = MOVES[m]
		var cyclic: bool = row[0]
		var secs: float = row[1]
		if m == "stride":
			secs = 2.0 / (Skater.STRIDE_RATE + Skater.STRIDE_RATE_TOP)
		var s := Skater.new()
		s.role = look.get_slice("_", 1)
		s.look = look
		s.stick_side = -1.0     # the model as built, not its mirror: LeftArm is its left arm
		s.pos = Vector3.ZERO
		s.facing = 0.0
		s.has_puck = _flag("puck", "0") == "1"
		s.set_state(Skater.State.SKATE)
		if cyclic:
			s.set_state(int(row[3]))
		for k in row[2]:
			s.set(k, row[2][k])
		var dt := secs / n
		var settle := int(ceil(2.0 / secs)) * n
		for i in settle:
			s.stride = fposmod(float(i) / n, 1.0) if m == "stride" else s.stride
			v.sync(s, dt)
		if not cyclic:
			s.set_state(int(row[3]))
		if m == "crossover":     # the view keeps its own clock for this one: start the loop where the clip starts
			v._t.cross = v._clip_len(v._cross_clip) - dt * clampf(s.vel.length() / 7.0, 0.6, 1.5)
		var joints := {}
		for i in n:
			if m == "stride":
				s.stride = float(i) / n
			elif not cyclic:
				s.state_t = i * dt
			v.sync(s, dt)
			var p := _sample(heels)
			for j in p:
				if not joints.has(j):
					joints[j] = []
				var q: Vector3 = p[j] - s.pos
				(joints[j] as Array).append([snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001)])
		moves[m] = {"cyclic": cyclic, "seconds": snappedf(secs, 0.0001), "joints": joints}
	var doc := {"look": look, "leg": info.get("L", 0.9), "height": info.get("height", 1.8),
			"rate": [Skater.STRIDE_RATE, Skater.STRIDE_RATE_TOP], "moves": moves}
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(doc))
	f.close()
	print("FOOTAGE wrote ", ", ".join(moves.keys()), " of ", look)
