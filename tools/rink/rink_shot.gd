extends SceneTree
## Dev tool (headless, no window): builds the rink (RinkView: ice, boards, glass, nets, the arena, its sky and lights)
## with a few pucks (PuckView: one at rest, one flying fast and lifted, one sliding at the crease) and exports it as one
## GLB plus a JSON per camera, the format tools/rink/render_shot.py renders in background Blender.
##   Godot_console --headless --path . --script res://tools/rink/rink_shot.gd -- <out_dir> [--cams=broadcast,...]
##       [--cam=name:px,py,pz:lx,ly,lz[:fov]] [--arena=castle|tavern|elven]
## --arena=tavern builds the tavern (TavernView, #51) instead, its patrons posed as the moment finds them, and gives a
## camera outside the hall the "hide" list (the near roof timbers the game hides from such a camera). --arena=elven
## builds the elven galleries (ElvenView, #203), its elves posed as the moment finds them.
## --cast=<rest|rush|goal|duck>[:<s>] (#487): the arena's own characters and its crowd <s> seconds (6) into that; duck: s after
## a puck hit the glass by each of the tavern's maids. --fly=<m>: the castle's dragon that far along its way.
## Writes <out_dir>/rink.glb and <out_dir>/<name>.json for each camera. tools/rink/render_all.py runs this and the
## renders (at below-normal priority) and writes the PNGs.
## The named cameras:
##   broadcast  the side view from a gantry over the -x stands: the whole rink, both nets, the arena round it
##   behind     behind and above the -z net, over the end stands, looking up the ice
##   skater     third person at skater height: 2.5 m up, 4 m behind centre ice, looking toward the +z net (team 0's
##              view on the attack: the gatehouse end)
##   skater_back  the same from the other side, toward the -z net (team 1's view: the keep end)
##   net        close to the +z net from the slot's side: posts, crossbar, netting, crease
##   puck       low and close: the puck at rest and a lifted shot in flight with its streak and shadow
##   corner     from the walkway in a corner: the boards, kick plates, glass and posts, a brazier, the stands
##   top        straight down from high over centre ice: the whole rink's markings, the boards and the stands (#56)
##   circle     straight down over the +x, +z end-zone faceoff circle: the dot, the hash marks, the L marks (#56)
## Every camera is placed from Rink's sizes (Rink.SCALE, #56), so the pictures frame the rink at any size.
##   game_broadcast  the game's own broadcast camera (BroadcastCam's BACK and HEIGHT, 42 degrees) at centre ice
##   hall       (the tavern) from the near end of the -z gallery, over its rail: both levels, the far gallery's crowd
##   floor      (the tavern) on the ground floor behind the +x tables, along the side: tables, patrons, the gallery
##   elven_end  (the elven) high behind the -z end over its galleries, looking up the ice to the far end and the avenue
##   elven_above  (the elven) high over the near +z corner: the galleries round the end, the avenue, the stream
##   elven_falls  (the elven) on the near terrace by the stream: the fall, the culvert under the boards, the far side
##   elven_avenue  (the elven) from the far boards up the avenue: the archway, the stream, the trees, the footbridge

var CAMS := {
	"broadcast": [Vector3(-25.0, 17.0, 0.0) * Rink.SCALE, Vector3(0.0, 0.0, 0.0), 55.0],
	"behind": [Vector3(0.0, 12.0, -38.5) * Rink.SCALE, Vector3(0.0, 0.0, 0.0), 52.0],
	"skater": [Vector3(0.0, 2.5, -4.0), Vector3(0.0, 1.0, 22.0 * Rink.SCALE), 63.0],
	"skater_back": [Vector3(0.0, 2.5, 4.0), Vector3(0.0, 1.0, -22.0 * Rink.SCALE), 63.0],
	"net": [Vector3(3.4, 1.75, Rink.GOAL_Z - 4.4), Vector3(0.0, 0.55, Rink.GOAL_Z + 0.4), 50.0],
	"puck": [Vector3(2.4, 1.2, 2.0), Vector3(-0.5, 0.3, 4.4), 40.0],
	"corner": [Vector3(14.6, 2.6, 30.2) * Rink.SCALE, Vector3(4.0, 1.0, 20.0) * Rink.SCALE, 70.0],
	# A hair off straight down (toward -x) so the picture's top is +x and the rink runs left to right.
	"top": [Vector3(-0.5, Rink.HALF_L * 3.0, 0.0), Vector3.ZERO, 42.0],
	"circle": [Vector3(Rink.END_DOT.x - 0.3, Rink.FACEOFF_R * 3.4, Rink.END_DOT.y), Vector3(Rink.END_DOT.x, 0.0, Rink.END_DOT.y), 42.0],
	"game_broadcast": [Vector3(BroadcastCam.BACK, BroadcastCam.HEIGHT, 0.0), Vector3(0.0, 0.8, 0.0), 42.0],
	"hall": [Vector3(-21.0 * Rink.SCALE, 7.5, -34.0 * Rink.SCALE), Vector3(14.0 * Rink.SCALE, 2.5, 8.0 * Rink.SCALE), 62.0],
	"floor": [Vector3(15.2 * Rink.SCALE, 2.1, -25.0 * Rink.SCALE), Vector3(17.6 * Rink.SCALE, 2.8, 6.0 * Rink.SCALE), 62.0],
	"elven_end": [Vector3(-6.0, 20.0, -Rink.HALF_L - 22.0), Vector3(4.0, 2.0, Rink.HALF_L * 0.6), 60.0],
	"elven_above": [Vector3(-Rink.HALF_W - 30.0, 34.0, Rink.HALF_L + 18.0), Vector3(Rink.HALF_W * 0.6, 0.0, 4.0), 60.0],
	"elven_falls": [Vector3(-Rink.HALF_W - 15.0, 3.2, -1.5), Vector3(-Rink.HALF_W - 3.0, -1.0, 0.5), 62.0],
	"elven_avenue": [Vector3(Rink.HALF_W - 2.0, 4.0, -7.0), Vector3(Rink.HALF_W + 40.0, 4.0, 2.0), 62.0],
}


func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


func _init() -> void:
	await process_frame
	var out := "user://rink_shots"
	var names := CAMS.keys()
	var cams := CAMS.duplicate()
	var arena := "castle"
	var cast := PackedStringArray()
	var fly := -1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arena="):
			arena = a.substr(8)
		elif a.begins_with("--cast="):
			cast = a.substr(7).split(":")
		elif a.begins_with("--fly="):
			fly = float(a.substr(6))
		elif a.begins_with("--cams="):
			names = Array(a.substr(7).split(","))
		elif a.begins_with("--cam="):
			var p := a.substr(6).split(":")
			cams[p[0]] = [_v3(p[1]), _v3(p[2]), float(p[3]) if p.size() > 3 else 50.0]
			if not names.has(p[0]):
				names.append(p[0])
		elif not a.begins_with("--"):
			out = a
	DirAccess.make_dir_recursive_absolute(out)
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	var tavern := arena == "tavern"
	var elven := arena == "elven"
	if tavern:
		_spare_patron(world, TavernView.TAV + "patrons/human_m.glb")
	elif elven:
		_spare_patron(world, ElvenView.ELV + "patrons/elf_m.glb")
	else:
		_spare_patron(world, CrowdLife.FANS + "human_m.glb")
	var rink: RinkView = TavernView.new() if tavern else (ElvenView.new() if elven else RinkView.new())
	world.add_child(rink)
	rink.build()
	# Pucks: at rest, flying (lifted, fast), sliding into the slot.
	var pucks := [[Vector3(0.4, Rink.PUCK_H * 0.5, 3.3), Vector3.ZERO], [Vector3(-1.2, 0.75, 5.6), Vector3(0.6, 1.5, 27.0)],
			[Vector3(0.5, Rink.PUCK_H * 0.5, Rink.GOAL_Z - 2.6), Vector3(-0.4, 0.0, 6.0)]]
	for i in pucks.size():
		var pv := PuckView.new()
		pv.name = "Puck%d" % i
		world.add_child(pv)
		var p := Puck.new()
		p.pos = pucks[i][0]
		p.vel = pucks[i][1]
		p.spin = 8.0
		pv.sync(p, 0.1)
	await process_frame
	await process_frame
	if not cast.is_empty():
		_live(rink, cast[0], float(cast[1]) if cast.size() > 1 else 6.0)
	if fly >= 0.0:
		rink.life.cast.fly(1.0, fly)
	rink.bake_crowd()       # (#483: the crowd at rest, as its shader draws it)
	_own_skins(world)
	var env := RinkView.shot_info(world)
	var e := rink.env_node.environment
	env["ambient"] = [e.ambient_light_color.r, e.ambient_light_color.g, e.ambient_light_color.b, e.ambient_light_energy]
	var lights := RinkView.shot_lights(world)   # (and takes them out of the scene)
	var we := rink.env_node
	we.get_parent().remove_child(we)
	we.free()
	var doc := GLTFDocument.new()
	doc.visibility_mode = GLTFDocument.VISIBILITY_MODE_EXCLUDE
	var state := GLTFState.new()
	var err := doc.append_from_scene(world, state)
	var path := out.path_join("rink.glb")
	if err == OK:
		err = doc.write_to_filesystem(state, path)
	print("RINK -> %s err=%d" % [path, err])
	for nm in names:
		if not cams.has(nm):
			print("CAM %s: no such camera" % nm)
			continue
		var c: Array = cams[nm]
		var p: Vector3 = c[0]
		var look: Vector3 = c[1]
		var info := {"cam_pos": [p.x, p.y, p.z], "cam_look": [look.x, look.y, look.z], "fov": c[2], "lights": lights,
			"env": env}
		if tavern and (absf(p.x) > TavernView.HALL_X or absf(p.z) > TavernView.HALL_Z):
			info["hide"] = TavernView.CUTAWAY
		var f := FileAccess.open(out.path_join(nm + ".json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(info))
		f.close()
		print("CAM %s -> %s" % [nm, out.path_join(nm + ".json")])
	quit(0 if err == OK else 1)


## The crowd and the cast live through s seconds of a match.
static func _live(rink: RinkView, what: String, s: float) -> void:
	var m := Match.new([Match.USUAL, Match.USUAL], ["realm", "greenskins"])
	m.phase = Match.Phase.PLAY
	var life := rink.life
	var step := func(secs: float) -> void:
		for i in roundi(secs * 60.0):
			life.watch(m, false)
			life.advance(1.0 / 60.0)
	match what:
		"rush":
			m.skaters[0].pos = Vector3(0, 0, Rink.BLUE_Z * 1.6)
			m.skaters[0].vel = Vector3(0, 0, 8)
			m.give_puck(m.skaters[0])
			m.puck.pos = m.skaters[0].pos
		"goal":
			step.call(5.0)
			life.event({"kind": "goal", "team": 0, "who": 0}, m, false)
			m.phase = Match.Phase.GOAL
			rink.moment(0, 1.0, 1.0)
		"duck":
			step.call(5.0)
			for a in life.cast.actors:
				life.event({"kind": "boards", "glass": true, "speed": 20.0, "pos": Vector3(a.at, 4.5, a.end * Rink.HALF_L)}, m, false)
	step.call(s)


## The glTF exporter draws the first skinned character of a scene in a wrong pose (tools/match_shot.gd): a throwaway
## patron goes first, far under the floor.
static func _spare_patron(world: Node3D, path: String) -> void:
	var sc := load(path) as PackedScene
	if sc == null:
		return
	var spare := sc.instantiate() as Node3D
	spare.name = "Spare"
	spare.position = Vector3(0, -200, 0)
	world.add_child(spare)


## Every skinned mesh its own skin (copies of one model share theirs, and the exporter would bind them all to one rig).
static func _own_skins(world: Node) -> void:
	for n in world.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin != null:
			mi.skin = mi.skin.duplicate()
