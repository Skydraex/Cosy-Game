"""v2 outfits fitted to the humanoid bodies (mesh SDF + landmark-relative regions).

Run: python tools/charart/clothing2.py <build> [id ...]
  -> assets/custom/characters/v2/<slot>/<id>.glb (slim) or v2/<slot>/<build>/<id>.glb
"""
import sys
import os
import json
import math
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import cc
import sdf as S
import fit2
from clothing import FIXED, majority_filter

OUT2 = cc.OUT + "/v2"


def sm(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


class G2:
    def __init__(self, build, arm, body):
        self.build = build
        self.arm = arm
        self.body = body
        self.L = fit2.landmarks(arm)
        self.sdf = fit2.body_sdf(body)
        co = cc.vcoords(body)
        self.co = co
        self.layers = []
        self.paints = []
        self.lo = np.array([co[:, 0].min() - 0.12, co[:, 1].min() - 0.14, -0.03], np.float32)
        self.hi = np.array([co[:, 0].max() + 0.12, co[:, 1].max() + 0.16, self.L["head"][2] + 0.05], np.float32)
        self.skirt = None
        self.cape = False
        self.target = 12000
        self.voxel = 0.0065

    # --- body measurements
    def half_widths(self, z, band=0.01, xmax=None):
        """torso half-width (x) and depth (y range) at height z."""
        L = self.L
        xm = xmax if xmax is not None else abs(L["shoulder"][0]) * 0.95
        s = self.co[(np.abs(self.co[:, 2] - z) < band) & (np.abs(self.co[:, 0]) < xm)]
        if len(s) == 0:
            return 0.15, -0.1, 0.1
        return np.abs(s[:, 0]).max(), s[:, 1].min(), s[:, 1].max()

    def surface_y(self, x, z, t):
        lo, hi = -0.6, 0.2
        for _ in range(28):
            mid = (lo + hi) / 2
            if self.sdf(np.array([[x, mid, z]], np.float32))[0] - t < 0:
                hi = mid
            else:
                lo = mid
        return hi

    def layer(self, slot, fn):
        self.layers.append((slot, fn))

    def paint(self, slot, pred, layer_slot=None):
        self.paints.append((slot, pred, layer_slot))

    def build_mesh(self, name):
        G = S.Grid(self.lo, self.hi, self.voxel)
        bd = self.sdf(G.P)
        from scipy.ndimage import gaussian_filter
        bd = gaussian_filter(bd, 1.3)
        d = None
        for slot, fn in self.layers:
            x = fn(G.P, bd)
            d = x if d is None else np.minimum(d, x)
        G.d = d
        del bd
        ob = cc.grid_to_mesh(name, G, target_faces=self.target)
        del G
        cc.delete_faces(ob, lambda c: self.sdf(c) < -0.03)
        n = len(ob.data.polygons)
        c = np.zeros(n * 3, np.float32)
        ob.data.polygons.foreach_get("center", c)
        c = c.reshape(-1, 3)
        bdc = self.sdf(c)
        dist = np.stack([np.abs(fn(c, bdc)) for _s, fn in self.layers], 1)
        dist -= np.arange(len(self.layers))[None, :] * 0.0008
        slots = [s for s, _ in self.layers]
        fs = np.array([slots[i] for i in np.argmin(dist, 1)], dtype=object)
        for slot, pred, ls in self.paints:
            m = pred(c)
            if ls is not None:
                m &= fs == ls
            fs[m] = slot
        fs = majority_filter(ob, fs, 3)
        names = []
        for x in fs:
            if x not in names:
                names.append(x)
        ob.data.materials.clear()
        for x in names:
            ob.data.materials.append(cc.material(x))
        ob.data.polygons.foreach_set("material_index", np.array([names.index(x) for x in fs], np.int32))
        cc.split_fixed_by_vertex(ob)
        cc.shade_colors(ob, fixed={k: v for k, v in FIXED.items() if k in names}, ao=0.45, grad=(0.86, 1.0),
                        zr=(0.0, self.L["head"][2]))
        return ob


# ------------------------------------------------------------------ helpers
def zr(P, lo, hi):
    return np.maximum(lo - P[..., 2], P[..., 2] - hi)


def ax(P):
    return np.abs(P[..., 0])


def fold_noise(P, amp, freq=60.0, axis=2):
    """soft fabric folds: horizontal ripples (sleeves/trouser legs) modulated by a slow wave."""
    return amp * np.sin(P[..., axis] * freq + np.sin(P[..., 0] * 23) * 1.5) * (0.6 + 0.4 * np.sin(P[..., 1] * 17))


def bell(P, z_top, z_bot, rt, rb, c=(0.0, 0.0), wave=0.0, nwave=9, power=0.85):
    z = P[..., 2]
    t = np.clip((z_top - z) / (z_top - z_bot), 0, 1) ** power
    rx = rt[0] + (rb[0] - rt[0]) * t
    ry = rt[1] + (rb[1] - rt[1]) * t
    ang = np.arctan2(P[..., 1] - c[1], P[..., 0] - c[0])
    if wave:
        k = 1 + wave * t ** 1.5 * np.sin(ang * nwave)
        rx = rx * k
        ry = ry * k
    q = np.sqrt(((P[..., 0] - c[0]) / rx) ** 2 + ((P[..., 1] - c[1]) / ry) ** 2)
    side = (q - 1) * np.minimum(rx, ry)
    return np.maximum(side, np.maximum(z - z_top, z_bot - z))


def torso_top(g, slot, t, hem_z, sleeve_x, neck_r=None, neck_drop=0.0, puff=0.0, flare=0.0, loose=0.0, folds=0.0012):
    L = g.L
    nz = L["neck"][2] - 0.015
    nr = neck_r or 0.075
    sx = abs(L["shoulder"][0])
    cy = L["neck"][1]

    def fn(P, bd):
        x = ax(P)
        tt = t + puff * np.exp(-((x - (sx + 0.07)) / 0.06) ** 2) * (np.abs(P[..., 2] - L["shoulder"][2]) < 0.12)
        tt = tt + flare * sm((x - abs(L["elbow"][0])) / (sleeve_x - abs(L["elbow"][0]) + 1e-6)) ** 2
        tt = tt + loose * np.exp(-((P[..., 2] - L["spine"][2]) / 0.16) ** 2) * (x < sx)
        tt = tt + fold_noise(P, folds, 70, 0) * (x > sx + 0.05) + fold_noise(P, folds * 0.6, 50, 2) * (x < sx)
        region = np.maximum(hem_z - P[..., 2], x - sleeve_x)
        rxy = np.sqrt(P[..., 0] ** 2 + (P[..., 1] - cy) ** 2)
        zc = nz - neck_drop * sm(-(P[..., 1] - cy) / 0.1)
        hole = np.minimum(nr + neck_drop * 0.4 * sm(-(P[..., 1] - cy) / 0.1) - rxy, P[..., 2] - zc)
        region = np.maximum(region, hole)
        region = np.maximum(region, P[..., 2] - (L["neck"][2] + 0.04))
        return S.smax(bd - tt, region, 0.012)
    g.layer(slot, fn)


def band(g, slot, t, z0, z1, xmax=None, rib=True):
    xm = xmax if xmax is not None else abs(g.L["shoulder"][0]) + 0.02

    def fn(P, bd):
        r = np.maximum(zr(P, z0, z1), ax(P) - xm)
        e = 0.0018 * np.sin(np.arctan2(P[..., 1], P[..., 0]) * 60) if rib else 0.0
        return S.smax(bd - t - e, r, 0.008)
    g.layer(slot, fn)


def cuff(g, slot, t, x0, x1, rib=True):
    sz = g.L["shoulder"][2]

    def fn(P, bd):
        r = np.maximum(np.maximum(x0 - ax(P), ax(P) - x1), np.abs(P[..., 2] - sz) - 0.15)
        e = 0.0018 * np.sin(np.arctan2(P[..., 2] - sz, P[..., 1]) * 20) if rib else 0.0
        return S.smax(bd - t - e, r, 0.008)
    g.layer(slot, fn)


def collar(g, slot, R, r, dz=0.0):
    L = g.L
    c = (0, L["neck"][1], L["neck"][2] - 0.02 + dz)
    g.layer(slot, lambda P, bd: S.torus(P, c, R, r, "z"))


def legs(g, slot, t, waist_z, bottom_z, flare=0.0, puff=0.0, folds=0.0015):
    L = g.L
    sx = abs(L["shoulder"][0])

    def fn(P, bd):
        z = P[..., 2]
        tt = t + flare * sm((L["knee"][2] - z) / (L["knee"][2] - L["ankle"][2])) ** 2
        tt = tt + puff * np.exp(-((z - L["knee"][2]) / 0.16) ** 2)
        tt = tt + fold_noise(P, folds, 55, 2) * sm((L["knee"][2] + 0.1 - z) / 0.2)
        region = np.maximum(bottom_z - z, z - waist_z)
        return S.smax(bd - tt, region, 0.012)
    g.layer(slot, fn)


def leg_cuff(g, slot, t, z0, z1):
    g.layer(slot, lambda P, bd: S.smax(bd - t, np.maximum(zr(P, z0, z1), 0.04 - ax(P)), 0.008))


def buttons(g, slot, pts, r=0.012):
    def fn(P, bd):
        d = np.full(P.shape[:-1], 1.0, np.float32)
        for p in pts:
            d = np.minimum(d, S.ellipsoid(P, p, (r, r * 0.55, r)))
        return d
    g.layer(slot, fn)


def skirt_layer(g, slot, z_top, z_bot, flare=1.6, depth_flare=1.5, wave=0.04, nwave=10):
    hw, y0, y1 = g.half_widths(z_top - 0.02)
    hw2, _, _ = g.half_widths(g.L["hip"][2] - 0.05, xmax=0.3)
    rt = (hw + 0.025, (y1 - y0) / 2 + 0.025)
    rb = (max(hw2 * 1.15, hw * flare), rt[1] * depth_flare)
    c = (0.0, (y0 + y1) / 2)
    g.skirt = (z_top, z_bot)
    g.layer(slot, lambda P, bd: bell(P, z_top, z_bot, rt, rb, c, wave, nwave))
    return rt, rb, c


# ================================================================== garments
def top_sweater(g):
    L = g.L
    hem = L["hips"][2] - 0.03
    torso_top(g, "primary", 0.022, hem, abs(L["wrist"][0]) + 0.01, loose=0.012, flare=0.008, folds=0.0015)
    band(g, "secondary", 0.028, hem - 0.005, hem + 0.06)
    cuff(g, "secondary", 0.03, abs(L["wrist"][0]) - 0.05, abs(L["wrist"][0]) + 0.015)
    collar(g, "secondary", 0.072, 0.018)
    zc = (L["chest"][2] + L["upper_chest"][2]) / 2
    g.paint("secondary", lambda c: (np.abs(c[:, 2] - zc) < 0.022) & (np.abs(c[:, 0]) < abs(L["shoulder"][0]) + 0.03), "primary")
    return dict(label="Cosy Sweater", hides=["Body_Torso", "Body_Arms"], colours={"primary": "Knit", "secondary": "Ribbing & stripe"})


def top_tunic(g):
    L = g.L
    torso_top(g, "primary", 0.02, L["hips"][2], abs(L["wrist"][0]) + 0.01, neck_drop=0.07, flare=0.02)
    skirt_layer(g, "primary", L["spine"][2] - 0.02, L["hip"][2] - 0.2, flare=1.35, depth_flare=1.35, wave=0.03, nwave=7)
    wz = L["spine"][2] - 0.01
    band(g, "secondary", 0.034, wz - 0.03, wz + 0.03, rib=False)
    yb = g.surface_y(0.0, wz, 0.034)
    g.layer("fixed_brass", lambda P, bd: S.rbox(P, (0, yb - 0.004, wz), (0.03, 0.009, 0.026), 0.007))
    cuff(g, "secondary", 0.036, abs(L["wrist"][0]) - 0.04, abs(L["wrist"][0]) + 0.015, rib=False)
    return dict(label="Adventurer Tunic", hides=["Body_Torso", "Body_Arms"], colours={"primary": "Tunic", "secondary": "Belt & cuffs"})


def top_apron_dress(g):
    L = g.L
    torso_top(g, "primary", 0.016, L["spine"][2], abs(L["shoulder"][0]) + 0.17, puff=0.05)
    cuff(g, "secondary", 0.03, abs(L["shoulder"][0]) + 0.13, abs(L["shoulder"][0]) + 0.17, rib=False)
    zt = L["spine"][2] + 0.02
    rt, rb, c = skirt_layer(g, "primary", zt, L["knee"][2] - 0.08, flare=1.9, depth_flare=1.9, wave=0.05, nwave=11)

    def apron(P, bd):
        b = bell(P, zt - 0.01, L["knee"][2], (rt[0] + 0.012, rt[1] + 0.012), (rb[0] + 0.01, rb[1] + 0.012), c)
        front = np.maximum(b, np.maximum(P[..., 1] - c[1] + 0.03, ax(P) - rb[0] * 0.75))
        bib = S.smax(bd - 0.028, np.maximum(np.maximum(zr(P, zt - 0.02, L["upper_chest"][2]), ax(P) - 0.09), P[..., 1] - c[1]), 0.01)
        return np.minimum(front, bib)
    g.layer("secondary", apron)
    band(g, "secondary", 0.03, zt - 0.02, zt + 0.02, rib=False)
    yb = c[1] + rt[1] + 0.04
    g.layer("secondary", lambda P, bd: np.minimum(S.ellipsoid(P, (0.05, yb, zt), (0.05, 0.022, 0.032), S.rot_y(20)),
                                                    S.ellipsoid(P, (-0.05, yb, zt), (0.05, 0.022, 0.032), S.rot_y(-20))))
    return dict(label="Apron Dress", hides=["Body_Torso"], replaces=["bottom"], colours={"primary": "Dress", "secondary": "Apron"})


def top_overalls(g):
    L = g.L
    sx = abs(L["shoulder"][0])
    torso_top(g, "secondary", 0.012, L["hips"][2], sx + 0.16)
    cuff(g, "secondary", 0.02, sx + 0.13, sx + 0.165, rib=False)
    legs(g, "primary", 0.024, L["spine"][2] + 0.03, L["ankle"][2] + 0.02, flare=0.012)
    leg_cuff(g, "primary", 0.034, L["ankle"][2] + 0.01, L["ankle"][2] + 0.07)
    zb = L["upper_chest"][2] - 0.02

    def bib(P, bd):
        r = np.maximum(np.maximum(zr(P, L["spine"][2], zb), ax(P) - 0.1), P[..., 1] - L["chest"][1])
        return S.smax(bd - 0.03, r, 0.012)
    g.layer("primary", bib)
    yt = g.surface_y(0.075, zb - 0.01, 0.03)
    sh = L["shoulder"][2] + 0.02
    straps = []
    for s in (1, -1):
        straps.append(np.array([(s * 0.075, yt, zb - 0.005), (s * (sx - 0.04), L["neck"][1] - 0.07, sh), (s * (sx - 0.04), L["neck"][1] + 0.08, sh),
                                (s * 0.075, L["chest"][1] + 0.12, L["chest"][2])], np.float32))

    def st(P, bd):
        d = np.full(P.shape[:-1], 1.0, np.float32)
        for pts in straps:
            for i in range(len(pts) - 1):
                d = np.minimum(d, S.capsule(P, pts[i], pts[i + 1], 0.014))
        return S.smax(d, -(bd - 0.01), 0.004)
    g.layer("primary", st)
    buttons(g, "fixed_brass", [(0.075, yt - 0.01, zb - 0.01), (-0.075, yt - 0.01, zb - 0.01)], 0.016)
    return dict(label="Farmer Overalls", hides=["Body_Torso", "Body_Legs"], replaces=["bottom"],
                colours={"primary": "Denim", "secondary": "Shirt"})


def bot_trousers(g):
    L = g.L
    legs(g, "primary", 0.02, L["spine"][2] + 0.01, L["ankle"][2] + 0.02, flare=0.01)
    band(g, "secondary", 0.028, L["spine"][2] - 0.04, L["spine"][2] + 0.015, rib=False)
    leg_cuff(g, "primary", 0.03, L["ankle"][2] + 0.01, L["ankle"][2] + 0.06)
    return dict(label="Comfy Trousers", hides=["Body_Legs"], colours={"primary": "Trousers", "secondary": "Waistband"})


def bot_skirt(g):
    L = g.L
    skirt_layer(g, "primary", L["spine"][2] + 0.02, L["knee"][2] - 0.02, flare=1.7, depth_flare=1.7, wave=0.05, nwave=11)
    band(g, "secondary", 0.03, L["spine"][2] - 0.02, L["spine"][2] + 0.025, rib=False)
    return dict(label="Twirl Skirt", hides=[], colours={"primary": "Skirt", "secondary": "Waistband"})


def shoe_boots(g):
    L = g.L
    g.lo = np.array([-0.3, -0.3, -0.03], np.float32)
    g.hi = np.array([0.3, 0.2, L["knee"][2] - 0.04], np.float32)
    g.target = 5000
    top = L["ankle"][2] + 0.17
    toe_y = L["toes"][1]

    def fn(P, bd):
        Q = S.mirror_x(P)
        shaft = S.smax(bd - 0.03 - fold_noise(P, 0.002, 60, 2), np.maximum(P[..., 2] - top, 0.03 - ax(P)), 0.01)
        toe = S.ellipsoid(Q, (abs(L["toes"][0]), toe_y + 0.005, 0.04), (0.05, 0.07, 0.042))
        foot = S.smax(bd - 0.018, P[..., 2] - L["ankle"][2] - 0.04, 0.01)
        f = S.smin(S.smin(foot, toe, 0.03), shaft, 0.02)
        return S.smax(f, -P[..., 2] - 0.01, 0.006)
    g.layer("primary", fn)

    def sole(P, bd):
        Q = S.mirror_x(P)
        s = S.smax(bd - 0.026, np.maximum(P[..., 2] - 0.022, -P[..., 2] - 0.012), 0.006)
        return s
    g.layer("secondary", sole)
    g.layer("secondary", lambda P, bd: S.smax(bd - 0.042, np.maximum(zr(P, top - 0.035, top + 0.005), 0.03 - ax(P)), 0.01))
    return dict(label="Tall Boots", hides=["Body_Feet"], colours={"primary": "Leather", "secondary": "Sole & cuff"})


REGISTRY = {"top": {"sweater": top_sweater, "tunic": top_tunic, "apron_dress": top_apron_dress, "overalls": top_overalls},
            "bottom": {"trousers": bot_trousers, "skirt": bot_skirt},
            "shoes": {"boots": shoe_boots}}


def custom_weights(g, ob, arm):
    if not g.skirt:
        return
    co = cc.vcoords(ob)
    W = cc.get_weights(ob)
    n = len(co)
    for k in ("Hips", "LeftUpperLeg", "RightUpperLeg"):
        W.setdefault(k, np.zeros(n, np.float32))
    z0, z1 = g.skirt
    f = np.clip((z0 - co[:, 2]) / (z0 - z1), 0, 1)
    m = (co[:, 2] < z0 + 0.02) & (np.abs(co[:, 0]) < abs(g.L["shoulder"][0]) + 0.05)
    share = 0.55 * f ** 1.2
    side = sm((co[:, 0] + 0.07) / 0.14)
    for k in W:
        W[k][m] *= (1 - f[m])
    W["Hips"][m] += f[m] * (1 - share[m])
    W["LeftUpperLeg"][m] += f[m] * share[m] * side[m]
    W["RightUpperLeg"][m] += f[m] * share[m] * (1 - side[m])
    cc.set_weights(ob, arm, W)
    cc.tidy_weights(ob)


def build(slot, pid, build_name):
    arm, body = fit2.open_body(build_name)
    g = G2(build_name, arm, body)
    meta = REGISTRY[slot][pid](g)
    name = {"top": "Top", "bottom": "Bottom", "shoes": "Shoes", "acc": "Accessory"}[slot]
    ob = g.build_mesh(name)
    cc.transfer_weights(body, ob, arm)
    custom_weights(g, ob, arm)
    path = f"{OUT2}/{slot}/{pid}.glb" if build_name == "slim" else f"{OUT2}/{slot}/{build_name}/{pid}.glb"
    cc.export_glb(path, arm, [ob])
    meta.update(slot=slot, id=pid, tris=cc.mesh_stats([ob]), materials=sorted({m.name for m in ob.data.materials}))
    os.makedirs(f"{cc.ROOT}/tools/charart/cache/meta2", exist_ok=True)
    json.dump(meta, open(f"{cc.ROOT}/tools/charart/cache/meta2/{slot}_{pid}.json", "w"), indent=1)
    print("v2 built", slot, pid, build_name, meta["tris"])


if __name__ == "__main__":
    args = sys.argv[1:]
    bname = args.pop(0) if args and args[0] in ("slim", "sturdy", "elder", "child") else "slim"
    for slot, items in REGISTRY.items():
        for pid in items:
            if not args or pid in args:
                try:
                    build(slot, pid, bname)
                except Exception:
                    import traceback
                    traceback.print_exc()
    cc.finish()
