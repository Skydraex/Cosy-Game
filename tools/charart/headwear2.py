"""v2 hats / glasses / beard fitted to the humanoid heads (v1 generators run in old head space, mapped back).
Run: python tools/charart/headwear2.py [build] [id ...]
"""
import sys
import os
import json
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import cc
import sdf as S
import hair as H
import headwear as HW
import fit2
import hair2

OUT2 = cc.OUT + "/v2"
FAB = {"straw_hat": "linen", "beret": "felt", "beanie": "knit", "witch_hat": "felt", "flower_crown": None, "bandana": "linen",
       "cap": "felt", "bear_hat": "felt", "rain_hat": "leather"}


def glasses(h, arm):
    L = fit2.landmarks(arm)
    b = arm.data.bones
    eyes = [np.array(b["LeftEye"].head_local), np.array(b["RightEye"].head_local)]
    h.lo = np.array([-0.2, eyes[0][1] - 0.15, eyes[0][2] - 0.1], np.float32)
    h.hi = np.array([0.2, eyes[0][1] + 0.18, eyes[0][2] + 0.1], np.float32)
    y = eyes[0][1] - 0.035
    R = 0.032
    for e in eyes:
        c = (e[0], y, e[2])
        h.layer("primary", lambda P, c=c: S.torus(P, c, R, 0.0045, "y"))
        sx = np.sign(e[0])
        arm_pts = np.array([(e[0] + sx * R, y + 0.004, e[2] + 0.006), (sx * 0.085, y + 0.03, e[2] + 0.012),
                            (sx * 0.088, y + 0.12, e[2] - 0.004)], np.float32)
        h.layer("primary", lambda P, a=arm_pts: HW._chain(P, a, 0.004))
    h.layer("primary", lambda P: S.capsule(P, (eyes[1][0] + R * 0.9, y - 0.003, eyes[0][2] + 0.006),
                                         (eyes[0][0] - R * 0.9, y - 0.003, eyes[0][2] + 0.006), 0.0045))
    h.target = 2500
    # built in the real head's space: the v1 cull ("inside the OLD head envelope") would delete it wherever the old head
    # happens to overlap this build's eyes (elder: every face was culled, an empty file)
    h.cull_inside = False
    return dict(label="Round Glasses", colours={"primary": "Frames"})


def beard(h, arm, bname, body_sdf):
    import pickle
    import mhbase as M
    ex = pickle.load(open(f"{cc.ROOT}/tools/charart/cache/v2_{bname}_extra.pkl", "rb"))
    J = ex["joints"]
    sk = M.skeleton()
    jp = lambda bn, end="head": J[sk["bones"][bn][end]]
    mo = (jp("oris01") + jp("oris05")) / 2
    chin = np.array([0.0, mo[1], mo[2] - 0.05])
    ear_z = np.array(arm.data.bones["LeftEye"].head_local)[2] - 0.035
    h.lo = np.array([-0.17, mo[1] - 0.1, chin[2] - 0.2], np.float32)
    h.hi = np.array([0.17, mo[1] + 0.2, ear_z + 0.05], np.float32)
    rng = np.random.RandomState(9)

    def jaw(P):
        d = body_sdf(P) - 0.018
        x = np.abs(P[..., 0])
        line = mo[2] - 0.012 + (ear_z - mo[2]) * np.clip((x - 0.03) / 0.06, 0, 1) ** 1.5
        mask = np.maximum(P[..., 2] - line, P[..., 1] - (mo[1] + 0.09))
        mask = np.maximum(mask, (chin[2] - 0.035) - P[..., 2])
        return S.smax(d, mask, 0.01)
    h.layer("hair", jaw)
    for i in range(18):
        a = rng.uniform(-1, 1)
        c = np.array([a * 0.055, mo[1] + 0.035 * abs(a) + 0.015, chin[2] - rng.uniform(-0.01, 0.05)], np.float32)
        r = rng.uniform(0.028, 0.04)
        h.layer("hair", lambda P, c=c, r=r: S.sphere(P, c, r))
    h.layer("hair", lambda P: S.round_cone(P, (0, mo[1] + 0.025, chin[2] - 0.01), (0, mo[1] + 0.04, chin[2] - 0.11), 0.04, 0.014))
    h.cull_inside = False
    for sx in (1, -1):
        h.layer("hair", lambda P, sx=sx: S.round_cone(P, (sx * 0.004, mo[1] - 0.006, mo[2] + 0.012),
                                                    (sx * 0.04, mo[1] + 0.008, mo[2] - 0.0), 0.012, 0.006))
    h.target = 4000
    return dict(label="Bushy Beard", colours={"hair": "Beard (hair colour)"}, keeps_hair_top=True)


def build(pid, bname):
    arm, body, hm = hair2.setup(bname)
    S.Grid.chain = hair2._orig_chain       # hats keep the v1 blending
    H.cap = hair2._orig_cap
    bsdf = fit2.body_sdf(body) if pid == "beard" else None
    bpy.data.objects.remove(body, do_unlink=True)
    h = HW.Hat()
    folder = "acc" if pid in ("glasses", "beard") else "hat"
    if pid == "glasses":
        meta = glasses(h, arm)
        ob = h.build_mesh("Glasses", voxel=0.0018)
    elif pid == "beard":
        meta = beard(h, arm, bname, bsdf)
        ob = h.build_mesh("Beard", voxel=0.0025)
    else:
        fn = HW.HATS[pid]
        meta = fn(h)
        ob = h.build_mesh("Hat" if folder == "hat" else "Beard", voxel=0.0045)
        hm.map_object(ob)
    cc.rigid(ob, arm, "Head")
    path = f"{OUT2}/{folder}/{pid}.glb" if bname == "slim" else f"{OUT2}/{folder}/{bname}/{pid}.glb"
    cc.export_glb(path, arm, [ob])
    meta.update(slot=folder, id=pid, tris=cc.mesh_stats([ob]), materials=sorted({m.name for m in ob.data.materials}))
    meta.setdefault("hides", [])
    if folder == "hat" and not meta.get("keeps_hair_top"):
        meta["hides"].append("HairTop")
    if FAB.get(pid):
        meta["fabric"] = {"primary": FAB[pid], "secondary": FAB[pid]}
    if pid == "beard":
        meta["fabric"] = {"hair": "hair"}
    os.makedirs(f"{cc.ROOT}/tools/charart/cache/meta2", exist_ok=True)
    json.dump(meta, open(f"{cc.ROOT}/tools/charart/cache/meta2/{folder}_{pid}.json", "w"), indent=1)
    print("v2 head", folder, pid, bname, meta["tris"])


if __name__ == "__main__":
    args = sys.argv[1:]
    bname = args.pop(0) if args and args[0] in ("slim", "sturdy", "elder", "child", "soft", "slim_m", "sturdy_m", "elder_m") else "slim"
    for pid in args or (list(HW.HATS) + ["glasses", "beard"]):
        build(pid, bname)
    cc.finish()
