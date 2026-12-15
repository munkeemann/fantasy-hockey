extends Node3D
## Frostbreak: the front menu, the join screen, then a match. The keyboard + mouse, and each gamepad, that joins
## controls one skater in third person (its own camera; the screen splits for several people); bots play the rest.
## The sim (Match, scripts/sim/) steps at a fixed 60 Hz in _physics_process with one Intent per skater (people's from
## Controls, bots' from Bot.think); the views follow it in _process, drawn from copies of the skaters interpolated
## between the last two ticks (so nothing judders on a 144 Hz screen, and the cameras glide with what's drawn).
##
## Screens: Mode says which. MENU is the front menu and what hangs off it (practice, settings); LOBBY the join screen;
## PAUSE and OVER have their own menus. Menus (scripts/view/menus.gd) draws them all and calls back in here
## (enter_lobby, start_practice, resume, ...). Settings (scripts/settings.gd) are read into the devices by
## apply_settings.
##
## The join screen (#114, the owner: "Let each player choose the team they're on, then after they hit A they get to go
## left or right to choose their class, then A to confirm, then scroll to A and hit Start to begin the game"): each
## team has three places. A device presses A / Space to join (on the side with fewer people), then walks its own
## steps: the team (left / right, or Q E / LB RB; A on), the class (left / right through every class in the sim's class
## data, shown on its card with its name, weight, race and line; A confirms), then down to the button row (START, ARENA,
## BACK; left / right along it, A presses, up or B back to the card). B goes back a step; from the team step it gives
## up the card. A side may hold any mix of classes, two the same too; bots take the places nobody holds, on the usual
## line-up's classes nobody there has (so with nobody joined it's Barbarian, Ranger, Rogue a side, Match.USUAL: #242). Each
## side's faction is a picker (its arrows, or up from a card to it and left / right; UiText.faction_ids()); the two
## sides are never the same faction, and with two factions a step swaps them (SWAP FACTIONS went). Start / Enter plays
## at once from any step.
## X / H switches the side a person shoots from, at any step (#44, the owner: "Let players choose if they want to be
## left or right handed in the pregame screen. And make the in game handedness reflect that."): their card says
## "Shoots: RIGHT" or "Shoots: LEFT", Settings keeps it for that device, and the match gives their skater that stick
## side (Match's hands).
## Until a person picks, they shoot their class's usual side (Match.class_hand: right).
## Practice has the same choice (a Shoots row, or X / H).
## Bots' classes (#200, the owner: "I want to be able to change the classes of bots on each team in addition to my
## own."): every BOT card, both sides, has < > arrows (the mouse) and a person's cursor reaches it: up from the button
## row onto the BOT cards (their own side's, else the other's), up / down along them, LB / RB (Q / E) to the other
## side's, left / right its class (UiText.classes(), no goalie). The picks are bot_picks, by place; lineups uses them.
##
## Views: the real ones when their scripts exist (scripts/view/skater_view.gd, rink_view.gd, puck_view.gd, made on
## their own branches; loaded by path so this runs without them), else StandIn's. The arena (#51) is Settings' "arena":
## the castle (rink_view.gd), the tavern (tavern_view.gd, a RinkView) or the elven galleries (elven_view.gd, #203); build_arena puts it up behind the menus, and a
## match is played in the one standing when it starts (a client: the host's, from LOBBY and START).
##
## Online (scripts/net/net.gd): one PC hosts and runs everything as above; a joined PC's devices are "net<peer>:<dev>"
## in its joined list (a cursor and a card each, like a local person's; Start is the host's) and their skaters get their
## intents from the network (Net.host_intent). A client mirrors the host's match (Net.client_advance) instead of
## stepping its own, and sends its people's intents (Net.send_intents); its join screen is the host's (net_lobby), its
## devices' presses go to the host.
##
## Command line (after --):  --bots      skip the menus and watch six bots (the broadcast camera)
##                           --quick     skip the menus: keyboard + mouse plays team 0's Ranger, bots the rest
##                           --practice  skip the menus into practice (keyboard + mouse, a Ranger)
##                           --shooting  skip the menus into practice's Shooting drill (keyboard + mouse, a Ranger)
##                           --checking  skip the menus into practice's Checking drill (#87: three dummies)
##                           --goalie    skip the menus into practice's Goalie drill (#103: you in goal, shots coming)
##                           --tips, --passing, --onetimers   skip the menus into practice's Tip-ins, Passing or
##                                       One-timers drill (#199: teammate dummies, scripts/sim/skill_drill.gd)
##                           --host, --join=ADDRESS, --port=N   host or join straight away (prints what Net does)
##                           --humans=N  N stand-in people on this PC ("fake0" ...: a camera each, a bot's play)
##                           --start-when=N  hosting: start once N people from other PCs have cards
##                           --length=S  matches of S seconds (this run's; a host's go to its clients)
##                           --quit-after=S  quit after S seconds
##                           --bot-classes=A,B,C/D,E,F  the bots' picks, by place, team 0's / team 1's ("auto": the
##                                       usual fill; #200, tools/net_check.py)
##                           --arena=castle|tavern|elven  this run's arena (Settings "arena", not saved; online the host's
##                                       goes to its clients)
##                           --net-test, --net-build=X, --net-proto=N, --leave-after=S, --net-goal-at=S, --bind=IP
##                                       (tools/net_check.py; see scripts/net/net.gd)
## F11 / Alt+Enter: full screen, anywhere.
##
## Goal replays (#89, the owner: "for goals, add a brief replay with slow mo near the end"): Replay (scripts/view/
## replay.gd) records what the views draw every tick; Replay.LEAD s into a goal's pause the views play the last few
## seconds before it back through a replay camera, slowing down as the puck goes in, while the sim waits in its GOAL
## phase (Match.goal_hold, set here on the PC that steps the match). Any button but pause skips it (offline, straight on
## to the faceoff; online only this PC's replay, the match keeps the host's time). Not in practice.

enum Mode { MENU, LOBBY, MATCH, PAUSE, OVER }

const ROLES := Match.USUAL     # the usual line-up (#242: the Barbarian, the Ranger, the Rogue)
const SKATER_VIEW := "res://scripts/view/skater_view.gd"
const RINK_VIEW := "res://scripts/view/rink_view.gd"
const ARENA_VIEWS := [RINK_VIEW, "res://scripts/view/tavern_view.gd", "res://scripts/view/elven_view.gd"]   # Settings "arena": 1 Castle, 2 Tavern (#51), 3 Elven (#203)
const PUCK_VIEW := "res://scripts/view/puck_view.gd"
const TELEPORT := 4.0          # m in one tick: a line-up, not skating (drawn there at once, not slid; a respawn too, #131)

var mode := Mode.MENU
var rink_view: Node3D          # the arena standing (build_arena)
var arena := 0                 # which one it is (Settings "arena": 1 Castle, 2 Tavern, 3 Elven; 0 before the first)
var host_arena := 1            # a client: the host's arena (its LOBBY and START)
var host_ice := 1              # a client: the host's ice (#185; Settings "ice", its LOBBY and START)
var cam: BroadcastCam
var split: SplitScreen
var hud: Hud
var menus: Menus
var audio: Audio               # the music, the crowd and the sound effects (scripts/audio.gd)
var replay: Replay             # the goal replay (#89): the recording and its camera
var puck_view: Node3D
var skater_views: Array[Node3D] = []
var m: Match
var controls := {}             # device name -> Controls
var joined: Array = []         # the join screen's people, in joining order: [{device, team, role (their class), tag,
                               # step ("team", "class" or "ready"; #114), btn (their cursor: -1 on their card, -2 on
                               # their side's faction picker, else on the button Menus.LOBBY_BUTTONS[btn]),
                               # hand (+1.0 shoots right, -1.0 left, 0.0 not picked: the card's usual side; #44)}]
var factions := ["realm", "greenskins"]   # team 0's, team 1's
var bot_picks := [["", "", ""], ["", "", ""]]   # #200: each side's three places, the class picked for a bot on it
                               # ("" not picked: the usual fill); a place a person holds keeps its pick for later
var players: Array = []        # everyone with a camera, in split-screen order: [{id, tag, device}]
var humans := {}               # skater id -> device
var tags := {}                 # skater id -> "P1".. for people
var practice := false          # the match on is practice: one person, the puck, both goalies, no clock
var practice_role := "ranger"
var fixed_alpha := -1.0        # tools stepping by hand: draw at this interpolation fraction, not the engine's
var ticks := 0                 # sim ticks stepped (smoke runs print it)
var frames := 0
var event_counts := {}         # event kind -> how many (smoke runs print them)
var falling := {}              # skater id -> its meter is past full, on its way down (from Skater.charge)
var _charge_was := {}
var _swallow := false          # a menu button was just used: drop the next tick's presses (the same Enter / Space / A)
var _t := 0.0
var _mouse_hold := false       # the window lost focus: leave the mouse alone until a click in the window
var _draw: Array[Skater] = []  # what the views are given: copies of the skaters, interpolated between ticks
var _draw_puck := Puck.new()
var _prev_pos: Array[Vector3] = []
var _prev_facing: Array[float] = []
var _prev_out: Array[bool] = []   # out of play (headless, exploded) last tick: a respawn is drawn at its dot at once (#131)
var _prev_puck := Vector3.ZERO
var _skater_props: Array[String] = []   # the Skater fields copied into the drawn ones
var _last_phase := -1
var _last_ot := false
var _log: PlayLog = null       # the play log of a match people play (none in test runs)
var _parked: Array[int] = []   # practice without the sim's own practice mode: the skaters kept off the ice
var drill: ShotDrill = null     # practice: the person's shots (their arcs), and in the Shooting drill the resets (#35)
var shot_arc: ShotArc = null    # practice: the arcs drawn
var tracks: SkateTracks = null   # #184: the skates' marks on the ice (a view only)
var dummies: DummyDrill = null  # practice's Checking drill (#87): the other team's three skaters as dummies
var gdrill: GoalieDrill = null  # practice's Goalie drill (#103): the person in goal, the other team's Ranger shooting
var sdrill: SkillDrill = null   # practice's Tip-ins, Passing and One-timers drills (#199): teammates as dummies
var net: Net                   # online play (scripts/net/net.gd): off unless hosting or joined
var match_people := {}         # skater id -> {device, tag, index (in joined), hand (as in joined)}: who plays the match
                               # on (Net's START)
var fake_humans := 0           # --humans=N: stand-in people on this PC (tools)
var _start_when := -1          # --start-when=N (a host, tools)
var _length := -1.0            # --length=S: this run's match length
var _quit_at := -1.0           # --quit-after=S, or a test run that's done (quit_soon)
var _run_t := 0.0              # seconds of ticks since the start
var _paused_note := -99.0      # a client: when it last said the host paused
var _goals_seen := 0           # the score's total at the last tick (a goal: it went up; #89)
var dev := {}                  # #169, Settings' Developer overlays on: skater id -> {overlay (DevOverlay; null in
                               # goal), console (DevConsole)} for each person on this PC (dev_build)
var _intents := {}             # skater id -> the person's last Intent (the pass arrow reads its left stick)
var _pass_was := {}            # skater id -> its pass meter last tick (the console's pass line)


## The flags the game was started with: after `--` (our tools and checks) or straight on the command line (play.bat
## passes them that way). --sandbox is play.bat's word for --practice.
static func flags() -> PackedStringArray:
	var out := PackedStringArray()
	for a in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		out.append("--practice" if a == "--sandbox" else a)
	return out


func _ready() -> void:
	Steady.begin()
	Settings.begin()
	_menu_keys()
	var args := flags()
	for a in args:
		if a.begins_with("--arena="):
			var pick := Settings.ARENA_NAMES.find(a.substr(8).capitalize()) + 1
			if pick < 1:
				push_warning("--arena: castle, tavern or elven, not \"%s\"" % a.substr(8))
			Settings.put("arena", maxi(pick, 1))   # this run's (never saved: runs with user args keep no file)
		elif a.begins_with("--ice="):
			var ice := Settings.ICE_KEYS.find(a.substr(6)) + 1
			if ice < 1:
				push_warning("--ice: %s, not \"%s\"" % ["|".join(Settings.ICE_KEYS), a.substr(6)])
			Settings.put("ice", maxi(ice, 1))     # (#185) this run's, as --arena
		elif a.begins_with("--bot-classes="):
			bot_picks = parse_bot_picks(a.substr(14))   # #200: this run's bot picks (tools/net_check.py)
	build_arena(_arena_wanted())
	cam = BroadcastCam.new()
	cam.name = "Broadcast"
	cam.cull_mask = DevOverlay.mask_for(-1)   # #169: nobody's Developer overlays
	add_child(cam)
	cam.make_current()
	puck_view = _make_view(PUCK_VIEW, StandIn.PuckStandIn)
	puck_view.name = "Puck"
	puck_view.visible = false
	add_child(puck_view)
	split = SplitScreen.new()
	split.name = "Split"
	add_child(split)
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	menus = Menus.new()
	menus.name = "Menus"
	menus.game = self
	add_child(menus)
	audio = Audio.new()
	audio.name = "Audio"
	audio.game = self
	add_child(audio)
	controls["kb1"] = Controls.new("kb1")
	for p in Input.get_connected_joypads():
		controls["pad%d" % p] = Controls.new("pad%d" % p)
	Input.joy_connection_changed.connect(_on_joy)
	for prop in Skater.new().get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			_skater_props.append(String(prop.name))
	replay = Replay.new()
	replay.name = "Replay"
	add_child(replay)
	replay.setup(_skater_props)
	replay.cam.cull_mask = DevOverlay.mask_for(-1)
	net = Net.new()
	net.name = "Net"
	net.game = self
	add_child(net)
	apply_settings()
	Settings.apply_display()
	var port := int(Settings.val("net_port"))
	var join_to := ""
	for a in args:
		if a.begins_with("--humans="):
			fake_humans = clampi(int(a.substr(9)), 0, 6)
		elif a.begins_with("--start-when="):
			_start_when = int(a.substr(13))
		elif a.begins_with("--length="):
			_length = float(a.substr(9))
		elif a == "--icing" or a == "--offside":
			Settings.put(a.substr(2), true)   # #107: this run's rule on (the Developer page's row; never saved)
		elif a.begins_with("--quit-after="):
			_quit_at = float(a.substr(13))
		elif a.begins_with("--port="):
			port = int(a.substr(7))
		elif a.begins_with("--join="):
			join_to = a.substr(7)
	net.verbose = "--host" in args or join_to != ""
	if "--host" in args:
		if host_game(port) != "":
			print("net: can't host: " + net.status)
		else:
			for k in fake_humans:
				join("fake%d" % k)
			_refresh_lobby()
	elif join_to != "":
		menus.show_screen("join")
		join_game(join_to, port)
	elif "--bots" in args:
		joined.clear()
		_start_match()
	elif "--quick" in args:
		joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "hand": Settings.hand("kb1")}]
		_start_match()
	elif "--shooting" in args:
		Settings.put("drill", 2)
		start_practice("kb1")
	elif "--checking" in args:
		Settings.put("drill", 3)
		start_practice("kb1")
	elif "--goalie" in args:
		Settings.put("drill", 4)
		start_practice("kb1", "goalie")
	elif "--tips" in args or "--passing" in args or "--onetimers" in args:
		Settings.put("drill", 5 if "--tips" in args else (6 if "--passing" in args else 7))
		start_practice("kb1")
	elif "--practice" in args:
		start_practice("kb1")
	else:
		enter_menu()


## WASD moves the focus in the menus like the arrows do, and A on any gamepad presses the button in focus (Godot's
## ui_accept has no gamepad button of its own: only Enter and Space). Once: the InputMap outlives this node.
## B is Controls' cancel (Game calls Menus.back), not ui_cancel.
func _menu_keys() -> void:
	for pair in [["ui_up", KEY_W], ["ui_down", KEY_S], ["ui_left", KEY_A], ["ui_right", KEY_D]]:
		var e := InputEventKey.new()
		e.physical_keycode = pair[1]
		if not InputMap.action_has_event(pair[0], e):
			InputMap.action_add_event(pair[0], e)
	var pad_a := InputEventJoypadButton.new()
	pad_a.button_index = JOY_BUTTON_A
	pad_a.device = -1   # every pad
	if not InputMap.action_has_event("ui_accept", pad_a):
		InputMap.action_add_event("ui_accept", pad_a)


## A view's script by path (the real one), else the stand-in class.
func _make_view(path: String, fallback) -> Node3D:
	if ResourceLoader.exists(path):
		var scr := load(path) as Script
		if scr != null and scr.can_instantiate():
			var v: Variant = scr.new()
			if v is Node3D:
				return v
	return fallback.new()


## The arena that should stand: a client's is the host's, everyone else's the setting.
func _arena_wanted() -> int:
	return host_arena if net != null and net.is_client() else int(Settings.val("arena"))


## The ice that should be down (#185): a client's is the host's, everyone else's the setting (1 Classic ... 4 Frozen lake).
func _ice_wanted() -> int:
	return host_ice if net != null and net.is_client() else int(Settings.val("ice"))


## Lays ice `i` (Settings "ice") on the arena standing, at once (a material swap: cheap enough for mid-match).
func apply_ice(i: int) -> void:
	var look: String = Settings.ICE_KEYS[clampi(i, 1, Settings.ICE_KEYS.size()) - 1]
	RinkView.ice_pick = look
	if rink_view != null and rink_view.has_method("set_ice"):
		rink_view.call("set_ice", look)


## Puts up arena `a` (Settings "arena": 1 Castle, 2 Tavern, 3 Elven; #51, #203) in place of the one standing, unless it's that one
## already. Another arena falls back to the castle while its script is missing.
func build_arena(a: int) -> void:
	a = clampi(a, 1, ARENA_VIEWS.size())
	if a == arena and rink_view != null:
		apply_ice(_ice_wanted())   # (#185: the arena stays; the ice may have changed, a client's to the host's)
		return
	RinkView.ice_pick = Settings.ICE_KEYS[clampi(_ice_wanted(), 1, Settings.ICE_KEYS.size()) - 1]   # (built with it)
	if rink_view != null:
		remove_child(rink_view)   # (out of the tree now: one WorldEnvironment, and the name is free)
		rink_view.queue_free()
	arena = a
	var path: String = ARENA_VIEWS[a - 1]
	rink_view = _make_view(path if ResourceLoader.exists(path) else RINK_VIEW, StandIn.RinkStandIn)
	rink_view.name = "Rink"
	add_child(rink_view)
	move_child(rink_view, 0)
	rink_view.call("build")
	if rink_view.has_method("set_wall_fade"):
		rink_view.call("set_wall_fade", true)    # the boards and glass thin out in front of a camera outside them


# --- settings ---

## Reads the settings into everything they steer (at the start, and after any change).
func apply_settings() -> void:
	for k in controls:
		var c := controls[k] as Controls
		c.sens = float(Settings.val("cam_sens"))
		c.invert_y = bool(Settings.val("invert_y"))
		c.l3_cam = bool(Settings.val("l3_puck_cam"))   # #109
		c.precise = float(Settings.val("precise_aim")) if int(Settings.val("shot_mode")) == 2 else 1.0
	var vol := float(Settings.val("master_vol"))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.0001)))
	AudioServer.set_bus_mute(0, vol <= 0.001)
	if audio != null:
		audio.apply_settings()   # music and effects volumes, the music option, the sound set


## Menus: a person changed this setting (it's saved already).
func setting_changed(key: String) -> void:
	apply_settings()
	if key == "dev_overlays":
		dev_build()   # #169: on or off mid-match (from the pause menu's settings)
	if hud != null:
		hud.settings_changed()   # (#109: practice's columns show L3 or "L3 off")
	if key == "display":
		Settings.apply_display()
	elif key == "ice":
		apply_ice(_ice_wanted())   # #185: at once, mid-match too (a client keeps the host's)
		if mode == Mode.LOBBY:
			_refresh_lobby()
	elif key == "arena":
		if m == null:
			build_arena(_arena_wanted())   # behind the menus now; a match on keeps its arena until the next
		if mode == Mode.LOBBY:
			_refresh_lobby()


func toggle_fullscreen() -> void:
	Settings.toggle_fullscreen()
	if menus.screen == "settings":
		menus.show_screen("settings")


## A menu button was used: the press that did it must not also count as this tick's Start / Join / shot.
func swallow() -> void:
	_swallow = true


func _on_joy(device: int, connected: bool) -> void:
	var key := "pad%d" % device
	if connected:
		controls[key] = Controls.new(key)
		apply_settings()
	else:
		controls.erase(key)
		for j in joined.duplicate():
			if j.device == key:
				joined.erase(j)
		if mode == Mode.LOBBY:
			_refresh_lobby()


# --- front menu ---

## The front menu (or another of its screens). Ends online play (hosting or joined).
func enter_menu(screen: String = "front") -> void:
	if net.online():
		joined.clear()   # the online join screen's people (other PCs', or the host's) stay with it
	if net.is_client():
		bot_picks = [["", "", ""], ["", "", ""]]   # #200: the host's picks stay with it too
	net.stop()
	_leave_match()
	build_arena(_arena_wanted())   # (back from a client's: this PC's own again)
	mode = Mode.MENU
	hud.show_mode("menu")
	menus.show_screen(screen)
	_update_mouse()


func quit_game() -> void:
	net.stop("The host closed the game.")
	get_tree().quit()


## Tools: quit secs from now (or sooner, if a quit is due already).
func quit_soon(secs: float) -> void:
	var at := _run_t + secs
	_quit_at = at if _quit_at < 0.0 else minf(_quit_at, at)


func in_lobby() -> bool:
	return mode == Mode.LOBBY


func in_pause() -> bool:
	return mode == Mode.PAUSE


# --- online (scripts/net/net.gd) ---

## The front menu's Host: open to other PCs on this port, then the join screen. "" when it's up, else what went wrong
## (shown on a notice).
func host_game(port: int = -1) -> String:
	var err := net.host(port if port > 0 else int(Settings.val("net_port")))
	if err != "":
		net.status = err
		menus.notice("CAN'T HOST", err)
		return err
	joined.clear()
	enter_lobby()
	return ""


## The join screen's Connect: starts joining (the join screen's status line follows it). "" or what went wrong.
func join_game(addr: String, port: int) -> String:
	var err := net.join(addr, port if port > 0 else int(Settings.val("net_port")))
	if err != "":
		net.status = err
		net.status_bad = true
	return err


## Net: joining failed (no answer, or the host refused): the join screen says why.
func net_failed(why: String) -> void:
	if mode == Mode.MENU:
		menus.show_screen("join")
	else:
		enter_menu("join")
	net.status = why
	net.status_bad = true


## Net: the connection to the host is gone (it left, or the line dropped): back to the front menu, saying so.
func net_lost(why: String) -> void:
	enter_menu()
	menus.notice("DISCONNECTED", why)


## Net (a client): the host's join screen as it is now: {joined, factions, arena}.
func net_lobby(d: Dictionary) -> void:
	joined = (d.get("joined", []) as Array).duplicate(true)
	for j in joined:
		# This PC's people: the side the host has them shooting from (they switched it) is kept here for next time.
		var mine := net.local_device(String(j.get("device", "")))
		if mine != "" and float(j.get("hand", 0.0)) != 0.0:
			Settings.set_hand(mine, float(j.hand))
	var f: Array = d.get("factions", factions)
	if f.size() == 2:
		factions = f.duplicate()
	bot_picks = parse_bot_picks(d.get("bots", []))   # #200: the host's bot picks
	host_arena = clampi(int(d.get("arena", 1)), 1, ARENA_VIEWS.size())   # #51: the host's arena stands here too
	host_ice = clampi(int(d.get("ice", 1)), 1, Settings.ICE_KEYS.size())  # #185: and its ice
	if mode != Mode.LOBBY:
		enter_lobby()
	else:
		build_arena(host_arena)
		_refresh_lobby()


## Net (a client): the host started a match: {n, lines, factions, arena, people, roster, tick, key}; state is its
## keyframe, decoded. The mirror is set up as the host's and the keyframe written into it, in the host's arena.
## The rules this PC would play a match by (#107): Settings' Developer page, or a run's --icing / --offside.
func rules_wanted() -> Dictionary:
	return {"icing": bool(Settings.val("icing")), "offside": bool(Settings.val("offside"))}


func net_start(d: Dictionary, state: Array) -> void:
	joined = (d.get("roster", []) as Array).duplicate(true)
	var f: Array = d.get("factions", factions)
	if f.size() == 2:
		factions = f.duplicate()
	bot_picks = parse_bot_picks(d.get("bots", []))   # #200 (the line-ups come in "lines": the match is the host's)
	host_arena = clampi(int(d.get("arena", 1)), 1, ARENA_VIEWS.size())   # (a host without arenas had the castle)
	host_ice = clampi(int(d.get("ice", 1)), 1, Settings.ICE_KEYS.size())  # #185
	var lines: Array = d.get("lines", [])
	if lines.size() != 2 or (lines[0] as Array).size() != 3 or (lines[1] as Array).size() != 3:
		lines = [ROLES.duplicate(), ROLES.duplicate()]
	# #107: the host's icing and offside rule the match (a host before them sent none: both off)
	_start_match(false, {"lines": lines, "people": d.get("people", {}), "rules": d.get("rules", {})})
	net.say("match %d built with hands %s" % [int(d.get("n", 0)), Net.hands_text(m)])   # (before the keyframe; tools)
	NetSnap.apply(m, state)
	_mark_prev()
	step_frame(0.0)


func refresh_lobby() -> void:
	if mode == Mode.LOBBY:
		_refresh_lobby()


## The join screen's line under a person's tag ("Gamepad 1", online "Online: Gamepad 1" ...).
func device_label(dev: String) -> String:
	return net.device_label(dev)


## What the join screen and the pause and final-score menus say about online play: {role: "" / "host" / "client",
## line, sub}.
func online_info() -> Dictionary:
	if net.is_host():
		var n := net.peer_count()
		return {"role": "host", "line": "HOSTING   %s" % Net.address_line(net.port),
				"sub": "%s.   Read your address out to whoever joins." % ("Nobody online yet" if n == 0
				else ("1 PC joined" if n == 1 else "%d PCs joined" % n))}
	if net.is_client():
		return {"role": "client", "line": "ONLINE   joined %s, port %d" % [net.address, net.port],
				"sub": "The host starts the match."}
	return {"role": ""}


## Practice alone: this device plays team 0's `role`, with the puck and both goalies, no clock.
func start_practice(dev: String, role: String = "ranger") -> void:
	practice_role = role if role in UiText.all_classes() else "ranger"   # any class (#115; a hidden one, #242, only from
                                                                  # tools: the practice screen has no card for it)
	var d := dev if controls.has(dev) else "kb1"
	var card := "goalie" if int(Settings.val("drill")) == 4 else practice_role   # #103: the Goalie drill puts you in goal
	joined = [{"device": d, "team": 0, "role": card, "tag": "P1", "hand": Settings.hand(d)}]
	_start_match(true)


func pause() -> void:
	if mode != Mode.MATCH:
		return
	mode = Mode.PAUSE
	hud.show_mode("pause")
	menus.update_online(online_info())
	menus.show_screen("pause")
	_update_mouse()


func resume() -> void:
	if mode != Mode.PAUSE:
		return
	mode = Mode.MATCH
	hud.show_mode("match")
	menus.show_screen("")
	_mouse_hold = false
	_update_mouse()


func rematch() -> void:
	_start_match(practice)


# --- join screen ---

func enter_lobby() -> void:
	_leave_match()
	build_arena(_arena_wanted())
	if practice:
		joined.clear()   # the practice player isn't waiting on the join screen
	practice = false
	if not net.is_client():
		for j in joined:
			j["btn"] = -1   # everyone's cursor back on their card
	mode = Mode.LOBBY
	hud.show_mode("lobby")
	menus.show_screen("lobby")
	net.lobby_entered()
	_refresh_lobby()
	_update_mouse()


## The join screen's Start: whoever pressed it joins first if nobody has. Online, only the host starts.
func lobby_start(dev: String) -> void:
	if net.is_client():
		return
	if joined.is_empty():
		join(dev if controls.has(dev) else "kb1")
	_start_match()


## A side's faction picker on the join screen (#114, the owner: "Realm and Greenskins should be changeable ... later
## we'll want to add more factions"): team `team`'s faction steps `dir` (+1 / -1) through UiText.faction_ids(), past
## the one the other side has (the two sides are never the same faction). With only two factions there is nothing to
## step to: the sides swap instead, which is what SWAP FACTIONS did (so that button went). A client's goes to the host.
func step_faction(team: int, dir: int, dev: String = "") -> void:
	if net.is_client():
		var d := dev if dev != "" else (menus.last_dev if controls.has(menus.last_dev) else "kb1")
		net.send_press(d, ["faction%d_%s" % [team, "next" if dir > 0 else "prev"]])
		return
	var list := UiText.faction_ids()
	var mine := String(factions[team])
	var other := String(factions[1 - team])
	var i := list.find(mine)
	var pick := ""
	for k in list.size():
		i = wrapi(i + (1 if dir >= 0 else -1), 0, list.size())
		if list[i] != other and list[i] != mine:
			pick = list[i]
			break
	if pick == "":
		factions = [factions[1], factions[0]]
	else:
		factions[team] = pick
	if mode == Mode.LOBBY:
		_refresh_lobby()


## The join screen's ARENA button (#51): the next arena, saved as the settings screen's change is, and put up behind
## the menus. A client's does nothing: the host picks.
func step_arena() -> void:
	if net.is_client():
		return
	if Settings.change("arena", Settings.stepped("arena", 1)):
		setting_changed("arena")


func _team_count(team: int, skip: Dictionary = {}) -> int:
	var n := 0
	for j in joined:
		if j.team == team and not is_same(j, skip):
			n += 1
	return n


## The joined person on this device, or {}.
func _person(dev: String) -> Dictionary:
	for j in joined:
		if j.device == dev:
			return j
	return {}


## Where a person is in the join screen's flow (#114): "team" (left / right picks the side, A goes on), "class" (left /
## right walks the classes, A confirms) or "ready" (down, or A, to START). An entry set by hand (tools, --quick) is
## ready.
static func step_of(j: Dictionary) -> String:
	return String(j.get("step", "ready"))


## The class a person on `team` starts on before they pick one: the first class of the usual line-up (ROLES) that no
## other person on that team has, else the first. Only a starting point: any mix is allowed (#114).
func _first_role(team: int, skip: Dictionary = {}) -> String:
	for r in ROLES:
		var taken := false
		for j in joined:
			if j.team == team and j.role == r and not is_same(j, skip):
				taken = true
		if not taken:
			return r
	return ROLES[0]


## A device joins (#114: A / Space): on the side with fewer people (team 0 on a tie), at the team step, taking the
## side's top BOT card on the class it shows (#200: so a picked bot's class, else the first one nobody there has).
## Three people a side at most.
func join(device: String) -> void:
	if not _person(device).is_empty():
		return
	var team := 0 if _team_count(0) <= _team_count(1) else 1
	if _team_count(team) >= 3:
		team = 1 - team
	if _team_count(team) >= 3:
		return
	var used := []
	for j in joined:
		used.append(j.tag)
	var tag := ""
	for n in range(1, 7):
		if not ("P%d" % n) in used:
			tag = "P%d" % n
			break
	joined.append({"device": device, "team": team, "role": _top_bot_role(team), "tag": tag, "btn": -1, "step": "team",
			"hand": saved_hand(device)})


## The side a device's person last picked to shoot from (#44): +1.0 right, -1.0 left, 0.0 never picked. This PC's
## devices: Settings; another PC's ("net<peer>:<dev>"): what that PC sent with its join (Net).
func saved_hand(dev: String) -> float:
	if dev.begins_with("net"):
		return net.remote_hand(dev)
	return Settings.hand(dev)


## The side a joined person shoots from: their pick, else their class's usual side (Match.class_hand: right).
static func hand_of(j: Dictionary) -> float:
	var h := float(j.get("hand", 0.0))
	if h != 0.0:
		return signf(h)
	return Match.class_hand(String(j.get("role", "")))


## X / H on the join screen (#44): the person switches to the other side from the one their card shows, kept for next
## time (this PC's devices in Settings; another PC keeps its own when the join screen comes back, Game.net_lobby).
func _switch_hand(me: Dictionary) -> void:
	me["hand"] = -hand_of(me)
	var dev := String(me.device)
	if dev.begins_with("net"):
		net.set_remote_hand(dev, float(me.hand))
	else:
		Settings.set_hand(dev, float(me.hand))


## The team step: the person moves to `team` (three people a side at most), taking its top BOT card on the class it
## shows (#200). False when it's the same side or full.
func _to_team(me: Dictionary, team: int) -> bool:
	if team == int(me.team) or _team_count(team, me) >= 3:
		return false
	var role := _top_bot_role(team)
	me.team = team
	me.role = role
	return true


## #200: the class a side's top BOT card shows (the card a person joining the side takes: they start on it, and the
## bots under it keep theirs; the place's pick is kept for when a bot plays it again). The first class nobody there
## has when the side has no bot card.
func _top_bot_role(team: int) -> String:
	for c in lineups().cards[team]:
		if c.j == null:
			return String(c.role)
	return _first_role(team)


## #200: the bots' picks from a command line or the host (--bot-classes=A,B,C/D,E,F; a list of two lists): any class
## (no goalie, no hidden class: #242), "" or "auto" for the usual fill.
static func parse_bot_picks(v: Variant) -> Array:
	var out := [["", "", ""], ["", "", ""]]
	var sides: Array = []
	if v is String:
		for part in String(v).split("/"):
			sides.append(Array(part.split(",")))
	elif v is Array:
		sides = v
	for t in mini(sides.size(), 2):
		if not (sides[t] is Array):
			continue
		var side: Array = sides[t]
		for k in mini(side.size(), 3):
			var r := String(side[k]).strip_edges()
			out[t][k] = r if r in UiText.classes() else ""
	return out


## #200: the bots' picks as text (logs): "auto,light,medium/ranger,light,heavy".
static func bot_picks_text(picks: Array) -> String:
	var sides := PackedStringArray()
	for side in picks:
		var names := PackedStringArray()
		for r in side:
			names.append(String(r) if String(r) != "" else "auto")
		sides.append(",".join(names))
	return "/".join(sides)


## #200: a BOT card's class steps (dir +1 / -1) through every class (UiText.classes(), no goalie), round and round: the
## bot on team `team`'s place `place` plays it (bot_picks). The side's other BOT cards are fixed on what they show, so
## a pick never moves another bot (until then they follow the usual fill as people change classes). A client's goes to
## the host as a press.
func step_bot(team: int, place: int, dir: int, dev: String = "") -> void:
	if team < 0 or team > 1 or place < 0 or place > 2:
		return
	if net.is_client():
		var d := dev if dev != "" else (menus.last_dev if controls.has(menus.last_dev) else "kb1")
		net.send_press(d, ["bot%d%d_%s" % [team, place, "next" if dir > 0 else "prev"]])
		return
	var role := ""
	var cards: Array = lineups().cards[team]
	for c in cards:
		if int(c.get("bot", -1)) == place:
			role = String(c.role)
	if role == "":
		return   # (a person holds that place)
	for c in cards:
		if int(c.get("bot", -1)) >= 0:
			bot_picks[team][int(c.bot)] = String(c.role)   # the side's other BOT cards stay as they show (no refill)
	var list := UiText.classes()
	var i := list.find(role)
	i = wrapi((i if i >= 0 else 0) + (1 if dir > 0 else -1), 0, list.size())
	bot_picks[team][place] = list[i]
	if mode == Mode.LOBBY:
		_refresh_lobby()


## #200: a person's cursor on a BOT card is btn BOT_CURSOR - (team * 3 + place); these read it back ([-1, -1] when
## the cursor is elsewhere).
const BOT_CURSOR := -10


static func bot_cursor(team: int, place: int) -> int:
	return BOT_CURSOR - (team * 3 + place)


static func bot_at(btn: int) -> Vector2i:
	if btn > BOT_CURSOR or btn < BOT_CURSOR - 5:
		return Vector2i(-1, -1)
	var i := BOT_CURSOR - btn
	return Vector2i(i / 3, i % 3)


## #200: the BOT place on `team` nearest place `k` (-1: the side has no bot card).
func _near_bot(team: int, k: int, lu: Dictionary = {}) -> int:
	var places: Array = (lu if not lu.is_empty() else lineups()).bots[team]
	var best := -1
	for p in places:
		if best < 0 or absi(int(p) - k) < absi(best - k):
			best = int(p)
	return best


## #200: a cursor on a BOT card that is no longer a bot's (someone took the place) moves to the nearest one on that
## side, else the other side's, else back to the person's own card.
func _fix_bot_cursors(lu: Dictionary) -> void:
	for j in joined:
		var at := bot_at(int(j.get("btn", -1)))
		if at.x < 0 or int(at.y) in (lu.bots[at.x] as Array):
			continue
		var k := _near_bot(at.x, at.y, lu)
		if k >= 0:
			j["btn"] = bot_cursor(at.x, k)
		else:
			k = _near_bot(1 - at.x, at.y, lu)
			j["btn"] = bot_cursor(1 - at.x, k) if k >= 0 else -1


## The class step: the next class (dir +1) or the one before (-1) in the class list (UiText.classes(), from the sim's
## class data), round and round. Two people on a side may pick the same class (#114).
func _step_class(me: Dictionary, dir: int) -> void:
	var list := UiText.picks()   # the classes, then the goalie (#103)
	var i := list.find(String(me.role))
	for k in list.size():
		i = wrapi((i if i >= 0 else 0) + dir, 0, list.size())
		if list[i] != "goalie" or _goalie_of(int(me.team), me).is_empty():
			break   # (the goalie only while nobody else on the side has it)
	me.role = list[i]


## #103: the person on `team` who picked the goalie (other than `skip`), or {}: one a side, the AI plays it otherwise.
func _goalie_of(team: int, skip: Dictionary = {}) -> Dictionary:
	for j in joined:
		if int(j.team) == team and String(j.role) == "goalie" and not is_same(j, skip):
			return j
	return {}


## Both teams' line-ups and who plays each place (#114: any mix of classes). Each side has three places: its people
## (in joining order) with the class they picked, and bots on the classes of the usual line-up (ROLES:
## Barbarian, Ranger, Rogue) that no person there has, first ones first, so with nobody joined it's the usual line-up. The
## match's line (skaters t * 3 + 0..2) is those places in the class list's order, people before bots on the same class:
## people on different classes play the places they always did. Returns {lines: [[3 roles] x2], people: [[joined entry
## or null] x3] x2, cards: [[{role, j}] x3] x2}; cards are the join screen's, people first (a person's card stays put
## while they walk the classes). #103: a person who picked the goalie plays it (goalies: [team 0's joined entry or
## null, team 1's]; null: the AI) and takes none of the three places; their card stays among the side's (cards: 3, or 4
## with a person in goal).
## #200: a side's people hold its first places (0, 1 ...), the bots the rest; a bot on place k plays bot_picks[t][k]
## when one was picked (not in practice), else the usual fill (the line-up's classes nobody there has, picked bots'
## included). A bot card's place is its "bot" (-1 on a person's); bots: [[the bots' places] x2].
func lineups() -> Dictionary:
	var lines := [[], []]
	var people := [[], []]
	var cards := [[], []]
	var goalies := [null, null]
	var bots := [[], []]
	var order := UiText.all_classes()
	for t in 2:
		var mine := []
		var shown := []   # (the side's people in joining order, the goalie too: their cards)
		for j in joined:
			if int(j.team) != t:
				continue
			if String(j.role) == "goalie" and goalies[t] == null:
				goalies[t] = j
				shown.append(j)
			elif String(j.role) != "goalie" and mine.size() < 3:
				mine.append(j)
				shown.append(j)
		var left := []
		for j in mine:
			left.append(String(j.role))
		var picked := []   # #200: the class each bot place was given, "" for the usual fill
		for k in range(mine.size(), 3):
			var pk := "" if practice else String(bot_picks[t][k])
			picked.append(pk)
			if pk != "":
				left.append(pk)
		var fill := []
		for r in ROLES:
			if r in left:
				left.erase(r)
			else:
				fill.append(r)
		var places := []
		for j in mine:
			places.append({"role": String(j.role), "j": j, "bot": -1})
		var f := 0
		for k in 3 - mine.size():
			var role := String(picked[k])
			if role == "":
				role = String(fill[f]) if f < fill.size() else String(ROLES[0])
				f += 1
			places.append({"role": role, "j": null, "bot": mine.size() + k})
			bots[t].append(mine.size() + k)
		cards[t] = []
		for j in shown:
			cards[t].append({"role": String(j.role), "j": j, "bot": -1})
		cards[t].append_array(places.slice(mine.size()))
		var keyed := []
		for k in places.size():
			var ci := order.find(String(places[k].role))
			keyed.append([(ci if ci >= 0 else 99) * 100 + (0 if places[k].j != null else 50) + k, places[k]])
		keyed.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
		for e in keyed:
			lines[t].append(String(e[1].role))
			people[t].append(e[1].j)
	return {"lines": lines, "people": people, "cards": cards, "goalies": goalies, "bots": bots}


## The join screen's presses, a batch per device (local devices from Controls, other PCs' from Net). The flow (#114,
## the owner: "Let each player choose the team they're on, then after they hit A they get to go left or right to choose
## their class, then A to confirm, then scroll to A and hit Start to begin the game"): A joins; team step: left / right
## (or Q E, LB RB) the side, A on; class step: left / right the class, A confirms; ready: down (or A) to the button
## row, on START. B goes back a step (from the team step it gives up the card; on the button row, back to the card).
## Up from the card goes to their side's faction picker (left / right steps it; down, A or B back to the card).
## Enter / Start starts at once from anywhere; X / H switches the hand at any step.
## #200: up from the button row goes onto the BOT cards (the bottom one of their side, else of the other side; a
## side full of people has none): left / right step that bot's class, up / down walk the side's BOT cards (up from the
## top one: their own card; down from the bottom one: back to the buttons), LB / RB (Q / E) jump to team 0's / team
## 1's, A back to the buttons, B back to their card.
func _lobby_input(presses: Dictionary) -> void:
	for dev in presses:
		var p: Array = presses[dev]
		if p.is_empty():
			continue
		for t in 2:
			for d in [["next", 1], ["prev", -1]]:
				if ("faction%d_%s" % [t, d[0]]) in p:
					step_faction(t, d[1], dev)   # a click on a faction's arrow (another PC's too)
				for k in 3:
					if ("bot%d%d_%s" % [t, k, d[0]]) in p:
						step_bot(t, k, d[1], dev)   # #200: a click on a BOT card's arrow (another PC's too)
		var me := _person(dev)
		if me.is_empty():
			if "back" in p or "cancel" in p:
				enter_menu()
				return
			if "join" in p:
				join(dev)
				var nj := _person(dev)
				if not nj.is_empty() and "left" in p:   # (one batch: joined, then the class before the first: the
					nj["step"] = "class"                  # goalie; net_check's goalie, #103)
					_step_class(nj, -1)
			elif "start" in p and joined.is_empty():
				join(dev)
				_start_match()
				return
			continue
		if "start" in p:
			_start_match()
			return
		if "hand" in p:
			_switch_hand(me)   # at any step, on the button row alike
		var btn := int(me.get("btn", -1))
		var back := "back" in p or "cancel" in p
		var at := bot_at(btn)
		if at.x >= 0:
			# #200: on a BOT card: left / right its class; up / down along the side's BOT cards; LB / RB the other side's.
			if "left" in p:
				step_bot(at.x, at.y, -1, dev)
			elif "right" in p:
				step_bot(at.x, at.y, 1, dev)
			var lu := lineups()
			var side: Array = lu.bots[at.x]
			var to_side := 0 if "team_prev" in p else (1 if "team_next" in p else -1)
			if to_side >= 0 and to_side != at.x and _near_bot(to_side, at.y, lu) >= 0:
				me["btn"] = bot_cursor(to_side, _near_bot(to_side, at.y, lu))
			elif "up" in p:
				me["btn"] = bot_cursor(at.x, at.y - 1) if (at.y - 1) in side else -1
			elif "down" in p:
				me["btn"] = bot_cursor(at.x, at.y + 1) if (at.y + 1) in side else 0
			elif "join" in p:
				me["btn"] = 0
			elif back:
				me["btn"] = -1
			continue
		if btn == -2:
			# On their side's faction picker: left / right step it; down, A or B back to the card.
			if "left" in p:
				step_faction(int(me.team), -1, dev)
			elif "right" in p:
				step_faction(int(me.team), 1, dev)
			if "down" in p or "join" in p or back:
				me["btn"] = -1
			continue
		if btn >= 0:
			# On the button row: left / right walk along it, A / Space presses the button (as a click would), up or
			# B goes back up to the card.
			if "left" in p:
				me["btn"] = maxi(btn - 1, 0)
			elif "right" in p:
				me["btn"] = mini(btn + 1, Menus.LOBBY_BUTTONS.size() - 1)
			if back:
				me["btn"] = -1
			elif "up" in p:
				me["btn"] = _bots_from_row(int(me.team))   # #200: up onto the BOT cards (else the card)
			elif "join" in p and String(dev).begins_with("net"):
				# Someone on another PC: START and ARENA are the host's, BACK gives up their card (it never leaves
				# the screen).
				if String(Menus.LOBBY_BUTTONS[int(me.btn)]) == "lobby_back":
					joined.erase(me)
			elif "join" in p:
				menus.press(Menus.LOBBY_BUTTONS[int(me.btn)])
				if mode != Mode.LOBBY:
					return   # started a match, or left the screen
			continue
		if "up" in p:
			me["btn"] = -2
			continue
		match step_of(me):
			"team":
				if "team_prev" in p or "left" in p:
					_to_team(me, 0)
				elif "team_next" in p or "right" in p:
					_to_team(me, 1)
				if "join" in p:
					me["step"] = "class"
				elif back:
					joined.erase(me)
			"class":
				if "left" in p:
					_step_class(me, -1)
				elif "right" in p:
					_step_class(me, 1)
				if "join" in p:
					me["step"] = "ready"
				elif back:
					me["step"] = "team"
			_:
				if "down" in p or "join" in p:
					me["btn"] = 0   # the button row, on START
				elif back:
					me["step"] = "class"
	_refresh_lobby()
	if _start_when > 0 and net.is_host():
		var remote := 0
		for j in joined:
			if String(j.device).begins_with("net"):
				remote += 1
		if remote >= _start_when:
			_start_when = -1
			_start_match()


## #200: where up from the button row goes: the bottom BOT card of the person's side, else the other side's, else
## their own card (-1).
func _bots_from_row(team: int) -> int:
	var lu := lineups()
	for t in [team, 1 - team]:
		var side: Array = lu.bots[t]
		if not side.is_empty():
			return bot_cursor(t, int(side[-1]))
	return -1


## A client's join screen: its own devices join, walk the steps and leave through the host (Start is the host's).
## Back without a card leaves the online game.
func _client_lobby_input(presses: Dictionary) -> void:
	for dev in presses:
		var p: Array = presses[dev]
		if p.is_empty():
			continue
		if ("back" in p or "cancel" in p) and _person(net.my_device(dev)).is_empty():
			enter_menu()
			return
		var send := []
		for x in p:
			if x in Net.LOBBY_PRESSES:
				send.append(x)
		if not send.is_empty():
			# Taking a card: the side this device's person picked last time goes with it (#44).
			net.send_press(dev, send, Settings.hand(dev) if "join" in send else 0.0)


func _refresh_lobby() -> void:
	var lu := lineups()
	if not net.is_client():
		_fix_bot_cursors(lu)   # (#200: a BOT card someone just took)
	var rows := []
	for t in 2:
		for place in lu.cards[t]:
			var j: Variant = place.j
			var on_bot := []   # #200: the people whose cursor is on this BOT card, [{tag, team}]
			if j == null:
				for q in joined:
					if int(q.get("btn", -1)) == bot_cursor(t, int(place.bot)):
						on_bot.append({"tag": q.tag, "team": int(q.team)})
			rows.append({"role": String(place.role), "tag": j.tag if j != null else "",
					"device": device_label(String(j.device)) if j != null else "",
					"here": j == null or int(j.get("btn", -1)) == -1, "step": step_of(j) if j != null else "",
					"hand": hand_of(j) if j != null else Match.class_hand(String(place.role)), "key": _hand_key(j),
					"bot": int(place.get("bot", -1)), "cursors": on_bot})
		for k in 4 - lu.cards[t].size():
			rows.append({"hidden": true, "role": "heavy", "tag": ""})   # (#103: the 4th card shows a person in goal)
	# Each person's cursor on the button row: [{tag, team}] per button, in Menus.LOBBY_BUTTONS order; and on each side's
	# faction picker.
	var marks := []
	for i in Menus.LOBBY_BUTTONS.size():
		marks.append([])
	var picker_marks := [[], []]
	for j in joined:
		var b := int(j.get("btn", -1))
		if b >= 0 and b < marks.size():
			marks[b].append({"tag": j.tag, "team": int(j.team)})
		elif b == -2:
			picker_marks[int(j.team)].append({"tag": j.tag, "team": int(j.team)})
	var pads := 0
	for k in controls:
		if k.begins_with("pad"):
			pads += 1
	menus.update_online(online_info())   # first: the join screen's hint depends on it
	menus.update_lobby(rows, factions, pads, marks, picker_marks)
	menus.update_arena(_arena_wanted(), net.is_client())
	net.lobby_changed()


## The button a joined person switches their hand with, for their card: "H" (keyboard), "X" (a gamepad), "" (a bot, a
## stand-in). Another PC's devices by their own name.
static func _hand_key(j: Variant) -> String:
	if j == null:
		return ""
	var dev := String((j as Dictionary).device)
	if dev.begins_with("net"):
		dev = dev.get_slice(":", 1)
	return "H" if dev == "kb1" else ("X" if dev.begins_with("pad") else "")

# --- input ---

func _kb_playing() -> bool:
	return "kb1" in humans.values()


## The mouse is captured (hidden, turning the camera) only in a running match that keyboard + mouse plays in, and
## only while the window has focus; after the window loses it, a click in the window takes it back.
func _update_mouse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := mode == Mode.MATCH and _kb_playing() and not _mouse_hold
	var mm := Input.MOUSE_MODE_CAPTURED if want else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mm:
		Input.mouse_mode = mm
		(controls["kb1"] as Controls).reset_look()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_F11 or ((k == KEY_ENTER or k == KEY_KP_ENTER) and (event as InputEventKey).alt_pressed):
			toggle_fullscreen()
			swallow()   # Alt+Enter is not Start
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion:
		if mode == Mode.MATCH and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			(controls["kb1"] as Controls).add_mouse((event as InputEventMouseMotion).screen_relative)
	elif event is InputEventMouseButton and event.pressed:
		if mode == Mode.MATCH and _kb_playing() and _mouse_hold:
			_mouse_hold = false
			_update_mouse()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_mouse_hold = true
		_update_mouse()


# --- match ---

## Takes the match off the screen.
func _leave_match() -> void:
	_close_log()
	_end_replay()
	replay.reset()
	m = null
	for v in skater_views:
		v.queue_free()
	skater_views.clear()
	puck_view.visible = false
	dev_clear()
	_intents.clear()
	_pass_was.clear()
	split.clear()
	players.clear()
	humans.clear()
	tags.clear()
	_parked.clear()
	falling.clear()
	_charge_was.clear()
	drill = null
	dummies = null
	gdrill = null
	sdrill = null
	if shot_arc != null:
		shot_arc.queue_free()
		shot_arc = null
	if tracks != null:
		tracks.queue_free()
		tracks = null
	hud.drill_text = ""


## A match from the join screen's people (or practice: the one person, alone). setup: a client's match, the host's
## {lines, people} (net_start). Online, a skater someone plays on another PC gets no camera here.
func _start_match(p_practice: bool = false, setup: Dictionary = {}) -> void:
	_leave_match()
	build_arena(_arena_wanted())   # #51: the setting's (a client: the host's, from START)
	practice = p_practice
	var lines: Array
	match_people = {}
	if setup.is_empty():
		var lu := lineups()
		lines = lu.lines
		for t in 2:
			for slot in 3:
				var j: Variant = lu.people[t][slot]
				if j != null:
					# #114: the side they shoot from as their card shows it (their pick, else their class's usual
					# side), so every PC builds the same skaters whatever the mix of classes
					match_people[t * 3 + slot] = {"device": String(j.device), "tag": String(j.tag),
							"index": joined.find(j), "hand": hand_of(j)}
			var gj: Variant = lu.goalies[t]
			if gj != null:   # #103: a person in goal (skater 6 + team)
				match_people[6 + t] = {"device": String(gj.device), "tag": String(gj.tag), "index": joined.find(gj),
						"hand": 0.0}
	else:
		lines = setup.lines
		var ppl: Dictionary = setup.get("people", {})
		for id in ppl:
			var e: Dictionary = ppl[id]
			if int(id) >= 0 and int(id) < 8:   # (6, 7: the goalies, #103)
				match_people[int(id)] = {"device": String(e.get("device", "")), "tag": String(e.get("tag", "")),
						"index": int(e.get("index", 0)), "hand": float(e.get("hand", 0.0))}
	var person := {}
	var hands := {}   # #44: the people who picked a side shoot from it; the rest (bots too) their card's usual side
	for id in match_people:
		person[id] = match_people[id].index
		if float(match_people[id].hand) != 0.0:
			hands[id] = signf(float(match_people[id].hand))
	m = Match.new(lines, factions.duplicate(), person, 1, hands)
	if _length > 0.0 and not practice and not net.is_client():
		m.clock = _length
	if not practice:
		# #107: icing and offside from the Developer page (a client: the host's, from START); practice ignores both
		var rules: Dictionary = setup.get("rules", {}) if setup.has("lines") else rules_wanted()
		m.icing = bool(rules.get("icing", false))
		m.offside = bool(rules.get("offside", false))
	net.before_match()
	for id in match_people:
		var e: Dictionary = match_people[id]
		tags[id] = e.tag
		var dev := net.local_device(e.device)
		if dev == "":
			net.remote_player(id, e.device)   # another PC plays it
			continue
		humans[id] = dev
		players.append({"id": id, "tag": e.tag, "device": dev})
	players.sort_custom(func(x, y): return int(String(x.tag).substr(1)) < int(String(y.tag).substr(1)))
	if practice:
		if "practice" in m:
			m.set("practice", true)   # the sim's own practice mode: no clock
		var mine := -1   # the Checking drill (#87): the other team's skaters stay on the ice as dummies
		if int(Settings.val("drill")) == 3 and not players.is_empty():
			dummies = DummyDrill.new(int(players[0].id))
			mine = m.skaters[dummies.who].team
		if not players.is_empty() and m.skaters[int(players[0].id)].is_goalie():
			gdrill = GoalieDrill.new(int(players[0].id))   # #103: the person in goal, the other team's Ranger shooting
			gdrill.begin(m)
		elif int(Settings.val("drill")) >= 5 and not players.is_empty():
			# #199: Tip-ins, Passing, One-timers; the person's teammates are the dummies
			sdrill = SkillDrill.new(int(Settings.val("drill")) - 5, int(players[0].id))
			sdrill.begin(m)
		for s in m.skaters:
			if gdrill != null and s.id == gdrill.shooter:
				continue
			if sdrill != null and sdrill.is_dummy(s.id):
				continue
			if not s.is_goalie() and not humans.has(s.id) and not (mine >= 0 and s.team != mine):
				_parked.append(s.id)   # kept off the ice by hand (_hold_practice)
	if practice and not players.is_empty() and gdrill == null:
		# #35: every practice follows the person's shots and draws their arcs; the Shooting drill also puts them on
		# the spot between the dots, and back there after each shot.
		drill = ShotDrill.new(int(players[0].id), int(Settings.val("drill")) == 2)
		drill.begin(m)
		if dummies != null:
			dummies.begin(m)   # the dummies in their places, the person with the puck behind centre ice
		shot_arc = ShotArc.new()
		shot_arc.name = "ShotArc"
		add_child(shot_arc)
	_hold_practice()
	if not net.is_client():
		var logged := humans.duplicate()
		logged.merge(net.remote_people())
		_log = PlayLog.open(m, logged, practice)   # (a client's people are in the host's log)
	# The views: a skater view per skater (goalies too), the puck.
	for s in m.skaters:
		var v := _make_view(SKATER_VIEW, StandIn.SkaterStandIn)
		v.name = "Skater%d" % s.id
		add_child(v)
		v.call("setup", s.look, s.team, UiTheme.team_3d(s.team))
		v.visible = not s.id in _parked
		skater_views.append(v)
	puck_view.visible = true
	tracks = SkateTracks.new()   # #184 (the arena's ice is at y = 0 in both arenas)
	add_child(tracks)
	_draw.clear()
	_prev_pos.clear()
	_prev_facing.clear()
	_prev_out.clear()
	for s in m.skaters:
		_draw.append(Skater.new())
		_prev_pos.append(s.pos)
		_prev_facing.append(s.facing)
		_prev_out.append(s.out_of_play())
	_prev_puck = m.puck.pos
	_last_phase = -1
	_last_ot = false
	_goals_seen = 0
	var tag_texts := {}
	for s in m.skaters:
		if not s.is_goalie() and not s.id in _parked:
			tag_texts[s.id] = tags.get(s.id, UiText.class_name_of(s.role).capitalize())
			if dummies != null and dummies.is_dummy(s.id):
				tag_texts[s.id] = "Dummy"
			if sdrill != null and sdrill.is_dummy(s.id):
				tag_texts[s.id] = sdrill.tag_of(s.id)
	split.setup(m, players, cam, tag_texts)
	if sdrill != null:
		for id in sdrill.ids:
			split.set_tag(int(id), sdrill.tag_of(int(id)), int(id) == sdrill.target)   # #199: the target's in gold
	dev_build()   # #169: the Developer overlays, when Settings has them on
	_mouse_hold = false
	mode = Mode.MATCH
	hud.show_mode("match")
	hud.begin(m.factions, practice, String(players[0].device) if not players.is_empty() else "kb1",
			m.skaters[int(players[0].id)].ability() if not players.is_empty() else "",
			not players.is_empty() and m.skaters[int(players[0].id)].is_goalie(),
			["One-timer (hold, no puck)"] if sdrill != null and sdrill.mode != SkillDrill.Mode.PASSING else [])
	menus.set_goalie_controls(not players.is_empty() and m.skaters[int(players[0].id)].is_goalie())
	menus.show_screen("")
	if practice:
		var shooting := drill != null and drill.resets
		if gdrill != null:
			hud.drill_text = gdrill.text()
			hud.banner("GOALIE", UiTheme.GOLD, "Shots from all over: stop them", UiTheme.TEXT, 2.2)
		elif dummies != null:
			hud.drill_text = "CHECKING"   # the HUD names the drill where the clock is (#87)
			hud.banner("CHECKING", UiTheme.GOLD, "Dummies: on the boards, skating laps, at centre ice", UiTheme.TEXT, 2.2)
		elif sdrill != null:
			hud.drill_text = sdrill.text()
			hud.banner(String(SkillDrill.NAMES[sdrill.mode]).to_upper(), UiTheme.GOLD, ["Blade on the point shot: tip it in",
					"Pass to the one marked TARGET", "Hold LT as the pass comes: one-time it"][sdrill.mode], UiTheme.TEXT, 2.2)
		else:
			hud.banner("SHOOTING" if shooting else "PRACTICE", UiTheme.GOLD, "Shoot from the spot: you're back on it after each shot"
					if shooting else "", UiTheme.TEXT, 2.2 if shooting else 1.6)
	_update_mouse()
	step_frame(0.0)
	net.match_started()


## Practice: the other skaters are kept off the ice by hand (the sim has no bench yet): each tick they're put back in
## the far corners behind the nets, standing still, unable to take the puck, and their views are hidden. (Without
## the sim's own practice mode the clock is held full too.)
func _hold_practice() -> void:
	if not practice or m == null:
		return
	if not "practice" in m:
		m.clock = Match.LENGTH
	for k in _parked.size():
		var s := m.skaters[_parked[k]]
		var sx := 1.0 if k % 2 == 0 else -1.0
		var sz := 1.0 if (k / 2) % 2 == 0 else -1.0
		if drill != null and drill.resets:
			sz = -Rink.attack_sign(m.skaters[drill.who].team)   # the Shooting drill: all at the far end, out of the way
		s.pos = Vector3(sx * 9.0, 0.0, sz * 27.0) * Rink.SCALE   # in the corners, wherever the rink's size puts them (#56)
		s.vel = Vector3.ZERO
		if "no_pick" in s:
			s.set("no_pick", 1.0)


func _physics_process(dt: float) -> void:
	step_tick(dt)


## One simulation tick: the network, devices, menus, intents, the match.
func step_tick(dt: float) -> void:
	_run_t += dt
	if _quit_at > 0.0 and _run_t >= _quit_at:
		_quit_at = -1.0
		get_tree().quit()
		return
	net.begin_tick(dt)
	# #85: in practice the pad's Back (Select) is the puck back, not pause (Start and Esc still pause); elsewhere both.
	var back_pauses := not (practice and m != null and (mode == Mode.MATCH or mode == Mode.PAUSE))
	var presses := {}
	for dev in controls:
		(controls[dev] as Controls).back_pauses = back_pauses
		presses[dev] = (controls[dev] as Controls).presses()
	if _swallow:
		# A menu button was just used (by the same Enter, Space, A or click): those presses are spent, and what's
		# held stays ignored until it's let go.
		_swallow = false
		for dev in presses:
			presses[dev] = [] as Array[String]
			(controls[dev] as Controls).hold_off()
	match mode:
		Mode.MENU:
			for dev in presses:
				if "back" in presses[dev] or "cancel" in presses[dev]:
					menus.back()
					return
				if "hand" in presses[dev] and menus.screen == "practice":
					menus.switch_practice_hand(dev)   # X / H: the side this person shoots from (#44)
		Mode.LOBBY:
			if net.is_client():
				_client_lobby_input(presses)
			else:
				presses.merge(net.take_presses())   # hosting: other PCs' devices ("net<peer>:<dev>"; never Start)
				_lobby_input(presses)
		Mode.MATCH:
			for dev in presses:
				if "pause" in presses[dev] and (dev == "kb1" or humans.values().has(dev) or humans.is_empty()):
					pause()
					return
			if replay.active and _skip_pressed(presses):
				_end_replay(true)
			_play_tick(dt, presses)
		Mode.PAUSE:
			if net.is_client() and m != null:
				_client_tick(dt, {}, true)   # the match goes on at the host (its bots play this PC's skaters meanwhile)
				if mode != Mode.PAUSE:
					return
			for dev in presses:
				var p: Array = presses[dev]
				if menus.screen != "pause":
					# Settings, opened from pause: back goes to the pause menu.
					if "back" in p or "cancel" in p:
						menus.back()
						return
				elif "pause" in p or "cancel" in p:
					resume()
					return
		Mode.OVER:
			if net.is_client():
				# The host picks a rematch or a new line-up; Back here leaves.
				for dev in presses:
					if "back" in presses[dev] or "cancel" in presses[dev]:
						enter_menu()
						return
				return
			for dev in presses:
				if "start" in presses[dev]:
					rematch()
					return
				if "back" in presses[dev] or "cancel" in presses[dev]:
					if net.is_host():
						enter_lobby()   # hosting: everyone back to the join screen, still connected
					else:
						enter_menu()
					return


func _play_tick(dt: float, presses: Dictionary) -> void:
	if net.is_client():
		_client_tick(dt, presses, false)
		return
	var intents: Array = []
	for s in m.skaters:
		var it: Intent
		if humans.has(s.id):
			it = _person_intent(s.id, presses)
		elif practice:
			it = Intent.new()
		else:
			it = net.host_intent(s.id)   # hosting: the skaters (and goalies, #103) other PCs play (null: a bot plays it
			if it == null:               # for now; a goalie the AI, Goalie.step, from an intent without aim)
				it = Intent.new() if s.is_goalie() else Bot.think(m, s.id)
		intents.append(it)
	_mark_prev()
	_hold_practice()
	if drill != null:
		drill.before_step(m, intents)
	if dummies != null:
		dummies.before_step(m, intents)   # the dummies only skate: to their places, or the lap (#87)
	if gdrill != null:
		gdrill.before_step(m, intents)    # the shooter (#103)
	if sdrill != null:
		sdrill.before_step(m, intents)    # the teammate dummies (#199)
	m.step(intents, dt)
	if dummies != null:
		dummies.after_step(m, dt)
	if _log:
		_log.tick(m, intents)
	_hold_practice()
	if drill != null:
		_drill_tick(dt)
	if gdrill != null:
		_goalie_drill_tick(dt)
	if sdrill != null:
		_skill_drill_tick(dt)
	net.host_step(m.events)   # hosting: the snapshot and these events to every PC
	_after_tick(dt, m.events)


## Practice's shots after a tick (#35): how the last one ended, the count on the HUD, and after a reset to the spot
## the cameras behind the shooter (nothing drawn sliding there from where everyone was).
func _drill_tick(dt: float) -> void:
	var was := drill.state
	var resets := drill.reset_count
	drill.after_step(m, dt)
	if drill.resets:
		hud.drill_text = "%d SHOT%s" % [drill.shots, "" if drill.shots == 1 else "S"]
	if was == ShotDrill.State.FLYING and drill.state != ShotDrill.State.FLYING and drill.result in ["wide", "short"]:
		hud.toast("WIDE" if drill.result == "wide" else "SHORT", UiTheme.TEXT, 0.8)
	if drill.reset_count != resets:
		split.reset_behind(m)
		_mark_prev()


## Practice's Goalie drill after a tick (#103): the count on the HUD, and how each shot ended.
func _goalie_drill_tick(dt: float) -> void:
	var before := gdrill.saves + gdrill.goals + gdrill.wide
	gdrill.after_step(m, dt)
	hud.drill_text = gdrill.text()
	if gdrill.saves + gdrill.goals + gdrill.wide != before:
		match gdrill.result:
			"save":
				hud.toast("SAVE", UiTheme.GOLD, 0.8)
			"goal":
				hud.toast("GOAL", UiTheme.EMBER, 0.8)
			_:
				hud.toast("WIDE", UiTheme.TEXT, 0.8)


## Practice's Tip-ins, Passing and One-timers drills after a tick (#199): the count on the HUD, a cue as a shot or feed
## winds up, a toast as each rep ends, the target's name tag; a new rep's dummies drawn where they now stand.
func _skill_drill_tick(dt: float) -> void:
	var reps := sdrill.reps
	var ended := sdrill.ended
	var aim := sdrill.target
	sdrill.after_step(m, dt)
	hud.drill_text = sdrill.text()
	if sdrill.ended != ended:
		var to: Array = sdrill.toast()
		hud.toast(String(to[0]), UiTheme.GOLD if to[1] == "good" else (UiTheme.FROST if to[1] == "saved" else UiTheme.TEXT),
				1.0)
	elif sdrill.reps != reps and sdrill.cue() != "":
		hud.toast(sdrill.cue(), UiTheme.DIM, SkillDrill.WINDUP)
	if sdrill.target != aim:
		for id in sdrill.ids:
			split.set_tag(int(id), sdrill.tag_of(int(id)), int(id) == sdrill.target)
	if sdrill.reps != reps:
		_mark_prev()   # (the dummies were put on new spots: drawn there, not sliding from the old ones)


## A person's intent on this PC: their device and camera (a --humans stand-in: a bot's; in goal, the AI's, #103).
func _person_intent(id: int, presses: Dictionary) -> Intent:
	var dev: String = humans[id]
	if dev.begins_with("fake"):
		# A stand-in plays a bot's game (in goal the AI's; a net_check stand-in goalie plays as a person standing still,
		# #103, its camera's aim ray making it one).
		if not m.skaters[id].is_goalie():
			return Bot.think(m, id)
		var gi := Intent.new()
		var gpc: PlayerCam = split.cams.get(id)
		if net.test_goalie and gpc != null:
			gi.aim = gpc.aim_dir()
			gi.aim_from = gpc.aim_from()
		return gi
	var it := Intent.new()
	var c: Controls = controls.get(dev)
	var pc: PlayerCam = split.cams.get(id)
	if c != null:
		c.goalie = m.skaters[id].is_goalie()   # #103: the goalie's controls
		var pr: Array[String] = []
		if presses.has(dev):
			pr = presses[dev]
		if pc != null and not c.goalie:
			_camera_presses(id, pc, pr)
		var axes := pc.ground_axes() if pc != null else cam.ground_axes()
		c.fill(it, pr, axes[0], axes[1])
	it.easy_pass = bool(Settings.val("easy_pass"))   # #212: this PC's Developer setting, carried with the intent
	if pc != null:
		# The aim: exactly the ray through the crosshair. No aim help of any kind.
		it.aim = pc.aim_dir()
		it.aim_from = pc.aim_from()
	_intents[id] = it   # (#169: the pass arrow)
	return it


## Where everything is before this tick moves it (the views draw from there to the new spots).
func _mark_prev() -> void:
	for s in m.skaters:
		_prev_pos[s.id] = s.pos
		_prev_facing[s.id] = s.facing
		_prev_out[s.id] = s.out_of_play()
	_prev_puck = m.puck.pos


## After a tick of the match (stepped here, or a client's next host tick): its events to the HUD and the sounds, the
## meters, the faceoff cameras, overtime, the final score.
func _after_tick(dt: float, evs: Array) -> void:
	ticks += 1
	for e in evs:
		_on_event(e)
		audio.event(e)
	_dev_events(evs)   # #169 (before _track_charge: the meters as they were let go)
	audio.tick(dt)
	_track_charge()
	_replay_tick()
	if m.phase != _last_phase:
		if m.phase == Match.Phase.FACEOFF:
			split.reset_behind(m)
		_last_phase = m.phase
	if m.overtime and not _last_ot and not practice:
		hud.banner("OVERTIME", UiTheme.GOLD, "Next goal wins", UiTheme.TEXT, 2.6)
	_last_ot = m.overtime
	if m.phase == Match.Phase.OVER and not practice and mode == Mode.MATCH:
		_show_over()


## The goal replay after a tick (#89): record it; a goal (the score went up) marks it, and on the PC that steps the
## match makes the pause long enough for the replay; Replay.LEAD s into the pause the replay starts; it ends with the
## pause (the faceoff line-up, the final score) if it hasn't already. Never in practice.
func _replay_tick() -> void:
	var goals: int = m.score[0] + m.score[1]
	var scored := goals > _goals_seen
	_goals_seen = goals
	if practice:
		return
	replay.record(m)
	if scored and m.phase == Match.Phase.GOAL:
		replay.mark_goal()
		if not net.is_client():
			m.goal_hold = Replay.hold()
	if m.phase != Match.Phase.GOAL:
		if replay.active:
			_end_replay()
		replay.pending = false
	elif replay.pending and mode == Mode.MATCH and m.phase_t >= Replay.LEAD and replay.ready_to_start():
		_start_replay()


func _start_replay() -> void:
	replay.start()
	replay.pose(_draw, _draw_puck)
	replay.place_cam(_draw_puck.pos, 0.0)
	split.show_replay(replay.cam)
	hud.show_replay(true)
	audio.replay_quiet = true
	if net.test:
		net.say("test: replay start at %.2f s into the goal's pause, score %d-%d, hold %.2f" % [m.phase_t, m.score[0],
				m.score[1], Replay.hold()])


## The replay is over (its end, the pause's end, leaving the match), or skipped: then, offline, the faceoff comes
## Replay.TAIL s from now (online the host's pause goes on: only this PC's replay ends).
func _end_replay(skipped: bool = false) -> void:
	var was := replay.active
	if was and net.test:
		net.say("test: replay end (%s) at %.2f s into the goal's pause, phase %s" % ["skipped" if skipped else ("done"
				if replay.u >= Replay.AFTER else "cut"), m.phase_t if m != null else -1.0, Match.Phase.keys()[m.phase]
				if m != null else "-"])
	replay.stop()
	split.end_replay()
	hud.show_replay(false)
	audio.replay_quiet = false
	if skipped and was and not net.online() and m != null and m.phase == Match.Phase.GOAL:
		m.goal_hold = m.phase_t + Replay.TAIL - Match.GOAL_TIME   # (less than none when skipped early)


## Any button skips a replay (not pause, and not a stick or WASD nudge: those are moves, not presses).
static func _skip_pressed(presses: Dictionary) -> bool:
	for dev in presses:
		for p in presses[dev]:
			if not String(p) in ["pause", "left", "right", "up", "down"]:
				return true
	return false


## A client's tick of a match: the next host tick drawn into the mirror (its events to the HUD and sounds, like the
## host's own), then this PC's people's intents, from what they see, to the host. away: this PC is in the pause menu
## (the host's bots play its skaters meanwhile).
func _client_tick(dt: float, presses: Dictionary, away: bool) -> void:
	_mark_prev()
	var evs := net.client_advance()
	var mine := {}
	for id in humans:
		mine[id] = Intent.new() if away else _person_intent(id, presses)
	net.send_intents(mine, away)
	if net.advanced:
		_after_tick(dt, evs)
	else:
		for e in evs:   # (late ones)
			_on_event(e)
			audio.event(e)
	if net.host_paused and _run_t - _paused_note > 1.0:
		_paused_note = _run_t
		hud.banner("PAUSED BY THE HOST", UiTheme.GOLD, "", UiTheme.TEXT, 1.2)
	if m != null and m.phase == Match.Phase.OVER and mode == Mode.MATCH:
		_show_over()   # (it ended while this PC was in its pause menu)


## A player's camera buttons: R3 / R / middle mouse quick turn, L3 / F puck cam (PlayerCam does the turning; #62: not
## Y any more, which is the class ability in a match).
func _camera_presses(id: int, pc: PlayerCam, pr: Array[String]) -> void:
	var who := (String(tags[id]) + "  ") if tags.has(id) and players.size() > 1 else ""
	if "quick_turn" in pr:
		pc.quick_turn()
	if "puck_cam" in pr:
		var on := pc.toggle_puck_cam()
		hud.toast(who + ("PUCK CAM ON" if on else "PUCK CAM OFF"), UiTheme.GOLD if on else UiTheme.TEXT, 0.8)


## What skater id's puck cam looks at: the puck, or the chest of whoever carries it; null while id carries it itself.
func cam_target(id: int) -> Variant:
	var holder := _draw_puck.holder
	if holder == id:
		return null
	if holder >= 0 and holder < _draw.size():
		return _draw[holder].pos + Vector3(0.0, 1.0, 0.0)
	return _draw_puck.pos


## Whether each skater's meter is past full and falling (the sim's Skater.charge goes 0 -> 1 -> 0 while held: its
## charge_t, the seconds held, says so exactly; without it, the meter going down does).
func _track_charge() -> void:
	for s in m.skaters:
		var was: float = _charge_was.get(s.id, -1.0)
		if "charge_t" in s and s.charge >= 0.0:
			falling[s.id] = float(s.get("charge_t")) > Match.FILL
		elif s.charge < 0.0 or was < 0.0:
			falling[s.id] = false
		elif s.charge < was - 0.0001:
			falling[s.id] = true
		elif s.charge > was + 0.0001:
			falling[s.id] = false
		_charge_was[s.id] = s.charge


func _who(id: int) -> String:
	if id < 0 or m == null:
		return ""
	var s := m.skaters[id]
	if tags.has(id):
		return "%s   %s" % [tags[id], UiText.class_name_of(s.role)]
	return UiText.class_name_of(s.role)


func _on_event(e: Dictionary) -> void:
	var kind := String(e.get("kind", ""))
	event_counts[kind] = int(event_counts.get(kind, 0)) + 1
	match kind:
		"goal":
			var team := int(e.get("team", 0))
			var who := int(e.get("who", -1))
			hud.banner("GOAL!", UiTheme.team(team), "OWN GOAL" if who < 0 else _who(who), UiTheme.team(team), 2.8)
			cam.kick(0.6)
			split.kick_near(m.puck.pos, 0.5)
		"draw_go":
			# #167: the dropped puck touched the ice: the signal, big, for the centres to tap X
			hud.banner("NOW!", UiTheme.GOLD, "", UiTheme.TEXT, 0.6)
		"draw_jump":
			if tags.has(int(e.get("who", -1))):   # #167: a person's tap before the puck landed: locked out a moment
				hud.toast("TOO SOON!", UiTheme.TEXT, 0.6)
		"draw":
			var dw := int(e.get("who", -1))
			if dw >= 0:   # #167: who won it and how quick (the old rule, nobody tapped: nothing to say)
				hud.toast("%s WINS THE DRAW  %.2f s" % [_who(dw).to_upper(), float(e.get("react", 0.0))],
						UiTheme.team(m.skaters[dw].team), 1.2)
		"respawn":
			# back from a head-off or a burst on an own end-zone dot, facing up the ice (#131): a person's camera goes
			# behind them there at once, as at a faceoff, instead of swinging round from where they fell
			var back := int(e.get("who", -1))
			if split.cams.has(back):
				(split.cams[back] as PlayerCam).reset_behind(m.skaters[back])
		"whistle":
			var why := String(e.get("why", ""))
			if why in ["icing", "offside"]:
				# #107: the rule's call, big, the offending team under it; a faceoff follows (Match._call)
				var t := int(e.get("team", 0))
				hud.banner(why.to_upper(), UiTheme.GOLD, UiText.faction_name(String(m.factions[t])), UiTheme.team(t), 1.2)
			else:
				# a goalie froze the puck (#28): play stops, a faceoff in its zone follows
				hud.toast("WHISTLE", UiTheme.GOLD, 0.9)
		"offside_delayed":
			hud.toast("DELAYED OFFSIDE", UiTheme.team(int(e.get("team", 0))), 1.2)   # #107: tag up, or the whistle
		"onside":
			hud.toast("TAGGED UP", UiTheme.TEXT, 0.8)   # #107: every attacker back to the line: play on
		"save":
			hud.toast("SAVE!", UiTheme.team(m.skaters[int(e.get("who", 6))].team), 0.8)
		"post":
			hud.toast("POST!", UiTheme.GOLD, 0.8)
		"check":
			if bool(e.get("down", false)) and String(e.get("tier", "")) != "explode":   # an explode says BOOM! (burst)
				var by := int(e.get("who", 0))
				hud.toast("BIG HIT!", UiTheme.team(m.skaters[by].team), 0.8)
				var target := int(e.get("target", by))
				split.kick_near(m.skaters[target].pos, 0.5)
				cam.kick(0.25)
		"steal":
			if tags.has(int(e.get("who", -1))) or tags.has(int(e.get("from", -1))):
				var word := "KNOCKED LOOSE!" if String(e.get("by", "")) in ["hit", "stick"] else "STOLEN!"   # #54, #77
				hud.toast(word, UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"head_off":
			# the barbarian's bat swing connects (#63): the head flies, the victim is back on an own end-zone dot in a second (#131)
			var by2 := int(e.get("who", 0))
			hud.toast("HEAD OFF!", UiTheme.team(m.skaters[by2].team), 1.0)
			split.kick_near(m.skaters[int(e.get("target", by2))].pos, 0.6)
			cam.kick(0.3)
		"arrow_hit":
			# the Ranger's arrow strikes (#115): a light bursts, a medium goes down, a heavy staggers
			var by5 := int(e.get("who", 0))
			var tier5 := String(e.get("tier", ""))
			hud.toast({"explode": "BOOM!", "down": "ARROW!", "stumble": "STAGGERED!"}.get(tier5, "ARROW!"),
					UiTheme.team(m.skaters[by5].team), 0.9)
			split.kick_near(m.skaters[int(e.get("target", by5))].pos, 0.6 if tier5 == "explode" else 0.4)
		"freeze":
			# the Sorcerer freezes the puck (#159): a word for her, and for the carrier it was taken off
			var by6 := int(e.get("who", 0))
			if tags.has(by6) or tags.has(int(e.get("from", -1))):
				hud.toast("FROZEN!", UiTheme.team(m.skaters[by6].team), 0.8)
			split.kick_near(e.get("pos", m.skaters[by6].pos), 0.25)
		"mirrors":
			# her mirrors go up (#163): a word for her own screen only (the copies are the show)
			if tags.has(int(e.get("who", -1))):
				hud.toast("MIRRORS!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.6)
		"mirror_pop":
			# a check went through one of her copies (#163): a word for the one who checked it
			if tags.has(int(e.get("by", -1))):
				hud.toast("ILLUSION!", UiTheme.team(m.skaters[int(e.get("by", 0))].team), 0.7)
		"freeze_none":
			# Y with the puck out of her reach (#159): no cast, no cooldown; say so to the one who pressed
			if tags.has(int(e.get("who", -1))):
				hud.toast({"frozen": "ALREADY FROZEN", "held": "NOT NOW"}.get(String(e.get("why", "")), "TOO FAR"),
						UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.5)
		"smite_strike":
			# the Paladin's smite lands (#123): the pillar and the crack are the view's; a word when it reaches someone
			var by6 := int(e.get("who", 0))
			if int(e.get("hits", 0)) > 0:
				hud.toast("SMITE!", UiTheme.team(m.skaters[by6].team), 0.9)
			split.kick_near(m.skaters[by6].pos, 0.5)
			cam.kick(0.2)
		"roots":
			# the Druid's line of roots (#156): the vines are the view's; a word when it holds anyone, a shake at each held
			var by7 := int(e.get("who", 0))
			var held7: Array = e.get("held", [])
			if held7.size() > 0:
				hud.toast("ROOTED!" if held7.size() == 1 else "ROOTED x%d!" % held7.size(), UiTheme.team(m.skaters[by7].team), 0.9)
			for h7 in held7:
				if int(h7) >= 0 and int(h7) < m.skaters.size():
					split.kick_near(m.skaters[int(h7)].pos, 0.3)
		"holy_light":
			# the Paladin's holy light (#161): the aura is the view's; the word for the one who pressed
			if tags.has(int(e.get("who", -1))):
				hud.toast("HOLY LIGHT!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.9)
		"smoke":
			# the Rogue's smoke bomb bursts (#174): the cloud is the view's; a word for the one who threw it
			if tags.has(int(e.get("who", -1))):
				hud.toast("SMOKE!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.6)
		"sneak_armed":
			# his next shot armed (#174): the glint on the blade is the view's; the word for the one who pressed
			if tags.has(int(e.get("who", -1))):
				hud.toast("SNEAK ATTACK READY", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"sneak":
			# the shot: a sneak attack on a sliding goalie, or a normal one (the charge spent either way)
			if tags.has(int(e.get("who", -1))):
				hud.toast("SNEAK ATTACK!" if bool(e.get("hit", false)) else "NO OPENING",
						UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"pickpocket":
			# the Rogue's passive (#174): he lifts a carrier's puck; a word for him and for the one robbed
			if tags.has(int(e.get("who", -1))) or tags.has(int(e.get("from", -1))):
				hud.toast("PICKPOCKET!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.8)
		"shield":
			# the Cleric's holy shield on a teammate (#175): the bubble is the view's; a word for the two of them
			var by8 := int(e.get("who", 0))
			if tags.has(by8):
				hud.toast("HOLY SHIELD!", UiTheme.team(m.skaters[by8].team), 0.9)
			elif tags.has(int(e.get("target", -1))):
				hud.toast("SHIELDED!", UiTheme.team(m.skaters[by8].team), 0.9)
		"shield_none":
			# Y with no teammate to shield in reach (#175): no cast, no cooldown
			if tags.has(int(e.get("who", -1))):
				hud.toast("NO TEAMMATE", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.5)
		"rocket_arm", "guide_arm":
			# #198: the Ranger's rocket or the Cleric's guided shot armed for the next shot (the glow on the blade is the view's)
			if tags.has(int(e.get("who", -1))):
				hud.toast("ROCKET READY" if String(e.get("kind", "")) == "rocket_arm" else "GUIDED SHOT READY",
						UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"rocket":
			# #198: her armed shot away; from range (the deadeye) a word for her
			if tags.has(int(e.get("who", -1))) and float(e.get("edge", 0.0)) > 0.5:
				hud.toast("DEADEYE!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"charge_lost":
			if tags.has(int(e.get("who", -1))):
				hud.toast("CHARGE LOST", UiTheme.TEXT, 0.6)
		"guided":
			# the Cleric's guided shot (#175): the golden trail is the puck view's
			if tags.has(int(e.get("who", -1))):
				hud.toast("GUIDED!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"silenced":
			# Y pressed within a Cleric's silence (#175): nothing happens, no cooldown; say why
			if tags.has(int(e.get("who", -1))):
				hud.toast("SILENCED", UiTheme.team(m.skaters[int(e.get("by", 0))].team), 0.6)
		"flurry_hit":
			# the Monk's flurry knocks a puck loose (#173): the blade trail is the view's; a word for whoever was in it
			if tags.has(int(e.get("who", -1))) or tags.has(int(e.get("from", -1))):
				hud.toast("FLURRY!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"monk_burst":
			# the Monk's burst of speed with the puck (#173): the wind is the view's; the word for the one who pressed
			if tags.has(int(e.get("who", -1))):
				hud.toast("BURST!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"tip":
			# the Monk tips a teammate's shot (#173): a word for both of them
			if tags.has(int(e.get("who", -1))) or tags.has(int(e.get("from", -1))):
				hud.toast("TIPPED!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"penguin":
			# the Druid shape-shifts into his penguin (ticket 164): the puff is the view's; a word for whoever plays him
			if tags.has(int(e.get("who", -1))):
				hud.toast("PENGUIN!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"thorns":
			# the Druid's thorns tangle a stick checker (#141)
			if tags.has(int(e.get("who", -1))) or tags.has(int(e.get("target", -1))):
				hud.toast("THORNS!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.6)
		"pin":
			# checked into the boards and held there (#76)
			var by4 := int(e.get("who", 0))
			hud.toast("PINNED!", UiTheme.team(m.skaters[by4].team), 0.8)
			split.kick_near(m.skaters[int(e.get("target", by4))].pos, 0.4)
		"blast_arm":
			# the barbarian charges his next shot (#160): a word for him (the sparks on his blade are the view's)
			if tags.has(int(e.get("who", -1))):
				hud.toast("SHOT CHARGED!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)
		"blast_lost":
			if tags.has(int(e.get("who", -1))):
				hud.toast("CHARGE LOST", UiTheme.TEXT, 0.6)
		"blast_hit":
			# his charged shot bursts through a defender (#160); a light or medium also gets its burst's BOOM! below
			var by8 := int(e.get("who", 0))
			if String(e.get("tier", "")) == "down":
				hud.toast("BLASTED!", UiTheme.team(m.skaters[by8].team), 0.9)
			split.kick_near(e.get("pos", m.skaters[by8].pos), 0.5)
			cam.kick(0.25)
		"burst":
			# a body check big enough explodes its target (#75): a cartoon burst, back on an own end-zone dot in a second (#131)
			var by3 := int(e.get("who", 0))
			hud.toast("BOOM!", UiTheme.team(m.skaters[by3].team), 1.0)
			split.kick_near(m.skaters[int(e.get("target", by3))].pos, 0.7)
			cam.kick(0.35)


## The final score.
func _show_over() -> void:
	mode = Mode.OVER
	_close_log()
	hud.show_mode("over")
	var w := -1
	if m.score[0] != m.score[1]:
		w = 0 if m.score[0] > m.score[1] else 1
	var names := [UiText.faction_name(String(m.factions[0])), UiText.faction_name(String(m.factions[1]))]
	var title := "DRAW" if w < 0 else ("%s WIN" if String(names[w]).ends_with("S") else "%s WINS") % names[w]
	var sub := "Final score, after overtime" if m.overtime else "Final score"
	menus.show_end(title, UiTheme.TEXT if w < 0 else UiTheme.team(w), "%d  -  %d" % [m.score[0], m.score[1]], sub)
	menus.update_online(online_info())
	menus.show_screen("over")
	if net.test:
		net.say("test: final score shown: %d-%d; hands %s" % [m.score[0], m.score[1], Net.hands_text(m)])
	_update_mouse()


func _process(dt: float) -> void:
	_t += dt
	step_frame(dt)


## One rendered frame: turn the cameras by their players' mouse / right stick, then pose every view.
func step_frame(dt: float) -> void:
	frames += 1
	_update_mouse()
	if m == null:
		cam.drift(_t)
		return
	var alpha := Engine.get_physics_interpolation_fraction() if fixed_alpha < 0.0 else fixed_alpha
	var live := mode == Mode.MATCH
	if not live:
		alpha = 1.0
	if replay.active and _replay_frame(dt if live else 0.0):
		return
	_build_draw(alpha)
	SkaterView.puck_at = _draw_puck.pos      # (#126: the Sorcerer's ribbon ends at the puck)
	PuckView.smoke_hides = RogueFx.covers(_draw, _draw_puck.pos)   # (#174: in a Rogue's smoke it isn't drawn)
	for i in skater_views.size():
		skater_views[i].call("sync", _draw[i], dt if live else 0.0)
	puck_view.call("sync", _draw_puck, dt if live else 0.0)
	if tracks != null:
		tracks.sync(_draw, dt if live else 0.0)
	if shot_arc != null and drill != null:
		shot_arc.sync(drill.arc, drill.arc_id)
	cam.follow(_draw_puck.pos, dt)
	if live:
		for p in players:
			var pc: PlayerCam = split.cams.get(p.id)
			if pc != null and controls.has(p.device):
				var ctl: Controls = controls[p.device]
				var sk: Skater = m.skaters[p.id]
				# the stick check's aim and sweep (#77): the right stick aims it, so it holds the camera; from the press
				# (online the host's skater hears of it a little later)
				ctl.aim_hold = sk.stick_wait >= 0.0 or sk.state == Skater.State.STICK or (not sk.has_puck
						and sk.poke_cd <= 0.0 and ctl.since_check < Match.STICK_WINDOW + Match.STICK_SWEEP)
				pc.steer(ctl.look(dt), dt, cam_target(p.id))
	else:
		(controls["kb1"] as Controls).reset_look()
	split.update(_draw, dt, falling)
	_dev_frame(dt)
	hud.update_match(m)


## A frame of a goal's replay (#89): the views posed from the recording, their clips stepped at its speed, its camera.
## False when it just ended (the frame is drawn live instead).
func _replay_frame(dt: float) -> bool:
	if not replay.advance(dt):
		_end_replay()
		return false
	replay.pose(_draw, _draw_puck)
	SkaterView.puck_at = _draw_puck.pos
	PuckView.smoke_hides = RogueFx.covers(_draw, _draw_puck.pos)
	var vdt := dt * replay.speed
	for i in skater_views.size():
		skater_views[i].call("sync", _draw[i], vdt)
	puck_view.call("sync", _draw_puck, vdt)
	if tracks != null:
		tracks.sync(_draw, dt, false)   # #184: the replay lays no marks (live play's stay, fading)
	replay.place_cam(_draw_puck.pos, dt)
	_dev_frame(0.0)   # (#169: the overlays hidden; the replay camera never shows them anyway)
	(controls["kb1"] as Controls).reset_look()   # (the mouse doesn't turn anyone's camera meanwhile)
	hud.update_match(m)
	return true


## The drawn skaters and puck: the sim's, with position and facing interpolated between the last two ticks.
func _build_draw(alpha: float) -> void:
	for s in m.skaters:
		var d := _draw[s.id]
		for prop in _skater_props:
			d.set(prop, s.get(prop))
		var from := _prev_pos[s.id]
		if from.distance_to(s.pos) < TELEPORT and not (_prev_out[s.id] and not s.out_of_play()):
			d.pos = from.lerp(s.pos, alpha)
			d.facing = lerp_angle(_prev_facing[s.id], s.facing, alpha)
	var p := m.puck
	_draw_puck.vel = p.vel
	_draw_puck.spin = p.spin
	_draw_puck.holder = p.holder
	_draw_puck.last_team = p.last_team
	_draw_puck.last_touch = p.last_touch
	if p.holder >= 0 and p.holder < _draw.size():
		_draw_puck.pos = _draw[p.holder].blade()   # on the stick of the skater as drawn
	elif _prev_puck.distance_to(p.pos) < TELEPORT:
		_draw_puck.pos = _prev_puck.lerp(p.pos, alpha)
	else:
		_draw_puck.pos = p.pos


# --- Settings' Developer overlays (#169) ---

## Builds (or, with the setting Off, takes down) the Developer overlays for each person on this PC: a DevOverlay in
## the world (the pass arrow, the shot's arc; not for a person in goal) and a DevConsole in the corner of their view.
## A view only: nothing here touches the sim.
func dev_build() -> void:
	dev_clear()
	if m == null or not bool(Settings.val("dev_overlays")):
		return
	for p in players:
		var id := int(p.id)
		var hair: CrossHair = split.hairs.get(id)
		var d := {"overlay": null, "console": null}
		if not m.skaters[id].is_goalie():
			var ov := DevOverlay.new()
			ov.setup(id)
			add_child(ov)
			d.overlay = ov
		var con := DevConsole.new()
		con.setup(id)
		if hair != null:
			hair.add_child(con)
		else:
			hud.add_child(con)
		d.console = con
		dev[id] = d
	_dev_frame(0.0)


func dev_clear() -> void:
	for id in dev:
		for key in ["overlay", "console"]:
			var n: Node = dev[id][key]
			if n != null and is_instance_valid(n):
				n.get_parent().remove_child(n)
				n.queue_free()
	dev.clear()


## Names for the console: the people's tags with their class ("P2 RANGER"), the bots' class.
func _dev_names() -> Dictionary:
	var out := {}
	for s in m.skaters:
		var c := "goalie" if s.is_goalie() else UiText.class_name_of(s.role)
		out[s.id] = ("%s %s" % [tags[s.id], c]) if tags.has(s.id) else c
	return out


## A tick's events to each console, with what they don't carry: the meters as let go (last tick's), what the
## crosshair was on (the person's last intent), the part of the goalie that made a save.
func _dev_events(evs: Array) -> void:
	if dev.is_empty() or m == null:
		return
	var part := ""
	for e in evs:
		if String(e.get("kind", "")) == "save":
			part = String(e.get("part", ""))
	var names := _dev_names()
	for id in dev:
		var con: DevConsole = dev[id].console
		var s := m.skaters[id]
		var ctx := {"part": part, "meter": maxf(float(_charge_was.get(id, -1.0)), Match.MIN_POWER),
				"pass_meter": float(_pass_was.get(id, -1.0))}
		var it: Intent = _intents.get(id)
		if it != null and it.aim != Vector3.ZERO:
			ctx["aim"] = String(Aim.resolve(m, s, it.aim_from, it.aim)["kind"])
		con.feed(evs, m, names, ctx)
		_pass_was[id] = s.pass_charge


## Every drawn frame: the arrow and the arc follow the person's skater and crosshair; the console fades.
func _dev_frame(dt: float) -> void:
	if dev.is_empty() or m == null:
		return
	var live := mode == Mode.MATCH and not replay.active
	for id in dev:
		var ov: DevOverlay = dev[id].overlay
		if ov != null:
			var pc: PlayerCam = split.cams.get(id)
			if live and pc != null:
				ov.sync(m, m.skaters[id], _draw[id].pos, _intents.get(id), pc.aim_from(), pc.aim_dir())
			else:
				ov.hide_all()
		var con: DevConsole = dev[id].console
		var hair: CrossHair = split.hairs.get(id)
		con.place(hair.size if hair != null else get_viewport().get_visible_rect().size)
		con.tick(dt)


func _close_log() -> void:
	if _log and m != null:
		_log.close(m)
	_log = null


func _exit_tree() -> void:
	_close_log()
	if not OS.get_cmdline_user_args().is_empty() and get_tree().current_scene == self:
		print("smoke: mode %s, %d ticks, %d frames, score %s, phase %s, clock %s, views %d skaters + %s cams, events %s" % [
				Mode.keys()[mode], ticks, frames, str(m.score) if m != null else "-",
				Match.Phase.keys()[m.phase] if m != null else "-", ("%.1f" % m.clock) if m != null else "-",
				skater_views.size(), split.cams.size() if split.cams.size() > 0 else "broadcast", str(event_counts)])
