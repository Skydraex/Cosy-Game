"""Shared base poses sampled from KayKit clips, stored rig-neutrally (armature-space deltas, palm positions, finger/back
directions, all in KayKit space) in tools/anim/base_poses.json so other rigs can use them without KayKit actions."""
import os, json
import bpy
from mathutils import Vector, Quaternion
from .engine import Q, RQ, Hand, P, D, R, Foot, Tool, OnTool

CACHE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "base_poses.json")
_cache = None


def _load():
    global _cache
    if _cache is None:
        _cache = json.load(open(CACHE)) if os.path.exists(CACHE) else {}
    return _cache


def _save():
    json.dump(_cache, open(CACHE, "w"), indent=1)


def _encode(pose):
    d = {}
    for k, v in pose.items():
        if isinstance(v, RQ):
            d[k] = ["RQ", list(v.q)]
        elif isinstance(v, Hand):
            d[k] = ["Hand", list(v.pos), list(v.fingers), list(v.back)]
        elif isinstance(v, Foot):
            d[k] = ["Foot", list(v.off)]
        else:
            d[k] = ["V", list(v)]
    return d


def _decode(d):
    pose = {}
    for k, v in d.items():
        if v[0] == "RQ":
            pose[k] = RQ(v[1])
        elif v[0] == "Hand":
            pose[k] = Hand(Vector(v[1]), Vector(v[2]), Vector(v[3]))
        elif v[0] == "Foot":
            pose[k] = Foot(Vector(v[1]))
        else:
            pose[k] = Vector(v[1])
    return pose


def kaykit_pose(rig, action_name, frame=0, with_hands=True, with_feet=False):
    key = "%s@%s|%d%d" % (action_name, frame, with_hands, with_feet)
    cache = _load()
    if rig.p["name"] != "kaykit" or (action_name + "_Rig") not in bpy.data.actions:
        if key not in cache:
            raise RuntimeError("base pose %s not cached: run build.py once with HV_RIG=kaykit" % key)
        return _decode(cache[key])
    A = rig.arm
    act = bpy.data.actions[action_name + "_Rig"]
    rig.set_ik(False, False, False)
    A.animation_data.action = act
    bpy.context.scene.frame_set(int(frame))
    bpy.context.view_layer.update()
    pb = A.pose.bones
    pose = {}
    for b in ("hips", "spine", "chest", "head"):
        qb = pb[b].rotation_quaternion.copy() if pb[b].rotation_mode == 'QUATERNION' else pb[b].rotation_euler.to_quaternion()
        Bq = rig.B[b].to_quaternion()
        pose[b] = RQ(Bq @ qb @ Bq.inverted())
    pose["hips_loc"] = rig.B["hips"].to_quaternion() @ pb["hips"].location.copy()
    if with_hands:
        for s in "lr":
            W = pb["wrist." + s].matrix.to_quaternion()
            pose["hand_" + s] = Hand(pb["handslot." + s].head.copy(), W @ Vector((0, 1, 0)), W @ Vector((0, 0, 1)))
            el = pb["lowerarm." + s].head.copy()
            mid = (pb["upperarm." + s].head + pb["wrist." + s].head) / 2
            pose["elbow_" + s] = el + (el - mid).normalized() * 0.5
    if with_feet:
        for s in "lr":
            fb = "foot." + s
            pose["foot_" + s] = Foot(pb[fb].head - rig.B[fb].to_translation())
    A.animation_data.action = None
    for b in pb:
        b.rotation_quaternion = (1, 0, 0, 0)
        b.location = (0, 0, 0)
    bpy.context.view_layer.update()
    cache[key] = _encode(pose)
    _save()
    return pose


def merge(*dicts, **kw):
    out = {}
    for d in dicts:
        out.update(d)
    out.update(kw)
    return out
