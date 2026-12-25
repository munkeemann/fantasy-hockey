extends SceneTree
## Dev tool (headless): a skater carrying the puck, frame by frame, through the game's own SkaterView (ticket 245),
## exported like tools/skaters/scene_shot.gd as a GLB + JSON for tools/skaters/render_shot.py (one cell per frame;
## render_shot's --frames=<dir> keeps the cells as numbered pictures, for a clip).
##   Godot_console --headless --path . --script res://tools/skaters/carry_strip.gd -- <out_dir> --name=N --look=realm_monk
##       [--role=monk] [--mode=cycle|run|stand|moves] [--n=8] [--fps=20] [--from=0] [--to=5] [--side=1]
##       [--view=three|front|side|back|player|top] [--res=W,H] [--ortho=m] [--h=m] [--cols=N] [--phase=0.5]
## cycle: n moments through one stride cycle, striding with the puck (one stickhandling cycle).
## run:   a scripted five seconds at fps: standing with the puck, striding off, gliding (frames --from .. --to seconds).
## stand: standing with the puck (one cell).
## moves: the carry into a wind-up, a shot, a deke, a dangle held, the shield, a check, the block: the blends, at fps.
## The puck is drawn the game's size (PuckView.VIS) where the game would draw it: Skater.blade() + the view's puck_shift.

const DT := 1.0 / 60.0

var _done := false


var _who := Skater.new()         # whose carry the script is for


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


## The skater's fields at time t of a script: [label, fields]. The stride's phase is worked out by the caller.
func _script_at(mode: String, t: float) -> Array:
	match mode:
		"stand":
			return ["standing with the puck", {"vel": Vector3.ZERO, "push": 0.0}]
		"cycle":
			return ["striding", {"vel": Vector3(0, 0, 8), "push": 1.0}]
		"run":
			if t < 1.0:
				return ["standing", {"vel": Vector3.ZERO, "push": 0.0}]
			if t < 3.6:
				return ["striding", {"vel": Vector3(0, 0, minf(9.0, (t - 1.0) * 5.0)), "push": 1.0}]
			return ["gliding", {"vel": Vector3(0, 0, 8.0), "push": 0.0}]
		"moves":
			# glide 0.5 s, wind-up 0.5 s, shot 0.3 s, (puck back) glide 0.5 s, deke 0.45 s, glide 0.4 s, dangle across held
			# 0.5 s, back 0.4 s, check 0.4 s, glide 0.3 s, block 0.5 s, up 0.25 s, glide
			var g := {"vel": Vector3(0, 0, 7), "push": 0.0, "has_puck": true, "charge": -1.0, "hand_f": Skater.HAND_F,
					"hand_z": _who.carry_z()}
			if t < 0.5:
				return ["glide", g]
			if t < 1.0:
				g.charge = (t - 0.5) / 0.5
				return ["wind-up", g]
			if t < 1.3:
				g.state = Skater.State.SHOOT
				g.state_t = t - 1.0
				g.has_puck = false
				return ["shot", g]
			if t < 1.8:
				return ["glide", g]
			if t < 2.25:
				g.state = Skater.State.DEKE
				g.state_t = t - 1.8
				g.deke_dir = 1.0
				return ["deke", g]
			if t < 2.65:
				return ["glide", g]
			if t < 3.15:
				var u := clampf((t - 2.65) / 0.15, 0.0, 1.0)
				g.hand_f = lerpf(Skater.HAND_F, -(Match.BACKHAND + Match.BACKHAND_REACH), u)
				g.hand_z = lerpf(_who.carry_z(), Match.backhand_z(_who), u)
				return ["dangle: across", g]
			if t < 3.3:
				var u2 := clampf((t - 3.15) / 0.15, 0.0, 1.0)
				g.hand_f = lerpf(-(Match.BACKHAND + Match.BACKHAND_REACH), Skater.HAND_F, u2)
				g.hand_z = lerpf(Match.backhand_z(_who), _who.carry_z(), u2)
				return ["dangle: back", g]
			if t < 3.6:
				return ["glide", g]
			if t < 4.0:
				g.state = Skater.State.CHECK
				g.state_t = t - 3.6
				g.has_puck = false
				return ["check", g]
			if t < 4.3:
				g.has_puck = false
				return ["glide, no puck", g]
			if t < 4.8:
				g.state = Skater.State.BLOCK
				g.state_t = t - 4.3
				g.has_puck = false
				return ["block", g]
			if t < 5.05:
				g.state = Skater.State.BLOCK_UP
				g.state_t = t - 4.8
				g.has_puck = false
				return ["block: up", g]
			g.has_puck = false
			return ["glide, no puck", g]
	return ["", {}]


## Plays the script from 0 to `until` on a fresh view; -> the skater as it stands then.
func _play(v: SkaterView, s: Skater, mode: String, until: float, stride0: float) -> String:
	var label := ""
	var t := 0.0
	var warm := 1.5 if mode in ["cycle", "stand"] else 0.0
	s.stride = fposmod(stride0 - (until + warm) * 1.4, 1.0) if mode == "cycle" else 0.0
	var last_state := -1
	var steps := int(round((until + warm) / DT))
	for i in steps + 1:
		t = maxf(0.0, i * DT - warm) if mode != "cycle" else i * DT
		var sc := _script_at(mode, t)
		label = sc[0]
		var f: Dictionary = sc[1]
		var st: int = f.get("state", Skater.State.SKATE)
		if st != last_state:
			s.set_state(st)
			last_state = st
		s.has_puck = true
		for k in f:
			if k != "state":
				s.set(k, f[k])
		if s.push > 0.0 and i > 0:
			var sp := Vector2(s.vel.x, s.vel.z).length()
			var rate := 1.4 if mode == "cycle" else lerpf(Skater.STRIDE_RATE, Skater.STRIDE_RATE_TOP, clampf(sp / 10.0, 0.0, 1.0))
			s.stride = fposmod(s.stride + DT * rate, 1.0)
		v.sync(s, DT)
	return label


func _run() -> void:
	Settings.put("models", "original")     # (each look as it is asked for: <look> the original, <look>_lowpoly the low-poly one, #527)
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 and not args[0].begins_with("--") else "user://shots"
	var look := _flag("look", "realm_monk")
	var role := _flag("role", "monk")
	var mode := _flag("mode", "cycle")
	var side := float(_flag("side", "1"))
	var n := int(_flag("n", "8"))
	var fps := float(_flag("fps", "20"))
	if _flag("phase", "") != "":
		StickHands.try_phase = float(_flag("phase", "0.5"))     # (trying the other rhythm: the puck with the hips' sway)
	var times: Array = []
	match mode:
		"cycle":
			for i in n:
				times.append(float(i) / n)      # the stride's phase at the moment shown
		"stand":
			times = [0.0]
		_:
			var t0 := float(_flag("from", "0"))
			var t1 := float(_flag("to", "5"))
			var k := 0
			while t0 + k / fps < t1 - 1e-6:
				times.append(t0 + k / fps)
				k += 1
	var world := Node3D.new()
	world.name = "Shot"
	get_root().add_child(world)
	var puck_mesh := CylinderMesh.new()
	puck_mesh.top_radius = Rink.PUCK_R * PuckView.VIS
	puck_mesh.bottom_radius = Rink.PUCK_R * PuckView.VIS
	puck_mesh.height = Rink.PUCK_H * PuckView.VIS
	var puck_mat := StandardMaterial3D.new()
	puck_mat.albedo_color = Color(0.03, 0.03, 0.03)
	var spare := SkaterView.new()      # (the exporter draws the first skinned character wrong: scene_shot.gd)
	world.add_child(spare)
	spare.setup(look, 0, Color.WHITE)
	var ss := Skater.new()
	ss.pos = Vector3(0, -200, 0)
	spare.sync(ss, DT)
	var labels := []
	for i in times.size():
		var v := SkaterView.new()
		v.name = "cell_%d" % i
		world.add_child(v)
		v.setup(look, 0, Color(0.2, 0.55, 1.0))
		var s := Skater.new()
		s.role = role
		_who = s
		s.look = look
		s.team = 0
		s.stick_side = side
		s.pos = Vector3(i * 7.0, 0.0, 0.0)
		s.facing = 0.0
		var label := ""
		if mode == "cycle":
			label = _play(v, s, mode, 1.0, times[i])
			label = "stride %.3f" % times[i]
		else:
			label = "%s  %.2f s" % [_play(v, s, mode, times[i], 0.0), times[i]]
		if s.has_puck:
			var pk := MeshInstance3D.new()
			pk.mesh = puck_mesh
			pk.material_override = puck_mat
			pk.position = s.blade() + v.puck_shift + Vector3(0.0, Rink.PUCK_H * (PuckView.VIS - 1.0) * 0.5, 0.0)
			pk.name = "puck_%d" % i
			world.add_child(pk)
		labels.append({"text": label, "pos": [s.pos.x, 0.0, s.pos.z]})
	for nd in world.find_children("*", "MeshInstance3D", true, false):
		var mi := nd as MeshInstance3D
		if mi.skin != null:
			mi.skin = mi.skin.duplicate()
	var view := _flag("view", "three")
	var dirs := {"three": Vector3(0.5, 0.32, 0.8), "front": Vector3(0, 0.2, 1), "side": Vector3(1, 0.15, 0),
			"back": Vector3(-0.3, 0.4, -1), "top": Vector3(0, 1, 0.2),
			# the player's camera: PlayerCam's boom (5.4 m behind, 1 m to the shoulder away from the stick, above the head)
			"player": Vector3(-0.19 * side, 0.3, -1.0)}
	var d: Vector3 = (dirs.get(view, dirs.three) as Vector3).normalized()
	var res := [460, 520]
	if _flag("res", "") != "":
		res = [int(_flag("res", "").get_slice(",", 0)), int(_flag("res", "").get_slice(",", 1))]
	var doc := GLTFDocument.new()
	doc.visibility_mode = GLTFDocument.VISIBILITY_MODE_EXCLUDE
	var state := GLTFState.new()
	var err := doc.append_from_scene(world, state)
	DirAccess.make_dir_recursive_absolute(out)
	var name := _flag("name", "carry_%s_%s" % [mode, look])
	var path := out.path_join(name + ".glb")
	if err == OK:
		err = doc.write_to_filesystem(state, path)
	print("SHOT ", path, " err ", err, " cells ", times.size())
	var info := {"cells": labels, "dir": [d.x, d.y, d.z], "h": float(_flag("h", "0.8")), "ortho": float(_flag("ortho", "2.6")),
			"cols": int(_flag("cols", str(mini(8, times.size())))), "res": res}
	var f := FileAccess.open(out.path_join(name + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(info))
	f.close()
