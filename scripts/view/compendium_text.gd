class_name CompendiumText
extends RefCounted
## Every word and number the compendium shows (scripts/view/compendium.gd lays it out): a page per class (page) and the
## How to play topics (TOPICS, topic). To change what it says, change it here.
##
## No number is typed in: each is read from Skater.ROLES, Match, Mirrors or Goalie when the page is made, so retuning
## one changes the page. Cooldowns: cooldown() (Match.ability_cooldown where it knows the ability); flow_check uses
## every with-the-puck ability in a match and compares what it cost with the page.
##
## Buttons are named for the device in use as its person has them (`dev`: UiText.device_of, UiText.keys).

## The spider chart's corners, round from the top: [name, unit]. axis_value() says what each is.
const AXES := [["Speed", "mph"], ["Quickness", "mph/s"], ["Turning", ""], ["Stamina", "s"], ["Toughness", ""],
		["Shielding", "%"], ["Shot", "mph"]]

## The waits after the with-the-puck abilities (Match.ability_cooldown has the ones without it), s; -1: not shown.
const PUCK_COOLDOWNS := {
	"blast": Match.BLAST_COOLDOWN,
	"holy_light": Match.SMITE_COOLDOWN,
	"rocket": Match.BOW_COOLDOWN,
	"mirrors": Mirrors.COOLDOWN,
	"penguin": Match.PENGUIN_COOLDOWN,
	"guided": Match.SHIELD_COOLDOWN,
	"burst": Match.MONK_BURST_COOLDOWN,
	"sneak": Match.SMOKE_COOLDOWN,
	"fire_puck": DragonKnight.FIRE_COOLDOWN,   # #386
	"storm": Bulwark.STORM_COOLDOWN,           # #476
	"blink": Riftweaver.BLINK_COOLDOWN,        # #389 (the same blink with the puck)
}

## The How to play topics in order: [id, name on the list, title, figure beside it ("": none, CompendiumArt's kinds)].
const TOPICS := [
	["match", "The match", "THE MATCH", ""],
	["skating", "Skating", "SKATING AND SPRINTING", ""],
	["passing", "Passing", "PASSING", ""],
	["shooting", "Shooting", "THE THREE SHOTS", "meter"],
	["onetimers", "One-timers and tips", "ONE-TIMERS AND TIPS", ""],
	["checks", "Body checks", "BODY CHECKS", ""],
	["sticks", "Stick checks", "STICK CHECKS", ""],
	["blocking", "Blocking shots", "BLOCKING SHOTS", ""],
	["dangles", "Dekes and dangles", "DEKES AND DANGLES", ""],
	["ability", "Class abilities", "CLASS ABILITIES", ""],
	["goalie", "The goalie", "THE GOALIE", "net"],
	["faceoffs", "Faceoffs", "FACEOFFS", ""],
	["box", "Box score", "THE BOX SCORE", ""],
	["offside", "Offside and icing", "OFFSIDE AND ICING", "rink"],
]


# --- numbers ---

## A number as a person would write it: 7, 1.5, 0.45.
static func num(x: float, places: int = 2) -> String:
	var s := ("%." + str(places) + "f") % x
	if s.contains("."):
		s = s.rstrip("0").rstrip(".")
	return s


static func secs(x: float) -> String:
	return num(x) + " s"


## Metres as feet (#382: what a player reads is imperial; the game stays in metres).
static func feet(x: float) -> String:
	return Units.feet(x)


static func pct(x: float) -> String:
	return "%d%%" % roundi(x * 100.0)


## m/s as mph (#382).
static func speed(x: float) -> String:
	return Units.mph(x)


## How long an ability (Skater.ABILITIES' and PUCK_ABILITIES' names) makes you wait, s; -1: nothing to say.
static func cooldown(ability: String) -> float:
	var t := Match.ability_cooldown(ability)
	return t if t > 0.0 else float(PUCK_COOLDOWNS.get(ability, -1.0))


# --- the spider chart ---

## A class's real number on one of AXES, from the game's own class data.
static func axis_value(axis: String, role: String) -> float:
	var r: Dictionary = Skater.ROLES[role]
	match axis:
		"Speed":
			return float(r["sprint"])                   # flat out, m/s
		"Quickness":
			return float(r["push"])                     # how hard it pushes off, m/s/s
		"Turning":
			return float(r["turn"])
		"Stamina":
			return float(r["stamina"]) / Skater.SPRINT_DRAIN   # s of sprint from full
		"Toughness":
			return float(r["weight"])                   # how hard it hits and is to knock over
		"Shielding":
			return Match.shield_slow(role) * 100.0      # % of its speed kept while shielding the puck
		"Shot":
			return Match.shot_speed_for(r, 1.0)         # its hardest shot, a slap, m/s
	return 0.0


## A class on AXES, 0..1 each: 0 the lowest of the classes a person can pick, 1 the highest.
static func chart(role: String) -> Array[float]:
	var out: Array[float] = []
	for a in AXES:
		var lo := INF
		var hi := -INF
		for r in UiText.classes():
			var v := axis_value(a[0], r)
			lo = minf(lo, v)
			hi = maxf(hi, v)
		out.append(clampf(inverse_lerp(lo, hi, axis_value(a[0], role)), 0.0, 1.0) if hi > lo else 1.0)
	return out


## The average of every class a person can pick, on the same scale (the chart's dashed line).
static func average() -> Array[float]:
	var out: Array[float] = []
	out.resize(AXES.size())
	out.fill(0.0)
	var all := UiText.classes()
	for r in all:
		var c := chart(r)
		for i in out.size():
			out[i] += c[i] / all.size()
	return out


## The real number under a corner's name: "31 mph" (axis_value is the game's m/s; #382 shows mph, whole).
static func axis_text(i: int, role: String) -> String:
	var unit: String = AXES[i][1]
	var x := axis_value(AXES[i][0], role)
	var v := str(Units.mph_of(x)) if unit.begins_with("mph") else num(x, 1 if unit != "" else 2)
	return v if unit == "" else (v + unit if unit.begins_with("%") else v + " " + unit)


# --- the classes ---

## A class's page: {line, moves: [without the puck, with it, the passive], good: [...], watch: [...]}; {} for a class
## with no page. A move: {name, text, facts: [...], ability ("" the passive: no icon, no button), wait (s, -1 none)}.
static func page(role: String, dev: Variant) -> Dictionary:
	var pad := UiText.is_pad(dev)
	var r: Dictionary = Skater.ROLES.get(role, {})
	var lt := button(UiText.SHOOT_ROW, dev)
	match role:
		"heavy":
			return {"line": "Hard to stop, and hard to turn. He clears the ice with the biggest hits in the game.",
				"moves": [
					move("BAT SWING", "swing", "A slow, hard swing of his war-cleaver. Any opposing skater it catches loses its head and sits out for %s." % secs(Match.HEAD_TIME),
						["Reach " + feet(Match.SWING_REACH), "Wind-up " + secs(Match.SWING_WINDUP)]),
					move("BLAST", "blast", "Charges his next shot. It bursts the first light or medium skater in its way, floors a heavy and flies on. A defender in its way hides it from the goalie until it bursts. Lost if he passes or loses the puck, or is knocked down.",
						["The shot keeps %s of its speed" % pct(Match.BLAST_KEEP)]),
					move("REBUFF", "", "Light and medium opponents who bump into him are knocked back. They stay on their feet and keep the puck.", [])],
				"good": ["Carriers who skate right at him", "Shots through a crowd: Blast clears the lane", "Fights along the boards"],
				"watch": ["The slow wind-up: opponents can skate clear", "A missed swing, which leaves him planted", "Wide turns: he is slow to change direction"]}
		"paladin":
			return {"line": "A walking wall. He smashes the ice around him and can't be moved off the puck.",
				"moves": [
					move("SMITE", "smite", "Slams his hammer on the ice. Opponents right where it lands lose their heads. Everyone else inside the crack is thrown back and loses the puck.",
						["Reach " + feet(Match.SMITE_R), "Heads off within " + feet(Match.SMITE_KILL_R), "Wind-up " + secs(Match.SMITE_WINDUP)]),
					move("HOLY LIGHT", "holy_light", "No check, stick or ability can move him or take the puck. Only the Sorcerer's freeze still works on it.",
						["Lasts " + secs(Match.HOLY_TIME)]),
					move("STEADFAST", "", "He can't be pinned to the boards. He braces, keeps skating and keeps the puck.", [])],
				"good": ["A crowd around a loose puck", "Carrying the puck through checks", "Fights along the boards"],
				"watch": ["Opponents who back out of the circle in time", "Holy light running out: it is short", "Quick turns, which he can't follow"]}
		"ranger":
			return {"line": "A sharpshooter. Give her room anywhere past the blue line and she makes you pay.",
				"moves": [
					move("BOW SHOT", "arrow", "Looses an arrow at your crosshair. It bursts a light skater, knocks down a medium and makes a heavy stumble.",
						["Takes %s to draw" % secs(Match.BOW_LOOSE)]),
					move("ROCKET", "rocket", "Charges her next shot. The farther out she shoots it, the faster it flies and the harder it is to read. Lost if she passes or loses the puck, or is knocked down.",
						["Fools the goalie up to %d%% of the time" % roundi(100.0 * Match.RANGE_CHANCE), "At its best from %s out" % feet(Match.RANGE_FAR)]),
					move("FULL-POWER SHOT", "", "With the meter full, her slap shot is the hardest of all.",
						[speed(Match.shot_speed_for(r, 1.0))] if not r.is_empty() else [])],
				"good": ["Long shots with a clear lane", "Light skaters in the open", "Goalies who have to move"],
				"watch": ["Defenders who stay close: she needs room", "The slow draw: a target can cut across it", "A body in the lane, which stops even the rocket"]}
		"druid":
			return {"line": "He roots defenders to the ice, then rushes past them as a penguin.",
				"moves": [
					move("ROOTS", "roots", "A line of vines bursts from the ice where you aim and holds every opponent on it. They can still turn, pass and shoot. Knock him down and they are free.",
						["Reach " + feet(Match.ROOTS_LEN), "Holds " + secs(Match.ROOTS_HOLD_TIME[0]), "A heavy " + secs(Match.ROOTS_HOLD_TIME[2])]),
					move("PENGUIN", "penguin", "Turns into a penguin: faster, stronger and harder to knock down. A knockdown ends it early.",
						["Lasts " + secs(Match.PENGUIN_TIME), "%s better at everything" % pct(Skater.PENGUIN_BOOST - 1.0)]),
					move("THORNS", "", "A stick check on him tangles the checker's stick and makes it stumble.",
						["Stumble " + secs(Match.THORNS_TIME)])],
				"good": ["Defenders standing in a line", "Opponents who live by the stick check", "Rushes up the ice"],
				"watch": ["Opponents off to the side of his line", "A held carrier who simply passes", "Body checks: thorns only stop sticks"]}
		"monk":
			return {"line": "The fastest hands in front of the net. Never leave him alone there.",
				"moves": [
					move("FLURRY", "flurry", "%d quick jabs across the half circle in front of him. They knock loose any puck they touch." % Match.FLURRY_JABS,
						["Reach " + feet(Match.FLURRY_REACH), "Lasts " + secs(Match.FLURRY_TIME)]),
					move("BURST", "burst", "A burst of speed. It keeps going even if he passes the puck.",
						["%s faster" % pct(Match.MONK_BURST_SPEED - 1.0), "Lasts " + secs(Match.MONK_BURST_TIME)]),
					move("TIPS", "", "Tips a teammate's low shot into the net by himself, whichever way he faces. Aim past the goalie to pick the spot, or hold %s for a full one-timer." % lt,
						["Within %s of his blade" % feet(Match.TIP_R * float(r.get("tip", 1.0))), "Up to %s out from the net" % feet(Match.TIP_AUTO)])],
				"good": ["Standing in front of the net", "Carriers who come at him head on", "Breakaways"],
				"watch": ["His back: the flurry only covers his front", "Passes that go around him", "Body checks that clear him from the net"]}
		"rogue":
			return {"line": "A thief. He hides the puck, steals it, and sneaks it in behind your back.",
				"moves": [
					move("SMOKE BOMB", "smoke", "A cloud of smoke at your crosshair hides the puck. The goalie is slow to read a shot through it.",
						["Throw up to " + feet(Match.SMOKE_RANGE), "%s wide" % feet(Match.SMOKE_R * 2.0), "Lasts " + secs(Match.SMOKE_LIFE)]),
					move("SNEAK ATTACK", "sneak", "A wrap-around. Behind the opposing net and skating sideways, he whips round the post by himself and tucks the puck into the close corner, wherever you aim.",
						["Best from the far side", "Costs nothing elsewhere"]),
					move("PICKPOCKET", "", "Beside or behind a puck carrier, he may lift the puck onto his own stick.",
						["Within " + feet(Match.PICK_NEAR), "%s chance a second" % pct(Match.PICK_RATE)])],
				"good": ["Carriers who don't look back", "The ice behind the opposing net", "Screening the goalie with smoke"],
				"watch": ["Carriers who keep him in front of them", "A goalie who guards the near post", "Body checks: one good hit floors him"]}
		"sorcerer":
			return {"line": "The puck does what she wants: it freezes, slides to her stick, or hides among her mirrors.",
				"moves": [
					move("FREEZE", "freeze", "Freezes the puck if it is near her. Whoever had it loses it, and nobody can take it until it thaws. Knock her down and it thaws at once.",
						["Reach " + feet(Match.FREEZE_RANGE), "Lasts " + secs(Match.FREEZE_TIME)]),
					move("MIRRORS", "mirrors", "Two copies skate beside her. The left stick picks which of the three is really her. A check pops a copy. Both go if she is knocked down. For a moment the goalie may guard a copy." if pad
						else "Two copies skate beside her. Hold left or right to pick which of the three is really her. A check pops a copy. Both go if she is knocked down. For a moment the goalie may guard a copy.",
						["%s apart" % feet(Mirrors.GAP), "Last " + secs(Mirrors.TIME)]),
					move("MAGIC ATTRACTION", "", "A loose puck near her blade slides to her stick. Fast passes and shots go by.",
						["Within " + feet(float(r.get("attract", 0.0)))])],
				"good": ["Puck carriers who come close", "Loose pucks", "Beating one last defender"],
				"watch": ["Carriers who swing wide or pass early", "The thaw: anyone can wait by the puck", "Body checks: she is light"]}
		"cleric":
			return {"line": "The best friend on the ice. She shields teammates and silences the other side.",
				"moves": [
					move("HOLY SHIELD", "shield", "Shields the teammate in your crosshair, or else the nearest one. No check, stick or ability gets at them. Knock her down and it ends.",
						["Lasts " + secs(Match.SHIELD_TIME), "Aimed up to " + feet(Match.SHIELD_RANGE_AIM), "Nearest within " + feet(Match.SHIELD_RANGE)]),
					move("GUIDED SHOT", "guided", "Charges her next shot. It curves to the corner of the net nearest your crosshair. Lost if she passes or loses the puck, or is knocked down.", []),
					move("SILENCE", "", "Opponents near her can't use their class ability.",
						["Within " + feet(float(r.get("silence", 0.0)))])],
				"good": ["Keeping a puck carrier on his feet", "Teams that lean on their abilities", "Shots from the side"],
				"watch": ["Abilities used before she gets close", "Her soft shot: a body in the lane stops it", "Being knocked down, which ends the silence"]}
		"dragon":
			return {"line": "A knight with a dragon's fire. He burns a path to the net and leaves the goalie reeling.",
				"moves": [
					move("FIRE BREATH", "breath", "Breathes fire in a cone toward your crosshair. Everyone in it is staggered: for %s they can only skate (heavies %s). Then they burn, and skate slower." % [secs(Match.REEL["light"]), secs(Match.REEL["heavy"])],
						["Reach " + feet(DragonKnight.BREATH_LEN), "%d degrees wide" % roundi(rad_to_deg(DragonKnight.BREATH_HALF * 2.0)),
							"%s slower for %s" % [pct(DragonKnight.BREATH_SLOW), secs(DragonKnight.BREATH_SLOW_TIME)]]),
					move("FIRE SHOT", "fire_puck", "Sets his next shot on fire. A goalie who stops it can't hold it: it comes off him hot and wild, and he is slow to read the next shot. Lost if he passes or loses the puck.",
						["Stagger " + secs(DragonKnight.STAGGER_TIME)]),
					move("SCORCHED ICE", "", "Skating fast, he leaves a short trail of fire on the ice. Opponents who cross it catch fire at the skates and slow down hard, even if they stop pushing.",
						["%s slower" % pct(DragonKnight.SCORCH_SLOW), "For " + secs(DragonKnight.SCORCH_TIME)])],
				"good": ["Crowds in front of the net", "Rebounds: the fire shot sends them back into the slot", "Defenders chasing him from behind"],
				"watch": ["His short reach: stay out of the cone", "Holy light, which shrugs the fire off", "Wide turns: he is a heavy"]}
		"bulwark":
			return {"line": "A big fat mage, built like a door. Shots stop on him, and his blizzard slows everyone near him.",
				"moves": [
					move("WARD", "ward", "Raises a wall of magic in front of him that turns with your crosshair. Pucks that hit it bounce away: shots, passes, either side's. Angled right, it sends a teammate's shot on net.",
						["Lasts " + secs(Bulwark.WARD_TIME), feet(Bulwark.WARD_HALF * 2.0) + " wide"]),
					move("BLIZZARD", "storm", "With the puck, he calls a blizzard round him that moves with him. Opponents in it skate at half speed, and he skates faster. Not the goalie.",
						["Lasts " + secs(Bulwark.STORM_TIME), feet(Bulwark.STORM_R * 2.0) + " wide", "%s slower" % pct(Bulwark.CHILL_SLOW), "He's %s faster" % pct(Bulwark.STORM_SPEED - 1.0)]),
					move("BIG BODY", "", "Standing still or gliding slowly, he soaks up any puck that hits him: it drops dead at his feet. He covers more of the net than anyone.",
						["Slower than " + Units.mph(Bulwark.BIG_STILL)])],
				"good": ["Shots from the point", "Skating the puck through a crowd", "Standing in front of his own net"],
				"watch": ["Skaters who go round him: he is slow", "Shots while he is moving", "The ward's back: it only faces one way"]}
		"riftweaver":
			return {"line": "A mage who steps through space. Now he is in front of you, now he is behind you.",
				"moves": [
					move("BLINK", "blink", "Blinks %s the way you steer (straight ahead with %s), keeping his speed. Never into the boards, a net or a crease: there it comes up short." % [feet(Riftweaver.BLINK_DIST), "the stick centred" if pad else "no key held"],
						["Reach " + feet(Riftweaver.BLINK_DIST)]),
					move("BLINK", "blink", "The same blink, the puck on his stick: past a check, round a defender, out from behind the net to shoot.",
						["Reach " + feet(Riftweaver.BLINK_DIST)]),
					move("WARP", "", "Space bends round him like a small black hole. A puck that passes close whips round him and leaves faster: loose pucks, rebounds, the other team's passes. Shots swing round him too, but still land on the crosshair. His team's passes still get there.",
						["Within " + feet(Riftweaver.WARP_R)])],
				"good": ["Getting past a defender one on one", "Racing to a loose puck", "Standing in the other team's passing lanes"],
				"watch": ["Checks before he blinks: he is light", "Blinking into a crowd", "The wait between blinks"]}
		"bard":
			return {"line": "A minstrel on skates. His team plays better with him close by.",
				"moves": [
					move("POWER CHORD", "chord", "Strums a power chord: for %s his song reaches %s further and lifts his teammates %s more." % [secs(Bard.CHORD_TIME), feet(Bard.CHORD_R), pct(Bard.CHORD_K)],
						["Reach " + feet(Bard.INSPIRE_R + Bard.CHORD_R), "Lift " + pct(Bard.INSPIRE_K + Bard.CHORD_K)]),
					move("NOTHING YET", "", "With the puck his %s does nothing for now." % button(UiText.ABILITY_ROW, dev), []),
					move("INSPIRE", "", "Teammates near him skate, turn, shoot and pass %s better, and hit %s harder." % [pct(Bard.INSPIRE_K), pct(Bard.INSPIRE_K)],
						["Within " + feet(Bard.INSPIRE_R)])],
				"good": ["Rushes with a teammate beside him", "Crowds in front of the net", "Making an average team better"],
				"watch": ["Teammates far away: they get nothing", "Hits: he is light", "His own shot: no better than anyone's"]}
	return {}


static func move(name: String, ability: String, text: String, facts: Array) -> Dictionary:
	return {"name": name, "ability": ability, "text": text, "facts": facts, "wait": cooldown(ability) if ability != "" else -1.0}


# --- how to play ---

## A control's buttons on this device, as words: "LT", "Left mouse or Q".
static func button(row: String, dev: Variant) -> String:
	var c := UiText.control(row)
	if c.is_empty():
		return ""
	var out := PackedStringArray()
	for k in UiText.keys(c, dev).split("|"):
		out.append(String(UiText.MOUSE_WORDS.get(k, k)))
	return " or ".join(out)


## A topic's lines: [a UiText control row whose buttons go beside it ("": none), the words].
static func topic(id: String, dev: Variant) -> Array:
	var pad := UiText.is_pad(dev)
	var ls := "the left stick" if pad else UiText.keys(UiText.control("Skate"), dev)
	var points := "the left stick points" if pad else "you hold " + ls
	var shoot := button(UiText.SHOOT_ROW, dev)
	match id:
		"match":
			return [["", "Three skaters and a goalie on each side. Most goals after %s minutes wins." % num(Match.LENGTH / 60.0)],
				["", "A tie goes to overtime, and the next goal wins it."],
				["", "Hat trick: every %s goals by one skater, the crowd throws its hats on the ice." % num(HatShower.EVERY)],
				["", "There are no penalties, and the puck never leaves the rink."],
				["", "A skater who bursts or loses its head is back after %s, on a faceoff dot in its own end." % secs(Match.BURST_TIME)],
				["", "The tournament: %d teams, %d rounds. Lose once and you are out. Win them all and your lord takes the crown."
					% [Tournament.TEAMS, Tournament.ROUNDS.size()]],
				["Pause", "Pause the match. The list of every button is there too."]]
		"skating":
			return [["Skate", "Push the way you want to go. Speed builds stride by stride, and the faster you go, the wider you turn."],
				["Sprint", "Skate flat out. It burns stamina. Run dry and you can't sprint again until %s of it is back." % pct(Skater.SPRINT_BACK)],
				["Hockey stop", "Dig in and stop hard."],
				["Backwards (no puck)", "Hold it without the puck to back off facing the other team's end, at %s of your speed. Checks still go out in front of you." % pct(Skater.BACK_TOP)],
				["Quick turn", "Swing the camera round behind you."],
				["Puck cam", "Keep the camera on the puck. Press again to let go." if UiText.keys(UiText.control("Puck cam"), dev) != ""
					else "Keeps the camera on the puck. The button is off: turn it on in Settings."]]
		"passing":
			return [["Pass (hold) / Block", "Hold with the puck, then let go. The puck slides along the ice the way %s, or straight ahead." % points],
				["", "A tap is a soft pass. Hold it for %s for the hardest, %s." % [secs(Match.FILL), speed(Match.PASS_MAX)]],
				["", "DROP PASS: tap it with %s and the puck stays there for a teammate behind you." % ("the left stick pulled straight back" if pad else UiText.by_device("{back} held", dev))],
				["", "Passes follow %s, never the crosshair, so you can look one way and pass the other." % ls],
				["", "The puck is quicker than any skater. Pass around a defender instead of skating through one."]]
		"shooting":
			return [["Aim", "Move the crosshair. The puck goes exactly where it points."],
				[UiText.SHOOT_ROW, "Hold to fill the meter, let go to shoot. How long you hold picks the shot."],
				["", "SNAP: a quick tap. The slowest shot, but the goalie gets no warning."],
				["", "WRIST: let go while the meter fills. The fuller it is, the harder the shot."],
				["", "SLAP: fill the meter to the top. The hardest shot, but it slows you and the goalie sees it coming."],
				["", "GREAT / PERFECT: let go in the bronze or gold band. Much faster, and can fool the goalie."],
				["", "FAKE: keep holding until the meter runs out. Nothing leaves your stick."]]
		"onetimers":
			return [[UiText.SHOOT_ROW, "Hold it without the puck to raise your stick. Keep holding: when a pass or shot gets to your stick it is shot at once, at your crosshair, at full power."],
				["", "Nothing to time. Letting go early just lowers your stick. A puck that passes too far from your stick goes by."],
				["", "Goalies need time to slide across. A pass from side to side and a one-timer beats them to it."],
				["", "Carry the puck across and the goalie slides with you. Brake or cut back, then shoot at the side it left."],
				["", "TIPS: the Monk turns a teammate's low shot into the net when it passes near his blade."]]
		"checks":
			return [["Body check", "Lunge the way %s. Only without the puck." % points],
				["", "Speed and size decide it: the other skater shrugs it off, stumbles, is knocked back, is knocked down, or bursts."],
				["", "Just short of bursting him, you send him flying."],
				["", "A knock-back or harder shakes the puck loose."],
				["", "Staggered, he can only skate for %s (heavies %s)." % [secs(Match.REEL.medium), secs(Match.REEL.heavy)]],
				["", "A heavy hits hardest. A smaller skater can never burst a bigger one."],
				["", "Hit someone into the boards to pin them there, for up to %s." % secs(Match.PIN_MAX)],
				["", "A miss leaves you off balance. You can check again after %s." % secs(Match.CHECK_COOLDOWN)]]
		"sticks":
			return [["Stick check / deke", "Without the puck, push your stick out the way %s." % points],
				["", "Touch the puck and it pops loose. You still have to win the race to it."],
				["", "Heavy skaters reach %s, medium %s, light %s. Light ones can try again in %s, medium in %s, heavy in %s." % [
						feet(Match.POKE_REACH["heavy"]), feet(Match.POKE_REACH["medium"]), feet(Match.POKE_REACH["light"]),
						secs(Match.POKE_COOLDOWN["light"]), secs(Match.POKE_COOLDOWN["medium"]), secs(Match.POKE_COOLDOWN["heavy"])]],
				["", "Catch a carrier who dekes or pulls the puck across toward you: it is easier to hit. Away from you, it is safe."]]
		"blocking":
			return [["Pass (hold) / Block", "Hold it without the puck to drop to one knee, your stick across the ice. Let go to get up."],
				["", "Down there you cover %s across, and shots up to chest height. A higher one glances off you, or goes over." % feet(Match.BLOCK_HALF * 2.0)],
				["", "A hard shot bounces off you. A slow one is yours."],
				["", "On your feet you are in the way too: a lifted shot glances off your body."],
				["", "You glide to a stop and turn slowly, so get into the lane first."]]
		"dangles":
			var legs := PackedStringArray()
			for r in UiText.classes():
				if r in Match.LEGS_ROLES:
					legs.append("the " + String(Skater.ROLES[r]["name"]))
			var out := [["Stick check / deke", "With the puck, a deke: a quick sidestep the way %s." % points],
				["", "Deke away from a defender as he comes into reach: he falls a step behind. Into his stick, he takes it."],
				["Dangle (with puck)", "Tap it while you hold a side to pull the puck across your body."],
				["Dangle (with puck)", "Tap it while you hold back for the toe drag: the puck comes in close, away from sticks."],
				["Dangle (with puck)", "Hold it to shield the puck with your body. You skate a little slower."]]
			if not legs.is_empty():
				out.append(["Dangle (with puck)", "Tap it while you hold ahead to put the puck between your legs. Only %s can." % " and ".join(legs)])
			out.append(["", "Fake a shot, then dangle: opponents close to you bite on the fake."])
			return out
		"ability":
			return [[UiText.ABILITY_ROW, "Every class has one ability without the puck and another with it. They are on its page under Classes."],
				["", "The icon beside your crosshair shows what it does right now, and counts down until it is ready again."],
				["", "Each class also has a passive, which is always on."],
				["", "CONCENTRATION: a frozen puck, mirrors, roots, a shield, a blizzard or a charged shot lasts only while its caster stays up. Knock the caster down and it ends at once."],
				["", "Goalies and your own teammates are never hurt by an ability."]]
		"goalie":
			return [["", "To play in goal, pick the goal spot on the join screen. Nobody there? The computer plays it."],
				["Slide", "Slide across the crease."],
				["", "Throw out a glove, a blocker or a pad to the corner of the net you want to cover. The buttons are on the picture."],
				["Cover / freeze", "Cover a loose puck, or freeze the one you hold, for a faceoff."],
				["Pass (hold)", "Pass the puck out."],
				["Clear", "Clear it high and hard. Hold the puck longer than %s and the whistle goes." % secs(Goalie.HOLD_MAX)]]
		"faceoffs":
			return [["", "After a goal the puck drops at centre ice. When a goalie freezes the puck, it drops on a dot in that end."],
				["Stick check / deke", "The centres tap it just after the puck hits the ice. The first one wins the puck."],
				["Skate", "As you tap, aim the puck: back to your defender, to the wing on either side, or straight ahead, loose past the other centre. No aim and you keep it."],
				["", "Wait for NOW! on the screen. Tap too soon and you are locked out for %s." % secs(Match.JUMP_LOCK)],
				["", "If nobody taps within %s, the puck is loose: skate for it." % secs(Match.DRAW_WAIT)]]
		"box":
			var p := BoxScore.POINTS
			return [["Scoreboard (hold)", "Hold it in a match to see what everyone has done. Play goes on behind it."],
				["", "Your SCORE is your part in the match, not the goals on the clock. A goal is worth %d, an assist %d." % [p.goals, p.assists]],
				["", "A shot is worth %d, and %d more if it is on goal: saved, or in." % [p.shots, p.on_goal]],
				["", "A kill is worth %d: an opponent burst, or its head off. A blocked shot %d, a steal %d, a goalie's save %d." % [
						p.kills, p.blocks, p.steals, p.saves]],
				["", "Up to %d teammates get an assist: the last to have had the puck before the scorer." % BoxScore.MAX_ASSISTS],
				["", "The most points on the winning side is the MVP."]]
		"offside":
			return [["", "Both rules are off unless you turn them on: Settings, then Developer."],
				["", "OFFSIDE: the puck has to cross the blue line into the attacking end before your skaters do. The faceoff comes back outside the line."],
				["", "If the puck is shot or passed in, play goes on. Skate back to the line and the offside is off."],
				["", "ICING: shoot the puck from your own half all the way past the far goal line, untouched, and the faceoff is in your end."]]
	return []
