class_name CompendiumArt
extends UiGlyph
## The compendium's hand (#286): its inks, its two fonts, and its drawings, pen lines and washes on the page, as plain
## shapes (UiGlyph's shapes(): what _draw and tools/ui_shot.gd paint):
##   "radar"  a class's spider chart (values) over the average of every class (other), both 0..1 a corner
##   "icon"   an ability's symbol in a roundel (CooldownIcons.symbol); a passive's is a star
##   "meter"  the shot meter over time, the part each of the three shots takes
##   "net"    the goal from the front, the five spots a goalie can cover
##   "rink"   the rink from above, its lines and dots, the puck's way on an icing
##   "emblem" a picture for a topic without a figure of its own (what: "sticks", "skate", "pass", "weave" or a symbol's name)
##   "rule"   a pen stroke across
## Words on a drawing are Labels, put on it by label_at().

## The book's two fonts (#286; only the compendium's): headings in IM Fell English's small capitals, an old type's worn
## letters; everything else in Alegreya, at BODY_WEIGHT of its 400-900. What they lack comes from Fira Sans Bold.
const HEAD_FONT := "res://assets/fonts/IMFellEnglishSC-Regular.ttf"
const BODY_FONT := "res://assets/fonts/Alegreya.ttf"
const BODY_WEIGHT := 600
const BODY_GAP := 2              # px more between words: they run together small
const HEAD_BOLD := 0.35         # the old type is thin: a little more ink

const TOME := "res://assets/ui/tome/"
const SEPIA := Color(0.17, 0.09, 0.05)         # the words
const FAINT := Color(0.26, 0.16, 0.09)         # asides
const RUBRIC := Color(0.44, 0.035, 0.03)        # headings, numbers
const AZURE := Color(0.06, 0.17, 0.29)          # the other rubric, faded blue
const OCHRE := Color(0.36, 0.2, 0.03)
const GILT := Color(0.85, 0.6, 0.13)          # the perfect shot's band (#329)
const BRONZE := Color(0.66, 0.4, 0.18)        # the great shot's band (#370)
const VELLUM := Color(0.97, 0.91, 0.76)        # words on silk, the light in a roundel
const TEAMS := [AZURE, Color(0.42, 0.13, 0.015)]   # a faction's name, its team's colour as ink

const FLOOR := 0.18            # how far out from the middle a class that is the lowest of all still reaches
const SNAP_COL := AZURE
const WRIST_COL := OCHRE
const SLAP_COL := RUBRIC

static var _fonts := {}

var values: Array[float] = []
var other: Array[float] = []
var what := ""                 # icon, emblem: which
var radius := 100.0            # radar: the outer ring


static func art(p_kind: String, p_size: Vector2, p_color: Color = SEPIA) -> CompendiumArt:
	var g := CompendiumArt.new()
	g.kind = p_kind
	g.color = p_color
	g.custom_minimum_size = p_size
	g.size = p_size
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


static func font(head: bool) -> Font:
	var path := HEAD_FONT if head else BODY_FONT
	if not _fonts.has(path):
		var f: FontVariation = null
		if ResourceLoader.exists(path):
			f = FontVariation.new()
			f.base_font = load(path) as Font
			if head:
				f.variation_embolden = HEAD_BOLD
			else:
				f.spacing_space = BODY_GAP
				f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}   # (full-height figures)
				f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): BODY_WEIGHT}
			f.fallbacks = [UiTheme.serif()]
		_fonts[path] = f
	return _fonts[path]


## A piece of writing in one of the book's two hands. Everything written in the compendium comes through here or inked().
static func written(text: String, size_: int, ink: Color = SEPIA, head: bool = false) -> Label:
	var l := UiTheme.label(text, "", ink)
	inked(l, size_, head)
	l.add_theme_constant_override("line_spacing", 0)
	return l


## A button's or a label's own font and size, as written() does.
static func inked(c: Control, size_: int, head: bool) -> void:
	var f := font(head)
	if f != null:
		c.add_theme_font_override("font", f)
	c.add_theme_font_size_override("font_size", size_)


## Words on the drawing, centred on a point of it (w: the box they wrap in).
func label_at(text: String, at: Vector2, w: float, font_size: int, color_: Color, lines: int = 1) -> Label:
	var l := written(text, font_size, color_)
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
		"emblem":
			return _emblem()
		"rule":
			return _pen(PackedVector2Array([Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5)]), Color(color, 0.7), 1.6)
	return super()


# --- the pen ---

## A line as a hand draws it: it wavers a little, and the nib goes over it a second time, lighter.
static func _pen(p: PackedVector2Array, col: Color, w: float, waver: float = 0.7) -> Array:
	var one := PackedVector2Array()
	var two := PackedVector2Array()
	for i in p.size() - 1:
		var n := maxi(int(p[i].distance_to(p[i + 1]) / 16.0), 1)
		for k in n:
			var at := p[i].lerp(p[i + 1], float(k) / n)
			one.append(at + _shake(at) * waver)
			two.append(at + _shake(at + Vector2(31, 7)) * waver * 1.5)
	var end := p[p.size() - 1]
	one.append(end + _shake(end) * waver)
	two.append(end + _shake(end + Vector2(31, 7)) * waver * 1.5)
	return [{"line": one, "color": col, "width": w}, {"line": two, "color": Color(col, col.a * 0.4), "width": maxf(w * 0.6, 1.0)}]


## The same little slip of the hand for the same spot, always.
static func _shake(at: Vector2) -> Vector2:
	var r := Vector2(sin(at.x * 12.9898 + at.y * 78.233), sin(at.x * 39.346 + at.y * 11.135)) * 43758.5453
	return Vector2(r.x - floorf(r.x), r.y - floorf(r.y)) * 2.0 - Vector2.ONE


## Pen strokes side by side across a convex shape.
static func _hatch(p: PackedVector2Array, col: Color, gap: float = 6.0, way: Vector2 = Vector2(1, -1)) -> Array:
	var out := []
	var dir := way.normalized()
	var side := dir.orthogonal()
	var lo := INF
	var hi := -INF
	for q in p:
		lo = minf(lo, q.dot(side))
		hi = maxf(hi, q.dot(side))
	var t := lo + gap * 0.7
	while t < hi:
		var a := side * t - dir * 2000.0
		var cut := []
		for i in p.size():
			var x: Variant = Geometry2D.segment_intersects_segment(a, a + dir * 4000.0, p[i], p[(i + 1) % p.size()])
			if x != null:
				cut.append(x)
		if cut.size() >= 2:
			out.append({"line": PackedVector2Array([cut[0], cut[1]]), "color": col, "width": 1.0})
		t += gap
	return out


## The double line round a figure, a faint wash on the page inside it.
func _border() -> Array:
	var out := [{"poly": _box(Rect2(Vector2.ZERO, size), 1.0), "color": Color(VELLUM, 0.35)}]
	out.append_array(_pen(_closed(_box(Rect2(1, 1, size.x - 2, size.y - 2), 1.0)), SEPIA, 2.2))
	out.append_array(_pen(_closed(_box(Rect2(7, 7, size.x - 14, size.y - 14), 1.0)), Color(RUBRIC, 0.7), 1.0))
	return out


# --- the drawings ---

func _radar() -> Array:
	var out := []
	var n := values.size()
	if n < 3:
		return out
	var c := size * 0.5
	out.append({"poly": _ring(n, 1.0), "color": Color(VELLUM, 0.45)})
	for step in [0.0, 1.0 / 3.0, 2.0 / 3.0]:
		out.append({"line": _closed(_ring(n, step)), "color": Color(SEPIA, 0.35), "width": 1.0})
	out.append_array(_pen(_closed(_ring(n, 1.0)), SEPIA, 2.0))
	for i in n:
		out.append({"line": PackedVector2Array([c, corner(i, 1.0, n)]), "color": Color(SEPIA, 0.4), "width": 1.0})
	var mine := PackedVector2Array()
	for i in n:
		mine.append(corner(i, values[i], n))
	# (pieces from the middle out: the whole outline can cave in, which a single polygon may not)
	for i in n:
		var piece := PackedVector2Array([c, mine[i], mine[(i + 1) % n]])
		out.append({"poly": piece, "color": Color(color, 0.3)})
		out.append_array(_hatch(piece, Color(color, 0.42)))
	for i in other.size():
		out.append_array(_dashes(corner(i, other[i], n), corner((i + 1) % n, other[(i + 1) % n], n), AZURE, 2.4))
	out.append_array(_pen(_closed(mine), color, 3.0, 0.5))
	for p in mine:
		out.append({"poly": _dot(p, 5.0), "color": color})
	return out


func _ring(n: int, v: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(corner(i, v, n))
	return out


## The roundel: light vellum, an ink ring with a red one round it and four points.
func _roundel(c: Vector2, r: float) -> Array:
	var out := []
	for i in 4:
		var way := Vector2.from_angle(i * PI * 0.5 + PI * 0.25)
		out.append({"poly": PackedVector2Array([c + way * (r + 1.0), c + way * (r * 0.84) + way.orthogonal() * r * 0.16,
				c + way * (r * 0.84) - way.orthogonal() * r * 0.16]), "color": RUBRIC})
	out.append({"poly": _dot(c, r * 0.88, 40), "color": VELLUM})
	out.append_array(_pen(_closed(_dot(c, r * 0.88, 40)), SEPIA, 2.2, 0.4))
	out.append({"line": _closed(_dot(c, r * 0.78, 40)), "color": Color(RUBRIC, 0.75), "width": 1.0})
	return out


func _icon() -> Array:
	var r := minf(size.x, size.y) * 0.5 - 2.0
	var c := size * 0.5
	var out := _roundel(c, r)
	if what == "":   # a passive: a four-pointed star
		var star := PackedVector2Array()
		for i in 8:
			star.append(c + Vector2.from_angle(TAU * i / 8.0 - PI * 0.5) * r * (0.58 if i % 2 == 0 else 0.2))
		out.append({"poly": star, "color": color})
	else:
		out.append_array(_symbol(what, c, r * 0.78))
	return out


func _symbol(which: String, c: Vector2, r: float) -> Array:
	var out := []
	for s in CooldownIcons.symbol(which):
		var pts := PackedVector2Array()
		for q: Vector2 in s.pts:
			pts.append(c + q * r)
		var col := VELLUM if s.get("cut", false) else color
		if s.has("w"):
			out.append({"line": pts, "color": col, "width": maxf(float(s.w) * r, 1.0)})
		else:
			out.append({"poly": pts, "color": col})
	return out


## The meter over the time the button is held: up, then down (Match.FILL each), coloured by the shot letting go then makes.
func _meter() -> Array:
	var out := _border()
	var full := Match.FILL * 2.0
	for part in [[0.0, Match.SNAP_T, SNAP_COL], [Match.SNAP_T, Match.FILL, WRIST_COL], [Match.FILL, full, SLAP_COL]]:
		var pts := PackedVector2Array([meter_at(part[0], 0.0), meter_at(part[0], Match.meter(part[0])),
				meter_at(part[1], Match.meter(part[1])), meter_at(part[1], 0.0)])
		if part[0] == 0.0:
			pts.remove_at(0)   # (it starts empty)
		if part[1] == full:
			pts.remove_at(3)
		out.append({"poly": pts, "color": Color(part[2], 0.28)})
		out.append_array(_hatch(pts, Color(part[2], 0.5), 7.0))
		var top := PackedVector2Array([meter_at(part[0], Match.meter(part[0])), meter_at(part[1], Match.meter(part[1]))])
		out.append_array(_pen(top, part[2], 3.4))
	for type: String in Match.PERFECT:      # #329: the bands; #370: the wrist's great (bronze), the slap's perfect (gold)
		var band: Vector2 = Match.PERFECT[type]
		var gold := PackedVector2Array([meter_at(band.x, 0.0), meter_at(band.x, Match.meter(band.x)),
				meter_at(band.y, Match.meter(band.y)), meter_at(band.y, 0.0)])
		out.append({"poly": gold, "color": Color(GILT if type == Match.SLAP else BRONZE, 0.95)})
		out.append({"line": _closed(gold), "color": SEPIA, "width": 1.6})
	out.append_array(_pen(PackedVector2Array([meter_at(0.0, 0.0), meter_at(full, 0.0)]), SEPIA, 2.2))
	return out


## Where the meter at m (0..1) is on the drawing after t seconds of holding.
func meter_at(t: float, m: float) -> Vector2:
	return Vector2(lerpf(24.0, size.x - 24.0, t / (Match.FILL * 2.0)), lerpf(size.y - 84.0, 66.0, m))


func _net() -> Array:
	var out := _border()
	var r := net_rect()
	for i in range(1, 12):
		var x := lerpf(r.position.x, r.end.x, i / 12.0)
		out.append({"line": PackedVector2Array([Vector2(x, r.position.y), Vector2(x, r.end.y)]), "color": Color(SEPIA, 0.2), "width": 1.0})
	for i in range(1, 10):
		var y := lerpf(r.position.y, r.end.y, i / 10.0)
		out.append({"line": PackedVector2Array([Vector2(r.position.x, y), Vector2(r.end.x, y)]), "color": Color(SEPIA, 0.2), "width": 1.0})
	for i in 5:
		out.append({"poly": _dot(net_spot(i), 8.0), "color": RUBRIC})
		out.append({"line": _closed(_dot(net_spot(i), 12.0)), "color": RUBRIC, "width": 1.4})
	var posts := PackedVector2Array([Vector2(r.position.x, r.end.y), r.position, Vector2(r.end.x, r.position.y), r.end])
	out.append({"line": posts, "color": Color(0.62, 0.16, 0.1), "width": 9.0})
	for off: float in [-5.0, 5.0]:
		var g := r.grow(off)
		out.append_array(_pen(PackedVector2Array([Vector2(g.position.x, r.end.y), g.position, Vector2(g.end.x, g.position.y),
				Vector2(g.end.x, r.end.y)]), SEPIA, 1.6))
	out.append_array(_pen(PackedVector2Array([Vector2(18, r.end.y + 4), Vector2(size.x - 18, r.end.y + 4)]), SEPIA, 2.2))
	return out


func net_rect() -> Rect2:
	return Rect2(34, 60, size.x - 68, size.y - 110)


## The five spots a goalie's moves cover, as he sees them from behind: glove, blocker, left pad, right pad, five-hole.
func net_spot(i: int) -> Vector2:
	var r := net_rect()
	return r.position + r.size * ([Vector2(0.23, 0.12), Vector2(0.77, 0.12), Vector2(0.23, 0.72), Vector2(0.77, 0.72), Vector2(0.5, 0.42)][i] as Vector2)


## The rink lying down, its left end the far one.
func _rink() -> Array:
	var out := _border()
	var k := (size.x - 44.0) / (Rink.HALF_L * 2.0)
	var mid := Vector2(size.x * 0.5, 36.0 + Rink.HALF_W * k)
	var ice := PackedVector2Array()
	for q in 4:
		var sgn := [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][q] as Vector2
		var at := mid + Vector2(sgn.x * (Rink.HALF_L * k - 26.0), sgn.y * (Rink.HALF_W * k - 26.0))
		for i in 7:
			ice.append(at + Vector2.from_angle(-PI * 0.5 + q * PI * 0.5 + i * PI / 12.0) * 26.0)
	out.append({"poly": ice, "color": Color(0.78, 0.83, 0.8, 0.75)})
	out.append_array(_hatch(ice, Color(AZURE, 0.12), 9.0))
	for l in [[0.0, RUBRIC, 4.0], [Rink.BLUE_Z, AZURE, 4.0], [-Rink.BLUE_Z, AZURE, 4.0], [Rink.GOAL_Z, RUBRIC, 1.6], [-Rink.GOAL_Z, RUBRIC, 1.6]]:
		var x := mid.x + float(l[0]) * k
		var h := Rink.HALF_W * k - (5.0 if absf(l[0]) > Rink.HALF_L * 0.8 else 0.0)
		out.append_array(_pen(PackedVector2Array([Vector2(x, mid.y - h), Vector2(x, mid.y + h)]), l[1], l[2]))
	out.append_array(_pen(_closed(ice), SEPIA, 3.0))
	# An icing: the puck from the near side of the red line, past the far goal line.
	var from := mid + Vector2(Rink.BLUE_Z * 0.6 * k, Rink.HALF_W * 0.45 * k)
	var to := Vector2(mid.x - (Rink.GOAL_Z + 1.2) * k, from.y - 26.0)
	out.append_array(_dashes(from, to, SEPIA, 3.0))
	var way := (to - from).normalized()
	out.append({"poly": PackedVector2Array([to + way * 8.0, to + way.orthogonal() * 8.0 - way * 7.0, to - way.orthogonal() * 8.0 - way * 7.0]),
			"color": SEPIA})
	out.append({"poly": _dot(from, 7.0), "color": SEPIA})
	return out


func _emblem() -> Array:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 4.0
	var out := []
	# Rays round it, long and short.
	for i in 48:
		var way := Vector2.from_angle(TAU * i / 48.0)
		out.append({"line": PackedVector2Array([c + way * r * 0.9, c + way * r * (1.0 if i % 2 == 0 else 0.95)]),
				"color": Color(RUBRIC, 0.8), "width": 1.6})
	out.append_array(_roundel(c, r * 0.9))
	var k := r * 0.62
	match what:
		"sticks", "puck":
			for s: float in [1.0, -1.0]:
				var top := c + Vector2(-0.72 * s, -0.92) * k
				var heel := c + Vector2(0.5 * s, 0.62) * k
				var toe := c + Vector2(0.98 * s, 0.56) * k
				var side := (heel - top).normalized().orthogonal() * k * 0.055
				out.append({"poly": PackedVector2Array([top + side, heel + side, heel - side, top - side]), "color": OCHRE})
				var blade := PackedVector2Array([heel + Vector2(-0.07 * s, -0.12) * k, toe + Vector2(0.0, -0.1) * k, toe + Vector2(0.04 * s, 0.06) * k,
						heel + Vector2(0.02 * s, 0.14) * k])
				out.append({"poly": blade, "color": SEPIA})
				out.append_array(_pen(PackedVector2Array([top + side, heel + side, heel - side, top - side, top + side]), SEPIA, 1.8))
			out.append_array(_puck(c + Vector2(0.0, 0.94) * k, k * 0.24))
		"skate":
			var boot := PackedVector2Array()
			for q: Vector2 in [Vector2(-0.62, -0.9), Vector2(0.02, -0.9), Vector2(0.08, -0.2), Vector2(0.62, 0.0), Vector2(0.84, 0.26),
					Vector2(0.8, 0.42), Vector2(-0.66, 0.42), Vector2(-0.7, 0.0)]:
				boot.append(c + q * k)
			out.append({"poly": boot, "color": Color(OCHRE, 0.35)})
			out.append_array(_hatch(PackedVector2Array([boot[7], boot[2], boot[3], boot[4], boot[5], boot[6]]), Color(SEPIA, 0.45), 7.0))
			out.append_array(_pen(_closed(boot), SEPIA, 2.6))
			for i in 5:
				var y := -0.74 + i * 0.15
				out.append_array(_pen(PackedVector2Array([c + Vector2(-0.16, y) * k, c + Vector2(0.06, y + 0.05) * k]), SEPIA, 2.0))
			for x: float in [-0.46, 0.5]:
				out.append_array(_pen(PackedVector2Array([c + Vector2(x, 0.42) * k, c + Vector2(x, 0.66) * k]), SEPIA, 4.0))
			out.append({"poly": PackedVector2Array([c + Vector2(-0.84, 0.64) * k, c + Vector2(0.94, 0.64) * k, c + Vector2(0.98, 0.7) * k,
					c + Vector2(0.86, 0.79) * k, c + Vector2(-0.74, 0.79) * k]), "color": SEPIA})
		"pass":
			var a := c + Vector2(-0.72, 0.5) * k
			var b := c + Vector2(0.72, -0.5) * k
			for q in [a, b]:
				out.append({"poly": _dot(q, k * 0.2, 24), "color": Color(AZURE, 0.35)})
				out.append_array(_pen(_closed(_dot(q, k * 0.2, 24)), AZURE, 2.4, 0.4))
			var way := (b - a).normalized()
			out.append_array(_dashes(a + way * k * 0.34, b - way * k * 0.46, SEPIA, 3.4))
			var tip := b - way * k * 0.26
			out.append({"poly": PackedVector2Array([tip, tip - way * k * 0.2 + way.orthogonal() * k * 0.12, tip - way * k * 0.2 - way.orthogonal() * k * 0.12]),
					"color": SEPIA})
			out.append_array(_puck(a.lerp(b, 0.45) + Vector2(0.0, 0.36) * k, k * 0.17))
		"weave":
			var path := PackedVector2Array()
			for i in 40:
				var t := i / 39.0
				path.append(c + Vector2(sin(t * TAU * 1.25) * 0.5, lerpf(0.82, -0.72, t)) * k)
			for i in 39:
				if i % 3 != 2:
					out.append({"line": PackedVector2Array([path[i], path[i + 1]]), "color": SEPIA, "width": 3.2})
			for q: Vector2 in [Vector2(0.06, 0.48), Vector2(-0.06, -0.12), Vector2(0.06, -0.6)]:
				out.append_array(_pen(PackedVector2Array([c + (q + Vector2(-0.1, -0.1)) * k, c + (q + Vector2(0.1, 0.1)) * k]), RUBRIC, 3.0))
				out.append_array(_pen(PackedVector2Array([c + (q + Vector2(0.1, -0.1)) * k, c + (q + Vector2(-0.1, 0.1)) * k]), RUBRIC, 3.0))
			out.append_array(_puck(path[0], k * 0.15))
		_:
			out.append_array(_symbol(what, c, k * 1.05))
	return out


## A puck lying on the ice.
static func _puck(c: Vector2, r: float) -> Array:
	var out := []
	for y: float in [0.34, 0.0]:
		var e := PackedVector2Array()
		for i in 24:
			e.append(c + Vector2(cos(TAU * i / 24.0), sin(TAU * i / 24.0) * 0.42 + y) * r)
		out.append({"poly": e, "color": SEPIA})
		if y == 0.0:
			out.append({"line": _closed(e), "color": VELLUM, "width": 1.2})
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
