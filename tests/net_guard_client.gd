extends SceneTree
## A made-up PC for tools/net_check.py --guard (#547): it connects to a host on this PC and doesn't behave as a game does, to see
## that the host goes on and hangs up on it. Not part of a build. Prints what became of it.
##   Godot_console.exe --headless --path . --script res://tests/net_guard_client.gd -- --port=N --way=noise|flood|early|silent

var _way := "noise"
var _port := 8400
var _peer := ENetMultiplayerPeer.new()
var _rng := RandomNumberGenerator.new()
var _t0 := 0
var _hello := false
var _in := false
var _sent := 0
var _since := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--way="):
			_way = a.trim_prefix("--way=")
		elif a.begins_with("--port="):
			_port = int(a.trim_prefix("--port="))
	_rng.seed = 547
	_peer.create_client("127.0.0.1", _port, 0, 0, 0, 0)
	_t0 = Time.get_ticks_msec()


func _send(type: int, d: Variant) -> void:
	var b := PackedByteArray([type])
	b.append_array(var_to_bytes(d))
	_put(b)


func _put(b: PackedByteArray) -> void:
	_peer.set_target_peer(1)
	_peer.put_packet(b)
	_sent += 1


func _process(_dt: float) -> bool:
	_peer.poll()
	var secs := (Time.get_ticks_msec() - _t0) / 1000.0
	if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED or secs > 60.0:
		print("guard: %s: in %s, %s after %d messages, %.1f s" % [_way, _in, "still there" if secs > 60.0 else "hung up on", _sent, (Time.get_ticks_msec() - _since) / 1000.0])
		return true
	if _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		_since = Time.get_ticks_msec()
		return false
	while _peer.get_available_packet_count() > 0:
		var p := _peer.get_packet()
		if p.size() > 0 and p[0] == Net.Msg.WELCOME:
			_in = true
	if not _hello and _way in ["noise", "flood"]:
		_hello = true
		_send(Net.Msg.HELLO, {"proto": Net.PROTO, "build": Net.build_id(), "who": "odd " + _way, "run": _way, "devs": ["kb1"], "name": ""})
	match _way:
		"noise":       # nothing that is a message
			if _in and _sent < 200:
				var b := PackedByteArray()
				for i in 1 + _rng.randi() % 80:
					b.append(_rng.randi() % 256)
				_put(b)
				_send(Net.Msg.TOUR_ASK, {"dev": 5, "buy": "x", "role": [1, 2], "take": {}})
		"flood":       # proper ones, far too many
			if _in:
				for i in 60:
					_send(Net.Msg.PRESS, {"dev": "kb1", "p": ["left"]})
		"early":       # all but a HELLO
			if _sent < 2000:
				_send(Net.Msg.PRESS, {"dev": "kb1", "p": ["join"]})
	return false
