class_name MatchFile
extends RefCounted
## A match kept to watch again (#349): everything the views, the HUD and the sounds need of every tick, in a file. Not the
## inputs: a recording shows what happened, whatever the rules have become since. tools/perfect_match.gd writes them,
## WatchMatch (scripts/watch_match.gd) plays them.
##
## What is kept is what an online guest gets (NetSnap: the match, the puck, the eight skaters, and each tick's events),
## every tick, so nothing is guessed in between. The file names its own fields: a field the game has gained since stays at
## its usual value, one it has lost is left out, and the states go by name.
##
##   "FBMATCH\n", u32 the version, u32 the head's length, the head (JSON, below), then the blocks one after the other
##   a block   BLOCK ticks, Zstandard: per object, per field, one column: u8 0 one value for all of them, 1 a value each
##             (numbers rounded to STEP, so they pack well); then u32 events, each u32 its tick, u32 its length, var_to_bytes
##   the head  lines, factions, difficulty, title, sides, made_by, done, score, ticks, marks, states, phases, fields {match, box, puck,
##             skater: [[name, type] ...]}, blocks [[packed bytes, bytes, ticks] ...], sum (SHA-256 of the blocks)
##
## It is data, never trusted: no objects are decoded (bytes_to_var), every read is checked against what is there, and
## what doesn't fit is refused with a line for the person (open's answer).

const MAGIC := "FBMATCH\n"
const VERSION := 1
const BLOCK := 300              # ticks (5 s): how far a jump has to read
const STEP := 1.0 / 2048.0      # m, s, rad: half a millimetre
const FILE_MAX := 64 << 20
const HEAD_MAX := 1 << 20
const BLOCK_MAX := 8 << 20      # unpacked
const EVENT_MAX := 1 << 16
const TICKS_MAX := 60 * 60 * 60
const NEEDED := {"puck": ["pos", "holder"], "skater": ["pos", "facing", "state", "state_t"]}
const NOT_OURS := "This file isn't a Frostbreak match, or it is damaged."
const TOO_NEW := "This match was recorded by a newer Frostbreak. Update the game to watch it."
const TOO_OLD := "This match was recorded by a different Frostbreak and can't be shown in this one."

var head := {}
var ticks := 0

# writing
var _blocks: Array[PackedByteArray] = []
var _rows: Array = []            # this block's ticks, NetSnap.grab's shape
var _sizes: Array = []           # per block: [packed, unpacked, ticks]
var _evs: Array = []             # [tick in the block, the event]

# reading
var _body := PackedByteArray()
var _at: Array = []              # per block: [where it starts in _body, packed, unpacked, its first tick, ticks]
var _maps: Array = []            # per object kind, per field of the file: the game's index for it, -1 none
var _states: Array = []          # the file's state number -> the game's
var _phases: Array = []
var _cols: Array = []            # the block in hand: per object, per field [type, the one value or null, its column]
var _events := {}                # ... tick in the block -> its events
var _in_hand := -1
var _state_at := -1              # where "state" is among a skater's fields
var _base: Array = []            # what the fields the file hasn't got are: a fresh match's


static func _kinds() -> Array:
	return ["match", "puck", "skater"]


static func _fields_now() -> Dictionary:
	var f := NetSnap.fields()
	var out := {"match": [], "box": BoxScore.PACKED, "puck": [], "skater": []}
	for k in 3:
		var t := NetSnap.types(k)
		var names: Array = NetSnap.MATCH_FIELDS if k == 0 else f[_kinds()[k]]
		for i in names.size():
			out[_kinds()[k]].append([String(names[i]), t[i]])
	return out


# --- writing ---

func begin(m: Match, info: Dictionary) -> void:
	var lines := [[], []]
	for i in 6:
		lines[m.skaters[i].team].append(m.skaters[i].role)
	head = {"lines": lines, "factions": m.factions.duplicate(), "difficulty": m.difficulty, "states": Skater.State.keys(),
			"phases": Match.Phase.keys(), "fields": _fields_now(), "marks": []}
	head.merge(info)


## This tick as it stands after Match.step, with its events.
func add(m: Match) -> void:
	for e in m.events:
		_evs.append([_rows.size(), e.duplicate(true)])
		if String(e.get("kind", "")) == "goal":
			(head["marks"] as Array).append([ticks, int(e.get("team", 0))])
	_rows.append(NetSnap.grab(m))
	ticks += 1
	head["score"] = m.score.duplicate()
	if _rows.size() == BLOCK:
		_blocks.append(_pack())
		_rows.clear()
		_evs.clear()


func _pack() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	var n := _rows.size()
	for oi in NetSnap.OBJECTS:
		var t := NetSnap.types(NetSnap.kind_of(oi))
		for j in t.size():
			var col: Array = []
			var same := true
			for r in _rows:
				var v: Variant = _round(r[oi][j], t[j])
				col.append(v)
				same = same and v == col[0]
			b.put_u8(0 if same else 1)
			for k in (1 if same else n):
				match t[j]:
					TYPE_BOOL:
						b.put_u8(1 if col[k] else 0)
					TYPE_INT:
						b.put_32(int(col[k]))
					TYPE_FLOAT:
						b.put_float(col[k])
					TYPE_VECTOR3:
						b.put_float(col[k].x)
						b.put_float(col[k].y)
						b.put_float(col[k].z)
					_:
						var u := String(col[k]).to_utf8_buffer().slice(0, 255)
						b.put_u8(u.size())
						b.put_data(u)
	b.put_u32(_evs.size())
	for e in _evs:
		var v := var_to_bytes(e[1])
		b.put_u32(e[0])
		b.put_u32(v.size())
		b.put_data(v)
	var raw := b.data_array
	var out := raw.compress(FileAccess.COMPRESSION_ZSTD)
	_sizes.append([out.size(), raw.size(), n])
	return out


static func _round(v: Variant, t: int) -> Variant:
	if t == TYPE_FLOAT:
		return snappedf(v, STEP) if absf(v) < 4096.0 else v
	if t == TYPE_VECTOR3:
		return (v as Vector3).snapped(Vector3(STEP, STEP, STEP))
	return v


## Everything so far as a file's bytes (the block being filled too, so a run can be stopped any time).
func bytes(done: bool) -> PackedByteArray:
	var body := PackedByteArray()
	for b in _blocks:
		body.append_array(b)
	var sizes := _sizes.duplicate()
	if not _rows.is_empty():
		body.append_array(_pack())
		sizes = _sizes.duplicate()
		_sizes.pop_back()
	head["done"] = done
	head["ticks"] = ticks
	head["blocks"] = sizes
	head["sum"] = _sum(body)
	var h := JSON.stringify(head).to_utf8_buffer()
	var out := StreamPeerBuffer.new()
	out.put_data(MAGIC.to_ascii_buffer())
	out.put_u32(VERSION)
	out.put_u32(h.size())
	out.put_data(h)
	out.put_data(body)
	return out.data_array


func save(path: String, done: bool) -> Error:
	var f := FileAccess.open(path + ".part", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(bytes(done))
	f.close()
	return DirAccess.rename_absolute(path + ".part", path)     # (never half a file where a whole one was)


static func _sum(b: PackedByteArray) -> String:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	if not b.is_empty():
		c.update(b)
	return c.finish().hex_encode()


# --- reading ---

## "" when the match can be shown, else why not, for the person.
func open(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "There is no recorded match here."
	if f.get_length() > FILE_MAX:
		return NOT_OURS
	return read(f.get_buffer(f.get_length()))


func read(b: PackedByteArray) -> String:
	var at := MAGIC.length()
	if b.size() < at + 8 or b.slice(0, at) != MAGIC.to_ascii_buffer():
		return NOT_OURS
	var v := b.decode_u32(at)
	if v != VERSION:
		return TOO_NEW if v > VERSION else TOO_OLD
	var hn := b.decode_u32(at + 4)
	at += 8
	if hn > HEAD_MAX or at + hn > b.size():
		return NOT_OURS
	var js := JSON.new()
	if js.parse(b.slice(at, at + hn).get_string_from_utf8()) != OK or not js.data is Dictionary:
		return NOT_OURS
	head = js.data
	_body = b.slice(at + hn)
	for k: String in {"lines": 0, "factions": 0, "blocks": 0, "marks": 0, "states": 0, "phases": 0, "score": 0}:
		if not head.get(k) is Array:
			return NOT_OURS
	if _sum(_body) != str(head.get("sum", "")):
		return NOT_OURS
	for pair in [["blocks", TYPE_ARRAY], ["marks", TYPE_ARRAY], ["states", TYPE_STRING], ["phases", TYPE_STRING], ["score", TYPE_FLOAT],
			["factions", TYPE_STRING], ["lines", TYPE_ARRAY]]:
		for x in head[pair[0]]:
			if typeof(x) != pair[1]:
				return NOT_OURS
	for x: Array in head["blocks"] + head["marks"]:
		for y in x:
			if not (y is float and is_finite(y)):
				return NOT_OURS
	# who plays
	var lines: Array = head["lines"]
	if lines.size() != 2 or lines[0].size() != 3 or lines[1].size() != 3 or head["factions"].size() != 2 or head["score"].size() != 2:
		return NOT_OURS
	for l: Array in lines:
		for r in l:
			if not Skater.ROLES.has(r):
				return TOO_OLD
	for x in head["factions"]:
		if not x in UiText.faction_ids():
			return TOO_OLD
	# the blocks
	ticks = 0
	_at.clear()
	var from := 0
	for x: Array in head["blocks"]:
		if x.size() != 3:
			return NOT_OURS
		var n := int(x[2])
		if int(x[0]) < 1 or int(x[1]) < 1 or int(x[1]) > BLOCK_MAX or n < 1 or n > BLOCK or from + int(x[0]) > _body.size() \
				or ticks != _at.size() * BLOCK:
			return NOT_OURS
		_at.append([from, int(x[0]), int(x[1]), ticks, n])
		from += int(x[0])
		ticks += n
	if ticks < 1 or ticks > TICKS_MAX:
		return NOT_OURS
	for x: Array in head["marks"]:
		if x.size() != 2:
			return NOT_OURS
	var why := _match_up()
	if why != "":
		return why
	return "" if _hold(0) else NOT_OURS


## The file's fields against this build's.
func _match_up() -> String:
	if not head.get("fields") is Dictionary:
		return NOT_OURS
	var theirs: Dictionary = head["fields"]
	var ours := _fields_now()
	_maps.clear()
	for kind: String in _kinds():
		if not theirs.get(kind) is Array or theirs[kind].size() > 1000:
			return NOT_OURS
		var find := {}
		for i in ours[kind].size():
			find[ours[kind][i][0]] = [i, ours[kind][i][1]]
		var to: Array = []
		var got := {}
		for x in theirs[kind]:
			if not (x is Array and x.size() == 2 and x[0] is String and x[1] is float and int(x[1]) in NetSnap.COPY_TYPES):
				return NOT_OURS
			var o: Array = find.get(x[0], [-1, 0])
			to.append([int(x[1]), int(o[0]) if o[1] == int(x[1]) else -1])
			if o[1] == int(x[1]):
				got[x[0]] = true
		for q in NEEDED.get(kind, []) if kind != "match" else NetSnap.MATCH_FIELDS:
			if not got.has(q):
				return TOO_OLD
		_maps.append(to)
	if not theirs.get("box") is float or theirs["box"] < 0.0 or theirs["box"] > 1000.0:
		return NOT_OURS
	for i in int(theirs["box"]):
		_maps[0].append([TYPE_INT, NetSnap.MATCH_FIELDS.size() + i if int(theirs["box"]) == BoxScore.PACKED else -1])
	_states.clear()
	for x in head["states"]:
		_states.append(Skater.State.keys().find(x))
	_phases.clear()
	for x in head["phases"]:
		_phases.append(Match.Phase.keys().find(x))
	return ""


## Unpacks block `i`.
func _hold(i: int) -> bool:
	if i == _in_hand:
		return true
	_in_hand = -1
	var a: Array = _at[i]
	var n: int = a[4]
	var raw := _body.slice(a[0], a[0] + a[1]).decompress(a[2], FileAccess.COMPRESSION_ZSTD)
	if raw.size() != a[2]:
		return false
	_cols.clear()
	_events.clear()
	var at := 0
	for oi in NetSnap.OBJECTS:
		var o: Array = []
		for f: Array in _maps[NetSnap.kind_of(oi)]:
			if at + 1 > raw.size():
				return false
			var many := raw[at] != 0
			at += 1
			var k := n if many else 1
			var col: Variant
			var t: int = f[0]
			if t == TYPE_STRING or t == TYPE_STRING_NAME:
				col = []
				for q in k:
					if at + 1 > raw.size() or at + 1 + raw[at] > raw.size():
						return false
					var s := raw.slice(at + 1, at + 1 + raw[at]).get_string_from_utf8()
					col.append(StringName(s) if t == TYPE_STRING_NAME else s)
					at += 1 + raw[at]
			else:
				var size: int = k * {TYPE_BOOL: 1, TYPE_INT: 4, TYPE_FLOAT: 4, TYPE_VECTOR3: 12}[t]
				if at + size > raw.size():
					return false
				var part := raw.slice(at, at + size)
				at += size
				match t:
					TYPE_BOOL:
						col = part
					TYPE_INT:
						col = part.to_int32_array()
					TYPE_FLOAT:
						col = part.to_float32_array()
						for x in (col if many else [col[0]]):
							if not is_finite(x):
								return false
					_:
						col = part.to_vector3_array()
						for x in col:
							if not x.is_finite():
								return false
			o.append([t, f[1], many, col])
		_cols.append(o)
	if at + 4 > raw.size():
		return false
	var evs := raw.decode_u32(at)
	at += 4
	for e in evs:
		if at + 8 > raw.size():
			return false
		var tick := raw.decode_u32(at)
		var size := raw.decode_u32(at + 4)
		at += 8
		if tick >= n or size > EVENT_MAX or at + size > raw.size():
			return false
		var d: Variant = bytes_to_var(raw.slice(at, at + size))
		at += size
		if not d is Dictionary or not d.get("kind") is String:
			return false
		(_events.get_or_add(tick, []) as Array).append(d)
	_in_hand = i
	return true


## Writes tick `t` into the mirror match `m` (made by mirror()) and gives its events; null when the file doesn't hold it.
func show(m: Match, t: int) -> Variant:
	if t < 0 or t >= ticks or not _hold(t / BLOCK):
		return null
	var k := t % BLOCK
	if _base.is_empty():
		_base = NetSnap.grab(m)
	var st := _base.duplicate(true)
	for oi in NetSnap.OBJECTS:
		var o: Array = st[oi]
		for c: Array in _cols[oi]:
			if c[1] < 0:
				continue
			var v: Variant = c[3][k if c[2] else 0]
			o[c[1]] = v != 0 if c[0] == TYPE_BOOL else v
	st[0][4] = _named(_phases, st[0][4], Match.Phase.PLAY)
	if _state_at < 0:
		_state_at = (NetSnap.fields()["skater"] as Array).find(&"state")
	for i in NetSnap.SKATERS:
		st[2 + i][_state_at] = _named(_states, st[2 + i][_state_at], Skater.State.SKATE)
	NetSnap.apply(m, st)
	return _events.get(k, [])


static func _named(a: Array, i: int, other: int) -> int:
	return a[i] if i >= 0 and i < a.size() and a[i] >= 0 else other


## A match of this recording's two sides, to show it in. Never stepped.
func mirror() -> Match:
	return Match.new((head["lines"] as Array).duplicate(true), (head["factions"] as Array).duplicate(), {}, 1)
