class_name CupView
extends RefCounted
## The screens of a tournament between people (#563), among the menus' own (Menus makes one and sends it every "cup_" button):
## - "cup_hall": how many teams and how many a team (the host's), every team's seats, the class of the person here, INVITE, START.
## - "cup_bracket": the teams' crests round by round with the scores, who plays next, the host's PLAY; who won it, at the end.
## CupRun holds the tournament and does what is pressed; refresh() draws the screen again.

const SCREENS := ["cup_hall", "cup_bracket"]
const HALL_NOTE := "People only, no bots. Every team has a goalie."
const CARD_W := 330
const BOARD := Vector2(1600, 900)
const TOP := 94.0                 # the bracket's lines, on the 900 canvas
const HIGH := 500.0
const COLS := {1: [430.0, 1130.0], 2: [290.0, 770.0, 1230.0], 3: [190.0, 610.0, 1010.0, 1380.0]}   # by the number of rounds; last: the winner

var menus: Menus
var game: Node
var _cards := []                   # [{box, crest, name, seats: [Button]}]
var _line: Label
var _note: Label
var _teams: UiOption
var _side: UiOption
var _class: UiOption
var _board: Control
var _board_class: UiOption


func _init(p_menus: Menus) -> void:
	menus = p_menus
	game = p_menus.game


func build() -> void:
	_build_hall()
	var v := menus._screen("cup_bracket", 0.88)
	_board = Control.new()
	_board.custom_minimum_size = BOARD
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_board)
	menus._footer("cup_bracket", [["Move", "W S", "D-pad"], ["Select", "Enter", "A"], ["Back", "Esc", "B"]])


func run() -> CupRun:
	return game.cup


## Menus.show_screen: this screen is up.
func opened(name: String) -> void:
	_note.text = ""
	if run().cup == null:
		return
	if name == "cup_hall":
		_show_hall()
	else:
		_show_bracket()


## The tournament changed while one of its screens is up: drawn again, the focus where it was.
func refresh() -> void:
	if run().cup == null or not menus.screen in SCREENS:
		return
	var was := String(menus.state().focus)
	if menus.screen == "cup_hall":
		_show_hall()
	else:
		_show_bracket()
	var to: Control = menus._first[menus.screen]
	for c in (menus._screens[menus.screen] as Node).find_children("*", "Button", true, false):
		if String(c.get_meta("id", "")) == was and c.is_visible_in_tree() and not c.is_queued_for_deletion() and c.focus_mode != Control.FOCUS_NONE:
			to = c
	if to != null and to.is_inside_tree():
		to.grab_focus()


## A line over the hall's buttons.
func say(text: String) -> void:
	_note.text = text


func press(id: String) -> void:
	var r := run()
	match id:
		"cup_start":
			r.begin()
		"cup_invite":
			r.invite()
		"cup_people":
			menus.show_screen("people")
		"cup_play":
			r.play()
		"cup_again":
			r.again()
		"cup_leave":
			leave()
		_:
			if id.begins_with("cup_seat"):
				var i := int(id.substr(8))
				r.press_seat(i / Cup.MAX_SIDE, i % Cup.MAX_SIDE, menus.last_dev)


func leave() -> void:
	var guest: bool = game.net.online() and not game.net.is_host()
	game.enter_menu("front" if guest else "play")   # (#562: PLAY's card opened it; a friend came through JOIN)
	menus.focus_on("join" if guest else "player_cup")


## Esc / B: to the way out, and out when already on it: leaving ends it for everybody when it is this PC's.
func back() -> void:
	var out := menus._buttons.get("cup_leave" if menus.screen == "cup_hall" else "cup_out") as Button
	var alone: bool = run().cup == null or (menus.screen == "cup_hall" and not game.net.online())
	if alone or out == null or menus._focus_id() == String(out.get_meta("id")):
		leave()
	else:
		out.grab_focus()


# --- pieces ---

func _words(text: String, px: int, color: Color = UiTheme.WOOD_TEXT) -> Label:
	var l := UiTheme.label(text, "", color)
	l.add_theme_font_size_override("font_size", px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A name in so many letters, its number kept ("Friend 12": "Fri. 12").
static func _brief(nm: String, most: int) -> String:
	if nm.length() <= most:
		return nm
	var n := nm.get_slice(" ", nm.get_slice_count(" ") - 1)
	var tail := " " + n if n.is_valid_int() and nm != n else ""
	return nm.left(maxi(most - 1 - tail.length(), 2)).strip_edges() + "." + tail


func _option(title: String, id: String, width: int, does: Callable) -> UiOption:
	var o := UiOption.new(title, id, width, 130)
	o.set_meta("id", id)
	o.stepped.connect(does)
	return o


func _step_class(dir: int) -> void:
	Audio.ui("move")
	run().step_role(dir, menus.last_dev)


func _show_class(o: UiOption) -> void:
	var p := run().whose(menus.last_dev)
	o.visible = not p.is_empty()
	if o.visible:
		o.show_value(UiText.class_name_of(p.role).capitalize())


# --- the hall ---

func _build_hall() -> void:
	var v := menus._screen("cup_hall", 0.8)
	var inner := UiTheme.vbox(10)
	inner.add_child(menus._title("PLAYER TOURNAMENT"))
	_line = _words("", 20)
	inner.add_child(_line)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	for t in Cup.MAX_TEAMS:
		var box := UiTheme.vbox(4)
		var head := UiTheme.hbox(10)
		head.alignment = BoxContainer.ALIGNMENT_CENTER
		head.add_child(Heraldry.crest(t, 46.0))
		head.add_child(_words(Cup.team_name(t), 24, UiTheme.GOLD))
		box.add_child(head)
		var seats := []
		for k in Cup.MAX_SIDE:
			var b := menus._button("cup_seat%d" % (t * Cup.MAX_SIDE + k), "", CARD_W)
			b.theme_type_variation = "Chip"
			b.custom_minimum_size.y = 42
			b.add_theme_font_size_override("font_size", 17)
			b.clip_text = true
			box.add_child(b)
			seats.append(b)
		_cards.append({"box": box, "seats": seats})
		grid.add_child(box)
	inner.add_child(menus._centered(grid))
	var rows := UiTheme.hbox(20)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	_teams = _option("Teams", "cup_teams", 400, func(dir: int) -> void: _resize(dir, 0))
	_side = _option("Players a team", "cup_side", 460, func(dir: int) -> void: _resize(0, dir))
	_class = _option("Your class", "cup_class", 460, _step_class)
	for o in [_teams, _side, _class]:
		rows.add_child(o)
	inner.add_child(rows)
	_note = _words("", 20, UiTheme.GOLD)
	_note.custom_minimum_size.y = 28
	inner.add_child(_note)
	var row := UiTheme.hbox(20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for it in [["cup_start", "START"], ["cup_invite", "INVITE"], ["cup_people", "PLAYERS"], ["cup_leave", "LEAVE"]]:
		row.add_child(menus._button(it[0], it[1], 260))
	inner.add_child(row)
	v.add_child(menus._panel(inner))
	menus._footer("cup_hall", [["Move", "W A S D", "D-pad"], ["Take a seat", "Enter", "A"], ["Back", "Esc", "B"]])


func _resize(teams: int, side: int) -> void:
	Audio.ui("move")
	var c := run().cup
	run().resize(wrapi(c.teams + teams - Cup.MIN_TEAMS, 0, Cup.MAX_TEAMS - Cup.MIN_TEAMS + 1) + Cup.MIN_TEAMS, wrapi(c.side + side - 1, 0, Cup.MAX_SIDE) + 1)


func _show_hall() -> void:
	var c := run().cup
	var guest := run().guest
	var info: Dictionary = game.online_info()
	_line.text = HALL_NOTE if String(info.role) == "" else (
			"%s   The host sets it up and starts it." % HALL_NOTE if guest else "No bots.   Friends: JOIN A FRIEND on the front menu, then  %s" % Net.address_line(game.net.port))
	for t in Cup.MAX_TEAMS:
		_cards[t].box.visible = t < c.teams
		for k in Cup.MAX_SIDE:
			var b: Button = _cards[t].seats[k]
			var p: Dictionary = c.seats[t][k]
			b.visible = t < c.teams and k < c.side
			var here: bool = not p.is_empty() and p.here and game.net.local_device(String(p.dev)) != ""
			b.text = "TAKE A SEAT" if p.is_empty() else "%s  -  %s" % [p.name, UiText.class_name_of(p.role).capitalize() if p.here else "AWAY"]
			var col := UiTheme.DIM if p.is_empty() or not p.here else (UiTheme.GOLD if here else UiTheme.WOOD_TEXT)
			for x in ["font_color", "font_hover_color", "font_focus_color"]:
				b.add_theme_color_override(x, col)
	for o in [_teams, _side]:
		o.visible = not guest
	_teams.show_value(str(c.teams))
	_side.show_value(str(c.side))
	_show_class(_class)
	for id in ["cup_start", "cup_invite"]:
		(menus._buttons[id] as Button).visible = not guest
	(menus._buttons["cup_people"] as Button).visible = game.net.people.any()
	if c.why_not() != "":
		_note.text = c.why_not() + "."
	elif c.short_teams() > 0:
		_note.text = "%d %s short: a team with free seats plays with fewer." % [c.short_teams(), "team is" if c.short_teams() == 1 else "teams are"]
	else:
		_note.text = "Every seat is taken."
	var first: Control = _cards[0].seats[0]
	menus._first["cup_hall"] = _teams if not guest else first
	Menus.side_by_side(["cup_start", "cup_invite", "cup_people", "cup_leave"].map(func(id: String) -> Button: return menus._buttons[id]).filter(
			func(b: Button) -> bool: return b.visible))


# --- the bracket ---

## Where place `i` of round `r` is.
static func spot(r: int, i: int, rounds: int) -> Vector2:
	var n: int = 1 << (rounds - r)
	return Vector2(COLS[rounds][r], TOP + HIGH * (i + 0.5) / n)


func _put(c: Control, at: Vector2) -> void:
	_board.add_child(c)
	c.size = c.custom_minimum_size
	c.position = at - c.size * 0.5


func _show_bracket() -> void:
	for n in _board.get_children():
		_board.remove_child(n)
		n.queue_free()
	_board_class = null
	var c := run().cup
	if c == null or not c.begun():
		return
	var rounds := c.rounds()
	var now := c.next()
	var lines := Heraldry._make("lines", BOARD)
	for r in rounds:
		var here := c.places(r)
		for i in here.size():
			var a := spot(r, i, rounds)
			var b := spot(r + 1, i / 2, rounds)
			var mid := b.x - 170.0
			var g: Dictionary = c.results[r][i / 2]
			var lit: bool = now == [r, i / 2]
			lines.lines.append({"pts": PackedVector2Array([a, Vector2(mid, a.y), Vector2(mid, b.y), b]), "width": 4.0 if lit else 2.0,
					"color": UiTheme.GOLD if lit else (Color(0.55, 0.48, 0.38) if not g.is_empty() else Color(0.34, 0.32, 0.32))})
	_put(lines, BOARD * 0.5)
	for r in rounds + 1:
		var here := c.places(r)
		for i in here.size():
			var at := spot(r, i, rounds)
			var out: bool = r < rounds and not c.results[r][i / 2].is_empty() and int(c.results[r][i / 2].w) != int(here[i])
			_put(_plate(c, int(here[i]), out, r, i), at)
	var title := _words("THE TOURNAMENT IS WON" if c.over() else Cup.round_name(now[0], rounds).to_upper(), 46)
	title.custom_minimum_size = Vector2(900, 60)
	_put(title, Vector2(800, 50))
	_show_next(c)


func _plate(c: Cup, team: int, out: bool, r: int, i: int) -> Control:
	var h := UiTheme.hbox(10)
	h.custom_minimum_size = Vector2(300, 58)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var back := PanelContainer.new()
	back.custom_minimum_size = h.custom_minimum_size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.13, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.border_color = Color(0.34, 0.32, 0.32)
	back.add_theme_stylebox_override("panel", sb)
	back.add_child(h)
	if team < 0:
		h.add_child(_words("NO MATCH" if team == Cup.BYE else "", 18, UiTheme.DIM))
		return back
	var ours: bool = run().mine().any(func(at: Vector2i) -> bool: return at.x == team)
	sb.border_color = UiTheme.GOLD if ours and not out else Color(0.55, 0.48, 0.38, 0.4 if out else 1.0)
	h.add_child(Heraldry.crest(team, 44.0, out, ours))
	var v := UiTheme.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_words(Cup.team_name(team), 22, UiTheme.DIM.darkened(0.25) if out else (UiTheme.GOLD if ours else UiTheme.WOOD_TEXT)))
	var under := ""
	if r == 0:
		var them: Array = c.seats[team].filter(func(p: Dictionary) -> bool: return not p.is_empty())
		var most := 24 / maxi(them.size(), 1) - (2 if them.size() > 1 else 0)
		under = ", ".join(PackedStringArray(them.map(func(p: Dictionary) -> String: return _brief(p.name, most))))
	else:
		var g: Dictionary = c.results[r - 1][i]
		under = "" if g.how == "bye" else Cup.score_text(g)
	if under != "":
		var l := _words(under, 15, UiTheme.DIM.darkened(0.25) if out else UiTheme.DIM)
		l.custom_minimum_size.x = 210
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(l)
	h.add_child(v)
	return back


## Under the bracket: who plays next (or who won), and the buttons.
func _show_next(c: Cup) -> void:
	var box := UiTheme.vbox(10)
	box.custom_minimum_size = Vector2(1100, 200)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var guest := run().guest
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if c.over():
		var w := c.champion()
		var won: Array = c.seats[w].filter(func(p: Dictionary) -> bool: return not p.is_empty()).map(func(p: Dictionary) -> String: return p.name)
		_put(Heraldry.crown(Vector2(110, 84)), spot(c.rounds(), 0, c.rounds()) - Vector2(0, 82))
		box.add_child(_words("%s:  %s" % [Cup.team_name(w), ", ".join(PackedStringArray(won))], 28, UiTheme.GOLD))
		box.add_child(_words("The host can start another." if guest else "Another one keeps the same teams.", 20))
		if not guest:
			row.add_child(menus._button("cup_again", "PLAY ANOTHER", 300))
	else:
		var p := c.pair()
		box.add_child(_words("NEXT:   %s   v   %s" % [Cup.team_name(p[0]), Cup.team_name(p[1])], 28, UiTheme.GOLD))
		var w := c.walks()
		var says := "The host starts the match. Everyone who isn't in it watches."
		if w >= 0:
			says = "%s have nobody here, so %s go through." % [Cup.team_name(p[1 - w]), Cup.team_name(p[w])]
		elif not guest:
			says = "Everyone who isn't in it watches."
		box.add_child(_words(says, 20))
		if not guest:
			row.add_child(menus._button("cup_play", "PLAY" if w < 0 else "GO ON", 240))
		_board_class = _option("Your class", "cup_board_class", 430, _step_class)
		box.add_child(menus._centered(_board_class))   # (on a line of its own: left and right step it)
		_show_class(_board_class)
	if game.net.people.any():
		row.add_child(menus._button("cup_board_people", "PLAYERS", 220, true, "cup_people"))
	row.add_child(menus._button("cup_out", "LEAVE", 220, true, "cup_leave"))
	box.add_child(row)
	_put(box, Vector2(800, 718))
	var shown := row.get_children().filter(func(b: Control) -> bool: return b.visible)
	Menus.side_by_side(shown)
	menus._first["cup_bracket"] = shown[0]


## For tools and checks: what the open screen says.
func state() -> Dictionary:
	return {"texts": Menus._texts(menus._screens[menus.screen]) if menus.screen in SCREENS else [], "note": _note.text, "class": _class.value_text()}
