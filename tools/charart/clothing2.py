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
        self.voxel = 0.007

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
        ob = cc.grid_to_mesh(name, G, target_faces=None)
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
        names = []
        for x in fs:
            if x not in names:
                names.append(x)
        ob.data.materials.clear()
        for x in names:
            ob.data.materials.append(cc.material(x))
        ob.data.polygons.foreach_set("material_index", np.array([names.index(x) for x in fs], np.int32))
        protect_borders_and_decimate(ob, self.target)
        # one clean-up pass on the decimated mesh
        mi = np.zeros(len(ob.data.polygons), np.int32)
        ob.data.polygons.foreach_get("material_index", mi)
        lab = np.array([names[i] for i in mi], dtype=object)
        lab = majority_filter(ob, lab, 1)
        ob.data.polygons.foreach_set("material_index", np.array([names.index(x) for x in lab], np.int32))
        cc.split_fixed_by_vertex(ob)
        cc.shade_colors(ob, fixed={k: v for k, v in FIXED.items() if k in names}, ao=0.45, grad=(0.86, 1.0),
                        zr=(0.0, self.L["head"][2]))
        return ob


def protect_borders_and_decimate(ob, target):
    """Decimate while keeping colour borders crisp: verts on material borders get a protecting weight."""
    me = ob.data
    if len(me.polygons) <= target:
        cc.shade_smooth(ob)
        return
    vmat = {}
    border = np.zeros(len(me.vertices), bool)
    for p in me.polygons:
        for v in p.vertices:
            if v in vmat and vmat[v] != p.material_index:
                border[v] = True
            vmat.setdefault(v, p.material_index)
    vg = ob.vertex_groups.new(name="_keep")
    idx = np.nonzero(border)[0].tolist()
    if idx:
        vg.add(idx, 1.0, "REPLACE")
    m = ob.modifiers.new("dec", "DECIMATE")
    m.ratio = target / len(me.polygons)
    m.use_collapse_triangulate = True
    m.vertex_group = "_keep"
    m.invert_vertex_group = True
    m.vertex_group_factor = 4.0
    cc.apply_mods(ob)
    ob.vertex_groups.remove(ob.vertex_groups["_keep"])
    cc.shade_smooth(ob)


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


def torso_top(g, slot, t, hem_z, sleeve_x, neck_r=None, neck_drop=0.0, puff=0.0, flare=0.0, loose=0.0, folds=0.0012,
              turtle=False):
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
        region = np.maximum(region, P[..., 2] - (L["neck"][2] + (0.04 if turtle else -0.005)))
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
    torso_top(g, "primary", 0.022, hem, abs(L["wrist"][0]) + 0.01, loose=0.012, flare=0.008, folds=0.0015, turtle=True)
    band(g, "secondary", 0.028, hem - 0.005, hem + 0.06)
    cuff(g, "secondary", 0.03, abs(L["wrist"][0]) - 0.05, abs(L["wrist"][0]) + 0.015)
    collar(g, "secondary", 0.072, 0.018)
    zc = (L["chest"][2] + L["upper_chest"][2]) / 2
    g.paint("secondary", lambda c: (np.abs(c[:, 2] - zc) < 0.022) & (np.abs(c[:, 0]) < abs(L["shoulder"][0]) + 0.03), "primary")
    return dict(label="Cosy Sweater", hides=["Body_Torso", "Body_Arms"], colours={"primary": "Knit", "secondary": "Ribbing & stripe"}, fabric={"primary": "knit", "secondary": "knit"})


def top_tunic(g):
    L = g.L
    torso_top(g, "primary", 0.02, L["hips"][2], abs(L["wrist"][0]) + 0.01, neck_drop=0.07, flare=0.02)
    skirt_layer(g, "primary", L["spine"][2] - 0.02, L["hip"][2] - 0.2, flare=1.35, depth_flare=1.35, wave=0.03, nwave=7)
    wz = L["spine"][2] - 0.01
    band(g, "secondary", 0.034, wz - 0.03, wz + 0.03, rib=False)
    yb = g.surface_y(0.0, wz, 0.034)
    g.layer("fixed_brass", lambda P, bd: S.rbox(P, (0, yb - 0.004, wz), (0.03, 0.009, 0.026), 0.007))
    cuff(g, "secondary", 0.036, abs(L["wrist"][0]) - 0.04, abs(L["wrist"][0]) + 0.015, rib=False)
    return dict(label="Adventurer Tunic", hides=["Body_Torso", "Body_Arms"], colours={"primary": "Tunic", "secondary": "Belt & cuffs"}, fabric={"primary": "linen", "secondary": "leather"})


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
    return dict(label="Apron Dress", hides=["Body_Torso"], replaces=["bottom"], colours={"primary": "Dress", "secondary": "Apron"}, fabric={"primary": "linen", "secondary": "linen"})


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
                colours={"primary": "Denim", "secondary": "Shirt"}, fabric={"primary": "denim", "secondary": "linen"})


def bot_trousers(g):
    L = g.L
    legs(g, "primary", 0.02, L["spine"][2] + 0.01, L["ankle"][2] + 0.02, flare=0.01)
    band(g, "secondary", 0.028, L["spine"][2] - 0.04, L["spine"][2] + 0.015, rib=False)
    leg_cuff(g, "primary", 0.03, L["ankle"][2] + 0.01, L["ankle"][2] + 0.06)
    return dict(label="Comfy Trousers", hides=["Body_Legs"], colours={"primary": "Trousers", "secondary": "Waistband"}, fabric={"primary": "linen", "secondary": "leather"})


def bot_skirt(g):
    L = g.L
    skirt_layer(g, "primary", L["spine"][2] + 0.02, L["knee"][2] - 0.02, flare=1.7, depth_flare=1.7, wave=0.05, nwave=11)
    band(g, "secondary", 0.03, L["spine"][2] - 0.02, L["spine"][2] + 0.025, rib=False)
    return dict(label="Twirl Skirt", hides=[], colours={"primary": "Skirt", "secondary": "Waistband"}, fabric={"primary": "linen", "secondary": "linen"})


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
    return dict(label="Tall Boots", hides=["Body_Feet"], colours={"primary": "Leather", "secondary": "Sole & cuff"}, fabric={"primary": "leather", "secondary": "leather"})


def top_tshirt(g):
    L = g.L
    sx = abs(L["shoulder"][0])
    torso_top(g, "primary", 0.016, L["hips"][2] + 0.02, sx + 0.17)
    cuff(g, "secondary", 0.022, sx + 0.14, sx + 0.175, rib=False)
    collar(g, "secondary", 0.068, 0.01, -0.012)
    return dict(label="Comfy Tee", hides=["Body_Torso"], colours={"primary": "Shirt", "secondary": "Trim"},
                fabric={"primary": "linen", "secondary": "linen"})


def top_cardigan(g):
    L = g.L
    sx = abs(L["shoulder"][0])
    torso_top(g, "secondary", 0.012, L["hips"][2] + 0.02, sx + 0.1, neck_drop=0.03)
    cy = L["chest"][1]

    def cardi(P, bd):
        x = ax(P)
        tt = 0.03 + fold_noise(P, 0.0015, 60, 0)
        region = np.maximum(L["hip"][2] - 0.1 - P[..., 2], x - abs(L["wrist"][0]) - 0.01)
        region = np.maximum(region, P[..., 2] - L["neck"][2] + 0.005)
        opening = np.minimum(0.035 + 0.06 * sm((P[..., 2] - L["chest"][2]) / 0.25) - np.abs(P[..., 0]), -(P[..., 1] - cy))
        region = np.maximum(region, opening)
        return S.smax(bd - tt, region, 0.014)
    g.layer("primary", cardi)
    cuff(g, "primary", 0.04, abs(L["wrist"][0]) - 0.05, abs(L["wrist"][0]) + 0.015)
    bx = 0.045
    bp = [(bx, g.surface_y(bx, z, 0.034) - 0.004, z) for z in np.linspace(L["spine"][2], L["chest"][2] + 0.04, 3)]
    buttons(g, "fixed_wood", bp, 0.014)
    for sgn in (1, -1):
        zp = L["hips"][2] - 0.02
        yp = g.surface_y(sgn * 0.11, zp, 0.034)
        g.layer("primary", lambda P, bd, sgn=sgn, yp=yp, zp=zp: S.rbox(P, (sgn * 0.11, yp, zp), (0.05, 0.01, 0.045), 0.01))
    return dict(label="Snug Cardigan", hides=["Body_Torso", "Body_Arms"], colours={"primary": "Cardigan", "secondary": "Under-top"},
                fabric={"primary": "knit", "secondary": "linen"})


def top_blouse(g):
    L = g.L
    sx = abs(L["shoulder"][0])
    torso_top(g, "primary", 0.016, L["hips"][2], sx + 0.19, neck_drop=0.05, neck_r=0.085, puff=0.06)
    cuff(g, "primary", 0.028, sx + 0.16, sx + 0.195, rib=False)

    def bodice(P, bd):
        return S.smax(bd - 0.026, np.maximum(zr(P, L["spine"][2] - 0.06, L["chest"][2] + 0.02), ax(P) - sx), 0.01)
    g.layer("secondary", bodice)
    lace = []
    for z in np.linspace(L["spine"][2] - 0.03, L["chest"][2], 5):
        y = g.surface_y(0.0, z, 0.026) - 0.003
        lace += [(0.018, y, z), (-0.018, y, z)]
    buttons(g, "fixed_lace", lace, 0.007)
    return dict(label="Puffy-Sleeve Blouse", hides=["Body_Torso"], colours={"primary": "Blouse", "secondary": "Bodice"},
                fabric={"primary": "linen", "secondary": "felt"})


def top_vest_shirt(g):
    L = g.L
    torso_top(g, "secondary", 0.014, L["hips"][2], abs(L["elbow"][0]) + 0.06, neck_drop=0.03)
    cuff(g, "secondary", 0.03, abs(L["elbow"][0]) + 0.02, abs(L["elbow"][0]) + 0.065, rib=False)
    cy = L["neck"][1]

    def vest(P, bd):
        region = np.maximum(zr(P, L["hips"][2] - 0.02, L["neck"][2] - 0.01), ax(P) - abs(L["shoulder"][0]) + 0.01)
        rxy = np.sqrt(P[..., 0] ** 2 + (P[..., 1] - cy) ** 2)
        v = np.minimum(0.09 + 0.09 * sm(-(P[..., 1] - cy) / 0.1) * sm((P[..., 2] - L["chest"][2]) / 0.12) - rxy, -(P[..., 1] - cy))
        region = np.maximum(region, v)
        return S.smax(bd - 0.028, region, 0.012)
    g.layer("primary", vest)
    bp = [(0.0, g.surface_y(0.0, z, 0.028) - 0.004, z) for z in np.linspace(L["spine"][2] - 0.02, L["chest"][2] - 0.02, 3)]
    buttons(g, "fixed_brass", bp, 0.011)
    return dict(label="Vest & Shirt", hides=["Body_Torso"], colours={"primary": "Vest", "secondary": "Shirt"},
                fabric={"primary": "felt", "secondary": "linen"})


def top_hooded_cloak(g):
    L = g.L
    sx = abs(L["shoulder"][0])
    torso_top(g, "secondary", 0.016, L["hips"][2] - 0.02, abs(L["wrist"][0]) + 0.01, neck_drop=0.02)
    cuff(g, "secondary", 0.03, abs(L["wrist"][0]) - 0.04, abs(L["wrist"][0]) + 0.015, rib=False)
    g.cape = True
    nz = L["neck"][2]
    cy = L["neck"][1]

    def capelet(P, bd):
        b = bell(P, nz + 0.01, L["chest"][2] - 0.02, (0.075, 0.075), (sx + 0.1, 0.17), c=(0, cy), power=0.5)
        return np.maximum(b, -(bd - 0.025))
    g.layer("primary", capelet)

    def cape(P, bd):
        b = bell(P, L["upper_chest"][2], L["knee"][2] + 0.05, (sx, 0.14), (sx + 0.06, 0.2), c=(0, cy + 0.02), power=1.0)
        b = np.maximum(b, -(P[..., 1] - cy - 0.04))
        return np.maximum(b, -(bd - 0.03))
    g.layer("primary", cape)

    def hood(P, bd):
        h = S.ellipsoid(P, (0, cy + 0.15, nz + 0.0), (0.15, 0.08, 0.1))
        h = S.smin(h, S.torus(P, (0, cy + 0.02, nz - 0.01), 0.1, 0.03, "z"), 0.03)
        return np.maximum(h, -(bd - 0.03))
    g.layer("primary", hood)
    g.layer("fixed_brass", lambda P, bd: S.sphere(P, (0, g.surface_y(0, nz - 0.06, 0.04) - 0.01, nz - 0.06), 0.02))
    return dict(label="Hooded Cloak", hides=["Body_Torso", "Body_Arms"], colours={"primary": "Cloak", "secondary": "Shirt"},
                fabric={"primary": "felt", "secondary": "linen"})


def top_raincoat(g):
    L = g.L
    torso_top(g, "primary", 0.03, L["hips"][2], abs(L["wrist"][0]) + 0.01, flare=0.02, loose=0.015)
    skirt_layer(g, "primary", L["spine"][2], L["knee"][2] + 0.1, flare=1.35, depth_flare=1.35, wave=0.0)
    collar(g, "primary", 0.085, 0.02, -0.01)
    bp = [(0.0, g.surface_y(0.0, z, 0.032) - 0.006, z) for z in np.linspace(L["hips"][2], L["upper_chest"][2], 4)]
    buttons(g, "secondary", bp, 0.017)
    return dict(label="Puddle Raincoat", hides=["Body_Torso", "Body_Arms"], colours={"primary": "Coat", "secondary": "Toggles"},
                fabric={"primary": "felt", "secondary": "leather"})


def bot_work_trousers(g):
    L = g.L
    legs(g, "primary", 0.022, L["spine"][2] + 0.01, L["ankle"][2] + 0.02, flare=0.01)
    band(g, "fixed_leather", 0.03, L["spine"][2] - 0.04, L["spine"][2] + 0.01, rib=False)
    for sgn in (1, -1):
        kx, kz = sgn * abs(L["knee"][0]), L["knee"][2]
        yk = g.surface_y(kx, kz, 0.022)
        g.layer("secondary", lambda P, bd, kx=kx, kz=kz, yk=yk: S.ellipsoid(P, (kx, yk + 0.006, kz), (0.05, 0.012, 0.06)))
    leg_cuff(g, "primary", 0.03, L["ankle"][2] + 0.01, L["ankle"][2] + 0.06)
    return dict(label="Patched Work Trousers", hides=["Body_Legs"], colours={"primary": "Trousers", "secondary": "Knee patches"},
                fabric={"primary": "denim", "secondary": "leather"})


def bot_shorts(g):
    L = g.L
    zb = (L["hip"][2] + L["knee"][2]) / 2
    legs(g, "primary", 0.022, L["spine"][2] + 0.01, zb)
    band(g, "secondary", 0.028, L["spine"][2] - 0.04, L["spine"][2] + 0.015, rib=False)
    leg_cuff(g, "secondary", 0.03, zb - 0.005, zb + 0.04)
    return dict(label="Turn-up Shorts", hides=[], colours={"primary": "Shorts", "secondary": "Turn-ups"},
                fabric={"primary": "linen", "secondary": "linen"})


def bot_long_skirt(g):
    L = g.L
    skirt_layer(g, "primary", L["spine"][2] + 0.02, L["ankle"][2] + 0.03, flare=2.0, depth_flare=2.0, wave=0.05, nwave=12)
    band(g, "secondary", 0.03, L["spine"][2] - 0.02, L["spine"][2] + 0.025, rib=False)
    zt = (L["knee"][2] + L["ankle"][2]) / 2
    g.paint("secondary", lambda c: (np.abs(c[:, 2] - zt) < 0.025) | (c[:, 2] < L["ankle"][2] + 0.07), "primary")
    return dict(label="Meadow Maxi Skirt", hides=["Body_Legs"], colours={"primary": "Skirt", "secondary": "Tiers"},
                fabric={"primary": "linen", "secondary": "linen"})


def bot_bloomers(g):
    L = g.L
    legs(g, "primary", 0.026, L["spine"][2] + 0.01, L["ankle"][2] + 0.05, puff=0.05)
    band(g, "secondary", 0.034, L["spine"][2] - 0.04, L["spine"][2] + 0.015, rib=False)
    leg_cuff(g, "secondary", 0.03, L["ankle"][2] + 0.04, L["ankle"][2] + 0.09)
    return dict(label="Puffy Pantaloons", hides=["Body_Legs"], colours={"primary": "Pantaloons", "secondary": "Cuffs"},
                fabric={"primary": "linen", "secondary": "linen"})


def shoe_generic(g, top_off, toe_scale=1.0, sole_slot="secondary", sole_h=0.022, shaft_t=0.026, cuff_slot=None):
    L = g.L
    g.lo = np.array([-0.3, -0.32, -0.03], np.float32)
    g.hi = np.array([0.3, 0.2, L["knee"][2] - 0.04], np.float32)
    g.target = 5000
    top = L["ankle"][2] + top_off
    toe_y = L["toes"][1]

    def fn(P, bd):
        Q = S.mirror_x(P)
        shaft = S.smax(bd - shaft_t, np.maximum(P[..., 2] - top, 0.03 - ax(P)), 0.01)
        toe = S.ellipsoid(Q, (abs(L["toes"][0]), toe_y + 0.005 - 0.01 * (toe_scale - 1), 0.04),
                          (0.05 * toe_scale ** 0.5, 0.07 * toe_scale, 0.042))
        foot = S.smax(bd - 0.018, P[..., 2] - L["ankle"][2] - 0.04, 0.01)
        f = S.smin(S.smin(foot, toe, 0.03), shaft, 0.02)
        return S.smax(f, -P[..., 2] - 0.01, 0.006)
    g.layer("primary", fn)
    if sole_slot:
        def sole(P, bd):
            Q = S.mirror_x(P)
            toe = S.ellipsoid(Q, (abs(L["toes"][0]), toe_y + 0.005 - 0.01 * (toe_scale - 1), 0.04),
                              (0.054 * toe_scale ** 0.5, 0.074 * toe_scale, 0.046))
            s_ = S.smin(bd - 0.026, toe, 0.03)
            return S.smax(s_, np.maximum(P[..., 2] - sole_h, -P[..., 2] - 0.012), 0.006)
        g.layer(sole_slot, sole)
    if cuff_slot:
        g.layer(cuff_slot, lambda P, bd: S.smax(bd - shaft_t - 0.012, np.maximum(zr(P, top - 0.035, top + 0.005), 0.03 - ax(P)), 0.01))
    return top


def shoe_ankle_boots(g):
    top = shoe_generic(g, 0.08)
    L = g.L
    laces = []
    for sgn in (1, -1):
        for k in range(3):
            z = L["ankle"][2] - 0.02 + k * 0.03
            y = g.surface_y(sgn * abs(L["ankle"][0]), z, 0.03) - 0.004
            laces.append((sgn * abs(L["ankle"][0]), y, z))
    buttons(g, "fixed_lace", laces, 0.009)
    return dict(label="Lace-up Ankle Boots", hides=["Body_Feet"], colours={"primary": "Boots", "secondary": "Sole"},
                fabric={"primary": "leather", "secondary": "leather"})


def shoe_slip_ons(g):
    shoe_generic(g, 0.0, toe_scale=1.15, shaft_t=0.02)
    return dict(label="Rounded Slip-ons", hides=["Body_Feet"], colours={"primary": "Shoes", "secondary": "Sole"},
                fabric={"primary": "felt", "secondary": "leather"})


def shoe_clogs(g):
    shoe_generic(g, 0.0, toe_scale=1.3, sole_slot="fixed_wood", sole_h=0.035, shaft_t=0.02)
    return dict(label="Wooden Clogs", hides=["Body_Feet"], colours={"primary": "Clog upper"}, fabric={"primary": "felt"})


def shoe_wellies(g):
    shoe_generic(g, 0.2, toe_scale=1.1, shaft_t=0.045, cuff_slot="secondary")
    return dict(label="Puddle Wellies", hides=["Body_Feet", "Body_Legs"], colours={"primary": "Rubber", "secondary": "Trim & sole"},
                fabric={"primary": "felt", "secondary": "felt"})


def shoe_slippers(g):
    shoe_generic(g, -0.01, toe_scale=1.25, shaft_t=0.03)
    L = g.L
    for sgn in (1, -1):
        c = (sgn * abs(L["toes"][0]), L["toes"][1] - 0.02, 0.085)
        g.layer("secondary", lambda P, bd, c=c: S.sphere(P, c, 0.035))
    return dict(label="Fluffy Slippers", hides=["Body_Feet"], colours={"primary": "Fluff", "secondary": "Pompom & sole"},
                fabric={"primary": "felt", "secondary": "felt"})


def acc_scarf(g):
    L = g.L
    g.lo = np.array([-0.3, -0.3, L["chest"][2] - 0.25], np.float32)
    g.target = 3500
    nz = L["neck"][2]
    cy = L["neck"][1]

    def scarf(P, bd):
        w = S.torus(P, (0, cy, nz - 0.03), 0.085, 0.035, "z")
        w = S.smin(w, S.torus(P, (0, cy, nz + 0.01), 0.075, 0.03, "z"), 0.02)
        e = S.round_cone(P, (0.06, cy - 0.08, nz - 0.04), (0.09, cy - 0.12, L["chest"][2] - 0.2), 0.04, 0.032)
        e = S.smax(e, np.abs(P[..., 1] - (cy - 0.12)) - 0.012, 0.01)
        e = np.maximum(e, -(bd - 0.03))
        return S.smin(w, e, 0.02)
    g.layer("primary", scarf)
    g.paint("secondary", lambda c: (np.sin(c[:, 2] * 70) > 0.55) & (c[:, 2] < nz - 0.07))
    g.weight_mode = "scarf"
    return dict(label="Knitted Scarf", hides=[], colours={"primary": "Scarf", "secondary": "Stripes"},
                fabric={"primary": "knit", "secondary": "knit"})


def acc_satchel(g):
    L = g.L
    g.target = 3500
    sx = abs(L["shoulder"][0])
    cy = L["chest"][1]
    hz = L["hips"][2]
    sh = L["shoulder"][2]
    front = np.array([(-sx + 0.04, cy - 0.05, sh + 0.01), (-0.05, cy - 0.15, L["chest"][2]), (0.12, cy - 0.15, L["spine"][2]),
                      (sx + 0.03, cy - 0.06, hz)], np.float32)
    back = np.array([(-sx + 0.04, cy + 0.06, sh + 0.01), (-0.04, cy + 0.15, L["chest"][2]), (0.13, cy + 0.14, L["spine"][2]),
                     (sx + 0.03, cy + 0.05, hz)], np.float32)

    def strap(P, bd):
        d = np.full(P.shape[:-1], 1.0, np.float32)
        for path in (front, back):
            for i in range(len(path) - 1):
                d = np.minimum(d, S.capsule(P, path[i], path[i + 1], 0.013))
        return S.smax(d, -(bd - 0.015), 0.004)
    g.layer("fixed_leather", strap)
    bc = (sx + 0.06, cy, hz - 0.04)
    g.layer("primary", lambda P, bd: S.rbox(P, bc, (0.04, 0.1, 0.085), 0.03, S.rot_z(-8)))
    g.layer("secondary", lambda P, bd: S.rbox(P, (bc[0] + 0.035, bc[1] - 0.005, bc[2] + 0.04), (0.012, 0.105, 0.05), 0.012, S.rot_z(-8)))
    g.layer("fixed_brass", lambda P, bd: S.sphere(P, (bc[0] + 0.05, bc[1] - 0.005, bc[2] + 0.01), 0.014))
    g.weight_mode = "satchel"
    return dict(label="Forager's Satchel", hides=[], colours={"primary": "Bag", "secondary": "Flap"},
                fabric={"primary": "leather", "secondary": "leather"})


REGISTRY = {"top": {"sweater": top_sweater, "tunic": top_tunic, "apron_dress": top_apron_dress, "overalls": top_overalls,
                    "tshirt": top_tshirt, "cardigan": top_cardigan, "blouse": top_blouse, "vest_shirt": top_vest_shirt,
                    "hooded_cloak": top_hooded_cloak, "raincoat": top_raincoat},
            "bottom": {"trousers": bot_trousers, "skirt": bot_skirt, "work_trousers": bot_work_trousers, "shorts": bot_shorts,
                       "long_skirt": bot_long_skirt, "bloomers": bot_bloomers},
            "shoes": {"boots": shoe_boots, "ankle_boots": shoe_ankle_boots, "slip_ons": shoe_slip_ons, "clogs": shoe_clogs,
                      "wellies": shoe_wellies, "slippers": shoe_slippers},
            "acc": {"scarf": acc_scarf, "satchel": acc_satchel}}


def custom_weights(g, ob, arm):
    co = cc.vcoords(ob)
    W = cc.get_weights(ob)
    n = len(co)
    L = g.L
    mode = getattr(g, "weight_mode", "")
    if g.cape or mode in ("scarf", "satchel"):
        for k in ("Hips", "Spine", "Chest", "UpperChest", "Neck"):
            W.setdefault(k, np.zeros(n, np.float32))
    if g.cape:
        m = (co[:, 1] > L["neck"][1] + 0.05) & (co[:, 2] < L["upper_chest"][2] + 0.02) & (np.abs(co[:, 0]) < abs(L["shoulder"][0]) + 0.1)
        t = np.clip((co[:, 2] - L["hips"][2]) / (L["upper_chest"][2] - L["hips"][2]), 0, 1)
        for k in W:
            W[k][m] = 0
        W["UpperChest"][m] = t[m]
        W["Spine"][m] = (1 - t[m]) * 0.6
        W["Hips"][m] = (1 - t[m]) * 0.4
        m = (co[:, 1] > L["neck"][1] + 0.05) & (co[:, 2] >= L["upper_chest"][2] + 0.02)
        for k in W:
            W[k][m] = 0
        W["UpperChest"][m] = 1
    if mode == "scarf":
        t = np.clip((co[:, 2] - (L["neck"][2] - 0.04)) / 0.08, 0, 1)
        for k in W:
            W[k][:] = 0
        W["Neck"][:] = t
        W["UpperChest"][:] = 1 - t
    if mode == "satchel":
        for k in W:
            W[k][:] = 0
        bag = co[:, 0] > abs(L["shoulder"][0]) - 0.01
        bag &= co[:, 2] < L["spine"][2]
        t = np.clip((co[:, 2] - L["spine"][2]) / (L["shoulder"][2] - L["spine"][2]), 0, 1)
        W["UpperChest"][:] = t
        W["Spine"][:] = (1 - t) * 0.5
        W["Hips"][:] = (1 - t) * 0.5
        W["Hips"][bag] = 1
        W["Spine"][bag] = 0
        W["UpperChest"][bag] = 0
    if not g.skirt:
        if g.cape or mode:
            cc.set_weights(ob, ob.parent, W)
            cc.tidy_weights(ob)
        return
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
    L = g.L
    if slot == "bottom":
        g.lo[0], g.hi[0] = -0.4, 0.4
        g.hi[2] = L["chest"][2]
    elif slot == "top" and pid not in ("apron_dress", "hooded_cloak", "raincoat", "overalls", "tunic"):
        g.lo[2] = L["hip"][2] - 0.15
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
    bname = args.pop(0) if args and args[0] in ("slim", "sturdy", "elder", "child", "soft") else "slim"
    for slot, items in REGISTRY.items():
        for pid in items:
            if not args or pid in args:
                try:
                    build(slot, pid, bname)
                except Exception:
                    import traceback
                    traceback.print_exc()
    cc.finish()
