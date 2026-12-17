extends SceneTree
## The developer chat (#337, scripts/dev/dev_chat.gd) headless, as boot.gd starts it: F1 opens it, the game stands still and takes no input,
## Esc goes on from the same tick, a charging shot isn't fired, Enter writes the note, a second note gets its own name.
## Prints "dev_chat_check: N steps, M failed".  $GODOT --headless --path . --script res://tests/dev_chat_check.gd -- --check
## (Headless Godot draws nothing: the picture is a made-up one here.)

var fails := 0
var steps := 0


func _ok(what: String, good: bool, more := "") -> void:
	steps += 1
	fails += 0 if good else 1
	print(("ok    " if good else "FAIL  ") + what + ("   (%s)" % more if more != "" else ""))


func _key(k: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _frames(n: int) -> void:
	for k in n:
		await physics_frame
		await process_frame


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var out := "res://build/devnotes_check"
	var at := ProjectSettings.globalize_path(out)
	if DirAccess.dir_exists_absolute(at):
		for f in DirAccess.get_files_at(at):
			DirAccess.remove_absolute(at.path_join(f))
	var game: Node = load("res://scripts/game.gd").new()
	root.add_child(game)
	var chat: Node = load("res://scripts/dev/dev_chat.gd").new()
	chat.game = game
	chat.dir = out
	chat.fake_shot = Image.create(160, 90, false, Image.FORMAT_RGB8)
	root.add_child(chat)
	await _frames(2)
	_key(KEY_F1)
	_key(KEY_F1, false)
	_ok("F1 opens it on the front menu", chat.is_open() and paused)
	_key(KEY_F1)
	_key(KEY_F1, false)
	_ok("F1 again closes it", not chat.is_open() and not paused and not Controls.muted)
	game.start_practice("kb1", "ranger")
	await _frames(2)
	var m: Match = game.m
	while m.phase != Match.Phase.PLAY and m.phase_t < 10.0:
		await _frames(5)
	var me: Skater = m.skaters[int(game.humans.keys()[0])]
	m.give_puck(me)
	_key(KEY_Q)                          # the shot charging
	_key(KEY_W)
	await _frames(12)
	_ok("practice: the shot charges", me.charge_t > 0.0, "%.2f s" % me.charge_t)
	_key(KEY_F1)
	_key(KEY_F1, false)
	var pos := me.pos
	var t: float = game._run_t
	_key(KEY_Q, false)
	_key(KEY_W, false)
	for k in [KEY_D, KEY_E, KEY_SPACE, KEY_V]:
		_key(k)
	await _frames(20)
	_ok("open: the game stands still", chat.is_open() and paused and me.pos == pos and game._run_t == t)
	_ok("open: the game's controls read as let go", (game.controls["kb1"] as Controls).held().values().count(true) == 0
			and (game.controls["kb1"] as Controls).stick() == Vector2.ZERO)
	_key(KEY_ESCAPE)
	await _frames(2)
	_ok("Esc: closed, still in the match (not its pause menu), from where it was", not chat.is_open() and not paused
			and game.mode == game.Mode.MATCH and me.pos.distance_to(pos) < 0.5 and me.pos != pos, "%.2f m in 2 ticks" % me.pos.distance_to(pos))
	await _frames(20)
	_ok("nothing fired: the puck still on the stick, no shot, pass or check", me.has_puck and me.charge_t < 0.0 and m.stats["shots"][me.team] == 0)
	for k in [KEY_D, KEY_E, KEY_SPACE, KEY_V, KEY_ESCAPE]:
		_key(k, false)
	await _frames(2)
	_key(KEY_F1)
	_key(KEY_F1, false)
	_key(KEY_ENTER)
	_key(KEY_ENTER, false)
	_ok("Enter with nothing written sends nothing", chat.is_open() and chat.last == "")
	push_warning("a warning for the note")
	chat._text.text = "The puck is stuck\nin the net"
	_key(KEY_ENTER)
	await _frames(3)
	_key(KEY_ENTER, false)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(chat.last)) if chat.last != "" else {}
	_ok("Enter writes the note and goes on", not chat.is_open() and not paused and d.get("note") == "The puck is stuck\nin the net"
			and d.get("status") == "new" and game.mode == game.Mode.MATCH, chat.last.get_file())
	_ok("it says where everyone was", d.get("mode") == "match" and d.get("practice") == true and (d.get("players", []) as Array).size() == 1
			and (d["players"][0]["pos"] as Array).size() == 3 and d.has("puck") and d.has("arena"))
	_ok("the picture beside it", FileAccess.file_exists(at.path_join(str(d.get("screenshot", "none")))) and d.get("screenshot") == d.get("id", "") + ".png")
	var first: String = chat.last
	chat.open()
	chat._text.text = "Another"
	chat.send()
	var e: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(chat.last))
	_ok("a second note at once has its own file and the warning reported before it", chat.last != first and e["note"] == "Another"
			and str(e["errors"]).contains("a warning for the note"))
	_ok("nothing half written is left", Array(DirAccess.get_files_at(at)).all(func(f: String) -> bool: return not f.ends_with(".tmp")))
	print("dev_chat_check: %d steps, %d failed" % [steps, fails])
	quit(1 if fails > 0 else 0)
