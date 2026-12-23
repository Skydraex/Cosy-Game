"""Clean head base for the Eye & Face kit (round 3+).

Character art's cached v2 head carries heavy 'big eye / narrow jaw' deformations that read alien. The kit now rebuilds the
head region from the CLEAN MakeHuman CC0 head (same topology and skin weights): macro targets + a blend towards the
MakeHuman child head (round cheeks, short nose, small chin = baby schema), similarity-fitted onto the cached cranium so
every hair/hat kit still fits, and blended into the cached neck by the Head/Jaw skin weights.
"""
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mhbase as M

# per build: youth = blend of the head towards the MakeHuman child head (0..1)
YOUTH = {"soft": 0.48, "slim": 0.48, "sturdy": 0.30, "elder": 0.20, "child": 0.0, "masc": 0.48, "masc_elder": 0.30}
# SPEC v25 masculine face sources (Face Artist, AD round 77): the MakeHuman MALE macro head (squarer jaw, stronger chin, wider
# nose and mouth, lower flatter brow ridge) under the same stylisation as the hero face. Used for kits/face/face_<b>_m.glb.
FACE_SOURCES = {
    "masc": dict(gender=0.62, ages={"young": 1.0}, muscle_mix={"averagemuscle": 0.6, "maxmuscle": 0.4},
                 weight_mix={"averageweight": 1.0}),
    "masc_elder": dict(gender=0.70, ages={"young": 0.35, "old": 0.65}, muscle_mix={"averagemuscle": 0.7, "minmuscle": 0.3},
                       weight_mix={"averageweight": 1.0}),
}
_cache = {}


def sstep(e0, e1, x):
    t = np.clip((np.asarray(x, np.float64) - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def base_data():
    if "obj" not in _cache:
        v, faces, groups = M.load_obj()
        groups = np.array(groups)
        body_f = [f for f, g in zip(faces, groups) if g == "body"]
        used = np.array(sorted({i for f in body_f for i in f}))
        _cache["obj"] = (v, faces, groups, used)
    return _cache["obj"]


def clean_verts(build, youth=None):
    """Full MakeHuman vertex array (Blender space, MH scale) for the build's macro mix + child-head blend. No stylisation."""
    import mhbody as MB
    b = FACE_SOURCES[build] if build in FACE_SOURCES else MB.BUILDS[build]
    v, faces, groups, used = base_data()
    sk = M.skeleton()
    vv = M.to_blender(M.apply_targets(v, M.macro_ages(b["gender"], b["ages"], muscle_mix=b["muscle_mix"], weight_mix=b["weight_mix"],
                                                       race=b.get("race", (1 / 3, 1 / 3, 1 / 3)))))
    youth = YOUTH.get(build, 0.5) if youth is None else youth
    if youth > 0 and "child" not in b["ages"]:
        J = M.joint_positions(vv, sk)
        vc = M.to_blender(M.apply_targets(v, M.macro_ages(b["gender"], {"child": 1.0})))
        Jc = M.joint_positions(vc, sk)
        ha, hc_ = J[sk["bones"]["head"]["head"]], Jc[sk["bones"]["head"]["head"]]
        ta, tc = J[sk["bones"]["head"]["tail"]], Jc[sk["bones"]["head"]["tail"]]
        k = np.linalg.norm(ta - ha) / np.linalg.norm(tc - hc_)
        al = ha + (vc - hc_) * k
        w = sstep(ha[2] - 0.06, ha[2] + 0.01, vv[:, 2]) * youth
        vv = vv + (al - vv) * w[:, None]
    return vv


def fit(build, co_cached, eyez_cached, head_w, youth=None, src=None):
    """Returns dict: co (new Body verts), full (all MH verts incl. helpers in the fitted frame), s, t, w (head blend weight).
    co_cached = cached Body verts (same order as MH 'body' verts); head_w = per-vertex Head+Jaw+Eye skin weight."""
    v, faces, groups, used = base_data()
    vv = clean_verts(src or build, youth)      # src: whose FACE to use (every build carries the hero face; only skull / neck fit differ)
    cu = vv[used]
    m = co_cached[:, 2] > eyez_cached + 0.07                # cranium: hair fit is preserved
    A, B = cu[m], co_cached[m]
    ca, cb = A.mean(0), B.mean(0)
    s = float(np.sqrt(((B - cb) ** 2).sum() / ((A - ca) ** 2).sum()))
    t = cb - s * ca
    t[0] = 0.0
    N = s * cu + t
    w = sstep(0.25, 0.9, head_w)
    co = co_cached + (N - co_cached) * w[:, None]
    return dict(co=co, full=s * vv + t, s=s, t=t, w=w, used=used, faces=faces, groups=groups)


def helper_eyes(fitd):
    out = {}
    for side, g in (("Left", "helper-l-eye"), ("Right", "helper-r-eye")):
        idx = sorted({i for f, gg in zip(fitd["faces"], fitd["groups"]) if gg == g for i in f})
        P = fitd["full"][idx]
        out[side] = ((P.max(0) + P.min(0)) / 2, (P.max(0) - P.min(0)) / 2)
    return out


def joints(fitd):
    sk = M.skeleton()
    J = M.joint_positions(fitd["full"], sk)
    return lambda bn, end="head": J[sk["bones"][bn][end]]


def true_jaw_weights():
    """Per body vertex: summed MakeHuman weight of 'jaw' and every bone below it (lower lip, chin, tongue).
    (Character art's rig maps oris05/06 = UPPER lip to Jaw, so the rig's Jaw group cannot drive the open-mouth key.)"""
    v, faces, groups, used = base_data()
    sk = M.skeleton()
    bones = sk["bones"]

    def under_jaw(b):
        while b:
            if b == "jaw":
                return True
            b = bones[b].get("parent")
        return False
    remap = -np.ones(len(v), int)
    remap[used] = np.arange(len(used))
    w = np.zeros(len(used))
    MW = M.weights()
    for b in bones:
        if under_jaw(b):
            for vi, ww in MW.get(b, []):
                if remap[vi] >= 0:
                    w[remap[vi]] += ww
    return np.clip(w, 0, 1)


def lower_face_compress(co, z0, chin_z, chin_target, neck_z, w_head):
    """Shorter lower face (baby schema): scale z about z0 (just under the eyes) so the chin lands on chin_target; the shift
    is held below the chin and fades out down the neck. Returns (new co, fn) where fn maps any point the same way."""
    k = (z0 - chin_target) / (z0 - chin_z)

    def dz(z):
        z = np.asarray(z, np.float64)
        d = np.where(z < z0, (1 - k) * (z0 - np.maximum(z, chin_z)), 0.0)
        return d * sstep(chin_z - 0.085, chin_z - 0.012, z)
    out = co.copy()
    out[:, 2] += dz(co[:, 2])

    def fn(P):
        P = np.array(P, np.float64)
        P[..., 2] += dz(P[..., 2])
        return P
    return out, fn, k
