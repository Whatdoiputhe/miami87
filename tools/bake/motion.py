"""Fits recorded human movement to our skeleton and writes assets/people/motion.bin.

Run:  python3 tools/bake/motion.py <cmu-mocap folder> assets/people/motion.bin
The recordings are the CMU Graphics Lab motion capture database (mocap.cs.cmu.edu), free for any use,
in Bruce Hahne's BVH conversion. Only the pieces named in CLIPS are used.

File: u32 clip count, then per clip: u8 name length, name, u16 frames, f32 fps, f32 stride (0 = not a gait), and per frame
hips f32x3, 17 bone rotations i16x4 (x y z w, whole-body space), left and right ankle f32x3.
People face -Z, as in people.py.
"""
import struct, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))

NAMES = ["Hips", "LowerBack", "Spine1", "Neck1", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
         "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]
LEG, HIP_DROP, ANKLE = .8353, .03, .085


def rot(axis, a):
    c, s = np.cos(a), np.sin(a); m = np.zeros(a.shape + (3, 3)); i, j, k = axis, (axis + 1) % 3, (axis + 2) % 3
    m[..., i, i] = 1; m[..., j, j] = c; m[..., k, k] = c; m[..., k, j] = s; m[..., j, k] = -s
    return m


def read(path):
    """Joint positions and rotations in the world, every frame. Frame 0 is the T-pose."""
    text, data = Path(path).read_text(errors="replace").split("MOTION")
    names, parent, offset, stack, chans, end = [], [], [], [], [], False
    for l in text.splitlines():
        w = l.split()
        if not w: continue
        if w[0] in ("ROOT", "JOINT"): parent.append(stack[-1] if stack else -1); names.append(w[1]); stack.append(len(names) - 1)
        elif w[0] == "End": stack.append(-2)
        elif w[0] == "OFFSET" and stack[-1] >= 0: offset.append([float(x) for x in w[1:4]])
        elif w[0] == "CHANNELS": chans.append(int(w[1]))
        elif w[0] == "}": stack.pop()
    v = np.array(" ".join(data.splitlines()[3:]).split(), float).reshape(-1, sum(chans))
    P, R, c = np.zeros((len(v), len(names), 3)), np.zeros((len(v), len(names), 3, 3)), 0
    for i, p in enumerate(parent):
        if chans[i] == 6: P[:, i] = v[:, c:c + 3]; c += 3
        a = np.radians(v[:, c:c + 3]); c += 3
        r = rot(2, a[:, 0]) @ rot(1, a[:, 1]) @ rot(0, a[:, 2])
        R[:, i] = r if p < 0 else R[:, p] @ r
        if p >= 0: P[:, i] = P[:, p] + np.einsum("nij,j->ni", R[:, p], np.array(offset[i]))
    return names, P, R


def arc(a, b):
    """Smallest rotation taking direction a to b."""
    a, b = (x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-9) for x in (a, b)); v = np.cross(a, b); c = (a * b).sum(-1)
    k = np.zeros(v.shape + (3,)); k[..., 0, 1] = -v[..., 2]; k[..., 0, 2] = v[..., 1]; k[..., 1, 0] = v[..., 2]; k[..., 1, 2] = -v[..., 0]; k[..., 2, 0] = -v[..., 1]; k[..., 2, 1] = v[..., 0]
    return np.eye(3) + k + k @ k / np.maximum(1 + c, 1e-3)[..., None, None]


def smooth(x, n):
    if n < 2: return x
    k = np.hanning(n + 2)[1:-1]; k /= k.sum(); y = np.pad(x, [(n // 2, n - 1 - n // 2)] + [(0, 0)] * (x.ndim - 1), "edge")
    return np.apply_along_axis(lambda c: np.convolve(c, k, "valid"), 0, y)


def fit(path, a=0.0, b=1e9):
    """The recording between a and b seconds: hips, rotations (matrices) and ankles in our space and size, at 120 a second."""
    names, P, R = read(path); ix = [names.index(n) for n in NAMES]
    T, P, R = R[0][ix], P[1:], R[1:]; f0, f1 = int(a * 120), int(min(b * 120, len(P))); P, R = P[f0:f1][:, ix], R[f0:f1][:, ix]
    turn = np.diag([-1.0, 1.0, -1.0]); P = P @ turn
    size = LEG / np.median(np.linalg.norm(P[:, 12] - P[:, 11], axis=1) + np.linalg.norm(P[:, 13] - P[:, 12], axis=1)); P = P * size
    G = turn @ R @ np.swapaxes(T, -1, -2) @ turn
    for i in (5, 8, 11, 14):  # limbs point exactly where the performer's did
        rest = np.array([-1.0, 0, 0]) if i == 5 else np.array([1.0, 0, 0]) if i == 8 else np.array([0, -1.0, 0])
        for j in (i, i + 1): G[:, j] = arc(G[:, j] @ rest, P[:, j + 1] - P[:, j]) @ G[:, j]
    for i, s in ((5, -1), (8, 1)):  # ours are sculpted 45 degrees down
        for j in range(3): G[:, i + j] = G[:, i + j] @ rot(2, np.array(s * np.pi / 4))
    hips = (P[:, 11] + P[:, 14]) / 2 + G[:, 0] @ np.array([0, HIP_DROP, 0]); feet = P[:, [13, 16]].copy()
    return hips, G, feet, P


def spin(yaw, hips, G, feet):
    r = rot(1, np.array(yaw)); return hips @ r.T, r @ G, feet @ r.T


def facing(G): x = G[:, 0] @ np.array([0, 0, -1.0]); return np.arctan2(-x[:, 0], -x[:, 2])


# name: (recording, from, to, kind)
CLIPS = {
    "stand_wait": ("40_10", 21.5, 34, "stand"), "stand_hip": ("40_11", 27.5, 36, "stand"), "stand_shift": ("40_10", 37, 50, "stand"),
    "stand_easy": ("111_28", 0, 15.5, "stand"), "stand_sway": ("113_21", .3, 11, "stand"), "stand_plain": ("77_02", .2, 7.7, "stand"),
    "stand_rest": ("82_08", .2, 8.6, "stand"), "stand_scared": ("79_73", 1.5, 7.2, "stand"),
    "talk_a": ("18_08", .8, 16.8, "stand"), "talk_b": ("19_08", .8, 16.8, "stand"),
    "argue_a": ("18_10", .3, 14.6, "stand"), "argue_b": ("19_10", .3, 14.6, "stand"), "laugh": ("80_44", .5, 7.0, "stand"), "cry": ("80_45", 1.4, 12.4, "stand"),
    "cry_low": ("79_72", 1.0, 7.0, "stand"), "yawn": ("113_23", .3, 7.4, "stand"), "sweep": ("13_23", 2.0, 21.0, "stand"), "mop": ("14_13", 2.0, 26.0, "stand"),
    "wipe": ("13_20", 11.0, 18.0, "stand"), "sit_head": ("22_03", .2, 6.2, "sit"), "walk_drunk": ("91_09", 0, 99, "gait"), "walk_sad": ("91_13", 0, 99, "gait"), "walk_carry": ("111_36", 0, 99, "gait"),
    "sit_knees": ("18_12", 3.6, 9.6, "sit"), "sit_lean": ("14_31", 3.2, 6.6, "sit"), "sit_chin": ("13_05", 18.2, 23, "sit"),
    "sit_ankle": ("13_05", 30.8, 36, "sit"), "sit_slouch": ("114_05", 1, 11.5, "sit"), "sit_plain": ("13_04", 32.5, 39, "sit"),
    "sit_perch": ("22_03", 0, 6.2, "sit"), "sit_talk": ("86_15", 18, 36, "sit"),
    "lie_back": ("111_12", 12.2, 13.4, "lie"), "lie_knees": ("114_11", 8.2, 9.8, "lie"),
    "walk_a": ("07_01", 0, 99, "gait"), "walk_b": ("08_01", 0, 99, "gait"), "walk_c": ("91_29", 0, 99, "gait"), "walk_d": ("104_19", 0, 99, "gait"),
    "walk_e": ("91_22", 0, 99, "gait"), "walk_proud": ("91_33", 0, 99, "gait"), "walk_brisk": ("07_12", 0, 99, "gait"), "walk_shy": ("91_20", 0, 99, "gait"),
    "walk_low": ("91_14", 0, 99, "gait"), "walk_old": ("91_21", 0, 99, "gait"), "walk_limp": ("91_24", 0, 99, "gait"),
    "walk_scared": ("91_32", 0, 99, "gait"), "run_a": ("09_01", 0, 99, "gait"), "run_b": ("09_05", 0, 99, "gait"),
}


def quat(m):
    """Matrices to x y z w, without sign jumps along the first axis."""
    k = np.zeros(m.shape[:-2] + (4, 4)); a, b, c = m[..., 0, 0], m[..., 1, 1], m[..., 2, 2]
    k[..., 0, 0] = a - b - c; k[..., 1, 1] = b - a - c; k[..., 2, 2] = c - a - b; k[..., 3, 3] = a + b + c
    for i, j, x in ((0, 1, m[..., 1, 0] + m[..., 0, 1]), (0, 2, m[..., 2, 0] + m[..., 0, 2]), (1, 2, m[..., 2, 1] + m[..., 1, 2]),
                    (0, 3, m[..., 2, 1] - m[..., 1, 2]), (1, 3, m[..., 0, 2] - m[..., 2, 0]), (2, 3, m[..., 1, 0] - m[..., 0, 1])): k[..., i, j] = k[..., j, i] = x
    q = np.linalg.eigh(k)[1][..., -1]
    for t in range(1, len(q)): q[t] *= np.where((q[t] * q[t - 1]).sum(-1, keepdims=True) < 0, -1, 1)
    return q


def blend(a, b, t):
    """a to b by t (per frame); works for positions and for rotations as x y z w."""
    t = np.reshape(t, (-1,) + (1,) * (a.ndim - 1))
    if a.shape[-1] == 4: b = b * np.where((a * b).sum(-1, keepdims=True) < 0, -1, 1); q = a * (1 - t) + b * t; return q / np.linalg.norm(q, axis=-1, keepdims=True)
    return a * (1 - t) + b * t


def turned(q, v):
    u, w = q[..., :3], q[..., 3:]; return v + 2 * np.cross(u, np.cross(u, v) + w * v)


def ground(hips, q, feet, lock):
    """Feet on the floor: the shoe never dips under it, and a foot that is down lies flat."""
    for i, b in ((0, 13), (1, 16)):
        f = q[:, b]; yaw = np.zeros_like(f); yaw[:, 1], yaw[:, 3] = f[:, 1], f[:, 3]; yaw /= np.linalg.norm(yaw, axis=1, keepdims=True)
        low = np.clip(1 - (feet[:, i, 1] - ANKLE - .015) / .05, 0, 1); tip = 2 * np.arccos(np.clip(np.abs((f * yaw).sum(1)), 0, 1))
        q[:, b] = f = blend(f, yaw, low * np.clip(1 - (tip - .12) / .30, 0, 1))
        need = np.max([-turned(f, np.tile(p, (len(f), 1)))[:, 1] for p in ([0, -.080, -.135], [0, -.080, .055])], 0) + .004
        feet[:, i, 1] = np.where(lock * low > .5, np.minimum(np.maximum(feet[:, i, 1], need), need + .01), np.maximum(feet[:, i, 1], need))
    s = [turned(q[:, 0], np.tile([x, -HIP_DROP, 0], (len(q), 1))) for x in (-.092, .092)]; drop = np.zeros(len(q))
    for i in (0, 1):  # a leg cannot be longer than it is
        d = hips + s[i] - feet[:, i]; flat = (d[:, [0, 2]] ** 2).sum(1); drop = np.maximum(drop, d[:, 1] - np.sqrt(np.maximum((LEG * .998) ** 2 - flat, .01)))
    hips[:, 1] -= smooth(drop, 9)
    return hips, q, feet


def level_head(q, chin=.05):
    """The recorded head marker sits at a different angle on every performer: take out the constant part, keep the movement."""
    d = turned(q[:, 4], np.tile([0, 0, -1.0], (len(q), 1))); up = np.median(np.arctan2(d[:, 1], np.hypot(d[:, 0], d[:, 2])))
    for b, k in ((4, 1.0), (3, .4)):
        r = rot(0, np.array(-(up + chin) * k)); m = quat(np.repeat(r[None], len(q), 0)); a, c = q[:, b].copy(), m
        q[:, b] = np.concatenate([a[:, 3:] * c[:, :3] + c[:, 3:] * a[:, :3] + np.cross(a[:, :3], c[:, :3]), a[:, 3:] * c[:, 3:] - (a[:, :3] * c[:, :3]).sum(1, keepdims=True)], 1)
    return q


def pose_clip(path, a, b, kind):
    hips, G, feet, P = fit(path, a, b); yaw = facing(G if kind != "lie" else G)
    if kind == "lie":  # stored upright: the game tips the whole body over
        up = P[:, 3] - P[:, 0]; yaw = np.arctan2(up[:, 0], up[:, 2])  # head towards +Z once turned
    m = np.arctan2(np.sin(yaw).mean(), np.cos(yaw).mean()); hips, G, feet = spin(-m, hips, G, feet)
    floor = np.percentile(feet[..., 1], 4) - ANKLE; mid = np.median(hips, 0) * [1, 0, 1]; hips = hips - mid - [0, floor, 0]; feet = feet - mid[None, None] - [0, floor, 0]
    if kind == "lie":
        back = np.median(hips[:, 1]); r = rot(0, np.array(-np.pi / 2)); c = np.array([0, back, 0])
        hips, feet, G = (hips - c) @ r.T + [0, .95, 0], (feet - c) @ r.T + [0, .95, 0], r @ G
    q = quat(G); hips, q = smooth(hips, 13), smooth(q.reshape(len(q), -1), 13).reshape(q.shape); feet = smooth(feet, 9); q /= np.linalg.norm(q, axis=-1, keepdims=True)
    hips, q, feet = hips[::6], q[::6], feet[::6]; n = len(q); f = min(16, n // 3); n -= f; t = np.linspace(0, 1, f + 1)[1:]; t = t * t * (3 - 2 * t)
    out = [np.concatenate([blend(x[n:n + f], x[:f], t), x[f:n]]) for x in (hips, q, feet)]
    if kind == "sit":  # our seats are one height; a foot resting on the other leg comes up with it
        up = .52 - np.median(out[0][:, 1]); t = np.clip((out[2][..., 1] - ANKLE - .05) / .10, 0, 1); out[0][:, 1] += up; out[2][..., 1] += up * t * t * (3 - 2 * t)
    if kind != "lie": level_head(out[1], .22 if path.stem in ("13_05", "22_03") else .07); out = list(ground(*out, 1.0))
    return 20.0, 0.0, *out


def gait_clip(path, a, b, kind):
    hips, G, feet, _ = fit(path, a, b); best = None; soft = path.stem in ("91_09", "77_19", "91_16", "91_24", "104_13", "91_32", "91_18"); v = smooth(np.gradient(hips, axis=0) * 120, 61)[:, [0, 2]]; sp = np.linalg.norm(v, axis=1)
    way = np.unwrap(np.arctan2(-v[:, 0], -v[:, 1])); fwd = np.stack([-np.sin(way), -np.cos(way)], 1); reach = smooth(((feet[:, 0] - hips)[:, [0, 2]] * fwd).sum(1), 9)
    top = [i for i in range(20, len(reach) - 20) if reach[i] == reach[i - 20:i + 21].max() and reach[i] > .08]
    q = quat(G)
    for s, e in zip(top, top[1:]):
        if not 60 <= e - s <= (330 if soft else 220) or np.linalg.norm((hips[e] - hips[s])[[0, 2]]) < .5: continue
        w = way[e] - way[s]; gap = np.degrees(2 * np.arccos(np.clip(np.abs((q[s] * q[e]).sum(-1)), 0, 1))).mean()
        cost = gap + abs(w) * 40 + np.ptp(way[s:e]) * 15 + 10 * np.ptp(sp[s:e]) / sp[s:e].mean()
        if best is None or cost < best[0]: best = (cost, s, e)
    if best is None:  # too short to hold two left steps: any stretch that ends as it began will do
        for s in range(4, len(q) - 74, 3):
            for e in range(s + 70, min(s + 112, len(q) - 4), 3):
                gap = np.degrees(2 * np.arccos(np.clip(np.abs((q[s] * q[e]).sum(-1)), 0, 1))).mean() + 60 * abs(reach[s] - reach[e])
                if best is None or gap < best[0]: best = (gap, s, e)
    cost, s, e = best; go = hips[e] - hips[s]; yaw = np.arctan2(-go[0], -go[2]); hips, G, feet = spin(-yaw, hips, G, feet); q = quat(G); n = 40
    at = np.linspace(s, e, n + 1); pick = lambda x: np.stack([np.interp(at, np.arange(len(x)), c) for c in x.reshape(len(x), -1).T], 1).reshape((n + 1,) + x.shape[1:])
    hips, feet, q = pick(hips), pick(feet), pick(smooth(q.reshape(len(q), -1), 7).reshape(q.shape)); q /= np.linalg.norm(q, axis=-1, keepdims=True)
    stride = float(hips[0, 2] - hips[-1, 2]); run = np.linspace(0, 1, n + 1); belt = np.stack([hips[0, 0] + (hips[-1, 0] - hips[0, 0]) * run, 0 * run, hips[0, 2] - stride * run], 1)
    hips, feet = hips - belt, feet - belt[:, None]; floor = np.percentile(feet[..., 1], 8) - ANKLE; hips[:, 1] -= floor; feet[..., 1] -= floor
    ease = np.linspace(0, 1, n + 1)
    hips, feet = (x + (x[0] - x[-1]) * ease.reshape((-1,) + (1,) * (x.ndim - 1)) for x in (hips, feet)); q = blend(q, np.where((q[-1] * q[0]).sum(-1, keepdims=True) < 0, -1, 1) * q[0] + (q - q[-1]), ease)
    k = -int(np.argmax(feet[:n, 0, 2] * -1)); hips, feet, q = (np.roll(x[:n], k, 0) for x in (hips, feet, q)); hips = hips - hips.mean(0) * [1, 0, 1]; feet = feet - [0, 0, feet[..., 2].mean()]; duty = []
    for i in (0, 1):  # while a foot is down it moves back exactly as fast as the ground does
        h = feet[:, i, 1]; dz = np.roll(feet[:, i, 2], -1) - feet[:, i, 2]; down = (h < h.min() + .075) & (dz > .35 * stride / n); k = (np.arange(n) + n // 2 * i) % n; z = feet[k, i, 2]
        d = down[k]; j0 = int(np.argmax(d)); j1 = j0
        while j1 + 1 < n and (d[j1 + 1] or (j1 + 2 < n and d[j1 + 2])): j1 += 1
        want = z[j0] + stride * np.arange(j1 - j0 + 1) / n; want += (z[j0:j1 + 1] - want).mean(); fix = np.zeros(n); fix[j0:j1 + 1] = want - z[j0:j1 + 1]; m = n - (j1 - j0 + 1)
        for u in range(m): p = (j1 + 1 + u) % n; fix[p] = fix[j1] + (fix[j0] - fix[j1]) * (u + 1) / (m + 1)
        up = np.zeros(n); up[(j1 + 1 + np.arange(m)) % n] = .024 * np.sin(np.pi * (np.arange(m) + 1) / (m + 1)) ** .6; feet[k, i, 1] += up  # and clears it while it swings
        feet[k, i, 2] = z + fix; x = feet[k, i, 0]; x[j0:j1 + 1] = x[j0:j1 + 1] * .3 + x[j0:j1 + 1].mean() * .7; feet[k, i, 0] = x; duty.append((j1 - j0 + 1) / n)
    level_head(q, .30 if path.stem in ("91_14", "91_21") else .16 if path.stem in ("91_20", "91_24") else .05); hips, q, feet = ground(hips, q, feet, 0.0)
    print("   cost %.1f  speed %.2f  stride %.2f  down %.2f %.2f" % (cost, stride * 120 / (e - s), stride, *duty))
    return n * 120.0 / (e - s), stride, hips, q, feet


if __name__ == "__main__":
    src, out = Path(sys.argv[1]) / "data", open(sys.argv[2], "wb"); out.write(struct.pack("<I", len(CLIPS)))
    for name, (rec, a, b, kind) in CLIPS.items():
        path = src / ("%03d" % int(rec.split("_")[0])) / (rec + ".bvh"); fps, stride, h, q, f = (gait_clip if kind == "gait" else pose_clip)(path, a, b, kind)
        print("%-13s %4d frames  hips %.2f  feet %s" % (name, len(q), np.median(h[:, 1]), np.round(np.median(f, 0), 2).tolist()))
        out.write(struct.pack("<B", len(name)) + name.encode() + struct.pack("<Hff", len(q), fps, stride))
        row = np.zeros(len(q), [("h", "<f4", 3), ("q", "<i2", (17, 4)), ("f", "<f4", (2, 3))]); row["h"], row["q"], row["f"] = h, np.round(q * 32767), f; out.write(row.tobytes())
