"""Hats and face accessories (rigid to the head bone, one size fits all face shapes + hair caps).

Run: python tools/charart/headwear.py [id ...] -> assets/custom/characters/hat/<id>.glb, acc/glasses.glb
"""
import sys
import os
import math
import json
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cc
import sdf as S
import face as F
import hair as H
from clothing import FIXED, majority_filter

C = H.C


class Hat:
    def __init__(self):
        self.layers = []
        self.paints = []
        self.lo = np.array([-0.5, -0.5, 1.2], np.float32)
        self.hi = np.array([0.5, 0.5, 2.12], np.float32)
        self.target = 5000
        self.shade_extra = None

    def layer(self, slot, fn):
        self.layers.append((slot, fn))

    def paint(self, slot, pred, layer_slot=None):
        self.paints.append((slot, pred, layer_slot))

    def build_mesh(self, name, voxel=0.0045):
        G = S.Grid(self.lo, self.hi, voxel)
        d = None
        for slot, fn in self.layers:
            x = fn(G.P)
            d = x if d is None else np.minimum(d, x)
        G.d = d
        ob = cc.grid_to_mesh(name, G, target_faces=self.target)
        cc.delete_faces(ob, lambda c: H.head_env_noears(c) < -0.02)
        n = len(ob.data.polygons)
        c = np.zeros(n * 3, np.float32)
        ob.data.polygons.foreach_get("center", c)
        c = c.reshape(-1, 3)
        dist = np.stack([np.abs(fn(c)) for _s, fn in self.layers], 1)
        dist -= np.arange(len(self.layers))[None, :] * 0.0008
        slots = [s for s, _ in self.layers]
        face_slot = np.array([slots[i] for i in np.argmin(dist, 1)], dtype=object)
        for slot, pred, ls in self.paints:
            m = pred(c)
            if ls is not None:
                m &= face_slot == ls
            face_slot[m] = slot
        face_slot = majority_filter(ob, face_slot, 2)
        names = []
        for s_ in face_slot:
            if s_ not in names:
                names.append(s_)
        ob.data.materials.clear()
        for s_ in names:
            ob.data.materials.append(cc.material(s_))
        ob.data.polygons.foreach_set("material_index", np.array([names.index(s_) for s_ in face_slot], np.int32))
        cc.split_fixed_by_vertex(ob)
        cc.shade_colors(ob, fixed={k: v for k, v in FIXED.items() if k in names}, ao=0.4, grad=(0.88, 1.0),
                        zr=(1.4, 1.9), extra=self.shade_extra)
        return ob


def droop_disc(P, c, R, th, droop, wave=0.0, nwave=8, tilt=0.0):
    """Hat brim: a thin disc whose rim droops by `droop` (and optionally ripples)."""
    q = P - np.asarray(c, np.float32)
    r = np.sqrt(q[..., 0] ** 2 + q[..., 1] ** 2)
    ang = np.arctan2(q[..., 1], q[..., 0])
    z = q[..., 2] + droop * (r / R) ** 2 - wave * (r / R) ** 3 * np.sin(ang * nwave) - tilt * q[..., 1]
    Q = np.stack([q[..., 0], q[..., 1], z], -1)
    return S.ellipsoid(Q, (0, 0, 0), (R, R, th))


def crown_ring(elev_front, elev_back, off):
    pts = []
    for th in range(-180, 181, 10):
        el = elev_front + (elev_back - elev_front) * abs(th) / 180
        pts.append(H.surf(th, el, off))
    return np.array(pts, np.float32)


# ------------------------------------------------------------------ hats
def hat_straw(h):
    def crown(P):
        d = S.ellipsoid(P, (0, 0.01, 1.665), (0.262, 0.255, 0.19))
        return S.smax(d, 1.6 - P[..., 2] - 0.06 * P[..., 1], 0.02)
    h.layer("primary", crown)
    h.layer("primary", lambda P: droop_disc(P, (0, 0.01, 1.6), 0.44, 0.017, 0.05, wave=0.015, tilt=0.12))

    def band(P):
        d = S.ellipsoid(P, (0, 0.01, 1.665), (0.27, 0.263, 0.198))
        return S.smax(d, np.abs(P[..., 2] - 1.635 + 0.06 * P[..., 1]) - 0.025, 0.006)
    h.layer("secondary", band)
    fc = np.array([0.2, -0.17, 1.64], np.float32)
    for i in range(5):
        a = i * 2 * math.pi / 5
        pc = fc + np.array([math.cos(a) * 0.028, -0.01, math.sin(a) * 0.028], np.float32)
        h.layer("fixed_pink", lambda P, pc=pc: S.sphere(P, pc, 0.022))
    h.layer("fixed_yellow", lambda P: S.sphere(P, fc + np.array([0, -0.02, 0], np.float32), 0.016))

    def weave(co, nn):
        r = np.sqrt(co[:, 0] ** 2 + co[:, 1] ** 2)
        w = 0.93 + 0.07 * np.sin(r * 160) * np.sin(np.arctan2(co[:, 1], co[:, 0]) * 40 + co[:, 2] * 90)
        return np.repeat(w[:, None], 3, 1)
    h.shade_extra = weave
    return dict(label="Straw Sun Hat", colours={"primary": "Straw", "secondary": "Ribbon"})


def hat_beret(h):
    rot = S.rot_y(-14) @ S.rot_x(6)
    h.layer("primary", lambda P: S.ellipsoid(P, (0.05, 0.02, 1.715), (0.30, 0.29, 0.105), rot))
    h.layer("primary", lambda P: S.capsule(P, (0.02, 0.02, 1.79), (0.025, 0.02, 1.83), 0.014))
    ring = crown_ring(44, 30, 0.045)
    h.layer("secondary", lambda P: _chain(P, ring, 0.02))
    return dict(label="Painter's Beret", colours={"primary": "Beret", "secondary": "Band"})


def _chain(P, pts, r):
    d = np.full(P.shape[:-1], 1.0, np.float32)
    for i in range(len(pts) - 1):
        d = np.minimum(d, S.capsule(P, pts[i], pts[i + 1], r))
    return d


def hat_beanie(h):
    def dome(P):
        d = H.head_env_noears(P) - 0.06 - 0.003 * np.sin(np.arctan2(P[..., 1], P[..., 0]) * 30)
        return S.smax(d, H.hairline_mask(front=1.6, temple=1.56, side=1.53, back=1.46)(P), 0.01)
    h.layer("primary", dome)

    def cuff(P):
        d = H.head_env_noears(P) - 0.078 - 0.003 * np.sin(np.arctan2(P[..., 1], P[..., 0]) * 40)
        hl = H.hairline_mask(front=1.6, temple=1.56, side=1.53, back=1.46)
        band = np.maximum(hl(P), -(hl(P) + 0.065))
        return S.smax(d, band, 0.012)
    h.layer("secondary", cuff)
    h.layer("secondary", lambda P: S.sphere(P, (0, 0.03, 1.835), 0.07) + 0.004 * S.noise3(P, 90))
    return dict(label="Cosy Beanie", colours={"primary": "Knit", "secondary": "Cuff & pompom"})


def hat_witch(h):
    h.hi = np.array([0.5, 0.5, 2.25], np.float32)
    h.layer("primary", lambda P: droop_disc(P, (0, 0.01, 1.6), 0.46, 0.018, 0.03, wave=0.03, nwave=7, tilt=0.1))

    def cone(P):
        a = S.round_cone(P, (0, 0.015, 1.62), (0, 0.06, 1.88), 0.245, 0.09)
        b = S.round_cone(P, (0, 0.06, 1.88), (0.02, 0.16, 2.02), 0.09, 0.035)
        c = S.round_cone(P, (0.02, 0.16, 2.02), (0.06, 0.27, 2.03), 0.035, 0.012)
        return S.smin(S.smin(a, b, 0.03), c, 0.02)
    h.layer("primary", cone)
    h.layer("secondary", lambda P: S.smax(S.round_cone(P, (0, 0.015, 1.62), (0, 0.06, 1.88), 0.252, 0.097),
                                          np.abs(P[..., 2] - 1.665) - 0.03, 0.006))
    h.layer("fixed_brass", lambda P: S.rbox(P, (0, -0.215, 1.665), (0.04, 0.012, 0.035), 0.01))
    return dict(label="Wide-brim Witchy Hat", colours={"primary": "Hat", "secondary": "Band"})


def hat_flower_crown(h):
    ring = crown_ring(42, 22, 0.045)
    h.layer("fixed_leaf", lambda P: _chain(P, ring, 0.016))
    rng = np.random.RandomState(4)
    for i, th in enumerate(range(-160, 181, 40)):
        el = 42 + (22 - 42) * abs(th) / 180
        base = H.surf(th, el, 0.05)
        out = (base - C)
        out /= np.linalg.norm(out)
        slot = "primary" if i % 2 == 0 else "secondary"
        tang = np.cross(out, np.array([0, 0, 1], np.float32))
        tang /= np.linalg.norm(tang) + 1e-6
        up = np.cross(tang, out)
        for j in range(5):
            a = j * 2 * math.pi / 5 + rng.uniform(0, 1)
            pc = base + (tang * math.cos(a) + up * math.sin(a)) * 0.03 + out * 0.012
            h.layer(slot, lambda P, pc=pc: S.sphere(P, pc, 0.024))
        h.layer("fixed_yellow", lambda P, c=base + out * 0.03: S.sphere(P, c, 0.017))
        for side in (-1, 1):
            lc = H.surf(th + side * 16, el, 0.05)
            h.layer("fixed_leaf", lambda P, lc=lc, t=tang * side: S.ellipsoid(P, lc, (0.03, 0.03, 0.012), _basis(t)))
    h.target = 6000
    return dict(label="Flower Crown", colours={"primary": "Flowers A", "secondary": "Flowers B"}, keeps_hair_top=True)


def _basis(t):
    t = np.asarray(t, np.float32)
    t /= np.linalg.norm(t) + 1e-6
    up = np.array([0, 0, 1], np.float32)
    n = np.cross(t, up)
    n /= np.linalg.norm(n) + 1e-6
    return np.stack([t, np.cross(n, t), n], 1)


def hat_bandana(h):
    mask = H.hairline_mask(front=1.62, temple=1.58, side=1.54, back=1.47)
    h.layer("primary", lambda P: S.smax(H.head_env_noears(P) - 0.052, mask(P), 0.01))
    kc = H.surf(180, 18, 0.06)
    h.layer("primary", lambda P: S.ellipsoid(P, kc, (0.045, 0.035, 0.035)))
    for s in (1, -1):
        tip = kc + np.array([s * 0.07, 0.04, -0.15], np.float32)
        h.layer("primary", lambda P, tip=tip: S.smax(S.round_cone(P, kc, tip, 0.04, 0.02),
                                                     np.abs((P[..., 1] - kc[1]) - 0.0) - 0.014, 0.006))

    def dots(c):
        q = c * np.array([1, 1, 1]) / 0.06
        f = np.abs(np.sin(q[:, 0] * 3.1) * np.sin(q[:, 1] * 3.1) * np.sin(q[:, 2] * 3.1))
        return f > 0.62
    h.paint("secondary", dots, "primary")
    return dict(label="Polka Bandana", colours={"primary": "Bandana", "secondary": "Dots"})


def hat_cap(h):
    def dome(P):
        d = H.head_env_noears(P) - 0.058
        d = S.smin(d, S.ellipsoid(P, (0, -0.02, 1.72), (0.3, 0.3, 0.12)), 0.05)
        return S.smax(d, H.hairline_mask(front=1.62, temple=1.6, side=1.56, back=1.5)(P), 0.012)
    h.layer("primary", dome)
    h.layer("secondary", lambda P: S.smax(droop_disc(P, (0, -0.26, 1.615), 0.15, 0.014, 0.02), P[..., 1] + 0.2, 0.01))
    h.layer("secondary", lambda P: S.sphere(P, (0, -0.02, 1.835), 0.022))
    return dict(label="Newsboy Cap", colours={"primary": "Cap", "secondary": "Peak & button"})


HATS = {"straw_hat": hat_straw, "beret": hat_beret, "beanie": hat_beanie, "witch_hat": hat_witch,
        "flower_crown": hat_flower_crown, "bandana": hat_bandana, "cap": hat_cap}


def acc_glasses(h):
    h.lo = np.array([-0.32, -0.36, 1.3], np.float32)
    h.hi = np.array([0.32, 0.1, 1.55], np.float32)
    ez = F.SHAPES["round"]["eye_z"] + F.HEAD_DZ
    y = -0.29
    for s in (1, -1):
        c = (s * 0.098, y, ez)
        h.layer("primary", lambda P, c=c: S.torus(P, c, 0.058, 0.0085, "y"))
        arm_pts = [(s * 0.155, y + 0.01, ez + 0.01), (s * 0.27, -0.1, ez + 0.02), (s * 0.285, 0.03, ez - 0.01)]
        h.layer("primary", lambda P, a=arm_pts: _chain(P, a, 0.007))
    h.layer("primary", lambda P: S.capsule(P, (-0.04, y - 0.005, ez + 0.01), (0.04, y - 0.005, ez + 0.01), 0.008))
    h.target = 2000
    return dict(label="Round Glasses", colours={"primary": "Frames"})


def build(pid, fn, folder):
    arm = cc.new_scene()
    h = Hat()
    meta = fn(h)
    ob = h.build_mesh("Hat" if folder == "hat" else "Glasses", voxel=0.0045 if folder == "hat" else 0.0025)
    cc.rigid(ob, arm, "head")
    cc.export_glb(f"{cc.OUT}/{folder}/{pid}.glb", arm, [ob])
    meta.update(slot=folder, id=pid, tris=cc.mesh_stats([ob]), materials=sorted({m.name for m in ob.data.materials}))
    meta.setdefault("hides", [])
    if folder == "hat" and not meta.get("keeps_hair_top"):
        meta["hides"].append("HairTop")
    os.makedirs(f"{cc.ROOT}/tools/charart/cache/meta", exist_ok=True)
    with open(f"{cc.ROOT}/tools/charart/cache/meta/{folder}_{pid}.json", "w") as f:
        json.dump(meta, f, indent=1)
    print("built", folder, pid, meta["tris"])


import bpy  # noqa: E402

if __name__ == "__main__":
    want = sys.argv[1:]
    for pid, fn in HATS.items():
        if not want or pid in want:
            build(pid, fn, "hat")
    if not want or "glasses" in want:
        build("glasses", acc_glasses, "acc")
    cc.finish()
