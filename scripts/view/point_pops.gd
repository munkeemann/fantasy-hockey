class_name PointPops
extends Control
## The small "+100 GOAL" notes beside one person's crosshair as they earn points (#295): a child of their CrossHair,
## fed by Game with what their line of the box score gained (a client's from the host's counts). They stand above the
## cooldown icons (the side away from the skater), off the crosshair and its meters: the newest lowest, the older ones
## pushed up, each gone after LIFE s. At most MOST at once.

const LIFE := 2.2
const FADE := 0.6              # s: the last of LIFE
const MOST := 4
const X := 130.0               # canvas px at scale 1 from the crosshair to the words' near edge ...
const Y := -6.0                # ... and down to the lowest line's bottom
const WORDS := {"goals": "GOAL", "assists": "ASSIST", "shots": "SHOT", "on_goal": "SHOT ON GOAL", "kills": "KILL",
		"blocks": "BLOCK", "steals": "STEAL", "saves": "SAVE"}
const ORDER := [BoxScore.SHOTS, BoxScore.ON_GOAL, BoxScore.STEALS, BoxScore.BLOCKS, BoxScore.SAVES, BoxScore.KILLS,
		BoxScore.ASSISTS, BoxScore.GOALS]      # the biggest last, lowest: nearest the eye

var k := 1.0
var side := 1.0                # +1: right of the crosshair, -1: left
var _pops: Array = []          # {label, t}, oldest first


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## What the person's counts gained since last tick (`was`, `now`: rows of BoxScore).
func gained(was: PackedInt32Array, now: PackedInt32Array) -> void:
	for i in ORDER:
		var n := now[i] - was[i]
		if n > 0:
			var what: String = BoxScore.STATS[i]
			_add("+%d %s" % [n * int(BoxScore.POINTS[what]), WORDS[what]], what == "goals")


func _add(text: String, big: bool) -> void:
	var l := UiTheme.over(text, 20, UiTheme.GOLD if big else UiTheme.WOOD_TEXT, true)
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	_pops.append({"label": l, "t": 0.0, "big": big})
	while _pops.size() > MOST:
		(_pops.pop_front().label as Node).queue_free()
	_layout()


## Every rendered frame; `p_side`: the side of the cooldown icons.
func tick(dt: float, p_side: float, p_k: float) -> void:
	side = p_side
	k = p_k
	var left := []
	for p in _pops:
		p.t += dt
		if p.t >= LIFE:
			(p.label as Node).queue_free()
		else:
			(p.label as Label).modulate.a = clampf((LIFE - p.t) / FADE, 0.0, 1.0)
			left.append(p)
	_pops = left
	_layout()


func clear() -> void:
	for p in _pops:
		(p.label as Node).queue_free()
	_pops.clear()


func _layout() -> void:
	var c := size * 0.5
	var y := c.y + Y * k
	for i in range(_pops.size() - 1, -1, -1):
		var l: Label = _pops[i].label
		var px := int(maxf((24.0 if _pops[i].big else 19.0) * k, 14.0))
		if l.get_theme_font_size("font_size") != px:
			l.add_theme_font_size_override("font_size", px)
		var sz := l.get_minimum_size()
		l.size = sz
		y -= sz.y * 0.92
		l.position = Vector2(c.x + X * k if side > 0.0 else c.x - X * k - sz.x, y)


## For tools: the words up now, oldest first, and where.
func state() -> Array:
	var out := []
	for p in _pops:
		out.append([(p.label as Label).text, Rect2((p.label as Label).global_position, (p.label as Label).size)])
	return out
