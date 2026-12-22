extends RefCounted
## tests/sim_tests.gd in parts (#447): `-- --part=2/4` runs the second of four shares of its tests, dealt so that the
## shares take about equally long. tools/run_sim_tests.py runs all of them side by side and adds them up.
##
## The tests are the ones sim_tests.gd's own _init calls, read from its source: a new test is a line there, as ever, and
## nothing here. Each line must be a plain `_test()` or a `preload("res://tests/x.gd").new(self).run()`: anything else
## can't be dealt out, and every part then fails and says which line it was. So a test must not lean on one before it.
##
## SECS: how long each test took, in seconds (`python tools/run_sim_tests.py --weigh` measures them again). It only evens
## the shares out: a test that isn't in it runs all the same, taken for NEW_SECS long.

const SECS := "res://tests/sim_test_secs.json"
const NEW_SECS := 2.0


## Runs the asked-for part on `t` (the sim_tests run) and quits; false (and nothing done) without --part.
func run(t: SceneTree) -> bool:
	var ask := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			ask = a.trim_prefix("--part=")
	if ask == "":
		return false
	var bits := ask.split("/")
	var k := int(bits[0])
	var of := int(bits[1]) if bits.size() == 2 else 0
	var tests := listed((t.get_script() as GDScript).source_code)
	if k < 1 or k > of or tests.is_empty():
		print("sim_tests: can't run --part=%s" % ask)
		t.quit(2)
		return true
	var mine := deal(tests, of)[k - 1]
	print("PART %d/%d: %s" % [k, of, " ".join(mine)])
	for name: String in mine:
		var t0 := Time.get_ticks_msec()
		if name.begins_with("res://"):
			load(name).new(t).run()
		else:
			t.call(name)
		print("RAN %s %.2f" % [name, (Time.get_ticks_msec() - t0) / 1000.0])
	print("sim_tests: %d passed, %d failed" % [t.get("passes"), t.get("fails")])
	t.quit(1 if int(t.get("fails")) > 0 else 0)
	return true


## The tests _init calls, in its order (a test in a file of its own by its path); empty if a line can't be read as one.
func listed(source: String) -> PackedStringArray:
	var out := PackedStringArray()
	var plain := RegEx.create_from_string("^(_\\w+)\\(\\)\\s*(#.*)?$")
	var own_file := RegEx.create_from_string("^preload\\(\"(res://tests/\\w+\\.gd)\"\\)\\.new\\(self\\)\\.run\\(\\)\\s*(#.*)?$")
	var inside := false
	for raw in source.split("\n"):
		var line := raw.strip_edges()
		if not inside:
			inside = line.begins_with("if preload(\"res://tests/test_parts.gd\")")     # (the tests start under it)
			continue
		if line == "" or line == "return" or line.begins_with("#"):
			continue
		if line.begins_with("print(\"sim_tests:"):
			return out
		var hit := plain.search(line)
		if hit == null:
			hit = own_file.search(line)
		if hit == null or hit.get_string(1) in out:
			print("sim_tests: this line of _init can't be dealt into parts (or is there twice): %s" % line)
			return PackedStringArray()
		out.append(hit.get_string(1))
	print("sim_tests: the end of _init's tests wasn't found")
	return PackedStringArray()


## `tests` dealt into `of` shares: the longest first, each to the share with the least to do so far; every share in the
## tests' own order.
func deal(tests: PackedStringArray, of: int) -> Array[PackedStringArray]:
	var known = JSON.parse_string(FileAccess.get_file_as_string(SECS))
	var secs: Dictionary = known if known is Dictionary else {}
	var order := range(tests.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var sa := float(secs.get(tests[a], NEW_SECS))
		var sb := float(secs.get(tests[b], NEW_SECS))
		return sa > sb or (sa == sb and a < b))
	var load_s: Array[float] = []
	var picks: Array[Array] = []
	for i in of:
		load_s.append(0.0)
		picks.append([])
	for i: int in order:
		var least := load_s.find(load_s.min())
		load_s[least] += float(secs.get(tests[i], NEW_SECS))
		picks[least].append(i)
	var out: Array[PackedStringArray] = []
	for p in picks:
		p.sort()
		out.append(PackedStringArray(p.map(func(i: int) -> String: return tests[i])))
	return out
