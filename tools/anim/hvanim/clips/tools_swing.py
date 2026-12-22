"""Tool swings: axe (2H + 1H), pickaxe, hoe, hammer, bug net."""
from ..engine import Clip, Key, P, D, R, Hand, Tool, OnTool, Foot
from ..poses import merge

STANCE = {"foot_l": Foot(P(-0.06, 0.1, 0), R(turn=-8)), "foot_r": Foot(P(0.06, -0.1, 0), R(turn=12))}


def NetT(pos, shaft, face):
    return Tool(pos, shaft, face, auto=90)


def make(c):
    out = []
    idle = c.idle
    base = merge(idle, STANCE)

    # ------------------------------------------------------------------ axe 2H horizontal side swing
    ready = merge(base,
                  hips=R(turn=10), spine=R(fwd=4), chest=R(fwd=4, turn=8), head=R(fwd=4, turn=-14),
                  hips_loc=P(0, 0, -0.03),
                  hand_r=Tool(P(0.10, 0.30, 0.60), D(0.75, 0.35, 0.55), D(0.1, 1, -0.2)),
                  hand_l=OnTool(-0.17))
    # v14 (AD round 52): a real two-handed wind-up over the right shoulder with a hip twist, not the axe held flat
    # in front of the face. Hands by the right ear, axe head up and behind, weight on the back foot.
    windup = merge(base,
                   hips=R(turn=34, side=-5), spine=R(fwd=-6, turn=16), chest=R(fwd=-8, turn=30, side=-8),
                   head=R(fwd=6, turn=-54, side=6),
                   hips_loc=P(0.06, -0.04, -0.06),
                   hand_r=Tool(P(0.38, -0.02, 1.42), D(0.30, -0.62, 0.72), D(0.85, 0.45, 0.1)),
                   hand_l=OnTool(-0.17), elbow_r=P(1.0, -0.5, 1.3), elbow_l=P(-0.3, 0.6, 1.2))
    strike = merge(base,
                   hips=R(turn=-6), spine=R(fwd=6, turn=-6), chest=R(fwd=8, turn=-4, side=4),
                   head=R(fwd=4, turn=-6),
                   hips_loc=P(-0.02, 0.02, -0.09),
                   hand_r=Tool(P(0.26, 0.36, 0.84), D(0.75, 0.6, 0.12), D(0.55, -0.8, -0.05)),
                   hand_l=OnTool(-0.17))
    impact = merge(base,
                   hips=R(turn=-10), spine=R(fwd=10, turn=-6), chest=R(fwd=12, turn=-10, side=6),
                   head=R(fwd=2, turn=10),
                   hips_loc=P(-0.04, 0.04, -0.11),
                   hand_r=Tool(P(0.02, 0.42, 0.80), D(0.05, 1, 0.1), D(-1, 0.05, 0)),
                   hand_l=OnTool(-0.17))
    # the blade bites and stops: the arms take the shock (hands kick back and up a little), body still over the cut
    recoil = merge(impact,
                   hips=R(turn=-8), chest=R(fwd=7, turn=-4, side=3), hips_loc=P(-0.01, 0.01, -0.07),
                   hand_r=Tool(P(0.14, 0.32, 0.90), D(0.38, 0.9, 0.2), D(-0.92, 0.38, 0)))
    out.append(Clip("axe_chop_2h", 1.05, [
        Key(0.0, ready, stop=True),
        Key(0.40, windup, "inout", stop=True),
        Key(0.50, strike, "in"),
        Key(0.56, impact, "linear", stop=True),
        Key(0.68, recoil, "out"),
        Key(1.05, ready, "inout", stop=True),
    ], tool="axe", impact=0.56 / 1.05, replaces="1H_Melee_Attack_Chop",
        notes="Two-handed horizontal chop into a trunk in front (~0.8 m high, ~1.2 m away). Loop it per hit."))

    # ------------------------------------------------------------------ axe 1H diagonal chop (lighter)
    r1 = merge(base, hips=R(turn=6), chest=R(fwd=3, turn=6), head=R(fwd=4, turn=-8), hips_loc=P(0, 0, -0.02),
               hand_r=Tool(P(0.32, 0.22, 0.66), D(0.3, 0.5, 0.8), D(0.1, 1, 0)),
               hand_l=Hand(P(-0.42, 0.08, 0.62), D(-0.3, 0.3, -1), D(-1, 0.2, 0)))
    w1 = merge(base, hips=R(turn=22, side=-3), spine=R(fwd=-5, turn=10), chest=R(fwd=-8, turn=22, side=-8),
               head=R(fwd=6, turn=-34, side=5), hips_loc=P(0.04, -0.02, -0.05),
               hand_r=Tool(P(0.42, -0.04, 1.12), D(0.3, -0.55, 0.75), D(0.2, 0.4, 0.9)),
               hand_l=Hand(P(-0.38, 0.32, 0.88), D(-0.2, 1, 0.1), D(-0.3, 0, 1)), elbow_r=P(0.9, -0.2, 1.0))
    s1 = merge(base, hips=R(turn=-4), spine=R(fwd=6), chest=R(fwd=10, turn=-4, side=3), head=R(fwd=6, turn=-4),
               hips_loc=P(0, 0.02, -0.08),
               hand_r=Tool(P(0.26, 0.34, 0.98), D(-0.05, 0.8, 0.6), D(-0.1, 0.6, -0.8)),
               hand_l=Hand(P(-0.45, -0.05, 0.75), D(-0.6, -0.3, -0.6), D(-0.6, 0, 0.8)))
    i1 = merge(base, hips=R(turn=-10), spine=R(fwd=10, turn=-4), chest=R(fwd=16, turn=-10, side=6),
               head=R(fwd=2, turn=6), hips_loc=P(-0.02, 0.04, -0.11),
               hand_r=Tool(P(0.10, 0.44, 0.86), D(-0.35, 0.95, 0.1), D(-0.6, -0.1, -0.8)),
               hand_l=Hand(P(-0.48, -0.12, 0.7), D(-0.7, -0.4, -0.4), D(-0.5, -0.3, 0.8)))
    rc1 = merge(i1, chest=R(fwd=12, turn=-6, side=4), hips_loc=P(-0.01, 0.02, -0.08),
                hand_r=Tool(P(0.15, 0.40, 0.84), D(-0.2, 0.95, 0.2), D(-0.5, 0.2, -0.8)))
    out.append(Clip("axe_chop_1h", 0.85, [
        Key(0.0, r1, stop=True),
        Key(0.30, w1, "inout", stop=True),
        Key(0.39, s1, "in"),
        Key(0.44, i1, "linear", stop=True),
        Key(0.54, rc1, "out"),
        Key(0.85, r1, "inout", stop=True),
    ], tool="axe", impact=0.44 / 0.85, replaces="1H_Melee_Attack_Chop",
        notes="Lighter one-handed diagonal chop (higher tiers / quick hits). Loop per hit."))

    # ------------------------------------------------------------------ pickaxe overhead strike + bounce
    pr = merge(base, hips=R(turn=4), spine=R(fwd=3), chest=R(fwd=4, turn=4), head=R(fwd=6, turn=-4),
               hips_loc=P(0, 0, -0.03),
               hand_r=Tool(P(0.06, 0.30, 0.74), D(0.6, 0.35, 0.7), D(0, 1, 0)), hand_l=OnTool(-0.22))
    pw = merge(base, hips=R(fwd=-4, turn=8), spine=R(fwd=-8, turn=4), chest=R(fwd=-12, turn=8, side=-4),
               head=R(fwd=10, turn=-10), hips_loc=P(0.02, -0.03, 0.01),
               hand_r=Tool(P(0.30, -0.02, 1.42), D(0.25, -0.55, 0.8), D(0, 0.85, 0.5)), hand_l=OnTool(-0.22),
               elbow_r=P(0.9, 0.2, 1.4), elbow_l=P(-0.9, 0.2, 1.4))
    ps = merge(base, hips=R(fwd=6), spine=R(fwd=10), chest=R(fwd=12, turn=2), head=R(fwd=0),
               hips_loc=P(0, 0.02, -0.06),
               hand_r=Tool(P(0.16, 0.30, 1.30), D(0.05, 0.75, 0.65), D(0, 0.6, -0.8)), hand_l=OnTool(-0.22),
               elbow_r=P(0.9, -0.2, 1.2), elbow_l=P(-0.9, -0.2, 1.2))
    pi = merge(base, hips=R(fwd=10, turn=-2), spine=R(fwd=16), chest=R(fwd=22, turn=-2), head=R(fwd=-8),
               hips_loc=P(0, 0.05, -0.09),
               hand_r=Tool(P(0.08, 0.46, 0.84), D(0, 0.93, -0.36), D(0, -0.35, -0.95)), hand_l=OnTool(-0.22))   # v14: strikes the upper face of the rock, not knee height
    pb_ = merge(base, hips=R(fwd=6), spine=R(fwd=10), chest=R(fwd=10), head=R(fwd=2),
                hips_loc=P(0, 0.03, -0.08),
                hand_r=Tool(P(0.10, 0.38, 1.04), D(0.05, 0.9, 0.38), D(0, 0.35, -0.9)), hand_l=OnTool(-0.22))
    out.append(Clip("pickaxe_strike", 1.1, [
        Key(0.0, pr, stop=True),
        Key(0.42, pw, "inout", stop=True),
        Key(0.53, ps, "in"),
        Key(0.58, pi, "linear", stop=True),
        Key(0.72, pb_, "out", stop=True),
        Key(1.1, pr, "inout", stop=True),
    ], tool="pickaxe", impact=0.58 / 1.1, replaces="2H_Melee_Attack_Chop",
        notes="Overhead pick strike at a rock in front (ground..0.6 m high), springy bounce-back. Loop per hit."))

    # ------------------------------------------------------------------ hoe: till chop + pull
    hr = merge(base, chest=R(fwd=6), head=R(fwd=8), hips_loc=P(0, 0, -0.03),
               hand_r=Tool(P(0.12, 0.16, 0.66), D(0.25, 0.8, -0.25), D(0, -0.4, -0.9)), hand_l=OnTool(0.18))
    hw = merge(base, hips=R(fwd=-3, turn=6), spine=R(fwd=-6), chest=R(fwd=-10, turn=6), head=R(fwd=12, turn=-6),
               hips_loc=P(0, -0.02, 0.0),
               hand_r=Tool(P(0.24, 0.24, 1.02), D(0.25, 0.6, 0.75), D(0, 0.75, -0.6)), hand_l=OnTool(0.26),
               elbow_r=P(0.9, -0.1, 1.2), elbow_l=P(-0.9, -0.1, 1.2))
    hi = merge(base, hips=R(fwd=10), spine=R(fwd=14), chest=R(fwd=22), head=R(fwd=-6),
               hips_loc=P(0, 0.05, -0.14),
               hand_r=Tool(P(0.14, 0.34, 0.62), D(0, 0.75, -0.65), D(0, -0.65, -0.75)), hand_l=OnTool(0.28))
    hp = merge(base, hips=R(fwd=6), spine=R(fwd=8), chest=R(fwd=12), head=R(fwd=0),
               hips_loc=P(0, -0.03, -0.12),
               hand_r=Tool(P(0.14, 0.10, 0.62), D(0.1, 0.85, -0.5), D(0, -0.5, -0.85)), hand_l=OnTool(0.2))
    out.append(Clip("hoe_till", 1.2, [
        Key(0.0, hr, stop=True),
        Key(0.36, hw, "inout", stop=True),
        Key(0.50, hi, "in3", stop=True),
        Key(0.78, hp, "inout", stop=True),
        Key(1.2, hr, "inout", stop=True),
    ], tool="hoe", impact=0.50 / 1.2, events={"pull_end": 0.78 / 1.2}, replaces="2H_Melee_Attack_Chop",
        notes="Raise, chop the blade into the soil ~1 m in front, drag it back towards the feet, recover."))

    # ------------------------------------------------------------------ hammer tap loop (building)
    th = merge(base, spine=R(fwd=4), chest=R(fwd=6, turn=6), head=R(fwd=10, turn=-4), hips_loc=P(0, 0.01, -0.08),
               hand_l=Hand(P(-0.08, 0.46, 0.60), D(0.3, 1, -0.2), D(0, 0.2, 1)))
    hup = merge(th, chest=R(fwd=3, turn=12, side=-4), head=R(fwd=8, turn=-8),
                hand_r=Tool(P(0.44, 0.12, 0.96), D(0.5, -0.2, 0.85), D(0.1, 0.9, 0.3)), elbow_r=P(0.9, -0.2, 1.0))
    hdn = merge(th, chest=R(fwd=10, turn=2, side=2), head=R(fwd=12), hips_loc=P(0, 0.02, -0.10),
                hand_r=Tool(P(0.20, 0.40, 0.66), D(0.15, 0.95, 0.25), D(0, 0.25, -1)))
    hrb = merge(th, chest=R(fwd=8, turn=5), hips_loc=P(0, 0.02, -0.09),
                hand_r=Tool(P(0.26, 0.38, 0.72), D(0.3, 0.85, 0.4), D(0, 0.45, -0.9)))
    out.append(Clip("hammer_tap", 0.62, [
        Key(0.0, hup, stop=True),
        Key(0.20, hdn, "in3", stop=True),
        Key(0.30, hrb, "out"),
        Key(0.62, hup, "inout", stop=True),
    ], loop=True, tool="hammer", impact=0.20 / 0.62, replaces="1H_Melee_Attack_Chop",
        notes="Looping build/repair taps aimed at waist height ~0.6 m in front; left hand steadies the work."))

    # ------------------------------------------------------------------ bug net swoop with a lunge
    nr = merge(base, chest=R(fwd=3, turn=4), head=R(fwd=4), hips_loc=P(0, 0, -0.02),
               hand_r=NetT(P(0.30, 0.16, 0.64), D(0.55, 0.05, 0.85), D(0, 1, 0)),
               hand_l=Hand(P(-0.40, 0.10, 0.62), D(-0.3, 0.3, -1), D(-1, 0.2, 0)))
    nw = merge(base, hips=R(turn=24), spine=R(fwd=-4, turn=12), chest=R(fwd=-6, turn=26, side=-6),
               head=R(fwd=4, turn=-40), hips_loc=P(0.05, -0.04, -0.06),
               foot_l=Foot(P(-0.06, 0.1, 0), R(turn=-8)), foot_r=Foot(P(0.06, -0.14, 0), R(turn=20)),
               hand_r=NetT(P(0.42, -0.06, 1.02), D(0.55, -0.55, 0.6), D(-0.6, -0.3, 0.2)),
               hand_l=Hand(P(-0.36, 0.30, 0.85), D(-0.2, 1, 0.1), D(-0.3, 0, 1)), elbow_r=P(0.9, -0.3, 0.8))
    lunge_feet = {"foot_l": Foot(P(-0.04, 0.32, 0), R(turn=-6)), "foot_r": Foot(P(0.07, -0.16, 0.02), R(fwd=-25, turn=10))}
    ns = merge(base, lunge_feet, hips=R(fwd=6, turn=-4), spine=R(fwd=5, turn=-6), chest=R(fwd=8, turn=-6, side=4),
               head=R(fwd=-2, turn=0), hips_loc=P(0.0, 0.12, -0.10),
               hand_r=NetT(P(0.24, 0.48, 0.92), D(0.25, 0.95, 0.1), D(-1, 0.1, -0.2)),
               hand_l=Hand(P(-0.45, -0.05, 0.80), D(-0.7, -0.4, -0.2), D(-0.4, -0.3, 0.9)))
    ni = merge(base, lunge_feet, hips=R(fwd=10, turn=-10), spine=R(fwd=8, turn=-6), chest=R(fwd=12, turn=-12, side=6),
               head=R(fwd=-6, turn=8), hips_loc=P(-0.02, 0.15, -0.13),
               hand_r=NetT(P(0.05, 0.50, 0.80), D(-0.25, 0.95, -0.15), D(-0.3, 0.2, -1)),
               hand_l=Hand(P(-0.48, -0.12, 0.84), D(-0.7, -0.5, 0), D(-0.4, -0.3, 0.9)))
    nh = merge(ni, chest=R(fwd=11, turn=-10, side=5), hips_loc=P(-0.02, 0.14, -0.12),
               hand_r=NetT(P(0.06, 0.48, 0.76), D(-0.25, 0.92, -0.25), D(-0.1, 0.15, -1)))
    out.append(Clip("net_swoop", 1.25, [
        Key(0.0, nr, stop=True),
        Key(0.30, nw, "inout", stop=True),
        Key(0.44, ns, "in"),
        Key(0.52, ni, "out", stop=True),
        Key(0.78, nh, "linear", stop=True),
        Key(1.25, nr, "inout", stop=True),
    ], tool="bug_net", impact=0.52 / 1.25, replaces="1H_Melee_Attack_Slice_Horizontal",
        notes="Wind-up to the right, lunge step forward, net sweeps right-to-left and claps down over the bug."))
    return out
