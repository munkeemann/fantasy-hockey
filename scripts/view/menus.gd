class_name Menus
extends CanvasLayer
## Every screen that isn't the match itself, over the rink: the front menu, practice (pick a class), the join screen,
## settings, the pause menu and the final score. One look (UiTheme), and all of it works with the mouse, the keyboard
## (arrows or WASD, Enter / Space) and any gamepad on its own (stick or d-pad, A presses, B goes back): whatever has
## focus glows torchlight gold.
##
## Game owns what happens: a button here calls press(id), which calls back into Game. Esc / B come in from Game's own
## device reading (back()), so a press never counts twice. The join screen is the exception: there every device does
## its own thing (join, pick a side, a spot and a class: Game._lobby_input), so nothing has focus and Game reads the
## devices. It is planks over Game's JoinStage (#251: the skaters at centre ice; see "the join screen" below): each
## person's own panel along the bottom names the buttons for what they're choosing, and their cursor (a lit plank in
## their team's colour, their tag on it) can go on to START and BACK, the bots (#200: left / right their class), their
## side's faction (#114) and the arena. The mouse works on all of it: a click on a skater takes that spot, < > step.
##
## Online play (scripts/net/net.gd): Host and Join on the front menu; "join" (address, port, a keypad for gamepads,
## recent hosts, the connection's status); the join screen, pause menu and final score say who hosts and leave out
## what only the host decides (update_online); "notice" says why online play ended.
##
## Each person's hand (#44): their panel on the join screen says "Shoots: RIGHT" or "Shoots: LEFT" beside the
## button that switches it (H on the keyboard, X on a gamepad; Game does the switching). Practice has a Shoots row
## under the Drill row (X / H switch it too, from anywhere on the screen). Until a person picks, they shoot their
## card's usual side (Match.class_hand).
##
## PLAY opens a screen of cards, one for every way to play (#562, "play"); LEARN a window beside it ("learn").
##
## The compendium (scripts/view/compendium.gd): the classes and how to play, over Game's ClassStage.
##
## For tools: show_screen(name), press(id), state().

const SCREENS := ["front", "play", "learn", "practice", "tutorial", "compendium", "lobby", "party", "settings", "developer", "credits", "pause", "over", "join",
		"invite",   # (#532: Steam friends to ask in, over the join screen or the bracket)
		"people",   # (#551: PeopleView: the players on other PCs, and who's blocked)
		"notice",
		"tour_home", "tour_start", "tour_bracket", "tour_end",   # (#306: TournamentView)
		"tour_camp",   # (#312: CampView)
		"cup_hall", "cup_bracket",   # (#563: CupView)
		"share"]   # (#399: the ask about sending match logs, LogShare)
## The join screen's button row, left to right. The arena's plank (#51) hangs under the devices' at the top (#251): a click
## or a person's cursor steps Settings' "arena" (Castle, Tavern, Elven); a client's shows the host's and does nothing.
## INVITE (#532) is there only for a host with Steam, PLAYERS (#551) with another PC in the game: in the ice's
## other corner, one press left of START (the row goes round).
const LOBBY_BUTTONS := ["lobby_start", "lobby_back", "lobby_invite", "lobby_people"]
const FRIENDS_SHOWN := 10      # rows on the invite screen, in two columns
const LOOK_SECS := 1.0         # how often those lists look at Steam again
const KEYPAD := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", ".", "DEL"]

var game: Node                 # scripts/game.gd
var screen := ""               # the one showing ("": none, the match is on)
var last_dev := "kb1"          # the device that last pressed something here: it plays practice

var _root: Control
var _screens := {}             # name -> Control
var _first := {}               # name -> the Control that gets focus when the screen opens
var _buttons := {}             # id -> Button
var _from := "front"           # where settings goes back to
var _front_text: Label
var _front_frame: Panel          # #543: the wood round the front menu
var _learn_box: PanelContainer   # #543, #562: the window beside LEARN
var _learn_text: Label         # the line under its three choices
var _play_lines := {}          # #562: PLAY's cards: the button -> its line
var _practice_text: Label
var _practice_dev: Label
var _drill_row: UiOption        # the practice screen's Drill: Free skate, Shooting (#35) or Checking (#87)
var _hand_row: UiOption         # the practice screen's Shoots: Right or Left (#44)
var _spot_row: UiOption         # the practice screen's Spot, under Drill on the Shooting drill only (#378)
var _side_row: UiOption         # the practice screen's Side: the faction you skate for (#514)
var _skin_row: UiOption         # the practice screen's Look: the skin of the class card in focus (#361)
var _controls_grid: GridContainer = null   # the pause card's controls (#103: a skater's or a goalie's)
var _controls_goalie := false
var _controls_practice := false
var _practice_role := "ranger"  # the practice class card last in focus (its usual side shows until the person picks)
const CARD_COLS := 4               # practice's class cards per row (#151: four of 290 px fit the 1600 px canvas)
var _setting_rows := {}        # key -> UiOption (the settings screen's and the Developer page's)
var _cam_pad_cell: HBoxContainer   # #109: the pause card's gamepad button for the puck cam (L3, or "L3 off")
var _page := 0                 # the settings screen's page showing (Settings.PAGES, #465)
var _pages: Array[VBoxContainer] = []
var _page_text: Label                # the line under the rows
var _page_tabs: Array[Button] = []
var _dev_text: Label           # the Developer page: what its overlays do
var buttons_view: ButtonsView        # #550: which button does what
var _practice_line := ""       # the practice screen's line as written, before the device's buttons go in (UiText.by_device)
var _tut_line := ""            # ... and the tutorial screen's
var _shot_mode_text: Label     # the Developer page: what the shooting mode in use does
var _slots: Array[Dictionary] = []   # join screen: the eight spots, team * 4 + place (_build_spot)
var _faction_heads: Array[Label] = []
var _faction_boxes: Array[PanelContainer] = []   # each side's faction picker (#114)
var _lobby_net_box: Control
var _lobby_help: PanelContainer   # what the row somebody is on does: in the address's place meanwhile
var _lobby_over := ""          # ... the row under the mouse
var _lobby_on := ""            # ... and under a cursor
var _lobby_marks := {}         # join screen button, "lobby_arena", "faction0" / "faction1" -> its row of tags (HBoxContainer)
var _lobby_devices: HBoxContainer   # the top plank: every device and who has it
var _lobby_hint: Label               # #531: what a stray key was taken for
var _lobby_cells: GridContainer     # the bottom row: each person here
var _cells: Array[Dictionary] = []  # what those panels say (state())
var _lobby_net: PanelContainer
var _over_title: Label
var _over_score: Label
var over_board: ScoreBoard         # #295: the box score
var _over_sub: Label
var _over_note: Label
var _pause_note: Label
var _tut_text: Label           # #398: the tutorial screen's line about the lesson in focus
var _pause_spot: UiOption      # dev note 12-18: the Shooting drill's Spot row on the pause menu too
var _footers := {}             # screen name -> its prompts along the bottom
var _online := {"role": ""}    # update_online's last
var _lobby_online: Label
var _lobby_online_sub: Label
var _addr: LineEdit
var _port: LineEdit
var _type_into: LineEdit       # the box the keypad types into (the last one in focus)
var _recent_row: HBoxContainer
var _join_status: Label
var _join_update: Button       # #350: UPDATE beside CONNECT, when a join failed for the version and there's an update
var _join_tried := ""          # (the address as the failed join left it: the button takes the focus only if nobody typed)
var _update: UpdateButton      # the front menu's
var _compendium: Compendium
var _party_over := false          # #553: ... a party's (party_labels)
var _tour_on := false            # #306: the final score and the pause menu are a tournament match's (tour_labels)
var _watched := false            # #349: the final score's words are a recorded match's (watch_labels)
var party_view: PartyView          # #542: RANKED / UNRANKED's party
var people_view: PeopleView        # #551: PLAYERS
var credits: Credits               # #554
var cup_view: CupView              # #563: a tournament between people
var tour_view: TournamentView      # #306: the tournament's screens
var _friends_row: HBoxContainer    # #532: the JOIN screen: friends' games to join
var _friends_box: GridContainer    # the invite screen's friends
var _invite_text: Label
var _invite_page := 0
var _invite_from := "lobby"        # where the invite screen goes back to
var _asked := {}                   # Steam id -> msec: who was asked
var _lists: Array[String] = ["", ""]             # what the two lists show (as text: drawn again only when it changes)
var _look := 0.0
var _notice_title: Label
var _notice_text: Label


func _ready() -> void:
	add_to_group("menus")   # (Updater._between_games)
	layer = 2
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.make()
	add_child(_root)
	_build_front()
	_build_play()
	_build_learn()
	_build_practice()
	_build_tutorial()
	_build_compendium()
	_build_lobby()
	party_view = PartyView.new(self)
	party_view.build()
	_build_settings()
	_build_developer()
	buttons_view = ButtonsView.new(self)
	buttons_view.build()
	credits = Credits.new(self)   # #554
	credits.build()
	_build_pause()
	_build_over()
	_build_join()
	_build_invite()
	people_view = PeopleView.new(self)
	people_view.build()
	_build_notice()
	_build_share()
	tour_view = TournamentView.new(self)
	tour_view.build()
	cup_view = CupView.new(self)
	cup_view.build()
	for k in _screens:
		(_screens[k] as Control).visible = false


# --- showing ---

func show_screen(name: String) -> void:
	if screen == "buttons":
		buttons_view.stop()
	if name == "settings" and not screen in ["settings", "developer", "buttons", "credits"]:
		_from = screen if screen != "" else "pause"
		_show_page(0)
	elif name == "settings" and screen == "settings":
		_refresh_settings()   # (F11: what's in focus keeps it)
		return
	if name == "invite" and screen != "invite":
		_invite_from = screen
		_invite_page = 0
		_asked = {}
	if name == "people" and screen != "people":
		people_view.opened(screen)
	screen = name
	if game != null:
		game.show_class_stage(name == "compendium")
	for k in _screens:
		(_screens[k] as Control).visible = k == name or (k == "front" and name == "learn")   # (#543: it pops out over it)
	_lay_learn(name == "learn")
	if name == "play":
		_say_play()
	if name in ["settings", "developer"]:
		_refresh_settings()
	elif name == "buttons":
		buttons_view.opened()
	elif name == "pause":
		refresh_controls()
	elif name == "practice":
		_practice_dev.text = _dev_line()
		_drill_row.show_value(Settings.text_of("drill"), -1.0)
		_show_spot_row()
		_show_practice_hand()
		_show_practice_skin()
	elif name == "join":
		_refresh_join()
	elif name == "invite":
		_lists[1] = ""
		_show_invite()
	elif name == "compendium":
		_first[name] = _compendium.open()
	elif name.begins_with("tour_"):
		tour_view.opened(name)
	elif name.begins_with("cup_"):
		cup_view.opened(name)
	var f: Control = _first.get(name)
	if f != null and f.is_inside_tree():
		f.grab_focus()
		if f is LineEdit:
			(f as LineEdit).edit()   # type straight away
	elif _root.is_inside_tree():
		var owner := get_viewport().gui_get_focus_owner()
		if owner != null:
			owner.release_focus()


## Focus to a button of the screen showing, by its id (back from what it opened).
func focus_on(id: String) -> void:
	var b := _buttons.get(id) as Button
	if b != null and b.is_visible_in_tree():
		b.grab_focus()


## Esc / B. Returns false when this screen has nowhere to go back to (Game decides).
func back() -> bool:
	match screen:
		"settings":
			show_screen(_from)
			return true
		"developer":
			show_screen("settings")
			return true
		"buttons":
			show_screen("settings")
			focus_on("settings_buttons")
			return true
		"credits":
			show_screen("settings")
			focus_on("settings_credits")
			return true
		"play":
			show_screen("front")
			focus_on("play")
			return true
		"learn":
			show_screen("front")
			focus_on("learn")
			return true
		"practice":
			show_screen("front")
			focus_on("practice")   # (#539: back on the button it was opened from, as the others)
			return true
		"tutorial":
			show_screen("learn")
			focus_on("tutorial")
			return true
		"compendium":
			show_screen("learn")
			focus_on("compendium")
			return true
		"join":
			game.net.stop()   # stop trying to connect
			game.party.close()   # (#553: ... and to get back to a party's match)
			show_screen("front")
			focus_on("join")
			return true
		"notice":
			show_screen("front")
			return true
		"invite":
			show_screen(_invite_from)
			return true
		"people":
			people_view.back()
			return true
		"share":
			show_screen("front")   # (not answered: asked again next launch; off till then)
			return true
	if screen.begins_with("tour_"):
		tour_view.back()
		return true
	if screen.begins_with("cup_"):
		cup_view.back()
		return true
	return false


## A button, by its id (the buttons call this; tools can too).
func press(id: String) -> void:
	if game != null:
		game.swallow()
	Audio.ui("back" if id in ["back", "settings_back", "dev_back", "buttons_back", "credits_back", "leave", "over_menu", "lobby_back", "party_back", "join_back", "comp_back", "tour_menu", "cup_leave", "invite_back", "people_back", "people_no"] else "select")
	if id.begins_with("people_"):
		people_view.press(id)
		return
	if id.begins_with("bind_") or id.begins_with("buttons_"):
		buttons_view.press(id)
		return
	match id:
		"settings_buttons":
			show_screen("buttons")
		"play":
			show_screen("play")
		"learn":
			show_screen("learn")
		"play_bots":
			game.enter_lobby()
		"play_ranked", "play_unranked":
			if not id in UiText.TO_COME:   # (#564: its card says so)
				game.open_party(id.substr(5), last_dev)   # #542
		"party_ready", "party_start":
			game.mouse_press(id)
		"party_invite":
			game.party.invite()
		"party_back":
			game.leave_lobby()
		"party_side_prev", "party_side_next":
			if game.party.leads_here():
				game.step_faction(0, 1 if id.ends_with("_next") else -1)
		"host":
			game.host_game()
		"join":
			show_screen("join")
		"join_connect":
			game.join_game(_addr.text, int(_port.text) if _port.text.strip_edges().is_valid_int() else -1)
			_refresh_join()
		"join_back", "invite_back":
			back()
		"lobby_invite":
			show_screen("invite")
		"lobby_people", "party_people", "pause_people", "join_people":
			show_screen("people")
		"invite_more":
			_invite_page += 1
			_show_invite()
		"join_update":
			show_screen("front")   # (the progress shows there, and the new version starts from there)
			_update.press()
		"notice_ok":
			show_screen("front")
		"share_yes", "share_no":
			LogShare.answer(id == "share_yes")   # #399
			show_screen("front")
		"over_teams":
			game.enter_lobby()
		"tournament":
			game.tour_open()
		"player_cup":
			game.cup.open(last_dev)   # #563
		"practice":
			show_screen("practice")
		"tutorial":
			show_screen("tutorial")   # #398
		"tut_all":
			game.start_tutorial(last_dev, 0, true)
		"skip_lesson":
			game.tut_next()
		"watch":
			game.start_watch()
		"compendium":
			show_screen("compendium")
		"settings", "settings_p":
			show_screen("settings")
		"quit":
			game.quit_game()
		"back", "settings_back", "dev_back", "credits_back", "comp_back":
			back()
		"settings_dev":
			show_screen("developer")
		"settings_credits":
			show_screen("credits")
		"credits_page_prev", "credits_page_next":
			credits.turn_page(1 if id.ends_with("_next") else -1)
		"settings_reset":
			Settings.reset()
			game.apply_settings()
			game.apply_graphics()
			Settings.apply_display()
			game.setting_changed("arena")   # #51: the castle back up behind the menus (a match on keeps its arena)
			game.setting_changed("ice")            # ... and what does change in a match
			game.setting_changed("dev_overlays")
			_refresh_settings()
		"resume":
			game.resume()
		"lobby_back":
			game.leave_lobby()
		"leave", "over_menu":
			game.enter_menu()
		"rematch":
			game.rematch()
		"lobby_start":
			game.lobby_start(last_dev)
		"lobby_arena":
			game.step_arena()
		"lobby_bots":
			game.step_difficulty()   # #271
		_:
			if id.begins_with("lobbybot"):
				# #200: a bot's arrows, "lobbybot<slot>_prev" / "_next": that spot's bot (team, place)
				var i := int(id.substr(8).get_slice("_", 0))
				if i >= 0 and i < _slots.size() and int(_slots[i].get("bot", -1)) >= 0:
					game.step_bot(i / 4, int(_slots[i].bot), 1 if id.ends_with("_next") else -1)
				elif i >= 0 and i < _slots.size() and bool(_slots[i].get("mine", false)):
					game.mouse_press("class_next" if id.ends_with("_next") else "class_prev")   # #251: the person's own
			elif id.begins_with("party"):   # (the arrows on their own plank, "party<slot>_prev")
				game.mouse_press("class_next" if id.ends_with("_next") else "class_prev")
			elif id.begins_with("settings_page"):
				_show_page(int(id.substr(13)))   # #465: a click on a page's name
			elif id.begins_with("spot"):
				game.mouse_press(id)   # #251: a click on a skater or its plank
			elif id.begins_with("faction") and id.length() > 8:
				# #114: a side's faction picker's arrows, "faction0_prev" ... "faction1_next"
				game.step_faction(int(id.substr(7, 1)), 1 if id.ends_with("_next") else -1)
			elif id.begins_with("tour_"):
				tour_view.press(id)
			elif id.begins_with("cup_"):
				cup_view.press(id)
			elif id.begins_with("practice_"):
				game.start_practice(last_dev, id.substr(9))
			elif id.begins_with("tut_"):
				game.start_tutorial(last_dev, int(id.substr(4)))   # #398: one lesson
			elif id.begins_with("key_"):
				_keypad(id.substr(4))
			elif id.begins_with("steamgame_"):
				game.net.steam.join_lobby(int(id.substr(10)))   # #532
			elif id.begins_with("ask_"):
				_ask_friend(int(id.substr(4)))
			elif id.begins_with("recent_"):
				var list := Net.recent()
				var i := int(id.substr(7))
				if i < list.size():
					var item := String(list[i])
					_addr.text = item.get_slice(":", 0)
					_port.text = item.get_slice(":", 1) if item.count(":") == 1 else str(Settings.val("net_port"))
					game.join_game(_addr.text, int(_port.text))
					_refresh_join()


func state() -> Dictionary:
	var focus := ""
	if _root.is_inside_tree():
		var owner := get_viewport().gui_get_focus_owner()
		if owner != null:
			focus = String(owner.get_meta("id", owner.name))
	var slots := []   # the join screen's eight spots, team * 4 + place
	for s in _slots:
		var tag := (s.who as Label).text
		var person := String(s.get("person", ""))
		var cell := {}
		for c in _cells:
			if c.tag == person:
				cell = c
		slots.append({"who": tag, "name": (s.name as Label).text,
				"step": (s.step as Label).text if (s.tag as Control).visible else "", "hand": cell.get("hand", ""),
				"key": cell.get("key", ""), "skin": cell.get("skin", ""), "arrows": (s.prev as Control).visible, "bot": int(s.bot),
				"rect": (s.panel as Control).get_global_rect()})
	var marks := {}   # join screen button, faction or arena -> the tags on it
	for id in _lobby_marks:
		marks[id] = _texts(_lobby_marks[id])
	var devices := []
	for d in (_lobby_devices.get_children() if _lobby_devices != null else []):
		devices.append(" ".join(PackedStringArray(_texts(d))))
	return {"screen": screen, "party": party_view.state(), "compendium": _compendium.state(), "focus": focus, "from": _from, "slots": slots, "marks": marks, "cells": _cells.duplicate(true), "devices": devices,
			"practice_hand": _hand_row.value_text(), "practice_spot": _spot_row.value_text() if _spot_row.visible else "", "practice_side": _side_row.value_text(), "practice_skin": _skin_row.value_text(), "practice_text": _practice_text.text,
			"factions": [_faction_heads[0].text, _faction_heads[1].text], "over": _over_title.text,
			"over_score": _over_score.text, "online": _online.duplicate(),
			"online_line": _lobby_online.text if _lobby_net.visible else "", "join_status": _join_status.text,
			"notice": _notice_text.text, "buttons": {"lobby_start": (_buttons["lobby_start"] as Button).visible,
			"lobby_back": (_buttons["lobby_back"] as Button).text,
			"lobby_arena": (_buttons["lobby_arena"] as UiOption).value_text(),
			"lobby_bots": (_buttons["lobby_bots"] as UiOption).value_text(), "rematch": (_buttons["rematch"] as Button).visible,
			"over_teams": (_buttons["over_teams"] as Button).visible, "over_menu": (_buttons["over_menu"] as Button).text,
			"leave": (_buttons["leave"] as Button).text}}


## The words on the labels in a row, its boxes' too.
static func _texts(n: Node) -> Array:
	var out := []
	for l in n.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return out


## Who is using the menus: the last device that pressed something (it's the one that plays practice).
func _input(e: InputEvent) -> void:
	if screen == "":
		return
	if buttons_view.asking != "" and not Controls.muted:   # #550: it waits for a press, whatever that does elsewhere
		buttons_view.take(e)
		get_viewport().set_input_as_handled()
		return
	var dev := ""
	if e is InputEventJoypadButton and e.pressed:
		dev = "pad%d" % e.device
	elif e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.6:
		dev = "pad%d" % e.device
	elif (e is InputEventKey or e is InputEventMouseButton) and e.is_pressed():
		dev = "kb1"
	if dev != "" and dev != last_dev:
		last_dev = dev
		_practice_dev.text = _dev_line()
		_show_practice_hand()   # this person's side
		_show_practice_skin()   # ... and skin (#361)
		_say_practice(_practice_line)   # #465: the words name this device's buttons
		_say_tutorial(_tut_line)
		_refresh_settings()
		if screen == "compendium":
			_compendium.set_device(dev)
		elif not e is InputEventMouseButton:   # (a click lands on the card as it is)
			tour_view.device_changed()
	# #465: LB / RB or Q / E turn the settings' pages, any device's; #550: and the buttons screen's devices.
	if screen in ["settings", "buttons", "cup_hall"] and not Controls.muted and e.is_pressed() and not e.is_echo():   # (muted: typing an F1 note)
		var way := 0
		if e is InputEventJoypadButton:
			way = int(e.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(e.button_index == JOY_BUTTON_LEFT_SHOULDER)
		elif e is InputEventKey:
			way = int(e.physical_keycode == KEY_E) - int(e.physical_keycode == KEY_Q)
		if way != 0 and screen == "cup_hall":   # #566
			cup_view.turn(way)
			get_viewport().set_input_as_handled()
			return
		if way != 0:
			Audio.ui("move")
			if screen == "buttons":
				buttons_view.turn(way)
			else:
				_show_page(posmod(_page + way, _pages.size()))
			get_viewport().set_input_as_handled()
			return
	if screen == "credits" and credits.input(e):
		get_viewport().set_input_as_handled()
		return
	if screen == "learn" and not Controls.muted and e.is_action_pressed("ui_left"):
		Audio.ui("back")
		back()   # #543: back onto LEARN, where it came out of
		get_viewport().set_input_as_handled()
		return
	# Nothing in focus (a click on empty space dropped it): the first move or accept picks the screen's first button.
	var first: Control = _first.get(screen)
	if first != null and get_viewport().gui_get_focus_owner() == null:
		for action in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]:
			if e.is_action_pressed(action):
				first.grab_focus()
				get_viewport().set_input_as_handled()
				return


func _dev_line() -> String:
	var other := "press A on a gamepad to use it" if last_dev == "kb1" else "press a key to use the keyboard"
	return "You play with:  %s   (%s)" % [Controls.label_for(last_dev), other]


# --- building blocks ---

## A full-screen layer: a dim over the rink and a centred column for the content.
func _screen(name: String, dim: float = 0.6) -> VBoxContainer:
	var s := ColorRect.new()
	s.color = Color(UiTheme.SHADE, dim)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(s)
	_screens[name] = s
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(c)
	var v := UiTheme.vbox(14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	return v


## id names the button (state().focus, tools); action is what press() gets (the id unless given).
func _button(id: String, text: String, width: int = 380, focusable: bool = true, action: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 60)
	b.set_meta("id", id)
	b.pressed.connect(press.bind(action if action != "" else id))
	if focusable:
		b.mouse_entered.connect(b.grab_focus)
	else:
		b.focus_mode = Control.FOCUS_NONE
	_buttons[id] = b
	# #219: a button too narrow for a plank's iron corners (arrows, the keypad) keeps the small flat look.
	if width < 170:
		b.theme_type_variation = "Chip"
		return b
	# #219: the focused plank has a lantern hung on it (the mock-up's).
	var lamp := UiTheme.lantern()
	if lamp != null and focusable:
		b.focus_entered.connect(func() -> void: b.icon = lamp)
		b.focus_exited.connect(func() -> void: b.icon = null)
	return b


func _title(text: String, variation: String = "H1") -> Label:
	var l := UiTheme.label(text, variation)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A screen's title on its wood plank (#567, Sean: "I want the Practice header to have the wood plank background. All screen
## headers should have this").
func _header(text: String) -> Control:
	return on_plank(_title(text))


static func on_plank(c: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Header"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(c)
	return p


func _centered(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


## The prompts along the bottom edge of a screen (again: they replace the last ones).
func _footer(name: String, prompts: Array) -> void:
	if _footers.has(name):
		(_screens[name] as Control).remove_child(_footers[name])
		(_footers[name] as Node).queue_free()
	var h := UiTheme.hbox(26)
	_footers[name] = h
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	h.offset_top = -58
	h.offset_bottom = -22
	for p in prompts:
		h.add_child(UiTheme.prompt(p[0], p[1], p[2]))
	(_screens[name] as Control).add_child(h)


func _panel(inner: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(inner)
	return p


# --- front menu ---

const FRONT_H := 54            # a plank of the front menu
const LOGO := "res://assets/ui/logo.png"   # #379
const LOGO_W := 500.0          # px wide the logo is drawn (at 720 high)
const COLUMN_LOW := 0.89       # the column is centred between the top of the canvas and here
const COLUMN_RIGHT := 0.385    # the dark column's right edge, of the canvas's width


## The dark column with the logo, for a screen's planks to hang under (the front menu's).
func _oak_column(name: String) -> VBoxContainer:
	# #219 (the owner's pick of the mock-ups, docs/ui/concepts/front_oak.jpg): a dark column down the left with the
	# title on an icy beam and the menu's planks, the arena left in view on the right.
	var v := _screen(name, 0.12)
	var c := v.get_parent() as Control
	# #543 (Sean: "Add the wooden boarder to the full main menu screen also"): the windows' frame, the logo hung over its top
	var strip := Panel.new()
	strip.name = "Frame"
	strip.add_theme_stylebox_override("panel", _root.theme.get_stylebox("panel", "PanelContainer"))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.anchor_left = 0.41 - COLUMN_RIGHT   # (the planks' middle is its middle)
	strip.anchor_right = COLUMN_RIGHT
	strip.anchor_top = 0.14
	strip.anchor_bottom = 0.86
	_front_frame = strip
	c.get_parent().add_child(strip)
	c.reparent(strip, false)
	var tall := strip.anchor_bottom - strip.anchor_top
	c.anchor_top = -strip.anchor_top / tall   # (centred between the top and COLUMN_LOW: the logo hangs over the frame's top)
	c.anchor_bottom = (COLUMN_LOW - strip.anchor_top) / tall
	# #379 (the owner: "this is going to be our logo/banner"): the painted logo, tools/make_logo.py
	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.texture = load(LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(LOGO_W, LOGO_W * 487.0 / 1200.0)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(logo)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	v.add_child(gap)
	return v


## The line under a column's planks. Always three lines' room (the longest words), so the logo and the buttons stay put
## as the focus moves (#458).
func _column_text(col: Control, text: String) -> Label:
	var l := _title(text, "Dim")
	l.custom_minimum_size = Vector2(500, 100)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", UiTheme.WOOD_TEXT)
	col.add_child(l)
	return l


func _build_front() -> void:
	var v := _oak_column("front")
	var col := UiTheme.vbox(5)
	# #562, Sean: "I want to go with option 3 for the main menu, but I also want to add a "Practice" button to the main menu
	# right under "Play"": every way to play is a card behind PLAY, the rest that teaches the game a window beside LEARN.
	for it in [["play", "PLAY"], ["practice", "PRACTICE"], ["join", "JOIN A FRIEND"], ["learn", "LEARN"]]:
		var b := _button(it[0], it[1])
		b.custom_minimum_size.y = FRONT_H
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.focus_entered.connect(_front_focus.bind(it[0]))
		col.add_child(b)
	var row := UiTheme.hbox(10)   # side by side, together as wide as a button
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for it in [["settings", "SETTINGS"], ["quit", "QUIT"]]:
		var b := _button(it[0], it[1], 185)
		b.custom_minimum_size.y = FRONT_H
		b.focus_entered.connect(_front_focus.bind(it[0]))
		row.add_child(b)
	side_by_side(row.get_children())
	col.add_child(row)
	_front_text = _column_text(col, UiText.MENU_TEXT.play)
	_front_text.custom_minimum_size.x = 440   # (clear of the frame's wood)
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(col)
	_first["front"] = _buttons["play"]
	# The in-game updater's word about a new version (scripts/view/update_button.gd): shows only in a release build with
	# news, big, at the top of the open right side (#350; the column has no room for it). Up or right from PLAY goes to it.
	_update = UpdateButton.new()
	_update.button.focus_entered.connect(_front_focus.bind("update"))
	_update.anchor_left = 0.69
	_update.anchor_right = 0.69
	_update.anchor_top = 0.06
	_update.anchor_bottom = 0.06
	_update.grow_horizontal = Control.GROW_DIRECTION_BOTH
	(_screens["front"] as Control).add_child(_update)
	_footer("front", [["Move", "W S", "D-pad"], ["Select", "Enter", "A"], ["Full screen", "F11", ""]])
	(_footers["front"] as Control).anchor_left = COLUMN_RIGHT   # (beside the column)


## The way between PLAY and the front menu's UPDATE, for the keys and a gamepad: only while it has a button (a neighbour
## that's hidden would swallow the press).
func _link_update() -> void:
	var play := _buttons["play"] as Button
	var on := _update.visible and _update.button.visible
	if on == (play.focus_neighbor_top != NodePath()):
		return
	play.focus_neighbor_top = play.get_path_to(_update.button) if on else NodePath()
	play.focus_neighbor_right = play.focus_neighbor_top
	for side in [SIDE_LEFT, SIDE_BOTTOM]:
		_update.button.set_focus_neighbor(side, _update.button.get_path_to(play))
	for side in [SIDE_RIGHT, SIDE_TOP]:
		_update.button.set_focus_neighbor(side, NodePath("."))


func _front_focus(id: String) -> void:
	_front_text.text = UiText.MENU_TEXT.get(id, "")
	if id == "play" and bool(Settings.val("tut_hint")):
		_front_text.text = UiText.TUT_HINT   # #398: till the tutorial has been opened once


# --- PLAY: a card for every way to play; LEARN: a window beside it ---

const CARD_PIC := Vector2(446, 211)
const PLAY_COLS := 3
## PLAY's cards, row by row: the button, its name, its picture (assets/ui/modes, cut from the game's own screenshots).
const PLAY_CARDS := [["play_bots", "MATCH WITH BOTS", "bots"], ["host", "HOST FOR FRIENDS", "friends"], ["play_ranked", "RANKED", "ranked"],
		["tournament", "LORDS' TOURNAMENT", "lords"], ["player_cup", "PLAYER TOURNAMENT", "players"], ["play_unranked", "UNRANKED", "unranked"]]


## #562: every way to play on one screen, a picture and a line each. It opens on the match with bots, so A twice is still
## the way into a match (#540).
func _build_play() -> void:
	var v := _screen("play", 0.72)
	v.add_child(_header("HOW DO YOU WANT TO PLAY?"))
	var grid := GridContainer.new()
	grid.columns = PLAY_COLS
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 22)
	for it in PLAY_CARDS:
		grid.add_child(_play_card(it[0], it[1], it[2]))
	v.add_child(grid)
	var cards := grid.get_children()
	for i in cards.size():   # (left and right stay on their row, up and down in their column)
		var b: Control = cards[i]
		var at := i % PLAY_COLS
		b.focus_neighbor_left = b.get_path_to(cards[i - 1 if at > 0 else i])
		b.focus_neighbor_right = b.get_path_to(cards[i + 1 if at < PLAY_COLS - 1 else i])
		b.focus_neighbor_top = b.get_path_to(cards[i - PLAY_COLS if i >= PLAY_COLS else i])
		b.focus_neighbor_bottom = b.get_path_to(cards[i + PLAY_COLS if i + PLAY_COLS < cards.size() else i])
	_first["play"] = _buttons["play_bots"]
	_footer("play", [["Move", "W A S D", "D-pad"], ["Select", "Enter", "A"], ["Back", "Esc", "B"]])


func _play_card(id: String, name: String, pic: String) -> Button:
	var b := _button(id, "", 160)   # (narrow: no plank and no lantern)
	b.custom_minimum_size = CARD_PIC + Vector2(10, 121)
	var wood := Color("2b1a10")
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, UiTheme.box(wood, Color("6b4f3a"), 5, 8, 0))
	var lit := UiTheme.box(Color(wood, 0.0), UiTheme.GOLD, 5, 8, 0)
	lit.draw_center = false
	lit.shadow_color = Color(UiTheme.GOLD, 0.35)
	lit.shadow_size = 14
	b.add_theme_stylebox_override("focus", lit)
	var soon: bool = id in UiText.TO_COME
	var v := UiTheme.vbox(2)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP]:
		v.set_offset(side, 5)
	for side in [SIDE_RIGHT, SIDE_BOTTOM]:
		v.set_offset(side, -5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var p := TextureRect.new()
	p.texture = load("res://assets/ui/modes/%s.webp" % pic)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	p.custom_minimum_size = CARD_PIC
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.modulate = Color(0.36, 0.36, 0.42) if soon else Color.WHITE
	v.add_child(p)
	var room := MarginContainer.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for m in [["left", 16], ["right", 16], ["top", 6]]:
		room.add_theme_constant_override("margin_" + String(m[0]), m[1])
	v.add_child(room)
	var words := UiTheme.vbox(0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.add_child(words)
	var head := UiTheme.hbox(12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.custom_minimum_size.y = 38
	words.add_child(head)
	var title := UiTheme.label(name, "H2")
	title.add_theme_font_size_override("font_size", 28)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	if soon:   # (#540, #564: it can be looked at; its line says the rest)
		title.add_theme_color_override("font_color", Color(UiTheme.WOOD_TEXT, 0.6))
		var tag := UiTheme.tag("SOON", 16)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(tag)
	var line := UiTheme.label(UiText.play_text(id, false), "Dim")
	line.add_theme_font_size_override("font_size", 20)
	line.add_theme_color_override("font_color", UiTheme.WOOD_TEXT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(CARD_PIC.x - 32, 58)
	words.add_child(line)
	_play_lines[id] = line
	return b


## The cards' lines as they are now (#553: UNRANKED's depends on whether it can look for other players).
func _say_play() -> void:
	for id in _play_lines:
		(_play_lines[id] as Label).text = UiText.play_text(id, game != null and game.party.seek.why() == "")


## #543, Sean: "Instead of going to a whole new screen to select play mode, a window should pop out to the right of the play
## button": LEARN's three do so now (#562). The front menu stays up behind it (show_screen) with LEARN lit; B, left or a
## click beside it closes it.
func _build_learn() -> void:
	var s := Control.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_STOP   # (the menu behind can't be hovered or clicked: that would take the focus)
	s.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			Audio.ui("back")
			back())
	_root.add_child(s)
	_screens["learn"] = s
	var col := UiTheme.vbox(14)
	var all: Array[Button] = []
	for it in [["tutorial", "TUTORIAL"], ["compendium", "COMPENDIUM"], ["watch", "WATCH A MATCH"]]:
		var b := _button(it[0], it[1], 320)
		b.custom_minimum_size.y = FRONT_H
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.focus_entered.connect(func() -> void: _learn_text.text = UiText.MENU_TEXT[it[0]])
		col.add_child(b)
		all.append(b)
	_learn_text = _column_text(col, UiText.MENU_TEXT.tutorial)
	_learn_text.custom_minimum_size = Vector2(340, 96)
	for i in all.size():   # (the focus stays in the window: the menu behind has buttons too)
		var b := all[i]
		var up := b.get_path_to(all[maxi(i - 1, 0)])
		var down := b.get_path_to(all[mini(i + 1, all.size() - 1)])
		b.focus_neighbor_top = up
		b.focus_neighbor_bottom = down
		b.focus_previous = up
		b.focus_next = down
		b.focus_neighbor_left = NodePath(".")
		b.focus_neighbor_right = NodePath(".")
	var room := MarginContainer.new()   # (clear of the frame's painted wood)
	for it in [["left", 14], ["right", 14], ["top", 30], ["bottom", 32]]:
		room.add_theme_constant_override("margin_" + String(it[0]), it[1])
	room.add_child(col)
	_learn_box = _panel(room)
	s.add_child(_learn_box)
	_first["learn"] = _buttons["tutorial"]
	_footer("learn", [["Move", "W S", "D-pad"], ["Select", "Enter", "A"], ["Close", "Esc", "B"]])
	(_footers["learn"] as Control).anchor_left = COLUMN_RIGHT


## The window beside LEARN, its middle level with the middle of the menu's buttons (Sean: "Make the pop out screen centered in the
## middle of the menu stack instead of being low"); LEARN stays lit while it's open.
func _lay_learn(open: bool) -> void:
	var learn := _buttons["learn"] as Button
	(_footers["front"] as Control).visible = not open
	if not open:
		learn.remove_theme_stylebox_override("normal")
		learn.icon = UiTheme.lantern() if learn.has_focus() else null
		return
	learn.add_theme_stylebox_override("normal", _root.theme.get_stylebox("focus", "Button"))
	learn.icon = null   # (the lantern hangs on the one in focus)
	var stack := (_buttons["play"] as Control).get_global_rect().merge((_buttons["quit"] as Control).get_global_rect())
	_learn_box.reset_size()
	_learn_box.position = Vector2(_front_frame.get_global_rect().end.x + 4.0, clampf(stack.get_center().y - _learn_box.size.y / 2.0, 8.0, _root.size.y - _learn_box.size.y - 70.0)).round()


## Left and right along buttons in a row, the ends staying put (#539): on their own they can go past the next one, to
## something on another row.
static func side_by_side(row: Array) -> void:
	for i in row.size():
		var b: Control = row[i]
		b.focus_neighbor_left = b.get_path_to(row[maxi(i - 1, 0)])
		b.focus_neighbor_right = b.get_path_to(row[mini(i + 1, row.size() - 1)])


# --- the compendium ---

func _build_compendium() -> void:
	_compendium = Compendium.new()
	_compendium.game = game
	_compendium.menus = self
	_root.add_child(_compendium)
	_screens["compendium"] = _compendium


## The compendium's prompts, for the section that is open.
func compendium_footer(section: String) -> void:
	if section == "classes":
		_footer("compendium", [["Class", "A D", "D-pad"], ["How to play", "E", "RB"], ["Faction", "F", "Y"],
				["Turn", "Drag", "R stick"], ["Back", "Esc", "B"]])
	else:
		_footer("compendium", [["Topic", "W S", "D-pad"], ["Classes", "Q", "LB"], ["Back", "Esc", "B"]])


## Every drawn frame while it is open (Game).
func compendium_frame(dt: float) -> void:
	if screen == "compendium":
		_compendium.tick(dt)


## Presses the focus has no part in (Game): the other section, the other faction.
func compendium_press(what: String) -> void:
	_compendium.device_press(what)


# --- practice: pick a class ---

const PRACTICE_ROW_H := 44


func _build_practice() -> void:
	var v := _screen("practice")
	var inner := UiTheme.vbox(10)
	inner.add_child(_header("PRACTICE"))
	# #565, Sean: "I want the options at the top to be stacked vertically since that is how you select them, they could also be
	# moved to the left side and the help text that is normally at the bottom to move to the right of it."
	var top := UiTheme.hbox(24)
	inner.add_child(_centered(top))
	var opts := UiTheme.vbox(6)
	opts.custom_minimum_size.y = 5 * PRACTICE_ROW_H + 4 * 6   # (the Spot row's room is kept while it's hidden: nothing below moves)
	top.add_child(opts)
	_drill_row = _practice_row("Drill", "drill", _drill_step, _drill_line)
	# #378: where the Shooting drill shoots from (ShotDrill.SPOT_NAMES); this run only, not saved.
	_spot_row = _practice_row("Spot", "spot", _spot_step, _spot_line)
	# #44: the side this person shoots from (as on the join screen; X / H switch it from anywhere here).
	_hand_row = _practice_row("Shoots", "hand", func(_dir: int) -> void: switch_practice_hand(), _hand_line)
	# #514, Sean: "I can't select the Greenskin version of a character in the practice mode": the side's faction, as the join
	# screen's picker has it (it is the same pick).
	_side_row = _practice_row("Side", "side", func(dir: int) -> void: step_practice_side(dir), _side_line)
	# #361: the skin of the class card in focus, in the practice side's faction (L / Y step it from anywhere here).
	_skin_row = _practice_row("Look", "skin", func(dir: int) -> void: step_practice_skin("", dir), _skin_line)
	for r in [_drill_row, _spot_row, _hand_row, _side_row, _skin_row]:
		opts.add_child(r)
	var help := PanelContainer.new()
	help.add_theme_stylebox_override("panel", UiTheme.box(Color(0, 0, 0, 0.28), Color(UiTheme.GOLD, 0.3), 2, 8, 18))
	top.add_child(help)
	var said := UiTheme.vbox(6)
	help.add_child(said)
	# #454, the owner: "why does the UI get bigger when i select certain classes": a room of one size, always; long lines wrap.
	_practice_text = _title("", "Dim")
	_practice_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_practice_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_practice_text.add_theme_font_size_override("font_size", 25)
	_practice_text.add_theme_color_override("font_color", UiTheme.WOOD_TEXT)
	_practice_text.custom_minimum_size = Vector2(580, 150)
	_practice_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	said.add_child(_practice_text)
	_practice_dev = _title("", "Small")
	said.add_child(_practice_dev)
	# The class cards in rows of CARD_COLS (#151, Sean: "The options for classes are running off the edge of the visible
	# screen": seven cards in one row were 2140 px on the 1600 px canvas).
	var row := GridContainer.new()
	row.columns = CARD_COLS
	row.add_theme_constant_override("h_separation", 18)
	row.add_theme_constant_override("v_separation", 14)
	for role in UiText.ROLE_ORDER:
		row.add_child(_class_card(role))
	var gap := Control.new()
	gap.custom_minimum_size.y = 2
	inner.add_child(gap)
	inner.add_child(_centered(row))
	# Left / right walk the cards (on to the next row at a row's end) and stop at the ends; up / down move a row; left
	# alone, Godot picked the wide rows above (#45, the owner: "I cannot press left or right on the D pad to select
	# which class I want to pick").
	var cards := row.get_children()
	for i in cards.size():
		var card: Control = cards[i]
		card.focus_neighbor_top = card.get_path_to(_skin_row if i < CARD_COLS else cards[i - CARD_COLS])
		if i + CARD_COLS < cards.size():
			card.focus_neighbor_bottom = card.get_path_to(cards[i + CARD_COLS])
		card.focus_neighbor_left = card.get_path_to(cards[maxi(i - 1, 0)])
		card.focus_neighbor_right = card.get_path_to(cards[mini(i + 1, cards.size() - 1)])
	inner.add_child(_centered(_button("back", "BACK", 260)))
	v.add_child(_panel(inner))
	_first["practice"] = _buttons["practice_ranger"]
	_show_spot_row()
	_hand_row.focus_neighbor_bottom = _hand_row.get_path_to(_side_row)      # (left and right step a row: down goes through them all)
	_side_row.focus_neighbor_top = _side_row.get_path_to(_hand_row)
	_side_row.focus_neighbor_bottom = _side_row.get_path_to(_skin_row)
	_skin_row.focus_neighbor_top = _skin_row.get_path_to(_side_row)
	_skin_row.focus_neighbor_bottom = _skin_row.get_path_to(_buttons["practice_ranger"])
	_footer("practice", [["Move", "A D", "D-pad"], ["Skate out", "Enter", "A"], ["Left / right hand", "H", "X"],
			["Look", "L", "Y"], ["Back", "Esc", "B"]])


## One of the options down practice's left: what it says shows beside them while it is in focus.
func _practice_row(title: String, id: String, step: Callable, line: Callable) -> UiOption:
	var row := UiOption.new(title, id, 560)
	row.custom_minimum_size.y = PRACTICE_ROW_H
	row.set_meta("id", "set_" + id)
	row.stepped.connect(step)
	row.focus_entered.connect(func() -> void: _say_practice(line.call()))
	return row


# --- the tutorial (#398) ---

func _build_tutorial() -> void:
	var v := _screen("tutorial")
	var inner := UiTheme.vbox(12)
	inner.add_child(_header("TUTORIAL"))
	inner.add_child(_title("Six short lessons, about a minute each. Do them all, or pick one.", "Dim"))
	var all := _button("tut_all", "ALL IN ORDER", 460)
	all.focus_entered.connect(func() -> void: _say_tutorial("Skating, shooting, passing, checking, defense, faceoffs."))
	inner.add_child(_centered(all))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	for i in Tutorial.NAMES.size():
		var b := _button("tut_%d" % i, "%d   %s" % [i + 1, String(Tutorial.NAMES[i]).to_upper()], 300)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_entered.connect(func() -> void: _say_tutorial(String(Tutorial.ABOUT[i])))
		grid.add_child(b)
	inner.add_child(_centered(grid))
	_tut_text = _title("", "Dim")
	_tut_text.custom_minimum_size = Vector2(700, 30)
	inner.add_child(_tut_text)
	inner.add_child(_centered(_button("tut_back", "BACK", 260, true, "back")))
	v.add_child(_panel(inner))
	# Up and down: ALL IN ORDER, the two columns of lessons, BACK; left and right across the columns.
	var cards := grid.get_children()
	for i in cards.size():
		var b: Control = cards[i]
		b.focus_neighbor_top = b.get_path_to(all if i < 2 else cards[i - 2])
		if i + 2 < cards.size():
			b.focus_neighbor_bottom = b.get_path_to(cards[i + 2])
		b.focus_neighbor_left = b.get_path_to(cards[i - 1] if i % 2 == 1 else b)
		b.focus_neighbor_right = b.get_path_to(cards[i + 1] if i % 2 == 0 and i + 1 < cards.size() else b)
	all.focus_neighbor_bottom = all.get_path_to(cards[0])
	_first["tutorial"] = all
	_footer("tutorial", [["Move", "W S", "D-pad"], ["Start", "Enter", "A"], ["Back", "Esc", "B"]])


## #465: the practice screen's line, with the buttons of the device in use (again when another device is used).
func _say_practice(line: String) -> void:
	_practice_line = line
	_practice_text.text = UiText.by_device(line, last_dev)


func _say_tutorial(line: String) -> void:
	_tut_line = line
	_tut_text.text = UiText.by_device(line, last_dev)


func _drill_line() -> String:
	return Settings.DRILL_TEXT[clampi(int(Settings.val("drill")) - 1, 0, Settings.DRILL_TEXT.size() - 1)]


## The side the practice player shoots from: their pick, else the usual side of the class card last in focus.
func _practice_hand() -> float:
	var h := Settings.hand(last_dev)
	return h if h != 0.0 else Match.class_hand(_practice_role)


func _show_practice_hand() -> void:
	if _hand_row != null:
		_hand_row.show_value("Right" if _practice_hand() > 0.0 else "Left", -1.0)


func _hand_line() -> String:
	if Settings.hand(last_dev) == 0.0:
		return "Not picked yet: every class shoots right. {X|H} switches."
	return "You shoot %s with every class, kept for next time. {X|H} switches." % \
			("right" if Settings.hand(last_dev) > 0.0 else "left")


## The Shoots row, or X / H anywhere on the practice screen (#44; Game passes the device that pressed it): that person
## switches to the other side from the one the row shows, kept for next time (Settings).
func switch_practice_hand(dev: String = "") -> void:
	if dev != "":
		last_dev = dev
		_practice_dev.text = _dev_line()
	Audio.ui("move")
	Settings.set_hand(last_dev, -_practice_hand())
	_show_practice_hand()
	_say_practice(_hand_line())


## #361: the look practice's class card in focus has on the practice side (team 0's faction).
func _practice_look() -> String:
	var f := String(game.factions[0]) if game != null else "realm"
	return "%s_%s" % [f, _practice_role]


## The skin the practice player wears for that look: their pick, else its default.
func _practice_skin() -> String:
	var look := _practice_look()
	return Skins.pick(look, String(Settings.skins_of(last_dev).get(look, "")))


func _show_practice_skin() -> void:
	if _side_row != null:
		_side_row.show_value(UiText.faction_name(_practice_look().get_slice("_", 0)).capitalize(), -1.0)
	if _skin_row != null:
		var name := Skins.name_of(_practice_skin())
		_skin_row.show_value(name if name != "" else UiText.look_name(_practice_look().get_slice("_", 0), _practice_role), -1.0)


func _side_line() -> String:
	return "You skate for the %s: every class has its own look there." % UiText.faction_name(_practice_look().get_slice("_", 0)).capitalize()


## The Side row (#514): the practice side's faction steps on, and the Look row goes with it.
func step_practice_side(dir: int = 1) -> void:
	Audio.ui("move")
	game.step_faction(0, dir)
	_show_practice_skin()
	_say_practice(_side_line())


func _skin_line() -> String:
	if not Skins.has_choice(_practice_look()):
		return "The %s has one look on this side for now." % UiText.class_name_of(_practice_role)
	return "%d looks for this class, kept for next time. {Y|L} steps them." % Skins.of(_practice_look()).size()


## The Look row, or L / Y anywhere on the practice screen (#361; Game passes the device that pressed it): the class card
## in focus goes to its next skin for that person, kept for next time (Settings). One look: nothing happens.
func step_practice_skin(dev: String = "", dir: int = 1) -> void:
	if dev != "":
		last_dev = dev
		_practice_dev.text = _dev_line()
	var look := _practice_look()
	if Skins.has_choice(look):
		Audio.ui("move")
		Settings.set_skin(last_dev, look, Skins.step(look, _practice_skin(), dir))
	_show_practice_skin()
	_say_practice(_skin_line())


func _drill_step(dir: int) -> void:
	Audio.ui("move")
	Settings.change("drill", Settings.stepped("drill", dir))
	_drill_row.show_value(Settings.text_of("drill"), -1.0)
	_say_practice(_drill_line())
	_show_spot_row()


## #378: the Spot row only on the Shooting drill, between Drill and Shoots for up / down.
func _show_spot_row() -> void:
	if _spot_row == null:
		return
	var on := int(Settings.val("drill")) == 2
	_spot_row.visible = on
	_spot_row.show_value(String(ShotDrill.SPOT_NAMES[ShotDrill.pick]), -1.0)
	var below: Control = _spot_row if on else _hand_row
	_drill_row.focus_neighbor_bottom = _drill_row.get_path_to(below)
	_hand_row.focus_neighbor_top = _hand_row.get_path_to(_spot_row if on else _drill_row)
	_spot_row.focus_neighbor_top = _spot_row.get_path_to(_drill_row)
	_spot_row.focus_neighbor_bottom = _spot_row.get_path_to(_hand_row)


func _spot_line() -> String:
	if ShotDrill.pick == ShotDrill.CYCLE:
		return "Each spot in turn: the next one after every shot. Left / right picks another."
	return "You shoot from here, back on it after every shot. Left / right picks another spot."


func _spot_step(dir: int) -> void:
	Audio.ui("move")
	ShotDrill.pick = posmod(ShotDrill.pick + dir, ShotDrill.SPOT_NAMES.size())
	_spot_row.show_value(String(ShotDrill.SPOT_NAMES[ShotDrill.pick]), -1.0)
	_say_practice(_spot_line())


## A class as a big button: its name, its weight, what it's good at.
func _class_card(role: String) -> Button:
	var b := _button("practice_" + role, "", 290)
	b.custom_minimum_size.y = 96   # 128 in one row; two rows since #151, three since the December classes (#454)
	var info := UiText.class_info(role)
	var v := UiTheme.vbox(4)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	var name_l := _title(UiText.class_name_of(role), "H2")
	name_l.add_theme_font_size_override("font_size", 34)
	v.add_child(name_l)
	var w := _title(String(info.weight), "Small")
	w.add_theme_color_override("font_color", UiTheme.GOLD)
	if UiText.beginner(role):
		# #392: the beginner-friendly tag beside the weight.
		var wr := UiTheme.hbox(8)
		wr.alignment = BoxContainer.ALIGNMENT_CENTER
		wr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		wr.add_child(w)
		wr.add_child(UiTheme.tag("BEGINNER", 14))
		v.add_child(wr)
	else:
		v.add_child(w)
	b.focus_entered.connect(func() -> void:
		_say_practice(String(info.line))
		_practice_role = role
		_show_practice_hand()
		_show_practice_skin())
	return b


# --- the join screen ---
# #251, the owner: "let's revamp the "join the match" screen to look more like this mockup", "have them in-game at center
# ice though and load the actual models". The picture behind is Game's JoinStage: the two sides at centre ice in the
# arena picked. Over it: a plank with the devices and who has each, the arena's hanging under it, a faction picker over
# each side, an icy plank at each skater's feet (its class and who plays it), a tag over each person's head with the
# step they're on, and along the bottom a panel for each person on this PC (class, SPD / SHOT / HIT, the buttons for
# what they're choosing), START and BACK.

const SPOT_W := 186.0              # a plank at a skater's feet
const BOTTOM := 158.0              # the bottom row's top, up from the canvas's bottom edge
const STEP_WORD := {"side": "SIDE", "spot": "SPOT", "class": "CLASS"}


func _build_lobby() -> void:
	var s := ColorRect.new()
	s.color = Color(0, 0, 0, 0)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(s)
	_screens["lobby"] = s
	# The skaters: a click on one takes its spot (the keyboard's person); its plank does too. Far ones first.
	for i in 8:
		_slots.append({})
	for place: int in [3, 2, 1, 0]:
		for team in 2:
			_slots[team * 4 + place] = _build_spot(s, team, place)
	for d in _slots:
		s.move_child(d.tag, -1)   # (the tags over every plank)
	var top := UiTheme.vbox(0)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 8
	s.add_child(top)
	var plank := PanelContainer.new()
	plank.name = "Devices"
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plank.add_theme_stylebox_override("panel", _wood("plank", [80, 30, 80, 24], [72, 16, 72, 12]))      # (clear of the iron corners)
	plank.custom_minimum_size = Vector2(420, 64)
	_lobby_devices = UiTheme.hbox(24)
	_lobby_devices.alignment = BoxContainer.ALIGNMENT_CENTER
	plank.add_child(_lobby_devices)
	top.add_child(_centered(plank))
	var chains := UiTheme.hbox(190)
	chains.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 2:
		chains.add_child(UiGlyph.make("chain", Vector2(6, 4), UiTheme.IRON))
	top.add_child(chains)
	# The arena and, under it, the bots' level (#271), one row each (#568, Sean: "I want a similar change to the stacked options ...
	# since that is how you select the arena and bot difficulty anyway"); a person's cursor walks them (Game._lobby_input).
	var rows := UiTheme.vbox(2)
	for it in [["lobby_arena", "Arena", "step_arena"], ["lobby_bots", "Bot difficulty", "step_difficulty"]]:
		var o := UiOption.new(it[1], it[0], 560, 160)
		o.custom_minimum_size.y = 36   # (low: with four people and an address over Steam, their signs begin right under it)
		o.mouse_entered.disconnect(o.grab_focus)
		o.focus_mode = Control.FOCUS_NONE
		o.set_meta("id", it[0])
		o.stepped.connect(func(dir: int) -> void:
			Audio.ui("move")
			game.call(it[2], dir))
		o.mouse_entered.connect(func() -> void: _say_lobby(it[0]))
		o.mouse_exited.connect(func() -> void: _say_lobby(""))
		_buttons[it[0]] = o
		rows.add_child(o)
		_lobby_marks[it[0]] = _mark_row(o)
	top.add_child(_centered(rows))
	# Online play: where to reach the host (hosting) or who this PC joined, and a line under it.
	_lobby_net = PanelContainer.new()
	_lobby_net.theme_type_variation = "HudPanel"
	var slim := _root.theme.get_stylebox("panel", "HudPanel").duplicate() as StyleBox
	slim.content_margin_top = 4
	slim.content_margin_bottom = 4
	_lobby_net.add_theme_stylebox_override("panel", slim)
	_lobby_net.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_net.visible = false
	var net_v := UiTheme.vbox(0)
	_lobby_online = _title("", "Head")
	_lobby_online.add_theme_font_size_override("font_size", UiTheme.F_BODY)
	net_v.add_child(_lobby_online)
	_lobby_online_sub = _title("", "Small")
	_lobby_online_sub.add_theme_color_override("font_color", UiTheme.TEXT)
	net_v.add_child(_lobby_online_sub)
	_lobby_net.add_child(net_v)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	_lobby_net_box = UiTheme.vbox(0)
	_lobby_net_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_net_box.add_child(_centered(_lobby_net))
	top.add_child(_lobby_net_box)
	_lobby_help = PanelContainer.new()
	_lobby_help.theme_type_variation = "HudPanel"
	_lobby_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_help.visible = false
	_lobby_help.add_child(_title("", "Small"))
	(_lobby_help.get_child(0) as Label).add_theme_color_override("font_color", UiTheme.WOOD_TEXT)
	top.add_child(_centered(_lobby_help))
	# #114: each side's faction is a picker, "<  REALM  >": the arrows step it with the mouse (Game.step_faction); a
	# person's cursor goes up from their skater onto it and steps it with left / right.
	for team in 2:
		var box := PanelContainer.new()
		box.name = "Faction%d" % team
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.anchor_left = 0.19 if team == 0 else 0.81
		box.anchor_right = box.anchor_left
		box.offset_left = -205
		box.offset_right = 205
		box.offset_top = 82
		box.offset_bottom = 146
		s.add_child(box)
		var pick := UiTheme.hbox(8)
		pick.alignment = BoxContainer.ALIGNMENT_CENTER
		var head := _title("", "H2")
		head.add_theme_color_override("font_color", UiTheme.team(team).lightened(0.15))
		head.add_theme_constant_override("outline_size", 6)
		head.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.02, 0.9))
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_faction_heads.append(head)
		pick.add_child(_chip("faction%d_prev" % team, "<", Vector2(46, 36)))
		pick.add_child(head)
		pick.add_child(_chip("faction%d_next" % team, ">", Vector2(46, 36)))
		box.add_child(pick)
		_faction_boxes.append(box)
		_mark_plank(box, [])
		var fm := UiTheme.hbox(8)
		fm.alignment = BoxContainer.ALIGNMENT_CENTER
		fm.anchor_left = box.anchor_left
		fm.anchor_right = box.anchor_left
		fm.offset_left = -100
		fm.offset_right = 100
		fm.offset_top = 146
		fm.offset_bottom = 176
		s.add_child(fm)
		_lobby_marks["faction%d" % team] = fm
	# The bottom: a panel for each person here, then the buttons.
	var bottom := UiTheme.hbox(12)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 14
	bottom.offset_right = -14
	bottom.offset_top = -BOTTOM
	bottom.offset_bottom = -44
	s.add_child(bottom)
	_lobby_hint = UiTheme.over("", UiTheme.F_H2, UiTheme.GOLD, true)   # #531: over the panels
	_lobby_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_lobby_hint.offset_top = -BOTTOM - 44
	_lobby_hint.offset_bottom = -BOTTOM - 6
	_lobby_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_hint.visible = false
	s.add_child(_lobby_hint)
	_lobby_cells = GridContainer.new()
	_lobby_cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for gap_name in ["h_separation", "v_separation"]:
		_lobby_cells.add_theme_constant_override(gap_name, 8)
	bottom.add_child(_lobby_cells)
	for it in [["lobby_start", "START", 210, 92], ["lobby_back", "BACK", 172, 84], ["lobby_invite", "INVITE", 160, 76], ["lobby_people", "PLAYERS", 160, 76]]:
		var b := _button(it[0], it[1], maxi(it[2], 172), false)   # (under 170 it would be a flat chip)
		b.custom_minimum_size = Vector2(it[2], it[3])
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if it[0] != "lobby_start":
			b.add_theme_font_size_override("font_size", UiTheme.F_BODY)
		if it[0] in ["lobby_invite", "lobby_people"]:
			# (#532: over the row's end, where the ice is free: the row is full with four people's panels; #551: PLAYERS over its start)
			var left: bool = it[0] == "lobby_people"
			b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if left else Control.PRESET_BOTTOM_RIGHT)
			b.offset_left = 14 if left else -14 - it[2]
			b.offset_right = b.offset_left + it[2]
			b.offset_top = -BOTTOM - it[3] - 4
			b.offset_bottom = -BOTTOM - 4
			b.visible = it[0] == "lobby_invite"
			s.add_child(b)
		else:
			bottom.add_child(b)
		_lobby_marks[it[0]] = _mark_row(b)
	for id in ["lobby_invite", "lobby_people"]:
		_lobby_marks[id].offset_top = -14   # (names are wide: clear of the word)
		_lobby_marks[id].offset_bottom = 12
	var strip := ColorRect.new()   # (the keys' dark strip along the ice's edge)
	strip.color = Color(UiTheme.SHADE, 0.72)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top = -38
	s.add_child(strip)
	_footer("lobby", [["Change bots", "Q|E", "LB|RB"], ["Faction, bots, arena", "W", "D-pad up"], ["Shooting hand", "H", "X"], ["Look", "L", "Y"],
			["Start now", "Enter", "Start"], ["Back", "Esc", "B"]])
	var foot: Control = _footers["lobby"]
	foot.offset_top = -36
	foot.offset_bottom = -2


## A spot (#251): {hit: the click area over the skater, panel: the plank at its feet, name, who, prev / next: its class
## arrows, tag: the sign over its head, step, bot}.
func _build_spot(s: Control, team: int, place: int) -> Dictionary:
	var i := team * 4 + place
	var hit := Control.new()
	hit.name = "Hit%d" % i
	hit.gui_input.connect(_spot_click.bind(team, place))
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	s.add_child(hit)
	var p := PanelContainer.new()
	p.name = "Spot%d" % i
	p.custom_minimum_size = Vector2(SPOT_W if place < 3 else 160.0, 70)
	p.gui_input.connect(_spot_click.bind(team, place))
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	s.add_child(p)
	var v := UiTheme.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var nm := _carved(UiTheme.F_BODY)
	v.add_child(nm)
	var row := UiTheme.hbox(4)
	var prev := _chip("lobbybot%d_prev" % i, "<", Vector2(38, 28))
	var next := _chip("lobbybot%d_next" % i, ">", Vector2(38, 28))
	var who := _carved(UiTheme.F_SMALL + 1)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(prev)
	row.add_child(who)
	row.add_child(next)
	v.add_child(row)
	var tag := PanelContainer.new()
	tag.name = "Tag%d" % i
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.visible = false
	s.add_child(tag)
	var step := UiTheme.label("", "Head", UiTheme.TEXT)
	step.add_theme_font_size_override("font_size", UiTheme.F_BODY)
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_child(step)
	return {"hit": hit, "panel": p, "name": nm, "who": who, "prev": prev, "next": next, "tag": tag, "step": step, "bot": -1,
			"mine": false}


## Words on a plank at a skater's feet.
func _carved(px: int) -> Label:
	var l := UiTheme.label("", "Head", UiTheme.WOOD_TEXT)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.9))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _chip(id: String, text: String, p_size: Vector2) -> Button:
	var b := _button(id, text, int(p_size.x), false)
	b.custom_minimum_size = p_size
	b.add_theme_font_size_override("font_size", UiTheme.F_SMALL)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var box := _root.theme.get_stylebox(st, "Chip").duplicate() as StyleBoxFlat
		box.set_content_margin_all(1)
		b.add_theme_stylebox_override(st, box)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## A painted piece, or the flat oak box if its picture is missing.
func _wood(piece: String, margins: Array, content: Array, mod: Color = Color.WHITE) -> StyleBox:
	var w := UiTheme.wood(piece, margins, content, mod)
	if w != null:
		return w
	var f := UiTheme.box(Color(UiTheme.OAK * mod, 0.95), UiTheme.IRON * mod, 2, 5)
	f.content_margin_left = content[0]
	f.content_margin_right = content[2]
	return f


## The tags of the people whose cursor is on a button, along its top; on an option's row after its name.
func _mark_row(b: Button) -> HBoxContainer:
	var row := UiTheme.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = 3
	row.offset_bottom = 28
	if b is UiOption:   # (after its name)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.offset_left = 200
		row.offset_top = 4
		row.offset_bottom = 32
	b.add_child(row)
	return row


func _spot_click(e: InputEvent, team: int, place: int) -> void:
	if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		press("spot%d%d" % [team, place])


## Every drawn frame of the join screen: the planks at the skaters' feet and the tags over their heads, wherever the
## stage's camera has them.
func lay_stage(stage: JoinStage) -> void:
	if stage is PartyStage:
		party_view.lay(stage)
		return
	for i in _slots.size():
		var s: Dictionary = _slots[i]
		var feet := stage.feet(i / 4, i % 4)
		var head := stage.head(i / 4, i % 4)
		var p: PanelContainer = s.panel
		p.position = Vector2(clampf(feet.x - p.size.x * 0.5, 4.0, _root.size.x - p.size.x - 4.0), feet.y + 10.0).round()
		var hit: Control = s.hit
		hit.position = Vector2(feet.x - 70.0, head.y)
		hit.size = Vector2(140.0, feet.y + 10.0 - head.y)
		var tag: PanelContainer = s.tag
		if tag.visible:
			tag.reset_size()
			tag.position = Vector2(clampf(feet.x - tag.size.x * 0.5, 4.0, _root.size.x - tag.size.x - 4.0),
					head.y - tag.size.y - 4.0).round()
			# (#532: a name makes it wide: the outermost spot's sign goes over its neighbour's)
			if i % 4 == 1 and (_slots[i - 1].tag as PanelContainer).visible \
					and (_slots[i - 1].tag as PanelContainer).get_rect().grow(4.0).intersects(tag.get_rect()):
				(_slots[i - 1].tag as PanelContainer).position.y = tag.position.y - tag.size.y - 6.0


## The whole screen from Game's line-ups (Game._refresh_lobby; only when something changed). d: rows: the eight spots,
## team * 4 + place (place 3 the goal), {role, tag ("" for a bot), device, dev (this PC's device, "" for another PC's),
## step, hand (+1 right, -1 left), bot (its place when a bot's class can be picked, else -1), cursors ([{tag, team}]: the
## people whose cursor is on it)}; mine: the people on this PC, {tag, team, place, role, dev, step, btn, hand, key};
## marks: [{tag, team}] on each button, faction and the arena; devices: [{dev, tag, team}] plugged in here; away:
## [{tag, team}] on other PCs; factions.
func update_lobby(d: Dictionary) -> void:
	for t in 2:
		_faction_heads[t].text = UiText.faction_name(String(d.factions[t]))
		_mark_plank(_faction_boxes[t], d.marks["faction%d" % t])
		_set_tags(_lobby_marks["faction%d" % t], d.marks["faction%d" % t])
	for i in mini(d.rows.size(), _slots.size()):
		_show_spot(i, d.rows[i])
	for id in LOBBY_BUTTONS + ["lobby_arena", "lobby_bots"]:
		_mark_button(id, d.marks[id])
	_lobby_on = "lobby_arena" if not d.marks["lobby_arena"].is_empty() else ("lobby_bots" if not d.marks["lobby_bots"].is_empty() else "")
	_say_lobby(_lobby_over)
	for old in _lobby_devices.get_children():
		_lobby_devices.remove_child(old)
		old.queue_free()
	for dv in d.devices:
		var pad := String(dv.dev).begins_with("pad")
		var h := UiTheme.hbox(8)
		h.add_child(UiGlyph.make("pad" if pad else "kb", Vector2(48, 24)))
		var nm := "PAD %d" % (int(String(dv.dev).substr(3)) + 1) if pad else "KB+M"
		if dv.tag != "":
			h.add_child(UiTheme.label("%s:" % nm, "", UiTheme.WOOD_TEXT))
			h.add_child(UiTheme.label(_brief(String(dv.get("called", dv.tag)), 10), "Head", UiTheme.team(int(dv.team))))
			(h.get_child(2) as Label).add_theme_font_size_override("font_size", UiTheme.F_BODY)
		else:
			h.add_child(UiTheme.label(nm, "", Color(UiTheme.WOOD_TEXT, 0.75)))
			h.add_child(UiTheme.keycap("A" if pad else "Space", pad))
		_lobby_devices.add_child(h)
	if not d.away.is_empty():
		var h := UiTheme.hbox(8)
		h.add_child(UiTheme.label("ONLINE:", "", UiTheme.WOOD_TEXT))
		_set_tags(h, d.away, 1)
		_lobby_devices.add_child(h)
	_show_cells(d.mine)


## The join screen's line over the bottom row ("": none).
func join_hint(text: String) -> void:
	for l: Label in [_lobby_hint, party_view.hint]:
		l.text = text
		l.visible = text != ""


func _show_spot(i: int, r: Dictionary) -> void:
	var s: Dictionary = _slots[i]
	var team := i / 4
	var on: bool = r.tag != ""
	var cursors: Array = r.cursors
	s["bot"] = int(r.bot)
	s["mine"] = on and r.dev == "kb1" and r.role != "goalie"   # the keyboard's person: their arrows work with the mouse
	(s.name as Label).text = UiText.class_name_of(String(r.role))
	var who := s.who as Label
	who.text = _brief(String(r.get("called", r.tag)), 9 if s.mine else 12) if on else "BOT"
	s["person"] = r.tag
	who.add_theme_color_override("font_color", (Color.WHITE if not cursors.is_empty() else UiTheme.team(team).lightened(0.2))
			if on else Color(UiTheme.WOOD_TEXT, 0.7))
	for b: String in ["prev", "next"]:
		(s[b] as Button).visible = int(s.bot) >= 0 or bool(s.mine)
	_mark_plank(s.panel, cursors if not cursors.is_empty() else ([{"team": team}] if on else []), not cursors.is_empty())
	# The sign over the head: the person's step, or whose cursor is on a bot.
	var tag := s.tag as PanelContainer
	tag.visible = on or not cursors.is_empty()
	var step := s.step as Label
	var col: Color = UiTheme.team_3d(team if on else (int(cursors[0].team) if not cursors.is_empty() else 0))
	var here := not cursors.is_empty()
	if on:
		var nm := _brief(String(r.get("called", r.tag)), 7)
		step.text = "%s READY" % nm if r.step == "ready" else "<  %s: %s  >" % [nm, STEP_WORD.get(r.step, "")]
	else:
		var tags := PackedStringArray()
		for c in cursors:
			tags.append(_brief(String(c.get("called", c.tag)), 7))
		step.text = "<  %s: BOT  >" % " ".join(tags) if here else ""
	var box := UiTheme.box(Color(col.darkened(0.62), 0.92), col.lightened(0.2) if here else Color(col, 0.55), 3 if here else 2, 8, 4)
	box.content_margin_left = 12
	box.content_margin_right = 12
	tag.add_theme_stylebox_override("panel", box)
	step.add_theme_color_override("font_color", UiTheme.GOLD if on and r.step == "ready" else UiTheme.TEXT)


## The bottom row: a panel for each person on this PC, or how to join.
func _show_cells(mine: Array) -> void:
	for old in _lobby_cells.get_children():
		_lobby_cells.remove_child(old)
		old.queue_free()
	_cells = []
	var n := mine.size()
	_lobby_cells.columns = maxi(n, 1) if n <= 4 else 3
	if n == 0:
		var p := _cell_plank()
		var v := UiTheme.vbox(6)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var h := UiTheme.hbox(10)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		for c: Control in [_words("Press", UiTheme.F_H2), UiTheme.keycap("Space"), _words("or", UiTheme.F_H2), UiTheme.keycap("A", true),
				_words("to join", UiTheme.F_H2)]:
			h.add_child(c)
		v.add_child(h)
		var bots := _title("Bots play every spot nobody takes. Join, then pick their classes: Q / E on the keyboard, LB / RB on a gamepad.", "Small")
		bots.add_theme_color_override("font_color", UiTheme.WOOD_TEXT)
		v.add_child(bots)
		p.add_child(v)
		_lobby_cells.add_child(p)
		return
	for q in mine:
		_lobby_cells.add_child(_cell(q, n))
	# (four people with names of their own fill the row: the buttons after them get out of the way, or the last is off the screen)
	(_buttons["lobby_start"] as Button).custom_minimum_size.x = 210 if n < 4 else 172
	(_buttons["lobby_back"] as Button).custom_minimum_size.x = 172 if n < 4 else 136
	(_lobby_cells.get_parent() as BoxContainer).add_theme_constant_override("separation", 12 if n < 4 else 8)


## A name in at most `most` letters where there's little room, keeping the number of a PC's second person: "IceWar… 2".
static func _brief(nm: String, most: int) -> String:
	if nm.length() <= most:
		return nm
	var tail := nm.right(2) if nm.length() > 2 and nm[-2] == " " and nm[-1].is_valid_int() else ""
	return nm.left(most - 1 - tail.length()).trim_suffix("…").strip_edges() + "…" + tail


func _cell_plank() -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _wood("sign", [48, 18, 48, 14], [14, 10, 12, 6]))
	return p


func _words(text: String, px: int, color: Color = UiTheme.WOOD_TEXT) -> Label:
	var l := UiTheme.label(text, "Head", color)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_constant_override("outline_size", 6)   # (the plank's icicles hang behind the first letters)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.95))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## Small words at a panel's end, over its icicles and iron corner: outlined as its first ones are (#570).
func _aside(text: String) -> Label:
	var l := UiTheme.label(text, "Small", UiTheme.WOOD_TEXT)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.95))
	return l


## One person's panel: who and which class, its bars (UiText.bars, the sim's numbers), and the buttons for what they're
## choosing now. Roomier with one or two people; past four, no bars.
func _cell(q: Dictionary, n: int) -> PanelContainer:
	var role := String(q.role)
	var pad := String(q.dev).begins_with("pad")
	var p := _cell_plank()
	var v := UiTheme.vbox(2 if n <= 4 else 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UiTheme.hbox(8)
	var named := String(q.get("called", q.tag)) != String(q.tag)   # (#532: a name takes room: less beside it)
	if named and n > 3:
		head.add_theme_constant_override("separation", 3)
	head.add_child(_words(_brief(String(q.get("called", q.tag)), 12 if n == 1 else (10 if n <= 3 else 6)),
			(UiTheme.F_H2 if n == 1 else (UiTheme.F_BODY if n <= 3 else UiTheme.F_SMALL)) if named else (UiTheme.F_H2 if n <= 2 else UiTheme.F_BODY), UiTheme.team(int(q.team)).lightened(0.1)))
	head.add_child(_words(UiText.class_name_of(role), UiTheme.F_H2 if n <= 2 else UiTheme.F_BODY))
	# #392: the beginner-friendly classes' tag, after the name (crowded, past two people: one word).
	var easy := UiText.beginner(role)
	if easy:
		head.add_child(UiTheme.tag(UiText.BEGINNER_TAG if n <= 2 else "BEGINNER", UiTheme.F_SMALL if n <= 2 else 14))
	if n <= (1 if named else 2):
		var look := Skins.name_of(String(q.get("skin", "")))   # #361: the skin worn, else the faction's look
		if look == "":
			look = UiText.look_name(String(game.factions[int(q.team)]), role)
		var sub := UiTheme.label("%s  -  %s" % [UiText.class_info(role).weight, look] if n == 1 and not named else look, "Small", UiTheme.GOLD)
		sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(sub)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(fill)
	# #44: their hand, after the button that switches it.
	var hand := ""
	if role != "goalie":
		hand = "LEFT" if float(q.hand) < 0.0 else "RIGHT"
		if String(q.key) != "":
			head.add_child(UiTheme.keycap(String(q.key), pad))
		head.add_child(_aside(("Shoots: " if n <= 2 else "") + hand))
	# #361: a class with more than one skin: the button that steps it, and (roomy) the word.
	var skin := ""
	if int(q.get("skins", 1)) > 1:
		skin = "Look %d/%d" % [Skins.of(_look_of(q)).find(String(q.skin)) + 1, int(q.skins)]
		if String(q.get("skin_key", "")) != "":
			head.add_child(UiTheme.keycap(String(q.skin_key), pad))
		head.add_child(_aside(skin if n <= 2 else "Look"))
	v.add_child(head)
	var bars := UiText.bars(role)
	if n <= 4:
		var row := UiTheme.hbox(10 if n > 2 else 22)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		for b in bars:
			var one := UiTheme.hbox(5)
			one.add_child(UiTheme.label(String(b).to_upper(), "Small", UiTheme.WOOD_TEXT))
			one.add_child(UiGlyph.pips(int(bars[b]), UiText.BAR_MAX, Vector2(6, 16) if n > 2 else Vector2(16, 18)))
			row.add_child(one)
		if bars.is_empty():
			row.add_child(UiTheme.label("In goal: guard the net.", "Small", UiTheme.WOOD_TEXT))
		v.add_child(row)
	var keys := _keys_for(q)
	var line := UiTheme.hbox(10 if n > 2 else 18)
	var said := PackedStringArray()
	for k in keys.slice(0, 4 if n == 1 else (3 if n == 2 else 2)):
		if n == 4:   # (the row is full: fewer words)
			k = [{"Ready: to START": "To START", "Change bots": "Bots"}.get(k[0], k[0]), k[1], k[2]]
		line.add_child(UiTheme.prompt(k[0], k[1] if not pad else "", k[2] if pad else ""))
		said.append("%s %s" % [(k[2] if pad else k[1]).replace("|", " "), k[0]])
	v.add_child(line)
	if n == 1:
		# Room for what the class does.
		var h := UiTheme.hbox(20)
		h.add_child(v)
		var about := UiTheme.label(UiText.class_line(role, String(q.dev)), "Small", UiTheme.WOOD_TEXT)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.custom_minimum_size.x = 380
		about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(about)
		p.add_child(h)
	else:
		p.add_child(v)
	_cells.append({"tag": q.tag, "name": UiText.class_name_of(role), "hand": ("Shoots: " + hand) if hand != "" else "", "key": q.key if hand != "" else "",
			"skin": String(q.get("skin", "")), "skin_text": skin, "beginner": easy,
			"bars": bars, "keys": ", ".join(said)})
	return p


## The look a panel's person has (#361): their side's faction and their class.
func _look_of(q: Dictionary) -> String:
	return "%s_%s" % [String(game.factions[int(q.team)]) if game != null else "realm", String(q.role)]


## What this person's buttons do right now, most needed first: [[what, key, pad button]].
func _keys_for(q: Dictionary) -> Array:
	var btn := int(q.btn)
	var lr := ["A|D", "D-pad"]
	match String(q.get("party", "")):   # #542
		"queued":
			return [["Cancel", "Esc", "B"]]
		"leader", "member":
			if btn >= 0:
				return [["Choose", lr[0], lr[1]], ["Press", "Space", "A"], ["Back", "Esc", "B"]]
			if String(q.step) == "ready":
				return [["To START", "Space", "A"], ["Change", "Esc", "B"]] if q.party == "leader" else [["Change", "Esc", "B"]]
			return [["Class", lr[0], lr[1]], ["Ready", "Space", "A"], ["Leave", "Esc", "B"]]
	if btn >= 0:
		return [["Choose", lr[0], lr[1]], ["Press", "Space", "A"], ["Change bots", "Q|E", "LB|RB"], ["Back", "Esc", "B"]]
	if btn == -2:
		return [["Faction", lr[0], lr[1]], ["Back", "S", "B"], ["Bots, arena", "W", "Up"]]
	if btn == -3:
		return [["Arena", lr[0], lr[1]], ["Bot difficulty", "S", "Down"], ["Back", "Esc", "B"]]
	if btn == -4:
		return [["Bot difficulty", lr[0], lr[1]], ["Arena", "W", "Up"], ["Back", "Esc", "B"]]
	if btn <= -10:
		return [["Bot's class", lr[0], lr[1]], ["Next bot", "Q|E", "LB|RB"], ["Back", "Esc", "B"]]
	match String(q.step):
		"side":
			return [["Side", lr[0], lr[1]], ["OK", "Space", "A"], ["Leave", "Esc", "B"]]
		"spot":
			return [["Spot", lr[0], lr[1]], ["OK", "Space", "A"], ["Back", "Esc", "B"]]
		"class":
			return [["Class", lr[0], lr[1]], ["OK", "Space", "A"], ["Change bots", "Q|E", "LB|RB"], ["Back", "Esc", "B"]]
	if String(_online.get("role", "")) == "client":
		return [["Ready: the host starts", "", ""], ["Change bots", "Q|E", "LB|RB"], ["Back", "Esc", "B"]]
	return [["Ready: to START", "Space", "A"], ["Change bots", "Q|E", "LB|RB"], ["Back", "Esc", "B"]]


## The join screen's arena row (#51): arena `a` (Settings "arena": 1 Castle, 2 Tavern, 3 Elven). A client's shows the host's
## and can't be pressed (like its START: the host decides).
func update_arena(a: int, client: bool) -> void:
	_show_lobby_row("lobby_arena", String(Settings.ARENA_NAMES[clampi(a - 1, 0, Settings.ARENA_NAMES.size() - 1)]), client)


## Its bots' level `d` (#271, Settings "difficulty": 1 Expert, 2 Hard, 3 Normal, 4 Easy). A client's shows the host's and can't
## be pressed, as the arena's.
func update_difficulty(d: int, client: bool) -> void:
	_show_lobby_row("lobby_bots", String(Bot.LEVEL_NAMES[clampi(d - 1, 0, Bot.LEVEL_NAMES.size() - 1)]), client)


func _show_lobby_row(id: String, value: String, client: bool) -> void:
	var o := _buttons[id] as UiOption
	o.show_value(value)
	o.set_fixed(client)


## What the row under the mouse, else under somebody's cursor, does.
func _say_lobby(over: String) -> void:
	_lobby_over = over
	var id := over if over != "" else _lobby_on
	_lobby_help.visible = id != ""
	_lobby_net_box.visible = id == ""
	(_lobby_help.get_child(0) as Label).text = UiText.LOBBY_TEXT.get(id, "")


## These people's tags in a row, each in their team's colour (what was there goes, but for the first `keep`).
func _set_tags(row: HBoxContainer, on_it: Array, keep: int = 0) -> void:
	while row.get_child_count() > keep:
		var old := row.get_child(keep)
		row.remove_child(old)
		old.queue_free()
	for m in on_it:
		var l := UiTheme.label(_brief(String(m.get("called", m.tag)), 9), "Head", UiTheme.team(int(m.team)))
		l.add_theme_font_size_override("font_size", UiTheme.F_BODY)   # readable from the couch
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.05, 0.95))
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)


## Those people's colour: their team's, gold for both teams'.
static func _marks_color(on_it: Array) -> Color:
	for m in on_it:
		if int(m.team) != int(on_it[0].team):
			return UiTheme.GOLD
	return UiTheme.team_3d(int(on_it[0].team))


## The places in LOBBY_BUTTONS a person's cursor can walk, left to right (another PC's: never INVITE; PLAYERS is there on theirs:
## the host is on it).
func lobby_row(remote: bool) -> Array:
	var out := [0, 1]
	for id in ["lobby_invite", "lobby_people"]:
		if (id == "lobby_people") if remote else (_buttons[id] as Button).visible:
			out.append(LOBBY_BUTTONS.find(id))
	return out


## A join screen button with these people's cursors on it, [{tag, team}]: the lit plank, tinted toward the cursor's
## team colour (#222), and their tags on its edge. START is lit, with a lantern on it, whenever it can be pressed.
func _mark_button(id: String, on_it: Array) -> void:
	_set_tags(_lobby_marks[id], on_it)
	var b := _buttons[id] as Button
	if b is UiOption:
		b.remove_theme_stylebox_override("normal")
		b.remove_theme_stylebox_override("disabled")
		if not on_it.is_empty():
			for st in ["normal", "disabled"]:
				b.add_theme_stylebox_override(st, _root.theme.get_stylebox("focus", "Row"))
		return
	var lit := not on_it.is_empty() or (id in ["lobby_start", "party_start"] and not b.disabled)
	if id in ["lobby_start", "party_start"]:
		b.icon = UiTheme.lantern() if lit else null
	if not lit:
		for st in ["normal", "hover"]:
			b.remove_theme_stylebox_override(st)
		b.remove_theme_color_override("font_color")
		return
	var c := _marks_color(on_it) if not on_it.is_empty() else Color.WHITE
	for st in ["normal", "hover"]:
		b.add_theme_stylebox_override(st, _wood("plank_lit" if on_it.is_empty() else "plank_glow", [80, 30, 80, 24], [26, 10, 26, 10],
				c if st == "normal" else Color(c.r * 1.1, c.g * 1.1, c.b * 1.1)))
	b.add_theme_color_override("font_color", Color.WHITE if not on_it.is_empty() else UiTheme.WOOD_FOCUS)


## A small plank (a skater's, a faction's): plain with nobody on it, shaded toward a person's team colour, lit while
## their cursor is on it.
func _mark_plank(p: PanelContainer, on_it: Array, lit: bool = true) -> void:
	var c := Color.WHITE
	if not on_it.is_empty():
		c = _marks_color(on_it)
		if not lit:
			c = c.lerp(Color.WHITE, 0.6) * 1.25
	p.add_theme_stylebox_override("panel", _wood("sign_glow" if lit and not on_it.is_empty() else "sign", [48, 18, 48, 14],
			[12, 9, 12, 6], c))


# --- settings ---

const SETTINGS_W := 868.0      # the settings' frame inside: five page names side by side
const SETTING_ROW := Vector2(684, 46)   # a settings row: its words are 34 high, a number's bar under them 7 more


## The settings in short pages (#465; Settings.PAGES), their names along the top: LB / RB, Q / E or a click turns them.
## The frame is as tall as the longest page on every one of them.
func _build_settings() -> void:
	var v := _screen("settings", 0.7)
	var inner := UiTheme.vbox(10)
	inner.custom_minimum_size.x = SETTINGS_W
	inner.add_child(_header("SETTINGS"))
	var tabs := UiTheme.hbox(10)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(tabs)
	var holder := UiTheme.vbox(0)
	holder.custom_minimum_size.y = Settings.PAGE_ROWS * (SETTING_ROW.y + 8) - 8
	inner.add_child(_centered(holder))
	for i in Settings.PAGES.size():
		var b := _button("settings_page%d" % i, String(Settings.PAGES[i][0]), 160, false)   # (never in focus: the rows keep it)
		b.custom_minimum_size.y = 42
		tabs.add_child(b)
		_page_tabs.append(b)
		var page := UiTheme.vbox(8)
		holder.add_child(page)
		_pages.append(page)
		for it in Settings.ORDER:
			if it[0] in Settings.PAGES[i][1]:
				_setting_row(page, it)
	_page_text = _title(Settings.PAGE_TEXT, "Small")
	inner.add_child(_page_text)
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	for it in [["settings_reset", "DEFAULTS"], ["settings_buttons", "BUTTONS"], ["settings_dev", "DEVELOPER"], ["settings_back", "BACK"]]:   # (#550; #33)
		btns.add_child(_button(it[0], it[1], 200))
	side_by_side(btns.get_children())
	var ends := [btns.get_child(0) as Control, btns.get_child(3) as Control]   # (four of them: round the ends too)
	(ends[0] as Control).focus_neighbor_left = (ends[0] as Control).get_path_to(ends[1])
	(ends[1] as Control).focus_neighbor_right = (ends[1] as Control).get_path_to(ends[0])
	inner.add_child(btns)
	var cr := _button("settings_credits", "CREDITS", 160)   # #554: small, under the others
	cr.custom_minimum_size.y = 42
	inner.add_child(_centered(cr))
	var clear := Control.new()   # (clear of the painted frame)
	clear.custom_minimum_size.y = 16
	inner.add_child(clear)
	v.add_child(_panel(inner))
	_show_page(0)
	_footer("settings", [["Page", "Q|E", "LB|RB"], ["Move", "W S", "D-pad"], ["Change", "A D", "D-pad"], ["Back", "Esc", "B"]])


## Page `i` of the settings (Settings.PAGES), its first row in focus.
func _show_page(i: int) -> void:
	_page = clampi(i, 0, _pages.size() - 1)
	_say_page()
	for k in _pages.size():
		_pages[k].visible = k == _page
		var b := _page_tabs[k]
		if k == _page:   # lit as a small button in focus
			b.add_theme_stylebox_override("normal", _root.theme.get_stylebox("focus", "Chip"))
			b.add_theme_stylebox_override("hover", _root.theme.get_stylebox("focus", "Chip"))
			b.add_theme_color_override("font_color", UiTheme.WOOD_FOCUS)
		else:
			for st in ["normal", "hover"]:
				b.remove_theme_stylebox_override(st)
			b.remove_theme_color_override("font_color")
	var rows := _pages[_page].get_children()
	var last: Control = rows[-1]
	for id in ["settings_reset", "settings_buttons", "settings_dev", "settings_back"]:
		var bt: Button = _buttons[id]
		bt.focus_neighbor_top = bt.get_path_to(last)
	last.focus_neighbor_bottom = last.get_path_to(_buttons["settings_back"])
	_first["settings"] = rows[0]
	if screen == "settings" and (rows[0] as Control).is_visible_in_tree():
		(rows[0] as Control).grab_focus()


## The line under the page: what the ONLINE page's Steam row does to a pad; on VIDEO, what the quality as set draws (#549).
func _say_page() -> void:
	var rows: Array = Settings.PAGES[_page][1]
	_page_text.text = Settings.STEAM_TEXT if "steam" in rows else (String(Graphics.level().line) if "quality" in rows else Settings.PAGE_TEXT)


func _setting_row(inner: Control, it: Array) -> UiOption:
	var o := UiOption.new(it[1], it[0], int(SETTING_ROW.x), 250)   # (250: the longest value, "1  Frostbreak Theme")
	o.custom_minimum_size.y = SETTING_ROW.y
	o.set_meta("id", "set_" + it[0])
	o.stepped.connect(_setting_step.bind(it[0]))
	inner.add_child(_centered(o))
	_setting_rows[it[0]] = o
	return o


## The Developer page (#33, the owner: "Make a developer section in settings. In there, make a setting to switch between
## shooting modes"): ways of playing being tried out, reached from DEVELOPER on the settings screen; a line under the
## rows says what the shooting mode does as set. (Directional passing, #52, was a third row until #86.) Icing and
## Offside (#107, the owner: "add icing and offsides as toggles in developer settings"): Off / On, off by default.
## Developer overlays (#169): Off / On, off by default (Game.dev_build: the pass arrow, the shot's arc, the console).
## Easy passing (#212): Off / On, off by default (Intent.easy_pass, Match.easy_aim).
func _build_developer() -> void:
	var v := _screen("developer", 0.7)
	var inner := UiTheme.vbox(5)   # (close, so the seven rows and their words fit 720 px: #501)
	inner.custom_minimum_size.x = SETTING_ROW.x + 28.0   # (the rows clear of the painted frame)
	inner.add_child(_header("DEVELOPER"))
	inner.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.5), 460))
	inner.add_child(_title("Ways of playing being tried out. Saved as you change them.", "Small"))
	var order: Array[Control] = []
	for it in Settings.developer_rows():
		order.append(_setting_row(inner, it))
	_shot_mode_text = _title("", "Dim")
	_shot_mode_text.custom_minimum_size.x = SETTING_ROW.x
	_shot_mode_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(_shot_mode_text)
	var rules := _title(Settings.RULES_TEXT, "Dim")   # #107: what the Icing and Offside rows do
	rules.custom_minimum_size.x = SETTING_ROW.x
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(rules)
	var dev := _title("", "Dim")   # #169: what the Developer overlays row does (_refresh_settings)
	_dev_text = dev
	dev.custom_minimum_size.x = SETTING_ROW.x
	dev.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(dev)
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_child(_button("dev_back", "BACK", 240))
	inner.add_child(btns)
	v.add_child(_panel(inner))
	var bt: Button = _buttons["dev_back"]
	bt.focus_neighbor_top = bt.get_path_to(order[-1])
	order[-1].focus_neighbor_bottom = order[-1].get_path_to(bt)
	_first["developer"] = order[0]
	_footer("developer", [["Move", "W S", "D-pad"], ["Change", "A D", "D-pad"], ["Back", "Esc", "B"]])


func _refresh_settings() -> void:
	for it in Settings.ORDER + Settings.developer_rows():   # #465: a row's name by the device in use
		(_setting_rows[it[0]] as UiOption).set_title(UiText.by_device(it[1], last_dev))
	_dev_text.text = UiText.by_device(Settings.DEV_TEXT, last_dev)
	_say_page()
	for k in _setting_rows:
		(_setting_rows[k] as UiOption).show_value(Settings.text_of(k), Settings.fraction(k))
	var mode := clampi(int(Settings.val("shot_mode")) - 1, 0, Settings.SHOT_MODE_TEXT.size() - 1)
	_shot_mode_text.text = UiText.by_device(Settings.SHOT_MODE_TEXT[mode], last_dev)
	_refresh_cam_pad()


func _setting_step(dir: int, key: String) -> void:
	Audio.ui("move")
	if key == "share_logs":   # #399: the person's answer, as the ask's
		LogShare.answer(bool(Settings.stepped(key, dir)))
	elif Settings.change(key, Settings.stepped(key, dir)):
		game.setting_changed(key)
	_refresh_settings()


# --- pause and the final score ---

func _build_pause() -> void:
	var v := _screen("pause", 0.55)
	var cols := UiTheme.hbox(28)
	var inner := UiTheme.vbox(12)
	inner.add_child(_header("PAUSED"))
	inner.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.5), 300))
	for it in [["resume", "RESUME"], ["skip_lesson", "SKIP LESSON"], ["settings_p", "SETTINGS"], ["pause_people", "PLAYERS"], ["leave", "QUIT TO MENU"]]:
		inner.add_child(_button(it[0], it[1], 340))
	(_buttons["skip_lesson"] as Control).visible = false   # (#398: in a tutorial lesson only)
	pause_people(false)
	# Dev note 2026-12-18 (the owner: "can't ... switch to different shooting spot"): in the Shooting drill the spot can be
	# picked here too, under RESUME; the shooter goes there on resuming (Game.resume, ShotDrill.repick).
	_pause_spot = UiOption.new("Spot", "spot", 440)
	_pause_spot.set_meta("id", "pause_spot")
	_pause_spot.stepped.connect(_pause_spot_step)
	_pause_spot.visible = false
	inner.add_child(_pause_spot)
	inner.move_child(_pause_spot, (_buttons["resume"] as Control).get_index() + 1)
	_pause_note = _title("", "Small")
	_pause_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_note.custom_minimum_size.x = 340
	_pause_note.visible = false
	inner.add_child(_pause_note)
	cols.add_child(inner)
	cols.add_child(_controls_card())
	v.add_child(_panel(cols))
	_first["pause"] = _buttons["resume"]
	_footer("pause", [["Resume", "Esc", "Start"], ["Select", "Enter", "A"]])


## The pause menu's SKIP LESSON (#398): in a tutorial lesson only (Game.pause).
func pause_tutorial(on: bool) -> void:
	(_buttons["skip_lesson"] as Control).visible = on


## The pause menu's PLAYERS (#551): with other PCs in the game only (Game.pause).
func pause_people(on: bool) -> void:
	(_buttons["pause_people"] as Control).visible = on


## The pause menu's Spot row (dev note 12-18): shown in the Shooting drill only (Game.pause).
func pause_spot_row(on: bool) -> void:
	_pause_spot.visible = on
	_pause_spot.show_value(String(ShotDrill.SPOT_NAMES[ShotDrill.pick]), -1.0)


func _pause_spot_step(dir: int) -> void:
	Audio.ui("move")
	ShotDrill.pick = posmod(ShotDrill.pick + dir, ShotDrill.SPOT_NAMES.size())
	_pause_spot.show_value(String(ShotDrill.SPOT_NAMES[ShotDrill.pick]), -1.0)


## The controls, keyboard + mouse and gamepad side by side (UiText.CONTROLS; a goalie's, #103, set_goalie_controls).
func _controls_card() -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	var room := UiTheme.card_box()
	if room != null:      # (the words clear of the frame's beams, #570)
		room.content_margin_left = 34
		room.content_margin_right = 30
		room.content_margin_top = 24
		room.content_margin_bottom = 22
		p.add_theme_stylebox_override("panel", room)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 7)
	p.add_child(g)
	_controls_grid = g
	_fill_controls(false, false)
	return p


## The pause card's controls: a skater's, or a goalie's for a person in goal (#103; Game calls it as a match starts).
## practice: without a match's own rows (#295: the scoreboard).
func set_goalie_controls(goalie: bool, practice: bool = false) -> void:
	if _controls_grid != null and (goalie != _controls_goalie or practice != _controls_practice):
		_fill_controls(goalie, practice)


## Somebody's buttons changed, or the pause menu comes up: its card has this PC's people's own (#550).
func refresh_controls() -> void:
	if _controls_grid != null:
		_fill_controls(_controls_goalie, _controls_practice)


## The gamepad the card is about: the one in use, else the first that plays, else the first.
func _card_pad() -> String:
	if Binds.is_pad(last_dev):
		return last_dev
	for p in (game.players if game != null else []):
		if Binds.is_pad(String(p.device)):
			return p.device
	return "pad0"


func _fill_controls(goalie: bool, practice: bool) -> void:
	var its := _card_pad()
	_controls_goalie = goalie
	_controls_practice = practice
	var g := _controls_grid
	_cam_pad_cell = null   # (#109's row; a goalie's card has none)
	for c in g.get_children():
		g.remove_child(c)
		c.queue_free()
	for head in ["GOALIE CONTROLS" if goalie else "CONTROLS", "KEYBOARD + MOUSE", "GAMEPAD" if its == "pad0" else Controls.label_for(its).to_upper()]:
		g.add_child(UiTheme.label(head, "Head"))
	for row in (UiText.GOALIE_CONTROLS if goalie else UiText.CONTROLS) + ([] if practice else UiText.MATCH_CONTROLS):
		var what := UiTheme.label(row[0], "", UiTheme.TEXT)
		what.add_theme_font_size_override("font_size", UiTheme.F_SMALL + 1)
		g.add_child(what)
		g.add_child(UiTheme.keycaps(UiText.keys(row, "kb1")))
		var pad := UiTheme.keycaps(UiText.keys(row, its), true)
		if row[0] == "Puck cam":
			_cam_pad_cell = pad
		g.add_child(pad)
	_refresh_cam_pad()


## The pause card's puck cam row on a gamepad: L3, or "L3 off" while Settings has it off (#109).
func _refresh_cam_pad() -> void:
	if _cam_pad_cell == null:
		return
	for c in _cam_pad_cell.get_children():
		_cam_pad_cell.remove_child(c)
		c.queue_free()
	var keys := UiText.keys(UiText.control("Puck cam"), _card_pad())
	if keys == "":
		_cam_pad_cell.add_child(UiTheme.label(UiText.cam_off(_card_pad()), "Dim"))
	else:
		for part in keys.split("|", false):
			_cam_pad_cell.add_child(UiTheme.keycap(part, true))


func _build_over() -> void:
	var v := _screen("over", 0.55)
	var inner := UiTheme.vbox(8)
	# #295: who won and the score on one line, so the box score has the room; the buttons in a row under it
	var top := UiTheme.hbox(44)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	_over_title = _title("", "H1")
	_over_title.add_theme_font_size_override("font_size", 56)
	top.add_child(_over_title)
	_over_score = _title("", "Title")
	_over_score.add_theme_font_size_override("font_size", 64)
	top.add_child(_over_score)
	inner.add_child(on_plank(top))
	_over_sub = _title("", "Dim")
	inner.add_child(_over_sub)
	over_board = ScoreBoard.new()
	inner.add_child(_centered(over_board))
	var row := UiTheme.hbox(20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for it in [["rematch", "REMATCH"], ["over_teams", "CHANGE TEAMS"], ["over_menu", "MENU"]]:
		row.add_child(_button(it[0], it[1], 320))
	inner.add_child(row)
	(_buttons["over_teams"] as Button).visible = false   # hosting only (update_online)
	_over_note = _title("", "Small")
	_over_note.visible = false
	inner.add_child(_over_note)
	v.add_child(_panel(ScoreBoard.framed(inner)))
	_first["over"] = _buttons["rematch"]
	_footer("over", [["Rematch", "Enter", "Start"], ["Select", "Space", "A"], ["Menu", "Esc", "B"]])


func show_end(title: String, color: Color, score: String, sub: String) -> void:
	_over_title.text = title
	_over_title.add_theme_color_override("font_color", color)
	_over_score.text = score
	_over_sub.text = sub


## The final score's box score (#295): the match's, its MVP marked (BoxScore.mvp).
func show_box(m: Match, tags: Dictionary, mvp: int) -> void:
	over_board.show_match(m, tags, mvp)


## The final score and the pause menu of a tournament match (#306), after update_online: the one way on is CONTINUE (to the
## bracket), and leaving says what it costs.
func tour_labels(on: bool, guest: bool = false) -> void:
	if on and guest:   # #318: a friend in the host's run: update_online's words for a client, but for what comes next
		_over_note.text = "Waiting for the host to go on."
		return
	if on and String(_online.get("role", "")) == "host":
		(_buttons["over_teams"] as Button).visible = false
		_over_note.text = "Online: your friends come along."
	var b := _buttons["rematch"] as Button
	b.text = "CONTINUE" if on else "REMATCH"
	if _watched:          # (the last one was a recording's: back to the usual prompts)
		_watched = false
		_tour_on = not on
	(_buttons["over_menu"] as Button).visible = not on
	if on != _tour_on:
		_tour_on = on
		_footer("over", [["Continue", "Enter", "A"]] if on else [["Rematch", "Enter", "Start"], ["Select", "Space", "A"], ["Menu", "Esc", "B"]])
	if not on:
		return
	_pause_note.visible = true
	_pause_note.text = "Tournament: leave, and this match starts over when you come back."


## ... of a match in a tournament between people (#563), after tour_labels, which it goes by for everything else.
func cup_labels(on: bool, guest: bool) -> void:
	if not on:
		return
	tour_labels(true, guest)
	if guest:
		(_buttons["leave"] as Button).text = "LEAVE THE TOURNAMENT"
		_pause_note.text = "The match goes on while you're in here." + (" Your skater stands still until you resume." if not game.humans.is_empty() else "")
		return
	_over_note.text = "CONTINUE takes everyone back to the bracket."
	_over_note.visible = true
	(_buttons["leave"] as Button).text = "END THE TOURNAMENT"
	_pause_note.text = "This PC runs the tournament: leaving ends it for everyone."


## The final score and the pause menu of a party's match (#553), after update_online and tour_labels: the way back is to the party's
## screen; from somebody else's match, to one's own party.
func party_labels(party: Party) -> void:
	var far := party.seek.visiting()
	var on := party.on() and (party.playing or far)
	(_buttons["over_teams"] as Button).text = "BACK TO THE PARTY" if party.on() else "CHANGE TEAMS"
	if on != _party_over:   # (the prompts below: update_online's again when it isn't a party's)
		_party_over = on
		var host := String(_online.get("role", "")) == "host"
		_footer("over", [["Back to your party", "Esc", "B"]] if far else [["Rematch", "Enter", "Start"], ["Select", "Space", "A"],
				["The party" if on else ("Change teams" if host else "Menu"), "Esc", "B"]])
	if far:
		(_buttons["over_menu"] as Button).text = "BACK TO YOUR PARTY"
		_over_note.text = "Stay for a rematch if the host starts one, or go back to your party."
	elif party.playing:
		(_buttons["over_teams"] as Button).visible = true
		(_buttons["over_menu"] as Button).text = "LEAVE THE PARTY"
		_over_note.text = "A rematch is with everyone who stays." if party.found else "Your friends play the rematch too."
		(_buttons["leave"] as Button).text = "LEAVE THE PARTY"
		if party.found:
			_pause_note.text = "The match goes on while you're in here. A bot plays your skater until you resume."


## The final score of a recorded match (#349), after update_online and tour_labels: again, or the menu.
func watch_labels() -> void:
	(_buttons["rematch"] as Button).text = "WATCH AGAIN"
	_footer("over", UiText.WATCH_OVER)
	_watched = true


# --- online: what only the host decides, joining, notices ---

## Online play's lines and what only the host decides: info {role: "" / "host" / "client", line, sub} (Game).
## A client's join screen can't start (the host does) and its final score has no Rematch (the host picks); its pause menu
## says the match goes on. Hosting, the final score's Change teams takes everyone back to the join screen.
func update_online(info: Dictionary) -> void:
	var role := String(info.get("role", ""))
	var changed := role != String(_online.get("role", ""))
	_online = info.duplicate()
	var on := role != ""
	var client := role == "client"
	_lobby_net.visible = on
	_lobby_online.text = String(info.get("line", ""))
	_lobby_online_sub.text = String(info.get("sub", ""))
	var away: Dictionary = game.net.turned_away if role == "host" and game != null else {}
	if not away.is_empty():   # #350: somebody's game is another version: whose is older, and what to do
		_lobby_online_sub.text = host_words(away, _update.updater())
	_lobby_online_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if not away.is_empty() else TextServer.AUTOWRAP_OFF
	_lobby_online_sub.custom_minimum_size.x = 560 if not away.is_empty() else 0
	_lobby_online_sub.add_theme_color_override("font_color", UiTheme.GOLD if not away.is_empty() else UiTheme.TEXT)
	var start := _buttons["lobby_start"] as Button
	start.disabled = client
	start.text = "HOST STARTS" if client else "START"
	(_buttons["lobby_invite"] as Button).visible = bool(info.get("steam", false))
	(_buttons["lobby_people"] as Button).visible = game != null and game.net.people.any()   # (#551)
	(_buttons["lobby_back"] as Button).text = "STOP\nHOSTING" if role == "host" else "BACK"
	(_buttons["rematch"] as Button).visible = not client
	(_buttons["over_teams"] as Button).visible = role == "host"
	(_buttons["over_menu"] as Button).text = "LEAVE" if client else ("STOP HOSTING" if role == "host" else "MENU")
	_first["over"] = _buttons["over_menu"] if client else _buttons["rematch"]
	_over_note.visible = on
	_over_note.text = "Waiting for the host: a rematch or new teams." if client \
			else ("Online: everyone who joined plays the rematch too." if on else "")
	(_buttons["leave"] as Button).text = "LEAVE THE GAME" if client else ("STOP HOSTING" if role == "host" else "QUIT TO MENU")
	_pause_note.visible = on
	_pause_note.text = "Online: the match goes on while you're in here. A bot plays your skater until you resume." \
			if client else ("Online: the match is paused for everyone." if on else "")
	if changed:
		if client:
			_footer("over", [["Leave", "Esc", "B"]])
		elif role == "host":
			_footer("over", [["Rematch", "Enter", "Start"], ["Select", "Space", "A"], ["Change teams", "Esc", "B"]])
		else:
			_footer("over", [["Rematch", "Enter", "Start"], ["Select", "Space", "A"], ["Menu", "Esc", "B"]])


func _build_join() -> void:
	var v := _screen("join", 0.7)
	var inner := UiTheme.vbox(12)
	inner.add_child(_header("JOIN AN ONLINE GAME"))
	_friends_row = UiTheme.hbox(12)   # #532
	_friends_row.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(_friends_row)
	var about := _title("Type the address the host reads out from their join screen: over the internet their Tailscale "
			+ "address (100.x.x.x), at home the home-network one (like 192.168.1.20).", "Dim")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 860
	inner.add_child(_centered(about))
	var row := UiTheme.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var al := UiTheme.label("Address")
	al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(al)
	_addr = _line_edit(440, "100.x.x.x or a name", "join_addr")
	row.add_child(_addr)
	var pl := UiTheme.label("Port")
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pl)
	_port = _line_edit(130, "", "join_port")
	_port.max_length = 5
	row.add_child(_port)
	inner.add_child(row)
	_addr.focus_neighbor_right = _addr.get_path_to(_port)   # (the nearest control to the right is a key)
	_port.focus_neighbor_left = _port.get_path_to(_addr)
	_type_into = _addr
	# A keypad, for typing an address with a gamepad (or the mouse).
	var keys := UiTheme.hbox(6)
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in KEYPAD:
		var b := _button("key_" + k, k, 80 if k == "DEL" else 56)
		b.custom_minimum_size.y = 50
		keys.add_child(b)
	inner.add_child(keys)
	_recent_row = UiTheme.hbox(8)
	_recent_row.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(_recent_row)
	_join_status = _title("", "Dim")
	_join_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_join_status.custom_minimum_size.x = 900
	inner.add_child(_centered(_join_status))
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	_join_update = _button("join_update", "UPDATE", 300)
	_join_update.add_theme_color_override("font_color", UiTheme.GOLD)
	_join_update.visible = false
	btns.add_child(_join_update)
	btns.add_child(_button("join_connect", "CONNECT", 300))
	btns.add_child(_button("join_people", "PLAYERS", 240))   # #551: who was in an earlier game, who's blocked
	btns.add_child(_button("join_back", "BACK", 220))
	inner.add_child(btns)
	v.add_child(_panel(inner))
	_first["join"] = _addr
	_footer("join", [["Move", "Tab", "D-pad"], ["Connect", "Enter", ""], ["Back", "Esc", "B"], ["Type", "Keyboard", "Keypad"]])


## A text box in the menus' look: Enter connects, and the keypad types into the last one in focus.
func _line_edit(width: int, placeholder: String, id: String) -> LineEdit:
	var e := LineEdit.new()
	e.custom_minimum_size = Vector2(width, 58)
	e.placeholder_text = placeholder
	e.set_meta("id", id)
	e.add_theme_font_size_override("font_size", UiTheme.F_BUTTON)
	e.add_theme_color_override("font_color", UiTheme.TEXT)
	e.add_theme_color_override("font_placeholder_color", Color(UiTheme.DIM, 0.55))
	e.add_theme_color_override("caret_color", UiTheme.FROST)
	e.add_theme_stylebox_override("normal", UiTheme.field(false))
	e.add_theme_stylebox_override("focus", UiTheme.field(true))
	e.text_submitted.connect(func(_t: String) -> void: press("join_connect"))
	e.focus_entered.connect(func() -> void: _type_into = e)
	return e


## The join screen as it is now: the port box, recent hosts, the connection's status.
func _refresh_join() -> void:
	if game != null and not game.net.online():
		if game.net.steam != null:   # (none before the game is on its feet)
			game.net.steam.begin()   # (Steam may have been started since)
	_lists[0] = ""
	_show_games()
	if _port.text.strip_edges() == "":
		_port.text = str(Settings.val("net_port"))
	for c in _recent_row.get_children():
		_recent_row.remove_child(c)
		c.queue_free()
	var list := Net.recent()
	if not list.is_empty():
		var rl := UiTheme.label("Recent", "Small")
		rl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_recent_row.add_child(rl)
		for i in mini(list.size(), 4):
			var b := _button("recent_%d" % i, String(list[i]), 210)
			b.custom_minimum_size.y = 44
			b.add_theme_font_size_override("font_size", UiTheme.F_SMALL)
			_recent_row.add_child(b)
	if _addr.text == "" and not list.is_empty():
		_addr.text = String(list[0]).get_slice(":", 0)
	_show_join_status()


func _show_join_status() -> void:
	var net: Net = game.net if game != null else null
	var s := "" if net == null else net.status
	var bad := net != null and net.status_bad
	if bad and not net.turned_away.is_empty():
		s = join_words(net.turned_away, _update.updater())
	if s == "":
		s = ("Over the internet both of you need Tailscale (a free program that links your PCs), or the host forwards UDP "
				+ "port %d. First time? Ask the person who sent you the game.") % int(Settings.val("net_port"))
	_join_status.text = s
	_join_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45) if bad else UiTheme.DIM)


## #350: why a join failed when the two games are different versions, and what to do about it as things stand: away is
## Net.turned_away, u the updater (off in a copy run from the project's folder, which has no UPDATE: Net's own words).
static func join_words(away: Dictionary, u: Updater) -> String:
	var side := int(away.side)
	if side > 0 or u == null or not u.enabled():
		return Net.away_words(side, false, away.mine, away.theirs)
	var first := "Your game is older than the host's. " if side < 0 else "Your game and the host's are different versions. "
	match u.state:
		"idle", "checking":
			return first + "Looking for the update ..."
		"available":
			return first + "Press UPDATE: the game gets the new version and starts again. Then join again."
		"downloading", "installing", "done":
			return first + "The new version is on its way: go back to the front menu, where the game starts again with it. " \
					+ "Then join again."
		"failed":
			return first + "The update didn't work. Press UPDATE to try again."
		"none", "older", "unknown":   # (this is the newest release: the host is ahead of it, or behind)
			return first + ("But yours is the newest one out: the host's isn't out yet. Try again when the front menu says "
					+ "there's a new version." if side < 0 else "Yours is the newest one out, so ask the host to update theirs.")
		"error":
			return first + "Couldn't look for the update. The newest game is at %s" % Updater.PLAY_PAGE
	return Net.away_words(side, false, away.mine, away.theirs)


## The same for the host, when somebody else's join failed: what to do goes by what the updater knows (there may be no
## newer version to get: somebody playing one that isn't out yet).
static func host_words(away: Dictionary, u: Updater) -> String:
	var words := Net.away_words(int(away.side), true, away.mine, away.theirs)
	if int(away.side) >= 0 or u == null or not u.enabled():
		return words
	var first := "Somebody couldn't join: your game is older than theirs. "
	match u.state:
		"idle", "checking":
			return first + "Looking for the update ..."
		"downloading", "installing", "done":
			return first + "The new version is on its way: go back to the front menu, where the game starts again with it. " \
					+ "Then host again."
		"none", "older", "unknown":
			return first + "But yours is the newest one out: theirs isn't out yet. They can join with the version everybody can download."
		"error":
			return first + "Couldn't look for the update. The newest game is at %s" % Updater.PLAY_PAGE
	return words


## The join screen's UPDATE, each frame: there when the last join failed for the version and an update is out, and in
## focus as it comes (one press away) unless the person has gone on to type another address.
func _offer_update() -> void:
	var net: Net = game.net if game != null else null
	var u := _update.updater()
	var old := net != null and net.status_bad and not net.turned_away.is_empty()
	var offer := old and u != null and u.state in ["available", "failed"] and int(net.turned_away.side) <= 0
	if offer != _join_update.visible:
		_join_update.visible = offer
		var at := get_viewport().gui_get_focus_owner()
		if offer and (at == null or (at == _addr and _addr.text == _join_tried)):
			_join_update.grab_focus()
	if not old:
		_join_tried = _addr.text


## A keypad key: a digit or a dot into the box last in focus, or DEL.
func _keypad(k: String) -> void:
	var box := _type_into if _type_into != null else _addr
	if k == "DEL":
		box.text = box.text.left(maxi(box.text.length() - 1, 0))
	elif box == _port and not k.is_valid_int():
		return
	else:
		box.text += k
	box.caret_column = box.text.length()


func _process(_dt: float) -> void:
	buttons_view.tick(_dt)
	_look -= _dt
	if _look <= 0.0 and screen in ["join", "invite", "people"]:
		_look = LOOK_SECS
		if screen == "join":
			_show_games()
		elif screen == "people":
			people_view.look()
		else:
			_show_invite()
	if screen == "join" and _join_status != null:
		_show_join_status()
		_offer_update()
	elif screen == "front":
		_link_update()
	elif screen == "learn":
		_lay_learn(true)   # (the column settles a frame after the menu opens; the window can change size)
	elif screen == "party" and game != null and game.net != null and game.net.is_host():
		party_view._say_away()
	elif screen == "lobby" and game != null and game.net != null and game.net.is_host() and not game.net.turned_away.is_empty():
		_lobby_online_sub.text = host_words(game.net.turned_away, _update.updater())   # (as the look for an update goes on)


# --- Steam friends (#532) ---

## The JOIN screen: the invitation that came and the friends hosting now, a button each; none of this without Steam.
func _show_games() -> void:
	var link: SteamLink = game.net.steam if game != null else null
	var list := []
	if link != null and link.on:
		if not link.invite.is_empty():
			list.append([int(link.invite.lobby), "%s INVITES YOU" % link.invite.name])
		for f in link.friends():
			if int(f.game) != 0 and not list.any(func(x: Array) -> bool: return x[0] == int(f.game)):
				list.append([int(f.game), "JOIN %s" % f.name])
	var up := link != null and link.on
	var now := str([up, list])
	if now == _lists[0]:
		return
	var had := _lists[0]
	_lists[0] = now
	var was := _focus_id()
	_empty(_friends_row)
	_friends_row.visible = up
	_first["join"] = _addr
	if not up:
		return
	if list.is_empty():
		_friends_row.add_child(UiTheme.label("On Steam: a friend's game shows here as soon as they host one.", "Small"))
	for x in list.slice(0, 3):
		var b := _button("steamgame_%d" % x[0], x[1], 300)
		b.add_theme_font_size_override("font_size", UiTheme.F_BODY)
		_friends_row.add_child(b)
		if _first["join"] == _addr:
			_first["join"] = b   # (one press away as the screen opens)
	# One press away: in focus, unless the person has gone on to something else here.
	if screen == "join" and not list.is_empty() and (had == "" or was == "" or was.begins_with("steamgame_") or (was == "join_addr" and not game.net.online())):
		focus_on(was if was.begins_with("steamgame_") and _on_row(_friends_row, was) else "steamgame_%d" % list[0][0])


func _build_invite() -> void:
	var v := _screen("invite", 0.7)
	var inner := UiTheme.vbox(12)
	inner.add_child(_header("INVITE FRIENDS"))
	_invite_text = _title("", "Dim")
	_invite_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_invite_text.custom_minimum_size.x = 860
	inner.add_child(_centered(_invite_text))
	_friends_box = GridContainer.new()
	_friends_box.columns = 2
	for sep in ["h_separation", "v_separation"]:
		_friends_box.add_theme_constant_override(sep, 10)
	inner.add_child(_centered(_friends_box))
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_child(_button("invite_more", "MORE", 220))
	btns.add_child(_button("invite_back", "DONE", 260))
	inner.add_child(btns)
	v.add_child(_panel(inner))
	_first["invite"] = _buttons["invite_back"]
	_footer("invite", [["Move", "W A S D", "D-pad"], ["Invite", "Enter", "A"], ["Back", "Esc", "B"]])


## The friends on Steam now, those with the game open first: a press asks one in.
func _show_invite() -> void:
	var link: SteamLink = game.net.steam if game != null else null
	var all: Array = link.friends() if link != null else []
	var pages := maxi(ceili(all.size() / float(FRIENDS_SHOWN)), 1)
	_invite_page = wrapi(_invite_page, 0, pages)
	var rows := []
	for f in all.slice(_invite_page * FRIENDS_SHOWN, (_invite_page + 1) * FRIENDS_SHOWN):
		var t: int = _asked.get(int(f.id), 0)
		rows.append([int(f.id), "%s  -  %s" % [f.name, "INVITED" if t != 0 else ("IN THE GAME" if f.here else "ONLINE")]])
	var open := link != null and link.lobby != 0
	var said := "Opening your game to friends ..."
	if open:
		said = "Pick a friend: Steam sends them an invitation. Their Frostbreak has to be open." if not all.is_empty() \
				else "None of your Steam friends are online right now."
	elif link == null or not link.on:
		said = "Steam isn't running."
		if screen == "invite" and _invite_from in ["party", "cup_hall"]:   # #542: by address instead
			said = "Your %s is open. Friends press JOIN A FRIEND on the front menu and type:\n\n%s\n\nFor invitations through Steam, turn on \"Steam invites\" in Settings, Online." % ["party" if _invite_from == "party" else "tournament", Net.address_line(game.net.port)]
	_invite_text.text = said
	(_buttons["invite_more"] as Button).visible = pages > 1
	var now := str([open, rows])
	if now == _lists[1]:
		return
	var had := _lists[1]
	_lists[1] = now
	var was := _focus_id()
	_empty(_friends_box)
	for r in rows:
		var b := _button("ask_%d" % r[0], r[1], 440)
		b.custom_minimum_size.y = 52
		b.add_theme_font_size_override("font_size", UiTheme.F_BODY)
		b.disabled = not open
		b.focus_mode = Control.FOCUS_ALL if open else Control.FOCUS_NONE
		_friends_box.add_child(b)
	if screen != "invite" or not open or rows.is_empty():
		if was.begins_with("ask_"):
			focus_on("invite_back")
	elif _on_row(_friends_box, was):
		focus_on(was)
	elif had == "" or was.begins_with("ask_") or was == "" or (was == "invite_back" and not had.begins_with("[true")):
		focus_on("ask_%d" % rows[0][0])
	_first["invite"] = _buttons["ask_%d" % rows[0][0]] if open and not rows.is_empty() else _buttons["invite_back"]


func _ask_friend(id: int) -> void:
	if game.net.steam.ask(id):
		_asked[id] = Time.get_ticks_msec()
	_show_invite()


func _focus_id() -> String:
	var at := get_viewport().gui_get_focus_owner() if _root.is_inside_tree() else null
	return String(at.get_meta("id", "")) if at != null else ""


func _on_row(box: Control, id: String) -> bool:
	return box.get_children().any(func(c: Node) -> bool: return String(c.get_meta("id", "")) == id)


## Takes a list's buttons away (out of _buttons too).
func _empty(box: Control) -> void:
	for c in box.get_children():
		_buttons.erase(String(c.get_meta("id", "")))
		box.remove_child(c)
		c.queue_free()


func _build_notice() -> void:
	var v := _screen("notice", 0.7)
	var inner := UiTheme.vbox(14)
	_notice_title = _title("", "H1")
	inner.add_child(on_plank(_notice_title))
	_notice_text = _title("", "Dim")
	_notice_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_text.custom_minimum_size.x = 760
	inner.add_child(_centered(_notice_text))
	inner.add_child(_centered(_button("notice_ok", "OK", 240)))
	v.add_child(_panel(inner))
	_first["notice"] = _buttons["notice_ok"]
	_footer("notice", [["OK", "Enter", "A"], ["Back", "Esc", "B"]])


## Says why online play ended (or couldn't start), over the front menu: OK goes back to it.
func notice(title: String, text: String) -> void:
	_notice_title.text = title
	_notice_text.text = text
	show_screen("notice")


## The ask about sending match logs (#399), once, on the first launch of a build that can send them (Game:
## LogShare.should_ask). YES / NO saves the answer (Settings' "Share match logs" changes it later); Esc / B leaves it
## unanswered (off) till the next launch.
func _build_share() -> void:
	var v := _screen("share", 0.7)
	var inner := UiTheme.vbox(14)
	inner.add_child(_header(LogShare.ASK_TITLE))
	var t := _title(LogShare.ASK_TEXT, "Dim")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 760
	inner.add_child(_centered(t))
	var sub := _title("You can change it any time in Settings: Share match logs.", "Small")
	inner.add_child(_centered(sub))
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_child(_button("share_yes", "YES", 240))
	btns.add_child(_button("share_no", "NO", 240))
	inner.add_child(btns)
	v.add_child(_panel(inner))
	_first["share"] = _buttons["share_yes"]
	_footer("share", [["Select", "Enter", "A"], ["Later", "Esc", "B"]])


## Shows the ask (#399) with YES in focus.
func ask_share() -> void:
	show_screen("share")
	focus_on("share_yes")
