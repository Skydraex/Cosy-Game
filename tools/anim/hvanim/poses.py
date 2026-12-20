"""Shared base poses. Built once per session from the rig (some sampled from KayKit clips)."""
import bpy
from mathutils import Vector, Quaternion
from .engine import Q, Hand, P, D, R, Foot, Tool, OnTool


def kaykit_pose(rig, action_name, frame=0, with_hands=True, with_feet=False):
    A = rig.arm
    act = bpy.data.actions[action_name + "_Rig"]
    rig.set_ik(False, False, False)
    A.animation_data.action = act
    bpy.context.scene.frame_set(int(frame))
    bpy.context.view_layer.update()
    pb = A.pose.bones
    pose = {}
    for b in ("hips", "spine", "chest", "head"):
        pose[b] = Q(pb[b].rotation_quaternion.copy() if pb[b].rotation_mode == 'QUATERNION'
                    else pb[b].rotation_euler.to_quaternion())
    pose["hips_loc"] = rig.B["hips"].to_quaternion() @ pb["hips"].location.copy()
    if with_hands:
        for s in "lr":
            pose["hand_" + s] = Hand(pb["handslot." + s].head.copy(), rot=pb["wrist." + s].matrix.to_quaternion())
            # elbow pole: put it where the elbow actually is, pushed outward
            el = pb["lowerarm." + s].head.copy()
            sh = pb["upperarm." + s].head.copy()
            wr = pb["wrist." + s].head.copy()
            mid = (sh + wr) / 2
            pose["elbow_" + s] = el + (el - mid).normalized() * 0.5
    if with_feet:
        for s in "lr":
            fb = "foot." + s
            off = pb[fb].head - rig.B[fb].to_translation()
            pose["foot_" + s] = Foot(off)
    A.animation_data.action = None
    for b in pb:
        b.rotation_quaternion = (1, 0, 0, 0)
        b.location = (0, 0, 0)
    bpy.context.view_layer.update()
    return pose


def merge(*dicts, **kw):
    out = {}
    for d in dicts:
        out.update(d)
    out.update(kw)
    return out
