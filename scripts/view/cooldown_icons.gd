class_name CooldownIcons
extends Control
## The class ability's and the body check's waits, beside one person's crosshair (#165, Sean: "The next thing I want to
## add is a small icon for using a power with a more visible cooldown timer. I also want a cooldown timer for hitting.").
## CrossHair owns one per person's view (full screen or a split-screen cell); none for a person in goal.
##
## Two gold symbols on dark round plates, drawn in code: the class ability's (bigger, nearest the crosshair: the swing's
## bat, the arrow, the smite's hammer, the ice wall's spikes, the roots' vines; none for a class without one) and the
## body check's (a fist). They sit level with the meters under the crosshair, on the side away from the skater (the
## camera is over the stick side's shoulder, so the skater is drawn on the other side). While one recharges its symbol
## is dimmed under a dark sweep that unwinds clockwise from twelve o'clock, and the seconds left are in the middle
## (whole seconds, one decimal under 3 s); when it's ready again it lights up with a short flash and a ring going out.
## Under each, its button for the person's device (UiText.CONTROLS: Y / V, LB / E).
##
## It reads only Skater.ability(), Skater.ability_cd, Match.ability_cooldown and Skater.cooldown, so an ability's
## change (a fizzled wall's 1 s, abilities with the puck) shows by itself. Skater.cooldown is shared: a deke sets it too
## (Match.DEKE_COOLDOWN, 0.8 s), and the body check waits for it either way, so the fist shows that wait as well.

const PLATE := Color(0.05, 0.06, 0.09, 0.8)
const RIM := Color(0.62, 0.47, 0.24)
const LIT := UiTheme.GOLD
const DIM := Color(0.66, 0.55, 0.38, 0.9)
const SWEEP := Color(0.0, 0.0, 0.0, 0.5)
const FLASH_COL := Color(1.0, 0.93, 0.7)
const R_ABILITY := 22.0        # plate radii (canvas px at scale 1: about 58 px across at 1920x1080 full screen)
const R_CHECK := 14.0
const GAP := 9.0               # between the two plates
const X_OFF := 132.0           # the ability plate's middle, sideways from the crosshair ...
const Y_OFF := 44.0            # ... and down (level with the meters)
const FLASH := 0.45            # s of the "ready" flash
const SEGS := 40               # a circle's sides

var ability := ""              # Skater.ability() ("": none, only the fist)
var pad := false               # the person's device is a gamepad (the hints say Y / LB, else V / E)
var side := 1.0                # +1: right of the crosshair (a right-handed shot's camera), -1 left
var k := 1.0                   # CrossHair's scale
var ab_left := 0.0             # s until the ability can be used again
var ab_whole := 0.0            # the whole of this wait (the sweep's full turn)
var chk_left := 0.0            # s until the body check can be used again (Skater.cooldown)
var chk_whole := Match.CHECK_COOLDOWN
var ab_flash := 0.0            # s left of the ready flash
var chk_flash := 0.0
var _ab_num: Label
var _chk_num: Label
var _ab_key: Label
var _chk_key: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_ab_num = _label(UiTheme.TEXT)
	_chk_num = _label(UiTheme.TEXT)
	_ab_key = _label(UiTheme.DIM)
	_chk_key = _label(UiTheme.DIM)


func _label(col: Color) -> Label:
	var l := UiTheme.over("", 20, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## A match starts: whose icons these are.
func setup(p_ability: String, p_pad: bool) -> void:
	ability = p_ability
	pad = p_pad
	ab_left = 0.0
	chk_left = 0.0
	ab_flash = 0.0
	chk_flash = 0.0
	var ab_row := UiText.control(UiText.ABILITY_ROW)
	var chk_row := UiText.control("Body check")
	_ab_key.text = _keys(ab_row)
	_chk_key.text = _keys(chk_row)
	_layout()


func _keys(row: Array) -> String:
	if row.is_empty():
		return ""
	return String(row[2] if pad else row[1]).replace("|", " ")


## Every rendered frame: the skater's waits now (s), the ability's whole cooldown (Match.ability_cooldown) and the
## stick side (+1 right).
func update_waits(p_ab_left: float, ab_cd: float, p_chk_left: float, p_side: float, dt: float) -> void:
	var redraw := false
	if p_side != side:
		side = p_side
		_layout()
		redraw = true
	# A wait that starts (or jumps up) runs over the ability's whole cooldown; one that drops at once (the Sorcerer's
	# fizzled wall: 1 s left) starts a new, shorter turn of the sweep.
	if p_ab_left > ab_left + 0.001:
		ab_whole = maxf(ab_cd, p_ab_left)
	elif p_ab_left < ab_left - 0.25:
		ab_whole = p_ab_left
	if p_ab_left <= 0.0 and ab_left > 0.0 and ability != "":
		ab_flash = FLASH
	if p_chk_left > chk_left + 0.001:
		chk_whole = maxf(Match.CHECK_COOLDOWN, p_chk_left)
	if p_chk_left <= 0.0 and chk_left > 0.0:
		chk_flash = FLASH
	if absf(p_ab_left - ab_left) > 0.0005 or absf(p_chk_left - chk_left) > 0.0005 or ab_flash > 0.0 or chk_flash > 0.0:
		redraw = true
	ab_left = maxf(p_ab_left, 0.0)
	chk_left = maxf(p_chk_left, 0.0)
	ab_flash = maxf(ab_flash - dt, 0.0)
	chk_flash = maxf(chk_flash - dt, 0.0)
	_ab_num.text = _secs(ab_left) if ability != "" else ""
	_chk_num.text = _secs(chk_left)
	if redraw:
		queue_redraw()


## The seconds left as shown: whole seconds up, one decimal under 3 s; "" when ready.
static func _secs(t: float) -> String:
	if t <= 0.0:
		return ""
	if t < 3.0:
		return "%.1f" % (ceilf(t * 10.0 - 0.001) / 10.0)
	return "%d" % int(ceilf(t - 0.001))


## CrossHair's scale changed (or the cell's size). Never under 1: in a split-screen cell they'd be too small to read.
func set_scale_k(p_k: float) -> void:
	p_k = maxf(p_k, 1.0)
	if not is_equal_approx(p_k, k):
		k = p_k
		_layout()
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


## The plates' middles and radii: [ability (or null), check].
func plates() -> Array:
	var c := size * 0.5
	var ab_c := c + Vector2(side * X_OFF, Y_OFF) * k
	if ability == "":
		return [null, {"c": ab_c + Vector2(0.0, (R_ABILITY - R_CHECK) * k), "r": R_CHECK * k}]
	var chk_c := ab_c + Vector2(side * (R_ABILITY + GAP + R_CHECK), R_ABILITY - R_CHECK) * k
	return [{"c": ab_c, "r": R_ABILITY * k}, {"c": chk_c, "r": R_CHECK * k}]


func _layout() -> void:
	if _ab_num == null:
		return
	var p := plates()
	_ab_num.visible = p[0] != null
	_ab_key.visible = p[0] != null
	if p[0] != null:
		_place(_ab_num, _ab_key, p[0].c, p[0].r, 0.62)
	_place(_chk_num, _chk_key, p[1].c, p[1].r, 0.78)


func _place(num: Label, key: Label, c: Vector2, r: float, big: float) -> void:
	num.add_theme_font_size_override("font_size", maxi(int(r * 2.0 * big * 0.75), 10))
	num.position = c - Vector2(r, r)
	num.size = Vector2(r, r) * 2.0
	var fk := maxi(int(13.0 * k), 11)
	key.add_theme_font_size_override("font_size", fk)
	key.position = Vector2(c.x - r - 14.0 * k, c.y + r + 1.0 * k)
	key.size = Vector2(r * 2.0 + 28.0 * k, fk * 1.4)


func _draw() -> void:
	for s in mock_shapes():
		if s.has("poly"):
			draw_colored_polygon(s.poly, s.color)
		else:
			draw_polyline(s.line, s.color, s.width, true)


## Everything _draw paints as plain shapes in this control's coordinates: {poly: PackedVector2Array, color} or
## {line: PackedVector2Array, color, width} (tools/ui_shot.gd dumps them).
func mock_shapes() -> Array:
	var out := []
	var p := plates()
	if p[0] != null:
		_plate(out, p[0].c, p[0].r, ability, ab_left, ab_whole, ab_flash)
	_plate(out, p[1].c, p[1].r, "check", chk_left, chk_whole, chk_flash)
	return out


func _plate(out: Array, c: Vector2, r: float, what: String, left: float, whole: float, flash: float) -> void:
	var ready := left <= 0.0
	out.append({"poly": _circle(c, r), "color": PLATE})
	var col := LIT if ready else DIM
	if flash > 0.0:
		col = LIT.lerp(FLASH_COL, flash / FLASH)
	for s in symbol(what):
		var pts := PackedVector2Array()
		for q: Vector2 in s.pts:
			pts.append(c + q * r)
		if s.get("cut", false):
			out.append({"line": pts, "color": PLATE, "width": maxf(float(s.w) * r, 1.0)})
		elif s.has("w"):
			out.append({"line": pts, "color": col, "width": maxf(float(s.w) * r, 1.0)})
		else:
			out.append({"poly": pts, "color": col})
	if not ready:
		var frac := clampf(left / maxf(whole, 0.001), 0.0, 1.0)
		var a0 := -PI * 0.5 + TAU * (1.0 - frac)
		var pie := PackedVector2Array([c])
		var n := maxi(int(SEGS * frac), 2)
		for i in n + 1:
			pie.append(c + Vector2.from_angle(lerpf(a0, PI * 1.5, float(i) / n)) * r)
		if frac > 0.001:
			out.append({"poly": pie, "color": SWEEP})
	var rim := _circle(c, r)
	rim.append(rim[0])
	out.append({"line": rim, "color": (LIT if ready else RIM) if flash <= 0.0 else FLASH_COL, "width": maxf(2.0 * k, 1.0)})
	if flash > 0.0:
		var t := 1.0 - flash / FLASH
		var ring := _circle(c, r * (1.0 + 0.45 * t))
		ring.append(ring[0])
		out.append({"line": ring, "color": Color(FLASH_COL, 0.9 * (1.0 - t)), "width": maxf(3.0 * k * (1.0 - t), 1.0)})


func _circle(c: Vector2, r: float, n: int = SEGS) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r)
	return out


## A point along the diagonal from lower left to upper right: t along it, o across (unit plate).
static func _diag(t: float, o: float) -> Vector2:
	var d := Vector2(1.0, -1.0).normalized()
	return d * t + Vector2(-d.y, d.x) * o


static func _ring(c: Vector2, r: float, n: int = 12) -> Array:
	var out := []
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r)
	return out


## The symbol for an ability (or "check": the body check's fist) on a plate of radius 1, as shapes:
## {pts} a filled polygon, {pts, w} a line of that width; cut: drawn in the plate's colour (a gap).
static func symbol(what: String) -> Array:
	var out := []
	match what:
		"swing":   # the barbarian's bat, swung (a swoosh behind it)
			out.append({"pts": [_diag(-0.72, -0.06), _diag(0.38, -0.2), _diag(0.62, -0.14), _diag(0.66, 0.0),
					_diag(0.62, 0.14), _diag(0.38, 0.2), _diag(-0.72, 0.06)]})
			out.append({"pts": _ring(_diag(-0.74, 0.0), 0.1)})
			var arc := []
			for i in 9:
				arc.append(Vector2.from_angle(lerpf(-PI * 0.95, -PI * 0.55, i / 8.0)) * 0.72)
			out.append({"pts": arc, "w": 0.09})
			var arc2 := []
			for i in 7:
				arc2.append(Vector2.from_angle(lerpf(-PI * 0.9, -PI * 0.62, i / 6.0)) * 0.52)
			out.append({"pts": arc2, "w": 0.06})
		"arrow":   # the Ranger's arrow, flying up and right
			out.append({"pts": [_diag(-0.68, 0.0), _diag(0.42, 0.0)], "w": 0.1})
			out.append({"pts": [_diag(0.78, 0.0), _diag(0.36, 0.24), _diag(0.36, -0.24)]})
			for o in [1.0, -1.0]:
				out.append({"pts": [_diag(-0.38, 0.0), _diag(-0.56, 0.22 * o), _diag(-0.8, 0.22 * o), _diag(-0.64, 0.0)]})
		"smite":   # the Paladin's smite: a war hammer struck down, light bursting round its head
			out.append({"pts": [Vector2(-0.07, -0.06), Vector2(0.07, -0.06), Vector2(0.07, 0.74), Vector2(-0.07, 0.74)]})
			out.append({"pts": [Vector2(-0.42, -0.4), Vector2(0.42, -0.4), Vector2(0.42, -0.06), Vector2(-0.42, -0.06)]})
			for a in [-90.0, -128.0, -52.0, -162.0, -18.0]:
				var dir := Vector2.from_angle(deg_to_rad(a))
				var c := Vector2(0.0, -0.23)
				var r0 := 0.5 if absf(a + 90.0) < 1.0 else 0.56
				out.append({"pts": [c + dir * r0, c + dir * (r0 + 0.2)], "w": 0.09})
		"wall":    # the Sorcerer's ice wall: jagged spikes on a line of ice
			out.append({"pts": [Vector2(-0.72, 0.52), Vector2(-0.5, -0.22), Vector2(-0.24, 0.52)]})
			out.append({"pts": [Vector2(-0.3, 0.52), Vector2(0.0, -0.72), Vector2(0.3, 0.52)]})
			out.append({"pts": [Vector2(0.24, 0.52), Vector2(0.48, -0.36), Vector2(0.72, 0.52)]})
			out.append({"pts": [Vector2(-0.78, 0.5), Vector2(0.78, 0.5), Vector2(0.72, 0.64), Vector2(-0.72, 0.64)]})
		"roots":   # the Druid's roots: vines curling up out of the ice, a leaf on each
			out.append({"pts": [Vector2(-0.7, 0.62), Vector2(0.7, 0.62)], "w": 0.1})
			for v in [[-0.34, 1.0, 1.25], [0.34, -1.0, 1.1], [0.0, 1.0, 0.75]]:
				var x0: float = v[0]
				var sgn: float = v[1]
				var hgt: float = v[2]
				var pts := []
				for i in 11:
					var t := i / 10.0
					pts.append(Vector2(x0 + sgn * 0.16 * sin(t * 5.0), 0.62 - hgt * t))
				var tip: Vector2 = pts[pts.size() - 1]
				var curl := tip + Vector2(sgn * 0.11, 0.0)   # the tip curls over
				for i in range(1, 7):
					pts.append(curl + Vector2.from_angle((PI if sgn > 0.0 else 0.0) + sgn * i * 0.5) * 0.11)
				out.append({"pts": pts, "w": 0.085})
				var leaf_at: Vector2 = pts[4]
				var lf := []
				for i in 10:
					var a := TAU * i / 10.0
					lf.append(leaf_at + Vector2(cos(a) * 0.15, sin(a) * 0.07).rotated(-sgn * 0.6) + Vector2(-sgn * 0.15, 0.0))
				out.append({"pts": lf})
		"check":   # the body check: a fist, and the knock it lands
			out.append({"pts": [Vector2(-0.5, -0.14), Vector2(0.26, -0.14), Vector2(0.3, 0.38), Vector2(0.12, 0.5),
					Vector2(-0.4, 0.5), Vector2(-0.54, 0.3)]})
			for i in 4:
				out.append({"pts": _ring(Vector2(-0.42 + i * 0.22, -0.16), 0.13, 10)})
			out.append({"pts": [Vector2(-0.2, 0.5), Vector2(0.06, 0.5), Vector2(0.06, 0.74), Vector2(-0.2, 0.74)]})
			for i in 3:
				var x := -0.31 + i * 0.22
				out.append({"pts": [Vector2(x, -0.2), Vector2(x, 0.06)], "w": 0.06, "cut": true})
			out.append({"pts": [Vector2(-0.5, 0.18), Vector2(-0.06, 0.18)], "w": 0.07, "cut": true})
			for a in [-35.0, 0.0, 35.0]:
				var dir := Vector2.from_angle(deg_to_rad(a))
				out.append({"pts": [Vector2(0.18, 0.16) + dir * 0.36, Vector2(0.18, 0.16) + dir * 0.6], "w": 0.08})
	return out


## For tools: what is shown now.
func debug_state() -> Dictionary:
	return {"ability": ability, "ab_left": ab_left, "ab_whole": ab_whole, "ab_text": _ab_num.text, "ab_flash": ab_flash,
			"chk_left": chk_left, "chk_whole": chk_whole, "chk_text": _chk_num.text, "chk_flash": chk_flash,
			"ab_key": _ab_key.text, "chk_key": _chk_key.text, "visible": is_visible_in_tree(), "side": side}
