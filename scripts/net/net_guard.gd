class_name NetGuard
extends RefCounted
## What another PC sends is looked at here before Net acts on it (#547): its size, how often it comes, its types, lengths and
## numbers, and whether what a person's input says of itself fits what this PC measures. Host side only. The one place for it:
##
## A new message from a client needs
##   1. a row in LIMITS (the most bytes, how many a second in the long run, how many at once);
##   2. its fields in FIELDS: name -> [kind, whether it must be there]; a kind is a case of _field(), which returns the value
##      made fit to use, or null when it is none. Keys that aren't listed never reach the game. (INTENT, bytes and not a
##      dictionary, has read_intent.)
##   3. its case in Net._on_packet, which gets the clean dictionary; and a line in tests/net_guard_tests.gd (_messages).
##
## What doesn't fit is left out and counted (strikes, which fade); a PC that keeps it up is hung up on (Net: "dropped"). The
## limits are far over what a game sends: one that catches up after a long stall delivers it all at once, and must never be
## cut off for that. A game never sends a message that doesn't fit, whatever its line does to it.

## Msg -> [bytes, a second, at once].
const LIMITS := {
	Net.Msg.HELLO: [4096, 1.0, 5.0],
	Net.Msg.PRESS: [8192, 40.0, 240.0],
	Net.Msg.TOUR_ASK: [8192, 10.0, 60.0],
	Net.Msg.CUP_ASK: [8192, 10.0, 60.0],
	Net.Msg.BYE: [256, 1.0, 5.0],
	Net.Msg.INTENT: [600, 90.0, 1800.0],      # (60 a second are sent; at once: 30 s of them, more than any line holds back)
}
## Msg -> {field: [kind, needed]}. HELLO needs nothing: a game of another version must still get its answer (Net._on_hello).
const FIELDS := {
	Net.Msg.HELLO: {"proto": ["int", false], "build": ["build", false], "who": ["text", false], "run": ["text", false],
			"devs": ["devices", false], "name": ["text", false], "match": ["text", false], "of": ["steam", false], "people": ["people", false], "quit": ["int", false]},
	Net.Msg.PRESS: {"dev": ["device", true], "p": ["presses", true], "hand": ["side", false], "skins": ["skins", false]},
	Net.Msg.TOUR_ASK: {"dev": ["device", true], "hand": ["side", false], "skins": ["skins", false], "take": ["int", false],
			"role": ["text", false], "spot": ["int", false], "buy": ["int", false], "card": ["text", false]},
	Net.Msg.CUP_ASK: {"dev": ["device", true], "hand": ["side", false], "skins": ["skins", false], "seat": ["int", false], "role": ["text", false]},
	Net.Msg.BYE: {},
}
const STRIKES := 20.0          # a PC with this many is hung up on ...
const STRIKE_FADES := 0.5      # ... of which this many a second are forgotten
const OVER := 0.05             # a message too many counts this much of one (400 of them, then)
const HELLO_SECS := 30.0       # a PC that connected and never says HELLO gives its place up
const TEXT := 64               # characters
const DEVICES := 16            # of one PC, ever
const BATCHES := 120           # of presses waiting for one device (one is taken a tick)
const BATCH := 16              # presses in one
const SEATS := 12              # PCs that dropped whose places are kept (Net._seats)
const PEOPLE := 8              # in one INTENT
const CAM_FAR := 16.0          # m on the ice from a skater to its person's camera, at most: 7 to 8 at a sprint, the rest is lag
const CAM_HIGH := 12.0         # ... and up (the goalie's, the highest, is at 5.2)
const CAM_BACK := 5.4          # the camera put in place of one that can't be: this far behind the skater, this high
const CAM_UP := 2.4
# How long LT was held, as a person's own screen had it (Intent.held), against this PC's count (fair_held), in ticks:
const HELD_SLACK := 2.0        # between the picture and the let-go (a tick skipped or drawn twice, the byte's rounding)
const GAP_MOST := 10.0         # lost packets right before the let-go that count
const JITTER_MOST := 9.0       # how unevenly its packets come, at most
const JITTER_FADES := 0.997    # a packet

var stand_ins := false         # a bot may play for a person on another PC (LaunchFlags.stand_ins)
var _of := {}                  # peer -> {left: {type: messages it may still send}, t, strikes, devs, bad, over, why}


static var _device: RegEx


func forget(peer: int) -> void:
	_of.erase(peer)


func clear() -> void:
	_of.clear()


## What came of a peer so far: {bad: messages that didn't fit, over: too many, why: the last thing wrong}.
func counts(peer: int) -> Dictionary:
	var o: Dictionary = _of.get(peer, {})
	return {"bad": int(o.get("bad", 0)), "over": int(o.get("over", 0)), "why": String(o.get("why", ""))}


func _one(peer: int, now: float) -> Dictionary:
	if not _of.has(peer):
		_of[peer] = {"left": {}, "t": now, "strikes": 0.0, "devs": {}, "bad": 0, "over": 0, "why": ""}
	return _of[peer]


## Whether a message of this type and size may be read at all. `now`: s, any clock that only goes on.
func lets(peer: int, type: int, bytes: int, now: float) -> bool:
	var o := _one(peer, now)
	var dt := maxf(now - float(o.t), 0.0)
	o.t = now
	o.strikes = maxf(float(o.strikes) - dt * STRIKE_FADES, 0.0)
	for k in o.left:
		o.left[k] = minf(float(o.left[k]) + dt * float(LIMITS[k][1]), float(LIMITS[k][2]))
	if not LIMITS.has(type):
		return bad(peer, "a message no game sends")
	var lim: Array = LIMITS[type]
	if bytes > int(lim[0]):
		return bad(peer, "a message too long")
	var left := float(o.left.get(type, lim[2]))
	if left < 1.0:
		o.over += 1
		o.strikes += OVER
		o.why = "too many messages"
		return false
	o.left[type] = left - 1.0
	return true


## One that didn't fit. Always false.
func bad(peer: int, why: String) -> bool:
	if _of.has(peer):
		_of[peer].bad += 1
		_of[peer].strikes += 1.0
		_of[peer].why = why
	return false


## Whether a peer has gone too far.
func out(peer: int) -> bool:
	return _of.has(peer) and float(_of[peer].strikes) >= STRIKES


## A message's dictionary with only what is known of it, each value fit to use; null: it is none.
func read(peer: int, type: int, bytes: PackedByteArray) -> Variant:
	var d: Variant = bytes_to_var(bytes) if bytes.size() >= 4 else null
	if not d is Dictionary or not FIELDS.has(type):
		bad(peer, "not a message")
		return null
	var clean := {}
	var fields: Dictionary = FIELDS[type]
	for k: String in fields:
		if not d.has(k):
			if fields[k][1]:
				bad(peer, "%s missing" % k)
				return null
			continue
		var v: Variant = _field(String(fields[k][0]), d[k])
		if v == null:
			if type == Net.Msg.HELLO:   # (another version's may look different: it is told so by the rest)
				continue
			bad(peer, "%s is no %s" % [k, fields[k][0]])
			return null
		clean[k] = v
	if clean.has("dev") and _of.has(peer):
		_of[peer].devs[clean.dev] = true
		if (_of[peer].devs as Dictionary).size() > DEVICES:
			bad(peer, "too many devices")
			return null
	return clean


## One value of a kind, fit to use, or null.
func _field(kind: String, v: Variant) -> Variant:
	match kind:
		"int":
			return clampi(v, -1000000, 1000000) if v is int else null
		"text":
			return String(v).left(TEXT) if v is String or v is StringName else null
		"side":                                  # +1.0 / -1.0, 0.0 never picked
			if not (v is float or v is int) or not is_finite(float(v)):
				return null
			return signf(float(v)) if absf(float(v)) > 0.5 else 0.0
		"device":
			return String(v) if (v is String or v is StringName) and is_device(String(v), stand_ins) else null
		"devices":
			return v.slice(0, 12).filter(func(x: Variant) -> bool: return x is String and is_device(x, stand_ins)) if v is Array else null
		"presses":
			if not v is Array or v.size() > BATCH:
				return null
			return v.filter(func(x: Variant) -> bool: return x is String and x in Net.LOBBY_PRESSES)
		"skins":
			return Skins.clean(v) if v is Dictionary else null
		"steam":                                 # (#553)
			return v if v is int and v > 0 else null
		"people":                                # (#553: who comes along to a match)
			if not v is Array or v.size() > Party.SIZE:
				return null
			var out := []
			for q in v:
				var one := {}
				for x in [["dev", "device"], ["hand", "side"], ["skins", "skins"]]:
					one[x[0]] = _field(x[1], q.get(x[0])) if q is Dictionary else null
				if one.values().has(null) or not q.get("role") is String or not q.role in UiText.classes() or out.any(func(o: Dictionary) -> bool: return o.dev == one.dev):
					return null
				one["role"] = q.role
				out.append(one)
			return out
		"build":
			return v if v is Dictionary and v.size() <= 12 else null      # (Net.read_build takes it from there)
	return null


## A device's name as a game gives it (Controls; "fake0": a stand-in).
static func is_device(s: String, fakes: bool) -> bool:
	if _device == null:
		_device = RegEx.create_from_string("^(kb\\d|pad\\d{1,2}|fake\\d)$")
	return s.length() <= 6 and _device.search(s) != null and (fakes or not s.begins_with("fake"))


## MOVE, the one message of a host's that sends its reader somewhere (#553): {to: a Steam id, token}, {}: it is none. What else must be
## so is MatchSearch.told's.
static func read_move(d: Dictionary) -> Dictionary:
	var to: Variant = d.get("to")
	var token: Variant = d.get("token")
	if not to is int or to <= 0 or not token is String or token.length() != 32 or not token.is_valid_hex_number():
		return {}
	return {"to": to, "token": token}


## INTENT's bytes: {n, seq, drawn, people: [{id, flags, cnt, move, aim, from, target, power, save}]}, {}: it is none.
static func read_intent(pkt: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = pkt
	b.seek(1)
	if b.get_available_bytes() < 10:
		return {}
	var out := {"n": b.get_u8(), "seq": b.get_u32(), "drawn": b.get_u32(), "people": []}
	var count := b.get_u8()
	if count < 1 or count > PEOPLE:
		return {}
	for i in count:
		if b.get_available_bytes() < Net.PERSON_BYTES:
			return {}
		var p := {"id": b.get_u8(), "flags": b.get_u8(), "cnt": b.get_data(Net.PRESSES)[1] as PackedByteArray}
		p["move"] = Vector3(b.get_16() / 10000.0, 0.0, b.get_16() / 10000.0).limit_length(1.0)
		var aim := Vector3(b.get_16() / 30000.0, b.get_16() / 30000.0, b.get_16() / 30000.0)
		p["aim"] = aim.normalized() if aim.length_squared() > 0.25 else Vector3.ZERO
		p["from"] = _v3(b)
		p["target"] = _v3(b)
		if b.get_available_bytes() < 2 or not (p.from as Vector3).is_finite() or not (p.target as Vector3).is_finite():
			return {}
		p["power"] = b.get_u8() / 255.0
		p["save"] = clampi(b.get_u8(), 0, Goalie.Move.FIVE)
		out.people.append(p)
	return out if b.get_available_bytes() == 0 else {}


## NetSnap.get_v3, infinite when the bytes end before it does.
static func _v3(b: StreamPeerBuffer) -> Vector3:
	var need := 13 if b.get_position() < b.get_size() and b.data_array[b.get_position()] == 2 else 7
	return NetSnap.get_v3(b) if b.get_available_bytes() >= need else Vector3.INF


## Whether a person's camera can be at `from`, their skater at `at`.
static func camera_fits(from: Vector3, at: Vector3) -> bool:
	return from.is_finite() and Vector2(from.x - at.x, from.z - at.z).length() <= CAM_FAR and from.y > -0.5 and from.y < CAM_HIGH


## The camera behind a skater at `at` that looks along `aim`.
static func camera_for(at: Vector3, aim: Vector3) -> Vector3:
	var flat := Vector3(aim.x, 0.0, aim.z)
	return at + Vector3(0.0, CAM_UP, 0.0) - (flat.normalized() * CAM_BACK if flat.length() > 0.01 else Vector3.ZERO)


## The hold (s) a person's let-go counts as: what their own screen's meter said (`held`), as far as it fits this PC's own
## count of it (`t`). Their picture is late, and their let-go comes later still, so theirs is the shorter by the ticks between
## the picture they let go by and now: `behind`, as their PC says, believed up to a little over what it `usual`ly is and what
## the round trip measured here (`rtt`, s) allows, more on an uneven line (`jitter`, ticks: measured here too); and `gap`
## packets lost right before it. Past that it counts as the nearest that fits. Pure.
static func fair_held(held: float, t: float, behind: float, usual: float, rtt: float, jitter: float, gap: float) -> float:
	var most := minf(usual + Net.LAG_STEADY, rtt * 90.0 + Net.LAG_SPARE) + clampf(jitter, 0.0, JITTER_MOST)
	var b := clampf(behind, 0.0, maxf(most, 0.0))
	var lo := t - (b + HELD_SLACK + clampf(gap, 0.0, GAP_MOST)) * Match.DT
	return clampf(held, maxf(lo, 0.0), maxf(t - maxf(b - HELD_SLACK, 0.0) * Match.DT, 0.0))
