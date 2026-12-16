class_name UiGlyph
extends Control
## Small pictures drawn in code for the join screen's planks (#251): a keyboard with its mouse ("kb"), a gamepad
## ("pad"), the notches of a class's SPD / SHOT / HIT bar ("pips": `value` of `count` lit) and a chain an under-plank
## hangs by ("chain"). shapes() is the one list both _draw and tools/ui_shot.gd (mock_shapes) draw.

const INK := Color(0.97, 0.94, 0.86)

var kind := "kb"
var color := INK
var value := 0
var count := 4
var cell := Vector2(8.0, 18.0)   # pips: one notch


static func make(p_kind: String, p_size: Vector2, p_color: Color = INK) -> UiGlyph:
	var g := UiGlyph.new()
	g.kind = p_kind
	g.color = p_color
	g.custom_minimum_size = p_size
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return g


static func pips(p_value: int, p_count: int, p_cell: Vector2) -> UiGlyph:
	var g := make("pips", Vector2((p_cell.x + 3.0) * p_count - 3.0, p_cell.y), UiTheme.AMBER)
	g.value = p_value
	g.count = p_count
	g.cell = p_cell
	return g


func _draw() -> void:
	for s in shapes():
		if s.has("poly"):
			draw_colored_polygon(s.poly, s.color)
		else:
			draw_polyline(s.line, s.color, s.width, true)


func mock_shapes() -> Array:
	return shapes()


## [{poly: points, color} or {line: points, color, width}], in this control's own coordinates.
func shapes() -> Array:
	var out := []
	var k := minf(size.x, size.y * 2.0) / 60.0   # (the devices are drawn on 60 x 30)
	match kind:
		"kb":
			out.append({"line": _round(Rect2(1, 6, 40, 20), 3.0, k, true), "color": color, "width": 2.0})
			for row in 2:
				for i in 5:
					out.append({"poly": _box(Rect2(5.5 + i * 6.6, 9.5 + row * 5, 3.2, 2.6), k), "color": color})
			out.append({"poly": _box(Rect2(12, 19.8, 18, 2.6), k), "color": color})
			out.append({"line": _round(Rect2(46, 5, 13, 21), 6.0, k, true), "color": color, "width": 2.0})
			out.append({"line": PackedVector2Array([Vector2(52.5, 6) * k, Vector2(52.5, 13) * k]), "color": color, "width": 2.0})
		"pad":
			var body := PackedVector2Array()
			for p: Vector2 in [Vector2(17, 5), Vector2(43, 5), Vector2(50, 9), Vector2(55, 22), Vector2(53, 28),
					Vector2(48, 28), Vector2(41, 20), Vector2(19, 20), Vector2(12, 28), Vector2(7, 28), Vector2(5, 22),
					Vector2(10, 9), Vector2(17, 5)]:
				body.append(p * k)
			out.append({"line": body, "color": color, "width": 2.0})
			out.append({"poly": _box(Rect2(15, 11.5, 9, 3), k), "color": color})
			out.append({"poly": _box(Rect2(18, 8.5, 3, 9), k), "color": color})
			for p: Vector2 in [Vector2(42, 9), Vector2(45.5, 12.5), Vector2(42, 16), Vector2(38.5, 12.5)]:
				out.append({"poly": _box(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), k), "color": color})
		"pips":
			for i in count:
				var r := Rect2(Vector2((cell.x + 3.0) * i, (size.y - cell.y) * 0.5), cell)
				out.append({"poly": _box(r.grow(1.0), 1.0), "color": Color(0.05, 0.03, 0.02, 0.9)})
				out.append({"poly": _box(r, 1.0), "color": color if i < value else Color(0.35, 0.28, 0.22, 0.9)})
		"chain":
			var y := 0.0
			while y < size.y:
				out.append({"line": PackedVector2Array([Vector2(size.x * 0.5, y), Vector2(size.x * 0.5, minf(y + 5.0, size.y))]),
						"color": color, "width": 4.0})
				y += 7.0
	return out


static func _box(r: Rect2, k: float) -> PackedVector2Array:
	return PackedVector2Array([r.position * k, Vector2(r.end.x, r.position.y) * k, r.end * k, Vector2(r.position.x, r.end.y) * k])


## A rectangle with round corners, as a closed line.
static func _round(r: Rect2, rad: float, k: float, close: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c in 4:
		var mid := Vector2(r.end.x - rad if c in [0, 1] else r.position.x + rad, r.end.y - rad if c in [1, 2] else r.position.y + rad)
		for i in 4:
			var a := -PI * 0.5 + c * PI * 0.5 + i * PI / 6.0
			out.append((mid + Vector2(cos(a), sin(a)) * rad) * k)
	if close:
		out.append(out[0])
	return out
