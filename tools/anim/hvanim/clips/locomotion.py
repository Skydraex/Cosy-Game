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
                # relaxed arms (AD round 45 / wardrobe): hands hang at hip height close to the thigh (upper arm
                # about 9 degrees from the torso), swinging from the shoulder; a little more elbow bend in front
                up = 0.615 + 0.07 * max(0.0, fwd / max(arm_swing, 1e-6)) ** 2 * (arm_swing / 0.25) \
                    + 0.02 * max(0.0, -fwd / max(arm_swing, 1e-6))
                pose["hand_" + side] = Hand(P(sx * (0.305 + arm_out), 0.02 + fwd, up),
                                            D(sx * 0.05, 0.18 + fwd * 1.6, -1), D(sx * 1, 0.05, 0.05))
                pose["elbow_" + side] = P(sx * 0.35, -0.6, 0.85)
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
                       sway=0.025, twist=10, arm_swing=0.15, arm_out=0.0, lean=-2, head_bob=5)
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
            # relaxed jogging arms (producer / AD): they move WITH the stride, not held like a tray. A clear swing
            # from the shoulder opposite the legs; elbow soft and open (about 100 degrees in front, opening to about
            # 120 as the hand passes the hip and trails behind); loose open hands; a little follow-through because the
            # hand lags the shoulder (phase delay below).
            sw = math.cos(2 * math.pi * (p - 0.04)) * sg          # +1 = this hand forward; lags the legs a touch
            fwd = 0.25 * sw - 0.03
            up = 0.80 + 0.10 * max(0, sw) ** 1.5 - 0.05 * max(0, -sw)
            d["hand_" + side] = Hand(P(sx * 0.285 - sx * 0.05 * max(0, sw), 0.10 + fwd, up),
                                     D(-sx * 0.12, 0.75 + 0.3 * sw, 0.15 - 0.55 * max(0, -sw)), D(sx * 0.95, -0.05, 0.25))
            d["elbow_" + side] = P(sx * 0.42, -1.0, 0.75)
        return d
    keys, speed = gait("jog", cycle=0.52, duty=0.36, L=0.36, H=0.16, bob=0.015, bounce=0.06,
                       sway=0.015, twist=16, arm_swing=0.0, arm_out=0.0, lean=10, head_bob=3, hands=jog_hands)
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
    # ------------------------------------------------------------------ idle: hand-made standing idle (owner P3 / P17)
    # Feet under the hips, arms hanging relaxed with a slight elbow bend, weight resting on one leg with a slow
    # shift to the other. NO vertical travel of hips or head: hips_loc height is one constant. Breathing is added
    # in code on the chest. 5 s loop: 2 s on the left leg, shift, 1.6 s on the right, shift back.
    def stand(w):
        # w = -1 weight on the left leg .. +1 on the right
        d = {
            "foot_l": Foot(P(0.015, 0.02, 0), R(turn=-7)), "foot_r": Foot(P(-0.015, -0.02, 0), R(turn=9)),
            "knee_l": P(-0.2, 1.0, 0.45), "knee_r": P(0.2, 1.0, 0.45),
            "hips_loc": P(0.032 * w, 0.0, -0.012),
            "hips": R(side=-3.0 * w, turn=2.0 * w), "spine": R(side=1.5 * w, fwd=1), "chest": R(side=2.0 * w, turn=-1.5 * w, fwd=1),
            "head": R(side=-1.5 * w, turn=-3.0 * w, fwd=2),
        }
        for side, sx in (("r", 1), ("l", -1)):
            sway = 0.012 * w
            # authoring space (KayKit proportions, remapped per rig): a hanging hand is at about 0.61, shoulders at 1.15
            d["hand_" + side] = Hand(P(sx * 0.305 + sway, 0.03, 0.605), D(sx * 0.03, 0.12, -1), D(sx * 1, 0.08, 0.04))
            d["elbow_" + side] = P(sx * 0.35, -0.5, 0.85)
        return merge(c.idle, d)
    cl = Clip("idle", 5.0, [
        Key(0.0, stand(-1.0), stop=True),
        Key(2.0, stand(-0.9), "inout", stop=True),
        Key(2.9, stand(1.0), "inout", stop=True),
        Key(4.4, stand(0.9), "inout", stop=True),
    ], loop=True, replaces="Idle", fingers={"l": "relaxed", "r": "relaxed"},
        notes="Standing idle: feet under the hips, relaxed arms, slow weight shift from one leg to the other. No vertical bob.")
    out.append(cl)

    # ------------------------------------------------------------------ swimming (owner wants real swimming)
    # The Player floats the character with its feet swim_float_depth (1.25 m on slim) below the surface, so the
    # water line is at the upper chest. Nothing touches the ground: feet are keyed off the floor.
    def tread(p):
        a = 2 * math.pi * p
        d = {"hips_loc": P(0.0, 0.0, 0.01 * math.sin(a * 2)), "hips": R(fwd=4), "spine": R(fwd=2),
             "chest": R(fwd=-4, turn=3 * math.sin(a)), "head": R(fwd=-8, turn=-2 * math.sin(a))}
        for side, sx, ph in (("r", 1, 0.0), ("l", -1, math.pi)):
            # sculling: hands sweep out and in just under the surface, palms down, a flat figure of eight
            out_ = 0.32 + 0.11 * math.sin(a + ph * 0.5)
            fw = 0.34 + 0.06 * math.sin(2 * a + ph)
            d["hand_" + side] = Hand(P(sx * out_, fw, 0.96 + 0.015 * math.sin(2 * a)),
                                     D(sx * 0.55, 0.8, -0.05), D(sx * 0.15 * math.cos(a + ph * 0.5), 0.0, 1.0))
            d["elbow_" + side] = P(sx * 0.8, -0.4, 0.6)
            # gentle alternating kick: knees soft, toes pointed down
            k = math.sin(a + ph)
            d["foot_" + side] = Foot(P(sx * 0.04, 0.085 * k - 0.03, 0.10 + 0.03 * math.cos(a + ph)), R(fwd=-42 - 8 * k, turn=sx * 8))
            d["knee_" + side] = P(sx * 0.25, 1.0, 0.5)
        return merge(c.idle, d)
    n = 12
    cl = Clip("swim_idle", 2.4, [Key(2.4 * i / n, tread(i / n), "smooth") for i in range(n)], loop=True, replaces="",
              fingers={"l": "flat", "r": "flat"},
              notes="Treading water, upright: water line at the upper chest (1.25 m above the feet on slim), slow sculling "
                    "arms just under the surface, gentle alternating kick. Feet never touch the ground.")
    out.append(cl)

    # breaststroke: body tilted forward about 35 degrees, head up. Cycle: glide - out-sweep - in-sweep (knees draw up)
    # - kick (legs whip out and together while the arms shoot forward) - glide.
    def stroke(arm, leg, lift=0.0):
        # arm: (side out, forward, up) of the right hand, mirrored; leg: (side out, back, up, knee out) of the right foot
        d = {"hips_loc": P(0.0, -0.05, 0.06 + lift), "hips": R(fwd=36), "spine": R(fwd=6), "chest": R(fwd=-10 - lift * 120),
             "head": R(fwd=-34 - lift * 60)}
        for side, sx in (("r", 1), ("l", -1)):
            d["hand_" + side] = Hand(P(sx * arm[0], arm[1], arm[2]), D(sx * arm[3], 1.0, arm[4]), D(sx * arm[5], 0.25, 1.0))
            d["elbow_" + side] = P(sx * 0.9, 0.2, 1.0)
            d["foot_" + side] = Foot(P(sx * leg[0], -leg[1], leg[2]), R(fwd=-62, turn=sx * leg[4]))
            d["knee_" + side] = P(sx * leg[3], 0.6, 0.2)
        return merge(c.idle, d)
    #                 hand: out   fwd   up    fingers-out fingers-up back-out      foot: out  back  up   knee-out toe-turn
    glide = stroke((0.07, 0.86, 1.33, 0.0, 0.05, 0.0), (0.09, 0.80, 0.52, 0.15, 6))
    sweep = stroke((0.50, 0.62, 1.27, 0.7, -0.10, -0.5), (0.10, 0.80, 0.52, 0.15, 6), lift=0.015)
    insw = stroke((0.13, 0.36, 1.20, -0.3, 0.30, 0.3), (0.20, 0.42, 0.60, 0.55, 35), lift=0.03)       # hands under the chin, heels to the seat
    kick = stroke((0.08, 0.66, 1.27, 0.0, 0.10, 0.0), (0.46, 0.60, 0.50, 0.50, 45), lift=0.01)        # legs whip out, arms shoot forward
    cl = Clip("swim_forward", 1.6, [
        Key(0.0, glide, stop=True),
        Key(0.28, glide, "inout", stop=True),
        Key(0.62, sweep, "inout"),
        Key(0.88, insw, "in"),
        Key(1.08, kick, "out"),
        Key(1.30, glide, "out", stop=True),
    ], loop=True, replaces="", fingers={"l": "flat", "r": "flat"},
        notes="Calm breaststroke, body tilted forward about 35 degrees, head up: glide, out-sweep, in-sweep with the knees "
              "drawing up, kick while the arms shoot forward, glide. About 2.6 m/s. Feet never touch the ground.")
    cl.speed = 2.6
    cl.events = {"kick": 1.08 / 1.6}
    out.append(cl)
    return out
