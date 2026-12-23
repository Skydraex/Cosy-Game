"""SPEC v30 emote-wheel clips (Emotes specialist): point, peace sign, heart hands, cute, cool, cheer, bow, thumbs-up.

The older emotes (wave, clap, laugh, shrug, think, yawn, dance) live in emotes.py (Animation / Skill feel) and the ground
sit in social.py; the wheel uses those as they are.

Every clip here starts and ends in the frame-0 pose of the hand-made `idle` (locomotion.py, weight on the left leg), so
the 0.18 s crossfade in and out of the standing idle is invisible. Poses are one-shots built Disney-style:
anticipation (a small counter-move or dip) -> snap into the pose with an overshoot ("back") -> settle -> a living hold
(weight sways, head tilts, a little emphasis) -> release with follow-through. Arms never cross the torso surface:
hands stay at least 0.20 m in front of the chest line (authoring space).
"""
import math
from mathutils import Vector
from ..engine import Clip, Key, P, D, R, Hand, Foot
from ..poses import merge

# finger shapes (curl thumb, index, middle, ring, little, spread)
PEACE = (0.85, 0.0, 0.0, 0.95, 0.95, 0.55)
THUMB_UP = (0.0, 0.95, 0.95, 0.95, 0.95, 0.0)
HEART = (0.12, 0.55, 0.58, 0.62, 0.68, 0.0)
CLASP = (0.45, 0.55, 0.6, 0.65, 0.7, 0.0)

HIP_L = Hand(P(-0.30, 0.02, 0.66), D(0.2, 0.3, -1), D(-1, 0.1, 0.2))
HIP_R = Hand(P(0.30, 0.02, 0.66), D(-0.2, 0.3, -1), D(1, 0.1, 0.2))


def idle_stand(c, w=-1.0, hips_dz=-0.012):
    """The CURRENT player idle's standing pose (hand-made `idle`, locomotion.py `stand`), w = -1 weight on the left leg
    .. +1 right. Every emote starts and ends here (AD round 78: never the old arms-out KayKit idle)."""
    d = {
        "foot_l": Foot(P(0.015, 0.02, 0), R(turn=-7)), "foot_r": Foot(P(-0.015, -0.02, 0), R(turn=9)),
        "knee_l": P(-0.2, 1.0, 0.45), "knee_r": P(0.2, 1.0, 0.45),
        "hips_loc": P(0.032 * w, 0.0, hips_dz),
        "hips": R(side=-3.0 * w, turn=2.0 * w), "spine": R(side=1.5 * w, fwd=1), "chest": R(side=2.0 * w, turn=-1.5 * w, fwd=1),
        "head": R(side=-1.5 * w, turn=-3.0 * w, fwd=2),
        "fingers_l": "relaxed", "fingers_r": "relaxed",
    }
    for side, sx in (("r", 1), ("l", -1)):
        d["hand_" + side] = Hand(P(sx * 0.305 + 0.012 * w, 0.03, 0.605), D(sx * 0.03, 0.12, -1), D(sx * 1, 0.08, 0.04))
        d["elbow_" + side] = P(sx * 0.35, -0.5, 0.85)
    return merge(c.idle, d)


PUSH = 1.3     # AD round 78: key poses ~30 % further (body lean / twist / tilt and hip travel, measured from the idle)


def push(pose, base, k=PUSH):
    """Exaggerates a pose away from `base`: hips/spine/chest/head rotations and the hip offset times k."""
    out = dict(pose)
    for ch in ("hips", "spine", "chest", "head"):
        a, b = pose.get(ch), base.get(ch)
        if isinstance(a, R) and isinstance(b, R):
            out[ch] = R(b.fwd + (a.fwd - b.fwd) * k, b.side + (a.side - b.side) * k, b.turn + (a.turn - b.turn) * k)
    a, b = pose.get("hips_loc"), base.get("hips_loc")
    if a is not None and b is not None and not isinstance(a, R):
        out["hips_loc"] = b + (a - b) * k
    return out


EASE_IN, EASE_OUT = 0.26, 0.32     # AD round 85: never leave or return to the idle faster than this


def ease_ends(cl):
    """One-shots: the first move away from the idle takes >= EASE_IN s and the return >= EASE_OUT s (keys shifted,
    the clip lengthened, impact/events re-normalised)."""
    if cl.loop or len(cl.keys) < 3: return
    old = cl.length
    ks = sorted(cl.keys, key=lambda k: k.t)
    lead = max(0.0, EASE_IN - ks[1].t)
    tail = max(0.0, EASE_OUT - (ks[-1].t - ks[-2].t))
    if lead <= 0 and tail <= 0: return
    for k in ks[1:]: k.t += lead
    ks[-1].t += tail
    cl.length = ks[-1].t
    cl.keys = ks
    fix = lambda u: round((u * old + lead) / cl.length, 4)
    if cl.impact is not None: cl.impact = fix(cl.impact)
    cl.events = {k: fix(v) for k, v in cl.events.items()}


def polish(clips, c):
    """Applied by clips/__init__.build_all to every emote clip: push every key pose (not the idle ends)."""
    base = idle_stand(c, -1.0)
    for cl in clips.values():
        if getattr(cl, "authored", False) or cl.name == "sit_ground_down":
            ease_ends(cl)
            continue
        if not cl.name.startswith("emote_"): continue
        for kk in cl.keys:
            kk.pose = push(kk.pose, base)


def make(c):
    out = []

    def stand(w, hips_dz=-0.012):
        return idle_stand(c, w, hips_dz)

    N = stand(-1.0)

    def dip(base, dz=-0.045, fwd=5, **kw):
        """Anticipation: a soft knee dip with the chest and head folding in (the spring before the pose)."""
        d = merge(base, hips_loc=P(-0.032, 0.0, dz), chest=R(fwd=fwd), head=R(fwd=fwd + 3))
        d.update(kw)
        return d

    # ------------------------------------------------------------------ point ("look, over there!")
    point_hand = Hand(P(0.20, 0.64, 1.14), D(0.08, 1, 0.05), D(0, 0.1, 1))
    point = merge(N, hips_loc=P(0.02, 0.06, -0.02), hips=R(fwd=3, turn=-4), spine=R(fwd=4), chest=R(fwd=8, turn=-6, side=-2),
                  head=R(fwd=0, turn=10, side=-2), hand_r=point_hand, elbow_r=P(0.9, -0.3, 0.2), fingers_r="point",
                  hand_l=HIP_L, fingers_l="relaxed")
    jab = merge(point, hand_r=Hand(P(0.21, 0.72, 1.16), D(0.08, 1, 0.07), D(0, 0.1, 1)), chest=R(fwd=10, turn=-7, side=-2),
                head=R(fwd=-2, turn=12, side=-3), hips_loc=P(0.02, 0.08, -0.025))
    wind = merge(N, hips_loc=P(-0.02, -0.01, -0.04), chest=R(fwd=2, turn=10), head=R(fwd=2, turn=6),
                 hand_r=Hand(P(0.22, 0.20, 0.98), D(0.1, 0.6, 0.6), D(0.8, 0, 0.4)), elbow_r=P(0.9, -0.6, 0.4),
                 fingers_r="point", hand_l=HIP_L)
    out.append(Clip("emote_point", 2.5, [
        Key(0.0, N, stop=True),
        Key(0.30, wind, "inout", stop=True),
        Key(0.52, point, "back", stop=True),
        Key(0.95, jab, "inout"), Key(1.15, point, "inout"),
        Key(1.85, merge(point, head=R(fwd=0, turn=-4, side=2)), "inout", stop=True),
        Key(2.5, N, "inout", stop=True),
    ], notes="'Look, over there!': draws the hand in to the chest, shoots a pointing arm forward with an overshoot, "
             "jabs once for emphasis, glances back to you, relaxes."))

    # ------------------------------------------------------------------ peace sign (the silly finger pose)
    peace_hand = Hand(P(0.31, 0.36, 1.36), D(0.25, 0.05, 1), D(0.1, -1, 0.0), face=True)
    peace = merge(N, hips_loc=P(-0.09, 0.0, -0.02), hips=R(side=10, turn=-6), spine=R(side=-5), chest=R(fwd=-2, side=-8, turn=6),
                  head=R(fwd=5, side=18, turn=-8), hand_r=peace_hand, elbow_r=P(1.0, 0.2, -0.6), fingers_r=PEACE,
                  hand_l=HIP_L, fingers_l="relaxed",
                  foot_r=Foot(P(0.02, 0.06, 0.03), R(fwd=-22, turn=14)))
    peace_b = merge(peace, head=R(fwd=6, side=18, turn=-8), chest=R(fwd=-1, side=-7, turn=7),
                    hand_r=Hand(P(0.32, 0.37, 1.38), D(0.32, 0.05, 1), D(0.1, -1, 0.0), face=True))
    out.append(Clip("emote_peace", 3.3, [
        Key(0.0, N, stop=True),
        Key(0.26, dip(N, hips_loc=P(0.02, 0.0, -0.05)), "inout", stop=True),
        Key(0.50, peace, "back", stop=True),
        Key(1.25, peace_b, "inout"), Key(1.95, peace, "inout"), Key(2.45, peace_b, "inout", stop=True),
        Key(3.3, N, "inout", stop=True),
    ], notes="Silly peace sign: little dip, hip pops out, V-fingers beside the face with a big head tilt and a toe point, "
             "rocks the tilt twice, relaxes."))

    # ------------------------------------------------------------------ heart hands
    def heart_hands(z, f, dx=0.0):
        return {"hand_r": Hand(P(0.055 + dx, f, z), D(-0.55, 0.15, 0.82), D(0.15, 1, 0.1)),
                "hand_l": Hand(P(-0.055 - dx, f, z), D(0.55, 0.15, 0.82), D(-0.15, 1, 0.1)),
                "elbow_r": P(1.0, -0.2, -0.3), "elbow_l": P(-1.0, -0.2, -0.3), "fingers_r": HEART, "fingers_l": HEART}
    heart = merge(N, heart_hands(1.16, 0.40, 0.0), hips_loc=P(0.07, 0.0, -0.02), hips=R(side=-8, turn=4), spine=R(side=4),
                  chest=R(fwd=3, side=5), head=R(fwd=6, side=-18, turn=6))
    offer = merge(N, heart_hands(1.14, 0.52), hips_loc=P(-0.04, 0.02, -0.005), hips=R(side=6), chest=R(fwd=8, side=-4),
                  head=R(fwd=5, side=16, turn=-5),
                  foot_l=Foot(P(0.0, -0.10, 0.10), R(fwd=-55)), knee_l=P(-0.2, 1.0, 0.3))
    gather = merge(N, hips_loc=P(-0.02, 0.0, -0.05), chest=R(fwd=8), head=R(fwd=12, side=-4),
                   hand_r=Hand(P(0.14, 0.24, 0.92), D(-0.4, 0.3, 0.8), D(0.3, 1, 0)),
                   hand_l=Hand(P(-0.14, 0.24, 0.92), D(0.4, 0.3, 0.8), D(-0.3, 1, 0)), fingers_r="cup", fingers_l="cup")
    out.append(Clip("emote_heart", 3.6, [
        Key(0.0, N, stop=True),
        Key(0.32, gather, "inout", stop=True),
        Key(0.58, heart, "back", stop=True),
        Key(1.30, offer, "inout", stop=True),
        Key(2.20, merge(offer, head=R(fwd=4, side=14, turn=-4), chest=R(fwd=6, side=-2)), "inout"),
        Key(2.75, heart, "inout", stop=True),
        Key(3.6, N, "inout", stop=True),
    ], notes="Heart hands: gathers the hands at the chest, pops a finger heart in front of it with a shy head tilt, offers "
             "it forward on one foot (heel kicked up), sways, back to the chest, relaxes."))

    # ------------------------------------------------------------------ cute pose (hands clasped under the chin, heel pop)
    clasp_r = Hand(P(0.05, 0.27, 1.10), D(-0.5, 0.25, 0.8), D(0.2, 1, -0.1))
    clasp_l = Hand(P(-0.05, 0.27, 1.10), D(0.5, 0.25, 0.8), D(-0.2, 1, -0.1))
    def cute(s):
        """s = -1 tilt left .. +1 tilt right; the opposite heel is kicked up behind."""
        d = merge(N, hips_loc=P(0.06 * s, 0.0, -0.02), hips=R(side=-8 * s, turn=4 * s), spine=R(side=4 * s),
                  chest=R(fwd=3, side=6 * s, turn=-3 * s), head=R(fwd=7, side=-20 * s, turn=6 * s),
                  hand_r=clasp_r, hand_l=clasp_l, elbow_r=P(0.35, 0.2, -1.0), elbow_l=P(-0.35, 0.2, -1.0),
                  fingers_r=CLASP, fingers_l=CLASP)
        kick = "foot_l" if s > 0 else "foot_r"
        knee = "knee_l" if s > 0 else "knee_r"
        d[kick] = Foot(P(0.0, -0.14, 0.15), R(fwd=-70))
        d[knee] = P(-0.2 if s > 0 else 0.2, 1.0, 0.25)
        return d
    out.append(Clip("emote_cute", 3.4, [
        Key(0.0, N, stop=True),
        Key(0.28, dip(N, dz=-0.04, fwd=6), "inout", stop=True),
        Key(0.55, cute(1), "back", stop=True),
        Key(1.35, merge(cute(1), head=R(fwd=8, side=-19, turn=6)), "inout"),
        Key(1.85, cute(-1), "inout", stop=True),
        Key(2.55, merge(cute(-1), head=R(fwd=8, side=19, turn=-6)), "inout"),
        Key(3.4, N, "inout", stop=True),
    ], notes="Cute pose: hands clasped under the chin, head tilted, one heel kicked up behind; swaps sides once, relaxes."))

    # ------------------------------------------------------------------ masculine variants (AD round 81): playful, not coy
    # Broader stance, weight centred, a grin (face keys) and a shoulder bounce instead of the knee pop and the big tilt.
    # EmoteDB plays "<clip>_m" on masculine bodies when it exists.
    wide = {"foot_l": Foot(P(-0.07, 0.02, 0), R(turn=-12)), "foot_r": Foot(P(0.07, -0.01, 0), R(turn=12)),
            "knee_l": P(-0.5, 1.0, 0.45), "knee_r": P(0.5, 1.0, 0.45)}
    def cute_m(s):
        return merge(N, wide, hips_loc=P(0.02 * s, 0.0, -0.035), hips=R(side=-3 * s, turn=5 * s), spine=R(side=2 * s),
                     chest=R(fwd=4, side=3 * s, turn=-6 * s), head=R(fwd=2, side=-7 * s, turn=8 * s),
                     hand_r=Hand(P(0.20, 0.34, 1.08), D(-0.3, 0.5, 0.8), D(0.7, 0.6, -0.1)),
                     hand_l=Hand(P(-0.20, 0.34, 1.08), D(0.3, 0.5, 0.8), D(-0.7, 0.6, -0.1)),
                     elbow_r=P(1.0, -0.2, -0.6), elbow_l=P(-1.0, -0.2, -0.6), fingers_r="fist", fingers_l="fist")
    bounce = lambda d: merge(d, hips_loc=Vector(d["hips_loc"]) + P(0, 0, 0.025), chest=R(fwd=1, side=d["chest"].side, turn=d["chest"].turn))
    out.append(Clip("emote_cute_m", 3.4, [
        Key(0.0, N, stop=True),
        Key(0.28, dip(N, dz=-0.05, fwd=6), "inout", stop=True),
        Key(0.52, cute_m(1), "back", stop=True),
        Key(0.80, bounce(cute_m(1)), "inout"), Key(1.05, cute_m(1), "inout"),
        Key(1.55, cute_m(-1), "inout", stop=True),
        Key(1.85, bounce(cute_m(-1)), "inout"), Key(2.10, cute_m(-1), "inout"),
        Key(2.55, cute_m(-1), "inout", stop=True),
        Key(3.4, N, "inout", stop=True),
    ], notes="Masculine Cute Pose: broad stance, little 'yay' fists at the chest, two shoulder bounces side to side, big grin."))
    heart_mp = merge(N, wide, heart_hands(1.10, 0.46), hips_loc=P(0.0, 0.0, -0.03), chest=R(fwd=4, side=2),
                     head=R(fwd=3, side=-7, turn=4))
    heart_mo = merge(N, wide, heart_hands(1.12, 0.56), hips_loc=P(0.0, 0.03, -0.02), chest=R(fwd=8, side=-1),
                     head=R(fwd=2, side=6, turn=-3))
    out.append(Clip("emote_heart_m", 3.6, [
        Key(0.0, N, stop=True),
        Key(0.32, gather, "inout", stop=True),
        Key(0.58, heart_mp, "back", stop=True),
        Key(1.30, heart_mo, "inout", stop=True),
        Key(2.20, bounce(heart_mo), "inout"),
        Key(2.75, heart_mp, "inout", stop=True),
        Key(3.6, N, "inout", stop=True),
    ], notes="Masculine Heart Hands: broad stance, finger heart held out at the chest, a grin and a wink, a little bounce."))

    # ------------------------------------------------------------------ cool / serious pose (arms folded, chin up)
    fold = merge(N, hips_loc=P(0.05, -0.01, -0.01), hips=R(side=-5, turn=8), spine=R(fwd=-2, side=2), chest=R(fwd=-5, side=3, turn=-6),
                 head=R(fwd=-8, side=-4, turn=-10),
                 hand_r=Hand(P(0.06, 0.26, 0.93), D(-0.9, 0.1, 0.2), D(0, 1, 0.3)),
                 hand_l=Hand(P(-0.06, 0.30, 0.99), D(0.9, 0.1, 0.25), D(0, 1, 0.4)),
                 elbow_r=P(1.0, 0.1, -0.5), elbow_l=P(-1.0, 0.1, -0.5), fingers_r="flat", fingers_l="relaxed",
                 foot_l=Foot(P(-0.05, 0.05, 0), R(turn=-16)))
    nod = merge(fold, head=R(fwd=4, side=-3, turn=-8), hips_loc=P(0.05, -0.01, -0.02))
    look = merge(fold, head=R(fwd=-6, side=-2, turn=6), chest=R(fwd=-4, side=3, turn=-3))
    out.append(Clip("emote_cool", 3.6, [
        Key(0.0, N, stop=True),
        Key(0.30, merge(N, hips_loc=P(0.02, 0.0, -0.04), chest=R(fwd=4, turn=4), head=R(fwd=6),
                        hand_r=Hand(P(0.10, 0.24, 0.80), D(-0.6, 0.3, 0.3), D(0, 1, 0.2)),
                        hand_l=Hand(P(-0.10, 0.24, 0.84), D(0.6, 0.3, 0.3), D(0, 1, 0.2))), "inout"),
        Key(0.62, fold, "back", stop=True),
        Key(1.30, nod, "inout", stop=True), Key(1.62, fold, "out", stop=True),
        Key(2.40, look, "inout", stop=True),
        Key(2.85, fold, "inout", stop=True),
        Key(3.6, N, "inout", stop=True),
    ], notes="Cool / serious: arms fold across the chest, weight sinks onto one hip, chin up; a slow 'sup' nod, a look aside, relaxes."))

    # ------------------------------------------------------------------ cheer (both fists up, onto the toes)
    toes = {"foot_l": Foot(P(0, 0, 0.07), R(fwd=-30)), "foot_r": Foot(P(0, 0, 0.07), R(fwd=-30))}     # heel lift, toes stay down
    crouch = merge(N, hips_loc=P(0.0, -0.02, -0.11), hips=R(fwd=6), spine=R(fwd=6), chest=R(fwd=10), head=R(fwd=8),
                   hand_r=Hand(P(0.20, 0.22, 0.70), D(-0.2, 0.4, -0.8), D(0.6, -0.3, 0.3)),
                   hand_l=Hand(P(-0.20, 0.22, 0.70), D(0.2, 0.4, -0.8), D(-0.6, -0.3, 0.3)),
                   fingers_r="fist", fingers_l="fist", knee_l=P(-0.3, 1.0, 0.4), knee_r=P(0.3, 1.0, 0.4))
    up = merge(N, toes, hips_loc=P(0.0, 0.0, 0.07), hips=R(fwd=-3), spine=R(fwd=-5), chest=R(fwd=-12), head=R(fwd=-18),
               hand_r=Hand(P(0.34, 0.06, 1.84), D(0.15, 0.05, 1), D(0.9, -0.3, 0)),
               hand_l=Hand(P(-0.34, 0.06, 1.84), D(-0.15, 0.05, 1), D(-0.9, -0.3, 0)),
               elbow_r=P(1, -0.3, 0.6), elbow_l=P(-1, -0.3, 0.6), fingers_r="fist", fingers_l="fist")
    pump = merge(up, hips_loc=P(0.0, 0.0, 0.0), chest=R(fwd=-4), head=R(fwd=-8),
                 hand_r=Hand(P(0.40, 0.10, 1.48), D(0.2, 0.1, 1), D(0.9, -0.3, 0)),
                 hand_l=Hand(P(-0.40, 0.10, 1.48), D(-0.2, 0.1, 1), D(-0.9, -0.3, 0)))
    out.append(Clip("emote_cheer", 2.3, [
        Key(0.0, N, stop=True),
        Key(0.28, crouch, "inout", stop=True),
        Key(0.48, up, "back", stop=True),
        Key(0.80, pump, "inout"), Key(1.05, up, "out"), Key(1.30, pump, "inout"), Key(1.52, up, "out", stop=True),
        Key(2.3, N, "inout", stop=True),
    ], notes="Cheer: crouches with fists low, springs onto the toes with both fists thrown up, two pumps, settles back."))

    # ------------------------------------------------------------------ bow (polite, hand on heart)
    heart_hand = Hand(P(0.07, 0.24, 1.02), D(-0.9, 0.2, 0.2), D(0, 1, 0.1))
    tuck_l = Hand(P(-0.22, -0.10, 0.70), D(0.5, -0.3, -0.6), D(-0.3, -1, 0))
    prep = merge(N, hips_loc=P(-0.01, 0.0, 0.01), chest=R(fwd=-3), head=R(fwd=-4), hand_r=heart_hand, elbow_r=P(0.9, -0.3, 0.2),
                 hand_l=tuck_l, elbow_l=P(-0.8, -0.6, 0.6), fingers_r="flat", fingers_l="relaxed",
                 foot_r=Foot(P(0.0, -0.06, 0.0), R(turn=12)))
    # AD round 81: a ~30 degree bow (after the 1.3 push), head kept in line so the hair never hides the face
    bowed = merge(prep, hips_loc=P(-0.01, -0.035, -0.015), hips=R(fwd=10), spine=R(fwd=6), chest=R(fwd=5), head=R(fwd=2),
                  hand_r=Hand(P(0.07, 0.42, 0.88), D(-0.9, 0.2, -0.1), D(0, 0.7, 0.7)))
    out.append(Clip("emote_bow", 2.7, [
        Key(0.0, N, stop=True),
        Key(0.35, prep, "inout", stop=True),
        Key(0.85, bowed, "inout", stop=True),
        Key(1.45, merge(bowed, head=R(fwd=4)), "inout", stop=True),
        Key(1.90, merge(prep, chest=R(fwd=-5), head=R(fwd=-6, side=6)), "back", stop=True),
        Key(2.7, N, "inout", stop=True),
    ], notes="Polite bow: rises a touch, right hand to the heart, left tucked behind, a slow bow from the hips, "
             "rises with a little lean back and a head tilt, relaxes."))

    # ------------------------------------------------------------------ thumbs-up
    thumb = Hand(P(0.22, 0.44, 1.08), D(-0.35, 1, 0.05), D(1, 0.1, 0.0))
    tup = merge(N, hips_loc=P(0.02, 0.01, -0.012), hips=R(turn=-5, side=-2), chest=R(fwd=3, turn=-8, side=2),
                head=R(fwd=2, side=10, turn=-4), hand_r=thumb, elbow_r=P(1.0, -0.4, 0.1), fingers_r=THUMB_UP,
                hand_l=HIP_L, fingers_l="relaxed")
    tup2 = merge(tup, hand_r=Hand(P(0.23, 0.48, 1.12), D(-0.35, 1, 0.1), D(1, 0.1, 0.0)), head=R(fwd=6, side=12, turn=-5))
    out.append(Clip("emote_thumbsup", 2.2, [
        Key(0.0, N, stop=True),
        Key(0.26, merge(N, hips_loc=P(-0.02, -0.01, -0.04), chest=R(fwd=3, turn=6), head=R(fwd=6),
                        hand_r=Hand(P(0.26, 0.10, 0.86), D(-0.3, 0.5, 0.5), D(1, 0, 0)), fingers_r="fist"), "inout", stop=True),
        Key(0.46, tup, "back", stop=True),
        Key(0.80, tup2, "inout"), Key(1.0, tup, "inout"), Key(1.45, tup2, "inout", stop=True),
        Key(2.2, N, "inout", stop=True),
    ], notes="Thumbs-up: winds the fist back, punches a thumbs-up forward with a head tilt and a nod, relaxes."))

    return out
