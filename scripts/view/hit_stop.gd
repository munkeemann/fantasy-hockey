class_name HitStop
extends RefCounted
## The big hits land with weight (#485): the two bodies hang for FREEZE s where they met, then are back where the match has
## them within CATCH s. A hit that bursts someone or sends them flying (HARD) hangs all of it, an ordinary BIG HIT! about
## half (FREEZE_DOWN, #572). Only near a person on this PC, and only with the setting on ("Freeze on big hits").
##
## Nothing stops: the match goes on, and so do the puck, the cameras and the crosshairs. Just what the two skaters' views
## are given (at) lags, so the result, the aim and online play are the same with it and without.

const FREEZE := 0.065          # s
const FREEZE_DOWN := 0.035     # s: a check that just floors him ...
const CATCH := 0.11            # s (... caught up sooner in proportion)
const HARD := 0.6              # a "check"'s throw from which he is sent flying (Game's SENT FLYING!)
const NEAR := 10.0             # m from a person's own skater

var held := {}                 # skater id -> [its picture as they met (a Skater), s since, its freeze]
var count := 0                 # (the checks)


## How long a match event hangs its two bodies, s (0: it is no such hit).
static func freeze_of(e: Dictionary) -> float:
	match String(e.get("kind", "")):
		"burst":
			return FREEZE
		"check":
			if bool(e.get("down", false)) and String(e.get("tier", "")) != "explode":
				return FREEZE if float(e.get("throw", 0.0)) >= HARD else FREEZE_DOWN
	return 0.0


## One happened: drawn, the skaters as they were last drawn; people, the ids playing here.
func hit(e: Dictionary, drawn: Array, props: Array[String], people: Array) -> void:
	var a := int(e.get("who", -1))
	var b := int(e.get("target", -1))
	if a < 0 or b < 0 or a >= drawn.size() or b >= drawn.size():
		return
	var secs := freeze_of(e)
	if secs < FREEZE and (held.has(a) or held.has(b)):
		return                     # (a smaller one doesn't cut in on one still hanging)
	var near := false
	for id in people:
		near = near or id == a or id == b or (drawn[id] as Skater).pos.distance_to(drawn[b].pos) < NEAR
	if not near:
		return
	count += 1
	for id in [a, b]:
		var s := Skater.new()
		for p in props:
			s.set(p, (drawn[id] as Skater).get(p))
		held[id] = [s, 0.0, secs]


## A frame, before the views are posed.
func frame(dt: float) -> void:
	for id in held.keys():
		held[id][1] += dt
		if held[id][1] >= float(held[id][2]) * (1.0 + CATCH / FREEZE):
			held.erase(id)


## What skater `s`'s view is posed from now: [a skater, the share of the frame's time its clips run].
func at(s: Skater) -> Array:
	if not held.has(s.id):
		return [s, 1.0]
	var was: Skater = held[s.id][0]
	var since: float = held[s.id][1]
	var secs: float = held[s.id][2]
	if since < secs:
		return [was, 0.0]
	var k := smoothstep(0.0, 1.0, (since - secs) / (CATCH * secs / FREEZE))
	var pos := s.pos
	var facing := s.facing
	s.pos = was.pos.lerp(pos, k)
	s.facing = lerp_angle(was.facing, facing, k)
	return [s, 1.0, pos, facing]


## After its view is posed: the drawn skater as it was.
static func back(s: Skater, a: Array) -> void:
	if a.size() > 2:
		s.pos = a[2]
		s.facing = a[3]


func clear() -> void:
	held.clear()
