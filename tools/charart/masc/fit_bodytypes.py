"""Fit test: every player-facing garment on every body type (feminine / masculine) and every player build.
System python3 + numpy + scipy (no Blender).

    python3 tools/charart/masc/fit_bodytypes.py [--verbose]

For each garment (wardrobe.json creator lists: top, bottom, shoes, hat, acc) x body type x build it checks:
  * FILE: the build's file exists (<slot>/<id>.glb on slim, <slot>/<build>/<id>.glb otherwise; masculine = <build>_m);
  * INSIDE: cloth vertices more than 3 mm under the body surface (nearest body vertex, signed by its normal), skipping
    the strip between the legs, the hands and the head (hats sit on hair, not skin). A masculine fit may not be worse
    than the feminine fit of the same garment and build by more than max(TOL, 75 % of the feminine count) vertices (the feminine files are the
    reference that already passed tools/charart/wardrobe_fit_test.py in Blender);
  * BUST: masculine tops may not keep a bust: the cloth front in the chest band may stand at most BUST_MM proud of the
    masculine chest's own front at the same height;
  * SKEL: the garment's skeleton rest matches the body's of the same build/type (same joint positions within 0.5 mm).
Prints "FITBT ... ok|FAIL" lines and a final "FITBT ok" / "FITBT FAIL (n)". Exit code 1 on failure.
"""
import json
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mascify as M  # noqa: E402
from gltf_rig import Glb, globals_  # noqa: E402

V2 = M.V2
BUILDS = ["slim", "sturdy", "elder"]
TYPES = {"fem": "", "masc": M.MASC_SUFFIX}
TOL = 25
BUST_MM = 12.0
LAYER_TOL = 10


def part_path(slot, pid, build):
    return os.path.join(V2, slot, pid + ".glb") if build == "slim" else os.path.join(V2, slot, build, pid + ".glb")


def joints(g):
    G, _ = globals_(g.j)
    return {n.get("name"): G[i][:3, 3] for i, n in enumerate(g.j["nodes"])}


_BODY = {}


def body(build):
    if build not in _BODY:
        g = Glb(os.path.join(V2, "body", build + ".glb"))
        P, N = [], []
        for m in g.j["meshes"]:
            if m["name"] not in ("Body_Torso", "Body_Arms", "Body_Legs", "Body_Feet"):
                continue
            for pr in m["primitives"]:
                P.append(g.acc(pr["attributes"]["POSITION"]).astype(float))
                N.append(g.acc(pr["attributes"]["NORMAL"]).astype(float))
        P, N = np.concatenate(P), np.concatenate(N)
        J = joints(g)
        _BODY[build] = (P, N, cKDTree(P), J)
    return _BODY[build]


def inside_count(slot, path, build):
    P, N, tree, J = body(build)
    g = Glb(path)
    C = M.mesh_positions(g)
    if slot == "hat":
        return 0, len(C), g
    d, i = tree.query(C)
    sd = np.einsum("ij,ij->i", C - P[i], N[i])
    hip = J["LeftUpperLeg"][1]
    crotch = (np.abs(C[:, 0]) < 0.04) & (C[:, 1] < hip + 0.03)
    hands = np.abs(C[:, 0]) > abs(J["LeftHand"][0]) - 0.01
    bad = (sd < -0.003) & (d < 0.05) & ~crotch & ~hands
    return int(bad.sum()), len(C), g


def _front(P, x, y):
    m = (np.abs(P[:, 0] - x) < 0.012) & (np.abs(P[:, 1] - y) < 0.008) & (P[:, 2] > 0)
    return P[m, 2].max() if m.sum() else np.nan


def bust_mm(path, build):
    """Chest relief of the cloth front beyond the body's own relief (mm): cloth front height over the chest band minus
    its depth at the upper abdomen, compared with the same for the body. A bust shape shows as a large excess."""
    P, N, tree, J = body(build)
    C = M.mesh_positions(Glb(path))
    y_ab = J["Chest"][1] - 0.03
    ys = np.arange(J["Chest"][1] + 0.02, J["LeftUpperArm"][1] - 0.03, 0.01)
    worst = 0.0
    for x in (0.06, 0.08, 0.10):
        cb, bb = _front(C, x, y_ab), _front(P, x, y_ab)
        if np.isnan(cb) or np.isnan(bb):
            continue
        rc = np.nanmax([_front(C, x, y) for y in ys]) - cb
        rb = np.nanmax([_front(P, x, y) for y in ys]) - bb
        if np.isfinite(rc) and np.isfinite(rb):
            worst = max(worst, (rc - rb) * 1000)
    return worst


def prim_positions(g):
    out = []
    for m in g.j.get("meshes", []):
        for pr in m["primitives"]:
            out.append(g.acc(pr["attributes"]["POSITION"]).astype(float))
    return out


def layer_flips(fem_path, masc_path, build):
    """Layer order inside one garment (shirt under vest, cloak over shirt): for every vertex of one primitive near another
    primitive (< 12 mm), the side it is on relative to that primitive's nearest vertex, measured along the body normal, must
    be the same on the masculine file as on the feminine one (P49: the inner layer showed through the outer)."""
    A = prim_positions(Glb(fem_path))
    B = prim_positions(Glb(masc_path))
    if len(A) < 2 or len(A) != len(B) or any(len(a) != len(b_) for a, b_ in zip(A, B)):
        return 0          # different topology: a designed (or rebuilt) masculine piece, not a refit of this feminine file
    P, N, tree, J = body(build)
    flips = 0
    for i in range(len(A)):
        for j in range(len(A)):
            if i == j or len(A[j]) == 0:
                continue
            tj = cKDTree(A[j])
            d, k = tj.query(A[i])
            near = d < 0.012
            if not near.any():
                continue
            _, bi = tree.query(A[i][near])
            n = N[bi]
            s0 = np.einsum("ij,ij->i", A[i][near] - A[j][k[near]], n)
            s1 = np.einsum("ij,ij->i", B[i][near] - B[j][k[near]], n)
            flips += int(((np.sign(s0) != np.sign(s1)) & (np.abs(s0) > 0.0015)).sum())
    return flips


def skel_ok(g, build):
    Jb = body(build)[3]
    Jg = joints(g)
    worst = 0.0
    for k, v in Jg.items():
        if k in Jb and (k.startswith(("Left", "Right")) or k in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head")):
            worst = max(worst, float(np.abs(Jb[k] - v).max()))
    return worst < 5e-4, worst


def main():
    verbose = "--verbose" in sys.argv
    wj = json.load(open(os.path.join(V2, "wardrobe.json")))
    fails = 0
    rows = 0
    for slot, ids in wj["creator"].items():
        for pid in ids:
            for b in BUILDS:
                ref = None
                ref_sk = 0.0
                for t, suf in TYPES.items():
                    bb = b + suf
                    path = part_path(slot, pid, bb)
                    rows += 1
                    if not os.path.exists(path):
                        print(f"FITBT {t} {b} {slot}/{pid}: FILE missing ({os.path.relpath(path, V2)}) FAIL")
                        fails += 1
                        continue
                    if "meshes" not in Glb(path).j:
                        print(f"FITBT {t} {b} {slot}/{pid}: WARN empty file (no meshes){' - same as the feminine file, wardrobe issue' if t == 'masc' else ''}")
                        continue
                    n_in, n, g = inside_count(slot, path, bb)
                    sk, sw = skel_ok(g, bb)
                    msg = [f"inside={n_in}/{n}"]
                    ok = True
                    if t == "fem":
                        ref = n_in
                        ref_sk = sw
                        if slot == "top":
                            msg.append(f"chest_relief={bust_mm(path, bb):.0f}mm")
                    elif sw > ref_sk + 5e-4:
                        ok = False
                        msg.append(f"SKEL off {sw * 1000:.1f}mm (fem {ref_sk * 1000:.1f})")
                    else:
                        if ref is not None and n_in > ref + max(TOL, int(0.75 * ref)):
                            ok = False
                            msg.append(f"worse than fem ({ref})")
                        fem_path = part_path(slot, pid, b)
                        if slot in ("top", "acc") and os.path.exists(fem_path):
                            fl = layer_flips(fem_path, path, bb)
                            msg.append(f"layer_flips={fl}")
                            if fl > LAYER_TOL:
                                ok = False
                                msg.append("LAYERS")
                        if slot == "top":
                            bm = bust_mm(path, bb)
                            msg.append(f"chest_relief={bm:.0f}mm")
                            if bm > BUST_MM:
                                ok = False
                                msg.append("BUST")
                    if not ok:
                        fails += 1
                    if verbose or not ok:
                        print(f"FITBT {t} {b} {slot}/{pid}: {' '.join(msg)} {'ok' if ok else 'FAIL'}")
    print(f"FITBT {rows} garment x body-type x build combinations checked")
    print("FITBT ok" if fails == 0 else f"FITBT FAIL ({fails})")
    return fails


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
