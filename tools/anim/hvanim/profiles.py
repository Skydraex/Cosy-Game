"""Rig profiles. Clips are authored in KayKit (chibi) space with KayKit "logical" bone names; a profile maps them to
a real armature and the engine remaps positions to that body's proportions (see engine.Remap)."""
import os

ROOT = "/home/claude/hearthvale"

KAYKIT = {
    "name": "kaykit",
    "glb": ROOT + "/assets/kaykit/characters/Knight.glb",
    "meshes": ["Knight_Head", "Knight_Body", "Knight_ArmLeft", "Knight_ArmRight", "Knight_LegLeft", "Knight_LegRight"],
    "map": {},            # identity
    "slot": "bone",       # real handslot.l/.r bones
    "skel_path": "Rig/Skeleton3D",
    "remap": False,
}

_H = {
    "root": "Root", "hips": "Hips", "spine": "Spine",
    "chest": [("Chest", 0.5), ("UpperChest", 0.5)],
    "head": [("Neck", 0.4), ("Head", 0.6)],
    "upperarm.l": "LeftUpperArm", "lowerarm.l": "LeftLowerArm", "wrist.l": "LeftHand",
    "upperarm.r": "RightUpperArm", "lowerarm.r": "RightLowerArm", "wrist.r": "RightHand",
    "upperleg.l": "LeftUpperLeg", "lowerleg.l": "LeftLowerLeg", "foot.l": "LeftFoot", "toes.l": "LeftToes",
    "upperleg.r": "RightUpperLeg", "lowerleg.r": "RightLowerLeg", "foot.r": "RightFoot", "toes.r": "RightToes",
    "hand.l": None, "hand.r": None, "handslot.l": None, "handslot.r": None, "jaw": "Jaw",
}
FINGERS = ["Thumb", "Index", "Middle", "Ring", "Little"]
PHALANX = {"Thumb": ["Metacarpal", "Proximal", "Distal"], "Index": ["Proximal", "Intermediate", "Distal"],
           "Middle": ["Proximal", "Intermediate", "Distal"], "Ring": ["Proximal", "Intermediate", "Distal"],
           "Little": ["Proximal", "Intermediate", "Distal"]}

HUMANOID = {
    "name": "humanoid",
    # Character art's adult rig. Override with HV_RIG_GLB=/path.glb; tools/anim/testrig/ has a stand-in for testing.
    "glb": os.environ.get("HV_RIG_GLB", ROOT + "/assets/custom/characters/v2/body/slim.glb"),
    "meshes": None,       # keep every mesh
    "map": _H,
    # Held-item socket when the rig has no slot bone: on the Hand bone, palm centre, frame X = finger dir
    # (right) / -finger dir (left), Z = back of hand, Y = Z x X  (identical semantics to KayKit handslot).
    "slot": {"bone_r": "RightHandSlot", "bone_l": "LeftHandSlot", "along": 0.45, "palm": 0.022},
    "skel_path": os.environ.get("HV_SKEL_PATH", "%GeneralSkeleton"),   # Player's unique-name skeleton
    "remap": True,
    "seat_dz": 0.10,      # pelvis bone height above a seat surface vs KayKit
}

PROFILES = {"kaykit": KAYKIT, "humanoid": HUMANOID}


def current():
    return PROFILES[os.environ.get("HV_RIG", "kaykit")]
