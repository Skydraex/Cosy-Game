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


_orig_chain = S.Grid.chain
_orig_cap = H.cap


def _chain(self, pts, radii, k=0.0, pad=0.02):
    # sculpted clumps: much tighter blending between locks so each clump reads, slightly chunkier locks
    return _orig_chain(self, pts, np.asarray(radii) * 1.08, k * 0.35, pad)


def _cap(G, thick=0.035, k=0.018, **hl):
    return _orig_cap(G, thick * 0.55, k, **hl)


def flyaways(G, n=7, seed=1):
    rng = np.random.RandomState(seed)
    for i in range(n):
        th = rng.uniform(-170, 170)
        el = rng.uniform(40, 85)
        p = H.lock_path((th, el), (th + rng.uniform(-30, 30), el - rng.uniform(15, 30)), 7, (0.05, 0.085), bulge=0.02)
        G.chain(p, H.taper(7, 0.014, 0.004, 1.2), 0.004)


def shade_hair2(ob):
    """two-tone: darker roots/inside of clumps, lighter outer surface and tips + sheen band."""
    co = cc.vcoords(ob)
    depth = np.clip(H.head_env_noears(co) / 0.07, 0, 1)

    def extra(c, nn):
        z = c[:, 2]
        band = np.exp(-((z - 1.66) / 0.035) ** 2) * np.clip(nn[:, 2] * 0.8 + 0.3, 0, 1)
        m = (0.62 + 0.3 * depth) + 0.22 * band
        return np.repeat(np.clip(m, 0, 1)[:, None], 3, 1)
    cc.shade_colors(ob, ao=0.65, grad=(0.92, 1.0), zr=(1.0, 1.75), extra=extra)


def setup(build="slim"):
    arm, body = fit2.open_body(build)
    hm = fit2.HeadMap(body, arm)
    H.head_env_noears = hm.head_old
    H.head_env = hm.head_old
    H._rcache.clear()
    S.Grid.chain = _chain
    H.cap = _cap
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
    if style not in ("undercut",):
        flyaways(G, 6, hash(style) % 100)
    obs = []
    hair = cc.grid_to_mesh("Hair", G, target_faces=7000 if style in H.LONG else 5500)
    cc.delete_faces(hair, lambda c: H.head_env_noears(c) < -0.012)
    cc.set_material(hair, "hair")
    shade_hair2(hair)
    cut = H.hat_cut(hair)
    tops = []
    if cut is not None:
        cut.name = cut.data.name = "HairTopCap"
        tops.append(cut)
    if T is not None:
        top = cc.grid_to_mesh("HairTop", T, target_faces=4000)
        cc.delete_faces(top, lambda c: H.head_env_noears(c) < 0.02)
        cc.set_material(top, "hair")
        shade_hair2(top)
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
    bname = args.pop(0) if args and args[0] in ("slim", "sturdy", "elder", "child", "soft") else "slim"
    for st in args or list(H.STYLES):
        build(st, bname)
    cc.finish()
