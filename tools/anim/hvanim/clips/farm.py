"""Farming: watering, planting, harvesting."""
from ..engine import Clip, Key, P, D, R, Hand, Tool, OnTool, Foot
from ..poses import merge

HIP_HAND_L = Hand(P(-0.30, 0.02, 0.64), D(0.2, 0.3, -1), D(-1, 0.1, 0.2))


def crouch(depth, lean=0.0, fwd=0.04):
    """Hips down (feet stay planted by IK), knees forward."""
    return {"hips_loc": P(0, fwd, -depth), "hips": R(fwd=lean * 0.5), "spine": R(fwd=lean * 0.6),
            "chest": R(fwd=lean), "knee_l": P(-0.3, 1.0, 0.45), "knee_r": P(0.3, 1.0, 0.45)}


def kneel(lean=8.0):
    """Right knee down, left foot forward (planting / petting / looking at the ground)."""
    return {"hips_loc": P(0.02, -0.02, -0.22), "hips": R(fwd=-4, turn=6), "spine": R(fwd=lean * 0.5),
            "chest": R(fwd=lean), "foot_l": Foot(P(-0.02, 0.20, 0.0), R(turn=-5)),
            "foot_r": Foot(P(0.02, -0.18, 0.03), R(fwd=-70)),
            "knee_l": P(-0.25, 1.0, 0.5), "knee_r": P(0.2, 0.9, -0.2)}


def squat(depth=0.17, lean=10.0):
    """Wide frog squat, knees out (harvest)."""
    return {"hips_loc": P(0, -0.03, -depth), "hips": R(fwd=lean * 0.4), "spine": R(fwd=lean * 0.5),
            "chest": R(fwd=lean), "foot_l": Foot(P(-0.08, 0.02, 0), R(turn=-25)),
            "foot_r": Foot(P(0.08, 0.02, 0), R(turn=25)),
            "knee_l": P(-0.9, 0.8, 0.4), "knee_r": P(0.9, 0.8, 0.4)}


def make(c):
    out = []
    idle = c.idle
    # ------------------------------------------------------------------ watering
    carry = merge(idle, chest=R(fwd=2), head=R(fwd=6), hand_l=HIP_HAND_L,
                  hand_r=Tool(P(0.56, 0.26, 0.76), D(0.2, 0, 1), D(0.1, 1, 0)))
    lift = merge(carry, hips_loc=P(0, -0.02, -0.06), chest=R(fwd=-6, turn=6), head=R(fwd=0, turn=-4),
                 hand_r=Tool(P(0.44, 0.34, 0.98), D(0.1, -0.3, 0.95), D(0.1, 0.95, 0.3)))
    pour_r = merge(carry, hips=R(turn=10), chest=R(fwd=10, turn=12, side=2), head=R(fwd=14, turn=8),
                   hips_loc=P(0.02, 0.03, -0.07),
                   hand_r=Tool(P(0.46, 0.48, 0.90), D(0.15, 0.65, 0.75), D(0.25, 0.75, -0.65)))
    pour_m = merge(pour_r, hips=R(turn=0), chest=R(fwd=12, turn=0, side=0), head=R(fwd=16, turn=0),
                   hips_loc=P(0, 0.04, -0.09),
                   hand_r=Tool(P(0.26, 0.54, 0.86), D(0, 0.68, 0.73), D(0.0, 0.75, -0.66)))
    pour_l = merge(pour_r, hips=R(turn=-12), chest=R(fwd=11, turn=-14, side=-2), head=R(fwd=14, turn=-10),
                   hips_loc=P(-0.02, 0.03, -0.07),
                   hand_r=Tool(P(0.06, 0.52, 0.88), D(-0.2, 0.62, 0.75), D(-0.35, 0.7, -0.62)))
    up = merge(carry, chest=R(fwd=-3, turn=-4), head=R(fwd=4, turn=-4), hips_loc=P(0, 0, -0.02),
               hand_r=Tool(P(0.36, 0.36, 0.86), D(0, -0.25, 0.97), D(0, 0.95, 0.25)))
    out.append(Clip("water_pour", 1.8, [
        Key(0.0, carry, stop=True),
        Key(0.30, lift, "inout", stop=True),
        Key(0.52, pour_r, "out"),
        Key(0.88, pour_m, "smooth"),
        Key(1.22, pour_l, "smooth", stop=True),
        Key(1.42, up, "inout"),
        Key(1.8, carry, "inout", stop=True),
    ], tool="watering_can", impact=0.52 / 1.8, events={"pour_start": 0.52 / 1.8, "pour_end": 1.3 / 1.8},
        replaces="Use_Item", notes="Lift, tilt and sweep the spout right-to-left over the tile(s) in front, tip back."))

    # ------------------------------------------------------------------ planting: crouch, dig, drop, pat
    bag = Hand(P(0.32, 0.10, 0.66), D(0.1, 0.3, -1), D(1, 0, 0.1))
    stand = merge(idle, hand_r=bag, head=R(fwd=8))
    low = merge(idle, kneel(10), head=R(fwd=12))
    dig1 = merge(low, hand_r=Hand(P(0.30, 0.25, 0.48), D(0.1, 0.5, -1), D(1, 0, 0)),
                 hand_l=Hand(P(-0.05, 0.40, 0.24), D(0.1, 0.6, -1), D(0, -0.6, -0.3), ground=True))
    dig2 = merge(dig1, hand_l=Hand(P(-0.12, 0.30, 0.34), D(-0.2, 0.2, -1), D(0, -1, 0.3), ground=True))
    dig3 = merge(dig1, hand_l=Hand(P(-0.02, 0.40, 0.22), D(0.2, 0.6, -1), D(0, -0.6, -0.3), ground=True))
    drop = merge(low, chest=R(fwd=14, turn=-6), head=R(fwd=10, turn=-6),
                 hand_r=Hand(P(0.06, 0.42, 0.36), D(-0.3, 0.6, -0.8), D(0.6, 0.2, 0.6), ground=True),
                 hand_l=Hand(P(-0.25, 0.28, 0.32), D(0.2, 0.3, -1), D(-1, 0, 0), ground=True))
    pat_up = merge(low, hand_r=Hand(P(0.10, 0.36, 0.40), D(-0.1, 1, -0.2), D(0, 0.1, 1), ground=True),
                   hand_l=Hand(P(-0.06, 0.36, 0.40), D(0.1, 1, -0.2), D(0, 0.1, 1), ground=True))
    pat_dn = merge(low, kneel(16), head=R(fwd=14),
                   hand_r=Hand(P(0.09, 0.38, 0.24), D(-0.1, 1, -0.3), D(0, 0.2, 1), ground=True),
                   hand_l=Hand(P(-0.05, 0.38, 0.24), D(0.1, 1, -0.3), D(0, 0.2, 1), ground=True))
    proud = merge(idle, chest=R(fwd=-6), head=R(fwd=-6, side=6), hips_loc=P(0, 0, 0.01), hand_r=bag)
    out.append(Clip("plant_seed", 2.4, [
        Key(0.0, stand, stop=True),
        Key(0.38, low, "inout", stop=True),
        Key(0.55, dig1, "inout"),
        Key(0.70, dig2, "smooth"),
        Key(0.85, dig3, "smooth"),
        Key(1.05, dig2, "smooth"),
        Key(1.30, drop, "inout", stop=True),
        Key(1.52, pat_up, "out", stop=True),
        Key(1.62, pat_dn, "in", stop=True),
        Key(1.74, pat_up, "out", stop=True),
        Key(1.84, pat_dn, "in", stop=True),
        Key(2.15, proud, "inout", stop=True),
        Key(2.4, stand, "inout", stop=True),
    ], tool="seed_bag", impact=1.62 / 2.4, events={"seed_drop": 1.30 / 2.4, "pat": 1.62 / 2.4, "pat2": 1.84 / 2.4},
        replaces="Interact", notes="Crouch, left hand scoops a hole, right drops a seed, two pats, proud little stand. Held: seed bag."))

    # ------------------------------------------------------------------ harvesting: crouch, tug, pop + hop
    grab = merge(idle, squat(0.18, 16), head=R(fwd=10),
                 hand_r=Hand(P(0.08, 0.36, 0.30), D(-0.2, 0.4, -1), D(0.6, 0.6, 0.2), ground=True),
                 hand_l=Hand(P(-0.08, 0.36, 0.30), D(0.2, 0.4, -1), D(-0.6, 0.6, 0.2), ground=True))
    tug = merge(grab, squat(0.15, 2), head=R(fwd=6, side=-8), chest=R(fwd=6, side=-6),
                hand_r=Hand(P(0.08, 0.32, 0.38), D(-0.2, 0.4, -1), D(0.6, 0.6, 0.2), ground=True),
                hand_l=Hand(P(-0.08, 0.32, 0.38), D(0.2, 0.4, -1), D(-0.6, 0.6, 0.2), ground=True))
    tug2 = merge(tug, head=R(fwd=4, side=8), chest=R(fwd=4, side=6))
    # DESIGN v14: no hop. The feet stay on the ground; the pop is a rise onto the toes (heels lift a little).
    hop_feet = {"foot_l": Foot(P(0, 0, 0.0), R(fwd=14)), "foot_r": Foot(P(0, 0, 0.0), R(fwd=14))}
    pop = merge(idle, hop_feet, hips_loc=P(0, -0.02, 0.035), chest=R(fwd=-12), spine=R(fwd=-6), head=R(fwd=-14),
                hand_r=Hand(P(0.40, 0.12, 1.62), D(0.3, 0.1, 1), D(0.6, -0.8, 0)),
                hand_l=Hand(P(-0.40, 0.12, 1.62), D(-0.3, 0.1, 1), D(-0.6, -0.8, 0)),
                elbow_r=P(1.0, 0, 1.0), elbow_l=P(-1.0, 0, 1.0))
    land = merge(idle, squat(0.08, 2), head=R(fwd=4),
                 hand_r=Hand(P(0.34, 0.20, 1.42), D(0.3, 0.3, 1), D(0.6, -0.8, 0)),
                 hand_l=Hand(P(-0.34, 0.20, 1.42), D(-0.3, 0.3, 1), D(-0.6, -0.8, 0)),
                 elbow_r=P(1.0, 0, 1.0), elbow_l=P(-1.0, 0, 1.0))
    show = merge(idle, chest=R(fwd=-4), head=R(fwd=-2, side=5),
                 hand_r=Hand(P(0.12, 0.46, 1.02), D(-0.3, 0.6, 0.7), D(0.6, -0.4, 0.4)),
                 hand_l=Hand(P(-0.12, 0.46, 1.02), D(0.3, 0.6, 0.7), D(-0.6, -0.4, 0.4)))
    out.append(Clip("harvest_pull", 1.9, [
        Key(0.0, merge(idle, head=R(fwd=10)), stop=True),
        Key(0.34, grab, "inout", stop=True),
        Key(0.52, tug, "inout"),
        Key(0.66, grab, "smooth"),
        Key(0.80, tug2, "inout", stop=True),
        Key(0.88, grab, "in", stop=True),
        Key(1.04, pop, "out", stop=True),
        Key(1.20, land, "in"),
        Key(1.45, show, "out", stop=True),
        Key(1.9, idle, "inout", stop=True),
    ], tool="", impact=1.0 / 1.9, events={"pop": 1.0 / 1.9},
        replaces="PickUp", notes="Crouch, grab with both hands, two tugs, pops the crop out overhead rising onto the toes (feet stay down), admires it."))
    return out
