extends RefCounted
## Stands in for Steam in tests (#532): the functions and signals of GodotSteam's that scripts/net/steam_link.gd uses, by the
## same names, between games on this PC that share a folder. Started with --steam-fake=DIR,ID,NAME (SteamLink); every other
## ID in the folder is a friend. tools/steam_check.gd holds it to the real library's functions and signals.
##
## The folder: p_<id>: {name, state, app, lobby}; l_<lobby>: {owner, type, data: {}}; e_<id>_<n>: {sig, args}, a signal for that
## game's next run_callbacks (a test can drop one in: an invitation taken in Steam is "join_requested"). As Godot text.
## The lines are ENet on 127.0.0.1; c_<port>: {id}, whose game a line from that port is (fake_id). A game that is killed leaves its
## files behind: like Steam's own, its lobby is there for a while yet.

signal lobby_created(connect: int, lobby_id: int)
signal lobby_joined(lobby: int, permissions: int, locked: bool, response: int)
signal lobby_invite(inviter: int, lobby: int, game: int)
signal lobby_match_list(lobbies: Array)
signal lobby_data_update(success: int, lobby_id: int, member_id: int)
signal join_requested(lobby_id: int, steam_id: int)
signal join_game_requested(user: int, connect: String)
signal steam_server_disconnected(result: int)

const PORT := 21000

var dir := ""
var me := 0
var my_name := ""
var app := 0
var up := true                # Steam runs and somebody's signed in
var deaf := false             # it takes every question and answers none
var asked: Array = []         # everybody invited, for tests
var ids := {}                 # peer -> Steam id, for tests with made-up peers
var _n := 0
var _app_lobby := 0           # the lobby friends see
var _wanted := {}             # requestLobbyList's filters


func _init(p_dir: String, id: int, p_name: String) -> void:
	dir = p_dir
	me = id
	my_name = p_name


## (Windows doesn't put a file in the place of one another game is just reading, and for a moment there is none: again then, or what was
## said is lost, which Steam doesn't do.)
func put(file: String, d: Dictionary) -> bool:
	var f := FileAccess.open(dir.path_join("tmp_%d" % me), FileAccess.WRITE)
	f.store_string(var_to_str(d))
	f.close()
	for k in 100:
		if DirAccess.rename_absolute(dir.path_join("tmp_%d" % me), dir.path_join(file)) == OK:
			return true
		OS.delay_msec(1)
	return false


func take(file: String) -> Dictionary:
	for k in 4:
		var f := FileAccess.open(dir.path_join(file), FileAccess.READ)
		var d: Variant = str_to_var(f.get_as_text()) if f != null else null
		if d is Dictionary:
			return d
		OS.delay_msec(1)
	return {}


func tell(id: int, sig: String, args: Array) -> void:
	if deaf:
		return
	_n += 1
	put("e_%d_%d_%d" % [id, me, _n], {"sig": sig, "args": args})


func _here(lobby: int) -> void:
	put("p_%d" % me, {"name": my_name, "state": 1, "app": app, "lobby": lobby})


func steamInitEx(app_id: int = 0, _embed_callbacks: bool = false) -> Dictionary:
	if not up:
		return {"status": 2, "verbal": "Steam isn't running"}
	app = app_id
	_here(0)
	return {"status": 0, "verbal": ""}


func steamShutdown() -> void:
	DirAccess.remove_absolute(dir.path_join("p_%d" % me))


func run_callbacks() -> void:
	var mine := []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("e_%d_" % me):
			mine.append(f)
	mine.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	for f in mine:
		var e := take(f)
		DirAccess.remove_absolute(dir.path_join(f))
		if e.has("sig"):
			callv("emit_signal", [e.sig] + (e.args as Array))


func initRelayNetworkAccess() -> void:
	pass


func getPersonaName() -> String:
	return my_name


func getSteamID() -> int:
	return me


func getFriendCount(_friend_flags: int = 65535) -> int:
	return _friends().size()


func getFriendByIndex(friend_number: int, _friend_flags: int) -> int:
	return _friends()[friend_number]


func getFriendPersonaName(steam_id: int) -> String:
	return String(take("p_%d" % steam_id).get("name", ""))


func getFriendPersonaState(steam_id: int) -> int:
	return int(take("p_%d" % steam_id).get("state", 0))


func getFriendGamePlayed(steam_id: int) -> Dictionary:
	var p := take("p_%d" % steam_id)
	if int(p.get("app", 0)) == 0:
		return {}
	return {"id": int(p.app), "ip": "0.0.0.0", "game_port": 0, "query_port": 0, "lobby": int(p.get("lobby", 0))}


func _friends() -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("p_") and int(f.substr(2)) != me:
			out.append(int(f.substr(2)))
	out.sort()
	return out


func createLobby(lobby_type: int, _max_members: int = 2) -> void:
	if deaf:
		return
	_n += 1
	var id := me * 1000 + _n
	put("l_%d" % id, {"owner": me, "type": lobby_type, "data": {}})
	if lobby_type != 3:   # (invisible: friends don't see it)
		_app_lobby = id
		_here(id)
	tell(me, "lobby_created", [1, id])
	tell(me, "lobby_joined", [id, 0, false, 1])


func joinLobby(steam_lobby_id: int) -> void:
	var l := take("l_%d" % steam_lobby_id)
	tell(me, "lobby_joined", [steam_lobby_id, 0, false, 2 if l.is_empty() else 1])


func leaveLobby(steam_lobby_id: int) -> void:
	var l := take("l_%d" % steam_lobby_id)
	if int(l.get("owner", 0)) == me:
		DirAccess.remove_absolute(dir.path_join("l_%d" % steam_lobby_id))
		if steam_lobby_id == _app_lobby:
			_app_lobby = 0
			_here(0)


func setLobbyType(steam_lobby_id: int, lobby_type: int) -> bool:
	var l := take("l_%d" % steam_lobby_id)
	if int(l.get("owner", 0)) != me:
		return false
	l["type"] = lobby_type
	put("l_%d" % steam_lobby_id, l)
	return true


func addRequestLobbyListStringFilter(key_to_match: String, value_to_match: String, _comparison_type: int) -> void:
	_wanted[key_to_match] = value_to_match


func addRequestLobbyListDistanceFilter(_distance_filter: int) -> void:
	pass


func addRequestLobbyListResultCountFilter(_max_results: int) -> void:
	pass


## Public and invisible ones, never friends' own.
func requestLobbyList() -> void:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("l_"):
			var l := take(f)
			if int(l.get("type", 1)) in [2, 3] and _wanted.keys().all(func(k: String) -> bool: return String(l.data.get(k, "")) == _wanted[k]):
				out.append(int(f.substr(2)))
	_wanted = {}
	tell(me, "lobby_match_list", [out])


func getServerRealTime() -> int:
	return int(Time.get_unix_time_from_system())


func setLobbyJoinable(_steam_lobby_id: int, _joinable: bool) -> bool:
	return true


func setLobbyData(steam_lobby_id: int, key: String, value: String) -> bool:
	var l := take("l_%d" % steam_lobby_id)
	if l.is_empty():
		return false
	l.data[key] = value
	return put("l_%d" % steam_lobby_id, l)


func getLobbyData(steam_lobby_id: int, key: String) -> String:
	return String((take("l_%d" % steam_lobby_id).get("data", {}) as Dictionary).get(key, ""))


func requestLobbyData(steam_lobby_id: int) -> bool:
	tell(me, "lobby_data_update", [0 if take("l_%d" % steam_lobby_id).is_empty() else 1, steam_lobby_id, steam_lobby_id])
	return true


func inviteUserToLobby(steam_lobby_id: int, steam_id_invitee: int) -> bool:
	asked.append(steam_id_invitee)
	tell(steam_id_invitee, "lobby_invite", [me, steam_lobby_id, app])
	return true


func getConnectionRealTimeStatus(_connection: int, _lanes: int, _get_status: bool) -> Dictionary:
	return {"response": 1, "connection_status": {"ping": 0}}


# --- the lines (SteamLink asks for these instead of a SteamMultiplayerPeer) ---

func fake_host() -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	p.set_bind_ip("127.0.0.1")
	return _brisk(p) if p.create_server(PORT + me % 1000, 8) == OK else null


func fake_join(id: int) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	p.set_bind_ip("127.0.0.1")
	var from := 24000 + OS.get_process_id() % 16000
	put("c_%d" % from, {"id": me})
	return _brisk(p) if p.create_client("127.0.0.1", PORT + id % 1000, 0, 0, 0, from) == OK else null


## SteamMultiplayerPeer's get_steam_id_for_peer_id.
func fake_id(line: MultiplayerPeer, peer: int) -> int:
	if ids.has(peer):
		return ids[peer]
	var one: ENetPacketPeer = (line as ENetMultiplayerPeer).get_peer(peer)
	return int(take("c_%d" % one.get_remote_port()).get("id", 0)) if one != null else 0


## Notices a dead line within 8 s, near what Steam's do (ENet's own way: 30).
func _brisk(p: ENetMultiplayerPeer) -> ENetMultiplayerPeer:
	var line: WeakRef = weakref(p)
	p.peer_connected.connect(func(id: int) -> void:
		var one: ENetPacketPeer = (line.get_ref() as ENetMultiplayerPeer).get_peer(id)
		if one != null:
			one.set_timeout(32, 4000, 8000))
	return p
