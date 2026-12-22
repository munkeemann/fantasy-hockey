# Measuring real skaters from footage

`tools/skaters/footage.py` (#450) takes clips of one move, filmed from one angle or several, and gives the numbers our
clips are made of: how far each knee, hip and ankle bends, how far the trunk leans, how far out, back and up each skate
goes, how high the hips ride and how far they swing, how the shoulders turn against the hips, where each hand is, how
long the push and the recovery last. It can put our own clip beside the skater's and say what differs, biggest first. It
suggests; a person decides. It never writes to `skate_poses.py`.

**Privacy.** Footage is only measured from. No frame, clip, face or name of a skater ever goes into this repo, which is
public. Keep clips in a folder outside it (the owner's is `hockey-footage`, beside the project folder). Results go to
`build/footage/`, which git ignores; the tool refuses a folder inside the repo that git would take. What it writes holds
joint places, numbers and stick figures on a blank background, never a picture from the clip. A clip somebody else made
stays theirs: measure from it on your own PC, pass neither it nor pieces of it on.

## What to film or collect

One folder a move, one clip an angle, each named for where the camera stood:

```
hockey-footage/
  stride/       side.mp4  back.mp4  front34.mp4
  crossover/    side.mp4  back.mp4
  hockey_stop/  side.mp4  front.mp4
```

- **Angles**: `side` and `back` first: together they fix nearly everything. `front34` (from the front, halfway to the
  side) third. `front`, `back34`, and `left` / `right` in a name also work (`side_left`, `front34_right`: the skater's
  own left and right).
- **Best**: two or three phones filming the same skater at the same moment. Clap once in view of all of them, or let the
  tool line them up. **Nearly as good**: the same skater doing the move again for each angle. **Usable**: different
  skaters from different angles. **Least**: one angle.
- **One skater, whole in the picture**, skates included, the entire time, at least a third of the picture's height (half
  is better). Nobody passing in front. Tight clothes measure better than loose ones; skates should stand out from the ice.
- **Camera at hip to chest height**, 6 to 12 m away, held still (a tripod, a shelf on the boards). Following the skater
  works too; then the speed over the ice is not given.
- **60 frames a second** or more, 1080p, good light (a blurred skate is a lost skate). 30 works for a stride.
- **Length**: 3 to 6 strides at one speed (4 to 8 s), nothing else in the clip or `--from=` / `--to=` to cut it. A stop,
  a deke or a check: from half a second before to half a second after.
- **Slow motion**: fine, but say how slow (`--slow=4`), else the times are not real. The angles are right either way.
- Game footage from the stands or television works as "different takes" when one skater is large enough and stays whole
  in the picture for two strides, with no cut in between.

## Commands

```
python tools/skaters/footage.py ready                                what is still missing
python tools/skaters/footage.py measure ../hockey-footage/stride     what the skater does
python tools/skaters/footage.py compare ../hockey-footage/stride     and our clip beside it
python tools/skaters/footage.py compare ../hockey-footage            every move in there
python tools/skaters/footage.py --selftest                           proves the measuring, under a minute
```

Run without anything it lists every option: `--sync=side:2.35,back:1.10` (the clap in each clip), `--same-take`,
`--takes`, `--slow=side:4`, `--box=side:0.4,0.2,0.2,0.6` (which person: x, y, width, height as shares of the picture;
else the largest, most central one), `--from=`, `--to=`, `--moving=`, `--still=`, `--lens=`, `--height=1.85`,
`--look=realm_monk`. What belongs to the clips for good can stand in a `clip.json` in their folder:

```json
{"same_take": true, "height": 1.85, "clips": {"side": {"sync": 2.35, "slow": 4}, "back": {"sync": 1.1}}}
```

`compare` reads our clip from the game when `GODOT` is set to the console Godot (after an `--import`); without it, it
uses the copy kept for the self-test (`tools/skaters/footage/own_clips.json`, renewed by `footage.py ours`), and says so.

In the results folder: `report.md` (read this), `plots.png` (every measure over the cycle, the skater against ours),
`figures.png` (stick figures of both), `measures.json` (everything, for a program), `tracks/` (the joints read from each
video, so a second run is quick).

## The tracker

Finding the joints in a video is MediaPipe's pose landmarker, reading through OpenCV. They are not part of the repo and
the tool never downloads them. They can live in a Python of their own:

- packages: mediapipe 1.5.0, opencv-python-headless 5.1.0.95, numpy
- the model: `pose_landmarker_heavy.task` (Google's, from the MediaPipe pose landmarker page)
- `FOOTAGE_PYTHON`: that Python's program. `FOOTAGE_MODEL` (or `--model=`): the model file. Or both in
  `build/footage/settings.json`, which git ignores: `{"python": "...", "model": "..."}`

**It talks to Google while it reads a video.** This version of MediaPipe has usage logging built in (it calls it that) to
`play.googleapis.com`, and on the owner's PC it held a connection to a Google server open during a run. The names inside
it point to session starts, ends and counts, not pictures, but what it sends was not looked at, and no switch for it was
found. To be sure nothing leaves the PC, read the videos with the network off (the reading itself runs on the PC; not yet tried offline), or block that
Python in the firewall. The rest of this tool never uses the network.

Without a tracker, the joints can come as JSON from any other program (`side.json` in place of `side.mp4`); the format is
at the top of `tools/skaters/footage/tracks.py`.

**How far off it is.** Tried on renders of our own skaters striding, whose joints are known: 20 frames a camera at 480 by
480, side, back and front34. They are painted game characters, not people in hockey gear; on real players it may be better
or worse, and that has not been measured.

| typical distance from the true joint, % of a leg | the monk | the fighter |
|---|---|---|
| shoulders | 3 to 6 | 2 to 9 |
| hips | 6 to 18 | 3 to 9 |
| knees | 4 to 20 | 4 to 23 |
| ankles | 4 to 13 | 3 to 10 |
| heels and toes (skates) | 3 to 24 | 3 to 14 |
| elbows | 1 to 12 | 5 to 19 |
| wrists (hands on the stick) | 6 to 35 | 14 to 53 |

- **Skates**: the heel and toe wander along the boot and the holder; the ankle bend from them is worthless (off by 6 to 36
  degrees). From the side it called the left leg the right one in 6 of 20 frames (mostly put back).
- **Hands on the stick**: the far hand from the side, and mostly both from behind, are guesses, and the tracker says so itself
  (a confidence near 0): such readings are left out, so the hands are often "not seen".
- **Knees** from behind, and the far knee from the side: off by a fifth of a leg. A knee bend came out 10 to 42 degrees
  off, mostly too straight. **Never take "the skater's leg is straighter" from it without looking at the clip.**
- **Trunk lean** came out 12 degrees too upright on the monk and right on the fighter: a hint, no more.
- **The stick's blade can be taken for a foot**: on the barbarian (a caped orc) both feet were read on it from the side.
  Two cameras notice, since they no longer agree on one body; one camera cannot.

What held up on both the monk and the fighter: how far out the skate goes at its farthest (within 8% of a leg), how high it
lifts (within 3%), the hips' swing, the hips' turn (within 9 degrees), the length of the cycle and, unless the clips are
marked as badly read (then up to 22% off), the push's share of it (within 6% of the cycle). So from a video only these may be suggested; the rest is
marked rough. The plus or minus of a video's numbers has these errors in it. They were set from these same two bodies, so
that they cover them proves nothing about the next one. A clip read badly (legs hardly seen, cameras that disagree) is
marked rough throughout, and so is any single angle.

## What the numbers mean

Lengths are shares of the leg, hip joint to ankle, so a tall skater and a goblin compare. 180 degrees is a straight knee
or hip. A cycle runs from one left push to the next, as in `skate_poses.py`. Each measure has a plus or minus and a trust:

- **good**: seen by cameras that fix it
- **fair**: put together from different takes, or from one angle that shows it well
- **rough**: worked out from the lengths of the bones, not seen. A hint, never a suggestion
- **no**: these angles cannot show it, and no number is given. A gap in a curve is a joint that was not seen; it is never
  filled in

| what you have | what it gives | error in the self-test |
|---|---|---|
| (a) several cameras on one take | everything, with the speed over the ice if the cameras stood still | 2 to 3 degrees, 1 to 2% of a leg |
| (b) different takes or skaters | everything, as the average cycle; two people's habits mixed | 2 to 3 degrees, 1 to 2% |
| (c) the side only | hip bend, lean, reach forward and back, lift, hip height, timing. Knee, ankle, elbow, sideways reach and turns only rough | 2 degrees, 2%; the rough ones 6 degrees, 10% |
| (c) the back only | sideways reach, sway, tilts. No knee, no lean, no reach back | 3 degrees, 2% |

**With a video, read the errors under "The tracker" instead.** Those above are for our own clips seen by made-up cameras
with a made-up tracker's slips (twice 0.9% of the body's height, 5% of joints missing, left and right mixed up now and
then): they prove the measuring, not the tracker.

How it works: the cameras need no setting up. Every clip's joints are cleaned (left and right put back, slips dropped,
gaps left open), the clips are lined up on their movement, and then one body with fixed bone lengths and one place per
camera are fitted to all the pictures at once. With different takes, each cycle is laid on the average cycle first.

## From numbers to poses

`compare` ends with a table for `skate_poses.py`: the constant, where it stands, what the footage suggests. It moves a
constant by the difference between the skater and our clip measured the same way, so what the solver does to
a pose mostly cancels out (what the tracker does, does not). Three rules are built in:

- **A leg longer or straighter than ours is told, never suggested.** The owner took a nearly straight push leg back out of
  the Monk ("Wait he's extending way too hard lol. Undo that"): whatever the footage says, that one is his call.
- **Hands are told, never suggested.** Both hands stay on the stick except in a poke (the owner: "He shouldn't take his
  hand off his stick unless poking"), whatever the skater in the footage does.
- A difference within the footage's own error, or only roughly told, gives no value.
