"""Trains and scores the player of tools/ceiling_play.gd (#335): PPO (a policy gradient) in plain numpy. docs/ceiling/play.md.

  python tools/ceiling_play.py train --dir=RUN [--hours=1] [--human] [--from=FILE] [--lineups=hrg,hrg] [--solo=0.5]
  python tools/ceiling_play.py eval  --dir=RUN --n=60 --net=FILE [--arms=perfect,human,hands] [--mine=hrg] [--slots=0,1,2]
  python tools/ceiling_play.py report RESULTS.jsonl ...

GODOT: how to start Godot (a command that takes "--script ..."; default: the GODOT variable, or godot on the PATH, headless).
CEILING_RUN="bash path/to/wrapper.sh 900" replaces it. Every match's seed comes from its number: training uses seeds under
1,000,000, scoring 2,000,000 and up, so nothing is scored on a match it was trained on. Four processes at most.
"""
import json, os, shlex, shutil, subprocess, sys, time
import numpy as np

F, H1, H2, M, B = 112, 96, 64, 15, 15
ROW = F + 8
GAMMA, LAM = 0.985, 0.95
PROCS = 4
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def godot(args):
    run = os.environ.get("CEILING_RUN")
    cmd = shlex.split(run) if run else [os.environ.get("GODOT", "godot"), "--headless", "--path", "."]
    return subprocess.Popen(cmd + ["--script", "res://tools/ceiling_play.gd", "--"] + args, cwd=HERE,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")


def play(jobs, d, name, roll=False):
    """Plays the matches in PROCS processes; returns (results, rollout rows by player)."""
    ps, out, rolls = [], [], []
    for k in range(PROCS):
        part = jobs[k::PROCS]
        if not part:
            continue
        jf, rf, bf = (os.path.join(d, f"{name}_{k}.{x}") for x in ("json", "jsonl", "bin"))
        json.dump(part, open(jf, "w"))
        for f in (rf, bf):
            if os.path.exists(f):
                os.remove(f)
        ps.append((godot([f"--jobs={jf}", f"--out={rf}"] + ([f"--roll={bf}"] if roll else [])), rf, bf))
    for p, rf, bf in ps:
        txt = p.communicate()[0]
        if "SCRIPT ERROR" in txt or "DONE" not in txt:
            print(txt[:900], flush=True)
        if os.path.exists(rf):
            out += [json.loads(l) for l in open(rf) if l.strip().endswith("}")]
        if roll and os.path.exists(bf):
            a = np.fromfile(bf, np.float32)
            rolls.append(a[:len(a) // ROW * ROW].reshape(-1, ROW))
    return out, rolls


# --- networks ---
def init(nin, sizes, rng, last=0.01):
    w = []
    dims = [nin] + sizes
    for i in range(len(sizes)):
        s = np.sqrt(2.0 / dims[i]) if i < len(sizes) - 1 else last / np.sqrt(dims[i])
        w.append([rng.normal(0, s, (dims[i], dims[i + 1])).astype(np.float32), np.zeros(dims[i + 1], np.float32)])
    return w


def forward(w, x):
    acts = [x]
    for i, (a, b) in enumerate(w):
        x = x @ a + b
        if i < len(w) - 1:
            x = np.maximum(x, 0)
        acts.append(x)
    return acts


def backward(w, acts, g):
    out = []
    for i in range(len(w) - 1, -1, -1):
        if i < len(w) - 1:
            g = g * (acts[i + 1] > 0)
        out.append([acts[i].T @ g, g.sum(0)])
        g = g @ w[i][0].T
    return out[::-1]


class Adam:
    def __init__(self, w):
        self.m = [[np.zeros_like(p) for p in l] for l in w]
        self.v = [[np.zeros_like(p) for p in l] for l in w]
        self.t = 0

    def step(self, w, g, lr, clip=0.5):
        self.t += 1
        n = np.sqrt(sum(float((p * p).sum()) for l in g for p in l))
        k = min(1.0, clip / (n + 1e-8))
        for i in range(len(w)):
            for j in range(2):
                q = g[i][j] * k
                self.m[i][j] = 0.9 * self.m[i][j] + 0.1 * q
                self.v[i][j] = 0.999 * self.v[i][j] + 0.001 * q * q
                w[i][j] -= lr * (self.m[i][j] / (1 - 0.9 ** self.t)) / (np.sqrt(self.v[i][j] / (1 - 0.999 ** self.t)) + 1e-7)


def save_net(path, w, mean, inv):
    with open(path + ".tmp", "wb") as f:
        np.array([F, H1, H2, M, B], np.int32).tofile(f)
        mean.astype(np.float32).tofile(f)
        inv.astype(np.float32).tofile(f)
        for a, b in w:
            np.concatenate([a.T, b[:, None]], 1).astype(np.float32).tofile(f)
    shutil.move(path + ".tmp", path)


def load_net(path):
    raw = open(path, "rb").read()
    h = np.frombuffer(raw[:20], np.int32)
    v = np.frombuffer(raw[20:], np.float32)
    mean, inv, at, w = v[:F].copy(), v[F:2 * F].copy(), 2 * F, []
    for i, o in ((h[0], h[1]), (h[1], h[2]), (h[2], h[3] + h[4])):
        q = v[at:at + o * (i + 1)].reshape(o, i + 1)
        at += o * (i + 1)
        w.append([q[:, :-1].T.copy(), q[:, -1].copy()])
    return w, mean, inv


def head(z, mask, act):
    """Masked softmax: log-probability of `act`, the entropy and the probabilities."""
    z = np.where(mask, z, -1e9)
    z = z - z.max(1, keepdims=True)
    p = np.exp(z)
    p /= p.sum(1, keepdims=True)
    lp = np.log(np.maximum(p, 1e-12))
    return lp[np.arange(len(act)), np.maximum(act, 0)], -(p * lp * mask).sum(1), p, lp


def bits(v, n):
    return (v.astype(np.int64)[:, None] >> np.arange(n)) & 1 == 1


def train(o):
    d = o["dir"]
    os.makedirs(d, exist_ok=True)
    rng = np.random.default_rng(int(o.get("seed", 1)))
    human = "human" in o
    hours = float(o.get("hours", 1))
    solo = float(o.get("solo", 0.5))
    lines = o.get("lineups", "hrg").split(",")
    per = int(o.get("matches", 16))
    lr0 = float(o.get("lr", 6e-4))
    path = os.path.join(d, "net.bin")
    val = init(F, [128, 64, 1], rng, 0.1)
    if "from" in o:
        pol, mean, inv = load_net(o["from"])
        vf = o["from"].replace(".bin", "_val.npz")
        if os.path.exists(vf):
            z = np.load(vf)
            val = [[z[f"a{i}"], z[f"b{i}"]] for i in range(3)]
    else:
        pol = init(F, [H1, H2, M + B], rng)
        pol[2][1][0] = 3.4                       # starts as the bot about 70% of the time ...
        pol[2][1][M] = 4.0                       # ... and tries everything else now and then
        pol[2][1][M + 3:M + 8] = -0.8
        pol[2][1][M + 8:M + 10] = -0.3
        mean = inv = None
        save_net(path, pol, np.zeros(F), np.ones(F))
    if mean is not None:
        save_net(path, pol, mean, inv)
    ao, av = Adam(pol), Adam(val)
    t0, it, seed = time.time(), 0, int(o.get("seed0", 1000))
    log = open(os.path.join(d, "log.txt"), "a")
    while time.time() - t0 < hours * 3600:
        t1 = time.time()
        jobs = []
        for k in range(per):
            line = lines[k % len(lines)]
            alone = (k + 0.5) / per < solo
            jobs.append(dict(seed=seed, team=seed % 2, slots=[(it + k) % 3] if alone else [0, 1, 2], mine=line, theirs=line,
                             kind="net", net=path, human=human, tag="solo" if alone else "trio"))
            seed += 1
        rng.shuffle(jobs)
        res, rolls = play(jobs, d, "roll", True)
        data = np.concatenate(rolls)
        x0, mm, bm = data[:, :F], bits(data[:, F], M), bits(data[:, F + 1], B)
        am, ab = data[:, F + 2].astype(int), data[:, F + 3].astype(int)
        lpm, lpb, rew, done = data[:, F + 4], data[:, F + 5], data[:, F + 6], data[:, F + 7]
        if mean is None:
            mean, sd = x0.mean(0), x0.std(0)
            inv = np.where(sd > 1e-3, 1 / np.maximum(sd, 0.1), 0.0).astype(np.float32)
        x = np.clip((x0 - mean) * inv, -5, 5).astype(np.float32)
        v = forward(val, x)[-1][:, 0]
        adv = np.zeros(len(x), np.float32)
        last = 0.0
        for i in range(len(x) - 1, -1, -1):
            nv = 0.0 if done[i] or i == len(x) - 1 else v[i + 1]
            last = rew[i] + GAMMA * nv - v[i] + (0.0 if done[i] else GAMMA * LAM * last)
            adv[i] = last
        ret = adv + v
        ev = 1 - np.var(ret - v) / (np.var(ret) + 1e-9)
        a = (adv - adv.mean()) / (adv.std() + 1e-6)
        lr = lr0 * (1 - 0.7 * (time.time() - t0) / (hours * 3600))
        kls, ents = [], []
        warm = it < 2 and "from" not in o         # the first rounds teach only the value network
        for ep in range(8 if warm else 4):
            for ix in np.array_split(rng.permutation(len(x)), max(len(x) // 4096, 1)):
                xb = x[ix]
                n = len(ix)
                acts = forward(val, xb)
                backg = backward(val, acts, ((acts[-1][:, 0] - ret[ix]) / n)[:, None])
                av.step(val, backg, 1e-3, 1.0)
                if warm:
                    continue
                acts = forward(pol, xb)
                z = acts[-1]
                g = np.zeros_like(z)
                for lo, hi, mask, act, lp0 in ((0, M, mm, am, lpm), (M, M + B, bm, ab, lpb)):
                    ac = act[ix]
                    use = (ac >= 0) & (mask[ix].sum(1) > 1)
                    lp, ent, p, lq = head(z[:, lo:hi], mask[ix], ac)
                    ratio = np.exp(np.clip(lp - lp0[ix], -5, 5))
                    ad = a[ix]
                    on = np.where(ad > 0, ratio < 1.2, ratio > 0.8) & use
                    one = np.zeros_like(p)
                    one[np.arange(n), np.maximum(ac, 0)] = 1
                    g[:, lo:hi] -= ((on * ratio * ad)[:, None] * (one - p)) / n
                    # more entropy: d(-sum p log p)/dz = -p (log p + H)
                    g[:, lo:hi] -= float(o.get("ent", 0.004)) * use[:, None] * (-p * (np.where(mask[ix], lq, 0) + ent[:, None])) / n
                    kls.append(float(((lp0[ix] - lp) * use).sum() / max(use.sum(), 1)))
                    ents.append(float((ent * use).sum() / max(use.sum(), 1)))
                ao.step(pol, backward(pol, acts, g), lr)
            if kls and np.mean(kls[-8:]) > 0.03:
                break
        save_net(path, pol, mean, inv)
        np.savez(path.replace(".bin", "_val.npz"), **{f"{n}{i}": val[i][j] for i in range(3) for j, n in enumerate("ab")})
        if it % 10 == 0:
            shutil.copy(path, os.path.join(d, f"net_{it:03d}.bin"))
        gd = {t: [r["gf"] - r["ga"] for r in res if r["tag"] == t] for t in ("solo", "trio")}
        bot_m = np.mean([r["hist_m"][0] / max(sum(r["hist_m"]), 1) for r in res])
        bot_b = np.mean([r["hist_b"][0] / max(sum(r["hist_b"]), 1) for r in res])
        line = (f"{it:3d} {time.strftime('%H:%M')} {time.time() - t1:4.0f}s n={len(x)} solo {np.mean(gd['solo'] or [0]):+.2f} trio "
                f"{np.mean(gd['trio'] or [0]):+.2f} gf {np.mean([r['gf'] for r in res]):.1f} ev {ev:.2f} kl {np.mean(kls or [0]):.3f} "
                f"ent {np.mean(ents[::2] or [0]):.2f}/{np.mean(ents[1::2] or [0]):.2f} as the bot {bot_m:.2f}/{bot_b:.2f}")
        print(line, flush=True)
        print(line, file=log, flush=True)
        it += 1


# --- scoring ---
def boot(v, n=2000, seed=0):
    v = np.asarray(v, float)
    if len(v) == 0:
        return (0, 0, 0)
    b = np.random.default_rng(seed).choice(v, (n, len(v))).mean(1)
    return v.mean(), np.percentile(b, 2.5), np.percentile(b, 97.5)


def wins(rs):
    return [1.0 if r["gf"] > r["ga"] else (0.5 if r["gf"] == r["ga"] else 0.0) for r in rs]


def report(rs):
    """One block a tag: win share, goal difference, and what the player did a match."""
    tags = list(dict.fromkeys(r["tag"] for r in rs))
    for t in tags:
        q = [r for r in rs if r["tag"] == t]
        w, g = boot(wins(q)), boot([r["gf"] - r["ga"] for r in q])
        n = len(q)
        c = lambda k: sum(r["c"].get(k, 0) for r in q) / n
        sh = [s for r in q for s in r["shots"]]
        sp = [x for r in q for x in r["spans"]]
        ty = {k: sum(s["type"] == k for s in sh) for k in ("snap", "wrist", "slap", "one_timer", "wrap")}
        play_s = sum(r["play"] for r in q)
        th = np.sum([r["third"] for r in q], 0) / play_s
        po = np.sum([r["poss"] for r in q], 0)
        ps = c("pass_ok") + c("pass_lost")
        print(f"{t:34s} n={n:3d} win {100 * w[0]:3.0f}% [{100 * w[1]:.0f},{100 * w[2]:.0f}] diff {g[0]:+.2f} [{g[1]:+.2f},{g[2]:+.2f}] "
              f"for {np.mean([r['gf'] for r in q]):.1f} against {np.mean([r['ga'] for r in q]):.1f}")
        print(f"    own goals {c('goals'):.2f} assists {c('assists'):.2f} shots {len(sh) / n:.1f} on target "
              f"{100 * np.mean([s['on'] for s in sh] or [0]):.0f}% scored {100 * np.mean([s['goal'] for s in sh] or [0]):.0f}% from "
              f"{np.median([s['d'] for s in sh] or [0]):.1f} m; " + ", ".join(
                  f"{k} {v / n:.1f} ({100 * np.mean([s['goal'] for s in sh if s['type'] == k]):.0f}%)" for k, v in ty.items() if v))
        print(f"    held: {len(sp) / n:.1f} times, median {np.median(sp or [0]):.2f} s, mean {np.mean(sp or [0]):.2f}; passes {c('pass'):.1f} "
              f"({100 * c('pass_lost') / max(ps, 1e-9):.0f}% lost); body checks {c('body'):.1f} (landed {c('hit'):.1f}) stick {c('stick'):.1f} deke "
              f"{c('deke'):.1f} dangle {c('dangle'):.1f} Y {c('y'):.1f} kneel {c('kneel'):.1f} steals {c('steals'):.1f} kills {c('kills'):.1f} "
              f"floored {c('floored'):.1f} draws {c('draw'):.1f}-{c('draw_lost'):.1f}")
        print(f"    where: own end {100 * th[0]:.0f}% middle {100 * th[1]:.0f}% their end {100 * th[2]:.0f}%, within 6 m of their net "
              f"{100 * sum(r['near_net'] for r in q) / play_s:.0f}%; team has the puck {100 * po[0] / po.sum():.0f}% of held time")


def evaluate(o):
    d = o["dir"]
    os.makedirs(d, exist_ok=True)
    n = int(o.get("n", 60))
    slots = [[int(c) for c in s] for s in o.get("slots", "0,1,2").split(",")]
    mine, theirs = o.get("mine", "hrg"), o.get("theirs", o.get("mine", "hrg"))
    net = os.path.abspath(o["net"]) if "net" in o else ""
    arms = {"perfect": dict(kind="net"), "human": dict(kind="net", human=True), "hands": dict(kind="hands"),
            "hands_human": dict(kind="hands", human=True), "bot": dict(kind="bot")}
    if "armfile" in o:                     # more arms: {"name": {job fields}}
        arms.update(json.load(open(o["armfile"])))
    jobs = []
    for k in range(n):                     # every arm plays the same matches, all arms growing together
        for a in o.get("arms", "perfect").split(","):
            for s in slots:
                jobs.append(dict(dict(seed=2000000 + int(o.get("seed0", 0)) + k, team=k % 2, slots=s, mine=mine, theirs=theirs, net=net,
                                      tag=f"{a} {mine} slot {''.join(map(str, s))}"), **arms[a]))
    res, _ = play(jobs, d, o.get("name", "eval"))
    with open(os.path.join(d, o.get("name", "eval") + "_all.jsonl"), "a") as f:
        for r in res:
            f.write(json.dumps(r) + "\n")
    report(res)


if __name__ == "__main__":
    opt = {}
    for a in sys.argv[2:]:
        if a.startswith("--"):
            k, _, v = a[2:].partition("=")
            opt[k] = v
    if sys.argv[1] == "train":
        train(opt)
    elif sys.argv[1] == "eval":
        evaluate(opt)
    else:
        report([json.loads(l) for f in sys.argv[2:] for l in open(f)])
