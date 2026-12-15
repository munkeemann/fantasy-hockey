# Animation plan (ticket 245)

The owner: "we really need to fix the animations, that's a weak point of the current project." Asked for first:
"skating with the puck, so the handler moves slightly side to side in front of them, moving the stick over the puck to
switch sides" and "when standing with the puck, have the dominant hand about 1/3 of the way down the shaft and the
other hand near the top. today they hold the stick near the top with both hands around their sternum."

This page says what is wrong, what was tried on one skater (the Realm's Monk), what to do next, and what the owner
needs to decide. Numbers come from `tools/skaters/carry_measure.gd`, which measures the skater as the game draws it.

**Since the trial** (ticket 261, the owner: "Much better! ... switch his lower hand to be under the stick, and his higher
hand to be on top. Second, make sure the stick goes over the puck instead of through it"): in the game on the Realm's Monk;
the grip is a bat's (the top hand over the stick, the lower one, since ticket 263, on its outer side with the back of the
hand outside, and the body tipped over the stick, both from the owner's photo: `monk_grip.jpg`), the top of the stick 9 cm further
ahead so the lower wrist clears his tabard, and the blade is lifted 11 cm before it crosses. The rollout uses both.

## What is wrong today

Measured on the Monk before any change:

| | today | a real player |
|---|---|---|
| arms (shoulder to wrist) | 26% of his height | about 32% |
| hands while skating | 23 cm apart, both at the top of the stick | 40 to 50 cm apart |
| bottom hand | 17% of the way down the shaft | about a third |
| top hand | at chest height, in front of the belly, 33 cm ahead | at the hip, out to the side |
| stick | 65 degrees to the ice, nearly upright | 45 to 50 degrees |
| standing | the bottom hand is off the stick, hanging | both hands on |
| gliding | chest, head, hands and blade move 0 cm | always a little motion |
| the blade against the body | never moves in any skating clip | works the puck |

In plain words:

1. **The hold is a broom hold.** The arms are short, so an earlier fix lifted the stick until both hands could reach.
   That put both hands at the sternum and stood the stick up.
2. **The stick is frozen.** In every skating clip the blade sits on one spot. Nothing handles the puck.
3. **A gliding skater is a statue.** Nothing above the skates moves.
4. **Hands come off.** Standing, in crossovers, in the hockey stop and in a deke the bottom hand lets go. Going into
   a deke it jumps 21 cm in one frame. That is the "hand popping".
5. **The clips drive the puck, loosely.** A clip puts the blade somewhere and the game hopes the puck is there. In a
   deke the drawn blade is up to 27 cm from the real puck. The check allows 30.

## What I recommend

Two changes, used together.

**1. A new hold, built into the clips (the "hip carry").** The top hand holds the butt end beside the hip. The bottom
hand is a third of the way down. Knees bent, chest open, like the owner's photo. Short-armed characters get arms of a
person's length. This is the same pipeline as today (`skate_poses.py`, `build_all.py`), one word per look.

**2. A stickhandling layer in the game's view (`scripts/view/stick_hands.gd`).** The clips still move the legs and
the body. While the skater carries the puck, the game itself places the stick and the arms, every frame:

- the **puck leads**: the blade is put beside the puck, then the stick is laid from the blade to the top hand, then
  both arms are bent to hold it (the same two-bone maths the build uses);
- the puck is drawn a little to each side of its true spot, once over and back per stride, so it keeps the stride's
  rhythm; slower and smaller when gliding; still when standing;
- the blade pushes the puck across, lifts over it, lands on the far side and cups it;
- the top hand swings the other way (it drives the stick, the bottom hand is the pivot and slides a little);
- the chest turns and tips with the puck, the head stays on the play.

Why this way:

- **It fixes the cause.** The stick follows the puck, so the blade is on the puck by construction, not by luck.
- **One piece of code serves every look.** No new clips per character. A look joins by being rebuilt with the hip
  carry (8 seconds) and looked at.
- **Online play and replays need nothing.** The layer reads only what the game already sends and records. Left
  shots are the same code under the existing mirror.
- **Cost on a Steam Deck is nothing to notice.** Two arm solves and a few bone writes per skater per frame.
- **Shots, passes, dekes, dangles, checks and abilities keep their clips.** The layer fades out as an action clip
  fades in, and back. Measured: no hand moves faster through those blends than the shot's own swing.

## The puck: true spot or drawn spot

The side to side is **in the view only**. The sim's puck does not move. The drawn puck and the blade swing together,
11 cm to each side at most.

- Why it is safe: a stick check hits a puck within 30 cm of the blade's path (`Match.STICK_R`). 11 cm is well inside.
  Today's clips already draw the blade up to 27 cm from the puck.
- Shots and passes still leave from the true spot. The swing fades out as the wind-up starts. On a tap the drawn puck
  is at most 11 cm off as it leaves, for one frame.
- Nothing changes for balance, bots, online snapshots or replays.

The other way is to move the true puck (`hand_f` swinging in the sim). Then what you see is exactly what a stick
check hits, and good timing could matter: check when the puck is on your side. But it changes stick checks, shot
angles, bots and online, and needs a balance run. I did not do it. It could come later behind one constant if the
owner wants timing to matter.

## What the Monk trial showed

Pictures: `carry_monk_before_after.jpg`, `carry_monk_before_after_player.jpg`, `stickhandle_monk_three.jpg`, `stickhandle_monk_player.jpg`,
`stickhandle_monk_left.jpg`, `carry_monk_moves.jpg` in this folder.

| | before | after |
|---|---|---|
| arms | 26% of height | 32% (stretched 1.25 times) |
| stick to the ice | 65 degrees | 51 degrees |
| standing, bottom hand | off the stick | on it, 30% of the way down |
| hands apart, standing / skating | 29 (one hand off) / 23 cm | 39 / 35 to 39 cm |
| top hand | 20 cm above the hips, on the centre line | 8 cm above the hips, 22 to 25 cm out to the side |
| blade side to side, gliding / striding | 0 / 0 cm | 19 / 32 cm, lifting 7 cm over the puck |
| chest turn while striding | 10 degrees | 14 degrees |
| bottom hand's worst jump, into a deke | 21 cm in a frame | 8 cm |
| blade to the drawn puck while carrying | fixed in the clip | 10 cm (it sits beside the puck) |

What was tried and kept:

- Three builds of the hold. Top hand lower gave a better line but the bottom hand let go once a stride. Arms 1.2
  times were still short. Kept: arms 1.25, top hand 8 to 12 cm above the hip joint.
- The blade beside the puck: first straight to the side, which hid the change of sides because the blade lies at a
  slant. Kept: beside the puck across the blade's own face.
- The rhythm: the puck swinging with the hips or against them. Kept: against. The body goes one way and the puck
  the other, so the arms visibly work. It is one number (`StickHands.PHASE`) if the owner prefers the other.

What is still weak:

- **Not seen in the real game by a person.** All checks and pictures are headless. Feel at full speed needs the
  owner's eyes.
- The hop over the puck is quick. From the player's camera it reads as the blade changing sides, not as a clear lift.
- Crossovers and the hockey stop without the puck still let the bottom hand go, as before.
- A deke and a dangle still use the old deke clip. They blend cleanly, but the blade is not yet puck-led there.
- The hips do not sway with the puck, only the chest. Moving the hips needs the legs solved live too.
- The Monk's longer arms change his outline a little. Look at him.
- The Sorcerer's mirror copies would swing out of step with her. Fix when she gets the layer.

## What I rejected, and why

| way | verdict |
|---|---|
| Better clips only | Needed for the hold, and used. Not enough for the puck: clips are blended, and a blend of blade paths is not on the puck. Every new motion is a clip times 24 looks. |
| Longer arms, new stick lie only | Used, as part of the hold. Alone it gives a good statue. |
| Godot's own IK nodes (TwoBoneIK3D, FABRIK3D, CCDIK3D, JacobianIK3D, SplineIK3D, LookAtModifier3D: all present in 4.7.1, checked in the engine) | Same idea as the layer. They run later in the frame, after the tools and checks have read the bones, and the two-bone case is 40 lines of our own that match the build's maths exactly. Worth a look again if we solve legs or spines. |
| Additive clips in the blend tree (AnimationNodeAdd2 exists) | Fine for lean and breathing later. Cannot keep a blade on a moving puck. |
| Springs (SpringBoneSimulator3D exists) | For capes, hoods and beards later. Not for hands on a stick. |
| Motion capture, free libraries | No free hockey set turned up in a short search. Mocap would not fit these short bodies or the sim's puck spot without the same IK on top. |
| Meshy animation | Its library has no skating or hockey moves (searched). Text-to-motion is 3 to 10 credits a motion per character, so several hundred credits for the cast, and the result knows nothing of the stick or the puck. Not bought. |
| Hand keying in Blender | Best quality per clip, worst cost: every clip, 24 looks, redone when a number changes. Nobody here to do it. |

## Rollout

Each look: add it to `CARRY` as `"hip"` in `tools/skaters/build_all.py` (and to `ARM_SCALE` if its arms are under
about 30% of its height), rebuild, import, run `skater_check` (its `CARRY` lines), look at three pictures.

| step | looks | effort | risk |
|---|---|---|---|
| 1 | The Greenskins' Monk | 15 min | low: same build as the trial |
| 2 | Mediums: fighter, orc, both Druids, both Rangers | 1 to 2 hours | the bow-sticks (the string must not turn into the body when the blade cups); cloaks |
| 3 | Heavies: barbarian (from his own low carry), warlord, both Paladins | 1 to 2 hours | big shoulders, hammer heads |
| 4 | Lights: both Danglers, Rogues, Sorcerers, Clerics | 2 to 3 hours | 1.2 to 1.3 m bodies with big heads and very short arms: the hold may need its own numbers; the mirrors |
| 5 | The penguins | 30 min | flippers: may keep the old hold |

Goalies keep their own stance. Before step 2, the owner plays the Monk and says how it feels.

## Next animations worth fixing, best first

Ranked by how much better the game would look. The first three build on the layer made here. I measured the carry
only; the rest is from reading the clips and the view code, so each needs its own look first.

1. **Hands always on the stick.** Use the layer without the puck too, and in dekes and dangles with the blade led by
   the puck. Ends the let-go in crossovers and stops and the 27 cm blade gap in dekes.
2. **A living glide.** Breathing, a slow weight shift, a lean into speed and out of braking. Today nothing moves.
3. **Receiving a pass and picking up a puck.** Today the puck just appears on the blade. A reach and a cushion.
4. **The three shots.** Snap, wrist and slap share one wind-up clip scrubbed to different points. Give each its own
   weight shift and follow-through. The pass borrows the shot's wind-up: give it a sweep.
5. **Skating backwards.** It is the forward stride played in reverse. It needs its own C-cuts.
6. **Turns.** Crossovers carry no puck handling and let a hand go. The hockey stop could dig in more.
7. **Being hit.** One fall clip covers knocked down, beheaded and burst. A stagger and a shoulder-first fall.
8. **Cloth and hair.** Springs on capes, hoods, sashes and beards.
