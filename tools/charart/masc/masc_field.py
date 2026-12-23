"""Hearthvale masculine body field (Character Body lead, SPEC v25).

A masculine build `<b>_m` is the feminine build `<b>` passed through one smooth space deformation D (glTF space: x = the
character's left, y up, z forward, metres). D is defined from the FEMININE body of the build (its joints and its torso
surface) and is applied identically to:  the body GLB, the face kit (thicker neck; the face itself is untouched), the eye
kit, and every garment / hat / accessory GLB of that build (first-pass refits). Joints are moved by D as well (rest
rotations are kept), so the rig, bone names and every animation keep working; only translations differ.

What D does (all smooth, all zero on the head):
  * chest: the breast volume is flattened into a broad, low pectoral plate (depth remap in front of the torso);
    cloth that tented off the bust is brought back down onto the new chest, layer order preserved (monotone remap);
  * shoulders: the shoulder joints and everything outward move out by `shoulder` metres, fading down the ribcage
    to the waist (V taper), never touching the neck or head;
  * waist a touch wider, hips (flesh outside the hip joints) narrower, seat slimmer;
  * neck: thicker at the base, fading out before the jaw line (the face kit's neck gets the same field);
  * arms a little fuller; hands and feet a little larger (scaled about the wrist / ankle).
"""
import numpy as np

PARAMS = {
    #             shoulder  hips   waist  seat   neck   arm    hand   foot   pec    flat
    "slim":   dict(shoulder=0.022, hips=0.80, waist=0.07, seat=0.22, neck=0.14, arm=0.07, hand=1.08, foot=1.07, pec=0.010, flat=1.0, snug=0.5),
    "sturdy": dict(shoulder=0.016, hips=0.88, waist=0.04, seat=0.15, neck=0.12, arm=0.06, hand=1.07, foot=1.06, pec=0.013, flat=1.0, snug=0.4),
    "elder":  dict(shoulder=0.018, hips=0.84, waist=0.06, seat=0.18, neck=0.12, arm=0.05, hand=1.07, foot=1.06, pec=0.009, flat=1.0, snug=0.5),
    "soft":   dict(shoulder=0.020, hips=0.82, waist=0.06, seat=0.20, neck=0.12, arm=0.06, hand=1.08, foot=1.07, pec=0.010, flat=1.0, snug=0.5),
}
MASC_SUFFIX = "_m"


def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _blur1d(a, r, axis):
    if r <= 0:
        return a
    k = np.exp(-0.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2)
    k /= k.sum()
    pad = [(0, 0)] * a.ndim
    pad[axis] = (3 * r, 3 * r)
    ap = np.pad(a, pad, mode="edge")
    return np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), axis, ap)


class Field:
    def __init__(self, build, joints, torso, neck_pts=None, torso_normals=None):
        """joints: name -> xyz of the FEMININE body; torso: (N,3) Body_Torso vertices; neck_pts: head-region vertices."""
        self.b = build
        self.p = dict(PARAMS[build])
        J = self.J = {k: np.asarray(v, float) for k, v in joints.items()}
        self.y_sh = J["LeftUpperArm"][1]
        self.x_sh = abs(J["LeftUpperArm"][0])
        self.x_wr = abs(J["LeftHand"][0])
        self.y_neck = J["Neck"][1]
        self.y_head = J["Head"][1]
        self.y_hip = J["LeftUpperLeg"][1]
        self.y_chest = J["Chest"][1]
        self.y_spine = J["Spine"][1]
        self.y_upper = J["UpperChest"][1]
        self.x_leg = abs(J["LeftUpperLeg"][0])
        self.y_knee = J["LeftLowerLeg"][1]
        self.y_ank = J["LeftFoot"][1]
        self.arm = [J["LeftUpperArm"], J["LeftLowerArm"], J["LeftHand"]]
        self.torso_n = None if torso_normals is None else np.asarray(torso_normals, float)
        self._torso_maps(np.asarray(torso, float))
        self._neck_axis(np.asarray(neck_pts if neck_pts is not None else torso, float))

    _STATE = ("gx", "gy", "zb", "bulge", "bulge_drape", "tent", "wc", "zc", "z_seat_c", "neck_y", "neck_z", "neck_line")
    _SCAL = ("y_sh", "x_sh", "x_wr", "y_neck", "y_head", "y_hip", "y_chest", "y_spine", "y_upper", "x_leg", "y_knee", "y_ank")

    def save(self, path):
        d = {k: np.asarray(getattr(self, k)) for k in self._STATE + self._SCAL}
        for k, v in self.J.items():
            d["J_" + k] = v
        d["build"] = np.array(self.b)
        np.savez_compressed(path, **d)

    @classmethod
    def load(cls, path):
        z = np.load(path)
        f = cls.__new__(cls)
        f.b = str(z["build"])
        f.p = dict(PARAMS[f.b])
        f.J = {k[2:]: z[k] for k in z.files if k.startswith("J_")}
        for k in cls._STATE + cls._SCAL:
            v = z[k]
            setattr(f, k, float(v) if v.ndim == 0 else v)
        f.arm = [f.J["LeftUpperArm"], f.J["LeftLowerArm"], f.J["LeftHand"]]
        f.torso_n = None
        f.drape = False
        return f

    # ------------------------------------------------------------------ landmarks from the feminine torso
    def _torso_maps(self, T):
        """Front-depth map zb(x,y) of the torso front, its masculine target zt(x,y), and the cloth 'tent' allowance."""
        self.gx = np.arange(-0.20, 0.2001, 0.005)
        self.gy = np.arange(self.y_spine - 0.10, self.y_sh + 0.06, 0.005)
        nx, ny = len(self.gx), len(self.gy)
        # front surface only: front-facing torso vertices (normal.z > 0.2), linear interpolation over (x, y)
        from scipy.interpolate import griddata
        Nf = self.torso_n if self.torso_n is not None else np.tile([0.0, 0.0, 1.0], (len(T), 1))
        m = (Nf[:, 2] > 0.2) & (T[:, 1] > self.gy[0] - 0.05) & (T[:, 1] < self.gy[-1] + 0.05)
        GX, GY = np.meshgrid(self.gx, self.gy)
        zb = griddata(T[m][:, :2], T[m][:, 2], (GX, GY), method="linear")
        zn = griddata(T[m][:, :2], T[m][:, 2], (GX, GY), method="nearest")
        zb = np.where(np.isnan(zb), zn, zb)
        zb = _blur1d(_blur1d(zb, 1, 0), 1, 1)
        self.zb = zb
        # target: per column, a straight line from the upper abdomen (under the bust) to the upper chest below the
        # clavicles + a soft pectoral plate; the breast volume above that is removed (soft-min so no crease)
        y_ab = self.y_chest - 0.03                          # upper abdomen
        y_cl = self.y_sh - 0.005                           # upper chest under the clavicles
        Y = self.gy[:, None]
        X = self.gx[None, :]
        ia = np.argmin(np.abs(self.gy - y_ab))
        ic = np.argmin(np.abs(self.gy - y_cl))
        za, zc = zb[ia][None, :], zb[ic][None, :]
        t = np.clip((Y - y_ab) / (y_cl - y_ab), 0, 1)
        line = za + (zc - za) * t
        # chest plate bows forward a little in the middle of the span (a broad, flat chest, not a board)
        line = line + 0.010 * np.sin(np.pi * t)
        # pectoral mound: broad, lower edge a soft fold ~ 2/5 up the span, fades into the clavicles
        yc = y_ab + 0.48 * (y_cl - y_ab)
        hgt = (y_cl - y_ab)
        vy = np.where(Y < yc, np.exp(-((Y - yc) / (0.16 * hgt)) ** 2), np.exp(-((Y - yc) / (0.42 * hgt)) ** 2))
        px = np.exp(-((np.abs(X) - 0.062) / 0.050) ** 2)
        pec = self.p["pec"] * vy * px
        cap = line + pec
        k = 0.006                                          # soft-min width
        zt = 0.5 * (zb + cap - np.sqrt((zb - cap) ** 2 + k * k))
        zt = np.minimum(zt, zb)
        # region weight: chest band only, fades towards the armpits and above/below the span
        wy = ss(y_ab - 0.06, y_ab, Y) * (1 - ss(y_cl + 0.02, y_cl + 0.06, Y))
        wx = 1 - ss(0.14, 0.19, np.abs(X))
        w = wy * wx * self.p["flat"]
        self.bulge = (zb - zt) * w                         # >= 0: how far the body front comes back
        # tent: cloth hanging off the bust keeps its distance from the bust, not from the body under it
        tent = self.bulge.copy()
        steps = int(0.10 / 0.005)
        for s in range(1, steps + 1):
            sh = np.vstack([self.bulge[s:], np.repeat(self.bulge[-1:], s, 0)])
            tent = np.maximum(tent, sh * (1 - s / (steps + 1)))
        up = int(0.05 / 0.005)
        for s in range(1, up + 1):
            sh = np.vstack([np.repeat(self.bulge[:1], s, 0), self.bulge[:-s]])
            tent = np.maximum(tent, sh * (1 - s / (up + 1)))
        self.tent = tent
        self._drape_map()
        # where the bust shaped the cloth, loose cloth also comes closer (a loose knit over a flat chest)
        self.wc = np.clip(_blur1d(_blur1d(tent, 3, 0), 3, 1) / 0.012, 0, 1)
        # spine line (centre depth) per y for the front weight
        self.zc = np.zeros(ny)
        for a, y in enumerate(self.gy):
            m = np.abs(T[:, 1] - y) < 0.006
            m &= np.abs(T[:, 0]) < 0.06
            self.zc[a] = 0.5 * (T[m, 2].max() + T[m, 2].min()) if m.sum() > 4 else 0.0
        self.zc = _blur1d(self.zc[None, :], 2, 1)[0]
        # hips / seat landmarks from the same torso + legs (centre depth near the hips)
        m = np.abs(T[:, 1] - self.y_hip) < 0.03
        self.z_seat_c = float(np.median(T[m, 2])) if m.sum() else 0.0

    def _drape_map(self):
        """Drape target for loose / outer cloth (AD r83: thin outer layers drape, not cling): the chest front as cloth hangs
        from it - from the clavicles down, each column keeps the highest point above it, falling away by DRAPE_FALL m per m,
        then softened sideways. Cloth sits over the pectoral apex and falls straight past the fold below it, so the
        pectoral outline does not print through a cloak or capelet."""
        zt = self.zb - self.bulge
        zd = zt.copy()
        dy = 0.005
        for a in range(len(self.gy) - 2, -1, -1):          # rows run bottom -> top; sweep from the top down
            zd[a] = np.maximum(zd[a], zd[a + 1] - 0.35 * dy)
        zd = _blur1d(zd, 3, 1)
        zd = np.maximum(zd, zt)
        # only over the chest band (the drape must not move cloth on the belly far below or on the shoulders)
        Y = self.gy[:, None]
        X = self.gx[None, :]
        w = ss(self.y_chest - 0.10, self.y_chest - 0.02, Y) * (1 - ss(self.y_sh - 0.02, self.y_sh + 0.04, Y)) * (1 - ss(0.15, 0.20, np.abs(X)))
        self.bulge_drape = self.zb - (zt + (zd - zt) * w)
        self.drape = False

    def draped(self):
        """A view of this field that uses the drape target for cloth in front of the chest."""
        import copy
        f = copy.copy(self)
        f.drape = True
        return f

    def _neck_axis(self, H):
        """Straight neck axis z(y) fitted through slice centres (front/back extremes) between the shoulders and the jaw."""
        ys = np.arange(self.y_sh + 0.03, self.y_neck + 0.02, 0.005)
        cy, cz = [], []
        for y in ys:
            m = (np.abs(H[:, 1] - y) < 0.01) & (np.abs(H[:, 0]) < 0.03)
            if m.sum() > 8:
                zs = H[m, 2]
                cy.append(y)
                cz.append(0.5 * (np.percentile(zs, 97) + np.percentile(zs, 3)))
        cy, cz = np.array(cy), np.array(cz)
        if len(cy) >= 3:
            A = np.stack([np.ones_like(cy), cy], 1)
            for _ in range(3):
                c, *_ = np.linalg.lstsq(A, cz, rcond=None)
                res = np.abs(A @ c - cz)
                keep = res <= max(np.median(res) * 2.5, 0.004)
                A, cz, cy = A[keep], cz[keep], cy[keep]
            self.neck_line = c
        else:
            self.neck_line = np.array([float(self.J["Neck"][2]), 0.0])
        self.neck_y = np.array([self.y_sh - 0.05, self.y_head + 0.05])
        self.neck_z = self.neck_line[0] + self.neck_line[1] * np.clip(self.neck_y, self.y_sh + 0.03, self.y_neck + 0.02)

    def _grid(self, A, x, y):
        fx = (x - self.gx[0]) / 0.005
        fy = (y - self.gy[0]) / 0.005
        inside = (fx >= 0) & (fx <= len(self.gx) - 1) & (fy >= 0) & (fy <= len(self.gy) - 1)
        fx = np.clip(fx, 0, len(self.gx) - 1.001)
        fy = np.clip(fy, 0, len(self.gy) - 1.001)
        x0 = fx.astype(int)
        y0 = fy.astype(int)
        tx = fx - x0
        ty = fy - y0
        v = (A[y0, x0] * (1 - tx) * (1 - ty) + A[y0, x0 + 1] * tx * (1 - ty) + A[y0 + 1, x0] * (1 - tx) * ty
             + A[y0 + 1, x0 + 1] * tx * ty)
        return np.where(inside, v, 0.0)

    # ------------------------------------------------------------------ the field
    def __call__(self, P):
        P = np.array(P, float, copy=True)
        if P.ndim == 1:
            return self(P[None])[0]
        p = self.p
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        ax = np.abs(x)
        sg = np.where(x >= 0, 1.0, -1.0)
        # 1. hands (about the wrist) and feet (about the ankle, horizontal only)
        W = self.arm[2]
        wh = ss(self.x_wr - 0.03, self.x_wr, ax) * (1 - ss(0.15, 0.25, np.abs(y - W[1])))
        k = 1 + (p["hand"] - 1) * wh
        nx_ = sg * abs(W[0])
        P[:, 0] = nx_ + (x - nx_) * k
        P[:, 1] = W[1] + (y - W[1]) * k
        P[:, 2] = W[2] + (z - W[2]) * k
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        A = self.J["LeftFoot"]
        fx = sg * abs(A[0])
        wf = (1 - ss(self.y_ank + 0.01, self.y_ank + 0.06, y)) * (1 - ss(0.09, 0.15, np.abs(x - fx)))
        wf *= 1 - ss(0.20, 0.28, np.abs(z - A[2]))
        k = 1 + (p["foot"] - 1) * wf
        P[:, 0] = fx + (x - fx) * k
        P[:, 2] = A[2] + (z - A[2]) * k
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        ax = np.abs(x)

        # 2. fuller arms: radial about the arm axis (T-pose: along x)
        a0, a1, a2 = self.arm
        t = np.clip((ax - a0[0]) / (a2[0] - a0[0]), 0, 1)
        cy = a0[1] + (a2[1] - a0[1]) * t
        cz = a0[2] + (a2[2] - a0[2]) * t
        r = np.hypot(y - cy, z - cz)
        wa = ss(self.x_sh - 0.03, self.x_sh + 0.02, ax) * (1 - ss(0.07, 0.11, r)) * (1 - 0.5 * t)
        wa *= 1 - ss(self.x_wr - 0.02, self.x_wr + 0.01, ax) * 0.6
        # fullness is a fixed OFFSET beyond the skin, not a scale: loose sleeves move out with the arm under them instead of
        # growing (P49: sleeves bunched at the shoulders). r' = r + arm * w * R0 * tanh(r / R0), monotone in r.
        R0 = 0.05
        rn = r + p["arm"] * wa * R0 * np.tanh(r / R0)
        kk = np.where(r > 1e-9, rn / np.maximum(r, 1e-9), 1.0)
        P[:, 1] = cy + (y - cy) * kk
        P[:, 2] = cz + (z - cz) * kk
        x, y, z = P[:, 0], P[:, 1], P[:, 2]

        # 3. thicker neck: radial about the neck axis, full at the base, gone before the jaw / chin
        nz = np.interp(y, self.neck_y, self.neck_z)
        r = np.hypot(x, z - nz)
        lo = self.y_sh + 0.01
        wn = ss(lo - 0.03, lo + 0.01, y) * (1 - ss(self.y_neck + 0.005, self.y_neck + 0.05, y))
        wn *= 1 - ss(0.065, 0.11, r)
        # under the chin the front of the neck fades earlier (keeps the jaw line clean)
        wn *= 1 - ss(self.y_neck - 0.01, self.y_neck + 0.03, y) * ss(0.0, 0.04, z - nz) * 0.7
        k = 1 + p["neck"] * wn
        P[:, 0] = x * k
        P[:, 2] = nz + (z - nz) * k
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        ax = np.abs(x)

        # 4. waist a little wider, hip flesh narrower, slimmer seat
        y_w = 0.5 * (self.y_spine + self.y_chest)
        ww = np.exp(-((y - y_w) / 0.07) ** 2) * (1 - ss(self.x_sh - 0.02, self.x_sh + 0.02, ax))
        P[:, 0] = x * (1 + p["waist"] * ww)
        x = P[:, 0]
        ax = np.abs(x)
        yh = self.y_hip - 0.06
        wh = np.where(y > yh, np.exp(-((y - yh) / 0.12) ** 2), np.exp(-((y - yh) / 0.16) ** 2))
        wh *= 1 - ss(self.y_spine - 0.02, self.y_spine + 0.06, y)
        out = ax > self.x_leg
        nx2 = np.where(out, self.x_leg + (ax - self.x_leg) * (1 - (1 - p["hips"]) * wh), ax)
        P[:, 0] = sg * nx2
        zc = self.z_seat_c
        ws = np.exp(-((y - (self.y_hip - 0.04)) / 0.10) ** 2) * (z < zc)
        P[:, 2] = np.where(z < zc, zc + (z - zc) * (1 - p["seat"] * ws), z)
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        ax = np.abs(x)

        # 5. flat chest: remap depth in front of the torso (body skin -> target; cloth keeps its clearance, layers keep order)
        bul = self._grid(self.bulge_drape if getattr(self, "drape", False) else self.bulge, x, y)
        ten = self._grid(self.tent, x, y)
        zb = self._grid(self.zb, x, y)
        zcen = np.interp(y, self.gy, self.zc)
        depth = np.maximum(np.maximum(zb - zcen, 0.04), bul / 0.6)
        e = z - zb
        T = np.maximum(ten - bul, 0)
        emin = 0.006
        s = np.where(T > 1e-5, ss(0.0, 1.0, (e - emin) / np.maximum(2.0 * T, 1e-5)), 0.0)
        # inside the body the pull fades linearly to the spine line (slope bul/depth << 1: no fold-over)
        inner = np.clip(1 + e / depth, 0.0, 1.0)
        g = e - T * s                                   # clearance after the tent is taken in (monotone in e)
        wc = self._grid(self.wc, x, y) * p["snug"]
        g2 = np.where(g > emin, emin + (g - emin) * (1 - wc), g)
        dz = np.where(e >= 0, bul + (e - g2), bul * inner) * (ax < 0.24)
        P[:, 2] = z - dz
        x, y, z = P[:, 0], P[:, 1], P[:, 2]

        # 6. broader shoulders: lateral shift, full at the shoulder joint and outward, fading down the ribcage to the waist
        a = ss(0.035, self.x_sh, ax)
        # the arm and the cloth over the shoulder cap move together (no fade with height out on the arm: P49 sleeve bunching);
        # near the neck the shift still fades with height, and nothing at head height moves
        v = ss(y_w, self.y_sh - 0.10, y) * (1 - ss(self.y_sh + 0.06, self.y_sh + 0.13, y) * (1 - ss(self.x_sh - 0.06, self.x_sh - 0.01, ax)))
        v *= 1 - ss(self.y_neck + 0.02, self.y_neck + 0.08, y)
        P[:, 0] = x + sg * p["shoulder"] * a * v
        return P

    def jacobian(self, P, eps=2e-4):
        P = np.asarray(P, float)
        J = np.empty((len(P), 3, 3))
        for k in range(3):
            d = np.zeros(3)
            d[k] = eps
            J[:, :, k] = (self(P + d) - self(P - d)) / (2 * eps)
        return J
