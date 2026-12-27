class_name LogShare
extends Node
## Sends match logs to the developers (#399, the owner: "Collect play logs from every friend who installs (ask first)"),
## for balancing the game from real play rather than bots. Only for a person who said yes: the first launch of a build
## that can upload asks once (Menus' "share" screen, ASK_TEXT), and Settings' "Share match logs" row changes it. Off
## until answered.
##
## What goes: after each match with a person in it (PlayLog only logs those, never bot-only matches) and on quit for the
## match still open, that match's lines of the play log (the session line first, its args with any path taken out),
## gzipped, as one file attachment, with a one-line message (message_for: the build stamp, this install's random id,
## the match's number and length, practice or match). Every line goes through scrub() first: home folder paths, the
## user's and the PC's names, email addresses and IP addresses come out (tools/privacy_check.py's rules). A file stays
## under PART_MAX: a bigger match is split in parts (each with the session line), a part still too big is skipped with
## a note in the next part's message.
##
## How: the match's file is made off the main thread (WorkerThreadPool) into user://log_outbox/ (two files a match
## part: <name>.jsonl.gz and <name>.json with its message), then this node posts the oldest one at a time with an
## HTTPRequest on its own thread to a Discord webhook. Sent ones are deleted; a failure leaves the queue as it is until
## the next launch. The outbox is capped at OUTBOX_MAX (oldest dropped). Turning sharing off empties it.
##
## Where to: the webhook's address is a secret, never in the repo (it's public). The release workflow writes it from the
## GitHub Actions secret FROSTBREAK_LOG_WEBHOOK into res://log_hook.txt (git ignores it; export_presets.cfg packs it);
## without that file (dev runs, forks, a build without the secret) nothing is ever queued or sent and nobody is asked.
## Nothing prints or logs the address: messages say "the log upload".
##
## A collector instead (#555): when the file's text is "collector <https address>", each file goes to a small service of
## our own (docs/launch/log-collection.md; tools/log_collector.py is one to test against) as it is: a POST of the gzip,
## its name and message in headers. That address is no secret: the service only takes match logs, checks them and shows
## nobody anything. It can refuse one file for good (REFUSED: dropped) or say it's closed (410: the queue is emptied).
##
## Only this PC's own people (#555): in an online match the host's log also has the others' controls; those lines
## (own_line) stay in the host's log on its PC and are never sent.
##
## Never in tests and tool runs (anything after `--`): tests set `testing` and point `outbox` and `hook_override`
## somewhere of their own (tests/sim_tests.gd, _log_share).

const HOOK_FILE := "res://log_hook.txt"
const OUTBOX := "user://log_outbox"
const ID_FILE := "user://install_id.txt"
const PART_MAX := 8000000       # bytes a file (Discord takes 10 MB from a webhook)
const OUTBOX_MAX := 50000000    # bytes the queue keeps at most (oldest dropped)
const KEEP_DAYS := 30           # a file waiting longer than this is dropped, not sent
const COLLECTOR := "collector " # the address file's text begins with this: a service of our own, not a webhook
const REFUSED := [400, 413, 415, 422]   # a collector's answers for "never this file"
const GONE := 410               # ... and for "no more logs, thank you"
## The lines that hold a person's controls or say how they play, by whose they are (own_line).
const PERSONAL := {"in": "who", "ls": "who", "fake": "who", "release": "who", "p": "id"}
const ASK_TITLE := "MATCH LOGS"
const ASK_TEXT := "Send match logs to the developers to help balance the game? They hold your inputs, game settings and what happened in matches, never your name or files."
## Names that aren't a person's (a Steam Deck's user is "deck"): never scrubbed as one.
const NOBODY := ["deck", "user", "users", "admin", "public", "default", "runner", "root", "steam", "home", "player"]

static var testing := false        # tests: act as a plain launch
static var hook_override := ""     # tests: the address
static var outbox := OUTBOX
static var part_max := PART_MAX
static var outbox_max := OUTBOX_MAX
static var sent := 0               # this launch's uploads that went
static var failed := 0             # ... and that didn't
static var status := ""            # the last thing that happened, for tools ("the log upload: ...")
static var _node: LogShare = null
static var _id := ""
static var _names := []            # this PC's user and machine names (scrub)

var _http: HTTPRequest = null
var _busy := ""                    # the file on its way ("" none)
var _stopped := false              # a failure this launch: no more tries till the next one


## A plain launch of the game (no user args), or a test acting as one.
static func plain_launch() -> bool:
	return testing or OS.get_cmdline_user_args().is_empty()


## The webhook's address, "" when this build hasn't one (or this isn't a plain launch). Never print it.
static func hook() -> String:
	if hook_override != "":
		return hook_override.trim_prefix(COLLECTOR)
	var url := _hook_text().trim_prefix(COLLECTOR).strip_edges()
	return url if url.begins_with("https://") else ""


## Whether the address is a collector's (#555), not a webhook's.
static func to_collector() -> bool:
	return (hook_override if hook_override != "" else _hook_text()).begins_with(COLLECTOR)


static func _hook_text() -> String:
	if not plain_launch() or not FileAccess.file_exists(HOOK_FILE):
		return ""
	return FileAccess.get_file_as_string(HOOK_FILE).strip_edges()


## Whether a line of the log may be sent: not another PC's person's controls (they said yes or no on their own PC).
## people: {skater id: device name}, as PlayLog has them ("net...": another PC's).
static func own_line(d: Dictionary, people: Dictionary) -> bool:
	var k := String(d.get("kind", ""))
	if k == "fair" and String(d.get("side", "")) == "host":
		return false   # (#548's notes on how the others play are for the host's own PC)
	if not PERSONAL.has(k):
		return true
	return not String(people.get(int(d.get(PERSONAL[k], -1)), "")).begins_with("net")


## Whether this build can upload at all (it has the address, and this is a plain launch).
static func available() -> bool:
	return hook() != ""


## Whether a match's log goes: the build can upload and the person said yes.
static func on() -> bool:
	return available() and bool(Settings.val("share_logs"))


## The first launch of a build that can upload, never answered: ask (Menus.ask_share).
static func should_ask() -> bool:
	return available() and not bool(Settings.val("share_asked"))


## The person's answer (the ask screen, or the Settings row): saved; off empties the queue.
static func answer(yes: bool) -> void:
	Settings.put("share_asked", true)
	Settings.put("share_logs", yes)
	Settings.save()
	changed()


## Sharing was turned on or off: off empties the queue, on sends what waits.
static func changed() -> void:
	if not bool(Settings.val("share_logs")):
		clear_outbox()
	elif _node != null and is_instance_valid(_node):
		_node.kick()


## Game puts one in the tree as it starts; it sends what waits from before (the next launch's retry).
static func begin(parent: Node) -> LogShare:
	var n := LogShare.new()
	n.name = "LogShare"
	parent.add_child(n)
	return n


func _ready() -> void:
	_node = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	kick.call_deferred()


func _exit_tree() -> void:
	if _node == self:
		_node = null


# --- a match's log into the queue ---------------------------------------------------------------------------------

## PlayLog, as a match it logged ends: its lines (the session line first). meta: n, dur (s), practice, drill. On quit
## (now) it's done here and then, else off the main thread; either way it waits in the outbox for this node.
static func match_done(lines: PackedStringArray, meta: Dictionary, now := false) -> void:
	if not on() or lines.size() < 2:
		return
	var job := func() -> void:
		queue(lines, meta)
		LogShare._kick_later.call_deferred()
	if now or testing:
		job.call()
	else:
		WorkerThreadPool.add_task(job, false, "the log upload")


static func _kick_later() -> void:
	if _node != null and is_instance_valid(_node):
		_node.kick()


## Scrubs, gzips and writes a match's log into the outbox (split under part_max), then trims the outbox. Returns the
## names queued (without extension).
static func queue(lines: PackedStringArray, meta: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if not on():
		return out
	if DirAccess.make_dir_recursive_absolute(outbox) != OK:
		status = "the log upload: can't make its outbox"
		return out
	var clean := scrub("\n".join(lines)).split("\n")   # (once over the whole match: a JSON line has no newline in it)
	var parts := split(clean, part_max)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var base := "%s_%s_m%d" % [stamp, install_id().left(8), int(meta.get("n", 0))]
	var skipped := 0
	for i in parts.size():
		var gz: PackedByteArray = parts[i]
		if gz.is_empty():
			skipped += 1
			continue
		var name := base if parts.size() == 1 else "%s_p%dof%d" % [base, i + 1, parts.size()]
		var msg := message_for(meta, i + 1, parts.size(), skipped)
		skipped = 0
		var f := FileAccess.open(outbox.path_join(name + ".jsonl.gz"), FileAccess.WRITE)
		if f == null:
			status = "the log upload: can't write its outbox"
			return out
		f.store_buffer(gz)
		f.close()
		var j := FileAccess.open(outbox.path_join(name + ".json"), FileAccess.WRITE)
		if j != null:
			j.store_string(JSON.stringify({"message": msg, "file": name + ".jsonl.gz"}))
			j.close()
		out.append(name)
	trim()
	return out


## The lines gzipped, as one file if it fits under `cap` bytes, else in parts by lines (each with the first line, the
## session's, so it stands alone). A part still too big after halving is an empty array (skipped).
static func split(lines: PackedStringArray, cap: int) -> Array:
	var gz := "\n".join(lines).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	if gz.size() <= cap or lines.size() < 3:
		return [gz if gz.size() <= cap else PackedByteArray()]
	var head := lines[0]
	var body := lines.slice(1)
	var k := int(ceil(float(gz.size()) / (cap * 0.85)))
	var out := []
	for i in k:
		var a := body.size() * i / k
		var b := body.size() * (i + 1) / k
		var part := PackedStringArray([head])
		part.append_array(body.slice(a, b))
		var pz := "\n".join(part).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
		if pz.size() <= cap:
			out.append(pz)
		elif b - a >= 4:
			out.append_array(split(part, cap))   # (halved again: splits that one in parts of its own)
		else:
			out.append(PackedByteArray())
	return out


## The one line sent with a file: build, install, match, length, practice or match. Nothing personal, no address.
static func message_for(meta: Dictionary, part := 1, parts := 1, skipped := 0) -> String:
	var build := PlayLog._build()
	var dur := float(meta.get("dur", 0.0))
	var what := "match"
	if bool(meta.get("practice", false)):
		what = "practice" + (" (%s)" % String(meta.drill) if String(meta.get("drill", "")) != "" else "")
	var s := "Frostbreak %s | install %s | %s %d | %d:%02d" % [("build " + build) if build != "" else "dev",
			install_id().left(8), what, int(meta.get("n", 0)), int(dur) / 60, int(dur) % 60]
	if parts > 1:
		s += " | part %d of %d" % [part, parts]
	if skipped > 0:
		s += " | %d part%s before this one skipped (too big)" % [skipped, "" if skipped == 1 else "s"]
	return scrub(s)


## A random id made on the first run (not the PC's name): the owner tells installs apart by it.
static func install_id() -> String:
	if _id != "":
		return _id
	if FileAccess.file_exists(ID_FILE):
		_id = FileAccess.get_file_as_string(ID_FILE).strip_edges()
	if _id.length() < 8 or not _id.is_valid_hex_number():
		var c := Crypto.new()
		_id = c.generate_random_bytes(8).hex_encode()
		if plain_launch() and not testing:
			var f := FileAccess.open(ID_FILE, FileAccess.WRITE)
			if f != null:
				f.store_string(_id)
	return _id


## The outbox's files waiting, oldest first (names without extension).
static func waiting() -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(outbox):
		return out
	for f in DirAccess.get_files_at(outbox):
		if f.ends_with(".jsonl.gz"):
			out.append(f.trim_suffix(".jsonl.gz"))
	out.sort()   # (names start with the date and time)
	return out


## Bytes the outbox holds.
static func outbox_size() -> int:
	var n := 0
	if DirAccess.dir_exists_absolute(outbox):
		for f in DirAccess.get_files_at(outbox):
			var h := FileAccess.open(outbox.path_join(f), FileAccess.READ)
			if h != null:
				n += h.get_length()
	return n


## Drops the files older than KEEP_DAYS, then the oldest until the outbox is under outbox_max.
static func trim() -> void:
	var oldest := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) - KEEP_DAYS * 86400).left(10)
	for n in waiting():
		if n.left(10) < oldest:
			_remove(n)
	var names := waiting()
	var size := outbox_size()
	var i := 0
	while size > outbox_max and i < names.size():
		size -= _remove(names[i])
		i += 1


static func clear_outbox() -> void:
	for n in waiting():
		_remove(n)


static func _remove(name: String) -> int:
	var gone := 0
	for ext in [".jsonl.gz", ".json"]:
		var p := outbox.path_join(name + ext)
		var h := FileAccess.open(p, FileAccess.READ)
		if h != null:
			gone += h.get_length()
			h.close()
		DirAccess.remove_absolute(p)
	return gone


# --- privacy ------------------------------------------------------------------------------------------------------

## A line with the person's own details taken out: home folder paths ("<home>"), the user's and the PC's names
## ("<name>"), email addresses ("<email>"), IP addresses ("<ip>"). tools/privacy_check.py's rules.
static func scrub(s: String) -> String:
	var re := RegEx.new()
	re.compile("(?i)(?:[a-z]:(?:\\\\{1,4}|/)users(?:\\\\{1,4}|/)|(?<![\\w.])/(?:home|users)/)[^\\\\/\"\\s]+")
	s = re.sub(s, "<home>", true)
	re.compile("[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)*\\.[A-Za-z]{2,}")
	s = re.sub(s, "<email>", true)
	re.compile("\\b\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\b")
	s = re.sub(s, "<ip>", true)
	for n in names():
		re.compile("(?i)(?<![A-Za-z0-9])" + _escape(n) + "(?![A-Za-z0-9])")
		s = re.sub(s, "<name>", true)
	return s


## This PC's user and machine names (the environment's, and the home folder's), 4 letters or more, not NOBODY's.
static func names() -> Array:
	if not _names.is_empty():
		return _names
	var out := []
	for k in ["USERNAME", "USER", "LOGNAME", "COMPUTERNAME", "HOSTNAME", "USERDOMAIN"]:
		out.append(OS.get_environment(k))
	for k in ["USERPROFILE", "HOME"]:
		out.append(OS.get_environment(k).replace("\\", "/").trim_suffix("/").get_file())
	for n in out:
		var s := String(n).strip_edges()
		if s.length() >= 4 and not s.to_lower() in NOBODY and not s in _names:
			_names.append(s)
	return _names


static func _escape(s: String) -> String:
	var out := ""
	for c in s:
		out += ("\\" + c) if c in "\\^$.|?*+()[]{}-/" else c
	return out


## A command line's args with any path taken out ("--log-dir=<path>"), for what's sent.
static func safe_args(args: Variant) -> Array:
	var out := []
	for a in args:
		var s := String(a)
		var k := s.find("=")
		var v := s.substr(k + 1) if k >= 0 else s
		if "/" in v or "\\" in v or (v.length() > 1 and v[1] == ":"):
			s = (s.left(k + 1) if k >= 0 else "") + "<path>"
		out.append(s)
	return out


# --- sending ------------------------------------------------------------------------------------------------------

## Sends the oldest file waiting, if sharing is on and nothing is on its way.
func kick() -> void:
	if _busy != "" or _stopped or not on():
		return
	trim()
	var list := waiting()
	if list.is_empty():
		return
	var name := list[0]
	var gz := FileAccess.get_file_as_bytes(outbox.path_join(name + ".jsonl.gz"))
	var msg := ""
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(outbox.path_join(name + ".json")))
	if meta is Dictionary:
		msg = String(meta.get("message", ""))
	if gz.is_empty() or gz.size() > part_max:
		_remove(name)   # (nothing to send, or too big for the webhook: it would fail every launch)
		kick.call_deferred()
		return
	if _http == null:
		_http = HTTPRequest.new()
		_http.use_threads = true
		_http.timeout = 60.0
		add_child(_http)
		_http.request_completed.connect(_done)
	if to_collector():
		var e := _http.request_raw(hook(), collector_headers(msg, name + ".jsonl.gz"), HTTPClient.METHOD_POST, gz)
		if e != OK:
			_fail("couldn't start (%d)" % e)
			return
		_busy = name
		return
	var boundary := "frostbreak" + Crypto.new().generate_random_bytes(12).hex_encode()
	var body := body_for(msg, name + ".jsonl.gz", gz, boundary)
	var err := _http.request_raw(hook(), ["Content-Type: multipart/form-data; boundary=" + boundary,
			"User-Agent: Frostbreak (match logs)"], HTTPClient.METHOD_POST, body)
	if err != OK:
		_fail("couldn't start (%d)" % err)
		return
	_busy = name


## A collector's post: the file is the body; its name and the one-line message go along as headers.
static func collector_headers(msg: String, file: String) -> PackedStringArray:
	return PackedStringArray(["Content-Type: application/gzip", "User-Agent: Frostbreak (match logs)",
			"X-Frostbreak-File: " + file, "X-Frostbreak-Note: " + msg.replace("\r", " ").replace("\n", " ").left(200)])


## A Discord webhook post: payload_json (the message, no mentions) and the file.
static func body_for(msg: String, file: String, data: PackedByteArray, boundary: String) -> PackedByteArray:
	var payload := JSON.stringify({"content": msg, "allowed_mentions": {"parse": []}})
	var b := PackedByteArray()
	b.append_array(("--%s\r\nContent-Disposition: form-data; name=\"payload_json\"\r\nContent-Type: application/json\r\n\r\n%s\r\n"
			% [boundary, payload]).to_utf8_buffer())
	b.append_array(("--%s\r\nContent-Disposition: form-data; name=\"files[0]\"; filename=\"%s\"\r\nContent-Type: application/gzip\r\n\r\n"
			% [boundary, file]).to_utf8_buffer())
	b.append_array(data)
	b.append_array(("\r\n--%s--\r\n" % boundary).to_utf8_buffer())
	return b


func _done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var name := _busy
	_busy = ""
	if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300:
		_remove(name)
		sent += 1
		status = "the log upload: sent %d" % sent
		kick()
	elif result == HTTPRequest.RESULT_SUCCESS and to_collector() and code == GONE:
		clear_outbox()
		_fail("closed; nothing more is sent")
	elif result == HTTPRequest.RESULT_SUCCESS and to_collector() and code in REFUSED:
		_remove(name)
		failed += 1
		status = "the log upload: one file refused (HTTP %d), dropped" % code
		kick()
	else:
		_fail("failed (result %d, HTTP %d); kept for the next launch" % [result, code])


func _fail(why: String) -> void:
	failed += 1
	_stopped = true
	status = "the log upload: " + why
	push_warning(status)
