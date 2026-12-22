class_name NetSnap
extends RefCounted
## The match as bytes, for online play (scripts/net/net.gd): what the host sends its clients after every tick, and how
## a client writes it back into its mirror Match. Ported from Slampipe's.
##
## A snapshot holds 10 objects in this order: the match (score, clock, phase ..., the box score's counts, #295), the puck and the eight skaters (six
## skaters, then the two goalies, as in Match.skaters). A skater or the puck is every plain script variable it has,
## read by name, so a variable added to skater.gd later is sent by itself. Both ends run the same build (Net checks),
## so both have the same lists in the same order.
##
## Each object is a bit mask (which values follow) and the values. The host only sends a value when it changed in one
## of the last REPEAT snapshots (one or two lost packets lose nothing), and every value at least once every ROT
## snapshots anyway (a longer gap heals in ROT ticks). encode(full = true) sends everything (the keyframes in START
## and STATUS). Vectors go as three 16-bit numbers (1 mm up to 32 m, 4 mm up to 130 m), floats as 32-bit, ints as
## 32-bit, strings as UTF-8.

const ROT := 30
const REPEAT := 3
const MATCH_FIELDS := ["score0", "score1", "clock", "overtime", "phase", "phase_t", "faceoff_t", "last_scorer",
		"faceoff_pos"]   # ... then BoxScore.pack's ints (#295): the same repeats and keyframes carry them
const MATCH_TYPES := [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT, TYPE_VECTOR3]
const COPY_TYPES := [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3, TYPE_STRING, TYPE_STRING_NAME]
const SKATERS := 8
const OBJECTS := 2 + SKATERS

enum Kind { MATCH, PUCK, SKATER }

static var _names := {}      # Kind -> Array[StringName]
static var _types := {}      # Kind -> PackedInt32Array

var _last: Array = []        # host: per object, the values as last seen
var _chg: Array = []         # host: per object, the snapshot number each value last changed in
var bytes_out := 0           # host: snapshot bytes encoded so far (tools)
var snaps_out := 0


static func _setup() -> void:
	if not _names.is_empty():
		return
	_names[Kind.MATCH] = []
	var match_types := PackedInt32Array(MATCH_TYPES)
	for i in BoxScore.PACKED:
		match_types.append(TYPE_INT)
	_types[Kind.MATCH] = match_types
	for pair in [[Kind.PUCK, Puck.new()], [Kind.SKATER, Skater.new()]]:
		var names: Array[StringName] = []
		var types := PackedInt32Array()
		for p in (pair[1] as Object).get_property_list():
			if (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) and int(p.type) in COPY_TYPES:
				names.append(StringName(p.name))
				types.append(int(p.type))
		_names[pair[0]] = names
		_types[pair[0]] = types


static func kind_of(oi: int) -> int:
	if oi == 0:
		return Kind.MATCH
	return Kind.PUCK if oi == 1 else Kind.SKATER


## The names sent for each kind of object (tools).
static func fields() -> Dictionary:
	_setup()
	return {"match": MATCH_FIELDS + ["box"], "puck": (_names[Kind.PUCK] as Array).duplicate(),
			"skater": (_names[Kind.SKATER] as Array).duplicate()}


## Their types, in the same order (the match's with the box score's; #349: a recorded match keeps the same values).
static func types(kind: int) -> PackedInt32Array:
	_setup()
	return _types[kind]


# --- the state as values ---

## Every value a snapshot can carry, read off the match: 10 arrays.
static func grab(m: Match) -> Array:
	_setup()
	var out := []
	out.append([m.score[0], m.score[1], m.clock, m.overtime, int(m.phase), m.phase_t, m.faceoff_t, m.last_scorer,
			m.faceoff_pos] + m.box.pack())
	out.append(_read(m.puck, _names[Kind.PUCK]))
	for i in SKATERS:
		out.append(_read(m.skaters[i], _names[Kind.SKATER]))
	return out


static func _read(o: Object, names: Array) -> Array:
	var out := []
	out.resize(names.size())
	for i in names.size():
		out[i] = o.get(names[i])
	return out


static func _write(o: Object, names: Array, vals: Array) -> void:
	for i in names.size():
		o.set(names[i], vals[i])


## Writes a state (grab()'s shape) into a mirror match.
static func apply(m: Match, st: Array) -> void:
	_setup()
	var mv: Array = st[0]
	m.score[0] = int(mv[0])
	m.score[1] = int(mv[1])
	m.clock = float(mv[2])
	m.overtime = bool(mv[3])
	m.set("phase", int(mv[4]))
	m.phase_t = float(mv[5])
	m.faceoff_t = float(mv[6])
	m.last_scorer = int(mv[7])
	m.faceoff_pos = mv[8]
	m.box.unpack(mv.slice(MATCH_FIELDS.size()))
	_write(m.puck, _names[Kind.PUCK], st[1])
	for i in mini(SKATERS, m.skaters.size()):
		_write(m.skaters[i], _names[Kind.SKATER], st[2 + i])


## One object of a state (state[1] the puck, state[2 + id] a skater) onto one of its kind (OwnSkater, #448).
static func write_puck(p: Puck, vals: Array) -> void:
	_setup()
	_write(p, _names[Kind.PUCK], vals)


static func write_skater(s: Skater, vals: Array) -> void:
	_setup()
	_write(s, _names[Kind.SKATER], vals)


## The state f of the way from a to b: numbers and vectors in between (facing the short way round), the rest a's.
static func blend(a: Array, b: Array, f: float) -> Array:
	var out := a.duplicate(true)
	var facing: int = (_names[Kind.SKATER] as Array).find(&"facing")
	for oi in out.size():
		var t: PackedInt32Array = _types[kind_of(oi)]
		var o: Array = out[oi]
		var bv: Array = b[oi]
		for j in o.size():
			match t[j]:
				TYPE_FLOAT:
					if kind_of(oi) == Kind.SKATER and j == facing:
						o[j] = lerp_angle(float(o[j]), float(bv[j]), f)
					else:
						o[j] = lerpf(o[j], bv[j], f)
				TYPE_VECTOR3:
					o[j] = (o[j] as Vector3).lerp(bv[j], f)
	return out


# --- bytes ---

## Host: the snapshot body for this state. seq counts snapshots (the match's tick); full sends every value.
func encode(st: Array, seq: int, full: bool = false) -> PackedByteArray:
	_setup()
	var buf := StreamPeerBuffer.new()
	for oi in st.size():
		var vals: Array = st[oi]
		var t: PackedInt32Array = _types[kind_of(oi)]
		if _last.size() <= oi:
			_last.append(vals.duplicate())
			var c := PackedInt32Array()
			c.resize(vals.size())
			c.fill(seq - REPEAT)
			_chg.append(c)
		var last: Array = _last[oi]
		var chg: PackedInt32Array = _chg[oi]
		var mask := PackedByteArray()
		mask.resize((vals.size() + 7) >> 3)
		var send := PackedInt32Array()
		for j in vals.size():
			if vals[j] != last[j]:
				chg[j] = seq
				last[j] = vals[j]
			if full or seq - chg[j] < REPEAT or (j + seq + oi * 7) % ROT == 0:
				mask[j >> 3] |= 1 << (j & 7)
				send.append(j)
		_chg[oi] = chg
		buf.put_data(mask)
		for j in send:
			put_value(buf, t[j], vals[j])
	bytes_out += buf.data_array.size()
	snaps_out += 1
	return buf.data_array


## Host: forget what was sent (a new match: its first snapshot is a keyframe).
func reset() -> void:
	_last.clear()
	_chg.clear()


## Client: reads a snapshot body into known (10 arrays, updated in place). A keyframe (into an empty known) fills it.
## False when the bytes don't fit (a different build: never applied).
static func decode(buf: StreamPeerBuffer, known: Array) -> bool:
	_setup()
	var fresh := known.is_empty()
	for oi in OBJECTS:
		var t: PackedInt32Array = _types[kind_of(oi)]
		var n := t.size()
		if fresh:
			var arr := []
			arr.resize(n)
			known.append(arr)
		var o: Array = known[oi]
		var mlen := (n + 7) >> 3
		if buf.get_available_bytes() < mlen:
			return false
		var mask: PackedByteArray = buf.get_data(mlen)[1]
		for j in n:
			if mask[j >> 3] & (1 << (j & 7)):
				o[j] = get_value(buf, t[j])
	if fresh:
		for o in known:
			if null in (o as Array):
				return false   # a keyframe that left something out
	return buf.get_position() <= buf.get_size()


static func put_value(b: StreamPeerBuffer, t: int, v: Variant) -> void:
	match t:
		TYPE_BOOL:
			b.put_u8(1 if v else 0)
		TYPE_INT:
			b.put_32(int(v))
		TYPE_FLOAT:
			b.put_float(float(v))
		TYPE_VECTOR3:
			put_v3(b, v)
		TYPE_STRING, TYPE_STRING_NAME:
			var u := String(v).to_utf8_buffer()
			if u.size() > 255:
				u = u.slice(0, 255)
			b.put_u8(u.size())
			b.put_data(u)
		_:
			var bytes := var_to_bytes(v)
			b.put_u16(bytes.size())
			b.put_data(bytes)


static func get_value(b: StreamPeerBuffer, t: int) -> Variant:
	match t:
		TYPE_BOOL:
			return b.get_u8() != 0
		TYPE_INT:
			return b.get_32()
		TYPE_FLOAT:
			return b.get_float()
		TYPE_VECTOR3:
			return get_v3(b)
		TYPE_STRING:
			return b.get_utf8_string(b.get_u8())
		TYPE_STRING_NAME:
			return StringName(b.get_utf8_string(b.get_u8()))
	var n := b.get_u16()
	return bytes_to_var(b.get_data(n)[1])


## A vector in 7 bytes (13 past 130 m).
static func put_v3(b: StreamPeerBuffer, v: Vector3) -> void:
	var big := maxf(absf(v.x), maxf(absf(v.y), absf(v.z)))
	var s := 0.0
	if big <= 32.0:
		b.put_u8(0)
		s = 1000.0
	elif big <= 130.0:
		b.put_u8(1)
		s = 250.0
	else:
		b.put_u8(2)
		b.put_float(v.x)
		b.put_float(v.y)
		b.put_float(v.z)
		return
	b.put_16(roundi(v.x * s))
	b.put_16(roundi(v.y * s))
	b.put_16(roundi(v.z * s))


static func get_v3(b: StreamPeerBuffer) -> Vector3:
	var tag := b.get_u8()
	if tag == 2:
		return Vector3(b.get_float(), b.get_float(), b.get_float())
	var s := 1000.0 if tag == 0 else 250.0
	return Vector3(b.get_16() / s, b.get_16() / s, b.get_16() / s)
