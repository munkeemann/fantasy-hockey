class_name CampView
extends Control
## The camp between two rounds of the tournament (#312), as a campfire (#313, the owner: "a campfire scene? like we're
## chilling around the fire with our hockey sticks in the background while a travelling vendor showcases his wares from
## a cart", and of the two concepts "B, from behind"): a painted night, three skaters on a log from behind, a goblin and
## his cart. The night's six cards hang from its rail as scrolls: the first three for you, the others for your
## teammates; one of each a night. A strip under them says what the card in focus does, a scroll at the left what the
## crowd paid. The fire, its light, the sparks and the snow move; the skaters are painted.
##
## The rules and numbers are Camp's and Tournament's; Game keeps the run (tour_buy, tour_redeal). The paintings:
## assets/ui/camp (tools/make_camp.py), the cards assets/ui/cards (tools/make_cards.py), the inks and fonts the
## compendium's. Everything is laid out on the painting's own 1600 x 900, which covers the screen: on a taller one (the Deck)
## it is larger and loses a little at the sides (_edge: what still shows), on a wider one its sides fade
## into the dark (_fades).
##
## Left / right walk the six cards, down the two tags at the right (new cards, on to the bracket); Esc / B go on too.

const CARDS := "res://assets/ui/cards/"
const CAMP := "res://assets/ui/camp/"
const PAGE := Vector2(1600, 900)
const CARD := Vector2(160, 345)
const RAIL := Vector2(514, 128)       # the first card's corner
const CAMPERS := Rect2(512, 486, 800, 349)
const FIRE := Vector2(1010, 758)      # the middle of the fire's foot
const STRIP := Rect2(486, 742, 850, 96)
const NIGHT := Color(0.02, 0.025, 0.07)
const SILK := ["ribbon_blue.png", "ribbon_red.png", "ribbon_gold.png"]   # a rank's: common, fine, royal

var game: Node
var menus: Menus
var _page: Control
var _fades: Array[TextureRect] = []   # the painting's sides into the dark, on a wider screen
var _leaf: Control             # the cards and what is written tonight
var _cards: Array[Button] = []    # yours, then the teammates'
var _foot: Array[Button] = []
var _glow: TextureRect
var _sparks: CPUParticles2D
var _snow: CPUParticles2D
var _t := 0.0
var _name_: Label
var _does: Label
var _has: Label


func _init() -> void:
	name = "CampView"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func _ready() -> void:
	set_process(false)   # (until it is built and up: _awake)


## Opened (TournamentView.opened). Returns what gets the focus: the first card that can be had, else the way on.
func open() -> Control:
	if _page == null:
		_build()
	if game.tour == null or (game.tour as Tournament).night.is_empty():
		return null
	_fit()
	_write()
	return _best()


## Drawn again with the focus where it was (a friend bought a card, #318).
func refresh() -> void:
	if _page == null or (game.tour as Tournament).night.is_empty():
		return
	var at := -1
	var all := _cards + _foot
	for i in all.size():
		if all[i].has_focus():
			at = i
	_write()
	(_cards + _foot)[at if at >= 0 else _cards.size() + 1].grab_focus()


func _best() -> Control:
	for i in _cards.size():
		if game.tour_cannot_buy(i / 3, i % 3) == "":
			return _cards[i]
	return _foot[1]


# --- the night ---

func _build() -> void:
	var night := ColorRect.new()
	night.color = NIGHT
	night.set_anchors_preset(Control.PRESET_FULL_RECT)
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(night)
	_page = Control.new()
	_page.size = PAGE
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	move_child(_page, 0)   # (under the prompts, which are here first)
	move_child(night, 0)
	_painted(_page, CAMP + "cart.jpg", Rect2(Vector2.ZERO, PAGE))
	for k in 2:
		var f := _painted(_page, "", Rect2(1300.0 * k, 0, 300, 900))
		f.texture = _shade()
		f.flip_h = k == 1
		_fades.append(f)
	_snow = CPUParticles2D.new()
	_snow.position = Vector2(800, -20)
	_snow.amount = 110
	_snow.lifetime = 14.0
	_snow.preprocess = 14.0
	_snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_snow.emission_rect_extents = Vector2(900, 8)
	_snow.direction = Vector2(0.15, 1.0)
	_snow.spread = 12.0
	_snow.gravity = Vector2.ZERO
	_snow.initial_velocity_min = 45.0
	_snow.initial_velocity_max = 90.0
	_snow.scale_amount_min = 1.5
	_snow.scale_amount_max = 4.0
	_snow.color = Color(0.85, 0.9, 1.0, 0.55)
	_page.add_child(_snow)
	# The fire: its stones, two painted flames (the back one turned round), its light on the snow and the cart.
	_glow = _painted(_page, "", Rect2(FIRE - Vector2(430, 330), Vector2(860, 560)))
	_glow.texture = _light()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.modulate = Color(1, 1, 1, 0.5)
	_painted(_page, CAMP + "firepit.webp", Rect2(FIRE.x - 130, FIRE.y - 62, 260, 112))
	for k in 2:
		var w := 200.0 - 50.0 * k
		var f := _painted(_page, CAMP + "flames.webp", Rect2(FIRE.x - w * 0.5 - 18.0 + 44.0 * k, FIRE.y - w * 1.18 + 4.0 * k, w, w * 1.2))
		f.flip_h = k == 1
		var lick := ShaderMaterial.new()
		if ResourceLoader.exists(CAMP + "flames.gdshader"):
			lick.shader = load(CAMP + "flames.gdshader") as Shader
			lick.set_shader_parameter("phase", k * 3.7)
			f.material = lick
	_sparks = CPUParticles2D.new()
	_sparks.position = FIRE - Vector2(0, 110)
	_sparks.amount = 16
	_sparks.lifetime = 2.6
	_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 34.0
	_sparks.direction = Vector2(0, -1)
	_sparks.spread = 22.0
	_sparks.gravity = Vector2(14, -22)
	_sparks.initial_velocity_min = 35.0
	_sparks.initial_velocity_max = 80.0
	_sparks.scale_amount_min = 1.5
	_sparks.scale_amount_max = 3.5
	var burn := Gradient.new()
	burn.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	burn.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	_sparks.color_ramp = burn
	_page.add_child(_sparks)
	_painted(_page, CAMP + "campers.webp", CAMPERS)
	var dusk := ColorRect.new()   # (the key hints are white: not on bare snow)
	dusk.color = Color(NIGHT, 0.72)
	dusk.position = Vector2(-600, 838)
	dusk.size = Vector2(2800, 62)
	dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(dusk)
	resized.connect(_fit)
	visibility_changed.connect(_awake)
	_awake()


static func _shade() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, NIGHT)
	g.set_color(1, Color(NIGHT, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	return tex


static func _light() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.55, 0.18, 0.75))
	g.set_color(1, Color(1.0, 0.4, 0.1, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	return tex


## Nothing moves, or costs anything, while another screen is up.
func _awake() -> void:
	var on := is_visible_in_tree()
	set_process(on)
	_snow.emitting = on
	_sparks.emitting = on


func _process(dt: float) -> void:
	_t += dt
	_glow.modulate.a = 0.5 + 0.07 * sin(_t * 6.3) + 0.05 * sin(_t * 10.7 + 1.0)


## The painting over the whole screen: as high as it is, or larger where the screen is taller for its width.
func _fit() -> void:
	if _page == null or size.x < 1.0:
		return
	var k := maxf(size.y / PAGE.y, minf(size.x / PAGE.x, size.y / PAGE.y))
	_page.scale = Vector2(k, k)
	_page.position = (size - PAGE * k) * 0.5
	for f in _fades:
		f.visible = _page.position.x > 1.0


## How much of the painting is off the screen at each side, in its own units.
func _edge() -> float:
	return maxf(-_page.position.x / _page.scale.x, 0.0)


func _painted(parent: Control, path: String, r: Rect2) -> TextureRect:
	var p := TextureRect.new()
	if path != "" and ResourceLoader.exists(path):   # (not yet, for a tool run before the import)
		p.texture = load(path)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


# --- tonight ---

func _put(parent: Control, text: String, r: Rect2, px: int, ink: Color, head: bool = false, side: int = HORIZONTAL_ALIGNMENT_CENTER,
		wrap: bool = false) -> Label:
	var l := CompendiumArt.written(text, px, ink, head)
	l.horizontal_alignment = side as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = r.position
	l.size = r.size
	parent.add_child(l)
	return l


func _parchment() -> StyleBoxFlat:
	var box := UiTheme.box(Color(0.93, 0.84, 0.66, 0.97), CompendiumArt.SEPIA, 2, 5, 0)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 7
	return box


## A sheet of parchment to write on.
func _sheet(parent: Control, r: Rect2) -> Panel:
	var s := Panel.new()
	s.add_theme_stylebox_override("panel", _parchment())
	s.position = r.position
	s.size = r.size
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)
	return s


func _write() -> void:
	if _leaf != null:
		_page.remove_child(_leaf)
		_leaf.queue_free()
	_cards.clear()
	_foot.clear()
	_leaf = Control.new()
	_leaf.size = PAGE
	_leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_leaf)
	var t: Tournament = game.tour
	var n: Dictionary = t.night
	var edge := _edge()
	# What the crowd paid.
	var rows := [["The win, %s" % Camp.odds_text(n.odds), int(n.pay)], [("Your %d points" if not game.net.online() else "Top scorer, %d points") % int(n.points), int(n.tips)]]
	if int(n.best) > 0:
		rows.append(["Best on the ice", int(n.best)])
	var purse := _sheet(_leaf, Rect2(edge + 18.0, 18, 322, 128 + 30 * rows.size()))
	_put(purse, "%d gold" % t.gold, Rect2(12, 8, 298, 50), 42, CompendiumArt.RUBRIC, true)
	_put(purse, "Camp before the %s" % String(Tournament.ROUNDS[int(n.round)]).to_lower(), Rect2(8, 61, 306, 26), 21, CompendiumArt.AZURE, true)
	var line := CompendiumArt.art("rule", Vector2(290, 8))
	line.position = Vector2(16, 88)
	purse.add_child(line)
	for i in rows.size():
		_put(purse, rows[i][0], Rect2(16, 102 + i * 30, 236, 30), 21, CompendiumArt.SEPIA, false, HORIZONTAL_ALIGNMENT_LEFT)
		_put(purse, "+%d" % int(rows[i][1]), Rect2(250, 102 + i * 30, 58, 30), 22, CompendiumArt.OCHRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	for p in 2:
		for i in 3:
			_cards.append(_card(p, i))
	var strip := _sheet(_leaf, STRIP)
	_name_ = _put(strip, "", Rect2(12, 1, 826, 33), 27, CompendiumArt.RUBRIC, true)
	_does = _put(strip, "", Rect2(12, 34, 826, 32), 24, CompendiumArt.SEPIA)
	_has = _put(strip, "", Rect2(12, 67, 826, 25), 19, CompendiumArt.FAINT)
	var x := 1600.0 - edge - 18.0 - 226.0
	_foot.append(_tag("camp_redeal", "New cards, %d gold" % Camp.DRAW, Rect2(x, 628, 226, 48), _redeal, "The goblin packs these away and hangs up others."
			if not game.tour_guest else "Only the host can ask for new cards."))
	_foot.append(_tag("camp_on", "On to the bracket", Rect2(x, 686, 226, 48), func() -> void: menus.show_screen("tour_bracket"),
			"The round's results and your next opponent. You can come back."))
	if not t.can_redeal() or game.tour_guest:
		_foot[0].modulate = Color(0.6, 0.57, 0.55)
	for i in _cards.size():
		Compendium._join(_cards[i], "left", _cards[maxi(i - 1, 0)])
		Compendium._join(_cards[i], "right", _cards[mini(i + 1, _cards.size() - 1)])
		Compendium._join(_cards[i], "top", _cards[i])
		Compendium._join(_cards[i], "bottom", _foot[1])
	Compendium._join(_foot[0], "top", _cards[5])
	Compendium._join(_foot[0], "bottom", _foot[1])
	Compendium._join(_foot[1], "top", _foot[0])
	Compendium._join(_foot[1], "bottom", _foot[1])
	for i in 2:
		Compendium._join(_foot[i], "left", _cards[5])
		Compendium._join(_foot[i], "right", _foot[i])
	menus._first["tour_camp"] = _best()   # (what had it is gone)


func _class(k: int) -> String:
	return UiText.class_name_of((game.tour as Tournament).my_roles[k]).capitalize()


func _tag(id: String, text: String, r: Rect2, on_press: Callable, about: String) -> Button:
	var b := Button.new()
	b.theme_type_variation = "Chip"
	b.text = text
	b.position = r.position
	b.size = r.size
	CompendiumArt.inked(b, 24, true)
	Compendium._entry(b)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, _parchment())
	b.set_meta("id", id)
	b.pressed.connect(on_press)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(_say.bind(text, about, ""))
	_leaf.add_child(b)
	return b


## A card on the rail: the scroll, whose it is, its picture, its name, what it does in two or three words, the price on its
## rank's silk. The focus lays gold leaf behind it; taken, the silk says so; what can't be had any more tonight is faded.
func _card(p: int, i: int) -> Button:
	var t: Tournament = game.tour
	var c: Array = t.page(p)[i]
	var id := String(c[1])
	var info: Dictionary = Camp.CARDS[id]
	var taken := int(t.night.bought[p]) == i
	var b := Button.new()
	b.position = RAIL + Vector2(CARD.x * (p * 3 + i), 0)
	b.size = CARD
	b.set_meta("id", "camp_card%d" % (p * 3 + i))
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var lit := Compendium._slice("leaf.png", [14, 14, 14, 14], [0, 0, 0, 0])
	if lit is StyleBoxTexture:
		for side_ in 4:
			lit.set_expand_margin(side_, 8)
	b.add_theme_stylebox_override("focus", lit)
	b.pressed.connect(_buy.bind(p, i))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(_look_at.bind(p, i))
	b.focus_entered.connect(_lift.bind(b, true))
	b.focus_exited.connect(_lift.bind(b, false))
	_leaf.add_child(b)
	var all := Control.new()   # (dimmed together, not the gold leaf)
	all.size = CARD
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(all)
	_painted(all, CARDS + "scroll.webp", Rect2(Vector2.ZERO, CARD))
	_put(all, "For you" if game.tour_is_mine(int(c[0])) else _class(int(c[0])), Rect2(16, 27, 128, 26), 20, CompendiumArt.AZURE, true)
	_painted(all, CARDS + id + ".webp", Rect2(30, 51, 100, 100))
	var called := _put(all, String(info.name), Rect2(18, 149, 124, 57), 21, CompendiumArt.RUBRIC, true, HORIZONTAL_ALIGNMENT_CENTER, true)
	called.add_theme_constant_override("line_spacing", -5)
	var brief := _put(all, UiText.by_device(String(info.brief), String(menus.last_dev).begins_with("pad")), Rect2(20, 207, 120, 55), 19, CompendiumArt.SEPIA, false, HORIZONTAL_ALIGNMENT_CENTER, true)
	brief.add_theme_constant_override("line_spacing", -4)
	var silk := PanelContainer.new()
	silk.add_theme_stylebox_override("panel", Compendium._slice(SILK[int(info.rank)], [14, 4, 14, 20], [8, 2, 8, 14]))
	silk.position = Vector2(26, 263)
	silk.size = Vector2(108, 52)
	silk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all.add_child(silk)
	var price := CompendiumArt.written("taken" if taken else "%d gold" % Camp.price(id), 21,
			CompendiumArt.SEPIA if int(info.rank) == Camp.ROYAL else CompendiumArt.VELLUM, true)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	silk.add_child(price)
	if int(t.night.bought[p]) >= 0 and not taken:
		all.modulate = Color(0.38, 0.36, 0.38)   # (in the cart's shade: faded, the wood would show through)
	elif not taken and (Camp.price(id) > t.gold or game.tour_guest and not game.tour_is_mine(int(c[0]))):
		all.modulate = Color(0.68, 0.64, 0.62)
	return b


func _look_at(p: int, i: int) -> void:
	var t: Tournament = game.tour
	var c: Array = t.page(p)[i]
	var info: Dictionary = Camp.CARDS[String(c[1])]
	var whose := "you, the %s" % _class(int(c[0])) if game.tour_is_mine(int(c[0])) else "your %s" % _class(int(c[0]))
	var has := PackedStringArray((t.cards[int(c[0])] as Array).map(func(id): return String(Camp.CARDS[id].name)))
	var why: String = game.tour_cannot_buy(p, i)
	if int(t.night.bought[p]) == i:
		why = "Bought. It lasts until the tournament ends."
	_say("%s, for %s" % [info.name, whose], UiText.by_device(String(info.line), String(menus.last_dev).begins_with("pad")), why if why != "" else "Carries now: " + (", ".join(has) if not has.is_empty() else "nothing yet"))


func _say(what: String, does: String, has: String) -> void:
	if _name_ != null:
		_name_.text = what
		_does.text = does
		_has.text = has


## The card in focus hangs over its neighbours, a little lower.
func _lift(b: Button, up: bool) -> void:
	b.position.y = RAIL.y + (8.0 if up else 0.0)
	b.z_index = 1 if up else 0


func _buy(p: int, i: int) -> void:
	if not game.tour_buy(p, i):
		Audio.ui("back")
		return
	Audio.ui("select")
	if game.tour_guest:
		return   # (the host's answer draws it)
	_write()
	_cards[p * 3 + i].grab_focus()


func _redeal() -> void:
	if not game.tour_redeal():
		Audio.ui("back")
		_has.text = "Only the host can ask for new cards." if game.tour_guest else "New cards cost %d gold." % Camp.DRAW if (game.tour as Tournament).gold < Camp.DRAW else "He has nothing more to show you tonight."
		return
	Audio.ui("select")
	_write()
	_foot[0].grab_focus()


## For tools and checks.
func state() -> Dictionary:
	return {"cards": _cards.size(), "said": _has.text if _has != null else "", "page": _page != null}
