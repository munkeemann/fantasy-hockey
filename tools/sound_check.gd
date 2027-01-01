extends SceneTree
## Headless check of the sound (scripts/audio.gd). Under --headless the audio driver is the dummy one: everything
## runs, nothing is heard. Adapted from Slampipe's tools/sound_check.gd.
##   - every sound in Audio.SOUNDS has its four set files (assets/audio/sfx/<name>_<set>.wav) and they load, 0.06 to
##     16 s long; every .wav there is one of them; every hook (Audio.HOOKS) names sounds that exist, every sound is on
##     some hook, and every event a hook listens for is one the sim sends;
##   - the five music options load and loop, 60 to 120 s long (the theme whole, up to 200 s, looping back past its opening);
##   - the buses: a limiter on Master, a small reverb on SFX, World sending into SFX;
##   - each of the four sound sets resolves: with Settings "sound_set" N every sound plays its set-N file (and the
##     crowd loop swaps to set N's); a missing set's file falls back to another set's;
##   - the owner's picks from the design page (SoundPicks, #247): a picked sound plays its pick whatever the set, the
##     rest the set; a picked soundtrack goes into Settings once; picks read from a file, changed and gone; a broken
##     file is no picks;
##   - each of the five music options resolves: Settings "music" N loops track N on the Music bus;
##   - the settings screen shows Music, Sound set and the two volumes; stepping them switches the track, the set and
##     the buses (0 mutes), wraps 4 -> 1; Defaults puts them back; nothing is ever saved headless;
##   - the menus click (move, select, back);
##   - #394: the rumble (scripts/view/rumble.gd) and the personal cues (Audio.CUES): every event it listens for is one the
##     sim sends, every pattern is on one, short and subtle; each moment fed in by hand starts its pattern on the person's
##     own pad only (never a bot's skater, a keyboard person or another PC's person); Light halves it, Off sends nothing;
##     the Settings row; each cue starts its layers for a person's skater, none for a bot's;
##   - the moments, each event fed in by hand: a shot, a pass, the boards and the glass, a post (and the crowd's gasp
##     after it), the net, a save (a hard one gasps), a block, a check and a knockdown, a steal, a stop, the faceoff (the dropped puck landing, #167), the whistle (#107);
##     a goal (the horn, the cheer, the skaters ducked, the crowd swelled) and the end (the horn, then the cheer);
##   - the distance rule: full volume near the listener, FAR_DB down far away; strides from far away unheard;
##   - a whole bot match through Game's own tick: how often each sound started (printed), that every sound a bot
##     match must make did, one horn per goal and one net per goal line, strides thinned, the crowd on throughout;
##   - the voices (#246, scripts/voices.gd): every class body has one, every take in voices.json is there and loads, the
##     events they listen for are ones the sim sends; the Voices volume; who speaks at a goal, a goal cutting a grunt
##     off, quiet in a replay, far away and right after somebody spoke; no take twice running; and two bot matches of
##     voiced classes: how often they spoke, by moment (printed), never two at once, every goal answered;
##   - the announcer (#428, scripts/announcer.gd): tools/announcer_lines.json has every pack and, in each, exactly the
##     pieces the game calls (every class and body named, the Elvish with its meanings); the events it listens for are
##     ones the sim sends; the pack's files, or EXPECTED-MISSING while nothing has been generated (then the game runs
##     silent: no call heard, nobody held up); the Announcer settings row; the pack picked per match (Random both ways,
##     practice none); the calls by hand (shoots then scores, a goal unseen, an own goal, the end); and, with every piece
##     counted as if it were there, two bot matches: how often it calls (printed), never over itself or a skater, every
##     goal called, and Off silent.
##
##   Godot_console --headless --path . --script res://tools/sound_check.gd -- --check

const GAME := preload("res://scripts/game.gd")
const AUDIO := preload("res://scripts/audio.gd")
const DT := 1.0 / 60.0
## A bot match must make these (every one has a sim event or a state bots reach in a whole match).
const BOT_MATCH := ["faceoff", "stride", "stop", "shot", "pass", "receive", "boards", "save", "check", "steal", "net",
		"goal_horn", "cheer", "end_horn", "crowd", "deke", "ui_move"]
## Events made by name at run time (the puck's posts: Puck._bounce(..., "post")).
const DYNAMIC_EVENTS := ["post"]


class ErrorLog extends Logger:
	var count := 0
	var warnings := 0
	var first := ""

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			warnings += 1
			return
		count += 1
		if first == "":
			first = "%s:%d %s: %s %s" % [file, line, function, code, rationale]

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _log := ErrorLog.new()
var _fails := 0
var _sent := {}   # every event kind the sim sends


func _initialize() -> void:
	OS.add_logger(_log)
	_main.call_deferred()


func _report(what: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS  ", what)
	else:
		_fails += 1
		print("FAIL  ", what, "  --  ", detail)


func _main() -> void:
	AUDIO.headless_play = true   # start the players for real (dummy driver): everything else stays silent headless
	_check_files()
	await _check_game()
	await _check_voices()
	await _check_announcer()
	_report("no engine or script errors (%d warnings)" % _log.warnings, _log.count == 0,
			"%d errors, first: %s" % [_log.count, _log.first])
	print("ALL PASS" if _fails == 0 else "FAILED: %d check(s)" % _fails)
	await create_timer(0.3).timeout   # the audio thread lets go of the stopped sounds
	quit(1 if _fails > 0 else 0)


func _check_files() -> void:
	var dir := AUDIO.SFX_DIR
	var missing := []
	for n in AUDIO.SOUNDS:
		for i in AUDIO.SETS:
			if not FileAccess.file_exists(dir + "%s_%d.wav" % [n, i + 1]):
				missing.append("%s_%d" % [n, i + 1])
	_report("every sound has its %d set files (%d sounds)" % [AUDIO.SETS, AUDIO.SOUNDS.size()], missing.is_empty(),
			"missing: %s" % str(missing))
	var more := {}
	for n in AUDIO.MORE:
		for i in AUDIO.SETS:
			for w in AUDIO.MORE_WAYS:
				more["%s_%d%s.wav" % [n, i + 1, w]] = true
	var there := {}
	for f in DirAccess.get_files_at(AUDIO.MORE_DIR):
		if f.ends_with(".wav"):
			there[f] = true
	_report("%d of them have %d more takes in every set, and no other file is there (%d files) (#484)" % [AUDIO.MORE.size(),
			AUDIO.MORE_WAYS.size(), there.size()], there.size() == more.size() and there.has_all(more.keys()), str(there.keys()))
	var extra := []
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".wav"):
			continue
		var base := f.get_basename()
		var cut := base.rfind("_")
		var n := base.substr(0, cut)
		var k := int(base.substr(cut + 1))
		if cut < 0 or not AUDIO.SOUNDS.has(n) or k < 1 or k > AUDIO.SETS:
			extra.append(f)
	_report("every file in %s is a set of a sound the game plays" % dir, extra.is_empty(), "unknown: %s" % str(extra))
	var used := {}
	var unknown := []
	for h in AUDIO.HOOKS:
		for n in AUDIO.HOOKS[h]:
			used[n] = true
			if not AUDIO.SOUNDS.has(n):
				unknown.append("%s -> %s" % [h, n])
	_report("every hook names a sound that exists (%d hooks)" % AUDIO.HOOKS.size(), unknown.is_empty(), str(unknown))
	var idle := []
	for n in AUDIO.SOUNDS:
		if not used.has(n):
			idle.append(n)
	_report("every sound is on a hook", idle.is_empty(), "never played: %s" % str(idle))
	# the events a hook listens for are ones the sim sends
	var re := RegEx.create_from_string("\"kind\": \"(\\w+)\"")
	var sent := {}
	for f in DirAccess.get_files_at("res://scripts/sim/"):
		if f.ends_with(".gd"):
			for r in re.search_all(FileAccess.get_file_as_string("res://scripts/sim/" + f)):
				sent[r.get_string(1)] = true
	for n in DYNAMIC_EVENTS:
		sent[n] = true
	_sent = sent
	var deaf := []
	for h in AUDIO.HOOKS:
		if not String(h).begins_with("@") and not sent.has(h):
			deaf.append(h)
	_report("every hooked event is one the sim sends (%d event kinds found)" % sent.size(), deaf.is_empty(),
			"no such event: %s" % str(deaf))
	var unheard := []
	for k in sent:
		if not AUDIO.HOOKS.has(k) and not k in ["air", "net", "skater", "ice", "wall"]:   # aim.gd's kinds aren't events
			unheard.append(k)
	print("      sim events with no sound of their own: %s" % (", ".join(unheard) if not unheard.is_empty() else "none"))


func _check_game() -> void:
	root.size = Vector2i(1600, 900)
	await process_frame
	var game = GAME.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	var au = game.audio
	# --- the files load
	var bad := []
	var how := {}
	var nv := 0
	for n in AUDIO.SOUNDS:
		for i in AUDIO.SETS:
			var s: AudioStream = au._streams[n][i]
			var key := "%s_%d" % [n, i + 1]
			how[au.loaded.get(key, "?")] = int(how.get(au.loaded.get(key, "?"), 0)) + 1
			if s == null:
				bad.append(key + " missing")
				continue
			nv += 1
			if s.get_length() < 0.06 or s.get_length() > 16.0:
				bad.append("%s %.2f s" % [key, s.get_length()])
	_report("every sound file loads, 0.06 to 16 s long (%d files; loaded: %s)" % [nv, str(how)], bad.is_empty(), str(bad))
	var crowd_loops := true
	for i in AUDIO.SETS:
		var w := au._streams["crowd"][i] as AudioStreamWAV
		crowd_loops = crowd_loops and w != null and w.loop_mode == AudioStreamWAV.LOOP_FORWARD
	_report("the crowd's four takes loop", crowd_loops)
	var tracks := []
	var tr_ok := true
	for i in AUDIO.MUSIC.size():
		var t: AudioStream = au.track(i)
		var ln := t.get_length() if t != null else 0.0
		tracks.append("%s %.1f s" % [AUDIO.MUSIC[i], ln])
		tr_ok = tr_ok and t is AudioStreamOggVorbis and (t as AudioStreamOggVorbis).loop and ln >= 60.0 \
				and ln <= (200.0 if AUDIO.MUSIC_LOOP_AT.has(AUDIO.MUSIC[i]) else 120.0) \
				and is_equal_approx((t as AudioStreamOggVorbis).loop_offset, float(AUDIO.MUSIC_LOOP_AT.get(AUDIO.MUSIC[i], 0.0)))
	_report("the five music options load, loop, 60 to 120 s (the theme whole): %s" % ", ".join(tracks), tr_ok and AUDIO.MUSIC.size() == 5
			and Settings.MUSIC_NAMES.size() == 5)
	var moved_on: Array = [Settings._theme_first(1), Settings._theme_first(2), Settings._theme_first(4)]
	_report("a settings file from before the theme: the old default gets the theme, a picked track stays itself", moved_on == [1, 3, 5], str(moved_on))
	# --- the buses
	var wi := AudioServer.get_bus_index("World")
	var lim := AUDIO._effect(0, "AudioEffectHardLimiter") as AudioEffectHardLimiter
	var rv := AUDIO._effect(AudioServer.get_bus_index("SFX"), "AudioEffectReverb") as AudioEffectReverb
	_report("buses: Master limiter (ceiling %.1f dB), SFX reverb (wet %.2f), World -> %s" % [
			lim.ceiling_db if lim != null else 0.0, rv.wet if rv != null else -1.0,
			AudioServer.get_bus_send(wi) if wi >= 0 else &"none"],
			lim != null and lim.ceiling_db == AUDIO.CEILING_DB and rv != null and rv.wet > 0.0 and rv.wet <= 0.2
			and wi >= 0 and AudioServer.get_bus_send(wi) == &"SFX")
	# --- the defaults: music 1, set 1
	_report("defaults: music %s (%s, playing on the Music bus), %s" % [Settings.text_of("music"), au.music.stream.resource_path
			if au.music.stream != null else "none", Settings.text_of("sound_set")],
			int(Settings.val("music")) == 1 and int(Settings.val("sound_set")) == 1 and au.music_i == 0 and au.sound_set == 0
			and au.music.playing and au.music.bus == &"Music" and au.music.stream == au.track(0))
	# --- each sound set resolves
	var set_bad := []
	for k in range(1, AUDIO.SETS + 1):
		Settings.put("sound_set", k)
		game.apply_settings()
		for n in AUDIO.SOUNDS:
			au._clock += 1.0   # apart (a menu move right after a press is part of the press's click)
			au.play(n)
			var want: AudioStream = au._streams[n][k - 1]
			var got: AudioStream = au.last_stream.get(n)
			var others: Array = au._more[n][k - 1] if au._more.has(n) else []   # (#484: that set's other takes)
			if got == null or (got != want and not others.has(got)) or not _is_file(want, "%s%s_%d.wav" % [AUDIO.SFX_DIR, n, k]):
				set_bad.append("set %d %s" % [k, n])
	var twice := []
	var used := {}
	for n in AUDIO.MORE:   # #484: never the same take twice running, and every one gets its turn
		used[n] = {}
		for i in 40:
			var before: AudioStream = au.last_stream.get(n)
			au.play(n)
			used[n][au.last_stream[n]] = true
			if au.last_stream[n] == before:
				twice.append(n)
		if used[n].size() != 1 + AUDIO.MORE_WAYS.size():
			twice.append("%s %d takes" % [n, used[n].size()])
	_report("the %d sounds heard most: all three takes play, never one twice running (#484)" % AUDIO.MORE.size(), twice.is_empty(), str(twice))
	_report("each of the 4 sound sets resolves: every sound plays its set's own file (%d sounds x 4)" % AUDIO.SOUNDS.size(),
			set_bad.is_empty(), str(set_bad))
	# #570: a sound with one take a set never comes at nearly the same pitch twice running
	var alike := []
	for n in ["stride", "stop", "deke"]:
		var pv := float(AUDIO.SOUNDS[n].pv)
		var last := INF
		for i in 200:
			var v: float = au._vary(n, pv)
			if absf(v) > pv + 0.0001 or absf(v - last) < pv * 0.4999:
				alike.append("%s %.3f after %.3f" % [n, v, last])
			last = v
	_report("a stride, a stop and a deke never sound at the same pitch twice running (#570)", alike.is_empty(), str(alike.slice(0, 5)))
	# a missing set's file falls back to another set's
	var keep: AudioStream = au._streams["shot"][2]
	au._streams["shot"][2] = null
	Settings.put("sound_set", 3)
	game.apply_settings()
	au.play("shot")
	var fb: AudioStream = au.last_stream.get("shot")
	au._streams["shot"][2] = keep
	_report("a missing set's file falls back to another set's (shot set 3 -> %s)" % (fb.resource_path if fb != null else "nothing"),
			fb != null and fb != keep)
	Settings.put("sound_set", 1)
	game.apply_settings()
	_check_picks(game, au)
	# --- each music option resolves
	var mus_bad := []
	for k in range(1, AUDIO.MUSIC.size() + 1):
		Settings.put("music", k)
		game.apply_settings()
		if au.music_i != k - 1 or au.music.stream != au.track(k - 1) or not au.music.playing \
				or not _is_file(au.music.stream, "%s%s.ogg" % [AUDIO.MUSIC_DIR, AUDIO.MUSIC[k - 1]]):
			mus_bad.append(k)
	_report("each of the 5 music options resolves and loops on the Music bus", mus_bad.is_empty(), str(mus_bad))
	Settings.put("music", 1)
	game.apply_settings()
	# --- the settings screen
	var menus: Menus = game.menus
	menus.show_screen("settings")
	var rows: Dictionary = menus._setting_rows
	au._clock += 1.0   # well after the clicks above (a click right after a press is part of it)
	var shown := rows.has("music") and rows.has("sound_set") and rows.has("music_vol") and rows.has("sfx_vol") \
			and rows.has("voices_vol")
	var p0: int = int(au.plays.get("ui_move", 0))
	menus._setting_step(1, "music")
	var m2: bool = au.music_i == 1 and Settings.text_of("music") == "2  Folk rock"
	menus._setting_step(1, "sound_set")
	menus._setting_step(1, "sound_set")
	var s3: bool = au.sound_set == 2 and Settings.text_of("sound_set") == "Set 3"
	for i in 4:
		menus._setting_step(1, "music")
	var wrap: bool = int(Settings.val("music")) == 1 and au.music_i == 0
	var mi := AudioServer.get_bus_index("Music")
	var si := AudioServer.get_bus_index("SFX")
	menus._setting_step(-1, "music_vol")
	var m_db := AudioServer.get_bus_volume_db(mi)
	for i in 12:
		menus._setting_step(-1, "sfx_vol")
	var muted := AudioServer.is_bus_mute(si) and Settings.text_of("sfx_vol") == "Off"
	var moved: int = int(au.plays.get("ui_move", 0)) - p0
	_report("settings screen: Music, Sound set, Music volume, Effects volume, Voices volume rows; music 2 = %s, set 3 = %s, wraps %s; Music %s -> bus %.1f dB; Effects Off mutes SFX %s; not saved headless (%d writes)" % [
			m2, s3, wrap, Settings.text_of("music_vol"), m_db, muted, Settings.saves],
			shown and m2 and s3 and wrap and absf(m_db - linear_to_db(0.6)) < 0.05 and muted and Settings.saves == 0
			and not Settings.save() and moved >= 17)
	menus.press("settings_reset")
	_report("Defaults puts them back (music %s, %s, Music %s, Effects %s)" % [Settings.text_of("music"),
			Settings.text_of("sound_set"), Settings.text_of("music_vol"), Settings.text_of("sfx_vol")],
			au.music_i == 0 and au.sound_set == 0 and not AudioServer.is_bus_mute(si)
			and absf(AudioServer.get_bus_volume_db(si) - linear_to_db(0.9)) < 0.05
			and absf(AudioServer.get_bus_volume_db(mi) - linear_to_db(0.7)) < 0.05)
	# --- the menus click
	var a0: int = au.plays.get("ui_select", 0)
	var b0: int = au.plays.get("ui_back", 0)
	var f0: int = au.plays.get("ui_move", 0)
	await process_frame
	menus.press("settings_back")
	await process_frame
	menus.press("settings")
	await process_frame
	_report("the menus click: select %d, back %d, focus moves %d" % [int(au.plays.get("ui_select", 0)) - a0,
			int(au.plays.get("ui_back", 0)) - b0, int(au.plays.get("ui_move", 0)) - f0],
			int(au.plays.get("ui_back", 0)) > b0 and int(au.plays.get("ui_select", 0)) > a0)
	menus.back()
	# --- a bots-only match: the listener is the puck; the moments fed by hand
	game.joined.clear()
	game._start_match()
	var m: Match = game.m
	_report("bots only: the listener is the puck (%d listener)" % au.listeners().size(),
			au.listeners().size() == 1 and (au.listeners()[0] as Vector3) == m.puck.pos)
	_check_moments(game, au, m)
	_check_rumble_and_cues(game, au, m)
	# --- the crowd: on in a match, quieter paused, gone in the menus
	for i in 120:
		au._process(DT)
	var c_match: float = au.crowd_db()
	var c_on: bool = au.crowd.playing and au.crowd.stream == au._streams["crowd"][0]
	game.pause()
	for i in 120:
		au._process(DT)
	var c_pause: float = au.crowd_db()
	game.resume()
	Settings.put("sound_set", 2)
	game.apply_settings()
	for i in 10:
		au._process(DT)
	var c_set2: bool = au.crowd.stream == au._streams["crowd"][1] and au.crowd.playing
	Settings.put("sound_set", 1)
	game.apply_settings()
	game.enter_menu()
	au._process(DT)
	var c_menu: float = au.crowd_db()
	_report("the crowd: %.1f dB in a match (playing %s), %.1f dB paused, set 2's take on set 2 %s, off in the menus (%.0f)" % [
			c_match, c_on, c_pause, c_set2, c_menu], c_on and c_pause < c_match - 5.0 and c_set2 and c_menu <= -80.0
			and not au.crowd.playing)
	# --- a whole bot match
	game.joined.clear()
	game._start_match()
	m = game.m
	au.plays.clear()
	var ticks := 0
	var crowd_gap := 0
	while game.mode == game.Mode.MATCH and ticks < 60 * 400:
		game.step_tick(DT)
		au._process(DT)
		if ticks % 4 == 0:
			game.step_frame(DT * 4.0)
		if not au.crowd.playing:
			crowd_gap += 1
		ticks += 1
		if ticks % 900 == 0:
			await process_frame
	for i in 90:
		au._process(DT)   # the cheer after the end horn
	var over: bool = game.mode == game.Mode.OVER
	var counts: Dictionary = au.plays.duplicate()
	var lines := []
	for n in AUDIO.SOUNDS:
		lines.append("%s %d" % [n, int(counts.get(n, 0))])
	var ev: Dictionary = game.event_counts
	print("      plays in a %.0f s bot match (score %s): %s" % [ticks / 60.0, str(m.score), ", ".join(lines)])
	print("      its events: %s" % str(ev))
	var silent := []
	for n in BOT_MATCH:
		if int(counts.get(n, 0)) == 0:
			silent.append(n)
	_report("a bot match makes every sound it must (%s)" % ", ".join(BOT_MATCH), over and silent.is_empty(),
			"over %s, never played: %s" % [over, str(silent)])
	var goals: int = m.score[0] + m.score[1]
	_report("one horn per goal (%d horns, %d goals), one net per goal line (%d, %d), one end horn (%d)" % [
			int(counts.get("goal_horn", 0)), goals, int(counts.get("net", 0)), int(ev.get("goal_line", 0)),
			int(counts.get("end_horn", 0))], int(counts.get("goal_horn", 0)) == goals and goals > 0
			and int(counts.get("net", 0)) == int(ev.get("goal_line", 0)) and int(counts.get("end_horn", 0)) == 1)
	var hits := int(ev.get("check", 0)) + int(ev.get("head_off", 0))   # a head-off (#63) plays the check's crack too
	hits += int(ev.get("rebuff", 0)) + int(ev.get("blast_hit", 0))   # the barbarian's rebuff (#168) and blast (#160) too
	var passes := int(ev.get("pass", 0)) + int(ev.get("bomb", 0))   # the Rogue's bomb (#174) leaves his hand with the pass's sound (floored first, it never does)
	_report("every shot, pass, check and steal sounded (%d/%d shots, %d/%d passes, %d/%d checks and heads off, %d/%d steals)" % [
			int(counts.get("shot", 0)), int(ev.get("shot", 0)), int(counts.get("pass", 0)), passes,
			int(counts.get("check", 0)), hits, int(counts.get("steal", 0)), int(ev.get("steal", 0))],
			int(counts.get("shot", 0)) == int(ev.get("shot", 0)) and int(counts.get("pass", 0)) == passes
			and int(counts.get("check", 0)) == hits and int(counts.get("steal", 0)) >= int(ev.get("steal", 0))
			and int(counts.get("steal", 0)) <= int(ev.get("steal", 0)) + int(ev.get("stick_hit", 0)))   # (a stick check's blade on a loose puck clacks too)
	var strides: int = counts.get("stride", 0)
	var secs := ticks / 60.0
	_report("strides thinned: %d heard of %d strides in %.0f s (at most one every %.2f s)" % [strides,
			int(ev.get("stride", 0)), secs, AUDIO.STRIDE_GAP], strides > 0 and strides < int(ev.get("stride", 0))
			and strides <= secs / AUDIO.STRIDE_GAP + 1)
	_report("the crowd ran the whole match (%d ticks without it)" % crowd_gap, crowd_gap <= 2)
	game.queue_free()
	await process_frame
	await process_frame


## Whether stream s is the file at path (imported: its resource path; read straight from the file: its length).
func _is_file(s: AudioStream, path: String) -> bool:
	if s == null:
		return false
	if s.resource_path != "":
		return s.resource_path == path
	return FileAccess.file_exists(path)


## Plays one event through Audio and returns the sounds it started (name -> count).
func _feed(au, e: Dictionary) -> Dictionary:
	var before: Dictionary = au.plays.duplicate()
	au.event(e)
	var out := {}
	for n in au.plays:
		var d := int(au.plays[n]) - int(before.get(n, 0))
		if d > 0:
			out[n] = d
	return out


## The owner's favourites (#247), from a file of this check's own, as Audio's own look-every-second reads them.
func _check_picks(game, au) -> void:
	var f := "user://sound_picks_check.json"
	var write := func(text: String) -> void:
		var h := FileAccess.open(f, FileAccess.WRITE)
		h.store_string(text)
		h.close()
		SoundPicks._seen = -1   # (two writes within one second look the same age)
		SoundPicks.refresh(f)
		game.apply_settings()
	var heard := func(n: String) -> String:
		au.last_stream.erase(n)
		au.play(n)
		return String(au.last_stream[n].resource_path).get_file().replace("b.wav", ".wav").replace("c.wav", ".wav")   # (#484: any of that set's takes)
	Settings.put("sound_set", 2)
	write.call('{"sfx": {"shot": 3, "nonsense": 9}, "music": 2, "music_at": 100, "voices_off": ["a_1.ogg"]}')
	var got: Array = [heard.call("shot"), heard.call("pass"), au.music_i, SoundPicks.voice_off("a_1.ogg"), SoundPicks.voice_off("b_1.ogg")]
	_report("a pick plays whatever the sound set, the rest the set, the picked soundtrack is on", got == ["shot_3.wav", "pass_2.wav", 1, true, false], str(got))
	Settings.put("music", 4)
	game.apply_settings()
	_report("a soundtrack chosen in Settings after the pick stays", au.music_i == 3, "music %d" % (au.music_i + 1))
	write.call('{"sfx": {"shot": 1}, "music": 3, "music_at": 200}')
	got = [heard.call("shot"), au.music_i]
	_report("changed picks are followed", got == ["shot_1.wav", 2], str(got))
	write.call('{"sfx": [1], "music": "x"')
	DirAccess.remove_absolute(f)
	SoundPicks.refresh(f)
	_report("no picks file: the sound set again", heard.call("shot") == "shot_2.wav", "")
	for k in [["music", 1], ["music_pick", 0], ["sound_set", 1]]:
		Settings.put(k[0], k[1])
	game.apply_settings()


func _check_moments(game, au, m: Match) -> void:
	m.phase = Match.Phase.PLAY
	var a: Skater = m.skaters[0]
	var b: Skater = m.skaters[3]
	a.pos = m.puck.pos + Vector3(1, 0, 0)
	b.pos = m.puck.pos + Vector3(-1, 0, 0)
	var near := m.puck.pos + Vector3(2, 0, 1)
	var cases := [
		[{"kind": "draw_go", "pos": Vector3.ZERO}, ["faceoff"]],   # #167: the dropped puck lands (the draw's signal)
		[{"kind": "whistle", "who": -1, "why": "icing", "team": 0, "pos": near, "dot": Vector3.ZERO}, ["whistle"]],   # #107
		[{"kind": "whistle", "who": 7, "why": "cover", "pos": near, "dot": Vector3.ZERO}, ["whistle"]],
		[{"kind": "shot", "who": 0, "power": 1.0, "lifted": false, "one_timer": true}, ["shot", "boards"]],   # #484: a big one: wood under it
		[{"kind": "shot", "who": 0, "power": 0.5, "lifted": false, "one_timer": false}, ["shot"]],
		[{"kind": "whiff", "who": 0, "why": "early", "t": -0.2, "d": 4.0, "pos": near}, ["deke"]],   # #348: a swing at nothing
		[{"kind": "pass", "who": 0, "to": 1}, ["pass"]],
		[{"kind": "receive", "who": 0}, ["receive"]],
		[{"kind": "stop", "who": 0, "power": 0.8}, ["stop"]],
		[{"kind": "boards", "pos": near, "speed": 14.0, "glass": false}, ["boards"]],
		[{"kind": "boards", "pos": near, "speed": 14.0, "glass": true}, ["glass"]],
		[{"kind": "boards", "pos": near, "speed": 20.0, "glass": false}, ["boards", "glass"]],   # #484: the glass rattles
		[{"kind": "boards", "pos": near + Vector3(0.0, Rink.GLASS_H + 1.0, 0.0), "speed": 14.0, "glass": true}, ["ward_chime"]],   # #484
		[{"kind": "post", "pos": near, "speed": 15.0}, ["post"]],
		[{"kind": "goal_line", "team_net": 1, "pos": near, "speed": 20.0}, ["net"]],
		[{"kind": "save", "who": 7, "pos": near, "speed": 12.0}, ["save"]],
		[{"kind": "block", "who": 3, "pos": near}, ["save"]],
		[{"kind": "check", "who": 0, "target": 3, "force": 6.0, "down": false}, ["check"]],
		[{"kind": "check", "who": 0, "target": 3, "force": 14.0, "down": true}, ["check", "knockdown"]],
		[{"kind": "steal", "who": 3, "from": 0}, ["steal"]],
		[{"kind": "bow", "who": 0, "at": near}, ["receive"]],   # #115: the Ranger's arrow
		[{"kind": "arrow", "who": 0, "pos": near, "vel": Vector3(0, 0, 45)}, ["bowstring"]],
		[{"kind": "rocket", "who": 0, "pos": near, "vel": Vector3(0, 0, 54)}, ["bowstring"]],   # ticket 162: the rocket
		[{"kind": "arrow_hit", "who": 0, "target": 3, "tier": "explode", "pos": near, "dir": Vector3.BACK, "puck": false}, ["arrow_thunk", "knockdown"]],
		[{"kind": "arrow_hit", "who": 0, "target": 3, "tier": "stumble", "pos": near, "dir": Vector3.BACK, "puck": false}, ["arrow_thunk"]],
		[{"kind": "arrow_end", "who": 0, "pos": near, "where": "boards"}, ["arrow_thunk"]],
		[{"kind": "freeze", "who": 0, "pos": near, "from": -1}, ["stop", "ice_rise"]],   # #126, #159: the Sorcerer
		[{"kind": "thaw", "pos": near}, ["ice_shatter"]],
		[{"kind": "conc_end", "who": 0, "what": "freeze", "by": 3, "pos": near}, ["magic_pull"]],   # #301: a spell broken
		[{"kind": "conc_end", "who": 0, "what": "shield", "by": 3, "pos": near}, ["magic_pull", "ice_shatter"]],
		[{"kind": "attract", "who": 0, "pos": near}, ["magic_pull"]],
		[{"kind": "mirrors", "who": 0, "spot": 0, "pos": near}, ["magic_pull"]],   # #163: her mirrors
		[{"kind": "mirror_pop", "who": 0, "by": 3, "how": "body", "spot": 1, "pos": near}, ["ice_shatter"]],
		[{"kind": "mirrors_end", "who": 0, "why": "time", "pos": near}, ["ice_shatter"]],
		[{"kind": "smite", "who": 0, "puck": false}, ["stop"]],   # #123: the Paladin's smite
		[{"kind": "smite_strike", "who": 0, "pos": near, "centre": near, "r": 4.0, "hits": 2, "puck": false}, ["smite"]],
		[{"kind": "smite_hit", "who": 0, "target": 5, "tier": "down", "pos": near, "dir": Vector3.BACK, "speed": 6.0,
				"dist": 2.0, "puck": false, "loose": false}, ["knockdown"]],
		[{"kind": "holy_light", "who": 0, "pos": near}, ["smite"]],   # #161: the Paladin's holy light
		[{"kind": "holy_block", "who": 0, "by": 3, "how": "stick", "pos": near}, ["post"]],
		[{"kind": "holy_end", "who": 0}, []],
		[{"kind": "roots_cast", "who": 0, "target": 4, "dist": 12.0}, ["receive"]],   # #141: the Druid's roots
		[{"kind": "roots", "who": 0, "pos": near, "end": near + Vector3(0.0, 0.0, 6.0), "held": [4]}, ["roots"]],   # #156: a line, held on their feet
		[{"kind": "thorns", "who": 0, "target": 4, "pos": near}, ["arrow_thunk", "steal"]],
		[{"kind": "bomb", "who": 0, "pos": near, "at": near}, ["pass"]],   # #174: the Rogue
		[{"kind": "smoke", "who": 0, "pos": near, "r": 2.0, "puck": false}, ["ice_shatter", "stop"]],
		[{"kind": "wrap", "who": 0}, ["post"]],
		[{"kind": "shield", "who": 0, "target": 1, "pos": near, "dist": 6.0}, ["smite"]],   # #175: the Cleric
		[{"kind": "shield_none", "who": 0}, []],
		[{"kind": "poke_none", "who": 0, "why": "fooled"}, []],
		[{"kind": "guided", "who": 0, "corner": near, "pos": near}, ["magic_pull"]],
		[{"kind": "guide_end", "pos": near}, []],
		[{"kind": "silenced", "who": 3, "by": 0}, ["receive"]],
		[{"kind": "stride", "who": 0, "foot": 1.0, "power": 1.0}, ["stride"]],
		[{"kind": "swing", "who": 0}, ["stop"]],   # the barbarian's bat swing (#63); its whoosh comes off the state
		[{"kind": "head_off", "who": 0, "target": 3, "pos": near, "dir": Vector3(1, 0, 0), "puck": false},
				["check", "knockdown"]],
		[{"kind": "respawn", "who": 3, "pos": Vector3.ZERO}, ["ui_select"]],
		[{"kind": "burst", "who": 0, "target": 3, "pos": near, "dir": Vector3(1, 0, 0), "puck": false}, ["knockdown"]],
		# #445: thrown through the air: only the crack now (the thud is his landing, below)
		[{"kind": "check", "who": 0, "target": 3, "force": 15.0, "down": true, "throw": 0.5, "air": 0.45}, ["check"]],
		[{"kind": "pin", "who": 0, "target": 3, "pos": near, "normal": Vector3(-1, 0, 0), "time": 1.0, "puck": false},
				["boards"]],
		[{"kind": "stick", "who": 0, "dir": Vector3(1, 0, 0)}, []],   # the stick check (#77): its whoosh is the state's
		[{"kind": "stick_hit", "who": 0, "from": -1, "pos": near, "vel": Vector3(7, 0, 0)}, ["steal"]],   # a loose puck
		[{"kind": "stick_hit", "who": 0, "from": 3, "pos": near, "vel": Vector3(7, 0, 0)}, []],   # a carrier's: the steal
	]
	var wrong := []
	for c in cases:
		au._stride_t = -1.0
		var got := _feed(au, c[0])
		var want := {}
		for n in c[1]:
			want[n] = 1
		if got != want:
			wrong.append("%s -> %s (want %s)" % [c[0].kind, str(got.keys()), str(c[1])])
	_report("each event plays its own sound (%d moments)" % cases.size(), wrong.is_empty(), "; ".join(wrong))
	var drums0 := int(au.plays.get("war_drum", 0))      # #487: the castle's two drummers on one beat: one stroke is heard
	au.drums([[near, -7.0], [near + Vector3(0, 0, 40), -7.0]])
	au.drums([])
	_report("the castle's war drums: a stroke of the two is heard once", int(au.plays.get("war_drum", 0)) - drums0 == 1, "")
	# the crowd gasps a moment after a post, and after a hard save (not twice within OOH_GAP)
	au._later.clear()   # the post fed above queued its own gasp
	au._ooh_t = -99.0
	var o0 := int(au.plays.get("ooh", 0))
	au.event({"kind": "post", "pos": near, "speed": 15.0})
	var right_away := int(au.plays.get("ooh", 0)) - o0
	for i in 30:
		au._process(DT)
	var after := int(au.plays.get("ooh", 0)) - o0
	au.event({"kind": "save", "who": 7, "pos": near, "speed": 30.0})
	for i in 30:
		au._process(DT)
	var again := int(au.plays.get("ooh", 0)) - o0
	au._ooh_t = -99.0
	au.event({"kind": "save", "who": 7, "pos": near, "speed": 30.0})
	for i in 30:
		au._process(DT)
	var hard := int(au.plays.get("ooh", 0)) - o0
	_report("the crowd gasps after a post (%d at once, %d after 0.5 s), not again within %.0f s (%d), at a hard save (%d)" % [
			right_away, after, AUDIO.OOH_GAP, again, hard], right_away == 0 and after == 1 and again == 1 and hard == 2)
	# #484: a hard shot just past the net gets a groan; one that was saved on the way, or in practice, doesn't
	var groans := []
	for how in ["wide", "saved", "far", "practice"]:
		au._ooh_t = -99.0
		au._later.clear()
		game.practice = how == "practice"
		var end := Vector3(9.0 if how == "far" else 2.5, 0.5, Rink.HALF_L * Rink.attack_sign(a.team))
		au.event({"kind": "shot", "who": 0, "power": 0.9, "speed": 34.0})
		if how == "saved":
			au.event({"kind": "save", "who": 7, "pos": near, "speed": 20.0})
		au.event({"kind": "boards", "pos": end, "speed": 20.0, "glass": false})
		groans.append(au._later.size())
	game.practice = false
	au._later.clear()
	_report("a groan for a hard shot just past the net only (wide, saved, far wide, practice: %s) (#484)" % str(groans), groans == [1, 0, 0, 0])
	var was := [m.clock, m.score.duplicate(), m.puck.pos]
	var buzz := [AUDIO._buzz_wanted(m)]
	m.clock = 40.0
	buzz.append(AUDIO._buzz_wanted(m))
	m.puck.pos = Rink.own_goal(1) + Vector3(0.0, 0.0, -4.0)
	buzz.append(AUDIO._buzz_wanted(m))
	m.score[0] += 3
	buzz.append(AUDIO._buzz_wanted(m))
	m.clock = was[0]
	m.score = was[1]
	m.puck.pos = was[2]
	_report("the crowd rises in a close last minute and with the puck near a net (%s dB) (#484)" % str(buzz),
			buzz == [0.0, AUDIO.CROWD_LATE, AUDIO.CROWD_LATE + AUDIO.CROWD_CLOSE, AUDIO.CROWD_CLOSE])
	# a goal: the horn and the cheer, the skaters ducked, the crowd swelled
	for i in 120:
		au._process(DT)
	var c0: float = au.crowd_db()
	var g := _feed(au, {"kind": "goal", "team": 0, "who": 0})
	for i in 60:
		au._process(DT)
	var duck_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("World"))
	var c1: float = au.crowd_db()
	_report("a goal: %s, World ducked to %.1f dB, crowd %.1f -> %.1f dB" % [str(g.keys()), duck_db, c0, c1],
			g == {"goal_horn": 1, "cheer": 1} and au.ducking() and duck_db <= AUDIO.DUCK_DB + 1.0 and c1 > c0 + 3.0)
	for i in 60 * 5:
		au._process(DT)
	var back := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("World"))
	_report("the skaters come back up after the goal (%.1f dB)" % back, absf(back) < 0.01)
	# #570: while somebody speaks the crowd, a cheer and the music dip, and come back
	au.voices.hush()
	au.announcer.hush()
	for i in 120:
		au._process(DT)
	var loud := [au.crowd.volume_db, au.music.volume_db]
	au.announcer._until = au.announcer._clock + 0.5
	au.play("cheer")
	for i in 20:
		au._process(DT)
	var cheer_i: int = au._voice_name.find("cheer")
	var dip := [au.crowd.volume_db - loud[0], au.music.volume_db - loud[1], au._voices[cheer_i].volume_db - au._voice_db[cheer_i]]
	for i in 120:
		au._process(DT)
	var risen := [au.crowd.volume_db - loud[0], au.music.volume_db - loud[1]]
	_report("speech: the crowd, the music and a cheer dip %s dB under it and come back (%s) (#570)" % [str(dip), str(risen)],
			dip.all(func(v: float) -> bool: return v <= AUDIO.TALK_DB + 2.1) and risen.all(func(v: float) -> bool: return absf(v) < 2.1))
	var heard: float = Settings.val("voices_vol")
	au.announcer._until = au.announcer._clock + 0.5
	var loud_words: bool = au.speech()
	Settings.put("voices_vol", 0.0)
	_report("voices turned off: nothing dips for words nobody hears (#570)", loud_words and not au.speech())
	Settings.put("voices_vol", heard)
	au.announcer.hush()
	var no_line := AUDIO.VOICE_TRIM.keys().filter(func(f: String) -> bool: return not FileAccess.file_exists(Voices.DIR + f + ".ogg"))
	_report("the %d voice lines brought to the others' loudness are all there (#570)" % AUDIO.VOICE_TRIM.size(), no_line.is_empty(), str(no_line))
	var ch0 := int(au.plays.get("cheer", 0))
	var o := _feed(au, {"kind": "over", "winner": 0})
	for i in 60:
		au._process(DT)
	_report("the end: %s, then the cheer (%d)" % [str(o.keys()), int(au.plays.get("cheer", 0)) - ch0],
			o == {"end_horn": 1} and int(au.plays.get("cheer", 0)) - ch0 == 1)
	# the distance rule, and strides from far away unheard
	var lp: Vector3 = au.listeners()[0]
	var dn: float = au.distance_db(lp + Vector3(3, 0, 0))
	var dm: float = au.distance_db(lp + Vector3(0, 0, (AUDIO.NEAR + AUDIO.FAR) * 0.5))
	var df: float = au.distance_db(lp + Vector3(0, 0, 80))
	b.pos = lp + Vector3(0, 0, 40)
	au._stride_t = -1.0
	var far_stride := _feed(au, {"kind": "stride", "who": 3, "foot": 1.0, "power": 1.0})
	_report("distance: 3 m %.1f dB, half way %.1f dB, 80 m %.1f dB; a stride 40 m away unheard (%s)" % [dn, dm, df,
			str(far_stride.keys())], dn == 0.0 and absf(dm + AUDIO.FAR_DB * 0.5) < 0.01 and df == -AUDIO.FAR_DB
			and far_stride.is_empty())
	# the moves read off the skaters: a deke, a spin, a check lunge
	au.tick(DT)
	var d0 := int(au.plays.get("deke", 0))
	a.set_state(Skater.State.DEKE)
	au.tick(DT)
	a.set_state(Skater.State.SKATE)
	au.tick(DT)
	b.pos = lp
	b.set_state(Skater.State.CHECK)
	au.tick(DT)
	b.set_state(Skater.State.SKATE)
	au.tick(DT)
	b.set_state(Skater.State.STICK)
	au.tick(DT)
	b.set_state(Skater.State.SKATE)
	au.tick(DT)
	_report("moves without an event whoosh: a deke, a check lunge and a stick check (#77) (%d)" % (int(au.plays.get("deke",
			0)) - d0), int(au.plays.get("deke", 0)) - d0 == 3)
	# #445: a thrown skater thuds as he comes down, once; one dropped where he stands thuds with the check, not again
	var thuds := []
	for force in [1.0, 0.0]:
		b.set_state(Skater.State.DOWN)
		b.hold_t = 1.2
		b.hit_force = force
		var t0 := int(au.plays.get("knockdown", 0))
		var at := -1.0
		while b.state_t < b.hold_t:
			b.state_t += DT
			au.tick(DT)
			if at < 0.0 and int(au.plays.get("knockdown", 0)) > t0:
				at = b.state_t
		thuds.append([int(au.plays.get("knockdown", 0)) - t0, at, b.air_time()])
		b.set_state(Skater.State.SKATE)
		au.tick(DT)
	_report("a thrown skater thuds once as he lands (%.2f s; %.2f s in the air), a dropped one not again (%d) (#445)" % [
			thuds[0][1], thuds[0][2], thuds[1][0]], thuds[0][0] == 1 and absf(thuds[0][1] - thuds[0][2]) < 0.04 and thuds[1][0] == 0)


# --- the voices (#246) ---

## Line-ups of voiced classes for the voices' bot matches.
const VOICED := [[["heavy", "ranger", "rogue"], ["paladin", "druid", "cleric"]], [["paladin", "monk", "sorcerer"], ["heavy", "monk", "rogue"]]]


func _check_voices() -> void:
	var game = GAME.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	var au = game.audio
	var vo: Voices = au.voices
	# --- the files
	var bad := []
	var files := {}
	var longest := 0.0
	for look in vo.cast:
		for moment in vo.cast[look]:
			if not Voices.MOMENTS.has(moment):
				bad.append("%s: no such moment %s" % [look, moment])
			for f in vo.cast[look][moment]:
				files[f] = true
				var st: AudioStream = vo._stream(f)
				var secs := st.get_length() if st != null else 0.0
				longest = maxf(longest, secs)
				if secs < 0.15 or secs > 3.3:
					bad.append("%s %.2f s" % [f, secs])
	for f in DirAccess.get_files_at(Voices.DIR):
		if f.ends_with(".ogg") and not files.has(f):
			bad.append("not in voices.json: " + f)
	_report("every voice take in voices.json loads, 0.15 to 3.3 s (%d skaters, %d takes, the longest %.1f s), and no file is left over" % [
			vo.cast.size(), files.size(), longest], bad.is_empty() and files.size() > 0, str(bad))
	var mute := []
	for role in ["heavy", "paladin", "monk", "ranger", "druid", "sorcerer", "cleric", "rogue"]:
		for faction in ["realm", "greenskins"]:
			var look := "%s_%s" % [faction, role]
			for moment in ["goal", "mate", "conceded", "oof", "down", "hit", "steal", "block", "win", "lose"]:
				if (vo.cast.get(look, {}) as Dictionary).get(moment, []).is_empty():
					mute.append(look + " " + moment)
			if Skater.ABILITIES.has(look) != (vo.cast.get(look, {}) as Dictionary).has("ability"):
				mute.append(look + " ability")
			if Skater.PUCK_ABILITIES.has(look) != (vo.cast.get(look, {}) as Dictionary).has("puck"):
				mute.append(look + " puck")
	_report("all 16 class bodies have something to say at every moment of theirs", mute.is_empty(), str(mute))
	var deaf := []
	for k in Voices.HEARS + Voices.ABILITY + Voices.PUCK_ABILITY:
		if not _sent.has(k):
			deaf.append(k)
	_report("every event the voices listen for is one the sim sends", deaf.is_empty(), str(deaf))
	# --- the volume
	var bi := AudioServer.get_bus_index("Voices")
	Settings.put("voices_vol", 0.5)
	game.apply_settings()
	var half := AudioServer.get_bus_volume_db(bi)
	Settings.put("voices_vol", 0.0)
	game.apply_settings()
	var off := AudioServer.is_bus_mute(bi) and Settings.text_of("voices_vol") == "Off"
	Settings.put("voices_vol", 0.9)
	game.apply_settings()
	_report("Voices volume: 50%% is %.1f dB on the Voices bus, 0 mutes it (%s); the bus goes to Master, the others don't move" % [half, off],
			absf(half - linear_to_db(0.5)) < 0.05 and off and AudioServer.get_bus_send(bi) == &"Master" and vo.player.bus == &"Voices"
			and not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")))
	# --- the rules, by hand
	var said := []
	vo.spoke.connect(func(who: int, moment: String, file: String) -> void: said.append([vo._clock, who, moment, file, vo._until]))
	game.joined.clear()
	game.bot_picks = VOICED[0].duplicate(true)
	game._start_match()
	var m: Match = game.m
	m.phase = Match.Phase.PLAY
	vo.rng.seed = 7
	for s in m.skaters:
		s.pos = m.puck.pos + Vector3(2, 0, 0)
	vo.step(DT)
	var a: Skater = m.skaters[0]
	var b: Skater = m.skaters[3]
	# a grunt, then a goal while it's still going: the scorer (or a teammate) cuts it off
	while vo.speaking < 0:
		vo.step(20.0)
		vo.event({"kind": "check", "who": a.id, "target": b.id, "tier": "back", "force": 8.0})
	var grunt: Array = said[-1]
	vo._until += 5.0   # (a long one)
	var n0 := said.size()
	vo.event({"kind": "steal", "who": a.id, "from": b.id, "by": "stick"})
	var over_it := said.size() - n0
	vo.event({"kind": "goal", "team": 0, "who": a.id})
	for i in 60:
		vo.step(DT)
	var g: Array = said[-1]
	_report("a goal cuts a grunt off (%s by %d, then %s by %d after %.1f s), a steal doesn't (%d)" % [grunt[2], grunt[1], g[2], g[1],
			Voices.GOAL_AT, over_it], over_it == 0 and g[2] in ["goal", "mate"] and m.skaters[g[1]].team == 0 and said.size() == n0 + 1)
	# nobody starts in a replay; what waited comes after it
	vo.hush()
	vo._later.append([vo._clock + 1.0, b.id, "conceded"])
	au.replay_quiet = true
	n0 = said.size()
	for i in 60 * 5:
		vo.step(DT)
		vo.event({"kind": "burst", "who": a.id, "target": b.id})
	var in_replay := said.size() - n0
	au.replay_quiet = false
	for i in 60:
		vo.step(DT)
	_report("quiet in a replay (%d), and the side that let it in has its word after it (%s)" % [in_replay, said[-1][2]],
			in_replay == 0 and said.size() == n0 + 1 and said[-1][2] == "conceded" and said[-1][1] == b.id)
	# small things from far away, and right after somebody spoke
	vo.hush()
	b.pos = m.puck.pos + Vector3(0, 0, 40)
	n0 = said.size()
	for i in 200:
		vo.step(20.0)
		vo.event({"kind": "steal", "who": b.id, "from": a.id, "by": "stick"})
	var far := said.size() - n0
	b.pos = a.pos
	var rested := []
	for i in 4000:
		vo.step(0.1)
		n0 = said.size()
		vo.event({"kind": "steal", "who": b.id if i % 2 else a.id, "from": a.id, "by": "stick"})
		if said.size() > n0:
			rested.append(said[-1])
	var close := INF
	var twice := 0
	var last := {}
	for i in rested.size():
		if i > 0:
			close = minf(close, float(rested[i][0]) - float(rested[i - 1][4]))
		twice += int(last.get(rested[i][1], "") == rested[i][3])
		last[rested[i][1]] = rested[i][3]
	_report("small moments 40 m away say nothing (%d); near, %d steals spoke, at least %.1f s after the last voice, no take twice running (%d)" % [
			far, rested.size(), close, twice], far == 0 and rested.size() > 10 and close >= float(Voices.REST[2]) - 0.01 and twice == 0)
	# --- two bot matches
	var by := {}
	var talk := 0.0
	var play_s := 0.0
	var clash := 0
	var goals := 0
	var answered := 0
	for lu in VOICED:
		game.joined.clear()
		game.bot_picks = (lu as Array).duplicate(true)
		game._start_match()
		m = game.m
		said.clear()
		var ticks := 0
		while game.mode == game.Mode.MATCH and ticks < 60 * 500:
			game.step_tick(DT)
			au._process(DT)
			if ticks % 4 == 0:
				game.step_frame(DT * 4.0)
			ticks += 1
			if ticks % 900 == 0:
				await process_frame
		for i in 60 * 8:
			au._process(DT)
		play_s += ticks / 60.0
		goals += m.score[0] + m.score[1]
		for i in said.size():
			var it: Array = said[i]
			by[it[2]] = int(by.get(it[2], 0)) + 1
			talk += float(it[4]) - float(it[0])
			answered += int(it[2] in ["goal", "mate"])
			if i > 0 and float(it[0]) < float(said[i - 1][4]) - 0.001 and int(Voices.MOMENTS[it[2]].prio) <= int(Voices.MOMENTS[said[i - 1][2]].prio):
				clash += 1
	var total := 0
	for k in by:
		total += int(by[k])
	var rate := total / (play_s / 60.0)
	print("      voices in %.0f s of two bot matches (%d goals): %d lines, %.1f a minute, talking %.0f%% of the time: %s" % [play_s, goals,
			total, rate, 100.0 * talk / play_s, str(by)])
	_report("in bot matches a voice %.1f times a minute (3 to 14), never two at once (%d), %d of %d goals answered" % [rate, clash, answered, goals],
			rate >= 3.0 and rate <= 14.0 and clash == 0 and answered >= goals * 0.8 and answered <= goals)
	game.queue_free()
	await process_frame
	await process_frame


## #394: the rumble and the personal cues, with a person on pad0 playing skater 0 and one on pad1 in team 1's goal.
func _check_rumble_and_cues(game, au, m: Match) -> void:
	var rb: Rumble = game.rumble
	var players_was: Array = game.players
	var goalie := -1
	for s in m.skaters:
		if s.is_goalie() and s.team != m.skaters[0].team:
			goalie = s.id
	var mate := -1
	for s in m.skaters:
		if s.team == m.skaters[0].team and not s.is_goalie() and s.id != 0:
			mate = s.id
			break
	var foe := 3
	game.players = [{"id": 0, "tag": "P1", "device": "pad0"}, {"id": goalie, "tag": "P2", "device": "pad1"},
			{"id": mate, "tag": "P3", "device": "kb1"}]
	# the table: real events, every pattern on one, short and subtle
	var deaf := []
	var on := {}
	for k in Rumble.EVENTS:
		if not _sent.has(k):
			deaf.append(k)
		for n in Rumble.EVENTS[k]:
			on[n] = true
			if not Rumble.PATTERNS.has(n):
				deaf.append("%s -> %s" % [k, n])
	var loud := []
	for n in Rumble.PATTERNS:
		var p: Dictionary = Rumble.PATTERNS[n]
		if not on.has(n) or float(p.secs) > 0.5 or float(p.weak) > 1.0 or float(p.strong) > 1.0:
			loud.append(n)
	_report("rumble: %d patterns on %d sim events, each under 0.5 s" % [Rumble.PATTERNS.size(), Rumble.EVENTS.size()],
			deaf.is_empty() and loud.is_empty(), "no such event %s; unused or too long %s" % [str(deaf), str(loud)])
	var feel := func(e: Dictionary) -> Array:
		rb._clock += 1.0   # (apart: nothing still running)
		var n0: int = rb.sent.size()
		rb.event(e)
		var out := []
		for i in range(n0, rb.sent.size()):
			out.append("%s@%d" % [rb.sent[i][1], rb.sent[i][0]])
		return out
	var cases := [
		[{"kind": "check", "who": foe, "target": 0, "force": 6.0, "down": false}, ["hit_taken@0"]],
		[{"kind": "check", "who": foe, "target": 0, "force": 14.0, "down": true}, ["knocked_down@0"]],
		[{"kind": "check", "who": 0, "target": foe, "force": 6.0, "down": false}, ["hit_landed@0"]],
		[{"kind": "head_off", "who": foe, "target": 0, "pos": m.puck.pos}, ["killed@0"]],
		[{"kind": "burst", "who": 0, "target": foe, "pos": m.puck.pos}, ["kill_landed@0"]],
		[{"kind": "arrow_hit", "who": foe, "target": 0, "tier": "down", "pos": m.puck.pos}, ["knocked_down@0"]],
		[{"kind": "smite_hit", "who": foe, "target": 0, "tier": "stumble", "pos": m.puck.pos}, ["hit_taken@0"]],
		[{"kind": "blast_hit", "who": foe, "target": 0, "tier": "explode", "pos": m.puck.pos}, ["killed@0"]],
		[{"kind": "rebuff", "who": foe, "target": 0, "pos": m.puck.pos}, ["hit_taken@0"]],
		[{"kind": "shot", "who": 0, "power": 1.0}, ["shot@0"]],
		[{"kind": "shot", "who": 0, "power": 1.0, "one_timer": true}, ["one_timer@0"]],
		[{"kind": "shot", "who": 0, "power": 1.0, "perfect": true}, ["perfect@0"]],
		[{"kind": "tip", "who": 0, "from": mate}, ["one_timer@0"]],
		[{"kind": "receive", "who": 0}, ["receive@0"]],
		[{"kind": "goal", "team": m.skaters[0].team, "who": 0, "n": 1}, ["goal@0"]],
		[{"kind": "goal", "team": m.skaters[0].team, "who": mate, "n": 1}, ["goal_team@0"]],
		[{"kind": "save", "who": goalie, "pos": m.puck.pos, "speed": 20.0}, ["save_made@1", "saved@0"]],   # (after the shot above)
		[{"kind": "post", "pos": m.puck.pos, "speed": 20.0}, []],   # (#572: not his any more)
		[{"kind": "shot", "who": 0, "power": 1.0}, ["shot@0"]],
		[{"kind": "post", "pos": m.puck.pos, "speed": 20.0}, ["post@0"]],
		[{"kind": "block", "who": foe, "pos": m.puck.pos}, []],
		[{"kind": "post", "pos": m.puck.pos, "speed": 20.0}, []],
		[{"kind": "roots", "who": foe, "held": [0, mate]}, ["frozen@0"]],
		[{"kind": "freeze", "who": foe, "pos": m.puck.pos, "from": 0}, ["frozen@0"]],
		[{"kind": "steal", "who": foe, "from": 0, "by": "stick"}, ["puck_lost@0"]],
		[{"kind": "scorched", "who": 0, "by": foe, "pos": m.puck.pos}, ["scorched@0"]],
		[{"kind": "chilled", "who": 0, "by": foe, "pos": m.puck.pos}, ["chilled@0"]],
		# nobody else's pad: a bot's skater, the keyboard person (mate), the goalie's own goal against
		[{"kind": "check", "who": 0, "target": mate, "force": 14.0, "down": true}, ["hit_landed@0"]],
		[{"kind": "check", "who": foe, "target": 4, "force": 14.0, "down": true}, []],
		[{"kind": "shot", "who": foe, "power": 1.0}, []],
		[{"kind": "steal", "who": 0, "from": foe, "by": "stick"}, []],
		[{"kind": "goal", "team": 1 - m.skaters[0].team, "who": foe, "n": 1}, ["goal_team@1"]],   # (P2's side scored)
		[{"kind": "receive", "who": mate}, []],
	]
	var bad := []
	for c in cases:
		var got: Array = feel.call(c[0])
		if got != c[1]:
			bad.append("%s: %s (want %s)" % [c[0].kind, str(got), str(c[1])])
	var pads := {}
	for s0 in rb.sent:
		pads[int(s0[0])] = true
	_report("rumble: %d moments each start their pattern on the person's own pad, never a bot's, a keyboard's or "
			% cases.size() + "another skater's (pads used: %s)" % str(pads.keys()), bad.is_empty(), "; ".join(bad))
	# #445: a check by how hard it was, and a thrown skater's pad again as he lands
	rb._later.clear()
	var hits := []
	for e in [{"force": 3.0, "down": false}, {"force": 10.0, "down": false}, {"force": 18.0, "down": true, "throw": 0.9, "air": 0.6}]:
		rb._clock += 1.0
		var n4: int = rb.sent.size()
		rb.event({"kind": "check", "who": foe, "target": 0}.merged(e))
		hits.append(float(rb.sent[-1][3]))
		if e.has("air"):
			rb._process(0.55)
			hits.append(rb.sent.size() - n4)
			rb._process(0.1)
			hits.append(rb.sent.size() - n4)
	_report("rumble: a check taken scales with its force (%s), a thrown skater's pad buzzes again as he lands (%d, then %d) (#445)"
			% [str(hits.slice(0, 3)), hits[3], hits[4]], hits[0] < hits[1] and hits[1] < hits[2] and hits[3] == 1 and hits[4] == 2)
	# a PERFECT release ticks twice; the shot scales with power
	rb._clock += 1.0
	rb._later.clear()   # (the goal's second swell above)
	var n1: int = rb.sent.size()
	rb.event({"kind": "shot", "who": 0, "power": 1.0, "perfect": true})
	rb._process(0.12)
	var ticks: int = rb.sent.size() - n1
	rb._clock += 1.0
	rb.event({"kind": "shot", "who": 0, "power": 0.0})
	var soft: float = rb.sent[-1][2]
	rb._clock += 1.0
	rb.event({"kind": "shot", "who": 0, "power": 1.0})
	var hard: float = rb.sent[-1][2]
	_report("rumble: a PERFECT release is a double tick (%d), a shot scales with power (%.2f -> %.2f)" % [ticks, soft, hard],
			ticks == 2 and soft < hard)
	# the setting: Full by default, Light halves, Off sends nothing; the Settings row
	var lv := []
	for k in [3, 2, 1]:
		Settings.put("rumble", k)
		rb._clock += 1.0
		var n2: int = rb.sent.size()
		rb.event({"kind": "check", "who": foe, "target": 0, "force": 14.0, "down": true})
		lv.append(rb.sent[-1][3] if rb.sent.size() > n2 else 0.0)
	Settings.put("rumble", 3)
	var menus: Menus = game.menus
	var row_ok: bool = Settings.ORDER.any(func(r): return r[0] == "rumble") and int(Settings.SPEC.rumble.def) == 3
	_report("rumble setting: Full %.2f, Light %.2f, Off %.2f; a Settings row, Full by default (%s)" % [lv[0], lv[1], lv[2],
			Settings.text_of("rumble")], row_ok and lv[0] > 0.0 and absf(lv[1] - lv[0] * 0.5) < 0.001 and lv[2] == 0.0
			and Settings.text_of("rumble") == "Full")
	# the personal cues
	var heard := func(e: Dictionary) -> Dictionary:
		var c0: Dictionary = au.cues.duplicate()
		au._clock += 1.0
		au.event(e)
		var out := {}
		for k in au.cues:
			if int(au.cues[k]) > int(c0.get(k, 0)):
				out[k] = int(au.cues[k]) - int(c0.get(k, 0))
		return out
	var cue_cases := [
		[[{"kind": "steal", "who": foe, "from": 0, "by": "stick"}], {"puck_lost": 1}],
		[[{"kind": "freeze", "who": foe, "pos": m.puck.pos, "from": 0}], {"puck_lost": 1}],
		[[{"kind": "pass", "who": 0, "to": mate}, {"kind": "receive", "who": foe}], {"picked_off": 1}],
		[[{"kind": "pass", "who": 0, "to": mate}, {"kind": "receive", "who": 0}], {}],
		[[{"kind": "silenced", "who": 0, "by": foe}], {"denied": 1}],
		[[{"kind": "freeze_none", "who": 0, "why": "far"}], {"denied": 1}],
		[[{"kind": "charge_lost", "who": 0, "what": "rocket"}], {"fizzle": 1}],
		[[{"kind": "poke_none", "who": 0, "why": "fooled"}], {"denied": 1}],
		[[{"kind": "deke_beat", "who": foe, "beat": [0, 4]}], {"beaten": 1}],
		[[{"kind": "fake_bite", "who": foe, "bit": [0, 4]}], {"beaten": 1}],
		[[{"kind": "dodge", "who": foe, "by": 0, "dangle": "toe"}], {"beaten": 1}],
		[[{"kind": "steal", "who": 0, "from": foe, "by": "stick"}, {"kind": "silenced", "who": foe, "by": 0},
				{"kind": "fake_bite", "who": 0, "bit": [foe]}, {"kind": "charge_lost", "who": foe, "what": "rocket"}], {}],
	]
	var cbad := []
	for c in cue_cases:
		var got := {}
		for e in c[0]:
			var h: Dictionary = heard.call(e)
			for k in h:
				got[k] = int(got.get(k, 0)) + int(h[k])
		if got != c[1]:
			cbad.append("%s: %s (want %s)" % [c[0][-1].kind, str(got), str(c[1])])
	# a cue starts its layers
	var p0: Dictionary = au.plays.duplicate()
	au.cue("ready", 0)
	var layers := true
	for l in Audio.CUES["ready"]:
		layers = layers and int(au.plays.get(l[0], 0)) > int(p0.get(l[0], 0))
	# Y off its cooldown: the chime, once
	var me: Skater = m.skaters[0]
	var r0 := int(au.cues.get("ready", 0))
	me.ability_cd = 1.0
	au.tick(DT)
	me.ability_cd = 0.0
	au.tick(DT)
	au.tick(DT)
	var rings := int(au.cues.get("ready", 0)) - r0
	_report("cues: %d moments heard only for this PC's person (%s), each starts its layers, Y off its cooldown chimes once (%d)"
			% [cue_cases.size(), ", ".join(Audio.CUES.keys()), rings], cbad.is_empty() and layers and rings == 1, "; ".join(cbad))
	game.players = players_was



# --- the announcer (#428) ---

func _check_announcer() -> void:
	var game = GAME.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	var au = game.audio
	var an: Announcer = au.announcer
	var vo: Voices = au.voices
	# --- the lines file: every pack, exactly the pieces the game calls
	var src: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/announcer_lines.json"))
	var want := {}
	for d in [Announcer.CLASS_PIECE, Announcer.BODY_PIECE, Announcer.TEAM_PIECE]:
		for k in d:
			want[String(d[k])] = true
	for p in Announcer.PHRASES:
		want[p] = true
	var bad := []
	for k in want:
		if not (src.events as Dictionary).has(k):
			bad.append("events lacks " + k)
	for k in src.events:
		if not want.has(k):
			bad.append("never called: " + k)
	var ids := []
	for c in src.cast:
		ids.append(String(c.id))
		for k in want:
			if (c.lines as Dictionary).get(k, []).size() != 1:
				bad.append("%s %s: not one line" % [c.id, k])
			if String(c.id) == "elvish" and not (c.get("means", {}) as Dictionary).has(k):
				bad.append("elvish %s: no meaning" % k)
		for k in c.lines:
			if not want.has(k):
				bad.append("%s: never called %s" % [c.id, k])
	if ids != Announcer.PACKS:
		bad.append("packs %s" % str(ids))
	_report("announcer_lines.json: packs %s, each the %d pieces the game calls and no other, the Elvish with its meanings" % [
			str(ids), want.size()], bad.is_empty(), str(bad))
	var unnamed := []
	for role in Skater.ROLES:
		if Skater.ROLES[role].get("hidden", false):
			continue
		for f in UiText.faction_ids():
			for look in Skins.listed("%s_%s" % [f, role]):
				if not Announcer.CLASS_PIECE.has(role) and not Announcer.BODY_PIECE.has(look):
					unnamed.append(look)
	_report("every class's every body has a name to be called by", unnamed.is_empty(), str(unnamed))
	var deaf := []
	for k in Announcer.HEARS:
		if not _sent.has(k):
			deaf.append(k)
	_report("every event the announcer listens for is one the sim sends", deaf.is_empty(), str(deaf))
	# --- the files: the pack's takes, or none yet (expected: the audio costs money and waits for a yes)
	if an.packs.is_empty():
		var stray := []
		if DirAccess.dir_exists_absolute(Announcer.DIR):
			for f in DirAccess.get_files_at(Announcer.DIR):
				if f.ends_with(".ogg"):
					stray.append(f)
		print("      EXPECTED-MISSING  no announcer audio yet (%s announcer.json): the game calls the match in silence" % Announcer.DIR)
		_report("no announcer audio, and no stray files either", stray.is_empty(), str(stray))
	else:
		var gone := []
		var files := {}
		for p in Announcer.PACKS:
			for k in want:
				var f := String((an.packs.get(p, {}) as Dictionary).get(k, ""))
				var st: AudioStream = an._stream(f) if f != "" else null
				files[f] = true
				if st == null or st.get_length() < 0.15 or st.get_length() > 4.0:
					gone.append("%s %s" % [p, k])
		for f in DirAccess.get_files_at(Announcer.DIR):
			if f.ends_with(".ogg") and not files.has(f):
				gone.append("not in announcer.json: " + f)
		_report("every pack has every piece, loads, 0.15 to 4 s (%d files), and no file is left over" % files.size(),
				gone.is_empty(), str(gone))
	# --- the settings row
	var menus: Menus = game.menus
	menus.show_screen("settings")
	var row: UiOption = menus._setting_rows.get("announcer")
	var seen := []
	if row != null:
		seen.append(row.value_text())
		for i in 4:
			row.stepped.emit(1)
			seen.append(row.value_text())
	_report("settings: an Announcer row, Medieval English by default; it steps Elvish, Random each match, Off and round (%s)" % str(seen),
			seen == ["Medieval English", "Elvish", "Random each match", "Off", "Medieval English"] and Settings.saves == 0)
	menus.back()
	# --- the pack, once a match
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var randoms := {}
	for i in 40:
		randoms[Announcer.pick(3, r)] = true
	game.joined.clear()
	game.bot_picks = VOICED[0].duplicate(true)
	Settings.put("announcer", 2)
	game._start_match()
	var elvish: String = game.announcer_pack
	game._start_match(true)
	var practice: String = game.announcer_pack
	Settings.put("announcer", 4)
	game._start_match()
	var off_sent: String = game.announcer_pack
	game._start_match(false, {"lines": VOICED[0].duplicate(true), "announcer": "elvish"})
	var from_host: String = game.announcer_pack
	_report("the pack once a match: Elvish %s, Random picks both (%s), practice none (%s), Off still sends %s for guests, a guest plays the host's (%s)" % [
			elvish, str(randoms.keys()), practice, off_sent, from_host],
			elvish == "elvish" and randoms.size() == 2 and Announcer.pick(1, r) == "english" and practice == ""
			and off_sent == "english" and from_host == "elvish" and Announcer.clean("klingon") == "")
	# --- the calls by hand: with no files, every call is let go and nobody is held up
	Settings.put("announcer", 1)
	game._start_match()
	var m: Match = game.m
	m.phase = Match.Phase.PLAY
	for s in m.skaters:
		s.pos = m.puck.pos + Vector3(2, 0, 0)
	var calls := []
	an.called.connect(func(call: String, pieces: Array, heard: bool) -> void:
		calls.append([au._clock, call, pieces, heard, an._until - an._clock]))
	var said := []
	vo.spoke.connect(func(who: int, moment: String, _file: String) -> void:
		said.append([au._clock, moment, vo._until - vo._clock, who]))
	an.rng.seed = 3
	au._process(DT)
	var a: Skater = m.skaters[0]
	var b: Skater = m.skaters[3]
	if an.packs.is_empty():
		an.event({"kind": "goal", "team": 0, "who": a.id, "n": 1})
		for i in 30:
			au._process(DT)
		_report("with no files a call is let go whole (%s) and holds nobody up (talking %s)" % [str(calls.back() if not calls.is_empty() else []), an.talking()],
				not calls.is_empty() and not bool(calls.back()[3]) and not an.talking())
	an.fake_len = 0.6   # (from here every piece counts as there, 0.6 s long)
	var by_hand := []
	an.hush()
	for i in 400:
		an._clock += 10.0
		an.rng.seed = i
		calls.clear()
		an.event({"kind": "shot", "who": a.id, "power": 0.8, "speed": 30.0})
		if not calls.is_empty() or not an._queue.is_empty():
			break
	au._process(DT)
	an.event({"kind": "goal", "team": 0, "who": a.id, "n": 3})
	for i in 60 * 4:
		au._process(DT)
	by_hand.append(calls.map(func(c: Array) -> String: return "+".join(PackedStringArray(c[2]))))
	an.hush()
	an._clock += 10.0
	_shot_reset(an)
	calls.clear()
	an.event({"kind": "goal", "team": 0, "who": a.id, "n": 1})
	an.event({"kind": "goal", "team": 1, "who": a.id, "n": 1})
	m.factions = ["realm", "greenskins"]
	an.event({"kind": "over", "winner": 1})
	for i in 60 * 12:
		au._process(DT)
	var names := calls.map(func(c: Array) -> String: return "+".join(PackedStringArray(c[2])))
	by_hand.append(names)
	var scored: String = by_hand[0][-1] if not (by_hand[0] as Array).is_empty() else ""
	_report("by hand: a called shot then its goal %s; the end cuts what waited and says %s" % [str(by_hand[0]), str(names)],
			(by_hand[0] as Array).size() == 2 and String(by_hand[0][0]).ends_with("+shoots") and scored == "scores+hat_trick"
			and names.size() == 1 and names[0] == "over+team_greenskins+wins")
	an.hush()
	an._clock += 10.0
	calls.clear()
	an.event({"kind": "goal", "team": 0, "who": a.id, "n": 1})
	for i in 60 * 3:
		au._process(DT)
	an.event({"kind": "goal", "team": 0, "who": b.id, "n": 1})   # (b is team 1's: an own goal)
	for i in 60 * 3:
		au._process(DT)
	names = calls.map(func(c: Array) -> String: return "+".join(PackedStringArray(c[2])))
	_report("a goal with no shot called names its scorer (%s); an own goal is just Goal! (%s)" % [names[0] if names.size() > 0 else "-",
			names[1] if names.size() > 1 else "-"], names.size() == 2 and String(names[0]).ends_with("+scores")
			and String(names[0]).begins_with("who_") and names[1] == "goal")
	# #484: "What a save!" only for a real one: two of a hard shot, close in, a move that got there
	var plain := {"speed": 32.0, "part": "pad_l", "move": "pad_l", "reflex": false}
	var great: Array = [Announcer.great_save(plain, 12.0, 0.4), Announcer.great_save(plain, 4.0, 0.3), Announcer.great_save(plain, 4.0, 3.0),
			Announcer.great_save({"speed": 41.0, "part": "torso", "move": "none", "reflex": true}, 12.0, 0.4),
			Announcer.great_save({"speed": 41.0, "part": "glove", "move": "glove", "reflex": false}, 12.0, 0.4)]
	_report("What a save! wants two of a hard shot, close in, a move that got there (%s) (#484)" % str(great), great == [false, true, false, false, true])
	# --- two bot matches, every piece counted as there
	var saves := {"big_save": 0, "saved": 0}
	var by := {}
	var clash := 0
	var over_voice := 0
	var goals := 0
	var goal_calls := 0
	var play_s := 0.0
	var talk := 0.0
	for lu in VOICED:
		game.joined.clear()
		game.bot_picks = (lu as Array).duplicate(true)
		game._start_match()
		m = game.m
		calls.clear()
		said.clear()
		var ticks := 0
		while game.mode == game.Mode.MATCH and ticks < 60 * 500:
			game.step_tick(DT)
			au._process(DT)
			if ticks % 4 == 0:
				game.step_frame(DT * 4.0)
			ticks += 1
			if ticks % 900 == 0:
				await process_frame
		for i in 60 * 8:
			au._process(DT)
		play_s += ticks / 60.0
		goals += m.score[0] + m.score[1]
		for i in calls.size():
			var c: Array = calls[i]
			by[c[1]] = int(by.get(c[1], 0)) + 1
			if c[1] == "save":
				saves[c[2][0]] += 1
			talk += float(c[4])
			goal_calls += int(c[1] == "goal")
			if i > 0 and float(c[0]) < float(calls[i - 1][0]) + float(calls[i - 1][4]) - 0.001 and c[1] != "over":
				clash += 1
			for v in said:   # a skater's line and a call never overlap (a goal or the end may cut a small line short)
				var v0 := float(v[0])
				var v1 := v0 + float(v[2])
				var c0 := float(c[0])
				var c1 := c0 + float(c[4])
				if v0 < c1 - 0.001 and c0 < v1 - 0.001:
					if not (v0 < c0 and int(Announcer.CALLS[c[1]].prio) >= 5 and int(Voices.MOMENTS[v[1]].prio) < 5):
						over_voice += 1
	var total := 0
	for k in by:
		total += int(by[k])
	var rate := total / (play_s / 60.0)
	print("      announcer in %.0f s of two bot matches (%d goals): %d calls, %.1f a minute, talking %.0f%% of the time: %s" % [
			play_s, goals, total, rate, 100.0 * talk / play_s, str(by)])
	print("      saves called: %s" % str(saves))
	_report("in bot matches the announcer calls %.1f times a minute (3 to 16), never over itself (%d) or a skater (%d), %d of %d goals called" % [
			rate, clash, over_voice, goal_calls, goals],
			rate >= 3.0 and rate <= 16.0 and clash == 0 and over_voice == 0 and goal_calls == goals and by.get("start", 0) == 2
			and by.get("over", 0) == 2)
	# --- Off: nothing
	Settings.put("announcer", 4)
	game.joined.clear()
	game.bot_picks = VOICED[0].duplicate(true)
	game._start_match()
	calls.clear()
	for i in 60 * 40:
		game.step_tick(DT)
		au._process(DT)
	_report("Off: 40 s of a match, no call (%d)" % calls.size(), calls.is_empty())
	Settings.put("announcer", 1)
	an.fake_len = 0.0
	game.queue_free()
	await process_frame
	await process_frame


func _shot_reset(an: Announcer) -> void:
	an._shot_t = -99.0
	an._shot_who = -1
	an._shot_called = false
