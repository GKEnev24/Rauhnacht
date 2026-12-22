"""Composes and synthesises every sound in the game.

"The Lamplighter's Carol" is an original tune in D major, 3/4. Its first six notes are the
melody of the music box and the answer to the bell puzzle, and every track is built from it.

Run:  python tools/make_audio.py            writes .wav files to .tools/tmp/audio
      blender -b -P tools/blender/encode_audio.py   encodes them to game/assets/audio/*.ogg
"""
import sys
import wave
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parent.parent / ".tools" / "tmp" / "audio"
TAU = 2 * np.pi

# --- helpers -----------------------------------------------------------------


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


def t_(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec, seed):
    return np.random.default_rng(seed).standard_normal(int(sec * SR))


def band(x, lo=None, hi=None, order=2):
    if lo and hi:
        return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)
    return sosfilt(butter(order, lo or hi, "high" if lo else "low", fs=SR, output="sos"), x)


def env(n, a, r):
    """Attack / release envelope in seconds over n samples."""
    e = np.ones(n)
    a, r = min(int(a * SR), n), min(int(r * SR), n)
    if a:
        e[:a] = np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    if r:
        e[n - r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    return e


@lru_cache(None)
def impulse(sec, bright, seed=5):
    rng = np.random.default_rng(seed)
    t = t_(sec)
    ir = rng.standard_normal((len(t), 2)) * np.exp(-6.2 * t / sec)[:, None]
    ir = sosfilt(butter(1, bright, "low", fs=SR, output="sos"), ir, axis=0)
    ir[: int(.012 * SR)] *= np.linspace(0, 1, int(.012 * SR))[:, None]
    return ir / np.sqrt((ir**2).sum(0))


def reverb(x, sec=2.6, wet=.3, bright=4200):
    ir = impulse(sec, bright)
    if x.ndim == 1:
        x = np.stack([x, x], 1)
    w = np.stack([fftconvolve(x[:, c], ir[:, c]) for c in (0, 1)], 1)
    w[: len(x)] += x / wet * 1.0
    return w * wet


def loop_wrap(x, n):
    """Fold everything after sample n back onto the start, so tails cross the loop point."""
    out = x[:n].copy()
    rest = x[n:]
    while len(rest):
        m = min(len(rest), n)
        out[:m] += rest[:m]
        rest = rest[n:]
    return out


def write(name, x, peak=.85):
    OUT.mkdir(parents=True, exist_ok=True)
    x = np.asarray(x, float)
    x = x / (np.abs(x).max() + 1e-9) * peak
    data = (x * 32767).astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1 if x.ndim == 1 else 2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# --- instruments: fn(midi, seconds) -> mono samples ----------------------------


def partials(f, sec, spec, attack=.002):
    t = t_(sec)
    y = sum(a * np.sin(TAU * f * k * t + i) * np.exp(-t * d) for i, (k, a, d) in enumerate(spec) if f * k < 16000)
    return y * env(len(t), attack, .03)


@lru_cache(None)
def musicbox(m, sec=0):
    f = hz(m)
    y = partials(f, 2.6, [(1, 1, 2.2), (2.0, .22, 3.5), (3.01, .30, 5), (5.42, .16, 9), (8.9, .06, 16)])
    n = int(.012 * SR)
    y[:n] += band(noise(.012, m), 3000) * .10 * np.linspace(1, 0, n)
    return y * .5


@lru_cache(None)
def celesta(m, sec=0):
    return partials(hz(m), 2.2, [(1, 1, 2.8), (4, .25, 6), (2, .10, 4), (10.1, .03, 14)], .004) * .5


@lru_cache(None)
def harp(m, sec=0):
    f = hz(m)
    d = 1.1 + f / 500
    y = partials(f, 3.0, [(k * (1 + .00012 * k * k), 1 / k**1.45, d * (1 + .38 * k)) for k in range(1, 12)], .003)
    return y * .55


@lru_cache(None)
def bell(m, sec=0):
    s = (72 - m) / 24 + 1
    return partials(hz(m), 6.0, [(.5, .45, .55 / s), (1, 1, .8 / s), (1.19, .5, 1.1 / s), (1.5, .28, 1.4 / s), (2, .7, 1.5 / s),
                                 (2.51, .22, 2.6 / s), (2.66, .18, 2.9 / s), (3.01, .22, 3.4 / s), (4.16, .14, 5 / s), (5.4, .08, 8 / s), (6.8, .05, 11)], .002) * .4


def _ensemble(m, sec, harmonics, a, r, voices=5, det=.0035, vib=.0025, seed=0):
    f = hz(m)
    n = int((sec + r) * SR)
    t = np.arange(n) / SR
    rng = np.random.default_rng(int(m * 10) + seed)
    y = np.zeros(n)
    for _ in range(voices):
        ph = TAU * f * (1 + rng.uniform(-det, det)) * t + vib * f / 5.2 * np.sin(TAU * rng.uniform(4.6, 5.7) * t + rng.random() * 6) * np.minimum(1, t * 1.5)
        o = rng.random() * 6
        for k, amp in harmonics:
            if f * k < 12000:
                y += amp * np.sin(ph * k + o * k)
    return y / voices * env(n, a, r)


@lru_cache(None)
def strings(m, sec):
    f = hz(m)
    H = [(k, (1 / k) / (1 + (f * k / 2100) ** 2)) for k in range(1, 15)]
    return _ensemble(m, sec, H, min(.35, sec * .4), .5) * .42


@lru_cache(None)
def lowstr(m, sec):
    f = hz(m)
    H = [(k, (1 / k) / (1 + (f * k / 900) ** 2)) for k in range(1, 18)]
    return _ensemble(m, sec, H, min(.08, sec * .3), .22, 4, .003) * .5


@lru_cache(None)
def choir(m, sec):
    f = hz(m)
    form = lambda x: .05 + np.exp(-((x - 620) / 160) ** 2) + .55 * np.exp(-((x - 1080) / 190) ** 2) + .16 * np.exp(-((x - 2650) / 330) ** 2)
    H = [(k, form(f * k) / k**.35) for k in range(1, 18)]
    return _ensemble(m, sec, H, min(.45, sec * .4), .7, 6, .005, .004, 3) * .42


@lru_cache(None)
def flute(m, sec):
    H = [(1, 1), (2, .22), (3, .10), (4, .03)]
    y = _ensemble(m, sec, H, .07, .14, 1, .0, .004, 9) * .42
    br = band(noise(len(y) / SR + .01, int(m)), hz(m) * .9, min(hz(m) * 2.4, 15000))[: len(y)]
    return y + br * env(len(y), .05, .14) * .035


@lru_cache(None)
def drum(m=0, sec=0):
    t = t_(1.4)
    y = np.sin(TAU * (46 * t + 34 * (1 - np.exp(-t * 26)) / 26)) * np.exp(-t * 4.2)
    return y + band(noise(1.4, 3), hi=420) * np.exp(-t * 26) * .7


@lru_cache(None)
def jingle(m=0, sec=0):
    rng = np.random.default_rng(m)
    t = t_(.42)
    y = np.zeros(len(t))
    for _ in range(12):
        f, d = rng.uniform(5200, 11500), int(rng.uniform(0, .028) * SR)
        g = np.sin(TAU * f * t + rng.random() * 6) * np.exp(-t * rng.uniform(13, 26))
        y[d:] += g[: len(t) - d] * rng.uniform(.3, 1)
    return y * .05


class Mix:
    def __init__(self, bpm, beats, tail=6.0):
        self.spb = 60 / bpm
        self.n = int(beats * self.spb * SR)
        self.buf = np.zeros((self.n + int(tail * SR), 2))

    def add(self, inst, beat, m, dur=1.0, gain=1.0, pan=0.0):
        y = inst(m, round(dur * self.spb, 3))
        i = int(beat * self.spb * SR)
        y = y[: max(0, len(self.buf) - i)]
        a = (pan + 1) * np.pi / 4
        self.buf[i : i + len(y), 0] += y * gain * np.cos(a)
        self.buf[i : i + len(y), 1] += y * gain * np.sin(a)

    def loop(self, sec=3.0, wet=.3, bright=4500):
        return loop_wrap(reverb(self.buf, sec, wet, bright), self.n)


# --- the carol -------------------------------------------------------------------

D, E, Fs, G, A, B, Cs2, D2 = 62, 64, 66, 67, 69, 71, 73, 74
MOTIF = [(Fs, 1), (A, 1), (B, 1), (A, 2), (Fs, 1), (D, 3)]
CAROL = MOTIF + [
    (E, 1), (Fs, 1), (G, 1), (A, 2), (Fs, 1), (E, 3),
    (Fs, 1), (A, 1), (B, 1), (D2, 2), (B, 1), (A, 2), (Fs, 1), (G, 1), (Fs, 1), (E, 1), (D, 3), (None, 3),
    (B, 2), (Cs2, 1), (D2, 2), (A, 1), (B, 1), (A, 1), (G, 1), (Fs, 3),
    (G, 2), (A, 1), (B, 2), (G, 1), (A, 3), (A, 1), (G, 1), (E, 1),
    (Fs, 1), (A, 1), (B, 1), (A, 2), (Fs, 1), (E, 1.5), (Fs, .5), (E, 1), (D, 3),
]
CH = {"D": (38, 62, 66, 69), "Bm": (35, 62, 66, 71), "G": (43, 62, 67, 71), "Em": (40, 64, 67, 71), "A": (33, 61, 64, 69), "A7": (33, 61, 67, 69), "D/F": (42, 62, 66, 69), "Fm": (42, 61, 66, 69)}
BARS = "D D Bm Em D A D G D Em D D G D G D/F Em G A A7 D Bm A D".split()
BEATS = len(BARS) * 3


def tune(mix, inst, gain, start=0, shift=0, legato=1.0, pan=0.0, notes=CAROL):
    b = start
    for m, d in notes:
        if m:
            mix.add(inst, b, m + shift, d * legato, gain, pan)
        b += d
    return b


def title():
    x = Mix(80, BEATS)
    tune(x, musicbox, .75, shift=12, pan=.12)
    for i, c in enumerate(BARS):
        r, *v = CH[c]
        x.add(harp, i * 3, r + 12, 3, .5, -.2)
        for k, m in enumerate((v[0], v[1], v[2], v[1])):
            x.add(harp, i * 3 + .75 * k + .0, m, 1, .20, -.3 + .2 * k)
        for m in v:
            x.add(strings, i * 3, m - 12, 3, .13, (m % 5 - 2) * .2)
        if i >= 12:
            x.add(choir, i * 3, v[1], 3, .11)
    return "music_title", x.loop(3.6, .34)


def village_dark():
    x = Mix(66, 72)
    prog = ["Bm", "G", "Em", "Fm", "Bm", "G", "Em", "A"] * 3
    for i, c in enumerate(prog):
        r, *v = CH[c]
        x.add(harp, i * 3, r + 12, 3, .42, -.2)
        for k, m in enumerate((v[1], v[2], v[0] + 12)):
            x.add(harp, i * 3 + .5 + k * .75, m, 1, .16, .3 - k * .2)
        for m in v:
            x.add(strings, i * 3, m - 12, 3, .13, (m % 5 - 2) * .22)
    # Broken pieces of the carol, as if half remembered
    for start, sl in ((3, slice(0, 3)), (15, slice(3, 6)), (27, slice(0, 6)), (45, slice(6, 11)), (60, slice(0, 4))):
        tune(x, celesta, .30, start, 12, notes=CAROL[sl], pan=.25)
    return "music_village", x.loop(4.2, .42, 3200)


def village_light():
    x = Mix(104, BEATS)
    tune(x, flute, .40, shift=12, legato=.95, pan=.1)
    tune(x, celesta, .22, shift=24, pan=-.2)
    for i, c in enumerate(BARS):
        r, *v = CH[c]
        x.add(harp, i * 3, r + 12, 1, .6, -.1)
        x.add(lowstr, i * 3, r + 12, .8, .30)
        for b in (1, 2):
            for m in v:
                x.add(harp, i * 3 + b, m, 1, .17, (m % 5 - 2) * .25)
        for m in v:
            x.add(strings, i * 3, m, 3, .085, (m % 5 - 2) * .25)
        for k in range(6):
            x.add(jingle, i * 3 + k * .5, k + i % 3, 0, .55 if k % 2 == 0 else .28, .35)
    return "music_village_light", x.loop(2.6, .28)


def forest():
    x = Mix(58, 60)
    prog = ["Bm", "Em", "G", "Fm", "Bm", "D", "Em", "Fm", "G", "Bm"] * 2
    for i, c in enumerate(prog):
        r, *v = CH[c]
        for m in v:
            x.add(choir, i * 3, m - (12 if i % 2 else 0), 3, .10, (m % 5 - 2) * .3)
        x.add(lowstr, i * 3, r + 12, 3, .16)
        for k in range(4):
            x.add(celesta, i * 3 + k * .75, v[(k * 2 + i) % 3] + 12, 1, .17 - .03 * k, (-1) ** k * .45)
    tune(x, flute, .17, 12, 0, notes=MOTIF, pan=-.4)
    tune(x, flute, .17, 39, 0, notes=CAROL[6:11], pan=.4)
    return "music_forest", x.loop(4.6, .45, 3000)


def lake():
    x = Mix(54, 54)
    prog = ["G", "D", "Em", "Bm", "G", "A", "D", "Bm", "Em"] * 2
    for i, c in enumerate(prog):
        r, *v = CH[c]
        for m in v:
            x.add(strings, i * 3, m, 3, .085, (m % 5 - 2) * .35)
            x.add(choir, i * 3, m + 12, 3, .035, (m % 5 - 2) * -.35)
        x.add(harp, i * 3, r + 12, 3, .30)
    rng = np.random.default_rng(4)
    for i in range(40):
        c = CH[prog[int(i * 54 / 40 // 3)]]
        x.add(musicbox, i * 54 / 40 + rng.uniform(-.2, .2), c[1 + rng.integers(3)] + 24, 1, rng.uniform(.03, .10), rng.uniform(-.8, .8))
    return "music_lake", x.loop(5.0, .5, 5200)


def mountain():
    x = Mix(132, 96)
    prog = ["Bm", "Bm", "G", "G", "Em", "Em", "Fm", "Fm"] * 4
    for i, c in enumerate(prog):
        r, *v = CH[c]
        up = i // 8
        for k, m in enumerate((0, 12, 7, 12, 0, 12)):
            x.add(lowstr, i * 3 + k * .5, r + 12 + m, .42, .40 if k in (0, 3) else .22, -.25)
        x.add(drum, i * 3, 0, 0, .75)
        if up:
            x.add(drum, i * 3 + 1.5, 0, 0, .35)
        if i % 2 == 1:
            x.add(drum, i * 3 + 2.5, 0, 0, .5)
        for m in v:
            x.add(strings, i * 3, m, 3, .10 + .02 * up, (m % 5 - 2) * .25)
            if up > 1:
                x.add(choir, i * 3, m, 3, .11, (m % 5 - 2) * -.25)
    b = 48
    for m, d in CAROL[:11]:  # the carol in minor, struggling against the storm
        mm = {Fs: Fs, A: A, B: B, D: 59, E: E, G: G}[m]
        x.add(strings, b, mm + 12, d * 2, .22, .2)
        b += d * 2
        if b > 90:
            break
    return "music_mountain", x.loop(2.8, .28, 3400)


def hush_theme():
    x = Mix(50, 40)
    for i, c in enumerate(["Bm", "Em", "Bm", "Fm", "G", "Em", "Fm", "Bm", "Em", "Fm"]):
        r, *v = CH[c]
        x.add(lowstr, i * 4, r, 4, .5)
        x.add(lowstr, i * 4, r + 7, 4, .22)
        for m in v:
            x.add(choir, i * 4, m - 12, 4, .16, (m % 5 - 2) * .4)
    tune(x, musicbox, .16, 6, 12, notes=[(m, d * 1.5) for m, d in MOTIF], pan=.3)
    return "music_hush", x.loop(5.5, .55, 2200)


def finale():
    x = Mix(88, BEATS * 2)
    for rep in (0, 1):
        o = rep * BEATS
        tune(x, musicbox if rep == 0 else strings, .55 if rep == 0 else .34, o, 12, pan=.1)
        tune(x, choir, .22 if rep == 0 else .36, o, 0, pan=-.1)
        if rep:
            tune(x, flute, .28, o, 24, pan=.35)
            tune(x, celesta, .26, o, 24, pan=-.35)
        for i, c in enumerate(BARS):
            r, *v = CH[c]
            b = o + i * 3
            x.add(lowstr, b, r + 12, 3, .34)
            for k in range(6):
                x.add(harp, b + k * .5, (v * 2)[k] + (12 if k > 2 else 0), 1, .19, -.5 + k * .2)
            for m in v:
                x.add(strings, b, m, 3, .10 + .05 * rep, (m % 5 - 2) * .3)
                if rep:
                    x.add(choir, b, m, 3, .10, (m % 5 - 2) * -.3)
            if rep:
                x.add(drum, b, 0, 0, .45)
                if i % 4 == 0:
                    x.add(bell, b, v[0], 3, .40, .2)
                for k in range(6):
                    x.add(jingle, b + k * .5, k, 0, .45 if k % 2 == 0 else .22, .4)
    return "music_finale", x.loop(3.6, .32)


# --- sound effects -------------------------------------------------------------------


def layer(*ys):
    """Sum mono arrays of different lengths."""
    out = np.zeros(max(map(len, ys)))
    for y in ys:
        out[: len(y)] += y
    return out


def grains(sec, count, seed, lo, hi, d=.006, shape=lambda t: np.exp(-t * 14)):
    rng = np.random.default_rng(seed)
    y = np.zeros(int(sec * SR) + 4000)
    for _ in range(count):
        i = int(rng.beta(1.2, 2.6) * sec * SR)
        n = int(rng.uniform(.3, 1.4) * d * SR) + 20
        y[i : i + n] += rng.standard_normal(n) * np.hanning(n) * rng.uniform(.2, 1)
    y = band(y, lo, hi)
    return y * shape(np.arange(len(y)) / SR)


def steps():
    out = []
    for i in range(5):
        heel = grains(.22, 130, 10 + i, 900, 7500)
        body = grains(.16, 50, 30 + i, 180, 900, .012) * .6
        toe = np.pad(grains(.16, 70, 50 + i, 1500, 9000) * .5, (int(.07 * SR), 0))
        out.append((f"step_snow_{i}", layer(heel, body, toe), .5))
        t = t_(.16)
        w = np.sin(TAU * (150 + 14 * i) * t) * np.exp(-t * 42) + .5 * np.sin(TAU * (390 + 30 * i) * t) * np.exp(-t * 70) + band(noise(.16, 70 + i), 300, 2600) * np.exp(-t * 80) * .4
        out.append((f"step_wood_{i}", w, .45))
        c = band(noise(.14, 90 + i), 2200, 9000) * np.exp(-t_(.14) * 55) + .35 * np.sin(TAU * (1700 + 160 * i) * t_(.14)) * np.exp(-t_(.14) * 60)
        out.append((f"step_ice_{i}", c, .38))
    return out


def wind(name, sec, lo, hi, seed, gust, whistle):
    n = int(sec * SR)
    rng = np.random.default_rng(seed)

    def slow(k):  # periodic control curve, so the loop is seamless
        t = np.arange(n) / n * TAU
        y = sum(np.sin(t * h + rng.random() * 6) / h**.5 for h in range(1, k))
        return (y - y.min()) / np.ptp(y)

    def per(lo, hi):  # periodic band noise
        f = np.fft.rfft(rng.standard_normal(n))
        fr = np.fft.rfftfreq(n, 1 / SR)
        return np.fft.irfft(f * np.exp(-(np.log((fr + 1) / np.sqrt(lo * hi)) / np.log(hi / lo) * 2) ** 2), n)

    ch = []
    g = slow(gust)
    for _ in range(2):
        y = per(lo, hi) * (.35 + .65 * g) + per(lo * 3, hi * 2.2) * g**2 * .5
        for f in (560, 830):
            y = y + per(f * .985, f * 1.015) * slow(gust + 3) ** 3 * whistle
        ch.append(y)
    return (name, np.stack(ch, 1), .6)


def fire():
    n = 8 * SR
    rng = np.random.default_rng(8)
    y = band(rng.standard_normal(n), 60, 420) * .22
    for _ in range(150):
        i = rng.integers(0, n - 3000)
        k = rng.integers(60, 700)
        y[i : i + k] += rng.standard_normal(k) * np.exp(-np.arange(k) / k * 6) * rng.uniform(.1, 1.3)
    f = int(.2 * SR)
    y[:f] = y[:f] * np.linspace(0, 1, f) + y[-f:] * np.linspace(1, 0, f)
    return ("loop_fire", y[:-f], .5)


def gliss(notes, inst, gap, gain=1.0, tail=2.2):
    y = np.zeros(int((gap * len(notes) + 3.4 + tail) * SR))
    for i, m in enumerate(notes):
        v = inst(m, .4)
        k = int(i * gap * SR)
        v = v[: len(y) - k]
        y[k : k + len(v)] += v * gain
    return reverb(y, tail, .35, 6000)


def sfx():
    out = steps()
    out += [wind("loop_wind", 16, 130, 620, 1, 6, .5), wind("loop_blizzard", 14, 190, 1500, 2, 11, .75), fire()]
    # Lantern and lamps
    t = t_(1.0)
    whoosh = band(noise(1.0, 5), 250, 2400) * np.minimum(1, t * 22) * np.exp(-t * 6)
    chime = gliss([D + 12, A + 12, D + 24], celesta, .07)
    y = chime * .9
    y[: len(whoosh)] += whoosh[:, None] * .55
    out.append(("lamp_light", y, .7))
    t = t_(1.5)
    burst = band(noise(1.5, 6), 160, 3800) * np.minimum(1, t * 40) * np.exp(-t * 4.2) + np.sin(TAU * (90 * t + 160 * (1 - np.exp(-t * 5)) / 5)) * np.exp(-t * 4) * 1.2
    out.append(("flare", reverb(burst, 1.6, .3), .75))
    # The four chapel bells, tuned to the motif
    for i, m in enumerate((D, Fs, A, B)):
        out.append((f"bell_{i}", reverb(bell(m), 3.0, .26), .75))
    y = np.zeros(int(9.5 * SR))
    b = 0
    for m, d in MOTIF:
        v = musicbox(m + 12)
        i = int(b * .62 * SR)
        y[i : i + len(v)] += v[: len(y) - i]
        b += d
    out.append(("musicbox_motif", reverb(y, 1.8, .22), .7))
    out.append(("pickup_star", gliss([A + 12, B + 12, D + 24, Fs + 24], musicbox, .075), .6))
    y = np.zeros(int(1.1 * SR))
    for i, g in ((0, 1), (.09, .7), (.2, .9), (.31, .5), (.45, .35)):
        v = jingle(int(i * 100))
        k = int(i * SR)
        y[k : k + len(v)] += v * g
    out.append(("jingle", reverb(y, 1.4, .2, 9000), .6))
    out.append(("chapter", gliss([D, A, D + 12, Fs + 12, A + 12, D + 24], harp, .13, tail=3), .6))
    out.append(("quest", gliss([A + 12, D + 24], celesta, .11), .5))
    # Hush creatures
    n = int(6 * SR)
    t = np.arange(n) / SR
    breath = sum(band(noise(6, 20 + i), f, f * 1.25) * (0.5 + .5 * np.sin(TAU * (i + 1) * t / 6 + i)) ** 2 for i, f in enumerate((420, 700, 1150, 1900)))
    f = int(.3 * SR)
    breath[:f] = breath[:f] * np.linspace(0, 1, f) + breath[-f:] * np.linspace(1, 0, f)
    out.append(("loop_wisp", breath[:-f], .5))
    t = t_(1.3)
    out.append(("wisp_fade", reverb(band(noise(1.3, 41), 900, 5200) * np.exp(-t * 4) * np.minimum(1, t * 30) + .3 * np.sin(TAU * (900 * t - 230 * t * t)) * np.exp(-t * 4), 2.2, .4), .5))
    t = t_(3.6)
    roar = band(noise(3.6, 42), 50, 330) * np.sin(np.pi * t / 3.6) ** .6 * 1.5 + sum(np.sin(TAU * f * t + 2.2 * np.sin(TAU * 1.7 * t)) for f in (55, 58.3, 82.6)) * np.sin(np.pi * t / 3.6) * .5
    out.append(("hush_rise", reverb(roar, 3.5, .45, 1800), .8))
    # Ice
    def crack(seed, k, sec):
        y = grains(sec, k, seed, 1200, 9500, .004, lambda t: np.exp(-t * 7))
        t = np.arange(len(y)) / SR
        return y + .5 * np.sin(TAU * (2400 * np.exp(-t * 9) + 260) * t) * np.exp(-t * 11)
    out += [("ice_crack_0", reverb(crack(60, 26, .35), 2.4, .3), .55), ("ice_crack_1", reverb(crack(61, 34, .45), 2.4, .3), .55),
            ("ice_break", reverb(layer(crack(62, 170, .9), np.pad(band(noise(.9, 63), 120, 900) * np.exp(-t_(.9) * 5), (6000, 0)) * .9), 1.8, .3), .8)]
    # Interface
    out.append(("ui_move", celesta(A + 12)[: SR // 3] * np.exp(-np.arange(SR // 3) / SR * 14), .25))
    out.append(("ui_select", gliss([D + 12, A + 12], celesta, .06, tail=1.0), .4))
    t = t_(.4)
    out.append(("page", band(noise(.4, 77), 1500, 8000) * np.sin(np.pi * t / .4) ** 2 * (1 + .6 * np.sin(TAU * 23 * t)), .4))
    # Speech: short vowels, pitched per character in the game
    for i, (f1, f2) in enumerate(((700, 1150), (430, 1900), (480, 850), (330, 2250), (560, 1500))):
        n = int(.105 * SR)
        t = np.arange(n) / SR
        f0 = 200 * (1 + .05 * np.sin(np.pi * t / .105))
        ph = TAU * np.cumsum(f0) / SR
        amp = lambda f: np.exp(-((f - f1) / 170) ** 2) + .6 * np.exp(-((f - f2) / 230) ** 2) + .02
        y = sum(amp(200 * k) * np.sin(k * ph) for k in range(1, 22))
        out.append((f"voice_{i}", y * env(n, .012, .05), .5))
    t = t_(.8)
    out.append(("snort", band(noise(.8, 80), 180, 1500) * (np.exp(-((t - .12) / .06) ** 2) + .8 * np.exp(-((t - .42) / .11) ** 2)) * (1 + .7 * np.sin(TAU * 31 * t)), .5))
    # The tree and beacon waking up
    y = gliss([D - 12, A - 12, D, Fs, A, D2, Fs + 12, A + 12, D + 24, Fs + 24, A + 24], celesta, .11, tail=4)
    for m in (D - 12, A - 12, D, Fs, A, D2):
        v = choir(m, 4.0)
        y[: len(v)] += (v * .5)[: len(y), None]
    out.append(("great_light", y, .85))
    return out


TRACKS = [title, village_dark, village_light, forest, lake, mountain, hush_theme, finale]


def _track(i):
    name, x = TRACKS[i]()
    write(name, x)
    return f"{name} {len(x) / SR:.1f}s"


if __name__ == "__main__":
    with ProcessPoolExecutor(5) as ex:
        jobs = [ex.submit(_track, i) for i in range(len(TRACKS))]
        for n, x, p in sfx():
            write(n, x, p)
        for j in jobs:
            print("music", j.result())
