extends SceneTree
## Loads every sim script and builds a match: a quick check that the contract compiles.


func _init() -> void:
	var m := Match.new()
	var intents: Array = []
	for i in m.skaters.size():
		intents.append(Bot.think(m, i))
	m.step(intents)
	print("compile_check ok: %d skaters" % m.skaters.size())
	quit(0)
