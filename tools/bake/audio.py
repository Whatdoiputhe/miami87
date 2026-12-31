"""Synthesizes every sound in the game. Nothing is sampled. Run: python3 tools/bake/audio.py assets/audio"""
import subprocess, sys
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 32000
R = np.random.default_rng(87)
t_ = lambda d: np.arange(int(SR * d)) / SR
white = lambda d: R.normal(size=int(SR * d))
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, min(hi, SR / 2 - 100)], "band", fs=SR, output="sos"), x)
def lp(x, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def env(d, a, k): t = t_(d); return np.minimum(t / max(a, 1e-4), 1) * np.exp(-t * k)
def loop(x, fade=.5):
    n = int(SR * fade); w = np.linspace(0, 1, n) ** .5
    y = x[:-n].copy(); y[:n] = y[:n] * w + x[-n:] * w[::-1]; return y
def wander(d, lo, hi, rate):
    k = R.random(int(d * rate) + 3); return lo + (hi - lo) * np.interp(t_(d) * rate, np.arange(len(k)), k)
def room(x, d=.6, wet=.25, tone=2500):
    ir = lp(white(d) * np.exp(-t_(d) * 6 / d), tone); ir /= np.sqrt((ir ** 2).sum())
    y = fftconvolve(x, ir); y[:len(x)] += x / wet; return y * wet
def mix(d, *items):
    y = np.zeros(int(SR * d))
    for at, x in items:
        i = int(at * SR); x = x[:max(0, len(y) - i)]; y[i:i + len(x)] += x
    return y
OUT = {}
def put(name, x, peak=.8): OUT[name] = np.asarray(x) / max(1e-9, np.abs(x).max()) * peak

LOOPS = ("amb_", "hum_", "tyres", "engine", "siren", "bus_idle")
def finish(name, x):
    """Loops: fold the tail over the head so there is no seam. Everything else ends in silence."""
    x = np.array(x, dtype=np.float64)
    if name.startswith(LOOPS):
        c = int(SR * .15); f = np.sin(np.linspace(0, np.pi / 2, c)); y = x[:-c].copy(); y[:c] = x[:c] * f + x[-c:] * f[::-1]
        return y
    c = int(SR * (.006 if name.startswith("music_") else .035)); c = min(c, len(x) // 3)
    x[-c:] *= np.linspace(1, 0, c); h = int(SR * .001); x[:h] *= np.linspace(0, 1, h)
    return x

# Footsteps: a heel, then a softer toe, coloured by the surface.
SURF = {"concrete": (180, 2600, 55, .0), "asphalt": (150, 3200, 60, .25), "tile": (260, 5200, 48, .0), "wood": (90, 1100, 30, .0),
        "carpet": (70, 480, 45, .0), "grass": (400, 5200, 28, .8), "sand": (250, 3000, 22, .9), "wet": (300, 6000, 26, .5)}
for s, (lo, hi, k, grit) in SURF.items():
    for i in range(4):
        hit = bp(white(.22), lo, hi) * env(.22, .002, k * R.uniform(.85, 1.2)); toe = bp(white(.2), lo * 1.3, hi) * env(.2, .004, k * 1.3) * .5
        body = np.sin(2 * np.pi * R.uniform(75, 105) * t_(.2)) * env(.2, .003, 40) * (0 if grit > .5 else 1.1 if s == "wood" else .5) * np.abs(hit).max()
        x = mix(.34, (0, hit), (0, body), (.085, toe))
        if grit: x += mix(.34, (0, hp(white(.3) * (R.random(int(SR * .3)) > .8), 900) * env(.3, .02, 16) * grit * np.abs(hit).max()))
        put(f"step_{s}_{i}", x, .5)

# Doors, objects, violence. Impacts stay dull and short.
creak = lambda d, f: np.sin(2 * np.pi * np.cumsum(wander(d, f, f * 1.7, 9)) / SR) * (np.sin(2 * np.pi * np.cumsum(wander(d, 25, 70, 6)) / SR) > .3) * np.hanning(int(SR * d))
put("door_open", room(mix(1.1, (0, bp(white(.05), 800, 5000) * env(.05, .001, 90)), (.10, lp(creak(.8, 330), 1800) * .10), (.02, lp(white(.3), 300) * env(.3, .01, 14)))), .5)
put("door_close", room(mix(.7, (0, lp(white(.4), 260) * env(.4, .002, 16) * 6), (.02, bp(white(.08), 900, 5000) * env(.08, .001, 60)))), .7)
put("door_locked", mix(.5, *[(a, bp(white(.07), 700, 4500) * env(.07, .001, 70)) for a in (0, .11, .19)]), .5)
bell = sum(np.sin(2 * np.pi * f * t_(1.4)) * np.exp(-t_(1.4) * k) * a for f, k, a in ((2093, 4, 1), (3520, 6, .5), (5587, 9, .3)))
put("shop_bell", mix(1.8, (0, bell), (.13, bell * .7)), .35)
put("knock", room(mix(.9, *[(a, lp(white(.12), 700) * env(.12, .001, 45)) for a in (0, .2, .4)])), .8)
put("thud", mix(.5, (0, np.sin(2 * np.pi * 62 * t_(.4)) * env(.4, .003, 14)), (0, lp(white(.3), 420) * env(.3, .002, 22) * 1.5)), .8)
put("hit", mix(.35, (0, lp(white(.25), 900) * env(.25, .001, 32) * 2), (0, np.sin(2 * np.pi * 95 * t_(.2)) * env(.2, .002, 28))), .7)
put("stab", mix(.35, (0, bp(white(.12), 500, 3000) * env(.12, .012, 38)), (.03, lp(white(.2), 500) * env(.2, .004, 26) * 2)), .55)
put("whoosh", bp(white(.35), 300, 1500) * np.hanning(int(SR * .35)) ** 2, .35)
gun = np.tanh(mix(1.6, (0, white(.5) * env(.5, .0004, 30) * 7), (0, np.sin(2 * np.pi * np.cumsum(120 * np.exp(-t_(.5) * 9) + 38) / SR) * env(.5, .001, 9) * 4), (.01, lp(white(1.5), 1400) * env(1.5, .002, 4.2) * 1.8)))
put("gunshot", room(gun, 1.6, .4, 1800), .97)
put("dry_fire", bp(white(.06), 1500, 7000) * env(.06, .001, 90), .4)
put("reload", mix(.9, (0, bp(white(.08), 900, 5000) * env(.08, .001, 60)), (.35, bp(white(.1), 600, 4000) * env(.1, .001, 45)), (.62, bp(white(.07), 1200, 6000) * env(.07, .001, 60))), .5)
put("glass", mix(1.0, *[(R.random() ** 2 * .5, np.sin(2 * np.pi * R.uniform(2500, 9000) * t_(.25)) * env(.25, .001, R.uniform(15, 45))) for _ in range(46)]), .6)
put("scrub", loop(bp(white(1.7), 500, 2600) * (.25 + np.maximum(0, np.sin(2 * np.pi * 2.6 * t_(1.7)))), .2), .35)
put("drag", loop(bp(white(2.6), 160, 1500) * wander(2.6, .3, 1, 5), .3), .4)
put("cloth", bp(white(.5), 700, 5000) * np.hanning(int(SR * .5)) * wander(.5, .2, 1, 18), .3)
put("splash", mix(1.5, (0, bp(white(1.3), 300, 4000) * env(1.3, .02, 5)), (.1, lp(white(1), 500) * env(1, .05, 6) * 2)), .7)
put("paper", hp(white(.6), 1800) * np.hanning(int(SR * .6)) * (wander(.6, 0, 1, 40) ** 2), .3)
put("coin", mix(.8, *[(a, np.sin(2 * np.pi * f * t_(.3)) * env(.3, .001, 18)) for a, f in ((0, 4200), (.07, 5300), (.16, 3900))]), .35)
put("register", mix(1.2, (0, bp(white(.2), 500, 3000) * env(.2, .002, 30)), (.16, np.sin(2 * np.pi * 2637 * t_(.9)) * env(.9, .001, 6)), (.16, np.sin(2 * np.pi * 5274 * t_(.9)) * env(.9, .001, 10) * .4)), .45)
put("eat", mix(1.2, *[(i * .27, bp(white(.12), 400, 2600) * env(.12, .01, 28)) for i in range(4)]), .25)
put("tick", bp(white(.02), 2000, 8000) * env(.02, .0005, 250), .25)
put("shutter", mix(.3, (0, bp(white(.05), 1500, 8000) * env(.05, .001, 80)), (.09, bp(white(.05), 1000, 6000) * env(.05, .001, 70))), .4)
ring = (np.sin(2 * np.pi * 440 * t_(2)) + np.sin(2 * np.pi * 480 * t_(2))) * (np.sin(2 * np.pi * 20 * t_(2)) > 0)
put("phone_ring", room(np.r_[ring, np.zeros(SR * 2)]), .4)
put("phone_dial", np.concatenate([np.r_[(np.sin(2 * np.pi * a * t_(.12)) + np.sin(2 * np.pi * b * t_(.12))), np.zeros(int(SR * .07))] for a, b in ((852, 1477), (697, 1209), (697, 1209))] ), .3)

# Body: breath and heartbeat stand in for on-screen meters.
put("heart", mix(1.0, (0, np.sin(2 * np.pi * 48 * t_(.2)) * env(.2, .012, 22)), (.27, np.sin(2 * np.pi * 42 * t_(.2)) * env(.2, .012, 26) * .7)), .8)
br = lambda d, lo, hi: bp(white(d), lo, hi) * np.hanning(int(SR * d)) ** 1.4
put("breath_calm", mix(3.6, (0, br(1.3, 500, 2200)), (1.7, br(1.5, 350, 1500) * .8)), .16)
put("breath_hard", mix(1.5, (0, br(.6, 600, 3200)), (.68, br(.7, 350, 2000))), .4)

# Ambience beds.
def surf(d):
    x = np.zeros(int(SR * d))
    for a in np.arange(0, d - 1, 5.2):
        w = 7.5; e = np.interp(t_(w), [0, 2.4, 3.1, 7.5], [0, .7, 1, 0]) ** 2
        s = (lp(white(w), 700) * 2 + bp(white(w), 700, 4200) * .7 * np.interp(t_(w), [0, 2.6, 3.4, 7.5], [0, .3, 1, .1])) * e * R.uniform(.6, 1)
        i = int((a + R.uniform(-.8, .8)) % d * SR); idx = (i + np.arange(len(s))) % len(x); x[idx] += s
    return x + lp(white(d), 300) * .25
put("amb_surf", surf(26), .55)
def crickets(d):
    x = np.zeros(int(SR * d))
    for f, rate, amp in ((4300, 2.1, 1), (4750, 1.6, .7), (3650, 2.7, .5), (5400, .9, .4)):
        t = t_(d); rate = round(rate * d) / d
        x += np.sin(2 * np.pi * f * t) * np.maximum(0, np.sin(2 * np.pi * 31 * t)) * (np.sin(2 * np.pi * rate * t + f) > .15) * amp
    return x
put("amb_night", crickets(20) + loop(lp(white(20.5), 220) * 3), .22)
put("amb_city", loop(lp(white(24), 170) * wander(24, 2, 5, .4) + bp(white(24), 200, 700) * wander(24, .05, .5, .5), 2), .45)
rain = bp(white(14), 900, 9000) * .5 + lp(white(14), 500) * .5
for _ in range(2600): i = R.integers(0, len(rain) - 400); rain[i:i + 300] += np.sin(2 * np.pi * R.uniform(900, 3400) * t_(300 / SR)) * np.exp(-t_(300 / SR) * 420) * R.uniform(.5, 3)
put("amb_rain", loop(rain, 1), .5)
put("amb_wind", loop(lp(white(16), 420) * wander(16, .2, 1.4, .7), 2), .4)
th = lp(white(7), 130) * np.interp(t_(7), [0, .3, 1.2, 7], [0, 1, .6, 0]) * wander(7, .3, 1, 5)
put("thunder", th + mix(7, (0, bp(white(.8), 200, 2500) * env(.8, .01, 7) * .25)), .9)
fd = 8; flies = np.zeros(int(SR * fd))
for f, a_, w_ in ((168, 1, .23), (201, .8, .31), (184, .7, .17), (226, .45, .41)):
    pace = np.interp(t_(fd), np.linspace(0, fd, 33), np.append(q_ := R.uniform(.92, 1.10, 32), q_[0])); near = np.interp(t_(fd), np.linspace(0, fd, 49), np.append(v_ := R.uniform(0, 1, 48) ** 2.2, v_[0]))
    ph = 2 * np.pi * np.cumsum(f * pace) / SR; flies += a_ * near * sum(np.sin(ph * k) / k ** .8 for k in range(1, 9))
put("flies", loop(np.concatenate([flies, flies[:int(.5 * SR)]]), .5), .35)
boom = lp(white(2.6), 95) * env(2.6, .004, 2.6) * 3.2 + bp(white(2.6), 90, 700) * env(2.6, .002, 9) * 1.0 + lp(white(2.6), 260) * np.interp(t_(2.6), [0, .15, .4, 2.6], [0, .0, .35, 0]) * .5
put("firework", boom, .9)
crackle = boom * .8 + np.zeros_like(boom)
for _ in range(150):
    i = int(R.uniform(.45, 2.2) * SR); n = int(.012 * SR); crackle[i:i + n] += hp(white(.012), 1800)[:n] * np.exp(-np.arange(n) / SR * 420) * R.uniform(.2, .9)
put("firework_crackle", crackle, .9)
wz = 1.5; f0 = np.interp(t_(wz), [0, .3, wz], [900, 2300, 1500]); put("rocket", (bp(white(wz), 1200, 6000) * .6 + np.sin(2 * np.pi * np.cumsum(f0) / SR) * .22) * np.interp(t_(wz), [0, .04, .9, wz], [0, 1, .5, 0]), .5)
hum = lambda d, f: sum(np.sin(2 * np.pi * f * k * t_(d)) / k ** 1.1 for k in (1, 2, 3, 4, 6, 8, 12))
put("hum_fluoro", hum(4, 120) + hp(white(4), 3000) * .04 + np.sin(2 * np.pi * 7200 * t_(4)) * .02, .22)
put("hum_fridge", lp(hum(5, 60), 500) + lp(white(5), 300) * .6, .3)
put("hum_neon", (hum(4, 120) * (1 + .3 * np.sin(2 * np.pi * 1.5 * t_(4)))) + bp(white(4), 2000, 6000) * .1, .2)
eng = lambda f, d: lp(np.tanh(sum(np.sin(2 * np.pi * f * k * t_(d) + k) * a for k, a in ((.5, .6), (1, 1), (1.5, .5), (2, .7), (3, .4), (4, .3))) * 1.6), 900) + lp(white(d), 500) * .35
put("engine", eng(40, 2), .5)
put("tyres", loop(bp(white(3), 200, 1400) + lp(white(3), 300), .4), .4)
put("skid", loop(bp(white(1.6), 700, 2600) * .4 + np.sin(2 * np.pi * np.cumsum(wander(1.6, 780, 940, 20)) / SR), .2), .35)
put("horn", lp(np.sign(np.sin(2 * np.pi * 349 * t_(.8))) + np.sign(np.sin(2 * np.pi * 440 * t_(.8))), 2600) * np.interp(t_(.8), [0, .02, .74, .8], [0, 1, 1, 0]), .4)
put("car_door", mix(.6, (0, lp(white(.4), 330) * env(.4, .002, 18) * 5), (.015, bp(white(.08), 700, 4000) * env(.08, .001, 55))), .7)
put("car_start", mix(1.6, (0, eng(16, .8) * (.5 + .5 * np.sin(2 * np.pi * 7 * t_(.8)))), (.75, eng(46, .85) * np.exp(-t_(.85) * 1.2) * 1.4)), .5)
sw = t_(4); f = 760 + 420 * np.sin(2 * np.pi * .25 * sw - np.pi / 2)
put("siren", lp(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)), 3200), .5)
st = lp(white(3), 3000) * .5
put("radio_static", loop(bp(white(3), 400, 3000) * wander(3, .4, 1, 12), .3), .25)
put("squelch", bp(white(.18), 600, 3400) * np.interp(t_(.18), [0, .01, .15, .18], [0, 1, 1, 0]), .35)

# Speech without words: formant murmurs, so subtitles carry the meaning in any language.
def murmur(f0, d, seed, bright=1.0):
    r = np.random.default_rng(seed); n = int(SR * d); t = t_(d); V = [(730, 1090), (270, 2290), (570, 840), (300, 870), (530, 1840), (660, 1720)]
    syl = int(d * r.uniform(4.2, 5.4)); e = np.linspace(0, d, syl + 1); fa = np.zeros(n); fb = np.zeros(n); amp = np.zeros(n)
    for i in range(syl):
        m = (t >= e[i]) & (t < e[i + 1]); a, b = V[r.integers(6)]; u = (t[m] - e[i]) / (e[i + 1] - e[i])
        fa[m], fb[m], amp[m] = a, b, np.sin(np.pi * np.clip(u * 1.15, 0, 1)) ** .6 * r.uniform(.5, 1) * (r.random() > .08)
    k = np.ones(900) / 900; fa, fb, amp = (np.convolve(x, k, "same") for x in (fa, fb, amp))
    ph = np.cumsum(f0 * (1.12 - .25 * t / d + .06 * np.sin(2 * np.pi * 1.7 * t + seed))) / SR; out = np.zeros(n)
    for h in range(1, 26):
        fh = f0 * h; out += np.sin(2 * np.pi * ph * h) * (np.exp(-((fh - fa) / 130) ** 2) + .55 * bright * np.exp(-((fh - fb) / 190) ** 2) + .08) / h ** .35
    return lp((out + bp(white(d), 2500, 6000) * .10) * amp, 4200)
for i in range(4):
    put(f"voice_m_{i}", murmur(112 + i * 9, 1.1 + .35 * i, i), .4); put(f"voice_f_{i}", murmur(198 + i * 14, 1.1 + .35 * i, 20 + i), .4)
put("voice_radio", np.tanh(bp(murmur(125, 3.2, 40, 1.6), 500, 2600, 4) * 5) + bp(white(3.2), 700, 3000) * .10, .4)
def cry(f0, d, seed):
    t = t_(d); f = f0 * (1 + .35 * np.sin(np.pi * t / d)) * (1 + .02 * np.sin(2 * np.pi * 9 * t)); p = np.cumsum(f) / SR
    x = sum(np.sin(2 * np.pi * p * h) * (np.exp(-((f0 * 1.2 * h - 1100) / 500) ** 2) + .3 * np.exp(-((f0 * 1.2 * h - 2700) / 600) ** 2)) for h in range(1, 14))
    return (x + bp(np.random.default_rng(seed).normal(size=len(t)), 900, 4000) * .5) * np.interp(t, [0, .05, d * .7, d], [0, 1, .8, 0])
put("scream_f", cry(520, 1.1, 1), .75); put("scream_m", cry(290, .9, 2), .75); put("gasp", br(.45, 700, 4200), .4); put("groan", lp(murmur(95, 1.1, 77), 1200), .4)

# Dread: drones and one restrained sting.
d = 32; t = t_(d); q = lambda f: round(f * d) / d
drone = sum(np.sin(2 * np.pi * q(f) * t + np.sin(2 * np.pi * q(r) * t) * 2.5) * a for f, r, a in ((41, .06, 1), (43.6, .09, .8), (61.7, .06, .5), (82.4, .16, .3), (123, .22, .12)))
put("music_dread", drone * (1.1 + np.sin(2 * np.pi * q(.06) * t)) + loop(bp(white(d + 2), 180, 420) * wander(d + 2, 0, .7, .3), 2) * .8, .5)
put("sting", sum(np.sin(2 * np.pi * f * t_(3.2) * (1 + .004 * np.sin(2 * np.pi * 5 * t_(3.2)))) for f in (185, 196, 277, 293.7)) * np.interp(t_(3.2), [0, .25, 1, 3.2], [0, 1, .5, 0]) * .5 + lp(white(3.2), 200) * env(3.2, .02, 1.5) * 4, .5)

# Original music. A tiny step sequencer with 1980s drum-machine and FM voices.
midi = lambda n: 440 * 2 ** ((n - 69) / 12)
kick = np.sin(2 * np.pi * np.cumsum(46 + 120 * np.exp(-t_(.5) * 32)) / SR) * env(.5, .001, 7); boom = np.sin(2 * np.pi * np.cumsum(41 + 90 * np.exp(-t_(1.3) * 26)) / SR) * env(1.3, .001, 2.6)
snare = bp(white(.3), 900, 7000) * env(.3, .001, 17) + np.sin(2 * np.pi * 190 * t_(.3)) * env(.3, .001, 26) * .7; clap = mix(.3, *[(a, bp(white(.2), 900, 3200) * env(.2, .001, 28)) for a in (0, .012, .024)]) * 1.6
hat = hp(white(.08), 7000) * env(.08, .001, 60) * .5; ohat = hp(white(.3), 7000) * env(.3, .001, 13) * .45; cow = (np.sign(np.sin(2 * np.pi * 540 * t_(.25))) + np.sign(np.sin(2 * np.pi * 800 * t_(.25)))) * env(.25, .001, 16) * .18
conga = lambda f: np.sin(2 * np.pi * np.cumsum(f * (1 + .25 * np.exp(-t_(.3) * 40))) / SR) * env(.3, .001, 15) * .8
clave = np.sin(2 * np.pi * 2450 * t_(.09)) * env(.09, .0005, 60) * .7
def fm(n, d, ratio, ix, k, a=.003): t = t_(d); f = midi(n); return np.sin(2 * np.pi * f * t + ix * np.exp(-t * k) * np.sin(2 * np.pi * f * ratio * t)) * np.minimum(t / a, 1) * np.exp(-t * k * .45) * np.minimum((d - t) / .01, 1)
def saw(n, d, cut, k=3): t = t_(d); f = midi(n); return lp(sum(np.sin(2 * np.pi * f * h * t * dt) / h for h in range(1, 14) for dt in (1, 1.006)), cut) * np.minimum(t / .004, 1) * np.exp(-t * k) * np.minimum((d - t) / .02, 1) * .5
def pad(ns, d, cut=1400): return sum(saw(n, d, cut, .15) for n in ns) * np.interp(t_(d), [0, d * .15, d * .9, d], [0, 1, 1, 0]) * .35
def song(bpm, bars, fn):
    s = 60 / bpm / 4; y = np.zeros(int(SR * s * 16 * bars) + SR * 3)
    def at(step, x, g=1.0): i = int(step * s * SR); y[i:i + len(x)] += x[:len(y) - i] * g
    fn(at, s, bars); n = int(SR * s * 16 * bars); y[:len(y) - n] += y[n:]; return np.tanh(y[:n] * .55)
def freestyle(at, s, bars):
    ch = [(57, 60, 64), (53, 57, 60), (55, 59, 62), (52, 55, 59)]; mel = [76, 0, 74, 72, 0, 74, 76, 0, 79, 0, 76, 74, 0, 72, 69, 0]
    for b in range(bars):
        o, c = b * 16, ch[b // 2 % 4]
        for k in (0, 6, 10): at(o + k, kick, 1.1)
        for k in (4, 12): at(o + k, snare, .8); at(o + k, clap, .4)
        for k in range(16): at(o + k, hat, .35 + .25 * (k % 4 == 2))
        for k in (3, 7, 11, 14): at(o + k, cow, .5)
        for k in range(0, 16, 2): at(o + k, saw(c[0] - 24 + (12 if k % 4 == 2 else 0), s * 1.8, 900, 6), 1.0)
        if b % 2 == 0: at(o, pad(c, s * 32), .5)
        if b % 8 >= 4 or b >= 8:
            for k, n in enumerate(mel):
                if n: at(o + k, fm(n - (5 if b // 2 % 4 == 1 else 0), s * 2, 3.0, 2.2, 7), .33)
def bass(at, s, bars):
    for b in range(bars):
        o = b * 16
        for k in ((0, 7, 10) if b % 2 == 0 else (0, 3, 10, 13)): at(o + k, boom, 1.4)
        for k in (4, 12): at(o + k, clap, .8)
        for k in range(0, 16): at(o + k, hat, .5 if k % 2 == 0 else .22)
        at(o + 14, ohat, .5)
        for k in (2, 5, 8, 11): at(o + k, cow, .55 if b % 4 != 3 else .2)
        if b % 4 >= 2:
            for k, n in ((0, 45), (3, 45), (6, 48), (8, 45), (11, 43)): at(o + k, saw(n, s * 1.6, 1300, 7), .5)
def salsa(at, s, bars):
    ch = [(50, 53, 57), (55, 59, 62), (48, 52, 55), (57, 61, 64)]
    for b in range(bars):
        o, c = b * 16, ch[b % 4]
        for k in ((0, 6, 12) if b % 2 == 0 else (4, 8)): at(o + k, clave, .6)
        for k in range(0, 16, 2): at(o + k, conga(210 if k in (12, 14) else 330), .75 if k in (6, 12, 14) else .3)
        for k in range(16): at(o + k, hat, .22)
        for k, n in ((6, c[2] - 12), (12, ch[(b + 1) % 4][0] - 12)): at(o + k, fm(n, s * 4, 1, 1.2, 5), 1.0)
        for k, i in ((0, 0), (2, 2), (3, 1), (5, 2), (7, 0), (8, 2), (10, 1), (11, 2), (13, 0), (15, 2)):
            at(o + k, fm(c[i] + 12, s * 1.8, 2, 1.5, 9), .30); at(o + k, fm(c[i] + 24, s * 1.8, 2, 1.0, 10), .18)
        if b % 8 >= 4:
            for k, n in ((0, c[2] + 12), (3, c[1] + 12), (6, c[2] + 14), (10, c[2] + 12)): at(o + k, saw(n, s * 2.4, 2600, 3), .42)
def lounge(at, s, bars):
    ch = [(53, 57, 60, 64), (50, 53, 57, 60), (55, 58, 62, 65), (48, 52, 58, 62)]
    for b in range(bars):
        o, c = b * 16, ch[b % 4]
        at(o, kick, .5); at(o + 10, kick, .35); at(o + 8, bp(white(.25), 2500, 8000) * env(.25, .01, 14), .25)
        for n in c: at(o + R.random() * .15, fm(n + 12, s * 15, 1, .9, 1.1), .22)
        at(o, fm(c[0] - 12, s * 8, 1, .7, 1.6), .6); at(o + 10, fm(c[2] - 12, s * 5, 1, .7, 2), .4)
        for k in R.choice(16, 4, False): at(o + k, fm(R.choice(c) + 24, s * 5, 4, .8, 3), .13)
put("music_freestyle", song(116, 16, freestyle), .7); put("music_bass", song(126, 16, bass), .7); put("music_salsa", song(98, 16, salsa), .7); put("music_lounge", song(72, 12, lounge), .6)
put("music_club", lp(song(126, 8, bass), 180, 4), .6)

# Added later, so everything above keeps its own dice.
wood = lambda a, b, k: bp(white(.4), a, b) * env(.4, .001, k)
put("break", room(mix(1.2, (0, lp(white(.4), 320) * env(.4, .001, 13) * 7), (.01, wood(300, 2600, 26) * 2.4), *[(.03 + R.random() ** 2 * .45, wood(900, 6000, 70) * R.uniform(.3, 1)) for _ in range(14)])), .85)
put("bedspring", mix(1.0, *[(a, np.sin(2 * np.pi * np.cumsum(wander(.3, f, f * 1.25, 14)) / SR) * env(.3, .01, 14) * .6 + lp(white(.3), 500) * env(.3, .02, 14)) for a, f in ((0, 620), (.16, 830), (.34, 540))]), .28)
def bark(f0, d, seed):
    t = t_(d); f = f0 * (1 + .55 * np.sin(np.pi * np.clip(t / d * 1.3, 0, 1)) - .25 * t / d); p = np.cumsum(f) / SR
    x = sum(np.sin(2 * np.pi * p * h + seed * h) * (np.exp(-((f0 * h - 900) / 420) ** 2) + .35 * np.exp(-((f0 * h - 2100) / 600) ** 2) + .05) for h in range(1, 16))
    return np.tanh((x + bp(white(d), 700, 3200) * .55) * 1.6) * np.interp(t, [0, .015, d * .45, d], [0, 1, .7, 0])
put("dog", room(mix(4.2, *[(a, bark(f, .19, k) * g) for k, (a, f, g) in enumerate(((0, 310, 1), (.31, 330, .9), (.95, 300, 1), (1.24, 325, .95), (1.55, 335, .85), (2.7, 305, .8), (3.0, 320, .7)))]), .8, .3, 1800), .8)
put("dog_small", room(mix(3.4, *[(a, bark(f, .11, k) * g) for k, (a, f, g) in enumerate(((0, 610, 1), (.19, 640, .9), (.38, 625, .9), (1.1, 600, 1), (1.3, 650, .9), (2.2, 620, .7), (2.39, 640, .7)))]), .7, .3, 2600), .6)
toll = sum(np.sin(2 * np.pi * f * t_(5)) * np.exp(-t_(5) * k) * a for f, k, a in ((233, .7, 1), (277, .9, .7), (466, 1.1, .8), (587, 1.6, .4), (932, 2.6, .3)))
# An elevator that was modern in 1964: a relay, brass doors, the motor taking the weight, floors ticking by, the bell.
_d = 7.2; _m = np.interp(t_(_d), [0, 1.5, 2.4, 5.0, 5.9, _d], [0, 0, 1, 1, 0, 0]); _f = np.interp(t_(_d), [0, 1.5, 2.6, 4.9, 6.0, _d], [38, 38, 61, 61, 34, 34]); _p = 2 * np.pi * np.cumsum(_f) / SR
_doors = bp(white(1.3), 180, 1400) * np.hanning(int(SR * 1.3)) * .55; _clunk = lp(white(.3), 420) * env(.3, .002, 22) * 2.2; _tick = bp(white(.06), 900, 2600) * env(.06, .001, 90) * .6
_ding = sum(np.sin(2 * np.pi * 1318 * r * t_(1.4)) * env(1.4, .002, k) * g for r, k, g in ((1, 3.2, .5), (2.01, 5, .22), (2.99, 8, .12)))
put("elevator", room(mix(_d + 1.2, (0, _clunk * .6), (.1, _doors), (1.35, _clunk), (0, (np.sin(_p) + .5 * np.sin(2 * _p + .4) + .25 * np.sin(5 * _p)) * _m * .5 + lp(white(_d), 260) * _m * .5), (2.9, _tick), (3.6, _tick), (4.3, _tick), (5.0, _tick), (5.8, _clunk * .7), (6.0, _ding), (6.3, _doors), (7.5, _clunk * .8)), .5, .22), .5)
put("bell_toll", mix(10, (0, toll), (4.6, toll * .9)), .5)
put("amb_crowd", loop(sum(np.roll(np.tile(murmur(105 + 17 * k + (80 if k % 2 else 0), 3.1 + .37 * k, 60 + k), 8)[:int(SR * 14.5)], int(SR * k * 1.7)) for k in range(7)), .5), .3)
put("hammering", room(mix(3.0, *[(a, mix(.2, (0, lp(white(.15), 1800) * env(.15, .001, 40)), (0, np.sin(2 * np.pi * 410 * t_(.12)) * env(.12, .001, 45)))) for a in (0, .42, .83, 1.25, 1.9, 2.31)])), .6)
put("vomit", mix(1.2, (0, lp(murmur(92, .8, 91), 900) * np.hanning(int(SR * .8)) * 2), (.45, bp(white(.6), 300, 2400) * env(.6, .03, 7))), .35)
put("sob", mix(2.4, *[(a, lp(murmur(f, .34, 95 + k), 1900) * np.hanning(int(SR * .34)) + br(.34, 900, 3200) * .35) for k, (a, f) in enumerate(((0, 300), (.42, 285), (.8, 270), (1.5, 295), (1.9, 262)))]), .35)

# What each part of town sounds like. New sounds go last, so the ones above keep their random numbers.
def lap(d):
    x = np.zeros(int(SR * d))
    for a in np.arange(0, d, .62):
        w = R.uniform(.35, .8); f = R.uniform(240, 620); t = t_(w)
        s = (bp(white(w), f, f * 3.2) + np.sin(2 * np.pi * (f * (.8 + .5 * t)) * t) * .5) * np.hanning(len(t)) ** 1.6 * R.uniform(.25, 1)
        i = int((a + R.uniform(0, .5)) % d * SR); idx = (i + np.arange(len(s))) % len(x); x[idx] += s
    return x + lp(white(d), 260) * .3
put("amb_lap", lap(17), .4)
hw = lp(white(22), 260) * wander(22, 1.2, 2.2, .3) + bp(white(22), 500, 1500) * .35 * wander(22, .3, 1.0, .6)
for _ in range(11):  # tyres over an expansion joint: two axles
    i = R.integers(0, len(hw) - SR); g = R.uniform(.7, 2.2)
    for k in (0, int(SR * R.uniform(.09, .15))): b = lp(white(.09), 240) * env(.09, .002, 45) * g * 6; hw[i + k:i + k + len(b)] += b
put("amb_highway", loop(hw, 2), .42)
ac = np.sin(2 * np.pi * 60 * t_(8)) * .5 + np.sin(2 * np.pi * 120 * t_(8)) * .8 + np.sin(2 * np.pi * 240 * t_(8)) * .25 + lp(white(8), 900) * .8 + bp(white(8), 280, 330) * .7
put("hum_aircon", loop(ac * (1 + .12 * np.sin(2 * np.pi * 7.5 * t_(8))), .5), .3)
lv = np.zeros(int(SR * 9)); rustle = bp(white(9), 1700, 8000) * wander(9, 0, 1, 1.4) ** 2.2
put("amb_palms", loop(rustle + bp(white(9), 3000, 9000) * wander(9, 0, 1, 5) ** 6 * 1.6, .6), .3)
def gull(n):
    o = []; a = 0.0
    for k in range(n):
        d = R.uniform(.22, .42) * (1.5 if k == 0 else 1); t = t_(d); f = R.uniform(1150, 1400) * (1 + .28 * np.sin(np.pi * np.minimum(t / d * 1.25, 1))) ; ph = 2 * np.pi * np.cumsum(f) / SR
        o.append((a, (np.sin(ph) + .7 * np.sin(2 * ph) + .5 * np.sin(3 * ph) + .25 * np.sin(4 * ph)) * (1 + .4 * np.sin(2 * np.pi * 74 * t)) * np.hanning(len(t)) ** .5)); a += d + R.uniform(.05, .16)
    return mix(a + .3, *o)
for k, n in enumerate((3, 6, 4)): put(f"gull_{k}", room(gull(n), .8, .3, 5000), .5)
def crow(seg):
    f = np.concatenate([np.linspace(a, b, int(SR * d)) for a, b, d in seg]); e = np.concatenate([np.hanning(int(SR * d)) ** .35 for _, _, d in seg]); ph = 2 * np.pi * np.cumsum(f) / SR
    x = sum(np.sin(k * ph) * g for k, g in ((1, .7), (2, 1), (3, .8), (4, .6), (5, .4), (6, .3))) * (1 + .3 * np.sin(2 * np.pi * 47 * np.arange(len(f)) / SR)); return x * e + bp(white(len(f) / SR + .01)[:len(f)], 1200, 5000) * e * .3
put("rooster", room(crow(((430, 560, .16), (560, 690, .16), (650, 860, .34), (860, 560, .85))), .9, .3, 4000), .5)
def horn(fs, d, a=.12): t = t_(d); return sum(np.sign(np.sin(2 * np.pi * f * t + .1 * np.sin(2 * np.pi * 5 * t))) * .5 + np.sin(2 * np.pi * f * t) for f in fs) * np.minimum(t / a, 1) * np.minimum((d - t) / .25, 1)
put("boat_horn", room(lp(mix(4.2, (0, horn((98, 147), 1.5, .2)), (2.0, horn((98, 147), 1.9, .2))), 900), 2.5, .4, 900), .6)
put("train_horn", room(lp(mix(9.5, (0, horn((311, 370, 415, 494), 2.1)), (2.7, horn((311, 370, 415, 494), 2.0)), (5.2, horn((311, 370, 415, 494), .7)), (6.3, horn((311, 370, 415, 494), 2.8))), 2600), 3.0, .45, 1500), .5)
rl = np.zeros(int(SR * 16))
for a in np.arange(0, 15.5, .74):
    for dt, g in ((0, 1), (.115, .8), (.34, .9), (.455, .7)): b = (lp(white(.10), 500) * 3 + bp(white(.10), 1500, 3500) * .5) * env(.10, .001, 48) * g; i = int((a + dt) * SR); rl[i:i + len(b)] += b[:len(rl) - i]
put("train_pass", (rl + lp(white(16), 180) * 4 + bp(white(16), 900, 2600) * .25 * wander(16, 0, 1, 2)) * np.interp(t_(16), [0, 5, 11, 16], [0, 1, 1, 0]) ** 1.5, .7)
pl = (lp(white(24), 420) * 3 + bp(white(24), 700, 2200) * .5 * np.interp(t_(24), [0, 11, 24], [1, .8, .1])) * np.interp(t_(24), [0, 10, 13, 24], [0, 1, 1, 0]) ** 2
put("plane", pl * wander(24, .75, 1.1, 1.5), .5)
hc = lp(white(18), 700) * (np.maximum(0, np.sin(2 * np.pi * 11.4 * t_(18))) ** 3 * 3 + .25) + np.sin(2 * np.pi * 91 * t_(18)) * .4
put("chopper", hc * np.interp(t_(18), [0, 7, 11, 18], [0, 1, 1, 0]) ** 1.5, .6)
put("sprinkler", mix(4.0, *[(k * .19, bp(white(.09), 2500, 9000) * env(.09, .004, 38)) for k in range(16)], (3.05, bp(white(.9), 3000, 9500) * wander(.9, .4, 1, 30) * .5)), .3)
put("mower", loop(sum(np.sign(np.sin(2 * np.pi * 52 * k * t_(9) + k)) / k for k in (1, 2, 3)) * wander(9, .7, 1, 3) + lp(white(9), 1500) * 1.5, .4) * np.interp(np.linspace(0, 1, int(SR * 9) - int(SR * .4)), [0, .15, .85, 1], [0, 1, 1, 0]), .4)
put("dominoes", mix(2.6, *[(a, (bp(white(.03), 1800, 7000) + np.sin(2 * np.pi * R.uniform(1500, 2100) * t_(.03))) * env(.03, .0005, 160) * R.uniform(.5, 1)) for a in (0, .06, .15, .9, 1.7, 1.74, 1.83, 1.9, 2.02, 2.1, 2.2)]), .5)
put("screen_door", room(mix(1.2, (0, np.sin(2 * np.pi * np.cumsum(np.linspace(620, 980, int(SR * .5))) / SR) * np.hanning(int(SR * .5)) * .2 * (1 + np.sin(2 * np.pi * 33 * t_(.5)))), (.62, lp(white(.2), 1400) * env(.2, .001, 26)), (.78, lp(white(.12), 1400) * env(.12, .001, 34) * .5))), .55)
put("baby", mix(3.4, *[(a, sum(np.sin(2 * np.pi * k * np.cumsum(430 * (1 + .22 * np.sin(np.pi * t_(d) / d)) * (1 + .015 * np.sin(2 * np.pi * 7 * t_(d)))) / SR) / k for k in (1, 2, 3, 4, 5)) * np.hanning(int(SR * d)) ** .5) for a, d in ((0, .8), (1.0, .9), (2.1, 1.1))]), .3)
put("dishes", mix(1.8, *[(a, sum(np.sin(2 * np.pi * f * t_(.16)) for f in R.uniform(1700, 5200, 4)) * env(.16, .001, 30) * R.uniform(.3, 1)) for a in (0, .11, .5, .58, 1.1, 1.32)]), .3)
# A bus: a slow diesel with a rattle in it, and the air going out when the doors fold.
dz = lp(np.tanh(sum(np.sin(2 * np.pi * 23 * k * t_(4) + k * k) * a for k, a in ((1, 1), (2, .8), (3, .5), (4, .5), (6, .3), (9, .2))) * 1.4), 700) + bp(white(4), 500, 1900) * (np.maximum(0, np.sin(2 * np.pi * 23 * t_(4))) ** 4) * .35
put("bus_idle", loop(dz * wander(4, .9, 1.05, 3), .4), .5)
put("bus_door", room(mix(1.7, (0, hp(white(.75), 1800) * env(.75, .01, 5.5)), (.42, bp(white(.10), 200, 2400) * env(.10, .001, 40) * 1.4), (.50, bp(white(.08), 300, 2800) * env(.08, .001, 50)), (.80, hp(white(.3), 2500) * env(.3, .02, 9) * .4)), .3, .15), .5)
put("bus_brake", mix(1.5, (0, np.sin(2 * np.pi * np.cumsum(np.interp(t_(1.1), [0, 1.1], [2350, 1700])) / SR) * np.hanning(int(SR * 1.1)) * .22 * wander(1.1, .4, 1, 18)), (.95, hp(white(.5), 1500) * env(.5, .008, 8))), .35)


# The rest of the records. Two of them have not been made yet in 1987.
R2 = np.random.default_rng(1989)
brush = bp(R2.normal(size=int(.12 * SR)), 5200, 10500) * env(.12, .002, 40) * .4
def freestyle_b(at, s, bars):
    ch = [(50, 53, 57), (58, 62, 65), (60, 64, 67), (57, 60, 64)]; mel = [74, 0, 0, 77, 0, 76, 74, 0, 72, 0, 74, 0, 69, 0, 0, 0]; up = [81, 0, 79, 0, 77, 0, 76, 77, 0, 0, 74, 0, 0, 0, 72, 0]
    for b in range(bars):
        o, c = b * 16, ch[b % 4]; full = b % 8 != 7
        for k in (0, 3, 8, 11) if full else (0,): at(o + k, kick, 1.0)
        for k in (4, 12): at(o + k, snare, .85); at(o + k, clap, .5)
        if not full:
            for k in (10, 11, 13, 14, 15): at(o + k, snare, .5 + .04 * k)
        for k in range(0, 16, 2): at(o + k, hat, .5)
        for k in (2, 6, 10, 14): at(o + k, ohat, .30)
        for k in (0, 3, 6, 8, 11, 14): at(o + k, saw(c[0] - 12 - (12 if k in (0, 8) else 0), s * 1.6, 1000, 6), .9)
        for k in (2, 5, 8, 13):
            for n in c: at(o + k, saw(n + 12, s * 1.1, 3000, 12), .20)
        m = mel if b % 8 < 4 else up
        if b >= 4:
            for k, n in enumerate(m):
                if n: at(o + k, fm(n, s * 2.6, 2.0, 1.8, 5), .30); at(o + k + 3, fm(n, s * 2, 2.0, 1.2, 7), .10)
def bass_b(at, s, bars):
    line = [33, 0, 0, 33, 0, 0, 36, 0, 33, 0, 0, 31, 0, 28, 0, 0]
    for b in range(bars):
        o = b * 16
        for k in ((0, 5, 6) if b % 4 != 3 else (0, 2, 3, 5, 6)): at(o + k, boom, 1.3)
        at(o + 10, boom, 1.3)
        for k in (4, 12): at(o + k, snare, .7); at(o + k, clap, .5)
        for k in range(16): at(o + k, hat, [.5, .15, .32, .22][k % 4])
        if b % 8 in (6, 7):
            for k in (13, 14, 15): at(o + k, clap, .35 + .12 * (k - 13))
        for k, n in enumerate(line):
            if n and b % 8 < 6: at(o + k, saw(n + 12, s * 1.4, 700, 8), .55)
        if b % 4 in (2, 3):
            for k in (0, 3, 6, 9, 12, 14): at(o + k, fm([69, 72, 74, 69, 67, 64][k // 3 if k < 14 else 5], s, 3.5, 3, 16), .22)
def merengue(at, s, bars):
    ch = [(60, 64, 67), (55, 59, 62), (55, 59, 65), (60, 64, 67)]; riff = [0, 1, 2, 1, 2, 3, 2, 1, 0, 1, 2, 1, 3, 2, 1, 2]
    for b in range(bars):
        o, c = b * 16, ch[b % 4]; w = (*c, c[0] + 12)
        for k in (0, 4, 8, 12): at(o + k, kick, .7)
        for k in range(16): at(o + k, brush, [1.0, .5, .75, .5][k % 4])
        for k in (6, 7, 10, 12, 14, 15): at(o + k, conga(300 if k % 2 else 230), .55)
        for k, n in ((0, c[0] - 24), (4, c[2] - 24), (8, c[0] - 24), (12, c[2] - 24)): at(o + k, fm(n, s * 3.6, 1, 1.4, 5), .95)
        for k, i in enumerate(riff): at(o + k, fm(w[i] + 12, s * 1.1, 1.0, 1.6, 14), .22)
        if b % 8 in (2, 3, 6, 7):
            for k, n in ((0, w[2]), (2, w[2]), (3, w[3]), (6, w[2]), (8, w[1]), (11, w[2])):
                for q in (0, 12): at(o + k, saw(n + q, s * 1.7, 2800, 4), .24)
def bolero(at, s, bars):
    ch = [(57, 60, 64, 67), (50, 53, 57, 60), (55, 59, 62, 65), (60, 64, 67, 71)]; mel = [(0, 76, 6), (6, 74, 2), (8, 72, 7), (16, 77, 6), (22, 76, 2), (24, 74, 7), (32, 74, 4), (36, 71, 4), (40, 67, 7), (48, 72, 12)]
    for b in range(bars):
        o, c = b * 16, ch[b % 4]
        for k in (0, 6, 8, 12): at(o + k, conga(200 if k in (12,) else 310), .5)
        for k in range(0, 16, 2): at(o + k, brush, .55 if k % 4 == 2 else .3)
        at(o, fm(c[0] - 12, s * 7, 1, .9, 1.8), .9); at(o + 8, fm(c[2] - 12, s * 4, 1, .9, 2.2), .6); at(o + 12, fm(c[1] - 12, s * 4, 1, .9, 2.2), .6)
        for k, i in ((0, 0), (2, 1), (4, 2), (6, 3), (8, 2), (10, 1), (12, 2), (14, 3)): at(o + k, fm(c[i] + 12, s * 5, 3.0, .7, 3.2), .20)
        if b % 4 == 0 and b % 8 < 8 and b >= 4:
            for k, n, l in mel:
                x = saw(n, s * l * 1.05, 2200, .7); at(o + k, x * np.interp(np.arange(len(x)) / SR, [0, .06], [0, 1]), .40)
def house(at, s, bars):
    ch = [(57, 60, 64, 67), (57, 60, 64, 67), (53, 57, 60, 64), (55, 59, 62, 65)]
    for b in range(bars):
        o, c = b * 16, ch[b // 2 % 4]
        for k in (0, 4, 8, 12): at(o + k, kick, 1.15)
        for k in (4, 12): at(o + k, clap, .55)
        for k in (2, 6, 10, 14): at(o + k, ohat, .55)
        for k in range(16): at(o + k, hat, .22)
        for k in (0, 3, 6, 10, 13): at(o + k, saw(c[0] - 24, s * 1.5, 650, 6), 1.1)
        if b % 8 >= 2:
            for k in (0, 3, 6, 11, 14):
                for n in c: at(o + k, fm(n + 12, s * 1.6, 1.0, 1.9, 8), .20)
        if b >= 8 and b % 2 == 0: at(o, pad((c[0] + 12, c[2] + 12), s * 32, 1800), .35)
def swing(at, s, bars):
    ch = [(52, 55, 59, 62), (48, 52, 55, 59), (50, 54, 57, 60), (47, 51, 54, 57)]; w = lambda k: k + (.34 if k % 2 else 0)
    for b in range(bars):
        o, c = b * 16, ch[b % 4]
        for k in ((0, 7, 10) if b % 2 == 0 else (0, 3, 7, 10, 15)): at(o + w(k), kick, 1.2)
        for k in (4, 12): at(o + k, snare, 1.0); at(o + k, clap, .5)
        for k in range(16): at(o + w(k), hat, [.55, .3, .45, .3][k % 4])
        if b % 4 == 3:
            for k in (13, 14, 15): at(o + w(k), snare, .45)
        for k in (0, 7, 10, 13): at(o + w(k), saw(c[0] - 12, s * 1.7, 800, 6), .9)
        for k in (2, 9):
            for n in c: at(o + w(k), saw(n + 12, s * 1.2, 2600, 11), .20)
        if b % 8 >= 4:
            for k, n in ((0, 74), (3, 76), (5, 74), (8, 71), (11, 69), (13, 71)): at(o + w(k), fm(n, s * 2.2, 2, 1.4, 6), .28)
for n_, bpm_, fn_, v_ in (("freestyle_b", 120, freestyle_b, .7), ("bass_b", 130, bass_b, .7), ("merengue", 148, merengue, .65), ("bolero", 84, bolero, .6), ("house", 122, house, .7), ("swing", 108, swing, .7)): put("music_" + n_, song(bpm_, 16, fn_), v_)

if __name__ == "__main__":
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    for name, x in OUT.items():
        if len(sys.argv) > 2 and name not in sys.argv[2:]: continue  # only the ones asked for
        assert np.isfinite(x).all() and np.abs(x).max() < 1.0, name
        x = finish(name, x)
        p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", str(out / f"{name}.ogg")], input=x.astype("<f4").tobytes(), check=True)
    print(len(OUT), "sounds")
