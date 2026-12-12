class_name Puck
extends RefCounted
## The puck: on someone's stick (holder >= 0, Match puts it at their blade), sliding on the ice, or in the air.

var pos := Vector3(0.0, Rink.PUCK_H * 0.5, 0.0)   # VIEW: its centre
var vel := Vector3.ZERO                           # VIEW
var spin := 0.0                                   # VIEW: radians/s about the vertical (looks only)
var holder := -1                                  # VIEW: index in Match.skaters, -1 when loose
var last_team := -1                               # VIEW: the team that touched it last (-1: nobody yet)
var last_touch := -1                              # the skater who touched it last


func loose() -> bool:
	return holder < 0


func airborne() -> bool:
	return pos.y > Rink.PUCK_H * 0.5 + 0.01
