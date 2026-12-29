"""Composes and synthesises all music and sound effects of Rauhnacht. Nothing is sampled; every sound is computed here.

One tune runs through the score: Liesl's lullaby. Slow and in minor it is the title, broken up it drives the fights, in major it ends the story.

python tools/make_audio.py [names...]    writes Ogg files to game/assets/audio (numpy, scipy; soundfile for encoding)
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
TAU = 2 * np.pi
THEME = [(62, 1), (69, 2), (70, 1), (69, 1), (67, 1), (65, 1), (64, 1), (62, 1), (64, 3), (62, 1), (69, 2), (72, 1), (70, 1), (69, 1), (67, 1), (65, 1), (64, 1), (62, 3)]
MAJOR = [(62, 1), (69, 2), (71, 1), (69, 1), (67, 1), (66, 1), (64, 1), (62, 1), (64, 3), (62, 1), (69, 2), (74, 1), (71, 1), (69, 1), (67, 1), (66, 1), (64, 1), (62, 3)]


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


def T(s):
    return np.arange(int(s * SR)) / SR


def noise(s, seed=1):
    return np.random.default_rng(seed).standard_normal(int(s * SR))


def band(x, lo=None, hi=None, order=2):
    kind, f = ("band", [lo, hi]) if lo and hi else ("high", lo) if lo else ("low", hi)
    return sosfilt(butter(order, f, kind, fs=SR, output="sos"), x, axis=0)


def env(n, a, r):
    e = np.ones(n)
    a, r = min(int(a * SR), n), min(int(r * SR), n)
    if a:
        e[:a] = np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    if r:
        e[n - r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    return e


@lru_cache(None)
def room(sec, dark, seed=5):
    t = T(sec)
    ir = np.random.default_rng(seed).standard_normal((len(t), 2)) * np.exp(-6.5 * t / sec)[:, None]
    ir = band(ir, None, dark, 1)
    ir[:int(.014 * SR)] *= np.linspace(0, 1, int(.014 * SR))[:, None]
    return ir / np.sqrt((ir ** 2).sum(0))


def reverb(x, sec=2.8, wet=.3, dark=3800):
    x = np.stack([x, x], 1) if x.ndim == 1 else x
    ir = room(sec, dark)
    w = np.stack([fftconvolve(x[:, c], ir[:, c]) for c in (0, 1)], 1) * wet
    w[:len(x)] += x
    return w


# ---- Instruments ----

@lru_cache(None)
def wave(kind, top):
    p = np.arange(4096) / 4096 * TAU
    y = np.zeros(4096)
    for k in range(1, max(top, 1) + 1):
        a = {"saw": 1 / k, "reed": (1 if k % 2 else .55) / k ** .75, "soft": 1 / k ** 1.8}[kind]
        y += a * np.sin(p * k + k * k * .3)
    return y / np.abs(y).max()


def osc(f, kind="saw", bright=9000):
    f = np.asarray(f, float)
    ph = np.cumsum(f / SR) * 4096
    w = wave(kind, int(min(bright, 15000) / f.mean()))
    i = ph.astype(int)
    fr = ph - i
    return w[i % 4096] * (1 - fr) + w[(i + 1) % 4096] * fr


def bowed(m, s, voices=5, a=.18, r=.35, bright=3400, vib=.0045, seed=0, trem=0, grit=.02):
    """A section of strings."""
    t = T(s + r)
    rng = np.random.default_rng(seed + int(m * 7))
    y = np.zeros(len(t))
    for v in range(voices):
        d = rng.normal(0, .0032)
        y += osc(hz(m) * (1 + d + vib * np.sin(TAU * (5 + rng.normal(0, .4)) * t + rng.uniform(0, 6)) * np.minimum(t / .5, 1)), "saw", bright)
    y = band(y / voices, 60, bright)
    y = y + .7 * band(y, 380, 640) + .5 * band(y, 1100, 1700)
    y += grit * band(rng.standard_normal(len(t)), 1800, 6000)
    if trem:
        y *= .55 + .45 * np.abs(np.sin(np.pi * trem * t + .3 * np.sin(t * 7)))
    return y * env(len(t), a, r) * .5


def spic(m, s=.16, bright=4200, seed=0):
    y = bowed(m, s, 4, .006, .10, bright, 0, seed, 0, .10)
    return y * np.exp(-T(len(y) / SR + .001)[:len(y)] * 9) * 1.7


def pluck(m, s=2.6, bright=.5, seed=0):
    f = hz(m)
    n = int(SR / f - .5)
    x = np.zeros(int(s * SR))
    x[:n] = band(np.random.default_rng(seed + int(m)).uniform(-1, 1, n + 60), None, 2000 + 9000 * bright)[60:60 + n]
    a = np.zeros(n + 2)
    a[0], a[n], a[n + 1] = 1, -.4985 * (.9995 if f < 300 else .998), -.4985 * (.9995 if f < 300 else .998)
    return lfilter([1], a, x) * env(len(x), 0, .1) * .7


def choir(m, s, vowel="a", voices=7, a=.7, r=1.1, seed=0):
    F = {"a": [(680, 90, 1), (1080, 110, .6), (2600, 200, .25)], "o": [(420, 80, 1), (780, 100, .45), (2500, 200, .12)], "u": [(320, 70, 1), (680, 90, .25), (2300, 200, .06)]}[vowel]
    t = T(s + r)
    rng = np.random.default_rng(seed + int(m * 3))
    y = np.zeros(len(t))
    for v in range(voices):
        y += osc(hz(m) * (1 + rng.normal(0, .005) + .007 * np.sin(TAU * rng.uniform(4.4, 5.9) * t + rng.uniform(0, 6))), "saw", 6000)
    y = y / voices + .05 * rng.standard_normal(len(t))
    y = sum(band(y, f - b, f + b) * g for f, b, g in F) * 3.2 + .10 * band(y, None, 300)
    return y * env(len(t), a, r) * .6


def brass(m, s, a=.05, r=.25, force=1.0, seed=0):
    t = T(s + r)
    rng = np.random.default_rng(seed + int(m))
    y = sum(osc(hz(m) * (1 + rng.normal(0, .0025) + .002 * np.sin(TAU * 4.7 * t)), "reed", 5200) for _ in range(3)) / 3
    e = env(len(t), a, r)
    lo, hi = band(y, None, 420), band(y, 420, 3600)
    return (lo + hi * force * e ** 2 * (.55 + .45 * np.exp(-t * 2.2))) * e * .8


def drum(f=52, s=1.2, snap=.4, seed=0):
    t = T(s)
    y = np.sin(TAU * np.cumsum(f * (1 + 1.6 * np.exp(-t * 34))) / SR) * np.exp(-t * 4.2 / s * 1.3)
    y += .35 * np.sin(TAU * f * 1.62 * t) * np.exp(-t * 11)
    n = noise(s, seed + 3)
    y += snap * band(n, 180, 1900) * np.exp(-t * 42) + .10 * band(n, 40, 260) * np.exp(-t * 9)
    return np.tanh(y * 1.5) * .8


def stick(f=900, s=.12, seed=0):
    t = T(s)
    return (np.sin(TAU * f * t) * np.exp(-t * 70) + .6 * band(noise(s, seed), 1200, 7000) * np.exp(-t * 95)) * .5


def cowbell(f, s=.8, seed=0):
    t = T(s)
    rng = np.random.default_rng(seed)
    y = sum(a * np.sin(TAU * f * k * t + rng.uniform(0, 6)) * np.exp(-t * d) for k, a, d in ((1, 1, 7), (1.51, .8, 9), (2.32, .5, 12), (3.17, .4, 16), (4.6, .25, 22)))
    return y * env(len(t), .001, .05) * .35


def chainhit(s=.5, seed=0, dens=14):
    rng = np.random.default_rng(seed)
    y = np.zeros(int(s * SR))
    for _ in range(dens):
        p = cowbell(rng.uniform(1500, 4200), .16, int(rng.integers(1e6))) * rng.uniform(.3, 1)
        i = int(rng.uniform(0, s - .18) * SR)
        y[i:i + len(p)] += p[:len(y) - i]
    return y * .8


def bell(m, s=7.0, seed=0):
    """A church bell: hum, prime, minor third, fifth, nominal."""
    t, f = T(s), hz(m)
    y = sum(a * np.sin(TAU * f * k * (1 + b) * t + q) * np.exp(-t * d) for k, a, d, b, q in ((.5, .7, .45, 0, 0), (1, .8, .7, .001, 1), (1.19, .75, .9, 0, 2), (1.5, .3, 1.2, 0, 1), (2, 1, 1.1, .0015, 0), (2.003, .5, 1.3, 0, 2), (2.52, .3, 2, 0, 1), (3.01, .35, 2.4, 0, 0), (4.1, .25, 3.6, 0, 2), (5.4, .16, 5, 0, 0), (6.8, .10, 8, 0, 1)))
    y[:int(.03 * SR)] += band(noise(.03, seed), 800, 7000) * .5 * np.linspace(1, 0, int(.03 * SR))
    return y * env(len(t), .002, 1.0) * .28


def scrape(s, f=700, seed=0):
    """Bowed metal: slow, unstable, wrong."""
    t = T(s)
    rng = np.random.default_rng(seed)
    y = np.zeros(len(t))
    for k in range(6):
        fr = f * (1 + k * .377) * (1 + .02 * np.sin(TAU * rng.uniform(.1, .5) * t + rng.uniform(0, 6)))
        y += np.sin(TAU * np.cumsum(fr) / SR) * np.clip(np.sin(TAU * rng.uniform(.06, .2) * t + rng.uniform(0, 6)), 0, 1) / (k + 1.5)
    return y * env(len(t), s * .35, s * .4) * .35


def drone(m, s, seed=0, dark=420):
    t = T(s)
    rng = np.random.default_rng(seed)
    y = sum(osc(hz(m) * (1 + rng.normal(0, .002) + .0015 * np.sin(TAU * rng.uniform(.05, .2) * t + rng.uniform(0, 6))), "saw", 2600) for _ in range(4)) / 4
    y += .5 * np.sin(TAU * hz(m - 12) * t)
    sw = .75 + .25 * np.sin(TAU * t / 11.3 + seed)
    return (band(y, None, dark) + .12 * band(y, dark, 1500) * sw) * sw * .8


# ---- The page a track is written on ----

class Score:
    def __init__(self, bpm, bars, beats=4, tail=5.0):
        self.b = 60 / bpm
        self.beats = beats
        self.n = int(round(bars * beats * self.b * SR))
        self.dry = np.zeros((self.n + int(tail * SR), 2))
        self.wet = np.zeros_like(self.dry)

    def put(self, beat, y, vol=.5, pan=0.0, send=.35):
        i = int(beat * self.b * SR) % self.n
        y = y[:len(self.dry) - i]
        g = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * vol * 1.3
        self.dry[i:i + len(y)] += y[:, None] * g
        self.wet[i:i + len(y)] += y[:, None] * g * send

    def line(self, notes, start, f, vol=.5, pan=0.0, shift=0, step=1.0, send=.4, legato=1.0):
        for m, d in notes:
            self.put(start, f(m + shift, d * step * self.b * legato), vol, pan, send)
            start += d * step

    def done(self, name, sec=3.2, dark=3600, loud=.115, squash=1.5, loop=True):
        x = self.dry + reverb(self.wet, sec, 1.0, dark)[:len(self.dry)] - self.wet
        if loop:
            y = x[:self.n].copy()
            rest = x[self.n:]
            y[:len(rest)] += rest[:self.n]
        else:
            y = x
        y = band(y, 28)
        y *= loud / np.sqrt((y ** 2).mean())
        y = np.tanh(y * squash) / squash
        save(name, y * min(1, .94 / np.abs(y).max()))


def save(name, y, quality=.45):
    sys.path[:0] = [str(ROOT / ".tools" / "enc")]
    import soundfile as sf
    out = ROOT / "game" / "assets" / "audio"
    out.mkdir(parents=True, exist_ok=True)
    y = np.asarray(y, "f4")
    with sf.SoundFile(str(out / f"{name}.ogg"), "w", SR, 1 if y.ndim == 1 else 2, format="OGG", subtype="VORBIS", compression_level=1 - quality) as f:
        for i in range(0, len(y), 65536):
            f.write(y[i:i + 65536])


def chords(s, prog, f, vol, span=4, shift=0, spread=.7, send=.5):
    for i, c in enumerate(prog):
        for j, m in enumerate(c):
            s.put(i * span, f(m + shift, span * s.b), vol, (j / max(len(c) - 1, 1) * 2 - 1) * spread, send)


Dm, Bb, Gm, A, C_, F_ = (50, 57, 62, 65), (46, 53, 58, 65), (43, 55, 58, 62), (45, 57, 61, 64), (48, 55, 60, 64), (41, 53, 57, 60)
Eb = (39, 51, 55, 58)


# ---- Music ----

def m_title():
    s = Score(56, 24, 3)
    chords(s, [Dm, Dm, Bb, Bb, Gm, Gm, A, A] * 1 + [Dm, F_, Bb, C_, Gm, A, Dm, Dm] + [Bb, Bb, Gm, Gm, Eb, A, Dm, Dm], lambda m, d: bowed(m, d, 6, .9, 1.4, 1800), .22, 3)
    s.line(THEME, 24, lambda m, d: bowed(m, d, 1, .16, .4, 3600, .008, 5), .42, -.15)
    s.line(THEME, 48, lambda m, d: choir(m, d, "u", 6, .25, .6), .42, .2, 0)
    s.line(THEME, 0, lambda m, d: pluck(m, 3.4, .35), .30, .3, 0, 1, .6)
    for b in (0, 21, 24, 45, 48, 69):
        s.put(b, bell(38 + (b % 2) * 3), .30, -.4, .7)
    s.put(0, drone(38, 77), .22)
    s.done("title", 4.4, 3000, .10)


def m_hearth():
    s = Score(66, 16, 3)
    chords(s, [Dm, Bb, Gm, A, Dm, F_, Gm, Dm] * 2, lambda m, d: bowed(m, d, 4, .7, 1.0, 1500), .15, 3)
    s.line(MAJOR, 0, lambda m, d: pluck(m + 12, 3, .5), .34, .25, 0, 1, .5)
    s.line(THEME, 24, lambda m, d: bowed(m, d, 1, .14, .4, 3000, .008, 9), .32, -.2)
    for i in range(16):
        c = [Dm, Bb, Gm, A, Dm, F_, Gm, Dm][i % 8]
        for j in range(3):
            s.put(i * 3 + j, pluck(c[j + 1], 2.4, .25, j), .20, -.3 + j * .3)
    s.done("hearth", 2.8, 3400, .085)


def m_grief():
    s = Score(48, 16, 3)
    chords(s, [Dm, Dm, Bb, Bb, Gm, Gm, A, A, Dm, F_, Bb, Gm, Eb, A, Dm, Dm], lambda m, d: bowed(m, d, 5, 1.0, 1.6, 1300), .24, 3)
    s.line(THEME, 0, lambda m, d: bowed(m - 5 + 5, d, 1, .2, .5, 2800, .010, 2), .46, -.1, 0, 1, .6)
    s.line(THEME, 24, lambda m, d: bowed(m - 12, d, 2, .25, .6, 2200, .008, 3), .42, .25, 0, 1, .6)
    s.done("grief", 4.0, 2800, .09)


def m_wander():
    s = Score(60, 24)
    s.put(0, drone(38, 97, 1), .26)
    s.put(0, drone(45, 97, 2, 300), .13, .3)
    rng = np.random.default_rng(8)
    for i in range(12):
        s.put(i * 8 + rng.uniform(0, 3), scrape(7, rng.choice([420, 610, 880]), i), .09, rng.uniform(-.9, .9), 1.0)
        s.put(i * 8 + rng.uniform(3, 6), pluck(rng.choice([62, 65, 69, 70, 74]), 4, .3, i), .22, rng.uniform(-.7, .7), .9)
    chords(s, [Dm, Bb, Gm, Dm, Eb, A], lambda m, d: bowed(m, d, 5, 4, 5, 1100), .12, 16)
    s.line(THEME[:9], 32, lambda m, d: bowed(m, d, 1, .3, .6, 2600, .009, 4), .24, -.3, 0, 1.5, .9)
    s.line(THEME[9:], 68, lambda m, d: choir(m, d, "u", 5, .4, .8), .26, .3, 0, 1.5, .9)
    for b in (30, 62, 94):
        s.put(b, drum(44, 2.0, .15), .30, 0, .9)
    s.done("wander", 5.0, 2600, .075)


def m_dread():
    s = Score(50, 16)
    s.put(0, drone(37, 81, 3, 260), .36)
    s.put(0, drone(38, 81, 4, 260), .26, .3)
    for i in range(16):
        s.put(i * 4, drum(38, 1.6, .05, i), .42, 0, .6)
        s.put(i * 4 + .55, drum(36, 1.4, .03, i), .26, 0, .6)
        s.put(i * 4 + 1.3, scrape(5.5, [520, 740, 465, 910][i % 4], i), .15, (-1) ** i * .7, 1.0)
    for i in range(4):
        for j, m in enumerate((62, 63, 68)):
            s.put(i * 16 + 6, bowed(m + (i % 2) * 1, 8, 5, 3.5, 3.0, 2300, .003, j, 11), .10, j * .6 - .6, .8)
    s.done("dread", 4.6, 2300, .085)


def fight(name, bpm, root, prog, bars=16, heavy=1.0, choir_=False, bells=True, theme=0.0, seed=0, five=False):
    beats = 5 if five else 4
    s = Score(bpm, bars, beats, 4)
    rng = np.random.default_rng(seed)
    acc = [0, 3, 6, 8] if five else [0, 3, 6]
    for b in range(bars):
        c = prog[b % len(prog)]
        big = b % 8 >= 4
        for k in range(beats * 2):
            on = k in acc
            m = c[0] - 12 + (12 if k in (3, 7) and b % 2 else 0) + (1 if k == beats * 2 - 1 and b % 4 == 3 else 0)
            s.put(b * beats + k / 2, spic(m + 12, .13, 3800 if on else 2400, k), .46 if on else .27, -.35, .25)
            s.put(b * beats + k / 2, spic(m, .14, 2200, k), .40 if on else .24, .3, .2)
            if big or heavy > 1.1:
                s.put(b * beats + k / 2, spic(c[2 + k % 2] + 12, .10, 5200, k + 9), .17 if on else .10, .5, .4)
        for k, v in ((0, 1.0), (1.5, .55), (3, .8), (3.5, .45)) if not five else ((0, 1.0), (1.5, .6), (3, .9), (4, .6), (4.5, .5)):
            s.put(b * beats + k, drum(50, 1.1, .5, b), .62 * v * heavy, 0, .30)
        if big:
            for k in range(beats * 4):
                s.put(b * beats + k / 4, stick(700 + 200 * (k % 3), .1, k), (.24 if k % 4 == 2 else .10) * heavy, .45, .3)
        if b % 4 == 0:
            s.put(b * beats, drum(36, 2.6, .8, b + 40), .85 * heavy, 0, .7)
            if bells:
                s.put(b * beats, chainhit(.7, b, 18), .26, -.6, .6)
        if bells and b % 2:
            for k in range(3):
                s.put(b * beats + 2 + k * .5, cowbell(rng.choice([410, 467, 523, 349]), .7, k), .14, rng.uniform(-.8, .8), .5)
        if b % 4 in (0, 2):
            for m in (c[0], c[0] + 7, c[0] + 12):
                s.put(b * beats, brass(m, 1.6 * s.b * (1 if b % 4 == 0 else .6), .03, .4, 1.1 * heavy, m), .26 * heavy, .2, .4)
        if big:
            for j, m in enumerate(c[1:]):
                s.put(b * beats, bowed(m + 12, beats * s.b, 5, .05, .3, 4200, .005, j, 0 if heavy < 1.1 else 13), .13, j * .5 - .5, .45)
            if choir_:
                for j, m in enumerate(c[1:]):
                    s.put(b * beats, choir(m, beats * s.b * .92, "a" if b % 2 else "o", 7, .06, .4, j), .27, .5 - j * .5, .6)
    if theme:
        start = 8 * beats
        s.line(THEME, start, lambda m, d: brass(m - 12, d, .05, .2, 1.2), theme, -.1, 0, 32 / 24 if not five else 40 / 24, .5)
        s.line(THEME, start, lambda m, d: bowed(m, d, 5, .05, .2, 4600), theme * .8, .2, 0, 32 / 24 if not five else 40 / 24, .5)
    s.done(name, 2.4, 4200, .15, 1.9)


def m_battle(): fight("battle", 118, 38, [Dm, Dm, Bb, A], 16, 1.0)
def m_boss(): fight("boss", 126, 38, [Dm, Eb, Dm, A, Bb, Gm, Eb, A], 16, 1.2, True, True, .22, 1)
def m_siege(): fight("siege", 132, 38, [Dm, Dm, C_, Bb, Gm, Gm, A, A], 24, 1.2, True, True, .22, 2)
def m_duel(): fight("duel", 142, 38, [Dm, C_, Bb, A], 16, .85, False, False, .20, 3)
def m_krampus(): fight("krampus", 112, 38, [Dm, Eb, Dm, Eb, Gm, Eb, A, A], 24, 1.35, True, True, .30, 4, True)
def m_final(): fight("final", 136, 38, [Dm, Bb, F_, C_, Gm, Dm, Eb, A], 24, 1.3, True, False, .34, 5)
def m_chase(): fight("chase", 160, 38, [Dm, Dm, Eb, Eb, Dm, Dm, Bb, A], 24, 1.15, False, True, 0, 6)


def m_mine():
    s = Score(58, 16)
    s.put(0, drone(33, 68, 5, 220), .42)
    for i in range(16):
        s.put(i * 4, stick(420, .2, i), .24, .5, 1.0)
        s.put(i * 4 + 2, stick(360, .2, i + 7), .17, -.5, 1.0)
        if i % 2:
            s.put(i * 4 + 1, scrape(6, [300, 380, 510][i % 3], i + 20), .13, (-1) ** (i // 2) * .8, 1.0)
    for i, c in enumerate([(45, 52, 57), (46, 53, 57), (45, 52, 58), (43, 50, 55)]):
        for j, m in enumerate(c):
            s.put(i * 16, bowed(m, 14, 5, 5, 5, 800), .15, j * .6 - .6, .8)
    s.done("mine", 4.8, 2000, .075)


def m_lake():
    s = Score(54, 16, 3)
    chords(s, [Dm, Eb, Dm, Bb, Gm, Eb, A, Dm], lambda m, d: choir(m + 12, d, "u", 6, 2.0, 2.4), .15, 6)
    s.put(0, drone(38, 54, 6, 260), .24)
    rng = np.random.default_rng(3)
    for i in range(20):
        s.put(rng.uniform(0, 48), pluck(rng.choice([74, 77, 81, 82, 86, 75]), 4, .8, i), .15, rng.uniform(-.9, .9), 1.0)
    for i in range(6):
        s.put(i * 8, scrape(7, 1100 + i * 130, i + 50), .07, (-1) ** i * .8, 1.0)
    s.done("lake", 5.4, 4600, .07)


def m_ice():
    s = Score(52, 16)
    s.put(0, drone(36, 75, 7, 240), .30)
    chords(s, [(60, 63, 67), (59, 62, 67), (60, 63, 68), (58, 62, 65)], lambda m, d: choir(m, d, "o", 6, 5, 6), .20, 16)
    s.line(MAJOR[:9], 16, lambda m, d: pluck(m + 10, 3.5, .7), .22, .4, 0, 1.5, 1.0)
    for i in range(8):
        s.put(i * 8 + 3, scrape(7, 900 + (i * 211) % 700, i + 70), .08, (-1) ** i * .8, 1.0)
        s.put(i * 8, drum(36, 2.2, .04, i), .26, 0, .9)
    s.done("ice", 5.4, 4000, .075)


def m_climb():
    s = Score(76, 16)
    s.put(0, drone(38, 52, 8, 320), .26)
    for b in range(16):
        c = [Dm, Dm, Bb, Bb, Gm, Gm, A, A][b % 8]
        for k in (0, 1.5, 3):
            s.put(b * 4 + k, drum(44, 1.5, .25, b), .40, 0, .5)
        for k in range(8):
            s.put(b * 4 + k / 2, spic(c[0], .16, 1900, k), .24, -.3, .4)
    chords(s, [Dm, Bb, Gm, A], lambda m, d: brass(m, d, 2.0, 2.0, .5), .14, 8)
    chords(s, [Dm, Bb, Gm, A], lambda m, d: bowed(m + 12, d, 6, 2.5, 2.0, 2600), .13, 8, 0)
    s.line(THEME, 32, lambda m, d: choir(m, d, "o", 7, .2, .6), .34, 0, 0, 32 / 24, .7)
    s.done("climb", 3.8, 3200, .10)


def m_memory():
    s = Score(52, 8, 3)
    s.put(0, drone(43, 28, 9, 300), .22)
    s.line(MAJOR, 0, lambda m, d: pluck(m + 12, 3.6, .5), .30, .1, 0, 1, 1.0)
    chords(s, [Dm, Eb, Gm, Eb], lambda m, d: choir(m + 12, d, "u", 6, 2, 3), .16, 6)
    s.done("memory", 6.0, 2400, .075)


def m_saint():
    s = Score(58, 16, 3)
    G = [(50, 57, 62, 66), (43, 55, 59, 62), (45, 57, 61, 64), (50, 57, 62, 66), (47, 54, 59, 62), (43, 55, 59, 62), (45, 57, 60, 64), (51, 58, 63, 67)]
    chords(s, G, lambda m, d: choir(m, d, "a", 9, .9, 1.6), .26, 6)
    chords(s, G, lambda m, d: osc(np.full(int((d + .4) * SR), hz(m)), "reed", 3000) * env(int((d + .4) * SR), .1, .4) * .4, .12, 6)
    s.line(MAJOR, 24, lambda m, d: bowed(m + 12, d, 5, .3, .5, 3800), .22, 0, 0, 1, .7)
    for i in range(8):
        s.put(i * 6, bell(50, 6, i), .20, (-1) ** i * .5, .8)
    s.put(36, scrape(9, 480, 99), .12, 0, 1.0)
    s.done("saint", 5.4, 4600, .095)


def m_hope():
    s = Score(60, 16, 3)
    P = [(50, 57, 62, 66), (43, 55, 59, 62), (45, 57, 61, 64), (50, 57, 62, 66), (47, 54, 59, 62), (43, 55, 59, 62), (45, 57, 61, 64), (50, 57, 62, 66)]
    chords(s, P * 2, lambda m, d: bowed(m, d, 6, .8, 1.3, 2000), .20, 3)
    s.line(MAJOR, 0, lambda m, d: pluck(m + 12, 3.4, .5), .32, .25, 0, 1, .6)
    s.line(MAJOR, 24, lambda m, d: bowed(m, d, 2, .14, .4, 3400, .008), .40, -.15, 0, 1, .5)
    s.line(MAJOR, 24, lambda m, d: choir(m, d, "u", 6, .3, .6), .22, .2, 0, 1, .7)
    s.done("hope", 4.0, 3600, .09)


def m_carol():
    """Four people by a fire, singing "Es ist ein Ros entsprungen": a tune printed in 1599, set for four voices here."""
    s = Score(92, 80, 1)
    first = [(2, 53, 60, 69, 72), (1, 53, 60, 69, 72), (1, 52, 60, 67, 72), (1, 46, 62, 65, 74), (1, 45, 60, 65, 72), (2, 48, 55, 64, 72), (2, 50, 57, 65, 69)]
    second = [(2, 55, 58, 62, 70), (1, 53, 57, 60, 69), (2, 52, 55, 60, 67), (2, 50, 57, 62, 65), (1, 48, 55, 60, 64), (3, 41, 57, 60, 65)]
    middle = [(2, 53, 60, 65, 69), (1, 52, 60, 64, 67), (1, 48, 55, 60, 64), (1, 50, 57, 62, 65), (1, 43, 55, 59, 62), (3, 48, 52, 55, 60)]
    sung = [[], [], [], []]
    at, n = 1.0, 0
    for line in (first, second, first, second, middle, first, second):
        for i, (d, *notes) in enumerate(line):
            for v, m in enumerate(notes):
                last = i == len(line) - 1
                # Nobody comes in exactly together, and everybody breathes at the end of a line
                y = choir(m, d * s.b * (.80 if last else .97), "oaouoa"[(n * 5 + i) % 6], 2, .07, .22, 40 + v)
                s.put(at + .02 * np.sin(n * 3.1 + v * 2), y, (.34, .27, .27, .40)[v], (v - 1.5) * .3, .35)
            at += d
            n += 1
        at += 1
    s.done("carol", 1.6, 3000, .10)


# ---- Effects ----

def fx(name, y, wet=0.0, sec=1.2, peak=.8, dark=4500):
    y = reverb(y, sec, wet, dark) if wet else y
    save(name, y / (np.abs(y).max() + 1e-9) * peak)


def mix(n, *parts):
    y = np.zeros(int(n * SR))
    for at, p, v in parts:
        i = int(at * SR)
        p = p[:len(y) - i]
        y[i:i + len(p)] += p * v
    return y


def growl(s, f, seed=0, rough=26, form=(420, 900)):
    t = T(s)
    r = np.random.default_rng(seed)
    wob = np.cumsum(r.standard_normal(len(t))) / SR ** .5
    fr = f * (1 + .18 * np.sin(np.pi * t / s) + .06 * wob / (np.abs(wob).max() + 1e-9))
    y = osc(fr, "saw", 7000) * (.6 + .4 * np.sign(np.sin(TAU * np.cumsum(rough * (1 + .2 * np.sin(t * 5))) / SR)))
    y = np.tanh(y * 3 + .5 * r.standard_normal(len(t)))
    return (band(y, form[0] * .6, form[0] * 1.5) + .6 * band(y, form[1] * .7, form[1] * 1.6) + .4 * band(y, None, 220)) * env(len(t), .06, s * .45)


def whoosh(s, lo, hi, seed=0):
    n, t = noise(s, seed), T(s)
    k = np.sin(np.pi * np.clip(t / s, 0, 1)) ** 2
    return (band(n, lo, lo * 2.2) * (1 - k) + band(n, hi * .5, hi) * k) * k


def crunch(s, seed, lo=700, hi=5200, grains=60, body=160):
    r = np.random.default_rng(seed)
    y = np.zeros(int(s * SR))
    for _ in range(grains):
        L = r.uniform(.003, .014)
        i = int(r.beta(1.4, 2.4) * (s - .02) * SR)
        g = r.standard_normal(int(L * SR)) * np.hanning(int(L * SR)) * r.uniform(.2, 1)
        y[i:i + len(g)] += g
    y = band(y, lo, hi)
    th = np.sin(TAU * body * np.exp(-T(s) * 9) * T(s)) * np.exp(-T(s) * 30)
    return y / np.abs(y).max() + .5 * th


def clang(f, s, seed=0, soft=9):
    t, r = T(s), np.random.default_rng(seed)
    y = sum(r.uniform(.3, 1) * np.sin(TAU * f * k * t + r.uniform(0, 6)) * np.exp(-t * soft * (1 + i * .35)) for i, k in enumerate((1, 1.47, 2.09, 2.56, 3.39, 4.08, 5.21, 6.7)))
    y[:int(.01 * SR)] += r.standard_normal(int(.01 * SR)) * np.linspace(2, 0, int(.01 * SR))
    return y * env(len(t), .0006, .05)


def effects():
    t = T
    for i in range(4):
        fx(f"step_snow_{i}", crunch(.30, i, 900, 4800, 70, 90), peak=.55)
        fx(f"step_stone_{i}", mix(.25, (0, stick(230 + 30 * i, .2, i), 1), (.012, crunch(.12, i + 9, 1500, 7000, 14, 200), .35)), .25, .8, .5)
        rr = np.random.default_rng(140 + i)
        plop = np.zeros((int(.5 * SR),))
        for _ in range(7):
            j = int(rr.uniform(.01, .30) * SR)
            b = np.sin(TAU * np.cumsum(rr.uniform(260, 900) * (1 + 1.4 * T(.09) / .09)) / SR) * np.exp(-T(.09) * 42) * rr.uniform(.25, .8)
            plop[j:j + len(b)] += b[:len(plop) - j]
        fx(f"step_water_{i}", mix(.6, (0, band(noise(.32, 150 + i), 500, 5200) * env(int(.32 * SR), .02, .26), .55), (0, plop, .5)), .12, .8, .5)
        fx(f"step_ice_{i}", mix(.4, (0, crunch(.2, i + 5, 2200, 9000, 26, 260), .8), (.01, clang(1900 + i * 260, .3, i, 24), .12)), .2, 1.2, .5)
    fx("swing", whoosh(.30, 420, 3400, 1), peak=.6)
    fx("swing_big", mix(.6, (0, whoosh(.5, 170, 1700, 2), 1), (.05, whoosh(.4, 90, 420, 3), .9)), .1, .8, .75)
    fx("hit_axe", mix(.6, (0, crunch(.22, 11, 260, 2600, 90, 110), 1), (0, drum(70, .4, 1.2), .9), (.015, band(noise(.25, 4), 200, 900) * np.exp(-t(.25) * 24), 1.0)), .08, .6, .95)
    fx("hit_flesh", mix(.5, (0, drum(84, .3, 1.0, 2), 1), (.01, crunch(.18, 12, 300, 1900, 50, 120), .7)), .06, .6, .9)
    fx("hit_stone", mix(1.0, (0, clang(1250, .8, 3, 11), .5), (0, crunch(.3, 13, 1200, 8000, 60, 200), .9)), .25, 1.2, .8)
    fx("parry", mix(1.6, (0, clang(1720, 1.5, 5, 4.2), .8), (0, clang(2510, 1.2, 6, 6), .5), (0, noise(.02, 5) * np.linspace(1, 0, int(.02 * SR)), .8)), .3, 1.6, .9, 9000)
    fx("block", mix(.7, (0, drum(130, .3, 1.6, 4), .9), (0, clang(640, .5, 8, 14), .6)), .12, .8, .85)
    fx("break", mix(1.8, (0, clang(480, 1.4, 9, 4), .8), (0, drum(46, 1.2, 1.0), 1), (.05, crunch(.5, 21, 800, 6000, 90, 90), .5)), .35, 1.8, .95)
    fx("execute", mix(1.6, (0, drum(40, 1.3, 1.5), 1), (0, crunch(.45, 31, 200, 2400, 160, 90), 1), (.03, clang(900, .8, 4, 8), .3), (.12, band(noise(.6, 8), 150, 700) * np.exp(-t(.6) * 8), .6)), .2, 1.4, 1)
    fx("roll", mix(.6, (0, whoosh(.4, 200, 1200, 7), .8), (.1, crunch(.35, 15, 600, 3000, 60, 70), .7)), peak=.55)
    fx("slam", mix(2.4, (0, drum(33, 2.0, 1.4), 1.2), (0, crunch(.9, 41, 150, 2200, 220, 50), .9), (0, band(noise(2.2, 9), 30, 140) * np.exp(-t(2.2) * 2.6), 1.2)), .3, 2.0, 1, 2600)
    fx("rock", mix(1.4, (0, crunch(.8, 43, 220, 3600, 240, 70), 1), (0, drum(48, .8, 1.0), .8)), .25, 1.4, .9)
    fx("ice_break", mix(1.6, (0, crunch(.6, 44, 1800, 11000, 180, 200), 1), (0, clang(2300, 1.2, 14, 6), .35), (.02, clang(3100, .9, 15, 8), .25), (0, drum(60, .6, .6), .5)), .35, 1.8, .9, 9000)
    fx("frost", mix(2.2, (0, whoosh(.5, 700, 6000, 6), .6), (.1, crunch(.9, 45, 2500, 12000, 260, 200), .8), (.1, clang(2750, 1.8, 16, 3), .4), (.08, drum(44, 1.0, .5), .8)), .4, 2.2, .9, 9000)
    fx("splash", mix(1.2, (0, band(noise(1.0, 14), 250, 2800) * np.exp(-t(1.0) * 6), 1), (0, drum(62, .5, .3), .8)), .15, .9, .8)
    fx("chain", chainhit(1.0, 5, 46), .2, 1.0, .8)
    fx("fuse", band(noise(1.2, 15), 3200, 9000) * (.4 + .6 * np.random.default_rng(2).random(int(1.2 * SR) // 300 + 1).repeat(300)[:int(1.2 * SR)]) * env(int(1.2 * SR), .1, .1), peak=.4)
    fx("shot", mix(3.0, (0, noise(.4, 16) * np.exp(-t(.4) * 24), 1.2), (0, drum(42, .8, 2.0), 1.2), (.05, band(noise(2.6, 17), 80, 900) * np.exp(-t(2.6) * 2.4), .7)), .45, 2.8, 1, 2400)
    fx("tell", mix(.9, (0, clang(330, .8, 18, 6), .6), (0, scrape(.8, 1300, 3), 1.4)), .3, 1.4, .75)
    fx("heal", mix(1.6, (0, whoosh(.7, 300, 1600, 18), .35), (.15, bell(74, 1.4), .8), (.3, bell(81, 1.2), .5)), .4, 1.8, .6)
    fx("ignite", mix(1.8, (0, whoosh(.7, 140, 2600, 19), 1.2), (.15, band(noise(1.5, 20), 90, 1500) * np.exp(-t(1.5) * 3), .7), (.2, crunch(1.2, 46, 1500, 8000, 40, 80), .4)), .15, 1.0, .85)
    caw = lambda s, f, a: band(np.tanh(3 * osc(f * (1 + .10 * np.sin(np.pi * t(s) / s) - .10 * t(s) / s), "saw", 9000) * (.55 + .45 * np.sin(TAU * 74 * t(s))) + .5 * noise(s, a)), 900, 3400) * env(int(s * SR), .02, .12)
    fx("caw", mix(2.2, (0, caw(.34, 560, 71), 1), (.46, caw(.30, 545, 72), .9), (.90, caw(.36, 530, 73), .7)), .35, 2.4, .7, 4200)
    hoot = lambda s, f: np.sin(TAU * np.cumsum(f * (1 + .035 * np.sin(np.pi * t(s) / s) + .006 * np.sin(TAU * 11 * t(s)))) / SR) * env(int(s * SR), .07, .16) * (1 + .10 * band(noise(s, 74), 300, 900))
    fx("owl", mix(4.6, (0, hoot(.55, 345), .8), (1.25, hoot(.16, 335), .5), (1.55, hoot(.16, 340), .6), (1.85, hoot(1.15, 350), 1)), .8, 3.4, .6, 2200)
    def howl(s, f, seed):
        x = t(s) / s
        g = f * (.62 + .42 * np.sin(np.pi * np.clip(x * 1.5, 0, .5)) - .20 * np.clip(x - .62, 0, 1) ** 1.2) * (1 + .010 * np.sin(TAU * 5.2 * t(s)))
        return (band(osc(g, "soft", 5000), 250, 2200) + .02 * band(noise(s, seed), 500, 2200)) * env(int(s * SR), .5, 1.1)
    fx("wolf", mix(8.5, (0, howl(4.2, 520, 75), 1), (1.9, howl(4.0, 610, 76), .55), (3.6, howl(3.6, 455, 77), .5)), 1.0, 4.4, .6, 1900)
    fx("flutter", mix(1.0, *[(.02 + i * .085, whoosh(.09, 500, 2600, 80 + i), 1 - i * .08) for i in range(10)]), peak=.5)
    s_ = 2.2
    fx("hour", mix(4.0, (0, bell(33, 4.0), 1.6), (0, drum(30, 2.4, .2), 1.1), (0, scrape(3.4, 240, 6), 1.0), (.9, drum(34, 1.0, .1), .7), (1.7, drum(34, 1.0, .1), .6)), .5, 3.0, .95, 2200)
    fx("vanish", mix(1.6, (0, whoosh(1.0, 260, 3400, 21)[::-1], 1), (.1, scrape(1.2, 1500, 8), .8)), .45, 2.0, .7)
    fx("holy", mix(3.2, (0, bell(62, 3.0), 1), (0, bell(69, 2.6), .7), (0, choir(74, 1.4, "a", 7, .05, 1.2), .7), (0, drum(44, 1.0, .8), .9)), .5, 3.0, .95, 7000)
    fx("choir", mix(3.6, *[(0, choir(m, 1.8, "a", 7, .5, 1.2, m), .5) for m in (57, 58, 64)]), .5, 3.0, .7)
    fx("roar", mix(3.2, (0, growl(2.6, 58, 1, 24, (360, 820)), 1), (.05, growl(2.4, 87, 2, 31, (520, 1200)), .6), (0, band(noise(2.4, 22), 300, 2400) * env(int(2.4 * SR), .1, 1.6), .16)), .4, 2.6, 1, 2800)
    fx("goat", mix(2.4, (0, growl(1.6, 210, 5, 15, (900, 1800)) * (.6 + .4 * np.sign(np.sin(TAU * 11 * t(1.6)))), 1)), .6, 3.0, .8, 3000)
    for i in range(3):
        fx(f"percht_{i}", mix(1.4, (0, growl(.9 + .15 * i, 96 + 22 * i, 30 + i, 28, (480, 1150)), 1), (.1, chainhit(.6, i, 10), .4)), .2, 1.2, .8)
    fx("percht_die", mix(1.6, (0, growl(1.2, 120, 41, 20, (520, 1100)) * np.exp(-t(1.2) * 1.4), 1), (.5, chainhit(.8, 9, 14), .5)), .25, 1.4, .8)
    fx("grunt", growl(.45, 128, 51, 60, (620, 1200)), .12, .8, .7)
    fx("scream", mix(2.4, (0, growl(1.7, 520, 61, 9, (1100, 2600)), 1)), .6, 2.8, .7, 4200)
    fx("death", mix(4.5, (0, bell(26, 4.5), 1.6), (0, drum(28, 2.6, .3), 1.2), (.2, scrape(3.6, 330, 12), .9)), .5, 3.4, .9, 2000)
    fx("last_breath", mix(2.2, (0, drum(40, .8, .2), 1), (.35, drum(38, .8, .2), .8), (0, scrape(2.0, 620, 13), .8)), .4, 2.2, .85)
    fx("heart", mix(3.4, *[(b * 1.05 + o, drum(41, .7, .06), v) for b in range(3) for o, v in ((0, 1), (.26, .7))]), .15, 1.2, .9, 1200)
    # A hunting horn blown far too low, three calls; and hooves that come over frozen ground and go again
    call = lambda s0, notes, sd: [(s0 + a, brass(m, d, .09, .35, .75, sd), v) for a, m, d, v in notes]
    fx("horn", mix(6.4, *call(0, [(0, 45, 1.0, .8), (.95, 52, 2.3, 1.0)], 3), *call(.02, [(0, 45.12, 1.0, .5), (.95, 51.9, 2.3, .6)], 9), (.9, brass(33, 2.6, .3, .9, .5, 5), .5)), .8, 4.6, .7, 2300)
    beat = []
    rng_ = np.random.default_rng(12)
    for h in range(5):
        at = rng_.uniform(0, .4)
        while at < 8.2:
            swell = np.exp(-((at - 4.1) / 1.45) ** 2)
            for k, q in enumerate((0, .085, .165)):
                beat.append((at + q, drum(58 + 9 * k + 4 * h, .26, .8, h * 9 + k) + .0, .06 + swell * rng_.uniform(.6, 1.0)))
            at += .40 + rng_.uniform(-.015, .015)
    wash = band(noise(8.8, 31), 180, 1500) * np.exp(-((t(8.8) - 4.15) / 1.0) ** 2)
    fx("gallop", mix(9.0, *beat, (0, wash, .35), (3.4, growl(1.0, 230, 14, 17, (900, 2100)), .16)), .3, 1.6, .95, 3000)
    fx("toll", mix(8, (0, bell(45, 8.0), 1), (0, bell(57, 5.0), .3)), .4, 4.5, .85, 3800)
    fx("bells_far", mix(4, *[(i * .23 + (i % 3) * .05, cowbell(330 + (i * 97) % 260, .9, i), .7) for i in range(14)]), .9, 3.4, .6, 2000)
    fx("title_hit", mix(7, (0, bell(38, 6.5), 1.2), (0, drum(30, 2.6, .6), 1.3), (.02, brass(38, 2.6, .04, 1.8, 1.1), .8), (.02, brass(45, 2.6, .04, 1.8, 1.0), .5), (0, choir(50, 3.0, "o", 8, .3, 2.0), .6)), .45, 4.4, .95, 2800)
    fx("victory", mix(4.5, *[(i * .20, pluck(m, 3, .5), .8) for i, m in enumerate((62, 69, 74, 77))], (0, drum(44, 1.2, .5), .6), (.6, bell(50, 3.6), .7)), .45, 2.8, .75)
    fx("level", mix(3, *[(i * .11, pluck(m, 2.4, .6), .8) for i, m in enumerate((62, 65, 69, 74))]), .45, 2.4, .65)
    fx("name", mix(3.4, *[(i * .42, pluck(m, 2.6, .7), .8) for i, m in enumerate((74, 81, 82, 81))], (0, choir(62, 1.8, "u", 6, .6, 1.2), .5)), .6, 3.2, .7)
    fx("forge", mix(2.6, *[(k, clang(1420 + 90 * i, 1.0, 70 + i, 7), 1) for i, k in enumerate((0, .55, 1.1))], (1.45, band(noise(1.0, 23), 2500, 9000) * np.exp(-t(1.0) * 4), .5)), .25, 1.4, .85)
    fx("chest", mix(1.6, (0, growl(.7, 70, 71, 12, (380, 900)), .25), (.1, stick(180, .2), 1), (.7, chainhit(.6, 21, 14), .7)), .25, 1.2, .7)
    fx("avalanche", mix(5.0, (0, band(noise(5, 24), 25, 260) * env(int(5 * SR), 1.0, 2.2), 1.6), (0, band(noise(5, 25), 300, 2600) * env(int(5 * SR), 1.8, 2.2), .22), *[(.3 + i * .5, crunch(.8, 80 + i, 150, 1500, 120, 40), .5) for i in range(8)]), .2, 2.0, 1, 2200)
    fx("ui_move", stick(620, .08, 3), peak=.28)
    fx("ui_select", mix(.5, (0, stick(300, .12, 4), 1), (.01, drum(90, .25, .3), .5)), .2, .8, .5)
    fx("deny", mix(.5, (0, drum(110, .2, .3), 1), (.1, drum(92, .25, .3), 1)), .1, .6, .55)

    def loop(name, y, n, peak):
        x = int(2 * SR)
        k = np.linspace(0, 1, x)[:, None] ** .5
        z = y[:n].copy()
        z[:x] = z[:x] * k + y[n:n + x] * np.linspace(1, 0, x)[:, None] ** .5
        save(name, z / np.abs(z).max() * peak)

    n = 24 * SR
    tt = T(26)
    st = lambda lo, hi, a: np.stack([band(noise(26, a), lo, hi), band(noise(26, a + 1), lo, hi)], 1)
    sw = lambda f, p: (.6 + .4 * np.sin(TAU * f * tt + p) * np.sin(TAU * f * .37 * tt + 1))[:, None]
    loop("loop_wind", st(90, 420, 90) * sw(.11, 0) + .35 * st(500, 1100, 92) * sw(.17, 2) ** 2, n, .6)
    loop("loop_blizzard", st(120, 900, 94) * sw(.21, 0) + .6 * st(900, 2600, 96) * sw(.31, 2) ** 2, n, .7)
    drip = np.zeros((26 * SR, 2))
    r = np.random.default_rng(6)
    for _ in range(26):
        i = int(r.uniform(0, 24.5) * SR)
        d = np.sin(TAU * np.cumsum(r.uniform(900, 2100) * (1 + .5 * np.exp(-T(.25) * 60))) / SR) * np.exp(-T(.25) * 30) * r.uniform(.1, .5)
        drip[i:i + len(d)] += d[:, None] * np.array([r.uniform(.3, 1), r.uniform(.3, 1)])
    # Water that falls: a broad roar with its weight low down, and the hiss of what is torn off
    pour = (.75 + .25 * np.sin(TAU * .9 * tt) * np.sin(TAU * .23 * tt + 1) * np.sin(TAU * 2.3 * tt + 2))[:, None]
    loop("loop_falls", st(55, 240, 120) * .9 + st(240, 1300, 122) * .8 * pour + st(1300, 6500, 124) * .42 * (1.5 - pour), n, .6)
    loop("loop_cave", st(40, 160, 98) * .5 + reverb(drip, 3, .8, 5000)[:26 * SR], n, .6)


def snip(slow=.17, sd=0):
    """Long shears closing: the edges slide along each other, faster and higher, and shut."""
    n = T(slow)
    r = np.random.default_rng(sd)
    slide = band(r.standard_normal(len(n)), 2600, 9500) * (n / slow) ** 1.6 * (1 + .6 * np.sin(TAU * (90 + 240 * n / slow) * n))
    return mix(.8, (0, slide, .5), (slow - .004, clang(2150, .30, sd + 4, 20), .55), (slow, clang(890, .22, sd + 9, 26), .30))


def m_coins():
    """A few coins into a palm."""
    fx("coins", mix(.9, *[(at, clang(f, .32, 60 + k, 5.3), v) for k, (at, f, v) in enumerate(((0, 3150, .7), (.045, 4020, .5), (.10, 3480, .8), (.17, 4420, .45), (.21, 2960, .6), (.31, 3890, .3)))]), .22, .9, .55, 11000)



def m_dice():
    """Six dice out of the hand, over a wooden board."""
    r, parts = np.random.default_rng(3), []
    for k in range(26):
        at = .02 + .80 * (k / 26) ** 1.25 + r.uniform(0, .018)
        parts.append((at, stick(r.uniform(900, 1900), .045, 80 + k), r.uniform(.4, 1.0) * (1 - k / 38)))
        parts.append((at, stick(r.uniform(210, 330), .07, 120 + k), r.uniform(.2, .5) * (1 - k / 38)))
    fx("dice", mix(1.3, *parts), .14, .6, .7, 9000)


def m_piece():
    """One piece set down on wood."""
    fx("piece", mix(.35, (0, stick(1250, .05, 4), .7), (.002, stick(270, .11, 5), 1.0)), .14, .5, .6, 8000)


def m_bow():
    """The string of a crossbow, and the knock that goes through the stock."""
    n = np.arange(int(.35 * SR)) / SR
    twang = np.sin(TAU * (118 - 40 * n) * n) * np.exp(-n * 17) + .5 * np.sin(TAU * 317 * n) * np.exp(-n * 30)
    fx("bow", mix(.6, (0, stick(640, .06, 3), 1.0), (.003, twang, .75), (.0, noise(.03, 8) * np.linspace(1, 0, int(.03 * SR)), .5)), .16, .7, .85, 7000)


def m_drip():
    """A float that is pulled under."""
    n = np.arange(int(.16 * SR)) / SR
    fx("drip", mix(.5, (0, np.sin(TAU * (420 + 2600 * n) * n) * np.exp(-n * 26), .8), (.07, np.sin(TAU * (640 + 3000 * n) * n) * np.exp(-n * 34), .5)), .25, .8, .6, 8000)


def m_drink():
    """Three swallows and the mug put down."""
    n = np.arange(int(.13 * SR)) / SR
    gulp = lambda f: np.sin(TAU * (f + 700 * n) * n) * np.sin(np.pi * n / .13) ** 2
    fx("drink", mix(1.5, (0, gulp(170), .8), (.30, gulp(190), .8), (.60, gulp(160), .9), (1.10, stick(380, .12, 6), .7)), .12, .6, .6, 5000)

def m_whistle():
    """Two fingers in the mouth: up, a break, and up again."""
    def call(s, a, b, seed):
        t = T(s)
        f = a + (b - a) * np.sin(np.clip(t / s, 0, 1) * np.pi * .62) ** 1.6 + 22 * np.sin(TAU * 7 * t)
        breath = band(noise(s, seed), 1500, 5200) * .10
        return (np.sin(TAU * np.cumsum(f) / SR) + .12 * np.sin(2 * TAU * np.cumsum(f) / SR) + breath) * env(len(t), .025, .07)
    fx("whistle", mix(1.6, (0, call(.30, 1500, 2350, 1), .8), (.36, call(.55, 1650, 2900, 2), 1.0)), .32, 1.6, .55, 9000)


def m_hoof():
    """A shod hoof in packed snow."""
    fx("hoof", mix(.4, (0, crunch(.26, 12, 300, 2600, 46, 92), .9), (.004, stick(210, .08, 5), .6), (.0, np.sin(TAU * 62 * T(.16)) * np.exp(-T(.16) * 26), .9)), .06, .4, .8, 5000)


def m_snort():
    """Air through a wide nose, fluttering."""
    t = T(.62)
    flutter = .55 + .45 * np.sign(np.sin(TAU * np.cumsum(34 - 16 * t) / SR))
    fx("snort", band(noise(.62, 9), 180, 2400) * (flutter * .8 + .2) * np.sin(np.pi * np.clip(t / .62, 0, 1)) ** .6, .12, .6, .6, 4500)


def m_snarl():
    """A wolf that shows its teeth."""
    fx("snarl", mix(1.5, (0, growl(1.25, 84, 91, 38, (640, 1500)), 1), (.02, growl(1.1, 126, 92, 44, (900, 2300)), .45), (0, band(noise(1.2, 93), 900, 4200) * env(int(1.2 * SR), .2, .7), .10)), .14, .9, .8, 5200)


def woof(f, s, seed):
    """One bark: the voice breaks upwards and falls again, half of it breath."""
    t = T(s)
    x = t / s
    r = np.random.default_rng(seed)
    g = f * (.72 + .55 * np.sin(np.pi * np.clip(x * 1.25, 0, 1)) ** .7 - .25 * x) * (1 + .02 * np.sin(TAU * 41 * t))
    y = np.tanh(osc(g, "saw", 6500) * 2.6 + .35 * osc(g * .5, "saw", 5000) + .55 * r.standard_normal(len(t)))
    y = band(y, 330, 760) + .75 * band(y, 900, 1750) + .28 * band(y, 2300, 3900) + .35 * band(y, None, 260)
    return y * np.minimum(t / .008, 1) * np.exp(-np.clip(x - .42, 0, 1) * 6.5) * np.clip((1 - x) / .12, 0, 1)


def m_bark():
    """A big dog, twice, across a field."""
    fx("bark", mix(1.1, (0, woof(330, .20, 3), 1), (.34, woof(352, .23, 8), .92)), .13, 1.0, .75, 3600)


def m_whine():
    """The same dog, when he is glad."""
    t = T(.7)
    g = 620 + 240 * np.sin(np.pi * np.clip(t / .55, 0, 1)) + 30 * np.sin(TAU * 7 * t)
    fx("whine", (band(osc(g, "soft", 5000), 400, 3000) + .05 * band(noise(.7, 4), 700, 3000)) * env(len(t), .07, .3), .12, .7, .5, 4200)


def m_slide():
    """A heavy disc of wood and iron on its way across the ice."""
    t = T(3.2)
    grain = .7 + .3 * band(noise(3.2, 95), None, 24) * 6
    hum = np.sin(TAU * np.cumsum(118 - 22 * t) / SR) * .35 + np.sin(TAU * np.cumsum(247 - 40 * t) / SR) * .12
    fx("slide", (band(noise(3.2, 94), 260, 1900) * grain + hum) * env(len(t), .05, 2.4), .10, .8, .55, 4200)


def m_clack():
    """Two of them meet."""
    fx("clack", mix(.7, (0, stick(230, .16, 6), 1), (.002, stick(410, .10, 7), .6), (0, np.sin(TAU * 1240 * T(.2)) * np.exp(-T(.2) * 30), .16)), .16, .9, .85, 6000)


def m_chop():
    """An axe into a green trunk: the thud of the wood, the bite, and splinters."""
    t = T(.45)
    body = np.sin(TAU * np.cumsum(150 * np.exp(-t * 7) + 88) / SR) * np.exp(-t * 17)
    fx("chop", mix(.7, (0, body, 1), (0, stick(330, .09, 41), .9), (.001, stick(760, .05, 42), .35), (.012, crunch(.16, 43, 900, 5200, 26, 0), .30)), .14, .9, .85, 5200)


def m_smash():
    """A barrel gives way: the blow, boards that crack one after another, and pieces that clatter down."""
    parts = [(0, drum(74, .4, .4), 1), (0, stick(260, .14, 51), .9), (.004, crunch(.35, 52, 700, 5600, 70, 90), 1), (.03, stick(520, .07, 53), .6), (.07, stick(390, .09, 54), .5)]
    parts += [(.32 + .09 * k + .03 * (k % 3), stick(300 + 90 * (k * 5 % 7), .07, 55 + k), .34 - .035 * k) for k in range(7)]
    fx("smash", mix(1.4, *parts), .15, 1.0, .9, 5600)


def m_shatter():
    """A jug: the crack, then shards on the ground."""
    parts = [(0, stick(620, .08, 71), .9), (0, crunch(.25, 72, 1800, 8000, 60, 0), 1)]
    parts += [(.12 + .07 * k, clang(1500 + 370 * (k * 3 % 5), .16, 73 + k, 9), .22 - .03 * k) for k in range(6)]
    fx("shatter", mix(1.0, *parts), .14, .9, .8, 7500)


def m_timber():
    """The last fibres tear, it comes down through the air, and lies in the snow."""
    creak = growl(.8, 62, 44, 13, (420, 1000)) * np.linspace(.3, 1, int(.8 * SR))
    fx("timber", mix(2.6, (0, creak, .55), (.12, crunch(.7, 45, 800, 4200, 34, 0), .35), (.45, whoosh(.75, 300, 2600, 46), .5), (1.08, drum(58, .6, .2), 1), (1.08, crunch(.7, 47, 500, 3600, 120, 70), .8), (1.30, crunch(.5, 48, 900, 5000, 30, 0), .3)), .15, 1.0, .85, 4800)


def m_flay():
    """A blade that goes along under a hide."""
    rip = band(noise(.7, 61), 900, 5200) * (.25 + np.abs(band(noise(.7, 62), None, 38)) * 9).clip(0, 1.3) * env(int(.7 * SR), .10, .35)
    fx("flay", rip * .5 + crunch(.7, 63, 300, 2200, 55, 120) * .35 * env(int(.7 * SR), .05, .4), .08, .4, .6, 5200)


def m_sizzle():
    """Fat that drips into the embers."""
    n = noise(2.4, 51)
    spit = crunch(2.4, 52, 1800, 9000, 150, 0)
    fx("sizzle", (band(n, 2600, 9000) * (.35 + .65 * np.abs(band(noise(2.4, 53), None, 9)) * 12).clip(0, 1.4) * .22 + spit * .5) * env(int(2.4 * SR), .25, 1.1), .05, .5, .6, 8000)


JOBS = {**{k[2:]: v for k, v in list(globals().items()) if k.startswith("m_")}, "effects": effects, "door": lambda: fx("door", mix(1.5, (0, stick(240, .1), .8), (.08, growl(.55, 95, 31, 10, (500, 1100)), .16), (.74, drum(92, .3, .5), 1), (.80, stick(430, .1), .5)), .2, .9, .7), "snip": lambda: fx("snip", mix(1.1, (0, snip(), 1), (.33, snip(.13, 3), .7)), .22, .9, .8, 6500)}


def run(name):
    JOBS[name]()
    return name


if __name__ == "__main__":
    want = sys.argv[1:] or list(JOBS)
    with ProcessPoolExecutor(5) as ex:
        for n in ex.map(run, want):
            print("AUDIO", n, flush=True)
