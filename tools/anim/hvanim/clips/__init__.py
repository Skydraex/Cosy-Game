"""Clip registry. Each module exposes make(ctx) -> list[Clip]."""
import importlib
from ..poses import kaykit_pose

MODULES = ["tools_swing", "farm", "fishing", "locomotion", "emotes", "social"]


class Ctx:
    def __init__(self, rig, eng):
        self.rig, self.eng = rig, eng
        self.idle = kaykit_pose(rig, "Idle", 0)
        self.idle2h = kaykit_pose(rig, "2H_Melee_Idle", 0)


def build_all(rig, eng):
    ctx = Ctx(rig, eng)
    out = {}
    for m in MODULES:
        mod = importlib.import_module("hvanim.clips." + m)
        for c in mod.make(ctx):
            out[c.name] = c
    return out
