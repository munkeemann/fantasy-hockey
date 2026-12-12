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
## The join screen: each team has three cards that stay in place, top down Bruiser, Sniper, Dangler (the owner: "keeping
## the order the same and selecting the one below"). A device presses A / Space to take the first free card on a team
## (the side with fewer people), then picks its team (Q / E, LB / RB, or left / right: the same card there if it's
## free) and its card (W / S, up / down: the next card up or down that no other person holds). F / Y swaps the teams'
## factions. Bots take the cards nobody holds. Start / Enter plays. Each person has a cursor of their own: down past
## their last free card takes it to the button row (START, SWAP FACTIONS, BACK; the owner: "I can move down and click
## A on the start button"), where left / right walk along the row, A / Space presses and up or B goes back to the card.
##
## Views: the real ones when their scripts exist (scripts/view/skater_view.gd, rink_view.gd, puck_view.gd, made on
## their own branches; loaded by path so this runs without them), else StandIn's.
##
## Command line (after --):  --bots      skip the menus and watch six bots (the broadcast camera)
##                           --quick     skip the menus: keyboard + mouse plays team 0's Sniper, bots the rest
##                           --practice  skip the menus into practice (keyboard + mouse, a Sniper)
## F11 / Alt+Enter: full screen, anywhere.

enum Mode { MENU, LOBBY, MATCH, PAUSE, OVER }

const ROLES := ["heavy", "medium", "light"]
const SKATER_VIEW := "res://scripts/view/skater_view.gd"
const RINK_VIEW := "res://scripts/view/rink_view.gd"
const PUCK_VIEW := "res://scripts/view/puck_view.gd"
const TELEPORT := 4.0          # m in one tick: a line-up, not skating (drawn there at once, not slid)

var mode := Mode.MENU
var rink_view: Node3D
var cam: BroadcastCam
var split: SplitScreen
var hud: Hud
var menus: Menus
var audio: Audio               # the music, the crowd and the sound effects (scripts/audio.gd)
var puck_view: Node3D
var skater_views: Array[Node3D] = []
var m: Match
var controls := {}             # device name -> Controls
var joined: Array = []         # the join screen's people, in joining order: [{device, team, role (their card), tag,
                               # btn (their cursor: -1 on their card, else on the button Menus.LOBBY_BUTTONS[btn])}]
var factions := ["realm", "greenskins"]   # team 0's, team 1's
var players: Array = []        # everyone with a camera, in split-screen order: [{id, tag, device}]
var humans := {}               # skater id -> device
var tags := {}                 # skater id -> "P1".. for people
var practice := false          # the match on is practice: one person, the puck, both goalies, no clock
var practice_role := "medium"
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
var _prev_puck := Vector3.ZERO
var _skater_props: Array[String] = []   # the Skater fields copied into the drawn ones
var _last_phase := -1
var _last_ot := false
var _log: PlayLog = null       # the play log of a match people play (none in test runs)
var _parked: Array[int] = []   # practice without the sim's own practice mode: the skaters kept off the ice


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
	rink_view = _make_view(RINK_VIEW, StandIn.RinkStandIn)
	rink_view.name = "Rink"
	add_child(rink_view)
	rink_view.call("build")
	if rink_view.has_method("set_wall_fade"):
		rink_view.call("set_wall_fade", true)    # the boards and glass thin out in front of a camera outside them
	cam = BroadcastCam.new()
	cam.name = "Broadcast"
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
	apply_settings()
	Settings.apply_display()
	if "--bots" in args:
		joined.clear()
		_start_match()
	elif "--quick" in args:
		joined = [{"device": "kb1", "team": 0, "role": "medium", "tag": "P1"}]
		_start_match()
	elif "--practice" in args:
		start_practice("kb1", "medium")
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


# --- settings ---

## Reads the settings into everything they steer (at the start, and after any change).
func apply_settings() -> void:
	for k in controls:
		var c := controls[k] as Controls
		c.sens = float(Settings.val("cam_sens"))
		c.invert_y = bool(Settings.val("invert_y"))
	var vol := float(Settings.val("master_vol"))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.0001)))
	AudioServer.set_bus_mute(0, vol <= 0.001)
	if audio != null:
		audio.apply_settings()   # music and effects volumes, the music option, the sound set


## Menus: a person changed this setting (it's saved already).
func setting_changed(key: String) -> void:
	apply_settings()
	if key == "display":
		Settings.apply_display()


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

func enter_menu(screen: String = "front") -> void:
	_leave_match()
	mode = Mode.MENU
	hud.show_mode("menu")
	menus.show_screen(screen)
	_update_mouse()


func quit_game() -> void:
	get_tree().quit()


## Practice alone: this device plays team 0's `role`, with the puck and both goalies, no clock.
func start_practice(dev: String, role: String = "medium") -> void:
	practice_role = role if role in ROLES else "medium"
	joined = [{"device": dev if controls.has(dev) else "kb1", "team": 0, "role": practice_role, "tag": "P1"}]
	_start_match(true)


func pause() -> void:
	if mode != Mode.MATCH:
		return
	mode = Mode.PAUSE
	hud.show_mode("pause")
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
	if practice:
		joined.clear()   # the practice player isn't waiting on the join screen
	practice = false
	for j in joined:
		j["btn"] = -1   # everyone's cursor back on their card
	mode = Mode.LOBBY
	hud.show_mode("lobby")
	menus.show_screen("lobby")
	_refresh_lobby()
	_update_mouse()


## The join screen's Start: whoever pressed it joins first if nobody has.
func lobby_start(dev: String) -> void:
	if joined.is_empty():
		join(dev if controls.has(dev) else "kb1")
	_start_match()


func swap_factions() -> void:
	factions = [factions[1], factions[0]]
	if mode == Mode.LOBBY:
		_refresh_lobby()


func _team_count(team: int) -> int:
	var n := 0
	for j in joined:
		if j.team == team:
			n += 1
	return n


## The joined person on this device, or {}.
func _person(dev: String) -> Dictionary:
	for j in joined:
		if j.device == dev:
			return j
	return {}


## Who holds card `slot` (its place in ROLES: 0 Bruiser, 1 Sniper, 2 Dangler) on `team`, other than `skip`; {} if
## nobody does.
func _holder(team: int, slot: int, skip: Dictionary = {}) -> Dictionary:
	for j in joined:
		if j.team == team and ROLES.find(j.role) == slot and not is_same(j, skip):
			return j
	return {}


## A card on `team` nobody (but `skip`) holds: `prefer` if it's free, else the first free one top down; -1 if none is.
func _free_card(team: int, prefer: int = 0, skip: Dictionary = {}) -> int:
	if prefer >= 0 and prefer < ROLES.size() and _holder(team, prefer, skip).is_empty():
		return prefer
	for slot in ROLES.size():
		if _holder(team, slot, skip).is_empty():
			return slot
	return -1


## A device takes a card: the first free one (top down) on the side with fewer people (team 0 on a tie).
func join(device: String) -> void:
	if not _person(device).is_empty():
		return
	var team := 0 if _team_count(0) <= _team_count(1) else 1
	if _free_card(team) < 0:
		team = 1 - team
	var slot := _free_card(team)
	if slot < 0:
		return
	var used := []
	for j in joined:
		used.append(j.tag)
	var tag := ""
	for n in range(1, 7):
		if not ("P%d" % n) in used:
			tag = "P%d" % n
			break
	joined.append({"device": device, "team": team, "role": ROLES[slot], "tag": tag, "btn": -1})


## A person changes team: onto the same card there if nobody holds it, else the first free one. False when it's full.
func _to_team(me: Dictionary, team: int) -> bool:
	if team == int(me.team):
		return false
	var slot := _free_card(team, ROLES.find(me.role), me)
	if slot < 0:
		return false
	me.team = team
	me.role = ROLES[slot]
	return true


## A person moves to the next card up (dir -1) or down (+1) their team's column, past the cards other people hold. The
## cards themselves stay where they are. False when there's no free card that way.
func _step_card(me: Dictionary, dir: int) -> bool:
	var slot := ROLES.find(me.role) + dir
	while slot >= 0 and slot < ROLES.size():
		if _holder(int(me.team), slot, me).is_empty():
			me.role = ROLES[slot]
			return true
		slot += dir
	return false


## Both teams' line-ups and who plays each card. The cards stay in place: every team is ROLES (Bruiser, Sniper,
## Dangler, skaters t * 3 + 0..2), each person plays the card they hold and bots the rest. Returns {lines, people}:
## lines [[3 roles], [3 roles]], people [[joined entry or null] x3] x2.
func lineups() -> Dictionary:
	var lines := [ROLES.duplicate(), ROLES.duplicate()]
	var people := [[null, null, null], [null, null, null]]
	var extra := []
	for j in joined:
		var slot := ROLES.find(j.role)
		if slot >= 0 and people[j.team][slot] == null:
			people[j.team][slot] = j
		else:
			extra.append(j)   # two on one card (only when set by hand): the first free card instead
	for j in extra:
		var slot: int = people[j.team].find(null)
		if slot >= 0:
			people[j.team][slot] = j
	return {"lines": lines, "people": people}


func _lobby_input(presses: Dictionary) -> void:
	for dev in presses:
		var p: Array = presses[dev]
		if p.is_empty():
			continue
		if "factions" in p:
			swap_factions()
		var me := _person(dev)
		if me.is_empty():
			if "back" in p or "cancel" in p:
				enter_menu()
				return
			if "join" in p:
				join(dev)
			elif "start" in p and joined.is_empty():
				join(dev)
				_start_match()
				return
			continue
		if "start" in p:
			_start_match()
			return
		var btn := int(me.get("btn", -1))
		if btn >= 0:
			# On the button row: left / right walk along it, A / Space presses the button (as a click would), up or
			# B goes back up to the card. Q / E, LB / RB still change team.
			if "left" in p:
				me["btn"] = maxi(btn - 1, 0)
			elif "right" in p:
				me["btn"] = mini(btn + 1, Menus.LOBBY_BUTTONS.size() - 1)
			if "team_prev" in p:
				_to_team(me, 0)
			elif "team_next" in p:
				_to_team(me, 1)
			if "up" in p or "back" in p or "cancel" in p:
				me["btn"] = -1
			elif "join" in p:
				menus.press(Menus.LOBBY_BUTTONS[int(me.btn)])
				if mode != Mode.LOBBY:
					return   # started a match, or left the screen
			continue
		if "team_prev" in p or "left" in p:
			_to_team(me, 0)
		elif "team_next" in p or "right" in p:
			_to_team(me, 1)
		if "up" in p:
			_step_card(me, -1)
		elif "down" in p and not _step_card(me, 1):
			me["btn"] = 0   # down past the last free card: the button row, on START
		if "back" in p or "cancel" in p:
			joined.erase(me)
	_refresh_lobby()


func _refresh_lobby() -> void:
	var lu := lineups()
	var rows := []
	for t in 2:
		for slot in 3:
			var j: Variant = lu.people[t][slot]
			rows.append({"role": lu.lines[t][slot], "tag": j.tag if j != null else "",
					"device": Controls.label_for(j.device) if j != null else "",
					"here": j == null or int(j.get("btn", -1)) < 0})
	# Each person's cursor on the button row: [{tag, team}] per button, in Menus.LOBBY_BUTTONS order.
	var marks := []
	for i in Menus.LOBBY_BUTTONS.size():
		marks.append([])
	for j in joined:
		var b := int(j.get("btn", -1))
		if b >= 0 and b < marks.size():
			marks[b].append({"tag": j.tag, "team": int(j.team)})
	var pads := 0
	for k in controls:
		if k.begins_with("pad"):
			pads += 1
	menus.update_lobby(rows, factions, pads, marks)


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
	m = null
	for v in skater_views:
		v.queue_free()
	skater_views.clear()
	puck_view.visible = false
	split.clear()
	players.clear()
	humans.clear()
	tags.clear()
	_parked.clear()
	falling.clear()
	_charge_was.clear()


## A match from the join screen's people (or practice: the one person, alone).
func _start_match(p_practice: bool = false) -> void:
	_leave_match()
	practice = p_practice
	var lu := lineups()
	var person := {}
	for t in 2:
		for slot in 3:
			var j: Variant = lu.people[t][slot]
			if j != null:
				person[t * 3 + slot] = joined.find(j)
	m = Match.new(lu.lines, factions.duplicate(), person)
	for id in person:
		var j: Dictionary = joined[person[id]]
		tags[id] = j.tag
		humans[id] = j.device
		players.append({"id": id, "tag": j.tag, "device": j.device})
	players.sort_custom(func(x, y): return int(String(x.tag).substr(1)) < int(String(y.tag).substr(1)))
	if practice:
		if "practice" in m:
			m.set("practice", true)   # the sim's own practice mode: no clock
		for s in m.skaters:
			if not s.is_goalie() and not humans.has(s.id):
				_parked.append(s.id)   # kept off the ice by hand (_hold_practice)
	_hold_practice()
	_log = PlayLog.open(m, humans.duplicate(), practice)
	# The views: a skater view per skater (goalies too), the puck.
	for s in m.skaters:
		var v := _make_view(SKATER_VIEW, StandIn.SkaterStandIn)
		v.name = "Skater%d" % s.id
		add_child(v)
		v.call("setup", s.look, s.team, UiTheme.team_3d(s.team))
		v.visible = not s.id in _parked
		skater_views.append(v)
	puck_view.visible = true
	_draw.clear()
	_prev_pos.clear()
	_prev_facing.clear()
	for s in m.skaters:
		_draw.append(Skater.new())
		_prev_pos.append(s.pos)
		_prev_facing.append(s.facing)
	_prev_puck = m.puck.pos
	_last_phase = -1
	_last_ot = false
	var tag_texts := {}
	for s in m.skaters:
		if not s.is_goalie() and not s.id in _parked:
			tag_texts[s.id] = tags.get(s.id, UiText.class_name_of(s.role).capitalize())
	split.setup(m, players, cam, tag_texts)
	_mouse_hold = false
	mode = Mode.MATCH
	hud.show_mode("match")
	hud.begin(m.factions, practice, String(players[0].device) if not players.is_empty() else "kb1")
	menus.show_screen("")
	if practice:
		hud.banner("PRACTICE", UiTheme.GOLD, "", UiTheme.TEXT, 1.6)
	_update_mouse()
	step_frame(0.0)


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
		s.pos = Vector3(sx * 9.0, 0.0, sz * 27.0)
		s.vel = Vector3.ZERO
		if "no_pick" in s:
			s.set("no_pick", 1.0)


func _physics_process(dt: float) -> void:
	step_tick(dt)


## One simulation tick: devices, menus, intents, the match.
func step_tick(dt: float) -> void:
	var presses := {}
	for dev in controls:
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
		Mode.LOBBY:
			_lobby_input(presses)
		Mode.MATCH:
			for dev in presses:
				if "pause" in presses[dev] and (dev == "kb1" or humans.values().has(dev) or humans.is_empty()):
					pause()
					return
			_play_tick(dt, presses)
		Mode.PAUSE:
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
			for dev in presses:
				if "start" in presses[dev]:
					rematch()
					return
				if "back" in presses[dev] or "cancel" in presses[dev]:
					enter_menu()
					return


func _play_tick(dt: float, presses: Dictionary) -> void:
	var intents: Array = []
	for s in m.skaters:
		var it: Intent
		if humans.has(s.id):
			it = Intent.new()
			var c: Controls = controls.get(humans[s.id])
			var pc: PlayerCam = split.cams.get(s.id)
			if c != null:
				var pr: Array[String] = []
				if presses.has(humans[s.id]):
					pr = presses[humans[s.id]]
				if pc != null:
					_camera_presses(s.id, pc, pr)
				var axes := pc.ground_axes() if pc != null else cam.ground_axes()
				c.fill(it, pr, axes[0], axes[1])
			if pc != null:
				# The aim: exactly the ray through the crosshair. No aim help of any kind.
				it.aim = pc.aim_dir()
				it.aim_from = pc.aim_from()
		elif s.is_goalie() or practice:
			it = Intent.new()
		else:
			it = Bot.think(m, s.id)
		intents.append(it)
	for s in m.skaters:
		_prev_pos[s.id] = s.pos
		_prev_facing[s.id] = s.facing
	_prev_puck = m.puck.pos
	_hold_practice()
	m.step(intents, dt)
	if _log:
		_log.tick(m, intents)
	_hold_practice()
	ticks += 1
	for e in m.events:
		_on_event(e)
		audio.event(e)
	audio.tick(dt)
	_track_charge()
	if m.phase != _last_phase:
		if m.phase == Match.Phase.FACEOFF:
			split.reset_behind(m)
		_last_phase = m.phase
	if m.overtime and not _last_ot and not practice:
		hud.banner("OVERTIME", UiTheme.GOLD, "Next goal wins", UiTheme.TEXT, 2.6)
	_last_ot = m.overtime
	if m.phase == Match.Phase.OVER and not practice:
		_show_over()


## A player's camera buttons: R3 / R / middle mouse quick turn, L3 / F puck cam (PlayerCam does the turning).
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
		"faceoff":
			hud.toast("GO!", UiTheme.GOLD, 0.7)
		"save":
			hud.toast("SAVE!", UiTheme.team(m.skaters[int(e.get("who", 6))].team), 0.8)
		"post":
			hud.toast("POST!", UiTheme.GOLD, 0.8)
		"check":
			if bool(e.get("down", false)):
				var by := int(e.get("who", 0))
				hud.toast("BIG HIT!", UiTheme.team(m.skaters[by].team), 0.8)
				var target := int(e.get("target", by))
				split.kick_near(m.skaters[target].pos, 0.5)
				cam.kick(0.25)
		"steal":
			if tags.has(int(e.get("who", -1))) or tags.has(int(e.get("from", -1))):
				hud.toast("STOLEN!", UiTheme.team(m.skaters[int(e.get("who", 0))].team), 0.7)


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
	menus.show_screen("over")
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
	_build_draw(alpha)
	for i in skater_views.size():
		skater_views[i].call("sync", _draw[i], dt if live else 0.0)
	puck_view.call("sync", _draw_puck, dt if live else 0.0)
	cam.follow(_draw_puck.pos, dt)
	if live:
		for p in players:
			var pc: PlayerCam = split.cams.get(p.id)
			if pc != null and controls.has(p.device):
				pc.steer((controls[p.device] as Controls).look(dt), dt, cam_target(p.id))
	else:
		(controls["kb1"] as Controls).reset_look()
	split.update(_draw, dt, falling)
	hud.update_match(m)


## The drawn skaters and puck: the sim's, with position and facing interpolated between the last two ticks.
func _build_draw(alpha: float) -> void:
	for s in m.skaters:
		var d := _draw[s.id]
		for prop in _skater_props:
			d.set(prop, s.get(prop))
		var from := _prev_pos[s.id]
		if from.distance_to(s.pos) < TELEPORT:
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
