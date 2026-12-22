"""Numbers for our skating clips, measured from footage of real skaters (#450). The command is tools/skaters/footage.py;
how to use it: docs/skaters/footage.md.

  tracker.py   a video -> where each joint is in each frame (MediaPipe, in a Python of its own)
  tracks.py    those joints as JSON: picking the skater, cleaning, the clock, the cycle, lining clips up
  solve.py     several views -> the body in 3D, the cameras worked out from the body itself
  analyse.py   the clips -> which case it is (one take, several takes, one camera), the cycles laid together
  measures.py  the body in 3D -> bends, leans, reaches, timing, each with how far to trust it
  report.py    the JSON, the words, the plots, the stick figures, the comparison with our own clip
  selftest.py  all of it on our own clips seen by made-up cameras, where the answer is known

Axes everywhere: x to the skater's left, y up, z ahead. Lengths in leg lengths (hip joint to ankle), so a tall skater,
a short one and a goblin compare.
"""
