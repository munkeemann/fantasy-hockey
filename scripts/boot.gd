extends Node
## The main scene: starts the game, and makes sure it can. Godot finds scripts by their class names through a list it
## keeps in .godot/ (the class cache); after an update that brings new scripts, a stale list means the game's scripts
## don't compile and the window would stay grey. play.bat refreshes the list before starting, but in case the game is
## started another way (or the refresh missed something), this checks the list against the scripts on disk first and,
## if it is out of date, refreshes it (Godot's own --import, headless, about 5 s) and restarts the game once (a
## headless run only refreshes and quits: it never starts another copy).
##
## Uses no class names itself, so it runs whatever state the list is in.

const GAME := "res://scripts/game.gd"
const UPDATER := "res://scripts/updater.gd"
const DEV_CHAT := "res://scripts/dev/dev_chat.gd"   # F1's note to Claude (#337): not in the builds
const PLAY_PAGE := "https://munkeemann.github.io/fantasy-hockey/play/"   # (Updater's, by value: no class names here)
const NIGHT := Color(0.04, 0.07, 0.12)
const RETRIED := "--frostbreak-refreshed"   # on the restarted game's command line: refresh at most once

var _label: Label


func _ready() -> void:
	RenderingServer.set_default_clear_color(NIGHT)
	var stale := _stale_classes()
	var script: Script = null
	if stale.is_empty():
		script = load(GAME) as Script
		if script == null or not script.can_instantiate():
			stale = ["game.gd does not compile"]
	if stale.is_empty():
		_start(script)
		return
	print("boot: the class list is out of date (%s)" % ", ".join(stale.slice(0, 4)))
	if RETRIED in OS.get_cmdline_args() or not OS.has_feature("editor"):
		_say("Frostbreak couldn't load its scripts.\nClose it and start it again with play.bat." if OS.has_feature("editor")
				else "Frostbreak couldn't start: some of its files are damaged.\nGet it again from\n%s" % PLAY_PAGE)
		push_error("boot: scripts still don't load after a refresh: %s" % ", ".join(stale))
		return
	_say("Updating Frostbreak after an update...")
	await get_tree().process_frame
	await get_tree().process_frame
	var out := []
	var code := OS.execute(OS.get_executable_path(),
			["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import", "--", "--refresh"], out, true)
	print("boot: refreshed (exit %d)" % code)
	if DisplayServer.get_name() == "headless":
		# Checks and tools: never start another copy (it would need every engine flag again, --headless first).
		print("boot: headless, not restarting")
		get_tree().quit(1)
		return
	# The same game again, on this project, windowed like this one, with the flags it was given. (Godot doesn't hand
	# back the engine flags it used itself, so the project path is given here; play.bat passes nothing else.)
	var again := PackedStringArray(["--path", ProjectSettings.globalize_path("res://")])
	again.append_array(OS.get_cmdline_args())
	again.append(RETRIED)
	var user := OS.get_cmdline_user_args()
	if not user.is_empty():
		again.append("--")
		again.append_array(user)
	OS.set_restart_on_exit(true, again)
	get_tree().quit()


## The game itself takes over as the main scene, with the in-game updater beside it.
func _start(script: Script) -> void:
	if _add_updater():
		queue_free()   # the updater's own test runs (--update-check, --update-now): no game
		return
	var game: Node = script.new()
	game.name = "Game"
	var tree := get_tree()
	tree.root.add_child.call_deferred(game)
	if OS.has_feature("editor") and ResourceLoader.exists(DEV_CHAT):
		var chat: Node = (load(DEV_CHAT) as Script).new()
		chat.name = "DevChat"
		chat.set("game", game)
		tree.root.add_child.call_deferred(chat)   # after the game: it sees every key first
	_take_over.call_deferred(game)


## The in-game updater (scripts/updater.gd) on the root, where it outlives the game's screens. It does nothing in a dev
## run; in a release build it checks GitHub for a newer build a moment after the start. Returns true when the command
## line asks for the updater alone (its tests: tools/update_check.py).
func _add_updater() -> bool:
	var s := load(UPDATER) as Script
	if s == null or not s.can_instantiate():
		return false
	var u: Node = s.new()
	u.name = "Updater"
	get_tree().root.add_child.call_deferred(u)
	return bool(u.call("runs_alone"))


func _take_over(game: Node) -> void:
	get_tree().current_scene = game
	queue_free()


## Classes declared in the project's scripts that the class list lacks or has at another path (editor builds only:
## an exported game carries its own list).
func _stale_classes() -> Array:
	if not OS.has_feature("editor"):
		return []
	var known := {}
	for c in ProjectSettings.get_global_class_list():
		known[String(c["class"])] = String(c["path"])
	var out := []
	for path in _scripts("res://scripts"):
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		for i in 12:
			if f.eof_reached():
				break
			var line := f.get_line()
			if line.begins_with("class_name "):
				var name := line.substr(11).strip_edges().split(" ")[0]
				if known.get(name, "") != path:
					out.append(name)
				break
	return out


func _scripts(dir: String) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_scripts(dir.path_join(sub)))
	return out


func _say(text: String) -> void:
	if _label == null:
		var layer := CanvasLayer.new()
		add_child(layer)
		var bg := ColorRect.new()
		bg.color = NIGHT
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(bg)
		_label = Label.new()
		_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.add_theme_font_size_override("font_size", 34)
		_label.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
		layer.add_child(_label)
	_label.text = text
