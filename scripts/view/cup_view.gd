class_name CupView
extends RefCounted
## The screens of a tournament between people (#563), among the menus' own (Menus makes one and sends it every "cup_" button):
## - "cup_hall": every team's seats, how many teams, how many a team and the bots (the host's), the class of the person here, INVITE, START.
##   A free seat's bot (#566): Q / E, LB / RB on it, or its arrows.
## - "cup_bracket": the teams' crests round by round with the scores, who plays next, the host's PLAY; who won it, at the end.
## CupRun holds the tournament and does what is pressed; refresh() draws the screen again.

const SCREENS := ["cup_hall", "cup_bracket"]
const HALL_NOTE := "Every team has a goalie."
const ROW_W := 600                # an option's row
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
var _bots: UiOption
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
		"cup_skip":
			r.skip()
		"cup_again":
			r.again()
		"cup_leave":
			leave()
		_:
			if id.begins_with("cup_bot"):
				var b := int(id.substr(7).get_slice("_", 0))
				r.step_bot(b / Cup.MAX_SIDE, b % Cup.MAX_SIDE, 1 if id.ends_with("next") else -1)
			elif id.begins_with("cup_seat"):
				var i := int(id.substr(8))
				r.press_seat(i / Cup.MAX_SIDE, i % Cup.MAX_SIDE, menus.last_dev)


func leave() -> void:
	var guest: bool = game.net.online() and not game.net.is_host()
	game.enter_menu("front" if guest else "play")   # (#562: PLAY's card opened it; a friend came through JOIN)
	menus.focus_on("join" if guest else "player_cup")


## Q / E, LB / RB in the hall: the bot of the seat in focus.
func turn(way: int) -> void:
	var id := menus._focus_id()
	if id.begins_with("cup_seat") and run().step_bot(int(id.substr(8)) / Cup.MAX_SIDE, int(id.substr(8)) % Cup.MAX_SIDE, way):
		Audio.ui("move")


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
	var o := UiOption.new(title, id, width, 150)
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
	inner.add_child(menus._header("PLAYER TOURNAMENT"))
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
			for side in 2:   # (#566: the mouse's way to its bot)
				var a := menus._chip("cup_bot%d_%s" % [t * Cup.MAX_SIDE + k, ["prev", "next"][side]], ["<", ">"][side], Vector2(34, 30))
				a.set_anchors_preset(Control.PRESET_CENTER_LEFT if side == 0 else Control.PRESET_CENTER_RIGHT)
				a.offset_left = 6 if side == 0 else -40
				a.offset_right = a.offset_left + 34
				a.offset_top = -15
				a.offset_bottom = 15
				b.add_child(a)
			seats.append(b)
		_cards.append({"box": box, "seats": seats})
		grid.add_child(box)
	inner.add_child(menus._centered(grid))
	# The options one under the other (as on the practice screen, #565), what is missing and the buttons beside them.
	var low := UiTheme.hbox(30)
	inner.add_child(menus._centered(low))
	var rows := UiTheme.vbox(6)
	low.add_child(rows)
	_teams = _option("Teams", "cup_teams", ROW_W, func(dir: int) -> void: _resize(dir, 0))
	_side = _option("Players a team", "cup_side", ROW_W, func(dir: int) -> void: _resize(0, dir))
	_bots = _option("Bots on free seats", "cup_bots", ROW_W, func(dir: int) -> void:
		Audio.ui("move")
		run().step_level(dir))
	_class = _option("Your class", "cup_class", ROW_W, _step_class)
	for o in [_teams, _side, _bots, _class]:
		o.custom_minimum_size.y = 44
		rows.add_child(o)
	var right := UiTheme.vbox(8)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	low.add_child(right)
	_note = _words("", 20, UiTheme.GOLD)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.custom_minimum_size = Vector2(560, 60)
	right.add_child(_note)
	for pair in [[["cup_start", "START"], ["cup_invite", "INVITE"]], [["cup_people", "PLAYERS"], ["cup_leave", "LEAVE"]]]:
		var row := UiTheme.hbox(20)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for it in pair:
			row.add_child(menus._button(it[0], it[1], 260))
		right.add_child(row)
	var foot := Control.new()
	foot.custom_minimum_size.y = 6   # (clear of the frame)
	inner.add_child(foot)
	v.add_child(menus._panel(inner))


func _resize(teams: int, side: int) -> void:
	Audio.ui("move")
	var c := run().cup
	run().resize(wrapi(c.teams + teams - Cup.MIN_TEAMS, 0, Cup.MAX_TEAMS - Cup.MIN_TEAMS + 1) + Cup.MIN_TEAMS, wrapi(c.side + side - 1, 0, Cup.MAX_SIDE) + 1)


func _show_hall() -> void:
	var c := run().cup
	var guest := run().guest
	var info: Dictionary = game.online_info()
	_line.text = HALL_NOTE if String(info.role) == "" else (
			"%s   The host sets it up and starts it." % HALL_NOTE if guest else "Friends: JOIN A FRIEND on the front menu, then  %s" % Net.address_line(game.net.port))
	for t in Cup.MAX_TEAMS:
		_cards[t].box.visible = t < c.teams
		for k in Cup.MAX_SIDE:
			var b: Button = _cards[t].seats[k]
			var p: Dictionary = c.seats[t][k]
			b.visible = t < c.teams and k < c.side
			var here: bool = not p.is_empty() and p.here and game.net.local_device(String(p.dev)) != ""
			var bot := c.bot_at(t, k) if p.is_empty() else ""
			for x in ["prev", "next"]:
				(menus._buttons["cup_bot%d_%s" % [t * Cup.MAX_SIDE + k, x]] as Button).visible = p.is_empty() and not guest
			b.text = ("TAKE A SEAT" if bot == "" else "BOT  -  %s" % UiText.class_name_of(bot).capitalize()) if p.is_empty() else "%s  -  %s" % [p.name, UiText.class_name_of(p.role).capitalize() if p.here else "AWAY"]
			var col := UiTheme.DIM if p.is_empty() or not p.here else (UiTheme.GOLD if here else UiTheme.WOOD_TEXT)
			for x in ["font_color", "font_hover_color", "font_focus_color"]:
				b.add_theme_color_override(x, col)
	for o in [_teams, _side, _bots]:
		o.visible = not guest
	_teams.show_value(str(c.teams))
	_side.show_value(str(c.side))
	_bots.show_value("None" if c.bots == 0 else String(Bot.LEVEL_NAMES[c.bots - 1]))
	_show_class(_class)
	for id in ["cup_start", "cup_invite"]:
		(menus._buttons[id] as Button).visible = not guest
	(menus._buttons["cup_people"] as Button).visible = game.net.people.any()
	if c.why_not() != "":
		_note.text = c.why_not() + "."
	elif c.short_teams() > 0:
		_note.text = "%d %s short: a team with free seats plays with fewer%s." % [c.short_teams(), "team is" if c.short_teams() == 1 else "teams are", "" if guest or c.bots > 0 else ", or give it bots"]
	else:
		_note.text = "Every seat is taken." if c.bots == 0 else "Every seat is taken. Whoever joins gets a bot's seat."
	var first: Control = _cards[0].seats[0]
	menus._first["cup_hall"] = _teams if not guest else first
	var shown := func(ids: Array) -> Array: return ids.map(func(id: String) -> Button: return menus._buttons[id]).filter(func(b: Button) -> bool: return b.visible)
	var top: Array = shown.call(["cup_start", "cup_invite"])
	var under: Array = shown.call(["cup_people", "cup_leave"])
	Menus.side_by_side(top)
	Menus.side_by_side(under)
	for k in c.side:   # (across the teams, however few: the options reach further out than two do)
		for at in range(0, c.teams, 4):
			Menus.side_by_side(range(at, mini(at + 4, c.teams)).map(func(t: int) -> Button: return _cards[t].seats[k]))
	# Down through the options and on to START, up from the buttons to them again (left and right step an option).
	var last: Control = _class if _class.visible else _bots
	var go: Control = (top + under)[0]
	if last.visible:
		last.focus_neighbor_bottom = last.get_path_to(go)
	for b: Control in (top if not top.is_empty() else under):
		b.focus_neighbor_top = b.get_path_to(last) if last.visible else NodePath()
	menus._footer("cup_hall", [["Move", "W A S D", "D-pad"], ["Take a seat", "Enter", "A"]] + ([] if guest else [["Set a seat's bot", "Q|E", "LB|RB"]])
			+ [["Back", "Esc", "B"]])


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
	var title := menus._title("THE TOURNAMENT IS WON" if c.over() else Cup.round_name(now[0], rounds).to_upper())
	var plank := Menus.on_plank(title)
	plank.custom_minimum_size = Vector2(760, 76)
	_put(plank, Vector2(800, 44))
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
		var them := _names(c, team)
		var most := 24 / maxi(them.size(), 1) - (2 if them.size() > 1 else 0)
		under = ", ".join(PackedStringArray(them.map(func(nm: String) -> String: return _brief(nm, most))))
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


## A team's people, then its bots.
static func _names(c: Cup, team: int) -> Array:
	var out: Array = c.seats[team].filter(func(p: Dictionary) -> bool: return not p.is_empty()).map(func(p: Dictionary) -> String: return p.name)
	var n := c.manned(team) - out.size()
	return out + ([] if n == 0 else ["Bot" if n == 1 else "%d bots" % n])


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
		var won := _names(c, w)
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
		elif c.bots_only():
			says = "Nobody here is in it: only bots." if guest else "Only bots are in it: watch it, or skip to who won."
		elif not guest:
			says = "Everyone who isn't in it watches."
		box.add_child(_words(says, 20))
		if not guest:
			row.add_child(menus._button("cup_play", "GO ON" if w >= 0 else ("WATCH" if c.bots_only() else "PLAY"), 240))
			if c.bots_only():
				row.add_child(menus._button("cup_skip", "SKIP", 240))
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
