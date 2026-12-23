class_name DevConsole
extends PanelContainer
## Settings' Developer overlays (#169): a small console in the bottom-left corner of one person's view (their
## split-screen cell, or the whole screen), LINES lines, the newest at the bottom, each fading out after a while. It
## shows the play-log-style lines (scripts/play_log.gd records the same events in full) about that person's own play,
## in plain short words: their releases (a shot or a pass, its speed, the meter, where it went), checks they gave and
## took and how hard (the tier), steals, their class ability, saves on their shots, goals. Game feeds it each tick's
## events (feed) and ages it every frame (tick). line_for() is the words; tools call it on its own. A view only.

const LINES := 8               # lines on show; an older one scrolls off the top
const HOLD := 6.0              # s a line stays fully bright ...
const FADE := 4.0              # ... then fades out over this long
const FONT := 15               # canvas px at a cell's scale 1
const WIDTH := 440.0
const BG := Color(0.02, 0.04, 0.08, 0.55)
const TITLE := "DEV LOG"
## A check's tier (Match.HIT_NAMES, and "pin" / "brace") in words.
const TIERS := {"nothing": "bounced off", "stumble": "stumbled", "back": "knocked back", "down": "knocked down",
		"explode": "exploded", "pin": "pinned to the boards", "brace": "braced (steadfast)",
		"holy": "shrugged off (holy light)"}
## What the crosshair was on as a shot left (Aim.resolve's kind).
const AIMS := {"net": "at the net", "skater": "at a skater", "ice": "along the ice", "wall": "at the boards",
		"air": "into open air"}

var skater_id := -1
var _title: Label
var _labels: Array[Label] = []
var _ages: Array[float] = []
var _k := 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "DevConsole"
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 1)
	add_child(v)
	_title = UiTheme.over(TITLE, FONT - 2, UiTheme.GOLD)
	v.add_child(_title)
	for i in LINES:
		var l := UiTheme.over("", FONT, UiTheme.TEXT)
		l.clip_text = true
		v.add_child(l)
		_labels.append(l)
		_ages.append(INF)


## Which skater it follows, and how big its cell is (the corner and the font follow the cell).
func setup(id: int) -> void:
	skater_id = id


## Placed in the bottom-left corner of a cell `size` big (canvas units), scaled like the crosshair's marks.
func place(cell: Vector2) -> void:
	_k = clampf(minf(cell.x / 1600.0, cell.y / 900.0) * 1.6, 0.7, 1.2)
	var font := int(maxf(FONT * _k, 12.0))
	_title.add_theme_font_size_override("font_size", font - 2)
	for l in _labels:
		l.add_theme_font_size_override("font_size", font)
		l.custom_minimum_size.x = WIDTH * _k
	var h := get_combined_minimum_size().y
	position = Vector2(16.0, cell.y - h - 16.0)
	size = Vector2(WIDTH * _k + 16.0, h)


## A new line at the bottom (the others move up; the oldest goes).
func add(text: String) -> void:
	if text == "":
		return
	for i in LINES - 1:
		_labels[i].text = _labels[i + 1].text
		_ages[i] = _ages[i + 1]
	_labels[LINES - 1].text = text
	_ages[LINES - 1] = 0.0
	_shade()


## Every frame: the lines age and fade.
func tick(dt: float) -> void:
	for i in LINES:
		_ages[i] += dt
	_shade()


func _shade() -> void:
	for i in LINES:
		var a := 1.0 - clampf((_ages[i] - HOLD) / FADE, 0.0, 1.0)
		_labels[i].modulate.a = a
		if a <= 0.0:
			_labels[i].text = ""


## The lines on show, oldest first (tools).
func texts() -> Array[String]:
	var out: Array[String] = []
	for l in _labels:
		if l.text != "":
			out.append(l.text)
	return out


## One tick's events: every line about this skater. ctx: what the events don't carry (line_for).
func feed(evs: Array, m: Match, names: Dictionary, ctx: Dictionary) -> void:
	for e in evs:
		add(line_for(e, m, skater_id, names, ctx))


## The words for event `e` as seen by skater `me`, "" when it isn't about them. names: skater id -> how they're called
## ("P2 RANGER", "ROGUE"; missing: the class's name). ctx (Game fills it from the person's last intent and the
## tick): meter (the shot's meter as let go, 0..1), aim (what the crosshair was on: Aim.resolve's kind), pass_meter
## (the pass's), part (a save's: the goalie's part that stopped it this tick).
static func line_for(e: Dictionary, m: Match, me: int, names: Dictionary, ctx: Dictionary = {}) -> String:
	var kind := String(e.get("kind", ""))
	var who := int(e.get("who", -1))
	var target := int(e.get("target", -1))
	var mine := who == me
	var my_team: int = m.skaters[me].team if me >= 0 and me < m.skaters.size() else -1
	match kind:
		"shot":
			if not mine:
				return ""
			var speed := float(e.get("speed", float(e.get("power", 0.0)) * 38.0))   # the real release speed (power stops at 38 m/s)
			var bits := ["%s %s" % [("Perfect %s" if String(e.get("type", "")) == Match.SLAP else "Great %s") % String(e.get("type", "shot")) if bool(e.get("perfect", false)) else "Shot", Units.mph(speed)]]
			if ctx.has("meter"):
				bits.append("meter %d%%" % roundi(float(ctx["meter"]) * 100.0))
			if ctx.has("aim"):
				bits.append(String(AIMS.get(String(ctx["aim"]), "")))
			if bool(e.get("one_timer", false)):
				bits.append("one-timer")
			if bool(e.get("lifted", false)):
				bits.append("lifted")
			bits.append("on target" if bool(e.get("on_target", false)) else "off target")
			return _join(bits)
		"draw":
			# #299: a faceoff won: where it was sent
			var sent := String(e.get("way", ""))
			var where := String({"keep": "kept it", "forward": "forward, past them"}.get(sent,
					"%s to %s" % [sent, _name(names, m, int(e.get("to", -1)))]))
			if mine:
				return "Won the draw %.2f s: %s" % [float(e.get("react", 0.0)), where]
			if int(e.get("to", -1)) == me:
				return "%s won the draw to you" % _name(names, m, who)
			if int(e.get("lost", -1)) == me:
				return "Lost the draw to %s" % _name(names, m, who)
		"pass":
			if not mine or bool(e.get("draw", false)):   # (a draw's is said above, #299)
				return ""
			var bits2 := []
			var pm := float(ctx.get("pass_meter", -1.0))
			if bool(e.get("drop", false)):   # #298
				var mate := int(e.get("to", -1))
				return _join(["Drop pass", ("for " + _name(names, m, mate)) if mate >= 0 else "nobody behind"])
			if pm >= 0.0:
				bits2.append("Pass " + Units.mph(lerpf(Match.PASS_MIN, Match.PASS_MAX, clampf(pm, Match.MIN_POWER, 1.0))))
				bits2.append("meter %d%%" % roundi(pm * 100.0))
			else:
				bits2.append("Pass")
			if e.has("stick"):
				bits2.append("stick's way" if bool(e["stick"]) else "straight ahead")
			var to := int(e.get("to", -1))
			var ez: Dictionary = e.get("easy", {})
			if not ez.is_empty():   # #212: easy passing, who it aimed at and why
				if int(ez.get("to", -1)) >= 0:
					bits2.append("easy: to %s (%s)" % [_name(names, m, to), String(ez.get("why", ""))])
				else:
					bits2.append("easy: " + String(ez.get("why", "")) + ", plain pass")
			else:
				bits2.append(("to " + _name(names, m, to)) if to >= 0 else "nobody in line")
			return _join(bits2)
		"receive":
			return "Got the puck" if mine else ""
		"shot_end":
			if not mine:
				return ""
			match String(e.get("result", "")):
				"save":
					var part := String(ctx.get("part", ""))
					return "Saved" + ((" (%s)" % part) if part != "" else "")
				"block":
					return "Blocked"
			return ""
		"goal":
			var team := int(e.get("team", -1))
			if mine:
				return "GOAL! You scored"
			if team == my_team:
				return "Goal for us" + ((" (%s)" % _name(names, m, who)) if who >= 0 else "")
			return "Goal against"
		"check":
			var tier := String(TIERS.get(String(e.get("tier", "")), String(e.get("tier", ""))))
			var force := " (force %.0f)" % float(e.get("force", 0.0))
			if mine:
				return "Hit %s: %s%s" % [_name(names, m, target), tier, force]
			if target == me:
				return "Hit by %s: %s%s" % [_name(names, m, who), tier, force]
		"steal":
			var by := String(e.get("by", ""))
			var how := (" (%s)" % by) if by != "" else ""
			if mine:
				return "Stole it from %s%s" % [_name(names, m, int(e.get("from", -1))), how]
			if int(e.get("from", -1)) == me:
				return "Lost it to %s%s" % [_name(names, m, who), how]
		"stick":
			return "Stick check" if mine else ""
		"swing":
			return "Ability: bat swing" if mine else ""
		"head_off":
			if mine:
				return "Head off: %s" % _name(names, m, target)
			if target == me:
				return "Head knocked off by %s" % _name(names, m, who)
		"bow":
			return "Ability: bow drawn" if mine else ""
		"arrow_hit":
			var t2 := String(TIERS.get(String(e.get("tier", "")), String(e.get("tier", ""))))
			if mine:
				return "Arrow hit %s: %s" % [_name(names, m, target), t2]
			if target == me:
				return "Arrow from %s: %s" % [_name(names, m, who), t2]
		"arrow_end":
			if mine and String(e.get("where", "")) in ["boards", "ice", "goalie"]:
				return "Arrow missed (%s)" % String(e.get("where", ""))
		"freeze":
			if mine:
				return "Ability: froze the puck"
			if int(e.get("from", -1)) == me:
				return "Puck frozen off your stick"
		"freeze_none":
			if mine:
				return "Freeze: %s" % {"frozen": "already frozen", "held": "not now"}.get(String(e.get("why", "")), "too far")
		"wrap":
			if mine:
				return "Ability: wrap-around"
		"wrap_none":
			if mine:
				return "Wrap-around: %s" % ("not skating across" if String(e.get("why", "")) == "moving" else "not behind their net")
		"wrap_lost":
			if mine:
				return "Wrap-around broken up (%s)" % String(e.get("why", ""))
		"smite_strike":
			if mine:
				return "Ability: smite, %d hit" % int(e.get("hits", 0))
		"smite_hit":
			if target == me:
				return "Smitten by %s: %s" % [_name(names, m, who), String(TIERS.get(String(e.get("tier", "")),
						String(e.get("tier", ""))))]
		"roots":
			# #156: a line of roots holds every opponent on it ("held": their ids)
			var held: Array = e.get("held", [])
			if mine:
				var hn: Array = held.map(func(h): return _name(names, m, int(h)))
				return "Ability: roots held %s" % (", ".join(hn) if not hn.is_empty() else "nobody")
			if held.any(func(h): return int(h) == me):
				return "Held by %s's roots" % _name(names, m, who)
		"thorns":
			if mine:
				return "Thorns tangled %s" % _name(names, m, target)
			if target == me:
				return "Tangled in %s's thorns" % _name(names, m, who)
		"conc_end":
			# #301: floored or killed, the caster's spell ended
			var what := String({"freeze": "the freeze", "roots": "the roots", "shield": "the shield", "mirrors": "the mirrors",
					"blast": "the charged shot", "rocket": "the rocket", "guided": "the guided shot",
					"storm": "the blizzard"}.get(String(e.get("what", "")), "the spell"))
			if mine:
				return "Concentration broken by %s: %s ended" % [_name(names, m, int(e.get("by", -1))), what]
			if int(e.get("by", -1)) == me:
				return "Broke %s's concentration: %s ended" % [_name(names, m, who), what]
		"holy_light":
			return "Ability: holy light" if mine else ""
		"holy_end":
			return "Holy light over" if mine else ""
		"holy_block":
			if mine:
				return "Holy light kept the puck from %s" % _name(names, m, int(e.get("by", -1)))
			if int(e.get("by", -1)) == me:
				return "%s's holy light kept the puck" % _name(names, m, who)
		"attract":
			return "Puck drawn to your stick" if mine else ""
		"fetch":
			return "Puck back" if mine else ""
		"whistle":
			var why := String(e.get("why", ""))
			if why in ["icing", "offside"]:
				return "%s (%s)" % [why.capitalize(), "us" if int(e.get("team", -1)) == my_team else "them"]
	return ""


static func _name(names: Dictionary, m: Match, id: int) -> String:
	if names.has(id):
		return String(names[id])
	if id < 0 or id >= m.skaters.size():
		return "nobody"
	var s := m.skaters[id]
	return "goalie" if s.is_goalie() else UiText.class_name_of(s.role)


static func _join(bits: Array) -> String:
	var out := []
	for b in bits:
		if String(b) != "":
			out.append(String(b))
	return ", ".join(PackedStringArray(out))
