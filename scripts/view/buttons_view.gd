class_name ButtonsView
extends RefCounted
## The buttons screen (#550; Settings, BUTTONS): every action of a match with the buttons this device's person has it on. Picking
## one asks for the next press, which becomes its button; whoever had that button gets the old one (Binds.assign). LB / RB, Q / E
## or a click turn to another device: each has its own buttons, and RESET puts only the one showing back.
##
## While it asks (`asking`) every control reads as let go (Controls.listening) and every press comes here first (Menus._input),
## so nothing moves behind it. Esc, or Start on a gamepad, calls it off, and so do ASK_SECS without a press.

const ASK_SECS := 8.0
const ROW_H := 42.0
const NAME_W := 200.0
const CELL_KB := 96.0
const CELL_PAD := 132.0
const HELP := "Pick a button to change it. Two actions never share one: they trade places."
## The three columns: [heading, rows]; a row is an action (Binds.ACTIONS), or [words, buttons] for one that is fixed.
const KEYBOARD := [
	["SKATING AND SHOOTING", ["skate_up", "skate_left", "skate_down", "skate_right", "sprint", "stop", "shoot", "pass_btn"]],
	["MOVES AND CAMERA", ["body", "check", "backward", "ability", "quick_turn", "puck_cam", "scores", "fetch"]],
	["IN GOAL", ["g_glove", "g_blocker", "g_pad_l", "g_pad_r", "g_five", "g_cover", "g_clear", ["Pause", "Esc"]]],
]
const GAMEPAD := [
	["SKATING AND SHOOTING", [["Skate", "L stick"], ["Aim", "R stick"], "sprint", "stop", "shoot", "pass_btn", ["Pause", "Start"]]],
	["MOVES AND CAMERA", ["body", "check", "backward", "ability", "quick_turn", "puck_cam", "scores", "fetch"]],
	["IN GOAL", [["Saves", "R stick"], "g_cover", "g_clear"]],
]

var mn: Menus
var dev := "kb1"
var asking := ""               # the cell waiting for a press, "bind_<action>/<slot>"
var _left := 0.0               # s till it gives up
var _tabs: HBoxContainer
var _cols: HBoxContainer
var _line: Label
var _cells := {}               # cell id -> Button


func _init(menus: Menus) -> void:
	mn = menus


func build() -> void:
	var v := mn._screen("buttons", 0.7)
	var inner := UiTheme.vbox(8)
	inner.add_child(mn._header("BUTTONS"))
	_tabs = UiTheme.hbox(10)
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(_tabs)
	_cols = UiTheme.hbox(26)
	_cols.custom_minimum_size = Vector2(3.0 * (NAME_W + 2.0 * CELL_KB + 16.0) + 52.0, 9.0 * (ROW_H + 4.0))
	_cols.alignment = BoxContainer.ALIGNMENT_CENTER
	var room := MarginContainer.new()   # (clear of the painted frame)
	for side in ["margin_left", "margin_right"]:
		room.add_theme_constant_override(side, 30)
	room.add_child(_cols)
	inner.add_child(room)
	_line = mn._title(HELP, "Dim")
	inner.add_child(_line)
	var btns := UiTheme.hbox(18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_child(mn._button("buttons_reset", "RESET", 240))
	btns.add_child(mn._button("buttons_back", "BACK", 240))
	mn.side_by_side(btns.get_children())
	inner.add_child(btns)
	v.add_child(mn._panel(inner))
	mn._footer("buttons", [["Keyboard, gamepads", "Q|E", "LB|RB"], ["Move", "W A S D", "D-pad"], ["Change", "Enter", "A"], ["Back", "Esc", "B"]])


## The devices with a page: the keyboard and every gamepad there is (the first one's also without any).
func devices() -> Array:
	var pads: Array = mn.game.controls.keys().filter(func(d: String) -> bool: return Binds.is_pad(d)) if mn.game != null else []
	pads.sort()
	return ["kb1"] + (pads if not pads.is_empty() else ["pad0"])


## The screen opens on the page of the device that opened it.
func opened() -> void:
	show_device(mn.last_dev if mn.last_dev in devices() else "kb1")


func show_device(d: String) -> void:
	stop()
	dev = d
	for old in _tabs.get_children() + _cols.get_children():
		old.get_parent().remove_child(old)
		old.queue_free()
	for id in _cells:
		mn._buttons.erase(id)
	_cells.clear()
	for t in devices():
		var b := mn._button("buttons_dev_" + t, Controls.label_for(t), 210, false)
		b.theme_type_variation = "Chip"
		b.custom_minimum_size.y = 40
		if t == dev:
			b.add_theme_stylebox_override("normal", mn._root.theme.get_stylebox("focus", "Chip"))
			b.add_theme_stylebox_override("hover", mn._root.theme.get_stylebox("focus", "Chip"))
			b.add_theme_color_override("font_color", UiTheme.WOOD_FOCUS)
		_tabs.add_child(b)
	var grid := []   # each column's rows of cells
	for col in (GAMEPAD if Binds.is_pad(dev) else KEYBOARD):
		var box := UiTheme.vbox(4)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cols.add_child(box)
		var head := UiTheme.label(col[0], "Head")
		head.custom_minimum_size.y = ROW_H - 8.0
		box.add_child(head)
		var rows := []
		for it in col[1]:
			var cells := _row(box, it)
			if not cells.is_empty():
				rows.append(cells)
		grid.append(rows)
	_join(grid)
	mn._first["buttons"] = grid[0][0][0]
	refresh()
	_say(HELP)
	if mn.screen == "buttons" and (grid[0][0][0] as Control).is_visible_in_tree():
		(grid[0][0][0] as Control).grab_focus()


func _row(box: Control, it: Variant) -> Array:
	var h := UiTheme.hbox(8)
	h.custom_minimum_size.y = ROW_H
	box.add_child(h)
	var fixed := it is Array
	var name_l := UiTheme.label(String(it[0]) if fixed else String(Binds.ACTIONS[it].name), "", UiTheme.DIM if fixed else UiTheme.TEXT)
	name_l.add_theme_font_size_override("font_size", UiTheme.F_SMALL + 2)
	name_l.custom_minimum_size.x = NAME_W
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(name_l)
	if fixed:
		h.add_child(UiTheme.keycaps(it[1], Binds.is_pad(dev)))
		return []
	var out := []
	for slot in (1 if Binds.is_pad(dev) else 2):
		var id := "bind_%s/%d" % [it, slot]
		var b := mn._button(id, "", int(CELL_PAD if Binds.is_pad(dev) else CELL_KB))
		b.custom_minimum_size.y = ROW_H
		b.clip_text = true
		h.add_child(b)
		_cells[id] = b
		out.append(b)
	return out


## The D-pad's ways: up and down a column (over its ends to RESET and BACK), left and right across them and round.
func _join(grid: Array) -> void:
	var foot: Array = [mn._buttons["buttons_reset"], mn._buttons["buttons_back"]]
	for c in grid.size():
		var rows: Array = grid[c]
		var under: Button = foot[0] if c == 0 else foot[1]
		for r in rows.size():
			for k in (rows[r] as Array).size():
				var b: Button = rows[r][k]
				var up: Button = rows[r - 1][k] if r > 0 else under
				var down: Button = rows[r + 1][k] if r + 1 < rows.size() else under
				b.focus_neighbor_top = b.get_path_to(up)
				b.focus_neighbor_bottom = b.get_path_to(down)
				b.focus_neighbor_left = b.get_path_to(rows[r][k - 1] if k > 0 else _beside(grid, c - 1, r, true))
				b.focus_neighbor_right = b.get_path_to(rows[r][k + 1] if k + 1 < (rows[r] as Array).size() else _beside(grid, c + 1, r, false))
	for i in 2:
		var col: Array = grid[0 if i == 0 else 2]
		var b: Button = foot[i]
		b.focus_neighbor_top = b.get_path_to(col[-1][0])
		b.focus_neighbor_bottom = b.get_path_to(col[0][0])


static func _beside(grid: Array, c: int, r: int, from_right: bool) -> Button:
	var rows: Array = grid[posmod(c, grid.size())]
	var cells: Array = rows[mini(r, rows.size() - 1)]
	return cells[-1 if from_right else 0]


## Every cell as its button is now.
func refresh() -> void:
	for id in _cells:
		var c := Binds.codes(dev, _action(id))
		var slot := _slot(id)
		var b: Button = _cells[id]
		b.text = "..." if id == asking else (Binds.label(c[slot]) if slot < c.size() else "-")
		if id == "bind_puck_cam/0" and Binds.is_pad(dev) and id != asking and not bool(Settings.val("l3_puck_cam")):
			b.text = UiText.cam_off(dev)   # (#109: picking its button turns it on)
		b.add_theme_font_size_override("font_size", UiTheme.F_SMALL if b.text.length() > 8 else UiTheme.F_BODY)


static func _action(id: String) -> String:
	return id.trim_prefix("bind_").get_slice("/", 0)


static func _slot(id: String) -> int:
	return int(id.get_slice("/", 1))


func _say(line: String, color: Color = UiTheme.DIM) -> void:
	_line.text = line
	_line.add_theme_color_override("font_color", color)


## For tools: the line under the buttons.
func line() -> String:
	return _line.text


# --- pressed ---

func press(id: String) -> void:
	if id == "buttons_back":
		mn.back()
	elif id == "buttons_reset":
		Settings.reset_buttons(dev)
		mn.game.buttons_changed()
		refresh()
		_say("%s: the usual buttons again." % Controls.label_for(dev), UiTheme.GOLD)
	elif id.begins_with("buttons_dev_"):
		show_device(id.trim_prefix("buttons_dev_"))
	elif _cells.has(id):
		asking = id
		_left = ASK_SECS
		Controls.listening = true
		refresh()
		var empties := _slot(id) == 1 and Binds.codes(dev, _action(id)).size() > 1
		_say("%s: press its new button.   %s calls it off%s." % [Binds.ACTIONS[_action(id)].name, "Start" if Binds.is_pad(dev) else "Esc",
				", Backspace empties it" if empties else ""], UiTheme.GOLD)


## LB / RB, Q / E: the next device's page.
func turn(way: int) -> void:
	var all := devices()
	show_device(all[posmod(all.find(dev) + way, all.size())])


## It no longer waits for a press (nothing changed).
func stop() -> void:
	if asking == "":
		return
	asking = ""
	Controls.listening = false
	if mn.game != null:
		mn.game.swallow()   # (what is still held is nothing's press)
	refresh()
	_say(HELP)


func tick(dt: float) -> void:
	if asking != "":
		_left -= dt
		if _left <= 0.0:
			stop()


## Menus' _input, while it asks: every event is this screen's.
func take(e: InputEvent) -> void:
	var trigger := e is InputEventJoypadMotion and Binds.TRIGGERS.has((e as InputEventJoypadMotion).axis) and (e as InputEventJoypadMotion).axis_value > 0.6
	if not trigger and (e is InputEventJoypadMotion or e is InputEventMouseMotion or not e.is_pressed() or e.is_echo()):
		return
	if (e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_ESCAPE) \
			or (e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_START):
		stop()
		return
	var pad_event := e is InputEventJoypadButton or e is InputEventJoypadMotion
	if pad_event != Binds.is_pad(dev) or (pad_event and "pad%d" % e.device != dev):
		return   # (another device's: not the one being changed)
	var id := asking
	var a := _action(id)
	if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_BACKSPACE and _slot(id) == 1 and Binds.codes(dev, a).size() > 1:
		Settings.clear_button(dev, a)
		_done(id, "%s has one button now." % Binds.ACTIONS[a].name)
		return
	var code := Binds.code_of(e, dev)
	if code == "":
		_say("That one can't be used. Press another.", UiTheme.GOLD)
		return
	var got := Settings.set_button(dev, a, _slot(id), code)
	if not got.ok:
		_done(id, String(got.why))
		return
	var words := "%s: %s." % [Binds.ACTIONS[a].name, Binds.label(code)]
	for other: String in got.with:
		var left := PackedStringArray(Binds.codes(dev, other).map(Binds.label))
		words += "   %s: %s." % [Binds.ACTIONS[other].name, " or ".join(left)]
	if got.cam_on:
		words += "   Puck cam on it turned on."
	_done(id, words)


func _done(id: String, words: String) -> void:
	stop()
	mn.game.buttons_changed()
	refresh()
	_say(words, UiTheme.GOLD)
	(_cells[id] as Button).grab_focus()
