class_name CampView
extends Control
## The camp between two rounds of the tournament (#312): a spread of the compendium's old book (its table, pages, inks and
## fonts) with the night's cards lying on it as scrolls. Left: what the crowd paid for the last win, and three cards for
## you; right: what your three carry, and three for your teammates. One of each page a night. The rules and numbers are
## Camp's and Tournament's; Game keeps the run (tour_buy, tour_redeal). The pictures: assets/ui/cards (tools/make_cards.py).
##
## Left / right walk the six cards, down the two entries at the foot (new cards, on to the bracket); Esc / B go on too.

const CARDS := "res://assets/ui/cards/"
const CARD := Vector2(240, 461)
const CARD_Y := 266.0
const PAGES := [36.0, 830.0]   # each page's left edge on the 1600 x 900 sheet, 730 wide
const WIDE := 730.0
const SILK := ["ribbon_blue.png", "ribbon_red.png", "ribbon_gold.png"]   # a rank's: common, fine, royal

var game: Node
var menus: Menus
var _page: Control
var _leaf: Control             # what is written tonight
var _said: Label
var _cards: Array[Button] = []    # yours, then the teammates'
var _foot: Array[Button] = []


func _init() -> void:
	name = "CampView"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Opened (TournamentView.opened). Returns what gets the focus: the first card that can be had, else the way on.
func open() -> Control:
	if _page == null:
		_build()
	if game.tour == null or (game.tour as Tournament).night.is_empty():
		return null
	_write()
	_say("")
	return _best()


func _best() -> Control:
	var t: Tournament = game.tour
	for i in _cards.size():
		if t.cannot_buy(i / 3, i % 3) == "":
			return _cards[i]
	return _foot[1]


func _build() -> void:
	var desk := _painted(self, CompendiumArt.TOME + "desk.jpg", Rect2())
	desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = Control.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_page.offset_left = -Compendium.PAGE.x * 0.5
	_page.offset_right = Compendium.PAGE.x * 0.5
	_page.offset_top = -Compendium.PAGE.y * 0.5
	_page.offset_bottom = Compendium.PAGE.y * 0.5
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	move_child(_page, 0)   # (under the prompts, which are here first)
	move_child(desk, 0)
	_painted(_page, CompendiumArt.TOME + "tome.webp", Compendium.BOOK)


func _painted(parent: Control, path: String, r: Rect2) -> TextureRect:
	var p := TextureRect.new()
	if ResourceLoader.exists(path):   # (not yet, for a tool run before the import)
		p.texture = load(path)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _put(text: String, r: Rect2, px: int, ink: Color, head: bool = false, side: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false,
		parent: Control = null) -> Label:
	var l := CompendiumArt.written(text, px, ink, head)
	l.horizontal_alignment = side as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = r.position
	l.size = r.size
	(_leaf if parent == null else parent).add_child(l)
	return l


func _write() -> void:
	if _leaf != null:
		_page.remove_child(_leaf)
		_leaf.queue_free()
	_cards.clear()
	_foot.clear()
	_leaf = Control.new()
	_leaf.size = Compendium.PAGE
	_leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_leaf)
	var t: Tournament = game.tour
	var n: Dictionary = t.night
	var x: float = PAGES[0] + 10.0
	# The purse.
	_put("The camp before the %s" % String(Tournament.ROUNDS[int(n.round)]).to_lower(), Rect2(x, 24, 500, 44), 34, CompendiumArt.RUBRIC, true)
	_put("%d gold" % t.gold, Rect2(x + 500, 24, 210, 44), 36, CompendiumArt.RUBRIC, true, HORIZONTAL_ALIGNMENT_RIGHT)
	var rows := [["You beat the %s at %s" % [Tournament.team_name(int(n.beat)), Camp.odds_text(n.odds)], int(n.pay)],
			["The crowd throws coins for your %d points" % int(n.points), int(n.tips)]]
	if int(n.best) > 0:
		rows.append(["And more for the best on the ice", int(n.best)])
	for i in rows.size():
		_put(rows[i][0], Rect2(x, 78 + i * 34, 620, 32), 24, CompendiumArt.SEPIA)
		_put("+%d" % int(rows[i][1]), Rect2(x + 620, 78 + i * 34, 90, 32), 25, CompendiumArt.OCHRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	x = PAGES[0]
	_rule(x, 194)
	_put("For you, the %s" % _class(0), Rect2(x, 206, WIDE, 44), 32, CompendiumArt.AZURE, true, HORIZONTAL_ALIGNMENT_CENTER)
	# What they carry.
	x = PAGES[1] + 10.0
	_put("What your three carry", Rect2(x, 24, WIDE, 44), 34, CompendiumArt.RUBRIC, true)
	for k in 3:
		var names := PackedStringArray((t.cards[k] as Array).map(func(id): return String(Camp.CARDS[id].name)))
		var line := ", ".join(names) if not names.is_empty() else "nothing yet"
		_put("You" if k == 0 else _class(k), Rect2(x, 78 + k * 34, 130, 32), 24, CompendiumArt.AZURE, true)
		_put(line, Rect2(x + 130, 78 + k * 34, 580, 32), 23 if line.length() < 56 else 19, CompendiumArt.SEPIA if not names.is_empty() else CompendiumArt.FAINT)
	x = PAGES[1]
	_rule(x, 194)
	_put("For a teammate", Rect2(x, 206, WIDE, 44), 32, CompendiumArt.AZURE, true, HORIZONTAL_ALIGNMENT_CENTER)
	for p in 2:
		for i in 3:
			_cards.append(_card(p, i))
	_said = _put("", Rect2(PAGES[0], 742, WIDE, 60), 25, CompendiumArt.RUBRIC, false, HORIZONTAL_ALIGNMENT_CENTER, true)
	_foot.append(_entry("camp_redeal", "New cards, %d gold" % Camp.DRAW, Rect2(PAGES[1] + 20, 748, 330, 50), _redeal))
	_foot.append(_entry("camp_on", "On to the bracket", Rect2(PAGES[1] + 380, 748, 330, 50), func() -> void: menus.show_screen("tour_bracket")))
	_foot[0].modulate.a = 1.0 if t.can_redeal() else 0.45
	for i in _cards.size():
		Compendium._join(_cards[i], "left", _cards[maxi(i - 1, 0)])
		Compendium._join(_cards[i], "right", _cards[mini(i + 1, _cards.size() - 1)])
		Compendium._join(_cards[i], "top", _cards[i])
		Compendium._join(_cards[i], "bottom", _foot[1])
	for i in 2:
		Compendium._join(_foot[i], "left", _foot[0])
		Compendium._join(_foot[i], "right", _foot[1])
		Compendium._join(_foot[i], "top", _cards[3 if i == 0 else 4])
		Compendium._join(_foot[i], "bottom", _foot[i])
	menus._first["tour_camp"] = _best()   # (what had it is gone)


func _class(k: int) -> String:
	return UiText.class_name_of((game.tour as Tournament).my_roles[k]).capitalize()


func _rule(x: float, y: float) -> void:
	var r := CompendiumArt.art("rule", Vector2(WIDE, 8))
	r.position = Vector2(x, y)
	_leaf.add_child(r)


func _entry(id: String, text: String, r: Rect2, on_press: Callable) -> Button:
	var b := Button.new()
	b.theme_type_variation = "Chip"
	b.text = text
	b.position = r.position
	b.size = r.size
	CompendiumArt.inked(b, 30, true)
	Compendium._entry(b)
	b.set_meta("id", id)
	b.pressed.connect(on_press)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(_say.bind(""))
	_leaf.add_child(b)
	return b


## A card: the scroll, its picture, its name and what it does, the price on its rank's silk. The focus lays gold leaf
## behind it; taken, the silk says so; what can't be had any more tonight is faded.
func _card(p: int, i: int) -> Button:
	var t: Tournament = game.tour
	var c: Array = t.page(p)[i]
	var id := String(c[1])
	var info: Dictionary = Camp.CARDS[id]
	var taken := int(t.night.bought[p]) == i
	var b := Button.new()
	b.position = Vector2(float(PAGES[p]) + 5.0 + CARD.x * i, CARD_Y)
	b.size = CARD
	b.set_meta("id", "camp_card%d" % (p * 3 + i))
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var lit := Compendium._slice("leaf.png", [14, 14, 14, 14], [0, 0, 0, 0])
	if lit is StyleBoxTexture:
		for side_ in 4:
			lit.set_expand_margin(side_, 9)
	b.add_theme_stylebox_override("focus", lit)
	b.pressed.connect(_buy.bind(p, i))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(_look_at.bind(p, i))
	b.focus_entered.connect(_lift.bind(b, true))
	b.focus_exited.connect(_lift.bind(b, false))
	_leaf.add_child(b)
	var all := Control.new()   # (faded together, not the gold leaf)
	all.size = CARD
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(all)
	_painted(all, CARDS + "scroll.webp", Rect2(Vector2.ZERO, CARD))
	var y := 42.0
	if p == 1:
		_put("For the %s" % _class(int(c[0])), Rect2(24, 40, 192, 26), 20, CompendiumArt.AZURE, true, HORIZONTAL_ALIGNMENT_CENTER, false, all)
		y = 64.0
	var side := 216.0 - y
	_painted(all, CARDS + id + ".webp", Rect2((CARD.x - side) * 0.5, y, side, side))
	_put(String(info.name), Rect2(20, 221, 200, 32), 24, CompendiumArt.RUBRIC, true, HORIZONTAL_ALIGNMENT_CENTER, false, all)
	_put(String(info.line), Rect2(34, 257, 172, 114), 21, CompendiumArt.SEPIA, false, HORIZONTAL_ALIGNMENT_CENTER, true, all)
	var silk := PanelContainer.new()
	silk.add_theme_stylebox_override("panel", Compendium._slice(SILK[int(info.rank)], [14, 4, 14, 20], [14, 2, 14, 14]))
	silk.position = Vector2(52, 376)
	silk.size = Vector2(136, 58)
	silk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all.add_child(silk)
	var price := CompendiumArt.written("taken" if taken else "%d gold" % Camp.price(id), 25,
			CompendiumArt.SEPIA if int(info.rank) == Camp.ROYAL else CompendiumArt.VELLUM, true)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	silk.add_child(price)
	if int(t.night.bought[p]) >= 0 and not taken:
		all.modulate.a = 0.35
	elif not taken and Camp.price(id) > t.gold:
		all.modulate.a = 0.62
	return b


## The card in focus lies over its neighbours, a little higher.
func _lift(b: Button, up: bool) -> void:
	b.position.y = CARD_Y - (8.0 if up else 0.0)
	b.z_index = 1 if up else 0


func _look_at(p: int, i: int) -> void:
	var t: Tournament = game.tour
	if int(t.night.bought[p]) == i:
		_say("%s takes it." % ("You" if p == 0 else "The " + _class(int(t.page(p)[i][0]))) if p == 1 else "It's yours until the tournament ends.")
	else:
		_say(t.cannot_buy(p, i))


func _say(text: String) -> void:
	if _said != null:
		_said.text = text


func _buy(p: int, i: int) -> void:
	if not game.tour_buy(p, i):
		Audio.ui("back")
		_say((game.tour as Tournament).cannot_buy(p, i))
		return
	Audio.ui("select")
	_write()
	_cards[p * 3 + i].grab_focus()


func _redeal() -> void:
	if not game.tour_redeal():
		Audio.ui("back")
		_say("New cards cost %d gold." % Camp.DRAW if (game.tour as Tournament).gold < Camp.DRAW else "Nothing left to deal tonight.")
		return
	Audio.ui("select")
	_write()
	_foot[0].grab_focus()


## For tools and checks.
func state() -> Dictionary:
	return {"cards": _cards.size(), "said": _said.text if _said != null else "", "page": _page != null}
