"""Voices: every say()/bark() line in the story, spoken by the Kokoro model, one blended and treated voice per character.

python tools/make_voices.py <kokoro.onnx> <voices.bin> <out dir> [worker/of]   (needs kokoro-onnx and soundfile)
Writes <id>.ogg and <id>.json; then: make_voices.py --index <out dir> <index.json> gathers lengths and lip shapes.
"""
import hashlib
import json
import re
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "game" / "scripts"

# blend, speed, pitch, treatment
CAST = {
    "matthias": ({"bm_george": .55, "am_onyx": .45}, .95, .95, ""),
    "liesl": ({"bf_lily": .6, "af_sky": .4}, .93, 1.21, ""),
    "benedikt": ({"bm_fable": .55, "bm_george": .45}, .88, .98, "old"),
    "stranger": ({"bm_fable": .55, "bm_george": .45}, .84, .98, "dream"),
    "saint": ({"bm_fable": .55, "bm_george": .45}, .82, .87, "holy"),
    "hanne": ({"bf_isabella": .7, "af_kore": .3}, .95, .93, ""),
    "korbinian": ({"am_fenrir": .6, "bm_lewis": .4}, .95, .87, "rough"),
    "voss": ({"bm_daniel": .8, "bm_lewis": .2}, 1.06, 1.06, ""),
    "reiss": ({"bm_lewis": .5, "am_michael": .5}, .96, .97, ""),
    "ottilie": ({"bf_emma": .75, "af_heart": .25}, 1.07, 1.05, ""),
    "veit": ({"am_adam": .5, "bm_fable": .5}, .86, 1.10, "cracked"),
    "perchta": ({"af_nicole": .45, "bf_alice": .55}, .88, .97, "ice"),
    "krampus": ({"am_onyx": .8, "bm_george": .2}, .84, .74, "beast"),
    "marta": ({"af_sarah": .6, "bf_isabella": .4}, .86, .96, ""),
    "man_1": ({"am_puck": .7, "am_liam": .3}, 1.02, 1.03, ""),
    "man_2": ({"am_eric": .5, "bm_daniel": .5}, .93, .91, "old"),
    "woman_1": ({"af_bella": .6, "bf_alice": .4}, 1.08, 1.08, ""),
    "child_1": ({"af_aoede": .6, "am_puck": .4}, 1.0, 1.25, ""),
    "carver": ({"bm_lewis": .45, "am_puck": .55}, .92, 1.08, "cracked"),
    "ruprecht": ({"am_adam": .5, "am_onyx": .5}, .80, .80, "mask"),
    "jost": ({"am_liam": .6, "am_adam": .4}, .84, 1.0, ""),
    "agnes": ({"bf_emma": .4, "af_sarah": .6}, 1.02, 1.0, ""),
    "soldier": ({"am_onyx": .6, "bm_george": .4}, 1.04, .99, "rough"),
    "trooper": ({"am_michael": .5, "am_echo": .5}, 1.06, .95, "rough"),
    "brine": ({"am_puck": .3, "bf_lily": .7}, .86, 1.24, "dream"),
    "child_2": ({"af_sky": .7, "af_heart": .3}, 1.02, 1.30, ""),
    "child_3": ({"af_jessica": .6, "bf_lily": .4}, 1.08, 1.18, ""),
    "percht": ({"am_echo": .7, "am_adam": .3}, .84, .92, "mask"),
}
CRONE = ("That was the face I wear for guests.",)
SAY = {"Rauhnacht": "Rowk-nahkt", "Magdeburg": "Mahg-de-boorg", "Kaltental": "Kahl-ten-tahl", "Rauch": "Rowk", "Liesl": "Leezel", "Reiss": "Rice", "Jost": "Yost", "Agnes": "Ag-ness", "Leni": "Lay-nee", "Sepp": "Zepp", "Ruprecht": "Roo-prekt", "Holzer": "Holt-ser", "Jakob": "Yah-kob", "Korbi": "Korby", "Perchta": "Pairk-ta"}


def lines():
    out = {}
    for f in sorted(SCRIPTS.rglob("*.gd")):
        for who, text in re.findall(r'\b(?:say|bark)\("(\w+)",\s*"((?:[^"\\]|\\.)*)"', f.read_text(encoding="utf8")):
            out[who + "_" + hashlib.md5((who + text).encode()).hexdigest()[:10]] = (who, text)
    return out


def resample(a, k):
    n = int(len(a) / k)
    return np.interp(np.arange(n) * k, np.arange(len(a)), a)


def low(a, hz, sr, order=2):
    f = np.fft.rfftfreq(len(a), 1 / sr)
    return np.fft.irfft(np.fft.rfft(a) / np.sqrt(1 + (f / hz) ** (2 * order)), len(a))


def high(a, hz, sr, order=2):
    return a - low(a, hz, sr, order)


def room(a, sr, secs, mix, dark=3500):
    rng = np.random.default_rng(4)
    t = np.arange(int(sr * secs)) / sr
    ir = low(rng.normal(size=len(t)) * np.exp(-t * 5.5 / secs), dark, sr)
    ir /= np.sqrt((ir ** 2).sum())
    a = np.concatenate([a, np.zeros(int(sr * secs * .6))])
    wet = np.fft.irfft(np.fft.rfft(a, 2 * len(a)) * np.fft.rfft(ir, 2 * len(a)))[:len(a)]
    return a * (1 - mix * .4) + wet * mix


def treat(a, sr, how):
    t = np.arange(len(a)) / sr
    if how == "old":
        a = a * (1 + .05 * np.sin(t * 2 * np.pi * 5.3))
    elif how == "rough":
        a = a + .35 * high(np.tanh(low(a, 900, sr) * 9) * .12, 150, sr)
    elif how == "cracked":
        wob = np.cumsum(1 + .012 * np.sin(t * 2 * np.pi * 6.1) + .006 * np.sin(t * 2 * np.pi * 9.7))
        a = np.interp(wob, np.arange(len(a)), a) * (1 + .10 * np.sin(t * 2 * np.pi * 7.1))
    elif how == "dream":
        a = room(low(a, 4200, sr), sr, 1.8, .55)
    elif how == "holy":
        shift = np.interp(np.arange(len(a)) - 420 - 60 * np.sin(t * 3), np.arange(len(a)), a)
        a = room(a + .45 * shift, sr, 2.2, .42, 5000)
    elif how == "ice":
        a = room(a + .3 * high(a, 2600, sr), sr, 1.3, .30, 7500)
    elif how == "crone":
        g = np.sign(np.sin(t * 2 * np.pi * 46)) * .5 + .5
        a = room(a * (.65 + .35 * low(g, 300, sr)) + .4 * np.tanh(a * 6) * .15, sr, 1.0, .25, 5000)
    elif how == "beast":
        sub = np.sin(np.cumsum(np.full(len(a), 2 * np.pi * 38 / sr)))
        env = low(np.abs(a), 18, sr)
        a = a + .55 * env * sub * 2 + .30 * low(np.tanh(a * 8) * .16, 1400, sr) + .35 * np.interp(np.arange(len(a)) - 300, np.arange(len(a)), a)
        a = room(a, sr, 1.1, .22, 2400)
    elif how == "mask":
        a = room(low(a, 1500, sr, 3) + .15 * a, sr, .35, .4, 1800)
    return a


VOWEL = {**dict.fromkeys("ɑaɐʌæɒAIW", "a"), **dict.fromkeys("eɛɜəᵊ", "e"), **dict.fromkeys("iɪj", "i"), **dict.fromkeys("oɔOQ", "o"), **dict.fromkeys("uʊwY", "u")}
CONS = {**dict.fromkeys("pbm", "p"), **dict.fromkeys("fv", "f"), **dict.fromkeys("szʃʒʤʧ", "s"), **dict.fromkeys("tdnlɾðθkɡŋɹrh", "d")}


def mouth(ph, a, sr):
    """Lip shapes at 20 per second: phonemes laid over the spoken part, closed where the voice is silent."""
    seq = []
    for c in ph:
        if c in VOWEL:
            seq.append((VOWEL[c], 1.5))
        elif c == "ː" and seq:
            seq[-1] = (seq[-1][0], seq[-1][1] + .8)
        elif c in CONS:
            seq.append((CONS[c], .75))
    n = int(np.ceil(len(a) / sr * 20))
    env = np.array([np.sqrt((a[int(i * sr / 20):int((i + 1) * sr / 20)] ** 2).mean()) for i in range(n)])
    on = env > max(env.max() * .07, 1e-4)
    if not seq or not on.any():
        return "-" * n
    edges = np.cumsum([d for _, d in seq])
    k, out, total = 0, "", on.sum()
    for i in range(n):
        if on[i]:
            out += seq[min(int(np.searchsorted(edges, (k + .5) / total * edges[-1])), len(seq) - 1)][0]
            k += 1
        else:
            out += "-"
    return out


def index(folder, dest):
    have = lines()
    data = {i: json.loads((Path(folder) / f"{i}.json").read_text()) for i in have if (Path(folder) / f"{i}.json").exists()}
    Path(dest).write_text(json.dumps(data))
    print("INDEX", len(data), "of", len(have), "lines,", round(sum(d["len"] for d in data.values()) / 60, 1), "minutes")


if __name__ == "__main__":
    if sys.argv[1] == "--index":
        index(sys.argv[2], sys.argv[3])
        sys.exit()
    sys.path[:0] = [p for p in (str(ROOT / ".tools" / "tts"),) if Path(p).exists()]
    import soundfile as sf
    from kokoro_onnx import Kokoro
    model, voices, out = sys.argv[1:4]
    w, of = map(int, (sys.argv[4] if len(sys.argv) > 4 else "0/1").split("/"))
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    k = Kokoro(model, voices)
    mine = [x for i, x in enumerate(sorted(lines().items())) if i % of == w and not (out / f"{x[0]}.json").exists()]
    for i, (key, (who, text)) in enumerate(mine):
        blend, speed, pitch, how = CAST[who]
        style = sum(k.get_voice_style(v) * s for v, s in blend.items())
        if text in CRONE:
            pitch, how, speed = .88, "crone", .9
        spoken = text
        for a_, b_ in SAY.items():
            spoken = re.sub(rf"\b{a_}\b", b_, spoken)
        a, sr = k.create(spoken, voice=style, speed=speed / pitch, lang="en-gb")
        a = high(resample(np.asarray(a, float), pitch), 70, sr)
        quiet = np.flatnonzero(np.abs(a) > .012)
        a = a[max(quiet[0] - 500, 0):quiet[-1] + 1600]
        shapes = mouth(k.tokenizer.phonemize(spoken, "en-gb"), a, sr)
        a = treat(a, sr, how)
        loud = np.sqrt((a[np.abs(a) > np.abs(a).max() * .05] ** 2).mean())
        a = a * (.13 / loud)
        a = np.tanh(a * 1.1) / 1.1
        a *= min(1, .93 / np.abs(a).max())
        sf.write(out / f"{key}.ogg", a.astype("f4"), sr, format="OGG", subtype="VORBIS")
        (out / f"{key}.json").write_text(json.dumps({"len": round(len(a) / sr, 2), "v": shapes}))
    print("VOICES", w, len(mine))
