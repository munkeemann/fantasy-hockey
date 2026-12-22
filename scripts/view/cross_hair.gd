class_name CrossHair
extends Control
## One person's overlay on their own view (full screen, or their split-screen cell): a plain crosshair in the middle,
## the other skaters' name tags (NameTags), and when the screen is split their own tag in the corner and a thin
## border. Shots go exactly where the crosshair points (passes, on A, the way the left stick points: #86); on purpose it
## never says whether a shot is lined up or who a pass will reach (skill, not help).
## Under it, two plain bars: the shot's power while shoot is held (Skater.charge: it fills in 0.75 s, then empties
## again in another colour; let go any time), or the pass's while A is held with the puck (Skater.pass_charge: it fills
## and stays full; #86), and below that the sprint's stamina while it isn't full (its length is
## the class's tank, Skater.ROLES[role].stamina). Beside them, the class ability's and the body check's icons with their
## cooldowns (#165: CooldownIcons; they took the place of #123's thin gold bar); none for a person in goal.
## Beside the shot's bar, the shot a let-go would make (#217): SNAP for a tap, WRIST while it fills, SLAP once the top is
## reached (the bar on its way down in ember: the slap is wound up until it empties, the fake).
## On the bar, the two bands where they really are (#329, Match.PERFECT): the wrist shot's while it fills, the slap's once
## it has turned; let go in one, a burst off the bar and its word under it (perfect_hit). Since #370 (Sean: "Make the current
## "wrist perfect" shot be a "great" shot, and the one at the end be the "perfect" shot. Great should have a slightly
## different color on the band than perfect") the wrist band is GREAT, in GREAT_BAND, and only the slap's is PERFECT, in gold.

const WHITE := Color(0.95, 0.98, 1.0)
const SHADOW := Color(0, 0, 0, 0.7)
const POWER_UP := Color(0.78, 0.93, 1.0)     # the meter filling (frost) ...
const POWER_DOWN := UiTheme.EMBER            # ... and on its way back down (ember)
const POWER_W := 96.0
const POWER_H := 7.0
const POWER_Y := 34.0
const BAND := UiTheme.GOLD
const GREAT_BAND := Color(0.86, 0.6, 0.34)   # #370: the great shot's band, bronze beside the perfect's gold (Claude's pick)
const BAND_ALPHA := 0.7       # the bands see-through (Sean: "Make the great and perfect shot zones 50% transparent. I can't see where my aiming bar is"; then "only 30% transparency (70% opaque)")
const BAND_OVER := 3.0         # canvas px at scale 1 a gold band stands out over and under the bar
const HIT_TIME := 0.9          # s: the burst and the word of a perfect shot ...
const HIT_BURST := 0.35        # ... the burst of it
const HIT_Y := 60.0            # the word's top, down from the crosshair
const STAMINA_W := 56.0        # stamina bar length (canvas px at scale 1) for a 1.0 tank
const STAMINA_H := 4.0
const STAMINA_Y := 50.0
const STAMINA_FILL := Color(0.95, 0.97, 1.0, 0.75)
const STAMINA_BACK := Color(0, 0, 0, 0.45)

var cam: Camera3D
var skater_id := -1
var team := 0
var color := WHITE
var split := false             # one of several cells: draw the border and the tag
var power := -1.0              # 0..1 while shoot is held, else -1
var falling := false           # the meter is past full, on its way back down
var shot_word := ""            # #217: "SNAP", "WRIST" or "SLAP" beside the bar while shoot is held with the puck
var bands := true              # #329: the gold bands on the meter (none with a guided shot armed)
var stamina := 1.0
var tank := 1.0
var ability := -1.0            # #123: 0..1 the class ability recharging, -1 ready (or none)
var _wait_whole := 0.0           # s: the whole of the ability's wait now (#253, #281)
var _wait_was := 0.0             # s: what was left of it last frame
var tags: NameTags
var icons: CooldownIcons       # #165: the ability's and the body check's cooldowns
var pops: PointPops            # #295: the points this person just earned
var marks := true              # the crosshair's marks; none for a person in goal (#103: nothing to aim)
var _tag: Label
var _word: Label               # #217: shot_word
var _hit: Label                # #329: PERFECT!
var _hit_t := INF              # s since the last perfect shot
var _hit_col := BAND           # #370: the burst's colour, the band that was hit
var _top_inset := 0.0          # the tag starts this far down (SplitScreen: the score panel is over this cell's corner)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.make()
	tags = NameTags.new()
	tags.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(tags)
	icons = CooldownIcons.new()
	add_child(icons)
	pops = PointPops.new()
	add_child(pops)
	_tag = UiTheme.over("", 26, WHITE, true)
	_tag.position = Vector2(16, 8)
	add_child(_tag)
	_word = UiTheme.over("", 14, WHITE)
	_word.visible = false
	add_child(_word)
	_hit = UiTheme.over("PERFECT!", 30, BAND, true)
	_hit.add_theme_constant_override("outline_size", 9)
	_hit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hit.visible = false
	add_child(_hit)


## pad: the person plays on a gamepad (the icons' button hints).
func setup(p_cam: Camera3D, s: Skater, tag: String, p_split: bool, tag_texts: Dictionary, teams: Dictionary,
		pad: bool = false) -> void:
	cam = p_cam
	skater_id = s.id
	team = s.team
	marks = not s.is_goalie()
	split = p_split
	_tag.text = "%s  %s" % [tag, UiText.class_name_of(s.role)]
	_tag.add_theme_color_override("font_color", UiTheme.team(team))
	_tag.visible = split
	tags.setup(p_cam, s.id, tag_texts, teams)
	icons.setup(s.ability(), pad, s.puck_ability())
	icons.visible = marks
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
	if icons != null:
		icons.set_scale_k(k)
	_word.add_theme_font_size_override("font_size", int(maxf(14.0 * k, 11.0)))
	var r := _power_rect()
	_word.position = Vector2(r.end.x + 6.0 * k, r.position.y + r.size.y * 0.5 - 10.0 * k)
	_hit.add_theme_font_size_override("font_size", int(maxf(30.0 * k, 20.0)))
	_hit.size = _hit.get_minimum_size()
	_hit.position = center() + Vector2(-_hit.size.x * 0.5, HIT_Y * k)


## SplitScreen: push the tag down by this much (0: the cell's own corner).
func set_top_inset(px: float) -> void:
	if not is_equal_approx(px, _top_inset):
		_top_inset = px
		_resize()


## The corner tag, in the parent canvas's coordinates (Rect2() with none: the Hud's toasts keep off it, #464).
func tag_rect() -> Rect2:
	return Rect2(position + _tag.position, _tag.get_minimum_size()) if _tag.visible else Rect2()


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


## This person let go in a band (#329): `great` the wrist shot's (#370: GREAT!, bronze), else the slap's (PERFECT!, gold).
func perfect_hit(great := false) -> void:
	_hit_col = GREAT_BAND if great else BAND
	_hit.text = "GREAT!" if great else "PERFECT!"
	_hit.add_theme_color_override("font_color", _hit_col)
	_hit_t = 0.0
	_hit.modulate.a = 1.0
	_hit.visible = true
	queue_redraw()


func _tick_hit(dt: float) -> void:
	if _hit_t >= HIT_TIME:
		return
	_hit_t += dt
	_hit.modulate.a = clampf((HIT_TIME - _hit_t) / 0.3, 0.0, 1.0)
	_hit.visible = _hit_t < HIT_TIME
	queue_redraw()


## The gold band on the meter now (#329): where it lies, 0..1 along the bar, ZERO for none (a pass's meter, none to hit).
func band_now() -> Vector2:
	if not bands or shot_word == "":
		return Vector2.ZERO
	# the wrist's (GREAT) while the bar fills to it, then the slap's (PERFECT) at the peak (#364): as the bar comes up to it
	# and as it turns
	var slap := falling or power > Match.meter((Match.PERFECT[Match.WRIST] as Vector2).y)
	var b: Vector2 = Match.PERFECT[Match.SLAP if slap else Match.WRIST]
	var u := Match.meter(b.x)
	var v := Match.meter(b.y)
	return Vector2(minf(u, v), maxf(u, v))


## Every rendered frame: stamina (0..1) and the class's tank.
func set_stamina(p_stamina: float, p_tank: float) -> void:
	p_stamina = clampf(p_stamina, 0.0, 1.0)
	p_tank = clampf(p_tank, 0.5, 2.5)
	if absf(p_stamina - stamina) > 0.001 or not is_equal_approx(p_tank, tank):
		stamina = p_stamina
		tank = p_tank
		queue_redraw()


## Every rendered frame, before set_cooldowns: whether Y would do anything now (#464, Match.y_none).
func set_target(on: bool) -> void:
	icons.has_target = on


## Every rendered frame: the skater's waits for the icons (#165): its class ability's and its body check's, and its
## stick side (the icons go on the side away from the skater).
func set_cooldowns(s: Skater, dt: float) -> void:
	# A class's two abilities can wait different times (the Monk's, #253; the Druid's, #281; the Barbarian's, #282): the
	# dial runs over the one that started this wait, picked as it starts (or jumps up).
	if s.ability_cd > _wait_was + 0.5 or _wait_was <= 0.0:
		_wait_whole = Match.wait_whole(s, s.ability_cd)
	_wait_was = s.ability_cd
	var cd := _wait_whole
	ability = 1.0 - s.ability_cd / cd if cd > 0.0 and s.ability_cd > 0.0 else -1.0   # #123's fraction, for tools
	icons.update_waits(s.ability_cd, cd, s.cooldown, 1.0 if s.stick_side >= 0.0 else -1.0, dt, s.has_puck)
	pops.tick(dt, icons.side, _scale())
	_tick_hit(dt)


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
		var b := band_now()
		if b != Vector2.ZERO:
			var br := Rect2(r.position + Vector2(r.size.x * b.x, -BAND_OVER * k), Vector2(r.size.x * (b.y - b.x), r.size.y + BAND_OVER * 2.0 * k))
			out.append({"rect": br.grow(1.2 * k), "color": Color(SHADOW, SHADOW.a * BAND_ALPHA)})   # (the bar shows through, Sean)
			var col := BAND if b.y > Match.meter((Match.PERFECT[Match.WRIST] as Vector2).y) + 0.01 else GREAT_BAND   # #370: the slap's gold, the wrist's bronze
			out.append({"rect": br, "color": Color(col.lightened(0.45) if power >= b.x and power <= b.y else col, BAND_ALPHA)})
	if _hit_t < HIT_BURST:
		# the burst: the bar whole and gold, a frame growing off it, sparks to both sides and down
		var u := _hit_t / HIT_BURST
		var r2 := _power_rect()
		var c2 := r2.get_center()
		out.append({"rect": r2.grow(2.0 * k), "color": Color(_hit_col.lightened(0.5), 1.0 - u)})
		out.append({"rect": r2.grow((3.0 + 14.0 * u) * k), "color": Color(_hit_col, 0.9 * (1.0 - u)), "outline": 2.5 * k})
		for i in 12:
			var way := Vector2.from_angle(TAU * (i + 0.5) / 12.0)
			var near := c2 + way * Vector2(r2.size.x * 0.5 + (6.0 + 22.0 * u) * k, (8.0 + 22.0 * u) * k)
			out.append({"line": [near, near + way * (10.0 * (1.0 - u) + 3.0) * k], "color": Color(_hit_col, 1.0 - u), "width": 2.4 * k})
	if stamina < 0.995:
		var r := _stamina_rect()
		out.append({"rect": r.grow(1.5 * k), "color": STAMINA_BACK})
		out.append({"rect": Rect2(r.position, Vector2(r.size.x * stamina, r.size.y)), "color": STAMINA_FILL})
	return out


## For tools: what is drawn now.
func debug_state() -> Dictionary:
	return {"power": power, "falling": falling, "shot_word": shot_word, "stamina": stamina, "ability": ability, "tag": _tag.text, "tag_visible": _tag.visible,
			"marks": marks, "perfect": _hit.visible, "band": band_now()}
