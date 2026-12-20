# Sproutling animations, keyed on the rig from build.py. Each action is fn(t) -> pose (see
# mutantkit.bake_actions). Values in studs and degrees; the creature faces -Y, Z is up.
# Walk numbers follow CreatureConfig Sproutling.Walk (trot, Stride per half period, Lift, Bob, Roll)
# so the game and the Blender preview move the same way.
import math

import mutantkit as mk

WALK = {"Period": 0.6, "Stride": 0.36, "Lift": 0.16, "Bob": 0.05, "Roll": 4}  # Period 0.62 in game, 18 frames here
LEGS = ("Leg.FL", "Leg.FR", "Leg.BL", "Leg.BR")
PHASE = {"Leg.FL": 0.0, "Leg.BR": 0.0, "Leg.FR": 0.5, "Leg.BL": 0.5}  # diagonal pairs (trot)


def ss(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def bump(t, a, b, c, d):
    """0 before a, eases to 1 by b, holds, eases back to 0 between c and d."""
    return ss(a, b, t) * (1 - ss(c, d, t))


def blink(t, at, dur=0.16):
    """Eye height 1 -> ~0.08 -> 1 around time `at`."""
    x = abs(t - at) / (dur / 2)
    return 1 - 0.92 * max(0.0, 1 - x) ** 0.6 if x < 1 else 1.0


def hop(t, t0, dur, height):
    """(lift, crouch) of one hop starting at t0: crouch, take off, parabola, soft landing crouch."""
    pre, land = 0.12 * dur, 0.18 * dur
    air = dur - pre - land
    u = t - t0
    if u < 0 or u > dur:
        return 0.0, 0.0
    if u < pre:
        return 0.0, math.sin(math.pi * u / pre) * 0.6
    if u < pre + air:
        a = (u - pre) / air
        return height * 4 * a * (1 - a), 0.0
    a = (u - pre - air) / land
    return 0.0, math.sin(math.pi * a) * (1 - 0.3 * a)  # landing squash fades out


class Poser:
    def __init__(self, heads):
        self.h = heads

    def d(self, bone, rot=(0, 0, 0), move=(0, 0, 0)):
        return mk.pose_delta(self.h[bone], rot, move)

    def base(self, t, root_z=0.0, crouch=0.0, body_rot=(0, 0, 0), head_rot=(0, 0, 0), eyes=(1.0, 1.0),
             eye_roll=0.0, stem_rot=(0, 0, 0), leaf_up=0.0, leaf_l=0.0, leaf_r=0.0, legs=None, breathe=0.0):
        """One pose from a few readable controls. crouch: 0..1 body lowered into the legs.
        eyes: (width, height) scale; eye_roll: + tilts the inner corners down (angry), - up (sad).
        leaf_up: crown leaves raised (+) or drooping (-), degrees."""
        body_move = (0, 0, -0.06 * crouch + breathe)
        body = self.d("Body", body_rot, body_move)
        pose = {
            "Root": (self.d("Root", move=(0, 0, root_z)), None),
            "Body": (body, None),
            "Head": (self.d("Head", head_rot), None),
            "Stem": (self.d("Stem", stem_rot), None),
            "Leaf.L": (self.d("Leaf.L", (0, leaf_up + leaf_l, 0)), None),
            "Leaf.R": (self.d("Leaf.R", (0, -(leaf_up + leaf_r), 0)), None),
        }
        for side, bone in ((-1, "Eye.L"), (1, "Eye.R")):
            # eye bone points out of the face (local Y); local X across, local Z up
            pose[bone] = (self.d(bone, (0, side * eye_roll, 0)), (eyes[0], 1.0, eyes[1]))
        inv = body.inverted()  # paws stay planted: undo the body's motion, then apply their own
        for leg in LEGS:
            own = (legs or {}).get(leg, self.d(leg))
            pose[leg] = (inv @ own, None)
        return pose

    def gait(self, t, period, stride, lift):
        legs = {}
        L = self.h["Leg.FL"][2]  # pivot height = leg length
        for leg in LEGS:
            q = (t / period + PHASE[leg]) % 1.0
            if q < 0.5:  # stance: foot moves back at body speed (no sliding)
                y, z = -stride / 2 + stride * (q / 0.5), 0.0
            else:  # swing: eased forward, lifted
                a = (q - 0.5) / 0.5
                y, z = stride / 2 - stride * ss(0, 1, a), lift * math.sin(math.pi * a)
            ang = math.degrees(math.asin(max(-0.9, min(0.9, y / L))))
            legs[leg] = mk.pose_delta(self.h[leg], (ang, 0, 0), (0, 0, z))
        return legs


def actions(rig):
    P = Poser(mk.rest_heads(rig))
    W = WALK

    def idle(t):  # 4 s loop: breathing, two blinks, a look to each side, swaying crown
        look = 16 * bump(t, 1.2, 1.6, 2.1, 2.5) - 11 * bump(t, 2.5, 2.9, 3.3, 3.75)
        e = min(blink(t, 0.9), blink(t, 3.05))
        return P.base(t, breathe=0.012 * math.sin(2 * math.pi * t / 2), head_rot=(0, -look * 0.2, look),
                      eyes=(1, e), stem_rot=(0, 3 * math.sin(2 * math.pi * t / 4), 0),
                      leaf_l=4 * math.sin(2 * math.pi * t / 2 - 0.6), leaf_r=4 * math.sin(2 * math.pi * t / 2 - 1.1))

    def walk(t):  # one trot cycle, in place (the game moves the model)
        p = 2 * math.pi * t / W["Period"]
        bob = W["Bob"] * (1 - math.cos(2 * p)) / 2
        return P.base(t, breathe=bob, body_rot=(0, W["Roll"] * math.sin(p), 0), head_rot=(-2 * math.sin(2 * p), -W["Roll"] * 0.5 * math.sin(p), 0),
                      stem_rot=(0, -6 * math.sin(p - 0.8), 0),
                      leaf_l=7 * math.sin(p - 1.2), leaf_r=-7 * math.sin(p - 1.2), legs=P.gait(t, W["Period"], W["Stride"], W["Lift"]))

    def hops(t, times, dur, height):
        lift = crouch = 0.0
        for t0 in times:
            a, c = hop(t, t0, dur, height)
            lift, crouch = lift + a, crouch + c
        return lift, crouch

    def happy(t):  # 1.5 s: two hops, squinting smile eyes, leaves flapping
        lift, crouch = hops(t, (0.1, 0.75), 0.6, 0.32)
        joy = bump(t, 0.0, 0.15, 1.3, 1.5)
        flap = 14 * math.sin(2 * math.pi * t / 0.3) * joy
        return P.base(t, root_z=lift, crouch=crouch, eyes=(1.05, 1 - 0.45 * joy), head_rot=(-6 * lift / 0.32, 0, 0),
                      leaf_up=10 * joy + flap, stem_rot=(-8 * crouch, 0, 0))

    def curious(t):  # 2.4 s: head tilts and leans in, eyes widen, crown leaf twitches
        a = bump(t, 0.1, 0.5, 1.8, 2.3)
        twitch = 12 * math.sin(2 * math.pi * (t - 1.0) / 0.25) * bump(t, 0.95, 1.05, 1.35, 1.45)
        return P.base(t, head_rot=(5 * a, 0, 8 * a), body_rot=(4 * a, 14 * a * 0.6, 0), eyes=(1 + 0.08 * a, 1 + 0.1 * a),
                      stem_rot=(0, 8 * a, 0), leaf_r=twitch, leaf_up=6 * a)

    def surprised(t):  # 1.4 s: jolt up and back, wide eyes, leaves raised, wobble that dies out
        jolt = math.sin(math.pi * min(1.0, t / 0.22)) if t < 0.22 else 0.0
        wob = 7 * math.exp(-4.5 * t) * math.sin(16 * t)
        a = bump(t, 0.0, 0.08, 0.9, 1.4)
        return P.base(t, root_z=0.12 * jolt, body_rot=(-6 * a + wob, 0, 0), eyes=(1 + 0.22 * a, 1 + 0.3 * a),
                      leaf_up=26 * a + wob * 1.5, stem_rot=(-10 * a, 0, 0))

    def angry(t):  # 2 s loop: frowning eyes, lowered head, tense trembling body and leaves
        tr = math.sin(2 * math.pi * t * 9)
        return P.base(t, head_rot=(7, 0, 0), body_rot=(0, 1.2 * tr, 0), eyes=(1.02, 0.66), eye_roll=14,
                      crouch=0.25 + 0.04 * math.sin(2 * math.pi * t), leaf_up=12 + 3 * tr, stem_rot=(4, 0, 0))

    def sad(t):  # 3 s loop: drooping head and leaves, eyes tilted down at the sides, slow breaths
        b = math.sin(2 * math.pi * t / 3)
        return P.base(t, head_rot=(10 + 1.5 * b, 0, 0), eyes=(0.98, 0.82), eye_roll=-12, breathe=0.008 * b,
                      crouch=0.2, leaf_up=-24 + 2 * b, stem_rot=(14, 0, 0))

    def sleep(t):  # 4 s loop: closed eyes, settled body, lowered leaves, slow deep breathing
        b = math.sin(2 * math.pi * t / 4)
        return P.base(t, crouch=0.7, breathe=0.018 * b, head_rot=(9 + 2 * b, 0, 3), eyes=(1.0, 0.07),
                      leaf_up=-30 + 3 * b, stem_rot=(18 + 2 * b, 0, 6))

    def hatch(t):  # 3 s: surprise -> joy -> three hops -> settle
        surprise = bump(t, 0.0, 0.1, 0.45, 0.6)
        joy = bump(t, 0.5, 0.7, 2.7, 3.0)
        lift, crouch = hops(t, (0.85, 1.45, 2.05), 0.58, 0.36)
        flap = 14 * math.sin(2 * math.pi * t / 0.3) * joy
        return P.base(t, root_z=lift, crouch=crouch, body_rot=(-7 * surprise, 0, 0),
                      eyes=(1 + 0.22 * surprise, 1 + 0.3 * surprise - 0.42 * joy),
                      leaf_up=26 * surprise + 10 * joy + flap, stem_rot=(-10 * surprise - 6 * crouch, 0, 0))

    return {"Idle": (4.0, idle), "Walk": (W["Period"], walk), "Happy": (1.5, happy), "Curious": (2.4, curious),
            "Surprised": (1.4, surprised), "Angry": (2.0, angry), "Sad": (3.0, sad), "Sleep": (4.0, sleep),
            "Hatch": (3.0, hatch)}
