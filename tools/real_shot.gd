extends "res://tools/ui_shot.gd"
## True pictures of the game by the graphics card, and what each costs (#570). Start it through tools/real_shot.py, which
## runs it on a hidden desktop: no window is ever seen. Every scene of ui_shot.gd, and these:
##   ice_<view>   a bot match in play, no HUD, from a fixed camera (VIEWS)
##   live         a person's match in real time for LIVE s: the frame times as played (its picture is the last frame)
## --arena=castle|tavern|elven (the game's own) picks the arena, --quality=1|2|3 the graphics level.
## Writes <scene>_<size>.png, and timings.csv in the gamedev skill's columns (compare.py reads it) with the card's own ms.

const VIEWS := {   # where from, where to, the angle
	"side": [Vector3(-22, 11, 0), Vector3(2, 0, 2), 50.0],
	"low": [Vector3(5.5, 1.3, 13.5), Vector3(-3, 1.0, -8), 62.0],
	"crowd": [Vector3(4, 2.2, 0), Vector3(14, 2.6, 7), 62.0],
	"end": [Vector3(0, 3.2, 12), Vector3(0, 2.2, 34), 62.0],
	"corner": [Vector3(-10, 6, -26), Vector3(3, 0.5, 4), 62.0],
	"top": [Vector3(0, 30, 0.1), Vector3(0, 0, 0), 60.0],
	"skater": [Vector3(-1.4, 1.5, -9.6), Vector3(-3.0, 0.95, -6.0), 42.0],
	"back": [Vector3(-4.2, 1.9, -2.6), Vector3(-3.0, 0.9, -6.0), 42.0],
	"foe": [Vector3(1.0, 1.5, 9.2), Vector3(2.0, 0.95, 6.0), 42.0],
	"goalie": [Vector3(2.0, 1.5, 25.0), Vector3(0, 0.8, 29.5), 42.0],
	"puck": [Vector3(-2.2, 0.55, -8.6), Vector3(-2.6, 0.15, -7.0), 42.0],
}
const WARM := 40        # frames before anything is measured
const TIMED := 120
const LIVE := 12.0

var _rows := PackedStringArray(["name,median_ms,worst_ms,triangles,draw_calls,slow1_ms,gpu_ms,cpu_draw_ms"])


func _seen(game: Node, scene: String, tag: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			Settings.put("quality", int(a.substr(10)))
			game.setting_changed("quality")
	_try(game)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if scene.begins_with("ice_"):
		var v: Array = VIEWS[scene.substr(4)]
		game.hud.visible = false
		for n in game.find_children("*", "Control", true, false):
			if n is NameTags:
				(n as Control).visible = false      # (they hang where the player's own camera sees the heads)
		var cam := Camera3D.new()
		game.add_child(cam)
		cam.fov = v[2]
		cam.look_at_from_position(v[0], v[1], Vector3.BACK if scene == "ice_top" else Vector3.UP)
		cam.make_current()
	var views := [root]
	for n in game.find_children("*", "SubViewport", true, false):
		views.append(n)
	for v: Viewport in views:
		RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	var live := scene == "live"
	if live:
		game.set_process(true)
		game.set_physics_process(true)
	for i in WARM:
		if not live:
			game.step_frame(DT)
		await process_frame
	var ms: Array[float] = []
	var card: Array[float] = []
	var cpu: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while (last - start < LIVE * 1e6) if live else ms.size() < TIMED:
		if not live:
			game.step_frame(0.0)
		await process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		if live and ms[-1] > 25.0:
			print("  hitch %.0f ms at %.1f s, phase %d" % [ms[-1], (now - start) / 1e6, game.m.phase])
		last = now
		var g := 0.0
		var c := 0.0
		for v: Viewport in views:
			if is_instance_valid(v):
				g += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
				c += RenderingServer.viewport_get_measured_render_time_cpu(v.get_viewport_rid())
		card.append(g)
		cpu.append(c)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(tag + ".png"))
	ms.sort()
	card.sort()
	cpu.sort()
	_rows.append("%s,%.3f,%.3f,%d,%d,%.3f,%.3f,%.3f" % [tag, ms[ms.size() / 2], ms[-1],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			ms[int(ms.size() * 0.99)], card[card.size() / 2], cpu[cpu.size() / 2]])
	print("shot  ", _rows[-1])
	var f := FileAccess.open(_out.path_join("timings.csv"), FileAccess.WRITE)
	f.store_string("\n".join(_rows) + "\n")


## --try=what:number,...: one change at a time, to see it before it is written down. shine (the high lamps in the ice), size (the lamps'), rough
## (the ice's), ssr (things mirrored in it: how far a step reaches), con, sat, exp (the picture's contrast, colour, light), sun, dusk.
func _try(game: Node) -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--try=") or game.rink_view == null:
			continue
		var env: Environment = game.rink_view.env_node.environment
		for part in a.substr(6).split(","):
			var x := float(part.get_slice(":", 1))
			match part.get_slice(":", 0):
				"shine":
					for l: Light3D in get_nodes_in_group(RinkView.HIGH_GROUP):
						l.light_specular = x
				"size":
					for l: Light3D in get_nodes_in_group(RinkView.HIGH_GROUP):
						l.light_size = x
				"rough":
					(game.rink_view._mat("ice") as StandardMaterial3D).roughness = x
				"spec":
					(game.rink_view._mat("ice") as StandardMaterial3D).metallic_specular = x
				"ssr":
					env.ssr_enabled = true
					env.ssr_max_steps = int(x)
					env.ssr_fade_in = 0.1
					env.ssr_fade_out = 1.5
					env.ssr_depth_tolerance = 0.5
				"con":
					env.adjustment_enabled = true
					env.adjustment_contrast = x
				"sat":
					env.adjustment_enabled = true
					env.adjustment_saturation = x
				"exp":
					env.tonemap_exposure = x
				"white":
					env.tonemap_white = x
				"ssao":
					env.ssao_enabled = true
					env.ssao_radius = 0.6
					env.ssao_intensity = x
				"dusk":
					env.ambient_light_energy = x
				"sun":
					(game.rink_view.find_child("Sun", true, false) as Light3D).light_energy = x


func _own_scene(game: Node, scene: String) -> void:
	root.disable_3d = false      # (a scene before this one, freed with the compendium open, leaves it off)
	if not scene.begins_with("ice_") and scene != "live":
		return
	if scene == "live":
		game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1"}]
	game._start_match()
	_run(game, 0.2)
	_spread(game)
	game.m.phase = Match.Phase.PLAY
	game.m.clock = 95.0
	_run(game, 0.5 if scene == "live" else 0.05)
