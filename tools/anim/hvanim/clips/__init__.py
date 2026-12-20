"""Clip registry. Each module exposes make(ctx) -> list[Clip]."""
import importlib
from ..poses import kaykit_pose

MODULES = ["tools_swing", "farm", "fishing", "locomotion", "emotes", "social", "npc_jobs"]


class Ctx:
    def __init__(self, rig, eng):
        self.rig, self.eng = rig, eng
        self.idle = kaykit_pose(rig, "Idle", 0)
        self.idle2h = kaykit_pose(rig, "2H_Melee_Idle", 0)


# Default hand shapes (engine.HANDS) where a clip doesn't key fingers itself. Tool grips are automatic ("fist").
FINGERS = {
    "eat": {"r": "hold"}, "drink": {"r": "hold"}, "fish_show": {"r": "hold"}, "plant_seed": {"r": "hold", "l": "cup"},
    "walk_carry": {"l": "flat", "r": "flat"}, "jog": {"l": "cup", "r": "cup"},
    "emote_wave": {"r": "open"}, "emote_clap": {"l": "flat", "r": "flat"}, "emote_shrug": {"l": "open", "r": "open"},
    "emote_yawn": {"l": "open", "r": "open"}, "emote_laugh": {"r": "flat", "l": "open"},
    "talk_1": {"l": "open", "r": "open"}, "talk_2": {"l": "open", "r": "open"}, "talk_4": {"r": "open"},
    "listen": {"l": "cup", "r": "cup"},
    "sit_bench_idle": {"l": "flat", "r": "flat"}, "sit_bench_down": {"l": "flat", "r": "flat"},
    "sit_bench_up": {"l": "flat", "r": "flat"}, "sit_ground_idle": {"l": "flat", "r": "flat"},
    "sit_ground_down": {"l": "flat", "r": "flat"}, "sit_ground_up": {"l": "flat", "r": "flat"},
    "cook_stir": {"r": "fist"}, "fish_reel": {"l": "hold"}, "harvest_pull": {"l": "fist", "r": "fist"},
    "craft_bench": {"l": "hold", "r": "fist"},
}


def build_all(rig, eng):
    ctx = Ctx(rig, eng)
    out = {}
    for m in MODULES:
        mod = importlib.import_module("hvanim.clips." + m)
        for c in mod.make(ctx):
            if not c.fingers and c.name in FINGERS:
                c.fingers = dict(FINGERS[c.name])
            out[c.name] = c
    return out
