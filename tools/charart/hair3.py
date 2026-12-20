"""v3 hair: sculpted clump strips instead of tube locks.

Every 'lock' a v1 style lays out (Grid.chain calls) becomes a tapered, arched ribbon lying on the head and is
thickened, subdivided and smoothed: big sculpted clumps with clean edges (Dreamlight-like), layered over a smooth scalp cap.
Spheres/ellipsoids (buns, curls, braids) stay as SDF volumes. Painted gradient: darker roots, lighter tips.
Run: python tools/charart/hair3.py [build] [style ...]  -> assets/custom/characters/v2/hair[/<build>]/<style>.glb
"""
import sys
import os
import math
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
import cc
import sdf as S
import hair as H
import hair2
import fit2

OUT2 = cc.OUT + "/v2"
_RIBBONS = []
_orig_chain = hair2._orig_chain


def _record(self, pts, radii, k=0.0, pad=0.02):
    _RIBBONS.append((np.asarray(pts, np.float32), np.asarray(radii, np.float32)))


def ribbon_mesh(name, ribbons, width_scale=2.3, thick=0.007, arch=0.32):
    verts, faces, tvals = [], [], []
    for pts, radii in ribbons:
        if len(pts) < 2:
            continue
        # resample to a smooth curve
        seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
        L = np.concatenate([[0], np.cumsum(seg)])
        if L[-1] < 1e-4:
            continue
        m = max(6, int(L[-1] / 0.012))
        ts = np.linspace(0, L[-1], m)
        P = np.stack([np.interp(ts, L, pts[:, i]) for i in range(3)], 1)
        R = np.interp(ts, L, radii)
        T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9
        out = P - H.C
        below = P[:, 2] < H.C[2] - 0.2
        out[below, 2] = 0.0
        out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-9
        B = np.cross(T, out)
        B /= np.linalg.norm(B, axis=1, keepdims=True) + 1e-9
        N = np.cross(B, T)
        base = len(verts)
        cols = 5
        for i in range(m):
            t = i / (m - 1)
            w = R[i] * width_scale * (1 - 0.85 * t ** 2.2)   # clumps taper to a soft point
            for c in range(cols):
                u = c / (cols - 1) * 2 - 1
                lift = (1 - u * u) * arch * w
                verts.append(P[i] + B[i] * u * w + N[i] * (lift - 0.004))
                tvals.append(t)
        for i in range(m - 1):
            for c in range(cols - 1):
                a = base + i * cols + c
                faces.append((a, a + 1, a + cols + 1, a + cols))
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    sol = ob.modifiers.new("sol", "SOLIDIFY")
    sol.thickness = thick
    sol.offset = -1
    sol.use_even_offset = True
    sub = ob.modifiers.new("sub", "SUBSURF")
    sub.levels = 1
    sub.render_levels = 1
    cc.apply_mods(ob)
    cc.shade_smooth(ob)
    return ob


def shade_clumps(ob):
    """two-tone painted gradient: darker roots/underside, lighter tips & outer surface, a soft sheen band."""
    co = cc.vcoords(ob)
    depth = np.clip(H.head_env_noears(co) / 0.06, 0, 1)
    up = np.clip((co[:, 2] - 1.25) / 0.5, 0, 1)

    def extra(c, nn):
        band = np.exp(-((c[:, 2] - 1.66) / 0.04) ** 2) * np.clip(nn[:, 2] * 0.8 + 0.3, 0, 1)
        m = 0.6 + 0.28 * depth + 0.1 * (1 - up) * 0 + 0.18 * band
        return np.repeat(np.clip(m, 0, 1)[:, None], 3, 1)
    cc.shade_colors(ob, ao=0.5, grad=(0.95, 1.0), zr=(1.0, 1.75), extra=extra)


def build(style, bname="slim"):
    arm, body, hm = hair2.setup(bname)
    bpy.data.objects.remove(body, do_unlink=True)
    S.Grid.chain = _record
    H.cap = hair2._orig_cap
    _RIBBONS.clear()
    label, fn = H.STYLES[style]
    lo, hi = (-0.42, -0.40, 0.55 if style in H.LONG else 1.15), (0.42, 0.42, 1.98)
    G = S.Grid(lo, hi, 0.0055)
    T = S.Grid(lo, hi, 0.0055) if style in H.HAS_TOP else None
    extra = fn(G, T) if T is not None else fn(G)
    if style != "undercut":
        hair2.flyaways(G, 5, hash(style) % 100)
    # smooth scalp cap (+ any SDF volumes the style added)
    cap = cc.grid_to_mesh("HairCap", G, target_faces=3500)
    cc.delete_faces(cap, lambda c: H.head_env_noears(c) < -0.012)
    clumps = ribbon_mesh("HairClumps", list(_RIBBONS))
    hair = cc.join([cap, clumps], "Hair")
    if len(hair.data.polygons) > 16000:
        dm = hair.modifiers.new("dec", "DECIMATE")
        dm.ratio = 16000 / len(hair.data.polygons)
        cc.apply_mods(hair)
        cc.shade_smooth(hair)
    cc.set_material(hair, "hair")
    shade_clumps(hair)
    cut = H.hat_cut(hair)
    tops = []
    if cut is not None:
        cut.name = cut.data.name = "HairTopCap"
        tops.append(cut)
    if T is not None and T.d.min() < 0:
        top = cc.grid_to_mesh("HairTop", T, target_faces=4000)
        cc.delete_faces(top, lambda c: H.head_env_noears(c) < 0.02)
        cc.set_material(top, "hair")
        shade_clumps(top)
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
    hair2.weights(hair, arm, style in H.LONG, hm)
    obs = [hair]
    for t in tops:
        cc.rigid(t, arm, "Head")
        obs.append(t)
    if ties:
        hair2.weights(ties, arm, style in H.LONG, hm)
        obs.append(ties)
    path = f"{OUT2}/hair/{style}.glb" if bname == "slim" else f"{OUT2}/hair/{bname}/{style}.glb"
    cc.export_glb(path, arm, obs)
    print("v3 hair", style, bname, cc.mesh_stats(obs))


if __name__ == "__main__":
    args = sys.argv[1:]
    bname = args.pop(0) if args and args[0] in ("slim", "sturdy", "elder", "child", "soft") else "slim"
    for st in args or list(H.STYLES):
        build(st, bname)
    cc.finish()
