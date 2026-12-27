extends SceneTree
## The game's end of tools/log_collector.py --check (#555): LogShare posts to a collector on this PC. Two good files go and
## leave the queue, one that isn't a log is refused and dropped, and over the day's limit a file stays for the next launch.

const DIR := "user://log_send_check"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var port := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.get_slice("=", 1))
	var was: Variant = Settings.val("share_logs")
	LogShare.testing = true
	LogShare.outbox = DIR
	LogShare.hook_override = "collector http://127.0.0.1:%d/logs" % port
	Settings.put("share_logs", true)
	LogShare.clear_outbox()
	var lines := PackedStringArray([JSON.stringify({"kind": "session"}), JSON.stringify({"kind": "start"}), JSON.stringify({"kind": "end"})])
	LogShare.queue(lines, {"n": 1, "dur": 61.0})
	LogShare.queue(PackedStringArray(["not a log", "at all"]), {"n": 2, "dur": 5.0})
	LogShare.queue(lines, {"n": 3, "dur": 62.0})
	LogShare.queue(lines, {"n": 4, "dur": 63.0})
	_ok(LogShare.waiting().size() == 4, "four files wait")
	var node := LogShare.begin(root)
	for i in 600:
		await create_timer(0.05).timeout
		if node._stopped and node._busy == "":
			break
	_ok(LogShare.sent == 2, "two sent (%d)" % LogShare.sent)
	var left := LogShare.waiting()
	_ok(left.size() == 1 and left[0].ends_with("_m4"), "the refused one is dropped, the one over the limit is kept: %s" % [left])
	_ok(not LogShare.status.contains("127.0.0.1"), "the status names no address: %s" % LogShare.status)
	LogShare.clear_outbox()
	DirAccess.remove_absolute(DIR)
	Settings.put("share_logs", was)
	print("log_send_check: done")
	quit()


func _ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
