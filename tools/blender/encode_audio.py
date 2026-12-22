"""Encodes the synthesised .wav files to Ogg Vorbis with Blender's bundled audio library."""
from pathlib import Path

import aud

ROOT = Path(__file__).resolve().parents[2]
SRC, DST = ROOT / ".tools" / "tmp" / "audio", ROOT / "game" / "assets" / "audio"
DST.mkdir(parents=True, exist_ok=True)
for w in sorted(SRC.glob("*.wav")):
    s = aud.Sound(str(w))
    rate, ch = s.specs
    s.write(str(DST / f"{w.stem}.ogg"), int(rate), int(ch), aud.FORMAT_S16, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 160000 if ch == 2 else 96000)
print("encoded", len(list(DST.glob("*.ogg"))), "files")
