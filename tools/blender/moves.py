"""Moves cut, blended and posed from the retargeted clips. A clip is (rots, hips): world rotations per bone, pelvis path."""
import json
import math
from pathlib import Path

import kills
import numpy as np
from scipy_free import slerp

ROOT = Path(__file__).resolve().parents[2]
LOWER = ("pelvis", "thigh", "calf", "foot", "ball")


def rot(axis, deg):
    a = math.radians(deg)
    x, y, z = axis
    c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
    return np.array([[t * x * x + c, t * x * y - s * z, t * x * z + s * y], [t * x * y + s * z, t * y * y + c, t * y * z - s * x], [t * x * z - s * y, t * y * z + s * x, t * z * z + c]])


X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


class Clip:
    parents = {}

    def __init__(self, rots, hips):
        self.r, self.h = {k: np.array(v) for k, v in rots.items()}, np.array(hips)

    def __len__(self):
        return len(self.h)

    def cut(self, a, b):
        n = len(self)
        a, b = int(round(a * 30)), min(int(round(b * 30)) + 1, n)
        return Clip({k: v[a:b] for k, v in self.r.items()}, self.h[a:b])

    def speed(self, k):
        """k may be a number or a list of (time in, time out) pairs for easing."""
        n = len(self)
        if isinstance(k, (int, float)):
            t = np.linspace(0, n - 1, max(2, int(round((n - 1) / k)) + 1))
        else:
            a, b = np.array(k).T * 30
            t = np.interp(np.arange(int(round(b[-1])) + 1), b, a).clip(0, n - 1)
        i = np.floor(t).astype(int).clip(0, n - 2)
        f = t - i
        return Clip({q: slerp(v[i], v[i + 1], f) for q, v in self.r.items()}, self.h[i] * (1 - f)[:, None] + self.h[i + 1] * f[:, None])

    def then(self, o, blend=.12):
        m = max(1, int(round(blend * 30)))
        w = np.linspace(0, 1, m + 2)[1:-1]
        w = w * w * (3 - 2 * w)
        r = {}
        for k in self.r:
            b = o.r.get(k)
            if b is None:
                continue
            a = self.r[k]
            mid = slerp(np.repeat(a[-1:], m, 0), np.repeat(b[:1], m, 0), w)
            r[k] = np.concatenate([a, mid, b])
        return Clip(r, np.concatenate([self.h, self.h[-1] * (1 - w)[:, None] + o.h[0] * w[:, None], o.h]))

    def hold(self, t, seconds):
        i = min(int(t * 30), len(self) - 1)
        n = int(seconds * 30) + 1
        return Clip({k: np.repeat(v[i:i + 1], n, 0) for k, v in self.r.items()}, np.repeat(self.h[i:i + 1], n, 0))

    def kids(self, bone):
        out = [bone]
        for k in self.r:
            p = k
            while p:
                p = self.parents.get(p)
                if p == bone:
                    out.append(k)
                    break
        return out

    def turn(self, bone, axis, deg):
        """Rotate a bone and everything under it about a world axis; deg is a number or one value per frame (or keys)."""
        n = len(self)
        if isinstance(deg, list):
            t, v = np.array(deg, float).T
            s = np.arange(n) / 30
            i = np.searchsorted(t, s, "right").clip(1, len(t) - 1)
            f = ((s - t[i - 1]) / (t[i] - t[i - 1])).clip(0, 1)
            f = f * f * (3 - 2 * f)
            deg = v[i - 1] * (1 - f) + v[i] * f
        deg = np.broadcast_to(deg, n)
        R = np.stack([rot(axis, d) for d in deg])
        r = dict(self.r)
        for k in self.kids(bone):
            r[k] = R @ r[k]
        return Clip(r, self.h)

    def shift(self, xyz):
        """Move the hips: a vector or keys (t, x, y, z)."""
        v = np.array(xyz, float)
        if v.ndim == 2:
            s = np.arange(len(self)) / 30
            v = np.stack([np.interp(s, v[:, 0], v[:, k]) for k in (1, 2, 3)], 1)
        return Clip(self.r, self.h + v)

    def legs(self, o):
        """Keep this upper body on another clip's legs."""
        n = len(self)
        i = np.arange(n) % len(o)
        r = {k: (o.r[k][i] if k.startswith(LOWER) else v) for k, v in self.r.items()}
        return Clip(r, o.h[i])

    def back(self):
        return Clip({k: v[::-1] for k, v in self.r.items()}, self.h[::-1])

    def in_place(self):
        h = self.h.copy()
        h[:, :2] = h[0, :2]
        return Clip(self.r, h)

    def wobble(self, bone, axis, deg, period):
        n = len(self)
        return self.turn(bone, axis, deg * np.sin(np.arange(n) / (n - 1) * 2 * np.pi * max(1, round(n / 30 / period))))


def strafe(c, yaw):
    """Legs run off to one side while the chest keeps facing forward."""
    hip = yaw * .8
    c = c.turn("pelvis", Z, hip)
    return c.turn("spine_01", Z, -hip * .45).turn("spine_02", Z, -hip * .3).turn("spine_03", Z, -hip * .25)


def author(made, heads, TR, TA, parents):
    Clip.parents = parents
    C = {k: Clip(*v) for k, v in made.items()}
    idle, ready = C["Idle_Loop"], C["Sword_Idle"]
    jog, walk, sprint = C["Jog_Fwd_Loop"], C["Walk_Loop"], C["Sprint_Loop"]
    guard = C["Sword_Block"].hold(.35, 1.6).wobble("spine_02", X, 1.2, 1.6)
    out = {}
    # A fighting stance that is less of a squat than the library's
    stance = idle.turn("spine_01", X, 7).turn("spine_02", Z, 14).turn("upperarm_r", X, -14).turn("lowerarm_r", X, -34).turn("upperarm_l", Y, -10).turn("lowerarm_l", X, -48)
    out["stance"] = stance
    for n, c, k in (("walk", walk, 1), ("jog", jog, 1)):
        out |= {f"{n}_f": c, f"{n}_l": strafe(c, 90), f"{n}_r": strafe(c, -90), f"{n}_b": c.back()}
    out["sprint"] = sprint
    out["prowl"] = C["Crouch_Fwd_Loop"]
    out["shamble"] = C["Zombie_Walk_Fwd_Loop"]
    out["lurk"] = C["Zombie_Idle_Loop"]
    out["guard"] = guard
    out["guard_walk"] = Clip({k: np.repeat(v[:1], len(walk), 0) for k, v in guard.r.items()}, np.repeat(guard.h[:1], len(walk), 0)).legs(walk)
    # Player's axe
    A, B, D = C["Sword_Regular_A"], C["Sword_Regular_B"], C["Sword_Regular_C"]
    out["light_1"] = A.then(C["Sword_Regular_A_Rec"], .04)
    out["light_2"] = B.then(C["Sword_Regular_B_Rec"], .04)
    out["light_3"] = D
    out["light_4"] = C["Sword_Attack"].cut(.12, 1.5)
    slam = C["OverhandThrow"]
    out["heavy"] = slam.cut(0, 1.33).turn("spine_01", X, [(0, 0), (.3, -10), (.5, 14), (.9, 8), (1.33, 0)])
    out["charge_hold"] = slam.hold(.2, 1.2).turn("spine_01", X, -10).wobble("spine_02", X, 1.5, .4)
    out["dash_attack"] = C["Sword_Dash_RM"].in_place()
    out["roll"] = C["Roll"].in_place()
    out["parry"] = C["Sword_Block"].cut(.05, .75).speed(1.3).turn("spine_02", Z, [(0, 0), (.12, 26), (.25, -20), (.5, 0)])
    out["riposte"] = B.cut(.05, .53).speed(1.5).then(C["Sword_Regular_B_Rec"], .05)
    out["execute"] = slam.speed([(0, 0), (.25, .45), (.55, .62), (1.33, 1.6)]).turn("spine_01", X, [(0, 0), (.45, -14), (.62, 20), (1.1, 16), (1.6, 0)])
    out["cast"] = C["Spell_Simple_Enter"].then(C["Spell_Simple_Shoot"], .03).then(C["Spell_Simple_Exit"], .05)
    out["drink"] = C["Consume"]
    # Being hit
    flinch = lambda x, z: stance.cut(0, .6).turn("spine_01", X, [(0, 0), (.08, x), (.3, x * .5), (.6, 0)]).turn("spine_02", Z, [(0, 0), (.08, z), (.35, z * .4), (.6, 0)]).turn("neck_01", X, [(0, 0), (.1, x * 1.2), (.6, 0)]).shift([(0, 0, 0, 0), (.1, 0, .06, -.05), (.6, 0, 0, 0)])
    out["hit_f"], out["hit_l"], out["hit_r"] = flinch(-22, 0), flinch(-8, -32), flinch(-8, 32)
    out["knockdown"] = C["Hit_Knockback"].in_place()
    out["getup"] = C["LayToIdle"]
    kneel = C["Fixing_Kneeling"]
    out["broken"] = kneel.hold(1.2, 2.0).turn("spine_01", X, 16).turn("neck_01", X, 22).turn("upperarm_l", X, 26).turn("upperarm_r", X, 24).wobble("spine_02", X, 3, 1.0)
    # On the knees, but the face comes up to speak
    out["broken_say"] = kneel.hold(1.2, 3.0).turn("spine_01", X, -12).turn("neck_01", X, -20).turn("upperarm_l", X, 14).turn("upperarm_r", X, 12).wobble("spine_02", X, 2.5, 1.5)
    out["death_1"], out["death_2"] = C["Death01"], C["Hit_Knockback"].in_place().then(C["Hit_Knockback"].hold(.83, .3), .05)
    out["death_3"] = stance.cut(0, .1).then(out["broken"].cut(0, .6), .4).then(C["Death01"].hold(2.4, .3).in_place(), .6)
    # Bigger things
    big = stance.turn("upperarm_l", Y, -14).turn("upperarm_r", Y, 14)
    out["boss_idle"] = big.wobble("spine_02", X, 3, 2.5)
    arms = lambda c, up, out_: c.turn("upperarm_l", X, up).turn("upperarm_r", X, up).turn("upperarm_l", Y, [(t, -v) for t, v in out_]).turn("upperarm_r", Y, out_)
    out["roar"] = arms(big.cut(0, 2.4), [(0, 0), (.5, 22), (.9, -35), (2.0, -30), (2.4, 0)], [(0, 0), (.5, -8), (.9, 48), (2.0, 44), (2.4, 0)]).turn("spine_01", X, [(0, 0), (.5, 24), (.9, -20), (2.0, -18), (2.4, 0)]).turn("neck_01", X, [(0, 0), (.5, 20), (.9, -26), (2.0, -24), (2.4, 0)]).shift([(0, 0, 0, 0), (.5, 0, 0, -.16), (.9, 0, 0, 0), (2.4, 0, 0, 0)])
    twoh = lambda c, k: c.turn("upperarm_l", X, k)
    out["slam"] = twoh(big.cut(0, 2.0), [(0, 0), (.75, -150), (.95, -165), (1.1, -40), (1.5, -30), (2.0, 0)]).turn("upperarm_r", X, [(0, 0), (.75, -140), (.95, -158), (1.1, -30), (1.5, -22), (2.0, 0)]).turn("spine_01", X, [(0, 0), (.75, -22), (.95, -26), (1.1, 42), (1.5, 38), (2.0, 0)]).legs(big.cut(0, 2.0)).shift([(0, 0, 0, 0), (.75, 0, 0, .03), (1.1, 0, -.1, -.24), (1.5, 0, -.1, -.22), (2.0, 0, 0, 0)])
    out["sweep"] = big.cut(0, 1.9).turn("upperarm_r", X, [(0, 0), (.6, -40), (1.0, -52), (1.5, 0)]).turn("upperarm_r", Z, [(0, 0), (.6, -70), (.8, -74), (1.02, 62), (1.3, 74), (1.9, 0)]).turn("spine_01", Z, [(0, 0), (.6, -34), (.8, -40), (1.02, 34), (1.3, 42), (1.9, 0)]).turn("spine_02", Z, [(0, 0), (.6, -24), (.8, -28), (1.02, 24), (1.3, 30), (1.9, 0)]).turn("lowerarm_r", X, [(0, 0), (.6, 24), (1.0, 34), (1.9, 0)])
    out["backhand"] = out["sweep"].cut(1.2, 1.3).then(out["sweep"].cut(.55, 1.25).back(), .1).then(big.cut(0, .4), .3)
    air = C["NinjaJump_Idle_Loop"].cut(0, .35)
    out["leap"] = C["NinjaJump_Start"].in_place().cut(.35, .95).then(air.turn("upperarm_r", X, -120).turn("upperarm_l", X, -110), .1).then(out["slam"].cut(.98, 2.0), .1)
    out["claw"] = C["Zombie_Scratch"]
    out["grab"] = big.cut(0, 1.8).turn("upperarm_l", X, [(0, 0), (.5, 24), (.75, -78), (1.3, -70), (1.8, 0)]).turn("upperarm_l", Z, [(0, 0), (.5, 60), (.75, -8), (1.3, -14), (1.8, 0)]).turn("spine_01", Z, [(0, 0), (.5, 30), (.75, -30), (1.3, -26), (1.8, 0)]).turn("spine_01", X, [(0, 0), (.75, 18), (1.3, 14), (1.8, 0)])
    out["stomp"] = big.cut(0, 1.6).turn("thigh_l", X, [(0, 0), (.6, -88), (.8, -92), (.94, -6), (1.6, 0)]).turn("calf_l", X, [(0, 0), (.6, 78), (.8, 82), (.94, 4), (1.6, 0)]).turn("spine_01", X, [(0, 0), (.7, -14), (.95, 20), (1.6, 0)]).shift([(0, 0, 0, 0), (.7, -.05, 0, .02), (.95, 0, -.05, -.08), (1.6, 0, 0, 0)])
    out["charge"] = sprint.turn("spine_01", X, 24).turn("neck_01", X, -10)
    out["thrust"] = C["Punch_Cross"].turn("spine_01", X, 6)
    out["bell"] = big.cut(0, 2.0).turn("upperarm_l", X, [(0, 0), (.4, -120), (1.7, -120), (2.0, 0)]).turn("lowerarm_l", X, [(0, 0), (.4, -10), (.6, 20), (.8, -20), (1.0, 20), (1.2, -20), (1.4, 20), (1.7, 0), (2.0, 0)])
    out["bless"] = big.cut(0, 2.6).turn("upperarm_l", X, [(0, 0), (.8, -100), (2.0, -104), (2.6, 0)]).turn("upperarm_r", X, [(0, 0), (.8, -70), (2.0, -72), (2.6, 0)]).turn("upperarm_l", Y, [(0, 0), (.8, -40), (2.0, -44), (2.6, 0)]).turn("neck_01", X, [(0, 0), (.8, -18), (2.0, -18), (2.6, 0)])
    # People: at ease they stand with their feet under them and their hands open
    def ease(c, deg=6.5, open_=.62):
        before = min(np.mean(np.array(fk(c, heads, TR, parents, f"foot_{q}", np.zeros(3)))[:, 2]) for q in "lr")
        c = c.turn("thigh_l", Y, deg).turn("foot_l", Y, -deg).turn("thigh_r", Y, -deg).turn("foot_r", Y, deg)
        after = min(np.mean(np.array(fk(c, heads, TR, parents, f"foot_{q}", np.zeros(3)))[:, 2]) for q in "lr")
        r = dict(c.r)
        for k in r:
            if k.split("_")[0] in ("thumb", "index", "middle", "ring", "pinky"):
                q = "hand_" + k[-1]
                flat = r[q] @ np.array(TR[q]).T @ np.array(TR[k])
                r[k] = slerp(r[k], flat, np.full(len(c), open_))
        return Clip(r, c.h).shift((0, 0, before - after))
    # The library's talker flings a fist at whoever listens: half of that, with open hands
    said = ease(C["Idle_Talking_Loop"])
    still = ease(idle).hold(0, len(said) / 30)
    said = Clip({k: slerp(still.r[k][:len(said)], v, np.full(len(said), .45)) for k, v in said.r.items() if k in still.r}, still.h[:len(said)] * .55 + said.h * .45)
    out |= {"idle": ease(idle), "talk": said, "arms_folded": ease(C["Idle_FoldArms_Loop"], 7, 0), "lantern": C["Idle_Lantern_Loop"], "sit": C["Sitting_Idle_Loop"], "sit_talk": C["Sitting_Talking_Loop"],
            "kneel_work": kneel, "interact": C["Interact"], "pickup": C["PickUp_Table"], "nod": C["Yes"], "no": C["Idle_No_Loop"], "lean": C["Idle_Rail_Loop"], "call": C["Idle_Rail_Call"], "carry": C["Walk_Carry_Loop"],
            "pray": kneel.hold(1.2, 3.0).turn("neck_01", X, 18).wobble("spine_02", X, 1.5, 3), "open": C["Chest_Open"], "push": C["Push_Loop"], "chop": C["TreeChopping_Loop"], "walk_old": ease(walk.speed(.75).turn("spine_01", X, 14).turn("neck_01", X, -8), 0),
            "shoot_idle": C["Pistol_Idle_Loop"], "shoot": C["Pistol_Shoot"], "reload": C["Pistol_Reload"], "throw": slam, "shield": C["Idle_Shield_Loop"], "shield_break": C["Idle_Shield_Break"], "shield_dash": C["Shield_Dash_RM"].in_place(),
            "crouch": C["Crouch_Idle_Loop"], "fall": C["Jump_Loop"], "land": C["Jump_Land"], "jump": C["Jump_Start"], "slide": C["Slide_Loop"], "climb": C["ClimbUp_1m_RM"].in_place(), "hook": C["Melee_Hook"].then(C["Melee_Hook_Rec"], .04)}
    out["ready"] = ready
    # Felling: low on both feet, the back goes down with the blow, so that the axe comes in low across the trunk
    out["fell"] = C["TreeChopping_Loop"].legs(C["Crouch_Idle_Loop"]).turn("spine_01", X, [(0, 8), (.17, 24), (.33, 24), (.62, 8), (1, 8)]).turn("upperarm_l", X, [(0, 0), (.17, 12), (.33, 12), (.62, 0), (1, 0)]).turn("upperarm_r", X, [(0, 0), (.17, 12), (.33, 12), (.62, 0), (1, 0)])
    # Low by a fire, the free hand held out to it, turning a little
    out["warm"] = C["Crouch_Idle_Loop"].turn("spine_01", X, -12).turn("upperarm_l", X, -72).turn("lowerarm_l", X, 8).wobble("hand_l", X, 14, 1.4)
    # On a horn sledge: leaning back a little, legs long and heels against the bar, both hands on the horns in front of him
    ride = C["Sitting_Idle_Loop"].turn("spine_01", X, -10).turn("neck_01", X, 8)
    for q, s in (("l", 1), ("r", -1)):
        ride = ride.turn(f"thigh_{q}", X, -6).turn(f"calf_{q}", X, -42).turn(f"foot_{q}", X, 26).turn(f"upperarm_{q}", X, -58).turn(f"upperarm_{q}", Z, 9 * s).turn(f"lowerarm_{q}", X, 24)
    out["sledge"] = ride
    # Bare hands: the library's boxer, on his guard, on his feet, behind his arms and leaning out of a blow
    fists = C["Punch_Jab"].hold(0, 1.6).wobble("spine_02", X, 1.6, .8).shift([(t * .2, 0, 0, -.012 * (t % 2)) for t in range(9)])
    out["fists"] = fists
    for q, c in (("f", walk), ("b", walk.back()), ("l", strafe(walk, 90)), ("r", strafe(walk, -90))):
        out[f"fists_{q}"] = Clip({k: np.repeat(v[:1], len(c), 0) for k, v in fists.r.items()}, np.repeat(fists.h[:1], len(c), 0)).legs(c)
    out["jab"], out["cross"] = C["Punch_Jab"], C["Punch_Cross"]
    # A wide one from the hip: wound up for everybody to see, and thrown round the guard
    wide = C["Punch_Cross"].speed([(0, 0), (.08, .36), (.2, .5), (1.0, 1.3)])
    out["haymaker"] = wide.turn("spine_01", Z, [(0, 0), (.34, -26), (.52, 24), (.7, 26), (1.3, 0)]).turn("spine_02", Z, [(0, 0), (.34, -16), (.52, 14), (.7, 14), (1.3, 0)]).turn("upperarm_r", Z, [(0, 0), (.34, -44), (.46, -30), (.54, 6), (1.3, 0)]).turn("upperarm_r", X, [(0, 0), (.34, 10), (.5, -12), (1.3, 0)]).turn("neck_01", Z, [(0, 0), (.34, 30), (.52, -26), (.7, -26), (1.3, 0)])
    behind = lambda c, k: c.turn("spine_01", X, k(14)).turn("neck_01", X, k(12)).turn("upperarm_l", X, k(-24)).turn("upperarm_r", X, k(-24)).turn("lowerarm_l", X, k(-16)).turn("lowerarm_r", X, k(-16))
    out["cover"] = behind(fists, lambda v: v)
    out["slip"] = fists.cut(0, .5).turn("spine_01", X, [(0, 0), (.12, -20), (.25, -20), (.5, 0)]).turn("spine_02", Z, [(0, 0), (.12, 16), (.25, 16), (.5, 0)])
    out["fists_hit"] = fists.cut(0, .5).turn("spine_01", X, [(0, 0), (.07, -9), (.5, 0)]).turn("spine_02", Z, [(0, 0), (.07, -13), (.5, 0)]).turn("neck_01", X, [(0, 0), (.07, -20), (.22, -6), (.5, 0)]).turn("neck_01", Z, [(0, 0), (.07, -18), (.5, 0)])
    out["hit_head"], out["hit_chest"] = C["Hit_Head"], C["Hit_Chest"]
    strikes = kills.author(out, C, Clip, stance, heads, TR, parents)
    # When does each move strike? Follow the blade and find where it is fastest.
    hand = np.array(TR["hand_r"])
    dirw = heads["index_01_r"] - heads["pinky_01_r"]
    blade = hand.T @ (dirw / np.linalg.norm(dirw)) * .55
    info = {}
    for n, c in out.items():
        p = np.array(fk(c, heads, TR, parents, "hand_l", np.zeros(3)) if n == "jab" else fk(c, heads, TR, parents, "hand_r", blade))
        v = np.linalg.norm(np.diff(p, axis=0), axis=1) * 30
        k = int(v.argmax()) if len(v) else 0
        on = [i for i in range(len(v)) if v[i] > v[k] * .55 and abs(i - k) < 7]
        info[n] = {"len": round((len(c) - 1) / 30, 3), "hit": [round(min(on) / 30, 3), round((max(on) + 1) / 30, 3)] if on else [0, 0]} | strikes.get(n, {})
    (ROOT / "game" / "assets" / "moves.json").write_text(json.dumps(info, indent=0))
    made.clear()
    made.update({k: (c.r, c.h) for k, c in out.items()})


def fk(c, heads, TR, parents, bone, off):
    chain, b = [], bone
    while b and b != "Root":
        chain.append(b)
        b = parents[b]
    chain = chain[::-1]
    out = []
    for f in range(len(c)):
        p = c.h[f].copy()
        for a, b in zip(chain, chain[1:]):
            p = p + c.r[a][f] @ np.array(TR[a]).T @ (heads[b] - heads[a])
        out.append(p + c.r[bone][f] @ off)
    return out
