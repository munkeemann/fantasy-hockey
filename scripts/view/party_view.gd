class_name PartyView
extends RefCounted
## The party screen for RANKED and UNRANKED (#542): planks over PartyStage's three slots, the person's own panel (Menus'
## _cell) and READY, START, INVITE, LEAVE, PLAYERS along the bottom. Party (scripts/net/party.gd) says what's on it (update) and
## Game lays the planks at the skaters' feet each frame (lay).

const NAMES := {"ranked": "RANKED PARTY", "unranked": "UNRANKED PARTY"}
const PLANK := Vector2(290, 84)

var mn: Menus
var hint: Label
var _title: Label
var _sub: Label
var _faction: Label
var _arrows: Array[Button] = []
var _net: PanelContainer
var _net_line: Label
var _net_sub: Label
var _note: PanelContainer        # #553: what START does, or doesn't
var _note_line: Label
var _slots: Array[Dictionary] = []
var _cells: GridContainer
var _d := {}
var _secs := -1                   # (the queue's words as they were last shown, a hash of them)
var _said := ""                   # the queue's hint


func _init(menus: Menus) -> void:
	mn = menus


func build() -> void:
	var s := ColorRect.new()
	s.color = Color(0, 0, 0, 0)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	mn._root.add_child(s)
	mn._screens["party"] = s
	for i in [1, 2, 0]:
		while _slots.size() < Party.SIZE:
			_slots.append({})
		_slots[i] = _build_slot(s, i)
	var top := UiTheme.vbox(6)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 8
	s.add_child(top)
	var plank := PanelContainer.new()
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plank.add_theme_stylebox_override("panel", mn._wood("plank", [80, 30, 80, 24], [56, 14, 56, 12]))
	plank.custom_minimum_size = Vector2(560, 104)
	var v := UiTheme.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_title = mn._carved(UiTheme.F_H2 + 6)
	v.add_child(_title)
	_sub = mn._carved(UiTheme.F_BODY)
	v.add_child(_sub)
	plank.add_child(v)
	top.add_child(mn._centered(plank))
	# The side they skate for: the leader's pick.
	var pick := UiTheme.hbox(10)
	pick.alignment = BoxContainer.ALIGNMENT_CENTER
	_faction = mn._title("", "H2")
	_faction.add_theme_color_override("font_color", UiTheme.team(0).lightened(0.15))
	_faction.add_theme_constant_override("outline_size", 6)
	_faction.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.02, 0.9))
	_faction.custom_minimum_size.x = 250
	for it in [["party_side_prev", "<"], ["", ""], ["party_side_next", ">"]]:
		if it[0] == "":
			pick.add_child(_faction)
			continue
		var b := mn._chip(it[0], it[1], Vector2(46, 36))
		_arrows.append(b)
		pick.add_child(b)
	top.add_child(mn._centered(pick))
	_net = PanelContainer.new()
	_net.theme_type_variation = "HudPanel"
	_net.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nv := UiTheme.vbox(0)
	_net_line = mn._title("", "Head")
	_net_line.add_theme_font_size_override("font_size", UiTheme.F_BODY)
	_net_sub = mn._title("", "Small")
	_net_sub.add_theme_color_override("font_color", UiTheme.TEXT)
	nv.add_child(_net_line)
	nv.add_child(_net_sub)
	_net.add_child(nv)
	top.add_child(mn._centered(_net))
	_note = PanelContainer.new()
	_note.theme_type_variation = "HudPanel"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_line = mn._title("", "Head")
	_note_line.add_theme_font_size_override("font_size", UiTheme.F_BODY)
	_note_line.add_theme_color_override("font_color", UiTheme.GOLD)
	_note.add_child(_note_line)
	top.add_child(mn._centered(_note))
	var bottom := UiTheme.hbox(12)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 14
	bottom.offset_right = -14
	bottom.offset_top = -Menus.BOTTOM
	bottom.offset_bottom = -44
	s.add_child(bottom)
	_cells = GridContainer.new()
	_cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cells.add_theme_constant_override("h_separation", 8)
	bottom.add_child(_cells)
	for it in [["party_ready", "READY", 176, 84], ["party_start", "START", 200, 92], ["party_invite", "INVITE", 176, 84], ["party_back", "LEAVE", 176, 84], ["party_people", "PLAYERS", 176, 84]]:
		var b := mn._button(it[0], it[1], it[2], false)
		b.custom_minimum_size = Vector2(it[2], it[3])
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if it[0] != "party_start":
			b.add_theme_font_size_override("font_size", UiTheme.F_BODY)
		bottom.add_child(b)
		mn._lobby_marks[it[0]] = mn._mark_row(b)
	hint = UiTheme.over("", UiTheme.F_H2, UiTheme.GOLD, true)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.visible = false
	top.add_child(hint)
	var strip := ColorRect.new()
	strip.color = Color(UiTheme.SHADE, 0.72)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top = -38
	s.add_child(strip)


## A slot: its plank {panel, name, who, prev, next} and the sign over its head {tag, step}. An open one is a button to INVITE.
func _build_slot(s: Control, i: int) -> Dictionary:
	var p := PanelContainer.new()
	p.name = "Slot%d" % i
	p.custom_minimum_size = PLANK
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and String(_slots[i].get("tag_of", "")) == "" \
				and bool(_d.get("leads", false)):
			mn.press("party_invite"))
	s.add_child(p)
	var row := UiTheme.hbox(6)
	p.add_child(row)
	var prev := mn._chip("party%d_prev" % i, "<", Vector2(40, 40))
	var next := mn._chip("party%d_next" % i, ">", Vector2(40, 40))
	var v := UiTheme.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm := mn._carved(UiTheme.F_H2)
	var who := mn._carved(UiTheme.F_BODY)
	v.add_child(nm)
	v.add_child(who)
	row.add_child(prev)
	row.add_child(v)
	row.add_child(next)
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(tag)
	var step := UiTheme.label("", "Head", UiTheme.TEXT)
	step.add_theme_font_size_override("font_size", UiTheme.F_BODY)
	tag.add_child(step)
	return {"panel": p, "name": nm, "who": who, "prev": prev, "next": next, "tag": tag, "step": step, "tag_of": ""}


## Party.refresh's picture of it (only when something changed).
func update(d: Dictionary) -> void:
	_d = d
	_secs = -1
	_title.text = NAMES.get(d.kind, "PARTY")
	_faction.text = UiText.faction_name(String(d.faction))
	for b in _arrows:
		b.visible = bool(d.leads) and not bool(d.queued)
	var o: Dictionary = d.online
	_net.visible = String(o.get("role", "")) != "" and not bool(d.queued)
	if o.get("role", "") == "client":
		_net_line.text = "IN THE PARTY OF %s" % _leader_name()
		_net_sub.text = "They start once everyone is ready." if d.kind != "ranked" else "Friends can stay together here."
	else:
		_net_line.text = "OPEN TO FRIENDS"
		_net_sub.text = "The party is full." if int(d.n) >= Party.SIZE else ("INVITE asks a Steam friend in." if bool(o.get("steam", false))
				else "INVITE shows how they get in.")   # (the address only there: this screen gets shared in pictures)
	_say_away()
	for i in _slots.size():
		_show_slot(_slots[i], d.spots[i])
	for old in _cells.get_children():
		_cells.remove_child(old)
		old.queue_free()
	mn._cells = []
	_cells.columns = maxi(d.cells.size(), 1)
	for q in d.cells:
		_cells.add_child(mn._cell(q, maxi(d.cells.size(), 2)))
	if d.cells.is_empty():
		var p := mn._cell_plank()
		var h := UiTheme.hbox(10)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		if int(d.n) >= Party.SIZE:
			h.add_child(mn._words("The party is full.", UiTheme.F_H2))
		else:
			for c: Control in [mn._words("Press", UiTheme.F_H2), UiTheme.keycap("Space"), mn._words("or", UiTheme.F_H2), UiTheme.keycap("A", true),
					mn._words("to join", UiTheme.F_H2)]:
				h.add_child(c)
		p.add_child(h)
		_cells.add_child(p)
	var queued: bool = d.queued
	var start: Button = mn._buttons["party_start"]
	start.text = "CANCEL" if queued else "START"
	start.visible = bool(d.leads) or queued
	start.disabled = not queued and (not bool(d.all) or d.kind == "ranked")
	_note_line.text = UiText.RANKED_CLOSED if d.kind == "ranked" else String(UiText.PARTY_WHY.get(d.search, ""))
	_note.visible = _note_line.text != "" and not queued
	start.modulate = Color(0.6, 0.6, 0.64) if start.disabled else Color.WHITE
	var rdy: Button = mn._buttons["party_ready"]
	rdy.text = "NOT READY" if d.ready else "READY"
	rdy.visible = not queued
	(mn._buttons["party_invite"] as Button).visible = bool(d.leads) and not queued
	(mn._buttons["party_back"] as Button).visible = not queued
	(mn._buttons["party_people"] as Button).visible = bool(d.people) and not queued   # #551
	for id in Party.BUTTONS:
		mn._mark_button(id, d.marks[id])
	var foot := [["Class", "A D", "D-pad"], ["Shooting hand", "H", "X"], ["Look", "L", "Y"]]
	if d.leads:
		foot.append_array([["Faction", "Q|E", "LB|RB"], ["Buttons", "S", "D-pad down"]])
	mn._footer("party", [["Cancel the search", "Esc", "B"]] if queued else foot + [["Back", "Esc", "B"]])
	var bar: Control = mn._footers["party"]
	bar.offset_top = -36
	bar.offset_bottom = -2
	show_queue(queued)


func _leader_name() -> String:
	for x in _d.spots:
		if bool(x.get("leads", false)):
			return String(x.called).to_upper()
	return "A FRIEND"


## Somebody whose game is another version tried to get in (#350): what to do about it.
func _say_away() -> void:
	var away: Dictionary = mn.game.net.turned_away if mn.game.net.is_host() else {}
	_net_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if not away.is_empty() else TextServer.AUTOWRAP_OFF
	_net_sub.custom_minimum_size.x = 560 if not away.is_empty() else 0
	_net_sub.add_theme_color_override("font_color", UiTheme.GOLD if not away.is_empty() else UiTheme.TEXT)
	if not away.is_empty():
		_net_sub.text = Menus.host_words(away, mn._update.updater())


func _show_slot(s: Dictionary, r: Dictionary) -> void:
	s.tag_of = String(r.tag)
	var on: bool = r.tag != ""
	var open: bool = not on and bool(_d.leads) and not bool(_d.queued)
	(s.name as Label).text = UiText.class_name_of(String(r.role)) if on else "OPEN SLOT"
	(s.name as Label).add_theme_color_override("font_color", UiTheme.WOOD_TEXT if on else Color(UiTheme.WOOD_TEXT, 0.7))
	var who: Label = s.who
	who.text = (Menus._brief(String(r.called), 14) + ("  -  LEADER" if r.leads and int(_d.n) > 1 else "")) if on else ("INVITE a friend" if open else "")
	who.visible = who.text != ""
	who.add_theme_color_override("font_color", UiTheme.team(0).lightened(0.3) if on else UiTheme.GOLD)
	var arrows: bool = on and r.dev == "kb1" and not r.ready
	(s.prev as Button).visible = arrows
	(s.next as Button).visible = arrows
	(s.panel as Control).modulate = Color.WHITE if on or open else Color(1, 1, 1, 0.7)
	(s.panel as Control).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if open else Control.CURSOR_ARROW
	mn._mark_plank(s.panel, [{"team": 0}] if on else [], on and bool(r.lit))
	var tag: PanelContainer = s.tag
	tag.visible = on
	if on:
		var rdy: bool = r.ready
		(s.step as Label).text = "READY" if rdy else "CHOOSING"
		(s.step as Label).add_theme_color_override("font_color", UiTheme.GOLD if rdy else UiTheme.TEXT)
		var box := UiTheme.box(Color(UiTheme.team_3d(0).darkened(0.62), 0.92), UiTheme.GOLD if rdy else Color(UiTheme.team_3d(0), 0.55), 3 if rdy else 2, 8, 4)
		box.content_margin_left = 14
		box.content_margin_right = 14
		tag.add_theme_stylebox_override("panel", box)


## Every tick: the line under the title, the time in the queue.
func show_queue(queued: bool) -> void:
	if _d.is_empty():
		return
	var said: Array = mn.game.party.words() if queued else []
	var now := hash(said) if queued else 0
	if now == _secs:
		return
	_secs = now
	_sub.add_theme_color_override("font_color", UiTheme.GOLD if queued else UiTheme.WOOD_TEXT)
	if queued:
		_sub.text = said[0]
		mn.join_hint(said[1])
		_said = said[1]
		return
	if hint.text == _said:
		mn.join_hint("")
	var waits: Array = _d.waits
	if waits.is_empty() and int(_d.n) > 0:
		_sub.text = "Everyone is ready: START" if _d.leads and _d.kind != "ranked" else "Everyone is ready"
	elif int(_d.n) <= 1:
		_sub.text = "Pick your character, then ready up"
	else:
		_sub.text = "Waiting for %s" % ", ".join(PackedStringArray(waits.map(func(x: String) -> String: return Menus._brief(x, 10))))


func lay(stage: PartyStage) -> void:
	for i in _slots.size():
		var s: Dictionary = _slots[i]
		var p: PanelContainer = s.panel
		var feet := stage.feet_of(i)
		p.position = Vector2(clampf(feet.x - p.size.x * 0.5, 4.0, mn._root.size.x - p.size.x - 4.0), feet.y + 12.0).round()
		var tag: PanelContainer = s.tag
		if tag.visible:
			tag.reset_size()
			tag.position = Vector2(feet.x - tag.size.x * 0.5, stage.head_of(i).y - tag.size.y - 8.0).round()


## (tools)
func state() -> Dictionary:
	var out := []
	for s in _slots:
		out.append({"name": (s.name as Label).text, "who": (s.who as Label).text, "step": (s.step as Label).text if (s.tag as Control).visible else "",
				"arrows": (s.prev as Control).visible, "rect": (s.panel as Control).get_global_rect(), "tag_rect": (s.tag as Control).get_global_rect()})
	var buttons := {}
	for id in Party.BUTTONS:
		var b: Button = mn._buttons[id]
		buttons[id] = {"text": b.text, "up": b.visible, "off": b.disabled, "marks": Menus._texts(mn._lobby_marks[id])}
	return {"title": _title.text, "sub": _sub.text, "faction": _faction.text, "slots": out, "buttons": buttons, "hint": hint.text if hint.visible else "",
			"note": _note_line.text if _note.visible else "", "net": "%s / %s" % [_net_line.text, _net_sub.text] if _net.visible else ""}
