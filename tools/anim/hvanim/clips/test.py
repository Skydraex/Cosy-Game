from ..engine import Clip, Key, P, D, R, Hand, Tool, OnTool, Foot
from ..poses import merge, kaykit_pose


def make(c):
    out = []
    for i, a in enumerate(["Sit_Chair_Idle", "Sit_Floor_Idle", "Lie_Idle"]):
        p = kaykit_pose(c.rig, a, 0, with_feet=True)
        out.append(Clip("test_" + a, 1.0, [Key(0, p), Key(1.0, p)]))
    return out
