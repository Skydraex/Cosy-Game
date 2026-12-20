"""Stylised base bodies (slim, sturdy) fitted to the KayKit Rig bone lengths.

Run:  source /home/claude/tools/bpyenv/bin/activate && python tools/charart/body.py
Writes assets/custom/characters/body/<build>.glb and tools/charart/cache/body_<build>.blend
(the .blend is reused by clothing builders for weight transfer and surface offsets).
"""
import sys
import os
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cc
import sdf as S

BUILDS = {
    # name: proportions
    "slim": dict(chest=(0.165, 0.112, 0.15), waist=(0.128, 0.098, 0.12), pelvis=(0.178, 0.118, 0.115),
                 belly=(0.10, 0.075, 0.09), thigh=(0.088, 0.062), shin=(0.058, 0.043), calf=0.05,
                 uarm=(0.052, 0.043), farm=(0.043, 0.037), fist=(0.068, 0.062, 0.062), neck=0.056,
                 shoulder=0.06, seat=0.092),
    "sturdy": dict(chest=(0.20, 0.135, 0.165), waist=(0.18, 0.13, 0.13), pelvis=(0.205, 0.135, 0.12),
                   belly=(0.15, 0.115, 0.12), thigh=(0.102, 0.072), shin=(0.066, 0.05), calf=0.058,
                   uarm=(0.064, 0.052), farm=(0.052, 0.044), fist=(0.074, 0.068, 0.067), neck=0.056,
                   shoulder=0.072, seat=0.10),
}


def body_sdf(P, b):
    Q = S.mirror_x(P)  # symmetric limbs: build for +X
    k = 0.045
    chest = S.ellipsoid(P, (0, 0.0, 0.965), b["chest"])
    yoke = S.capsule(P, (-0.14, 0.012, 1.075), (0.14, 0.012, 1.075), b["shoulder"])
    waist = S.ellipsoid(P, (0, 0.0, 0.76), b["waist"])
    belly = S.ellipsoid(P, (0, -0.035, 0.69), b["belly"])
    pelvis = S.ellipsoid(P, (0, 0.012, 0.545), b["pelvis"])
    seat = S.sphere(Q, (0.075, 0.055, 0.5), b["seat"])
    neck = S.round_cone(P, (0, 0.008, 1.10), (0, 0.016, 1.29), b["neck"] * 1.1, b["neck"] * 0.92)
    trap = S.ellipsoid(P, (0, 0.012, 1.085), (0.13, 0.07, 0.06))
    d = S.smin(chest, yoke, 0.06)
    d = S.smin(d, waist, 0.08)
    d = S.smin(d, belly, 0.05)
    d = S.smin(d, pelvis, 0.07)
    d = S.smin(d, seat, 0.05)
    d = S.smin(d, trap, 0.05)
    d = S.smin(d, neck, 0.05)
    # legs
    thigh = S.round_cone(Q, (0.155, 0.0, 0.50), (0.171, -0.004, 0.30), b["thigh"][0], b["thigh"][1])
    shin = S.round_cone(Q, (0.171, -0.004, 0.29), (0.171, 0.017, 0.12), b["shin"][0], b["shin"][1])
    calf = S.ellipsoid(Q, (0.171, 0.022, 0.235), (b["calf"], b["calf"], 0.075))
    foot = S.ellipsoid(Q, (0.171, -0.055, 0.05), (0.066, 0.125, 0.056))
    foot = S.smax(foot, -Q[..., 2] + 0.004, 0.02)   # flat sole
    leg = S.smin(thigh, shin, 0.03)
    leg = S.smin(leg, calf, 0.03)
    leg = S.smin(leg, foot, 0.035)
    d = S.smin(d, leg, k)
    # arms (T-pose along +X)
    ua = S.round_cone(Q, (0.16, 0.008, 1.095), (0.454, 0.012, 1.105), b["uarm"][0], b["uarm"][1])
    fa = S.round_cone(Q, (0.454, 0.012, 1.105), (0.75, 0.0, 1.095), b["farm"][0], b["farm"][1])
    f = b["fist"]
    fist = S.ellipsoid(Q, (0.838, 0.0, 1.072), f)
    knuck = S.capsule(Q, (0.875, -0.03, 1.06), (0.875, 0.03, 1.06), f[2] * 0.62)
    fist = S.smin(fist, knuck, 0.02)
    thumb = S.ellipsoid(Q, (0.83, -0.062, 1.07), (0.036, 0.026, 0.028), S.rot_z(-25))
    hand = S.smin(fist, thumb, 0.015)
    arm = S.smin(ua, fa, 0.03)
    arm = S.smin(arm, hand, 0.025)
    d = S.smin(d, arm, 0.05)
    return d


BONE_REGION = {
    "spine": "Body_Torso", "chest": "Body_Torso", "hips": "Body_Pelvis", "head": "Body_Neck",
    "upperarm.l": "Body_UpperArms", "upperarm.r": "Body_UpperArms",
    "lowerarm.l": "Body_Forearms", "lowerarm.r": "Body_Forearms",
    "wrist.l": "Body_Hands", "wrist.r": "Body_Hands", "hand.l": "Body_Hands", "hand.r": "Body_Hands",
    "upperleg.l": "Body_Thighs", "upperleg.r": "Body_Thighs",
    "lowerleg.l": "Body_Shins", "lowerleg.r": "Body_Shins",
    "foot.l": "Body_Feet", "foot.r": "Body_Feet", "toes.l": "Body_Feet", "toes.r": "Body_Feet",
}


def fix_weights(ob, arm):
    W = cc.get_weights(ob)
    co = cc.vcoords(ob)
    n = len(co)
    z = lambda name: W.get(name, np.zeros(n, np.float32))
    x = co[:, 0]
    ax = np.abs(x)
    # no cross-side influence
    for name in list(W):
        if name.endswith(".l"):
            W[name][x < -0.02] = 0
        if name.endswith(".r"):
            W[name][x > 0.02] = 0
    # neck: smooth chest -> head ramp
    t = np.clip((co[:, 2] - 1.17) / (1.29 - 1.17), 0, 1)
    t = t * t * (3 - 2 * t)
    neck = (co[:, 2] > 1.12) & (ax < 0.12)
    for name in W:
        if name not in ("head", "chest"):
            W[name][neck] = 0
    W["chest"][neck] = 1 - t[neck]
    W["head"][neck] = t[neck]
    # rigid fists (the hand bone carries the grip)
    for s, sg in (("l", 1), ("r", -1)):
        xs = x * sg
        for name in W:
            W[name][xs > 0.79] = 0
        W["hand." + s][xs > 0.79] = 1.0
        # wrist blend
        # forearm rigid to lowerarm, a short wrist ring blends into the rigid fist: the KayKit hand twist
        # (up to ~110 deg) then rotates round cross-sections onto themselves instead of candy-wrapping.
        m = (xs > 0.42) & (xs <= 0.79)
        tt = np.clip((xs - 0.735) / 0.035, 0, 1)
        tt = tt * tt * (3 - 2 * tt)
        tt = np.where(xs < 0.56, 0.0, tt)
        el = np.clip((xs - 0.42) / 0.14, 0, 1)
        el = el * el * (3 - 2 * el)
        for name in W:
            if name not in ("lowerarm." + s, "hand." + s, "upperarm." + s):
                W[name][m] = 0
        W["upperarm." + s][m] = np.where(xs[m] < 0.56, 1 - el[m], 0)
        W["lowerarm." + s][m] = np.where(xs[m] < 0.56, el[m], 1 - tt[m])
        W["hand." + s][m] = np.where(xs[m] < 0.56, 0, tt[m])
        # feet: below ankle rigid to foot/toes
        m = (xs > 0.06) & (co[:, 2] < 0.10)
        toe = np.clip((-co[:, 1] - 0.08) / 0.08, 0, 1)
        for name in W:
            W[name][m] = 0
        W["foot." + s][m] = (1 - toe[m])
        W["toes." + s][m] = toe[m]
    cc.set_weights(ob, arm, W)
    cc.smooth_weights(ob, ["chest", "spine", "hips", "upperleg.l", "upperleg.r"],
                      factor=0.5, repeat=4)
    cc.tidy_weights(ob)


def region_split(ob, arm):
    """Split into region meshes by dominant bone, preserving smooth normals across seams."""
    import bmesh
    me = ob.data
    # custom normals = the joined smooth normals
    me.normals_split_custom_set_from_vertices([v.normal[:] for v in me.vertices])
    W = cc.get_weights(ob)
    names = list(W)
    mat = np.stack([W[nm] for nm in names], axis=1)
    dom = np.array(names)[np.argmax(mat, axis=1)]
    vreg = np.array([BONE_REGION.get(d, "Body_Torso") for d in dom])
    fv = [list(p.vertices) for p in me.polygons]
    freg = []
    for verts in fv:
        regs = [vreg[v] for v in verts]
        freg.append(max(set(regs), key=regs.count))
    freg = np.array(freg)
    out = []
    for reg in sorted(set(freg)):
        dup = ob.copy()
        dup.data = ob.data.copy()
        dup.name = reg
        dup.data.name = reg
        bpy.context.scene.collection.objects.link(dup)
        bm = bmesh.new()
        bm.from_mesh(dup.data)
        bm.faces.ensure_lookup_table()
        kill = [f for f in bm.faces if freg[f.index] != reg]
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bm.to_mesh(dup.data)
        bm.free()
        out.append(dup)
    bpy.data.objects.remove(ob, do_unlink=True)
    return out


def build(name):
    b = BUILDS[name]
    arm = cc.new_scene()
    ob = cc.sdf_to_mesh("Body", lambda P: body_sdf(P, b), (-0.98, -0.26, -0.01), (0.98, 0.22, 1.36),
                        voxel=0.0075, target_faces=9000)
    cc.set_material(ob, "skin")

    def blush(co, nn):
        m = np.ones((len(co), 3), np.float32)
        # warm knees, elbows and knuckles
        for c, r in (((0.171, -0.06, 0.29), 0.06), ((-0.171, -0.06, 0.29), 0.06),
                     ((0.88, -0.02, 1.07), 0.06), ((-0.88, -0.02, 1.07), 0.06)):
            d = np.linalg.norm(co - np.array(c), axis=1)
            w = np.clip(1 - d / r, 0, 1) * 0.12
            m *= np.stack([1 - w * 0.1, 1 - w, 1 - w * 0.9], axis=1)
        return m

    cc.shade_colors(ob, ao=0.25, grad=(0.86, 1.0), zr=(0.0, 1.3), extra=blush)
    cc.parent_auto(ob, arm)
    fix_weights(ob, arm)
    os.makedirs(cc.ROOT + "/tools/charart/cache", exist_ok=True)
    full = ob.copy()
    full.data = ob.data.copy()
    full.name = "BodyFull"
    bpy.context.scene.collection.objects.link(full)
    parts = region_split(ob, arm)
    for p in parts:
        cc.tidy_weights(p)
    print("body", name, "tris", cc.mesh_stats(parts))
    cc.export_glb(f"{cc.OUT}/body/{name}.glb", arm, parts)
    bpy.ops.wm.save_as_mainfile(filepath=f"{cc.ROOT}/tools/charart/cache/body_{name}.blend")
    return arm, parts


import bpy  # noqa: E402

if __name__ == "__main__":
    which = sys.argv[1:] or list(BUILDS)
    for nm in which:
        build(nm)
    cc.finish()
