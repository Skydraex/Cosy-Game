"""Finds IK pole angles so elbows/knees bend toward their pole empties. Prints the best angle per chain."""
import sys, math
sys.path.insert(0, "/home/claude/hearthvale/tools/anim")
import bpy
from mathutils import Vector
from hvanim.rig import Rig
from hvanim.engine import Engine, P, Foot

rig = Rig()
eng = Engine(rig)
A = rig.arm
pb = A.pose.bones
E = rig.empties
for s, sign in (("l", 1), ("r", -1)):
    rig.set_ik(True, True, True)
    sh = rig.rest_head("upperarm." + s)
    tgt = sh + Vector((sign * 0.25, -0.25, -0.15))
    E["T_hand_" + s].location = tgt
    pole = sh + Vector((sign * 0.3, 0.6, -0.3))  # elbow should go back
    E["P_elbow_" + s].location = pole
    best = None
    for ang in range(-180, 180, 15):
        pb["lowerarm." + s].constraints["IK"].pole_angle = math.radians(ang)
        bpy.context.view_layer.update()
        el = pb["lowerarm." + s].head
        mid = (sh + pb["lowerarm." + s].tail) / 2
        score = (el - mid).normalized().dot((pole - mid).normalized())
        if best is None or score > best[0]:
            best = (score, ang)
    print("ARM", s, best)
    # legs: bend knee forward
    E["T_foot_" + s].location = rig.rest_head("foot." + s) + Vector((0, 0, 0.18))
    kp = rig.rest_head("lowerleg." + s) + Vector((0, -0.8, 0))
    E["P_knee_" + s].location = kp
    best = None
    for ang in range(-180, 180, 15):
        pb["lowerleg." + s].constraints["IK"].pole_angle = math.radians(ang)
        bpy.context.view_layer.update()
        kn = pb["lowerleg." + s].head
        mid = (pb["upperleg." + s].head + pb["lowerleg." + s].tail) / 2
        score = (kn - mid).normalized().dot((kp - mid).normalized())
        if best is None or score > best[0]:
            best = (score, ang)
    print("LEG", s, best)
