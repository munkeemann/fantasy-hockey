class_name Audio
extends Node
## All of Frostbreak's sound: the music, the crowd and the sound effects. Game adds one Audio node, hands it every sim
## event (event(), Match.events, docs/CONTRACTS.md) and calls tick() after every match tick; the moves that have no
## event of their own (a deke, a spin-o-rama, a check lunge, a poke, a dash) and the faceoff count are read off the
## skaters there. Menus calls Audio.ui() for its clicks; a focus change clicks by itself.
##
## Four of everything (and the theme, #250), to compare in the game (Settings, tools/make_music.py, tools/make_sfx.py):
##   - Settings "music" 1-5: which soundtrack option loops (assets/audio/music/<MUSIC[i]>.ogg, cut on bar lines by
##     tools/loop_music.py);
##   - Settings "sound_set" 1-4: which take of every sound plays (assets/audio/sfx/<name>_<set>.wav). A set's file that
##     is missing falls back to another set's, so a sound never goes quiet because one take is gone.
## The sounds heard most (MORE, #484) have two more takes in every set (assets/audio/sfx/more/, made from the set's own by
## tools/synth_takes.py): the three play in turn at random, never one twice running. How fast the puck goes, how hard the hit is and who
## makes it change the level, the pitch and what is layered under it.
## Each file loads through Godot's import when there is one, else straight from the file (a fresh checkout run from
## play.bat has no import cache), so nothing has to be imported first. Sounds that repeat a lot get a small random
## pitch and volume spread (SOUNDS "pv", "dv"), so a run of strides isn't one sample machine-gunned.
##
## Buses (default_bus_layout.tres; made here if the layout is missing): Master (a gentle limiter; Settings
## "master_vol", set by Game), Music ("music_vol"), SFX (a small arena reverb; "sfx_vol") and World, which sends into
## SFX, and Voices ("voices_vol"), what the skaters say (#246: scripts/voices.gd, a child of this node that gets the
## same events) and the announcer (#428: scripts/announcer.gd, the same). Skater and puck sounds play on World; the game-wide ones (GLOBAL: horns, the crowd, the faceoff, menus) on SFX.
## A goal ducks World for a moment (DUCK_DB, DUCK_SECS) so the horn and the cheer have room, and swells the crowd.
## While somebody speaks (a skater, the announcer) the crowd, its cheers and the music dip under the words (TALK_DB, #570),
## and the music dips under a goal's horn. tools/mix_check.gd records the whole mix of a bot match to measure that.
##
## Distance: a sound made on the ice is quieter the further it is from the nearest skater with a camera (each
## person's own): full within NEAR metres, falling evenly in dB to FAR_DB down at FAR metres. With nobody playing
## (watching bots) the listener is the puck, which the broadcast camera follows. Strides are thinned: only from
## skaters within STRIDE_NEAR dB of a listener, and not closer together than STRIDE_GAP (a person's own always).
##
## Headless runs stay silent: everything runs and plays counts every sound that would start, but no player starts.
## tools/sound_check.gd sets headless_play to start them anyway, on the dummy audio driver.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
## Settings "music" 1-5, in tools/make_music.py's TRACKS order (Settings.MUSIC_NAMES names them).
const MUSIC := ["frostbreak_theme", "folk_rock", "war_drums", "celtic_punk", "castle_rock"]
## A track played from its first note that loops back to here (s), not to its start (tools/loop_music.py, "whole").
const MUSIC_LOOP_AT := {"frostbreak_theme": 14.494}
const SETS := 4                # Settings "sound_set" 1-4: <name>_1.wav ... <name>_4.wav (make_sfx.py N_SETS)

## Two more takes of these in every set: <name>_<set>b.wav and c (#484: "don't sound the same every time").
const MORE_DIR := SFX_DIR + "more/"
const MORE := ["shot", "pass", "receive", "boards", "glass", "ward_chime", "save", "check", "knockdown", "steal"]
const MORE_WAYS := ["b", "c"]

## name -> db: the mix (on top of the file's own level, set by make_sfx.py), max: how many may play at once,
## pv / dv: the random spread on every play (pitch, as a share either way; volume, dB either way).
const SOUNDS := {
	"stride": {"db": -7.0, "max": 4, "pv": 0.08, "dv": 2.0},
	"stop": {"db": -3.0, "max": 3, "pv": 0.05, "dv": 1.0},
	"deke": {"db": -3.0, "max": 3, "pv": 0.05, "dv": 1.0},
	"shot": {"db": 0.0, "max": 3, "pv": 0.04, "dv": 1.0},
	"pass": {"db": 0.5, "max": 3, "pv": 0.05, "dv": 1.0},
	"receive": {"db": -2.0, "max": 3, "pv": 0.06, "dv": 1.5},
	"boards": {"db": 0.0, "max": 3, "pv": 0.05, "dv": 1.0},
	"glass": {"db": -1.0, "max": 2, "pv": 0.04, "dv": 1.0},
	"ward_chime": {"db": -1.0, "max": 2, "pv": 0.03, "dv": 1.0},   # #484: the magic wall over the glass (tools/synth_ward.py)
	"war_drum": {"db": -5.0, "max": 3, "pv": 0.02, "dv": 1.0},      # #487: the castle's drummers (tools/synth_drum.py)
	"post": {"db": 0.0, "max": 2, "pv": 0.02},
	"net": {"db": 0.0, "max": 1},
	"save": {"db": 0.0, "max": 2, "pv": 0.04, "dv": 1.0},
	"faceoff": {"db": -3.0, "max": 1},
	"whistle": {"db": -2.0, "max": 1},   # #107: the referee (tools/synth_whistle.py)
	"bowstring": {"db": -1.0, "max": 2, "pv": 0.04, "dv": 1.0},   # #115: the Ranger's arrow (tools/synth_bow.py)
	"arrow_thunk": {"db": -1.0, "max": 3, "pv": 0.06, "dv": 1.0},
	"ice_rise": {"db": -1.0, "max": 2, "pv": 0.05, "dv": 1.0},     # #126: the Sorcerer (tools/synth_ice.py)
	"ice_shatter": {"db": -2.0, "max": 2, "pv": 0.06, "dv": 1.0},
	"magic_pull": {"db": -4.0, "max": 2, "pv": 0.04, "dv": 1.0},
	"smite": {"db": 0.0, "max": 2, "pv": 0.04, "dv": 1.0},       # #123: the Paladin's smite (tools/synth_smite.py)
	"roots": {"db": 0.0, "max": 2, "pv": 0.05, "dv": 1.0},       # #141: the Druid's roots (tools/synth_roots.py)
	"sizzle": {"db": 0.0, "max": 3, "pv": 0.06, "dv": 1.0},      # #456: skates on the scorched ice (tools/synth_sizzle.py)
	"blizzard": {"db": 0.0, "max": 2, "pv": 0.03, "dv": 1.0},    # #476: the Bulwark's (tools/synth_blizzard.py)
	"check": {"db": 0.0, "max": 3, "pv": 0.04, "dv": 1.0},
	"knockdown": {"db": -2.0, "max": 2, "pv": 0.04, "dv": 1.0},
	"steal": {"db": -1.0, "max": 2, "pv": 0.05, "dv": 1.0},
	"goal_horn": {"db": -1.0, "max": 1},
	"cheer": {"db": -3.0, "max": 2},
	"crowd": {"db": -9.0, "max": 1},
	"end_horn": {"db": -1.0, "max": 1},
	"ooh": {"db": -5.0, "max": 1},
	"ui_move": {"db": -4.0, "max": 2},
	"ui_select": {"db": -3.0, "max": 2},
	"ui_back": {"db": -3.0, "max": 2},
}
## Game-wide sounds: on the SFX bus, never ducked, never attenuated (everything else plays on World).
const GLOBAL := ["goal_horn", "cheer", "crowd", "end_horn", "ooh", "faceoff", "whistle", "ui_move", "ui_select", "ui_back"]

## What plays when: sim event kind -> the sounds it can start (event()); "@..." are read off the sim each tick
## (tick()), the crowd loop, or come from the menus (ui()). tools/sound_check.gd checks every sound here has its
## files, every file is here, every sound is used and every event is one the sim sends.
const HOOKS := {
	"draw_go": ["faceoff"], "whistle": ["whistle"], "stride": ["stride"], "stop": ["stop"],
	"shot": ["shot", "boards"], "pass": ["pass"], "receive": ["receive"],
	"boards": ["boards", "glass", "ward_chime", "ooh"], "post": ["post", "ooh"], "goal_line": ["net"],
	"save": ["save", "ooh"], "block": ["save"], "cover": ["save"],
	"check": ["check", "knockdown"], "steal": ["steal"],
	"goal": ["goal_horn", "cheer", "ooh"], "over": ["end_horn", "cheer"],
	"swing": ["stop"], "head_off": ["check", "knockdown", "cheer", "ooh"], "respawn": ["ui_select"],
	"burst": ["knockdown", "cheer", "ooh"], "pin": ["boards"], "stick_hit": ["steal"],
	"bow": ["receive"], "arrow": ["bowstring"], "arrow_hit": ["arrow_thunk", "knockdown", "cheer", "ooh"],
	"arrow_end": ["arrow_thunk"], "rocket": ["bowstring"], "rocket_arm": ["bowstring"], "guide_arm": ["magic_pull"],
	"freeze": ["stop", "ice_rise"], "thaw": ["ice_shatter"], "attract": ["magic_pull"], "conc_end": ["magic_pull", "ice_shatter"],
	"mirrors": ["magic_pull"], "mirror_pop": ["ice_shatter"], "mirrors_end": ["ice_shatter"],
	"smite": ["stop"], "smite_strike": ["smite", "cheer", "ooh"], "smite_hit": ["knockdown"],
	"holy_light": ["smite"], "holy_block": ["post"],
	"roots_cast": ["receive"], "roots": ["roots"], "thorns": ["steal", "arrow_thunk"],
	"bomb": ["pass"], "smoke": ["stop", "ice_shatter"], "wrap": ["post"],   # #174, #283: the Rogue (sounds the game has)
	"shield": ["smite"], "guided": ["magic_pull"], "silenced": ["receive"],
	"rebuff": ["check"], "blast_arm": ["magic_pull"], "blast_hit": ["check", "boards", "knockdown"],
	"penguin": ["roots"], "penguin_end": ["roots"],
	"flurry": ["deke"], "flurry_hit": ["steal"], "monk_burst": ["magic_pull", "stride"], "tip": ["receive", "ooh"], "whiff": ["deke"],
	"breath_fire": ["smite", "stop"], "breath_hit": ["sizzle"], "fire_arm": ["magic_pull"], "fire_save": ["boards", "ooh"],
	"scorched": ["sizzle"],   # #386: the Dragon-Knight (sounds the game has, and #456 his trail's sizzle)
	"ward": ["smite", "magic_pull"], "ward_hit": ["post"], "absorb": ["boards", "receive"],   # #387
	"storm": ["blizzard"], "chilled": ["ice_rise"],   # #476
	"blink": ["magic_pull", "ice_shatter"],   # #389
	"warp": ["magic_pull"], "sling": ["bowstring", "magic_pull"],   # #460
	"chord": ["bowstring"],   # #388
	"@drums": ["war_drum"],   # #487
	"@moves": ["deke"], "@count": ["ui_move"], "@crowd": ["crowd"],
	# #394: cues for this PC's own people only (CUES): the moments a player couldn't hear before
	"poke_none": ["ui_back"], "deke_beat": ["deke", "ui_back"],   # #521
	"freeze_none": ["ui_back"], "shield_none": ["ui_back"], "wrap_none": ["ui_back"],
	"charge_lost": ["magic_pull", "ui_back"], "blast_lost": ["magic_pull", "ui_back"], "wrap_lost": ["magic_pull", "ui_back"],
	"dodge": ["deke", "ui_back"], "fake_bite": ["deke", "ui_back"], "shield_block": ["steal"],
	"@ready": ["ui_select", "smite"], "@picked_off": ["receive", "ui_back"],
	"@ui": ["ui_move", "ui_select", "ui_back"],
}

## #394, the owner: "Yes, definitely add rumble and more sounds for in-game clarity". Short cues heard only for this PC's
## own people's moments (cue()), at full volume wherever they are, all from sounds the game has: name -> layers
## [sound, dB, pitch]. tools/sound_check.gd checks each starts its layers, and only for a person's skater.
const CUES := {
	"puck_lost": [["steal", 0.0, 0.72], ["ui_back", -5.0, 0.62]],       # stolen, knocked loose, pickpocketed, frozen off you
	"picked_off": [["receive", 0.0, 0.7], ["ui_back", -4.0, 0.7]],      # your pass taken by the other team
	"ready": [["ui_select", -6.0, 1.45], ["smite", -17.0, 2.0]],        # your Y is off its cooldown: a small bright chime
	"denied": [["ui_back", -2.0, 0.55]],                                # Y pressed and nothing happened (silenced, no target)
	"fizzle": [["magic_pull", -3.0, 0.45], ["ui_back", -7.0, 0.6]],     # your armed shot / wrap lost before it went
	"beaten": [["deke", 0.0, 1.25], ["ui_back", -6.0, 0.75]],           # you bit on a fake, or a dangle took the puck off your stick
}

const VOICES := 24             # one-shot players
const NEAR := 8.0              # metres: full volume this close to the listener
const FAR := 45.0              # and FAR_DB down from here on
const FAR_DB := 18.0
const MUSIC_DB := {"MENU": -4.0, "LOBBY": -4.0, "MATCH": -10.0, "PAUSE": -13.0, "OVER": -5.0}
const CROWD_DB := {"MATCH": 0.0, "PAUSE": -9.0, "OVER": 3.0}   # on top of SOUNDS.crowd.db; none in the menus
const CROWD_PRACTICE := -10.0  # practice: a near-empty arena
const CROWD_SWELL := 6.0       # a goal: the crowd this much louder ...
const CROWD_SWELL_SECS := 4.5  # ... for this long
const DUCK_DB := -8.0          # a goal: the World bus dips this far ...
const DUCK_SECS := 1.8         # ... for this long, then comes back up
const DUCK_IN := 90.0          # dB a second down
const DUCK_OUT := 14.0         # and back up
const TALK_DB := -6.0          # somebody speaks (#570): the crowd, its cheers and the music this far down ...
const TALK_UNDER := ["cheer", "ooh"]   # (the one-shots that dip with them)
const TALK_IN := 50.0          # dB a second down
const TALK_OUT := 9.0          # and back up
const GOAL_MUSIC_DB := -4.0    # the music under a goal's horn, as long as the World bus dips
const CEILING_DB := -1.5       # the Master limiter's: what leaves the game stays under -1 dBTP at full volume too
const REPLAY_DB := -60.0       # a goal's replay (#89): the World bus (the ice's sounds) this far down meanwhile
const STRIDE_NEAR := -8.0      # dB: strides from further than this (about 24 m) aren't heard
const STRIDE_GAP := 0.08       # s between any two strides (a person's own skater always)
const OOH_GAP := 8.0           # s: the crowd gasps at most this often
const OOH_SAVE := 30.0         # m/s: a save of a shot this hard gets a gasp
# #484: the crowd follows the game a little (never in practice). A hard shot just past the net: a low groan.
const MISS_SECS := 1.3         # s after the shot that the puck must meet the end boards ...
const MISS_WIDE := 5.0         # ... this near the middle (m), with nobody having stopped it ...
const MISS_SPEED := 24.0       # ... and the shot at least this fast (m/s)
const CROWD_LATE := 3.0        # dB up in the last minute of a close game (one goal or none in it), and in overtime
const CROWD_CLOSE := 2.0       # dB up while the puck is near a net (loose, or the attackers have it)
const CROWD_CLOSE_R := 11.0    # m
const CROWD_EASE := 2.5        # dB a second, both ways
## #570: the lines that came out more than 3 dB off the others' loudness (measured, median -12.2 LUFS): dB that bring them
## to within 1.5 of it. File -> dB, on top of Voices.MOMENTS'.
const VOICE_TRIM := {
	"greenskins_heavy_block_2": -2.0, "greenskins_monk_goal_2": 2.5, "greenskins_monk_hit_2": 2.0,
	"greenskins_monk_mate_2": 2.5, "greenskins_monk_oof_1": 5.0, "greenskins_ranger_oof_1": 1.5,
	"greenskins_ranger_oof_2": -2.0, "greenskins_rogue_ability_1": 2.5, "greenskins_rogue_puck_1": 2.5,
	"greenskins_sorcerer_win_2": 1.5, "realm_druid_oof_1": 1.5, "realm_goalie_save_1": 1.5, "realm_heavy_hit_2": -1.5,
	"realm_heavy_oof_2": 2.0, "realm_heavy_puck_2": -2.0, "realm_monk_block_2": 2.5, "realm_monk_hit_2": 2.5,
	"realm_monk_oof_1": 1.5, "realm_rogue_puck_1": -2.0, "realm_sorcerer_hit_2": 1.5, "realm_sorcerer_oof_1": 1.5,
}
const PITCH := {"heavy": 0.88, "medium": 1.0, "light": 1.12, "goalie": 0.84}   # heavier skaters sound lower

static var current: Node = null    # the one playing (Menus calls Audio.ui through it)
static var headless_play := false  # tools: start the players under the headless display too

var game: Node                     # scripts/game.gd
var plays := {}                    # name -> how many times it started (tools/sound_check.gd counts these)
var _more := {}                    # name -> per set, its other takes (MORE)
var _loose_v := 0.0                # m/s: the puck, last time it was nobody's (how hard a catch is)
var _shot_t := -99.0               # _clock of a shot still on its way (-99: none), and the end it goes to (z's sign)
var _shot_end := 0.0
var _buzz := 0.0                   # dB: the crowd up with the game now (CROWD_LATE, CROWD_CLOSE)
var last_stream := {}              # name -> the stream it played last (sound_check: the sets resolve)
var loaded := {}                   # file key -> how it loaded: "import", "file" or "missing"
var music: AudioStreamPlayer
var crowd: AudioStreamPlayer
var voices: Voices                # what the skaters say (#246)
var announcer: Announcer          # the play-by-play (#428: scripts/announcer.gd)
var music_i := -1                  # the option looping now (0-3), -1 none
var sound_set := 0                 # the set playing now (0-3)
var _tracks := {}                  # music option index -> AudioStream (loaded on first use)
var _streams := {}                 # name -> Array of SETS AudioStream (null: that set's file is missing)
var _voices: Array[AudioStreamPlayer] = []
var _voice_name: Array[String] = []
var _voice_t: Array[float] = []    # when each voice started (to steal the oldest)
var _silent := false               # headless: count, don't start
var _clock := 0.0                  # real seconds
var _voice_db: Array[float] = []   # the level each voice started at (TALK_UNDER dips from it)
var _varied := {}                  # name -> the random pitch share it had last (_vary)
var _talk := 0.0                   # dB: how far the speech has the rest down now (TALK_DB)
var _music_db := 0.0               # dB: the music and the crowd without that
var _crowd_at := -60.0
var _later: Array = []             # [time, name, db, pitch]: game-wide sounds waiting to start
var _duck_until := -1.0            # _clock until which the World bus stays ducked
var _picks_at := 1.0               # _clock when the owner's picks are next looked at (SoundPicks)
var _swell_until := -1.0           # _clock until which the crowd is swelled
var _ooh_t := -99.0                # _clock of the last gasp
var _stride_t := -1.0              # _clock of the last stride heard
var _m: Object = null              # the match the skater memory below belongs to
var _was_state := []               # skater id -> its state last tick
var _was_swing_t := []             # skater id -> how far into a bat swing it was last tick, -1 when not swinging (#63)
var _count := -1                   # the faceoff count last shown (2, 1)
var cues := {}                     # cue name -> how many times it played (sound_check)
var _was_fly := {}                 # skater id -> thrown through the air last tick (#445: the thud as he lands)
var _cd_was := {}                  # skater id -> its ability_cd last tick (this PC's people's: the "ready" cue)
var _pass_by := -1                 # the skater whose pass is on its way (-1 none): picked off if the other team takes it
var replay_quiet := false          # a goal's replay is on (#89): its moments make no sound and the live ice is hushed
                                   # (the crowd, the horn and the music on SFX and Music go on)


func _ready() -> void:
	current = self
	_silent = DisplayServer.get_name() == "headless" and not headless_play
	_make_buses()
	for n in SOUNDS:
		var row: Array = []
		for i in SETS:
			row.append(_load(SFX_DIR + "%s_%d.wav" % [n, i + 1], "%s_%d" % [n, i + 1]))
		_streams[n] = row
		if n in MORE:
			var sets: Array = []
			for i in SETS:
				var others: Array = []
				for w in MORE_WAYS:
					var s := _load(MORE_DIR + "%s_%d%s.wav" % [n, i + 1, w], "%s_%d%s" % [n, i + 1, w])
					if s != null:
						others.append(s)
				sets.append(others)
			_more[n] = sets
		if n == "crowd":
			for s in row:
				_loop_wav(s as AudioStreamWAV)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_voices.append(p)
		_voice_name.append("")
		_voice_t.append(-1.0)
		_voice_db.append(0.0)
	music = AudioStreamPlayer.new()
	music.name = "Music"
	music.bus = &"Music"
	_music_db = MUSIC_DB.MENU
	music.volume_db = _music_db
	add_child(music)
	crowd = AudioStreamPlayer.new()
	crowd.name = "Crowd"
	crowd.bus = &"SFX"
	crowd.volume_db = -60.0
	add_child(crowd)
	voices = Voices.new()
	voices.name = "Voices"
	voices.audio = self
	add_child(voices)
	voices.spoke.connect(func(_who: int, _moment: String, file: String) -> void:
		voices.player.volume_db += float(VOICE_TRIM.get(file.get_file().get_basename(), 0.0)))
	announcer = Announcer.new()
	announcer.name = "Announcer"
	announcer.audio = self
	add_child(announcer)
	SoundPicks.refresh()
	apply_settings()
	get_viewport().gui_focus_changed.connect(func(_c: Control) -> void: ui("move"))


func _exit_tree() -> void:
	if current == self:
		current = null
	# let go of every stream and playback now: a sound still playing at quit would outlive the node
	for p in _voices + [music, crowd]:
		if p != null:
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).stream = null
	if voices != null:
		voices.hush()
		voices._streams.clear()
	if announcer != null:
		announcer.hush()
		announcer._streams.clear()
	_streams.clear()
	_more.clear()
	last_stream.clear()
	_tracks.clear()
	var wi := AudioServer.get_bus_index("World")
	if wi >= 0:
		AudioServer.set_bus_volume_db(wi, 0.0)


## The imported resource if Godot has imported the file, else the raw file read directly; null if there's none.
func _load(path: String, key: String) -> AudioStream:
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
		loaded[key] = "import"
	elif FileAccess.file_exists(path):
		if path.ends_with(".wav"):
			s = AudioStreamWAV.load_from_file(path)
		elif path.ends_with(".ogg"):
			s = AudioStreamOggVorbis.load_from_file(path)
		loaded[key] = "file"
	if s == null:
		loaded[key] = "missing"
	return s


## A crowd take loops round and round (make_sfx.py cross-faded its ends).
static func _loop_wav(w: AudioStreamWAV) -> void:
	if w == null:
		return
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = maxi(1, int(w.get_length() * w.mix_rate) - 1)


## Music option i (0-4), loaded on first use.
func track(i: int) -> AudioStream:
	if not _tracks.has(i):
		var s: AudioStream = _load(MUSIC_DIR + String(MUSIC[i]) + ".ogg", "music_%d" % (i + 1))
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
			(s as AudioStreamOggVorbis).loop_offset = float(MUSIC_LOOP_AT.get(MUSIC[i], 0.0))
		_tracks[i] = s
	return _tracks[i]


## The stream a sound plays: the owner's favourite (SoundPicks), else the current set's take, else the first set that has one; null if none.
func stream(name: String) -> AudioStream:
	var row: Array = _streams.get(name, [])
	if row.is_empty():
		return null
	var s: AudioStream = row[clampi(SoundPicks.set_for(name, sound_set), 0, row.size() - 1)]
	if s != null:
		return s
	for o in row:
		if o != null:
			return o
	return null


## The takes a sound may play now: stream()'s, and with it that set's other ones (MORE).
func choices(name: String) -> Array:
	var s := stream(name)
	var out := [s] if s != null else []
	var i := clampi(SoundPicks.set_for(name, sound_set), 0, SETS - 1)
	if s != null and _more.has(name) and s == _streams[name][i]:
		out.append_array(_more[name][i])
	return out


## One of them, never the one it played last (where there is more than one).
func _next_take(name: String) -> AudioStream:
	var all := choices(name)
	if all.size() > 1:
		all.erase(last_stream.get(name))
	return all[randi() % all.size()] if not all.is_empty() else null


## How many of a sound's sets have a file (0: missing).
func takes(name: String) -> int:
	var n := 0
	for s in _streams.get(name, []):
		n += int(s != null)
	return n


## Master, Music, SFX and World, and their effects (default_bus_layout.tres has them all; this covers a missing
## layout): a gentle limiter on Master, a small arena reverb on SFX, the same on Voices.
static func _make_buses() -> void:
	for pair in [["Music", &"Master"], ["SFX", &"Master"], ["World", &"SFX"], ["Voices", &"Master"]]:
		if AudioServer.get_bus_index(pair[0]) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, pair[0])
			AudioServer.set_bus_send(i, pair[1])
	if _effect(0, "AudioEffectHardLimiter") == null:
		var lim := AudioEffectHardLimiter.new()
		lim.release = 0.12
		AudioServer.add_bus_effect(0, lim)
	(_effect(0, "AudioEffectHardLimiter") as AudioEffectHardLimiter).ceiling_db = CEILING_DB   # (the layout file's too)
	for si in [AudioServer.get_bus_index("SFX"), AudioServer.get_bus_index("Voices")]:
		if _effect(si, "AudioEffectReverb") != null:
			continue
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.45
		rv.damping = 0.6
		rv.spread = 0.6
		rv.hipass = 0.3
		rv.predelay_msec = 28.0
		rv.predelay_feedback = 0.2
		rv.dry = 1.0
		rv.wet = 0.1
		AudioServer.add_bus_effect(si, rv)


## The bus's first effect of that class, or null.
static func _effect(bus: int, cls: String) -> AudioEffect:
	for j in AudioServer.get_bus_effect_count(bus):
		var e := AudioServer.get_bus_effect(bus, j)
		if e != null and e.is_class(cls):
			return e
	return null


## The settings onto the sound: the three volumes onto their buses, the music option (a new one starts from its top)
## and the sound set (the crowd loop swaps to that set's take). Called by Game.apply_settings.
func apply_settings() -> void:
	_make_buses()
	if SoundPicks.music > 0 and SoundPicks.music_at > int(Settings.val("music_pick")):
		Settings.put("music_pick", SoundPicks.music_at)
		Settings.change("music", SoundPicks.music)
	for pair in [["Music", "music_vol"], ["SFX", "sfx_vol"], ["Voices", "voices_vol"]]:
		var i := AudioServer.get_bus_index(pair[0])
		var v := float(Settings.val(pair[1]))
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))
	var mi := clampi(int(Settings.val("music")) - 1, 0, MUSIC.size() - 1)
	if mi != music_i:
		music_i = mi
		music.stop()
		music.stream = track(mi)
		if music.stream != null and not _silent:
			music.play()
	var si := clampi(int(Settings.val("sound_set")) - 1, 0, SETS - 1)
	if si != sound_set:
		sound_set = si
		if crowd.playing or crowd.stream != null:
			crowd.stop()
			crowd.stream = null   # _process starts the new set's take


## A menu click: "move" (focus moved, a setting stepped), "select" or "back".
static func ui(kind: String) -> void:
	if current != null:
		current.play("ui_" + kind)


## Starts a sound: db on top of its mix, pitch, and whether it's game-wide (else the caller already attenuated it).
## Plays the current set's take with a small pitch and volume spread (SOUNDS pv, dv).
func play(name: String, db: float = 0.0, pitch: float = 1.0, _global: bool = true) -> void:
	if not SOUNDS.has(name):
		return
	var s := _next_take(name)
	if s == null:
		return
	var spec: Dictionary = SOUNDS[name]
	if name == "ui_move":
		for i in VOICES:   # a button press moves the focus too: that move is part of the press's click
			if _voice_name[i] in ["ui_select", "ui_back"] and _clock - _voice_t[i] < 0.06:
				return
	var same := []
	var free := -1
	var oldest := 0
	for i in VOICES:
		var on := _voices[i].playing
		if on and _voice_name[i] == name:
			same.append(i)
		if not on and free < 0:
			free = i
		if _voice_t[i] < _voice_t[oldest]:
			oldest = i
	var slot := free
	if same.size() >= int(spec.max):
		slot = same[0]
		for i in same:
			if _voice_t[i] < _voice_t[slot]:
				slot = i
	elif slot < 0:
		slot = oldest
	var p := _voices[slot]
	p.stop()
	p.stream = s
	p.bus = &"SFX" if name in GLOBAL else &"World"
	var dv := float(spec.get("dv", 0.0))
	var pv := float(spec.get("pv", 0.0))
	p.volume_db = float(spec.db) + db + randf_range(-dv, dv)
	_voice_db[slot] = p.volume_db
	if name in TALK_UNDER:
		p.volume_db += _talk
	p.pitch_scale = clampf(pitch * (1.0 + _vary(name, pv)), 0.4, 2.0)
	if not _silent:
		p.play()
	_voice_name[slot] = name
	_voice_t[slot] = _clock
	plays[name] = int(plays.get(name, 0)) + 1
	last_stream[name] = s


## The random pitch share of this play: never near the last one's (#570: a stride, a stop and a deke have one take a set,
## so two alike in a row would be the same sound twice).
func _vary(name: String, pv: float) -> float:
	var v := randf_range(-pv, pv)
	var was := float(_varied.get(name, INF))
	if absf(v - was) < pv * 0.5:
		v = was + pv * (0.5 + randf() * 0.5) * (-1.0 if was > 0.0 else 1.0)
	_varied[name] = v
	return v


## #394: a cue (CUES) for this PC's person on skater id; nothing for bots or other PCs' people.
func cue(name: String, id: int) -> void:
	if not CUES.has(name) or not _own(id):
		return
	cues[name] = int(cues.get(name, 0)) + 1
	for l in CUES[name]:
		play(String(l[0]), float(l[1]), float(l[2]))


## A sound made at pos on the ice: quieter the further it is from the nearest listener.
func play_at(name: String, pos: Vector3, db: float = 0.0, pitch: float = 1.0) -> void:
	play(name, db + distance_db(pos), pitch, false)


## The castle's war drums (#487): the strokes ArenaCast.struck() says there were. The two are on one beat: the nearer is heard.
func drums(strokes: Array) -> void:
	var best := []
	for s in strokes:
		if best.is_empty() or listener_distance(s[0]) < listener_distance(best[0]):
			best = s
	if not best.is_empty():
		play_at("war_drum", best[0], best[1])


## dB down for a sound at pos (0 near the nearest listener, -FAR_DB far away).
func distance_db(pos: Vector3) -> float:
	var best := listener_distance(pos)
	if best == INF:
		return 0.0
	return -FAR_DB * clampf((best - NEAR) / (FAR - NEAR), 0.0, 1.0)


## Metres from pos to the nearest listener (INF: there is none).
func listener_distance(pos: Vector3) -> float:
	var best := INF
	for p in listeners():
		best = minf(best, (p as Vector3).distance_to(pos))
	return best


## Where the sound is heard from: every skater with a camera (people's own), else the puck.
func listeners() -> Array:
	var out := []
	if game == null or game.m == null:
		return out
	var m: Match = game.m
	for p in game.players:
		out.append(m.skaters[int(p.id)].pos)
	if out.is_empty():
		out.append(m.puck.pos)
	return out


## Whether skater id is a person's (its own strides are always heard).
func _own(id: int) -> bool:
	if game == null:
		return false
	for p in game.players:
		if int(p.id) == id:
			return true
	return false


func _mode() -> String:
	if game == null:
		return "MENU"
	return String(game.Mode.keys()[int(game.mode)])


func _process(dt: float) -> void:
	_clock += dt
	if _clock >= _picks_at:
		_picks_at = _clock + 1.0
		if SoundPicks.refresh():
			apply_settings()
			if crowd.stream != null and crowd.stream != stream("crowd"):
				crowd.stop()
				crowd.stream = null   # (_crowd starts the new one)
	while not _later.is_empty() and float(_later[0][0]) <= _clock:
		var it: Array = _later.pop_front()
		play(String(it[1]), float(it[2]), float(it[3]))
	var wi := AudioServer.get_bus_index("World")
	if wi >= 0:
		var to := REPLAY_DB if replay_quiet else (DUCK_DB if _clock < _duck_until else 0.0)
		var now := AudioServer.get_bus_volume_db(wi)
		if not replay_quiet and now < DUCK_DB:
			now = DUCK_DB   # (straight back from a replay's hush, #89)
		AudioServer.set_bus_volume_db(wi, move_toward(now, to, (DUCK_IN if to < now else DUCK_OUT) * dt))
	var mode := _mode()
	_talk_duck(dt)
	if music != null:
		_music_db = move_toward(_music_db, float(MUSIC_DB.get(mode, -6.0)) + (GOAL_MUSIC_DB if ducking() else 0.0), 12.0 * dt)
		music.volume_db = _music_db + _talk
	_crowd(mode, dt)
	_hush_storm(dt)
	if voices != null:
		voices.step(dt)
	if announcer != null:
		announcer.step(dt)


## Whether a skater or the announcer is speaking now.
func speech() -> bool:
	if float(Settings.val("voices_vol")) <= 0.001:
		return false      # (turned off: nobody hears them, so nothing makes room)
	return (voices != null and voices.speaking >= 0) or (announcer != null and announcer.talking())


## The crowd, its cheers and the music give way to the words (#570).
func _talk_duck(dt: float) -> void:
	var to := TALK_DB if speech() else 0.0
	_talk = move_toward(_talk, to, (TALK_IN if to < _talk else TALK_OUT) * dt)
	for i in VOICES:
		if _voice_name[i] in TALK_UNDER and _voices[i].playing:
			_voices[i].volume_db = _voice_db[i] + _talk


## The blizzard's howl stops with the storm (#476): he was floored, or the whistle went.
func _hush_storm(dt: float) -> void:
	for i in _voices.size():
		if _voice_name[i] != "blizzard" or not _voices[i].playing or _clock - _voice_t[i] < 0.3:
			continue                       # (online, the event can come before the skater's news)
		if game != null and game.m != null and game.m.skaters.any(func(s: Skater) -> bool: return s.storm_t > 0.0):
			return
		_voices[i].volume_db -= 80.0 * dt
		if _voices[i].volume_db < -40.0:
			_voices[i].stop()


## The crowd loop: under every match on screen (quieter paused, swelling after a goal), never in the menus.
func _crowd(mode: String, dt: float) -> void:
	if crowd == null:
		return
	var on: bool = game != null and game.m != null and CROWD_DB.has(mode)
	if not on:
		if crowd.playing or crowd.stream != null:
			crowd.stop()
			crowd.stream = null
		return
	if crowd.stream == null:
		crowd.stream = stream("crowd")
		if crowd.stream == null:
			return
		_crowd_at = -40.0
		crowd.volume_db = _crowd_at
		if not _silent:
			crowd.play()
		plays["crowd"] = int(plays.get("crowd", 0)) + 1
		last_stream["crowd"] = crowd.stream
	var want := float(SOUNDS.crowd.db) + float(CROWD_DB[mode])
	if bool(game.practice):
		want += CROWD_PRACTICE
	if _clock < _swell_until:
		want += CROWD_SWELL
	_buzz = move_toward(_buzz, _buzz_wanted(game.m) if mode == "MATCH" and not bool(game.practice) else 0.0, CROWD_EASE * dt)
	want += _buzz
	_crowd_at = move_toward(_crowd_at, want, (30.0 if want > _crowd_at else 8.0) * dt)
	crowd.volume_db = _crowd_at + _talk


## How far the game has the crowd up right now (#484), dB.
static func _buzz_wanted(m: Match) -> float:
	if m.phase != Match.Phase.PLAY:
		return 0.0
	var up := 0.0
	if m.overtime or (m.clock <= 60.0 and absi(m.score[0] - m.score[1]) <= 1):
		up += CROWD_LATE
	for t in 2:   # near the net team t defends, and not safe on one of its own sticks
		var h := m.puck.holder
		if m.puck.pos.distance_to(Rink.own_goal(t)) < CROWD_CLOSE_R and (h < 0 or m.skaters[h].team != t):
			up += CROWD_CLOSE
	return up


## The crowd loop's level right now, the dip under speech left out (dB; -80 when it isn't on).
func crowd_db() -> float:
	return _crowd_at if crowd != null and crowd.stream != null else -80.0


## Dips the World bus (skaters, the puck) for DUCK_SECS and swells the crowd: a goal's horn and cheer get the room.
func duck() -> void:
	_duck_until = _clock + DUCK_SECS
	_swell_until = _clock + CROWD_SWELL_SECS


## Whether a duck is on right now.
func ducking() -> bool:
	return _clock < _duck_until


## A game-wide sound secs from now.
func _after(secs: float, name: String, db: float = 0.0, pitch: float = 1.0) -> void:
	_later.append([_clock + secs, name, db, pitch])
	_later.sort_custom(func(a, b): return a[0] < b[0])


## The crowd gasps (a post, a hard save), not too often, a moment after the play.
func _ooh(db: float = 0.0, pitch: float = 1.0) -> void:
	if _clock - _ooh_t < OOH_GAP:
		return
	_ooh_t = _clock
	_after(0.2, "ooh", db, pitch * randf_range(0.96, 1.04))


## The puck met the boards at `at` (#484): a groan when it was a hard shot just past the net.
func _missed(at: Vector3) -> void:
	if _clock - _shot_t < MISS_SECS and at.z * _shot_end > Rink.GOAL_Z and absf(at.x) < MISS_WIDE and not bool(game.practice):
		_ooh(-1.0, 0.8)
	_shot_t = -99.0


# --- sim events ---

## One sim event (Game._play_tick hands over every one).
func event(e: Dictionary) -> void:
	if game == null or game.m == null:
		return
	voices.event(e)
	announcer.event(e)
	var m: Match = game.m
	var who: Skater = null
	var wi := int(e.get("who", -1))
	if wi >= 0 and wi < m.skaters.size():
		who = m.skaters[wi]
	var at: Vector3 = e.get("pos", who.pos if who != null else m.puck.pos)
	match String(e.get("kind", "")):
		"draw_go":
			# #167: the dropped puck hits the ice: the clack is the centres' signal to tap X, heard rink-wide
			play("faceoff")
		"whistle":
			# #107: the referee's whistle: icing, offside, and a goalie freezing the puck (#28), heard rink-wide
			play("whistle")
		"stride":
			# a skate pushing off: louder the faster it goes; thinned, and not from far away
			if who != null:
				var own := _own(who.id)
				var dd := distance_db(who.pos)
				if own or (dd > STRIDE_NEAR and _clock - _stride_t >= STRIDE_GAP):
					_stride_t = _clock
					var f := clampf(who.vel.length() / 12.0, 0.0, 1.0) * clampf(float(e.get("power", 1.0)), 0.3, 1.0)
					play("stride", dd + lerpf(-8.0, 0.0, f) + (0.0 if own else -2.0),
							_pitch(who) * (1.0 + 0.02 * float(e.get("foot", 1.0))), false)
		"stop":
			if who != null:
				play_at("stop", who.pos, lerpf(-10.0, -2.0, clampf(float(e.get("power", 1.0)), 0.0, 1.0)), _pitch(who))
		"shot":
			if who != null and not bool(e.get("ward", false)):   # (#470: off the ward: its own ring, no stick)
				# louder and a touch higher the harder it's hit; a one-timer cracks a little louder
				var f2 := clampf(float(e.get("power", 0.5)), 0.0, 1.0)
				var extra := 1.5 if bool(e.get("one_timer", false)) else 0.0
				var perfect := bool(e.get("perfect", false))      # #329: a deeper, louder crack and a glassy ring on top
				play_at("shot", who.pos, lerpf(-6.0, 0.0, f2) + extra + (2.0 if perfect else 0.0),
						lerpf(0.95, 1.06, f2) * _pitch(who) ** 0.3 * (0.82 if perfect else 1.0))
				if perfect:
					play_at("ice_shatter", who.pos, -3.0, randf_range(1.5, 1.6))
				if f2 > 0.7:   # #484: a big one has some wood under it, more the harder it is and the heavier he is
					play_at("boards", who.pos, lerpf(-15.0, -8.0, (f2 - 0.7) / 0.3), randf_range(1.35, 1.6) * _pitch(who))
				if float(e.get("speed", 0.0)) >= MISS_SPEED:
					_shot_t = _clock
					_shot_end = Rink.attack_sign(who.team)
		"whiff":
			# #348: a one-timer's swing at nothing: the stick through the air (the dekes' swish, low and slow: no crack)
			if who != null:
				play_at("deke", who.pos, 1.0, 0.82 * _pitch(who))
		"pass":
			if who != null:
				var pf := clampf((m.puck.vel.length() - 8.0) / 18.0, 0.0, 1.0)   # #484: a touch pass taps, a hard one cracks
				play_at("pass", who.pos, lerpf(-3.0, 1.0, pf), lerpf(0.94, 1.08, pf) * _pitch(who) ** 0.4)
				_pass_by = who.id
		"receive":
			if who != null:
				var cf := clampf((_loose_v - 5.0) / 20.0, 0.0, 1.0)   # #484: a hard one smacks onto the blade
				play_at("receive", who.blade(), lerpf(1.0, 6.0, cf), lerpf(0.92, 1.1, cf) * _pitch(who) ** 0.4)
				if _pass_by >= 0 and _pass_by < m.skaters.size() and m.skaters[_pass_by].team != who.team:
					cue("picked_off", _pass_by)   # #394
			_pass_by = -1
		"boards":
			var f3 := clampf((float(e.get("speed", 4.0)) - 2.0) / 18.0, 0.0, 1.0)
			if WardWall.off_ward(e):   # #484: the magic wall over the glass: a chime, higher the harder it hit
				play_at("ward_chime", at, lerpf(-10.0, 1.0, f3), lerpf(0.9, 1.12, f3))
			else:
				var glass := bool(e.get("glass", false))
				play_at("glass" if glass else "boards", at, lerpf(-15.0, 0.0, f3), lerpf(0.94, 1.05, f3))
				if not glass and f3 > 0.75:   # #484: a big one on the planks sets the glass over them rattling
					play_at("glass", at, lerpf(-17.0, -11.0, (f3 - 0.75) / 0.25), randf_range(0.72, 0.82))
			_missed(at)
		"post":
			_shot_t = -99.0
			play_at("post", at, lerpf(-6.0, 0.0, clampf(float(e.get("speed", 10.0)) / 20.0, 0.0, 1.0)))
			_ooh()
		"goal_line":
			play_at("net", at, 0.0, randf_range(0.97, 1.03))
		"save":
			_shot_t = -99.0
			var sp := float(e.get("speed", 10.0))
			# #484: the glove claps, the blocker knocks, the pads and the chest thud
			var on: float = {"glove": 1.16, "blocker": 1.08, "torso": 0.92}.get(String(e.get("part", "")), 1.0)
			play_at("save", at, lerpf(-7.0, 0.0, clampf((sp - 6.0) / 20.0, 0.0, 1.0)), randf_range(0.95, 1.04) * on)
			if sp >= OOH_SAVE:
				_ooh()
		"cover":
			# the goalie drops on a loose puck (#7): a soft pad thud, lower
			play_at("save", at, -6.0, 0.85)
		"block":
			# a shot off a skater's shins: the pad thud, higher and smaller
			_shot_t = -99.0
			play_at("save", at, -4.0, 1.25)
		"check":
			var t := int(e.get("target", -1))
			if who != null and t >= 0 and t < m.skaters.size():
				var tg := m.skaters[t]
				var force := float(e.get("force", 6.0))
				var throw := float(e.get("throw", 0.0))   # #445: the nearer to a kill, the louder and deeper the crack
				play_at("check", tg.pos, lerpf(-9.0, 0.0, clampf((force - 2.0) / 12.0, 0.0, 1.0)) + 3.0 * throw,
						sqrt(_pitch(who) * _pitch(tg)) * lerpf(1.0, 0.8, throw))   # (#484: by the two of them)
				if bool(e.get("down", false)) and float(e.get("air", 0.0)) <= 0.0:   # (thrown: it thuds as he lands, tick)
					play_at("knockdown", tg.pos, 0.0, _pitch(tg) * randf_range(0.97, 1.03))
				if throw >= 0.7:
					_ooh()
		"steal":
			if who != null:
				play_at("steal", who.pos, 0.0, randf_range(0.95, 1.06))
			cue("puck_lost", int(e.get("from", -1)))   # #394
		"goal":
			duck()
			_later.clear()   # no gasp over the horn
			play("goal_horn")
			play("cheer", 0.0, randf_range(0.98, 1.02))
			if HatShower.is_trick(int(e.get("n", 0))):   # #300: a hat trick: the crowd gasps, roars again, louder, and swells longer
				_after(0.25, "ooh", 3.0, 1.05)
				_after(0.8, "cheer", 4.0, 1.05)
				_swell_until = _clock + CROWD_SWELL_SECS * 2.0
		"over":
			play("end_horn")
			_after(0.6, "cheer", -1.0)
		# The barbarian's bat swing (#63), all from sounds the game has: his skates dig in for the wind-up (the hockey
		# stop's scrape, low); the swing whooshes (tick(), as the stick comes round); a hit is the big check's crack and
		# thud, deep, with the crowd's gasp and a cheer; the head popping back on at its end-zone dot is a soft menu ping.
		"swing":
			if who != null:
				play_at("stop", who.pos, -7.0, 0.8 * _pitch(who))
		"head_off":
			var t2 := int(e.get("target", -1))
			var hp: Vector3 = m.skaters[t2].pos if t2 >= 0 and t2 < m.skaters.size() else at
			play_at("check", hp, 2.0, 0.8)
			play_at("knockdown", hp, 0.0, 0.9)
			_ooh()
			_after(0.35, "cheer", -2.0, randf_range(1.0, 1.06))
		"respawn":
			play("ui_select", -8.0, 1.15)
		# The Ranger's arrow (#115): the arrow tapped onto the string as the draw starts (the receive's soft tap, low),
		# the string's twang and the whoosh on the loose (synth), the thock where it strikes; a hit also floors (the
		# knockdown's thud) or bursts its target (a deeper thud, the gasp and a cheer, as a body check's burst).
		"bow":
			if who != null:
				play_at("receive", who.pos, -6.0, 0.75)
		"arrow":
			if who != null:
				play_at("bowstring", who.pos, 0.0, randf_range(0.97, 1.03))
		# The Ranger's rocket (ticket 162): the shot's own crack comes with its "shot" event; on top, the bowstring's
		# whoosh, lower and louder (the puck as the arrow).
		"rocket":
			if who != null:
				play_at("bowstring", who.pos, 2.0, randf_range(0.78, 0.84))
		"arrow_hit":
			var tier := String(e.get("tier", ""))
			play_at("arrow_thunk", at, 1.0, 0.85)
			if tier == "explode":
				play_at("knockdown", at, 3.0, 0.7)
				_ooh()
				_after(0.3, "cheer", -1.0, randf_range(1.0, 1.06))
			elif tier == "down":
				play_at("knockdown", at, 0.0, 1.0)
		"arrow_end":
			if String(e.get("where", "")) != "far" and String(e.get("where", "")) != "over":
				play_at("arrow_thunk", at, -2.0, 1.0 if String(e.get("where", "")) == "boards" else 0.8)
		# The Sorcerer (#126, #159): her skates dig in as the staff comes up (the hockey stop's scrape, low and soft) and
		# the ice bursts up round the puck with a crack and grind (synth, pitched up: a smaller burst than #126's wall);
		# it thaws with a glassy crash and tinkles (synth, soft); her magic drawing a loose puck is a rising shimmer.
		"freeze":
			if who != null:
				play_at("stop", who.pos, -9.0, 1.1)
				if not who.is_goalie():
					cue("puck_lost", int(e.get("from", -1)))   # #394: the Sorcerer froze it off your stick
			play_at("ice_rise", at, -2.0, randf_range(1.2, 1.3))
		"thaw":
			play_at("ice_shatter", at, -6.0, randf_range(1.15, 1.25))
		# #301: a caster floored or killed, the spell she held up ends: its magic runs down (the pull's shimmer, slowed and
		# low) over her; the Cleric's bubble pops (a small glassy crash; the ice and the mirrors have their own).
		"conc_end":
			play_at("magic_pull", at, 1.0, 0.6)
			if String(e.get("what", "")) == "shield":
				play_at("ice_shatter", at, -6.0, 1.75)
		"attract":
			if who != null:
				play_at("magic_pull", who.pos, 0.0, randf_range(0.98, 1.02))
		# Her mirrors (#163): her pull's shimmer, higher and quicker, as they slide out; a popped one is a small glassy
		# crash (the thaw's, pitched up), the ones left vanishing at the end a softer one.
		"mirrors":
			play_at("magic_pull", at, 1.0, randf_range(1.3, 1.36))
		"mirror_pop":
			play_at("ice_shatter", at, -4.0, randf_range(1.45, 1.55))
		"mirrors_end":
			play_at("ice_shatter", at, -11.0, randf_range(1.6, 1.7))
		# The Paladin's smite (#123): his skates dig in as the stick goes up (the hockey stop's scrape, low); the strike is
		# its own boom, crack and bell (synth); each skater it floors thuds down; a big one (two or more) gets the gasp.
		"smite":
			if who != null:
				play_at("stop", who.pos, -8.0, 0.75 * _pitch(who))
		"smite_strike":
			play_at("smite", at, 1.0, randf_range(0.97, 1.03))
			if int(e.get("hits", 0)) >= 2:
				_ooh()
				_after(0.3, "cheer", -3.0, randf_range(1.0, 1.06))
		"smite_hit":
			if String(e.get("tier", "")) == "down":
				play_at("knockdown", at, -1.0, 1.0)
		# His holy light (#161): the smite's bell, softer and higher, with no crack; a stick check that can't take his
		# puck rings off it (the post's clang, quiet).
		"holy_light":
			if who != null:
				play_at("smite", who.pos, -7.0, 1.35)
		"holy_block":
			play_at("post", at, -8.0, 1.4)
		# The Druid's roots (#141, #156): the stick points (the receive's soft tap, low); the roots burst along the line
		# (synth: the ice cracking, the vines' groan, leaves), heard from its middle; nobody falls any more (#156: held on
		# their feet). Thorns: a woody snap and a stick's clack.
		"roots_cast":
			if who != null:
				play_at("receive", who.pos, -6.0, 0.7)
		"roots":
			var mid_r: Vector3 = (at + e.get("end", at)) * 0.5
			play_at("roots", mid_r, 1.0, randf_range(0.96, 1.04))
		"thorns":
			play_at("arrow_thunk", at, -4.0, 1.35)
			play_at("steal", at, -5.0, 0.8)
		# The Rogue (#174), from sounds the game has: the bomb leaves his hand with a soft flick (the pass, high and quiet);
		# it bursts with a pop (the ice shatter, low) and a long hiss of smoke (the hockey stop's spray, slowed right down);
		# starting a wrap-around (#283) rings a thin steel "shing" off the blade (the post's clang, quiet and high). The
		# pickpocket is a steal (its own event).
		"bomb":
			if who != null:
				play_at("pass", who.pos, -8.0, 1.5)
		"smoke":
			play_at("ice_shatter", at, -4.0, randf_range(0.55, 0.6))
			play_at("stop", at, 0.0, randf_range(0.5, 0.55))
		"rocket_arm", "guide_arm":
			# #198: the Ranger's rocket or the Cleric's guided shot armed: the arrow tapped onto the string / the magic
			# hum, soft (the shot's own sounds come with it)
			if who != null:
				if String(e.get("kind", "")) == "rocket_arm":
					play_at("bowstring", who.pos, -8.0, 1.6)
				else:
					play_at("magic_pull", who.pos, -8.0, 1.3)
		"wrap":
			if who != null:
				play_at("post", who.pos, -10.0, 1.9)
		# The Cleric (#175): her shield rings the holy light's bell on the teammate, higher still; the guided shot's
		# magic hums off the stick (the Sorcerer's pull, low; the shot's own crack came with its shot event); a skater
		# silenced near her presses Y for a dull, muffled tap.
		"shield":
			play_at("smite", at, -8.0, 1.55)
		"guided":
			play_at("magic_pull", at, -5.0, 0.8)
		"silenced":
			if who != null:
				play_at("receive", who.pos, -9.0, 0.55)
				cue("denied", who.id)   # #394
		# #394: Y with nothing to do (out of range, no teammate, not behind the net): the "no" for the one who pressed;
		# an armed shot or a wrap lost before it went fizzles out (the pull's shimmer, slowed right down, and the "no").
		"freeze_none", "shield_none", "wrap_none", "poke_none":   # (#521: X while a deke or a fake has you beaten)
			cue("denied", wi)
		"charge_lost", "blast_lost", "wrap_lost":
			cue("fizzle", wi)
		# #394: beaten by a deke: you bit on a fake (each one who bit), or a dangle took the puck from under your stick
		"fake_bite":
			for b in e.get("bit", []):
				cue("beaten", int(b))
		"deke_beat":
			for b in e.get("beat", []):
				cue("beaten", int(b))
		"dodge":
			cue("beaten", int(e.get("by", -1)))
		# #394: the puck shield takes a stick check on the body: the checker's blade off his skates (the steal's clack, low)
		"shield_block":
			play_at("steal", at, -6.0, 0.75)
		# The Druid's penguin (ticket 164): the roots' leafy burst, soft and high, as he shifts and as he turns back.
		"penguin", "penguin_end":
			if who != null:
				play_at("roots", who.pos, -7.0, 1.5 if String(e.get("kind", "")) == "penguin" else 1.25)
		# The Monk (#173), sounds the game has: the flurry's rattle of jabs (the deke's stick taps, quick and high), its
		# blade on the puck (the steal's clack); the burst (a rush of air: the magic pull's whoosh, low, and a hard
		# stride); a tip (the receive's tap, sharp, and a gasp from the crowd when it goes in on net).
		"flurry":
			if who != null:
				play_at("deke", who.pos, -2.0, 1.35)
		"flurry_hit":
			play_at("steal", at, -1.0, 1.2)
		"monk_burst":
			if who != null:
				play_at("magic_pull", who.pos, 0.0, 0.7)
				play_at("stride", who.pos, 0.0, 0.85)
		"tip":
			play_at("receive", at, 0.0, 1.6)
			_ooh()
		# The Dragon-Knight (#386), sounds the game has: the breath's roar (the smite's boom, low, and the stop's spray as
		# a hiss), the sizzle of each one caught in it (#508); the fire shot armed (the pull's shimmer, very low), the
		# fire puck off a goalie (the boards' boom, high, and a gasp); a skater crossing his scorched ice (#456: a
		# sizzle, the whoof of the flames catching and the steam).
		"breath_fire":
			if who != null:
				play_at("smite", who.pos, -4.0, 0.6)
				play_at("stop", who.pos, -2.0, 0.7)
		"breath_hit":
			play_at("sizzle", at, 0.0)
		"fire_arm":
			if who != null:
				play_at("magic_pull", who.pos, -3.0, 0.5)
		"fire_save":
			play_at("boards", at, 0.0, 1.3)
			_ooh()
		"scorched":
			if who != null:
				play_at("sizzle", who.pos, 0.0)
		# The Bulwark (#387), sounds the game has: the ward going up (the smite's bell, high and soft, and the pull's hum),
		# a puck off it (the post's ring, high); a puck dying on his big body (the
		# owner: "a sound effect when the puck hits him that shows it he absorbed the impact": a deep, soft thud, the
		# boards' boom pitched right down, and the receive's tap muffled under it).
		"ward":
			if who != null:
				play_at("smite", who.pos, -9.0, 1.6)
				play_at("magic_pull", who.pos, -6.0, 1.1)
		"ward_hit":
			play_at("post", at, -2.0, 1.45)
		# His blizzard (#476): a howl of wind for as long as it blows; a skater caught in it: ice creeping over the skates.
		"storm":
			if who != null:
				play_at("blizzard", who.pos, 0.0)
		"chilled":
			if who != null:
				play_at("ice_rise", who.pos, -9.0, 1.5)
		"absorb":
			play_at("boards", at, -1.0, 0.45)
			play_at("receive", at, -6.0, 0.6)
		# The Riftweaver (#389), sounds the game has: a blink is the pull's whoosh, quick and high, where he was, and a
		# soft crack of breaking ice where he comes out.
		"blink":
			play_at("magic_pull", e.get("from", at), -3.0, 1.7)
			play_at("ice_shatter", at, -8.0, 1.5)
		# The slingshot (#460), sounds the game has: the pull's hum as the puck starts to swing round him, a second one higher
		# just after (it rises), and as it leaves the snap of a bowstring, higher the harder it was thrown.
		"warp":
			play_at("magic_pull", at, -2.0, 0.9)
			_after(0.09, "magic_pull", distance_db(at) - 4.0, 1.35)
		"sling":
			var tw := clampf(absf(float(e.get("turn", 0.0))) / 0.9, 0.0, 1.0)
			play_at("bowstring", at, lerpf(-5.0, 1.0, tw), lerpf(1.2, 1.5, tw))
			play_at("magic_pull", at, lerpf(-9.0, -3.0, tw), 1.9)
		# The Bard (#388), a sound the game has: the Ranger's bowstring three times at once, a root, its fifth and its
		# octave, a power chord on a lute's strings.
		"chord":
			for p in [0.75, 1.125, 1.5]:
				play_at("bowstring", at, -3.0, p)
		# Pinned to the boards (#76): the check's crack came with its check event; the boards take the body, a deep thud.
		"pin":
			play_at("boards", at, 2.0, 0.7)
		# The stick check's blade on a loose puck (#77): the steal's clack, lighter (a carrier's puck: the steal event's).
		"stick_hit":
			if int(e.get("from", -1)) < 0:
				play_at("steal", at, -3.0, 1.15)
		# The barbarian's rebuff (#168): a light thud, the body check's crack low and soft.
		"rebuff":
			var tr := int(e.get("target", -1))
			play_at("check", m.skaters[tr].pos if tr >= 0 and tr < m.skaters.size() else at, -9.0, 0.75)
		# His blast (#160): charging it hums up (the magic pull's shimmer, low); the shot bursting through a defender is the
		# check's crack and the boards' boom, deep (a burst adds its own thud, gasp and cheer; a floored heavy thuds down).
		"blast_arm":
			if who != null:
				play_at("magic_pull", who.pos, -3.0, 0.6)
		"blast_hit":
			play_at("check", at, 3.0, 0.6)
			play_at("boards", at, 2.0, 0.55)
			if String(e.get("tier", "")) == "down":
				play_at("knockdown", at, 0.0, 0.9)
		# A body check that explodes its target (#75): the check's own crack and thud came with its check event; on top
		# a second, deeper thud, the crowd's gasp and a cheer (sounds the game has).
		"burst":
			play_at("knockdown", at, 3.0, 0.7)
			_ooh()
			_after(0.3, "cheer", -1.0, randf_range(1.0, 1.06))


# --- read off the sim every tick ---

## After every match tick (Game._play_tick, once its events went through event()): the moves without an event of their
## own, from each skater's state (a deke, a check lunge, a stick check; the spin-o-rama, the A poke, the dash and the
## power stride went with the Dash, #86), and the faceoff count.
func tick(_dt: float) -> void:
	if game == null or game.m == null:
		return
	var m: Match = game.m
	if m.puck.holder < 0:
		_loose_v = m.puck.vel.length()   # (#484)
	if m != _m:
		_m = m
		_shot_t = -99.0
		_was_state = []
		_was_swing_t = []
		_cd_was = {}
		_was_fly = {}
		_pass_by = -1
		for s in m.skaters:
			_was_state.append(s.state)
			_was_swing_t.append(-1.0)
		_count = -1
	for s in m.skaters:
		var was := int(_was_state[s.id])
		if s.state != was:
			match s.state:
				Skater.State.DEKE:
					play_at("deke", s.pos, 0.0, 1.05 * _pitch(s))
				Skater.State.CHECK:
					play_at("deke", s.pos, -4.0, 0.78 * _pitch(s))
				Skater.State.STICK:
					play_at("deke", s.pos, -6.0, 1.3)
		# the bat swing's whoosh (#63): as the stick starts round, big and low
		if s.state == Skater.State.SWING and s.state_t >= Match.SWING_WINDUP and _was_swing_t[s.id] < Match.SWING_WINDUP:
			play_at("deke", s.pos, 3.0, 0.7 * _pitch(s))
		# #445: thrown by a hit and down on the ice: the knockdown's thud, by how hard he was thrown
		var fly := s.flying()
		if bool(_was_fly.get(s.id, false)) and not fly and s.state == Skater.State.DOWN:
			play_at("knockdown", s.pos, lerpf(-2.0, 3.0, s.hit_force), _pitch(s) * lerpf(1.0, 0.82, s.hit_force))
			play_at("stop", s.pos, lerpf(-14.0, -7.0, s.hit_force), 0.7)   # (and the slide)
		_was_fly[s.id] = fly
		_was_swing_t[s.id] = s.state_t if s.state == Skater.State.SWING else -1.0
		# #394: a person's Y off its cooldown (a class with an ability only): the "ready" chime
		if _own(s.id):
			if s.ability_cd <= 0.0 and float(_cd_was.get(s.id, 0.0)) > 0.0 and (s.ability() != "" or s.puck_ability() != ""):
				cue("ready", s.id)
			_cd_was[s.id] = s.ability_cd
		_was_state[s.id] = s.state
	if m.phase == Match.Phase.FACEOFF and m.faceoff_t > 0.0:
		var n := ceili(m.faceoff_t)
		if n != _count:
			_count = n
			play("ui_move", -2.0, 0.85)
	else:
		_count = -1


## A recorded match jumped (#349): how everyone stands now is not news.
func jumped() -> void:
	_m = null


## Heavier skaters sound lower.
static func _pitch(s: Skater) -> float:
	return float(PITCH.get(Skater.weight_of(s.role), 1.0))   # by weight (#115)
