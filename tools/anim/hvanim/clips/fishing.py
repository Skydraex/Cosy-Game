"""Fishing: cast, wait (rod bob), reel loop, catch yank, show off the fish."""
import math
from ..engine import Clip, Key, P, D, R, Hand, Tool, OnTool, Foot
from ..poses import merge

STANCE = {"foot_l": Foot(P(-0.04, 0.12, 0), R(turn=-10)), "foot_r": Foot(P(0.05, -0.08, 0), R(turn=18))}
UP = D(0, 0, 1)


def rod(pos, shaft, face=None):
    # reel hangs under the rod: "front" (-X of the rod) faces down-ish
    return Tool(pos, shaft, face if face is not None else D(0.6, -0.5, -0.6), auto=150)


def make(c):
    out = []
    idle = c.idle
    base = merge(idle, STANCE)
    L = OnTool(-0.24)

    wait = merge(base, hips=R(turn=4), chest=R(fwd=2, turn=4), head=R(fwd=4, turn=-4), hips_loc=P(0, 0, -0.03),
                 hand_r=rod(P(0.07, 0.36, 0.82), D(0.12, 0.8, 0.55)), hand_l=L)
    # ------------------------------------------------------------------ cast
    ready = merge(base, chest=R(fwd=2), head=R(fwd=6), hips_loc=P(0, 0, -0.02),
                  hand_r=rod(P(0.06, 0.32, 0.80), D(0.15, 0.6, 0.8)), hand_l=L)
    wind = merge(base, hips=R(fwd=-4, turn=16), spine=R(fwd=-6, turn=8), chest=R(fwd=-12, turn=16, side=-6),
                 head=R(fwd=8, turn=-20), hips_loc=P(0.03, -0.05, -0.04),
                 hand_r=rod(P(0.30, 0.02, 1.30), D(0.2, -0.75, 0.65)), hand_l=L,
                 elbow_r=P(0.9, -0.2, 1.4), elbow_l=P(-0.9, -0.2, 1.2))
    whip = merge(base, hips=R(fwd=4, turn=-2), spine=R(fwd=6), chest=R(fwd=10, turn=-4, side=2), head=R(fwd=2),
                 hips_loc=P(0, 0.04, -0.06),
                 hand_r=rod(P(0.18, 0.38, 1.10), D(0.05, 0.55, 0.85)), hand_l=L,
                 elbow_r=P(0.9, -0.2, 1.2), elbow_l=P(-0.9, -0.2, 1.1))
    release = merge(base, hips=R(fwd=8, turn=-6), spine=R(fwd=8), chest=R(fwd=14, turn=-6, side=3), head=R(fwd=-4),
                    hips_loc=P(-0.01, 0.07, -0.08),
                    hand_r=rod(P(0.14, 0.48, 0.92), D(0.02, 0.92, 0.38)), hand_l=L)
    follow = merge(release, chest=R(fwd=12, turn=-4), head=R(fwd=-6),
                   hand_r=rod(P(0.14, 0.46, 0.84), D(0.04, 0.97, 0.18)))
    out.append(Clip("fish_cast", 1.2, [
        Key(0.0, ready, stop=True),
        Key(0.30, wind, "inout", stop=True),
        Key(0.42, whip, "in"),
        Key(0.48, release, "linear"),
        Key(0.62, follow, "out", stop=True),
        Key(1.2, wait, "inout", stop=True),
    ], tool="fishing_rod", impact=0.48 / 1.2, events={"release": 0.48 / 1.2}, replaces="1H_Ranged_Shoot",
        notes="Wind the rod back behind the head, whip forward, line released at 'release'; settles into fish_wait."))

    # ------------------------------------------------------------------ wait (loop): rod bob + breathing + look
    w1 = merge(wait, chest=R(fwd=1, turn=5), head=R(fwd=6, turn=-6, side=-3), hips_loc=P(0, 0, -0.035),
               hand_r=rod(P(0.07, 0.36, 0.80), D(0.12, 0.82, 0.52)))
    w2 = merge(wait, chest=R(fwd=3, turn=3), head=R(fwd=2, turn=-2, side=4), hips_loc=P(0, 0, -0.025),
               hand_r=rod(P(0.07, 0.36, 0.84), D(0.12, 0.78, 0.58)))
    w3 = merge(wait, chest=R(fwd=2, turn=6), head=R(fwd=8, turn=-10, side=-2), hips_loc=P(0, 0, -0.04),
               hand_r=rod(P(0.08, 0.35, 0.79), D(0.14, 0.82, 0.5)))
    out.append(Clip("fish_wait", 3.2, [
        Key(0.0, wait), Key(0.8, w1), Key(1.6, w2), Key(2.4, w3),
    ], loop=True, tool="fishing_rod", replaces="1H_Ranged_Aiming",
        notes="Loop: patient rod bob, slow breathing, glance at the water."))

    # ------------------------------------------------------------------ reel (loop): lean back, crank, rod tugs
    rb = merge(base, hips=R(fwd=-4, turn=8), spine=R(fwd=-4), chest=R(fwd=-8, turn=8), head=R(fwd=10, turn=-8),
               hips_loc=P(0.01, -0.05, -0.08), foot_l=Foot(P(-0.04, 0.16, 0), R(turn=-10)))
    keys = []
    n = 4
    for i in range(n):
        a = 2 * math.pi * i / n
        crank = P(-0.06 + 0.07 * math.cos(a), 0.34 + 0.0 * math.sin(a), 0.70 + 0.07 * math.sin(a))
        tug = 0.03 * math.sin(a * 2)
        keys.append(Key(0.5 * i / n, merge(rb,
            chest=R(fwd=-8 + 2 * math.sin(a), turn=8 + 2 * math.cos(a)),
            hand_r=rod(P(0.18, 0.34 + tug, 0.84 + tug), D(0.42 + 0.06 * math.sin(a), 0.6, 0.68)),
            hand_l=Hand(crank, D(0.5, 0.5, -0.3), D(-0.5, 0.2, 0.8)))))
    out.append(Clip("fish_reel", 0.5, keys, loop=True, tool="fishing_rod", replaces="1H_Ranged_Reload",
                    notes="Loop: leaning back against the fish, left hand cranks, rod tip twitches."))

    # ------------------------------------------------------------------ catch: yank up + hop
    hop = {"foot_l": Foot(P(-0.04, 0.12, 0.06), R(fwd=15)), "foot_r": Foot(P(0.05, -0.08, 0.08), R(fwd=20))}
    yank0 = merge(rb, hand_r=rod(P(0.10, 0.34, 0.86), D(0.4, 0.6, 0.68)), hand_l=L)
    dip = merge(rb, hips_loc=P(0, -0.02, -0.12), chest=R(fwd=4, turn=4), head=R(fwd=8),
                hand_r=rod(P(0.08, 0.40, 0.80), D(0.15, 0.85, 0.5)), hand_l=L)
    # DESIGN v14: feet stay planted (no hop). The yank is carried by the hips rocking back onto the rear foot.
    yank = merge(base, hips=R(fwd=-8), spine=R(fwd=-8), chest=R(fwd=-16, turn=6), head=R(fwd=-10, turn=-4),
                 hips_loc=P(0, -0.08, 0.015),
                 hand_r=rod(P(0.30, 0.10, 1.30), D(0.45, -0.5, 0.75)), hand_l=L,
                 elbow_r=P(0.9, -0.2, 1.4), elbow_l=P(-0.9, -0.2, 1.3))
    land = merge(base, hips_loc=P(0, -0.02, -0.08), chest=R(fwd=0, turn=4), head=R(fwd=0),
                 hand_r=rod(P(0.24, 0.22, 1.02), D(0.5, -0.1, 0.85)), hand_l=L)
    out.append(Clip("fish_catch", 1.1, [
        Key(0.0, yank0, stop=True),
        Key(0.18, dip, "inout", stop=True),
        Key(0.38, yank, "out", stop=True),
        Key(0.62, land, "in"),
        Key(1.1, merge(land, hips_loc=P(0, 0, -0.03), chest=R(fwd=-2)), "inout", stop=True),
    ], tool="fishing_rod", impact=0.32 / 1.1, events={"fish_out": 0.32 / 1.1}, replaces="1H_Ranged_Reload",
        notes="Dip then yank the rod up over the shoulder, weight rocking onto the back foot (feet planted); fish leaves the water at 'fish_out'."))

    # ------------------------------------------------------------------ show off the fish (held in right hand)
    hold_lo = merge(idle, hips_loc=P(0, 0, -0.06), chest=R(fwd=4), head=R(fwd=10),
                    hand_r=Hand(P(0.18, 0.36, 0.82), D(-0.2, 0.5, 0.8), D(0.8, -0.2, 0.3)),
                    hand_l=Hand(P(-0.14, 0.34, 0.76), D(0.2, 0.6, 0.5), D(-0.6, -0.4, 0.6)))
    hold_up = merge(idle, hips_loc=P(0, 0, 0.0), chest=R(fwd=-10, turn=-6), spine=R(fwd=-4), head=R(fwd=-6, turn=12, side=8),
                    hand_r=Hand(P(0.42, 0.14, 1.52), D(0.2, 0.1, 1), D(0.8, -0.5, 0)),
                    hand_l=Hand(P(-0.30, 0.02, 0.66), D(0.3, 0.2, -1), D(-1, 0.1, 0.2)),
                    elbow_r=P(1.0, 0, 1.0))
    hold_up2 = merge(hold_up, hips_loc=P(0, 0, -0.04), chest=R(fwd=-7, turn=-4), head=R(fwd=-3, turn=10, side=4),
                     hand_r=Hand(P(0.42, 0.16, 1.46), D(0.2, 0.15, 1), D(0.8, -0.5, 0)))
    out.append(Clip("fish_show", 2.2, [
        Key(0.0, hold_lo, stop=True),
        Key(0.22, merge(hold_lo, hips_loc=P(0, 0, -0.10), chest=R(fwd=8)), "inout", stop=True),
        Key(0.50, hold_up, "back", stop=True),
        Key(0.80, hold_up2, "inout"),
        Key(1.10, hold_up, "inout"),
        Key(1.40, hold_up2, "inout"),
        Key(2.2, hold_up, "inout", stop=True),
    ], tool="", events={"pose": 0.5 / 2.2}, replaces="",
        notes="Proudly hoists the catch (held model in the right hand) with a happy bounce; ends holding the pose."))
    # ------------------------------------------------------------------ catch showcase (DESIGN v14)
    # The fish is held ACROSS the body in both palms (the game places the fish model between the hand slots),
    # so the camera sees its whole side. Feet stay planted through all four clips; the turn to the camera is
    # the player's own yaw, not part of the clip.
    def cradle(fwd, up, spread=0.17, tilt=0.0, cx=0.0):
        # palms up, fingers forward and a little inward, right hand slightly higher when tilt > 0.
        # cx shifts both hands to the character's right (the fish is presented beside the head, not over the face).
        return {"hand_r": Hand(P(cx + spread, fwd, up + tilt), D(-0.22, 0.92, 0.12), D(0.18, 0.0, -1.0)),
                "hand_l": Hand(P(cx - spread, fwd, up - tilt), D(0.22, 0.92, 0.12), D(-0.18, 0.0, -1.0)),
                "elbow_r": P(0.75 + cx, -0.5, up - 0.45), "elbow_l": P(-0.75 + cx * 2.0, -0.5, up - 0.45)}   # elbows bent, down and back

    reach = merge(idle, cradle(0.46, 0.96, 0.19), hips_loc=P(0, 0.01, -0.05), chest=R(fwd=8), spine=R(fwd=4), head=R(fwd=10))
    give = merge(idle, cradle(0.42, 0.82, 0.17), hips_loc=P(0, 0.0, -0.13), chest=R(fwd=14), spine=R(fwd=6), head=R(fwd=16))
    gather = merge(idle, cradle(0.34, 0.94, 0.16), hips_loc=P(0, 0, -0.03), chest=R(fwd=3), head=R(fwd=14))
    out.append(Clip("fish_lift", 0.55, [
        Key(0.0, reach, stop=True),
        Key(0.16, give, "in"),                       # the fish lands in the hands: they give under its weight
        Key(0.55, gather, "out", stop=True),         # gathered in against the chest, looking down at it
    ], tool="", impact=0.16 / 0.55, events={"catch": 0.16 / 0.55}, replaces="",
        notes="Catch showcase 1/4: both hands reach out, the leaping fish lands in the palms (they dip under its "
              "weight at 'catch'), gathered in to the chest. Fish model sits between the hand slots."))

    dip = merge(idle, cradle(0.32, 0.89, 0.16), hips_loc=P(0, 0, -0.07), chest=R(fwd=7), head=R(fwd=12))
    # held up at the right shoulder, beside the head, broadside to the camera: both hands stay clear of the face
    show = merge(idle, cradle(0.30, 1.00, 0.14, tilt=0.02, cx=0.33), hips_loc=P(0.01, -0.01, 0.0), hips=R(fwd=-2, turn=4),
                 spine=R(fwd=-4, turn=3), chest=R(fwd=-8, turn=6), head=R(fwd=-4, turn=6, side=6))
    out.append(Clip("fish_present", 0.65, [
        Key(0.0, gather, stop=True),
        Key(0.17, dip, "inout", stop=True),          # anticipation: a small dip before the lift
        Key(0.48, show, "back"),                     # up and out toward the camera, chest proud, chin up
        Key(0.65, show, "inout", stop=True),
    ], tool="", events={"pose": 0.48 / 0.65}, replaces="",
        notes="Catch showcase 2/4: small dip, then the fish is raised beside the head at face height, broadside to "
              "the camera; ends in fish_present_hold. The player node turns to the camera while this plays."))

    look = merge(show, cradle(0.30, 0.99, 0.14, tilt=0.025, cx=0.33), chest=R(fwd=-6, turn=8), head=R(fwd=2, turn=30, side=-4),
                 hips_loc=P(0.015, -0.01, -0.01))                       # eyes to the fish
    proud = merge(show, cradle(0.31, 1.015, 0.14, tilt=0.015, cx=0.33), chest=R(fwd=-10, turn=5), head=R(fwd=-6, turn=2, side=7),
                  hips_loc=P(0.0, -0.01, 0.005))                        # then to the camera, a proud breath
    out.append(Clip("fish_present_hold", 2.4, [
        Key(0.0, show), Key(0.5, look), Key(0.95, look), Key(1.5, proud), Key(2.0, proud),
    ], loop=True, tool="", replaces="",
        notes="Catch showcase 3/4 (loop): holding the fish out, glances down to admire it, then back up at the "
              "camera with a proud breath. No bounce."))

    stow = merge(idle, hips=R(turn=-10), spine=R(turn=-6), chest=R(fwd=6, turn=-14), head=R(fwd=16, turn=-24, side=-4),
                 hips_loc=P(0.01, 0, -0.05),
                 hand_r=Hand(P(0.27, 0.06, 0.95), D(-0.1, 0.5, -0.85), D(0.9, 0.3, 0.1)),
                 hand_l=Hand(P(0.10, 0.24, 1.00), D(0.75, 0.4, -0.5), D(-0.3, 0.8, 0.5)))
    pat = merge(stow, hand_r=Hand(P(0.29, 0.03, 0.90), D(-0.1, 0.4, -0.9), D(0.9, 0.3, 0.1)),
                hand_l=Hand(P(-0.12, 0.20, 0.98), D(0.3, 0.8, -0.5), D(-0.7, 0.2, 0.6)), head=R(fwd=12, turn=-18))
    out.append(Clip("fish_tuck", 0.6, [
        Key(0.0, show, stop=True),
        Key(0.30, stow, "inout"),                    # lowered to the bag on the right hip
        Key(0.40, pat, "out"),                       # a pat: it's in
        Key(0.60, idle, "inout", stop=True),
    ], tool="", events={"stow": 0.30 / 0.6}, replaces="",
        notes="Catch showcase 4/4: the fish is lowered to the bag on the right hip ('stow'), a pat, back to idle."))
    return out
