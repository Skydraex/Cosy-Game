"""Emotes: wave, happy dance, clap, think, shrug, laugh, sleepy yawn."""
import math
from ..engine import Clip, Key, P, D, R, Hand, Tool, OnTool, Foot
from ..poses import merge
from .emote_wheel import idle_stand

HIP_L = Hand(P(-0.30, 0.02, 0.64), D(0.2, 0.3, -1), D(-1, 0.1, 0.2))
HIP_R = Hand(P(0.30, 0.02, 0.64), D(-0.2, 0.3, -1), D(1, 0.1, 0.2))
DOWN_L = Hand(P(-0.36, 0.04, 0.60), D(-0.1, 0.1, -1), D(-1, 0, 0))
DOWN_R = Hand(P(0.36, 0.04, 0.60), D(0.1, 0.1, -1), D(1, 0, 0))


def make(c):
    out = []
    idle = idle_stand(c, -1.0)      # Emotes / AD round 78: blend from and to the CURRENT player idle
    # ------------------------------------------------------------------ wave
    up = merge(idle, hips_loc=P(-0.01, 0, -0.01), chest=R(fwd=-4, side=-4, turn=-6), head=R(fwd=-4, side=-8, turn=-4),
               hand_l=HIP_L, elbow_r=P(1.0, 0.2, 0.8))
    def wv(ang, bob):
        f = D(0.75 * math.sin(math.radians(ang)), 0.2, math.cos(math.radians(ang)))
        # AD round 78: the whole forearm swings from the elbow (hand travels ~0.3 m), not just the wrist
        return merge(up, hips_loc=P(-0.03 + 0.01 * math.sin(math.radians(ang)), 0, -0.01 - bob),
                     chest=R(fwd=-5, side=-6 + ang * 0.06, turn=-8), head=R(fwd=-6, side=-10 + ang * 0.2, turn=-6),
                     hand_r=Hand(P(0.44 + 0.15 * math.sin(math.radians(ang)), 0.16, 1.46 - 0.03 * abs(math.sin(math.radians(ang)))), f, D(0, -1, 0.1)),
                     elbow_r=P(1.0, 0.1, -0.4))
    keys = [Key(0.0, idle, stop=True),
            Key(0.20, merge(idle, hips_loc=P(0, 0, -0.05), chest=R(fwd=4), head=R(fwd=6),
                            hand_r=Hand(P(0.34, 0.08, 0.72), D(0.3, 0.2, -1), D(1, 0, 0)), hand_l=HIP_L), "inout", stop=True),
            Key(0.42, wv(-25, 0.0), "back", stop=True)]
    t = 0.42
    for i, ang in enumerate([34, -34, 34, -34, 28]):
        t += 0.2
        keys.append(Key(t, wv(ang, 0.025 if i % 2 == 0 else 0.0), "inout"))
    keys.append(Key(t + 0.45, idle, "inout", stop=True))
    out.append(Clip("emote_wave", round(t + 0.45, 2), keys, replaces="Cheer",
                    notes="Bright friendly wave: dip, hand pops up beside the head, five waves with a bob, hand on hip."))

    # ------------------------------------------------------------------ happy dance (loop, 4 beats)
    beat = 0.4
    def dance(i):
        side = 1 if i % 2 == 0 else -1
        d = merge(idle, hips_loc=P(0.05 * side, 0, -0.07), hips=R(side=-6 * side, turn=8 * side),
                  spine=R(side=4 * side), chest=R(fwd=4, side=8 * side, turn=-6 * side),
                  head=R(fwd=4, side=-10 * side, turn=6 * side),
                  foot_l=Foot(P(-0.04, 0.02, 0.05 if side < 0 else 0.0), R(fwd=-25 if side < 0 else 0)),
                  foot_r=Foot(P(0.04, 0.02, 0.05 if side > 0 else 0.0), R(fwd=-25 if side > 0 else 0)))
        if i == 0:
            d.update(hand_r=Hand(P(0.40, 0.10, 1.52), D(0.3, 0, 1), D(1, -0.3, 0)), hand_l=HIP_L, elbow_r=P(1, 0, 0.8),
                     fingers_r="fist", fingers_l="relaxed")
        elif i == 1:
            d.update(hand_r=Hand(P(0.30, 0.30, 0.90), D(0.3, 0.6, 0.3), D(0.4, -0.4, 0.8)),
                     hand_l=Hand(P(-0.30, 0.30, 0.90), D(-0.3, 0.6, 0.3), D(-0.4, -0.4, 0.8)),
                     fingers_l="open", fingers_r="open")
        elif i == 2:
            d.update(hand_l=Hand(P(-0.40, 0.10, 1.52), D(-0.3, 0, 1), D(-1, -0.3, 0)), hand_r=HIP_R, elbow_l=P(-1, 0, 0.8),
                     fingers_l="fist", fingers_r="relaxed")
        else:
            d.update(hand_r=Hand(P(0.50, 0.24, 1.02), D(0.6, 0.2, 0.6), D(0, -1, 0)),
                     hand_l=Hand(P(-0.50, 0.24, 1.02), D(-0.6, 0.2, 0.6), D(0, -1, 0)),
                     elbow_r=P(1, -0.3, 0.6), elbow_l=P(-1, -0.3, 0.6), fingers_l="open", fingers_r="open")
        return d
    def lift(i):
        side = 1 if i % 2 == 0 else -1
        d = dance(i)
        d.update(hips_loc=P(0.02 * side, 0, 0.01), chest=R(fwd=-2, side=4 * side), head=R(fwd=-4, side=-4 * side))
        return d
    keys = []
    for i in range(4):
        keys.append(Key(i * beat, dance(i), "in", stop=True))
        keys.append(Key(i * beat + beat * 0.5, lift(i), "out"))
    out.append(Clip("emote_dance", beat * 4, keys, loop=True, replaces="",
                    notes="Loop: bouncy 4-beat happy dance (100 bpm-ish): fist up, jazz arms, other fist, spirit fingers.",
                    events={"beat": 0.0}))

    # ------------------------------------------------------------------ clap (loop, 1 clap)
    apart = merge(idle, hips_loc=P(0, 0, -0.005), chest=R(fwd=-3), head=R(fwd=-4, side=4),
                  hand_r=Hand(P(0.24, 0.40, 1.24), D(-0.2, 0.5, 0.8), D(1, 0.2, 0.1)),
                  hand_l=Hand(P(-0.24, 0.40, 1.24), D(0.2, 0.5, 0.8), D(-1, 0.2, 0.1)))
    clap = merge(idle, hips_loc=P(0, 0, -0.035), chest=R(fwd=2), head=R(fwd=2, side=2),
                 hand_r=Hand(P(0.045, 0.46, 1.22), D(-0.1, 0.4, 0.9), D(1, 0, 0)),
                 hand_l=Hand(P(-0.045, 0.46, 1.22), D(0.1, 0.4, 0.9), D(-1, 0, 0)))
    out.append(Clip("emote_clap", 0.44, [
        Key(0.0, apart, stop=True), Key(0.22, clap, "in", stop=True),
    ], loop=True, impact=0.5, replaces="", notes="Loop: one enthusiastic clap per cycle (impact = hands meet)."))

    # ------------------------------------------------------------------ think (loop)
    chin = Hand(P(0.10, 0.36, 1.27), D(-0.2, 0.3, 1), D(0.8, -0.4, 0), face=True)
    think = merge(idle, hips_loc=P(0.02, 0, -0.02), hips=R(side=-3), chest=R(fwd=2, side=-3, turn=-6),
                  head=R(fwd=-10, side=10, turn=12),
                  hand_r=chin, hand_l=Hand(P(0.10, 0.22, 0.86), D(1, 0.2, 0.1), D(0, 0.3, 1)),
                  elbow_r=P(0.6, -0.2, 0.6))
    think2 = merge(think, head=R(fwd=-12, side=12, turn=18), hips_loc=P(0.025, 0, -0.025),
                   hand_r=Hand(P(0.10, 0.37, 1.30), D(-0.2, 0.3, 1), D(0.8, -0.4, 0), face=True))
    tap = merge(think2, hand_r=Hand(P(0.10, 0.37, 1.25), D(-0.2, 0.35, 1), D(0.8, -0.4, 0), face=True))
    think3 = merge(think, head=R(fwd=-6, side=6, turn=4), chest=R(fwd=3, side=-2, turn=-3))
    out.append(Clip("emote_think", 3.2, [
        Key(0.0, think), Key(0.9, think2), Key(1.05, tap), Key(1.2, think2), Key(1.35, tap), Key(1.5, think2),
        Key(2.3, think3),
    ], loop=True, replaces="", notes="Loop: hand on chin, head tilted, finger taps, eyes drift."))

    # ------------------------------------------------------------------ shrug
    shrug = merge(idle, hips_loc=P(0, 0, 0.015), chest=R(fwd=-5, side=4), spine=R(fwd=-2), head=R(fwd=0, side=14, turn=-6),
                  hand_r=Hand(P(0.44, 0.24, 0.84), D(0.8, 0.5, 0.2), D(0, 0.2, -1)),
                  hand_l=Hand(P(-0.44, 0.24, 0.84), D(-0.8, 0.5, 0.2), D(0, 0.2, -1)),
                  elbow_r=P(0.4, -0.5, 0.4), elbow_l=P(-0.4, -0.5, 0.4))
    out.append(Clip("emote_shrug", 1.5, [
        Key(0.0, idle, stop=True),
        Key(0.22, merge(idle, hips_loc=P(0, 0, -0.04), chest=R(fwd=4), head=R(fwd=4)), "inout", stop=True),
        Key(0.42, shrug, "back", stop=True),
        Key(0.95, merge(shrug, head=R(fwd=2, side=10, turn=-4), hips_loc=P(0, 0, 0.005)), "inout", stop=True),
        Key(1.5, idle, "inout", stop=True),
    ], replaces="", notes="Dip, then palms-up shrug with a head tilt, hold, relax."))

    # ------------------------------------------------------------------ laugh
    belly_r = Hand(P(0.14, 0.30, 0.76), D(-0.6, 0.3, -0.2), D(0.3, 1, 0))
    back = merge(idle, hips_loc=P(0, -0.03, -0.01), hips=R(fwd=-6), spine=R(fwd=-9), chest=R(fwd=-15),
                 head=R(fwd=-26, side=6), hand_r=belly_r,
                 hand_l=Hand(P(-0.40, 0.12, 0.70), D(-0.5, 0.3, -0.6), D(-0.6, -0.2, 0.7)))
    def chuckle(i):
        a = 1 if i % 2 == 0 else -1
        return merge(back, chest=R(fwd=-10 + 3 * a), head=R(fwd=-16 + 5 * a, side=4 - 2 * a),
                     hips_loc=P(0, -0.02, -0.02 - 0.015 * (a + 1)))
    keys = [Key(0.0, idle, stop=True),
            Key(0.18, merge(idle, hips_loc=P(0, 0.01, -0.05), chest=R(fwd=8), head=R(fwd=10)), "inout", stop=True),
            Key(0.40, back, "out")]
    t = 0.40
    for i in range(6):
        t += 0.11
        keys.append(Key(t, chuckle(i), "inout"))
    slap = merge(idle, hips_loc=P(0.02, 0.03, -0.09), hips=R(fwd=5), spine=R(fwd=5), chest=R(fwd=10, turn=-6),
                 head=R(fwd=-6, side=-6), hand_r=Hand(P(0.24, 0.22, 0.46), D(0, 0.6, -0.8), D(0.4, 0, 1)),
                 hand_l=Hand(P(-0.18, 0.30, 0.74), D(0.4, 0.4, -0.4), D(-0.3, 1, 0)))
    keys.append(Key(t + 0.20, slap, "in", stop=True))
    keys.append(Key(t + 0.34, merge(slap, chest=R(fwd=6, turn=-6), head=R(fwd=-10, side=-6)), "out"))
    keys.append(Key(t + 0.48, slap, "in", stop=True))
    keys.append(Key(t + 1.0, idle, "inout", stop=True))
    out.append(Clip("emote_laugh", round(t + 1.0, 2), keys, replaces="",
                    notes="Big belly laugh: rocks back holding the tummy with quick chuckles, then knee slaps.",
                    events={"slap": (t + 0.2) / (t + 1.0)}))

    # ------------------------------------------------------------------ sleepy yawn + stretch
    stretch = merge(idle, hips_loc=P(0, -0.02, 0.02), hips=R(fwd=-4), spine=R(fwd=-6), chest=R(fwd=-12, side=3),
                    head=R(fwd=-22, side=6),
                    foot_l=Foot(P(0, 0, 0.03), R(fwd=-15)), foot_r=Foot(P(0, 0, 0.03), R(fwd=-15)),
                    hand_r=Hand(P(0.52, -0.06, 1.58), D(0.4, -0.1, 1), D(0.3, -1, 0)),
                    hand_l=Hand(P(-0.52, -0.06, 1.58), D(-0.4, -0.1, 1), D(-0.3, -1, 0)),
                    elbow_r=P(1, -0.2, 1.0), elbow_l=P(-1, -0.2, 1.0))
    stretch2 = merge(stretch, chest=R(fwd=-14, side=-3), head=R(fwd=-24, side=-4), hips_loc=P(0, -0.02, 0.03))
    droop = merge(idle, hips_loc=P(0, 0, -0.05), chest=R(fwd=6), spine=R(fwd=3), head=R(fwd=10, side=-10),
                  hand_r=Hand(P(0.14, 0.38, 1.50), D(-0.5, 0.2, 0.8), D(0.4, -0.9, 0), face=True), hand_l=DOWN_L)
    rub = merge(droop, hand_r=Hand(P(0.10, 0.38, 1.54), D(-0.5, 0.2, 0.8), D(0.4, -0.9, 0), face=True))
    out.append(Clip("emote_yawn", 3.4, [
        Key(0.0, idle, stop=True),
        Key(0.35, merge(idle, hips_loc=P(0, 0, -0.05), chest=R(fwd=8), head=R(fwd=10)), "inout", stop=True),
        Key(0.95, stretch, "out"),
        Key(1.6, stretch2, "inout", stop=True),
        Key(2.15, droop, "inout"),
        Key(2.4, rub, "inout"), Key(2.6, droop, "inout"), Key(2.8, rub, "inout"),
        Key(3.4, idle, "inout", stop=True),
    ], replaces="", notes="Big stretch-yawn with arms up and head back, then a droopy eye rub."))
    return out
