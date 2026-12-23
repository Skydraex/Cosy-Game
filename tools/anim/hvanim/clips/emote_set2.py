"""Batch 2 of the P69 emote overhaul (same standard as emote_starters.py): peace, heart hands, cute, cool, cheer, bow,
dance, sleepy yawn, plus the playful masculine Cute / Heart Hands variants ("_m", AD round 81).

Loaded after emote_starters, so these replace the earlier versions in emote_wheel.py / emotes.py.
Same rules: anticipation -> breakdown on an arc -> overshoot -> settle -> moving hold -> release with follow-through;
overlap via per-channel delays; real finger shapes; contacts placed in the baking rig's own space and measured with
tools/emotes/emote_contacts.py (heart: index and thumb tips meet; cute: palms meet; feet never slide).
"""
import math
from ..engine import Clip, Key, P, D, R, Hand, Foot
from ..poses import merge
from .emote_wheel import idle_stand
from .emote_starters import DELAY, SOFT, FIST, FLAT

PEACE = (0.82, 0.0, 0.0, 0.95, 0.95, 0.6)
HEART = (0.32, 0.55, 0.62, 0.66, 0.7, 0.0)
CLASP = (0.45, 0.6, 0.65, 0.7, 0.75, 0.0)
OPEN = (0.05, 0.0, 0.03, 0.05, 0.08, 0.7)


def make(c):
    out = []
    N = idle_stand(c, -1.0)
    hz = c.rig.B["head"].to_translation().z
    s = hz / 1.647

    def W(right, fwd, up):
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
    rest_r = Hand(P(0.30, 0.10, 0.74), D(-0.1, 0.25, -0.95), D(1, 0, 0))
    rest_l = Hand(P(-0.30, 0.10, 0.74), D(0.1, 0.25, -0.95), D(-1, 0, 0))
    dip = lean(N, hips_loc=P(-0.03, 0.0, -0.04), chest=R(fwd=5), head=R(fwd=7), hand_r=rest_r, hand_l=rest_l)

    def heel(side, up=0.15, back=-0.15, rot=-70):
        k = "foot_" + side
        return {k: Foot(P(0.0, back, up), R(fwd=rot)), "knee_" + side: P(-0.2 if side == "l" else 0.2, 1.0, 0.25)}

    # =============================================================== PEACE SIGN (3.3 s)
    # Little hop-dip, hip pops out to the left while the right hand flicks up through an arc to a V beside the eye
    # (wrist snaps last), head tilts into it, toe pointed; the V wiggles twice with a counter-tilt, release.
    def peace_pose(tilt=1.0, k=1.0):
        return lean(N, hips_loc=P(-0.08 * k, 0.0, -0.02), hips=R(side=9 * k, turn=-6), spine=R(side=-5 * k), chest=R(fwd=-2, side=-7 * k, turn=6),
                    head=R(fwd=4, side=17 * tilt, turn=-7), hand_r=Hand(P(0.31, 0.36, 1.36), D(0.25, 0.05, 1), D(0.1, -1, 0.0), face=True),
                    elbow_r=P(1.0, 0.2, -0.6), fingers_r=PEACE, hand_l=HIP_L, fingers_l=SOFT,
                    foot_r=Foot(P(0.03, 0.07, 0.03), R(fwd=-24, turn=14)))
    flick = lean(N, hips_loc=P(-0.05, 0.0, -0.025), chest=R(fwd=1, side=-4, turn=3), head=R(fwd=2, side=8),
                 hand_r=Hand(P(0.34, 0.28, 1.06), D(0.5, 0.4, 0.7), D(0.3, -0.9, 0)), elbow_r=P(1.0, 0.0, -0.5), fingers_r=SOFT)
    clip("emote_peace", 3.3, [
        Key(0.0, N, stop=True), Key(0.22, dip, "inout", stop=True), Key(0.38, flick, "out"),
        Key(0.52, peace_pose(1.15, 1.1), "back", stop=True), Key(0.80, peace_pose(), "inout"),
        Key(1.20, lean(peace_pose(1.25), hand_r=Hand(P(0.32, 0.37, 1.39), D(0.35, 0.05, 1), D(0.1, -1, 0.0), face=True)), "inout"),
        Key(1.55, peace_pose(0.95), "inout"),
        Key(1.90, lean(peace_pose(1.25), hand_r=Hand(P(0.32, 0.37, 1.39), D(0.35, 0.05, 1), D(0.1, -1, 0.0), face=True)), "inout"),
        Key(2.35, peace_pose(), "inout", stop=True),
        Key(2.75, lean(N, hips_loc=P(-0.04, 0.0, -0.02), hand_r=Hand(P(0.33, 0.14, 0.86), D(0.2, 0.2, -0.95), D(1, 0, 0)), fingers_r=SOFT), "inout"),
        Key(3.3, N, "inout", stop=True),
    ], "Peace sign: dip, hip pops out, the hand flicks up on an arc into a V beside the eye (wrist last), head tilts "
       "into it with a pointed toe, two little V wiggles with counter-tilts, release.")

    # =============================================================== HEART HANDS (3.6 s) + masculine variant
    # The hands gather at the chest, then form the heart in front of the upper chest: palms toward you, curled
    # fingers make the lobes with the index tips touching on top, thumbs meet at the point (world-space targets).
    def heart_hands(up=0.765, fwd=0.32, dx=0.0):
        return {"hand_r": Hand(W(0.030 + dx, fwd, up), D(-0.7, 0.05, 0.72), D(0.05, 1, 0.1), world=True),
                "hand_l": Hand(W(-0.030 + dx, fwd, up), D(0.7, 0.05, 0.72), D(-0.05, 1, 0.1), world=True),
                "elbow_r": P(1.0, -0.1, -0.4), "elbow_l": P(-1.0, -0.1, -0.4), "fingers_r": HEART, "fingers_l": HEART}
    gather = lean(N, hips_loc=P(-0.02, 0.0, -0.045), chest=R(fwd=8), head=R(fwd=10, side=-4),
                  hand_r=Hand(P(0.12, 0.26, 0.92), D(-0.4, 0.3, 0.8), D(0.3, 1, 0)), hand_l=Hand(P(-0.12, 0.26, 0.92), D(0.4, 0.3, 0.8), D(-0.3, 1, 0)),
                  fingers_r="cup", fingers_l="cup")
    def heart_pose(k=1.0, up=0.765, fwd=0.32):
        return lean(N, heart_hands(up, fwd), hips_loc=P(0.07 * k, 0.0, -0.02), hips=R(side=-8 * k, turn=4), spine=R(side=4 * k),
                    chest=R(fwd=3, side=5 * k), head=R(fwd=6, side=-18 * k, turn=6))
    offer = lean(heart_pose(-0.6, 0.75, 0.40), heel("l"), chest=R(fwd=8, side=-3), head=R(fwd=4, side=15, turn=-5))
    clip("emote_heart", 3.6, [
        Key(0.0, N, stop=True), Key(0.30, gather, "inout", stop=True),
        Key(0.56, heart_pose(1.15), "back", stop=True), Key(0.90, heart_pose(), "inout", stop=True),
        Key(1.45, offer, "inout", stop=True), Key(1.85, lean(offer, head=R(fwd=4, side=18, turn=-6)), "inout"),
        Key(2.25, offer, "inout"), Key(2.70, heart_pose(), "inout", stop=True),
        Key(3.05, lean(N, hips_loc=P(0.02, 0.0, -0.02), hand_r=rest_r, hand_l=rest_l, fingers_r=SOFT, fingers_l=SOFT), "inout"),
        Key(3.6, N, "inout", stop=True),
    ], "Heart hands: gather at the chest, pop a heart in front of the upper chest (index tips and thumbs touching) "
       "with a hip shift and a shy tilt, offer it forward on one foot, sway, back, release.")
    wide = {"foot_l": Foot(P(-0.07, 0.02, 0), R(turn=-12)), "foot_r": Foot(P(0.07, -0.01, 0), R(turn=12)),
            "knee_l": P(-0.5, 1.0, 0.45), "knee_r": P(0.5, 1.0, 0.45)}
    def heart_m(k=1.0, fwd=0.36, bounce=0.0):
        return lean(N, wide, heart_hands(0.75, fwd), hips_loc=P(0.0, 0.0, -0.035 + bounce), chest=R(fwd=4, side=2 * k),
                    head=R(fwd=3, side=-7 * k, turn=4 * k))
    clip("emote_heart_m", 3.4, [
        Key(0.0, N, stop=True), Key(0.28, lean(gather, wide), "inout", stop=True),
        Key(0.52, heart_m(1.1, 0.40), "back", stop=True), Key(0.85, heart_m(1.0, 0.44), "inout"),
        Key(1.10, heart_m(-0.6, 0.44, 0.02), "inout"), Key(1.35, heart_m(-0.6, 0.44), "inout"),
        Key(1.60, heart_m(0.8, 0.44, 0.02), "inout"), Key(1.85, heart_m(0.8, 0.44), "inout", stop=True),
        Key(2.40, heart_m(0.4, 0.38), "inout", stop=True),
        Key(2.85, lean(N, hips_loc=P(0.0, 0.0, -0.02), hand_r=rest_r, hand_l=rest_l, fingers_r=SOFT, fingers_l=SOFT), "inout"),
        Key(3.4, N, "inout", stop=True),
    ], "Masculine Heart Hands: broad stance, the heart pushed out at chest height with a grin and a wink, two little "
       "bounces side to side, release. Playful, not coy.")

    # =============================================================== CUTE (3.4 s) + masculine variant
    # Hands clasped under the chin (palms really together), shoulders up, head tilt, one heel kicked up behind;
    # swaps sides with a little bounce through the middle.
    def clasp(dz=0.0):
        return {"hand_r": Hand(W(0.016, 0.24, 0.84 + dz), D(-0.15, 0.25, 0.95), D(1, 0.05, -0.05), world=True),
                "hand_l": Hand(W(-0.016, 0.24, 0.84 + dz - 0.006), D(0.12, 0.27, 0.95), D(-1, 0.0, 0.05), world=True),
                "elbow_r": P(0.35, 0.2, 0.3), "elbow_l": P(-0.35, 0.2, 0.3), "fingers_r": CLASP, "fingers_l": CLASP}
    def cute(sd, k=1.0):
        d = lean(N, clasp(), hips_loc=P(0.06 * sd * k, 0.0, -0.02), hips=R(side=-8 * sd * k, turn=4 * sd), spine=R(side=4 * sd),
                 chest=R(fwd=3, side=6 * sd * k, turn=-3 * sd), head=R(fwd=7, side=-20 * sd * k, turn=6 * sd))
        d.update(heel("l" if sd > 0 else "r"))
        return d
    mid = lean(N, clasp(-0.01), hips_loc=P(0.0, 0.0, -0.05), chest=R(fwd=5), head=R(fwd=9))
    clip("emote_cute", 3.4, [
        Key(0.0, N, stop=True), Key(0.24, dip, "inout", stop=True), Key(0.40, mid, "out"),
        Key(0.56, cute(1, 1.15), "back", stop=True), Key(1.25, cute(1), "inout", stop=True),
        Key(1.55, mid, "inout"), Key(1.78, cute(-1, 1.1), "back", stop=True), Key(2.45, cute(-1), "inout", stop=True),
        Key(2.85, lean(N, hips_loc=P(-0.02, 0.0, -0.02), hand_r=rest_r, hand_l=rest_l, fingers_r=SOFT, fingers_l=SOFT), "inout"),
        Key(3.4, N, "inout", stop=True),
    ], "Cute pose: dip, palms clasped under the chin, big head tilt with one heel kicked up behind, a bounce through "
       "the middle to the other side, release.")
    def cute_m(sd, bounce=0.0):
        return lean(N, wide, hips_loc=P(0.02 * sd, 0.0, -0.035 + bounce), hips=R(side=-3 * sd, turn=5 * sd), spine=R(side=2 * sd),
                    chest=R(fwd=4, side=3 * sd, turn=-6 * sd), head=R(fwd=2, side=-7 * sd, turn=8 * sd),
                    hand_r=Hand(P(0.20, 0.34, 1.08), D(-0.3, 0.5, 0.8), D(0.7, 0.6, -0.1)),
                    hand_l=Hand(P(-0.20, 0.34, 1.08), D(0.3, 0.5, 0.8), D(-0.7, 0.6, -0.1)),
                    elbow_r=P(1.0, -0.2, -0.6), elbow_l=P(-1.0, -0.2, -0.6), fingers_r=FIST, fingers_l=FIST)
    clip("emote_cute_m", 3.2, [
        Key(0.0, N, stop=True), Key(0.24, lean(dip, wide), "inout", stop=True),
        Key(0.46, cute_m(1), "back", stop=True), Key(0.68, cute_m(1, 0.025), "inout"), Key(0.88, cute_m(1), "inout"),
        Key(1.25, cute_m(-1), "inout", stop=True), Key(1.47, cute_m(-1, 0.025), "inout"), Key(1.67, cute_m(-1), "inout"),
        Key(2.05, cute_m(0.3), "inout", stop=True),
        Key(2.6, lean(N, hips_loc=P(0.0, 0.0, -0.02), hand_r=rest_r, hand_l=rest_l, fingers_r=SOFT, fingers_l=SOFT), "inout"),
        Key(3.2, N, "inout", stop=True),
    ], "Masculine Cute pose: broad stance, 'yay' fists at the chest, shoulder bounces side to side, big grin.")

    # =============================================================== COOL / SERIOUS (3.6 s)
    # Weight sinks onto one hip, the arms fold (the right forearm slides over the left, hands tuck at the opposite
    # elbows), chin lifts; a slow "sup" nod with the head leading the chest, a sideways look, release.
    fold = lean(N, hips_loc=P(0.05, -0.01, -0.012), hips=R(side=-5, turn=8), spine=R(fwd=-2, side=2), chest=R(fwd=-5, side=3, turn=-6),
                head=R(fwd=-8, side=-4, turn=-10),
                hand_r=Hand(P(0.06, 0.26, 0.93), D(-0.9, 0.1, 0.2), D(0, 1, 0.3)), hand_l=Hand(P(-0.06, 0.30, 0.99), D(0.9, 0.1, 0.25), D(0, 1, 0.4)),
                elbow_r=P(1.0, 0.1, -0.5), elbow_l=P(-1.0, 0.1, -0.5), fingers_r="flat", fingers_l="relaxed",
                foot_l=Foot(P(-0.05, 0.05, 0), R(turn=-16)))
    cross = lean(N, hips_loc=P(0.02, 0.0, -0.035), chest=R(fwd=4, turn=4), head=R(fwd=6),
                 hand_r=Hand(P(0.12, 0.22, 0.82), D(-0.6, 0.3, 0.3), D(0, 1, 0.2)), hand_l=Hand(P(-0.12, 0.24, 0.86), D(0.6, 0.3, 0.3), D(0, 1, 0.2)))
    clip("emote_cool", 3.6, [
        Key(0.0, N, stop=True), Key(0.30, cross, "inout"), Key(0.58, fold, "back", stop=True),
        Key(1.15, lean(fold, head=R(fwd=-10, side=-4, turn=-10)), "inout", stop=True),
        Key(1.35, lean(fold, head=R(fwd=5, side=-3, turn=-8), hips_loc=P(0.05, -0.01, -0.02)), "in"),
        Key(1.62, fold, "out", stop=True),
        Key(2.30, lean(fold, head=R(fwd=-6, side=-2, turn=10), chest=R(fwd=-4, side=3, turn=-3)), "inout", stop=True),
        Key(2.85, fold, "inout", stop=True),
        Key(3.6, N, "inout", stop=True),
    ], "Cool / serious: weight onto one hip, arms fold, chin up; a slow 'sup' nod led by the head, a look aside, release.")

    # =============================================================== CHEER (2.3 s)
    toes = {"foot_l": Foot(P(0, 0, 0.05), R(fwd=-26)), "foot_r": Foot(P(0, 0, 0.05), R(fwd=-26))}
    crouch = lean(N, hips_loc=P(0.0, -0.02, -0.085), hips=R(fwd=6), spine=R(fwd=6), chest=R(fwd=10), head=R(fwd=8),
                  hand_r=Hand(P(0.20, 0.22, 0.70), D(-0.2, 0.4, -0.8), D(0.6, -0.3, 0.3)),
                  hand_l=Hand(P(-0.20, 0.22, 0.70), D(0.2, 0.4, -0.8), D(-0.6, -0.3, 0.3)),
                  fingers_r=FIST, fingers_l=FIST, knee_l=P(-0.3, 1.0, 0.4), knee_r=P(0.3, 1.0, 0.4))
    pass_ = lean(N, toes, hips_loc=P(0.0, 0.0, -0.02), chest=R(fwd=-4), head=R(fwd=-6),
                 hand_r=Hand(P(0.30, 0.20, 1.22), D(0.1, 0.3, 0.95), D(0.9, -0.3, 0)), hand_l=Hand(P(-0.30, 0.20, 1.22), D(-0.1, 0.3, 0.95), D(-0.9, -0.3, 0)),
                 fingers_r=FIST, fingers_l=FIST)
    up = lean(N, toes, hips_loc=P(0.0, 0.0, 0.035), hips=R(fwd=-3), spine=R(fwd=-5), chest=R(fwd=-12), head=R(fwd=-18),
              hand_r=Hand(P(0.33, 0.06, 1.64), D(0.15, 0.05, 1), D(0.9, -0.3, 0)), hand_l=Hand(P(-0.33, 0.06, 1.64), D(-0.15, 0.05, 1), D(-0.9, -0.3, 0)),
              elbow_r=P(1, -0.3, 0.6), elbow_l=P(-1, -0.3, 0.6), fingers_r=FIST, fingers_l=FIST)
    pump = lean(up, hips_loc=P(0.0, 0.0, 0.0), foot_l=Foot(), foot_r=Foot(), chest=R(fwd=-5), head=R(fwd=-9),
                hand_r=Hand(P(0.37, 0.10, 1.50), D(0.2, 0.1, 1), D(0.9, -0.3, 0)), hand_l=Hand(P(-0.37, 0.10, 1.50), D(-0.2, 0.1, 1), D(-0.9, -0.3, 0)))
    clip("emote_cheer", 2.4, [
        Key(0.0, N, stop=True), Key(0.26, crouch, "inout", stop=True), Key(0.38, pass_, "out"),
        Key(0.50, up, "back", stop=True), Key(0.76, pump, "inout"), Key(0.98, up, "out"), Key(1.20, pump, "inout"),
        Key(1.42, lean(up, hips_loc=P(0.0, 0.0, 0.03)), "out", stop=True),
        Key(1.80, lean(N, hips_loc=P(0.0, 0.0, -0.03), hand_r=rest_r, hand_l=rest_l, fingers_r=SOFT, fingers_l=SOFT), "inout"),
        Key(2.4, N, "inout", stop=True),
    ], "Cheer: crouch with fists low, the fists swing up past the face as the heels lift (toes stay down), arms fully "
       "up with the head back, two pumps, settle.")

    # =============================================================== BOW (2.7 s)
    heart_hand = Hand(P(0.07, 0.24, 1.02), D(-0.9, 0.2, 0.2), D(0, 1, 0.1))
    tuck_l = Hand(P(-0.22, -0.10, 0.70), D(0.5, -0.3, -0.6), D(-0.3, -1, 0))
    prep = lean(N, hips_loc=P(-0.01, 0.0, 0.01), chest=R(fwd=-3), head=R(fwd=-4), hand_r=heart_hand, elbow_r=P(0.9, -0.3, 0.2),
                hand_l=tuck_l, elbow_l=P(-0.8, -0.6, 0.6), fingers_r="flat", fingers_l="relaxed", foot_r=Foot(P(0.0, -0.06, 0.0), R(turn=12)))
    bowed = lean(prep, hips_loc=P(-0.01, -0.045, -0.02), hips=R(fwd=13), spine=R(fwd=8), chest=R(fwd=6), head=R(fwd=3),
                 hand_r=Hand(P(0.07, 0.40, 0.92), D(-0.9, 0.2, -0.1), D(0, 0.7, 0.7)))
    clip("emote_bow", 2.8, [
        Key(0.0, N, stop=True), Key(0.32, prep, "inout", stop=True),
        Key(0.62, lean(bowed, hips=R(fwd=6), spine=R(fwd=4), head=R(fwd=6)), "in"),          # breakdown: head leads down
        Key(0.88, bowed, "out", stop=True), Key(1.40, lean(bowed, head=R(fwd=5)), "inout", stop=True),
        Key(1.70, lean(prep, hips=R(fwd=6), head=R(fwd=0)), "in"),
        Key(1.95, lean(prep, chest=R(fwd=-5), head=R(fwd=-6, side=6)), "back", stop=True),
        Key(2.8, N, "inout", stop=True),
    ], "Bow (~30 degrees): rise a touch, hand to the heart, the head leads the bow down from the hips, a held beat, the "
       "body comes up first and the head follows, a little lean back with a tilt and a smile, release.")

    # =============================================================== DANCE (loop, 2 bars)
    beat = 0.42
    def step(i):
        sd = 1 if i % 2 == 0 else -1
        d = lean(N, hips_loc=P(0.06 * sd, 0.0, -0.07), hips=R(side=-7 * sd, turn=9 * sd), spine=R(side=4 * sd),
                 chest=R(fwd=4, side=8 * sd, turn=-7 * sd), head=R(fwd=4, side=-10 * sd, turn=6 * sd),
                 foot_l=Foot(P(-0.04, 0.03, 0.05 if sd < 0 else 0.0), R(fwd=-25 if sd < 0 else 0)),
                 foot_r=Foot(P(0.04, 0.03, 0.05 if sd > 0 else 0.0), R(fwd=-25 if sd > 0 else 0)))
        arm = i % 4
        if arm == 0:
            d.update(hand_r=Hand(P(0.40, 0.10, 1.52), D(0.3, 0, 1), D(1, -0.3, 0)), hand_l=HIP_L, elbow_r=P(1, 0, 0.8), fingers_r=FIST, fingers_l=SOFT)
        elif arm == 1:
            d.update(hand_r=Hand(P(0.30, 0.30, 0.94), D(0.3, 0.6, 0.3), D(0.4, -0.4, 0.8)), hand_l=Hand(P(-0.30, 0.30, 0.94), D(-0.3, 0.6, 0.3), D(-0.4, -0.4, 0.8)),
                     fingers_r=OPEN, fingers_l=OPEN)
        elif arm == 2:
            d.update(hand_l=Hand(P(-0.40, 0.10, 1.52), D(-0.3, 0, 1), D(-1, -0.3, 0)), hand_r=HIP_R, elbow_l=P(-1, 0, 0.8), fingers_l=FIST, fingers_r=SOFT)
        else:
            d.update(hand_r=Hand(P(0.50, 0.24, 1.06), D(0.6, 0.2, 0.6), D(0, -1, 0)), hand_l=Hand(P(-0.50, 0.24, 1.06), D(-0.6, 0.2, 0.6), D(0, -1, 0)),
                     elbow_r=P(1, -0.3, 0.6), elbow_l=P(-1, -0.3, 0.6), fingers_r=OPEN, fingers_l=OPEN)
        return d
    def lift(i):
        sd = 1 if i % 2 == 0 else -1
        return lean(step(i), hips_loc=P(0.02 * sd, 0.0, 0.0), chest=R(fwd=-2, side=4 * sd), head=R(fwd=-4, side=-4 * sd))
    keys = []
    for i in range(4):
        keys.append(Key(i * beat, step(i), "in", stop=True))           # down on the beat (gravity: accelerate in)
        keys.append(Key(i * beat + beat * 0.45, lift(i), "out"))       # spring up (decelerate)
    clip("emote_dance", beat * 4, keys, "Loop: a bouncy 4-count dance - down on the beat, spring up between, hips swing "
         "and the chest counters, fist pump, jazz hands, other fist, spirit fingers.", loop=True, events={"beat": 0.0})

    # =============================================================== SLEEPY YAWN (3.6 s)
    # The yawn builds: a slow inhale (chest rises, head back, the mouth opens - face keys), arms stretch up and out
    # with a rise onto the toes and a shiver at the top, then everything sags, one hand pats the yawn closed at the
    # mouth, an eye rub, a droopy settle.
    stretch = lean(N, hips_loc=P(0, -0.02, 0.02), hips=R(fwd=-4), spine=R(fwd=-6), chest=R(fwd=-12, side=3), head=R(fwd=-22, side=6),
                   foot_l=Foot(P(0, 0, 0.04), R(fwd=-18)), foot_r=Foot(P(0, 0, 0.04), R(fwd=-18)),
                   hand_r=Hand(P(0.48, -0.04, 1.55), D(0.4, -0.1, 1), D(0.3, -1, 0)), hand_l=Hand(P(-0.48, -0.04, 1.55), D(-0.4, -0.1, 1), D(-0.3, -1, 0)),
                   elbow_r=P(1, -0.2, 1.0), elbow_l=P(-1, -0.2, 1.0), fingers_r=OPEN, fingers_l=OPEN)
    shiver = lean(stretch, chest=R(fwd=-13, side=-2), head=R(fwd=-24, side=-3), hips_loc=P(0, -0.02, 0.024))
    rise = lean(N, hips_loc=P(0, -0.01, 0.0), chest=R(fwd=-6), head=R(fwd=-10),
                hand_r=Hand(P(0.40, 0.10, 1.20), D(0.3, 0.1, 1), D(0.6, -0.8, 0)), hand_l=Hand(P(-0.40, 0.10, 1.20), D(-0.3, 0.1, 1), D(-0.6, -0.8, 0)),
                fingers_r=SOFT, fingers_l=SOFT)
    sag = lean(N, hips_loc=P(0, 0, -0.05), chest=R(fwd=8), spine=R(fwd=3), head=R(fwd=12, side=-8),
               hand_r=Hand(P(0.10, 0.40, 1.42), D(-0.6, 0.2, 0.8), D(0.3, 0.95, 0.0), face=True), elbow_r=P(0.8, -0.2, -0.8),
               hand_l=Hand(P(-0.34, 0.06, 0.62), D(-0.1, 0.1, -1), D(-1, 0, 0)), fingers_r=FLAT, fingers_l=SOFT)
    pat = lean(sag, hand_r=Hand(P(0.10, 0.42, 1.40), D(-0.6, 0.2, 0.8), D(0.3, 0.95, 0.0), face=True))
    rub = lean(sag, hand_r=Hand(P(0.12, 0.38, 1.52), D(-0.5, 0.2, 0.8), D(0.4, -0.9, 0), face=True), fingers_r=SOFT, head=R(fwd=10, side=-10))
    rub2 = lean(rub, hand_r=Hand(P(0.09, 0.38, 1.54), D(-0.5, 0.2, 0.8), D(0.4, -0.9, 0), face=True))
    clip("emote_yawn", 3.6, [
        Key(0.0, N, stop=True), Key(0.35, lean(N, hips_loc=P(0, 0, -0.04), chest=R(fwd=6), head=R(fwd=8)), "inout", stop=True),
        Key(0.70, rise, "inout"), Key(1.05, stretch, "out", stop=True), Key(1.25, shiver, "inout"), Key(1.42, stretch, "inout"),
        Key(1.60, shiver, "inout", stop=True),
        Key(2.05, sag, "in", stop=True), Key(2.20, pat, "inout"), Key(2.34, sag, "inout"),
        Key(2.62, rub, "inout"), Key(2.78, rub2, "inout"), Key(2.94, rub, "inout"),
        Key(3.6, N, "inout", stop=True),
    ], "Sleepy yawn: a slow inhale with the mouth opening, a big stretch up onto the toes with a shiver at the top, "
       "everything sags, a hand pats the yawn closed, an eye rub, a droopy settle.")
    return out
