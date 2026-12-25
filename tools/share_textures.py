"""Stores a picture that several people wear only once: exact copies in game/assets/people/tex become one file, shared_<hash>.

Run after tools/blender/people.py, then import the project again: python tools/share_textures.py
"""
import hashlib
import json
from collections import defaultdict
from pathlib import Path

PEOPLE = Path(__file__).resolve().parent.parent / "game" / "assets" / "people"
TEX = PEOPLE / "tex"

same = defaultdict(list)
for f in sorted(TEX.iterdir()):
    if f.suffix in (".jpg", ".png"):
        # Bump maps and colours are imported differently, so the same picture in both uses stays two
        same[hashlib.md5(f.read_bytes()).hexdigest()[:12] + ("_n" if f.stem.endswith("_n") else ""), f.suffix].append(f)

new = {}
for (key, ext), files in same.items():
    if len(files) < 2:
        continue
    to = TEX / f"shared_{key}{ext}"
    if not to.exists():
        to.write_bytes(files[0].read_bytes())
        # Same import settings; Godot fills in the rest
        old = files[0].with_name(files[0].name + ".import")
        if old.exists():
            text = old.read_text(encoding="utf8")
            to.with_name(to.name + ".import").write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n' + text[text.index("[params]"):], encoding="utf8", newline="\n")
    for f in files:
        if f != to:
            new[f"tex/{f.name}"] = f"tex/{to.name}"

for g in PEOPLE.glob("*.gltf"):
    d = json.loads(g.read_text(encoding="utf8"))
    hit = [i for i in d.get("images", []) if i.get("uri") in new]
    for i in hit:
        i["uri"] = new[i["uri"]]
    if hit:
        g.write_text(json.dumps(d, indent="\t"), encoding="utf8", newline="\n")
for old in new:
    f = PEOPLE / old
    f.unlink()
    f.with_name(f.name + ".import").unlink(missing_ok=True)
print(f"{len(new)} copies became {len(set(new.values()))} shared pictures")
