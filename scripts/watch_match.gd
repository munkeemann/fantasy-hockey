class_name WatchMatch
extends RefCounted
## A recorded match being watched (#349): where in it we are, how fast it goes, paused or not. Game writes each tick of it into its
## match (never stepped) and shows it as it shows any other: its camera, HUD, sounds and goal replays. MatchFile is the file,
## WatchBar the buttons along the bottom.

## Two perfect teams (tools/perfect_match.gd played it; docs/ceiling/play.md).
const PERFECT := "res://assets/matches/perfect_v_perfect.fbmatch"
const JUMP := 600              # ticks: back or on 10 s
const SPEEDS := [0.5, 1.0, 2.0]
const SPEED_NAMES := ["Half speed", "Normal speed", "Double speed"]

var path := ""
var file := MatchFile.new()
var at := 0                    # the tick shown
var paused := false
var pick := 1                  # of SPEEDS
var _gone := 0.0               # the share of the next tick that has passed


## "" when it can be watched, else why not, for the person.
func open(p: String) -> String:
	path = p
	return file.open(p)


## What Game builds the match from.
func setup() -> Dictionary:
	return {"lines": (file.head["lines"] as Array).duplicate(true), "people": {}, "difficulty": clampi(int(file.head.get("difficulty", 1)), 1, 4),
			"watch": self}


func factions() -> Array:
	return (file.head["factions"] as Array).duplicate()


func speed() -> float:
	return 0.0 if paused else float(SPEEDS[pick])


func at_end() -> bool:
	return at >= file.ticks - 1


## Ticks to show now, one physics tick on: none, one or two.
func due() -> int:
	_gone += speed()
	var n := floori(_gone)
	_gone -= n
	return n


## How far between the last two ticks shown to draw, `f` of a physics tick after the last one.
func between(f: float) -> float:
	if paused:
		return 1.0
	return clampf(_gone + f * 0.5, 0.0, 1.0) if pick == 0 else f


## Shows the next tick in `m`; its events, null at the end (or when the rest can't be read).
func next(m: Match) -> Variant:
	if at_end():
		return null
	at += 1
	return file.show(m, at)


## Jumps to tick `t`; nothing that happened on the way is heard.
func jump(m: Match, t: int) -> void:
	at = clampi(t, 0, file.ticks - 1)
	_gone = 0.0
	file.show(m, at)


func step_speed(dir: int, round_again := false) -> void:
	pick = (pick + dir) % SPEEDS.size() if round_again else clampi(pick + dir, 0, SPEEDS.size() - 1)


static func clock(t: int) -> String:
	return "%d:%02d" % [t / 3600, t / 60 % 60]
