extends SceneTree
## The balance suite (ticket 243; the owner: "let's create and run a balance suite that compares all classes, including
## their abilities. this includes shooting from multiple spots, tip ins, blocking shots, passing, checking, and finally
## 3v3 matches between many different combinations of classes."). It measures; it changes nothing in the game. Run it
## through tools/balance_suite.py, which runs the parts in chunks, several at once, adds them up, works out the intervals
## and the class strengths, and writes docs/balance/. By itself it runs one chunk of one part:
##
##   $GODOT --headless --path . --script res://tools/balance_suite.gd -- --part=shoot --chunk=0 --chunks=8 --scale=1
##
## Flags: --part=NAME (FILES below); --chunk=I --chunks=N (this run does every Nth rep, from I); --scale=X (the reps times
## X; 1 is the full run's); --seed=S (1);
## --classes=monk,druid (only the reps they are in); --ability=burst (part uses: only that one); --sets=single,mixed,orc,mirror (part match); --out=PATH (the JSON).
##
## The parts are in tools/balance/, a file each; what they share, and the contract a part keeps, in tools/balance/kit.gd.
## THE JSON: {"part", "chunk", "chunks", "scale", "seed", "seconds", "acc": {key: {metric: [n, sum, sum of squares]}},
## "games": [a row a match]}.

const FILES := {
	"shoot": "shooting",
	"tips": "tipins_passing", "pass": "tipins_passing",
	"check": "checking", "stick": "checking", "block": "checking",
	"duel": "abilities", "twos": "abilities", "loose": "abilities", "uses": "abilities",
	"match": "matches", "skate": "matches", "factions": "matches",
}


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var part := str(args.get("part", "skate"))
	if not FILES.has(part):
		print("no part called %s (%s)" % [part, ", ".join(FILES.keys())])
		quit(2)
		return
	var script: GDScript = load("res://tools/balance/%s.gd" % FILES[part])
	if script == null or not script.can_instantiate():
		print("tools/balance/%s.gd doesn't load" % FILES[part])
		quit(1)
		return
	var p = script.new()
	p.args = args
	p.chunk = int(args.get("chunk", "0"))
	p.chunks = maxi(int(args.get("chunks", "1")), 1)
	p.scale = float(args.get("scale", "1"))
	if args.has("classes"):
		p.only = str(args["classes"]).split(",")
	p.seed0 = int(args.get("seed", "1"))
	var t0 := Time.get_ticks_msec()
	p.call(p.PARTS[part])
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	var path := str(args.get("out", "res://build/balance_suite/%s_%d.json" % [part, p.chunk]))
	if path.begins_with("res://"):
		path = ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("could not write the JSON")
		quit(1)
		return
	f.store_string(JSON.stringify({"part": part, "chunk": p.chunk, "chunks": p.chunks, "scale": p.scale, "seed": p.seed0,
		"seconds": secs, "acc": p.acc, "games": p.games}))
	f.close()
	print("SUITE %s chunk %d of %d done in %.0f s" % [part, p.chunk, p.chunks, secs])
	quit(0)
