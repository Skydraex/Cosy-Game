"""Procedural-key locomotion: bouncy happy walk, jog, carry walk. In-place cycles (no root motion).
Natural ground speed (m/s) is stored in the sidecar as "speed": play at speed_scale = velocity / speed."""
import math, os
from ..engine import Clip, Key, P, D, R, Hand, Tool, OnTool, Foot
from ..poses import merge


def smooth(x):
    return x * x * (3 - 2 * x)


def pos_part(x, a=0.3):
    """Smooth max(0, x) (C1, Huber-style): no kink at 0 (a kink is a velocity jump = a visible flick of the hand)."""
    if x <= 0.0:
        return 0.0
    if x < a:
        return x * x / (2 * a)
    return x - a / 2


def foot_at(p, duty, L, H, toe=30.0, heel=-18.0, push=0.5, flat=0.2):
    """Foot offset (forward, up) + pitch for one leg at phase p (0 = heel strike at the front).
    Polish (P69): every curve is C1-continuous through contact and toe-off. The swing leaves and lands with part of the
    stance foot's ground velocity (push), so the foot doesn't stop dead in mid-air before touching down (a slap/pop),
    and the toe roll / heel reach blend smoothly instead of switching between piecewise formulas."""
    p %= 1.0
    toe_p, heel_p = toe * 0.6, heel * 0.8
    if p < duty:
        s = p / duty
        f = L / 2 - L * s
        pitch = heel_p * (1 - smooth(min(1.0, s / flat))) + toe_p * smooth(max(0.0, (s - 0.62) / 0.38))
        return f, 0.0, pitch
    s = (p - duty) / (1 - duty)
    m = -L * (1 - duty) / max(duty, 1e-3) * push          # d f / d s at both ends (a share of the ground velocity)
    h00, h10 = 2 * s ** 3 - 3 * s ** 2 + 1, s ** 3 - 2 * s ** 2 + s
    h01, h11 = -2 * s ** 3 + 3 * s ** 2, s ** 3 - s ** 2
    f = h00 * (-L / 2) + h10 * m + h01 * (L / 2) + h11 * m
    u = H * math.sin(math.pi * s) ** 1.2 + 0.03 * math.sin(math.pi * s) ** 2 * (1.4 - s)
    pitch = toe_p * (1 - smooth(min(1.0, s / 0.5))) + heel_p * smooth(max(0.0, (s - 0.45) / 0.55))
    return f, u, pitch


def turn_at(p, duty, Y):
    """Turn-on-the-spot foot yaw (degrees, + = rotated to the character's right) for one leg at phase p: while planted the
    foot keeps its place on the ground, so relative to the turning body it sweeps from +Y/2 to -Y/2; the swing brings it back."""
    p %= 1.0
    if p < duty:
        return Y / 2 - Y * (p / duty)
    return -Y / 2 + Y * smooth((p - duty) / (1 - duty))


def gait(name, cycle, duty, L, H, bob, bounce, sway, twist, arm_swing, arm_out, lean, head_bob,
         n=16, hands=None, extra=None, speed_note="", head_stab=0.0, arm_lag=0.0, yaw=0.0, foot_r0=0.095, heel=-18.0,
         flat=0.2):
    """head_stab 0..1: the head counters the chest's bob / roll / twist (eyes stay level, polish pass P69).
    arm_lag: the arm swing trails the legs by this share of a cycle (follow-through). yaw: degrees per planted step for an
    on-the-spot turning step (to the right; play backwards to turn left)."""
    keys = []
    for i in range(n):
        p = i / n
        pose = {}
        for side, ph, sx in (("l", p, -1), ("r", p + 0.5, 1)):
            f, u, pitch = foot_at(ph, duty, L, H, heel=heel, flat=flat)
            if yaw:
                a = math.radians(turn_at(ph, duty, yaw))
                r0 = sx * foot_r0
                pose["foot_" + side] = Foot(P(r0 * (math.cos(a) - 1), f - r0 * math.sin(a), u),
                                            R(fwd=-pitch * 0.4, turn=math.degrees(a)))
            else:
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
        chest_side = sway * 40 * math.sin(2 * math.pi * (p + 0.08))
        pose["chest"] = R(fwd=lean * 0.6 + 2 * c2, turn=-tw * 0.9, side=chest_side)
        # head: a stabilised camera on the shoulders. With head_stab it cancels the chest's pitch bob, the roll of the
        # hips+spine+chest and their net twist, keeping only a soft nod (head_bob) - no bobble-head.
        hs = head_stab
        net_side = -sway * 60 * math.sin(2 * math.pi * (p + 0.08)) + chest_side
        net_turn = tw - tw * 0.4 - tw * 0.9
        pose["head"] = R(fwd=-lean * 0.8 + head_bob * c2 * (1 - 0.6 * hs) - hs * 2 * c2,
                         side=head_bob * 0.8 * math.sin(2 * math.pi * p) * (1 - hs) - hs * net_side,
                         turn=tw * 0.2 * (1 - hs) - hs * net_turn)
        if hands is None:
            a = math.cos(2 * math.pi * (p - arm_lag))        # +1: right hand forward (left foot forward)
            for side, sg, sx in (("r", 1, 1), ("l", -1, -1)):
                fwd = arm_swing * a * sg
                # relaxed arms (AD round 45 / wardrobe): hands hang at hip height close to the thigh (upper arm
                # about 9 degrees from the torso), swinging from the shoulder; a little more elbow bend in front
                up = ARM_UP + 0.07 * max(0.0, fwd / max(arm_swing, 1e-6)) ** 2 * (arm_swing / 0.25) \
                    + 0.02 * max(0.0, -fwd / max(arm_swing, 1e-6))
                pose["hand_" + side] = Hand(P(sx * (0.305 + arm_out), ARM_FWD + fwd, up),
                                            D(sx * 0.05, 0.18 + fwd * 1.6, -1), D(sx * 1, 0.05, 0.05))
                pose["elbow_" + side] = P(sx * 0.35, ARM_POLE_F, 0.85)
        else:
            pose.update(hands(p))
        # Polish (P69): hand targets ride WITH the body. They're authored in absolute KayKit space and remapped relative
        # to the posed shoulder, so without this the arms had to soak up the hips' bounce (the elbow snapped 40-75
        # degrees in one frame in jog/sprint, a visible arm pop). Shift every hand/elbow target by the hips' travel.
        dz = z + 0.055
        for k in list(pose.keys()):
            v = pose[k]
            if k.startswith("hand_") and isinstance(v, Hand) and not v.world:
                pose[k] = Hand(v.pos + P(side_r, 0.0, dz), v.fingers, v.back, v.rot, v.face, v.world, v.ground)
            elif k.startswith("elbow_"):
                pose[k] = v + P(side_r, 0.0, dz)
        if extra:
            pose.update(extra(p))
        keys.append(Key(cycle * p, pose, "smooth"))
    speed = 2 * L / (2 * duty * cycle) if duty > 0 else 0.0
    return keys, speed


# walk arm rest (authoring space). AD r94: the hands hovered by the hips with the elbows held back ~35 degrees.
ARM_UP, ARM_FWD, ARM_POLE_F = 0.53, 0.07, -0.6
IDLE_HAND = (0.57, 0.07)     # (height, forward) of the hanging hands, authoring space
IDLE_HIPS_DZ = -0.006         # was -0.012: legs straighter, less of a crouch
RUN_FWD = 0.12     # extra forward shift of the jog / sprint hand path (AD r94: arms swung mostly behind the body)

# hand / elbow targets follow the hips' timing (hips_loc leads by 0.035 s), so the arm shape stays locked to the torso
ARMS_WITH_HIPS = {"hand_l": -0.035, "hand_r": -0.035, "elbow_l": -0.035, "elbow_r": -0.035}


def make(c):
    out = []
    # ------------------------------------------------------------------ happy walk: bouncy, arms swinging high
    # AD r94: arms counter the legs clearly (about +-20 deg at the shoulder), a touch more on the child (reads playful)
    kid = "child" in os.environ.get("HV_RIG_GLB", "")
    keys, speed = gait("walk_happy", cycle=0.84, duty=0.56, L=0.30, H=0.09, bob=0.02, bounce=0.035,
                       sway=0.025, twist=10, arm_swing=0.17 if kid else 0.14, arm_out=0.0, lean=-2, head_bob=3,
                       head_stab=0.8, arm_lag=0.05)
    cl = Clip("walk_happy", 0.84, keys, loop=True, replaces="Walking_A",
              fingers={"l": (0.15, 0.12, 0.18, 0.24, 0.3, 0.22), "r": (0.15, 0.12, 0.18, 0.24, 0.3, 0.22)},   # AD r94: open, relaxed
              notes="Bouncy happy walk (in place). Natural ground speed in 'speed'.", delay=dict(ARMS_WITH_HIPS, head=0.08, chest=0.03))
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
            fwd = 0.20 * sw - 0.03
            up = 0.80 + 0.10 * pos_part(sw) ** 1.5 - 0.05 * pos_part(-sw)
            d["hand_" + side] = Hand(P(sx * 0.285 - sx * 0.05 * pos_part(sw), 0.10 + RUN_FWD + fwd, up),
                                     D(-sx * 0.12, 0.78 + 0.18 * sw, 0.12 - 0.3 * pos_part(-sw)), D(sx * 0.95, -0.05, 0.25))
            d["elbow_" + side] = P(sx * 0.42, -1.0, 0.75)
        return d
    keys, speed = gait("jog", cycle=0.52, duty=0.36, L=0.36, H=0.16, bob=0.015, bounce=0.06,
                       sway=0.015, twist=16, arm_swing=0.0, arm_out=0.0, lean=10, head_bob=2, hands=jog_hands,
                       head_stab=0.8, heel=-9.0, flat=0.45)
    cl = Clip("jog", 0.52, keys, loop=True, replaces="Running_A",
              notes="Springy jog with a flight phase and pumping arms (in place).", delay=dict(ARMS_WITH_HIPS, head=0.05, chest=0.02))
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
                       sway=0.03, twist=5, arm_swing=0.0, arm_out=0.0, lean=-6, head_bob=2, hands=carry_hands,
                       head_stab=0.7)
    cl = Clip("walk_carry", 0.9, keys, loop=True, replaces="", delay=dict(ARMS_WITH_HIPS),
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
            "hips_loc": P(0.032 * w, 0.0, IDLE_HIPS_DZ),
            "hips": R(side=-3.0 * w, turn=2.0 * w), "spine": R(side=1.5 * w, fwd=1), "chest": R(side=2.0 * w, turn=-1.5 * w, fwd=1),
            "head": R(side=-1.5 * w, turn=-3.0 * w, fwd=2),
        }
        for side, sx in (("r", 1), ("l", -1)):
            sway = 0.012 * w
            # authoring space (KayKit proportions, remapped per rig): a hanging hand is at about 0.61, shoulders at 1.15
            # AD r94: the old 0.605 target sat 25 % inside the v2 arm's reach, so the idle held its elbows bent ~75 degrees
            # ("hands on hips"). Lower and a touch forward = arms hang with a soft ~15 degree bend.
            d["hand_" + side] = Hand(P(sx * 0.305 + sway, IDLE_HAND[1], IDLE_HAND[0]), D(sx * 0.03, 0.12, -1), D(sx * 1, 0.08, 0.04))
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
        d = {"hips_loc": P(0.0, -0.05, 0.0 + lift), "hips": R(fwd=40), "spine": R(fwd=6), "chest": R(fwd=-10 - lift * 120),
             "head": R(fwd=-38 - lift * 60)}
        for side, sx in (("r", 1), ("l", -1)):
            d["hand_" + side] = Hand(P(sx * arm[0], arm[1], arm[2]), D(sx * arm[3], 1.0, arm[4]), D(sx * arm[5], 0.25, 1.0))
            d["elbow_" + side] = P(sx * 0.9, 0.2, 1.0)
            d["foot_" + side] = Foot(P(sx * leg[0], -leg[1], leg[2]), R(fwd=-62, turn=sx * leg[4]))
            d["knee_" + side] = P(sx * leg[3], 0.6, 0.2)
        return merge(c.idle, d)
    #                 hand: out   fwd   up    fingers-out fingers-up back-out      foot: out  back  up   knee-out toe-turn
    glide = stroke((0.07, 0.80, 1.02, 0.0, 0.0, 0.0), (0.09, 0.80, 0.46, 0.15, 6))
    sweep = stroke((0.62, 0.44, 0.98, 0.9, -0.10, -0.6), (0.10, 0.80, 0.46, 0.15, 6), lift=0.02)
    insw = stroke((0.14, 0.30, 0.93, -0.3, 0.25, 0.3), (0.26, 0.40, 0.44, 0.70, 50), lift=0.03)       # hands under the chin, heels to the seat
    kick = stroke((0.08, 0.62, 0.99, 0.0, 0.05, 0.0), (0.58, 0.62, 0.42, 0.55, 55), lift=0.01)        # legs whip out, arms shoot forward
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
    # ================================================================== polish pass (Animation Polish, v0.3 / P69)
    # ------------------------------------------------------------------ sprint: SPEC v31 (eases back to the jog).
    # Same cycle length and phase as the jog (left heel strike at 0), so the runtime's phase-synced blend can mix them
    # at any weight without the legs crossing. Longer stride and flight, deeper lean, big pumping arms (fists soft),
    # the hips lead, the head stays level.
    def sprint_hands(p):
        d = {}
        for side, sg, sx in (("r", 1, 1), ("l", -1, -1)):
            sw = math.cos(2 * math.pi * (p - 0.05)) * sg          # +1 = this hand forward; trails the legs (overlap)
            fwd = 0.27 * sw - 0.02
            up = 0.84 + 0.17 * pos_part(sw) ** 1.4 - 0.04 * pos_part(-sw)
            d["hand_" + side] = Hand(P(sx * 0.27 - sx * 0.07 * pos_part(sw), 0.12 + RUN_FWD + fwd, up),
                                     D(-sx * 0.16, 0.78 + 0.12 * sw, 0.16 - 0.22 * pos_part(-sw)), D(sx * 0.95, -0.05, 0.25))
            d["elbow_" + side] = P(sx * 0.40, -1.0, 0.72)
        return d
    jog_len = 16 / 30.0
    keys, speed = gait("sprint", cycle=jog_len, duty=0.31, L=0.47, H=0.21, bob=0.012, bounce=0.07,
                       sway=0.012, twist=19, arm_swing=0.0, arm_out=0.0, lean=17, head_bob=1.5, hands=sprint_hands,
                       head_stab=0.85, heel=-6.0, flat=0.45)
    cl = Clip("sprint", jog_len, keys, loop=True, replaces="",
              notes="Sprint (in place): same cycle and phase as jog, longer stride with a flight phase, deep lean, pumping "
                    "arms. Blended with jog by the runtime as the v31 sprint eases off.", delay=dict(ARMS_WITH_HIPS, head=0.05, chest=0.02))
    cl.events = {"step_l": 0.0, "step_r": 0.5}
    cl.speed = speed
    out.append(cl)
    # ------------------------------------------------------------------ turning on the spot: small stepping turn
    # Each planted foot keeps its place on the ground while the body turns over it (sweeps -yaw relative to the body),
    # the other foot lifts and re-places. Authored turning RIGHT; the runtime plays it backwards for a left turn.
    keys, _sp = gait("step_turn", cycle=0.6, duty=0.58, L=0.0, H=0.055, bob=0.008, bounce=0.0,
                     sway=0.018, twist=0, arm_swing=0.035, arm_out=0.0, lean=0, head_bob=1, head_stab=0.9, yaw=36.0)
    cl = Clip("step_turn", 0.6, keys, loop=True, replaces="",
              notes="Turn on the spot to the right, 36 degrees per planted step (play backwards to turn left). "
                    "Natural turning speed 36 / (0.58 * 0.6) = 103 deg/s.")
    cl.events = {"step_l": 0.0, "step_r": 0.5}
    cl.speed = 0.0
    out.append(cl)
    # ------------------------------------------------------------------ air + landing (replace KayKit's chibi Jump_*)
    # Anime/Disney principles kept grounded: a clear airborne silhouette (one knee up, arms lifted out for balance),
    # a soft cushion on touchdown with the arms following through down and forward, quick settle to the idle stance.
    def air(k):
        # k: 0 = rising, 1 = falling (arms rise a little as the body drops: overlap)
        d = {"hips_loc": P(0.0, 0.0, 0.0), "hips": R(fwd=-3 + 2 * k), "spine": R(fwd=2), "chest": R(fwd=-2 - 3 * k),
             "head": R(fwd=4 - 2 * k),
             "foot_l": Foot(P(0.01, 0.10, 0.20 - 0.05 * k), R(fwd=-25)), "knee_l": P(-0.2, 1.0, 0.5),
             "foot_r": Foot(P(-0.01, -0.07, 0.11 - 0.04 * k), R(fwd=-40)), "knee_r": P(0.2, 1.0, 0.4)}
        for side, sx in (("r", 1), ("l", -1)):
            d["hand_" + side] = Hand(P(sx * (0.44 + 0.04 * k), 0.06, 0.86 + 0.08 * k), D(sx * 0.7, 0.2, -0.3), D(sx * 0.2, 0.1, 1.0))
            d["elbow_" + side] = P(sx * 0.6, -0.5, 0.6)
        return merge(c.idle, d)
    cl = Clip("fall", 1.2, [Key(0.0, air(0.0), stop=True), Key(0.6, air(1.0), "inout", stop=True), Key(1.2, air(0.0), "inout", stop=True)],
              loop=True, replaces="Jump_Idle", fingers={"l": "relaxed", "r": "relaxed"},
              notes="Airborne loop: one knee up, arms lifted out for balance, slow float (replaces KayKit Jump_Idle).")
    out.append(cl)
    touch = merge(air(1.0), {"foot_l": Foot(P(0.0, 0.03, 0.0), R()), "foot_r": Foot(P(0.0, -0.03, 0.0), R()),
                             "knee_l": P(-0.2, 1.0, 0.45), "knee_r": P(0.2, 1.0, 0.45)})
    def cushion(depth, arm_k, fwd):
        d = {"hips_loc": P(0.0, -0.01, -depth), "hips": R(fwd=6 * fwd), "spine": R(fwd=4 * fwd), "chest": R(fwd=8 * fwd),
             "head": R(fwd=-6 * fwd),
             "foot_l": Foot(P(0.0, 0.03, 0.0), R()), "foot_r": Foot(P(0.0, -0.03, 0.0), R()),
             "knee_l": P(-0.25, 1.0, 0.45), "knee_r": P(0.25, 1.0, 0.45)}
        for side, sx in (("r", 1), ("l", -1)):
            d["hand_" + side] = Hand(P(sx * (0.33 + 0.05 * arm_k), 0.10 + 0.08 * arm_k, 0.62 + 0.10 * arm_k),
                                     D(sx * 0.2, 0.4, -0.9), D(sx * 1.0, 0.1, 0.1))
            d["elbow_" + side] = P(sx * 0.4, -0.5, 0.8)
        return merge(c.idle, d)
    cl = Clip("land_soft", 0.5, [
        Key(0.0, touch, stop=True),
        Key(0.10, cushion(0.05, 0.35, 1.0), "out"),             # absorb: knees give, arms swing down and forward
        Key(0.2, cushion(0.015, 0.0, 0.5), "inout"),           # rebound up, arms settle past the hips
        Key(0.5, stand(-1.0), "inout", stop=True),             # = hv/idle frame 0
    ], replaces="Jump_Land", fingers={"l": "relaxed", "r": "relaxed"},
        notes="Soft landing: cushion with bent knees, arms follow through down and forward, quick settle into the idle "
              "stance (ends on hv/idle frame 0). Feet planted from the first frame. Replaces KayKit Jump_Land.")
    cl.events = {"touch": 0.0}
    out.append(cl)
    return out
