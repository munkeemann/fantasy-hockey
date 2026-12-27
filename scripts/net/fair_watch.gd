class_name FairWatch
extends RefCounted
## The host's notes on how people on other PCs play (#548): numbers for a person to look at, in the play log and
## tools/session_report.py. Never a punishment and never a word on the screen: what stands out here is a question, not an
## answer. Net feeds it (aim_of, used, event); PlayLog writes lines() as a match ends. It keeps no name or address: a person is
## known by their skater's tag in the log, and only here, in memory, by their game's id, so that the counts run on over the
## evening's matches (one match has too few shots or draws to say anything).
##
## A line stands out ("flags") only when it is both very good and more even than a hand can be, over enough tries. The
## numbers were tried on made-up people (tests/net_guard_tests.gd, _people_548), taking the steadiest hands to be out by 20
## to 30 ms in timing something they see coming, most by 40 or more, and every hand by a little in aiming; real evenings may
## move them. Lag moves a person's times as a whole and is taken out by the picture their PC had drawn; what is left of it
## only spreads them more.

const DRAWS := 10              # draws tapped for after the landing, at least
const DRAW_FAST := 0.15        # s: ... on average quicker than anybody reacts to what they see (0.15 to 0.25 s) ...
const DRAW_EVEN := 0.010       # s: ... and this even (the standard deviation). Somebody who times the drop by feel is as
                               # quick, but 0.025 s uneven at the very best, and early now and then (a jump)
const SHOTS := 20              # let-goes past the snap, at least
const SHOTS_IN := 0.9          # ... this share of them in a gold band ...
const SHOTS_EVEN := 0.008      # s: ... at the same spot of it to within this (half a tick)
const SHOT_FROM := 0.4         # s: a hold this long was meant for a band
const SPOTS := 10              # shots at a net, at least
const SPOTS_SAME := 0.8        # ... this share of them ...
const SPOT_R := 0.015          # m: ... through the same spot of it to within this (a hand's are some 0.05 to 0.3 m apart)
const TWITCHES := 4            # times the aim was somewhere else for a single tick and back
const TWITCH := deg_to_rad(8.0)      # ... that far off
const TWITCH_BACK := deg_to_rad(1.0) # ... still to within this before it, and after (a hand that shakes or flicks never is)
const HOLDS := 10              # let-goes whose hold was said, at least
const HOLDS_CUT := 0.5         # ... this share of them not what this PC's count and the measured lag allow
const NO_AIM := 120            # ticks of input without an aim (a game always sends one)
const KEEP := 60               # the last so many of each
const PEOPLE := 24


class One:
	var taps := PackedFloat32Array()     # s from the landing on their screen to their tap, the first of each draw
	var jumps := 0                       # draws they tapped for too soon
	var tries := 0                       # let-goes past SHOT_FROM ...
	var hits := PackedFloat32Array()     # ... those in a gold band: s into it
	var spots := PackedVector2Array()    # where their crosshair crossed the net's front as they shot
	var twitches := 0
	var holds := 0
	var cut := 0
	var no_aim := 0
	var cams := 0                        # ticks whose camera couldn't be where it said
	# as of the last tick
	var shoot := false
	var drawn := false                   # tapped (or jumped) for this faceoff already
	var seq := -10
	var aims: Array[Vector3] = []        # the last five, sent one after the other


var _of := {}                  # key -> One (the longest known first)


func clear() -> void:
	_of.clear()


func one(key: String) -> One:
	if not _of.has(key):
		if _of.size() >= PEOPLE:
			_of.erase(_of.keys()[0])
		_of[key] = One.new()
	return _of[key]


## An intent came: number `seq`, its aim. Looked at in the order it was sent, whatever the line did to it: five in a row, the
## middle one elsewhere, the others still.
func aim_of(key: String, seq: int, aim: Vector3) -> void:
	var o := one(key)
	if aim == Vector3.ZERO:
		o.seq = -10
		return
	if seq != o.seq + 1:
		o.aims.clear()     # (one is missing: nothing to compare)
	o.aims.append(aim)
	o.seq = seq
	if o.aims.size() > 5:
		o.aims.remove_at(0)
	if o.aims.size() == 5 and o.aims[2].angle_to(o.aims[1]) > TWITCH and [0, 3, 4].all(func(k: int) -> bool:
			return o.aims[k].angle_to(o.aims[1]) < TWITCH_BACK):
		o.twitches += 1


## Skater `s` of `m` is about to be stepped with `it`, its person's; the picture they had drawn is `behind` ticks old.
func used(key: String, m: Match, s: Skater, it: Intent, behind: float) -> void:
	var o := one(key)
	if m.phase == Match.Phase.FACEOFF:
		if it.check and s.id in m.draw_c and not o.drawn:
			o.drawn = true
			if m.drop and m.draw_land_t >= 0.0:
				_add(o.taps, m.draw_land_t + Match.DT - behind * Match.DT)
			else:
				o.jumps += 1
	else:
		o.drawn = false
	if o.shoot and not it.shoot and s.has_puck and not s.is_goalie() and m.phase == Match.Phase.PLAY:
		var t := it.held if it.held >= 0.0 else s.charge_t
		if s.charge_t >= 0.0 and t >= SHOT_FROM:
			o.tries += 1
			var band := Match.held_perfect(t)
			if band != "":
				_add(o.hits, t - (Match.PERFECT[band] as Vector2).x)
	o.shoot = it.shoot


## A person's shot has left: where their crosshair crossed the front of the net they shoot at (outside it: not counted).
func shot(key: String, s: Skater, it: Intent) -> void:
	if s.is_goalie() or absf(it.aim.z) < 0.01:
		return
	var goal := Rink.target_goal(s.team)
	var k := (goal.z - it.aim_from.z) / it.aim.z
	var at := it.aim_from + it.aim * k
	if k > 0.0 and absf(at.x) < Rink.NET_W * 0.5 + 0.3 and at.y > -0.3 and at.y < Rink.NET_H + 0.3:
		var o := one(key)
		if o.spots.size() >= KEEP:
			o.spots.remove_at(0)
		o.spots.append(Vector2(at.x, at.y))


## A hold their PC said, and whether it counted as said.
func hold(key: String, as_said: bool) -> void:
	var o := one(key)
	o.holds += 1
	o.cut += 0 if as_said else 1


static func _add(to: PackedFloat32Array, x: float) -> void:
	if to.size() >= KEEP:
		to.remove_at(0)
	to.append(x)


## Mean and standard deviation.
static func spread(v: PackedFloat32Array) -> Vector2:
	if v.is_empty():
		return Vector2.ZERO
	var mean := 0.0
	for x in v:
		mean += x
	mean /= v.size()
	var sum := 0.0
	for x in v:
		sum += (x - mean) * (x - mean)
	return Vector2(mean, sqrt(sum / maxf(v.size() - 1.0, 1.0)))


## The most of `v` that lie within SPOT_R of one of them.
static func same_spot(v: PackedVector2Array) -> int:
	var best := 0
	for a in v:
		var n := 0
		for b in v:
			n += int(a.distance_to(b) <= SPOT_R)
		best = maxi(best, n)
	return best


## A person's numbers so far, and what stands out in them ({flag: in words}).
static func say(o: One) -> Dictionary:
	var tap := spread(o.taps)
	var hit := spread(o.hits)
	var same := same_spot(o.spots)
	var d := {"draws": {"n": o.taps.size(), "mean": tap.x, "spread": tap.y, "jumps": o.jumps},
			"perfect": {"n": o.tries, "in": o.hits.size(), "spread": hit.y}, "aim": {"n": o.spots.size(), "same": same, "twitches": o.twitches},
			"holds": {"n": o.holds, "cut": o.cut}, "no_aim": o.no_aim, "far_cameras": o.cams}
	var flags := {}
	if o.taps.size() >= DRAWS and tap.x < DRAW_FAST and tap.y <= DRAW_EVEN:
		flags["draws"] = "%d draws tapped for %.3f s after the landing on average, %.3f s apart" % [o.taps.size(), tap.x, tap.y]
	# (KEEP hits are remembered, every try is counted)
	if o.tries >= SHOTS and o.hits.size() >= mini(ceili(o.tries * SHOTS_IN), KEEP) and hit.y <= SHOTS_EVEN:
		flags["perfect"] = "%d of %d let-goes in a gold band, %.3f s apart" % [o.hits.size(), o.tries, hit.y]
	if o.spots.size() >= SPOTS and same >= o.spots.size() * SPOTS_SAME:
		flags["same_spot"] = "%d of %d shots at the net through one spot" % [same, o.spots.size()]
	if o.twitches >= TWITCHES:
		flags["twitch"] = "%d times the aim was elsewhere for one tick" % o.twitches
	if o.holds >= HOLDS and o.cut >= o.holds * HOLDS_CUT:
		flags["holds"] = "%d of %d holds didn't fit the measured lag" % [o.cut, o.holds]
	if o.no_aim >= NO_AIM:
		flags["no_aim"] = "%d ticks of input without an aim" % o.no_aim
	d["flags"] = flags
	return d
