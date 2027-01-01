class_name Compendium
extends Control
## The compendium (the front menu's COMPENDIUM): what every class does and how the game is played, an old book lying open
## on a candlelit table (#286).
##   Classes: a row of the classes a person can pick (UiText.classes()); the one picked stands in the gilded arch on the
##     left in 3D, turning (ClassStage, which Game owns while this is open), in either faction's body; beside it what it's
##     for, a spider chart against the average class, and on the right page its two abilities and its passive; below, what
##     it's good against and what beats it.
##   How to play: a list of topics, each a few short lines with the buttons of the device in use.
## The words and numbers are CompendiumText's; the inks, fonts and drawings CompendiumArt's; the book itself is painted
## (assets/ui/tome, tools/make_tome.py). Menus makes one (screen "compendium").
##
## Focus walks all of it: the top row (the two sections, BACK), then the classes (left / right; down: the faction row) or
## the topics (up / down). Whatever has focus is shown at once, on gold leaf; what is open stays red. From anywhere: Q / E
## or LB / RB change the section, F or Y the faction (Game hands those over: device_press), the right stick or a drag on
## the skater turn it, Esc / B go back. It is laid out on a 1600 x 900 sheet in the middle of the canvas, whatever the
## window's shape: the book is its top 836, the prompts lie on the table under it.

const PAGE := Vector2(1600, 900)
const BOOK := Rect2(0, 0, 1600, 836)
const ARCH := Rect2(36, 118, 360, 602)       # the picture frame on the page
const MODEL := Rect2(0, 100, 432, 620)        # the skater's picture over it (ClassStage.VIEW)
const LEFT := Rect2(408, 122, 360, 500)
const GOOD := Rect2(408, 630, 360, 184)
const RIGHT := Rect2(830, 122, 730, 530)
const WATCH := Rect2(830, 680, 730, 122)
const TOPIC := Rect2(830, 72, 730, 742)
const FIGURE := Rect2(404, 150, 362, 420)
const TEXT_SIZE := 23
const STICK_TURN := 2.6        # rad/s at full tilt
const DRAG_TURN := 0.011       # rad a pixel
const TURN_T := 0.2            # s a page's writing takes to come up after another class or topic is picked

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
var _boxes: Array[Control] = []   # what is on the page now (those with words have a "room": overflow())
var _pad := false
var _dev := "kb1"              # whose buttons the words name (_pad: it's a gamepad)
var _drag := false
var _leaf: Control             # what is written on the page open now
var _picture: TextureRect      # the skater
var _turning := 0.0            # s left of the page turning


func _init() -> void:
	name = "Compendium"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Opened (Menus.show_screen): made the first time. Returns what gets the focus.
func open() -> Control:
	if _page == null:
		_build()
	_dev = menus.last_dev
	_pad = _dev.begins_with("pad")
	section = "classes"
	_refresh()
	return _chips[role]


func _build() -> void:
	_painted(self, "desk.jpg", Rect2()).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = Control.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_page.offset_left = -PAGE.x * 0.5
	_page.offset_right = PAGE.x * 0.5
	_page.offset_top = -PAGE.y * 0.5
	_page.offset_bottom = PAGE.y * 0.5
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	_painted(_page, "tome.webp", BOOK)
	var title := CompendiumArt.written("COMPENDIUM", 35, CompendiumArt.RUBRIC, true)
	title.position = Vector2(50, 27)
	_page.add_child(title)
	_tabs["classes"] = _chip(_page, "comp_classes", "CLASSES", Rect2(560, 0, 176, 62), _show_section.bind("classes"))
	_tabs["play"] = _chip(_page, "comp_play", "HOW TO PLAY", Rect2(846, 0, 210, 62), _show_section.bind("play"))
	var back := _chip(_page, "comp_back", "BACK", Rect2(1416, 0, 124, 62), Callable())
	for b in [_tabs["classes"], _tabs["play"], back]:
		_silk(b, false)
	back.pressed.connect(menus.press.bind("comp_back"))
	back.mouse_entered.connect(back.grab_focus)
	_classes = _section()
	_play = _section()
	_leaf = _section()
	# The classes: the row of them over both pages, and the faction under the skater.
	var all := UiText.classes()
	var half := ceili(all.size() * 0.5)
	# #386: more than eight classes, two rows of chips on each page (the top one the first half of that page's), smaller
	var rows := 2 if all.size() > 8 else 1
	var per := ceili(half / float(rows))
	for i in all.size():
		var j := i % half
		var x0 := 36.0 if i < half else RIGHT.position.x
		var room := 732.0 if i < half else RIGHT.size.x
		var w := (room + 6.0) / per - 6.0
		var r := Rect2(x0 + (w + 6.0) * (j % per), 71, w, 42) if rows == 1 \
				else Rect2(x0 + (w + 6.0) * (j % per), 71.0 + 26.0 * floorf(j / float(per)), w, 26)
		_chips[all[i]] = _chip(_classes, "comp_" + all[i], UiText.class_name_of(all[i]), r, _show_class.bind(all[i]))
		if rows == 2:
			_slim(_chips[all[i]])
		_fit_chip(_chips[all[i]], w - 24.0, 16 if rows == 2 else 24)   # (a long name in smaller letters)
		_chips[all[i]].size = r.size   # (back down to its row, the letters smaller now)
	role = all[0]
	_painted(_classes, "arch.webp", ARCH)
	_picture = TextureRect.new()
	_picture.position = MODEL.position
	_picture.size = MODEL.size
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_STOP
	_picture.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_picture.set_meta("figure", true)   # (tools/ui_shot.gd: the skater's picture goes here)
	_picture.gui_input.connect(_turn_input)
	var pen := ShaderMaterial.new()
	pen.shader = load(CompendiumArt.TOME + "engraving.gdshader") as Shader
	_picture.material = pen
	_classes.add_child(_picture)
	_look = CompendiumArt.written("", 25, CompendiumArt.AZURE, true)
	_look.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_look.position = Vector2(ARCH.position.x, 721)
	_look.size = Vector2(ARCH.size.x, 36)
	_classes.add_child(_look)
	_faction = UiOption.new("Faction", "", int(ARCH.size.x))
	_faction.custom_minimum_size.y = 46
	_faction.position = Vector2(ARCH.position.x, 757)
	_faction.size = Vector2(ARCH.size.x, 46)
	_faction.set_meta("id", "comp_faction")
	_faction.stepped.connect(func(_dir: int) -> void: step_faction())
	_classes.add_child(_faction)
	_entry(_faction)
	for l: Label in _faction.find_children("*", "Label", true, false):
		l.add_theme_color_override("font_color", CompendiumArt.RUBRIC if l.text in ["<", ">"] else CompendiumArt.SEPIA)
		CompendiumArt.inked(l, 25, false)
	# The topics.
	var list := CompendiumText.TOPICS
	var pitch := minf(55.6, 667.0 / (list.size() - 1))   # (the last one clear of the page's foot, however many)
	for i in list.size():
		var b := _chip(_play, "comp_topic_" + String(list[i][0]), String(list[i][1]), Rect2(44, 76 + i * pitch, 340, minf(50.0, pitch - 1.0)),
				_show_topic.bind(String(list[i][0])))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		CompendiumArt.inked(b, 28, true)
		_topics[String(list[i][0])] = b
	_neighbours()


func _section() -> Control:
	var c := Control.new()
	c.size = PAGE
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(c)
	return c


## A painted piece of the book (assets/ui/tome), stretched over r.
func _painted(parent: Control, file: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	var path := CompendiumArt.TOME + file
	if ResourceLoader.exists(path):   # (not yet, for a tool run before the import)
		t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


static func _slice(file: String, margins: Array, content: Array) -> StyleBox:
	var path := CompendiumArt.TOME + file
	if not ResourceLoader.exists(path):
		return StyleBoxEmpty.new()
	var s := StyleBoxTexture.new()
	s.texture = load(path)
	for i in 4:
		s.set_texture_margin(i, margins[i])
		s.set_content_margin(i, content[i])
	return s


## An entry written on the page: ink; the one open now (on) red with a pen stroke under it; the focus on gold leaf.
static func _entry(b: Button, on: bool = false) -> void:
	var plain := StyleBoxEmpty.new()
	plain.set_content_margin_all(6)
	plain.content_margin_left = 14
	plain.content_margin_right = 14
	var under := UiTheme.box(Color(CompendiumArt.RUBRIC, 0.1), CompendiumArt.RUBRIC, 0, 0, 6)
	under.border_width_bottom = 3
	var hover := UiTheme.box(Color(CompendiumArt.OCHRE, 0.16), CompendiumArt.SEPIA, 0, 3, 6)
	for s in [under, hover]:
		s.content_margin_left = 14
		s.content_margin_right = 14
	b.add_theme_stylebox_override("normal", under if on else plain)
	b.add_theme_stylebox_override("hover", under if on else hover)
	b.add_theme_stylebox_override("pressed", under if on else hover)
	b.add_theme_stylebox_override("focus", _slice("leaf.png", [14, 14, 14, 14], [14, 6, 14, 6]))
	_ink_button(b, CompendiumArt.RUBRIC if on else CompendiumArt.SEPIA, CompendiumArt.SEPIA)
	if b.has_meta("slim"):   # (#386: a chip in two rows: next to no margin above and below)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := b.get_theme_stylebox(st).duplicate() as StyleBox
			sb.content_margin_top = 0.0
			sb.content_margin_bottom = 0.0
			b.add_theme_stylebox_override(st, sb)
		# (the gold leaf is taller than a slim row: its edges ran through the name, #570)
		var gilt := UiTheme.box(Color(CompendiumArt.GILT, 0.5), CompendiumArt.OCHRE, 2, 3, 0)
		gilt.content_margin_left = 14
		gilt.content_margin_right = 14
		b.add_theme_stylebox_override("focus", gilt)


## A silk bookmark hanging over the top of the page: blue, red for the section open now, gold for the focus.
static func _silk(b: Button, on: bool) -> void:
	var m := [14, 4, 14, 20]
	var c := [14, 2, 14, 14]
	var silk := _slice("ribbon_red.png" if on else "ribbon_blue.png", m, c)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, silk)
	b.add_theme_stylebox_override("focus", _slice("ribbon_gold.png", m, c))
	_ink_button(b, CompendiumArt.VELLUM, CompendiumArt.SEPIA)


static func _ink_button(b: Button, ink: Color, lit: Color) -> void:
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_color_override("font_color", ink)
	b.add_theme_color_override("font_hover_color", ink)
	for st in ["font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, lit)


## An entry of the rows: shown (on_focus) as soon as it has the focus; a click gives it the focus.
func _chip(parent: Control, id: String, text: String, r: Rect2, on_focus: Callable) -> Button:
	var b := Button.new()
	b.theme_type_variation = "Chip"
	b.text = text
	b.position = r.position
	b.size = r.size
	CompendiumArt.inked(b, 24, true)
	_entry(b)
	b.set_meta("id", id)
	if on_focus.is_valid():
		b.focus_entered.connect(on_focus)
		b.pressed.connect(b.grab_focus)
	parent.add_child(b)
	return b


## A chip for the two rows: 16 px letters, next to no margin above and below (_entry keeps it so).
static func _slim(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 16)
	b.set_meta("slim", true)
	_entry(b)


## A chip's name in letters small enough to fit `room` px (`size_` at most, 13 at least).
static func _fit_chip(b: Button, room: float, size_: int) -> void:
	var f := CompendiumArt.font(true)
	if f == null:
		return
	var wide := f.get_string_size(b.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	if wide > room:
		b.add_theme_font_size_override("font_size", maxi(13, floori(size_ * room / wide)))


# --- walking ---

## Who is next to whom: no way leads nowhere, and up always comes to the tab of the section that is open.
func _neighbours() -> void:
	var tabs: Array[Control] = [_tabs["classes"], _tabs["play"], _find("comp_back")]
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
	if _page != null and dev != _dev:
		_dev = dev
		_pad = dev.begins_with("pad")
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


## Every drawn frame while it's open (Game): the page's writing comes up, any gamepad's right stick turns the skater.
func tick(dt: float) -> void:
	if _turning > 0.0:
		_turning = maxf(_turning - dt, 0.0)
		_leaf.modulate.a = 1.0 - _turning / TURN_T
	if _stage() == null or section != "classes":
		return
	_stage().sharpen(get_window().size.x / maxf(get_viewport().get_visible_rect().size.x, 1.0))
	for dev in game.controls:
		var c: Controls = game.controls[dev]
		if c.pad >= 0:
			_stage().turn_by(c.right_stick().x * STICK_TURN * dt)


func _stage_shows() -> void:
	var f: String = UiText.faction_ids()[side]
	_faction.show_value(UiText.faction_name(f))
	_look.text = UiText.look_name(f, role)
	_look.add_theme_color_override("font_color", CompendiumArt.TEAMS[side])
	if _stage() != null:
		_picture.texture = _stage().get_viewport().get_texture()
		_stage().shown = section == "classes"
		_stage().side = side
		_stage().show_class(role)


# --- the pages ---

func _refresh() -> void:
	_classes.visible = section == "classes"
	_play.visible = section == "play"
	for s in _tabs:
		_silk(_tabs[s], s == section)
		_join(_tabs[s], "bottom", _chips[role] if section == "classes" else _topics[topic])
	_join(_find("comp_back"), "bottom", _chips[role] if section == "classes" else _topics[topic])
	for r in _chips:
		_entry(_chips[r], r == role)
	for t in _topics:
		_entry(_topics[t], t == topic)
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
	_turning = TURN_T   # (only what is written there fades in: the rows, the focus and the skater are there at once)
	_leaf.modulate.a = 0.0


## A part of the page at r, with a column in it.
func _board(r: Rect2, sep: int = 6) -> VBoxContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	p.position = r.position
	p.size = r.size
	p.set_meta("room", r.size)
	var v := UiTheme.vbox(sep)
	p.add_child(v)
	_leaf.add_child(p)
	_boxes.append(p)
	return v


static func _words(text: String, size_: int = TEXT_SIZE, ink: Color = CompendiumArt.SEPIA) -> Label:
	var l := CompendiumArt.written(text, size_, ink)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func _head(text: String, size_: int, ink: Color = CompendiumArt.RUBRIC) -> Label:
	return CompendiumArt.written(text, size_, ink, true)


## A page's title, its first letter on gold leaf.
func _title(text: String, size_: int) -> HBoxContainer:
	var h := UiTheme.hbox(4)
	var gilt := PanelContainer.new()
	gilt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gilt.add_theme_stylebox_override("panel", _slice("leaf.png", [14, 14, 14, 14], [13, 2, 13, 2]))
	var first := _head(text.left(1), size_, CompendiumArt.SEPIA)
	first.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gilt.add_child(first)
	h.add_child(gilt)
	h.add_child(_head(text.substr(1), size_))
	return h


## A pen flourish between two parts of the page.
func _flourish(parent: Control, at: Vector2) -> void:
	var t := _painted(parent, "flourish.png", Rect2(at - Vector2(180, 14), Vector2(360, 28)))
	_boxes.append(t)


## Key or button caps drawn in ink.
static func _caps(keys: String, pad: bool) -> HBoxContainer:
	var h := UiTheme.keycaps(keys, pad)
	for c: PanelContainer in h.get_children():
		var b := UiTheme.box(Color(CompendiumArt.VELLUM, 0.75), CompendiumArt.SEPIA, 2, 14 if pad else 4, 2)
		b.content_margin_left = 10 if pad else 9
		b.content_margin_right = b.content_margin_left
		if not pad:
			b.border_width_bottom = 4
		c.add_theme_stylebox_override("panel", b)
		var l := c.get_child(0) as Label
		l.add_theme_color_override("font_color", CompendiumArt.SEPIA)
		CompendiumArt.inked(l, 20, false)
	return h


static func _gap() -> Control:
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return fill


func _class_page() -> void:
	var d := CompendiumText.page(role, _dev)
	var v := _board(LEFT, 0)
	var top := UiTheme.hbox(10)
	var cname := UiText.class_name_of(role)
	top.add_child(_title(cname, 34 if cname.length() <= 10 else maxi(20, 300 / cname.length())))   # (#386: a long name, smaller)
	var weight := _head(String(UiText.class_info(role).weight).to_upper(), 20, CompendiumArt.AZURE)
	weight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weight.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	weight.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(weight)
	v.add_child(top)
	if UiText.beginner(role):
		v.add_child(_beginner_tag())   # #392: under the name
	v.add_child(_words(String(d.get("line", ""))))
	v.add_child(_gap())
	v.add_child(_chart())
	var key := CompendiumArt.written("Dashed: the average class", 20, CompendiumArt.AZURE)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(key)
	# The right page: the three moves, a pen stroke between them.
	var moves: Array = d.get("moves", [])
	var cards := _board(RIGHT, 0)
	for i in moves.size():
		if i > 0:
			cards.add_child(_gap())
			cards.add_child(CompendiumArt.art("rule", Vector2(RIGHT.size.x, 6), CompendiumArt.RUBRIC))
			cards.add_child(_gap())
		cards.add_child(_move(moves[i], i))
	_flourish(_leaf, Vector2(WATCH.get_center().x, WATCH.position.y - 14.0))
	for i in 2:
		var b := _board([GOOD, WATCH][i], 0)
		b.add_child(_head(["GOOD AGAINST", "WATCH OUT FOR"][i], 22, CompendiumArt.AZURE if i == 0 else CompendiumArt.RUBRIC))
		for t in d.get(["good", "watch"][i], []):
			var row := UiTheme.hbox(10)
			var sign_ := _head("+" if i == 0 else "!", TEXT_SIZE, CompendiumArt.AZURE if i == 0 else CompendiumArt.RUBRIC)
			sign_.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			sign_.custom_minimum_size.x = 12
			row.add_child(sign_)
			row.add_child(_words(String(t), 22))
			b.add_child(row)


## #392: "BEGINNER FRIENDLY" in an azure ink frame, under a beginner-friendly class's name.
func _beginner_tag() -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var b := UiTheme.box(Color(CompendiumArt.VELLUM, 0.6), CompendiumArt.AZURE, 2, 8, 0)
	b.content_margin_left = 8
	b.content_margin_right = 8
	p.add_theme_stylebox_override("panel", b)
	p.add_child(_head(UiText.BEGINNER_TAG, 17, CompendiumArt.AZURE))
	p.set_meta("tag", UiText.BEGINNER_TAG)
	return p


## The spider chart, each corner's name and real number round it.
func _chart() -> CompendiumArt:
	var a := CompendiumArt.art("radar", Vector2(LEFT.size.x, 300), CompendiumArt.RUBRIC)
	a.radius = 90.0
	a.values = CompendiumText.chart(role)
	a.other = CompendiumText.average()
	var n := CompendiumText.AXES.size()
	for i in n:
		var way := Vector2.from_angle(TAU * i / n - PI * 0.5)
		var at := a.size * 0.5 + way * a.radius + Vector2(way.x * 50.0, way.y * 30.0 - (8.0 if way.y < -0.3 else 0.0))
		a.label_at(String(CompendiumText.AXES[i][0]), at - Vector2(0, 15), 110, 21, CompendiumArt.SEPIA)
		a.label_at(CompendiumText.axis_text(i, role), at + Vector2(0, 14), 120, 20, CompendiumArt.RUBRIC)
	return a


func _move(m: Dictionary, i: int) -> Control:
	var h := UiTheme.hbox(14)
	var icon := CompendiumArt.art("icon", Vector2(72, 72))
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.what = String(m.ability)
	h.add_child(icon)
	var col := UiTheme.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	var top := UiTheme.hbox(10)
	top.add_child(_head(String(m.name), 27))
	var when := CompendiumArt.written(["without the puck", "with the puck", "passive, always on"][i], 21, CompendiumArt.FAINT)
	if i < 2:
		var row := UiText.control(UiText.ABILITY_ROW)
		top.add_child(_caps(UiText.keys(row, _dev), _pad))
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(when)
	if float(m.wait) > 0.0:
		var wait := CompendiumArt.written("Cooldown " + CompendiumText.secs(m.wait), 22, CompendiumArt.AZURE)
		wait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(wait)
	col.add_child(top)
	col.add_child(_words(String(m.text)))
	if not (m.facts as Array).is_empty():
		col.add_child(CompendiumArt.written("   |   ".join(PackedStringArray(m.facts)), 22, CompendiumArt.RUBRIC))
	return h


func _topic_page() -> void:
	var t: Array = CompendiumText.TOPICS.filter(func(x: Array) -> bool: return x[0] == topic)[0]
	var v := _board(TOPIC, 0)
	v.add_child(_title(String(t[2]), 36))
	_flourish(_leaf, Vector2(TOPIC.get_center().x, TOPIC.position.y + 74))
	var space := Control.new()
	space.custom_minimum_size.y = 38
	v.add_child(space)
	var rows := UiTheme.vbox(14)
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(rows)
	for line in CompendiumText.topic(topic, _dev):
		var row := UiTheme.hbox(16)
		var keys := UiTheme.hbox(0)
		keys.custom_minimum_size.x = 104
		keys.alignment = BoxContainer.ALIGNMENT_END
		keys.size_flags_vertical = Control.SIZE_SHRINK_BEGIN   # (beside the first line)
		var c := UiText.control(String(line[0])) if String(line[0]) != "" else []
		if not c.is_empty():
			var caps := UiText.keys(c, _dev)
			keys.add_child(_caps(caps, _pad) if caps != "" else CompendiumArt.written(UiText.cam_off(_dev), 21, CompendiumArt.FAINT))
		else:
			keys.add_child(_head("-", 24))
		row.add_child(keys)
		row.add_child(_words(String(line[1]).replace(Binds.skate_label("kb1"), Binds.skate_label("kb1").replace(" ", "\u00a0")), 27))
		rows.add_child(row)
	# The left page's picture.
	var fig := _figure(String(t[3])) if String(t[3]) != "" else _emblem()
	fig.position = FIGURE.position + Vector2((FIGURE.size.x - fig.size.x) * 0.5, (FIGURE.size.y - fig.size.y) * 0.5)
	_leaf.add_child(fig)
	_boxes.append(fig)
	for y: float in [FIGURE.position.y - 30.0, FIGURE.end.y + 30.0]:
		_flourish(_leaf, Vector2(FIGURE.get_center().x, y))


func _emblem() -> CompendiumArt:
	var a := CompendiumArt.art("emblem", Vector2(330, 330))
	a.what = {"skating": "skate", "passing": "pass", "onetimers": "pass", "checks": "check", "blocking": "shield",
			"dangles": "weave", "ability": "burst"}.get(topic, "sticks")
	return a


func _figure(kind: String) -> CompendiumArt:
	var a := CompendiumArt.art(kind, Vector2(FIGURE.size.x, {"meter": 330, "net": 410, "rink": 280}[kind]))
	var mid := a.size.x * 0.5
	match kind:
		"meter":
			a.label_at("THE METER", Vector2(mid, 32), 300, 23, CompendiumArt.SEPIA)
			var base := a.size.y - 64.0
			a.label_at("SNAP", Vector2(a.meter_at(Match.SNAP_T * 0.5, 0).x + 14, base), 70, 21, CompendiumArt.SNAP_COL)
			a.label_at("WRIST", Vector2(a.meter_at((Match.SNAP_T + Match.FILL) * 0.5, 0).x + 14, base), 80, 21, CompendiumArt.WRIST_COL)
			a.label_at("SLAP", Vector2(a.meter_at(Match.FILL * 1.4, 0).x, base), 80, 21, CompendiumArt.SLAP_COL)
			a.label_at("FAKE", Vector2(a.meter_at(Match.FILL * 2.0, 0).x - 16, base), 70, 21, CompendiumArt.FAINT)
			for type: String in Match.PERFECT:      # #329: beside each gold band's top
				var held: float = (Match.PERFECT[type] as Vector2).x + 0.035
				var at := a.meter_at(held, Match.meter(held)) + Vector2(-52, -16)
				if type == Match.SLAP:   # #364: its band is the peak: the word to the right of it
					at = a.meter_at(held, Match.meter(held)) + Vector2(66, 8)
				a.label_at("PERFECT" if type == Match.SLAP else "GREAT", at, 90, 19, CompendiumArt.OCHRE)   # (#370)
			a.label_at("time you hold the button", Vector2(mid, a.size.y - 30), 330, 21, CompendiumArt.FAINT)
		"net":
			a.label_at("YOUR NET, FROM BEHIND", Vector2(mid, 30), 340, 22, CompendiumArt.SEPIA)
			if _pad:
				a.label_at("Push the right stick", Vector2(mid, a.size.y - 25), 340, 21, CompendiumArt.FAINT)
			for i in 5:
				var c := UiText.control(["Glove (top left)", "Blocker (top right)", "Left pad (low left)", "Right pad (low right)", "Five-hole"][i])
				var at := a.net_spot(i)
				a.label_at(["Glove", "Blocker", "Left pad", "Right pad", "Five-hole"][i], at + Vector2(0, 27), 130, 22, CompendiumArt.SEPIA)
				a.label_at(UiText.keys(c, _dev).replace("|", " or ").replace("RS ", ""), at + Vector2(0, 54), 190, 20, CompendiumArt.RUBRIC)
		"rink":
			a.label_at("Blue, red, blue: the lines", Vector2(mid, a.size.y - 57), 330, 21, CompendiumArt.FAINT)
			a.label_at("Dashed: an icing", Vector2(mid, a.size.y - 28), 330, 21, CompendiumArt.FAINT)
	return a


# --- tools ---

## Panels whose words need more room than they have: ["BARBARIAN: 580 of 560", ...] (flow_check, after a frame or two).
func overflow() -> Array[String]:
	var out: Array[String] = []
	for b in _boxes:
		if not b.has_meta("room"):
			continue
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
