class_name Bot
extends RefCounted
## Bots: an Intent for any skater from the match as it stands. (First-build stub: skates at the puck.)


static func think(m: Match, i: int) -> Intent:
	var it := Intent.new()
	var s := m.skaters[i]
	var to := m.puck.pos - s.pos
	to.y = 0.0
	if to.length() > 0.5:
		it.move = to.normalized()
	return it
