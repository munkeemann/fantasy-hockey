class_name Goalie
extends RefCounted
## The goalies. A goalie slides across its crease to stay between the puck and
## the net, at a limited speed, so moving the puck beats it: a pass across the slot and a one-timer arrive before it gets
## over. What stops the puck is where its body and limbs really are (#104, the owner: "goalies can try to make saves top
## right, bottom right, top left, bottom left, or "5 hole" by moving their limbs in that direction"): Match._saves
## sweeps the puck against its parts (`parts`: the torso, the two pads, the glove, the blocker and the stick's paddle,
## rectangles seen straight on), standing (STAND) or dropped in the butterfly (FLY). A save move (Move: the glove high
## on its left, the blocker high on its right, a pad kicked out low on either side, or the pads closed on the five-hole)
## swings one limb out that way over MOVE_OUT, holds it to MOVE_HOLD and brings it back over MOVE_BACK (`move_k`), and
## the others give way (a kicked pad drops the body; the five-hole drop opens the top corners). It can't start another
## until it's done, so a wrong guess is a goal. The AI picks its move toward where it reads the shot will cross it
## (`ai_move`), REACT (plus a little either way, READ_JITTER) after the shot and with READ_ERR of error in its read, so
## a quick shot from close in or one to a corner it misjudges still goes in. The glove catches (CATCH_MAX), the chest
## smothers a softer one (CHEST_MAX); the blocker and the pads only stop.
## With the puck behind its net (issue #1) it never turns round to the back boards: it drops low (the butterfly, a
## reverse-VH), hugs the post on the puck's side, keeps facing up-ice (turned at most POST_TURN toward the puck) and
## slides along the goal line to track the puck side to side, ready for a wraparound or a pass out front.
## A loose puck lying slow in front of it (a soft rebound, a dribbler; #7, the owner: "the goalie should try to cover the
## puck if they stop it and it is slow enough to be within reach") it goes for and covers: drops on it and holds it.
## A catch or a cover blows the whistle (Match.whistle): it holds the puck until the faceoff in its zone (#28).
## A shot on its way (#99, Sean: "if you aim the puck at the space between his foot and the goal it will go in 100% of
## the time, no matter how slow the puck is going or from how far away"): after REACT it slides to where the shot will
## cross its crease (`shot_line`) and squares up to it, facing back along the puck's path, instead of following the
## puck and turning to keep facing it (which turned its side to a puck sliding past its pad). Otherwise it faces out
## from the middle of its net toward the puck, so it never spins round as a puck goes by close. Its slide speed is the
## limit: a slow or far shot gives it time to get across, a hard one from close in beats it. From far out it reads every
## plain shot in time (#329; only the rocket and the guided shot still by a roll, `late_read`); a perfect one (Match.PERFECT) may send
## it the wrong way first (`fool_by`), so a long goal is earned on the meter, not rolled.
## Cutting the angle (#105, the owner: "goalies can move further out of the paint towards the shooter to cut off the angle
## where beneficial"): with an opponent carrying the puck in shooting range, it steps out along the line from the puck to
## the middle of its net (`cut_angle`), up to CUT_MAX, further the more that line is the threat: no further than it
## could get back from to face a pass across to an open shooter (the pass, his catch and shot against its slide), nor
## than it could track a carrier skating across, nor within CUT_GAP of him. So it shuffles back in as the carrier
## closes, skates by or passes (the puck no longer on his stick, it goes back to its usual depth).
## Reading the carrier (#356, the owner: "I'd prefer if the goalie tried to match or predict the skater like a human. Then the
## shooter can maybe play a mind game, slow down, and shoot the other direction"): it plays where the carrier's skating, as it
## saw it READ_SEE ago, will have the puck (`read_lead`), so it keeps up with steady skating; when he brakes or cuts back it
## slides on past him (`bitten`), not set and later on a shot to the side it left (`read_release`), then pushes back; when he
## stops dead it plants, set, and edges back. Speeding up gains on it as before; a second fake soon after: it goes with him.
## Out for a loose puck (#106, the owner: "goalies can exit the paint briefly to collect a puck that was shot down the
## ice. they choose to do this when no other players are near."): a loose puck sliding slow into its end that it would
## reach before any skater, an opponent with ROAM_SAFE to spare (`roam_plan`, times to reach along the puck's path), it
## skates out for (ROAM_SPEED, slower than any skater) and plays (`_play`, #352: leaves it dead for a teammate close by, else
## passes it to an open one, else clears it; a cover only in front of its net). Then it skates straight back
## (Match.goalie_roam 2). If an opponent closes in on the way out it turns back. A shot on its way ends all that.

# #102 (Sean: "the size of the goal and the size of the goalie are not right"): the net is 3.0 m wide (2.35 before) and
# both goalies are built one height (2.05 m: the head 1.2 times the crossbar, as in his photo) with wider pads and
# stance. Measured straight on with tools/skaters/goalie_cover.py (knight / troll): standing 0.70 / 0.73 m either side
# up to 1.86 m, butterfly 0.66 / 0.73 up to 1.45 m, the pads reaching 1.0-1.1 m either side along the ice. A wider net
# is, to the goalie, every shooter standing closer: the bots' hard shots just inside the posts went in nearly every
# time (save % 10). So it slides and reaches NET_GREW times faster and further, and plays OUT_MORE times further out
# from its goal line (the top of its crease, cutting the angle as an NHL goalie does): save % 78 (docs/DESIGN.md,
# "The net").
const NET_GREW := 3.0 / 2.35   # the net's width against #11's
const OUT_MORE := 1.45         # how much further out than before it plays in front of its net (Claude's tuning, #102)
const SPEED := 5.55 * NET_GREW # m/s across the crease (5.2 before #11's net; x1.07 with its width, then x NET_GREW)
const ACCEL := 32.0
# #363, Sean: "Give the goalie a reaction time of 0.2 seconds on all shots": REACT, REACT_SET, MOVE_REACT and
# MOVE_REACT_SET all 0.2 s (0.165, 0.08, 0.17, 0.08 before: a set goalie no longer reads quicker), READ_JITTER 0 (0.04).
const REACT := 0.2           # s before it slides to a shot (#99), unless set (#130: 0.17 before) ...
const REACT_SET := 0.2        # ... and when it was set as the shot left (#130)
# Set (#130, the owner: "reduce reaction time of goalies slightly ... we want to reward players for putting goalies in a
# position with little time to react"): a goalie that has been still across the puck's line (sliding slower than
# SET_SPEED across the line from the middle of its net to the puck; stepping out or back along it is fine) and squared
# to it (facing within SET_FACE) for SET_TIME as a shot leaves reads it quicker: REACT_SET and MOVE_REACT_SET. One
# still sliding or turning (a pass across, a deke, a rebound) reads it at REACT and MOVE_REACT. `set_t`, `ai_move`.
const SET_TIME := 0.3
# #227 (the owner: "Yes, fix it", the five-hole a 5 m snap scored every time): a set goalie with the puck within
# TIGHT_DIST of its net stands with its pads closed (`tight`): no five-hole in close, as a real goalie squeezes it shut.
# Further out, or moving, the 10 cm gap is there to shoot at.
const TIGHT_DIST := 8.0
const SET_SPEED := 1.0
const SET_FACE := 0.26        # rad (15 degrees)
# The goalie's parts (#104), seen straight on: {name: [x from, x to, y from, y to]}, x to its right, y up, metres from
# the middle of its skates. Standing they leave about the NHL's share of the net open, as the one box did before
# (issue #11; docs/DESIGN.md, "The net"); the glove is on its left (both goalies catch left: the clips hold it there).
# Sized for #102's wider net and wider goalies: x is 1.3 times the first sizes (the box went 0.54 to 0.72 m), except
# the pads, back to the first sizes (#150, Sean: "Reduce the size of the goalie's pads back to what it was before the
# rescaling of the goal net. Keep the speed the same."); the build's pads and stance went back with them.
# #196 (the owner: "keep the smaller pads and make the goalie more effective"): the pads stand 2 cm closer (the
# five-hole 10 cm, was 14), the same size.
const STAND := {
	"glove": [-0.83, -0.44, 0.70, 1.15], "blocker": [0.44, 0.75, 0.55, 1.00], "torso": [-0.44, 0.44, 0.55, 1.86],
	"pad_l": [-0.53, -0.05, 0.00, 0.62], "pad_r": [0.05, 0.53, 0.00, 0.62], "stick": [-0.20, 0.39, 0.00, 0.10],
}
const FLY := {                 # dropped in the butterfly (behind its net, covering): wide pads on the ice, lower
	"glove": [-0.98, -0.49, 0.50, 1.00], "blocker": [0.49, 0.88, 0.38, 0.82], "torso": [-0.49, 0.49, 0.38, 1.25],
	"pad_l": [-0.90, 0.00, 0.00, 0.38], "pad_r": [0.00, 0.90, 0.00, 0.38], "stick": [-0.20, 0.39, 0.00, 0.10],
}
enum Move { NONE, GLOVE, BLOCKER, PAD_L, PAD_R, FIVE }
const MOVE_NAMES := ["none", "glove", "blocker", "pad_l", "pad_r", "five"]   # (play logs, events)
# Each move's parts at full stretch (the parts it doesn't name stay where they stand). The glove and the blocker reach
# the top corners; a pad kicks out flat along the ice to the post, the body dropping that way; the five-hole drop
# closes the pads in the middle and brings the shoulders down. #196: the kick stretches to 1.30 m (1.15), a leg reaching
# the post: the pads keep their size, the goalie's reach grows.
const OUT := {
	Move.GLOVE: {"glove": [-1.27, -0.55, 0.70, 1.55], "torso": [-0.57, 0.39, 0.55, 1.86]},
	Move.BLOCKER: {"blocker": [0.55, 1.23, 0.62, 1.50], "torso": [-0.39, 0.57, 0.55, 1.86]},
	Move.PAD_L: {"pad_l": [-1.30, -0.05, 0.00, 0.45], "pad_r": [0.05, 0.50, 0.00, 0.50], "torso": [-0.57, 0.39, 0.45, 1.50],
		"glove": [-1.32, -0.52, 0.40, 0.90]},   # #196: down over the kicked pad, no slot between
	Move.PAD_R: {"pad_r": [0.05, 1.30, 0.00, 0.45], "pad_l": [-0.50, -0.05, 0.00, 0.50], "torso": [-0.39, 0.57, 0.45, 1.50],
		"blocker": [0.52, 1.32, 0.40, 0.85]},   # #196: the same on the blocker side
	Move.FIVE: {"pad_l": [-0.85, 0.02, 0.00, 0.42], "pad_r": [-0.02, 0.85, 0.00, 0.42], "torso": [-0.49, 0.49, 0.35, 1.30],
		"glove": [-0.94, -0.49, 0.52, 1.00], "blocker": [0.49, 0.86, 0.40, 0.84], "stick": [-0.26, 0.26, 0.00, 0.10]},
}
const MOVE_OUT := 0.07         # s from the start of a move to the limb all the way out ...
const MOVE_LEAD := 0.05        # #196: a read shot's move starts this long, plus MOVE_OUT, before the puck arrives
const MOVE_HOLD := 0.45        # ... held out until this long after the start ...
const MOVE_BACK := 0.2         # ... then back to the stance over this
const MOVE_SLIDE := [1.0, 0.6, 0.6, 0.35, 0.35, 0.3]   # of SPEED it can still slide during each move (none first)
const RECOVER := 0.3           # s into a move after which a new one can start (#130: for a rebound; before, only once
                               # the whole move, MOVE_HOLD + MOVE_BACK, was over. Shortening those instead let more
                               # rebounds in: the held limb covers many of them)
const MOVE_REACT := 0.2       # s after a shot before the AI starts its save move (#104's tuning to save % 75; #130:
                               # 0.175 before) ...
const MOVE_REACT_SET := 0.2   # ... when it was set as the shot left (#130) ...
const SCREEN_W := 0.45         # m: #196, a skater this close to the shot's line screens it (`screen`) ...
const SCREEN_NEAR := 6.0       # ... standing no further out than this from the goalie ...
const SCREEN_LATE := 0.05      # ... and the goalie, reading it as if moving, is this much later on top
# #400 (the owner: "Barbarian should have a bonus on his blast too, with a skater in front. because the defender is
# screening the goalies vision until he explodes."): a blast shot with one of the goalie's own skaters in its line to the
# goalie (`blast_screen`: SCREEN_W, at any distance out) is hidden until the blast, BLAST_LATE s (Puck.read_late, so it
# plants as for any late read), and read BLAST_ERR m worse (Puck.read_err, as through the Rogue's smoke; Match._let_go).
# Before, only the plain screen: SCREEN_LATE, and only within SCREEN_NEAR.
const BLAST_LATE := 0.25
const BLAST_ERR := 0.15
const READ_JITTER := 0.0      # ... give or take this, a fresh roll each shot
const READ_ERR := 0.12         # m: how far off the AI reads where the shot will cross it (the spread of a normal roll) ...
const READ_ERR_MOVING := 0.2   # ... when it wasn't set as the shot left (#130: still sliding or turning, it misreads more)
# A puck it can see coming that isn't a shot straight at it (#347, the owner: "A real nhl goalie would stop a shot on a 3
# second fixed path about 100% of the time"): the Cleric's guided shot read on its real way (`guided_path`), and any
# other loose puck on its way into the net (`going_in`: a pass at a corner, a puck off a body or the boards).
const PATH_STAND := 0.5        # m: it stands in a guided puck's way this far short of where it crosses the goal line ...
const PATH_TOP := 1.4          # ... or less, for one dropping in from above: where it has come down to this, in reach of his hands
# ... but misjudges where a puck that is still bending will cross (the owner: "have the goalie track curving shots but less
# accurately ... a very curvy shot close to the net to be hard to stop. But a shot from the opposite goal should be
# stoppable"): `curve_off`, metres across and up, re-read every tick, so his guess closes in on the puck as it comes.
const CURVE_MISS := 8.0        # m at most for each radian its way still has to turn to its corner, the way it turns ...
const CURVE_WATCH := 0.8       # ... 1/e of it left after he has watched it this long (s) ... (times this shot's share,
                               # Puck.curve_miss, drawn as it leaves)
const RIFT_MISS := 1.0         # ... the same for a shot whipped round a Riftweaver (#460): it bends less, and early
const IN_SPEED := 6.0          # m/s toward its goal line: a loose puck going in at this or more it reads like a shot ...
const IN_LATE := 0.05          # ... this much later (s): there was no shot to see leave
const IN_WIDE := 0.1           # m: past the post or over the bar by more than this, a puck isn't going in
const IN_TAKE := 1.0           # m: a skater this close to where the puck will pass him takes it first (a pass to a man
                               # in front of the net, not at it): the goalie plays him, not the pass
const HIGH_Y := 0.55           # m: the AI goes with a hand for a shot crossing it higher than this ...
const MIDDLE_X := 0.4          # ... unless it's this close to its middle (the chest takes it) ...
const FIVE_X := 0.23           # ... and with the pads closed for a low one this close to its middle
const CATCH_MAX := 33.0        # m/s: the glove catches a shot slower than this (any part a puck slower than 7) ...
const CHEST_MAX := 33.0        # ... and one into its chest (higher than CHEST_Y) slower than this is smothered there
const CHEST_Y := 0.85
# Rebounds (#130: 39% of bot goals came off them, mostly within 0.2 s from 3-4 m out to the side): a pad or the glove
# kicks the puck out this far to the side for every 1 out in front (0.6 before), the blocker this far to its right
# (1.3), keeping this share of the shot's speed (0.28): out toward the corners, less often onto a stick in the slot.
const REBOUND_SIDE := 1.2
const REBOUND_BLOCKER := 1.8
const BLOCKER_PUSH := 5.0      # m/s at least a puck leaves the stick hand with (#525): pushed away, never dead in front of it
const REBOUND_KEEP := 0.32
const READ_SIDE := 2.4         # #196: a save it read (its move under way as the puck reached it, not a reflex) turns the
const READ_KEEP := 0.27        # ... rebound this much wider and keeps less speed: reacting in time controls the rebound
const DEAD_KEEP := 0.08        # #196: a shot off the body or the stick's paddle keeps this share: it drops dead in front
const SMOTHER := 33.0          # m/s: #342, a shot slower than this it read and met with its body, at any height, it holds (the whistle):
                               # a low one dropped dead in front, right at the shooter coming in
const LOOSE_GROW := 0.15       # m: a puck that isn't a shot (a rebound, a pass) is stopped this much wider of its parts
const COVER_SPEED := 2.5       # m/s: a loose puck on the ice slower than this can be covered (#7) ...
const COVER_REACH := 1.1       # ... when it is this close to the goalie's middle (its body and a pad or glove) ...
const COVER_GO := 1.9          # ... and it goes for one this close, if the puck is in front of the net ...
const COVER_ZONE := 3.0        # ... no further than this from the middle of the goal line (the crease and a bit)
const BEHIND := 0.2            # m: a puck less than this far out in front of the goal line counts as behind the net
const POST_IN := 0.3           # m: hugging a post, its middle is this far inside the post
const POST_OUT := 0.35         # m: and this far out in front of the goal line
# The post (#352, the owner: "they get stuck in the corner", "do the dump-in and post fixes too"; Claude's numbers): with the
# puck in front of the goal line but low, it stands on the post on its side (POST_IN, POST_OUT), on its feet and facing
# the puck, never outside it (`low_spot`); higher up it comes off the post again, out on its line as before.
const POST_LOW := 0.4          # rad the puck is off the goal line (23 degrees): on the post up to here ...
const POST_HIGH := 0.8         # ... and from here (46 degrees) as far across as POST_WIDE allows, as before ...
const POST_WIDE := 0.3         # ... m outside the post
const POST_DEEP := 0.8         # of the way out its line to the puck would have it there: a little deeper, its inside leg
                               # against the post
const LATE_MAX := 0.2          # #99: the most likely it is to read a shot late (a hard one from far out; #270: 0.6
                               # before, when a late read seldom scored; 0.3-0.4 with `unread` took bot save % to 66) ...
const LATE_FAR := Vector2(6.0, 10.0)    # ... m from the net: never late from closer than the first, most from the second
                                        # (#270: 8-20 before: the hash marks hardly ever) ...
const LATE_FADE := Vector2(16.0, 24.0)  # ... #270: less again past the blue line, none from centre ice (the Ranger's rocket
                                        # is the shot from out there, #198) ...
const LATE_HARD := Vector2(16.0, 30.0)  # ... m/s: never late below the first, most from the second (#270: 18-34: a wrist
                                        # shot counts nearly in full)
const LATE_T := 0.36           # ... and how late, s on top of REACT before it slides to the shot (#196: 0.3 before
                               # its quicker reactions, which made a late read too short to matter) ...
const LATE_LEFT := 0.12        # ... #270: or later, so that it reads it no sooner than this before the puck gets there
                               # (from the blue line LATE_T alone left it time to slide across and save)
const LATE_CAP := Vector2(22.0, 0.08)   # #274 (Sean: "the goalie is not reacting at all when the shot comes from too
                               # far away"): from the first distance (m) out, a late read comes no later than its
                               # reaction (REACT) plus the second (s) before the puck gets there: late_cap. Before, a
                               # rocket from centre ice was read 0.1 s before it arrived, too late to move at all
# The perfect shots (#329; Match.PERFECT): from range the goalie may go the wrong way for one (`fool_by`). It moves at once,
# as for any shot, but to the far side of itself from where the puck is going, its limb too, till it sees it: the further out
# the sooner (s before the puck gets there), so from the blue line it often has time to come back. Never fooled by one at
# its body. Claude's numbers, set on tools/goalie_probe.gd --part=long --types=pwrist,pslap.
const FOOL := {Match.WRIST: 0.3, Match.SLAP: 0.44}   # the chance, at most ...
const FOOL_FROM := Vector2(9.0, 12.0)   # ... none from closer than the first (m from the net), all of it from the second
const FOOL_BODY := 0.45        # m: a shot crossing it closer than this to its middle fools nobody
const FOOL_WAY := Vector2(0.6, 1.0)     # how far over it goes the wrong way, of the way it should have gone
const FOOL_SEES := [Vector2(18.0, 0.1), Vector2(30.0, 0.8)]   # it sees it at most this long (y) before it arrives, by distance (x)
const POST_TURN := 0.5         # rad (about 29 degrees): the most it turns from up-ice toward the puck behind the net
# Cutting the angle (#105; Claude's numbers, see docs/DESIGN.md "Goalies"):
const CUT_MAX := 2.4           # m out from the middle of the goal line at most: to the crease's edge (2.35); 2.8 or
                               # more covers every shot and lifts save % to 83 (docs/DESIGN.md, "Goalies")
const CUT_NEAR := 4.0          # m: a carrier closer than this gets no step out (he would walk round it) ...
const CUT_FULL := Vector2(7.0, 12.0)    # ... the full step from the first to the second ...
const CUT_FAR := 16.0          # ... none from further out than this (time to get set again)
const CUT_GAP := 2.2           # m: it stays at least this far off the carrier
const CUT_PASS := 18.0         # m/s: the pass across it must get back from (a bot's pass is about 18) ...
const CUT_SHOT := 0.15         # ... s on top: the receiver's catch and shot (a one-timer goes at once)
const CUT_OPEN := 14.0         # m: an opponent this close to its net, in front of it, is a shooter a pass could reach
const CUT_LANE := 1.4          # m: a teammate this close to the pass's line blocks it (Bot.LANE_CLEAR)
const CUT_TRACK := 0.8         # of SPEED: it may need at most this to follow a carrier skating across
# Reading the carrier (#356; Claude's numbers, see docs/DESIGN.md "Goalies"): it plays where it thinks his skating will have
# the puck (`read_lead`), from how he skated a moment ago, so it keeps up with steady skating and slides on past him when he
# brakes or cuts back.
const READ_SEE := 0.2          # s: it sees his skating this long after it happens ...
const READ_OVER := 0.07        # ... as the mean over this long
const READ_LAG := 0.1          # s: and looks this far ahead of him: about what its own slide trails a moving spot by (step()'s x 8)
const READ_FAR := Vector2(9.0, 15.0)    # m from the net: all of it up to the first, none from the second
const READ_LOW := Vector2(1.5, 3.0)     # m out from the goal line: none nearer it than the first (round the net), all from the second
const READ_POST := 1.0         # m from the middle of the net: it is never led further across than this (the post is at 1.5)
const READ_AGAIN := 1.5        # s: it bites once; a second time this soon is a wiggle: it stops guessing and waits ...
const READ_DOUBT := 5.0        # ... this fast (a second), and starts again as fast
const READ_BIT := Vector2(0.08, 0.32)    # m he is short of where it thought: past the first it has bitten (not set), all of it at the second
const READ_WITH := 0.035       # s: going across with him it reads his shot this much sooner than one caught sliding ...
const READ_CLOSE := Vector2(5.5, 8.0)   # ... (m from the net: all of that up to the first, none from the second) ...
const READ_BITE := 0.045       # ... and having bitten, this much later ...
const READ_BITE_NEAR := Vector2(5.0, 7.0)   # ... (m from the net: READ_BITE_IN of that up to the first, all from the second:
const READ_BITE_IN := 0.0      # close in, sliding past is enough: with it, braking and shooting back went in 9 times in 10) ...
const READ_STOP := Vector2(0.1, 0.22)   # s: one who has stood still this long (under READ_STILL m/s; rolled between the two
                               # for each carrier, at most READ_SEE + READ_OVER) it sees has stopped, sooner than a
const READ_STILL := 0.5        # change of pace: it plants where it is (no further than its read had taken it) ...
const READ_SETTLE := 0.2       # ... and is back on his line this long (s) later: he stands still, it knows where he is ...
const READ_SET_V := 1.5        # ... sliding no faster than this (m/s across), set on the way (SET_SPEED otherwise). Planting
                               # after 0.1 s always, edging back at 0.4 m/s and set only under SET_SPEED, stop dead and
                               # shoot back went in 94% from 5 m; always planting this way, 20%
const READ_NEAR := Vector2(1.0, 0.3)    # with him: he goes across faster than the first (m/s), it is within the second of his line (m)
const READ_ROLL := 0.1         # ... both give or take this, on top of READ_JITTER
# Out for a loose puck (#106; Claude's numbers, see docs/DESIGN.md "Goalies"):
const ROAM_SPEED := 6.5        # m/s skating out and back (skaters: 9-11, 11-14 sprinting)
const ROAM_ACCEL := 14.0
const ROAM_START := 0.3        # s: getting going, on top of the skate there
const ROAM_R := 12.0           # m: it meets the puck no further than this from the middle of its goal line ...
const ROAM_CAGE := 1.0         # ... and this far clear of its net's cage (behind the goal line too: a rim, a dump-in)
const ROAM_PUCK := 10.0        # m/s: the puck no faster than this where it meets it
const ROAM_SAFE := 0.7         # s: it goes only when it gets there this much before any opponent could ...
const ROAM_KEEP := 0.35        # ... and turns back when that falls under this
const ROAM_REACH := 1.0        # m: the puck this close to its middle, it plays it
const ROAM_LEAVE := 6.0        # m: a teammate this close who gets there before any opponent: the puck is left for him
const ROAM_PASS := Vector2(5.0, 28.0)   # m: a teammate this far away with a clear lane gets a pass
const ROAM_HOME := 1.6         # m: skating back, it is home this close to its spot in the crease (or within CUT_MAX)
const ROAM_BACK_MAX := 6.0     # s: #328, skating back for longer than this it just takes up its stance (a belt: the longest
                               # way home, round a post, is about 3 s)
# Playing the puck (#352, the owner: "they don't handle the puck realistically on dump ins", "do the dump-in and post fixes
# too"; Claude's numbers, docs/DESIGN.md "Goalies"): an easy puck (`easy`) it stops dead at its feet, has it under control
# for SETTLE, and then (`_play`) freezes it only with an opponent close and only where a cover is allowed (coverable), else
# leaves it for a teammate, passes it where no opponent can step in front (`safe_lane`) or clears it (`clear_way`).
const EASY_SEEN := 0.8         # s: a puck along the ice on its way for this long is easy, if it comes slower than ...
const EASY_FAST := 28.0        # ... this (m/s): a dump from the red line, not a shot from in the zone
const EASY_SLOW := 7.0         # m/s: one slower than this is easy from anywhere (before #352 always held: the whistle)
const EASY_Y := 0.3            # m: along the ice
const FREEZE_T := 1.0          # s: an opponent could be at the puck this soon: it freezes it, or gets rid of it ...
const SETTLE := 0.3            # s: ... else it has the puck dead this long before it plays it ...
const WAIT_T := 1.5            # ... and up to this long with nobody to give it to and no opponent within WAIT_SAFE
const WAIT_SAFE := 2.0
const PASS_FAST := 22.0        # m/s: its hardest pass
const CLEAR_WAYS := [0.35, 0.55, 0.75, 0.95, 1.15]   # rad either side of straight up the ice: where it may clear it (never
                               # straight up the middle: that would slide into the other net)
const CLEAR_RIM := [1.75, 2.05]   # ... and round the end boards, when every one of those runs into its own cage
const CLEAR_STEP := 0.25       # m: a clear's path is checked this often for its own cage
const LEFT_R := 0.5            # m: #328, the puck it left for a teammate is that one till it has moved this far ...
const LEFT_RIVAL := 1.5        # s: ... and it doesn't go out for it again unless an opponent could be there this soon
const SKATER_START := 0.25     # s: a skater's turn and push before it skates to the puck at its sprint speed
# A person in goal (#103, the owner: "add a goalie mode where the user can play as the goalie"; person_step).
const HOLD_MAX := 3.0          # s a person's goalie may hold a caught puck before the whistle goes by itself
const PERSON_RANGE := 3.0      # m: how far from the middle of its goal line a person can take it ...
const PERSON_WIDE := 0.6       # ... and how far past either post (x), always in front of the goal line ...
const PERSON_AHEAD := 0.3      # ... by at least this much
const CLEAR_SPEED := 26.0      # m/s: LT's clear, a hard lifted puck up the ice ...
const CLEAR_LIFT := 0.22       # ... this many radians above the ice (about 13 degrees: under the glass, over sticks)
const PLAY_SPEED := 4.0        # m/s: A takes a loose puck slower than this within COVER_REACH onto the stick


static func step(m: Match, g: Skater, dt: float, it: Intent = null) -> void:
	g.state_t += dt
	if g.move_t >= 0.0:
		g.move_t += dt
		if g.move_t >= MOVE_HOLD + MOVE_BACK:
			g.move_t = -1.0
			g.save_move = Move.NONE
	# #103: a person's goalie (an intent with an aim ray: a person's camera) plays from their intent; without one (a
	# bot's goalie, a person gone or away online) the AI below plays it exactly as before.
	g.played = g.human >= 0 and it != null and it.aim != Vector3.ZERO
	if g.played:
		person_step(m, g, dt, it)
		return
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)        # +z for team 0: out from its net toward centre ice
	var p := seen_puck(m, g)                   # (#400: a Sorcerer's mirror's fake puck, while it guards that one)
	read_carrier(m, g, dt)
	if g.has_puck:
		g.hold_t += dt
		g.vel = Vector3.ZERO
		return
	if m.phase == Match.Phase.PLAY:
		_spot(m, g)
	if m.phase != Match.Phase.PLAY:
		m.goalie_roam[g.team] = 0
	elif _roam(m, g, dt):
		g.set_t = 0.0
		g.tight = false
		return
	var tgt: Vector3
	# #283: a Rogue wrapping round its net: it plays the puck behind its net, where it saw it a moment ago
	var lost := Wraparound.seen_x(m, g.team)
	if lost != INF:
		p = Vector3(lost, p.y, goal.z - out * 0.5)
	# (#352: wide of the net, only when it is really past the line: a hair in front, it stays on its feet on the post)
	var behind := (p.z - goal.z) * out <= (BEHIND if absf(p.x - goal.x) < Rink.NET_W * 0.5 else 0.0)
	var go := m.phase == Match.Phase.PLAY and coverable(m, g, COVER_GO)
	if go and m.goalie_left[g.team] != Vector3.INF:
		go = rival_in(m, g) < FREEZE_T                # #352: left for a teammate, unless an opponent comes for it
	if go and g.pos.distance_to(Vector3(p.x, 0.0, p.z)) < COVER_REACH:
		if not (g.state == Skater.State.SAVE and g.state_t < 0.2) and _at_puck(m, g, dt):
			return
	else:
		m.goalie_puck_t[g.team] = 0.0
	var line := {} if go or behind else shot_line(m, g)
	var cut := {} if go or behind or not line.is_empty() else cut_angle(m, g)
	if go:
		tgt = Vector3(p.x, 0.0, p.z) - (Vector3(p.x, 0.0, p.z) - goal).normalized() * 0.4   # its body over the puck
	elif not line.is_empty():
		tgt = line["at"]
		if m.puck.flight_t < m.puck.fool_t:
			tgt.x += m.puck.fool       # #329: where it thinks a perfect shot is going
	elif not cut.is_empty():
		tgt = cut["at"]
	elif not behind:
		var dir := Vector3(p.x, 0.0, p.z) + read_lead(m, g) - goal
		var dist := dir.length()
		dir /= maxf(dist, 0.01)
		tgt = goal + dir * home_depth(dist)
	else:
		var post_x := Rink.NET_W * 0.5 - POST_IN
		tgt = goal + Vector3(clampf(p.x, -post_x, post_x), 0.0, out * POST_OUT)
	if not line.is_empty():
		tgt.x = clampf(tgt.x, -Rink.NET_W * 0.5 - 0.3, Rink.NET_W * 0.5 + 0.3)
	elif not go and not behind:
		tgt = low_spot(p, tgt, goal, out)
	var want := (tgt - g.pos) * 8.0
	want.y = 0.0
	var top := SPEED * (float(MOVE_SLIDE[g.save_move]) if g.move_t >= 0.0 else 1.0)
	var settle: bool = not go and not behind and line.is_empty() and m.goalie_read[g.team].has("held")
	if settle and want.length() < 8.0 * 0.5:
		top = minf(top, READ_SET_V)     # #356: he has stopped: back to his line, set on the way
	if want.length() > top:
		want = want.normalized() * top
	var blind := not go and not behind and unread(m, g)
	if blind:
		# #270: a shot it hasn't read yet: no tracking the puck in flight. #274: it plants where it is (it saw the
		# release) instead of carrying on as it was: mid-slide it slid on away from a rocket from centre ice it then couldn't
		# reach (squaring up to the shooter instead let more in: it was still on its way back when it read the shot)
		want = Vector3.ZERO
	g.vel = g.vel.move_toward(want, ACCEL * dt)
	g.pos += g.vel * dt
	g.pos.y = 0.0
	var look := Vector3(p.x - goal.x, 0.0, p.z - goal.z)   # out from the net's middle toward the puck (#99)
	if not line.is_empty():
		look = line["face"]
	if blind:
		pass                   # (#270: and keeps its facing till it reads the shot)
	elif behind:
		var up_ice := atan2(0.0, out)
		var side := clampf((p.x - g.pos.x) / 1.5, -1.0, 1.0)
		g.facing = wrapf(rotate_toward(g.facing, up_ice + side * out * POST_TURN, 10.0 * dt), -PI, PI)
	elif look.length() > 0.2:
		g.facing = rotate_toward(g.facing, atan2(look.x, look.z), 10.0 * dt)
	g.stride = fmod(g.stride + dt * 1.6 * g.vel.length() / SPEED, 1.0)
	var to_p := Vector3(p.x - goal.x, 0.0, p.z - goal.z)
	# (#356: he has stopped and it knows where he is: squaring back up to him, it stays set up to READ_SET_V)
	g.set_t = g.set_t + dt if not behind and is_set(g, to_p, READ_SET_V if settle else SET_SPEED) else 0.0
	g.tight = g.set_t >= SET_TIME and to_p.length() < TIGHT_DIST
	if m.phase == Match.Phase.PLAY:
		ai_move(m, g)
	if g.move_t >= 0.0:
		return
	if g.state == Skater.State.CELEBRATE:
		return
	var low := behind and m.phase == Match.Phase.PLAY
	var want_state := Skater.State.BUTTERFLY if low else Skater.State.GOALIE
	if g.state != want_state:
		g.set_state(want_state)


## Out for a loose puck and back (#106). Returns true when it moved the goalie this tick (else step() goes on as usual).
static func _roam(m: Match, g: Skater, dt: float) -> bool:
	var mode: int = m.goalie_roam[g.team]
	var left: Vector3 = m.goalie_left[g.team]
	if left != Vector3.INF and m.puck.pos.distance_to(left) > LEFT_R:
		m.goalie_left[g.team] = Vector3.INF      # #328: somebody has had it
	if not shot_line(m, g).is_empty():
		m.goalie_roam[g.team] = 0                # a shot on its way: square up to it from wherever it is
		return false
	var plan := roam_plan(m, g)
	var by := mode == 1 and m.puck.loose() and m.puck.pos.y < 0.3 and m.puck.frozen <= 0.0 \
			and g.pos.distance_to(Vector3(m.puck.pos.x, 0.0, m.puck.pos.z)) < ROAM_REACH
	if by:
		pass                                     # #352: it's there: it plays it, whoever is coming
	elif mode == 1 and (plan.is_empty() or float(plan["rival"]) - float(plan["t"]) < ROAM_KEEP):
		mode = 2                                 # an opponent closing in, or the puck gone: back to the net
	elif mode != 1 and not plan.is_empty() and float(plan["rival"]) - float(plan["t"]) >= ROAM_SAFE \
			and (m.goalie_left[g.team] == Vector3.INF or float(plan["rival"]) < LEFT_RIVAL):   # #328: not the one it left
		mode = 1
		m.events.append({"kind": "goalie_out", "who": g.id, "pos": plan["at"]})
	m.goalie_back_t[g.team] = float(m.goalie_back_t[g.team]) + dt if mode == 2 else 0.0
	if float(m.goalie_back_t[g.team]) > ROAM_BACK_MAX:
		mode = 0                                 # #328: never out there for good, whatever held it up
		m.goalie_back_t[g.team] = 0.0
	m.goalie_roam[g.team] = mode
	if mode == 0:
		return false
	var goal := Rink.own_goal(g.team)
	var p := m.puck.pos
	var tgt: Vector3
	if mode == 1:
		if by:
			if not _at_puck(m, g, dt):
				g.vel = g.vel.move_toward(Vector3.ZERO, ROAM_ACCEL * dt)
				g.pos += g.vel * dt
				g.pos.y = 0.0
			return true
		m.goalie_puck_t[g.team] = 0.0
		tgt = plan["at"]
	else:
		var dir := Vector3(p.x, 0.0, p.z) - goal
		tgt = goal + dir.normalized() * home_depth(dir.length())
		if (g.pos.z - goal.z) * Rink.attack_sign(g.team) > 0.3 and (g.pos.distance_to(tgt) < ROAM_HOME or g.pos.distance_to(goal) < CUT_MAX):
			m.goalie_roam[g.team] = 0
			return false
	var to := _waypoint(g.pos, tgt, goal) - g.pos
	to.y = 0.0
	var want := to.normalized() * minf(ROAM_SPEED, to.length() * 4.0) if to.length() > 0.01 else Vector3.ZERO
	var was := g.vel.length()
	g.vel = g.vel.move_toward(want, ROAM_ACCEL * dt)
	g.pos += g.vel * dt
	g.pos.y = 0.0
	var look := Vector3(p.x - g.pos.x, 0.0, p.z - g.pos.z) if mode == 1 else g.vel
	if look.length() > 0.2:
		g.facing = rotate_toward(g.facing, atan2(look.x, look.z), 8.0 * dt)
	# The views skate it: the skater's clips (a goalie's look has them) by stride and push.
	if g.state != Skater.State.SKATE:
		g.set_state(Skater.State.SKATE)
	var sp := g.vel.length()
	g.push = clampf((0.9 if sp > was + 0.01 or sp < ROAM_SPEED * 0.8 else 0.25), 0.0, 1.0)
	g.stride = fmod(g.stride + dt * 1.4 * clampf(sp / ROAM_SPEED, 0.3, 1.0), 1.0)
	g.lean = 0.0
	return true


## Out for a loose puck (#106): should team g.team's goalie skate out for it? {} when not (no loose puck sliding slow
## in its end clear of its net, a shot or a puck going into its net, or it is not first to it), else
## {"at": where it meets the puck, "t": s until it gets there, "rival": s until the first opponent could, "mate": s until
## the first teammate could, "speed": the puck's speed there}. Times to reach: along the puck's path (ice friction,
## boards ignored: it is asked again every tick), each skater at its sprint speed after SKATER_START, the goalie at
## ROAM_SPEED after ROAM_START. Not in the crease (COVER_ZONE: there it covers a slow puck, #7). It goes only when no teammate gets there first; how much before any opponent is the
## caller's (ROAM_SAFE, ROAM_KEEP). Pure: a person's goalie (a later ticket) can ask it too.
static func roam_plan(m: Match, g: Skater) -> Dictionary:
	var pk := m.puck
	if m.phase != Match.Phase.PLAY or not pk.loose() or pk.in_goal >= 0 or pk.pos.y > 0.3 or g.has_puck:
		return {}
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var v := Vector3(pk.vel.x, 0.0, pk.vel.z)
	var sp := v.length()
	var p0 := Vector3(pk.pos.x, 0.0, pk.pos.z)
	if p0.distance_to(goal) > ROAM_R + sp * 2.5 + 2.0:
		return {}                                # nowhere near its end
	var u := v / sp if sp > 0.01 else Vector3.ZERO
	# The puck's path, every 0.1 s for 3 s: slowing on the ice, stopped once it stops or reaches the boards.
	var pts: Array = []
	var p := p0
	var s := sp
	for k in 31:
		pts.append([k * 0.1, p, s])
		var slow := (Puck.ICE_DRAG + Puck.AIR_DRAG * s * s) * 0.1
		var nxt := maxf(s - slow, 0.0)
		var np := p + u * (s + nxt) * 0.05
		if Rink.board_sd(np) > -0.3:
			break
		if (p.z - goal.z) * out > 0.0 and (np.z - goal.z) * out <= 0.05 and absf(np.x - goal.x) < Rink.NET_W * 0.5 + 0.2:
			return {}                            # going into its net (or at it): a save's, not a skate out
		if Rink.in_net(np + Vector3(0.0, Rink.PUCK_H, 0.0), goal) or _by_cage(np, goal) and (np.z - goal.z) * out < 0.0:
			break                                # into the cage's outside: it stops there (near enough)
		p = np
		s = nxt
	var best := {}
	var best_t := INF
	for pt in pts:
		var at: Vector3 = pt[1]
		if _by_cage(at, goal) or at.distance_to(goal) > ROAM_R or at.distance_to(goal) <= COVER_ZONE or float(pt[2]) > ROAM_PUCK:
			continue
		var tg := maxf(float(pt[0]), _path_len(g.pos, at, goal) / ROAM_SPEED + ROAM_START)
		if tg < best_t:
			best_t = tg
			best = {"at": at, "t": tg, "speed": pt[2]}
	if best.is_empty():
		return {}
	var rival := INF
	var mate := INF
	for o in m.skaters:
		if o.is_goalie() or o.out_of_play():
			continue
		var late := SKATER_START + (0.8 if o.tied_up() else 0.0)
		var top := o.top_speed(true)
		var first := INF
		for pt in pts:
			first = minf(first, maxf(float(pt[0]), maxf((o.pos - (pt[1] as Vector3)).length() - 0.6, 0.0) / top + late))
		if o.team == g.team:
			mate = minf(mate, first)
		else:
			rival = minf(rival, first)
	if mate <= best_t:
		return {}                                # a teammate's puck
	best["rival"] = rival
	best["mate"] = mate
	return best


## Is `p` too close to the net at `goal` to skate to (within ROAM_CAGE of its cage, or in front of it within
## ROAM_CAGE of the goal line between the posts: that's the crease's, #7)?
static func _by_cage(p: Vector3, goal: Vector3) -> bool:
	var out := -signf(goal.z)
	var ahead := (p.z - goal.z) * out
	return ahead < ROAM_CAGE and ahead > -Rink.NET_DEPTH - ROAM_CAGE and absf(p.x - goal.x) < Rink.NET_W * 0.5 + ROAM_CAGE


## Where to skate next from `a` toward `b` without going through the net: round the post on a's side when the straight
## line would cross the cage (one end behind the goal line, the other in front, both near the middle). #328 (Sean: "Goalie
## sometimes gets stuck beside the net when leaving"): outside the post, or at the corner on its own side of the line, it
## goes for the corner on the other side and is never sent back to the first (it used to be, 0.4 m on, for good).
static func _waypoint(a: Vector3, b: Vector3, goal: Vector3) -> Vector3:
	var out := -signf(goal.z)
	var aa := (a.z - goal.z) * out
	var ba := (b.z - goal.z) * out
	if (aa > 0.3) == (ba > 0.3):
		return b
	var wide := Rink.NET_W * 0.5 + Rink.GOALIE_R + 0.3
	var t := clampf(aa / maxf(aa - ba, 0.01), 0.0, 1.0)
	var cross_x := lerpf(a.x, b.x, t)              # where the line crosses the goal line
	if absf(cross_x - goal.x) > wide:
		return b
	var side := signf(a.x - goal.x) if absf(a.x - goal.x) > 0.2 else (signf(b.x - goal.x) if absf(b.x - goal.x) > 0.2 else 1.0)
	var near := Vector3(goal.x + side * wide, 0.0, goal.z + out * (0.5 if aa > 0.3 else -0.5))
	if absf(a.x - goal.x) >= wide - 0.1 or a.distance_to(near) < 0.4:
		return Vector3(goal.x + side * wide, 0.0, goal.z + out * (-0.5 if aa > 0.3 else 0.5))
	return near


## How far it skates from `a` to `b`, round the net when it has to.
static func _path_len(a: Vector3, b: Vector3, goal: Vector3) -> float:
	var w := _waypoint(a, b, goal)
	return a.distance_to(b) if w == b else a.distance_to(w) + w.distance_to(b)


## How soon an opponent could be at the puck (s), INF with none on the ice.
static func rival_in(m: Match, g: Skater) -> float:
	var at := Vector3(m.puck.pos.x, 0.0, m.puck.pos.z)
	var rival := INF
	for o in m.team_skaters(1 - g.team):
		if not o.out_of_play():
			rival = minf(rival, maxf(o.pos.distance_to(at) - 0.6, 0.0) / o.top_speed(true) + (0.8 if o.tied_up() else 0.0))
	return rival


## With a loose puck in reach (#352): an opponent close, it plays it at once; else it has it dead on the ice in front of
## it for SETTLE first, and waits up to WAIT_T for somebody to give it to while no opponent is near. Returns whether it
## played it.
static func _at_puck(m: Match, g: Skater, dt: float) -> bool:
	var rival := rival_in(m, g)
	if rival >= FREEZE_T:
		_dead(m, g)
		m.goalie_puck_t[g.team] = float(m.goalie_puck_t[g.team]) + dt
		if float(m.goalie_puck_t[g.team]) < SETTLE:
			return false
	return _play(m, g, rival, rival > WAIT_SAFE and float(m.goalie_puck_t[g.team]) < WAIT_T)


## The puck stopped dead on the ice where it is, the goalie's the last touch (it isn't picked up: a goalie never carries
## the puck).
static func _dead(m: Match, g: Skater) -> void:
	var pk := m.puck
	m._shot_touch(g, false)
	pk.vel = Vector3.ZERO
	pk.spin = 0.0
	pk.flight_t = 0.0
	pk.shot_by = -1
	pk.last_touch = g.id
	pk.last_team = g.team
	m.dead_by = g.id


## What it does with the puck at its feet (#106, #352), an opponent `rival` s away: frozen (the whistle) when he is within
## FREEZE_T and the puck is in front of its net (coverable: no covers further out); else left dead for a teammate close by
## who gets there first, passed to one no opponent can step in front of, or cleared (with `wait`, not yet: false). In
## front of its net it freezes it rather than clear it into an opponent. Then back to the net.
static func _play(m: Match, g: Skater, rival: float, wait := false) -> bool:
	var pk := m.puck
	var at := Vector3(pk.pos.x, 0.0, pk.pos.z)
	var may_cover := coverable(m, g, COVER_GO)
	var how := "cover" if rival < FREEZE_T and may_cover else ""
	var to := -1
	var aim := Vector3.ZERO
	var speed := 0.0
	if how == "":
		var near: Skater = null
		var open_v := -INF
		for o in m.team_skaters(g.team):
			if o.out_of_play() or o.tied_up():
				continue
			var d := o.pos.distance_to(at)
			var t := maxf(d - 0.6, 0.0) / o.top_speed(true) + SKATER_START
			if d < ROAM_LEAVE and t < rival - 0.3 and (near == null or d < near.pos.distance_to(at)):
				near = o
			if d < ROAM_PASS.x or d > ROAM_PASS.y or near != null:
				continue
			var sp := clampf(8.0 + 0.6 * d, Match.PASS_MIN, PASS_FAST)
			var lead := o.pos + o.vel * clampf(d / sp, 0.1, 0.6)
			var val := (lead.z - at.z) * Rink.attack_sign(g.team) - d * 0.2   # up the ice, not too far
			if val > open_v and Rink.board_sd(lead) < -0.5 and safe_lane(m, g, at, Vector3(lead.x, 0.0, lead.z), sp):
				open_v = val
				to = o.id
				aim = Vector3(lead.x, 0.0, lead.z)
				speed = sp
		if near != null:
			how = "leave"
			to = near.id
		elif to >= 0:
			how = "pass"
		elif wait:
			return false
		else:
			how = "clear"
			var way := clear_way(m, g, at)
			aim = way["way"]
			if may_cover and float(way["safe"]) < 0.0 and rival < WAIT_SAFE:
				how = "cover"
			elif float(way["safe"]) == -INF:
				how = "leave"                             # no way out but through its own net: it leaves it there
	m.events.append({"kind": "goalie_play", "who": g.id, "how": how, "to": to, "pos": pk.pos})
	m.goalie_puck_t[g.team] = 0.0
	if m.goalie_roam[g.team] != 0:
		m.goalie_roam[g.team] = 0 if how == "cover" else 2
	g.vel *= 0.3
	match how:
		"cover":
			_cover(m, g)
		"leave":
			_dead(m, g)
			m.goalie_left[g.team] = pk.pos
		"pass":
			g.facing = atan2(aim.x - g.pos.x, aim.z - g.pos.z)
			m.give_puck(g)
			m.release(g, aim, speed, false, to)
		"clear":
			g.facing = atan2(aim.x, aim.z)
			m.give_puck(g)
			clear_puck(m, g, aim)
	return true


## Can a pass along the ice from a to b at `speed` get there with no opponent able to step in front of it (#352): at
## every metre of it the puck is past before any of them could be there (as they skate, after SKATER_START), and it
## doesn't run into the goalie's own net?
static func safe_lane(m: Match, g: Skater, a: Vector3, b: Vector3, speed: float) -> bool:
	var goal := Rink.own_goal(g.team)
	var n := maxi(ceili(a.distance_to(b)), 1)
	for k in range(1, n + 1):
		var p := a.lerp(b, float(k) / n)
		var past := (goal.z - p.z) * Rink.attack_sign(g.team)
		if past > -0.2 and past < Rink.NET_DEPTH + 0.2 and absf(p.x - goal.x) < Rink.NET_W * 0.5 + 0.2:
			return false
		if _first_there(m, 1 - g.team, p) < a.distance_to(p) / (speed * 0.93):
			return false
	return true


## How soon one of team `team`'s skaters could have a stick or a body at `p` (s).
static func _first_there(m: Match, team: int, p: Vector3) -> float:
	var t := INF
	for o in m.team_skaters(team):
		if not o.out_of_play():
			t = minf(t, maxf(o.pos.distance_to(p) - 1.1, 0.0) / o.top_speed(true) + SKATER_START + (0.8 if o.tied_up() else 0.0))
	return t


## Which way to clear the puck from `a` (#352): CLEAR_WAYS either side of up the ice, hard and lifted (clear_puck), to
## the side boards and out of the zone; the way where an opponent is furthest from getting a stick or a body to it while
## it is low enough (under 1.2 m). Never a way into its own net's cage (its path checked every CLEAR_STEP); with every
## one of those blocked by it (the puck close behind it), round the end boards (CLEAR_RIM). {"way": that way, "safe": by
## how many s (below 0: somebody could; -INF: none clear of its cage)}.
static func clear_way(m: Match, g: Skater, a: Vector3) -> Dictionary:
	var best := _clear_best(m, g, a, CLEAR_WAYS)
	if float(best["safe"]) == -INF:
		var rim := _clear_best(m, g, a, CLEAR_RIM)
		if float(rim["safe"]) > -INF:
			best = rim
	return best


static func _clear_best(m: Match, g: Skater, a: Vector3, ways: Array) -> Dictionary:
	var out := Rink.attack_sign(g.team)
	var goal := Rink.own_goal(g.team)
	var best := {"way": Vector3(0.0, 0.0, out), "safe": -INF}
	var v := CLEAR_SPEED * cos(CLEAR_LIFT)
	var up := CLEAR_SPEED * sin(CLEAR_LIFT)
	var pad := 0.0 if _in_cage(goal, out, a, 0.3) else 0.3    # (from right beside it: only the cage itself)
	var dt := CLEAR_STEP / v
	var n := ceili(1.12 / dt)
	var every := maxi(int(round(0.08 / dt)), 1)
	for side in ([1.0, -1.0] if a.x >= 0.0 else [-1.0, 1.0]):
		for ang in ways:
			var way := Vector3(sin(ang) * side, 0.0, cos(ang) * out)
			var safe := 0.6
			for k in range(1, n + 1):
				var t := k * dt
				var p := a + way * v * t
				if _in_cage(goal, out, p, pad):
					safe = -INF                       # into its own net's cage
					break
				if Rink.board_sd(p) > 0.0:
					break
				if k % every == 0 and up * t - 0.5 * Puck.GRAVITY * t * t < 1.2:
					safe = minf(safe, _first_there(m, 1 - g.team, p) - t)
			if safe > float(best["safe"]):
				best = {"way": way, "safe": safe}
	return best


## Is `p` within `pad` of the cage of the net at `goal` (whose team attacks toward `out`)?
static func _in_cage(goal: Vector3, out: float, p: Vector3, pad: float) -> bool:
	var past := (goal.z - p.z) * out
	return past > -pad and past < Rink.NET_DEPTH + pad and absf(p.x - goal.x) < Rink.NET_W * 0.5 + pad


## A shot on its way to the goalie's net, once it has had REACT (REACT_SET when it was set, #130) to read it: {"at": where on the shot's path to stand
## (as far out as it would stand for a puck there, at least SQUARE_MIN), "face": back along the path}; {} otherwise.
## The same for a loose puck going in that isn't a shot (#347: `_spot`), and a guided one by its real way (`_path_line`).
static func shot_line(m: Match, g: Skater) -> Dictionary:
	var pk := m.puck
	if not pk.loose() or pk.in_goal >= 0 or not read(g, pk):
		return {}
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var fl := guided_path(pk)
	if not fl.is_empty():
		return _path_line(g, fl, curve_off(pk))
	var v := Vector3(pk.vel.x, 0.0, pk.vel.z)
	var come := -v.z * out                  # m/s toward the goal line
	if come < 2.0:
		return {}
	var ahead := (pk.pos.z - goal.z) * out  # m out in front of the goal line
	if ahead <= BEHIND:
		return {}
	var cross_x := pk.pos.x + v.x * ahead / come
	if absf(cross_x - goal.x) > Rink.NET_W * 0.5 + 0.6:
		return {}                           # going wide
	var dist := Vector3(pk.pos.x - goal.x, 0.0, ahead).length()
	var depth := minf(home_depth(dist), ahead)
	var now := (g.pos.z - goal.z) * out
	if now > maxf(1.4, home_depth(dist) + 0.1):   # (#102: home is deeper now; past it, not at it)
		depth = minf(now, ahead)              # out cutting the angle (#105): it squares up where it is
	var t := (ahead - depth) / come         # s until the puck is that far out
	var at := Vector3(pk.pos.x + v.x * t, 0.0, goal.z + out * depth)
	return {"at": at, "face": -v}


## Has the goalie had the time to read the loose puck `pk` (REACT, REACT_SET when set, plus what is late about a shot; for
## one that isn't a shot the moment `_spot` gave it)?
static func read(g: Skater, pk: Puck) -> bool:
	if pk.shot_by < 0:
		return g.react_at >= 0.0 and pk.flight_t >= g.react_at
	return pk.flight_t >= (g.react_at if g.react_at >= 0.0 else REACT) + pk.read_late


## How far off the goalie judges where a guided puck will cross him (#347): m along the goal line (world x) and up. He
## takes it to have come round further than it has: too far the way it turns. The more its way still has to turn and the less
## he has watched it, the more; nothing for one flying straight.
static func curve_off(pk: Puck) -> Vector2:
	if Riftweaver.bent(pk):                # #460: a shot whipped round a Riftweaver
		var to: Vector3 = pk.rift_lock["to"]
		if pk.guide_t >= 0.0 or pk.pos.distance_to(to) < 0.5:
			return Vector2.ZERO
		var off := (to - pk.pos).normalized() - pk.vel.normalized()
		return pk.curve_miss * Vector2(off.x, 0.0) * RIFT_MISS * exp(-pk.flight_t / CURVE_WATCH)
	if pk.guide_t < 0.0:
		return Vector2.ZERO
	var turn := (pk.guide_at - pk.pos).normalized() - pk.vel.normalized()
	return pk.curve_miss * Vector2(turn.x, turn.y) * CURVE_MISS * exp(-pk.flight_t / CURVE_WATCH)


## The way a Cleric's guided shot will go (#347), flown ahead once (Puck.fly_ahead) and kept on the puck (Puck.flown):
## good as long as the puck is where it says, so a touch, a freeze or anything else that moved it off has it flown again
## if it is still guided, and dropped if not ({}: an ordinary puck). It stays good when the magic gives out in flight:
## the copy saw that coming.
static func guided_path(pk: Puck) -> Dictionary:
	if pk.flown.is_empty() and pk.guide_t < 0.0 and not Riftweaver.bent(pk):
		return {}
	var shot := pk.shot_by >= 0 and pk.loose() and pk.in_goal < 0
	if shot and path_i(pk) >= 0:
		return pk.flown
	if not shot or not Riftweaver.bent(pk) and (pk.guide_t < 0.0 or absf(pk.flight_t - pk.guide_t) > 0.0001):
		pk.flown = {}
		return {}
	var fl := pk.fly_ahead()
	fl["t"] = pk.flight_t
	pk.flown = fl
	return fl


## Where on its way flown ahead the puck is now, -1 when it isn't on it.
static func path_i(pk: Puck) -> int:
	if pk.flown.is_empty():
		return -1
	var at: PackedVector3Array = pk.flown["pos"]
	var i := roundi((pk.flight_t - float(pk.flown["t"])) / Match.DT)
	return i if i >= 0 and i < at.size() and at[i].distance_squared_to(pk.pos) < 0.0001 else -1


## shot_line for a guided puck (#347): in its way PATH_STAND before it crosses the goal line (PATH_TOP), facing back along it there
## (up the ice for one dropping in from above), `off` m across and up from it, as he misjudges it; {} when it isn't coming in.
static func _path_line(g: Skater, fl: Dictionary, off: Vector2) -> Dictionary:
	var at: PackedVector3Array = fl["pos"]
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var end := at.size() - 1
	while end > 0 and (at[end].z - goal.z) * out < 0.0:
		end -= 1
	if absf(at[end].x - goal.x) > Rink.NET_W * 0.5 + 0.6 or (at[end].z - goal.z) * out > 1.0:
		return {}
	var k := end
	while k > 0 and at[k].distance_to(at[end]) < PATH_STAND and at[k - 1].y + off.y < PATH_TOP:
		k -= 1
	var v: Vector3 = (fl["vel"] as PackedVector3Array)[k]
	var face := -Vector3(v.x, 0.0, v.z)
	if face.length() < 0.35 * v.length():
		face = Vector3(0.0, 0.0, out)
	return {"at": Vector3(at[k].x + off.x, 0.0, goal.z + out * maxf((at[k].z - goal.z) * out, POST_OUT)), "face": face}


## Where and when a guided puck's way meets the goalie's front (#347), where by his judgment (`curve_off`): [x to its right,
## y, s from now]; [] when it doesn't.
static func _path_cross(g: Skater, pk: Puck) -> Array:
	var at: PackedVector3Array = pk.flown["pos"]
	var fw := g.forward()
	var i := path_i(pk)
	for k in range(i, at.size()):
		if (at[k] - g.pos).dot(fw) <= 0.1:
			var off := curve_off(pk)
			return [(at[k] - g.pos).dot(g.right()) + off.x * g.right().x, maxf(at[k].y + off.y, pk.rest_y()), (k - i) * Match.DT]
	return []


## Is a loose puck on its way into the goalie's net (#347), at IN_SPEED or more and not past a post or over the bar by
## IN_WIDE (straight on, no drag; its height by gravity)?
static func going_in(g: Skater, pk: Puck) -> bool:
	if not pk.loose() or pk.in_goal >= 0 or pk.frozen > 0.0:
		return false
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var come := -pk.vel.z * out
	var ahead := (pk.pos.z - goal.z) * out
	if come < IN_SPEED or ahead <= BEHIND:
		return false
	var t := ahead / come
	if absf(pk.pos.x + pk.vel.x * t - goal.x) > Rink.NET_W * 0.5 + IN_WIDE:
		return false
	return not pk.airborne() or pk.pos.y + pk.vel.y * t - 0.5 * Puck.GRAVITY * t * t < Rink.NET_H + IN_WIDE


## Will a skater take this puck before it gets to the net (#347): one whose body is within IN_TAKE of it as it goes by?
static func _taken_first(m: Match, g: Skater, pk: Puck) -> bool:
	var v := Vector3(pk.vel.x, 0.0, pk.vel.z)
	var sp := v.length()
	var u := v / sp
	var p := Vector3(pk.pos.x, 0.0, pk.pos.z)
	var end := absf(pk.pos.z - Rink.own_goal(g.team).z) / maxf(absf(u.z), 0.01)
	for o in m.skaters:
		if o.is_goalie() or not o.can_act() or o.no_pick > 0.0:
			continue
		var t := clampf((o.pos - p).dot(u), 0.0, end) / sp
		var at := o.pos + o.vel * t
		var along := (at - p).dot(u)           # (again from where he'll be by then)
		if along > 0.5 and along < end and (at - p - u * along).length() < IN_TAKE:
			return true
	return false


## A loose puck that isn't a shot (#347): the goalie sees it is going in and starts to read it, IN_LATE later than a
## shot (from when it left, or from when its way turned in: off the boards, past the man it was meant for). One that
## isn't going in, or that somebody will take first, it doesn't read; once it reads one it stays with it.
static func _spot(m: Match, g: Skater) -> void:
	var pk := m.puck
	if pk.shot_by >= 0 and pk.loose():
		return                     # a shot: ai_move reads it
	if not going_in(g, pk):
		g.read_at = -1.0
		g.react_at = -1.0
		return
	if g.react_at >= 0.0 and pk.flight_t > 0.0:
		return
	g.read_at = -1.0
	g.react_at = -1.0
	if _taken_first(m, g, pk):
		return
	_start_read(m, g, pk, IN_LATE)


## The goalie starts to read a puck on its way now: when it slides to it (react_at) and when it may start its save move
## (read_at), in the puck's flight_t, `by` s later than a shot it saw leave. True when it was set as it left, or screened
## (#356: read_release leaves those as they were).
static func _start_read(m: Match, g: Skater, pk: Puck, by: float) -> bool:
	var screened := screen(m, g, pk)
	var was_set := g.set_t >= SET_TIME and not screened   # #130: set as it left, it reads the shot quicker; #196: not through a screen
	by += pk.flight_t + (SCREEN_LATE if screened else 0.0) + DragonKnight.late(g)   # (#386: staggered by a fire puck)
	g.read_at = (MOVE_REACT_SET if was_set else MOVE_REACT) + by + m.rng.randf_range(-READ_JITTER, READ_JITTER)
	g.react_at = (REACT_SET if was_set else REACT) + by
	return was_set or screened


## A shot on its way to the goalie's net that it hasn't read yet (#270, Sean: "Generally scoring from medium distance
## (near the hash marks in front of the net) or from long range (near the blue line) seems way too hard without a perfect
## shot, even when using powers."): before, its positioning went on following the puck in flight (out from the middle of
## its net toward the puck) from the moment it left, read or not, so it slid with every shot for free and the reaction
## time, the late read and the abilities' late reads only delayed the save move. Now a shot it reads late (the shot's
## read_late: `late_read` from range, the Ranger's deadeye, smoke, a guided shot, a sold fake) it
## doesn't see till REACT (REACT_SET when set) plus that: it carries on as it was meanwhile. A shot read on time it
## follows as before.
static func unread(m: Match, g: Skater) -> bool:
	var pk := m.puck
	if m.phase != Match.Phase.PLAY or not pk.loose() or pk.shot_by < 0 or pk.in_goal >= 0:
		return false
	if pk.read_late <= 0.0 or read(g, pk):
		return false
	return arrive_in(g, pk) < INF


## How late a late read is for a shot from `dist` m at `speed` (#270): LATE_T, or more for a long shot, so it reads it
## only LATE_LEFT before the puck reaches it (the Ranger's deadeye too, Match._rocket_shot), at most late_cap (#274).
static func late_by(dist: float, speed: float) -> float:
	return minf(maxf(LATE_T, dist / maxf(speed, 1.0) - LATE_LEFT), late_cap(dist, speed))


## The latest a goalie may read a shot from `dist` m at `speed` (#274): from LATE_CAP.x out, never less than
## LATE_CAP.y plus its reaction (REACT) before the puck gets there, whatever adds to the late read (LATE_T, the
## deadeye's RANGE_LATE); INF closer in. Without it a rocket from centre ice was read 0.1 s before it arrived.
static func late_cap(dist: float, speed: float) -> float:
	if dist <= LATE_CAP.x:
		return INF
	return maxf(0.0, dist / maxf(speed, 1.0) - LATE_CAP.y - REACT)


## Where it stands instead of `tgt` with the puck at `p` in front of the goal line (#352): with the puck low, on the post on
## that side; else `tgt`, drawn in so that it is no further across than between the post and POST_WIDE outside it, the higher up the puck the more.
## Between POST_LOW and POST_HIGH it goes over from the post to that spot smoothly (#352 review: it had jumped 0.45 m off
## the post at POST_LOW, opening the near post).
static func low_spot(p: Vector3, tgt: Vector3, goal: Vector3, out: float) -> Vector3:
	var post := Rink.NET_W * 0.5 - POST_IN
	var wide := absf(p.x - goal.x)
	var ahead := maxf((p.z - goal.z) * out, 0.0)
	var a := atan2(ahead, wide)                       # how far off the goal line the puck is, seen from the net's middle
	if a < POST_LOW and wide > Rink.NET_W * 0.5:
		return goal + Vector3(signf(p.x - goal.x) * post, 0.0, out * maxf(post * tan(a) * POST_DEEP, POST_OUT))
	var up := smoothstep(POST_LOW, POST_HIGH, a)
	var most := lerpf(post, Rink.NET_W * 0.5 + POST_WIDE, up)
	var x := tgt.x - goal.x
	if absf(x) > most:
		tgt = goal + (tgt - goal) * most / absf(x)    # back along its line to the puck, so that post stays shut
		tgt.z = goal.z + out * maxf((tgt.z - goal.z) * out * lerpf(POST_DEEP, 1.0, up), POST_OUT)
	# from the post at POST_LOW out to that spot by POST_HIGH, step by step: no jump off the post as the puck comes up past
	# POST_LOW, the near post shut on the way (a puck inside the post's line: square to it there)
	var px := signf(p.x - goal.x) * minf(post, wide)
	var on := goal + Vector3(px, 0.0, out * maxf(absf(px) * tan(a) * POST_DEEP, POST_OUT))
	return on.lerp(tgt, up)


## How far out from the middle of its goal line a goalie stands for a puck `dist` m away, in its crease.
static func home_depth(dist: float) -> float:
	return clampf(0.45 + 0.05 * dist, 0.5, 1.3) * OUT_MORE   # #102: further out in front of the wider net


## Cutting the angle (#105): where team g.team's goalie should stand against the opponent carrying the puck, or {} when
## it should stay at home (nobody of theirs has it, he is out of range or too close, or he is behind the goal line).
## {"at": the spot, "depth": m out along the line from the middle of the goal line to the puck, "home": its usual depth
## there, "limit": what held it back ("full", "pass", "track", "gap")}. Pure: a person's goalie (a later ticket) can ask
## it too.
static func cut_angle(m: Match, g: Skater) -> Dictionary:
	var pk := m.puck
	if m.phase != Match.Phase.PLAY or pk.holder < 0:
		return {}
	var c := m.skaters[pk.holder]
	if c.team == g.team or c.is_goalie():
		return {}
	if c.guide_armed:
		return {}                               # #347: the gold glow on her blade: a shot that bends round it has no angle to cut
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var seen := seen_puck(m, g)                 # (#400: the mirror it guards)
	var at_c := Vector3(seen.x, 0.0, seen.z)
	if (at_c.z - goal.z) * out < 1.5:
		return {}                               # at the goal line or behind it: the post (step())
	var dir := at_c + read_lead(m, g) - goal    # (#356: where it thinks he'll have it)
	var dist := dir.length()
	dir /= dist
	if dist < CUT_NEAR or dist > CUT_FAR:
		return {}
	var home := home_depth(dist)
	var ramp := minf(clampf((dist - CUT_NEAR) / (CUT_FULL.x - CUT_NEAR), 0.0, 1.0),
		clampf((CUT_FAR - dist) / (CUT_FAR - CUT_FULL.y), 0.0, 1.0))
	var want := lerpf(home, CUT_MAX, ramp)
	var limit := "full"
	if want > dist - CUT_GAP:
		want = dist - CUT_GAP
		limit = "gap"
	# A carrier skating across: at depth d it has to slide d / dist times his speed across to stay on his line.
	var across := (c.vel - dir * c.vel.dot(dir)).length()
	var track := CUT_TRACK * SPEED * dist / maxf(across, 0.1)
	if want > track:
		want = track
		limit = "track"
	# A pass across to an open shooter: from out there it must get to where it would stand for him in time.
	var d := want
	while d > home:
		if _back_in_time(m, g, c, goal, dir, d):
			break
		d -= 0.1
		limit = "pass"
	d = maxf(d, home)
	if d <= home + 0.05:
		return {}
	return {"at": goal + dir * d, "depth": d, "home": home, "limit": limit}


## Watching the carrier (#356), every tick: how he skates (m/s, the last READ_SEE + READ_OVER), how often he has made it go
## too far (a bite; one the other way is a new one), and
## whether he has stopped (`held`: where it planted, READ_STOP). His skating only: a dangle moves the puck, not him, and a deke is read as the way he was going before it.
## Kept on the Match (goalie_read), so the host's alone online.
static func read_carrier(m: Match, g: Skater, dt: float) -> void:
	var r: Dictionary = m.goalie_read[g.team]
	var pk := m.puck
	var c: Skater = m.skaters[pk.holder] if pk.holder >= 0 else null
	if pk.holder < 0 and pk.shot_by >= 0 and pk.shot_by == int(r.get("who", -1)) and pk.flight_t <= 0.0:
		return                                 # he shoots: read_release wants what it saw of him
	if m.phase != Match.Phase.PLAY or c == null or c.team == g.team or c.is_goalie():
		r.clear()
		return
	if r.get("who", -1) != c.id:
		r.clear()
		r.merge({"who": c.id, "v": [], "bites": [], "biting": 0, "doubt": 0.0,
				"stop": lerpf(READ_STOP.x, READ_STOP.y, float(posmod(hash([c.id, roundi(c.pos.x * 100.0), roundi(c.pos.z * 100.0)]), 1000)) / 999.0)})
		# (rolled from where he got it, not m.rng: the match's rolls stay as they were)
	var v: Array = r["v"]
	v.append(c.deke_head * c.vel.length() if c.state == Skater.State.DEKE else Vector3(c.vel.x, 0.0, c.vel.z))
	if v.size() > roundi((READ_SEE + READ_OVER) / dt):
		v.pop_front()
	var bites: Array = r["bites"]
	for i in bites.size():
		bites[i] += dt
	if not bites.is_empty() and float(bites[0]) > READ_AGAIN:
		bites.pop_front()
	var sh := _short(m, g)
	var goal := Rink.own_goal(g.team)
	var at := Vector3(pk.pos.x - goal.x, 0.0, pk.pos.z - goal.z)
	# a bite: he is well short of where it thought (halfway into READ_BIT), where it reads him at all; short the other way
	# is a new one (if it hasn't caught up with him in between)
	if absf(sh) > (READ_BIT.x + READ_BIT.y) * 0.5 and _read_place(g, at) > 0.0 and int(r["biting"]) != int(signf(sh)):
		bites.append(0.0)
		r["biting"] = int(signf(sh))
	elif absf(sh) < READ_BIT.x * 0.5:
		r["biting"] = 0
	# twice: it stops guessing at once, and starts again READ_DOUBT fast once that has passed
	r["doubt"] = 1.0 if bites.size() >= 2 else move_toward(float(r["doubt"]), 0.0, READ_DOUBT * dt)
	# he has stopped: it plants (r.held: its lead then), set, and edges back
	var most := 0.0
	var still := roundi(float(r["stop"]) / dt)
	for i in range(maxi(v.size() - still, 0), v.size()):
		most = maxf(most, (v[i] as Vector3).length())
	if most >= READ_STILL or v.size() < still:
		r.erase("held")
	elif r.has("held"):        # (the lead is at his distance: all of it back in READ_SETTLE)
		r["held"] = (r["held"] as Vector3).move_toward(Vector3.ZERO, float(r["held0"]) / READ_SETTLE * dt)
	else:
		# it plants where it is (no further than its read had taken it): its place off his line, at his distance
		var raw := _lead_raw(m, g)
		var dir := at.normalized()
		var off := g.pos - goal
		off = (off - dir * off.dot(dir)) * at.length() / maxf(off.dot(dir), 0.3)
		off.y = 0.0
		r["held"] = raw if off.dot(raw) <= 0.0 or off.length() >= raw.length() else off
		r["held0"] = (r["held"] as Vector3).length()


## How far from the puck (m, on the ice) the goalie thinks it will be in a moment (#356): the carrier's way across as it saw
## it READ_SEE ago, kept up till now and READ_LAG on, less what he has really skated since. Steady, that is just READ_LAG of
## his skating, so it doesn't trail him; when he brakes or cuts back it is where he would have been; stopped, where it planted.
## ZERO with nobody on the puck, one it has only just seen get it, one far out or down by the goal line, and one speeding up.
static func read_lead(m: Match, g: Skater) -> Vector3:
	if m.puck.holder < 0 or int(m.goalie_read[g.team].get("who", -1)) != m.puck.holder:
		return Vector3.ZERO
	var off: Vector3 = m.goalie_read[g.team].get("held", _lead_raw(m, g))
	if off == Vector3.ZERO:
		return off
	var goal := Rink.own_goal(g.team)
	var at := Vector3(m.puck.pos.x - goal.x, 0.0, m.puck.pos.z - goal.z)
	var dist := at.length()
	off *= _read_place(g, at)
	if off.length() < 0.001:
		return Vector3.ZERO
	var dir := at / dist
	off -= dir * off.dot(dir)                  # only across his line
	# never led out past its post: the spot on the way to at + off stays within READ_POST, or where the puck itself takes it
	var deep := maxf(home_depth(dist), (g.pos.z - goal.z) * Rink.attack_sign(g.team))
	var to := at + off
	var most := maxf(READ_POST, absf(dir.x) * deep) / deep
	if absf(to.x) > most * to.length():
		var k := most / sqrt(maxf(1.0 - most * most, 0.01))       # the steepest line it plays: x a metre out
		to.x = signf(to.x) * minf(absf(to.x), k * absf(to.z))
		off = to - at
	return off


## read_lead before the puck's place and the post: its read READ_LAG on; waiting out a wiggle, no guessing, just READ_LAG of how
## he skates now (it doesn't trail him).
static func _lead_raw(m: Match, g: Skater) -> Vector3:
	var off := _misread(m, g, READ_LAG)
	if off == Vector3.ZERO:
		return off
	var now: Vector3 = (m.goalie_read[g.team]["v"] as Array).back()
	var goal := Rink.own_goal(g.team)
	var side := Vector3(m.puck.pos.z - goal.z, 0.0, goal.x - m.puck.pos.x).normalized()    # across the puck's line
	var went := _seen(m, g).dot(side)
	if off.dot(side) * now.dot(side) < 0.0 and (went * now.dot(side) >= 0.0 or absf(went) < READ_NEAR.x):
		off = Vector3.ZERO     # he has sped up across (not turned back): it plays the puck itself, as before, no further behind
	var doubt := float(m.goalie_read[g.team].get("doubt", 0.0))
	if doubt > 0.0:
		off = off.lerp(now * READ_LAG, doubt)
	return off


## Where the goalie's read of the carrier's skating has him `on` s from now, less where he is (m). ZERO without a read.
static func _misread(m: Match, g: Skater, on: float) -> Vector3:
	var v: Array = m.goalie_read[g.team].get("v", [])
	if v.size() < roundi((READ_SEE + READ_OVER) / Match.DT):
		return Vector3.ZERO
	var since := Vector3.ZERO
	for i in range(v.size() - roundi(READ_SEE / Match.DT), v.size()):
		since += v[i]
	return _seen(m, g) * (READ_SEE + on) - since * Match.DT


## The carrier's skating as it sees it now (m/s): READ_SEE ago, the mean over READ_OVER. ZERO till it has watched him that long.
static func _seen(m: Match, g: Skater) -> Vector3:
	var v: Array = m.goalie_read[g.team].get("v", [])
	var k := v.size() - roundi(READ_SEE / Match.DT)
	if v.size() < roundi((READ_SEE + READ_OVER) / Match.DT):
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for i in k:
		sum += v[i]
	return sum / k


## How much it trusts its read of the carrier, the puck `at` from the middle of its goal line: 0 far out, by the goal line or
## waiting out a wiggle, 1 in the slot.
static func _read_k(m: Match, g: Skater, at: Vector3) -> float:
	return _read_place(g, at) * (1.0 - float(m.goalie_read[g.team].get("doubt", 1.0)))


## ... the same, by where the puck is alone (doubt aside).
static func _read_place(g: Skater, at: Vector3) -> float:
	return clampf(inverse_lerp(READ_FAR.y, READ_FAR.x, at.length()), 0.0, 1.0) \
			* clampf(inverse_lerp(READ_LOW.x, READ_LOW.y, at.z * Rink.attack_sign(g.team)), 0.0, 1.0)


## How far across (m, its sign the way he was going along x) the carrier is short of where it thought he would be by now.
## 0 when he is further than that: he has sped up.
static func _short(m: Match, g: Skater) -> float:
	var by := _read_gap(m, g)
	return by.x if by.x * by.y > 0.0 and absf(by.y) >= READ_NEAR.x else 0.0     # (only once it saw him going across)


## How far he has got past where it thought he would be by now (m, across; 0 short of it, or without a read).
static func _gone(m: Match, g: Skater) -> float:
	var by := _read_gap(m, g)
	return maxf(-by.x * signf(by.y), 0.0)


## (Where it thought he would be by now less where he is, across his line, m; the way it saw him going, m/s.)
static func _read_gap(m: Match, g: Skater) -> Vector2:
	var off := _misread(m, g, 0.0)
	if off == Vector3.ZERO:
		return Vector2.ZERO
	var goal := Rink.own_goal(g.team)
	var side := Vector3(m.puck.pos.z - goal.z, 0.0, goal.x - m.puck.pos.x).normalized() * signf(m.puck.pos.z - goal.z)
	return Vector2(off.dot(side), _seen(m, g).dot(side))


## Has the carrier made it go too far (#356): 0 no .. 1 all the way, by how far short he is of where it thought he would be.
static func bitten(m: Match, g: Skater) -> float:
	var goal := Rink.own_goal(g.team)
	var at := Vector3(m.puck.pos.x - goal.x, 0.0, m.puck.pos.z - goal.z)
	return clampf(inverse_lerp(READ_BIT.x, READ_BIT.y, absf(_short(m, g))), 0.0, 1.0) * _read_k(m, g, at) \
			* (0.0 if m.goalie_read[g.team].has("held") else 1.0)


## How much of READ_BITE a goalie that has bitten gets, the puck `at` from the middle of its goal line (#356).
static func _bite_near(at: Vector3) -> float:
	return lerpf(READ_BITE_IN, 1.0, clampf(inverse_lerp(READ_BITE_NEAR.x, READ_BITE_NEAR.y, at.length()), 0.0, 1.0))


## The carrier shoots (#356; ai_move, the tick it leaves): a goalie going across with him (READ_NEAR, and he hasn't sped up
## past its read) has been reading him all the way and reads the shot READ_WITH sooner than one caught sliding (no sooner
## past READ_CLOSE); one that has bitten, READ_BITE later when it goes back past it, to the side it left (READ_BITE_NEAR
## closer in). `skip`: set as it left, or screened (#196): as ever.
static func read_release(m: Match, g: Skater, skip: bool) -> void:
	var pk := m.puck
	var seen := _seen(m, g)
	if skip or seen == Vector3.ZERO or int(m.goalie_read[g.team].get("who", -1)) != pk.shot_by:
		return
	var goal := Rink.own_goal(g.team)
	var at := Vector3(pk.pos.x - goal.x, 0.0, pk.pos.z - goal.z)
	var side := at.normalized().cross(Vector3.UP)
	var t := (g.pos.z - pk.pos.z) / pk.vel.z if absf(pk.vel.z) > 1.0 else 0.0
	var back := (pk.pos.x + pk.vel.x * t - g.pos.x) * seen.x < 0.0      # at the side it is sliding away from
	var bit := bitten(m, g)
	var early := READ_WITH * clampf(inverse_lerp(READ_CLOSE.y, READ_CLOSE.x, at.length()), 0.0, 1.0)
	var by := -early
	if back and bit > 0.0:
		by = lerpf(-early, READ_BITE * _bite_near(at), bit)
	elif absf(seen.dot(side)) < READ_NEAR.x or _gone(m, g) > READ_BIT.x \
			or (bit <= 0.0 and absf((g.pos - goal).dot(side)) > READ_NEAR.y):
		return
	by = (by + m.rng.randf_range(-READ_ROLL, READ_ROLL)) * _read_place(g, at)
	g.read_at = maxf(g.read_at + by, 0.001)
	# (ai_move takes a react_at under REACT for "it was set": never across it)
	g.react_at = clampf(g.react_at + by, REACT if g.react_at >= REACT else 0.0, INF if g.react_at >= REACT else REACT - 0.001)


## From `depth` out on the carrier's line, can the goalie get to its spot for each open opponent a pass could reach before
## that pass arrives and he shoots?
static func _back_in_time(m: Match, g: Skater, c: Skater, goal: Vector3, dir: Vector3, depth: float) -> bool:
	var out := Rink.attack_sign(g.team)
	var from := goal + dir * depth
	for o in m.team_skaters(c.team):
		if o == c or o.out_of_play() or o.tied_up():
			continue
		var op := Vector3(o.pos.x, 0.0, o.pos.z)
		if (op.z - goal.z) * out < 1.0 or op.distance_to(goal) > CUT_OPEN:
			continue
		if _lane_blocked(m, g.team, c.pos, op):
			continue
		var od := op.distance_to(goal)
		var spot := goal + (op - goal) / od * home_depth(od)
		var need := from.distance_to(spot) / SPEED + SPEED / ACCEL
		if need > c.pos.distance_to(op) / CUT_PASS + CUT_SHOT:
			return false
	return true


## Is one of team `team`'s skaters within CUT_LANE of the line from a to b (on the ice)?
static func _lane_blocked(m: Match, team: int, a: Vector3, b: Vector3) -> bool:
	var ab := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var l2 := ab.length_squared()
	for s in m.team_skaters(team):
		if s.out_of_play() or s.tied_up():
			continue
		var ap := Vector3(s.pos.x - a.x, 0.0, s.pos.z - a.z)
		var t := clampf(ap.dot(ab) / maxf(l2, 0.01), 0.0, 1.0)
		if (ap - ab * t).length() < CUT_LANE:
			return true
	return false


## Is the goalie set (#130): sliding slower than SET_SPEED across the line from the middle of its net to the puck
## (`to_p`, that line), and facing within SET_FACE of it?
static func is_set(g: Skater, to_p: Vector3, most := SET_SPEED) -> bool:
	if to_p.length() < 0.2:
		return false
	var d := to_p.normalized()
	var v := Vector3(g.vel.x, 0.0, g.vel.z)
	if (v - d * v.dot(d)).length() >= most:
		return false
	return absf(angle_difference(g.facing, atan2(d.x, d.z))) < SET_FACE


## (Since #329 only for the Ranger's rocket and the Cleric's guided shot.) The chance the goalie reads a shot from `dist` m out at `speed` m/s late (#99): none from close in or for a soft
## shot, up to LATE_MAX for a hard one from the hash marks to the blue line, less again beyond it (#270).
static func late_read(dist: float, speed: float) -> float:
	var far := clampf((dist - LATE_FAR.x) / (LATE_FAR.y - LATE_FAR.x), 0.0, 1.0)
	far *= 1.0 - clampf((dist - LATE_FADE.x) / (LATE_FADE.y - LATE_FADE.x), 0.0, 1.0)
	var hard := clampf((speed - LATE_HARD.x) / (LATE_HARD.y - LATE_HARD.x), 0.0, 1.0)
	return LATE_MAX * far * hard


## A loose puck the goalie can cover from `reach` m away: on the ice, slow, out in front of its goal line and near the
## net.
static func coverable(m: Match, g: Skater, reach: float) -> bool:
	var pk := m.puck
	if g.has_puck or not pk.loose() or pk.in_goal >= 0 or pk.pos.y > 0.3 or pk.frozen > 0.0:   # #159: frozen, nobody's
		return false
	if Vector3(pk.vel.x, 0.0, pk.vel.z).length() >= COVER_SPEED:
		return false
	var flat := Vector3(pk.pos.x, 0.0, pk.pos.z)
	if not in_cover_zone(g.team, flat):
		return false
	return g.pos.distance_to(flat) < reach


## Is `p` where team `team`'s goalie may freeze the puck: in front of its goal line (by more than BEHIND), within
## COVER_ZONE of the line's middle?
static func in_cover_zone(team: int, p: Vector3) -> bool:
	var goal := Rink.own_goal(team)
	var flat := Vector3(p.x, 0.0, p.z)
	return (flat.z - goal.z) * Rink.attack_sign(team) > BEHIND and flat.distance_to(goal) <= COVER_ZONE


## Drops on a slow loose puck and holds it: the whistle.
static func _cover(m: Match, g: Skater) -> void:
	var pk := m.puck
	m.events.append({"kind": "cover", "who": g.id, "pos": pk.pos})
	m.stats["covers"][g.team] += 1
	g.set_state(Skater.State.BUTTERFLY)
	g.vel = Vector3.ZERO
	m.give_puck(g)
	g.gloved = true
	g.hold_t = 0.0
	m.whistle(g, "cover")


## The AI's save move (#104): MOVE_REACT (give or take READ_JITTER; MOVE_REACT_SET when it was set as the shot left, #130)
## after a shot it reads where the puck will cross it, off by READ_ERR (READ_ERR_MOVING when it wasn't set), and starts the move toward there (`move_for`),
## once a shot; still in a move from a save, it can start the new one once RECOVER into it (#130: a rebound). A shot it
## reads late (#99) it moves for late. A loose puck going in that isn't a shot (#347) it moves for the same way, once
## `_spot` has it reading it.
static func ai_move(m: Match, g: Skater) -> void:
	var pk := m.puck
	var shot := pk.shot_by >= 0
	if g.played or not pk.loose() or pk.in_goal >= 0:
		g.read_at = -1.0
		g.react_at = -1.0
		return
	if shot and pk.flight_t <= 0.0:
		var skip := _start_read(m, g, pk, 0.0)
		g.read_at += pk.read_late
		# #217: the read counts from the start of the wind-up it saw (Puck.warn: a slap's, a wrist shot's draw; none for
		# a snap or a one-timer, nor through a screen, which Match._let_go already took off)
		if pk.warn > 0.0:
			g.read_at = maxf(g.read_at - pk.warn, 0.001)
			g.react_at = maxf(g.react_at - pk.warn, 0.0)
		read_release(m, g, skip)
		if pk.perfect:
			fool_by(m, g, pk)
		return
	if g.read_at < 0.0 or pk.flight_t < g.read_at or (g.move_t >= 0.0 and g.move_t < RECOVER):
		return
	if arrive_in(g, pk) > MOVE_OUT + MOVE_LEAD:
		return     # #196: read, it squares up first and moves the limb as the puck gets there, not 0.5 s early
	g.read_at = -1.0
	var at := cross(g, pk)
	if at.x == INF:
		return
	var err := READ_ERR if g.react_at >= 0.0 and g.react_at < REACT else READ_ERR_MOVING   # (#130: react_at says it was set)
	if shot:
		err += pk.read_err     # #174: a shot through a Rogue's smoke is misread more
	at += Vector2(m.rng.randfn(0.0, err), m.rng.randfn(0.0, err))
	if pk.flight_t < pk.fool_t:
		at.x += Vector3(pk.fool, 0.0, 0.0).dot(g.right())      # #329
	var mv := move_for(at.x, at.y)
	if mv != Move.NONE:
		start_move(g, mv)


## A perfect shot leaves (#329): does it fool the goalie, how far (Puck.fool, m across) and how long (fool_t)? Rolled once,
## from the match's RNG.
static func fool_by(m: Match, g: Skater, pk: Puck) -> void:
	pk.fool = 0.0
	pk.fool_t = 0.0
	var v := pk.vel
	var ahead := (g.pos.z - pk.pos.z) / v.z if absf(v.z) > 0.1 else -1.0        # s till it crosses in front of the goalie
	if ahead <= 0.0 or pk.guide_t >= 0.0:
		return
	var dist := Vector3(pk.pos.x, 0.0, pk.pos.z).distance_to(Rink.own_goal(g.team))
	var off := pk.pos.x + v.x * ahead - g.pos.x
	if Riftweaver.bent(pk):
		off = (pk.rift_lock["to"] as Vector3).x - g.pos.x     # #460: where the bend brings it
	var chance: float = float(FOOL.get(pk.shot_type, 0.0)) * clampf(inverse_lerp(FOOL_FROM.x, FOOL_FROM.y, dist), 0.0, 1.0)
	if m.rng.randf() >= chance or absf(off) < FOOL_BODY:
		return
	pk.fool = -off * (1.0 + m.rng.randf_range(FOOL_WAY.x, FOOL_WAY.y))
	var a: Vector2 = FOOL_SEES[0]
	var b: Vector2 = FOOL_SEES[1]
	pk.fool_t = ahead - m.rng.randf() * lerpf(a.y, b.y, clampf(inverse_lerp(a.x, b.x, dist), 0.0, 1.0))


## Is the shot screened (#196, the owner: "positioning, screens, redirects, etc. give an advantage"): a skater other
## than the shooter, either side's, stands within SCREEN_W of the puck's line to the goalie and no more than SCREEN_NEAR
## out in front of it, so the goalie can't see the puck leave the stick.
static func screen(m: Match, g: Skater, pk: Puck) -> bool:
	var a := Vector3(pk.pos.x, 0.0, pk.pos.z)
	var b := Vector3(g.pos.x, 0.0, g.pos.z)
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 1.0:
		return false
	for o in m.skaters:
		if o.is_goalie() or o.id == pk.shot_by or o.out_of_play():
			continue
		var op := Vector3(o.pos.x, 0.0, o.pos.z)
		var t := clampf((op - a).dot(ab) / len2, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0 or op.distance_to(b) > SCREEN_NEAR or op.distance_to(b) < 0.6:
			continue
		if (op - (a + ab * t)).length() < SCREEN_W:
			return true
	return false


## Where the goalie thinks the puck is (#400): the puck, or while it guards one of a Sorcerer carrier's mirrors
## (Mirrors.goalie_spot) the fake puck on that mirror's stick.
static func seen_puck(m: Match, g: Skater) -> Vector3:
	var pk := m.puck
	if pk.holder < 0:
		return pk.pos
	var c := m.skaters[pk.holder]
	if c.team == g.team or c.mirror_t < 0.0 or not Mirrors.fooled(c, g):
		return pk.pos
	var at := Mirrors.spot_pos(c, Mirrors.goalie_spot(c, g))
	return pk.pos + Vector3(at.x - c.pos.x, 0.0, at.z - c.pos.z)


## Is a blast shot screened by one of the goalie's own skaters (#400)? The puck is the Barbarian's charged shot
## (Puck.blast) and a skater of the goalie's team, in play, stands within SCREEN_W of the puck's line to the goalie,
## between the two (and not on top of the goalie), however far out: he hides it till it blows him up.
static func blast_screen(m: Match, g: Skater, pk: Puck) -> bool:
	if pk.blast < 0:
		return false
	var a := Vector3(pk.pos.x, 0.0, pk.pos.z)
	var b := Vector3(g.pos.x, 0.0, g.pos.z)
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 1.0:
		return false
	for o in m.team_skaters(g.team):
		if o.is_goalie() or o.out_of_play():
			continue
		var op := Vector3(o.pos.x, 0.0, o.pos.z)
		var t := (op - a).dot(ab) / len2
		if t <= 0.0 or t >= 1.0 or op.distance_to(b) < 0.6:
			continue
		if (op - (a + ab * t)).length() < SCREEN_W:
			return true
	return false


## Where a puck flying on (gravity, no drag) crosses the goalie's front, in its own terms (x to its right, y up), or
## Vector2(INF, INF) when it isn't coming at it.
static func cross(g: Skater, pk: Puck) -> Vector2:
	var fw := g.forward()
	if not guided_path(pk).is_empty():     # #347: by its real way
		var pc := _path_cross(g, pk)
		return Vector2(INF, INF) if pc.is_empty() else Vector2(float(pc[0]), float(pc[1]))
	var ahead := (pk.pos - g.pos).dot(fw)
	var come := -pk.vel.dot(fw)
	if come < 2.0 or ahead < -0.2:
		return Vector2(INF, INF)
	var t := maxf(ahead, 0.0) / come
	var at := pk.pos + pk.vel * t
	if pk.airborne() or pk.vel.y > 0.5:
		at.y = maxf(pk.pos.y + pk.vel.y * t - 0.5 * Puck.GRAVITY * t * t, pk.rest_y())
	return Vector2((at - g.pos).dot(g.right()), at.y)


## How long until the puck reaches the goalie's front (s), INF when it isn't coming at it.
static func arrive_in(g: Skater, pk: Puck) -> float:
	if not guided_path(pk).is_empty():     # #347
		var pc := _path_cross(g, pk)
		return INF if pc.is_empty() else float(pc[2])
	var fw := g.forward()
	var come := -pk.vel.dot(fw)
	if come < 2.0:
		return INF
	return maxf((pk.pos - g.pos).dot(fw), 0.0) / come


## The move for a puck crossing at (x, y): a hand high, a pad low, the five-hole low in the middle; none for one at the
## chest.
static func move_for(x: float, y: float) -> int:
	if y > HIGH_Y:
		if absf(x) < MIDDLE_X:
			return Move.NONE
		return Move.GLOVE if x < 0.0 else Move.BLOCKER
	if absf(x) < FIVE_X:
		return Move.FIVE
	return Move.PAD_L if x < 0.0 else Move.PAD_R


## Starts save move `mv` (`at` s into it), unless one is under way and less than RECOVER into it (#130). Returns whether
## it did.
static func start_move(g: Skater, mv: int, at := 0.0) -> bool:
	if (g.move_t >= 0.0 and g.move_t < RECOVER) or mv <= Move.NONE or mv > Move.FIVE or g.has_puck:
		return false
	g.save_move = mv
	g.move_t = at
	g.save_dir = -1.0 if mv in [Move.GLOVE, Move.PAD_L] else (1.0 if mv in [Move.BLOCKER, Move.PAD_R] else 0.0)
	g.save_high = mv in [Move.GLOVE, Move.BLOCKER]
	g.set_state(Skater.State.SAVE)
	return true


## How far out a move's limb is `t` s into it: 0 (in the stance) .. 1 (all the way out).
static func move_k(t: float) -> float:
	if t < 0.0 or t >= MOVE_HOLD + MOVE_BACK:
		return 0.0
	if t < MOVE_OUT:
		return smoothstep(0.0, 1.0, t / MOVE_OUT)
	if t < MOVE_HOLD:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (t - MOVE_HOLD) / MOVE_BACK)


## The goalie's parts now: {name: [x from, x to, y from, y to]} (STAND or FLY, a move's limbs part way out).
static func parts(g: Skater) -> Dictionary:
	var base: Dictionary = FLY if g.state == Skater.State.BUTTERFLY and g.move_t < 0.0 else STAND
	var k := move_k(g.move_t)
	var to: Dictionary = OUT.get(g.save_move, {}) if k > 0.0 else {}
	var out := {}
	for n in base:
		var a: Array = base[n]
		if to.has(n):
			var b: Array = to[n]
			out[n] = [lerpf(a[0], b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k)]
		else:
			out[n] = a
	if g.tight and base == STAND:   # #227: the pads closed on the five-hole
		out["pad_l"] = [float(out["pad_l"][0]), maxf(float(out["pad_l"][1]), 0.0), float(out["pad_l"][2]), float(out["pad_l"][3])]
		out["pad_r"] = [minf(float(out["pad_r"][0]), 0.0), float(out["pad_r"][1]), float(out["pad_r"][2]), float(out["pad_r"][3])]
	return out


## Is the puck at a part of the goalie (local: x to the goalie's right, y up, z ahead)? Returns {} or {"x": local x,
## "y": height, "part": which}. A puck that isn't a shot is stopped LOOSE_GROW wider.
static func covers(g: Skater, pk: Puck) -> Dictionary:
	if g.has_puck:
		return {}
	var d := pk.pos - g.pos
	var lx := d.dot(g.right())
	var lz := d.dot(g.forward())
	if lz < -0.25 or lz > 0.45:
		return {}
	var grow := 0.0 if pk.shot_by >= 0 else LOOSE_GROW
	var y := pk.pos.y
	var ps := parts(g)
	for n in ps:
		var r: Array = ps[n]
		if lx >= float(r[0]) - grow and lx <= float(r[1]) + grow and y >= float(r[2]) and y <= float(r[3]) + grow:
			return {"x": lx, "y": y, "part": n}
	return {}


## A puck it can stop dead (#352): along the ice, and slow or seen coming a long way, not a shot's danger.
static func easy(pk: Puck) -> bool:
	if pk.pos.y > EASY_Y:
		return false
	var sp := pk.vel.length()
	return sp < EASY_SLOW or (sp < EASY_FAST and pk.flight_t >= EASY_SEEN)


## Does the hand that holds the stick stop it (#525, Sean: "Goalie should not be able to catch the puck with the hand that
## holds the stick, only deflect it away")? The blocker, and the body behind it while the blocker's save is out: he'd be
## seen catching it in that hand.
static func off_stick_hand(g: Skater, part: String) -> bool:
	return part == "blocker" or (part == "torso" and g.save_move == Move.BLOCKER and move_k(g.move_t) > 0.0)


## Stops the puck: an easy one dead at its feet, or held with an opponent close (#352; a person's goalie as before); else
## the glove catches a shot slower than CATCH_MAX, the chest smothers one slower than CHEST_MAX, any part holds a puck
## slower than 7 m/s (held: the whistle), but never the stick hand (off_stick_hand, #525); the rest rebound: off the blocker out to its side, off the pads and the body out
## in front. A save with no move under way swings the limb that took it (only the look: the puck is already stopped).
static func save(m: Match, g: Skater, hit: Dictionary) -> void:
	var pk := m.puck
	var sp := pk.vel.length()
	var part: String = hit.get("part", "torso")
	var reflex := g.move_t < 0.0
	var soft := not g.played and easy(pk)
	var rival := rival_in(m, g) if soft else INF
	if soft and (rival >= FREEZE_T or not in_cover_zone(g.team, pk.pos)):
		# stopped dead; held (below) only with an opponent close and in front of its net, where a cover is allowed
		var goal := Rink.own_goal(g.team)
		var out := Rink.attack_sign(g.team)
		if sp >= 0.5:
			m.events.append({"kind": "save", "who": g.id, "pos": pk.pos, "speed": sp, "part": part,
					"move": MOVE_NAMES[g.save_move], "reflex": reflex, "dead": true})
			var was := (pk.pos.z - goal.z) * out
			pk.pos = g.pos + g.forward() * 0.55 + g.right() * float(hit["x"]) * 0.5
			pk.pos.y = pk.rest_y()
			var ahead := (pk.pos.z - goal.z) * out
			if was >= -0.05 and ahead <= BEHIND + 0.05 and ahead > -0.3 and absf(pk.pos.x - goal.x) >= Rink.NET_W * 0.5:
				pk.pos.z = goal.z + out * (BEHIND + 0.1)   # beside its post: in front of the line, where it plays it
			m.goalie_left[g.team] = Vector3.INF
			m.goalie_puck_t[g.team] = 0.0
		_dead(m, g)               # (a puck dying against its pads: dead there, the shot over)
		if rival < FREEZE_T:
			_play(m, g, rival)    # pressed out where it may not cover: it plays it at once
		return
	if reflex:
		start_move(g, move_for(float(hit["x"]), float(hit["y"])), MOVE_OUT * 0.8)
	g.set_state(Skater.State.SAVE)
	m.events.append({"kind": "save", "who": g.id, "pos": pk.pos, "speed": sp, "part": part,
			"move": MOVE_NAMES[g.save_move], "reflex": reflex})
	m.dead_by = -1
	if off_stick_hand(g, part):
		part = "blocker"
	elif sp < 7.0 or soft or (part == "glove" and sp < CATCH_MAX) or (part == "torso" and pk.pos.y > CHEST_Y and sp < CHEST_MAX) \
			or (part == "torso" and not reflex and sp < SMOTHER):
		m.give_puck(g)
		g.gloved = true
		g.hold_t = 0.0
		if g.played:
			g.pass_t = -1.0   # #103: a person holds the catch (person_step): pass, clear or freeze it, HOLD_MAX at most
			return
		m.whistle(g, "catch")
		return
	var out := g.forward()
	var side := 0.0
	if part == "blocker":
		side = REBOUND_BLOCKER              # turned away to the corner on its right
	elif part in ["pad_l", "pad_r", "glove"]:
		side = REBOUND_SIDE * signf(float(hit["x"]))
	var keep := REBOUND_KEEP
	if part in ["torso", "stick"]:
		keep = DEAD_KEEP          # #196: off the body or the paddle it drops at its feet, to cover, not back into the slot
	elif not reflex:
		side *= READ_SIDE         # #196: it read the shot and was out in time: the rebound goes wider and softer
		keep = READ_KEEP
	var dir := (out + g.right() * (side + m.rng.randf_range(-0.6, 0.6))).normalized()
	pk.vel = dir * (maxf(sp * keep, BLOCKER_PUSH) if part == "blocker" else sp * keep) + Vector3(0.0, m.rng.randf_range(0.0, 2.5), 0.0)
	pk.pos = g.pos + out * 0.55 + g.right() * float(hit["x"]) * 0.5 + Vector3(0.0, maxf(pk.pos.y, Rink.PUCK_H), 0.0)
	pk.flight_t = 0.0
	pk.shot_by = -1
	pk.last_touch = g.id
	pk.last_team = g.team

# --- A person in goal (#103) -------------------------------------------------------------------------------------------

## A person plays the goalie (#103, the owner: "add a goalie mode where the user can play as the goalie"): the left stick
## (`it.move`, turned by their camera) slides it round its crease at SPEED (MOVE_SLIDE of it during a save move), kept in
## front of its goal line, within PERSON_RANGE of the line's middle and PERSON_WIDE past the posts; it faces out from its
## net toward the puck as the AI does. `it.save` (a Move) starts a save move; `it.cover` drops on a loose puck in reach
## (the cover and the whistle, as the AI's) or freezes the one it holds. A catch is held (Goalie.save), not whistled:
## A (pass_held) charges a pass the left stick's way (straight up the ice with it centred) on the skaters' meter, LT
## (`it.shoot`, its press) clears it high up the ice that way, and after HOLD_MAX the whistle goes by itself. A on a slow
## loose puck in reach takes it onto the stick, play on.
static func person_step(m: Match, g: Skater, dt: float, it: Intent) -> void:
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var p := m.puck.pos
	var play := m.phase == Match.Phase.PLAY
	var lt_down := it.shoot and not g.lt_was
	var a_down := it.pass_held and not g.a_was
	g.lt_was = it.shoot
	g.a_was = it.pass_held
	if it.save > Move.NONE and start_move(g, it.save):
		m.events.append({"kind": "save_move", "who": g.id, "move": MOVE_NAMES[it.save]})
	if g.has_puck:
		g.vel = Vector3.ZERO
		if g.move_t < 0.0 and g.state == Skater.State.SAVE:
			g.set_state(Skater.State.GOALIE)
		if not play:
			g.pass_t = -1.0
			g.pass_charge = -1.0
			return
		g.hold_t += dt
		var way := person_way(it, out)
		g.facing = rotate_toward(g.facing, atan2(way.x, way.z), 8.0 * dt)
		if it.cover:
			m.events.append({"kind": "freeze", "who": g.id, "pos": p})
			m.whistle(g, "cover")
		elif lt_down:
			clear_puck(m, g, way)
		elif it.pass_held and (g.pass_t >= 0.0 or a_down):
			g.pass_t = g.pass_t + dt if g.pass_t >= 0.0 else 0.0
		elif not it.pass_held and g.pass_t >= 0.0:
			m.pass_puck(g, way, Match.pass_meter(g.pass_t), it.move.length() > 0.3)
			m.events[-1]["goalie"] = true
			g.pass_t = -1.0
		elif g.hold_t >= HOLD_MAX:
			m.whistle(g, "held")
		g.pass_charge = Match.pass_meter(g.pass_t) if g.has_puck and g.pass_t >= 0.0 else -1.0
		return
	g.pass_t = -1.0
	g.pass_charge = -1.0
	if play and (it.cover or a_down) and in_reach(m, g):
		if it.cover:
			_cover(m, g)
		else:
			m.give_puck(g)
			g.hold_t = 0.0
			m.events.append({"kind": "goalie_play", "who": g.id, "pos": p})
		return
	var top := SPEED * (float(MOVE_SLIDE[g.save_move]) if g.move_t >= 0.0 else 1.0)
	var want := Vector3(it.move.x, 0.0, it.move.z).limit_length(1.0) * top
	g.vel = g.vel.move_toward(want, ACCEL * dt)
	g.pos += g.vel * dt
	g.pos.y = 0.0
	keep_in_crease(g)
	var behind := (p.z - goal.z) * out <= BEHIND
	if behind:
		var side := clampf((p.x - g.pos.x) / 1.5, -1.0, 1.0)
		g.facing = wrapf(rotate_toward(g.facing, atan2(0.0, out) + side * out * POST_TURN, 10.0 * dt), -PI, PI)
	else:
		var look := Vector3(p.x - goal.x, 0.0, p.z - goal.z)
		if look.length() > 0.2:
			g.facing = rotate_toward(g.facing, atan2(look.x, look.z), 10.0 * dt)
	g.stride = fmod(g.stride + dt * 1.6 * g.vel.length() / SPEED, 1.0)
	if g.move_t >= 0.0 or g.state == Skater.State.CELEBRATE:
		return
	var want_state := Skater.State.BUTTERFLY if behind and play else Skater.State.GOALIE
	if g.state != want_state:
		g.set_state(want_state)


## Keeps a person's goalie in its crease (#103): in front of its goal line by PERSON_AHEAD, no further than PERSON_WIDE
## past either post, within PERSON_RANGE of the middle of the goal line. Its speed into a limit goes.
static func keep_in_crease(g: Skater) -> void:
	var goal := Rink.own_goal(g.team)
	var out := Rink.attack_sign(g.team)
	var half := Rink.NET_W * 0.5 + PERSON_WIDE
	if absf(g.pos.x - goal.x) > half:
		g.pos.x = goal.x + signf(g.pos.x - goal.x) * half
		g.vel.x = 0.0
	if (g.pos.z - goal.z) * out < PERSON_AHEAD:
		g.pos.z = goal.z + out * PERSON_AHEAD
		g.vel.z = 0.0
	var d := Vector3(g.pos.x - goal.x, 0.0, g.pos.z - goal.z)
	if d.length() > PERSON_RANGE:
		var n := d.normalized()
		g.pos = goal + n * PERSON_RANGE
		g.pos.y = 0.0
		g.vel -= n * maxf(g.vel.dot(n), 0.0)


## Which way a person's goalie passes or clears (#103): the left stick's way on the ice (`it.move`, already turned by
## the camera behind the goalie: up is up the ice), straight up the ice when it's centred; never back at its own goal
## line (turned to run along it at worst).
static func person_way(it: Intent, out: float) -> Vector3:
	var mv := Vector3(it.move.x, 0.0, it.move.z)
	if mv.length() < 0.3:
		return Vector3(0.0, 0.0, out)
	mv = mv.normalized()
	if mv.z * out < 0.15:
		mv.z = 0.15 * out
		mv = mv.normalized()
	return mv


## A loose puck a person's goalie can cover or play (#103): coverable from COVER_REACH, or any loose puck on the ice
## slower than PLAY_SPEED within COVER_REACH of its middle.
static func in_reach(m: Match, g: Skater) -> bool:
	if coverable(m, g, COVER_REACH):
		return true
	var pk := m.puck
	if not pk.loose() or pk.in_goal >= 0 or pk.pos.y > 0.3 or pk.frozen > 0.0 \
			or Vector3(pk.vel.x, 0.0, pk.vel.z).length() >= PLAY_SPEED:
		return false
	return g.pos.distance_to(Vector3(pk.pos.x, 0.0, pk.pos.z)) < COVER_REACH


## LT with the puck (#103): a hard lifted clear `way` at CLEAR_SPEED, CLEAR_LIFT above the ice. The pass event with
## "clear" and "goalie".
static func clear_puck(m: Match, g: Skater, way: Vector3) -> void:
	var v := way * CLEAR_SPEED * cos(CLEAR_LIFT) + Vector3(0.0, CLEAR_SPEED * sin(CLEAR_LIFT), 0.0)
	m._let_go(g, v, false, -1, false, 1.0)
	m.events[-1]["way"] = way
	m.events[-1]["clear"] = true
	m.events[-1]["goalie"] = true
	g.pass_t = -1.0
