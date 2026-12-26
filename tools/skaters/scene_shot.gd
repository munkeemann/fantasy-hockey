extends SceneTree
## Dev tool (headless, no window): poses SkaterViews through the game's own view code and exports them as a GLB plus
## a JSON (camera, labels) for tools/skaters/render_shot.py to render in background Blender. As Slampipe's
## tools/scene_shot.gd does for its robots.
##   Godot_console --headless --path . --script res://tools/skaters/scene_shot.gd -- <out_dir> --sheet=poses|stride|goalie
##       [--look=realm_medium] [--side=1|-1] [--view=three|side|front|back|top|mate]
##       [--cells=glide,celebrate] [--res=W,H] [--ortho=metres] [--h=look-at height] [--cols=N]   (close-ups of chosen moments, #31)
##       [--cells=stride@0.125,stride@0.5]   (any moment of the stride's cycle, #450)
##       [--cells=smite@0.25,smite@0.40]   (any moment of the Paladin's smite, #143)
##       [--cells=deke@0.06,deke@0.18,dekel@0.18]   (any moment of a deke with the puck, #390: deke@ deke_dir -1, dekel@ +1)
##       [--cells=toe@0.06,across@0.1,shield@0.3,shieldb@0.3]   (any moment of a dangle, #218, #414)
##       [--cells=burst_start,burst,burst_end]   (the Monk's burst, #173)
##       [--cells=slide@0.2,slide@1.0,knee@0.62,knee@2.3]   (the scorer's belly slide and one-knee fist pump, #433)
##       [--cells=flurry@0.1,flurry@0.2]   (any moment of the Monk's flurry, #173: a puck where the sim's blade is)
##       [--cells=holy_start,holy,holy_end]   (the Paladin's holy light, #161)
##       [--cells=throw_pouch,throw_back,throw_let_go,throw_follow,wrap@0.10,wrap@0.22,wrapb@0.22]   (the Rogue's smoke bomb, #174, and wrap-around, #283)
##       [--cells=bless_raise,bless_up,bless_back,shielded]   (the Cleric's blessing and shield, #175)
##       [--cells=wrist_top,slap_start,slap]   (the wrist shot's draw and the slap's wind-up, #217)
##       [--cells=g_caught,g_cover]   (a goalie holding the puck in the glove, #525)
##       [--clips=1]   (the hands as the clips have them, without TwoHands, #463)
##       [--swap=1]   (each faction in the other side's colour: the Realm orange, the Greenskins blue)
##       [--looks=realm_medium,greenskins_light]   (the cells for each of these looks in turn, in place of --look)
## poses: every state of one look in a grid (a puck at each Skater.blade()); stride: eight moments through one
## stride cycle (stride 0, 0.125 ... 0.875; push 1), seen side on; goalie: both goalies' stance, butterfly and saves,
## seen from the shooter's side.

const DT := 1.0 / 60.0
const SKATING := ["glide", "stride", "idle", "crossover", "crossover_r", "stop", "windup", "one_timer", "release",
		"check", "deke", "deke_l", "stick", "fall", "down", "getup", "celebrate"]

var _done := false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_run()
	return false


func _flag(name: String, default: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.get_slice("=", 1)
	return default


## A cell: (label, state, fields, warm-up seconds before the moment shown).
func _cell(what: String) -> Array:
	# any moment of the skating (ticket 442): long@0.25, start@0.25, back@0.25, turnl@0.25, turnr@0.25 (the stride's cycle),
	# hstop@0.2 (seconds), wind@0.25 (a full wind-up at speed, the stride at 0.25)
	if what.begins_with("shot:"):      # (#443) shot:<degrees>:<held>@<t>: skating at 8 m/s, an aim that far round to his stick's side
		var q := what.get_slice("@", 0).split(":")     # (minus: the other), LT let go after <held> s, at <t> s
		return ["%s deg, held %s, %s s" % [q[1], q[2], what.get_slice("@", 1)], Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 0.4,
				"has_puck": true, "aim_deg": float(q[1]), "held": float(q[2]), "state_t": float(what.get_slice("@", 1))}]
	if "@" in what:
		var a := float(what.get_slice("@", 1))
		match what.get_slice("@", 0):
			"long": return [what, Skater.State.SKATE, {"vel": Vector3(0, 0, 9), "push": 0.4, "stride": a}]
			"start": return [what, Skater.State.SKATE, {"vel": Vector3(0, 0, 1.5), "push": 1.0, "stride": a}]
			"back": return [what, Skater.State.SKATE, {"vel": Vector3(0, 0, -5), "push": 0.6, "stride": a, "backward": true}]
			"turnl": return [what, Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 0.4, "stride": a, "lean": 0.9, "crossover": true}]
			"turnr": return [what, Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 0.4, "stride": a, "lean": -0.9, "crossover": true}]
			"hstop": return [what, Skater.State.STOP, {"state_t": a}]
			"wrist": return [what, Skater.State.SKATE, {"vel": Vector3(0, 0, 1), "has_puck": true, "charge": a, "charge_t": 0.5}]
			"pass": return [what, Skater.State.SKATE, {"vel": Vector3(0, 0, 1), "has_puck": true, "pass_charge": a}]
			"wristgo": return [what, Skater.State.SHOOT, {"state_t": a, "shot_kind": "wrist"}]
			"snapgo": return [what, Skater.State.SHOOT, {"state_t": a, "shot_kind": "snap"}]
			"passgo": return [what, Skater.State.SHOOT, {"state_t": a, "shot_kind": ""}]
			"slapgo": return [what, Skater.State.SHOOT, {"state_t": a, "shot_kind": "slap"}]
			"wind": return [what, Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 0.4, "stride": a, "has_puck": true, "charge": 1.0}]
	match what:
		"glide": return ["glide", Skater.State.SKATE, {"vel": Vector3(0, 0, 6), "push": 0.0}]
		"stride": return ["stride 0.25", Skater.State.SKATE, {"vel": Vector3(0, 0, 7), "push": 1.0, "stride": 0.25}]
		"idle": return ["idle", Skater.State.SKATE, {"vel": Vector3.ZERO}]
		"crossover": return ["crossover (lean +)", Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 0.4, "lean": 0.9,
				"crossover": true}]
		"crossover_r": return ["crossover (lean -)", Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 0.4,
				"lean": -0.9, "crossover": true}]
		"stop": return ["hockey stop", Skater.State.STOP, {"state_t": 0.3}]
		"carry": return ["carrying the puck", Skater.State.SKATE, {"vel": Vector3(0, 0, 6), "push": 0.5, "has_puck": true}]
		"windup": return ["wind-up charge 1", Skater.State.SKATE, {"has_puck": true, "charge": 1.0}]
		"windup_start": return ["wind-up charge 0.1", Skater.State.SKATE, {"has_puck": true, "charge": 0.1}]
		"windup_half": return ["wind-up charge 0.4", Skater.State.SKATE, {"has_puck": true, "charge": 0.4}]
		# the three shots (#217): a wrist shot at the meter's top, a slap's wind-up starting and wound up
		"wrist_top": return ["wrist, meter top", Skater.State.SKATE, {"has_puck": true, "charge": 1.0}]
		"slap_start": return ["slap wind-up 0.1 s", Skater.State.SKATE, {"has_puck": true, "charge": 1.0, "slap_t": 0.1}]
		"slap": return ["slap wound up", Skater.State.SKATE, {"has_puck": true, "charge": 1.0, "slap_t": 0.35}]
		"one_timer": return ["one-timer ready", Skater.State.SKATE, {"one_timer": true}]
		"release": return ["release +0.1 s", Skater.State.SHOOT, {"state_t": 0.1, "shot_kind": "slap"}]
		"check": return ["check", Skater.State.CHECK, {"state_t": 0.11}]
		"deke": return ["deke (dir -1)", Skater.State.DEKE, {"deke_dir": -1.0, "state_t": 0.12}]
		"deke_l": return ["deke (dir +1)", Skater.State.DEKE, {"deke_dir": 1.0, "state_t": 0.12}]
		"stick": return ["stick check", Skater.State.STICK, {"state_t": 0.19, "stick_dir": Vector3(0, 0, 1), "sweep_from": Vector3(0.35, 0, Match.POKE_FROM)}]
		"g_caught": return ["glove catch", Skater.State.SAVE, {"save_move": Goalie.Move.GLOVE, "save_high": true, "save_dir": -1.0, "move_t": 0.2, "has_puck": true, "gloved": true}]
		"g_cover": return ["cover", Skater.State.BUTTERFLY, {"state_t": 0.5, "has_puck": true, "gloved": true}]
		"fall": return ["fall 0.2 s", Skater.State.DOWN, {"state_t": 0.2}]
		"down": return ["down (sliding)", Skater.State.DOWN, {"state_t": 1.2}]
		"getup": return ["getup 0.22 s", Skater.State.GETUP, {"state_t": 0.22}]
		"celebrate": return ["celebrate", Skater.State.CELEBRATE, {"state_t": 0.3}]
		# the block on one knee (#154): Match.BLOCK_DOWN 0.15 s to get down, BLOCK_RISE 0.25 s back up
		"block_down": return ["block: going down 0.07 s", Skater.State.BLOCK, {"state_t": 0.07}]
		"block": return ["block: down on one knee", Skater.State.BLOCK, {"state_t": 0.6}]
		"block_up": return ["block: getting up 0.12 s", Skater.State.BLOCK_UP, {"state_t": 0.12}]
		# the barbarian's bat swing (#63): Match.SWING_* times it (wind-up to 0.45 s, the sweep to 0.65 s, then back)
		"swing_windup": return ["swing: wind-up 0.40 s", Skater.State.SWING, {"state_t": 0.40}]
		"swing_start": return ["swing 0.47 s", Skater.State.SWING, {"state_t": 0.47}]
		"swing_contact": return ["swing: contact 0.55 s", Skater.State.SWING, {"state_t": 0.55}]
		"swing_end": return ["swing 0.63 s", Skater.State.SWING, {"state_t": 0.63}]
		"swing_follow": return ["follow-through 0.80 s", Skater.State.SWING, {"state_t": 0.80}]
		# the Ranger's arrow (#115): skate_poses.bow, timed to Match.BOW_LOOSE 0.45 s and BOW_TIME 0.75 s
		"bow_reach": return ["bow: to the quiver 0.13 s", Skater.State.BOW, {"state_t": 0.13}]
		"bow_nock": return ["bow: nocked 0.28 s", Skater.State.BOW, {"state_t": 0.28}]
		"bow_full": return ["bow: full draw 0.43 s", Skater.State.BOW, {"state_t": 0.43}]
		"bow_loose": return ["bow: loosed 0.50 s", Skater.State.BOW, {"state_t": 0.50}]
		"bow_follow": return ["bow: follow-through 0.62 s", Skater.State.BOW, {"state_t": 0.62}]
		# the Sorcerer's freeze (#159; #126's wall before it): skate_poses.cast, the staff strikes at 0.35 s, CAST_TIME 0.7 s
		"cast_raise": return ["cast: raising 0.12 s", Skater.State.CAST, {"state_t": 0.12}]
		"cast_up": return ["cast: staff up 0.25 s", Skater.State.CAST, {"state_t": 0.25}]
		"cast_sweep": return ["cast: sweeping 0.31 s", Skater.State.CAST, {"state_t": 0.31}]
		"cast_strike": return ["cast: strikes the ice 0.36 s", Skater.State.CAST, {"state_t": 0.36}]
		"cast_back": return ["cast: back 0.55 s", Skater.State.CAST, {"state_t": 0.55}]
		# the Paladin's smite (#123): skate_poses.smite, timed to Match.SMITE_WINDUP 0.4 s and SMITE_TIME 0.85 s
		"smite_raise": return ["smite: raising 0.16 s", Skater.State.SMITE, {"state_t": 0.16}]
		"smite_top": return ["smite: overhead 0.32 s", Skater.State.SMITE, {"state_t": 0.32}]
		"smite_strike": return ["smite: strike 0.40 s", Skater.State.SMITE, {"state_t": 0.40}]
		"smite_hold": return ["smite: held down 0.50 s", Skater.State.SMITE, {"state_t": 0.50}]
		"smite_back": return ["smite: back up 0.68 s", Skater.State.SMITE, {"state_t": 0.68}]
		# the Paladin's holy light (#161): Match.HOLY_TIME 2 s with the puck, the aura from holy_t
		"holy_start": return ["holy light: 0.08 s", Skater.State.SKATE, {"vel": Vector3(0, 0, 6), "holy_t": 0.08}]
		"holy": return ["holy light: 0.8 s", Skater.State.SKATE, {"vel": Vector3(0, 0, 6), "holy_t": 0.8}]
		"holy_end": return ["holy light: 1.85 s", Skater.State.SKATE, {"vel": Vector3(0, 0, 6), "holy_t": 1.85}]
		# the Monk's burst (#173): Match.MONK_BURST_TIME 2 s with the puck, the wind from burst_t
		"burst_start": return ["burst: 0.1 s", Skater.State.SKATE, {"vel": Vector3(0, 0, 12), "push": 1.0, "burst_t": 0.1}]
		"burst": return ["burst: 0.8 s", Skater.State.SKATE, {"vel": Vector3(0, 0, 14), "push": 1.0, "burst_t": 0.8}]
		"burst_end": return ["burst: 1.85 s", Skater.State.SKATE, {"vel": Vector3(0, 0, 14), "burst_t": 1.85}]
		# the Druid's roots (#141): skate_poses.roots, timed to Match.ROOTS_HIT 0.12 s and ROOTS_TIME 0.5 s
		"roots_point": return ["roots: pointing 0.08 s", Skater.State.ROOTS, {"state_t": 0.08}]
		"roots_stamp": return ["roots: stamp 0.12 s", Skater.State.ROOTS, {"state_t": 0.12}]
		"roots_hold": return ["roots: held down 0.24 s", Skater.State.ROOTS, {"state_t": 0.24}]
		"roots_back": return ["roots: back up 0.38 s", Skater.State.ROOTS, {"state_t": 0.38}]
		# the Rogue's smoke bomb (#174): skate_poses.throw, let go at Match.SMOKE_THROW 0.3 s, SMOKE_TIME 0.6 s; his
		# wrap-around (#283): wrap@0.10 (forehand), wrapb@0.22 (backhand), s since the stick started round the post
		"throw_pouch": return ["throw: to the pouch 0.10 s", Skater.State.THROW, {"state_t": 0.10}]
		"throw_back": return ["throw: wound back 0.22 s", Skater.State.THROW, {"state_t": 0.22}]
		"throw_let_go": return ["throw: let go 0.30 s", Skater.State.THROW, {"state_t": 0.30}]
		"throw_follow": return ["throw: follow-through 0.42 s", Skater.State.THROW, {"state_t": 0.42}]
		# the Cleric (#175): skate_poses.bless, Match.BLESS_TIME 0.6 s; her shield on a skater (holy_t, shield_by)
		"bless_raise": return ["bless: raising 0.08 s", Skater.State.BLESS, {"state_t": 0.08}]
		"bless_up": return ["bless: stick up 0.25 s", Skater.State.BLESS, {"state_t": 0.25}]
		"bless_back": return ["bless: back 0.48 s", Skater.State.BLESS, {"state_t": 0.48}]
		"shielded": return ["shielded: 0.8 s", Skater.State.SKATE, {"vel": Vector3(0, 0, 6), "holy_t": 0.8, "shield_by": 99}]
		"headless": return ["head off 0.30 s", Skater.State.HEADLESS, {"state_t": 0.3, "head_dir": Vector3(1, 0, 0)}]
		"headless2": return ["head off 0.70 s", Skater.State.HEADLESS, {"state_t": 0.7, "head_dir": Vector3(1, 0, 0)}]
		"g_stance": return ["stance", Skater.State.GOALIE, {}]
		"g_butterfly": return ["butterfly", Skater.State.BUTTERFLY, {"state_t": 0.4}]
		"g_save_l": return ["save dir +1 high", Skater.State.SAVE, {"save_dir": 1.0, "save_high": true, "state_t": 0.19}]
		"g_save_r": return ["save dir -1", Skater.State.SAVE, {"save_dir": -1.0, "state_t": 0.19}]
		"g_save_0": return ["save dir 0", Skater.State.SAVE, {"save_dir": 0.0, "state_t": 0.3}]
		# the save moves (#104), held out (0.25 s into the move)
		"g_glove": return ["top left: glove", Skater.State.SAVE, {"save_move": Goalie.Move.GLOVE, "move_t": 0.25, "save_dir": -1.0}]
		"g_blocker": return ["top right: blocker", Skater.State.SAVE, {"save_move": Goalie.Move.BLOCKER, "move_t": 0.25, "save_dir": 1.0}]
		"g_pad_l": return ["bottom left: pad", Skater.State.SAVE, {"save_move": Goalie.Move.PAD_L, "move_t": 0.25, "save_dir": -1.0}]
		"g_pad_r": return ["bottom right: pad", Skater.State.SAVE, {"save_move": Goalie.Move.PAD_R, "move_t": 0.25, "save_dir": 1.0}]
		"g_five": return ["five-hole", Skater.State.SAVE, {"save_move": Goalie.Move.FIVE, "move_t": 0.25}]
		"g_glove_out": return ["glove 0.05 s", Skater.State.SAVE, {"save_move": Goalie.Move.GLOVE, "move_t": 0.05, "save_dir": -1.0}]
	# the scorer's celebrations (#433): slide@0.3 is 0.3 s after the belly slide's dive (cheer_t), knee@1.0 1 s into the
	# one-knee fist pump
	if what.begins_with("slide@"):
		var st2 := float(what.get_slice("@", 1))
		return ["belly slide %.2f s" % st2, Skater.State.CELEBRATE, {"state_t": 1.0 + st2, "cheer": Skater.CHEER_SLIDE,
				"cheer_t": st2}]
	if what.begins_with("knee@"):
		var kt := float(what.get_slice("@", 1))
		return ["knee %.2f s" % kt, Skater.State.CELEBRATE, {"state_t": kt, "cheer": Skater.CHEER_KNEE}]
	# any moment of the Monk's flurry (#173): flurry@0.2 is 0.2 s into it (a puck where the sim's blade is: Match.flurry_at)
	if what.begins_with("flurry@"):
		var ft := float(what.get_slice("@", 1))
		return ["flurry %.2f s" % ft, Skater.State.FLURRY, {"state_t": ft}]
	# any moment of the Rogue's reach round the post (#283): wrap@0.22 on the forehand, wrapb@0.22 on the backhand
	if what.begins_with("wrap"):
		var wt := float(what.get_slice("@", 1))
		var fore := what.begins_with("wrap@")
		var wk := clampf(wt / Wraparound.REACH_T, 0.0, 1.0)
		return ["%s %.2f s" % ["wrap" if fore else "wrap, backhand", wt], Skater.State.WRAP, {"state_t": wt, "wrap_fore": fore,
				"has_puck": wt <= Wraparound.REACH_T, "hand_f": lerpf(Skater.HAND_F, 0.78 if fore else -0.78, wk * wk),
				"hand_z": lerpf(Skater.CARRY_Z["light"], 1.07, wk)}]
	# any moment of a deke with the puck (#390): deke@0.18 with deke_dir -1 (as the "deke" cell), dekel@0.18 with +1
	if what.begins_with("deke@") or what.begins_with("dekel@"):
		var dt2 := float(what.get_slice("@", 1))
		var dd := 1.0 if what.begins_with("dekel") else -1.0
		return ["deke %+d %.2f s" % [int(dd), dt2], Skater.State.DEKE, {"deke_dir": dd, "state_t": dt2, "has_puck": true}]
	# any moment of a dangle (#218, #414): toe@0.06 the toe drag, across@0.1 the puck across to the backhand (and back after
	# Match.BACKHAND_KEEP), shield@0.3 / shieldb@0.3 the shield held on the forehand / backhand; skating at 5 m/s, gliding
	for dk in [["toe@", Skater.DANGLE_TOE, 1.0], ["across@", Skater.DANGLE_ACROSS, -1.0], ["shield@", Skater.DANGLE_SHIELD, 1.0],
			["shieldb@", Skater.DANGLE_SHIELD, -1.0]]:
		if what.begins_with(dk[0]):
			var gt := float(what.get_slice("@", 1))
			return ["%s %.2f s" % [String(dk[0]).trim_suffix("@"), gt], Skater.State.SKATE, {"has_puck": true,
					"vel": Vector3(0, 0, 5), "push": 0.0, "dangle_kind": dk[1], "dangle_side": dk[2], "state_t": gt}]
	# any moment of the stride (#450): stride@0.125 is an eighth of the way through its cycle
	if what.begins_with("stride@"):
		var u := float(what.get_slice("@", 1))
		return ["stride %.3f" % u, Skater.State.SKATE, {"vel": Vector3(0, 0, 7), "push": 1.0, "stride": u}]
	# any moment of the smite (#143): smite@0.25 is 0.25 s into it
	if what.begins_with("smite@"):
		var at := float(what.get_slice("@", 1))
		return ["smite %.2f s" % at, Skater.State.SMITE, {"state_t": at}]
	return [what, Skater.State.SKATE, {}]


## Puts a view in the moment: a second of the state leading up to it (so the fades have settled), then the moment.
func _pose(v: SkaterView, s: Skater, state: int, fields: Dictionary) -> void:
	s.set_state(state)
	var end_t: float = fields.get("state_t", 1.0)
	for k in fields:
		if k in ["dangle_kind", "dangle_side", "aim_deg", "held"]:
			continue
		if k == "wrap_fore":
			s.wrap_side = -Rink.attack_sign(s.team) * s.stick_side * (1.0 if fields[k] else -1.0)
		elif k != "state_t":
			s.set(k, fields[k])
	var stride_at: float = fields.get("stride", 0.0)
	var n := 60
	for i in n + 1:
		var back := (n - i) * DT
		s.state_t = maxf(0.0, end_t - back)
		if state == Skater.State.WRAP:
			s.wrap_t = end_t - back if end_t - back >= 0.0 else -1.0
		if fields.has("stride"):
			s.stride = fposmod(stride_at - back * 1.4, 1.0)
		if fields.has("dangle_kind"):
			_dangle_at(s, int(fields.dangle_kind), end_t - back, float(fields.dangle_side))
		if fields.has("aim_deg"):
			_shot_at(s, end_t - back, deg_to_rad(fields.aim_deg), fields.held)
		v.sync(s, DT)


## `t` s into a shot aimed `off` round to his stick's side of up the ice, LT held `held` s (the meter and the turn are the sim's).
func _shot_at(s: Skater, t: float, off: float, held: float) -> void:
	var it := Intent.new()
	it.aim = Vector3(0, 0, 1).rotated(Vector3.UP, off * -s.stick_side)
	it.move = Vector3(0, 0, 1)
	s.shot_way = it.aim
	var go := held if held < Match.FILL else maxf(held, Match.FILL + Match.SLAP_WINDUP)
	if t < go:
		s.set_state(Skater.State.SKATE)
		s.charge_t = t if t >= 0.0 else -1.0
		s.charge = Match.meter(t) if t >= 0.0 else -1.0
		s.slap_t = t - Match.FILL if t >= Match.FILL else -1.0
	elif s.has_puck:
		s.set_state(Skater.State.SHOOT)
		s.has_puck = false
		s.shot_kind = Match.SLAP if held >= Match.FILL else Match.held_shot(held)[0]
		s.charge_t = -1.0
		s.charge = -1.0
		s.slap_t = -1.0
	if s.state == Skater.State.SHOOT:
		s.state_t = t - go
		if s.state_t > Match.SHOOT_TIME:
			s.set_state(Skater.State.SKATE)
	var at := s.pos
	var ev: Array[Dictionary] = []
	s.skate(it, DT, ev, Vector3(0, 0, 40))
	s.pos = at


## A dangle `t` s in (none yet below 0), the puck where Match._dangle_tick has it then (its numbers; the shield held, no
## opponent near, on `side`).
func _dangle_at(s: Skater, kind: int, t: float, side: float) -> void:
	s.hand_f = Skater.HAND_F
	s.hand_z = s.carry_z()
	s.dangle = 0 if t < 0.0 else kind
	s.dangle_t = t if t >= 0.0 else -1.0
	if t < 0.0:
		return
	var r := Match.dangle_reach(s)
	var to := Vector2(Skater.HAND_F, s.carry_z())
	var move_t := Match.TOE_TIME
	var keep := Match.TOE_KEEP
	match kind:
		Skater.DANGLE_TOE:
			to = Vector2(Match.TOE_F, Match.toe_z(s))
		Skater.DANGLE_ACROSS:
			to = Vector2(-(Match.BACKHAND + Match.BACKHAND_REACH * r), Match.backhand_z(s))
			move_t = Match.ACROSS_TIME
			keep = Match.BACKHAND_KEEP
		Skater.DANGLE_SHIELD:
			to = Vector2(side * Match.shield_out(s), Match.shield_z(s))
			var at := Vector2(Skater.HAND_F, s.carry_z()).move_toward(to, Match.PUCK_SHIELD_RATE * t)
			s.hand_f = at.x
			s.hand_z = at.y
			return
	var p := to
	if t < move_t:
		var u := t / move_t
		p = Vector2(Skater.HAND_F, s.carry_z()).lerp(to, u * u * (3.0 - 2.0 * u))
	elif t >= keep:
		var b := clampf((t - keep) / Match.DANGLE_BACK, 0.0, 1.0)
		p = to.lerp(Vector2(Skater.HAND_F, s.carry_z()), b * b * (3.0 - 2.0 * b))
		if b >= 1.0:
			s.dangle = 0
			s.dangle_t = -1.0
	s.hand_f = p.x
	s.hand_z = p.y


func _run() -> void:
	Settings.put("models", "original")     # (each look as it is asked for: <look> the original, <look>_lowpoly the low-poly one, #527)
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 and not args[0].begins_with("--") else "user://shots"
	var sheet := _flag("sheet", "poses")
	var look := _flag("look", "realm_medium")
	var side := float(_flag("side", "1"))
	SkaterView.no_two = _flag("clips", "") != ""
	var world := Node3D.new()
	world.name = "Shot"
	get_root().add_child(world)
	var cells: Array = []        # [look, what]
	var cam := {}                # per cell: the camera's direction from the skater, its height, ortho size; the grid
	match sheet:
		"poses":
			var list: Array = SKATING.duplicate()
			if look.contains("goalie"):
				list += ["g_stance", "g_butterfly", "g_glove", "g_blocker", "g_pad_l", "g_pad_r", "g_five"]
			if _flag("cells", "") != "":
				list = Array(_flag("cells", "").split(","))
			var looks: Array = Array(_flag("looks", "").split(",")) if _flag("looks", "") != "" else [look]
			for lk in looks:
				for w in list:
					cells.append([lk, w])
			var view := _flag("view", "three")
			var dirs := {"three": Vector3(0.5, 0.32, 0.8), "front": Vector3(0, 0.2, 1), "side": Vector3(1, 0.15, 0),
					"back": Vector3(-0.3, 0.4, -1), "top": Vector3(0, 1, 0.2),
					"mate": Vector3(-0.2, 0.22, -1)}   # (as the player camera sees a teammate ahead, #486)
			cam = {"dir": dirs.get(view, dirs.three), "h": 0.95, "ortho": 3.8 if look.contains("goalie") else 3.0,
					"cols": 6, "res": [400, 420]}
			if _flag("res", "") != "":
				cam.res = [int(_flag("res", "").get_slice(",", 0)), int(_flag("res", "").get_slice(",", 1))]
			cam.ortho = float(_flag("ortho", str(cam.ortho)))
			cam.h = float(_flag("h", str(cam.h)))
			cam.cols = int(_flag("cols", str(cam.cols)))
		"stride":
			for i in 8:
				cells.append([look, "stride%d" % i])
			var back := _flag("view", "side") == "back"
			cam = {"dir": Vector3(-0.15, 0.55, -1.0) if back else Vector3(1.0, 0.12, 0.0), "h": 0.8,
					"ortho": 2.6 if not back else 2.4, "cols": 8, "res": [300, 340]}
		"goalie":
			for lk in ["realm_goalie", "greenskins_goalie"]:
				for w in ["g_stance", "g_glove", "g_blocker", "g_pad_l", "g_pad_r", "g_five"]:
					cells.append([lk, w])
			cam = {"dir": Vector3(0.0, 0.22, 1.0), "h": 1.0, "ortho": 3.9, "cols": 6, "res": [460, 420]}
	for i in cells.size():
		cells[i] = cells[i] + [i * 7.0, 0.0, 0.0]
	var labels := []
	var puck_mesh := CylinderMesh.new()
	puck_mesh.top_radius = Rink.PUCK_R
	puck_mesh.bottom_radius = Rink.PUCK_R
	puck_mesh.height = Rink.PUCK_H
	var puck_mat := StandardMaterial3D.new()
	puck_mat.albedo_color = Color(0.03, 0.03, 0.03)
	# (the exporter draws the first skinned character of a scene in a wrong pose: a throwaway one goes first, far off)
	var spare := SkaterView.new()
	world.add_child(spare)
	spare.setup(cells[0][0], 0, Color.WHITE)
	var ss := Skater.new()
	ss.pos = Vector3(0, -200, 0)
	spare.sync(ss, DT)
	for c in cells:
		var lk: String = c[0]
		var what: String = c[1]
		var v := SkaterView.new()
		v.name = "cell_%d" % labels.size()
		world.add_child(v)
		var team := 0 if lk.begins_with("realm") else 1
		if _flag("swap", "") != "":
			team = 1 - team   # --swap=1: the factions in each other's colours (team shading, the uniforms ticket)
		var col := Color(0.2, 0.55, 1.0) if team == 0 else Color(1.0, 0.45, 0.1)
		v.setup(lk, team, col)
		var s := Skater.new()
		s.role = {"penguin": "druid"}.get(lk.get_slice("_", 1), lk.get_slice("_", 1))
		s.team = team
		s.stick_side = side
		s.pos = Vector3(c[2], 0.0, c[3])
		s.facing = c[4]
		var label := what
		if what.begins_with("stride") and not what.begins_with("stride@"):
			var k := int(what.substr(6))
			_pose(v, s, Skater.State.SKATE, {"vel": Vector3(0, 0, 7), "push": 1.0, "stride": k / 8.0})
			label = "stride %.3f" % (k / 8.0)
		else:
			var cl := _cell(what)
			label = cl[0]
			_pose(v, s, cl[1], cl[2])
		if not s.is_goalie() and s.state in [Skater.State.SKATE, Skater.State.STOP, Skater.State.DEKE,
				Skater.State.FLURRY] or (s.state == Skater.State.WRAP and s.has_puck) or s.gloved:
			var pk := MeshInstance3D.new()
			pk.mesh = puck_mesh
			pk.material_override = puck_mat
			pk.position = s.blade() + v.puck_shift if s.state != Skater.State.FLURRY else s.pos + Match.flurry_at(s, s.state_t)
			pk.name = "puck_%d" % labels.size()
			world.add_child(pk)
		labels.append({"text": label if sheet != "goalie" else "%s: %s" % [lk.get_slice("_", 0), label],
				"pos": [s.pos.x, 0.0, s.pos.z]})
	# every skater its own skin (instances of one look share theirs, and the exporter would bind them all to one rig)
	for n in world.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin != null:
			mi.skin = mi.skin.duplicate()
	# export
	var doc := GLTFDocument.new()
	doc.visibility_mode = GLTFDocument.VISIBILITY_MODE_EXCLUDE   # (hidden pieces of an effect left out, #173)
	var state := GLTFState.new()
	var err := doc.append_from_scene(world, state)
	DirAccess.make_dir_recursive_absolute(out)
	var name := _flag("name", "%s_%s" % [sheet, look])
	var path := out.path_join(name + ".glb")
	if err == OK:
		err = doc.write_to_filesystem(state, path)
	print("SHOT ", path, " err ", err)
	var d: Vector3 = cam.dir.normalized()
	var info := {"cells": labels, "dir": [d.x, d.y, d.z], "h": cam.h, "ortho": cam.ortho, "cols": cam.cols,
			"res": cam.res}
	var f := FileAccess.open(out.path_join(name + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(info))
	f.close()
