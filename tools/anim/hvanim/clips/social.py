"""NPC talk gestures, listening, nods; sitting (bench + ground); bed get-in / sleep / get-out; eat, drink;
crafting at a bench and stirring a pot."""
import math
from mathutils import Vector, Quaternion
from ..engine import Clip, Key, P, D, R, Hand, Tool, OnTool, Foot, reverse_keys
from ..poses import merge, kaykit_pose

FURN = "/home/claude/hearthvale/assets/kaykit/furniture/%s.gltf"
HIP_L = Hand(P(-0.30, 0.02, 0.64), D(0.2, 0.3, -1), D(-1, 0.1, 0.2))
HIP_R = Hand(P(0.30, 0.02, 0.64), D(-0.2, 0.3, -1), D(1, 0.1, 0.2))


def palm_up(side, pos, out=0.4):
    sx = 1 if side == "r" else -1
    return Hand(pos, D(sx * out, 0.8, 0.15), D(0, 0.15, -1))


# Side-saddle sit (armature space, KayKit units, relative to the floor-sit hips and the standing foot rest; tune here)
SIDE_SIT = {
    "hips_dz": -0.03,                    # hips height vs. the KayKit floor sit (seated on the folded legs' side)
    "hips_turn": 12.0,                   # pelvis turned a little to her right, toward the folded legs
    "foot_r": (-0.18, -0.12, 0.012),     # right foot: beside the right hip (x is scaled ~0.6, y ~2.4 onto the v2 body)
    "foot_l": (-0.62, -0.06, 0.012),     # left foot: tucked further right, a little behind (legs together)
    "foot_rot": (-55.0, -35.0, -70.0),   # feet lie on their outer side, soles toward the back-right
    "knee_l": (-0.35, 1.0, 0.1), "knee_r": (-0.2, 1.0, 0.1),   # knees point forward-left
    "hand_l": (-0.34, 0.04, 0.10),       # left hand on the ground by the left hip
    "hand_r": (-0.06, 0.26, 0.17),       # right hand resting ON the lap (AD r97: it hovered); height in metres (ground=True)
}


def make(c):
    out = []
    idle = c.idle
    rig = c.rig
    # ================================================================== talking
    tb = merge(idle, chest=R(fwd=2), head=R(fwd=-2, side=3), hips_loc=P(0, 0, -0.015))

    # talk_1: explaining, right palm-up offers twice, left hand relaxed
    t1a = merge(tb, chest=R(fwd=3, turn=-4), head=R(fwd=0, side=5, turn=-3),
                hand_r=palm_up("r", P(0.40, 0.36, 0.96)), elbow_r=P(0.8, -0.4, 0.6))
    t1b = merge(t1a, chest=R(fwd=1, turn=-2), head=R(fwd=-4, side=2), hand_r=palm_up("r", P(0.46, 0.30, 0.88), 0.7))
    t1c = merge(tb, chest=R(fwd=4, turn=4), head=R(fwd=2, side=-4, turn=6),
                hand_l=palm_up("l", P(-0.40, 0.34, 0.94)), elbow_l=P(-0.8, -0.4, 0.6))
    out.append(Clip("talk_1", 2.8, [
        Key(0.0, tb), Key(0.45, t1a, "out"), Key(0.8, t1b), Key(1.15, t1a), Key(1.7, t1c, "inout"), Key(2.3, tb),
    ], loop=True, notes="NPC talk loop: explaining with open-palm offers."))

    # talk_2: "it was THIS big" - both hands spread wide, then together
    wide = merge(tb, hips_loc=P(0, 0, 0.0), chest=R(fwd=-4), head=R(fwd=-6, side=0),
                 hand_r=Hand(P(0.52, 0.26, 1.00), D(0.3, 0.6, 0.6), D(0.9, -0.2, 0)),
                 hand_l=Hand(P(-0.52, 0.26, 1.00), D(-0.3, 0.6, 0.6), D(-0.9, -0.2, 0)),
                 elbow_r=P(1, -0.4, 0.6), elbow_l=P(-1, -0.4, 0.6))
    narrow = merge(tb, hips_loc=P(0, 0, -0.04), chest=R(fwd=6), head=R(fwd=4, side=6),
                   hand_r=Hand(P(0.12, 0.36, 0.90), D(-0.2, 0.7, 0.5), D(1, 0, 0)),
                   hand_l=Hand(P(-0.12, 0.36, 0.90), D(0.2, 0.7, 0.5), D(-1, 0, 0)))
    out.append(Clip("talk_2", 2.6, [
        Key(0.0, tb), Key(0.35, narrow, "inout", stop=True), Key(0.75, wide, "back", stop=True),
        Key(1.2, merge(wide, hips_loc=P(0, 0, -0.02), head=R(fwd=-2, side=-5)), "inout"),
        Key(1.7, narrow, "inout"), Key(2.2, tb, "inout"),
    ], loop=True, notes="NPC talk loop: animated storytelling, 'it was THIS big!'."))

    # talk_3: pointing off to the side ("over there, by the mill"), then back
    point = merge(tb, hips=R(turn=-6), chest=R(fwd=0, turn=-18, side=-3), head=R(fwd=-2, turn=-28, side=-4),
                  hand_r=Hand(P(-0.10, 0.62, 1.10), D(-0.6, 0.8, 0.15), D(0, 0, 1)), elbow_r=P(0.6, -0.3, 0.8),
                  hand_l=HIP_L, fingers_r="point")
    point2 = merge(point, hand_r=Hand(P(-0.12, 0.62, 1.14), D(-0.6, 0.8, 0.2), D(0, 0, 1)), head=R(fwd=-4, turn=-24, side=-2))
    back = merge(tb, chest=R(fwd=3, turn=4), head=R(fwd=2, side=5, turn=6),
                 hand_r=palm_up("r", P(0.30, 0.34, 0.82)), hand_l=HIP_L)
    out.append(Clip("talk_3", 3.0, [
        Key(0.0, tb), Key(0.25, merge(tb, chest=R(fwd=4, turn=6), head=R(fwd=2)), "inout"),
        Key(0.6, point, "out", stop=True), Key(0.9, point2, "inout"), Key(1.2, point, "inout"),
        Key(1.7, back, "inout"), Key(2.4, tb, "inout"),
    ], loop=True, notes="NPC talk loop: points off to the side, then turns back to you."))

    # talk_4: hands on hips, sassy head bobs, one hand flicks out
    hh = merge(tb, hips=R(side=4), chest=R(fwd=-3, side=-4), head=R(fwd=-4, side=8, turn=4),
               hips_loc=P(-0.03, 0, -0.02), hand_l=HIP_L, hand_r=HIP_R)
    hh2 = merge(hh, head=R(fwd=-2, side=-8, turn=-4), chest=R(fwd=-2, side=2), hips_loc=P(0.02, 0, -0.02))
    flick = merge(hh, chest=R(fwd=2, turn=-6), head=R(fwd=0, side=6, turn=-8),
                  hand_r=Hand(P(0.46, 0.30, 0.98), D(0.6, 0.6, 0.3), D(0.1, -0.3, 1)), elbow_r=P(1, -0.4, 0.6))
    out.append(Clip("talk_4", 2.8, [
        Key(0.0, hh), Key(0.4, hh2, "inout"), Key(0.8, hh, "inout"), Key(1.3, flick, "back", stop=True),
        Key(1.8, merge(flick, head=R(fwd=2, side=8, turn=-4)), "inout"), Key(2.3, hh2, "inout"),
    ], loop=True, notes="NPC talk loop: hands on hips, sassy head bobs, a hand flick for emphasis."))

    # listen: clasped hands, weight shift, little nod
    clasp_r = Hand(P(0.06, 0.30, 0.64), D(-0.8, 0.3, -0.4), D(0, 1, 0))
    clasp_l = Hand(P(-0.06, 0.30, 0.64), D(0.8, 0.3, -0.4), D(0, 1, 0))
    l1 = merge(idle, hips_loc=P(-0.02, 0, -0.02), hips=R(side=3), chest=R(fwd=2, side=-2), head=R(fwd=2, side=6, turn=3),
               hand_r=clasp_r, hand_l=clasp_l)
    l2 = merge(l1, head=R(fwd=8, side=6, turn=3))
    l3 = merge(l1, hips_loc=P(0.02, 0, -0.02), hips=R(side=-3), chest=R(fwd=2, side=2), head=R(fwd=0, side=-4, turn=-3))
    out.append(Clip("listen", 3.6, [
        Key(0.0, l1), Key(0.9, l1), Key(1.1, l2, "inout"), Key(1.3, l1, "inout"), Key(2.2, l3, "inout"), Key(3.0, l3),
    ], loop=True, notes="NPC listen loop: hands clasped, weight shift, small attentive nod."))

    # nod
    n0 = merge(idle, head=R(fwd=0, side=3))
    nd = merge(idle, head=R(fwd=16, side=3), chest=R(fwd=3), hips_loc=P(0, 0, -0.02))
    nu = merge(idle, head=R(fwd=-6, side=3))
    out.append(Clip("nod", 1.1, [
        Key(0.0, n0, stop=True), Key(0.18, nu, "inout"), Key(0.36, nd, "inout"), Key(0.54, nu, "inout"),
        Key(0.72, merge(nd, head=R(fwd=12, side=3)), "inout"), Key(1.1, n0, "inout", stop=True),
    ], notes="Two friendly nods ('yes!')."))

    # talk_laugh: giggle behind a hand
    giggle = merge(idle, chest=R(fwd=6, turn=-6), head=R(fwd=8, side=-8, turn=-6), hips_loc=P(0, 0, -0.03),
                   hand_r=Hand(P(0.06, 0.40, 1.30), D(-0.6, 0.2, 0.7), D(0.2, 1, 0.1), face=True), elbow_r=P(0.7, -0.2, 0.6),
                   hand_l=Hand(P(-0.10, 0.28, 0.80), D(0.6, 0.4, -0.2), D(-0.2, 1, 0)))
    keys = [Key(0.0, idle, stop=True), Key(0.3, giggle, "out")]
    for i in range(5):
        a = 1 if i % 2 == 0 else -1
        keys.append(Key(0.3 + 0.13 * (i + 1), merge(giggle, chest=R(fwd=6 + 3 * a, turn=-6), head=R(fwd=8 + 4 * a, side=-8, turn=-6),
                                                    hips_loc=P(0, 0, -0.03 - 0.012 * (a + 1))), "inout"))
    keys.append(Key(1.7, idle, "inout", stop=True))
    out.append(Clip("talk_laugh", 1.7, keys, notes="Giggle behind a hand with shaking shoulders."))

    # ================================================================== sitting on a bench / chair (seat ~0.5 m)
    sc = kaykit_pose(rig, "Sit_Chair_Idle", 0, with_feet=True)
    hl = Vector(sc["hips_loc"])
    seat_y = hl.y  # how far back the hips sit (armature y)
    seat_hand = lambda sx, f=0.0: Hand(Vector((sx * 0.30, seat_y - 0.02 - f, 0.53)), D(sx * 0.1, 0.5, -1), D(sx * 1, 0, 0.2),
                                       world=True)
    sit = merge(sc, hand_r=seat_hand(-1), hand_l=seat_hand(1), legik=0.0, _seated=True)
    del sit["foot_l"], sit["foot_r"]
    def legs(sw):
        return {"upperleg.l": R(fwd=-80 - 6 * sw), "lowerleg.l": R(fwd=70 + 22 * sw), "foot.l": R(fwd=-10 + 10 * sw),
                "upperleg.r": R(fwd=-80 + 6 * sw), "lowerleg.r": R(fwd=70 - 22 * sw), "foot.r": R(fwd=-10 - 10 * sw)}
    s0 = merge(sit, legs(0), chest=R(fwd=4), head=R(fwd=2))
    s1 = merge(sit, legs(1), chest=R(fwd=3, side=2), head=R(fwd=0, side=5, turn=8), hips_loc=hl + P(0, 0, 0.005))
    s2 = merge(sit, legs(-1), chest=R(fwd=3, side=-2), head=R(fwd=4, side=-4, turn=-6))
    s3 = merge(sit, legs(0.6), chest=R(fwd=-3), head=R(fwd=-10, side=2, turn=14),
               hand_r=seat_hand(-1, 0.08), hand_l=seat_hand(1, 0.08))
    out.append(Clip("sit_bench_idle", 4.8, [
        Key(0.0, s0), Key(0.6, s1), Key(1.2, s2), Key(1.8, s1), Key(2.4, s0), Key(3.3, s3), Key(4.1, s0),
    ], loop=True, props=[(FURN % "chair_stool", (0, seat_y, 0), 0)], replaces="Sit_Chair_Idle", notes="Loop: seated on a bench/chair (seat 0.5 m, same placement as Sit_Chair_Idle), "
                                                       "legs swinging, hands on the seat, looking around."))
    # ------------------------------------------------------------------ seated at a table (Props & Housing / AD round 46)
    # Chair seat 0.46 m, table top 0.76 m: forearms rest on the top, hands loosely together in front, feet tucked
    # under the chair (no leg swing: it clipped the chair back). World-fixed hands, so every build reaches the same table.
    def table_hand(sx, f=0.0, u=0.0, inw=0.0):
        return Hand(Vector((sx * (0.15 - inw), seat_y - 0.40 - f, 0.775 + u)), D(sx * 0.35, 1.0, 0.0), D(0, 0.05, 1), world=True)
    tucked = {"upperleg.l": R(fwd=-84), "lowerleg.l": R(fwd=98), "foot.l": R(fwd=-6),
              "upperleg.r": R(fwd=-82), "lowerleg.r": R(fwd=92), "foot.r": R(fwd=-4)}
    def at_table(lean, head, hr=None, hl_=None):
        d = merge(sit, tucked, hips_loc=hl + P(0, 0, -0.04), spine=R(fwd=4 + lean * 0.4), chest=R(fwd=8 + lean), head=head,
                  hand_r=hr or table_hand(-1), hand_l=hl_ or table_hand(1),
                  elbow_r=P(0.8, 0.1, 0.5), elbow_l=P(-0.8, 0.1, 0.5))
        return d
    t0 = at_table(0, R(fwd=-6))
    t1 = at_table(2, R(fwd=-2, turn=14, side=3))
    t2 = at_table(1, R(fwd=4, turn=-4), hr=table_hand(-1, 0.02, 0.025))          # a finger tap: the hand lifts and settles
    t3 = at_table(-2, R(fwd=-8, turn=-12, side=-3), hl_=table_hand(1, -0.03, 0.0, 0.04))
    out.append(Clip("sit_table_idle", 6.0, [
        Key(0.0, t0, stop=True), Key(1.4, t1, "inout", stop=True), Key(2.6, t0, "inout"), Key(2.85, t2, "out"),
        Key(3.1, t0, "in"), Key(3.3, t2, "out"), Key(3.6, t0, "in", stop=True), Key(4.8, t3, "inout", stop=True),
    ], loop=True, props=[(FURN % "chair_stool", (0, seat_y, 0), 0)], replaces="", fingers={"l": "relaxed", "r": "relaxed"},
        notes="Loop: seated at a table (seat 0.46 m, top 0.76 m), forearms resting on the top about 0.4 m in front of the "
              "hips, feet tucked under the chair; looks around, taps a finger twice. Same placement as sit_bench_idle."))

    stand = merge(idle, legik=1.0)
    pre = merge(idle, legik=1.0, hips_loc=P(0, 0, -0.06), chest=R(fwd=8), head=R(fwd=8, turn=-20),
                hand_r=Hand(P(0.34, -0.08, 0.64), D(0.1, -0.3, -1), D(1, 0, 0)), hand_l=Hand(P(-0.34, -0.08, 0.64), D(-0.1, -0.3, -1), D(-1, 0, 0)))
    plop = merge(s0, hips_loc=hl + P(0, 0, -0.04), chest=R(fwd=8), head=R(fwd=8), legs_=None)
    del plop["legs_"]
    plop.update(legs(-0.6))
    reb = merge(s0, hips_loc=hl + P(0, 0, 0.015), chest=R(fwd=-2), head=R(fwd=-4))
    reb.update(legs(0.5))
    down_keys = [Key(0.0, stand, stop=True), Key(0.28, pre, "inout", stop=True),
                 Key(0.55, merge(plop, legik=0.0), "in", stop=True), Key(0.72, reb, "out"), Key(1.0, s0, "inout", stop=True)]
    out.append(Clip("sit_bench_down", 1.0, down_keys, props=[(FURN % "chair_stool", (0, seat_y, 0), 0)], replaces="Sit_Chair_Down",
                    notes="Glance back, reach for the seat, plop down with a bounce. Ends in sit_bench_idle.",
                    events={"seated": 0.55}))
    upk = [Key(0.0, s0, stop=True),
           Key(0.25, merge(s0, chest=R(fwd=18), head=R(fwd=-6), hand_r=seat_hand(-1, -0.05), hand_l=seat_hand(1, -0.05),
                           hips_loc=hl + P(0, 0.04, -0.01)), "inout", stop=True),
           Key(0.5, merge(idle, legik=1.0, hips_loc=P(0, 0.02, 0.03), chest=R(fwd=-4), head=R(fwd=-4)), "out", stop=True),
           Key(0.8, stand, "inout", stop=True)]
    out.append(Clip("sit_bench_up", 0.8, upk, props=[(FURN % "chair_stool", (0, seat_y, 0), 0)], replaces="Sit_Chair_StandUp", notes="Lean, push off the seat, hop up to standing."))

    # ================================================================== sitting on the ground
    sf = kaykit_pose(rig, "Sit_Floor_Idle", 0, with_feet=True)
    fl = Vector(sf["hips_loc"])
    gh = lambda sx, f: Hand(Vector((sx * 0.30, fl.y + 0.22 + f, 0.10)), D(sx * 0.3, 0.7, -0.6), D(sx * 0.5, -0.3, 0.8))
    # Emotes / AD rounds 78 + 81: a cozy sit. Knees drawn up together, arms wrapped round the shins, leaning in over them
    # (never splayed legs or leaning back on straight arms). Masculine bodies get BodyTypes' wider-stance tune on top.
    tuck = {"foot_l": Foot(Vector(sf["foot_l"].off) + P(0.08, -0.22, -0.035), R(fwd=-6, turn=6)),
            "foot_r": Foot(Vector(sf["foot_r"].off) + P(-0.06, -0.30, -0.035), R(fwd=-6, turn=-6)),
            "knee_l": P(0.10, 0.6, 1.0), "knee_r": P(-0.10, 0.6, 1.0)}
    hug_r = Hand(P(0.08, 0.36, 0.46), D(-0.85, 0.1, -0.35), D(0.1, 1, 0.2))
    hug_l = Hand(P(-0.08, 0.38, 0.49), D(0.85, 0.1, -0.35), D(-0.1, 1, 0.2))
    g0 = merge(sf, tuck, _seated=True, hips_loc=fl + P(0, 0, -0.02), hips=R(fwd=-2), spine=R(fwd=8), chest=R(fwd=10), head=R(fwd=-6, side=4),
               hand_r=hug_r, hand_l=hug_l, elbow_r=P(1.0, 0.2, -0.3), elbow_l=P(-1.0, 0.2, -0.3),
               fingers_r="cup", fingers_l="cup")
    g1 = merge(g0, head=R(fwd=-4, side=12, turn=10), chest=R(fwd=9, side=2, turn=4))           # rests the cheek, gazes off
    g2 = merge(g0, head=R(fwd=-10, side=-5, turn=-12), chest=R(fwd=8, side=-2, turn=-3),
               foot_r=Foot(Vector(sf["foot_r"].off) + P(-0.06, -0.30, -0.015), R(fwd=-2, turn=-6)))   # toe tap
    g3 = merge(g0, head=R(fwd=-16, side=2), chest=R(fwd=6), spine=R(fwd=6))                   # looks up at the sky
    out.append(Clip("sit_ground_idle", 5.0, [
        Key(0.0, g0), Key(1.0, g1), Key(2.0, g0), Key(3.0, g2), Key(4.0, g3),
    ], loop=True, replaces="Sit_Floor_Idle", notes="Loop: cozy sit on the grass, knees drawn up and hugged, cheek rest, toe tap, a look at the sky."))
    gpre = merge(idle, hips_loc=P(0, -0.02, -0.12), chest=R(fwd=10), head=R(fwd=6),
                 hand_r=Hand(P(0.30, -0.02, 0.50), D(0.1, -0.2, -1), D(1, 0, 0)), hand_l=Hand(P(-0.30, -0.02, 0.50), D(-0.1, -0.2, -1), D(-1, 0, 0)))
    gplop = merge(g0, hips_loc=fl + P(0, 0, -0.02), chest=R(fwd=8), head=R(fwd=8))
    # Emotes / AD round 85: sit down via one knee (no sumo squat): weight shifts onto the left leg, the right foot steps
    # back, the body lowers onto the right knee with a hand reaching to the ground, then sits round to the side and
    # tucks into the hugged-knees idle.
    from .emote_wheel import idle_stand
    N0 = idle_stand(c, -1.0)
    stepback = merge(N0, hips_loc=P(-0.03, -0.05, -0.06), hips=R(fwd=4, side=3), chest=R(fwd=8), head=R(fwd=10, side=-4),
                     foot_r=Foot(P(0.02, -0.26, 0.02), R(fwd=-20)), knee_l=P(-0.3, 1.0, 0.45), knee_r=P(0.3, 0.9, 0.3),
                     hand_r=Hand(P(0.30, 0.0, 0.62), D(0.1, 0.1, -1), D(1, 0, 0)), hand_l=Hand(P(-0.22, 0.18, 0.62), D(0.1, 0.6, -0.8), D(-0.8, 0, 0.5)))
    kneel = merge(N0, hips_loc=P(0.0, -0.08, -0.24), hips=R(fwd=-2, turn=6), spine=R(fwd=8), chest=R(fwd=12, turn=-6), head=R(fwd=8, side=-6),
                  foot_l=Foot(P(-0.02, 0.14, 0.0), R(turn=-6)), foot_r=Foot(P(0.02, -0.26, 0.03), R(fwd=-70)),
                  knee_l=P(-0.25, 1.0, 0.5), knee_r=P(0.2, 0.9, -0.2),
                  hand_l=Hand(P(-0.12, 0.30, 0.42), D(0.1, 0.5, -0.8), D(-0.3, 0.8, 0.5)),          # on the left knee
                  hand_r=Hand(P(0.40, -0.06, 0.20), D(0.1, 0.1, -1), D(0.9, 0, 0.3), ground=True))  # reaching for the ground
    side_sit = merge(g0, hips_loc=fl + P(0.03, 0.0, 0.015), hips=R(fwd=-6, side=3), spine=R(fwd=2), chest=R(fwd=4, side=4),
                     head=R(fwd=-2, side=6), hand_r=Hand(Vector((-0.22, fl.y + 0.12, 0.16)), D(-0.3, 0.7, -0.6), D(-0.5, -0.3, 0.8)), fingers_r="flat")
    out.append(Clip("sit_ground_down", 1.6, [
        Key(0.0, N0, stop=True), Key(0.34, stepback, "inout", stop=True), Key(0.72, kneel, "inout", stop=True),
        Key(1.02, side_sit, "in", stop=True), Key(1.22, merge(side_sit, hips_loc=fl + P(0.015, 0.0, -0.01)), "out"),
        Key(1.6, g0, "inout", stop=True),
    ], replaces="Sit_Floor_Down", notes="Step back, lower onto one knee with a hand to the ground, sit round to the side, "
       "tuck into the hugged-knees idle.", events={"seated": round(1.02 / 1.6, 4)}))
    out.append(Clip("sit_ground_up", 1.1, [
        Key(0.0, g0, stop=True),
        Key(0.3, merge(g0, chest=R(fwd=22), head=R(fwd=-4), hand_r=gh(-1, 0.12), hand_l=gh(1, 0.12)), "inout", stop=True),
        Key(0.65, merge(gpre, hips_loc=P(0, 0.0, -0.10)), "out", stop=True),
        Key(0.85, merge(idle, hips_loc=P(0, 0, 0.02), chest=R(fwd=-4)), "out"),
        Key(1.1, idle, "inout", stop=True),
    ], replaces="Sit_Floor_StandUp", notes="Rock forward onto the hands and pop back up."))

    # ================================================================== side-saddle floor sit (owner/AD r96: skirt outfits)
    # "Yokozuwari": sitting on the ground with both legs bent and folded together to her RIGHT, knees pointing forward-left,
    # weight on the left hip with the left hand on the ground beside it, right hand resting on the lap, head tilted. Cozy and
    # cute, legs together so long skirts drape over them (Wardrobe drapes the skirts on this pose). Same placement and seat
    # height as sit_ground_* (KayKit Sit_Floor_*), so the player's floor sit just picks these clips for skirt outfits.
    SS = SIDE_SIT
    def side_pose(lean=1.0, tilt=1.0, breathe=0.0):
        hl = fl + Vector((0.0, 0.0, SS["hips_dz"] + breathe))
        ft_r = Foot(Vector(SS["foot_r"]), R(fwd=SS["foot_rot"][0], side=SS["foot_rot"][1], turn=SS["foot_rot"][2]))
        ft_l = Foot(Vector(SS["foot_l"]), R(fwd=SS["foot_rot"][0], side=SS["foot_rot"][1], turn=SS["foot_rot"][2]))
        return merge(sf, _seated=True, hips_loc=hl, foot_r=ft_r, foot_l=ft_l,
                     knee_l=P(*SS["knee_l"]), knee_r=P(*SS["knee_r"]),
                     hips=R(fwd=-4, side=-6 * lean, turn=SS["hips_turn"]), spine=R(fwd=4, side=-3 * lean),
                     chest=R(fwd=4, side=-4 * lean, turn=-SS["hips_turn"] * 0.6),
                     head=R(fwd=-4, side=10 * tilt, turn=-6 * tilt),
                     hand_l=Hand(P(*SS["hand_l"]), D(-0.2, 0.5, -0.85), D(-0.3, -0.2, 0.9), ground=True),
                     hand_r=Hand(P(*SS["hand_r"]), D(-0.75, 0.5, -0.25), D(0.05, 0.1, 1.0), ground=True),
                     elbow_l=P(-0.8, -0.6, 0.6), elbow_r=P(0.8, -0.2, 0.5), fingers_l="flat", fingers_r="relaxed")
    s_a = side_pose()
    s_b = side_pose(1.15, 1.3, 0.004)                    # leans a touch more, bigger head tilt (moving hold)
    s_c = merge(side_pose(0.9, -0.4), head=R(fwd=-12, side=-4, turn=10))    # glances up and the other way
    out.append(Clip("sit_side_idle", 6.0, [
        Key(0.0, s_a), Key(1.8, s_b, "inout"), Key(3.2, s_a, "inout"), Key(4.4, s_c, "inout"),
    ], loop=True, replaces="", fingers={"l": "flat", "r": "relaxed"},
        notes="Loop: side-saddle floor sit (legs together folded to her right, left hand on the ground, right hand on the lap, "
              "head tilt). For skirt outfits. Placement as sit_ground_idle."))
    # enter: step the right foot back, kneel on both knees (legs together), then settle the hips down to the LEFT of the
    # feet (anime timing: a quick dip, a soft plop, a little settle)
    kneel2 = merge(N0, hips_loc=P(0.0, -0.04, -0.13), hips=R(fwd=-4), spine=R(fwd=6), chest=R(fwd=8), head=R(fwd=6, side=4),
                   foot_l=Foot(P(0.0, -0.18, 0.02), R(fwd=-70)), foot_r=Foot(P(0.0, -0.20, 0.02), R(fwd=-70)),
                   knee_l=P(-0.1, 1.0, -0.2), knee_r=P(0.1, 1.0, -0.2),
                   hand_l=Hand(P(-0.20, 0.30, 0.40), D(0.2, 0.6, -0.8), D(-0.3, 0.8, 0.5)),
                   hand_r=Hand(P(0.20, 0.30, 0.40), D(-0.2, 0.6, -0.8), D(0.3, 0.8, 0.5)))
    lower = merge(side_pose(0.6, 0.3), hips_loc=fl + Vector((0.0, 0.0, SS["hips_dz"] + 0.05)), chest=R(fwd=10), head=R(fwd=6))
    out.append(Clip("sit_side_down", 1.5, [
        Key(0.0, N0, stop=True), Key(0.32, stepback, "inout", stop=True), Key(0.68, kneel2, "inout", stop=True),
        Key(1.0, lower, "in", stop=True), Key(1.18, merge(side_pose(1.1, 1.2), hips_loc=fl + Vector((0.0, 0.0, SS["hips_dz"] - 0.012))), "out"),
        Key(1.5, s_a, "inout", stop=True),
    ], replaces="", events={"seated": round(1.0 / 1.5, 4)}, fingers={"l": "flat", "r": "relaxed"},
        notes="Step back, kneel with the legs together, settle the hips down beside the feet into sit_side_idle."))
    out.append(Clip("sit_side_up", 1.2, [
        Key(0.0, s_a, stop=True),
        Key(0.3, merge(lower, chest=R(fwd=16), head=R(fwd=-2), hand_r=Hand(P(0.26, 0.20, 0.16), D(0.1, 0.5, -0.85), D(0.3, -0.2, 0.9), ground=True)), "inout", stop=True),
        Key(0.62, kneel2, "out", stop=True),
        Key(0.9, merge(idle, hips_loc=P(0, -0.02, -0.04), chest=R(fwd=4)), "out"),
        Key(1.2, idle, "inout", stop=True),
    ], replaces="", fingers={"l": "flat", "r": "relaxed"}, notes="Push up onto both knees, rise to standing (no hop)."))

    # ================================================================== bed: get in / sleep / get out
    # Convention: stand on the floor beside the bed's long side, BACK to the bed (like sitting on a chair).
    # The sleeper ends lying on their back along the bed, hips 0.70 m behind the start point at mattress
    # height 0.55 m, head towards the character's LEFT.
    H = 0.406
    lie_rot = R(fwd=-88, turn=90)
    q_lie = lie_rot.quat()
    hips_rest = Vector((0, 0, H))
    lie_loc = P(0, -0.80, 0.30)
    def lying(pos, fingers, back):
        """Hand given in standing body space -> lying world space (spine/chest assumed near rest)."""
        p = hips_rest + lie_loc + q_lie @ (Vector(pos) - hips_rest)
        return Hand(p, q_lie @ Vector(fingers), q_lie @ Vector(back))
    straight = {"upperleg.l": R(fwd=-4, side=-3), "lowerleg.l": R(fwd=4), "foot.l": R(fwd=-20),
                "upperleg.r": R(fwd=-2, side=3), "lowerleg.r": R(fwd=6), "foot.r": R(fwd=-24)}
    def sleep_pose(breath, turn):
        d = merge(idle, straight, legik=0.0, _seated=True, hips=lie_rot, hips_loc=lie_loc, spine=R(fwd=-breath), chest=R(fwd=-2 * breath),
                  head=R(fwd=-6, turn=turn, side=4),
                  hand_r=lying(P(0.16, 0.26, 0.78 + 0.01 * breath), D(-0.9, 0.2, 0.1), D(0, 1, 0.2)),
                  hand_l=lying(P(-0.36, 0.0, 1.30), D(-0.2, 0.2, 1), D(0, 1, 0)),
                  elbow_r=lying(P(0.7, -0.2, 0.9), D(0, 0, 1), D(0, 1, 0)).pos,
                  elbow_l=lying(P(-0.9, -0.4, 1.2), D(0, 0, 1), D(0, 1, 0)).pos)
        return d
    sl0 = sleep_pose(0, 22)
    sl1 = sleep_pose(2.5, 24)
    sl2 = sleep_pose(0.5, 18)
    out.append(Clip("bed_sleep", 4.4, [
        Key(0.0, sl0), Key(1.3, sl1), Key(2.4, sl0), Key(3.0, sl2), Key(3.5, sl1), Key(3.9, sl0),
    ], loop=True, props=[(FURN % "bed_single_A", (-0.2, 0.85, 0), -90)], replaces="Lie_Idle", notes="Loop: asleep on the back, slow breathing, head turned on the pillow. "
                                             "See README for bed placement convention."))
    edge_loc = P(0, -0.30, 0.17)
    edge = merge(idle, legik=0.0, _seated=True, hips_loc=edge_loc, chest=R(fwd=4), head=R(fwd=2),
                 hand_r=Hand(edge_loc + P(0.30, 0.02, 0.56), D(0.1, 0.5, -1), D(1, 0, 0.2)),
                 hand_l=Hand(edge_loc + P(-0.30, 0.02, 0.56), D(-0.1, 0.5, -1), D(-1, 0, 0.2)))
    edge.update(legs(0))
    swing = merge(edge, hips=R(fwd=-45, turn=45), hips_loc=P(0, -0.55, 0.24), chest=R(fwd=6), head=R(fwd=10, turn=10),
                  hand_l=Hand(P(-0.30, -0.5, 0.62), D(-0.1, 0.0, -1), D(-1, 0, 0.2)),
                  hand_r=Hand(P(0.22, -0.40, 0.66), D(0.1, 0.0, -1), D(1, 0, 0.2)))
    swing.update({"upperleg.l": R(fwd=-70), "lowerleg.l": R(fwd=40), "upperleg.r": R(fwd=-75), "lowerleg.r": R(fwd=35)})
    flop = merge(sleep_pose(0, 6), hips_loc=lie_loc + P(0, 0, -0.03), head=R(fwd=-10, turn=6))
    get_in = [Key(0.0, stand, stop=True), Key(0.3, pre, "inout", stop=True),
              Key(0.7, merge(edge, hips_loc=edge_loc + P(0, 0, -0.03)), "in", stop=True),
              Key(0.9, edge, "out", stop=True),
              Key(1.4, swing, "inout"),
              Key(1.75, flop, "out", stop=True),
              Key(2.0, merge(sleep_pose(0, 10), hips_loc=lie_loc + P(0, 0, 0.01)), "inout"),
              Key(2.4, sl0, "inout", stop=True)]
    out.append(Clip("bed_get_in", 2.4, get_in, props=[(FURN % "bed_single_A", (-0.2, 0.85, 0), -90)], replaces="Lie_Down",
                    notes="Sit on the bed edge, swing the legs up and flop onto the pillow. Ends in bed_sleep.",
                    events={"on_bed": 0.7 / 2.4}))
    out.append(Clip("bed_get_out", 2.2, reverse_keys(get_in, 2.4)[:], props=[(FURN % "bed_single_A", (-0.2, 0.85, 0), -90)], replaces="Lie_StandUp",
                    notes="Reverse of bed_get_in with a stretch: sit up, swing legs down, hop off the bed."))
    out[-1].keys = [Key(k.t * 2.2 / 2.4, k.pose, k.ease, k.stop) for k in out[-1].keys]

    # ================================================================== eat / drink (held item in the right hand)
    low = merge(idle, hand_r=Hand(P(0.22, 0.34, 0.80), D(-0.3, 0.6, 0.5), D(0.7, -0.4, 0.5)), head=R(fwd=6))
    mouth = merge(idle, chest=R(fwd=-3), head=R(fwd=-4), hand_r=Hand(P(0.10, 0.40, 1.26), D(-0.6, 0.4, 0.6), D(0.6, -0.4, 0.6), face=True),
                  elbow_r=P(0.8, -0.2, 0.6))
    bite = merge(mouth, chest=R(fwd=3), head=R(fwd=10), hips_loc=P(0, 0.01, -0.02),
                 hand_r=Hand(P(0.10, 0.42, 1.22), D(-0.6, 0.4, 0.6), D(0.6, -0.4, 0.6), face=True))
    chewa = merge(idle, head=R(fwd=2, side=6), chest=R(fwd=0, side=2), hand_r=Hand(P(0.20, 0.36, 0.98), D(-0.4, 0.5, 0.6), D(0.7, -0.4, 0.4)),
                  hand_l=Hand(P(-0.16, 0.30, 0.78), D(0.5, 0.4, -0.4), D(-0.3, 1, 0)))
    chewb = merge(chewa, head=R(fwd=6, side=-6), chest=R(fwd=2, side=-2), hips_loc=P(0, 0, -0.02))
    yum = merge(chewa, head=R(fwd=-10, side=10), chest=R(fwd=-6), hips_loc=P(0, 0, 0.01),
                foot_l=Foot(P(0, 0, 0.03), R(fwd=-20)))
    out.append(Clip("eat", 2.2, [
        Key(0.0, low, stop=True), Key(0.32, mouth, "inout", stop=True), Key(0.45, bite, "in", stop=True),
        Key(0.62, chewa, "out"), Key(0.82, chewb, "inout"), Key(1.02, chewa, "inout"), Key(1.22, chewb, "inout"),
        Key(1.55, yum, "back", stop=True), Key(2.2, low, "inout", stop=True),
    ], tool="", impact=0.45 / 2.2, events={"bite": 0.45 / 2.2}, replaces="Use_Item",
        notes="Lift the food, chomp, happy chewing wiggle, 'mmm!' tummy pat with a little heel lift."))
    sip = merge(idle, chest=R(fwd=-6), spine=R(fwd=-3), head=R(fwd=-16),
                hand_r=Hand(P(0.10, 0.36, 1.32), D(-0.7, 0.5, 0.2), D(0.3, -0.2, 0.9), face=True), elbow_r=P(0.9, -0.2, 0.9),
                hand_l=Hand(P(-0.16, 0.28, 0.80), D(0.6, 0.4, -0.2), D(-0.3, 1, 0)))
    gulp = merge(sip, head=R(fwd=-20), hips_loc=P(0, 0, -0.015))
    ahh = merge(idle, chest=R(fwd=-8), head=R(fwd=-12, side=8), hips_loc=P(0, -0.01, 0.0),
                hand_r=Hand(P(0.30, 0.30, 0.92), D(-0.2, 0.6, 0.6), D(0.7, -0.5, 0.3)),
                hand_l=Hand(P(-0.14, 0.26, 0.80), D(0.6, 0.4, -0.2), D(-0.3, 1, 0)))
    out.append(Clip("drink", 2.3, [
        Key(0.0, low, stop=True), Key(0.38, sip, "inout", stop=True), Key(0.6, gulp, "inout"), Key(0.8, sip, "inout"),
        Key(1.0, gulp, "inout"), Key(1.2, sip, "inout"), Key(1.55, ahh, "back", stop=True), Key(2.3, low, "inout", stop=True),
    ], tool="", impact=0.38 / 2.3, events={"sip": 0.38 / 2.3}, replaces="",
        notes="Mug up, head back, three gulps, refreshed 'ahh!'."))

    # ================================================================== crafting at a bench (work surface ~0.9 m)
    wb = merge(idle, chest=R(fwd=8), spine=R(fwd=3), head=R(fwd=10), hips_loc=P(0, 0.02, -0.03))
    hold_l = Hand(P(-0.10, 0.42, 0.90), D(0.4, 0.8, -0.3), D(0, 0.3, 1))
    c_up = merge(wb, hand_l=hold_l, hand_r=Hand(P(0.20, 0.38, 1.10), D(-0.3, 0.7, 0.2), D(0.3, 0, 1)), chest=R(fwd=6, turn=4))
    c_dn = merge(wb, hand_l=hold_l, hand_r=Hand(P(0.10, 0.44, 0.92), D(-0.3, 0.8, -0.3), D(0.3, 0.2, 1)), chest=R(fwd=10, turn=2),
                 hips_loc=P(0, 0.02, -0.04))
    twist_a = merge(wb, hand_r=Hand(P(0.10, 0.44, 0.94), D(-0.5, 0.8, 0), D(0, -0.2, 1)),
                    hand_l=Hand(P(-0.08, 0.44, 0.94), D(0.5, 0.8, 0), D(0, -0.2, 1)), head=R(fwd=12, side=6))
    twist_b = merge(twist_a, hand_r=Hand(P(0.10, 0.44, 0.96), D(-0.5, 0.8, 0.3), D(0.6, -0.2, 0.8)),
                    hand_l=Hand(P(-0.08, 0.44, 0.92), D(0.5, 0.8, -0.3), D(-0.6, -0.2, 0.8)), head=R(fwd=12, side=-4))
    look = merge(wb, chest=R(fwd=2), head=R(fwd=0, side=8, turn=-6),
                 hand_r=Hand(P(0.14, 0.40, 1.02), D(-0.3, 0.6, 0.6), D(0.6, -0.5, 0.4)), hand_l=hold_l)
    out.append(Clip("craft_bench", 3.2, [
        Key(0.0, c_up, stop=True), Key(0.16, c_dn, "in", stop=True), Key(0.42, c_up, "out", stop=True),
        Key(0.58, c_dn, "in", stop=True), Key(0.84, c_up, "out", stop=True), Key(1.0, c_dn, "in", stop=True),
        Key(1.4, twist_a, "inout"), Key(1.65, twist_b, "inout"), Key(1.9, twist_a, "inout"), Key(2.15, twist_b, "inout"),
        Key(2.6, look, "inout", stop=True), Key(3.0, c_up, "inout"),
    ], loop=True, impact=0.16 / 3.2, events={"tap1": 0.16 / 3.2, "tap2": 0.58 / 3.2, "tap3": 1.0 / 3.2},
        replaces="Interact", notes="Loop at a workbench: three taps, fiddly two-hand twisting, holds it up to inspect."))

    # ================================================================== stirring a cooking pot (pot rim ~0.75 m)
    keys = []
    n = 8
    for i in range(n):
        a = 2 * math.pi * i / n
        hp = P(0.10 + 0.10 * math.cos(a), 0.40 + 0.08 * math.sin(a), 0.92 + 0.015 * math.sin(2 * a))
        keys.append(Key(1.2 * i / n, merge(idle, chest=R(fwd=8, turn=-4 * math.cos(a), side=2 * math.sin(a)),
                                           spine=R(fwd=3), head=R(fwd=10 + 2 * math.sin(2 * a), side=4 * math.cos(a)),
                                           hips_loc=P(0.012 * math.cos(a), 0.02, -0.04 + 0.01 * math.sin(2 * a)),
                                           hips=R(turn=3 * math.cos(a)),
                                           hand_r=Hand(hp, D(-0.4, 0.4, -0.8), D(0.6, 0.6, 0.4)),
                                           hand_l=HIP_L)))
    out.append(Clip("cook_stir", 1.2, keys, loop=True, replaces="",
                    notes="Loop: stirring a pot in front (spoon/ladle in the right hand, optional), hand on hip, swaying."))
    return out
