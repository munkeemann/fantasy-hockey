class_name Hud
extends CanvasLayer
## What's drawn flat over the match, once over the whole window (above the split-screen views and their crosshairs):
## the score with each team's faction name in its colour, the clock (OT in overtime, PRACTICE in practice), the
## faceoff countdown, the GOAL banner with the scorer, short toasts (SAVE, POST, BIG HIT ...: at the top of each person's
## picture, under the score panel, clear of the net they aim at, #464), and in practice the
## controls in two columns down the left and right edges (#57; they fade once play is on, #464), and during a goal's replay (#89) a REPLAY mark in the top
## left corner with what skips it along the bottom. Each person's own bits (crosshair, power, stamina, name tags) are CrossHair's, on
## their own view. While a person holds Back / Tab in a match the box score is up over it all (#295, show_board), the
## big words under it put away. The menus are Menus'. The look is UiTheme's.

const BANNER_DY := -236.0      # the banner's top, from the middle of the screen
const BANNER_H := 96.0
const SUB_H := 40.0
const TOAST_H := 48.0
const TOAST_TOP := 8.0         # #464: a toast's gap from the top of its picture ...
const TOAST_GAP := 6.0         # ... and under whatever is up there already (the score panel, the draw's prompt)
const TOAST_SPLIT := 0.85      # its size in a split-screen picture
const ANSWER_SECS := 1.0       # s a toast answering a person's own press (TOO FAR) stays at least ...
const POP_T := 0.2             # ... and the s it takes to settle from POP times its size
const POP := 1.45
const KEYS_SECS := 10.0        # #464: s of play practice's columns stay up after a drill starts ...
const KEYS_BACK := 5.0         # ... and after the pause menu
const KEYS_FADE := 0.8         # the last s of it, fading
const DRAW_DY := 98.0          # #299: the faceoff's prompt, from the top of its person's picture: under the score panel

var _root: Control
var _match_ui: Control
var _mid: Control              # the words across the middle (banner, count, toast): away while the board is up
var _board_panel: PanelContainer   # #295: the box score, held
var board: ScoreBoard
var _names: Array[Label] = []
var _scores: Array[Label] = []
var _clock: Label
var _banner: Label
var _banner_sub: Label
var _banner_t := 0.0
var _trick: Array = []         # #300: the HAT TRICK! banner waiting behind GOAL!: [s left, colour, who, goals]
var _count: Label
var pictures := Callable()     # #464: Game's: each person's picture now, [[skater id, its Rect2, its corner tag's Rect2], ...]
var _toasts := {}              # skater id (-1: the whole window) -> {label, t: s left, age, answer}
var _toast_last := ""          # the last one said (tools)
const SIDE_MARGIN := 16.0      # practice's control columns: their gap from the screen's edge

var _sides: Array[PanelContainer] = []   # practice's control columns: left (moving, the stick), right (moves, camera)
var _side_grids: Array[GridContainer] = []
var _keys_left := 0.0          # #464: s of play the columns are still up
var _mode := "menu"            # show_mode's
var _strip_dev := "kb1"
var _strip_l3 := false        # #109: whether the strip was filled with L3 as the puck cam (Settings "l3_puck_cam")
var _strip_ver := -1          # ... and with which buttons (#550, Binds.version)
var _strip_ability := ""       # the practice skater's class ability (Skater.ability(); "": none, its row left out; #62)
var _strip_goalie := false     # the columns show a goalie's controls (#103: UiText.GOALIE_SIDES)
var _strip_extra: Array = []   # rows a drill adds to the left column (#199: the One-timer row in Tip-ins and One-timers)
var _strip_words: Array[String] = []   # what the strip's prompts say (tools)
var practice := false
var drill_text := ""           # practice's Shooting drill: the count of shots, shown where the clock is (#35)
var _replay: Label             # the goal replay's mark (#89) ...
var _replay_hint: Label        # ... and what skips it
var _replay_t := 0.0           # (the mark's red dot blinks)
var _draws: Array[HBoxContainer] = []   # #299: the faceoff's prompt, one over each person taking the draw
var _draws_for: Array = []     # ... who they're for now, [[their picture (a Rect2), their device], ...] (draw_prompts)
var _tut: PanelContainer       # #398: the tutorial lesson's card, top left (tutorial_card)
var _tut_key := ""             # (what it shows now: rebuilt only when that changes)
var _tut_lines: Array[String] = []   # what it says (tools)
const TUT_W := 470.0           # the card's width
const TUT_TOP := 96.0          # its top: under the score panel's row (a 1280 px window's score panel reaches x 315)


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
	_mid = Control.new()
	_mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_match_ui.add_child(_mid)
	_build_score()
	_banner = _centre_label(UiTheme.F_BANNER, BANNER_DY, BANNER_H, 1400, true)
	_banner_sub = _centre_label(UiTheme.F_H2, BANNER_DY + BANNER_H - 6.0, SUB_H, 1200, true)
	_count = _centre_label(UiTheme.F_BANNER + 20, BANNER_DY - 10.0, BANNER_H + 20.0, 600, true)
	_count.add_theme_color_override("font_color", UiTheme.GOLD)
	_build_replay()
	_build_strip()
	_build_board()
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


## The box score held over the match (#295), under the score and the clock: the whole window in split screen too (a cell
## is too small to read it in on a Steam Deck).
func _build_board() -> void:
	_board_panel = PanelContainer.new()
	_board_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_panel.set_anchors_preset(Control.PRESET_CENTER)
	_board_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_board_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_board_panel.offset_top = 30.0
	_board_panel.offset_bottom = 30.0
	_board_panel.modulate.a = 0.95
	_board_panel.visible = false
	board = ScoreBoard.new()
	var col := UiTheme.vbox(0)
	var title := UiTheme.label("SCOREBOARD", "H2", UiTheme.WOOD_TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	col.add_child(board)
	_board_panel.add_child(ScoreBoard.framed(col, 6))
	_match_ui.add_child(_board_panel)


## The box score is up (a person holds Back / Tab), or not.
func show_board(on: bool, m: Match = null, tags: Dictionary = {}) -> void:
	on = on and m != null
	if on:
		board.show_match(m, tags)
	if on != _board_panel.visible:
		_board_panel.visible = on
		_mid.visible = not on


func board_up() -> bool:
	return _board_panel.visible and _match_ui.visible


## The goal replay's mark, top left, and its hint along the bottom (#89).
func _build_replay() -> void:
	_replay = UiTheme.over("REPLAY", UiTheme.F_H1, UiTheme.EMBER, true)
	_replay.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_replay.position = Vector2(36.0, 22.0)
	_replay.visible = false
	_match_ui.add_child(_replay)
	_replay_hint = UiTheme.over("Any button skips", UiTheme.F_SMALL, UiTheme.DIM, false)
	_replay_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_replay_hint.offset_left = -300.0
	_replay_hint.offset_right = 300.0
	_replay_hint.offset_top = -64.0
	_replay_hint.offset_bottom = -30.0
	_replay_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replay_hint.visible = false
	_match_ui.add_child(_replay_hint)


## The goal replay is on or off (#89): its mark and hint; the GOAL banner fades out quickly as it starts.
func show_replay(on: bool, skips: bool = true) -> void:
	_replay.visible = on
	_replay_hint.visible = on and skips   # (#349: a recorded match has its own buttons there)
	_replay_t = 0.0
	_replay.modulate.a = 1.0
	if on:
		_trick = []
		_banner_t = minf(_banner_t, 0.3)
		_count.visible = false


## "Any button skips" alone (#485): over the scorer's celebration and the end of a match.
func show_skip(on: bool) -> void:
	if not _replay.visible:
		_replay_hint.visible = on


## The faceoff's prompt (#299, the owner: "LS is direction and X is still to win"), high in the picture of each person who
## takes the draw, from the line-up to the tap: their stick, AIM THE PUCK, their button, ON NOW! (gold, as NOW! is).
## who: [[the person's picture on screen (canvas units), their device], ...]; [] takes them away.
func draw_prompts(who: Array) -> void:
	if who == _draws_for:
		return
	_draws_for = who.duplicate(true)
	for h in _draws:
		h.queue_free()
	_draws.clear()
	for w in who:
		var h := UiTheme.hbox(10)
		for part in [["Skate", "AIM THE PUCK", UiTheme.TEXT], ["Stick check / deke", "ON NOW!", UiTheme.GOLD]]:
			h.add_child(UiTheme.keycaps(UiText.keys(UiText.control(part[0]), w[1]), UiText.is_pad(w[1])))
			var l := UiTheme.over(part[1], UiTheme.F_BODY, part[2], true)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(l)
		_match_ui.add_child(h)
		var sz := h.get_combined_minimum_size()
		var r: Rect2 = w[0]
		h.position = Vector2(r.get_center().x - sz.x * 0.5, r.position.y + DRAW_DY).round()
		h.size = sz
		_draws.append(h)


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
	_mid.add_child(l)
	return l


## Practice's controls (#57, the owner: "List buttons actions during practice mode along the left and right side of the
## screen instead of along the bottom. That space is currently over flowing and hard to read."): two columns down the
## edges, vertically centred, one action a line (its button, then its name), UiText.PRACTICE_SIDES.
func _build_strip() -> void:
	for side in 2:
		var p := PanelContainer.new()
		p.theme_type_variation = "HudPanel"
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.set_anchors_preset(Control.PRESET_CENTER_LEFT if side == 0 else Control.PRESET_CENTER_RIGHT)
		p.grow_horizontal = Control.GROW_DIRECTION_END if side == 0 else Control.GROW_DIRECTION_BEGIN
		p.grow_vertical = Control.GROW_DIRECTION_BOTH
		p.visible = false
		_match_ui.add_child(p)
		var g := GridContainer.new()
		g.columns = 2
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_theme_constant_override("h_separation", 12)
		# 5 (10 before #216): seven rows a column (backwards skating's added one) stay clear of the GOAL banner
		g.add_theme_constant_override("v_separation", 5)
		p.add_child(g)
		_sides.append(p)
		_side_grids.append(g)
	_fill_strip("kb1", "")


## Fills both columns with this device's buttons: every control, the class ability's row named for
## the skater's own ability, or left out for a skater without one (#62).
func _fill_strip(dev: String, ability: String, goalie: bool = false, extra: Array = []) -> void:
	var pad := Binds.is_pad(dev)
	_strip_dev = dev
	_strip_ver = Binds.version
	_strip_ability = ability
	_strip_goalie = goalie
	_strip_extra = extra.duplicate()
	_strip_l3 = bool(Settings.val("l3_puck_cam"))
	_strip_words.clear()
	for side in 2:
		var g := _side_grids[side]
		for c in g.get_children():
			g.remove_child(c)
			c.queue_free()
		var rows: Array = (UiText.GOALIE_SIDES if goalie else UiText.PRACTICE_SIDES)[side]
		if side == 0 and not goalie:
			rows = rows + extra
		for what in rows:
			var row := UiText.control(what)
			if row.is_empty():
				continue
			var shown := UiText.practice_words(String(row[0]))
			if shown == UiText.ABILITY_ROW:
				shown = UiText.ability_name(ability)
				if shown == "":
					continue
			_strip_words.append(shown)
			var keys := UiText.keys(row, dev)
			var caps := UiTheme.keycaps(keys, pad)
			if keys == "":   # #109: L3 switched off in Settings
				caps.add_child(UiTheme.label(UiText.cam_off(dev), "Dim"))
			caps.alignment = BoxContainer.ALIGNMENT_END   # the buttons line up against the names
			caps.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # (beside a name on two lines too)
			g.add_child(caps)
			var name_l := UiTheme.label(shown, "", UiTheme.TEXT)
			name_l.add_theme_font_size_override("font_size", UiTheme.F_SMALL + 1)
			name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			g.add_child(name_l)
		# Fit the new contents: against its edge, centred up and down.
		var p := _sides[side]
		var sz := p.get_combined_minimum_size()
		p.offset_top = -sz.y * 0.5
		p.offset_bottom = sz.y * 0.5
		p.offset_left = SIDE_MARGIN if side == 0 else -SIDE_MARGIN - sz.x
		p.offset_right = p.offset_left + sz.x


func _show_sides(on: bool) -> void:
	on = on and (_tut == null or not _tut.visible)   # (#398: a lesson's card instead)
	var a := keys_alpha()
	for p in _sides:
		p.visible = on and a > 0.0
		p.modulate.a = a


## Settings' "practice_keys": "fade" (also when there is no such setting), "stay" or "off".
static func keys_mode() -> String:
	return String(Settings.values.get("practice_keys", "fade"))


## How much of practice's columns shows now (#464): all of it for KEYS_SECS of play, then they fade.
func keys_alpha() -> float:
	match keys_mode():
		"off":
			return 0.0
		"stay":
			return 1.0
	return clampf(_keys_left / KEYS_FADE, 0.0, 1.0)


## Settings changed (#109), or somebody's buttons (#550): practice's columns again; the other prompts follow by themselves.
func settings_changed() -> void:
	_show_sides(practice and _mode == "match")
	_draws_for = []
	_tut_key = "?"
	if bool(Settings.val("l3_puck_cam")) != _strip_l3 or _strip_ver != Binds.version:
		_fill_strip(_strip_dev, _strip_ability, _strip_goalie, _strip_extra)


## mode: "menu", "lobby", "match", "pause", "over"
func show_mode(mode: String) -> void:
	_match_ui.visible = mode in ["match", "pause", "over"]
	if mode == "match":
		_keys_left = maxf(_keys_left, KEYS_BACK)   # (the pause menu has a card of its own with every control)
	_mode = mode
	_show_sides(practice and mode == "match")
	if mode != "match":
		show_board(false)


## A match starts: the factions' names on the score, practice or not (device: whose controls the strip shows; ability:
## their skater's class ability, Skater.ability(); goalie: they play a goalie, #103: its controls instead; extra: rows a
## drill adds to the left column, #199).
func begin(factions: Array, p_practice: bool, device: String = "kb1", ability: String = "", goalie: bool = false,
		extra: Array = []) -> void:
	practice = p_practice
	for t in 2:
		_names[t].text = UiText.faction_name(String(factions[t]))
	_banner_t = 0.0
	_trick = []
	_keys_left = KEYS_SECS
	show_replay(false)
	_banner.visible = false
	_banner_sub.visible = false
	for id in _toasts:
		(_toasts[id].label as Label).queue_free()
	_toasts.clear()
	show_board(false)
	if device != _strip_dev or _strip_ver != Binds.version or ability != _strip_ability or goalie != _strip_goalie \
			or bool(Settings.val("l3_puck_cam")) != _strip_l3 or extra != _strip_extra:
		_fill_strip(device, ability, goalie, extra)
	_show_sides(practice)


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


## A hat trick (#300): GOAL! as ever, then HAT TRICK! in gold as the hats come down, its scorer and their goals under it.
## won: it won the match in overtime, which is said first (#485).
func hat_trick(color: Color, who: String, goals: int, won: bool = false) -> void:
	banner("OVERTIME WINNER" if won else "GOAL!", color, who, color, 1.8 if won else 1.2)
	_trick = [1.5 if won else 0.9, color, who, goals]


## A short word at the top of the picture of each of `who` (skater ids; [] everybody): in split screen only theirs, one
## picture always (the caller has asked already whether it's for this screen). `answer`: it answers that person's own
## press (TOO FAR, SILENCED), so it pops in and stays ANSWER_SECS at least.
func toast(text: String, color: Color = Color.WHITE, secs: float = 0.9, who: Array = [], answer: bool = false) -> void:
	var pics := _pictures()
	for p in pics:
		if not who.is_empty() and pics.size() > 1 and not who.has(p[0]):
			continue
		var t: Dictionary = _toasts.get(p[0], {})
		if t.is_empty():
			var l := UiTheme.over("", UiTheme.F_TOAST, UiTheme.TEXT, true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_mid.add_child(l)
			t = {"label": l}
			_toasts[p[0]] = t
		t.t = maxf(secs, ANSWER_SECS) if answer else secs
		t.age = 0.0
		t.answer = answer
		var lb := t.label as Label
		lb.text = text
		lb.add_theme_color_override("font_color", color)
		lb.modulate.a = 1.0
		lb.visible = true
		_toast_last = text
		_place_toast(t, p, pics.size() > 1)


## The pictures toasts go on: each person's (Game's `pictures`); the whole window with nobody playing, in a goal's replay.
func _pictures() -> Array:
	var out: Array = pictures.call() if pictures.is_valid() and not _replay.visible else []
	return out if not out.is_empty() else [[-1, Rect2(Vector2.ZERO, _root.size), Rect2()]]


## At the top of its picture, in the middle: under the score panel, the person's tag and the draw's prompt where they're
## in the way, beside the tutorial's card, no wider than the picture.
func _place_toast(t: Dictionary, pic: Array, split: bool) -> void:
	var l := t.label as Label
	var r: Rect2 = pic[1]
	var font := l.get_theme_font("font")
	var fs := roundi(UiTheme.F_TOAST * (TOAST_SPLIT if split else 1.0))
	var w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var room := r.size.x - 40.0
	if w > room:
		fs = int(fs * room / w)
		w = room
	if l.get_theme_font_size("font_size") != fs:
		l.add_theme_font_size_override("font_size", fs)
	w += 16.0                          # (the outline)
	var box := Rect2(r.get_center().x - w * 0.5, r.position.y + TOAST_TOP, w, TOAST_H)
	if _tut != null and _tut.visible:
		box.position.x = maxf(box.position.x, _tut.get_global_rect().end.x + 12.0)
	var score := (_names[0].get_parent().get_parent() as Control).get_global_rect()
	if score.intersects(r):            # (all of a top picture's at one height, whether or not the word would clear it)
		box.position.y = maxf(box.position.y, score.end.y + TOAST_GAP)
	var over: Array[Rect2] = [pic[2]]
	for h in _draws:
		if not h.is_queued_for_deletion():
			over.append(h.get_global_rect())
	for o in over:                     # (the tag is above the prompt: once down the list is enough)
		if o.has_area() and o.intersects(box):
			box.position.y = o.end.y + TOAST_GAP
	l.position = box.position.round()
	l.size = box.size
	l.pivot_offset = box.size * 0.5
	l.scale = Vector2.ONE * (lerpf(POP, 1.0, ease(clampf(t.age / POP_T, 0.0, 1.0), 0.4)) if t.answer else 1.0)


func _tick_toasts(dt: float) -> void:
	if _toasts.is_empty():
		return
	var pics := _pictures()
	for id in _toasts:
		var t: Dictionary = _toasts[id]
		var l := t.label as Label
		if not l.visible:
			continue
		t.t -= dt
		t.age += dt
		l.modulate.a = clampf(t.t * 3.0, 0.0, 1.0)
		var mine: Array = pics.filter(func(p: Array) -> bool: return p[0] == id)
		if t.t <= 0.0 or mine.is_empty():   # (its picture gone: a replay has the whole window)
			l.visible = false
			continue
		_place_toast(t, mine[0], pics.size() > 1)


func _process(dt: float) -> void:
	tick(dt)


## The banner and toast fade (tools step it by hand).
func tick(dt: float) -> void:
	if _replay.visible:
		_replay_t += dt
		_replay.modulate.a = 1.0 if fmod(_replay_t, 1.2) < 0.85 else 0.45   # a slow blink, like a broadcast's
	if not _trick.is_empty():
		_trick[0] -= dt
		if _trick[0] <= 0.0:
			banner("HAT TRICK!", UiTheme.GOLD, "%s   %d GOALS" % [_trick[2], _trick[3]], _trick[1], 2.4)
			_trick = []
	if _banner_t > 0.0:
		_banner_t -= dt
		var a := clampf(_banner_t * 2.0, 0.0, 1.0)
		_banner.modulate.a = a
		_banner_sub.modulate.a = a
		if _banner_t <= 0.0:
			_banner.visible = false
			_banner_sub.visible = false
	_tick_toasts(dt)
	if practice and _mode == "match" and _keys_left > 0.0:
		_keys_left -= dt
		_show_sides(true)


## For tools: what the match HUD says now.
func match_state() -> Dictionary:
	return {"visible": _match_ui.visible, "names": [_names[0].text, _names[1].text],
			"score": [_scores[0].text, _scores[1].text], "clock": _clock.text, "banner": _banner.text if _banner.visible else "",
			"sub": _banner_sub.text if _banner_sub.visible else "", "count": _count.text if _count.visible else "",
			"toast": _toast_last if not toasts_up().is_empty() else "", "toasts": toasts_up(), "strip": _sides[0].visible and _sides[1].visible,
			"strip_words": _strip_words.duplicate(), "sides": side_rects(), "side_lines": side_lines(), "pad": Binds.is_pad(_strip_dev),
			"draws": draw_lines(), "replay": _replay.visible, "replay_hint": _replay_hint.text if _replay_hint.visible else ""}


## For tools: the toasts up now, whose picture (skater id; -1 the whole window) -> [its words, where they are].
func toasts_up() -> Dictionary:
	var out := {}
	for id in _toasts:
		var l := _toasts[id].label as Label
		if l.visible:
			out[id] = [l.text, Rect2(l.position, l.size)]
	return out


## The tutorial's card (#398), top left: the lesson's name, its two lines, and its goals, each with its buttons (this
## person's device: `pad`), how far along and DONE in gold; goals of a later stage dim; how to skip at the bottom. {}
## takes it away (practice's control columns come back).
func tutorial_card(card: Dictionary, dev: Variant) -> void:
	var pad := UiText.is_pad(dev)
	var key := "" if card.is_empty() else "%s|%s" % [str(card), dev]
	if key == _tut_key:
		return
	_tut_key = key
	if _tut != null:
		_tut.queue_free()
		_tut = null
	_tut_lines.clear()
	if card.is_empty():
		_show_sides(practice and _match_ui.visible)
		return
	_tut = PanelContainer.new()
	_tut.theme_type_variation = "HudPanel"
	_tut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut.position = Vector2(SIDE_MARGIN, TUT_TOP)
	var col := UiTheme.vbox(6)
	col.custom_minimum_size.x = TUT_W
	_tut.add_child(col)
	var title := UiTheme.label(String(card.title), "H2", UiTheme.GOLD)
	col.add_child(title)
	_tut_lines.append(String(card.title))
	for line in card.lines:
		var l := UiTheme.label(String(line), "", UiTheme.TEXT)
		l.add_theme_font_size_override("font_size", UiTheme.F_SMALL)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = TUT_W
		col.add_child(l)
		_tut_lines.append(String(line))
	col.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.5), int(TUT_W)))
	var g := GridContainer.new()
	g.columns = 3
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 6)
	col.add_child(g)
	for goal in card.goals:
		var ink: Color = UiTheme.GOLD if goal.done else (UiTheme.TEXT if goal.now else UiTheme.DIM)
		var keys := []
		for what in goal.keys:
			var row := UiText.control(UiText.SHOOT_ROW if what == "Shoot" else String(what))
			if not row.is_empty():
				keys.append(UiText.keys(row, dev))
		var caps := UiTheme.keycaps("|".join(keys), pad)
		caps.custom_minimum_size.x = 96
		caps.alignment = BoxContainer.ALIGNMENT_END
		g.add_child(caps)
		var words := UiTheme.label(String(goal.text), "", ink)
		words.add_theme_font_size_override("font_size", UiTheme.F_SMALL + 1)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.add_child(words)
		var n := "DONE" if goal.done else ("%.1f / %d s" % [float(goal.have), int(goal.need)] if goal.unit == "s"
				else "%d / %d" % [int(goal.have), int(goal.need)])
		var count := UiTheme.label(n, "", ink)
		count.add_theme_font_size_override("font_size", UiTheme.F_SMALL + 1)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.custom_minimum_size.x = 76
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.add_child(count)
		_tut_lines.append("%s %s: %s" % ["|".join(keys), goal.text, n])
	var skip := UiTheme.label("Pause (%s) to skip the lesson" % ("Start" if pad else "Esc"), "", UiTheme.DIM)
	skip.add_theme_font_size_override("font_size", UiTheme.F_SMALL - 2)
	col.add_child(skip)
	_tut_lines.append(skip.text)
	_match_ui.add_child(_tut)
	_show_sides(false)


## For tools: the tutorial card's lines ([] none) and its rectangle.
func tutorial_lines() -> Array[String]:
	return _tut_lines.duplicate()


func tutorial_rect() -> Rect2:
	return _tut.get_global_rect() if _tut != null else Rect2()


## For tools: the faceoff prompts up now (#299), each as [its words, its rectangle].
func draw_lines() -> Array:
	var out := []
	for h in _draws:
		var bits := []
		for c in h.get_children():
			if c is Label:
				bits.append(c.text)
			else:
				for cap in c.get_children():
					bits.append("(%s)" % (cap.get_child(0) as Label).text)
		out.append([" ".join(PackedStringArray(bits)), h.get_global_rect()])
	return out


## For tools: practice's two control columns, left then right, in canvas units.
func side_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p in _sides:
		out.append(p.get_global_rect())
	return out


## For tools: what each column lists, [[left lines], [right lines]], a line "button(s): name" ("|" between buttons).
func side_lines() -> Array:
	var out := []
	for g in _side_grids:
		var lines := []
		var kids := g.get_children()
		for i in range(0, kids.size() - 1, 2):
			var caps := []
			for cap in kids[i].get_children():
				caps.append(cap.text if cap is Label else (cap.get_child(0) as Label).text)   # (a Label: "L3 off", #109)
			lines.append("%s: %s" % ["|".join(caps), (kids[i + 1] as Label).text])
		out.append(lines)
	return out


## For tools: the other HUD pieces on screen now (the score panel, and the banner, count and toast while up).
func piece_rects() -> Dictionary:
	var out := {"score": (_names[0].get_parent().get_parent() as Control).get_global_rect()}
	for it in [["banner", _banner], ["sub", _banner_sub], ["count", _count], ["replay", _replay],
			["replay_hint", _replay_hint]]:
		if (it[1] as Control).visible:
			# (the words, not their box: the banner's is 1400 px wide, over practice's longer column, the word isn't)
			var l := it[1] as Label
			var r := l.get_global_rect()
			var w := minf(l.get_minimum_size().x, r.size.x)
			out[it[0]] = Rect2(r.get_center().x - w * 0.5, r.position.y, w, r.size.y)
	var up := toasts_up()
	if not up.is_empty():
		out["toast"] = up.values()[0][1]
	return out
