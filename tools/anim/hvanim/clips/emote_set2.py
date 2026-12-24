"""Batch 2 of the P69 emote overhaul (same standard as emote_starters.py): peace, heart hands, cute, cool, cheer, bow,
dance, sleepy yawn, plus the playful masculine Cute / Heart Hands variants ("_m", AD round 81).

Loaded after emote_starters, so these replace the earlier versions in emote_wheel.py / emotes.py.
Same rules: anticipation -> breakdown on an arc -> overshoot -> settle -> moving hold -> release with follow-through;
overlap via per-channel delays; real finger shapes; contacts placed in the baking rig's own space and measured with
tools/emotes/emote_contacts.py (heart: index and thumb tips meet; cute: palms meet; feet never slide).
"""
import math
from ..engine import Clip, Key, P, D, R, Hand, Foot, phalanges
from ..poses import merge
from .emote_wheel import idle_stand
from .emote_starters import DELAY, SOFT, FIST, FLAT

PEACE = (0.82, 0.0, 0.0, 0.95, 0.95, 0.6)
HEART = (0.32, 0.55, 0.62, 0.66, 0.7, 0.0)
CLASP = (0.45, 0.6, 0.65, 0.7, 0.75, 0.0)
OPEN = (0.05, 0.0, 0.03, 0.05, 0.08, 0.7)
HEART_SHAPE = phalanges((24.3, 21.1, 9.3), (48.9, 58.5, 37.3), (48.9, 58.5, 37.3), (48.9, 58.5, 37.3), (48.9, 58.5, 37.3), -0.30, -115.2)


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

    # =============================================================== PEACE SIGN (3.0 s) - owner P85 + anime-style feel
    # PALM FACES FORWARD (the inside of the V toward whoever is in front of her, back of the hand toward her own face):
    # the other way round is an offensive gesture in the UK. tools/emotes/emote_contacts.py --palm_at and
    # tests/emote_test.gd check the palm normal stays within 45 degrees of her forward direction through the hold.
    # Anime-style timing: a quick crouch, a SNAP up with a little heel-pop into a strong pose that HOLDS (moving hold),
    # one quick V wiggle, a fast settle; the hair and sleeve overlap on the settle.
    def V(fx=0.0, up=1.26):
        # fingers up, palm forward: back of the hand points backward (toward her face)
        return Hand(P(0.31 + fx, 0.33, up), D(0.12, 0.08, 1), D(-0.1, -1, 0.0))
    def peace_pose(tilt=1.0, k=1.0, hand=None, pop=0.0):
        d = lean(N, hips_loc=P(-0.08 * k, 0.0, -0.02 + pop), hips=R(side=9 * k, turn=-6), spine=R(side=-5 * k), chest=R(fwd=-2, side=-7 * k, turn=6),
                 head=R(fwd=4, side=17 * tilt, turn=-7), hand_r=hand or V(), elbow_r=P(1.0, -0.3, -0.2), fingers_r=PEACE,
                 hand_l=HIP_L, fingers_l=SOFT, foot_r=Foot(P(0.03, 0.07, 0.03), R(fwd=-24, turn=14)))
        if pop > 0:
            d["foot_l"] = Foot(P(0.015, 0.02, 0.03), R(fwd=-18, turn=-7))
        return d
    crouch = lean(dip, hips_loc=P(-0.03, 0.0, -0.07), chest=R(fwd=8), head=R(fwd=9),
                  hand_r=Hand(P(0.26, 0.20, 0.90), D(0.2, 0.4, 0.8), D(-0.1, -1, 0.1)), fingers_r=SOFT)
    clip("emote_peace", 3.0, [
        Key(0.0, N, stop=True), Key(0.22, crouch, "inout", stop=True),
        Key(0.34, peace_pose(1.25, 1.2, V(0.02, 1.30), 0.03), "out3", stop=True),           # snap + heel-pop
        Key(0.46, peace_pose(1.1, 1.05), "in", stop=True),                                   # land into the pose
        Key(1.10, peace_pose(1.15, 1.05, V(0.0, 1.27)), "inout", stop=True),                 # moving hold
        Key(1.22, peace_pose(1.3, 1.1, V(0.03, 1.29)), "out3"), Key(1.34, peace_pose(1.0), "in"),   # quick V wiggle
        Key(2.15, peace_pose(1.05, 1.0, V(0.0, 1.27)), "inout", stop=True),                  # hold
        Key(2.42, lean(N, hips_loc=P(-0.04, 0.0, -0.03), hand_r=Hand(P(0.33, 0.14, 0.86), D(0.2, 0.2, -0.95), D(1, 0, 0)), fingers_r=SOFT), "out3"),
        Key(3.0, N, "inout", stop=True),
    ], "Peace sign (palm forward): quick crouch, snap up with a heel-pop into a V beside the eye, hip out, big head "
       "tilt, wink and a big smile; a held pose with one quick V wiggle, fast settle.")

    # =============================================================== HEART HANDS (3.6 s) + masculine variant - AD round 85
    # Distinct silhouette: the hands rise to FACE height and frame the face with a finger heart held beside the cheek
    # (elbows up and out), the head leans into it; then the heart lifts above the head on a heel pop, comes back down
    # beside the face, release. Index tips touch (rig-space targets).
    # Owner P86 (reference: two curved hands): fingers of each hand held together and bent (every phalanx posed),
    # index/middle knuckles meet at the top centre as the two lobes, thumbs point down and touch as the point, an open
    # heart-shaped gap in the middle, palms toward her, the heart facing the viewer. Hand frames fitted on the rig by
    # /tmp-free search (tools/emotes/emote_contacts.py --heart_at): index tips 0.7 cm, thumb tips 0.0 cm, gap 10 cm.
    def heart_hands(up, fwd, dx=0.0, eu=0.3, pinch=0.0):
        return {"hand_r": Hand(W(0.0282 - pinch + dx, fwd, up), D(-0.247, 0.102, 1.000), D(1.084, -0.717, 0.039), world=True),
                "hand_l": Hand(W(-0.0282 + pinch + dx, fwd, up), D(0.247, 0.102, 1.000), D(-1.084, -0.717, 0.039), world=True),
                "elbow_r": P(1.0, -0.2, eu), "elbow_l": P(-1.0, -0.2, eu), "fingers_r": HEART_SHAPE, "fingers_l": HEART_SHAPE}
    # AD r98 polish: the held heart sits at UPPER-chest height (centre ~0.81 of head height, just under the collar, so
    # the whole face stays clear above it in the close-up; 0.87 put it in front of her mouth), ~5 cm further out (arms near full reach, chest leaning 4 deg into it), SQUARE to the camera (no roll: hips,
    # spine and chest square, both hands mirrored; the heart's plane tipped back only ~5 deg so it also faces the higher
    # gameplay camera). Same approved r96 hand shape (HEART_SHAPE) and nearly the same hand frames, tipped back ~19 deg
    # and re-fitted for the new spot (Blender, slim, fingertips measured exactly as tests/emote_test.gd does): index
    # tips 0.6 cm, thumb tips 0.6 cm, gap 9.8 cm, roll 0.0, pitch -4.5 deg, centre 0.807 of head height, 0.47 m out.
    def heart_front(up, fwd):
        return {"hand_r": Hand(W(0.0248, fwd, up), D(-0.263, -0.228, 0.975), D(1.083, -0.696, -0.181), world=True),
                "hand_l": Hand(W(-0.0248, fwd, up), D(0.263, -0.228, 0.975), D(-1.083, -0.696, -0.181), world=True),
                "elbow_r": P(1.0, -0.2, 0.3), "elbow_l": P(-1.0, -0.2, 0.3), "fingers_r": HEART_SHAPE, "fingers_l": HEART_SHAPE}
    SQUARE = {"hips_loc": P(0.0, 0.0, -0.012), "hips": R(), "spine": R(fwd=4), "chest": R(fwd=4)}
    FACE_UP, FACE_FWD = 0.82, 0.50
    gather = lean(N, hips_loc=P(-0.02, 0.0, -0.045), chest=R(fwd=8), head=R(fwd=10, side=-4),
                  hand_r=Hand(P(0.16, 0.24, 0.96), D(-0.4, 0.3, 0.8), D(0.3, 1, 0)), hand_l=Hand(P(-0.10, 0.24, 0.96), D(0.4, 0.3, 0.8), D(-0.3, 1, 0)),
                  fingers_r="cup", fingers_l="cup")
    def frame(k=1.0, bob=0.0, up=None, fwd=None):
        # body square so the heart is not rolled; the personality is in the head tilt (and the wink / ^^ face keys)
        return lean(N, SQUARE, heart_front((up or FACE_UP) + bob, fwd or FACE_FWD), head=R(fwd=-3, side=11 * k, turn=0))
    heelpop = {"foot_l": Foot(P(0, 0, 0.035), R(fwd=-20)), "foot_r": Foot(P(0, 0, 0.035), R(fwd=-20))}
    # raised: the same heart lifted to forehead height and pushed out toward the viewer (reads at 7 m)
    over = lean(N, heart_hands(0.95, 0.42, 0.0, 0.3), heelpop, hips_loc=P(0.0, 0.0, 0.02), chest=R(fwd=-6), head=R(fwd=-2, side=-8))
    clip("emote_heart", 3.4, [
        # anime-style: quick gather, SNAP into the heart with a heel-pop, a strong held pose (moving hold, wink, ^^ eyes),
        # a quick dip, snap the heart up and out, hold, fast settle
        Key(0.0, N, stop=True), Key(0.24, gather, "inout", stop=True),
        Key(0.36, lean(frame(1.2, 0.02), heelpop), "out3", stop=True), Key(0.48, frame(1.1), "in", stop=True),
        Key(1.08, frame(1.1), "linear", stop=True),                                          # AD r94: dead-still 0.6 s hold
        Key(1.45, frame(1.05), "inout", stop=True),
        Key(1.60, lean(gather, hips_loc=P(0.0, 0.0, -0.06)), "inout"),                          # dip before the lift
        Key(1.74, over, "out3", stop=True), Key(1.86, lean(over, hips_loc=P(0.0, 0.0, 0.0), foot_l=Foot(), foot_r=Foot()), "in", stop=True),
        Key(2.55, lean(over, hips_loc=P(0.0, 0.0, 0.005), foot_l=Foot(), foot_r=Foot(), head=R(fwd=-2, side=8)), "inout", stop=True),
        Key(2.80, lean(N, hips_loc=P(-0.02, 0.0, -0.03), hand_r=rest_r, hand_l=rest_l, fingers_r=SOFT, fingers_l=SOFT), "out3"),
        Key(3.4, N, "inout", stop=True),
    ], "Heart hands (owner P86): curved hands, fingertips meeting as the two lobes, thumbs touching as the point, an open "
       "heart in the middle. Snaps up in front of the chin with a heel-pop, hip out, wink; dips, then lifts the heart to "
       "forehead height toward you, fast settle.")
    wide = {"foot_l": Foot(P(-0.07, 0.02, 0), R(turn=-12)), "foot_r": Foot(P(0.07, -0.01, 0), R(turn=12)),
            "knee_l": P(-0.5, 1.0, 0.45), "knee_r": P(0.5, 1.0, 0.45)}
    # masculine: playful, not coy - the same finger heart (P86) pushed out at forehead height from a broad stance, grin
    # heart_m only ever plays on masculine bodies, which use the slim library on broader shoulders: the hands are
    # pinched in so the fingertips meet on the masculine body (tools/emotes cross-check), not on slim
    # AD r102: the fingertips must TOUCH on the masculine body (was a ~1.4 cm cleft between the lobes): pinch fitted by
    # baking on slim and applying the bake to slim_m exactly as the game does (index tips 0.4 cm, thumbs 0.1 cm); held
    # 4 cm closer to the chest so the elbows soften (~115 deg inside the elbow, was ~134 = nearly locked)
    MASC_PINCH = 0.0223
    def heart_m(k=0.0, bounce=0.0, up=0.79):
        # AD r94: chest height, pushed out, elbows low, so the forearms never cross the face
        return lean(N, wide, heart_hands(up, 0.41, 0.0, 0.3, MASC_PINCH), hips_loc=P(0.02 * k, 0.0, -0.035 + bounce), hips=R(side=-3 * k),
                    chest=R(fwd=-3, side=3 * k), head=R(fwd=0, side=-5 * k))
    clip("emote_heart_m", 3.2, [
        Key(0.0, N, stop=True), Key(0.24, lean(dip, wide, hips_loc=P(0.0, 0.0, -0.07)), "inout", stop=True),
        Key(0.38, heart_m(0, 0.03, 0.82), "out3", stop=True), Key(0.50, heart_m(0, -0.01), "in", stop=True),
        Key(1.10, heart_m(0, -0.01), "linear", stop=True),                                   # still 0.6 s hold
        Key(1.40, heart_m(1.0, 0.0), "inout"), Key(1.70, heart_m(-1.0, 0.02), "inout"),
        Key(2.10, heart_m(0.0, 0.01), "inout", stop=True),
        Key(2.45, lean(N, hips_loc=P(0.0, 0.0, -0.03), hand_r=rest_r, hand_l=rest_l, fingers_r=SOFT, fingers_l=SOFT), "out3"),
        Key(3.2, N, "inout", stop=True),
    ], "Masculine Heart Hands: broad stance, snaps a finger heart (P86 shape) up to forehead height toward you with a grin "
       "and a wink, sways side to side, fast settle. Playful, not coy.")

    # =============================================================== CUTE (3.4 s) + masculine variant - AD round 85
    # Distinct silhouette: a little HOP, landing on one leg with the other heel kicked up behind, a big side lean,
    # one fist tucked under the cheek and the other arm flung out for balance; a second hop to the other side.
    def cute(sd, k=1.0):
        out_h = Hand(P(0.48 * sd, 0.16, 1.00), D(0.8 * sd, 0.1, 0.55), D(0.2 * sd, 1, 0.1))
        cheek = Hand(P(-0.12 * sd, 0.36, 1.30), D(0.3 * sd, 0.3, 0.9), D(-0.6 * sd, 0.8, 0.0), face=True)
        d = lean(N, hips_loc=P(-0.07 * sd * k, 0.0, -0.03), hips=R(side=10 * sd * k, turn=-4 * sd), spine=R(side=6 * sd * k),
                 chest=R(fwd=2, side=8 * sd * k, turn=4 * sd), head=R(fwd=6, side=-14 * sd * k, turn=-6 * sd),
                 elbow_r=P(1.0, -0.1, 0.0) if sd > 0 else P(0.6, 0.2, -0.8), elbow_l=P(-1.0, -0.1, 0.0) if sd < 0 else P(-0.6, 0.2, -0.8))
        d["hand_r" if sd > 0 else "hand_l"] = out_h
        d["hand_l" if sd > 0 else "hand_r"] = cheek
        d["fingers_r" if sd > 0 else "fingers_l"] = OPEN
        d["fingers_l" if sd > 0 else "fingers_r"] = FIST
        d.update(heel("l" if sd > 0 else "r", up=0.20, back=-0.18, rot=-75))
        return d
    def hop(sd):
        return lean(N, {"foot_l": Foot(P(0, 0, 0.07), R(fwd=-15)), "foot_r": Foot(P(0, 0, 0.07), R(fwd=-15))},
                    hips_loc=P(-0.03 * sd, 0.0, 0.06), chest=R(fwd=-4, side=4 * sd), head=R(fwd=-6),
                    hand_r=Hand(P(0.30, 0.16, 0.94), D(0.2, 0.3, 0.9), D(0.9, -0.3, 0)), hand_l=Hand(P(-0.30, 0.16, 0.94), D(-0.2, 0.3, 0.9), D(-0.9, -0.3, 0)),
                    fingers_r=SOFT, fingers_l=SOFT)
    land = lambda sd: lean(cute(sd), hips_loc=P(-0.07 * sd, 0.0, -0.06))                          # squash on landing
    clip("emote_cute", 3.4, [
        Key(0.0, N, stop=True), Key(0.26, lean(dip, hips_loc=P(-0.02, 0.0, -0.06)), "inout", stop=True),
        Key(0.42, hop(1), "out"), Key(0.56, land(1), "in", stop=True), Key(0.74, cute(1, 1.1), "out", stop=True),
        Key(1.30, cute(1), "inout", stop=True),
        Key(1.48, lean(dip, hips_loc=P(0.0, 0.0, -0.06)), "inout"), Key(1.62, hop(-1), "out"), Key(1.76, land(-1), "in", stop=True),
        Key(1.94, cute(-1, 1.1), "out", stop=True), Key(2.50, cute(-1), "inout", stop=True),
        Key(2.88, lean(N, hips_loc=P(-0.02, 0.0, -0.025), hand_r=rest_r, hand_l=rest_l, fingers_r=SOFT, fingers_l=SOFT), "inout"),
        Key(3.4, N, "inout", stop=True),
    ], "Cute pose: dip, a little hop, lands on one leg with the other heel kicked up, big side lean, a fist under the "
       "cheek and the other arm flung out; a second hop to the other side, release.")
    def yay(sd, bounce=0.0):
        return lean(N, wide, hips_loc=P(0.03 * sd, 0.0, -0.04 + bounce), hips=R(side=-4 * sd, turn=5 * sd), spine=R(side=3 * sd),
                    chest=R(fwd=-4, side=5 * sd, turn=-6 * sd), head=R(fwd=-4, side=-6 * sd, turn=8 * sd),
                    hand_r=Hand(P(0.52, 0.12, 1.42), D(0.4, 0.1, 0.9), D(0.9, -0.3, 0)),
                    hand_l=Hand(P(-0.52, 0.12, 1.42), D(-0.4, 0.1, 0.9), D(-0.9, -0.3, 0)),
                    elbow_r=P(1.0, -0.3, -0.3), elbow_l=P(-1.0, -0.3, -0.3), fingers_r=FIST, fingers_l=FIST)
    clip("emote_cute_m", 3.2, [
        Key(0.0, N, stop=True), Key(0.26, lean(dip, wide, hips_loc=P(0.0, 0.0, -0.07)), "inout", stop=True),
        Key(0.42, lean(hop(1), foot_l=Foot(P(-0.07, 0.02, 0.07), R(fwd=-15)), foot_r=Foot(P(0.07, -0.01, 0.07), R(fwd=-15))), "out"), Key(0.56, yay(1, -0.02), "in", stop=True), Key(0.74, yay(1), "out"),
        Key(1.00, yay(1, 0.02), "inout"), Key(1.22, yay(-1), "inout"), Key(1.44, yay(-1, 0.02), "inout"), Key(1.66, yay(1), "inout"),
        Key(2.05, yay(0.3), "inout", stop=True),
        Key(2.6, lean(N, hips_loc=P(0.0, 0.0, -0.025), hand_r=rest_r, hand_l=rest_l, fingers_r=SOFT, fingers_l=SOFT), "inout"),
        Key(3.2, N, "inout", stop=True),
    ], "Masculine Cute: a hop into a broad 'yay!' - both fists thrown up and out at head height, shoulder bounces side "
       "to side with a big grin, release.")

    # =============================================================== COOL (3.4 s) - AD round 85: finger guns
    # Distinct silhouette: lean back onto the back leg with the hips pushed forward, both hands shoot out as finger guns
    # (right arm long, left short, thumbs up), two "click" recoils with a head nod and a wink, then a chin-up nod
    # and the guns holster back to the hips.
    GUN = (0.0, 0.0, 0.95, 0.95, 0.95, 0.0)
    def guns(rec=0.0, k=1.0):
        return lean(N, hips_loc=P(0.04, 0.03, -0.03), hips=R(fwd=-3, side=-4, turn=-10), spine=R(fwd=-4), chest=R(fwd=-7, side=3, turn=-12),
                    head=R(fwd=-6 + rec * 30, side=-6, turn=6),
                    hand_r=Hand(P(0.22, 0.50 * k, 1.12 + rec), D(-0.15, 1, 0.08 + rec * 6), D(1, 0.05, 0.0)),
                    hand_l=Hand(P(-0.10, 0.40 * k, 1.04 + rec * 0.6), D(0.1, 1, 0.06 + rec * 4), D(-1, 0.05, 0.0)),
                    elbow_r=P(1.0, -0.5, -0.4), elbow_l=P(-1.0, -0.6, -0.4), fingers_r=GUN, fingers_l=GUN,
                    foot_r=Foot(P(0.02, 0.10, 0.0), R(turn=10)), knee_r=P(0.3, 1.0, 0.4), knee_l=P(-0.3, 1.0, 0.5))
    draw = lean(N, hips_loc=P(0.0, -0.02, -0.05), chest=R(fwd=4, turn=8), head=R(fwd=6),
                hand_r=Hand(P(0.30, 0.04, 0.78), D(-0.1, 0.6, -0.6), D(1, 0, 0)), hand_l=Hand(P(-0.30, 0.04, 0.78), D(0.1, 0.6, -0.6), D(-1, 0, 0)),
                fingers_r=GUN, fingers_l=GUN)
    clip("emote_cool", 3.4, [
        Key(0.0, N, stop=True), Key(0.28, draw, "inout", stop=True),
        Key(0.46, guns(0.0, 1.08), "back", stop=True), Key(0.70, guns(), "inout", stop=True),
        Key(0.80, guns(0.05), "out"), Key(0.96, guns(), "inout", stop=True),
        Key(1.14, guns(0.05), "out"), Key(1.30, guns(), "inout", stop=True),
        Key(1.80, lean(guns(), head=R(fwd=-12, side=-4, turn=4)), "inout", stop=True),          # chin up
        Key(2.05, lean(guns(), head=R(fwd=4, side=-5, turn=4)), "in"), Key(2.30, guns(), "out", stop=True),   # 'sup' nod
        Key(2.75, lean(draw, hand_r=HIP_R, hand_l=HIP_L, fingers_r=SOFT, fingers_l=SOFT), "inout"),           # holster
        Key(3.4, N, "inout", stop=True),
    ], "Cool: lean back onto the back leg, both hands shoot out as finger guns (thumbs up), two click recoils with a "
       "nod and a wink, chin up, a 'sup' nod, holster to the hips, release.")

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
    bowed = lean(prep, hips_loc=P(-0.01, -0.06, -0.03), hips=R(fwd=17), spine=R(fwd=10), chest=R(fwd=7), head=R(fwd=-10),   # AD r89: face stays visible
                 hand_r=Hand(P(0.07, 0.40, 0.92), D(-0.9, 0.2, -0.1), D(0, 0.7, 0.7)))
    clip("emote_bow", 2.8, [
        Key(0.0, N, stop=True), Key(0.32, prep, "inout", stop=True),
        Key(0.62, lean(bowed, hips=R(fwd=6), spine=R(fwd=4), head=R(fwd=6)), "in"),          # breakdown: head leads down
        Key(0.88, bowed, "out", stop=True), Key(1.40, lean(bowed, head=R(fwd=-6)), "inout", stop=True),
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
                 # AD round 85: a side step-touch (the step foot goes out sideways, the other taps in beside it), not a march
                 foot_r=Foot(P(0.10, 0.0, 0.0), R(turn=10)) if sd > 0 else Foot(P(-0.08, 0.02, 0.02), R(fwd=-20, turn=-6)),
                 foot_l=Foot(P(-0.10, 0.0, 0.0), R(turn=-10)) if sd < 0 else Foot(P(0.08, 0.02, 0.02), R(fwd=-20, turn=6)),
                 knee_l=P(-0.3, 1.0, 0.45), knee_r=P(0.3, 1.0, 0.45))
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
        d = lean(step(i), hips_loc=P(0.02 * sd, 0.0, -0.01), chest=R(fwd=-2, side=4 * sd), head=R(fwd=-4, side=-4 * sd))
        tap = "foot_l" if sd > 0 else "foot_r"                       # the tapping foot lifts: it steps out on the next beat
        d[tap] = Foot(P(0.0, 0.02, 0.05), R(fwd=-12))
        return d
    def clapstep(i):
        # AD r89 second phrase: a wide side step with a clap in front of the face on the down-beat
        sd = 1 if i % 2 == 0 else -1
        d = lean(step(i), hips_loc=P(0.09 * sd, 0.0, -0.08), chest=R(fwd=6, side=-6 * sd, turn=5 * sd), head=R(fwd=2, side=8 * sd),
                 hand_r=Hand(W(0.015, 0.30, 0.86), D(-0.1, 0.35, 0.93), D(1, 0.02, -0.06), world=True),
                 hand_l=Hand(W(-0.015, 0.30, 0.85), D(0.06, 0.38, 0.92), D(-1, 0.0, 0.05), world=True),
                 elbow_r=P(1.0, -0.2, -0.3), elbow_l=P(-1.0, -0.2, -0.3), fingers_r=FLAT, fingers_l=FLAT)
        return d
    def clapopen(i):
        sd = 1 if i % 2 == 0 else -1
        return lean(lift(i), hand_r=Hand(P(0.42, 0.20, 1.12), D(0.4, 0.4, 0.8), D(0.8, -0.5, 0)), hand_l=Hand(P(-0.42, 0.20, 1.12), D(-0.4, 0.4, 0.8), D(-0.8, -0.5, 0)),
                    fingers_r=OPEN, fingers_l=OPEN)
    keys = []
    for i in range(4):
        keys.append(Key(i * beat, step(i), "in", stop=True))           # down on the beat (gravity: accelerate in)
        keys.append(Key(i * beat + beat * 0.45, lift(i), "out"))       # spring up (decelerate)
    for i in range(4):
        t0 = (4 + i) * beat
        keys.append(Key(t0, clapstep(i), "in", stop=True))
        keys.append(Key(t0 + beat * 0.45, clapopen(i), "out"))
    clip("emote_dance", beat * 8, keys, "Loop: a bouncy 4-count dance - down on the beat, spring up between, hips swing "
         "and the chest counters, fist pump, jazz hands, other fist, spirit fingers; then four side steps with a clap on each.", loop=True, events={"beat": 0.0})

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
