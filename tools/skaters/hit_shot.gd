extends SceneTree
## Dev tool (headless, no window): a body check as the match plays it, drawn by the game's own views at chosen moments
## after it lands (#445: scripts/view/hit_react.gd), exported as a GLB and a JSON for tools/skaters/render_shot.py.
##   Godot_console --headless --path . --script res://tools/skaters/hit_shot.gd -- <out_dir> --cells=front:4.5@0.1,front:4.5@0.4
##       [--by=heavy] [--on=rogue] [--faction=greenskins] [--view=side|three|top|front] [--ortho=5] [--h=0.9] [--res=460,300]
##       [--cols=4] [--name=hits] [--follow=1]
## A cell is <where he is struck from>:<the checker's run, m/s>@<s after the hit>: front, back, left, right (his own) or
## degrees from the front, clockwise. --follow=1: the camera stays on him (else on where he was hit, --ahead m further on).
## --hold=1: he keeps skating the way he faced (a stagger: else he drifts, and turns the way he drifts). The hit goes to
## the right of the side view.
## --press=1: the times count from the press of the button (the cross-check's own start, #505), not from the hit.
## --gap=2.4: m between the two as he starts (9: he meets nobody). --who=0: the camera on the checker.
## Prints each hit's tier, force and throw.

const DT := 1.0 / 60.0
const FROM := {"front": 0.0, "right": 90.0, "back": 180.0, "left": -90.0}

var _done := false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_run()
	return false


func _flag(name: String, default: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.get_slice("=", 1)
	return default


## Plays the check of a cell on `at` s past its landing, the two views following; returns [the match, where it landed].
func _play(cell: String, vh: SkaterView, vt: SkaterView) -> Array:
	var from := cell.get_slice(":", 0)
	var deg: float = FROM.get(from, float(from) if from.is_valid_float() else 0.0)
	var run := float(cell.get_slice(":", 1).get_slice("@", 0))
	var at := float(cell.get_slice("@", 1))
	var fac := _flag("faction", "greenskins")
	var m := Match.new([[_flag("by", "heavy"), "ranger", "rogue"], [_flag("on", "rogue"), "ranger", "heavy"]],
			["realm" if fac == "greenskins" else "greenskins", fac])
	m.phase = Match.Phase.PLAY
	for s in m.skaters:
		s.has_puck = false
		if not s.is_goalie():
			s.pos = Vector3(-12.0 + s.id * 2.0, 0.0, -24.0)
			s.state = Skater.State.SKATE
	m.puck = Puck.new()
	m.puck.pos = Vector3(12.0, 0.0, 20.0)
	var h := m.skaters[0]
	var t := m.skaters[3]
	h.pos = Vector3(0.0, 0.0, -5.0)
	h.facing = 0.0
	h.vel = Vector3(0.0, 0.0, run)
	t.pos = h.pos + Vector3(0.0, 0.0, float(_flag("gap", "1.45")))
	t.facing = wrapf(PI + deg_to_rad(deg), -PI, PI)
	var face := t.facing
	var its: Array = []
	for i in m.skaters.size():
		its.append(Intent.new())
	(its[0] as Intent).body = true
	(its[0] as Intent).move = Vector3(0, 0, 1)
	vh.setup(h.look, 0, Color(0.2, 0.55, 1.0))
	vt.setup(t.look, 1, Color(1.0, 0.45, 0.1))
	for k in 30:        # (the fades settle first)
		vh.sync(h, DT)
		vt.sync(t, DT)
	var landed := -1.0
	var where := t.pos
	for k in 600:
		m.step(its)
		(its[0] as Intent).clear()
		if k == 0 and _flag("press", "") != "":
			landed = 0.0
		if _flag("hold", "") != "":
			(its[3] as Intent).move = Vector3(sin(face), 0.0, cos(face))
		for e in m.events:
			if e.kind == "check" and landed < 0.0:
				if _flag("press", "") == "":
					landed = 0.0
					where = t.pos
				print("HIT %s: %s, score %.1f, force %.2f, in the air %.2f s, down %.2f s" % [cell, e.tier, e.force,
						t.hit_force, t.air_time(), t.hold_t])
		vh.sync(h, DT)
		vt.sync(t, DT)
		if landed >= 0.0:
			if landed >= at - DT * 0.5:
				break
			landed += DT
	return [m, where]


func _run() -> void:
	Settings.put("models", "original")     # (each look as it is asked for: <look> the original, <look>_lowpoly the low-poly one, #527)
	var out := OS.get_cmdline_user_args()[0]
	var view := _flag("view", "side")
	var dir: Vector3 = {"side": Vector3(-1, 0.16, 0), "three": Vector3(-0.8, 0.4, 0.5), "top": Vector3(0, 1, 0.01),
			"front": Vector3(0, 0.2, 1)}.get(view, Vector3(-1, 0.16, 0))
	dir = dir.normalized()
	var world := Node3D.new()
	world.name = "Shot"
	get_root().add_child(world)
	# (the exporter draws the first skinned character of a scene in a wrong pose: a throwaway one goes first, far off)
	var spare := SkaterView.new()
	world.add_child(spare)
	spare.setup("realm_heavy", 0, Color.WHITE)
	var ss := Skater.new()
	ss.pos = Vector3(0, -200, 0)
	spare.sync(ss, DT)
	var labels := []
	for cell in _flag("cells", "front:5@0.3").split(","):
		var group := Node3D.new()
		group.name = "cell_%d" % labels.size()
		world.add_child(group)
		var vh := SkaterView.new()
		var vt := SkaterView.new()
		group.add_child(vh)
		group.add_child(vt)
		var r := _play(cell, vh, vt)
		var t: Skater = r[0].skaters[0 if _flag("who", "") == "0" else 3]
		var c: Vector3 = t.pos if _flag("follow", "") != "" else r[1] + Vector3(0.0, 0.0, float(_flag("ahead", "0")))
		labels.append({"text": "%s  %.2f s" % [cell.get_slice(":", 0), float(cell.get_slice("@", 1))], "pos": [c.x, 0.0, c.z]})
	for n in world.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin != null:
			mi.skin = mi.skin.duplicate()
	var doc := GLTFDocument.new()
	doc.visibility_mode = GLTFDocument.VISIBILITY_MODE_EXCLUDE
	var state := GLTFState.new()
	var err := doc.append_from_scene(world, state)
	DirAccess.make_dir_recursive_absolute(out)
	var name := _flag("name", "hits")
	if err == OK:
		err = doc.write_to_filesystem(state, out.path_join(name + ".glb"))
	print("SHOT ", name, " err ", err)
	var res := _flag("res", "460,300").split(",")
	var f := FileAccess.open(out.path_join(name + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"cells": labels, "dir": [dir.x, dir.y, dir.z], "h": float(_flag("h", "0.9")),
			"ortho": float(_flag("ortho", "5")), "cols": int(_flag("cols", "4")), "res": [int(res[0]), int(res[1])]}))
	f.close()
