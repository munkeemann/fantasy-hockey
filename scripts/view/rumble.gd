class_name Rumble
extends Node
## Controller rumble (#394, the owner: "Yes, definitely add rumble and more sounds for in-game clarity"). Game adds one
## Rumble node and hands it every sim event, as it does Audio (Game._after_tick, and a client's late events); never a
## replay's. A pattern goes only to the pad of the person whose skater it is about: Game.players are this PC's own people
## (online the other PCs' people are "net..." devices and never in it), and only a "padN" device rumbles (the keyboard,
## bots and other people's pads never do). Input.start_joy_vibration works on Xbox pads and the Steam Deck alike.
##
## Short and subtle by design: every pattern is under half a second, most under a fifth. "weak" is the small fast motor
## (a crisp buzz), "strong" the big slow one (a thud). A PERFECT release is the one with a second tick ("again": the same
## pulse that many seconds later). A pattern running on a pad isn't cut off by a smaller one (PATTERNS "rank").
##
## Settings "rumble" 1-3 (RUMBLE_NAMES Off / Light / Full, Full by default): Light halves every pattern, Off sends none.
## Headless runs count (plays, sent) but never call Input; tools/sound_check.gd checks the mapping.

## name -> weak, strong (0..1 at Full), secs, rank (a bigger one isn't cut off by a smaller), again (s: a second tick).
const PATTERNS := {
	"hit_taken": {"weak": 0.25, "strong": 0.55, "secs": 0.16, "rank": 3},      # a check that keeps you up
	"knocked_down": {"weak": 0.35, "strong": 0.85, "secs": 0.28, "rank": 4},   # floored, pinned, staggered hard
	"killed": {"weak": 0.5, "strong": 1.0, "secs": 0.42, "rank": 5},           # your head off, exploded
	"hit_landed": {"weak": 0.45, "strong": 0.2, "secs": 0.08, "rank": 2},      # your check (or arrow, smite) lands
	"kill_landed": {"weak": 0.55, "strong": 0.4, "secs": 0.14, "rank": 3},     # you took a head off, burst someone
	"shot": {"weak": 0.4, "strong": 0.25, "secs": 0.09, "rank": 2},            # scaled by the shot's power (40-100%)
	"perfect": {"weak": 0.7, "strong": 0.0, "secs": 0.05, "rank": 3, "again": 0.09},   # PERFECT / GREAT: a double tick
	"one_timer": {"weak": 0.55, "strong": 0.4, "secs": 0.11, "rank": 3},       # a one-timer (or a tip) connects
	"receive": {"weak": 0.18, "strong": 0.0, "secs": 0.05, "rank": 1},         # the puck onto your blade
	"goal": {"weak": 0.4, "strong": 0.6, "secs": 0.35, "rank": 4, "again": 0.45},   # you scored: two swells
	"goal_team": {"weak": 0.25, "strong": 0.35, "secs": 0.25, "rank": 3},      # your team scored
	"post": {"weak": 0.65, "strong": 0.15, "secs": 0.12, "rank": 3},           # your shot rings off the post or the bar (#572)
	"saved": {"weak": 0.0, "strong": 0.35, "secs": 0.12, "rank": 2},           # the goalie stopped your shot: a dull thud
	"save_made": {"weak": 0.2, "strong": 0.4, "secs": 0.1, "rank": 2},         # you in goal stopped one
	"frozen": {"weak": 0.3, "strong": 0.5, "secs": 0.3, "rank": 3},            # rooted, or your puck frozen off you
	"puck_lost": {"weak": 0.3, "strong": 0.2, "secs": 0.12, "rank": 2},        # stolen, knocked loose
	"scorched": {"weak": 0.45, "strong": 0.15, "secs": 0.2, "rank": 2},        # your skates on a Dragon-Knight's fire (#456)
	"chilled": {"weak": 0.35, "strong": 0.1, "secs": 0.3, "rank": 2},          # caught in a Bulwark's blizzard (#476)
}
## Sim event kind -> the patterns it can start (sound_check: each is a real event, each pattern is on one).
const EVENTS := {
	"check": ["hit_taken", "knocked_down", "hit_landed"], "rebuff": ["hit_taken"],
	"head_off": ["killed", "kill_landed"], "burst": ["killed", "kill_landed"],
	"arrow_hit": ["killed", "knocked_down", "hit_taken", "hit_landed"],
	"smite_hit": ["killed", "knocked_down", "hit_taken", "hit_landed"],
	"blast_hit": ["killed", "knocked_down", "hit_taken", "hit_landed"],
	"shot": ["shot", "perfect", "one_timer"], "tip": ["one_timer"], "receive": ["receive"],
	"goal": ["goal", "goal_team"], "save": ["saved", "save_made"], "post": ["post"],
	"roots": ["frozen"], "freeze": ["frozen"], "steal": ["puck_lost"],
	"scorched": ["scorched"], "breath_hit": ["hit_taken"], "chilled": ["chilled"],
}
const RUMBLE_NAMES := ["Off", "Light", "Full"]   # Settings "rumble" 1-3
const LEVELS := [0.0, 0.5, 1.0]

var game: Node                     # scripts/game.gd
var plays := {}                    # pattern -> how many times it went to a pad (tools)
var sent: Array = []               # [pad, pattern, weak, strong, secs] for every pulse sent (tools; the last 64)
var _clock := 0.0
var _later: Array = []             # [time, pad, pattern]: second ticks waiting
var _busy := {}                    # pad -> [until (_clock), rank]
var _shooter := -1                 # the last shot's skater (a save of it rumbles them)
var _live := -1                    # ... while nobody has had the puck since: the post it hits rumbles them (#572)


## Settings "rumble" as a strength: 0 (Off), 0.5 (Light), 1 (Full).
static func level() -> float:
	return float(LEVELS[clampi(int(Settings.val("rumble")) - 1, 0, LEVELS.size() - 1)])


## The joypad this PC's person on skater id plays with, or -1 (a bot, the keyboard, another PC's person).
func pad_of(id: int) -> int:
	if game == null or id < 0:
		return -1
	for p in game.players:
		if int(p.id) == id:
			var dev := String(p.device)
			return int(dev.substr(3)) if dev.begins_with("pad") else -1
	return -1


## Pattern name to skater id's pad (if it has one of this PC's), scaled (0..1).
func buzz(id: int, name: String, scale: float = 1.0) -> void:
	var pad := pad_of(id)
	if pad < 0 or not PATTERNS.has(name):
		return
	_send(pad, name, scale)
	var again := float(PATTERNS[name].get("again", 0.0))
	if again > 0.0:
		_later.append([_clock + again, pad, name, scale])


func _send(pad: int, name: String, scale: float) -> void:
	var lv := level()
	if lv <= 0.0:
		return
	var p: Dictionary = PATTERNS[name]
	var busy: Array = _busy.get(pad, [-1.0, 0])
	if _clock < float(busy[0]) and int(busy[1]) > int(p.rank):
		return   # a bigger one is still running
	var k := clampf(scale, 0.0, 1.0) * lv
	var weak := clampf(float(p.weak) * k, 0.0, 1.0)
	var strong := clampf(float(p.strong) * k, 0.0, 1.0)
	_busy[pad] = [_clock + float(p.secs), int(p.rank)]
	plays[name] = int(plays.get(name, 0)) + 1
	sent.append([pad, name, weak, strong, float(p.secs)])
	if sent.size() > 64:
		sent.pop_front()
	if DisplayServer.get_name() != "headless":
		Input.start_joy_vibration(pad, weak, strong, float(p.secs))


func _process(dt: float) -> void:
	_clock += dt
	while not _later.is_empty() and float(_later[0][0]) <= _clock:
		var it: Array = _later.pop_front()
		_send(int(it[1]), String(it[2]), float(it[3]))


## Everything stops (a match left, the game paused or quit).
func stop_all() -> void:
	_later.clear()
	_busy.clear()
	if DisplayServer.get_name() == "headless":
		return
	for p in Input.get_connected_joypads():
		Input.stop_joy_vibration(p)


func _exit_tree() -> void:
	stop_all()


## A hit's tier on its target: killed, floored or rocked.
static func _tier(t: String) -> String:
	if t in ["explode", "head"]:
		return "killed"
	if t in ["down", "pin"]:
		return "knocked_down"
	return "hit_taken"


## One sim event (Game hands over every one, as to Audio).
func event(e: Dictionary) -> void:
	if game == null or game.m == null or game.players.is_empty():
		return
	var m: Match = game.m
	var who := int(e.get("who", -1))
	var target := int(e.get("target", -1))
	if String(e.get("kind", "")) in ["pass", "receive", "steal", "save", "goal", "freeze", "draw_go", "stick_hit", "flurry_hit", "ward_hit", "absorb"] \
			or (String(e.get("kind", "")) == "block" and not bool(e.get("body", false))):      # (a glance off a body is still his)
		_live = -1
	match String(e.get("kind", "")):
		"check":
			# #445: by how hard it was: a graze a light tap, one just short of a kill all of it, and again as he lands
			var force := clampf(float(e.get("force", Match.KNOCKDOWN)) / Match.KNOCKDOWN, 0.0, 1.0)
			var throw := float(e.get("throw", 0.0))
			if bool(e.get("down", false)) or String(e.get("tier", "")) == "pin":
				buzz(target, "knocked_down", lerpf(0.8, 1.0, throw))
			else:
				buzz(target, "hit_taken", lerpf(0.5, 1.0, force))
			if float(e.get("air", 0.0)) > 0.0 and pad_of(target) >= 0:
				_later.append([_clock + float(e.air), pad_of(target), "knocked_down", lerpf(0.5, 0.9, throw)])
				_later.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))   # (taken from the front)
			if throw >= 0.6:
				buzz(who, "kill_landed", 0.9)
			else:
				buzz(who, "hit_landed", lerpf(0.6, 1.0, force))
		"rebuff":
			buzz(target, "hit_taken")
		"head_off", "burst":
			buzz(target, "killed")
			buzz(who, "kill_landed")
		"arrow_hit", "smite_hit", "blast_hit":
			var tier := _tier(String(e.get("tier", "")))
			buzz(target, tier)
			buzz(who, "kill_landed" if tier == "killed" else "hit_landed", 0.8)
		"shot":
			_shooter = who
			_live = who
			if bool(e.get("perfect", false)):
				buzz(who, "perfect")
			elif bool(e.get("one_timer", false)):
				buzz(who, "one_timer")
			else:
				buzz(who, "shot", lerpf(0.4, 1.0, clampf(float(e.get("power", 0.5)), 0.0, 1.0)))
		"tip":
			buzz(who, "one_timer")
		"receive":
			buzz(who, "receive")
		"goal":
			var team := int(e.get("team", -1))
			for p in game.players:
				var id := int(p.id)
				if id == who:
					buzz(id, "goal")
				elif id >= 0 and id < m.skaters.size() and m.skaters[id].team == team:
					buzz(id, "goal_team")
		"save":
			buzz(who, "save_made")
			if _shooter >= 0 and _shooter < m.skaters.size() and who >= 0 and who < m.skaters.size() \
					and m.skaters[_shooter].team != m.skaters[who].team:
				buzz(_shooter, "saved")
			_shooter = -1
		"post":
			buzz(_live, "post", lerpf(0.5, 1.0, clampf(float(e.get("speed", 0.0)) / 25.0, 0.0, 1.0)))
		"roots":
			for h in e.get("held", []):
				buzz(int(h), "frozen")
		"freeze":
			if who >= 0 and who < m.skaters.size() and not m.skaters[who].is_goalie():
				buzz(int(e.get("from", -1)), "frozen")   # the Sorcerer's freeze took the puck off you (a goalie's: nothing)
		"steal":
			buzz(int(e.get("from", -1)), "puck_lost")
		"scorched":
			buzz(who, "scorched")
		"breath_hit":
			buzz(int(e.get("target", -1)), "hit_taken")   # (#508: staggered, as by a light check)
		"chilled":
			buzz(who, "chilled")


## Settings' Rumble row stepped: the "hit_taken" pulse at the new strength on that device, if it is a pad.
func sample(dev: String) -> void:
	if not dev.begins_with("pad"):
		return
	_send(int(dev.substr(3)), "hit_taken", 1.0)
