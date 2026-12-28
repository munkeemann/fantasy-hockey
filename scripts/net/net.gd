class_name Net
extends Node
## Online play, ported from Slampipe's. One PC hosts: it runs the real match and the bots, exactly as in couch play.
## Others join over the internet or the home network (ENet over UDP, port 7777 unless Settings says otherwise) and play
## their skaters from their own PCs; every PC keeps its couch and its split screen.
##
## The host (Game, with this node as its child "Net"):
##   - takes joins on its join screen: a joining PC's devices join and walk their own steps (team, class, ready; #114)
##     and cursors like local ones ("net<peer>:kb1", "net<peer>:pad0", ...; Start is the host's), and every change goes
##     out as LOBBY (the join screen's people, their steps and cursors, the factions, the arena and the bots' classes);
##   - at a match's start sends START (both line-ups, the factions, the arena, who plays which skater, a keyframe of the
##     whole match);
##   - every tick gives each remote person's skater their latest Intent before Match.step: skate, sprint, shoot, pass
##     (A, #86), stop and backwards (#216) as held, the camera's aim ray, the right stick, and the one-tick presses (X, class ability,
##     body check) as counters, so a lost packet loses no press. A skater whose PC goes quiet keeps its
##     last intent for SILENT_HOLD, then a bot plays it until its intents come back; a PC that leaves hands its skaters
##     to bots for good;
##   - after every step sends a snapshot (scripts/net/snap.gd: the state as it changed, unreliable) and that step's
##     events (reliable), and STATUS when it stops stepping (paused, the final score: with a keyframe, so the last
##     picture always lands) or starts again.
## A client:
##   - keeps a mirror Match it never steps. Each tick it writes the next host tick into it from its snapshot buffer, a
##     few ticks behind the newest (the jitter buffer: DELAY_START ticks, more after a stall), and hands Game that
##     tick's events, so the skater views, cameras, HUD and sounds work as on the host;
##   - reads its own devices and cameras into its skaters' intents (aim included) and sends them every tick;
##   - draws its own people's skaters where the host will have them once it has used the intents on their way (#448,
##     scripts/net/own_skater.gd: `own`), so they answer the stick at once: each SNAP says which intent the host last used
##     for each remote person's skater. Only drawn: the mirror stays the host's, and so does every decision. Everybody
##     else, the puck off that person's stick and the meters are drawn those few ticks behind, as ever.
## What a client sends goes through NetGuard first (#547, scripts/net/net_guard.gd): a new message needs its row there. FairWatch and
## HostWatch (#548) take notes for the play log. The --net- flags below do nothing in an exported game (LaunchFlags).
## Both ends must play by the same rules (#350): HELLO carries PROTO and the build (build_id(): an exported game's stamp,
## or what the project's folder says), and the host turns a game away when the online version or the rules' fingerprint
## (RULES) differs. Two builds with the same fingerprint play together whatever their commits. Both people are told in
## plain words whose game is older and what to do (turned_away, away_words; the join screen adds the UPDATE button),
## and each game looks for an update. If the host leaves, clients go back to the menu and say so.
## A shot from another PC goes where that person's crosshair was: INTENT carries the camera's ray, not a point, and with
## `own` that camera is behind their skater where the host has it as the shot leaves (it was a round trip and the DELAY
## behind), so the puck leaves the blade they saw it leave. Their meter is still the mirror's, so what INTENT says of it
## (held, HELD_LAG; the drawn tick, fair_lag) is as it was.
## Through Steam (#532, scripts/net/steam_link.gd): a host with Steam running has a second door beside its port, so friends join
## from an invitation or the JOIN screen's list with no address (_steam_peer; a client's one line, _peer, is either kind).
## Not here: prediction of anything else (the presses, goalies, the puck, the others), lag compensation of hits, NAT
## punch-through, relays (see README, Playing online).
##
## Each person's hand (#44): a client's device joins with the side its person picked last time (PRESS "hand",
## from the client's Settings); the host keeps it in that person's joined entry, where X / H switches it, and LOBBY
## shows it to every PC (a client keeps its own people's for next time, Game.net_lobby). START's people carry it, so
## every PC builds the same Match (Match's hands); the snapshots carry Skater.stick_side from then on.
## Each person's skins (#361) the same way: a client's device joins with the skins its person picked last time (PRESS
## "skins", {look: skin}, from the client's Settings, cleaned by Skins.clean), the host keeps them in that person's joined
## entry, where L / Y ("skin") steps their class's, and LOBBY shows them to every PC (a client keeps its own people's).
## START's people carry each one's "skin", so every PC draws the same models; the snapshots carry Skater.skin after.
##
## A PC that drops and comes back (#529): HELLO carries "who", an id its game keeps to itself and the host, "run", this launch's,
## and "devs", its devices. The host keeps a dropped PC's places under its who (_seats) and gives them back (_give_back);
## the client tries to get back by itself for RETRY_SECS (_dropped).
##
## Test flags (tools/net_check.py): --drop-after=S[,D] (a client's line is dead for D s, 12, from S s into its first match), --net-who=X,
## --net-test (log positions, scripted input), --net-build=X (pose as a build of commit X
## from before the fingerprint), --net-stamp="N commit day word" (pose as an exported game with that build_stamp.txt;
## the word "same" is this checkout's own), --net-proto=N (pose as another online version),
## --leave-after=S (a client leaves S s into its first match), --net-goal-at=S (a host drops the
## puck into a net S s into play, so a test match has a goal), --bind=IP (listen on that address only),
## --net-hand=left|right (a client's --humans stand-ins join having picked that side, as if saved),
## --net-skin=<look>:<skin> (#361: ... and having picked that skin for that look, as if saved),
## --net-goalie (#103: a client's stand-in takes team 1's goal (#251: spot13), plays it as a person standing still and starts
## the glove save 0.2 s after the first puck drop), --net-draw (#299: a client's stand-in takes team 0's centre's spot and
## plays the faceoffs as a person: the left stick back, X as the puck has landed),
## --net-lag=MS[,JITTER[,LOSS]] (#448: a line this slow. Each end holds what it sends for half of MS, the round trip, and
## up to JITTER ms more, and loses LOSS % of its unreliable packets; give both ends the same),
## --net-remove-at=S (#551: a host removes the first other PC S s into its first match, or into the party), --net-block=ID (that Steam id is
## blocked here, this run),
## --net-own (#448: a client's stand-in stands, starts, turns, stops, backs off and winds up in a loop (OWN_LOOP), aiming
## with its camera, and both ends log its skater every tick), --net-feed=S (#448: a host puts the puck on the first
## online person's stick every S s of play), --net-no-own (a client draws its people's skaters as before #448).

## 1: the first online play (12 Dec 2026). 2: each person's hand (#44): PRESS carries a joining device's saved side
## ("hand"), "hand" is a join screen press, and LOBBY's people and START's carry it. 3: Directional passing (#52):
## INTENT's flags byte carries each person's Developer setting (16), and the host's Match steers their release by it;
## a host of version 2 would drop the bit and play a client's passes to the crosshair, so the two must not meet.
## The arena (#51) didn't bump it: LOBBY and START carry an "arena" (1 Castle, 2 Tavern), a new key in the same
## dictionary that a client reads with a default (the castle, all a host had before it); HELLO's build check already
## keeps both ends on the same build, and nothing in the sim depends on the arena.
## 4: the class ability button (#62): INTENT carries a third press counter (check, dash, ability), so each person is
## PERSON_BYTES 30, not 29. 5: the poke check's own button (Sean's hit/poke branch; it was his "3" before master took
## that number): a fourth press counter (check, dash, ability, poke), PERSON_BYTES 31. 6: the body check on LB (#75): a
## fifth press counter (body), PERSON_BYTES 32. 7: the stick check (#77): RB's poke counter goes (X is the stick check
## now), and each person's right stick rides along every tick (two s8, x and y: the stick check's aim), so INTENT has
## four press counters (check, dash, ability, body) and PERSON_BYTES is 33. 8: the pass on A (#86): the Dash's press
## counter goes and A rides as a held flag (16, the bit Directional passing had: that setting went), as shoot does, so
## INTENT has three press counters (check, ability, body) and PERSON_BYTES is 32; the skaters' fields changed too (the
## pass's meter and the call for a pass in, the dash's and spin's out), so the snapshots differ. 9: icing and offside
## (#107): START carries the host's "rules" ({icing, offside}, from its Developer page), which every PC's match plays
## by (a client's mirror only shows them: the host's sim makes the calls and sends the whistles as events). 10: the join
## screen's steps (#114): LOBBY's people carry their "step" (team, class, ready) and any class (two the same on a side
## too), a cursor of -2 is on the side's faction picker, and PRESS has "faction0_prev" ... "faction1_next" (a click on
## a faction picker's arrows) in place of "factions" (SWAP FACTIONS went). 11: a person in goal
## (#103): a client can take a goalie spot (people 6 and 7 in START), INTENT has five press counters (check, ability,
## body, cover, save) and a u8 save move after the right stick, so PERSON_BYTES is 35; the skaters' fields grew (played,
## lt_was, a_was), so the snapshots differ.
## 12: the Ranger (#115): a class "ranger", Skater.State.BOW and the arrow's skater fields (bow_at, arrow_*) in the
## snapshots; "bow", "arrow", "arrow_hit", "arrow_end" events. 13: the Paladin (#123): a class "paladin",
## Skater.State.SMITE and the smite's skater fields (smite_t, smite_at, smite_c); "smite", "smite_strike", "smite_hit"
## events and the check event's tier "brace".
## 14: the Sorcerer (#126): a class "sorcerer", Skater.State.CAST and the ice wall's and the pull's skater fields
## (cast_*, wall_*, pull_t) in the snapshots; "cast", "wall", "wall_fizzle", "wall_end", "wall_bump", "wall_puck",
## "attract" events. 15: the Druid (#141): a class "druid", Skater.State.ROOTS and the roots' and thorns' skater
## fields (roots_on, roots_at, roots_t, thorn_t, thorn_on, thorn_at, tangled); "roots_cast", "roots", "roots_none",
## "thorns" events. 16: the Sorcerer's freeze (#159) in place of her ice wall: the puck's "frozen" field and no
## skater wall_* fields or cast_dist in the snapshots; "freeze", "freeze_none", "thaw" events (no "cast" or "wall*").
## 17: the Paladin's holy light (#161, Y with the puck): the skater field holy_t in the snapshots; "holy_light",
## "holy_end", "holy_block" events and the check event's tier "holy".
## 18: the Sorcerer's mirrors (#163): her skater fields mirror_t, mirror_spot, mirror_side, mirror_live, mirror_pop and
## mirror_seed in the snapshots; "mirrors", "mirror_pop", "mirrors_end" events.
## 19: the faceoff's draw (#167): the phase stays FACEOFF while the dropped puck falls and the centres tap X (the host's
## sim decides); "draw_go", "draw_jump", "draw" events, and "faceoff" now comes as the puck is let go, not as play goes on.
## 20: the Ranger's rocket (ticket 162): the puck's "rocket", "drag" and "drag_t" fields; a "rocket" event.
## 21: the barbarian's blast and rebuff (#160, #168): the skater fields blast, blast_t, blast_at and the puck's blast in
## the snapshots; "blast_arm", "blast_lost", "blast_hit", "rebuff" events.
## 22: the Druid's penguin (ticket 164, Y with the puck): the skater fields penguin_t and shift_t in the snapshots;
## "penguin", "penguin_end" events.
## 23: holy light shrugs off the class abilities too (#177): "holy_block" with how "arrow", "roots", "swing",
## "smite", "blast"; "arrow_end" where "holy"; a "roots" event with target -1 when he lit up mid-cast; no "rebuff" on him.
## 24: the Cleric (#175): a class "cleric", Skater.State.BLESS, the skater fields shield_by, bless_on, bless_at and the
## puck's guide_t, guide_at, guide_by in the snapshots; "shield", "shield_none", "guided", "guide_end", "silenced" events.
## 25: the ice (#185): LOBBY and START carry the host's "ice" (Settings "ice", 1 Classic, 2 Polished, 3 Worn, 4 Frozen
## lake), which every PC lays down for the match (a view only: nothing in the sim depends on it).
## 26: the Rogue (#174): a class "rogue", Skater.State.THROW and the smoke bomb's, sneak attack's and pickpocket's
## skater fields (smoke_at, bomb_t, bomb_from, smoke_t, sneak, slid_ago, pick_from, pick_cd) and the puck's read_err
## in the snapshots; "smoke_throw", "bomb", "smoke", "smoke_end", "smoke_shot", "sneak_armed", "sneak", "pickpocket"
## events and the steal event's "by" "pickpocket".
## 27: the Monk (#173): a class "monk", Skater.State.FLURRY and the skater fields flurry_dir, burst_t, tip_t, tip_at in
## the snapshots; "flurry", "flurry_hit", "monk_burst", "monk_burst_end", "tip" events, a steal's and a holy_block's
## "flurry".
## 28: the bots' classes (#200): LOBBY and START carry the host's "bots" (Game.bot_picks: each side's three places, a
## class or "" for the usual fill), and PRESS has "bot00_prev" ... "bot12_next" (a click on a bot's arrows; team,
## place). A person's cursor of -10 and below is on a bot (Game.bot_cursor).
## 29: the armed shots (#198): Y with the puck arms the Ranger's rocket and the Cleric's guided shot for the next shot:
## the skater fields rocket_armed, guide_armed in the snapshots; "rocket_arm", "guide_arm", "charge_lost" events; the
## "rocket" event now comes with the armed shot (dist, edge, late).
## 30: the elven arena (#203): LOBBY's and START's "arena" can be 3 (Elven). It is sent as a number, and a build
## without it would clamp 3 to its last arena and play the tavern, so the two must not meet (a view only otherwise).
## 31: easy passing (#212): INTENT's flags byte carries each person's own Developer setting (32: Intent.easy_pass, from
## their PC's Settings), and the host's Match aims their A pass by it (Match.easy_aim); a host of version 30 would drop
## the bit and play a client's easy passes plain. The pass event gains "easy" ({to, why, lead, ang}).
## 32: backwards skating (#216): INTENT's flags byte carries RB / Z held (64: Intent.backward), and the snapshots the
## skater field backward (the view's reversed stride); a host of version 31 would drop the bit and skate a client
## forwards.
## 33: the three shots from LT (#217): the skater fields slap_t, slap_go, slap_target and the puck's shot_type and warn
## in the snapshots (the slap's wind-up drawn on clients); a "slap_windup" event, and the shot event's "type", "warn"
## and "hidden".
## 34 (#218): dangles: RB / Z with the puck rides INTENT's flag 64 as before, and the snapshots carry the new
## skater fields (dangle, dangle_t, hand_f, hand_z, the move's ends, rb_t, fake_t, sold_t: the puck's spot on the
## blade, Skater.blade), so a host of 33 would send a client a different skater layout.
## 35 (#227): the goalie's "tight" (set with the puck in close: the pads closed on the five-hole) in the snapshots'
## skater layout.
## 37: the block (#154; 36 went unused: the Druid's roots were to be it and came after, as 38): Skater.State.BLOCK and BLOCK_UP, the skater field call_t gone (A without the puck
## kneels instead of calling for a pass); "kneel", "kneel_up" events, the "call" event gone.
## 38 (#156): the Druid's line of roots holds skaters in place instead of tripping one: the skater fields roots_from,
## roots_n, rooted, root_t, root_for in the snapshots (roots_on went); the "roots" event's held list and end (no
## target, time or puck), and no "roots_none" (Y without the puck always casts).
## 39 (#242): the Sniper and the Dangler hidden and the heavy renamed the Barbarian: nothing new is sent (classes go by
## their keys, "heavy" still the heavy), but a host of 38 would step a person's or a bot's class onto a hidden one, and
## the two PCs would name and count the classes differently.
## 40 (#254): the orc warlord plays the Barbarian's abilities.
## 41 (#251): the join screen's spots: a person's "spot" (their place in the line-up) and "picked" class and the steps
## "side", "spot", "class", "ready" in LOBBY's people; presses "spot<team><place>" (a click on a spot), "class_prev",
## "class_next" (the arrows on one's own plank). START's line-ups go by spot, not by class order.
## 42 (#253): the Monk's burst is 3 s, his flurry's wait 7.5 s (10 after a burst), and his tips go on net whichever way
## he faces: a client's HUD counts the waits, so both PCs need the same numbers.
## 43 (#271): the bots' level (Settings "difficulty", 1 Expert, 2 Hard, 3 Normal, 4 Easy): LOBBY and START carry the
## host's "difficulty", and every PC's match plays by it (Match.difficulty: below Expert Bot.aim_error moves a bot's shot
## off its spot through the match's RNG). A client's BOTS plank shows the host's and does nothing, as its ARENA (the host
## picks; no new press). A host of 42 would send none and a client of 43 would build its match at Expert.
## 44: the Rogue's wrap-around (#283): Skater.State.WRAP, the skater fields wrap_side and wrap_t (sneak and slid_ago went);
## "wrap", "wrap_shot", "wrap_lost", "wrap_none" events (no "sneak_armed", "sneak"). And #278-#282, #285: the rocket's
## speed, the freeze's and shield's range, the roots' and swing's waits and the heavies' skating, which both PCs count.
## 45: the stick check goes where the left stick points (#294): INTENT loses the right stick (PERSON_BYTES 33), and the
## skater field stick_wait is gone.
## 46: the box score (#295): the snapshots' match object ends with everyone's counts (BoxScore.pack: goals, assists,
## shots, on goal, kills, blocks, steals, saves; 16 ints, sent as they change and in every keyframe), which the host counts
## and a client's scoreboard, pop-up points and final score show. A host of 45 would send a shorter match.
## 47: the round of #298-#303: concentration (Skater.root_by and conc_t, Puck.frozen_by, "conc_end" events), the aimed
## draw (the "draw" event's way and to, its pass's draw), the drop pass (the pass event's drop), the hats (the goal event's
## n, a longer goal pause) and the Sorcerer's waits and mirrors, which both PCs count. A host of 46 would send less.
## 48: the tournament online (#318): TOUR (the host's run, who plays the teammates, the screen to go to) and TOUR_ASK (a
## guest takes or gives up a teammate, or buys a card for it); START carries the run of a tournament match ("tour"), so every
## PC makes the same rival and wears the same cards.
## 49: pucks glance off bodies (#338), which both PCs count. A host of 48 would let them through.
## 50: skating backwards turns the skater up-ice, and checks made from it go ahead (#344). The host counts it and the snapshots carry
## it, with no new fields: the number keeps a host of 49, who'd play the old rule, from a client told the new one.
## 51 (#329): the perfect shots: the puck's perfect, fool and fool_t and the skater's slap_perfect in the snapshots, and
## INTENT's power byte, for a person with an aim, says how long LT was held by the meter on their own screen as they let go
## (Intent.held). A host of 49 or 50 would count its own, later one: the gold band missed by the lag, every time.
## 52 (#348): the one-timer is timed: INTENT carries the host tick its PC had drawn (u32 after the sequence number), so the
## host can judge a let-go where that person saw the puck (Net.fair_lag, Intent.lag); the skater fields of the swing
## (wind_t, swing_t, whiff, catch_t ...) in the snapshots; "whiff" and "swing_held" events.
## (#350, the fingerprint and whose game is older, didn't bump it: new keys in HELLO's and REFUSE's dictionaries, which an
## older game reads past.)
## 56 (#361; 53-55 went to other branches): skins. PRESS carries a joining device's "skins" ({look: skin}) and has the
## press "skin" (L / Y: the next skin of one's class); LOBBY's people carry "skins", START's people each one's "skin", and
## the snapshots the skater field skin. A host of 52 would draw every client's person in the default skin and send a
## shorter skater.
## 57 (#330): the run carries its bots' level ("difficulty", which START's "difficulty" plays by), and TOUR_ASK can carry
## "role" and "spot": a guest's class for the teammate it plays (Game.tour_asked).
## 58 (#390): the "deke_beat" event (a deke sold to the defenders ahead: Match._deke_beat) and the wider deke.
## 59 (#386-#389): the December classes: the Dragon-Knight, the Bulwark, the Riftweaver and the Bard (their skater fields
## and Puck.fire / ward ride the snapshots by themselves; an older game knows none of their classes).
## 60 (#428): START carries the host's announcer pack ("announcer": "english" or "elvish"), so every PC hears the same
## one; a host of 59 would send none and its guests would hear their own.
## 61 (#433): the scorer's celebration rides the snapshots (Skater.cheer, cheer_t: the belly slide or the knee); a game
## of 60 would draw every scorer with the team's cheer while the host's slid him across the ice.
## 62, three changes of 21 Dec 2026 together. #448: SNAP says, before the snapshot, which intent the host last used for each
## remote person's skater (u8 how many, then u8 skater, u32 number each; 0: none, or a bot plays it), so a client can draw its
## own people's skaters where the host will have them; an older game would read those bytes as the snapshot. #445: how near a
## hit was to killing him rides the snapshots (Skater.hit_force), and an older game's skaters would never leave the ice.
## #442, #446: so do the push's own rhythm (Skater.beat; stride is only the drawn skates' now) and the shot he let go (shot_kind).
## 64 (#485): the final horn is followed by a few seconds on the ice; STATUS says when the host goes on to the score
## ("done"), and everyone goes with it.
## 65 (#476): the Bulwark's blizzard: Skater.storm_t, chill_t and chill_by in the snapshots, his ward pass's fields gone.
## 66 (#505): a light hit's stagger (Skater.reel in the snapshots): no shot, pass or check until he is over it.
## 67 (#507): a kneeling skater stops a puck from any side, and a high one glances off his body.
## 68 (#508): the Dragon-Knight's breath slows (Skater.singe_t in the snapshots) instead of killing.
## 69 (#511): the puck is carried further out the bigger he is, and with it the faceoff places, a pinned man's puck and how
## far out a deke beats a man: the rules changed, nothing in the messages.
## 70 (#521): a deke or a fake no longer stops a body check, only a stick check: the rules changed, and a "poke_none"
## event.
## 71 (#524, #525, #526): the stick check and the dangles reach further, a goalie's stick hand never holds the puck
## (Skater.gloved in the snapshots) and the boards and posts give back less.
## 72 (#529-#531; the round after 71): HELLO carries "who", "run" and "devs", and PRESS can be "gone"
## (that device was unplugged); a dropped PC gets its people's skaters back. And Steam (#532): HELLO and WELCOME carry
## the Steam "name", the join screen's people and START's theirs, TOUR "names".
## 73 (#542): the join screen can be a party (Party): LOBBY carries "party" (ranked, unranked) and "queued", PRESS can be
## "party_ready" and "party_start", and a party of three turns a fourth PC away.
## 74: the skater field shot_way (#443).
## 75 (#551): PEOPLE, from the host: the PCs in its game, each with its name, its people's tags and its Steam id; REFUSE's "final"
## (don't try again) and BYE's "removed".
## Also 75 (#553): MOVE (a party's leader sends its people to another host's match), HELLO's "match", "of", "people" and "quit" (who comes along to
## it, or back home), BYE's "again", LOBBY's "search" (MatchSearch).
## 76 (#563): CUP and CUP_ASK, a tournament between people (CupRun), START's "cup", and skaters that sit out (Match.sit_out) in the snapshots.
const PROTO := 76
## What both ends must have the same of (#350): the sim; the messages and snapshots; game.gd, which fills and reads the
## messages (the join screen's steps, START, the tournament) and sets the match up from them; settings.gd, whose lists
## the arena, ice and difficulty numbers point into; ui_text.gd, whose lists of classes and factions the tournament and
## the join screen go by. A folder ends in "/": every .gd straight in it. rules_print() and tools/rules_print.py (which
## reads this list: keep it JSON) make the fingerprint of them.
const RULES := ["scripts/sim/", "scripts/net/", "scripts/game.gd", "scripts/settings.gd", "scripts/view/ui_text.gd"]
const DEFAULT_PORT := 7777
const MAX_PEERS := 5
const MAX_CUP_PEERS := 23        # ... in a tournament between people (#563: 8 teams of 3)
const RETRY_SECS := 60.0         # s: a client whose line dropped keeps trying to get back this long (#529)
const RETRY_GAP := 1.0           # ... this long after each try
const CONNECT_SECS := 8.0        # a client gives up connecting after this long
const STEAM_CONNECT_SECS := 25.0 # ... through Steam, which finds a way first (its network may still be waking up)
const STEAM := "steam:"          # an address that is a host's Steam id: "steam:<id>" (#532)
const SILENT_HOLD := 0.5         # s: a remote skater keeps its last intent this long after its PC goes quiet, then a bot
const FIRST_GRACE := 3.0         # s: before a PC's first intent arrives its skater stands still this long
const PEER_TIMEOUT := [32, 4000, 8000]   # ENet: a peer that stops answering is dropped after 4 to 8 s
const DELAY_START := 4           # ticks a client draws behind the newest snapshot (66 ms)...
const DELAY_MIN := 3
const DELAY_MAX := 18            # ...growing by one after every stall, back down after a calm while
const CALM_TICKS := 600
const CATCH_UP := 5              # ticks further behind than wanted before a client skips one to catch up
const JUMP := 90                 # ticks behind: jump straight to the newest
const KEEP := 150                # ticks of snapshots a client keeps
const RECENT_MAX := 5
const CFG := "user://online.cfg"
const POS_EVERY := 10            # --net-test: positions logged every this many host ticks
const LAG_STEADY := 3.0          # ticks a let-go may lag more than that person's usual (#348: no claiming more just for the swing) ...
const LAG_SPARE := 8.0           # ... and more than 1.5 times the round trip this PC measures (the client's DELAY, the ticks' ends)
const OWN_LOOP := 440            # --net-own: ticks of the stand-in's loop (_own_input)
const BYE_GAP := 100             # ms between a goodbye leaving and the connection closing (so it lands first)
const TEST_QUIT := 7.0           # --net-test: quit this long after the final horn (#485: the ending first), or after being turned away
const PRESSES := 5               # INTENT's press counters: X (check), class ability, body check, a goalie's cover and
                                 # save move (#103)
const PERSON_BYTES := 33         # INTENT: one person's (u8 id, u8 flags, PRESSES press counters, s16 x2 move, s16 x3
                                 # aim, 7-byte aim_from, 7-byte target, u8 power (a person's: the hold, #329), u8 the last save
                                 # move: Goalie.Move, #103). flags: 1 sprint,
                                 # 2 shoot, 4 stop, 8 away, 16 pass (A held, #86), 32 easy passing (#212),
                                 # 64 backwards (RB / Z held, #216)

enum Role { OFF, HOST, CLIENT }
enum Msg { HELLO = 1, WELCOME, REFUSE, LOBBY, PRESS, START, SNAP, EVENTS, INTENT, STATUS, BYE, TOUR, TOUR_ASK, PEOPLE, MOVE, CUP, CUP_ASK }
## What a joining PC's devices may press on the host's join screen (Game._lobby_input does them as it does a local
## device's, but START on the button row does nothing for them and BACK there only gives up their spot: the host starts,
## and only the host leaves the screen).
## A new message from a client: NetGuard's header says what it needs there (#547).
const LOBBY_PRESSES := ["join", "left", "right", "up", "down", "team_prev", "team_next", "hand", "back", "cancel",
		"faction0_prev", "faction0_next", "faction1_prev", "faction1_next", "skin", "gone",   # (gone, #530: that device was unplugged)
		"bot00_prev", "bot00_next", "bot01_prev", "bot01_next", "bot02_prev", "bot02_next",   # #200: team, place
		"bot10_prev", "bot10_next", "bot11_prev", "bot11_next", "bot12_prev", "bot12_next",
		"spot00", "spot01", "spot02", "spot03", "spot10", "spot11", "spot12", "spot13", "class_prev", "class_next",
		"party_ready", "party_start"]   # #251

var game: Node                   # scripts/game.gd
var role := Role.OFF
var port := DEFAULT_PORT
var bind_ip := "*"               # the host listens here (tools: "127.0.0.1", so no firewall question)
var address := ""                # client: who it joined
var status := ""                 # the join screen's status line
var status_bad := false
var my_id := 0
var build := {}                  # this build: build_id() (or --net-build= / --net-stamp= for tests)
var proto := PROTO               # (--net-proto= for tests)
var host_build := {}             # client: the host's
## The last join that failed because the two games are different versions (#350): {side: older()'s answer seen from this
## PC, mine, theirs: the two builds}; {} when there's none. A client's is its own join, a host's somebody else's.
var turned_away := {}
var verbose := false             # print what happens (command-line host / join, tools)
var test := false                # --net-test

var steam: SteamLink             # #532: names, invitations, and lines that need no address
var people := People.new(self)   # #551: who is on the other PCs; removing one
var _peer: MultiplayerPeer       # the port (ENet); a client's: its line to the host, ENet or Steam's
var _steam_peer: MultiplayerPeer # the host's other door: friends who come through Steam (null: none)
var _by_steam := {}              # host: peer id -> true: that PC came through Steam
var host_name := ""              # client: the host's Steam name ("": none, or not known yet)
var names := {}                  # client: the PCs' Steam names in the host's tournament, by device prefix ("net5", "" the host's)
var _connecting := -1.0          # client: seconds spent connecting (-1: not connecting)
var _match_n := 0                # which match (both ends count: START carries it)
var _snap := NetSnap.new()
var guard := NetGuard.new()      # host: what other PCs send, looked at before it counts (#547)
var watch := FairWatch.new()     # host: notes for a person to look at, on how other PCs' people play (#548)
var host_watch := HostWatch.new()   # client: ... and on what the host sends
var own := OwnSkater.new()       # client: this PC's people's skaters as drawn (#448)

var _who := ""                   # #529: this game's own id, so a host knows it again after a drop (HELLO only: no one else sees it)
var _run := ""                   # ... and this launch of it
var _retry := {}                 # client: getting back after a drop: {addr, port, until, at (_t of the next try)}
var _drop_after := -1.0          # --drop-after: seconds into the first match (tools: the line goes, no goodbye)
var _mute_from := -1.0           # ... when that is (_t)
var _mute_secs := 12.0           # ... and how long nothing gets through, either way
var _mute_until := -1.0

# host
var _peers := {}                 # peer id -> {ok, build, kick: msec or -1, who, run, devs (its devices), guest (#553: only for the match)}
var _seats := {}                 # who -> {device there: {j: its joined entry or {}, hand, skins, mate}}: PCs that dropped (#529)
var _presses := {}               # remote device -> Array of press batches (the join screen; one batch a tick)
var _hands := {}                 # remote device -> the side its person picked (+1.0 / -1.0; #44), from its PRESS
var _skins := {}                 # remote device -> the skins its person picked ({look: skin}; #361), from its PRESS
var _remote := {}                # skater id -> {peer, dev, got, has, seq, move, sprint, shoot, stop, away, aim, from,
								 #   target, power, cnt, pend, botted, gone}
var _tick := 0                   # ticks stepped this match
var _stepped := false            # stepped since the last begin_tick
var _hold := true
var _paused := false
var _done := false
var _last_lobby := ""
var _goal_at := -1.0             # --net-goal-at
var _remove_at := -1.0           # --net-remove-at

# client
var _known: Array = []           # the latest snapshot, decoded (NetSnap.grab's shape)
var _buf := {}                   # host tick -> state
var _events := {}                # host tick -> events
var _late: Array[Dictionary] = []  # events that came after their tick was drawn
var _early: Array = []           # snapshots that came before their START
var _latest := -1
var _rt := -1                    # the host tick drawn now
var _delay := DELAY_START
var _calm := 0
var _filling := true             # waiting for the buffer to fill (the start, after a stall)
var _cnt := {}                   # skater id -> press counters [check, ability, body, cover, save]
var _held := {}                  # skater id -> how long LT was held as it was let go, by the meter drawn here (#329)
var _save_mv := {}               # skater id -> the last save move a person in goal started (#103)
var _seq := 0
var host_hold := false           # the host isn't stepping (paused, the final score)
var host_paused := false
var host_done := false           # #485: the host is at the final score
var advanced := false            # the last client_advance drew a new tick
var stalls := 0                  # (tools) ticks a client had nothing new to draw while the host was playing
var skips := 0                   # (tools) ticks a client skipped to catch up
var _fakes_sent := false
var _leave_after := -1.0         # --leave-after: seconds into the first match
var _left_at := -1.0
var _test_move := {}             # client --net-test: {id, from, to}
var _test_go := false            # client --net-draw: the faceoff's puck has landed, X next
var _test_hand := 0.0            # client --net-hand: the side its stand-ins picked
var _test_skin := []             # client --net-skin=<look>:<skin> (#361): [look, skin] its stand-ins picked
var test_goalie := false         # client --net-goalie (#103): its stand-in takes a goal
var test_draw := false           # client --net-draw (#299): its stand-in takes the centre's spot and the draw, the stick back
var _lag := PackedFloat32Array([0.0, 0.0, 0.0])   # --net-lag: ms of round trip, ms of jitter, share lost
var _line: Array = []            # ... what's held back: [msec it leaves, to, bytes, reliable]
var _lag_rng := RandomNumberGenerator.new()
var _own_test := false           # --net-own
var _own_mv := Vector3.ZERO      # ... the stick and LT it sent last
var _own_lt := false
var _own_yaw := 0.0              # ... the way its loop goes this time round (0: up the ice, +z)
var _feed := -1.0                # --net-feed: every so many s ...
var _feed_t := 0.0               # ... of play since the last
var _over_logged := false
var _pending := []               # client: packets that came in with the host's disconnect (see _stash)
var _t := 0.0
var bytes_sent := 0              # (tools) payload bytes and packets this PC sent, and snapshots
var packets_sent := 0
var snap_bytes := 0
var snaps := 0
var events_in := {}              # (tools) client: events handed to Game, by kind
static var fake_ips: Array = []      # tools: stand-in addresses for the host's line
static var fake_recent: Array = []   # tools: stand-in recent hosts


func _ready() -> void:
	build = build_id()
	guard.stand_ins = LaunchFlags.stand_ins()
	for a in LaunchFlags.user():   # (#547: an exported game has none of the --net- ones)
		if a.begins_with("--net-build="):
			build = {"commit": a.substr(12), "build": ""}
		elif a.begins_with("--net-stamp="):
			build = stamp_build(a.substr(12).replace(" same", " " + rules_print()))
		elif a.begins_with("--net-proto="):
			proto = int(a.substr(12))
		elif a == "--net-test":
			test = true
		elif a.begins_with("--drop-after="):
			var ds := a.substr(13).split_floats(",")
			_drop_after = ds[0]
			_mute_secs = ds[1] if ds.size() > 1 else 12.0
		elif a.begins_with("--net-who="):
			_who = a.substr(10)
		elif a.begins_with("--leave-after="):
			_leave_after = float(a.substr(14))
		elif a.begins_with("--net-goal-at="):
			_goal_at = float(a.substr(14))
		elif a.begins_with("--bind="):
			bind_ip = a.substr(7)
		elif a.begins_with("--net-hand="):
			_test_hand = -1.0 if a.substr(11) == "left" else 1.0
		elif a.begins_with("--net-skin="):
			_test_skin = [a.substr(11).get_slice(":", 0), a.substr(11).get_slice(":", 1)]
		elif a.begins_with("--net-lag="):
			var ms := a.substr(10).split_floats(",")
			for i in mini(ms.size(), 3):
				_lag[i] = ms[i] / (100.0 if i == 2 else 1.0)
		elif a == "--net-own":
			_own_test = true
		elif a == "--net-no-own":
			own.on = false
		elif a.begins_with("--net-feed="):
			_feed = float(a.substr(11))
		elif a.begins_with("--net-remove-at="):
			_remove_at = float(a.substr(16))
		elif a.begins_with("--net-block="):
			Blocked.add(int(a.substr(12)), "")
		elif a == "--net-goalie":
			test_goalie = true
		elif a == "--net-draw":
			test_draw = true
	if _who == "":
		_who = _own_id()
	_run = _new_id()
	steam = SteamLink.new()
	steam.name = "SteamLink"
	steam.net = self
	add_child(steam)
	steam.begin()


func _exit_tree() -> void:
	stop("The host closed the game.")
	steam.end()


func is_host() -> bool:
	return role == Role.HOST


func is_client() -> bool:
	return role == Role.CLIENT


func online() -> bool:
	return role != Role.OFF


func _log(s: String) -> void:
	if verbose:
		print("net: %s %s" % ["H" if role == Role.HOST else ("C" if role == Role.CLIENT else "-"), s])


## A line in the log from Game (tools).
func say(s: String) -> void:
	_log(s)


# --- starting and stopping ---

## Hosts on this port. "" when it's up, else what went wrong (for the person).
func host(p: int) -> String:
	stop()
	var peer := ENetMultiplayerPeer.new()
	if bind_ip != "*":
		peer.set_bind_ip(bind_ip)
	var err := peer.create_server(p, MAX_CUP_PEERS)   # (_on_hello turns away who is too many)
	if err != OK:
		return "Couldn't host on port %d (%s). Another program may be using it: pick another port in Settings." % [p,
				error_string(err)]
	_peer = peer
	peer.peer_connected.connect(_on_connected.bind(false))
	peer.peer_disconnected.connect(_on_disconnected)
	role = Role.HOST
	port = p
	my_id = 1
	turned_away = {}
	_number_build()
	_peers.clear()
	_presses.clear()
	_hands.clear()
	_skins.clear()
	_remote.clear()
	_seats.clear()
	guard.clear()
	watch.clear()
	people.opened()
	_last_lobby = ""
	_hold = true
	_match_n = 0
	steam.begin()   # (Steam may have been started since)
	_open_steam()
	_log("hosting on port %d (%s), build %s, online version %d" % [p, bind_ip, build_text(build), proto])
	return ""


## The host's door for Steam friends, as soon as Steam is there.
func _open_steam() -> void:
	if _steam_peer != null or not steam.on:
		return
	_steam_peer = steam.host_peer()
	if _steam_peer != null:
		_steam_peer.peer_connected.connect(_on_connected.bind(true))
		_steam_peer.peer_disconnected.connect(_on_disconnected)
		steam_changed()


## Whether this client's line goes through Steam.
func over_steam() -> bool:
	return role == Role.CLIENT and address.begins_with(STEAM)


## Client: whose game it is, in words.
func where() -> String:
	if over_steam():
		return "%s's game" % (host_name if host_name != "" else "your friend")
	return "%s, port %d" % [address, port]


## Steam came, went, or has a lobby for us now: the join screen's line says so.
func steam_changed() -> void:
	if game != null and game.menus != null:
		game.steam_changed()


## Starts joining a host. addr may be "name", "1.2.3.4" or "1.2.3.4:7777" (its port wins). "" when it's trying (the
## status line follows it), else what went wrong.
func join(addr: String, p: int, again := false) -> String:
	var back := _retry
	stop()
	if again:
		_retry = back
	var a := addr.strip_edges().replace(" ", "")
	var by_steam := a.begins_with(STEAM)
	if not again:
		host_name = ""
	if a.count(":") == 1 and not by_steam:
		var pp := a.get_slice(":", 1)
		if pp.is_valid_int():
			p = int(pp)
		a = a.get_slice(":", 0)
	if a == "":
		return "Type the host's address first."
	if (p <= 0 or p > 65535) and not by_steam:
		return "The port has to be a number from 1 to 65535."
	var peer: MultiplayerPeer
	if by_steam:
		peer = steam.join_peer(int(a.substr(STEAM.length())))
		if peer == null:
			return "Steam isn't running. Start Steam, then join again."
	else:
		peer = ENetMultiplayerPeer.new()
	var local := 0
	if bind_ip != "*" and not by_steam:
		# Tools: this end on that address too (a local port of its own, as ENet binds a client only with one).
		(peer as ENetMultiplayerPeer).set_bind_ip(bind_ip)
		local = 20000 + OS.get_process_id() % 20000
	var err := OK if by_steam else (peer as ENetMultiplayerPeer).create_client(a, p, 0, 0, 0, local)
	if err != OK:
		return "Couldn't find %s (%s). Check the address." % [a, error_string(err)]
	_peer = peer
	turned_away = {}
	_number_build()
	peer.peer_disconnected.connect(_stash)
	role = Role.CLIENT
	address = a
	port = p
	_connecting = 0.0
	_match_n = 0
	_fakes_sent = false
	_clear_mirror()
	people.opened()
	host_hold = false
	host_paused = false
	host_done = false
	if not again:
		_set_status("Connecting to %s ..." % where(), false)
	_log("joining %s:%d, build %s, online version %d" % [a, p, build_text(build), proto])
	return ""


## Leaves online play (both ends; nothing when off). A host tells its clients why first.
func stop(why: String = "The host left the game.") -> void:
	_retry = {}
	_host_notes()
	steam.cancel()
	if _peer == null:
		role = Role.OFF
		return
	if _peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		var said := false
		if role == Role.HOST and peer_count() > 0:
			_broadcast(Msg.BYE, {"why": why})
			said = true
		elif role == Role.CLIENT and _connecting < 0.0:
			_send(1, Msg.BYE, {})
			said = true
		if said:
			_drain(true)
			# Out now, and a moment before the disconnect follows it (else the other end may get both at once and
			# ENet drops the goodbye with the connection).
			if _peer is ENetMultiplayerPeer:
				(_peer as ENetMultiplayerPeer).host.flush()   # (Steam sends by itself)
			OS.delay_msec(BYE_GAP)
		_peer.close()
	if _steam_peer != null:
		_steam_peer.close()
	_log("stopped" + summary())
	_peer = null
	_steam_peer = null
	_by_steam.clear()
	people.closed()
	names.clear()
	role = Role.OFF
	my_id = 0
	_connecting = -1.0
	_peers.clear()
	_presses.clear()
	_hands.clear()
	_skins.clear()
	_remote.clear()
	_clear_mirror()


func _clear_mirror() -> void:
	_known = []
	_buf.clear()
	_events.clear()
	_late.clear()
	_early.clear()
	_line.clear()
	own.clear()
	_latest = -1
	_rt = -1
	_cnt.clear()
	_save_mv.clear()
	_held.clear()
	_pending.clear()


func _set_status(s: String, bad: bool) -> void:
	status = s
	status_bad = bad


# --- every tick ---

## First thing every physics tick (Game.step_tick): the network's news.
func begin_tick(dt: float) -> void:
	_t += dt
	if _peer == null:
		steam.pump(dt)
		if _peer == null and not _retry.is_empty() and _t >= float(_retry.at):
			var err := join(_retry.addr, _retry.port, true)
			if err != "":
				_fail(err)
		return
	if _t < _mute_until:
		return
	_drain()
	if role == Role.HOST:
		steam.begin()   # (not up yet: it looks again now and then)
		_open_steam()
	# Packets first: a host's goodbye (why it went) comes just before its disconnect.
	var got := _read(_peer)
	if _steam_peer != null:
		got.append_array(_read(_steam_peer))
	var line := _peer
	steam.pump(dt)   # (after the reading: Steam's news of a hang-up throws away what wasn't read)
	if _peer != line:
		return   # (an invitation was taken: this isn't that game any more)
	got.append_array(_pending)
	_pending = []
	for g in got:
		if _peer == null:
			return
		_on_packet(g[0], g[1])
	if _peer == null:
		return
	if role == Role.CLIENT:
		var st := _peer.get_connection_status()
		if _connecting >= 0.0:
			if st == MultiplayerPeer.CONNECTION_CONNECTED:
				_connecting = -1.0
				_set_status("Connected. Checking that both games are the same version ...", false)
				var pp := (_peer as ENetMultiplayerPeer).get_peer(1) if _peer is ENetMultiplayerPeer else null
				if pp != null:   # (as the host does: both ends know of a drop within seconds, #529)
					pp.set_timeout(PEER_TIMEOUT[0], PEER_TIMEOUT[1], PEER_TIMEOUT[2])
				var hello := {"proto": proto, "build": build, "who": _who, "run": _run, "devs": game.own_devices(), "name": steam.my_name}
				hello.merge(game.party.seek.hello())   # #553
				_send(1, Msg.HELLO, hello)
				_log("connected, hello sent")
			elif st == MultiplayerPeer.CONNECTION_DISCONNECTED or _connecting > (STEAM_CONNECT_SECS if over_steam() else CONNECT_SECS):
				if over_steam():
					_fail("No answer from %s. Check that it's still open and that you're both online in Steam, then try again." % where())
					return
				_fail("No answer from %s, port %d. Check the address, that the host pressed HOST and is on the join " \
						% [address, port] + "screen, and that Tailscale is on at both ends if you play over the internet.")
				return
			else:
				_connecting += dt
		elif st == MultiplayerPeer.CONNECTION_DISCONNECTED:
			_dropped()
			return
		if _mute_from > 0.0 and _t >= _mute_from:
			_mute_from = -1.0
			_mute_until = _t + _mute_secs
			_log("the line goes dead for %.0f s (--drop-after)" % _mute_secs)
			return
		if _left_at > 0.0 and _t >= _left_at:
			_left_at = -1.0
			_log("leaving (--leave-after)" + summary())
			if test:
				game.quit_soon(2.0)   # a test run: nothing more to see here
			game.enter_menu()
			return
	if role == Role.HOST:
		_host_status()
		people.tick(dt)
		var now := Time.get_ticks_msec()
		for id in _peers.keys():
			if not _peers[id].ok and int(_peers[id].kick) < 0 and now - int(_peers[id].get("at", now)) > NetGuard.HELLO_SECS * 1000.0:
				_peers[id].kick = now   # (#547: it never said who it is)
			var kick: int = _peers[id].kick
			if kick >= 0 and now >= kick and _peer != null:
				_peers[id].kick = -1
				_cut(id)


## What came over a line, [[from, packet], ...].
func _read(line: MultiplayerPeer) -> Array:
	line.poll()
	var got := _pending
	_pending = []
	if line.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		while line.get_available_packet_count() > 0:
			got.append([_from(line), line.get_packet()])
	return got


## Who sent the next packet of a line. (A client hears only the host; Steam's line no longer says once it's closing.)
func _from(line: MultiplayerPeer) -> int:
	return 1 if role == Role.CLIENT else line.get_packet_peer()


## Host: hangs up on a PC.
func _cut(id: int, now := false) -> void:
	var line := _steam_peer if _by_steam.has(id) else _peer
	_by_steam.erase(id)
	if line != null:
		line.disconnect_peer(id, now)


## Client: the host's connection went. ENet drops what's still queued when it closes, so keep it for begin_tick.
func _stash(_id: int) -> void:
	while _peer != null and _peer.get_available_packet_count() > 0:
		_pending.append([_from(_peer), _peer.get_packet()])


func _fail(why: String) -> void:
	_log("failed: " + why)
	if not _retry.is_empty() and _t < float(_retry.until) and turned_away.is_empty():
		var back := _retry
		stop()
		back.at = _t + RETRY_GAP
		_retry = back
		return
	stop()
	if game != null and game.party.seek.lost(why, true):   # #553: a party on its way goes home
		return
	_set_status(why, true)
	if test:
		game.quit_soon(TEST_QUIT)
	if game != null:
		game.net_failed(why)


## Client: the line dropped with no goodbye (#529). Back to the join screen, which says so while this keeps trying to get
## back in: the host still has this PC's people's places. Leaving that screen (stop) gives up.
func _dropped() -> void:
	if my_id == 0 or game.party.seek.before_match():
		_lost("The connection to the host dropped.", "DISCONNECTED", true)
		return
	var addr := address
	var p := port
	_log("dropped: trying to get back")
	stop()
	game.net_dropped()
	_retry = {"addr": addr, "port": p, "until": _t + RETRY_SECS, "at": _t + RETRY_GAP}
	_set_status("The connection dropped. Getting you back into the game ...   (BACK gives up)", false)


func _lost(why: String, title := "DISCONNECTED", again := false) -> void:
	_log("lost: " + why)
	stop()
	if game != null and game.party.seek.lost(why, again):   # #553
		return
	if test:
		game.quit_soon(TEST_QUIT)
	if game != null:
		game.net_lost(why, title)


# --- messages ---

func _send(to: int, type: int, d: Dictionary) -> void:
	_send_raw(to, _pack(type, d), true)


func _pack(type: int, d: Dictionary) -> PackedByteArray:
	var b := PackedByteArray([type])
	b.append_array(var_to_bytes(d))
	return b


func _send_raw(to: int, bytes: PackedByteArray, reliable: bool) -> void:
	if _peer == null:
		return
	if _lag[0] > 0.0:
		if reliable or _lag_rng.randf() >= _lag[2]:
			_line.append([Time.get_ticks_msec() + int(_lag[0] * 0.5 + _lag_rng.randf() * _lag[1]), to, bytes, reliable])
		return
	_put(to, bytes, reliable)


## --net-lag: what has been held back long enough leaves, in order (all: everything, now).
func _drain(all := false) -> void:
	var now := Time.get_ticks_msec()
	while not _line.is_empty() and (all or now >= int(_line[0][0])):
		var p: Array = _line.pop_front()
		if int(p[1]) == 1 and role == Role.CLIENT or _peers.has(int(p[1])):
			_put(p[1], p[2], p[3])


func _put(to: int, bytes: PackedByteArray, reliable: bool) -> void:
	if _t < _mute_until:
		return
	var line := _steam_peer if _by_steam.has(to) else _peer
	if line == null:
		return
	# Steam has no "unreliable but in order": its library sends that as reliable, and one lost snapshot would hold up
	# all after it. Plain unreliable is fine: a snapshot or an intent older than the last is dropped here anyway.
	line.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable \
			else (MultiplayerPeer.TRANSFER_MODE_UNRELIABLE if line == _steam_peer or over_steam() else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)
	line.transfer_channel = 0   # ENet keeps reliable and unreliable packets on channels of their own
	line.set_target_peer(to)
	line.put_packet(bytes)
	bytes_sent += bytes.size()
	packets_sent += 1


## Host: to every client that passed the version check.
func _broadcast(type: int, d: Dictionary) -> void:
	_broadcast_raw(_pack(type, d), true)


func _broadcast_raw(bytes: PackedByteArray, reliable: bool) -> void:
	for id in _peers:
		if _peers[id].ok:
			_send_raw(id, bytes, reliable)


func _on_packet(from: int, pkt: PackedByteArray) -> void:
	if pkt.is_empty():
		return
	var type := pkt[0]
	if role == Role.HOST:
		_from_client(from, type, pkt)
		return
	if type == Msg.SNAP:
		if role == Role.CLIENT and from == 1:
			_on_snap(pkt)
		return
	var d: Variant = bytes_to_var(pkt.slice(1))
	if not (d is Dictionary):
		return
	if role == Role.CLIENT and from == 1:
		match type:
			Msg.WELCOME:
				_retry = {}
				my_id = int(d.get("id", _peer.get_unique_id()))
				host_build = read_build(d.get("build"))
				_set_status("Connected. Waiting for the host's join screen ...", false)
				host_name = SteamLink.clean_name(str(d.get("name", "")))
				if not over_steam():
					remember(address, port)
				_log("welcome, id %d%s" % [my_id, ", " + host_name if host_name != "" else ""])
			Msg.REFUSE:
				_on_refused(d)
			Msg.LOBBY:
				game.net_lobby(d)
				_log("lobby: %d joined, arena %s, ice %s, difficulty %s, bots %s" % [(d.get("joined", []) as Array).size(),
						arena_text(game.arena), ice_text(), difficulty_text(game.host_difficulty),
						game.bot_picks_text(game.bot_picks)])
				_test_join(d.get("joined", []))
			Msg.START:
				_on_start(d)
			Msg.TOUR:
				names = {}
				var who_is: Variant = d.get("names")
				if who_is is Dictionary:
					for k in who_is:
						names[str(k)] = SteamLink.clean_name(str(who_is[k]))
				game.net_tour(d)
			Msg.CUP:
				game.cup.told(d)   # #563
			Msg.EVENTS:
				if int(d.get("n", -1)) == _match_n:
					var k := int(d.get("k", 0))
					var evs: Array = d.get("ev", [])
					if k <= _rt:
						for e in evs:
							_late.append(e)
					else:
						if not _events.has(k):
							_events[k] = []
						(_events[k] as Array).append_array(evs)
			Msg.STATUS:
				host_hold = bool(d.get("hold", false))
				host_paused = bool(d.get("paused", false))
				host_done = bool(d.get("done", false))
				_on_status_key(d)
			Msg.PEOPLE:
				people.told(d)
			Msg.MOVE:
				game.party.seek.told(NetGuard.read_move(d))   # #553
			Msg.BYE:
				_lost(str(d.get("why", "The host left the game.")).left(300), "REMOVED FROM THE GAME" if d.get("removed") is bool else "DISCONNECTED",
						d.get("again") is bool and d.again)


## Host: a message from another PC. NetGuard says whether it may be read, and what of it is fit to use (#547).
func _from_client(from: int, type: int, pkt: PackedByteArray) -> void:
	if not _peers.has(from):
		return   # (hung up on: the rest of what it sent)
	if guard.lets(from, type, pkt.size(), _now()):
		if type == Msg.HELLO or _peers[from].ok:
			_read_client(from, type, pkt)
	if guard.out(from) and _peers.has(from):
		var c := guard.counts(from)
		_log("dropped peer %d: %s (%d that didn't fit, %d too many)" % [from, c.why, c.bad, c.over])
		PlayLog.note({"kind": "fair", "side": "host", "flags": {"messages": "a PC was dropped: %s (%d that didn't fit, %d too many)" % [c.why, c.bad, c.over]}})
		_on_disconnected(from)
		_cut(from, true)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _read_client(from: int, type: int, pkt: PackedByteArray) -> void:
	if type == Msg.INTENT:
		_on_intent(from, pkt)
		return
	var got: Variant = guard.read(from, type, pkt.slice(1))
	if got == null:
		return
	var d: Dictionary = got
	match type:
		Msg.HELLO:
			_on_hello(from, d)
		Msg.PRESS:
			var dev := _picks_of(from, d)
			if not game.in_lobby():
				return   # #530: one that lands as a match starts would be played on the next join screen
			if not _presses.has(dev):
				_presses[dev] = []
			if (_presses[dev] as Array).size() < NetGuard.BATCHES:
				(_presses[dev] as Array).append(d.p)
		Msg.TOUR_ASK:
			game.tour_asked(_picks_of(from, d), d)
		Msg.CUP_ASK:
			game.cup.asked(_picks_of(from, d), d)   # #563
		Msg.BYE:
			_on_disconnected(from, true)
			_cut(from)


## Host: the side and the skins that came with a device's message are kept (#44, #361). Its name here.
func _picks_of(from: int, d: Dictionary) -> String:
	var dev := "net%d:%s" % [from, d.dev]
	if float(d.get("hand", 0.0)) != 0.0:
		_hands[dev] = float(d.hand)   # (with a join: the side its person picked last time)
	if d.has("skins"):
		_skins[dev] = d.skins
	return dev


## Tools: this PC's --humans=N stand-ins ("fake0" ...) join the first time the host's join screen shows.
func _test_join(list: Array) -> void:
	if _fakes_sent or game.fake_humans <= 0:
		return
	for j in list:
		if String(j.get("device", "")).begins_with("net%d:" % my_id):
			return
	_fakes_sent = true
	for k in game.fake_humans:
		var dev := "fake%d" % k
		if _test_hand != 0.0:
			Settings.set_hand(dev, _test_hand)   # --net-hand: as if this stand-in had picked it last time
		if _test_skin.size() == 2:
			Settings.set_skin(dev, String(_test_skin[0]), String(_test_skin[1]))   # --net-skin (#361): the same
		# --net-goalie (#103): straight onto team 1's goal in one batch (#251: as a click there does; the host may start
		# at once)
		send_press(dev, ["spot13"] if test_goalie else (["spot01"] if test_draw else ["join"]), Settings.hand(dev),
				Settings.skins_of(dev))


# --- host: joining ---

func _on_connected(id: int, by_steam: bool) -> void:
	_peers[id] = {"ok": false, "build": {}, "kick": -1, "who": "", "run": "", "devs": [], "name": "", "at": Time.get_ticks_msec()}
	if by_steam:
		_by_steam[id] = true
		_log("peer %d connected through Steam" % id)
		return
	var pp := (_peer as ENetMultiplayerPeer).get_peer(id)
	if pp != null:
		pp.set_timeout(PEER_TIMEOUT[0], PEER_TIMEOUT[1], PEER_TIMEOUT[2])
	_log("peer %d connected" % id)


func _on_hello(from: int, d: Dictionary) -> void:
	if not _peers.has(from) or _peers[from].get("ok", false) or int(_peers[from].get("kick", -1)) >= 0:
		return   # (said once)
	var theirs := read_build(d.get("build"))
	var their_proto := _proto_of(d)
	if their_proto != proto or not same_rules(build, theirs):
		# The words for a game from before #350, which shows them as they are; a newer one makes its own from the rest.
		var why := away_words(older(theirs, their_proto, build, proto), false, theirs, build)
		_send(from, Msg.REFUSE, {"why": why, "version": true, "proto": proto, "build": build})
		_peers[from].kick = Time.get_ticks_msec() + 1500
		_log("refused peer %d: %s" % [from, why])
		turned_away = {"side": older(build, proto, theirs, their_proto), "mine": build, "theirs": theirs}
		_log("turned away: here %s, online version %d; there %s, online version %d. %s" % [build_text(build), proto,
				build_text(theirs), their_proto, away_words(turned_away.side, true, build, theirs)])
		_look_for_update()
		_say_turned_away()
		return
	if not turned_away.is_empty():
		turned_away = {}
		_say_turned_away()
	var no := people.refuses(from, d)   # #551
	if no != "":
		_send(from, Msg.REFUSE, {"why": no, "final": true})
		game.party.seek.refused(d)   # #553
		_peers[from].kick = Time.get_ticks_msec() + 1500
		_log("peer %d isn't let in: %s" % [from, no])
		return
	var run := str(d.get("run", "")).left(64)
	var others := _peers.keys().filter(func(id: int) -> bool: return id != from and _peers[id].ok and (run == "" or _peers[id].run != run))
	if others.size() >= (MAX_CUP_PEERS if game.cup.is_open() else MAX_PEERS):   # (two doors, so neither counts for both)
		_send(from, Msg.REFUSE, {"why": "That game is full."})
		_peers[from].kick = Time.get_ticks_msec() + 1500
		return
	var back := func(id: int) -> bool:   # (that PC itself, back before its old line was seen to be gone)
		return id != from and _peers[id].ok and ((run != "" and _peers[id].run == run) or (d.has("who") and _peers[id].who == str(d.who).left(64)))
	no = game.party.seek.turns_away(from, d, _peers.keys().any(back) or _seats.has(str(d.get("who", "")).left(64)))   # #542, #553
	if no != "":
		_send(from, Msg.REFUSE, {"why": no})
		_peers[from].kick = Time.get_ticks_msec() + 1500
		return
	_peers[from].ok = true
	_peers[from].build = theirs
	_peers[from].run = run
	var devs: Variant = d.get("devs", [])
	_peers[from].devs = (devs as Array).slice(0, 12).map(func(x: Variant) -> String: return str(x).left(16)) if devs is Array else []
	for id in _peers.keys():   # #530: the same running game again: its old line is dead, whatever ENet still thinks
		if id != from and _peers[from].run != "" and _peers[id].run == _peers[from].run:
			_log("peer %d is peer %d again" % [from, id])
			_on_disconnected(id)
			_cut(id, true)
	_peers[from].who = str(d.get("who", "")).left(64)   # (after that: its places are given back below, once it's welcome)
	_peers[from].name = SteamLink.clean_name(str(d.get("name", "")))
	_send(from, Msg.WELCOME, {"id": from, "build": build, "name": steam.my_name})
	_log("peer %d ok (build %s)" % [from, build_text(theirs)])
	game.party.seek.arrived(from, d)
	_welcome_in(from)


## Host: a PC that's in gets what is on now: its old places first, if it dropped (#529), then the join screen, the match or
## the tournament.
func _welcome_in(from: int) -> void:
	_give_back(from)
	game.cup.back(from, _peers[from].who, _peers[from].devs)   # #563
	if game.in_lobby():
		_last_lobby = ""
		lobby_changed()
		game.refresh_lobby()
	elif game.m != null and not game.practice:
		# A match is on: they watch it from here (and join on the next join screen).
		_send(from, Msg.START, _start_msg())
		if _hold:   # (paused, or the final score: a STATUS only goes out as that changes)
			_send(from, Msg.STATUS, {"hold": _hold, "paused": _paused, "done": _done, "n": _match_n})
	elif game.cup.shared():
		_send(from, Msg.CUP, game.cup.message())   # #563
	elif game.tour_shared():
		_send(from, Msg.TOUR, game.tour_message(game.menus.screen if game.menus.screen in ["tour_camp", "tour_end"] else "tour_bracket"))


## Client: the host won't have this game. For its version (#350): whose is older, in words made here (the updater may
## know more: Menus.join_words), and a look whether there's an update. Anything else: the host's own words.
func _on_refused(d: Dictionary) -> void:
	var why := str(d.get("why", "The host refused.")).left(300)
	if d.get("final") is bool:   # (#551: trying again by itself is no use)
		_retry = {}
	if d.get("version") is bool or why.begins_with("Update your game"):   # (the second: a host from before #350)
		host_build = read_build(d.get("build"))
		var theirs := _proto_of(d)
		turned_away = {"side": older(build, proto, host_build, theirs), "mine": build, "theirs": host_build}
		why = away_words(turned_away.side, false, build, host_build)
		_log("turned away: here %s, online version %d; there %s, online version %d" % [build_text(build), proto,
				build_text(host_build), theirs])
		_look_for_update()
	_fail(why)


static func _proto_of(d: Dictionary) -> int:
	var v: Variant = d.get("proto")
	return v if v is int else -1


func _look_for_update() -> void:
	var u := get_node_or_null("/root/Updater") as Updater
	if u != null:
		u.look_again(Updater.ASK_GAP)


## Host: the join screen's line under the address says it (Menus.update_online), and a match a short toast.
func _say_turned_away() -> void:
	if game == null or game.menus == null:
		return
	if game.in_lobby():
		game.menus.update_online(game.online_info())
	elif game.m != null and not turned_away.is_empty():
		game.hud.toast("SOMEBODY COULDN'T JOIN  -  " + {-1: "YOUR GAME IS OLDER", 1: "THEIR GAME IS OLDER",
				0: "DIFFERENT VERSIONS"}[int(turned_away.side)], UiTheme.GOLD, 2.0)


## Host (#551): a PC is out: told why, its people's skaters the bots', their places not kept; the line goes a moment later.
func hang_up(id: int, why: String) -> void:
	if role != Role.HOST or not _peers.has(id):
		return
	_send(id, Msg.BYE, {"why": why, "removed": true})
	_on_disconnected(id, false, true)
	_peers[id] = {"ok": false, "build": {}, "kick": Time.get_ticks_msec() + 1500, "who": "", "run": "", "devs": [], "name": ""}
	_log("peer %d is removed" % id)


func _on_disconnected(id: int, bye := false, removed := false) -> void:
	if not _peers.has(id):
		return
	var was_ok: bool = _peers[id].ok
	var who: String = _peers[id].who
	var called := String(_peers[id].get("name", ""))
	_peers.erase(id)
	guard.forget(id)
	if role != Role.HOST:
		return
	var pre := "net%d:" % id
	if removed or game.cup.is_open():   # (#563: a cup keeps its own, CupRun.peer_left)
		_seats.erase(who)
	elif who != "":
		_keep_seat(who, pre, bye)
	for j in game.joined.duplicate():
		if String(j.device).begins_with(pre):
			game.joined.erase(j)
	for dev in _presses.keys():
		if String(dev).begins_with(pre):
			_presses.erase(dev)
	for dev in _hands.keys():
		if String(dev).begins_with(pre):
			_hands.erase(dev)
	for dev in _skins.keys():
		if String(dev).begins_with(pre):
			_skins.erase(dev)
	var gone := []
	for sid in _remote:
		var r: Dictionary = _remote[sid]
		if r.peer == id and not r.gone:
			r.gone = true
			gone.append(sid)
	_log("peer %d left%s" % [id, (": skaters %s -> bot" % str(gone)) if not gone.is_empty() else ""])
	game.tour_peer_left(pre)
	game.cup.peer_left(pre, bye, removed)   # #563
	for p in _peers.keys():   # (its game was started again, and got in before the old line was seen to be gone)
		if who != "" and _peers[p].ok and _peers[p].who == who:
			game.cup.back(p, who, _peers[p].devs)
	if game.party.on():
		game.party.seek.peer_left(id, bye)
	if game.in_lobby():
		game.refresh_lobby()
	elif not gone.is_empty() and was_ok:
		game.hud.toast("%s %s  -  %s" % [called if called != "" else "ONLINE PLAYER", "REMOVED" if removed else "LEFT", "THEIR TEAM PLAYS SHORT" if game.cup.on and game.cup.cup.bots == 0 else "A BOT PLAYS ON"], UiTheme.GOLD, 2.0)
	if _seats.has(who):   # (its game was started again, and got in before the old line was seen to be gone)
		for p in _peers:
			if _peers[p].ok and _peers[p].who == who and not _has_people(p):
				_welcome_in(p)
				break


## Host: whether anybody on this PC has a place.
func _has_people(peer: int) -> bool:
	var pre := "net%d:" % peer
	return game.joined.any(func(j: Dictionary) -> bool: return String(j.device).begins_with(pre)) \
			or _remote.values().any(func(r: Dictionary) -> bool: return r.peer == peer) \
			or game.tour_mates.any(func(d: Variant) -> bool: return String(d).begins_with(pre))


## Host (#529): a PC is going: keeps its people's places for when it's back. One that said goodbye on the join screen
## meant to go, so there it keeps none; out of a match (a wrong button, a restart) it does.
func _keep_seat(who: String, pre: String, bye: bool) -> void:
	if bye and game.in_lobby():
		_seats.erase(who)
		return
	var seat := {}
	for j in game.joined:
		if String(j.device).begins_with(pre):
			seat[String(j.device).substr(pre.length())] = {"j": (j as Dictionary).duplicate(true), "mate": -1}
	for sid in _remote:
		if String(_remote[sid].dev).begins_with(pre) and not _remote[sid].gone:
			var dev := String(_remote[sid].dev).substr(pre.length())
			if not seat.has(dev):
				seat[dev] = {"j": {}, "mate": -1}
			_remote[sid]["who"] = who
	for k in game.tour_mates.size():
		if String(game.tour_mates[k]).begins_with(pre):
			var dev := String(game.tour_mates[k]).substr(pre.length())
			if not seat.has(dev):
				seat[dev] = {"j": {}, "mate": -1}
			seat[dev].mate = k
	for dev in seat:
		seat[dev]["hand"] = remote_hand(pre + dev)
		seat[dev]["skins"] = remote_skins(pre + dev)
	if not seat.is_empty():   # (one that dropped again before it got anything back keeps what it had)
		if not _seats.has(who) and _seats.size() >= NetGuard.SEATS:
			_seats.erase(_seats.keys()[0])
		_seats[who] = seat


## Host (#529): a PC that dropped is back: its people get their places again, each on the device it had, or on another of
## that PC's when it's gone (a gamepad can come back with another number).
func _give_back(peer: int) -> void:
	var who: String = _peers[peer].who
	if who == "" or not _seats.has(who):
		return
	var seat: Dictionary = _seats[who]
	_seats.erase(who)
	var devs := match_devices(seat.keys(), _peers[peer].devs)
	var in_match: bool = game.m != null and not game.practice
	for old in seat:
		var s: Dictionary = seat[old]
		var dev := "net%d:%s" % [peer, devs[old]]
		_hands[dev] = s.hand
		_skins[dev] = s.skins
		if in_match:
			for sid in _remote:
				var r: Dictionary = _remote[sid]
				if not r.gone or r.get("who", "") != who or String(r.dev).get_slice(":", 1) != old:
					continue
				seat_again(sid, peer, dev)
		game.person_back(s.j, dev, int(s.mate))


## Host: skater sid, whose PC was gone, is played from this PC again. A bot plays on (a cup: it stands) till this PC's first intents
## come (got long ago: quiet).
func seat_again(sid: int, peer: int, dev: String) -> void:
	if not _remote.has(sid):
		return
	_remote[sid].merge({"peer": peer, "dev": dev, "gone": false, "away": false, "has": true, "got": Time.get_ticks_msec() - 60000,
			"seq": -1, "cnt": PackedByteArray([0, 0, 0, 0, 0]), "pend": PackedInt32Array([0, 0, 0, 0, 0]),
			"drawn": -1, "lag": -1.0, "used": 0, "base": 0.0, "jitter": 0.0, "let": {}, "fair": _fair_key(peer, dev)}, true)
	game.match_people[sid].device = dev
	_log("skater %d <- %s again (%s)" % [sid, dev, game.tags.get(sid, "")])
	game.hud.toast("%s IS BACK" % game.names.get(sid, "A PLAYER"), UiTheme.GOLD, 2.0)


## Host: how it knows the PC of another PC's device again after a drop (HELLO's who); "": this PC, or none.
func who_of(dev: String) -> String:
	return String((_peers.get(int(dev.substr(3).get_slice(":", 0)), {}) as Dictionary).get("who", "")) if dev.begins_with("net") else ""


## Host: the side and the skins of a person that is back, on the device they have now.
func keep_picks(dev: String, hand: float, skins: Dictionary) -> void:
	_hands[dev] = hand
	_skins[dev] = skins


## Which of the devices a PC has now stands for each one its people had: the same one, else one of the same kind, else any.
static func match_devices(old: Array, now: Array) -> Dictionary:
	var out := {}
	var free := now.duplicate()
	for d in old:
		if d in free:
			out[d] = d
			free.erase(d)
	for d in old:
		if out.has(d):
			continue
		var pick := String(d)
		for f in free:
			if String(f).left(2) == String(d).left(2):
				pick = f
				break
		if pick == d and not free.is_empty() and not String(d).begins_with("fake"):
			pick = free[0]
		free.erase(pick)
		out[d] = pick
	return out


## Host: who's on the join screen (or the factions) changed, or it just opened: tell the clients. Cheap to call every
## tick: only a change goes out.
func lobby_changed() -> void:
	if role != Role.HOST:
		return
	var d := {"joined": game.joined.duplicate(true), "factions": (game.factions as Array).duplicate(),
			"arena": int(game.arena), "ice": int(Settings.val("ice")), "bots": (game.bot_picks as Array).duplicate(true),
			"difficulty": int(Settings.val("difficulty")),   # #271
			"party": game.party.kind, "queued": game.party.queued, "search": game.party.search_says()}   # #542, #553
	var key := var_to_str(d)
	if key == _last_lobby:
		return
	_last_lobby = key
	for id in _peers:
		if _peers[id].ok and not _peers[id].get("guest", false):   # (#553: another party's keep their own on the screen)
			_send(id, Msg.LOBBY, d)


## Host: the party's people are to go to another host's match (#553).
func send_move(d: Dictionary) -> void:
	if role == Role.HOST:
		_broadcast(Msg.MOVE, d)


## Host: a PC has to go, told why; again: it wasn't its people's doing (MatchSearch.go_home).
func send_off(id: int, why: String, again: bool) -> void:
	if _peers.has(id):
		_send(id, Msg.BYE, {"why": why, "again": again})
		_peers[id].kick = Time.get_ticks_msec() + 300


## Host: another party's PCs, here for the match (#553).
func guests() -> Array:
	return _peers.keys().filter(func(id: int) -> bool: return _peers[id].get("guest", false))


## Host: the join screen opened again: the next lobby_changed goes out even if nothing changed.
func lobby_entered() -> void:
	_last_lobby = ""


## Host: the remote presses for this tick (device -> Array of press names), one batch per device. Leaving the join
## screen is never another PC's to do: back / cancel only count for a device that has joined (it leaves).
func take_presses() -> Dictionary:
	var out := {}
	for dev in _presses.keys():
		var q: Array = _presses[dev]
		if q.is_empty():
			_presses.erase(dev)
			continue
		var has_card := false
		for j in game.joined:
			if String(j.device) == dev:
				has_card = true
		var p: Array[String] = []
		for x in q.pop_front():
			if (x == "back" or x == "cancel") and not has_card:
				continue
			p.append(x)
		out[dev] = p
	return out


## Client: this PC's device pressed these on the join screen (the host does them). hand: joining, the side its
## person picked last time (+1.0 / -1.0; 0.0 never picked: not sent); skins: joining, the skins they picked (#361).
func send_press(dev: String, p: Array, hand: float = 0.0, skins: Dictionary = {}) -> void:
	if role == Role.CLIENT and _connecting < 0.0:
		var d := {"dev": dev, "p": p}
		if hand != 0.0:
			d["hand"] = signf(hand)
		if not skins.is_empty():
			d["skins"] = skins.duplicate()
		_send(1, Msg.PRESS, d)


## Host: the tournament's run, its people or its screen changed (#318): to every PC.
func send_tour(d: Dictionary) -> void:
	if role == Role.HOST:
		_broadcast(Msg.TOUR, d)


## Host: the tournament between people changed (#563): to every PC.
func send_cup(d: Dictionary) -> void:
	if role == Role.HOST:
		_broadcast(Msg.CUP, d)


## Client: asks the host for a seat or a class in it (CupRun.asked).
func ask_cup(dev: String, d: Dictionary) -> void:
	if role == Role.CLIENT and _connecting < 0.0:
		d["dev"] = dev
		_send(1, Msg.CUP_ASK, d)


## Client: asks the host for something in its tournament (Game.tour_asked).
func ask_tour(dev: String, d: Dictionary) -> void:
	if role == Role.CLIENT and _connecting < 0.0:
		d["dev"] = dev
		_send(1, Msg.TOUR_ASK, d)


## Host: the side another PC's device ("net<peer>:<dev>") said its person picked (0.0: none).
func remote_hand(dev: String) -> float:
	return float(_hands.get(dev, 0.0))


## Host: that person switched sides on the join screen (kept should they leave and join again).
func set_remote_hand(dev: String, side: float) -> void:
	if role == Role.HOST and side != 0.0:
		_hands[dev] = signf(side)


## Host: the skins another PC's device said its person picked ({look: skin}; #361).
func remote_skins(dev: String) -> Dictionary:
	return (_skins.get(dev, {}) as Dictionary).duplicate()


## Host: that person stepped a skin on the join screen (kept should they leave and join again).
func set_remote_skins(dev: String, picks: Dictionary) -> void:
	if role == Role.HOST:
		_skins[dev] = Skins.clean(picks)


## Host: how many joined PCs are connected.
func peer_count() -> int:
	var n := 0
	for id in _peers:
		if _peers[id].ok:
			n += 1
	return n


# --- devices ---

## The device this PC has joined with, or "" when another PC plays it.
func local_device(dev: String) -> String:
	if role == Role.CLIENT:
		var pre := "net%d:" % my_id
		return dev.substr(pre.length()) if dev.begins_with(pre) else ""
	return "" if dev.begins_with("net") else dev


## This PC's device as the host names it.
func my_device(dev: String) -> String:
	return "net%d:%s" % [my_id, dev] if role == Role.CLIENT else dev


## The Steam name of the PC a device is on, "" when there is none (#532). A client knows them from the host's tournament; on
## the join screen and in a match each person comes with theirs (Game.name_people).
func pc_name(dev: String) -> String:
	var pre := dev.get_slice(":", 0) if dev.begins_with("net") else ""
	if role == Role.CLIENT:
		return names.get(pre, "")
	if role != Role.HOST:
		return ""
	return steam.my_name if pre == "" else String((_peers.get(int(pre.substr(3)), {}) as Dictionary).get("name", ""))


## What the join screen says under a person's tag.
func device_label(dev: String) -> String:
	if dev.begins_with("net"):
		var peer := int(dev.substr(3).get_slice(":", 0))
		var d := dev.get_slice(":", 1)
		var what := "stand-in" if d.begins_with("fake") else Controls.label_for(d)
		if role == Role.CLIENT and peer == my_id:
			return "You: " + what
		return "Online: " + what
	if role == Role.CLIENT:
		return "Host: " + Controls.label_for(dev)
	return Controls.label_for(dev)


# --- host: the match ---

## A match is about to be set up (Game._start_match): no remote skaters yet; hosting, a new match number.
func before_match() -> void:
	_remote.clear()
	_presses.clear()   # #530: nothing pressed before this match is for the join screen after it
	_over_logged = false
	if role == Role.HOST:
		_match_n += 1
		_tick = 0
		_snap.reset()


## Host: skater id is played from another PC with this device ("net<peer>:<dev>").
func remote_player(id: int, dev: String) -> void:
	if role != Role.HOST:
		return
	var peer := int(dev.substr(3).get_slice(":", 0))
	_remote[id] = {"peer": peer, "dev": dev, "got": Time.get_ticks_msec(), "has": false, "seq": -1,
			"move": Vector3.ZERO, "sprint": false, "shoot": false, "stop": false, "away": false, "aim": Vector3.ZERO,
			"from": Vector3.ZERO, "target": Vector3.ZERO, "power": 0.0, "cnt": PackedByteArray([0, 0, 0, 0, 0]),
			"pend": PackedInt32Array([0, 0, 0, 0, 0]), "botted": false, "gone": not _peers.has(peer),
			"pass": false, "easy": false, "backward": false, "save": 0, "drawn": -1, "lag": -1.0,
			"used": 0,   # (used, #448: the number of the intent its skater was last stepped with, 0 a bot's)
			# #547: the last aim it had; how evenly its intents come (base, jitter: ticks); let: as LT was let go, {behind,
			# usual, jitter, gap}; #548: its person in `watch`
			"aimed": Vector3.ZERO, "base": 0.0, "jitter": 0.0, "let": {}, "fair": _fair_key(peer, dev)}


## Host: a person on another PC as FairWatch knows them: their game and their device there.
func _fair_key(peer: int, dev: String) -> String:
	var who := String((_peers.get(peer, {}) as Dictionary).get("who", ""))
	return "%s:%s" % [who if who != "" else str(peer), dev.get_slice(":", 1)]


## Host, as a match ends (PlayLog): a line for each person on another PC, what `watch` has of them so far (#548).
func fair_lines() -> Array:
	var out := []
	if role == Role.HOST:
		for id in _remote:
			var d := {"kind": "fair", "side": "host", "who": id}
			d.merge(FairWatch.say(watch.one(_remote[id].fair)))
			d["rtt"] = _rtt(int(_remote[id].peer))
			d["behind"] = maxf(float(_remote[id].lag), 0.0) * Match.DT
			out.append(d)
	return out


## Client: the match shown here is over or left: what about it can't have happened goes into this PC's play log (#548).
func _host_notes() -> void:
	var d := host_watch.finish()
	if d.is_empty():
		return
	_log("notes on the host's match: %s" % str(d))
	d.merge({"kind": "fair", "side": "client", "match": _match_n})
	PlayLog.note(d)


## Host: whether another PC plays skater id.
func drives(id: int) -> bool:
	return _remote.has(id)


## Host: {skater id: device} of the skaters other PCs play (the play log's people).
func remote_people() -> Dictionary:
	var out := {}
	for id in _remote:
		out[id] = _remote[id].dev
	return out


## The match was set up (end of Game._start_match). Host: START to every client.
func match_started() -> void:
	if role != Role.HOST:
		return
	_stepped = true
	_hold = false
	_done = false
	_broadcast(Msg.START, _start_msg())
	var roster := []
	for id in _remote:
		roster.append("skater %d <- %s (%s, %s, shoots %s)" % [id, _remote[id].dev, game.tags.get(id, ""),
				game.m.skaters[id].role, "left" if game.m.skaters[id].stick_side < 0.0 else "right"])
	_log("match %d start, line-ups %s, factions %s, arena %s, ice %s, difficulty %s, clock %.0f, rules %s, %d people online: %s" % [
			_match_n, lineup_text(game.m), "/".join(PackedStringArray(game.m.factions)), arena_text(game.arena), ice_text(),
			difficulty_text(game.m.difficulty), game.m.clock,
			rules_text(game.m), _remote.size(), ", ".join(roster)])
	_log("match %d hands %s" % [_match_n, hands_text(game.m)])
	if steam.on:
		_log("match %d names %s" % [_match_n, game.names_text()])   # (tools: the stand-in's; a real run logs nothing)
	_log("match %d skins %s" % [_match_n, Skins.text(game.m)])   # #361
	_log("match %d announcer %s" % [_match_n, game.announcer_pack if game.announcer_pack != "" else "none"])   # #428


func _start_msg() -> Dictionary:
	var key := _snap.encode(NetSnap.grab(game.m), _tick, true)
	var lines := [[], []]
	for s in game.m.skaters:
		if not s.is_goalie():
			lines[s.team].append(s.role)
	return {"n": _match_n, "lines": lines, "factions": (game.m.factions as Array).duplicate(), "arena": int(game.arena),
			"ice": int(Settings.val("ice")), "difficulty": int(game.m.difficulty),   # #271: the host's bots' level
			"announcer": String(game.announcer_pack),   # #428: the pack every PC hears this match
			"rules": {"icing": game.m.icing, "offside": game.m.offside},   # #107: the host's rules rule the match
			"people": (game.match_people as Dictionary).duplicate(true), "roster": game.joined.duplicate(true),
			"bots": (game.bot_picks as Array).duplicate(true), "tick": _tick, "key": key,
			"tour": game.tour_at_start if game.tour_on else {},   # #318
			"cup": game.cup.at_start if game.cup.on else {}}   # #563


## The rules for the log (#107): "icing+offside", "icing", "offside" or "arcade" (neither).
static func rules_text(m: Match) -> String:
	var on := []
	if m.icing:
		on.append("icing")
	if m.offside:
		on.append("offside")
	return "+".join(on) if not on.is_empty() else "arcade"


## The ice laid down for the log (#185): RinkView's look ("classic", "polished", "worn", "lake").
static func ice_text() -> String:
	return RinkView.ice_look()


## The bots' level for the log (#271): "expert", "hard", "normal", "easy".
static func difficulty_text(d: int) -> String:
	return String(Settings.DIFFICULTY_KEYS[clampi(d - 1, 0, Settings.DIFFICULTY_KEYS.size() - 1)])


## The arena for the log (#51): "castle", "tavern", "elven".
static func arena_text(a: int) -> String:
	return String(Settings.ARENA_NAMES[clampi(a - 1, 0, Settings.ARENA_NAMES.size() - 1)]).to_lower()


## The line-ups for the log: "heavy,medium,light v heavy,medium,light".
static func lineup_text(m: Match) -> String:
	var lines := [[], []]
	for s in m.skaters:
		if not s.is_goalie():
			lines[s.team].append(s.role)
	return "%s v %s" % [",".join(PackedStringArray(lines[0])), ",".join(PackedStringArray(lines[1]))]


## The side each skater shoots from, for the log (#44): "RLR v RLR" (team 0's three, then team 1's; R right, L left).
static func hands_text(m: Match) -> String:
	var t := ["", ""]
	for s in m.skaters:
		if not s.is_goalie():
			t[s.team] += "L" if s.stick_side < 0.0 else "R"
	return "%s v %s" % t


## Host, before Match.step: the intent of skater id, played from another PC; null while a bot plays it (its PC is
## quiet, away in its pause menu, or gone).
func host_intent(id: int) -> Intent:
	if role != Role.HOST or not _remote.has(id):
		return null
	var r: Dictionary = _remote[id]
	var age := (Time.get_ticks_msec() - int(r.got)) / 1000.0
	var live: bool = not r.gone and not r.away and (age <= SILENT_HOLD if r.has else age <= FIRST_GRACE)
	if not live:
		if not r.botted:
			r.botted = true
			_log("skater %d -> bot (%s)" % [id, "left" if r.gone else ("away" if r.away else "quiet")])
		r.used = 0
		return null
	if r.botted:
		r.botted = false
		_log("skater %d back to its player" % id)
	r.used = maxi(int(r.seq), 0)
	var it := Intent.new()
	it.move = r.move
	it.sprint = r.sprint
	it.shoot = r.shoot
	it.stop = r.stop
	it.aim = r.aim
	it.aim_from = r.from
	var s: Skater = game.m.skaters[id]
	if it.aim != Vector3.ZERO:
		it.held = unpack_held(float(r.power))      # #329
	elif guard.stand_ins and String(r.dev).contains(":fake"):
		it.target = r.target                       # (a check's stand-in: a bot plays for its person there)
		it.power = r.power
	elif r.has:
		# #547: a person always aims (their camera does); a game that doesn't say where gets no bot's shots for it: the last
		# aim it said, else straight ahead. (Before its first intent, a goalie is still the AI's.)
		it.aim = r.aimed if r.aimed != Vector3.ZERO else s.forward()
		watch.one(r.fair).no_aim += 1
	if it.aim != Vector3.ZERO and not NetGuard.camera_fits(it.aim_from, s.pos):
		it.aim_from = NetGuard.camera_for(s.pos, it.aim)
		watch.one(r.fair).cams += 1
	if it.held >= 0.0 and not it.shoot and s.charge_t >= 0.0 and not (r.let as Dictionary).is_empty():
		var said := it.held
		it.held = NetGuard.fair_held(said, s.charge_t, r.let.behind, r.let.usual, _rtt(int(r.peer)), r.let.jitter, r.let.gap)
		watch.hold(r.fair, absf(said - it.held) < 0.5 * Match.DT)
	it.pass_held = r.pass
	it.easy_pass = r.easy             # #212: that person's own Easy passing
	it.backward = r.backward          # #216: skating backwards (RB / Z held)
	it.lag = fair_lag(_tick + 1 - int(r.drawn), float(r.lag), _rtt(int(r.peer))) if int(r.drawn) >= 0 else 0.0   # #348
	var pend: PackedInt32Array = r.pend
	it.check = pend[0] > 0
	it.ability = pend[1] > 0
	it.body = pend[2] > 0
	it.cover = pend[3] > 0            # a goalie's (#103)
	it.save = int(r.save) if pend[4] > 0 else 0
	for k in PRESSES:
		pend[k] = maxi(pend[k] - 1, 0)
	r.pend = pend
	if r.aim != Vector3.ZERO:
		watch.used(r.fair, game.m, s, it, maxf(_tick + 1 - int(r.drawn), 0.0))
	r.it = it
	return it


## How long LT was held by the meter a client saw (#329) in INTENT's power byte, 0..1 (0: not held yet), and back.
static func pack_held(t: float) -> float:
	return 0.0 if t < 0.0 else (1.0 + clampf(t / (Match.FILL * 2.0), 0.0, 1.0) * 254.0) / 255.0


static func unpack_held(b: float) -> float:
	return -1.0 if b < 0.5 / 255.0 else (b * 255.0 - 1.0) / 254.0 * Match.FILL * 2.0


## How far back (s) the host judges a person's let-go of a one-timer (#348): the ticks between the picture their PC says
## it had drawn and now, but no more than LAG_STEADY over what that person's usually is, than LAG_SPARE over 1.5 times the
## round trip measured here (`rtt` s), or than Match.SWING_LAG. So a claim alone buys next to nothing. Pure.
static func fair_lag(ticks: float, usual: float, rtt: float) -> float:
	return clampf(minf(minf(ticks, usual + LAG_STEADY), rtt * 90.0 + LAG_SPARE) * Match.DT, 0.0, Match.SWING_LAG)


## The round trip to a client, s, as its line measures it.
func _rtt(peer: int) -> float:
	if _peer == null or not _peers.has(peer):
		return 0.0
	if _by_steam.has(peer):
		return steam.rtt(_steam_peer, peer)
	var pp := (_peer as ENetMultiplayerPeer).get_peer(peer)
	return pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0 + (_lag[0] + _lag[1]) / 1000.0 if pp != null else 0.0


## Tools (#299): the stick and aim of skater id's last intent from its PC.
func host_stick(id: int) -> Intent:
	var it := Intent.new()
	it.move = _remote[id].move
	it.aim = _remote[id].aim
	return it


## Host, after Match.step: the snapshot and the step's events to every client.
func host_step(evs: Array[Dictionary]) -> void:
	if role != Role.HOST:
		return
	_tick += 1
	_stepped = true
	var m: Match = game.m
	if test and _goal_at > 0.0:
		_test_goal()   # (before the log and the snapshot, so both show it; the next step moves it in)
	if _feed > 0.0:
		_test_feed()
	if _own_test:
		for id in _remote:
			_log("own t=%d id=%d u=%d ph=%d h=%d %s" % [_tick, id, int(_remote[id].used), int(m.phase), m.puck.holder,
					_own_text(m.skaters[id])])
	if test and (_tick % POS_EVERY == 0 or (m.phase == Match.Phase.OVER and not _over_logged)):
		_over_logged = m.phase == Match.Phase.OVER
		_log_pos(m, _tick)
	for e in evs:
		var by := int(e.get("who", -1)) if e.get("kind", "") == "shot" else -1
		if _remote.has(by) and _remote[by].aim != Vector3.ZERO and _remote[by].get("it") != null and int(_remote[by].used) > 0:
			watch.shot(_remote[by].fair, m.skaters[by], _remote[by].it)
		if String(e.get("kind", "")) in ["goal", "over", "faceoff"] or (test and String(e.get("kind", "")) in ["kneel", "save_move", "draw"]):
			_log("event %s at host tick %d: %s" % [e.kind, _tick, str(e)])
			if e.kind == "draw":   # (#299: where each client's person's stick points as it's decided, won or not)
				for id in _remote:
					_log("draw stick of skater %d: %s" % [id, game.m.draw_aim(m.skaters[id], m.stick_way(m.skaters[id], host_stick(id)))["way"]])
	if test and m.phase == Match.Phase.OVER and not game.tour_on and not game.cup.on and not game.party.on():
		game.quit_soon(TEST_QUIT)
	if peer_count() == 0:
		return
	if not evs.is_empty():
		var clean := []
		for e in evs:
			var c := {}
			for k in e:
				if typeof(e[k]) != TYPE_OBJECT:
					c[k] = e[k]
			clean.append(c)
		_broadcast(Msg.EVENTS, {"n": _match_n, "k": _tick, "ev": clean})
	var head := StreamPeerBuffer.new()
	head.put_u8(Msg.SNAP)
	head.put_u8(_match_n % 256)
	head.put_u32(_tick)
	head.put_u8(_remote.size())      # #448: the intent each remote person's skater was stepped with in this tick
	for id in _remote:
		head.put_u8(id)
		head.put_u32(int(_remote[id].used))
	var pkt := head.data_array
	pkt.append_array(_snap.encode(NetSnap.grab(m), _tick))
	snap_bytes += pkt.size()
	snaps += 1
	_broadcast_raw(pkt, false)


## Host: STATUS when stepping stops (with a keyframe of where it stopped, sent reliably: the final score's picture
## always lands) or starts again, or the pause comes or goes.
func _host_status() -> void:
	var hold := not _stepped
	_stepped = false
	var paused: bool = game.in_pause()
	var done: bool = game.at_score()
	if hold != _hold or paused != _paused or done != _done:
		_hold = hold
		_paused = paused
		_done = done
		var d := {"hold": hold, "paused": paused, "done": done, "n": _match_n}
		if hold and game.m != null and _match_n > 0:
			d["tick"] = _tick
			d["key"] = _snap.encode(NetSnap.grab(game.m), _tick, true)
		_broadcast(Msg.STATUS, d)


func _on_intent(from: int, pkt: PackedByteArray) -> void:
	var got := NetGuard.read_intent(pkt)
	if got.is_empty():
		guard.bad(from, "input that is none")
		return
	if got.n != _match_n % 256:
		return
	var seq: int = got.seq
	for p: Dictionary in got.people:
		var flags: int = p.flags
		var cnt: PackedByteArray = p.cnt
		var r: Dictionary = _remote.get(p.id, {})
		if r.is_empty() or r.peer != from or r.gone or seq <= int(r.seq):
			continue
		var gap := seq - int(r.seq) - 1 if int(r.seq) >= 0 else 0
		var late := float(_tick - seq)   # (its number against the match's: the same all along on an even line)
		r.base = late if int(r.seq) < 0 else minf(float(r.base) + 0.05, late)
		r.jitter = maxf(late - float(r.base), float(r.jitter) * NetGuard.JITTER_FADES)
		var held: bool = r.shoot
		r.seq = seq
		r.got = Time.get_ticks_msec()
		r.has = true
		r.move = p.move
		r.aim = p.aim
		if r.aim != Vector3.ZERO:
			r.aimed = r.aim
		r.from = p.from
		r.target = p.target
		r.power = p.power
		if p.save > 0:
			r.save = p.save
		r.sprint = flags & 1 != 0
		r.shoot = flags & 2 != 0
		r.stop = flags & 4 != 0
		r.away = flags & 8 != 0
		r.pass = flags & 16 != 0
		r.easy = flags & 32 != 0
		r.backward = flags & 64 != 0
		r.drawn = clampi(int(got.drawn), int(r.drawn), _tick + 1)     # #348: never back, never ahead of the match
		var behind := float(_tick + 1 - int(r.drawn))
		r.lag = behind if float(r.lag) < 0.0 else lerpf(float(r.lag), behind, 0.1)
		if held and not r.shoot:
			r.let = {"behind": behind, "usual": float(r.lag), "jitter": float(r.jitter), "gap": float(gap)}
		watch.aim_of(r.fair, seq, Vector3.ZERO if r.away else r.aim)
		var last: PackedByteArray = r.cnt
		var pend: PackedInt32Array = r.pend
		for k in PRESSES:
			var d := (cnt[k] - last[k]) & 255
			if d > 0 and d < 128:
				pend[k] = mini(pend[k] + d, 3)
		r.cnt = cnt
		r.pend = pend


## --net-goal-at=S (a test host): S s into play, the puck is put just in front of the Greenskins' goal line... of team 1's
## net, sliding in, last touched by team 0's first skater, so a test match has a goal at a known time. Again 4 s later
## if it didn't count.
func _test_goal() -> void:
	var m: Match = game.m
	if m == null or m.phase != Match.Phase.PLAY or _tick < roundi(_goal_at * 60.0):
		return
	if m.score[0] + m.score[1] > 0:
		_goal_at = -1.0
		return
	_goal_at += 4.0
	if m.puck.holder >= 0:
		m.skaters[m.puck.holder].has_puck = false
		m.puck.holder = -1
	var goal := Rink.target_goal(0)
	var s := signf(goal.z)
	m.puck.pos = Vector3(0.0, m.puck.rest_y(), goal.z - s * 0.03)
	m.puck.vel = Vector3(0.0, 0.0, s * 5.0)
	m.puck.in_goal = -1
	m.puck.shot_by = 0
	m.puck.last_touch = 0
	m.puck.last_team = 0
	m._last_by_team[0] = 0
	_log("test: puck put into team 1's net at host tick %d" % _tick)


## --net-feed=S (a test host): the puck onto the first online person's stick, S s of play after the last time.
func _test_feed() -> void:
	var m: Match = game.m
	_feed_t += Match.DT if m.phase == Match.Phase.PLAY else 0.0
	if _feed_t < _feed or _remote.is_empty():
		return
	var s: Skater = m.skaters[_remote.keys()[0]]
	if m.phase == Match.Phase.PLAY and s.can_act() and m.puck.holder != s.id:
		_feed_t = 0.0
		m.fetch_puck(s)


# --- client: the mirror ---

func _on_start(d: Dictionary) -> void:
	_host_notes()   # (of the match before)
	var early := _early   # (snapshots of this match that beat its START here)
	_early = []
	_clear_mirror()
	_match_n = int(d.get("n", 0))
	host_done = false
	_over_logged = false
	var b := StreamPeerBuffer.new()
	b.data_array = d.get("key", PackedByteArray())
	var known := []
	if not NetSnap.decode(b, known):
		_log("bad keyframe")
		return
	_known = known
	var first := int(d.get("tick", 0))
	_latest = first
	_buf[first] = _known.duplicate(true)
	game.net_start(d, _buf[first])
	_rt = first
	_delay = DELAY_START
	_calm = 0
	_seq = 0
	_filling = true
	var mine := []
	for p in game.players:
		mine.append(p.id)
	own.begin(game.m, mine)
	host_watch.begin(game.m, first)
	_log("match %d start at tick %d, my skaters %s, line-ups %s, factions %s, arena %s, ice %s, difficulty %s, clock %.0f, rules %s" % [
			_match_n, first, str(mine), lineup_text(game.m), "/".join(PackedStringArray(game.m.factions)),
			arena_text(game.arena), ice_text(), difficulty_text(game.m.difficulty), game.m.clock, rules_text(game.m)])
	_log("match %d announcer %s" % [_match_n, game.announcer_pack if game.announcer_pack != "" else "none"])   # #428
	if test and not mine.is_empty():
		_test_move = {"id": mine[0], "from": -1, "to": -1}
	if _drop_after > 0.0:
		_mute_from = _t + _drop_after
		_drop_after = -1.0
	if _leave_after > 0.0 and _left_at < 0.0:
		_left_at = _t + _leave_after
		_leave_after = -1.0
	for pkt in early:
		if (pkt as PackedByteArray)[1] == _match_n % 256:
			_on_snap(pkt)


func _on_snap(pkt: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = pkt
	b.seek(1)
	var n := b.get_u8()
	var k := b.get_u32()
	if _known.is_empty() or n != _match_n % 256:
		if _early.size() < 120:
			_early.append(pkt)
		return
	if k <= _latest or b.get_available_bytes() < 1:
		return
	var used := {}
	var people := b.get_u8()
	if b.get_available_bytes() < people * 5:
		return
	for i in people:
		var id := b.get_u8()
		used[id] = b.get_u32()
	if not NetSnap.decode(b, _known):
		return
	_buf[k] = _known.duplicate(true)
	_latest = k
	own.heard(k, used, _buf[k])


## Client: the host stopped stepping; its keyframe of where it stopped (if this PC hasn't got that far).
func _on_status_key(d: Dictionary) -> void:
	if not d.has("key") or int(d.get("n", -1)) != _match_n or _known.is_empty():
		return
	var k := int(d.get("tick", -1))
	if k <= _latest:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = d.key
	if NetSnap.decode(b, _known):
		_buf[k] = _known.duplicate(true)
		_latest = k


## Client, each tick of a match: draws the next host tick into the mirror (game.m) and returns the events that came
## with it (and any that came late). advanced says whether a new tick was drawn (false: waiting for the host).
func client_advance() -> Array[Dictionary]:
	advanced = false
	var out: Array[Dictionary] = []
	for e in _late:
		out.append(e)
	_late.clear()
	if role != Role.CLIENT or _latest < 0 or _rt < 0 or game.m == null:
		return out
	var ahead := _latest - _rt
	if ahead <= 0:
		if host_done:
			_host_notes()
		if not host_hold and not _filling:
			# Nothing new while the host plays: a stall. Draw further behind from now on.
			stalls += 1
			_calm = 0
			_delay = mini(_delay + 1, DELAY_MAX)
			_filling = true
		return out
	if _filling and not host_hold and ahead < _delay:
		return out   # the start, or after a stall: let DELAY ticks come in first
	_filling = false
	var next := _rt + 1
	if ahead - _delay >= JUMP:
		next = _latest - _delay
		skips += 1
	elif ahead - _delay >= CATCH_UP:
		next += 1   # too far behind: skip a tick
		skips += 1
	_calm += 1
	if _calm >= CALM_TICKS:
		_calm = 0
		_delay = maxi(_delay - 1, DELAY_MIN)
	for k in range(_rt + 1, next + 1):
		if _events.has(k):
			for e in _events[k]:
				out.append(e)
			_events.erase(k)
	for e in out:
		var kind := String(e.get("kind", ""))
		events_in[kind] = int(events_in.get(kind, 0)) + 1
		if kind == "draw_go":
			_test_go = true
		if kind in ["goal", "over", "faceoff"] or (test and kind == "draw"):
			_log("event %s at host tick %d: %s" % [kind, next, str(e)])
	NetSnap.apply(game.m, _state_at(next))
	host_watch.step(next, out)
	_rt = next
	advanced = true
	for k in _buf.keys():
		if k < _rt - KEEP:
			_buf.erase(k)
	var m: Match = game.m
	if test and _buf.has(_rt) and (_rt % POS_EVERY == 0 or (m.phase == Match.Phase.OVER and not _over_logged)):
		_over_logged = m.phase == Match.Phase.OVER
		_log_pos(m, _rt)
	return out


## The state at host tick k: its snapshot, or one blended between the ones either side (a lost packet).
func _state_at(k: int) -> Array:
	if _buf.has(k):
		return _buf[k]
	var lo := k - 1
	while lo > k - KEEP and not _buf.has(lo):
		lo -= 1
	var hi := k + 1
	while hi <= _latest and not _buf.has(hi):
		hi += 1
	if not _buf.has(lo):
		return _buf[hi] if _buf.has(hi) else _known
	if not _buf.has(hi):
		return _buf[lo]
	return NetSnap.blend(_buf[lo], _buf[hi], float(k - lo) / float(hi - lo))


## Client, each tick: this PC's people's intents ({skater id: Intent}) to the host. away: in the pause menu (a bot plays
## them meanwhile).
func send_intents(intents: Dictionary, away: bool) -> void:
	if role != Role.CLIENT or _connecting >= 0.0 or game.m == null or _match_n == 0 or intents.is_empty():
		return
	_seq += 1
	var b := StreamPeerBuffer.new()
	b.put_u8(Msg.INTENT)
	b.put_u8(_match_n % 256)
	b.put_u32(_seq)
	b.put_u32(maxi(_rt, 0))
	b.put_u8(intents.size())
	for id in intents:
		var it: Intent = intents[id]
		_test_input(id, it)
		if _own_test:
			_own_input(id, it)
		var c: PackedByteArray = _cnt.get(id, PackedByteArray([0, 0, 0, 0, 0]))
		if not away:
			if it.check:
				c[0] = (c[0] + 1) & 255
			if it.ability:
				c[1] = (c[1] + 1) & 255
			if it.body:
				c[2] = (c[2] + 1) & 255
			if it.cover:
				c[3] = (c[3] + 1) & 255
			if it.save > 0:
				c[4] = (c[4] + 1) & 255
				_save_mv[id] = it.save
		_cnt[id] = c
		var flags := (1 if it.sprint else 0) | (2 if it.shoot else 0) | (4 if it.stop else 0) | (8 if away else 0) \
				| (16 if it.pass_held else 0) | (32 if it.easy_pass else 0) | (64 if it.backward else 0)
		b.put_u8(id)
		b.put_u8(flags)
		b.put_data(c)
		var mv := it.move.limit_length(1.0)
		b.put_16(roundi(mv.x * 10000.0))
		b.put_16(roundi(mv.z * 10000.0))
		var aim := it.aim.limit_length(1.0)
		b.put_16(roundi(aim.x * 30000.0))
		b.put_16(roundi(aim.y * 30000.0))
		b.put_16(roundi(aim.z * 30000.0))
		NetSnap.put_v3(b, it.aim_from)
		NetSnap.put_v3(b, it.target)
		if it.shoot:
			_held[id] = (game.m as Match).skaters[id].charge_t   # (the meter as drawn here, a few ticks behind the host's)
		b.put_u8(clampi(roundi((it.power if it.aim == Vector3.ZERO else pack_held(float(_held.get(id, -1.0)))) * 255.0), 0, 255))
		b.put_u8(int(_save_mv.get(id, 0)))   # the last save move (#103; its counter says when a new one came)
		own.sent(_seq, id, it, away, float(_held.get(id, -1.0)) if it.aim != Vector3.ZERO else -1.0)
	_send_raw(1, b.data_array, false)


## Client, each tick, once the intents are out: where this PC's people's skaters are drawn (#448).
func own_step() -> void:
	if role != Role.CLIENT or game.m == null:
		return
	own.step(game.m, host_hold)
	if not _own_test:
		return
	var m: Match = game.m
	for id in own.ones:
		var o: OwnSkater.One = own.ones[id]
		if o.now == null:
			continue
		var d := Skater.new()      # as drawn at this tick's end
		for f in ["stick_side", "hand_f", "hand_z", "state", "state_t", "deke_dir"]:
			d.set(f, m.skaters[id].get(f))
		d.pos = o.now.pos
		d.facing = o.now.facing
		d.vel = o.now.vel
		d.has_puck = m.skaters[id].has_puck
		_log("own n=%d id=%d k=%d rt=%d w=%d a=%d ph=%d h=%d gap=%.3f mv=%.2f,%.2f lt=%d %s | %s" % [_seq, id, _latest, _rt, 1 if o.mine else 0,
				o.ahead, int(m.phase), m.puck.holder, own.puck_gap, _own_mv.x, _own_mv.z, 1 if _own_lt else 0, _own_text(d),
				_own_text(m.skaters[id])])


## A skater for --net-own's lines: its place, facing, speed, blade and state.
static func _own_text(s: Skater) -> String:
	var bl := s.blade()
	return "p=%.3f,%.3f f=%.3f v=%.2f,%.2f b=%.3f,%.3f st=%d" % [s.pos.x, s.pos.z, s.facing, s.vel.x, s.vel.z, bl.x, bl.z, int(s.state)]


## --net-own: the stand-in as a person (its camera's aim), OWN_LOOP ticks round and round: it stops and stands, starts,
## turns a quarter, stops hard, sprints off, turns right about, backs off, sprints and winds up a shot (held to the wrist
## shot's band) and lets go; every loop goes up or down the ice, toward the middle.
func _own_input(id: int, it: Intent) -> void:
	var m: Match = game.m
	var s: Skater = m.skaters[id]
	it.clear()
	var pc: PlayerCam = game.split.cams.get(id)
	if pc != null:
		it.aim = pc.aim_dir()
		it.aim_from = pc.aim_from()
	else:
		it.aim = s.forward()
	if m.phase != Match.Phase.PLAY:
		_own_mv = Vector3.ZERO
		_own_lt = false
		return
	var t := _seq % OWN_LOOP
	if t == 0:
		_own_yaw = 0.0 if s.pos.z < 0.0 else PI
	var f := Vector3(sin(_own_yaw), 0.0, cos(_own_yaw))
	var r := Vector3(-f.z, 0.0, f.x) * (1.0 if s.pos.dot(Vector3(-f.z, 0.0, f.x)) < 0.0 else -1.0)
	it.stop = t < 80 or t >= 190 and t < 210
	if t >= 80 and t < 140:
		it.move = f
	elif t >= 140 and t < 190:
		it.move = r
	elif t >= 210 and t < 260:
		it.move = -r
		it.sprint = true
	elif t >= 260 and t < 300:
		it.move = r
	elif t >= 300 and t < 350:
		it.move = -f
		it.backward = true
	elif t >= 350 and t < 430:
		it.move = -f
		it.sprint = true
		it.shoot = t >= 370 and t < 405
	_own_mv = it.move
	_own_lt = it.shoot


## --net-test: for 1.5 s from 0.2 s after the first puck drop, the client's first skater sprints toward its own end (no
## bot would: they all go for the puck), so the host's log shows the client's input moving it. Then it holds A for 0.1 s
## (away from the puck: the block, #154, down on one knee), so the host's log shows A's held flag arriving.
func _test_input(id: int, it: Intent) -> void:
	if _test_move.is_empty() or int(_test_move.id) != id:
		return
	var m: Match = game.m
	if test_draw and m.phase == Match.Phase.FACEOFF:
		# (#299: as a person, the left stick straight back all along, X once the landing has come over)
		it.clear()
		it.aim = m.skaters[id].forward()
		it.move = -it.aim
		it.check = _test_go
		_test_go = false
		return
	if int(_test_move.from) < 0:
		if m.phase == Match.Phase.PLAY:
			_test_move.from = _rt + 12
			_test_move.to = _rt + 102
			_log("test: skater %d sprints to its own end (z %+d), host ticks %d to %d" % [id,
					-int(Rink.attack_sign(m.skaters[id].team)), _test_move.from, _test_move.to])
		return
	if m.skaters[id].is_goalie():
		if _rt >= int(_test_move.from) and not _test_move.has("saved"):
			_test_move["saved"] = true
			it.save = Goalie.Move.GLOVE   # (#103: a person's goalie, its save move from this PC)
			_log("test: goalie %d starts the glove save at host tick %d" % [id, _rt])
		return
	if _rt >= int(_test_move.from) and _rt <= int(_test_move.to):
		it.clear()
		it.move = Vector3(0, 0, -Rink.attack_sign(m.skaters[id].team))
		it.sprint = true
	elif _rt > int(_test_move.to) and _rt <= int(_test_move.to) + 6:
		it.clear()
		it.pass_held = true


func _log_pos(m: Match, k: int) -> void:
	var parts := []
	for s in m.skaters:
		parts.append("%.3f,%.3f,%.3f" % [s.pos.x, s.pos.y, s.pos.z])
	_log("pos t=%d ph=%d s=%d-%d c=%.2f a=%s b=%.3f,%.3f,%.3f x=%s" % [k, int(m.phase), m.score[0], m.score[1], m.clock,
			";".join(parts), m.puck.pos.x, m.puck.pos.y, m.puck.pos.z, str(m.box.pack()).replace(" ", "")])   # (x: the box score, #295)


## For the smoke line: what online play is doing ("" when off).
func summary() -> String:
	if role == Role.HOST:
		return "; online host: %d PCs, %d snapshots of %.0f bytes on average, %d bytes in %d packets sent" % [
				peer_count(), snaps, snap_bytes / maxf(snaps, 1.0), bytes_sent, packets_sent]
	if role == Role.CLIENT:
		return "; online client: host tick %d drawn (newest %d), delay %d, stalls %d, skips %d, %d bytes in %d packets sent, own skater %.3f ms a tick, %d jumps, events %s" \
				% [_rt, _latest, _delay, stalls, skips, bytes_sent, packets_sent, own.usec / 1000.0 / maxf(own.steps, 1.0), own.jumps, str(events_in)]
	return ""


# --- the build ---

## This build, as HELLO carries it: {commit, build (its number as text, "" unknown), rules (the fingerprint, "" unknown),
## dev (true: it runs from the project's folder)}. An exported game's is its stamp (stamp_build); the project's folder's
## is the commit HEAD is on and the fingerprint of the files as they are, so changes not committed yet count. (A stamp
## lying in the folder is a build being made there: not this game's.) Without either only the online version is checked.
static func build_id() -> Dictionary:
	if not OS.has_feature("editor"):
		return stamp_build(FileAccess.get_file_as_string(Updater.STAMP)) if FileAccess.file_exists(Updater.STAMP) else {}
	var b := _checkout()
	b["rules"] = rules_print()
	b["dev"] = true
	return b


## build_stamp.txt's "<N> <commit>[+changes] <YYYY-MM-DD> [<fingerprint>]" (Updater.parse_stamp) as build_id() has it.
static func stamp_build(text: String) -> Dictionary:
	var st := Updater.parse_stamp(text)
	if st.is_empty():
		return {}
	var b := {"commit": String(st.commit), "build": str(st.build), "rules": String(st.get("rules", "")), "dev": false}
	if st.has("steam"):
		b["steam"] = true   # (#559: no UPDATE there, away_words)
	return b


## The fingerprint of the rules (RULES) in the project's files: the word tools/rules_print.py gives a build's stamp (how
## it's made is told there). "" in an exported game, whose scripts are compiled.
static func rules_print(root: String = "res://") -> String:
	var files: Array[String] = []
	for item: String in RULES:
		if item.ends_with("/"):
			if not DirAccess.dir_exists_absolute(root.path_join(item)):
				return ""
			for f in DirAccess.get_files_at(root.path_join(item)):
				if f.ends_with(".gd"):
					files.append(item + f)
		else:
			files.append(item)
	files.sort()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	for rel in files:
		if not FileAccess.file_exists(root.path_join(rel)):
			return ""
		var text := FileAccess.get_file_as_bytes(root.path_join(rel)).get_string_from_utf8().replace("\r\n", "\n")
		h.update((rel + "\n" + text).to_utf8_buffer())
		h.update(PackedByteArray([0]))
	return h.finish().hex_encode().left(12)


## Another PC's build out of its message, whatever is in there: build_id()'s shape, words cut short. An exported game
## from before #350 sent its build number as the commit and the commit as the build: put right.
static func read_build(v: Variant) -> Dictionary:
	if not v is Dictionary:
		return {}
	var out := {}
	for k in ["commit", "build", "rules"]:
		var w: Variant = v.get(k)
		out[k] = (w as String).strip_edges().left(64) if w is String else ""
	out["dev"] = v.get("dev") is bool and bool(v.get("dev"))
	if v.get("steam") is bool and bool(v.get("steam")):
		out["steam"] = true
	var n := String(out.commit)
	if n.is_valid_int() and n.length() < 8 and String(out.build).length() >= 7:
		out.commit = out.build
		out.build = n
	return out


## Whether two builds can play together, the online version apart: the same fingerprint. Where one has none (a build or a
## game from before #350): the same commit; where even that isn't known, yes.
static func same_rules(a: Dictionary, b: Dictionary) -> bool:
	for k in ["rules", "commit"]:
		var x := String(a.get(k, ""))
		var y := String(b.get(k, ""))
		if x != "" and y != "":
			return x == y
	return true


## Whose game is older: -1 mine, 1 theirs, 0 can't tell. By the online version, then the build number (the commit count).
static func older(mine: Dictionary, my_proto: int, theirs: Dictionary, their_proto: int) -> int:
	if my_proto >= 0 and their_proto >= 0 and my_proto != their_proto:
		return -1 if my_proto < their_proto else 1
	var a := String(mine.get("build", "")).to_int()
	var b := String(theirs.get("build", "")).to_int()
	if a > 0 and b > 0 and a != b:
		return -1 if a < b else 1
	return 0


## What a person is told when a join fails for the version. side: older(), seen from their PC; hosting: they're the host,
## and it was somebody else who couldn't join; the two builds say who has an UPDATE button (dev: the project's folder
## has none; steam: Steam updates it, #559).
static func away_words(side: int, hosting: bool, mine: Dictionary, theirs: Dictionary) -> String:
	var fix := func(b: Dictionary) -> String:
		return "get the newest version of the project and start it again" if b.get("dev", false) \
				else "quit, let Steam update the game and start it again" if b.get("steam", false) \
				else "go back to the front menu and press UPDATE"
	var fix_me: String = fix.call(mine)
	var fix_them: String = fix.call(theirs)
	if hosting:
		if side < 0:
			return "Somebody couldn't join: your game is older than theirs. %s, then host again." % _cap(fix_me)
		if side > 0:
			return "Somebody couldn't join: their game is older than yours. Ask them to %s.%s" % [fix_them,
					" (No UPDATE there? Then your version isn't out yet.)" if mine.get("dev", false)
					and not theirs.get("dev", false) and not theirs.get("steam", false) else ""]
		return "Somebody couldn't join: your game and theirs are different versions. Both of you need the newest one."
	if side < 0:
		return "Your game is older than the host's. %s." % _cap(fix_me)
	if side > 0:
		return "The host's game is older than yours. Ask the host to %s, then join again.%s" % [fix_them,
				" (No UPDATE there? Then your version isn't out yet: join with the installed game instead.)"
				if mine.get("dev", false) and not theirs.get("dev", false) and not theirs.get("steam", false) else ""]
	return "Your game and the host's are different versions. Both of you need the newest one: %s." % fix_me


static func _cap(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


## A game from the project's folder finds out its build number (the commit count, as tools/build_win.py numbers a build) when
## it goes online: only to say whose game is older, so without git, or in a copy without its whole history, it stays "".
func _number_build() -> void:
	if not build.get("dev", false) or String(build.get("build", "")) != "":
		return
	var out := []
	var code := OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-list", "--count", "HEAD"], out)
	var n := String(out[0]).strip_edges() if code == 0 and not out.is_empty() else ""
	var shallow := []
	if n.is_valid_int() and OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse",
			"--is-shallow-repository"], shallow) == 0 and String(shallow[0]).strip_edges() == "false":
		build["build"] = n


## The git checkout's HEAD (a worktree's too), read straight from .git: {commit, build: ""}, or {}.
static func _checkout() -> Dictionary:
	var root := ProjectSettings.globalize_path("res://")
	if root == "":
		return {}
	var git := root.path_join(".git")
	var gitdir := git
	if FileAccess.file_exists(git):
		var txt := FileAccess.get_file_as_string(git).strip_edges()
		if not txt.begins_with("gitdir:"):
			return {}
		gitdir = txt.substr(7).strip_edges()
		if gitdir.is_relative_path():
			gitdir = root.path_join(gitdir).simplify_path()
	elif not DirAccess.dir_exists_absolute(git):
		return {}
	if not FileAccess.file_exists(gitdir.path_join("HEAD")):
		return {}
	var head := FileAccess.get_file_as_string(gitdir.path_join("HEAD")).strip_edges()
	if not head.begins_with("ref:"):
		return {"commit": head, "build": ""}
	var ref := head.substr(4).strip_edges()
	var common := gitdir
	if FileAccess.file_exists(gitdir.path_join("commondir")):
		var c := FileAccess.get_file_as_string(gitdir.path_join("commondir")).strip_edges()
		common = c if c.is_absolute_path() else gitdir.path_join(c).simplify_path()
	for base in [gitdir, common]:
		if FileAccess.file_exists(base.path_join(ref)):
			return {"commit": FileAccess.get_file_as_string(base.path_join(ref)).strip_edges(), "build": ""}
	if FileAccess.file_exists(common.path_join("packed-refs")):
		for line in FileAccess.get_file_as_string(common.path_join("packed-refs")).split("\n"):
			if line.ends_with(" " + ref):
				return {"commit": line.get_slice(" ", 0), "build": ""}
	return {}


## "0e2e0e2 (build 428, rules 3f2a9c01b7de)", for the log.
static func build_text(b: Dictionary) -> String:
	var c := String(b.get("commit", ""))
	if c == "":
		return "an unknown version"
	var more := []
	if String(b.get("build", "")) != "":
		more.append("build " + String(b.build))
	if String(b.get("rules", "")) != "":
		more.append("rules " + String(b.rules))
	return c.left(7) + ("+changes" if c.ends_with("+changes") else "") \
			+ (" (%s)" % ", ".join(PackedStringArray(more)) if not more.is_empty() else "")


# --- addresses ---

## This PC's addresses another PC can reach it on: [{ip, kind ("tailscale", "home", "other"), name}], Tailscale
## first. Leaves out loopback, link-local, IPv6 and virtual adapters (WSL, Hyper-V, VirtualBox, VMware, Docker).
static func local_ips() -> Array:
	var out := []
	for iface in IP.get_local_interfaces():
		var name := String(iface.get("friendly", iface.get("name", "")))
		var low := name.to_lower()
		var virtual := false
		for bad in ["vethernet", "virtualbox", "vbox", "vmware", "hyper-v", "wsl", "loopback", "docker"]:
			if bad in low:
				virtual = true
		for ip in iface.get("addresses", []):
			var s := String(ip)
			if ":" in s or s.begins_with("127.") or s.begins_with("169.254.") or not s.is_valid_ip_address():
				continue
			var kind := ip_kind(s)
			if virtual and kind != "tailscale":
				continue
			out.append({"ip": s, "kind": kind, "name": name})
	var order := {"tailscale": 0, "home": 1, "other": 2}
	out.sort_custom(func(x, y): return order[x.kind] < order[y.kind])
	return out


static func ip_kind(ip: String) -> String:
	var o := ip.split(".")
	if o.size() != 4:
		return "other"
	var a := int(o[0])
	var b := int(o[1])
	if a == 100 and b >= 64 and b <= 127:
		return "tailscale"
	if a == 10 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31):
		return "home"
	return "other"


## The host's line on its join screen: where to reach it.
static func address_line(p: int, ips: Array = []) -> String:
	if ips.is_empty():
		ips = fake_ips if not fake_ips.is_empty() else local_ips()
	var parts := []
	for e in ips:
		if parts.size() >= 3:
			break
		var what := "Tailscale" if e.kind == "tailscale" else ("Home network" if e.kind == "home" else "Address")
		parts.append("%s %s" % [what, e.ip])
	if parts.is_empty():
		parts.append("no network address found")
	return "   ".join(parts) + "   Port %d" % p


# --- this game's own id (#529) ---

static func _new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


## Kept with the recent hosts, so a game that was started again is still known; a run with flags has a new one each time.
static func _own_id() -> String:
	if not Settings.keeps_file():
		return _new_id()
	var cf := ConfigFile.new()
	cf.load(CFG)
	var id := str(cf.get_value("me", "id", ""))
	if id == "":
		id = _new_id()
		cf.set_value("me", "id", id)
		cf.save(CFG)
	return id


# --- recent hosts (user://online.cfg; only a plain launch keeps them, like the settings) ---

static func recent() -> Array:
	if not fake_recent.is_empty():
		return fake_recent.duplicate()
	if not Settings.keeps_file():
		return []
	var cf := ConfigFile.new()
	if cf.load(CFG) != OK:
		return []
	var out := []
	for x in cf.get_value("join", "recent", []):
		out.append(String(x))
	return out


static func remember(addr: String, p: int) -> void:
	if not Settings.keeps_file() or addr == "":
		return
	var item := addr if p == DEFAULT_PORT else "%s:%d" % [addr, p]
	var list := recent()
	list.erase(item)
	list.push_front(item)
	while list.size() > RECENT_MAX:
		list.pop_back()
	var cf := ConfigFile.new()
	cf.load(CFG)
	cf.set_value("join", "recent", list)
	cf.save(CFG)
