"""The 8 starter emotes, re-authored for P69 (owner: "the animations need a hell of a lot more polish").

wave, point, laugh, clap, thumbs-up, shrug, think (+ the ground sit lives in social.py). These replace the earlier
emotes.py / emote_wheel.py versions of the same names (this module is loaded last, so its clips win).

How they are built (no more "pose A -> pose B" keyframing):
  * Key poses AND breakdowns: every big move has an anticipation, a breakdown that carries the arc (elbow leads, the
    hand trails), an overshoot past the pose and a settle. Holds are "moving holds" (weight, breath, head drift).
  * Overlap: per-channel delays - hips lead, chest then head drag, fingers lag the hand (DELAY below), so nothing
    starts or stops on the same frame.
  * Weight: every clip shifts the weight between the legs and dips into contacts; feet stay planted.
  * Hands: real finger shapes per beat (flat palms for the clap, a curled index for "think", a proper thumbs-up fist).
  * Contacts are placed in the BAKING rig's own space (palms that meet, a fingertip on the chin), not in authoring
    space, so they land on every build; tools/emotes/emote_contacts.py measures them after the bake.
Clips start and end on the current idle's standing pose (emote_wheel.idle_stand). Marked `authored`, so the blanket
30 % push in emote_wheel.polish leaves them alone.
"""
import math
from mathutils import Vector
from ..engine import Clip, Key, P, D, R, Hand, Foot
from ..poses import merge
from .emote_wheel import idle_stand

DELAY = {"hips": -0.04, "hips_loc": -0.04, "spine": -0.01, "chest": 0.025, "head": 0.07,
         "fingers_r": 0.05, "fingers_l": 0.05}

# finger shapes (curl thumb, index, middle, ring, little, spread)
FLAT = (0.12, 0.04, 0.05, 0.07, 0.10, 0.12)          # clapping palm, fingers together, a soft bend
SOFT = (0.2, 0.18, 0.24, 0.3, 0.36, 0.18)            # relaxed open hand (wave)
WAVE = (0.08, 0.02, 0.03, 0.05, 0.08, 0.55)          # open, spread, friendly
POINT = (0.62, 0.0, 0.9, 0.95, 0.95, 0.0)
THINK = (0.35, 0.35, 0.85, 0.9, 0.92, 0.0)           # index crooked under the chin, others folded
THUMB = (0.0, 0.95, 0.95, 0.95, 0.95, 0.0)
FIST = (0.75, 0.9, 0.95, 0.95, 0.95, 0.0)
PALM_UP = (0.25, 0.1, 0.12, 0.16, 0.2, 0.35)
BELLY = (0.25, 0.15, 0.18, 0.2, 0.25, 0.2)


def make(c):
    out = []
    N = idle_stand(c, -1.0)
    Nr = idle_stand(c, 1.0)
    hz = c.rig.B["head"].to_translation().z            # this rig's head height: world-space contacts scale with it
    s = hz / 1.647                                      # slim adult = 1.0

    def W(right, fwd, up):
        """A world-space (baking rig) point: right/fwd in metres at slim scale, up as a fraction of head height."""
        return P(right * s, fwd * s, up * hz)

    def clip(name, length, keys, notes, **kw):
        cl = Clip(name, length, keys, delay=dict(DELAY), notes=notes, **kw)
        cl.authored = True
        out.append(cl)

    def lean(base, *more, **kw):
        d = dict(base)
        for m in more: d.update(m)
        d.update(kw)
        return d

    HIP_L = Hand(P(-0.30, 0.02, 0.66), D(0.2, 0.3, -1), D(-1, 0.1, 0.2))
    HIP_R = Hand(P(0.30, 0.02, 0.66), D(-0.2, 0.3, -1), D(1, 0.1, 0.2))

    # =============================================================== WAVE (2.3 s)
    # Weight onto the left leg, the right elbow leads the hand up past the shoulder, the hand pops open beside the
    # head with an overshoot, three forearm waves pivoting at the elbow (the hand travels an arc and dips at the ends,
    # the body counter-sways), the last one smaller, then the elbow drops first and the hand trails down.
    up_base = lean(N, hips_loc=P(-0.045, 0.0, -0.012), hips=R(side=4, turn=-3), spine=R(side=-2),
                   chest=R(fwd=-3, side=-4, turn=-6), head=R(fwd=-4, side=-9, turn=-6),
                   elbow_r=P(1.0, 0.15, -0.35), hand_l=HIP_L, fingers_l="relaxed", fingers_r=WAVE)

    def wave_at(a, amp=1.0, bob=0.0):
        """a = -1 .. +1 across the wave; the hand rides an arc around the elbow."""
        ang = math.radians(30 * a * amp)
        hx = 0.42 + 0.16 * math.sin(ang)
        hz_ = 1.47 - 0.05 * (1 - math.cos(ang))
        return lean(up_base, hand_r=Hand(P(hx, 0.14, hz_), D(0.85 * math.sin(ang), 0.15, math.cos(ang)), D(0.1, -1, 0.15)),
                    chest=R(fwd=-3, side=-4 - 1.8 * a * amp, turn=-6), head=R(fwd=-4 + bob * 40, side=-9 + 4 * a * amp, turn=-6),
                    hips_loc=P(-0.045 + 0.008 * a * amp, 0.0, -0.012 - bob))
    antic = lean(N, hips_loc=P(-0.04, 0.0, -0.035), chest=R(fwd=4, turn=4), head=R(fwd=6, turn=2),
                 hand_r=Hand(P(0.33, -0.02, 0.66), D(0.15, -0.1, -1), D(1, 0, 0)), elbow_r=P(0.8, -0.6, 0.5),
                 fingers_r=SOFT, hand_l=Hand(P(-0.31, 0.04, 0.62), D(-0.05, 0.1, -1), D(-1, 0.05, 0)))
    rise = lean(up_base, hand_r=Hand(P(0.36, 0.16, 1.12), D(0.2, 0.4, 0.9), D(0.3, -1, 0)), elbow_r=P(1.0, -0.1, -0.2),
                fingers_r=SOFT, hips_loc=P(-0.045, 0.0, -0.005))
    keys = [Key(0.0, N, stop=True), Key(0.20, antic, "inout", stop=True), Key(0.36, rise, "out"),
            Key(0.50, wave_at(-1.25), "back", stop=True)]
    t = 0.50
    for i, (a, amp, bob) in enumerate([(1, 1.0, 0.012), (-1, 1.0, 0.0), (1, 1.0, 0.012), (-1, 0.9, 0.0), (1, 0.6, 0.006)]):
        t += 0.19 if i < 4 else 0.17
        keys.append(Key(t, wave_at(a, amp, bob), "inout"))
    drop = lean(N, hips_loc=P(-0.035, 0.0, -0.02), chest=R(fwd=2, side=-2), head=R(fwd=4, side=-5, turn=-3),
                hand_r=Hand(P(0.37, 0.10, 0.92), D(0.25, 0.2, -0.95), D(0.9, -0.2, 0)), elbow_r=P(0.9, -0.5, 0.4),
                fingers_r=SOFT, hand_l=HIP_L)
    keys += [Key(t + 0.24, drop, "inout"),
             Key(t + 0.48, lean(N, hand_r=Hand(P(0.32, -0.04, 0.60), D(0.05, -0.15, -1), D(1, 0.05, 0))), "out"),
             Key(t + 0.80, N, "inout", stop=True)]
    clip("emote_wave", round(t + 0.80, 2), keys, "Wave: weight shift, elbow-led rise, hand pops open by the head, five "
         "elbow-pivot waves on an arc with body counter-sway (last ones smaller), elbow drops first, hand trails down.")

    # =============================================================== CLAP (2.7 s, one-shot, 5 claps)
    # Palms meet for real: contact targets are in the rig's own space so the palms touch on every build. The right
    # palm strikes slightly down onto the left (not a mirror image), the body bounces into each hit, the rhythm
    # quickens, then a happy squeeze with the hands together and a release.
    cz, cf = 0.775, 0.30                                 # contact height (fraction of head height) and reach (m)
    def contact(dz=0.0, df=0.0):
        return {"hand_r": Hand(W(0.015, cf + df, cz + dz), D(-0.1, 0.35, 0.93), D(1, 0.02, -0.06), world=True),
                "hand_l": Hand(W(-0.015, cf + df, cz + dz - 0.012), D(0.06, 0.38, 0.92), D(-1, 0.0, 0.05), world=True),
                "fingers_r": FLAT, "fingers_l": FLAT}
    def apart(w=0.11, dz=0.0):
        return {"hand_r": Hand(W(w + 0.02, cf - 0.03, cz + dz + 0.03), D(-0.15, 0.4, 0.9), D(0.95, 0.15, -0.2), world=True),
                "hand_l": Hand(W(-w, cf - 0.02, cz + dz), D(0.1, 0.4, 0.9), D(-0.95, 0.15, 0.1), world=True),
                "fingers_r": FLAT, "fingers_l": FLAT}
    arms = {"elbow_r": P(1.0, -0.4, -0.5), "elbow_l": P(-1.0, -0.4, -0.5)}
    bodyA = lean(N, arms, hips_loc=P(-0.02, 0.01, -0.012), chest=R(fwd=-2), head=R(fwd=-5, side=3))
    bodyC = lean(N, arms, hips_loc=P(-0.02, 0.015, -0.028), chest=R(fwd=3), head=R(fwd=2, side=2))
    ready = lean(bodyA, apart(0.13, -0.02))
    antic = lean(N, hips_loc=P(-0.03, 0.0, -0.04), chest=R(fwd=6), head=R(fwd=8),
                 hand_r=Hand(P(0.30, 0.10, 0.74), D(-0.2, 0.3, -0.9), D(1, 0, 0)), hand_l=Hand(P(-0.30, 0.10, 0.74), D(0.2, 0.3, -0.9), D(-1, 0, 0)),
                 fingers_r=SOFT, fingers_l=SOFT)
    keys = [Key(0.0, N, stop=True), Key(0.20, antic, "inout", stop=True), Key(0.40, ready, "out", stop=True)]
    beats = [(16 / 30, 0.16), (22 / 30, 0.14), (27 / 30, 0.13), (32 / 30, 0.12), (38 / 30, 0.0)]   # (contact time on a frame, gap)
    impacts = []
    for i, (tc, gap) in enumerate(beats):
        keys.append(Key(tc, lean(bodyC, contact()), "in3", stop=True))
        impacts.append(tc)
        if gap > 0:
            keys.append(Key(tc + 1 / 30, lean(bodyC, contact(0.004)), "linear"))          # one frame of contact
            keys.append(Key(tc + gap * 0.55 + 1 / 30, lean(bodyA, apart(0.075 + 0.01 * (4 - i))), "out3"))
    squeeze = lean(bodyC, contact(0.02, 0.0), head=R(fwd=-6, side=-6, turn=-4), chest=R(fwd=-2, side=-2),
                   hips_loc=P(-0.03, 0.0, -0.01))
    keys += [Key(1.45, squeeze, "inout", stop=True),
             Key(1.85, lean(squeeze, head=R(fwd=-4, side=5, turn=4), chest=R(fwd=-1, side=2), hips_loc=P(0.0, 0.0, -0.012)), "inout"),
             Key(2.15, lean(N, hips_loc=P(-0.03, 0.0, -0.02), hand_r=Hand(P(0.26, 0.16, 0.80), D(-0.2, 0.3, -0.9), D(1, 0, 0)),
                            hand_l=Hand(P(-0.26, 0.16, 0.80), D(0.2, 0.3, -0.9), D(-1, 0, 0)), fingers_r=SOFT, fingers_l=SOFT), "inout"),
             Key(2.7, N, "inout", stop=True)]
    clip("emote_clap", 2.7, keys, "Clap: dip, hands come up, five real palm contacts (right strikes slightly down onto the "
         "left) with a body bounce into each and a quickening rhythm, happy squeeze, release.",
         impact=impacts[0] / 2.7, events={"clap%d" % (i + 1): round(tc / 2.7, 4) for i, tc in enumerate(impacts)})

    # =============================================================== THINK (4.6 s, one-shot)
    # Weight onto one hip, the right hand travels up on an arc and the crooked index lands under the chin, the left
    # arm folds across to support the right elbow; eyes drift up, a slow head tilt, two finger taps, a change of mind
    # (tilt to the other side, weight shift), then "hmm" and release.
    chin = Hand(P(-0.091, 0.063, 0.983), D(-0.35, 0.35, 0.87), D(0.75, 0.6, 0.15), face=True)
    chin_tap = Hand(P(-0.091, 0.058, 1.003), D(-0.35, 0.4, 0.85), D(0.75, 0.6, 0.15), face=True)
    support = Hand(P(0.05, 0.34, 0.98), D(1, 0.2, 0.05), D(0, 0.1, -1))      # palm up under the right elbow
    th = lean(Nr, hips_loc=P(0.045, -0.01, -0.02), hips=R(side=-5, turn=4), spine=R(fwd=2, side=2), chest=R(fwd=3, side=3, turn=-8),
              head=R(fwd=-8, side=12, turn=10), hand_r=chin, elbow_r=P(0.22, 1.0, 0.55), fingers_r=THINK,
              hand_l=support, elbow_l=P(-0.6, 0.3, 0.7), fingers_l=SOFT)
    th_up = lean(th, head=R(fwd=-12, side=10, turn=14))
    th_tap = lean(th_up, hand_r=chin_tap)
    th_other = lean(th, hips_loc=P(0.03, -0.01, -0.02), head=R(fwd=-6, side=-6, turn=-6), chest=R(fwd=4, side=1, turn=-4))
    reach = lean(N, hips_loc=P(0.02, 0.0, -0.03), chest=R(fwd=4, turn=-6), head=R(fwd=4, side=6),
                 hand_r=Hand(P(0.22, 0.24, 0.98), D(-0.3, 0.5, 0.8), D(0.9, 0.3, 0)), elbow_r=P(0.8, -0.3, -0.6), fingers_r=SOFT,
                 hand_l=Hand(P(-0.05, 0.20, 0.80), D(1, 0.2, 0.1), D(0, 0.3, 1)), elbow_l=P(-1.0, -0.2, -0.4))
    clip("emote_think", 4.6, [
        Key(0.0, N, stop=True),
        Key(0.32, reach, "inout"),
        Key(0.62, th, "back", stop=True),
        Key(1.30, th_up, "inout", stop=True),
        Key(1.48, th_tap, "in"), Key(1.62, th_up, "out"), Key(1.78, th_tap, "in"), Key(1.92, th_up, "out", stop=True),
        Key(2.75, th_other, "inout", stop=True),
        Key(3.40, lean(th_other, head=R(fwd=-2, side=-3, turn=-2)), "inout", stop=True),
        Key(3.85, lean(reach, hips_loc=P(0.0, 0.0, -0.02)), "inout"),
        Key(4.6, N, "inout", stop=True),
    ], "Think: weight onto one hip, hand arcs up and the crooked index lands under the chin, the other arm supports "
       "the elbow, eyes drift up, two finger taps, a change of mind to the other side, release.",
       events={"chin": round(0.62 / 4.6, 4)})

    # =============================================================== POINT (2.5 s)
    # The eyes and head lead: a glance at the target, then the body follows - weight forward, the arm unfolds
    # (elbow leads, then the forearm whips out) into a pointing hand with an overshoot; a second little jab, then the
    # head turns back to you ("see?") while the arm stays, release.
    pt_hand = Hand(P(0.22, 0.66, 1.16), D(0.1, 1, 0.04), D(0, 0.08, 1))
    glance = lean(N, head=R(fwd=-2, turn=14, side=-2), chest=R(turn=4))
    gather = lean(N, hips_loc=P(-0.02, -0.02, -0.03), chest=R(fwd=2, turn=8), head=R(fwd=0, turn=16, side=-3),
                  hand_r=Hand(P(0.20, 0.18, 0.96), D(0.2, 0.6, 0.7), D(0.8, -0.2, 0.5)), elbow_r=P(1.0, -0.4, 0.3),
                  fingers_r=POINT, hand_l=Hand(P(-0.30, 0.04, 0.64), D(0.1, 0.2, -1), D(-1, 0.1, 0.1)))
    reach_out = lean(N, hips_loc=P(0.03, 0.08, -0.03), hips=R(fwd=4, turn=-6), spine=R(fwd=4), chest=R(fwd=9, turn=-6, side=-2),
                     head=R(fwd=-2, turn=12, side=-3), hand_r=Hand(P(0.23, 0.72, 1.18), D(0.1, 1, 0.06), D(0, 0.08, 1)),
                     elbow_r=P(1.0, 0.0, -0.2), fingers_r=POINT, hand_l=HIP_L)
    hold = lean(reach_out, hips_loc=P(0.03, 0.06, -0.025), hand_r=pt_hand, chest=R(fwd=7, turn=-6, side=-2))
    jab = lean(hold, hand_r=Hand(P(0.23, 0.71, 1.17), D(0.1, 1, 0.05), D(0, 0.08, 1)), hips_loc=P(0.03, 0.075, -0.03),
               chest=R(fwd=9, turn=-6, side=-2))
    look_back = lean(hold, head=R(fwd=0, turn=-4, side=6), chest=R(fwd=5, turn=-3, side=-1), hips_loc=P(0.02, 0.04, -0.02))
    clip("emote_point", 2.5, [
        Key(0.0, N, stop=True),
        Key(0.16, glance, "inout"),
        Key(0.34, gather, "inout", stop=True),
        Key(0.52, reach_out, "back", stop=True),
        Key(0.78, hold, "inout"),
        Key(0.96, jab, "in"), Key(1.12, hold, "out", stop=True),
        Key(1.62, look_back, "inout", stop=True),
        Key(2.0, lean(N, hips_loc=P(0.0, 0.02, -0.02), hand_r=Hand(P(0.30, 0.10, 0.70), D(0.1, 0.2, -1), D(1, 0, 0)),
                      fingers_r=SOFT), "inout"),
        Key(2.5, N, "inout", stop=True),
    ], "Point: eyes and head lead to the target, weight forward, elbow then forearm unfold into a pointing hand with "
       "an overshoot, a little jab, the head turns back to you ('see?'), release.")

    # =============================================================== THUMBS-UP (2.2 s)
    tu = Hand(P(0.22, 0.46, 1.10), D(-0.35, 1, 0.05), D(1, 0.1, 0.0))
    windup = lean(N, hips_loc=P(-0.03, -0.02, -0.035), hips=R(turn=6), chest=R(fwd=3, turn=10), head=R(fwd=4, turn=4),
                  hand_r=Hand(P(0.26, 0.02, 0.92), D(-0.2, 0.4, 0.6), D(0.9, -0.3, 0.2)), elbow_r=P(0.8, -0.7, 0.2), fingers_r=FIST)
    punch = lean(N, hips_loc=P(0.03, 0.04, -0.015), hips=R(turn=-6, side=-2), chest=R(fwd=4, turn=-10, side=2),
                 head=R(fwd=2, side=11, turn=-5), hand_r=Hand(P(0.23, 0.50, 1.12), D(-0.35, 1, 0.05), D(1, 0.1, 0.0)),
                 elbow_r=P(1.0, -0.3, 0.0), fingers_r=THUMB, hand_l=HIP_L)
    settle = lean(punch, hand_r=tu, hips_loc=P(0.025, 0.03, -0.015), chest=R(fwd=3, turn=-8, side=2))
    nod = lean(settle, head=R(fwd=9, side=12, turn=-6), hips_loc=P(0.025, 0.03, -0.025))
    clip("emote_thumbsup", 2.2, [
        Key(0.0, N, stop=True),
        Key(0.24, windup, "inout", stop=True),
        Key(0.40, punch, "back", stop=True),
        Key(0.62, settle, "inout"),
        Key(0.86, nod, "inout"), Key(1.08, settle, "inout", stop=True),
        Key(1.55, lean(N, hips_loc=P(0.01, 0.0, -0.02), hand_r=Hand(P(0.30, 0.16, 0.80), D(-0.1, 0.3, -0.9), D(1, 0, 0)),
                       fingers_r=SOFT), "inout"),
        Key(2.2, N, "inout", stop=True),
    ], "Thumbs-up: the body coils away with the fist back, then twists through and punches a thumbs-up forward with an "
       "overshoot, settles, a nod and a wink, the arm drops on an arc.")

    # =============================================================== SHRUG (2.1 s)
    # No clavicle channel on the authoring rig, so the shrug is sold by the whole chain: chest up and back, head sinks
    # and tilts, elbows tuck in to the ribs while the forearms rotate out palms-up, eyebrows up (face keys), then the
    # chest drops and the hands fall (follow-through), one last little head shake.
    def palm(side, pos):
        sx = 1 if side == "r" else -1
        return Hand(pos, D(sx * 0.75, 0.55, 0.1), D(sx * 0.1, 0.15, -1))
    shrug = lean(N, hips_loc=P(-0.01, -0.01, 0.008), hips=R(fwd=-2), spine=R(fwd=-3), chest=R(fwd=-8, side=3),
                 head=R(fwd=4, side=13, turn=-6),
                 hand_r=palm("r", P(0.36, 0.30, 0.92)), hand_l=palm("l", P(-0.36, 0.30, 0.92)),
                 elbow_r=P(0.45, -0.1, 0.55), elbow_l=P(-0.45, -0.1, 0.55), fingers_r=PALM_UP, fingers_l=PALM_UP)
    over = lean(shrug, hips_loc=P(-0.01, -0.01, 0.012), chest=R(fwd=-10, side=3), head=R(fwd=5, side=15, turn=-7),
                hand_r=palm("r", P(0.38, 0.31, 0.96)), hand_l=palm("l", P(-0.38, 0.31, 0.96)))
    shake = lean(shrug, head=R(fwd=3, side=8, turn=6))
    clip("emote_shrug", 2.1, [
        Key(0.0, N, stop=True),
        Key(0.20, lean(N, hips_loc=P(-0.02, 0.0, -0.035), chest=R(fwd=5), head=R(fwd=6),
                       hand_r=Hand(P(0.30, 0.10, 0.66), D(0.1, 0.2, -1), D(1, 0, 0)),
                       hand_l=Hand(P(-0.30, 0.10, 0.66), D(-0.1, 0.2, -1), D(-1, 0, 0))), "inout", stop=True),
        Key(0.40, over, "out", stop=True),
        Key(0.58, shrug, "inout"),
        Key(1.00, shake, "inout"), Key(1.20, shrug, "inout", stop=True),
        Key(1.48, lean(N, hips_loc=P(-0.02, 0.0, -0.03), chest=R(fwd=4), head=R(fwd=5, side=6),
                       hand_r=Hand(P(0.36, 0.12, 0.70), D(0.3, 0.2, -1), D(1, 0, 0)), hand_l=Hand(P(-0.36, 0.12, 0.70), D(-0.3, 0.2, -1), D(-1, 0, 0)),
                       fingers_r=SOFT, fingers_l=SOFT), "in"),
        Key(1.68, lean(N, hips_loc=P(-0.03, 0.0, -0.01)), "out"),
        Key(2.1, N, "inout", stop=True),
    ], "Shrug: a little dip, then the chest lifts and the head sinks and tilts as the elbows tuck and the palms turn up "
       "(overshoot, settle), a small head shake, the chest drops and the hands fall with follow-through.")

    # =============================================================== LAUGH (2.6 s)
    # An inhale (chest up, head back), the laugh bursts out with the head thrown back and quick shoulder-chest
    # chuckles that decay, then it folds forward with a hand on the tummy and the other on the knee, and recovers
    # wiping a happy tear.
    tummy = Hand(P(0.10, 0.28, 0.80), D(-0.8, 0.3, -0.25), D(0.2, 1, 0.1))
    knee = Hand(P(-0.20, 0.30, 0.44), D(0.1, 0.4, -0.9), D(-0.3, 0.8, 0.5))
    inhale = lean(N, hips_loc=P(-0.02, -0.01, 0.01), chest=R(fwd=-6), head=R(fwd=-8),
                  hand_r=Hand(P(0.28, 0.10, 0.72), D(-0.2, 0.3, -0.9), D(1, 0, 0)), hand_l=Hand(P(-0.28, 0.10, 0.72), D(0.2, 0.3, -0.9), D(-1, 0, 0)))
    back = lean(N, hips_loc=P(-0.02, -0.03, -0.01), hips=R(fwd=-5), spine=R(fwd=-8), chest=R(fwd=-14, side=3),
                head=R(fwd=-24, side=6), hand_r=tummy, fingers_r=BELLY,
                hand_l=Hand(P(-0.32, 0.12, 0.74), D(-0.4, 0.3, -0.8), D(-0.8, -0.1, 0.5)))
    def chuckle(i, k):
        a = 1 if i % 2 == 0 else -1
        return lean(back, chest=R(fwd=-14 + 4 * a * k, side=3), head=R(fwd=-24 + 6 * a * k, side=6 - 2 * a * k),
                    hips_loc=P(-0.02, -0.03, -0.01 - 0.012 * (a + 1) * k))
    fold = lean(N, hips_loc=P(0.0, 0.05, -0.07), hips=R(fwd=10), spine=R(fwd=8), chest=R(fwd=12, turn=-4), head=R(fwd=-4, side=-6),
                hand_r=tummy, fingers_r=BELLY, hand_l=knee, elbow_l=P(-1.0, 0.0, 0.2), knee_l=P(-0.3, 1.0, 0.5), knee_r=P(0.3, 1.0, 0.5))
    fold2 = lean(fold, chest=R(fwd=15, turn=-4), head=R(fwd=-2, side=-8), hips_loc=P(0.0, 0.05, -0.08))
    tear = lean(N, hips_loc=P(-0.02, 0.0, -0.02), chest=R(fwd=1), head=R(fwd=3, side=-8, turn=-4),
                hand_r=Hand(P(0.09, 0.36, 1.42), D(-0.4, 0.2, 0.9), D(0.3, 0.9, 0.1), face=True), elbow_r=P(0.8, -0.2, -0.8),
                fingers_r=(0.3, 0.1, 0.6, 0.7, 0.75, 0.0), hand_l=HIP_L)
    keys = [Key(0.0, N, stop=True), Key(0.22, inhale, "inout", stop=True), Key(0.38, back, "out")]
    t = 0.38
    for i, k in enumerate([1.0, 1.0, 0.85, 0.7, 0.5]):
        t += 0.1
        keys.append(Key(t, chuckle(i, k), "inout"))
    keys += [Key(t + 0.28, fold, "inout", stop=True), Key(t + 0.42, fold2, "inout"), Key(t + 0.56, fold, "inout"),
             Key(t + 0.70, fold2, "inout", stop=True),
             Key(t + 1.12, tear, "inout", stop=True),
             Key(t + 1.38, lean(tear, hand_r=Hand(P(0.12, 0.34, 1.40), D(-0.4, 0.2, 0.9), D(0.3, 0.9, 0.1), face=True)), "inout"),
             Key(t + 1.72, N, "inout", stop=True)]
    clip("emote_laugh", round(t + 1.72, 2), keys, "Laugh: inhale, the laugh bursts out with the head thrown back and "
         "decaying chuckles, folds forward holding the tummy with a hand on the knee, recovers wiping a happy tear.",
         events={"fold": round((t + 0.28) / (t + 1.72), 4)})
    return out
