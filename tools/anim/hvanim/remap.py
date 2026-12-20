"""Maps positions authored in KayKit (chibi) space onto another body's proportions.

Hands/tools/elbow poles: relative to the *posed* shoulder (hips offset + hips rotation), scaled by arm length;
near the face: relative to the posed head centre, scaled by head size (hand-to-mouth, chin, eye rub stay on target).
Feet offsets and hips motion: scaled by leg length (lateral by hip width).
Seated keys (pose["_seated"]=True: benches, ground, bed): the hips keep their absolute height/position
(furniture is world-fixed) plus the profile's seat_dz."""
from mathutils import Vector, Quaternion

KK = {"spine": Vector((0, 0, 0.598)), "chest": Vector((0, 0, 0.973)), "neck": Vector((0, 0, 1.241)),
      "hips": Vector((0, 0, 0.406)), "sh_l": Vector((0.212, 0, 1.107)), "sh_r": Vector((-0.212, 0, 1.107)),
      "foot_l": Vector((0.171, 0.019, 0.145)), "foot_r": Vector((-0.171, 0.019, 0.145)),
      "arm": 0.672, "head_c": Vector((0, -0.03, 1.62)), "head_r": 0.40}


def smooth(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


class Remap:
    def __init__(self, rig):
        self.on = bool(rig.p.get("remap"))
        g = rig.geo
        self.g = g
        self.seat_dz = rig.p.get("seat_dz", 0.0)
        if self.on:
            self.kl = (g["hips"].z - g["foot_l"].z) / (KK["hips"].z - KK["foot_l"].z)        # vertical hips
            self.kf = (g["leg_l"]) / 0.374                                                        # strides/stances
            self.kx = abs(g["foot_l"].x) / KK["foot_l"].x
            self.ka = 0.5 * (g["arm_l"] + g["arm_r"]) / KK["arm"]
            self.kh = g["head_r"] / KK["head_r"]
            self.kz = self.kl ** 0.5      # vertical foot lifts (hops, steps) scale gentler than strides
        else:
            self.kz = 1.0
            self.kf = 1.0
            self.kl = self.kx = self.ka = self.kh = 1.0
        self.set_pose(Vector(), Quaternion(), False)

    def set_pose(self, hips_loc_k, hips_q, seated, qs=None, qc=None, qh=None):
        self.hl_k = Vector(hips_loc_k)
        self.q = Quaternion(hips_q)
        self.qs = Quaternion(qs) if qs is not None else Quaternion()
        self.qc = Quaternion(qc) if qc is not None else Quaternion()
        self.qh = Quaternion(qh) if qh is not None else Quaternion()
        self.seated = seated
        self.hl_a = self.hips_loc(self.hl_k)
        self.H_k = KK["hips"] + self.hl_k
        self.H_a = self.g["hips"] + self.hl_a

    # ---------------------------------------------------------------- hips
    def hips_loc(self, v):
        v = Vector(v)
        if not self.on:
            return v
        if self.seated:
            return KK["hips"] + v + Vector((0, 0, self.seat_dz)) - self.g["hips"]
        return Vector((v.x * self.kx, v.y * self.kf, v.z * (self.kl if v.z < 0 else self.kz)))

    # ---------------------------------------------------------------- posed landmarks
    def _chain(self, H, hips, spine, chest, neck, p, upto):
        """FK of a rest point through hips -> spine -> chest (-> head) with this key's rotations."""
        q1 = self.q
        q2 = q1 @ self.qs
        q3 = q2 @ self.qc
        out = H + q1 @ (spine - hips) + q2 @ (chest - spine)
        if upto == "chest":
            return out + q3 @ (p - chest)
        q4 = q3 @ self.qh
        return out + q3 @ (neck - chest) + q4 @ (p - neck)

    def _posed(self, rest_k, rest_a, upto="chest"):
        g = self.g
        return (self._chain(self.H_k, KK["hips"], KK["spine"], KK["chest"], KK["neck"], rest_k, upto),
                self._chain(self.H_a, g["hips"], g["spine"], g["chest"], g["neck"], rest_a, upto))

    def shoulder(self, side):
        return self._posed(KK["sh_" + side], self.g["sh_" + side])[1]

    def arm_reach(self, side):
        return 0.485 * (self.g["arm_" + side] / KK["arm"] if self.on else 1.0)

    def hand(self, side, p, face=False):
        p = Vector(p)
        if not self.on:
            return p
        if face:
            hk, ha = self._posed(KK["head_c"], self.g["head_c"], "head")
            return ha + (p - hk) * self.kh
        sk, sa = self._posed(KK["sh_" + side], self.g["sh_" + side])
        return sa + (p - sk) * self.ka

    def foot_off(self, off):
        off = Vector(off)
        if not self.on:
            return off
        return Vector((off.x * self.kx, off.y * self.kf, off.z * self.kz))

    def foot_world(self, side, off):
        """Seated keys: feet placed relative to the (absolute) hips horizontally, ground height kept absolute."""
        fk = KK["foot_" + side] + Vector(off)
        rel = fk - self.H_k
        fa = self.H_a + Vector((rel.x * self.kx, rel.y * self.kf, 0))
        fa.z = self.g["foot_" + side].z + (fk.z - KK["foot_" + side].z) * self.kz
        return fa

    def knee(self, p):
        p = Vector(p)
        if not self.on:
            return p
        return self.H_a + (p - self.H_k) * self.kl
