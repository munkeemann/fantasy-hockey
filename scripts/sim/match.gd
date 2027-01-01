class_name Match
extends RefCounted
## A match: six skaters and two goalies on the rink, the puck, the clock and the score. step() advances it one tick
## from everyone's Intent. Pure maths: no nodes, no physics engine, so it runs headless and bots play whole matches.
##
## Shooting is Slampipe's throw (docs/DESIGN.md): a person holds shoot for power (the meter fills in FILL s, then falls
## for FILL s; held to the bottom it's a fake) and lets go; where the crosshair is (Aim.resolve) makes it a pass or a
## shot. Bots give a target and a power instead. Shoot only shoots (#86, the owner: "LT is now only to shoot and takes
## no input from LS"): wherever the crosshair is, a teammate too, the puck goes exactly there at shot speed.
##
## Passing is its own button (#86, the owner: "get rid of the dash and switch it with pass. pass is based on LS
## input."): A / Space with the puck passes along the ice exactly the way the left stick points relative to the skater
## (pass_way; #70's rule: up is the way it faces, right its right), straight ahead with the stick centred; held, it
## charges (pass_meter). A push of the stick in the last STICK_GRACE s of holding A still counts once the stick has
## sprung back (#67: a pad's stick is back in the middle before its button is up). Without the puck, A held is the
## block (#154, Sean: "Implement a blocking action that crouches your character down to one knee in order to block shots
## easier."): down on one knee while it's held (BLOCK), up again when it's let go (BLOCK_UP); the call for a pass went.
## Easy passing (#212, the owner: "make a developer toggle for "Easy passing" where it aims a the teammate nearest your
## LS input, adjusting for their trajectory"): a person's intent with `easy_pass` (Settings' Developer row, that PC's
## own; online it rides with each person's intent) sends A's pass at the teammate whose blade lies nearest the way the
## left stick points (straight ahead with it centred), within EASY_CONE, led to where they will be when the puck gets
## there (easy_aim: their velocity, the pass's speed and the ice's drag). Nobody in the cone, or out of reach: the pass
## goes the stick's way as without it. Off: untouched.
##
## The drop pass (#298, the owner: "let's add drop pass though"): A tapped with the left stick pulled straight back leaves
## the puck where it is for a teammate coming behind (is_drop, drop_puck). Held longer it's the pass back.
##
## Faceoffs (#28, the owner: "I want to add faceoffs that happen when one of these things happen. A goal is scored, the
## goalie catches the puck, or the goalie covers the puck after a rebound."): after a goal at centre ice; after a goalie
## catches or covers the puck the whistle goes (WHISTLE, WHISTLE_TIME s, play stopped), then at the end-zone dot in that
## goalie's zone on the side of the net the puck was frozen.
##
## The draw (#167, the owner: "make a mini game for the faceoffs. whichever center taps X soonest after the puck hits
## the ice wins control"): after the countdown the puck drops ("faceoff") and falls to the dot; its first touch of the
## ice is the signal ("draw_go": the HUD's NOW! and the puck's clack). Everyone stays in place meanwhile (the phase is
## still FACEOFF). Each centre (draw_c: centre(t) at the line-up) taps X (Intent.check): the first tap after the
## landing wins, the puck on that centre's stick and play on ("draw" with the reaction time, and "receive"). A tap
## before the landing is a jump ("draw_jump"): that centre is locked out JUMP_LOCK s, and any tap while locked starts it
## again, so mashing never wins. Both in the same tick: a coin toss (the match's rng). Nobody in DRAW_WAIT s (and always
## in practice): the old rule, the puck lies on the dot and the first stick to it has it ("draw" with who -1). Bots tap
## BOT_REACT s after the landing (drawn from the rng as it lands; Bot._think). Online the host's sim decides.
## Aiming it (#299, the owner: "LS is direction and X is still to win"): the winner's left stick at the tap (stick_way,
## with its grace) sends the puck back to the defender, to the wing on that side, or forward, loose past the other centre
## (draw_aim); centred it stays on his stick. The "draw" event has `way` and `to`; sent on, a "pass" follows, not "receive".
##
## Icing and offside (#107, the owner: "add icing and offsides as toggles in developer settings"): off by default (the
## arcade game: "No offside, no icing"); Game turns them on from Settings' Developer page (`icing`, `offside`; online
## the host's), never in practice. The real rules, simplified for 3v3 (Claude's version, _rules()):
## - Icing: a skater releases the puck (a shot or a pass) from its own side of the centre red line and it crosses the
##   opponents' goal line untouched (not into the net: that's a goal). Any touch on the way waves it off (a skater of
##   either team, a goalie). Whistle, then a faceoff at the end-zone dot in the offending team's zone on the side the
##   puck was released from. No hybrid icing race, no "could have played it" waiver.
## - Offside: the puck crosses the attackers' blue line into their zone, brought by them (carried, passed or shot by
##   their team), while a teammate is already over the line (its middle OFFSIDE_IN past the line's far edge: both
##   skates). Carried in: the whistle at once. Passed or shot in: a delayed offside (an "offside_delayed" event): the
##   whistle goes when an attacker touches the puck in the zone (or it goes into the net), and it is waved off when every
##   attacker has tagged up (back to the line: "onside" event) or the puck leaves the zone. Faceoff at the neutral-zone
##   dot outside that blue line, on the puck's side.
## A call is a "whistle" event with `why` "icing" / "offside" and the offending `team` (stats icings, offsides).

enum Phase { FACEOFF, PLAY, GOAL, OVER, WHISTLE }   # (new ones go at the end: online snapshots send the number)

const DT := 1.0 / 60.0
const LENGTH := 180.0          # seconds of play
const FACEOFF_TIME := 2.0      # the countdown before the puck drops
const GOAL_TIME := 3.5         # the celebration before the next faceoff
const WHISTLE_TIME := 1.0      # a goalie froze the puck: play stops this long before the line-up (#28)
const BLUE_HALF := 0.15 * Rink.SCALE   # half the blue line's width (#107): the zone starts past its far edge
const OFFSIDE_IN := 0.25       # m a skater's middle is past that edge when both skates are over: offside (#107)
const DROP_H := 1.1            # the puck drops from this high at a faceoff
# The draw (#167; Claude's numbers): the puck lands about 0.38 s after the drop.
const DRAW_WAIT := 1.0         # s after the landing with no tap: the old rule (the puck loose on the dot)
const JUMP_LOCK := 0.3         # s a centre who tapped before the landing (or while locked) can't win the draw
const BOT_REACT := Vector2(0.20, 0.35)   # s: a bot centre taps this long after the landing, evenly spread ...
const BOT_REACT_CLASS := {"light": -0.02, "heavy": 0.02}   # ... a light skater a touch quicker, a heavy slower
# Aiming the draw (#299, the owner: "I like faceoff direction a lot! LS is direction and X is still to win."; Claude's numbers)
const DRAW_AHEAD := 0.7        # the stick within 45 degrees of straight ahead or back (cos); between them: that side's wing
const DRAW_PASS := 13.0        # m/s along the ice to the teammate's blade (4 to 11 m away: there in 0.25 to 0.8 s)
const DRAW_PUSH := 5.0         # m/s forward, past the other centre, loose ...
const DRAW_BEAT := 1.0         # ... who can't take it for this long (beaten: it goes by him and he has to turn); about
                               # even: bots' winners had it 3 s later 44% of the time (faster, or a shorter wait: 10-20%)

const FILL := 0.75             # the meter: up in FILL s, down in FILL s, then a fake
const PASS_MIN := 9.0          # m/s along the ice at the meter's bottom and top
const PASS_MAX := 24.0
const SHOT_MIN := 22.0         # a shot at the meter's bottom, up to the class's "shot" speed at its top (shot_speed;
                               # #130, the owner: "Make low-power shots faster": 14 before)
# #365 (Sean: "Bump up the speed of all shots by about 10 MPH (not including passes)"): every shot leaves SHOT_EXTRA m/s
# faster than its numbers say (10 mph): shot_speed_for and perfect_speed add it, the rocket's ROCKET_SPEED and its start
# too, the Monk's tips' TIP_SLOW and the Rogue's tuck (Wraparound.SHOT_SPEED). Not passes, not the goalie's clear.
const SHOT_EXTRA := 4.47
const MIN_POWER := 0.12
# Three shots from one button (#217, the owner: "let's do this from the design doc next", docs/GAME_DESIGN.md's "Three
# shots from one button (LT), by how it is held"): how long LT is held picks the shot. Tapped and let go within SNAP_T
# it's a snap: it leaves at once at SNAP_POWER of the meter, and the goalie gets no wind-up to read. Let go part way up
# the meter it's a wrist shot: the meter's power, up to WRIST_TOP (the skater skates on at full speed while it
# charges), and the goalie sees the puck drawn back for WRIST_WARN. Held to the meter's top it's a slap: the wind-up
# starts there (Skater.slap_t: the stick drawn back, the skater slowing to SLAP_SLOW of its top speed), and let go any
# time before the meter runs out (the fake, as before) it leaves at the class's top speed (power 1: the Ranger's
# full_shot too), no sooner than SLAP_WINDUP into the wind-up. The goalie's read counts from the start of the wind-up
# it can see (Puck.warn, at most SLAP_WARN_MAX): it reads a slap that much sooner and never late (Goalie.late_read),
# unless a skater screens it (Goalie.screen: then no warning at all, the late read as for any shot). Bots pick one
# (Intent.shot_type: Bot._shot_type). One-timers stay as they were (no wind-up). Numbers chosen by Claude.
const SNAP := "snap"
const WRIST := "wrist"
const SLAP := "slap"
const WRAP := "wrap"            # the Rogue's wrap-around (#283): a tuck round the post, no wind-up
const SNAP_T := 0.15           # s: LT let go within this is a snap shot ...
# #228 (the owner: "snap should be slower than wrist, which is slower than slap ... snap shots are not fast, but they
# come out quick. wrists are in between. slap shots are telegraphed but very fast"): the snap is the slowest shot, a
# wrist shot runs from the snap's speed up the meter to WRIST_TOP, the slap is the class's shot times SLAP_BOOST.
# The Sniper (hidden, #242): snap 27, wrist 27-35, slap 44 m/s; the Dangler and the Rogue: 25, 25-29, 36.
const SNAP_POWER := 0.3        # ... at this much of the meter, no warning
const WRIST_LOW := 0.3         # a wrist shot's power at the meter's bottom (the snap's) ...
const WRIST_TOP := 0.8         # ... and at its top (35 m/s for the Sniper)
const SLAP_BOOST := 1.15       # the slap: the class's "shot" speed (the Ranger's full_shot, 48 m/s) times this
const WRIST_WARN := 0.05       # s the goalie sees a wrist shot's puck drawn back
const SLAP_WINDUP := 0.3       # s: the least wind-up a slap has before it leaves (let go sooner, it leaves then)
const SLAP_WARN_MAX := 0.5     # s: the most of a slap's wind-up that counts for the goalie
const SLAP_SLOW := 0.55        # of its top speed: a skater winding up a slap slows to this ...
const SLAP_BRAKE := 8.0        # ... braking this hard (m/s/s)
# The perfect shots (#329, Sean: "make a small zone on the shooting bar where if you get it in the 'perfect' zone it will do
# a significantly faster shot"; the owner: "add one for wrist shots in addition to slap shots"): two gold bands on the meter,
# each crossed once a hold. LT let go in one (s held, from .x up to .y; a tick is 0.0167 s): that shot leaves at once,
# faster, and the goalie may misread it (Goalie.fool_by). Between and round them the shots are the plain ones. The wrist's
# (4 ticks: 0.50 to 0.55 s) is two thirds up the meter, where 4% of people's let-goes in the play logs already fell; the
# slap's (5 ticks: 1.10 to 1.17 s) on its way down, once the wind-up is past SLAP_WINDUP (under 1%). Claude's numbers.
# #364 (Sean: "The perfect shot should be at the very end of the wind up timer. This should be the fastest shot (outside of
# abilities boosting it)", then "I want the "perfect" shot to be at the peak of the triangle, not all the way at the
# bottom"): the slap's band is the meter's peak, the 5 ticks after it tops out (0.77 to 0.83 s; the slap then leaves after
# its SLAP_WINDUP as any does). Since #370 it alone is PERFECT, the wrist's GREAT (a view word). "A perfect shot should also boost the speed of abilities": an armed shot let go in a band (the Ranger's rocket,
# the Cleric's guided shot, the Barbarian's blast) leaves at PERFECT_BOOST times what that shot would at the meter's top
# (shot_speed_of; the rocket's by its own speed, the others' are the plain ones).
const PERFECT := {WRIST: Vector2(0.495, 0.565), SLAP: Vector2(0.755, 0.84)}
const PERFECT_BOOST := {WRIST: 1.05, SLAP: 1.25}   # times the class's slap speed (before SHOT_EXTRA): the Ranger 55 and 65 m/s (her slap 53)
const PERFECT_CLOSE := 0.12    # s the goalie sees a perfect wrist shot drawn back inside PERFECT_NEAR.x m, WRIST_WARN from
const PERFECT_NEAR := Vector2(8.0, 12.0)   # ... PERFECT_NEAR.y out: close in, where speed alone beats it, it is no sure goal
const HELD_LAG := 0.5          # s: an online person's own count of the hold (Intent.held) may be this far behind the host's
# The one-timer's timing (#348, the owner: "make it so you have to actually time the arrival of the puck instead of making
# it automatic. If the puck is too far away you whiff."). LT held without the puck draws the stick back; letting go swings.
# Since #375 (Sean: "A tip in for a person makes more sense to just hold and it will instantly release for you"; the owner:
# "let's go with sean's idea") that timing is the bots' alone (Intent.swing): a person's held LT one-times the puck the tick
# it comes within reach, as a perfectly timed let-go would meet it, at its power (full: Claude's pick), and letting go
# early does nothing (no whiff). Online, a press the host sees up to that person's lag (SWING_LAG at most) after the
# puck reached him still counts. The bots' timing:
# Perfect is the tick the puck comes within his reach (PICK_BLADE, PICK_BODY, as any pickup). Let go up to the window
# before that, the swing meets it as it comes; up to the window after (he has taken it on the stick with LT still held),
# it goes at once. Longer before: a whiff; longer after: he just has the puck, the hold an ordinary shot's meter from zero.
# Numbers chosen by Claude (tools/one_timer_sim.gd shows the window they make):
const SWING_T := 0.1           # s: the window either side of perfect (the Monk's is 1.5 times this: Skater.ROLES "swing") ...
const SWING_FAR := 2.4         # m: ... but never more than the puck covers in this: past 24 m/s it shrinks (a shot)
const SWING_SWEET := 0.034     # s either side of perfect the shot is full power (2 ticks) ...
const SWING_EDGE := 0.4        # ... down to this much of the meter at the window's edge
const SWING_HOLD := 0.1        # s: LT held shorter is a tap: no swing, nothing happens
const SWING_MISS := 0.4        # s a whiff takes to get over: no puck, no shot, no check (the Monk 0.6 times this: "whiff")
const SWING_LAG := 0.25        # s: the most of a person's lag online a let-go is judged back by (Intent.lag)
const SWING_WOBBLE := 0.1      # radians a whiff rocks him (the view)
const CARRY_INHERIT := 0.5     # a real shot (crosshair on open air) takes this much of the skater's run
const PASS_TAP := 0.4          # the pass (A, #86): a tap passes at this much of the meter (15 m/s) ...
# The drop pass (#298; Claude's numbers, the 35 degrees the ticket's): let go of A within DROP_TAP s, the stick within
# DROP_CONE of straight back, pushed firmly (STICK_FIRM).
const DROP_TAP := 0.2          # s: as RB's DANGLE_TAP; held longer it's the pass back on the meter
const DROP_CONE := deg_to_rad(35.0)
const DROP_SPEED := 1.0        # m/s backwards as it's left: it rolls about half a metre and stops
const DROP_NO_PICK := 1.0      # s the dropper can't take it himself, unless someone else has had it (then 0.3 s, as after
                               # any pass): long enough to skate past it
const DROP_NEAR := 8.0         # m: the pass event's `to`, the nearest teammate behind the puck within this
const DROP_POWER := -1.0       # a bot's way of asking for one: its pass (pass_held, a target) with this as Intent.power
const STICK_FIRM := 0.5        # ... a push of the left stick at least this far (#67) ...
const STICK_GRACE := 0.2       # ... while A is held still steers the pass this long after the stick let go
const EASY_CONE := deg_to_rad(60.0)   # easy passing (#212; Claude's numbers): a teammate within this of the wanted way ...
const EASY_LEAD_MAX := 3.0     # ... whom the puck reaches within this many seconds (led), else the plain pass
# The block (#154): A / Space held without the puck drops the skater to one knee, the stick laid flat across the ice in
# front; let go, it gets up. Kneeling it glides to a stop fast, can't sprint, check or stick-check, turns slowly, and
# its body and stick stop a puck across a wider span than standing, along the ice and up to about the chest; a higher
# puck goes over (_kneel_blocks). Numbers chosen by Claude (not yet played by Sean).
const BLOCK_DOWN := 0.15       # s to get down on the knee: the wider block counts from then
const BLOCK_RISE := 0.25       # s to get up again (BLOCK_UP)
const BLOCK_DRAG := 9.0        # m/s/s: down on a knee it glides to a stop fast (a glide loses 0.55)
const BLOCK_TURN := 2.5        # rad/s it turns toward the left stick while down (BODY_TURN 7 standing)
const BLOCK_HALF := 0.9        # m either side of its middle the body and the stick laid across stop a puck (standing:
                               # the body PICK_BODY round its middle, the blade PICK_BLADE round Skater.blade())
const BLOCK_FRONT := 0.8       # m in front of its middle (the stick on the ice) ...
const BLOCK_BACK := 0.3        # ... and behind it (the knee and the skate under it)
const BLOCK_HIGH := 0.95       # m: a puck higher than this goes over the stick and the pads (standing: PICK_HIGH) ...
const BLOCK_BODY_H := [1.0, 1.25, 1.4]   # ... and up to this (light, medium, heavy: his helmet as drawn on one knee) it
                               # meets his body and glances off it, as off anyone standing (_body_hits, #507)
const BLOCK_KEEP := 12.0       # m/s: a puck it stops slower than this is its own (it gets up with it); faster, it bounces
                               # off the pads and stick ...
const BLOCK_DEAD := 0.25       # ... turned back out the way it came with this much of its speed ...
const BLOCK_NO_PICK := 0.35    # ... where the blocker can't take it for this long (the rebound is anyone's)
const RECEIVE_MAX := 32.0      # m/s: a puck coming at a skater faster than this (relative) bounces off them
const PICK_BLADE := 0.6        # m from the blade a loose puck is taken ...
const PICK_BODY := 0.7         # ... or from the body
const PICK_HIGH := 0.55        # not above this (a lifted puck meets the body: _body_hits, #338)
# A puck no stick or skate can play meets the body itself and glances off it (#338, the owner: "make it so the puck hitting
# a skaters hitbox deflects off of them"): the same upright cylinder as bumps and arrows, Rink.SKATER_R wide, body_h tall.
# Numbers chosen by Claude (not yet played).
const BODY_BOUNCE := 0.35      # of the speed into the body that comes back ...
const BODY_SLIDE := 0.7        # ... and of the speed past it that is kept
const BODY_DOWN_H := 0.45      # m: how high a skater lying on the ice is ...
const BODY_GETUP_H := 1.0      # ... and one getting up
const BODY_LOW := 8.0          # m/s: a puck low enough for the skates meets a body that can't play it only faster than this
                               # (slower it slides by the skates as ever, so nobody kicks a puck he just lost or left)
const BODY_OWN := 0.25         # s a puck doesn't meet the body of the one it just left

const SHOOT_TIME := 0.3        # the follow-through
const CHECK_TIME := 0.3
const CHECK_LUNGE := 3.0       # m/s on top of the run-up toward the stick
const CHECK_MIN := 6.0
const CHECK_MAX := 16.0
const CHECK_COOLDOWN := 1.0
# A press a moment too early counts (#572, the owner: "Add all four"): a person's body check, stick check or deke pressed up to EARLY
# before he can do it happens when he can, and A pressed as the puck is about to reach him is the pass, not the block. Bots
# press in time as it is. Only in play, and only for what he pressed it for (with the puck or without).
const EARLY := 0.1             # s
const CHECK_MISS := 0.35       # sluggish after a whiff
const HEAVY_REACH := 0.35      # the heavy's check reaches this much further
const DOWN_TIME := 0.9
const GETUP_TIME := 0.45
# The body check (#75, the owner: "change LB to body check. body checking someone can do nothing, cause them to
# stumble, knock them back, knock them to the ground, or even cause them to explode based on the difference size and
# the force of the impact. give advantage to heavier characters, so for example a light can never explode a heavy, and
# a heavy knocks down a light for an average impact."). A landed check's score is its closing speed along the hit
# (hit_closing: the checker's own speed in full, the target's coming at it TARGET_SHARE, its going away in full) times
# the size factor (checker's weight / target's)^0.75 (Skater.ROLES: heavy on light x1.86, equal x1, light on heavy
# x0.54); the score picks the tier (hit_tier). A checker smaller than its target never explodes it, whatever the
# speed. Numbers chosen by Claude on bot matches: the median landed hit closes at HIT_MEDIAN m/s, and at that a heavy
# floors a light, equal sizes knock each other back, a light only stumbles a heavy.
enum Hit { NOTHING, STUMBLE, BACK, DOWN, EXPLODE }
const HIT_NAMES := ["nothing", "stumble", "back", "down", "explode"]   # the check event's "tier"
const HIT_STATS := ["bounces", "stumbles", "knockbacks", "knockdowns", "explodes"]
const TARGET_SHARE := 0.5      # of the target's own speed toward the checker that counts (the checker's counts most)
const HIT_MEDIAN := 7.5        # m/s: the median landed hit's closing speed in bot matches, in play (DESIGN.md)
const STUMBLE_AT := 3.0        # score: below it the check bounces off
const BACK_AT := 6.0           # a knock-back: pushed away, the puck jarred loose (Sean's strip was 6 too)
const KNOCKDOWN := 11.0        # floored, as before the tiers
const EXPLODE_AT := 20.0       # a cartoon burst, out of play, back on an own end-zone dot after BURST_TIME (#131)
const STUMBLE_TIME := 0.6      # s slowed (Skater.stun) ...
const STUMBLE_WOBBLE := 0.18   # ... wobbling this much (radians, the view)
const KNOCKBACK_TIME := 0.8
const KNOCKBACK_WOBBLE := 0.4
# A body check that leaves him on his feet staggers him (#505, Sean: "It should also lock out actions for 0.5 seconds
# (maybe less, I'm not sure if that will be too strong). That should affect heavies less also."): for REEL s, by the
# weight of the one hit (Skater.reel), no shot, pass, check, deke, dangle, block or ability, and what he was winding up is
# lost; he can still skate, sluggishly, and is drawn staggering a little longer (REEL_OVER). The stumble and the
# knock-back only: a check that bounces off just jolts him (JOLT, drawn, no more). The heavy's numbers are Claude's.
const REEL := {"heavy": 0.25, "medium": 0.5, "light": 0.5}
const SPENT := 0.3             # of the checker's speed left once he has shoved him off (half, before: they slid on together)
const REEL_OVER := 0.15        # s he is still coming upright once he can act again
const REEL_HEAVY := 0.6        # of the wobble a heavy is drawn with
const JOLT := 0.3              # s, a check that bounces off: drawn ...
const JOLT_WOBBLE := 0.03      # ... this much
# How hard he goes down (#445, the owner: "if it barely doesnt kill you it sends you flying. It would be fun to see
# barbarian yeet someone"): Skater.hit_force, 0 a knockdown that only just floors him, 1 one that all but killed him
# (near_kill, between KNOCKDOWN and EXPLODE_AT). From FLY_FROM up he is thrown off the ice: in the air longer and higher
# the harder it was (Skater.air_time, air_h), landing before he'd get up anyway. It is only how he falls: the push along
# the ice, how long he is down, and what can touch him meanwhile are a knockdown's as before. Claude's numbers.
const FLY_FROM := 0.25         # hit_force from which he leaves the ice
const FLY_TIME := [0.3, 0.75]  # s in the air, at FLY_FROM and at 1 ...
const FLY_SHARE := 0.62        # ... and at most this much of the time he is down
const FLY_HIGH := [0.15, 1.7]  # m his middle rises above where it would be on the ice
const YEET := {"heavy": 1.5}   # the Barbarian throws them: x hit_force
const ARROW_FORCE := 0.3       # the arrow into a medium, ...
const BLAST_FORCE := 0.8       # ... the blast shot (it bursts anyone lighter) into a heavy (the smite's goes by how near)
const BURST_TIME := 3.0        # s gone after an explode (#157, Sean: "When a player is killed, make a 3 second respawn time."; 1 s before)
# Pinned to the boards (#76, the owner: "body checking someone into the boards ties them up, again giving advantage to
# heaver players."): a check that lands as a stumble, a knock-back or a knockdown while its target is within PIN_NEAR of
# the boards and drives it into them (the hit within 60 degrees of straight in, PIN_DOT) pins it instead: PINNED,
# carried into the boards and held there, it can't skate or play the puck for PIN_PER s a point of the check's score
# over PIN_FROM (the score already weighs size: at the median hit a heavy pins a light 2 s, equals 1 s, a light a heavy
# half a second), at most PIN_MAX; a weaker check (a bounce) pins nothing. An explode still explodes. A puck on its
# stick squirts away along the boards (PIN_SQUIRT); the checker bounces off, free to skate away. Claude's numbers.
const PIN_NEAR := 1.4          # m from the target's middle to the boards (Rink.board_sd >= -PIN_NEAR)
const PIN_DOT := 0.5           # the hit's way against the boards' inward normal: cos 60 degrees or more
const PIN_FROM := 1.0
const PIN_PER := 0.155         # s a point of score over PIN_FROM
const PIN_MIN := 0.25          # s: shorter is no pin
const PIN_MAX := 2.5
const PIN_PUSH := 4.0          # m/s it's carried into the boards
const PIN_DRAG := 10.0         # m/s/s: how fast that stops (Skater.skate)
const PIN_SQUIRT := 6.0        # m/s the puck squirts along the boards
const PIN_HANDS := 0.3         # s the checker can't take it himself (#511: a heavy's blade, further out now, was already on it)
# The stick check (#77, the owner: "X becomes stick check ... making contact with the puck will knock it loose."): X /
# right mouse without the puck (with it, the deke). Since #294 the left stick aims it, the owner: "the direction of stick
# check, similar to body check, should be determined by LS instead of RS": the way it points on the ice, straight ahead
# with it centred (_move_dir, as the body check's), at once as X goes down; the right stick keeps the camera. Skating
# backwards (RB held) with the stick behind him: straight ahead too (#344).
# The blade is pushed from where it is to poke_reach from the body that way, over STICK_SWEEP (sweep_at); a puck it passes
# within STICK_R of, loose or on an opponent's stick, pops loose along the push at STICK_POP, and the checker can't take it
# for STICK_NO_PICK: it knocks the puck loose, it doesn't win it. Bodies it touches: nothing. Again after poke_cooldown; a
# miss stumbles. "Light skaters should have less reach than heavies, but quicker recharge time" (#294): POKE_REACH and
# POKE_COOLDOWN below. And "skaters in the middle of a deke should be especially susceptible to stick checks, unless the
# puck is away from the stick check itself": a puck taken toward the checker in a deke or a puck across (stick_r) is hit within DEKE_R, not
# STICK_R; one taken away from him isn't. Claude's numbers.
const STICK_SWEEP := 0.2       # s for the blade to reach the end of its push
const STICK_TIME := 0.32       # s the move lasts (the push, then back)
const STICK_R := 0.3           # m: a puck this close to the blade's path is hit
const DEKE_R := 0.55          # m: ... and this close in the middle of a deke or a puck across toward the checker (#294)
const STICK_POP := 7.0         # m/s the puck pops away
const STICK_NO_PICK := 0.4     # s the checker can't pick it up
# The deke (#42, the owner: "It feels like the angle and distance are too low"): an NHL deke is a jog to the side, the
# shoulders square up the ice: the path cuts out at about 35-45 degrees, the skater ends up 1.5-2 m over and carries on
# the way it was going, the puck pulled out wide on the blade toward the move. Skater.skate() steers the path back.
const DEKE_TIME := 0.38
const DEKE_ANGLE := 0.70       # radians (40 degrees) the path cuts out toward the side at once
const DEKE_OUT := 0.6          # of DEKE_TIME going out at that angle; over the rest the path comes back straight
const DEKE_PUSH := 1.05        # the push to the side adds a little speed
const DEKE_SPEED := 6.0        # m/s at least: a slow skater still gets out of the way
# #390, the owner: "the puck hardly moves and the animation doesn't track that movement": it sweeps 0.7-0.75 m across
# now (0.5 before), and the view lays the blade on it every frame (scripts/view/deke_hands.gd: the chest and head turn
# with it, the top hand goes out for the far forehand).
const DEKE_REACH := 0.70       # m the puck goes out on the blade toward the move, mid-deke (Skater.blade)
const DEKE_BACK := 0.40        # m past the body's middle a deke to the backhand takes it (the chest turned into it)
const DEKE_COOLDOWN := 0.8
# Beating a defender (#390, the owner: "there seems to be little reason to deke when you can just skate around people"):
# a deke sells itself as the fake does (_fake_bite). Every opponent skater ahead of the carrier, within DEKE_BEAT_R, and
# not on the side the puck goes (DEKE_SIDE: straight ahead or the other side) is a step behind: no stick check
# for DEKE_BEAT (a body check he still has: #521, Sean: "It should stop poke checks but not cross checks"), sluggish (Skater.stun) for DEKE_STUMBLE, his skating cut to DEKE_SOLD. One the deke goes toward is not
# (#294: his stick gets a puck taken toward him all the more easily, stick_r). People and bots alike; a bot may also
# bite on top (BotMind._bite). Claude's numbers.
const DEKE_BEAT_R := 4.0       # m (a medium's stick check has the puck of a medium in front from 3.45 m, a heavy's a heavy's from
                               # 3.8: deke first; 3.5 until #524 made the stick check longer, 3.2 until #511)
const DEKE_SIDE := 0.4         # m: a defender further than this over on the deke's side sees it coming
const DEKE_BEAT := 0.7         # s no stick check (about as long as he takes to get past) ...
const DEKE_STUMBLE := 0.5      # s ... and sluggish this long ...
const DEKE_SOLD := 0.35        # ... his skating cut to this share (his weight went the wrong way): a step behind
# Dangles (#218, the owner: "and this one for when you have the puck. leave RB as the skate backwards button otherwise
# for now", GAME_DESIGN's "Dangles: the puck moving round the body"): RB / Z with the puck moves only the puck (a deke on
# X moves the skater; the two chain). A TAP (let go within DANGLE_TAP) dangles by the left stick's way as RB went down,
# relative to the skater: back, the toe drag; to a side, the puck across to that side (forehand or backhand); centred, or
# ahead for a class without it, across to the other side; ahead, between the legs (the Dangler's and the Rogue's only:
# LEGS_ROLES). HELD past DANGLE_TAP it is the shield, for as long as it's held. A tap's dangle starts as RB comes up.
# Each class's dangles reach as its stick does (dangle_reach: the light classes widest, the heavies least), and the
# shield slows a light skater most (shield_slow): the same moves, different in style, not strength. Where the puck sits
# matters: the stick check (_sticks) and the Monk's flurry hit the puck where it really is (blade_spot), so a check aimed
# where it was misses after a toe drag or a puck across; the shield's body blocks checks from the side away from the
# puck (shield_blocks); between the legs, under the body, no stick reaches it, but for LEGS_LOOSE of the move it is on
# nobody's stick: an opponent's blade on it takes it (_legs_loose). The meter's fake (held to the bottom) and then a
# dangle within FAKE_DANGLE sells it (_fake_bite): opponents near bite (no check for FAKE_BITE, a stumble) and the next
# shot within FAKE_SHOT is read FAKE_LATE late. Claude's numbers:
const DANGLE_TAP := 0.2        # s: RB let go sooner is a tap (by the stick); held this long, the shield
const DANGLE_FIRM := 0.5       # the left stick pushed this far says a way (else centred)
const DANGLE_REACH := {"light": 1.0, "medium": 0.85, "heavy": 0.7}   # x how far a dangle takes the puck, by weight
const TOE_TIME := 0.12         # s: the toe drag pulls the puck in this fast ...
# #524, Sean: "Dangle should hold the puck further away based on the new stick lengths ... Right now the "dangle" holds the
# puck right next to you": the shield, the backhand and the toe drag all keep it further out, on the end of the stick.
const TOE_BACK := 0.35         # ... this much closer to the skates (x reach: a light skater's from 0.80 to 0.45 m; 0.5 before) ...
const TOE_F := -0.1            # ... and over to here across the body (m, forehand +: just past the middle, every
                               # class: across the line of a check from in front, so one aimed where it was misses)
const TOE_KEEP := 0.45         # s from the tap it stays in close, then back out over DANGLE_BACK
const ACROSS_TIME := 0.15      # s: the puck across (the deke takes 0.38 s and a skating step)
const BACKHAND := 0.45         # m past the middle the backhand is (0.1 before #524), plus ...
const BACKHAND_REACH := 0.1    # ... this x reach (a light skater's 0.55 m past the middle, a heavy's 0.52)
const BACKHAND_BACK := 0.1     # m nearer the skates on the backhand than the forehand (backhand_z)
const BACKHAND_KEEP := 1.5     # s on the backhand before it drifts back to the forehand (unless dangled back sooner)
const DANGLE_BACK := 0.25      # s to come back to the forehand
const PUCK_SHIELD_OUT := {"light": 0.95, "medium": 1.1, "heavy": 1.2}   # m beside the middle the shield holds it, by size: at the end
                               # of the stick (#524; 0.65 to 0.7 for all before)
const PUCK_SHIELD_Z := {"light": 0.4, "medium": 0.55, "heavy": 0.65}   # m in front, by size: beside the skates (#511: 0.3 for all
                               # before, and the big ones' sticks went through their bellies)
const PUCK_SHIELD_RATE := 5.5       # m/s the puck moves round to the shield's side (and back after): 0.4 s side to side
const PUCK_SHIELD_LOOK := 6.0       # m: the shield keeps the body between the puck and the nearest opponent this close
const PUCK_SHIELD_COVER := 0.45     # m out on its side the puck must be for the body to cover it ...
const PUCK_SHIELD_EDGE := 0.2       # ... from a checker more than this far over on the other side of the body
const PUCK_SHIELD_SLOW := {"light": 0.82, "medium": 0.88, "heavy": 0.95}   # x top speed shielding, by weight: pairs with a heavy
const LEGS_ROLES := ["light", "rogue"]   # between the legs: the owner's "the Dangler only" (and the Rogue, the light the
                               # helper's brief calls the Dangler: Claude's reading, the owner can trim it)
const LEGS_TIME := 0.35        # s: from the forehand back through the skates to the backhand
const LEGS_LOOSE := Vector2(0.2, 0.8)   # of LEGS_TIME: the loose moment, under the body (no stick check reaches it)
const FAKE_DANGLE := 0.6       # s after the fake a dangle still sells it
const FAKE_BITE_R := 5.0       # m: opponents this close bite ...
const FAKE_BITE := 0.4         # ... no stick check (nor a body check, until #521) for this long ...
const FAKE_STUMBLE := 0.25     # ... and sluggish this long (Skater.stun)
const FAKE_SHOT := 1.0         # s after the dangle the next shot ...
const FAKE_LATE := 0.06        # ... is read this much later by the goalie ...
const FAKE_ERR := 0.1          # ... with this much more error (as the Rogue's smoke: SMOKE_LATE 0.15, SMOKE_ERR 0.15)
# The stick check's (X, #77) reach and cooldown (poke_reach, poke_cooldown), by weight since #294: a light's shortest and
# soonest back, a heavy's the longest and the longest wait (before: a light 1.9 m and 0.9 s, the others 1.5 m and 1.3 s).
const POKE_REACH := {"light": 1.8, "medium": 2.1, "heavy": 2.35}     # m from the skater's middle (#524, Sean: "the poke checks do not
                               # reach very far compared to how long the new sticks are"; 1.4, 1.6, 1.9 before: DekeHands lays the blade there)
const POKE_FROM := 0.3         # (0.85 until #524: a puck shielded out beside its carrier was already behind the blade of a checker next to it) m ahead of the skates the blade starts from at most (#511: a longer carry's own blade is already past a puck this near)
const POKE_COOLDOWN := {"light": 0.8, "medium": 1.2, "heavy": 1.6}   # s
# The barbarian's class ability (#63, the owner: "I want it's Y to take a slow, hard swing with it's stick like a
# baseball bat. if it makes contact with an opponent, it removes their head and they respawn at center ice after one
# second."). Timed on its clip (tools/skaters/skate_poses.py swing()): a wind-up anyone can read, the swing, a
# follow-through. The stick's far end points SWING_ARC to the stick side when the swing starts, straight ahead half way
# through it and SWING_ARC to the other side at its end; an opponent skater (never a goalie or a teammate) whose middle
# it sweeps past within SWING_REACH loses its head (_swings). Numbers chosen by Claude.
const SWING_WINDUP := 0.45     # s: the wind-up, slow and big so others see it coming and can get away
const SWING_HIT := 0.2         # s: the swing itself, the stick sweeping round level at about head height
const SWING_TIME := 1.0        # s: the whole move (wind-up, swing, 0.35 s follow-through and back to the carry)
const SWING_ARC := 1.62        # radians (93 degrees) either side of straight ahead (the clip: +93 to -89)
# #282 (the owner: "barbarian swing increase range by 25%, reduce cooldown by 25%"): the reach 1.9 -> 2.375 m, the wait
# 7 -> 5.25 s; the blast (#160, his Y with the puck) keeps its 7 s (BLAST_COOLDOWN).
const SWING_REACH := 2.375     # m, middle to middle: the stick's far end some 1.7 m out, plus the body it meets and a little
const SWING_TURN := 4.0        # rad/s it can still turn toward the stick in the wind-up (then it's committed; #451: 3 before)
const SWING_DRAG := 3.0        # m/s/s: it slows through the swing, feet planted
const SWING_COOLDOWN := 5.25   # s from a swing's start to his next Y
const HEAD_TIME := 3.0         # s headless, out of play, before it is back on an own end-zone dot (#131; 3 s since #157, 1 s before)
const RESPAWN_GAP := 1.3       # m: a respawn this close to another skater goes to the other end-zone dot, or beside one (#131)
# The barbarian's passive (#168, the owner: "barbarian passive is that he lightly knocks back any medium or light
# character that contacts him"): Rebuff. An opponent medium or light skater (Skater.weight_of; never a heavy, never a
# goalie) whose body touches his (_contacts' shove) is knocked back a little, straight away from him: on its feet, a
# short stagger, the puck kept ("lightly": a steal off every bump would be a lot more than that). Once a pair each
# REBUFF_PAIR s, so a skater leaning on him isn't knocked every tick. Teammates only get the usual shove (Claude's
# choice: REBUFF_MATES). Numbers chosen by Claude.
const REBUFF_SPEED := 3.5      # m/s: it goes away from him at least this fast
const REBUFF_STUN := 0.25      # s sluggish (Skater.stun): long enough that the knock-back shows, short of a stumble
const REBUFF_WOBBLE := 0.35    # s rocking (Skater.wobble), at ...
const REBUFF_AMP := 0.12       # ... this many radians (a body check's stumble rocks 0.18)
const REBUFF_PAIR := 0.6       # s before the same two can rebuff again
const REBUFF_MATES := false    # teammates too (the owner's "any"; off: a light winger bumping his own barbarian)
# The barbarian's ability with the puck (#160, the owner: "Barbarian - it makes his next shot explode through the first
# defender it hits (not including the goalie)"): Blast. Y with the puck charges his next shot (Skater.blast: sparks on
# his blade) and starts the class's one wait (ability_cd, the swing's too) at BLAST_COOLDOWN. The charged shot carries it
# (Puck.blast); the first opposing skater that would block it or take it (_pickups) is blasted instead: a light or
# medium bursts (EXPLODED, as a huge body check), a heavy is floored (Claude's call by size, as the Ranger's arrow
# goes by size), and the puck carries on at BLAST_KEEP of its speed. Goalies
# save it as any shot (it's spent on them). Losing the puck, or passing it, loses the charge. Numbers chosen by Claude.
# #201 (the owner: "the barbarian isn't actually exploding defenders with his powered up shot"): a person aims at the
# net past a defender, so the crosshair lands on the defender's body (Aim: an 1.8 m capsule) and the shot flies there
# in the air, over PICK_HIGH, where no stick or body takes a puck: it went straight through him. A blast shot also
# meets an opponent's body up to BLAST_HIGH (the crosshair's body height; _blast_high).
const BLAST_COOLDOWN := 7.0    # s after charging it until his next Y (the swing's before #282)
const BLAST_HIGH := 1.8        # m: a blast shot this low or lower still hits an opponent's body
const BLAST_KEEP := 0.8        # of its speed the puck keeps through the defender
const BLAST_MIN := 8.0         # m/s: a blast shot slowed below this has fizzled (an ordinary loose puck)
const BLAST_DOWN := 1.2        # s a heavy stays down
const BLAST_PUSH := 6.0        # m/s along the shot a floored heavy is thrown
const BLAST_FX := 0.6          # s the blast's fireball shows (Skater.blast_t)
# The Ranger's class ability (#115, the owner: "Their active is drawing an arrow from their quiver and shooting an
# enemy with their hockey stick, which is also a bow (sort of like the barbarian's sword stick). The arrow travels
# fast, and if it hits it blows up small enemies, knocks down mediums, and stumbles heavies."). Timed on its clip
# (tools/skaters/skate_poses.py bow()): the hand goes back to the quiver, the bow-stick comes up and the string is
# drawn (BOW_LOOSE s), the arrow is loosed, then the follow-through back to the carry. Numbers chosen by Claude.
const BOW_LOOSE := 0.45        # s from Y to the arrow leaving the string (the draw anyone can read)
const BOW_TIME := 0.75         # s: the whole move
const BOW_COOLDOWN := 10.0     # s from one arrow to the next (longer than the swing's: it reaches across the rink)
const BOW_TURN := 6.0          # rad/s it turns through the draw to face where it aims
const BOW_DRAG := 2.0          # m/s/s: it slows a little through the draw, gliding on
const ARROW_SPEED := 45.0      # m/s: across the rink's width in about 0.6 s, faster than any shot
const ARROW_H := 1.45          # m: loosed at the shoulder, ARROW_FWD in front of the body
const ARROW_FWD := 0.5
const ARROW_LIFE := 1.5        # s in flight at most (68 m: the rink's length), then it's gone
const ARROW_STUCK := 1.0       # s it stays stuck in the boards, the ice or a skater that it stumbled or knocked down
const ARROW_DOWN := 1.2        # s a medium skater stays down (a body check's knockdown: DOWN_TIME and up)
const ARROW_PUSH := 3.0        # m/s the hit pushes its target along the arrow
# The Ranger's passive (#115, the owner: "Their passive is faster speed on max-strength shots."): a shot with the meter
# at its top (FULL_POWER or more; a bot's power 1.0) leaves at the class's full_shot (Skater.ROLES: 42 m/s, faster
# than the Sniper's 38) instead of its shot (34 m/s). Claude's numbers.
const FULL_POWER := 0.95       # the meter's top 5%: 75 ms round the top for a person
# The Ranger's rocket (ticket 162, the owner: "Ranger - Extremely fast shot that loses less speed over time"; #198:
# "make it power up the next shot rather than actually shooting ... I want ranger to be the steph curry of this game;
# you get a body on her at center ice or she'll make you pay"): Y / V WITH the puck (Skater.PUCK_ABILITIES; without it
# Y is still the arrow) arms her next shot (Skater.rocket_armed, _rocket_arm) and spends the arrow's cooldown then
# (BOW_COOLDOWN, one bar for both). Her next shot (LT, exactly through the crosshair as always; a bot's at its target)
# is the rocket (_rocket_shot): it leaves faster than the same shot would without it (ROCKET_SHARE, #278), and the puck keeps Puck.ROCKET_DRAG of
# the usual drag till anything touches it or it bounces (Puck.start_rocket). The deadeye (#198): the further out she
# shoots it, the likelier the goalie reads it late and the more it misreads where it will cross (range_edge: none from
# RANGE_NEAR in, all of RANGE_CHANCE / RANGE_ERR from RANGE_FAR out; _rocket_shot), so from centre ice it is a real
# threat. The edge is on the puck (read_late, read_err), not the
# goalie's numbers, so it holds whatever its reactions are tuned to; tuned in sim_tests (_deadeye) with the goalie's
# reactions as they are and about 30% quicker. Losing the puck or passing it loses the charge (_blast_upkeep).
# Claude's numbers.
# #278 (the owner: "lower ranger rocket speed bonus on the shot by 75% for snapshot, 50% for wrist, and 25% for slap
# shot"): the bonus is how much faster the rocket's speed (rocket_speed: her full_shot at RANGE_NEAR, up to ROCKET_SPEED
# at RANGE_FAR) is than the same shot without it (shot_speed_for), never below 0; the shot leaves at its own speed plus
# ROCKET_SHARE of that (rocket_shot_speed). Before, every armed shot left at rocket_speed whatever the meter said.
const ROCKET_SPEED := 54.47    # m/s: what the whole bonus goes up to, from RANGE_FAR out (50 + SHOT_EXTRA, #365)
const ROCKET_SHARE := {SNAP: 0.25, WRIST: 0.5, SLAP: 0.75}   # of the bonus each shot type gets
# #467 (the owner's F1 note: "wrist shot speed is 123 with or without Y active"): a perfect shot already beats the rocket's
# speed inside about 22 m, so an armed one let go in a gold band leaves this much faster than the perfect boost makes it.
const ROCKET_PERFECT := 1.8    # m/s (4 mph; Claude's number)
const RANGE_NEAR := 10.0       # m from the goal: closer, no edge (her full-power shot's speed, no late read)
const RANGE_FAR := 26.0        # m: from here out, all of it (centre ice is 29 m out, the blue line 20)
const RANGE_CHANCE := 0.9      # the chance at RANGE_FAR that the goalie reads it late (less closer: #270, by the square
                               # of range_edge; 0.75 in proportion before)
const RANGE_LATE := 0.25       # s later it reads it when it does (on top of any late read, #99)
const RANGE_ERR := 0.55        # m more error in where it reads it crossing, at RANGE_FAR
# The Sorcerer's class ability (#159, the owner: "let's have her freeze the puck for a moment if she's within a short
# range. handlers lose control and it can't be picked up until it's unfrozen."; it took the place of #126's ice wall):
# Y / V, without the puck (the stick is her staff). With the puck within FREEZE_RANGE of her middle, it freezes where it
# is at once (_freeze): whoever has it loses it, it stops dead (a lifted one drops to the ice), and for FREEZE_TIME
# nothing moves it and nobody takes it (no pickup, no goalie, no stick, no pull); then it thaws, loose and still, for
# anyone (_puck). She raises the staff and sweeps it down meanwhile (the cast clip: tools/skaters/skate_poses.py cast()),
# turning to the puck. Out of range (or the puck in a goalie's hold or a net, or frozen already): no cast and no
# cooldown ("freeze_none": the HUD says so). Numbers chosen by Claude.
const CAST_TIME := 0.7         # s: the whole move (the staff strikes the ice half way, the clip's)
const CAST_COOLDOWN := 15.0    # s from a freeze to her next Y (#303, the owner: "increase the timer on her freeze by 50%"; 10
# before; Mirrors.COOLDOWN after her mirrors, so the freeze costs her more than they do)
const CAST_TURN := 6.0         # rad/s she turns through the cast to face the puck
const CAST_DRAG := 2.5         # m/s/s: she slows a little through the cast, gliding on
const FREEZE_RANGE := 3.0      # m from her middle to the puck's: a short-range move (#279, the owner: "reduce range by 25%"; 4 before)
const FREEZE_TIME := 1.2       # s it stays frozen (#451: 1.5 before)
# The Sorcerer's passive (#126, the owner: "let's make her have a longer range for picking up the puck (with magic
# attraction)"): a loose puck on the ice within her reach (Skater.ROLES "attract", 2.5 m from her blade; everyone's
# is PICK_BLADE 0.6 from the blade or PICK_BODY 0.7 from the body) and slower than ATTRACT_MAX slides to her blade at
# ATTRACT_SPEED (turning to it at ATTRACT_TURN), then she takes it as anyone does (_pickups). Never a puck on a stick
# or in a goalie's hold (only a loose one), nor one in a crease (the goalie's to cover), nor while she can't play it.
# Claude's numbers.
const ATTRACT_SPEED := 5.5     # m/s toward her blade (on top of her own speed): 2.5 m in about half a second
const ATTRACT_TURN := 30.0     # m/s/s: how fast the puck's way bends to the pull
const ATTRACT_MAX := 9.0       # m/s: a faster puck (a pass, a shot) goes by
# The Paladin's class ability (#123, the owner: "For his ability lets make him smite the area around him, knocking
# people back and knocking light players down."): Smite. Timed on its clip (tools/skaters/skate_poses.py smite()): the
# stick comes up overhead in both hands (the wind-up anyone can read), slams blade-first onto the ice at SMITE_WINDUP,
# stays down a moment and comes back to the carry by SMITE_TIME. At the strike a ring of holy light bursts out round
# him (_smite_strike). Numbers chosen by Claude.
const SMITE_WINDUP := 0.4      # s from Y to the stick hitting the ice (the strike)
const SMITE_TIME := 0.85       # s: the whole move
const SMITE_COOLDOWN := 10.0   # s from one smite to the next (as the Ranger's arrow)
const SMITE_TURN := 3.0        # rad/s it can still turn toward the stick in the wind-up (then it's committed)
const SMITE_DRAG := 4.0        # m/s/s: it slows through the smite, feet planted for the slam
# #155 (Sean: "The Paladin's ability only seems to work at a very short range. Make it so that when you use it very
# close they are killed (similar to how the barbarian works), but if they are further away (within the boundary of
# where the marks are on the ground) they are knocked away and lose the puck."): everything is measured from the strike
# point (smite_spot, where the stick hits, the light rises and the crack is centred), to the opponent's middle (its
# skates). Close in, SMITE_KILL_R, the head comes off (the swing's head-off, #63); out to SMITE_R, the edge of the crack
# on the ice (smite_fx.gd lays the crack's ray tips and its rim exactly at SMITE_R, so the two can't drift), it is
# thrown straight away from the strike and loses the puck, every size.
const SMITE_R := 4.0           # m, strike point to their middle: the crack's edge, the marks on the ice (#155)
const SMITE_KILL_R := 1.5      # m, strike point to their middle: the head comes off (#155; Claude's number)
const SMITE_PUSH_NEAR := 10.0  # m/s an opponent is thrown straight away from the strike, at SMITE_KILL_R ...
const SMITE_PUSH_FAR := 6.0    # ... falling to this at SMITE_R
const SMITE_SIZE := [1.0, 0.8, 0.5]   # x that, by size class: a light flies furthest, a heavy is only shoved
const SMITE_DOWN := 1.1        # s a light skater stays down (floored, the body check's DOWN; then GETUP)
const SMITE_FX := 1.6         # s the strike's light shows (Skater.smite_t; the crack fades over it)
# The Paladin's passive (#123; docs/GAME_DESIGN.md section 12: "steadfast, can't be pinned against the boards"): a body
# check that would pin him to the boards (#76: pins) is shrugged off instead: he braces against them, wobbles, keeps
# the puck and his speed, and the checker bounces off ("check" event tier "brace"). Out in open ice he takes checks as
# any heavy does. Claude's reading of "pinned": the #76 pin, the only thing in the game that holds a skater on the boards.
# The Paladin's Y WITH the puck (#161, the owner: "cannot be knocked down, exploded, poke checked, or bumped for 2 seconds
# as he's filled with holy light"): holy light (_holy_light). For HOLY_TIME he skates on as ever, glowing gold, and is
# the steadfast brace everywhere: a body check bounces off him whatever its score (no stumble, knock-back, knockdown,
# explode or pin; a "check" event with tier "holy"), a stick check's blade can't knock his puck loose (a "holy_block"
# event), and bumps (_contacts' shoves) move the other skater, not him. The smite's cooldown (one ability_cd for both).
# It lasts the whole HOLY_TIME with or without the puck after. #177 (the owner: "he should shrug these off too. he
# shrugs off everything for 2s"): the class abilities too, through one check, untouchable(): an arrow glances off him,
# roots don't hold him, a swing doesn't take his head, an enemy smite doesn't throw him ("holy_block"
# events, `how` what it was). The Sorcerer's freeze is on the puck, not him: his puck freezes and he loses it like anyone.
const HOLY_TIME := 2.0         # s: the owner's "for 2 seconds"
const HOLY_BOUNCE := 2.5       # m/s at most a checker bounces back off him (the brace's)
# The Druid's class ability WITHOUT the puck (#141; #156, Sean: "The Druid's ability doesn't do anything despite the fact
# that it says it adds roots. Make roots hold nearby characters in place for a short time." and "Instead of the druid
# ability just being in an area around him, make it a line ability where he is aiming"): Entangling Roots. Y without the
# puck always casts and always takes the cooldown (Y with it is his penguin, ticket 164). Timed on its clip
# (tools/skaters/skate_poses.py roots()): the stick swings up to point the way he aims, then the blade is stamped down
# on the ice at ROOTS_HIT, when glowing vines burst up along a straight line on the ice from him out that way, ROOTS_LEN
# long (cut short by the boards), and every opponent skater (never a goalie, never a teammate, never one untouchable:
# #177) whose body is within ROOTS_HALF of the line is held in place: its skates can't move (it stops in about a third
# of a second, no skating, no skating backwards, no sprint, no body check or deke) for ROOTS_HOLD_TIME, but it stays on
# its feet, keeps the puck and can still turn, pass, shoot and dangle. Back to the carry by ROOTS_TIME. Numbers chosen by
# Claude.
const ROOTS_HIT := 0.12        # s from Y to the stamp: the roots burst (#141, the owner's "instantly")
const ROOTS_TIME := 0.5        # s: the whole move
const ROOTS_LEN := 12.0        # m from his middle along the aim (#156: Claude's number; about the arrow's useful reach)
const ROOTS_HALF := 0.75       # m: the vines' band is this far either side of the line; a body (Rink.SKATER_R) touching it is held (#156: Claude's number)
const ROOTS_HOLD_TIME := [1.5, 1.5, 1.1]   # s held by size class: light, medium, heavy (a heavy tears free sooner; #156: Claude's numbers)
const ROOTS_STOP := 28.0       # m/s/s: how hard the vines stop a held skater (flat out, 11 m/s, still in 0.4 s)
const ROOTS_COOLDOWN := 16.5   # s from a cast to his next Y (#281, the owner: "druid roots increase cooldown by 50%"; 11 before)
const ROOTS_TURN := 10.0       # rad/s he turns to face the way the line goes through the cast
const ROOTS_DRAG := 3.0        # m/s/s: he slows a little through the cast
const ROOTS_FX := 1.0          # s the line of vines shows (Skater.roots_t); the vines round each held skater's feet show while it's held (Skater.root_t)
const ROOTS_SINK := 0.35       # s the vines round a held skater's feet take to sink back after it's freed
# The Druid's passive (#141): Thorns (Claude's suggestion; the owner hasn't picked: change Skater.ROLES["druid"]["thorns"]
# or these). A stick check whose blade touches her or knocks her puck loose has its stick tangled: the checker stumbles
# (slowed and wobbling, as a body check's stumble) and can't take the puck for THORNS_TIME; her puck still comes loose.
const THORNS_TIME := 0.5       # s the checker stumbles
const THORNS_REACH := 0.15     # m outside her body the blade's path counts as touching her
const THORNS_FX := 0.6         # s the thorn flicker shows (Skater.thorn_t)
# The Monk's class ability (#173, the owner: "A flurry of poke checks in a 180 degree arc in front of him that have a
# higher chance of dislodging the puck"): Y without the puck. Timed on its clip (tools/skaters/skate_poses.py flurry()):
# from FLURRY_FROM to FLURRY_TO the blade sweeps FLURRY_SWEEPS times across the half circle in front of him (from his
# stick side across and back), jabbing out from FLURRY_NEAR to FLURRY_REACH FLURRY_JABS times (flurry_at). A puck
# its path passes within FLURRY_R of, on the ice, loose or on an opponent's stick (not a goalie's), pops loose as the
# stick check's does (#77: the Monk can't take it for STICK_NO_PICK), once a flurry. The plain stick check is one
# straight push 1.5 m out with a 0.3 m blade; the flurry covers the whole half circle out to 1.8 m with a 0.4 m one
# (2 m at a jab's tip), several times over: the owner's "higher chance" (a stick check's touch always knocks the puck loose; what can miss is the
# touch). Bodies: nothing. He glides on, facing the way he faced (flurry_dir). Claude's numbers.
const FLURRY_TIME := 0.6       # s: the whole move (the clip)
const FLURRY_FROM := 0.06      # s: the first jab leaves ...
const FLURRY_TO := 0.5         # ... the last is back
const FLURRY_SWEEPS := 4       # across the half circle and back, twice
const FLURRY_REACH := 1.65     # m from his middle at the end of a jab (a medium's stick check: 1.5)
const FLURRY_NEAR := 0.9       # m: between jabs
const FLURRY_R := 0.4          # m: a puck this close to the blade's path is hit (the stick check's STICK_R: 0.3)
const FLURRY_SPLIT := 8        # pieces the blade's path is checked in each tick (it moves fast)
const FLURRY_JABS := 9         # jabs out and back over the whole flurry (not a whole number a sweep: each sweep's jabs
                               # fall at other angles, so together they cover the half circle from 0.5 to 2 m)
const FLURRY_COOLDOWN := 7.5   # s after a flurry until his next Y (#253, the owner: "reduce his cooldown without the puck by 25%"; 10 before)
# The Monk's Y WITH the puck (#173, the owner: "With puck - Significant speed boost for 2 seconds"): the burst. For
# MONK_BURST_TIME his top speeds (skating and sprinting) and his stride's push are MONK_BURST_SPEED times his own; the
# same wait is shared with the flurry. It lasts the whole MONK_BURST_TIME with or without the puck after.
const MONK_BURST_TIME := 3.0   # s (#253, the owner: "increase his active with puck to 3s"; 2 before)
const MONK_BURST_COOLDOWN := 10.0   # s after a burst until his next Y
const MONK_BURST_SPEED := 1.4  # x top speed and acceleration
# The Monk's passive (#173, the owner: "better range and accuracy when trying to tip a shot-pass on the net"): tips. The
# game had no tips (docs/GAME_DESIGN.md section 12 plans them for everyone: "a skater in front with the stick on the
# ice redirects a shot that passes close to the blade ... The new direction follows the tipper's crosshair"); this is
# the Monk's, built first. A teammate's shot (LT, not an A pass) passing within his reach of his blade, or of his body
# (a shot from behind him; TIP_R x his class's "tip", 1.5: 0.9 m, where any skater takes a loose puck at PICK_BLADE
# 0.6), at most TIP_HIGH up and at TIP_MIN or faster, while he is free, is redirected at the net whichever way he faces
# (#253, the owner: "automatically redirects on net even if he isn't facing the net"): with his aim on the other team's
# net or goalie (a person: the crosshair; a bot: Intent.target there) exactly there, else, in front of that net and
# within TIP_AUTO of it, at the corner its goalie leaves more open (tip_auto): it leaves his blade where it met it, exactly toward his crosshair (the
# owner's crosshair rule: no spread), at TIP_KEEP of its speed (at least TIP_SLOW). It becomes his shot. Others take
# the puck (or it bounces off them) as before. Claude's numbers.
const TIP_R := 0.6             # m: a plain tip's reach (the blade's PICK_BLADE); a class's "tip" multiplies it
const TIP_HIGH := 1.0          # m: a puck higher than this flies over the stick
const TIP_MIN := 12.0          # m/s: a slower puck is taken, not tipped
const TIP_KEEP := 0.85         # of its speed the tipped puck keeps
const TIP_SLOW := 22.47        # m/s at least (18 + SHOT_EXTRA, #365)
const TIP_NET := 3.0           # m: the aim must be this close to the other team's goal (the net, its goalie)
const TIP_AUTO := 11.0         # m from the other team's goal: closer, he needs no aim (#253; about the faceoff dots and in);
#                                further out he doesn't tip at all, aimed or not (#403, the owner: "shorten it to about a normal tip's reach")
const TIP_IN := 0.3            # m inside the post ...
const TIP_LOW := 0.2           # ... and off the ice: where a tip with no aim goes (tip_auto)
const TIP_OFF := 0.1            # m: a crosshair whose line to the net passes this close to the goalie is on it (#276): no aim
const TIP_FX := 0.45           # s the tip's flash shows (Skater.tip_t)
# The Rogue's class ability (#174, the owner: "Throw a smoke bomb that obscures vision for 2 seconds (hides puck and makes
# it harder for goalie to react if puck is shot through cloud)"): Y / V without the puck. Timed on its clip
# (tools/skaters/skate_poses.py throw()): the bottom hand takes a bomb from the belt and throws it overhand toward the
# crosshair (a bot's target), letting go at SMOKE_THROW; it lands up to SMOKE_RANGE away (further aimed, it lands at
# that range; inside the boards always) after bomb_time, and a cloud SMOKE_R round and SMOKE_H tall stands there for
# SMOKE_LIFE (Skater.smoke_t). A puck inside it is hidden (in_smoke): the view doesn't draw it and bots see it where
# it was last seen (puck_seen). A shot whose path crosses a cloud, or starts in one, is read late by the goalie:
# SMOKE_LATE more before it slides and moves, SMOKE_ERR more error in its read (a "smoke_shot" event). Numbers chosen
# by Claude.
const SMOKE_THROW := 0.30      # s from Y to the bomb leaving his hand (the clip's)
const SMOKE_TIME := 0.6        # s: the whole move
const SMOKE_COOLDOWN := 10.0   # s from one bomb to the next (as the arrow and the freeze); the wrap-around's too
const SMOKE_RANGE := 15.0      # m from his middle at most
const SMOKE_SPEED := 18.0      # m/s the bomb flies (bomb_time; at least SMOKE_FLY_MIN)
const SMOKE_FLY_MIN := 0.2     # s
const SMOKE_R := 2.0           # m: the cloud's radius (about 4 m across) ...
const SMOKE_H := 2.4           # ... and height
const SMOKE_LIFE := 2.0        # s it stands (the owner's "for 2 seconds")
const SMOKE_LATE := 0.15       # s later the goalie reads a shot through it
const SMOKE_ERR := 0.15        # m more error in that read
const SMOKE_TURN := 8.0        # rad/s he turns toward where it lands, until he lets go
const SMOKE_DRAG := 2.0        # m/s/s: he slows a little through the throw
# With the puck (#174, then #283, the owner: "Change the sneak attack to be sort of an automated wrap-around attempt"):
# behind the net he attacks and skating across, Y takes him round the near post by itself: scripts/sim/wraparound.gd
# (Wraparound, its numbers too), on the bomb's cooldown.
# The Rogue's passive (#174, the owner: "chance to "pickpocket" nearby enemy puck handlers on defense"): an opposing
# skater (never a goalie) carrying the puck within PICK_NEAR of his middle, with him beside or behind (not in front: the
# carrier's forward and the way to him at most PICK_FRONT), has PICK_RATE a second of losing it clean to the Rogue's
# stick (a "pickpocket" event and a steal); not a carrier in holy light, nor the same carrier again within PICK_AGAIN.
# The Rogue must be on his feet without the puck. Numbers chosen by Claude.
const PICK_NEAR := 1.8         # m, middle to middle
const PICK_FRONT := 0.3        # cos of the angle off the carrier's front: beside (0) or behind (< 0) passes, in front not
const PICK_RATE := 0.25        # a second (the owner's "chance"): about one in four for a second at his elbow
const PICK_AGAIN := 3.0        # s before he can pick the same carrier's pocket again
# The Cleric's class ability (#175, the owner: "place holy shield around ally, protecting them for 2s similar to the
# Paladins active"): Y without the puck. The teammate in her crosshair (a person's: the camera's ray, as the Druid's
# roots pick, up to SHIELD_RANGE_AIM; a bot's: the teammate nearest its Intent.target), or with nobody there the
# nearest teammate within SHIELD_RANGE, gets the Paladin's holy light for SHIELD_TIME (Skater.holy_t, shield_by: checks,
# stick checks and bumps can't move it or take its puck; whatever else holy light keeps off, the shield keeps off too).
# It lands at once (a save has to be quick); she turns to the teammate and raises the stick meanwhile (BLESS, the bless
# clip). Never herself and never a goalie (Claude's choices: the shield is for a teammate, the goalie has its own
# rules); nobody to shield: no cast and no cooldown ("shield_none": the HUD says so). Numbers chosen by Claude.
# #280 (the owner: "Cleric shield reduce range by 25%"): 15 -> 11.25 m, 30 -> 22.5 m.
const SHIELD_RANGE := 11.25    # m, her middle to the teammate's, with nobody in the crosshair: the nearest that close
const SHIELD_RANGE_AIM := 22.5 # m: a teammate in the crosshair this far off still gets it
const SHIELD_SLACK := 0.5      # m: the crosshair's ray may pass this far outside a body and still pick it
const SHIELD_TIME := 3.0       # s it lasts (#477, the owner: "Yeah bump it to 3 for now"; before, HOLY_TIME's 2)
const SHIELD_COOLDOWN := 8.0   # s from one shield (or guided shot) to the next (#451: 10 before, the Paladin's holy light's)
const BLESS_TIME := 0.6        # s: the cast (the bless clip): the stick raised to the teammate and back
const BLESS_TURN := 8.0        # rad/s she turns to the teammate through the cast
const BLESS_DRAG := 2.0        # m/s/s: she slows a little, gliding on
# The Cleric's Y WITH the puck (#175, the owner: "Holy magic guides the shot to the corner of the opposing net closest
# to the crosshairs. it leaves a golden trail as it curves."): the guided shot. Since #198 (the owner: "make it power
# up the next shot rather than actually shooting") Y arms her next shot (_guide_arm, Skater.guide_armed; the cooldown
# is spent then; losing the puck or passing loses it), and that shot (LT, at the meter's speed, exactly at the
# crosshair as any shot; a bot's at GUIDE_POWER) is guided (_guided_shot): in flight the puck curves to the corner of
# the opponents' net nearest where the crosshair points (guide_corner: GUIDE_IN inside the posts and the bar, GUIDE_LOW
# off the ice). The curve is a circle's arc from the way it left to the corner (Puck.steer: it turns at 2 v sin(a) / d,
# a the angle off the corner, d the way to it), held up against gravity, so it arrives; at most GUIDE_OFF off the line to
# the corner as it leaves (a crosshair further off is brought in to that). Any touch (a save, a block, a stick, the
# boards, a post), the goal line or GUIDE_MAX ends the magic: then it's a puck like any other. Goalies read it on the
# way it will really go (#347: Goalie.guided_path), but misjudge where it comes in while it still bends
# (Goalie.curve_off). The shield's cooldown (one ability_cd for both). Numbers chosen by Claude.
const GUIDE_POWER := 0.9       # of the meter: a bot's guided shot (shot_speed_for; Bot._guided_at; #451: 0.75 before)
const GUIDE_IN := 0.32         # m inside the posts and under the bar: the corner it's bound for (the puck's middle)
const GUIDE_LOW := 0.2         # m: a low corner's height
const GUIDE_OFF := 0.9         # rad (52 degrees): the most the crosshair's way may be off the corner's as it leaves
const GUIDE_MAX := 2.0         # s: the magic gives out
# The Cleric's passive (#175, the owner: "Silence: prevents nearby opponents from using active abilities"): an opponent
# skater within her reach (Skater.ROLES "silence", 5 m middle to middle) can't use Y: its press does nothing, spends no
# cooldown and makes a "silenced" event (the HUD says SILENCED to a person). Any of her Y moves, with the puck or
# without; one already under way goes on. Only while she's in play (not out of play, not down); goalies have no Y.
# Concentration (#301, the owner: "I also like concentration for "channeled" actives. If a ranger charges her shot, or a
# mage freezes a puck, knocking them to the ground or blowing them up ends the spell."): what a skater holds up after
# it's cast (concentration(): the Sorcerer's frozen puck and mirrors, the Druid's hold on rooted skaters, the Cleric's
# shield on a teammate, an armed next shot) lasts only while its caster is up: floored or killed, it all ends at once
# (_conc_broken, called wherever a skater goes DOWN or out of play). A stumble, a bump or a pin doesn't.
const CONC_FX := 1.0           # s the broken spell's cue shows over its caster (Skater.conc_t; scripts/view/conc_fx.gd)
# The Druid's penguin (ticket 164, the owner: "Druid - shape shift into a penguin that has increased basic stats"): Y
# with the puck turns him into a penguin for PENGUIN_TIME s, keeping the puck: his basic stats are
# Skater.PENGUIN_BOOST times better meanwhile (Skater.stats). Knocked down (or out of play) he turns back at once, and at
# a faceoff. One wait with the roots, PENGUIN_COOLDOWN from the shift (#281: the roots' went up, the penguin's stayed).
# Claude's numbers.
const PENGUIN_TIME := 6.0      # s as the penguin
const PENGUIN_COOLDOWN := 11.0 # s from the shift until his next Y
const SHIFT_FX := 0.6          # s the puff of leaves and feathers shows as he shifts either way (Skater.shift_t)

var skaters: Array[Skater] = []   # skaters first (team 0's three, team 1's three), then the two goalies (team 0, team 1)
var puck := Puck.new()
var wraps := {}                    # the Rogues' wrap-arounds under way (#283): skater id -> Wraparound's working
var wrap_plans := {}               # bot Rogues: whether this carry goes for one, and on which side (Bot._wrap_at)
var bot_minds := {}                # what each bot keeps in mind (#333, BotMind): skater id -> Dictionary
var score := [0, 0]
var clock := LENGTH            # seconds left; counts down in PLAY only
var overtime := false          # tied at 0:00: the next goal wins
var phase := Phase.FACEOFF
var phase_t := 0.0             # seconds since the phase began
var faceoff_t := FACEOFF_TIME  # FACEOFF: seconds until the puck drops
var faceoff_pos := Vector3.ZERO   # where the next (or this) faceoff is: centre ice or an end-zone dot (on the ice)
var drop := false              # FACEOFF: the puck has been let go and the draw is on (#167)
var draw_land_t := -1.0        # FACEOFF: s since the dropped puck touched the ice (the signal), -1 before
var draw_c := [-1, -1]         # who takes the draw for each team (centre(t) at the line-up)
var draw_lock := [0.0, 0.0]    # s each centre is still locked out for a jump
var draw_jumps := [0, 0]       # jumps by each centre at this faceoff
var draw_react := [-1.0, -1.0] # bots: s after the landing each centre taps (drawn as the puck lands)
var draw_to := -1              # the teammate the draw just won was sent to (#299; -1 none): a bot waits for it (Bot._take_draw)
var draw_roll := [0.0, 0.0]    # bots: 0..1, where each would send it (#299, Bot.draw_way; drawn with draw_react)
var last_scorer := -1          # GOAL: who scored (index in skaters), -1 for an own goal
var goals_by := {}             # #300: skater id -> goals this match (own goals and practice count for nobody)
var events: Array[Dictionary] = []   # this tick's events (cleared at the start of every step), see docs/CONTRACTS.md
var factions := ["realm", "greenskins"]   # team 0's, team 1's
var practice := false          # no clock, no score limit (Practice)
## Practice's bench (#268, Sean: "some kind of invisible wall near the boards to the goalie's right side"): skater id ->
## true for the skaters Game keeps out of a drill (Game._hold_practice). They stand off the ice behind an end's glass
## (bench_spot), aren't moved or kept in by the boards, touch nobody (_contacts) and are nothing to the crosshair (Aim).
## Before, they stood hidden in the corners and were still solid: the invisible wall. Never online (not a MATCH_FIELD).
var benched := {}
var icing := false             # #107: the icing rule on (Settings' Developer page; online the host's; never practice)
var offside := false           # #107: the offside rule on (the same)
var difficulty := 1            # #271: the bots' level, 1 Expert, 2 Hard, 3 Normal, 4 Easy (Bot.AIM_ERROR; online the host's)
var delayed := [false, false]  # #107: a delayed offside against team t (VIEW: the HUD and bots read it)
var _ice := {}                 # #107: a release from behind the red line that may ice: {team, who, x}
var _in_zone := [false, false] # #107: the puck was in team t's attacking zone last tick
var _delay_touch := [-1, -1]   # #107: puck.last_touch when team t's delayed offside began (a new touch by t: whistle)
var wits := [{}, {}]            # #306: how well each side's bots play (Tournament.WITS); {}: as `difficulty` says
var _cheering := -1            # the team that scored last (in the GOAL phase: _timers)
var goal_hold := 0.0           # s the goal pause lasts beyond GOAL_TIME (#89: Game's goal replay; 0 in tools, less
                               # than 0 when a person skips the replay early)
var rng := RandomNumberGenerator.new()
var box := BoxScore.new()      # #295: everyone's box score (goals, assists, shots ... and the total), fed by step's events
## The loss-of-control budget (#393, the owner: "log seconds out of control per player; tune removals and cooldowns to
## it"): seconds of play (Phase.PLAY, not practice) each skater spends without its legs or its stick, by what took them
## (control_state: one a tick, the first in CONTROL that holds), and, on its own, seconds it stands silenced (a Cleric's
## passive reach: its Y does nothing). control_play: the seconds of play counted; control_short[t]: seconds team t had
## fewer skaters in play (HEADLESS / EXPLODED) than the other, a man down or more; control_out: seconds anyone of either
## team was out of play. Read only, it never changes the play. PlayLog's end line carries control_lines(); selfplay sums
## it by class; docs/DESIGN.md, "Loss-of-control budget".
const CONTROL := ["headless", "exploded", "down", "getup", "pinned", "rooted", "stunned"]
var control := {}              # skater id -> {each of CONTROL and "silenced": s}
var control_play := 0.0
var control_short := [0.0, 0.0]
var control_out := 0.0
var stats := {}                # counts for tests and logs: shots, goals, saves, passes, checks, knockdowns ... per team
var drop_by := -1              # who left the puck lying with a drop pass (#298), until someone has it (dropper)
var _last_by_team := [-1, -1]  # who on each team touched the puck last (the scorer)
var goalie_roam := [0, 0]      # #106, per goalie (by team): 0 at home, 1 out for a loose puck, 2 skating back (Goalie)
var goalie_back_t := [0.0, 0.0]   # #328: s it has been skating back (Goalie.ROAM_BACK_MAX)
var goalie_read := [{}, {}]     # #356, per goalie: what it has seen of the carrier's skating (Goalie.read_carrier)
var goalie_left := [Vector3.INF, Vector3.INF]   # #328: where it left a dead puck for a teammate (INF: nowhere)
var goalie_puck_t := [0.0, 0.0]   # #352: s it has had a loose puck dead at its feet (Goalie._at_puck)
var dead_by := -1               # #352: the goalie who last stopped the puck dead (no pass: a teammate taking it isn't a receive)
var aim_pt := Vector3.INF       # where the shot or pass being let go is meant to go (#460: Riftweaver.let_go reads and clears it)
var _shot := {}                # the shot in flight (#55): who, team, on_target, saved; _end_shot closes it
var _next_type := ""           # #217: the next shot's type and the goalie's warning (_shoot_as; _let_go spends them)
var _next_warn := 0.0
var _next_perfect := false     # #329
var _firm_ls := {}             # The pass (#67, #86), by skater id: the last firm push of the left stick while A
var _firm_age := {}            # was held (left_stick: x right, y down, unit length), and how many seconds ago
var _a_was := {}               # by skater id: A was held last tick (a press is its first tick)
var _a_block := {}             # by skater id: A went down without the puck and is still held: the block (#154)
var _early := {"body": {}, "check": {}}   # #572, by skater id: a press not done yet: [s ago, whether he had the puck]
var _early_a := {}             # #572, by skater id: s since A went down for a pass that can't start yet
var _rb_was := {}              # by skater id: RB / Z was held last tick (#218: a dangle starts from a fresh press)
var _dodged := {}              # by skater id: this stick check has already missed a dangled puck (#218: counted once)
var _its: Array = []
var seen_pos := Vector3.ZERO   # #174: where the puck was last seen (out of the smoke) ...
var seen_holder := -1          # ... and who had it then (Bot.think shows bots this while it's hidden)
var _time := 0.0               # s since the match began (every tick): the rebuff's once-a-pair clock (#168)
var _rebuff_at := {}           # #168: a pair's key (rebuff_key) -> _time from which it can rebuff again
var _shrugs := {}              # #177: "who:by:how" -> phase_t of its last "holy_block" event (one event a hit, _shrug)


## The usual line-up (#242): what bots play when nobody picked their class, and selfplay's: the Barbarian, the Ranger and
## the Rogue. Until #242 it was heavy, medium, light (the Bruiser, the Sniper and the Dangler; the last two are hidden).
const USUAL := ["heavy", "ranger", "rogue"]


## The side the skater in line slot `slot` (0-2) shoots from unless its person chose (#44): +1 right (the first and
## the third: Barbarian, Rogue), -1 left (the second: the Ranger).
static func usual_hand(slot: int) -> float:
	return 1.0 if slot % 2 == 0 else -1.0


## The side a person on class `role` shoots from until they choose (#44, #114: the join screen lets a team hold any
## mix of classes, so a person's usual side goes by their class, not their place in the line): every class right (the
## Sniper, hidden since #242, left). Bots keep usual_hand by place.
static func class_hand(role: String) -> float:
	return -1.0 if role == "medium" else 1.0


## lineup: for each team an Array of 3 role names (Skater.ROLES; the usual line-up if left out); humans: {skater index: person index}
## (6 and 7: the goalies, #103);
## hands: {skater index: +1.0 shoots right / -1.0 left}, the people's own choice (#44); the rest shoot usual_hand.
func _init(lineup := [USUAL, USUAL], team_factions := ["realm", "greenskins"],
		humans := {}, seed_value := 1, hands := {}) -> void:
	factions = team_factions
	rng.seed = seed_value
	for t in 2:
		for i in 3:
			var s := Skater.new()
			s.id = skaters.size()
			s.team = t
			s.role = lineup[t][i]
			s.look = "%s_%s" % [factions[t], s.role]
			s.name = Skater.ROLES[s.role]["name"]
			s.human = int(humans.get(s.id, -1))
			s.stick_side = signf(float(hands[s.id])) if float(hands.get(s.id, 0.0)) != 0.0 else usual_hand(i)
			skaters.append(s)
	for t in 2:
		var g := Skater.new()
		g.id = skaters.size()
		g.team = t
		g.role = "goalie"
		g.look = "%s_goalie" % factions[t]
		g.name = "Goalie"
		g.state = Skater.State.GOALIE
		g.human = int(humans.get(g.id, -1))   # #103: a person in goal (ids 6, 7)
		skaters.append(g)
	for k in ["shots", "goals", "saves", "passes", "received", "checks", "knockdowns", "steals", "jarred", "blocks",
			"posts", "covers", "on_target", "ot_saved", "ot_goals", "ot_blocked", "ot_other", "swings", "heads", "bounces",
			"stumbles", "knockbacks", "explodes", "pins", "sticks", "stick_loose", "stick_touch", "icings", "offsides",
			"offsides_delayed", "tag_ups", "arrows", "arrow_hits", "full_shots", "smites", "smite_hits", "smite_downs", "smite_kills",
			"smite_loose", "braces", "freezes", "freeze_loose", "freeze_none", "attracts", "roots", "roots_held",
			"thorns", "holy_lights", "holy_blocks", "mirrors", "mirror_pops", "draws", "draws_open",
			"draw_jumps", "rockets", "rocket_arms", "penguins", "penguin_downs", "shields", "shield_none",
			"guided", "guide_arms", "charge_lost", "silenced", "flurries", "flurry_loose", "flurry_touch", "bursts", "tips",
			"dangles", "dangle_toe_drag", "dangle_across", "dangle_shield", "dangle_legs", "dangle_sold", "shield_blocks",
			"legs_lost", "legs_through", "dangle_dodges", "deke_beats", "kneels", "kneel_blocks", "body_hits", "body_blocks", "drops", "conc_ends"]:
		stats[k] = [0, 0]
	for k in ["rebuffs", "blasts", "blast_shots", "blast_hits", "blast_lost"]:   # the barbarian's (#168, #160)
		stats[k] = [0, 0]
	for k in ["smokes", "smoke_shots", "wraps", "wrap_shots", "wrap_lost", "wrap_none", "pickpockets"]:   # the Rogue (#174)
		stats[k] = [0, 0]
	for k in Kits.STATS:   # the December classes (#386 on: scripts/sim/kits.gd)
		stats[k] = [0, 0]
	for k in ["swings_hit", "whiffs", "swings_held"]:   # #348: one-timers met, swings at nothing, let go too late to be one
		stats[k] = [0, 0]
	for k in ["snaps", "wrists", "slaps", "slap_windups", "slaps_hidden", "perfect_wrists", "perfect_slaps"]:   # the three shots (#217)
		stats[k] = [0, 0]
	for s in skaters:   # #393: the loss-of-control budget
		if not s.is_goalie():
			var row := {"silenced": 0.0}
			for k in CONTROL:
				row[k] = 0.0
			control[s.id] = row
	_line_up(Vector3.ZERO)


## One tick. intents[i] is skaters[i]'s. A goalie's is read only when a person plays it (#103: Goalie.step; with no
## person, or an intent without an aim ray, the AI plays it).
func step(intents: Array, dt := DT) -> void:
	events.clear()
	phase_t += dt
	_time += dt
	_its = intents
	match phase:
		Phase.FACEOFF:
			if not drop:
				faceoff_t = maxf(faceoff_t - dt, 0.0)
				if faceoff_t <= 0.0:
					_drop()
		Phase.PLAY:
			if not overtime and not practice:
				clock = maxf(clock - dt, 0.0)
				if clock <= 0.0:
					if score[0] == score[1]:
						overtime = true
					else:
						_end()
		Phase.GOAL:
			if phase_t >= GOAL_TIME + goal_hold:
				if not practice and (overtime or clock <= 0.0) and score[0] != score[1]:
					_end()
				else:
					if clock <= 0.0 and not practice:
						overtime = true
					_line_up(Vector3.ZERO)
		Phase.WHISTLE:
			if phase_t >= WHISTLE_TIME:
				_line_up(faceoff_pos)
	if practice:
		for s in skaters:
			if not s.is_goalie() and s.id < intents.size() and intents[s.id] != null and (intents[s.id] as Intent).fetch:
				fetch_puck(s)
	for s in skaters:
		if s.is_goalie() or s.sitting:
			continue
		var it: Intent = intents[s.id] if s.id < intents.size() and intents[s.id] != null else Intent.new()
		if phase == Phase.FACEOFF:
			s.state_t += dt
			s.vel = Vector3.ZERO
			s.charge = -1.0
			s.charge_t = -1.0
			s.one_timer = false
			_swing_off(s)
			continue
		_actions(s, it, dt)
		s.skate(it, dt, events, puck_shown())
		if s.state == Skater.State.WRAP:
			Wraparound.step(self, s, dt)
		_penguin_tick(s, dt)
		s.had_t = s.had_t + dt if s.has_puck else 0.0
		_timers(s)
	if phase == Phase.FACEOFF:
		_draw(dt)
	for t in 2:
		var g := goalie(t)
		Goalie.step(self, g, dt, intents[g.id] if g.id < intents.size() else null)
	_move_bodies(dt)
	_swings(dt)
	_arrows(dt)
	_smokes(dt)
	for s in skaters:
		if s.smite_t >= 0.0:
			s.smite_t = s.smite_t + dt if s.smite_t + dt < SMITE_FX else -1.0
		if s.holy_t >= 0.0:      # the Paladin's holy light (#161)
			s.holy_t = s.holy_t + dt if s.holy_t + dt < holy_time(s) else -1.0
			if s.holy_t < 0.0:
				_holy_over(s)
		if s.roots_t >= 0.0:
			s.roots_t = s.roots_t + dt if s.roots_t + dt < ROOTS_FX else -1.0
		if s.root_t >= 0.0:   # the vines round a held skater's feet (#156): through the hold, then sinking
			s.root_t = s.root_t + dt if s.root_t + dt < s.root_for + ROOTS_SINK else -1.0
		if s.thorn_t >= 0.0:
			s.thorn_t = s.thorn_t + dt if s.thorn_t + dt < THORNS_FX else -1.0
		if s.shift_t >= 0.0:
			s.shift_t = s.shift_t + dt if s.shift_t + dt < SHIFT_FX else -1.0
		if s.burst_t >= 0.0:     # the Monk's burst (#173)
			s.burst_t = s.burst_t + dt if s.burst_t + dt < MONK_BURST_TIME else -1.0
			if s.burst_t < 0.0:
				events.append({"kind": "monk_burst_end", "who": s.id})
		if s.tip_t >= 0.0:
			s.tip_t = s.tip_t + dt if s.tip_t + dt < TIP_FX else -1.0
		if s.conc_t >= 0.0:
			s.conc_t = s.conc_t + dt if s.conc_t + dt < CONC_FX else -1.0
	_sticks()
	_flurries()
	Kits.tick(self, dt)   # the December classes (#386 on)
	_legs_loose()      # #218: between the legs' loose moment
	Mirrors.step(self, dt)   # the Sorcerer's mirrors (#163): pops by checks, the spread, the end
	_contacts()
	_attract(dt)
	_pickpocket(dt)
	_puck(dt)
	Wraparound.upkeep(self)
	_blast_upkeep(dt)
	_rules()
	_see_puck()
	if not practice:
		box.step(self)   # #295 (it only reads this tick's events)
		_count_control(dt)   # #393
	for s in skaters:
		if not s.boon.is_empty():
			s.quicken()   # #312: a tournament card's shorter waits


## What has taken skater `s`'s legs or stick this tick (#393), "" nothing: headless (the bat or the smite, HEAD_TIME),
## exploded (a huge check, the blast, an arrow: BURST_TIME), down (floored: hold_t, DOWN_TIME, ARROW_DOWN, BLAST_DOWN,
## SMITE_DOWN), getup (GETUP_TIME after it), pinned to the boards (hold_t, PIN_PER .. PIN_MAX), rooted (the Druid's
## vines, ROOTS_HOLD_TIME: no skating, puck and stick kept), stunned (Skater.stun: sluggish, STUMBLE_TIME,
## KNOCKBACK_TIME, REBUFF_STUN, THORNS_TIME, FAKE_STUMBLE, and a whiffed check's own CHECK_MISS).
static func control_state(s: Skater) -> String:
	match s.state:
		Skater.State.HEADLESS:
			return "headless"
		Skater.State.EXPLODED:
			return "exploded"
		Skater.State.DOWN:
			return "down"
		Skater.State.GETUP:
			return "getup"
		Skater.State.PINNED:
			return "pinned"
	if s.rooted > 0.0:
		return "rooted"
	if s.stun > 0.0:
		return "stunned"
	return ""


## #393: adds this tick to the loss-of-control budget (control). Play only, never practice.
func _count_control(dt: float) -> void:
	if phase != Phase.PLAY:
		return
	control_play += dt
	var outs := [0, 0]
	for s in skaters:
		if s.is_goalie() or not control.has(s.id) or benched.has(s.id) or s.sitting:
			continue
		var k := control_state(s)
		if k != "":
			control[s.id][k] += dt
		if s.out_of_play():
			outs[s.team] += 1
		if silencer(s) != null:
			control[s.id]["silenced"] += dt
	if outs[0] != outs[1]:
		control_short[0 if outs[0] > outs[1] else 1] += dt
	if outs[0] + outs[1] > 0:
		control_out += dt


## #393: the budget for PlayLog's end line: {play, short [team 0's, team 1's], out, by: {id: {state: s}}}, rounded.
func control_lines() -> Dictionary:
	var by := {}
	for id in control:
		var row := {}
		for k in control[id]:
			row[k] = snappedf(float(control[id][k]), 0.01)
		by[str(id)] = row
	return {"play": snappedf(control_play, 0.01), "short": [snappedf(control_short[0], 0.01),
			snappedf(control_short[1], 0.01)], "out": snappedf(control_out, 0.01), "by": by}


# --- People and bots' presses --------------------------------------------------------------------------------------

## A shot's speed for a class's stats (Skater.ROLES) at `power` (the meter, MIN_POWER..1): SHOT_MIN at the bottom up to
## the class's "shot" at the top, in a straight line (#130: the bottom raised from 14 to 22 m/s, the top as it was, so a
## tap leaves fast and the low end is flatter); the Ranger's full_shot at FULL_POWER or more (#115).
## Every shot SHOT_EXTRA faster (#365).
static func shot_speed_for(st: Dictionary, power: float) -> float:
	return _shot_base(st, power) + SHOT_EXTRA


## shot_speed_for before #365's SHOT_EXTRA (the class's numbers as they are in Skater.ROLES).
static func _shot_base(st: Dictionary, power: float) -> float:
	power = clampf(power, MIN_POWER, 1.0)
	if power >= FULL_POWER:
		return float(st.get("full_shot", st["shot"])) * SLAP_BOOST   # the slap (#228; the Ranger's from her full_shot)
	return lerpf(SHOT_MIN, float(st["shot"]), power)


## The meter's value for a button held `t` s: up for FILL s, down for FILL s.
static func meter(t: float) -> float:
	if t < FILL:
		return t / FILL
	return maxf(1.0 - (t - FILL) / FILL, 0.0)


## The shot LT held `t` s makes if let go now (#217), for a person: [type, power]: a snap (under SNAP_T: SNAP_POWER), a
## wrist shot (the meter's power, up to WRIST_TOP) or, from the meter's top on, a slap (power 1).
static func held_shot(t: float) -> Array:
	if t < SNAP_T:
		return [SNAP, SNAP_POWER]
	if t >= FILL:
		return [SLAP, 1.0]
	return [WRIST, wrist_power(meter(t))]


## The perfect shot (#329) LT let go after `t` s makes: WRIST or SLAP, "" outside both bands.
static func held_perfect(t: float) -> String:
	for type: String in PERFECT:
		var band: Vector2 = PERFECT[type]
		if t >= band.x and t < band.y:
			return type
	return ""


## How fast a perfect shot of `type` leaves (#329; SHOT_EXTRA on top, #365).
static func perfect_speed(st: Dictionary, type: String) -> float:
	return boosted(shot_speed_for(st, 1.0), type)


## A shot that would leave at `top` (m/s, SHOT_EXTRA in it) at the meter's top, let go in `type`'s gold band (#364): the
## boost multiplies the shot's own speed, SHOT_EXTRA (#365) stays added once.
static func boosted(top: float, type: String) -> float:
	return (top - SHOT_EXTRA) * float(PERFECT_BOOST[type]) + SHOT_EXTRA


## How long the goalie sees a wrist shot of `s`'s coming (#217), a `perfect` one (#329) longer close in.
func wrist_warn(s: Skater, perfect: bool) -> float:
	if not perfect:
		return WRIST_WARN
	return lerpf(PERFECT_CLOSE, WRIST_WARN, clampf(inverse_lerp(PERFECT_NEAR.x, PERFECT_NEAR.y, _goal_dist(s.team, blade_spot(s))), 0.0, 1.0))


## The perfect shot (#329) this person letting go of LT now makes ("" none). Online the meter they let go by is drawn late,
## so their own PC's count of it decides (Intent.held), when it is one the host can believe. A guided shot has one too since
## #364 (it had none before: the magic steers that one).
func perfect_of(s: Skater, it: Intent) -> String:
	var t := s.charge_t
	if it.held >= 0.0 and it.held <= t + 0.05 and it.held >= t - HELD_LAG:
		t = it.held
	return held_perfect(t)


## The power a person's shot would leave with now (#217; the Developer overlay's arc): held_shot's, -1 when LT isn't
## held.
## A wrist shot's power for the meter at `m` (0-1) (#228): from the snap's up to WRIST_TOP.
static func wrist_power(m: float) -> float:
	return lerpf(WRIST_LOW, WRIST_TOP, clampf(m, 0.0, 1.0))


static func held_power(s: Skater) -> float:
	if s.slap_t >= 0.0:
		return 1.0
	if s.charge_t < 0.0:
		return -1.0
	return float(held_shot(s.charge_t)[1])


## A slap's wind-up starts (#217): an event for the views, the sounds and the log.
func _slap_windup(s: Skater) -> void:
	events.append({"kind": "slap_windup", "who": s.id})
	stats["slap_windups"][s.team] += 1


## The next shot _let_go sends is this type, the goalie warned `warn` s before it leaves (#217); a perfect one (#329)?
func _shoot_as(type: String, warn: float, perfect := false) -> void:
	_next_type = type
	_next_warn = warn
	_next_perfect = perfect


## Every tick (#217): a wound-up slap. It is lost with the puck or the skater's footing (knocked down, a deke, a pass);
## let go (slap_go), it leaves once SLAP_WINDUP into the wind-up: a person's at the crosshair as it leaves, a bot's at
## its target, at power 1, the goalie warned for the whole wind-up (up to SLAP_WARN_MAX).
func _slap_tick(s: Skater, it: Intent, free: bool, dt: float) -> void:
	if s.slap_t < 0.0:
		return
	if not s.has_puck or not free or phase != Phase.PLAY or s.pass_t >= 0.0:
		s.slap_t = -1.0
		s.slap_go = false
		return
	s.slap_t += dt
	# a bot's perfect slap (#364) waits for its gold band's start, as a person's has to (at the peak, the wind-up is longer)
	var need: float = maxf((PERFECT[SLAP] as Vector2).x - FILL, SLAP_WINDUP) if s.slap_perfect and it.aim == Vector3.ZERO else SLAP_WINDUP
	if not s.slap_go or s.slap_t < need - 0.0001 or in_legs(s):   # (#218: a puck between the legs waits)
		return
	var warn := minf(s.slap_t, SLAP_WARN_MAX)
	s.slap_t = -1.0
	s.slap_go = false
	_shoot_as(SLAP, warn, s.slap_perfect)
	if it.aim != Vector3.ZERO:
		_release_intent(s, it, 1.0, false)
	else:
		var bot := Intent.new()
		bot.target = s.slap_target
		bot.power = 1.0
		_release_intent(s, bot, 1.0, false)


func _actions(s: Skater, it: Intent, dt: float) -> void:
	var person := it.aim != Vector3.ZERO
	var pressed := it
	if s.reel > 0.0:               # staggered (#505): every button is up, so one still held counts from when he's over it
		var up := Intent.new()
		up.move = it.move
		up.stick = it.stick
		up.aim = it.aim
		up.aim_from = it.aim_from
		up.lag = it.lag
		it = up
	if s.state == Skater.State.BOW and person and s.state_t < BOW_LOOSE:
		s.bow_at = bow_aim(s, it)      # a person keeps aiming through the draw (#115)
	if person:
		_remember_stick(s, it, dt)
	var catching := s.catch_t >= 0.0
	_swing_tick(s, it, person, dt)   # #348: the one-timer's swing
	var free := s.can_act() and phase != Phase.OVER
	var body := it.body
	var check := it.check
	if person:
		var up_now := free and s.reel <= 0.0
		body = _early_press(s, "body", pressed.body, up_now and not s.has_puck and s.cooldown <= 0.0 and s.rooted <= 0.0, dt) or body
		check = _early_press(s, "check", pressed.check,
				up_now and (s.cooldown <= 0.0 and s.rooted <= 0.0 if s.has_puck else s.poke_cd <= 0.0), dt) or check
	_slap_tick(s, it, free, dt)    # #217: a slap's wind-up, and the slap once it's let go
	# Shoot (LT): the meter, the release, the fake; without the puck, the one-timer. Not while a pass is charging (#86).
	# How long it was held picks the shot (#217: held_shot): a tap is a snap, part way up a wrist shot, the top a slap.
	if it.shoot and free and phase != Phase.GOAL and phase != Phase.WHISTLE and s.pass_t < 0.0:
		if s.charge_t < 0.0 and not s.faked:
			s.charge_t = 0.0
		elif s.charge_t >= 0.0:
			s.charge_t += dt
			if person and s.has_puck and s.charge_t >= FILL and s.slap_t < 0.0 and phase == Phase.PLAY:
				s.slap_t = 0.0             # the meter's top: the slap's wind-up starts (the goalie can see it)
				_slap_windup(s)
			if person and s.charge_t >= FILL * 2.0:
				s.charge_t = -1.0
				s.faked = true
				s.fake_t = 0.0 if s.has_puck else -1.0   # (#218: a dangle within FAKE_DANGLE sells it)
				s.slap_t = -1.0            # held to the bottom: the fake, the wind-up with it
				s.slap_go = false
	elif not it.shoot and in_legs(s):
		pass                    # between the legs (#218): the puck is off the stick; the shot waits for it
	elif not it.shoot:
		if s.charge_t >= 0.0 and s.has_puck and free and phase == Phase.PLAY and (person or it.target != Vector3.ZERO):
			var perfect := perfect_of(s, it) if person else ""      # #329
			if person and s.slap_t >= 0.0 and perfect != WRIST:
				s.slap_perfect = perfect == SLAP
				s.slap_go = true           # the slap leaves once its wind-up is long enough (_slap_tick)
				_slap_tick(s, it, free, 0.0)
			else:
				var hs := held_shot(s.charge_t) if person else [WRIST, wrist_power(it.power)]
				if perfect == WRIST:
					s.slap_t = -1.0        # (online: the host's count had already run on into the wind-up)
					hs = [WRIST, WRIST_TOP]
				_shoot_as(hs[0], wrist_warn(s, perfect == WRIST) if hs[0] == WRIST else 0.0, perfect == WRIST)
				_release_intent(s, it, maxf(float(hs[1]), MIN_POWER), false)
		s.charge_t = -1.0
		s.faked = false
	if not person and it.shoot and s.has_puck and it.target != Vector3.ZERO and free and phase == Phase.PLAY \
			and s.slap_t < 0.0 and not catching and not in_legs(s):
		# A bot's shot (#217): the type it asks for (Intent.shot_type; a wrist shot when it doesn't say)
		match it.shot_type:
			SLAP:
				s.slap_t = 0.0
				s.slap_go = true
				s.slap_perfect = it.perfect    # (#329: a bot's, BotMind.perfect)
				s.slap_target = it.target
				_slap_windup(s)
			SNAP:
				_shoot_as(SNAP, 0.0)
				_release_intent(s, it, SNAP_POWER, false)
			_:
				_shoot_as(WRIST, wrist_warn(s, it.perfect), it.perfect)
				_release_intent(s, it, wrist_power(it.power), false)
		s.charge_t = -1.0
	if not person and s.slap_t >= 0.0:
		s.charge_t = -1.0              # a bot winding up holds no meter
	s.one_timer = s.wind_t >= 0.0
	if not s.has_puck:
		s.charge_t = -1.0              # #348: no meter without the puck: the timing is the power
		s.faked = false
	s.charge = meter(s.charge_t) if s.charge_t >= 0.0 and person else -1.0
	if not person and it.windup > 0.0 and s.has_puck and free:
		s.shot_kind = it.shot_type if it.shot_type != "" else WRIST
		s.charge = it.windup           # #333: a bot winding up: the stick drawn back
	if s.has_puck and (s.charge >= 0.0 or s.slap_t >= 0.0):      # #443: the way it will go, for the view's stick
		var way := it.aim if person else (s.slap_target if s.slap_t >= 0.0 else it.target) - s.pos
		way.y = 0.0
		if way.length() > 0.1:
			s.shot_way = way.normalized()
	_a_button(s, it, person, free, dt)
	_dangle_input(s, it, free, dt)
	if not free or phase != Phase.PLAY:
		return
	# The class ability (#62, Y / V): the character's own move, if it has one. The barbarian's swing (#63) needs the
	# stick free: not with the puck (Claude's choice).
	# A Cleric's silence (#175): an opponent near her presses Y for nothing (no cooldown spent; a "silenced" event).
	var y := it.ability
	if y and s.ability_cd <= 0.0 and (s.ability() != "" or (s.has_puck and s.puck_ability() != "")):
		var c := silencer(s)
		if c != null:
			y = false
			events.append({"kind": "silenced", "who": s.id, "by": c.id})
			stats["silenced"][c.team] += 1
	if y and s.ability_cd <= 0.0 and Kits.y(self, s, it):   # the December classes (#386 on), with or without the puck
		return
	# Y with the puck (tickets 160-164): the class's with-the-puck ability, when it has one built (_puck_ability).
	if y and s.ability_cd <= 0.0 and s.has_puck and s.puck_ability() != "" and _puck_ability(s, it):
		return
	if y and s.ability_cd <= 0.0 and s.ability() == "swing" and not s.has_puck:
		_swing(s, it)
		return
	# The Ranger's arrow (#115): the stick is the bow, so not with the puck either (Claude's choice).
	if y and s.ability_cd <= 0.0 and s.ability() == "arrow" and not s.has_puck:
		_bow(s, it)
		return
	# The Sorcerer's freeze (#159): the stick is her staff, so not with the puck either (Claude's choice). The puck out of
	# her reach: no cast and no cooldown spent (a "freeze_none" event: the HUD says why).
	if y and s.ability_cd <= 0.0 and s.ability() == "freeze" and not s.has_puck:
		var why := freeze_why(s)
		if why == "":
			_freeze(s)
			return
		events.append({"kind": "freeze_none", "who": s.id, "why": why})
		stats["freeze_none"][s.team] += 1
	# The Paladin's smite (#123): the stick slammed down where he is. Since #161 without the puck only: Y with it is his
	# holy light (_puck_ability, above).
	if y and s.ability_cd <= 0.0 and s.ability() == "smite":
		_smite(s, it)
		return
	# The Druid's roots (#141, #156): the stick points and stamps, so not with the puck (Y with it is his penguin, ticket
	# 164: _puck_ability, above). Without it Y always casts along the way he aims and the cooldown always runs, whoever
	# the line holds (no target needed, so no "roots_none" any more). The penguin shares the cooldown, so the roots are
	# never ready while he is one.
	if y and s.ability_cd <= 0.0 and s.ability() == "roots" and not s.has_puck:
		_roots(s, it)
		return
	# The Rogue's smoke bomb (#174): thrown with the bottom hand, so not with the puck (Y with it is his wrap-around).
	if y and s.ability_cd <= 0.0 and s.ability() == "smoke" and not s.has_puck:
		_smoke(s, it)
		return
	# The Cleric's holy shield (#175): on a teammate, never with the puck (Y with it is her guided shot). Nobody to
	# shield: no cast and no cooldown spent (a "shield_none" event: the HUD says so).
	if y and s.ability_cd <= 0.0 and s.ability() == "shield" and not s.has_puck:
		var mate := shield_target(s, it)
		if mate != null:
			_shield(s, mate)
			return
		events.append({"kind": "shield_none", "who": s.id})
		stats["shield_none"][s.team] += 1
	# The Monk's flurry (#173): the stick is busy jabbing, so not with the puck (Y with it is his burst).
	if y and s.ability_cd <= 0.0 and s.ability() == "flurry" and not s.has_puck:
		_flurry(s, it)
		return
	# The body check (#75: LB / E; Sean's hit, moved from X): a lunge where the left stick points, the outcome by size
	# and force when it lands (_hit). Not with the puck: the stick is busy with it (Claude's choice).
	if body and s.cooldown <= 0.0 and not s.has_puck and s.rooted <= 0.0:   # held by roots (#156): no lunge
		var dir := _move_dir(s, it)
		var run := s.vel.dot(dir)
		s.vel = dir * clampf(run + CHECK_LUNGE, CHECK_MIN, CHECK_MAX)
		s.facing = atan2(dir.x, dir.z)
		s.hit_any = false
		s.set_state(Skater.State.CHECK)
		s.cooldown = CHECK_COOLDOWN
		return
	# The stick check (#77): X / right mouse without the puck, where the left stick points (#294), as the body check.
	if check and s.poke_cd <= 0.0 and not s.has_puck:
		_stick_check(s, _move_dir(s, it))
		return
	if check and person and not s.has_puck and s.fooled > 0.0 and s.poke_cd <= s.fooled + 0.01 and s.poke_cd > EARLY and phase == Phase.PLAY:
		events.append({"kind": "poke_none", "who": s.id, "why": "fooled"})      # (#521: not his own wait but the deke's: he's told)
	# X / right mouse with the puck: the deke.
	if check and s.cooldown <= 0.0 and s.has_puck and s.rooted <= 0.0:   # held by roots (#156): no deke
		var side := signf(it.move.dot(s.right()))
		if absf(it.move.dot(s.right())) < 0.25:
			side = -s.stick_side
		start_deke(s, side)
		_deke_beat(s)
		return


## Whether a person's press of `key` ("body" or "check") happens now (#572): pressed this tick or up to EARLY ago, and `ready`. One
## that isn't ready is kept; it is gone with the puck coming to him or leaving him, or play stopping.
func _early_press(s: Skater, key: String, pressed: bool, ready: bool, dt: float) -> bool:
	var kept: Dictionary = _early[key]
	if pressed:
		kept[s.id] = [0.0, s.has_puck]
	elif kept.has(s.id):
		kept[s.id][0] += dt
	else:
		return false
	var good: bool = phase == Phase.PLAY and kept[s.id][0] <= EARLY + 0.0001 and kept[s.id][1] == s.has_puck
	if ready and good and not pressed:
		events.append({"kind": "early", "who": s.id, "key": key, "ago": kept[s.id][0]})      # (the play log: that press did it)
	if ready or not good:
		kept.erase(s.id)
	return ready and good


## Whether a loose puck is about to come onto `s`'s stick (#572): within EARLY, one he can take, and no opponent's shot (that
## one he kneels for, #154).
func _about_to_have(s: Skater) -> bool:
	if puck.holder >= 0 or puck.frozen > 0.0 or puck.pos.y > PICK_HIGH or s.no_pick > EARLY or Kits.cant_take(self, s):
		return false
	if (puck.shot_by >= 0 and puck.last_team != s.team) or (puck.vel - s.vel).length() > RECEIVE_MAX:
		return false
	return float(puck_comes(s, puck)[0]) <= EARLY


## A person's A for the pass (#572): a press as the puck is about to reach him, or with it but still busy (getting up, just out
## of a move), is kept up to EARLY and starts the pass as soon as it can; let go by then, it is a tap's pass.
func _early_pass(s: Skater, down: bool, free: bool, dt: float) -> void:
	if down:
		_early_a.erase(s.id)
		if (s.has_puck and not free) or (not s.has_puck and _about_to_have(s)):
			_early_a[s.id] = 0.0
	elif _early_a.has(s.id):
		_early_a[s.id] += dt
	if not _early_a.has(s.id):
		return
	if phase != Phase.PLAY or _early_a[s.id] > EARLY + 0.0001 or (not s.has_puck and not _about_to_have(s)):      # (somebody else got it: he kneels)
		_early_a.erase(s.id)
	elif s.has_puck and free and not in_legs(s):
		var ago: float = _early_a[s.id]
		_early_a.erase(s.id)
		if s.pass_t < 0.0 and s.charge_t < 0.0 and s.slap_t < 0.0:
			s.pass_t = 0.0
			events.append({"kind": "early", "who": s.id, "key": "pass", "ago": ago})


# --- The one-timer's timing (#348) ------------------------------------------------------------------------------------

## The window (s either side of perfect) `s` can one-time a puck coming at `speed` (m/s, against his own skating).
static func swing_window(s: Skater, speed: float) -> float:
	return minf(SWING_T, SWING_FAR / maxf(speed, 0.1)) * float(s.stats().get("swing", 1.0))


## The power (0..1) of a one-timer let go `e` s off perfect, the window being `w`.
static func swing_power(e: float, w: float) -> float:
	return lerpf(1.0, SWING_EDGE, clampf(inverse_lerp(SWING_SWEET * w / SWING_T, w, absf(e)), 0.0, 1.0))


## When the loose puck comes within `s`'s reach, as it and he go now: [s until then (INF: it goes by), s until it is
## nearest his blade (below 0: that was before), how near that is, m].
static func puck_comes(s: Skater, pk: Puck) -> Array:
	var v := Vector2(pk.vel.x - s.vel.x, pk.vel.z - s.vel.z)
	var b := s.blade()
	var p := Vector2(pk.pos.x - b.x, pk.pos.z - b.z)
	var vv := v.length_squared()
	if vv < 0.01:
		return [0.0 if p.length() < PICK_BLADE else INF, 0.0, p.length()]
	var first := INF
	for c in [[p, PICK_BLADE], [Vector2(pk.pos.x - s.pos.x, pk.pos.z - s.pos.z), PICK_BODY]]:
		var q: Vector2 = c[0]
		var mid := -q.dot(v) / vv
		var half := float(c[1]) * float(c[1]) - (q + v * mid).length_squared()
		if half > 0.0 and mid + sqrt(half / vv) > 0.0:
			first = minf(first, maxf(mid - sqrt(half / vv), 0.0))
	var near := -p.dot(v) / vv
	return [first, near, (p + v * near).length()]


## Whether LT let go this tick is a one-timer on time (the tools' and tests' hands; a bot reads it with his error on top).
static func let_go_now(s: Skater, pk: Puck) -> bool:
	return s.wind_t >= SWING_HOLD - 0.0001 and s.swing_t < 0.0 and pk.holder < 0 and float(puck_comes(s, pk)[0]) <= DT


## Every tick, before the rest of his buttons: LT held without the puck draws the stick back (wind_t). A person's
## held stick one-times the puck as it comes (_pickups, #375); online, a press up to their lag after it came still does
## (catch_t). A bot's let-go swings (swing_t; _pickups meets the puck with it), and whiffs when nothing came within its
## window; let go just after he took the puck with the stick back (catch_t), that is the one-timer too, a late one. A bot
## swings only when it means to (Intent.swing).
func _swing_tick(s: Skater, it: Intent, person: bool, dt: float) -> void:
	s.whiff = maxf(s.whiff - dt, 0.0)
	var lag := clampf(it.lag, 0.0, SWING_LAG)
	var meant := it.swing
	if s.has_puck:
		s.wind_t = -1.0
		s.swing_t = -1.0
		s.wind_off = it.shoot
		if s.catch_t < 0.0:
			return
		s.catch_t += dt
		if person:
			# #375: online, LT pressed on their screen as it came reaches the host up to `lag` s after.
			if it.shoot and s.catch_t <= lag + 0.0001 and s.can_act() and phase == Phase.PLAY and not in_legs(s):
				_swing_hit(s, it, 0.0, swing_window(s, s.catch_v))
			elif s.catch_t > lag + 0.0001:
				s.catch_t = -1.0
			return
		s.charge_t = -1.0
		var w := swing_window(s, s.catch_v)
		if not it.shoot:
			if meant and absf(s.catch_t - lag) <= w + 0.0001 and s.can_act() and phase == Phase.PLAY and not in_legs(s):
				_swing_hit(s, it, s.catch_t - lag, w)
			elif meant and s.catch_t - lag > w:
				_swing_late(s)
			s.catch_t = -1.0
		elif s.catch_t > w + (SWING_LAG if it.lag > 0.0 else 0.0) + 0.0001:
			s.catch_t = -1.0
			_swing_late(s)
		return
	s.catch_t = -1.0
	if s.swing_t >= 0.0:
		if s.state != Skater.State.SHOOT or phase != Phase.PLAY:
			s.swing_t = -1.0           # (floored, or the whistle)
			return
		s.swing_t += dt
		if s.swing_t > s.swing_w + 0.0001:
			_whiff(s)
		return
	if not it.shoot:
		s.wind_off = false
	if it.shoot and not s.wind_off and s.can_act() and phase != Phase.OVER:
		s.wind_t = maxf(s.wind_t, 0.0) + dt
		return
	var held := s.wind_t
	s.wind_t = -1.0
	if person or it.shoot or held < SWING_HOLD - 0.0001 or not meant or not s.can_act() or phase != Phase.PLAY:
		return                         # (#375: a person's let-go does nothing)
	s.swing_w = swing_window(s, (puck.vel - s.vel).length() if puck.holder < 0 else 0.0)
	s.swing_d = Vector2(puck.pos.x - s.blade().x, puck.pos.z - s.blade().z).length()
	s.swing_t = lag
	s.set_state(Skater.State.SHOOT)
	if s.swing_t > s.swing_w + 0.0001:
		_whiff(s)


## Too late: he has the pass, and the hold is an ordinary shot's.
func _swing_late(s: Skater) -> void:
	stats["swings_held"][s.team] += 1
	events.append({"kind": "swing_held", "who": s.id})


## The swing is called off: nothing held, nothing to get over.
func _swing_off(s: Skater) -> void:
	s.wind_t = -1.0
	s.swing_t = -1.0
	s.catch_t = -1.0
	s.whiff = 0.0


## The one-timer: `e` s off perfect (below 0 early), the window `w`: his shot where he aims, its power by the timing (a
## bot's no more than it asked for).
func _swing_hit(s: Skater, it: Intent, e: float, w: float) -> void:
	var power := swing_power(e, w)
	var from := s.swing_d if e <= 0.0 else 0.0
	if it.aim == Vector3.ZERO and it.power > 0.0:
		power = minf(power, it.power)
	_swing_off(s)
	s.charge_t = -1.0
	stats["swings_hit"][s.team] += 1
	_release_intent(s, it, power, true)
	for ev in events:
		if ev["kind"] == "shot" and int(ev["who"]) == s.id:
			ev["timing"] = e
			ev["window"] = w
			ev["timed"] = power
			ev["d"] = from


## A swing at nothing: the stick goes through the air and he has SWING_MISS s to get over it, skating on. The "whiff"
## event says why: "early" (the puck was on its way), "late" (gone by already) or "far" (never in his reach, or on
## somebody's stick), `t` s off perfect (early below 0; for "far" 0) and `d` m the puck was from his blade as he let go.
func _whiff(s: Skater) -> void:
	var why := "far"
	var t := 0.0
	if puck.holder < 0:
		var c := puck_comes(s, puck)
		if float(c[0]) <= 1.0:
			why = "early"
			t = -(s.swing_t + float(c[0]))
		elif float(c[1]) < -s.swing_t and float(c[1]) > -1.0 and float(c[2]) < PICK_BLADE:
			why = "late"
			t = -float(c[1]) - s.swing_t
	s.swing_t = -1.0
	s.whiff = SWING_MISS * float(s.stats().get("whiff", 1.0))
	s.no_pick = maxf(s.no_pick, s.whiff)
	s.rock(Vector3.ZERO, s.whiff, SWING_WOBBLE)
	s.set_state(Skater.State.SHOOT)
	stats["whiffs"][s.team] += 1
	events.append({"kind": "whiff", "who": s.id, "why": why, "t": t, "d": s.swing_d, "pos": s.blade()})


## The pass button (#86: A / Space). A person's: pressed with the puck it starts charging
## (pass_t; the meter, pass_meter, fills in FILL s and stays full: no fake), and letting go passes along the ice the way
## the left stick points relative to the skater (pass_way), straight ahead when it's centred, at the meter's pass speed.
## Only a press made with the puck passes (or up to EARLY before it came, #572: _early_pass): holding A from longer before does nothing on the let-go. Not while
## shoot is charging (nor shoot while this is). Without the puck it's the block (#154, people and bots alike): a press
## made without the puck, held, drops the skater to one knee (BLOCK, a "kneel" event) as soon as it's free to (skating
## or stopping, in play); letting go, the puck coming to its stick or play stopping gets it up (BLOCK_UP, "kneel_up").
## A bot presses it with `target` set and power given: it passes through the target at once, the way it chose (power
## DROP_POWER: a drop pass, #298).
func _a_button(s: Skater, it: Intent, person: bool, free: bool, dt: float) -> void:
	var down: bool = it.pass_held and not bool(_a_was.get(s.id, false))
	_a_was[s.id] = it.pass_held
	if person:
		_early_pass(s, down, free, dt)
	if down and not s.has_puck:
		_a_block[s.id] = true
	if not it.pass_held or s.has_puck:
		_a_block[s.id] = false
	if s.state == Skater.State.BLOCK and (not it.pass_held or s.has_puck or phase != Phase.PLAY):
		s.set_state(Skater.State.BLOCK_UP)
		events.append({"kind": "kneel_up", "who": s.id})
	elif bool(_a_block.get(s.id, false)) and not _early_a.has(s.id) and free and phase == Phase.PLAY and s.charge_t < 0.0 and not s.one_timer:
		s.set_state(Skater.State.BLOCK)
		events.append({"kind": "kneel", "who": s.id})
		stats["kneels"][s.team] += 1
	if not person:
		if it.pass_held and s.has_puck and it.target != Vector3.ZERO and free and phase == Phase.PLAY and s.slap_t < 0.0 and not in_legs(s):
			if it.power == DROP_POWER:
				drop_puck(s, -s.forward())
			else:
				_bot_pass(s, it.target, it.power)
		s.pass_t = -1.0
		s.pass_charge = -1.0
		return
	if it.pass_held and s.has_puck and free and phase != Phase.GOAL and phase != Phase.WHISTLE:
		if s.pass_t >= 0.0:
			s.pass_t += dt
		elif down and s.charge_t < 0.0 and s.slap_t < 0.0:   # (#217: not while a slap winds up)
			s.pass_t = 0.0
	elif not it.pass_held and in_legs(s):
		pass                    # between the legs (#218): the pass waits for the puck to come back to the stick
	elif not it.pass_held:
		if s.pass_t >= 0.0 and s.has_puck and free and phase == Phase.PLAY:
			var way := stick_way(s, it)
			if is_drop(s, it):
				drop_puck(s, way, true)
			elif it.easy_pass:
				_easy_pass(s, way, pass_meter(s.pass_t))
			else:
				pass_puck(s, way if way != Vector3.ZERO else s.forward(), pass_meter(s.pass_t), way != Vector3.ZERO)
		s.pass_t = -1.0
	else:
		s.pass_t = -1.0
	s.pass_charge = pass_meter(s.pass_t) if s.pass_t >= 0.0 else -1.0


## The pass's meter (#86) for A held `t` s: PASS_TAP for a tap, up to 1 at FILL s, then it stays full (no fake: the
## fake is shoot's).
static func pass_meter(t: float) -> float:
	return lerpf(PASS_TAP, 1.0, clampf(t / FILL, 0.0, 1.0))


## Which way a person's pass goes (#86), on the ice, unit: the left stick's way relative to the skater (stick_way), or
## straight ahead (the way it faces) when the stick is centred.
## With easy passing on (#212, `it.easy_pass`, not a goalie) it is where easy_aim would send it now, at the meter as it
## stands (a tap's while A isn't held): the dev overlay's pass arrow (#169) shows that. A drop pass (#298) isn't aimed.
func pass_way(s: Skater, it: Intent) -> Vector3:
	var way := stick_way(s, it)
	var base := way if way != Vector3.ZERO else s.forward()
	if it.easy_pass and not s.is_goalie() and not is_drop(s, it):
		var ez := easy_aim(s, base, pass_meter(s.pass_t) if s.pass_t >= 0.0 else PASS_TAP, way == Vector3.ZERO)
		if ez.has("way"):
			return ez["way"]
	return base


## Easy passing (#212): where a pass from `s` at the meter's `power` goes to reach a teammate, `want` the way the person
## asked for (the left stick's, or straight ahead). The teammate (no goalie, none out of play) whose blade lies at the
## smallest angle from `want`, within EASY_CONE; then the lead: the earliest time t at which a puck sliding from the
## blade at the pass's speed, slowed by the ice (Puck.ICE_DRAG and AIR_DRAG, puck_run), has gone as far as the
## teammate's blade will be after t s at its velocity now. Returns {to, ang (degrees off `want`), why} and, when it
## reaches them within EASY_LEAD_MAX s, {way (unit, on the ice), at (the led spot), lead (s)}; with nobody in the cone
## {to: -1, why}. Pure: changes nothing.
func easy_aim(s: Skater, want: Vector3, power: float, ahead := false) -> Dictionary:
	want = Vector3(want.x, 0.0, want.z).normalized()
	var speed := lerpf(PASS_MIN, PASS_MAX, clampf(power, MIN_POWER, 1.0))
	var from := blade_spot(s)
	from.y = 0.0
	var best: Skater = null
	var best_ang := EASY_CONE
	for o in team_skaters(s.team):
		if o == s or o.out_of_play():
			continue
		var d := o.blade() - from
		d.y = 0.0
		if d.length() < 0.5:
			continue
		var ang := want.angle_to(d)
		if ang <= best_ang:
			best_ang = ang
			best = o
	if best == null:
		return {"to": -1, "why": "nobody within %d degrees" % roundi(rad_to_deg(EASY_CONE))}
	var out := {"to": best.id, "ang": rad_to_deg(best_ang)}
	var q := best.blade()
	q.y = 0.0
	var v := Vector3(best.vel.x, 0.0, best.vel.z)
	var gap := func(t: float) -> float: return puck_run(speed, t) - (q + v * t - from).length()
	# The first time the puck has caught up: step out from 0, then halve the step that crossed.
	var lo := 0.0
	var hi := -1.0
	var t := 0.0
	while t < EASY_LEAD_MAX:
		t = minf(t + 0.05, EASY_LEAD_MAX)
		if float(gap.call(t)) >= 0.0:
			hi = t
			break
		lo = t
	if hi < 0.0:
		out["why"] = "out of reach (moving away faster than the puck slows)" if v.length() > 0.5 else "out of reach"
		return out
	for i in 16:
		var mid := (lo + hi) * 0.5
		if float(gap.call(mid)) >= 0.0:
			hi = mid
		else:
			lo = mid
	var at := q + v * hi
	out["way"] = (at - from).normalized()
	out["at"] = at
	out["lead"] = hi
	var near := "nearest straight ahead" if ahead else "nearest the stick's way"
	out["why"] = "%s, led %.2f s" % [near, hi] if v.length() > 0.5 else near + ", standing still"
	return out


## How far a puck let go along the ice at `v0` m/s has slid after `t` s (#212): Puck.sub_step's ice slowing,
## dv/dt = -(ICE_DRAG + AIR_DRAG v^2), solved; it stops for good once v reaches 0.
static func puck_run(v0: float, t: float) -> float:
	var a := Puck.ICE_DRAG
	var b := Puck.AIR_DRAG
	var k := sqrt(a * b)
	var th0 := atan(v0 * sqrt(b / a))
	var tt := clampf(t, 0.0, th0 / k)
	return log(cos(th0 - k * tt) / cos(th0)) / b


## A person's easy pass on letting go of A (#212): at the teammate easy_aim picks, led; with nobody to aim at, the plain
## pass (the stick's way, straight ahead with it centred). The pass event gains `easy`: {to, why, and lead, ang when
## aimed}; `to` is the teammate aimed at.
func _easy_pass(s: Skater, stick: Vector3, power: float) -> void:
	var base := stick if stick != Vector3.ZERO else s.forward()
	var ez := easy_aim(s, base, power, stick == Vector3.ZERO)
	if ez.has("way"):
		pass_puck(s, ez["way"], power, stick != Vector3.ZERO)
		events[-1]["to"] = int(ez["to"])
	else:
		pass_puck(s, base, power, stick != Vector3.ZERO)
	var info := {"to": int(ez["to"]) if ez.has("way") else -1, "why": String(ez["why"])}
	if ez.has("way"):
		info["lead"] = float(ez["lead"])
		info["ang"] = float(ez["ang"])
	events[-1]["easy"] = info


## A pass along the ice from `s`'s blade along `way` at the meter's pass speed for `power` (#86). The pass event's `to`
## is the teammate whose blade lies closest along that line, within PICK_BLADE + PICK_BODY of it (-1 for nobody): a
## hint for the logs; the puck goes exactly the way it was sent and the usual pick-up rules decide who gets it. The
## event also carries `way` and `stick` (the left stick steered it; false: straight ahead, the stick centred).
func pass_puck(s: Skater, way: Vector3, power: float, by_stick := false) -> void:
	way = Vector3(way.x, 0.0, way.z).normalized()
	power = clampf(power, MIN_POWER, 1.0)
	var from := blade_spot(s)
	var to := -1
	var best := INF
	for o in team_skaters(s.team):
		if o == s or o.out_of_play():
			continue
		var d := o.blade() - from
		d.y = 0.0
		var along := d.dot(way)
		var off := (d - way * along).length()
		if along > 0.5 and off < PICK_BLADE + PICK_BODY and along < best:
			best = along
			to = o.id
	aim_pt = Riftweaver.meet_point(self, from, way * lerpf(PASS_MIN, PASS_MAX, power), to)   # #460
	_let_go(s, way * lerpf(PASS_MIN, PASS_MAX, power), false, to, false, power)
	events[-1]["way"] = way
	events[-1]["stick"] = by_stick


## The drop pass (#298): whether A let go now is one for this person: a tap so far (DROP_TAP), the left stick pulled
## firmly (now, or within STICK_GRACE s, as stick_way) to within DROP_CONE of straight back from the skater.
func is_drop(s: Skater, it: Intent) -> bool:
	if s.is_goalie() or s.pass_t > DROP_TAP:
		return false
	if left_stick(it).length() < STICK_FIRM and _firm_age.get(s.id, INF) > STICK_GRACE:
		return false
	return stick_way(s, it).angle_to(-s.forward()) <= DROP_CONE


## Leaves the puck where it is (#298): off the blade at DROP_SPEED along `way` (straight back), whatever the skater's own
## speed, so he skates on and it stays. Anyone may take it, opponents too, but not he for DROP_NO_PICK s. A "pass" event
## like any other with `drop` true; its `to` is the nearest teammate behind the puck within DROP_NEAR (-1 nobody), a
## hint for the logs. No swing of the stick: the skater's state stays as it was.
func drop_puck(s: Skater, way: Vector3, by_stick := false) -> void:
	way = Vector3(way.x, 0.0, way.z).normalized()
	var from := blade_spot(s)
	var to := -1
	var best := DROP_NEAR
	for o in team_skaters(s.team):
		var d := Vector3(o.pos.x - from.x, 0.0, o.pos.z - from.z)
		if o != s and not o.out_of_play() and d.dot(s.forward()) < 0.0 and d.length() < best:
			best = d.length()
			to = o.id
	var was := [s.state, s.state_t]
	_let_go(s, way * DROP_SPEED, false, to, false, 0.0)
	s.state = was[0]
	s.state_t = was[1]
	s.no_pick = DROP_NO_PICK
	drop_by = s.id
	stats["drops"][s.team] += 1
	events[-1]["way"] = way
	events[-1]["stick"] = by_stick
	events[-1]["drop"] = true


## Who left the puck lying with a drop pass and can't take it back yet (#298), null when it's no such puck any more: the
## bots leave it to the others.
func dropper() -> Skater:
	if drop_by < 0 or not puck.loose() or puck.last_touch != drop_by or skaters[drop_by].no_pick <= 0.0:
		return null
	return skaters[drop_by]


## A bot's pass (#86): along the ice through `target` (a teammate's stick, led), the way it chose, at `power`.
func _bot_pass(s: Skater, target: Vector3, power: float) -> void:
	var to := -1
	for o in team_skaters(s.team):
		if o != s and o.blade().distance_to(target) < 2.5:
			to = o.id
	release(s, Vector3(target.x, 0.0, target.z), lerpf(PASS_MIN, PASS_MAX, clampf(power, MIN_POWER, 1.0)), false, to)


## Where a move goes (checks, swings): the stick, or the way the skater faces when the stick is centred. People and
## bots alike; a person's crosshair only aims shots (the owner, #12: "change the check and hit to be relative to the LS
## input, not the crosshairs"). Skating backwards (RB held, #344) a stick behind him goes ahead too: Skater.move_way.
func _move_dir(s: Skater, it: Intent) -> Vector3:
	return s.move_way(it, puck_shown())


## How far in front a skater's poke reaches, and how long it waits between pokes from the poke button (#54).
static func poke_reach(s: Skater) -> float:
	return POKE_REACH[Skater.weight_of(s.role)]


static func poke_cooldown(s: Skater) -> float:
	return POKE_COOLDOWN[Skater.weight_of(s.role)]


## The stick check starts (#77), `way` on the ice (unit; the left stick's, #294); _sticks moves the blade each tick.
func _stick_check(s: Skater, way: Vector3) -> void:
	_dodged.erase(s.id)
	s.stick_dir = way
	s.sweep_from = s.blade() - s.pos - s.forward() * maxf(s.hand_z - POKE_FROM, 0.0)
	s.sweep_from.y = 0.0
	s.sweep_f = 0.0
	s.hit_any = false
	s.tangled = false
	s.set_state(Skater.State.STICK)
	s.poke_cd = poke_cooldown(s)
	stats["sticks"][s.team] += 1
	events.append({"kind": "stick", "who": s.id, "dir": s.stick_dir})


## Where the stick check's blade is `f` (0..1) through its push (#77), from the skater's middle: from where it started
## (sweep_from) to poke_reach out along stick_dir, eased out (fast, then slowing). It comes over to that line quickly (#294:
## pointing the stick at a puck reaches it, though the blade starts off to one side).
static func sweep_at(s: Skater, f: float) -> Vector3:
	var k := 1.0 - clampf(f, 0.0, 1.0)
	var e := 1.0 - k * k
	var along := s.sweep_from.dot(s.stick_dir)
	var off := s.sweep_from - s.stick_dir * along
	return s.stick_dir * lerpf(along, maxf(poke_reach(s), along), e) + off * (1.0 - e) * (1.0 - e)


## Which side of carrier `c` its puck is being taken to right now (#294): 1 its right, -1 its left, in the middle of a deke
## or a puck across; 0 else. Not the toe drag (it pulls the puck in, away from sticks), between the legs (in_legs) or the
## shield, nor a dangle that's done.
static func puck_way(c: Skater) -> float:
	if c.state == Skater.State.DEKE:
		return signf(c.deke_dir)
	if c.dangle == Skater.DANGLE_ACROSS and c.dangle_t >= 0.0 and c.dangle_t < ACROSS_TIME:
		return signf(c.dangle_f1 - c.dangle_f0) * c.stick_side
	return 0.0


## How near the puck (at `at`, on `c`'s stick) the blade of a stick check by `by` must pass to hit it (#294): DEKE_R in the
## middle of a deke or a puck across toward the checker's side, with the puck nearer him than its carrier's body is; else
## STICK_R, so one away from him keeps the puck as safe as ever.
static func stick_r(by: Skater, c: Skater, at: Vector3) -> float:
	if c == null:
		return STICK_R
	var to := by.pos - c.pos
	to.y = 0.0
	if puck_way(c) * to.dot(c.right()) <= 0.0:
		return STICK_R
	return DEKE_R if Vector2(at.x - by.pos.x, at.z - by.pos.z).length() < to.length() else STICK_R


# --- Dangles (#218) --------------------------------------------------------------------------------------------------

## How far `s`'s dangles take the puck (DANGLE_REACH by its weight; the stick's reach: the light classes widest).
static func dangle_reach(s: Skater) -> float:
	return float(DANGLE_REACH.get(Skater.weight_of(s.role), 0.85))


## How far ahead of the skates `s` holds the puck in a toe drag, on the backhand and shielding it (#511: by his size).
static func toe_z(s: Skater) -> float:
	return s.carry_z() - TOE_BACK * dangle_reach(s)


static func backhand_z(s: Skater) -> float:
	return s.carry_z() - BACKHAND_BACK


static func shield_out(s: Skater) -> float:
	return float(PUCK_SHIELD_OUT.get(Skater.weight_of(s.role), 0.95))


## ... and in front of the skates.
static func shield_z(s: Skater) -> float:
	return float(PUCK_SHIELD_Z.get(Skater.weight_of(s.role), 0.3))


## x top speed while a skater of `role` shields the puck (PUCK_SHIELD_SLOW by weight).
static func shield_slow(role: String) -> float:
	return float(PUCK_SHIELD_SLOW.get(Skater.weight_of(role), 0.88))


## Whether `s`'s class can put the puck between its legs (LEGS_ROLES).
static func can_legs(s: Skater) -> bool:
	return s.role in LEGS_ROLES


## The left stick relative to `s` (x its right, y down: up is ahead), as the pass reads it: a person's through their
## camera (left_stick), a bot's from its move.
static func dangle_stick(s: Skater, it: Intent) -> Vector2:
	if it.aim != Vector3.ZERO:
		var ls := left_stick(it)
		return ls if ls != Vector2.ZERO else Vector2.ZERO
	var mv := Vector3(it.move.x, 0.0, it.move.z)
	return Vector2(mv.dot(s.right()), -mv.dot(s.forward()))


## The dangle a tap gives for the stick `ls` (dangle_stick, as RB went down): [kind, side] (side: where across goes,
## +1 the forehand, -1 the backhand, in Skater.stick_side units).
static func tap_dangle(s: Skater, ls: Vector2) -> Array:
	var other := -1.0 if s.hand_f > 0.0 else 1.0       # centred: across to the other side
	if ls.length() < DANGLE_FIRM:
		return [Skater.DANGLE_ACROSS, other]
	var w := ls.normalized()
	var ahead := -w.y
	var fore := w.x * s.stick_side                    # toward the forehand
	if ahead <= -0.5:
		return [Skater.DANGLE_TOE, 0.0]               # back (within 60 degrees of straight back)
	if ahead >= 0.7 and can_legs(s):
		return [Skater.DANGLE_LEGS, -1.0]             # ahead (within 45 degrees): between the legs
	if absf(fore) < 0.3:
		return [Skater.DANGLE_ACROSS, other]          # ahead for a class without it: across
	return [Skater.DANGLE_ACROSS, signf(fore)]


## Whether the puck is between `s`'s legs now (#218: the loose moment of DANGLE_LEGS): off the stick, under the body.
static func in_legs(s: Skater) -> bool:
	if s.dangle != Skater.DANGLE_LEGS or s.dangle_t < 0.0:
		return false
	var u := s.dangle_t / LEGS_TIME
	return u >= LEGS_LOOSE.x and u < LEGS_LOOSE.y


## Whether a stick check by `by` is blocked by carrier `c`'s shield (#218): the puck out on its side of the body
## (PUCK_SHIELD_COVER) and the checker over on the other side (PUCK_SHIELD_EDGE).
static func shield_blocks(c: Skater, by: Skater) -> bool:
	if c.dangle != Skater.DANGLE_SHIELD or absf(c.hand_f) < PUCK_SHIELD_COVER:
		return false
	var over := (by.pos - c.pos).dot(c.right()) * c.stick_side     # the checker's side, forehand +
	return over * signf(c.hand_f) < -PUCK_SHIELD_EDGE


## RB / Z with the puck (#218), each tick (before the moves: the dangle doesn't need the skater free, the tap does):
## a fresh press starts the hold (rb_t) and takes the stick's way; held past DANGLE_TAP, the shield; let go sooner, the
## tap's dangle (tap_dangle). Then the dangle under way moves the puck (_dangle_tick).
func _dangle_input(s: Skater, it: Intent, free: bool, dt: float) -> void:
	var down: bool = it.backward and not bool(_rb_was.get(s.id, false))
	_rb_was[s.id] = it.backward
	if s.fake_t >= 0.0:
		s.fake_t = s.fake_t + dt if s.fake_t + dt < FAKE_DANGLE or s.faked else -1.0
	if s.sold_t >= 0.0:
		s.sold_t = s.sold_t + dt if s.sold_t + dt < FAKE_SHOT else -1.0
	if not s.has_puck or s.is_goalie():
		s.rb_t = -1.0
		if s.dangle != 0 or s.hand_f != Skater.HAND_F or s.hand_z != s.carry_z():
			_dangle_clear(s)
		return
	var play := phase == Phase.PLAY
	if down and play:
		s.rb_t = 0.0
		s.rb_ls = dangle_stick(s, it)
	elif it.backward and s.rb_t >= 0.0:
		s.rb_t += dt
		if s.rb_ls.length() < DANGLE_FIRM:
			var now := dangle_stick(s, it)
			if now.length() >= DANGLE_FIRM:
				s.rb_ls = now                          # pressed centred, then pushed: that way
		if s.rb_t >= DANGLE_TAP and s.dangle != Skater.DANGLE_SHIELD and play and free and _dangle_ready(s):
			_start_dangle(s, Skater.DANGLE_SHIELD, 0.0)
	elif not it.backward and s.rb_t >= 0.0:
		if s.rb_t < DANGLE_TAP and play and free and _dangle_ready(s):
			var td := tap_dangle(s, s.rb_ls)
			_start_dangle(s, int(td[0]), float(td[1]))
		s.rb_t = -1.0
	_dangle_tick(s, dt)


## Whether a new dangle can start: none under way, or the last one's move is done (the shield: never while held).
func _dangle_ready(s: Skater) -> bool:
	match s.dangle:
		0:
			return true
		Skater.DANGLE_TOE:
			return s.dangle_t >= TOE_TIME
		Skater.DANGLE_ACROSS:
			return s.dangle_t >= ACROSS_TIME
		Skater.DANGLE_LEGS:
			return s.dangle_t >= LEGS_TIME
		Skater.DANGLE_SHIELD:
			return s.rb_t < 0.0
	return true


func _dangle_clear(s: Skater) -> void:
	s.dangle = 0
	s.dangle_t = -1.0
	s.hand_f = Skater.HAND_F
	s.hand_z = s.carry_z()


## Starts dangle `kind` on `s` (side: across's way, ACROSS only) from where the puck is now. A "dangle" event: who,
## dangle (Skater.DANGLE_NAMES), sold (a fake sold it: _fake_bite), from / to (the spot on the blade, [across, ahead]).
func _start_dangle(s: Skater, kind: int, side: float) -> void:
	var r := dangle_reach(s)
	s.dangle = kind
	s.dangle_t = 0.0
	s.dangle_f0 = s.hand_f
	s.dangle_z0 = s.hand_z
	match kind:
		Skater.DANGLE_TOE:
			s.dangle_f1 = TOE_F
			s.dangle_z1 = toe_z(s)
		Skater.DANGLE_ACROSS:
			if side > 0.0:
				s.dangle_f1 = Skater.HAND_F
				s.dangle_z1 = s.carry_z()
			else:
				s.dangle_f1 = -(BACKHAND + BACKHAND_REACH * r)
				s.dangle_z1 = backhand_z(s)
		Skater.DANGLE_LEGS:
			s.dangle_f1 = -(BACKHAND + BACKHAND_REACH * r)
			s.dangle_z1 = backhand_z(s)
		Skater.DANGLE_SHIELD:
			s.dangle_f1 = _shield_side(s, 1.0 if s.hand_f > 0.0 else -1.0) * shield_out(s)
			s.dangle_z1 = shield_z(s)
	var dname: String = Skater.DANGLE_NAMES[kind]
	stats["dangles"][s.team] += 1
	stats["dangle_" + dname][s.team] += 1
	var sold := s.fake_t >= 0.0
	if sold:
		_fake_bite(s)
	events.append({"kind": "dangle", "who": s.id, "dangle": dname, "sold": sold, "from": [s.dangle_f0, s.dangle_z0],
			"to": [s.dangle_f1, s.dangle_z1]})


## The shield's side for `s` (forehand +1, backhand -1): away from the nearest opponent skater within PUCK_SHIELD_LOOK
## (the body between them and the puck); with nobody that near, `keep`.
func _shield_side(s: Skater, keep: float) -> float:
	var best: Skater = null
	var best_d := PUCK_SHIELD_LOOK
	for o in skaters:
		if o.team == s.team or o.is_goalie() or o.out_of_play():
			continue
		var d := Vector2(o.pos.x - s.pos.x, o.pos.z - s.pos.z).length()
		if d < best_d:
			best_d = d
			best = o
	if best == null:
		return keep
	var over := (best.pos - s.pos).dot(s.right()) * s.stick_side
	if absf(over) < 0.05:
		return keep
	return -signf(over)


## Each tick: the dangle under way moves the puck on the blade (hand_f, hand_z; Skater.blade puts it there). A tap's
## dangle goes from where it was to its spot over its time (eased; between the legs dips back through the skates on the
## way), stays (TOE_KEEP, BACKHAND_KEEP) and comes back to the forehand over DANGLE_BACK. The shield goes round to the
## side away from the nearest opponent at PUCK_SHIELD_RATE while RB is held, then back the same way.
func _dangle_tick(s: Skater, dt: float) -> void:
	if s.dangle == 0:
		return
	s.dangle_t += dt
	var t := s.dangle_t
	if s.dangle == Skater.DANGLE_SHIELD:
		var to := Vector2(Skater.HAND_F, s.carry_z())
		if s.rb_t >= 0.0:
			s.dangle_f1 = _shield_side(s, signf(s.dangle_f1)) * shield_out(s)
			to = Vector2(s.dangle_f1, s.dangle_z1)
		var at := Vector2(s.hand_f, s.hand_z).move_toward(to, PUCK_SHIELD_RATE * dt)
		s.hand_f = at.x
		s.hand_z = at.y
		if s.rb_t < 0.0 and at.distance_to(to) < 0.001:
			_dangle_clear(s)
		return
	var move_t := TOE_TIME
	var keep := TOE_KEEP
	if s.dangle == Skater.DANGLE_ACROSS:
		move_t = ACROSS_TIME
		keep = BACKHAND_KEEP if s.dangle_f1 < 0.0 else ACROSS_TIME
	elif s.dangle == Skater.DANGLE_LEGS:
		move_t = LEGS_TIME
		keep = BACKHAND_KEEP
	var f := s.dangle_f1
	var z := s.dangle_z1
	if t < move_t:
		var u := t / move_t
		var e := u * u * (3.0 - 2.0 * u)
		f = lerpf(s.dangle_f0, s.dangle_f1, e)
		z = lerpf(s.dangle_z0, s.dangle_z1, e)
		if s.dangle == Skater.DANGLE_LEGS:
			z -= lerpf(s.dangle_z0, s.dangle_z1, 0.5) * sin(PI * u)   # back through the skates (z 0 half way)
			f = lerpf(s.dangle_f0, s.dangle_f1, u)
	elif t >= keep:
		var b := clampf((t - keep) / DANGLE_BACK, 0.0, 1.0)
		var eb := b * b * (3.0 - 2.0 * b)
		f = lerpf(s.dangle_f1, Skater.HAND_F, eb)
		z = lerpf(s.dangle_z1, s.carry_z(), eb)
		if b >= 1.0:
			_dangle_clear(s)
			return
	if s.dangle == Skater.DANGLE_LEGS and t >= move_t and t - dt < move_t:
		stats["legs_through"][s.team] += 1    # through and back on the stick
	s.hand_f = f
	s.hand_z = z


## A fake (the meter held to its bottom) then a dangle within FAKE_DANGLE (#218): it sells it. Opponent skaters within
## FAKE_BITE_R bite (no stick check for FAKE_BITE, sluggish FAKE_STUMBLE), and the next shot within FAKE_SHOT is
## read late by the goalie (_let_go: FAKE_LATE, FAKE_ERR). A "fake_bite" event: who, bit (their ids).
func _fake_bite(s: Skater) -> void:
	s.fake_t = -1.0
	s.sold_t = 0.0
	stats["dangle_sold"][s.team] += 1
	var bit: Array = []
	for o in skaters:
		if o.team == s.team or o.is_goalie() or o.out_of_play():
			continue
		if Vector2(o.pos.x - s.pos.x, o.pos.z - s.pos.z).length() > FAKE_BITE_R:
			continue
		_fooled(o, FAKE_BITE)
		o.stun = maxf(o.stun, FAKE_STUMBLE)
		bit.append(o.id)
	events.append({"kind": "fake_bite", "who": s.id, "bit": bit})


## `o` is taken in by a deke or a fake: no stick check for `secs` (a "poke_none" event tells a person who tries). A body
## check he still has (#521).
static func _fooled(o: Skater, secs: float) -> void:
	o.fooled = maxf(o.fooled, secs)
	o.poke_cd = maxf(o.poke_cd, secs)


## A deke sells itself (#390): opponent skaters ahead of carrier `s` within DEKE_BEAT_R and not over on the side the
## puck goes (DEKE_SIDE) can't stick check for DEKE_BEAT (they can body check: #521), are sluggish for DEKE_STUMBLE and lose all but
## DEKE_SOLD of their speed; one in the middle of a stick check already keeps it. A "deke_beat" event: who, beat (their ids), only
## when somebody was.
func _deke_beat(s: Skater) -> void:
	var head := s.deke_head if s.deke_head != Vector3.ZERO else s.forward()
	var lat := s.right() * s.deke_dir
	var beat: Array = []
	for o in skaters:
		if o.team == s.team or o.is_goalie() or o.out_of_play() or o.state == Skater.State.STICK:
			continue
		var to := Vector3(o.pos.x - s.pos.x, 0.0, o.pos.z - s.pos.z)
		if to.length() > DEKE_BEAT_R or to.dot(head) <= 0.0 or to.dot(lat) > DEKE_SIDE:
			continue
		_fooled(o, DEKE_BEAT)
		o.stun = maxf(o.stun, DEKE_STUMBLE)
		o.vel *= DEKE_SOLD
		beat.append(o.id)
	if not beat.is_empty():
		stats["deke_beats"][s.team] += beat.size()
		events.append({"kind": "deke_beat", "who": s.id, "beat": beat})


## Between the legs' loose moment (#218, in_legs): an opponent skater (not a goalie) free to play, whose blade is within
## PICK_BLADE of the puck, takes it (a steal "legs"). Runs after the stick checks.
func _legs_loose() -> void:
	if puck.holder < 0:
		return
	var c := skaters[puck.holder]
	if not in_legs(c):
		return
	var at := blade_spot(c)
	for o in skaters:
		if o.team == c.team or o.is_goalie() or o.no_pick > 0.0 or not o.can_act():
			continue
		if Vector2(at.x - o.blade().x, at.z - o.blade().z).length() >= PICK_BLADE:
			continue
		c.has_puck = false
		c.no_pick = 0.3
		_dangle_clear(c)
		give_puck(o)
		events.append({"kind": "steal", "who": o.id, "from": c.id, "by": "legs"})
		stats["steals"][o.team] += 1
		stats["legs_lost"][c.team] += 1
		return

## Whether a blade path p0..p1 would have met `c`'s puck where it rode before any dangle (HAND_F, carry_z()): a check
## aimed where the puck was (#218: selfplay's and the play log's dodges).
func _would_hit(c: Skater, p0: Vector3, p1: Vector3, r: float) -> bool:
	var old := c.pos + c.forward() * c.carry_z() + c.right() * Skater.HAND_F * c.stick_side
	var q := Vector2(old.x, old.z)
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(p0.x, p0.z), Vector2(p1.x, p1.z))) <= r

## Each tick, every stick check's blade (#77): its path this tick (sweep_at, last tick's point to this one's). A puck it
## passes within STICK_R of, on the ice (not up in the air), loose or on an opponent's stick (not a goalie's), pops
## loose along the push; the checker can't take it for STICK_NO_PICK. Bodies: nothing.
func _sticks() -> void:
	for s in skaters:
		if s.state != Skater.State.STICK:
			continue
		var f0 := s.sweep_f
		var f1 := clampf(s.state_t / STICK_SWEEP, 0.0, 1.0)
		s.sweep_f = f1
		var p0 := s.pos + sweep_at(s, f0)
		var p1 := s.pos + sweep_at(s, f1)
		# The Druid's thorns (#141): the blade's path over her (or her puck knocked loose, below) tangles it.
		if not s.tangled and f1 > f0:
			for d in skaters:
				if d.team == s.team or d.is_goalie() or d.out_of_play() or not thorny(d):
					continue
				var dq := Vector2(d.pos.x, d.pos.z)
				var dn := Geometry2D.get_closest_point_to_segment(dq, Vector2(p0.x, p0.z), Vector2(p1.x, p1.z))
				if dq.distance_to(dn) <= Rink.SKATER_R + THORNS_REACH:
					_thorns(d, s)
					break
		if s.hit_any or f1 <= f0 or puck.pos.y > PICK_HIGH or puck.frozen > 0.0 or Kits.cant_take(self, s):
			continue
		var c: Skater = skaters[puck.holder] if puck.holder >= 0 else null
		if c != null and (c.team == s.team or c.is_goalie()):
			continue
		# #218: a carried puck is where its carrier's blade holds it this tick (a dangle moves it; puck.pos is the last
		# tick's); between the legs no stick reaches it.
		var at := blade_spot(c) if c != null else puck.pos
		if c != null and in_legs(c):
			continue
		var q := Vector2(at.x, at.z)
		var near := Geometry2D.get_closest_point_to_segment(q, Vector2(p0.x, p0.z), Vector2(p1.x, p1.z))
		if q.distance_to(near) > stick_r(s, c, at):
			if c != null and c.dangle != 0 and not _dodged.has(s.id) and _would_hit(c, p0, p1, STICK_R):
				_dodged[s.id] = true         # it was aimed where the puck was: the dangle took it away (#218)
				stats["dangle_dodges"][c.team] += 1
				events.append({"kind": "dodge", "who": c.id, "by": s.id, "dangle": Skater.DANGLE_NAMES[c.dangle]})
			continue
		s.hit_any = true
		if c != null and shield_blocks(c, s):
			# the shield (#218): the body is between the checker's stick and the puck
			stats["shield_blocks"][c.team] += 1
			events.append({"kind": "shield_block", "who": c.id, "by": s.id, "pos": at})
			continue
		if c != null and untouchable(c):
			# holy light (#161): the blade meets his puck and it stays on his stick
			_shrug(c, s, "stick", puck.pos)
			continue
		s.no_pick = maxf(s.no_pick, STICK_NO_PICK)
		var way := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
		way = (way.normalized() * 0.3 + s.stick_dir * 0.7).normalized() if way.length() > 0.001 else s.stick_dir
		var v := way * STICK_POP
		if c != null:
			_knock_loose(c, v + c.vel * 0.3)
			if thorny(c) and not s.tangled:
				_thorns(c, s)
			events.append({"kind": "steal", "who": s.id, "from": c.id, "by": "stick"})
			stats["steals"][s.team] += 1
			stats["stick_loose"][s.team] += 1
		else:
			puck.vel = Vector3(v.x, puck.vel.y, v.z)
			puck.shot_by = -1
			stats["stick_touch"][s.team] += 1
		puck.last_touch = s.id
		puck.last_team = s.team
		events.append({"kind": "stick_hit", "who": s.id, "from": c.id if c != null else -1, "pos": puck.pos,
				"vel": puck.vel})


# --- The Sorcerer (#126) ----------------------------------------------------------------------------------------

## Why the Sorcerer `s` can't freeze the puck now (#159), or "" when she can: "play" (not in play), "held" (in a
## goalie's hold or in a net), "frozen" (it is already), "far" (its middle further than FREEZE_RANGE from hers, on the
## ice; a lifted puck counts where it is over the ice).
func freeze_why(s: Skater) -> String:
	if phase != Phase.PLAY:
		return "play"
	if puck.in_goal >= 0 or (puck.holder >= 0 and skaters[puck.holder].is_goalie()):
		return "held"
	if puck.frozen > 0.0:
		return "frozen"
	if Vector2(puck.pos.x - s.pos.x, puck.pos.z - s.pos.z).length() > FREEZE_RANGE:
		return "far"
	return ""


## Why Y would do nothing for `s` now although it's ready, "" when it would do something (#464: the icon by the crosshair,
## CooldownIcons.has_target; it asks what _actions asks, reads only, and changes nothing). Without the puck: the freeze
## (freeze_why's words) and the holy shield with nobody to shield ("mate"). With it: the sneak attack away from the back of the net
## (Wraparound.why_not's words), a class with no move for the puck ("puck"). The blink with no room ("room"). Every other
## ability always goes. "" outside play, where no Y counts, and in a Cleric's silence (that is not a matter of a target).
func y_none(s: Skater, it: Intent) -> String:
	if phase != Phase.PLAY or s.is_goalie():
		return ""
	var what := s.ability()
	if s.has_puck:
		what = s.puck_ability()
		if what == "":
			return "" if s.ability() in ["", "smite"] else "puck"
		if s.blast or s.rocket_armed or s.guide_armed or s.fire_armed:
			return "armed"     # his next one is charged already
	match what:
		"freeze":
			return freeze_why(s)
		"shield":
			return "" if shield_target(s, it) != null else "mate"
		"sneak":
			return Wraparound.why_not(s)
		"blink":
			var way := Vector3(it.move.x, 0.0, it.move.z)
			return "room" if Riftweaver.blink_to(s, way.normalized() if way.length() > 0.2 else s.forward()) == s.pos else ""
	return ""


## The freeze (#159): the cast starts (CAST: she turns to the puck, the staff up and swept down) and the puck freezes
## now: a carrier loses it where it is (at his blade; a shot or pass he was winding up goes nowhere), a shot in flight
## ends, it stops dead on the ice, and stays FREEZE_TIME (puck.frozen; _puck counts it down). "freeze" event: who, pos,
## from (the carrier it came off, -1 loose).
func _freeze(s: Skater) -> void:
	var to := Vector3(puck.pos.x - s.pos.x, 0.0, puck.pos.z - s.pos.z)
	s.cast_dir = to.normalized() if to.length() > 0.3 else s.forward()
	s.set_state(Skater.State.CAST)
	s.ability_cd = CAST_COOLDOWN
	s.charge_t = -1.0
	s.charge = -1.0
	s.one_timer = false
	s.pass_t = -1.0
	var from := puck.holder
	if from >= 0:
		var c := skaters[from]
		_knock_loose(c, Vector3.ZERO)
		c.charge_t = -1.0
		c.charge = -1.0
		c.one_timer = false
		c.pass_t = -1.0
		stats["freeze_loose"][s.team] += 1
	_end_shot("other")
	puck.pos = Vector3(puck.pos.x, puck.rest_y(), puck.pos.z)
	puck.vel = Vector3.ZERO
	puck.spin = 0.0
	puck.shot_by = -1
	puck.frozen = FREEZE_TIME
	puck.frozen_by = s.id      # hers to hold (#301: concentration)
	puck.end_rocket()
	for o in skaters:
		o.pull_t = -1.0
	events.append({"kind": "freeze", "who": s.id, "pos": puck.pos, "from": from})
	stats["freezes"][s.team] += 1


## The Sorcerer's magic attraction (#126), once a tick while the puck is loose in play: of the Sorcerers who could take
## it (on their feet, free, not barred from it by no_pick) the nearest with the puck on the ice within its reach of
## her blade (Skater.ROLES "attract") draws it: its way bends toward her blade at ATTRACT_TURN until it slides there at
## ATTRACT_SPEED (plus her own speed). Not a puck faster than ATTRACT_MAX (passes and shots go by), in the air (over
## PICK_HIGH), in a net, or in a crease. pull_t counts up while she draws it (the view's ribbon); "attract" event as a
## pull starts. She takes it in _pickups once it reaches her stick, as anyone would.
func _attract(dt: float) -> void:
	var best: Skater = null
	var best_d := INF
	if puck.holder < 0 and phase == Phase.PLAY and puck.in_goal < 0 and puck.pos.y <= PICK_HIGH and puck.frozen <= 0.0 \
			and Vector2(puck.vel.x, puck.vel.z).length() <= ATTRACT_MAX and not _in_crease(puck.pos):
		for s in skaters:
			var reach := float(s.stats().get("attract", 0.0))
			if reach <= 0.0 or s.no_pick > 0.0 or not s.can_act():
				continue
			var b := s.blade()
			var d := Vector2(puck.pos.x - b.x, puck.pos.z - b.z).length()
			if d <= reach and d < best_d:
				best_d = d
				best = s
	for s in skaters:
		if s != best:
			s.pull_t = -1.0
	if best == null:
		return
	if best.pull_t < 0.0:
		best.pull_t = 0.0
		events.append({"kind": "attract", "who": best.id, "pos": puck.pos})
		stats["attracts"][best.team] += 1
	else:
		best.pull_t += dt
	var b2 := best.blade()
	var to := Vector3(b2.x - puck.pos.x, 0.0, b2.z - puck.pos.z)
	if to.length() < 0.01:
		return
	var want := to.normalized() * ATTRACT_SPEED + Vector3(best.vel.x, 0.0, best.vel.z)
	var flat := Vector3(puck.vel.x, 0.0, puck.vel.z).move_toward(want, ATTRACT_TURN * dt)
	puck.vel = Vector3(flat.x, minf(puck.vel.y, 0.0), flat.z)


## Is `p` inside either goalie's crease (#126: the half circle CREASE_R out from the goal line, the goalie's to cover)?
static func _in_crease(p: Vector3) -> bool:
	for t in 2:
		var g := Rink.own_goal(t)
		var out := (p.z - g.z) * -signf(g.z)
		if out > -0.2 and Vector2(p.x - g.x, p.z - g.z).length() < Rink.CREASE_R:
			return true
	return false


## The barbarian's bat swing starts (#63): it faces where the left stick points (straight ahead when centred), as
## body checks do, and can still turn that way slowly through the wind-up (Skater.skate); _swings times the sweep.
func _swing(s: Skater, it: Intent) -> void:
	var dir := _move_dir(s, it)
	s.facing = atan2(dir.x, dir.z)
	s.set_state(Skater.State.SWING)
	s.ability_cd = SWING_COOLDOWN
	s.hit_any = false
	s.charge_t = -1.0
	s.pass_t = -1.0
	events.append({"kind": "swing", "who": s.id})
	stats["swings"][s.team] += 1


## The Ranger's arrow starts (#115): the hand goes to the quiver and the bow-stick comes up (BOW_LOOSE s), turning
## to face where it aims (bow_at: a person's crosshair, kept up to date through the draw; a bot's point, Intent.target,
## else ahead); then _loose sends the arrow.
func _bow(s: Skater, it: Intent) -> void:
	s.set_state(Skater.State.BOW)
	s.ability_cd = BOW_COOLDOWN
	s.charge_t = -1.0
	s.pass_t = -1.0
	if it.aim != Vector3.ZERO:
		s.bow_at = bow_aim(s, it)
	elif it.target != Vector3.ZERO:
		s.bow_at = it.target
	else:
		s.bow_at = s.pos + _move_dir(s, it) * 20.0 + Vector3(0.0, ARROW_H, 0.0)
	events.append({"kind": "bow", "who": s.id, "at": s.bow_at})


## Where a person's arrow goes (#115): exactly through the crosshair's point, as a shot does (on a skater, where the
## crosshair is on its body, not its stick), or along the ray on open air.
func bow_aim(s: Skater, it: Intent) -> Vector3:
	var res := Aim.resolve(self, s, it.aim_from, it.aim)
	return it.aim_from + it.aim.normalized() * float(res["t"])


## Where the arrow leaves the bow: shoulder height, in front of the archer.
static func bow_spot(s: Skater) -> Vector3:
	return s.pos + s.forward() * ARROW_FWD + Vector3(0.0, ARROW_H, 0.0)


## The loose (#115): the arrow leaves the bow-stick straight at bow_at, at ARROW_SPEED. Aimed behind the archer (it
## hasn't turned round yet) it goes along the way the archer faces, at bow_at's height.
func _loose(s: Skater) -> void:
	var from := bow_spot(s)
	var d := s.bow_at - from
	var flat := Vector3(d.x, 0.0, d.z)
	if flat.length() < 0.5 or flat.normalized().dot(s.forward()) < 0.3:
		d = s.forward() * maxf(flat.length(), 5.0) + Vector3(0.0, d.y, 0.0)
	s.arrow_pos = from
	s.arrow_vel = d.normalized() * ARROW_SPEED
	s.arrow_t = 0.0
	s.arrow_stuck = -1.0
	s.arrow_in = -1
	events.append({"kind": "arrow", "who": s.id, "pos": from, "vel": s.arrow_vel})
	stats["arrows"][s.team] += 1


## How tall a skater stands for the arrow (#115): the goblin is small, the warlord big (by size class).
static func body_h(o: Skater) -> float:
	if o.is_goalie():
		return 2.0
	return [1.4, 1.95, 2.15][clampi(o.size(), 0, 2)]


## The arrows this tick (#115), after everyone moved. In flight: straight (an arrow this fast barely drops), the
## stretch it flew this tick tested against every opponent skater's body (an upright cylinder, SKATER_R wide, body_h
## tall; teammates and anyone down or out of play it passes): the first it meets is hit (_arrow_hit). A goalie's pads
## stop it dead and it falls to the ice: no harm to the goalie (Claude's choice: goalies stay out of the class
## abilities, as with the swing). The boards and glass (up to GLASS_H) or the ice stop it: it sticks there for
## ARROW_STUCK, then it's gone; over the glass, or after ARROW_LIFE, it's gone at once ("arrow_end" event: where).
## Stuck in a skater it rides along on it. Arrows fly on through a whistle or a goal but hit nobody outside play.
func _arrows(dt: float) -> void:
	for s in skaters:
		if s.arrow_t < 0.0:
			continue
		s.arrow_t += dt
		if s.arrow_stuck >= 0.0:
			s.arrow_stuck += dt
			if s.arrow_in >= 0:
				var o := skaters[s.arrow_in]
				if o.out_of_play():
					_arrow_gone(s, "")
					continue
				s.arrow_pos = o.pos + o.right() * s.arrow_off.x + Vector3(0.0, s.arrow_off.y, 0.0) + o.forward() * s.arrow_off.z
			if s.arrow_stuck >= ARROW_STUCK:
				_arrow_gone(s, "")
			continue
		var p0 := s.arrow_pos
		if s.arrow_vel.length() < ARROW_SPEED * 0.5:
			s.arrow_vel.y -= Puck.GRAVITY * dt      # glanced off a goalie: falling
		var p1 := p0 + s.arrow_vel * dt
		var best := 2.0
		var who: Skater = null
		for o in skaters:
			if o.team == s.team or o.state == Skater.State.DOWN or o.out_of_play() or s.arrow_vel.length() < ARROW_SPEED * 0.5:
				continue
			var f := seg_cylinder(p0, p1, o.pos, Rink.GOALIE_R if o.is_goalie() else Rink.SKATER_R, body_h(o))
			if f >= 0.0 and f < best:
				best = f
				who = o
		if who != null and (phase == Phase.PLAY or who.is_goalie()):
			var at := p0.lerp(p1, best)
			if who.is_goalie() or untouchable(who):
				# a goalie's pads, or one in holy light (#177), stop it dead: it glances off and falls, no harm done
				s.arrow_pos = at
				s.arrow_vel = Vector3(-s.arrow_vel.x, 2.0, -s.arrow_vel.z).normalized() * 3.0
				events.append({"kind": "arrow_end", "who": s.id, "pos": at, "where": "goalie" if who.is_goalie() else "holy",
						"target": who.id})
				if not who.is_goalie():
					_shrug(who, s, "arrow", at)
			else:
				_arrow_hit(s, who, at)
			continue
		s.arrow_pos = p1
		if p1.y <= 0.02:
			s.arrow_pos.y = 0.02
			_arrow_stick(s, "ice")
		elif Rink.board_sd(p1) >= -0.02:
			if p1.y < Rink.GLASS_H:
				_arrow_stick(s, "boards")
			else:
				_arrow_gone(s, "over")
		elif s.arrow_t >= ARROW_LIFE:
			_arrow_gone(s, "far")


## Where along p0 -> p1 (0..1) the segment first enters an upright cylinder standing on the ice at `base`; -1 if not.
static func seg_cylinder(p0: Vector3, p1: Vector3, base: Vector3, r: float, h: float) -> float:
	var d := Vector2(p1.x - p0.x, p1.z - p0.z)
	var o := Vector2(p0.x - base.x, p0.z - base.z)
	var a := d.dot(d)
	var f := 0.0
	if o.length() > r:
		if a < 1e-9:
			return -1.0
		var b := 2.0 * o.dot(d)
		var c := o.dot(o) - r * r
		var disc := b * b - 4.0 * a * c
		if disc < 0.0:
			return -1.0
		f = (-b - sqrt(disc)) / (2.0 * a)
		if f < 0.0 or f > 1.0:
			return -1.0
	var y := lerpf(p0.y, p1.y, f)
	return f if y >= 0.0 and y <= h else -1.0


func _arrow_stick(s: Skater, where: String) -> void:
	s.arrow_stuck = 0.0
	s.arrow_in = -1
	events.append({"kind": "arrow_end", "who": s.id, "pos": s.arrow_pos, "where": where})


func _arrow_gone(s: Skater, where: String) -> void:
	if where != "":
		events.append({"kind": "arrow_end", "who": s.id, "pos": s.arrow_pos, "where": where})
	s.arrow_t = -1.0
	s.arrow_stuck = -1.0
	s.arrow_in = -1


## An arrow hits opponent `o` (#115, the owner: "if it hits it blows up small enemies, knocks down mediums, and stumbles
## heavies"), by size class: a light one explodes (the body check's burst, out of play and back on an own end-zone dot after
## BURST_TIME, as a head-off is after HEAD_TIME: the same respawn); a medium one is knocked down (ARROW_DOWN s, the puck
## knocked loose); a heavy one stumbles (slowed and wobbling STUMBLE_TIME, keeps the puck). The arrow stays in a
## skater it didn't explode until it gets up ("arrow_hit" event: tier "explode", "down" or "stumble").
func _arrow_hit(s: Skater, o: Skater, at: Vector3) -> void:
	var n := Vector3(s.arrow_vel.x, 0.0, s.arrow_vel.z).normalized()
	var had := o.has_puck
	var tier: String = ["explode", "down", "stumble"][clampi(o.size(), 0, 2)]
	s.arrow_pos = at
	stats["arrow_hits"][s.team] += 1
	if tier == "explode":
		if had:
			_knock_loose(o, n * 4.0 + o.vel * 0.3)
		o.down_dir = n
		o.vel = Vector3.ZERO
		_take_out(o, Skater.State.EXPLODED, s.id)
		_arrow_gone(s, "")
	else:
		s.arrow_pos = at + n * 0.3       # the head buried in the body, not on the cylinder's skin
		var rel := s.arrow_pos - o.pos
		rel.y = 0.0
		s.arrow_off = Vector3(rel.dot(o.right()), at.y, rel.dot(o.forward()))
		s.arrow_stuck = 0.0
		s.arrow_in = o.id
		if tier == "down":
			if had:
				_knock_loose(o, o.vel * 0.6 + n * 3.0)
			o.vel = o.vel * 0.3 + n * ARROW_PUSH
			_floor(o, n, ARROW_DOWN, s.id, ARROW_FORCE)
		else:
			o.vel = o.vel * 0.6 + n * ARROW_PUSH * 0.5
			o.stun = maxf(o.stun, STUMBLE_TIME)
			o.rock(n, STUMBLE_TIME, STUMBLE_WOBBLE)
	events.append({"kind": "arrow_hit", "who": s.id, "target": o.id, "tier": tier, "pos": at, "dir": n, "puck": had})


## The Paladin's smite starts (#123): it faces where the left stick points (straight ahead when centred), as the swing
## does, and can still turn that way slowly through the wind-up (Skater.skate); _timers strikes at SMITE_WINDUP. A puck
## on his stick stays there.
func _smite(s: Skater, it: Intent) -> void:
	var dir := _move_dir(s, it)
	s.facing = atan2(dir.x, dir.z)
	s.set_state(Skater.State.SMITE)
	s.ability_cd = SMITE_COOLDOWN
	s.hit_any = false
	s.charge_t = -1.0
	s.charge = -1.0
	s.one_timer = false
	s.pass_t = -1.0
	events.append({"kind": "smite", "who": s.id, "puck": s.has_puck})
	stats["smites"][s.team] += 1


## Y with the puck (tickets 160-164): starts skater `s`'s with-the-puck ability (Skater.puck_ability) and returns true,
## or returns false when it isn't built yet or can't start now (then Y does what it did before). One case per ticket.
func _puck_ability(s: Skater, it: Intent) -> bool:
	match s.puck_ability():
		"blast":
			return _blast_arm(s)   # the barbarian (#160)

		"holy_light":
			return _holy_light(s)  # the Paladin (#161)

		"rocket":
			return _rocket_arm(s)   # the Ranger (ticket 162; #198: arms her next shot)

		"mirrors":
			return Mirrors.cast(self, s, it)   # the Sorcerer (#163: scripts/sim/mirrors.gd)

		"penguin":
			return _penguin(s)  # the Druid (ticket 164)

		"sneak":
			return Wraparound.start(self, s)   # the Rogue (#283: scripts/sim/wraparound.gd)
		"guided":
			return _guide_arm(s)   # the Cleric (#175; #198: arms her next shot)
		"burst":
			return _monk_burst(s)    # the Monk (#173)

	return false


## The Ranger's rocket (ticket 162, #198): Y with the puck arms her next shot (Skater.rocket_armed; the green glow on
## her blade is the view's) and spends BOW_COOLDOWN (the arrow's) now. Already armed: false (Y does nothing more).
## "rocket_arm" event.
func _rocket_arm(s: Skater) -> bool:
	if s.rocket_armed:
		return false
	s.rocket_armed = true
	s.ability_cd = BOW_COOLDOWN
	stats["rocket_arms"][s.team] += 1
	events.append({"kind": "rocket_arm", "who": s.id})
	return true


## How much of the deadeye (#198) a rocket from `dist` m out from the goal gets: 0 from RANGE_NEAR in, 1 from RANGE_FAR
## out, in a straight line between.
static func range_edge(dist: float) -> float:
	return clampf((dist - RANGE_NEAR) / (RANGE_FAR - RANGE_NEAR), 0.0, 1.0)


## The speed the rocket's whole bonus goes up to from `dist` m out (#198, #278): her full-power shot's (`full`) from
## RANGE_NEAR in, up to ROCKET_SPEED from RANGE_FAR out.
static func rocket_speed(full: float, dist: float) -> float:
	return lerpf(full, ROCKET_SPEED, range_edge(dist))


## The speed an armed shot of `type` (SNAP, WRIST, SLAP) leaves at for the meter's `power` from `dist` m out (#278): what
## it would leave at without the rocket plus ROCKET_SHARE of the rocket's bonus over that (never less than without it).
static func rocket_shot_speed(st: Dictionary, type: String, power: float, dist: float) -> float:
	var plain := shot_speed_for(st, power)
	var bonus := rocket_speed(float(st.get("full_shot", st["shot"])) + SHOT_EXTRA, dist) - plain   # (#365)
	return plain + maxf(bonus, 0.0) * float(ROCKET_SHARE.get(type, ROCKET_SHARE[WRIST]))


## The speed `s`'s shot leaves at for the meter's `power`: shot_speed_for, or armed with the rocket (#198, #278)
## rocket_shot_speed from where the puck is; let go in a gold band, the perfect shot's (#329), armed with the rocket the
## rocket's own at the meter's top boosted as much (#364: boosted) and ROCKET_PERFECT on top (#467).
func shot_speed_of(s: Skater, power: float) -> float:
	var type := _next_type if _next_perfect else ""
	if _next_type == "" and s.has_puck:
		type = held_perfect(s.charge_t)       # (LT still held: the Developer overlay's arc)
	if type == "":
		return _plain_speed_of(s, power)
	if s.rocket_armed:
		return maxf(_plain_speed_of(s, power), boosted(rocket_shot_speed(s.stats(), type, 1.0, _goal_dist(s.team, blade_spot(s))), type) + ROCKET_PERFECT)
	return maxf(_plain_speed_of(s, power), perfect_speed(s.stats(), type))


func _plain_speed_of(s: Skater, power: float) -> float:
	if s.rocket_armed:
		return rocket_shot_speed(s.stats(), _type_now(s, power), power, _goal_dist(s.team, blade_spot(s)))
	return shot_speed_for(s.stats(), power)


## The type of the shot `s` is letting go (_shoot_as), or would if it let go now (#278; the Developer overlay's arc).
func _type_now(s: Skater, power: float) -> String:
	if _next_type != "":
		return _next_type
	if s.slap_t >= 0.0 or power >= FULL_POWER:
		return SLAP
	return SNAP if s.charge_t < SNAP_T else WRIST


## How far `at` is from the goal team `team` shoots at, along the ice.
static func _goal_dist(team: int, at: Vector3) -> float:
	return Vector3(at.x, 0.0, at.z).distance_to(Rink.target_goal(team))


## Her armed shot is away (#198, from _release_intent): the rocket's low drag was set by the release; the deadeye's late
## read and misread by range (range_edge) go on top of the shot's own. "rocket" event: who, pos, vel, dist, edge.
func _rocket_shot(s: Skater) -> void:
	s.rocket_armed = false
	var dist := _goal_dist(s.team, puck.pos)
	var edge := range_edge(dist)
	var late := edge > 0.0 and rng.randf() < RANGE_CHANCE * edge * edge   # (#270: edge squared: the blue line less)
	if late:
		# #270: as late as a late read from range (Goalie.late_by: it sees it only Goalie.LATE_LEFT before it gets
		# there), at least RANGE_LATE on top of the shot's own. A shot it hasn't read it no longer tracks
		# (Goalie.unread), so with RANGE_LATE alone (and a goalie's own late read faded out past the blue line,
		# Goalie.LATE_FADE) the deadeye from 25-30 m fell to 8% at 0.36 s; at 0.45 s the bots' rockets scored 54%
		puck.read_late = maxf(puck.read_late + RANGE_LATE, Goalie.late_by(dist, puck.vel.length()))
		puck.read_late = minf(puck.read_late, Goalie.late_cap(dist, puck.vel.length()))   # #274: always in time to move
	puck.read_err += RANGE_ERR * edge
	events.append({"kind": "rocket", "who": s.id, "pos": puck.pos, "vel": puck.vel, "dist": dist, "edge": edge,
			"late": late})
	stats["rockets"][s.team] += 1


## How long the light on `s` lasts: a Cleric's shield SHIELD_TIME, a Paladin's own HOLY_TIME (#477).
static func holy_time(s: Skater) -> float:
	return SHIELD_TIME if s.shield_by >= 0 else HOLY_TIME


## The Paladin's holy light (#161): Y with the puck. He is filled with light for HOLY_TIME (Skater.holy_t; see HOLY_TIME's
## note): he keeps skating, the puck stays on his stick, and checks, stick checks and bumps can't move him or take it.
## The smite's cooldown. A "holy_light" event ("holy_end" when it's over).
func _holy_light(s: Skater) -> bool:
	s.holy_t = 0.0
	s.shield_by = -1               # his own now, whoever had shielded him (#301: no Cleric's fall ends it)
	s.ability_cd = SMITE_COOLDOWN
	events.append({"kind": "holy_light", "who": s.id, "pos": s.pos})
	stats["holy_lights"][s.team] += 1
	return true


## Skater `s`'s holy light goes out (#161), his own or a Cleric's shield (#175): its time is up, or the Cleric went down
## (#301). "holy_end" event: who, shield (the Cleric, -1 his own).
func _holy_over(s: Skater) -> void:
	s.holy_t = -1.0
	events.append({"kind": "holy_end", "who": s.id, "shield": s.shield_by})
	s.shield_by = -1


## Untouchable (#177, the owner: "he shrugs off everything for 2s"): nothing another skater does gets at `o` now (the
## Paladin's holy light, #161). The one check every hit path asks: the body check (_hit), the stick check (_sticks), bumps
## (_contacts), the arrow (_arrows), the roots (roots_line, _roots_burst), the swing (_swings) and the smite
## (_smite_strike), the Monk's flurry (_flurries, #173). A new ability's hit path asks it too (and calls _shrug). Not
## the puck's own effects (the freeze).
static func untouchable(o: Skater) -> bool:
	return o.holy()


## `o` shrugs off `by`'s `how` (#161, #177: "stick", "arrow", "roots", "swing", "smite", ...): a "holy_block" event at
## `at` (once a hit: the same who, by and how again within 0.5 s is the same hit) and stats holy_blocks for `by`'s team.
func _shrug(o: Skater, by: Skater, how: String, at: Vector3) -> void:
	var key := "%d:%d:%s" % [o.id, by.id, how]
	if _shrugs.has(key) and absf(phase_t - float(_shrugs[key])) < 0.5:
		return
	_shrugs[key] = phase_t
	events.append({"kind": "holy_block", "who": o.id, "by": by.id, "how": how, "pos": at})
	stats["holy_blocks"][by.team] += 1


## A body check lands on a Paladin filled with holy light (#161): whatever its score it bounces off, as off the
## steadfast brace (_brace), but anywhere and without his wobble: he doesn't move, slow or lose the puck. A "check"
## event with tier "holy" ("would": what it would have been).
func _holy_check(h: Skater, t: Skater, n: Vector3, score: float, closing: float) -> void:
	events.append({"kind": "check", "who": h.id, "target": t.id, "force": score, "down": false, "tier": "holy",
			"closing": closing, "by": "body", "would": HIT_NAMES[hit_tier(h, t, score)]})
	stats["checks"][h.team] += 1
	stats["holy_blocks"][h.team] += 1
	h.vel -= n * maxf(h.vel.dot(n), 0.0)   # stopped dead against him, then back off him
	h.vel = h.vel * 0.3 - n * minf(closing * 0.25, HOLY_BOUNCE)


## The Monk's burst (#173): Y with the puck. For MONK_BURST_TIME his top speeds and stride are MONK_BURST_SPEED times
## his own (Skater.burst_t: top_speed, skate). Then MONK_BURST_COOLDOWN. A "monk_burst" event ("monk_burst_end" when
## it's over).
func _monk_burst(s: Skater) -> bool:
	s.burst_t = 0.0
	s.ability_cd = MONK_BURST_COOLDOWN
	events.append({"kind": "monk_burst", "who": s.id, "pos": s.pos})
	stats["bursts"][s.team] += 1
	return true


## The Monk's flurry starts (#173): Y without the puck. _flurries moves the blade each tick (flurry_at).
func _flurry(s: Skater, it: Intent) -> void:
	s.flurry_dir = s.back_way(puck_shown()) if s.rb_backward(it) else s.forward()   # (#344: RB held, up-ice even mid-pivot)
	s.sweep_f = 0.0               # (in FLURRY: the state_t the blade was last checked at)
	s.hit_any = false
	s.tangled = false
	s.charge_t = -1.0
	s.charge = -1.0
	s.set_state(Skater.State.FLURRY)
	s.ability_cd = FLURRY_COOLDOWN
	events.append({"kind": "flurry", "who": s.id, "pos": s.pos, "dir": s.flurry_dir})
	stats["flurries"][s.team] += 1


## Where the Monk's blade is `t` s into his flurry (#173), from his middle, on the ice: FLURRY_SWEEPS sweeps across the
## half circle in front (round flurry_dir), the first from his stick side, jabbing out to FLURRY_REACH FLURRY_JABS
## times.
## Before FLURRY_FROM and after FLURRY_TO, at the first and last jab's start.
static func flurry_at(s: Skater, t: float) -> Vector3:
	var u := clampf((t - FLURRY_FROM) / (FLURRY_TO - FLURRY_FROM), 0.0, 1.0)
	var k := mini(int(u * FLURRY_SWEEPS), FLURRY_SWEEPS - 1)
	var f := u * FLURRY_SWEEPS - k
	var side := lerpf(1.0, -1.0, f) if k % 2 == 0 else lerpf(-1.0, 1.0, f)   # +1 his stick side, -1 the other
	var jab := sin(PI * fmod(u * FLURRY_JABS, 1.0))
	var r := lerpf(FLURRY_NEAR, FLURRY_REACH, jab)
	var d := s.flurry_dir if s.flurry_dir != Vector3.ZERO else s.forward()
	return d.rotated(Vector3.UP, -side * PI * 0.5 * s.stick_side) * r


## Each tick, every flurry's blade (#173): its path since last tick, in FLURRY_SPLIT pieces (it moves fast). A puck it
## passes within FLURRY_R of, on the ice, loose or on an opponent's stick (not a goalie's), pops loose along the sweep,
## as the stick check's (#77, _sticks): once a flurry. Holy light (#161) keeps a Paladin's puck; a Druid's thorns
## (#141) tangle the Monk's stick when the flurry knocks her puck loose.
func _flurries() -> void:
	for s in skaters:
		if s.state != Skater.State.FLURRY:
			continue
		var t0 := s.sweep_f
		var t1 := s.state_t
		s.sweep_f = t1
		if s.hit_any or t1 <= t0 or t0 >= FLURRY_TO or t1 <= FLURRY_FROM or puck.pos.y > PICK_HIGH or puck.frozen > 0.0 \
				or Kits.cant_take(self, s):
			continue
		var c: Skater = skaters[puck.holder] if puck.holder >= 0 else null
		if c != null and (c.team == s.team or c.is_goalie()):
			continue
		if c != null and (in_legs(c) or shield_blocks(c, s)):
			continue           # #218: between the legs, or behind the shield's body
		var at := blade_spot(c) if c != null else puck.pos
		var q := Vector2(at.x, at.z)
		for k in FLURRY_SPLIT:
			var a := s.pos + flurry_at(s, lerpf(t0, t1, float(k) / FLURRY_SPLIT))
			var b := s.pos + flurry_at(s, lerpf(t0, t1, float(k + 1) / FLURRY_SPLIT))
			var near := Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(b.x, b.z))
			if q.distance_to(near) > FLURRY_R:
				continue
			s.hit_any = true
			if c != null and untouchable(c):
				_shrug(c, s, "flurry", puck.pos)   # holy light (#161, #177)
				break
			s.no_pick = maxf(s.no_pick, STICK_NO_PICK)
			var way := Vector3(b.x - a.x, 0.0, b.z - a.z)
			var out := Vector3(puck.pos.x - s.pos.x, 0.0, puck.pos.z - s.pos.z).normalized()
			way = (way.normalized() * 0.6 + out * 0.4).normalized() if way.length() > 0.001 else out
			var v := way * STICK_POP
			if c != null:
				_knock_loose(c, v + c.vel * 0.3)
				if thorny(c) and not s.tangled:
					_thorns(c, s)
				events.append({"kind": "steal", "who": s.id, "from": c.id, "by": "flurry"})
				stats["steals"][s.team] += 1
				stats["flurry_loose"][s.team] += 1
			else:
				puck.vel = Vector3(v.x, puck.vel.y, v.z)
				puck.shot_by = -1
				stats["flurry_touch"][s.team] += 1
			puck.last_touch = s.id
			puck.last_team = s.team
			events.append({"kind": "flurry_hit", "who": s.id, "from": c.id if c != null else -1, "pos": puck.pos,
					"vel": puck.vel})
			break


## How far from his blade a skater tips a teammate's shot (#173: the Monk's passive), m; 0: it doesn't.
static func tip_reach(s: Skater) -> float:
	return float(s.stats().get("tip", 0.0)) * TIP_R


## Where the Monk would tip a teammate's shot to (#173): a person's crosshair on the other team's net or goalie
## (Aim.resolve's point), a bot's Intent.target near that goal, else the net by itself (tip_auto, #253). A crosshair on
## the goalie is no aim (#276, the owner: "Yes let's do that"): the tip would go into it, so he picks the corner himself.
## Vector3.INF further than TIP_AUTO from that goal (#403): no tip from there.
func tip_aim(s: Skater, it: Intent) -> Vector3:
	var goal := Rink.own_goal(1 - s.team)
	if Vector2(s.pos.x - goal.x, s.pos.z - goal.z).length() > TIP_AUTO:
		return Vector3.INF          # #403: too far out to tip, even aimed (he takes it, or it goes by, as anyone's)
	if it == null:
		return tip_auto(s)
	var at := Vector3.INF
	if it.aim != Vector3.ZERO:
		var res := Aim.resolve(self, s, it.aim_from, it.aim)
		if String(res["kind"]) == "net":
			at = res["point"]
			if _tip_into_goalie(s, at):
				var open := tip_auto(s)
				if open != Vector3.INF:
					return open
	elif it.target != Vector3.ZERO:
		at = it.target
	if at == Vector3.INF or Vector2(at.x - goal.x, at.z - goal.z).length() > TIP_NET:
		return tip_auto(s)
	return at


## Would a tip from where the puck is to `at` on the net meet the goalie as it stands now (#276): one of its parts
## within TIP_OFF of the straight line, as it passes the goalie?
func _tip_into_goalie(s: Skater, at: Vector3) -> bool:
	var g := goalie(1 - s.team)
	var fw := g.forward()
	var ahead := (puck.pos - g.pos).dot(fw)
	var past := ahead - (at - g.pos).dot(fw)
	if ahead <= 0.0 or past <= 0.0 or past < ahead:   # (the goalie isn't between the puck and that spot)
		return false
	var p := puck.pos.lerp(at, ahead / past) - g.pos
	var x := p.dot(g.right())
	var parts := Goalie.parts(g)
	for n in parts:
		var r: Array = parts[n]
		if x > float(r[0]) - TIP_OFF and x < float(r[1]) + TIP_OFF and p.y > float(r[2]) - TIP_OFF and p.y < float(r[3]) + TIP_OFF:
			return true
	return false


## LT held, the Monk leaves the shot to his one-timer, like anyone (#348: which he has to time; #276: his tip took the puck first and sent it on slower, 35% goals
## against a Ranger's 51%). He still tips what his one-timer can't have: a puck too hot to take (RECEIVE_MAX), or one
## going by just outside a blade's reach, at its nearest to him.
func _leaves_to_one_timer(s: Skater) -> bool:
	if not s.one_timer or (puck.vel - s.vel).length() > RECEIVE_MAX:
		return false
	var it: Intent = _its[s.id] if s.id < _its.size() and _its[s.id] != null else null
	if it != null and it.aim == Vector3.ZERO and s.human < 0 and bot_minds.has(s.id):
		return false               # #343: a bot tips a mate's shot, always: that is what he is best at
	var b := s.blade()
	var to_blade := Vector2(b.x - puck.pos.x, b.z - puck.pos.z)
	var to_body := Vector2(s.pos.x - puck.pos.x, s.pos.z - puck.pos.z)
	if puck.pos.y <= PICK_HIGH and (to_blade.length() < PICK_BLADE or to_body.length() < PICK_BODY):
		return true
	var rel := Vector2(puck.vel.x - s.vel.x, puck.vel.z - s.vel.z)
	return rel.dot(to_blade) > 0.0 or rel.dot(to_body) > 0.0     # still coming


## The Monk's tip without an aim (#253): low inside the post of the other team's net that its goalie leaves more open,
## seen from the puck. Vector3.INF further than TIP_AUTO from that goal, or with the puck beside or behind it.
func tip_auto(s: Skater) -> Vector3:
	var goal := Rink.own_goal(1 - s.team)
	var sg := Rink.attack_sign(s.team)
	if Vector2(s.pos.x - goal.x, s.pos.z - goal.z).length() > TIP_AUTO or (goal.z - puck.pos.z) * sg < 0.5:
		return Vector3.INF
	var to_k := Vector3(goalie(1 - s.team).pos.x - puck.pos.x, 0.0, goalie(1 - s.team).pos.z - puck.pos.z)
	var best := Vector3.INF
	var gap := -INF
	for side: float in [-1.0, 1.0]:
		var at := Vector3(goal.x + side * (Rink.NET_W * 0.5 - TIP_IN), TIP_LOW, goal.z)
		var a := absf(Vector3(at.x - puck.pos.x, 0.0, at.z - puck.pos.z).signed_angle_to(to_k, Vector3.UP))
		if a > gap:
			gap = a
			best = at
	return best


## A teammate's shot in flight passes the Monk's blade (#173, his passive; see TIP_R): he tips it toward his aim. Called
## on every puck sub-step before the pickups (else his blade would take it). True when it was tipped.
func _tips() -> bool:
	if puck.holder >= 0 or puck.shot_by < 0 or puck.pos.y > TIP_HIGH or puck.frozen > 0.0 or phase != Phase.PLAY:
		return false
	var by := skaters[puck.shot_by]
	var speed := Vector2(puck.vel.x, puck.vel.z).length()
	if speed < TIP_MIN or by.is_goalie():
		return false
	for s in skaters:
		if s.team != by.team or s == by or s.is_goalie() or s.has_puck or s.no_pick > 0.0 or not s.can_act():
			continue
		# his blade within reach of it, or it at his body (a shot from behind him: the stick goes to it), as _pickups
		var reach := tip_reach(s)
		var b := s.blade()
		var d := minf(Vector2(puck.pos.x - b.x, puck.pos.z - b.z).length(),
				Vector2(puck.pos.x - s.pos.x, puck.pos.z - s.pos.z).length() + 0.1)
		if reach <= 0.0 or d > reach or _leaves_to_one_timer(s):
			continue
		var it: Intent = _its[s.id] if s.id < _its.size() and _its[s.id] != null else null
		var at := tip_aim(s, it)
		if at == Vector3.INF:
			continue
		var from := Vector3(puck.pos.x, maxf(puck.pos.y, Rink.PUCK_H * 0.5), puck.pos.z)
		_shot_touch(s, false)       # the teammate's shot ends here ("other": a tip)
		release(s, at, maxf(speed * TIP_KEEP, TIP_SLOW), true, -1, false, 1.0, from)
		s.tip_t = 0.0
		s.tip_at = from
		events.append({"kind": "tip", "who": s.id, "from": by.id, "pos": from, "to": at, "speed": puck.vel.length()})
		stats["tips"][s.team] += 1
		return true
	return false


# --- The Rogue (#174) -----------------------------------------------------------------------------------------------

## Where the Rogue's smoke bomb will land (#174), on the ice: a person's crosshair (where its ray meets the ice, a
## skater, a net or the boards, brought down to the ice), a bot's Intent.target, else straight ahead at the range; no
## further than SMOKE_RANGE from his middle and inside the boards.
func smoke_spot(s: Skater, it: Intent) -> Vector3:
	var p := s.pos + s.forward() * SMOKE_RANGE
	if it.aim != Vector3.ZERO:
		var res := Aim.resolve(self, s, it.aim_from, it.aim)
		p = it.aim_from + it.aim.normalized() * float(res["t"])
		if it.aim.y > -0.001 and String(res["kind"]) == "air":
			p = s.pos + Vector3(it.aim.x, 0.0, it.aim.z).normalized() * SMOKE_RANGE   # aimed at the sky: the range
	elif it.target != Vector3.ZERO:
		p = it.target
	var d := Vector3(p.x - s.pos.x, 0.0, p.z - s.pos.z)
	if d.length() > SMOKE_RANGE:
		d = d.normalized() * SMOKE_RANGE
	return Rink.keep_in(Vector3(s.pos.x + d.x, 0.0, s.pos.z + d.z), 0.5)["pos"]


## The throw starts (#174): THROW (he turns toward smoke_spot through the wind-up); _timers lets go at SMOKE_THROW.
func _smoke(s: Skater, it: Intent) -> void:
	s.smoke_at = smoke_spot(s, it)
	s.set_state(Skater.State.THROW)
	s.ability_cd = SMOKE_COOLDOWN
	s.hit_any = false
	s.charge_t = -1.0
	s.charge = -1.0
	s.one_timer = false
	s.pass_t = -1.0
	s.smoke_t = -1.0
	events.append({"kind": "smoke_throw", "who": s.id, "at": s.smoke_at})
	stats["smokes"][s.team] += 1


## The bomb leaves his hand (#174), from the throwing hand's height in front of him, toward smoke_at.
func _bomb_away(s: Skater) -> void:
	s.bomb_from = s.pos + s.forward() * 0.4 + Vector3(0.0, 0.75 * body_h(s), 0.0)
	s.bomb_t = 0.0
	events.append({"kind": "bomb", "who": s.id, "pos": s.bomb_from, "at": s.smoke_at})


## How long the Rogue's bomb flies (#174): from bomb_from to smoke_at at SMOKE_SPEED.
static func bomb_time(s: Skater) -> float:
	var d := Vector2(s.smoke_at.x - s.bomb_from.x, s.smoke_at.z - s.bomb_from.z).length()
	return maxf(d / SMOKE_SPEED, SMOKE_FLY_MIN)


## Where the bomb is in the air (#174): a lob from bomb_from to smoke_at (the view's; no sim effect in flight).
static func bomb_pos(s: Skater) -> Vector3:
	var fly := bomb_time(s)
	var u := clampf(s.bomb_t / fly, 0.0, 1.0)
	var p := s.bomb_from.lerp(s.smoke_at, u)
	p.y = lerpf(s.bomb_from.y, 0.1, u) + 4.0 * u * (1.0 - u) * minf(0.6 + fly, 2.0)
	return p


## Each tick (#174): bombs in the air land and burst into their clouds ("smoke" event); clouds thin out after SMOKE_LIFE
## ("smoke_end").
func _smokes(dt: float) -> void:
	for s in skaters:
		if s.bomb_t >= 0.0:
			s.bomb_t += dt
			if s.bomb_t >= bomb_time(s):
				s.bomb_t = -1.0
				s.smoke_t = 0.0
				events.append({"kind": "smoke", "who": s.id, "pos": s.smoke_at, "r": SMOKE_R,
						"puck": in_smoke(puck.pos)})
		elif s.smoke_t >= 0.0:
			s.smoke_t += dt
			if s.smoke_t >= SMOKE_LIFE:
				s.smoke_t = -1.0
				events.append({"kind": "smoke_end", "who": s.id, "pos": s.smoke_at})


## The cloud standing round `p` (#174): the Rogue whose smoke it's in, or null. In it: within SMOKE_R on the ice of the
## cloud's middle and below SMOKE_H.
func smoke_over(p: Vector3) -> Skater:
	for s in skaters:
		if s.smoke_t >= 0.0 and p.y < SMOKE_H \
				and Vector2(p.x - s.smoke_at.x, p.z - s.smoke_at.z).length() <= SMOKE_R:
			return s
	return null


## Is `p` inside a smoke cloud (#174).
func in_smoke(p: Vector3) -> bool:
	return smoke_over(p) != null


## Hidden from sight (#174): the puck in a cloud. Bots (puck_seen) and the view (PuckView) go by this.
func puck_hidden() -> bool:
	return phase == Phase.PLAY and in_smoke(puck.pos)


## Where the puck looks to be (#344), which is all RB held turns a skater toward (Skater.back_way): in a smoke cloud where it
## was last seen (#174), on a Sorcerer with mirrors up the middle of her row (#163), so holding RB finds neither out.
func puck_shown() -> Vector3:
	if puck.holder >= 0 and Mirrors.up(skaters[puck.holder]):
		var c := skaters[puck.holder]
		return Mirrors.spot_pos(c, 0) + (puck.pos - c.pos)
	return seen_pos if puck_hidden() else puck.pos


## Once a tick (#174): what the bots see of the puck.
func _see_puck() -> void:
	if not puck_hidden():
		seen_pos = puck.pos
		seen_holder = puck.holder


## A shot (#174) whose path, from where it leaves the blade to the goal line it's going at, runs through a smoke cloud
## (or starts in one) is read late: SMOKE_LATE more and SMOKE_ERR more error ("smoke_shot" event: who, the cloud's Rogue).
func _smoke_shot(s: Skater, v: Vector3) -> void:
	var flat := Vector2(v.x, v.z)
	if flat.length() < 0.5:
		return
	var goal := Rink.own_goal(1 - s.team)
	var a := Vector2(puck.pos.x, puck.pos.z)
	var reach := absf(goal.z - puck.pos.z) / maxf(absf(flat.y), 0.01) * flat.length()   # along the path to the goal line
	var b := a + flat.normalized() * minf(reach, 70.0)
	for r in skaters:
		if r.smoke_t < 0.0 and r.bomb_t < 0.0:
			continue
		var c := Vector2(r.smoke_at.x, r.smoke_at.z)
		var near := Geometry2D.get_closest_point_to_segment(c, a, b)
		if near.distance_to(c) > SMOKE_R:
			continue
		if r.bomb_t >= 0.0 and r.bomb_t + near.distance_to(a) / flat.length() < bomb_time(r):
			continue   # the bomb is still in the air when the puck goes by
		if r.smoke_t >= 0.0 and r.smoke_t + near.distance_to(a) / flat.length() > SMOKE_LIFE:
			continue   # gone by the time it gets there
		puck.read_late += SMOKE_LATE
		puck.read_err += SMOKE_ERR
		events.append({"kind": "smoke_shot", "who": s.id, "by": r.id, "pos": r.smoke_at})
		stats["smoke_shots"][r.team] += 1
		return


## Could Rogue `s` pick carrier `c`'s pocket now (#174)? An opponent skater (never a goalie) with the puck, not in holy
## light, within PICK_NEAR, s beside or behind him, s on his feet without the puck, not c again too soon.
func can_pick(s: Skater, c: Skater) -> bool:
	if not bool(s.stats().get("pickpocket", false)) or c.team == s.team or c.is_goalie() or not c.has_puck \
			or c.holy() or s.has_puck or not s.can_act() or s.no_pick > 0.0 or puck.frozen > 0.0:
		return false
	if c.id == s.pick_from and s.pick_cd > 0.0:
		return false
	var to := Vector3(s.pos.x - c.pos.x, 0.0, s.pos.z - c.pos.z)
	var d := to.length()
	if d > PICK_NEAR:
		return false
	return d < 0.01 or c.forward().dot(to / d) <= PICK_FRONT


## Pickpocket (#174), once a tick in play: a Rogue beside or behind an opposing carrier (can_pick) lifts his puck with
## PICK_RATE a second ("pickpocket" and "steal" events); it comes clean to the Rogue's stick.
func _pickpocket(dt: float) -> void:
	if phase != Phase.PLAY or puck.holder < 0:
		return
	var c := skaters[puck.holder]
	for s in skaters:
		if not can_pick(s, c) or rng.randf() >= PICK_RATE * dt:
			continue
		c.has_puck = false
		c.no_pick = 0.5
		c.charge_t = -1.0
		c.charge = -1.0
		c.pass_t = -1.0
		puck.holder = -1
		give_puck(s)
		puck.pos = blade_spot(s)
		s.pick_from = c.id
		s.pick_cd = PICK_AGAIN
		events.append({"kind": "pickpocket", "who": s.id, "from": c.id, "pos": puck.pos})
		events.append({"kind": "steal", "who": s.id, "from": c.id, "by": "pickpocket"})
		stats["pickpockets"][s.team] += 1
		stats["steals"][s.team] += 1
		return


# --- The Cleric (#175) -------------------------------------------------------------------------------------------

## The Cleric whose silence (#175) keeps skater `s` from using Y now, or null: an opponent Cleric (Skater.ROLES
## "silence") in play and on her feet with `s` within her reach. Never a goalie (it has no Y).
func silencer(s: Skater) -> Skater:
	if s.is_goalie():
		return null
	for c in skaters:
		if c.team == s.team or c.is_goalie() or not c.stats().has("silence"):
			continue
		if c.out_of_play() or c.state == Skater.State.DOWN or c.state == Skater.State.GETUP:
			continue
		if Vector2(c.pos.x - s.pos.x, c.pos.z - s.pos.z).length() <= float(c.stats()["silence"]):
			return c
	return null


## Whom the Cleric's shield is for (#175), or null: a teammate skater (never herself, never a goalie) in play. A
## person's: the first teammate along the camera's ray through the crosshair whose body the ray meets or passes within
## SHIELD_SLACK of, up to SHIELD_RANGE_AIM from her; a bot's: the teammate nearest its Intent.target, within 1.5 m of it.
## Nobody there: the nearest teammate within SHIELD_RANGE of her.
func shield_target(s: Skater, it: Intent) -> Skater:
	var best: Skater = null
	var best_t := INF
	var near: Skater = null
	var near_d := SHIELD_RANGE
	for o in skaters:
		if o == s or o.team != s.team or o.is_goalie() or o.out_of_play():
			continue
		var dist := Vector2(o.pos.x - s.pos.x, o.pos.z - s.pos.z).length()
		if dist <= near_d:
			near_d = dist
			near = o
		if dist > SHIELD_RANGE_AIM:
			continue
		var t := INF
		if it.aim != Vector3.ZERO:
			var hit := Aim._ray_cylinder(it.aim_from, it.aim.normalized(), o.pos, Rink.SKATER_R + SHIELD_SLACK,
					body_h(o) + SHIELD_SLACK)
			if hit > 0.0:
				t = hit
		elif it.target != Vector3.ZERO:
			var g := Vector2(o.pos.x - it.target.x, o.pos.z - it.target.z).length()
			if g < 1.5:
				t = g
		if t < best_t:
			best_t = t
			best = o
	return best if best != null else near


## The shield (#175): it lands on `mate` now (the Paladin's holy light, Skater.holy_t, shield_by: from the start again
## if it had some), and she turns to it raising the stick (BLESS). "shield" event: who, target, pos (the teammate's).
func _shield(s: Skater, mate: Skater) -> void:
	s.set_state(Skater.State.BLESS)
	s.ability_cd = SHIELD_COOLDOWN
	s.charge_t = -1.0
	s.charge = -1.0
	s.one_timer = false
	s.pass_t = -1.0
	s.bless_on = mate.id
	s.bless_at = mate.pos
	mate.holy_t = 0.0
	mate.shield_by = s.id
	events.append({"kind": "shield", "who": s.id, "target": mate.id, "pos": mate.pos,
			"dist": Vector2(mate.pos.x - s.pos.x, mate.pos.z - s.pos.z).length()})
	stats["shields"][s.team] += 1


## The corner of team `team`'s target net the guided shot is bound for (#175): of the four (low and high, left and
## right, GUIDE_IN inside the posts and the bar, GUIDE_LOW off the ice; on the goal line), the nearest to where the line
## from `from` through `toward` (the crosshair's ray, or a bot's aim) meets the goal line (`toward` itself when that
## line never gets there), measured across the net and up it.
static func guide_corner(team: int, from: Vector3, toward: Vector3) -> Vector3:
	var goal := Rink.target_goal(team)
	var d := toward - from
	var p := toward
	if absf(d.z) > 0.01:
		var t := (goal.z - from.z) / d.z
		if t > 0.0:
			p = from + d * t
	var side := 1.0 if p.x >= goal.x else -1.0
	var x := goal.x + side * (Rink.NET_W * 0.5 - GUIDE_IN)
	var y := GUIDE_LOW if p.y < Rink.NET_H * 0.5 else Rink.NET_H - GUIDE_IN
	return Vector3(x, y, goal.z)


## The Cleric's guided shot (#175, #198): Y with the puck arms her next shot (Skater.guide_armed; the gold glow on her
## blade is the view's) and spends the shield's cooldown now. Already armed: false. Only in play. "guide_arm" event.
func _guide_arm(s: Skater) -> bool:
	if s.guide_armed or phase != Phase.PLAY:
		return false
	s.guide_armed = true
	s.ability_cd = SHIELD_COOLDOWN
	stats["guide_arms"][s.team] += 1
	events.append({"kind": "guide_arm", "who": s.id})
	return true


## The corner her armed shot will be bound for (#198, before it leaves): a person's by the crosshair's ray, a bot's by
## its Intent.target (the middle of the net without one).
func _guide_corner_for(s: Skater, it: Intent) -> Vector3:
	if it.aim != Vector3.ZERO:
		return guide_corner(s.team, it.aim_from, it.aim_from + it.aim.normalized() * 60.0)
	var goal := Rink.target_goal(s.team)
	var want := it.target if it.target != Vector3.ZERO else goal + Vector3(0.0, 0.3, 0.0)
	return guide_corner(s.team, blade_spot(s), want)


## Her armed shot is away (#198, from _release_intent; the shot itself went as any, at the meter's speed): the puck is
## bound for `corner` (Puck.guide_at; _puck steers it each tick, Puck.steer), not more than GUIDE_OFF off the line to it
## as it leaves. "guided" event: who, corner, pos.
func _guided_shot(s: Skater, corner: Vector3) -> void:
	s.guide_armed = false
	var to_c := (corner - puck.pos).normalized()
	var v := puck.vel
	if v.length() > 0.1 and v.angle_to(to_c) > GUIDE_OFF:
		var ax := to_c.cross(v)
		if ax.length() > 1e-5:
			puck.vel = to_c.rotated(ax.normalized(), GUIDE_OFF) * v.length()
	puck.guide_at = corner
	puck.guide_t = 0.0
	puck.guide_by = s.id
	puck.curve_miss = Vector2(rng.randf(), rng.randf())   # #347: how far he misjudges the curve
	# the shot's on-target test (#55) again, with the curve (_let_go tested a straight one)
	var on := Puck.would_score(puck.pos, puck.vel, 3.0, 1.0, corner) == 1 - s.team
	if not _shot.is_empty() and bool(_shot["on_target"]) != on:
		_shot["on_target"] = on
		stats["on_target"][s.team] += 1 if on else -1
		for e in events:
			if String(e["kind"]) == "shot" and int(e["who"]) == s.id:
				e["on_target"] = on
	events.append({"kind": "guided", "who": s.id, "corner": corner, "pos": puck.pos})
	stats["guided"][s.team] += 1


## The guided shot's magic ends (#175): a touch, the boards, a post, the goal line or GUIDE_MAX. From here it flies on
## as any puck. "guide_end" event: pos.
func _guide_end() -> void:
	if puck.guide_t < 0.0:
		return
	puck.guide_t = -1.0
	puck.guide_by = -1
	events.append({"kind": "guide_end", "pos": puck.pos})


## The Druid's penguin (ticket 164): Y with the puck shifts him (PENGUIN_TIME s of better stats, the puck kept; no state
## change, so he skates on as he was). Then PENGUIN_COOLDOWN on the one wait. Always starts (true).
func _penguin(s: Skater) -> bool:
	s.penguin_t = PENGUIN_TIME
	s.shift_t = 0.0
	s.ability_cd = PENGUIN_COOLDOWN
	events.append({"kind": "penguin", "who": s.id})
	stats["penguins"][s.team] += 1
	return true


## Each tick for every skater: the penguin's time runs down; knocked down or out of play he turns back at once.
func _penguin_tick(s: Skater, dt: float) -> void:
	if s.penguin_t <= 0.0:
		return
	var down := s.state == Skater.State.DOWN or s.out_of_play()
	s.penguin_t = 0.0 if down else maxf(s.penguin_t - dt, 0.0)
	if s.penguin_t <= 0.0:
		s.shift_t = 0.0
		events.append({"kind": "penguin_end", "who": s.id, "why": "down" if down else "time"})
		if down:
			stats["penguin_downs"][s.team] += 1


## A class ability's whole cooldown, s (#123; #165: the HUD's ability icon sweeps over it); 0 for none. With-the-puck
## abilities that wait their own time (#253, #281, #282) are in it too.
static func ability_cooldown(ability: String) -> float:
	return float({"swing": SWING_COOLDOWN, "arrow": BOW_COOLDOWN, "smite": SMITE_COOLDOWN,
			"freeze": CAST_COOLDOWN, "roots": ROOTS_COOLDOWN, "shield": SHIELD_COOLDOWN,
			"smoke": SMOKE_COOLDOWN, "flurry": FLURRY_COOLDOWN, "burst": MONK_BURST_COOLDOWN,
			"penguin": PENGUIN_COOLDOWN, "blast": BLAST_COOLDOWN, "mirrors": Mirrors.COOLDOWN}.get(ability,
			Kits.cooldown(ability)))   # (#386 on: the December classes')


## The whole of the wait `s` has just started, s (#281, #282: a class's two abilities share one wait but not always one
## length), from the wait first seen, `left` (a frame or a snapshot into it): the shorter of its two abilities'
## cooldowns that is at least that long; `left` when neither is.
static func wait_whole(s: Skater, left: float) -> float:
	var whole := INF
	for a: String in [s.ability(), s.puck_ability()]:
		var cd := ability_cooldown(a) * float(s.boon.get("wait", 1.0))   # (#312)
		if cd >= left - 0.001:
			whole = minf(whole, cd)
	return whole if whole < INF else left


## The way the Druid's line of roots goes (#156, Sean: "make it a line ability where he is aiming"), a unit vector on
## the ice. A person's: from him toward where the crosshair's ray meets the ice (more than 1 m off him), else the ray's
## direction laid flat on the ice (aiming above the horizon). A bot's: toward its Intent.target. Neither: the way he faces.
static func roots_way(s: Skater, it: Intent) -> Vector3:
	var d := Vector3.ZERO
	if it != null and it.aim != Vector3.ZERO:
		d = Vector3(it.aim.x, 0.0, it.aim.z)
		if it.aim.y < -0.01 and it.aim_from.y > 0.0:
			var on_ice := it.aim_from + it.aim * (-it.aim_from.y / it.aim.y)
			var to := Vector3(on_ice.x - s.pos.x, 0.0, on_ice.z - s.pos.z)
			if to.length() > 1.0:
				d = to
	elif it != null and it.target != Vector3.ZERO:
		d = Vector3(it.target.x - s.pos.x, 0.0, it.target.z - s.pos.z)
	return d.normalized() if d.length() > 0.05 else s.forward()


## How far the line of roots from `from` along `way` reaches before the boards (#156): ROOTS_LEN, or less where the
## boards cut it (the vines stop a little inside them).
static func roots_reach(from: Vector3, way: Vector3) -> float:
	var l := 0.0
	while l < ROOTS_LEN:
		var nl := minf(l + 0.25, ROOTS_LEN)
		if Rink.board_sd(Vector3(from.x + way.x * nl, 0.0, from.z + way.z * nl)) > -0.3:
			break
		l = nl
	return l


## Whom a line of roots from `from` along unit `way`, `reach` m long, holds (#156): every opponent skater of team
## `team`'s (never a goalie, never a teammate) on its feet and in play whose body (Rink.SKATER_R round its middle) is
## within ROOTS_HALF of the line and between its two ends, and not untouchable (#177: those on the line go into `lit`
## instead, when it's given). Also the bots' look-ahead (Bot._roots_at).
func roots_line(team: int, from: Vector3, way: Vector3, reach: float, lit: Array = []) -> Array[Skater]:
	var out: Array[Skater] = []
	for o in skaters:
		if o.team == team or o.is_goalie() or o.out_of_play() or o.state == Skater.State.DOWN \
				or o.state == Skater.State.GETUP:
			continue
		var rel := Vector3(o.pos.x - from.x, 0.0, o.pos.z - from.z)
		var along := rel.dot(way)
		if along < -Rink.SKATER_R or along > reach + Rink.SKATER_R:
			continue
		if (rel - way * along).length() <= ROOTS_HALF + Rink.SKATER_R:
			if untouchable(o):
				lit.append(o)    # (#177: in holy light or a Cleric's shield: the vines can't hold him)
			else:
				out.append(o)
	return out


## The Druid's cast starts (#141, #156): the way is locked now (roots_way), he turns to it and points the stick;
## _timers stamps at ROOTS_HIT (_roots_burst). "roots_cast" event: who, way.
func _roots(s: Skater, it: Intent) -> void:
	s.set_state(Skater.State.ROOTS)
	s.ability_cd = ROOTS_COOLDOWN
	s.hit_any = false
	s.charge_t = -1.0
	s.charge = -1.0
	s.one_timer = false
	s.pass_t = -1.0
	var way := roots_way(s, it)
	s.roots_from = Vector3(s.pos.x, 0.0, s.pos.z)
	s.roots_at = s.roots_from + way * ROOTS_LEN    # where he points (he turns to it); the burst sets the real end
	s.roots_n = 0
	s.facing = wrapf(rotate_toward(s.facing, atan2(way.x, way.z), 0.6), -PI, PI)
	events.append({"kind": "roots_cast", "who": s.id, "way": way})
	stats["roots"][s.team] += 1


## The stamp (#156, Sean: "Make roots hold nearby characters in place for a short time"; "a line ability where he is
## aiming"): glowing vines burst up along the line from where he is now, the way locked at Y, ROOTS_LEN long or to the
## boards (roots_from .. roots_at, shown for ROOTS_FX), and every opponent skater roots_line finds is held: rooted for
## ROOTS_HOLD_TIME by its size (Skater.skate stops it and keeps it from skating; it stays on its feet with the puck,
## turns, passes and shoots), the vines round its feet (root_t, root_for). A move that carries it (a body check's lunge,
## a deke, a hockey stop) ends there. Only in play. "roots" event: who, pos (the line's start), end, held (ids).
func _roots_burst(s: Skater) -> void:
	s.hit_any = true
	var way := Vector3(s.roots_at.x - s.roots_from.x, 0.0, s.roots_at.z - s.roots_from.z).normalized()
	if way == Vector3.ZERO:
		way = s.forward()
	var from := Vector3(s.pos.x, 0.0, s.pos.z)
	var reach := roots_reach(from, way)
	s.roots_from = from
	s.roots_at = from + way * reach
	s.roots_t = 0.0
	var held: Array[int] = []
	if phase == Phase.PLAY:
		var lit: Array = []
		for o in roots_line(s.team, from, way, reach, lit):
			var secs := float(ROOTS_HOLD_TIME[clampi(o.size(), 0, 2)])
			o.rooted = maxf(o.rooted, secs)
			o.root_t = 0.0
			o.root_for = o.rooted
			o.root_by = s.id
			if o.state in [Skater.State.CHECK, Skater.State.DEKE, Skater.State.STOP]:
				o.set_state(Skater.State.SKATE)
			held.append(o.id)
		for o in lit:
			_shrug(o, s, "roots", o.pos)    # (#177: in holy light or a Cleric's shield: the vines can't hold him)
	s.roots_n = held.size()
	stats["roots_held"][s.team] += held.size()
	events.append({"kind": "roots", "who": s.id, "pos": s.roots_from, "end": s.roots_at, "held": held})


## The Druid's thorns (#141, her passive): stick checker `c`'s stick is tangled on `d`: it stumbles (slowed and wobbling
## THORNS_TIME) and can't take the puck meanwhile. Once a stick check. "thorns" event: who (the Druid), target.
func _thorns(d: Skater, c: Skater) -> void:
	c.tangled = true
	c.stun = maxf(c.stun, THORNS_TIME)
	c.rock((c.pos - d.pos).normalized(), THORNS_TIME, STUMBLE_WOBBLE)
	c.no_pick = maxf(c.no_pick, THORNS_TIME)
	c.vel *= 0.6
	d.thorn_t = 0.0
	d.thorn_on = c.id
	d.thorn_at = c.pos + sweep_at(c, c.sweep_f)
	d.thorn_at.y = 0.0
	stats["thorns"][d.team] += 1
	events.append({"kind": "thorns", "who": d.id, "target": c.id, "pos": d.thorn_at})


## Whether skater `o` has thorns (#141: the Druid's passive).
static func thorny(o: Skater) -> bool:
	return bool(o.stats().get("thorns", false))


## Where the stick strikes the ice (#123): in front of him, a little to the stick side (the clip's blade, about 1.2 m
## out). The view's pillar of light rises there and the crack is centred there; the reach (SMITE_R) and the kill
## (SMITE_KILL_R) are measured from it (#155; it was his middle).
static func smite_spot(s: Skater) -> Vector3:
	return smite_spot_from(s.pos, s.forward(), s.right() * float(s.stick_side))


## smite_spot for a skater at `pos` facing `fwd` with its stick side `side` (its right() x stick_side): bots use it to
## see where a smite they start now will land.
static func smite_spot_from(pos: Vector3, fwd: Vector3, side: Vector3) -> Vector3:
	var p := pos + fwd * 1.2 + side * 0.25
	p.y = 0.0
	return p


## How hard the smite throws a skater of size class `size` standing `dist` m from the strike point (m/s): 0 out of
## reach (past SMITE_R); inside SMITE_KILL_R it is killed instead, the number is SMITE_PUSH_NEAR's.
static func smite_push(size: int, dist: float) -> float:
	if dist > SMITE_R:
		return 0.0
	var u := clampf((dist - SMITE_KILL_R) / (SMITE_R - SMITE_KILL_R), 0.0, 1.0)
	return lerpf(SMITE_PUSH_NEAR, SMITE_PUSH_FAR, u) * float(SMITE_SIZE[clampi(size, 0, 2)])


## The strike (#123, the owner: "smite the area around him, knocking people back and knocking light players down";
## #155, Sean: "when you use it very close they are killed ... if they are further away (within the boundary of where
## the marks are on the ground) they are knocked away and lose the puck"). Every opponent skater (never a goalie, never
## a teammate, nobody down or out of play) whose middle is within SMITE_R of the strike point (smite_spot):
## - within SMITE_KILL_R: its head comes off, as the barbarian's swing does it (_behead: the puck dropped, HEADLESS, out
##   of play, back on an own end-zone dot after HEAD_TIME); tier "head";
## - further, to the crack's edge: thrown straight away from the strike at smite_push (harder nearer; a light hardest, a
##   heavy only shoved) and the puck knocked off its stick along the throw, every size. A light is floored (DOWN,
##   SMITE_DOWN s), a medium knocked back (slowed and wobbling as a body check's knock-back), a heavy stumbles. One
##   pinned to the boards is freed by it.
## He has no puck (Y with it is his holy light, #161). One in holy light (untouchable, #177) is neither beheaded nor
## thrown and keeps the puck (a "holy_block"). Events: "smite_strike" (where, how many it reached), a "smite_hit" for
## each (and the swing's "head_off" for a kill).
func _smite_strike(s: Skater) -> void:
	var hits := 0
	var c := smite_spot(s)
	s.smite_t = 0.0
	s.smite_at = c
	s.smite_c = c
	for o in skaters:
		if o.team == s.team or o.is_goalie() or o.state == Skater.State.DOWN or o.state == Skater.State.GETUP \
				or o.out_of_play():
			continue
		var d := Vector3(o.pos.x - c.x, 0.0, o.pos.z - c.z)
		var dist := d.length()
		if dist > SMITE_R:
			continue
		if untouchable(o):
			_shrug(o, s, "smite", o.pos)    # (#177: not thrown, not floored, keeps the puck)
			continue
		var n := d / dist if dist > 0.05 else s.forward()
		var had := o.has_puck
		hits += 1
		stats["smite_hits"][s.team] += 1
		if dist <= SMITE_KILL_R:
			_behead(s, o, n)
			stats["smite_kills"][s.team] += 1
			if had:
				stats["smite_loose"][s.team] += 1
			events.append({"kind": "smite_hit", "who": s.id, "target": o.id, "tier": "head", "pos": o.pos, "dir": n,
					"speed": 0.0, "dist": dist, "puck": had, "loose": had})
			continue
		var push := smite_push(o.size(), dist)
		var tier: String = ["down", "back", "push"][clampi(o.size(), 0, 2)]
		if had:
			_knock_loose(o, n * 3.0 + o.vel * 0.3)
			stats["smite_loose"][s.team] += 1
		if o.state != Skater.State.SKATE and o.state != Skater.State.STOP:
			o.set_state(Skater.State.SKATE)    # whatever it was doing (a check, a deke, a swing, pinned) the blast ends it
		o.vel = o.vel * 0.2 + n * push
		o.charge_t = -1.0
		o.charge = -1.0
		o.pass_t = -1.0
		if tier == "down":
			_floor(o, n, SMITE_DOWN, s.id, 1.0 - clampf((dist - SMITE_KILL_R) / (SMITE_R - SMITE_KILL_R), 0.0, 1.0))
			stats["smite_downs"][s.team] += 1
		elif tier == "back":
			o.stun = maxf(o.stun, KNOCKBACK_TIME)
			o.rock(n, KNOCKBACK_TIME, KNOCKBACK_WOBBLE)
		else:
			o.stun = maxf(o.stun, STUMBLE_TIME)
			o.rock(n, STUMBLE_TIME, STUMBLE_WOBBLE)
		events.append({"kind": "smite_hit", "who": s.id, "target": o.id, "tier": tier, "pos": o.pos, "dir": n,
				"speed": push, "dist": dist, "puck": had, "loose": had})
	events.append({"kind": "smite_strike", "who": s.id, "pos": c, "centre": c, "r": SMITE_R, "kill_r": SMITE_KILL_R,
			"hits": hits, "puck": s.has_puck})


## Steadfast (#123): whether `t` can't be pinned to the boards (the Paladin's passive, Skater.ROLES "steadfast").
static func steadfast(t: Skater) -> bool:
	return bool(t.stats().get("steadfast", false))


## A check that would pin a steadfast skater (#123) is shrugged off: he braces against the boards, wobbles a moment and
## goes on, puck, speed and all; the checker bounces off him. A "check" event with tier "brace".
func _brace(h: Skater, t: Skater, n: Vector3, score: float, closing: float) -> void:
	events.append({"kind": "check", "who": h.id, "target": t.id, "force": score, "down": false, "tier": "brace",
			"closing": closing, "by": "body", "would": HIT_NAMES[hit_tier(h, t, score)]})
	stats["checks"][h.team] += 1
	stats["braces"][h.team] += 1
	h.vel = h.vel * 0.3 - n * minf(closing * 0.25, 2.5)
	var into := t.vel.dot(n)
	if into > 0.0:
		t.vel -= n * into        # not pushed on into the boards
	t.rock(n, STUMBLE_TIME, STUMBLE_WOBBLE)


## Where a swing's stick points t s into it: radians from straight ahead, + toward the stick side. Held at SWING_ARC
## through the wind-up, round to -SWING_ARC over SWING_HIT, held there through the follow-through.
static func swing_angle(t: float) -> float:
	var u := clampf((t - SWING_WINDUP) / SWING_HIT, 0.0, 1.0)
	return SWING_ARC * (1.0 - 2.0 * u)


## The swings this tick (#63), after everyone moved: the part of the sweep each stick went through this tick (from
## where it pointed a tick ago to where it points now), and any opponent skater whose middle it passed within
## SWING_REACH (allowing for its body's width) loses its head. Only in play.
func _swings(dt: float) -> void:
	if phase != Phase.PLAY:
		return
	for s in skaters:
		if s.state != Skater.State.SWING:
			continue
		var a0 := swing_angle(s.state_t - dt)
		var a1 := swing_angle(s.state_t)
		if a0 <= a1:
			continue
		var fwd := s.forward()
		var side := s.right() * s.stick_side
		for o in skaters:
			if o.team == s.team or o.is_goalie() or o.state == Skater.State.DOWN or o.out_of_play():
				continue
			var d := o.pos - s.pos
			d.y = 0.0
			var dist := d.length()
			if dist > SWING_REACH or dist < 0.01:
				continue
			var bearing := atan2(d.dot(side), d.dot(fwd))
			var slack := atan2(Rink.SKATER_R, dist)
			if bearing <= a0 + slack and bearing >= a1 - slack:
				if untouchable(o):
					s.hit_any = true
					_shrug(o, s, "swing", o.pos + Vector3(0.0, body_h(o), 0.0))   # (#177: the bat rings off; his head stays on)
					continue
				_behead(s, o, fwd * sin(bearing) - side * cos(bearing))


## A swing connects (#63): `o`'s head comes off. It drops the puck where it is (loose, still), is knocked along the
## swing, and lies headless, out of play, for HEAD_TIME; then _respawn puts it back on an own end-zone dot (#131). `sweep` is the way
## the stick was going (the head flies off along it and out, Skater.head_dir).
func _behead(s: Skater, o: Skater, sweep: Vector3) -> void:
	s.hit_any = true
	var had := o.has_puck
	if had:
		_knock_loose(o, Vector3.ZERO)
	var out := Vector3(o.pos.x - s.pos.x, 0.0, o.pos.z - s.pos.z).normalized()
	o.head_dir = (sweep * 0.8 + out * 0.5).normalized()
	o.vel = o.vel * 0.3 + o.head_dir * 2.5
	o.down_dir = o.head_dir
	_take_out(o, Skater.State.HEADLESS, s.id)
	events.append({"kind": "head_off", "who": s.id, "target": o.id, "pos": o.pos, "dir": o.head_dir, "puck": had})
	stats["heads"][s.team] += 1


## A body check big enough explodes its target (#75): a cartoon burst, no gore (the view: a puff of snow and bits of
## kit flying along the hit). The puck squirts on along the hit; the skater is out of play like a headless one (#63)
## and _respawn puts it back on an own end-zone dot after BURST_TIME (#131).
func _explode(h: Skater, t: Skater, n: Vector3) -> void:
	var had := t.has_puck
	if had:
		_knock_loose(t, n * 4.0 + t.vel * 0.3)
	t.down_dir = n
	t.vel = Vector3.ZERO
	_take_out(t, Skater.State.EXPLODED, h.id)
	events.append({"kind": "burst", "who": h.id, "target": t.id, "pos": t.pos, "dir": n, "puck": had})


## Floors skater `o` (#445): DOWN for `secs`, sliding along `n` (unit, the way the hit drove him), then GETUP. The one place
## a skater is knocked down, whatever did it (a body check, the arrow, the smite, the blast, the dragon's breath): a shot or a
## pass he was winding up stops, and what he was holding up ends (#301). His push and the puck are the caller's. `by`: who;
## `force`: how near it was to killing him, 0..1 (Skater.hit_force: he is thrown into the air from FLY_FROM up).
func _floor(o: Skater, n: Vector3, secs: float, by: int, force := 0.0) -> void:
	o.down_dir = n
	o.hit_force = clampf(force, 0.0, 1.0)
	o.set_state(Skater.State.DOWN)
	o.hold_t = secs
	o.charge_t = -1.0
	o.charge = -1.0
	o.one_timer = false
	o.pass_t = -1.0
	o.wobble = 0.0
	o.reel = 0.0
	_conc_broken(o, by)


## Out of play until _respawn (HEADLESS #63, EXPLODED #75): whatever it was doing stops, and what it was holding up
## ends (#301). `by`: the skater who did it.
func _take_out(o: Skater, state: Skater.State, by: int) -> void:
	o.set_state(state)
	o.charge_t = -1.0
	o.charge = -1.0
	o.one_timer = false
	o.pass_t = -1.0
	o.stun = 0.0
	o.wobble = 0.0
	o.reel = 0.0
	_conc_broken(o, by)


## What skater `s` is holding up now that ends when it's floored or killed (#301, concentration): "freeze" (the puck she
## froze), "roots" (skaters his vines hold), "shield" (hers on a teammate), "mirrors", and an armed next shot: "blast",
## "rocket", "guided"; and "storm" (the Bulwark's blizzard, #476). Not here, so they go on without their caster: the Rogue's smoke, a shot already in flight, the
## Monk's burst; the Druid's penguin ends in _penguin_tick as before. A new ability that lasts adds itself here and its
## ending to _conc_broken.
func concentration(s: Skater) -> Array[String]:
	var out: Array[String] = []
	if puck.frozen > 0.0 and puck.frozen_by == s.id:
		out.append("freeze")
	if skaters.any(func(o: Skater) -> bool: return o.rooted > 0.0 and o.root_by == s.id):
		out.append("roots")
	if skaters.any(func(o: Skater) -> bool: return o.shielded() and o.shield_by == s.id):
		out.append("shield")
	if Mirrors.up(s):
		out.append("mirrors")
	if s.blast:
		out.append("blast")
	if s.rocket_armed:
		out.append("rocket")
	if s.guide_armed:
		out.append("guided")
	if s.storm_t > 0.0:
		out.append("storm")
	return out


## Skater `s` was just floored or killed by skater `by` (#301): all it was holding up ends at once, each with its own
## usual ending (the ice thaws, the vines sink, the bubble goes, the mirrors vanish, the charge is lost); the cooldown
## stays spent. A "conc_end" event for each (who, what, by, pos), and the cue over `s` (Skater.conc_t). Every place a
## skater goes DOWN or out of play calls this (_take_out does it for the kills).
func _conc_broken(s: Skater, by: int) -> void:
	for what in concentration(s):
		match what:
			"freeze":
				_thaw()
			"roots":
				for o in skaters:
					if o.rooted > 0.0 and o.root_by == s.id:
						o.rooted = 0.0
						o.root_for = minf(o.root_for, maxf(o.root_t, 0.0))   # the vines sink from now (RootsFx)
			"shield":
				for o in skaters:
					if o.shielded() and o.shield_by == s.id:
						_holy_over(o)
			"mirrors":
				Mirrors.end(self, s, "conc")
			"storm":
				Bulwark.calm(self, s)
			_:
				_charge_lost(s)
		s.conc_t = 0.0
		events.append({"kind": "conc_end", "who": s.id, "what": what, "by": by, "pos": s.pos})
		stats["conc_ends"][1 - s.team] += 1


## Back from a head-off (#63), an explode (#75) or a Ranger's arrow that bursts it (#115): whole again, on one of its
## own end-zone faceoff dots (#131, the owner: "exploded/decapitated players now respawn on their defensive dots
## rather than center ice"; it was centre ice), or beside one when another skater stands there (two respawns never
## stack); standing still, facing the net it attacks.
func _respawn(s: Skater) -> void:
	var spot := respawn_spot(s)
	s.pos = spot
	s.vel = Vector3.ZERO
	s.facing = 0.0 if Rink.attack_sign(s.team) > 0.0 else PI
	s.set_state(Skater.State.SKATE)
	s.head_dir = Vector3.ZERO
	s.no_pick = 0.0
	events.append({"kind": "respawn", "who": s.id, "pos": spot})


## Where `s` respawns (#131): one of its own end-zone faceoff dots (`Rink.END_DOT`, in the zone it defends), the one on
## the side of the ice where it fell (x >= 0: the +x dot), so it is back in the play it left; if a skater on its feet
## stands within RESPAWN_GAP of that dot, the other dot; if both are taken, the first clear spot stepping RESPAWN_GAP
## at a time from the near dot, then the far one, along their line toward the middle of the ice (goalies and others
## out of play don't count). Claude's pick: the near side, not the side away from the puck, so where it comes back is
## easy to predict.
func respawn_spot(s: Skater) -> Vector3:
	var z := -Rink.attack_sign(s.team) * Rink.END_DOT.y
	var near := 1.0 if s.pos.x >= 0.0 else -1.0
	for k in 7:
		for side: float in [near, -near]:
			var p := Vector3(side * (Rink.END_DOT.x - RESPAWN_GAP * k), 0.0, z)
			if _respawn_clear(s, p):
				return p
	return Vector3(near * Rink.END_DOT.x, 0.0, z)


func _respawn_clear(s: Skater, p: Vector3) -> bool:
	for o in skaters:
		if o != s and not o.is_goalie() and not o.out_of_play() \
				and Vector2(o.pos.x - p.x, o.pos.z - p.z).length() < RESPAWN_GAP - 0.05:
			return false
	return true


# --- The barbarian's blast and rebuff (#160, #168) ------------------------------------------------------------------

## Y with the puck (#160): charges the barbarian's next shot (Skater.blast) and starts the class's wait (BLAST_COOLDOWN). False when
## it's charged already (then Y does what it did before).
func _blast_arm(s: Skater) -> bool:
	if s.blast:
		return false
	s.blast = true
	s.ability_cd = BLAST_COOLDOWN
	stats["blasts"][s.team] += 1
	events.append({"kind": "blast_arm", "who": s.id})
	return true


## An armed next shot is lost (#160, #198): the barbarian's (a "blast_lost" event), the Ranger's or the Cleric's ("charge_lost").
func _charge_lost(s: Skater) -> void:
	if s.blast:
		s.blast = false
		stats["blast_lost"][s.team] += 1
		events.append({"kind": "blast_lost", "who": s.id})
	if s.rocket_armed or s.guide_armed:
		events.append({"kind": "charge_lost", "who": s.id, "what": "rocket" if s.rocket_armed else "guided"})
		stats["charge_lost"][s.team] += 1
		s.rocket_armed = false
		s.guide_armed = false


## Every tick, after the puck moved (#160): a charge on a skater who no longer has the puck is lost (knocked off it,
## passed it, the whistle: a "blast_lost" event); a blast shot that anyone touched (a goalie's save too), that slowed
## below BLAST_MIN, froze, went in or left play is spent; the fireball's clock (Skater.blast_t).
func _blast_upkeep(dt: float) -> void:
	for s in skaters:
		if not s.has_puck:
			_charge_lost(s)      # #198: the Ranger's and the Cleric's armed shots are lost the same way
		if s.blast_t >= 0.0:
			s.blast_t = s.blast_t + dt if s.blast_t + dt < BLAST_FX else -1.0
	if puck.blast >= 0 and (puck.holder >= 0 or puck.shot_by != puck.blast or puck.frozen > 0.0 or puck.in_goal >= 0
			or phase != Phase.PLAY or Vector2(puck.vel.x, puck.vel.z).length() < BLAST_MIN):
		puck.blast = -1


## A blast shot reaches `o`, the first opposing skater that would block it or take it (#160, from _pickups): a light or
## medium bursts (_explode, as a huge body check: out of play, back on an own end-zone dot), a heavy is floored, and the
## puck flies on along its way at BLAST_KEEP of its speed, still the barbarian's shot; the blast is spent. A
## "blast_hit" event (tier "explode" or "down"); the fireball shows on the shooter's blast_t / blast_at.
func _blast_through(o: Skater) -> void:
	var sh := skaters[puck.blast]
	puck.blast = -1
	var n := Vector3(puck.vel.x, 0.0, puck.vel.z)
	n = n.normalized() if n.length() > 0.01 else Vector3(o.pos.x - sh.pos.x, 0.0, o.pos.z - sh.pos.z).normalized()
	var tier := "down" if Skater.weight_of(o.role) == "heavy" else "explode"
	sh.blast_t = 0.0
	sh.blast_at = puck.pos
	if tier == "explode":
		_explode(sh, o, n)
	else:
		o.vel = o.vel * 0.3 + n * BLAST_PUSH
		_floor(o, n, BLAST_DOWN, sh.id, BLAST_FORCE)
	puck.vel *= BLAST_KEEP
	puck.through = o.id
	stats["blast_hits"][sh.team] += 1
	events.append({"kind": "blast_hit", "who": sh.id, "target": o.id, "pos": puck.pos, "dir": n, "tier": tier})


## A blast shot reaches skater `o` in its way (#160): an opponent is blasted (_blast_through) and true, the puck flies
## on. A Paladin in holy light shrugs it off (#177): not burst or floored; the blast is spent on him and false, the puck
## comes on to him as any shot does. Anyone else (a teammate; no blast shot): false, nothing done.
func _blast_meets(o: Skater) -> bool:
	if puck.blast < 0 or o.team == skaters[puck.blast].team:
		return false
	if untouchable(o):
		_shrug(o, skaters[puck.blast], "blast", puck.pos)
		puck.blast = -1
		return false
	_blast_through(o)
	return true


## A blast shot in the air over PICK_HIGH (#201): no stick takes it there, but it still meets the first opponent whose
## body it reaches below BLAST_HIGH (within PICK_BODY of his middle, as _pickups; the same skaters it looks at).
func _blast_high() -> void:
	if puck.blast < 0 or puck.pos.y > BLAST_HIGH:
		return
	var sh := skaters[puck.blast]
	var best: Skater = null
	var best_d := PICK_BODY
	for s in skaters:
		if s.is_goalie() or s.team == sh.team or s.no_pick > 0.0:
			continue
		if not (s.can_act() or s.state == Skater.State.CHECK):
			continue
		var d := Vector2(puck.pos.x - s.pos.x, puck.pos.z - s.pos.z).length()
		if d < best_d:
			best_d = d
			best = s
	if best != null:
		_blast_meets(best)


## Whether barbarian `h` rebuffs `t` as they touch (#168): h has the passive (Skater.REBUFF_LOOKS) and is on his feet;
## t is a medium or light skater on its feet (never a heavy or a goalie), an opponent (or anyone, REBUFF_MATES), not
## untouchable (#177), and the two haven't in the last REBUFF_PAIR s.
func rebuffs(h: Skater, t: Skater) -> bool:
	if not Skater.REBUFF_LOOKS.has(h.look) or h.is_goalie() or t.is_goalie() or (t.team == h.team and not REBUFF_MATES):
		return false
	if Skater.weight_of(t.role) == "heavy" or h.tied_up() or h.out_of_play() or t.tied_up() or t.out_of_play():
		return false
	if untouchable(t):
		return false           # (#177: a Paladin in holy light isn't knocked back by anything)
	return _time >= float(_rebuff_at.get(rebuff_key(h, t), -1.0))


static func rebuff_key(h: Skater, t: Skater) -> int:
	return h.id * 16 + t.id


## The rebuff (#168): `t` is knocked back from barbarian `h` along `n` (from h to t): at least REBUFF_SPEED away from
## him, a short stagger and a wobble, on its feet, puck and all. A "rebuff" event.
func _rebuff(h: Skater, t: Skater, n: Vector3) -> void:
	_rebuff_at[rebuff_key(h, t)] = _time + REBUFF_PAIR
	var away := t.vel.dot(n)
	if away < REBUFF_SPEED:
		t.vel += n * (REBUFF_SPEED - away)
	t.stun = maxf(t.stun, REBUFF_STUN)
	if t.wobble < REBUFF_WOBBLE:
		t.rock(n, REBUFF_WOBBLE, REBUFF_AMP)
	stats["rebuffs"][h.team] += 1
	events.append({"kind": "rebuff", "who": h.id, "target": t.id, "pos": t.pos, "dir": n, "puck": t.has_puck})


func _release_intent(s: Skater, it: Intent, power: float, one_timer: bool) -> void:
	power = clampf(power, MIN_POWER, 1.0)
	var shot_speed := shot_speed_of(s, power)
	var rocket := s.rocket_armed      # #198: the Ranger's armed shot: rocket speed and drag, the deadeye
	var drag := Puck.ROCKET_DRAG if rocket else 1.0
	if power >= FULL_POWER and s.stats().has("full_shot") and not rocket:
		stats["full_shots"][s.team] += 1
	var guided := s.guide_armed and phase == Phase.PLAY   # #198: the Cleric's armed shot curves to a corner
	var corner := _guide_corner_for(s, it) if guided else Vector3.ZERO
	# A bot's guided shot leaves along its aim, as a person's does (#400: it used to leave at the net's middle, so the
	# curve was wasted; Bot.guided_spot aims it wide of the post, low, and the magic bends it into the corner)
	var target := it.target
	if it.aim != Vector3.ZERO:
		# A person's shot (#86: shoot only shoots, the left stick has no say): exactly through the crosshair's point at
		# shot speed, on a teammate, an opponent or the ice too; on open air a real shot along the ray (shot_velocity).
		aim_pt = Riftweaver.crosshair_point(self, s, it)   # #460
		_let_go(s, shot_velocity(s, it.aim_from, it.aim, power), true, -1, one_timer, power, drag)
	else:
		release(s, target, shot_speed, true, -1, one_timer, drag)   # a bot's shot (its passes go on A: _bot_pass)
	if rocket:
		_rocket_shot(s)
	if guided:
		_guided_shot(s, corner)


## The velocity a person's shot leaves `s`'s blade with, for the crosshair's ray (aim_from, aim) and the meter's
## `power`: exactly through the point the crosshair is on (Aim.resolve; on a skater, where the ray meets them), or on
## open air along the ray with CARRY_INHERIT of the skater's run. Pure: changes nothing (_release_intent shoots with
## it; Settings' Developer overlays, #169, draw the shot's flight from it before the button is let go).
func shot_velocity(s: Skater, aim_from: Vector3, aim: Vector3, power: float) -> Vector3:
	var shot_speed := shot_speed_of(s, clampf(power, MIN_POWER, 1.0))
	var res := Aim.resolve(self, s, aim_from, aim)
	var kind: String = res["kind"]
	var point: Vector3 = res["point"]
	if kind == "air":
		return aim.normalized() * shot_speed + Vector3(s.vel.x, 0.0, s.vel.z) * CARRY_INHERIT
	if kind == "skater":
		point = aim_from + aim.normalized() * float(res["t"])   # where the crosshair is on them
	return release_velocity(s, point, shot_speed)


## Which way a pass goes by the left stick now, on the ice, ZERO when the stick says nothing: exactly the way the
## stick points relative to the skater (#70, the owner: "i want it to go in the direction of LS exactly, relative to the
## character": up is the way it faces, right its right, and every angle in between), from the stick if it's pushed
## firmly now, else its last firm push while A was held if that was at most STICK_GRACE s ago (#67, the owner let go
## of the stick and the button together: the play log showed the stick held right up to the release and back in the
## middle on the tick the puck left), else the stick if it's pushed at all. The skater's facing is the one it has as the
## puck leaves. (Shoot's directional passing, #52, went with #86: this is the pass button's.)
func stick_way(s: Skater, it: Intent) -> Vector3:
	var now := left_stick(it)
	var ls := Vector2.ZERO
	if now.length() >= STICK_FIRM:
		ls = now
	elif _firm_age.get(s.id, INF) <= STICK_GRACE:
		ls = _firm_ls[s.id]
	elif now.length() > 0.001:
		ls = now
	if ls == Vector2.ZERO:
		return Vector3.ZERO
	return (s.right() * ls.x + s.forward() * -ls.y).normalized()


## A person's left stick as pushed (#70): x right, y down (Godot's axes; up is -1), length 0..1, the deadzone already
## taken out by Controls. The intent carries it turned by the person's camera (`move`, or `stick` in practice's Shooting
## drill); the camera's heading is the crosshair ray's along the ice (the crosshair is the middle of the picture,
## PlayerCam.aim_dir), so this undoes the turn exactly, on the host too for a client's skater. ZERO for a bot (no aim).
static func left_stick(it: Intent) -> Vector2:
	var cam_f := Vector3(it.aim.x, 0.0, it.aim.z)
	if cam_f.length() < 0.001:
		return Vector2.ZERO
	cam_f = cam_f.normalized()
	var cam_r := cam_f.cross(Vector3.UP)   # (PlayerCam.ground_axes: right, forward)
	var mv := it.stick if it.stick != Vector3.ZERO else it.move
	return Vector2(mv.dot(cam_r), -mv.dot(cam_f))


## Every tick of a person's: while A is held, a firm push of the left stick is remembered (stick_way).
func _remember_stick(s: Skater, it: Intent, dt: float) -> void:
	var ls := left_stick(it)
	if it.pass_held and ls.length() >= STICK_FIRM:
		_firm_ls[s.id] = ls.normalized()
		_firm_age[s.id] = 0.0
	elif _firm_age.has(s.id):
		_firm_age[s.id] += dt


## Lets the puck go from `s`'s blade so it passes exactly through `point` at `speed`: along the ice when the point is on
## the ice, else on the lower arc through it (straight at it when it can't reach). Used by people, bots and goalies.
## `at`: from there, not the blade (the Monk's tip, #173).
func release(s: Skater, point: Vector3, speed: float, is_shot: bool, to := -1, one_timer := false, drag := 1.0,
		at := Vector3.INF) -> void:
	aim_pt = point                                     # #460
	_let_go(s, release_velocity(s, point, speed, at), is_shot, to, one_timer, speed, drag, at)


## The velocity release() lets the puck go with from `s`'s blade (or `at`) to pass exactly through `point` at `speed`.
## Pure.
func release_velocity(s: Skater, point: Vector3, speed: float, at := Vector3.INF) -> Vector3:
	var from := blade_spot(s) if at == Vector3.INF else at
	var d := point - from
	var flat := Vector3(d.x, 0.0, d.z)
	var dx := flat.length()
	var v: Vector3
	if point.y <= Rink.PUCK_H or dx < 0.05:
		v = (flat / maxf(dx, 0.01)) * speed
	else:
		var dy := point.y - Rink.PUCK_H * 0.5
		var g := Puck.GRAVITY
		var disc := speed * speed * speed * speed - g * (g * dx * dx + 2.0 * dy * speed * speed)
		var ang: float
		if disc >= 0.0:
			ang = atan((speed * speed - sqrt(disc)) / (g * dx))
		else:
			ang = atan2(dy, dx) + 0.15
		v = (flat / dx) * cos(ang) * speed + Vector3(0.0, sin(ang) * speed, 0.0)
	return v


## `drag` below 1: the Ranger's rocket (ticket 162, Puck.start_rocket); any other release ends one. `at`: the puck
## starts there, not on the blade (the Monk's tip, #173).
func _let_go(s: Skater, v: Vector3, is_shot: bool, to: int, one_timer: bool, power: float, drag := 1.0,
		at := Vector3.INF) -> void:
	puck.holder = -1
	drop_by = -1
	s.has_puck = false
	s.hold_t = 0.0
	puck.pos = blade_spot(s) if at == Vector3.INF else at
	puck.vel = v
	if Vector2(v.x, v.z).length() > 0.1:
		s.shot_way = Vector3(v.x, 0.0, v.z).normalized()
	puck.spin = 20.0 * s.stick_side
	puck.flight_t = 0.0
	puck.end_rocket()
	if drag < 1.0:
		puck.start_rocket(drag)
	puck.last_touch = s.id
	puck.last_team = s.team
	_last_by_team[s.team] = s.id
	s.no_pick = 0.3
	dead_by = -1
	_ice = {}
	if icing and not practice and not s.is_goalie() and puck.pos.z * Rink.attack_sign(s.team) < 0.0:
		_ice = {"team": s.team, "who": s.id, "x": puck.pos.x}   # from behind the red line: may ice (#107)
	if not s.is_goalie():
		s.set_state(Skater.State.SHOOT)
	_end_shot("other")
	puck.blast = -1
	if is_shot and s.blast:
		puck.blast = s.id          # the barbarian's charged shot (#160); a pass loses the charge (_blast_upkeep)
		s.blast = false
		stats["blast_shots"][s.team] += 1
	Kits.let_go(self, s, is_shot)   # the December classes (#386 on)
	var type := _next_type if is_shot else ""
	s.shot_kind = "" if not is_shot else "one_timer" if one_timer else type if type != "" else WRIST
	var warn := _next_warn if is_shot else 0.0
	puck.perfect = is_shot and _next_perfect
	puck.drag_t = 0.0          # (Puck.fly: perfect till something touches it)
	puck.fool = 0.0
	_next_type = ""
	_next_warn = 0.0
	_next_perfect = false
	if is_shot:
		puck.shot_by = s.id
		puck.shot_speed = v.length()
		var dist := Vector3(puck.pos.x, 0.0, puck.pos.z).distance_to(Rink.own_goal(1 - s.team))
		# #329 (Sean: "Instead of slowing down the goalies reaction time when shooting from distance"): no plain shot is read
		# late by a roll any more, only the two armed ones, the Ranger's rocket and the Cleric's guided shot
		var roll := rng.randf()
		puck.read_late = Goalie.late_by(dist, puck.shot_speed) if (drag < 1.0 or s.guide_armed) and roll < Goalie.late_read(dist, puck.shot_speed) else 0.0
		puck.read_err = 0.0
		# #217: the shot's type and the wind-up the goalie saw. A skater screening it hides the wind-up (no warning,
		# the late read as any shot's); a slap seen coming is never read late.
		if one_timer and type == "":
			type = "one_timer"
		var hidden := false
		if warn > 0.0 and not s.is_goalie() and goalie(1 - s.team) != null:
			hidden = Goalie.screen(self, goalie(1 - s.team), puck)
		if hidden:
			warn = 0.0
		elif type == SLAP:
			puck.read_late = 0.0
		var gk := goalie(1 - s.team) if not s.is_goalie() else null
		if gk != null:
			# #400: a blast hidden behind the goalie's own skater until it blows him up; a Sorcerer shooting while the
			# goalie guards one of her mirrors
			if Goalie.blast_screen(self, gk, puck):
				puck.read_late += Goalie.BLAST_LATE
				puck.read_err += Goalie.BLAST_ERR
			if Mirrors.up(s) and Mirrors.fooled(s, gk):
				puck.read_late += Mirrors.GOALIE_LATE
				gk.set_t = 0.0         # (set for the mirror it watched, not for her)
		puck.shot_type = type
		puck.warn = warn
		match type:
			SNAP:
				stats["snaps"][s.team] += 1
			WRIST:
				stats["wrists"][s.team] += 1
			SLAP:
				stats["slaps"][s.team] += 1
				if hidden:
					stats["slaps_hidden"][s.team] += 1
		if puck.perfect:
			stats["perfect_slaps" if type == SLAP else "perfect_wrists"][s.team] += 1
		_smoke_shot(s, v)
		if s.sold_t >= 0.0:
			# a fake sold a dangle just before (#218): the goalie bit too
			puck.read_late += FAKE_LATE
			puck.read_err += FAKE_ERR
			s.sold_t = -1.0
			events.append({"kind": "sold_shot", "who": s.id})
		stats["shots"][s.team] += 1
		var on_target := Puck.would_score(puck.pos, puck.vel, 3.0, drag, Vector3.INF, puck.wells) == 1 - s.team
		if on_target:
			stats["on_target"][s.team] += 1
		_shot = {"who": s.id, "team": s.team, "on_target": on_target, "saved": false}
		events.append({"kind": "shot", "who": s.id, "power": clampf(v.length() / 38.0, 0.0, 1.0), "speed": v.length(),
			"lifted": v.y > 1.0, "one_timer": one_timer, "on_target": on_target, "blast": puck.blast >= 0,
			"type": type, "warn": warn, "hidden": hidden, "perfect": puck.perfect})
	else:
		puck.shot_by = -1
		puck.shot_type = ""
		puck.warn = 0.0
		puck.read_late = 0.0       # (#347: the last shot's; a goalie reads a pass going in too)
		puck.read_err = 0.0
		stats["passes"][s.team] += 1
		events.append({"kind": "pass", "who": s.id, "to": to})


## How the shot in flight ended (#55): "goal", "save" (its goalie stopped it, unless it then went in before anyone
## else touched it), "block" (a skater of the defending team got in the way), "other" (a teammate touched it, the
## whistle, the next release). On-target shots' ends count in stats ot_saved / ot_goals / ot_blocked / ot_other,
## indexed by the defending team (its goalie). Goalie save % = ot_saved / (ot_saved + ot_goals).
func _end_shot(result: String) -> void:
	if _shot.is_empty():
		return
	var sh := _shot
	_shot = {}
	if sh["saved"] and result != "goal":
		result = "save"
	if sh["on_target"]:
		var key: String = {"save": "ot_saved", "goal": "ot_goals", "block": "ot_blocked"}.get(result, "ot_other")
		stats[key][1 - int(sh["team"])] += 1
	events.append({"kind": "shot_end", "who": sh["who"], "team": sh["team"], "on_target": sh["on_target"],
		"result": result})


## Skater `s` touched the shot in flight: its goalie or a defender ends it (save, block), a teammate (a tip) too.
func _shot_touch(s: Skater, held: bool) -> void:
	if _shot.is_empty():
		return
	if s.team == int(_shot["team"]):
		_end_shot("other")
	elif not s.is_goalie():
		_end_shot("block")
	elif held:
		_end_shot("save")
	else:
		_shot["saved"] = true


func _timers(s: Skater) -> void:
	match s.state:
		Skater.State.SHOOT:
			if s.state_t >= SHOOT_TIME and s.swing_t < 0.0 and s.whiff <= 0.0:
				s.set_state(Skater.State.SKATE)
		Skater.State.CHECK:
			if s.state_t >= CHECK_TIME:
				if not s.hit_any:
					s.stun = CHECK_MISS
				s.set_state(Skater.State.SKATE)
		Skater.State.DEKE:
			if s.state_t >= DEKE_TIME:
				s.set_state(Skater.State.SKATE)
		Skater.State.STICK:
			if s.state_t >= STICK_TIME:
				if not s.hit_any:
					s.stun = CHECK_MISS
				s.set_state(Skater.State.SKATE)
		Skater.State.DOWN:
			if s.state_t >= s.hold_t:
				s.set_state(Skater.State.GETUP)
		Skater.State.GETUP:
			if s.state_t >= GETUP_TIME:
				# (#455: one who was down when his side scored finishes his fall and gets up first, then joins the cheer)
				s.set_state(Skater.State.CELEBRATE if phase == Phase.GOAL and s.team == _cheering else Skater.State.SKATE)
		Skater.State.BLOCK_UP:
			if s.state_t >= BLOCK_RISE - 0.0001:
				s.set_state(Skater.State.SKATE)
		Skater.State.SWING:
			if s.state_t >= SWING_TIME - 0.0001:
				s.set_state(Skater.State.SKATE)
		Skater.State.SMITE:
			if s.state_t >= SMITE_WINDUP - 0.0001 and not s.hit_any:
				s.hit_any = true
				if phase == Phase.PLAY:
					_smite_strike(s)
			if s.state_t >= SMITE_TIME - 0.0001:
				s.set_state(Skater.State.SKATE)
		Skater.State.ROOTS:
			if s.state_t >= ROOTS_HIT - 0.0001 and not s.hit_any:
				_roots_burst(s)
			if s.state_t >= ROOTS_TIME - 0.0001:
				s.set_state(Skater.State.SKATE)
		Skater.State.BOW:
			if s.arrow_t < 0.0 and s.state_t >= BOW_LOOSE - 0.0001 and phase == Phase.PLAY:
				_loose(s)
			if s.state_t >= BOW_TIME - 0.0001:
				s.set_state(Skater.State.SKATE)
		Skater.State.THROW:
			if s.bomb_t < 0.0 and s.smoke_t < 0.0 and s.state_t >= SMOKE_THROW - 0.0001 and not s.hit_any:
				s.hit_any = true
				if phase == Phase.PLAY:
					_bomb_away(s)
			if s.state_t >= SMOKE_TIME - 0.0001:
				s.set_state(Skater.State.SKATE)
		Skater.State.CAST:
			if s.state_t >= CAST_TIME - 0.0001:
				s.set_state(Skater.State.SKATE)
		Skater.State.FLURRY:
			if s.state_t >= FLURRY_TIME - 0.0001:
				s.set_state(Skater.State.SKATE)
		Skater.State.BLESS:
			if s.state_t >= BLESS_TIME - 0.0001:
				s.set_state(Skater.State.SKATE)
		Skater.State.HEADLESS:
			if s.state_t >= HEAD_TIME - 0.0001:
				_respawn(s)
		Skater.State.EXPLODED:
			if s.state_t >= BURST_TIME - 0.0001:
				_respawn(s)
		Skater.State.PINNED:
			if s.state_t >= s.hold_t - 0.0001:
				s.set_state(Skater.State.SKATE)


# --- Bodies --------------------------------------------------------------------------------------------------------

## Practice's bench (#268): where Game keeps the `k`th skater it holds out of a drill, off the ice behind the end
## boards at z sign `sz` (+-1), x apart so none stand on another: out of reach of every body, stick, arrow and crosshair.
static func bench_spot(k: int, sz: float) -> Vector3:
	return Vector3((float(k % 4) - 1.5) * 3.0, 0.0, signf(sz) * (Rink.HALF_L + 4.0 + float(k / 4) * 2.0))


# --- Fewer than three a side (#563) ---------------------------------------------------------------------------------

## Skater `id` leaves the match (`out`) or comes back into it, at any time: before the first faceoff or mid-play. Out: off
## the ice behind its own end boards (bench_spot); a puck it carried is left loose, going on with half its speed, and all it
## was holding up ends (_conc_broken), its smoke and its arrow too. Skater.out_of_play is true meanwhile, team_skaters
## leaves it out, and the match goes on with the rest: nothing moves it, touches it, aims at it or counts it. Its
## abilities' waits stand still. Back: in its place while a faceoff counts down, else at once by the boards at its
## own blue line (come_on_spot). A side whose centre leaves during a faceoff sends the next one to the dot. Not a goalie.
func sit_out(id: int, out: bool) -> void:
	if id < 0 or id >= skaters.size() or skaters[id].is_goalie() or skaters[id].sitting == out:
		return
	var s := skaters[id]
	if out:
		if puck.holder == id:
			_knock_loose(s, s.vel * 0.5)
		_conc_broken(s, id)
		_charge_lost(s)
		_off_ice(s)
	s.sitting = out
	s.set_state(Skater.State.SKATE)
	s.vel = Vector3.ZERO
	s.has_puck = false
	s.no_pick = 0.0
	s.facing = 0.0 if Rink.attack_sign(s.team) > 0.0 else PI
	s.pos = bench_spot(id % 3, -Rink.attack_sign(s.team)) if out else come_on_spot(s)
	events.append({"kind": "sit_out" if out else "come_on", "who": id, "pos": s.pos})
	if phase == Phase.FACEOFF and (not drop or int(draw_c[s.team]) in [-1, id]):
		var c := centre(s.team)
		draw_c[s.team] = c.id if c != null else -1
		draw_lock[s.team] = 0.0
		_side_up(s.team)


## Is skater `id` sitting the match out now (sit_out)?
func sits_out(id: int) -> bool:
	return id >= 0 and id < skaters.size() and skaters[id].sitting


## Nothing of `s`, or on it, stays behind as it sits out: its smoke, its arrow, and what others did to it.
func _off_ice(s: Skater) -> void:
	_swing_off(s)
	if s.shielded() or s.holy():
		_holy_over(s)
	if s.smoke_t >= 0.0:
		events.append({"kind": "smoke_end", "who": s.id, "pos": s.smoke_at})
	_arrow_gone(s, "")
	for f: StringName in [&"charge", &"charge_t", &"pass_t", &"pass_charge", &"slap_t", &"smoke_t", &"bomb_t", &"root_t", &"pull_t",
			&"burst_t", &"breath_t", &"holy_t", &"shift_t", &"conc_t", &"fake_t", &"sold_t", &"rb_t"]:
		s.set(f, -1.0)
	for f: StringName in [&"stun", &"wobble", &"reel", &"rooted", &"penguin_t", &"ward_t", &"chill_t", &"scorch_t", &"singe_t",
			&"chord_t", &"inspire", &"push", &"lean", &"hold_t", &"fooled"]:
		s.set(f, 0.0)
	s.one_timer = false
	s.slap_go = false
	s.trail.clear()
	s.trail_t.clear()
	_firm_age.erase(s.id)


## Where `s` comes back onto the ice (#563): just inside its own blue line, never offside, by the boards on the side away
## from the puck, or the first clear spot in from there.
func come_on_spot(s: Skater) -> Vector3:
	var z := -Rink.attack_sign(s.team) * (Rink.BLUE_Z + 1.0)
	var side := -1.0 if puck.pos.x >= 0.0 else 1.0
	var x := Rink.HALF_W - 1.5
	for k in 7:
		var p := Vector3(side * (x - RESPAWN_GAP * k), 0.0, z)
		if _respawn_clear(s, p):
			return p
	return Vector3(side * x, 0.0, z)


func _move_bodies(dt: float) -> void:
	for s in skaters:
		if benched.has(s.id) or s.sitting:
			s.vel = Vector3.ZERO
			continue      # practice's bench (#268), or sitting out (#563): off the ice, where it was put
		if not s.is_goalie():
			s.pos += s.vel * dt
		s.pos.y = 0.0
		var r := Rink.GOALIE_R if s.is_goalie() else Rink.SKATER_R
		var kept := Rink.keep_in(s.pos, r)
		if kept["hit"]:
			var n: Vector3 = kept["normal"]
			var into := s.vel.dot(n)
			if into < 0.0:
				s.vel -= n * into * 1.2
			s.pos = kept["pos"]
		if not s.is_goalie():
			for t in 2:
				_out_of_net(s, Rink.own_goal(t), r)


## The nets are solid to skaters.
func _out_of_net(s: Skater, goal: Vector3, r: float) -> void:
	var box := Rink.net_box(goal)
	var lo: Vector3 = box[0] - Vector3(r, 0.0, r)
	var hi: Vector3 = box[1] + Vector3(r, 0.0, r)
	if s.pos.x <= lo.x or s.pos.x >= hi.x or s.pos.z <= lo.z or s.pos.z >= hi.z:
		return
	var outs := [[s.pos.x - lo.x, Vector3(-1, 0, 0)], [hi.x - s.pos.x, Vector3(1, 0, 0)],
		[s.pos.z - lo.z, Vector3(0, 0, -1)], [hi.z - s.pos.z, Vector3(0, 0, 1)]]
	var best: Array = outs[0]
	for o in outs:
		if float(o[0]) < float(best[0]):
			best = o
	var n: Vector3 = best[1]
	s.pos += n * float(best[0])
	var into := s.vel.dot(n)
	if into < 0.0:
		s.vel -= n * into


## Bodies touching: a check landing, or a shove that keeps them apart.
func _contacts() -> void:
	var n_all := skaters.size()
	for i in n_all:
		var a := skaters[i]
		if a.out_of_play() or benched.has(a.id):
			continue      # out of play (#63, #75), or on practice's bench (#268): nothing bumps it
		for j in range(i + 1, n_all):
			var b := skaters[j]
			if b.out_of_play() or benched.has(b.id):
				continue
			var ra := Rink.GOALIE_R if a.is_goalie() else Rink.SKATER_R
			var rb := Rink.GOALIE_R if b.is_goalie() else Rink.SKATER_R
			var reach := 0.0
			if a.state == Skater.State.CHECK and Skater.weight_of(a.role) == "heavy" \
					or b.state == Skater.State.CHECK and Skater.weight_of(b.role) == "heavy":
				reach = HEAVY_REACH
			var d := b.pos - a.pos
			d.y = 0.0
			var dist := d.length()
			if dist >= ra + rb + reach or dist < 1e-4:
				continue
			var n := d / dist
			if a.team != b.team and not a.is_goalie() and not b.is_goalie():
				if a.state == Skater.State.CHECK and not a.hit_any:
					_hit(a, b, n, hit_closing(a, b, n))
					continue
				if b.state == Skater.State.CHECK and not b.hit_any:
					_hit(b, a, -n, hit_closing(b, a, -n))
					continue
			if dist >= ra + rb:
				continue
			# A shove: push apart by weight, and lose the closing speed (a little bounce).
			var wa := 50.0 if a.is_goalie() else a.weight()
			var wb := 50.0 if b.is_goalie() else b.weight()
			var over := ra + rb - dist
			# Holy light (#161): a Paladin filled with it doesn't give: the other skater takes the whole shove (not a goalie,
			# who stays where it is as ever; two in holy light shove as usual).
			if untouchable(a) != untouchable(b) and not a.is_goalie() and not b.is_goalie():
				var wall := a if untouchable(a) else b
				var o := b if untouchable(a) else a
				var out := n if o == b else -n
				o.pos += out * over
				var into := (wall.vel - o.vel).dot(out)
				if into > 0.0:
					o.vel += out * into * 1.15
				continue
			a.pos -= n * over * wb / (wa + wb)
			b.pos += n * over * wa / (wa + wb)
			var closing := (a.vel - b.vel).dot(n)
			if closing > 0.0:
				var imp := closing * 1.15 / (1.0 / wa + 1.0 / wb)
				if not a.is_goalie():
					a.vel -= n * imp / wa
				if not b.is_goalie():
					b.vel += n * imp / wb
			# The barbarian's rebuff (#168): a medium or light opponent touching him is knocked back from him.
			if rebuffs(a, b):
				_rebuff(a, b, n)
			elif rebuffs(b, a):
				_rebuff(b, a, -n)


## How fast a check closes on its target along `n` (from h to t), for the body check's score (#75): the checker's own
## speed in full; the target's going away from it in full, its coming at it only TARGET_SHARE (the checker's own speed
## matters most).
static func hit_closing(h: Skater, t: Skater, n: Vector3) -> float:
	var tv := t.vel.dot(n)
	return maxf(h.vel.dot(n) - (tv if tv > 0.0 else tv * TARGET_SHARE), 0.0)


## A landed check's score (#75): its closing speed times the size factor, (checker's weight / target's)^0.75.
static func hit_score(h: Skater, t: Skater, closing: float) -> float:
	return maxf(closing, 0.0) * pow(h.weight() / t.weight(), 0.75)


## How near a check of `score` that floors its target was to killing him: 0 at KNOCKDOWN, 1 at EXPLODE_AT (#445).
static func near_kill(score: float) -> float:
	return clampf((score - KNOCKDOWN) / (EXPLODE_AT - KNOCKDOWN), 0.0, 1.0)


## How hard `h`'s check of `score` throws a skater it floors (Skater.hit_force): near_kill, harder off a Barbarian (YEET).
static func throw_force(h: Skater, score: float) -> float:
	return minf(near_kill(score) * float(YEET.get(h.role, 1.0)), 1.0)


## The body check's outcome (Hit) for a score: nothing, a stumble, a knock-back, a knockdown or an explode. The hard cap
## (#75, "a light can never explode a heavy"): a checker smaller than its target (Skater.size) never explodes it.
static func hit_tier(h: Skater, t: Skater, score: float) -> int:
	var tier := Hit.NOTHING
	if score >= EXPLODE_AT:
		tier = Hit.EXPLODE
	elif score >= KNOCKDOWN:
		tier = Hit.DOWN
	elif score >= BACK_AT:
		tier = Hit.BACK
	elif score >= STUMBLE_AT:
		tier = Hit.STUMBLE
	if tier == Hit.EXPLODE and h.size() < t.size():
		tier = Hit.DOWN
	return tier


## A check lands (#75): `h` hits `t` along `n` (from h to t), closing at `closing` m/s (hit_closing). By hit_tier: it
## bounces off; the target stumbles (slowed, staggered, keeps the puck); is knocked back (pushed away, staggered, the
## puck jarred loose); is knocked down (the puck jarred loose); or explodes (_explode). Into the boards a stumble, knock-back or
## knockdown pins instead (#76, _pin).
func _hit(h: Skater, t: Skater, n: Vector3, closing: float) -> void:
	h.hit_any = true
	if t.state == Skater.State.DOWN or t.state == Skater.State.PINNED or t.out_of_play():
		return
	var score := hit_score(h, t, closing)
	var tier := hit_tier(h, t, score)
	if untouchable(t):
		_holy_check(h, t, n, score, closing)
		return
	if steadfast(t) and tier >= Hit.STUMBLE and pins(t, n):
		_brace(h, t, n, score, closing)
		return
	var pin := pin_time(score) if tier >= Hit.STUMBLE and tier <= Hit.DOWN and pins(t, n) else 0.0
	var ev := {"kind": "check", "who": h.id, "target": t.id, "force": score, "down": tier >= Hit.DOWN and pin <= 0.0,
			"tier": HIT_NAMES[tier] if pin <= 0.0 else "pin", "closing": closing, "by": "body"}
	events.append(ev)
	stats["checks"][h.team] += 1
	if pin > 0.0:
		ev["pin"] = pin
		ev["would"] = HIT_NAMES[tier]   # (what it would have been in open ice)
		stats["pins"][h.team] += 1
		_pin(h, t, n, pin, ev)
		return
	stats[HIT_STATS[tier]][h.team] += 1
	var had := t.has_puck
	match tier:
		Hit.NOTHING:
			# It bounces off: the checker comes away, the target hardly moves.
			h.vel = h.vel * 0.3 - n * minf(closing * 0.2, 2.0)
			t.vel += n * score * 0.1
			if t.wobble < JOLT:
				t.rock(n, JOLT, JOLT_WOBBLE)
		Hit.STUMBLE:
			h.vel *= SPENT
			t.vel += n * score * 0.3
			t.stun = maxf(t.stun, STUMBLE_TIME)
			_reel(t, n, STUMBLE_WOBBLE)
		Hit.BACK:
			h.vel *= SPENT
			t.vel = t.vel * 0.4 + n * minf(score * 0.5, 9.0)
			t.stun = maxf(t.stun, KNOCKBACK_TIME)
			_reel(t, n, KNOCKBACK_WOBBLE)
			if had:
				_knock_loose(t, t.vel * 0.5 + n * 3.0)
				ev["loose"] = true          # jarred loose (#54): the puck is anyone's
				events.append({"kind": "steal", "who": h.id, "from": t.id, "by": "hit"})
				stats["steals"][h.team] += 1
				stats["jarred"][h.team] += 1
		Hit.DOWN:
			h.vel *= 0.55
			if had:
				_knock_loose(t, t.vel * 0.6 + n * 3.0)
				ev["loose"] = true
				stats["jarred"][h.team] += 1
			t.vel = t.vel * 0.3 + n * minf(score * 0.55, 12.0)
			_floor(t, n, DOWN_TIME + minf(score * 0.02, 0.5), h.id, throw_force(h, score))
			ev["throw"] = t.hit_force           # #445: how hard he goes down, and s in the air (0: he drops there)
			ev["air"] = t.air_time()
		Hit.EXPLODE:
			h.vel *= 0.5
			if had:
				ev["loose"] = true
				stats["jarred"][h.team] += 1
			_explode(h, t, n)


## `t` is staggered along `n` by a body check, on its feet (#505): nothing but skating for REEL s, what it was winding up
## lost, and a shot's follow-through, a deke or a stick check cut short.
func _reel(t: Skater, n: Vector3, amp: float) -> void:
	var weight := Skater.weight_of(t.role)
	t.reel = float(REEL[weight])
	t.rock(n, t.reel + REEL_OVER, amp * (REEL_HEAVY if weight == "heavy" else 1.0))
	t.charge_t = -1.0
	t.charge = -1.0
	t.faked = false
	t.slap_t = -1.0
	t.slap_go = false
	t.pass_t = -1.0
	t.pass_charge = -1.0
	t.one_timer = false
	t.wind_t = -1.0
	t.swing_t = -1.0
	t.whiff = 0.0
	t.catch_t = -1.0
	t.rb_t = -1.0
	if t.state in [Skater.State.SHOOT, Skater.State.DEKE, Skater.State.STICK]:
		t.set_state(Skater.State.SKATE)


## Whether a check on `t` along `n` drives it into the boards (#76): its middle within PIN_NEAR of them and `n` within
## 60 degrees (PIN_DOT) of straight into them.
static func pins(t: Skater, n: Vector3) -> bool:
	if Rink.board_sd(t.pos) < -PIN_NEAR:
		return false
	return Vector3(n.x, 0.0, n.z).normalized().dot(-Rink.board_normal(t.pos)) >= PIN_DOT


## How long a check of `score` pins its target to the boards (#76), 0 for no pin.
static func pin_time(score: float) -> float:
	var p := minf((score - PIN_FROM) * PIN_PER, PIN_MAX)
	return p if p >= PIN_MIN else 0.0


## `h` pins `t` to the boards for `secs` (#76): t is carried into them, faces them and is held there (PINNED); a puck on
## its stick squirts away along the boards, the way the hit was going along them (or t was), and is anyone's; the
## checker bounces off, free. A `pin` event for the views and sounds.
func _pin(h: Skater, t: Skater, n: Vector3, secs: float, ev: Dictionary) -> void:
	var inward := Rink.board_normal(t.pos)
	var along := Vector3(-inward.z, 0.0, inward.x)
	var way := n.dot(along)
	if absf(way) < 0.05:
		way = t.vel.dot(along)
	if absf(way) < 0.05:
		way = -t.pos.dot(along)      # (straight in, standing: toward the middle of that board)
	along *= 1.0 if way >= 0.0 else -1.0
	var had := t.has_puck
	if had:
		_knock_loose(t, along * PIN_SQUIRT + inward * 0.6)
		t.no_pick = secs + 0.2
		h.no_pick = maxf(h.no_pick, PIN_HANDS)
		ev["loose"] = true
		stats["jarred"][h.team] += 1
	h.vel = h.vel * 0.35 + inward * 1.0
	t.vel = -inward * PIN_PUSH
	t.facing = atan2(-inward.x, -inward.z)
	t.set_state(Skater.State.PINNED)
	t.hold_t = secs
	t.charge_t = -1.0
	t.charge = -1.0
	t.one_timer = false
	t.pass_t = -1.0
	t.wobble = 0.0
	t.reel = 0.0
	t.down_dir = -inward
	events.append({"kind": "pin", "who": h.id, "target": t.id, "pos": t.pos, "normal": inward, "time": secs,
			"puck": had})


func _knock_loose(c: Skater, v: Vector3) -> void:
	c.has_puck = false
	c.no_pick = 0.5
	puck.holder = -1
	puck.pos = blade_spot(c)
	puck.vel = Vector3(v.x, 0.0, v.z)
	puck.flight_t = 0.0
	puck.shot_by = -1


# --- The puck --------------------------------------------------------------------------------------------------------

## Starts a deke toward `side` (+1 the skater's right, -1 its left); Match ends it after DEKE_TIME. Static so
## tools/skate_check.gd can measure it (#42).
static func start_deke(s: Skater, side: float) -> void:
	s.deke_dir = side
	var v := Vector2(s.vel.x, s.vel.z).length()
	var head := Vector3(s.vel.x, 0.0, s.vel.z) / v if v > 0.5 else s.forward()
	var lat := s.right() * side
	lat -= head * lat.dot(head)
	lat = lat.normalized() if lat.length() > 0.1 else s.right() * side
	s.deke_head = head
	s.vel = (head * cos(DEKE_ANGLE) + lat * sin(DEKE_ANGLE)) * maxf(v * DEKE_PUSH, DEKE_SPEED)
	s.set_state(Skater.State.DEKE)      # the hand stays (#44): the puck goes across on the blade and back (Skater.blade)
	s.cooldown = DEKE_COOLDOWN


## Where the puck sits on `s`'s stick, kept off the boards (a skater along the boards with its stick side to them).
func blade_spot(s: Skater) -> Vector3:
	var p := s.blade()
	var kept := Rink.keep_in(p, Rink.PUCK_R + 0.02)
	return kept["pos"]


## Practice (#85, the owner: "in practice tool, pressing select brings the puck back to you"): Back on the pad, G on
## the keyboard (Intent.fetch; Match.step does it only in practice) puts the puck on `s`'s stick wherever it is: out of
## a goalie's glove, off another stick, out of the net. Play goes on from a faceoff, a whistle or a goal too. Not for a
## goalie or a skater out of play (headless, #63, or burst, #75). The "fetch" event; returns whether it did.
func fetch_puck(s: Skater) -> bool:
	if s.is_goalie() or s.out_of_play():
		return false
	if puck.holder >= 0 and puck.holder != s.id:
		var h := skaters[puck.holder]
		h.has_puck = false
		if h.is_goalie():
			h.hold_t = 0.0
	_end_shot("other")
	if phase != Phase.PLAY:
		phase = Phase.PLAY
		phase_t = 0.0
		for o in skaters:
			if o.state == Skater.State.CELEBRATE:
				o.set_state(Skater.State.SKATE)
	puck = Puck.new()
	give_puck(s)
	puck.pos = blade_spot(s)
	events.append({"kind": "fetch", "who": s.id})
	return true


func give_puck(s: Skater) -> void:
	_shot_touch(s, true)
	if drop_by >= 0:                 # a dropped puck picked up (#298): give and go, the dropper may take it again
		skaters[drop_by].no_pick = minf(skaters[drop_by].no_pick, 0.3)
		drop_by = -1
	puck.holder = s.id
	puck.vel = Vector3.ZERO
	puck.shot_by = -1
	puck.through = -1
	puck.last_touch = s.id
	puck.last_team = s.team
	s.has_puck = true
	s.gloved = false                 # (a goalie's catch or cover says so after: #525)
	if not s.is_goalie():
		_last_by_team[s.team] = s.id


func _puck(dt: float) -> void:
	if puck.holder >= 0:
		_guide_end()      # on a stick (or in a glove): the Cleric's magic is over (#175)
		var h := skaters[puck.holder]
		puck.pos = blade_spot(h)
		puck.vel = h.vel
		puck.spin = 0.0
		return
	if phase == Phase.FACEOFF:
		return
	# The Sorcerer's freeze (#159): frozen, nothing moves it and nobody takes it; it thaws where it is ("thaw").
	if puck.frozen > 0.0:
		puck.vel = Vector3.ZERO
		puck.spin = 0.0
		puck.frozen = maxf(puck.frozen - dt, 0.0)
		if puck.frozen <= 0.0:
			_thaw()
		return
	# The Cleric's guided shot (#175): the magic steers it this tick, unless something has touched it since.
	if puck.guide_t >= 0.0:
		if puck.shot_by < 0 or puck.shot_by != puck.guide_by or absf(puck.flight_t - puck.guide_t) > 0.0001 \
				or puck.guide_t >= GUIDE_MAX:
			_guide_end()
		else:
			puck.guide_t += dt
			puck.steer(dt)
	var dist := puck.vel.length() * dt
	var n := maxi(1, ceili(dist / Puck.SUBSTEP))
	var h2 := dt / float(n)
	puck.fly(dt)
	for k in n:
		var ev: Array = []
		puck.sub_step(h2, ev)
		for e in ev:
			events.append(e)
			if puck.guide_t >= 0.0 and (e["kind"] == "post" or e["kind"] == "boards" or e["kind"] == "goal_line"):
				_guide_end()
			if e["kind"] == "goal_line":
				_goal(int(e["team_net"]))
			elif e["kind"] == "post":
				stats["posts"][maxi(puck.last_team, 0)] += 1
		if puck.in_goal >= 0 or phase != Phase.PLAY:
			continue
		if Kits.puck_sub(self) or _saves() or _kneel_blocks() or _tips() or _pickups() or _body_hits():
			return


## The frozen puck thaws where it is (#159), loose and still, for anyone: its time is up, or she went down (#301).
func _thaw() -> void:
	puck.frozen = 0.0
	puck.frozen_by = -1
	events.append({"kind": "thaw", "pos": puck.pos})


## A goalie in the puck's way stops it.
func _saves() -> bool:
	for t in 2:
		var g := goalie(t)
		var hit := Goalie.covers(g, puck)
		if hit.is_empty():
			continue
		# Only a puck coming at it (or one lying in its box) is its to stop.
		var toward := puck.vel.dot(-g.forward())
		if toward < -0.5 and puck.vel.length() > 3.0:
			continue
		if puck.shot_by >= 0:
			stats["saves"][t] += 1
		puck.blast = -1            # (#160: a goalie saves a blast shot as any; it's spent on him)
		_shot_touch(g, false)
		if Kits.on_save(self, g, hit):   # (#386: the Dragon-Knight's fire puck)
			return true
		Goalie.save(self, g, hit)
		return true
	return false


## A skater down on one knee (#154, BLOCK, from BLOCK_DOWN s in) stops a loose puck that comes into the span its body
## and the stick laid across the ice cover: BLOCK_HALF either side of its middle, BLOCK_FRONT ahead to BLOCK_BACK behind,
## and his body itself all round (#507), up to BLOCK_HIGH (a higher puck: _body_hits). Slower than BLOCK_KEEP it's taken (and the blocker gets up with it);
## faster it bounces off the face it came in on (his front, his back, or his side when he's side-on to it, #507),
## BLOCK_DEAD of its speed, and the blocker can't take it for BLOCK_NO_PICK. A shot
## of the other team counts as blocked (stats blocks, kneel_blocks; the shot's end "block"). This span is all a kneeling
## skater reaches (_pickups leaves it out); standing, its blade and body reach in _pickups are. A blast shot (#160) of
## the other team bursts or floors the blocker instead and flies on (#400: it bounced off him as a plain shot).
func _kneel_blocks() -> bool:
	if puck.pos.y > BLOCK_HIGH:
		return false
	for s in skaters:
		if s.state != Skater.State.BLOCK or s.state_t < BLOCK_DOWN - 0.0001 or Kits.cant_take(self, s):
			continue
		var d := Vector3(puck.pos.x - s.pos.x, 0.0, puck.pos.z - s.pos.z)
		var f := s.forward()
		var along := d.dot(f)
		if (along > BLOCK_FRONT or along < -BLOCK_BACK or absf(d.dot(s.right())) > BLOCK_HALF) \
				and d.length() > Rink.SKATER_R + Rink.PUCK_R:   # (his body itself, whichever way he faces: #507)
			continue
		if _blast_meets(s):
			return false                              # #400: a blast shot bursts a kneeling blocker too, and flies on
		var rel := puck.vel - s.vel
		var n := f if along >= 0.0 else -f          # the face it comes in on: the front, or the back
		var into := Vector3(rel.x, 0.0, rel.z).dot(n)
		var was_shot := puck.shot_by >= 0 and puck.last_team != s.team
		if rel.length() < BLOCK_KEEP:
			if s.no_pick > 0.0:
				continue
			if was_shot:
				stats["kneel_blocks"][s.team] += 1
			give_puck(s)
			events.append({"kind": "receive", "who": s.id})
			return true
		if into >= 0.0:
			if rel.x * d.x + rel.z * d.z >= 0.0:
				continue                              # going away already (its own rebound)
			# #507: coming at him from his side (he's side-on to the shot; it went straight through him): off that side.
			n = s.right() * signf(d.dot(s.right()))
		var flat := Vector3(puck.vel.x, 0.0, puck.vel.z)
		var out := (flat - n * flat.dot(n) * 2.0) * BLOCK_DEAD    # turned back off the face it hit, deadened
		puck.vel = Vector3(out.x, minf(puck.vel.y, 0.0) * 0.3, out.z)
		puck.flight_t = 0.0
		if was_shot:
			stats["blocks"][s.team] += 1
			stats["kneel_blocks"][s.team] += 1
		_shot_touch(s, false)
		puck.shot_by = -1
		puck.last_touch = s.id
		puck.last_team = s.team
		s.no_pick = BLOCK_NO_PICK
		events.append({"kind": "block", "who": s.id, "pos": puck.pos, "kneel": true})
		return true
	return false


## The nearest free skater to a loose puck takes it, unless it's coming too hard (then it bounces off them).
func _pickups() -> bool:
	if puck.pos.y > PICK_HIGH:
		_blast_high()
		return false
	var best: Skater = null
	var best_d := INF
	for s in skaters:
		if s.is_goalie() or s.no_pick > 0.0 or Kits.cant_take(self, s):
			continue
		if not (s.can_act() or s.state == Skater.State.CHECK or s.swing_t >= 0.0):
			continue                                  # (swinging at it, #348; down on a knee, #154: _kneel_blocks is its reach)
		var db := Vector3(puck.pos.x - s.blade().x, 0.0, puck.pos.z - s.blade().z).length()
		var dbody := Vector3(puck.pos.x - s.pos.x, 0.0, puck.pos.z - s.pos.z).length()
		var d := minf(db, dbody + 0.1)
		if (db < PICK_BLADE or dbody < PICK_BODY) and d < best_d:
			best_d = d
			best = s
	if best == null:
		return false
	# The barbarian's blast shot (#160): the first opponent in its way is blasted, and it flies on.
	# A Paladin in holy light shrugs it off (#177): not burst or floored; the blast is spent on him and the puck comes on
	# to him as any shot does (taken or bounced off, below).
	if _blast_meets(best):
		return false
	var rel := (puck.vel - best.vel).length()
	if rel > RECEIVE_MAX:
		# Too hot to handle: it bounces off them.
		var away := Vector3(puck.pos.x - best.pos.x, 0.0, puck.pos.z - best.pos.z).normalized()
		var into := puck.vel.dot(away)
		if into < 0.0:
			puck.vel = (puck.vel - away * into * 1.4) * 0.45
			puck.flight_t = 0.0
			if puck.shot_by >= 0 and puck.last_team != best.team:
				stats["blocks"][best.team] += 1
			_shot_touch(best, false)
			puck.shot_by = -1
			puck.last_touch = best.id
			puck.last_team = best.team
			events.append({"kind": "block", "who": best.id, "pos": puck.pos})
		return false
	var it: Intent = _its[best.id] if best.id < _its.size() and _its[best.id] != null else null
	var was_pass := puck.last_team == best.team and puck.last_touch != best.id and puck.last_touch != dead_by
	give_puck(best)
	events.append({"kind": "receive", "who": best.id})
	if was_pass:
		stats["received"][best.team] += 1
	if it == null or phase != Phase.PLAY:
		return true
	if best.swing_t >= 0.0:
		_swing_hit(best, it, -best.swing_t, best.swing_w)      # #348: a bot's swing meets it
	elif it.aim != Vector3.ZERO:
		if best.one_timer:                       # #375: a person's LT held: it goes at once, as a perfect let-go would
			best.swing_d = Vector2(puck.pos.x - best.blade().x, puck.pos.z - best.blade().z).length()
			_swing_hit(best, it, 0.0, swing_window(best, rel))
		elif it.lag > 0.0:
			best.catch_t = 0.0                   # (online: LT may still be on its way to the host)
			best.catch_v = rel
	elif best.one_timer:
		best.catch_t = 0.0 if best.wind_t >= SWING_HOLD - 0.0001 else -1.0   # taken with the stick back: let go now, late
		best.catch_v = rel
		best.charge_t = 0.0                      # ... else the hold is an ordinary shot's, from here
	return true


## How tall skater `s` stands in the puck's way now (#338): 0 down on a knee (_kneel_blocks has it, and over that
## _body_hits looks at BLOCK_BODY_H), or out of play.
static func puck_body_h(s: Skater) -> float:
	if s.is_goalie() or s.out_of_play() or (s.state == Skater.State.BLOCK and s.state_t >= BLOCK_DOWN - 0.0001):
		return 0.0
	if s.state == Skater.State.DOWN:
		return BODY_DOWN_H
	if s.state == Skater.State.GETUP:
		return BODY_GETUP_H
	return body_h(s)


## A loose puck meets the body of a skater who can't take it (#338): one over PICK_HIGH (below it, on their feet, _pickups
## has it; on one knee, one over BLOCK_HIGH up to BLOCK_BODY_H, #507), or a fast low one at a skater down, stumbling, pinned
## or barred from it. It glances off, either team's: BODY_BOUNCE
## of the speed into the body back, BODY_SLIDE of the rest. Anyone's loose puck then; whoever shot it still gets a goal
## off a body. A blast shot (#160) has burst or floored the first opponent before this (_blast_high), or bursts or floors
## this one (#400: a skater going down to block, stumbling or down met it as a plain shot). Never ends the tick.
func _body_hits() -> bool:
	if puck.holder >= 0 or puck.in_goal >= 0:
		return false
	for s in skaters:
		var h := puck_body_h(s)
		if s.state == Skater.State.BLOCK and s.state_t >= BLOCK_DOWN - 0.0001 and puck.pos.y > BLOCK_HIGH:
			h = BLOCK_BODY_H[clampi(s.size(), 0, 2)]
		if puck.pos.y > h or (puck.last_touch == s.id and puck.flight_t < BODY_OWN) or Kits.cant_take(self, s):
			continue
		var n := Vector3(puck.pos.x - s.pos.x, 0.0, puck.pos.z - s.pos.z)
		if n.length() > Rink.SKATER_R + Rink.PUCK_R or n.length() < 1e-4:
			continue
		n = n.normalized()
		var rel := Vector3(puck.vel.x - s.vel.x, 0.0, puck.vel.z - s.vel.z)
		var into := rel.dot(n)
		if into >= 0.0 or (puck.pos.y <= PICK_HIGH and rel.length() < BODY_LOW):
			continue
		if puck.through == s.id:
			continue                              # (a blast shot's: just burst or floored by it)
		if _blast_meets(s):
			continue                              # #400: one going down on a knee, stumbling or down: blasted, it flies on
		var was_shot := puck.shot_by >= 0 and puck.last_team != s.team
		var out := s.vel + (rel - n * into) * BODY_SLIDE - n * into * BODY_BOUNCE
		puck.vel = Vector3(out.x, puck.vel.y * BODY_SLIDE, out.z)
		puck.flight_t = 0.0
		puck.blast = -1
		if was_shot:
			stats["blocks"][s.team] += 1
			stats["body_blocks"][s.team] += 1
		stats["body_hits"][s.team] += 1
		_shot_touch(s, false)
		puck.shot_by = -1
		events.append({"kind": "block", "who": s.id, "pos": puck.pos, "body": true})
		return false
	return false


# --- Phases ----------------------------------------------------------------------------------------------------------

func _goal(team_net: int) -> void:
	if phase != Phase.PLAY:
		return
	var scoring := 1 - team_net
	if offside and not practice and delayed[scoring]:
		_call("offside", scoring, offside_dot(scoring, puck.pos.x))   # in under a delayed offside: no goal (#107)
		return
	_end_shot("goal" if not _shot.is_empty() and int(_shot["team"]) == scoring else "other")
	score[scoring] += 1
	stats["goals"][scoring] += 1
	# The scorer: the scoring team's last skater on it, unless a defending skater put it in (an own goal).
	_cheering = scoring
	last_scorer = _last_by_team[scoring]
	if puck.last_touch >= 0 and skaters[puck.last_touch].team != scoring and not skaters[puck.last_touch].is_goalie():
		last_scorer = -1
	if sits_out(last_scorer):
		last_scorer = -1          # (#563: he shot it and has left since: nobody to cheer or to show)
	phase = Phase.GOAL
	phase_t = 0.0
	if last_scorer >= 0 and not practice:
		goals_by[last_scorer] = int(goals_by.get(last_scorer, 0)) + 1
	events.append({"kind": "goal", "team": scoring, "who": last_scorer, "n": int(goals_by.get(last_scorer, 0))})
	for s in skaters:
		var floored := s.state == Skater.State.DOWN or s.state == Skater.State.GETUP
		if s.team == scoring and not s.is_goalie() and not s.out_of_play() and (s.id == last_scorer or not floored):
			s.set_state(Skater.State.CELEBRATE)
		s.charge_t = -1.0
	# The scorer's own celebration (#433): the belly slide on the match's odd goals (the first one too), the knee on the
	# even ones; his teammates keep the team's cheer. Not in practice: the drills go on where he is.
	if last_scorer >= 0 and not practice and skaters[last_scorer].state == Skater.State.CELEBRATE:
		skaters[last_scorer].cheer = Skater.CHEER_SLIDE if (score[0] + score[1]) % 2 == 1 else Skater.CHEER_KNEE


## A goalie caught or covered the puck (Goalie.save, Goalie._cover): the whistle. Play stops; the faceoff will be at the
## end-zone dot in its zone on the side of the net where the puck was frozen (#28).
func whistle(g: Skater, why: String) -> void:
	if phase != Phase.PLAY:
		return
	_end_shot("other")
	phase = Phase.WHISTLE
	phase_t = 0.0
	faceoff_pos = end_dot(g.team, puck.pos.x)
	events.append({"kind": "whistle", "who": g.id, "why": why, "pos": puck.pos, "dot": faceoff_pos})
	for s in skaters:
		s.charge_t = -1.0


## The end-zone faceoff dot in team `team`'s zone on the side `x` is on (right of centre on a tie).
static func end_dot(team: int, x: float) -> Vector3:
	var side := -1.0 if x < 0.0 else 1.0
	return Vector3(side * Rink.END_DOT.x, 0.0, signf(Rink.own_goal(team).z) * Rink.END_DOT.y)


# --- Icing and offside (#107) ---------------------------------------------------------------------------------------

## After each tick's puck: the pending icing and the offside lines, while play is on and a rule is.
func _rules() -> void:
	if practice or phase != Phase.PLAY or not (icing or offside):
		return
	if icing:
		_icing()
	if offside and phase == Phase.PLAY:
		_offside()


## Forgets what was pending (a faceoff's drop): the zones as the puck stands now, no icing, no delayed offside.
func _rules_reset() -> void:
	_ice = {}
	for t in 2:
		_in_zone[t] = puck_in_zone(t)
		delayed[t] = false
		_delay_touch[t] = -1


func _icing() -> void:
	if _ice.is_empty():
		return
	var t := int(_ice["team"])
	if puck.holder >= 0 or puck.last_touch != int(_ice["who"]) or puck.in_goal >= 0:
		_ice = {}   # touched on the way (or in the net): no icing
		return
	if puck.pos.z * Rink.attack_sign(t) > Rink.GOAL_Z + Rink.PUCK_R:
		var x := float(_ice["x"])
		_call("icing", t, end_dot(t, x))


func _offside() -> void:
	for t in 2:
		var inside := puck_in_zone(t)
		var was: bool = _in_zone[t]
		_in_zone[t] = inside
		if inside and not was:
			var by: int = skaters[puck.holder].team if puck.holder >= 0 else puck.last_team
			if by == t and not offside_skaters(t).is_empty():
				if puck.holder >= 0:
					_call("offside", t, offside_dot(t, puck.pos.x))   # carried in: at once
					return
				delayed[t] = true
				_delay_touch[t] = puck.last_touch
				stats["offsides_delayed"][t] += 1
				events.append({"kind": "offside_delayed", "team": t, "pos": puck.pos})
		elif was and not inside and delayed[t]:
			delayed[t] = false   # out of the zone: waved off
		if not delayed[t]:
			continue
		var touched: bool = (puck.holder >= 0 and skaters[puck.holder].team == t) \
				or (puck.last_touch != _delay_touch[t] and puck.last_team == t)
		if touched:
			_call("offside", t, offside_dot(t, puck.pos.x))
			return
		_delay_touch[t] = puck.last_touch   # (a defender's touch keeps it delayed)
		if offside_skaters(t).is_empty():
			delayed[t] = false   # everyone tagged up
			stats["tag_ups"][t] += 1
			events.append({"kind": "onside", "team": t})


## Is the puck in team t's attacking zone (past the far edge of the blue line it attacks)?
func puck_in_zone(t: int) -> bool:
	return puck.pos.z * Rink.attack_sign(t) > Rink.BLUE_Z + BLUE_HALF


## Is skater s over the blue line it attacks (both skates: its middle OFFSIDE_IN past the line's far edge)?
static func over_line(s: Skater) -> bool:
	return s.pos.z * Rink.attack_sign(s.team) > Rink.BLUE_Z + BLUE_HALF + OFFSIDE_IN


## Team t's skaters over its attacking blue line, the puck's carrier left out (and anyone out of play).
func offside_skaters(t: int) -> Array[Skater]:
	var out: Array[Skater] = []
	for s in team_skaters(t):
		if s.id != puck.holder and not s.out_of_play() and over_line(s):
			out.append(s)
	return out


## The faceoff after team t's offside: the neutral-zone dot outside the blue line it attacks, on the side x is on.
static func offside_dot(t: int, x: float) -> Vector3:
	var side := -1.0 if x < 0.0 else 1.0
	return Vector3(side * Rink.NEUTRAL_DOT.x, 0.0, Rink.attack_sign(t) * Rink.NEUTRAL_DOT.y)


## A rule's whistle (#107): play stops (WHISTLE, then the line-up at `dot`), a "whistle" event naming why and the
## offending team. A carrier drops the puck.
func _call(why: String, team: int, dot: Vector3) -> void:
	if phase != Phase.PLAY:
		return
	_end_shot("other")
	if puck.holder >= 0:
		var h := skaters[puck.holder]
		h.has_puck = false
		puck.holder = -1
		puck.vel = Vector3(h.vel.x, 0.0, h.vel.z) * 0.5
	phase = Phase.WHISTLE
	phase_t = 0.0
	faceoff_pos = dot
	stats["icings" if why == "icing" else "offsides"][team] += 1
	events.append({"kind": "whistle", "who": -1, "why": why, "team": team, "pos": puck.pos, "dot": dot})
	for s in skaters:
		s.charge_t = -1.0
	_ice = {}
	delayed = [false, false]


func _end() -> void:
	_end_shot("other")
	phase = Phase.OVER
	phase_t = 0.0
	var w := 0 if score[0] > score[1] else 1
	events.append({"kind": "over", "winner": w})


## The countdown's end: the puck is let go over the dot and the draw is on (#167); the phase stays FACEOFF until
## _draw decides it.
func _drop() -> void:
	drop = true
	puck = Puck.new()
	puck.pos = Vector3(faceoff_pos.x, DROP_H, faceoff_pos.z)
	puck.vel = Vector3(0.0, -1.0, 0.0)
	events.append({"kind": "faceoff", "pos": faceoff_pos, "centres": draw_c.duplicate()})


## A tick of the draw (#167, the header): the centres' taps (Intent.check), the falling puck and its landing (the
## signal), the winner, or after DRAW_WAIT s the old rule. Before the drop a tap is a jump too.
func _draw(dt: float) -> void:
	var landed := drop and draw_land_t >= 0.0
	if landed:
		draw_land_t += dt
	var tapped: Array[int] = []
	for t in 2:
		draw_lock[t] = maxf(float(draw_lock[t]) - dt, 0.0)
		var c := int(draw_c[t])
		if c < 0 or c >= _its.size() or _its[c] == null:
			continue
		_draw_stick(skaters[c], _its[c], dt)
		if not (_its[c] as Intent).check:
			continue
		if not landed or float(draw_lock[t]) > 0.0:
			draw_lock[t] = JUMP_LOCK
			draw_jumps[t] += 1
			stats["draw_jumps"][t] += 1
			events.append({"kind": "draw_jump", "who": c, "team": t, "early": not landed, "lock": JUMP_LOCK})
		else:
			tapped.append(t)
	if not tapped.is_empty():
		_draw_won(tapped[0] if tapped.size() == 1 else (0 if rng.randf() < 0.5 else 1), tapped.size() > 1)
		return
	if landed and (draw_land_t >= DRAW_WAIT - 0.0001 or practice):
		_draw_open()
		return
	if not drop:
		return
	var ev: Array = []
	puck.advance(dt, ev)                 # straight down onto the dot, a bounce or two; nobody can touch it yet
	if not landed and puck.pos.y <= puck.rest_y() + 0.001:
		draw_land_t = 0.0
		for t in 2:
			var c: Skater = skaters[int(draw_c[t])] if int(draw_c[t]) >= 0 else centre(t)
			draw_react[t] = bot_react(c.role if c != null else "medium", rng.randf())
			draw_roll[t] = rng.randf()
		events.append({"kind": "draw_go", "pos": faceoff_pos, "centres": draw_c.duplicate()})


## A bot centre's reaction (#167): `x` 0..1 through BOT_REACT, a light class a touch quicker, a heavy a touch slower.
static func bot_react(role: String, x: float) -> float:
	return lerpf(BOT_REACT.x, BOT_REACT.y, clampf(x, 0.0, 1.0)) + float(BOT_REACT_CLASS.get(Skater.weight_of(role), 0.0))


## A centre's left stick during the draw (#299): a firm push is remembered as a pass's is while A is held
## (_remember_stick), so letting go of the stick and tapping X together still counts as the push (stick_way).
func _draw_stick(s: Skater, it: Intent, dt: float) -> void:
	var ls := left_stick(it)
	if ls.length() >= STICK_FIRM:
		_firm_ls[s.id] = ls.normalized()
		_firm_age[s.id] = 0.0
	elif _firm_age.has(s.id):
		_firm_age[s.id] += dt


## Where the draw goes if centre `s` wins it with the stick pushed `want` on the ice (#299; ZERO: centred): {way, to}.
## way "keep": on its own stick (centred). "back": to the teammate nearest their own net (the defender). "left" /
## "right" (`s`'s own): to the teammate on that side. "forward": past the other centre, loose (to -1). Pure.
func draw_aim(s: Skater, want: Vector3) -> Dictionary:
	want.y = 0.0
	if want.length() < 0.001:
		return {"way": "keep", "to": -1}
	want = want.normalized()
	var ahead := want.dot(s.forward())
	if ahead >= DRAW_AHEAD:
		return {"way": "forward", "to": -1}
	var side := signf(want.dot(s.right()))
	var best: Skater = null
	var best_v := -INF
	for o in team_skaters(s.team):
		if o == s or o.out_of_play():
			continue
		var d := o.pos - s.pos
		var v := -d.dot(s.forward()) if ahead <= -DRAW_AHEAD else d.dot(s.right()) * side
		if v > best_v:
			best_v = v
			best = o
	if best == null:
		return {"way": "keep", "to": -1}
	return {"way": "back" if ahead <= -DRAW_AHEAD else ("right" if side > 0.0 else "left"), "to": best.id}


## Team t's centre won the draw (#167), play on: the puck where its left stick points (#299, draw_aim: a person's as a
## pass reads it, stick_way; a bot's is its move), on its own stick with it centred. `tie`: both tapped in the same tick
## (a coin toss decided it). A puck sent on is a pass (the "pass" event, `draw` true) to the teammate's blade, and no icing.
func _draw_won(t: int, tie: bool) -> void:
	var s := skaters[int(draw_c[t])]
	var it: Intent = _its[s.id]
	var want := stick_way(s, it) if it.aim != Vector3.ZERO else Vector3(it.move.x, 0.0, it.move.z)
	var aim := draw_aim(s, want)
	var react := draw_land_t
	_draw_over()
	puck = Puck.new()
	give_puck(s)
	puck.pos = blade_spot(s)
	stats["draws"][t] += 1
	events.append({"kind": "draw", "who": s.id, "team": t, "react": react, "how": "tie" if tie else "tap",
			"lost": int(draw_c[1 - t]), "jumps": draw_jumps.duplicate(), "pos": faceoff_pos,
			"way": aim["way"], "to": aim["to"]})
	if aim["way"] == "keep":
		events.append({"kind": "receive", "who": s.id, "draw": true})
		return
	var v := want.normalized() * DRAW_PUSH
	if int(aim["to"]) >= 0:
		var at := blade_spot(skaters[int(aim["to"])])
		v = release_velocity(s, Vector3(at.x, 0.0, at.z), DRAW_PASS)
	else:
		if int(draw_c[1 - t]) >= 0:
			var beaten := skaters[int(draw_c[1 - t])]
			beaten.no_pick = maxf(beaten.no_pick, DRAW_BEAT)
	_let_go(s, v, false, int(aim["to"]), false, v.length())
	draw_to = int(aim["to"])
	Riftweaver.straight(puck)   # #460: a draw won goes where he sends it, whoever stands over it
	events[-1]["draw"] = true
	_ice = {}


## Nobody tapped in DRAW_WAIT s (or practice, #167): the old rule, the puck loose on the dot, the first stick to it.
func _draw_open() -> void:
	_draw_over()
	puck.pos = Vector3(faceoff_pos.x, puck.rest_y(), faceoff_pos.z)
	puck.vel = Vector3.ZERO
	stats["draws_open"][0] += 1
	events.append({"kind": "draw", "who": -1, "team": -1, "react": -1.0, "how": "practice" if practice else "none",
			"lost": -1, "jumps": draw_jumps.duplicate(), "pos": faceoff_pos, "way": "", "to": -1})


## The draw is decided: play on.
func _draw_over() -> void:
	phase = Phase.PLAY
	phase_t = 0.0
	drop = false
	for c in draw_c:
		_firm_age.erase(int(c))    # (#299: the draw's stick never steers a pass after it)
	_rules_reset()


## Skaters (not goalies) of a team, those sitting out (#563) left out.
func team_skaters(t: int) -> Array[Skater]:
	var out: Array[Skater] = []
	for s in skaters:
		if s.team == t and not s.is_goalie() and not s.sitting:
			out.append(s)
	return out


func goalie(t: int) -> Skater:
	return skaters[6 + t]


## Who takes the faceoff for a team: its medium, else its light, else anyone; of those not sitting out (#563), null with
## all three out.
func centre(t: int) -> Skater:
	for r in ["medium", "light", "heavy"]:
		for s in team_skaters(t):
			if Skater.weight_of(s.role) == r:   # (#115: a Ranger is a medium)
				return s
	return null


## Everyone to their places for a faceoff at `spot` (on the ice): centre ice (Vector3.ZERO) or an end-zone dot.
func _line_up(spot := Vector3.ZERO) -> void:
	_end_shot("other")
	phase = Phase.FACEOFF
	phase_t = 0.0
	faceoff_t = FACEOFF_TIME
	faceoff_pos = Vector3(spot.x, 0.0, spot.z)
	drop = false
	draw_land_t = -1.0
	var cs := [centre(0), centre(1)]
	draw_c = [cs[0].id if cs[0] != null else -1, cs[1].id if cs[1] != null else -1]
	draw_lock = [0.0, 0.0]
	draw_jumps = [0, 0]
	draw_react = [-1.0, -1.0]
	draw_roll = [0.0, 0.0]
	draw_to = -1
	puck = Puck.new()
	puck.pos = Vector3(spot.x, DROP_H, spot.z)
	for s in skaters:
		s.pull_t = -1.0
		s.penguin_t = 0.0      # the Druid's penguin (ticket 164) is himself again for the faceoff, without a puff
		s.shift_t = -1.0
		s.holy_t = -1.0   # the holy light (#161) ends with the play
		s.bomb_t = -1.0   # the Rogue's bomb and cloud too (#174)
		s.smoke_t = -1.0
		s.shield_by = -1  # and the Cleric's shield (#175) with it
		s.burst_t = -1.0  # and the Monk's burst (#173)
		s.conc_t = -1.0
	for t in 2:
		var sg := Rink.attack_sign(t)
		_side_up(t)
		var g := goalie(t)
		g.pos = Rink.own_goal(t) + Vector3(0.0, 0.0, 0.6 * sg)
		g.vel = Vector3.ZERO
		g.facing = 0.0 if sg > 0.0 else PI
		g.has_puck = false
		g.save_move = Goalie.Move.NONE
		g.move_t = -1.0
		g.read_at = -1.0
		g.react_at = -1.0
		g.set_t = 0.0
		g.set_state(Skater.State.GOALIE)


## Team `t`'s skaters to their places at faceoff_pos. One winger alone (#563) stands in the back one's place, behind the draw.
func _side_up(t: int) -> void:
	var sg := Rink.attack_sign(t)
	var c := centre(t)
	var side := team_skaters(t)
	var k := 1 if side.size() == 2 else 0
	var spots := faceoff_spots(t, faceoff_pos)
	for s in side:
		var p: Vector3 = spots[0] if s == c else spots[1 + mini(k, 1)]
		if s != c:
			k += 1
		s.pos = p
		s.pos.z -= (s.carry_z() - 0.85) * sg      # (#511: a longer carry stands him back: his blade is where it was)
		s.vel = Vector3.ZERO
		s.facing = 0.0 if sg > 0.0 else PI
		s.has_puck = false
		s.set_state(Skater.State.SKATE)
		s.charge_t = -1.0
		s.pass_t = -1.0
		s.stamina = 1.0
		s.rooted = 0.0      # a faceoff frees anyone held by roots (#156)


## Where team `t` lines up for a faceoff at `spot`: [the centre, two wingers]. Each stands on its own side of the dot
## (toward its own net). Centre ice: the centre at the dot, one winger wide and one back. An end-zone dot (#28): a
## winger on the boards side of the circle for each team; the defending team's other winger in front of its net (the
## slot), the attacking team's back at the point (so a lost draw isn't a free rush the other way). The wingers' places
## grow with the rink (Rink.SCALE, #56); the centre's 1.45 m from the dot is the skaters' own size and doesn't.
static func faceoff_spots(t: int, spot: Vector3) -> Array:
	var sg := Rink.attack_sign(t)
	var k := Rink.SCALE
	if spot.is_zero_approx():
		return [Vector3(0.0, 0.0, -1.45 * sg), Vector3(-6.5 * sg, 0.0, -4.0 * sg) * k, Vector3(6.0 * sg, 0.0, -9.0 * sg) * k]
	var wall := signf(spot.x)                          # toward the near side boards
	var defending := signf(spot.z) == signf(Rink.own_goal(t).z)
	var own := -sg                                     # along z toward its own net
	var inside := Vector3(spot.x - wall * 4.5 * k, 0.0, spot.z + own * 2.6 * k) if defending \
			else Vector3(spot.x - wall * 5.0 * k, 0.0, spot.z + own * 8.0 * k)
	return [spot + Vector3(0.0, 0.0, own * 1.45), Vector3(spot.x + wall * 3.6 * k, 0.0, spot.z + own * 1.4), inside]
