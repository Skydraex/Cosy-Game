"""Pose-key curve engine.

Character-space helpers (character faces -Y in Blender; right = -X; up = +Z):
  P(right, fwd, up)  -> armature-space point/direction
  R(fwd=, side=, turn=)  FK rotation of a bone in its parent-at-rest space, degrees:
        fwd  = bend/pitch forward (head nods down, spine leans forward)
        side = lean towards the character's right
        turn = turn towards the character's right
  Hand(pos, fingers, back)  IK palm target: palm position, finger direction, back-of-hand direction
  Tool(pos, shaft, blade)   IK right-hand target for a held tool (handslot.r): shaft (+Y of the tool) and
                            the direction its business end faces (axe blade / pick point / hoe blade = tool -X)
  OnTool(s, flip)           left hand glued to the right-hand tool, s metres along the shaft from the right grip
  Foot(off, rot)            IK foot target relative to the planted rest position (+ R() rotation)
Key(t, pose, ease, stop)    ease is the curve used to ARRIVE at this key from the previous one.
"""
import math, json
import bpy
from mathutils import Matrix, Vector, Quaternion, Euler

FPS = 30


def P(r=0.0, f=0.0, u=0.0):
    return Vector((-r, -f, u))


def D(r=0.0, f=0.0, u=0.0):
    v = Vector((-r, -f, u))
    return v.normalized() if v.length > 1e-9 else v


class R:
    def __init__(self, fwd=0.0, side=0.0, turn=0.0):
        self.fwd, self.side, self.turn = fwd, side, turn

    def quat(self):
        q = Quaternion((0, 0, 1), math.radians(-self.turn)) @ Quaternion((0, 1, 0), math.radians(-self.side)) \
            @ Quaternion((1, 0, 0), math.radians(self.fwd))
        return q

    def __add__(self, o):
        return R(self.fwd + o.fwd, self.side + o.side, self.turn + o.turn)

    def __repr__(self):
        return "R(%g,%g,%g)" % (self.fwd, self.side, self.turn)


class Q:
    """Raw basis quaternion (already in bone-local rest-relative space) - KayKit rig only."""
    def __init__(self, q):
        self.q = Quaternion(q)


class RQ:
    """Rotation of a bone in its parent-at-rest space, as an armature-space delta quaternion (rig independent)."""
    def __init__(self, q):
        self.q = Quaternion(q)

    def quat(self):
        return self.q.copy()


# finger poses: curl per finger (thumb, index, middle, ring, little) 0..1, spread 0..1
HANDS = {
    "relaxed": (0.25, 0.25, 0.32, 0.38, 0.45, 0.15),
    "fist": (0.8, 0.9, 0.95, 0.95, 0.95, 0.0),      # gripping a tool handle
    "hold": (0.55, 0.6, 0.65, 0.7, 0.75, 0.05),     # holding food / a mug / a fish
    "point": (0.7, 0.0, 0.95, 0.95, 0.95, 0.0),
    "open": (0.05, 0.0, 0.02, 0.04, 0.06, 0.8),
    "flat": (0.1, 0.02, 0.02, 0.02, 0.02, 0.1),     # clap, pat, palms on a seat
    "cup": (0.35, 0.4, 0.45, 0.5, 0.55, 0.1),
}


CURL_ANG = (70.0, 90.0, 60.0)
THUMB_ANG = (30.0, 40.0, 45.0)


def expand_fingers(v):
    """Hand shape -> 17 numbers: 15 flex angles in degrees (finger-major, 3 phalanges each), spread, thumb swing.
    Accepts the classic 6-tuple (curl per finger 0..1 + spread) or a full 17-vector (per-phalanx posing)."""
    v = list(v)
    if len(v) >= 17:
        return v[:17]
    out = []
    for fi in range(5):
        tab = THUMB_ANG if fi == 0 else CURL_ANG
        out += [tab[k] * v[fi] for k in range(3)]
    return out + [v[5] if len(v) > 5 else 0.0, 0.0]


def phalanges(thumb, index, middle, ring, little, spread=0.0, thumb_swing=0.0):
    """Full finger posing: each finger is a (proximal, middle, distal) flex triple in degrees."""
    return tuple(thumb) + tuple(index) + tuple(middle) + tuple(ring) + tuple(little) + (spread, thumb_swing)


def _frame(y, z_hint):
    y = Vector(y).normalized()
    x = y.cross(Vector(z_hint))
    if x.length < 1e-6:
        x = y.cross(Vector((0, 0, 1)) if abs(y.z) < 0.9 else Vector((1, 0, 0)))
    x.normalize()
    z = x.cross(y).normalized()
    m = Matrix((x, y, z)).transposed()
    return m.to_quaternion()


class Hand:
    """face=True: the target touches the face (mouth, chin, eyes) and is remapped relative to the head."""
    def __init__(self, pos, fingers=None, back=None, rot=None, face=False, world=False, ground=False):
        self.pos = Vector(pos)
        self.face = face
        self.ground = ground  # touching the ground/crop: keep the absolute height, remap only horizontally
        self.world = world   # world-fixed surface (counter top, seat): no proportion remap
        self.fingers = Vector(fingers) if fingers is not None else None
        self.back = Vector(back) if back is not None else None
        self.rot = rot  # raw wrist rotation (armature space) if given


class Tool:
    """auto=N: let the solver roll the face direction up to N degrees around the shaft to keep the wrist reachable."""
    def __init__(self, pos, shaft, blade, auto=0.0):
        self.pos, self.shaft, self.blade = Vector(pos), Vector(shaft), Vector(blade)
        self.auto = auto


class OnTool:
    def __init__(self, s=-0.17, flip=True, roll=0.0):
        self.s, self.flip, self.roll = s, flip, roll


class Foot:
    def __init__(self, off=(0, 0, 0), rot=None):
        self.off = Vector(off)
        self.rot = rot or R()


class Key:
    def __init__(self, t, pose, ease="smooth", stop=False):
        self.t, self.pose, self.ease, self.stop = t, pose, ease, stop


# ---------------------------------------------------------------- easing
C1 = 1.70158


def ease(name, u):
    if name in ("smooth", "linear"):
        return u
    if name == "in":
        return u * u
    if name == "in3":
        return u * u * u
    if name == "out":
        return 1 - (1 - u) ** 2
    if name == "out3":
        return 1 - (1 - u) ** 3
    if name == "inout":
        return u * u * (3 - 2 * u)
    if name == "back":
        c3 = C1 + 1
        return 1 + c3 * (u - 1) ** 3 + C1 * (u - 1) ** 2
    if name == "hold":
        return 0.0 if u < 1 else 1.0
    raise ValueError(name)


DEFAULT_DELAY = {"hips": -0.035, "hips_loc": -0.035, "spine": -0.01, "chest": 0.02, "head": 0.06}

ARM_FK = ["upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r"]


class Clip:
    def __init__(self, name, length, keys, loop=False, tool="", impact=None, events=None, delay=None,
                 replaces="", notes="", held_l="", hips_lead=True, props=None, fingers=None):
        if loop:
            # loops must be a whole number of frames so the last baked frame == the first
            snapped = max(1, round(length * FPS)) / FPS
            if abs(snapped - length) > 1e-6:
                keys = [Key(k.t * snapped / length, k.pose, k.ease, k.stop) for k in keys]
                length = snapped
        self.name, self.length, self.keys, self.loop = name, length, keys, loop
        self.tool, self.impact, self.events = tool, impact, events or {}
        self.delay = dict(DEFAULT_DELAY)
        if delay:
            self.delay.update(delay)
        self.replaces, self.notes = replaces, notes
        self.fingers = fingers or {}   # default hand shapes per side, e.g. {"r": "hold"}
        self.props = props or []   # preview only: [(gltf path, (x, y, z) armature, rot_z_deg)]


class Engine:
    def __init__(self, rig):
        self.rig = rig
        self.arm = rig.arm
        self.grip_y = 0.0
        self.tool_front = (-1, 0, 0)
        self._cur_hips = Vector()
        from .remap import Remap
        self.remap = Remap(rig)
        self.B = rig.B
        # default pole positions
        self.default_poles = {
            "elbow_l": P(-0.55, -0.45, 0.75), "elbow_r": P(0.55, -0.45, 0.75),
            "knee_l": P(-0.2, 0.9, 0.35), "knee_r": P(0.2, 0.9, 0.35)}

    # ------------------------------------------------------------ resolve specs -> numeric
    def fk_quat(self, bone, spec):
        """-> armature-space delta rotation (in parent-at-rest space)."""
        if isinstance(spec, Q):
            Bq = self.B[bone].to_quaternion()
            return Bq @ spec.q @ Bq.inverted()
        return spec.quat()

    def hand_value(self, side, spec):
        """-> (wrist_head_pos, wrist_rot) armature space"""
        rel = self.rig.slot_rel[side]
        if isinstance(spec, Tool) and spec.auto:
            sh = self.remap.shoulder(side)
            y = Vector(spec.shaft).normalized()
            best = None
            for a in range(-int(spec.auto), int(spec.auto) + 1, 10):
                f = Quaternion(y, math.radians(a)) @ Vector(spec.blade)
                v = self.hand_value(side, Tool(spec.pos, spec.shaft, f))
                d = (v[0] - sh).length
                cost = max(0.0, d - 0.44) * 10 + abs(a) * 0.002
                if best is None or cost < best[0]:
                    best = (cost, v)
            return best[1]
        if isinstance(spec, Tool):
            # world basis from (shaft, front) ; tool basis from (Y, front axis of this tool)
            y = Vector(spec.shaft).normalized()
            f = Vector(spec.blade)
            f = (f - y * f.dot(y)).normalized()
            wb = Matrix((y.cross(f), y, f)).transposed()          # columns: (y x f, y, f)
            ty = Vector((0, 1, 0))
            tf = Vector(self.tool_front)
            tb = Matrix((ty.cross(tf), ty, tf)).transposed()
            T = (wb @ tb.inverted()).to_quaternion()
            H = T @ Quaternion((0, 1, 0), math.radians(self.grip_y)).inverted()
            W = H @ rel.to_quaternion().inverted()
            wpos = self.remap.hand(side, spec.pos) - W @ rel.to_translation()
            return (wpos, W)
        if isinstance(spec, Hand):
            if spec.rot is not None:
                W = Quaternion(spec.rot)
            else:
                y = Vector(spec.fingers).normalized()
                zb = Vector(spec.back)
                z = (zb - y * zb.dot(y)).normalized()
                x = y.cross(z).normalized()
                W = Matrix((x, y, z)).transposed().to_quaternion()
            W = W @ self.rig.hand_c[side]
            tgt = spec.pos if spec.world else self.remap.hand(side, spec.pos, spec.face)
            if spec.ground:
                tgt = Vector((tgt.x, tgt.y, spec.pos.z))
            wpos = tgt - W @ rel.to_translation()
            return (wpos, W)
        raise TypeError(spec)

    def foot_value(self, side, spec):
        b = "foot." + side
        base = self.B[b].to_translation()
        rot = spec.rot.quat() @ self.B[b].to_quaternion()
        if self.remap.on and self.remap.seated:
            return (self.remap.foot_world(side, spec.off), rot)
        return (base + self.remap.foot_off(spec.off), rot)

    def resolve(self, ch, spec, pose=None):
        if pose is not None:
            hl = pose.get("hips_loc")
            self._cur_hips = Vector(hl) if hl is not None and not isinstance(hl, R) else Vector()
            def _q(n):
                sp = pose.get(n)
                return self.fk_quat(n, sp) if sp is not None else Quaternion()
            self.remap.set_pose(self._cur_hips, _q("hips"), pose.get("_seated", False), _q("spine"), _q("chest"), _q("head"))
        if ch in ("fingers_l", "fingers_r"):
            v = HANDS[spec] if isinstance(spec, str) else spec
            return ("v", Vector(expand_fingers(v)))
        if ch in ("legik",):
            return ("v", Vector((float(spec), 0.0, 0.0)))
        if ch == "hips_loc":
            return ("v", self.remap.hips_loc(Vector(spec)))
        if ch.startswith("elbow_"):
            return ("v", self.remap.hand(ch[-1], Vector(spec)))
        if ch.startswith("knee_"):
            return ("v", self.remap.knee(Vector(spec)))
        if ch in ("hand_l", "hand_r"):
            if isinstance(spec, OnTool):
                return ("ontool", spec)
            return ("pr",) + self.hand_value(ch[-1], spec)
        if ch in ("foot_l", "foot_r"):
            return ("pr",) + self.foot_value(ch[-1], spec)
        return ("q", self.fk_quat(ch, spec))

    def auto_fingers(self, clip, side, pose):
        h = pose.get("hand_" + side)
        if isinstance(h, (Tool, OnTool)):
            return "fist"
        fd = getattr(clip, "fingers", None) or {}
        return fd.get(side, "relaxed")

    def default_spec(self, c):
        """Neutral value for a channel a key doesn't mention."""
        if c == "hips_loc":
            return Vector((0, 0, 0))
        if c == "legik":
            return 1.0
        if c in self.default_poles:
            return self.default_poles[c]
        if c in ("foot_l", "foot_r"):
            return Foot()
        if c in ("hand_l", "hand_r"):
            return None
        return R()

    # ------------------------------------------------------------ sampling
    def build_tracks(self, clip):
        from .rig import GRIP_ROT_Y, TOOL_FRONT, tool_key
        self.grip_y = GRIP_ROT_Y.get(tool_key(clip.tool), 0.0) if clip.tool else 0.0
        self.tool_front = TOOL_FRONT.get(tool_key(clip.tool), (-1, 0, 0)) if clip.tool else (-1, 0, 0)
        chans = []
        for k in clip.keys:
            for c in k.pose:
                if c not in chans and not c.startswith("_"):
                    chans.append(c)
        if self.rig.has_fingers():
            for s_ in "lr":
                if "fingers_" + s_ not in chans:
                    chans.append("fingers_" + s_)
        keys = list(clip.keys)
        if clip.loop and abs(keys[-1].t - clip.length) > 1e-6:
            keys.append(Key(clip.length, keys[0].pose, keys[0].ease, keys[0].stop))
        tracks = {}
        for c in chans:
            pts = []
            for k in keys:
                if c.startswith("fingers_") and c not in k.pose:
                    spec = self.auto_fingers(clip, c[-1], k.pose)
                else:
                    spec = k.pose[c] if c in k.pose else self.default_spec(c)
                if spec is None:
                    continue
                pts.append((k.t, self.resolve(c, spec, k.pose), k.ease, k.stop))
            tracks[c] = pts
        # hemisphere-align quaternions along each track
        for c, pts in tracks.items():
            prev = None
            for i, (t, v, e, s) in enumerate(pts):
                if v[0] == "q":
                    q = v[1]
                    if prev is not None and q.dot(prev) < 0:
                        q = -q
                    prev = q
                    pts[i] = (t, ("q", q), e, s)
                elif v[0] == "pr":
                    q = v[2]
                    if prev is not None and q.dot(prev) < 0:
                        q = -q
                    prev = q
                    pts[i] = (t, ("pr", v[1], q), e, s)
        return tracks

    @staticmethod
    def _vec(v):
        if v[0] == "q":
            return list(v[1])
        if v[0] == "v":
            return list(v[1])
        if v[0] == "pr":
            return list(v[1]) + list(v[2])
        return None

    def sample(self, pts, t, loop, length):
        if pts[0][1][0] == "ontool":
            return pts[0][1]
        n = len(pts)
        if n == 1:
            return pts[0][1]
        if loop:
            t = t % length
        if t <= pts[0][0]:
            return pts[0][1]
        if t >= pts[-1][0]:
            return pts[-1][1]
        i = 0
        while i < n - 2 and t > pts[i + 1][0]:
            i += 1
        t0, v0, _, s0 = pts[i]
        t1, v1, e1, s1 = pts[i + 1]
        d = t1 - t0
        u = (t - t0) / d if d > 0 else 1.0
        a = self._vec(v0)
        b = self._vec(v1)

        def vel(j):
            if pts[j][3]:
                return [0.0] * len(a)
            if loop:
                jp = j - 1 if j > 0 else n - 2
                jn = j + 1 if j < n - 1 else 1
                tp = pts[jp][0] - (length if j == 0 else 0)
                tn = pts[jn][0] + (length if j == n - 1 else 0)
            else:
                if j == 0 or j == n - 1:
                    return [0.0] * len(a)
                jp, jn = j - 1, j + 1
                tp, tn = pts[jp][0], pts[jn][0]
            vp, vn = self._vec(pts[jp][1]), self._vec(pts[jn][1])
            # keep quaternion hemispheres consistent with a
            dt = max(tn - tp, 1e-4)
            return [(vn[k] - vp[k]) / dt for k in range(len(a))]

        m0 = [x * d for x in vel(i)]
        m1 = [x * d for x in vel(i + 1)]
        if e1 == "hold":
            w = a if u < 1 else b
            return self._unvec(v0, w)
        s = ease(e1, u)
        h00 = 2 * s ** 3 - 3 * s ** 2 + 1
        h10 = s ** 3 - 2 * s ** 2 + s
        h01 = -2 * s ** 3 + 3 * s ** 2
        h11 = s ** 3 - s ** 2
        if e1 in ("back",):
            # overshoot: linear extrapolation in s beyond 1 handled by Hermite naturally (s>1)
            pass
        out = [h00 * a[k] + h10 * m0[k] + h01 * b[k] + h11 * m1[k] for k in range(len(a))]
        return self._unvec(v0, out)

    @staticmethod
    def _unvec(proto, w):
        if proto[0] == "q":
            return ("q", Quaternion(w).normalized())
        if proto[0] == "v":
            return ("v", Vector(w))
        return ("pr", Vector(w[:3]), Quaternion(w[3:]).normalized())

    # ------------------------------------------------------------ apply + bake
    def apply(self, clip, tracks, t):
        A = self.arm
        pb = A.pose.bones
        for b in pb:
            b.rotation_quaternion = (1, 0, 0, 0)
            b.location = (0, 0, 0)
        arm_ik = {"l": "hand_l" in tracks, "r": "hand_r" in tracks}
        self.rig.set_ik(arm_ik["l"], arm_ik["r"], True)
        for s_ in "lr":
            pb[self.rig.actual("lowerleg." + s_)].constraints["IK"].influence = 1.0
            pb[self.rig.actual("foot." + s_)].constraints["ROT"].influence = 1.0
        E = self.rig.empties
        # defaults
        self.remap.set_pose(Vector(), Quaternion(), False)
        for s in "lr":
            fv = self.foot_value(s, Foot())
            E["T_foot_" + s].location = fv[0]
            E["T_foot_" + s].rotation_quaternion = fv[1]
            E["P_knee_" + s].location = self.remap.knee(self.default_poles["knee_" + s])
            E["P_elbow_" + s].location = self.remap.hand(s, self.default_poles["elbow_" + s])
        ontool = None
        rig = self.rig
        for c, pts in tracks.items():
            dl = clip.delay.get(c, 0.0)
            tt = t - dl
            if not clip.loop:
                tt = min(max(tt, 0.0), clip.length)
            v = self.sample(pts, tt, clip.loop, clip.length)
            if v[0] == "q":
                for bn, w in rig.parts(c):
                    q = Quaternion().slerp(v[1], w) if w < 0.999 else v[1]
                    Bq = rig.Bact[bn].to_quaternion()
                    pb[bn].rotation_quaternion = Bq.inverted() @ q @ Bq
            elif c in ("fingers_l", "fingers_r"):
                self.apply_fingers(c[-1], v[1])
            elif c == "legik":
                w = min(1.0, max(0.0, v[1].x))
                for s_ in "lr":
                    pb[rig.actual("lowerleg." + s_)].constraints["IK"].influence = w
                    pb[rig.actual("foot." + s_)].constraints["ROT"].influence = w
            elif c == "hips_loc":
                hb = rig.actual("hips")
                Bq = rig.Bact[hb].to_quaternion()
                pb[hb].location = Bq.inverted() @ v[1]
            elif c.startswith("elbow_") or c.startswith("knee_"):
                key = ("P_elbow_" if c.startswith("elbow") else "P_knee_") + c[-1]
                E[key].location = v[1]
            elif c in ("hand_l", "hand_r"):
                if v[0] == "ontool":
                    ontool = (c[-1], v[1])
                else:
                    E["T_hand_" + c[-1]].location = v[1]
                    E["T_hand_" + c[-1]].rotation_quaternion = v[2]
            elif c in ("foot_l", "foot_r"):
                E["T_foot_" + c[-1]].location = v[1]
                E["T_foot_" + c[-1]].rotation_quaternion = v[2]
        bpy.context.view_layer.update()
        if ontool:
            side, spec = ontool
            # right handslot evaluated frame
            M = self.rig.slot_matrix("r")
            H = M.to_quaternion()
            y = H @ Vector((0, 1, 0))
            Hl = H
            if spec.flip:
                Hl = Quaternion(y, math.pi) @ H
            if spec.roll:
                Hl = Quaternion(y, math.radians(spec.roll)) @ Hl
            rel = self.rig.slot_rel["l"]
            W = Hl @ rel.to_quaternion().inverted()
            sh = A.pose.bones[self.rig.actual("upperarm.l")].head
            reach = self.remap.arm_reach("l")
            # slide the left hand along the shaft (nearest to the authored spot) until it is reachable
            best = None
            for k in range(0, 13):
                for sgn in ((1,) if k == 0 else (1, -1)):
                    sv = spec.s + sgn * k * 0.02
                    wp = M.to_translation() + y * sv - W @ rel.to_translation()
                    if (wp - sh).length <= reach:
                        best = wp
                        break
                if best is not None:
                    break
            if best is None:
                best = M.to_translation() + y * spec.s - W @ rel.to_translation()
            E["T_hand_l"].location = best
            E["T_hand_l"].rotation_quaternion = W
            bpy.context.view_layer.update()

    def apply_fingers(self, side, v):
        """v = expand_fingers() vector: 15 flex angles (deg; thumb, index, middle, ring, little x 3 phalanges),
        spread (0..1), thumb swing (deg, the thumb metacarpal turning across / away from the palm)."""
        pb = self.arm.pose.bones
        order = {"Thumb": 0, "Index": 1, "Middle": 2, "Ring": 3, "Little": 4}
        spread_sign = {"Index": 1.0, "Middle": 0.2, "Ring": -0.6, "Little": -1.0, "Thumb": 1.2}
        v = expand_fingers(v)
        for b, fi, k, axis, back in self.rig.fingers[side]:
            ang = v[order[fi] * 3 + k]
            q = Quaternion(axis, math.radians(ang))
            if k == 0:
                sp = spread_sign[fi] * v[15] * 9.0 * (1 if side == "l" else -1)
                if fi == "Thumb":
                    sp += v[16] * (1 if side == "l" else -1)
                q = Quaternion(back, math.radians(sp)) @ q
            Bq = self.rig.Bact[b].to_quaternion()
            pb[b].rotation_quaternion = Bq.inverted() @ q @ Bq

    def read_basis(self):
        """Evaluated pose (with constraints) -> per-bone (loc, quat) basis."""
        A = self.arm
        out = {}
        mats = {b.name: b.matrix.copy() for b in A.pose.bones}
        for b in A.data.bones:
            M = mats[b.name]
            if b.parent:
                base = mats[b.parent.name] @ self.rig.rest_rel[b.name]
            else:
                base = b.matrix_local
            basis = base.inverted() @ M
            loc, rot, _ = basis.decompose()
            out[b.name] = (loc, rot)
        return out

    def bake(self, clip):
        tracks = self.build_tracks(clip)
        n = max(1, int(round(clip.length * FPS)))
        frames = []
        worst = {}
        pb = self.arm.pose.bones
        for f in range(n + 1):
            t = min(f / FPS, clip.length)
            self.apply(clip, tracks, t)
            for s in "lr":
                for ch, bone, emp in (("hand_" + s, self.rig.actual("wrist." + s), "T_hand_" + s),
                                      ("foot_" + s, self.rig.actual("foot." + s), "T_foot_" + s)):
                    if ch in tracks or (ch.startswith("foot") and "legik" not in tracks):
                        err = (pb[bone].head - self.rig.empties[emp].location).length
                        if err > worst.get(ch, (0, 0))[0]:
                            worst[ch] = (err, f)
            frames.append(self.read_basis())
        self.last_reach = {k: v for k, v in worst.items() if v[0] > 0.03}
        if self.last_reach:
            print("REACH %s: %s" % (clip.name, ", ".join("%s %.2fm@%.2fs" % (k, v[0], v[1] / FPS) for k, v in self.last_reach.items())))
        return frames

    def apply_baked(self, frame):
        self.rig.set_ik(False, False, False)
        pb = self.arm.pose.bones
        for b in pb:
            b.rotation_quaternion = (1, 0, 0, 0)
            b.location = (0, 0, 0)
        for name, (loc, rot) in frame.items():
            pb[name].rotation_quaternion = rot
            pb[name].location = loc
        bpy.context.view_layer.update()


from .rig import LOGICAL as DEFORM
DEFORM_SET = set(DEFORM)


def reverse_keys(keys, length):
    """Play a key list backwards (get-in -> get-out). Easing is mirrored."""
    flip = {"in": "out", "out": "in", "in3": "out3", "out3": "in3"}
    out = []
    ks = sorted(keys, key=lambda k: k.t)
    for i in range(len(ks) - 1, -1, -1):
        k = ks[i]
        e = ks[i + 1].ease if i + 1 < len(ks) else "inout"
        out.append(Key(length - k.t, k.pose, flip.get(e, e), k.stop))
    return out


def frames_to_json(clip, frames, rig=None):
    bones = {}
    for name in frames[0].keys():
        rot = []
        loc = []
        for fr in frames:
            l, q = fr[name]
            rot.append([round(q.w, 5), round(q.x, 5), round(q.y, 5), round(q.z, 5)])
            loc.append([round(l.x, 5), round(l.y, 5), round(l.z, 5)])
        moving_loc = any(max(abs(c) for c in v) > 1e-4 for v in loc)
        bones[name] = {"rot": rot}
        if moving_loc:
            bones[name]["loc"] = loc
    real = (len(frames) - 1) / FPS
    k = clip.length / real if real > 0 else 1.0
    impact = None if clip.impact is None else round(clip.impact * k, 4)
    events = {e: round(v * k, 4) for e, v in (clip.events or {}).items()}
    return {"name": clip.name, "fps": FPS, "length": real, "loop": clip.loop, "frames": len(frames),
            "impact": impact, "events": events, "held": clip.tool, "replaces": clip.replaces,
            "notes": clip.notes, "speed": getattr(clip, "speed", None), "bones": bones,
            "rig": rig.p["name"] if rig else "kaykit", "skel_path": rig.p["skel_path"] if rig else "Rig/Skeleton3D",
            "pos_bones": [n for n in (rig.actual("root"), rig.actual("hips")) if n] if rig else ["root", "hips"],
            "rest": _rest_json(rig) if rig else None}


def _rest_json(rig):
    """Godot-space local rest per bone (parentless bones get the Blender Z-up -> glTF Y-up conversion)."""
    import math as _m
    C = Matrix.Rotation(_m.radians(-90), 4, 'X')
    out = {}
    for b in rig.arm.data.bones:
        M = rig.rest_rel[b.name] if b.parent else C @ b.matrix_local
        loc, q, _ = M.decompose()
        out[b.name] = [[round(v, 6) for v in loc], [round(q.w, 6), round(q.x, 6), round(q.y, 6), round(q.z, 6)]]
    return out


def baked_from_json(d):
    frames = []
    for i in range(d["frames"]):
        fr = {}
        for name, b in d["bones"].items():
            q = Quaternion(b["rot"][i])
            l = Vector(b["loc"][i]) if "loc" in b else Vector()
            fr[name] = (l, q)
        frames.append(fr)
    return frames
