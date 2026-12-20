"""v2 hair: the v1 lock-based styles, fitted to the new humanoid heads.
Run: python tools/charart/hair2.py [style ...] -> assets/custom/characters/v2/hair/<style>.glb
"""
import sys
import os
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import cc
import sdf as S
import hair as H
import fit2

OUT2 = cc.OUT + "/v2"


def setup(build="slim"):
    arm, body = fit2.open_body(build)
    hm = fit2.HeadMap(body, arm)
    H.head_env_noears = hm.head_old
    H.head_env = hm.head_old
    H._rcache.clear()
    return arm, body, hm


def weights(ob, arm, long_hair, hm):
    co = cc.vcoords(ob)
    if not long_hair:
        cc.rigid(ob, arm, "Head")
        return
    nz = fit2.landmarks(arm)["neck"][2]
    t = np.clip((co[:, 2] - (nz - 0.04)) / 0.1, 0, 1)
    t = t * t * (3 - 2 * t)
    cc.set_weights(ob, arm, {"Head": t, "UpperChest": 1 - t})


def build(style, bname="slim"):
    arm, body, hm = setup(bname)
    bpy.data.objects.remove(body, do_unlink=True)
    label, fn = H.STYLES[style]
    lo, hi = (-0.42, -0.40, 0.55 if style in H.LONG else 1.15), (0.42, 0.42, 1.98)
    G = S.Grid(lo, hi, 0.0055)
    T = S.Grid(lo, hi, 0.0055) if style in H.HAS_TOP else None
    extra = fn(G, T) if T is not None else fn(G)
    obs = []
    hair = cc.grid_to_mesh("Hair", G, target_faces=7000 if style in H.LONG else 5500)
    cc.delete_faces(hair, lambda c: H.head_env_noears(c) < -0.012)
    cc.set_material(hair, "hair")
    H.shade_hair(hair)
    cut = H.hat_cut(hair)
    tops = []
    if cut is not None:
        cut.name = cut.data.name = "HairTopCap"
        tops.append(cut)
    if T is not None:
        top = cc.grid_to_mesh("HairTop", T, target_faces=4000)
        cc.delete_faces(top, lambda c: H.head_env_noears(c) < 0.02)
        cc.set_material(top, "hair")
        H.shade_hair(top)
        tops.append(top)
    ties = None
    if style == "man_bun":
        ties = H.tie_mesh("HairTies", [extra + np.array([0, -0.06, -0.01], np.float32)], [np.array([0, 1, 0.3])], 0.06, 0.014)
    elif style == "pigtails":
        ties = H.tie_mesh("HairTies", [a for a, n in extra], [n for a, n in extra], 0.05, 0.016)
    elif style == "ponytail":
        ties = H.tie_mesh("HairTies", [extra + np.array([0, 0.05, 0.0], np.float32)], [np.array([0, 1, 0])], 0.05, 0.016)
    elif style == "braids":
        ties = H.tie_mesh("HairTies", extra, [np.array([0, 0, 1])] * 2, 0.034, 0.014)
    if ties is not None:
        cc.set_material(ties, "secondary")
        cc.shade_colors(ties, ao=0.3)
    for o in [hair] + tops + ([ties] if ties else []):
        hm.map_object(o)
    weights(hair, arm, style in H.LONG, hm)
    obs.append(hair)
    for t in tops:
        cc.rigid(t, arm, "Head")
        obs.append(t)
    if ties:
        weights(ties, arm, style in H.LONG, hm)
        obs.append(ties)
    cc.export_glb(f"{OUT2}/hair/{style}.glb" if bname == "slim" else f"{OUT2}/hair/{bname}/{style}.glb", arm, obs)
    print("v2 hair", style, cc.mesh_stats(obs))


if __name__ == "__main__":
    args = sys.argv[1:]
    bname = args.pop(0) if args and args[0] in ("slim", "sturdy", "elder", "child") else "slim"
    for st in args or list(H.STYLES):
        build(st, bname)
    cc.finish()
