extends RefCounted
## What other PCs send and how their people play (#547, #548): scripts/net/net_guard.gd, fair_watch.gd and
## scripts/launch_flags.gd, with the real Net at both ends of a made-up line (Line: a delay, jitter, loss, stalls). Each rule is
## tried from both sides: what it is there for, and that people on bad lines and very good players never meet it. Run by
## tests/sim_tests.gd (`t`: its ok); host_watch.gd has tests/host_watch_tests.gd. The same over a real socket: python tools/net_check.py --guard.

const ME := 0
const PEER := 5

var t: SceneTree


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	_flags()
	_messages()
	_noise()
	_floods()
	_hello()
	_aimless()
	_cameras()
	_holds()
	_people_548()
	_twitches_548()


# --- the made-up line ---

class NoHud:
	func toast(_a = null, _b = null, _c = null, _d = null) -> void:
		pass


## Game, as far as Net needs it.
class Stub extends Node:
	var m: Match
	var menus = null
	var hud = NoHud.new()
	var practice := false
	var arena := 1
	var factions := ["realm", "greenskins"]
	var tour_on := false
	var tour_at_start := {}
	var tour_mates := ["", ""]
	var tags := {}
	var names := {}
	var match_people := {}
	var joined := []
	var bot_picks := []
	var announcer_pack := ""
	var players := []
	var lobby := false
	var party := Party.new(self)
	var cup := CupRun.new(self)
	var asked := []

	func in_lobby() -> bool:
		return lobby

	func in_pause() -> bool:
		return false

	func at_score() -> bool:
		return false

	func tour_asked(who: String, d: Dictionary) -> void:
		asked.append([who, d])

	func tour_peer_left(_pre: String) -> void:
		pass

	func refresh_lobby() -> void:
		pass

	func net_start(_d: Dictionary, state: Array) -> void:
		m = Match.new([Match.USUAL, Match.USUAL], ["realm", "greenskins"], {ME: 0})
		NetSnap.apply(m, state)


## Net with no socket: what it sends goes into `out`.
class Wire extends Net:
	var out: Array = []            # [bytes, reliable]
	var rtt := 0.0
	var now := 0.0                 # s: the made-up line's own clock

	func _init() -> void:
		steam = SteamLink.new()    # (off)
		add_child(steam)

	func _now() -> float:
		return now

	func _send_raw(_to: int, bytes: PackedByteArray, reliable: bool) -> void:
		out.append([bytes, reliable])

	func _rtt(_peer_id: int) -> float:
		return rtt

	func _put(_to: int, _bytes: PackedByteArray, _reliable: bool) -> void:
		pass


## A host with one PC in (PEER), a match on, that PC's person on skater ME.
func _host(dev := "pad0") -> Wire:
	var h := Wire.new()
	h.game = Stub.new()
	h.role = Net.Role.HOST
	h._peers[PEER] = {"ok": true, "build": {}, "kick": -1, "who": "somebody", "run": "r", "devs": [], "name": ""}
	var m := Match.new([Match.USUAL, Match.USUAL], ["realm", "greenskins"], {ME: 0})
	h.game.m = m
	h.before_match()
	h.remote_player(ME, "net%d:%s" % [PEER, dev])
	return h


func _gone(n: Wire) -> void:
	n.game.free()
	n.free()


## One person's INTENT, as Net.send_intents writes it (`more`: what differs).
func _intent(h: Wire, seq: int, more := {}) -> PackedByteArray:
	var s: Skater = h.game.m.skaters[ME]
	var d := {"id": ME, "flags": 0, "cnt": PackedByteArray([0, 0, 0, 0, 0]), "aim": s.forward(), "from": s.pos + Vector3(0, 2.4, 0) - s.forward() * 5.4,
			"target": Vector3.ZERO, "power": 0.0, "drawn": maxi(h._tick - 6, 0), "n": h._match_n % 256}
	d.merge(more, true)
	var b := StreamPeerBuffer.new()
	b.put_u8(Net.Msg.INTENT)
	b.put_u8(d.n)
	b.put_u32(seq)
	b.put_u32(d.drawn)
	b.put_u8(1)
	b.put_u8(d.id)
	b.put_u8(d.flags)
	b.put_data(d.cnt)
	for v in [0.0, 0.0]:
		b.put_16(roundi(v))
	for k in 3:
		b.put_16(roundi((d.aim as Vector3)[k] * 30000.0))
	NetSnap.put_v3(b, d.from)
	NetSnap.put_v3(b, d.target)
	b.put_u8(roundi(d.power * 255.0))
	b.put_u8(0)
	return b.data_array


static func _msg(type: int, d: Variant) -> PackedByteArray:
	var b := PackedByteArray([type])
	b.append_array(var_to_bytes(d))
	return b


# --- #547 ---

func _flags() -> void:
	var asked := PackedStringArray(["--host", "--port=8400", "--bind=127.0.0.1", "--bots", "--quit-after=25", "--arena=elven", "--update-check"])
	var tests := PackedStringArray()
	# every flag Net, Game and SteamLink read, out of their source: only the players' are there in an exported game
	var find := RegEx.create_from_string("\"(--[a-z-]+)=?\"")
	var known := {}
	for path: String in ["res://scripts/net/net.gd", "res://scripts/game.gd", "res://scripts/net/steam_link.gd"]:
		for hit in find.search_all((load(path) as GDScript).source_code):
			known[hit.get_string(1)] = true
	for f: String in known:
		if not f in LaunchFlags.PLAYER:
			tests.append(f + "=1")
	var kept := LaunchFlags.pick(asked + tests, true)
	t.ok(tests.size() >= 20 and kept == asked.slice(0, 6) and LaunchFlags.pick(asked + tests, false) == asked + tests,
			"#547: an exported game has the players' flags alone (%s), a run from the folder all; %d for tests" % [", ".join(kept), tests.size()])
	t.ok(not Array(tests).any(func(f: String) -> bool: return f.get_slice("=", 0) in ["--host", "--join", "--port", "--bind", "--bots", "--quit-after"])
			and Array(tests).any(func(f: String) -> bool: return f.begins_with("--net-")), "#547: what the release's own checks start it with stays")
	# nobody reads the command line past LaunchFlags in what plays or says who one is
	var past := []
	for path: String in ["res://scripts/net/net.gd", "res://scripts/game.gd", "res://scripts/net/steam_link.gd", "res://scripts/net/party.gd"]:
		for line in (load(path) as GDScript).source_code.split("\n"):
			if line.contains("OS.get_cmdline") and not line.contains("get_cmdline_user_args().is_empty()") and not line.contains("lobby_in("):
				past.append(line.strip_edges())
	t.ok(past.is_empty(), "#547: Net, Game and SteamLink read their flags through LaunchFlags %s" % [past])


func _messages() -> void:
	var g := NetGuard.new()
	g.lets(PEER, Net.Msg.PRESS, 10, 0.0)
	var read := func(type: int, d: Variant) -> Variant: return g.read(PEER, type, var_to_bytes(d))
	# what a game sends goes through as it was
	var press: Variant = read.call(Net.Msg.PRESS, {"dev": "pad0", "p": ["join", "spot01"], "hand": -1.0, "skins": {"greenskins_rogue": "greenskins_rogue"}})
	var asks := [{"dev": "kb1", "take": 1, "hand": 1.0, "skins": {}}, {"dev": "kb1", "role": "monk", "spot": 2}, {"dev": "pad3", "buy": 4, "card": "a card"}]
	var hello := {"proto": Net.PROTO, "build": {"commit": "abc", "build": "", "rules": "x", "dev": true}, "who": "a", "run": "b", "devs": ["kb1", "pad0"], "name": "Max"}
	t.ok(press is Dictionary and press.p == ["join", "spot01"] and press.hand == -1.0 and press.skins == {"greenskins_rogue": "greenskins_rogue"}
			and asks.all(func(a: Dictionary) -> bool: return read.call(Net.Msg.TOUR_ASK, a) == a)
			and [{"dev": "kb1", "seat": 4, "hand": 1.0, "skins": {}}, {"dev": "pad0", "role": "monk"}].all(
					func(a: Dictionary) -> bool: return read.call(Net.Msg.CUP_ASK, a) == a)   # #563
			and read.call(Net.Msg.HELLO, hello) == hello and read.call(Net.Msg.BYE, {}) == {} and g.counts(PEER).bad == 0,
			"#547: a game's own messages come through whole (%s)" % [g.counts(PEER)])
	# every press the join screen and the party know comes through
	t.ok(Net.LOBBY_PRESSES.all(func(x: String) -> bool: return (read.call(Net.Msg.PRESS, {"dev": "kb1", "p": [x]}) as Dictionary).p == [x]),
			"#547: ... every press there is among them")
	# what isn't one is none, or only what is known of it is left
	var none := [[Net.Msg.PRESS, {"p": ["join"]}], [Net.Msg.PRESS, {"dev": "kb1"}], [Net.Msg.PRESS, {"dev": "kb1", "p": "join"}], [Net.Msg.PRESS, {"dev": 7, "p": []}],
			[Net.Msg.PRESS, {"dev": "kb1:x", "p": []}], [Net.Msg.PRESS, {"dev": "x".repeat(500), "p": []}], [Net.Msg.PRESS, {"dev": "kb1", "p": range(100)}],
			[Net.Msg.PRESS, {"dev": "kb1", "p": [], "hand": NAN}], [Net.Msg.PRESS, {"dev": "kb1", "p": [], "hand": "left"}], [Net.Msg.PRESS, {"dev": "kb1", "p": [], "skins": []}],
			[Net.Msg.TOUR_ASK, {"dev": "kb1", "take": "1"}], [Net.Msg.TOUR_ASK, {"dev": "kb1", "buy": 1.5}], [Net.Msg.TOUR_ASK, {"dev": "kb1", "role": 3, "spot": 1}],
			[Net.Msg.TOUR_ASK, []], [Net.Msg.CUP_ASK, {"seat": 1}], [Net.Msg.CUP_ASK, {"dev": "kb1", "seat": "1"}], [Net.Msg.PRESS, null], [Net.Msg.PRESS, {"dev": "fake0", "p": ["join"]}]]
	var through := none.filter(func(x: Array) -> bool: return read.call(x[0], x[1]) != null)
	t.ok(through.is_empty() and g.counts(PEER).bad == none.size(), "#547: wrong types, lengths and numbers are no message (%s)" % [through])
	var part: Dictionary = read.call(Net.Msg.PRESS, {"dev": "kb1", "p": ["join", "no such press", 4], "more": range(50)})
	var odd: Dictionary = read.call(Net.Msg.HELLO, {"proto": "1", "who": 5, "devs": ["kb1", {}, "x"], "name": "n".repeat(900), "build": 3})
	t.ok(part == {"dev": "kb1", "p": ["join"]} and odd == {"devs": ["kb1"], "name": "n".repeat(NetGuard.TEXT)},
			"#547: what isn't known never reaches the game; a HELLO of any shape still gets an answer (%s, %s)" % [part, odd])
	# #553: who comes along to a match, and a host's MOVE
	var along := {"dev": "pad0", "role": "monk", "hand": -1.0, "skins": {}}
	var three := [along, along.merged({"dev": "pad1"}, true), along.merged({"dev": "kb1"}, true)]
	var hi := func(more: Dictionary) -> Dictionary: return read.call(Net.Msg.HELLO, more)
	var wrong := [three + [along.merged({"dev": "pad2"}, true)], [along, along], [along.merged({"role": "goalie"}, true)], [along.merged({"role": 4}, true)], [along.merged({"dev": "x"}, true)],
			[along.merged({"hand": "left"}, true)], [along.merged({"skins": 3}, true)], [{}], [7], "all"]
	t.ok(hi.call({"match": "a", "of": 76561198000000001, "people": three}) == {"match": "a", "of": 76561198000000001, "people": three}
			and wrong.all(func(w: Variant) -> bool: return hi.call({"people": w}) == {}) and hi.call({"of": -4, "match": 3}) == {},
			"#553: HELLO's people come through, three at most, each a device and a class there is")
	var token := "0123456789abcdef".repeat(2)
	var moves := [{}, {"to": 5}, {"to": "5", "token": token}, {"to": 0, "token": token}, {"to": 5, "token": "z".repeat(32)}, {"to": 5, "token": token + "0"}, {"to": 5, "token": 7}]
	t.ok(NetGuard.read_move({"to": 5, "token": token, "more": 1}) == {"to": 5, "token": token} and moves.all(func(d: Dictionary) -> bool: return NetGuard.read_move(d).is_empty()),
			"#553: a MOVE is a Steam id and a token, or nothing")
	g.stand_ins = true
	t.ok(read.call(Net.Msg.PRESS, {"dev": "fake0", "p": ["join"]}) != null, "#547: a check's stand-ins are let in in a check only")
	# numbers in the input
	var h := _host()
	var good := NetGuard.read_intent(_intent(h, 1))
	var nan := _intent(h, 1, {"target": Vector3(500, 0, 0)})      # (too far for the short form: whole floats)
	nan.encode_float(nan.size() - 14, NAN)
	var bads := [nan, _intent(h, 1).slice(0, 30), _intent(h, 1) + PackedByteArray([1]),
			PackedByteArray([Net.Msg.INTENT]), PackedByteArray([Net.Msg.INTENT, 0, 0, 0, 0, 0, 0, 0, 0, 0, 200])]
	t.ok(good.people.size() == 1 and bads.all(func(b: PackedByteArray) -> bool: return NetGuard.read_intent(b).is_empty()), "#547: input with numbers that are none, cut short or too long is none")
	_gone(h)


## Whatever comes, the host goes on, keeps little of it, and hangs up on who keeps at it.
func _noise() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 547
	var most := 0
	var devs := 0
	var stayed := 0
	for round_n in 12:
		var h := _host()
		h.game.lobby = round_n % 2 == 0
		var sent := 0
		while h._peers.has(PEER) and sent < 400:
			sent += 1
			var pkt := PackedByteArray([[Net.Msg.PRESS, Net.Msg.TOUR_ASK, Net.Msg.INTENT, Net.Msg.SNAP, 200][rng.randi() % 5]])
			match rng.randi() % 3:
				0:      # (a whole value, but not the message's)
					pkt.append_array(var_to_bytes([{"dev": "kb%d" % rng.randi()}, rng.randi(), "x", [1, 2], {"p": {}}][rng.randi() % 5]))
				1:
					pkt = _intent(h, sent, {"id": rng.randi() % 256, "n": rng.randi() % 256, "flags": rng.randi() % 256, "from": Vector3(rng.randfn(0, 1e30), NAN, 0)})
				2:
					pkt = PackedByteArray([Net.Msg.INTENT])
					for i in rng.randi() % 60:
						pkt.append(rng.randi() % 256)
			h._on_packet(PEER, pkt)
		stayed += int(h._peers.has(PEER))
		most = maxi(most, sent)
		devs = maxi(devs, h._hands.size() + h._skins.size() + h._presses.size())
		h._on_packet(PEER, _msg(Net.Msg.PRESS, {"dev": "kb1", "p": ["join"]}))
		devs = maxi(devs, h._presses.size())
		_gone(h)
	t.ok(stayed == 0 and most <= 80 and devs <= 1, "#547: noise: the host goes on, nothing of it is kept (%d), the PC is hung up on after %d messages at most" % [devs, most])
	# What a well-formed PC can have the host keep for it is little.
	var k := _host()
	k.game.lobby = true
	for i in 210:      # (sixteen gamepads, then ten more)
		k._on_packet(PEER, _msg(Net.Msg.PRESS, {"dev": "pad%d" % (i % 16 if i < 200 else i - 150), "p": ["left"], "hand": 1.0, "skins": {}}))
	var kept := 0
	for d in k._presses:
		kept += (k._presses[d] as Array).size()
	t.ok(k._hands.size() == NetGuard.DEVICES and kept <= NetGuard.DEVICES * NetGuard.BATCHES, "#547: presses are kept for %d devices at most (%d, %d batches)" % [NetGuard.DEVICES, k._hands.size(), kept])
	_gone(k)
	var w := _host()
	w.game.lobby = true
	for i in 200:
		w.game.joined = [{"device": "net%d:kb1" % PEER, "tag": "P2"}]
		w._keep_seat("somebody %d" % i, "net%d:" % PEER, false)
	t.ok(w._seats.size() == NetGuard.SEATS and w._seats.has("somebody 199"), "#547: the places of dropped PCs: the last %d" % NetGuard.SEATS)
	_gone(w)


## A line that stalls and then brings it all at once never costs anybody their place; a flood does.
func _floods() -> void:
	var bad := []
	for stall: float in [0.0, 1.0, 5.0, 12.0, 25.0]:
		var g := NetGuard.new()
		var now := 0.0
		var refused := 0
		for burst in 10:      # 40 s of play, then nothing for `stall` s and all of it at once, with some join screen presses
			for i in 40 * 60:
				now += 1.0 / 60.0
				refused += int(not g.lets(PEER, Net.Msg.INTENT, 44, now))
			now += stall
			for i in roundi(stall * 60.0):
				refused += int(not g.lets(PEER, Net.Msg.INTENT, 44, now))
			for i in roundi(stall * 4.0):
				refused += int(not g.lets(PEER, Net.Msg.PRESS, 80, now))
		if refused > 0 or g.out(PEER):
			bad.append([stall, refused])
	t.ok(bad.is_empty(), "#547: catching up after a stall of up to 25 s, again and again: every message is read (%s)" % [bad])
	var said := []
	for type: int in [Net.Msg.INTENT, Net.Msg.PRESS, Net.Msg.TOUR_ASK, Net.Msg.HELLO]:
		var g := NetGuard.new()
		var n := 0
		while not g.out(PEER) and n < 100000:
			n += 1
			g.lets(PEER, type, 40, n / 3000.0)
		said.append(n)
	t.ok(said.all(func(n: int) -> bool: return n < 2600), "#547: 3000 a second: hung up on after %s messages" % [said])
	var big := NetGuard.new()
	t.ok(not big.lets(PEER, Net.Msg.PRESS, 100000, 0.0) and not big.lets(PEER, Net.Msg.LOBBY, 10, 0.0) and big.lets(PEER, Net.Msg.PRESS, 100, 0.0)
			and big.counts(PEER).bad == 2, "#547: one far too long, or one only a host sends, isn't read")
	big.lets(PEER, Net.Msg.BYE, 5, 3600.0)
	t.ok(float(big._of[PEER].strikes) == 0.0, "#547: what didn't fit is forgiven in time")


## Who hasn't said HELLO is heard in nothing else, and it is said once.
func _hello() -> void:
	var h := _host()
	h.game.lobby = true
	h._peers[PEER].ok = false
	h._on_packet(PEER, _msg(Net.Msg.PRESS, {"dev": "kb1", "p": ["join"]}))
	h._on_packet(PEER, _intent(h, 1))
	var early: bool = h._presses.is_empty() and not h._remote[ME].has
	h._peers[PEER].ok = true
	h._peers[PEER].who = "first"
	h._on_packet(PEER, _msg(Net.Msg.HELLO, {"proto": h.proto, "who": "second"}))
	h._on_packet(9, _msg(Net.Msg.PRESS, {"dev": "kb1", "p": ["join"]}))
	t.ok(early and h._peers[PEER].who == "first" and h._presses.is_empty() and not h.guard._of.has(9),
			"#547: before its HELLO a PC is not heard; it says it once; one that isn't here leaves nothing behind")
	_gone(h)


## A person's input without an aim never gets a bot's shots; the honest cases of one stay what they were.
func _aimless() -> void:
	var h := _host()
	var m: Match = h.game.m
	m.phase = Match.Phase.PLAY
	var s := m.skaters[ME]
	var none := {"aim": Vector3.ZERO, "flags": 2, "target": Vector3(0.0, 0.5, 26.0), "power": 1.0}
	# before its first intent: nothing is wanted, and nobody aims (a goalie is the AI's till then)
	var first := h.host_intent(ME)
	h._on_packet(PEER, _intent(h, 1, none))
	var it := h.host_intent(ME)
	t.ok(first != null and first.aim == Vector3.ZERO and not first.shoot and first.target == Vector3.ZERO,
			"#547: a skater whose PC hasn't sent anything yet stands and wants nothing")
	t.ok(it.aim.is_equal_approx(s.forward()) and it.target == Vector3.ZERO and it.power == 0.0 and it.held < 0.0 and it.shoot,
			"#547: input without an aim: straight ahead, no target, no power of its own")
	h._on_packet(PEER, _intent(h, 2, {"aim": Vector3(0.6, 0.0, 0.8)}))
	h.host_intent(ME)
	h._on_packet(PEER, _intent(h, 3, none))
	t.ok(h.host_intent(ME).aim.is_equal_approx(Vector3(0.6, 0.0, 0.8)), "#547: ... or the last aim it said")
	# with the puck, held as long: no shot leaves sooner than a person's
	m.give_puck(s)
	var shots := 0
	for k in 12:
		h._on_packet(PEER, _intent(h, 4 + k, none))
		var its := []
		its.resize(8)
		its[ME] = h.host_intent(ME)
		m.step(its)
		h.host_step(m.events)
		shots += m.events.filter(func(e: Dictionary) -> bool: return e.kind == "shot").size()
	t.ok(shots == 0 and s.has_puck and s.charge_t > 0.1, "#547: ... LT held winds the meter up as anybody's (%.2f s, %d shots)" % [s.charge_t, shots])
	# in its pause menu a PC sends no aim either: a bot plays, as ever, and its person again when it is back
	h._on_packet(PEER, _intent(h, 40, {"aim": Vector3.ZERO, "flags": 8}))
	var away := h.host_intent(ME)
	h._on_packet(PEER, _intent(h, 41))
	var back := h.host_intent(ME)
	t.ok(away == null and back != null and back.aim != Vector3.ZERO, "#547: away in the pause menu: a bot, then the person again")
	# back after a drop, before its first new intent: a bot plays on
	h._remote[ME].merge({"gone": false, "got": Time.get_ticks_msec() - 60000, "seq": -1, "drawn": -1, "lag": -1.0}, true)
	var dropped := h.host_intent(ME)
	h._on_packet(PEER, _intent(h, 1))
	t.ok(dropped == null and h.host_intent(ME) != null, "#547: back after a drop: a bot until its first intent, then the person")
	_gone(h)
	# a check's stand-in, a bot playing for a person, keeps its target, in a check only
	for on: bool in [true, false]:
		var f := _host("fake0")
		f.guard.stand_ins = on
		f._on_packet(PEER, _intent(f, 1, none))
		var fi := f.host_intent(ME)
		t.ok((fi.aim == Vector3.ZERO and fi.target != Vector3.ZERO and fi.power == 1.0) == on, "#547: a stand-in's own target counts in a check only (%s)" % on)
		_gone(f)


func _cameras() -> void:
	var h := _host()
	var s: Skater = h.game.m.skaters[ME]
	h._on_packet(PEER, _intent(h, 1))
	var said := s.pos + Vector3(0, 2.4, 0) - s.forward() * 5.4
	var near := h.host_intent(ME).aim_from.distance_to(said) < 0.01
	var put := []
	for from: Vector3 in [s.pos + Vector3(30, 2, 0), s.pos + Vector3(0, 60, 0), s.pos + Vector3(0, -5, 0), Vector3(1e9, 0, 0)]:
		h._on_packet(PEER, _intent(h, 2 + put.size(), {"from": from}))
		put.append(h.host_intent(ME).aim_from.distance_to(said) < 0.1)
	t.ok(near and put == [true, true, true, true], "#547: a camera counts where one can be, else the usual place behind the skater (%s)" % [put])
	# the furthest a person's own can be from where the host has them: at the Monk's burst, half a second behind
	var far := PlayerCam.LEAD_MAX + 6.0 + 0.5 * 14.0
	t.ok(far < NetGuard.CAM_FAR and NetGuard.camera_fits(s.pos + Vector3(far, 3.0, 0.0), s.pos), "#547: ... a person far behind keeps theirs (%.1f m)" % far)
	_gone(h)


## A person on another PC, the real Net at both ends: they carry the puck and let go of LT by the meter on their own screen, `wants` s
## into the hold, out by `hand` s. `line`: {up / down: ticks each way, jitter: ticks, loss: 0..1, stall: a packet in how many stops
## the line for a third of a second}. `claims`: another hold said than the one seen. Returns {saw: let-goes in a gold band on
## their screen, kept: those that were one on the host, shots, got: gold ones on the host, watch}.
func _play(line: Dictionary, wants: float, hand: float, ticks: int, seed_n: int, claims := -1.0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var h := _host()
	h.rtt = (line.up + line.down + line.jitter) / 60.0
	var m: Match = h.game.m
	m.phase = Match.Phase.PLAY
	m.practice = true      # (no clock)
	for s in m.skaters:
		if s.id != ME:
			m.benched[s.id] = true
			s.pos = Match.bench_spot(s.id, 1.0)
			s.no_pick = 1e9
	var c := Wire.new()
	c.game = Stub.new()
	c.game.players = [{"id": ME}]
	c.role = Net.Role.CLIENT
	h.match_started()
	var up := []
	var down := []
	var held_up := {"up": 0, "down": 0}
	var send := func(what: String, n: Wire, to: Array, now: int) -> void:
		if line.get("stall", 0) > 0 and rng.randi() % int(line.stall) == 0:
			held_up[what] = now + 20
		for p: Array in n.out:
			if p[1] or rng.randf() >= line.loss:
				to.append([maxi(now + int(line[what]) + rng.randi() % (int(line.jitter) + 1), int(held_up[what])), p[0]])
		n.out.clear()
	var out := {"saw": 0, "kept": 0, "shots": 0, "got": 0, "watch": h.watch, "cut": 0, "holds": 0}
	var lt := false
	var goal_t := 0.0
	var rest := 60
	var seen := -1.0
	var saws := []
	send.call("down", h, down, 0)
	for now in range(1, ticks):
		h.now = now / 60.0
		for q: Array in [[up, h, PEER], [down, c, 1]]:
			var due: Array = q[0].filter(func(p: Array) -> bool: return p[0] <= now)
			for p: Array in due:
				q[0].erase(p)
				(q[1] as Wire)._on_packet(q[2], p[1])
		# the host's tick
		var s := m.skaters[ME]
		if not s.has_puck and rest > 0 and s.can_act() and not lt:
			m.fetch_puck(s)
		var its := []
		its.resize(8)
		its[ME] = h.host_intent(ME)
		m.step(its)
		for e in m.events:
			if e.kind == "shot":
				out.shots += 1
				out.got += int(e.perfect)
				if not saws.is_empty():
					out.kept += int(saws.pop_front() and e.perfect)
		h.host_step(m.events)
		send.call("down", h, down, now)
		# the client's
		if c.game.m == null:
			continue
		c.client_advance()
		var me: Skater = c.game.m.skaters[ME]
		var it := Intent.new()
		var net := Rink.target_goal(me.team)
		it.aim_from = me.pos + Vector3(0.0, 2.4, 0.0) - me.forward() * 5.4
		it.aim = (Vector3(rng.randfn(0.0, 0.6), 0.7, net.z) - it.aim_from).normalized()
		rest -= 1
		if not lt and rest <= 0 and me.has_puck:
			lt = true
			goal_t = maxf(rng.randfn(wants, hand), 0.3)
			seen = -1.0
		elif lt:
			seen = me.charge_t if me.charge_t >= 0.0 else seen
			if seen >= goal_t - 0.5 * Match.DT:
				lt = false
				rest = 60 + rng.randi() % 30
				var saw := Match.held_perfect(float(c._held.get(ME, -1.0))) != ""
				if claims >= 0.0:
					c._held[ME] = claims
				out.saw += int(saw)
				saws.append(saw)
		it.shoot = lt
		c.send_intents({ME: it}, false)
		send.call("up", c, up, now)
	var one := FairWatch.say(h.watch.one(h._remote[ME].fair))
	out.merge({"say": one, "cut": one.holds.cut, "holds": one.holds.n, "dropped": not h._peers.has(PEER)}, true)
	_gone(h)
	_gone(c)
	return out


func _holds() -> void:
	var F := func(held: float, t_: float, behind: float, rtt: float) -> float: return NetGuard.fair_held(held, t_, behind, behind, rtt, 0.0, 0.0)
	t.ok(is_equal_approx(F.call(0.80, 0.95, 9.0, 0.08), 0.80) and is_equal_approx(F.call(0.78, 0.78, 0.0, 0.0), 0.78) and F.call(0.80, 1.20, 9.0, 0.08) > 1.0
			and F.call(0.80, 0.60, 0.0, 0.0) <= 0.6 and F.call(0.80, 1.20, 60.0, 0.0) > 0.99,
			"#547: a hold said by another PC counts as far as this PC's count and the measured lag allow it")
	# People by the meter on their own screen, over lines good and bad: what was gold there is gold here.
	var lines := {"next door": {"up": 1, "down": 1, "jitter": 0, "loss": 0.0}, "a usual line": {"up": 2, "down": 2, "jitter": 1, "loss": 0.01},
			"100 ms": {"up": 3, "down": 3, "jitter": 2, "loss": 0.02}, "200 ms, uneven": {"up": 6, "down": 6, "jitter": 4, "loss": 0.05},
			"wireless that stalls": {"up": 2, "down": 2, "jitter": 3, "loss": 0.05, "stall": 240}}
	for name: String in lines:
		var saw := 0
		var kept := 0
		var cut := 0
		var holds := 0
		var flags := {}
		for band: Vector2 in Match.PERFECT.values():
			for seed_n in 1:
				var r := _play(lines[name], (band.x + band.y) * 0.5, 0.02, 60 * 50, 5470 + seed_n)
				saw += r.saw
				kept += r.kept
				cut += r.cut
				holds += r.holds
				flags.merge(r.say.flags)
				if r.dropped:
					flags["dropped"] = true
		t.ok(saw >= 25 and kept >= saw * 0.97 and cut <= holds * 0.1 and flags.is_empty(),
				"#547: %s: %d of %d gold let-goes on their own screen are gold on the host; %d of %d holds put right %s" % [name, kept, saw, cut, holds, flags])
	# A hold that doesn't fit what the host counts and measures.
	for name: String in ["next door", "100 ms"]:
		var r := _play(lines[name], 1.1, 0.12, 60 * 70, 9, 0.8)
		t.ok(r.shots >= 20 and r.got <= r.shots * 0.1 and r.say.flags.has("holds"),
				"#547: %s: a hold that doesn't fit makes no gold shot (%d of %d), and is noted (%s)" % [name, r.got, r.shots, r.say.flags])


# --- #548 ---

## Made-up people: very steady hands over many long evenings stand out in nothing, what is evener than a hand does.
func _people_548() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 548
	var some := func(kind: String) -> FairWatch.One:
		var o := FairWatch.One.new()
		var tick := func(x: float) -> float: return roundf(x * 60.0) / 60.0
		for i in 40:
			var x := 0.0
			match kind:
				"quick eyes":      # reacts to the landing, as quick as anybody
					x = tick.call(maxf(rng.randfn(0.19, 0.03), 0.13))
				"by feel":         # taps with the drop, 0.025 s uneven, as late as keeps the jumps few
					x = tick.call(rng.randfn(0.05, 0.025))
				"even":
					x = tick.call(0.05 + rng.randf_range(-0.004, 0.004))
			if x < 0.0:
				o.jumps += 1
			else:
				FairWatch._add(o.taps, x)
			var hold: float = tick.call(0.7975 + (rng.randf_range(-0.004, 0.004) if kind == "even" else rng.randfn(0.0, 0.02)))
			o.tries += 1
			if Match.held_perfect(hold) == Match.SLAP:
				FairWatch._add(o.hits, hold - Match.PERFECT[Match.SLAP].x)
			# aiming low in either corner, or always at the same one
			var side := 1.0 if kind == "even" or rng.randf() < 0.7 else -1.0
			var off := 0.002 if kind == "even" else 0.05
			o.spots.append(Vector2(side * 1.3 + rng.randfn(0.0, off), 0.2 + rng.randfn(0.0, off)))
		o.holds = 40
		return o
	for kind: String in ["quick eyes", "by feel", "even"]:
		var flagged := {}
		var n := 1500 if kind != "even" else 100
		var gold := 0.0
		for i in n:
			var said := FairWatch.say(some.call(kind))
			gold += float(said.perfect["in"]) / float(said.perfect.n) / n
			for f: String in said.flags:
				flagged[f] = int(flagged.get(f, 0)) + 1
		if kind == "even":
			t.ok(flagged.get("draws", 0) >= 95 and flagged.get("perfect", 0) >= 95 and flagged.get("same_spot", 0) >= 95, "#548: evener than a hand: noted (%s of %d)" % [flagged, n])
		else:
			t.ok(flagged.values().all(func(k: int) -> bool: return k <= 1), "#548: the best hands (%s, %d%% gold), %d evenings: next to nothing noted (%s)" % [kind, roundi(gold * 100.0), n, flagged])
	# Few tries say nothing, however good.
	var few := FairWatch.One.new()
	for i in 6:
		FairWatch._add(few.taps, 0.05)
		FairWatch._add(few.hits, 0.04)
		few.spots.append(Vector2(1.0, 0.2))
	few.tries = 6
	t.ok((FairWatch.say(few).flags as Dictionary).is_empty(), "#548: six perfect tries say nothing")
	# The draw's times are the person's own, whatever the line: tapped 12 ticks after the landing on their screen.
	var times := []
	for behind: int in [2, 8, 20]:
		var w := FairWatch.new()
		var m := Match.new([Match.USUAL, Match.USUAL], ["realm", "greenskins"], {1: 0})
		m.phase = Match.Phase.FACEOFF
		m.drop = true
		m.draw_land_t = (12 + behind - 1) * Match.DT
		var it := Intent.new()
		it.aim = Vector3.FORWARD
		it.check = true
		w.used("x", m, m.skaters[int(m.draw_c[0])], it, behind)
		times.append(snappedf(w.one("x").taps[0] if w.one("x").taps.size() == 1 else -1.0, 0.001))
	t.ok(times == [0.2, 0.2, 0.2], "#548: lag is no part of a draw's time (%s)" % [times])


## An aim that is elsewhere for one tick and back; flicks, quick turns, shaky hands and lost packets are none.
func _twitches_548() -> void:
	var at := func(deg: float) -> Vector3: return Vector3(sin(deg_to_rad(deg)), 0.0, cos(deg_to_rad(deg)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var w := FairWatch.new()
	var yaw := 0.0
	var way := 0.0
	for k in 60 * 600:      # ten minutes of hard flicks, with packets lost
		if k % 40 == 0:
			way = rng.randf_range(-30.0, 30.0)
		if k % 40 < 6:
			yaw += way
		elif k % 40 < 12:
			yaw -= way
		yaw += rng.randfn(0.0, 0.8)
		if rng.randf() > 0.1:
			w.aim_of("hand", k, at.call(yaw))
		w.aim_of("other", k, at.call(20.0 if k % 300 == 150 else 0.0))
	t.ok(FairWatch.say(w.one("hand")).flags.is_empty() and w.one("other").twitches >= 100 and FairWatch.say(w.one("other")).flags.has("twitch"),
			"#548: ten minutes of flicks over a line that loses packets: %d twitches; one tick away and back: %d" % [w.one("hand").twitches, w.one("other").twitches])
