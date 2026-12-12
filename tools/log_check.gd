extends SceneTree
## Writes a play log from a 60 s bot match with skater 1 marked as a person (bots drive it), for checking PlayLog and
## tools/session_report.py. godot --headless --path . --script tools/log_check.gd -- --log
func _init() -> void:
	var m := Match.new([["heavy", "medium", "light"], ["heavy", "medium", "light"]], ["realm", "greenskins"], {1: 0}, 5)
	m.clock = 60.0
	var log := PlayLog.open(m, {1: "kb1"})
	if log == null:
		print("log_check: no log (pass --log)")
		quit(1)
		return
	while m.phase != Match.Phase.OVER and m.phase_t < 200.0:
		var its: Array = []
		for i in m.skaters.size():
			its.append(Bot.think(m, i))
		m.step(its)
		log.tick(m, its)
	log.close(m)
	print("log_check: done, score %s" % str(m.score))
	quit(0)
