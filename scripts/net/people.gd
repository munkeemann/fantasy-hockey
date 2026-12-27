class_name People
extends RefCounted
## Who is on the other PCs, and what can be done about them (#551): a host removes a PC, anybody blocks a person (Blocked) or
## writes down a report. Net's (`net.people`); drawn by PeopleView. A PC is one entry, whoever sits at it.
##
## `list` holds the PCs here now and those that were, since the game was started:
##   {pc: "net5" ("" the host's), name, tags: "P2, P3", sid: its Steam id (0: not known), who (host only), run (host only),
##    here, removed, round: which hosting it was in}
## A host knows a Steam id from Steam's own line, never from what a game says of itself, and tells the others (PEOPLE), who take the
## host's word for it. Somebody who came by address has none: then there is no telling later that it is them, and BLOCK isn't offered.
##
## Removed: out at once, their places not kept (Net._keep_seat), and not let in again while this hosting lasts, whichever way
## they come (refuses, at HELLO). LET BACK IN takes that back. Nothing of it is kept after.

const EARLIER := 8               # PCs that left stay listed, this many
const LOOK_SECS := 0.5
const MOST := 8                  # PCs in one PEOPLE message
const REMOVED := "The host removed you from this game. You can still join other games, or host your own."
const STILL_OUT := "The host removed you from this game, so you can't join it again while it's open. You can still join other games, or host your own."
const NOT_OPEN := "That game isn't open to you."

var net: Net
var list: Array[Dictionary] = []
var _out: Array[Dictionary] = []   # host: the removed, {sid, who, run}
var _round := 0
var _look := 0.0
var _told := ""
var _warned := {}                # client: Steam ids it was told about in this game


func _init(n: Net) -> void:
	net = n


## A new hosting or a new game joined (Net.host, Net.join): nobody is here yet, nobody is removed.
func opened() -> void:
	closed()
	_round += 1
	_out.clear()
	_warned.clear()
	_told = ""
	for e in list:
		e.removed = false


## Online play is over (Net.stop).
func closed() -> void:
	for e in list:
		e.here = false


## Every tick while online (Net.begin_tick).
func tick(dt: float) -> void:
	_look -= dt
	if _look <= 0.0 and net.is_host():
		_look = LOOK_SECS
		look()
	if net._remove_at > 0.0 and not here().is_empty() and (net.game.in_lobby() or net.game.m != null):   # (tools)
		net._remove_at -= dt
		if net._remove_at <= 0.0:
			remove(here()[0])


## Host: the PCs here as they are now; the others hear of a change.
func look() -> void:
	if not net.is_host():
		return
	var now := []
	for id: int in net._peers:
		var p: Dictionary = net._peers[id]
		if p.ok:
			now.append({"pc": "net%d" % id, "name": String(p.get("name", "")), "tags": tags_of("net%d:" % id), "sid": sid_of(id), "who": String(p.who),
					"run": String(p.run)})
	_take(now)
	var pcs := [{"pc": "", "name": net.steam.my_name, "tags": tags_of(""), "sid": net.steam.my_id()}]
	for x in now:
		pcs.append({"pc": x.pc, "name": x.name, "tags": x.tags, "sid": x.sid})
	var key := str(pcs)
	if key != _told:
		_told = key
		net._broadcast(Net.Msg.PEOPLE, {"pcs": pcs})


## Host: a PC's Steam id, as Steam's line has it; 0: it came by address.
func sid_of(peer: int) -> int:
	return net.steam.id_of(net._steam_peer, peer) if net._by_steam.has(peer) else 0


## Client: PEOPLE, from the host.
func told(d: Dictionary) -> void:
	var pcs: Variant = d.get("pcs")
	if not pcs is Array:
		return
	var now := []
	for x in (pcs as Array).slice(0, MOST):
		if not x is Dictionary or not x.get("pc") is String or not x.get("sid") is int:
			continue
		var pc := String(x.pc).left(16)
		if pc == "net%d" % net.my_id:
			continue
		# (whose line it is says who the host is, not the host)
		var sid := maxi(int(x.sid), 0) if pc != "" else (int(net.address.substr(Net.STEAM.length())) if net.over_steam() else 0)
		if sid == net.steam.my_id():
			sid = 0
		now.append({"pc": pc, "name": SteamLink.clean_name(str(x.get("name", ""))), "tags": str(x.get("tags", "")).left(16), "sid": sid, "who": "", "run": ""})
	_take(now)
	for e in here():
		if Blocked.has(e.sid) and not _warned.has(e.sid):
			_warned[e.sid] = true
			if e.pc != "" or not net.over_steam():   # (the host: they were asked on the way in)
				net.game.blocked_here(called(e))


func _take(now: Array) -> void:
	var had := any()
	for e in list:
		if e.here and not now.any(func(x: Dictionary) -> bool: return x.pc == e.pc):
			e.here = false
	for x: Dictionary in now:
		var e := _known(x)
		if e.is_empty():
			list.append(e)
		e.merge(x, true)
		e.merge({"here": true, "removed": false, "round": _round}, true)
	var gone := list.filter(func(e: Dictionary) -> bool: return not e.here and not e.removed)
	for i in gone.size() - EARLIER:
		list.erase(gone[i])
	if any() != had:
		net.game.refresh_lobby()   # (its PLAYERS button)


func _known(x: Dictionary) -> Dictionary:
	for e in list:
		if e.here and e.pc == x.pc and e.round == _round:
			return e
	for e in list:   # (back after a drop, or met in an earlier game)
		if not e.here and ((x.sid > 0 and e.sid == x.sid) or (x.who != "" and e.who == x.who)):
			return e
	return {}


## The tags of the people on a PC: "P2, P3".
func tags_of(pre: String) -> String:
	var out := PackedStringArray()
	for j in net.game.joined:
		var dev := String(j.device)
		if (dev.begins_with(pre) if pre != "" else not dev.begins_with("net")) and String(j.get("tag", "")) != "":
			out.append(String(j.tag))
	return ", ".join(out)


func here() -> Array:
	return list.filter(func(e: Dictionary) -> bool: return e.here)


## What a PC's people are called on the list.
static func called(e: Dictionary) -> String:
	if String(e.name) != "":
		return e.name
	if String(e.tags) != "":
		return e.tags
	return "The host" if e.pc == "" else "Online player"


# --- removing ---

## Whether there is anybody to do something about: the PLAYERS buttons show with it.
func any() -> bool:
	return net.online() and list.any(func(e: Dictionary) -> bool: return e.here or e.round == _round)


## Host: whether this one can still be kept out (here, or left while this hosting goes on).
func can_remove(e: Dictionary) -> bool:
	return net.is_host() and e.round == _round and e.pc != "" and not e.removed


## Host: a PC's people are out, and stay out while this hosting lasts.
func remove(e: Dictionary) -> void:
	if not can_remove(e):
		return
	_out.append({"sid": e.sid, "who": e.who, "run": e.run})
	net._seats.erase(e.who)
	if e.here:
		net.hang_up(int(String(e.pc).substr(3)), REMOVED)
	e.here = false
	e.removed = true
	look()


## Host: they may come in again.
func let_back(e: Dictionary) -> void:
	e.removed = false
	_out = _out.filter(func(o: Dictionary) -> bool: return not _same(o, e.sid, e.who, e.run))


static func _same(o: Dictionary, sid: int, who: String, run: String) -> bool:
	return (sid > 0 and o.sid == sid) or (who != "" and o.who == who) or (run != "" and o.run == run)


## Host: whether a Steam id is one of the removed.
func is_out(sid: int) -> bool:
	return sid > 0 and _out.any(func(o: Dictionary) -> bool: return o.sid == sid)


## Host: the removed of the hosting before this one stay out: a party back from another host's match is the same party (#553).
func keep_out(was: Array[Dictionary]) -> void:
	_out = was
	for e in list:
		if was.any(func(o: Dictionary) -> bool: return _same(o, e.sid, e.who, e.run)):
			e.merge({"removed": true, "round": _round}, true)


## Host, at a PC's HELLO: why it can't come in, "": it can.
func refuses(peer: int, d: Dictionary) -> String:
	var sid := sid_of(peer)
	if _out.any(func(o: Dictionary) -> bool: return _same(o, sid, str(d.get("who", "")).left(64), str(d.get("run", "")).left(64))):
		return STILL_OUT
	return NOT_OPEN if Blocked.has(sid) else ""


# --- blocking ---

## False: nobody knows who it is. A host's guest is out with it.
func block(e: Dictionary) -> bool:
	if not Blocked.add(e.sid, called(e)):
		return false
	if e.here and can_remove(e):
		remove(e)
	if int(net.steam.invite.get("from", 0)) == e.sid:
		net.steam.invite = {}
	return true
