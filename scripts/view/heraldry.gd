class_name Heraldry
extends UiGlyph
## The tournament's drawings (#306), all in code, in UiGlyph's way (shapes() is the one list _draw and tools/ui_shot.gd
## draw): a lord's crest ("crest": a shield in their colour, their symbol on it; greyed when they are out), five stars
## ("stars"), a crown ("crown") and the bracket's lines ("lines").

const GREY := Color(0.36, 0.37, 0.4)
const RIM := Color(0.93, 0.82, 0.56)
const RIM_OUT := Color(0.42, 0.42, 0.44)
const SHIELD := [Vector2(-0.8, -0.92), Vector2(0.8, -0.92), Vector2(0.8, -0.05), Vector2(0.68, 0.32), Vector2(0.4, 0.68),
		Vector2(0.0, 0.98), Vector2(-0.4, 0.68), Vector2(-0.68, 0.32), Vector2(-0.8, -0.05)]

var lord := 0
var gone := false              # crest: they are out
var lit := false               # crest: the person's own, or the one picked
var lines: Array = []          # lines: [{pts, color, width}]


static func crest(p_lord: int, p_size: float, p_gone: bool = false, p_lit: bool = false) -> Heraldry:
	var h := _make("crest", Vector2(p_size, p_size))
	h.lord = p_lord
	h.gone = p_gone
	h.lit = p_lit
	return h


static func stars(p_value: int, p_size: float = 24.0) -> Heraldry:
	var h := _make("stars", Vector2(p_size * 5.0 + 16.0, p_size))
	h.value = p_value
	h.count = 5
	return h


static func crown(p_size: Vector2) -> Heraldry:
	return _make("crown", p_size)


static func _make(p_kind: String, p_size: Vector2) -> Heraldry:
	var h := Heraldry.new()
	h.kind = p_kind
	h.custom_minimum_size = p_size
	h.size = p_size
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return h


func shapes() -> Array:
	match kind:
		"crest":
			return _crest(size * 0.5, minf(size.x, size.y) * 0.5)
		"stars":
			return _stars()
		"crown":
			return _crown()
		"lines":
			return lines.map(func(l): return {"line": l.pts, "color": l.color, "width": l.width})
	return super()


func _crest(c: Vector2, r: float) -> Array:
	var field := Color(String(Tournament.LORDS[lord][4]))
	var mark := Color(String(Tournament.LORDS[lord][5]))
	var rim := RIM
	if gone:
		field = GREY.darkened(0.45)
		mark = GREY
		rim = RIM_OUT
	var out := []
	if lit:
		out.append({"poly": _at(SHIELD, c, r), "color": UiTheme.GOLD})
		r *= 0.88
	out.append({"poly": _at(SHIELD, c, r), "color": field})
	for s in symbol(String(Tournament.LORDS[lord][3])):
		var pts := _at(s.pts, c + Vector2(0.0, -0.08) * r, r * 0.74)
		var col := field if s.get("cut", false) else mark
		if s.has("w"):
			out.append({"line": pts, "color": col, "width": maxf(float(s.w) * r * 0.74, 1.0)})
		else:
			out.append({"poly": pts, "color": col})
	var edge := _at(SHIELD, c, r)
	edge.append(edge[0])
	out.append({"line": edge, "color": rim, "width": maxf(r * 0.08, 1.5)})
	return out


static func _at(pts: Array, c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(c + p * r)
	return out


static func _star(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		out.append(c + Vector2.from_angle(TAU * i / 10.0 - PI * 0.5) * (r if i % 2 == 0 else r * 0.45))
	return out


func _stars() -> Array:
	var out := []
	var d := size.y
	for i in count:
		var c := Vector2(d * 0.5 + i * (d + 4.0), d * 0.52)
		out.append({"poly": _star(c, d * 0.54), "color": Color(0.05, 0.03, 0.02, 0.9)})
		out.append({"poly": _star(c, d * 0.44), "color": UiTheme.GOLD if i < value else Color(0.33, 0.27, 0.22)})
	return out


func _crown() -> Array:
	var c := size * 0.5
	var r := minf(size.x * 0.5, size.y * 0.62)
	var out := []
	var band := [Vector2(-0.78, 0.42), Vector2(0.78, 0.42), Vector2(0.74, 0.68), Vector2(-0.74, 0.68)]
	var points := [Vector2(-0.78, 0.4), Vector2(-0.95, -0.34), Vector2(-0.48, 0.04), Vector2(0.0, -0.62), Vector2(0.48, 0.04),
			Vector2(0.95, -0.34), Vector2(0.78, 0.4)]
	out.append({"poly": _at(points, c, r), "color": UiTheme.GOLD})
	out.append({"poly": _at(band, c, r), "color": UiTheme.GOLD.darkened(0.22)})
	for p: Vector2 in [Vector2(-0.95, -0.36), Vector2(0.0, -0.66), Vector2(0.95, -0.36)]:
		out.append({"poly": _at(CooldownIcons._ring(p, 0.09, 12), c, r), "color": Color(1.0, 0.93, 0.7)})
	for q in [[-0.45, "2d6ea3"], [0.0, "a3202a"], [0.45, "2c6b3c"]]:
		out.append({"poly": _at(CooldownIcons._ring(Vector2(q[0], 0.55), 0.09, 8), c, r), "color": Color(String(q[1]))})
	var edge := _at(points, c, r)
	edge.append(edge[0])
	out.append({"line": edge, "color": Color(0.36, 0.2, 0.04), "width": maxf(r * 0.03, 1.5)})
	return out


## A crest's symbol on a field of radius 1, y down, as CooldownIcons.symbol's shapes: {pts} filled, {pts, w} a line, cut: in
## the shield's colour.
static func symbol(what: String) -> Array:
	var out := []
	match what:
		"snow":
			return CooldownIcons.symbol("freeze")
		"sun":
			return CooldownIcons.symbol("holy_light")
		"arrow":
			return CooldownIcons.symbol("arrow")
		"flame":
			out.append({"pts": [Vector2(0.0, -0.8), Vector2(0.18, -0.46), Vector2(0.44, -0.2), Vector2(0.56, 0.18), Vector2(0.42, 0.56),
					Vector2(0.0, 0.76), Vector2(-0.42, 0.56), Vector2(-0.56, 0.16), Vector2(-0.4, -0.26), Vector2(-0.22, -0.06), Vector2(-0.14, -0.44)]})
			out.append({"pts": [Vector2(0.04, 0.0), Vector2(0.26, 0.34), Vector2(0.0, 0.6), Vector2(-0.24, 0.36)], "cut": true})
		"fish":
			var body := []
			for i in 16:
				body.append(Vector2(0.14 + cos(TAU * i / 16.0) * 0.6, sin(TAU * i / 16.0) * 0.3))
			out.append({"pts": body})
			out.append({"pts": [Vector2(-0.36, 0.0), Vector2(-0.82, -0.36), Vector2(-0.7, 0.0), Vector2(-0.82, 0.36)]})
			out.append({"pts": CooldownIcons._ring(Vector2(0.48, -0.06), 0.07, 8), "cut": true})
		"tower":
			out.append({"pts": [Vector2(-0.4, 0.74), Vector2(-0.34, -0.22), Vector2(-0.52, -0.3), Vector2(-0.52, -0.72), Vector2(-0.3, -0.72),
					Vector2(-0.3, -0.52), Vector2(-0.12, -0.52), Vector2(-0.12, -0.72), Vector2(0.12, -0.72), Vector2(0.12, -0.52),
					Vector2(0.3, -0.52), Vector2(0.3, -0.72), Vector2(0.52, -0.72), Vector2(0.52, -0.3), Vector2(0.34, -0.22), Vector2(0.4, 0.74)]})
			out.append({"pts": [Vector2(-0.14, 0.74), Vector2(-0.14, 0.34), Vector2(0.0, 0.2), Vector2(0.14, 0.34), Vector2(0.14, 0.74)], "cut": true})
		"tree":
			out.append({"pts": [Vector2(-0.1, 0.78), Vector2(-0.1, 0.1), Vector2(0.1, 0.1), Vector2(0.1, 0.78)]})
			for q in [[0.0, -0.46, 0.34], [-0.36, -0.1, 0.3], [0.36, -0.1, 0.3], [0.0, -0.04, 0.3]]:
				out.append({"pts": CooldownIcons._ring(Vector2(q[0], q[1]), q[2], 14)})
		"moon":
			var pts := []
			for i in 15:
				pts.append(Vector2.from_angle(lerpf(-PI * 0.36, -PI * 1.64, i / 14.0)) * 0.74)
			for i in 13:
				pts.append(Vector2(0.3, 0.0) + Vector2.from_angle(lerpf(PI * 0.5, PI * 1.5, i / 12.0)) * 0.56)
			out.append({"pts": pts})
		"hammer":
			out.append({"pts": [Vector2(-0.09, -0.1), Vector2(0.09, -0.1), Vector2(0.09, 0.8), Vector2(-0.09, 0.8)]})
			out.append({"pts": [Vector2(-0.56, -0.62), Vector2(0.56, -0.62), Vector2(0.56, -0.1), Vector2(-0.56, -0.1)]})
		"key":
			out.append({"pts": CooldownIcons._ring(Vector2(0.0, -0.46), 0.32, 16)})
			out.append({"pts": CooldownIcons._ring(Vector2(0.0, -0.46), 0.14, 10), "cut": true})
			out.append({"pts": [Vector2(-0.08, -0.18), Vector2(0.08, -0.18), Vector2(0.08, 0.8), Vector2(-0.08, 0.8)]})
			out.append({"pts": [Vector2(0.08, 0.36), Vector2(0.38, 0.36), Vector2(0.38, 0.5), Vector2(0.08, 0.5)]})
			out.append({"pts": [Vector2(0.08, 0.64), Vector2(0.38, 0.64), Vector2(0.38, 0.78), Vector2(0.08, 0.78)]})
		"star":
			out.append({"pts": Array(_star(Vector2(0.0, 0.04), 0.8))})
		"sword":
			out.append({"pts": [Vector2(0.0, -0.86), Vector2(0.12, -0.66), Vector2(0.12, 0.28), Vector2(-0.12, 0.28), Vector2(-0.12, -0.66)]})
			out.append({"pts": [Vector2(-0.44, 0.28), Vector2(0.44, 0.28), Vector2(0.44, 0.42), Vector2(-0.44, 0.42)]})
			out.append({"pts": [Vector2(-0.07, 0.42), Vector2(0.07, 0.42), Vector2(0.07, 0.7), Vector2(-0.07, 0.7)]})
			out.append({"pts": CooldownIcons._ring(Vector2(0.0, 0.76), 0.11, 10)})
		"axe":
			out.append({"pts": [Vector2(-0.08, -0.82), Vector2(0.08, -0.82), Vector2(0.08, 0.82), Vector2(-0.08, 0.82)]})
			for x: float in [1.0, -1.0]:
				out.append({"pts": [Vector2(0.08 * x, -0.5), Vector2(0.58 * x, -0.76), Vector2(0.7 * x, -0.34), Vector2(0.58 * x, 0.08), Vector2(0.08 * x, -0.18)]})
		"bell":
			out.append({"pts": [Vector2(0.0, -0.72), Vector2(0.26, -0.58), Vector2(0.36, -0.1), Vector2(0.42, 0.26), Vector2(0.64, 0.46),
					Vector2(-0.64, 0.46), Vector2(-0.42, 0.26), Vector2(-0.36, -0.1), Vector2(-0.26, -0.58)]})
			out.append({"pts": CooldownIcons._ring(Vector2(0.0, 0.62), 0.14, 10)})
		"mountain":
			out.append({"pts": [Vector2(-0.8, 0.56), Vector2(-0.2, -0.64), Vector2(0.14, -0.02), Vector2(0.34, -0.3), Vector2(0.8, 0.56)]})
			out.append({"pts": [Vector2(-0.2, -0.44), Vector2(0.0, -0.08), Vector2(-0.14, 0.0), Vector2(-0.24, -0.12), Vector2(-0.38, -0.02)], "cut": true})
		"wave":
			for y: float in [-0.4, 0.06, 0.52]:
				var line := []
				for i in 17:
					line.append(Vector2(-0.74 + i * 1.48 / 16.0, y + sin(i * TAU / 8.0) * 0.14))
				out.append({"pts": line, "w": 0.17})
	return out
