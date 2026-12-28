class_name ScoreBoard
extends VBoxContainer
## The box score as a table (#295): both teams in their colours, each with its goals and its four players, the most
## points first; a person's row lit amber with their tag, bots by their class. The HUD shows it while Back / Tab is held
## in a match (Hud.show_board), the final score has it with the MVP marked (Menus.show_box). It only reads the match.

const HEADS := ["GOALS", "ASSISTS", "SHOTS", "ON GOAL", "KILLS", "BLOCKS", "STEALS", "SAVES"]   # BoxScore.STATS
const NAME_W := 330.0
const COL_W := 104.0
const SCORE_W := 120.0
const ROW_H := 38.0
const FRAME := 14              # the table's room inside an oak panel's posts

var _bands: Array[Dictionary] = []    # per team: {name, score}
var _rows: Array = []                 # per team, four: {panel, name, mvp, cells, points}
var _shown := []                      # what it shows now (a redraw only when that changes)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.make()
	add_theme_constant_override("separation", 4)
	var head := _line()
	add_child(_pad(head))
	head.add_child(_cell("", NAME_W, UiTheme.F_SMALL, UiTheme.GOLD, true))
	for h in HEADS:
		head.add_child(_cell(h, COL_W, UiTheme.F_SMALL, UiTheme.GOLD))
	head.add_child(_cell("SCORE", SCORE_W, UiTheme.F_SMALL + 2, UiTheme.GOLD))
	for t in 2:
		var band := PanelContainer.new()
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.add_theme_stylebox_override("panel", _box(UiTheme.OAK.lerp(UiTheme.team_3d(t), 0.3), UiTheme.team(t)))
		var line := _line()
		band.add_child(line)
		var name_l := _cell("", NAME_W, 26, UiTheme.team(t).lightened(0.25), true)
		var score := _cell("", COL_W, 28, UiTheme.team(t).lightened(0.25))
		line.add_child(name_l)
		line.add_child(score)      # (the team's goals under GOALS, an own goal of the others' among them)
		add_child(band)
		_bands.append({"name": name_l, "score": score})
		var list := []
		for i in 4:
			list.append(_row())
		_rows.append(list)


## `inner` (the table, or a column with it) clear of an oak panel's frame and icicles.
static func framed(inner: Control, top: int = 0) -> MarginContainer:
	var p := MarginContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right", "margin_bottom"]:
		p.add_theme_constant_override(side, FRAME)
	p.add_theme_constant_override("margin_top", top)
	p.add_child(inner)
	return p


static func _line() -> HBoxContainer:
	return UiTheme.hbox(0)


## The heads stand over the rows' cells: the same side margins.
static func _pad(inner: Control) -> MarginContainer:
	var p := MarginContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right"]:
		p.add_theme_constant_override(side, 14)
	p.add_child(inner)
	return p


static func _box(fill: Color, edge: Color, width: int = 2) -> StyleBoxFlat:
	var b := UiTheme.box(fill, edge, width, 4, 0)
	b.content_margin_left = 14
	b.content_margin_right = 14
	return b


static func _cell(text: String, w: float, px: int, color: Color, left: bool = false) -> Label:
	var l := UiTheme.label(text, "H2", color)
	l.add_theme_font_size_override("font_size", px)
	l.custom_minimum_size = Vector2(w, 0.0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _row() -> Dictionary:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.y = ROW_H
	var line := _line()
	p.add_child(line)
	var who := UiTheme.hbox(12)
	who.custom_minimum_size.x = NAME_W
	var name_l := _cell("", 0.0, UiTheme.F_BODY, UiTheme.TEXT, true)
	var mvp := PanelContainer.new()
	mvp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mvp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plate := _box(UiTheme.GOLD, Color(1.0, 0.93, 0.7), 2)
	plate.content_margin_left = 9
	plate.content_margin_right = 9
	mvp.add_theme_stylebox_override("panel", plate)
	mvp.add_child(_cell("MVP", 0.0, UiTheme.F_SMALL, UiTheme.CARVED))
	mvp.visible = false
	who.add_child(name_l)
	who.add_child(mvp)
	line.add_child(who)
	var cells: Array[Label] = []
	for i in HEADS.size():
		var c := _cell("0", COL_W, UiTheme.F_BODY, UiTheme.TEXT)
		cells.append(c)
		line.add_child(c)
	var pts := _cell("0", SCORE_W, UiTheme.F_BODY + 4, UiTheme.WOOD_FOCUS)
	line.add_child(pts)
	add_child(p)
	return {"panel": p, "name": name_l, "mvp": mvp, "cells": cells, "points": pts}


## Match `m` now; tags: skater id -> "P1" for people (on any PC); mvp: the skater marked MVP (-1: nobody).
func show_match(m: Match, tags: Dictionary, mvp: int = -1) -> void:
	var now := [m.box.pack(), m.score.duplicate(), m.factions.duplicate(), tags.duplicate(), mvp, m.get_instance_id(),
			m.skaters.map(func(s: Skater) -> bool: return s.sitting)]
	if now == _shown:
		return
	_shown = now
	for t in 2:
		_bands[t].name.text = UiText.faction_name(String(m.factions[t]))
		_bands[t].score.text = str(m.score[t])
		var ids := m.box.order(t)
		for i in ids.size():
			_fill(_rows[t][i], m, ids[i], String(tags.get(ids[i], "")), ids[i] == mvp)
			# #563: a place nobody plays has no row; one who left keeps his with what he did
			_rows[t][i].panel.visible = not m.sits_out(ids[i]) or m.box.points(ids[i]) > 0


func _fill(r: Dictionary, m: Match, id: int, tag: String, best: bool) -> void:
	var person := tag != ""
	var role := UiText.class_name_of(m.skaters[id].role)
	r.name.text = "%s   %s" % [tag, role] if person else role
	r.name.add_theme_color_override("font_color", UiTheme.WOOD_FOCUS if person else UiTheme.WOOD_TEXT.darkened(0.15))
	r.mvp.visible = best
	var edge := UiTheme.GOLD if best else (UiTheme.AMBER if person else Color(UiTheme.IRON, 0.35))
	r.panel.add_theme_stylebox_override("panel", _box(Color(0.4, 0.23, 0.08, 0.95) if person
			else Color(0.12, 0.075, 0.045, 0.95), edge))
	for i in r.cells.size():
		var c: Label = r.cells[i]
		var n := m.box.count(id, i)
		# (saves are the goalies': a skater's is blank)
		c.text = str(n) if i != BoxScore.SAVES or m.skaters[id].is_goalie() else ""
		c.add_theme_color_override("font_color", UiTheme.TEXT if n > 0 else Color(UiTheme.DIM, 0.75))
	r.points.text = str(m.box.points(id))


## For tools: {teams: [[name, score]], rows: [[[name, the cells ..., points, MVP marked] x 4] x 2]}.
func state() -> Dictionary:
	var out := {"teams": [], "rows": []}
	for t in 2:
		out.teams.append([_bands[t].name.text, _bands[t].score.text])
		var list := []
		for r in _rows[t]:
			var cells := []
			for c in r.cells:
				cells.append(c.text)
			list.append([r.name.text, cells, r.points.text, r.mvp.visible, (r.name as Label).get_theme_color("font_color") == UiTheme.WOOD_FOCUS])
		out.rows.append(list)
	return out
