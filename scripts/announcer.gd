class_name Announcer
extends Node
## The announcer (#428, the owner: "let's add a few announcers. make sure each game has the same "announcer pack" with
## the same voices. One will sound like medieval english, one will sound like Elvish and be unintelligible. Make them
## simple, for example "Passes to the Orc", or "The Ranger shoots, scores!"").
##
## Play-by-play from the match's own events, in packs (PACKS): each pack is one voice saying the same pieces, and a call
## is a few pieces strung together ("who_ranger" + "shoots", then "scores"). A match plays one pack all the way through:
## Game.announcer_pack, picked as the match is made (Settings "announcer": English, Elvish, Random each match, Off);
## online the host picks and START carries it, so every PC hears the same pack. A PC set to Off hears nothing; the host
## still sends a pack (with its own Off: English) so its guests hear theirs.
##
## What each pack says is assets/audio/announcer/announcer.json (tools/make_voices.py --lines=announcer writes it from
## tools/announcer_lines.json): per pack and per piece a take. A pack, or a piece, that isn't there keeps quiet: a call
## missing any of its pieces is let go whole, so nothing is ever half said, and with no files at all the announcer is
## silent and holds nobody up.
##
## Restraint, as the skaters' voices (scripts/voices.gd): one call at a time and never over a skater's line. Every call
## has a priority and a chance (CALLS); a goal and the end always come, a pass seldom, and only after a rest since the
## last call (REST). A call that can't start at once (the announcer or a skater still talking) waits its turn up to its
## WAIT, then is dropped. A goal or the end cuts a skater's smaller line short and may run over the goal's replay. The skaters wait for the announcer too (Voices asks talking()), so the two never overlap:
## "The Ranger shoots... scores!" then the Ranger's own roar. Nothing starts in a goal's replay or the pause.
## Plays on the Voices bus (Settings' Voices volume), not placed on the ice.

const DIR := "res://assets/audio/announcer/"
const PACKS := ["english", "elvish"]
## Settings "announcer" 1-4 (Settings.ANNOUNCER_NAMES): 1 English, 2 Elvish, 3 a random pack each match, 4 Off.
const RANDOM := 3
const OFF := 4

## call -> prio (6 the end ... 1 a pass), chance when it may, wait: s it may wait its turn.
const CALLS := {
	"over": {"prio": 6, "chance": 1.0, "wait": 6.0},
	"goal": {"prio": 5, "chance": 1.0, "wait": 6.0},
	"start": {"prio": 4, "chance": 1.0, "wait": 2.0},
	"overtime": {"prio": 4, "chance": 1.0, "wait": 3.0},
	"last_minute": {"prio": 4, "chance": 1.0, "wait": 3.0},
	"shot": {"prio": 3, "chance": 0.45, "wait": 0.3},
	"save": {"prio": 3, "chance": 0.5, "wait": 0.6},
	"post": {"prio": 3, "chance": 1.0, "wait": 0.6},
	"big_hit": {"prio": 3, "chance": 0.6, "wait": 0.6},
	"draw": {"prio": 2, "chance": 0.35, "wait": 0.5},
	"steal": {"prio": 2, "chance": 0.3, "wait": 0.4},
	"block": {"prio": 2, "chance": 0.35, "wait": 0.4},
	"deke": {"prio": 2, "chance": 0.2, "wait": 0.3},
	"pass": {"prio": 1, "chance": 0.3, "wait": 0.3},
}
const REST := {1: 5.0, 2: 3.0, 3: 1.0}   # s since the announcer's last call ended, by priority (4 and up: none)
const DB := -2.0               # on top of the file's level: a touch under the skaters' shouts
const GAP := 0.06              # s between two pieces of one call
const GOAL_AT := 0.25          # s after the goal: just after the horn's first blast
const OVER_AT := 0.8           # s after the end horn
## "What a save!" only for a real one (#484: at 26 m/s and up it was nearly every save): two of these three (great_save).
const GREAT_SPEED := 36.0      # m/s: a hard shot (a perfect one-timer, a full slap; most shots leave at 28 to 33)
const GREAT_CLOSE := 5.0       # m from the net, from a shot under GREAT_SINCE s ago
const GREAT_SINCE := 1.0
const SAVE_SPEED := 16.0       # m/s: slower saves say nothing
const SHOT_SCORES := 3.0       # s: a goal this soon after its scorer's shot was called is just "... scores!"
const SHOT_FRESH := 1.5        # s: a block is one of a shot when the other team shot this lately
const LAST_MINUTE := 60.0      # s left on the clock

## Who, by class (Skater.role): its piece. The hidden plain classes (medium, light) go by their body only.
const CLASS_PIECE := {"heavy": "who_barbarian", "ranger": "who_ranger", "paladin": "who_paladin",
		"sorcerer": "who_sorcerer", "druid": "who_druid", "rogue": "who_rogue", "cleric": "who_cleric", "monk": "who_monk",
		"dragon": "who_dragon", "bulwark": "who_bulwark", "riftweaver": "who_riftweaver", "bard": "who_bard",
		"goalie": "who_keeper"}
## ... and by body (the skin worn, else the look; UiText.FACTIONS' names): the race, where there is one to say. Humans
## the dragonborn and the frog man (#468) go by their class.
const BODY_PIECE := {"realm_ranger": "who_elf", "realm_druid": "who_elf", "realm_sorcerer": "who_gnome",
		"realm_cleric": "who_halfling", "realm_rogue": "who_halfling", "realm_bard": "who_halfling",
		"greenskins_heavy": "who_orc", "greenskins_paladin": "who_orc", "greenskins_monk": "who_orc",
		"greenskins_ranger": "who_orc", "greenskins_bulwark": "who_goblin",
		"greenskins_medium": "who_orc", "greenskins_sorcerer": "who_goblin", "greenskins_cleric": "who_goblin",
		"greenskins_rogue": "who_goblin", "greenskins_rogue_lass": "who_goblin", "greenskins_riftweaver": "who_goblin",
		"greenskins_bard": "who_goblin", "greenskins_light": "who_goblin", "greenskins_goalie": "who_troll"}
const BODY_SHARE := 0.4        # how often a skater with a race is called by it ("the Orc") instead of its class
const TEAM_PIECE := {"realm": "team_realm", "greenskins": "team_greenskins"}
## Every piece of every pack (tools/announcer_lines.json "events" in the same order; sound_check holds them together).
const PHRASES := ["start", "wins_draw", "passes_to", "shoots", "scores", "goal", "hat_trick", "saved", "big_save",
		"post", "big_hit", "steals", "blocked", "dekes", "last_minute", "overtime", "over", "wins"]

## The sim events the announcer listens for (sound_check: each one the sim sends).
const HEARS := ["faceoff", "draw", "pass", "shot", "goal", "save", "post", "check", "burst", "head_off", "steal",
		"block", "deke_beat", "over"]

signal called(call: String, pieces: Array, heard: bool)   # (tools count these; heard: every piece had a file)

var audio: Node                # scripts/audio.gd
var player: AudioStreamPlayer
var packs := {}                # pack -> piece -> file (announcer.json)
var rng := RandomNumberGenerator.new()   # its own: no other random numbers move
var pack := ""                 # the pack of the match on now ("" none: practice, Off, no match)
var fake_len := 0.0            # tools: a missing piece counts as this long (0: a call with one missing is let go)
var _clock := 0.0
var _until := -99.0            # _clock when the call now being said ends
var _prio := 0
var _seq: Array = []           # [start time, stream] of the pieces still to start in the call now
var _queue: Array = []         # [start at, deadline, call, pieces]: waiting their turn
var _streams := {}             # file -> AudioStream
var _m: Object = null          # the match all that belongs to
var _started := false          # this match's opening call made
var _was_ot := false
var _was_last := false
var _shot_t := -99.0           # _clock of the last shot, whose, and whether it was called
var _shot_who := -1
var _shot_team := -1
var _shot_called := false
var _shot_from := 99.0         # m from the net it was taken at


func _ready() -> void:
	rng.randomize()
	player = AudioStreamPlayer.new()
	player.bus = &"Voices"
	add_child(player)
	var path := DIR + "announcer.json"
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if d is Dictionary:
		for v in (d as Dictionary).get("voices", []):
			var pieces := {}
			for row in v.lines:
				if not (row.takes as Array).is_empty():
					pieces[String(row.event)] = String(row.takes[0].file)
			packs[String(v.id)] = pieces


## The pack a new match plays by: Settings "announcer" (1 English, 2 Elvish, 3 Random, 4 Off). With Off the host still
## names one (English), for its guests. rng: the caller's (never the match's).
static func pick(setting: int, r: RandomNumberGenerator) -> String:
	if setting == RANDOM:
		return PACKS[r.randi() % PACKS.size()]
	if setting >= 1 and setting <= PACKS.size():
		return PACKS[setting - 1]
	return PACKS[0]


## A pack name from outside (START): one of PACKS, else "".
static func clean(p: Variant) -> String:
	return String(p) if String(p) in PACKS else ""


## Whether the announcer is saying something right now (Voices waits while it is). Only a call heard: a call let go for
## missing files holds nobody up.
func talking() -> bool:
	return _clock < _until


## Nothing said, nothing waiting.
func hush() -> void:
	_queue.clear()
	_seq.clear()
	player.stop()
	player.stream = null
	_until = -99.0
	_prio = 0


func _match() -> Match:
	return audio.game.m if audio.game != null else null


func _begin(m: Match) -> void:
	_m = m
	hush()
	_started = false
	_was_ot = m.overtime
	_was_last = m.clock <= LAST_MINUTE
	_shot_t = -99.0
	_shot_who = -1
	pack = ""
	if audio.game != null:
		pack = clean(audio.game.get("announcer_pack"))
	for p in packs.get(pack, {}):
		_stream(String(packs[pack][p]))


func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		_streams[file] = audio._load(DIR + file, "announcer " + file)
	return _streams[file]


## Whether this PC hears the announcer at all: a pack for the match, and the setting not Off.
func on() -> bool:
	return pack != "" and int(Settings.val("announcer")) != OFF


## Every frame (Audio._process): the call's next piece, the clock's moments, and whatever waited its turn.
func step(dt: float) -> void:
	var m := _match()
	if m == null:
		if _m != null:
			_m = null
			hush()
		return
	if m != _m:
		_begin(m)
	_clock += dt
	_pieces()
	if not on():
		if not _queue.is_empty() or talking():
			hush()
		return
	if m.phase == Match.Phase.PLAY and not m.practice:
		if m.overtime and not _was_ot:
			_ask("overtime", ["overtime"])
		elif not m.overtime and m.clock <= LAST_MINUTE and not _was_last and m.clock > 0.0:
			_ask("last_minute", ["last_minute"])
		_was_ot = m.overtime
		_was_last = m.clock <= LAST_MINUTE
	_queue = _queue.filter(func(q: Array) -> bool: return _clock <= float(q[1]))
	if _queue.is_empty() or talking() or audio._mode() == "PAUSE":
		return
	var best := -1
	for i in _queue.size():
		if _clock >= float(_queue[i][0]) and (best < 0 or int(CALLS[_queue[i][2]].prio) > int(CALLS[_queue[best][2]].prio)):
			best = i
	if best < 0:
		return
	var big := int(CALLS[_queue[best][2]].prio) >= 5
	if bool(audio.replay_quiet) and not big:
		return   # (a goal's own call may run over its replay)
	var vo: Voices = audio.voices
	if vo != null and vo.speaking >= 0:
		if not big or vo._prio >= 5:
			return   # a skater is talking: wait for them
		vo.player.stop()   # a goal or the end cuts a skater's smaller line off (as a scorer's own line would)
		vo.speaking = -1
		vo._until = vo._clock
	if best >= 0:
		var q: Array = _queue[best]
		_queue.remove_at(best)
		_say(String(q[2]), q[3])


## One sim event (Audio.event).
func event(e: Dictionary) -> void:
	var m := _match()
	if m == null:
		return
	if m != _m:
		_begin(m)
	if not on() or m.practice:
		return
	var kind := String(e.get("kind", ""))
	var who := _skater(m, int(e.get("who", -1)))
	match kind:
		"faceoff":
			if not _started:
				_started = true
				_ask("start", ["start"])
		"draw":
			if who != null:
				_try("draw", [_name(who), "wins_draw"])
		"pass":
			var to := _skater(m, int(e.get("to", -1)))
			if to != null and who != null and to.team == who.team:
				_try("pass", ["passes_to", _name(to)])
		"shot":
			_shot_t = _clock
			_shot_who = who.id if who != null else -1
			_shot_team = who.team if who != null else -1
			_shot_from = who.pos.distance_to(Rink.target_goal(who.team)) if who != null else 99.0
			_shot_called = who != null and _try("shot", [_name(who), "shoots"])
		"goal":
			_goal(m, int(e.get("team", 0)), who, int(e.get("n", 0)))
		"save":
			var sp := float(e.get("speed", 0.0))
			if sp >= SAVE_SPEED:
				_try("save", ["big_save" if great_save(e, _shot_from, _clock - _shot_t) else "saved"])
		"post":
			if float(e.get("speed", 0.0)) >= 6.0 and m.phase == Match.Phase.PLAY:
				_try("post", ["post"])
		"check":
			if String(e.get("tier", "")) == "down":
				_try("big_hit", ["big_hit"])
		"burst", "head_off":
			_try("big_hit", ["big_hit"])
		"steal":
			if who != null and String(e.get("by", "")) != "hit":
				_try("steal", [_name(who), "steals"])
		"block":
			if who != null and _shot_team == 1 - who.team and _clock - _shot_t < SHOT_FRESH:
				_try("block", ["blocked"])
		"deke_beat":
			if who != null:
				_try("deke", [_name(who), "dekes"])
		"over":
			_over(m, int(e.get("winner", -1)))


## Whether a save is one to shout about: two of a hard shot, one from close in, and a glove, a blocker or a pad got there
## by a move the goalie had started (not the shot hitting it where it stood).
static func great_save(e: Dictionary, from: float, since: float) -> bool:
	var hard := float(e.get("speed", 0.0)) >= GREAT_SPEED
	var close := from <= GREAT_CLOSE and since < GREAT_SINCE
	var moved := String(e.get("part", "torso")) != "torso" and String(e.get("move", "none")) != "none" and not bool(e.get("reflex", true))
	return int(hard) + int(close) + int(moved) >= 2


static func _skater(m: Match, id: int) -> Skater:
	return m.skaters[id] if id >= 0 and id < m.skaters.size() else null


## A skater's name piece: its race now and then ("the Orc"), else its class ("the Ranger"); "" for one with neither.
func _name(s: Skater) -> String:
	var body := String(BODY_PIECE.get(s.skin if s.skin != "" else s.look, ""))
	var cls := String(CLASS_PIECE.get(s.role, ""))
	if body != "" and (cls == "" or rng.randf() < BODY_SHARE):
		return body
	return cls


## A goal: "... scores!" right after its scorer's shot was called, else "the Ranger scores!", or "Goal!" for an own
## goal; a third goal adds the hat trick. Whatever small call waited is dropped.
func _goal(m: Match, team: int, scorer: Skater, n: int) -> void:
	_queue = _queue.filter(func(q: Array) -> bool: return int(CALLS[q[2]].prio) >= 4)
	var pieces := ["goal"]
	if scorer != null and scorer.team == team:
		var nm := _name(scorer)
		if _shot_called and _shot_who == scorer.id and _clock - _shot_t < SHOT_SCORES:
			pieces = ["scores"]
		elif nm != "":
			pieces = [nm, "scores"]
		if n == 3:
			pieces.append("hat_trick")
	_ask("goal", pieces, GOAL_AT)


## The end: "The match is ended! The Realm wins the day!" (only the first half when both sides are one faction).
func _over(m: Match, winner: int) -> void:
	_queue.clear()
	var pieces := ["over"]
	var f: Array = m.factions
	if winner >= 0 and winner < f.size() and f.size() == 2 and f[0] != f[1] and TEAM_PIECE.has(f[winner]):
		pieces += [TEAM_PIECE[f[winner]], "wins"]
	_ask("over", pieces, OVER_AT)


## A call that must come (start, goal, the clock, the end): queued for its turn.
func _ask(call: String, pieces: Array, after: float = 0.0) -> void:
	if pieces.has(""):
		return
	_queue.append([_clock + after, _clock + after + float(CALLS[call].wait), call, pieces])


## A call in play: queued if its chance comes up and the announcer has rested; true when it was.
func _try(call: String, pieces: Array) -> bool:
	if pieces.has("") or bool(audio.replay_quiet):
		return false
	var spec: Dictionary = CALLS[call]
	var p := int(spec.prio)
	if _clock - _until < float(REST.get(p, 0.0)):
		return false
	if talking() or not _queue.is_empty():
		return false
	if audio.voices != null and audio.voices.speaking >= 0:
		return false
	if rng.randf() >= float(spec.chance):
		return false
	_queue.append([_clock, _clock + float(spec.wait), call, pieces])
	return true


## Says a call: its pieces one after another. A piece without a file lets the whole call go (unless fake_len).
func _say(call: String, pieces: Array) -> void:
	var files: Dictionary = packs.get(pack, {})
	var streams := []
	var length := 0.0
	var heard := true
	for p in pieces:
		var st: AudioStream = _stream(String(files[p])) if files.has(p) else null
		if st == null:
			heard = false
			if fake_len <= 0.0:
				called.emit(call, pieces, false)
				return
		streams.append(st)
		length += (st.get_length() if st != null else fake_len) + GAP
	_seq.clear()
	var at := _clock
	for st in streams:
		if st != null:
			_seq.append([at, st])
		at += (st.get_length() if st != null else fake_len) + GAP
	_until = _clock + length
	_prio = int(CALLS[call].prio)
	called.emit(call, pieces, heard)
	_pieces()   # (the first piece starts now)


## Starts the call's next piece when its time has come.
func _pieces() -> void:
	if not _seq.is_empty() and _clock >= float(_seq[0][0]):
		var it: Array = _seq.pop_front()
		player.stop()
		player.stream = it[1]
		player.volume_db = DB
		if not bool(audio._silent):
			player.play()
