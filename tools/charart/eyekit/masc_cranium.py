"""SPEC v25 masculine face kit (Face Artist): keep the HAIR-KIT CRANIUM of kits/face/face_<b>_m.glb identical to the
feminine kit face_<b>.glb. Hair (and hats) on a masculine body use the base build's files, fitted to the feminine kit head
(hk_core.Head._load_kit_head), so the back and sides of the skull, behind the face, must not move. Both kits are built from the
same MakeHuman topology (same HeadKit vertex order), so the masculine head takes the feminine positions/normals there and fades
to its own shape across the temples / behind the jaw. Blend-shape deltas in that zone are scaled by (1 - w).
Run: python3 tools/charart/eyekit/masc_cranium.py [--build slim_m ...] [--check]   (build.py --export calls it for <b>_m)
"""
import argparse, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "facestyle"))
from glbio import GLB
KF = os.path.abspath(os.path.join(HERE, "..", "..", "..", "assets", "custom", "characters", "v2", "kits", "face"))


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def weights(P, ey, ez):
    """1 = feminine cranium (behind the face: back, top-back, sides behind the temples), 0 = the masculine face. glTF: +z = front."""
    back = sstep(ez - 0.055, ez - 0.085, P[:, 2])                  # behind the temples / ear line
    top = sstep(ey + 0.05, ey + 0.08, P[:, 1]) * sstep(ez - 0.0, ez - 0.03, P[:, 2])   # upper skull behind the hairline
    w = np.maximum(back, top)
    # skull only: stop above the jaw / neck (a blend there made a fold behind the jaw on the masculine neck, AD lineup r78)
    w *= sstep(ey - 0.075, ey - 0.035, P[:, 1])
    return w


def process(b, check=False):
    fm, ff = os.path.join(KF, f"face_{b}.glb"), os.path.join(KF, f"face_{b[:-2]}.glb")
    s = json.load(open(os.path.join(KF, f"sockets_{b[:-2]}.json")))
    eL = s["eye_centres"]["Left"]
    ey, ez = eL[2], -eL[1]
    gm, gf = GLB(fm), GLB(ff)
    pm, pf = gm.mesh("HeadKit")["primitives"][0], gf.mesh("HeadKit")["primitives"][0]
    Pm, Pf = gm.acc(pm["attributes"]["POSITION"]), gf.acc(pf["attributes"]["POSITION"])
    assert Pm.shape == Pf.shape, "HeadKit topology differs"
    w = weights(Pf, ey, ez)
    c = np.array([0, ey, ez - 0.08])
    dr = (np.linalg.norm(Pm - c, axis=1) - np.linalg.norm(Pf - c, axis=1)) * 1000
    sel = w > 0.98
    rep = {"build": b, "zone_verts": int(sel.sum()), "max_out_mm": round(float(dr[sel].max()), 2) if sel.any() else 0.0}
    if check:
        return rep
    Nm, Nf = gm.acc(pm["attributes"]["NORMAL"]), gf.acc(pf["attributes"]["NORMAL"])
    P2 = Pm * (1 - w[:, None]) + Pf * w[:, None]
    N2 = Nm * (1 - w[:, None]) + Nf * w[:, None]
    N2 /= np.linalg.norm(N2, axis=1, keepdims=True) + 1e-12
    gm.write(pm["attributes"]["POSITION"], P2.astype("<f4"))
    gm.write(pm["attributes"]["NORMAL"], N2.astype("<f4"))
    for tgt in pm.get("targets", []):
        acc = gm.j["accessors"][tgt["POSITION"]]
        sp = acc.get("sparse")
        if sp:
            idx = gm.raw(sp["indices"]["bufferView"], sp["indices"].get("byteOffset", 0), sp["count"], sp["indices"]["componentType"], 1).reshape(-1).astype(int)
            vals = gm.raw(sp["values"]["bufferView"], sp["values"].get("byteOffset", 0), sp["count"], 5126, 3).reshape(-1, 3)
            gm.write_raw(sp["values"]["bufferView"], sp["values"].get("byteOffset", 0), (vals * (1 - w[idx])[:, None]).astype("<f4"))
        elif "bufferView" in acc:
            d = gm.acc(tgt["POSITION"])
            gm.write(tgt["POSITION"], d * (1 - w[:, None]))
    gm.mesh("HeadKit").setdefault("extras", {})["face_artist_masc_cranium"] = 1
    gm.save()
    rep["after_max_out_mm"] = 0.0
    return rep


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", action="append")
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    for b in a.build or ["slim_m", "sturdy_m", "elder_m"]:
        print("[masc_cranium]", process(b, a.check))
