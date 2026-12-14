class_name CrossHair
extends Control
## One person's overlay on their own view (full screen, or their split-screen cell): a plain crosshair in the middle,
## the other skaters' name tags (NameTags), and when the screen is split their own tag in the corner and a thin
## border. Shots go exactly where the crosshair points (passes, on A, the way the left stick points: #86); on purpose it
## never says whether a shot is lined up or who a pass will reach (skill, not help).
## Under it, two plain bars: the shot's power while shoot is held (Skater.charge: it fills in 0.75 s, then empties
## again in another colour; let go any time), or the pass's while A is held with the puck (Skater.pass_charge: it fills
## and stays full; #86), and below that the sprint's stamina while it isn't full (its length is
## the class's tank, Skater.ROLES[role].stamina). Under those, a skater with a class ability (Y) sees a thin gold bar
## fill while it recharges (#123: Skater.ability_cd over Match.ability_cooldown); none when it's ready.
## Beside the shot's bar, the shot a let-go would make (#217): SNAP for a tap, WRIST while it fills, SLAP once the top is
## reached (the bar on its way down in ember: the slap is wound up until it empties, the fake).

const WHITE := Color(0.95, 0.98, 1.0)
const SHADOW := Color(0, 0, 0, 0.7)
const POWER_UP := Color(0.78, 0.93, 1.0)     # the meter filling (frost) ...
const POWER_DOWN := UiTheme.EMBER            # ... and on its way back down (ember)
const POWER_W := 96.0
const POWER_H := 7.0
const POWER_Y := 34.0
const STAMINA_W := 56.0        # stamina bar length (canvas px at scale 1) for a 1.0 tank
const STAMINA_H := 4.0
const STAMINA_Y := 50.0
const STAMINA_FILL := Color(0.95, 0.97, 1.0, 0.75)
const STAMINA_BACK := Color(0, 0, 0, 0.45)
const ABILITY_W := 56.0        # the class ability's recharge bar (#123)
const ABILITY_H := 3.0
const ABILITY_Y := 58.0
const ABILITY_FILL := Color(1.0, 0.78, 0.36, 0.85)   # UiTheme.GOLD

var cam: Camera3D
var skater_id := -1
var team := 0
var color := WHITE
var split := false             # one of several cells: draw the border and the tag
var power := -1.0              # 0..1 while shoot is held, else -1
var falling := false           # the meter is past full, on its way back down
var shot_word := ""            # #217: "SNAP", "WRIST" or "SLAP" beside the bar while shoot is held with the puck
var stamina := 1.0
var tank := 1.0
var ability := -1.0            # #123: 0..1 the class ability recharging, -1 ready (or none): no bar
var tags: NameTags
var marks := true              # the crosshair's marks; none for a person in goal (#103: nothing to aim)
var _tag: Label
var _word: Label               # #217: shot_word
var _top_inset := 0.0          # the tag starts this far down (SplitScreen: the score panel is over this cell's corner)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.make()
	tags = NameTags.new()
	tags.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(tags)
	_tag = UiTheme.over("", 26, WHITE, true)
	_tag.position = Vector2(16, 8)
	add_child(_tag)
	_word = UiTheme.over("", 14, WHITE)
	_word.visible = false
	add_child(_word)


func setup(p_cam: Camera3D, s: Skater, tag: String, p_split: bool, tag_texts: Dictionary, teams: Dictionary) -> void:
	cam = p_cam
	skater_id = s.id
	team = s.team
	marks = not s.is_goalie()
	split = p_split
	_tag.text = "%s  %s" % [tag, UiText.class_name_of(s.role)]
	_tag.add_theme_color_override("font_color", UiTheme.team(team))
	_tag.visible = split
	tags.setup(p_cam, s.id, tag_texts, teams)
	_resize()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_resize()
		queue_redraw()


func _resize() -> void:
	var k := _scale()
	_tag.add_theme_font_size_override("font_size", int(maxf(26.0 * k, 18.0)))
	_tag.position = Vector2(16, 8 + _top_inset)
	tags.k = clampf(k, 0.75, 1.1)
	_word.add_theme_font_size_override("font_size", int(maxf(14.0 * k, 11.0)))
	var r := _power_rect()
	_word.position = Vector2(r.end.x + 6.0 * k, r.position.y + r.size.y * 0.5 - 10.0 * k)


## SplitScreen: push the tag down by this much (0: the cell's own corner).
func set_top_inset(px: float) -> void:
	if not is_equal_approx(px, _top_inset):
		_top_inset = px
		_resize()


func _scale() -> float:
	return clampf(minf(size.x / 1600.0, size.y / 900.0) * 1.6, 0.7, 1.2)


func center() -> Vector2:
	return size * 0.5


## The crosshair's marks and the bars under it, in the parent canvas's coordinates (Hud keeps its big text off it).
func marks_rect() -> Rect2:
	var k := _scale()
	return Rect2(position + center() - Vector2(POWER_W * 0.5 + 4.0, 22.0) * k, Vector2(POWER_W + 8.0, 22.0 + STAMINA_Y + 8.0) * k)


func _draw() -> void:
	for s in mock_shapes(true):
		if s.has("line"):
			draw_line(s.line[0], s.line[1], s.color, s.width)
		elif s.has("dot"):
			draw_circle(s.dot, s.r, s.color)
		elif s.get("outline", 0.0) > 0.0:
			draw_rect(s.rect, s.color, false, s.outline)
		else:
			draw_rect(s.rect, s.color)


## Every rendered frame: the shot's power (-1: not held), whether it's on its way down, and the shot's word (#217).
func set_power(p: float, p_falling: bool = false, word: String = "") -> void:
	if not is_equal_approx(p, power) or p_falling != falling:
		power = p
		falling = p_falling
		queue_redraw()
	if word != shot_word:
		shot_word = word
		_word.text = word
		_word.visible = word != ""
		_word.add_theme_color_override("font_color", POWER_DOWN if word == "SLAP" else POWER_UP)


## Every rendered frame: stamina (0..1) and the class's tank.
func set_stamina(p_stamina: float, p_tank: float) -> void:
	p_stamina = clampf(p_stamina, 0.0, 1.0)
	p_tank = clampf(p_tank, 0.5, 2.5)
	if absf(p_stamina - stamina) > 0.001 or not is_equal_approx(p_tank, tank):
		stamina = p_stamina
		tank = p_tank
		queue_redraw()


## Every rendered frame: the class ability's recharge, 0..1 (-1: ready or none; #123).
func set_ability(k: float) -> void:
	k = -1.0 if k < 0.0 or k >= 0.999 else clampf(k, 0.0, 1.0)
	if absf(k - ability) > 0.002:
		ability = k
		queue_redraw()


func _ability_rect() -> Rect2:
	var k := _scale()
	var w := ABILITY_W * k
	return Rect2(center() + Vector2(-w * 0.5, ABILITY_Y * k), Vector2(w, ABILITY_H * k))


func _stamina_rect() -> Rect2:
	var k := _scale()
	var w := STAMINA_W * tank * k
	return Rect2(center() + Vector2(-w * 0.5, STAMINA_Y * k), Vector2(w, STAMINA_H * k))


func _power_rect() -> Rect2:
	var k := _scale()
	var w := POWER_W * k
	return Rect2(center() + Vector2(-w * 0.5, POWER_Y * k), Vector2(w, POWER_H * k))


## Everything _draw paints, as plain shapes in this overlay's own coordinates (tools/ui_shot.gd dumps them too).
## with_shadow: the dark outlines under the marks (drawn, not dumped).
func mock_shapes(with_shadow: bool = false) -> Array:
	var k := _scale()
	var c := center()
	var out := []
	if split:
		out.append({"rect": Rect2(Vector2.ZERO, size), "color": Color(0, 0, 0, 0.9), "outline": 3.0})
	var gap := 7.0 * k
	var tick := 11.0 * k
	var dirs := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
	if with_shadow and marks:
		for dir in dirs:
			out.append({"line": [c + dir * gap, c + dir * (gap + tick)], "color": SHADOW, "width": 5.0 * k})
		out.append({"dot": c, "r": 3.6 * k, "color": SHADOW})
	for dir in dirs:
		if marks:
			out.append({"line": [c + dir * gap, c + dir * (gap + tick)], "color": color, "width": 2.4 * k})
	if with_shadow and marks:
		out.append({"dot": c, "r": 2.0 * k, "color": color})
	if power >= 0.0:
		var r := _power_rect()
		out.append({"rect": r.grow(2.0 * k), "color": SHADOW})
		out.append({"rect": Rect2(r.position, Vector2(r.size.x * clampf(power, 0.0, 1.0), r.size.y)),
				"color": POWER_DOWN if falling else POWER_UP})
	if stamina < 0.995:
		var r := _stamina_rect()
		out.append({"rect": r.grow(1.5 * k), "color": STAMINA_BACK})
		out.append({"rect": Rect2(r.position, Vector2(r.size.x * stamina, r.size.y)), "color": STAMINA_FILL})
	if ability >= 0.0:
		var r2 := _ability_rect()
		out.append({"rect": r2.grow(1.5 * k), "color": STAMINA_BACK})
		out.append({"rect": Rect2(r2.position, Vector2(r2.size.x * ability, r2.size.y)), "color": ABILITY_FILL})
	return out


## For tools: what is drawn now.
func debug_state() -> Dictionary:
	return {"power": power, "falling": falling, "shot_word": shot_word, "stamina": stamina, "ability": ability, "tag": _tag.text, "tag_visible": _tag.visible,
			"marks": marks}
