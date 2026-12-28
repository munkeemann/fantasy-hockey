class_name UiOption
extends Button
## One setting on one line: its name on the left, "<  value  >" on the right, and for a number a thin bar under the
## value. With focus, left / right (keys, d-pad, stick) step it; accept (A, Enter, Space) steps it forward; a click on
## the left arrow steps back, anywhere else forward. It only says which way (stepped); whoever made it changes the
## value and calls show_value.

signal stepped(dir: int)

var key := ""
var _name: Label
var _value: Label
var _mid: Control
var _left: Label
var _right: Label
var _bar: ProgressBar
var _zone: Control


func _init(title: String, p_key: String = "", width: int = 640, mid_w: int = 170) -> void:
	key = p_key
	custom_minimum_size = Vector2(width, 54)
	theme_type_variation = "Row"   # #219: a settings row is a dark board, not a plank (its corners would hide the words)
	focus_mode = Control.FOCUS_ALL
	var h := UiTheme.hbox(10)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 20
	h.offset_right = -14
	add_child(h)
	_name = UiTheme.label(title)
	_name.add_theme_font_size_override("font_size", 24)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_name)
	_zone = UiTheme.hbox(8)
	h.add_child(_zone)
	_left = UiTheme.label("<", "", UiTheme.GOLD)
	_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_zone.add_child(_left)
	var mid := UiTheme.vbox(2)
	mid.custom_minimum_size.x = mid_w
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	_zone.add_child(mid)
	_mid = mid
	_value = UiTheme.label("")
	_value.add_theme_font_size_override("font_size", 24)
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_value)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(150, 5)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	mid.add_child(_bar)
	_right = UiTheme.label(">", "", UiTheme.GOLD)
	_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_zone.add_child(_right)
	mouse_entered.connect(grab_focus)


## text: the value as words; frac: 0..1 along its range for a number (-1: no bar).
func show_value(text: String, frac: float = -1.0) -> void:
	_value.text = text
	_bar.visible = frac >= 0.0
	_bar.value = clampf(frac, 0.0, 1.0)


## Somebody else's to change (the host's, on a friend's PC): the value without its arrows.
func set_fixed(on: bool) -> void:
	disabled = on
	for l: Label in [_left, _right]:
		l.modulate.a = 0.0 if on else 1.0


func set_title(text: String) -> void:
	_name.text = text


## For tools: the words, the value and the bar (when shown) that don't fit inside the row, [] when all do.
func overflow() -> Array[String]:
	var out: Array[String] = []
	var box := get_global_rect()
	for c: Control in [_name, _value, _bar]:
		var need := c.get_combined_minimum_size()
		var r := Rect2(c.global_position, c.size.max(need) * c.get_global_transform().get_scale())
		if c.visible and not box.grow(0.5).encloses(r):
			out.append("%s: %s %s outside %s" % [_name.text, c.get_class(), r, box])
	var line := _zone.get_parent_control()   # (name and value side by side: too long, they push the value out of its column)
	var over := line.get_combined_minimum_size().x - (size.x - line.offset_left + line.offset_right)
	if over > 0.0:
		out.append("%s: %.0f too long for its row" % [_name.text, over])
	return out


func value_text() -> String:
	return _value.text


func _gui_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left", true):
		accept_event()
		stepped.emit(-1)
	elif e.is_action_pressed("ui_right", true):
		accept_event()
		stepped.emit(1)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var x: float = (e as InputEventMouseButton).position.x
		var z0 := _zone.get_parent_control().position.x + _zone.position.x
		var mid := z0 + _left.size.x + 8.0 + _mid.size.x / 2.0
		stepped.emit(-1 if (x < mid and x > z0 - 10.0) else 1)


func _pressed() -> void:
	stepped.emit(1)
