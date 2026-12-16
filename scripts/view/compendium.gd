class_name Compendium
extends Control
## The compendium (the front menu's COMPENDIUM): what every class does and how the game is played.
##   Classes: a row of the classes a person can pick (UiText.classes()); the one picked stands on the left in 3D, turning
##     (ClassStage, which Game owns while this is open), in either faction's body; beside it what it's for, a spider
##     chart against the average class, its two abilities and its passive, what it's good against and what beats it.
##   How to play: a list of topics, each a few short lines with the buttons of the device in use.
## The words and numbers are CompendiumText's, the drawings CompendiumArt's. Menus makes one (screen "compendium").
##
## Focus walks all of it: the top row (the two sections, BACK), then the classes (left / right; down: the faction row) or
## the topics (up / down). Whatever has focus is shown at once. From anywhere: Q / E or LB / RB change the section, F or
## Y the faction (Game hands those over: device_press), the right stick or a drag on the skater turn it, Esc / B go back.
## It is laid out on a 1600 x 900 page in the middle of the canvas, whatever the window's shape.

const PAGE := Vector2(1600, 900)
const MODEL := Rect2(24, 130, 400, 600)      # where the skater stands (ClassStage.EYE is set for it)
const LEFT := Rect2(440, 130, 400, 552)
const RIGHT := Rect2(852, 130, 718, 552)
const BOTTOM := Rect2(440, 692, 1130, 142)
const TOPIC := Rect2(388, 78, 1182, 756)
const TEXT_SIZE := 21
const STICK_TURN := 2.6        # rad/s at full tilt
const DRAG_TURN := 0.011       # rad a pixel

var game: Node                 # scripts/game.gd
var menus: Menus
var section := "classes"       # or "play"
var role := ""
var topic := "match"
var side := 0                  # which faction's body: UiText.faction_ids()' first or second
var _page: Control
var _classes: Control
var _play: Control
var _tabs := {}                # section -> Button
var _chips := {}               # class -> Button
var _topics := {}              # topic -> Button
var _faction: UiOption
var _look: Label
var _boxes: Array[Control] = []   # the panels with words in them, for overflow()
var _pad := false
var _drag := false


func _init() -> void:
	name = "Compendium"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Opened (Menus.show_screen): made the first time. Returns what gets the focus.
func open() -> Control:
	if _page == null:
		_build()
	_pad = menus.last_dev.begins_with("pad")
	section = "classes"
	_refresh()
	return _chips[role]


func _build() -> void:
	var shade := ColorRect.new()   # (a little dusk behind the top row, the arena's lights are bright)
	shade.color = Color(UiTheme.SHADE, 0.12)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var foot := ColorRect.new()    # (the prompts along the bottom would be pale on pale ice)
	foot.color = Color(UiTheme.SHADE, 0.75)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -62.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	_page = Control.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_page.offset_left = -PAGE.x * 0.5
	_page.offset_right = PAGE.x * 0.5
	_page.offset_top = -PAGE.y * 0.5
	_page.offset_bottom = PAGE.y * 0.5
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	var title := UiTheme.over("COMPENDIUM", 42, UiTheme.WOOD_TEXT, true)
	title.position = Vector2(32, 8)
	_page.add_child(title)
	_tabs["classes"] = _chip(_page, "comp_classes", "CLASSES", Rect2(560, 14, 232, 50), _show_section.bind("classes"))
	_tabs["play"] = _chip(_page, "comp_play", "HOW TO PLAY", Rect2(804, 14, 232, 50), _show_section.bind("play"))
	var back := _chip(_page, "comp_back", "BACK", Rect2(1420, 14, 150, 50), Callable())
	back.pressed.connect(menus.press.bind("comp_back"))
	back.mouse_entered.connect(back.grab_focus)
	_classes = _section()
	_play = _section()
	# The classes: the row of them, and the faction under the skater.
	var all := UiText.classes()
	var w := (1546.0 + 8.0) / all.size() - 8.0
	for i in all.size():
		_chips[all[i]] = _chip(_classes, "comp_" + all[i], UiText.class_name_of(all[i]), Rect2(24 + (w + 8.0) * i, 76, w, 44),
				_show_class.bind(all[i]))
	role = all[0]
	var turn := Control.new()
	turn.name = "Turn"
	turn.position = MODEL.position
	turn.size = MODEL.size
	turn.mouse_default_cursor_shape = Control.CURSOR_DRAG
	turn.gui_input.connect(_turn_input)
	_classes.add_child(turn)
	_look = UiTheme.over("", 24, UiTheme.WOOD_TEXT)
	_look.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_look.position = Vector2(MODEL.position.x, 742)
	_look.size = Vector2(MODEL.size.x, 36)
	_classes.add_child(_look)
	_faction = UiOption.new("Faction", "", int(MODEL.size.x))
	_faction.position = Vector2(MODEL.position.x, 784)
	_faction.size = Vector2(MODEL.size.x, 54)
	_faction.set_meta("id", "comp_faction")
	_faction.stepped.connect(func(_dir: int) -> void: step_faction())
	_classes.add_child(_faction)
	# The topics.
	var list := CompendiumText.TOPICS
	for i in list.size():
		var b := _chip(_play, "comp_topic_" + String(list[i][0]), String(list[i][1]), Rect2(24, 78 + i * 58.5, 350, 52),
				_show_topic.bind(String(list[i][0])))
		_topics[String(list[i][0])] = b
	_neighbours()


func _section() -> Control:
	var c := Control.new()
	c.size = PAGE
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(c)
	return c


## A small plank of the rows: shown (on_focus) as soon as it has the focus; a click gives it the focus.
func _chip(parent: Control, id: String, text: String, r: Rect2, on_focus: Callable) -> Button:
	var b := Button.new()
	b.theme_type_variation = "Chip"
	b.text = text
	b.position = r.position
	b.size = r.size
	b.add_theme_font_size_override("font_size", 23)
	b.set_meta("id", id)
	if on_focus.is_valid():
		b.focus_entered.connect(on_focus)
		b.pressed.connect(b.grab_focus)
	parent.add_child(b)
	return b


# --- walking ---

## Who is next to whom: no way leads nowhere, and up always comes to the tab of the section that is open.
func _neighbours() -> void:
	var tabs := [_tabs["classes"], _tabs["play"], _find("comp_back")]
	for i in 3:
		_join(tabs[i], "left", tabs[maxi(i - 1, 0)])
		_join(tabs[i], "right", tabs[mini(i + 1, 2)])
		_join(tabs[i], "top", tabs[i])
	var row := _chips.values()
	for i in row.size():
		_join(row[i], "left", row[wrapi(i - 1, 0, row.size())])
		_join(row[i], "right", row[wrapi(i + 1, 0, row.size())])
		_join(row[i], "top", _tabs["classes"])
		_join(row[i], "bottom", _faction)
	var col := _topics.values()
	for i in col.size():
		_join(col[i], "top", col[i - 1] if i > 0 else _tabs["play"])
		_join(col[i], "bottom", col[mini(i + 1, col.size() - 1)])
		_join(col[i], "left", col[i])
		_join(col[i], "right", col[i])
	_join(_faction, "bottom", _faction)


static func _join(a: Control, way: String, b: Control) -> void:
	a.set("focus_neighbor_" + way, a.get_path_to(b))


func _find(id: String) -> Control:
	for c in _page.get_children():
		if String(c.get_meta("id", "")) == id:
			return c
	return null


## A press that isn't the focus's, handed over by Game: Q / E (LB / RB) the other section, F (Y) the other faction.
func device_press(what: String) -> void:
	match what:
		"team_prev", "team_next":
			var to := "play" if section == "classes" else "classes"
			_show_section(to)
			(_chips[role] if to == "classes" else _topics[topic]).grab_focus()
		"factions":
			if section == "classes":
				step_faction()


func step_faction() -> void:
	side = 1 - side
	Audio.ui("move")
	_stage_shows()


## The person took up another device (Menus): its buttons in the words.
func set_device(dev: String) -> void:
	if _page != null and dev.begins_with("pad") != _pad:
		_pad = not _pad
		_refresh()


func _show_section(s: String) -> void:
	if s != section:
		section = s
		Audio.ui("move")
		_refresh()


func _show_class(r: String) -> void:
	if r != role:
		role = r
		Audio.ui("move")
		_refresh()


func _show_topic(t: String) -> void:
	if t != topic:
		topic = t
		Audio.ui("move")
		_refresh()


# --- the skater ---

func _stage() -> ClassStage:
	return game.class_stage if game != null else null


func _turn_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag and _stage() != null:
		_stage().turn_by((e as InputEventMouseMotion).relative.x * DRAG_TURN)


## Every drawn frame while it's open (Game): any gamepad's right stick turns the skater.
func tick(dt: float) -> void:
	if _stage() == null or section != "classes":
		return
	for dev in game.controls:
		var c: Controls = game.controls[dev]
		if c.pad >= 0:
			_stage().turn_by(c.right_stick().x * STICK_TURN * dt)


func _stage_shows() -> void:
	var f: String = UiText.faction_ids()[side]
	_faction.show_value(UiText.faction_name(f))
	_look.text = UiText.look_name(f, role)
	_look.add_theme_color_override("font_color", UiTheme.team(side).lightened(0.35))
	if _stage() != null:
		_stage().shown = section == "classes"
		_stage().side = side
		_stage().show_class(role)


# --- the pages ---

func _refresh() -> void:
	_classes.visible = section == "classes"
	_play.visible = section == "play"
	for s in _tabs:
		_mark(_tabs[s], s == section)
		_join(_tabs[s], "bottom", _chips[role] if section == "classes" else _topics[topic])
	_join(_find("comp_back"), "bottom", _chips[role] if section == "classes" else _topics[topic])
	for r in _chips:
		_mark(_chips[r], r == role)
	for t in _topics:
		_mark(_topics[t], t == topic)
	_join(_faction, "top", _chips[role])
	_join(_faction, "left", _faction)
	_join(_faction, "right", _faction)
	for b in _boxes:
		b.get_parent().remove_child(b)
		b.queue_free()
	_boxes.clear()
	_stage_shows()
	if section == "classes":
		_class_page()
	else:
		_topic_page()
	menus.compendium_footer(section)


## The one shown now stays lit while the focus is elsewhere.
func _mark(b: Button, on: bool) -> void:
	for st in ["normal", "hover"]:
		if on:
			var lit := UiTheme.box(Color(0.42, 0.25, 0.09, 0.97), UiTheme.AMBER, 2, 5, 6)
			lit.content_margin_left = 14
			lit.content_margin_right = 14
			b.add_theme_stylebox_override(st, lit)
		else:
			b.remove_theme_stylebox_override(st)


## A dark oak board at r with a column in it.
func _board(parent: Control, r: Rect2, sep: int = 6, margin: float = 12.0) -> VBoxContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.box(Color(0.1, 0.065, 0.04, 0.93), Color(UiTheme.IRON, 0.75), 2, 6, 12)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.set_meta("room", r.size)
	var v := UiTheme.vbox(sep)
	p.add_child(v)
	parent.add_child(p)
	_boxes.append(p)
	return v


static func _words(text: String, size_: int = TEXT_SIZE, color: Color = UiTheme.TEXT) -> Label:
	var l := UiTheme.label(text, "", color)
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_constant_override("line_spacing", 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func _head(text: String, size_: int, color: Color = UiTheme.GOLD) -> Label:
	var l := UiTheme.label(text, "Head", color)
	l.add_theme_font_size_override("font_size", size_)
	return l


func _class_page() -> void:
	var d := CompendiumText.page(role, _pad)
	var v := _board(_classes, LEFT, 2)
	var top := UiTheme.hbox(12)
	top.add_child(_head(UiText.class_name_of(role), 34, UiTheme.WOOD_TEXT))
	var weight := _head(String(UiText.class_info(role).weight).to_upper(), 20)
	weight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weight.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	weight.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(weight)
	v.add_child(top)
	v.add_child(_words(String(d.get("line", ""))))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(fill)
	v.add_child(_chart())
	var key := UiTheme.label("Dashed: the average class", "Small", UiTheme.STEEL)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(key)
	var moves: Array = d.get("moves", [])
	var h := (RIGHT.size.y - 20.0) / 3.0
	for i in moves.size():
		_move_card(Rect2(RIGHT.position + Vector2(0, (h + 10.0) * i), Vector2(RIGHT.size.x, h)), moves[i], i)
	var half := (BOTTOM.size.x - 12.0) * 0.5
	for i in 2:
		var b := _board(_classes, Rect2(BOTTOM.position + Vector2((half + 12.0) * i, 0), Vector2(half, BOTTOM.size.y)), 1)
		b.add_child(_head(["GOOD AGAINST", "WATCH OUT FOR"][i], 20))
		for t in d.get(["good", "watch"][i], []):
			var row := UiTheme.hbox(10)
			row.add_child(_head("+" if i == 0 else "!", TEXT_SIZE, UiTheme.FROST if i == 0 else UiTheme.EMBER))
			row.add_child(_words(String(t)))
			b.add_child(row)


## The spider chart, each corner's name and real number round it.
func _chart() -> CompendiumArt:
	var a := CompendiumArt.art("radar", Vector2(LEFT.size.x - 32.0, 338), UiTheme.AMBER)
	a.radius = 103.0
	a.values = CompendiumText.chart(role)
	a.other = CompendiumText.average()
	var n := CompendiumText.AXES.size()
	for i in n:
		var way := Vector2.from_angle(TAU * i / n - PI * 0.5)
		var at := a.size * 0.5 + way * a.radius + Vector2(way.x * 45.0, way.y * 30.0 - (8.0 if way.y < -0.3 else 0.0))
		a.label_at(String(CompendiumText.AXES[i][0]), at - Vector2(0, 13), 110, 19, UiTheme.WOOD_TEXT)
		a.label_at(CompendiumText.axis_text(i, role), at + Vector2(0, 13), 120, 18, UiTheme.GOLD)
	return a


func _move_card(r: Rect2, m: Dictionary, i: int) -> void:
	var v := _board(_classes, r, 0, 6.0)
	var h := UiTheme.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var icon := CompendiumArt.art("icon", Vector2(64, 64))
	icon.what = String(m.ability)
	h.add_child(icon)
	var col := UiTheme.vbox(3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(col)
	var top := UiTheme.hbox(10)
	top.add_child(_head(String(m.name), 25))
	var when := UiTheme.label(["without the puck", "with the puck", "passive, always on"][i], "Small", UiTheme.STEEL)
	if i < 2:
		var row := UiText.control(UiText.ABILITY_ROW)
		top.add_child(UiTheme.keycaps(String(row[2] if _pad else row[1]), _pad))
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(when)
	if float(m.wait) > 0.0:
		var wait := UiTheme.label("Cooldown " + CompendiumText.secs(m.wait), "Small", UiTheme.FROST)
		wait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(wait)
	col.add_child(top)
	col.add_child(_words(String(m.text)))
	if not (m.facts as Array).is_empty():
		var facts := UiTheme.label("   |   ".join(PackedStringArray(m.facts)), "", UiTheme.GOLD)
		facts.add_theme_font_size_override("font_size", 20)
		col.add_child(facts)


func _topic_page() -> void:
	var t: Array = CompendiumText.TOPICS.filter(func(x: Array) -> bool: return x[0] == topic)[0]
	var v := _board(_play, TOPIC, 14)
	v.add_child(_head(String(t[2]), 36, UiTheme.WOOD_TEXT))
	v.add_child(UiTheme.rule())
	var h := UiTheme.hbox(28)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var rows := UiTheme.vbox(22)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(rows)
	for line in CompendiumText.topic(topic, _pad):
		var row := UiTheme.hbox(18)
		var keys := UiTheme.hbox(0)
		keys.custom_minimum_size.x = 138
		keys.alignment = BoxContainer.ALIGNMENT_END
		var c := UiText.control(String(line[0])) if String(line[0]) != "" else []
		if not c.is_empty():
			var caps := UiText.pad_keys(c) if _pad else String(c[1])
			keys.add_child(UiTheme.keycaps(caps, _pad) if caps != "" else UiTheme.label(UiText.PAD_OFF, "Dim"))
		else:
			keys.add_child(_head("-", 24))
		keys.size_flags_vertical = Control.SIZE_SHRINK_BEGIN   # (beside the first line)
		row.add_child(keys)
		row.add_child(_words(String(line[1]).replace("W A S D", "W\u00a0A\u00a0S\u00a0D"), 25))
		rows.add_child(row)
	if String(t[3]) != "":
		h.add_child(_figure(String(t[3])))


func _figure(kind: String) -> CompendiumArt:
	var a := CompendiumArt.art(kind, Vector2(430, {"meter": 330, "net": 400, "rink": 290}[kind]))
	a.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	match kind:
		"meter":
			a.label_at("THE METER", Vector2(a.size.x * 0.5, 24), 400, 20, UiTheme.WOOD_TEXT)
			var base := a.size.y - 60.0
			a.label_at("SNAP", Vector2(a.meter_at(Match.SNAP_T * 0.5, 0).x + 10, base), 90, 19, CompendiumArt.SNAP_COL)
			a.label_at("WRIST", Vector2(a.meter_at((Match.SNAP_T + Match.FILL) * 0.5, 0).x + 8, base), 100, 19, CompendiumArt.WRIST_COL)
			a.label_at("SLAP", Vector2(a.meter_at(Match.FILL * 1.4, 0).x, base), 100, 19, CompendiumArt.SLAP_COL)
			a.label_at("FAKE", Vector2(a.meter_at(Match.FILL * 2.0, 0).x - 18, base), 80, 19, UiTheme.STEEL)
			a.label_at("time you hold the button", Vector2(a.size.x * 0.5, a.size.y - 26), 400, 19, UiTheme.STEEL)
		"net":
			a.label_at("YOUR NET, FROM BEHIND", Vector2(a.size.x * 0.5, 24), 400, 20, UiTheme.WOOD_TEXT)
			if _pad:
				a.label_at("Push the right stick", Vector2(a.size.x * 0.5, a.size.y - 20), 400, 19, UiTheme.STEEL)
			for i in 5:
				var c := UiText.control(["Glove (top left)", "Blocker (top right)", "Left pad (low left)", "Right pad (low right)", "Five-hole"][i])
				var at := a.net_spot(i)
				a.label_at(["Glove", "Blocker", "Left pad", "Right pad", "Five-hole"][i], at + Vector2(0, 25), 130, 20, UiTheme.WOOD_TEXT)
				a.label_at(String(c[2] if _pad else c[1]).replace("|", " or ").replace("RS ", ""), at + Vector2(0, 52), 190, 18, UiTheme.GOLD)
		"rink":
			var y := a.size.y - 50.0
			a.label_at("Blue, red, blue: the lines", Vector2(a.size.x * 0.5, y), 400, 19, UiTheme.STEEL)
			a.label_at("Dashed: an icing", Vector2(a.size.x * 0.5, y + 26), 400, 19, UiTheme.STEEL)
	return a


# --- tools ---

## Panels whose words need more room than they have: ["BARBARIAN: 580 of 560", ...] (flow_check, after a frame or two).
func overflow() -> Array[String]:
	var out: Array[String] = []
	for b in _boxes:
		var room: Vector2 = b.get_meta("room")
		var need := b.get_combined_minimum_size()
		if need.x > room.x + 0.5 or need.y > room.y + 0.5:
			out.append("%s: %s of %s" % [role if section == "classes" else topic, need, room])
	return out


func state() -> Dictionary:
	if _page == null:
		return {}
	var words := PackedStringArray()
	for b in _boxes:
		for l in b.find_children("*", "Label", true, false):
			words.append((l as Label).text)
	return {"section": section, "role": role, "topic": topic, "side": side, "look": _look.text, "words": " ".join(words)}
