class_name Menus
extends CanvasLayer
## Every screen that isn't the match itself, over the rink: the front menu, practice (pick a class), the join screen,
## settings, the pause menu and the final score. One look (UiTheme), and all of it works with the mouse, the keyboard
## (arrows or WASD, Enter / Space) and any gamepad on its own (stick or d-pad, A presses, B goes back): whatever has
## focus glows torchlight gold.
##
## Game owns what happens: a button here calls press(id), which calls back into Game. Esc / B come in from Game's own
## device reading (back()), so a press never counts twice. The join screen is the exception: there every device does
## its own thing (join, pick a team and a class), so nothing has focus and Game reads the devices. Its buttons work with
## the mouse, and with each person's own cursor: from a ready card, down (or A) moves it onto the button row, and A /
## Space presses the button there; update_lobby draws whose cursor is on which button (a border in the team's colour,
## the tags under it). Each person's card shows the step they're on (#114: TEAM, CLASS, READY), and each side's faction
## name is a picker, "<  REALM  >": a click on an arrow steps it, or a person's cursor goes up to it.
## #200: every BOT card has small < > arrows that step its class (Game.step_bot), and a person's cursor on one (up from
## the button row) lights its edge in their team's colour with their tag on it.
##
## Online play (scripts/net/net.gd): Host and Join on the front menu; "join" (address, port, a keypad for gamepads,
## recent hosts, the connection's status); the join screen, pause menu and final score say who hosts and leave out
## what only the host decides (update_online); "notice" says why online play ended.
##
## Each person's hand (#44): a person's card on the join screen says "Shoots: RIGHT" or "Shoots: LEFT" beside the
## button that switches it (H on the keyboard, X on a gamepad; Game does the switching). Practice has a Shoots row
## under the Drill row (X / H switch it too, from anywhere on the screen). Until a person picks, they shoot their
## card's usual side (Match.usual_hand).
##
## For tools: show_screen(name), press(id), state().

const SCREENS := ["front", "practice", "lobby", "settings", "developer", "pause", "over", "join", "notice"]
## The join screen's button row, left to right. ARENA (#51) steps Settings' "arena" (Castle, Tavern, Elven); a client's shows
## the host's and does nothing (the host picks). SWAP FACTIONS went with #114: each side's faction is a picker.
const LOBBY_BUTTONS := ["lobby_start", "lobby_arena", "lobby_back"]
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
var _practice_text: Label
var _practice_dev: Label
var _drill_row: UiOption        # the practice screen's Drill: Free skate, Shooting (#35) or Checking (#87)
var _hand_row: UiOption         # the practice screen's Shoots: Right or Left (#44)
var _controls_grid: GridContainer = null   # the pause card's controls (#103: a skater's or a goalie's)
var _controls_goalie := false
var _practice_role := "medium"  # the practice class card last in focus (its usual side shows until the person picks)
const CARD_COLS := 4               # practice's class cards per row (#151: four of 290 px fit the 1600 px canvas)
var _setting_rows := {}        # key -> UiOption (the settings screen's and the Developer page's)
var _cam_pad_cell: HBoxContainer   # #109: the pause card's gamepad button for the puck cam (L3, or "L3 off")
var _shot_mode_text: Label     # the Developer page: what the shooting mode in use does
var _slots: Array[Dictionary] = []   # join screen, team-then-place order: {panel, name, sub, step, line, who, dev, hand,
                                     # key}
var _faction_heads: Array[Label] = []
var _faction_marks: Array[HBoxContainer] = []   # under each side's faction picker: the tags of the people on it (#114)
var _lobby_hint: Label
var _lobby_marks: Array[HBoxContainer] = []   # under each join screen button: the tags of the people whose cursor is on it
var _over_title: Label
var _over_score: Label
var _over_sub: Label
var _over_note: Label
var _pause_note: Label
var _footers := {}             # screen name -> its prompts along the bottom
var _online := {"role": ""}    # update_online's last
var _lobby_online: Label
var _lobby_online_sub: Label
var _addr: LineEdit
var _port: LineEdit
var _type_into: LineEdit       # the box the keypad types into (the last one in focus)
var _recent_row: HBoxContainer
var _join_status: Label
var _notice_title: Label
var _notice_text: Label


func _ready() -> void:
	layer = 2
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.make()
	add_child(_root)
	_build_front()
	_build_practice()
	_build_lobby()
	_build_settings()
	_build_developer()
	_build_pause()
	_build_over()
	_build_join()
	_build_notice()
	for k in _screens:
		(_screens[k] as Control).visible = false


# --- showing ---

func show_screen(name: String) -> void:
	if name == "settings" and not screen in ["settings", "developer"]:
		_from = screen if screen != "" else "pause"
	screen = name
	for k in _screens:
		(_screens[k] as Control).visible = k == name
	if name in ["settings", "developer"]:
		_refresh_settings()
	elif name == "practice":
		_practice_dev.text = _dev_line()
		_drill_row.show_value(Settings.text_of("drill"), -1.0)
		_show_practice_hand()
	elif name == "join":
		_refresh_join()
	var f: Control = _first.get(name)
	if f != null and f.is_inside_tree():
		f.grab_focus()
		if f is LineEdit:
			(f as LineEdit).edit()   # type straight away
	elif _root.is_inside_tree():
		var owner := get_viewport().gui_get_focus_owner()
		if owner != null:
			owner.release_focus()


## Esc / B. Returns false when this screen has nowhere to go back to (Game decides).
func back() -> bool:
	match screen:
		"settings":
			show_screen(_from)
			return true
		"developer":
			show_screen("settings")
			return true
		"practice":
			show_screen("front")
			return true
		"join":
			game.net.stop()   # stop trying to connect
			show_screen("front")
			return true
		"notice":
			show_screen("front")
			return true
	return false


## A button, by its id (the buttons call this; tools can too).
func press(id: String) -> void:
	if game != null:
		game.swallow()
	Audio.ui("back" if id in ["back", "settings_back", "dev_back", "leave", "over_menu", "lobby_back", "join_back"] else "select")
	match id:
		"play":
			game.enter_lobby()
		"host":
			game.host_game()
		"join":
			show_screen("join")
		"join_connect":
			game.join_game(_addr.text, int(_port.text) if _port.text.strip_edges().is_valid_int() else -1)
			_refresh_join()
		"join_back":
			back()
		"notice_ok":
			show_screen("front")
		"over_teams":
			game.enter_lobby()
		"practice":
			show_screen("practice")
		"settings", "settings_p":
			show_screen("settings")
		"quit":
			game.quit_game()
		"back", "settings_back", "dev_back":
			back()
		"settings_dev":
			show_screen("developer")
		"settings_reset":
			Settings.reset()
			game.apply_settings()
			Settings.apply_display()
			game.setting_changed("arena")   # #51: the castle back up behind the menus (a match on keeps its arena)
			_refresh_settings()
		"resume":
			game.resume()
		"leave", "over_menu", "lobby_back":
			game.enter_menu()
		"rematch":
			game.rematch()
		"lobby_start":
			game.lobby_start(last_dev)
		"lobby_arena":
			game.step_arena()
		_:
			if id.begins_with("lobbybot"):
				# #200: a BOT card's arrows, "lobbybot<slot>_prev" / "_next": that card's bot (team, place)
				var i := int(id.substr(8).get_slice("_", 0))
				if i >= 0 and i < _slots.size() and int(_slots[i].get("bot", -1)) >= 0:
					game.step_bot(i / 4, int(_slots[i].bot), 1 if id.ends_with("_next") else -1)
			elif id.begins_with("faction") and id.length() > 8:
				# #114: a side's faction picker's arrows, "faction0_prev" ... "faction1_next"
				game.step_faction(int(id.substr(7, 1)), 1 if id.ends_with("_next") else -1)
			elif id.begins_with("practice_"):
				game.start_practice(last_dev, id.substr(9))
			elif id.begins_with("key_"):
				_keypad(id.substr(4))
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
	var slots := []
	for s in _slots:
		if not (s.panel as PanelContainer).visible:
			continue   # (#103: the 4th card of a side with nobody in goal)
		var key := ""
		for cap in (s.key as HBoxContainer).get_children():
			key += ((cap as Control).get_child(0) as Label).text
		slots.append({"who": (s.who as Label).text, "dev": (s.dev as Label).text, "name": (s.name as Label).text,
				"sub": (s.sub as Label).text, "line": (s.line as Label).text, "step": (s.step as Label).text,
				"hand": (s.hand as Label).text if (s.hand as Label).visible else "", "key": key,
				"arrows": (s.arrows as Control).visible, "bot": int(s.get("bot", -1))})   # (#200)
	var marks := {}   # join screen button id -> the tags on it
	for i in _lobby_marks.size():
		var tags := []
		for l in _lobby_marks[i].get_children():
			tags.append((l as Label).text)
		marks[LOBBY_BUTTONS[i]] = tags
	for t in _faction_marks.size():
		var tags := []
		for l in _faction_marks[t].get_children():
			tags.append((l as Label).text)
		marks["faction%d" % t] = tags   # #114: the people on each side's faction picker
	return {"screen": screen, "focus": focus, "from": _from, "slots": slots, "marks": marks, "hint": _lobby_hint.text,
			"practice_hand": _hand_row.value_text(), "practice_text": _practice_text.text,
			"factions": [_faction_heads[0].text, _faction_heads[1].text], "over": _over_title.text,
			"over_score": _over_score.text, "online": _online.duplicate(),
			"online_line": _lobby_online.text if _lobby_online.visible else "", "join_status": _join_status.text,
			"notice": _notice_text.text, "buttons": {"lobby_start": (_buttons["lobby_start"] as Button).visible,
			"lobby_back": (_buttons["lobby_back"] as Button).text,
			"lobby_arena": (_buttons["lobby_arena"] as Button).text, "rematch": (_buttons["rematch"] as Button).visible,
			"over_teams": (_buttons["over_teams"] as Button).visible, "over_menu": (_buttons["over_menu"] as Button).text,
			"leave": (_buttons["leave"] as Button).text}}


## Who is using the menus: the last device that pressed something (it's the one that plays practice).
func _input(e: InputEvent) -> void:
	if screen == "":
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

func _build_front() -> void:
	# #219 (the owner's pick of the mock-ups, docs/ui/concepts/front_oak.jpg): a dark column down the left with the
	# title on an icy beam and the menu's planks, the arena left in view on the right.
	var v := _screen("front", 0.12)
	var c := v.get_parent() as Control
	var strip := ColorRect.new()
	strip.color = UiTheme.SPRUCE
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.anchor_left = 0.035
	strip.anchor_right = 0.375
	strip.anchor_top = 0.0
	strip.anchor_bottom = 1.0
	c.get_parent().add_child(strip)
	c.get_parent().move_child(strip, c.get_index())
	c.anchor_left = 0.0
	c.anchor_right = 0.41
	var beam := PanelContainer.new()
	beam.theme_type_variation = "Beam"
	beam.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := _title("FROSTBREAK", "Title")
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_color_override("font_color", UiTheme.CARVED)
	title.add_theme_color_override("font_outline_color", Color(0.93, 0.78, 0.55, 0.55))
	title.add_theme_constant_override("outline_size", 5)
	beam.add_child(title)
	v.add_child(beam)
	var sp := PanelContainer.new()
	sp.theme_type_variation = "Plank"
	sp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub := _title("3v3 arcade fantasy hockey", "H2")
	sub.add_theme_color_override("font_color", UiTheme.WOOD_TEXT)
	sub.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02, 0.85))
	sub.add_theme_constant_override("outline_size", 6)
	sp.add_child(sub)
	v.add_child(sp)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	v.add_child(gap)
	var col := UiTheme.vbox(12)
	# The in-game updater's UPDATE (scripts/view/update_button.gd): shows only in a release build with news.
	var upd := UpdateButton.new()
	upd.button.focus_entered.connect(_front_focus.bind("update"))
	col.add_child(upd)
	for it in [["play", "PLAY"], ["practice", "PRACTICE"], ["online", ""], ["settings", "SETTINGS"], ["quit", "QUIT"]]:
		if it[0] == "online":
			# Online play: Host and Join side by side, together as wide as a button.
			var row := UiTheme.hbox(10)
			row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			for o in [["host", "HOST"], ["join", "JOIN"]]:
				var ob := _button(o[0], o[1], 185)
				ob.focus_entered.connect(_front_focus.bind(o[0]))
				row.add_child(ob)
			var lb: Button = _buttons["host"]
			var rb: Button = _buttons["join"]
			lb.focus_neighbor_right = lb.get_path_to(rb)
			lb.focus_neighbor_left = lb.get_path_to(lb)
			rb.focus_neighbor_left = rb.get_path_to(lb)
			rb.focus_neighbor_right = rb.get_path_to(rb)
			col.add_child(row)
			continue
		var b := _button(it[0], it[1])
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.focus_entered.connect(_front_focus.bind(it[0]))
		col.add_child(b)
	_front_text = _title(UiText.MENU_TEXT.play, "Dim")
	_front_text.custom_minimum_size = Vector2(500, 0)
	_front_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_front_text.add_theme_color_override("font_color", UiTheme.WOOD_TEXT)
	col.add_child(_front_text)
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(col)
	_first["front"] = _buttons["play"]
	_footer("front", [["Move", "W S", "D-pad"], ["Select", "Enter", "A"], ["Full screen", "F11", ""]])


func _front_focus(id: String) -> void:
	_front_text.text = UiText.MENU_TEXT.get(id, "")


# --- practice: pick a class ---

func _build_practice() -> void:
	var v := _screen("practice")
	var inner := UiTheme.vbox(14)
	inner.add_child(_title("PRACTICE"))
	inner.add_child(_title("Alone on the ice with the goalies. No clock. Pick a drill and your skater.", "Dim"))
	_drill_row = UiOption.new("Drill", "drill", 640)
	_drill_row.set_meta("id", "set_drill")
	_drill_row.stepped.connect(_drill_step)
	_drill_row.focus_entered.connect(func() -> void: _practice_text.text = _drill_line())
	inner.add_child(_centered(_drill_row))
	# #44: the side this person shoots from (as on the join screen; X / H switch it from anywhere here).
	_hand_row = UiOption.new("Shoots", "hand", 640)
	_hand_row.set_meta("id", "set_hand")
	_hand_row.stepped.connect(func(_dir: int) -> void: switch_practice_hand())
	_hand_row.focus_entered.connect(func() -> void: _practice_text.text = _hand_line())
	inner.add_child(_centered(_hand_row))
	# The class cards in rows of CARD_COLS (#151, Sean: "The options for classes are running off the edge of the visible
	# screen": seven cards in one row were 2140 px on the 1600 px canvas).
	var row := GridContainer.new()
	row.columns = CARD_COLS
	row.add_theme_constant_override("h_separation", 18)
	row.add_theme_constant_override("v_separation", 14)
	for role in UiText.ROLE_ORDER:
		row.add_child(_class_card(role))
	inner.add_child(_centered(row))
	# Left / right walk the cards (on to the next row at a row's end) and stop at the ends; up / down move a row; left
	# alone, Godot picked the wide rows above (#45, the owner: "I cannot press left or right on the D pad to select
	# which class I want to pick").
	var cards := row.get_children()
	for i in cards.size():
		var card: Control = cards[i]
		card.focus_neighbor_top = card.get_path_to(_hand_row if i < CARD_COLS else cards[i - CARD_COLS])
		if i + CARD_COLS < cards.size():
			card.focus_neighbor_bottom = card.get_path_to(cards[i + CARD_COLS])
		card.focus_neighbor_left = card.get_path_to(cards[maxi(i - 1, 0)])
		card.focus_neighbor_right = card.get_path_to(cards[mini(i + 1, cards.size() - 1)])
	_practice_text = _title("", "Dim")
	_practice_text.custom_minimum_size = Vector2(900, 30)
	inner.add_child(_practice_text)
	_practice_dev = _title("", "Small")
	inner.add_child(_practice_dev)
	inner.add_child(_centered(_button("back", "BACK", 260)))
	v.add_child(_panel(inner))
	_first["practice"] = _buttons["practice_medium"]
	_drill_row.focus_neighbor_bottom = _drill_row.get_path_to(_hand_row)
	_hand_row.focus_neighbor_top = _hand_row.get_path_to(_drill_row)
	_hand_row.focus_neighbor_bottom = _hand_row.get_path_to(_buttons["practice_medium"])
	_footer("practice", [["Move", "A D", "D-pad"], ["Skate out", "Enter", "A"], ["Left / right hand", "H", "X"],
			["Back", "Esc", "B"]])


func _drill_line() -> String:
	return Settings.DRILL_TEXT[clampi(int(Settings.val("drill")) - 1, 0, Settings.DRILL_TEXT.size() - 1)]


## The side the practice player shoots from: their pick, else the usual side of the class card last in focus.
func _practice_hand() -> float:
	var h := Settings.hand(last_dev)
	return h if h != 0.0 else Match.usual_hand(maxi(UiText.ROLE_ORDER.find(_practice_role), 0))


func _show_practice_hand() -> void:
	if _hand_row != null:
		_hand_row.show_value("Right" if _practice_hand() > 0.0 else "Left", -1.0)


func _hand_line() -> String:
	if Settings.hand(last_dev) == 0.0:
		return "Not picked yet: each class its usual side, Bruiser and Dangler right, Sniper left."
	return "You shoot %s with every class, kept for next time. X / H switches." % \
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
	_practice_text.text = _hand_line()


func _drill_step(dir: int) -> void:
	Audio.ui("move")
	Settings.change("drill", Settings.stepped("drill", dir))
	_drill_row.show_value(Settings.text_of("drill"), -1.0)
	_practice_text.text = _drill_line()


## A class as a big button: its name, its weight, what it's good at.
func _class_card(role: String) -> Button:
	var b := _button("practice_" + role, "", 290)
	b.custom_minimum_size.y = 112   # 128 in one row; two rows since #151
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
	v.add_child(w)
	b.focus_entered.connect(func() -> void:
		_practice_text.text = String(info.line)
		_practice_role = role
		_show_practice_hand())
	return b


# --- the join screen ---

func _build_lobby() -> void:
	var v := _screen("lobby", 0.74)
	v.add_child(_title("JOIN THE MATCH"))
	# Online play: where to reach the host (hosting) or who this PC joined, and a line under it.
	_lobby_online = _title("", "Head")
	_lobby_online.add_theme_font_size_override("font_size", UiTheme.F_BODY)
	_lobby_online.add_theme_color_override("font_color", UiTheme.GOLD)
	_lobby_online.visible = false
	v.add_child(_lobby_online)
	_lobby_online_sub = _title("", "Small")
	_lobby_online_sub.visible = false
	v.add_child(_lobby_online_sub)
	_lobby_hint = _title("", "Dim")
	v.add_child(_lobby_hint)
	var cols := UiTheme.hbox(26)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(cols)
	for team in 2:
		var col := UiTheme.vbox(10)
		# #114: the side's faction is a picker, "<  REALM  >": the arrows step it with the mouse (Game.step_faction); a
		# person's cursor goes up from their card onto it (its tags show beside the name) and steps it with left / right.
		var pick := UiTheme.hbox(8)
		pick.alignment = BoxContainer.ALIGNMENT_CENTER
		pick.add_child(_button("faction%d_prev" % team, "<", 56, false))
		var head := _title("", "H1")
		head.add_theme_color_override("font_color", UiTheme.team(team))
		head.add_theme_font_size_override("font_size", 40)
		head.custom_minimum_size.x = 330
		_faction_heads.append(head)
		pick.add_child(head)
		pick.add_child(_button("faction%d_next" % team, ">", 56, false))
		var fm := UiTheme.hbox(8)
		fm.custom_minimum_size.x = 96
		fm.alignment = BoxContainer.ALIGNMENT_BEGIN
		_faction_marks.append(fm)
		var lead := Control.new()   # (as wide as the tags on the right: the name stays over the middle of the cards)
		lead.custom_minimum_size.x = 96
		pick.add_child(fm)
		pick.add_child(lead)
		pick.move_child(lead, 0)
		for b in [_buttons["faction%d_prev" % team], _buttons["faction%d_next" % team]]:
			(b as Button).custom_minimum_size.y = 52
		col.add_child(pick)
		for slot in 4:
			col.add_child(_slot_card())   # (#103: the 4th only with a person in goal)
		cols.add_child(col)
		if team == 0:
			var vs := _title("vs", "H2")
			vs.add_theme_color_override("font_color", UiTheme.GOLD)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cols.add_child(vs)
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	for it in [["lobby_start", "START", 300], ["lobby_arena", "ARENA: CASTLE", 300], ["lobby_back", "BACK", 240]]:
		var col := UiTheme.vbox(4)
		col.add_child(_button(it[0], it[1], it[2], false))
		var marks := UiTheme.hbox(10)
		marks.alignment = BoxContainer.ALIGNMENT_CENTER
		marks.custom_minimum_size.y = 32   # kept when empty: the row doesn't jump as cursors come and go
		col.add_child(marks)
		_lobby_marks.append(marks)
		btns.add_child(col)
	v.add_child(btns)
	# #114: A joins and confirms each step; left / right pick the team, then the class (or step a faction or walk the
	# buttons); up from a card is the side's faction, down from a ready card the buttons; B a step back.
	# #200: the BOT cards are up from the buttons (left / right their class, Q / E or LB / RB the other side's).
	_footer("lobby", [["Join / OK", "Space", "A"], ["Team, class", "A D", "D-pad"], ["Faction, buttons, bots", "W S",
			"D-pad"], ["Bots' side", "Q E", "LB RB"], ["Hand", "H", "X"], ["Start", "Enter", "Start"],
			["Back", "Esc", "B"]])


func _slot_card() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	p.custom_minimum_size = Vector2(660, 104)
	var h := UiTheme.hbox(14)
	p.add_child(h)
	var left := UiTheme.vbox(0)
	left.custom_minimum_size.x = 186
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var nm := UiTheme.label("", "H2")
	left.add_child(nm)
	var sub := UiTheme.label("", "Small")
	sub.add_theme_color_override("font_color", UiTheme.GOLD)
	left.add_child(sub)
	# #114: where the card's person is: "< TEAM >", "< CLASS 2/3 >" or "READY" ("" on a bot's card)
	var step := UiTheme.label("", "Head", UiTheme.FROST)
	step.add_theme_font_size_override("font_size", UiTheme.F_SMALL)
	left.add_child(step)
	h.add_child(left)
	var line := UiTheme.label("", "Small")
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(line)
	var right := UiTheme.vbox(0)
	right.custom_minimum_size.x = 156
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	var who := UiTheme.label("BOT", "H2")
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(who)
	var dev := UiTheme.label("", "Small")
	dev.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(dev)
	# #44: a person's hand, "Shoots: RIGHT" / "Shoots: LEFT", after the button that switches it (H, X).
	var hand_row := UiTheme.hbox(6)
	hand_row.alignment = BoxContainer.ALIGNMENT_END
	var key := UiTheme.hbox(4)
	hand_row.add_child(key)
	var hand := UiTheme.label("", "Head", UiTheme.TEXT)
	hand.add_theme_font_size_override("font_size", UiTheme.F_SMALL + 2)
	hand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hand_row.add_child(hand)
	# #200: a BOT card's class arrows (the mouse; a person's cursor steps it with left / right).
	var arrows := UiTheme.hbox(6)
	var n := _slots.size()
	for d in ["prev", "next"]:
		var b := _button("lobbybot%d_%s" % [n, d], "<" if d == "prev" else ">", 44, false)
		b.custom_minimum_size.y = 32
		b.add_theme_font_size_override("font_size", UiTheme.F_SMALL)
		arrows.add_child(b)
	arrows.visible = false
	hand_row.add_child(arrows)
	right.add_child(hand_row)
	h.add_child(right)
	_slots.append({"panel": p, "name": nm, "sub": sub, "step": step, "line": line, "who": who, "dev": dev, "hand": hand,
			"key": key, "arrows": arrows, "bot": -1})
	return p


## rows: eight dictionaries, each side's four cards top down (its people first, a person in goal too, #103, then its
## bots; "hidden": the 4th when nobody is in goal) {role, tag ("" for a bot), device, here (the person's cursor is on
## this card, not on the button row or the faction picker), step (#114: "team", "class" or "ready"), hand (+1 shoots right, -1 left), key (the button that switches it: "H", "X" or ""),
## bot (#200: a BOT card's place, -1 a person's), cursors (#200: the people whose cursor is on this BOT card, [{tag, team}])};
## factions: [team 0's, team 1's]; marks: per button (START, ARENA, BACK) the people whose cursor is on it, [{tag,
## team}]; picker_marks: the same per side's faction picker (#114).
func update_lobby(rows: Array, factions: Array, pads: int, marks: Array = [], picker_marks: Array = []) -> void:
	var people := 0
	var steps := {}   # step -> how many people are on it (the hint line)
	var on_bots := 0   # #200: people whose cursor is on a BOT card
	for t in 2:
		_faction_heads[t].text = UiText.faction_name(String(factions[t]))
		var row := _faction_marks[t]
		for old in row.get_children():
			row.remove_child(old)
			old.queue_free()
		for mk in (picker_marks[t] if t < picker_marks.size() else []):
			var l := UiTheme.label(String(mk.tag), "Head", UiTheme.team(int(mk.team)))
			l.add_theme_font_size_override("font_size", UiTheme.F_BODY + 2)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(l)
	for i in mini(rows.size(), _slots.size()):
		var r: Dictionary = rows[i]
		var s: Dictionary = _slots[i]
		var team := i / 4
		var panel := s.panel as PanelContainer
		panel.visible = not bool(r.get("hidden", false))   # (#103: the 4th card, a person in goal)
		s["bot"] = int(r.get("bot", -1)) if panel.visible and r.tag == "" else -1
		(s.arrows as Control).visible = panel.visible and r.tag == "" and int(s.bot) >= 0
		if not panel.visible:
			continue
		var on: bool = r.tag != ""
		people += int(on)
		var role := String(r.role)
		(s.name as Label).text = UiText.class_name_of(role)
		(s.sub as Label).text = "%s  -  %s" % [UiText.class_info(role).weight, UiText.look_name(String(factions[team]), role)]
		(s.line as Label).text = String(UiText.class_info(role).line)
		(s.who as Label).text = r.tag if on else "BOT"
		panel.custom_minimum_size.y = 84 if role == "goalie" else 104   # (#103: four cards still fit the smallest window)
		(s.who as Label).add_theme_color_override("font_color", UiTheme.team(team) if on else Color(UiTheme.DIM, 0.6))
		(s.dev as Label).text = r.device if on else ""
		var cursors: Array = r.get("cursors", []) if not on else []   # #200: people's cursors on this BOT card
		on_bots += cursors.size()
		# #114: the step the person is on. Team and class are walked with left / right (the arrows); the class shows
		# where it is in the class list (Skater.ROLES, so a new class needs nothing here).
		var step := String(r.get("step", "")) if on else ""
		if on:
			steps[step] = int(steps.get(step, 0)) + 1
		var classes := UiText.picks()   # (the goalie after the classes, #103)
		(s.step as Label).text = {"team": "<  TEAM  >   A: OK", "class": "<  CLASS %d/%d  >   A: OK" % [classes.find(role) + 1,
				classes.size()], "ready": "READY"}.get(step, "")
		(s.step as Label).add_theme_color_override("font_color", UiTheme.GOLD if step == "ready" else UiTheme.FROST)
		if not cursors.is_empty():
			# #200: someone is picking this bot's class: where it is in the class list, and whose cursor it is.
			var bot_list := UiText.classes()
			(s.step as Label).text = "<  CLASS %d/%d  >" % [bot_list.find(role) + 1, bot_list.size()]
			var tags := PackedStringArray()
			for c in cursors:
				tags.append(String(c.tag))
			(s.dev as Label).text = " ".join(tags)
			(s.dev as Label).add_theme_color_override("font_color", UiTheme.team(int(cursors[0].team)))
		else:
			(s.dev as Label).remove_theme_color_override("font_color")
		# #44: a person's hand and the button that switches it (a bot's card leaves it out).
		var hand_l := s.hand as Label
		hand_l.visible = on and role != "goalie"
		hand_l.text = "Shoots: %s" % ("LEFT" if float(r.get("hand", 1.0)) < 0.0 else "RIGHT")
		var key := s.key as HBoxContainer
		var k := String(r.get("key", "")) if on and role != "goalie" else ""
		if String(key.get_meta("k", "")) != k:
			key.set_meta("k", k)
			for old in key.get_children():
				key.remove_child(old)
				old.queue_free()
			if k != "":
				key.add_child(UiTheme.keycap(k, k == "X"))
		var p := s.panel as PanelContainer
		if not cursors.is_empty():
			# #200: a BOT card under a person's cursor: a bright edge in their team's colour (gold for both teams').
			var cc: Color = UiTheme.team_3d(int(cursors[0].team))
			for c in cursors:
				if int(c.team) != int(cursors[0].team):
					cc = UiTheme.GOLD
			p.add_theme_stylebox_override("panel", _tinted_card(cc, true))
		elif on:
			# The card's owner: a bright edge while their cursor is on it, a faint one while it's on the buttons or the
			# faction picker.
			var c := UiTheme.team_3d(team)
			var here: bool = r.get("here", true)
			p.add_theme_stylebox_override("panel", _tinted_card(c, here))
		else:
			p.remove_theme_stylebox_override("panel")
	for i in _lobby_marks.size():
		var on_it: Array = marks[i] if i < marks.size() else []
		_mark_button(i, on_it)
	var pad_text := "no gamepad connected" if pads == 0 else ("1 gamepad connected" if pads == 1 else "%d gamepads connected" % pads)
	# #114: the hint follows the people's steps: the first one anyone is still on.
	var how := "Left / right: your team, then your class; A / Space after each.   Then down to START.   B: a step back."
	if on_bots > 0:
		how = "On a BOT card: left / right its class, up / down the next, LB / RB (Q / E) the other side.   B: your card."
	elif steps.has("team"):
		how = "Left / right: pick your team, then A / Space.   B: a step back."
	elif steps.has("class"):
		how = "Left / right: pick your class, then A / Space.   B: a step back."
	elif people > 0:
		how = "Down to START and Space / A.   Up: your faction; up from the buttons: the BOT cards."
	if String(_online.get("role", "")) == "client":
		_lobby_hint.text = ("Space / A to join.   " if people == 0 else "") + how.replace("Down to START and Space / A.",
				"The host starts.") + "   (%s)" % pad_text
	elif people == 0:
		_lobby_hint.text = "Press Space (keyboard + mouse) or A (gamepad) to join. Bots fill the rest: < > on a BOT card picks its class.   (%s)" % pad_text
	else:
		_lobby_hint.text = "%d playing.   %s   (%s)" % [people, how, pad_text]


## The join screen's ARENA button (#51): arena `a` (Settings "arena": 1 Castle, 2 Tavern, 3 Elven). A client's shows the host's
## and can't be pressed (like its START: the host decides).
func update_arena(a: int, client: bool) -> void:
	var b := _buttons["lobby_arena"] as Button
	b.text = "ARENA: %s" % String(Settings.ARENA_NAMES[clampi(a - 1, 0, Settings.ARENA_NAMES.size() - 1)]).to_upper()
	b.disabled = client


## The join screen button `i` (START, ARENA, BACK) with these people's cursors on it, [{tag, team}]: its
## edge in their team's colour (gold when both teams' are on it) and their tags under it.
func _mark_button(i: int, on_it: Array) -> void:
	var row := _lobby_marks[i]
	for old in row.get_children():
		row.remove_child(old)
		old.queue_free()
	var b := _buttons[LOBBY_BUTTONS[i]] as Button
	if on_it.is_empty():
		for st in ["normal", "hover"]:
			b.remove_theme_stylebox_override(st)
		b.remove_theme_color_override("font_color")
		return
	var teams := {}
	for m in on_it:
		teams[int(m.team)] = true
		var l := UiTheme.label(String(m.tag), "Head", UiTheme.team(int(m.team)))
		l.add_theme_font_size_override("font_size", UiTheme.F_BODY + 2)   # readable from the couch
		row.add_child(l)
	var c: Color = UiTheme.team_3d(int(on_it[0].team)) if teams.size() == 1 else UiTheme.GOLD
	# #222: the lit plank, tinted toward the cursor's team colour.
	var box: StyleBox = UiTheme.wood("plank_lit", [80, 30, 80, 24], [26, 10, 26, 10], Color(c.lerp(Color.WHITE, 0.45), 1.0))
	if box == null:
		box = UiTheme.box(Color(c.r * 0.2, c.g * 0.2, c.b * 0.2 + 0.05, 0.97), c, 3)
	for st in ["normal", "hover"]:
		b.add_theme_stylebox_override(st, box)
	b.add_theme_color_override("font_color", Color.WHITE)


## A join-screen card in a person's team colour (#222): the oak card frame shaded toward it, stronger while their
## cursor is on it; the flat box of before if the picture is missing.
func _tinted_card(c: Color, here: bool) -> StyleBox:
	var sb := UiTheme.card_box(c.lerp(Color.WHITE, 0.35 if here else 0.65))
	if sb != null:
		return sb
	return UiTheme.box(Color(c.r * 0.16, c.g * 0.16, c.b * 0.16 + 0.04, 0.96), c if here else Color(c, 0.4), 3 if here else 2, 8, 14)


# --- settings ---

func _build_settings() -> void:
	var v := _screen("settings", 0.7)
	var inner := UiTheme.vbox(4)   # (#51: 8 before the Arena row; 4 keeps the panel inside the smallest window)
	inner.add_child(_title("SETTINGS"))
	inner.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.5), 460))
	var order: Array[Control] = []
	for it in Settings.ORDER:
		var o := _setting_row(inner, it)
		o.custom_minimum_size.y = 40   # (#109: 54 until the Puck cam on L3 row; #185: 48 until the Ice row; #246: 44 until
		                               # the Voices volume row, 13 rows fit)
		order.append(o)
	inner.add_child(_title("Saved as you change them.   F11 or Alt+Enter switches full screen at any time.", "Small"))
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_child(_button("settings_reset", "DEFAULTS", 220))
	btns.add_child(_button("settings_dev", "DEVELOPER", 220))   # #33: its own page (the panel is full)
	btns.add_child(_button("settings_back", "BACK", 220))
	inner.add_child(btns)
	v.add_child(_panel(inner))
	for id in ["settings_reset", "settings_dev", "settings_back"]:
		var bt: Button = _buttons[id]
		bt.focus_neighbor_top = bt.get_path_to(order[-1])
	order[-1].focus_neighbor_bottom = order[-1].get_path_to(_buttons["settings_back"])
	_first["settings"] = _setting_rows["display"]
	_footer("settings", [["Move", "W S", "D-pad"], ["Change", "A D", "D-pad"], ["Back", "Esc", "B"]])


func _setting_row(inner: Control, it: Array) -> UiOption:
	var o := UiOption.new(it[1], it[0], 640)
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
	var inner := UiTheme.vbox(8)
	inner.add_child(_title("DEVELOPER"))
	inner.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.5), 460))
	inner.add_child(_title("Ways of playing being tried out. Saved as you change them.", "Small"))
	var order: Array[Control] = []
	for it in Settings.DEVELOPER:
		order.append(_setting_row(inner, it))
	_shot_mode_text = _title("", "Dim")
	_shot_mode_text.custom_minimum_size.x = 640
	_shot_mode_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(_shot_mode_text)
	var rules := _title(Settings.RULES_TEXT, "Dim")   # #107: what the Icing and Offside rows do
	rules.custom_minimum_size.x = 640
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(rules)
	var dev := _title(Settings.DEV_TEXT, "Dim")   # #169: what the Developer overlays row does
	dev.custom_minimum_size.x = 640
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
	for k in _setting_rows:
		(_setting_rows[k] as UiOption).show_value(Settings.text_of(k), Settings.fraction(k))
	var mode := clampi(int(Settings.val("shot_mode")) - 1, 0, Settings.SHOT_MODE_TEXT.size() - 1)
	_shot_mode_text.text = Settings.SHOT_MODE_TEXT[mode]
	_refresh_cam_pad()


func _setting_step(dir: int, key: String) -> void:
	Audio.ui("move")
	if Settings.change(key, Settings.stepped(key, dir)):
		game.setting_changed(key)
	_refresh_settings()


# --- pause and the final score ---

func _build_pause() -> void:
	var v := _screen("pause", 0.55)
	var cols := UiTheme.hbox(28)
	var inner := UiTheme.vbox(12)
	inner.add_child(_title("PAUSED"))
	inner.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.5), 300))
	for it in [["resume", "RESUME"], ["settings_p", "SETTINGS"], ["leave", "QUIT TO MENU"]]:
		inner.add_child(_button(it[0], it[1], 340))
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


## The controls, keyboard + mouse and gamepad side by side (UiText.CONTROLS; a goalie's, #103, set_goalie_controls).
func _controls_card() -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 8)
	p.add_child(g)
	_controls_grid = g
	_fill_controls(false)
	return p


## The pause card's controls: a skater's, or a goalie's for a person in goal (#103; Game calls it as a match starts).
func set_goalie_controls(goalie: bool) -> void:
	if _controls_grid != null and goalie != _controls_goalie:
		_fill_controls(goalie)


func _fill_controls(goalie: bool) -> void:
	_controls_goalie = goalie
	var g := _controls_grid
	_cam_pad_cell = null   # (#109's row; a goalie's card has none)
	for c in g.get_children():
		g.remove_child(c)
		c.queue_free()
	for head in ["GOALIE CONTROLS" if goalie else "CONTROLS", "KEYBOARD + MOUSE", "GAMEPAD"]:
		g.add_child(UiTheme.label(head, "Head"))
	for row in (UiText.GOALIE_CONTROLS if goalie else UiText.CONTROLS):
		var what := UiTheme.label(row[0], "", UiTheme.TEXT)
		what.add_theme_font_size_override("font_size", UiTheme.F_SMALL + 1)
		g.add_child(what)
		g.add_child(UiTheme.keycaps(row[1]))
		var pad := UiTheme.keycaps(row[2], true)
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
	var keys := UiText.pad_keys(UiText.control("Puck cam"))
	if keys == "":
		_cam_pad_cell.add_child(UiTheme.label(UiText.PAD_OFF, "Dim"))
	else:
		for part in keys.split("|", false):
			_cam_pad_cell.add_child(UiTheme.keycap(part, true))


func _build_over() -> void:
	var v := _screen("over", 0.55)
	var inner := UiTheme.vbox(10)
	inner.custom_minimum_size.x = 560
	_over_title = _title("", "H1")
	_over_title.add_theme_font_size_override("font_size", 64)
	inner.add_child(_over_title)
	inner.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.5), 360))
	_over_score = _title("", "Title")
	_over_score.add_theme_font_size_override("font_size", 92)
	inner.add_child(_over_score)
	_over_sub = _title("", "Dim")
	inner.add_child(_over_sub)
	for it in [["rematch", "REMATCH"], ["over_teams", "CHANGE TEAMS"], ["over_menu", "MENU"]]:
		inner.add_child(_centered(_button(it[0], it[1], 360)))
	(_buttons["over_teams"] as Button).visible = false   # hosting only (update_online)
	_over_note = _title("", "Small")
	_over_note.visible = false
	inner.add_child(_over_note)
	v.add_child(_panel(inner))
	_first["over"] = _buttons["rematch"]
	_footer("over", [["Rematch", "Enter", "Start"], ["Select", "Space", "A"], ["Menu", "Esc", "B"]])


func show_end(title: String, color: Color, score: String, sub: String) -> void:
	_over_title.text = title
	_over_title.add_theme_color_override("font_color", color)
	_over_score.text = score
	_over_sub.text = sub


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
	_lobby_online.visible = on
	_lobby_online_sub.visible = on
	_lobby_online.text = String(info.get("line", ""))
	_lobby_online_sub.text = String(info.get("sub", ""))
	var start := _buttons["lobby_start"] as Button
	start.disabled = client
	start.text = "HOST STARTS" if client else "START"
	(_buttons["lobby_back"] as Button).text = "STOP HOSTING" if role == "host" else "BACK"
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
	inner.add_child(_title("JOIN AN ONLINE GAME"))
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
	btns.add_child(_button("join_connect", "CONNECT", 300))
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
	if s == "":
		s = "Over the internet both of you need Tailscale (free), or the host forwards UDP port %d: see the README." \
				% int(Settings.val("net_port"))
	_join_status.text = s
	_join_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45) if bad else UiTheme.DIM)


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
	if screen == "join" and _join_status != null:
		_show_join_status()


func _build_notice() -> void:
	var v := _screen("notice", 0.7)
	var inner := UiTheme.vbox(14)
	_notice_title = _title("", "H1")
	inner.add_child(_notice_title)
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
