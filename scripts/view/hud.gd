class_name Hud
extends CanvasLayer
## What's drawn flat over the match, once over the whole window (above the split-screen views and their crosshairs):
## the score with each team's faction name in its colour, the clock (OT in overtime, PRACTICE in practice), the
## faceoff countdown, the GOAL banner with the scorer, short toasts (SAVE, POST, BIG HIT ...), and in practice a strip
## of the controls along the bottom. Each person's own bits (crosshair, power, stamina, name tags) are CrossHair's, on
## their own view. The menus are Menus'. The look is UiTheme's.

const BANNER_DY := -236.0      # the banner's top, from the middle of the screen
const BANNER_H := 96.0
const SUB_H := 40.0
const TOAST_DY := -92.0
const TOAST_H := 48.0

var _root: Control
var _match_ui: Control
var _names: Array[Label] = []
var _scores: Array[Label] = []
var _clock: Label
var _banner: Label
var _banner_sub: Label
var _banner_t := 0.0
var _count: Label
var _toast: Label
var _toast_t := 0.0
var _strip: PanelContainer
var _strip_row: HBoxContainer
var _strip_pad := false
var _strip_ability := ""       # the practice skater's class ability (Skater.ability(); "": none, its row left out; #62)
var _strip_words: Array[String] = []   # what the strip's prompts say (tools)
var practice := false
var drill_text := ""           # practice's Shooting drill: the count of shots, shown where the clock is (#35)


func _ready() -> void:
	layer = 1
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.make()
	add_child(_root)
	_match_ui = Control.new()
	_match_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_match_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_match_ui)
	_build_score()
	_banner = _centre_label(UiTheme.F_BANNER, BANNER_DY, BANNER_H, 1400, true)
	_banner_sub = _centre_label(UiTheme.F_H2, BANNER_DY + BANNER_H - 6.0, SUB_H, 1200, true)
	_count = _centre_label(UiTheme.F_BANNER + 20, BANNER_DY - 10.0, BANNER_H + 20.0, 600, true)
	_count.add_theme_color_override("font_color", UiTheme.GOLD)
	_toast = _centre_label(UiTheme.F_TOAST, TOAST_DY, TOAST_H, 900, true)
	_build_strip()
	show_mode("menu")


func _build_score() -> void:
	var top := PanelContainer.new()
	top.theme_type_variation = "HudPanel"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 10
	_match_ui.add_child(top)
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(row)
	for t in 2:
		var name_l := UiTheme.label("REALM" if t == 0 else "GREENSKINS", "H2", UiTheme.team(t))
		name_l.add_theme_font_size_override("font_size", 26)
		name_l.custom_minimum_size.x = 170
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if t == 0 else HORIZONTAL_ALIGNMENT_LEFT
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_names.append(name_l)
		var score := UiTheme.label("0", "H2", UiTheme.team(t))
		score.add_theme_font_size_override("font_size", UiTheme.F_SCORE + 4)
		score.custom_minimum_size.x = 44
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_scores.append(score)
	row.add_child(_names[0])
	row.add_child(_scores[0])
	_clock = UiTheme.label("3:00", "H2", UiTheme.TEXT)
	_clock.add_theme_font_size_override("font_size", UiTheme.F_SCORE)
	_clock.custom_minimum_size.x = 150
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_clock)
	row.add_child(_scores[1])
	row.add_child(_names[1])


## An outlined line of text across the middle of the screen, `dy` from the centre.
func _centre_label(font: int, dy: float, h: float, w: float, serif_font: bool) -> Label:
	var l := UiTheme.over("", font, UiTheme.TEXT, serif_font)
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.offset_left = -w * 0.5
	l.offset_right = w * 0.5
	l.offset_top = dy
	l.offset_bottom = dy + h
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.visible = false
	_match_ui.add_child(l)
	return l


## Practice's strip of controls along the bottom.
func _build_strip() -> void:
	_strip = PanelContainer.new()
	_strip.theme_type_variation = "HudPanel"
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_strip.visible = false
	_match_ui.add_child(_strip)
	_strip_row = UiTheme.hbox(20)
	_strip.add_child(_strip_row)
	_fill_strip(false, "")


## The strip's prompts: every control, the class ability's row named for the skater's own ability, or left out for a
## skater without one (#62).
func _fill_strip(pad: bool, ability: String) -> void:
	_strip_pad = pad
	_strip_ability = ability
	_strip_words.clear()
	for c in _strip_row.get_children():
		_strip_row.remove_child(c)
		c.queue_free()
	for k in UiText.CONTROLS:
		var what := String(k[0])
		if what == UiText.ABILITY_ROW:
			what = UiText.ability_name(ability)
			if what == "":
				continue
		_strip_words.append(what)
		_strip_row.add_child(UiTheme.prompt(what, "" if pad else k[1], k[2] if pad else ""))
	_strip.offset_left = 0.0
	_strip.offset_right = 0.0
	_strip.offset_top = -12.0
	_strip.offset_bottom = -12.0


## mode: "menu", "lobby", "match", "pause", "over"
func show_mode(mode: String) -> void:
	_match_ui.visible = mode in ["match", "pause", "over"]
	_strip.visible = practice and mode == "match"


## A match starts: the factions' names on the score, practice or not (device: whose controls the strip shows; ability:
## their skater's class ability, Skater.ability()).
func begin(factions: Array, p_practice: bool, device: String = "kb1", ability: String = "") -> void:
	practice = p_practice
	for t in 2:
		_names[t].text = UiText.faction_name(String(factions[t]))
	_banner_t = 0.0
	_toast_t = 0.0
	_banner.visible = false
	_banner_sub.visible = false
	_toast.visible = false
	if device.begins_with("pad") != _strip_pad or ability != _strip_ability:
		_fill_strip(device.begins_with("pad"), ability)
	_strip.visible = practice


func update_match(m: Match) -> void:
	_scores[0].text = str(m.score[0])
	_scores[1].text = str(m.score[1])
	var col := UiTheme.TEXT
	if practice:
		_clock.text = drill_text if drill_text != "" else "PRACTICE"
	elif m.overtime:
		_clock.text = "OT"
		col = UiTheme.GOLD
	else:
		var t := ceili(m.clock)
		_clock.text = "%d:%02d" % [t / 60, t % 60]
	_clock.add_theme_color_override("font_color", col)
	_clock.add_theme_font_size_override("font_size", UiTheme.F_SCORE if _clock.text.length() <= 5 else 26)
	# The faceoff countdown, while nothing bigger is up.
	var counting := m.phase == Match.Phase.FACEOFF and m.faceoff_t > 0.0 and _banner_t <= 0.0
	_count.visible = counting
	if counting:
		var n := ceili(m.faceoff_t)
		_count.text = str(n)
		_count.modulate.a = 0.35 + 0.65 * clampf(m.faceoff_t - float(n - 1), 0.0, 1.0)   # each number fades as its second runs


## A big word (GOAL!) with a line under it, for secs.
func banner(text: String, color: Color, sub: String = "", sub_color: Color = UiTheme.TEXT, secs: float = 2.6) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner_sub.text = sub
	_banner_sub.add_theme_color_override("font_color", sub_color)
	_banner_t = secs
	_banner.visible = true
	_banner_sub.visible = sub != ""


func toast(text: String, color: Color = Color.WHITE, secs: float = 0.9) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast_t = secs
	_toast.visible = true


func _process(dt: float) -> void:
	tick(dt)


## The banner and toast fade (tools step it by hand).
func tick(dt: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= dt
		var a := clampf(_banner_t * 2.0, 0.0, 1.0)
		_banner.modulate.a = a
		_banner_sub.modulate.a = a
		if _banner_t <= 0.0:
			_banner.visible = false
			_banner_sub.visible = false
	if _toast_t > 0.0:
		_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t * 3.0, 0.0, 1.0)
		if _toast_t <= 0.0:
			_toast.visible = false


## For tools: what the match HUD says now.
func match_state() -> Dictionary:
	return {"visible": _match_ui.visible, "names": [_names[0].text, _names[1].text],
			"score": [_scores[0].text, _scores[1].text], "clock": _clock.text, "banner": _banner.text if _banner.visible else "",
			"sub": _banner_sub.text if _banner_sub.visible else "", "count": _count.text if _count.visible else "",
			"toast": _toast.text if _toast.visible else "", "strip": _strip.visible, "strip_words": _strip_words.duplicate()}
