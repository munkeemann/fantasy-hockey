class_name Updater
extends Node
## The in-game updater (#9, the owner: "create a simple update function so that the game downloads the latest version
## when out of date with github"), ported from Slampipe's. In a release build it asks GitHub 2 s after the start
## which release is the newest: on a thread (or Windows' curl.exe, a separate program), with a timeout, so the menus and
## matches never wait, and a failure says nothing. It asks again now and then while the front menu is up (RECHECK) and
## when an online join fails because the two games are different versions (Net, ASK_GAP; #350), but never while a match is
## on: such a question waits for the menus (ASK_ON). When the release has a higher build number than this build, the front
## menu offers UPDATE (scripts/view/update_button.gd); a press downloads the release's archive for this system
## (the Windows zip, or on the Steam Deck the Linux .tar.gz, #237), checks its size and SHA-256, puts its files in place
## of this build's (scripts/update_install.gd) and on Windows restarts into the new build (once the front menu shows: a
## match is never cut short). On the Deck it doesn't restart itself: started from inside the game the new build would
## run outside Steam's view of it (and could lose the Deck's controller layout), so the front menu says to quit and
## start Frostbreak again from Steam (as Slampipe does).
##
## Which build is which: an exported build carries res://build_stamp.txt, "<build number> <commit>[+changes]
## <YYYY-MM-DD> [<the rules' fingerprint>]" (tools/build_win.py writes it for the export; the build number is the commit
## count of what was built, so every later master build has a higher one; the fingerprint is online play's: Net), and
## every release carries frostbreak-build.json (written beside the zip by the same tool) with the same. Without that file, the number in the release's tag (build-<N>). Only the newest
## release counts: whether this build's own release is still there makes no difference. The installer in a release
## (Frostbreak-Setup.exe) is for people who don't have the game: the updater never takes it.
## A run from the editor or play.bat (not an exported build: no stamp) is "off": it never asks and never touches a file.
## So is a build made for Steam (#559, "Let Steam handle updates in the Steam build"; by_steam): its stamp ends in the word
## "steam" (tools/build_win.py --steam, build_deck.py --steam). Steam updates it: no question, no button, no download, no
## file of the game's touched, whatever is asked on the command line.
##
## Sends nothing about the player: one GET to the GitHub API with the User-Agent "Frostbreak-updater", then the
## downloads. The repo is public, so no token.
##
## state: "off" (a dev run, a Steam build), "idle", "checking", "available", "none" (up to date), "older" (this build is newer than the
## release), "unknown" (the release doesn't say which build it is), "error" (the check failed: message says why),
## "downloading", "installing", "done" (installed: the new build starts next), "failed" (message says why; the game is
## as it was). `changed` fires on every change.
##
## Command line (after --), for tests (tools/update_check.py); nothing here is needed to play:
##   --update-url=URL       the release to ask about (default: GitHub's latest for munkeemann/fantasy-hockey)
##   --update-check         headless, no game: print this build, the release and the verdict, then quit (0, or 1 when
##                          the check failed); first deletes what an update left, waiting for the old game to close
##   --update-now           headless, no game: check, download and install without asking (exit 0 when installed, and
##                          it starts the new build headless with --update-check; 1 when it failed; 2 when there was
##                          nothing to install)
##   --update-menu[=press]  headless: the real game on its front menu with the start's own quiet check; prints what the
##                          front menu offers and the longest frame while the check waited, then quits. =press also
##                          presses UPDATE as a person would: download, install, restart into the new build
##   --update-patience=S    seconds a silent server gets (the check's answer, a stalled download): tests of slow servers
##   --update-curl          fetch with Windows' curl.exe from the start (as after a failed secure connection)
##   --update-platform=windows|linux, --update-target=PATH   install as on that system onto that file (testing the
##                          Steam Deck's install on Windows, in a fake folder)
##   --updated              this start follows an update. (A windowed restart says so with --frostbreak-updated before
##                          the --: with no user args the game still reads and saves the player's settings.)

signal changed

const API_URL := "https://api.github.com/repos/munkeemann/fantasy-hockey/releases/latest"
const PLAY_PAGE := "https://munkeemann.github.io/fantasy-hockey/play/"   # the page friends get (docs/play/)
const AGENT := "Frostbreak-updater"
const STAMP := "res://build_stamp.txt"
const STEAM_WORD := "steam"    # in the stamp: Steam updates this build (tools/build_win.py STEAM_WORD)
const INFO_NAME := "frostbreak-build.json"
## Each system's download in a release: Frostbreak-windows-build-<N>.zip, Frostbreak-steamdeck-build-<N>.tar.gz.
const ASSETS := {"windows": ["Frostbreak-windows-", ".zip"], "linux": ["Frostbreak-steamdeck-", ".tar.gz"]}
const UPDATED_FLAG := "--frostbreak-updated"
const START_DELAY := 2.0       # s after the start before the check
const API_TIMEOUT := 15.0      # s for GitHub's answer
const STALL := 30.0            # s without a byte: the download has stalled
## GitHub answers 60 questions an hour from one address (a home's PCs share one), and each check is one.
const RECHECK := 1200.0        # s since the last check before the front menu asks again
const ASK_GAP := 120.0         # s between checks at least when a join was turned away
const FRESH := 300.0           # s: an answer older than this is asked again as UPDATE is pressed (its files may be gone
							   # since: a newer release out, the old one deleted)
const ASK_ON := ["front", "play", "learn", "join", "lobby", "party", "notice"]   # the menu screens a put-off check may be asked on
const CLEANUP_AT := [1.0, 3.0, 6.0, 12.0, 20.0]   # s: tries again while the old game is still closing

var state := "off"
var mine := {}                 # this build: parse_stamp() {build, commit, date}; {} in a dev run
var release := {}              # parse_release(), with frostbreak-build.json's build, commit and date
var message := ""              # plain words: why it failed, or what happens now
var api_url := API_URL
var target := ""               # the file the new build goes onto: this build's own program
var platform := ""             # "windows" / "linux" (the Steam Deck); "": can't update here
var downloaded := 0            # bytes so far
var total := 0                 # bytes in all
var updated := false           # this start follows an update
var headless_mode := ""        # "check" / "now" (the command line's) or ""
var menu_test := ""            # --update-menu: "look" / "press", else ""
var api_timeout := API_TIMEOUT
var stall_limit := STALL
var longest_frame := 0.0       # s: the longest frame while a check or download was under way (tests)
var asks := false              # it checks by itself (not headless, unless a test wants it)
var wanted := false            # UPDATE was pressed and the newest release is being looked up first
var dry_run := false           # tests: restart() only counts
var restarts := 0
## Fetch with Windows' own curl.exe instead of Godot's HTTPRequest: after Godot's secure connection fails on Windows
## (an antivirus that checks HTTPS, like Avast's Web Shield, signs GitHub's pages with its own root certificate, which
## Windows trusts and Godot's TLS can't read), after a download dropped half way, or with --update-curl.
var use_curl := false

var _http: HTTPRequest
var _step := ""                # what's being fetched: "api", "info", "download"
var _url := ""
var _file := ""                # (a download's file)
var _curl_pid := -1
var _curl_out := ""            # where curl writes the body
var _curl_head := ""           # and the headers (the status line)
var _poll_t := 0.0
var _thread: Thread
var _stall_t := 0.0
var _last_bytes := 0
var _t := 0.0
var _checked_at := 0.0         # _now() at the last check (at first: at the start)
var _ask_at := -1.0            # a check put off till then (look_again); -1: none
var _cleaned := true
var _cleanup_i := 0
var _said := -1                # headless: the last progress quarter printed
var _menu_reported := false


## Only the updater runs (no game): boot.gd asks before starting the game.
static func runs_alone() -> bool:
	var a := OS.get_cmdline_user_args()
	return "--update-check" in a or "--update-now" in a


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.max_redirects = 8
	_http.request_completed.connect(_on_done)
	add_child(_http)
	begin(OS.get_cmdline_user_args())
	if headless_mode != "":
		run_headless.call_deferred()
	else:
		check_soon()


## At the start: this build, the command line's overrides, and what's left from an update. A dev run and a Steam build stay
## "off".
func begin(args: PackedStringArray) -> void:
	mine = this_build()
	platform = system_name()
	target = OS.get_executable_path()
	updated = UPDATED_FLAG in OS.get_cmdline_args()
	for a in args:
		if a.begins_with("--update-url="):
			api_url = a.substr(13)
		elif a.begins_with("--update-platform="):
			platform = a.substr(18)
		elif a.begins_with("--update-target="):
			target = a.substr(16).replace("\\", "/")
		elif a == "--updated":
			updated = true
		elif a == "--update-check":
			headless_mode = "check"
		elif a == "--update-now":
			headless_mode = "now"
		elif a == "--update-menu" or a == "--update-menu=look":
			menu_test = "look"
		elif a == "--update-menu=press":
			menu_test = "press"
		elif a.begins_with("--update-patience="):
			api_timeout = maxf(a.substr(18).to_float(), 1.0)
			stall_limit = api_timeout
		elif a == "--update-curl":
			use_curl = curl_path() != ""
	asks = headless_mode == "" and (DisplayServer.get_name() != "headless" or menu_test != "")
	_checked_at = _now()
	_set_state("idle" if enabled() else "off")
	if enabled():
		_cleaned = UpdateInstall.cleanup(OS.get_executable_path())
	if enabled() or by_steam():
		DisplayServer.window_set_title("Frostbreak  (build %d)" % int(mine.build))


## Tools and tests: act as a build with this stamp, installing onto `onto` (never this program).
func setup(stamp: Dictionary, onto: String, system: String = "windows") -> void:
	mine = stamp.duplicate()
	target = onto
	platform = system
	release = {}
	message = ""
	wanted = false
	_checked_at = _now()
	_set_state("idle" if enabled() else "off")


## Seconds since the game started, by the clock (also while nothing is drawn).
func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func since_check() -> float:
	return _now() - _checked_at


func enabled() -> bool:
	return int(mine.get("build", 0)) > 0 and platform in ASSETS and target != "" and not by_steam()


## Steam keeps this build up to date (#559), so nothing here ever does.
func by_steam() -> bool:
	return bool(mine.get("steam", false))


## "windows", "linux" (the Steam Deck: Godot's Linux build) or "" for this computer.
static func system_name() -> String:
	return {"Windows": "windows", "Linux": "linux"}.get(OS.get_name(), "")


## After an update the game starts the new build itself only on Windows; on the Deck the person quits and starts it
## from Steam.
func restarts_itself() -> bool:
	return platform == "windows"


## The person's words for this system's download.
func system_words() -> String:
	return "Steam Deck" if platform == "linux" else "Windows"


func busy() -> bool:
	return state in ["checking", "downloading", "installing"]


## The start's check: a moment later, quietly. Never headless (tools and checks), unless a test asks (--update-menu).
func check_soon() -> void:
	if enabled() and asks:
		get_tree().create_timer(START_DELAY).timeout.connect(check)
	elif by_steam() and menu_test != "":
		get_tree().create_timer(START_DELAY).timeout.connect(_after_check)   # (--update-menu: says what the front menu shows)


## Asks again unless the last check was under `gap` s ago or a match is on: then, when `later`, as soon as it's that long
## ago and the menus are back. Nothing to ask while an update is offered, on its way or in, and never in a dev run.
func look_again(gap: float, later: bool = true) -> void:
	if not asks or not enabled() or not state in ["idle", "none", "older", "unknown", "error"]:
		return
	if since_check() >= gap and _between_games():
		check()
	elif later:
		_ask_at = maxf(_checked_at + gap, 0.0)


## No match is on (starting curl.exe, _curl_fetch, can hold up a frame). Without the menus (tools): yes.
func _between_games() -> bool:
	var menus := get_tree().get_first_node_in_group("menus")
	return menus == null or String(menus.get("screen")) in ASK_ON


## Asks GitHub for the newest release.
func check() -> void:
	if busy() or by_steam() or (not enabled() and headless_mode == ""):
		return
	message = ""
	longest_frame = 0.0
	_checked_at = _now()
	_ask_at = -1.0
	_set_state("checking")
	_fetch(api_url, "api")


## The release's download for this system ({} if it has none).
func asset() -> Dictionary:
	return release.get("asset", {})


## Download and install the newest release (the front menu's UPDATE). An answer that's no longer fresh, or a failed try,
## is looked up again first: releases come often and the old ones are deleted, and a download that's gone would fail
## every time. When that look-up fails (GitHub answers 60 an hour to one address), the release it knew is tried anyway.
func install() -> void:
	if not (state in ["available", "failed"]) or not enabled():
		return
	if state == "failed" or since_check() > FRESH:
		wanted = true
		check()
		return
	_download()


func _download() -> void:
	var a := asset()
	if a.is_empty():
		return
	var why := UpdateInstall.prepare(target, int(a.size))
	if why != "":
		_failed(why)
		return
	message = ""
	downloaded = 0
	total = int(a.size)
	_stall_t = 0.0
	_last_bytes = 0
	_said = -1
	_set_state("downloading")
	_fetch(String(a.url), "download", UpdateInstall.stage_dir(target).path_join(UpdateInstall.PART))


## After an update: start the new build and quit (the front menu's UpdateButton calls this once the front menu shows).
func restart() -> void:
	restarts += 1
	if dry_run or not restarts_itself():
		return
	var args := [UPDATED_FLAG]
	if DisplayServer.get_name() == "headless":
		args = ["--headless", "--", "--update-check", "--updated", "--update-url=" + api_url]
	var pid := OS.create_process(target, args)
	if pid <= 0:
		message = "The new version is in. Close the game and start Frostbreak again to play it."
		changed.emit()
		return
	get_tree().quit()


func _set_state(s: String) -> void:
	state = s
	changed.emit()


## GET url (into `file` when given), then _on_done. The only headers: User-Agent and Accept.
func _fetch(url: String, step: String, file: String = "") -> void:
	_step = step
	_url = url
	_file = file
	_stop_fetch()
	var accept := "application/vnd.github+json" if step == "api" else "application/octet-stream"
	if use_curl:
		_curl_fetch(url, file, accept)
		return
	_http.download_file = file
	_http.accept_gzip = file == ""
	_http.body_size_limit = -1 if file != "" else 1 << 20
	_http.timeout = 0.0 if file != "" else api_timeout   # (a download is watched for stalls instead)
	var err := _http.request(url, PackedStringArray(["User-Agent: " + AGENT, "Accept: " + accept]))
	if err != OK:
		_on_done(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _stop_fetch() -> void:
	_http.cancel_request()
	if _curl_pid > 0:
		OS.kill(_curl_pid)
		_curl_pid = -1


## Windows' curl.exe ("" where there's none).
static func curl_path() -> String:
	if OS.get_name() != "Windows":
		return ""
	var p := OS.get_environment("SystemRoot").replace("\\", "/").path_join("System32/curl.exe")
	return p if FileAccess.file_exists(p) else ""


## The same GET through curl.exe, in the background (no window): _process sees it finish.
func _curl_fetch(url: String, file: String, accept: String) -> void:
	var tmp := OS.get_temp_dir().replace("\\", "/").path_join("frostbreak-update-%d" % OS.get_process_id())
	_curl_out = file if file != "" else tmp + ".json"
	_curl_head = tmp + ".head"
	DirAccess.remove_absolute(_curl_head)
	if file == "":
		DirAccess.remove_absolute(_curl_out)
	var args := ["-sS", "-L", "--max-redirs", "8", "-A", AGENT, "-H", "Accept: " + accept, "-D", _curl_head,
			"-o", _curl_out, "--connect-timeout", str(int(api_timeout))]
	if file == "":
		args.append_array(["--max-time", str(int(api_timeout)), "--max-filesize", str(1 << 20)])
	args.append(url)
	_curl_pid = OS.create_process(curl_path(), args)
	if _curl_pid <= 0:
		_curl_pid = -1
		_on_done(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


## curl.exe finished: its exit code as an HTTPRequest result, the last status line, the body.
func _curl_done() -> void:
	var code := OS.get_process_exit_code(_curl_pid)
	_curl_pid = -1
	var status := 0
	for line in FileAccess.get_file_as_string(_curl_head).split("\n"):
		if line.begins_with("HTTP/"):
			status = line.get_slice(" ", 1).to_int()   # (the last one: after the redirects)
	DirAccess.remove_absolute(_curl_head)
	var body := PackedByteArray()
	if _file == "":
		body = FileAccess.get_file_as_bytes(_curl_out)
		DirAccess.remove_absolute(_curl_out)
	var result: int = {0: HTTPRequest.RESULT_SUCCESS, 6: HTTPRequest.RESULT_CANT_RESOLVE,
			7: HTTPRequest.RESULT_CANT_CONNECT, 28: HTTPRequest.RESULT_TIMEOUT, 35: HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR,
			60: HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR, 18: HTTPRequest.RESULT_CHUNKED_BODY_SIZE_MISMATCH,
			23: HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR, 47: HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED,
			52: HTTPRequest.RESULT_NO_RESPONSE, 56: HTTPRequest.RESULT_CONNECTION_ERROR,
			63: HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED}.get(code, HTTPRequest.RESULT_CONNECTION_ERROR)
	_on_done(result, status, PackedStringArray(), body)


func _file_size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var n := f.get_length()
	f.close()
	return n


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var dropped := _step == "download" and result in [HTTPRequest.RESULT_CONNECTION_ERROR, HTTPRequest.RESULT_NO_RESPONSE]
	if (result == HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR or dropped) and not use_curl and curl_path() != "":
		# Godot's TLS can't read this PC's root certificate (Windows' own can), or the download dropped (Godot's
		# HTTPClient on Windows can lose the last bytes when a server hangs up straight after them): once more,
		# through curl.exe.
		use_curl = true
		_fetch(_url, _step, _file)
		return
	match _step:
		"api":
			if result != HTTPRequest.RESULT_SUCCESS:
				_check_failed(net_words(result))
			elif code == 404:
				_check_failed("There's no version to download yet.")
			elif code == 403 or code == 429:
				_check_failed("The download site is busy: too many questions came from this network. Try again in an hour.")
			elif code != 200:
				_check_failed("The download site answered with an error (%d). Try again later." % code)
			else:
				var rel := parse_release(body.get_string_from_utf8(), platform)
				if not rel.ok:
					_check_failed(String(rel.why))
					return
				release = rel
				if String(rel.info_url) != "":
					_fetch(String(rel.info_url), "info")
				else:
					_judge()
		"info":
			if result == HTTPRequest.RESULT_SUCCESS and code == 200:
				apply_info(release, parse_info(body.get_string_from_utf8()))
			_judge()   # (without it: the build number in the tag, if it has one)
		"download":
			_downloaded(result, code)


func _check_failed(why: String) -> void:
	message = why
	if wanted:
		wanted = false
		if verdict(mine, release) == "newer" and not asset().is_empty():
			_download()   # (if it's really gone, the download says so)
		else:
			_set_state("failed")
		return
	_set_state("error")
	_after_check()


func _judge() -> void:
	var v := verdict(mine, release)
	message = ""
	if v == "dev":
		_set_state("off")
	elif v == "newer" and asset().is_empty():
		message = "The newest version (build %d) has no %s download." % [int(release.build), system_words()]
		_set_state("failed" if wanted else "error")
	else:
		_set_state({"same": "none", "newer": "available", "older": "older", "unknown": "unknown"}[v])
	if wanted:
		wanted = false
		if state == "available":
			install()
		return
	_after_check()


func _downloaded(result: int, code: int) -> void:
	var part := UpdateInstall.stage_dir(target).path_join(UpdateInstall.PART)
	if result != HTTPRequest.RESULT_SUCCESS:
		_failed(net_words(result))
		return
	if code != 200:
		_failed("The download failed: the server answered %d." % code)
		return
	var got := _file_size(part)
	downloaded = got
	var want := int(asset().size)
	if got != want:
		var sizes := [size_text(got), size_text(want)]
		if sizes[0] == sizes[1]:   # (close: in bytes, so the two don't read the same)
			sizes = ["%d bytes" % got, "%d" % want]
		_failed("The download came out the wrong size (%s, not %s)%s. Try again." % [sizes[0], sizes[1],
				": it was cut short" if got < want else ""])
		return
	_set_state("installing")
	_thread = Thread.new()
	_thread.start(_install_job.bind(part, String(asset().get("sha256", "")), String(asset().get("name", "")), platform,
			target))


## On a thread: check the download, unpack it, put it in place. Returns {ok, why}.
static func _install_job(part: String, sha: String, name: String, system: String, onto: String) -> Dictionary:
	var stage := UpdateInstall.stage_dir(onto)
	if sha != "" and UpdateInstall.sha256_file(part) != sha.to_lower():
		return {"ok": false, "why": "The download is damaged. Try again."}
	var unpacked := stage.path_join(UpdateInstall.NEW)
	UpdateInstall.remove_tree(unpacked)
	DirAccess.make_dir_recursive_absolute(unpacked)
	var u := UpdateInstall.unpack_zip(part, unpacked) if name.ends_with(".zip") \
			else UpdateInstall.unpack_tar_gz(part, unpacked)
	if not u.ok:
		return u
	DirAccess.remove_absolute(part)   # (room on the disk)
	var p := UpdateInstall.plan(system, unpacked, onto)
	if not p.ok:
		return p
	return UpdateInstall.swap(p.moves, system == "windows", stage)


func _installed(res: Dictionary) -> void:
	UpdateInstall.clear_stage(UpdateInstall.stage_dir(target))
	if not res.ok:
		_failed(String(res.why))
		return
	if restarts_itself():
		message = "The new version is in (build %d). It starts now." % int(release.get("build", 0))
	else:
		message = "The new version is in (build %d). Quit, then start Frostbreak again from Steam to play it." \
				% int(release.get("build", 0))
	_set_state("done")


func _failed(why: String) -> void:
	UpdateInstall.clear_stage(UpdateInstall.stage_dir(target))
	message = why
	_set_state("failed")


func _process(dt: float) -> void:
	_t += dt
	if _ask_at >= 0.0 and _now() >= _ask_at and _between_games():
		_ask_at = -1.0
		look_again(0.0)
	if busy():
		longest_frame = maxf(longest_frame, dt)
	if not _cleaned and _cleanup_i < CLEANUP_AT.size() and _t >= CLEANUP_AT[_cleanup_i]:
		_cleanup_i += 1
		_cleaned = UpdateInstall.cleanup(OS.get_executable_path())
	if _curl_pid > 0 and not OS.is_process_running(_curl_pid):
		_curl_done()
	if state == "downloading":
		var b := _http.get_downloaded_bytes()
		if use_curl:
			_poll_t += dt
			b = downloaded
			if _poll_t >= 0.2:
				_poll_t = 0.0
				b = _file_size(_curl_out)
		downloaded = b
		if b != _last_bytes:
			_last_bytes = b
			_stall_t = 0.0
		else:
			_stall_t += dt
			if _stall_t > stall_limit:
				_stop_fetch()
				_failed("The download stopped (nothing came for %d s). Check the internet connection and try again." \
						% int(stall_limit))
				return
		if (headless_mode != "" or menu_test != "") and total > 0 and b * 4 / total > _said:
			_said = b * 4 / total
			print("update: downloading %d%% (%s of %s)" % [_said * 25, size_text(b), size_text(total)])
	elif state == "installing" and _thread != null and not _thread.is_alive():
		var res: Dictionary = _thread.wait_to_finish()
		_thread = null
		_installed(res)


func _exit_tree() -> void:
	if _curl_pid > 0:
		OS.kill(_curl_pid)
		_curl_pid = -1
	if _thread != null:
		_thread.wait_to_finish()


# --- headless (tests) ---

## --update-check / --update-now: runs it, prints what happens, quits.
func run_headless() -> void:
	print("update: this build %s (%s)" % [stamp_text(mine), platform if platform != "" else "no install here"])
	print("update: online: %s, online version %d" % [Net.build_text(Net.build_id()), Net.PROTO])
	if by_steam():
		print("update: Steam updates this build: nothing asked, nothing to install")
		get_tree().quit(0 if headless_mode == "check" else 2)
		return
	if enabled() and headless_mode == "check":
		var waited := 0.0
		while not _cleaned and waited < 20.0:   # the old game may still be closing
			await get_tree().create_timer(0.25).timeout
			waited += 0.25
			_cleaned = UpdateInstall.cleanup(OS.get_executable_path())
		print("update: cleanup %s" % ("done" if _cleaned else "left files in use"))
	check()
	while state == "checking":
		await changed
	_print_release()
	if headless_mode == "check":
		get_tree().quit(1 if state == "error" else 0)
		return
	if state != "available":
		get_tree().quit(2 if state in ["none", "older", "unknown"] else 1)
		return
	install()
	while state in ["downloading", "installing"]:
		await changed
	print("update: %s%s" % ["installed" if state == "done" else "failed", (": " + message) if message != "" else ""])
	if state != "done":
		get_tree().quit(1)
		return
	if restarts_itself() and target == OS.get_executable_path():
		restart()   # (quits)
		return
	get_tree().quit(0)


func _print_release() -> void:
	if not release.is_empty():
		var a := asset()
		print("update: release %s build %s commit %s date %s, %s %s" % [release.tag,
				str(release.build) if int(release.build) > 0 else "?", release.commit if release.commit != "" else "?",
				release.date if release.date != "" else "?", a.get("name", "no %s download" % system_words()),
				size_text(int(a.get("size", 0))) if not a.is_empty() else ""])
	var v := verdict(mine, release) if not release.is_empty() else "-"
	print("update: verdict %s, state %s%s" % [v, state, (": " + message) if message != "" else ""])


## The start's check ended: in a --update-menu test, say what the front menu offers (and press UPDATE for =press).
func _after_check() -> void:
	if menu_test != "" and not _menu_reported:
		_menu_reported = true
		_menu_report.call_deferred()


func _menu_report() -> void:
	await get_tree().create_timer(0.5).timeout   # (the button follows the state each frame)
	_print_release()
	var scene := get_tree().current_scene
	var menus: Variant = scene.get("menus") if scene != null else null
	var btn := get_tree().get_first_node_in_group("update_button")
	print("update: the front menu %s; it offers: %s; the longest frame while the check waited: %d ms" % [
			"is up" if menus != null and String(menus.get("screen")) == "front" else "isn't up",
			String(btn.call("summary")) if btn != null else "(no update button)", roundi(longest_frame * 1000.0)])
	if menu_test != "press" or state != "available" or btn == null:
		get_tree().quit(0 if menu_test == "look" else 2)
		return
	btn.call("press")
	while state in ["checking", "downloading", "installing"]:
		await changed
	print("update: %s%s" % ["installed" if state == "done" else "failed", (": " + message) if message != "" else ""])
	if state != "done":
		get_tree().quit(1)
	# Done: the front menu's button restarts into the new build in a moment (and this one quits).


# --- reading builds and releases (static: tests call these) ---

## This build: res://build_stamp.txt in an exported game; {} in a dev run (the editor, play.bat).
static func this_build() -> Dictionary:
	if not OS.has_feature("template") or not FileAccess.file_exists(STAMP):
		return {}
	return parse_stamp(FileAccess.get_file_as_string(STAMP))


## "<build> <commit>[+changes] <YYYY-MM-DD> [<fingerprint>] [steam]" -> {build, commit, date} and, when it's there, rules (the
## fingerprint: Net.rules_print) and steam (true: a build for Steam); {} when it isn't one.
static func parse_stamp(text: String) -> Dictionary:
	var p := text.strip_edges().split(" ", false)
	if p.size() < 2 or not p[0].is_valid_int() or int(p[0]) <= 0:
		return {}
	var st := {"build": int(p[0]), "commit": p[1], "date": p[2] if p.size() > 2 else ""}
	for w in p.slice(3):
		if w == STEAM_WORD:
			st["steam"] = true
		elif not st.has("rules"):
			st["rules"] = w
	return st


## JSON text -> its value, or null (quietly: a web page instead of JSON is an answer, not an engine error).
static func _json(text: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(text) == OK else null


static func _s(d: Dictionary, key: String) -> String:
	var v = d.get(key)
	return "" if v == null else str(v)


## A whole number from JSON (a float there), 0 when it isn't one.
static func _n(v: Variant) -> int:
	if v is int or v is float:
		return maxi(int(v), 0)
	if v is String and (v as String).is_valid_int():
		return maxi(int(v), 0)
	return 0


## "build-43" -> 43; 0 when the tag doesn't say.
static func tag_build(tag: String) -> int:
	var t := tag.strip_edges().to_lower()
	return _n(t.substr(6)) if t.begins_with("build-") else 0


## GitHub's "latest release" JSON -> {ok, tag, title, page, published, assets: {windows, linux}, asset (the one for
## `system`: {name, size, url, sha256} or {}), info_url, build, commit, date}; build is the tag's number for now
## (frostbreak-build.json's replaces it: apply_info). {ok: false, why} when it isn't a release.
static func parse_release(text: String, system: String = "windows") -> Dictionary:
	var d = _json(text)
	if not (d is Dictionary) or not d.has("tag_name") or not (d.get("assets") is Array):
		return {"ok": false, "why": "The download site's answer made no sense. Try again later."}
	var rel := {"ok": true, "tag": _s(d, "tag_name"), "title": _s(d, "name"), "page": _s(d, "html_url"),
			"published": _s(d, "published_at"), "assets": {}, "asset": {}, "info_url": "", "build": tag_build(_s(d, "tag_name")),
			"commit": "", "date": _s(d, "published_at").left(10)}
	if String(rel.title).strip_edges() == "":
		rel.title = rel.tag
	for a in d.assets:
		if not (a is Dictionary):
			continue
		var name := _s(a, "name")
		var digest := _s(a, "digest")
		var item := {"name": name, "size": _n(a.get("size")), "url": _s(a, "browser_download_url"),
				"sha256": digest.substr(7).to_lower() if digest.begins_with("sha256:") else ""}
		if name == INFO_NAME:
			rel.info_url = item.url
			continue
		for sys in ASSETS:
			if name.begins_with(ASSETS[sys][0]) and name.ends_with(ASSETS[sys][1]) and not rel.assets.has(sys):
				rel.assets[sys] = item
	rel.asset = rel.assets.get(system, {})
	return rel


## frostbreak-build.json -> {ok, build, commit, date, files: {windows: {name, size, sha256}, linux: ...}}.
static func parse_info(text: String) -> Dictionary:
	var d = _json(text)
	if not (d is Dictionary) or _n(d.get("build")) <= 0 or _s(d, "commit") == "":
		return {"ok": false}
	return {"ok": true, "build": _n(d.get("build")), "commit": _s(d, "commit"), "date": _s(d, "date"),
			"files": d.get("files") if d.get("files") is Dictionary else {}}


## The build file's number, commit and day go on the release; its checksums fill in where GitHub gave none.
static func apply_info(rel: Dictionary, info: Dictionary) -> void:
	if not info.get("ok", false):
		return
	rel.build = info.build
	rel.commit = info.commit
	rel.date = info.date
	var all: Dictionary = rel.get("assets", {})
	if all.is_empty() and not (rel.get("asset", {}) as Dictionary).is_empty():
		all = {"windows": rel.asset}   # (a release read before the Deck's build: its one asset is the Windows zip)
	for sys in all:
		var f = (info.files as Dictionary).get(sys)
		var a: Dictionary = all[sys]
		if f is Dictionary and String(a.sha256) == "" and _s(f, "sha256") != "":
			a.sha256 = _s(f, "sha256").to_lower()


## This build against a release, by build number: "dev" (no stamp: never updates), "unknown" (the release doesn't say
## which build it is), "newer" (the release's number is higher: an update), "same", or "older" (this build is ahead of
## the release: a build of your own).
static func verdict(this_build: Dictionary, rel: Dictionary) -> String:
	var mine_n := _n(this_build.get("build", 0))
	if mine_n <= 0:
		return "dev"
	var theirs := _n(rel.get("build", 0))
	if theirs <= 0:
		return "unknown"
	if theirs > mine_n:
		return "newer"
	return "same" if theirs == mine_n else "older"


## "build 43 (90a5b1f, 2026-12-12)".
static func stamp_text(b: Dictionary) -> String:
	if _n(b.get("build", 0)) <= 0:
		return "dev run (no build stamp)"
	var c := String(b.get("commit", ""))
	var short := c.left(7) + ("+changes" if c.ends_with("+changes") else "")
	var d := String(b.get("date", ""))
	return "build %d (%s%s)" % [int(b.build), short, (", " + d) if d != "" else ""]


static func size_text(bytes: int) -> String:
	var mb := bytes / 1e6
	return ("%.1f MB" % mb) if mb < 9.95 else ("%d MB" % roundi(mb))


## Plain words for an HTTPRequest result ("the download site" is GitHub: the friends who read this don't know it, #350).
static func net_words(result: int) -> String:
	match result:
		HTTPRequest.RESULT_CANT_RESOLVE:
			return "Couldn't find the download site. Is the internet connected?"
		HTTPRequest.RESULT_CANT_CONNECT:
			return "Couldn't connect to the download site. Is the internet connected?"
		HTTPRequest.RESULT_CONNECTION_ERROR, HTTPRequest.RESULT_NO_RESPONSE:
			return "The connection dropped. Try again."
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
			return "Couldn't make a secure connection to the download site. An antivirus or the network may be in the way."
		HTTPRequest.RESULT_TIMEOUT:
			return "The download site didn't answer in time. Try again."
		HTTPRequest.RESULT_CHUNKED_BODY_SIZE_MISMATCH, HTTPRequest.RESULT_BODY_DECOMPRESS_FAILED:
			return "The download was cut short. Try again."
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED:
			return "The download site sent something unexpected. Try again later."
		HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN, HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
			return "Couldn't save the download: is the disk full?"
		HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED:
			return "The download kept being sent elsewhere. Try again later."
	return "The connection failed (error %d). Try again." % result
