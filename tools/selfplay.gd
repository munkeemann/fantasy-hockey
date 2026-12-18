extends SceneTree
## Bots play whole matches headless; prints what happened. godot --headless --path . --script tools/selfplay.gd -- --games=4
## Flags: --games=N, --seed=S, --length=SECONDS, --lineup=hrg,hrg (the default: the usual line-up, Match.USUAL; h heavy, the Barbarian, r ranger, #115, p paladin, #123,
## s sorcerer, #126, d druid, #141, c cleric, #175, g rogue, #174, k monk, #173, f the Dragon-Knight, #386, b the Bulwark, #387, w the Riftweaver, #389, n the Bard, #388; the hidden classes of #242: m medium, the Sniper, l light, the Dangler, so hml,hml
## is the line-up every number before #242 was measured with), --trace (a line a second),
## --icing and --offside (#107: the rules on; it prints the calls a game, and the delayed offsides and tag-ups).
## --difficulty=expert|hard|normal|easy (#271: the bots' level, Match.difficulty; Expert by default): it prints the level and
## the share of shots on target (the DIFFICULTY line).
## It ends with the GOAL KINDS table (#130, tools/shot_kinds.gd): goals and shots by the play that made them; then
## RUSH OR ZONE (#346): the same shots by how long the team had had the puck in the other end. --dump adds every shot and
## every possession in that end as one line of JSON (RAW ...), to add runs together.
## --mixed (#393): each game a different line-up, the eight classes taken in turn (MIXED), so every class plays (it
## overrides --lineup). The CONTROL lines (#393, Match.control): seconds out of control a player a minute of play, by
## class and what took control, the share of skater time, and the share of play a team was a man down or more.
## --person=N (#396): skater N (0-5) is a stand-in person (Match humans, as --humans makes them in the game; a bot's play
## for it): the PERSON line, its time with the puck as a share of play and of its team's, and the passes its two bot
## mates gave it of all theirs.

const ShotKinds := preload("res://tools/shot_kinds.gd")
const MIXED := ["heavy", "ranger", "rogue", "paladin", "sorcerer", "druid", "cleric", "monk"]   # #393: --mixed's turn

func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var games := int(args.get("games", "4"))
	var seed0 := int(args.get("seed", "1"))
	var length := float(args.get("length", str(Match.LENGTH)))
	var lineup := [Match.USUAL.duplicate(), Match.USUAL.duplicate()]
	if args.has("lineup"):
		var codes := {"h": "heavy", "m": "medium", "l": "light", "r": "ranger", "p": "paladin", "s": "sorcerer", "d": "druid"}
		codes["c"] = "cleric"   # #175
		codes["g"] = "rogue"    # #174
		codes["k"] = "monk"     # #173
		codes["f"] = "dragon"   # #386: the Dragon-Knight (f for fire)
		codes["b"] = "bulwark"  # #387: the Bulwark
		codes["w"] = "riftweaver"  # #389: the Riftweaver (w for warp)
		codes["n"] = "bard"  # #388: the Bard (n for note)
		var parts: PackedStringArray = str(args["lineup"]).split(",")
		for t in 2:
			lineup[t] = []
			for ch in parts[t]:
				lineup[t].append(codes[ch])
	var level := 1                 # #271: Match.difficulty, 1 Expert ... 4 Easy
	if args.has("difficulty"):
		level = Bot.LEVEL_NAMES.find(str(args["difficulty"]).capitalize()) + 1
		if level < 1:
			push_error("--difficulty: expert, hard, normal or easy, not \"%s\"" % args["difficulty"])
			level = 1
	var total := {}
	var box := {}                  # #295: the box score by class: role -> {n: lines, each stat, points}; and the MVPs
	var mvps := {}
	var t0 := Time.get_ticks_msec()
	var problems := 0
	var dekes := 0
	var deke_goals := 0          # goals scored within 1.5 s of the scorer's own deke (#42)
	var deke_steals := 0         # the puck stolen within 1.5 s of the carrier's deke
	var last_dangle := {}        # #218: tick of each skater's last dangle ...
	var dangle_goals := 0        # ... goals within 1.5 s of the scorer's dangle
	var dangle_steals := 0       # ... the puck stolen within 1.5 s of the carrier's dangle
	var last_deke := {}
	var pend := []
	var beat := [0, 0, 0, 0, 0, 0]   # 1 s after a deke: past the defender with the puck, has it not past, passed, shot, lost it, down (#42)
	var how := {}
	var shot_d := [0, 0, 0, 0, 0, 0, 0, 0]
	var saved_d := [0, 0, 0, 0, 0, 0, 0, 0]
	var post_d := [0, 0, 0, 0, 0, 0, 0, 0]
	var goal_d := [0, 0, 0, 0, 0, 0, 0, 0]
	var last_shot := -1
	var arrow_tiers := {}          # the Ranger's arrows that hit (#115), by outcome; and where the misses ended
	var arrow_ends := {}
	var rocket_on := false         # the Ranger's rocket (ticket 162): the shot in flight is one; how they ended
	var rocket_ends := {"goal": 0, "save": 0}
	var smite_reach := {}          # the Paladin's smites (#123): how many each strike reached (0, 1, 2 ...)
	var smite_puck_goals := 0      # goals by the smiter's team within 5 s of a smite that knocked a puck loose
	var last_smite_loose := [-1000, -1000]
	var roots_by := {}             # the Druid's roots (#156): skaters held, by class
	var roots_per := {}            # casts by how many skaters each held (0, 1, 2 ...)
	var roots_carrier := 0         # casts that held the puck carrier
	var roots_puck_goals := 0      # goals by the Druid's team within 5 s of roots that held the carrier
	var last_roots_carrier := [-1000, -1000]
	var conc := {}                 # #301: spells cast that are held up, and broken by flooring their caster, by what
	var rogue_tag := {}            # the Rogue (#174): by shooter, the shot in flight went through smoke / was a wrap-around's
	var rogue_goals := {"smoke": 0, "wrap": 0}   # goals from those shots
	var head_puck := 0             # head-offs (#63) that knocked the puck loose, and goals by the swinger's team within 5 s
	var head_goals := 0
	var last_head := [-1000, -1000]
	var outcome := "" 
	var body := {}                 # body checks (#75): "<checker role>><target role>" -> [closing speeds], and tiers
	var body_tiers := {}
	var clinch: Array = []         # ... of them, the ones in the 1.5 s after a puck drop (the centres clinching)
	var goal_from := {}            # how each goal's shot was classed (#55): "on target", "off target", "no shot"
	var misses := []               # a few off-target shots, for spot checks (#55)
	var pins := {}                 # pins to the boards (#76): "<checker role>><target role>" -> [seconds]
	var pin_loose := 0             # ... that knocked a carrier's puck loose
	# Goalies out of their crease (#105, #106): how often (an outing: more than OUT_AT m out in front of the goal line),
	# how far (the deepest point of each outing), the share of play time, goals against while out
	const OUT_AT := 1.5
	var outings: Array = []
	var out_t := 0.0
	var play_t := 0.0
	var out_goals := 0
	var plays := {}                # the goalie's plays of a loose puck (#106): "how" -> count
	var play_goals: Array = []     # goals against the goalie's team within 5 s of one, by what it had done
	var last_how := ["", ""]
	var last_play := [-1000, -1000]
	var frozen := {}               # why a goalie's whistle went (#352): "catch", "cover"
	var roams := 0                 # skated out for a loose puck (#106: goalie_out events)
	var roam_far: Array = []       # ... how far from the middle of its goal line it met the puck
	var last_release := ""         # #107: the last pass or shot ("pass"/"shot" and from where), for what iced
	var iced_by := {}              # #107: icings by what iced it ("pass", "shot")
	var kinds = ShotKinds.new()    # #130: what made each shot and goal
	var draws := {}                # #299: by the way a won draw went: [won, kept 3 s later, the other team's, stopped, first touch theirs]
	var draw_pend: Array = []      # ... the ones not 3 s old: [tick, team, key, first touch seen]
	var back_ticks := 0            # #216: skater ticks spent skating backwards (bots' gap control) ...
	var back_spells := 0           # ... and how many times one started
	var ctrl := {}                 # #393: role -> {n: skater-seconds of play, each Match.CONTROL state and silenced: s}
	var ctrl_play := 0.0
	var ctrl_short := 0.0          # s either team was a man down or more
	var ctrl_out := 0.0            # s anyone was out of play
	var person := int(args.get("person", "-1"))   # #396: a stand-in person; held, team held, play, passes from mates, to it
	var pers := {"held": 0.0, "team": 0.0, "play": 0.0, "mate_passes": 0, "fed": 0}
	for gi in games:
		if args.has("mixed"):      # #393: eight classes in turn, three a side
			for t in 2:
				lineup[t] = []
				for k in 3:
					lineup[t].append(MIXED[(gi * 6 + t * 3 + k) % MIXED.size()])
		var m := Match.new(lineup, ["realm", "greenskins"], {person: 0} if person >= 0 else {}, seed0 + gi)
		var last_h := -1
		m.clock = length
		m.icing = args.has("icing")      # #107
		m.offside = args.has("offside")
		m.difficulty = level             # #271
		kinds.game = gi
		var ticks := 0
		last_head = [-1000, -1000]
		last_deke.clear()
		last_dangle.clear()
		pend.clear()
		draw_pend.clear()
		var still := 0.0
		var zone := [0.0, 0.0, 0.0]
		var held := [0.0, 0.0]
		var stuck_max := 0.0
		var deep := [0.0, 0.0]         # this outing's deepest point, per goalie (0: in)
		last_play = [-1000, -1000]
		while m.phase != Match.Phase.OVER and ticks < int((length + 120.0) * 60.0):
			var intents: Array = []
			for i in m.skaters.size():
				intents.append(Bot.think(m, i))
			m.step(intents)
			kinds.tick(m)
			ticks += 1
			for s in m.skaters:
				if s.backward:
					back_ticks += 1
					if not bool(s.get_meta("was_back", false)):
						back_spells += 1
				s.set_meta("was_back", s.backward)
				if s.state == Skater.State.DEKE and s.state_t <= Match.DT * 1.01:
					dekes += 1
					last_deke[s.id] = ticks
					var nd := 99.0
					var nid := -1
					for o in m.team_skaters(1 - s.team):
						if o.pos.distance_to(s.pos) < nd:
							nd = o.pos.distance_to(s.pos)
							nid = o.id
					pend.append([ticks + 60, s.id, nid, false])
					how[s.id] = ""
			for p in pend:
				if m.skaters[p[1]].state == Skater.State.DOWN:
					p[3] = true
			while not pend.is_empty() and pend[0][0] <= ticks:
				var p: Array = pend.pop_front()
				var cs: Skater = m.skaters[p[1]]
				var ds: Skater = m.skaters[p[2]]
				var gg := Rink.target_goal(cs.team)
				if p[3]:
					beat[5] += 1
				elif cs.has_puck and cs.pos.distance_to(gg) < ds.pos.distance_to(gg):
					beat[0] += 1
				elif cs.has_puck:
					beat[1] += 1
				elif how.get(cs.id, "") == "pass":
					beat[2] += 1
				elif how.get(cs.id, "") == "shot":
					beat[3] += 1
				else:
					beat[4] += 1
			# #299: who has the puck 3 s after a draw won (or had it last, when it's loose), by the way it was sent
			for e in m.events:
				if e["kind"] == "draw" and int(e["who"]) >= 0:
					var zone_w := signf((e["pos"] as Vector3).z) * Rink.attack_sign(int(e["team"]))
					var dk := "%s, %s" % [str(e.get("way", "keep")), "centre ice" if zone_w == 0.0 else ("their end" if zone_w > 0.0 else "own end")]
					if not draws.has(dk):
						draws[dk] = [0, 0, 0, 0, 0]
					draws[dk][0] += 1
					draw_pend.append([ticks + 180, int(e["team"]), dk, false])
			for dp in draw_pend:
				if not dp[3] and m.puck.holder >= 0 and not (m.puck.holder == m.draw_c[dp[1]] and m.phase != Match.Phase.PLAY):
					dp[3] = true
					if m.skaters[m.puck.holder].team != int(dp[1]):
						draws[dp[2]][4] += 1
			while not draw_pend.is_empty() and (int(draw_pend[0][0]) <= ticks or m.phase != Match.Phase.PLAY):
				var dq: Array = draw_pend.pop_front()
				var has := m.skaters[m.puck.holder].team if m.puck.holder >= 0 else m.puck.last_team
				draws[dq[2]][3 if m.phase != Match.Phase.PLAY else (1 if has == int(dq[1]) else 2)] += 1
			var ended := ""
			if m.phase == Match.Phase.PLAY:
				play_t += Match.DT
			for gt in 2:
				var gk := m.goalie(gt)
				var gd := (gk.pos.z - Rink.own_goal(gt).z) * Rink.attack_sign(gt)
				if gd > OUT_AT and m.phase == Match.Phase.PLAY:
					deep[gt] = maxf(deep[gt], gd)
					out_t += Match.DT
				elif deep[gt] > 0.0:
					outings.append(deep[gt])
					deep[gt] = 0.0
			for e in m.events:
				if e["kind"] == "whistle" and e.get("why", "") in ["catch", "cover"]:
					frozen[e["why"]] = int(frozen.get(e["why"], 0)) + 1
				if e["kind"] == "goalie_out":
					roams += 1
				if e["kind"] == "goalie_play":
					plays[e["how"]] = int(plays.get(e["how"], 0)) + 1
					var gp: Vector3 = e["pos"]
					roam_far.append(Vector3(gp.x, 0.0, gp.z).distance_to(Rink.own_goal(m.skaters[int(e["who"])].team)))
					last_play[m.skaters[int(e["who"])].team] = ticks
					last_how[m.skaters[int(e["who"])].team] = e["how"]
				if e["kind"] == "goal":
					var net := 1 - int(e["team"])
					if deep[net] > 0.0:
						out_goals += 1
					if ticks - int(last_play[net]) <= 300:
						play_goals.append(last_how[net])
				if e["kind"] == "check" and e.get("by", "") == "body":
					var pair := "%s>%s" % [m.skaters[int(e["who"])].role, m.skaters[int(e["target"])].role]
					if not body.has(pair):
						body[pair] = []
						body_tiers[pair] = {}
					if m.phase_t < 1.5:
						clinch.append(float(e["closing"]))
					else:
						(body[pair] as Array).append(float(e["closing"]))
					body_tiers[pair][e["tier"]] = int(body_tiers[pair].get(e["tier"], 0)) + 1
				if e["kind"] == "shot_end" and e["result"] == "goal":
					ended = "on target" if e["on_target"] else "off target"
				if e["kind"] == "goal":
					goal_from[ended if ended != "" else "no shot"] = int(goal_from.get(ended if ended != "" else "no shot", 0)) + 1
				if e["kind"] == "shot" and not e["on_target"] and misses.size() < 6 and (gi * 7 + ticks) % 5 == 0:
					var sm: Skater = m.skaters[e["who"]]
					misses.append("game %d t=%.1f %s from (%.1f, %.1f) vel (%.1f, %.1f, %.1f)" % [gi + 1, ticks / 60.0,
						sm.role, m.puck.pos.x, m.puck.pos.z, m.puck.vel.x, m.puck.vel.y, m.puck.vel.z])
				if e["kind"] == "pass" or e["kind"] == "shot":
					last_release = String(e["kind"])
				if e["kind"] == "whistle" and e.get("why", "") == "icing":
					iced_by[last_release] = int(iced_by.get(last_release, 0)) + 1
					if args.has("trace"):
						print("  icing by team %d at t=%.1f, a %s, crossing at (%.1f, %.1f)" % [int(e["team"]), ticks / 60.0,
								last_release, (e["pos"] as Vector3).x, (e["pos"] as Vector3).z])
				if e["kind"] == "pin":
					var pp := "%s>%s" % [m.skaters[int(e["who"])].role, m.skaters[int(e["target"])].role]
					if not pins.has(pp):
						pins[pp] = []
					(pins[pp] as Array).append(float(e["time"]))
					pin_loose += 1 if e.get("puck", false) else 0
				if e["kind"] == "shot":
					rocket_on = false
				if e["kind"] == "rocket":
					rocket_on = true
				if rocket_on and e["kind"] in ["goal", "save"]:
					rocket_ends[e["kind"]] += 1
					rocket_on = false
				if e["kind"] == "arrow_hit":
					arrow_tiers[e["tier"]] = int(arrow_tiers.get(e["tier"], 0)) + 1
				if e["kind"] == "arrow_end":
					arrow_ends[e["where"]] = int(arrow_ends.get(e["where"], 0)) + 1
				if e["kind"] == "smoke_shot":
					rogue_tag[int(e["who"])] = "smoke"
				if e["kind"] == "wrap_shot":
					rogue_tag[int(e["who"])] = "wrap"
				if e["kind"] == "shot_end":
					if e["result"] == "goal" and rogue_tag.has(int(e["who"])):
						rogue_goals[rogue_tag[int(e["who"])]] += 1
					rogue_tag.erase(int(e["who"]))
				if e["kind"] == "roots":
					var held_r: Array = e.get("held", [])
					roots_per[held_r.size()] = int(roots_per.get(held_r.size(), 0)) + 1
					for h in held_r:
						var rr := String(m.skaters[int(h)].role)
						roots_by[rr] = int(roots_by.get(rr, 0)) + 1
						if m.skaters[int(h)].has_puck:
							roots_carrier += 1
							last_roots_carrier[m.skaters[int(e["who"])].team] = ticks
				if e["kind"] == "goal" and ticks - int(last_roots_carrier[int(e["team"])]) <= 300:
					roots_puck_goals += 1
				var held_up := String({"freeze": "freeze", "roots": "roots", "shield": "shield", "mirrors": "mirrors", "blast_arm": "blast",
						"rocket_arm": "rocket", "guide_arm": "guided", "conc_end": "end"}.get(e["kind"], ""))
				if held_up != "" and not (held_up == "roots" and (e.get("held", []) as Array).is_empty()):
					var what := String(e["what"]) if held_up == "end" else held_up
					if not conc.has(what):
						conc[what] = [0, 0]
					conc[what][1 if held_up == "end" else 0] += 1
				if e["kind"] == "smite_strike":
					smite_reach[int(e["hits"])] = int(smite_reach.get(int(e["hits"]), 0)) + 1
				if e["kind"] == "smite_hit" and e.get("loose", false):
					last_smite_loose[m.skaters[int(e["who"])].team] = ticks
				if e["kind"] == "goal" and ticks - int(last_smite_loose[int(e["team"])]) <= 300:
					smite_puck_goals += 1
				if e["kind"] == "head_off":
					head_puck += 1 if e.get("puck", false) else 0
					last_head[m.skaters[int(e["who"])].team] = ticks
				elif e["kind"] == "goal" and ticks - int(last_head[int(e["team"])]) <= 300:
					head_goals += 1
				if (e["kind"] == "pass" or e["kind"] == "shot") and how.get(e["who"], "x") == "":
					how[e["who"]] = e["kind"]
				if e["kind"] == "shot":
					var sh: Skater = m.skaters[e["who"]]
					last_shot = int(Vector3(sh.pos.x, 0, sh.pos.z).distance_to(Rink.target_goal(sh.team)) / 4.0)
					shot_d[mini(last_shot, 7)] += 1
					outcome = "open"
				elif e["kind"] == "save" and outcome == "open":
					saved_d[mini(last_shot, 7)] += 1
					outcome = "saved"
				elif e["kind"] == "post" and outcome == "open":
					post_d[mini(last_shot, 7)] += 1
					outcome = "post"
				elif e["kind"] == "goal" and ticks - int(last_deke.get(e.get("who", -1), -1000)) <= 90:
					deke_goals += 1
				if e["kind"] == "steal" and ticks - int(last_deke.get(e.get("from", -1), -1000)) <= 90:
					deke_steals += 1
				if e["kind"] == "dangle":     # #218
					last_dangle[e["who"]] = ticks
				elif e["kind"] == "goal" and ticks - int(last_dangle.get(e.get("who", -1), -1000)) <= 90:
					dangle_goals += 1
				if e["kind"] == "steal" and ticks - int(last_dangle.get(e.get("from", -1), -1000)) <= 90:
					dangle_steals += 1
				if e["kind"] == "goal" and last_shot >= 0:
					goal_d[mini(last_shot, 7)] += 1
					last_shot = -1
			if m.phase == Match.Phase.PLAY:
				if m.puck.loose() and m.puck.vel.length() < 0.3:
					still += Match.DT
					stuck_max = maxf(stuck_max, still)
				else:
					still = 0.0
				var z := m.puck.pos.z
				zone[0 if z < -Rink.BLUE_Z else (2 if z > Rink.BLUE_Z else 1)] += Match.DT
				if m.puck.holder >= 0:
					held[m.skaters[m.puck.holder].team] += Match.DT
				if person >= 0:        # #396
					pers["play"] += Match.DT
					if m.puck.holder >= 0 and m.skaters[m.puck.holder].team == m.skaters[person].team \
							and not m.skaters[m.puck.holder].is_goalie():
						pers["team"] += Match.DT
						if m.puck.holder == person:
							pers["held"] += Match.DT
			if person >= 0 and m.puck.holder >= 0 and m.puck.holder != last_h:
				# a mate's puck to another of the team: a pass caught (or one let go and picked up by a mate)
				if last_h >= 0 and last_h != person and m.skaters[last_h].team == m.skaters[person].team \
						and not m.skaters[last_h].is_goalie() and m.skaters[m.puck.holder].team == m.skaters[person].team:
					pers["mate_passes"] += 1
					if m.puck.holder == person:
						pers["fed"] += 1
				last_h = m.puck.holder
			for s in m.skaters:
				if not s.pos.is_finite() or Rink.board_sd(s.pos) > 0.05:
					problems += 1
					if problems < 6:
						print("  problem: skater %d %s at %s sd %.2f state %d" % [s.id, s.role, str(s.pos), Rink.board_sd(s.pos), s.state])
			if not m.puck.pos.is_finite() or (Rink.board_sd(m.puck.pos) > 0.1 and m.puck.in_goal < 0):
				problems += 1
				if problems < 6:
					print("  problem: puck at %s sd %.2f holder %d" % [str(m.puck.pos), Rink.board_sd(m.puck.pos), m.puck.holder])
			if args.has("trace") and ticks % 60 == 0:
				var c := m.puck.holder
				print("  t=%5.1f phase=%d puck=(%.1f,%.1f,%.1f) v=%.1f holder=%d score=%s" % [ticks / 60.0, m.phase,
					m.puck.pos.x, m.puck.pos.y, m.puck.pos.z, m.puck.vel.length(), c, str(m.score)])
		var st: Dictionary = m.stats
		print("game %d: %d-%d%s  shots %s goals %s saves %s posts %s passes %s rec %s checks %s down %s steals %s blocks %s | zones %.0f/%.0f/%.0f s held %.0f/%.0f s, longest still %.1f s" % [
			gi + 1, m.score[0], m.score[1], " OT" if m.overtime else "", st["shots"], st["goals"], st["saves"],
			st["posts"], st["passes"], st["received"], st["checks"], st["knockdowns"], st["steals"], st["blocks"],
			zone[0], zone[1], zone[2], held[0], held[1], stuck_max])
		# #295: the box score adds up, and each class's lines
		var odd := m.box.wrong(m)
		if odd != "":
			problems += 1
			print("  problem: the box score: " + odd)
		for line in m.box.lines():
			var role: String = m.skaters[line.id].role
			if not box.has(role):
				box[role] = {"n": 0}
			box[role]["n"] += 1
			for k in line:
				if k != "id":
					box[role][k] = int(box[role].get(k, 0)) + int(line[k])
		var best := m.box.mvp(0 if m.score[0] > m.score[1] else (1 if m.score[1] > m.score[0] else -1))
		if best >= 0:
			mvps[m.skaters[best].role] = int(mvps.get(m.skaters[best].role, 0)) + 1
		ctrl_play += m.control_play   # #393
		ctrl_short += m.control_short[0] + m.control_short[1]
		ctrl_out += m.control_out
		for id in m.control:
			var role: String = m.skaters[id].role
			if not ctrl.has(role):
				ctrl[role] = {"n": 0.0}
			ctrl[role]["n"] += m.control_play
			for k in m.control[id]:
				ctrl[role][k] = float(ctrl[role].get(k, 0.0)) + float(m.control[id][k])
		for k in st:
			if not total.has(k):
				total[k] = [0, 0]
			total[k][0] += st[k][0]
			total[k][1] += st[k][1]
	var shots: int = total["shots"][0] + total["shots"][1]
	var goals: int = total["goals"][0] + total["goals"][1]
	if person >= 0:
		print("PERSON (#396) skater %d, a stand-in: with the puck %.1f s a game, %.1f%% of play, %.1f%% of its team's puck time; its mates' passes caught by it %d of %d (%.0f%%)" % [
				person, pers["held"] / maxf(games, 1), 100.0 * pers["held"] / maxf(pers["play"], 0.01),
				100.0 * pers["held"] / maxf(pers["team"], 0.01), pers["fed"], pers["mate_passes"],
				100.0 * pers["fed"] / maxf(pers["mate_passes"], 1)])
	print("TOTAL %d games in %.1f s: goals %d (%.1f a game), shots %d (%.1f a game, %.0f%% scored), saves %d, passes %d (%.0f%% received), checks %d, knockdowns %d, steals %d, blocks %d, posts %d, covers %d, problems %d" % [
		games, (Time.get_ticks_msec() - t0) / 1000.0, goals, goals / float(games), shots, shots / float(games),
		100.0 * goals / maxf(shots, 1), total["saves"][0] + total["saves"][1], total["passes"][0] + total["passes"][1],
		100.0 * (total["received"][0] + total["received"][1]) / maxf(total["passes"][0] + total["passes"][1], 1),
		total["checks"][0] + total["checks"][1], total["knockdowns"][0] + total["knockdowns"][1],
		total["steals"][0] + total["steals"][1], total["blocks"][0] + total["blocks"][1], total["posts"][0] + total["posts"][1],
		total["covers"][0] + total["covers"][1], problems])
	# #107: icing and offside calls (with the rules on), and the delayed offsides and their tag-ups
	var gm := float(maxi(games, 1))
	var ic: int = total["icings"][0] + total["icings"][1]
	var off: int = total["offsides"][0] + total["offsides"][1]
	print("RULES icing %s offside %s: icings %d (%.1f a game), offsides %d (%.1f a game), delayed offsides %d, tag-ups %d, goals %.1f a game" % [
			"on" if args.has("icing") else "off", "on" if args.has("offside") else "off", ic, ic / gm, off, off / gm,
			total["offsides_delayed"][0] + total["offsides_delayed"][1], total["tag_ups"][0] + total["tag_ups"][1], goals / gm])
	if ic > 0:
		print("  icings by what iced it: %s" % str(iced_by))
	# #54: hits that knocked the puck loose (a knockdown or a strip). (The Dash's pokes went with #86.)
	print("hits that jarred the puck loose %d" % (total["jarred"][0] + total["jarred"][1]))
	# Goalie save % on on-target shots (#55; the owner's target: about 75%). ot_* are indexed by the goalie's team.
	for t in 2:
		var sv: int = total["ot_saved"][t]
		var gl: int = total["ot_goals"][t]
		print("goalie team %d: on-target shots against %d, saved %d, goals %d, blocked %d, other %d, save %% %.1f (target about 75%%)" % [
			t, total["on_target"][1 - t], sv, gl, total["ot_blocked"][t], total["ot_other"][t], 100.0 * sv / maxf(sv + gl, 1)])
	var sv_all: int = total["ot_saved"][0] + total["ot_saved"][1]
	var gl_all: int = total["ot_goals"][0] + total["ot_goals"][1]
	print("SAVE %%: on-target shots %d of %d shots, saved %d, goals %d, blocked %d, other %d, save %% %.1f (target about 75%%)" % [
		total["on_target"][0] + total["on_target"][1], shots, sv_all, gl_all, total["ot_blocked"][0] + total["ot_blocked"][1],
		total["ot_other"][0] + total["ot_other"][1], 100.0 * sv_all / maxf(sv_all + gl_all, 1)])
	print("goals by their shot: %s" % str(goal_from))
	# #271: the bots' level and their accuracy (the share of shots on target)
	print("DIFFICULTY %s (aim spread %.4f rad): on target %d of %d shots, %.1f%%; save %% %.1f; goals %.2f a game" % [
		Bot.LEVEL_NAMES[level - 1], float(Bot.AIM_ERROR[level - 1]), total["on_target"][0] + total["on_target"][1], shots,
		100.0 * (total["on_target"][0] + total["on_target"][1]) / maxf(shots, 1), 100.0 * sv_all / maxf(sv_all + gl_all, 1),
		goals / gm])
	# #154: the block on one knee (A without the puck): bots kneeling in a shooter's lane, and the shots they stopped so
	print("BLOCK on one knee (#154): kneels %d (%.1f a game), shots stopped kneeling %d (%.1f a game); on-target shots blocked by skaters %d" % [
			total["kneels"][0] + total["kneels"][1], (total["kneels"][0] + total["kneels"][1]) / gm,
			total["kneel_blocks"][0] + total["kneel_blocks"][1], (total["kneel_blocks"][0] + total["kneel_blocks"][1]) / gm,
			total["ot_blocked"][0] + total["ot_blocked"][1]])
	var hit: int = total["swings_hit"][0] + total["swings_hit"][1]
	var air: int = total["whiffs"][0] + total["whiffs"][1]
	var kept: int = total["swings_held"][0] + total["swings_held"][1]
	print("ONE-TIMERS TIMED (#348): met %d (%.1f a game), whiffs %d (%.1f a game), let go too late %d (%.1f a game); met %.0f%% of the swings, %.0f%% of all tries" % [
			hit, hit / gm, air, air / gm, kept, kept / gm, 100.0 * hit / maxf(hit + air, 1), 100.0 * hit / maxf(hit + air + kept, 1)])
	print("BODIES (#338): pucks off a body %d (%.1f a game), other team's shots among them %d (%.1f a game)" % [
			total["body_hits"][0] + total["body_hits"][1], (total["body_hits"][0] + total["body_hits"][1]) / gm,
			total["body_blocks"][0] + total["body_blocks"][1], (total["body_blocks"][0] + total["body_blocks"][1]) / gm])
	var kit_words := PackedStringArray()   # #386 on: the December classes' counts, team 0 / team 1, those that happened
	for k in Kits.STATS:
		var kc: Array = total.get(k, [0, 0])
		if int(kc[0]) + int(kc[1]) > 0:
			kit_words.append("%s %d/%d" % [k, int(kc[0]), int(kc[1])])
	if not kit_words.is_empty():
		print("KITS (#386 on; team 0 / team 1): " + ", ".join(kit_words))
	print("goalies out (more than %.1f m in front of the goal line, #105): %d times (%.1f a game), %.1f%% of play time, deepest %s, goals against while out %d" % [
			OUT_AT, outings.size(), outings.size() / float(maxi(games, 1)), 100.0 * out_t / maxf(play_t * 2.0, 1.0),
			_spread(outings), out_goals])
	print("goalies' whistles (#352): %d (%.1f a game) %s" % [int(frozen.get("catch", 0)) + int(frozen.get("cover", 0)),
			(int(frozen.get("catch", 0)) + int(frozen.get("cover", 0))) / float(maxi(games, 1)), str(frozen)])
	print("goalies skate out for a loose puck (#106): %d times, played it %s (met it %s m out), goals against within 5 s of a play %d %s" % [
			roams, str(plays), _spread(roam_far), play_goals.size(), str(play_goals)])
	if args.has("misses"):
		for line in misses:
			print("  off-target shot: " + line)
	print("shots by distance (4 m bands): shots %s saved %s posts %s goals %s" % [shot_d, saved_d, post_d, goal_d])
	print("1 s after a deke: past with the puck %d, has it not past %d, passed %d, shot %d, lost it %d, knocked down %d" % beat)
	print("dekes %d (%.1f a game), goals within 1.5 s of the scorer's deke %d, steals within 1.5 s of the carrier's deke %d" % [
			dekes, dekes / float(maxi(games, 1)), deke_goals, deke_steals])
	var sw: int = total["swings"][0] + total["swings"][1]
	var hd: int = total["heads"][0] + total["heads"][1]
	print("bat swings %d (%.1f a game), heads off %d (%.1f a game, %d of them took the puck), goals by the swinger's team within 5 s of a head-off %d" % [
			sw, sw / float(maxi(games, 1)), hd, hd / float(maxi(games, 1)), head_puck, head_goals])
	var ar: int = total["arrows"][0] + total["arrows"][1]
	var ah: int = total["arrow_hits"][0] + total["arrow_hits"][1]
	print("arrows %d (%.1f a game), hits %d (%.0f%%) %s, misses ended %s, full-power shots %d" % [ar, ar / float(maxi(games, 1)),
			ah, 100.0 * ah / maxf(ar, 1.0), str(arrow_tiers), str(arrow_ends), total["full_shots"][0] + total["full_shots"][1]])
	var rk: int = total["rockets"][0] + total["rockets"][1]
	print("rockets %d (%.1f a game): goals %d, saves %d (ticket 162)" % [rk, rk / float(maxi(games, 1)),
			int(rocket_ends["goal"]), int(rocket_ends["save"])])
	# #159: the Sorcerer's freezes; #126: her magic attraction
	var wl: int = total["freezes"][0] + total["freezes"][1]
	print("freezes %d (%.1f a game), taken off a carrier %d; pucks drawn to a Sorcerer %d (%.1f a game)" % [
			wl, wl / float(maxi(games, 1)), total["freeze_loose"][0] + total["freeze_loose"][1],
			total["attracts"][0] + total["attracts"][1], (total["attracts"][0] + total["attracts"][1]) / float(maxi(games, 1))])
	# #163: her mirrors (Y with the puck), and the checks that popped one
	var mr: int = total["mirrors"][0] + total["mirrors"][1]
	print("mirrors %d (%.1f a game), mirrors popped by a check %d" % [mr, mr / float(maxi(games, 1)),
			total["mirror_pops"][0] + total["mirror_pops"][1]])
	var smn: int = total["smites"][0] + total["smites"][1]
	var smkl: int = total["smite_kills"][0] + total["smite_kills"][1]
	var smh: int = total["smite_hits"][0] + total["smite_hits"][1]
	print("smites %d (%.1f a game), reached %s (by how many), heads off %d (%.1f a game), knocked away %d (%.1f a game), floored %d, pucks knocked loose %d (goals within 5 s %d), checks braced at the boards %d" % [
			smn, smn / float(maxi(games, 1)), str(smite_reach), smkl, smkl / float(maxi(games, 1)), smh - smkl,
			(smh - smkl) / float(maxi(games, 1)), total["smite_downs"][0] + total["smite_downs"][1],
			total["smite_loose"][0] + total["smite_loose"][1], smite_puck_goals, total["braces"][0] + total["braces"][1]])
	# #161, #177: the Paladin's holy light (Y with the puck): how often, and the hits it turned away (checks, stick checks, abilities)
	var hln: int = total["holy_lights"][0] + total["holy_lights"][1]
	print("holy lights %d (%.1f a game), hits shrugged off %d (checks, stick checks, abilities)" % [hln, hln / float(maxi(games, 1)),
			total["holy_blocks"][0] + total["holy_blocks"][1]])
	# #174: the Rogue's smoke bombs (and shots read late through them), wrap-arounds (#283) and pickpockets
	var smk: int = total["smokes"][0] + total["smokes"][1]
	print("smokes %d (%.1f a game), shots through smoke %d (goals %d), wrap-arounds %d (shots %d, goals %d, broken up %d), pickpockets %d" % [
			smk, smk / float(maxi(games, 1)), total["smoke_shots"][0] + total["smoke_shots"][1], rogue_goals["smoke"],
			total["wraps"][0] + total["wraps"][1], total["wrap_shots"][0] + total["wrap_shots"][1], rogue_goals["wrap"],
			total["wrap_lost"][0] + total["wrap_lost"][1],
			total["pickpockets"][0] + total["pickpockets"][1]])
	var rtn: int = total["roots"][0] + total["roots"][1]
	var rhn: int = total["roots_held"][0] + total["roots_held"][1]
	print("roots %d (%.1f a game), skaters held %d (%.2f a cast) %s (by class), casts by how many held %s, carriers held %d (goals by the Druid's team within 5 s %d), thorns %d" % [
			rtn, rtn / float(maxi(games, 1)), rhn, rhn / float(maxi(rtn, 1)), str(roots_by), str(roots_per), roots_carrier,
			roots_puck_goals, total["thorns"][0] + total["thorns"][1]])
	# #175: the Cleric's shields on a teammate, guided shots, and Y pressed for nothing within her silence
	var shn: int = total["shields"][0] + total["shields"][1]
	var gdn: int = total["guided"][0] + total["guided"][1]
	print("shields %d (%.1f a game), guided shots %d (%.1f a game), silenced presses %d" % [shn,
			shn / float(maxi(games, 1)), gdn, gdn / float(maxi(games, 1)), total["silenced"][0] + total["silenced"][1]])
	# #160, #168: the barbarian's blast (charged, shot, through a defender, lost before the shot) and rebuffs
	var tot := func(k: String) -> int: return int(total.get(k, [0, 0])[0]) + int(total.get(k, [0, 0])[1])
	print("blasts charged %d (%.1f a game), shot %d, burst through a defender %d, lost before the shot %d; rebuffs %d (%.1f a game)" % [
			tot.call("blasts"), tot.call("blasts") / float(maxi(games, 1)), tot.call("blast_shots"), tot.call("blast_hits"),
			tot.call("blast_lost"), tot.call("rebuffs"), tot.call("rebuffs") / float(maxi(games, 1))])
	var cl: Array[String] = []     # #301
	for what in {"freeze": 1, "mirrors": 1, "roots": 1, "shield": 1, "guided": 1, "rocket": 1, "blast": 1}:
		if conc.has(what):
			cl.append("%s %d of %d (%.2f a game)" % [what, conc[what][1], conc[what][0], conc[what][1] / float(maxi(games, 1))])
	print("concentration broken (#301, the caster floored or killed), of those cast: %s" % ", ".join(PackedStringArray(cl)))
	print("backwards skating (#216, gap control): %d times (%.1f a game), %.1f s a game" % [back_spells,
			back_spells / float(maxi(games, 1)), back_ticks * Match.DT / float(maxi(games, 1))])
	var pgn: int = total["penguins"][0] + total["penguins"][1]
	print("penguin shifts %d (%.1f a game), ended early knocked down %d (ticket 164)" % [pgn, pgn / float(maxi(games, 1)),
			total["penguin_downs"][0] + total["penguin_downs"][1]])
	# #173: the Monk's flurry (Y), burst (Y with the puck) and tips
	var fln: int = total["flurries"][0] + total["flurries"][1]
	print("flurries %d (%.1f a game), pucks knocked loose %d, loose pucks hit %d; bursts %d; tips %d" % [fln,
			fln / float(maxi(games, 1)), total["flurry_loose"][0] + total["flurry_loose"][1],
			total["flurry_touch"][0] + total["flurry_touch"][1], total["bursts"][0] + total["bursts"][1],
			total["tips"][0] + total["tips"][1]])
	# #75: the body check's outcomes, and the closing speeds of the ones that landed (Match.HIT_MEDIAN is their median)
	var g := float(maxi(games, 1))
	var tier_line := []
	for k in Match.HIT_STATS + ["pins"]:
		tier_line.append("%s %.1f" % [k, (total[k][0] + total[k][1]) / g])
	print("body check outcomes a game (body and hip checks): %s" % ", ".join(tier_line))
	var all_c: Array = []
	for pair in body:
		all_c.append_array(body[pair])
	print("body checks landed in play %d (%.1f a game), closing m/s: %s" % [all_c.size(), all_c.size() / g, _spread(all_c)])
	print("  and in the 1.5 s after a puck drop (the centres clinching) %d, closing %s" % [clinch.size(), _spread(clinch)])
	var pairs := body.keys()
	pairs.sort()
	for pair in pairs:
		var tl := []
		for k in Match.HIT_NAMES + ["pin"]:
			tl.append("%s %d" % [k, int(body_tiers[pair].get(k, 0))])
		print("  %s: %d in play, closing %s; all its tiers: %s" % [pair, (body[pair] as Array).size(), _spread(body[pair]),
				", ".join(tl)])
	# #77: stick checks, and what they hit
	print("stick checks %d (%.1f a game): knocked a carrier's puck loose %d, hit a loose puck %d" % [
			total["sticks"][0] + total["sticks"][1], (total["sticks"][0] + total["sticks"][1]) / g,
			total["stick_loose"][0] + total["stick_loose"][1], total["stick_touch"][0] + total["stick_touch"][1]])
	# #218: dangles, and what they did
	var tsum := func(k: String) -> int: return int(total[k][0]) + int(total[k][1])
	print("dangles %d (%.1f a game): toe drags %d, pucks across %d, shields %d, between the legs %d (through %d, lost %d), sold by a fake %d; stick checks dodged %d, blocked by a shield %d; goals within 1.5 s of the scorer's dangle %d, steals within 1.5 s of the carrier's %d" % [
			tsum.call("dangles"), tsum.call("dangles") / g, tsum.call("dangle_toe_drag"), tsum.call("dangle_across"),
			tsum.call("dangle_shield"), tsum.call("dangle_legs"), tsum.call("legs_through"), tsum.call("legs_lost"),
			tsum.call("dangle_sold"), tsum.call("dangle_dodges"), tsum.call("shield_blocks"), dangle_goals, dangle_steals])
	# #76: pins to the boards, how long, by who pinned whom
	var all_p: Array = []
	for pp in pins:
		all_p.append_array(pins[pp])
	print("pins to the boards %d (%.1f a game, %d took the puck off its carrier), seconds: %s" % [all_p.size(),
			all_p.size() / g, pin_loose, _spread(all_p)])
	var pkeys := pins.keys()
	pkeys.sort()
	for pp in pkeys:
		print("  %s: %d, seconds %s" % [pp, (pins[pp] as Array).size(), _spread(pins[pp])])
	# #299: the draws won, by the way the winner sent the puck (keep: on his own stick) and where the faceoff was
	var dkeys := draws.keys()
	dkeys.sort()
	var dsum := [0, 0, 0, 0, 0]
	for dk in dkeys:
		for k in 5:
			dsum[k] += int(draws[dk][k])
	for dk in ["all"] + dkeys:
		var dr: Array = dsum if dk == "all" else draws[dk]
		print("DRAWS won, %s: %d; 3 s later the winners have it %.0f%%, the others %.0f%%, play stopped %.0f%%; first on a stick of the others %.0f%%" % [
				dk, dr[0], 100.0 * dr[1] / maxf(dr[0], 1.0), 100.0 * dr[2] / maxf(dr[0], 1.0),
				100.0 * dr[3] / maxf(dr[0], 1.0), 100.0 * dr[4] / maxf(dr[0], 1.0)])
	print(kinds.report(games))
	print(kinds.rush_report(games))
	if args.has("dump"):
		print("RAW " + JSON.stringify({"shots": kinds.shots, "stays": kinds.stays, "bare": kinds.bare_goals}))
	print(kinds.put_backs())
	_box_report(box, mvps)
	_control_report(ctrl, ctrl_play, ctrl_short, ctrl_out)
	quit(0)


## #295: the box score by class, each line the average a match of one of that class; then for the six skaters together
## (the goalies apart) how much of the points each stat makes.
static func _box_report(box: Dictionary, mvps: Dictionary) -> void:
	print("BOX SCORE (#295), a match, each: class | points | " + " | ".join(PackedStringArray(BoxScore.STATS)) + " | MVPs")
	var all := {"n": 0}
	for role in box:
		var b: Dictionary = box[role]
		var n := float(b["n"])
		var cols := PackedStringArray()
		for st in BoxScore.STATS:
			cols.append("%.2f" % (b[st] / n))
		print("  %-8s | %5.0f | %s | %d" % [role, b["points"] / n, " | ".join(cols), int(mvps.get(role, 0))])
		if role != "goalie":
			for k in b:
				all[k] = int(all.get(k, 0)) + int(b[k])
	var parts := PackedStringArray()
	for st in BoxScore.STATS:
		var worth: float = int(all[st]) * int(BoxScore.POINTS[st])
		parts.append("%s %.0f (%.0f%%)" % [st, worth / all["n"], 100.0 * worth / maxf(all["points"], 1.0)])
	print("  a skater's points by stat: " + ", ".join(parts))


## #393: the loss-of-control budget by class: seconds a player a minute of play out of control, by what took it
## (Match.CONTROL; "silenced" apart: it takes the Y, not the legs or stick), its share of skater time, and how much of
## play either team was a man down or more (fewer skaters in play than the other: the penalty box's power play).
static func _control_report(ctrl: Dictionary, play: float, short: float, out: float) -> void:
	print("CONTROL (#393), s out of control a player a minute of play: class | total | " + " | ".join(
			PackedStringArray(Match.CONTROL)) + " | share of skater time | silenced (apart)")
	var all := {"n": 0.0}
	var roles := ctrl.keys()
	roles.sort()
	roles.append("ALL")
	for role in roles:
		var c: Dictionary = all if role == "ALL" else ctrl[role]
		if role != "ALL":
			for k in c:
				all[k] = float(all.get(k, 0.0)) + float(c[k])
		var mins := maxf(float(c["n"]) / 60.0, 0.001)
		var sum := 0.0
		var cols := PackedStringArray()
		for k in Match.CONTROL:
			sum += float(c.get(k, 0.0))
			cols.append("%.2f" % (float(c.get(k, 0.0)) / mins))
		print("  %-8s | %5.2f | %s | %4.1f%% | %.2f" % [role, sum / mins, " | ".join(cols), 100.0 * sum / maxf(c["n"], 0.001),
				float(c.get("silenced", 0.0)) / mins])
	print("  a team a man down or more (fewer skaters in play than the other): %.1f%% of play; anyone out of play %.1f%%; %.0f s of play" % [
			100.0 * short / maxf(play, 0.001), 100.0 * out / maxf(play, 0.001), play])


## "median M (p10 a, p25 b, p75 c, p90 d, max e)" of a list of numbers.
static func _spread(xs: Array) -> String:
	if xs.is_empty():
		return "-"
	var s := xs.duplicate()
	s.sort()
	var at := func(q: float) -> float: return float(s[clampi(int(round(q * (s.size() - 1))), 0, s.size() - 1)])
	return "median %.1f (p10 %.1f, p25 %.1f, p75 %.1f, p90 %.1f, p99 %.1f, max %.1f)" % [at.call(0.5), at.call(0.1),
			at.call(0.25), at.call(0.75), at.call(0.9), at.call(0.99), float(s[-1])]
