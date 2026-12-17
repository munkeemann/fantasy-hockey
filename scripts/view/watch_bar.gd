class_name WatchBar
extends CanvasLayer
## The buttons along the bottom while a recorded match is on (#349): pause, back and on 10 s, the speed, leave; each with its key and
## its pad button, and a click does the same. Over them how far the match is, the goals so far marked in their team's colour
## (the ones to come aren't: no spoilers).
## The keys and pads are read by Game (Game._watch_press), as everywhere.

const WIDE := 1180.0

var game: Node                 # scripts/game.gd
var _root: Control
var _buttons := {}             # what -> Button
var _fill: ColorRect
var _track: ColorRect
var _time: Label
var _marks: Array = []         # [the tick, its mark]
var _bar: PanelContainer


func _ready() -> void:
	layer = 1                  # (with the HUD, under the menus)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.make()
	add_child(_root)
	_bar = PanelContainer.new()
	_bar.theme_type_variation = "HudPanel"
	_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_bottom = -10.0
	_bar.offset_top = -10.0
	_root.add_child(_bar)
	var v := UiTheme.vbox(8)
	_bar.add_child(v)
	var line := UiTheme.hbox(14)
	v.add_child(line)
	_track = ColorRect.new()
	_track.color = Color(UiTheme.TEXT, 0.2)
	_track.custom_minimum_size = Vector2(WIDE - 150.0, 8.0)
	_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill = ColorRect.new()
	_fill.color = UiTheme.GOLD
	_fill.size = Vector2(0.0, 8.0)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_child(_fill)
	line.add_child(_track)
	_time = UiTheme.label("", "Small", UiTheme.TEXT)
	_time.custom_minimum_size.x = 130.0
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(_time)
	var row := UiTheme.hbox(22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	for it in UiText.WATCH_CONTROLS:
		var cell := UiTheme.hbox(6)
		cell.add_child(UiTheme.keycaps(it[2]))
		cell.add_child(UiTheme.keycaps(it[3], true))
		var b := Button.new()
		b.theme_type_variation = "Chip"
		b.text = it[1]
		b.focus_mode = Control.FOCUS_NONE          # (a pad never has to find it: its own button does it)
		b.custom_minimum_size = Vector2(112.0 if it[0] != "speed" else 146.0, 34.0)
		b.pressed.connect(func() -> void: game._watch_press(it[0], true))
		cell.add_child(b)
		_buttons[it[0]] = b
		row.add_child(cell)


## Puts the goals on the line; show_at shows the ones reached.
func begin(w: WatchMatch) -> void:
	for g in w.file.head["marks"]:
		var c := ColorRect.new()
		c.color = UiTheme.team(clampi(int(g[1]), 0, 1))
		c.size = Vector2(5.0, 18.0)
		c.position = Vector2(clampf(float(g[0]) / w.file.ticks, 0.0, 1.0) * _track.custom_minimum_size.x - 2.5, -5.0)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.visible = false
		_track.add_child(c)
		_marks.append([int(g[0]), c])


func show_at(w: WatchMatch) -> void:
	(_buttons["pause"] as Button).text = UiText.WATCH_PLAY if w.paused else UiText.WATCH_CONTROLS[0][1]
	(_buttons["speed"] as Button).text = WatchMatch.SPEED_NAMES[w.pick]
	_fill.size.x = _track.custom_minimum_size.x * float(w.at) / maxf(w.file.ticks - 1, 1.0)
	for g in _marks:
		(g[1] as ColorRect).visible = w.at >= int(g[0])
	_time.text = "%s / %s" % [WatchMatch.clock(w.at), WatchMatch.clock(w.file.ticks)]


## For tools: what the bar says and where it is.
func state() -> Dictionary:
	return {"visible": visible, "pause": (_buttons["pause"] as Button).text, "speed": (_buttons["speed"] as Button).text, "time": _time.text,
			"rect": _bar.get_global_rect()}
