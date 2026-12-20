"""Villager job/idle clips requested by the NPC team: sweep, read_book, lean_counter, point_sky, hug_self_cold."""
import math
from ..engine import Clip, Key, P, D, R, Hand, Tool, OnTool, Foot
from ..poses import merge

HIP_L = Hand(P(-0.30, 0.02, 0.64), D(0.2, 0.3, -1), D(-1, 0.1, 0.2))


def make(c):
    out = []
    idle = c.idle
    # ------------------------------------------------------------------ sweep (broom, both hands, loop)
    def broom(a):
        # a: -1 = stroke start (right), +1 = stroke end (left)
        return merge(idle, hips=R(turn=-6 * a), spine=R(fwd=6), chest=R(fwd=10, turn=-10 * a, side=3 * a),
                     head=R(fwd=12, turn=4 * a), hips_loc=P(-0.02 * a, 0.02, -0.06 + 0.01 * abs(a)),
                     hand_r=Tool(P(0.10 - 0.10 * a, 0.20, 0.86), D(0.35 - 0.5 * a, 0.55, -0.75), D(0.2, 0.9, 0.3), auto=120),
                     hand_l=OnTool(-0.32))
    keys = [Key(0.0, broom(-1)), Key(0.45, broom(1), "inout"), Key(0.7, broom(0.6), "inout"), Key(1.1, broom(-1), "inout")]
    out.append(Clip("sweep", 1.4, keys, loop=True, tool="",
                    notes="Loop: sweeping with a broom held in both hands (right hand on top, broom head on the ground "
                          "~0.9 m in front), swishing right-to-left. Attach the broom like a tool (origin at the top grip)."))

    # ------------------------------------------------------------------ read_book (book open in left hand, page turns)
    book_l = Hand(P(-0.08, 0.36, 1.00), D(0.5, 0.5, 0.4), D(-0.2, -0.3, -1))
    rd = merge(idle, chest=R(fwd=6), head=R(fwd=16, side=4), hips_loc=P(0, 0, -0.02), hand_l=book_l,
               hand_r=Hand(P(0.08, 0.38, 0.98), D(-0.5, 0.6, 0.3), D(0.2, -0.3, -1)))
    rd2 = merge(rd, head=R(fwd=18, side=-2, turn=-4))
    turn_a = merge(rd, hand_r=Hand(P(0.12, 0.38, 1.02), D(-0.6, 0.6, 0.2), D(0.3, -0.4, -1)))
    turn_b = merge(rd, head=R(fwd=14, side=2, turn=-6), hand_r=Hand(P(-0.14, 0.36, 1.06), D(-0.6, 0.5, 0.5), D(-0.5, -0.2, 0.8)))
    out.append(Clip("read_book", 5.0, [
        Key(0.0, rd), Key(1.4, rd2), Key(2.6, rd), Key(3.1, turn_a, "inout"), Key(3.5, turn_b, "inout"),
        Key(3.9, merge(rd2, head=R(fwd=17)), "inout"),
    ], loop=True, fingers={"l": "cup", "r": "relaxed"},
        notes="Loop: reading a book held open in the left hand (attach to the LEFT hand socket), turns a page.",
        events={"page_turn": 3.4 / 5.0}))

    # ------------------------------------------------------------------ lean_counter (counter top 1.0 m, 0.45 m in front)
    def lean(a):
        return merge(idle, hips=R(fwd=8), spine=R(fwd=10), chest=R(fwd=16, side=2 * a, turn=3 * a),
                     head=R(fwd=-6, side=6 * a, turn=-6 * a), hips_loc=P(0.02 * a, -0.06, -0.02),
                     foot_r=Foot(P(0.0, -0.06, 0.02), R(fwd=-35)),
                     hand_r=Hand(P(0.16, 0.46, 1.00), D(-0.6, 0.7, 0), D(0, 0, 1), world=True),
                     hand_l=Hand(P(-0.16, 0.46, 1.00), D(0.6, 0.7, 0), D(0, 0, 1), world=True),
                     elbow_r=P(0.7, 0.0, 1.0), elbow_l=P(-0.7, 0.0, 1.0))
    out.append(Clip("lean_counter", 4.0, [Key(0.0, lean(-1)), Key(2.0, lean(1)), Key(3.0, lean(0.2))], loop=True,
                    fingers={"l": "flat", "r": "flat"},
                    notes="Loop: leaning on a counter (top at 1.0 m, front edge ~0.45 m ahead), weight on the hands, "
                          "one heel kicked up, idly looking about."))

    # ------------------------------------------------------------------ point_sky (rainbow / stars)
    look = merge(idle, chest=R(fwd=-8), spine=R(fwd=-3), head=R(fwd=-26, turn=-8), hips_loc=P(0, -0.01, 0),
                 hand_r=Hand(P(0.30, 0.42, 1.62), D(0.2, 0.6, 0.8), D(0.6, -0.6, 0.3)), elbow_r=P(0.9, -0.2, 1.0),
                 hand_l=Hand(P(-0.12, 0.30, 0.92), D(0.4, 0.4, 0.4), D(-0.4, -0.5, 0.7)), fingers_r="point", fingers_l="cup")
    look2 = merge(look, head=R(fwd=-24, turn=-14, side=4),
                  hand_r=Hand(P(0.20, 0.44, 1.64), D(0.0, 0.6, 0.8), D(0.6, -0.6, 0.3)))
    out.append(Clip("point_sky", 2.6, [
        Key(0.0, idle, stop=True),
        Key(0.3, merge(idle, head=R(fwd=-14), chest=R(fwd=-2), hips_loc=P(0, 0, -0.03)), "inout", stop=True),
        Key(0.62, look, "back", stop=True), Key(1.3, look2, "inout"), Key(1.9, look, "inout", stop=True),
        Key(2.6, idle, "inout", stop=True),
    ], fingers={"r": "point"}, notes="Looks up, points at the sky ('look, a rainbow!'), sweeps the finger, relaxes.",
        events={"point": 0.62 / 2.6}))

    # ------------------------------------------------------------------ hug_self_cold (rain/snow shelter, shiver loop)
    def cold(j):
        return merge(idle, hips_loc=P(0, 0, -0.05), spine=R(fwd=6), chest=R(fwd=10, side=1.5 * j, turn=2 * j),
                     head=R(fwd=14, side=-3 * j), knee_l=P(-0.15, 1.0, 0.35), knee_r=P(0.15, 1.0, 0.35),
                     foot_l=Foot(P(0.03, 0.0, 0), R(turn=12)), foot_r=Foot(P(-0.03, 0.0, 0), R(turn=-12)),
                     hand_r=Hand(P(-0.20 + 0.01 * j, 0.20, 0.98), D(-1, 0.2, 0.1), D(0, 1, 0.3)),
                     hand_l=Hand(P(0.20 - 0.01 * j, 0.22, 0.95), D(1, 0.2, 0.1), D(0, 1, 0.3)),
                     elbow_r=P(0.3, -0.9, 0.7), elbow_l=P(-0.3, -0.9, 0.7))
    keys = [Key(0.08 * i, cold(1 if i % 2 == 0 else -1), "inout") for i in range(8)]
    keys += [Key(0.64, cold(0.3)), Key(1.2, cold(-0.3))]
    out.append(Clip("hug_self_cold", 1.6, keys, loop=True, fingers={"l": "cup", "r": "cup"},
                    notes="Loop: hugging yourself against the cold/rain, hunched, quick shivers then a still moment."))
    return out
