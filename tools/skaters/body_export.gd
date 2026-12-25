extends SceneTree
## What tools/skaters/body_check.py measures (#511): every look playing the moves below through the game's own view
## (SkaterView), and in each frame how the body is posed and where the stick is. Writes <dir>/<look>.json and .bin.
## godot --headless --path . --script res://tools/skaters/body_export.gd -- --out=<dir> --looks=a,b,c
const DT := 1.0 / 60.0
const EVERY := 2                # frames: one in so many is written
## [move, frames, what he does, the way he wants to go, with the puck]
const PLAN := [["glide", 40, "", Vector3.ZERO, true], ["stride", 75, "", Vector3(0, 0, 1), true], ["turning left", 40, "", Vector3(1, 0, 0.3), true],
		["turning right", 70, "", Vector3(-1, 0, 0.3), true], ["-", 40, "", Vector3(0, 0, 1), true],
		["wrist shot", 35, "wrist", Vector3(0, 0, 1), true], ["wrist shot", 20, "shoot", Vector3(0, 0, 1), false], ["-", 30, "", Vector3(0, 0, 1), true],
		["slap shot", 50, "slap", Vector3(0, 0, 1), true], ["slap shot", 20, "shoot", Vector3(0, 0, 1), false], ["-", 30, "", Vector3(0, 0, 1), true],
		["deke", 24, "deke", Vector3(0, 0, 1), true], ["-", 25, "", Vector3(0, 0, 1), true],
		["deke", 24, "deke_l", Vector3(0, 0, 1), true], ["-", 25, "", Vector3(0, 0, 1), true],
		["toe drag", 27, "toe", Vector3(0, 0, 1), true], ["-", 25, "", Vector3(0, 0, 1), true],
		["backhand", 40, "across", Vector3(0, 0, 1), true], ["-", 25, "", Vector3(0, 0, 1), true],
		["shield", 40, "shield", Vector3(0, 0, 1), true], ["shield, backhand", 45, "shield_l", Vector3(0, 0, 1), true], ["-", 40, "", Vector3(0, 0, 1), true],
		["stick check", 19, "stick", Vector3(0, 0, 1), false], ["-", 25, "", Vector3(0, 0, 1), false],
		["stick check", 19, "stick_r", Vector3(0, 0, 1), false], ["-", 25, "", Vector3(0, 0, 1), false],
		["stick check", 19, "stick_l", Vector3(0, 0, 1), false]]


func _initialize() -> void:
	Settings.put("models", "original")     # (each look as it is asked for: <look> the original, <look>_lowpoly the low-poly one, #527)
	_go.call_deferred()


func _go() -> void:
	var out := ""
	var looks: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--looks="):
			looks = a.trim_prefix("--looks=").split(",")
	var root := Node3D.new()
	get_root().add_child(root)
	for look in looks:
		_export(root, look, out)
		print("BODY exported ", look)
	quit()


## Where the puck is held in move `what`: (across, ahead), as Match._start_dangle has it.
func _spot(s: Skater, what: String) -> Vector2:
	var r := Match.dangle_reach(s)
	match what:
		"toe": return Vector2(Match.TOE_F, Match.toe_z(s))
		"across": return Vector2(-(Match.BACKHAND + Match.BACKHAND_REACH * r), Match.backhand_z(s))
		"shield": return Vector2(Match.shield_out(s), Match.shield_z(s))
		"shield_l": return Vector2(-Match.shield_out(s), Match.shield_z(s))
	return Vector2(Skater.HAND_F, s.carry_z())


func _export(root: Node3D, look: String, out: String) -> void:
	var v := SkaterView.new()
	root.add_child(v)
	v.setup(look, 0, Color.WHITE)
	var sk := v._skel
	var rig := v._deke_hands
	var bin := FileAccess.open(out.path_join(look + ".bin"), FileAccess.WRITE)
	var info := {"look": look, "bones": [], "parents": [], "meshes": [], "frames": [], "arm": {}}
	for b in sk.get_bone_count():
		info.bones.append(sk.get_bone_name(b))
		info.parents.append(sk.get_bone_parent(b))
	for h in ["r", "l"]:
		info.arm[h] = rig._arm[h].up
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or mi.name.contains("Stick") or not mi.visible:
			continue
		var binds := PackedFloat32Array()
		var to: Array = []
		for i in mi.skin.get_bind_count():
			var nm := mi.skin.get_bind_name(i)
			to.append(sk.find_bone(nm) if nm != &"" else mi.skin.get_bind_bone(i))
			_put(binds, mi.skin.get_bind_pose(i))
		for sf in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(sf)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var ws := PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS])
			info.meshes.append({"name": mi.name, "to": to, "binds": to.size(), "verts": vs.size(), "per": bs.size() / vs.size(), "index": ix.size()})
			for part in [binds.to_byte_array(), vs.to_byte_array(), bs.to_byte_array(), ws.to_byte_array(), ix.to_byte_array()]:
				bin.store_buffer(part)
	var s := Skater.new()
	s.role = look.get_slice("_", 1)
	if not Skater.ROLES.has(s.role):
		s.role = {"penguin": "druid"}.get(s.role, "medium")
	s.look = look
	s.stick_side = 1.0
	info["weight"] = Skater.weight_of(s.role)
	var ev: Array[Dictionary] = []
	for step in PLAN:
		var what: String = step[2]
		s.has_puck = step[4]
		s.deke_dir = -1.0 if what == "deke_l" else 1.0
		s.shot_kind = (Match.SLAP if String(step[0]).begins_with("slap") else Match.WRIST) if what == "shoot" else ""
		s.set_state(Skater.State.STICK if what.begins_with("stick") else ({"deke": Skater.State.DEKE, "deke_l": Skater.State.DEKE,
				"shoot": Skater.State.SHOOT}.get(what, Skater.State.SKATE)))
		s.dangle = {"toe": Skater.DANGLE_TOE, "across": Skater.DANGLE_ACROSS, "shield": Skater.DANGLE_SHIELD, "shield_l": Skater.DANGLE_SHIELD}.get(what, 0)
		if what.begins_with("stick"):
			s.stick_dir = (s.forward() + s.right() * float({"stick_r": 1.0, "stick_l": -1.0}.get(what, 0.0))).normalized()
			s.sweep_from = s.blade() - s.pos
			s.sweep_from.y = 0.0
			s.sweep_f = 0.0
		var to := _spot(s, what)
		var it := Intent.new()
		it.move = step[3]
		for f in int(step[1]):
			s.charge = clampf(f / 30.0, 0.0, 1.0) if what in ["wrist", "slap"] else -1.0
			s.charge_t = f / 30.0 if s.charge >= 0.0 else -1.0
			s.slap_t = (f - 30) * DT if what == "slap" and f >= 30 else -1.0
			s.dangle_t = f * DT if s.dangle != 0 else -1.0
			var at := Vector2(s.hand_f, s.hand_z).move_toward(to, DT * (Match.PUCK_SHIELD_RATE if what.begins_with("shield") else 5.0))
			s.hand_f = at.x
			s.hand_z = at.y
			ev.clear()
			s.state_t += DT
			s.skate(it, DT, ev, Vector3(0, 0, 40))
			s.pos = Vector3.ZERO
			v.sync(s, DT)
			if f % EVERY != 0 or step[0] == "-":
				continue
			var row := PackedFloat32Array()
			for b in sk.get_bone_count():
				_put(row, sk.get_bone_global_pose(b))
			bin.store_buffer(row.to_byte_array())
			var m := sk.global_transform.basis.y.length()
			var bp := sk.get_bone_global_pose(rig._stick)
			var d := bp.basis.y.normalized() * rig._len / m
			var fw := (sk.global_transform.basis.inverse() * s.forward()).normalized()
			var up := (sk.global_transform.basis.inverse() * Vector3.UP).normalized()
			info.frames.append({"move": step[0] + ({"deke_l": ", backhand", "stick_r": ", right", "stick_l": ", left"}.get(what, "") as String), "f": f, "m": m,
					"T": [bp.origin.x, bp.origin.y, bp.origin.z], "d": [d.x, d.y, d.z], "fw": [fw.x, fw.y, fw.z], "up": [up.x, up.y, up.z]})
	info["stick"] = rig._len
	bin.close()
	var j := FileAccess.open(out.path_join(look + ".json"), FileAccess.WRITE)
	j.store_string(JSON.stringify(info))
	j.close()
	v.queue_free()


func _put(a: PackedFloat32Array, t: Transform3D) -> void:
	for c in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
		a.append(c.x)
		a.append(c.y)
		a.append(c.z)
