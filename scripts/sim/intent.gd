class_name Intent
extends RefCounted
## What a skater wants to do this tick, from a person's controller (Controls) or a bot (Bot). "Pressed" fields last one
## tick; "held" fields are true while the button is down.

var move := Vector3.ZERO       # wanted direction on the ice (y = 0), length 0..1, already turned by the camera
var sprint := false            # held (RT / Shift): harder strides, uses stamina
var shoot := false             # held (LT / left mouse / Q): charge a shot; let go to shoot exactly at the crosshair
                               # (#86: only shoots, the left stick has no say). Without the puck: a pass arriving
                               # while held is one-timed as it arrives (#375; a bot's lets go in time, #348: Match._swing_tick).
var stop := false              # held (B / Ctrl / C): hockey stop
var backward := false          # held (RB / Z or the mouse's back side button; #216, the owner: "is there a way we could add
                               # backwards skating"): without the puck, skate backwards: the body turns to face the
                               # other team's end (#344), the left stick moves it any way without turning it, slower
                               # (Skater.BACK_*). With the puck the dangles (#218, Match._dangle_input: a tap by the left stick, a hold the
                               # shield). Not goalies
var body := false              # pressed (LB / E): the body check (#75; Sean's hit, moved from X), without the puck;
                               # nothing with it. Where the left stick points; the outcome by size and force (Match._hit)
var check := false             # pressed (X / right mouse): a deke with the puck; without it the stick check (#77),
                               # where `move` points (#294; Match._actions). RB, free since #77 (it was the poke check, #54), is `backward` (#216)
var pass_held := false         # held (A / Space; #86, it was the Dash): with the puck, charge a pass and let go to pass
                               # along the ice the way the left stick points relative to the skater (straight ahead
                               # when it's centred; Match.pass_way); without it, held, the block on one knee (#154,
                               # Match._a_button).
                               # Bots: pressed with `target` set, it passes there at once
var easy_pass := false         # a person's Settings "Easy passing" (#212, Developer; their PC's): A's pass goes at the
                               # teammate nearest the stick's way, led (Match.easy_aim). Online it rides in INTENT's flags
var ability := false           # pressed (Y / V): the class ability (#62), a fantasy move of the character's own
                               # (Skater.ability(): the barbarian's bat swing, #63); nothing for a skater without one
var fetch := false             # pressed (Back / G), practice only (#85): the puck onto this skater's stick wherever it is
                               # (Match.fetch_puck); a match that isn't practice ignores it
# A person in goal (#103; Goalie.person_step) reads `move` (slide), `shoot` (LT: its press clears a held puck),
# `pass_held` (A: pass a held puck, or take a slow loose one onto the stick) and these two:
var save := 0                  # pressed: a save move to start, Goalie.Move (1 glove .. 5 the five-hole), 0 none
var cover := false             # pressed (X / F): cover a loose puck in reach, or freeze the one it holds (the whistle)
# A person's aim: the ray from their camera through the crosshair. aim == ZERO means "not aiming" (bots): then the
# fields below say what to do.
var aim := Vector3.ZERO        # unit world direction
var aim_from := Vector3.ZERO   # where the ray starts (the camera)
var stick := Vector3.ZERO      # the left stick, for the pass's way, where `move` can't carry it (practice's Shooting
                               # drill zeroes `move` to keep the skater on its spot, #67); ZERO: it's `move`
var lag := 0.0                 # #348: s ago the picture this person acted on was true here (a person on another PC:
                               # Net.host_intent, never more than Match.SWING_LAG); 0 on this PC
# Bots (and nothing else): where a pass or shot goes when released.
var target := Vector3.ZERO     # a point to put the puck through (a teammate's stick, a spot in the net)
var power := 0.0               # 0..1: the shot's power at release (bots don't hold the button for a meter)
var lift := 0.0                # bots: radians above flat for the release (0 = along the ice)
var face := Vector3.ZERO       # bots (#343): waiting to one-time a pass, the way the body stands (ZERO: straight at `target`)
var swing := false             # bots (#348): letting go of shoot without the puck is a swing at it, not just the stick coming down
var windup := 0.0              # bots (#333): above 0, winding up a shot, this far (the view's stick, the body turned to `target`)
var shot_type := ""            # bots (#217): Match.SNAP, WRIST or SLAP ("" a wrist shot); a person's is how long LT
                               # was held (Match.held_shot)
var perfect := false           # bots (#329): the wrist shot or slap asked for is a perfect one (BotMind.perfect)
var held := -1.0               # online, a person on another PC: how long LT was held by the meter on their screen when they
                               # let go (Match.perfect_of); -1: not said (the host's own count)


func clear() -> void:
	move = Vector3.ZERO
	sprint = false
	shoot = false
	stop = false
	backward = false
	body = false
	check = false
	pass_held = false
	easy_pass = false
	ability = false
	fetch = false
	save = 0
	cover = false
	aim = Vector3.ZERO
	aim_from = Vector3.ZERO
	stick = Vector3.ZERO
	target = Vector3.ZERO
	power = 0.0
	lift = 0.0
	shot_type = ""
	perfect = false
	held = -1.0
	windup = 0.0
	swing = false
	lag = 0.0
	face = Vector3.ZERO
