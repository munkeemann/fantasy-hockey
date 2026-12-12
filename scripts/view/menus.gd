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
## the mouse, and with each person's own cursor: down past their card, Game moves it onto the button row and presses
## the button on A / Space; update_lobby draws whose cursor is on which button (a border in the team's colour, the
## tags under it).
##
## For tools: show_screen(name), press(id), state().

const SCREENS := ["front", "practice", "lobby", "settings", "pause", "over"]
const LOBBY_BUTTONS := ["lobby_start", "lobby_swap", "lobby_back"]   # the join screen's button row, left to right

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
var _setting_rows := {}        # key -> UiOption
var _slots: Array[Dictionary] = []   # join screen, team-then-slot order: {panel, name, sub, line, who, dev}
var _faction_heads: Array[Label] = []
var _lobby_hint: Label
var _lobby_marks: Array[HBoxContainer] = []   # under each join screen button: the tags of the people whose cursor is on it
var _over_title: Label
var _over_score: Label
var _over_sub: Label
var _footers := {}             # screen name -> its prompts along the bottom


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
	_build_pause()
	_build_over()
	for k in _screens:
		(_screens[k] as Control).visible = false


# --- showing ---

func show_screen(name: String) -> void:
	if name == "settings" and screen != "settings":
		_from = screen if screen != "" else "pause"
	screen = name
	for k in _screens:
		(_screens[k] as Control).visible = k == name
	if name == "settings":
		_refresh_settings()
	elif name == "practice":
		_practice_dev.text = _dev_line()
	var f: Control = _first.get(name)
	if f != null and f.is_inside_tree():
		f.grab_focus()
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
		"practice":
			show_screen("front")
			return true
	return false


## A button, by its id (the buttons call this; tools can too).
func press(id: String) -> void:
	if game != null:
		game.swallow()
	Audio.ui("back" if id in ["back", "settings_back", "leave", "over_menu", "lobby_back"] else "select")
	match id:
		"play":
			game.enter_lobby()
		"practice":
			show_screen("practice")
		"settings", "settings_p":
			show_screen("settings")
		"quit":
			game.quit_game()
		"back", "settings_back":
			back()
		"settings_reset":
			Settings.reset()
			game.apply_settings()
			Settings.apply_display()
			_refresh_settings()
		"resume":
			game.resume()
		"leave", "over_menu", "lobby_back":
			game.enter_menu()
		"rematch":
			game.rematch()
		"lobby_start":
			game.lobby_start(last_dev)
		"lobby_swap":
			game.swap_factions()
		_:
			if id.begins_with("practice_"):
				game.start_practice(last_dev, id.substr(9))


func state() -> Dictionary:
	var focus := ""
	if _root.is_inside_tree():
		var owner := get_viewport().gui_get_focus_owner()
		if owner != null:
			focus = String(owner.get_meta("id", owner.name))
	var slots := []
	for s in _slots:
		slots.append({"who": (s.who as Label).text, "dev": (s.dev as Label).text, "name": (s.name as Label).text})
	var marks := {}   # join screen button id -> the tags on it
	for i in _lobby_marks.size():
		var tags := []
		for l in _lobby_marks[i].get_children():
			tags.append((l as Label).text)
		marks[LOBBY_BUTTONS[i]] = tags
	return {"screen": screen, "focus": focus, "from": _from, "slots": slots, "marks": marks, "hint": _lobby_hint.text,
			"factions": [_faction_heads[0].text, _faction_heads[1].text], "over": _over_title.text,
			"over_score": _over_score.text}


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
	var v := _screen("front", 0.5)
	var title := _title("FROSTBREAK", "Title")
	v.add_child(title)
	v.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.7), 520))
	var sub := _title("3v3 arcade fantasy hockey", "H2")
	sub.add_theme_color_override("font_color", UiTheme.GOLD)
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	v.add_child(gap)
	var col := UiTheme.vbox(10)
	# The in-game updater's UPDATE (scripts/view/update_button.gd): shows only in a release build with news.
	var upd := UpdateButton.new()
	upd.button.focus_entered.connect(_front_focus.bind("update"))
	col.add_child(upd)
	for it in [["play", "PLAY"], ["practice", "PRACTICE"], ["settings", "SETTINGS"], ["quit", "QUIT"]]:
		var b := _button(it[0], it[1])
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.focus_entered.connect(_front_focus.bind(it[0]))
		col.add_child(b)
	_front_text = _title(UiText.MENU_TEXT.play, "Dim")
	_front_text.custom_minimum_size = Vector2(760, 0)
	col.add_child(_front_text)
	v.add_child(_panel(col))
	_first["front"] = _buttons["play"]
	_footer("front", [["Move", "W S", "D-pad"], ["Select", "Enter", "A"], ["Full screen", "F11", ""]])


func _front_focus(id: String) -> void:
	_front_text.text = UiText.MENU_TEXT.get(id, "")


# --- practice: pick a class ---

func _build_practice() -> void:
	var v := _screen("practice")
	var inner := UiTheme.vbox(14)
	inner.add_child(_title("PRACTICE"))
	inner.add_child(_title("Alone on the ice with the puck and both goalies. No clock. Pick your skater.", "Dim"))
	var row := UiTheme.hbox(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for role in UiText.ROLE_ORDER:
		row.add_child(_class_card(role))
	inner.add_child(row)
	_practice_text = _title("", "Dim")
	_practice_text.custom_minimum_size = Vector2(900, 30)
	inner.add_child(_practice_text)
	_practice_dev = _title("", "Small")
	inner.add_child(_practice_dev)
	inner.add_child(_centered(_button("back", "BACK", 260)))
	v.add_child(_panel(inner))
	_first["practice"] = _buttons["practice_medium"]
	_footer("practice", [["Move", "A D", "D-pad"], ["Skate out", "Enter", "A"], ["Back", "Esc", "B"]])


## A class as a big button: its name, its weight, what it's good at.
func _class_card(role: String) -> Button:
	var b := _button("practice_" + role, "", 290)
	b.custom_minimum_size.y = 128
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
	b.focus_entered.connect(func() -> void: _practice_text.text = String(info.line))
	return b


# --- the join screen ---

func _build_lobby() -> void:
	var v := _screen("lobby", 0.74)
	v.add_child(_title("JOIN THE MATCH"))
	_lobby_hint = _title("", "Dim")
	v.add_child(_lobby_hint)
	var cols := UiTheme.hbox(26)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(cols)
	for team in 2:
		var col := UiTheme.vbox(10)
		var head := _title("", "H1")
		head.add_theme_color_override("font_color", UiTheme.team(team))
		head.add_theme_font_size_override("font_size", 40)
		_faction_heads.append(head)
		col.add_child(head)
		for slot in 3:
			col.add_child(_slot_card())
		cols.add_child(col)
		if team == 0:
			var vs := _title("vs", "H2")
			vs.add_theme_color_override("font_color", UiTheme.GOLD)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cols.add_child(vs)
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	for it in [["lobby_start", "START", 300], ["lobby_swap", "SWAP FACTIONS", 300], ["lobby_back", "BACK", 240]]:
		var col := UiTheme.vbox(4)
		col.add_child(_button(it[0], it[1], it[2], false))
		var marks := UiTheme.hbox(10)
		marks.alignment = BoxContainer.ALIGNMENT_CENTER
		marks.custom_minimum_size.y = 32   # kept when empty: the row doesn't jump as cursors come and go
		col.add_child(marks)
		_lobby_marks.append(marks)
		btns.add_child(col)
	v.add_child(btns)
	_footer("lobby", [["Join / press", "Space", "A"], ["Team", "Q E", "LB RB"], ["Class / buttons", "W S", "D-pad"],
			["Swap factions", "F", "Y"], ["Start", "Enter", "Start"], ["Leave / back", "Esc", "B"]])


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
	h.add_child(right)
	_slots.append({"panel": p, "name": nm, "sub": sub, "line": line, "who": who, "dev": dev})
	return p


## rows: six dictionaries in team-then-slot order {role, tag ("" for a bot), device, here (the person's cursor is on
## this card, not on the button row)}; factions: [team 0's, team 1's]; marks: per button (START, SWAP FACTIONS, BACK)
## the people whose cursor is on it, [{tag, team}].
func update_lobby(rows: Array, factions: Array, pads: int, marks: Array = []) -> void:
	var people := 0
	for t in 2:
		_faction_heads[t].text = UiText.faction_name(String(factions[t]))
	for i in mini(rows.size(), _slots.size()):
		var r: Dictionary = rows[i]
		var s: Dictionary = _slots[i]
		var team := i / 3
		var on: bool = r.tag != ""
		people += int(on)
		var role := String(r.role)
		(s.name as Label).text = UiText.class_name_of(role)
		(s.sub as Label).text = "%s  -  %s" % [UiText.class_info(role).weight, UiText.look_name(String(factions[team]), role)]
		(s.line as Label).text = String(UiText.class_info(role).line)
		(s.who as Label).text = r.tag if on else "BOT"
		(s.who as Label).add_theme_color_override("font_color", UiTheme.team(team) if on else Color(UiTheme.DIM, 0.6))
		(s.dev as Label).text = r.device if on else ""
		var p := s.panel as PanelContainer
		if on:
			# The card's owner: a bright edge while their cursor is on it, a faint one while it's on the buttons.
			var c := UiTheme.team_3d(team)
			var here: bool = r.get("here", true)
			p.add_theme_stylebox_override("panel", UiTheme.box(Color(c.r * 0.16, c.g * 0.16, c.b * 0.16 + 0.04, 0.96),
					c if here else Color(c, 0.4), 3 if here else 2, 8, 14))
		else:
			p.remove_theme_stylebox_override("panel")
	for i in _lobby_marks.size():
		var on_it: Array = marks[i] if i < marks.size() else []
		_mark_button(i, on_it)
	var pad_text := "no gamepad connected" if pads == 0 else ("1 gamepad connected" if pads == 1 else "%d gamepads connected" % pads)
	if people == 0:
		_lobby_hint.text = "Press Space (keyboard + mouse) or A (gamepad) to take a card. Bots fill the rest.   (%s)" % pad_text
	else:
		_lobby_hint.text = "%d playing.   Up / down: class, then down to START and Space / A.   Q / E or LB / RB: team.   (%s)" % [
				people, pad_text]


## The join screen button `i` (START, SWAP FACTIONS, BACK) with these people's cursors on it, [{tag, team}]: its edge in
## their team's colour (gold when both teams' are on it) and their tags under it.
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
	var box := UiTheme.box(Color(c.r * 0.2, c.g * 0.2, c.b * 0.2 + 0.05, 0.97), c, 3)
	box.shadow_color = Color(c, 0.45)
	box.shadow_size = 8
	for st in ["normal", "hover"]:
		b.add_theme_stylebox_override(st, box)
	b.add_theme_color_override("font_color", Color.WHITE)


# --- settings ---

func _build_settings() -> void:
	var v := _screen("settings", 0.7)
	var inner := UiTheme.vbox(8)
	inner.add_child(_title("SETTINGS"))
	inner.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.5), 460))
	var order: Array[Control] = []
	for it in Settings.ORDER:
		var o := UiOption.new(it[1], it[0], 640)
		o.set_meta("id", "set_" + it[0])
		o.stepped.connect(_setting_step.bind(it[0]))
		inner.add_child(_centered(o))
		_setting_rows[it[0]] = o
		order.append(o)
	inner.add_child(_title("Saved as you change them.   F11 or Alt+Enter switches full screen at any time.", "Small"))
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_child(_button("settings_reset", "DEFAULTS", 240))
	btns.add_child(_button("settings_back", "BACK", 240))
	inner.add_child(btns)
	v.add_child(_panel(inner))
	for id in ["settings_reset", "settings_back"]:
		var bt: Button = _buttons[id]
		bt.focus_neighbor_top = bt.get_path_to(order[-1])
	order[-1].focus_neighbor_bottom = order[-1].get_path_to(_buttons["settings_back"])
	_first["settings"] = _setting_rows["display"]
	_footer("settings", [["Move", "W S", "D-pad"], ["Change", "A D", "D-pad"], ["Back", "Esc", "B"]])


func _refresh_settings() -> void:
	for k in _setting_rows:
		(_setting_rows[k] as UiOption).show_value(Settings.text_of(k), Settings.fraction(k))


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
	cols.add_child(inner)
	cols.add_child(_controls_card())
	v.add_child(_panel(cols))
	_first["pause"] = _buttons["resume"]
	_footer("pause", [["Resume", "Esc", "Start"], ["Select", "Enter", "A"]])


## The controls, keyboard + mouse and gamepad side by side (UiText.CONTROLS).
func _controls_card() -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 8)
	p.add_child(g)
	for head in ["CONTROLS", "KEYBOARD + MOUSE", "GAMEPAD"]:
		g.add_child(UiTheme.label(head, "Head"))
	for row in UiText.CONTROLS:
		var what := UiTheme.label(row[0], "", UiTheme.TEXT)
		what.add_theme_font_size_override("font_size", UiTheme.F_SMALL + 1)
		g.add_child(what)
		g.add_child(UiTheme.keycaps(row[1]))
		g.add_child(UiTheme.keycaps(row[2], true))
	return p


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
	for it in [["rematch", "REMATCH"], ["over_menu", "MENU"]]:
		inner.add_child(_centered(_button(it[0], it[1], 360)))
	v.add_child(_panel(inner))
	_first["over"] = _buttons["rematch"]
	_footer("over", [["Rematch", "Enter", "Start"], ["Select", "Space", "A"], ["Menu", "Esc", "B"]])


func show_end(title: String, color: Color, score: String, sub: String) -> void:
	_over_title.text = title
	_over_title.add_theme_color_override("font_color", color)
	_over_score.text = score
	_over_sub.text = sub
