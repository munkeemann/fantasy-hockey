class_name CompendiumArt
extends UiGlyph
## The compendium's drawings, as plain shapes (UiGlyph's shapes(): what _draw and tools/ui_shot.gd paint):
##   "radar"  a class's spider chart (values) over the average of every class (other), both 0..1 a corner
##   "icon"   an ability's symbol on its plate, as beside the crosshair (CooldownIcons.symbol); a passive's is a star
##   "meter"  the shot meter over time, the part each of the three shots takes
##   "net"    the goal from the front, the five spots a goalie can cover
##   "rink"   the rink from above, its lines and dots, the puck's way on an icing
## Words on a drawing are Labels, put on it by label_at().

const FLOOR := 0.18            # how far out from the middle a class that is the lowest of all still reaches
const PLATE := Color(0.05, 0.06, 0.09, 0.9)
const GRID := Color(0.62, 0.5, 0.36, 0.45)
const SNAP_COL := Color(0.62, 0.88, 1.0)
const WRIST_COL := Color(1.0, 0.78, 0.36)
const SLAP_COL := Color(1.0, 0.46, 0.22)

var values: Array[float] = []
var other: Array[float] = []
var what := ""                 # icon: the ability
var radius := 100.0            # radar: the outer ring


static func art(p_kind: String, p_size: Vector2, p_color: Color = INK) -> CompendiumArt:
	var g := CompendiumArt.new()
	g.kind = p_kind
	g.color = p_color
	g.custom_minimum_size = p_size
	g.size = p_size
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


## Words on the drawing, centred on a point of it (w: the box they wrap in).
func label_at(text: String, at: Vector2, w: float, font_size: int, color_: Color, lines: int = 1) -> Label:
	var l := UiTheme.label(text, "", color_)
	l.add_theme_font_size_override("font_size", font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var h := font_size * 1.45 * lines
	l.position = at - Vector2(w, h) * 0.5
	l.size = Vector2(w, h)
	add_child(l)
	return l


## Corner i of the chart, at v (0..1 of the way from the floor to the outer ring).
func corner(i: int, v: float, n: int) -> Vector2:
	return size * 0.5 + Vector2.from_angle(TAU * i / n - PI * 0.5) * radius * lerpf(FLOOR, 1.0, v)


func shapes() -> Array:
	match kind:
		"radar":
			return _radar()
		"icon":
			return _icon()
		"meter":
			return _meter()
		"net":
			return _net()
		"rink":
			return _rink()
	return super()


func _radar() -> Array:
	var out := []
	var n := values.size()
	if n < 3:
		return out
	var c := size * 0.5
	out.append({"poly": _ring(n, 1.0), "color": Color(PLATE, 0.75)})
	for step in [0.0, 1.0 / 3.0, 2.0 / 3.0, 1.0]:
		out.append({"line": _closed(_ring(n, step)), "color": GRID, "width": 2.0 if step == 1.0 else 1.0})
	for i in n:
		out.append({"line": PackedVector2Array([c, corner(i, 1.0, n)]), "color": GRID, "width": 1.0})
	var mine := PackedVector2Array()
	for i in n:
		mine.append(corner(i, values[i], n))
	# (pieces from the middle out: the whole outline can cave in, which a single polygon may not)
	for i in n:
		out.append({"poly": PackedVector2Array([c, mine[i], mine[(i + 1) % n]]), "color": Color(color, 0.38)})
	for i in other.size():
		out.append_array(_dashes(corner(i, other[i], n), corner((i + 1) % n, other[(i + 1) % n], n), UiTheme.STEEL))
	out.append({"line": _closed(mine), "color": color, "width": 3.0})
	for p in mine:
		out.append({"poly": _dot(p, 5.0), "color": color})
	return out


func _ring(n: int, v: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(corner(i, v, n))
	return out


func _icon() -> Array:
	var r := minf(size.x, size.y) * 0.5 - 2.0
	var c := size * 0.5
	var out := [{"poly": _dot(c, r, 40), "color": PLATE}]
	if what == "":   # a passive: a four-pointed star
		var star := PackedVector2Array()
		for i in 8:
			star.append(c + Vector2.from_angle(TAU * i / 8.0 - PI * 0.5) * r * (0.66 if i % 2 == 0 else 0.22))
		out.append({"poly": star, "color": UiTheme.GOLD})
	for s in CooldownIcons.symbol(what) if what != "" else []:
		var pts := PackedVector2Array()
		for q: Vector2 in s.pts:
			pts.append(c + q * r)
		var col := PLATE if s.get("cut", false) else UiTheme.GOLD
		if s.has("w"):
			out.append({"line": pts, "color": col, "width": maxf(float(s.w) * r, 1.0)})
		else:
			out.append({"poly": pts, "color": col})
	out.append({"line": _closed(_dot(c, r, 40)), "color": UiTheme.GOLD, "width": 2.0})
	return out


## The meter over the time the button is held: up, then down (Match.FILL each), coloured by the shot letting go then makes.
func _meter() -> Array:
	var out := [{"poly": _box(Rect2(Vector2.ZERO, size), 1.0), "color": Color(PLATE, 0.75)}]
	var full := Match.FILL * 2.0
	for part in [[0.0, Match.SNAP_T, SNAP_COL], [Match.SNAP_T, Match.FILL, WRIST_COL], [Match.FILL, full, SLAP_COL]]:
		var pts := PackedVector2Array([meter_at(part[0], 0.0), meter_at(part[0], Match.meter(part[0])),
				meter_at(part[1], Match.meter(part[1])), meter_at(part[1], 0.0)])
		if part[0] == 0.0:
			pts.remove_at(0)   # (it starts empty)
		if part[1] == full:
			pts.remove_at(3)
		out.append({"poly": pts, "color": Color(part[2], 0.6)})
		var top := PackedVector2Array([meter_at(part[0], Match.meter(part[0])), meter_at(part[1], Match.meter(part[1]))])
		out.append({"line": top, "color": part[2], "width": 4.0})
	out.append({"line": PackedVector2Array([meter_at(0.0, 0.0), meter_at(full, 0.0)]), "color": UiTheme.STEEL, "width": 2.0})
	return out


## Where the meter at m (0..1) is on the drawing after t seconds of holding.
func meter_at(t: float, m: float) -> Vector2:
	return Vector2(lerpf(24.0, size.x - 24.0, t / (Match.FILL * 2.0)), lerpf(size.y - 78.0, 62.0, m))


func _net() -> Array:
	var out := [{"poly": _box(Rect2(Vector2.ZERO, size), 1.0), "color": Color(PLATE, 0.75)}]
	var r := net_rect()
	for i in range(1, 12):
		var x := lerpf(r.position.x, r.end.x, i / 12.0)
		out.append({"line": PackedVector2Array([Vector2(x, r.position.y), Vector2(x, r.end.y)]), "color": Color(1, 1, 1, 0.14), "width": 1.0})
	for i in range(1, 8):
		var y := lerpf(r.position.y, r.end.y, i / 8.0)
		out.append({"line": PackedVector2Array([Vector2(r.position.x, y), Vector2(r.end.x, y)]), "color": Color(1, 1, 1, 0.14), "width": 1.0})
	for i in 5:
		out.append({"poly": _dot(net_spot(i), 9.0), "color": UiTheme.GOLD})
	out.append({"line": PackedVector2Array([Vector2(r.position.x, r.end.y), r.position, Vector2(r.end.x, r.position.y), r.end]),
			"color": Color(0.86, 0.2, 0.16), "width": 9.0})
	out.append({"line": PackedVector2Array([Vector2(16, r.end.y + 4), Vector2(size.x - 16, r.end.y + 4)]), "color": Color(UiTheme.FROST, 0.7), "width": 3.0})
	return out


func net_rect() -> Rect2:
	return Rect2(46, 54, size.x - 92, size.y - 100)


## The five spots a goalie's moves cover, as he sees them from behind: glove, blocker, left pad, right pad, five-hole.
func net_spot(i: int) -> Vector2:
	var r := net_rect()
	return r.position + r.size * ([Vector2(0.2, 0.14), Vector2(0.8, 0.14), Vector2(0.2, 0.7), Vector2(0.8, 0.7), Vector2(0.5, 0.42)][i] as Vector2)


## The rink lying down, its left end the far one.
func _rink() -> Array:
	var out := [{"poly": _box(Rect2(Vector2.ZERO, size), 1.0), "color": Color(PLATE, 0.75)}]
	var k := (size.x - 40.0) / (Rink.HALF_L * 2.0)
	var mid := Vector2(size.x * 0.5, 34.0 + Rink.HALF_W * k)
	var ice := PackedVector2Array()
	for q in 4:
		var sgn := [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][q] as Vector2
		var at := mid + Vector2(sgn.x * (Rink.HALF_L * k - 26.0), sgn.y * (Rink.HALF_W * k - 26.0))
		for i in 7:
			ice.append(at + Vector2.from_angle(-PI * 0.5 + q * PI * 0.5 + i * PI / 12.0) * 26.0)
	out.append({"poly": ice, "color": Color(0.8, 0.88, 0.94)})
	var red := Color(0.8, 0.16, 0.16)
	var blue := Color(0.14, 0.32, 0.78)
	for l in [[0.0, red, 5.0], [Rink.BLUE_Z, blue, 5.0], [-Rink.BLUE_Z, blue, 5.0], [Rink.GOAL_Z, red, 2.0], [-Rink.GOAL_Z, red, 2.0]]:
		var x := mid.x + float(l[0]) * k
		var h := Rink.HALF_W * k - (5.0 if absf(l[0]) > Rink.HALF_L * 0.8 else 0.0)
		out.append({"line": PackedVector2Array([Vector2(x, mid.y - h), Vector2(x, mid.y + h)]), "color": l[1], "width": l[2]})
	out.append({"line": _closed(ice), "color": UiTheme.OAK_LIGHT, "width": 5.0})
	# An icing: the puck from the near side of the red line, past the far goal line.
	var from := mid + Vector2(Rink.BLUE_Z * 0.6 * k, Rink.HALF_W * 0.45 * k)
	var to := Vector2(mid.x - (Rink.GOAL_Z + 1.2) * k, from.y - 26.0)
	out.append_array(_dashes(from, to, Color(0.1, 0.08, 0.06), 3.0))
	var way := (to - from).normalized()
	out.append({"poly": PackedVector2Array([to + way * 8.0, to + way.orthogonal() * 8.0 - way * 7.0, to - way.orthogonal() * 8.0 - way * 7.0]),
			"color": Color(0.1, 0.08, 0.06)})
	out.append({"poly": _dot(from, 7.0), "color": Color(0.1, 0.08, 0.06)})
	return out


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var out := p.duplicate()
	out.append(p[0])
	return out


static func _dot(c: Vector2, r: float, n: int = 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r)
	return out


static func _dashes(a: Vector2, b: Vector2, col: Color, w: float = 2.0) -> Array:
	var out := []
	var l := a.distance_to(b)
	var t := 0.0
	while t < l:
		out.append({"line": PackedVector2Array([a.lerp(b, t / l), a.lerp(b, minf(t + 7.0, l) / l)]), "color": col, "width": w})
		t += 12.0
	return out
