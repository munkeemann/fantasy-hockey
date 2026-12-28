class_name NameTags
extends Control
## Name tags over the skaters' heads, flat on one view (a person's cell or the broadcast camera's): "P1" for people,
## the class name for bots, in the team's colour. Each view gets its own (a Label3D would be one per skater for every
## camera at once), and a person's own skater has no tag on their own view (it would hang off their crosshair).
## Goalies have none.
## Where two would lie on each other only one stays (#464): people's (and a drill's marked target) before bots', then the
## nearer; the other fades out and comes back once it's well clear, so none flickers.

const HEAD_UP := 2.2           # m over the ice where the tag hangs
const FAR := 48.0              # m: tags fade out from here ...
const GONE := 60.0             # ... to nothing here
const SIZE_NEAR := 24.0        # font size (canvas px at full scale) up close ...
const SIZE_FAR := 15.0         # ... and far off
const W := 160.0
const FADE_OUT := 10.0         # a tag in the way of another fades this fast (of its whole, a second) ...
const FADE_IN := 4.0           # ... and comes back this fast
const NEAR := 6.0              # canvas px at scale 1: this close to another one starts to go (gone before they touch) ...
const CLEAR := 14.0            # ... and this far apart it's back
const KEEP := 2.0              # m: the one that stays keeps its place until the other is this much nearer

var cam: Camera3D
var own_id := -1               # the skater whose view this is (no tag)
var texts := {}                # skater id -> what its tag says
var _labels := {}              # skater id -> Label
var _teams := {}               # skater id -> team
var _marked := {}              # skater ids whose tag is gold (a drill's target)
var _shown := {}               # skater id -> 0..1: how much of its tag the others leave
var _far := {}                 # skater id -> its tag's alpha by its distance alone
var _gone := {}                # skater ids whose tag is giving way now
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
	_marked.clear()
	_shown.clear()
	_gone.clear()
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
	if gold:
		_marked[id] = true
	else:
		_marked.erase(id)
	var l := _labels.get(id) as Label
	if l == null:
		return
	l.text = text
	l.add_theme_color_override("font_color", UiTheme.GOLD if gold else UiTheme.team(int(_teams.get(id, 0))))


## Every rendered frame: skaters are the drawn ones (interpolated), indexed by id.
func update(skaters: Array, dt: float = 1.0 / 60.0) -> void:
	if cam == null or not cam.is_inside_tree():
		return
	var vp := cam.get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var from := cam.global_position
	var up := []                   # [rank, skater id, where its words are, its alpha before the others]
	for id in _labels:
		var l := _labels[id] as Label
		var s: Skater = skaters[int(id)]
		if s.sitting:
			l.visible = false     # #563: off the ice
			continue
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
		l.visible = true
		var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var words := Rect2(at.x - w * 0.5, l.position.y + fs * 0.2, w, fs * 1.2)
		up.append([_rank(int(id), d), int(id), words, clampf(inverse_lerp(GONE, FAR, d), 0.0, 1.0)])
	_give_way(up, dt)


## The order tags keep their place in: a marked one and people's first, then by how near (one giving way KEEP further).
func _rank(id: int, d: float) -> float:
	var t := String(texts.get(id, ""))
	var person := _marked.has(id) or (t.begins_with("P") and t.substr(1).is_valid_int())
	return (0.0 if person else 1000.0) + d + (KEEP if _gone.has(id) else 0.0)


## Fades the tags that would lie on one that comes before them (`up`: update's).
func _give_way(up: Array, dt: float) -> void:
	up.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var here := Rect2(Vector2.ZERO, size)
	var kept: Array[Rect2] = []
	var seen := {}
	for t in up:
		var id: int = t[1]
		var words: Rect2 = t[2]
		var gone := _gone.has(id)
		var need := words.grow((CLEAR if gone else NEAR) * k)
		gone = kept.any(func(r: Rect2) -> bool: return r.intersects(need))
		if gone:
			_gone[id] = true
		else:
			_gone.erase(id)
			if words.intersects(here) and float(t[3]) >= 0.5:   # (one too far off to read hides nobody)
				kept.append(words)
		# (one just come into view takes its place at once, without a fade)
		var a: float = _shown.get(id, 0.0 if gone else 1.0)
		_shown[id] = move_toward(a, 0.0 if gone else 1.0, dt * (FADE_OUT if gone else FADE_IN))
		seen[id] = true
		_far[id] = t[3]
		(_labels[id] as Label).modulate.a = float(t[3]) * _shown[id]
	for id in _shown.keys():
		if not seen.has(id):
			_shown.erase(id)
			_gone.erase(id)


## For tools: the tags in this picture, [skater id, where its words are, its alpha, its alpha with no others about].
func debug_tags() -> Array:
	var out := []
	for id in _labels:
		var l := _labels[id] as Label
		if not l.visible:
			continue
		var fs := l.get_theme_font_size("font_size")
		var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var r := Rect2(l.position.x + (l.size.x - w) * 0.5, l.position.y + fs * 0.2, w, fs * 1.2)
		if r.intersects(Rect2(Vector2.ZERO, size)):
			out.append([int(id), r, l.modulate.a, float(_far.get(id, 1.0))])
	return out
