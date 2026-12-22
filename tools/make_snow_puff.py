"""The snow a skate throws up (#466): assets/fx/snow_puff.png, four small painted pieces of shaved ice.

A 2 x 2 sheet of 64 px cells (scripts/view/snow_spray.gd's GRID): two flakes on top, two puffs below. Each is a clump of
soft round blobs, white where the light falls (above, left) and a clear pale blue on its under side: on bright ice the
blue is what the eye sees, on dark ice the white. The edge fades to nothing inside the cell, so no square shows.

Free. Run: python tools/make_snow_puff.py [out.png]   (needs numpy and Pillow), then Godot's --import.
"""
import os
import sys

import numpy as np
from PIL import Image

CELL = 64
UP = 4                                       # painted this many times larger, then scaled down
LIT = np.array([255.0, 255.0, 255.0])
SHADE = np.array([120.0, 166.0, 222.0])      # the mist's under side: sky blue, never grey ...
PALE = np.array([188.0, 212.0, 240.0])       # ... a flake's: paler, or it would look like a bead
# (a cell: how many blobs, how far they sit from the middle, how big, how soft the edge is; of half a cell)
CELLS = [(3, 0.14, 0.86, 0.7), (4, 0.28, 0.74, 0.7), (14, 0.52, 0.60, 1.0), (16, 0.56, 0.56, 1.0)]


def piece(rng, blobs, out, size, soft):
    n = CELL * UP
    y, x = np.mgrid[0:n, 0:n]
    x = (x + 0.5) / n * 2.0 - 1.0
    y = (y + 0.5) / n * 2.0 - 1.0
    thin = np.ones((n, n))                   # what is left to see through
    light = np.zeros((n, n))
    seen = np.full((n, n), 1e-6)
    for i in range(blobs):
        a = rng.uniform(0.0, 2.0 * np.pi)
        r = out * np.sqrt(i / max(blobs - 1, 1))
        cx, cy = r * np.cos(a), r * np.sin(a) * 0.85
        s = size * rng.uniform(0.75, 1.15)
        d = np.hypot(x - cx, y - cy) / s
        cover = np.clip((1.0 - d) / soft, 0.0, 1.0)
        cover = cover * cover * (3.0 - 2.0 * cover)
        up = np.clip(0.5 - 0.55 * ((y - cy) * 0.85 + (x - cx) * 0.45) / s, 0.0, 1.0)
        light += cover * up
        seen += cover
        thin *= 1.0 - cover * (0.85 if soft < 0.9 else 0.3)      # (the mist: see-through, thicker in its middle)
    alpha = 1.0 - thin
    edge = np.clip((0.96 - np.hypot(x, y)) / 0.3, 0.0, 1.0)
    alpha *= edge * edge * (3.0 - 2.0 * edge)
    whole = np.clip(0.5 - 0.6 * (y * 0.85 + x * 0.35), 0.0, 1.0)      # the clump's own light, over its blobs'
    k = np.clip(0.45 * light / seen + 0.55 * whole, 0.0, 1.0)
    k = np.clip((k - 0.2) / 0.45, 0.0, 1.0)[..., None]
    dark = SHADE if soft >= 0.9 else PALE
    rgb = dark + (LIT - dark) * k
    return np.dstack([rgb, alpha * 255.0])


def small(a):
    """Scaled down with the colour weighed by its cover (no dark rim)."""
    n = CELL
    al = a[..., 3:] / 255.0
    box = lambda v: v.reshape(n, UP, n, UP, -1).mean(axis=(1, 3))
    cover = box(al)
    rgb = np.where(cover > 1e-4, box(a[..., :3] * al) / np.maximum(cover, 1e-4), LIT)
    return np.dstack([rgb, cover * 255.0])


def main():
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "assets", "fx", "snow_puff.png")
    rng = np.random.default_rng(466)
    cells = [small(piece(rng, *c)) for c in CELLS]
    sheet = np.vstack([np.hstack(cells[:2]), np.hstack(cells[2:])])
    Image.fromarray(np.clip(sheet + 0.5, 0, 255).astype(np.uint8), "RGBA").save(out, optimize=True)
    print("SNOW", os.path.basename(out), os.path.getsize(out), "bytes")


if __name__ == "__main__":
    main()
