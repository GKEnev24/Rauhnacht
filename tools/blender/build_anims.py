"""Retargets the CC0 Universal Animation Library and CMU motion capture onto the shared skeleton,
adds hand-made attacks, and writes game/assets/anims.glb.

blender -b -P tools/blender/build_anims.py [-- preview]
"""
import glob
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).parent))
import skel

UAL = {"DEF-hips": "pelvis", "DEF-spine.001": "spine_01", "DEF-spine.002": "spine_02", "DEF-spine.003": "spine_03", "DEF-neck": "neck_01", "DEF-head": "head", "Head": "head"}
for s in "LR":
    for a, b in (("shoulder", "clavicle"), ("upper_arm", "upperarm"), ("forearm", "lowerarm"), ("hand", "hand"), ("thigh", "thigh"), ("shin", "calf"), ("foot", "foot"), ("toe", "ball")):
        UAL[f"DEF-{a}.{s}"] = f"{b}_{s.lower()}"
    for f in ("index", "middle", "ring", "pinky"):
        for i in "123":
            UAL[f"DEF-f_{f}.0{i}.{s}"] = f"{f}_0{i}_{s.lower()}"
    for i in "123":
        UAL[f"DEF-thumb.0{i}.{s}"] = f"thumb_0{i}_{s.lower()}"
SKIP = ("Swim", "Driving", "Dance", "Farm", "TPose", "TalkingPhone", "Punch_Enter", "Pistol_Aim")
CMU = {"Hips": "pelvis", "LowerBack": "spine_01", "Spine": "spine_02", "Spine1": "spine_03", "Neck1": "neck_01", "Head": "head"}
for S, s in (("Left", "l"), ("Right", "r")):
    CMU |= {f"{S}Shoulder": f"clavicle_{s}", f"{S}Arm": f"upperarm_{s}", f"{S}ForeArm": f"lowerarm_{s}", f"{S}Hand": f"hand_{s}", f"{S}UpLeg": f"thigh_{s}", f"{S}Leg": f"calf_{s}", f"{S}Foot": f"foot_{s}", f"{S}ToeBase": f"ball_{s}"}

skel.clear()
want = skel.rest()
heads = {k: np.array(m.translation) for k, m in want.items()}
arm = bpy.data.armatures.new("rig")
rig = bpy.data.objects.new("rig", arm)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
from json import loads
parents = loads((Path(__file__).parent / "parents.json").read_text())
for n, m in want.items():
    e = arm.edit_bones.new(n)
    e.length = .1
    e.matrix = m
    if parents[n]:
        e.parent = arm.edit_bones[parents[n]]
bpy.ops.object.mode_set(mode="OBJECT")
for p in rig.pose.bones:
    p.rotation_mode = "QUATERNION"
TR = {k: np.array(m.to_3x3()) for k, m in want.items()}
TA = skel.anatomy(heads)
made = {}


def retarget(src, names, act, out, lo=None, hi=None, step=1, in_place=False):
    """Read a source armature frame by frame and bake its motion on our rig."""
    src.animation_data_create()
    src.animation_data.action = act
    W = src.matrix_world.to_3x3().normalized()
    sc = src.matrix_world.to_scale().x
    bones = {names.get(b.name, b.name): b.name for b in src.data.bones if names.get(b.name, b.name) in want and names.get(b.name, b.name) != "Root"}
    sr = {t: np.array(W @ src.data.bones[s].matrix_local.to_3x3()) for t, s in bones.items()}
    sh = {t: np.array(src.matrix_world @ src.data.bones[s].head_local) for t, s in bones.items()}
    sa = skel.anatomy(sh) if "index_01_l" in sh else {}
    if not sa:  # no fingers in this capture: arms and legs only
        for s, sx in (("l", 1), ("r", -1)):
            P = lambda n: sh[f"{n}_{s}"]
            hinge = np.array([0, 0, -sx])
            sa[f"upperarm_{s}"] = skel.frame(P("lowerarm") - P("upperarm"), hinge)
            sa[f"lowerarm_{s}"] = skel.frame(P("hand") - P("lowerarm"), hinge)
            sa[f"hand_{s}"] = skel.frame(P("hand") - P("lowerarm"), (0, 0, sx))
            sa[f"thigh_{s}"] = skel.frame(P("calf") - P("thigh"), (1, 0, 0))
            sa[f"calf_{s}"] = skel.frame(P("foot") - P("calf"), (1, 0, 0))
    k = heads["pelvis"][2] / sh["pelvis"][2]
    a, b = (int(v) for v in act.frame_range)
    a, b = a if lo is None else lo, b if hi is None else hi
    rots, hips = {t: [] for t in bones}, []
    for f in np.arange(a, b + 1e-6, step):
        bpy.context.scene.frame_set(int(f), subframe=float(f - int(f)))
        for t, s in bones.items():
            now = np.array(W @ src.pose.bones[s].matrix.to_3x3().normalized())
            delta = now @ sr[t].T
            rots[t].append(delta @ sa[t] @ TA[t].T @ TR[t] if t in sa and t in TA else delta @ TR[t])
        hips.append((np.array(src.matrix_world @ src.pose.bones[bones["pelvis"]].head) - sh["pelvis"]) * k + heads["pelvis"])
    hips = np.array(hips)
    if in_place:
        hips[:, :2] = heads["pelvis"][:2] + (hips[:, :2] - hips[:, :2].mean(0)) * 0 + (hips[:, :2] - np.linspace(hips[0, :2], hips[-1, :2], len(hips)))
    made[out] = (rots, hips)
    return rots, hips


def load(path):
    before = set(bpy.data.objects)
    if path.endswith(".bvh"):
        bpy.ops.import_anim.bvh(filepath=path, global_scale=.056, rotate_mode="QUATERNION", axis_forward="-Z", axis_up="Y", use_fps_scale=False)
    else:
        bpy.ops.import_scene.gltf(filepath=path, disable_bone_shape=True)
    new = [o for o in bpy.data.objects if o not in before]
    return next(o for o in new if o.type == "ARMATURE"), new


bpy.context.scene.render.fps = 30
for path in sorted(glob.glob(str(skel.TOOLS / "ual" / "**" / "*Standard.glb"), recursive=True)):
    acts = set(bpy.data.actions)
    src, new = load(path)
    for t in src.animation_data.nla_tracks if src.animation_data else []:
        t.mute = True
    for act in [a for a in bpy.data.actions if a not in acts]:
        n = act.name.split("_Armature")[0].split("_Rig")[0]
        if any(k in n for k in SKIP):
            continue
        retarget(src, UAL, act, n)
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
for f, segs in {}.items():
    pass
print("retargeted", len(made))
import moves
moves.author(made, heads, TR, TA, parents)
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
for n, (rots, hips) in made.items():
    skel.bake(rig, n, rots, hips)
rig.animation_data.action = None
if "preview" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=str(skel.TOOLS / "tmp" / "anims.blend"))
out = skel.GAME / "assets" / "anims.glb"
bpy.ops.export_scene.gltf(filepath=str(out), export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=False, export_optimize_animation_size=False, export_yup=True, export_def_bones=False)
print("wrote", out, round(out.stat().st_size / 1e6, 1), "MB", len(made), "actions")
