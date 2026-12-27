"""Where a built skater's files are (#546), for the build tools; the game's own is Skins.file (scripts/sim/skins.gd).

    assets/skaters/             <look>_lowpoly.*: what the game draws, and all a release has
    assets/skaters_original/    <look>.*: the originals they were modelled from, in the project only (export_presets.cfg
                                leaves the folder out; the Developer page's Character models switches to them)
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LOW = "_lowpoly"
LOW_DIR = os.path.join(ROOT, "assets", "skaters")
ORIGINAL_DIR = os.path.join(ROOT, "assets", "skaters_original")


def skater_file(look, end=".glb"):
    """The look's .glb, or with `end` its ".json" or "_team0.jpg"."""
    return os.path.join(LOW_DIR if look.endswith(LOW) else ORIGINAL_DIR, look + end)
