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
## The join screen (#251, the owner: "have them in-game at center ice though and load the actual models. let players enter
## the game, choose a side, select a spot, then cycle between classes"; #114 before it): the skaters of both sides stand
## at centre ice in the arena picked (JoinStage, scripts/view/join_stage.gd; Menus lays its planks over them). Each side
## has four spots: places 0, 1, 2 are its skaters, place 3 its goal (#103). A device presses A / Space to join (a bot's
## spot on the side with fewer people), then walks its own steps: the side (left / right, or Q E / LB RB; A on), the spot
## (left / right along the side's spots nobody else has; A on), the class (left / right through every class shown; A
## confirms; the goal has none to pick), then down to the button row (START, BACK; A presses, up or B back). Up from a
## skater is its side's faction, up again the arena. B goes back a step; from the side step it leaves. The mouse: a click
## on a skater or its plank takes that spot for the keyboard's person, the small arrows step its class.
## A person's spot is their place in the line-up (skater team * 3 + place, or 6 + team in goal). A side may hold any mix of
## classes, two the same too; a bot stands on every spot nobody holds, on the class picked for it (#200), else the usual
## line-up's for that place (Match.USUAL: Barbarian, Ranger, Rogue), and is back on it when a person leaves the spot. Each
## side's faction is a picker (its arrows, or left / right with a cursor on it; UiText.faction_ids()); the two sides are
## never the same faction, and with two factions a step swaps them. Start / Enter plays at once from any step.
## X / H switches the side a person shoots from, at any step (#44, the owner: "Let players choose if they want to be
## left or right handed in the pregame screen. And make the in game handedness reflect that."): their panel says
## "Shoots: RIGHT" or "Shoots: LEFT", Settings keeps it for that device, and the match gives their skater that stick
## side (Match's hands).
## Until a person picks, they shoot their class's usual side (Match.class_hand: right).
## Practice has the same choice (a Shoots row, or X / H).
## Bots' classes (#200, the owner: "I want to be able to change the classes of bots on each team in addition to my
## own."): every bot's plank has < > arrows (the mouse) and a person's cursor reaches it: up from the button row onto
## the bots (their own side's, else the other's), up / down along them, LB / RB (Q / E) to the other side's, left /
## right its class (UiText.classes(), no goalie). The picks are bot_picks, by place; lineups uses them.
##
## Views: scripts/view/skater_view.gd, rink_view.gd, puck_view.gd. The arena (#51) is Settings' "arena":
## the castle (rink_view.gd), the tavern (tavern_view.gd, a RinkView) or the elven galleries (elven_view.gd, #203); build_arena puts it up behind the menus, and a
## match is played in the one standing when it starts (a client: the host's, from LOBBY and START).
##
## Online (scripts/net/net.gd): one PC hosts and runs everything as above; a joined PC's devices are "net<peer>:<dev>"
## in its joined list (a cursor and a spot each, like a local person's; Start is the host's) and their skaters get their
## intents from the network (Net.host_intent). A client mirrors the host's match (Net.client_advance) instead of
## stepping its own, and sends its people's intents (Net.send_intents); its join screen is the host's (net_lobby), its
## devices' presses go to the host. Its own people's skaters are drawn ahead of the mirror, where the host will have them
## (#448: Net.own, scripts/net/own_skater.gd; _build_draw).
##
## Command line (after --):  --bots      skip the menus and watch six bots (the broadcast camera)
##                           --watch     skip the menus and watch the recorded match of two perfect teams (#349);
##                                       --watch=FILE another recording (tools/perfect_match.gd)
##                           --quick     skip the menus: keyboard + mouse plays team 0's Ranger, bots the rest
##                           --practice  skip the menus into practice (keyboard + mouse, a Ranger)
##                           --shooting  skip the menus into practice's Shooting drill (keyboard + mouse, a Ranger);
##                                       --spot=<name> with it picks the spot (#378: left-dot, slot, cycle ...)
##                           --checking  skip the menus into practice's Checking drill (#87: three dummies)
##                           --goalie    skip the menus into practice's Goalie drill (#103: you in goal, shots coming)
##                           --tips, --passing, --onetimers   skip the menus into practice's Tip-ins, Passing or
##                                       One-timers drill (#199: teammate dummies, scripts/sim/skill_drill.gd)
##                           --host, --join=ADDRESS, --port=N   host or join straight away (prints what Net does)
##                           --humans=N  N stand-in people on this PC ("fake0" ...: a camera each, a bot's play)
##                           --start-when=N  hosting: start once N people from other PCs have joined
##                           --tour      with --host: a tournament open to other PCs, not the join screen (tools/net_check.py)
##                           --length=S  matches of S seconds (this run's; a host's go to its clients)
##                           --quit-after=S  quit after S seconds
##                           --bot-classes=A,B,C/D,E,F  the bots' picks, by place, team 0's / team 1's ("auto": the
##                                       usual fill; #200, tools/net_check.py)
##                           --factions=A,B  the two sides' factions (#361, tools/net_check.py: a Greenskins team 0)
##                           --arena=castle|tavern|elven  this run's arena (Settings "arena", not saved; online the host's
##                                       goes to its clients)
##                           --difficulty=expert|hard|normal|easy  this run's bot level (#271: Settings "difficulty", not
##                                       saved; online the host's goes to its clients)
##                           --announcer=english|elvish|random|off  this run's announcer (#428: Settings "announcer",
##                                       not saved; online the host's pack goes to its clients)
##                           --net-test, --net-build=X, --net-proto=N, --leave-after=S, --net-goal-at=S, --bind=IP
##                                       (tools/net_check.py; see scripts/net/net.gd)
## F11 / Alt+Enter: full screen, anywhere.
##
## Goal replays (#89, the owner: "for goals, add a brief replay with slow mo near the end"): Replay (scripts/view/
## replay.gd) records what the views draw every tick; Replay.lead() s into a goal's pause the views play the last few
## seconds before it back through a replay camera, slowing down as the puck goes in, while the sim waits in its GOAL
## phase (Match.goal_hold, set here on the PC that steps the match). Any button but pause skips it (offline, straight on
## to the faceoff; online only this PC's replay, the match keeps the host's time). Not in practice. Before the replay,
## the goal camera (#434, scripts/view/goal_cam.gd) zooms in on the scorer for the live celebration, and the replay runs
## on after the puck goes in, panning to the scorer. A button during that celebration starts the replay at once (#485).
##
## Big moments (#485): a goal's answer from the arena (ArenaMoments), an overtime winner called as one, the last moments on
## the ice between the final horn and the score (Ending: the winners celebrate, any button goes on to the score), and the
## two bodies of the biggest hits hanging for an instant (HitStop). Views only, all of them.

enum Mode { MENU, LOBBY, MATCH, PAUSE, OVER }

const ROLES := Match.USUAL     # the usual line-up (#242: the Barbarian, the Ranger, the Rogue)
const RINK_VIEW := "res://scripts/view/rink_view.gd"
const ARENA_VIEWS := [RINK_VIEW, "res://scripts/view/tavern_view.gd", "res://scripts/view/elven_view.gd"]   # Settings "arena": 1 Castle, 2 Tavern (#51), 3 Elven (#203)
const WATCH_PRESSES := {"join": "pause", "pause": "pause", "start": "pause", "left": "back", "team_prev": "back", "right": "on", "team_next": "on",
		"up": "faster", "down": "slower", "factions": "speed", "cancel": "leave"}   # #349: a device's press -> what it does
const WATCH_ARROWS := {KEY_LEFT: "back", KEY_RIGHT: "on", KEY_UP: "faster", KEY_DOWN: "slower"}
const TELEPORT := 4.0          # m in one tick: a line-up, not skating (drawn there at once, not slid; a respawn too, #131)

var mode := Mode.MENU
var rink_view: Node3D          # the arena standing (build_arena)
var ward: WardWall              # #484: the magic walls over its glass
var arena := 0                 # which one it is (Settings "arena": 1 Castle, 2 Tavern, 3 Elven; 0 before the first)
var host_arena := 1            # a client: the host's arena (its LOBBY and START)
var host_ice := 1              # a client: the host's ice (#185; Settings "ice", its LOBBY and START)
var host_difficulty := 1       # a client: the host's bot level (#271; Settings "difficulty", its LOBBY and START)
var announcer_pack := ""       # #428: the announcer pack this match plays (Announcer.PACKS; "" none, practice); a
                               # client's is the host's, from START
var _announcer_rng := RandomNumberGenerator.new()   # (Random each match: never the match's own numbers)
var cam: BroadcastCam
var split: SplitScreen
var hud: Hud
var menus: Menus
var audio: Audio               # the music, the crowd and the sound effects (scripts/audio.gd)
var rumble: Rumble             # #394: this PC's people's pads rumble (scripts/view/rumble.gd)
var stage: JoinStage           # the join screen's skaters at centre ice (#251), while it's up
var class_stage: ClassStage     # the compendium's turning skater, while it's open
var stage_now := false          # tools: the stage loads its models at once instead of in the background
var _lobby_shown: Array = []   # what the join screen was last drawn from (_refresh_lobby runs every tick)
var replay: Replay             # the goal replay (#89): the recording and its camera
var goal_cam: GoalCam          # #434: the close-up on the scorer from the goal to the replay
var moments := ArenaMoments.new()   # #485: the net and the arena answering a goal
var hit_stop := HitStop.new()  # #485
var ending: Ending = null      # #485: the last moments on the ice, from the final horn till the match is left
var _tour_end: Array = []      # a tournament match's result, settled at the final horn, for its score screen (menus.show_end's)
const CHEER_LEAST := 1.2       # s of the scorer's celebration before a button cuts it short (one pressed as it went in doesn't)
var puck_view: Node3D
var skater_views: Array[Node3D] = []
var m: Match
var controls := {}             # device name -> Controls
var joined: Array = []         # the join screen's people, in joining order: [{device, team, role (their class), tag,
                               # spot (their place on the side: 0-2 a skater, 3 the goal; #251), picked (the class
                               # they chose, "" none yet: it goes with them to another spot),
                               # step ("side", "spot", "class" or "ready"), btn (their cursor: -1 on their skater, -2 on
                               # their side's faction, -3 on the arena, -4 on the bots' level (#271), else on the button Menus.LOBBY_BUTTONS[btn], or
                               # on a bot: BOT_CURSOR), hand (+1.0 shoots right, -1.0 left, 0.0 not picked: the
                               # class's usual side; #44)}]
var factions := ["realm", "greenskins"]   # team 0's, team 1's
var bot_picks := [["", "", ""], ["", "", ""]]   # #200: each side's three places, the class picked for a bot on it
                               # ("" not picked: the usual fill); a place a person holds keeps its pick for later
var players: Array = []        # everyone with a camera, in split-screen order: [{id, tag, device}]
var humans := {}               # skater id -> device
var tags := {}                 # skater id -> "P1".. for people
var names := {}                # skater id -> what's shown for them: online their Steam name (#532), else the tag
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
var hats: HatShower = null       # #300: the crowd's hats for a hat trick (a view only; none in practice)
var _goal_n := 0                 # #300: the last goal was its scorer's nth (0: an own goal, practice)
var dummies: DummyDrill = null  # practice's Checking drill (#87): the other team's three skaters as dummies
var gdrill: GoalieDrill = null  # practice's Goalie drill (#103): the person in goal, the other team's Ranger shooting
var sdrill: SkillDrill = null   # practice's Tip-ins, Passing and One-timers drills (#199): teammates as dummies
var tut: Tutorial = null        # the tutorial's lesson on now (#398): a practice match with goals to tick off
var tut_lesson := -1            # the lesson the next practice match is (-1: not the tutorial) ...
var tut_all := false            # ... and whether the lessons go on one after another ("All in order")
var _tut_seen := [0, 0, 0]      # the lesson's ticks, hints and moves already shown
var net: Net                   # online play (scripts/net/net.gd): off unless hosting or joined
const SURE_SECS := 3.0           # #531: a keyboard joins beside a gamepad at the second press within this ...
const SURE_GAP := 0.25           # ... and not by a double tap
var _sure_at := -1.0             # when the first was (s, _run_t; -1: none)
var match_people := {}         # skater id -> {device, tag, index (in joined), hand (as in joined)}: who plays the match
                               # on (Net's START)
var flag_port := -1            # --port=N
var cup := CupRun.new(self)   # #563: a tournament between people
var party := Party.new(self)   # RANKED / UNRANKED (#542): the join screen's other kind
var fake_humans := 0           # --humans=N: stand-in people on this PC (tools)
var _start_when := -1          # --start-when=N (a host, tools)
var _length := -1.0            # --length=S: this run's match length
var _quit_at := -1.0           # --quit-after=S, or a test run that's done (quit_soon)
var _run_t := 0.0              # seconds of ticks since the start
var _paused_note := -99.0      # a client: when it last said the host paused
var _goals_seen := 0           # the score's total at the last tick (a goal: it went up; #89)
var dev := {}                  # #169, Settings' Developer overlays on: skater id -> {overlay (DevOverlay; null in
                               # goal), console (DevConsole)} for each person on this PC (dev_build)
var tour: Tournament = null     # #306: the tournament being played, or the last one this session ("the tournament" below)
var tour_on := false           # the match on (or its final score) is one of it
var tour_mates := ["", ""]     # the devices playing the two teammates ("": a bot)
var tour_guest := false        # #318: `tour` is the run of the host this PC joined, never kept here
var tour_at_start := {}        # the run as the match on began (START's; the final score settles a round)
var _tour_own: Tournament = null     # this PC's own run, put back when it leaves the host's
var _tour_guests := {}         # hosting: the other PCs' devices that asked for a teammate ("net<peer>:<dev>")
var _tour_claimed := false     # a guest asks for a free teammate once, by itself
var _tour_test := -1.0         # tools: --tour drives the host from screen to screen (net_check.py)
var _tour_test_role := false   # tools (#330): this PC's person changed class at the camp
var tour_log := {}             # the match's line in the play log: {round, rival, strength, skill, teamwork}
var _tour_was: Array = []      # the join screen's factions, put back when the tournament is left
var _intents := {}             # skater id -> the person's last Intent (the pass arrow reads its left stick)
var _board_devs := {}          # #295: the devices holding the scoreboard up (Back / Tab, pressed in this match)
var _box_was := {}             # #295: skater id -> a person's line of the box score last tick (their pop-up points)
var watch: WatchMatch = null     # #349: the match on is a recorded one, played back (never stepped, logged or counted)
var watch_bar: WatchBar = null
var _watch_was: Array = []       # the join screen's factions, put back after
var _watch_keys := {}            # the arrow keys held last tick
var _pass_was := {}            # skater id -> its pass meter last tick (the console's pass line)


## The flags the game was started with: after `--` (our tools and checks) or straight on the command line (play.bat
## passes them that way). --sandbox is play.bat's word for --practice.
static func flags() -> PackedStringArray:
	var out := PackedStringArray()
	for a in LaunchFlags.all():   # (#547: an exported game leaves the tests' out)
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
		elif a.begins_with("--difficulty="):
			var lv := Settings.DIFFICULTY_KEYS.find(a.substr(13)) + 1
			if lv < 1:
				push_warning("--difficulty: %s, not \"%s\"" % ["|".join(Settings.DIFFICULTY_KEYS), a.substr(13)])
			Settings.put("difficulty", maxi(lv, 1))   # (#271) this run's, as --arena
		elif a.begins_with("--announcer="):
			var an := ["english", "elvish", "random", "off"].find(a.substr(12)) + 1
			if an < 1:
				push_warning("--announcer: english|elvish|random|off, not \"%s\"" % a.substr(12))
			Settings.put("announcer", maxi(an, 1))   # (#428) this run's, as --arena
		elif a.begins_with("--bot-classes="):
			bot_picks = parse_bot_picks(a.substr(14))   # #200: this run's bot picks (tools/net_check.py)
		elif a.begins_with("--factions="):
			var two := Array(a.substr(11).split(","))
			if two.size() == 2 and two[0] != two[1] and two.all(func(f): return f in UiText.faction_ids()):
				factions = two   # #361: this run's sides (tools/net_check.py)
	build_arena(_arena_wanted())
	cam = BroadcastCam.new()
	cam.name = "Broadcast"
	cam.cull_mask = DevOverlay.mask_for(-1)   # #169: nobody's Developer overlays
	add_child(cam)
	cam.make_current()
	puck_view = PuckView.new()
	puck_view.name = "Puck"
	puck_view.visible = false
	add_child(puck_view)
	split = SplitScreen.new()
	split.name = "Split"
	add_child(split)
	hud = Hud.new()
	hud.pictures = _pictures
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
	rumble = Rumble.new()
	rumble.name = "Rumble"
	rumble.game = self
	add_child(rumble)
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
	goal_cam = GoalCam.new()
	goal_cam.cull_mask = DevOverlay.mask_for(-1)
	add_child(goal_cam)
	moments.name = "ArenaMoments"
	add_child(moments)
	net = Net.new()
	net.name = "Net"
	net.game = self
	add_child(net)
	apply_settings()
	apply_graphics()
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
			flag_port = port
		elif a.begins_with("--join="):
			join_to = a.substr(7)
	net.verbose = "--host" in args or join_to != "" or net.steam.fake != "" or net.test
	if "--host" in args and "--tour" in args:
		_tour_test_begin(port)
	elif "--host" in args and Array(args).any(func(a: String) -> bool: return a.begins_with("--cup=")):   # #563
		cup.test_begin(port, String(Array(args).filter(func(a: String) -> bool: return a.begins_with("--cup="))[0]).substr(6))
	elif Array(args).any(func(a: String) -> bool: return a.begins_with("--party=")):   # #542: --party=ranked [--host]
		var which := Array(args).filter(func(a: String) -> bool: return a.begins_with("--party="))
		open_party(String(which[0]).substr(8), "fake0" if fake_humans > 0 else "kb1")
		for k in range(1, fake_humans):
			party.join("fake%d" % k)
		if "--host" in args and net.host(port) != "":
			print("net: can't host: " + net.status)
		_refresh_lobby()
	elif "--host" in args:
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
	elif Array(args).any(func(a): return a == "--watch" or a.begins_with("--watch=")):
		enter_menu()
		var rec := Array(args).filter(func(a): return a.begins_with("--watch="))
		start_watch(String(rec[0]).substr(8) if not rec.is_empty() else WatchMatch.PERFECT)
	elif "--quick" in args:
		joined = [{"device": "kb1", "team": 0, "role": "ranger", "tag": "P1", "hand": Settings.hand("kb1"),
				"skins": Settings.skins_of("kb1")}]
		_start_match()
	elif "--shooting" in args:
		Settings.put("drill", 2)
		for a in args:   # #378: --spot=<name> (ShotDrill.SPOT_NAMES: left-dot, slot, cycle ...)
			if String(a).begins_with("--spot="):
				var k := ShotDrill.spot_of(String(a).substr(7))
				if k < 0:
					push_warning("--spot: no spot %s (%s)" % [String(a).substr(7), ", ".join(ShotDrill.SPOT_NAMES)])
				ShotDrill.pick = maxi(k, 0)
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
	LogShare.begin(self)   # #399: sends match logs waiting from before (only with the person's yes)
	if LogShare.should_ask() and menus.screen == "front":
		menus.ask_share()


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


## The arena that should stand: a client's is the host's, everyone else's the setting.
func _arena_wanted() -> int:
	if tour_on:
		return Tournament.ARENAS[mini(tour.round_now(), Tournament.ARENAS.size() - 1)]   # #306: the round's
	return host_arena if net != null and net.is_client() else int(Settings.val("arena"))


## The bots' level that should be played (#271): a client's is the host's, everyone else's the setting (1 Expert ... 4 Easy).
func difficulty_wanted() -> int:
	return host_difficulty if net != null and net.is_client() else int(Settings.val("difficulty"))


## The ice that should be down (#185): a client's is the host's, everyone else's the setting (1 Classic ... 4 Frozen lake).
func _ice_wanted() -> int:
	return host_ice if net != null and net.is_client() else int(Settings.val("ice"))


## Lays ice `i` (Settings "ice") on the arena standing, at once (a material swap: cheap enough for mid-match).
func apply_ice(i: int) -> void:
	var look: String = Settings.ICE_KEYS[clampi(i, 1, Settings.ICE_KEYS.size()) - 1]
	RinkView.ice_pick = look
	if rink_view != null:
		rink_view.call("set_ice", look)


## Puts up arena `a` (Settings "arena": 1 Castle, 2 Tavern, 3 Elven; #51, #203) in place of the one standing, unless it's that one
## already.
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
	rink_view = (load(path) as Script).new()
	rink_view.name = "Rink"
	add_child(rink_view)
	move_child(rink_view, 0)
	rink_view.call("build")
	moments.setup(rink_view as RinkView)
	rink_view.call("set_wall_fade", true)    # the boards and glass thin out in front of a camera outside them
	ward = WardWall.new()                    # #484: the magic walls over the glass, in this arena's look
	rink_view.add_child(ward)
	ward.build(String(rink_view.call("ward_look")))
	Graphics.dress(rink_view)                # #549: its shadows, glow and fans by the quality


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


## The graphics options (#549) on everything that is drawn now: the window, the split-screen cells, the arena, the compendium's stage.
func apply_graphics() -> void:
	Graphics.apply(get_viewport())
	split.refit()
	if rink_view != null:
		Graphics.dress(rink_view)
	if class_stage != null:
		Graphics.fit(class_stage.get_viewport(), false)


## Menus: a person changed this setting (it's saved already).
func setting_changed(key: String) -> void:
	apply_settings()
	if key == "dev_overlays":
		dev_build()   # #169: on or off mid-match (from the pause menu's settings)
	if hud != null:
		hud.settings_changed()   # (#109: practice's columns show L3 or "L3 off")
	if key == "display" or key == "window_size":
		Settings.apply_display(key == "window_size")
	elif key in Graphics.KEYS:
		apply_graphics()   # #549
	elif key == "rumble":
		rumble.sample(String(menus.last_dev))   # #394: the new strength, felt on the pad that changed it
	elif key == "steam":
		net.steam.wanted_changed()   # #536: on at once; off when the game starts again (Steam keeps the pad till then)
	elif key == "ice":
		apply_ice(_ice_wanted())   # #185: at once, mid-match too (a client keeps the host's)
		if mode == Mode.LOBBY:
			_refresh_lobby()
	elif key == "difficulty":
		if mode == Mode.LOBBY:
			_refresh_lobby()   # (#271: the next match's; a match on keeps the level it started with)
	elif key == "arena":
		if m == null:
			build_arena(_arena_wanted())   # behind the menus now; a match on keeps its arena until the next
		if mode == Mode.LOBBY:
			_refresh_lobby()


func toggle_fullscreen() -> void:
	Settings.toggle_fullscreen()
	if menus.screen == "settings":
		menus.show_screen("settings")


## Somebody changed a button (#550, ButtonsView): every prompt that names one, at once.
func buttons_changed() -> void:
	hud.settings_changed()
	for id in split.hairs:
		(split.hairs[id] as CrossHair).icons.name_keys()
	menus.refresh_controls()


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
		if net.is_client() and mode == Mode.LOBBY and not _person(net.my_device(key)).is_empty():
			net.send_press(key, ["gone"])   # #530: the host's join screen has their person
		for j in joined.duplicate():
			if j.device == key:
				joined.erase(j)
		if mode == Mode.LOBBY:
			_refresh_lobby()


# --- front menu ---

## The front menu (or another of its screens). Ends online play (hosting or joined).
func enter_menu(screen: String = "front") -> void:
	if mode == Mode.OVER and party.seek.visiting():   # (#553: out of another party's match, to our own)
		party.seek.go_home("", false)
		return
	if _tour_leave(screen) or cup.leaving(screen):
		return
	if tut_lesson >= 0 and screen == "front":
		screen = "tutorial"   # #398: out of a lesson, back to the lessons
	tut_lesson = -1
	var with_friends := (screen.begins_with("tour_") or screen.begins_with("cup_")) and net.online()   # #318: the same run goes on, its friends still in it
	if not with_friends:
		_tour_guest_end()
	if (net.online() or party.on()) and not with_friends:
		joined.clear()   # the online join screen's people (other PCs', or the host's) stay with it
	if net.is_client() and not with_friends:
		bot_picks = [["", "", ""], ["", "", ""]]   # #200: the host's picks stay with it too
	if not with_friends:
		net.stop()
	party.close()
	if not screen.begins_with("cup_"):
		cup.close()
	_close_stage()
	_leave_match()
	if not screen.begins_with("tour_") and not screen.begins_with("cup_"):   # (#306: between two rounds the last arena stays up, the next match builds its own)
		build_arena(_arena_wanted())   # (back from a client's: this PC's own again)
	mode = Mode.MENU
	hud.show_mode("menu")
	menus.show_screen(screen)
	_update_mouse()


## Out of the join screen: to PLAY's cards, where it was opened from (#540, #562); somebody else's game: the front menu.
## Online play ends.
func leave_lobby() -> void:
	if party.on():   # (#542: ends it for everyone in it)
		var was := party.kind
		enter_menu("play")
		menus.focus_on("play_" + was)
		return
	var hosts := net.is_host()
	var guest := net.online() and not hosts
	enter_menu("front" if guest else "play")
	menus.focus_on("join" if guest else ("host" if hosts else "play_bots"))   # (#562: the button each was opened from)


## RANKED or UNRANKED (#542): a party of three, this device's person in it.
func open_party(kind: String, dev: String = "kb1") -> void:
	joined.clear()
	party.close()
	party.kind = kind if kind in Party.KINDS else String(Party.KINDS[0])
	party.join(dev if controls.has(dev) or dev.begins_with("fake") else "kb1")
	enter_lobby()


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


func at_score() -> bool:
	return mode == Mode.OVER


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
func net_lost(why: String, title := "DISCONNECTED") -> void:
	enter_menu()
	menus.notice(title, why)


## Net (a client, #551): somebody this person blocked is in the game they're in.
func blocked_here(who: String) -> void:
	var line := "%s IS HERE  -  YOU BLOCKED THEM" % who
	if mode == Mode.LOBBY:
		menus.join_hint(line)
	elif m != null:
		hud.toast(line, UiTheme.GOLD, 4.0)


## Steam (#551): the game they are on the way into is one a person they blocked hosts: they're asked first.
func steam_blocked_host(host: int) -> void:
	net.status = ""
	menus.people_view.warn(host)


## Steam (#532): it came or went, or our game is open to friends now.
func steam_changed() -> void:
	if mode == Mode.LOBBY:
		_refresh_lobby()


## Steam: a friend asks us in. On the front menu or the JOIN screen it's one press away; in the middle of something else a
## word, and it waits on the JOIN screen.
func steam_invited(who: String) -> void:
	if mode == Mode.MENU and menus.screen in ["front", "play", "learn", "join"]:
		menus.show_screen("join")
	elif mode == Mode.LOBBY:
		menus.join_hint("%s INVITES YOU  -  SEE JOIN ON THE MENU" % who)
	elif m != null:
		hud.toast("%s INVITES YOU  -  SEE JOIN ON THE MENU" % who, UiTheme.GOLD, 4.0)
	Audio.ui("select")


## Steam: on the way into a friend's game. Whatever was on ends (they said yes to this); the JOIN screen shows how it goes.
func steam_joining() -> void:
	enter_menu("join")
	net.status = "Asking Steam for the way in ..."
	net.status_bad = false


## Net (a client): the line dropped (#529): the join screen, which says so while Net tries to get back.
func net_dropped() -> void:
	party.seek.hold = party.seek.visiting()   # (#553: its party waits at home all the same)
	if party.seek.hold:
		mode = Mode.MENU
	enter_menu("join")
	party.seek.hold = false


## This PC's devices, as Net's HELLO names them.
func own_devices() -> Array:
	var out := controls.keys()
	for k in fake_humans:
		out.append("fake%d" % k)
	return out


## Net (the host): somebody whose PC dropped is back (#529). j: their entry on the join screen as it was ({}: none), dev:
## their device now, mate: the tournament's teammate they played (-1: none). On the join screen their spot may be taken
## by now: then they get a free one.
func person_back(j: Dictionary, dev: String, mate: int) -> void:
	if mate >= 0 and tour != null and String(tour_mates[mate]) == "":
		tour_mates[mate] = dev
		_tour_guests[dev] = true
		_tour_tell()
	if j.is_empty() or not _person(dev).is_empty() or cup.on:   # (#563: CupRun.back)
		return
	if party.on():
		party.back_in(j, dev)
		return
	var me := j.duplicate(true)
	me["device"] = dev
	me["btn"] = -1
	var spot := spot_of(me)
	if not holder(int(me.team), spot).is_empty():
		spot = _free_spot(int(me.team))
		if spot < 0:
			me["team"] = 1 - int(me.team)
			spot = _free_spot(int(me.team))
		if spot < 0:
			return
		_stand(me, int(me.team), spot)
		me["step"] = "spot"
	if joined.any(func(q: Dictionary) -> bool: return q.tag == me.tag):
		me["tag"] = _free_tag()
	joined.append(me)
	refresh_lobby()


## Net (a client): the host's join screen as it is now: {joined, factions, arena}.
func net_lobby(d: Dictionary) -> void:
	if not party.seek.lobby_came():
		return
	joined = (d.get("joined", []) as Array).duplicate(true)
	for j in joined:
		if j.has("name"):
			j["name"] = SteamLink.clean_name(str(j.name))
		# This PC's people: the side the host has them shooting from (they switched it) is kept here for next time.
		var mine := net.local_device(String(j.get("device", "")))
		if mine != "" and float(j.get("hand", 0.0)) != 0.0:
			Settings.set_hand(mine, float(j.hand))
		if mine != "":
			Settings.set_skins(mine, j.get("skins", {}))   # #361: and the skins they picked there
		if mine != "" and not controls.has(mine) and not mine.begins_with("fake"):
			net.send_press(mine, ["gone"])   # #530: unplugged during the match: nobody plays that person any more
	var f: Array = d.get("factions", factions)
	if f.size() == 2:
		factions = f.duplicate()
	bot_picks = parse_bot_picks(d.get("bots", []))   # #200: the host's bot picks
	host_arena = clampi(int(d.get("arena", 1)), 1, ARENA_VIEWS.size())   # #51: the host's arena stands here too
	host_ice = clampi(int(d.get("ice", 1)), 1, Settings.ICE_KEYS.size())  # #185: and its ice
	host_difficulty = clampi(int(d.get("difficulty", 1)), 1, Settings.DIFFICULTY_KEYS.size())   # #271: its bots' level
	var was := party.kind   # #542: the host's join screen can be a party
	party.kind = String(d.get("party", "")) if String(d.get("party", "")) in Party.KINDS else ""
	if party.queued != bool(d.get("queued", false)):
		party.unqueue()
		party.queued = bool(d.get("queued", false))
	party.told_search(str(d.get("search", "")))   # #553
	if mode != Mode.LOBBY or was != party.kind:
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
	party.seek.started()   # #553
	joined = (d.get("roster", []) as Array).duplicate(true)
	var f: Array = d.get("factions", factions)
	var run: Tournament = Tournament.from_dict(d.get("tour", {}))   # #318
	if run != null:
		_tour_guest_begin(run)
		if not tour_on:
			_tour_was = factions.duplicate()
	tour_on = run != null
	cup.started(d.get("cup"))   # #563
	if f.size() == 2:
		factions = f.duplicate()
	bot_picks = parse_bot_picks(d.get("bots", []))   # #200 (the line-ups come in "lines": the match is the host's)
	host_arena = clampi(int(d.get("arena", 1)), 1, ARENA_VIEWS.size())   # #51
	host_ice = clampi(int(d.get("ice", 1)), 1, Settings.ICE_KEYS.size())  # #185
	host_difficulty = clampi(int(d.get("difficulty", 1)), 1, Settings.DIFFICULTY_KEYS.size())   # #271
	var lines: Array = d.get("lines", [])
	if lines.size() != 2 or (lines[0] as Array).size() != 3 or (lines[1] as Array).size() != 3:
		lines = [ROLES.duplicate(), ROLES.duplicate()]
	# #107: the host's icing and offside rule the match
	_start_match(false, {"lines": lines, "people": d.get("people", {}), "rules": d.get("rules", {}),
			"difficulty": host_difficulty, "announcer": String(d.get("announcer", ""))})   # #428: the host's pack
	net.say("match %d built with hands %s" % [int(d.get("n", 0)), Net.hands_text(m)])   # (before the keyframe; tools)
	net.say("match %d built with skins %s" % [int(d.get("n", 0)), Skins.text(m)])   # #361
	if net.steam.on:
		net.say("match %d names %s" % [int(d.get("n", 0)), names_text()])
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
		var here := "Nobody online yet" if n == 0 else ("1 PC joined" if n == 1 else "%d PCs joined" % n)
		if net.steam.on:   # #532
			return {"role": "host", "steam": true, "line": "HOSTING ON STEAM   %s" % here,
					"sub": "INVITE a friend. No Steam? Read them an address:\n%s"
					% Net.address_line(net.port).replace("Home network", "Home")}
		return {"role": "host", "line": "HOSTING   %s" % Net.address_line(net.port),
				"sub": "%s.   Read your address out to whoever joins." % here}
	if net.is_client():
		return {"role": "client", "line": "ONLINE   joined %s" % net.where(),
				"sub": "The host starts the match."}
	return {"role": ""}


## Practice alone: this device plays team 0's `role`, with the puck and both goalies, no clock.
func start_practice(dev: String, role: String = "ranger") -> void:
	tut_lesson = -1
	practice_role = role if role in UiText.all_classes() else "ranger"   # any class (#115; a hidden one, #242, only from
                                                                  # tools: the practice screen has no card for it)
	var d := dev if controls.has(dev) else "kb1"
	var card := "goalie" if int(Settings.val("drill")) == 4 else practice_role   # #103: the Goalie drill puts you in goal
	joined = [{"device": d, "team": 0, "role": card, "tag": "P1", "hand": Settings.hand(d), "skins": Settings.skins_of(d)}]
	_start_match(true)


## The tutorial (#398): lesson `lesson` (Tutorial.Lesson) as a practice match on `dev`; `all`: the rest follow it.
func start_tutorial(dev: String, lesson: int, all: bool = false) -> void:
	tut_lesson = clampi(lesson, 0, Tutorial.NAMES.size() - 1)
	tut_all = all
	practice_role = "ranger"   # (Claude's pick: the medium, the usual centre, no aim or timing in its passive)
	var d := dev if controls.has(dev) else "kb1"
	joined = [{"device": d, "team": 0, "role": "ranger", "tag": "P1", "hand": Settings.hand(d), "skins": Settings.skins_of(d)}]
	Settings.change("tut_hint", false)   # (the front menu's "new here?" line has done its job)
	_start_match(true)


## The lesson on now is over (done, or skipped from the pause menu): the next one ("All in order"), else the tutorial menu
## with the next lesson in focus.
func tut_next() -> void:
	var nxt := tut_lesson + 1
	if tut_all and nxt < Tutorial.NAMES.size():
		start_tutorial(_tut_dev(), nxt, true)
		return
	enter_menu("tutorial")
	menus.focus_on("tut_%d" % nxt if nxt < Tutorial.NAMES.size() else "tut_all")


func _tut_dev() -> String:
	return String(players[0].device) if not players.is_empty() else "kb1"


## A tick of the tutorial's lesson for the HUD: its card, a toast per goal ticked or hint, the camera behind the person
## when the lesson moved them, and once it's done the banner and then the next lesson.
func _tut_tick() -> void:
	var dev := _tut_dev()
	if tut.moved != _tut_seen[2]:
		_tut_seen[2] = tut.moved
		split.reset_behind(m, tut.lesson == Tutorial.Lesson.SHOOTING)
		_mark_prev()
	if tut.ticks != _tut_seen[0]:
		_tut_seen[0] = tut.ticks
		hud.toast(tut.tick_text, UiTheme.GOLD, 1.2)
	elif tut.says != _tut_seen[1]:
		_tut_seen[1] = tut.says
		var key := ""
		if tut.say_row != "":
			var row := UiText.control(tut.say_row)
			key = UiText.keys(row, dev).get_slice("|", 0).to_upper()
		var say := UiText.by_device(tut.say_text, dev)   # #465: the words of the device in use
		hud.toast(say % key if say.contains("%s") else say, UiTheme.TEXT, 1.6)
	var card := tut.card()
	card.lines = (card.lines as Array).map(func(l: String) -> String: return UiText.by_device(l, dev))
	hud.tutorial_card(card, dev)
	if tut.done and tut.done_t <= 1.0 / 60.0 + 0.0001:
		var last := tut_lesson + 1 >= Tutorial.NAMES.size()
		hud.banner("%s DONE" % String(Tutorial.NAMES[tut.lesson]).to_upper(), UiTheme.GOLD,
				"Next: " + String(Tutorial.NAMES[tut_lesson + 1]) if tut_all and not last else ("That's the basics. Have fun!"
				if last else "Nice work."), UiTheme.TEXT, Tutorial.DONE_WAIT)
	if tut.done and tut.done_t >= Tutorial.DONE_WAIT:
		tut_next()


func pause() -> void:
	if mode != Mode.MATCH:
		return
	mode = Mode.PAUSE
	_board_devs.clear()
	show_board(false)
	hud.show_mode("pause")
	menus.update_online(online_info())
	menus.tour_labels(tour_on, tour_guest)
	menus.cup_labels(cup.on, cup.guest)   # #563
	menus.party_labels(party)   # #553
	menus.pause_spot_row(drill != null and drill.resets)   # (dev note 12-18: the Shooting drill's spot)
	menus.pause_tutorial(tut != null)   # #398: SKIP LESSON
	menus.pause_people(net.people.any())   # #551
	menus.show_screen("pause")
	_update_mouse()


func resume() -> void:
	if mode != Mode.PAUSE:
		return
	mode = Mode.MATCH
	if drill != null and drill.resets and m != null:
		var was := drill.reset_count
		drill.repick(m, ShotDrill.pick)   # dev note 12-18: a spot picked on the pause menu, the shooter there now
		if drill.reset_count != was:
			split.reset_behind(m, true)
			_mark_prev()
			_drill_hud()
	hud.show_mode("match")
	menus.show_screen("")
	_mouse_hold = false
	_update_mouse()


func rematch() -> void:
	if watch != null:
		start_watch(watch.path)
		return
	if tour_on:
		tour_next()
		return
	if cup.on:
		cup.next()
		return
	_start_match(practice)


# --- a recorded match (#349, the owner: "Give me a way to view a bot match between two perfect teams") ---

## Plays a recorded match back with the usual camera, HUD, sounds and goal replays. One that can't be shown says why.
func start_watch(path: String = WatchMatch.PERFECT) -> void:
	var w := WatchMatch.new()
	var why := w.open(path)
	if why != "":
		if mode != Mode.MENU:
			enter_menu()
		menus.notice("CAN'T SHOW THIS MATCH", why)
		return
	_start_match(false, w.setup())
	hud.banner("PERFECT v PERFECT" if path == WatchMatch.PERFECT else "RECORDED MATCH", UiTheme.GOLD, "Two teams that look ahead before every move"
			if path == WatchMatch.PERFECT else "", UiTheme.TEXT, 1.8)


## What a press does: pause, back, on, speed (round again), faster, slower, leave. True when the match is gone.
func _watch_press(what: String, click: bool = false) -> bool:
	if watch == null or mode != Mode.MATCH or ending != null:
		return false
	if click:
		swallow()
	match what:
		"pause":
			watch.paused = not watch.paused
		"back":
			_watch_jump(watch.at - WatchMatch.JUMP)
		"on":
			_watch_jump(watch.at + WatchMatch.JUMP)
		"speed":
			watch.step_speed(1, true)
		"faster":
			watch.step_speed(1)
		"slower":
			watch.step_speed(-1)
		"leave":
			enter_menu("learn")
			menus.focus_on("watch")
			return true
	return mode != Mode.MATCH


func _watch_presses(presses: Dictionary) -> bool:
	var got: Array[String] = []
	for dev in presses:
		for p in presses[dev]:
			if dev == "kb1" and p == "pause":
				got.append("leave")                # (Esc, the keyboard's pause and back in one)
			elif WATCH_PRESSES.has(p) and not (dev == "kb1" and p == "factions"):
				got.append(WATCH_PRESSES[p])
	for k in WATCH_ARROWS:
		var down := Input.is_physical_key_pressed(k) and not Controls.muted
		if down and not _watch_keys.get(k, false):
			got.append(WATCH_ARROWS[k])
		_watch_keys[k] = down
	for what in got:
		if _watch_press(what):
			return true
	return false


## A tick of the game while a recorded match is on: the next tick or two of it, or none.
func _watch_tick(dt: float) -> void:
	var n := watch.due()
	if n > 0:
		_mark_prev()
	for k in n:
		var evs: Variant = watch.next(m)
		if evs == null:
			break
		_after_tick(dt, evs)
		if mode != Mode.MATCH or ending != null:
			break
	if mode == Mode.MATCH and ending == null and watch.at_end():
		_show_over()
	watch_bar.show_at(watch)


## Straight to another moment: everything drawn there at once, what was on the way neither seen nor heard.
func _watch_jump(t: int) -> void:
	_end_replay()
	replay.reset()
	ward.clear()
	moments.clear()
	if hats != null:
		hats.clear()
	if tracks != null:
		tracks.clear()
	hud.begin(m.factions, false)
	watch.jump(m, t)
	_mark_prev()
	for s in m.skaters:
		_prev_out[s.id] = false
	_goals_seen = m.score[0] + m.score[1]
	_last_phase = m.phase
	_last_ot = m.overtime
	falling.clear()
	_charge_was.clear()
	audio.jumped()
	cam.jump(m.puck.pos)
	watch_bar.show_at(watch)
	if watch.at_end() or m.phase == Match.Phase.OVER:
		_show_over()


# --- the tournament (#306; the data is Tournament, the screens TournamentView) ---

## The front menu's TOURNAMENT: the run kept from last time if there is one, else a new one. Kept in user:// between matches,
## for a plain launch only (Settings.keeps_file: runs with user args never read or write it).
func tour_open() -> void:
	if tour == null and Settings.keeps_file():
		tour = Tournament.read()
	menus.show_screen("tour_home" if tour_going() else "tour_start")


func tour_going() -> bool:
	return tour != null and not tour.over()


## The start screen's BEGIN: a new run in place of any other.
## difficulty: the bots' level for the whole run (#330, the start screen's Bots row; 1 Expert ... 4 Easy).
func tour_begin(p_roles: Array, lord: int, faction: String, dev: String, difficulty: int = 1) -> void:
	tour = Tournament.begin(randi() & 0x7fffffff, p_roles, lord, faction, difficulty)
	for k in 2:
		if not String(tour_mates[k]).begins_with("net"):   # (friends who are in stay in)
			tour_mates[k] = ""
	_tour_keep()
	menus.last_dev = dev
	menus.show_screen("tour_bracket")
	_tour_tell("tour_bracket")


func _tour_keep() -> void:
	if tour_guest or not Settings.keeps_file():
		return
	if tour_going():
		tour.write()
	else:
		Tournament.forget()


## The devices that could take a teammate: every one plugged in but the one in use, and the friends' online (#318).
func tour_devices() -> Array:
	var out := controls.keys()
	out.erase(menus.last_dev if not menus.last_dev in tour_mates else "")
	out.append_array(_tour_guests.keys())
	return out


# --- the tournament online (#318, the owner: "can you add online multiplayer support for tournament?") ---
#
# The run is the host's: its PC keeps it, plays every step and tells the others (TOUR). Up to two friends are its teammates, who
# see the same bracket and camp, and play their skaters as in any online match (START, snapshots, intents). A guest only
# asks (TOUR_ASK): a teammate to play, or a card for it out of the one purse; the host decides and tells everybody.

## The bracket's INVITE ONLINE / STOP INVITING. "" or what went wrong.
func tour_invite() -> String:
	if net.is_host():
		net.stop("The host closed the tournament to friends.")
		_tour_guests.clear()
		for k in 2:
			if String(tour_mates[k]).begins_with("net"):
				tour_mates[k] = ""
		menus.tour_view.refresh()
		return ""
	var err := net.host(int(Settings.val("net_port")))
	if err != "":
		menus.notice("CAN'T HOST", err)
		return err
	_tour_guests.clear()
	menus.tour_view.refresh()
	if net.steam.on:
		menus.show_screen("invite")   # #532: straight to the friends list (back: the bracket)
	return ""


## Hosting a run, between its matches.
func tour_shared() -> bool:
	return net.is_host() and tour != null and not tour_guest and mode == Mode.MENU


## What every PC gets. go: the screen they should all be on now, "": wherever each of them is.
func tour_message(go: String = "") -> Dictionary:
	var who_is := {"": net.pc_name("")}
	for d in tour_mates:
		if String(d).begins_with("net"):
			who_is[String(d).get_slice(":", 0)] = net.pc_name(String(d))
	return {"run": tour.to_dict(), "mates": tour_mates.duplicate(), "go": go, "names": who_is}


func _tour_tell(go: String = "") -> void:
	if net.is_host() and tour != null and not tour_guest:
		net.send_tour(tour_message(go))
		_tour_say(go)


func _tour_say(go: String) -> void:
	net.say("tour: round %d, gold %d, cards %s, mates %s, go %s, roles %s, bots %s" % [tour.round_now(), tour.gold,
			str(tour.cards).replace(" ", ""), str(tour_mates).replace(" ", ""), go if go != "" else "-",
			",".join(PackedStringArray(tour.my_roles)), Net.difficulty_text(tour.difficulty)])


## Net (a guest): the host's run as it is now.
func net_tour(d: Dictionary) -> void:
	var run := Tournament.from_dict(d.get("run", {}))
	var mates: Variant = d.get("mates", [])
	if run == null or not mates is Array or mates.size() != 2:
		return
	var go := String(d.get("go", ""))
	if not go in ["", "tour_camp", "tour_bracket", "tour_end"] or (go == "tour_camp" and run.night.is_empty()):
		go = "tour_bracket"
	tour_mates = [String(mates[0]), String(mates[1])]
	if go == "" and mode != Mode.MENU:
		return   # (somebody came or went while the match is on)
	_tour_guest_begin(run)
	_tour_say(go)
	if mode != Mode.MENU or not menus.screen.begins_with("tour_"):
		enter_menu(go if go != "" else "tour_bracket")
	elif go != "" and go != menus.screen:
		menus.show_screen(go)
	else:
		menus.tour_view.refresh()
	if not _tour_claimed:
		_tour_claimed = true
		var free := tour_mates.find("")
		if free >= 0 and not (tour_is_mine(1) or tour_is_mine(2)):   # (#529: back after a drop, it has its teammate)
			tour_take(free)


func _tour_guest_begin(run: Tournament) -> void:
	if not tour_guest:
		_tour_own = tour
		_tour_claimed = false
	tour_guest = true
	tour = run


func _tour_guest_end() -> void:
	_tour_guests.clear()
	if net.online() or tour_guest:
		for k in 2:
			if String(tour_mates[k]).begins_with("net") or tour_guest:
				tour_mates[k] = ""
	if tour_guest:
		tour_guest = false
		tour = _tour_own
		_tour_own = null


## A guest: this PC's person takes teammate `k`, or gives it up.
func tour_take(k: int) -> void:
	var dev: String = "fake0" if fake_humans > 0 else menus.last_dev
	net.ask_tour(dev, {"take": k, "hand": Settings.hand(dev), "skins": Settings.skins_of(dev)})


## Whether skater `k` (0 the host's own, 1 and 2 the teammates) is played from this PC.
func tour_is_mine(k: int) -> bool:
	if not tour_guest:
		return k == 0
	return k > 0 and net.local_device(String(tour_mates[k - 1])) != ""


## #330: the skater this PC's person plays in the run (0 the host's, 1 or 2 a teammate), -1: none (a guest without one).
func tour_my_spot() -> int:
	for k in 3:
		if tour_is_mine(k):
			return k
	return -1


## #330 (Sean: "everyone should be able to select characters when in hosted tournament mode"): the bracket's YOUR CLASS
## steps the class of the skater this PC's person plays, between matches, kept for the matches after. The host (or a run
## alone) changes it at once and tells everyone; a guest asks the host for the teammate it plays.
func tour_step_role(dir: int) -> void:
	var k := tour_my_spot()
	if tour == null or k < 0 or mode != Mode.MENU or tour.over():
		return
	var all := UiText.classes()
	var to: String = all[wrapi(all.find(tour.my_roles[k]) + dir, 0, all.size())]
	if tour_guest:
		net.ask_tour(net.local_device(String(tour_mates[k - 1])), {"role": to, "spot": k})
		return
	if tour.set_role(k, to):
		_tour_keep()
		_tour_tell()


## Who plays teammate `k`, in a word or two.
func tour_who(k: int) -> String:
	var dev := String(tour_mates[k])
	if dev == "":
		return "Bot"
	var nm := net.pc_name(dev)   # #532
	if tour_guest:
		return "You" if net.local_device(dev) != "" else (nm if nm != "" else ("Friend" if dev.begins_with("net") else "The host's"))
	if nm != "" and dev.begins_with("net"):
		return nm
	return "Friend online" if dev.begins_with("net") else Controls.label_for(dev)


## Net (the host): a guest's device `who` asks for a teammate (take: which) or a card for the one it plays (buy: page and
## place, card: its id, so a card dealt away meanwhile isn't bought by mistake).
func tour_asked(who: String, d: Dictionary) -> void:
	if tour == null or tour_guest:
		return
	_tour_guests[who] = true
	if d.has("take"):
		var k := int(d.take)
		if k < 0 or k > 1:
			return
		if tour_mates[k] == who:
			tour_mates[k] = ""
		elif tour_mates[k] == "":
			if tour_mates[1 - k] == who:
				tour_mates[1 - k] = ""
			tour_mates[k] = who
	elif d.has("role") and tour_shared():   # #330: the class of the teammate it plays
		var k := int(d.get("spot", -1))
		if k < 1 or k > 2 or tour_mates[k - 1] != who or not tour.set_role(k, String(d.role)):
			return
		_tour_keep()
	elif d.has("buy") and tour_shared():
		var i := int(d.buy)
		var mates := tour.page(1)
		if i < 0 or i >= mates.size() or String(mates[i][1]) != String(d.get("card", "")) \
				or tour_mates[int(mates[i][0]) - 1] != who or not tour.buy(1, i):
			return
		_tour_keep()
	_tour_tell()
	if tour_shared():
		menus.tour_view.refresh()


## Net (the host): a PC left; bots take its teammates.
func tour_peer_left(pre: String) -> void:
	for dev in _tour_guests.keys():
		if String(dev).begins_with(pre):
			_tour_guests.erase(dev)
	var was := tour_mates.duplicate()
	for k in 2:
		if String(tour_mates[k]).begins_with(pre):
			tour_mates[k] = ""
	if was != tour_mates:
		_tour_tell()
	if tour_shared():
		menus.tour_view.refresh()


## Why card `i` of page `p` can't be bought from this PC, "" when it can.
func tour_cannot_buy(p: int, i: int) -> String:
	if tour_guest and i >= 0 and i < tour.page(p).size() and not tour_is_mine(int(tour.page(p)[i][0])):
		return "Not for you: the host buys this one."
	return tour.cannot_buy(p, i)


## Tools: --host --tour: a run open to friends from the start; once --start-when of them play teammates it plays, wins, camps
## until a guest has bought a card, plays on, and quits a little into the second match.
func _tour_test_begin(port: int) -> void:
	tour = Tournament.begin(7, ["ranger", "heavy", "rogue"], 2, "greenskins", int(Settings.val("difficulty")))   # (#330: --difficulty=)
	tour.gold = 500
	enter_menu("tour_bracket")
	if net.host(port) != "":
		print("net: can't host")
	menus.tour_view.refresh()
	_tour_test = 0.0


func _tour_test_tick(dt: float) -> void:
	if tour_guest:
		if mode == Mode.MENU and menus.screen == "tour_camp":
			_tour_test += dt
			_tour_test_class()
			if _tour_test > 1.5:
				_tour_test = -1000.0
				for i in 3:
					if tour_cannot_buy(1, i) == "":
						tour_buy(1, i)
						break
		return
	var online := tour_mates.filter(func(x): return String(x).begins_with("net")).size()
	if mode == Mode.MATCH:
		if tour.round_now() == 0 and m.phase == Match.Phase.PLAY and m.clock < 0.5 and m.score[0] <= m.score[1]:
			m.score[0] = m.score[1] + 2   # (the run has to go on)
		_tour_test = 0.0
		return
	_tour_test += dt
	if mode == Mode.OVER and _tour_test > 1.5:
		_tour_test = 0.0
		tour_next()
	elif mode == Mode.MENU and menus.screen == "tour_camp":
		_tour_test_class()
		if _tour_test > 3.0 and int(tour.night.bought[1]) >= 0 or _tour_test > 12.0:
			tour_play("fake0")
			quit_soon(6.0)
	elif mode == Mode.MENU and online >= maxi(_start_when, 1) and tour.round_now() == 0:
		tour_play("fake0")


## Tools (#330): at the camp, once the person here plays a skater, it changes class one step (logged for net_check.py).
func _tour_test_class() -> void:
	var k := tour_my_spot()
	if _tour_test_role or k < 0 or _tour_test < 0.5:
		return
	_tour_test_role = true
	var all := UiText.classes()
	net.say("test: skater %d asks for %s" % [k, all[wrapi(all.find(tour.my_roles[k]) + 1, 0, all.size())]])
	tour_step_role(1)


## The bracket screen: who plays teammate `k` steps through a bot and the devices the other teammate hasn't got.
func tour_step_mate(k: int, dir: int) -> void:
	var list := [""] + tour_devices()
	if tour_mates[1 - k] != "":
		list.erase(tour_mates[1 - k])
	tour_mates[k] = list[wrapi(list.find(tour_mates[k]) + dir, 0, list.size())]
	_tour_tell()


## PLAY: the next match. Whoever pressed it is P1 (a teammate's device only if it is the only one left).
func tour_play(dev: String) -> void:
	if tour == null or tour.rival() < 0 or tour_guest:
		return
	if dev in tour_mates or not (controls.has(dev) or dev.begins_with("fake")):
		var free := controls.keys().filter(func(d): return not d in tour_mates)
		dev = free[0] if not free.is_empty() else dev
	joined.clear()
	var devs: Array = [dev] + tour_mates
	for k in 3:
		var online := String(devs[k]).begins_with("net")
		if devs[k] != "" and (online or controls.has(devs[k]) or String(devs[k]).begins_with("fake")) and not (k > 0 and devs[k] == dev):
			joined.append({"device": devs[k], "team": 0, "spot": k, "role": tour.my_roles[k], "picked": tour.my_roles[k],
					"tag": "P%d" % (joined.size() + 1), "hand": net.remote_hand(devs[k]) if online else Settings.hand(devs[k]),
					"skins": saved_skins(devs[k])})
	if not tour_on:
		_tour_was = factions.duplicate()
	tour_on = true
	tour_at_start = tour.to_dict()
	var others := UiText.faction_ids()
	others.erase(tour.faction)
	factions = [tour.faction, others[0]]
	name_people()
	var people := {}
	for i in joined.size():
		var j: Dictionary = joined[i]
		people[int(j.spot)] = {"device": j.device, "tag": j.tag, "name": String(j.get("name", "")), "index": i, "hand": hand_of(j), "skin": skin_of(j)}
	_start_match(false, {"lines": [tour.my_roles.duplicate(), (tour.teams[tour.rival()].roles as Array).duplicate()],
			"people": people, "rules": rules_wanted(), "difficulty": tour.difficulty})


## _start_match, as the match is made: the rival's strength and skill, and a puck of its own for each round. (The bots'
## level is the run's, #330, picked on the start screen: tour_play's setup; the stars say how good a rival is on top of it.)
func _tour_prepare() -> void:
	var foe: Dictionary = tour.teams[tour.rival()]
	tour_log = {"round": tour.round_now() + 1, "rival": Tournament.team_name(int(foe.lord)), "strength": foe.strength,
			"skill": foe.skill, "teamwork": foe.teamwork}
	m.rng.seed = hash("match %d %d" % [tour.seed_, tour.round_now()])
	Tournament.prepare(m, 1, foe, tour.round_now())
	tour_log["gold"] = tour.gold   # #312: the camp's purse and cards
	tour_log["cards"] = tour.cards.duplicate(true)
	tour_log["odds"] = tour.odds()
	for k in 3:
		Camp.equip(m.skaters[k], tour.cards[k])
	net.say("tour match: round %d, rival %s, forms %s, boons %s" % [tour.round_now(), tour_log.rival,
			str(m.skaters.map(func(s): return "%.3f" % float(s.stats().top))).replace(" ", ""),
			str(m.skaters.map(func(s): return s.boon)).replace(" ", "")])


## A tournament match is over: the round is settled and kept at once, at the final horn, so closing the game here loses
## nothing (a friend's PC: with the final score). What its score screen says goes in _tour_end.
func _tour_settle() -> void:
	if not tour_on or not _tour_end.is_empty():
		return
	var foe := tour.lord_of(tour.rival())
	var round_ := String(Tournament.ROUNDS[tour.round_now()])
	var points := 0   # #312: the purse: the best total score among the people here, and whether one of them was the match's best
	for id in match_people:   # (friends online too, #318)
		points = maxi(points, m.box.points(id))
	if not tour.settle(m.score[0], m.score[1], m.overtime, points, match_people.has(m.box.mvp(0))):
		return   # (a draw: there are none, sudden death; it would be played again)
	_tour_keep()
	var mine: bool = m.score[0] > m.score[1]
	_tour_end = ["%s WIN" % Tournament.team_name(tour.my_lord if mine else foe).to_upper(), UiTheme.team(0 if mine else 1),
			"%d  -  %d" % [m.score[0], m.score[1]], "%s%s" % [round_, ", after overtime" if m.overtime else ""]
			+ ("" if tour.night.is_empty() else ".  %d gold won" % (int(tour.night.pay) + int(tour.night.tips) + int(tour.night.best)))]


## CONTINUE on the final score: the camp (#312), then the bracket with the round's results; or how it ended.
func tour_next() -> void:
	var to := "tour_end" if tour.over() else ("tour_bracket" if tour.night.is_empty() else "tour_camp")
	enter_menu(to)
	_tour_tell(to)


## The camp's presses (CampView), each kept at once. False: it can't be had.
func tour_buy(page: int, i: int) -> bool:
	if tour_guest:   # (the host does it, and its answer draws it)
		var can := tour_cannot_buy(page, i) == ""
		if can:
			var c: Array = tour.page(page)[i]
			net.ask_tour(net.local_device(String(tour_mates[int(c[0]) - 1])), {"buy": i, "card": String(c[1])})
		return can
	var done := tour.buy(page, i)
	if done:
		_tour_keep()
		_tour_tell()
	return done


func tour_redeal() -> bool:
	var done := not tour_guest and tour.redeal()
	if done:
		_tour_keep()
		_tour_tell()
	return done


## enter_menu: out of a tournament match. True when the final score is being left for the front menu: the bracket first.
func _tour_leave(screen: String) -> bool:
	if not tour_on:
		return false
	if mode == Mode.OVER and screen == "front" and not tour_guest:
		tour_next()
		return true
	tour_on = false
	tour_log = {}
	factions = _tour_was.duplicate()
	joined.clear()
	menus.tour_labels(false)
	return false


# --- join screen ---

func enter_lobby() -> void:
	party.match_over()   # #553
	_leave_match()
	build_arena(_arena_wanted())
	if practice:
		joined.clear()   # the practice player isn't waiting on the join screen
	practice = false
	if not net.is_client():
		for j in joined:
			j["btn"] = -1   # everyone's cursor back on their skater
	mode = Mode.LOBBY
	hud.show_mode("lobby")
	party.entered()
	menus.show_screen("party" if party.on() else "lobby")
	menus.join_hint("")
	_sure_at = -1.0
	_open_stage()
	net.lobby_entered()
	_refresh_lobby()
	_update_mouse()


## The join screen's skaters go up at centre ice (#251), with their own camera.
func _open_stage() -> void:
	_lobby_shown = []   # (drawn afresh)
	if stage != null and stage is PartyStage != party.on():
		_close_stage()
	if stage == null:
		stage = PartyStage.new() if party.on() else JoinStage.new()
		stage.now = stage_now
		add_child(stage)


## ... and go away with everything they loaded, the broadcast camera back behind the menus (a match then takes its own).
func _close_stage() -> void:
	if stage == null:
		return
	remove_child(stage)
	stage.queue_free()   # (at the end of the frame: a match built meanwhile finds its models still loaded)
	stage = null
	cam.make_current()


## The compendium's 3D skater (Menus.show_screen): up while that screen is, gone with its models when it isn't.
func show_class_stage(up: bool) -> void:
	if up and class_stage == null:
		class_stage = ClassStage.new()
		class_stage.now = stage_now
		add_child(class_stage.easel())   # (a world of its own, #286)
		get_viewport().disable_3d = true   # (the book covers the arena: don't draw it underneath)
	elif not up and class_stage != null:
		var easel := class_stage.get_viewport()
		remove_child(easel)
		easel.queue_free()
		class_stage = null
		get_viewport().disable_3d = false


## The join screen's Start: whoever pressed it joins first if nobody has. Online, only the host starts.
func lobby_start(dev: String) -> void:
	if net.is_client() or party.on():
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


## The join screen's arena plank (#51): the next arena (dir -1: the one before), saved as the settings screen's change is,
## and put up round the skaters. A client's does nothing: the host picks.
func step_arena(dir: int = 1) -> void:
	if net.is_client():
		return
	if Settings.change("arena", Settings.stepped("arena", dir)):
		setting_changed("arena")


## The join screen's Bots row (#271): the next bot level (dir -1: the one before; Expert, Hard, Normal, Easy), saved as
## the settings screen's change is. A client's does nothing: the host picks, as with the arena.
func step_difficulty(dir: int = 1) -> void:
	if net.is_client():
		return
	if Settings.change("difficulty", Settings.stepped("difficulty", dir)):
		setting_changed("difficulty")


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


## Where a person is in the join screen's flow (#251): "side" (left / right picks it, A goes on), "spot" (left / right
## along the side's free spots), "class" (left / right walks the classes, A confirms) or "ready" (down, or A, to START).
## An entry set by hand (tools, --quick) is ready.
static func step_of(j: Dictionary) -> String:
	return String(j.get("step", "ready"))


## A side's spots as they stand in the picture, left to right (JoinStage): its goal on the outside, then inward.
const SPOT_ORDER := [[3, 0, 1, 2], [2, 1, 0, 3]]


## A person's spot on their side: 0, 1, 2 or 3 (the goal). An entry set by hand (tools, --quick, practice) has none yet:
## it takes the goal for a goalie, else the place its class has in the usual line-up, else the first free one.
func spot_of(j: Dictionary) -> int:
	if j.has("spot"):
		return int(j.spot)
	var team := int(j.team)
	var want := 3 if String(j.role) == "goalie" else ROLES.find(String(j.role))
	if want < 0 or not holder(team, want, j).is_empty():
		for k in 3:
			if holder(team, k, j).is_empty():
				want = k
				break
	j["spot"] = maxi(want, 0)
	return int(j.spot)


## The person (other than `skip`) on this spot, or {}: a bot's there.
func holder(team: int, place: int, skip: Dictionary = {}) -> Dictionary:
	for j in joined:
		if int(j.team) == team and int(j.get("spot", -1)) == place and not is_same(j, skip):
			return j
	return {}


## The first spot on a side no other person has: `near` if it's free, else a skater's, else the goal; -1: all taken.
func _free_spot(team: int, skip: Dictionary = {}, near: int = -1) -> int:
	for k in [near, 0, 1, 2, 3]:
		if k >= 0 and holder(team, k, skip).is_empty():
			return k
	return -1


## The class of the bot that has this place while no person does: the one picked for it (#200; practice ignores the
## picks), else the usual line-up's.
func bot_role(team: int, place: int) -> String:
	if place == 3:
		return "goalie"
	var pk := "" if practice else String(bot_picks[team][place])
	return pk if pk != "" else String(ROLES[place])


## Puts a person on a spot (the bot there steps aside): they play the class they chose before, else the bot's. False when
## another person has it.
func _stand(me: Dictionary, team: int, place: int) -> bool:
	if place < 0 or place > 3 or not holder(team, place, me).is_empty():
		return false
	me["team"] = team
	me["spot"] = place
	var picked := String(me.get("picked", ""))
	me["role"] = "goalie" if place == 3 else (picked if picked != "" else bot_role(team, place))
	return true


## A device joins (A / Space): on the side with fewer people (team 0 on a tie), at the side step, on that side's first
## free spot. Four people a side at most, one of them in goal.
func join(device: String) -> void:
	if not _person(device).is_empty():
		return
	for j in joined:
		spot_of(j)
	var team := 0 if _team_count(0) <= _team_count(1) else 1
	if _free_spot(team) < 0:
		team = 1 - team
	if _free_spot(team) < 0:
		return
	var me := {"device": device, "team": team, "role": "", "tag": _free_tag(), "btn": -1, "step": "side", "picked": "",
			"hand": saved_hand(device), "skins": saved_skins(device)}
	_stand(me, team, _free_spot(team))
	joined.append(me)


## Puts each joined person's name in their entry (#532; the host, for every PC): their PC's Steam name, a second person on it
## "<name> 2". Without one they stay P1, P2 ...
func name_people() -> void:
	if net.is_client():
		return   # (the host's came with them)
	var n := {}
	for j in joined:
		var nm := net.pc_name(String(j.device))
		if nm == "":
			j.erase("name")
			continue
		var pc := String(j.device).get_slice(":", 0) if String(j.device).begins_with("net") else ""
		n[pc] = int(n.get(pc, 0)) + 1
		j["name"] = nm if n[pc] == 1 else "%s %d" % [nm.left(SteamLink.NAME_MAX - 2), n[pc]]


## Tools: who plays what, by name: "3 Max, 4 Sean".
func names_text() -> String:
	var ids := names.keys()
	ids.sort()
	return ", ".join(PackedStringArray(ids.map(func(id: int) -> String: return "%d %s" % [id, names[id]])))


## What a person is called on screen: their name, or "P1" ...
static func called(j: Dictionary) -> String:
	var nm := str(j.get("name", ""))
	return nm if nm != "" else String(j.get("tag", ""))


## The first of P1, P2 ... nobody has.
func _free_tag() -> String:
	for n in range(1, 9):
		if not joined.any(func(j: Dictionary) -> bool: return j.tag == "P%d" % n):
			return "P%d" % n
	return ""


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


## X / H on the join screen (#44): the person switches to the other side from the one their panel shows, kept for next
## time (this PC's devices in Settings; another PC keeps its own when the join screen comes back, Game.net_lobby).
func _switch_hand(me: Dictionary) -> void:
	me["hand"] = -hand_of(me)
	var dev := String(me.device)
	if dev.begins_with("net"):
		net.set_remote_hand(dev, float(me.hand))
	else:
		Settings.set_hand(dev, float(me.hand))


## The skins a device's person picked (#361), {look: skin}: this PC's from Settings, another PC's what it sent (Net).
func saved_skins(dev: String) -> Dictionary:
	if dev.begins_with("net"):
		return net.remote_skins(dev)
	return Settings.skins_of(dev)


## The look a joined person's class has on their side now ("greenskins_rogue"): their skins go by it.
func look_of(j: Dictionary) -> String:
	var t := clampi(int(j.get("team", 0)), 0, 1)
	return "%s_%s" % [factions[t] if t < factions.size() else "realm", String(j.get("role", ""))]


## The skin a joined person wears (#361): their pick for their class's look, else its default (Skins).
func skin_of(j: Dictionary) -> String:
	var look := look_of(j)
	return Skins.pick(look, String((j.get("skins", {}) as Dictionary).get(look, "")))


## L / Y on the join screen (#361): the person's class goes to its next skin, kept for next time (this PC's devices in
## Settings; another PC's with the host, and that PC keeps it when the join screen comes back, Game.net_lobby).
func _step_skin(me: Dictionary) -> void:
	var look := look_of(me)
	if not Skins.has_choice(look):
		return
	var next := Skins.step(look, skin_of(me), 1)
	var picks: Dictionary = (me.get("skins", {}) as Dictionary).duplicate()
	picks[look] = next
	me["skins"] = picks
	var dev := String(me.device)
	if dev.begins_with("net"):
		net.set_remote_skins(dev, picks)
	else:
		Settings.set_skin(dev, look, next)


## The side step: the person moves across to `team`, to the same spot there if it's free. False when it's the side they're
## on or every spot there has a person.
func _to_team(me: Dictionary, team: int) -> bool:
	return team != int(me.team) and _stand(me, team, _free_spot(team, me, spot_of(me)))


## The spot step: the next spot along the side that nobody else has, the way the picture shows them (dir +1 right, -1
## left). The ends stop.
func _step_spot(me: Dictionary, dir: int) -> void:
	var order: Array = SPOT_ORDER[int(me.team)]
	var i := order.find(spot_of(me)) + dir
	while i >= 0 and i < order.size():
		if _stand(me, int(me.team), int(order[i])):
			return
		i += dir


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


## #200: a bot's class steps (dir +1 / -1) through every class (UiText.classes(), no goalie), round and round: the bot on
## team `team`'s place `place` plays it (bot_picks) whenever no person has that spot. No other bot changes. A client's goes
## to the host as a press.
func step_bot(team: int, place: int, dir: int, dev: String = "") -> void:
	if team < 0 or team > 1 or place < 0 or place > 2:
		return
	if net.is_client():
		var d := dev if dev != "" else (menus.last_dev if controls.has(menus.last_dev) else "kb1")
		net.send_press(d, ["bot%d%d_%s" % [team, place, "next" if dir > 0 else "prev"]])
		return
	if not holder(team, place).is_empty():
		return   # (a person has that spot)
	var list := UiText.classes()
	var i := list.find(bot_role(team, place))
	i = wrapi((i if i >= 0 else 0) + (1 if dir > 0 else -1), 0, list.size())
	bot_picks[team][place] = list[i]
	if mode == Mode.LOBBY:
		_refresh_lobby()


## The mouse on the join screen (#251), for the keyboard's person: presses from a click, "spot<team><place>" (take that
## spot, joining first if they haven't; then their class), "class_prev" / "class_next" (the arrows on their own plank).
##
## On a PC played with one gamepad (#531) the click is that person's.
func mouse_press(what: String) -> void:
	if party.seek.frozen():   # #553
		party.seek.cancel_here()
		return
	var dev := "kb1"
	var pads := pads_in()
	if _person(net.my_device("kb1")).is_empty() and not pads.is_empty():
		if pads.size() > 1:
			return
		dev = pads[0]
	if net.is_client():
		net.send_press(dev, [what], Settings.hand(dev), Settings.skins_of(dev))
	elif mode == Mode.LOBBY:
		_lobby_input({dev: [what] as Array[String]})


## This PC's gamepads with a person on the join screen.
func pads_in() -> Array:
	var out := []
	for j in joined:
		var d := net.local_device(String(j.device))
		if d.begins_with("pad"):
			out.append(d)
	return out


## #531 (Sean: "I pressed a key on my keyboard while being already connected with my controller and it made a 4th player
## by mistake"): takes out of this PC's presses the joins nobody meant. With a person on a gamepad here, the keyboard
## joins at the second press within SURE_SECS (the join screen says so after the first). And two gamepads pressing A in the
## same tick are one, which Steam or a driver shows twice: only the first counts. now: seconds.
func sure_joins(presses: Dictionary, now: float) -> void:
	var pads := pads_in()
	var pressed := ""
	for dev in presses:
		var p: Array = presses[dev]
		if not "join" in p:
			continue
		var is_in := not _person(net.my_device(dev)).is_empty()
		if String(dev).begins_with("pad"):
			if not is_in and (pressed != "" or pads.any(func(d: String) -> bool: return d != dev and "join" in presses.get(d, []))):
				p.erase("join")
			pressed = dev
		elif not is_in and not pads.is_empty():
			var gap := now - _sure_at
			if _sure_at >= 0.0 and gap <= SURE_SECS and gap >= SURE_GAP:
				_sure_at = -1.0
				menus.join_hint("")
			else:
				p.erase("join")
				if _sure_at < 0.0 or gap > SURE_SECS:
					_sure_at = now
				menus.join_hint("Press Space again to add a second player on the keyboard")
	if _sure_at >= 0.0 and now - _sure_at > SURE_SECS:
		_sure_at = -1.0
		menus.join_hint("")


## #200: a person's cursor on a bot is btn BOT_CURSOR - (team * 3 + place); these read it back ([-1, -1] when
## the cursor is elsewhere).
const BOT_CURSOR := -10


static func bot_cursor(team: int, place: int) -> int:
	return BOT_CURSOR - (team * 3 + place)


static func bot_at(btn: int) -> Vector2i:
	if btn > BOT_CURSOR or btn < BOT_CURSOR - 5:
		return Vector2i(-1, -1)
	var i := BOT_CURSOR - btn
	return Vector2i(i / 3, i % 3)


## #200: the BOT place on `team` nearest place `k` (-1: the side has no bots).
func _near_bot(team: int, k: int, lu: Dictionary = {}) -> int:
	var places: Array = (lu if not lu.is_empty() else lineups()).bots[team]
	var best := -1
	for p in places:
		if best < 0 or absi(int(p) - k) < absi(best - k):
			best = int(p)
	return best


## #200: a cursor on a bot that is no longer a bot's (someone took the place) moves to the nearest one on that
## side, else the other side's, else back to the person's own skater.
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
## class data), round and round. Two people on a side may pick the same class (#114). In goal there's nothing to step.
func _step_class(me: Dictionary, dir: int) -> void:
	if spot_of(me) == 3:
		return
	var list := UiText.classes()
	var i := list.find(String(me.role))
	me["role"] = list[wrapi((i if i >= 0 else 0) + dir, 0, list.size())]
	me["picked"] = me.role


## Both teams' line-ups and who plays each place (#251: a person's spot is their place; #114: any mix of classes):
## {lines: [[3 roles] x2], people: [[joined entry or null] x3] x2, cards: [[{role, j, bot}] x4] x2, goalies: [team 0's
## joined entry or null, team 1's], bots: [[the places bots have] x2]}. lines and people are the match's skaters t * 3 +
## 0..2; cards are the join screen's four spots a side, the goal (place 3) last, "bot" the place when a bot has it, -1 a
## person's or the AI goalie's. A person in goal (#103) plays the goalie (skater 6 + t), else the AI does.
func lineups() -> Dictionary:
	var out := {"lines": [[], []], "people": [[], []], "cards": [[], []], "goalies": [null, null], "bots": [[], []]}
	for j in joined:
		spot_of(j)
	for t in 2:
		for k in 4:
			var j := holder(t, k)
			var who: Variant = null if j.is_empty() else j
			var role := bot_role(t, k) if who == null else String(j.role)
			out.cards[t].append({"role": role, "j": who, "bot": k if who == null and k < 3 else -1})
			if k == 3:
				out.goalies[t] = who
				continue
			out.lines[t].append(role)
			out.people[t].append(who)
			if who == null:
				out.bots[t].append(k)
	return out


## The join screen's presses, a batch per device (local devices from Controls, other PCs' from Net). The flow (#251, the
## owner: "let players enter the game, choose a side, select a spot, then cycle between classes"): A joins; side step:
## left / right (or Q E, LB RB) the side, A on; spot step: left / right along the side's free spots, A on; class step:
## left / right the class, A confirms (in goal there's none: A on the spot is ready); ready: down (or A) to the button
## row, on START. B goes back a step (from the side step it leaves; on the button row, back to the skater).
## Up from a skater goes to its side's faction (left / right steps it), up again to the arena (left / right, or A; not for
## another PC's person: the host picks); down comes back down, B straight to the skater.
## Enter / Start starts at once from anywhere; X / H switches the hand at any step.
## #539: LB / RB (Q / E) at the class step, ready, or on the button row go onto the next bot to the left / right of the
## person's skater, and from bot to bot through both sides' as the picture has them, round and round.
## #200: up from the button row goes onto the bots (the nearest of their side, else of the other side; a side full of
## people has none): left / right step that bot's class, up / down walk the side's bots (up past the last: their own
## skater; down past the first: the buttons), A to the buttons, B to their
## skater.
func _lobby_input(presses: Dictionary) -> void:
	if party.on():
		party.input(presses)
		return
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
						step_bot(t, k, d[1], dev)   # #200: a click on a bot's arrow (another PC's too)
		var me := _person(dev)
		if "gone" in p:   # #530: that device was unplugged on its PC
			joined.erase(me)
			continue
		if me.is_empty():
			if "back" in p or "cancel" in p:
				leave_lobby()
				return
			if "join" in p or _spot_press(p).x >= 0:
				join(dev)
				_take_clicked(dev, p)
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
		if "skin" in p:
			_step_skin(me)     # #361: L / Y, at any step
		if _take_clicked(dev, p):
			continue
		var btn := int(me.get("btn", -1))
		var back := "back" in p or "cancel" in p
		var at := bot_at(btn)
		if at.x < 0 and btn > -3 and (btn > -1 or step_of(me) in ["class", "ready"]) and ("team_prev" in p or "team_next" in p):
			# #539, Sean: "I can't change which players I'm against": LB / RB (Q / E) from their own skater, once the side
			# and the spot are theirs, its faction or the buttons: onto the next bot to the left / right of them.
			me["btn"] = _bot_along(Vector2i(int(me.team), spot_of(me)), -1 if "team_prev" in p else 1, btn)
			continue
		if at.x >= 0:
			# #200: on a bot: left / right its class; up / down along the side's bots; LB / RB (#539) the next to the left / right.
			if "left" in p:
				step_bot(at.x, at.y, -1, dev)
			elif "right" in p:
				step_bot(at.x, at.y, 1, dev)
			var lu := lineups()
			var side: Array = lu.bots[at.x]
			if "team_prev" in p or "team_next" in p:
				me["btn"] = _bot_along(at, -1 if "team_prev" in p else 1, btn)
			elif "up" in p:
				me["btn"] = _next_bot(at, 1, side, -1)    # (place 0 is the nearest the camera: up is further back)
			elif "down" in p:
				me["btn"] = _next_bot(at, -1, side, 0)
			elif "join" in p:
				me["btn"] = 0
			elif back:
				me["btn"] = -1
			continue
		if btn == -2:
			# On their side's faction picker: left / right step it; down, A or B back to the skater.
			if "left" in p:
				step_faction(int(me.team), -1, dev)
			elif "right" in p:
				step_faction(int(me.team), 1, dev)
			if "up" in p and not String(dev).begins_with("net"):
				me["btn"] = -4
			elif "down" in p or "join" in p or back or "up" in p:
				me["btn"] = -1
			continue
		if btn == -3 or btn == -4:
			# On the arena (-3) or the bots' level under it (-4, #271): left / right (or A) step it, up and down walk the
			# two rows (#568) and on down to the faction, B to the skater. Never another PC's person.
			if String(dev).begins_with("net"):
				me["btn"] = -1
				continue
			var step_it := step_arena if btn == -3 else step_difficulty
			if "left" in p:
				step_it.call(-1)
			elif "right" in p or "join" in p:
				step_it.call(1)
			if "down" in p:
				me["btn"] = -4 if btn == -3 else -2
			elif "up" in p:
				me["btn"] = -3
			elif back:
				me["btn"] = -1
			continue
		if btn >= 0:
			# On the button row: left / right walk along it, A / Space presses the button (as a click would), up or
			# B goes back up to the skater.
			var row := menus.lobby_row(String(dev).begins_with("net"))
			var to := row.find(btn) + int("right" in p) - int("left" in p)
			me["btn"] = row[posmod(to, row.size()) if row.size() > 2 else clampi(to, 0, 1)]   # (#551: round the ends of a long one)
			if back:
				me["btn"] = -1
			elif "up" in p:
				me["btn"] = _bots_from_row(int(me.team))   # #200: up onto the bots (else their skater)
			elif "join" in p and String(dev).begins_with("net"):
				# Someone on another PC: START is the host's, BACK gives up their spot (it never leaves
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
			"side":
				if "team_prev" in p or "left" in p:
					_to_team(me, 0)
				elif "team_next" in p or "right" in p:
					_to_team(me, 1)
				if "join" in p:
					me["step"] = "spot"
				elif back:
					joined.erase(me)
			"spot":
				if "team_prev" in p or "team_next" in p:
					_to_team(me, 0 if "team_prev" in p else 1)
				elif "left" in p:
					_step_spot(me, -1)
				elif "right" in p:
					_step_spot(me, 1)
				if "join" in p:
					me["step"] = "ready" if spot_of(me) == 3 else "class"
				elif back:
					me["step"] = "side"
			"class":
				if "left" in p:
					_step_class(me, -1)
				elif "right" in p:
					_step_class(me, 1)
				if "join" in p:
					me["step"] = "ready"
				elif back:
					me["step"] = "spot"
			_:
				if "down" in p or "join" in p:
					me["btn"] = 0   # the button row, on START
				elif back:
					me["step"] = "spot" if spot_of(me) == 3 else "class"
	_refresh_lobby()
	if _start_when > 0 and net.is_host():
		var remote := 0
		for j in joined:
			if String(j.device).begins_with("net"):
				remote += 1
		if remote >= _start_when:
			_start_when = -1
			_start_match()


## The spot a click in these presses is on ("spot<team><place>"), or (-1, -1).
static func _spot_press(p: Array) -> Vector2i:
	for x in p:
		if String(x).begins_with("spot") and String(x).length() == 6:
			return Vector2i(clampi(int(String(x)[4]), 0, 1), clampi(int(String(x)[5]), 0, 3))
	return Vector2i(-1, -1)


## The mouse's presses for a person who has joined: a click on a spot takes it (unless another person has it) and goes on
## to the class; the arrows on their plank step the class. True when there was one.
func _take_clicked(dev: String, p: Array) -> bool:
	var me := _person(dev)
	if me.is_empty():
		return false
	var at := _spot_press(p)
	if at.x >= 0:
		if _stand(me, at.x, at.y):
			me["step"] = "ready" if at.y == 3 else "class"
			me["btn"] = -1
		return true
	if "class_prev" in p or "class_next" in p:
		if spot_of(me) != 3:
			me["step"] = "class"
			me["btn"] = -1
			_step_class(me, 1 if "class_next" in p else -1)
		return true
	return false


## #200: the cursor of the next bot along a side from the one at `at` (dir +1 further back), past the places people have;
## `off` when there is none that way.
func _next_bot(at: Vector2i, dir: int, side: Array, off: int) -> int:
	var k := at.y + dir
	while k >= 0 and k < 3:
		if k in side:
			return bot_cursor(at.x, k)
		k += dir
	return off


## #539, Sean: "It should cycle through all of them from left to right using the buttons": the cursor of the next bot of
## either side, left (dir -1) or right (+1) of the spot `from` (team, place) as they stand in the picture, round past the
## ends; `off` with no bots at all.
func _bot_along(from: Vector2i, dir: int, off: int) -> int:
	var bots: Array = lineups().bots
	var row: Array[Vector2i] = []
	for t in 2:
		for k: int in SPOT_ORDER[t]:
			row.append(Vector2i(t, k))
	var i := row.find(from)
	for n in row.size() - 1:
		i = wrapi(i + dir, 0, row.size())
		if row[i].y in (bots[row[i].x] as Array):
			return bot_cursor(row[i].x, row[i].y)
	return off


## #200: where up from the button row goes: the bot of the person's side nearest the camera, else the other side's, else
## their own skater (-1).
func _bots_from_row(team: int) -> int:
	var lu := lineups()
	for t in [team, 1 - team]:
		var side: Array = lu.bots[t]
		if not side.is_empty():
			return bot_cursor(t, int(side[0]))
	return -1


## A client's join screen: its own devices join, walk the steps and leave through the host (Start is the host's).
## Back without a spot leaves the online game.
func _client_lobby_input(presses: Dictionary) -> void:
	if party.on() and party.client_input(presses):
		return
	for dev in presses:
		var p: Array = presses[dev]
		if p.is_empty():
			continue
		if ("back" in p or "cancel" in p) and _person(net.my_device(dev)).is_empty():
			enter_menu()
			return
		if "join" in p and int(_person(net.my_device(dev)).get("btn", -1)) == Menus.LOBBY_BUTTONS.find("lobby_people") and not party.on():
			menus.press("lobby_people")   # (#551: this PC's own list, nothing to ask the host)
			return
		var send := []
		for x in p:
			if x in Net.LOBBY_PRESSES:
				send.append(x)
		if not send.is_empty():
			# Joining: the side this device's person picked last time goes with it (#44).
			# Joining: the side this device's person picked last time goes with it (#44), and their skins (#361).
			var joining := "join" in send or _spot_press(send).x >= 0
			net.send_press(dev, send, Settings.hand(dev) if "join" in send else 0.0,
					Settings.skins_of(dev) if joining else {})


func _refresh_lobby() -> void:
	if party.on():
		party.refresh()
		return
	name_people()
	var lu := lineups()
	if not net.is_client():
		_fix_bot_cursors(lu)   # (#200: a bot whose spot someone just took)
	var rows := []
	for t in 2:
		for k in 4:
			var place: Dictionary = lu.cards[t][k]
			var j: Variant = place.j
			var dev := String(j.device) if j != null else ""
			var here := []   # the people whose cursor is on this skater: its own person, or on a bot #200's
			for q in joined:
				var b := int(q.get("btn", -1))
				if (is_same(q, j) and b == -1) or (j == null and k < 3 and b == bot_cursor(t, k)):
					here.append({"tag": q.tag, "called": called(q), "team": int(q.team)})
			rows.append({"role": String(place.role), "tag": j.tag if j != null else "", "called": called(j) if j != null else "",
					"device": device_label(dev) if j != null else "", "dev": net.local_device(dev) if j != null else "",
					"step": step_of(j) if j != null else "",
					"hand": hand_of(j) if j != null else (Match.usual_hand(k) if k < 3 else 1.0), "bot": int(place.bot),
					"skin": skin_of(j) if j != null else Skins.default_of("%s_%s" % [factions[t], String(place.role)]),
					"cursors": here})
	# Each person on this PC, in tag order: their own panel along the bottom.
	var mine := []
	for j in joined:
		var dev := net.local_device(String(j.device))
		if dev != "":
			mine.append({"tag": String(j.tag), "called": called(j), "team": int(j.team), "place": spot_of(j), "role": String(j.role), "dev": dev,
					"step": step_of(j), "btn": int(j.get("btn", -1)), "hand": hand_of(j), "key": _hand_key(j),
					"skin": skin_of(j), "skins": Skins.of(look_of(j)).size(), "skin_key": _skin_key(j)})
	mine.sort_custom(func(x, y): return int(String(x.tag).substr(1)) < int(String(y.tag).substr(1)))
	# Cursors off the skaters: [{tag, team}] per button, in Menus.LOBBY_BUTTONS order; on each side's faction; on the arena.
	var marks := {"faction0": [], "faction1": [], "lobby_arena": [], "lobby_bots": []}
	for id in Menus.LOBBY_BUTTONS:
		marks[id] = []
	for j in joined:
		var b := int(j.get("btn", -1))
		var id := ""
		if b >= 0 and b < Menus.LOBBY_BUTTONS.size():
			id = String(Menus.LOBBY_BUTTONS[b])
		elif b == -2:
			id = "faction%d" % int(j.team)
		elif b == -3:
			id = "lobby_arena"
		elif b == -4:
			id = "lobby_bots"   # #271
		if id != "":
			marks[id].append({"tag": j.tag, "called": called(j), "team": int(j.team)})
	# Every device plugged in and who has it; people on other PCs (or stand-ins) after them.
	var devs := []
	for k in controls:
		var tag := ""
		var nm := ""
		var team := -1
		for q in mine:
			if q.dev == k:
				tag = q.tag
				nm = q.called
				team = q.team
		devs.append({"dev": String(k), "tag": tag, "called": nm, "team": team})
	var away := []
	for j in joined:
		if not controls.has(net.local_device(String(j.device))):
			away.append({"tag": j.tag, "called": called(j), "team": int(j.team)})
	net.lobby_changed()
	var shown := [rows, mine, marks, devs, away, factions.duplicate(), _arena_wanted(), online_info(),
			difficulty_wanted(), net.people.any()]
	if shown == _lobby_shown:
		return
	_lobby_shown = shown
	menus.update_online(online_info())
	menus.update_lobby({"rows": rows, "mine": mine, "marks": marks, "devices": devs, "away": away, "factions": factions})
	menus.update_arena(_arena_wanted(), net.is_client())
	menus.update_difficulty(difficulty_wanted(), net.is_client())   # #271
	if stage != null:
		var on_ice := []
		for i in rows.size():
			var r: Dictionary = rows[i]
			var t := i / 4
			var light := 1.0 if r.tag != "" else 0.0
			for q in joined:   # someone choosing: the spots they could take glow faintly
				if r.tag == "" and int(q.team) == t and int(q.get("btn", -1)) == -1 and step_of(q) in ["side", "spot"]:
					light = 0.4
			if r.tag == "" and not (r.cursors as Array).is_empty():
				light = 0.75
			on_ice.append({"look": String(r.skin), "hand": r.hand, "light": light})
		stage.set_spots(on_ice)


## The button a joined person switches their hand with, for their panel: "H" (keyboard), "X" (a gamepad), "" (a bot, a
## stand-in). Another PC's devices by their own name.
static func _hand_key(j: Variant) -> String:
	if j == null:
		return ""
	var dev := String((j as Dictionary).device)
	if dev.begins_with("net"):
		dev = dev.get_slice(":", 1)
	return "H" if dev == "kb1" else ("X" if dev.begins_with("pad") else "")


## The button a joined person steps their skin with (#361): "L" (keyboard), "Y" (a gamepad), "" (a stand-in).
static func _skin_key(j: Variant) -> String:
	var k := _hand_key(j)
	return "L" if k == "H" else ("Y" if k == "X" else "")

# --- input ---

func _kb_playing() -> bool:
	return "kb1" in humans.values()


## The mouse is captured (hidden, turning the camera) only in a running match that keyboard + mouse plays in, and
## only while the window has focus; after the window loses it, a click in the window takes it back.
func _update_mouse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := mode == Mode.MATCH and _kb_playing() and not _mouse_hold and not Controls.muted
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
	if watch != null:
		watch = null
		watch_bar.queue_free()
		watch_bar = null
		factions = _watch_was
	_end_replay()
	replay.reset()
	ward.clear()
	moments.clear()
	hit_stop.clear()
	_tour_end = []
	if ending != null:
		ending.free()
		ending = null
		hud.show_skip(false)
	m = null
	for v in skater_views:
		v.queue_free()
	skater_views.clear()
	puck_view.visible = false
	dev_clear()
	_intents.clear()
	_board_devs.clear()
	_box_was.clear()
	_pass_was.clear()
	split.clear()
	players.clear()
	humans.clear()
	tags.clear()
	names.clear()
	_parked.clear()
	falling.clear()
	_charge_was.clear()
	drill = null
	dummies = null
	gdrill = null
	sdrill = null
	tut = null
	_tut_seen = [0, 0, 0]
	hud.tutorial_card({}, false)
	if shot_arc != null:
		shot_arc.queue_free()
		shot_arc = null
	if tracks != null:
		tracks.queue_free()
		tracks = null
	if hats != null:
		hats.queue_free()
		hats = null
	_goal_n = 0
	hud.drill_text = ""


## A match from the join screen's people (or practice: the one person, alone). setup: a client's match, the host's
## {lines, people} (net_start). Online, a skater someone plays on another PC gets no camera here.
func _start_match(p_practice: bool = false, setup: Dictionary = {}) -> void:
	_close_stage()
	_leave_match()
	build_arena(_arena_wanted())   # #51: the setting's (a client: the host's, from START)
	practice = p_practice
	watch = setup.get("watch")
	if watch != null:
		_watch_was = factions
		factions = watch.factions()
		_watch_keys = WATCH_ARROWS.duplicate()   # (an arrow still held from the menu isn't a press)
	var lines: Array
	match_people = {}
	if setup.is_empty():
		var lu := lineups()
		lines = lu.lines
		for t in 2:
			for slot in 3:
				var j: Variant = lu.people[t][slot]
				if j != null:
					# #114: the side they shoot from as their panel shows it (their pick, else their class's usual
					# side), so every PC builds the same skaters whatever the mix of classes
					match_people[t * 3 + slot] = {"device": String(j.device), "tag": String(j.tag), "name": String(j.get("name", "")),
							"index": joined.find(j), "hand": hand_of(j), "skin": skin_of(j)}
			var gj: Variant = lu.goalies[t]
			if gj != null:   # #103: a person in goal (skater 6 + team)
				match_people[6 + t] = {"device": String(gj.device), "tag": String(gj.tag), "name": String(gj.get("name", "")), "index": joined.find(gj),
						"hand": 0.0, "skin": skin_of(gj)}
	else:
		lines = setup.lines
		var ppl: Dictionary = setup.get("people", {})
		for id in ppl:
			var e: Dictionary = ppl[id]
			if int(id) >= 0 and int(id) < 8:   # (6, 7: the goalies, #103)
				match_people[int(id)] = {"device": String(e.get("device", "")), "tag": String(e.get("tag", "")),
						"name": str(e.get("name", "")),
						"index": int(e.get("index", 0)), "hand": float(e.get("hand", 0.0)),
						"skin": str(e.get("skin", ""))}   # #361 (a host before skins sent none: the default)
	for id in match_people:   # (a client's come from the host: made fit to show again)
		match_people[id].name = SteamLink.clean_name(String(match_people[id].name))
	var person := {}
	var hands := {}   # #44: the people who picked a side shoot from it; the rest (bots too) their usual side
	for id in match_people:
		person[id] = match_people[id].index
		if float(match_people[id].hand) != 0.0:
			hands[id] = signf(float(match_people[id].hand))
	m = Match.new(lines, factions.duplicate(), person, 1, hands)
	Skins.dress(m, match_people)   # #361 (a recorded match's own skins come with its first tick; a file without them: these)
	if _length > 0.0 and not practice and not net.is_client():
		m.clock = _length
	if not practice:
		# #107: icing and offside from the Developer page (a client: the host's, from START); practice ignores both
		var rules: Dictionary = setup.get("rules", {}) if setup.has("lines") else rules_wanted()
		m.icing = bool(rules.get("icing", false))
		m.offside = bool(rules.get("offside", false))
		# #271: the bots' level, the setting's (a client: the host's, from START); practice keeps Expert (its dummies and
		# drills never read it)
		m.difficulty = int(setup.get("difficulty", 1)) if setup.has("lines") else int(Settings.val("difficulty"))
	# #428: the announcer pack, for the whole match (a client: the host's, from START; practice has none)
	if practice:
		announcer_pack = ""
	elif setup.has("announcer"):
		announcer_pack = Announcer.clean(setup.announcer)
	else:
		announcer_pack = Announcer.pick(int(Settings.val("announcer")), _announcer_rng)
	if watch != null:
		watch.jump(m, 0)
	if tour_on:
		_tour_prepare()   # #306
	if cup.on:
		cup.prepare(m)   # #563
	net.before_match()
	for id in match_people:
		var e: Dictionary = match_people[id]
		tags[id] = e.tag
		names[id] = called(e)
		var dev := net.local_device(e.device)
		if dev == "":
			net.remote_player(id, e.device)   # another PC plays it
			continue
		humans[id] = dev
		players.append({"id": id, "tag": e.tag, "called": called(e), "device": dev})
	players.sort_custom(func(x, y): return int(String(x.tag).substr(1)) < int(String(y.tag).substr(1)))
	if practice:
		m.practice = true   # the sim's own practice mode: no clock
		var mine := -1   # the Checking drill (#87): the other team's skaters stay on the ice as dummies
		if tut_lesson >= 0 and not players.is_empty():
			tut = Tutorial.new(tut_lesson, int(players[0].id))   # #398: the tutorial's lesson instead of a drill
			tut.begin(m)
		elif int(Settings.val("drill")) == 3 and not players.is_empty():
			dummies = DummyDrill.new(int(players[0].id))
			mine = m.skaters[dummies.who].team
		if tut != null:
			pass
		elif not players.is_empty() and m.skaters[int(players[0].id)].is_goalie():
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
			if tut != null:
				continue   # (the lesson says who's on the ice, stage by stage: _hold_practice)
			if not s.is_goalie() and not humans.has(s.id) and not (mine >= 0 and s.team != mine):
				_parked.append(s.id)   # kept off the ice by hand (_hold_practice)
	if practice and not players.is_empty() and gdrill == null and tut == null:
		# #35: every practice follows the person's shots and draws their arcs; the Shooting drill also puts them on
		# the spot between the dots, and back there after each shot.
		drill = ShotDrill.new(int(players[0].id), int(Settings.val("drill")) == 2)
		drill.begin(m)   # (#378: on the Spot row's pick, ShotDrill.pick)
		if dummies != null:
			dummies.begin(m)   # the dummies in their places, the person with the puck behind centre ice
		shot_arc = ShotArc.new()
		shot_arc.name = "ShotArc"
		add_child(shot_arc)
	_hold_practice()
	if not net.is_client() and watch == null:
		var logged := humans.duplicate()
		logged.merge(net.remote_people())
		_log = PlayLog.open(m, logged, practice)   # (a client's people are in the host's log)
	# The views: a skater view per skater (goalies too), the puck.
	for s in m.skaters:
		var v: Node3D = SkaterView.new()
		v.name = "Skater%d" % s.id
		add_child(v)
		v.call("setup", s.drawn_skin(), s.team, UiTheme.team_3d(s.team))
		v.visible = not s.id in _parked
		skater_views.append(v)
	puck_view.visible = true
	tracks = SkateTracks.new()   # #184 (the arena's ice is at y = 0 in both arenas)
	add_child(tracks)
	if not practice:
		hats = HatShower.new()   # #300
		hats.setup(arena)
		add_child(hats)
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
			tag_texts[s.id] = names.get(s.id, UiText.class_name_of(s.role).capitalize())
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
			["One-timer (hold)"] if sdrill != null and sdrill.mode != SkillDrill.Mode.PASSING else [])
	menus.set_goalie_controls(not players.is_empty() and m.skaters[int(players[0].id)].is_goalie(), practice)
	menus.show_screen("")
	if practice:
		var shooting := drill != null and drill.resets
		if gdrill != null:
			hud.drill_text = gdrill.text()
			hud.banner("GOALIE", UiTheme.GOLD, "Shots from all over: stop them", UiTheme.TEXT, 2.2)
		elif dummies != null:
			hud.drill_text = "CHECKING"   # the HUD names the drill where the clock is (#87)
			hud.banner("CHECKING", UiTheme.GOLD, "Dummies: on the boards, skating laps, at centre ice", UiTheme.TEXT, 2.2)
		elif tut != null:
			hud.drill_text = "TUTORIAL  %d / %d" % [tut_lesson + 1, Tutorial.NAMES.size()]
			hud.banner(String(Tutorial.NAMES[tut_lesson]).to_upper(), UiTheme.GOLD, UiText.by_device(String(Tutorial.ABOUT[tut_lesson]), _tut_dev()),
					UiTheme.TEXT, 2.2)
			_tut_tick()
		elif sdrill != null:
			hud.drill_text = sdrill.text()
			hud.banner(String(SkillDrill.NAMES[sdrill.mode]).to_upper(), UiTheme.GOLD, ["Blade on the point shot: tip it in",
					"Pass to the one marked TARGET", UiText.by_device("Hold {shoot}: the pass goes as it gets to you", _tut_dev())][sdrill.mode], UiTheme.TEXT, 2.2)
		else:
			if shooting:
				_drill_hud()
				split.reset_behind(m, true)   # #378: facing the net from a spot off the middle
			hud.banner("SHOOTING" if shooting else "PRACTICE", UiTheme.GOLD, "Shoot from the spot: you're back on it after each shot"
					if shooting else "", UiTheme.TEXT, 2.2 if shooting else 1.6)
	if tour_on:
		hud.banner(String(Tournament.ROUNDS[tour.round_now()]).to_upper(), UiTheme.GOLD, "%s  v  %s" % [Tournament.team_name(tour.my_lord),
				Tournament.team_name(tour.lord_of(tour.rival()))], UiTheme.TEXT, 3.0)   # #306
	if cup.on:
		hud.banner(cup.opening()[0], UiTheme.GOLD, cup.opening()[1], UiTheme.TEXT, 3.0)   # #563
	if watch != null:
		watch_bar = WatchBar.new()
		watch_bar.game = self
		add_child(watch_bar)
		watch_bar.begin(watch)
		watch_bar.show_at(watch)
	_update_mouse()
	step_frame(0.0)
	net.match_started()


## Practice: the other skaters are kept off the ice by hand: each tick they're put back on the bench, off the ice behind
## the end boards (Match.bench_spot), standing still, unable to take the puck, and their views are hidden. Match.benched
## makes them no bodies (#268, Sean: "some kind of invisible wall near the boards to the goalie's right side": they
## stood hidden in the corners behind the nets and were still solid).
func _hold_practice() -> void:
	if not practice or m == null:
		return
	if tut != null:
		_parked.clear()   # #398: the lesson's stage says who's on the ice
		for s in m.skaters:
			if not s.is_goalie() and not humans.has(s.id) and not tut.uses(s.id):
				_parked.append(s.id)
			elif not s.is_goalie() and m.benched.has(s.id):
				m.benched.erase(s.id)
				s.no_pick = 0.0
		for i in skater_views.size():
			skater_views[i].visible = not i in _parked
	for k in _parked.size():
		var s := m.skaters[_parked[k]]
		var sz := 1.0 if (k / 2) % 2 == 0 else -1.0
		if drill != null and drill.resets:
			sz = -Rink.attack_sign(m.skaters[drill.who].team)   # the Shooting drill: all at the far end, out of the way
		m.benched[s.id] = true
		s.pos = Match.bench_spot(k, sz)
		s.vel = Vector3.ZERO
		s.no_pick = 1.0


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
	party.seek.tick(dt)   # #553
	if net.test and party.on():
		party.test_any(dt)
	if net.test and tour != null and (_tour_test >= 0.0 or tour_guest):
		_tour_test_tick(dt)
	cup.test_tick(dt, _start_when)
	# #85: in practice the pad's Back (Select) is the puck back, in a match the scoreboard (#295), not pause (Start and Esc
	# pause); elsewhere both.
	var back_pauses := not (m != null and (mode == Mode.MATCH or mode == Mode.PAUSE))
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
	if mode == Mode.LOBBY and party.on():
		party.tick(dt)
	if mode == Mode.LOBBY and menus.screen in ["invite", "people"]:
		# #532: the friends list (#551: or PLAYERS) is over the join screen: this PC's presses are the list's; the others go on choosing.
		for dev in presses:
			if "back" in presses[dev] or "cancel" in presses[dev]:
				menus.back()
				return
		_lobby_input(net.take_presses())
		return
	match mode:
		Mode.MENU:
			for dev in presses:
				if "back" in presses[dev] or "cancel" in presses[dev]:
					menus.back()
					return
				if "hand" in presses[dev] and menus.screen == "practice":
					menus.switch_practice_hand(dev)   # X / H: the side this person shoots from (#44)
				if "skin" in presses[dev] and menus.screen == "practice":
					menus.step_practice_skin(dev)   # L / Y: the class's next skin (#361)
				if menus.screen == "compendium":
					for what in ["team_prev", "team_next", "factions"]:
						if what in presses[dev]:
							menus.compendium_press(what)
		Mode.LOBBY:
			sure_joins(presses, _run_t)
			if net.is_client():
				_client_lobby_input(presses)
			else:
				presses.merge(net.take_presses())   # hosting: other PCs' devices ("net<peer>:<dev>"; never Start)
				_lobby_input(presses)
		Mode.MATCH:
			if ending != null:
				_ending_tick(dt, presses)
				return
			if watch != null:
				if not _watch_presses(presses):
					_board_tick(presses)
					_watch_tick(dt)
				return
			for dev in presses:
				if "pause" in presses[dev] and (dev == "kb1" or humans.values().has(dev) or humans.is_empty()):
					pause()
					return
			_board_tick(presses)
			if replay.active and _skip_pressed(presses):
				_end_replay(true)
			elif _can_cut_cheer() and _skip_pressed(presses):
				_cut_cheer()
			_play_tick(dt, presses)
		Mode.PAUSE:
			if net.is_client() and m != null:
				_client_tick(dt, {}, true)   # the match goes on at the host (its bots play this PC's skaters meanwhile)
				if mode != Mode.PAUSE:
					return
			elif party.playing and party.found:
				_play_tick(dt, {})   # (#553: nobody holds up strangers: a bot plays for this PC's people meanwhile)
			for dev in presses:
				var p: Array = presses[dev]
				if menus.screen != "pause":
					# Settings, opened from pause: back goes to the pause menu.
					if "back" in p or "cancel" in p:
						menus.back()
						return
				elif "pause" in p or "cancel" in p or ("back" in p and not practice):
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
					if (net.is_host() and not tour_on and not cup.on) or party.playing:
						enter_lobby()   # hosting, or a party's (#553): everyone back to the join screen, still connected
					else:
						enter_menu()
					return


## The scoreboard (#295): up while a person holds Back / Tab in a match (with only bots, any device), play going on
## under it; a press from before this match or its pause menu doesn't count. Not in practice.
func _board_tick(presses: Dictionary) -> void:
	for dev in _board_devs.keys():
		if not controls.has(dev) or not (controls[dev] as Controls).holding("scores"):
			_board_devs.erase(dev)
	for dev in presses:
		if not practice and "scores" in presses[dev] and (dev == "kb1" or humans.values().has(dev) or humans.is_empty()):
			_board_devs[dev] = true
	show_board(not _board_devs.is_empty())


func show_board(on: bool) -> void:
	hud.show_board(on, m, names)
	split.cover(hud.board_up())


## The points this PC's people earned this tick (#295), a note on each one's own view, from what their line of the box
## score gained (a client's: the host's counts).
func _points_tick() -> void:
	if practice:
		return
	for p in players:
		var id := int(p.id)
		var now: PackedInt32Array = m.box.rows[id].duplicate()
		var hair: CrossHair = split.hairs.get(id)
		if hair != null and _box_was.has(id) and not replay.active:
			hair.pops.gained(_box_was[id], now)
		_box_was[id] = now


func _play_tick(dt: float, presses: Dictionary) -> void:
	if net.is_client():
		_client_tick(dt, presses, false)
		return
	if cup.on and not cup.before_step(m, dt):   # #563: whose PC is gone sits out
		return
	var intents: Array = []
	for s in m.skaters:
		var it: Intent
		if humans.has(s.id) and mode != Mode.PAUSE:
			it = _person_intent(s.id, presses)
		elif practice:
			it = Intent.new()
		else:
			it = net.host_intent(s.id)   # hosting: the skaters (and goalies, #103) other PCs play (null: a bot plays it
			if it == null:               # for now; a goalie the AI, Goalie.step, from an intent without aim)
				it = Intent.new() if s.is_goalie() or (cup.on and not cup.bot_on(s.id)) else Bot.think(m, s.id)   # (#566: a cup's bots are its host's pick)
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
	if tut != null:
		tut.before_step(m, intents)       # the lesson's dummies (#398)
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
	if tut != null:
		tut.after_step(m, dt, intents)
		_hold_practice()   # (a new stage may bring a skater on or off)
	net.host_step(m.events)   # hosting: the snapshot and these events to every PC
	_after_tick(dt, m.events)
	if tut != null:
		_tut_tick()   # (after the events' own toasts: the lesson's tick is the one left up; may start the next lesson)


## Practice's shots after a tick (#35): how the last one ended, the count on the HUD, and after a reset to the spot
## the cameras behind the shooter (nothing drawn sliding there from where everyone was).
func _drill_tick(dt: float) -> void:
	var was := drill.state
	var resets := drill.reset_count
	drill.after_step(m, dt)
	if drill.resets:
		_drill_hud()
	if was == ShotDrill.State.FLYING and drill.state != ShotDrill.State.FLYING and drill.result in ["wide", "short"]:
		hud.toast("WIDE" if drill.result == "wide" else "SHORT", UiTheme.TEXT, 0.8)
	if drill.reset_count != resets:
		split.reset_behind(m, true)   # #378: behind the shooter, facing the net from the spot
		_mark_prev()


## The Shooting drill's count where the clock is; off the default spot (#378) the spot's name first.
func _drill_hud() -> void:
	hud.drill_text = "%d SHOT%s" % [drill.shots, "" if drill.shots == 1 else "S"]
	if drill.perfects > 0:
		hud.drill_text += ", %d PERFECT" % drill.perfects   # #329
	if ShotDrill.pick != 0:
		hud.drill_text = "%s  %s" % [drill.spot_name().to_upper(), hud.drill_text]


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
		# (the sim says LT: #465, the button of the device in use)
		var said := String(to[0]).replace("HOLD LT", "HOLD " + UiText.short_button(UiText.SHOOT_ROW, _tut_dev()).to_upper())
		hud.toast(said, UiTheme.GOLD if to[1] == "good" else (UiTheme.FROST if to[1] == "saved" else UiTheme.TEXT),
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
	var now := ending.m if ending != null else m
	for s in now.skaters:
		_prev_pos[s.id] = s.pos
		_prev_facing[s.id] = s.facing
		_prev_out[s.id] = s.out_of_play()
	_prev_puck = now.puck.pos


## After a tick of the match (stepped here, or a client's next host tick): its events to the HUD and the sounds, the
## meters, the faceoff cameras, overtime, the final score.
func _after_tick(dt: float, evs: Array) -> void:
	ticks += 1
	for e in evs:
		_on_event(e)
		audio.event(e)
		rumble.event(e)
		ward.event(e, replay.ticks())
	_points_tick()
	_dev_events(evs)   # #169 (before _track_charge: the meters as they were let go)
	audio.tick(dt)
	_track_charge()
	_replay_tick()
	var was := _last_phase
	if m.phase != _last_phase:
		if m.phase == Match.Phase.FACEOFF:
			split.reset_behind(m)
		_last_phase = m.phase
	if m.overtime and not _last_ot and not practice:
		hud.banner("OVERTIME", UiTheme.GOLD, "Next goal wins", UiTheme.TEXT, 2.6)
	_last_ot = m.overtime
	if m.phase == Match.Phase.OVER and not practice and mode == Mode.MATCH:
		if was == Match.Phase.GOAL or net.host_done:   # (won by that goal: it was celebrated and replayed)
			_show_over()
		else:
			_begin_ending()


## The goal replay after a tick (#89): record it; a goal (the score went up) marks it, and on the PC that steps the
## match makes the pause long enough for the replay; Replay.lead() s into the pause the replay starts; it ends with the
## pause (the faceoff line-up, the final score) if it hasn't already. Never in practice.
func _replay_tick() -> void:
	var goals: int = m.score[0] + m.score[1]
	var scored := goals > _goals_seen
	_goals_seen = goals
	if practice:
		return
	replay.record(m)
	if scored and m.phase == Match.Phase.GOAL:
		replay.mark_goal(m.last_scorer, Replay.cheer_of(m))
		if not net.is_client():
			m.goal_hold = HatShower.hold(_goal_n, replay.cheer)   # (Replay.hold(), longer for a hat trick, #300)
		if mode == Mode.MATCH and m.last_scorer >= 0 and m.last_scorer < m.skaters.size():
			_start_goal_cam()
	if m.phase != Match.Phase.GOAL:
		if replay.active:
			_end_replay()
		replay.pending = false
		if hats != null:
			hats.clear()
	elif replay.pending and mode == Mode.MATCH and m.phase_t >= HatShower.lead(_goal_n, replay.cheer) and replay.ready_to_start():
		_start_replay()


## The goal camera (#434): from the camera this PC was looking through (the first person's, else the broadcast's) in
## close on the scorer, full screen as the replay is, until the replay starts (or the pause ends: _end_replay).
func _start_goal_cam() -> void:
	var from: Camera3D = get_viewport().get_camera_3d()
	var cs := split.cells()
	if not cs.is_empty() and cs[0].cam is Camera3D:
		from = cs[0].cam
	goal_cam.begin(from, m.skaters[m.last_scorer])
	split.show_replay(goal_cam)


## The scorer's celebration can be cut short (#485), straight to the replay: from CHEER_LEAST s after the goal, by a person
## or, with bots only, by anyone. Offline the pause is that much shorter; online the match keeps the host's time.
func _can_cut_cheer() -> bool:
	return replay.pending and not practice and watch == null and m.phase == Match.Phase.GOAL and m.phase_t >= CHEER_LEAST \
			and replay.ready_to_start() and m.phase_t < HatShower.lead(_goal_n, replay.cheer)


func _cut_cheer() -> void:
	if not net.online():
		m.goal_hold -= HatShower.lead(_goal_n, replay.cheer) - m.phase_t
	_start_replay()


## The match ended on the clock (#485): a last look at everyone before the score. The real match stands still from here.
func _begin_ending() -> void:
	_board_devs.clear()
	show_board(false)
	_close_log()
	if not tour_guest:
		_tour_settle()
	cup.settle(m)   # #563
	var hands := {}
	for s in m.skaters:
		hands[s.id] = s.stick_side
	var from := {}
	for id in humans:
		from[id] = split.cams.get(id)
	ending = Ending.new()
	add_child(ending)
	ending.begin(m, _skater_props, hands, humans.keys(), from, get_viewport().get_camera_3d())
	for id in humans:     # (a client's own people go on from where they're drawn, #448)
		ending.m.skaters[id].pos = _draw[id].pos
		ending.m.skaters[id].facing = _draw[id].facing
	_mark_prev()
	if ending.wide != null:
		split.show_replay(ending.wide)
	split.cover(true)
	hit_stop.clear()
	if ending.winner >= 0:
		moments.win(ending.winner)
	var says := _end_title()
	hud.banner(says[0], says[1], "%d  -  %d" % [m.score[0], m.score[1]], UiTheme.TEXT, Ending.SECS + 0.4)
	hud.show_skip(not net.is_client())
	if watch != null:
		watch_bar.visible = false
	if net.test:
		net.say("test: the ending, winner %d, MVP %d" % [ending.winner, ending.best])


## A tick of the ending: its time, a button here (hosting: for everyone), or the host's word.
func _ending_tick(dt: float, presses: Dictionary) -> void:
	_mark_prev()
	ending.tick(dt)
	var on := ending.t >= Ending.SECS + (Ending.WAIT if net.is_client() else 0.0)
	if net.is_client():
		on = on or net.host_done
	elif ending.t >= Ending.LEAST:
		on = on or _skip_pressed(presses)
		for dev in presses:
			on = on or "pause" in presses[dev]
	if on:
		_show_over()


## The words over the end of a match: [who won, their colour].
func _end_title() -> Array:
	if not _tour_end.is_empty():
		return [_tour_end[0], _tour_end[1]]
	if not cup.end.is_empty():
		return [cup.end[0], cup.end[1]]
	if m.score[0] == m.score[1]:
		return ["DRAW", UiTheme.TEXT]
	var w := 0 if m.score[0] > m.score[1] else 1
	var who := UiText.faction_name(String(m.factions[w]))
	return [("%s WIN" if who.ends_with("S") else "%s WINS") % who, UiTheme.team(w)]


func _start_replay() -> void:
	goal_cam.stop()
	hud.show_skip(false)
	replay.start()
	replay.pose(_draw, _draw_puck)
	replay.place_cam(_draw_puck.pos, 0.0)
	split.show_replay(replay.cam)
	hud.show_replay(true, watch == null)
	audio.replay_quiet = true
	if net.test:
		net.say("test: replay start at %.2f s into the goal's pause, score %d-%d, hold %.2f" % [m.phase_t, m.score[0],
				m.score[1], HatShower.hold(_goal_n, replay.cheer)])


## The replay is over (its end, the pause's end, leaving the match), or skipped: then, offline, the faceoff comes
## Replay.TAIL s from now (online the host's pause goes on: only this PC's replay ends).
func _end_replay(skipped: bool = false) -> void:
	var was := replay.active
	if was and net.test:
		net.say("test: replay end (%s) at %.2f s into the goal's pause, phase %s" % ["skipped" if skipped else ("done"
				if replay.u >= Replay.after(replay.cheer) else "cut"), m.phase_t if m != null else -1.0, Match.Phase.keys()[m.phase]
				if m != null else "-"])
	replay.stop()
	goal_cam.stop()
	split.end_replay()
	hud.show_replay(false)
	hud.show_skip(false)
	audio.replay_quiet = false
	if skipped and was and not net.online() and m != null and m.phase == Match.Phase.GOAL:
		m.goal_hold = m.phase_t + HatShower.tail(_goal_n) - Match.GOAL_TIME   # (less than none when skipped early)


## Any button skips a replay (not pause, and not a stick or WASD nudge: those are moves, not presses).
static func _skip_pressed(presses: Dictionary) -> bool:
	for dev in presses:
		if "scores" in presses[dev]:
			continue   # (the scoreboard goes up over the replay, #295; the pad's Back is also back and fetch)
		for p in presses[dev]:
			if not String(p) in ["pause", "left", "right", "up", "down"] and not String(p).begins_with("skate_"):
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
	net.own_step()   # #448: this PC's people's skaters as drawn: at once, not a round trip later
	if net.advanced:
		_after_tick(dt, evs)
	else:
		for e in evs:   # (late ones)
			_on_event(e)
			audio.event(e)
			rumble.event(e)
			ward.event(e, replay.ticks())
	if net.host_paused and _run_t - _paused_note > 1.0:
		_paused_note = _run_t
		hud.banner("PAUSED BY THE HOST", UiTheme.GOLD, "", UiTheme.TEXT, 1.2)
	if m != null and m.phase == Match.Phase.OVER and mode == Mode.MATCH and ending == null:
		_show_over()   # (it ended while this PC was in its pause menu)


## A player's camera buttons: R3 / R / middle mouse quick turn, L3 / F puck cam (PlayerCam does the turning; #62: not
## Y any more, which is the class ability in a match).
func _camera_presses(id: int, pc: PlayerCam, pr: Array[String]) -> void:
	if "quick_turn" in pr:
		pc.quick_turn()
	if "puck_cam" in pr:
		var on := pc.toggle_puck_cam()
		hud.toast("PUCK CAM ON" if on else "PUCK CAM OFF", UiTheme.GOLD if on else UiTheme.TEXT, 0.8, [id])


## What skater id's puck cam looks at: the puck, or the chest of whoever carries it; null while id carries it itself.
func cam_target(id: int) -> Variant:
	var holder := _draw_puck.holder
	if holder == id:
		return null
	if holder >= 0 and holder < _draw.size():
		return _draw[holder].pos + Vector3(0.0, 1.0, 0.0)
	return _draw_puck.pos


## Whether each skater's meter is past full and falling (the sim's Skater.charge goes 0 -> 1 -> 0 while held: its
## charge_t, the seconds held, says so).
func _track_charge() -> void:
	for s in m.skaters:
		falling[s.id] = s.charge >= 0.0 and s.charge_t > Match.FILL
		_charge_was[s.id] = s.charge


func _who(id: int) -> String:
	if id < 0 or m == null:
		return ""
	var s := m.skaters[id]
	if tags.has(id):
		return "%s   %s" % [names[id], UiText.class_name_of(s.role)]
	return UiText.class_name_of(s.role)


## Whether a word about skater `id` alone is for this screen: a person on this PC (in a recorded match any person's).
func _mine(id: int) -> bool:
	return humans.has(id) or (watch != null and tags.has(id))


func _on_event(e: Dictionary) -> void:
	var kind := String(e.get("kind", ""))
	if mode == Mode.MATCH and not players.is_empty() and not replay.active and HitStop.freeze_of(e) > 0.0 and bool(Settings.val("hit_stop")):
		hit_stop.hit(e, _draw, _skater_props, humans.keys())   # #485
	event_counts[kind] = int(event_counts.get(kind, 0)) + 1
	rink_view.life.event(e, m, practice)   # #483
	PlayerCam.answer(e, split.cams, m)   # #570 (before the kicks below: the way they tip)
	match kind:
		"goal":
			var team := int(e.get("team", 0))
			var who := int(e.get("who", -1))
			_goal_n = int(e.get("n", 0))
			var won := m.overtime and not practice   # (#485: sudden death: it's over, and says so)
			if hats != null and HatShower.is_trick(_goal_n):   # #300
				hud.hat_trick(UiTheme.team(team), _who(who), _goal_n, won)
				hats.start((m.puck.pos + m.skaters[who].pos) * 0.5, 300 + who * 10 + _goal_n)
			else:
				hud.banner("OVERTIME WINNER" if won else "GOAL!", UiTheme.team(team), "OWN GOAL" if who < 0 else _who(who),
						UiTheme.team(team), 3.6 if won else 2.8)
			moments.goal(team, m.puck.pos, m.puck.vel, "" if practice else ("winner" if won else "goal"))
			cam.kick(0.6)
			split.kick_near(m.puck.pos, 0.5)
		"draw_go":
			# #167: the dropped puck touched the ice: the signal, big, for the centres to tap X
			hud.banner("NOW!", UiTheme.GOLD, "", UiTheme.TEXT, 0.6)
		"draw_jump":
			var early := int(e.get("who", -1))
			if _mine(early):   # #167: a person's tap before the puck landed: locked out a moment
				hud.toast("TOO SOON!", UiTheme.TEXT, 0.6, [early], true)
		"draw":
			var dw := int(e.get("who", -1))
			if dw >= 0:   # #167: who won it and how quick (the old rule, nobody tapped: nothing to say)
				# (#299: and where they sent it; "" on their own stick)
				var sent := String({"back": " BACK", "left": " TO THE WING", "right": " TO THE WING",
						"forward": " FORWARD"}.get(String(e.get("way", "")), ""))
				hud.toast("%s WINS THE DRAW%s  %.2f s" % [_who(dw).to_upper(), sent, float(e.get("react", 0.0))],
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
				var throw := float(e.get("throw", 0.0))   # #445: just short of a kill he is sent flying (the Barbarian's yeet)
				hud.toast("BIG HIT!" if throw < 0.6 else ("YEET!" if m.skaters[by].role == "heavy" else "SENT FLYING!"),
						UiTheme.team(m.skaters[by].team), lerpf(0.8, 1.1, throw), [by, int(e.get("target", by))])
				var target := int(e.get("target", by))
				split.kick_near(m.skaters[target].pos, lerpf(0.45, 0.7, throw))
				cam.kick(lerpf(0.22, 0.35, throw))
		"steal":
			if _mine(int(e.get("who", -1))) or _mine(int(e.get("from", -1))):
				var word := "KNOCKED LOOSE!" if String(e.get("by", "")) in ["hit", "stick"] else "STOLEN!"   # #54, #77
				hud.toast(word, UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1)), int(e.get("from", -1))])
		"head_off":
			# the barbarian's bat swing connects (#63): the head flies, the victim is back on an own end-zone dot in a second (#131)
			var by2 := int(e.get("who", 0))
			hud.toast("HEAD OFF!", UiTheme.team(m.skaters[by2].team), 1.0, [by2, int(e.get("target", by2))])
			split.kick_near(m.skaters[int(e.get("target", by2))].pos, 0.6)
			cam.kick(0.3)
		"arrow_hit":
			# the Ranger's arrow strikes (#115): a light bursts, a medium goes down, a heavy staggers
			var by5 := int(e.get("who", 0))
			var tier5 := String(e.get("tier", ""))
			hud.toast({"explode": "BOOM!", "down": "ARROW!", "stumble": "STAGGERED!"}.get(tier5, "ARROW!"),
					UiTheme.team(m.skaters[by5].team), 0.9, [by5, int(e.get("target", by5))])
			split.kick_near(m.skaters[int(e.get("target", by5))].pos, 0.6 if tier5 == "explode" else 0.4)
		"freeze":
			# the Sorcerer freezes the puck (#159): a word for her, and for the carrier it was taken off
			var by6 := int(e.get("who", 0))
			if _mine(by6) or _mine(int(e.get("from", -1))):
				hud.toast("FROZEN!", UiTheme.team(m.skaters[by6].team), 0.8, [by6, int(e.get("from", -1))])
			split.kick_near(e.get("pos", m.skaters[by6].pos), 0.25)
		"mirrors":
			# her mirrors go up (#163): a word for her own screen only (the copies are the show)
			if _mine(int(e.get("who", -1))):
				hud.toast("MIRRORS!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.6, [int(e.get("who", -1))])
		"mirror_pop":
			# a check went through one of her copies (#163): a word for the one who checked it
			if _mine(int(e.get("by", -1))):
				hud.toast("ILLUSION!", UiTheme.team(m.skaters[int(e.get("by", 0))].team), 0.7, [int(e.get("by", -1))])
		"freeze_none":
			# Y with the puck out of her reach (#159): no cast, no cooldown; say so to the one who pressed
			_refused(int(e.get("who", -1)), {"frozen": "ALREADY FROZEN", "held": "NOT NOW"}.get(String(e.get("why", "")), "TOO FAR"),
					UiTheme.team(m.skaters[int(e.get("who", 0))].team))
		"smite_strike":
			# the Paladin's smite lands (#123): the pillar and the crack are the view's; a word when it reaches someone
			var by6 := int(e.get("who", 0))
			if int(e.get("hits", 0)) > 0:
				hud.toast("SMITE!", UiTheme.team(m.skaters[by6].team), 0.9, [by6])
			split.kick_near(m.skaters[by6].pos, 0.5)
			cam.kick(0.2)
		"roots":
			# the Druid's line of roots (#156): the vines are the view's; a word when it holds anyone, a shake at each held
			var by7 := int(e.get("who", 0))
			var held7: Array = e.get("held", [])
			if held7.size() > 0:
				hud.toast("ROOTED!" if held7.size() == 1 else "ROOTED x%d!" % held7.size(), UiTheme.team(m.skaters[by7].team), 0.9, [by7] + held7)
			for h7 in held7:
				if int(h7) >= 0 and int(h7) < m.skaters.size():
					split.kick_near(m.skaters[int(h7)].pos, 0.3)
		"holy_light":
			# the Paladin's holy light (#161): the aura is the view's; the word for the one who pressed
			if _mine(int(e.get("who", -1))):
				hud.toast("HOLY LIGHT!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.9, [int(e.get("who", -1))])
		"smoke":
			# the Rogue's smoke bomb bursts (#174): the cloud is the view's; a word for the one who threw it
			if _mine(int(e.get("who", -1))):
				hud.toast("SMOKE!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.6, [int(e.get("who", -1))])
		"wrap":
			# his sneak attack, the wrap-around (#283), is under way: the word for the one who pressed
			if _mine(int(e.get("who", -1))):
				hud.toast("SNEAK ATTACK!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1))])
		"wrap_none":
			# Y with the puck where he can't wrap it round: nothing spent; say why to the one who pressed
			_refused(int(e.get("who", -1)), "SKATE ACROSS BEHIND THE NET" if String(e.get("why", "")) == "moving"
					else "GET BEHIND THE NET", UiTheme.team(m.skaters[int(e.get("who", 0))].team))
		"pickpocket":
			# the Rogue's passive (#174): he lifts a carrier's puck; a word for him and for the one robbed
			if _mine(int(e.get("who", -1))) or _mine(int(e.get("from", -1))):
				hud.toast("PICKPOCKET!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.8, [int(e.get("who", -1)), int(e.get("from", -1))])
		"shield":
			# the Cleric's holy shield on a teammate (#175): the bubble is the view's; a word for the two of them
			var by8 := int(e.get("who", 0))
			if _mine(by8):
				hud.toast("HOLY SHIELD!", UiTheme.team(m.skaters[by8].team), 0.9, [by8])
			if _mine(int(e.get("target", -1))):
				hud.toast("SHIELDED!", UiTheme.team(m.skaters[by8].team), 0.9, [int(e.get("target", -1))])
		"shield_none":
			# Y with no teammate to shield in reach (#175): no cast, no cooldown
			_refused(int(e.get("who", -1)), "NO TEAMMATE", UiTheme.team(m.skaters[int(e.get("who", 0))].team))
		"rocket_arm", "guide_arm":
			# #198: the Ranger's rocket or the Cleric's guided shot armed for the next shot (the glow on the blade is the view's)
			if _mine(int(e.get("who", -1))):
				hud.toast("ROCKET READY" if String(e.get("kind", "")) == "rocket_arm" else "GUIDED SHOT READY",
						UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1))])
		"shot":
			# #329: LT let go in a gold band: the burst and the word on that person's own meter (the gold streak is the puck view's)
			var hair: CrossHair = split.hairs.get(int(e.get("who", -1)))
			if bool(e.get("perfect", false)) and hair != null:
				hair.perfect_hit(String(e.get("type", "")) != Match.SLAP)   # #370: the wrist band's is GREAT
		"rocket":
			# #198: her armed shot away; from range (the deadeye) a word for her
			if _mine(int(e.get("who", -1))) and float(e.get("edge", 0.0)) > 0.5:
				hud.toast("DEADEYE!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1))])
		"conc_end":
			# #301: floored or killed, a caster loses the spell she held up (the cue over her is the view's): a word for her
			# and for whoever did it, after this tick's others (the hit's own BOOM! or BIG HIT!)
			var by9 := int(e.get("by", -1))
			if _mine(int(e.get("who", -1))) or _mine(by9):
				var armed := String(e.get("what", "")) in ["blast", "rocket", "guided"]
				hud.toast.call_deferred("CHARGE BROKEN!" if armed else "SPELL BROKEN!",
						UiTheme.team(m.skaters[by9].team) if by9 >= 0 else UiTheme.TEXT, 1.0, [int(e.get("who", -1)), by9])
		"charge_lost":
			if _mine(int(e.get("who", -1))):
				hud.toast("CHARGE LOST", UiTheme.TEXT, 0.6, [int(e.get("who", -1))])
		"guided":
			# the Cleric's guided shot (#175): the golden trail is the puck view's
			if _mine(int(e.get("who", -1))):
				hud.toast("GUIDED!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1))])
		"poke_none":
			# X pressed while a deke or a fake has taken him in (#521): no stick check; say why
			if _mine(int(e.get("who", -1))):
				hud.toast("FAKED OUT", UiTheme.TEXT, 0.7, [int(e.get("who", -1))], true)
		"silenced":
			# Y pressed within a Cleric's silence (#175): nothing happens, no cooldown; say why
			_refused(int(e.get("who", -1)), "SILENCED", UiTheme.team(m.skaters[int(e.get("by", 0))].team))
		"scorched":
			# across a Dragon-Knight's burning trail, and slowed (#456): the flames are the view's; a word for the one in them
			if _mine(int(e.get("who", -1))):
				hud.toast("SCORCHED", UiTheme.EMBER, 0.7, [int(e.get("who", -1))])
		"breath_hit":
			# in a Dragon-Knight's breath (#508): staggered and slowed; a word for him and for whoever breathed it
			if _mine(int(e.get("target", -1))) or _mine(int(e.get("who", -1))):
				hud.toast("SCORCHED", UiTheme.EMBER, 0.9, [int(e.get("target", -1)), int(e.get("who", -1))])
		"storm":
			# the Bulwark's blizzard (#476): the snow is the view's; a word for him, and one for whoever it catches
			if _mine(int(e.get("who", -1))):
				hud.toast("BLIZZARD!", UiTheme.FROST, 0.8, [int(e.get("who", -1))])
		"chilled":
			if _mine(int(e.get("who", -1))):
				hud.toast("SLOWED", UiTheme.FROST, 0.8, [int(e.get("who", -1))])
		"flurry_hit":
			# the Monk's flurry knocks a puck loose (#173): the blade trail is the view's; a word for whoever was in it
			if _mine(int(e.get("who", -1))) or _mine(int(e.get("from", -1))):
				hud.toast("FLURRY!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1)), int(e.get("from", -1))])
		"monk_burst":
			# the Monk's burst of speed with the puck (#173): the wind is the view's; the word for the one who pressed
			if _mine(int(e.get("who", -1))):
				hud.toast("BURST!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1))])
		"tip":
			# the Monk tips a teammate's shot (#173): a word for both of them
			if _mine(int(e.get("who", -1))) or _mine(int(e.get("from", -1))):
				hud.toast("TIPPED!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1)), int(e.get("from", -1))])
		"penguin":
			# the Druid shape-shifts into his penguin (ticket 164): the puff is the view's; a word for whoever plays him
			if _mine(int(e.get("who", -1))):
				hud.toast("PENGUIN!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1))])
		"thorns":
			# the Druid's thorns tangle a stick checker (#141)
			if _mine(int(e.get("who", -1))) or _mine(int(e.get("target", -1))):
				hud.toast("THORNS!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.6, [int(e.get("who", -1)), int(e.get("target", -1))])
		"pin":
			# checked into the boards and held there (#76)
			var by4 := int(e.get("who", 0))
			hud.toast("PINNED!", UiTheme.team(m.skaters[by4].team), 0.8, [by4, int(e.get("target", by4))])
			split.kick_near(m.skaters[int(e.get("target", by4))].pos, 0.4)
		"blast_arm":
			# the barbarian charges his next shot (#160): a word for him (the sparks on his blade are the view's)
			if _mine(int(e.get("who", -1))):
				hud.toast("SHOT CHARGED!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7, [int(e.get("who", -1))])
		"blast_lost":
			if _mine(int(e.get("who", -1))):
				hud.toast("CHARGE LOST", UiTheme.TEXT, 0.6, [int(e.get("who", -1))])
		"blast_hit":
			# his charged shot bursts through a defender (#160); a light or medium also gets its burst's BOOM! below
			var by8 := int(e.get("who", 0))
			if String(e.get("tier", "")) == "down":
				hud.toast("BLASTED!", UiTheme.team(m.skaters[by8].team), 0.9, [by8, int(e.get("target", by8))])
			split.kick_near(e.get("pos", m.skaters[by8].pos), 0.5)
			cam.kick(0.25)
		"burst":
			# a body check big enough explodes its target (#75): a cartoon burst, back on an own end-zone dot in a second (#131)
			var by3 := int(e.get("who", 0))
			hud.toast("BOOM!", UiTheme.team(m.skaters[by3].team), 1.0, [by3, int(e.get("target", by3))])
			split.kick_near(m.skaters[int(e.get("target", by3))].pos, 0.7)
			cam.kick(0.35)


## The final score.
func _show_over() -> void:
	mode = Mode.OVER
	_board_devs.clear()
	show_board(false)
	if ending != null:
		split.cover(true)
		hud.show_skip(false)
	_close_log()
	hud.show_mode("over")
	_tour_settle()
	cup.settle(m)   # #563
	var says := _end_title()
	var sub := "Final score, after overtime" if m.overtime else "Final score"
	menus.show_end(says[0], says[1], "%d  -  %d" % [m.score[0], m.score[1]], sub)
	_over_box()
	menus.update_online(online_info())
	menus.tour_labels(tour_on, tour_guest)
	menus.cup_labels(cup.on, cup.guest)   # #563
	menus.party_labels(party)   # #553
	if watch != null:
		watch_bar.visible = false
		menus.watch_labels()
		if m.phase != Match.Phase.OVER:
			menus.show_end("THE RECORDING ENDS HERE", UiTheme.TEXT, "%d  -  %d" % [m.score[0], m.score[1]], "The match wasn't played to its end")
	if not _tour_end.is_empty():
		menus.show_end.callv(_tour_end)
	if not cup.end.is_empty():
		menus.show_end.callv(cup.end)
	menus.show_screen("over")
	if net.test:
		net.say("test: final box score %s" % str(m.box.pack()).replace(" ", ""))
		net.say("test: final score shown: %d-%d; hands %s" % [m.score[0], m.score[1], Net.hands_text(m)])
	_update_mouse()


## The final score's box score (#295), its MVP the most points on the side that won. Every frame the screen is up: a
## client's last counts can come a moment after the whistle.
func _over_box() -> void:
	var w := -1
	if m.score[0] != m.score[1]:
		w = 0 if m.score[0] > m.score[1] else 1
	menus.show_box(m, names, m.box.mvp(w))


func _process(dt: float) -> void:
	_t += dt
	step_frame(dt)


## One rendered frame: turn the cameras by their players' mouse / right stick, then pose every view.
func step_frame(dt: float) -> void:
	frames += 1
	_update_mouse()
	if m == null:
		ward.sync(null, dt)
		if rink_view != null:
			rink_view.life.rest()
		if stage != null:
			stage.tick(dt)
			menus.lay_stage(stage)   # the planks at the skaters' feet
		elif class_stage != null:
			menus.compendium_frame(dt)
			class_stage.tick(dt)
		else:
			cam.drift(_t)
		return
	var alpha := Engine.get_physics_interpolation_fraction() if fixed_alpha < 0.0 else fixed_alpha
	var live := mode == Mode.MATCH
	if not live:
		alpha = 1.0
	var real := dt
	if watch != null and ending == null:             # #349: at the recording's speed (paused: nothing moves)
		dt *= watch.speed()
		if live:
			alpha = watch.between(alpha)
	if replay.active and _replay_frame(dt if live else 0.0):
		return
	_build_draw(alpha)
	if ending == null:
		net.own.ease_puck(_draw_puck, _draw, real)   # #448
	SkaterView.puck_at = _draw_puck.pos      # (#126: the Sorcerer's ribbon ends at the puck)
	PuckView.smoke_hides = RogueFx.covers(_draw, _draw_puck.pos)   # (#174: in a Rogue's smoke it isn't drawn)
	hit_stop.frame(dt if live else 0.0)
	for i in skater_views.size():
		var as_seen := hit_stop.at(_draw[i])   # #485: a big hit's two bodies hang an instant
		skater_views[i].call("sync", as_seen[0], (dt if live else 0.0) * float(as_seen[1]))
		HitStop.back(_draw[i], as_seen)
	if ending != null:
		ending.bow(skater_views, _draw)
	moments.sync(dt if live else 0.0, m.phase == Match.Phase.GOAL or ending != null, m.phase == Match.Phase.OVER)
	puck_view.call("sync", _draw_puck, dt if live else 0.0)
	ward.sync(_draw_puck, dt if live or mode == Mode.OVER else 0.0)   # #484 (the last ring fades behind the final score)
	if tracks != null:
		tracks.sync(_draw, dt if live else 0.0)
	rink_view.life.watch(m, practice, 1.0 if watch == null else watch.speed())   # #483
	if rink_view.life.cast != null:
		audio.drums(rink_view.life.cast.struck() if live else [])   # #487
	if hats != null:   # #300: gone by the faceoff (a client's pause is the host's, as long as hold() says)
		hats.sync(dt if live else 0.0, Match.GOAL_TIME + (HatShower.hold(_goal_n, replay.cheer) if net.is_client() else m.goal_hold)
				- m.phase_t)
	if shot_arc != null and drill != null:
		shot_arc.sync(drill.arc, drill.arc_id)
	cam.follow(_draw_puck.pos, real)
	if goal_cam.active and replay.scorer >= 0 and replay.scorer < _draw.size():
		goal_cam.follow(_draw[replay.scorer], real if live else 0.0)   # #434 (the drawn copy: smooth, a client's too)
		if live:
			hud.show_skip(_can_cut_cheer())
	if live and ending == null:
		for p in players:
			var pc: PlayerCam = split.cams.get(p.id)
			if pc != null and controls.has(p.device):
				var ctl: Controls = controls[p.device]
				var sk: Skater = m.skaters[p.id]
				pc.steer(ctl.look(dt), dt, cam_target(p.id))
	else:
		(controls["kb1"] as Controls).reset_look()
	if ending == null:
		_targets()
	split.update(_draw, dt, falling)
	if ending != null:
		ending.look(_draw, split, dt if live else 0.0)
	_dev_frame(dt)
	hud.update_match(m)
	if mode == Mode.OVER:
		_over_box()
	hud.draw_prompts(_draw_takers())


## Each person's picture for the HUD's toasts (#464): [[skater id, where it is, where its corner tag is], ...].
func _pictures() -> Array:
	var out: Array = []
	if split.replaying:
		return out
	for id in split.hairs:
		var hair: CrossHair = split.hairs[id]
		out.append([int(id), Rect2(hair.position, hair.size), hair.tag_rect()])
	return out


## Each person's icon: would Y do anything now (#464, Match.y_none), with their crosshair where it is this frame?
func _targets() -> void:
	for p in players:
		var id := int(p.id)
		var hair: CrossHair = split.hairs.get(id)
		var pc: PlayerCam = split.cams.get(id)
		if hair == null or pc == null:
			continue
		var it := Intent.new()
		it.aim = pc.aim_dir()
		it.aim_from = pc.aim_from()
		var last: Intent = _intents.get(id)
		if last != null:
			it.move = last.move
		hair.set_target(m.y_none(m.skaters[id], it) == "")


## Y did nothing for skater `id` (#464): the word in their picture, big, and a ring round their icon.
func _refused(id: int, text: String, color: Color) -> void:
	if not _mine(id):
		return
	hud.toast(text, color, 0.7, [id], true)
	var hair: CrossHair = split.hairs.get(id)
	if hair != null:
		hair.icons.refuse()


## Who on this screen takes the faceoff that's on, for the HUD's prompt (#299): [[their picture, their device], ...]. None in
## practice (no draw there) or once play is on. (Match.centre, not draw_c: a client's mirror has no line-up of its own.)
func _draw_takers() -> Array:
	var out: Array = []
	if (practice and not (tut != null and tut.lesson == Tutorial.Lesson.FACEOFFS)) or m.phase != Match.Phase.FACEOFF \
			or mode != Mode.MATCH:
		return out
	var rects := split.cell_rects()
	for i in players.size():
		var s: Skater = m.skaters[int(players[i].id)]
		if not s.is_goalie() and m.centre(s.team) == s and i < rects.size():
			out.append([rects[i], String(players[i].device)])
	return out


## A frame of a goal's replay (#89): the views posed from the recording, their clips stepped at its speed, its camera.
## False when it just ended (the frame is drawn live instead).
func _replay_frame(dt: float) -> bool:
	if not replay.advance(dt):
		_end_replay()
		return false
	replay.pose(_draw, _draw_puck)
	moments.replay(replay.u, dt)
	hit_stop.clear()
	SkaterView.puck_at = _draw_puck.pos
	PuckView.smoke_hides = RogueFx.covers(_draw, _draw_puck.pos)
	var vdt := dt * replay.speed
	for i in skater_views.size():
		skater_views[i].call("sync", _draw[i], vdt)
	puck_view.call("sync", _draw_puck, vdt)
	ward.sync_replay(_draw_puck, replay.at_tick())   # #484
	if tracks != null:
		tracks.sync(_draw, dt, false)   # #184: the replay lays no marks (live play's stay, fading)
	if hats != null:
		hats.hide_for_replay(dt)   # #300: (they weren't there yet)
	rink_view.life.replay(replay.u, replay.speed)
	replay.place_cam(_draw_puck.pos, dt)
	_dev_frame(0.0)   # (#169: the overlays hidden; the replay camera never shows them anyway)
	(controls["kb1"] as Controls).reset_look()   # (the mouse doesn't turn anyone's camera meanwhile)
	hud.update_match(m)
	return true


## The drawn skaters and puck: the sim's, with position and facing interpolated between the last two ticks.
func _build_draw(alpha: float) -> void:
	var now := ending.m if ending != null else m   # (#485)
	for s in now.skaters:
		var d := _draw[s.id]
		for prop in _skater_props:
			d.set(prop, s.get(prop))
		var from := _prev_pos[s.id]
		if from.distance_to(s.pos) < TELEPORT and not (_prev_out[s.id] and not s.out_of_play()):
			d.pos = from.lerp(s.pos, alpha)
			d.facing = lerp_angle(_prev_facing[s.id], s.facing, alpha)
	if ending == null:
		net.own.draw(_draw, alpha)   # #448: a client's own people's skaters, ahead of the mirror's
	var p := now.puck
	_draw_puck.vel = p.vel
	_draw_puck.spin = p.spin
	_draw_puck.holder = p.holder
	_draw_puck.last_team = p.last_team
	_draw_puck.last_touch = p.last_touch
	for f in PuckView.MARKS:   # #461: what its streaks, trails, glow and ice flower are drawn from
		_draw_puck.set(f, p.get(f))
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
				# (#448: a client's from the skater as drawn, whose blade the shot will leave)
				ov.sync(m, _draw[id] if net.is_client() else m.skaters[id], _draw[id].pos, _intents.get(id), pc.aim_from(), pc.aim_dir())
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
