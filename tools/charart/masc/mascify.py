"""Apply the masculine field (masc_field.py) to v2 character GLBs.  System python3 + numpy (no Blender).

    python3 tools/charart/masc/mascify.py body   [build ...]   # body/<b>_m.glb
    python3 tools/charart/masc/mascify.py kits   [build ...]   # kits/face/face_<b>_m.glb (+ neck seam), kits/eyes/eyes_<b>_m.glb
    python3 tools/charart/masc/mascify.py parts  [build ...]   # first-pass refit of every garment/hat/acc: <slot>/<b>_m/<id>.glb
    python3 tools/charart/masc/mascify.py meta   [build ...]   # cache/meta3/<b>_m_*.json (mask/cover planes mapped) for wardrobe_index.py
    python3 tools/charart/masc/mascify.py check  [build ...]   # head/eyes/hair binds unchanged, no NaN, joint deltas report
    python3 tools/charart/masc/mascify.py all    [build ...]   # body + kits + parts + meta + check (then run wardrobe_index.py)
    builds default: slim sturdy elder (player builds)

Everything is a pure geometric remap of the feminine file of the same build: same meshes, materials, UVs, colours,
skin weights, morph targets, node names; joints keep their rest rotations and get D(position); inverse bind matrices are
recomputed. A designed masculine garment (Wardrobe specialist) simply replaces <slot>/<b>_m/<id>.glb; the refit is never
written over a file marked designed (see body_types.json "designed").
"""
import json
import os
import sys
import glob

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gltf_rig import Glb, globals_  # noqa: E402
from masc_field import Field, MASC_SUFFIX  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
V2 = os.path.join(ROOT, "assets", "custom", "characters", "v2")
PLAYER = ["slim", "sturdy", "elder"]
PART_SLOTS = ["top", "bottom", "shoes", "hat", "acc"]
BODY_TYPES = os.path.join(V2, "body_types.json")
# the centre chain and the head keep their exact rest: face kit, hair kit and hats bind to these unchanged
KEEP_JOINTS = {"Rig", "Root", "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "Jaw", "LeftEye", "RightEye"}


def mesh_positions(g, names=None):
    out = []
    for m in g.j["meshes"]:
        if names and m["name"] not in names:
            continue
        for pr in m["primitives"]:
            out.append(g.acc(pr["attributes"]["POSITION"]).astype(float))
    return np.concatenate(out) if out else np.zeros((0, 3))


_FIELDS = {}


def field_for(build):
    if build not in _FIELDS and os.environ.get("MASC_PINNED") and os.path.exists(os.path.join(HERE, f"field_{build}.npz")):
        _FIELDS[build] = Field.load(os.path.join(HERE, f"field_{build}.npz"))
    if build not in _FIELDS:
        g = Glb(os.path.join(V2, "body", build + ".glb"))
        G, _ = globals_(g.j)
        joints = {n.get("name", str(i)): G[i][:3, 3].copy() for i, n in enumerate(g.j["nodes"])}
        torso = mesh_positions(g, {"Body_Torso"})
        head = mesh_positions(g, {"Body_Head", "Body_Torso"})
        tn = []
        for m in g.j["meshes"]:
            if m["name"] == "Body_Torso":
                for pr in m["primitives"]:
                    tn.append(g.acc(pr["attributes"]["NORMAL"]).astype(float))
        _FIELDS[build] = Field(build, joints, torso, head, np.concatenate(tn))
        _FIELDS[build].save(os.path.join(HERE, f"field_{build}.npz"))      # pinned field, also read by masc_blend.py (bpy)
    return _FIELDS[build]


def _mat_of(n):
    if "matrix" in n:
        return np.array(n["matrix"], float).reshape(4, 4).T
    from gltf_rig import local_mat
    return local_mat(n)


def _quat(R):
    """rotation matrix -> glTF quaternion [x,y,z,w]"""
    m = R
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t + 1.0) * 2
        w, x, y, z = 0.25 * s, (m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s
    elif m[0, 0] > m[1, 1] and m[0, 0] > m[2, 2]:
        s = np.sqrt(1.0 + m[0, 0] - m[1, 1] - m[2, 2]) * 2
        w, x, y, z = (m[2, 1] - m[1, 2]) / s, 0.25 * s, (m[0, 1] + m[1, 0]) / s, (m[0, 2] + m[2, 0]) / s
    elif m[1, 1] > m[2, 2]:
        s = np.sqrt(1.0 + m[1, 1] - m[0, 0] - m[2, 2]) * 2
        w, x, y, z = (m[0, 2] - m[2, 0]) / s, (m[0, 1] + m[1, 0]) / s, 0.25 * s, (m[1, 2] + m[2, 1]) / s
    else:
        s = np.sqrt(1.0 + m[2, 2] - m[0, 0] - m[1, 1]) * 2
        w, x, y, z = (m[1, 0] - m[0, 1]) / s, (m[0, 2] + m[2, 0]) / s, (m[1, 2] + m[2, 1]) / s, 0.25 * s
    q = np.array([x, y, z, w])
    return (q / np.linalg.norm(q)).tolist()


def _weld(P, tol=1e-5):
    key = np.round(P / tol).astype(np.int64)
    _, wid = np.unique(key, axis=0, return_inverse=True)
    return wid.reshape(-1)


def chest_smooth(P, N, idx, F, iters=8, lam=0.5):
    """Laplacian-smooth the depth (z) of cloth in front of the chest where the bust used to shape it (weight F.wc),
    so drape folds sculpted around the bust do not survive as two soft mounds. Returns new P, N."""
    x, y = P[:, 0], P[:, 1]
    w = F._grid(F.wc, x, y) * F.p.get("smooth", 1.0)
    zc = np.interp(y, F.gy, F.zc)
    w *= np.clip((P[:, 2] - zc - 0.02) / 0.03, 0, 1)
    if w.max() < 1e-3 or idx is None:
        return P, N
    wid = _weld(P)
    nw = wid.max() + 1
    T = wid[idx.reshape(-1, 3)]
    E = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    E = np.concatenate([E, E[:, ::-1]])
    z = np.zeros(nw)
    cnt = np.zeros(nw)
    np.add.at(z, wid, P[:, 2])
    np.add.at(cnt, wid, 1)
    z /= np.maximum(cnt, 1)
    ww = np.zeros(nw)
    np.maximum.at(ww, wid, w)
    deg = np.bincount(E[:, 0], minlength=nw).astype(float)
    for _ in range(iters):
        acc = np.zeros(nw)
        np.add.at(acc, E[:, 0], z[E[:, 1]])
        avg = np.where(deg > 0, acc / np.maximum(deg, 1), z)
        z = z + lam * ww * (avg - z)
    P2 = P.copy()
    # never into the masculine chest: keep >= 5 mm over its front (or the vertex's own depth, if it was already closer)
    zfront = F._grid(F.zb, x, y) - F._grid(F.bulge, x, y) + 0.005
    floor = np.where(w > 0, np.minimum(P[:, 2], zfront), -9)
    P2[:, 2] = np.maximum(z[wid], floor)
    # normals of the smoothed area from the new geometry (area weighted, welded), blended in by the weight
    a, b_, c = P2[idx.reshape(-1, 3)[:, 0]], P2[idx.reshape(-1, 3)[:, 1]], P2[idx.reshape(-1, 3)[:, 2]]
    fn = np.cross(b_ - a, c - a)
    vn = np.zeros((nw, 3))
    for k in range(3):
        np.add.at(vn, T[:, k], fn)
    vn /= np.linalg.norm(vn, axis=1, keepdims=True) + 1e-12
    vn = vn[wid]
    if N is not None:
        flip = np.sign(np.einsum("ij,ij->i", vn, N))
        vn *= np.where(flip == 0, 1, flip)[:, None]
        t = np.clip(ww[wid] * 1.5, 0, 1)[:, None]
        N2 = N * (1 - t) + vn * t
        N2 /= np.linalg.norm(N2, axis=1, keepdims=True) + 1e-12
    else:
        N2 = None
    return P2, N2


def smooth_displacement(W, Wn, idx, iters=30, lam=0.6):
    """Low-pass the field's displacement over the cloth surface (welded topology): the garment keeps its own folds and
    detail, but the field's local bumps (pectoral plate, shoulder-cap and arm fullness) no longer print through loose
    cloth as muscle bulges (AD round 77)."""
    wid = _weld(W)
    nw = wid.max() + 1
    T = wid[idx.reshape(-1, 3)]
    E = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    E = np.concatenate([E, E[:, ::-1]])
    D = np.zeros((nw, 3))
    cnt = np.zeros(nw)
    np.add.at(D, wid, Wn - W)
    np.add.at(cnt, wid, 1)
    D /= np.maximum(cnt, 1)[:, None]
    deg = np.bincount(E[:, 0], minlength=nw).astype(float)
    for _ in range(iters):
        acc = np.zeros((nw, 3))
        np.add.at(acc, E[:, 0], D[E[:, 1]])
        avg = np.where(deg[:, None] > 0, acc / np.maximum(deg, 1)[:, None], D)
        D = D + lam * (avg - D)
    return W + D[wid]


_MBODY = {}


def masc_body(build):
    """(points, normals, cKDTree) of the masculine body, for the clearance floor after smoothing."""
    if build not in _MBODY:
        from scipy.spatial import cKDTree
        g = Glb(os.path.join(V2, "body", build + MASC_SUFFIX + ".glb"))
        P, N = [], []
        for m in g.j["meshes"]:
            if m["name"] in ("Body_Torso", "Body_Arms", "Body_Legs"):
                for pr in m["primitives"]:
                    P.append(g.acc(pr["attributes"]["POSITION"]).astype(float))
                    N.append(g.acc(pr["attributes"]["NORMAL"]).astype(float))
        P, N = np.concatenate(P), np.concatenate(N)
        _MBODY[build] = (P, N, cKDTree(P))
    return _MBODY[build]


def clearance_floor(W_fem, Wn, F, clear=0.004):
    """Cloth that sat >= `clear` outside the feminine body may not end up closer than `clear` to the masculine body."""
    P, N, tree = masc_body(F.b)
    d, i = tree.query(Wn)
    sd = np.einsum("ij,ij->i", Wn - P[i], N[i])
    push = (sd < clear) & (d < 0.06)
    if push.any():
        Wn = Wn.copy()
        Wn[push] += N[i[push]] * (clear - sd[push])[:, None]
    return Wn


class Blurred:
    """Spatially low-passed field for loose cloth (P49): the average displacement of F over a 3x3x3 lattice +-sigma around
    each point. A function of POSITION only, so every layer of a garment (shirt under vest, cloak over shirt) gets the same
    smooth displacement where they overlap: layers can never cross (mesh-based smoothing could)."""
    def __init__(self, F, sigma=0.025):
        F = F.draped() if hasattr(F, "draped") else F      # loose cloth drapes over the chest (AD r83)
        self.F, self.b, self.p = F, F.b, F.p
        g = np.array([-1.0, 0.0, 1.0]) * sigma
        self.off = np.array([[a, b, c] for a in g for b in g for c in g])
        w = np.exp(-0.5 * (np.linalg.norm(self.off, axis=1) / sigma) ** 2)
        self.w = w / w.sum()

    def __call__(self, P):
        P = np.asarray(P, float)
        one = P.ndim == 1
        P = np.atleast_2d(P)
        D = np.zeros_like(P)
        for o, w in zip(self.off, self.w):
            D += w * (self.F(P + o) - (P + o))
        out = P + D
        return out[0] if one else out

    def jacobian(self, P, eps=2e-4):
        J = np.empty((len(P), 3, 3))
        for k in range(3):
            d = np.zeros(3)
            d[k] = eps
            J[:, :, k] = (self(P + d) - self(P - d)) / (2 * eps)
        return J


def clearance_soft(Wn, b, c=0.004):
    """Monotone clearance against the masculine body (layer order kept): signed distance s -> s + push(s), push = 0 above 2c,
    (2c - s)/2 down to -c, tapering to 0 at -3c (deeper cloth was hidden on the feminine body too)."""
    P, N, tree = masc_body(b)
    d, i = tree.query(Wn)
    s = np.einsum("ij,ij->i", Wn - P[i], N[i])
    push = np.where(s >= 2 * c, 0.0, np.where(s >= -c, (2 * c - s) / 2, np.clip((s + 3 * c) / (2 * c), 0, 1) * 1.5 * c))
    push *= (d < 0.06)
    return Wn + N[i] * push[:, None]


def layer_guarded(g, G, mesh_nodes, F, gap=0.0015, near=0.012):
    """Loose-cloth positions for every primitive of a garment (blurred field + soft clearance), then a LAYER-ORDER GUARD
    (owner P49: the shirt showed through the vest): wherever a vertex of one primitive lies on the outer side of another
    primitive in the feminine file (measured along the body normal), it is kept on that side by at least
    min(its feminine gap, `gap`) in the masculine file. Returns {POSITION accessor: world positions}."""
    from scipy.spatial import cKDTree
    Fb = Blurred(F)
    prims = []
    seen = set()
    for mi in mesh_nodes:
        Mm = G[mi]
        for pr in g.j["meshes"][g.j["nodes"][mi]["mesh"]]["primitives"]:
            pa = pr["attributes"]["POSITION"]
            if pa in seen:
                continue
            seen.add(pa)
            W = g.acc(pa).astype(float) @ Mm[:3, :3].T + Mm[:3, 3]
            prims.append([pa, W, clearance_soft(Fb(W), F.b)])
    if len(prims) > 1:
        P, N, tree = masc_body(F.b)
        for _ in range(4):
            for a in range(len(prims)):
                for b_ in range(len(prims)):
                    if a == b_:
                        continue
                    Wa, Wna = prims[a][1], prims[a][2]
                    Wb, Wnb = prims[b_][1], prims[b_][2]
                    d, k = cKDTree(Wb).query(Wa)
                    m = np.nonzero(d < near)[0]
                    if len(m) == 0:
                        continue
                    _, bi = tree.query(Wna[m])
                    n = N[bi]
                    s0 = np.einsum("ij,ij->i", Wa[m] - Wb[k[m]], n)
                    s1 = np.einsum("ij,ij->i", Wna[m] - Wnb[k[m]], n)
                    # a outside b here: keep it outside; a inside b: keep it inside (trim bands wrap hems on both sides)
                    want = np.where(s0 > 0, np.minimum(s0, gap), np.maximum(s0, -gap))
                    fix = ((s0 > 0.0005) & (s1 < want)) | ((s0 < -0.0005) & (s1 > want))
                    if fix.any():
                        Wna[m[fix]] += n[fix] * (0.5 * (want[fix] - s1[fix]))[:, None]   # half each side (b gets the rest)
    return {pa: Wn for pa, W, Wn in prims}


def transform(src, dst, F, smooth=False):
    g = Glb(src)
    j = g.j
    G, parent = globals_(j)
    nodes = j["nodes"]
    mesh_nodes = [i for i, n in enumerate(nodes) if "mesh" in n]
    skinned = set()
    for sk in j.get("skins", []):
        skinned.update(sk["joints"])
    # every node that is a joint, or under the armature root, moves with the field; mesh nodes keep their transform
    rig_nodes = set(skinned)
    for i, n in enumerate(nodes):
        if n.get("name") == "Rig" or i in skinned:
            stack = [i]
            while stack:
                c = stack.pop()
                if "mesh" not in nodes[c]:
                    rig_nodes.add(c)
                stack.extend(nodes[c].get("children", []))
    Gn = {}
    for i in rig_nodes:
        if nodes[i].get("name") in KEEP_JOINTS:
            continue
        M = G[i].copy()
        M[:3, 3] = F(G[i][:3, 3])
        Gn[i] = M

    def gnew(i):
        return Gn[i] if i in Gn else G[i]
    for i in Gn:
        Lw = (np.linalg.inv(gnew(parent[i])) @ Gn[i]) if i in parent else Gn[i]
        n = nodes[i]
        R = Lw[:3, :3]
        sc = np.linalg.norm(R, axis=0)
        n.pop("matrix", None)
        n["translation"] = Lw[:3, 3].astype(float).tolist()
        n["rotation"] = _quat(R / sc)
        if np.abs(sc - 1).max() > 1e-4:
            n["scale"] = sc.tolist()
    # inverse bind matrices: IBM' = inv(G'_joint) @ (G_joint @ IBM)   (keeps the mesh bind transform)
    done_ibm = set()
    for sk in j.get("skins", []):
        ai = sk.get("inverseBindMatrices")
        if ai is None or ai in done_ibm:
            continue
        done_ibm.add(ai)
        ib = g.acc(ai).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
        out = np.empty_like(ib)
        for k, jn in enumerate(sk["joints"]):
            out[k] = np.linalg.inv(gnew(jn)) @ (G[jn] @ ib[k])
        g.write(ai, out.transpose(0, 2, 1).reshape(-1, 16))
    # vertices (mesh node transforms are identity in every v2 file; transform through them anyway)
    pre = layer_guarded(g, G, mesh_nodes, F) if smooth else {}
    done = set()
    for mi in mesh_nodes:
        Mm = G[mi]
        Mi = np.linalg.inv(Mm)
        mesh = j["meshes"][nodes[mi]["mesh"]]
        for pr in mesh["primitives"]:
            at = pr["attributes"]
            pa = at["POSITION"]
            if pa in done:
                continue
            done.add(pa)
            P = g.acc(pa).astype(float)
            W = P @ Mm[:3, :3].T + Mm[:3, 3]
            Fv = Blurred(F) if smooth else F            # loose cloth: the low-passed field (joints always use F itself)
            Wn = Fv(W)
            Jac = Fv.jacobian(W)
            N2 = None
            if "NORMAL" in at:
                N = g.acc(at["NORMAL"]).astype(float)
                Jit = np.linalg.inv(Jac).transpose(0, 2, 1)
                N2 = np.einsum("nij,nj->ni", Jit, N)
                N2 /= np.linalg.norm(N2, axis=1, keepdims=True) + 1e-12
            if pa in pre:
                Wn = pre[pa]
            g.write(pa, (Wn - Mm[:3, 3]) @ Mi[:3, :3].T)
            if N2 is not None and at["NORMAL"] not in done:
                done.add(at["NORMAL"])
                g.write(at["NORMAL"], N2)
            if "TANGENT" in at and at["TANGENT"] not in done:
                done.add(at["TANGENT"])
                Tg = g.acc(at["TANGENT"]).astype(float)
                T3 = np.einsum("nij,nj->ni", Jac, Tg[:, :3])
                T3 /= np.linalg.norm(T3, axis=1, keepdims=True) + 1e-12
                g.write(at["TANGENT"], np.concatenate([T3, Tg[:, 3:]], 1))
            for tg in pr.get("targets", []):
                for key in ("POSITION", "NORMAL"):
                    ai = tg.get(key)
                    if ai is None or ai in done:
                        continue
                    done.add(ai)
                    idx, d = read_target(g, ai, len(W))
                    if idx is None or len(idx) == 0:
                        continue
                    if key == "POSITION":
                        out = F(W[idx] + d) - Wn[idx]
                    else:
                        Jit = np.linalg.inv(Jac[idx]).transpose(0, 2, 1)
                        out = np.einsum("nij,nj->ni", Jit, d)
                    write_target(g, ai, idx, out, len(W))
    j.setdefault("asset", {}).setdefault("extras", {})["hearthvale_masc"] = {"from": os.path.relpath(src, V2), "field": F.b, "v": 1}
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    g.save(dst)
    g.path = dst          # a later g.save() must never write over the feminine source
    return g


def read_target(g, ai, n):
    """(vertex indices, deltas) of a morph-target accessor: dense, sparse, or all-zero (no bufferView)."""
    a = g.j["accessors"][ai]
    if "sparse" in a:
        sp = a["sparse"]
        idx = g.raw(sp["indices"]["bufferView"], sp["indices"].get("byteOffset", 0), sp["count"],
                    sp["indices"]["componentType"], 1).astype(np.int64)
        vals = g.raw(sp["values"]["bufferView"], sp["values"].get("byteOffset", 0), sp["count"], 5126, 3).reshape(-1, 3).astype(float)
        if "bufferView" in a:      # sparse on top of a dense base: fold into dense
            base = g.acc_dense(ai)
            base[idx] = vals
            nz = np.nonzero(np.abs(base).sum(1) > 0)[0]
            return nz, base[nz]
        return idx, vals
    if "bufferView" not in a:
        return None, None
    d = g.acc(ai).astype(float)
    nz = np.nonzero(np.abs(d).sum(1) > 0)[0]
    return nz, d[nz]


def write_target(g, ai, idx, vals, n):
    a = g.j["accessors"][ai]
    if "sparse" in a and "bufferView" not in a:
        sp = a["sparse"]
        g.write_raw(sp["values"]["bufferView"], sp["values"].get("byteOffset", 0), vals.astype("<f4"))
        a["min"] = vals.min(0).astype(float).tolist() if "min" in a else a.get("min")
        if "max" in a:
            a["max"] = vals.max(0).astype(float).tolist()
        return
    if "sparse" in a:
        raise ValueError("dense+sparse morph accessor not supported")
    d = np.zeros((a["count"], 3))
    d[idx] = vals
    g.write(ai, d)


def designed():
    if os.path.exists(BODY_TYPES):
        return set(json.load(open(BODY_TYPES)).get("designed", []))
    return set()


def do_body(builds):
    for b in builds:
        F = field_for(b)
        transform(os.path.join(V2, "body", b + ".glb"), os.path.join(V2, "body", b + MASC_SUFFIX + ".glb"), F)
        print("body", b + MASC_SUFFIX)


def do_kits(builds):
    for b in builds:
        F = field_for(b)
        # Face Artist (v0.2.2): the masculine face kit is now built natively (tools/charart/eyekit/build.py --build <b>_m --export:
        # masculine face, short lashes, matte lips, cranium pinned to the feminine kit). Never overwrite it with the refit feminine face.
        if os.path.exists(os.path.join(V2, "kits", "face", f"sockets_{b}{MASC_SUFFIX}.json")) and \
                str(json.load(open(os.path.join(V2, "kits", "face", f"sockets_{b}{MASC_SUFFIX}.json"))).get("face_src", "")).startswith("masc"):
            print("kits", b + MASC_SUFFIX, "skipped: native masculine face kit (eyekit/build.py)")
            continue
        for sub, stem in (("face", "face"), ("eyes", "eyes")):
            src = os.path.join(V2, "kits", sub, f"{stem}_{b}.glb")
            if os.path.exists(src):
                g = transform(src, os.path.join(V2, "kits", sub, f"{stem}_{b}{MASC_SUFFIX}.glb"), F)
                if stem == "face":
                    # re-run facecustom's neck seam on the masculine pair (the kit neck is re-laid on the masculine torso)
                    for m in g.j["meshes"]:
                        (m.get("extras") or {}).pop("facecustom_neck_seam", None)
                    g.save(os.path.join(V2, "kits", sub, f"{stem}_{b}{MASC_SUFFIX}.glb"))   # never g.save(): that is the SOURCE path
                    import subprocess
                    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "charart", "facestyle", "neck_seam.py"),
                                    "--build", b + MASC_SUFFIX], check=False)
        sock = os.path.join(V2, "kits", "face", f"sockets_{b}.json")
        if os.path.exists(sock):
            d = json.load(open(sock))
            d["masc_of"] = b
            json.dump(d, open(os.path.join(V2, "kits", "face", f"sockets_{b}{MASC_SUFFIX}.json"), "w"), indent=1)
        print("kits", b + MASC_SUFFIX)


def part_files(b):
    out = []
    for slot in PART_SLOTS:
        base = os.path.join(V2, slot) if b == "slim" else os.path.join(V2, slot, b)
        for f in sorted(glob.glob(os.path.join(base, "*.glb"))):
            out.append((slot, os.path.basename(f)[:-4], f))
    return out


def do_parts(builds, only=None):
    des = designed()
    n = 0
    for b in builds:
        F = field_for(b)
        mb = b + MASC_SUFFIX
        for slot, pid, f in part_files(b):
            if only and pid not in only:
                continue
            if f"{slot}/{pid}" in des:
                continue
            transform(f, os.path.join(V2, slot, mb, pid + ".glb"), F, smooth=slot in ("top", "acc"))
            n += 1
        print("parts", mb, "done")
    print("refit files:", n)


def map_plane(pl, F, C):
    """Plane [nx,ny,nz,d] (inside = n.p + d < 0) through the field: refit on mapped samples of the plane near the cloth C."""
    n = np.asarray(pl[:3], float)
    d = float(pl[3])
    if abs(abs(n[1]) - 1) < 1e-6:          # horizontal cuts: the field never moves heights near the body
        return [float(v) for v in pl]
    # samples on the plane: project the cloth vertices within 4 cm of it onto it
    dist = C @ n + d
    S = C[np.abs(dist) < 0.04]
    if len(S) < 12:
        return [float(v) for v in pl]
    S = S - np.outer(S @ n + d, n)
    Q = F(S)
    c = Q.mean(0)
    _, _, vt = np.linalg.svd(Q - c)
    n2 = vt[2] * np.sign(vt[2] @ n)
    return [float(n2[0]), float(n2[1]), float(n2[2]), float(-(n2 @ c))]


def do_meta(builds):
    """cache/meta3/<b>_m_<slot>_<id>.json for every refit file: the feminine meta with mask/cover planes mapped."""
    meta = os.path.join(ROOT, "tools", "charart", "cache", "meta3")
    n = 0
    for b in builds:
        F = field_for(b)
        mb = b + MASC_SUFFIX
        for path in sorted(glob.glob(os.path.join(meta, f"{b}_*.json"))):
            m = json.load(open(path))
            if m.get("build") != b:
                continue
            dst_glb = os.path.join(V2, m["slot"], mb, m["id"] + ".glb")
            if not os.path.exists(dst_glb):
                continue
            src_glb = os.path.join(V2, m["slot"], m["id"] + ".glb") if b == "slim" else os.path.join(V2, m["slot"], b, m["id"] + ".glb")
            C = mesh_positions(Glb(src_glb)) if os.path.exists(src_glb) else np.zeros((0, 3))
            m2 = dict(m)
            m2["build"] = mb
            m2["masc_of"] = b
            for k in ("mask", "cover"):
                if m.get(k):
                    m2[k] = [[map_plane(pl, F, C) for pl in zone] for zone in m[k]]
            json.dump(m2, open(os.path.join(meta, f"{mb}_{m['slot']}_{m['id']}.json"), "w"), indent=1)
            n += 1
    print("meta files:", n)


def do_check(builds):
    bad = 0
    for b in builds:
        F = field_for(b)
        mb = b + MASC_SUFFIX
        for path, keep in ((os.path.join(V2, "body", mb + ".glb"), ["Head", "LeftEye", "RightEye", "Jaw", "Hips", "Spine", "Chest", "UpperChest"]),):
            if not os.path.exists(path):
                print("CHECK missing", path)
                bad += 1
                continue
            g0 = Glb(os.path.join(V2, "body", b + ".glb"))
            g1 = Glb(path)
            G0, _ = globals_(g0.j)
            G1, _ = globals_(g1.j)
            n0 = {n["name"]: i for i, n in enumerate(g0.j["nodes"])}
            n1 = {n["name"]: i for i, n in enumerate(g1.j["nodes"])}
            for k in keep:
                d = np.abs(G0[n0[k]] - G1[n1[k]]).max()
                if d > 1e-5:
                    print(f"CHECK {mb} joint {k} moved {d * 1000:.2f} mm (head chain must not move)")
                    bad += 1
            for k in ("LeftUpperArm", "LeftHand", "LeftUpperLeg", "LeftFoot", "LeftToes", "Neck"):
                print(f"  {mb} {k}: {np.round((G1[n1[k]][:3, 3] - G0[n0[k]][:3, 3]) * 1000, 1).tolist()} mm")
            for mname in [m["name"] for m in g1.j["meshes"]]:
                P = mesh_positions(g1, {mname})
                if not np.isfinite(P).all():
                    print("CHECK NaN", mb, mname)
                    bad += 1
    print("MASC CHECK ok" if bad == 0 else f"MASC CHECK FAIL ({bad})")
    return bad


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    args = sys.argv[2:]
    builds = [a for a in args if a in ("slim", "sturdy", "elder", "soft")] or PLAYER
    only = [a[5:] for a in args if a.startswith("only=")]
    only = only[0].split(",") if only else None
    if cmd == "body":
        do_body(builds)
    elif cmd == "kits":
        do_kits(builds)
    elif cmd == "parts":
        do_parts(builds, only)
    elif cmd == "meta":
        do_meta(builds)
    elif cmd == "all":
        do_body(builds)
        do_kits(builds)
        do_parts(builds, only)
        do_meta(builds)
        sys.exit(1 if do_check(builds) else 0)
    elif cmd == "check":
        sys.exit(1 if do_check(builds) else 0)
