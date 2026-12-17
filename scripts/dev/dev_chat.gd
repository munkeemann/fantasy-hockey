extends CanvasLayer
## The in-game developer chat (#337, the owner: "when I spot a problem while playing, I want to send you a note with a
## screenshot without leaving the game, and have you (the agent) pick up that note and make the needed fix in the code").
##
## F1 takes a picture of the frame on the screen, then opens a small window with its thumbnail and a box to type in. Send (or
## Enter; Shift+Enter is a new line) writes <project>/.devnotes/<date>_<time>.png and a .json of the same name; Esc (or F1)
## closes the window. `python tools/devnotes.py` and docs/DEVNOTES.md are the other end.
##
## Offline the whole tree is paused meanwhile, so the game goes on exactly where it was. Online the match can't stop for
## everybody: it runs on and this PC's controls read as let go (Controls.muted). Either way what is still held when the
## window closes counts for nothing until it's let go (Game.swallow), and a shot or pass that was charging is dropped offline.
##
## Development only: boot.gd adds it when the game runs from the project (the editor's Godot, play.bat), never in an
## exported game, and export_presets.cfg leaves scripts/dev/ out of the builds (tools/build_win.py stops a build that has
## it). No class_name, and nobody but boot.gd names this file, for that reason.

const KEY := KEY_F1
const DIR := "res://.devnotes"
const ERRORS := 20             # the last errors and warnings kept for a note
const THUMB := Vector2(400, 225)

var game: Node = null          # the Game
var dir := DIR                 # where notes go (tests: elsewhere)
var fake_shot: Image = null    # tests: headless Godot draws nothing to take a picture of
var last := ""                 # the last note's .json, for tests

var _log := Errors.new()
var _open := false
var _busy := false             # F1 pressed, the picture not there yet
var _paused_before := false
var _shot: Image = null
var _info := {}
var _panel: Control = null
var _text: TextEdit = null
var _thumb: TextureRect = null
var _say: Label = null
var _toast: Label = null
var _toast_t := 0.0


## Keeps the last errors and warnings Godot reports (any thread may).
class Errors extends Logger:
	var lines: Array[String] = []
	var lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int,
			_traces: Array[ScriptBacktrace]) -> void:
		var what: String = ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"][clampi(type, 0, 3)]
		lock.lock()
		lines.append("%s %s: %s (%s:%d, %s)" % [Time.get_time_string_from_system(), what,
				rationale if rationale != "" else code, file, line, function])
		if lines.size() > ERRORS:
			lines.pop_front()
		lock.unlock()

	func now() -> Array[String]:
		lock.lock()
		var out := lines.duplicate()
		lock.unlock()
		return out


func _init() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	OS.add_logger(_log)
	_build()


func _exit_tree() -> void:
	OS.remove_logger(_log)
	if _open:
		Controls.muted = false


func is_open() -> bool:
	return _open


func _build() -> void:
	_panel = Control.new()
	_panel.theme = UiTheme.make()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP       # clicks don't reach the menus behind
	_panel.visible = false
	add_child(_panel)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.OAK, 0.97), UiTheme.AMBER, 2, 8, 18))
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_right = -30
	card.offset_bottom = -30
	card.offset_left = -30
	card.offset_top = -30
	_panel.add_child(card)
	var col := UiTheme.vbox(10)
	card.add_child(col)
	col.add_child(UiTheme.over("NOTE TO CLAUDE", UiTheme.F_BODY, UiTheme.AMBER))
	_thumb = TextureRect.new()
	_thumb.custom_minimum_size = THUMB
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	col.add_child(_thumb)
	_text = TextEdit.new()
	_text.custom_minimum_size = Vector2(THUMB.x, 110)
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.placeholder_text = "What's wrong here?"
	_text.add_theme_font_size_override("font_size", UiTheme.F_BODY)
	_text.add_theme_color_override("font_color", UiTheme.TEXT)
	_text.add_theme_color_override("font_placeholder_color", Color(UiTheme.DIM, 0.6))
	_text.add_theme_color_override("caret_color", UiTheme.FROST)
	_text.add_theme_stylebox_override("normal", UiTheme.field(false))
	_text.add_theme_stylebox_override("focus", UiTheme.field(true))
	col.add_child(_text)
	_say = UiTheme.over("", UiTheme.F_SMALL, UiTheme.DIM)
	col.add_child(_say)
	var row := UiTheme.hbox(12)
	col.add_child(row)
	for b in [["SEND", send], ["CLOSE", close]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.focus_mode = Control.FOCUS_NONE               # the words keep the keyboard
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", UiTheme.F_BODY)
		btn.pressed.connect(b[1])
		row.add_child(btn)
	_toast = UiTheme.over("", UiTheme.F_BODY, UiTheme.AMBER)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.offset_right = -30
	_toast.offset_bottom = -30
	_toast.visible = false
	add_child(_toast)


func _process(dt: float) -> void:
	if _toast.visible:
		_toast_t -= dt
		_toast.visible = _toast_t > 0.0


## Last in the tree, so this sees every event first: F1 anywhere; while the window is open only typing and the mouse go on
## (to the window), never a gamepad's buttons or the keys that would walk the menus behind.
func _input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY:
		get_viewport().set_input_as_handled()
		if _open:
			close()
		else:
			open()
		return
	if not _open:
		return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
	elif k != null and k.pressed:
		if k.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close()
		elif k.keycode in [KEY_ENTER, KEY_KP_ENTER] and not k.shift_pressed:
			get_viewport().set_input_as_handled()
			if not k.echo:
				send()
		elif k.keycode == KEY_TAB:
			get_viewport().set_input_as_handled()


## The picture first (the game stopped on it, the window not there yet), then the window.
func open() -> void:
	if _open or _busy:
		return
	_busy = true
	_toast.visible = false
	_paused_before = get_tree().paused
	if not _online():
		get_tree().paused = true
	Controls.muted = true
	_info = _state()
	if fake_shot != null:
		_shot = fake_shot
	elif DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_shot = get_viewport().get_texture().get_image()
	_thumb.texture = ImageTexture.create_from_image(_shot) if _shot != null else null
	_text.text = ""
	_say.text = "Enter sends, Esc closes.  " + ("The match goes on." if _online() else "The game is paused.")
	_panel.visible = true
	_open = true
	_busy = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_text.grab_focus()


func close() -> void:
	if not _open:
		return
	_open = false
	_panel.visible = false
	_text.release_focus()
	_shot = null
	_thumb.texture = null
	Controls.muted = false
	if not _online():
		_drop_charges()
	get_tree().paused = _paused_before
	if game != null and is_instance_valid(game):
		game.swallow()             # Enter, Esc or the click that closed it, and anything still held, do nothing
		game._update_mouse()


func send() -> void:
	if not _open:
		return
	var words := _text.text.strip_edges()
	if words == "":
		_say.text = "Write a few words first."
		return
	var wrong := _write(words)
	if wrong != "":
		_say.text = wrong          # the words stay in the box
		return
	close()
	_toast.text = "Note saved"
	_toast.visible = true
	_toast_t = 2.5


## The picture, then the JSON under another name and renamed: whoever reads the folder never finds half a note.
func _write(words: String) -> String:
	var at := ProjectSettings.globalize_path(dir)
	if DirAccess.make_dir_recursive_absolute(at) != OK and not DirAccess.dir_exists_absolute(at):
		return "Couldn't make the .devnotes folder."
	var stem: String = _info["id"]
	var n := 2
	while FileAccess.file_exists(at.path_join(stem + ".json")):
		stem = "%s_%d" % [_info["id"], n]
		n += 1
	var d := _info.duplicate(true)
	d["id"] = stem
	d["note"] = words
	d["screenshot"] = ""
	if _shot != null:
		if _shot.save_png(at.path_join(stem + ".png")) != OK:
			return "Couldn't save the picture."
		d["screenshot"] = stem + ".png"
	var tmp := at.path_join(stem + ".tmp")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "Couldn't save the note."
	f.store_string(JSON.stringify(d, "  ", false) + "\n")
	f.close()
	last = at.path_join(stem + ".json")
	if DirAccess.rename_absolute(tmp, last) != OK:
		return "Couldn't save the note."
	return ""


func _online() -> bool:
	return game != null and is_instance_valid(game) and game.net != null and game.net.online()


## A shot or a pass that was charging as F1 was pressed isn't let go by the window.
func _drop_charges() -> void:
	if game == null or not is_instance_valid(game) or game.m == null:
		return
	for id in game.humans:
		var s: Skater = game.m.skaters[id] if int(id) < game.m.skaters.size() else null
		if s == null:
			continue
		if s.charge_t >= 0.0:
			s.charge_t = -1.0
			s.slap_t = -1.0
			s.charge = -1.0
		s.wind_t = -1.0          # (#348: nor a one-timer's swing)
		s.wind_off = true
		s.pass_t = -1.0


func _xyz(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


## What was going on as F1 was pressed.
func _state() -> Dictionary:
	var now := Time.get_datetime_dict_from_system()
	var d := {"id": "%04d-%02d-%02d_%02d-%02d-%02d" % [now.year, now.month, now.day, now.hour, now.minute, now.second],
			"status": "new", "note": "", "screenshot": "", "game": PlayLog.git_head(), "errors": _log.now()}
	if game == null or not is_instance_valid(game):
		return d
	d["mode"] = String(game.Mode.find_key(game.mode)).to_lower()
	d["screen"] = game.menus.screen
	d["arena"] = Settings.text_of("arena")
	d["online"] = game.net.online()
	var m: Match = game.m
	if m == null:
		return d
	d["practice"] = game.practice
	if game.practice:
		d["drill"] = Settings.text_of("drill")
	d["phase"] = String(Match.Phase.find_key(m.phase)).to_lower()
	d["clock"] = snappedf(m.clock, 0.1)
	d["score"] = m.score.duplicate()
	var people := []
	var all := []
	for s in m.skaters:
		var one := {"id": s.id, "team": s.team, "class": s.role, "pos": _xyz(s.pos), "vel": _xyz(s.vel),
				"facing": roundi(rad_to_deg(s.facing)), "state": String(Skater.State.find_key(s.state)).to_lower(), "has_puck": s.has_puck}
		if game.humans.has(s.id):
			one["device"] = str(game.humans[s.id])
			people.append(one)
		all.append(one)
	d["players"] = people
	d["skaters"] = all
	d["puck"] = {"pos": _xyz(m.puck.pos), "vel": _xyz(m.puck.vel), "holder": m.puck.holder}
	d["play_log"] = PlayLog._dir.get_file()
	return d
