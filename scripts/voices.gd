class_name Voices
extends Node
## The skaters' voices (#246): a short line or a grunt from the skater it happened to, off the match's own events. Audio
## makes one, hands it every sim event (event()) and steps it (step()); nothing here changes the sim, and online each PC
## picks its own lines from the events it gets, so nothing about them is sent.
##
## What there is to say is assets/audio/voices/voices.json (tools/make_voices.py writes it): per look ("realm_paladin")
## and per moment ("goal", "oof" ...) a few takes. A look that isn't in it keeps quiet.
##
## Restraint: one voice at a time in the whole rink, the announcer's included (#428: nobody starts while it talks, and
## it waits for them). Every moment has a priority and a chance (MOMENTS): a goal always
## speaks and cuts anybody off; a steal or a bump seldom does, and only when nobody spoke for a while (REST) and that
## skater hasn't for longer (OWN_REST). Small moments far from everyone watching are let go. Never the same take twice
## running. During a goal's replay nobody starts talking; whoever let the goal in has a word after it.

const DIR := "res://assets/audio/voices/"

## moment -> prio: 5 goals and the end, 4 a burst or a head off, 3 a fall or an ability, 2 and 1 the small ones;
## chance: how often it speaks when it may; db: on top of the file's level.
const MOMENTS := {
	"goal": {"prio": 5, "chance": 1.0, "db": 4.0},
	"mate": {"prio": 5, "chance": 1.0, "db": 4.0},
	"conceded": {"prio": 3, "chance": 0.45, "db": 1.0},
	"win": {"prio": 6, "chance": 1.0, "db": 4.0},
	"lose": {"prio": 6, "chance": 0.6, "db": 2.0},
	"big_hit": {"prio": 4, "chance": 0.9, "db": 2.0},   # a burst or a head off: says a "hit" line
	"hit": {"prio": 3, "chance": 0.35, "db": 1.0},
	"down": {"prio": 3, "chance": 0.6, "db": 1.0},
	"ability": {"prio": 3, "chance": 0.35, "db": 1.0},
	"puck": {"prio": 3, "chance": 0.5, "db": 1.0},
	"block": {"prio": 2, "chance": 0.5, "db": 0.0},
	"save": {"prio": 2, "chance": 0.3, "db": 0.0},
	"steal": {"prio": 2, "chance": 0.25, "db": 0.0},
	"oof": {"prio": 1, "chance": 0.25, "db": -1.0},
}
const REST := {1: 3.5, 2: 3.5, 3: 1.5, 4: 0.5}      # s since anybody's last line ended, by priority (5 and 6: none)
const OWN_REST := {1: 12.0, 2: 12.0, 3: 6.0, 4: 2.0}   # s since that skater's own last line began
const REACH := {1: 22.0, 2: 22.0, 3: 34.0}          # m from the nearest listener: further away they keep quiet
const OWN_BOOST := 1.3       # a person's own skater speaks up this much more often
const GOAL_AT := 0.6         # s after the goal: the horn's first blast, then the scorer
const MATE_SHARE := 0.15     # a teammate speaks in the scorer's place this often
const GOAL_AGAIN := 20.0     # s: the same scorer within this keeps quiet half the time (a drill's goal every few seconds)
const CONCEDED_AT := 3.0     # s after the goal (after the replay when there is one)
const OVER_AT := 1.4         # s after the end horn
const SHOT_FRESH := 1.5      # s: a block is one of a shot when the other team shot this lately
const SAVE_SPEED := 18.0     # m/s: slower saves say nothing

## The sim events that make somebody speak (sound_check: each is one the sim sends), and the ones that are just an
## ability used: without the puck, and with it.
const HEARS := ["goal", "over", "check", "burst", "head_off", "arrow_hit", "smite_hit", "blast_hit", "steal", "block", "save", "shot"]
const ABILITY := ["swing", "smite", "freeze", "roots_cast", "bow", "smoke_throw", "shield", "flurry"]
const PUCK_ABILITY := ["blast_arm", "holy_light", "mirrors", "penguin", "rocket_arm", "guide_arm", "wrap", "monk_burst"]

signal spoke(who: int, moment: String, file: String)   # (tools count these)

var audio: Node                # scripts/audio.gd
var player: AudioStreamPlayer
var cast := {}                 # look -> moment -> [file, ...] (voices.json)
var rng := RandomNumberGenerator.new()   # its own: no other random numbers move
var speaking := -1             # the skater talking now, -1 nobody
var _prio := 0                 # ... and how much it matters
var _until := -99.0            # _clock when the line ends
var _clock := 0.0
var _spoke_at := {}            # skater id -> _clock its last line began
var _last := {}                # "look moment" -> the file it said last
var _streams := {}             # file -> AudioStream
var _later: Array = []         # [time, skater id, moment]: waiting their turn (a goal's and the end's lines)
var _m: Object = null          # the match all that belongs to
var _shot_t := -99.0           # _clock of the last shot, and whose
var _shot_team := -1
var _goal_who := -1            # the last scorer who spoke, and when
var _goal_t := -99.0


func _ready() -> void:
	rng.randomize()
	player = AudioStreamPlayer.new()
	player.bus = &"Voices"
	add_child(player)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "voices.json")) if FileAccess.file_exists(DIR + "voices.json") else null
	if d is Dictionary:
		for v in (d as Dictionary).get("voices", []):
			var lines := {}
			for row in v.lines:
				var files := []
				for t in row.takes:
					files.append(String(t.file))
				lines[String(row.event)] = files
			cast[String(v.id)] = lines


## Whether a take may play: the owner's picks can switch one off (#247: the design page's Sounds part).
static func may_play(file: String) -> bool:
	return not SoundPicks.voice_off(file)


## A new match: everybody forgets the last one, and the voices on the ice are loaded.
func _begin(m: Match) -> void:
	_m = m
	hush()
	_spoke_at.clear()
	_shot_t = -99.0
	_goal_who = -1
	for s in m.skaters:
		for moment in cast.get(voice_of(s), {}):
			for f in cast[voice_of(s)][moment]:
				_stream(f)


## Nobody talks, nobody is waiting to.
func hush() -> void:
	_later.clear()
	player.stop()
	player.stream = null
	speaking = -1
	_until = -99.0


func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		_streams[file] = audio._load(DIR + file, file)
	return _streams[file]


func _match() -> Match:
	return audio.game.m if audio.game != null else null


## Every frame (Audio._process): ends the line that's over and starts the one whose turn has come.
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
	if speaking >= 0 and _clock >= _until:
		speaking = -1
	if _later.is_empty():
		return
	if bool(audio.replay_quiet) or audio._mode() == "PAUSE":
		for it in _later:
			it[0] = maxf(float(it[0]), _clock + 0.3)   # (after the replay, after the pause)
		return
	if _announcing():
		return   # (#428: the announcer's call first, then whoever waited)
	for it in _later:
		if _clock >= float(it[0]) and (speaking < 0 or int(MOMENTS[it[2]].prio) > _prio):
			_later.erase(it)
			_say(m.skaters[int(it[1])], String(it[2]))
			return


## One sim event (Audio.event).
func event(e: Dictionary) -> void:
	var m := _match()
	if m == null:
		return
	if m != _m:
		_begin(m)
	var kind := String(e.get("kind", ""))
	var who := _skater(m, int(e.get("who", -1)))
	var target := _skater(m, int(e.get("target", -1)))
	match kind:
		"goal":
			_goal(m, int(e.get("team", 0)), who)
		"over":
			_over(m, int(e.get("winner", -1)))
		"check":
			match String(e.get("tier", "")):
				"down":
					# the one who fell, or now and then the one who did it
					if not _try(target, "down"):
						_try(who, "hit")
				"pin", "back":
					if not _try(target, "oof"):
						_try(who, "hit", 0.4)
				"stumble":
					_try(target, "oof", 0.6)
		"burst", "head_off":
			_try(who, "big_hit")
		"arrow_hit", "smite_hit", "blast_hit":
			if String(e.get("tier", "")) == "down":
				_try(target, "down")
		"steal":
			if String(e.get("by", "")) != "hit":   # (a hit's steal: the hit spoke)
				_try(who, "steal")
		"shot":
			_shot_t = _clock
			_shot_team = who.team if who != null else -1
		"block":
			if who != null and _shot_team == 1 - who.team and _clock - _shot_t < SHOT_FRESH:
				_try(who, "block")
		"save":
			if float(e.get("speed", 0.0)) >= SAVE_SPEED:
				_try(who, "save")
		_:
			if kind in ABILITY:
				if who != null and not who.is_goalie():
					_try(who, "ability")
			elif kind in PUCK_ABILITY:
				_try(who, "puck")


static func _skater(m: Match, id: int) -> Skater:
	return m.skaters[id] if id >= 0 and id < m.skaters.size() else null


## A goal: the scorer (now and then a teammate, always one for an own goal or a scorer who can't), then perhaps a word
## from the side it went in on.
func _goal(m: Match, team: int, scorer: Skater) -> void:
	_later.clear()
	var says: Skater = scorer if _can(scorer, "goal") else null
	var mates := m.skaters.filter(func(s: Skater) -> bool: return s.team == team and s != scorer and _can(s, "mate"))
	if says != null and not mates.is_empty() and rng.randf() < MATE_SHARE:
		says = null
	if says != null:
		if not (says.id == _goal_who and _clock - _goal_t < GOAL_AGAIN and rng.randf() < 0.5):
			_later.append([_clock + GOAL_AT, says.id, "goal"])
			_goal_who = says.id
			_goal_t = _clock
	elif not mates.is_empty():
		_later.append([_clock + GOAL_AT, mates[rng.randi() % mates.size()].id, "mate"])
	var sorry := m.skaters.filter(func(s: Skater) -> bool: return s.team != team and _can(s, "conceded"))
	if not sorry.is_empty() and rng.randf() < float(MOMENTS.conceded.chance):
		_later.append([_clock + CONCEDED_AT, sorry[rng.randi() % sorry.size()].id, "conceded"])


## The end: one of the winners (a person's own skater first), then perhaps one of the losers.
func _over(m: Match, winner: int) -> void:
	_later.clear()
	if winner < 0:
		return
	for side in [[winner, "win", OVER_AT], [1 - winner, "lose", OVER_AT + 3.4]]:
		var who := m.skaters.filter(func(s: Skater) -> bool: return s.team == int(side[0]) and _can(s, side[1]))
		var own := who.filter(func(s: Skater) -> bool: return audio._own(s.id))
		if not own.is_empty():
			who = own
		if not who.is_empty() and rng.randf() < float(MOMENTS[side[1]].chance):
			_later.append([_clock + float(side[2]), who[rng.randi() % who.size()].id, side[1]])


## Whether the announcer (#428) is in the middle of a call: nobody starts over it.
func _announcing() -> bool:
	return audio.get("announcer") != null and (audio.announcer as Announcer).talking()


## Whether skater s has anything to say at that moment.
func _can(s: Skater, moment: String) -> bool:
	return s != null and not s.out_of_play() and not _takes(voice_of(s), moment).is_empty()


## Whose lines a skater speaks (#361): its skin's, when the cast has a body for that skin, else its look's.
func voice_of(s: Skater) -> String:
	return s.skin if s.skin != "" and cast.has(s.skin) else s.look


## The takes a look has for a moment, the ones switched off left out.
func _takes(look: String, moment: String) -> Array:
	var ev := "hit" if moment == "big_hit" else moment
	return (cast.get(look, {}) as Dictionary).get(ev, []).filter(func(f: String) -> bool: return may_play(f))


## A moment in play: speaks if it may (nobody talking, the rests, near enough) and its chance comes up. share: a
## smaller chance than the moment's own.
func _try(s: Skater, moment: String, share: float = 1.0) -> bool:
	if bool(audio.replay_quiet) or speaking >= 0 or _announcing() or not _can(s, moment):
		return false
	var spec: Dictionary = MOMENTS[moment]
	var p := int(spec.prio)
	if _clock - _until < float(REST.get(p, 0.0)) or _clock - float(_spoke_at.get(s.id, -99.0)) < float(OWN_REST.get(p, 0.0)):
		return false
	if audio.listener_distance(s.pos) > float(REACH.get(p, INF)):
		return false
	if rng.randf() >= float(spec.chance) * share * (OWN_BOOST if audio._own(s.id) else 1.0):
		return false
	_say(s, moment)
	return true


func _say(s: Skater, moment: String) -> void:
	var files := _takes(voice_of(s), moment)
	var key := voice_of(s) + " " + moment
	if files.size() > 1:
		files.erase(_last.get(key, ""))
	if files.is_empty():
		return
	var f: String = files[rng.randi() % files.size()]
	var st := _stream(f)
	if st == null:
		return
	_last[key] = f
	speaking = s.id
	_prio = int(MOMENTS[moment].prio)
	_until = _clock + st.get_length()
	_spoke_at[s.id] = _clock
	player.stop()
	player.stream = st
	player.volume_db = float(MOMENTS[moment].db) + audio.distance_db(s.pos) * (0.4 if _prio >= 4 else 0.8)   # (a shout carries)
	if not bool(audio._silent):
		player.play()
	spoke.emit(s.id, moment, f)
