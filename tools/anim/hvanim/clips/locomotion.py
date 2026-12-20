"""Procedural-key locomotion: bouncy happy walk, jog, carry walk. In-place cycles (no root motion).
Natural ground speed (m/s) is stored in the sidecar as "speed": play at speed_scale = velocity / speed."""
import math
from ..engine import Clip, Key, P, D, R, Hand, Tool, OnTool, Foot
from ..poses import merge


def smooth(x):
    return x * x * (3 - 2 * x)


def foot_at(p, duty, L, H, toe=30.0, heel=-18.0):
    """Foot offset (r,f,u) + pitch for one leg at phase p (0 = heel strike at the front)."""
    p %= 1.0
    if p < duty:
        s = p / duty
        f = L / 2 - L * s
        u = 0.0
        # roll onto the toes at the very end of stance
        pitch = 0.0 if s < 0.75 else toe * 0.6 * ((s - 0.75) / 0.25) ** 2
        return f, u, pitch
    s = (p - duty) / (1 - duty)
    f = -L / 2 + L * smooth(s)
    u = H * math.sin(math.pi * s) ** 1.2 + 0.03 * math.sin(math.pi * min(1.0, s * 1.6))
    pitch = (toe * 0.6 * (1 - s) + heel * s) * min(1.0, 4 * math.sin(math.pi * s) + (0.0 if s > 0.5 else 1.0))
    if s > 0.85:
        pitch = heel * (1 - (s - 0.85) / 0.15) * 0.8
    return f, u, pitch


def gait(name, cycle, duty, L, H, bob, bounce, sway, twist, arm_swing, arm_out, lean, head_bob,
         n=16, hands=None, extra=None, speed_note=""):
    keys = []
    for i in range(n):
        p = i / n
        pose = {}
        for side, ph, sx in (("l", p, -1), ("r", p + 0.5, 1)):
            f, u, pitch = foot_at(ph, duty, L, H)
            pose["foot_" + side] = Foot(P(0.0, f, u), R(fwd=-pitch))
            pose["knee_" + side] = P(sx * 0.22, 1.0, 0.45)
        # two bounces per cycle: lowest just after each heel strike
        c2 = math.cos(4 * math.pi * (p - 0.06))
        z = -0.055 - bob * (0.5 + 0.5 * c2) + bounce * max(0.0, -c2) ** 2
        side_r = -sway * math.sin(2 * math.pi * (p + 0.08))       # weight over the stance foot
        pose["hips_loc"] = P(side_r, 0.0, z)
        tw = twist * math.cos(2 * math.pi * p)                      # + = pelvis turned right (left leg forward)
        pose["hips"] = R(fwd=lean * 0.3, side=-sway * 60 * math.sin(2 * math.pi * (p + 0.08)), turn=tw)
        pose["spine"] = R(fwd=lean * 0.3, turn=-tw * 0.4)
        pose["chest"] = R(fwd=lean * 0.6 + 2 * c2, turn=-tw * 0.9,
                          side=sway * 40 * math.sin(2 * math.pi * (p + 0.08)))
        pose["head"] = R(fwd=-lean * 0.8 + head_bob * c2, side=head_bob * 0.8 * math.sin(2 * math.pi * p), turn=tw * 0.2)
        if hands is None:
            a = math.cos(2 * math.pi * p)        # +1: right hand forward (left foot forward)
            for side, sg, sx in (("r", 1, 1), ("l", -1, -1)):
                fwd = arm_swing * a * sg
                up = 0.62 + 0.10 * max(0.0, fwd / max(arm_swing, 1e-6)) ** 2 * (arm_swing / 0.25)
                pose["hand_" + side] = Hand(P(sx * (0.36 + arm_out), 0.03 + fwd, up),
                                            D(sx * 0.15, 0.25 + fwd * 1.5, -1), D(sx * 1, 0.1, 0.1))
                pose["elbow_" + side] = P(sx * 0.6, -0.6, 0.8)
        else:
            pose.update(hands(p))
        if extra:
            pose.update(extra(p))
        keys.append(Key(cycle * p, pose, "smooth"))
    speed = 2 * L / (2 * duty * cycle) if duty > 0 else 0.0
    return keys, speed


def make(c):
    out = []
    # ------------------------------------------------------------------ happy walk: bouncy, arms swinging high
    keys, speed = gait("walk_happy", cycle=0.84, duty=0.56, L=0.30, H=0.09, bob=0.02, bounce=0.035,
                       sway=0.025, twist=10, arm_swing=0.20, arm_out=0.02, lean=-2, head_bob=5)
    cl = Clip("walk_happy", 0.84, keys, loop=True, replaces="Walking_A",
              notes="Bouncy happy walk (in place). Natural ground speed in 'speed'.", delay={"head": 0.08, "chest": 0.03})
    cl.events = {"step_l": 0.0, "step_r": 0.5}
    cl.speed = speed
    out.append(cl)
    # ------------------------------------------------------------------ jog: flight phase, forward lean, pumping arms
    def jog_hands(p):
        a = math.cos(2 * math.pi * p)
        d = {}
        for side, sg, sx in (("r", 1, 1), ("l", -1, -1)):
            fwd = 0.16 * a * sg
            d["hand_" + side] = Hand(P(sx * 0.30, 0.10 + fwd, 0.82 + 0.10 * max(0, a * sg)),
                                     D(-sx * 0.5, 0.6, 0.3), D(sx * 0.6, -0.2, 0.8))
            d["elbow_" + side] = P(sx * 0.5, -0.8, 0.6)
        return d
    keys, speed = gait("jog", cycle=0.52, duty=0.36, L=0.36, H=0.16, bob=0.015, bounce=0.06,
                       sway=0.015, twist=14, arm_swing=0.0, arm_out=0.0, lean=10, head_bob=3, hands=jog_hands)
    cl = Clip("jog", 0.52, keys, loop=True, replaces="Running_A",
              notes="Springy jog with a flight phase and pumping arms (in place).", delay={"head": 0.05, "chest": 0.02})
    cl.events = {"step_l": 0.0, "step_r": 0.5}
    cl.speed = speed
    out.append(cl)
    # ------------------------------------------------------------------ carry walk: box held in front, careful steps
    def carry_hands(p):
        b = 0.015 * math.cos(4 * math.pi * (p - 0.12))
        d = {"hand_r": Hand(P(0.20, 0.34, 0.86 + b), D(-0.4, 0.6, 0.2), D(0.9, 0, -0.3)),
             "hand_l": Hand(P(-0.20, 0.34, 0.86 + b), D(0.4, 0.6, 0.2), D(-0.9, 0, -0.3)),
             "elbow_r": P(0.7, -0.4, 0.7), "elbow_l": P(-0.7, -0.4, 0.7)}
        return d
    keys, speed = gait("walk_carry", cycle=0.9, duty=0.6, L=0.26, H=0.06, bob=0.02, bounce=0.0,
                       sway=0.03, twist=5, arm_swing=0.0, arm_out=0.0, lean=-6, head_bob=2, hands=carry_hands)
    cl = Clip("walk_carry", 0.9, keys, loop=True, replaces="",
              notes="Carrying something in both hands in front of the chest (attach the item between the palms / chest).")
    cl.events = {"step_l": 0.0, "step_r": 0.5}
    cl.speed = speed
    out.append(cl)
    return out
