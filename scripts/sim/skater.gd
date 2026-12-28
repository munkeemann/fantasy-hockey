class_name Skater
extends RefCounted
## One skater (or a goalie): where it is, how it moves on the ice, and its timed states. Match decides contact, the puck
## and the rules. pos is the point between the skates, on the ice (y = 0).
##
## Views read the fields marked VIEW below and nothing else (docs/CONTRACTS.md).

enum State {
	SKATE,      # skating or gliding (stride and push say which)
	STOP,       # a hockey stop: skates turned across, snow spraying, slowing hard
	SHOOT,      # the release and follow-through of a shot or pass (state_t from the release)
	CHECK,      # a body-check lunge (no puck)
	DEKE,       # a side-step with the puck (deke_dir says which way)
	SPIN,       # never entered (the spin-o-rama went with the Dash, #86): the slot stays, snapshots send the number
	POKE,       # never entered (the poke check went, #77, #86): the slot stays, snapshots send the number
	DOWN,       # knocked over, sliding along the ice
	GETUP,      # getting back up
	GOALIE,     # a goalie in its stance (crouch, pads together)
	BUTTERFLY,  # a goalie dropped to its knees, pads out (low shots)
	SAVE,       # a goalie's save move (#104: save_move, move_t; save_dir -1 its left, +1 its right, 0 middle; save_high: a hand)
	CELEBRATE,  # after a goal, the scorer's team
	SWING,      # the barbarian's class ability (#63): a slow, hard bat swing (Match.SWING_*), no puck
	HEADLESS,   # its head knocked off by a swing (#63): out of play, lying on the ice, until it respawns on an own end-zone dot (#131)
	EXPLODED,   # burst in a cartoon puff by a huge body check (#75): out of play, gone, until it respawns on an own end-zone dot (#131)
	PINNED,     # checked into the boards (#76): pressed to them, can't skate or play the puck for hold_t s
	STICK,      # a stick check (#77): the blade pushed out the way the left stick points (Match._sticks)
	BOW,        # the Ranger's class ability (#115): an arrow drawn from the quiver and loosed off the bow-stick (Match.BOW_*)
	SMITE,      # the Paladin's class ability (#123): the stick raised overhead and slammed on the ice, a ring of holy light (Match.SMITE_*)
	CAST,       # the Sorcerer's class ability (#159): the staff raised and swept down as the puck freezes (Match.CAST_*)
	ROOTS,      # the Druid's class ability (#141, #156): the stick pointed the way he aims and stamped down, a line of roots holds skaters (Match.ROOTS_*)
	THROW,      # the Rogue's class ability (#174): a smoke bomb thrown overhand from the belt toward the crosshair (Match.SMOKE_*)
	BLESS,      # the Cleric's class ability (#175): the stick raised to a teammate as the holy shield lands on it (Match.BLESS_*)
	FLURRY,     # the Monk's class ability (#173): quick jabs of the stick across the half circle in front (Match.FLURRY_*)
	BLOCK,      # down on one knee to block shots (#154: A / Space held without the puck; Match.BLOCK_*): the stick laid across
	            # the ice in front, a wider, lower body for the puck (Match._kneel_blocks)
	BLOCK_UP,   # getting up from the block (#154: A let go, or the puck came), Match.BLOCK_RISE s
	WRAP,       # the Rogue's wrap-around (#283): round the back of the net and the near post by himself (Wraparound)
}               # (new states go at the end: online snapshots send the number)

# Classes. Speeds in m/s, accelerations in m/s/s. weight: how hard it is to knock over (and how hard it hits). size:
# the body check's size classes (#75: heavy 2 > medium 1 > light 0); a checker smaller than its target can never
# explode it (Match.hit_tier).
# hidden (#242, the owner: "hide the old Dangle and Sniper types, and officially rename Bruiser to Barbarian"): nobody
# picks this class any more: no list people or bots choose from has it (UiText.classes()), and the usual line-up
# (Match.USUAL) doesn't. Its numbers, models and code stay: take the flag off and it is back. Tools and tests can still
# ask for it (selfplay --lineup=hml,hml). The heavy is the Barbarian; its key stays "heavy" in code, saves and logs.
# reverse (1 when it isn't there): how hard it brakes with the stick pulled back against the run, x REVERSE_BRAKE. #285, the
# owner: "let's bump the paladin and barbarian speed up to near medium-weight speed. but make it harder for them to change
# direction. that will be the downside of their increased weight.": the two heavies' top, sprint up (9 / 11 and 8.8 /
# 10.8 before). Its slower turning, braking and stopping went again with #291, the owner: "i want them to be slower to turn
# relative to the field, but not slower than they were before": turn 2.5 / 2.6 (2.2 / 2.3 before #285, 1.6 / 1.7 with it), so
# at the new speed a quarter turn takes them what it did at the old one, still the longest of all. No class has "reverse" now.
const ROLES := {
	"heavy":  {"name": "Barbarian", "top": 10.0, "sprint": 12.4, "push": 9.5, "turn": 2.55, "weight": 1.6, "shot": 30.0,
		"stamina": 1.0, "size": 2},   # (#451: 9.8 / 12.2, 9.0 and 2.5 before; the turn up with the speed, so a quarter turn takes as long)
	"medium": {"name": "Sniper", "top": 10.0, "sprint": 12.5, "push": 11.5, "turn": 2.8, "weight": 1.0, "shot": 38.0,
		"stamina": 1.2, "size": 1, "hidden": true},
	"light":  {"name": "Dangler", "top": 11.0, "sprint": 14.0, "push": 14.0, "turn": 3.6, "weight": 0.7, "shot": 31.0,
		"stamina": 1.7, "size": 0, "hidden": true},
	# The Ranger (#115): a medium-weight class (size 1, as the Sniper), its numbers between the Sniper's and the
	# Dangler's; a softer shot than the Sniper's, except at the top of the meter (full_shot, Match.full_power: its
	# passive, faster than anyone's full-power shot). Claude's numbers.
	"ranger": {"name": "Ranger", "top": 10.4, "sprint": 13.0, "push": 12.5, "turn": 3.1, "weight": 0.9, "shot": 34.0,
		"full_shot": 42.0, "stamina": 1.4, "size": 1},
	# The Paladin (#123): a heavy (size 2, as the Barbarian), a touch slower than him and steadier (steadfast: its passive,
	# never pinned to the boards, Match.pins). Claude's numbers.
	"paladin": {"name": "Paladin", "top": 9.6, "sprint": 12.0, "push": 9.0, "turn": 2.6, "weight": 1.6, "shot": 30.0,
		"stamina": 1.1, "size": 2, "steadfast": true},
	# The Sorcerer (#126): a light (size 0, the Dangler's weight), a touch slower and softer-shooting than the Dangler;
	# attract: her passive's reach, m from the blade (Match._attract: a loose puck that close slides to her stick).
	# Claude's numbers.
	"sorcerer": {"name": "Sorcerer", "top": 10.7, "sprint": 13.6, "push": 13.5, "turn": 3.4, "weight": 0.7, "shot": 30.0,
		"stamina": 1.6, "size": 0, "attract": 2.5},     # (#451: 2.75 before)
	# The Druid (#141): a medium (size 1, as the Sniper and the Ranger), a touch quicker than the Sniper with a softer shot;
	# thorns: its passive, a stick check on it tangles the checker's stick (Match.THORNS_*). Claude's numbers.
	"druid": {"name": "Druid", "top": 10.2, "sprint": 12.8, "push": 12.0, "turn": 3.0, "weight": 1.0, "shot": 33.0,
		"stamina": 1.3, "size": 1, "thorns": true},
	# The Rogue (#174): a light (size 0, the Dangler's weight), a touch below the Dangler everywhere; pickpocket: its
	# passive, a chance a second to lift an opposing carrier's puck from behind or beside him (Match._pickpocket).
	# Claude's numbers.
	"rogue": {"name": "Rogue", "top": 10.9, "sprint": 13.8, "push": 13.8, "turn": 3.5, "weight": 0.7, "shot": 31.0,
		"stamina": 1.6, "size": 0, "pickpocket": true},
	# The Cleric (#175): a light (size 0, the Dangler's weight), about the Sorcerer's body; silence: its passive's reach, m
	# from her middle (Match.silencer: an opponent that close can't use Y). Claude's numbers.
	"cleric": {"name": "Cleric", "top": 10.8, "sprint": 13.7, "push": 13.5, "turn": 3.5, "weight": 0.7, "shot": 30.0,
		"stamina": 1.6, "size": 0, "silence": 5.0},     # (#451: 4 before)
	# The Monk (#173): a medium (size 1), nimble: a touch quicker and lighter than the Sniper, turning well, a softer
	# shot; tip: its passive, how far from his blade a teammate's shot is tipped (Match._tips; 1.5 x Match.TIP_R).
	# Claude's numbers.
	"monk": {"name": "Monk", "top": 10.3, "sprint": 12.9, "push": 12.5, "turn": 3.1, "weight": 0.95, "shot": 32.0,
		"stamina": 1.4, "size": 1, "tip": 1.5, "swing": 1.5, "whiff": 0.6},   # (#348: his one-timer's window and a whiff's recovery, times the usual)
	# The Dragon-Knight (#386): a heavy (size 2), between the Barbarian and the Paladin; scorch: his passive, the fire trail
	# he leaves on the ice (DragonKnight). Claude's numbers.
	"dragon": {"name": "Dragon-Knight", "top": 9.7, "sprint": 12.1, "push": 9.0, "turn": 2.5, "weight": 1.55, "shot": 30.5,
		"stamina": 1.0, "size": 2, "scorch": true},
	# The Bulwark (#387): a heavy (size 2), the heaviest and slowest skater, hard to move; big: his passive, pucks that hit
	# him standing or gliding slowly die at his feet (Bulwark). Claude's numbers.
	"bulwark": {"name": "Bulwark", "top": 9.4, "sprint": 11.7, "push": 8.6, "turn": 2.3, "weight": 1.7, "shot": 29.5,
		"stamina": 0.95, "size": 2, "big": true},
	# The Riftweaver (#389): a light (size 0), a touch slower than the Rogue; warp: his passive, pucks within 10 ft
	# of him swing round him (#460: Riftweaver). Claude's numbers.
	"riftweaver": {"name": "Riftweaver", "top": 10.7, "sprint": 13.5, "push": 13.4, "turn": 3.4, "weight": 0.7, "shot": 30.5,
		"stamina": 1.6, "size": 0, "warp": 3.0},
	# The Bard (#388): a light (size 0), the Cleric's legs; inspire: his passive, teammates within 15 ft +10% (Bard).
	# Claude's numbers.
	"bard": {"name": "Bard", "top": 10.8, "sprint": 13.7, "push": 13.5, "turn": 3.5, "weight": 0.7, "shot": 29.5,
		"stamina": 1.6, "size": 0, "inspire": 0.1},
	"goalie": {"name": "Goalie", "top": 4.0, "sprint": 4.0, "push": 20.0, "turn": 6.0, "weight": 2.5, "shot": 22.0,
		"stamina": 1.0, "size": 3},
}

# Class abilities (#62, Y / V; the owner: ""Class ability" will go to Y and be more like a fantasy ability"): look ->
# its ability. Both factions' skaters of a class have the same one.
const ABILITIES := {
	"realm_heavy": "swing",   # the barbarian (#63): a baseball-bat swing that takes an opponent's head off (both factions', #254)
	"greenskins_heavy": "swing",
	"realm_ranger": "arrow",  # the Ranger (#115): an arrow off the bow-stick (both factions' Rangers: it's the class's)
	"greenskins_ranger": "arrow",
	"realm_paladin": "smite",   # the Paladin (#123): the stick slammed on the ice, a ring of holy light (both factions')
	"greenskins_paladin": "smite",
	"realm_sorcerer": "freeze",  # the Sorcerer (#159): she freezes the puck near her (both factions': the class's)
	"greenskins_sorcerer": "freeze",
	"realm_druid": "roots",     # the Druid (#141, #156): a line of roots the way he aims holds opponents in place (both factions')
	"greenskins_druid": "roots",
	"realm_rogue": "smoke",     # the Rogue (#174): a smoke bomb toward the crosshair that hides the puck (both factions')
	"greenskins_rogue": "smoke",
	"realm_cleric": "shield",     # the Cleric (#175): a holy shield on a teammate, 3 s of the Paladin's holy light (both factions')
	"greenskins_cleric": "shield",
	"realm_monk": "flurry",     # the Monk (#173): a flurry of stick checks across the half circle in front
	"greenskins_monk": "flurry",
	"realm_dragon": "breath",     # the Dragon-Knight (#386): fire breath in a cone toward the crosshair (DragonKnight)
	"greenskins_dragon": "breath",
	"realm_bulwark": "ward",       # the Bulwark (#387): a shield of light in front of him, turning with the crosshair (Bulwark)
	"greenskins_bulwark": "ward",
	"realm_riftweaver": "blink",   # the Riftweaver (#389): a 10 ft teleport the left stick's way, with or without the puck
	"greenskins_riftweaver": "blink",
	"realm_bard": "chord",   # the Bard (#388): his power chord; with the puck nothing (no PUCK_ABILITIES entry)
	"greenskins_bard": "chord",
}
# The barbarian's passive (#168, the owner: "barbarian passive is that he lightly knocks back any medium or light
# character that contacts him"): the looks that rebuff (Match.rebuffs), both factions' Barbarians (#254,
# the owner: "orc warlord should jsut be barbarian on greenskin team lol").
const REBUFF_LOOKS := ["realm_heavy", "greenskins_heavy"]
# The class abilities WITH the puck (tickets 160-164, the owner: "we're adding a "with the puck" ability on Y, in
# addition to those that exist today without the puck."): Y with the puck does this one (Match._puck_ability), Y
# without it the ABILITIES one; one cooldown (ability_cd) for both. Each is built in its own ticket: until then its
# Match._puck_ability case returns false and Y with the puck does what it did before.
const PUCK_ABILITIES := {
	"realm_heavy": "blast",          # the barbarian (ticket 160): his next shot explodes through the first defender
	"greenskins_heavy": "blast",
	"realm_paladin": "holy_light",   # the Paladin (ticket 161): 2 s that nothing knocks him down, about or off the puck
	"greenskins_paladin": "holy_light",
	"realm_ranger": "rocket",        # the Ranger (ticket 162, #198): her next shot extremely fast, deadly from range
	"greenskins_ranger": "rocket",
	"realm_sorcerer": "mirrors",     # the Sorcerer (ticket 163): two mirror copies, one each side
	"greenskins_sorcerer": "mirrors",
	"realm_druid": "penguin",        # the Druid (ticket 164): shape shift into a penguin with better basic stats
	"greenskins_druid": "penguin",
	"realm_rogue": "sneak",          # the Rogue (#174, #283): behind the net, a wrap-around (Wraparound)
	"greenskins_rogue": "sneak",
	"realm_cleric": "guided",        # the Cleric (#175, #198): her next shot curves to the corner nearest the crosshair
	"greenskins_cleric": "guided",
	"realm_monk": "burst",           # the Monk (#173, #253): 3 s of a much faster stride
	"greenskins_monk": "burst",
	"realm_dragon": "fire_puck",     # the Dragon-Knight (#386): his next shot burns; a goalie who stops it is staggered
	"greenskins_dragon": "fire_puck",
	"realm_bulwark": "storm",        # the Bulwark (#476): a blizzard round him, opponents in it at half speed
	"greenskins_bulwark": "storm",
	"realm_riftweaver": "blink",      # the Riftweaver (#389): the same blink, the puck kept
	"greenskins_riftweaver": "blink",
}
# The Druid's penguin (ticket 164, the owner: "Druid - shape shift into a penguin that has increased basic stats"):
# Y with the puck turns him into a penguin for Match.PENGUIN_TIME s (penguin_t), his class's basic stats (PENGUIN_STATS)
# times PENGUIN_BOOST meanwhile (stats(), weight()). The view draws the look here in his place (SkaterView).
const PENGUIN_LOOKS := {"realm_druid": "realm_penguin", "greenskins_druid": "greenskins_penguin"}
const PENGUIN_BOOST := 1.15    # Claude's number: 15% better while shifted
# top and sprint speed, acceleration (push), turning, shot power, stamina, and weight: harder to knock down or off the
# puck, and a harder hit (his size class stays a medium's, so he never explodes a heavy)
const PENGUIN_STATS := ["top", "sprint", "push", "turn", "shot", "stamina", "weight"]
static var _penguin_roles := {}  # role -> its stats boosted (made once)

var id := 0                    # VIEW: index in Match.skaters
var team := 0                  # VIEW: 0 or 1
var form := {}                 # #306: a tournament rival's own stats, {own, penguin} (Tournament.prepare); {}: the class's.
                               # (A Dictionary, so online snapshots leave it out: the tournament is offline.)
var boon := {}                 # #312: what else its cards do: "wait" (ability_cd times this), "hands" (poke_cd and cooldown),
                               # "breath" (stamina back a second). Dictionaries, as form: offline only.
var _waits := {}               # the waits as quicken() left them
var role := "medium":          # VIEW: heavy, medium, light or goalie; the puck rides where his size has it (CARRY_Z)
	set(v):
		role = v
		hand_z = carry_z()
		dangle_z0 = hand_z
		dangle_z1 = hand_z
var look := ""                 # VIEW: the model, e.g. "realm_medium", "greenskins_goalie" (Looks in docs/CONTRACTS.md)
var skin := ""                 # VIEW (#361): the model drawn, one of Skins.of(look) ("" = look itself); Game dresses it
var name := ""                 # VIEW: shown over the head
var human := -1                # which person plays it (Controls' player index), -1 for a bot

var pos := Vector3.ZERO        # VIEW: between the skates, on the ice
var vel := Vector3.ZERO        # VIEW
var sitting := false            # VIEW: out of the match for now, off the ice (#563: Match.sit_out)
var facing := 0.0              # VIEW: yaw in radians; forward is Vector3(sin(facing), 0, cos(facing))
var state := State.SKATE       # VIEW
var state_t := 0.0             # VIEW: seconds since the state began
var stride := 0.0              # VIEW: 0..1, the stride cycle: 0 = left skate starts its push, 0.5 = the right one
var beat := 0.0                # 0..1, the push's own rhythm (its pulse of thrust, BEAT); the skates step to `stride`, quicker at first
var push := 0.0                # VIEW: 0..1, how hard it's striding now (0 = gliding on both skates)
var lean := 0.0                # VIEW: -1..1, leaning into a carve (+ = turning to its right)
var crossover := false         # VIEW: carving hard enough to step over (crossover strides)
var backward := false          # VIEW: skating backwards (#216: Intent.backward held without the puck, skating, stopping or shooting): the
                               # body turns to face the other team's end (#344, back_way), the stick moves it any way
                               # (BACK_*); the view runs the stride clip in reverse while it really goes backwards
var has_puck := false          # VIEW
var shot_kind := ""            # VIEW: the shot he let go last (Match.SNAP, WRIST, SLAP, "one_timer"; "" a pass), or a bot winds up for
var shot_way := Vector3.ZERO    # VIEW: the way his shot goes, flat (#443: the aim while he winds up, the puck's own as it leaves): the stick winds up opposite it
var charge := -1.0             # VIEW: 0..1 while the shoot button is held (the meter), -1 when not
var slap_t := -1.0             # VIEW: s since the slap shot's wind-up began (#217: the meter's top, or a bot's slap), the
                               # stick drawn back and the skater slowing (Match.SLAP_SLOW); -1: no slap wound up
var slap_go := false           # the slap is let go: it leaves once slap_t reaches Match.SLAP_WINDUP
var slap_perfect := false      # #329: ... and as a perfect slap (let go in the gold band; a bot's when it asks)
var slap_target := Vector3.ZERO   # a bot's slap: where it goes (a person's goes at the crosshair as it leaves)
var one_timer := false         # VIEW: holding shoot without the puck: stick raised, ready for a one-timer
# The one-timer's timing (#348; Match._swing_tick, the numbers there):
var wind_t := -1.0             # s shoot has been held without the puck, the stick back; -1: not
var wind_off := false          # this hold of shoot began with the puck (or took it): no swing till it's let go
var swing_t := -1.0            # VIEW: s since shoot was let go and he swings at the puck, -1: not
var swing_w := 0.0             # ... how long this swing can meet it
var swing_d := 0.0             # ... and how far the puck was from his blade as he let go, m
var whiff := 0.0               # VIEW: s left of getting over a swing that met nothing
var catch_t := -1.0            # s since he took the puck with the stick back (a bot letting go, or an online person's LT
                               # coming within their lag, #375, now is a late one-timer), -1: not
var catch_v := 0.0             # ... and how fast it came, m/s
var stick_side := 1.0          # VIEW: +1 shoots right (puck on its right side), -1 left; the player's choice, kept all match (#44)
var stamina := 1.0             # VIEW: 0..1
var deke_dir := 0.0            # VIEW: -1 left, +1 right (DEKE)
var save_dir := 0.0            # VIEW: goalies (SAVE)
var save_high := false         # VIEW: goalies (SAVE)
var gloved := false            # VIEW: a goalie: the puck it holds is in its catching hand (#525), not on its stick
var save_move := 0             # VIEW: goalies: the save move under way (#104: Goalie.Move, 0 none; SAVE while it lasts)
var move_t := -1.0             # VIEW: goalies: s since that move began, -1 none (Goalie.move_k: how far out the limb is)
var played := false            # goalies: a person plays it this tick (#103: Goalie.person_step), not the AI
var lt_was := false            # goalies played by a person: LT / A held last tick (their presses, #103)
var a_was := false
var read_at := -1.0            # goalies (AI): the shot's flight_t at which it moves for it, -1 nothing to read (#104)
var react_at := -1.0           # goalies (AI): the shot's flight_t at which it slides to it (#130: Goalie.REACT / REACT_SET)
var set_t := 0.0               # goalies (AI): s it has been set: still across the puck's line, squared to it (#130)
var tight := false             # goalies (#227): set with the puck in close, the pads closed on the five-hole
var down_dir := Vector3.ZERO   # VIEW: the way the last hit drove it (DOWN: it's sliding that way; EXPLODED: the way the bits
                               # fly; a wobble: the way it staggers, zero for one with no hit behind it, a whiff)
var hit_force := 0.0           # VIEW: DOWN: how near the hit that floored it was to killing it, 0..1 (#445: Match._floor);
                               # from Match.FLY_FROM up it is thrown into the air (air_time, air_h)
var wobble := 0.0              # VIEW: s left of the wobble after a body check rocked it (#75: a stumble or a knock-back)
var wobble_amp := 0.0          # VIEW: how hard it wobbles, radians (Match.STUMBLE_WOBBLE, KNOCKBACK_WOBBLE)
var stick_dir := Vector3.ZERO  # VIEW: STICK (#77): the way the stick check goes on the ice (unit)
var sweep_from := Vector3.ZERO # STICK: where the blade started, from the skater's middle (Match.sweep_at)
var sweep_f := 0.0             # STICK: how far through the sweep it was at the last tick (0..1)
var pass_charge := -1.0        # VIEW: 0..1 while a person holds A with the puck (#86: the pass's meter, Match.pass_meter;
                               # it fills and stays full), -1 when not
var deke_head := Vector3.ZERO  # DEKE: the way it was going when the deke began; the path comes back to it (#42)
var ability_cd := 0.0          # VIEW: until the class ability can be used again (#63: Match.SWING_COOLDOWN)
var head_dir := Vector3.ZERO   # VIEW: HEADLESS: the way its head flew off (along the swing and out; #63)
# The Ranger's arrow (#115; Match._arrows): one at a time (the cooldown is longer than an arrow lasts), so it lives on
# its archer and goes online and into replays with the skater's other fields.
var bow_at := Vector3.ZERO     # VIEW: BOW: the point the arrow is aimed through (a person's crosshair, a bot's lead)
var arrow_t := -1.0            # VIEW: s since the arrow was loosed; -1: no arrow out
var arrow_pos := Vector3.ZERO  # VIEW: its tip
var arrow_vel := Vector3.ZERO  # VIEW: in flight its velocity; stuck, the way it points
var arrow_stuck := -1.0        # VIEW: -1 in flight, else s since it stopped (in the boards, the ice or a skater)
var arrow_in := -1             # VIEW: the skater it's stuck in (-1: the boards or the ice) ...
var arrow_off := Vector3.ZERO  # VIEW: ... and where, in that skater's own frame (x its right, z its forward)
# The Sorcerer's freeze (#159; Match._freeze): the puck itself carries the freeze (Puck.frozen); she only turns to it.
var cast_dir := Vector3.ZERO   # CAST: the way to the puck she froze (unit, on the ice)
var pull_t := -1.0             # VIEW: s her passive has been drawing the loose puck to her blade (#126); -1: not pulling
# The Sorcerer's mirrors (ticket 163; scripts/sim/mirrors.gd): plain data on her, so they go online and into replays
# with her other fields (the view: scripts/view/mirror_view.gd). Spots across the row: -1 left, 0 middle, +1 right.
var mirror_t := -1.0           # VIEW: s since the mirrors went up; -1: none showing (live or fading)
var mirror_spot := 0           # VIEW: the real one's spot (the left stick at the cast)
var mirror_side := Vector3.ZERO   # VIEW: the row's way, unit (her right as she faced the net at the cast)
var mirror_live := 0           # VIEW: the mirrors still up, a bit per spot (Mirrors.bit)
var mirror_pop := Vector3(-1.0, -1.0, -1.0)   # VIEW: s since the left / middle / right copy popped, -1: not fading
var mirror_seed := 0           # bots' guesses at which one is real (Mirrors.chase_spot), new each cast
# The Paladin's smite (#123; Match._smite_strike): the strike's light lives on him, so it goes online and into replays
# with his other fields (the view: scripts/view/smite_fx.gd).
var smite_t := -1.0            # VIEW: s since his stick struck the ice, -1: none showing (up to Match.SMITE_FX)
var smite_at := Vector3.ZERO   # VIEW: where the stick struck (Match.smite_spot): the pillar of light
var smite_c := Vector3.ZERO    # VIEW: the crack's centre, the strike point (#155; it was his middle): its edge is SMITE_R out
var holy_t := -1.0             # VIEW: s since his holy light began (#161: Y with the puck, Match._holy_light), -1: none;
                               # while it shows (up to Match.holy_time) nothing knocks him down, about or off the puck
# The Druid's roots and thorns (#141, #156; Match._roots_burst, Match._thorns): they live on him, so they go online and
# into replays with his other fields (the view: scripts/view/roots_line_fx.gd, the line; roots_fx.gd, round held feet).
var roots_from := Vector3.ZERO # VIEW: ROOTS: where the line of roots starts (his middle at the stamp), on the ice
var roots_at := Vector3.ZERO   # VIEW: ROOTS: where he points (he turns to it); after the burst, where the line ends
var roots_t := -1.0            # VIEW: s since the roots burst along the line, -1: none showing (up to Match.ROOTS_FX)
var roots_n := 0               # VIEW: how many skaters the last line of roots held
# Held by a Druid's roots (#156): its skates can't move, it stays on its feet (Skater.skate; Match._roots_burst).
var rooted := 0.0              # s it is still held
var root_t := -1.0             # VIEW: s since the vines took its feet, -1: none showing (up to root_for + Match.ROOTS_SINK)
var root_for := 0.0            # VIEW: how long that hold is, s
var root_by := -1              # the Druid whose roots hold it (while rooted; #301: floored, his hold ends)
var conc_t := -1.0             # VIEW: s since this skater was floored or killed with a spell up and it broke (#301, Match._conc_broken),
                               # -1: none (up to Match.CONC_FX; the cue: scripts/view/conc_fx.gd)
var thorn_t := -1.0            # VIEW: s since her thorns tangled a stick checker's stick, -1: none (up to Match.THORNS_FX)
var thorn_on := -1             # VIEW: whose stick they tangled
var thorn_at := Vector3.ZERO   # VIEW: where (the tangled blade, on the ice)
var tangled := false           # STICK: this stick check has already been tangled by thorns (once a check)
# The Rogue's smoke bomb, wrap-around and pickpocket (#174, #283; Match._smoke, Wraparound, Match._pickpocket): the bomb and its cloud
# live on him, so they go online and into replays with his other fields (the view: scripts/view/rogue_fx.gd).
var smoke_at := Vector3.ZERO   # VIEW: THROW: where the bomb will land (on the ice); after, the cloud's middle
var bomb_t := -1.0             # VIEW: s since the bomb left his hand, -1: none in the air (it lands at Match.bomb_time)
var bomb_from := Vector3.ZERO  # VIEW: where it left his hand
var smoke_t := -1.0            # VIEW: s since the cloud burst, -1: none (up to Match.SMOKE_LIFE)
var wrap_side := 0.0           # VIEW: WRAP: the post he wraps round, its x's sign (+1 / -1); 0: none
var wrap_t := -1.0             # VIEW: WRAP: s since the stick started round the post (the shot at Wraparound.REACH_T), -1: not yet
var pick_from := -1            # the carrier he last picked a puck from ...
var pick_cd := 0.0             # ... and how long before he can pick that one's pocket again (Match.PICK_AGAIN)
# The Cleric's holy shield (#175; Match._shield): the shield is the Paladin's holy light on the teammate (holy_t), so the
# same rules keep it; shield_by says it came from a Cleric (the view draws a bubble, not his glow).
var shield_by := -1            # VIEW: the Cleric whose shield this skater is in (while holy_t runs), -1: none
var bless_on := -1             # VIEW: BLESS: the teammate she is shielding (she turns to it)
var bless_at := Vector3.ZERO   # BLESS: where that teammate was as she cast
# The barbarian's blast (#160; Match._blast_arm, _blast_through): the charge and the fireball live on him, so they go
# online and into replays with his other fields (the view: scripts/view/blast_fx.gd).
var blast := false             # VIEW: his next shot is charged (Y with the puck): sparks on his blade
var blast_t := -1.0            # VIEW: s since his blast shot burst through a defender, -1: none showing (Match.BLAST_FX)
var blast_at := Vector3.ZERO   # VIEW: where (the puck as it went through)
# The Ranger's rocket and the Cleric's guided shot, armed (#198; Match._rocket_arm, _guide_arm): Y with the puck arms the
# next shot, as the blast does; on her, so they go online and into replays (the view: scripts/view/charge_fx.gd).
var rocket_armed := false      # VIEW: her next shot is the rocket (the Ranger): a green glow on her blade
var guide_armed := false       # VIEW: her next shot is guided (the Cleric): a gold glow on her blade
# The Druid's penguin (ticket 164; Match._penguin): on him, so it goes online and into replays with his other fields.
var penguin_t := 0.0           # VIEW: s left as the penguin (> 0: shifted; better stats, the penguin drawn)
var shift_t := -1.0            # VIEW: s since he last shifted either way (the puff), -1: none showing (Match.SHIFT_FX)
# The Monk's flurry and burst (#173; Match._flurry, Match._monk_burst): they live on him, so they go online and into
# replays.
var flurry_dir := Vector3.ZERO # VIEW: FLURRY: the way he faced as it began (the middle of the half circle, unit)
var burst_t := -1.0            # VIEW: s since his burst began (Y with the puck), -1: none; while it lasts (up to
                               # Match.MONK_BURST_TIME) his top speeds and stride are Match.MONK_BURST_SPEED times
var tip_t := -1.0             # VIEW: s since he last tipped a teammate's shot (his passive, Match._tips), -1: none
var tip_at := Vector3.ZERO    # VIEW: where the tip met the puck (its flash)
# Dangles (#218; Match._dangle_input): RB / Z with the puck moves the puck round the body. The puck sits on the blade at
# (hand_f, hand_z): hand_f across the body (m along right(), forehand positive: x stick_side), hand_z in front. Plain
# fields, so they go online and into replays.
var dangle := 0                # VIEW: the dangle under way (DANGLE_*), 0 none
var dangle_t := -1.0           # VIEW: s since it began, -1 none
var hand_f := HAND_F           # VIEW: the puck's spot across the body, m, forehand positive (blade())
var hand_z: float = CARRY_Z["medium"]           # VIEW: ... and in front of the skates, m
var dangle_f0 := HAND_F        # where the dangle's move started from ...
var dangle_z0: float = CARRY_Z["medium"]
var dangle_f1 := HAND_F        # ... and where it goes (the shield's side: dangle_f1's sign)
var dangle_z1: float = CARRY_Z["medium"]
var rb_t := -1.0               # s RB / Z has been held with the puck (a tap or the shield's hold), -1 not held
var rb_ls := Vector2.ZERO      # the left stick as RB went down, relative to the skater (x right, y down: up ahead)
var fake_t := -1.0             # s since this skater's meter ran out (the fake), -1 none (a fake into a dangle)
var sold_t := -1.0             # s since a fake sold a dangle (Match.FAKE_*): the next shot within FAKE_SHOT is read late

# The Dragon-Knight (#386; DragonKnight): his breath and armed shot live on him, so they go online and into replays.
var fire_armed := false        # VIEW: his next shot burns (Y with the puck)
var fire_out := false          # VIEW: his fire shot is burning in flight (Puck.fire is his)
var breath_t := -1.0           # VIEW: s since his fire breath began, -1: none (DragonKnight.BREATH_FX)
var breath_dir := Vector3.ZERO # VIEW: the way it goes (unit, on the ice)
var breath_hit := false        # it has landed
var scorch_t := 0.0            # VIEW: s left slowed by a Dragon-Knight's scorched ice, his legs aflame (anyone)
var singe_t := 0.0             # VIEW: s left slowed by his fire breath (#508), his legs aflame (anyone)
var stagger_t := 0.0           # VIEW: goalies: s left staggered by a fire puck it stopped (reads shots later)
var trail := PackedVector3Array()    # the fire trail's points behind him, on the ice (the host's sim only: not sent)
var trail_t := PackedFloat32Array()  # ... and when each was laid (Match._time)
# The Bulwark (#387; Bulwark).
var ward_t := 0.0              # VIEW: s left of his shield, 0: down
var ward_dir := Vector3.ZERO   # VIEW: the way it faces (unit, on the ice)
var storm_t := 0.0             # VIEW: s left of his blizzard (#476, Y with the puck), 0: none
var chill_t := 0.0             # VIEW: s left at half speed from a Bulwark's blizzard, frost at the skates (anyone)
var chill_by := -1             # whose blizzard that is
var absorb_t := 0.0            # VIEW: s left of the flash of a puck dying on his big body
# The Riftweaver (#389; Riftweaver).
var blink_t := -1.0            # VIEW: s since his blink, -1: none (Riftweaver.BLINK_FX)
var blink_from := Vector3.ZERO # VIEW: where he blinked from
var warp_in := false           # VIEW: a puck is swinging round him now (#460; counts each pass once)
# The Bard (#388; Bard).
var chord_t := 0.0             # s left of his power chord
var inspire := 0.0             # how much a Bard nearby lifts this skater's stats now (0.1: +10%; Bard.tick)
# The scorer's celebration (#433): which one, and the belly slide's dive. Plain fields, so they go online and into replays.
var cheer := CHEER_TEAM        # VIEW: CELEBRATE: CHEER_TEAM (the team's cheer), CHEER_SLIDE or CHEER_KNEE (Match._goal)
var cheer_t := -1.0            # VIEW: CHEER_SLIDE: s since he dived onto his belly, -1 still skating in

var cooldown := 0.0            # until the hit (or the deke) can be used again
var fooled := 0.0              # s a deke or a fake still keeps him from the stick check (Match._fooled)
var poke_cd := 0.0             # until the stick check (X, #77) can be used again
var charge_t := -1.0           # seconds the shoot button has been held (the meter is worked out from it), -1: not held
var pass_t := -1.0             # seconds A has been held with the puck, charging a pass (#86), -1: not charging
var faked := false             # the meter ran out: no throw until the button is let go
var no_pick := 0.0             # can't take the puck for this long (just released it, just lost it)
var hit_any := false           # CHECK / STICK: landed on someone (no miss stumble)
var stun := 0.0                # sluggish after a whiffed check or poke
var reel := 0.0                # s left staggered by a body check, on his feet: he can skate, nothing else (#505: Match.REEL)
var sprint_lock := false       # ran out of stamina: no sprint until it's back to SPRINT_BACK
var hold_t := 0.0              # a goalie holding the puck: seconds so far (a skater DOWN: how long it stays down)
var had_t := 0.0               # seconds this skater has had the puck (0 without it)

# Skating. Speeds build stride by stride: each push (half a stride cycle) is a pulse of thrust along the way the skater
# wants to go, strongest mid-push. The pulse's mean is the class's push (m/s/s), falling off toward the top speed. Off
# the stick the skater glides: ice friction only. The way it moves turns toward the stick by carving: the turn's
# sideways pull is at most CARVE (x the class's turn / 2.8), so a fast skater turns wide and a slow one nearly on the
# spot. A stick pushed back against the way it's going (past REVERSE) brakes with the edges first, then turns.
const GLIDE_DRAG := 0.55       # m/s/s on the ice with no push
const AIR_DRAG := 0.004        # x v^2
const CARVE := 17.0            # m/s/s of sideways pull at most (x turn / 2.8)
const CARVE_COST := 0.9        # m/s/s of speed lost carving at full pull
const PIVOT := 9.0             # rad/s the body turns at a standstill
const REVERSE := 2.0           # rad (115 degrees): a stick this far from the motion brakes first
const REVERSE_BRAKE := 11.0    # m/s/s (x the class's "reverse", #285)
const STOP_DECEL := {"heavy": 13.0, "medium": 17.0, "light": 20.0, "goalie": 25.0, "ranger": 18.0,
	"paladin": 13.0, "sorcerer": 19.0, "druid": 17.5, "cleric": 19.0,
	"rogue": 19.5, "monk": 18.0, "dragon": 13.0, "bulwark": 12.5, "riftweaver": 19.0, "bard": 20.0}
const STRIDE_RATE := 1.8       # stride cycles a second at a standstill: short, quick steps (ticket 442; it was 1.05) ...
const BEAT := 1.05             # the pulses' cycles a second at a standstill
const BEAT_TOP := 1.45         # ... and at the top speed: as they were, so he skates the same (no Vector2: it rounds them)
const STRIDE_RATE_TOP := 1.25  # ... and at the top speed, long strides (it was 1.45; sprinting x 1.15)
const PUCK_SLOW := 0.93        # top speeds with the puck on the stick
const SPRINT_DRAIN := 0.3      # stamina a second (/ the class's stamina)
const STAMINA_BACK := 0.16     # a second
const SPRINT_BACK := 0.3       # out of breath: no sprint again until this much is back
# The scorer's celebrations (#433, the owner: "one will be skating towards center ice and sliding on the belly like a
# penguin. the other is dropping to one knee and pumping a fist"). Match._goal picks one by the match's goals.
# The belly slide (Theo Fleury's 1991 overtime slide, Ovechkin's at goal 895): a few hard strides toward centre ice,
# a dive, then the long slide on the belly. He dives once the slide would carry him to centre ice (or at SLIDE_RUN_MAX),
# never before SLIDE_RUN_MIN; on the belly the ice slows him SLIDE_DRAG. The knee (Ovechkin's one-knee fist pump): down
# on one knee at once, gliding a few metres on it (KNEE_DRAG) while the fist pumps (the clip's alone). Claude's numbers.
enum { CHEER_TEAM, CHEER_SLIDE, CHEER_KNEE }
const SLIDE_RUN_MIN := 0.5     # s of skating in before he can dive
const SLIDE_RUN_MAX := 1.5     # s: he dives by here wherever he is (the slide fits the GOAL_TIME pause)
const SLIDE_TURN := 3.2        # rad/s his way comes round toward centre ice
const SLIDE_LUNGE := 0.8       # m/s the dive adds
const SLIDE_DRAG := 2.2        # m/s/s on the belly
const KNEE_DRAG := 3.5         # m/s/s on one knee
# #443 (Sean): winding up a wrist shot or a snap he skates on the way he was going, body and all, and shoots across it,
# forehand or backhand, turning only as far as an aim further round than this needs. "After the "great shot" indicator on
# the meter, the player's model should rotate around to square up with the puck": the slap's from there (square_up).
const SHOT_SIDE := 1.75        # rad (100 degrees) off the way he goes
const BODY_TURN := 7.0         # rad/s the body turns to face the way it's going (or the aim, winding up)
# Backwards skating (#216, the owner: "is there a way we could add backwards skating next? do we have any free
# buttons?", then RB, "sure"; without the puck only: rb_backward). Held, the body turns to face the other team's end, whichever way
# it faced (#344, the owner: "Skate backwards should have the player face the opponents side of the ice ... staying
# between the puck and the goal so you can still check and poke": back_way; a shot's or a pass's wind-up still turns it
# to the aim, as forwards), and the left stick pushes the skater any way, back, sideways or forwards, without turning it:
# no carving, the velocity eased toward the stick's way at BACK_TOP of the class's top speed. Claude's numbers:
const BACK_TOP := 0.65         # x the class's top speed: a Barbarian 6.4 m/s, a Sniper 6.5, a Dangler 7.15
const BACK_PUSH := 0.45        # x the class's push, m/s/s, steady (forwards it falls off toward the top): slower off the mark
const BACK_OVER := 3.0         # m/s/s: going faster than BACK_TOP (say, from a forward rush) it eases down this fast
                               # along the stick's way, as forwards over the top; it brakes harder against the stick
const BACK_TURN := 9.0         # rad/s the body turns to back_way (#344; BODY_TURN else): half a turn in 0.35 s, speed kept
const BACK_LEAN := 0.87        # rad (50 degrees): the most it turns off straight up-ice toward a puck up-ice of it
const BACK_LEAN_FADE := 1.5    # m: a puck gone by it is turned to less and less, this far past it not at all, so the body
                               # doesn't flip as the puck crosses level with it, and still faces one in reach beside it
const BACK_LEAN_NEAR := 0.6    # m up-ice: a puck nearer (or past it) is turned to as if this far up: one at its feet doesn't swing it
const BACK_FRONT := -0.05      # cos of the widest angle off straight up-ice (not off the lean) that counts as in front
                               # (straight sideways does): a check or stick check aimed further round, at its own end, goes
                               # ahead instead (back_front, move_way)
# No sprint going backwards: RT / Shift does nothing and costs no stamina while it's held (Claude's pick).
# Where the puck rides on the blade when no dangle has moved it (#218: blade(); the numbers blade() always had).
const HAND_F := 0.35           # m across toward the stick side (the forehand)
# m in front, by size (#511, Sean: the sticks went into the bodies of some; further out, the stick lies nearer the 35
# degrees to the ice of a player's: 0.85 for everyone before). The models are built to it: tools/skaters/build_all.py reads it here.
const CARRY_Z := {"light": 0.80, "medium": 1.05, "heavy": 1.15, "goalie": 0.85}
# The dangles (#218; Match._dangle_input, the numbers there). 0 none.
const DANGLE_TOE := 1          # toe drag: RB tapped with the left stick back
const DANGLE_ACROSS := 2       # puck across: RB tapped with the stick to a side (or centred)
const DANGLE_SHIELD := 3       # puck shield: RB held
const DANGLE_LEGS := 4         # between the legs: RB tapped with the stick ahead (the Dangler and the Rogue only)
const DANGLE_NAMES := ["", "toe_drag", "across", "shield", "legs"]
const FACE_STILL := 3.0        # m/s (#360): a bot nearly this still stands the way Intent.face says (ready for a feed)


## The match's end of a tick (#312): a wait that began in it is cut by the cards' boon.
func quicken() -> void:
	for w in [["ability_cd", "wait"], ["poke_cd", "hands"], ["cooldown", "hands"]]:
		var left: float = get(w[0])
		if left > float(_waits.get(w[0], 0.0)) + 0.001 and boon.has(w[1]):
			left *= float(boon[w[1]])
			set(w[0], left)
		_waits[w[0]] = left


func stats() -> Dictionary:
	var st := _own_stats()
	return st if inspire <= 0.0 else Bard.lifted(st, inspire)   # #388: a Bard's song nearby


func _own_stats() -> Dictionary:
	if not form.is_empty():
		return form["penguin" if penguin_t > 0.0 else "own"]   # #306: a tournament team's strength
	if penguin_t > 0.0:
		return penguin_stats(role)
	return ROLES[role]


## The class's stats as the Druid's penguin (ticket 164): PENGUIN_STATS times PENGUIN_BOOST, the rest as they are.
static func penguin_stats(p_role: String) -> Dictionary:
	if not _penguin_roles.has(p_role):
		var d: Dictionary = (ROLES[p_role] as Dictionary).duplicate()
		for k in PENGUIN_STATS:
			if d.has(k):
				d[k] = float(d[k]) * PENGUIN_BOOST
		_penguin_roles[p_role] = d
	return _penguin_roles[p_role]


func weight() -> float:
	return float(stats()["weight"])


## The look drawn now: the penguin while the Druid is shifted (ticket 164), else his own skin (#361).
func drawn_look() -> String:
	return String(PENGUIN_LOOKS.get(look, drawn_skin())) if penguin_t > 0.0 else drawn_skin()


## The skater's own model (#361): its skin (Skins), or its look when it has none set.
func drawn_skin() -> String:
	return skin if skin != "" else look


## The body check's size class (#75): heavy 2, medium 1, light 0.
func size() -> int:
	return int(ROLES[role]["size"])


## The weight a class plays at (#115: classes within weights): "heavy", "medium", "light" (or "goalie"), from its size.
static func weight_of(p_role: String) -> String:
	if p_role == "goalie" or not ROLES.has(p_role):
		return p_role
	return ["light", "medium", "heavy"][clampi(int(ROLES[p_role]["size"]), 0, 2)]


## How far in front of the skates the puck rides on this skater's blade, m, no dangle moving it (CARRY_Z).
func carry_z() -> float:
	return float(CARRY_Z.get(weight_of(role), 0.85))


func top_speed(sprinting: bool) -> float:
	var st := stats()
	var t := float(st["sprint"] if sprinting else st["top"])
	if burst_t >= 0.0:
		t *= Match.MONK_BURST_SPEED     # the Monk's burst (#173)
	if dangle == DANGLE_SHIELD and has_puck and rb_t >= 0.0:
		t *= Match.shield_slow(role)    # the puck shield (#218): slower carrying it on the far side
	t *= Kits.speed_k(self)           # #386 on: the December classes' slows and boosts
	return t * (PUCK_SLOW if has_puck else 1.0)


## Moves the skater one tick from its intent: strides, carves, glides, stops; stamina. Match handles the states it
## starts (checks, dekes ...) and contact; this is the legs. `events` gets "stride" and "stop". `puck`: where the puck is
## (skating backwards turns toward it, back_way); left out, straight up-ice.
func skate(it: Intent, dt: float, events: Array, puck := Vector3.INF) -> void:
	state_t += dt
	cooldown = maxf(cooldown - dt, 0.0)
	fooled = maxf(fooled - dt, 0.0)
	ability_cd = maxf(ability_cd - dt, 0.0)
	poke_cd = maxf(poke_cd - dt, 0.0)
	pick_cd = maxf(pick_cd - dt, 0.0)
	no_pick = maxf(no_pick - dt, 0.0)
	stun = maxf(stun - dt, 0.0)
	reel = maxf(reel - dt, 0.0)
	wobble = maxf(wobble - dt, 0.0)
	# Held by roots (#156): knocked down or out of play, the vines let go (and #177: lit by holy light, a Paladin's or a
	# Cleric's shield, he shrugs them off); else no skating this tick (below) and the vines stop it.
	if rooted > 0.0 and (state == State.DOWN or state == State.GETUP or state == State.PINNED or out_of_play() or holy()):
		rooted = 0.0
	var held := rooted > 0.0
	rooted = maxf(rooted - dt, 0.0)
	_skate(it, dt, events, held, puck)
	if held:
		vel = vel.move_toward(Vector3.ZERO, Match.ROOTS_STOP * dt)
	if reel > 0.0:       # (staggered, he is catching his feet: no stride drawn, HitReact steps for him)
		push = 0.0
		crossover = false


func _skate(it: Intent, dt: float, events: Array, held: bool, puck: Vector3) -> void:
	var st := stats()
	var v := vel.length()
	var heading := vel / v if v > 0.05 else forward()
	var want := it.move
	want.y = 0.0
	var amount := clampf(want.length(), 0.0, 1.0)
	if amount < 0.2:
		amount = 0.0
	else:
		want = want.normalized()
	var turn_to := want if amount > 0.0 else Vector3.ZERO   # held by roots (#156): it can't skate, but it can still turn
	if held:
		amount = 0.0
	if state == State.DOWN or state == State.GETUP or state == State.CELEBRATE or state == State.PINNED or out_of_play():
		amount = 0.0
	# Backwards (#216): held without the puck, while skating, stopping or in a shot's follow-through; never a goalie, never
	# one held by roots (#156: its skates can't move, so it can't skate backwards either; it just turns).
	backward = rb_backward(it) and not is_goalie() and not held \
			and (state == State.SKATE or state == State.STOP or state == State.SHOOT)
	# Where RB turns the body (#344): also through the moves made with it held (a stick check, a kneel), and held by roots.
	var back := back_way(puck) if rb_backward(it) and not is_goalie() else Vector3.ZERO
	var aimed := want     # where a swing's or a smite's wind-up turns: the stick's way, or ahead with it behind him (move_way)
	if back != Vector3.ZERO and not back_front(want):
		aimed = back
	# Sprinting and stamina (no sprint backwards, #216).
	var sprinting := it.sprint and amount > 0.0 and not sprint_lock and state == State.SKATE and not backward
	if sprinting:
		stamina = maxf(stamina - SPRINT_DRAIN / float(st["stamina"]) * dt, 0.0)
		if stamina <= 0.0:
			sprint_lock = true
	else:
		stamina = minf(stamina + STAMINA_BACK * float(boon.get("breath", 1.0)) * dt, 1.0)   # (#312: the bellows)
		if stamina >= SPRINT_BACK:
			sprint_lock = false
	var top := top_speed(sprinting)
	if slap_t >= 0.0:
		# The slap shot's wind-up (#217): the stick drawn back, it slows to SLAP_SLOW of its top speed, braking hard.
		top *= Match.SLAP_SLOW
		if v > top:
			v = maxf(v - Match.SLAP_BRAKE * dt, top)
			vel = heading * v
	if scorch_t > 0.0 or singe_t > 0.0:     # #456, #508: a Dragon-Knight's scorched ice or breath: a share of its speed gone, gliding too
		v = DragonKnight.bite(self, v, back_top() if backward else top if amount > 0.0 else top_speed(true), dt)
		vel = heading * v
		if DragonKnight.biting(self):
			top = minf(top, maxf(v, 1.0))   # (no push while it bites, or skating would win the speed straight back)
	if chill_t > 0.0:      # #476: caught in a Bulwark's blizzard: braked to half its top speed, gliding too
		v = Bulwark.chilled(self, v, back_top() if backward else top if amount > 0.0 else top_speed(true), dt)
		vel = heading * v
	push = 0.0
	crossover = false
	var turn_rate := float(st["turn"]) / 2.8
	# The hockey stop.
	if it.stop and state == State.SKATE and v > 2.0 and reel <= 0.0:
		set_state(State.STOP)
		events.append({"kind": "stop", "who": id, "power": clampf(v / float(st["top"]), 0.0, 1.0)})
	if state == State.STOP:
		v = maxf(v - float(STOP_DECEL[role]) * dt, 0.0)
		vel = heading * v
		if v < 0.6 or not it.stop:
			set_state(State.SKATE)
		_turn_face(_face_target(it, heading, want, amount, back), back, dt)
		lean = move_toward(lean, 0.0, dt * 4.0)
		return
	if state == State.CELEBRATE and cheer != CHEER_TEAM:
		_cheer(dt, st, heading, v, events)
		return
	if state == State.DOWN or out_of_play():
		# Sliding on the ice after a hit (or headless, #63; what's left of an explode just stops, #75).
		v = maxf(v - 6.0 * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		return
	if state == State.GETUP:
		vel = vel.move_toward(Vector3.ZERO, 8.0 * dt)
		return
	if state == State.BLOCK or state == State.BLOCK_UP:
		# The block (#154): down on one knee it glides to a stop fast and only turns slowly, toward the stick (a person
		# turns to face the shooter; a bot points it at him). Getting up: the drag, no turning. RB held (#216: skating
		# backwards, facing the play) turns it, as slowly, to back_way instead (#344): kneeling out of a backwards skate it
		# doesn't turn its back to the shooter as the stick still points back (Claude's pick); up again, RB still held
		# skates backwards.
		v = maxf(v - Match.BLOCK_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		lean = move_toward(lean, 0.0, dt * 4.0)
		if state == State.BLOCK and back != Vector3.ZERO:
			_turn_body(back, dt, Match.BLOCK_TURN)
		elif state == State.BLOCK and amount > 0.0:
			facing = wrapf(rotate_toward(facing, atan2(want.x, want.z), Match.BLOCK_TURN * dt), -PI, PI)
		return
	if state == State.PINNED:
		# Checked into the boards (#76): carried the last bit into them (the boards stop it, Match._move_bodies), then
		# held there.
		vel = vel.move_toward(Vector3.ZERO, Match.PIN_DRAG * dt)
		lean = move_toward(lean, 0.0, dt * 4.0)
		return
	if state == State.SWING:
		# The bat swing (#63): the ice carries it on, slowing; in the wind-up it can still turn toward the stick, slowly
		# (Match.SWING_TURN), then it's committed to where it swings.
		v = maxf(v - Match.SWING_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		lean = move_toward(lean, 0.0, dt * 4.0)
		if state_t < Match.SWING_WINDUP and amount > 0.0:
			facing = wrapf(rotate_toward(facing, atan2(aimed.x, aimed.z), Match.SWING_TURN * dt), -PI, PI)
		return
	if state == State.SMITE:
		# The Paladin's smite (#123): feet planted for the slam, the ice carries him on, slowing; in the wind-up he can
		# still turn toward the stick, slowly (Match.SMITE_TURN).
		v = maxf(v - Match.SMITE_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		lean = move_toward(lean, 0.0, dt * 4.0)
		if state_t < Match.SMITE_WINDUP and amount > 0.0:
			facing = wrapf(rotate_toward(facing, atan2(aimed.x, aimed.z), Match.SMITE_TURN * dt), -PI, PI)
		return
	if state == State.ROOTS:
		# The Druid's roots (#141, #156): he glides on, slowing a little, and turns to face the way he points (roots_at).
		v = maxf(v - Match.ROOTS_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		lean = move_toward(lean, 0.0, dt * 4.0)
		var tr := Vector3(roots_at.x - pos.x, 0.0, roots_at.z - pos.z)
		if tr.length() > 0.3:
			facing = wrapf(rotate_toward(facing, atan2(tr.x, tr.z), Match.ROOTS_TURN * dt), -PI, PI)
		return
	if state == State.BOW:
		# The Ranger's arrow (#115): the ice carries it on, slowing a little; it turns to face where it aims (bow_at).
		v = maxf(v - Match.BOW_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		lean = move_toward(lean, 0.0, dt * 4.0)
		var to := Vector3(bow_at.x - pos.x, 0.0, bow_at.z - pos.z)
		if to.length() > 0.3:
			facing = wrapf(rotate_toward(facing, atan2(to.x, to.z), Match.BOW_TURN * dt), -PI, PI)
		return
	if state == State.THROW:
		# The Rogue's smoke bomb (#174): he glides on, slowing a little, and turns toward where it will land.
		v = maxf(v - Match.SMOKE_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		lean = move_toward(lean, 0.0, dt * 4.0)
		var tt := Vector3(smoke_at.x - pos.x, 0.0, smoke_at.z - pos.z)
		if tt.length() > 0.3 and state_t < Match.SMOKE_THROW:
			facing = wrapf(rotate_toward(facing, atan2(tt.x, tt.z), Match.SMOKE_TURN * dt), -PI, PI)
		return
	if state == State.BLESS:
		# The Cleric's shield (#175): she glides on, slowing a little, and turns to the teammate she shields.
		v = maxf(v - Match.BLESS_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		lean = move_toward(lean, 0.0, dt * 4.0)
		var tb := Vector3(bless_at.x - pos.x, 0.0, bless_at.z - pos.z)
		if tb.length() > 0.3:
			facing = wrapf(rotate_toward(facing, atan2(tb.x, tb.z), Match.BLESS_TURN * dt), -PI, PI)
		return
	if state == State.CAST:
		# The Sorcerer's freeze (#159): the ice carries her on, slowing; she turns to face the puck she froze.
		v = maxf(v - Match.CAST_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		lean = move_toward(lean, 0.0, dt * 4.0)
		if cast_dir != Vector3.ZERO:
			facing = wrapf(rotate_toward(facing, atan2(cast_dir.x, cast_dir.z), Match.CAST_TURN * dt), -PI, PI)
		return
	if state == State.WRAP:
		return                 # the Rogue's wrap-around (#283): Wraparound.step carries him along its path
	if state == State.CHECK or state == State.DEKE or state == State.STICK \
			or state == State.FLURRY:   # (the Monk's flurry, #173: he glides on as in a stick check)
		# Match set the move's velocity when it began; the ice carries it.
		v = maxf(v - GLIDE_DRAG * 2.0 * dt, 0.0)
		if state == State.DEKE and state_t > Match.DEKE_TIME * Match.DEKE_OUT and deke_head != Vector3.ZERO:
			# The jog's second half: the path comes back to the way it was going, straight by the end (#42).
			var left := maxf(Match.DEKE_TIME - state_t, dt)
			heading = heading.rotated(Vector3.UP, heading.signed_angle_to(deke_head, Vector3.UP) * minf(1.0, dt / left))
		vel = heading * v if v > 0.0 else Vector3.ZERO
		push = 0.6 if state == State.CHECK else 0.3
		# the deke keeps the shoulders square up the ice; the flurry keeps them on flurry_dir (#173)
		if state != State.DEKE and state != State.FLURRY:
			# RB held (#344): he faces up-ice through it, sliding back as he pokes; a check lunging ahead or to a side faces
			# its lunge, but one thrown back off its target doesn't turn him round
			if back != Vector3.ZERO and not (state == State.CHECK and back_front(heading)):
				_turn_body(back, dt, BACK_TURN)
			else:
				_turn_body(heading, dt)
		elif state == State.FLURRY and back != Vector3.ZERO:
			_turn_body(flurry_dir, dt, BACK_TURN)   # (RB and Y at once: he jabs up-ice, so the shoulders come round to it)
		return
	var slow := 0.55 if stun > 0.0 else 1.0
	if backward:
		_skate_back(want, amount, slow, dt, events)
		_turn_face(_face_target(it, heading, want, amount, back), back, dt)
		return
	var drag := GLIDE_DRAG + AIR_DRAG * v * v
	if amount > 0.0 and (state == State.SKATE or state == State.SHOOT):
		var ang := heading.signed_angle_to(want, Vector3.UP) if v > 0.5 else 0.0
		if v > 3.0 and absf(ang) > REVERSE:
			# Stick pulled back against the run: dig the edges in first.
			v = maxf(v - REVERSE_BRAKE * float(st.get("reverse", 1.0)) * slow * dt, 0.0)
			vel = heading * v
			lean = move_toward(lean, 0.0, dt * 4.0)
		else:
			# Carve the motion round toward the stick: the sideways pull is capped, so the turn is wider the faster it goes.
			if v > 0.5:
				var max_rate := CARVE * turn_rate / maxf(v, 1.0)
				var rate := minf(max_rate, PIVOT * turn_rate)
				var step := clampf(ang, -rate * dt, rate * dt)
				heading = heading.rotated(Vector3.UP, step)
				var pull := absf(step / dt) * v / (CARVE * turn_rate)
				v = maxf(v - CARVE_COST * pull * dt, 0.0)
				lean = move_toward(lean, clampf(-signf(ang) * pull * 1.1, -1.0, 1.0), dt * 5.0)
				crossover = pull > 0.7 and v > 4.0
			else:
				heading = want
				lean = move_toward(lean, 0.0, dt * 4.0)
			# The stride: pulses of thrust, half a cycle each, mean = the class's push falling off toward the top.
			var rate_c := lerpf(STRIDE_RATE, STRIDE_RATE_TOP, clampf(v / top, 0.0, 1.0)) * (1.15 if sprinting else 1.0)
			var before := stride
			stride = fmod(stride + dt * rate_c, 1.0)
			if (before < 0.5 and stride >= 0.5) or stride < before:
				events.append({"kind": "stride", "who": id, "foot": 1.0 if stride >= 0.5 else -1.0, "power": amount})
			beat = fmod(beat + dt * lerpf(BEAT, BEAT_TOP, clampf(v / top, 0.0, 1.0)) * (1.15 if sprinting else 1.0), 1.0)
			var half := fmod(beat * 2.0, 1.0)
			var pulse := 0.35 + 1.3 * sin(PI * half) * sin(PI * half)    # mean 1
			var room := clampf(1.0 - v / top, 0.0, 1.0)
			var thrust := float(st["push"]) * (1.25 if sprinting else 1.0) * amount * slow * maxf(room, 0.0) * pulse
			if burst_t >= 0.0:
				thrust *= Match.MONK_BURST_SPEED   # the Monk's burst (#173): the stride too, not just the top
			if v > top:
				thrust = 0.0
				v = maxf(v - 3.0 * dt, top)
			v += thrust * dt
			v = maxf(v - drag * 0.3 * dt, 0.0)
			push = clampf(amount * (0.3 + 0.7 * room) + (0.2 if sprinting else 0.0), 0.0, 1.0)
			vel = heading * v
	else:
		# Gliding.
		v = maxf(v - drag * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		lean = move_toward(lean, 0.0, dt * 3.0)
	if held and (turn_to != Vector3.ZERO or back != Vector3.ZERO) and charge < 0.0 and not one_timer and swing_t < 0.0 and pass_charge < 0.0:
		# held by roots (#156): the feet stay, the body turns the way the stick points (RB held, #344: to back_way)
		_turn_face(turn_to if back == Vector3.ZERO else back, back, dt)
		return
	_turn_body(_face_target(it, heading, want, amount, back), dt)


## Which way the body should face: the aim while winding up (a shot or, #86, a pass on A: so the pass's frame, the
## skater's, doesn't swing round after the left stick as it charges) or waiting for a one-timer, else the way it's
## going (the stick's way when nearly still). Skating backwards (#216, #344): `back`, its back_way.
func _face_target(it: Intent, heading: Vector3, want: Vector3, amount: float, back: Vector3) -> Vector3:
	var up := one_timer or swing_t >= 0.0     # #348: the stick back, or coming through
	if state == State.SHOOT and shot_kind == Match.SLAP and swing_t < 0.0:
		return forward()                      # (#443: he sees a slap through before he turns back to the way he goes)
	if slap_t >= 0.0 or (charge >= 0.0 and has_puck and not up):
		var to := Vector3(it.aim.x, 0.0, it.aim.z)
		if it.aim == Vector3.ZERO:
			to = (slap_target if slap_t >= 0.0 else it.target) - pos if slap_t >= 0.0 or it.target != Vector3.ZERO else Vector3.ZERO
			to.y = 0.0
		if to.length() > 0.1:
			to = to.normalized()
			if square_up():
				return to
			var on := heading if vel.length() > 1.0 else want if amount > 0.0 else forward()
			var off := on.signed_angle_to(to, Vector3.UP)
			return on if absf(off) <= SHOT_SIDE else on.rotated(Vector3.UP, off - signf(off) * SHOT_SIDE)
	if (charge >= 0.0 or up or pass_charge >= 0.0) and it.aim != Vector3.ZERO:
		var a := Vector3(it.aim.x, 0.0, it.aim.z)
		if a.length() > 0.1:
			return a.normalized()
	if it.face != Vector3.ZERO and (up or not it.shoot and vel.length() < FACE_STILL):
		return it.face.normalized()       # #343: a bot waiting for it, open to the puck and the net (#360: or ready for one, nearly still, the stick not back yet)
	if (charge >= 0.0 or up) and it.target != Vector3.ZERO:
		var b := it.target - pos
		b.y = 0.0
		if b.length() > 0.1:
			return b.normalized()
	if backward:
		return back
	if vel.length() > 1.0:
		return heading
	if amount > 0.0:
		return want
	return forward()


## Past the GREAT band he is winding up a slap (#443): he squares up to it, always on his forehand.
func square_up() -> bool:
	return slap_t >= 0.0 or charge_t >= (Match.PERFECT[Match.WRIST] as Vector2).y


## Backwards (#216): no carving; the velocity eases toward the stick's way at BACK_TOP of the top speed, BACK_PUSH of the
## class's push a second (slowed by a stun as forwards). Over BACK_TOP (from a forward rush) it eases down along the
## stick's way at BACK_OVER. The stride runs as forwards (the view plays it in reverse); off the stick it glides.
func _skate_back(want: Vector3, amount: float, slow: float, dt: float, events: Array) -> void:
	var btop := back_top()
	var v := vel.length()
	lean = move_toward(lean, 0.0, dt * 4.0)
	if amount <= 0.0:
		v = maxf(v - (GLIDE_DRAG + AIR_DRAG * v * v) * dt, 0.0)
		vel = vel.normalized() * v if v > 0.0 else Vector3.ZERO
		return
	var goal := want * amount * btop
	var rate := float(stats()["push"]) * BACK_PUSH
	if vel.dot(want) < 0.0:      # (#344) RB in an up-ice rush, the stick back: it brakes as hard as it does forwards, then backs off
		rate = maxf(rate, REVERSE_BRAKE * float(stats().get("reverse", 1.0)) * amount)
	var nv := vel.move_toward(goal, rate * slow * dt)
	if v > btop and vel.dot(want) > 0.0 and nv.length() < v - BACK_OVER * dt:
		nv = nv.normalized() * (v - BACK_OVER * dt)   # too fast to push on: it eases down, as over the top forwards
	vel = nv
	var room := clampf(1.0 - vel.length() / btop, 0.0, 1.0)
	var before := stride
	stride = fmod(stride + dt * lerpf(STRIDE_RATE, STRIDE_RATE_TOP, 1.0 - room), 1.0)
	beat = fmod(beat + dt * lerpf(BEAT, BEAT_TOP, 1.0 - room), 1.0)
	if (before < 0.5 and stride >= 0.5) or stride < before:
		events.append({"kind": "stride", "who": id, "foot": 1.0 if stride >= 0.5 else -1.0, "power": amount})
	push = clampf(amount * (0.3 + 0.7 * room), 0.0, 1.0)


## Whether RB / Z (Intent.backward) skates this skater backwards now (#216): only without the puck. The owner: RB
## with the puck is the dangle button (#218: "and this one for when you have the puck. leave RB as the skate backwards
## button otherwise for now"). With the puck RB dangles (Match._dangle_input: a tap by the left stick's way, a hold the
## shield) and the skater skates forwards as usual; picking the puck up while RB is held goes back to normal skating
## at once (Claude's pick), and the hold only counts as a dangle from a fresh press (Match._dangle_input).
func rb_backward(it: Intent) -> bool:
	if not it.backward:
		return false
	if has_puck:
		return false      # RB with the puck: the dangles' (#218, Match._dangle_input)
	return true


## Which way a skater with RB held faces (#344, the owner: "Skate backwards should have the player face the opponents
## side of the ice"): straight at the end his team attacks, turned up to BACK_LEAN toward the puck (at `puck`;
## Vector3.INF: none known) when it's up-ice of him, so he squares up to who brings it; never his own end. Once it's past
## him he turns back to straight up-ice over BACK_LEAN_FADE. One rule for people and bots.
func back_way(puck: Vector3) -> Vector3:
	var sg := Rink.attack_sign(team)
	var off := 0.0
	if puck.is_finite():
		var ahead := (puck.z - pos.z) * sg
		off = clampf(atan2(puck.x - pos.x, maxf(ahead, BACK_LEAN_NEAR)), -BACK_LEAN, BACK_LEAN) * smoothstep(-BACK_LEAN_FADE, 0.0, ahead)
	return Vector3(sin(off), 0.0, cos(off) * sg)


## Does `way` (flat, unit length) point up-ice or sideways (true), or back at his own end: BACK_FRONT, off straight up-ice
## whichever way he leans, so no check made with RB held goes at his own net, and none up-ice is turned away (#344).
func back_front(way: Vector3) -> bool:
	return way.z * Rink.attack_sign(team) > BACK_FRONT


## Where a move goes (a body check, a stick check, a swing, a smite): the left stick, or the way he faces with it centred.
## RB held without the puck (#344): the stick usually points at his own net then, so one pointing at his own end
## (back_front) counts as centred, and centred is back_way, where he is turning to face even if he isn't there yet. A stick
## pointing up-ice or to a side aims the move as ever.
func move_way(it: Intent, puck: Vector3) -> Vector3:
	var mv := Vector3(it.move.x, 0.0, it.move.z)
	var way := mv.normalized() if mv.length() > 0.2 else Vector3.ZERO
	if rb_backward(it) and not is_goalie():
		var back := back_way(puck)
		return way if way != Vector3.ZERO and back_front(way) else back
	return way if way != Vector3.ZERO else forward()


## The top speed going backwards (#216): BACK_TOP of the forward one without the sprint (the Monk's burst counts as
## forwards).
func back_top() -> float:
	return top_speed(false) * BACK_TOP


## The scorer's own celebration (#433; Match._goal): the belly slide skates in toward centre ice, then dives and slides
## (cheer_t); the knee glides on, slowing. No input moves him: it's the sim's, so cameras and online games see it.
func _cheer(dt: float, st: Dictionary, heading: Vector3, v: float, events: Array) -> void:
	lean = move_toward(lean, 0.0, dt * 4.0)
	push = 0.0
	crossover = false
	if cheer == CHEER_KNEE:
		v = maxf(v - KNEE_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		return
	if cheer_t >= 0.0:
		cheer_t += dt
		v = maxf(v - SLIDE_DRAG * dt, 0.0)
		vel = heading * v if v > 0.0 else Vector3.ZERO
		return
	# Skating in: the way he goes comes round to centre ice (slowing while it's far round), striding hard.
	var to := Vector3(-pos.x, 0.0, -pos.z)
	var dist := to.length()
	var want := to / dist if dist > 0.5 else heading
	var ang := heading.signed_angle_to(want, Vector3.UP)
	heading = heading.rotated(Vector3.UP, clampf(ang, -SLIDE_TURN * dt, SLIDE_TURN * dt))
	var top := top_speed(false)
	if absf(ang) > PI * 0.5 and v > 3.0:
		v = maxf(v - REVERSE_BRAKE * 0.5 * dt, 0.0)
	else:
		v = minf(v + float(st["push"]) * maxf(1.0 - v / top, 0.3) * dt, maxf(v, top))
	var before := stride
	stride = fmod(stride + dt * STRIDE_RATE_TOP, 1.0)
	beat = fmod(beat + dt * BEAT_TOP, 1.0)
	if (before < 0.5 and stride >= 0.5) or stride < before:
		events.append({"kind": "stride", "who": id, "foot": 1.0 if stride >= 0.5 else -1.0, "power": 1.0})
	push = 1.0
	vel = heading * v
	_turn_body(heading, dt)
	var reach := v * v / (2.0 * SLIDE_DRAG)    # how far the slide would carry him
	if state_t >= SLIDE_RUN_MAX or (state_t >= SLIDE_RUN_MIN and absf(ang) < 0.5 and reach >= dist - 1.0):
		cheer_t = 0.0
		push = 0.0
		vel = heading * (v + SLIDE_LUNGE)


## Not while a hit has hold of him (#505): thrown back he slides facing the one who hit him, and a checker coming off
## his man keeps his shoulders to him. (Both used to spin round to the way they slid.)
func _turn_body(to: Vector3, dt: float, rate := BODY_TURN) -> void:
	if to.length_squared() < 0.01 or thrown_back() or (state == State.CHECK and hit_any):
		return
	var want := atan2(to.x, to.z)
	facing = rotate_toward(facing, want, rate * dt)
	facing = wrapf(facing, -PI, PI)


## Turn toward `to`, at the backwards pivot's rate if that is `back` (#344), else (an aim's wind-up) as ever.
func _turn_face(to: Vector3, back: Vector3, dt: float) -> void:
	_turn_body(to, dt, BACK_TURN if back != Vector3.ZERO and to == back else BODY_TURN)


func forward() -> Vector3:
	return Vector3(sin(facing), 0.0, cos(facing))


## The skater's own right (forward x up): at facing 0 (looking along +z) that's -x.
func right() -> Vector3:
	return Vector3(-cos(facing), 0.0, sin(facing))


## Where the puck sits on this skater's stick blade (in front, a little to the shooting side).
func blade() -> Vector3:
	# (hand_f, hand_z): HAND_F, carry_z() unless a dangle moved the puck round the body (#218)
	var off := forward() * hand_z + right() * hand_f * stick_side
	if state == State.DEKE:
		# Out on the blade toward the move and back (#44: the hand never changes, the puck does the moving): wide on the
		# forehand, DEKE_REACH past the stick side, or across the body to the backhand, DEKE_BACK past the middle.
		# From where a dangle left it (#218: a deke after a puck across starts on the backhand).
		var far := deke_dir * (HAND_F + Match.DEKE_REACH if deke_dir == stick_side else Match.DEKE_BACK)
		off += right() * (far - hand_f * stick_side) * deke_out()
	return pos + off + Vector3(0.0, Rink.PUCK_H * 0.5, 0.0)


## DEKE: how far the puck has gone toward its far spot on the blade, 0..1..0: out and back over the deke, as the deke
## clip pulls it (tools/skaters/skate_poses.py deke(): its 0.45 s clip peaks at 0.21 s and is back by 0.42 s; #42).
func deke_out() -> float:
	if state != State.DEKE:
		return 0.0
	return sin(PI * minf(1.0, state_t / Match.DEKE_TIME * 0.45 / 0.42))


## This skater's class ability (Y / V; #62): "" for none (then Y does nothing).
func ability() -> String:
	return String(ABILITIES.get(look, ""))


## The class ability Y does WITH the puck (PUCK_ABILITIES; "" for none: Y with the puck then does ability() if that
## one works with the puck, as the smite did).
func puck_ability() -> String:
	return String(PUCK_ABILITIES.get(look, ""))


## Filled with holy light (#161, the Paladin's Y with the puck): checks, stick checks, bumps and (#177) the class
## abilities can't move him or take his puck (Match.untouchable, which every hit path asks) until Match.holy_time is up.
func holy() -> bool:
	return holy_t >= 0.0


## In a Cleric's holy shield (#175): holy light given by her (holy() is true as well).
func shielded() -> bool:
	return holy_t >= 0.0 and shield_by >= 0


## In the Monk's burst (#173, Y with the puck): faster for Match.MONK_BURST_TIME (top_speed, skate).
func bursting() -> bool:
	return burst_t >= 0.0


func is_goalie() -> bool:
	return role == "goalie"


func can_act() -> bool:
	return (state == State.SKATE or state == State.STOP) and not sitting


## Tied up for a moment (#76): on the ice, getting up or pinned to the boards. Bots count it out of the play.
func tied_up() -> bool:
	return state == State.DOWN or state == State.GETUP or state == State.PINNED


## Out of play for a moment, waiting to respawn on an own end-zone dot (Match._respawn, #131): headless after the barbarian's swing
## (#63) or exploded by a body check (#75). No pickups, nothing bumps into it, bots count it out. Or sitting out (#563).
func out_of_play() -> bool:
	return state == State.HEADLESS or state == State.EXPLODED or sitting


## Staggered by a body check, or still sliding the way another hit pushed him, on his feet (#505).
func thrown_back() -> bool:
	return reel > 0.0 or (wobble > 0.0 and down_dir != Vector3.ZERO and vel.dot(down_dir) > 1.0)


## Rocked by a hit, on its feet (#75): it wobbles for `secs`, `amp` radians, staggering along `n` (#445: the way the hit
## drove it, unit; zero for none). Its stun and its push are the caller's.
func rock(n: Vector3, secs: float, amp: float) -> void:
	wobble = secs
	wobble_amp = amp
	down_dir = Vector3(n.x, 0.0, n.z)


## How long the hit that floored it throws it through the air, s from when it went DOWN (#445): 0, it drops where it is.
func air_time() -> float:
	if hit_force < Match.FLY_FROM or (state != State.DOWN and state != State.GETUP):
		return 0.0
	var k := (hit_force - Match.FLY_FROM) / (1.0 - Match.FLY_FROM)
	return minf(lerpf(Match.FLY_TIME[0], Match.FLY_TIME[1], k), hold_t * Match.FLY_SHARE)


## In the air now, thrown (#445).
func flying() -> bool:
	return state == State.DOWN and state_t < air_time()


## How high the throw has its middle above where it would be lying on the ice, m (#445): an arc over air_time, 0 on the ice.
func air_h() -> float:
	if not flying():
		return 0.0
	var u := state_t / air_time()
	var k := (hit_force - Match.FLY_FROM) / (1.0 - Match.FLY_FROM)
	return lerpf(Match.FLY_HIGH[0], Match.FLY_HIGH[1], k) * 4.0 * u * (1.0 - u)


func set_state(s: State) -> void:
	state = s
	state_t = 0.0
	cheer = CHEER_TEAM     # (#433) a celebration lasts as long as its CELEBRATE
	cheer_t = -1.0
