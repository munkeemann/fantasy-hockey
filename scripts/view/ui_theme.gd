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
const F_BANNER := 78
const F_TOAST := 34

const SERIF_NAMES := ["Palatino Linotype", "Book Antiqua", "URW Palladio L", "P052", "TeX Gyre Pagella", "Cambria",
		"DejaVu Serif", "Liberation Serif", "Noto Serif", "serif"]

static var _theme: Theme
static var _serif: Font


static func team(t: int) -> Color:
	return TEAM_TEXT[clampi(t, 0, 1)]


static func team_3d(t: int) -> Color:
	return TEAM_3D[clampi(t, 0, 1)]


## The headings' and buttons' font: a bold system serif (Godot's own font where the system has none).
static func serif() -> Font:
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
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", box(Color(NIGHT_LIGHT, 0.92), Color(STEEL, 0.3), 2, 8, 14))
	t.set_type_variation("HudPanel", "PanelContainer")
	t.set_stylebox("panel", "HudPanel", box(Color(NIGHT, 0.8), Color(STEEL, 0.55), 2, 8, 10))
	t.set_type_variation("Keycap", "PanelContainer")
	var cap := box(Color(NIGHT_LIGHT, 1.0), Color(STEEL, 0.9), 2, 5, 3)
	cap.content_margin_left = 9
	cap.content_margin_right = 9
	cap.border_width_bottom = 4
	t.set_stylebox("panel", "Keycap", cap)
	t.set_type_variation("Padcap", "PanelContainer")
	var pcap := box(Color(NIGHT_LIGHT, 1.0), Color(FROST, 0.9), 2, 14, 3)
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
	t.set_stylebox("normal", "Button", box(Color(NIGHT_LIGHT, 0.94), Color(STEEL, 0.45)))
	t.set_stylebox("hover", "Button", box(Color(0.12, 0.18, 0.28, 0.97), Color(STEEL, 0.9)))
	t.set_stylebox("pressed", "Button", box(GOLD, Color.WHITE))
	t.set_stylebox("disabled", "Button", box(Color(NIGHT, 0.6), Color(STEEL, 0.15)))
	t.set_stylebox("focus", "Button", _glow())
	# A small button (the join screen's, for the mouse).
	t.set_type_variation("Chip", "Button")
	t.set_font_size("font_size", "Chip", F_SMALL + 2)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var b := (t.get_stylebox(st, "Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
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
