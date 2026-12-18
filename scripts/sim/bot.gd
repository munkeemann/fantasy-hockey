class_name Bot
extends RefCounted
## Bots: an Intent for any skater from the match as it stands. Simple hockey sense:
## - with the puck: skate up the ice round the defenders, shoot from the slot at the side of the net the goalie leaves
##   open, pass (on A, #86: along the ice the way it chose, through the teammate's stick, led) when pressured, when a
##   teammate is clearly better placed, deke a defender in the way.
## - a teammate has it: get open (a wing spot and a back-door spot by the far post); a pass coming in the slot is
##   one-timed.
## - they have it: the nearest presses the carrier (a stick check aimed at his puck when it's in reach, #77; a body check
##   on LB when coming at him fast and it would knock the puck loose; #54, #75), the next stands in his shooting lane
##   (#209), the last marks the most dangerous opponent. Body checks go by the odds (#75, Match.hit_tier): a heavy
##   hunts lights (it presses a light carrier first and hits him from less speed), a light never hits a bigger skater coming at it head-on.
##   A carrier along the boards: a heavy comes at him from the ice side, and any bot checks him when it would pin him
##   there long enough (#76, PIN_WANT).
## - loose: the quickest to it on each team chases, the others take shape; a heavy body checks a light racing it
##   for the puck (#75).
## - a faceoff's draw (#167): a bot centre taps X (check) Match.draw_react s after the puck lands; the rest wait.
##   Its stick (Intent.move) says where it sends it (#299, draw_way, DRAW_WAYS): mostly back, a wing, forward at times.
## - the whistle (a goalie froze the puck): ease toward the faceoff dot; the line-up puts everyone in place.
## - icing and offside (#107, when Match has them on): without the puck a bot stays onside: while the puck is outside its
##   attacking zone it holds at the blue line, and in a delayed offside it skates back out to tag up and leaves the puck
##   (_onside). From its own half a bot doesn't pass to a teammate over the red line, a pass that ices if missed.
## - the barbarian's bat swing (#63): now and then, when an opponent who has the puck, or is right by it, will be in
##   reach in front of him as the stick comes round (_swing_at).
## - the Paladin's smite (#123, #155): when an opponent will be close enough to lose its head, or it will reach two or
##   more, or free a puck (an opponent in reach has it, or is nearest a loose one by him) (_smite_at), without the puck
##   (#161). With it, his holy light when an opponent closes in on him (_holy_at). A Paladin plays as any heavy otherwise
##   (Skater.weight_of).
## - the Druid's roots (#141, #156: a line the way it aims, without the puck): along a line that holds the puck carrier
##   in its own half, or an opponent a loose pass is about to reach (_roots_at). A Druid plays as any medium otherwise.
## - the Rogue (#174): a smoke bomb in front of the opposing net while a teammate carries the puck in the zone toward it
##   (_smoke_at); with the puck near the net and Y ready, now and then he takes it in behind the net and wraps it
##   round (#283, _wrap_at). His pickpocket is the sim's. A Rogue plays as any light otherwise.
## - a puck in a Rogue's smoke (#174) is hidden: bots see it where it was last seen (Match.seen_pos), unless it's on
##   their own stick (think).
## - the Cleric's shield (#175): on a teammate carrying the puck with an opponent closing in on him (_shield_at); with
##   the puck, now and then she arms her guided shot from range in front of the net and shoots it (_guided_at, #198). A Cleric
##   plays as any light otherwise. Near an opponent Cleric (her silence) a bot doesn't press Y at all.
## - the Monk (#173): the flurry on an opponent carrier whose puck is in the half circle in front of him (_flurry_at);
##   with the puck, the burst on a breakaway (_burst_at); his tips: with a teammate carrying the puck deep in the zone
##   he takes the spot in front of the net on the carrier's line, and while a teammate has the puck or shoots, near the
##   net, he aims (Intent.target) at the side the goalie leaves open (_tip_ready). A Monk plays as any medium otherwise.
## - the Sorcerer's mirrors (#163): carrying into a defender close ahead, now and then, the stick to a side at random
##   (_mirrors_at). Defending against a carrier with mirrors up, the presser chases the copy it guessed (_press_mirror).
## - the barbarian's blast (#160): with the puck in range and a defender in his lane, now and then he charges his shot
##   (Y with the puck), then shoots from the first good spot, through the traffic (_blast_at).
## - the Druid's penguin (ticket 164): with the puck, as he carries it over the offensive blue line (_penguin_at).
## - the Ranger's rocket (ticket 162, #198): with the puck far out (ROCKET_MIN to ROCKET_MAX, an angle and a lane) she
##   arms it now and then, and armed she shoots it from the first spot with a lane (_rocket_at). Defending a Ranger who
##   carries it out at range with her rocket ready or armed, the presser closes on her flat out (_ranger_threat).
## - the point man (#209): while the puck (ours or loose) is in or coming into the offensive zone, one bot stays near the
##   offensive blue line (point_man: the one nearest the point, a heavy only when there is no one else, #292, never the
##   carrier or a person), deeper
##   against a faster team (_fast); he takes loose pucks near him (keeping it in at the line), passes back to the point,
##   and shoots from there now and then with a lane (more with a teammate in front of the net). When they get the puck
##   outside our zone, our last man back plays goal side of the carrier (_safety) instead of pressing.
## - the heavies (#292: the Barbarian, the orc warlord, the Paladin, by Skater.weight_of): while their team attacks, one
##   stands in front of the net on the goalie's line to the puck (front_man, _net_front), one-times what comes to him and
##   shoots a rebound as he takes it (_rebound_ready); a body in reach gets the check rather than the poke when it would
##   knock the puck loose, and one without the puck, near it or a net, when it would floor, burst or pin him (_slam);
##   with the puck behind their goal line he passes out front or skates out round the post (_from_behind).
## - backwards skating (#216): the presser or the last man back, goal side in his own half of a carrier skating at him
##   no faster than he can skate backwards, backs off holding RB (Intent.backward), still facing him (_gap_back).
## - containing a carrier (#412): the presser of a carrier coming into our zone keeps a gap on his inside, between him and
##   our net, skating backwards where it can (_contain), and closes once he is at the boards, slows or nears the net.
## - dangles (#218), modestly: a carrier with an opponent's stick check coming at his puck now and then taps RB (one
##   tick): the toe drag or the puck across away from the checker, between the legs for a Rogue against a
##   check from ahead (_dangle_at); a heavy carrier with an opponent close holds RB for the shield while he stays close
##   (_shield_hold). A presser doesn't stick check a shielded puck from the blocked side (Match.shield_blocks).
## - the block (#154: A without the puck): a defender standing in the lane from an opponent carrier set to shoot to its
##   own net, not too close to him and not too far, drops to one knee facing him, and gets up once the shot is gone or
##   hasn't come (_block_at).
## - playing like people (#333): the wind-up, hands that miss, passes looked at, a moment before he takes in a puck changing
##   hands, falling for dekes, the levels and the class habits are BotMind's (bot_mind.gd); docs/BOTS.md says why.
## - zone play (#360): the mate a pass is for skates onto its line (_meet_pass); mates near their net wait turned to it,
##   holding the stick back only once a pass comes; inward feeds are priced by how far round they turn the goalie (_feed).

# Zone play (#360, builder A: offence). Claude's numbers, set on tools/zone_play.py (Expert v Hard) and selfplay.
const MEET_GAP := 4.0          # m: a moving pass of ours whose line passes his blade this close is his to meet ...
const MEET_SPEED := 4.0        # ... going at least this fast (m/s) ...
const MEET_LOOK := 0.4         # ... and he skates for where it will be this many seconds on at most (no stop, no sprint)
const FEED_NET := 11.0         # m: a feed goes to a mate this close to their net ...
const FEED_OUT := 1.0          # ... at least this far out from the goal line ...
const FEED_MIN := 4.7          # ... his blade this far from the carrier's at least (closer he can't have seen it long enough) ...
const FEED_MAX := 18.0         # ... and at most
const FEED_BODY := 1.1         # m: no defender's body this close to its way (but the last FEED_END of it, his marker's) ...
const FEED_END := 1.4
const FEED_FACED := BotMind.FACED   # s: ... and he has stood turned to their net this long (BotMind's faced) ...
const FEED_SEES := 1.45        # rad: ... and the passer this near his way to their net (BotMind.SEES is 1.75: turned to the net to shoot, he still sees where it came from)
const FEED_TURN := 0.6         # rad (35 degrees): the goalie must turn this far round from the carrier to him at least
const FEED_LOOK := 0.3         # s with the puck before he looks for one ...
const FEED_CHANCE := 0.25      # ... then this often a tick
const FEED_EYES := 0.3         # the receiver's one-timer eyes (1 - habit "eyes") times this on top: the Monk is fed first
const READY_NET := 11.0        # m: a mate this close to their net, ...
const READY_CARRIER := 18.0    # ... the carrier this close to him: he stands turned to the net, open to the puck (no stick back yet)
const READY_NEAR := 2.5        # m from his spot: he settles there (glides to a stand) instead of chasing it
const READY_LINE := 1.5        # m: a pass whose line passes his blade this close is coming to him: the stick goes back
const MOVE_NEAR := 5.5         # m from the net: closer, he shoots; from here to SHOOT_RANGE a set goalie is moved first ...
const HOLD_OPEN := 2.4         # ... with nobody of theirs this close ...
const HOLD_SET := 0.12         # ... the goalie set this long (s) and his level's react on top (Expert 0.3: a lower level sees it later) ...
const HOLD_T := 1.6            # ... and the puck had no longer than this (s, times his "hold" habit)
const HOLD_ACROSS := 4.0       # m: he carries it across to this far on the other side of the middle ...
const HOLD_DEEP := 1.5         # ... and this much deeper
const LINE_TURN := 1.5         # m inside their blue line: a mate meets a pass this far in, not out over the line
const PASS_NEAR := 3.0         # m: a mate nearer than this is no pass (was 4: the man in front was never fed)

# Defence against the rush (#360, builder B). Claude's numbers. At our blue line the presser steps up (_step_up): within
# STEP_IN m inside it, a carrier wide of the dots and STEP_GAP m or nearer is closed on and stick-checked. (The last man
# giving ground, _give_ground, came out again: measured against selfplay it let in more rush goals, not fewer.)
const STEP_IN := 4.0           # m inside our blue line
const STEP_GAP := 3.0          # m
# The backcheck (_backcheck): while the carrier is outside our zone coming at our net at BACK_COMING m/s or more, a
# defender who isn't pressing him or the last man and isn't goal side of the man he marks (BACK_AHEAD; the other
# attacker nearest our net) sprints (above BACK_STAMINA) to a spot BACK_GAP m goal side of that man (at most BACK_SHARE
# of his way to our net), on the inside, BACK_LEAD s ahead of him (less for a slower reader, by react).
const BACK_COMING := 3.0       # m/s
const BACK_AHEAD := 1.0        # m
const BACK_NEAR := 2.6         # m: closer, he plays him as before
const BACK_GAP := 4.0          # m
const BACK_SHARE := 0.4
const BACK_INSIDE := 0.25      # of the way from his x to the middle
const BACK_LEAD := 0.5         # s
const BACK_STAMINA := 0.1

const SHOOT_RANGE := 12.5
# Bot difficulty (#271, Sean: "Add a button to select bot difficulty where the hardest difficulty is their current
# accuracy and lower the accuracy of each difficulty by 5%. Make steps expert (current accuracy), hard, normal, and
# easy."). Accuracy is the share of the bots' shots on target (Match's on_target: it would go in with the goalie taken
# away). Below Expert every shot's target is moved off the spot the bot picked by a random angle, as seen from the
# puck (a normal spread, this many radians, across and up and down; Match.difficulty 1-4, so further out it misses by
# more). Tuned on selfplay, 20 games on seeds 100 and 200, so each level's on-target share is about 5 points under the
# one above. On top of a person's hands since #333 (BotMind.hands), which Expert has too; the rest of a level is the head
# (BotMind.LEVELS). Practice ignores both.
const AIM_ERROR := [0.0, 0.0083, 0.013, 0.0195]
const LEVEL_NAMES := ["Expert", "Hard", "Normal", "Easy"]
# Where bots send a draw they win (#299): the share forward and to the wing who isn't the one back (the rest: back), at a
# dot on the half they attack, at centre ice and on their own half (draw_way).
const DRAW_WAYS := {"theirs": [0.2, 0.2], "centre": [0.0, 0.25], "own": [0.0, 0.25]}
const PASS_POWER := 0.6        # about 18 m/s
# The drop pass (#298). Claude's numbers, kept rare: a carrier skating up the ice (at DROP_RUN or more, not in his own
# end) with an opponent in front of him within DROP_PRESSED leaves the puck for a teammate DROP_GAP to Match.DROP_NEAR behind it,
# who would have it within DROP_SOON s and DROP_AHEAD s before any opponent (_reach_time), DROP_CHANCE a tick.
const DROP_PRESSED := 4.5      # m
const DROP_RUN := 3.0          # m/s
const DROP_GAP := 1.0          # m behind the puck, along the carrier's way
const DROP_SOON := 0.9         # s
const DROP_AHEAD := 0.2        # s
const DROP_CHANCE := 0.25
const PASS_PRESSED := 2.7      # m (#333): an opponent ahead this close makes a carrier look for a pass now ...
const PASS_LOOK := 0.7         # ... else he has had it this long ...
const PASS_BETTER := 0.08      # ... and gives it to a better placed mate this often a tick
# #396: a person's bot mates feed them (_person_pass): after PERSON_LOOK s with the puck (times his "hold" habit), this
# often a tick, when the person is open (no opponent within PERSON_OPEN m), the lane has time to spare (BotMind.pass_ok,
# not forced), no more than PERSON_BACK m back toward our end, and placed as well as he is (with BotMind.PASS_PERSON) or
# skating for their net at PERSON_RUN m/s or more. Matches without a person: none of it.
const PERSON_LOOK := 0.4
const PERSON_CHANCE := 0.15
const PERSON_OPEN := 3.0
const PERSON_BACK := 4.0
const PERSON_RUN := 3.0
const CARRY_EASE := 0.35       # #333: how much of the way to where he wants to go a carrier's stick comes round a tick
const LANE_CLEAR := 1.4        # m: an opponent this close to a pass or shot line blocks it
const HIT_CLOSING := 3.0       # m/s: coming at the carrier at least this fast, a bot hits him rather than pokes (#54)
# The body check by the odds (#75; Claude's numbers): a hit only when it would knock the puck loose (HIT_WANT), a
# heavy hunts lights, a light keeps off a bigger skater coming at it head-on.
const HIT_WANT := Match.Hit.BACK   # a bot body checks a carrier only if it expects at least this (else it pokes)
const HUNT_PRESS := 0.6        # a heavy's distance to a light carrier counts this much when picking who presses
const HUNT_CLOSING := 1.5      # m/s: a heavy hits a light coming in this fast (others HIT_CLOSING)
const HUNT_REACH := 3.0        # m: and from this far (others 2.6)
const HEAD_ON := 1.0           # m/s: a bigger skater coming at a light this fast is head-on: it doesn't hit him
const PIN_WANT := 0.8          # s (#76): a bot body checks a carrier into the boards if it would pin him this long
const STICK_LEAD := 0.1        # s (#77): a bot stick checks where the carrier's puck will be this long from now
const PIN_LOOK := 1.0          # m: a heavy pressing a carrier this much further from the boards than Match.PIN_NEAR ...
const PIN_SIDE := 1.2          # ... comes at him from the ice side, this far off him (and so drives him into them)
# The barbarian's swing (#63). Claude's numbers: often enough to be seen a few times a match, rarely enough that the
# match stays hockey (he mostly checks and skates like any heavy).
const SWING_CHANCE := 0.25     # a tick, while a target is lined up
const SWING_LEAD := 0.55       # s ahead it looks: the wind-up and half the swing (Match.SWING_WINDUP + SWING_HIT / 2)
const ONSIDE_GAP := 0.5        # m (#107): with offside on, a bot holds its middle this far short of the zone's edge ...
const ONSIDE_LOOK := 0.6       # ... looking this many seconds ahead at its speed toward the line
# No stutter of hockey stops (#324, Sean: "Fix bots spamming hockey stop near the line"). A stop a bot starts runs to
# the end (_stopping); short of a line or a spot it carries only the speed it can glide off (sqrt(2 a d)).
const ONSIDE_EASE := 0.5       # m/s/s: toward the blue line no faster than it can glide off before ONSIDE_GAP's hold ...
const ONSIDE_HOT := 1.5        # m/s: ... and a hockey stop only when this much faster than that ...
const ONSIDE_NEAR := 4.0       # m: ... and within this of the hold it eases off the push toward the line
const HOLD_SHORT := 0.5        # m: to his spot (_hold_at) a hockey stop that would end this far short of it ...
const HOLD_NEAR := 4.0         # m: ... and this close he pushes only while slower than he can glide in
const SWING_NEAR_PUCK := 3.0   # m: an opponent this close to a loose puck (or a teammate's) is worth a swing too
# The Ranger's arrow (#115). Claude's numbers: at the puck carrier (or whoever is about to have the puck), from far
# enough that the draw is worth it, with no teammate near the line; it leads the target by the draw and the flight.
const ARROW_CHANCE := 0.008    # a tick, while a target is lined up: a few arrows a match, not one every cooldown
const ARROW_MIN := 5.0         # m: closer, a check or a stick check does the job
const ARROW_MAX := 28.0        # m: further, the target has time to turn away
const ARROW_CLEAR := 1.2       # m: a teammate this close to the line: hold
const ARROW_CONE := 1.6        # rad either side of the way it faces it will turn to shoot (it turns in the draw)
# The Paladin's smite (#123, #155). Claude's numbers: when an opponent will be inside the kill ring (a head off), when it
# reaches two or more, or one who has the puck (or is nearer a loose puck by him than any teammate): freeing the puck.
# Not every tick it could: a person waits a moment too.
const SMITE_REACH := 0.85      # of Match.SMITE_R: where they will be at the strike, a margin inside the reach
const SMITE_KILL_IN := 0.8     # of Match.SMITE_KILL_R: a margin inside the kill ring
const SMITE_CHANCE_KILL := 0.06    # a tick, with an opponent to behead
const SMITE_CHANCE_CROWD := 0.04   # a tick, with two or more in reach
const SMITE_CHANCE_PUCK := 0.03    # a tick, with the puck to free (#155: the smite always frees it now; was 0.02)
const SMITE_NEAR_PUCK := 2.5   # m: a loose puck this close to him is one to free
# The Paladin's holy light (#161). Claude's numbers: carrying the puck, when an opponent skater is about to reach him
# (within HOLY_NEAR and coming at him, or already at his elbow); now and then, as a person reacts.
const HOLY_NEAR := 3.5         # m, middle to middle
const HOLY_CLOSING := 1.0      # m/s toward him at least, from that far
const HOLY_ELBOW := 1.8        # m: this close, coming or not
const HOLY_CHANCE := 0.15      # a tick, while one is closing in (about 0.1 s to react)
# The Druid's roots (#141, #156: a line of roots from him the way he aims; Match.roots_line). Claude's numbers: cast down
# a line that would hold the puck carrier in his own half (#141's brief: "on the puck carrier rushing their net"), or
# an opponent a pass is about to reach. The roots hold at the stamp, so no lead: toward the middle of the one chosen.
# Tuned on 20-game selfplay: casting at every carrier anywhere (5% a tick) or at any two opponents gave 30 casts a game
# and 2-3 goals a game more than #141's trips.
const ROOTS_CHANCE_CARRIER := 0.02  # a tick, while a line toward an opponent would hold the carrier in his own half
const ROOTS_CHANCE_PASS := 0.08     # a tick, while a pass is on its way to an opponent a line would hold
const ROOTS_PASS_LOOK := 1.0   # s: a loose puck whose path runs within ROOTS_PASS_OFF of an opponent this soon is its pass
const ROOTS_PASS_OFF := 1.2    # m
const ROOTS_MIN := 1.5         # m: closer, a stick check does the job
# The Druid's penguin (ticket 164). Claude's numbers: he shifts as he carries the puck into the offensive zone.
const PENGUIN_FROM := 2.0      # m before the offensive blue line
const TOP_CHANCE := 0.5        # a Ranger bot's hard shot hits the meter's top this often (its passive, Match.FULL_POWER)
# The three shots (#217; Match.SNAP / WRIST / SLAP). Claude's numbers: a snap off a pass (the puck on the stick no longer
# than SNAP_HAD) or from close in (SNAP_NEAR); a slap from SLAP_FAR out with time (nobody of theirs within SLAP_ROOM)
# and a teammate in front of the net; a wrist shot otherwise.
const SNAP_HAD := 0.6
const SNAP_NEAR := 7.0
const SLAP_ROOM := 5.0
const SLAP_FAR := 12.0         # m from the goal at least for a slap (the point: shot_kinds' POINT_D) ...
# ... and only with a teammate in front of the net (POINT_SHOT_NET) to screen or tip it: a slap the goalie sees coming
# hardly ever scores (the first measure: 1 goal in 57 slaps, most of them from bots alone in front of the net)
# The barbarian's blast (#160). Claude's numbers: with the puck in range and a defender in his shooting lane, now and
# then he charges the shot (Y) and then shoots through the traffic.
const BLAST_CHANCE := 0.05     # a tick, while he's in range with the lane blocked
const BLAST_RANGE := 3.0       # m beyond SHOOT_RANGE he may charge it, to shoot as he comes in
# The Ranger's rocket (ticket 162; #198: Y with the puck arms her next shot, Match._rocket_arm). Claude's numbers: from
# far out (about the blue line to beyond centre ice), where the deadeye pays, with a lane and an angle, now and then
# while it's lined up; armed, she shoots as soon as she has a lane from there in.
const ROCKET_MIN := 18.0       # m from the goal: closer, the usual shot (the rocket's edge is small in close)
const ROCKET_MAX := 32.0       # m: centre ice is 29
const ROCKET_CHANCE := 0.05    # a tick, while lined up (a moment's look before she arms it)
# Defending a Ranger (#198): she is a threat from range, so the presser doesn't give her room out there.
const RANGER_ROOM := 14.0      # m from our net: a Ranger carrying the puck further out than this is pressed hard
# The Sorcerer's freeze (#159). Claude's numbers: on an opponent's puck in her reach (Match.FREEZE_RANGE), now and then;
# a loose one only when an opponent would get to it first.
const FREEZE_CHANCE := 0.08    # a tick, on a carrier in reach
const FREEZE_LOOSE_CHANCE := 0.05   # a tick, on a loose puck an opponent is nearer than any of her team
const FREEZE_LOOSE_NEAR := 2.0 # m: that opponent this close to it
# The Rogue (#174). Claude's numbers: the smoke when a teammate carries the puck in the zone within SMOKE_NET of the
# opposing net, landing SMOKE_OUT in front of it toward the carrier (his shot goes through it).
const SMOKE_CHANCE := 0.03     # a tick, while that's so
const SMOKE_NET := 16.0        # m: the carrier this close to the net he attacks
const SMOKE_OUT := 3.5         # m out from the goal line toward the carrier: the cloud's middle
const WRAP_NET := 14.0         # m: the Rogue carrying it this close to the net makes up his mind about a wrap-around (#283) ...
const WRAP_CHANCE := 0.4       # ... this often he goes for it
# The Cleric (#175). Claude's numbers: the shield on a teammate carrier as an opponent closes in on him (the Paladin's
# holy light's HOLY_NEAR / HOLY_CLOSING / HOLY_ELBOW), now and then; the guided shot from GUIDE_MIN to GUIDE_FAR out in
# front of the net, now and then while she carries it there (closer in, an ordinary shot).
const SHIELD_CHANCE := 0.12    # a tick, while a teammate carrier is being closed on
const GUIDE_MIN := 7.0         # m from the net
const GUIDE_FAR := 20.0
const GUIDE_CHANCE := 0.03     # a tick, while she carries it in that band in front of the net
# #400 (the owner: "let's have the cleric bot aim further from the net"): her armed shot is aimed this far outside the
# post on _shot_spot's side, low (Match.GUIDE_LOW), and leaves that way, so the magic bends it into the corner. The #377
# guided drill: 0 to 3 m outside all about 20%, 2-3 m low the best (22-23%), against 9-10% for her plain shot.
const GUIDE_WIDE := 2.5
# The Sorcerer's mirrors (#163). Claude's numbers: carrying into a defender close ahead (before the deke would), now and
# then; which spot she takes is a coin of three (the stick left, right or centred).
const MIRRORS_NEAR := 5.0      # m: a defender ahead this close
const MIRRORS_CHANCE := 0.06   # a tick, while one is
# The Monk (#173, #302, the owner: "have him use his Y to dislodge pucks more often, use his "with puck" Y to get
# breakaways, and when his team is in the offensive zone he like to stand in front for tip ins."). Claude's numbers.
const FLURRY_SURE := 0.9       # of Match.FLURRY_R: the blade must pass the puck this close in the look ahead (flurry_meets) ...
const FLURRY_SOON := 0.25      # ... within this many seconds of Y (later, the carrier will have turned)
const FLURRY_LOSE := 0.01      # a tick: pressed anyway when the freed puck would go to one of theirs (in his own zone: always)
const FLURRY_PRESS := 3.0      # m: ready, he counts this much nearer the carrier when picking who presses
const BURST_FROM := 12.0       # m out from their goal line at least ...
const BURST_FAR := 52.0        # ... and at most, to burst
const BURST_WIDE := [-4.0, 4.0, -8.0, 8.0, -12.0, 12.0]   # m to the side: the ways round a defender he looks at (burst_lane)
const BURST_END := 9.0         # m out from the goal line: where a lane ends and the cut across the front begins ...
const BURST_CUT := 11.0        # ... once he is this close to the net
const BURST_CUT_X := 3.0       # the cut: to this far past the middle on the other side ...
const BURST_CUT_Z := 4.0       # ... and this far out, ...
const BURST_SHOT := 4.5        # ... shooting from this close to the net
const BURST_REACH := 1.7       # m: an opponent who can get this close to him on the way has him
const BURST_LAG := 0.25        # s before that opponent sets off for the lane ...
const BURST_FOE := 0.9         # ... at this share of his sprint
const TIP_EARLY := 6.0         # m before the offensive blue line: the puck (ours or loose) this far up, he goes to their net
const TIP_POINT := 150.0      # added for him when the point is picked: after everyone, a heavy too
const TIP_FEED := 0.06         # a tick: a mate with a lane to his blade shoots low at it ...
const TIP_FEED_MIN := 7.0      # ... from this far from the net at least ...
const TIP_FEED_FAR := 24.0     # ... and at most ...
const TIP_FEED_POWER := 0.8
const TIP_NEAR := 2.0          # ... once he is this near his spot there
const TIP_READY := 11.0        # m from their goal: closer, he aims his stick at the net for a tip
const TIP_SPOT := 2.8          # m out from the goal line: his spot in front of the net (the crease is about 1.8 deep)
# The point man (#209, the owner: "normally, a skater stays near the offensive blueline to drop back and defend if
# necessary. and you can still shoot from there."). Claude's numbers.
const POINT_EARLY := 3.0       # m before the offensive blue line: the puck (ours or loose) this far up, one bot takes the point
const POINT_IN := 1.5          # m inside the zone past the line's far edge: his spot against an even team
const POINT_DEEP := 2.5        # m further out (to about the line's near side) against a much faster team ...
const POINT_FAST := 0.2        # ... their average sprint this share above ours (a light team against a heavy one is 0.27)
const POINT_PRESSED := 3.0     # m more he drifts out while our carrier is pressed, against that much faster a team
const POINT_X := 0.35          # his spot across the ice: this share of the puck's x, ...
const POINT_X_MAX := 5.0       # ... at most this far from the middle
const POINT_MEDIUM := 1.5      # m: picking him, a medium counts this much nearer the spot than a light ...
const POINT_HEAVY := 100.0     # ... and a heavy this much further (#292: in front of the net is his place; so only when no one else can), ...
const POINT_KEEP := 7.0        # ... and a loose puck this close to him is his (keeping it in at the line); further, he holds
const POINT_SHOT_CHANCE := 0.10    # a tick: with the puck at the point, a lane and a teammate in front of the net, he shoots
const POINT_SHOT_ALONE := 0.04    # a tick, with nobody in front of the net
const POINT_SHOT_NET := 5.0    # m: that teammate this close to the net (a screen, a rebound)
const POINT_SHOT_FAR := 25.0   # m from the goal at most
const POINT_OPEN := 4.0        # m: a pressed carrier deep in the zone passes back to the point man with nobody of theirs this close to him
# The heavies (#292, the owner: "they probably do best near the net; obstructing goalie vision and shooting rebounds on
# offense, clearing bodies and pucks from the net of defense. slamming people into the boards, etc."). Claude's numbers.
const FRONT_EARLY := 4.0       # m: the puck (ours or loose) this far short of centre ice, he heads for the front of their net
                               # (he is slow to start: from the blue line on he came too late)
const FRONT_OUT := 3.0         # m out from the goal line's middle at least: outside the crease (Rink.CREASE_R 2.35) ...
const FRONT_GOALIE := 1.35     # ... and this far in front of the goalie's middle, on its line to the puck (Goalie.screen)
# Round a net instead of into it (#309, _round_net)
const NET_LOOK := 1.2          # m ahead he looks for one
const NET_BEYOND := 3.0        # m: what he's after counts as this far on, to pick the side
const NET_CLEAR := 0.15        # m he gives its corners
const FRONT_LOW := 1.5         # m: a puck no further out from the goal line than this (or behind it): he stands in the middle ...
const FRONT_ACROSS := 0.8      # ... this much to the side away from it
const FRONT_REBOUND := 7.0     # m: a loose puck this close to him in front of the net: ready to shoot it as he takes it ...
const FRONT_SHOOT := 9.0       # ... from this close to the net
const SLAM_REACH := 2.4        # m: a body check on an opponent who will be this close ...
const SLAM_LEAD := 0.15        # ... this many seconds on
const SLAM_PUCK := 6.0         # m: without the puck, only one this near it ...
const SLAM_NET := 9.0          # ... or this near either net
const SLAM_RUN := 5.0          # m/s: skating faster than this he leaves his run only to burst or pin someone, not to floor him ...
const SLAM_AT_PUCK := 2.5      # ... unless that one is this near a loose puck
const SAFETY_GAP := 5.0        # m (#209): the last man back keeps this far goal side of a carrier outside our zone, ...
const SAFETY_FAST := 3.0       # ... this much more against a much faster team
const LANE_SHARE := 0.45       # the second defender (#209): in the carrier's lane, this share of the way out to him ...
const LANE_MIN := 2.5          # ... at least this far out from our goal line's middle
const LANE_MAX := 7.0          # ... at most this far
# Gap control (#216, backwards skating). Claude's numbers: a defender goal side of a carrier coming at him in his own
# half backs off skating backwards (facing him) while the carrier is GAP_NEAR..GAP_FAR away, coming at our net at
# GAP_COMING m/s or more but no faster than the defender's backwards top speed + GAP_SLACK, and the defender faces him
# within GAP_FACE. Faster than that, he turns and skates forwards as before. Since #344 RB turns him up-ice, at most
# Skater.BACK_LEAN toward the puck, so only where that faces him to the carrier within GAP_SQUARE: one coming past wide
# of him he meets skating forwards.
const GAP_NEAR := 2.5
const GAP_FAR := 10.0
# Dangles (#218). Claude's numbers, modest: a reaction to a stick check, not a habit.
const DANGLE_CHANCE := 0.15    # a tick while an opponent's stick check is sweeping at the puck (the first 60% of it)
const DANGLE_LOOK := 1.0       # m past the checker's poke_reach that counts as "at the puck"
const LEGS_SHARE := 0.5        # of a Rogue's taps against a check from ahead: between the legs
const TOE_SHARE := 0.5         # of the rest against a check from ahead: the toe drag (else the puck across)
const PUCK_SHIELD_NEAR := 2.2      # m: a heavy carrier with an opponent this close ...
const PUCK_SHIELD_CHANCE := 0.04   # ... starts the shield this often a tick, and holds it while one stays that close
const GAP_COMING := 1.5
const DEKE_AT := 2.9           # m (#390): a carrier dekes a defender in front this close (inside Match.DEKE_BEAT_R)
const GAP_SLACK := 1.0
const GAP_FACE := 1.2          # rad (about 70 degrees)
const GAP_SQUARE := 0.2        # rad (about 11 degrees)
# Containing a carrier (#412). Claude's numbers, set on tools/deke_drill.gd and selfplay. The presser of a carrier in our
# zone coming at our net (CONTAIN_COMING m/s or more) who is still goal side of him keeps a gap instead of charging
# (_contain): his spot is on the carrier's line to our net, CONTAIN_GAP m from him (less as he nears the net: the
# share of his distance past CONTAIN_HOLD), CONTAIN_INSIDE m toward the middle (inside him: the outside, the boards,
# is the way left open), led by the carrier's velocity CONTAIN_LEAD s. He skates backwards there when that is in his
# backwards speed, forwards when not (a wide carrier he can't stay with backwards). He closes (the usual press) once
# the carrier is pinned (CONTAIN_BOARDS m from the boards), slows, is within CONTAIN_NET of the net, gets past him, or
# comes straight at him in the middle lane (he steps up: that is the defender a deke beats, #390). On the way the stick
# check and the hit come as in the press. Going wide round him is no longer free: he angles the carrier to the boards.
const CONTAIN_COMING := 2.0    # m/s toward our net
const CONTAIN_GAP := 3.5       # m, at most
const CONTAIN_SHARE := 0.4     # of his distance to the net past CONTAIN_HOLD
const CONTAIN_HOLD := 8.5      # m from our net: the gap is gone here (the slot's top)
const CONTAIN_INSIDE := 0.8    # m toward the middle, at most (a third of the carrier's x)
const CONTAIN_LEAD := 0.25     # s
const CONTAIN_BOARDS := 2.0    # m: a carrier this close to the boards is pinned there: close on him
const CONTAIN_NET := 6.5       # m: a carrier this close to our net: close on him
const CONTAIN_NEAR := 3.0      # m: the hit (Bot._hit_worth) this close, as in the press
const CONTAIN_BEHIND := 0.5    # m goal side of him at least, else the chase as before
const CONTAIN_SIDE := 0.7      # x his backwards top speed: the most across the ice he asks of backwards skating
const CONTAIN_STEP := 5.0      # m: a carrier this close whose way passes him no further off than CONTAIN_SQUARE ...
const CONTAIN_SQUARE := 1.2    # ... comes straight at him: he steps up (the press as before), and a deke beats that ...
const CONTAIN_MIDDLE := 5.0    # ... in the middle lane (this far from the middle at most); a wide one he keeps contained
const CONTAIN_LATE := 5.0      # m from his spot: further, he sprints to it
# The block (#154): Claude's numbers, kept modest (selfplay's kneels and kneel_blocks lines).
const BLOCK_SHOOTER := 12.0    # m: a carrier this close to the net (in front of it, facing it) is set to shoot
const BLOCK_FACING := 0.5      # ... facing within 60 degrees of the net's middle
const BLOCK_LANE := 0.8        # m: a defender's middle this close to the line from his blade to the net's middle is in it
const BLOCK_NEAR := 2.5        # m from him: closer, it checks or stick-checks him instead
const BLOCK_FAR := 7.0         # m: further, the shot is past before it's down
const BLOCK_HOLD := 1.0        # s down at most waiting for a shot that doesn't come ...
const BLOCK_MIN := 0.4         # ... and at least (no bobbing down and up as the carrier turns)


static func think(m: Match, i: int) -> Intent:
	# #174: a puck hidden in a Rogue's smoke is where it was last seen, for every bot but the one carrying it (the
	# match is put back as it was before anything else reads it)
	var pk := m.puck
	var hide := m.puck_hidden() and pk.holder != i
	var real := [pk.pos, pk.vel, pk.holder]
	if hide:
		pk.pos = m.seen_pos
		pk.vel = Vector3.ZERO
		pk.holder = m.seen_holder if m.seen_holder != i else -1
	BotMind.look(m, m.skaters[i])          # #343: what he sees (the puck in smoke he doesn't)
	var it := _think(m, i)
	if hide:
		pk.pos = real[0]
		pk.vel = real[1]
		pk.holder = real[2]
	if not BotMind.swing(m, m.skaters[i], it):   # #348: a one-timer let go in time
		BotMind.wind(m, m.skaters[i], it)  # #333: the wind-up before a shot
	_tip_ready(m, m.skaters[i], it)
	BotMind.notice(m, m.skaters[i], it)    # #333: what he has taken in by now
	_round_net(m.skaters[i], it)
	if it.ability and m.silencer(m.skaters[i]) != null:
		it.ability = false     # silenced by an opponent Cleric near it (#175): Y would do nothing
	if m.offside and not m.practice and m.phase == Match.Phase.PLAY:
		_onside(m, m.skaters[i], it)
	_keen(m, m.skaters[i], it)
	aim_error(m, m.skaters[i], it)
	return it


## Bot difficulty (#271): below Expert a shot's target (Intent.target with shoot on) is moved off the spot the bot picked
## by a random angle as seen from the puck (AIM_ERROR by Match.difficulty), across and up and down, through the
## match's RNG so a seed plays the same every time. Expert, practice and goalies: nothing (and no draw).
static func aim_error(m: Match, s: Skater, it: Intent) -> void:
	if not (it.shoot or it.swing) or it.target == Vector3.ZERO or s.is_goalie():
		return
	var spread := Vector2(float(m.wits[s.team].get("aim", aim_spread(m))), BotMind.hands(m, s, it.target)).length()   # (#306: a tournament team's own)
	if spread <= 0.0:
		return
	var from := s.blade()
	var d := Vector2(it.target.x - from.x, it.target.z - from.z).length()
	it.target.x += m.rng.randfn(0.0, spread) * d
	it.target.y = maxf(it.target.y + m.rng.randfn(0.0, spread) * d, 0.02)   # (under the ice: along it)


## A check or Y he wants is pressed only so often a tick (#333: the level's keen; #306: a tournament team's).
static func _keen(m: Match, s: Skater, it: Intent) -> void:
	var keen := 1.0 if m.practice or s.is_goalie() or m.phase != Match.Phase.PLAY else BotMind.level(m, s, "keen")
	if keen >= 1.0:
		return
	if it.check and m.rng.randf() >= keen:
		it.check = false
	if it.body and m.rng.randf() >= keen:
		it.body = false
	if it.ability and m.rng.randf() >= keen:
		it.ability = false


## The spread of a bot's aim, radians (#271): AIM_ERROR by Match.difficulty; none in practice.
static func aim_spread(m: Match) -> float:
	if m.practice:
		return 0.0
	return float(AIM_ERROR[clampi(m.difficulty, 1, AIM_ERROR.size()) - 1])


## Offside on (#107): a bot without the puck keeps onside. The puck outside its attacking zone: it doesn't cross the
## blue line (what it wanted, without the part over the line; a hockey stop when coming at it fast; back out if over).
## Since #324 one stop, run to the end, and near the line it carries only the speed it can glide off before the hold.
## A delayed offside against its team: everyone over the line skates straight back out to tag up, hands off the puck.
## A carrier coming up to the line with a teammate still over it waits outside (passing or shooting it in is fine).
static func _onside(m: Match, s: Skater, it: Intent) -> void:
	if s.is_goalie() or s.out_of_play():
		return
	var sg := Rink.attack_sign(s.team)
	var hold := Rink.BLUE_Z + Match.BLUE_HALF - ONSIDE_GAP   # its middle no further in than this
	var z := s.pos.z * sg
	var going := s.vel.z * sg
	if s.has_puck:
		# The carrier waits at the line for a teammate still over it (carried in, that's offside at once).
		if m.puck_in_zone(s.team) or m.offside_skaters(s.team).is_empty():
			return
		var pz := m.puck.pos.z * sg
		if pz + maxf(going, 0.0) * ONSIDE_LOOK > hold + ONSIDE_GAP * 0.5 and it.move.z * sg > 0.0:
			it.move = Vector3(it.move.x, 0.0, 0.0).limit_length(1.0) if going < 1.5 else Vector3.ZERO
			it.stop = going >= 1.5 or _stopping(s)
			it.sprint = false
		return
	if m.delayed[s.team]:
		if z > hold - 0.5:
			it.move = Vector3(0.0, 0.0, -sg)
			it.sprint = s.stamina > 0.3
			it.stop = false
			it.check = false
			it.body = false
			it.shoot = false
			it.pass_held = false
		return
	if m.puck_in_zone(s.team):
		return
	var room := hold - z
	var ease := sqrt(2.0 * ONSIDE_EASE * maxf(room, 0.0))   # the speed at the line it can glide off in time (#324)
	if _stopping(s) and room < 6.0:
		it.stop = true                         # a stop it started near the line runs to the end (#324)
		it.move = Vector3.ZERO
		it.sprint = false
		return
	var hot := z + maxf(going, 0.0) * ONSIDE_LOOK > hold
	if not hot and (room > ONSIDE_NEAR or going <= ease):
		return
	var want := it.move
	if z > hold:
		want = Vector3(want.x * 0.5, 0.0, -sg * 0.6)   # over it: back out, gently (#324)
	elif hot and going > ease + ONSIDE_HOT:
		it.stop = true                         # coming at the line too fast to glide off: one stop short of it
		want = Vector3.ZERO
	elif want.z * sg > 0.0 and going >= ease * 0.8:
		want.z = 0.0                           # along the line, not over it: it glides the rest
	elif want.z * sg > 0.0:
		want.z = minf(want.z * sg, 0.4) * sg   # creeping up to it
	it.move = want.limit_length(1.0)
	it.sprint = false


## A hockey stop under way that hasn't run its course (#324): a bot that started one keeps the stick on it until it has
## slowed (Skater ends it under 0.6 m/s); letting go a tick later and stopping again was the stutter Sean saw.
static func _stopping(s: Skater) -> bool:
	return s.state == Skater.State.STOP and s.vel.length() > 0.6


## Round a net, not into it (#309): with one within NET_LOOK the way he skates, he goes by the corner that makes the shorter
## way to what's beyond it. Whatever he was after (the puck, its carrier, his spot) hasn't changed. Not in a check or a deke.
static func _round_net(s: Skater, it: Intent) -> void:
	var way := Vector2(it.move.x, it.move.z)
	if s.is_goalie() or way.length() < 0.2 or it.check or it.body:
		return
	var at := Vector2(s.pos.x, s.pos.z)
	var dir := way.normalized()
	for t in 2:
		var box := Rink.net_box(Rink.own_goal(t))
		var net := Rect2(box[0].x, box[0].z, box[1].x - box[0].x, box[1].z - box[0].z).grow(Rink.SKATER_R - 0.02)
		if not _crosses(net, at, at + dir * NET_LOOK * minf(way.length(), 1.0)):
			continue
		var beyond := at + dir * NET_BEYOND
		var wide := net.grow(NET_CLEAR)
		var best := Vector2.INF
		var bd := INF
		for c: Vector2 in [wide.position, wide.end, Vector2(wide.position.x, wide.end.y), Vector2(wide.end.x, wide.position.y)]:
			var d := at.distance_to(c) + c.distance_to(beyond)
			if d < bd and at.distance_to(c) > 0.05 and not _crosses(net, at, c):
				bd = d
				best = c
		if best != Vector2.INF:
			var to := (best - at).normalized() * way.length()
			it.move = Vector3(to.x, it.move.y, to.y)
		return


## Does the line from `a` to `b` go into `r`?
static func _crosses(r: Rect2, a: Vector2, b: Vector2) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	for k in 2:
		var d := b[k] - a[k]
		if absf(d) < 0.00001:
			if a[k] <= r.position[k] or a[k] >= r.end[k]:
				return false
			continue
		var u := (r.position[k] - a[k]) / d
		var v := (r.end[k] - a[k]) / d
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	return t0 < t1


static func _think(m: Match, i: int) -> Intent:
	var it := Intent.new()
	var s := m.skaters[i]
	if s.is_goalie() or m.phase == Match.Phase.OVER:
		return it
	if m.phase == Match.Phase.FACEOFF:
		_draw_tap(m, s, it)
		return it
	if m.phase == Match.Phase.GOAL:
		_arrive(it, s, Vector3(s.pos.x * 0.6, 0.0, s.pos.z * 0.6), 0.5)
		return it
	if m.phase == Match.Phase.WHISTLE:
		# play is stopped (a goalie froze the puck, #28): ease over toward the faceoff dot
		_arrive(it, s, s.pos.lerp(m.faceoff_pos, 0.4), 0.4)
		return it
	var pk := m.puck
	if _smite_at(m, s, it):
		return it
	if s.has_puck:
		_carry(m, s, it)
		if not it.shoot and not it.pass_held and not it.check and not it.ability:
			if not _dangle_at(m, s, it):
				_shield_hold(m, s, it)
		_penguin_at(m, s, it)
		_holy_at(m, s, it)
		_wrap_at(m, s, it)
		_guided_at(m, s, it)
		_burst_at(m, s, it)
		Kits.bot_carry(m, s, it)   # the December classes (#386 on)
		return it
	if _take_draw(m, s, it):
		return it
	if _swing_at(m, s, it):
		return it
	if _arrow_at(m, s, it):
		return it
	if _freeze_at(m, s, it):
		return it
	if _roots_at(m, s, it):
		return it
	if Kits.bot_free(m, s, it):   # the December classes (#386 on; before the block: the Bulwark's ward is his block)
		return it
	if _block_at(m, s, it):
		return it
	if _smoke_at(m, s, it):
		return it
	if _flurry_at(m, s, it):
		return it
	if _slam(m, s, it):
		return it
	if pk.holder >= 0:
		var c := m.skaters[pk.holder]
		if c.team == s.team:
			if front_man(m, s.team) == s:
				_net_front(m, s, it)       # #292
			elif point_man(m, s.team) == s:
				_play_point(m, s, it)      # #209
			else:
				_support(m, s, c, it)
			_shield_at(m, s, c, it)
		else:
			_defend(m, s, c, it)
		return it
	_loose(m, s, it)
	return it


## The draw (#167): the centre taps once its reaction time since the landing is up (the tick that reaches it).
static func _draw_tap(m: Match, s: Skater, it: Intent) -> void:
	var t := s.team
	if int(m.draw_c[t]) != s.id or m.draw_land_t < 0.0 or float(m.draw_react[t]) < 0.0:
		return
	if m.draw_land_t + Match.DT >= float(m.draw_react[t]) - 0.0001:
		it.check = true
		it.move = draw_way(m, s)


## A draw won is on its way to this bot (#299, Match.draw_to), till somebody touches it or it has gone by: the defender
## skates up the line onto it, a winger stands where he lined up (near their net ready to one-time it), the puck coming to his
## stick. (selfplay, 20 games, at centre ice, his team still has it 3 s later: the defender standing still 60%, skating up
## 70%; a winger going to meet it 45%, standing 80%.)
static func _take_draw(m: Match, s: Skater, it: Intent) -> bool:
	var pk := m.puck
	if m.draw_to != s.id or pk.holder >= 0 or pk.last_touch != int(m.draw_c[s.team]) or m.phase_t > 1.5:
		return false
	var d := s.blade() - pk.pos
	d.y = 0.0
	if pk.vel.dot(d) <= 0.0:
		return false
	if int(m.draw_aim(m.skaters[pk.last_touch], -m.skaters[pk.last_touch].forward())["to"]) == s.id:
		var way := Vector3(pk.vel.x, 0.0, pk.vel.z).normalized()
		it.move = (-way - (d - way * d.dot(way)) * 2.0).limit_length(1.0)   # up the puck's line, his blade kept on it
		return true
	_ready_one_timer(m, s, it)
	return true


## Where a bot centre sends a draw it wins (#299), as a push of its stick: by the roll it made as the puck landed and
## where the faceoff is (DRAW_WAYS): mostly back, sometimes a wing, forward only in the end it attacks.
static func draw_way(m: Match, s: Skater) -> Vector3:
	var z := m.faceoff_pos.z * Rink.attack_sign(s.team)
	var w: Array = DRAW_WAYS["centre" if absf(z) < 1.0 else ("theirs" if z > 0.0 else "own")]
	var x := float(m.draw_roll[s.team])
	if x < float(w[0]):
		return s.forward()
	if x >= float(w[0]) + float(w[1]):
		return -s.forward()
	var deep := int(m.draw_aim(s, -s.forward())["to"])
	return -s.right() if int(m.draw_aim(s, s.right())["to"]) == deep else s.right()   # the wing who isn't the one back


# --- With the puck ---------------------------------------------------------------------------------------------------

static func _carry(m: Match, s: Skater, it: Intent) -> void:
	var g := Rink.target_goal(s.team)
	var sg := Rink.attack_sign(s.team)
	var to_g := g - s.pos
	to_g.y = 0.0
	var dist := to_g.length()
	var near := _nearest_opponent(m, s)
	var near_d := near.pos.distance_to(s.pos) if near else 99.0
	var ahead := near != null and (near.pos - s.pos).dot(to_g / maxf(dist, 0.01)) > 0.0
	# Shoot from a decent spot with a lane.
	var depth := (s.pos.z - g.z) * -sg              # how far out in front of the goal line
	var in_front := depth > 1.0
	# Not from a sharp angle: wide of the post at most about twice the depth (some 28 degrees off the goal line).
	var wide := maxf(absf(s.pos.x) - Rink.NET_W * 0.5, 0.0)
	var angle_ok := absf(s.pos.x) < Rink.NET_W * 0.5 + 1.9 + dist * 0.55 and wide < depth * 1.9 + 0.5
	# From range only when someone's closing in; with time, carry it in closer first.
	var close_in := dist < 7.5 or (near_d < 4.0 and ahead)
	if _blast_at(m, s, it, dist, in_front and angle_ok):
		return
	if _rocket_at(m, s, it, dist, in_front and angle_ok):
		return
	if _burst_run(m, s, it, dist) or _feed_tip(m, s, it, dist):    # #302
		return
	if _point_shot(m, s, it, dist, in_front and angle_ok):
		return
	if _long_shot(m, s, it, dist, in_front and angle_ok):
		return
	if dist < SHOOT_RANGE and close_in and in_front and angle_ok and s.had_t > 0.15:
		if _move_goalie(m, s, it, dist, near_d):     # #360
			return
		var spot := _shot_spot(m, s)
		if _lane_clear(m, s, s.blade(), spot, true) or dist < 6.0:
			it.shoot = true
			it.target = spot
			it.power = 1.0 if dist > 7.0 else 0.85
			if s.stats().has("full_shot") and it.power >= 1.0 and m.rng.randf() >= TOP_CHANCE:
				it.power = 0.9     # a Ranger misses the meter's top half the time, as a person would (#115)
			it.shot_type = shot_type(s, dist, near_d, false)
			return
	if depth < 0.8 and Skater.weight_of(s.role) == "heavy":
		_from_behind(m, s, it)         # #292
		return
	# A defender close ahead: the Sorcerer's mirrors (#163), now and then.
	if near and ahead and near_d < MIRRORS_NEAR and _mirrors_at(m, s, it, to_g):
		return
	if near and ahead and near_d < DROP_PRESSED and _drop_at(m, s, near, it):
		return
	# #360: a feed to a mate ready by the net, worth how far round it turns the goalie.
	if s.had_t > FEED_LOOK and m.rng.randf() < FEED_CHANCE:
		var fed := _feed(m, s)
		if fed != null:
			_pass_to(s, fed, it)
			return
	# #396: a person on the team, open and placed or going to the net, gets it.
	if s.had_t > PERSON_LOOK * (1.0 if m.practice else BotMind.habit(s, "hold", 1.0)):
		var pp := _person_pass(m, s)
		if pp != null and m.rng.randf() < PERSON_CHANCE:
			_pass_to(s, pp, it)
			return
	# Pass when pressed, or when someone is clearly better placed.
	var mate := _best_pass(m, s)
	if mate and s.had_t > 0.4:
		# #333: forced when one is right on him or coming at him; otherwise he carries it, and gives it up for a
		# clearly better placed mate after a look (the Rogue hangs on to it longer, the Cleric gives it sooner).
		var hold := 1.0 if m.practice else BotMind.habit(s, "hold", 1.0)
		var pressed := ahead and near_d < PASS_PRESSED / hold
		var better := s.had_t > PASS_LOOK * hold and m.rng.randf() < PASS_BETTER / hold \
				and _spot_value(m, mate) + _to_person(m, mate) > _spot_value(m, s) + 0.35
		if pressed or better:
			_pass_to(s, mate, it)
			return
	# Beat a defender right in front: the deke (X), as he comes into reach (#390: in Match.DEKE_BEAT_R it sells, and
	# going wide of him is slower; before, at 2.3 m, his stick check usually came first).
	if near and ahead and near_d < DEKE_AT and s.cooldown <= 0.0:
		var side := signf((near.pos - s.pos).dot(s.right()))
		it.move = (to_g.normalized() - s.right() * side * 1.2).normalized()
		it.check = true
		return
	# Skate up the ice toward the slot, round the defenders.
	var aim_at := g - Vector3(0.0, 0.0, sg * 7.0)
	if absf(s.pos.z - g.z) < 9.0:
		aim_at = g - Vector3(clampf(s.pos.x, -2.5, 2.5), 0.0, sg * 5.0)
	var want := (aim_at - s.pos)
	want.y = 0.0
	want = want.normalized()
	for o in m.team_skaters(1 - s.team):
		var d := o.pos - s.pos
		d.y = 0.0
		var dl := d.length()
		if dl < 6.0 and d.dot(want) > 0.0:
			want -= (d / dl) * (6.0 - dl) / 6.0 * 1.3
	want = want.normalized()
	if not m.practice and s.forward().dot(want) > -0.5:
		want = s.forward().slerp(want, CARRY_EASE).normalized()   # #333: round a defender in one line, not left, right, left
	it.move = want
	it.sprint = s.stamina > 0.45 and dist > 14.0


## #360: a set goalie (Goalie set_t HOLD_SET and his level's react or more) and time (nobody within HOLD_OPEN), from MOVE_NEAR to SHOOT_RANGE
## out, the puck had under HOLD_T (times his "hold" habit: the Rogue holds longer): no shot yet. He carries it across the
## slot to the far side, HOLD_DEEP deeper, so the goalie has to move, and feeds when one is on (_feed's own rule).
static func _move_goalie(m: Match, s: Skater, it: Intent, dist: float, near_d: float) -> bool:
	if m.practice or dist < MOVE_NEAR or near_d < HOLD_OPEN or s.had_t > HOLD_T * BotMind.habit(s, "hold", 1.0):
		return false
	var gk := m.goalie(1 - s.team)
	if gk == null:
		return false
	var g := Rink.target_goal(s.team)
	var set_t := gk.set_t
	if gk.human >= 0:                  # (a person in goal: set_t is the AI goalie's; lined up and still counts as set)
		set_t = INF if Goalie.is_set(gk, Vector3(m.puck.pos.x - g.x, 0.0, m.puck.pos.z - g.z)) else 0.0
	if set_t < HOLD_SET + BotMind.level(m, s, "react"):
		return false
	var sg := Rink.attack_sign(s.team)
	var depth := (g.z - s.pos.z) * sg
	var side := -signf(s.pos.x) if absf(s.pos.x) > 1.5 else (signf(s.vel.x) if absf(s.vel.x) > 1.0 else 1.0)
	if s.had_t > FEED_LOOK and m.rng.randf() < FEED_CHANCE:
		var fed := _feed(m, s)
		if fed != null:
			_pass_to(s, fed, it)
			return true
	var to := Vector3(side * HOLD_ACROSS, 0.0, g.z - sg * maxf(depth - HOLD_DEEP, MOVE_NEAR - 1.0)) - s.pos
	to.y = 0.0
	it.move = to.normalized()
	it.sprint = false
	return true


## The Ranger's rocket (ticket 162, #198): armed (Skater.rocket_armed), she shoots it at the open side of the net
## (_shot_spot) from ROCKET_MAX in, with an angle and a lane (the goalie aside). Not armed, the cooldown ready, from
## ROCKET_MIN to ROCKET_MAX out with an angle and a lane: Y arms it, ROCKET_CHANCE a tick (she shoots it on a later tick).
static func _rocket_at(m: Match, s: Skater, it: Intent, dist: float, placed: bool) -> bool:
	if s.puck_ability() != "rocket" or not placed or s.had_t <= 0.15 or dist > ROCKET_MAX or not s.can_act():
		return false
	if not s.rocket_armed and (s.ability_cd > 0.0 or dist < ROCKET_MIN or m.rng.randf() >= ROCKET_CHANCE):
		return false
	var spot := _shot_spot(m, s)
	if not _lane_clear(m, s, s.blade(), spot, true):
		return false
	if s.rocket_armed:
		it.shoot = true
		it.power = 1.0
	else:
		it.ability = true
	it.target = spot
	return true


## The barbarian's blast (#160): charged, he shoots from the first good spot in range, lane or no lane (that's what
## it's for); not charged, in range (and a little more) with an opponent skater in his lane, now and then he charges
## it (Y with the puck), skating on at the net.
static func _blast_at(m: Match, s: Skater, it: Intent, dist: float, spot_ok: bool) -> bool:
	if s.puck_ability() != "blast" or not s.can_act():
		return false
	if s.blast:
		if dist < SHOOT_RANGE and spot_ok:
			it.shoot = true
			it.target = _shot_spot(m, s)
			it.power = 1.0
			return true
		return false
	if s.ability_cd > 0.0 or dist > SHOOT_RANGE + BLAST_RANGE or not spot_ok:
		return false
	var g := Rink.target_goal(s.team)
	if not _blast_target(m, s, s.blade(), g) or m.rng.randf() >= BLAST_CHANCE:
		return false
	it.ability = true
	var to_g := Vector3(g.x - s.pos.x, 0.0, g.z - s.pos.z)
	it.move = to_g.normalized()
	return true


## Whether the lane from `a` to `b` holds an opponent skater the blast would get at (#192): not a goalie, and not one
## in holy light (`Match.untouchable`, #177: the blast is only spent on him).
static func _blast_target(m: Match, s: Skater, a: Vector3, b: Vector3) -> bool:
	for o in m.skaters:
		if o.team == s.team or o.is_goalie() or Match.untouchable(o):
			continue
		if _seg_dist(o.pos, a, b) < LANE_CLEAR or _seg_dist(o.pos + o.vel * 0.3, a, b) < LANE_CLEAR:
			return true
	return false


## A pass to `mate` (#86: A, along the ice the way the bot chose): through his stick, led by where he's going.
static func _pass_to(s: Skater, mate: Skater, it: Intent) -> void:
	it.pass_held = true
	it.target = BotMind.pass_point(s, mate)[0]
	it.power = PASS_POWER


## The drop pass (#298): pressed by `near` from the front, a teammate coming up close behind who'd be first to the puck: now
## and then he leaves it for him and skates on (Match.drop_puck). Whoever of them is a person counts the same.
static func _drop_at(m: Match, s: Skater, near: Skater, it: Intent) -> bool:
	var sg := Rink.attack_sign(s.team)
	var f := s.forward()
	var at := s.blade()
	var z := at.z * sg
	if m.practice or s.had_t <= 0.4 or s.vel.dot(f) < DROP_RUN or z < -Rink.BLUE_Z:
		return false
	if (near.pos - s.pos).normalized().dot(f) < 0.5:
		return false
	if m.offside and not m.puck_in_zone(s.team) and z > Rink.BLUE_Z - 8.0:
		return false                       # #107: he'd be over the line before the puck
	var first := INF
	for o in m.team_skaters(s.team):
		var d := Vector3(o.pos.x - at.x, 0.0, o.pos.z - at.z)
		if o == s or not o.can_act() or o.tied_up() or d.dot(f) > -DROP_GAP \
				or d.length() > Match.DROP_NEAR or o.vel.dot(d) >= 0.0:
			continue
		first = minf(first, _reach_time(o, at))
	if first > DROP_SOON:
		return false
	for o in m.team_skaters(1 - s.team):
		if o.can_act() and _reach_time(o, at) < first + DROP_AHEAD:
			return false
	if m.rng.randf() >= DROP_CHANCE:
		return false
	it.pass_held = true
	it.target = at
	it.power = Match.DROP_POWER
	it.move = f
	return true


## About how long `o` needs to a puck lying at `at`, s: the distance but his reach, from his speed toward it now, pushing
## off at his class's push (a skater going away from it has to stop first).
static func _reach_time(o: Skater, at: Vector3) -> float:
	var d := Vector3(at.x - o.pos.x, 0.0, at.z - o.pos.z)
	var gap := maxf(d.length() - Match.PICK_BODY, 0.0)
	var v := o.vel.dot(d.normalized())
	var a := float(o.stats()["push"])
	return (-v + sqrt(v * v + 2.0 * a * gap)) / a


## Where a bot aims the Cleric's armed shot (#400): GUIDE_WIDE outside the post on the side _shot_spot picks (the one the
## goalie leaves more of), at a low corner's height, on the goal line. It leaves that way and curves in to the corner.
static func guided_spot(m: Match, s: Skater) -> Vector3:
	var g := Rink.target_goal(s.team)
	var side := signf(_shot_spot(m, s).x - g.x)
	if side == 0.0:
		side = 1.0
	return Vector3(g.x + side * (Rink.NET_W * 0.5 + GUIDE_WIDE), Match.GUIDE_LOW, g.z)


## The spot in the net to shoot at: the side the goalie leaves more of, low or high.
static func _shot_spot(m: Match, s: Skater) -> Vector3:
	var g := Rink.target_goal(s.team)
	var gk := m.goalie(1 - s.team)
	var best := Vector3.ZERO
	var best_gap := -INF
	for side in [-1.0, 1.0]:
		var corner := Vector3(side * (Rink.NET_W * 0.5 - 0.22 * Goalie.NET_GREW), 0.0, g.z)   # #102: as far in, for the net's width
		var to_c := (corner - s.pos).normalized()
		var to_k := (gk.pos - s.pos).normalized()
		var gap := absf(to_c.signed_angle_to(to_k, Vector3.UP))
		if gap > best_gap:
			best_gap = gap
			best = corner
	var high: bool = (s.id + int(m.score[0]) + int(m.score[1]) + int(m.clock)) % 3 == 0 or gk.state == Skater.State.BUTTERFLY
	best.y = Rink.NET_H - 0.35 if high else 0.18          # high: as far under the bar as ever (over a butterfly)
	# Bots aren't perfect: a little off the spot they picked (more from further out).
	var miss := (0.04 + 0.011 * s.pos.distance_to(g)) * float(m.wits[s.team].get("miss", 1.0))   # (#306: a tournament team's)
	best.x += m.rng.randf_range(-miss, miss)
	best.y = clampf(best.y + m.rng.randf_range(-miss, miss) * 0.6, 0.05, Rink.NET_H - 0.05)
	return best


static func _lane_clear(m: Match, s: Skater, a: Vector3, b: Vector3, skip_goalie: bool) -> bool:
	for o in m.skaters:
		if o.team == s.team or (skip_goalie and o.is_goalie()):
			continue
		if _seg_dist(o.pos, a, b) < LANE_CLEAR or _seg_dist(o.pos + o.vel * 0.3, a, b) < LANE_CLEAR:
			return false
	return true


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var ap := Vector3(p.x - a.x, 0.0, p.z - a.z)
	var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 1e-4), 0.0, 1.0)
	return (ap - ab * t).length()


## The teammate it would pass to (open, a clear lane, not behind it in its own end), or null. #360: the point man is a
## safety, not a target: a pressed carrier deep in the zone passes back to him when no other pass is on (or he is
## better placed anyway).
static func _best_pass(m: Match, s: Skater) -> Skater:
	var best: Skater = null
	var best_v := -INF
	var pm := point_man(m, s.team)    # #209: back to the point, from deep in the zone
	var forced := _open_by(m, s) < PASS_PRESSED
	var deep_in := s.pos.z * Rink.attack_sign(s.team) > Rink.BLUE_Z + 8.0 and forced   # and pressed
	var to_pm := false                # the point man open for the pressed carrier's pass back
	for o in m.team_skaters(s.team):
		if o == s or o.tied_up() or o.out_of_play():
			continue
		var d := o.pos.distance_to(s.pos)
		if d < PASS_NEAR or d > 28.0 * Rink.SCALE:
			continue
		# #107: icing on, from its own half: not to a teammate over the red line (missed, it ices)
		var sg := Rink.attack_sign(s.team)
		if m.icing and not m.practice and s.pos.z * sg < 0.0 and o.pos.z * sg > 0.0:
			continue
		if not (_lane_clear(m, s, s.blade(), o.blade(), false) if m.practice else BotMind.pass_ok(m, s, o, forced)):
			continue
		var v := _spot_value(m, o) + _to_person(m, o)
		if o == pm and deep_in and _open_by(m, o) > POINT_OPEN:
			to_pm = true                   # (the point's bonus waits: only when no other pass is on)
		elif v > best_v:
			best_v = v
			best = o
	if to_pm and (best == null or _spot_value(m, pm) + _to_person(m, pm) > best_v):
		return pm                      # (no other pass on, or he is better placed anyway)
	return best


## #396: the person mate `s` would feed now (PERSON_LOOK's rule), or null: none on the team, in practice, or none open.
## (Draws nothing from m.rng: bot-only matches play exactly as before.)
static func _person_pass(m: Match, s: Skater) -> Skater:
	if m.practice:
		return null
	var sg := Rink.attack_sign(s.team)
	var g := Rink.target_goal(s.team)
	var best: Skater = null
	var best_v := -INF
	for o in m.team_skaters(s.team):
		if o == s or o.human < 0 or o.tied_up() or o.out_of_play():
			continue
		var d := o.pos.distance_to(s.pos)
		if d < PASS_NEAR or d > 28.0 * Rink.SCALE or (o.pos.z - s.pos.z) * sg < -PERSON_BACK:
			continue
		if m.icing and s.pos.z * sg < 0.0 and o.pos.z * sg > 0.0:
			continue                                  # (#107: it would ice)
		if _open_by(m, o) < PERSON_OPEN or not BotMind.pass_ok(m, s, o, false):
			continue
		var to_g := Vector3(g.x - o.pos.x, 0.0, g.z - o.pos.z).normalized()
		var v := _spot_value(m, o) + _to_person(m, o)
		if v <= _spot_value(m, s) and o.vel.dot(to_g) < PERSON_RUN:
			continue
		if v > best_v:
			best_v = v
			best = o
	return best


## A bot looks for a person first (#333): so much on top of his place's worth.
static func _to_person(m: Match, o: Skater) -> float:
	return BotMind.PASS_PERSON if o.human >= 0 and not m.practice else 0.0


## The Ranger's habit (#333): a shot from further out than anyone, `range` m beyond SHOOT_RANGE, now and then with a lane.
static func _long_shot(m: Match, s: Skater, it: Intent, dist: float, placed: bool) -> bool:
	var more := BotMind.habit(s, "range", 0.0)
	if more <= 0.0 or m.practice or not placed or s.had_t < 0.3 or dist < SHOOT_RANGE or dist > SHOOT_RANGE + more:
		return false
	if m.rng.randf() >= BotMind.habit(s, "long", 0.0):
		return false
	var spot := _shot_spot(m, s)
	if not _lane_clear(m, s, s.blade(), spot, true):
		return false
	it.shoot = true
	it.target = spot
	it.power = 1.0
	it.shot_type = Match.WRIST
	return true


## How good a place this skater is in to score from: near the net, in front of it, and open.
static func _spot_value(m: Match, s: Skater) -> float:
	var g := Rink.target_goal(s.team)
	var d := Vector3(s.pos.x - g.x, 0.0, s.pos.z - g.z).length()
	var open := 99.0
	for o in m.team_skaters(1 - s.team):
		open = minf(open, o.pos.distance_to(s.pos))
	var central := 1.0 - clampf(absf(s.pos.x) / (10.0 * Rink.SCALE), 0.0, 1.0)
	return (1.0 - clampf(d / (30.0 * Rink.SCALE), 0.0, 1.0)) * 1.5 + central * 0.5 + clampf(open / 6.0, 0.0, 1.0)


## Dangles (#218): `s` carries the puck and an opponent's stick check is sweeping at it (STICK, in its first 60%, from
## within its reach + DANGLE_LOOK): now and then (DANGLE_CHANCE a tick) RB is tapped, one tick (the next tick's intent
## lets it go), the stick saying which: against a check from ahead, between the legs (a Rogue, LEGS_SHARE)
## or the toe drag (TOE_SHARE), else the puck across to the side away from the checker (or back, if it's there).
static func _dangle_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.rb_t >= 0.0 or not s.can_act() or m.phase != Match.Phase.PLAY or not m._dangle_ready(s) \
			or s.dangle == Skater.DANGLE_SHIELD:
		return false
	for o in m.team_skaters(1 - s.team):
		if o.state != Skater.State.STICK or o.state_t > Match.STICK_SWEEP * 0.6:
			continue
		if Vector2(o.pos.x - s.pos.x, o.pos.z - s.pos.z).length() > Match.poke_reach(o) + DANGLE_LOOK:
			continue
		if m.rng.randf() >= (DANGLE_CHANCE if m.practice else BotMind.level(m, s, "dangle")):   # (#306, #333)
			return false
		var over := (o.pos - s.pos).dot(s.right()) * s.stick_side    # the checker's side, forehand +
		var ahead := (o.pos - s.pos).dot(s.forward())
		var mv := Vector3.ZERO
		if ahead > 0.3 and absf(over) < 1.2 and Match.can_legs(s) and m.rng.randf() < LEGS_SHARE:
			mv = s.forward()                                      # between the legs
		elif ahead > 0.3 and m.rng.randf() < TOE_SHARE:
			mv = -s.forward()                                     # the toe drag
		else:
			var side := -signf(over) if absf(over) > 0.1 else (-1.0 if s.hand_f > 0.0 else 1.0)
			if side * s.hand_f > 0.3:
				side = -side                                      # already there: back across
			mv = s.right() * side * s.stick_side                  # the puck across
		it.move = mv
		it.backward = true
		if s.has_meta("bot_shield"):
			s.remove_meta("bot_shield")      # a tap, not the shield's hold
		return true
	return false


## The shield (#218): a heavy carrier (it pairs with the weight) with an opponent within PUCK_SHIELD_NEAR starts holding RB
## now and then (PUCK_SHIELD_CHANCE a tick) and holds it while one stays that close (Match puts the puck on the far side).
static func _shield_hold(m: Match, s: Skater, it: Intent) -> void:
	if s.rb_t < 0.0 and s.has_meta("bot_shield"):
		s.remove_meta("bot_shield")
	if Skater.weight_of(s.role) != "heavy":
		return
	var near := _nearest_opponent(m, s)
	var close := near != null and near.pos.distance_to(s.pos) < PUCK_SHIELD_NEAR
	var holding := s.rb_t >= 0.0 and bool(s.get_meta("bot_shield", false))
	if holding:
		it.backward = close or s.rb_t < Match.DANGLE_TAP + 0.05   # (held to the shield at least: not a tap)
		return
	if close and s.rb_t < 0.0 and s.dangle == 0 and s.can_act() and m.phase == Match.Phase.PLAY \
			and m.rng.randf() < PUCK_SHIELD_CHANCE:
		s.set_meta("bot_shield", true)
		it.backward = true

static func _nearest_opponent(m: Match, s: Skater) -> Skater:
	var best: Skater = null
	var bd := INF
	for o in m.team_skaters(1 - s.team):
		if o.state == Skater.State.DOWN or o.state == Skater.State.PINNED or o.out_of_play():
			continue
		var d := o.pos.distance_to(s.pos)
		if d < bd:
			bd = d
			best = o
	return best


# --- A teammate has it -----------------------------------------------------------------------------------------------

static func _support(m: Match, s: Skater, c: Skater, it: Intent) -> void:
	var g := Rink.target_goal(s.team)
	var sg := Rink.attack_sign(s.team)
	var side := -signf(c.pos.x) if absf(c.pos.x) > 1.0 else (1.0 if s.id % 2 == 0 else -1.0)
	# Places on the ice grow with the rink (Rink.SCALE, #56); the one by the net is the net's size and doesn't.
	var k := Rink.SCALE
	var deep := (g.z - c.pos.z) * sg < 18.0 * k
	var spots: Array
	if deep:
		spots = [Vector3(side * 5.5 * k, 0.0, g.z - sg * 7.5 * k), Vector3(side * (Rink.NET_W * 0.5 + 1.1), 0.0, g.z - sg * 3.2)]
		if Match.tip_reach(s) > 0.0:
			# the Monk (#173): in front of the net on the carrier's line to it, ready to tip his shot
			var line := Vector3(c.pos.x - g.x, 0.0, c.pos.z - g.z).normalized()
			spots[1] = Vector3(g.x, 0.0, g.z) + line * TIP_SPOT / maxf(absf(line.z), 0.5)
	else:
		var zf := clampf(c.pos.z + sg * 10.0 * k, -g.z + 4.0 * k, g.z - 6.0 * k) if sg > 0.0 \
				else clampf(c.pos.z + sg * 10.0 * k, g.z + 6.0 * k, -g.z - 4.0 * k)
		spots = [Vector3(side * 7.0 * k, 0.0, zf), Vector3(-side * 6.0 * k, 0.0, c.pos.z + sg * 4.0 * k)]
	var mates: Array = []
	for o in m.team_skaters(s.team):
		if o != c:
			mates.append(o)
	var mine: Vector3 = spots[0]
	if mates.size() == 2 and point_man(m, s.team) in mates:
		# #209: the other is at the point: the nearer of the two spots
		mine = spots[0] if s.pos.distance_to(spots[0]) <= s.pos.distance_to(spots[1]) else spots[1]
	elif mates.size() == 2:
		var other: Skater = mates[0] if mates[1] == s else mates[1]
		var mine_first := s.pos.distance_to(spots[0]) + other.pos.distance_to(spots[1]) \
			<= s.pos.distance_to(spots[1]) + other.pos.distance_to(spots[0])
		mine = spots[0] if mine_first else spots[1]
	_arrive(it, s, mine, 1.0)
	_ready_stance(m, s, c, it, mine)
	_ready_one_timer(m, s, it)


## A teammate's pass on its way: one-time it from in range.
static func _ready_one_timer(m: Match, s: Skater, it: Intent) -> void:
	var g := Rink.target_goal(s.team)
	if s.pos.distance_to(g) < 14.0 and (s.pos.z - g.z) * -Rink.attack_sign(s.team) > 1.5:
		var pk := m.puck
		var v := Vector3(pk.vel.x, 0.0, pk.vel.z)
		var coming := pk.loose() and pk.last_team == s.team and pk.last_touch != s.id and v.length() > 5.0 \
			and (pk.vel.normalized().dot((s.blade() - pk.pos).normalized()) > 0.9 or _off_pass(pk, v, s) < READY_LINE)
		if coming or (pk.holder >= 0 and m.skaters[pk.holder].team == s.team \
				and (m.skaters[pk.holder].charge_t >= 0.0 or m.skaters[pk.holder].pass_t >= 0.0)):
			it.shoot = true
			it.target = _shot_spot(m, s)
			it.power = BotMind.one_timer_power(m, s)
			it.face = BotMind.open_up(m, s)


## #360: by their net with our carrier near, he stands turned to the net, opened up to the puck (BotMind.open_up), the
## stick not yet back, settling within READY_NEAR of his spot: so he has faced it and seen the puck by the time a feed comes (BotMind.can_one_time).
static func _ready_stance(m: Match, s: Skater, c: Skater, it: Intent, spot: Vector3) -> void:
	if m.practice or s.human >= 0 or c.team != s.team:
		return
	var g := Rink.target_goal(s.team)
	if s.pos.distance_to(g) > READY_NET or (g.z - s.pos.z) * Rink.attack_sign(s.team) < FEED_OUT \
			or c.pos.distance_to(s.pos) > READY_CARRIER:
		return
	if Vector2(spot.x - s.pos.x, spot.z - s.pos.z).length() < READY_NEAR:
		it.move = Vector3.ZERO         # near enough: he settles there rather than chase a spot that moves with the puck
		it.sprint = false
	it.face = BotMind.open_up(m, s)


## #360: the mate to feed, or null: near their net and in front of it, ready (he has faced the net FEED_FACED, a person
## always), a lane past the defenders' bodies, a pass his level would risk, and the goalie made to turn FEED_TURN or more
## from the carrier to him. The best: the most turn, open, near the net, the Monk (his eyes) first.
static func _feed(m: Match, s: Skater) -> Skater:
	if m.practice:
		return null
	var g := Rink.target_goal(s.team)
	var sg := Rink.attack_sign(s.team)
	var best: Skater = null
	var bv := -INF
	var a := Vector3(s.blade().x - g.x, 0.0, s.blade().z - g.z)
	for o in m.team_skaters(s.team):
		if o == s or not o.can_act() or o.tied_up() or o.out_of_play():
			continue
		var far := o.pos.distance_to(g)
		var d := Vector2(o.blade().x - s.blade().x, o.blade().z - s.blade().z).length()
		if far > FEED_NET or (g.z - o.pos.z) * sg < FEED_OUT or d < FEED_MIN or d > FEED_MAX:
			continue
		var b := Vector3(o.blade().x - g.x, 0.0, o.blade().z - g.z)
		var turn := absf(a.signed_angle_to(b, Vector3.UP))
		if turn < FEED_TURN:
			continue
		if o.human < 0 and (float(BotMind.mind(m, o).get("faced", 0.0)) < FEED_FACED \
				or absf(Vector3(g.x - o.pos.x, 0.0, g.z - o.pos.z).signed_angle_to(Vector3(s.blade().x - o.pos.x, 0.0, s.blade().z - o.pos.z), Vector3.UP)) \
				> FEED_SEES + BotMind.habit(o, "wide", 0.0)):
			continue
		if not _feed_lane(m, s, o) or not BotMind.pass_ok(m, s, o, true):
			continue
		var v := minf(turn, 1.5) + 0.15 * minf(_open_by(m, o), 3.0) - 0.04 * far \
				+ (1.0 - BotMind.habit(o, "eyes", 1.0)) * FEED_EYES + _to_person(m, o)
		if v > bv:
			bv = v
			best = o
	return best


## No defender's body (or where it will be in 0.2 s) within FEED_BODY of the way from `s`'s blade to `o`'s, but its
## last FEED_END (his marker's) and the goalie.
static func _feed_lane(m: Match, s: Skater, o: Skater) -> bool:
	var a := s.blade()
	var b := o.blade()
	var whole := Vector2(a.x - b.x, a.z - b.z).length()
	var bb := a.lerp(b, clampf((whole - FEED_END) / maxf(whole, 0.01), 0.1, 1.0))
	for e in m.team_skaters(1 - s.team):
		if e.out_of_play() or e.state == Skater.State.DOWN:
			continue
		if _seg_dist(e.pos, a, bb) < FEED_BODY or _seg_dist(e.pos + e.vel * 0.2, a, bb) < FEED_BODY:
			return false
	return true


# --- They have it ----------------------------------------------------------------------------------------------------

static func _defend(m: Match, s: Skater, c: Skater, it: Intent) -> void:
	var own := Rink.own_goal(s.team)
	var sg := Rink.attack_sign(s.team)
	var team := m.team_skaters(s.team)
	# #209: the carrier outside our zone: our last man back plays goal side of him (_safety), the others as below.
	var safe := safety_man(m, s.team, c)
	if safe == s:
		_safety(m, s, c, it)
		return
	# Who presses: the nearest to the carrier.
	var order := team.duplicate()
	if safe != null:
		order.erase(safe)
	var was := int(m.bot_minds.get("press%d" % s.team, -1))     # #333: the one on him stays on him
	order.sort_custom(func(a: Skater, b: Skater) -> bool: return _press_d(a, c) - (BotMind.KEEP_PRESS if a.id == was else 0.0) \
			< _press_d(b, c) - (BotMind.KEEP_PRESS if b.id == was else 0.0))
	if order.size() > 1 and BotMind.left_it(m, order[0], c.pos, "leftman"):
		order.append(order.pop_front())                # #333: a person who isn't going: the next one presses
	if not m.practice and order.size() > 0:
		m.bot_minds["press%d" % s.team] = order[0].id
	var rank := order.find(s)
	if rank == 0:
		_press(m, s, c, it)
		return
	if safe != null and _backcheck(m, s, c, it):
		return                       # (no safety: the Ranger's rocket, or the carrier in our zone: the lane below first)
	if rank == 1 and safe == null:
		# #209: in the carrier's shooting lane, between him and our net
		var line := Vector3(c.pos.x - own.x, 0.0, c.pos.z - own.z)
		var out := clampf(line.length() * LANE_SHARE, LANE_MIN, LANE_MAX)
		var between := own + line.normalized() * out if line.length() > 0.5 else own + Vector3(0.0, 0.0, sg * 5.0)
		_arrive(it, s, between, 1.0)
		return
	# Mark the most dangerous other opponent (nearest our net), from the goal side.
	var mark: Skater = null
	var md := INF
	for o in m.team_skaters(c.team):
		if o == c:
			continue
		var d := o.pos.distance_to(own)
		if d < md:
			md = d
			mark = o
	if mark:
		var p := mark.pos + (own - mark.pos).normalized() * 1.6
		_arrive(it, s, p, 1.0)
	else:
		_arrive(it, s, own + Vector3(0.0, 0.0, sg * 8.0 * Rink.SCALE), 1.0)


## The backcheck (#360): carrier `c` outside our zone comes at our net; `s`, neither pressing him nor the last man, and
## not goal side of the man he marks (the trailer or the far-side man, _mark_of), sprints back to a spot goal side of
## that man on the inside (not _arrive: no glide, no stop). Once c is in our zone, `s` marks as before.
static func _backcheck(m: Match, s: Skater, c: Skater, it: Intent) -> bool:
	var sg := Rink.attack_sign(s.team)
	if m.practice or c.pos.z * sg < -(Rink.BLUE_Z + Match.BLUE_HALF) or s.human >= 0:
		return false
	var own := Rink.own_goal(s.team)
	var to_net := Vector3(own.x - c.pos.x, 0.0, own.z - c.pos.z)
	var vc := Vector3(c.vel.x, 0.0, c.vel.z).dot(to_net.normalized())
	if vc < BACK_COMING:
		return false
	var mark := _mark_of(m, c, own)
	if mark == null or (mark.pos.z - s.pos.z) * sg > BACK_AHEAD or s.pos.distance_to(mark.pos) < BACK_NEAR:
		return false
	var late := maxf(BotMind.level(m, s, "react") - float(BotMind.LEVELS[0]["react"]), 0.0)
	var to_own := Vector3(own.x - mark.pos.x, 0.0, own.z - mark.pos.z)
	var p := mark.pos + to_own.normalized() * minf(BACK_GAP, to_own.length() * BACK_SHARE) \
			+ Vector3(mark.vel.x, 0.0, mark.vel.z) * maxf(BACK_LEAD - late, 0.0)
	p.x = lerpf(p.x, own.x, BACK_INSIDE)
	it.move = _flat_to(s.pos, p)
	it.sprint = s.stamina > BACK_STAMINA
	it.stop = false
	it.backward = false
	return true


## The opponent of carrier `c`'s team, not him, nearest `own` (our net): the one to mark.
static func _mark_of(m: Match, c: Skater, own: Vector3) -> Skater:
	var mark: Skater = null
	var md := INF
	for o in m.team_skaters(c.team):
		if o == c:
			continue
		var d := o.pos.distance_to(own)
		if d < md:
			md = d
			mark = o
	return mark


## How far `s` is from pressing `c`: the distance (a heavy's to a light shorter: it hunts them, #75), or far for one
## out of play for a second (#63, #75).
static func _press_d(s: Skater, c: Skater) -> float:
	var d := s.pos.distance_to(c.pos) * (HUNT_PRESS if Skater.weight_of(s.role) == "heavy" and Skater.weight_of(c.role) == "light" else 1.0)
	return d - (FLURRY_PRESS if _is_monk(s) and s.ability_cd <= 0.0 else 0.0) + (100.0 if s.out_of_play() else 0.0)


## A Ranger (#198) carrying the puck further than RANGER_ROOM from `own` (our net), with her rocket ready or armed: a
## threat from out there (Match._rocket_shot's deadeye), so the presser closes on her flat out.
static func _ranger_threat(c: Skater, own: Vector3) -> bool:
	return c.puck_ability() == "rocket" and c.has_puck and (c.rocket_armed or c.ability_cd <= 0.0) \
			and Vector3(c.pos.x - own.x, 0.0, c.pos.z - own.z).length() > RANGER_ROOM


static func _press(m: Match, s: Skater, c: Skater, it: Intent) -> void:
	var spot := Mirrors.chase_spot(c, s)
	if spot != c.mirror_spot:
		_press_mirror(m, s, c, spot, it)
		return
	var own := Rink.own_goal(s.team)
	var goal_side := c.pos + (own - c.pos).normalized() * 0.8 + c.vel * 0.25
	if Skater.weight_of(s.role) == "heavy" and Rink.board_sd(c.pos) > -(Match.PIN_NEAR + PIN_LOOK):
		# A heavy drives a carrier along the boards into them (#76): it comes at him from the ice side.
		goal_side = c.pos + Rink.board_normal(c.pos) * PIN_SIDE + c.vel * 0.25
	var d := c.pos - s.pos
	d.y = 0.0
	var dist := d.length()
	if dist > STEP_GAP and not m.practice and _step_up(s, c):
		# #360: at our blue line, a carrier wide of the dots: close on him (no backing off), the stick when in reach
		it.move = _flat_to(s.pos, goal_side)
		it.stop = false
		return
	if not m.practice and not _ranger_threat(c, own) and _contain(m, s, c, it):
		return          # #412: a gap and the inside, not a charge
	if dist > 3.0:
		_arrive(it, s, goal_side, 1.0)
		it.sprint = dist > 8.0 and s.stamina > 0.3
		if _ranger_threat(c, own):
			# #198: a Ranger out at range gets no room: straight at her, flat out
			it.move = Vector3(goal_side.x - s.pos.x, 0.0, goal_side.z - s.pos.z).normalized()
			it.stop = false
			it.sprint = s.stamina > 0.1
		else:
			_gap_back(s, c, it)
		return
	it.move = d.normalized()
	var closing := (s.vel - c.vel).dot(d / maxf(dist, 0.01))
	if s.cooldown <= 0.0 and _hit_worth(s, c, d / maxf(dist, 0.01), dist, closing):
		it.body = true
	elif s.poke_cd <= 0.0 and _stick_reaches(m, s, c) and not Match.shield_blocks(c, s):
		it.check = true      # the stick check (#77), aimed at his puck (not into a shield's body, #218)
		it.move = _stick_at(s, m.puck.pos + (c.vel - s.vel) * STICK_LEAD)


## Stepping up at our blue line (#360): carrier `c` has just come in (no more than STEP_IN m inside it), wide of the end
## dots, and `s` is goal side of him: the presser closes on him rather than giving more ice.
static func _step_up(s: Skater, c: Skater) -> bool:
	var sg := Rink.attack_sign(s.team)
	var inside := -c.pos.z * sg - (Rink.BLUE_Z + Match.BLUE_HALF)
	return c.has_puck and inside >= 0.0 and inside <= STEP_IN and absf(c.pos.x) > Rink.END_DOT.x \
			and (c.pos.z - s.pos.z) * sg > 0.0


## The Sorcerer's mirrors (#163): `s` carries the puck into a defender close ahead; with the ability ready, now and
## then it presses Y (Mirrors.cast), the stick left, right or ahead at random (which spot she takes), skating on at the net.
static func _mirrors_at(m: Match, s: Skater, it: Intent, to_g: Vector3) -> bool:
	if s.puck_ability() != "mirrors" or s.ability_cd > 0.0 or not s.can_act() or s.mirror_t >= 0.0 \
			or m.phase != Match.Phase.PLAY or m.rng.randf() >= MIRRORS_CHANCE:
		return false
	var fwd := Vector3(to_g.x, 0.0, to_g.z).normalized()
	var side := Vector3(-fwd.z, 0.0, fwd.x)     # her right as she faces the net (Skater.right)
	var r := m.rng.randi() % 3
	it.move = fwd if r == 0 else (side if r == 1 else -side)
	if r != 0:      # #303: they stand twice as far out now: no side step into the boards
		var spot := s.pos + it.move * Mirrors.GAP
		if (Rink.keep_in(spot, Rink.SKATER_R)["pos"] as Vector3).distance_to(spot) > 0.3:
			it.move = fwd
	it.ability = true
	return true


## A defender pressing a carrier with mirrors up (#163) who guessed a mirror (Mirrors.chase_spot): it goes for that
## copy as it would the carrier, and checks it (the body check when it can, else the stick check at its puck).
static func _press_mirror(m: Match, s: Skater, c: Skater, spot: int, it: Intent) -> void:
	var at := Mirrors.spot_pos(c, spot)
	var d := at - s.pos
	d.y = 0.0
	var dist := d.length()
	if dist > 3.0:
		_arrive(it, s, at + c.vel * 0.25, 1.0)
		it.sprint = dist > 8.0 and s.stamina > 0.3
		return
	it.move = d.normalized()
	if s.cooldown <= 0.0 and dist < 2.4:
		it.body = true
	elif s.poke_cd <= 0.0:
		it.check = true
		it.move = _stick_at(s, m.puck.pos + (at - Vector3(c.pos.x, 0.0, c.pos.z)))


## Whether a stick check now would reach `c`'s puck (#77): it on his stick, in reach of `s` (Match.poke_reach) where it
## will be STICK_LEAD s from now, and not right under `s`.
static func _stick_reaches(m: Match, s: Skater, c: Skater) -> bool:
	if m.puck.holder != c.id or c.is_goalie():
		return false
	var at := m.puck.pos + (c.vel - s.vel) * STICK_LEAD - s.pos
	at.y = 0.0
	var more := Match.stick_r(s, c, m.puck.pos) - Match.STICK_R      # (#294: a deke toward him is in reach from further)
	return at.length() < Match.poke_reach(s) - 0.1 + more and at.length() > 0.4


## The left stick (Intent.move) that aims a stick check from `s` at `p` (#294): pushed all the way, straight at it.
static func _stick_at(s: Skater, p: Vector3) -> Vector3:
	var d := p - s.pos
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else s.forward()


## Whether a body check on `c` (at `dist` along `dir`, closing at `closing`) is worth it (#75): in reach and coming in
## fast (a heavy on a light: closer in, slower), not a light into a bigger skater coming at it head-on, and the
## tier Match.hit_tier would give at the expected contact (the lunge on top of its run) knocks the puck loose.
static func _hit_worth(s: Skater, c: Skater, dir: Vector3, dist: float, closing: float) -> bool:
	var hunt := Skater.weight_of(s.role) == "heavy" and Skater.weight_of(c.role) == "light"
	if dist >= (HUNT_REACH if hunt else 2.6) or closing <= (HUNT_CLOSING if hunt else HIT_CLOSING) - BotMind.habit(s, "hit", 0.0):
		return false
	if s.size() < c.size() and Skater.weight_of(s.role) == "light" and -c.vel.dot(dir) > HEAD_ON:
		return false
	return expected_tier(s, c, dir) >= (Match.Hit.STUMBLE if BotMind.habit(s, "hit", 0.0) > 0.0 else HIT_WANT) or expected_pin(s, c, dir) >= PIN_WANT


## The body check's tier (Match.Hit) `s` would expect lunging at `c` along `dir` now: its run plus the lunge (as
## Match._actions), against c's speed along dir (Match.hit_closing).
static func expected_tier(s: Skater, c: Skater, dir: Vector3) -> int:
	return Match.hit_tier(s, c, _expected_score(s, c, dir))


## How long a body check on `c` along `dir` now would pin it to the boards (#76; 0: no pin), as Match._hit would.
static func expected_pin(s: Skater, c: Skater, dir: Vector3) -> float:
	if not Match.pins(c, dir):
		return 0.0
	var score := _expected_score(s, c, dir)
	var tier := Match.hit_tier(s, c, score)
	return Match.pin_time(score) if tier >= Match.Hit.STUMBLE and tier <= Match.Hit.DOWN else 0.0


static func _expected_score(s: Skater, c: Skater, dir: Vector3) -> float:
	var lunge := clampf(s.vel.dot(dir) + Match.CHECK_LUNGE, Match.CHECK_MIN, Match.CHECK_MAX)
	var tv := c.vel.dot(dir)
	var closing := maxf(lunge - (tv if tv > 0.0 else tv * Match.TARGET_SHARE), 0.0)
	return Match.hit_score(s, c, closing)


# --- Loose puck ------------------------------------------------------------------------------------------------------

static func _loose(m: Match, s: Skater, it: Intent) -> void:
	var pk := m.puck
	if _meet_pass(m, s, it):
		return
	# #209: the point man chases only a loose puck near him (keeping it in at the line); further, he holds the point
	var pm := point_man(m, s.team)
	var left := m.dropper()             # #298: left there with a drop pass, for anyone but him, the point man too
	var keep := pm != null and (Vector2(pk.pos.x - pm.pos.x, pk.pos.z - pm.pos.z).length() < POINT_KEEP
			or (left != null and left.team == s.team))
	var fastest := _quickest_to_puck(m, s.team, null if keep else pm)
	if fastest != null and BotMind.left_it(m, fastest, pk.pos, "leftpuck"):
		fastest = _quickest_to_puck(m, s.team, null if keep else pm, fastest)   # #333: a person who isn't going: a bot goes
		if fastest == null:
			fastest = s
	if fastest != null and not m.practice:
		m.bot_minds["chase%d" % s.team] = fastest.id
	if _tip_wait(m, s, it):
		return
	if front_man(m, s.team) == s:
		_rebound_ready(m, s, it)        # #292
		if fastest != s:
			_net_front(m, s, it)
			return
	if fastest == s:
		if _hunt_loose(m, s, it):
			return
		var t := clampf(s.pos.distance_to(pk.pos) / maxf(s.top_speed(false), 1.0), 0.0, 1.2)
		var at := pk.pos + Vector3(pk.vel.x, 0.0, pk.vel.z) * t
		var kept := Rink.keep_in(at, 0.6)
		at = kept["pos"]
		var to := at - s.pos
		to.y = 0.0
		it.move = to.normalized() if to.length() > 0.2 else Vector3.ZERO
		it.sprint = s.stamina > 0.3 and to.length() > 6.0
		return
	if s == pm:
		_play_point(m, s, it)
		return
	if pk.last_team == s.team and fastest != null:
		_support(m, s, fastest, it)
	else:
		var own := Rink.own_goal(s.team)
		var sg := Rink.attack_sign(s.team)
		var spot := own + Vector3((-3.0 if s.id % 2 == 0 else 3.0), 0.0, sg * 7.0) * Rink.SCALE
		_arrive(it, s, spot.lerp(pk.pos, 0.25), 1.0)


## #360: a pass of ours on its way, meant for `s` (the pass's `to`, else the mate whose blade its line passes nearest): he
## skates the shortest way to put his blade on its line ahead of it (what gliding wouldn't make up), no stop, no sprint.
## His reaction to the puck leaving is BotMind.notice's, as for any puck changing hands.
static func _meet_pass(m: Match, s: Skater, it: Intent) -> bool:
	var pk := m.puck
	var v := Vector3(pk.vel.x, 0.0, pk.vel.z)
	if m.practice or not pk.loose() or pk.last_team != s.team or pk.last_touch == s.id or pk.shot_by >= 0 \
			or v.length() < MEET_SPEED or s.human >= 0:
		return false
	var mine := _off_pass(pk, v, s)
	if mine > MEET_GAP:
		return false
	var wm := BotMind.mind(m, s)
	var meant := int(wm.get("pass_to", -1)) if int(wm.get("pass_from", -1)) == pk.last_touch else -1   # (only while the passer was the last on it)
	if meant >= 0 and meant != pk.last_touch:
		if meant != s.id:
			return false
	else:
		for o in m.team_skaters(s.team):
			if o != s and o.id != pk.last_touch and _off_pass(pk, v, o) < mine:
				return false
	var w := v.normalized()
	var b := s.blade()
	var along := maxf((b - pk.pos).dot(w), 0.0)
	var at := pk.pos + w * along
	var sg := Rink.attack_sign(s.team)
	var line := Rink.BLUE_Z + Match.BLUE_HALF + LINE_TURN
	if m.puck_in_zone(s.team) and s.pos.z * sg > line and at.z * sg < line:
		at.z = line * sg               # (in their zone he meets it inside the line, not out over it)
	var gap := Vector3(at.x - b.x, 0.0, at.z - b.z)
	var eta := along / maxf(v.length(), 1.0)
	var run := gap - Vector3(s.vel.x, 0.0, s.vel.z) * minf(eta, MEET_LOOK)     # what is still missing if he only glides
	it.move = run.normalized() if run.length() > 0.2 else Vector3.ZERO
	it.stop = false
	it.sprint = false
	it.check = false
	it.body = false
	it.backward = false
	if pk.shot_by < 0:
		_ready_one_timer(m, s, it)     # by their net: the stick back as it comes (BotMind.swing times it, if he can)
	return true


## How far the moving puck's line passes from `o`'s blade, m (99 when it is going away from him).
static func _off_pass(pk: Puck, v: Vector3, o: Skater) -> float:
	var d := Vector3(o.blade().x - pk.pos.x, 0.0, o.blade().z - pk.pos.z)
	if d.dot(v) < 0.0:
		return 99.0
	return d.cross(v.normalized()).length()


## A heavy racing for a loose puck body checks a light racing it there (#75: "a heavy knocks down a light for an
## average impact"): the light skater in reach in front of it, near the puck, and the hit expected to knock it down.
static func _hunt_loose(m: Match, s: Skater, it: Intent) -> bool:
	if Skater.weight_of(s.role) != "heavy" or s.cooldown > 0.0:
		return false
	for o in m.team_skaters(1 - s.team):
		if Skater.weight_of(o.role) != "light" or not o.can_act() or o.pos.distance_to(m.puck.pos) > 3.0:
			continue
		var d := o.pos - s.pos
		d.y = 0.0
		var dist := d.length()
		if dist >= HUNT_REACH or dist < 0.3 or d.dot(s.forward()) <= 0.0:
			continue
		var dir := d / dist
		if (s.vel - o.vel).dot(dir) <= HUNT_CLOSING or expected_tier(s, o, dir) < Match.Hit.DOWN:
			continue
		it.move = dir
		it.body = true
		return true
	return false


## The team's skater who would get to the puck first (_puck_time), `skip` left out (#209: the point man),
## and whoever just dropped it there (#298: he can't take it, Match.dropper).
static func _quickest_to_puck(m: Match, team: int, skip: Skater = null, left_by: Skater = null) -> Skater:
	var best: Skater = null
	var bt := INF
	var left := m.dropper()
	for o in m.team_skaters(team):
		if o == skip or o == left or o == left_by or o.tied_up() or o.out_of_play() or o.state == Skater.State.FLURRY:   # (#302: a Monk mid-flurry can't go)
			continue
		var t := _puck_time(m, o)
		if not m.practice and o.human < 0:     # #333: the one going keeps going; the Druid's nose for a loose puck
			t -= BotMind.habit(o, "chase", 0.0) + (BotMind.KEEP_CHASE if int(m.bot_minds.get("chase%d" % team, -1)) == o.id else 0.0)
		if t < bt:
			bt = t
			best = o
	return best


static func _puck_time(m: Match, o: Skater) -> float:
	var t := o.pos.distance_to(m.puck.pos) / maxf(o.top_speed(false), 1.0)
	return t - o.vel.dot((m.puck.pos - o.pos).normalized()) * 0.08


# --- The point man (#209) --------------------------------------------------------------------------------------------

## Team `team`'s point man while it attacks (the puck on one of its skaters' sticks, or loose, POINT_EARLY before the
## offensive blue line or further in): of its skaters, not the carrier, not a person's, not out of play, the one
## nearest his spot (point_spot), a medium counting POINT_MEDIUM nearer, a heavy only when nobody else can (#292:
## POINT_HEAVY; three heavies: the nearest) and a Monk after them (#302: TIP_POINT). Nearest the spot keeps the
## one already there as play moves; the others re-pick by themselves. Null when it isn't attacking.
static func point_man(m: Match, team: int) -> Skater:
	if m.phase != Match.Phase.PLAY or m.practice:
		return null
	var pk := m.puck
	if pk.holder >= 0 and (m.skaters[pk.holder].team != team or m.skaters[pk.holder].is_goalie()):
		return null
	if pk.pos.z * Rink.attack_sign(team) < Rink.BLUE_Z - POINT_EARLY:
		return null
	var spot := point_spot(m, team, _fast(m, team), false)
	var best: Skater = null
	var bd := INF
	for o in m.team_skaters(team):
		if o.id == pk.holder or o.human >= 0 or o.out_of_play():
			continue
		var w := Skater.weight_of(o.role)
		var d := Vector2(o.pos.x - spot.x, o.pos.z - spot.z).length() \
				+ (POINT_HEAVY if w == "heavy" else (TIP_POINT if _is_monk(o) else (-POINT_MEDIUM if w == "medium" else 0.0)))
		if d < bd:
			bd = d
			best = o
	return best


## The point: POINT_IN inside the offensive blue line, toward the puck's side; against a faster team (`fast` 0-1,
## _fast) up to POINT_DEEP further out, and POINT_PRESSED more when `pressed` (our carrier pressed, or they'll get to a
## loose puck first).
static func point_spot(m: Match, team: int, fast: float, pressed: bool) -> Vector3:
	var z := Rink.BLUE_Z + Match.BLUE_HALF + POINT_IN - fast * (POINT_DEEP + (POINT_PRESSED if pressed else 0.0))
	var x := clampf(m.puck.pos.x * POINT_X, -POINT_X_MAX, POINT_X_MAX)
	return Vector3(x, 0.0, z * Rink.attack_sign(team))


## How much faster team `team`'s opponents are (0 even or slower, 1 their average sprint POINT_FAST or more above
## ours): a light team against a heavy one is 1, the usual line-ups against each other 0.
static func _fast(m: Match, team: int) -> float:
	var sp := [0.0, 0.0]
	for t in 2:
		var n := 0
		for o in m.team_skaters(t):
			sp[t] += float(o.stats()["sprint"])
			n += 1
		sp[t] /= maxf(n, 1.0)
	var mine: float = sp[team]
	var theirs: float = sp[1 - team]
	return clampf((theirs / maxf(mine, 1.0) - 1.0) / POINT_FAST, 0.0, 1.0)


## The point man's skating: to his spot (sprinting back out when he's well inside it). He drops further back against a
## faster team when our carrier is pressed or they'll beat us to a loose puck.
static func _play_point(m: Match, s: Skater, it: Intent) -> void:
	var pk := m.puck
	var fast := _fast(m, s.team)
	var pressed := false
	if fast > 0.0:
		if pk.holder >= 0:
			var near := _nearest_opponent(m, m.skaters[pk.holder])
			pressed = near != null and near.pos.distance_to(m.skaters[pk.holder].pos) < 3.2
		else:
			var them := _quickest_to_puck(m, 1 - s.team)
			var us := _quickest_to_puck(m, s.team)
			pressed = them != null and (us == null or _puck_time(m, them) < _puck_time(m, us))
	var spot := point_spot(m, s.team, fast, pressed)
	_hold_at(it, s, spot)
	it.sprint = (s.pos.z - spot.z) * Rink.attack_sign(s.team) > 6.0 and s.stamina > 0.3


## Skate to a spot and stay on it (#209): unlike _arrive, a hockey stop whenever he would slide past it, so a heavy
## doesn't circle round it. Since #324 one stop, timed to end on the spot and run to the end, and close in he pushes
## only as fast as he can glide in, so he doesn't push into the next stop (the stutter at the blue line).
static func _hold_at(it: Intent, s: Skater, p: Vector3) -> void:
	var to := Vector3(p.x - s.pos.x, 0.0, p.z - s.pos.z)
	var d := to.length()
	var v := Vector3(s.vel.x, 0.0, s.vel.z).length()
	if _stopping(s):
		it.stop = true          # one stop, to the end (#324)
		return
	if d < 1.0 and v < 2.0:
		return
	var toward := s.vel.dot(to / maxf(d, 0.01))
	var brake := float(Skater.STOP_DECEL.get(s.role, 15.0))
	if v > 2.0 and (toward * toward / (2.0 * brake) > d - HOLD_SHORT or toward < 0.0):
		it.stop = true          # (#324: when a stop from this speed ends on the spot, not 0.9 s out)
		return
	if d < HOLD_NEAR and toward > sqrt(2.0 * Skater.GLIDE_DRAG * maxf(d - 0.6, 0.0)) + 0.3:
		return                  # close, and carrying enough to glide in: no push into another stop (#324)
	it.move = to / maxf(d, 0.01) * clampf(d / 3.0, 0.35, 1.0)


## How far the nearest opponent skater is from `s`.
static func _open_by(m: Match, s: Skater) -> float:
	var open := INF
	for o in m.team_skaters(1 - s.team):
		if not o.out_of_play():
			open = minf(open, o.pos.distance_to(s.pos))
	return open


# --- The heavies (#292) ----------------------------------------------------------------------------------------------

## Team `team`'s net-front man while it has the puck or it's loose, from FRONT_EARLY short of centre ice in: of its
## heavies, not the carrier, the point man, a person's or out of play, the one nearest their net. At most one; the
## Monk before any heavy (#302, tip_man); null without either (everyone then plays as before).
static func front_man(m: Match, team: int) -> Skater:
	if m.phase != Match.Phase.PLAY or m.practice:
		return null
	var pk := m.puck
	if pk.holder >= 0 and (m.skaters[pk.holder].team != team or m.skaters[pk.holder].is_goalie()):
		return null
	if pk.pos.z * Rink.attack_sign(team) < -FRONT_EARLY:
		return null
	var g := Rink.target_goal(team)
	var pm: Skater = null
	var asked := false
	var best: Skater = tip_man(m, team)     # #302: the Monk
	if best != null:
		return best
	var bd := INF
	for o in m.team_skaters(team):
		if Skater.weight_of(o.role) != "heavy" or o.id == pk.holder or o.human >= 0 or o.out_of_play():
			continue
		if not asked:
			pm = point_man(m, team)
			asked = true
		var d := o.pos.distance_to(g)
		if o != pm and d < bd:
			bd = d
			best = o
	return best


## His spot: on the goalie's line to the puck, FRONT_GOALIE in front of it and never nearer the goal line's middle than
## FRONT_OUT (so outside the crease): the goalie reads a shot late through him. With the puck down by the goal line or
## behind it there is nothing to hide: the middle, a little to the far side, open for the pass out.
static func front_spot(m: Match, team: int) -> Vector3:
	var g := Rink.target_goal(team)
	var sg := Rink.attack_sign(team)
	var at := Vector3(m.puck.pos.x, 0.0, m.puck.pos.z)
	if (g.z - at.z) * sg < FRONT_LOW:
		return g + Vector3(-signf(at.x) * FRONT_ACROSS, 0.0, -sg * FRONT_OUT)
	var gk := m.goalie(1 - team).pos
	gk.y = 0.0
	var off := gk + (at - gk).normalized() * FRONT_GOALIE - g
	if off.length() < FRONT_OUT:
		off = off.normalized() * FRONT_OUT
	return g + off


static func _net_front(m: Match, s: Skater, it: Intent) -> void:
	var spot := front_spot(m, s.team)
	_hold_at(it, s, spot)
	it.sprint = s.pos.distance_to(spot) > 8.0 and s.stamina > 0.3
	if m.puck.holder >= 0:
		_ready_stance(m, s, m.skaters[m.puck.holder], it, spot)
	_ready_one_timer(m, s, it)
	var by := m.puck.shot_by
	if it.face == Vector3.ZERO and not m.practice and by >= 0 and by != s.id and m.skaters[by].team == s.team:
		var to_g := Rink.target_goal(s.team) - s.pos
		it.face = Vector3(to_g.x, 0.0, to_g.z).normalized()    # #360: a mate's shot on its way: square to the net, a rebound either side in view


## A loose puck near him in front of their net: he holds the shot, so it goes back at the net as he takes it.
static func _rebound_ready(m: Match, s: Skater, it: Intent) -> void:
	var g := Rink.target_goal(s.team)
	if s.pos.distance_to(g) < FRONT_SHOOT and (g.z - s.pos.z) * Rink.attack_sign(s.team) > 1.0 \
			and m.puck.pos.distance_to(s.pos) < FRONT_REBOUND:
		it.shoot = true
		it.target = _shot_spot(m, s)
		it.power = minf(BotMind.one_timer_power(m, s), 1.0 if m.practice else BotMind.habit(s, "put_back", BotMind.PUT_BACK))     # #343: a put-back is hardly more than a snap
		it.face = BotMind.open_up(m, s)


## A heavy without the puck body checks an opponent skater in front of him who will be in reach (SLAM_REACH): the carrier
## when the check would knock the puck loose or pin him (as _hit_worth, with no run-up needed: his weight does it), before
## any of the others; one without the puck only near it or a net, and only when the check would floor, burst or pin him;
## never while he is as near a loose puck himself (the puck first), and at a run (SLAM_RUN) not for a mere knockdown.
static func _slam(m: Match, s: Skater, it: Intent) -> bool:
	if Skater.weight_of(s.role) != "heavy" or s.cooldown > 0.0 or not s.can_act() or m.practice:
		return false
	var pk := m.puck
	var most := 0.0
	var way := Vector3.ZERO
	for o in m.team_skaters(1 - s.team):
		if o.tied_up() or o.out_of_play() or Match.untouchable(o) or o.state == Skater.State.DOWN or o.state == Skater.State.GETUP:
			continue
		var d := o.pos + (o.vel - s.vel) * SLAM_LEAD - s.pos
		d.y = 0.0
		var dist := d.length()
		if dist > SLAM_REACH or dist < 0.2 or d.dot(s.forward()) < 0.0:
			continue
		var dir := d / dist
		var tier := expected_tier(s, o, dir)
		var pinned := expected_pin(s, o, dir) >= PIN_WANT
		var worth := 0.0
		if o.has_puck:
			worth = 10.0 + tier if tier >= HIT_WANT or pinned else 0.0
		elif tier >= Match.Hit.DOWN or pinned:
			var od := o.pos.distance_to(pk.pos)
			var near := od < SLAM_PUCK or o.pos.distance_to(Rink.own_goal(0)) < SLAM_NET or o.pos.distance_to(Rink.own_goal(1)) < SLAM_NET
			var mine := pk.loose() and s.pos.distance_to(pk.pos) < od + 0.5
			var only_down := tier < Match.Hit.EXPLODE and not pinned and s.vel.length() > SLAM_RUN \
					and not (pk.loose() and od < SLAM_AT_PUCK)
			if near and not mine and not only_down:
				worth = float(tier)
		if worth > most:
			most = worth
			way = dir
	if most <= 0.0:
		return false
	it.move = way
	it.body = true
	return true


## A heavy with the puck behind their goal line (a rebound he followed in): a pass to a mate out in front, else he skates
## out wide of the post. (_carry's way to the slot leads through the net, and he stood there pushing at it.)
static func _from_behind(m: Match, s: Skater, it: Intent) -> void:
	var g := Rink.target_goal(s.team)
	var sg := Rink.attack_sign(s.team)
	var mate := _feed(m, s) if s.had_t > FEED_LOOK and not m.practice else null    # #360
	if mate == null:
		mate = _best_pass(m, s)
	if mate != null and s.had_t > 0.3 and (g.z - mate.pos.z) * sg > 2.0:
		_pass_to(s, mate, it)
		return
	var side := 1.0 if s.pos.x >= 0.0 else -1.0
	var post := Rink.NET_W * 0.5
	var to := Vector3(side * (post + 1.8), 0.0, g.z - sg * 2.5)
	if absf(s.pos.x) < post + 0.9:
		to = Vector3(side * (post + 2.2), 0.0, s.pos.z)      # still behind the net: out to the side first
	it.move = Vector3(to.x - s.pos.x, 0.0, to.z - s.pos.z).normalized()


## The shot from the point (#209): with the puck in the zone, near the blue line (within 7 m inside it) and no further
## than POINT_SHOT_FAR from the goal, `placed` (in front, an angle) and a lane: now and then a full-power shot
## (POINT_SHOT_CHANCE a tick with a teammate within POINT_SHOT_NET of the net in front of it, else POINT_SHOT_ALONE).
static func _point_shot(m: Match, s: Skater, it: Intent, dist: float, placed: bool) -> bool:
	var sg := Rink.attack_sign(s.team)
	if not placed or s.had_t < 0.25 or dist > POINT_SHOT_FAR or not m.puck_in_zone(s.team) \
			or s.pos.z * sg > Rink.BLUE_Z + 7.0:
		return false
	var g := Rink.target_goal(s.team)
	var screen := false
	for o in m.team_skaters(s.team):
		if o != s and not o.out_of_play() and o.pos.distance_to(g) < POINT_SHOT_NET and (g.z - o.pos.z) * sg > 0.5:
			screen = true
	if m.rng.randf() >= (POINT_SHOT_CHANCE if screen else POINT_SHOT_ALONE):
		return false
	var spot := _shot_spot(m, s)
	if not _lane_clear(m, s, s.blade(), spot, true):
		return false
	it.shoot = true
	it.target = spot
	it.power = 1.0
	var near := _nearest_opponent(m, s)
	it.shot_type = shot_type(s, dist, near.pos.distance_to(s.pos) if near else 99.0, screen)   # #217: a slap with time
	return true


## The shot a bot picks (#217): a snap off a pass or from close in, a slap from the point with nobody within SLAP_ROOM
## and a teammate in front of the net (`screen`), else a wrist shot.
static func shot_type(s: Skater, dist: float, near_d: float, screen: bool) -> String:
	if s.had_t < SNAP_HAD or dist < SNAP_NEAR:
		return Match.SNAP
	if dist >= SLAP_FAR and near_d >= SLAP_ROOM and screen:
		return Match.SLAP
	return Match.WRIST


## Team `team`'s last man back against carrier `c` (#209): while c is outside our defensive zone, our bot skater (not a
## person's, not out of play) nearest our end. Null once he's in our zone, or c is a Ranger threat (_ranger_threat).
static func safety_man(m: Match, team: int, c: Skater) -> Skater:
	var sg := Rink.attack_sign(team)
	if c.pos.z * sg < -(Rink.BLUE_Z + Match.BLUE_HALF) or _ranger_threat(c, Rink.own_goal(team)):
		return null     # (#198: a Ranger out at range is pressed flat out, not given room)
	var best: Skater = null
	for o in m.team_skaters(team):
		if o.human >= 0 or o.out_of_play():
			continue
		# (#333: the Paladin likes to stay home)
		if best == null or o.pos.z * sg - BotMind.habit(o, "home", 0.0) < best.pos.z * sg - BotMind.habit(best, "home", 0.0):
			best = o
	return best


## The last man back (#209): goal side of the carrier, SAFETY_GAP (more against a faster team, at most half the way)
## between him and our net, sprinting when he's up-ice of that; a stick check if the puck comes into reach.
static func _safety(m: Match, s: Skater, c: Skater, it: Intent) -> void:
	var own := Rink.own_goal(s.team)
	var to_net := Vector3(own.x - c.pos.x, 0.0, own.z - c.pos.z)
	var gap := minf(SAFETY_GAP + _fast(m, s.team) * SAFETY_FAST, to_net.length() * 0.5)
	var spot := c.pos + to_net.normalized() * gap + Vector3(c.vel.x, 0.0, c.vel.z) * 0.3
	_arrive(it, s, spot, 1.0)
	it.sprint = (s.pos.z - spot.z) * Rink.attack_sign(s.team) > 2.0 and s.stamina > 0.2
	_gap_back(s, c, it)
	if s.poke_cd <= 0.0 and _stick_reaches(m, s, c):
		it.check = true
		it.move = _stick_at(s, m.puck.pos + (c.vel - s.vel) * STICK_LEAD)


## Gap control (#216): `s`, defending against carrier `c`, skates backwards (Intent.backward, no sprint, no stop)
## while he's goal side of c in his own half, c is GAP_NEAR..GAP_FAR away coming at our net (GAP_COMING or more, no
## faster than s's backwards top speed + GAP_SLACK), s faces him within GAP_FACE, RB would keep him facing him (#344:
## GAP_SQUARE) and his skating takes him back toward our net. Facing him, he keeps his stick and body square to the carrier as he backs off.
static func is_gapping(s: Skater, c: Skater) -> bool:
	var own := Rink.own_goal(s.team)
	if s.pos.z * Rink.attack_sign(s.team) > 0.0 or s.human >= 0 or not c.has_puck:
		return false
	var to_net := Vector3(own.x - c.pos.x, 0.0, own.z - c.pos.z)
	var to_s := Vector3(s.pos.x - c.pos.x, 0.0, s.pos.z - c.pos.z)
	var d := to_s.length()
	if d < GAP_NEAR or d > GAP_FAR or to_net.length() < 1.0 or to_s.dot(to_net) <= 0.0:
		return false
	var coming := Vector3(c.vel.x, 0.0, c.vel.z).dot(to_net.normalized())
	if coming < GAP_COMING or coming > s.back_top() + GAP_SLACK:
		return false
	return absf(s.forward().signed_angle_to(-to_s, Vector3.UP)) <= GAP_FACE \
			and absf(s.back_way(Mirrors.spot_pos(c, 0) if Mirrors.up(c) else c.pos).signed_angle_to(-to_s, Vector3.UP)) <= GAP_SQUARE


static func _gap_back(s: Skater, c: Skater, it: Intent) -> void:
	if not is_gapping(s, c):
		return
	var own := Rink.own_goal(s.team)
	var to_net := Vector3(own.x - s.pos.x, 0.0, own.z - s.pos.z)
	if it.move.length() > 0.2 and it.move.dot(to_net) <= 0.0:
		return      # his spot is up-ice of him: he skates forwards to it as before
	it.backward = true
	it.sprint = false
	it.stop = false


## Containing a carrier (#412): `s` presses carrier `c`, who is in our zone coming at our net, and is goal side of him.
## Rather than charge he keeps a gap on the inside (CONTAIN_*): the spot on c's line to our net, CONTAIN_GAP m (less
## near the net) from him and a little toward the middle, led by c's velocity; matching c's velocity plus the way to
## that spot, backwards when that is in his backwards speed, else forwards. The hit or the stick check if c comes into
## reach on the way by. False (the usual press, closing) when c is pinned to the boards, slow, near the net, past him, or
## coming straight at him in the middle lane (he steps up).
static func _contain(m: Match, s: Skater, c: Skater, it: Intent) -> bool:
	var sg := Rink.attack_sign(s.team)
	if not c.has_puck or s.human >= 0 or c.pos.z * sg >= -(Rink.BLUE_Z + Match.BLUE_HALF):
		return false
	var own := Rink.own_goal(s.team)
	var to_net := Vector3(own.x - c.pos.x, 0.0, own.z - c.pos.z)
	var d_net := to_net.length()
	if d_net < CONTAIN_NET or Rink.board_sd(c.pos) > -CONTAIN_BOARDS:
		return false
	var way := to_net / d_net
	var cv := Vector3(c.vel.x, 0.0, c.vel.z)
	if maxf(cv.dot(way), -cv.z * sg) < CONTAIN_COMING:
		return false    # (coming at our net, or down the ice toward our goal line: going wide past it is that)
	var to_s := Vector3(s.pos.x - c.pos.x, 0.0, s.pos.z - c.pos.z)
	if to_s.dot(way) < CONTAIN_BEHIND:
		return false
	var heading := cv.normalized()
	var across := to_s - heading * to_s.dot(heading)     # how far c's way misses him
	if to_s.length() < CONTAIN_STEP and across.length() < CONTAIN_SQUARE and absf(c.pos.x - own.x) < CONTAIN_MIDDLE:
		return false    # coming straight at him: he steps up, the press as before (the stick, the hit; the deke beats it)
	var gap := minf(CONTAIN_GAP, maxf(d_net - CONTAIN_HOLD, 0.0) * CONTAIN_SHARE)
	var spot := c.pos + way * gap + cv * CONTAIN_LEAD
	spot.x += clampf((own.x - c.pos.x) / 3.0, -CONTAIN_INSIDE, CONTAIN_INSIDE)
	spot.y = 0.0
	var off := Vector3(spot.x - s.pos.x, 0.0, spot.z - s.pos.z)
	var want := cv + off * 2.0        # his velocity, plus the way to the spot in half a second
	var btop := s.back_top()
	it.stop = false
	it.sprint = false
	var side := want - way * want.dot(way)
	if side.length() <= btop * CONTAIN_SIDE and want.dot(way) > -0.5:
		it.move = want / btop if want.length() < btop else want.normalized()
		it.backward = true      # (no faster than his backwards top speed: the gap closes on a faster carrier)
	else:
		it.move = want / s.top_speed(false) if want.length() < s.top_speed(false) else want.normalized()
		it.backward = false     # (forwards, no faster than he needs: past the carrier's turn he'd be caught wide)
		it.sprint = (off.length() > CONTAIN_LATE or want.length() > s.top_speed(false)) and s.stamina > 0.2
	var dist := to_s.length()
	var at := -to_s / maxf(dist, 0.01)
	if dist < CONTAIN_NEAR and s.cooldown <= 0.0 and _hit_worth(s, c, at, dist, (s.vel - c.vel).dot(at)):
		it.body = true      # in reach and coming at him hard enough: the hit, as the press would
		it.move = at
		it.backward = false
	elif s.poke_cd <= 0.0 and _stick_reaches(m, s, c) and not Match.shield_blocks(c, s):
		it.check = true
		it.move = _stick_at(s, m.puck.pos + (c.vel - s.vel) * STICK_LEAD)
	return true


# --- The class ability ----------------------------------------------------------------------------------------------

## The barbarian's bat swing (#63): when the ability is ready and an opponent skater who has the puck, or is near it,
## will be within reach SWING_LEAD s from now (both skating on as they go; he slows in the wind-up), he sometimes
## swings at him (SWING_CHANCE a tick): the swing faces the way the left stick points, so it points at him. Not with
## the puck, and never at a goalie.
static func _swing_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.ability() != "swing" or s.ability_cd > 0.0 or not s.can_act() or m.phase != Match.Phase.PLAY:
		return false
	var pk := m.puck
	var me := s.pos + s.vel * (SWING_LEAD * 0.6)
	for o in m.team_skaters(1 - s.team):
		if o.state == Skater.State.DOWN or o.state == Skater.State.PINNED or o.out_of_play() or Match.untouchable(o):
			continue      # (#177: nothing gets at one in holy light: not worth the ability)
		var near_puck := o.has_puck or Vector3(pk.pos.x - o.pos.x, 0.0, pk.pos.z - o.pos.z).length() < SWING_NEAR_PUCK
		if not near_puck:
			continue
		var d := o.pos + o.vel * SWING_LEAD - me
		d.y = 0.0
		if d.length() > Match.SWING_REACH or d.length() < 0.3:
			continue
		var now := o.pos - s.pos
		now.y = 0.0
		if now.length() > Match.SWING_REACH + 1.5 or d.normalized().dot(s.forward()) < 0.0:
			continue      # in front of him, not behind (he'd have to spin round first)
		if m.rng.randf() >= SWING_CHANCE:
			return false
		it.move = d.normalized()
		it.ability = true
		return true
	return false


## The Ranger's arrow (#115): when it's ready, at an opponent skater who has the puck (or is nearest a loose one within
## SWING_NEAR_PUCK) ARROW_MIN to ARROW_MAX away, roughly in front, with no teammate near the line, now and then
## (ARROW_CHANCE a tick). It aims where the target will be when the arrow gets there (the draw, then the flight) at
## the middle of its body (Intent.target). Never at a goalie.
static func _arrow_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.ability() != "arrow" or s.ability_cd > 0.0 or not s.can_act() or m.phase != Match.Phase.PLAY:
		return false
	var pk := m.puck
	for o in m.team_skaters(1 - s.team):
		if o.state == Skater.State.DOWN or o.state == Skater.State.PINNED or o.out_of_play() or Match.untouchable(o):
			continue      # (#177: nothing gets at one in holy light: not worth the ability)
		if not o.has_puck and (pk.holder >= 0 or Vector3(pk.pos.x - o.pos.x, 0.0, pk.pos.z - o.pos.z).length() > SWING_NEAR_PUCK):
			continue
		var now := Vector3(o.pos.x - s.pos.x, 0.0, o.pos.z - s.pos.z)
		var dist := now.length()
		if dist < ARROW_MIN or dist > ARROW_MAX or absf(s.forward().signed_angle_to(now, Vector3.UP)) > ARROW_CONE:
			continue
		var lead := Match.BOW_LOOSE + dist / Match.ARROW_SPEED
		var aim := o.pos + Vector3(o.vel.x, 0.0, o.vel.z) * lead + Vector3(0.0, Match.body_h(o) * 0.55, 0.0)
		var clear := true
		for f in m.team_skaters(s.team):
			if f != s and _off_line(s.pos, aim, f.pos) < ARROW_CLEAR:
				clear = false
				break
		if not clear or m.rng.randf() >= ARROW_CHANCE:
			return false
		it.target = aim
		it.ability = true
		return true
	return false


## The Sorcerer's freeze (#159): when it's ready and the puck is hers to freeze (Match.freeze_why: in play, in reach,
## not frozen or in a goalie's hold), now and then: FREEZE_CHANCE a tick on an opponent skater carrying it, or
## FREEZE_LOOSE_CHANCE on a loose puck when an opponent skater is within FREEZE_LOOSE_NEAR of it and nearer than she and
## her teammates. Never on her own team's puck.
static func _freeze_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.ability() != "freeze" or s.ability_cd > 0.0 or not s.can_act() or s.has_puck or m.phase != Match.Phase.PLAY:
		return false
	if m.freeze_why(s) != "":
		return false
	var pk := m.puck
	var chance := 0.0
	if pk.holder >= 0:
		var c := m.skaters[pk.holder]
		if c.team != s.team and not c.is_goalie():
			chance = FREEZE_CHANCE
	else:
		var mine := INF
		var theirs := INF
		for o in m.skaters:
			if o.is_goalie() or o.out_of_play():
				continue
			var d := Vector2(pk.pos.x - o.pos.x, pk.pos.z - o.pos.z).length()
			if o.team == s.team:
				mine = minf(mine, d)
			else:
				theirs = minf(theirs, d)
		if theirs <= FREEZE_LOOSE_NEAR and theirs < mine:
			chance = FREEZE_LOOSE_CHANCE
	if chance <= 0.0 or m.rng.randf() >= chance:
		return false
	it.ability = true
	return true


## The Paladin's smite (#123, #155): when it's ready and he hasn't the puck (#161: Y with it is the holy light, _holy_at),
## looking at where everyone will be at the strike (Match.SMITE_WINDUP from now, everyone skating on) and where the stick
## will land (Match.smite_spot_from, facing the way it turns to): an opponent skater (never a goalie, never one in holy
## light, #177) it can face that will be inside SMITE_KILL_IN of the kill ring (SMITE_CHANCE_KILL a tick: its head comes
## off); otherwise facing the one with the puck (or the middle of the crowd), two or more within SMITE_REACH of the
## reach, or one who has the puck, or the puck loose by him with an opponent in reach nearer it than any of his
## teammates (SMITE_CHANCE_*).
static func _smite_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.ability() != "smite" or s.ability_cd > 0.0 or not s.can_act() or m.phase != Match.Phase.PLAY:
		return false
	if s.has_puck and s.puck_ability() != "":
		return false     # Y with the puck is his holy light now (#161: _holy_at)
	var pk := m.puck
	var lead := Match.SMITE_WINDUP
	var me := s.pos + s.vel * (lead * 0.5)
	me.y = 0.0
	var reach := Match.SMITE_R * SMITE_REACH
	var side := float(s.stick_side)
	var foes: Array = []           # [skater, where it will be]
	for o in m.team_skaters(1 - s.team):
		if o.tied_up() or o.out_of_play() or Match.untouchable(o):
			continue      # (#177: the smite can't move one in holy light)
		var at := o.pos + o.vel * lead
		at.y = 0.0
		foes.append([o, at])
	# a head to take: face it and see whether it will be inside the kill ring
	for f in foes:
		var to: Vector3 = f[1] - me
		if to.length() < 0.2:
			continue
		var fw := to.normalized()
		var c := Match.smite_spot_from(me, fw, Vector3(-fw.z, 0.0, fw.x) * side)
		if c.distance_to(f[1]) <= Match.SMITE_KILL_R * SMITE_KILL_IN:
			if m.rng.randf() >= SMITE_CHANCE_KILL:
				return false
			it.move = fw
			it.ability = true
			return true
	# otherwise the crowd or the puck: which way it would face, then who that strike reaches
	var face := Vector3.ZERO
	var holder: Skater = null
	for f in foes:
		if (f[0] as Skater).has_puck:
			holder = f[0]
			face = f[1] - me
	if holder == null:
		for f in foes:
			if (f[1] - me).length() < Match.SMITE_R + 1.2:
				face += f[1] - me
	face.y = 0.0
	var fwd := face.normalized() if face.length() > 0.2 else s.forward()
	var cen := Match.smite_spot_from(me, fwd, Vector3(-fwd.z, 0.0, fwd.x) * side)
	var crowd := 0
	var free_it: Skater = null
	var loose_by := pk.holder < 0 and Vector2(pk.pos.x - s.pos.x, pk.pos.z - s.pos.z).length() < SMITE_NEAR_PUCK + Match.SMITE_R
	for f in foes:
		var o: Skater = f[0]
		if cen.distance_to(f[1]) > reach:
			continue
		crowd += 1
		if o.has_puck:
			free_it = o
		elif loose_by and free_it == null:
			var od := o.pos.distance_to(pk.pos)
			var mates_nearer := false
			for t in m.team_skaters(s.team):
				if not t.tied_up() and not t.out_of_play() and t.pos.distance_to(pk.pos) < od:
					mates_nearer = true
					break
			if not mates_nearer and od < SMITE_NEAR_PUCK + 1.0:
				free_it = o
	var chance := 0.0
	if crowd >= 2:
		chance = SMITE_CHANCE_CROWD
	if free_it != null and not s.has_puck:
		chance = maxf(chance, SMITE_CHANCE_PUCK)
	if chance <= 0.0 or m.rng.randf() >= chance:
		return false
	it.move = fwd
	it.ability = true
	return true


## The Paladin's holy light (#161): carrying the puck, it's ready and an opponent skater (not a goalie, on its feet) is
## within HOLY_NEAR coming at him at HOLY_CLOSING or more, or within HOLY_ELBOW: now and then (HOLY_CHANCE) it presses
## Y and skates on as _carry said.
static func _holy_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.puck_ability() != "holy_light" or not s.has_puck or s.ability_cd > 0.0 or s.holy() or not s.can_act() \
			or m.phase != Match.Phase.PLAY:
		return false
	var near := false
	for o in m.team_skaters(1 - s.team):
		if o.tied_up() or o.out_of_play():
			continue
		var d := s.pos - o.pos
		d.y = 0.0
		var dist := d.length()
		if dist > HOLY_NEAR:
			continue
		if dist <= HOLY_ELBOW or (o.vel - s.vel).dot(d / maxf(dist, 0.01)) >= HOLY_CLOSING:
			near = true
			break
	if not near or m.rng.randf() >= HOLY_CHANCE:
		return false
	it.ability = true
	return true


## The Druid's roots (#141, #156): when it's ready and without the puck, it looks down the line toward each opponent
## skater on its feet ROOTS_MIN to Match.ROOTS_LEN away (Match.roots_line, cut by the boards as the cast's is) and casts
## that way if the line would hold the puck carrier in its own half (ROOTS_CHANCE_CARRIER a tick) or an opponent a
## loose, moving puck from its own team is about to reach (the pass's path passes within ROOTS_PASS_OFF of it in the
## next ROOTS_PASS_LOOK s; ROOTS_CHANCE_PASS a tick); the best such line. The way is Intent.target: that opponent's middle (Match.roots_way).
static func _roots_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.ability() != "roots" or s.ability_cd > 0.0 or not s.can_act() or s.has_puck or m.phase != Match.Phase.PLAY:
		return false
	var pk := m.puck
	var pv := Vector3(pk.vel.x, 0.0, pk.vel.z)
	var passing := pk.holder < 0 and pv.length() > 5.0 and pk.pos.y < Match.PICK_HIGH
	var from := Vector3(s.pos.x, 0.0, s.pos.z)
	var best := 0.0
	var at := Vector3.ZERO
	for o in m.team_skaters(1 - s.team):
		if o.tied_up() or o.out_of_play() or o.rooted > 0.0:
			continue
		var now := Vector3(o.pos.x - s.pos.x, 0.0, o.pos.z - s.pos.z)
		var dist := now.length()
		if dist < ROOTS_MIN or dist > Match.ROOTS_LEN:
			continue
		var way := now / dist
		var held := m.roots_line(s.team, from, way, Match.roots_reach(from, way))
		var chance := 0.0
		for h in held:
			if h.has_puck and h.pos.z * Rink.attack_sign(s.team) < 0.0:
				chance = maxf(chance, ROOTS_CHANCE_CARRIER)
			elif passing and pk.last_team == h.team and h.rooted <= 0.0 \
					and _off_line(pk.pos, pk.pos + pv * ROOTS_PASS_LOOK, h.pos) < ROOTS_PASS_OFF:
				chance = maxf(chance, ROOTS_CHANCE_PASS)
		if chance > best:
			best = chance
			at = Vector3(o.pos.x, 0.0, o.pos.z)
	if best <= 0.0 or m.rng.randf() >= best:
		return false
	it.target = at
	it.ability = true
	return true


## The Rogue's smoke bomb (#174): ready, without the puck, and a teammate carries it in the zone within SMOKE_NET of the
## net they attack: now and then (SMOKE_CHANCE) it throws, the bomb landing SMOKE_OUT in front of that net toward the
## carrier (Intent.target), if that's within Match.SMOKE_RANGE of it.
static func _smoke_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.ability() != "smoke" or s.ability_cd > 0.0 or not s.can_act() or s.has_puck or m.phase != Match.Phase.PLAY:
		return false
	var pk := m.puck
	if pk.holder < 0 or pk.holder == s.id:
		return false
	var c := m.skaters[pk.holder]
	if c.team != s.team or c.is_goalie() or not m.puck_in_zone(s.team):
		return false
	var g := Rink.target_goal(s.team)
	var to_c := Vector3(c.pos.x - g.x, 0.0, c.pos.z - g.z)
	if to_c.length() > SMOKE_NET or to_c.length() < SMOKE_OUT + 1.0:
		return false
	var spot := g + to_c.normalized() * SMOKE_OUT
	if Vector2(spot.x - s.pos.x, spot.z - s.pos.z).length() > Match.SMOKE_RANGE or m.rng.randf() >= SMOKE_CHANCE:
		return false
	it.target = spot
	it.ability = true
	return true


## Whether an opponent skater (not a goalie, on its feet) is closing in on `c` (#161, #175): within Bot.HOLY_NEAR coming at
## him at HOLY_CLOSING or more, or within HOLY_ELBOW.
static func _closed_on(m: Match, c: Skater) -> bool:
	for o in m.team_skaters(1 - c.team):
		if o.tied_up() or o.out_of_play():
			continue
		var d := c.pos - o.pos
		d.y = 0.0
		var dist := d.length()
		if dist > HOLY_NEAR:
			continue
		if dist <= HOLY_ELBOW or (o.vel - c.vel).dot(d / maxf(dist, 0.01)) >= HOLY_CLOSING:
			return true
	return false


## The Cleric's shield (#175): ready, without the puck, and teammate `c` (not a goalie, not already in holy light)
## carries it within Match.SHIELD_RANGE of her with an opponent closing in on him: now and then (SHIELD_CHANCE) Y, with
## him as the target (Intent.target: Match.shield_target takes the teammate there). Her skating stays _support's.
static func _shield_at(m: Match, s: Skater, c: Skater, it: Intent) -> bool:
	if s.ability() != "shield" or s.ability_cd > 0.0 or not s.can_act() or s.has_puck or c == s or c.is_goalie() \
			or c.holy() or m.phase != Match.Phase.PLAY:
		return false
	if Vector2(c.pos.x - s.pos.x, c.pos.z - s.pos.z).length() > Match.SHIELD_RANGE or not _closed_on(m, c):
		return false
	if m.rng.randf() >= SHIELD_CHANCE:
		return false
	it.target = Vector3(c.pos.x, 0.0, c.pos.z)
	it.ability = true
	return true


## The Rogue's wrap-around (#283), carrying the puck with Y ready: once within WRAP_NET of the net he attacks he makes up
## his mind for this carry (WRAP_CHANCE, Match.wrap_plans): then, unless _carry has a shot or a pass for him, he skates
## down past the near post and in behind the net, and presses Y once he is going across behind it.
static func _wrap_at(m: Match, s: Skater, it: Intent) -> void:
	if s.puck_ability() != "sneak" or not s.can_act() or m.phase != Match.Phase.PLAY or s.ability_cd > 0.0:
		return
	var g := Rink.target_goal(s.team)
	if Vector2(s.pos.x - g.x, s.pos.z - g.z).length() > WRAP_NET:
		m.wrap_plans.erase(s.id)
		return
	if not m.wrap_plans.has(s.id):
		m.wrap_plans[s.id] = [m.rng.randf() < WRAP_CHANCE, 1.0 if s.pos.x >= 0.0 else -1.0]
	var plan: Array = m.wrap_plans[s.id]
	if not bool(plan[0]) or it.shoot or it.pass_held:
		return
	var sg := Rink.attack_sign(s.team)
	var near: float = plan[1]                        # the side he goes down on
	var deep := (s.pos.z - g.z) * sg
	it.ability = false
	it.check = false
	it.backward = false
	if deep > Wraparound.DEEP and s.vel.x * near < -Wraparound.MOVING and Wraparound.why_not(s) == "":
		it.ability = true
		m.wrap_plans.erase(s.id)
		return
	var post := Rink.NET_W * 0.5
	var to := Vector3(near * (post + 1.6), 0.0, g.z + sg * 0.9)
	if deep > 0.2:
		to = Vector3(0.0, 0.0, g.z + sg * Wraparound.LANE)
	it.move = Vector3(to.x - s.pos.x, 0.0, to.z - s.pos.z).normalized()
	it.sprint = false


## The Cleric's guided shot (#175, #198): carrying the puck GUIDE_MIN to GUIDE_FAR in front of the net (not from a
## sharp angle): armed (Skater.guide_armed), she shoots it now, aimed wide of the post on the side _shot_spot picks
## (guided_spot, #400; Match._guided_shot bends it into that low corner), at Match.GUIDE_POWER; not armed and ready, now and then
## (GUIDE_CHANCE) Y arms it instead of whatever _carry chose (she shoots it on a later tick).
static func _guided_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.puck_ability() != "guided" or not s.has_puck or not s.can_act() or s.had_t < 0.2 \
			or m.phase != Match.Phase.PLAY:
		return false
	if not s.guide_armed and s.ability_cd > 0.0:
		return false
	var g := Rink.target_goal(s.team)
	var depth := (s.pos.z - g.z) * -Rink.attack_sign(s.team)
	var dist := Vector2(s.pos.x - g.x, s.pos.z - g.z).length()
	if depth < 3.0 or dist < GUIDE_MIN or dist > GUIDE_FAR or absf(s.pos.x - g.x) > depth * 1.2 + 2.0:
		return false
	if not s.guide_armed and m.rng.randf() >= GUIDE_CHANCE:
		return false
	it.pass_held = false
	it.check = false
	it.target = guided_spot(m, s) if s.guide_armed else _shot_spot(m, s)
	if s.guide_armed:
		it.shoot = true
		it.power = Match.GUIDE_POWER
		it.ability = false
	else:
		it.shoot = false
		it.power = 0.0
		it.ability = true
	return true


## The Druid's penguin (ticket 164): when it's ready, with the puck, on its feet, from PENGUIN_FROM m before the
## offensive blue line in (Rink.BLUE_Z); _carry's intent stays as it is, Y on top.
static func _penguin_at(m: Match, s: Skater, it: Intent) -> void:
	if s.puck_ability() != "penguin" or s.ability_cd > 0.0 or not s.has_puck or not s.can_act() or s.penguin_t > 0.0 \
			or m.phase != Match.Phase.PLAY:
		return
	if s.pos.z * Rink.attack_sign(s.team) >= Rink.BLUE_Z - PENGUIN_FROM:
		it.ability = true


## How far `p` is from the stretch a -> b on the ice (INF past either end).
static func _off_line(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var u := ap.dot(ab) / maxf(ab.length_squared(), 0.001)
	if u < 0.0 or u > 1.0:
		return INF
	return (ap - ab * u).length()


## The block (#154): down on one knee (A held without the puck) in the lane of an opponent carrier set to shoot at its
## net: within BLOCK_SHOOTER of it, in front, facing it; the bot's middle within BLOCK_LANE of the line from his blade
## to the net's middle, BLOCK_NEAR to BLOCK_FAR from him, between him and the net. Down, it turns to him and stays
## BLOCK_MIN at least, and on while he still lines it up (BLOCK_HOLD at most) or his shot is in flight; then it lets go
## of A and gets up. (Bots shoot only through a clear lane, so against bots a kneeler mostly keeps a shot from coming;
## against a person winding up LT it is down in time to take it.)
static func _block_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.has_puck or m.phase != Match.Phase.PLAY:
		return false
	var pk := m.puck
	var down := s.state == Skater.State.BLOCK
	if down and (s.state_t < BLOCK_MIN or (pk.holder < 0 and pk.shot_by >= 0 and pk.last_team != s.team)):
		it.pass_held = true             # just down, or the shot is on its way: stay down, turned to the puck
		it.move = _flat_to(s.pos, pk.pos)
		return true
	if pk.holder < 0 or (not down and not s.can_act()):
		return false
	var c := m.skaters[pk.holder]
	if c.team == s.team or c.is_goalie():
		return false
	if down and s.state_t > BLOCK_HOLD:
		return false
	var own := Rink.own_goal(s.team)
	var to_net := Vector3(own.x - c.pos.x, 0.0, own.z - c.pos.z)
	var dn := to_net.length()
	var depth := (c.pos.z - own.z) * Rink.attack_sign(s.team)    # how far out in front of its goal line he is
	if dn > BLOCK_SHOOTER or depth < 1.0 or c.forward().dot(to_net / maxf(dn, 0.01)) < BLOCK_FACING:
		return false
	var d := Vector3(s.pos.x - c.pos.x, 0.0, s.pos.z - c.pos.z)
	var dc := d.length()
	if dc < BLOCK_NEAR or dc > BLOCK_FAR or d.dot(to_net) <= 0.0 or dc > dn:
		return false
	if _seg_dist(s.pos, c.blade(), own) > BLOCK_LANE:
		return false
	it.pass_held = true
	it.move = _flat_to(s.pos, c.pos)
	return true


static func _flat_to(a: Vector3, b: Vector3) -> Vector3:
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	return d.normalized() if d.length() > 0.05 else Vector3.ZERO


## Skate to a point and settle there (a hockey stop when arriving fast).
static func _arrive(it: Intent, s: Skater, p: Vector3, urgency: float) -> void:
	var kept := Rink.keep_in(p, 0.8)
	p = kept["pos"]
	var to := p - s.pos
	to.y = 0.0
	var d := to.length()
	var v := s.vel.length()
	if d < 1.2:
		return                  # there: glide the rest
	if _stopping(s) and s.vel.dot(to) > 0.0:
		it.stop = true          # a stop under way runs to the end (#324)
		return
	if v > 6.0 and d < v * 0.3 and s.vel.dot(to) > 0.0:
		it.stop = true          # coming in hot: a hockey stop
		return
	if d < v * 0.6 and s.vel.dot(to) > 0.0:
		return                  # glide in
	it.move = to / d * clampf(d / 3.0, 0.35, 1.0) * urgency


## The Monk's tips (#173): without the puck, within TIP_READY of their goal and in front of it, while a teammate carries
## the puck or a teammate's shot is in flight, he aims at the side of the net the goalie leaves open (Intent.target,
## Match.tip_aim: a teammate's shot passing his blade is tipped there). Not when the intent already has a target.
static func _tip_ready(m: Match, s: Skater, it: Intent) -> void:
	if Match.tip_reach(s) <= 0.0 or s.has_puck or s.is_goalie() or it.target != Vector3.ZERO \
			or m.phase != Match.Phase.PLAY:
		return
	var g := Rink.target_goal(s.team)
	if s.pos.distance_to(g) > TIP_READY or (s.pos.z - g.z) * -Rink.attack_sign(s.team) < 0.5:
		return
	var pk := m.puck
	var ours := (pk.holder >= 0 and m.skaters[pk.holder].team == s.team) \
			or (pk.holder < 0 and pk.shot_by >= 0 and m.skaters[pk.shot_by].team == s.team)
	if ours:
		it.target = _shot_spot(m, s)


# --- The Monk (#302) -------------------------------------------------------------------------------------------------

static func _is_monk(s: Skater) -> bool:
	return s.ability() == "flurry"


## The flurry (Y without the puck): ready, he presses it the moment its blade would reach an opponent carrier's puck
## (flurry_meets) and one of ours would then be first to it (_ours_after). One of theirs first: only in his own zone,
## to break the play up, or now and then (FLURRY_LOSE).
static func _flurry_at(m: Match, s: Skater, it: Intent) -> bool:
	if not _is_monk(s) or s.ability_cd > 0.0 or not s.can_act() or s.has_puck or m.phase != Match.Phase.PLAY:
		return false
	var pk := m.puck
	if pk.holder < 0 or pk.frozen > 0.0:
		return false
	var c := m.skaters[pk.holder]
	if c.team == s.team or c.is_goalie() or Match.untouchable(c) or Match.in_legs(c) or Match.shield_blocks(c, s):
		return false
	var meets := flurry_meets(m, s)
	if float(meets[0]) > FLURRY_SOON:
		return false
	var home := pk.pos.z * Rink.attack_sign(s.team) < -Rink.BLUE_Z
	if not _ours_after(m, s, meets[1], meets[2]) and not home and m.rng.randf() >= FLURRY_LOSE:
		return false
	it.ability = true
	return true


## Where the puck would be and go if he pressed Y now, both skating on as they are: [seconds until the flurry's blade
## meets it (INF: it wouldn't), the puck then, its velocity once knocked loose (Match._flurries)].
static func flurry_meets(m: Match, s: Skater) -> Array:
	var pk := m.puck
	var c: Skater = m.skaters[pk.holder] if pk.holder >= 0 else null
	var at := (m.blade_spot(c) if c != null else pk.pos) - s.pos
	at.y = 0.0
	var v := ((c.vel if c != null else pk.vel) - s.vel)
	v.y = 0.0
	if at.length() > 6.0:
		return [INF, Vector3.ZERO, Vector3.ZERO]
	var was := s.flurry_dir
	s.flurry_dir = s.forward()
	var t := Match.FLURRY_FROM
	var got := INF
	var hit := Vector3.ZERO
	var pop := Vector3.ZERO
	while t < Match.FLURRY_TO:
		var t2 := t + Match.DT * 0.5
		var a := Match.flurry_at(s, t)
		var b := Match.flurry_at(s, t2)
		var q := at + v * t2
		var near := Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		if near.distance_to(Vector2(q.x, q.z)) < Match.FLURRY_R * FLURRY_SURE:
			got = t2
			hit = s.pos + s.vel * t2 + q
			pop = ((b - a).normalized() * 0.6 + q.normalized() * 0.4).normalized() * Match.STICK_POP + (c.vel * 0.3 if c != null else Vector3.ZERO)
			break
		t = t2
	s.flurry_dir = was
	return [got, hit, pop]


## Would one of ours get first to a puck knocked loose at `at` going `v`? (The Monk is busy FLURRY_TIME, the carrier can't
## take it for half a second.)
static func _ours_after(m: Match, s: Skater, at: Vector3, v: Vector3) -> bool:
	var best := [INF, INF]
	for o in m.skaters:
		if o.is_goalie() or o.tied_up() or o.out_of_play():
			continue
		for k in 9:
			var t := 0.3 + 0.15 * k
			var p := at + v * t * 0.85
			p = Rink.keep_in(p, 0.3)["pos"]
			var late := 0.25 if o == s else (0.2 if o.id == m.puck.holder else 0.0)
			var op := o.pos + o.vel * (0.3 + late)
			var need := 0.3 + late + maxf(Vector2(p.x - op.x, p.z - op.z).length() - 1.0, 0.0) / o.top_speed(false)
			if need <= t or k == 8:
				best[o.team] = minf(best[o.team], maxf(need, t))
				break
	return best[s.team] < best[1 - s.team] - 0.1


## The way to their net he would win in a burst: where to skate now (Vector3.INF: none).
static func burst_lane(m: Match, s: Skater) -> Vector3:
	var g := Rink.target_goal(s.team)
	var sg := Rink.attack_sign(s.team)
	var left := (g.z - s.pos.z) * sg
	var ex := s.pos.x * 0.5
	var end := Vector3(signf(ex) * clampf(absf(ex), 2.0, 5.0), 0.0, g.z - sg * BURST_END)
	var best := s.pos.lerp(end, 0.5)        # straight at it
	var bt := _lane_time(m, s, best, end)
	if bt == INF:
		best = Vector3.INF
	for ahead: float in [0.5, 0.3]:
		for x: float in BURST_WIDE:
			var by := Vector3(clampf(s.pos.x * 0.5 + x, -Rink.HALF_W + 2.0, Rink.HALF_W - 2.0), 0.0, s.pos.z + sg * left * ahead)
			var t := _lane_time(m, s, by, end)
			if t < bt:
				bt = t
				best = by
	return best


## Seconds he needs from here by `by` to `end` in a burst, INF when one of theirs gets to him on the way.
static func _lane_time(m: Match, s: Skater, by: Vector3, end: Vector3) -> float:
	var a := Vector3(s.pos.x, 0.0, s.pos.z)
	var b := Vector3(by.x, 0.0, by.z)
	var d1 := a.distance_to(b)
	var d2 := b.distance_to(end)
	var way := (b - a) / maxf(d1, 0.01)
	var top := s.top_speed(s.stamina > 0.2) * (1.0 if s.bursting() else Match.MONK_BURST_SPEED)
	var v0 := maxf(s.vel.dot(way), 0.0)
	var turn := s.vel.angle_to(way) * 0.2 if s.vel.length() > 2.0 else 0.0
	var tau := top / (float(s.stats()["push"]) * Match.MONK_BURST_SPEED * 1.25)
	var foes: Array = []
	for o in m.team_skaters(1 - s.team):
		if not o.tied_up() and not o.out_of_play():
			foes.append(o)
	var t := 0.1
	while t < 5.0:
		var u := maxf(t - turn, 0.0)
		var d := top * u - (top - v0) * tau * (1.0 - exp(-u / tau))
		if d >= d1 + d2:
			return t
		var p := a.lerp(b, d / maxf(d1, 0.01)) if d < d1 else b.lerp(end, (d - d1) / maxf(d2, 0.01))
		for o: Skater in foes:
			var op := o.pos + o.vel * minf(t, BURST_LAG)
			var run := o.top_speed(true) * BURST_FOE * maxf(t - BURST_LAG, 0.0)
			if Vector2(p.x - op.x, p.z - op.z).length() < BURST_REACH + run:
				return INF
		t += 0.15
	return INF


## The burst (Y with the puck), BURST_FROM to BURST_FAR out: the moment there is a lane to their net he would win with it.
static func _burst_at(m: Match, s: Skater, it: Intent) -> bool:
	if s.puck_ability() != "burst" or not s.has_puck or s.ability_cd > 0.0 or s.bursting() or not s.can_act() \
			or m.phase != Match.Phase.PLAY or it.shoot or it.pass_held or it.check or (int(m.clock * 60.0) + s.id) % 4 != 0:
		return false            # (he looks every fourth tick: burst_lane is a lot of sums)
	var left := (Rink.target_goal(s.team).z - s.pos.z) * Rink.attack_sign(s.team)
	if left < BURST_FROM or left > BURST_FAR:
		return false
	var by := burst_lane(m, s)
	if by == Vector3.INF:
		return false
	it.ability = true
	it.move = Vector3(by.x - s.pos.x, 0.0, by.z - s.pos.z).normalized()
	it.sprint = true
	return true


## Bursting with the puck: he skates the lane, no pass and no shot on the way, then cuts across the front of the net, away
## from the side he came in on, and shoots from BURST_SHOT. A lane that closes: he plays on as any carrier.
static func _burst_run(m: Match, s: Skater, it: Intent, dist: float) -> bool:
	if not s.bursting():
		return false
	var g := Rink.target_goal(s.team)
	var sg := Rink.attack_sign(s.team)
	if (g.z - s.pos.z) * sg < 2.0:
		return false
	if s.burst_t < 0.1 or not s.has_meta("bot_cut"):
		s.set_meta("bot_cut", 0.0)
	var to: Vector3
	if dist < BURST_CUT:
		if float(s.get_meta("bot_cut")) == 0.0:
			s.set_meta("bot_cut", -signf(s.pos.x) if absf(s.pos.x) > 0.5 else (-1.0 if s.vel.x >= 0.0 else 1.0))
		to = Vector3(float(s.get_meta("bot_cut")) * BURST_CUT_X, 0.0, g.z - sg * BURST_CUT_Z)
		if dist < BURST_SHOT:
			it.shoot = true
			it.target = _shot_spot(m, s)
			it.power = 0.85
			it.shot_type = shot_type(s, dist, 9.0, false)
	else:
		to = burst_lane(m, s)
		if to == Vector3.INF:
			return false
	it.move = Vector3(to.x - s.pos.x, 0.0, to.z - s.pos.z).normalized()
	it.sprint = s.stamina > 0.05
	return true


## The Monk in front of their net for tips (front_man's answer before any heavy): his team has the puck, or it's loose,
## from TIP_EARLY short of the offensive blue line in. Never the carrier, the point man, a person's or one out of play; of
## more than one, the nearest the net. A heavy off the puck beside him takes the point.
static func tip_man(m: Match, team: int) -> Skater:
	if m.puck.pos.z * Rink.attack_sign(team) < Rink.BLUE_Z - TIP_EARLY:
		return null
	var pm: Skater = null
	var best: Skater = null
	var bd := INF
	for o in m.team_skaters(team):
		if o.id == m.puck.holder or o.human >= 0 or o.out_of_play():
			continue
		if not _is_monk(o):
			continue
		if pm == null:
			pm = point_man(m, team)
		var d := o.pos.distance_to(Rink.target_goal(team))
		if o != pm and d < bd:
			bd = d
			best = o
	return best


## A mate's shot on its way: he stays where he is, stick ready.
static func _tip_wait(m: Match, s: Skater, it: Intent) -> bool:
	if not _is_monk(s) or m.puck.shot_by < 0 or m.puck.shot_by == s.id \
			or m.skaters[m.puck.shot_by].team != s.team:
		return false
	var g := Rink.target_goal(s.team)
	if s.pos.distance_to(g) > TIP_READY or (g.z - s.pos.z) * Rink.attack_sign(s.team) < 1.0 \
			or m.puck.vel.dot(s.pos - m.puck.pos) <= 0.0:
		return false
	_hold_at(it, s, front_spot(m, s.team))
	_ready_one_timer(m, s, it)
	return true


## A mate with the puck in the zone and a lane to the Monk's blade in front of the net: now and then (TIP_FEED) a shot low
## at it, for him to tip or one-time.
static func _feed_tip(m: Match, s: Skater, it: Intent, dist: float) -> bool:
	if s.had_t < 0.2 or dist > TIP_FEED_FAR or dist < TIP_FEED_MIN or not m.puck_in_zone(s.team):
		return false
	var t := front_man(m, s.team)
	if t == null or t == s or not _is_monk(t) or not t.can_act() or t.pos.distance_to(front_spot(m, s.team)) > TIP_NEAR:
		return false
	var b := t.blade()
	if m.rng.randf() >= TIP_FEED and s.charge_t < 0.0:
		return false
	if not _lane_clear(m, s, s.blade(), b.lerp(s.blade(), 0.1), true):
		return false
	it.shoot = true
	it.target = Vector3(b.x, 0.05, b.z)
	it.power = TIP_FEED_POWER
	var near := _nearest_opponent(m, s)
	it.shot_type = shot_type(s, dist, near.pos.distance_to(s.pos) if near else 99.0, true)
	return true
