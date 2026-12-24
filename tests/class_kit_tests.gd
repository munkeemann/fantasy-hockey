extends RefCounted
## Sim checks for the December classes (#386 the Dragon-Knight, #387 the Bulwark, #389 the Riftweaver, #388 the Bard),
## run by tests/sim_tests.gd (`ClassKitTests.new(self).run()`), counted with its own.

var t: Object                  # the sim_tests run: its ok() counts


func _init(p_t: Object) -> void:
	t = p_t


func ok(cond: bool, what: String) -> void:
	t.call("ok", cond, what)


func run() -> void:
	_dragon()
	_scorch_bites()
	_bulwark()
	_blizzard()
	_riftweaver()
	_rift_pass()
	_rift_shots()
	_rift_mate()
	_rift_follow()
	_bard()


## A match with `a` for team 0 and `b` for team 1 (three classes each), in play, everyone out of the way at the far end,
## the goalies in their creases.
func kit_match(a: Array, b: Array) -> Match:
	var m := Match.new([a, b])
	m.phase = Match.Phase.PLAY
	m.puck = Puck.new()
	for s in m.skaters:
		s.pos = Vector3(-12.0 + (s.id % 4) * 8.0, 0.0, -24.0)
		s.vel = Vector3.ZERO
		s.state = Skater.State.GOALIE if s.is_goalie() else Skater.State.SKATE
	for g in [m.goalie(0), m.goalie(1)]:
		g.pos = Rink.own_goal(g.team) + Vector3(0.0, 0.0, -signf(Rink.own_goal(g.team).z) * 0.8)
	return m


func intents(m: Match) -> Array:
	var a: Array = []
	for i in m.skaters.size():
		a.append(Intent.new())
	return a


## Steps `n` ticks, skater `who` pressing Y on the first (a bot's target `at` when given); returns every event seen.
func press_y(m: Match, who: int, n: int, at := Vector3.ZERO) -> Array:
	var seen := []
	for k in n:
		var its := intents(m)
		if k == 0:
			(its[who] as Intent).ability = true
			(its[who] as Intent).target = at
		m.step(its)
		seen.append_array(m.events)
	return seen


static func kinds(evs: Array, kind: String) -> Array:
	return evs.filter(func(e: Dictionary) -> bool: return String(e.kind) == kind)


# --- the Dragon-Knight (#386) ----------------------------------------------------------------------------------------

## #386, the owner: "Y with puck: Sets puck on fire, which briefly staggers goalie if it makes the save. Rebound is
## uncontrolled and goalie is slower to react to shots for next 1 second. Y without puck: Fire breath in a 45 degree cone
## towards cursor. Explodes lights and mediums, knocks down heavies." and "I like the scorched ice passive a lot!"
func _dragon() -> void:
	var r: Dictionary = Skater.ROLES["dragon"]
	ok(int(r.size) == 2 and Skater.weight_of("dragon") == "heavy" and "dragon" in UiText.classes()
			and Skater.ABILITIES.get("realm_dragon") == "breath" and Skater.ABILITIES.get("greenskins_dragon") == "breath"
			and Skater.PUCK_ABILITIES.get("realm_dragon") == "fire_puck" and Skater.PUCK_ABILITIES.get("greenskins_dragon") == "fire_puck"
			and Match.ability_cooldown("breath") == DragonKnight.BREATH_COOLDOWN
			and Match.ability_cooldown("fire_puck") == DragonKnight.FIRE_COOLDOWN
			and Tournament.JOBS.has("dragon") and BotMind.HABITS.has("dragon") and not CompendiumText.page("dragon", false).is_empty(),
			"#386 the Dragon-Knight: a heavy, the breath on Y and the fire shot with the puck on both sides, a job, a habit, a page")
	# The breath (#508, Sean: "significantly larger, but instead of just killing people I want it to have the light hit
	# stagger and slow them by 30%"): a light, a medium and a heavy in the cone ahead, a teammate in the cone.
	var m := kit_match(["dragon", "light", "medium"], ["light", "medium", "heavy"])
	var d := m.skaters[0]
	d.pos = Vector3(0.0, 0.0, 0.0)
	d.facing = 0.0
	m.skaters[3].pos = Vector3(0.3, 0.0, 2.0)     # light, in
	m.skaters[4].pos = Vector3(-2.4, 0.0, 4.4)    # medium, in (29 degrees off, 5 m)
	m.skaters[5].pos = Vector3(0.0, 0.0, 3.0)     # heavy, in
	m.skaters[1].pos = Vector3(0.5, 0.0, 1.5)     # teammate in the cone
	m.skaters[2].pos = Vector3(-30.0, 0.0, 0.0)
	var side := kit_match(["dragon", "light", "medium"], ["light", "medium", "heavy"])
	m.give_puck(m.skaters[3])
	var evs := press_y(m, 0, 15, Vector3(0.0, 0.0, 3.0))
	var caught := [m.skaters[3], m.skaters[4], m.skaters[5]]
	var free_top := func(o: Skater) -> float:     # (its top speed without the slow: the puck slows a carrier too)
		var t := o.singe_t
		o.singe_t = 0.0
		var v := o.top_speed(false)
		o.singe_t = t
		return v
	var as_told := 0
	for o: Skater in caught:
		if o.state == Skater.State.SKATE and o.reel > 0.0 and o.singe_t > 0.0 \
				and absf(o.top_speed(false) / float(free_top.call(o)) - 0.7) < 0.001:
			as_told += 1
	ok(as_told == 3
			and m.skaters[5].reel < m.skaters[3].reel and m.skaters[3].has_puck
			and m.skaters[1].reel == 0.0 and m.skaters[1].singe_t == 0.0 and int(m.stats["breath_hits"][0]) == 3
			and kinds(evs, "breath").size() == 1 and kinds(evs, "breath_hit").size() == 3
			and absf(d.ability_cd - (DragonKnight.BREATH_COOLDOWN - 14.0 / 60.0)) < 0.02,
			"#508: the breath staggers everyone in the cone (%.2f %.2f, a heavy %.2f s) and slows them 30%%, kills nobody, leaves the puck, spares a teammate, and starts its wait (cd %.2f)"
			% [m.skaters[3].reel, m.skaters[4].reel, m.skaters[5].reel, d.ability_cd])
	for k in roundi(DragonKnight.BREATH_SLOW_TIME * 60.0):
		m.step(intents(m))
	var over := 0
	for o: Skater in caught:
		if o.singe_t == 0.0 and o.reel == 0.0 and DragonKnight.slowed(o) == 0.0:
			over += 1
	ok(over == 3,
			"#508: %.1f s later they skate as fast as ever" % DragonKnight.BREATH_SLOW_TIME)
	# at full speed he loses 30% of what he has, at once
	var mv := kit_match(["dragon", "light", "medium"], ["light", "medium", "heavy"])
	var fast := mv.skaters[4]
	fast.pos = Vector3(-3.0, 0.0, 3.0)
	fast.vel = Vector3(9.0, 0.0, 0.0)
	fast.facing = PI * 0.5
	fast.singe_t = DragonKnight.BREATH_SLOW_TIME
	for k in 16:
		var its := intents(mv)
		(its[4] as Intent).move = Vector3(1.0, 0.0, 0.0)
		mv.step(its)
	ok(fast.vel.length() < 6.6 and fast.vel.length() > 5.6, "#508: at 9 m/s he drops to %.1f m/s" % fast.vel.length())
	# Out of the cone: wide of it, behind him, past its reach; and one in holy light shrugs it off.
	var ds := side.skaters[0]
	ds.pos = Vector3.ZERO
	ds.facing = 0.0
	side.skaters[3].pos = Vector3(3.6, 0.0, 2.0)    # 61 degrees off
	side.skaters[4].pos = Vector3(0.0, 0.0, -2.0)   # behind
	side.skaters[5].pos = Vector3(0.0, 0.0, 7.0)    # too far
	side.skaters[1].pos = Vector3(-30.0, 0.0, 0.0)
	side.skaters[2].pos = Vector3(-30.0, 0.0, 5.0)
	press_y(side, 0, 30, Vector3(0.0, 0.0, 3.0))
	ok(side.skaters[3].singe_t == 0.0 and side.skaters[4].singe_t == 0.0 and side.skaters[5].singe_t == 0.0
			and int(side.stats["breaths"][0]) == 1,
			"#386: the breath misses a skater 61 degrees off, one behind and one past %.1f m" % DragonKnight.BREATH_LEN)
	var mh := kit_match(["dragon", "light", "medium"], ["light", "medium", "paladin"])
	mh.skaters[0].pos = Vector3.ZERO
	mh.skaters[5].pos = Vector3(0.0, 0.0, 2.5)
	mh.skaters[5].holy_t = 0.0
	var hev := press_y(mh, 0, 20, Vector3(0.0, 0.0, 3.0))
	ok(mh.skaters[5].singe_t == 0.0 and mh.skaters[5].reel == 0.0 and kinds(hev, "holy_block").size() == 1,
			"#386: a Paladin in holy light shrugs the breath off")
	# The fire shot: Y with the puck arms it (the wait starts), a pass loses it, a shot burns.
	var mf := kit_match(["dragon", "light", "medium"], ["light", "medium", "heavy"])
	var df := mf.skaters[0]
	df.pos = Vector3(0.0, 0.0, Rink.GOAL_Z - 7.0)
	df.facing = 0.0
	mf.give_puck(df)
	var aev := press_y(mf, 0, 2)
	ok(df.fire_armed and kinds(aev, "fire_arm").size() == 1 and df.ability_cd > DragonKnight.FIRE_COOLDOWN - 0.1,
			"#386: Y with the puck arms the fire shot and starts the wait")
	var g := mf.goalie(1)
	var at := Vector3(g.pos.x, 1.0, g.pos.z)
	mf.release(df, at, 20.0, true)
	ok(mf.puck.fire == df.id and not df.fire_armed, "#386: the armed shot burns (Puck.fire)")
	var sev := []
	for k in 60:
		mf.step(intents(mf))
		sev.append_array(mf.events)
		if not kinds(sev, "fire_save").is_empty():
			break
	ok(kinds(sev, "fire_save").size() == 1 and mf.puck.holder != g.id and kinds(sev, "whistle").is_empty()
			and g.stagger_t > 0.0 and mf.puck.vel.length() > 5.0 and int(mf.stats["fire_saves"][0]) == 1,
			"#386: the goalie can't hold the fire shot (a 20 m/s shot at its chest it would smother): it comes off him hot (%.1f m/s), and he is staggered (%.2f s)"
			% [mf.puck.vel.length(), g.stagger_t])
	ok(DragonKnight.late(g) == DragonKnight.STAGGER_LATE, "#386: a staggered goalie reads shots %.2f s later" % DragonKnight.STAGGER_LATE)
	for k in 70:
		mf.step(intents(mf))
	ok(g.stagger_t == 0.0 and DragonKnight.late(g) == 0.0, "#386: the stagger is over after %.1f s" % DragonKnight.STAGGER_TIME)
	# The same shot unarmed is held.
	var mc := kit_match(["dragon", "light", "medium"], ["light", "medium", "heavy"])
	var dc := mc.skaters[0]
	dc.pos = Vector3(0.0, 0.0, Rink.GOAL_Z - 7.0)
	mc.give_puck(dc)
	var gc := mc.goalie(1)
	mc.release(dc, Vector3(gc.pos.x, 1.0, gc.pos.z), 20.0, true)
	for k in 60:
		mc.step(intents(mc))
		if mc.puck.holder == gc.id or mc.phase != Match.Phase.PLAY:
			break
	ok(mc.puck.fire < 0 and (mc.puck.holder == gc.id or mc.phase == Match.Phase.WHISTLE),
			"#386: the same shot without the fire the goalie holds")
	# Passing with it armed loses it.
	var ml := kit_match(["dragon", "light", "medium"], ["light", "medium", "heavy"])
	ml.skaters[0].pos = Vector3.ZERO
	ml.give_puck(ml.skaters[0])
	press_y(ml, 0, 2)
	ml.pass_puck(ml.skaters[0], Vector3(1.0, 0.0, 0.0), 0.5)
	ml.step(intents(ml))
	ok(not ml.skaters[0].fire_armed and ml.puck.fire < 0, "#386: a pass loses the armed fire shot")
	# Scorched ice: he skates fast down the ice past an opponent standing on his line; she is slowed once his fire is
	# under her, he isn't (his own trail), and a teammate isn't.
	var ms := kit_match(["dragon", "light", "medium"], ["light", "medium", "heavy"])
	var dd := ms.skaters[0]
	dd.pos = Vector3(0.0, 0.0, -10.0)
	dd.facing = 0.0
	dd.vel = Vector3(0.0, 0.0, 9.0)
	var foe := ms.skaters[3]
	foe.pos = Vector3(0.2, 0.0, -2.0)
	var mate := ms.skaters[1]
	mate.pos = Vector3(-20.0, 0.0, -4.0)
	var scorched := false
	var slowed := 1.0
	for k in 120:
		var its := intents(ms)
		(its[0] as Intent).move = Vector3(0.0, 0.0, 1.0)
		(its[0] as Intent).sprint = true
		if dd.pos.z > foe.pos.z - 1.5 and dd.pos.z < foe.pos.z + 1.5:
			dd.pos.x = 1.6    # (round her, not through her: the trail is laid beside her, she steps onto it below)
		ms.step(its)
		if dd.pos.z > foe.pos.z + 3.0 and not scorched:
			foe.pos = Vector3(0.0, 0.0, -6.0)   # onto his line behind him, where the fire still burns
			mate.pos = Vector3(0.0, 0.0, -7.0)
		if foe.scorch_t > 0.0:
			scorched = true
			slowed = foe.top_speed(false) / float(foe.stats()["top"])
	ok(scorched and absf(slowed - (1.0 - DragonKnight.SCORCH_SLOW)) < 0.001 and dd.scorch_t == 0.0 and mate.scorch_t == 0.0
			and int(ms.stats["scorches"][0]) >= 1,
			"#386: an opponent on his trail is slowed to %d%% (%.2f), not him or a teammate" % [roundi((1.0 - DragonKnight.SCORCH_SLOW) * 100.0), slowed])
	# Online: his fields and the puck's fire go in the snapshots.
	var f := NetSnap.fields()
	ok("breath_t" in f.skater and "fire_armed" in f.skater and "fire_out" in f.skater and "scorch_t" in f.skater and "singe_t" in f.skater
			and "stagger_t" in f.skater and "breath_dir" in f.skater and "fire" in f.puck and not "trail" in f.skater,
			"#386: the breath, the fire shot, the scorch and the stagger go online")
	# Bots: a Dragon-Knight bot breathes on a carrier in reach.
	var mb := kit_match(["dragon", "light", "medium"], ["light", "medium", "heavy"])
	mb.skaters[0].pos = Vector3.ZERO
	mb.skaters[0].facing = 0.0
	mb.skaters[3].pos = Vector3(0.5, 0.0, 2.5)
	mb.give_puck(mb.skaters[3])
	var bi := Bot.think(mb, 0)
	for k in 20:
		if bi.ability:
			break
		bi = Bot.think(mb, 0)   # (a bot presses what it wants only so often a tick: BotMind's keen)
	ok(bi.ability and bi.target.z > 1.0, "#386: a Dragon-Knight bot breathes fire on a carrier in reach")


## #456, the owner: "it seems like the dragon's trail doesn't slow people". A skater flat out who crosses his fire is
## braked down to the lowered top speed and ends well behind where she'd have been, gliding or skating; one already slower
## than that loses the same share of the speed she has (half of those caught are); one in holy light
## shrugs it off; a client's own skater worked out ahead (OwnSkater) loses the same speed.
func _scorch_bites() -> void:
	for glide in [false, true]:
		var on := _across(glide, false)
		var off := _across(glide, false, false)
		ok(int(on.n) == 1 and float(on.low) < float(off.low) - 1.5 and float(off.z) - float(on.z) > 2.5,
				"#456: %s across his trail she drops to %.1f m/s (%.1f without) and is %.1f m behind after 1.5 s" % [
				"gliding" if glide else "sprinting", on.low, off.low, float(off.z) - float(on.z)])
	for glide in [false, true]:
		var on := _across(glide, false, true, 7.0)
		var off := _across(glide, false, false, 7.0)
		ok(int(on.n) == 1 and float(on.low) < 5.6 and float(on.low) > 4.0 and float(off.z) - float(on.z) > 2.0,
				"#456: %s across his trail at only 7 m/s she still drops to %.1f m/s (%.1f without) and is %.1f m behind" % [
				"gliding" if glide else "skating", on.low, off.low, float(off.z) - float(on.z)])
	# the flames go with the slow: on a class whose ClassFx stays, none are kept to show at the old place next time
	var fx := ClassFx.new()
	fx._burn = DragonFire.new()
	fx.add_child(fx._burn)
	fx._scorched(Skater.new(), 0.01)
	ok(fx._burn == null, "#456: the slow over, the flames on the legs are gone, not hidden")
	fx.free()
	var lit := _across(false, true)
	var clear := _across(false, true, false)
	ok(int(lit.n) == 0 and int(lit.shrugs) == 1 and absf(float(lit.z) - float(clear.z)) < 0.001,
			"#456: in holy light she shrugs his fire off (%d scorched, %d shrugged)" % [lit.n, lit.shrugs])
	# online: the host's match and the client's own copy of the skater, from one snapshot on, the same intents
	var m := kit_match(["rogue", "light", "medium"], ["dragon", "medium", "heavy"])
	var s := m.skaters[0]
	s.pos = Vector3(6.0, 0.0, -10.0)
	s.vel = Vector3(0.0, 0.0, 12.0)
	s.scorch_t = DragonKnight.SCORCH_TIME
	var own := OwnSkater.new()
	own.begin(m, [0])
	NetSnap.write_skater(own._sim.skaters[0], NetSnap.grab(m)[2])
	own._sim.phase = Match.Phase.PLAY
	var off_v := 0.0
	var off_p := 0.0
	for k in 70:
		var its := intents(m)
		(its[0] as Intent).move = Vector3(0.0, 0.0, 1.0) if k < 20 or k > 40 else Vector3.ZERO
		m.step(its)
		own._tick_one(own._sim.skaters[0], its[0])
		off_v = maxf(off_v, own._sim.skaters[0].vel.distance_to(s.vel))
		off_p = maxf(off_p, own._sim.skaters[0].pos.distance_to(s.pos))
	ok(s.scorch_t == 0.0 and off_v < 0.001 and off_p < 0.001,
			"#456: a client's own scorched skater goes as the host's (off %.4f m/s, %.4f m at the most)" % [off_v, off_p])


## A Rogue at `speed` up the ice across a Dragon-Knight's trail (`fire`: laid there), `lit`: in holy light. Returns
## {n: times scorched, shrugs, low: her slowest, z: how far up the ice after 1.5 s}.
func _across(glide: bool, lit: bool, fire := true, speed := 13.0) -> Dictionary:
	var m := kit_match(["dragon", "light", "medium"], ["rogue", "medium", "heavy"])
	var v := m.skaters[3]
	v.pos = Vector3(6.0, 0.0, -10.0)
	v.facing = 0.0
	v.vel = Vector3(0.0, 0.0, speed)
	v.holy_t = 0.0 if lit else -1.0
	if fire:
		for i in 7:
			m.skaters[0].trail.append(Vector3(5.0 + 0.35 * i, 0.0, -9.0))
			m.skaters[0].trail_t.append(m._time - 0.4)
	var out := {"n": 0, "shrugs": 0, "low": 99.0, "z": 0.0}
	for k in 90:
		var its := intents(m)
		if not glide:
			(its[3] as Intent).move = Vector3(0.0, 0.0, 1.0)
			(its[3] as Intent).sprint = speed > 10.0
		m.step(its)
		out.n += kinds(m.events, "scorched").size()
		out.shrugs += kinds(m.events, "holy_block").size()
		out.low = minf(out.low, v.vel.length())
	out.z = v.pos.z
	return out


# --- the Bulwark (#387) ----------------------------------------------------------------------------------------------

## A loose puck at `at` going `vel`, last off team 1's skater 3 (a shot when `shot`).
func loose(m: Match, at: Vector3, vel: Vector3, shot := true) -> void:
	m.puck.holder = -1
	for s in m.skaters:
		s.has_puck = false
	m.puck.pos = at
	m.puck.vel = vel
	m.puck.flight_t = 0.3
	m.puck.last_touch = 3
	m.puck.last_team = 1
	m.puck.shot_by = 3 if shot else -1


## #387, the owner: "Creates a magic shield held in front of him (tracks with crosshairs) for 2 seconds. The shield has a
## wider hitbox and is used to deflect pucks" and "maybe a sound effect when the puck hits him that shows it he absorbed
## the impact". The big body (the passive) is Claude's; the blizzard (with the puck): _blizzard.
func _bulwark() -> void:
	ok(int(Skater.ROLES["bulwark"].size) == 2 and "bulwark" in UiText.classes()
			and Skater.ABILITIES.get("realm_bulwark") == "ward" and Skater.ABILITIES.get("greenskins_bulwark") == "ward"
			and Skater.PUCK_ABILITIES.get("realm_bulwark") == "storm" and Skater.PUCK_ABILITIES.get("greenskins_bulwark") == "storm"
			and Match.ability_cooldown("ward") == Bulwark.WARD_COOLDOWN and Match.ability_cooldown("storm") == Bulwark.STORM_COOLDOWN
			and Tournament.JOBS.has("bulwark") and BotMind.HABITS.has("bulwark") and not CompendiumText.page("bulwark", false).is_empty(),
			"#387 the Bulwark: a heavy, the ward on Y and the blizzard with the puck on both sides, a job, a habit, a page")
	# The ward: up in front of him, a shot at it from ahead bounces back the way it came.
	var m := kit_match(["bulwark", "light", "medium"], ["light", "medium", "heavy"])
	var b := m.skaters[0]
	b.pos = Vector3.ZERO
	b.facing = 0.0
	loose(m, Vector3(0.3, Rink.PUCK_H, 6.0), Vector3(0.0, 0.0, -1.0))   # (the bot's ward faces the puck)
	var evs := press_y(m, 0, 2)
	ok(b.ward_t > 0.0 and b.ward_dir.z > 0.95 and kinds(evs, "ward").size() == 1, "#387: Y raises the ward in front of him")
	loose(m, Vector3(0.3, 0.5, 6.0), Vector3(0.0, 0.0, -22.0))
	var hit := []
	for k in 30:
		var its := intents(m)
		m.step(its)
		hit.append_array(kinds(m.events, "ward_hit"))
		if not hit.is_empty():
			break
	m.step(intents(m))
	ok(hit.size() == 1 and m.puck.vel.z > 8.0 and m.puck.holder < 0 and int(m.stats["ward_deflects"][0]) == 1
			and int(m.stats["blocks"][0]) == 1,
			"#387: a 22 m/s shot at the ward bounces back off it (%.1f m/s back), a block" % m.puck.vel.z)
	# Wide of it, the puck goes by.
	var by := []
	for x: float in [Bulwark.WARD_HALF - 0.1, Bulwark.WARD_HALF + 0.1]:
		loose(m, Vector3(x, 0.5, 6.0), Vector3(0.0, 0.0, -22.0))
		b.ward_t = 1.0
		b.ward_dir = Vector3(0.0, 0.0, 1.0)
		for k in 30:
			var its := intents(m)
			(its[0] as Intent).aim_from = Vector3(0.0, 2.6, -5.4)       # (a person's crosshair, straight ahead)
			(its[0] as Intent).aim = (Vector3(0.0, 0.0, 8.0) - Vector3(0.0, 2.6, -5.4)).normalized()
			m.step(its)
		by.append(m.puck.pos.z < -3.0)
	ok(by == [false, true], "#387: a shot just inside the ward's end bounces off it, one just outside goes past (%.1f m to a side)" % Bulwark.WARD_HALF)
	# It turns with a person's crosshair, and comes down after its time.
	var mt := kit_match(["bulwark", "light", "medium"], ["light", "medium", "heavy"])
	var bt := mt.skaters[0]
	bt.pos = Vector3.ZERO
	bt.facing = 0.0
	var spot := Vector3(6.0, 0.0, 3.0)
	var turned := false
	for k in int(Bulwark.WARD_TIME * 60.0) + 10:
		var its := intents(mt)
		var it: Intent = its[0]
		it.aim_from = Vector3(0.0, 3.0, -4.0)
		it.aim = (spot - it.aim_from).normalized()
		it.ability = k == 0
		mt.step(its)
		if k == 40:
			turned = bt.ward_dir.angle_to(spot.normalized()) < 0.12
	ok(turned and bt.ward_t == 0.0, "#387: the ward turns to a person's crosshair, and is down after %.1f s" % Bulwark.WARD_TIME)
	# The big body: standing, a hard shot at him dies at his feet; skating, it bounces off as off anyone.
	var soaked := []
	for v in [0.0, 5.0]:
		var ma := kit_match(["bulwark", "light", "medium"], ["light", "medium", "heavy"])
		var ba := ma.skaters[0]
		ba.pos = Vector3(0.0, 0.0, 0.0)
		ba.facing = PI * 0.5
		ba.vel = Vector3(v, 0.0, 0.0)
		loose(ma, Vector3(0.0, 0.3, 7.0), Vector3(0.0, 0.0, -24.0))
		var ab := 0
		for k in 30:
			ba.vel = Vector3(v, 0.0, 0.0)
			ma.step(intents(ma))
			ab += kinds(ma.events, "absorb").size()
			if ab > 0:
				break
		soaked.append([ab, Vector2(ma.puck.vel.x - ba.vel.x, ma.puck.vel.z - ba.vel.z).length()])
	ok(int(soaked[0][0]) == 1 and float(soaked[0][1]) < 0.5 and int(soaked[1][0]) == 0,
			"#387: a 24 m/s shot dies at his feet standing; skating it doesn't (%s)" % str(soaked))
	# Online.
	var f := NetSnap.fields()
	ok("ward_t" in f.skater and "ward_dir" in f.skater and "storm_t" in f.skater and "chill_t" in f.skater
			and "absorb_t" in f.skater, "#387, #476: the ward, the blizzard and the soak go online")
	# Bots: a Bulwark bot raises the ward in a carrier's lane to his net as it winds up.
	var mb := kit_match(["bulwark", "light", "medium"], ["light", "medium", "heavy"])
	var own := Rink.own_goal(0)
	var out := -signf(own.z)
	var bb := mb.skaters[0]
	bb.pos = own + Vector3(0.0, 0.0, out * 5.0)
	var c := mb.skaters[3]
	c.pos = own + Vector3(0.0, 0.0, out * 10.0)
	c.facing = atan2(-out * 0.0, -out)
	mb.give_puck(c)
	c.charge_t = 0.2
	var bi := Bot.think(mb, 0)
	for k in 20:
		if bi.ability:
			break
		bi = Bot.think(mb, 0)
	ok(bi.ability, "#387: a Bulwark bot raises the ward in a carrier's lane as it winds up")


## #476, the owner: "let's have him slow everyone in a wide area around him when he has the puck ... reduce enemy speed by
## 50% for 3S if they're in the area".
func _blizzard() -> void:
	# Three opponents: one skating through the storm and out, one outside it who comes in late, one who stays out; a teammate in it.
	var m := kit_match(["bulwark", "light", "medium"], ["light", "medium", "heavy"])
	var b := m.skaters[0]
	b.pos = Vector3.ZERO
	b.facing = 0.0
	m.give_puck(b)
	var near := m.skaters[3]
	var late := m.skaters[4]
	var far := m.skaters[5]
	var mate := m.skaters[1]
	near.pos = Vector3(4.0, 0.0, -4.0)
	near.vel = Vector3(0.0, 0.0, 11.0)
	late.pos = Vector3(-(Bulwark.STORM_R + 1.0), 0.0, 0.0)
	far.pos = Vector3(12.0, 0.0, -20.0)
	mate.pos = Vector3(2.0, 0.0, 2.0)
	var full := near.top_speed(true)
	var goalies_free := true
	var slowed_at := -1
	var out_at := -1               # the tick the sprinter was free again, and how far from him
	var out_d := 0.0
	var fast := 0.0
	var usual := b.top_speed(true)
	var late_t := -1.0
	var caught := {}
	var ended := {}
	for k in int(Bulwark.STORM_TIME * 60.0) + 20:
		var its := intents(m)
		(its[0] as Intent).ability = k == 0
		(its[3] as Intent).move = Vector3(0.0, 0.0, 1.0)
		(its[3] as Intent).sprint = true
		if k == 60:
			late.pos = Vector3(-3.0, 0.0, 0.0)
		b.pos = Vector3.ZERO                 # (he stands; the sprinter skates out of it up the ice)
		b.vel = Vector3.ZERO
		m.step(its)
		for e in kinds(m.events, "chilled"):
			caught[int(e.who)] = int(caught.get(int(e.who), 0)) + 1
		for g in m.skaters:
			goalies_free = goalies_free and (not g.is_goalie() or g.chill_t == 0.0)
		if slowed_at < 0 and near.vel.length() <= full * (1.0 - Bulwark.CHILL_SLOW) + 0.05:
			slowed_at = k
		if k == 60:
			fast = b.top_speed(true)
		if caught.has(3) and near.chill_t <= 0.0 and out_at < 0:
			out_at = k
			out_d = near.pos.distance_to(b.pos)
		if k == 61:
			late_t = late.chill_t
		for o in [near, late]:
			if caught.has(o.id) and o.chill_t <= 0.0 and not ended.has(o.id):
				ended[o.id] = k
	ok(caught == {3: 1, 4: 1} and mate.chill_t == 0.0 and far.chill_t == 0.0 and goalies_free
			and int(m.stats["storms"][0]) == 1 and int(m.stats["chills"][0]) == 2,
			"#476: the blizzard slows the opponents it touches, once each, not a teammate, one out of it or a goalie (%s)" % str(caught))
	ok(slowed_at > 5 and slowed_at < 40 and out_at < int(Bulwark.STORM_TIME * 60.0) - 10
			and out_d > Bulwark.STORM_R + Bulwark.CHILL_OUT and out_d < Bulwark.STORM_R + Bulwark.CHILL_OUT + 0.3,
			"#476, #499: a sprinter in it is braked to half speed in %.2f s, and free once out of it (%.2f s, %.1f m off)" % [
			slowed_at / 60.0, out_at / 60.0, out_d])
	ok(absf(fast - usual * Bulwark.STORM_SPEED) < 0.01 and is_equal_approx(b.top_speed(true), usual),
			"#499: he skates faster while it blows, as usual after it (%.1f, %.1f m/s)" % [fast, usual])
	ok(absf(late_t - (Bulwark.STORM_TIME - 61.0 / 60.0)) < 0.05 and ended.size() == 2
			and absi(int(ended[4]) - int(Bulwark.STORM_TIME * 60.0)) <= 2 and is_equal_approx(near.top_speed(true), full),
			"#476: one who comes in late is slowed for what is left; it ends after %.0f s (%s)" % [Bulwark.STORM_TIME, str(ended)])
	ok(absf(b.ability_cd - (Bulwark.STORM_COOLDOWN - (Bulwark.STORM_TIME * 60.0 + 19.0) / 60.0)) < 0.05, "#476: its wait starts as he calls it")
	# Floored, he loses it and everyone is free; in holy light nobody is slowed.
	var mf := kit_match(["bulwark", "light", "medium"], ["light", "medium", "heavy"])
	var bf := mf.skaters[0]
	bf.pos = Vector3.ZERO
	mf.give_puck(bf)
	mf.skaters[3].pos = Vector3(3.0, 0.0, 0.0)
	mf.skaters[4].pos = Vector3(-3.0, 0.0, 0.0)
	mf.skaters[4].holy_t = 0.0
	press_y(mf, 0, 5)
	var held := [mf.skaters[3].chill_t > 0.0, mf.skaters[4].chill_t > 0.0, "storm" in mf.concentration(bf)]
	mf._floor(bf, Vector3(0.0, 0.0, 1.0), 1.0, 3)
	ok(held == [true, false, true] and bf.storm_t == 0.0 and mf.skaters[3].chill_t == 0.0,
			"#476: holy light keeps the cold off; floored, he loses the blizzard and whom it slowed is free (%s)" % str(held))
	# Without the puck Y is the ward still.
	var mw := kit_match(["bulwark", "light", "medium"], ["light", "medium", "heavy"])
	press_y(mw, 0, 2)
	ok(mw.skaters[0].storm_t == 0.0 and mw.skaters[0].ward_t > 0.0, "#476: without the puck Y raises the ward, no blizzard")
	# A client's own slowed skater, from one snapshot on, goes as the host's.
	var mo := kit_match(["rogue", "light", "medium"], ["bulwark", "medium", "heavy"])
	var s := mo.skaters[0]
	s.pos = Vector3(6.0, 0.0, -10.0)
	s.vel = Vector3(0.0, 0.0, 12.0)
	s.chill_t = 1.0
	s.chill_by = 3
	mo.skaters[3].storm_t = 1.0
	var own := OwnSkater.new()
	own.begin(mo, [0])
	NetSnap.write_skater(own._sim.skaters[0], NetSnap.grab(mo)[2])
	own._sim.phase = Match.Phase.PLAY
	var off := 0.0
	for k in 80:
		var its := intents(mo)
		(its[0] as Intent).move = Vector3(0.0, 0.0, 1.0) if k < 20 or k > 40 else Vector3.ZERO
		mo.skaters[3].pos = s.pos + Vector3(4.0, 0.0, 0.0)      # (his storm stays over it)
		mo.step(its)
		own._tick_one(own._sim.skaters[0], its[0])
		off = maxf(off, own._sim.skaters[0].pos.distance_to(s.pos))
	ok(s.chill_t == 0.0 and off < 0.001, "#476: a client's own slowed skater goes as the host's (off %.4f m)" % off)
	# ... and a client's own Bulwark, faster in his storm.
	var mg := kit_match(["bulwark", "light", "medium"], ["light", "medium", "heavy"])
	var g := mg.skaters[0]
	g.pos = Vector3(6.0, 0.0, -20.0)
	g.storm_t = 1.0
	var og := OwnSkater.new()
	og.begin(mg, [0])
	NetSnap.write_skater(og._sim.skaters[0], NetSnap.grab(mg)[2])
	og._sim.phase = Match.Phase.PLAY
	var off_g := 0.0
	for k in 100:
		var its := intents(mg)
		(its[0] as Intent).move = Vector3(0.0, 0.0, 1.0)
		(its[0] as Intent).sprint = true
		mg.step(its)
		og._tick_one(og._sim.skaters[0], its[0])
		off_g = maxf(off_g, og._sim.skaters[0].pos.distance_to(g.pos))
	ok(g.storm_t == 0.0 and off_g < 0.001, "#499: a client's own Bulwark in his storm goes as the host's (off %.4f m)" % off_g)
	# A bot with the puck and an opponent on him calls it; with nobody near he doesn't.
	var called := []
	for close: bool in [true, false]:
		var mb := kit_match(["bulwark", "light", "medium"], ["light", "medium", "heavy"])
		var bb := mb.skaters[0]
		bb.pos = Vector3.ZERO
		mb.give_puck(bb)
		for i in 3:
			mb.skaters[3 + i].pos = Vector3(2.5, 0.0, 1.0 + i) if close else Vector3(-12.0, 0.0, -20.0 + i)
		var n := 0
		for k in 200:
			var it := Intent.new()
			Bulwark.bot_carry(mb, bb, it)
			n += int(it.ability)
		called.append(n > 0)
	ok(called == [true, false], "#476: a bot calls it with opponents on him, not alone (%s)" % str(called))


# --- the Riftweaver (#389) -------------------------------------------------------------------------------------------

## Skater 0 presses Y with the left stick `move` (ZERO: centred); one tick. Returns the events.
func blink_now(m: Match, move: Vector3) -> Array:
	var its := intents(m)
	(its[0] as Intent).ability = true
	(its[0] as Intent).move = move
	m.step(its)
	return m.events.duplicate()


## #389, the owner: "For both, quickly teleport 10 ft in direction of LS. This can be used to get ahead, avoid a check, or
## even teleport from behind the net to shoot" and "warps the space around him like a black hole, altering vision and
## puck trajectories. Make it visual distortion too. But a very small area, like 2 ft radius."
func _riftweaver() -> void:
	ok(int(Skater.ROLES["riftweaver"].size) == 0 and "riftweaver" in UiText.classes()
			and Skater.ABILITIES.get("realm_riftweaver") == "blink" and Skater.ABILITIES.get("greenskins_riftweaver") == "blink"
			and Skater.PUCK_ABILITIES.get("realm_riftweaver") == "blink" and Skater.PUCK_ABILITIES.get("greenskins_riftweaver") == "blink"
			and Match.ability_cooldown("blink") == Riftweaver.BLINK_COOLDOWN and absf(Riftweaver.BLINK_DIST - 3.048) < 0.01
			and Riftweaver.WARP_R > Match.PICK_BODY * 3.0
			and Tournament.JOBS.has("riftweaver") and BotMind.HABITS.has("riftweaver") and not CompendiumText.page("riftweaver", false).is_empty(),
			"#389 the Riftweaver: a light, the blink on Y with and without the puck on both sides, 10 ft, a warp far past the reach he takes a puck in, a job, a habit, a page")
	# Straight ahead with the stick centred; the left stick's way otherwise; his speed kept.
	var m := kit_match(["riftweaver", "light", "medium"], ["light", "medium", "heavy"])
	var w := m.skaters[0]
	w.pos = Vector3(0.0, 0.0, -5.0)
	w.facing = 0.0
	w.vel = Vector3(0.0, 0.0, 4.0)
	var z0 := w.pos.z + w.vel.z / 60.0
	var evs := blink_now(m, Vector3.ZERO)
	ok(absf(w.pos.z - z0 - Riftweaver.BLINK_DIST) < 0.15 and absf(w.pos.x) < 0.05 and w.vel.z > 3.5
			and kinds(evs, "blink").size() == 1 and w.ability_cd > Riftweaver.BLINK_COOLDOWN - 0.1,
			"#389: Y with the stick centred blinks him 10 ft straight ahead, his speed kept (%.2f m)" % (w.pos.z - z0))
	var m2 := kit_match(["riftweaver", "light", "medium"], ["light", "medium", "heavy"])
	var w2 := m2.skaters[0]
	w2.pos = Vector3(0.0, 0.0, -5.0)
	w2.facing = 0.0
	m2.give_puck(w2)
	blink_now(m2, Vector3(1.0, 0.0, 0.0))
	m2.step(intents(m2))
	ok(absf(w2.pos.x - Riftweaver.BLINK_DIST) < 0.15 and w2.has_puck and m2.puck.holder == w2.id
			and m2.puck.pos.distance_to(m2.blade_spot(w2)) < 0.3,
			"#389: with the puck he blinks the left stick's way and keeps it on his stick")
	# Never into the boards: cut short; flat against them, nothing and no wait.
	var mb := kit_match(["riftweaver", "light", "medium"], ["light", "medium", "heavy"])
	var wb := mb.skaters[0]
	wb.pos = Vector3(Rink.HALF_W - 1.8, 0.0, 0.0)
	blink_now(mb, Vector3(1.0, 0.0, 0.0))
	var short := wb.pos.x
	var mb2 := kit_match(["riftweaver", "light", "medium"], ["light", "medium", "heavy"])
	var wb2 := mb2.skaters[0]
	wb2.pos = Vector3(Rink.HALF_W - 0.6, 0.0, 0.0)
	var x0 := wb2.pos.x
	blink_now(mb2, Vector3(1.0, 0.0, 0.0))
	ok(short > Rink.HALF_W - 1.8 + Riftweaver.BLINK_MIN - 0.01 and Rink.board_sd(wb.pos) <= -Riftweaver.BOARD_ROOM + 0.01
			and absf(wb2.pos.x - x0) < 0.2 and wb2.ability_cd <= 0.0 and wb2.blink_t < 0.0,
			"#389: toward the boards the blink comes up short of them; against them nothing happens and no wait is spent")
	# Never into a net or a crease; from behind their net he comes out in front of the goal line to shoot.
	var g := Rink.target_goal(0)
	var s := signf(g.z)
	var mn := kit_match(["riftweaver", "light", "medium"], ["light", "medium", "heavy"])
	var wn := mn.skaters[0]
	wn.pos = Vector3(0.0, 0.0, g.z - s * 4.5)
	wn.facing = 0.0 if s > 0.0 else PI
	blink_now(mn, Vector3(0.0, 0.0, s))
	var mr := kit_match(["riftweaver", "light", "medium"], ["light", "medium", "heavy"])
	var wr := mr.skaters[0]
	wr.pos = Vector3(2.6, 0.0, g.z + s * 1.6)
	mr.give_puck(wr)
	blink_now(mr, Vector3(0.0, 0.0, -s))
	ok(not Match._in_crease(wn.pos) and (g.z - wn.pos.z) * s > Rink.CREASE_R
			and (g.z - wr.pos.z) * s > 1.0 and not Match._in_crease(wr.pos) and wr.has_puck,
			"#389: toward the net the blink stops short of the crease; from behind the net he comes out in front of the goal line with the puck (%.1f m out)" % ((g.z - wr.pos.z) * s))
	var f := NetSnap.fields()
	ok("blink_t" in f.skater and "blink_from" in f.skater and "warp_in" in f.skater, "#389: the blink goes online")
	# Bots: to a loose puck 4 m off that an opponent is nearer to.
	var mt := kit_match(["riftweaver", "light", "medium"], ["light", "medium", "heavy"])
	mt.skaters[0].pos = Vector3(0.0, 0.0, 0.0)
	loose(mt, Vector3(0.0, Rink.PUCK_H, 4.0), Vector3.ZERO, false)
	mt.skaters[3].pos = Vector3(0.0, 0.0, 7.0)
	var bi := Bot.think(mt, 0)
	for k in 20:
		if bi.ability:
			break
		bi = Bot.think(mt, 0)
	ok(bi.ability and bi.move.z > 0.8, "#389: a Riftweaver bot blinks to a loose puck an opponent is nearer to")


# The slingshot (#460), the owner: "rift maker passive seems nonexistent. I want the puck to curve when it passes near him
# like it's slingshotting off his gravitational orbit."

## `who` stands at centre ice, a pass of the other side's goes by him at `v` m/s, `x` m to his left: [degrees turned toward
## him, m/s as it leaves, the events, who has it, how near it came].
func _by_him(who: String, x: float, v: float) -> Array:
	var m := kit_match([who, "light", "medium"], ["light", "medium", "heavy"])
	m.skaters[0].pos = Vector3.ZERO
	m.skaters[0].facing = PI * 0.5       # (his stick on the far side of him; he may take any puck he can reach)
	var s := m.skaters[3]
	s.pos = Vector3(-x, 0.0, -8.0)
	m.give_puck(s)
	m._let_go(s, Vector3(0.0, 0.0, v), false, -1, false, v, 1.0, Vector3(-x, Rink.PUCK_H * 0.5, -7.0))
	var evs := []
	var near := INF
	for k in 90:
		m.step(intents(m))
		evs.append_array(m.events)
		near = minf(near, Vector2(m.puck.pos.x, m.puck.pos.z).length())
		if m.puck.holder >= 0 or m.puck.pos.z > 5.0:
			break
	return [rad_to_deg(atan2(m.puck.vel.x, m.puck.vel.z)), m.puck.vel.length(), evs, m.puck.holder, near]


func _rift_pass() -> void:
	var said := ""
	var good := true
	for v in [12.0, 20.0, 30.0]:
		for x in [1.2, 1.6, 2.0]:
			var r := _by_him("riftweaver", x, v)
			var o := _by_him("rogue", x, v)
			said += "%.0f m/s %.1f m: %.0f deg, %.1f m/s (a Rogue %.0f, %.1f); " % [v, x, r[0], r[1], o[0], o[1]]
			good = good and float(r[0]) > 12.0 and absf(o[0]) < 0.5 and float(r[1]) > float(o[1]) + 0.5 and int(r[3]) < 0 \
					and float(r[4]) > Match.PICK_BODY and kinds(r[2], "warp").size() == 1 and kinds(r[2], "sling").size() == 1
	ok(good, "#460: a pass going by a Riftweaver within 2 m whips round him and leaves faster, and he doesn't have to touch it: " + said)
	var far := _by_him("riftweaver", 3.2, 20.0)
	ok(absf(far[0]) < 0.1 and kinds(far[2], "warp").is_empty(), "#460: past 10 ft of him it goes straight")
	var f := NetSnap.fields()
	ok("rift_turn" in f.puck and not "wells" in f.puck and not "rift_lock" in f.puck, "#460: the swing goes online, the solve stays with the host")


## A shot of the other side's from `from` at the crosshair's `at` on the net, he 1.2-2 m off its line: [where it crossed the
## goal line, where the same shot crosses it with nobody there, was it bent, how far he was off its line now].
func _shot_by(from: Vector3, at: Vector3, share: float, off: float, power: float, blink := false) -> Array:
	var m := kit_match(["riftweaver", "light", "medium"], ["ranger", "medium", "heavy"])
	for o in m.skaters:
		o.pos = Vector3(-11.0 + o.id * 2.0, 0.0, 26.0)
	for g in [m.goalie(0), m.goalie(1)]:
		g.pos = Vector3(13.0, 0.0, 0.0)
	var s := m.skaters[3]
	s.pos = from
	s.facing = atan2(at.x - from.x, at.z - from.z)
	m.give_puck(s)
	var b := m.blade_spot(s)
	var way := (at - b).normalized()
	var side := Vector3.UP.cross(way).normalized() * off
	var w := m.skaters[0]
	w.pos = Vector3(b.x + (at.x - b.x) * share + side.x, 0.0, b.z + (at.z - b.z) * share + side.z)
	w.no_pick = 9.0
	var it := Intent.new()
	it.aim_from = from + Vector3(0.0, 2.6, 0.0) - s.forward() * 5.0
	it.aim = (at - it.aim_from).normalized()
	var lone := Puck.new()
	lone.pos = b
	lone.vel = m.shot_velocity(s, it.aim_from, it.aim, power)
	m._release_intent(s, it, power, false)
	var bent := Riftweaver.bent(m.puck)
	if blink:
		w.pos = Vector3(-13.0, 0.0, 20.0)
	var ends := [Vector3.INF, Vector3.INF]
	var none := []
	for k in 120:
		var was := [m.puck.pos, lone.pos]
		if ends[0] == Vector3.INF:
			m.step(intents(m))
		if ends[1] == Vector3.INF:
			lone.advance(Match.DT, none)
		for j in 2:
			var p: Vector3 = [m.puck.pos, lone.pos][j]
			var q: Vector3 = was[j]
			if ends[j] == Vector3.INF and (p.z - at.z) * signf(at.z) >= 0.0:
				ends[j] = q.lerp(p, (at.z - q.z) / (p.z - q.z))
	return [ends[0], ends[1], bent]


func _rift_shots() -> void:
	var g := Rink.target_goal(1)
	var sg := signf(g.z)
	var worst := 0.0
	var bent := 0
	var n := 0
	for from in [Vector3(0.0, 0.0, g.z - sg * 12.0), Vector3(6.0, 0.0, g.z - sg * 15.0), Vector3(-5.0, 0.0, g.z - sg * 22.0)]:
		for at in [Vector3(-0.6, 0.0, g.z), Vector3(0.55, 0.9, g.z)]:
			for off in [-1.7, -1.2, 1.4, 2.0]:
				var r := _shot_by(from, at, 0.5, off, 0.3 + 0.1 * float(n % 8))
				n += 1
				bent += int(r[2])
				worst = maxf(worst, (r[0] as Vector3).distance_to(r[1]))
	ok(worst < 0.05 and bent >= n * 0.8, "#460: a shot whipped round him still crosses where the crosshair is: %d shots, %d of them bent, the worst %.3f m off" % [n, bent, worst])
	var gone := _shot_by(Vector3(0.0, 0.0, g.z - sg * 14.0), Vector3(0.5, 0.0, g.z), 0.6, 1.3, 0.7, true)
	ok(bool(gone[2]) and (gone[0] as Vector3).distance_to(gone[1]) < 0.05, "#460: ... though he blinks away while it flies")
	# The goalie reads it by its real way; a touch and it is an ordinary puck.
	var m := kit_match(["light", "light", "medium"], ["riftweaver", "medium", "heavy"])
	var goal := Rink.target_goal(0)
	var out := -signf(goal.z)
	var s := m.skaters[0]
	s.pos = Vector3(0.0, 0.0, goal.z + out * 18.0)
	s.facing = 0.0 if out < 0.0 else PI
	m.give_puck(s)
	m.skaters[3].pos = Vector3(1.5, 0.0, goal.z + out * 10.0)
	m.skaters[3].no_pick = 9.0
	var aim := Vector3(0.6, 0.0, goal.z)
	m.release(s, aim, 30.0, true)
	var way := Goalie.guided_path(m.puck)
	var end: Vector3 = (way["pos"] as PackedVector3Array)[-1] if not way.is_empty() else Vector3.INF
	var on: bool = m._shot.get("on_target", false)
	var was := Riftweaver.bent(m.puck)
	m.step(intents(m))
	m.puck.flight_t = 0.0                   # (as any touch does)
	ok(was and on and absf(end.x - aim.x) < 0.1 and not Riftweaver.bent(m.puck) and Goalie.guided_path(m.puck).is_empty(),
			"#460: the goalie reads a bent shot by its real way (%.2f), it counts as on target, and a touch ends it" % end.x)


## His own side's pass goes round him to the man it is for, on time; the other side's bots don't pass past his elbow, and do past a Rogue's.
func _rift_mate() -> void:
	var got := []
	for x in [1.0, 1.5, -1.3]:
		var m := kit_match(["riftweaver", "light", "medium"], ["light", "medium", "heavy"])
		var w := m.skaters[0]
		var s := m.skaters[1]
		var mate := m.skaters[2]
		s.pos = Vector3(0.0, 0.0, -8.0)
		s.facing = 0.0
		mate.pos = Vector3(0.0, 0.0, 8.0)
		mate.facing = PI
		m.give_puck(s)
		var to := mate.blade()
		var from := m.blade_spot(s)
		w.pos = Vector3((to.x + from.x) * 0.5 + x, 0.0, 0.0)
		w.facing = PI * 0.5 * signf(x)       # (his blade away from it: near his blade it would be his)
		w.no_pick = 9.0
		m.pass_puck(s, to - from, 0.6)
		var bent := Riftweaver.bent(m.puck)
		for k in 90:
			m.step(intents(m))
			if m.puck.holder >= 0:
				break
		got.append(bent and m.puck.holder == mate.id)
	ok(not false in got, "#460: his own side's pass swings round him and arrives on the stick it was sent to %s" % [got])
	var says := []
	for who in ["riftweaver", "rogue"]:
		var m := kit_match([who, "light", "medium"], ["light", "medium", "heavy"])
		m.skaters[0].pos = Vector3(2.4, 0.0, 0.0)
		m.skaters[3].pos = Vector3(0.0, 0.0, -5.0)
		m.skaters[4].pos = Vector3(0.0, 0.0, 5.0)
		m.give_puck(m.skaters[3])
		says.append(BotMind.pass_spare(m, m.skaters[3], m.skaters[4]))
	ok(float(says[0]) < float(says[1]) - 0.02, "#460: a bot gives a Riftweaver's side of the ice more room (%.2f s to spare, past a Rogue %.2f)" % says)


## A shot let go as he skates by: it swings round where he is, not where he was, smoothly, and still lands on the crosshair.
func _rift_follow() -> void:
	var g := Rink.target_goal(1)
	var sg := signf(g.z)
	var said := []
	var good := true
	for c in [[Vector3(2.0, 0.0, g.z - sg * 9.0), Vector3(0.0, 0.0, sg)], [Vector3(4.0, 0.0, g.z - sg * 8.0), Vector3(-1.0, 0.0, 0.0)],
			[Vector3(1.8, 0.0, g.z - sg * 9.0), Vector3(0.0, 0.0, -sg)]]:
		var m := kit_match(["riftweaver", "light", "medium"], ["ranger", "medium", "heavy"])
		for o in m.skaters:
			o.pos = Vector3(-11.0 + o.id * 2.0, 0.0, -sg * 26.0)
		for k in [m.goalie(0), m.goalie(1)]:
			k.pos = Vector3(13.0, 0.0, 0.0)
		var w := m.skaters[0]
		w.pos = c[0]
		w.vel = c[1] * 9.0
		w.facing = atan2(w.vel.x, w.vel.z)
		w.no_pick = 9.0
		var s := m.skaters[3]
		s.pos = Vector3(0.0, 0.0, g.z - sg * 18.0)
		s.facing = 0.0 if sg > 0.0 else PI
		m.give_puck(s)
		m.release(s, Vector3(0.4, 0.0, g.z), 28.0, true)
		var its := intents(m)
		its[0].move = c[1]
		var near := INF
		var gap := INF
		var x := INF
		for k in 90:
			var was := m.puck.pos
			m.step(its)
			var d := Vector2(m.puck.pos.x - w.pos.x, m.puck.pos.z - w.pos.z).length()
			if d < near and not m.puck.wells.is_empty():
				near = d
				gap = Vector2(m.puck.wells[0].x - w.pos.x, m.puck.wells[0].z - w.pos.z).length()
			if (m.puck.pos.z - g.z) * sg >= 0.0:
				x = lerpf(was.x, m.puck.pos.x, (g.z - was.z) / (m.puck.pos.z - was.z))
				break
		said.append("%.2f m from him, lands %.3f m off" % [gap, absf(x - 0.4)])
		good = good and gap < 0.1 and absf(x - 0.4) < 0.03
	ok(good, "#460: he skates on while a shot flies: it swings round where he is and still lands on the crosshair: %s" % [said])


# --- the Bard (#388) -------------------------------------------------------------------------------------------------

## #388, the owner: "Allies within 15 ft gain +10% to all stats" and "Strums a power chord on his lute, increasing his
## passive range by 15 ft and power by an additional 10% for 3 seconds."
func _bard() -> void:
	ok(int(Skater.ROLES["bard"].size) == 0 and "bard" in UiText.classes()
			and Skater.ABILITIES.get("realm_bard") == "chord" and Skater.ABILITIES.get("greenskins_bard") == "chord"
			and not Skater.PUCK_ABILITIES.has("realm_bard") and not Skater.PUCK_ABILITIES.has("greenskins_bard")
			and Match.ability_cooldown("chord") == Bard.CHORD_COOLDOWN and absf(Bard.INSPIRE_R - 4.572) < 0.01
			and absf(Bard.INSPIRE_K - 0.1) < 0.001 and Tournament.JOBS.has("bard") and BotMind.HABITS.has("bard")
			and not CompendiumText.page("bard", false).is_empty(),
			"#388 the Bard: a light, the chord on Y without the puck on both sides, nothing with it, 15 ft and 10%, a job, a habit, a page")
	# Inspire: a teammate 3 m off lifted 10% (top speed, shot), one 6 m off not, an opponent 3 m off not, the Bard not.
	var m := kit_match(["bard", "light", "medium"], ["light", "medium", "heavy"])
	var b := m.skaters[0]
	b.pos = Vector3(0.0, 0.0, 0.0)
	m.skaters[1].pos = Vector3(3.0, 0.0, 0.0)
	m.skaters[2].pos = Vector3(-6.0, 0.0, 0.0)
	m.skaters[3].pos = Vector3(0.0, 0.0, 3.0)
	loose(m, Vector3(0.0, Rink.PUCK_H, 20.0), Vector3.ZERO, false)   # (away from him: Y with the puck does nothing)
	m.step(intents(m))
	var near := m.skaters[1]
	var top0 := float(Skater.ROLES["light"]["top"])
	ok(absf(near.inspire - 0.1) < 0.001 and absf(float(near.stats()["top"]) - top0 * 1.1) < 0.01
			and absf(float(near.stats()["shot"]) - float(Skater.ROLES["light"]["shot"]) * 1.1) < 0.01
			and m.skaters[2].inspire == 0.0 and m.skaters[3].inspire == 0.0 and b.inspire == 0.0
			and float(Skater.ROLES["light"]["top"]) == top0,
			"#388: a teammate within 15 ft skates and shoots 10% better; one further, an opponent and the Bard himself don't")
	# The chord: Y, and for 3 s the one 6 m off is lifted 20%, the near one too; after it, back to 10% / none.
	var its := intents(m)
	(its[0] as Intent).ability = true
	m.step(its)
	var far := m.skaters[2]
	var during := far.inspire
	var near_during := near.inspire
	for k in int(Bard.CHORD_TIME * 60.0) + 2:
		m.step(intents(m))
	ok(absf(during - 0.2) < 0.001 and absf(near_during - 0.2) < 0.001 and far.inspire == 0.0 and absf(near.inspire - 0.1) < 0.001
			and b.ability_cd > 0.0 and int(m.stats["chords"][0]) == 1,
			"#388: the power chord reaches 30 ft and lifts 20%% for 3 s (%.2f at 6 m), then back to the plain song" % during)
	# With the puck Y does nothing and spends no wait.
	var mp := kit_match(["bard", "light", "medium"], ["light", "medium", "heavy"])
	mp.give_puck(mp.skaters[0])
	var ip := intents(mp)
	(ip[0] as Intent).ability = true
	mp.step(ip)
	ok(mp.skaters[0].ability_cd <= 0.0 and mp.skaters[0].chord_t <= 0.0 and mp.skaters[0].has_puck,
			"#388: with the puck the Bard's Y does nothing, no wait spent")
	# A pass from an inspired skater leaves 10% harder than the same pass without him.
	var speeds := []
	for who in ["bard", "rogue"]:
		var mq := kit_match([who, "light", "medium"], ["light", "medium", "heavy"])
		mq.skaters[0].pos = Vector3(0.0, 0.0, -2.0)
		var pa := mq.skaters[1]
		pa.pos = Vector3(2.0, 0.0, -2.0)
		pa.facing = 0.0
		mq.give_puck(pa)
		mq.step(intents(mq))
		mq.pass_puck(pa, Vector3(0.0, 0.0, 1.0), 1.0)
		speeds.append(Vector3(mq.puck.vel.x, 0.0, mq.puck.vel.z).length())
	ok(float(speeds[1]) > 1.0 and absf(float(speeds[0]) / float(speeds[1]) - 1.1) < 0.02,
			"#388: an inspired teammate's pass leaves 10%% harder (%.1f against %.1f m/s)" % [speeds[0], speeds[1]])
	var f := NetSnap.fields()
	ok("chord_t" in f.skater and "inspire" in f.skater, "#388: the song goes online")
	# Bots: the chord with two teammates in its reach.
	var mt := kit_match(["bard", "light", "medium"], ["light", "medium", "heavy"])
	mt.skaters[0].pos = Vector3(0.0, 0.0, 0.0)
	mt.skaters[1].pos = Vector3(5.5, 0.0, 0.0)
	mt.skaters[2].pos = Vector3(-6.0, 0.0, 0.0)
	loose(mt, Vector3(0.0, Rink.PUCK_H, 15.0), Vector3.ZERO, false)
	var bi := Bot.think(mt, 0)
	for k in 20:
		if bi.ability:
			break
		bi = Bot.think(mt, 0)
	ok(bi.ability, "#388: a Bard bot strums the chord with two teammates in its reach")
