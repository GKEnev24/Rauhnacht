"""The one skeleton everybody shares. Bone rest orientations are identical on every character,
so an animation made once plays on all of them (Skeleton3D.motion_scale handles height)."""
import json
import os
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
REST = ROOT / "tools" / "blender" / "rest.json"
TOOLS = ROOT / ".tools"
GAME = ROOT / "game"
FINGERS = [f"{f}_0{i}" for f in ("thumb", "index", "middle", "ring", "pinky") for i in (1, 2, 3)]


def save_rest(rig):
    REST.write_text(json.dumps({b.name: [list(r) for r in b.matrix_local] for b in rig.data.bones}))


def rest():
    return {k: Matrix(v) for k, v in json.loads(REST.read_text()).items()}


def canonical(rig):
    """Give a rig the shared bone orientations, keeping its own joint positions."""
    want = rest()
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in rig.data.edit_bones:
        eb.use_connect = False
    for eb in rig.data.edit_bones:
        head, n = eb.head.copy(), eb.length
        m = want[eb.name].to_3x3().to_4x4()
        m.translation = head
        eb.matrix = m
        eb.length = n
    bpy.ops.object.mode_set(mode="OBJECT")


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def frame(d, s):
    """Rotation whose columns are the bone direction, the secondary axis made square to it, and their cross."""
    d = unit(np.asarray(d, float))
    s = np.asarray(s, float)
    s = unit(s - d * np.dot(s, d))
    return np.stack([d, s, np.cross(d, s)], 1)


def anatomy(heads):
    """Anatomical frames at rest for limbs, from joint positions; None where the plain rest delta is right."""
    out = {}
    for s, sx in (("l", 1), ("r", -1)):
        P = lambda n: np.array(heads[f"{n}_{s}"])
        up, fo, ha, mid = P("upperarm"), P("lowerarm"), P("hand"), P("middle_01")
        hinge = np.cross(unit(fo - up), unit(ha - fo))
        if np.linalg.norm(hinge) < .25:  # straight arm in a T pose: elbows fold forward
            hinge = np.array([0, 0, -sx])
        out[f"upperarm_{s}"] = frame(fo - up, hinge)
        out[f"lowerarm_{s}"] = frame(ha - fo, hinge)
        across = P("index_01") - P("pinky_01")
        out[f"hand_{s}"] = frame(mid - ha, np.cross(across, mid - ha))
        for f in ("thumb", "index", "middle", "ring", "pinky"):
            a, b, c = (P(f"{f}_0{i}") for i in (1, 2, 3))
            back = np.cross(across, mid - ha)
            for i, d in ((1, b - a), (2, c - b), (3, c - b)):
                out[f"{f}_0{i}_{s}"] = frame(d, back)
        out[f"thigh_{s}"] = frame(P("calf") - P("thigh"), (1, 0, 0))
        out[f"calf_{s}"] = frame(P("foot") - P("calf"), (1, 0, 0))
    return out


ORDER = None


def order(rig):
    return [b.name for b in rig.data.bones]  # parents always come first


def bake(rig, name, rots, hips, fps=30):
    """rots: {bone: [3x3 world rotation per frame]}, hips: [pelvis world position per frame] -> an action."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    act.slots.new("OBJECT", "rig")
    rig.animation_data.action = act
    rig.animation_data.action_slot = act.slots[0]
    R = {b.name: np.array(b.matrix_local.to_3x3()) for b in rig.data.bones}
    n = len(hips)
    for b in rig.data.bones:
        if b.name == "Root" or b.name not in rots:
            continue
        par = b.parent.name
        local_rest = R[par].T @ R[b.name]
        qs, last = [], None
        for f in range(n):
            pw = rots[par][f] if par in rots else R[par]
            q = Matrix((local_rest.T @ (pw.T @ rots[b.name][f])).tolist()).to_quaternion()
            if last is not None and q.dot(last) < 0:
                q.negate()
            last = q
            qs.append(q)
        path = f'pose.bones["{b.name}"].rotation_quaternion'
        for k in range(4):
            c = act.fcurves.new(path, index=k, action_group=b.name)
            c.keyframe_points.add(n)
            c.keyframe_points.foreach_set("co", np.stack([np.arange(n), [q[k] for q in qs]], 1).ravel())
            c.update()
        if b.name == "pelvis":
            h0 = np.array(b.head_local)
            loc = np.array([R["pelvis"].T @ (hips[f] - h0) for f in range(n)])
            for k in range(3):
                c = act.fcurves.new('pose.bones["pelvis"].location', index=k, action_group=b.name)
                c.keyframe_points.add(n)
                c.keyframe_points.foreach_set("co", np.stack([np.arange(n), loc[:, k]], 1).ravel())
                c.update()
    return act


def clear():
    bpy.ops.wm.read_homefile(use_empty=True)
    if not hasattr(bpy.types.Scene, "MPFB_MARK"):
        try:
            bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
        except Exception:
            pass
