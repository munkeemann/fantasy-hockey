extends SceneTree
## Headless layout dumps of every screen, for tools/ui_shot.py to draw as flat mock-ups (headless Godot renders no
## pixels, and nothing here may open a window). Builds the real Game at each window size, steers it to each screen, and
## writes one JSON per screen and size: every visible Control in draw order with its rectangle (canvas units), text,
## font size and face, colours, panel style and focus, what the crosshair overlays paint, and for each camera view a
## wireframe of the 3D scene projected through that camera (the ice, its lines, boards, glass, nets, the skaters as
## team-coloured blocks with sticks, the puck), so the framing and the name tags can be judged too. It also checks each
## layout and prints what it finds: text off the screen, text wider or taller than its box, words on words, text
## sticking out of its panel.
##
##   Godot_console.exe --headless --path . --script res://tools/ui_shot.gd -- <out_dir> [--size=1600x900,1280x800]
##                                                                              [--only=front,lobby]
## The cooldown icons (#165): cd1 (one person, the barbarian, both waits running, a wrist shot held), cd1_ready (both just ready: the
## flash), cd2 / cd4 (split screen, a mix of classes, one left-handed, one without an ability), cd_practice (practice
## on a gamepad, mid-cooldown), cd_puck (two people, one carrying the puck: the icon shows the with-the-puck ability).
## cd_none / cd_far (#464): the Sorcerer and the Cleric with nothing to use Y on, the icons slate; the Sorcerer just told TOO FAR.
## The box score (#295): board1 / board2 / board4 (the scoreboard held by one, two and four people), over / over2 / over_host
## (the final score, one person, two, and hosting online), pops1 / pops1_left / pops2 / pops4 (the pop-up points, with a
## goal's banner, a toast and the icons up; _left: a left-handed shooter).
## perfect_wrist / perfect_slap (#329): LT held, the meter coming up to its gold band on the way up / on the way down;
## perfect_hit: just let go in it, in the Shooting drill.
## --icons also writes icons.json: every ability's symbol on its plate (CooldownIcons.symbol), ready, then two waiting;
## ui_shot.py draws it as icons.png (docs/ui/cooldown_icons.png).
## --stage (#251): the join screen's scenes also write what stands behind their planks, the arena with the skaters at
## centre ice (JoinStage), as <scene>_stage.glb (once a scene, a minute or two) with its camera and lights at each size in
## <scene>_<size>_stage.json (the game's own --arena=castle, tavern or elven picks the arena). Render them, then draw:
## (The compendium's scenes: only the figure, on nothing, which ui_shot.py draws on the page, #286.)
## ui_shot.py puts <scene>_<size>_stage.png behind the layout instead of the wireframe.
##   blender -b --factory-startup --python tools/rink/render_shot.py -- lobby_stage.glb lobby_1600x900_stage.json
##                                                                      lobby_1600x900_stage.png [<another size> ...]
##   python tools/ui_shot.py <out_dir>          (draws <out_dir>/*.json to PNGs beside them)
## Ends with "ui_shot: N layouts, M problems".

const GAME := preload("res://scripts/game.gd")
const DT := 1.0 / 60.0
const SIZES := [Vector2i(1600, 900), Vector2i(1280, 800)]
const SCENES := ["front", "learn", "play", "play_ranked", "party", "party3", "party_queue", "party_client", "party_invite", "party_unranked", "party_found", "party_over", "party_players", "people", "people_one", "people_remove", "people_report", "people_saved", "people_blocked", "people_warn", "lobby_people", "lobby_people_steam", "pause_people", "join_people", "lobby_foe", "practice", "practice_spot", "compendium", "compendium_druid_greenskins_pad", "compendium_play_shooting", "lobby", "lobby_one", "lobby_beginner", "lobby_skin", "lobby_dup", "lobby_empty", "lobby_bots", "lobby_host", "lobby_steam", "lobby_steam1", "lobby_steam3", "lobby_steam4", "invite", "join_steam", "lobby_difficulty", "settings", "settings_controls", "settings_controls_pad", "settings_video", "settings_video_low", "settings_sound", "settings_online", "settings_ice", "buttons", "buttons_pad", "buttons_ask", "buttons_swap", "pause_moved", "practice_moved", "credits", "credits_fonts", "credits_steam", "credits_godot", "credits_parts", "credits_licenses", "pause", "over", "hud1", "hud1_goal", "faceoff", "faceoff2", "faceoff4",
		"hud2", "hud4", "bots", "practice_hud", "developer", "hud1_dev", "hud2_dev", "practice_dev",
		"practice_tips", "practice_passing", "practice_onetimers", "cd1", "cd1_ready", "cd2", "cd4", "cd_practice", "cd_puck", "cd_none", "cd_far",   # (#464)
		"board1", "board2", "board4", "over2", "over_host", "pops1", "pops1_left", "pops2", "pops4",   # (#295)
		"perfect_wrist", "perfect_slap", "perfect_hit",   # (#329)
		"tour_home", "tour_start", "tour_bracket", "tour_later", "tour_over", "tour_out", "tour_crown",   # (#306)
		"tour_camp", "tour_camp_bought",   # (#312)
		"tour_host", "tour_guest", "tour_guest_camp",   # (#318)
		"cup_hall", "cup_hall8", "cup_bots", "cup_skip", "cup_guest", "cup_two", "cup_later", "cup_eight", "cup_won",   # (#563)
		"front_watch", "watch", "watch_goal", "watch_over",   # (#349)
		"front_new", "tutorial", "tut_skating", "tut_shooting_pad", "tut_defense", "tut_faceoffs_pad", "tut_done", "pause_tut"]   # (#398)

var _out := ""
var _problems := 0
var _layouts := 0
var stage := false             # --stage: also export the join screen's 3D (#251)
var _staged: Array[String] = []   # the scenes whose 3D has been written
var icons := false             # --icons: also write icons.json (the symbols' sheet, #165)


## #551: somebody on another PC, as Net has them (their person joins as well with `press`).
func _other(game: Node, id: int, called: String, sid := 0) -> void:
	game.net._peers[id] = {"ok": false, "build": {}, "kick": -1, "who": "w%d" % id, "run": "", "devs": [], "name": called}
	game.net.people.list.append({"pc": "net%d" % id, "name": called, "tags": "P%d" % (id - 5), "sid": sid, "who": "w%d" % id, "run": "", "here": true, "removed": false,
			"round": game.net.people._round})
	_lobby_press(game, [["net%d:pad0" % id, "join"]])


## PLAYERS (#551): its pages, and the screens it is opened from.
func _people(game: Node, scene: String) -> void:
	var menus: Menus = game.menus
	Blocked.again()
	for n in ["Old Tom", "Trickster", "Brunhilda of th…"]:
		Blocked.add(1000 + n.length(), n)
	if scene == "lobby_people_steam":
		_steam(game, "lobby_steam4")
	else:
		game.net.bind_ip = "127.0.0.1"
		game.host_game(20000 + OS.get_process_id() % 9000)
		_lobby_press(game, [["kb1", "join"], ["kb1", "join"], ["kb1", "join"], ["kb1", "join"], ["kb1", "down"], ["kb1", "right"]])
	if scene == "party_players":
		game.enter_menu()
		game.stage_now = true
		game.open_party("ranked", menus.last_dev)
		game.net.host(20000 + OS.get_process_id() % 9000)
	_other(game, 7, "Max", 22)
	if scene != "lobby_people_steam":
		_other(game, 8, "")
	game.refresh_lobby()
	if scene == "pause_people":
		game._start_match()
		game.step_tick(DT)
		game.pause()
		menus.focus_on("pause_people")
	elif scene == "join_people":
		game.enter_menu()
		menus.show_screen("join")
		menus.focus_on("join_people")
	elif scene.begins_with("people"):
		var view := menus.people_view
		var gone: Dictionary = game.net.people.list[0].duplicate()
		gone.merge({"pc": "net5", "name": "Brunhilda of th…", "here": false, "removed": true}, true)
		game.net.people.list.append(gone)
		menus.show_screen("people")
		if scene != "people":
			view.press("people_p0")
			view._saved = "report_2026-12-26_19-30-05.txt"
			if scene == "people_warn":
				view.warn(1007)
			elif scene != "people_one":
				view._go(scene.substr(7))
	game.step_frame(DT)


## #532: hosting with Steam (tools/steam_fake.gd): the join screen with names and INVITE, its friends list, and JOIN with an
## invitation and a friend's game. Names of every length.
func _steam(game: Node, scene: String) -> void:
	var dir := _out.path_join("steam")
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	var link: SteamLink = game.net.steam
	link.fake = dir + ",1,IceWarden_The_Third"
	link.api = null
	link._next_begin = 0.0
	var fake: Object = (load("res://tools/steam_fake.gd") as GDScript).new(dir, 99, "")
	for f in [[2, "Max", 480, 77], [3, "Brunhilda of the Fjord", 480, 0], [4, "Zoë", 0, 0], [5, "goalie_enjoyer_99", 0, 0], [6, "Old Tom", 0, 0]]:
		fake.put("p_%d" % f[0], {"name": f[1], "state": 1, "app": f[2], "lobby": f[3]})
	fake.put("l_77", {"owner": 2, "data": {"game": "frostbreak", "host": "2"}})
	if scene == "join_steam":
		link.begin()
		link.invite = {"lobby": 78, "name": "Brunhilda of th…"}
		for i in 3:
			game.menus.show_screen("join")
			game.step_tick(DT)
		return
	game.net.bind_ip = "127.0.0.1"
	game.host_game(20000 + OS.get_process_id() % 9000)
	game.net._peers[7] = {"ok": false, "build": {}, "kick": -1, "who": "", "run": "", "devs": [], "name": "Max"}
	for i in 5:
		game.step_tick(DT)
	if scene == "lobby_steam3":
		_lobby(game, 2)
		_lobby_press(game, [["pad1", "join"], ["pad1", "join"], ["pad1", "right"], ["pad1", "right"]])
	if scene == "lobby_steam4":
		_lobby(game, 3)
		_lobby_press(game, [["pad1", "join"], ["pad2", "join"], ["pad1", "right"], ["pad1", "join"], ["pad1", "join"], ["pad2", "join"], ["pad2", "right"], ["pad2", "join"], ["pad2", "right"], ["pad2", "right"]])
	if scene == "lobby_steam1":
		_lobby_press(game, [["kb1", "join"], ["net7:pad0", "join"], ["kb1", "join"], ["kb1", "join"], ["kb1", "join"], ["kb1", "down"], ["kb1", "right"], ["kb1", "right"]])
		game.step_tick(DT)
		return
	_lobby_press(game, [["kb1", "join"], ["pad0", "join"], ["net7:pad0", "join"], ["kb1", "join"], ["kb1", "join"], ["net7:pad0", "join"], ["net7:pad0", "join"], ["net7:pad0", "join"]])
	if scene == "invite":
		game.menus.press("lobby_invite")
		game.menus.press("ask_2")
	game.step_tick(DT)


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var sizes: Array = SIZES.duplicate()
	var only: Array = SCENES.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			sizes = []
			for s in arg.substr(7).split(","):
				sizes.append(Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1))))
		elif arg.begins_with("--only="):
			only = Array(arg.substr(7).split(","))
		elif arg == "--stage":
			stage = true
		elif arg == "--icons":
			icons = true
		elif not arg.begins_with("--"):
			_out = arg.replace("\\", "/")
	if _out == "":
		print("ui_shot: give an output folder")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	if icons:
		_icon_sheet()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Vector2i(1600, 900)
	for size in sizes:
		for scene in only:
			await _shoot(scene, size)
	print("ui_shot: %d layouts, %d problems" % [_layouts, _problems])
	quit(1 if _problems > 0 else 0)


func _run(game, secs: float) -> void:
	for i in int(secs * 60.0):
		game.step_tick(DT)
		game.step_frame(DT)


## Skaters spread over the ice as in open play (the sim may still be a stub: nobody moves by themselves). Team 0's
## first skater carries the puck up the ice; the rest are where they might be.
func _spread(game) -> void:
	var m: Match = game.m
	var spots := [Vector3(-3.0, 0, -6.0), Vector3(4.5, 0, 2.0), Vector3(-7.0, 0, 9.0),
			Vector3(2.0, 0, 6.0), Vector3(-4.0, 0, 13.0), Vector3(6.5, 0, 17.0)]
	for i in 6:
		var s: Skater = m.skaters[i]
		s.pos = spots[i]
		s.facing = 0.15 if s.team == 0 else PI - 0.3
		s.vel = s.forward() * (6.0 if i != 4 else 2.0)
		s.push = 0.6
		s.stride = 0.3 * i
	m.puck.holder = -1
	m.puck.pos = m.skaters[0].blade()
	for s in m.skaters:
		game._prev_pos[s.id] = s.pos
		game._prev_facing[s.id] = s.facing
	game._prev_puck = m.puck.pos
	game.split.reset_behind(m)


## Builds the game, steers it to `scene`, dumps it.
func _shoot(scene: String, size: Vector2i) -> void:
	root.size = size
	await process_frame
	Binds.clear()   # (#550: nor practice_moved's buttons)
	for k in Graphics.KEYS:   # (#549: nor settings_video_low's)
		Settings.put(k, Settings.default_of(k))
	Settings.put("ice", 1)   # (#185: settings_ice's lake doesn't stay for the scenes after it)
	Settings.put("difficulty", 1)   # (#271: nor lobby_difficulty's level)
	Settings.put("drill", 1)   # (#378: nor practice_spot's drill and spot)
	ShotDrill.pick = 0
	var game = GAME.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	var hud: Hud = game.hud
	var menus: Menus = game.menus
	_own_scene(game, scene)
	match scene:
		"front":
			game.step_frame(DT)
		"learn":
			# #562: LEARN's window
			menus.press("learn")
			menus._process(0.0)
			game.step_frame(DT)
		"play", "play_ranked":
			# #540: PLAY's choice, as it opens and on RANKED
			menus.press("play")
			if scene == "play_ranked":
				menus.focus_on("play_ranked")
			game.step_frame(DT)
		"party", "party3", "party_queue", "party_client", "party_invite", "party_unranked", "party_found", "party_over":
			# #542: alone; with two friends, one ready; everyone in the queue; as a friend sees it; INVITE without Steam
			# #553: UNRANKED today, with two friends; a match found (the words only: nobody is looked for here); its final score
			game.stage_now = true
			game.controls["pad0"] = Controls.new("pad0")
			menus.last_dev = "kb1" if scene == "party" else "pad0"
			game.open_party("unranked" if scene in ["party_queue", "party_unranked", "party_found", "party_over"] else "ranked", menus.last_dev)
			if not scene in ["party", "party_over"]:
				game.net.bind_ip = "127.0.0.1"
				Settings.put("net_port", 20000 + OS.get_process_id() % 9000)
				menus.press("party_invite")
			if scene in ["party3", "party_queue", "party_client", "party_unranked", "party_found"]:
				menus.back()
				for k in 2:
					game.net._peers[7 + k] = {"ok": false, "build": {}, "kick": -1, "who": "", "run": "", "devs": [], "name": ["Max", "Brunhilda of th…"][k]}
					_lobby_press(game, [["net%d:pad0" % (7 + k), "join"]])
				_lobby_press(game, [["net7:pad0", "right"], ["net7:pad0", "join"], ["pad0", "join"]])
			if scene == "party_queue":
				_lobby_press(game, [["net8:pad0", "join"]])
				game.party.queued = true
				game.party.queue_t = 75.0
				game.party.seek.at = MatchSearch.At.LOOKING
			elif scene == "party_found":
				_lobby_press(game, [["net8:pad0", "join"]])
				game.party.queued = true
				game.party.seek.at = MatchSearch.At.GATHER
			elif scene == "party_over":
				_lobby_press(game, [["pad0", "join"], ["pad0", "join"], ["pad0", "join"]])
				game._show_over()
			elif scene == "party_client":
				var list: Array = game.joined.duplicate(true)
				game.net.role = Net.Role.CLIENT
				game.net.my_id = 7
				game.net_lobby({"joined": list, "factions": ["greenskins", "realm"], "party": "ranked", "queued": false})
			game._refresh_lobby()
			for k in 3:
				game.step_frame(DT)
		"party_players", "people", "people_one", "people_remove", "people_report", "people_saved", "people_blocked", "people_warn", "lobby_people", "lobby_people_steam", "pause_people", "join_people":
			_people(game, scene)
		"lobby_foe":
			# #539: one gamepad, on a bot of the other side after LB
			_lobby(game, 1)
			_lobby_press(game, [["pad0", "join"], ["pad0", "join"], ["pad0", "join"], ["pad0", "right"], ["pad0", "team_prev"]])
			game.step_frame(DT)
		"front_watch":
			menus.focus_on("watch")
			game.step_frame(DT)
		"watch", "watch_goal", "watch_over":
			# #349: the game's own recording: 20 s in; paused in its first goal's pause (the bar under the replay's mark); its final score
			game.start_watch()
			hud.tick(5.0)
			var w: WatchMatch = game.watch
			if scene == "watch":
				game._watch_jump(1200)
				_run(game, 1.0)
			elif scene == "watch_goal":
				var marks: Array = w.file.head["marks"]
				game._watch_jump((int(marks[0][0]) if not marks.is_empty() else 600) - 30)
				_run(game, 2.5)
				game._watch_press("pause")
				game._watch_press("speed")
				game.step_tick(DT)
				game.step_frame(DT)
			else:
				game._watch_jump(w.file.ticks)
				game.step_frame(DT)
		"practice":
			menus.press("practice")
		"front_new":
			# #398: a first launch: PLAY's line points at the tutorial
			Settings.put("tut_hint", true)
			menus.focus_on("learn")
			menus.focus_on("play")
			game.step_frame(DT)
		"tutorial":
			menus.press("tutorial")
			menus.focus_on("tut_2")
		"tut_skating", "tut_shooting_pad", "tut_defense", "tut_faceoffs_pad", "tut_done", "pause_tut":
			# #398: a lesson a little way in: its card top left, a goal ticked (the toast), on the keyboard or a gamepad
			var pad := scene.ends_with("_pad")
			if pad:
				game.controls["pad0"] = Controls.new("pad0")
			var lesson: int = {"tut_skating": 0, "tut_shooting_pad": 1, "tut_defense": 4, "tut_faceoffs_pad": 5, "tut_done": 2,
					"pause_tut": 3}[scene]
			game.start_tutorial("pad0" if pad else "kb1", lesson, true)
			var tut: Tutorial = game.tut
			_run(game, 0.5)
			hud.tick(5.0)   # (the lesson's banner gone)
			if scene == "tut_done":
				tut.have[0] = 3.0
				tut.have[1] = 1.0
				tut._count("catch")   # (the last goal: done, the banner up)
			else:
				var first := String(tut.GOALS[lesson][0]["id"])
				tut._count(first, {"sprint": 2.0, "gap": 1.2}.get(first, 1.0))
			game.step_tick(DT)
			game.step_frame(DT)
			if scene == "pause_tut":
				game.pause()
		"practice_spot":
			# #378: the Shooting drill's Spot row, under Drill, on Left dot
			Settings.put("drill", 2)
			ShotDrill.pick = 3
			menus.press("practice")
			(menus._spot_row as UiOption).grab_focus()
			menus._practice_text.text = menus._spot_line()
		"cup_hall", "cup_hall8", "cup_bots", "cup_skip", "cup_guest", "cup_two", "cup_later", "cup_eight", "cup_won":
			_cup(game, scene)
		"tour_home", "tour_start", "tour_bracket", "tour_later", "tour_over", "tour_out", "tour_crown", "tour_camp", "tour_camp_bought", "tour_host", "tour_guest", "tour_guest_camp":
			_tour(game, scene)
		"lobby":
			# #251 mid-flow, four people each on their own step: P1 picking a class, P2 a spot, P3 ready with their cursor on
			# START, P4 still picking a side.
			_lobby(game, 3)
			_lobby_press(game, [["kb1", "join"], ["pad0", "join"], ["pad1", "join"], ["pad2", "join"],
					["kb1", "join"], ["kb1", "join"], ["kb1", "right"], ["pad0", "join"], ["pad0", "left"],
					["pad1", "join"], ["pad1", "join"], ["pad1", "right"], ["pad1", "right"], ["pad1", "right"], ["pad1", "right"],
					["pad1", "join"], ["pad1", "down"]])
		"lobby_one":
			# One person, at the class step, a gamepad free.
			_lobby(game, 1)
			_lobby_press(game, [["kb1", "join"], ["kb1", "join"], ["kb1", "join"]])
		"lobby_beginner":
			# #392: one person at the class step on the Paladin, a beginner-friendly class: the tag after the name.
			_lobby(game, 1)
			_lobby_press(game, [["kb1", "join"], ["kb1", "join"], ["kb1", "join"]])
			var me: Dictionary = game._person("kb1")
			me["role"] = "paladin"
			me["picked"] = "paladin"
			game.refresh_lobby()
		"lobby_skin":
			# #361: one person on the Greenskins at the class step on the Rogue, whose skins they step with L / Y: the panel
			# shows the one worn ("Look 1/2") and its button. (A branch without the lass's model shows the cutpurse alone.)
			game.factions = ["greenskins", "realm"]
			_lobby(game, 1)
			_lobby_press(game, [["kb1", "join"], ["kb1", "join"], ["kb1", "join"]])
			var me: Dictionary = game._person("kb1")
			me["role"] = "rogue"
			me["picked"] = "rogue"
			game.refresh_lobby()
		"lobby_dup":
			# #114: any mix of classes: two Rogues on one side, both ready, one on the faction, one in the other goal (#103).
			_lobby(game, 2)
			_lobby_press(game, [["kb1", "join"], ["pad0", "join"], ["pad1", "join"], ["pad0", "left"], ["kb1", "join"],
					["pad0", "join"], ["pad1", "join"], ["kb1", "join"], ["pad0", "join"], ["kb1", "left"], ["kb1", "join"],
					["pad1", "right"], ["pad1", "right"], ["pad1", "right"], ["pad1", "join"], ["kb1", "up"]])
		"lobby_bots", "lobby_host":
			# #200: the bots' classes picked: P1 (team 0) and P2 (team 1) ready, each with their cursor on a bot of the other
			# side. lobby_host: the same, hosting online (#251: where the address goes).
			_lobby(game, 1)
			game.step_bot(0, 1, 1)
			game.step_bot(1, 2, 1)
			game.step_bot(1, 2, 1)
			_lobby_press(game, [["kb1", "join"], ["pad0", "join"], ["kb1", "join"], ["kb1", "join"], ["kb1", "join"],
					["pad0", "join"], ["pad0", "join"], ["pad0", "join"], ["kb1", "down"], ["pad0", "down"], ["kb1", "up"],
					["kb1", "team_next"], ["kb1", "team_next"], ["kb1", "team_next"], ["pad0", "up"], ["pad0", "team_prev"],
					["pad0", "team_prev"]])
			if scene == "lobby_host":
				menus.update_online({"role": "host", "line": "HOSTING   %s" % "192.168.1.20 (home network), port 7777",
						"sub": "1 PC joined.   Read your address out to whoever joins."})
		"lobby_steam", "lobby_steam1", "lobby_steam3", "lobby_steam4", "invite", "join_steam":
			_steam(game, scene)
		"lobby_empty":
			_lobby(game, 1)
		"lobby_difficulty":
			# #271: one person ready, their cursor up past the faction and the arena onto the BOTS plank, stepped to Normal.
			_lobby(game, 1)
			_lobby_press(game, [["kb1", "join"], ["kb1", "join"], ["kb1", "join"], ["kb1", "join"], ["kb1", "up"],
					["kb1", "up"], ["kb1", "team_next"], ["kb1", "join"], ["kb1", "join"]])
		"settings":
			menus.press("settings")
		"settings_controls", "settings_controls_pad", "settings_video", "settings_video_low", "settings_sound", "settings_online":   # #465: the other pages; #549
			if scene.ends_with("_pad"):
				menus.last_dev = "pad0"
			if scene == "settings_video_low":
				for it in [["quality", 1], ["render_scale", 0.65], ["fps_cap", "144"], ["vsync", false]]:
					Settings.put(it[0], it[1])
			menus.press("settings")
			menus.press("settings_page%d" % (["controls", "video", "sound", "online"].find(scene.get_slice("_", 1)) + 1))
		"buttons", "buttons_pad", "buttons_ask", "buttons_swap":   # #550: a device's buttons; waiting for a press; after one
			if scene != "buttons":
				menus.last_dev = "pad0"
			if scene == "buttons_ask":
				menus.last_dev = "kb1"
			menus.press("settings")
			menus.press("settings_buttons")
			if scene == "buttons_ask":
				(menus._buttons["bind_shoot/1"] as Button).grab_focus()
				menus.press("bind_shoot/1")
			elif scene == "buttons_swap":
				(menus._buttons["bind_sprint/0"] as Button).grab_focus()
				menus.press("bind_sprint/0")
				var e := InputEventJoypadButton.new()
				e.button_index = JOY_BUTTON_X
				e.pressed = true
				menus.buttons_view.take(e)
		"pause_moved", "practice_moved":   # #550: the longest names there are, in practice's columns and on the pause card
			for it in [["kb1", "shoot", "k%d" % KEY_KP_ENTER], ["kb1", "ability", "k%d" % KEY_BACKSPACE], ["kb1", "skate_up", "k%d" % KEY_UP],
					["kb1", "skate_left", "k%d" % KEY_LEFT], ["kb1", "skate_down", "k%d" % KEY_DOWN], ["kb1", "skate_right", "k%d" % KEY_RIGHT],
					["pad0", "shoot", "b13"], ["pad0", "ability", "b12"], ["pad0", "stop", "b14"], ["pad0", "body", "b20"]]:
				Binds.assign(it[0], it[1], 0, it[2])
			game.controls["pad0"] = Controls.new("pad0")
			game.start_practice("pad0" if scene == "practice_moved" else "kb1", "ranger")
			_run(game, 0.3)
			if scene == "pause_moved":
				game.pause()
		"settings_ice":
			# #185: the Ice row on Frozen lake (the lake laid behind the menus too)
			Settings.put("ice", 4)
			game.setting_changed("ice")
			menus.press("settings")
		"credits", "credits_fonts", "credits_steam", "credits_godot", "credits_parts", "credits_licenses":   # #554
			menus.press("settings")
			menus.press("settings_credits")
			if scene != "credits":
				menus.focus_on(scene)
		"developer":
			menus.press("settings")
			menus.press("settings_dev")
		"hud1_dev", "hud2_dev", "practice_dev":
			# #169: Settings' Developer overlays on: each person's pass arrow and shot arc (in the wireframe) and console
			Settings.put("dev_overlays", true)
			if scene == "practice_dev":
				game.start_practice("kb1", "ranger")
				_run(game, 0.3)
				hud.tick(5.0)
			else:
				var n2 := 1 if scene == "hud1_dev" else 2
				for k in n2:
					game.joined.append({"device": ["kb1", "pad0"][k], "team": k % 2, "role": ["ranger", "rogue"][k],
							"tag": "P%d" % (k + 1)})
				game._start_match()
				_run(game, 0.2)
				_spread(game)
				game.m.phase = Match.Phase.PLAY
				game.m.clock = 61.0
				_run(game, 0.05)
			_dev_busy(game)
			Settings.put("dev_overlays", false)
		"pause", "over", "hud1", "hud1_goal", "faceoff":
			game.joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1"}]
			game._start_match()
			_run(game, 0.2)
			if scene == "faceoff":
				game.m.faceoff_t = 1.6
				game.step_frame(DT)
			else:
				_spread(game)
				game.m.phase = Match.Phase.PLAY
				game.m.clock = 133.0
				game.m.score = [2, 1]
				_run(game, 0.05)
			if scene == "pause":
				game.pause()
			elif scene == "over":
				game.m.score = [3, 2]
				game.m.phase = Match.Phase.OVER
				_fill_box(game.m)
				game._show_over()
			elif scene == "hud1" or scene == "hud1_goal":
				_busy(game, scene == "hud1_goal")
		"faceoff2", "faceoff4":
			# #299: a faceoff in split screen, both centres people: each has the prompt in their own picture
			var fn := int(scene.substr(7))
			for k in fn:
				game.joined.append({"device": ["kb1", "pad0", "pad1", "pad2"][k], "team": k % 2,
						"role": ["ranger", "ranger", "heavy", "rogue"][k], "tag": "P%d" % (k + 1)})
			game._start_match()
			_run(game, 0.2)
			game.m.faceoff_t = 1.6
			game.step_frame(DT)
		"hud2", "hud4":
			var n := int(scene.substr(3))
			var devs := ["kb1", "pad0", "pad1", "pad2"]
			for k in n:
				game.joined.append({"device": devs[k], "team": k % 2, "role": ["ranger", "rogue", "heavy", "ranger"][k],
						"tag": "P%d" % (k + 1)})
			game._start_match()
			_run(game, 0.2)
			_spread(game)
			game.m.phase = Match.Phase.PLAY
			game.m.clock = 61.0
			game.m.overtime = scene == "hud4"
			_run(game, 0.05)
			_busy(game, false)
		"board1", "board2", "board4", "over2", "over_host", "pops1", "pops1_left", "pops2", "pops4":
			# #295: people on both sides, a match well under way
			var n3 := 1 if scene in ["pops1", "pops1_left", "board1"] else (4 if scene.ends_with("4") else 2)
			var devs3 := ["kb1", "pad0", "pad1", "pad2"]
			for k in n3:
				game.joined.append({"device": devs3[k], "team": k % 2, "role": ["ranger", "rogue", "heavy", "goalie"][k],
						"tag": "P%d" % (k + 1), "hand": -1.0 if scene == "pops1_left" else 1.0})
			game._start_match()
			_run(game, 0.2)
			_spread(game)
			game.m.phase = Match.Phase.PLAY
			game.m.clock = 94.0
			game.m.score = [3, 2]
			_run(game, 0.05)
			_fill_box(game.m)
			if scene.begins_with("board"):
				_waits(game, [[4.3, 0.6], [2.0, 0.0], [0.0, 0.3], [0.0, 0.0]])
				game.show_board(true)
				game.step_frame(DT)
			elif scene.begins_with("over"):
				game.m.phase = Match.Phase.OVER
				game._show_over()
				if scene == "over_host":
					menus.update_online({"role": "host", "line": "", "sub": ""})
			else:
				_waits(game, [[4.3, 0.6], [2.0, 0.7], [0.0, 0.3], [0.0, 0.0]])
				for id in game.split.hairs:
					var was := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
					var now := PackedInt32Array([1, 1, 0, 1, 0, 0, 1, 0])
					(game.split.hairs[id] as CrossHair).pops.gained(was, now)
				if scene == "pops4":
					game.hud.toast("SAVE!", UiTheme.team(1), 5.0)
				else:
					game._on_event({"kind": "goal", "team": 0, "who": game.players[0].id})
				game.step_frame(DT)
		"bots":
			game._start_match()
			_run(game, 0.2)
			_spread(game)
			game.m.phase = Match.Phase.PLAY
			game.m.clock = 95.0
			_run(game, 0.6)
		"practice_tips", "practice_passing", "practice_onetimers":
			# #199: a skill drill a few reps in, its count on the HUD and a rep's toast up
			Settings.put("drill", {"practice_tips": 5, "practice_passing": 6, "practice_onetimers": 7}[scene])
			game.start_practice("kb1", "monk" if scene == "practice_tips" else "ranger")
			var sd: SkillDrill = game.sdrill
			for k in 60 * 30:
				game.step_tick(DT)
				if sd.ended >= 2 and hud.match_state().toast != "" and sd.state == SkillDrill.State.WAIT:
					break
			game.step_frame(DT)
			Settings.put("drill", 1)
		"practice_hud":
			game.start_practice("kb1", "rogue")
			_run(game, 0.3)
			hud.tick(5.0)   # the PRACTICE banner gone
			game.step_frame(DT)
		"cd_practice":
			game.start_practice("pad0", "heavy")
			_run(game, 0.3)
			hud.tick(5.0)
			_waits(game, [[4.3, 0.6]])
		"perfect_wrist", "perfect_slap", "perfect_hit":
			Settings.put("drill", 2 if scene == "perfect_hit" else 1)
			game.start_practice("kb1", "ranger")
			_run(game, 0.3)
			hud.tick(5.0)
			var me: Skater = game.m.skaters[game.players[0].id]
			if scene != "perfect_hit" and not me.has_puck:
				game.m.give_puck(me)
			var ph: CrossHair = game.split.hairs[me.id]
			if scene == "perfect_hit":
				game.drill.shots = 12
				game.drill.perfects = 3
				game.step_tick(DT)
				game._on_event({"kind": "shot", "who": me.id, "perfect": true, "type": "wrist", "power": 1.0})
				game.step_frame(DT)
				ph._tick_hit(0.1)
			else:
				ph.set_power(Match.meter(0.42 if scene == "perfect_wrist" else 0.95), scene == "perfect_slap", "WRIST" if scene == "perfect_wrist" else "SLAP")
			Settings.put("drill", 1)
		"cd1", "cd1_ready":
			game.factions = ["realm", "greenskins"]
			game.joined = [{"device": "kb1", "team": 0, "role": "heavy", "tag": "P1"}]
			game._start_match()
			_run(game, 0.2)
			_spread(game)
			game.m.phase = Match.Phase.PLAY
			game.m.clock = 133.0
			_run(game, 0.05)
			if scene == "cd1":
				_waits(game, [[4.3, 0.6]])
				# a wrist shot held too (#217's word beside the meter): it must clear the icons
				(game.split.hairs[game.players[0].id] as CrossHair).set_power(0.7, false, "WRIST")
			else:
				_waits(game, [[0.05, 0.05]])
				_run(game, 0.2)   # both run out: the flash is under way
		"cd_puck":
			# two people, the Rogue (team 0) carrying the puck: his icon is the sneak attack's (the wrap-around's) dagger; the Monk without
			# it: the flurry's jabs
			game.factions = ["realm", "greenskins"]
			game.joined = [{"device": "kb1", "team": 0, "role": "rogue", "tag": "P1"},
					{"device": "pad0", "team": 1, "role": "monk", "tag": "P2"}]
			game._start_match()
			_run(game, 0.2)
			_spread(game)
			game.m.phase = Match.Phase.PLAY
			game.m.clock = 61.0
			_run(game, 0.05)
			game.m.give_puck(game.m.skaters[game.players[0].id])
			_waits(game, [[0.0, 0.0], [5.2, 0.0]])
		"cd_none", "cd_far":
			game.factions = ["realm", "greenskins"]
			game.joined = [{"device": "kb1", "team": 0, "role": "sorcerer", "tag": "P1"},
					{"device": "pad0", "team": 1, "role": "cleric", "tag": "P2"}]
			game._start_match()
			_run(game, 0.2)
			_spread(game)
			game.m.phase = Match.Phase.PLAY
			game.m.clock = 61.0
			game.m.puck.pos = Vector3(8.0, 0.05, 24.0)
			for k in [1, 2]:
				var o: Skater = game.m.team_skaters(1)[k]
				o.pos = Vector3(4.0 * k, 0.0, -24.0)
			for k in 40:
				game.step_frame(DT)
			if scene == "cd_far":
				game._on_event({"kind": "freeze_none", "who": game.players[0].id, "why": "far"})
				hud.tick(0.25)
				for k in 8:
					game.step_frame(DT)
		"cd2", "cd4":
			game.factions = ["realm", "greenskins"]
			var roles: Array = ["sorcerer", "paladin"] if scene == "cd2" else ["ranger", "druid", "heavy", "rogue"]
			var devs := ["kb1", "pad0", "pad1", "pad2"]
			for k in roles.size():
				game.joined.append({"device": devs[k], "team": k % 2, "role": roles[k], "tag": "P%d" % (k + 1),
						"hand": -1.0 if k == 1 else 1.0})
			game._start_match()
			_run(game, 0.2)
			_spread(game)
			game.m.phase = Match.Phase.PLAY
			game.m.clock = 61.0
			_run(game, 0.05)
			_waits(game, [[8.6, 0.0], [2.4, 0.7], [0.0, 0.3], [0.0, 0.45]])
	if scene.begins_with("compendium"):
		# "compendium" (the Barbarian), "compendium_<class>", "compendium_<class>_greenskins" (that faction's body),
		# "compendium_<class>_faction" (the focus on the faction row) or
		# "compendium_play_<topic>" (How to play, CompendiumText.TOPICS); "_pad" at the end: a gamepad's buttons.
		game.stage_now = true
		var words := scene.trim_prefix("compendium").trim_prefix("_").trim_suffix("_pad").split("_", false)
		menus.last_dev = "pad0" if scene.ends_with("_pad") else "kb1"
		menus.press("compendium")
		var comp: Compendium = menus._compendium
		if words.size() > 0 and words[0] == "play":
			menus.compendium_press("team_next")
			if words.size() > 1:
				(comp._topics[words[1]] as Button).grab_focus()
		elif words.size() > 0:
			(comp._chips[words[0]] as Button).grab_focus()
			if "greenskins" in words:
				menus.compendium_press("factions")
			if "faction" in words:
				comp._faction.grab_focus()
	if game.stage != null or game.class_stage != null:
		await process_frame
		for k in 30:
			game.step_frame(1.0 / 30.0)   # (the skaters settle into their stance; the planks go to their feet)
	await process_frame
	await process_frame
	var tag := "%s_%dx%d" % [scene, size.x, size.y]
	var view := root.get_visible_rect().size
	var nodes := []
	var layers := [game.split, game.hud, game.menus]
	if game.watch_bar != null and game.watch_bar.visible:
		layers.insert(2, game.watch_bar)   # (#349)
	for li in layers.size():
		if not (layers[li] as CanvasLayer).visible:
			continue
		_walk(layers[li], li, 1.0, nodes, [])
	var top := 2 if menus.screen != "" else -1
	var found := _check(nodes, view, top)
	for p in found:
		print("  %s: %s" % [tag, p])
	_problems += found.size()
	_layouts += 1
	var cells := []
	for r in game.split.cell_rects():
		cells.append(_rect(r))
	var f := FileAccess.open(_out.path_join(tag + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"scene": scene, "window": [size.x, size.y], "canvas": [view.x, view.y],
			"match": game.m != null, "cells": cells, "views": _views(game, view), "problems": found, "nodes": nodes}, " "))
	f.close()
	print("%s  %s: canvas %dx%d, %d nodes, %d problems" % ["ok  " if found.is_empty() else "LOOK", tag, int(view.x),
			int(view.y), nodes.size(), found.size()])
	if stage and (game.stage != null or game.class_stage != null):
		await _export_stage(game, scene, _out.path_join(tag + "_stage"), size)
	await _seen(game, scene, tag)
	game.queue_free()
	await process_frame
	await process_frame


## For tools/real_shot.gd (#570), which photographs what was staged here.
func _seen(_game: Node, _scene: String, _tag: String) -> void:
	pass


## ... and its own scenes.
func _own_scene(_game: Node, _scene: String) -> void:
	pass


## The tournament's screens (#306): tour_bracket before the first match (a second gamepad plugged in), tour_later three
## rounds on, tour_over a match's final score, tour_out knocked out, tour_crown the crown.
func _tour(game, scene: String) -> void:
	if scene == "tour_start":
		game.menus.press("tournament")
		return
	if scene == "tour_bracket":
		game.controls["pad0"] = Controls.new("pad0")
	game.tour = Tournament.begin(9, ["ranger", "heavy", "rogue"], 0)
	var t: Tournament = game.tour
	for r in {"tour_home": 2, "tour_later": 3, "tour_out": 2, "tour_crown": 5, "tour_host": 1, "tour_guest": 1, "tour_guest_camp": 1, "tour_camp": 1, "tour_camp_bought": 3}.get(scene, 0):
		t.settle(4 + r % 2, 1 + r % 3, false, 285 + 30 * r, r % 2 == 0)
		if scene == "tour_camp_bought":
			for p in 2:
				for i in [2, 1, 0]:
					if t.buy(p, i):
						break
	# #318: the run open to friends, one of them in; and what that friend sees.
	if scene == "tour_host":
		Net.fake_ips = [{"ip": "100.101.102.103", "kind": "tailscale"}, {"ip": "192.168.1.20", "kind": "home"}]
		game.net.role = Net.Role.HOST
		game.net.port = 7777
		game.tour_mates = ["net5:pad0", ""]
	elif scene in ["tour_guest", "tour_guest_camp"]:
		game.net.role = Net.Role.CLIENT
		game.net.my_id = 5
		game.net_tour({"run": t.to_dict(), "mates": ["net5:pad0", ""], "go": "tour_camp" if scene == "tour_guest_camp" else "tour_bracket"})
		return
	if scene == "tour_out":
		t.settle(2, 3, true)
	if scene == "tour_over":
		game.tour_play("kb1")
		_fill_box(game.m)
		game.m.score = [4, 2]
		game._show_over()
		return
	game.menus.show_screen({"tour_home": "tour_home", "tour_out": "tour_end", "tour_crown": "tour_end", "tour_camp": "tour_camp",
			"tour_camp_bought": "tour_camp"}.get(scene, "tour_bracket"))


## A tournament between people (#563): the hall as its host with friends in, at its largest, and as a friend sees it; the brackets of two,
## of four teams with a match played and somebody away, of eight's last matches, and won.
func _cup(game, scene: String) -> void:
	Net.fake_ips = [{"ip": "100.101.102.103", "kind": "tailscale"}, {"ip": "192.168.1.20", "kind": "home"}]
	game.cup.open("kb1")
	game.net.role = Net.Role.HOST
	game.net.port = 7777
	var size: Vector2i = {"cup_hall8": Vector2i(8, 3), "cup_bots": Vector2i(8, 3), "cup_skip": Vector2i(4, 3), "cup_eight": Vector2i(7, 3), "cup_won": Vector2i(8, 3), "cup_two": Vector2i(2, 1)}.get(scene, Vector2i(4, 2))
	game.cup.resize(size.x, size.y)
	var c: Cup = game.cup.cup
	var names := ["Max", "Aelfgifu the Bold", "Wilhelmina Longnam…", "Bo", "Ann", "Theo", "Rike"]
	for n in range(1, 5 if scene in ["cup_hall", "cup_guest"] else (3 if scene == "cup_bots" else (1 if scene == "cup_skip" else 40))):
		var at := c.free_seat()
		if at.x < 0:
			break
		_other(game, 5 + n, names[n % names.size()] + ("" if n < 7 else " %d" % n))
		game.cup._do("net%d:pad0" % (5 + n), {"seat": at.x * 3 + at.y})
		c.person("net%d:pad0" % (5 + n))["role"] = UiText.classes()[n % UiText.classes().size()]
	if scene == "cup_guest":
		game.net.role = Net.Role.CLIENT
		game.net.my_id = 6
		var d: Dictionary = game.cup.message()
		game.enter_menu()
		game.net.role = Net.Role.CLIENT
		game.net.my_id = 6
		game.cup.told(d)
	if scene in ["cup_bots", "cup_skip"]:
		c.set_bots(3)
	if scene in ["cup_two", "cup_later", "cup_eight", "cup_won", "cup_skip"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		c.begin(rng)
		for k in {"cup_later": 1, "cup_eight": 5, "cup_won": 20}.get(scene, 0):
			if not c.over():
				c.settle(3 + k % 2, 1 + (k * 3) % 5 + int(k == 2), k == 2)
		if scene == "cup_skip" and not c.bots_only():
			c.settle(2, 1, false)
		if scene == "cup_later":
			c.seats[c.pair()[0]][1].here = false
		game.menus.show_screen("cup_bracket")
	else:
		game.menus.show_screen("cup_hall")


## The join screen with keyboard + mouse and this many gamepads plugged in, its models loaded at once.
func _lobby(game, pads: int) -> void:
	for k in pads:
		game.controls["pad%d" % k] = Controls.new("pad%d" % k)
	game.stage_now = true
	game.menus.press("play_bots")


## The people's presses, one at a time: [[device, press], ...].
func _lobby_press(game, list: Array) -> void:
	for p in list:
		var one: Array[String] = [p[1]]
		game._lobby_input({p[0]: one})


## #251: the join screen's 3D as a GLB with its camera and lights, for tools/rink/render_shot.py (the way
## tools/match_shot.gd exports a moment of a match).
## The model is the same at every size, and slow to write: once a scene, a camera file a size.
func _export_stage(game, scene: String, path: String, size: Vector2i) -> void:
	var world := Node3D.new()
	root.add_child(world)
	# The exporter draws the first skinned character wrong: a spare one far below goes first.
	var spare := (load(Skins.file("realm_heavy_lowpoly")) as PackedScene).instantiate() as Node3D
	spare.position = Vector3(0.0, -200.0, 0.0)
	world.add_child(spare)
	var st: JoinStage = game.stage if game.stage != null else game.class_stage
	var alone: bool = game.class_stage != null   # (the compendium's figure, #286: nothing round it)
	var view := Vector2(size)
	if alone:
		view = ClassStage.VIEW * 2.0
	st.get_parent().remove_child(st)
	game.stage = null
	game.class_stage = null
	if not alone:
		game.rink_view.get_parent().remove_child(game.rink_view)
		game.rink_view.call("set_wall_fade", false)   # (its shaders, and the crowd's, don't export: the plain materials do)
		world.add_child(game.rink_view)
	world.add_child(st)
	await process_frame
	for n in world.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin != null:
			mi.skin = mi.skin.duplicate()
	var info := {"res": [int(view.x), int(view.y)], "fov": st.cam.fov, "clear": alone}
	var p := st.cam.global_position
	var lk := p - st.cam.global_basis.z * 10.0
	info["cam_pos"] = [p.x, p.y, p.z]
	info["cam_look"] = [lk.x, lk.y, lk.z]
	if not alone and game.rink_view is TavernView and absf(p.x) > TavernView.HALL_X:
		info["hide"] = TavernView.CUTAWAY
	var env := RinkView.shot_info(world)
	var e: Environment = (st as ClassStage).world_env.environment if alone else game.rink_view.env_node.environment
	env["ambient"] = [e.ambient_light_color.r, e.ambient_light_color.g, e.ambient_light_color.b, e.ambient_light_energy]
	if alone:
		env.erase("fog")
		env["sky"] = ""
	info["env"] = env
	var lights := []
	for n in world.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		var at := l.global_position
		var d := {"pos": [at.x, at.y, at.z], "color": [l.light_color.r, l.light_color.g, l.light_color.b], "energy": l.light_energy}
		if l is DirectionalLight3D:
			var f := -l.global_basis.z
			d["type"] = "sun"
			d["dir"] = [f.x, f.y, f.z]
			if l.light_cull_mask == SkaterView.LIGHT_LAYER:
				d["skaters"] = true     # #327: the skater fill, lights only the skaters
		else:
			d["type"] = "omni"
			d["range"] = (l as OmniLight3D).omni_range if l is OmniLight3D else 12.0
		lights.append(d)
		l.get_parent().remove_child(l)
		l.free()
	info["lights"] = lights
	for n in world.find_children("*", "WorldEnvironment", true, false):
		n.get_parent().remove_child(n)
		n.free()
	st.cam.free()
	var err := OK
	if not scene in _staged:
		_staged.append(scene)
		var doc := GLTFDocument.new()
		doc.visibility_mode = GLTFDocument.VISIBILITY_MODE_EXCLUDE
		var state := GLTFState.new()
		err = doc.append_from_scene(world, state)
		if err == OK:
			err = doc.write_to_filesystem(state, _out.path_join(scene + "_stage.glb"))
	var out := FileAccess.open(path + ".json", FileAccess.WRITE)
	out.store_string(JSON.stringify(info))
	out.close()
	print("stage  %s.json %s" % [path.get_file(), "ok" if err == OK else "FAILED %d" % err])
	world.free()


## #169: the first person carries the puck with LT held (the arc), the second holds A with it... the consoles get a
## few lines from real-looking events.
func _dev_busy(game) -> void:
	var m: Match = game.m
	var first := int(game.players[0].id)
	var s: Skater = m.skaters[first]
	m.give_puck(s)
	s.charge = 0.7
	s.set("charge_t", Match.FILL * 0.7)
	var other := 3 if first < 3 else 0
	var evs := [{"kind": "pass", "who": first, "to": -1, "stick": true}, {"kind": "receive", "who": first},
			{"kind": "check", "who": other, "target": first, "tier": "stumble", "force": 7.5},
			{"kind": "steal", "who": first, "from": other, "by": "stick"},
			{"kind": "shot", "who": first, "power": 0.82, "on_target": true, "lifted": true},
			{"kind": "save", "who": 7 if s.team == 0 else 6, "part": "glove"},
			{"kind": "shot_end", "who": first, "result": "save"}]
	for p in game.players:
		evs.append({"kind": "check", "who": int(p.id), "target": other if int(p.id) != other else 1, "tier": "down",
				"force": 15.2})
	game._pass_was[first] = 0.6
	game._charge_was[first] = 0.78
	game._dev_events(evs)
	game.step_frame(DT)


## A box score as after most of a match (#295).
func _fill_box(m: Match) -> void:
	var lines := [[2, 0, 6, 5, 0, 0, 5, 0], [1, 2, 4, 4, 1, 0, 4, 0], [0, 1, 5, 3, 0, 2, 3, 0], [0, 1, 3, 2, 4, 1, 1, 0],
			[1, 1, 12, 10, 0, 0, 14, 0], [1, 0, 2, 2, 1, 0, 2, 0], [0, 1, 0, 0, 0, 0, 0, 12], [0, 0, 0, 0, 0, 0, 0, 9]]
	for id in lines.size():
		m.box.rows[id] = PackedInt32Array(lines[id])


## A lot on the HUD at once: power held (and on the way down on some), stamina gone, a toast; a goal banner.
func _busy(game, goal: bool) -> void:
	var i := 0
	for id in game.split.hairs:
		var s: Skater = game.m.skaters[id]
		s.stamina = 0.45
		s.charge = 0.7
		game._charge_was[id] = 0.8 if i % 2 == 1 else 0.6   # the second person's meter on its way down
		if "charge_t" in s:
			s.set("charge_t", Match.FILL * (1.3 if i % 2 == 1 else 0.7))
		i += 1
	game._track_charge()
	game.step_frame(DT)
	if goal:
		game._on_event({"kind": "goal", "team": 0, "who": game.players[0].id})
	else:
		game.hud.toast("SAVE!", UiTheme.team(1), 5.0)
	game.step_frame(DT)


## The cooldown icons' sheet (#165): every symbol on its plate in rows, as CooldownIcons draws them: without the puck
## (Skater.ABILITIES' names), with it (PUCK_ABILITIES'), then the fist ready and two symbols waiting.
func _icon_sheet() -> void:
	var rows := [[], [], ["check", "freeze", "check"]]
	for a in Skater.ABILITIES.values():
		if not rows[0].has(a):
			rows[0].append(a)
	for a in Skater.PUCK_ABILITIES.values():
		if not rows[1].has(a):
			rows[1].append(a)
	var ic := CooldownIcons.new()
	ic.k = 2.0
	var shapes := []
	var cols := 0
	for y in rows.size():
		cols = maxi(cols, rows[y].size())
		for x in rows[y].size():
			var out := []
			var wait := 0.0 if y < 2 or x == 0 else (6.5 if x == 1 else 0.6)
			ic._plate(out, Vector2(60 + x * 110, 60 + y * 110), 44.0, rows[y][x], wait, 10.0 if x == 1 else 1.0, 0.0)
			for sh in out:
				var pts := []
				for q: Vector2 in (sh.poly if sh.has("poly") else sh.line):
					pts.append([snappedf(q.x, 0.1), snappedf(q.y, 0.1)])
				var e := {"color": _col(sh.color)}
				if sh.has("poly"):
					e["poly"] = pts
				else:
					e["pline"] = pts
					e["width"] = sh.width
				shapes.append(e)
	ic.free()
	var f := FileAccess.open(_out.path_join("icons.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"size": [cols * 110 + 10, rows.size() * 110 + 10], "rows": rows, "shapes": shapes}))
	f.close()
	print("icons: %d symbols" % (rows[0].size() + rows[1].size()))


## The cooldown icons mid-wait (#165): each person in turn gets [ability_cd, cooldown] (s) from `waits`.
func _waits(game, waits: Array) -> void:
	var i := 0
	for p in game.players:
		var w: Array = waits[mini(i, waits.size() - 1)]
		var s: Skater = game.m.skaters[p.id]
		s.ability_cd = float(w[0]) if s.ability() != "" else 0.0
		s.cooldown = float(w[1])
		i += 1
	game.step_frame(DT)
	game.step_frame(DT)


# --- the 3D scene as wireframes ---

## Every camera view now: {rect, shapes} with the shapes in canvas units.
func _views(game, view: Vector2) -> Array:
	var out := []
	var cells: Array = game.split.cells()
	if game.m == null or cells.is_empty():
		out.append({"rect": [0, 0, view.x, view.y], "shapes": _project(game, game.cam, Rect2(Vector2.ZERO, view))})
		return out
	var rects: Array = game.split.cell_rects()
	if rects.is_empty():
		rects = [Rect2(Vector2.ZERO, view)]
	for i in cells.size():
		var cam: Camera3D = cells[i].cam
		var r: Rect2 = rects[i] if i < rects.size() else Rect2(Vector2.ZERO, view)
		var shapes := _project(game, cam, r)
		_dev_shapes(game, int(cells[i].id), cam, r, shapes)
		out.append({"rect": _rect(r), "shapes": shapes})
	return out


func _project(game, cam: Camera3D, cell: Rect2) -> Array:
	var shapes := []
	var ice := []
	var outline: Array[Vector2] = []   # (the boards' line: lost with StandIn in the dead-code ticket, ui_shot didn't parse)
	for e in RinkView.outline(0.0, 2.0, 8):
		ice.append(e[0])
		outline.append(Vector2((e[0] as Vector3).x, (e[0] as Vector3).z))
	_poly(shapes, cam, cell, ice, Color(0.86, 0.92, 0.98), Color(0, 0, 0, 0))
	for line in [[0.0, Color(0.85, 0.12, 0.12), 0.3], [Rink.BLUE_Z, Color(0.12, 0.3, 0.9), 0.3],
			[-Rink.BLUE_Z, Color(0.12, 0.3, 0.9), 0.3], [Rink.GOAL_Z, Color(0.85, 0.12, 0.12), 0.08],
			[-Rink.GOAL_Z, Color(0.85, 0.12, 0.12), 0.08]]:
		var z: float = line[0]
		var half := _half_width(z) - 0.05
		var w: float = line[2] * 0.5
		_poly(shapes, cam, cell, [Vector3(-half, 0.0, z - w), Vector3(half, 0.0, z - w), Vector3(half, 0.0, z + w),
				Vector3(-half, 0.0, z + w)], line[1], Color(0, 0, 0, 0))
	# Centre circle and the crease half-circles.
	var ring := []
	for k in 33:
		var a := TAU * k / 32.0
		ring.append(Vector3(cos(a) * Rink.FACEOFF_R, 0.0, sin(a) * Rink.FACEOFF_R))
	_lines(shapes, cam, cell, ring, Color(0.12, 0.3, 0.9), 2.0)
	for s: float in [-1.0, 1.0]:
		var crease := []
		for k in 17:
			var a := PI * k / 16.0
			crease.append(Vector3(clampf(cos(a) * Rink.CREASE_R, -Rink.CREASE_SIDE, Rink.CREASE_SIDE), 0.0,
					s * (Rink.GOAL_Z - sin(a) * Rink.CREASE_R)))
		_poly(shapes, cam, cell, crease, Color(0.55, 0.75, 1.0, 0.6), Color(0.85, 0.12, 0.12))
	# Boards and glass: a band per segment.
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		_poly(shapes, cam, cell, [Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(b.x, Rink.BOARD_H, b.y),
				Vector3(a.x, Rink.BOARD_H, a.y)], Color(0.93, 0.94, 0.97), Color(0.55, 0.6, 0.7))
		_lines(shapes, cam, cell, [Vector3(a.x, Rink.GLASS_H, a.y), Vector3(b.x, Rink.GLASS_H, b.y)], Color(0.7, 0.85, 1.0, 0.7), 1.5)
	# Nets.
	for s: float in [-1.0, 1.0]:
		var g := Vector3(0.0, 0.0, Rink.GOAL_Z * s)
		var d := Rink.NET_DEPTH * s
		var hw := Rink.NET_W * 0.5
		var frame := [Vector3(-hw, 0, g.z), Vector3(-hw, Rink.NET_H, g.z), Vector3(hw, Rink.NET_H, g.z), Vector3(hw, 0, g.z)]
		_poly(shapes, cam, cell, [Vector3(-hw, 0, g.z), Vector3(-hw, Rink.NET_H, g.z + d * 0.4), Vector3(hw, Rink.NET_H, g.z + d * 0.4),
				Vector3(hw, 0, g.z), Vector3(hw, 0, g.z + d), Vector3(-hw, 0, g.z + d)], Color(1, 1, 1, 0.45), Color(0, 0, 0, 0))
		_lines(shapes, cam, cell, frame, Color(0.9, 0.1, 0.1), 3.0)
	# Skaters, far ones first; the puck.
	var order: Array = game._draw.duplicate()
	var from := cam.global_position
	order.sort_custom(func(x, y): return from.distance_to(x.pos) > from.distance_to(y.pos))
	for s in order:
		if s.id in game._parked or s.pos.y < -1.0:
			continue
		var h := 1.85 if s.role != "heavy" else 2.05
		if s.is_goalie():
			h = 2.2
		var w := 0.38 if not s.is_goalie() else 0.6
		var f: Vector3 = s.forward()
		var r: Vector3 = Vector3(f.z, 0.0, -f.x) * w
		var col := UiTheme.team_3d(s.team)
		_poly(shapes, cam, cell, [s.pos - r, s.pos + r, s.pos + r * 0.8 + Vector3.UP * h * 0.85, s.pos - r * 0.8 + Vector3.UP * h * 0.85],
				col, col.darkened(0.5))
		var head: Vector3 = s.pos + Vector3.UP * (h * 0.93)
		_poly(shapes, cam, cell, [head - r * 0.45 - Vector3.UP * 0.12, head + r * 0.45 - Vector3.UP * 0.12,
				head + r * 0.45 + Vector3.UP * 0.12, head - r * 0.45 + Vector3.UP * 0.12],
				Color(0.45, 0.62, 0.32) if s.look.begins_with("greenskins") else Color(0.9, 0.75, 0.62), Color(0, 0, 0, 0.5))
		_lines(shapes, cam, cell, [s.pos + Vector3.UP * 0.95 + r * 0.6 * s.stick_side, s.blade()], Color(0.35, 0.22, 0.1), 3.0)
	var pk: Vector3 = game._draw_puck.pos
	var pr := 0.12
	_poly(shapes, cam, cell, [pk + Vector3(-pr, 0, -pr), pk + Vector3(pr, 0, -pr), pk + Vector3(pr, 0, pr), pk + Vector3(-pr, 0, pr)],
			Color(0.02, 0.02, 0.02), Color(0, 0, 0))
	return shapes


## #169: a cell's own Developer overlay: the pass arrow on the ice and the shot's arc as dots (nobody else's).
func _dev_shapes(game, id: int, cam: Camera3D, cell: Rect2, shapes: Array) -> void:
	if not game.dev.has(id) or game.dev[id].overlay == null:
		return
	var ov: DevOverlay = game.dev[id].overlay
	if ov.arrow_len > 0.0:
		var v: PackedVector3Array = DevOverlay.arrow_mesh(ov.arrow_from, ov.arrow_way, ov.arrow_len).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		_poly(shapes, cam, cell, [v[0], v[1], v[2], v[3]], DevOverlay.ARROW_HELD, Color(0, 0, 0, 0))
		_poly(shapes, cam, cell, [v[4], v[5], v[6]], DevOverlay.ARROW_HELD, Color(0, 0, 0, 0))
	var pts := ov.arc_points
	for k in pts.size():
		var p: Vector3 = pts[k]
		var d := 0.07
		var col := DevOverlay.END_COL if k == pts.size() - 1 else DevOverlay.ARC_COL
		_poly(shapes, cam, cell, [p + Vector3(-d, -d, 0), p + Vector3(d, -d, 0), p + Vector3(d, d, 0), p + Vector3(-d, d, 0)],
				col, Color(0.1, 0.2, 0.4, 0.8))


func _half_width(z: float) -> float:
	var cz := Rink.HALF_L - Rink.CORNER_R
	if absf(z) <= cz:
		return Rink.HALF_W
	var dz := absf(z) - cz
	return (Rink.HALF_W - Rink.CORNER_R) + sqrt(maxf(Rink.CORNER_R * Rink.CORNER_R - dz * dz, 0.0))


## A world point in front of the camera onto the cell (canvas units).
func _to_cell(cam: Camera3D, cell: Rect2, p: Vector3) -> Array:
	var vp := cam.get_viewport().get_visible_rect().size
	var q := cam.unproject_position(p) / vp * cell.size + cell.position
	return [snappedf(q.x, 0.1), snappedf(q.y, 0.1)]


## Clips a polygon (world points) to the space in front of the camera (Sutherland-Hodgman against its near plane).
func _clip(cam: Camera3D, pts: Array) -> Array:
	var inv := cam.global_transform.affine_inverse()
	var limit := -maxf(cam.near, 0.05) * 1.5
	var out := []
	var n := pts.size()
	for i in n:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % n]
		var za: float = (inv * a).z
		var zb: float = (inv * b).z
		var ina := za < limit
		var inb := zb < limit
		if ina:
			out.append(a)
		if ina != inb:
			out.append(a.lerp(b, (limit - za) / (zb - za)))
	return out


func _poly(shapes: Array, cam: Camera3D, cell: Rect2, pts: Array, fill: Color, edge: Color) -> void:
	var c := _clip(cam, pts)
	if c.size() < 3:
		return
	var pp := []
	for p in c:
		pp.append(_to_cell(cam, cell, p))
	shapes.append({"poly": pp, "fill": _col(fill), "edge": _col(edge)})


func _lines(shapes: Array, cam: Camera3D, cell: Rect2, pts: Array, col: Color, width: float) -> void:
	var inv := cam.global_transform.affine_inverse()
	var limit := -maxf(cam.near, 0.05) * 1.5
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var za: float = (inv * a).z
		var zb: float = (inv * b).z
		if za >= limit and zb >= limit:
			continue
		if za >= limit:
			a = a.lerp(b, (limit - za) / (zb - za))
		elif zb >= limit:
			b = a.lerp(b, (limit - za) / (zb - za))
		shapes.append({"seg": _to_cell(cam, cell, a) + _to_cell(cam, cell, b), "color": _col(col), "width": width})


# --- the 2D layout ---

func _rect(r: Rect2) -> Array:
	return [snappedf(r.position.x, 0.1), snappedf(r.position.y, 0.1), snappedf(r.size.x, 0.1), snappedf(r.size.y, 0.1)]


func _col(c: Color) -> Array:
	return [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001), snappedf(c.a, 0.001)]


func _box(sb: StyleBox) -> Dictionary:
	if sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null:
		# A painted piece stretched by 9-slice (#219): ui_shot.py stretches the same picture the same way.
		var t := sb as StyleBoxTexture
		return {"tex": t.texture.resource_path, "margins": [t.texture_margin_left, t.texture_margin_top,
				t.texture_margin_right, t.texture_margin_bottom], "mod": _col(t.modulate_color)}
	if not (sb is StyleBoxFlat):
		return {}
	var s := sb as StyleBoxFlat
	return {"fill": _col(s.bg_color if s.draw_center else Color(0, 0, 0, 0)), "border": _col(s.border_color),
			"width": s.border_width_top, "width_bottom": s.border_width_bottom, "radius": s.corner_radius_top_left,
			"glow": _col(s.shadow_color) if s.shadow_size > 0 else [], "glow_size": s.shadow_size}


## Depth first, in draw order. path: indices of the ancestors in `out` (for "is inside" questions).
func _walk(n: Node, layer: int, alpha: float, out: Array, path: Array, tint: Color = Color.WHITE) -> void:
	var my_path := path
	if n is CanvasItem:
		var ci := n as CanvasItem
		if not ci.visible:
			return
		alpha *= ci.modulate.a * ci.self_modulate.a
		tint *= Color(ci.modulate, 1.0)
	if n is Control:
		var c := n as Control
		var d := {"i": out.size(), "class": c.get_class(), "name": String(c.name), "layer": layer, "alpha": snappedf(alpha, 0.01),
				"rect": _rect(c.get_global_rect()), "path": path.duplicate(), "id": String(c.get_meta("id", ""))}
		var keep := false
		if c is SubViewportContainer:
			d["view"] = true
			keep = true
		elif c is Label:
			var l := c as Label
			if l.text != "":
				keep = true
				_text(d, l, l.text, l.get_theme_font("font"), l.get_theme_font_size("font_size"), l.get_theme_color("font_color"))
				d["halign"] = l.horizontal_alignment
				d["valign"] = l.vertical_alignment
				d["wrap"] = l.autowrap_mode != TextServer.AUTOWRAP_OFF
				d["clip"] = l.clip_text
				d["line_h"] = l.get_line_height()
				d["outline"] = l.get_theme_constant("outline_size")
				d["outline_color"] = _col(l.get_theme_color("font_outline_color"))
				d["tag"] = l.get_parent() is NameTags
		elif c is Button:
			var b := c as Button
			keep = true
			var st := "disabled" if b.disabled else ("pressed" if b.button_pressed else "normal")
			d["box"] = _box(b.get_theme_stylebox(st))
			if b.has_focus():
				d["focus"] = _box(b.get_theme_stylebox("focus"))
			if b.text != "":
				_text(d, b, b.text, b.get_theme_font("font"), b.get_theme_font_size("font_size"),
						b.get_theme_color("font_focus_color" if b.has_focus() else "font_color"))
				d["halign"] = b.alignment
				if b.alignment == HORIZONTAL_ALIGNMENT_LEFT:
					d["inset"] = b.get_theme_stylebox(st).get_margin(SIDE_LEFT)
				d["valign"] = VERTICAL_ALIGNMENT_CENTER
				d["lift"] = (b.get_theme_stylebox(st).get_margin(SIDE_BOTTOM) - b.get_theme_stylebox(st).get_margin(SIDE_TOP)) * 0.5
				d["pad"] = b.get_theme_stylebox(st).get_minimum_size().x
				d["outline"] = b.get_theme_constant("outline_size")
				d["outline_color"] = _col(b.get_theme_color("font_outline_color"))
				if b.icon != null:
					d["icon"] = b.icon.resource_path
		elif c is TextureRect and (c.has_meta("figure") or (c as TextureRect).texture != null):
			# A painted picture stretched over its place (the compendium's book, #286), or the compendium's 3D figure,
			# which ui_shot.py puts there from the --stage render.
			keep = true
			d["plain"] = true
			if c.has_meta("figure"):
				d["figure"] = true
			else:
				d["box"] = {"tex": (c as TextureRect).texture.resource_path, "margins": [0, 0, 0, 0], "mod": [1, 1, 1, 1]}
		elif c is PanelContainer or c is Panel:
			keep = true
			d["box"] = _box(c.get_theme_stylebox("panel"))
		elif c is ColorRect:
			keep = true
			d["box"] = {"fill": _col((c as ColorRect).color), "border": [0, 0, 0, 0], "width": 0, "radius": 0}
			d["plain"] = true
		elif c is ProgressBar:
			keep = true
			var pb := c as ProgressBar
			d["box"] = _box(pb.get_theme_stylebox("background"))
			d["bar"] = {"value": pb.value / maxf(pb.max_value, 0.0001), "fill": _box(pb.get_theme_stylebox("fill")).get("fill", [1, 1, 1, 1])}
		elif c is CrossHair:
			keep = true
			var shapes := []
			for s in (c as CrossHair).mock_shapes():
				var e := {"color": _col(s.color)}
				if s.has("rect"):
					var r: Rect2 = s.rect
					e["rect"] = _rect(Rect2(r.position + c.global_position, r.size))
					e["outline"] = s.get("outline", 0.0)
				elif s.has("line"):
					var a: Vector2 = s.line[0] + c.global_position
					var b2: Vector2 = s.line[1] + c.global_position
					e["line"] = [a.x, a.y, b2.x, b2.y]
					e["width"] = s.width
				else:
					continue
				shapes.append(e)
			d["shapes"] = shapes
		elif c is CooldownIcons or c is UiGlyph:
			keep = true
			var shapes2 := []
			var g := c.global_position
			for s in c.call("mock_shapes"):
				var pts := []
				for q: Vector2 in (s.poly if s.has("poly") else s.line):
					pts.append([snappedf(q.x + g.x, 0.1), snappedf(q.y + g.y, 0.1)])
				var e := {"color": _col(s.color)}
				if s.has("poly"):
					e["poly"] = pts
				else:
					e["pline"] = pts
					e["width"] = s.width
				shapes2.append(e)
			d["shapes"] = shapes2
		if keep:
			if tint != Color.WHITE:
				_dim(d, tint)
			out.append(d)
			my_path = path.duplicate()
			my_path.append(d.i)
	for ch in n.get_children():
		_walk(ch, layer, alpha, out, my_path, tint)


## What a darkened or coloured parent does to it (the camp's cards, #313).
func _dim(d: Dictionary, tint: Color) -> void:
	for pair in [[d, "color"], [d.get("box", {}), "fill"], [d.get("box", {}), "border"], [d.get("box", {}), "mod"]]:
		if (pair[0] as Dictionary).has(pair[1]):
			var c: Array = pair[0][pair[1]]
			pair[0][pair[1]] = [c[0] * tint.r, c[1] * tint.g, c[2] * tint.b, c[3]]


func _text(d: Dictionary, c: Control, text: String, font: Font, size: int, color: Color) -> void:
	d["text"] = text
	d["font"] = size
	d["serif"] = font is SystemFont
	d["face"] = font.resource_path if font is FontFile else ""   # a bundled font (#219): ui_shot.py draws with it
	if font is FontVariation:   # (the compendium's, #286)
		d["face"] = (font as FontVariation).base_font.resource_path
		d["weight"] = CompendiumArt.BODY_WEIGHT if not (font as FontVariation).variation_opentype.is_empty() else 0
		d["gap"] = (font as FontVariation).spacing_space
		d["bold"] = (font as FontVariation).variation_embolden
	d["color"] = _col(color)
	var one := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	d["text_w"] = snappedf(one.x, 0.1)
	d["text_h"] = snappedf(one.y, 0.1)
	if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		var wrapped := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, c.size.x, size)
		d["wrap_w"] = snappedf(minf(wrapped.x, c.size.x), 0.1)
		d["wrap_h"] = snappedf(wrapped.y, 0.1)


## Where the words themselves are inside a text node's rectangle.
func _ink(d: Dictionary) -> Rect2:
	var r := Rect2(d.rect[0], d.rect[1], d.rect[2], d.rect[3])
	var w: float = d.get("wrap_w", d.text_w)
	var h: float = d.get("wrap_h", d.text_h)
	var x := r.position.x
	var y := r.position.y
	match int(d.get("halign", 0)):
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (r.size.x - w) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += r.size.x - w
	match int(d.get("valign", 0)):
		VERTICAL_ALIGNMENT_CENTER:
			y += (r.size.y - h) * 0.5
		VERTICAL_ALIGNMENT_BOTTOM:
			y += r.size.y - h
	return Rect2(x, y, w, h)


## The layout's problems, as lines. top >= 0: only that layer is looked at (a menu covers the rest). Name tags float
## over the 3D picture: they're only checked for being on the screen... and not even that (they follow the skaters).
func _check(nodes: Array, view: Vector2, top: int) -> Array:
	var out := []
	var screen := Rect2(Vector2.ZERO, view).grow(1.0)
	var texts := []
	for d in nodes:
		if d.alpha < 0.05 or (top >= 0 and d.layer != top) or d.has("view") or d.has("shapes") or d.get("tag", false):
			continue
		var r := Rect2(d.rect[0], d.rect[1], d.rect[2], d.rect[3])
		var what := "%s '%s'" % [d["class"], String(d.get("text", d.name)).left(40)]
		if d.has("text"):
			var ink := _ink(d)
			if not screen.encloses(ink):
				out.append("off screen: %s at %s" % [what, ink])
			if not d.get("clip", false):
				var pad: float = d.get("pad", 0.0)
				if ink.size.x + pad > r.size.x + 1.5:
					out.append("text wider than its box: %s needs %.0f, has %.0f" % [what, ink.size.x + pad, r.size.x])
				if ink.size.y > r.size.y + 1.5:
					out.append("text taller than its box: %s needs %.0f, has %.0f" % [what, ink.size.y, r.size.y])
			elif d.text_w > r.size.x + 1.5:
				out.append("text cut off: %s needs %.0f, has %.0f" % [what, d.text_w, r.size.x])
			for k in range(d.path.size() - 1, -1, -1):
				var p: Dictionary = nodes[d.path[k]]
				if p.has("box") and not p.get("plain", false):
					var pr := Rect2(p.rect[0], p.rect[1], p.rect[2], p.rect[3]).grow(1.0)
					if not pr.encloses(ink):
						out.append("sticks out of its panel: %s %s, panel %s" % [what, ink, pr])
					break
			texts.append([d, ink.grow(-1.5)])
		elif d.has("box") and not d.get("plain", false) and not screen.encloses(r):
			out.append("off screen: %s at %s" % [what, r])
	for i in texts.size():
		for j in range(i + 1, texts.size()):
			var a: Dictionary = texts[i][0]
			var b: Dictionary = texts[j][0]
			if (texts[i][1] as Rect2).intersects(texts[j][1]):
				out.append("overlap: '%s' and '%s' (%s / %s)" % [String(a.get("text", "")).left(30), String(b.get("text", "")).left(30), texts[i][1], texts[j][1]])
	# Words over a crosshair or its bars.
	for d in nodes:
		if not d.has("shapes") or d.alpha < 0.05 or top >= 0:
			continue
		for s in d.shapes:
			var sr := Rect2()
			if s.has("poly") or s.has("pline"):   # the cooldown icons (#165): their own numbers and hints are on them
				var pts: Array = s.get("poly", s.get("pline"))
				sr = Rect2(Vector2(pts[0][0], pts[0][1]), Vector2.ZERO)
				for q in pts:
					sr = sr.expand(Vector2(q[0], q[1]))
			elif s.has("rect"):
				if s.get("outline", 0.0) > 0.0:
					continue
				sr = Rect2(s.rect[0], s.rect[1], s.rect[2], s.rect[3])
			else:
				sr = Rect2(Vector2(s.line[0], s.line[1]), Vector2.ZERO).expand(Vector2(s.line[2], s.line[3])).grow(1.0)
			for t in texts:
				if d.i in (t[0] as Dictionary).path:
					continue
				if (t[1] as Rect2).intersects(sr) and (t[0] as Dictionary).alpha > 0.05:
					out.append("overlap: text '%s' and a crosshair mark (%s / %s)" % [String(t[0].get("text", "")).left(30), t[1], sr])
	# Panels and buttons across each other (one inside the other is fine).
	var boxes := []
	for d in nodes:
		if d.alpha < 0.05 or (top >= 0 and d.layer != top) or not d.has("box") or d.get("plain", false) or d["class"] == "ProgressBar":
			continue
		boxes.append(d)
	for t in texts:
		var d: Dictionary = t[0]
		for bx in boxes:
			if bx.i in d.path or bx.i == d.i:
				continue
			var rb := Rect2(bx.rect[0], bx.rect[1], bx.rect[2], bx.rect[3])
			if (t[1] as Rect2).intersects(rb):
				out.append("overlap: text '%s' and %s '%s' (%s / %s)" % [String(d.get("text", "")).left(30), bx["class"], bx.get("text", bx.name), t[1], rb])
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			var a: Dictionary = boxes[i]
			var b: Dictionary = boxes[j]
			if a.i in b.path or b.i in a.path:
				continue
			var ra := Rect2(a.rect[0], a.rect[1], a.rect[2], a.rect[3]).grow(-1.0)
			var rb := Rect2(b.rect[0], b.rect[1], b.rect[2], b.rect[3]).grow(-1.0)
			if ra.intersects(rb):
				out.append("overlap: %s '%s' and %s '%s' (%s / %s)" % [a["class"], a.get("text", a.name), b["class"], b.get("text", b.name), ra, rb])
	return out
