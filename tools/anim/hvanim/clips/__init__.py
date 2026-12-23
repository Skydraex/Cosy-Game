"""Clip registry. Each module exposes make(ctx) -> list[Clip]."""
import importlib
from ..poses import kaykit_pose

MODULES = ["tools_swing", "farm", "fishing", "locomotion", "emotes", "social", "npc_jobs", "emote_wheel", "emote_starters", "emote_set2"]


class Ctx:
    def __init__(self, rig, eng):
        self.rig, self.eng = rig, eng
        self.idle = kaykit_pose(rig, "Idle", 0)
        self.idle2h = kaykit_pose(rig, "2H_Melee_Idle", 0)


# Default hand shapes (engine.HANDS) where a clip doesn't key fingers itself. Tool grips are automatic ("fist").
FINGERS = {
    "eat": {"r": "hold"}, "drink": {"r": "hold"}, "fish_show": {"r": "hold"},
    "fish_lift": {"l": "cup", "r": "cup"}, "fish_present": {"l": "cup", "r": "cup"},
    "fish_present_hold": {"l": "cup", "r": "cup"}, "fish_tuck": {"l": "cup", "r": "relaxed"}, "plant_seed": {"r": "hold", "l": "cup"},
    "walk_carry": {"l": "flat", "r": "flat"}, "jog": {"l": "relaxed", "r": "relaxed"}, "walk_happy": {"l": "relaxed", "r": "relaxed"}, "idle": {"l": "relaxed", "r": "relaxed"},
    "emote_wave": {"r": "open", "l": "relaxed"}, "emote_clap": {"l": "flat", "r": "flat"}, "emote_shrug": {"l": "open", "r": "open"},
    "emote_yawn": {"l": "open", "r": "open"}, "emote_laugh": {"r": "flat", "l": "open"},
    "talk_1": {"l": "open", "r": "open"}, "talk_2": {"l": "open", "r": "open"}, "talk_4": {"r": "open"},
    "listen": {"l": "cup", "r": "cup"},
    "sit_bench_idle": {"l": "flat", "r": "flat"}, "sit_bench_down": {"l": "flat", "r": "flat"},
    "sit_bench_up": {"l": "flat", "r": "flat"}, "sit_ground_idle": {"l": "flat", "r": "flat"},
    "sit_ground_down": {"l": "flat", "r": "flat"}, "sit_ground_up": {"l": "flat", "r": "flat"},
    "cook_stir": {"r": "fist"}, "fish_reel": {"l": "hold"}, "harvest_pull": {"l": "fist", "r": "fist"},
    "craft_bench": {"l": "hold", "r": "fist"},
}


import math as _m
from ..engine import R as _R
# Jaw opening (degrees) as a function of clip time; only rigs with a Jaw bone use it.
JAW = {
    "emote_yawn": lambda t: 22.0 if 0.9 <= t <= 1.7 else (10.0 if 0.6 <= t <= 2.0 else 0.0),
    "emote_laugh": lambda t: 0.0 if t < 0.35 else 9.0 + 6.0 * (int(t / 0.11) % 2),
    "talk_laugh": lambda t: 0.0 if t < 0.3 or t > 1.4 else 4.0 + 4.0 * (int(t / 0.13) % 2),
    "eat": lambda t: 14.0 if 0.25 <= t <= 0.4 else (6.0 * (int(t / 0.2) % 2) if 0.6 <= t <= 1.3 else 0.0),
    "drink": lambda t: 5.0 if 0.35 <= t <= 1.25 else (8.0 if 1.45 <= t <= 1.8 else 0.0),
    "point_sky": lambda t: 10.0 if 0.6 <= t <= 1.9 else 0.0,
    "fish_show": lambda t: 8.0 if t >= 0.45 else 0.0,
    "emote_dance": lambda t: 5.0,
    "emote_wave": lambda t: 4.0 if t >= 0.4 else 0.0,
}


def build_all(rig, eng):
    ctx = Ctx(rig, eng)
    out = {}
    for m in MODULES:
        mod = importlib.import_module("hvanim.clips." + m)
        for c in mod.make(ctx):
            if not c.fingers and c.name in FINGERS:
                c.fingers = dict(FINGERS[c.name])
            if c.name in JAW and rig.parts("jaw"):
                for k in c.keys:
                    k.pose = dict(k.pose)
                    k.pose["jaw"] = _R(fwd=JAW[c.name](k.t))
            out[c.name] = c
    from .emote_wheel import polish    # Emotes (AD round 78): every emote_* key pose pushed ~30 % from the idle
    polish(out, ctx)
    return out
