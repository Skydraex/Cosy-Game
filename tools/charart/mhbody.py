"""Hearthvale v2 bodies: MakeHuman CC0 base -> Dreamlight-style stylisation -> humanoid skeleton (Godot
SkeletonProfileHumanoid names) -> T-pose -> GLB.

Run: python tools/charart/mhbody.py [build ...]   builds: slim, sturdy, elder, child
Writes assets/custom/characters/v2/body/<build>.glb and tools/charart/cache/v2_body_<build>.blend
"""
import sys
import os
import math
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cc
import mhbase as M
import bpy
import bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

OUT2 = cc.OUT + "/v2"

BUILDS = {
    "soft": dict(gender=0.3, ages={"young": 1.0}, muscle_mix={"averagemuscle": 1.0}, race=(0.15, 0.25, 0.6),
                 weight_mix={"averageweight": 1.0}, head=1.36, legs=1.1, eyes=1.82, hands=0.9, feet=0.86, scale=1.03,
                 face3=dict(jaw=0.11, cranium=0.09, tilt=0.2)),
    "slim": dict(gender=0.12, ages={"young": 1.0}, muscle_mix={"averagemuscle": 1.0},
                 weight_mix={"minweight": 0.35, "averageweight": 0.65}, head=1.36, legs=1.12, eyes=1.66, hands=0.9, feet=0.86, scale=1.05),
    "sturdy": dict(gender=0.88, ages={"young": 1.0}, muscle_mix={"averagemuscle": 0.5, "maxmuscle": 0.5},
                   weight_mix={"averageweight": 0.55, "maxweight": 0.45}, head=1.32, legs=1.08, eyes=1.66, hands=0.92, feet=0.88, scale=1.02),
    "elder": dict(gender=0.5, ages={"young": 0.3, "old": 0.7}, muscle_mix={"averagemuscle": 0.7, "minmuscle": 0.3},
                  weight_mix={"averageweight": 1.0}, head=1.32, legs=1.04, eyes=1.48, hands=0.92, feet=0.88, scale=1.0),
    "child": dict(gender=0.4, ages={"child": 1.0}, muscle_mix={"averagemuscle": 1.0}, weight_mix={"averageweight": 1.0},
                  head=1.22, legs=1.0, eyes=1.45, hands=0.95, feet=0.92, scale=1.0),
}

# Godot SkeletonProfileHumanoid bone -> MakeHuman bones whose weights it absorbs (first = position source)
SIDE_MAP = {
    "Shoulder": ["clavicle", "shoulder01"],
    "UpperArm": ["upperarm01", "upperarm02"],
    "LowerArm": ["lowerarm01", "lowerarm02"],
    "Hand": ["wrist", "metacarpal1", "metacarpal2", "metacarpal3", "metacarpal4"],
    "ThumbMetacarpal": ["finger1-1"], "ThumbProximal": ["finger1-2"], "ThumbDistal": ["finger1-3"],
    "IndexProximal": ["finger2-1"], "IndexIntermediate": ["finger2-2"], "IndexDistal": ["finger2-3"],
    "MiddleProximal": ["finger3-1"], "MiddleIntermediate": ["finger3-2"], "MiddleDistal": ["finger3-3"],
    "RingProximal": ["finger4-1"], "RingIntermediate": ["finger4-2"], "RingDistal": ["finger4-3"],
    "LittleProximal": ["finger5-1"], "LittleIntermediate": ["finger5-2"], "LittleDistal": ["finger5-3"],
    "UpperLeg": ["upperleg01", "upperleg02"],
    "LowerLeg": ["lowerleg01", "lowerleg02"],
    "Foot": ["foot"],
    "Toes": ["toe1-1", "toe1-2", "toe2-1", "toe2-2", "toe2-3", "toe3-1", "toe3-2", "toe3-3", "toe4-1", "toe4-2", "toe4-3",
             "toe5-1", "toe5-2", "toe5-3"],
    "Eye": ["eye"],
}
CENTER_MAP = {
    "Hips": ["spine05", "root", "pelvis.L", "pelvis.R"],
    "Spine": ["spine04", "spine03"],
    "Chest": ["spine02"],
    "UpperChest": ["spine01", "breast.L", "breast.R"],
    "Neck": ["neck01", "neck02", "neck03"],
    "Head": ["head", "special01", "special03", "special04", "special05.L", "special05.R", "special06.L", "special06.R",
             "oculi01.L", "oculi01.R", "oculi02.L", "oculi02.R", "orbicularis03.L", "orbicularis03.R",
             "orbicularis04.L", "orbicularis04.R", "levator02.L", "levator02.R", "levator03.L", "levator03.R",
             "levator04.L", "levator04.R", "levator05.L", "levator05.R", "levator06.L", "levator06.R",
             "temporalis01.L", "temporalis01.R", "temporalis02.L", "temporalis02.R", "risorius02.L", "risorius02.R",
             "risorius03.L", "risorius03.R", "oris01", "oris02", "oris03.L", "oris03.R", "oris04.L", "oris04.R",
             "oris06.L", "oris06.R", "oris07.L", "oris07.R"],
    "Jaw": ["jaw", "oris05", "oris06", "tongue00", "tongue01", "tongue02", "tongue03", "tongue04", "tongue05.L",
            "tongue05.R", "tongue06.L", "tongue06.R", "tongue07.L", "tongue07.R"],
}
PARENT = {"Hips": "Root", "Spine": "Hips", "Chest": "Spine", "UpperChest": "Chest", "Neck": "UpperChest", "Head": "Neck",
          "Jaw": "Head", "Shoulder": "UpperChest", "UpperArm": "Shoulder", "LowerArm": "UpperArm", "Hand": "LowerArm",
          "ThumbMetacarpal": "Hand", "ThumbProximal": "ThumbMetacarpal", "ThumbDistal": "ThumbProximal",
          "UpperLeg": "Hips", "LowerLeg": "UpperLeg", "Foot": "LowerLeg", "Toes": "Foot", "Eye": "Head"}
for f in ("Index", "Middle", "Ring", "Little"):
    PARENT[f + "Proximal"] = "Hand"
    PARENT[f + "Intermediate"] = f + "Proximal"
    PARENT[f + "Distal"] = f + "Intermediate"


def humanoid_map():
    """humanoid name -> list of MH bones"""
    out = dict(CENTER_MAP)
    for side, s in (("Left", ".L"), ("Right", ".R")):
        for k, bones in SIDE_MAP.items():
            out[side + k] = [b + s for b in bones]
    return out


def parent_of(name):
    for side in ("Left", "Right"):
        if name.startswith(side) and name[len(side):] in PARENT and name[len(side):] not in CENTER_MAP:
            p = PARENT[name[len(side):]]
            return p if p in CENTER_MAP or p == "Root" else side + p
    return PARENT.get(name)


def smooth01(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def stylise(vb, J, sk, b):
    v = vb.copy()
    jp = lambda bone, end="head": J[sk["bones"][bone][end]]
    # bigger, Dreamlight eyes (eye + socket)
    for s in (".L", ".R"):
        E = jp("eye" + s)
        d = np.linalg.norm((v - E) / np.array([1.0, 1.0, 0.85]), axis=1)
        w = smooth01(1 - d / 0.06) ** 1.1
        k = b["eyes"] - 1
        sc = np.stack([1 + k * 0.95 * w, 1 + k * 0.7 * w, 1 + k * 1.5 * w], 1)
        v = E + (v - E) * sc
    # open the lids wide (Dreamlight eyes): stretch the lid ring vertically, more above than below
    for s in (".L", ".R"):
        E = jp("eye" + s)
        q = v - E
        d = np.sqrt((q[:, 0] / 0.026) ** 2 + (q[:, 2] / 0.022) ** 2) + (q[:, 1] > 0.004) * 9
        w = smooth01(1.25 - d)
        up = q[:, 2] > 0
        f = np.where(up, 0.3, 0.18) * w
        v[:, 2] = E[2] + q[:, 2] * (1 + f)
        v[:, 0] = E[0] + q[:, 0] * (1 + 0.12 * w)
    # eyes sit a touch lower; fuller lips; even smaller nose
    for s_ in (".L", ".R"):
        E = jp("eye" + s_)
        d = np.linalg.norm((v - E) / np.array([1.0, 1.0, 0.9]), axis=1)
        v[:, 2] -= 0.004 * smooth01(1 - d / 0.05)
    mo0 = (jp("oris01") + jp("oris05")) / 2
    dl = np.sqrt(((v[:, 0] - mo0[0]) / 0.028) ** 2 + ((v[:, 2] - mo0[2]) / 0.014) ** 2) + (v[:, 1] > mo0[1] + 0.025) * 9
    v[:, 1] -= 0.0035 * smooth01(1 - dl)
    # a hint of a smile: lift the mouth corners
    mo1 = (jp("oris01") + jp("oris05")) / 2
    for sx in (1, -1):
        cpt = mo1 + np.array([sx * 0.02, 0.0, 0.0])
        dd = np.sqrt(((v[:, 0] - cpt[0]) / 0.012) ** 2 + ((v[:, 2] - cpt[2]) / 0.01) ** 2) + (v[:, 1] > mo1[1] + 0.03) * 9
        v[:, 2] += 0.0028 * smooth01(1 - dd)
    # smaller mouth
    mo = (jp("oris01") + jp("oris05")) / 2
    d = np.sqrt(((v[:, 0] - mo[0]) / 0.04) ** 2 + ((v[:, 2] - mo[2]) / 0.03) ** 2) + (v[:, 1] > mo[1] + 0.03) * 9
    w = smooth01(1 - d)
    v[:, 0] = mo[0] + (v[:, 0] - mo[0]) * (1 - 0.16 * w)
    # smaller, softer nose: pull the tip back a little
    head_c = jp("head")
    nose = np.array([0.0, v[:, 1].min(), 0.0])
    tipz = jp("head")[2] - 0.005
    dn = np.sqrt((v[:, 0] / 0.03) ** 2 + ((v[:, 2] - (tipz + 0.0)) / 0.035) ** 2)
    front = v[:, 1] < (head_c[1] - 0.07)
    w = smooth01(1 - dn) * front
    v[:, 1] += w * 0.006
    # Dreamlight face: smaller nose, narrower jaw/chin, fuller cheeks
    hc = jp("head")
    face_c = np.array([0.0, hc[1] - 0.06, hc[2] + 0.035])
    q = v - face_c
    nose_w = smooth01(1 - np.sqrt((q[:, 0] / 0.028) ** 2 + ((q[:, 2] - 0.005) / 0.04) ** 2)) * (v[:, 1] < hc[1] - 0.075)
    v[:, 1] += nose_w * 0.22 * (hc[1] - 0.075 - v[:, 1]).clip(0)
    v[:, 0] = v[:, 0] * (1 - 0.18 * nose_w)
    lower = smooth01((hc[2] + 0.02 - v[:, 2]) / 0.05) * smooth01((v[:, 2] - (hc[2] - 0.09)) / 0.03) * (v[:, 1] < hc[1] + 0.02)
    v[:, 0] *= 1 - 0.07 * lower
    v[:, 1] += (hc[1] - 0.02 - v[:, 1]) * 0.05 * lower
    # shorter lower face: pull everything below the nose base up towards it
    nb = hc[2] + 0.012
    lw = smooth01((nb - v[:, 2]) / 0.02) * smooth01((v[:, 2] - (hc[2] - 0.12)) / 0.05) * (v[:, 1] < hc[1] + 0.06)
    v[:, 2] = v[:, 2] + (nb - v[:, 2]) * 0.13 * lw
    # nose: scale the whole nose down towards its root
    nr = np.array([0.0, hc[1] - 0.075, hc[2] + 0.045])
    nw = smooth01(1 - np.sqrt((v[:, 0] / 0.03) ** 2 + ((v[:, 2] - (hc[2] + 0.03)) / 0.04) ** 2)) * (v[:, 1] < hc[1] - 0.07)
    v = v + (nr - v) * (0.18 * nw)[:, None] * np.array([1.0, 1.0, 0.6])
    # upturned soft tip
    tip_i = np.argmin(np.where(nw > 0.3, v[:, 1], 9))
    tp = v[tip_i].copy()
    wt = smooth01(1 - np.linalg.norm((v - tp) / np.array([0.012, 0.012, 0.01]), axis=1))
    v[:, 2] += 0.0022 * wt
    for sx in (1, -1):
        ck = np.array([sx * 0.042, hc[1] - 0.07, hc[2] + 0.02])
        d = np.linalg.norm(v - ck, axis=1)
        w = smooth01(1 - d / 0.035)
        out = v - np.array([0.0, hc[1] - 0.01, hc[2] + 0.02])
        out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-9
        v += out * (w * 0.003)[:, None]
    v = face_v3(v, jp, b.get("face3", {}))
    # big head about the top of the neck
    piv = jp("head") + np.array([0, 0.0, -0.02])
    z0 = piv[2] - 0.085
    w = smooth01((v[:, 2] - z0) / 0.075)
    v = piv + (v - piv) * (1 + (b["head"] - 1) * w)[:, None]
    # hands / feet smaller
    for s in (".L", ".R"):
        W = jp("wrist" + s)
        d = (v - W) @ ((jp("finger3-1" + s) - W) / (np.linalg.norm(jp("finger3-1" + s) - W) + 1e-9))
        w = smooth01((d + 0.01) / 0.03) * (np.linalg.norm(v - W, axis=1) < 0.25)
        v = W + (v - W) * (1 + (b["hands"] - 1) * w)[:, None]
        A = jp("foot" + s)
        w = smooth01((A[2] + 0.02 - v[:, 2]) / 0.04) * (np.abs(v[:, 0] - A[0]) < 0.15)
        v = A + (v - A) * (1 + (b["feet"] - 1) * w)[:, None]
    # longer legs: stretch below the hips
    hip_z = jp("upperleg01.L")[2]
    below = v[:, 2] < hip_z
    v[below, 2] = hip_z + (v[below, 2] - hip_z) * b["legs"]
    return v


FACE3_DEFAULT = dict(tilt=0.11, widen=0.12, cranium=0.07, jaw=0.16, chin_fwd=0.007, lips=0.14, lip_fwd=0.0, neck=0.1, face_w=0.09,
                     smile=0.0025)


def face_v3(v, jp, f):
    """Disney/Dreamlight pass: almond tilted eyes, bigger cranium, narrower soft jaw, full lips, slender neck."""
    p = dict(FACE3_DEFAULT)
    p.update(f)
    hc = jp("head")
    eyes = [jp("eye.L"), jp("eye.R")]
    ez = (eyes[0][2] + eyes[1][2]) / 2
    # almond shape + upward tilt (outer corners up), a touch wider
    for E, sx in ((eyes[0], 1), (eyes[1], -1)):
        q = v - E
        d = np.sqrt((q[:, 0] / 0.04) ** 2 + (q[:, 2] / 0.03) ** 2) + (q[:, 1] > 0.006) * 9
        w = smooth01(1.2 - d)
        v[:, 2] += sx * q[:, 0] * p["tilt"] * w
        v[:, 0] += q[:, 0] * p["widen"] * w
    # bigger, rounder cranium
    cc_ = np.array([0.0, hc[1] + 0.02, ez])
    w = smooth01((v[:, 2] - (ez + 0.01)) / 0.08)
    v = cc_ + (v - cc_) * (1 + p["cranium"] * w)[:, None]
    # narrower, softer jaw + chin
    mo = (jp("oris01") + jp("oris05")) / 2
    lowf = smooth01((mo[2] + 0.02 - v[:, 2]) / 0.04) * smooth01((v[:, 2] - (mo[2] - 0.09)) / 0.03) * (v[:, 1] < hc[1] + 0.05)
    v[:, 0] *= 1 - p["jaw"] * lowf
    below_eyes = smooth01(((ez - 0.01) - v[:, 2]) / 0.03) * smooth01((v[:, 2] - (mo[2] - 0.1)) / 0.03) * (v[:, 1] < hc[1] + 0.06)
    v[:, 0] *= 1 - p["face_w"] * below_eyes
    chin = np.array([0.0, mo[1] + 0.005, mo[2] - 0.045])
    dc = np.linalg.norm((v - chin) / np.array([0.03, 0.03, 0.025]), axis=1)
    v[:, 1] -= p["chin_fwd"] * smooth01(1 - dc)
    # fuller lips: grow vertically around the mouth line and push forward
    dl = np.sqrt(((v[:, 0] - mo[0]) / 0.03) ** 2 + ((v[:, 2] - mo[2]) / 0.016) ** 2) + (v[:, 1] > mo[1] + 0.02) * 9
    wl = smooth01(1.1 - dl)
    v[:, 2] = mo[2] + (v[:, 2] - mo[2]) * (1 + p["lips"] * wl)
    v[:, 1] -= p["lip_fwd"] * wl
    for sx in (1, -1):
        cpt = mo + np.array([sx * 0.021, 0.0, 0.0])
        dd = np.sqrt(((v[:, 0] - cpt[0]) / 0.012) ** 2 + ((v[:, 2] - cpt[2]) / 0.01) ** 2) + (v[:, 1] > mo[1] + 0.03) * 9
        v[:, 2] += p["smile"] * smooth01(1 - dd)
    # slender neck
    nz0, nz1 = jp("neck01")[2], mo[2] - 0.05
    wn = smooth01((v[:, 2] - nz0 + 0.01) / 0.03) * smooth01((nz1 - v[:, 2]) / 0.03) * (np.abs(v[:, 0]) < 0.09)
    ncx = np.array([0.0, jp("neck01")[1]])
    v[:, 0] = v[:, 0] * (1 - p["neck"] * wn)
    v[:, 1] = ncx[1] + (v[:, 1] - ncx[1]) * (1 - p["neck"] * 0.6 * wn)
    return v


def build(name):
    b = BUILDS[name]
    arm_dummy = None
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cc._MAT_CACHE.clear()
    v, faces, groups = M.load_obj()
    v = M.apply_targets(v, M.macro_ages(b["gender"], b["ages"], muscle_mix=b["muscle_mix"], weight_mix=b["weight_mix"],
                                        race=b.get("race", (1 / 3, 1 / 3, 1 / 3))))
    vb = M.to_blender(v)
    sk = M.skeleton()
    J = M.joint_positions(vb, sk)
    # youthful, rounder face: blend the head towards the MakeHuman child head (aligned at the neck, scaled to size)
    yb = b.get("youth", 0.45)
    if yb > 0 and "child" not in b["ages"]:
        vc = M.to_blender(M.apply_targets(M.load_obj()[0], M.macro_ages(b["gender"], {"child": 1.0})))
        Jc = M.joint_positions(vc, sk)
        ha, hc_ = J[sk["bones"]["head"]["head"]], Jc[sk["bones"]["head"]["head"]]
        ta, tc = J[sk["bones"]["head"]["tail"]], Jc[sk["bones"]["head"]["tail"]]
        k = np.linalg.norm(ta - ha) / np.linalg.norm(tc - hc_)
        aligned = ha + (vc - hc_) * k
        w = smooth01((vb[:, 2] - (ha[2] - 0.06)) / 0.07) * yb
        vb = vb + (aligned - vb) * w[:, None]
        J = M.joint_positions(vb, sk)
    vb = stylise(vb, J, sk, b)
    groups = np.array(groups)
    body_f = [f for f, g in zip(faces, groups) if g == "body"]
    used = sorted({i for f in body_f for i in f})
    vb[:, 2] -= vb[used, 2].min()
    vb *= b.get("scale", 1.0)
    J = M.joint_positions(vb, sk)
    remap = -np.ones(len(vb), int)
    remap[used] = np.arange(len(used))
    me = bpy.data.meshes.new("Body")
    me.from_pydata(vb[used].tolist(), [], [[int(remap[i]) for i in f] for f in body_f])
    me.update()
    body = bpy.data.objects.new("Body", me)
    bpy.context.scene.collection.objects.link(body)
    cc.shade_smooth(body)

    # --------------------------------------------------------------- armature
    hm = humanoid_map()
    arm_data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    cc.select_only(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    root = eb.new("Root")
    root.head = (0, 0, 0)
    root.tail = (0, 0, 0.1)

    def mh(bone, end):
        return Vector(J[sk["bones"][bone][end]])
    order = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "Jaw"]
    for side in ("Left", "Right"):
        order += [side + k for k in SIDE_MAP]
    CHAIN = {"Hips": ("spine05", "spine05"), "Spine": ("spine04", "spine03"), "Chest": ("spine02", "spine02"),
             "UpperChest": ("spine01", "spine01"), "Neck": ("neck01", "neck03"), "Head": ("head", "head"), "Jaw": ("jaw", "jaw"),
             "Shoulder": ("clavicle", "@upperarm01"), "UpperArm": ("upperarm01", "upperarm02"),
             "LowerArm": ("lowerarm01", "lowerarm02"), "Hand": ("wrist", "@finger3-1"), "UpperLeg": ("upperleg01", "upperleg02"),
             "LowerLeg": ("lowerleg01", "lowerleg02"), "Foot": ("foot", "foot"), "Toes": ("toe3-1", "toe3-3"), "Eye": ("eye", "eye")}
    for hn in order:
        side = "Left" if hn.startswith("Left") else ("Right" if hn.startswith("Right") else "")
        key = hn[len(side):]
        sfx = {"Left": ".L", "Right": ".R", "": ""}[side]
        if key in CHAIN:
            h0, t0 = CHAIN[key]
        else:
            h0 = t0 = SIDE_MAP[key][0]
        e = eb.new(hn)
        e.head = mh(h0 + sfx, "head")
        e.tail = mh(t0[1:] + sfx, "head") if t0.startswith("@") else mh(t0 + sfx, "tail")
        if (e.tail - e.head).length < 0.01:
            e.tail = e.head + Vector((0, 0, 0.03))
    for hn in order:
        p = parent_of(hn)
        if p:
            eb[hn].parent = eb[p]
    # connect hips->legs start at hip joints (heads already from MH)
    bpy.ops.armature.select_all(action="SELECT")
    bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Z")
    for hn in order:
        if "Arm" in hn or "Hand" in hn or "Thumb" in hn or "Index" in hn or "Middle" in hn or "Ring" in hn or "Little" in hn or "Shoulder" in hn:
            pass
    bpy.ops.object.mode_set(mode="OBJECT")

    # --------------------------------------------------------------- weights
    MW = M.weights()
    wsum = {hn: np.zeros(len(used), np.float32) for hn in order}
    for hn, bones in hm.items():
        for bn in bones:
            for vi, w in MW.get(bn, []):
                r = remap[vi]
                if r >= 0:
                    wsum[hn][r] += w
    body.parent = arm
    mod = body.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    cc.set_weights(body, arm, {k: w for k, w in wsum.items() if w.max() > 0})
    cc.tidy_weights(body)

    # --------------------------------------------------------------- eyes from MH helpers
    eyes = []
    for side, gname in (("Left", "helper-l-eye"), ("Right", "helper-r-eye")):
        idx = sorted({i for f, g in zip(faces, groups) if g == gname for i in f})
        P = vb[idx]
        c = (P.max(0) + P.min(0)) / 2
        rr = (P.max(0) - P.min(0)) / 2
        eyes.append((side, c, rr))
    lashes = []
    for side, prefix in (("Left", "helper-l-eyelashes"), ("Right", "helper-r-eyelashes")):
        fs = [f for f, g in zip(faces, groups) if g.startswith(prefix)]
        ez = np.mean([vb[i][2] for f in fs for i in f])
        fs = [f for f in fs if np.mean([vb[i][2] for i in f]) > ez]   # upper lashes only
        lashes.append((side, fs))
    import pickle
    os.makedirs(cc.ROOT + "/tools/charart/cache", exist_ok=True)
    with open(f"{cc.ROOT}/tools/charart/cache/v2_{name}_extra.pkl", "wb") as fh:
        pickle.dump({"eyes": eyes, "lash_faces": lashes, "verts": vb, "joints": {k: np.array(v) for k, v in J.items()}}, fh)
    return arm, body, eyes, lashes, vb


def t_pose(arm, obs):
    """Rotate the arms to horizontal (palms down) and bake as the rest pose."""
    cc.select_only(arm)
    bpy.ops.object.mode_set(mode="POSE")
    pb = arm.pose.bones
    for side, sx in (("Left", 1), ("Right", -1)):
        for bn in ("UpperArm", "LowerArm", "Hand"):
            p = pb[side + bn]
            bpy.context.view_layer.update()
            mat = p.matrix.copy()
            vec = (p.tail - p.head).normalized()
            target = Vector((sx, 0, 0)) if bn != "Hand" else Vector((sx, -0.08, -0.05)).normalized()
            q = vec.rotation_difference(target)
            loc = mat.to_translation()
            rot = q.to_matrix().to_4x4() @ Matrix.Translation(-loc) @ mat
            p.matrix = Matrix.Translation(loc) @ rot
            bpy.context.view_layer.update()

    def bend(name, axis, deg):
        p = pb[name]
        bpy.context.view_layer.update()
        m = p.matrix.copy()
        loc = m.to_translation()
        q = Matrix.Rotation(math.radians(deg), 4, axis)
        p.matrix = Matrix.Translation(loc) @ q @ Matrix.Translation(-loc) @ m
        bpy.context.view_layer.update()
    # slight elbow / knee bends in the rest pose (helps IK in the Animation team's bakes)
    bend("LeftLowerArm", "Z", 10)
    bend("RightLowerArm", "Z", -10)
    bend("LeftLowerLeg", "X", -4)
    bend("RightLowerLeg", "X", -4)
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in obs:
        cc.select_only(o)
        m = [m for m in o.modifiers if m.type == "ARMATURE"][0]
        if o.data.shape_keys:
            continue
        bpy.ops.object.modifier_apply(modifier=m.name)
        nm = o.modifiers.new("Armature", "ARMATURE")
        nm.object = arm
    cc.select_only(arm)
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    add_hand_slots(arm)


def add_hand_slots(arm):
    """Grip sockets (KayKit handslot convention: tool shaft along the bone's axis, pointing forward)."""
    cc.select_only(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for side in ("Left", "Right"):
        h = eb[side + "Hand"]
        mid = eb[side + "MiddleProximal"]
        c = (h.head + mid.head) / 2 + Vector((0, 0, -0.028))
        e = eb.new(side + "HandSlot")
        e.head = c
        e.tail = c + Vector((0, -0.1, 0))
        e.parent = h
        e.use_deform = False
    bpy.ops.object.mode_set(mode="OBJECT")


def smooth_region(ob, centres, iters=12):
    """Laplacian-smooth vertices near centres [(xyz, radius)] (family-friendly mannequin body)."""
    co = cc.vcoords(ob)
    w = np.zeros(len(co), np.float32)
    for c, r in centres:
        d = np.linalg.norm(co - np.asarray(c), axis=1)
        w = np.maximum(w, smooth01(1 - d / r))
    vg = ob.vertex_groups.new(name="_smooth")
    for i in np.nonzero(w > 0.01)[0]:
        vg.add([int(i)], float(w[i]), "REPLACE")
    m = ob.modifiers.new("sm", "SMOOTH")
    m.factor = 0.8
    m.iterations = iters
    m.vertex_group = "_smooth"
    cc.select_only(ob)
    bpy.ops.object.modifier_move_to_index(modifier="sm", index=0)
    bpy.ops.object.modifier_apply(modifier="sm")
    ob.vertex_groups.remove(ob.vertex_groups["_smooth"])


def bone_head(arm, name):
    return Vector(arm.data.bones[name].head_local)


def make_eyes(arm, eyes):
    """Eyeballs with big Dreamlight irises (role 'eye'), pupil + limbal ring in vertex colour, a catchlight each."""
    obs = []
    bm = bmesh.new()
    layer = None
    allv = []
    mats = []
    for side, c, rr in eyes:
        r = float(rr[0])
        t = bmesh.new()
        bmesh.ops.create_uvsphere(t, u_segments=32, v_segments=20, radius=r)
        # pole -> forward (-Y)
        bmesh.ops.rotate(t, verts=t.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "X"))
        bmesh.ops.scale(t, vec=(1.0, float(rr[1] / rr[0]), float(rr[2] / rr[0])), verts=t.verts)
        bmesh.ops.translate(t, verts=t.verts, vec=Vector(c))
        me = bpy.data.meshes.new("eye_" + side)
        t.to_mesh(me)
        t.free()
        o = bpy.data.objects.new("Eye" + side, me)
        bpy.context.scene.collection.objects.link(o)
        me.materials.append(cc.material("fixed_white"))
        me.materials.append(cc.material("eye"))
        cen = np.zeros(len(me.polygons) * 3, np.float32)
        me.polygons.foreach_get("center", cen)
        cen = (cen.reshape(-1, 3) - c) / np.asarray(rr)
        ang = np.degrees(np.arccos(np.clip(-cen[:, 1] / np.linalg.norm(cen, axis=1), -1, 1)))
        me.polygons.foreach_set("material_index", (ang < 40).astype(np.int32))
        cc.split_fixed_by_vertex(o)
        co = cc.vcoords(o) - c
        con = co / np.asarray(rr)
        a = np.degrees(np.arccos(np.clip(-con[:, 1] / np.linalg.norm(con, axis=1), -1, 1)))
        col = np.ones((len(co), 3), np.float32) * 0.97
        iris = a < 40.5
        shade = 0.5 + 0.5 * smooth01((40 - a) / 12)              # dark limbal ring
        shade *= 1 + 0.45 * np.exp(-((a - 21) / 7) ** 2)            # light inner ring (Dreamlight iris)
        shade *= 1 - 0.25 * smooth01((co[:, 2] / r - 0.2) / 0.6)  # upper lid shadow
        col[iris] = np.stack([shade, shade, shade], 1)[iris]
        pupil = a < 15
        col[pupil] = 0.06
        col[~iris] = (0.97 - 0.12 * smooth01((co[~iris, 2] / r + 0.1) / 0.8))[:, None]
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        attr.data.foreach_set("color", np.concatenate([col, np.ones((len(col), 1), np.float32)], 1).reshape(-1))
        cc.shade_smooth(o)
        # catchlight
        t = bmesh.new()
        bmesh.ops.create_uvsphere(t, u_segments=10, v_segments=6, radius=r * 0.18)
        sx = 1 if side == "Left" else -1
        hp = Vector(c) + Vector((sx * rr[0] * 0.3, -rr[1] * 0.93, rr[2] * 0.33))
        bmesh.ops.scale(t, vec=(1, 0.35, 1), verts=t.verts)
        bmesh.ops.translate(t, verts=t.verts, vec=hp)
        me2 = bpy.data.meshes.new("shine")
        t.to_mesh(me2)
        t.free()
        o2 = bpy.data.objects.new("Shine" + side, me2)
        bpy.context.scene.collection.objects.link(o2)
        me2.materials.append(cc.material("fixed_shine"))
        cc.shade_colors(o2, ao=0.0, grad=(1, 1))
        t = bmesh.new()
        bmesh.ops.create_uvsphere(t, u_segments=8, v_segments=5, radius=r * 0.09)
        bmesh.ops.scale(t, vec=(1, 0.35, 1), verts=t.verts)
        bmesh.ops.translate(t, verts=t.verts, vec=Vector(c) + Vector((-sx * rr[0] * 0.18, -rr[1] * 0.95, -rr[2] * 0.3)))
        me3 = bpy.data.meshes.new("shine2")
        t.to_mesh(me3)
        t.free()
        o3 = bpy.data.objects.new("Shine2" + side, me3)
        bpy.context.scene.collection.objects.link(o3)
        me3.materials.append(cc.material("fixed_shine"))
        cc.shade_colors(o3, ao=0.0, grad=(1, 1))
        o = cc.join([o, o2, o3], "Eye" + side)
        cc.rigid(o, arm, side + "Eye")
        obs.append(o)
    return obs


def make_lashes(arm, lashes, vb):
    obs = []
    for side, fs in lashes:
        used = sorted({i for f in fs for i in f})
        rm = {u: k for k, u in enumerate(used)}
        me = bpy.data.meshes.new("Lashes" + side)
        me.from_pydata(vb[used].tolist(), [], [[rm[i] for i in f] for f in fs])
        me.update()
        o = bpy.data.objects.new("Lashes" + side, me)
        bpy.context.scene.collection.objects.link(o)
        obs.append(o)
    o = cc.join(obs, "Lashes")
    cc.set_material(o, "fixed_lash")
    cc.shade_colors(o, ao=0.0, grad=(1, 1), fixed={"fixed_lash": (0.12, 0.07, 0.06)})
    return o


def make_liner(arm, body, lashes, vb):
    """Thick upper liner + outer flick following the lid edge (from the MakeHuman lash helper), projected on the skin."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    bvh = BVHTree.FromObject(body, depsgraph)
    verts, faces = [], []
    for side, fs in lashes:
        sx = 1 if side == "Left" else -1
        P = vb[sorted({i for f in fs for i in f})]
        xs = np.linspace(P[:, 0].min(), P[:, 0].max(), 16)
        pts = []
        for k in range(len(xs)):
            m = np.abs(P[:, 0] - xs[k]) < (xs[1] - xs[0]) * 0.8
            if not m.any():
                continue
            q = P[m]
            pts.append(q[np.argmin(q[:, 2])])
        pts = np.array(pts)
        if sx < 0:
            pts = pts[::-1]
        # wing flick past the outer corner
        outer = pts[-1]
        d = outer - pts[-3]
        d /= np.linalg.norm(d) + 1e-9
        pts = np.vstack([pts, outer + d * 0.006 + np.array([0, 0, 0.0035]), outer + d * 0.011 + np.array([0, 0, 0.007])])
        n = len(pts)
        base = len(verts)
        for i, p in enumerate(pts):
            t = i / (n - 1)
            w = 0.0025 + 0.005 * np.sin(np.pi * min(t * 1.15, 1.0)) ** 0.7 if t < 0.85 else 0.005 * (1 - t) / 0.15
            loc, nrm, _i, _d = bvh.find_nearest(Vector(p))
            loc = Vector(p) if loc is None else loc
            nrm = Vector((0, -1, 0)) if nrm is None else nrm
            up = Vector((0, 0, 1))
            for dz in (-0.0006, w):
                verts.append(tuple(loc + nrm * 0.0012 + up * dz))
        for i in range(n - 1):
            a = base + 2 * i
            faces.append((a, a + 2, a + 3, a + 1) if sx > 0 else (a, a + 1, a + 3, a + 2))
    # thick upper lashes: a fin along the lid edge sweeping out and up, clumped spikes towards the outer corner
    lv, lf = [], []
    for side, fs in lashes:
        sx = 1 if side == "Left" else -1
        P = vb[sorted({i for f in fs for i in f})]
        xs = np.linspace(P[:, 0].min(), P[:, 0].max(), 28)
        pts = []
        for k in range(len(xs)):
            m = np.abs(P[:, 0] - xs[k]) < (xs[1] - xs[0]) * 1.2
            if m.any():
                q = P[m]
                pts.append(q[np.argmin(q[:, 2])])
        pts = np.array(pts)
        if sx < 0:
            pts = pts[::-1]
        n = len(pts)
        base = len(lv)
        for i, p in enumerate(pts):
            t = i / (n - 1)
            loc, nrm, _i, _d = bvh.find_nearest(Vector(p))
            loc = Vector(p) if loc is None else loc
            nrm = Vector((0, -1, 0)) if nrm is None else nrm
            spike = 0.55 + 0.45 * abs(math.sin(i * 1.7)) if t > 0.45 else 0.7
            length = (0.0025 + 0.0045 * t ** 1.3) * spike
            tip = loc + nrm * (length * 0.9 + 0.001) + Vector((0, 0, length * 0.9)) + Vector((sx * length * 0.6 * t, 0, 0))
            lv.append(tuple(loc + nrm * 0.0008))
            lv.append(tuple(tip))
        for i in range(n - 1):
            a = base + 2 * i
            lf.append((a, a + 2, a + 3, a + 1) if sx > 0 else (a, a + 1, a + 3, a + 2))
    off = len(verts)
    verts += lv
    faces += [tuple(x + off for x in f) for f in lf]
    me = bpy.data.meshes.new("Liner")
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new("Liner", me)
    bpy.context.scene.collection.objects.link(o)
    cc.set_material(o, "fixed_lash")
    sol = o.modifiers.new("sol", "SOLIDIFY")
    sol.thickness = 0.0007
    sol.offset = 0
    cc.apply_mods(o)
    cc.shade_colors(o, ao=0.0, grad=(1, 1), fixed={"fixed_lash": (0.08, 0.05, 0.045)})
    cc.shade_smooth(o)
    cc.rigid(o, arm, "Head")
    return o


def make_brows(arm, body, eyes):
    """Hair-coloured brow strips projected onto the forehead (role 'hair')."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    bvh = BVHTree.FromObject(body, depsgraph)
    verts, faces = [], []
    for side, c, rr in eyes:
        r = float(rr[0])
        sx = 1 if side == "Left" else -1
        n = 14
        for i in range(n):
            t = i / (n - 1)
            x = c[0] + sx * (-0.55 * r + t * 2.0 * r)
            z = c[2] + rr[2] * (1.72 + 0.32 * math.sin(math.pi * t * 0.92) - 0.18 * t)
            wdt = r * (0.3 * (1 - t) ** 0.8 + 0.05)
            for k, dz in enumerate((-wdt / 2, wdt / 2)):
                o = Vector((x, -1.0, z + dz))
                hit = bvh.ray_cast(o, Vector((0, 1, 0)))
                p = hit[0] if hit[0] else Vector((x, c[1] - r, z + dz))
                nrm = hit[1] if hit[1] else Vector((0, -1, 0))
                verts.append(tuple(p + nrm * 0.0018))
        base = len(verts) - 2 * n
        for i in range(n - 1):
            a = base + 2 * i
            faces.append((a, a + 2, a + 3, a + 1) if sx > 0 else (a, a + 1, a + 3, a + 2))
    me = bpy.data.meshes.new("Brows")
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new("Brows", me)
    bpy.context.scene.collection.objects.link(o)
    cc.set_material(o, "hair")
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    cc.shade_colors(o, ao=0.0, grad=(0.85, 0.85))
    cc.shade_smooth(o)
    cc.rigid(o, arm, "Head")
    return o


REGION = {"Head": "Body_Head", "Neck": "Body_Head", "Jaw": "Body_Head", "LeftEye": "Body_Head", "RightEye": "Body_Head",
          "Hips": "Body_Torso", "Spine": "Body_Torso", "Chest": "Body_Torso", "UpperChest": "Body_Torso",
          "LeftShoulder": "Body_Torso", "RightShoulder": "Body_Torso", "LeftUpperArm": "Body_Arms", "RightUpperArm": "Body_Arms",
          "LeftLowerArm": "Body_Arms", "RightLowerArm": "Body_Arms", "LeftUpperLeg": "Body_Legs", "RightUpperLeg": "Body_Legs",
          "LeftLowerLeg": "Body_Legs", "RightLowerLeg": "Body_Legs", "LeftFoot": "Body_Feet", "RightFoot": "Body_Feet",
          "LeftToes": "Body_Feet", "RightToes": "Body_Feet"}


def split_regions(ob):
    """Body_Head/Torso/Arms/Hands/Legs/Feet by dominant bone (clothing hides covered regions); smooth normals kept."""
    me = ob.data
    me.normals_split_custom_set_from_vertices([v.normal[:] for v in me.vertices])
    W = cc.get_weights(ob)
    names = list(W)
    mat = np.stack([W[n] for n in names], 1)
    dom = np.array(names)[np.argmax(mat, 1)]
    vreg = np.array([REGION.get(d, "Body_Hands") for d in dom])
    freg = []
    for p in me.polygons:
        regs = [vreg[v] for v in p.vertices]
        freg.append(max(set(regs), key=regs.count))
    freg = np.array(freg)
    out = []
    for reg in sorted(set(freg)):
        dup = ob.copy()
        dup.data = ob.data.copy()
        dup.name = dup.data.name = reg
        bpy.context.scene.collection.objects.link(dup)
        bm = bmesh.new()
        bm.from_mesh(dup.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if freg[f.index] != reg], context="FACES")
        bm.to_mesh(dup.data)
        bm.free()
        out.append(dup)
    return out


def main(name):
    arm, body, eyes, lashes, vb = build(name)
    cc.set_material(body, "skin")
    import pickle
    ex = pickle.load(open(f"{cc.ROOT}/tools/charart/cache/v2_{name}_extra.pkl", "rb"))
    J = ex["joints"]
    sk = M.skeleton()
    jp = lambda bn, end="head": J[sk["bones"][bn][end]]
    crotch = (jp("upperleg01.L") + jp("upperleg01.R")) / 2 + np.array([0, -0.04, -0.05])
    cent = [(crotch, 0.085)]
    for s_ in (".L", ".R"):
        cent.append((jp("breast" + s_, "tail"), 0.045))
    smooth_region(body, cent, 25)
    eye_obs = make_eyes(arm, eyes)
    if not os.environ.get("HEADLAB"):
        t_pose(arm, [body])
    brows = make_brows(arm, body, eyes)
    liner = make_liner(arm, body, lashes, ex["verts"] if False else vb)
    hc = bone_head(arm, "Head")
    mouth = np.array([0.0, jp("oris01")[1], (jp("oris01")[2] + jp("oris05")[2]) / 2])

    W_, HU, HL = 0.027, 0.0085, 0.0105

    def lip_mask(co):
        x = (co[:, 0] - mouth[0]) / W_
        base = np.clip(1 - x * x, 0, 1) ** 0.6
        zu = mouth[2] + HU * base - 0.0022 * np.exp(-((co[:, 0] - mouth[0]) / 0.005) ** 2) \
            + 0.0012 * np.exp(-((np.abs(co[:, 0] - mouth[0]) - 0.008) / 0.004) ** 2)
        zl = mouth[2] - HL * base
        inside = np.minimum(zu - co[:, 2], co[:, 2] - zl)
        front = co[:, 1] < mouth[1] + 0.025
        return smooth01(inside / 0.0016 + 0.5) * front * (np.abs(x) < 1)

    def tint(co, nn):
        m = np.ones((len(co), 3), np.float32)
        w = lip_mask(co) * 0.75
        m *= np.stack([1 - w * 0.06, 1 - w * 0.66, 1 - w * 0.52], 1)
        # lower-lip gloss highlight
        hl = np.exp(-(((co[:, 0] - mouth[0]) / 0.008) ** 2 + ((co[:, 2] - (mouth[2] - 0.006)) / 0.002) ** 2)) * (co[:, 1] < mouth[1])
        m *= (1 + 0.25 * hl)[:, None]
        # nose tip blush + bridge highlight
        nt = np.array([0.0, co[:, 1].min(), mouth[2] + 0.035])
        dn = np.linalg.norm((co - nt) / np.array([0.015, 0.03, 0.012]), axis=1)
        wn = smooth01(1 - dn) * 0.15
        m *= np.stack([1 - wn * 0.02, 1 - wn * 0.7, 1 - wn * 0.55], 1)
        br = np.exp(-((co[:, 0] / 0.004) ** 2)) * smooth01((co[:, 2] - (mouth[2] + 0.04)) / 0.01) * smooth01(((mouth[2] + 0.085) - co[:, 2]) / 0.01) \
            * (co[:, 1] < mouth[1] - 0.01)
        m *= (1 + 0.12 * br)[:, None]
        for sx in (1, -1):
            ck = eyes[0][1] * np.array([sx, 1, 1]) + np.array([sx * 0.008, -0.01, -0.05])
            d = np.linalg.norm((co - ck) / np.array([0.035, 0.05, 0.022]), axis=1)
            w = smooth01(1 - d) * 0.2
            m *= np.stack([1 - w * 0.03, 1 - w * 0.8, 1 - w * 0.65], 1)
        return m
    cc.shade_colors(body, ao=0.18, grad=(0.95, 1.0), zr=(0.0, 1.8), extra=tint)
    # glossy lips: their own surface (role 'lips' = skin colour, low roughness)
    def lip_pred(c, nn):
        return lip_mask(c) > 0.5
    cc.add_material_by(body, "lips", lip_pred)
    if os.environ.get("HEADLAB"):
        return arm, [body, brows, liner] + eye_obs
    bpy.ops.wm.save_as_mainfile(filepath=f"{cc.ROOT}/tools/charart/cache/v2_body_{name}.blend")
    parts = split_regions(body)
    obs = parts + [brows, liner] + eye_obs
    cc.export_glb(f"{OUT2}/body/{name}.glb", arm, obs)
    print("v2 body", name, "verts", len(body.data.vertices), "height", max(v.co.z for v in body.data.vertices))


if __name__ == "__main__":
    for nm in sys.argv[1:] or list(BUILDS):
        main(nm)
    cc.finish()
