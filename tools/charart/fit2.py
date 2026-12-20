"""Shared v2 fitting helpers: load a v2 body (.blend), mesh SDFs, and the head mapping that lets the v1
hair/hat generators (designed around the old head) run on the new heads: build in 'old head space', map back."""
import sys
import os
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import cc
from meshsdf import MeshSDF

OLD_C = np.array([0.0, -0.005, 1.465], np.float32)
OLD_W = 0.50      # old head width at brow level (no ears)
OLD_TOP = 1.725


def open_body(build):
    bpy.ops.wm.open_mainfile(filepath=f"{cc.ROOT}/tools/charart/cache/v2_body_{build}.blend")
    cc._MAT_CACHE.clear()
    arm = bpy.data.objects["Rig"]
    body = bpy.data.objects["Body"]
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o.name != "Body":
            bpy.data.objects.remove(o, do_unlink=True)
    cc.rest_pose(arm)
    return arm, body


def body_sdf(body):
    return MeshSDF(cc.vcoords(body), cc.vnormals(body))


def landmarks(arm):
    b = arm.data.bones
    h = lambda n: np.array(b[n].head_local)
    t = lambda n: np.array(b[n].tail_local)
    L = dict(neck=h("Neck"), head=h("Head"), head_top=t("Head"), chest=h("Chest"), upper_chest=h("UpperChest"),
             spine=h("Spine"), hips=h("Hips"), hip=h("LeftUpperLeg"), knee=h("LeftLowerLeg"), ankle=h("LeftFoot"),
             toes=h("LeftToes"), shoulder=h("LeftUpperArm"), elbow=h("LeftLowerArm"), wrist=h("LeftHand"),
             hand_end=t("LeftHand"), eye=h("LeftEye"))
    return L


class HeadMap:
    """old-space <-> new-space similarity transform for the head."""

    def __init__(self, body, arm):
        co = cc.vcoords(body)
        L = landmarks(arm)
        top = co[:, 2].max()
        brow = L["eye"][2] + 0.045
        sl = co[np.abs(co[:, 2] - brow) < 0.006]
        sl = sl[np.abs(sl[:, 1] - np.median(sl[:, 1])) < 0.2]
        w = sl[:, 0].max() - sl[:, 0].min()
        self.s = w / OLD_W
        self.c_new = np.array([0.0, (sl[:, 1].max() + sl[:, 1].min()) / 2 - 0.0, top - (OLD_TOP - OLD_C[2]) * self.s], np.float32)
        hv = co[:, 2] > L["neck"][2] - 0.02
        self.sdf = MeshSDF(co[hv], cc.vnormals(body)[hv])

    def to_new(self, P):
        return self.c_new + (np.asarray(P) - OLD_C) * self.s

    def head_old(self, P):
        return self.sdf(self.to_new(P)) / self.s

    def map_object(self, ob):
        cc.set_vcoords(ob, self.to_new(cc.vcoords(ob)))
