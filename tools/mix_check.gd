extends SceneTree
## Records the whole mix while bots play, for when nobody can listen (#570). Silent: headless, on Godot's dummy sound driver.
##
##   godot --headless --path . --script res://tools/mix_check.gd -- --check --out=PATH [--secs=120]
##   python tools/mix_check.py PATH        (loudness, peaks, what the limiter does, speech against the rest)
##
## It takes secs of real time, with the game's own settings as they come (master 80 %, music 70 %, effects and voices 90 %), and
## writes PATH_<bus>.f32 (raw 32-bit stereo): Music, SFX, Voices, and the Master before (pre) and after (Master) its limiter,
## its own volume not in it.

const AUDIO := preload("res://scripts/audio.gd")
const GAME := preload("res://scripts/game.gd")


func _arg(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return other


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	seed(570)
	AUDIO.headless_play = true
	var out := _arg("out", "")
	if out == "":
		print("mix_check: --out=PATH says where the recording goes")
		quit(1)
		return
	await process_frame
	var game = GAME.new()
	root.add_child(game)
	await process_frame
	game.joined.clear()
	game._start_match()
	var caps := {}
	for b in ["Music", "SFX", "Voices", "pre", "Master"]:
		var c := AudioEffectCapture.new()
		c.buffer_length = 2.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Master" if b == "pre" else b), c, 0 if b == "pre" else -1)
		caps[b] = c
	var files := {}
	for b in caps:
		files[b] = FileAccess.open("%s_%s.f32" % [out, b], FileAccess.WRITE)
	var until := Time.get_ticks_msec() + int(float(_arg("secs", "120")) * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		for b in caps:
			var buf: PackedVector2Array = caps[b].get_buffer(caps[b].get_frames_available())
			if b in ["Music", "SFX", "Voices"]:      # (a bus's own volume comes after its effects, so after the recording)
				var g := db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b)))
				buf = Transform2D(Vector2(g, 0), Vector2(0, g), Vector2.ZERO) * buf
			files[b].store_buffer(buf.to_byte_array())
	var lost := 0
	for b in caps:
		lost += caps[b].get_discarded_frames()
		files[b].close()
	print("MIX RECORDED at %d Hz, %d frames lost, score %s; %s" % [int(AudioServer.get_mix_rate()), lost,
			str(game.m.score) if game.m != null else "-", str(game.audio.plays)])
	quit()
