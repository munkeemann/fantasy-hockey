"""True pictures of the game and what they cost (#570), with no window on anybody's screen: runs tools/real_shot.gd on a
hidden Windows desktop of its own, drawn by the real graphics card.

    python tools/real_shot.py <out_dir> hud1,ice_low,front [--arena=tavern] [--size=1600x900] [--quality=2] [--secs=120]

One run at a time on this PC (others wait). It refuses while somebody plays: League, or any full-screen program. Without
Windows or a graphics card: tools/match_shot.gd and tools/ui_shot.py draw stand-ins.
"""
import ctypes as C
import ctypes.wintypes as W
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
k, u = C.WinDLL("kernel32", use_last_error=True), C.WinDLL("user32", use_last_error=True)


class Start(C.Structure):
    _fields_ = ([("cb", W.DWORD), ("r", W.LPWSTR), ("desk", W.LPWSTR), ("title", W.LPWSTR)]
                + [(n, W.DWORD) for n in "x y w h cx cy fill flags".split()]
                + [("show", W.WORD), ("cb2", W.WORD), ("r2", C.c_void_p), ("i", W.HANDLE), ("o", W.HANDLE), ("e", W.HANDLE)])


class Proc(C.Structure):
    _fields_ = [("p", W.HANDLE), ("t", W.HANDLE), ("pid", W.DWORD), ("tid", W.DWORD)]


class Sec(C.Structure):
    _fields_ = [("n", W.DWORD), ("d", C.c_void_p), ("inh", W.BOOL)]


u.CreateDesktopW.restype = W.HANDLE
u.CreateDesktopW.argtypes = [W.LPCWSTR, C.c_void_p, C.c_void_p, W.DWORD, W.DWORD, C.c_void_p]
u.CloseDesktop.argtypes = [W.HANDLE]
k.CreateFileW.restype = W.HANDLE
k.CreateFileW.argtypes = [W.LPCWSTR, W.DWORD, W.DWORD, C.c_void_p, W.DWORD, W.DWORD, W.HANDLE]
k.CreateMutexW.restype = W.HANDLE
k.WaitForSingleObject.argtypes = [W.HANDLE, W.DWORD]
k.TerminateProcess.argtypes = [W.HANDLE, W.UINT]
k.GetExitCodeProcess.argtypes = [W.HANDLE, C.c_void_p]
k.CloseHandle.argtypes = [W.HANDLE]


def busy():
    """Why not now, or ""."""
    if "League of Legends.exe" in subprocess.run(["tasklist"], capture_output=True, text=True).stdout:
        return "League is open"
    q = C.c_int()
    C.WinDLL("shell32").SHQueryUserNotificationState(C.byref(q))
    return "a full-screen program is open" if q.value in (2, 3) else ""


def run(secs, cmd, log):
    name = "hidden%d" % os.getpid()
    desk = u.CreateDesktopW(name, None, None, 0, 0x10000000, None)
    if not desk:
        raise C.WinError(C.get_last_error())
    sec = Sec(C.sizeof(Sec), None, True)
    f = k.CreateFileW(log, 0x40000000, 3, C.byref(sec), 2, 0x80, None)
    s, p = Start(), Proc()
    s.cb, s.desk, s.flags, s.o, s.e = C.sizeof(Start), "WinSta0\\" + name, 0x100, f, f
    if not k.CreateProcessW(None, C.create_unicode_buffer(subprocess.list2cmdline(cmd)), None, None, True,
                            0x08000000 | 0x4000, None, HERE, C.byref(s), C.byref(p)):
        raise C.WinError(C.get_last_error())
    if k.WaitForSingleObject(p.p, int(secs * 1000)) != 0:
        k.TerminateProcess(p.p, 2)      # (main: not a finished run)
        print("stopped after %d s" % secs)
    code = W.DWORD()
    k.GetExitCodeProcess(p.p, C.byref(code))
    k.CloseHandle(f)
    u.CloseDesktop(desk)
    return code.value


def main():
    words = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if len(words) != 2:
        sys.exit(__doc__)
    out = os.path.abspath(words[0])
    os.makedirs(out, exist_ok=True)
    godot = os.environ.get("GODOT") or shutil.which("godot") or os.path.expanduser(
        "~/OneDrive/Documents/Godot/Godot_v4.7.1-stable_win64.exe")
    turn = k.CreateMutexW(None, False, "hexdefense_hidden_gpu")      # (shared with the owner's other games' picture tools)
    if k.WaitForSingleObject(turn, 540000) not in (0, 0x80):
        sys.exit("another picture run did not finish in time")
    why = busy()
    if why:
        sys.exit("NOT RUN: " + why)
    size = opts.pop("size", "1600x900")
    secs = float(opts.pop("secs", 150))
    log = os.path.join(out, "log.txt")
    code = run(secs, [godot, "--path", HERE, "--audio-driver", "Dummy", "--windowed", "--resolution", size, "--script",
                      "res://tools/real_shot.gd", "--", out.replace("\\", "/"), "--only=" + words[1], "--size=" + size]
               + ["--%s=%s" % o for o in opts.items()], log)
    lines = open(log, encoding="utf-8", errors="replace").read().splitlines()
    print("\n".join(x for x in lines if x.startswith("shot ") or "hitch" in x or "ERROR" in x or "   at: " in x)[:6000])
    sys.exit(1 if code not in (0, 1) else 0)      # (1: ui_shot's own layout finds)


if __name__ == "__main__":
    main()
