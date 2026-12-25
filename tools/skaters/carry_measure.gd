extends SceneTree
## Dev tool (headless): measures how a look carries its stick, through the game's own SkaterView (ticket 245).
##   Godot_console --headless --path . --script res://tools/skaters/carry_measure.gd -- --look=realm_monk [--role=monk]
## Prints MEAS lines: the body (arm, stick, lie), then standing, gliding and striding with the puck: where each hand
## holds the shaft (share of its length from the butt, and how far the hand is off it), the hands' height against the
## hips and shoulders, how much the chest, head, hands and blade move over a cycle, and the worst moments through a
## run of blends (standing, gliding, striding, a wind-up, a shot, a deke): hands off the shaft, the blade off the puck.

const DT := 1.0 / 60.0

var _done := false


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


var skel: Skeleton3D
var v: SkaterView
var s: Skater
var stick_len := 1.0


func _w(bone: String) -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(skel.find_bone(bone)).origin


## One sample of the drawn pose: everything in the skater's own frame (x toward the stick side, y up, z ahead).
func _sample() -> Dictionary:
	var gt := skel.global_transform
	var bp := skel.get_bone_global_pose(skel.find_bone("fb_stick"))
	var top := gt * bp.origin
	var heel := gt * (bp * Vector3(0.0, stick_len / gt.basis.y.length(), 0.0))
	var d := (heel - top).normalized()
	var out := {"top": top, "heel": heel, "lie": rad_to_deg(asin(-d.y)), "len": (heel - top).length()}
	for h in [["r", "RightHand"], ["l", "LeftHand"]]:
		var p := _w(h[1])
		var along := (p - top).dot(d)
		out[h[0] + "_at"] = along / out.len
		out[h[0] + "_off"] = (p - (top + d * along)).length()
		out[h[0]] = p
	out.hips = _w("Hips")
	out.sh = (_w("LeftArm") + _w("RightArm")) * 0.5
	out.head = _w("Head")
	var cb := (gt * skel.get_bone_global_pose(skel.find_bone("Spine"))).basis.orthonormalized()
	out.chest_yaw = rad_to_deg(atan2(cb.z.x, cb.z.z))
	out.chest_roll = rad_to_deg(asin(clampf(cb.x.y, -1.0, 1.0)))
	var bl: Vector3 = s.blade()
	if v.get("puck_shift") != null:
		bl += v.get("puck_shift") as Vector3
	out.blade_err = Vector2(heel.x - bl.x, heel.z - bl.z).length()
	out.heel_y = heel.y
	return out


func _loc(p: Vector3) -> Vector3:      # the skater's own frame: x toward the stick side, z ahead
	var q := (p - s.pos).rotated(Vector3.UP, -s.facing)
	return Vector3(q.x * float(v.get("_mirror")), q.y, q.z)


func _rng(list: Array) -> float:
	return float(list.max()) - float(list.min())


func _run() -> void:
	Settings.put("models", "original")     # (each look as it is asked for: <look> the original, <look>_lowpoly the low-poly one, #527)
	var look := _flag("look", "realm_monk")
	var role := _flag("role", look.get_slice("_", 1))
	var root := Node3D.new()
	get_root().add_child(root)
	v = SkaterView.new()
	root.add_child(v)
	v.setup(look, 0, Color(0.2, 0.55, 1.0))
	if v.fallback:
		print("MEAS no such look ", look)
		return
	skel = v._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var f := FileAccess.open("res://assets/skaters/%s.json" % look, FileAccess.READ)
	var info: Dictionary = JSON.parse_string(f.get_as_text())
	stick_len = info.get("stick_len", 1.0)
	s = Skater.new()
	s.role = role
	s.look = look
	s.pos = Vector3.ZERO
	s.facing = 0.0
	s.has_puck = true
	var sc := skel.global_transform.basis.y.length()
	var arm := 0.0
	for pair in [["LeftArm", "LeftForeArm"], ["LeftForeArm", "LeftHand"]]:
		arm += (skel.get_bone_global_rest(skel.find_bone(pair[0])).origin
				- skel.get_bone_global_rest(skel.find_bone(pair[1])).origin).length() * sc
	var sh_rest := skel.get_bone_global_rest(skel.find_bone("LeftArm")).origin.y * sc
	var hip_rest := skel.get_bone_global_rest(skel.find_bone("LeftUpLeg")).origin.y * sc
	var head_top: float = info.get("height", 1.8)
	print("MEAS %s: height %.2f m, arm (shoulder to wrist) %.2f m = %.0f%% of height (a person's: about 32%%); stick %.2f m = %.0f%% of height (a real stick: about 85%%); built lie %.0f deg" % [
			look, head_top, arm, arm / head_top * 100.0, stick_len, stick_len / head_top * 100.0, info.get("lie_deg", 0.0)])
	print("MEAS   shoulders %.2f m, hip joints %.2f m above the ice at rest" % [sh_rest, hip_rest])
	var runs := [["standing", {"vel": Vector3.ZERO, "push": 0.0}], ["gliding", {"vel": Vector3(0, 0, 6), "push": 0.0}],
			["striding", {"vel": Vector3(0, 0, 8), "push": 1.0}]]
	for run in runs:
		s.set_state(Skater.State.SKATE)
		for k in run[1]:
			s.set(k, run[1][k])
		var rate := 1.4
		for i in 90:      # settle
			s.stride = fposmod(s.stride + DT * rate, 1.0) if s.push > 0.0 else s.stride
			v.sync(s, DT)
		var rows := []
		var n := int(round(1.0 / (DT * rate))) if s.push > 0.0 else 120
		for i in n:
			s.stride = fposmod(s.stride + DT * rate, 1.0) if s.push > 0.0 else s.stride
			v.sync(s, DT)
			rows.append(_sample())
		var m: Dictionary = rows[0]
		var tl := _loc(m.r)
		var bl := _loc(m.l)
		print("MEAS %s (with the puck):" % run[0])
		print("MEAS   top hand at %.0f%% of the shaft from the butt, %.0f cm off it; bottom hand at %.0f%%, %.0f cm off it; the hands %.0f cm apart; shaft %.0f deg to the ice" % [
				m.r_at * 100.0, m.r_off * 100.0, m.l_at * 100.0, m.l_off * 100.0, (m.r as Vector3).distance_to(m.l) * 100.0, m.lie])
		print("MEAS   top hand: %.2f m up (hips %.2f, shoulders %.2f), %.2f m to the stick side of the middle, %.2f m ahead of the hips" % [
				tl.y, _loc(m.hips).y, _loc(m.sh).y, tl.x, tl.z - _loc(m.hips).z])
		print("MEAS   bottom hand: %.2f m up, %.2f m to the stick side, %.2f m ahead of the hips; head %.2f m up" % [
				bl.y, bl.x, bl.z - _loc(m.hips).z, _loc(m.head).y])
		var yaw := []
		var roll := []
		var hx := []
		var hy := []
		var hipx := []
		var hipy := []
		var topx := []
		var topz := []
		var botx := []
		var heelx := []
		var heelz := []
		var err := []
		var lift := []
		for r in rows:
			yaw.append(r.chest_yaw)
			roll.append(r.chest_roll)
			hx.append(_loc(r.head).x)
			hy.append(_loc(r.head).y)
			hipx.append(_loc(r.hips).x)
			hipy.append(_loc(r.hips).y)
			topx.append(_loc(r.r).x)
			topz.append(_loc(r.r).z)
			botx.append(_loc(r.l).x)
			heelx.append(_loc(r.heel).x)
			heelz.append(_loc(r.heel).z)
			err.append(r.blade_err)
			lift.append(r.heel_y)
		print("MEAS   over a cycle: chest turns %.0f deg and tips %.0f deg; head moves %.0f cm side to side, %.0f cm up and down; hips %.0f / %.0f cm; top hand %.0f cm side to side, %.0f cm fore and aft; bottom hand %.0f cm side to side" % [
				_rng(yaw), _rng(roll), _rng(hx) * 100.0, _rng(hy) * 100.0, _rng(hipx) * 100.0, _rng(hipy) * 100.0,
				_rng(topx) * 100.0, _rng(topz) * 100.0, _rng(botx) * 100.0])
		print("MEAS   the blade's heel: %.0f cm side to side, %.0f cm fore and aft, lifts to %.0f cm; heel to the drawn puck %.0f..%.0f cm (the puck sits 14 cm along the blade)" % [
				_rng(heelx) * 100.0, _rng(heelz) * 100.0, float(lift.max()) * 100.0, float(err.min()) * 100.0, float(err.max()) * 100.0])
	# a run of blends: the worst hand-off-the-shaft and blade-off-the-puck moments
	var plan := [
		["stand", 40, {"vel": Vector3.ZERO, "push": 0.0}],
		["stand>stride", 40, {"vel": Vector3(0, 0, 5), "push": 1.0}],
		["stride>glide", 40, {"vel": Vector3(0, 0, 7), "push": 0.0}],
		["glide>carve", 40, {"vel": Vector3(0, 0, 8), "push": 0.4, "lean": 0.9, "crossover": true}],
		["carve>glide", 30, {"vel": Vector3(0, 0, 7), "push": 0.0, "lean": 0.0, "crossover": false}],
		["glide>wind-up", 30, {"charge": 0.0}],
		["wind-up>shot", 20, {"state": Skater.State.SHOOT, "charge": -1.0}],
		["shot>glide", 30, {"state": Skater.State.SKATE}],
		["glide>deke", 27, {"state": Skater.State.DEKE, "deke_dir": 1.0}],
		["deke>glide", 30, {"state": Skater.State.SKATE}],
		["glide>stop", 30, {"state": Skater.State.STOP}],
		["stop>stand", 40, {"state": Skater.State.SKATE, "vel": Vector3.ZERO}],
	]
	s.set_state(Skater.State.SKATE)
	s.charge = -1.0
	print("MEAS blends (worst in each): the hand farthest off the shaft among hands that hold it before and after; the blade's heel to the puck")
	for step in plan:
		for k in step[2]:
			if k == "state":
				s.set_state(step[2][k])
			else:
				s.set(k, step[2][k])
		var worst_r := 0.0
		var worst_l := 0.0
		var worst_b := 0.0
		var jump := 0.0
		var last_l := Vector3.ZERO
		for i in int(step[1]):
			s.state_t = i * DT
			if s.charge >= 0.0:
				s.charge = minf(1.0, s.charge + DT * 1.5)
			s.stride = fposmod(s.stride + DT * 1.4, 1.0) if s.push > 0.0 else s.stride
			v.sync(s, DT)
			var r := _sample()
			worst_r = maxf(worst_r, r.r_off)
			worst_l = maxf(worst_l, r.l_off)
			if s.state in [Skater.State.SKATE, Skater.State.DEKE, Skater.State.STOP]:
				worst_b = maxf(worst_b, r.blade_err)
			if i > 0:
				jump = maxf(jump, (_loc(r.l) - last_l).length())
			last_l = _loc(r.l)
		print("MEAS   %-14s top hand %.0f cm off, bottom hand %.0f cm off, bottom hand's fastest frame %.0f cm; heel to puck %.0f cm" % [
				step[0], worst_r * 100.0, worst_l * 100.0, jump * 100.0, worst_b * 100.0])
