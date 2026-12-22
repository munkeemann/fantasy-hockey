"""A video -> where each joint of everybody in it is, frame by frame, as the JSON tracks.py reads.

The tracker is MediaPipe's pose landmarker (33 points a body, heels and toes among them) reading frames through OpenCV.
Neither comes with the repo and neither is ever fetched from here. They may live in a Python of their own:

  FOOTAGE_PYTHON  that Python's program (left out: the one running this)
  FOOTAGE_MODEL   the model file, pose_landmarker_heavy.task

or the same two as "python" and "model" in build/footage/settings.json, which git ignores. The tracking runs as its own
program, so its chatter goes to a file beside the joints and a crash in it is only a failed clip.

Another tracker fits in by writing the same JSON.
"""
import json
import os
import subprocess
import sys

from .tracks import FootageError

VIDEO = (".mp4", ".mov", ".avi", ".mkv", ".m4v", ".webm")
NEEDS = "mediapipe 1.5.0, opencv-python-headless 5.1.0.95 and numpy"
MODEL = "pose_landmarker_heavy.task"
PEOPLE = 5            # at most this many bodies a frame
ENOUGH = 60.0         # frames a second of real time: more adds nothing at a skater's speed

# our joint -> MediaPipe's point
POINTS = {"nose": 0, "l_shoulder": 11, "r_shoulder": 12, "l_elbow": 13, "r_elbow": 14, "l_wrist": 15, "r_wrist": 16,
          "l_hip": 23, "r_hip": 24, "l_knee": 25, "r_knee": 26, "l_ankle": 27, "r_ankle": 28, "l_heel": 29, "r_heel": 30,
          "l_toe": 31, "r_toe": 32}


def settings(root, model=None):
    """(python, model file) from the command line, the environment, then the git-ignored settings file."""
    local = {}
    p = os.path.join(root, "build", "footage", "settings.json")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            local = json.load(f)
    return (os.environ.get("FOOTAGE_PYTHON") or local.get("python") or sys.executable,
            model or os.environ.get("FOOTAGE_MODEL") or local.get("model"))


def missing(python, model):
    """What still has to be there before a video can be read, in words, or None."""
    out = []
    if not os.path.exists(python):
        out.append("FOOTAGE_PYTHON points to a program that is not there")
    else:
        r = subprocess.run([python, "-c", "import importlib.util as u\nprint([m for m in ('mediapipe', 'cv2', 'numpy') "
                            "if u.find_spec(m) is None])"], capture_output=True, text=True)
        if r.returncode or "'" in r.stdout:
            out.append("the Python used has no %s (needed: %s)" % (
                ", ".join(m for m in ("mediapipe", "cv2", "numpy") if m in r.stdout) or "working packages", NEEDS))
    if not model:
        out.append("no model file: set FOOTAGE_MODEL, or --model=, to %s" % MODEL)
    elif not os.path.exists(model):
        out.append("the model file is not where FOOTAGE_MODEL or --model says")
    if not out:
        return None
    return ("Videos cannot be read yet: " + "; ".join(out) + ". This tool never downloads anything; see "
            "docs/skaters/footage.md, \"The tracker\". Joints another program wrote as JSON work without it.")


def track(video, out, python, model, slow=1.0, start=None, end=None):
    """Runs the tracker on one video, writes `out`."""
    why = missing(python, model)
    if why:
        raise FootageError(why)
    here = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "footage.py")
    log = out + ".log"
    with open(log, "w", encoding="utf-8", errors="replace") as f:
        r = subprocess.run([python, here, "--read-video", video, out, model, str(slow), str(start or ""), str(end or "")],
                           stdout=subprocess.PIPE, stderr=f, text=True)
    if r.returncode or not os.path.exists(out):
        raise FootageError("%s: the tracker failed: %s (its own words are in %s)" % (
            os.path.basename(video), (r.stdout or "").strip().split("\n")[-1] or "no reason given", log))
    return out


class _Background:
    """Whether the camera moves: how far what is behind the people travels across the picture."""

    def __init__(self):
        self.old, self.at, self.far, self.used, self.frames = None, [0.0, 0.0], [], 0, 0

    def look(self, cv2, np, rgb, boxes):
        k = 480.0 / max(rgb.shape[:2])
        g = cv2.resize(cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY), None, fx=k, fy=k)
        mask = np.full(g.shape, 255, np.uint8)
        for x0, y0, x1, y1 in boxes:
            dx, dy = 0.15 * (x1 - x0) + 4, 0.08 * (y1 - y0) + 4
            mask[max(0, int((y0 - dy) * k)):int((y1 + dy) * k) + 1, max(0, int((x0 - dx) * k)):int((x1 + dx) * k) + 1] = 0
        self.frames += 1
        if self.old is not None:
            p = cv2.goodFeaturesToTrack(self.old[0], 120, 0.02, 8, mask=self.old[1])
            if p is not None and len(p) >= 8:
                q, ok, _ = cv2.calcOpticalFlowPyrLK(self.old[0], g, p, None)
                ok = ok.ravel() == 1
                if ok.sum() >= 8:
                    d = np.median((q - p).reshape(-1, 2)[ok], 0)
                    self.at = [self.at[0] + float(d[0]), self.at[1] + float(d[1])]
                    self.used += 1
        self.far.append(tuple(self.at))
        self.old = (g, mask)

    def moved(self, np, size):
        """True, False, or None where the background gave nothing to go by (bare ice)."""
        if self.used < 0.5 * max(self.frames - 1, 1):
            return None
        a = np.array(self.far)
        k = 480.0 / max(size)
        return bool(np.ptp(a, 0).max() / k > 0.02 * max(size))


def read_video(video, out, model, slow=1.0, start=None, end=None):
    """In the tracker's own Python: every frame's bodies into `out`. Only joint places are written, never a picture."""
    import cv2
    import mediapipe as mp
    import numpy as np
    from mediapipe.tasks import python as tasks
    from mediapipe.tasks.python import vision

    cap = cv2.VideoCapture(video)
    if not cap.isOpened():
        raise SystemExit("this video cannot be opened (its format may be one OpenCV does not read; mp4 with H.264 works)")
    fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
    skip = max(1, int(fps * slow // ENOUGH))
    with open(model, "rb") as f:
        options = vision.PoseLandmarkerOptions(
            base_options=tasks.BaseOptions(model_asset_buffer=f.read(),
                                           delegate=tasks.BaseOptions.Delegate.CPU), running_mode=vision.RunningMode.VIDEO,
            num_poses=PEOPLE, min_pose_detection_confidence=0.4, min_pose_presence_confidence=0.4,
            min_tracking_confidence=0.4)
    frames, back, size, last = [], _Background(), None, -1
    with vision.PoseLandmarker.create_from_options(options) as marker:
        i = -1
        while True:
            ok, bgr = cap.read()
            if not ok:
                break
            i += 1
            t = i / fps
            ms = cap.get(cv2.CAP_PROP_POS_MSEC)      # phones film at an uneven rate: the file's own clock when it has one
            if ms and i:
                t = ms / 1000.0
            if i % skip or (start is not None and t < start):
                continue
            if end is not None and t > end:
                break
            rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
            h, w = rgb.shape[:2]
            size = [w, h]
            stamp = max(last + 1, int(round(t * 1000)))
            last = stamp
            r = marker.detect_for_video(mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(rgb)), stamp)
            people, boxes = [], []
            for body, world in zip(r.pose_landmarks, r.pose_world_landmarks):
                js = {}
                for n, k in POINTS.items():
                    p = body[k]
                    js[n] = [round(p.x * w, 2), round(p.y * h, 2),
                             round(min(float(p.visibility or 0.0), float(p.presence or 0.0)), 3)]
                # its own guess at depth (metres, hips at 0, y down), kept for a look; the measures do not use it
                ws = {n: [round(world[k].x, 3), round(world[k].y, 3), round(world[k].z, 3)] for n, k in POINTS.items()}
                people.append({"joints": js, "world": ws})
                xs, ys = [q[0] for q in js.values()], [q[1] for q in js.values()]
                boxes.append((min(xs), min(ys), max(xs), max(ys)))
            back.look(cv2, np, rgb, boxes)
            frames.append({"t": round(t, 4), "people": people})
    cap.release()
    if not frames:
        raise SystemExit("no frames were read between the start and the end asked for")
    found = sum(1 for f in frames if f["people"])
    if not found:
        raise SystemExit("nobody was found: the skater should fill at least a third of the picture's height")
    doc = {"source": "mediapipe", "size": size, "fps": round(fps / skip, 3), "moving": back.moved(np, size), "frames": frames}
    with open(out, "w", encoding="utf-8") as f:
        json.dump(doc, f, separators=(",", ":"))
    print("read %d frames, a body in %d" % (len(frames), found))
