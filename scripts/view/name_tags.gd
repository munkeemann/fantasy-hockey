class_name NameTags
extends Control
## Name tags over the skaters' heads, flat on one view (a person's cell or the broadcast camera's): "P1" for people,
## the class name for bots, in the team's colour. Each view gets its own (a Label3D would be one per skater for every
## camera at once), and a person's own skater has no tag on their own view (it would hang off their crosshair).
## Goalies have none.

const HEAD_UP := 2.2           # m over the ice where the tag hangs
const FAR := 48.0              # m: tags fade out from here ...
const GONE := 60.0             # ... to nothing here
const SIZE_NEAR := 24.0        # font size (canvas px at full scale) up close ...
const SIZE_FAR := 15.0         # ... and far off
const W := 160.0

var cam: Camera3D
var own_id := -1               # the skater whose view this is (no tag)
var texts := {}                # skater id -> what its tag says
var _labels := {}              # skater id -> Label
var _teams := {}               # skater id -> team
var k := 1.0                   # scale (the cell's)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true      # (a tag past the edge showed in the next person's picture, #458)
	theme = UiTheme.make()


func setup(p_cam: Camera3D, p_own: int, p_texts: Dictionary, teams: Dictionary) -> void:
	cam = p_cam
	own_id = p_own
	texts = p_texts.duplicate()
	_teams = teams
	for c in get_children():
		c.queue_free()
	_labels.clear()
	for id in texts:
		if int(id) == own_id:
			continue
		var l := UiTheme.over(String(texts[id]), int(SIZE_NEAR), UiTheme.team(int(teams.get(id, 0))), true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		l.size = Vector2(W, 34)
		l.add_theme_constant_override("outline_size", 7)
		l.visible = false
		add_child(l)
		_labels[id] = l


## Skater `id`'s tag says `text`, in gold when `gold`, else its team's colour (#199).
func set_text(id: int, text: String, gold: bool) -> void:
	texts[id] = text
	var l := _labels.get(id) as Label
	if l == null:
		return
	l.text = text
	l.add_theme_color_override("font_color", UiTheme.GOLD if gold else UiTheme.team(int(_teams.get(id, 0))))


## Every rendered frame: skaters are the drawn ones (interpolated), indexed by id.
func update(skaters: Array) -> void:
	if cam == null or not cam.is_inside_tree():
		return
	var vp := cam.get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var from := cam.global_position
	for id in _labels:
		var l := _labels[id] as Label
		var s: Skater = skaters[int(id)]
		if Mirrors.up(s):
			l.visible = false     # #163: a Sorcerer among her mirrors has no tag (it would give her away)
			continue
		var p := s.pos + Vector3.UP * HEAD_UP
		var d := from.distance_to(p)
		if cam.is_position_behind(p) or d > GONE:
			l.visible = false
			continue
		var at := cam.unproject_position(p) / vp * size
		if at.x < -W or at.x > size.x + W or at.y < -40.0 or at.y > size.y + 40.0:
			l.visible = false
			continue
		var t := clampf(inverse_lerp(4.0, FAR, d), 0.0, 1.0)
		var fs := roundi(lerpf(SIZE_NEAR, SIZE_FAR, t) * k)
		if l.get_theme_font_size("font_size") != fs:
			l.add_theme_font_size_override("font_size", fs)
		l.size = Vector2(W * k, fs * 1.5)
		l.position = at - Vector2(l.size.x * 0.5, l.size.y)
		l.modulate.a = clampf(inverse_lerp(GONE, FAR, d), 0.0, 1.0)
		l.visible = true
