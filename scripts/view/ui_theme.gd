class_name UiTheme
extends RefCounted
## The one look of everything flat on screen: a single Theme (make()) that Hud and Menus put on their root Control,
## and the colours and builders the screens share. Night-blue panels edged in steel, frost white words, warm torchlight
## gold on whatever has focus, the two teams' colours (blue, orange: docs/CONTRACTS.md) on their names. Headings and
## buttons are set in a serif (the system's Palatino, else another serif with lining figures, else Godot's own font): a little fantasy, still
## readable from the couch.

const NIGHT := Color(0.035, 0.06, 0.11)
const NIGHT_LIGHT := Color(0.075, 0.12, 0.2)
const STEEL := Color(0.64, 0.72, 0.82)
const FROST := Color(0.62, 0.88, 1.0)
const TEXT := Color(0.94, 0.97, 1.0)
const DIM := Color(0.63, 0.71, 0.8)
const GOLD := Color(1.0, 0.78, 0.36)
const EMBER := Color(1.0, 0.46, 0.22)
const SHADE := Color(0.01, 0.02, 0.05, 0.6)   # the dim over the rink behind a menu
# Team colours (the 3D views use the contract's exact ones; words use these lighter tints of them, which read better
# on the dark panels).
const TEAM_3D := [Color(0.2, 0.55, 1.0), Color(1.0, 0.45, 0.1)]
const TEAM_TEXT := [Color(0.42, 0.7, 1.0), Color(1.0, 0.56, 0.24)]

# Font sizes (canvas units: the project stretches 1600 x 900 to the window).
const F_TITLE := 118
const F_H1 := 50
const F_H2 := 30
const F_BODY := 22
const F_SMALL := 18
const F_BUTTON := 28
const F_SCORE := 40
const F_BANNER := 74
const F_TOAST := 34

const SERIF_NAMES := ["Palatino Linotype", "Book Antiqua", "URW Palladio L", "P052", "TeX Gyre Pagella", "Cambria",
		"DejaVu Serif", "Liberation Serif", "Noto Serif", "serif"]

# The oak and ice look (#219, the owner's pick of three mock-ups: "go with 1, it looks slick af"; docs/ui/concepts):
# painted pieces in assets/ui, stretched round any size by 9-slice (only their plain middles stretch), and a bundled
# bold face (Fira Sans Bold, SIL OFL: assets/fonts) so it looks the same on every PC and the Steam Deck.
const UI_DIR := "res://assets/ui/"
const FONT_PATH := "res://assets/fonts/FiraSans-Bold.ttf"
const WOOD_TEXT := Color(0.97, 0.94, 0.86)     # words on a plank: warm snow white
const WOOD_FOCUS := Color(1.0, 0.95, 0.72)     # on the lit plank
const CARVED := Color(0.24, 0.13, 0.06)        # the title, as if carved into the beam
const SPRUCE := Color(0.04, 0.07, 0.11, 0.86)  # the front menu's dark column
# #222: the small parts in the same wood and iron (a plank's painted corners don't fit them).
const OAK := Color(0.2, 0.12, 0.07)            # dark oak
const OAK_LIGHT := Color(0.3, 0.19, 0.1)
const IRON := Color(0.55, 0.56, 0.6)
const AMBER := Color(1.0, 0.7, 0.3)            # lantern light: focus

static var _theme: Theme
static var _serif: Font


static func team(t: int) -> Color:
	return TEAM_TEXT[clampi(t, 0, 1)]


static func team_3d(t: int) -> Color:
	return TEAM_3D[clampi(t, 0, 1)]


## The headings' and buttons' font: the bundled Fira Sans Bold (#219); a bold system serif if it's missing.
static func serif() -> Font:
	if _serif == null and ResourceLoader.exists(FONT_PATH):
		_serif = load(FONT_PATH) as Font
	if _serif == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(SERIF_NAMES)
		f.font_weight = 700
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_serif = f
	return _serif


static func box(fill: Color, border: Color, width: int = 2, radius: int = 6, pad: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


## A painted piece (assets/ui/<name>.png) stretched by 9-slice: margins (left, top, right, bottom) in the
## picture's pixels stay as painted; content: the inner padding for what sits on it. null if the picture is missing
## (a tool run before the import): the caller keeps the flat box.
static func wood(name: String, margins: Array, content: Array, mod: Color = Color.WHITE) -> StyleBoxTexture:
	var path := UI_DIR + name + ".png"
	if not ResourceLoader.exists(path):
		return null
	var s := StyleBoxTexture.new()
	s.texture = load(path)
	s.texture_margin_left = margins[0]
	s.texture_margin_top = margins[1]
	s.texture_margin_right = margins[2]
	s.texture_margin_bottom = margins[3]
	s.content_margin_left = content[0]
	s.content_margin_top = content[1]
	s.content_margin_right = content[2]
	s.content_margin_bottom = content[3]
	s.modulate_color = mod
	return s


## A card's frame (#222): the oak panel at half size; tint shades it toward a team's colour (a person's card).
static func card_box(tint: Color = Color.WHITE) -> StyleBox:
	return wood("card", [58, 43, 58, 28], [20, 16, 20, 12], tint)


## A field to type in (#222): dark oak, iron edged; focus: amber.
static func field(focus: bool) -> StyleBoxFlat:
	return box(Color(0.1, 0.06, 0.035, 0.97), AMBER if focus else Color(IRON, 0.8), 3 if focus else 2, 5, 12)


## The lantern hung on the focused button (#219), or null.
static func lantern() -> Texture2D:
	return load(UI_DIR + "lantern.png") if ResourceLoader.exists(UI_DIR + "lantern.png") else null


static func _glow() -> StyleBoxFlat:
	var s := box(Color(0, 0, 0, 0), GOLD, 3, 6, 12)
	s.draw_center = false
	s.shadow_color = Color(GOLD, 0.45)
	s.shadow_size = 10
	s.set_expand_margin_all(2)
	return s


## The Theme. Built once; every screen shares it.
static func make() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = F_BODY
	var sf := serif()
	# Labels
	t.set_color("font_color", "Label", TEXT)
	t.set_font_size("font_size", "Label", F_BODY)
	for v in [["Title", F_TITLE, TEXT, true], ["H1", F_H1, TEXT, true], ["H2", F_H2, TEXT, true], ["Dim", F_BODY, DIM, false],
			["Small", F_SMALL, DIM, false], ["Cap", F_SMALL, TEXT, false], ["Head", F_SMALL, GOLD, true]]:
		t.set_type_variation(v[0], "Label")
		t.set_font_size("font_size", v[0], v[1])
		t.set_color("font_color", v[0], v[2])
		if v[3]:
			t.set_font("font", v[0], sf)
	t.set_constant("outline_size", "Title", 14)
	t.set_color("font_outline_color", "Title", Color(0.1, 0.35, 0.6, 0.6))
	t.set_constant("outline_size", "H1", 6)
	t.set_color("font_outline_color", "H1", Color(0, 0, 0, 0.5))
	# Words drawn straight over the match (score, banners, toasts, tags): a dark outline instead of a panel.
	t.set_type_variation("Over", "Label")
	t.set_font_size("font_size", "Over", F_BODY)
	t.set_color("font_color", "Over", TEXT)
	t.set_constant("outline_size", "Over", 8)
	t.set_color("font_outline_color", "Over", Color(0, 0, 0, 0.85))
	t.set_type_variation("OverSerif", "Over")
	t.set_font("font", "OverSerif", sf)
	t.set_constant("outline_size", "OverSerif", 12)
	# Panels: night blue, edged in steel.
	var panel := box(Color(NIGHT, 0.95), Color(STEEL, 0.75), 2, 10, 24)
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 14
	# #219: a dark oak frame with iron corners and snow along its top.
	var oak := wood("panel", [116, 86, 116, 56], [44, 24, 44, 18])
	t.set_stylebox("panel", "PanelContainer", oak if oak != null else panel)
	# The title's icy beam and the subtitle's small plank (the front menu, #219).
	t.set_type_variation("Beam", "PanelContainer")
	var beam := wood("beam", [150, 70, 150, 120], [70, 14, 70, 92])
	t.set_stylebox("panel", "Beam", beam if beam != null else StyleBoxEmpty.new())
	t.set_type_variation("Plank", "PanelContainer")
	var pl := wood("plank", [80, 30, 80, 24], [40, 14, 40, 12])
	t.set_stylebox("panel", "Plank", pl if pl != null else StyleBoxEmpty.new())
	t.set_type_variation("Header", "PanelContainer")   # #567: a screen's title
	var hd := wood("plank", [80, 30, 80, 24], [92, 5, 92, 5], Color(1.35, 1.28, 1.2))
	t.set_stylebox("panel", "Header", hd if hd != null else box(Color(OAK, 0.95), IRON, 2, 5, 12))
	t.set_type_variation("Card", "PanelContainer")
	# #222: a card is the panel's oak frame made small (assets/ui/card.png, half size).
	var card := card_box()
	t.set_stylebox("panel", "Card", card if card != null else box(Color(NIGHT_LIGHT, 0.92), Color(STEEL, 0.3), 2, 8, 14))
	t.set_type_variation("HudPanel", "PanelContainer")
	t.set_stylebox("panel", "HudPanel", box(Color(OAK, 0.85), Color(IRON, 0.7), 2, 6, 10))
	t.set_type_variation("Keycap", "PanelContainer")
	var cap := box(Color(OAK_LIGHT, 1.0), Color(IRON, 0.9), 2, 4, 3)
	cap.content_margin_left = 9
	cap.content_margin_right = 9
	cap.border_width_bottom = 4
	t.set_stylebox("panel", "Keycap", cap)
	t.set_type_variation("Padcap", "PanelContainer")
	var pcap := box(Color(OAK, 1.0), Color(FROST, 0.8), 2, 14, 3)
	pcap.content_margin_left = 10
	pcap.content_margin_right = 10
	t.set_stylebox("panel", "Padcap", pcap)
	# Buttons: serif words; focus is a torchlight-gold glow, a press fills gold.
	t.set_font("font", "Button", sf)
	t.set_font_size("font_size", "Button", F_BUTTON)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", GOLD.lightened(0.35))
	t.set_color("font_pressed_color", "Button", NIGHT)
	t.set_color("font_hover_pressed_color", "Button", NIGHT)
	t.set_color("font_disabled_color", "Button", Color(DIM, 0.6))
	var flat := {"normal": box(Color(NIGHT_LIGHT, 0.94), Color(STEEL, 0.45)),
			"hover": box(Color(0.12, 0.18, 0.28, 0.97), Color(STEEL, 0.9)), "pressed": box(GOLD, Color.WHITE),
			"disabled": box(Color(NIGHT, 0.6), Color(STEEL, 0.15))}
	# #219: oak planks with iron corners and icicles; focus lays the lantern-lit plank over it (Button draws its
	# focus box before its words), a press darkens the lit one.
	var m := [80, 30, 80, 24]
	var c := [26, 10, 26, 10]
	var planks := {"normal": wood("plank", m, c), "hover": wood("plank", m, c, Color(1.18, 1.12, 1.05)),
			"pressed": wood("plank_lit", m, c, Color(0.8, 0.72, 0.62)), "disabled": wood("plank", m, c, Color(0.55, 0.55, 0.6, 0.7))}
	for st in flat:
		t.set_stylebox(st, "Button", planks[st] if planks[st] != null else flat[st])
	var lit := wood("plank_lit", m, c)
	t.set_stylebox("focus", "Button", lit if lit != null else _glow())
	if lit != null:
		t.set_color("font_color", "Button", WOOD_TEXT)
		t.set_color("font_hover_color", "Button", Color.WHITE)
		t.set_color("font_focus_color", "Button", WOOD_FOCUS)
		t.set_color("font_pressed_color", "Button", WOOD_FOCUS)
		t.set_color("font_hover_pressed_color", "Button", WOOD_FOCUS)
		t.set_constant("outline_size", "Button", 6)
		t.set_color("font_outline_color", "Button", Color(0.1, 0.05, 0.02, 0.85))
	# A settings row (UiOption, #219): a dark oak board edged in iron, lit amber when in focus.
	t.set_type_variation("Row", "Button")
	t.set_stylebox("normal", "Row", box(Color(0.16, 0.1, 0.06, 0.82), Color(0.42, 0.42, 0.45, 0.6), 2, 4, 8))
	t.set_stylebox("hover", "Row", box(Color(0.22, 0.14, 0.08, 0.9), Color(0.6, 0.6, 0.64, 0.8), 2, 4, 8))
	t.set_stylebox("pressed", "Row", box(Color(0.3, 0.18, 0.08, 0.95), Color(GOLD, 0.9), 2, 4, 8))
	t.set_stylebox("disabled", "Row", box(Color(0.1, 0.07, 0.05, 0.6), Color(0.3, 0.3, 0.32, 0.4), 2, 4, 8))
	var row_lit := box(Color(0.55, 0.3, 0.08, 0.55), Color(1.0, 0.72, 0.3, 0.95), 2, 4, 8)
	row_lit.shadow_color = Color(1.0, 0.62, 0.2, 0.4)
	row_lit.shadow_size = 8
	t.set_stylebox("focus", "Row", row_lit)
	# A small button (the join screen's, for the mouse): the flat boxes, a plank's corners don't fit it.
	t.set_type_variation("Chip", "Button")
	t.set_font_size("font_size", "Chip", F_SMALL + 2)
	# #222: dark oak edged in iron, lit amber in focus.
	var chip_glow := box(Color(0.5, 0.28, 0.08, 0.9), AMBER, 2, 5, 6)
	chip_glow.shadow_color = Color(AMBER, 0.45)
	chip_glow.shadow_size = 8
	t.set_stylebox("focus", "Chip", chip_glow)
	t.set_color("font_color", "Chip", WOOD_TEXT)
	t.set_color("font_focus_color", "Chip", WOOD_FOCUS)
	t.set_color("font_pressed_color", "Chip", OAK)
	t.set_color("font_hover_pressed_color", "Chip", OAK)
	var chips := {"normal": box(Color(OAK, 0.95), Color(IRON, 0.8), 2, 5), "hover": box(Color(OAK_LIGHT, 0.97), Color(IRON, 1.0), 2, 5),
			"pressed": box(AMBER, Color.WHITE, 2, 5), "disabled": box(Color(OAK, 0.5), Color(IRON, 0.3), 2, 5)}
	for st in ["normal", "hover", "pressed", "disabled"]:
		var b := chips[st] as StyleBoxFlat
		b.set_content_margin_all(6)
		b.content_margin_left = 14
		b.content_margin_right = 14
		t.set_stylebox(st, "Chip", b)
	# Bars
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.5), Color(STEEL, 0.25), 1, 3, 0))
	t.set_stylebox("fill", "ProgressBar", box(FROST, FROST, 0, 3, 0))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	_theme = t
	return t


# --- builders ---

static func label(text: String, variation: String = "", color: Variant = null) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	if color != null:
		l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A small gold-edged tag (#392: "BEGINNER FRIENDLY" on a class), its words at `px`.
static func tag(text: String, px: int = F_SMALL, ink: Color = GOLD) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var b := box(Color(0.06, 0.04, 0.02, 0.85), Color(ink, 0.9), 2, 10, 2)
	b.content_margin_left = 10
	b.content_margin_right = 10
	p.add_theme_stylebox_override("panel", b)
	var l := label(text, "", ink)
	l.add_theme_font_size_override("font_size", px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.set_meta("tag", text)
	return p


## A label drawn straight over the match (outlined), at this size. serif: the headings' font (banners, the score).
static func over(text: String, size: int, color: Color = TEXT, serif_font: bool = false) -> Label:
	var l := label(text, "OverSerif" if serif_font else "Over", color)
	l.add_theme_font_size_override("font_size", size)
	return l


## One key or button: a small box with its name. pad: a gamepad button (round, frost line).
static func keycap(text: String, pad: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Padcap" if pad else "Keycap"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(text, "Cap")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## "A|B" -> the two caps; "" -> nothing.
static func keycaps(keys: String, pad: bool = false) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 5)
	for part in keys.split("|", false):
		h.add_child(keycap(part, pad))
	return h


## A prompt: caps for the keyboard and the gamepad, then what they do ("[Space] (A)  Join").
static func prompt(what: String, key: String, pad_btn: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	if key != "":
		h.add_child(keycaps(key))
	if pad_btn != "":
		h.add_child(keycaps(pad_btn, true))
	h.add_child(label(what, "Small", TEXT))
	return h


static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", sep)
	return v


## A thin line across (gold by default: under a title).
static func rule(color: Color = Color(GOLD, 0.55), width: int = 0) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(width, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width > 0:
		r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return r
