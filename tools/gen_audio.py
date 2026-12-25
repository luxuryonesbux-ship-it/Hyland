#!/usr/bin/env python3
"""Synthesizes every sound effect in the game (no samples, no licences)."""
import numpy as np, wave, os, sys
SR = 22050
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
rng = np.random.default_rng(7)
os.makedirs(OUT, exist_ok=True)
T = lambda d: np.linspace(0, d, int(SR * d), endpoint=False)
N = lambda d: rng.uniform(-1, 1, int(SR * d))
def lp(x, fc):
    a = 1 - np.exp(-2 * np.pi * np.asarray(fc) / SR); y = np.zeros_like(x); s = 0.0
    a = np.broadcast_to(a, x.shape)
    for i in range(len(x)): s += a[i] * (x[i] - s); y[i] = s
    return y
hp = lambda x, fc: x - lp(x, fc)
env = lambda d, k: np.exp(-T(d) * k)
sin = lambda d, f: np.sin(2 * np.pi * np.cumsum(np.broadcast_to(f, (int(SR * d),))) / SR)
def pad(x, d): y = np.zeros(int(SR * d)); n = min(len(x), len(y)); y[:n] = x[:n]; return y
def mix(d, *p):
    y = np.zeros(int(SR * d))
    for at, x in p:
        i = int(at * SR); n = min(len(x), len(y) - i)
        if n > 0: y[i:i + n] += x[:n]
    return y
def save(name, x, g=0.9):
    x = np.tanh(x * 1.2); x = x / max(1e-6, np.abs(x).max()) * g
    f = min(200, len(x)); x[-f:] *= np.linspace(1, 0, f)
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
def shot(d, body, crack, k):
    return mix(d, (0, hp(N(0.05), 2500) * env(0.05, 90) * crack), (0, lp(N(d), 300 + 5200 * np.exp(-T(d) * 26)) * env(d, k) * 2.4),
        (0, sin(d, 45 + body * np.exp(-T(d) * 30)) * env(d, k * 1.3) * 1.3), (0.09, lp(N(d - 0.09), 900) * env(d - 0.09, 6) * 0.35))
save("shot_rev", shot(0.7, 190, 1.6, 11)); save("shot_pis", shot(0.45, 240, 1.4, 17), 0.8); save("shot_sho", shot(0.9, 130, 1.8, 8))
click = lambda f, d=0.03: hp(N(d), f) * env(d, 160) + sin(d, f * 0.6) * env(d, 200) * 0.6
save("reload", mix(0.7, (0, click(1500)), (0.05, click(900)), (0.42, click(1200)), (0.46, click(2200))), 0.6)
save("pump", mix(0.4, (0, lp(N(0.1), 2600) * env(0.1, 22)), (0.03, click(900)), (0.2, lp(N(0.1), 3200) * env(0.1, 22)), (0.24, click(1300))), 0.6)
save("cock", mix(0.15, (0, click(1800)), (0.06, click(1100))), 0.5); save("empty", click(2400), 0.4); save("shell_in", mix(0.15, (0, click(700)), (0.03, click(1500))), 0.45)
save("shell", mix(0.3, *[(t, sin(0.12, f) * env(0.12, 50)) for t, f in [(0, 5200), (0.09, 4700), (0.15, 5600), (0.19, 5000)]]), 0.35)
save("ric", hp(N(0.12), 1800) * env(0.12, 45) + sin(0.12, np.linspace(3200, 1500, int(SR * 0.12))) * env(0.12, 30) * 0.4, 0.5)
save("swing", lp(N(0.22), 500 + 2200 * np.sin(np.pi * T(0.22) / 0.22)) * np.sin(np.pi * T(0.22) / 0.22) ** 2, 0.45)
save("punch", mix(0.22, (0, sin(0.2, 60 + 120 * np.exp(-T(0.2) * 40)) * env(0.2, 22)), (0, lp(N(0.1), 1500) * env(0.1, 40))), 0.85)
save("slash", mix(0.3, (0, hp(N(0.12), 2500) * env(0.12, 30) * 0.6), (0.04, lp(N(0.24), 900) * env(0.24, 20)), (0.05, sin(0.12, 3100) * env(0.12, 40) * 0.15)), 0.8)
sq = N(0.4); save("splat", lp(sq, 400 + 1500 * np.abs(np.sin(T(0.4) * 60)) * env(0.4, 7)) * env(0.4, 9), 0.9)
save("hit", mix(0.12, (0, lp(N(0.1), 1200) * env(0.1, 40)), (0, sin(0.06, 900) * env(0.06, 60) * 0.4)), 0.6)
save("headshot", mix(0.35, (0, sin(0.3, 1850) * env(0.3, 14)), (0.0, sin(0.3, 2780) * env(0.3, 18) * 0.6), (0, lp(N(0.06), 1500) * env(0.06, 50))), 0.6)
save("thud", mix(0.3, (0, sin(0.3, 48 + 60 * np.exp(-T(0.3) * 30)) * env(0.3, 14)), (0, lp(N(0.15), 600) * env(0.15, 25))), 0.8)
save("crash", mix(0.8, (0, lp(N(0.8), 3500) * env(0.8, 9)), (0, sin(0.4, 70) * env(0.4, 12)), *[(0.05 + i * 0.05, sin(0.2, 1500 + 700 * (i * 7 % 5)) * env(0.2, 25) * 0.25) for i in range(9)]), 0.85)
save("boom", mix(1.6, (0, lp(N(1.6), 200 + 3000 * np.exp(-T(1.6) * 9)) * env(1.6, 3.2) * 2), (0, sin(1.6, 32 + 60 * np.exp(-T(1.6) * 8)) * env(1.6, 3.5) * 1.5)))
for n, fc, k, g in [("step", 1400, 45, .4), ("step_wood", 700, 38, .5), ("step_grass", 3600, 30, .28)]: save(n, lp(N(0.12), fc) * env(0.12, k) + sin(0.12, 95) * env(0.12, k) * .5, g)
save("roll", lp(N(0.25), 900) * (0.6 + 0.4 * np.sign(np.sin(T(0.25) * 180))) * np.sin(np.pi * T(0.25) / 0.25), 0.35)
save("jump", lp(N(0.12), 1800) * env(0.12, 28), 0.3); save("land", mix(0.18, (0, sin(0.18, 75) * env(0.18, 28)), (0, lp(N(0.1), 900) * env(0.1, 35))), 0.5)
save("cash", mix(0.5, (0, sin(0.1, 1900) * env(0.1, 30)), (0.07, sin(0.4, 2500) * env(0.4, 9)), (0.07, sin(0.4, 3750) * env(0.4, 12) * 0.5), (0, hp(N(0.05), 3000) * env(0.05, 60) * 0.4)), 0.5)
save("ping", mix(0.5, (0, sin(0.2, 880) * env(0.2, 14)), (0.11, sin(0.35, 1318) * env(0.35, 9))), 0.5)
save("ding", sin(0.6, 1568) * env(0.6, 7) + sin(0.6, 3136) * env(0.6, 11) * 0.4, 0.45)
save("deny", mix(0.3, (0, np.sign(sin(0.12, 190)) * 0.5), (0.14, np.sign(sin(0.14, 140)) * 0.5)), 0.3)
save("tap", sin(0.04, 1200) * env(0.04, 90), 0.3); save("pick", mix(0.15, (0, sin(0.08, 700) * env(0.08, 35)), (0.05, sin(0.1, 1050) * env(0.1, 30))), 0.4)
save("rank", mix(1.2, *[(i * 0.11, sin(0.7, f) * env(0.7, 5) + sin(0.7, f * 2) * env(0.7, 8) * .3) for i, f in enumerate([523, 659, 784, 1046, 1318])]), 0.6)
save("wanted", mix(0.9, *[(i * 0.22, np.sign(sin(0.18, f)) * env(0.18, 5) * .6) for i, f in enumerate([330, 247, 330, 247])]), 0.45)
d = 3.0; f = 620 + 330 * np.sin(2 * np.pi * 0.36 * T(d) - 1.5); save("siren", lp(np.sign(sin(d, f)) * 0.5 + sin(d, f), 2600) * np.minimum(1, np.minimum(T(d) * 4, (d - T(d)) * 2)), 0.6)
save("taser", np.sign(sin(0.7, 62)) * hp(N(0.7), 2000) * env(0.7, 2.2), 0.6); save("tick", sin(0.05, 2100) * env(0.05, 80), 0.5)
save("heart", mix(0.4, (0, sin(0.16, 52) * env(0.16, 20)), (0.17, sin(0.16, 46) * env(0.16, 22) * 0.8)), 0.8)
v = 150 + 90 * np.exp(-T(0.22) * 9); save("ouch", lp(np.sign(sin(0.22, v)) + 0.5 * sin(0.22, v * 2.6), 1300) * env(0.22, 9), 0.5)
save("munch", mix(0.6, *[(i * 0.17, lp(N(0.12), 1700 - i * 200) * env(0.12, 26)) for i in range(3)]), 0.5)
save("horn", (np.sign(sin(0.55, 392)) + np.sign(sin(0.55, 494))) * np.minimum(1, (0.55 - T(0.55)) * 12), 0.35)
save("door", mix(0.35, (0, click(600)), (0.12, sin(0.2, 80) * env(0.2, 25)), (0.12, lp(N(0.15), 1100) * env(0.15, 28))), 0.6)
save("pour", lp(N(0.7), 1500 + 800 * np.sin(T(0.7) * 40)) * np.sin(np.pi * T(0.7) / 0.7), 0.35); save("rustle", hp(lp(N(0.3), 5000), 900) * np.abs(np.sin(T(0.3) * 38)) * env(0.3, 7), 0.4)
save("smash", mix(0.6, (0, hp(N(0.4), 1800) * env(0.4, 13)), (0, sin(0.3, 90) * env(0.3, 18)), *[(0.04 * i, sin(0.2, 2600 + 500 * (i * 3 % 7)) * env(0.2, 28) * 0.3) for i in range(8)]), 0.8)
# loops
def loop(x, n=2000):
    x = x.copy(); x[:n] = x[:n] * np.linspace(0, 1, n) + x[-n:] * np.linspace(1, 0, n); return x[:-n]
d = 1.0; f0 = 70; e = sum(np.sin(2 * np.pi * f0 * k * T(d)) / k for k in (1, 2, 3, 4, 6)) + lp(N(d), 400) * 1.2
def save_raw(n, x, g):
    x = x / np.abs(x).max() * g
    with wave.open(f"{OUT}/{n}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
save_raw("engine", loop(np.tanh(e)), 0.5)
d = 6.0; wind = lp(lp(N(d), 380), 300) * (0.6 + 0.4 * np.sin(2 * np.pi * T(d) / d * 2)); traf = lp(N(d), 130) * 1.6
bird = mix(d, *[(t, sin(0.09, 3200 + 900 * np.sin(T(0.09) * 70)) * np.sin(np.pi * T(0.09) / 0.09) * 0.02) for t in (0.6, 0.75, 0.9, 3.1, 3.22, 4.6)])
save_raw("amb_day", loop(wind + traf * 0.5 + bird * 1.2), 0.45)
cr = sin(d, 4300) * (np.sin(2 * np.pi * 17 * T(d)) > 0.2) * (np.sin(2 * np.pi * 0.5 * T(d)) > -0.3) * 0.02
save_raw("amb_night", loop(wind * 0.5 + traf * 0.3 + cr), 0.4)
save_raw("rain", loop(hp(lp(N(4.0), 5200), 700)), 0.35)
print("ok", len(os.listdir(OUT)))
# thunder + jukebox tracks
d = 4.0; save("thunder", mix(d, (0, hp(N(0.25), 1500) * env(0.25, 14) * 0.8), (0.03, lp(lp(N(d - .1), 170 + 500 * np.exp(-T(d - .1) * 3)), 260) * env(d - .1, 1.1) * (0.6 + 0.4 * np.sin(T(d - .1) * 9) * np.sin(T(d - .1) * 2.3)) * 9)), 0.9)
def song(name, bpm, chords, bass, lead, wave_, swing=0.0):
    b = 60 / bpm; L = b * 32; y = np.zeros(int(SR * L) + SR)
    def put(t, x, g):
        i = int(t * SR); n = min(len(x), len(y) - i); y[i:i + n] += x[:n] * g
    hz = lambda m: 440 * 2 ** ((m - 69) / 12)
    kick = sin(0.22, 48 + 120 * np.exp(-T(0.22) * 34)) * env(0.22, 13); sn = hp(N(0.16), 1400) * env(0.16, 24); hat = hp(N(0.04), 6000) * env(0.04, 90)
    for q in range(32):
        c = chords[q // 4 % len(chords)]
        if q % 2 == 0:
            for m in c: put(q * b, sum(np.sin(2 * np.pi * hz(m) * k * T(b * 1.9) * (1 + 0.0015 * (k - 1))) / k ** 1.6 for k in (1, 2, 3)) * np.minimum(1, T(b * 1.9) * 30) * env(b * 1.9, 1.6), 0.085)
        for e, m in enumerate(bass[q % len(bass)]):
            if m is not None: put((q + e * 0.5) * b, wave_(hz(c[0] - 24 + m), b * 0.48) * env(b * 0.48, 5), 0.30)
        m = lead[q % len(lead)]
        if m is not None: put((q + (0.5 if q % 3 == 2 else 0)) * b, (np.sin(2 * np.pi * hz(m) * T(b * 0.9) + 0.25 * np.sin(2 * np.pi * 5.5 * T(b * 0.9)))) * np.minimum(1, T(b * 0.9) * 60) * env(b * 0.9, 3.2), 0.16)
        put(q * b, kick, 0.75 if q % 4 in (0, 2) else 0.0); put(q * b, sn, 0.30 if q % 4 in (1, 3) else 0.0)
        for e in (0, 0.5 + swing): put((q + e) * b, hat, 0.10)
    n = int(SR * L); y[:len(y) - n] += y[n:]; save_raw(name, np.tanh(y[:n] * 0.9), 0.55)
sq = lambda f, d: np.tanh(np.sin(2 * np.pi * f * T(d)) * 2.2); tri = lambda f, d: np.sin(2 * np.pi * f * T(d)) + 0.12 * np.sin(6 * np.pi * f * T(d))
song("tune1", 112, [(57, 60, 64), (53, 57, 60), (48, 52, 55), (55, 59, 62)], [(0, 12), (0, None), (7, 12), (0, 7)], [76, None, 72, 74, 76, 79, None, 74, 72, None, 69, 72, 74, None, 71, None], sq)
song("tune2", 134, [(52, 55, 59), (52, 55, 59), (57, 60, 64), (55, 59, 62)], [(0, 0), (12, 0), (0, 3), (5, 7)], [None, 71, 74, 76, None, 79, 76, None, 74, 76, 71, None, None, 67, 69, 71], sq)
song("tune3", 78, [(50, 53, 57, 60), (55, 58, 62, 65), (48, 52, 55, 59), (57, 61, 64, 67)], [(0, None), (7, 0), (0, None), (5, 7)], [69, 72, None, 74, None, 72, 69, None, 67, None, 65, 67, 64, None, None, None], tri, 0.14)
