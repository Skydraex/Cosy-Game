"""Outfits (tops, bottoms, shoes, body accessories) built as soft SDF shells around each body build.

Run: python tools/charart/clothing.py [build] [id ...]
  -> assets/custom/characters/<slot>/<id>.glb (slim) and <slot>/<id>@sturdy.glb (sturdy)
Weights are transferred from the matching body (tools/charart/cache/body_<build>.blend), then
skirts/capes get custom hips->legs blends.
"""
import sys
import os
import math
import json
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cc
import sdf as S
import body as B

FIXED = {
    "fixed_brass": (0.92, 0.72, 0.32), "fixed_wood": (0.62, 0.42, 0.26), "fixed_leather": (0.48, 0.30, 0.19),
    "fixed_white": (0.97, 0.95, 0.90), "fixed_dark": (0.22, 0.17, 0.15), "fixed_sole": (0.36, 0.25, 0.18),
    "fixed_silver": (0.80, 0.82, 0.86), "fixed_lace": (0.95, 0.92, 0.85), "fixed_rubber": (0.30, 0.26, 0.24),
    "fixed_leaf": (0.45, 0.66, 0.36), "fixed_yellow": (0.98, 0.83, 0.35), "fixed_pink": (0.96, 0.62, 0.70),
    "fixed_sky": (0.62, 0.80, 0.96),
}


# ------------------------------------------------------------------ region helpers (positive = outside)
def zr(P, lo, hi):
    return np.maximum(lo - P[..., 2], P[..., 2] - hi)


def ax(P):
    return np.abs(P[..., 0])


def rxy(P, cx=0.0, cy=0.01):
    return np.sqrt((P[..., 0] - cx) ** 2 + (P[..., 1] - cy) ** 2)


def neck_hole(P, r=0.075, z0=1.15, vdrop=0.0, back=0.0):
    """>0 inside the neck opening (excluded). vdrop lowers the opening at the front (V / scoop neck)."""
    y = P[..., 1]
    zc = z0 - vdrop * np.clip(-y / 0.12, 0, 1) - back * np.clip(y / 0.12, 0, 1)
    rr = r + vdrop * 0.35 * np.clip(-y / 0.12, 0, 1)
    return np.minimum(rr - rxy(P), P[..., 2] - zc)


def leg_x(P):
    """distance-ish from the nearest leg axis (for trouser legs)."""
    return np.abs(ax(P) - 0.168)


def bell(P, z_top, z_bot, rt, rb, c=(0.0, 0.012), wave=0.0, nwave=9, power=0.85):
    z = P[..., 2]
    t = np.clip((z_top - z) / (z_top - z_bot), 0, 1) ** power
    rx = rt[0] + (rb[0] - rt[0]) * t
    ry = rt[1] + (rb[1] - rt[1]) * t
    ang = np.arctan2(P[..., 1] - c[1], P[..., 0] - c[0])
    if wave:
        k = 1 + wave * t ** 2 * np.sin(ang * nwave)
        rx = rx * k
        ry = ry * k
    q = np.sqrt(((P[..., 0] - c[0]) / rx) ** 2 + ((P[..., 1] - c[1]) / ry) ** 2)
    side = (q - 1) * np.minimum(rx, ry)
    return np.maximum(side, np.maximum(z - z_top, z_bot - z))


def ribs(P, n=48, amp=0.0025):
    ang = np.arctan2(P[..., 1], P[..., 0])
    return amp * np.sin(ang * n)


# ------------------------------------------------------------------ garment
class Garment:
    def __init__(self, build):
        self.build = build
        self.b = B.BUILDS[build]
        self.layers = []
        self.paints = []
        self.lo = np.array([-0.98, -0.32, -0.03], np.float32)
        self.hi = np.array([0.98, 0.36, 1.34], np.float32)
        self.weight_mode = "transfer"
        self.skirt = None
        self.cape = None
        self.target = 9000

    def bd(self, P):
        return B.body_sdf(P, self.b)

    def layer(self, slot, fn):
        """fn(P, body_distance) -> distance of a solid piece (inside < 0)."""
        self.layers.append((slot, fn))

    def paint(self, slot, pred, layer_slot=None):
        """recolour faces of a layer where pred(face_centre) is true."""
        self.paints.append((slot, pred, layer_slot))

    def bounds(self, lo=None, hi=None):
        if lo is not None:
            self.lo = np.asarray(lo, np.float32)
        if hi is not None:
            self.hi = np.asarray(hi, np.float32)

    def build_mesh(self, name, voxel=0.0062):
        G = S.Grid(self.lo, self.hi, voxel)
        bd = self.bd(G.P)
        d = None
        for slot, fn in self.layers:
            x = fn(G.P, bd)
            d = x if d is None else np.minimum(d, x)
        G.d = d
        del bd
        ob = cc.grid_to_mesh(name, G, target_faces=self.target)
        del G
        # drop faces deep inside the body
        cc.delete_faces(ob, lambda c: self.bd(c) < -0.025)
        # assign materials: closest layer surface wins (later layers win ties)
        n = len(ob.data.polygons)
        c = np.zeros(n * 3, np.float32)
        ob.data.polygons.foreach_get("center", c)
        c = c.reshape(-1, 3)
        bdc = self.bd(c)
        dist = np.stack([np.abs(fn(c, bdc)) for _s, fn in self.layers], 1)
        dist -= np.arange(len(self.layers))[None, :] * 0.0008
        which = np.argmin(dist, 1)
        slots = [s for s, _ in self.layers]
        face_slot = np.array([slots[i] for i in which], dtype=object)
        for slot, pred, lslot in self.paints:
            m = pred(c)
            if lslot is not None:
                m &= face_slot == lslot
            face_slot[m] = slot
        face_slot = majority_filter(ob, face_slot, 3)
        names = []
        for sname in face_slot:
            if sname not in names:
                names.append(sname)
        ob.data.materials.clear()
        for sname in names:
            ob.data.materials.append(cc.material(sname))
        idx = np.array([names.index(sname) for sname in face_slot], np.int32)
        ob.data.polygons.foreach_set("material_index", idx)
        cc.split_fixed_by_vertex(ob)
        fixed = {k: v for k, v in FIXED.items() if k in names}
        cc.shade_colors(ob, fixed=fixed, ao=0.4, grad=(0.86, 1.0), zr=(0.0, 1.3))
        return ob


def majority_filter(ob, labels, iters=2):
    """Clean ragged material borders: a face takes the label most of its edge-neighbours share."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    nbrs = []
    for f in bm.faces:
        nb = []
        for e in f.edges:
            for f2 in e.link_faces:
                if f2.index != f.index:
                    nb.append(f2.index)
        nbrs.append(nb)
    bm.free()
    labels = labels.copy()
    for _ in range(iters):
        new = labels.copy()
        for i, nb in enumerate(nbrs):
            if len(nb) < 2:
                continue
            vals = [labels[j] for j in nb]
            best = max(set(vals), key=vals.count)
            if best != labels[i] and vals.count(best) >= 2:
                new[i] = best
        labels = new
    return labels


# ------------------------------------------------------------------ pieces
def shell(bd, t):
    return bd - t


def sleeves_and_torso(g, slot, t, hem, sleeve, neck=(0.075, 1.15, 0.0), k=0.012, puff=0.0, flare=0.0, loose=0.0):
    """Body-hugging top. sleeve = |x| where sleeves end. puff: extra volume at the shoulder cap.
    flare: extra width towards the sleeve end (bell sleeves). loose: extra over the belly/waist."""
    def fn(P, bd):
        x = ax(P)
        tt = t + puff * np.exp(-((x - 0.29) / 0.075) ** 2) * (np.abs(P[..., 2] - 1.1) < 0.12)
        tt = tt + flare * np.clip((x - 0.45) / (sleeve - 0.45 + 1e-6), 0, 1) ** 2
        tt = tt + loose * np.exp(-((P[..., 2] - 0.7) / 0.18) ** 2) * (x < 0.25)
        region = np.maximum(hem - P[..., 2], x - sleeve)
        region = np.maximum(region, neck_hole(P, *neck))
        # keep sleeves away from the legs (the hem cut is only for the torso)
        return S.smax(bd - tt, region, k)
    g.layer(slot, fn)


def cuff_band(g, slot, t, x0, x1, k=0.008, rib=True):
    def fn(P, bd):
        x = ax(P)
        r = np.maximum(x0 - x, x - x1)
        extra = 0.0
        if rib:
            ang = np.arctan2(P[..., 2] - 1.1, P[..., 1])
            extra = 0.0018 * np.sin(ang * 22)
        return S.smax(bd - t - extra, np.maximum(r, 0.95 - P[..., 2]), k)
    g.layer(slot, fn)


def hem_band(g, slot, t, z0, z1, k=0.008, rib=True, xmax=0.36):
    def fn(P, bd):
        r = np.maximum(zr(P, z0, z1), ax(P) - xmax)
        extra = ribs(P, 56, 0.0018) if rib else 0.0
        return S.smax(bd - t - extra, r, k)
    g.layer(slot, fn)


def collar_roll(g, slot, z, R, r, y=0.012):
    def fn(P, bd):
        return S.torus(P, (0, y, z), R, r, "z")
    g.layer(slot, fn)


def buttons(g, slot, pts, r=0.014):
    def fn(P, bd):
        d = np.full(P.shape[:-1], 1.0, np.float32)
        for p in pts:
            d = np.minimum(d, S.ellipsoid(P, p, (r, r * 0.55, r)))
        return d
    g.layer(slot, fn)


def surface_y(g, x, z, t):
    """front surface y of the body at (x, z) pushed out by t (for placing buttons/pockets)."""
    lo, hi = -0.5, 0.1
    for _ in range(30):
        mid = (lo + hi) / 2
        if g.bd(np.array([[x, mid, z]], np.float32))[0] - t < 0:
            hi = mid
        else:
            lo = mid
    return hi


def trouser_legs(g, slot, t, waist, bottom, k=0.012, flare=0.0, puff=0.0, rise=0.0):
    def fn(P, bd):
        z = P[..., 2]
        tt = t + flare * np.clip((0.45 - z) / 0.35, 0, 1) ** 2
        tt = tt + puff * np.exp(-((z - 0.33) / 0.13) ** 2)
        tt = tt + rise * np.clip((z - 0.45) / 0.2, 0, 1)
        region = np.maximum(bottom - z, z - waist)
        region = np.maximum(region, ax(P) - 0.30)   # no arms
        return S.smax(bd - tt, region, k)
    g.layer(slot, fn)


def leg_cuffs(g, slot, t, z0, z1, k=0.008):
    def fn(P, bd):
        r = np.maximum(zr(P, z0, z1), 0.06 - ax(P))
        return S.smax(bd - t, r, k)
    g.layer(slot, fn)


# ================================================================== TOPS
def top_tshirt(g):
    sleeves_and_torso(g, "primary", 0.016, 0.50, 0.40, neck=(0.072, 1.16, 0.0))
    cuff_band(g, "secondary", 0.02, 0.37, 0.405, rib=False)
    collar_roll(g, "secondary", 1.155, 0.075, 0.011)
    return dict(label="Comfy Tee", hides=["Body_Torso"], colours={"primary": "Shirt", "secondary": "Trim"})


def top_sweater(g):
    sleeves_and_torso(g, "primary", 0.026, 0.47, 0.745, neck=(0.07, 1.16, 0.0), loose=0.01, flare=0.008)
    hem_band(g, "secondary", 0.032, 0.455, 0.52)
    cuff_band(g, "secondary", 0.033, 0.69, 0.755)
    collar_roll(g, "secondary", 1.165, 0.074, 0.02)
    g.paint("secondary", lambda c: (np.abs(c[:, 2] - 0.9) < 0.028) & (np.abs(c[:, 0]) < 0.7), "primary")
    g.paint("secondary", lambda c: (np.abs(np.abs(c[:, 0]) - 0.56) < 0.025) & (c[:, 2] > 0.95), "primary")
    return dict(label="Cosy Sweater", hides=["Body_Torso", "Body_UpperArms", "Body_Forearms"],
                colours={"primary": "Knit", "secondary": "Ribbing & stripe"})


def top_overalls(g):
    # under-shirt
    sleeves_and_torso(g, "secondary", 0.014, 0.6, 0.38, neck=(0.072, 1.16, 0.0))
    cuff_band(g, "secondary", 0.02, 0.355, 0.385, rib=False)
    # dungarees
    trouser_legs(g, "primary", 0.024, 0.70, 0.13, flare=0.012)
    leg_cuffs(g, "primary", 0.034, 0.12, 0.175)

    def bib(P, bd):
        r = np.maximum(zr(P, 0.6, 0.98), ax(P) - 0.115)
        r = np.maximum(r, P[..., 1] - 0.0)
        return S.smax(bd - 0.03, r, 0.012)
    g.layer("primary", bib)

    def back(P, bd):
        r = np.maximum(zr(P, 0.6, 0.86), ax(P) - 0.12)
        r = np.maximum(r, -P[..., 1] - 0.0)
        return S.smax(bd - 0.028, r, 0.012)
    g.layer("primary", back)
    y_top = surface_y(g, 0.085, 0.96, 0.03)
    straps_d = []
    for s in (1, -1):
        pts = [(s * 0.085, y_top, 0.965), (s * 0.11, -0.10, 1.07), (s * 0.12, 0.0, 1.14), (s * 0.11, 0.10, 1.07),
               (s * 0.085, 0.12, 0.86)]
        straps_d.append(np.array(pts, np.float32))

    def straps(P, bd):
        d = np.full(P.shape[:-1], 1.0, np.float32)
        for pts in straps_d:
            for i in range(len(pts) - 1):
                d = np.minimum(d, S.capsule(P, pts[i], pts[i + 1], 0.016))
        return S.smax(d, -(bd - 0.012), 0.004)
    g.layer("primary", straps)
    buttons(g, "fixed_brass", [(0.085, y_top - 0.012, 0.955), (-0.085, y_top - 0.012, 0.955)], 0.018)
    yp = surface_y(g, 0.0, 0.8, 0.03)

    def pocket(P, bd):
        return S.rbox(P, (0, yp, 0.81), (0.06, 0.01, 0.05), 0.008)
    g.layer("primary", pocket)
    g.paint("secondary", lambda c: (np.abs(c[:, 2] - 0.855) < 0.006) & (np.abs(c[:, 0]) < 0.06) & (c[:, 1] < -0.05), "primary")
    return dict(label="Farmer Overalls", hides=["Body_Torso", "Body_Pelvis", "Body_Thighs", "Body_Shins"],
                replaces=["bottom"], colours={"primary": "Denim", "secondary": "Shirt"})


def top_tunic(g):
    sleeves_and_torso(g, "primary", 0.022, 0.55, 0.745, neck=(0.072, 1.16, 0.06), flare=0.02)
    g.skirt = (0.62, 0.30)

    def skirt(P, bd):
        b = bell(P, 0.64, 0.30, (0.17 + 0.02 * (g.build == "sturdy"), 0.135), (0.27, 0.2), wave=0.03, nwave=7)
        return S.smax(b, -(bd - 0.01), 0.0)
    g.layer("primary", skirt)

    def belt(P, bd):
        return S.smax(bd - 0.036, zr(P, 0.585, 0.64), 0.008)
    g.layer("secondary", belt)
    yb = surface_y(g, 0.0, 0.612, 0.036)
    g.layer("fixed_brass", lambda P, bd: S.rbox(P, (0.0, yb - 0.005, 0.612), (0.035, 0.01, 0.03), 0.008))
    cuff_band(g, "secondary", 0.04, 0.715, 0.755, rib=False)
    # lacing at the V
    lp = [(0.0, surface_y(g, 0.0, z, 0.024) - 0.004, z) for z in (1.06, 1.02, 0.98)]
    buttons(g, "fixed_leather", lp, 0.01)
    return dict(label="Adventurer Tunic", hides=["Body_Torso", "Body_UpperArms", "Body_Forearms", "Body_Pelvis"],
                colours={"primary": "Tunic", "secondary": "Belt & cuffs"})


def top_cardigan(g):
    # under-top
    sleeves_and_torso(g, "secondary", 0.014, 0.5, 0.3, neck=(0.072, 1.16, 0.03))

    def cardi(P, bd):
        x = ax(P)
        t = 0.03 + 0.006 * np.sin(P[..., 2] * 120) * (x < 0.22)
        region = np.maximum(0.36 - P[..., 2], x - 0.75)
        region = np.maximum(region, neck_hole(P, 0.08, 1.17, 0.12))
        # open front placket
        opening = np.minimum(0.04 + 0.05 * np.clip((P[..., 2] - 0.8) / 0.3, 0, 1) - np.abs(P[..., 0]),
                             -P[..., 1] - 0.0)
        region = np.maximum(region, opening)
        return S.smax(bd - t, region, 0.014)
    g.layer("primary", cardi)
    cuff_band(g, "primary", 0.04, 0.69, 0.755)
    g.paint("primary", lambda c: np.zeros(len(c), bool))
    bx = 0.05
    bp = [(bx, surface_y(g, bx, z, 0.034) - 0.004, z) for z in (0.86, 0.73, 0.6)]
    buttons(g, "fixed_wood", bp, 0.016)
    for s in (1, -1):
        yp = surface_y(g, s * 0.12, 0.48, 0.034)
        g.layer("primary", lambda P, bd, s=s, yp=yp: S.rbox(P, (s * 0.12, yp, 0.48), (0.055, 0.01, 0.05), 0.01))
    return dict(label="Snug Cardigan", hides=["Body_Torso", "Body_UpperArms", "Body_Forearms"],
                colours={"primary": "Cardigan", "secondary": "Under-top"})


def top_blouse(g):
    sleeves_and_torso(g, "primary", 0.016, 0.52, 0.42, neck=(0.08, 1.12, 0.05), puff=0.07)
    cuff_band(g, "primary", 0.03, 0.39, 0.425, rib=False)

    def bodice(P, bd):
        return S.smax(bd - 0.028, np.maximum(zr(P, 0.55, 0.9), ax(P) - 0.24), 0.01)
    g.layer("secondary", bodice)
    lace = []
    for i, z in enumerate(np.linspace(0.62, 0.86, 5)):
        y = surface_y(g, 0.0, z, 0.028) - 0.003
        lace += [(0.02, y, z), (-0.02, y, z)]
    buttons(g, "fixed_lace", lace, 0.008)

    def frill(P, bd):
        return S.torus(P, (0, -0.005, 1.11), 0.105, 0.014, "z") + 0.004 * np.sin(np.arctan2(P[..., 1], P[..., 0]) * 18)
    g.layer("primary", frill)
    return dict(label="Puffy-Sleeve Blouse", hides=["Body_Torso"], colours={"primary": "Blouse", "secondary": "Bodice"})


def top_apron_dress(g):
    sleeves_and_torso(g, "primary", 0.016, 0.6, 0.39, neck=(0.075, 1.15, 0.03), puff=0.05)
    cuff_band(g, "secondary", 0.028, 0.37, 0.395, rib=False)
    g.skirt = (0.66, 0.26)

    def skirt(P, bd):
        return bell(P, 0.68, 0.26, (0.17 + 0.02 * (g.build == "sturdy"), 0.135), (0.31, 0.25), wave=0.04, nwave=10)
    g.layer("primary", skirt)

    def apron(P, bd):
        b = bell(P, 0.66, 0.30, (0.18 + 0.02 * (g.build == "sturdy"), 0.145), (0.33, 0.265), wave=0.0)
        front = np.maximum(b, np.maximum(P[..., 1] + 0.02, ax(P) - 0.22))
        top = S.smax(bd - 0.03, np.maximum(np.maximum(zr(P, 0.6, 0.93), ax(P) - 0.1), P[..., 1]), 0.01)
        return np.minimum(front, top)
    g.layer("secondary", apron)

    def ties(P, bd):
        waist = S.smax(bd - 0.036, zr(P, 0.6, 0.64), 0.006)
        bow = np.minimum(S.ellipsoid(P, (0.05, 0.16, 0.63), (0.05, 0.025, 0.035), S.rot_y(20)),
                         S.ellipsoid(P, (-0.05, 0.16, 0.63), (0.05, 0.025, 0.035), S.rot_y(-20)))
        bow = np.minimum(bow, S.sphere(P, (0, 0.155, 0.63), 0.022))
        return np.minimum(waist, bow)
    g.layer("secondary", ties)
    return dict(label="Apron Dress", hides=["Body_Torso", "Body_Pelvis"], replaces=["bottom"],
                colours={"primary": "Dress", "secondary": "Apron"})


def top_vest_shirt(g):
    sleeves_and_torso(g, "secondary", 0.015, 0.5, 0.62, neck=(0.072, 1.16, 0.04))
    cuff_band(g, "secondary", 0.03, 0.58, 0.625, rib=False)

    def vest(P, bd):
        region = np.maximum(zr(P, 0.5, 1.12), ax(P) - 0.2)
        region = np.maximum(region, neck_hole(P, 0.085, 1.16, 0.2))
        return S.smax(bd - 0.03, region, 0.012)
    g.layer("primary", vest)
    for s in (1, -1):
        g.layer("secondary", lambda P, bd, s=s: S.ellipsoid(P, (s * 0.06, -0.10, 1.13), (0.04, 0.02, 0.03), S.rot_y(-s * 35)))
    bp = [(0.0, surface_y(g, 0.0, z, 0.03) - 0.004, z) for z in (0.86, 0.75, 0.64)]
    buttons(g, "fixed_brass", bp, 0.013)
    return dict(label="Vest & Shirt", hides=["Body_Torso", "Body_UpperArms"], colours={"primary": "Vest", "secondary": "Shirt"})


def top_hooded_cloak(g):
    sleeves_and_torso(g, "secondary", 0.018, 0.48, 0.745, neck=(0.072, 1.16, 0.0))
    cuff_band(g, "secondary", 0.03, 0.705, 0.75, rib=False)
    g.cape = True

    def capelet(P, bd):
        b = bell(P, 1.23, 0.9, (0.07, 0.07), (0.3, 0.2), power=0.55, c=(0.0, 0.015))
        return S.smax(b, -P[..., 2] + 0.9, 0.01)
    g.layer("primary", capelet)

    def cape(P, bd):
        b = bell(P, 1.05, 0.33, (0.2, 0.15), (0.26, 0.2), power=1.0, c=(0.0, 0.03))
        b = np.maximum(b, -(P[..., 1] - 0.05))            # back only
        return np.maximum(b, -(bd - 0.03))
    g.layer("primary", cape)

    def hood(P, bd):
        # bunched hood resting behind the neck
        h = S.ellipsoid(P, (0, 0.17, 1.2), (0.17, 0.085, 0.11))
        h = S.smin(h, S.torus(P, (0, 0.03, 1.2), 0.12, 0.035, "z"), 0.03)
        return np.maximum(h, -(bd - 0.03))
    g.layer("primary", hood)
    yc = surface_y(g, 0.0, 1.12, 0.06)
    g.layer("fixed_brass", lambda P, bd: S.sphere(P, (0, -0.13, 1.13), 0.024))
    g.target = 11000
    return dict(label="Hooded Cloak", hides=["Body_Torso", "Body_UpperArms", "Body_Forearms"],
                colours={"primary": "Cloak", "secondary": "Shirt"})


def top_raincoat(g):
    sleeves_and_torso(g, "primary", 0.032, 0.33, 0.75, neck=(0.08, 1.2, 0.0), flare=0.02, loose=0.02)
    g.skirt = (0.6, 0.33)

    def skirt(P, bd):
        return bell(P, 0.6, 0.33, (0.18 + 0.02 * (g.build == "sturdy"), 0.14), (0.25, 0.19))
    g.layer("primary", skirt)
    collar_roll(g, "primary", 1.17, 0.085, 0.022)
    bp = [(0.0, surface_y(g, 0.0, z, 0.034) - 0.006, z) for z in (0.98, 0.86, 0.74, 0.62)]
    buttons(g, "secondary", bp, 0.02)
    return dict(label="Puddle Raincoat", hides=["Body_Torso", "Body_UpperArms", "Body_Forearms", "Body_Pelvis"],
                colours={"primary": "Coat", "secondary": "Toggles"})


# ================================================================== BOTTOMS
def bot_trousers(g):
    trouser_legs(g, "primary", 0.02, 0.66, 0.13, flare=0.012)
    hem_band(g, "secondary", 0.028, 0.6, 0.67, rib=False)
    leg_cuffs(g, "primary", 0.03, 0.12, 0.17)
    return dict(label="Comfy Trousers", hides=["Body_Pelvis", "Body_Thighs", "Body_Shins"],
                colours={"primary": "Trousers", "secondary": "Waistband"})


def bot_work_trousers(g):
    trouser_legs(g, "primary", 0.022, 0.66, 0.13, flare=0.01)
    hem_band(g, "fixed_leather", 0.03, 0.6, 0.655, rib=False)
    g.layer("fixed_brass", lambda P, bd: S.rbox(P, (0.0, surface_y(g, 0.0, 0.627, 0.03) - 0.004, 0.627),
                                                  (0.025, 0.008, 0.022), 0.006))
    for s in (1, -1):
        yk = surface_y(g, s * 0.171, 0.29, 0.022)
        g.layer("secondary", lambda P, bd, s=s, yk=yk: S.ellipsoid(P, (s * 0.171, yk + 0.006, 0.29), (0.05, 0.012, 0.055)))
        g.layer("primary", lambda P, bd, s=s: S.smax(bd - 0.03, np.maximum(zr(P, 0.4, 0.5),
                                                                              np.abs(ax(P) - 0.22) - 0.04), 0.008))
    leg_cuffs(g, "primary", 0.032, 0.12, 0.17)
    return dict(label="Patched Work Trousers", hides=["Body_Pelvis", "Body_Thighs", "Body_Shins"],
                colours={"primary": "Trousers", "secondary": "Knee patches"})


def bot_shorts(g):
    trouser_legs(g, "primary", 0.022, 0.66, 0.36, flare=0.0, rise=0.0)
    hem_band(g, "secondary", 0.028, 0.6, 0.67, rib=False)
    leg_cuffs(g, "secondary", 0.03, 0.35, 0.4)
    return dict(label="Turn-up Shorts", hides=["Body_Pelvis"], colours={"primary": "Shorts", "secondary": "Turn-ups"})


def bot_skirt(g):
    g.skirt = (0.66, 0.3)

    def skirt(P, bd):
        return bell(P, 0.68, 0.30, (0.165 + 0.03 * (g.build == "sturdy"), 0.13 + 0.015 * (g.build == "sturdy")),
                    (0.29, 0.23), wave=0.045, nwave=11)
    g.layer("primary", skirt)
    hem_band(g, "secondary", 0.03, 0.62, 0.68, rib=False)
    g.paint("secondary", lambda c: (c[:, 2] < 0.345), "primary")
    return dict(label="Twirl Skirt", hides=["Body_Pelvis"], colours={"primary": "Skirt", "secondary": "Band & hem"})


def bot_long_skirt(g):
    g.skirt = (0.66, 0.1)

    def skirt(P, bd):
        a = bell(P, 0.68, 0.36, (0.165 + 0.03 * (g.build == "sturdy"), 0.13 + 0.015 * (g.build == "sturdy")),
                 (0.27, 0.22), wave=0.02)
        b = bell(P, 0.38, 0.1, (0.27, 0.22), (0.33, 0.27), wave=0.05, nwave=12)
        return np.minimum(a, b)
    g.layer("primary", skirt)
    hem_band(g, "secondary", 0.03, 0.62, 0.68, rib=False)
    g.paint("secondary", lambda c: (np.abs(c[:, 2] - 0.375) < 0.03) | (c[:, 2] < 0.13), "primary")
    return dict(label="Meadow Maxi Skirt", hides=["Body_Pelvis", "Body_Thighs"],
                colours={"primary": "Skirt", "secondary": "Tiers"})


def bot_bloomers(g):
    trouser_legs(g, "primary", 0.026, 0.66, 0.15, puff=0.05)
    hem_band(g, "secondary", 0.034, 0.6, 0.67, rib=False)
    leg_cuffs(g, "secondary", 0.03, 0.14, 0.19)
    return dict(label="Puffy Pantaloons", hides=["Body_Pelvis", "Body_Thighs", "Body_Shins"],
                colours={"primary": "Pantaloons", "secondary": "Cuffs"})


# ================================================================== SHOES
def shoe_base(g, slot, height, t=0.02, toe=1.0, shaft_t=0.03, sole_slot="secondary", sole_h=0.022, k=0.01):
    def fn(P, bd):
        Q = S.mirror_x(P)
        foot = S.ellipsoid(Q, (0.171, -0.07 - 0.01 * toe, 0.058), (0.083, 0.15 + 0.012 * toe, 0.068))
        foot = S.smax(foot, -Q[..., 2] - 0.012, 0.012)
        shaft = S.smax(bd - shaft_t, np.maximum(Q[..., 2] - height, ax(P) - 0.3), k)
        shaft = np.maximum(shaft, 0.03 - ax(P))
        return S.smin(foot, shaft, 0.03)
    g.layer(slot, fn)
    if sole_slot:
        def sole(P, bd):
            Q = S.mirror_x(P)
            s = S.ellipsoid(Q, (0.171, -0.07 - 0.01 * toe, 0.05), (0.087, 0.156 + 0.012 * toe, 0.06))
            return S.smax(s, np.maximum(Q[..., 2] - sole_h, -Q[..., 2] - 0.014), 0.006)
        g.layer(sole_slot, sole)


def shoes_common(g):
    g.bounds((-0.32, -0.30, -0.03), (0.32, 0.2, 0.36))
    g.target = 4000


def shoe_boots(g):
    shoes_common(g)
    shoe_base(g, "primary", 0.27, shaft_t=0.04)
    g.layer("primary", lambda P, bd: S.smax(bd - 0.05, np.maximum(zr(P, 0.24, 0.29), ax(P) - 0.3), 0.01))
    g.paint("secondary", lambda c: c[:, 2] > 0.245, "primary")
    return dict(label="Tall Boots", hides=["Body_Feet", "Body_Shins"], colours={"primary": "Leather", "secondary": "Sole & cuff"})


def shoe_ankle_boots(g):
    shoes_common(g)
    shoe_base(g, "primary", 0.17, shaft_t=0.03)
    laces = []
    for s in (1, -1):
        for z, y in ((0.1, -0.08), (0.125, -0.06), (0.15, -0.045)):
            laces.append((s * 0.171, y - 0.012, z))
    buttons(g, "fixed_lace", laces, 0.011)
    return dict(label="Lace-up Ankle Boots", hides=["Body_Feet"], colours={"primary": "Boots", "secondary": "Sole"})


def shoe_slip_ons(g):
    shoes_common(g)
    shoe_base(g, "primary", 0.1, shaft_t=0.022, toe=1.4)
    for s in (1, -1):
        g.layer("secondary", lambda P, bd, s=s: S.ellipsoid(P, (s * 0.171, -0.17, 0.075), (0.06, 0.06, 0.03), S.rot_x(-15)))
    return dict(label="Rounded Slip-ons", hides=["Body_Feet"], colours={"primary": "Shoes", "secondary": "Toe cap & sole"})


def shoe_clogs(g):
    shoes_common(g)
    shoe_base(g, "primary", 0.1, shaft_t=0.022, toe=1.6, sole_slot="fixed_wood", sole_h=0.035)
    return dict(label="Wooden Clogs", hides=["Body_Feet"], colours={"primary": "Clog upper"})


def shoe_wellies(g):
    shoes_common(g)
    shoe_base(g, "primary", 0.26, shaft_t=0.05, toe=1.2)
    g.paint("secondary", lambda c: c[:, 2] > 0.235, "primary")
    return dict(label="Puddle Wellies", hides=["Body_Feet", "Body_Shins"], colours={"primary": "Rubber", "secondary": "Trim & sole"})


def shoe_slippers(g):
    shoes_common(g)
    shoe_base(g, "primary", 0.09, shaft_t=0.035, toe=1.5, t=0.03)
    for s in (1, -1):
        g.layer("secondary", lambda P, bd, s=s: S.sphere(P, (s * 0.171, -0.15, 0.115), 0.04))
    return dict(label="Fluffy Slippers", hides=["Body_Feet"], colours={"primary": "Fluff", "secondary": "Pompom & sole"})


# ================================================================== BODY ACCESSORIES
def acc_scarf(g):
    g.bounds((-0.3, -0.3, 0.6), (0.3, 0.3, 1.34))
    g.target = 3000

    def scarf(P, bd):
        wrap = S.torus(P, (0, 0.01, 1.16), 0.085, 0.04, "z")
        wrap = S.smin(wrap, S.torus(P, (0, 0.01, 1.21), 0.075, 0.034, "z"), 0.02)
        end = S.round_cone(P, (0.07, -0.085, 1.16), (0.1, -0.13, 0.86), 0.04, 0.032)
        end = S.smax(end, np.abs(P[..., 1] + 0.13 - (P[..., 2] - 0.86) * 0.12) - 0.012, 0.01)
        end = np.maximum(end, -(bd - 0.03))
        return S.smin(wrap, end, 0.02)
    g.layer("primary", scarf)
    g.paint("secondary", lambda c: (np.sin(c[:, 2] * 70) > 0.6) & (c[:, 2] < 1.1))
    g.paint("secondary", lambda c: (c[:, 2] < 0.885))
    g.weight_mode = "scarf"
    return dict(label="Knitted Scarf", hides=[], colours={"primary": "Scarf", "secondary": "Stripes"})


def acc_satchel(g):
    g.bounds((-0.35, -0.25, 0.4), (0.35, 0.3, 1.25))
    g.target = 3000
    pts = np.array([(-0.17, -0.05, 1.12), (-0.08, -0.14, 0.98), (0.12, -0.15, 0.74), (0.22, -0.06, 0.6)], np.float32)
    back = np.array([(-0.17, 0.05, 1.12), (-0.05, 0.14, 0.95), (0.14, 0.14, 0.72), (0.23, 0.04, 0.6)], np.float32)

    def strap(P, bd):
        d = np.full(P.shape[:-1], 1.0, np.float32)
        for path in (pts, back):
            for i in range(len(path) - 1):
                d = np.minimum(d, S.capsule(P, path[i], path[i + 1], 0.014))
        d = S.smin(d, S.capsule(P, (-0.17, -0.05, 1.12), (-0.17, 0.05, 1.12), 0.016), 0.02)
        return np.maximum(d, -(bd - 0.016))
    g.layer("fixed_leather", strap)
    bag_c = (0.25, 0.0, 0.53)
    g.layer("primary", lambda P, bd: S.rbox(P, bag_c, (0.04, 0.1, 0.085), 0.03, S.rot_z(-8)))
    g.layer("secondary", lambda P, bd: S.rbox(P, (0.285, -0.005, 0.57), (0.012, 0.105, 0.05), 0.012, S.rot_z(-8)))
    g.layer("fixed_brass", lambda P, bd: S.sphere(P, (0.3, -0.005, 0.54), 0.016))
    g.weight_mode = "satchel"
    return dict(label="Forager's Satchel", hides=[], colours={"primary": "Bag", "secondary": "Flap"})


REGISTRY = {
    "top": {"tshirt": top_tshirt, "sweater": top_sweater, "overalls": top_overalls, "tunic": top_tunic,
            "cardigan": top_cardigan, "blouse": top_blouse, "apron_dress": top_apron_dress,
            "vest_shirt": top_vest_shirt, "hooded_cloak": top_hooded_cloak, "raincoat": top_raincoat},
    "bottom": {"trousers": bot_trousers, "work_trousers": bot_work_trousers, "shorts": bot_shorts,
               "skirt": bot_skirt, "long_skirt": bot_long_skirt, "bloomers": bot_bloomers},
    "shoes": {"boots": shoe_boots, "ankle_boots": shoe_ankle_boots, "slip_ons": shoe_slip_ons,
              "clogs": shoe_clogs, "wellies": shoe_wellies, "slippers": shoe_slippers},
    "acc": {"scarf": acc_scarf, "satchel": acc_satchel},
}


# ------------------------------------------------------------------ weights
def custom_weights(g, ob, arm):
    co = cc.vcoords(ob)
    W = cc.get_weights(ob)
    n = len(co)
    zero = lambda: np.zeros(n, np.float32)
    for k in ("hips", "spine", "chest", "upperleg.l", "upperleg.r", "lowerleg.l", "lowerleg.r", "head"):
        W.setdefault(k, zero())
    if g.skirt:
        z0, z1 = g.skirt
        f = np.clip((z0 - co[:, 2]) / (z0 - z1), 0, 1)
        m = co[:, 2] < z0 + 0.02
        m &= np.abs(co[:, 0]) < 0.36
        share = 0.6 * f ** 1.2
        side = np.clip((co[:, 0] + 0.07) / 0.14, 0, 1)
        side = side * side * (3 - 2 * side)
        for k in W:
            W[k][m] *= (1 - f[m])
        W["hips"][m] += f[m] * (1 - share[m])
        W["upperleg.l"][m] += f[m] * share[m] * side[m]
        W["upperleg.r"][m] += f[m] * share[m] * (1 - side[m])
    if g.cape:
        m = (co[:, 1] > 0.06) & (co[:, 2] < 1.06) & (np.abs(co[:, 0]) < 0.32)
        z = co[:, 2]
        for k in W:
            W[k][m] = 0
        t = np.clip((z - 0.55) / 0.45, 0, 1)
        W["chest"][m] = t[m]
        W["spine"][m] = (1 - t[m]) * 0.7
        W["hips"][m] = (1 - t[m]) * 0.3
        # hood: chest only
        m = (co[:, 1] > 0.08) & (co[:, 2] > 1.06)
        for k in W:
            W[k][m] = 0
        W["chest"][m] = 1
    if g.weight_mode == "scarf":
        t = np.clip((co[:, 2] - 1.15) / 0.1, 0, 1)
        for k in W:
            W[k][:] = 0
        W["head"][:] = t * 0.5
        W["chest"][:] = 1 - t * 0.5
    if g.weight_mode == "satchel":
        for k in W:
            W[k][:] = 0
        bag = (co[:, 0] > 0.19) & (co[:, 2] < 0.64)
        t = np.clip((co[:, 2] - 0.6) / 0.4, 0, 1)
        W["chest"][:] = t
        W["spine"][:] = (1 - t) * 0.5
        W["hips"][:] = (1 - t) * 0.5
        W["hips"][bag] = 1
        W["spine"][bag] = 0
        W["chest"][bag] = 0
    cc.set_weights(ob, arm, W)
    cc.tidy_weights(ob)


def build(slot, pid, build_name):
    import bpy
    bpy.ops.wm.open_mainfile(filepath=f"{cc.ROOT}/tools/charart/cache/body_{build_name}.blend")
    cc._MAT_CACHE.clear()
    arm = bpy.data.objects["Rig"]
    src = bpy.data.objects["BodyFull"]
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o.name != "BodyFull":
            bpy.data.objects.remove(o, do_unlink=True)
    g = Garment(build_name)
    meta = REGISTRY[slot][pid](g)
    name = {"top": "Top", "bottom": "Bottom", "shoes": "Shoes", "acc": "Accessory"}[slot]
    ob = g.build_mesh(name)
    cc.transfer_weights(src, ob, arm)
    custom_weights(g, ob, arm)
    # slim = default file; other builds live in <slot>/<build>/<id>.glb (not listed as separate options)
    path = f"{cc.OUT}/{slot}/{pid}.glb" if build_name == "slim" else f"{cc.OUT}/{slot}/{build_name}/{pid}.glb"
    cc.export_glb(path, arm, [ob])
    meta.update(slot=slot, id=pid, tris=cc.mesh_stats([ob]))
    mats = sorted({m.name for m in ob.data.materials})
    meta["materials"] = mats
    os.makedirs(f"{cc.ROOT}/tools/charart/cache/meta", exist_ok=True)
    with open(f"{cc.ROOT}/tools/charart/cache/meta/{slot}_{pid}.json", "w") as f:
        json.dump(meta, f, indent=1)
    print("built", slot, pid, build_name, meta["tris"])


if __name__ == "__main__":
    args = sys.argv[1:]
    builds = ["slim", "sturdy"]
    if args and args[0] in builds:
        builds = [args.pop(0)]
    todo = []
    for slot, items in REGISTRY.items():
        for pid in items:
            if not args or pid in args or slot in args:
                todo.append((slot, pid))
    for b in builds:
        for slot, pid in todo:
            try:
                build(slot, pid, b)
            except Exception as e:
                import traceback
                traceback.print_exc()
                print("FAILED", slot, pid, b, e)
    cc.finish()
