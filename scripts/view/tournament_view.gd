class_name TournamentView
extends RefCounted
## The tournament's screens (#306), among the menus' own (Menus makes one of these and sends it every "tour_" button):
## - "tour_home": a run is on: CONTINUE it, or a NEW one.
## - "tour_start": the person's class, two teammates, whose bodies the team has, the bots' level (#330), and one of eight lords.
## - "tour_bracket": 32 crests, the lines, every finished game's score, the next opponent with its stars, PLAY.
## - "tour_end": knocked out (by whom, when, and who took the crown), or the crown.
## - "tour_camp": the night after a win (#312), a page of its own: CampView.
## Online (#318): the bracket's INVITE ONLINE opens the run to friends, who see these same screens (Game.tour_guest): theirs
## have no PLAY (the host's), and their teammate rows take a teammate or give it up. refresh() draws the one up again.
## #330: the bracket's YOUR CLASS row changes the class of the skater the person here plays (the host's own, a guest's
## teammate) between matches, and the line under the title says the run's bots' level to everyone.
## Game owns the run (Game.tour, a Tournament) and what happens; this draws it and passes on the presses.

const SCREENS := ["tour_home", "tour_start", "tour_bracket", "tour_end", "tour_camp"]
const HIGH := 740.0                # the bracket's height on the 900 canvas, from TOP
const TOP := 92.0
const CREST := 38.0                # the first round's crests; a round on, 4 larger
const COLS := [40.0, 222.0, 338.0, 440.0, 534.0]   # each round's column, its crests' middle, from the left edge (mirrored on the right)
const CROWN_AT := Vector2(800.0, 178.0)

var menus: Menus
var game: Node
var roles := ["ranger", "heavy", "rogue"]   # the start screen's picks
var lord := 0
var faction := "realm"
var difficulty := 0                         # #330: the start screen's Bots row (1 Expert ... 4 Easy; 0: the setting's, once opened)

var _rows: Array[UiOption] = []
var _lords: Array[Button] = []
var _lord_name: Label
var _class_name: Label
var _told := 0                 # the row _class_line is about
var _class_line: Label
var _team_stars: HBoxContainer
var _team_line: Label
var _board: Control
var _home_box: VBoxContainer
var _end_box: VBoxContainer
var _mates: Array[UiOption] = []
var _class: UiOption = null                 # #330: the bracket's YOUR CLASS
var camp: CampView


func _init(p_menus: Menus) -> void:
	menus = p_menus
	game = p_menus.game


func build() -> void:
	_build_home()
	_build_start()
	_build_bracket()
	_build_end()
	camp = CampView.new()
	camp.game = game
	camp.menus = menus
	menus._root.add_child(camp)
	menus._screens["tour_camp"] = camp
	menus._footer("tour_camp", [["Move", "A D", "D-pad"], ["Buy", "Enter", "A"], ["Bracket", "Esc", "B"]])


## Menus.show_screen: this screen is up, with the run as it stands.
func opened(name: String) -> void:
	match name:
		"tour_home":
			_show_home()
		"tour_start":
			_show_start()
		"tour_bracket":
			_show_bracket()
		"tour_end":
			_show_end()
		"tour_camp":
			menus._first[name] = camp.open()


## A line under the bracket's title (#318).
func _say(put: Callable, text: String) -> void:
	var l := _words(text, 20, UiTheme.WOOD_TEXT)
	l.custom_minimum_size = Vector2(1000, 28)
	put.call(l, Vector2(800, 106))


## Something changed while this screen is up (a friend came, a card was bought): drawn again, the focus where it was.
func refresh() -> void:
	if not menus.screen in ["tour_bracket", "tour_camp"] or game.tour == null:
		return
	if menus.screen == "tour_camp":
		camp.refresh()
		return
	var was := String(menus.state().focus)
	_show_bracket()
	var to: Control = menus._first["tour_bracket"]
	for c in _board.find_children("*", "Button", true, false):
		if String(c.get_meta("id", "")) == was:
			to = c
	to.grab_focus()


## Another device was picked up (#465): the words on these screens name its buttons.
func device_changed() -> void:
	if menus.screen == "tour_camp":
		refresh()
	elif menus.screen == "tour_start":
		_show_class(_told)


func press(id: String) -> void:
	match id:
		"tour_online":
			game.tour_invite()
		"tour_friends":
			menus.show_screen("invite")
		"tour_continue":
			menus.show_screen("tour_bracket" if (game.tour as Tournament).night.is_empty() else "tour_camp")
		"tour_camp":
			menus.show_screen("tour_camp")
		"tour_new":
			menus.show_screen("tour_start")
		"tour_begin":
			game.tour_begin(roles, lord, faction, menus.last_dev, difficulty)
		"tour_play":
			game.tour_play(menus.last_dev)
		"tour_see":
			menus.show_screen("tour_bracket")
		"tour_menu":
			back()


## Esc / B, and every BACK here.
func back() -> void:
	if menus.screen == "tour_camp":
		menus.show_screen("tour_bracket")
		return
	if menus.screen == "tour_bracket" and game.tour != null and (game.tour as Tournament).over():
		menus.show_screen("tour_end")
		return
	if menus.screen == "tour_start" and game.tour_going():
		menus.show_screen("tour_home")
		return
	game.enter_menu()
	(menus._buttons["tournament"] as Button).grab_focus()


# --- pieces ---

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func _words(text: String, px: int, color: Color = UiTheme.WOOD_TEXT, w: float = 0.0) -> Label:
	var l := UiTheme.label(text, "", color)
	l.add_theme_font_size_override("font_size", px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if w > 0.0:
		l.custom_minimum_size.x = w
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## "STRENGTH  * * * . .": one of a team's three ratings.
func _rating(what: String, stars: int) -> HBoxContainer:
	var h := UiTheme.hbox(14)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := _words(what, 20, UiTheme.WOOD_TEXT)
	l.custom_minimum_size.x = 120
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_child(l)
	h.add_child(Heraldry.stars(stars, 22.0))
	return h


static func classes_text(p_roles: Array) -> String:
	return "  -  ".join(PackedStringArray(p_roles.map(func(r): return UiText.class_name_of(r).capitalize())))


# --- a run is on ---

func _build_home() -> void:
	var v := menus._screen("tour_home")
	var inner := UiTheme.vbox(12)
	inner.add_child(menus._title("TOURNAMENT"))
	_home_box = UiTheme.vbox(6)
	_home_box.custom_minimum_size.x = 640
	inner.add_child(_home_box)
	for it in [["tour_continue", "CONTINUE"], ["tour_new", "NEW TOURNAMENT"], ["tour_home_cup", "PLAYER TOURNAMENT"], ["tour_home_back", "BACK"]]:   # (#563: till the menu has a place for it, #562)
		inner.add_child(menus._centered(menus._button(it[0], it[1], 380, true, {"tour_home_back": "tour_menu", "tour_home_cup": "player_cup"}.get(it[0], it[0]))))
	v.add_child(menus._panel(inner))
	menus._first["tour_home"] = menus._buttons["tour_continue"]
	menus._footer("tour_home", [["Move", "W S", "D-pad"], ["Select", "Enter", "A"], ["Back", "Esc", "B"]])


func _show_home() -> void:
	_clear(_home_box)
	var t: Tournament = game.tour
	if t == null:
		return
	_home_box.add_child(Heraldry.crest(t.my_lord, 96.0))
	_home_box.add_child(_words(Tournament.team_name(t.my_lord), 34, UiTheme.GOLD))
	_home_box.add_child(_words("%s's team is in the %s." % [Tournament.lord_name(t.my_lord),
			String(Tournament.ROUNDS[t.round_now()]).to_lower()], 22))
	_home_box.add_child(_words("A new tournament ends this one.", 18, UiTheme.DIM))


# --- a new run ---

func _build_start() -> void:
	var v := menus._screen("tour_start")
	var inner := UiTheme.vbox(12)
	inner.add_child(menus._title("A NEW TOURNAMENT"))
	inner.add_child(_words("32 lords, five rounds, one crown. Lose once and you are out. Classes can change between matches.", 20, UiTheme.DIM))
	var mid := UiTheme.hbox(28)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var rows := UiTheme.vbox(8)
	for it in ["You", "Teammate", "Teammate", "Faction", "Bots"]:
		var r := UiOption.new(it, "tour_row%d" % _rows.size(), 520)
		r.set_meta("id", "tour_row%d" % _rows.size())
		r.stepped.connect(_step.bind(_rows.size()))
		r.focus_entered.connect(_show_class.bind(_rows.size()))
		_rows.append(r)
		rows.add_child(r)
	mid.add_child(rows)
	var side := UiTheme.vbox(6)
	side.custom_minimum_size = Vector2(560, 236)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	_class_name = _words("", 26, UiTheme.GOLD)
	side.add_child(_class_name)
	_class_line = _words("", 20, UiTheme.WOOD_TEXT, 530)
	side.add_child(_class_line)
	side.add_child(UiTheme.rule(Color(UiTheme.GOLD, 0.4), 420))
	_team_stars = UiTheme.hbox(14)
	_team_stars.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_child(_team_stars)
	_team_line = _words("", 18, UiTheme.WOOD_TEXT, 530)
	side.add_child(_team_line)
	mid.add_child(side)
	inner.add_child(mid)
	_lord_name = _words("", 24, UiTheme.GOLD)
	inner.add_child(_lord_name)
	var crests := UiTheme.hbox(10)
	crests.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in Tournament.PICKS:
		var b := Button.new()
		b.theme_type_variation = "Chip"
		b.custom_minimum_size = Vector2(128, 136)
		b.set_meta("id", "tour_lord%d" % i)
		var c := UiTheme.vbox(2)
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		c.add_child(Heraldry.crest(i, 88.0))
		c.add_child(_words(String(Tournament.LORDS[i][1]), 18))
		b.add_child(c)
		b.focus_entered.connect(_pick_lord.bind(i))   # (the cursor on a crest picks it; the mouse clicks one)
		_lords.append(b)
		crests.add_child(b)
	inner.add_child(crests)
	var row := UiTheme.hbox(20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(menus._button("tour_begin", "BEGIN", 320))
	row.add_child(menus._button("tour_start_cup", "PLAYER TOURNAMENT", 380, true, "player_cup"))   # #563
	row.add_child(menus._button("tour_start_back", "BACK", 320, true, "tour_menu"))
	inner.add_child(row)
	v.add_child(menus._panel(inner))
	Menus.side_by_side(row.get_children())   # (#539: right from BEGIN went to a lord)
	for i in _lords.size():
		_lords[i].focus_neighbor_left = _lords[i].get_path_to(_lords[maxi(i - 1, 0)])
		_lords[i].focus_neighbor_right = _lords[i].get_path_to(_lords[mini(i + 1, _lords.size() - 1)])
		_lords[i].focus_neighbor_top = _lords[i].get_path_to(_rows[-1])
		_lords[i].focus_neighbor_bottom = _lords[i].get_path_to(menus._buttons["tour_begin"])
	menus._first["tour_start"] = _rows[0]
	menus._footer("tour_start", [["Move", "W S", "D-pad"], ["Change", "A D", "D-pad"], ["Select", "Enter", "A"], ["Back", "Esc", "B"]])


func _step(dir: int, row: int) -> void:
	Audio.ui("move")
	if row == 4:
		difficulty = wrapi(difficulty - 1 + dir, 0, Bot.LEVEL_NAMES.size()) + 1
	elif row == 3:
		var f := UiText.faction_ids()
		faction = f[wrapi(f.find(faction) + dir, 0, f.size())]
	else:
		var all := UiText.classes()
		roles[row] = all[wrapi(all.find(roles[row]) + dir, 0, all.size())]
	_show_start()
	_show_class(row)


func _pick_lord(i: int) -> void:
	lord = i
	_show_start()


func _show_start() -> void:
	if difficulty < 1:
		difficulty = clampi(int(Settings.val("difficulty")), 1, Bot.LEVEL_NAMES.size())   # (the person's usual level to begin with)
	_rows[4].show_value(level_name(difficulty))
	for i in 3:
		_rows[i].show_value(UiText.class_name_of(roles[i]).capitalize())
	_rows[3].show_value(UiText.faction_name(faction).capitalize())
	_lord_name.text = "Your lord:  %s of the %s" % [Tournament.lord_name(lord), Tournament.team_name(lord)]
	for i in _lords.size():
		var h := _lords[i].get_child(0).get_child(0) as Heraldry
		h.lit = i == lord
		h.queue_redraw()
	# Up and down pass through the crest that is picked, so going by never changes the lord.
	_rows[-1].focus_neighbor_bottom = _rows[-1].get_path_to(_lords[lord])
	for id in ["tour_begin", "tour_start_back"]:
		var b: Button = menus._buttons[id]
		b.focus_neighbor_top = b.get_path_to(_lords[lord])
	_clear(_team_stars)
	_team_stars.add_child(_rating("TEAMWORK", Tournament.teamwork(roles)))
	_team_line.text = Tournament.teamwork_line(roles)
	_show_class(0)


static func level_name(d: int) -> String:
	return String(Bot.LEVEL_NAMES[clampi(d - 1, 0, Bot.LEVEL_NAMES.size() - 1)])


func _show_class(row: int) -> void:
	_told = row
	if row == 4:
		_class_name.text = "Bots: %s" % level_name(difficulty)
		_class_line.text = "How well every bot aims in every match of the run, your teammates' and the rivals'. A rival's stars still say how good it is."
		return
	if row == 3:
		_class_name.text = UiText.faction_name(faction).capitalize()
		_class_line.text = "Whose bodies your three and your goalie have. Every rival wears the other side's."
		return
	var info := UiText.class_info(roles[row])
	_class_name.text = "%s: %s" % ["You" if row == 0 else "Teammate", UiText.class_name_of(roles[row]).capitalize()]
	_class_line.text = "%s. %s" % [info.weight, UiText.class_line(roles[row], menus.last_dev)]


# --- the bracket ---

func _build_bracket() -> void:
	var v := menus._screen("tour_bracket", 0.88)
	_board = Control.new()
	_board.custom_minimum_size = Vector2(1600, 900)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_board)
	menus._footer("tour_bracket", [["Move", "W S", "D-pad"], ["Select", "Enter", "A"], ["Back", "Esc", "B"]])


## Where place `i` of round `r` is (round 5: the crown).
static func spot(r: int, i: int) -> Vector2:
	if r >= COLS.size():
		return CROWN_AT
	var per: int = maxi((Tournament.TEAMS >> r) / 2, 1)   # places on each half
	var x: float = COLS[r]
	var y := TOP + HIGH * (i % per + 0.5) / per
	return Vector2(x if i < per else 1600.0 - x, y)


func _show_bracket() -> void:
	_clear(_board)
	_mates.clear()
	_class = null
	var t: Tournament = game.tour
	if t == null:
		return
	var put := func(c: Control, at: Vector2) -> void:
		_board.add_child(c)
		c.size = c.custom_minimum_size
		c.position = at - c.size * 0.5
	# The lines first: from each place to the next round's; the person's path so far, and their next game, in gold.
	var lines := Heraldry._make("lines", Vector2(1600, 900))
	var lit := []
	for r in Tournament.ROUNDS.size():
		var here := t.places(r)
		for i in (Tournament.TEAMS >> r):
			var a := spot(r, i)
			var b := spot(r + 1, i / 2)
			var mid := (a.x + b.x) * 0.5 if r < 4 else a.x
			if r == 0:
				mid = b.x - 46.0 if a.x < 800.0 else b.x + 46.0
			var pts := PackedVector2Array([a, Vector2(mid, a.y), Vector2(mid, b.y), b])
			var mine: bool = not here.is_empty() and int(here[i]) == 0 and (r < t.results.size() and int(t.results[r][i / 2].w) == 0 or r == t.round_now())
			if mine:
				lit.append({"pts": pts, "color": UiTheme.GOLD, "width": 4.0})
			else:
				var done: bool = r < t.results.size()
				lines.lines.append({"pts": pts, "color": Color(0.55, 0.48, 0.38) if done else Color(0.34, 0.32, 0.32), "width": 2.0})
	lines.lines.append_array(lit)
	put.call(lines, Vector2(800, 450))
	# The crests: every round's as far as it is known.
	for r in Tournament.ROUNDS.size():
		var here := t.places(r)
		for i in here.size():
			var team: int = here[i]
			var gone: bool = r < t.results.size() and int(t.results[r][i / 2].w) != team
			var at := spot(r, i)
			put.call(Heraldry.crest(t.lord_of(team), CREST + 4.0 * r, gone, team == 0), at)
			if r == 0:
				var l := _words(String(Tournament.LORDS[t.lord_of(team)][1]), 17, UiTheme.GOLD if team == 0 else (UiTheme.DIM.darkened(0.25) if gone else UiTheme.WOOD_TEXT))
				l.custom_minimum_size = Vector2(112, 24)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if at.x < 800.0 else HORIZONTAL_ALIGNMENT_RIGHT
				put.call(l, at + Vector2(82.0 if at.x < 800.0 else -82.0, -12.0))
			else:
				var g: Dictionary = t.results[r - 1][i]   # the game that brought them here
				var s := _words(Tournament.score_text(g) + (" OT" if g.ot else ""), 15, UiTheme.GOLD if team == 0 else UiTheme.DIM)
				s.custom_minimum_size = Vector2(70, 20)
				put.call(s, at + Vector2(0.0, CREST * 0.5 + 2.0 * r + 11.0))
	var title := _words("THE CROWN IS WON" if t.over() else String(Tournament.ROUNDS[t.round_now()]).to_upper(), 46, UiTheme.WOOD_TEXT)
	title.custom_minimum_size = Vector2(700, 60)
	put.call(title, Vector2(800, 44))
	put.call(Heraldry.crown(Vector2(110, 84)), CROWN_AT)
	# The middle: the next opponent, or who took the crown.
	var panel := PanelContainer.new()
	var box := UiTheme.vbox(7)
	box.custom_minimum_size.x = 376
	panel.add_child(box)
	var first: Control
	var buttons := []
	if t.over():
		var champ := t.lord_of(t.champion())
		box.add_child(Heraldry.crest(champ, 110.0, false, t.won()))
		box.add_child(_words(Tournament.team_name(champ), 26, UiTheme.GOLD))
		box.add_child(_words("%s is %s of the realm." % [Tournament.lord_name(champ), "queen" if Tournament.is_lady(champ) else "king"], 20, UiTheme.WOOD_TEXT, 376))
		first = menus._button("tour_board_back", "BACK", 300, true, "tour_menu")
		box.add_child(menus._centered(first))
	else:
		var foe: Dictionary = t.teams[t.rival()]
		box.add_child(_words("NEXT OPPONENT", 18, UiTheme.DIM))
		# The crest beside its name and classes (#330: room for YOUR CLASS under the crown).
		var head := UiTheme.hbox(12)
		head.alignment = BoxContainer.ALIGNMENT_CENTER
		head.add_child(Heraldry.crest(int(foe.lord), 70.0))
		var named := UiTheme.vbox(2)
		named.alignment = BoxContainer.ALIGNMENT_CENTER
		named.add_child(_words(Tournament.team_name(int(foe.lord)), 26, UiTheme.GOLD))
		named.add_child(_words(classes_text(foe.roles), 20, UiTheme.WOOD_TEXT))
		head.add_child(named)
		box.add_child(head)
		box.add_child(_rating("STRENGTH", foe.strength))
		box.add_child(_rating("SKILL", foe.skill))
		box.add_child(_rating("TEAMWORK", foe.teamwork))
		# The crowd's odds (#312): what a win pays.
		var bet := t.odds()
		box.add_child(_words("%s: a win pays %d gold" % [Camp.odds_text(bet).capitalize() if bet[0] == bet[1] else Camp.odds_text(bet), Camp.pays(bet)], 19, UiTheme.GOLD))
		var camp_up := not t.night.is_empty()
		var guest: bool = game.tour_guest
		var hosting: bool = game.net.is_host()
		var row := UiTheme.hbox(10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var bots := "Bots: %s%s." % [level_name(t.difficulty), " (the host's)" if guest else ""]   # #330
		if guest:
			_say(put, bots + "   The host starts the match. Pick a teammate to play it, again to give it up.")
		else:
			if not hosting:
				_say(put, bots)
			first = menus._button("tour_play", "PLAY", 140 if camp_up else 190)
			row.add_child(first)
		if camp_up:
			row.add_child(menus._button("tour_camp", "CAMP", 116))
		var out := menus._button("tour_board_back", "LEAVE" if guest else "BACK", 116 if camp_up and not guest else 176, true, "tour_menu")
		row.add_child(out)
		if guest:
			first = out
		box.add_child(row)
		buttons = row.get_children()
		# #330: the class of the skater played from here (a guest's once it has a teammate), kept for the matches after.
		var spot: int = game.tour_my_spot()
		if spot >= 0:
			_class = UiOption.new("Your class", "tour_class", 376)
			_class.set_meta("id", "tour_class")
			_class.stepped.connect(_step_class)
			_class.show_value(UiText.class_name_of(t.my_roles[spot]).capitalize())
			box.add_child(_class)
		# Other people on this PC can take the teammates (offline split screen, as any match), or friends online (#318).
		if guest or hosting or game.tour_devices().size() > 0:
			for k in 2:
				var o := UiOption.new(UiText.class_name_of(t.my_roles[k + 1]).capitalize(), "tour_mate%d" % k, 376)
				o.set_meta("id", "tour_mate%d" % k)
				o.stepped.connect(_step_mate.bind(k))
				_mates.append(o)
				box.add_child(o)
			_show_mates()
		if guest:
			first = _mates[1] if game.tour_is_mine(2) else _mates[0]
		else:
			box.add_child(menus._button("tour_online", "STOP INVITING" if hosting else "INVITE ONLINE", 376))
			if hosting:
				_say(put, bots + "   Friends: JOIN on the front menu.   " + Net.address_line(game.net.port))
				if game.net.steam.on:
					box.add_child(menus._button("tour_friends", "INVITE STEAM FRIENDS", 376))   # #532
	_board.add_child(panel)
	Menus.side_by_side(buttons)   # (#539: right from PLAY went to the row under it)
	panel.reset_size()
	panel.position = Vector2(800.0 - panel.size.x * 0.5, minf(252.0, 834.0 - panel.size.y))
	menus._first["tour_bracket"] = first


func _step_class(dir: int) -> void:
	Audio.ui("move")
	game.tour_step_role(dir)
	if not game.tour_guest:
		refresh()   # (a guest's comes back with the host's answer)


func _step_mate(dir: int, k: int) -> void:
	Audio.ui("move")
	if game.tour_guest:
		game.tour_take(k)
		return
	game.tour_step_mate(k, dir)
	_show_mates()


func _show_mates() -> void:
	for k in _mates.size():
		_mates[k].show_value(game.tour_who(k))


# --- the end ---

func _build_end() -> void:
	var v := menus._screen("tour_end", 0.7)
	var inner := UiTheme.vbox(12)
	_end_box = UiTheme.vbox(10)
	_end_box.custom_minimum_size.x = 860
	inner.add_child(_end_box)
	var row := UiTheme.hbox(20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for it in [["tour_again", "NEW TOURNAMENT", "tour_new"], ["tour_see", "SEE THE BRACKET", "tour_see"], ["tour_end_menu", "MENU", "tour_menu"]]:
		row.add_child(menus._button(it[0], it[1], 330, true, it[2]))
	inner.add_child(row)
	v.add_child(menus._panel(inner))
	menus._first["tour_end"] = menus._buttons["tour_again"]
	menus._footer("tour_end", [["Move", "A D", "D-pad"], ["Select", "Enter", "A"], ["Menu", "Esc", "B"]])


func _show_end() -> void:
	_clear(_end_box)
	var t: Tournament = game.tour
	if t == null or not t.over():
		return
	(menus._buttons["tour_again"] as Button).visible = not game.tour_guest   # (the host's to start)
	menus._first["tour_end"] = menus._buttons["tour_see" if game.tour_guest else "tour_again"]
	var champ := t.lord_of(t.champion())
	var rank := "queen" if Tournament.is_lady(champ) else "king"
	if t.won():
		_end_box.add_child(Heraldry.crown(Vector2(220, 150)))
		_end_box.add_child(menus._title("THE CROWN IS YOURS"))
		_end_box.add_child(Heraldry.crest(champ, 150.0, false, true))
		_end_box.add_child(_words("%s is %s of the realm." % [Tournament.lord_name(champ), rank], 30, UiTheme.GOLD))
		var lines := PackedStringArray()
		for r in Tournament.ROUNDS.size():
			var g := t.my_game(r)
			lines.append("%s:  %s beaten  %s%s" % [Tournament.ROUNDS[r],
					Tournament.team_name(t.lord_of(Tournament.loser(g))), Tournament.score_text(g), "  after overtime" if g.ot else ""])
		_end_box.add_child(_words("\n".join(lines), 20))
		return
	var last := t.my_game(t.out_round)
	var by := t.lord_of(t.out_by)
	_end_box.add_child(menus._title("KNOCKED OUT"))
	_end_box.add_child(Heraldry.crest(by, 130.0))
	_end_box.add_child(_words("The %s beat you  %s%s  in the %s." % [Tournament.team_name(by), Tournament.score_text(last),
			" after overtime" if last.ot else "", String(Tournament.ROUNDS[t.out_round]).to_lower()], 24, UiTheme.WOOD_TEXT, 860))
	_end_box.add_child(_words("%s went on to take the crown: %s is %s of the realm." % ["They" if by == champ
			else "The " + Tournament.team_name(champ), Tournament.lord_name(champ), rank], 22, UiTheme.GOLD, 860))
	_end_box.add_child(Heraldry.crest(champ, 96.0))


## For tools and checks: what the open screen says.
func state() -> Dictionary:
	var node: Node = menus._screens.get(menus.screen)
	return {"camp": camp.state() if menus.screen == "tour_camp" else {}, "texts": Menus._texts(node) if menus.screen in SCREENS else [], "mates": _mates.map(func(o): return o.value_text()),
			"class": _class.value_text() if _class != null else "",
			"rows": _rows.map(func(o): return o.value_text()), "lord": lord}
