"""MakeHuman (CC0) base mesh loader: parse base.obj, apply macro targets, joints, weights.

All data from tools/charart/mh_cc0 (copied from github.com/makehumancommunity/makehuman, CC0 1.0).
Coordinates returned in Blender space, metres: (x, -z, y) * 0.1 of MakeHuman's (decimetre, Y-up) space.
"""
import os
import json
import numpy as np

MH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "mh_cc0")


def load_obj():
    verts, faces, groups = [], [], []
    g = ""
    with open(f"{MH}/base.obj") as f:
        for line in f:
            if line.startswith("v "):
                verts.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("g "):
                g = line.split()[1]
            elif line.startswith("f "):
                faces.append([int(t.split("/")[0]) - 1 for t in line.split()[1:]])
                groups.append(g)
    return np.array(verts, np.float64), faces, groups


def load_target(name):
    d = []
    with open(f"{MH}/targets/{name}.target") as f:
        for line in f:
            if line[0] in "#\n":
                continue
            p = line.split()
            d.append((int(p[0]), float(p[1]), float(p[2]), float(p[3])))
    if not d:
        return np.zeros(0, int), np.zeros((0, 3))
    a = np.array(d)
    return a[:, 0].astype(int), a[:, 1:]


def apply_targets(v, spec):
    """spec: {target_name: weight}"""
    v = v.copy()
    for name, w in spec.items():
        if w == 0 or not os.path.exists(f"{MH}/targets/{name}.target"):
            continue
        idx, d = load_target(name)
        v[idx] += d * w
    return v


def macro(gender=0.5, age="young", muscle="averagemuscle", weight="averageweight", race=(1 / 3, 1 / 3, 1 / 3),
          muscle_mix=None, weight_mix=None):
    """gender 0 = female, 1 = male. muscle_mix/weight_mix: {'minmuscle': a, 'averagemuscle': b, ...} blends."""
    spec = {}
    mm = muscle_mix or {muscle: 1.0}
    wm = weight_mix or {weight: 1.0}
    for g, gw in (("female", 1 - gender), ("male", gender)):
        if gw <= 0:
            continue
        for m, mw in mm.items():
            for w, ww in wm.items():
                k = f"universal-{g}-{age}-{m}-{w}"
                spec[k] = spec.get(k, 0) + gw * mw * ww
        for r, rw in zip(("caucasian", "african", "asian"), race):
            spec[f"{r}-{g}-{age}"] = spec.get(f"{r}-{g}-{age}", 0) + gw * rw
        if age != "baby":
            for m, mw in mm.items():
                for w, ww in wm.items():
                    k = f"{g}-{age}-{m}-{w}-idealproportions"
                    spec[k] = spec.get(k, 0) + gw * mw * ww * 0.6
    return spec


def to_blender(v):
    return np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1) * 0.1


def skeleton():
    return json.load(open(f"{MH}/default.mhskel"))


def weights():
    return json.load(open(f"{MH}/default_weights.mhw"))["weights"]


def joint_positions(vb, skel):
    """vb: blender-space verts. returns {joint_name: xyz}"""
    out = {}
    for j, idx in skel["joints"].items():
        out[j] = vb[idx].mean(0)
    return out


def macro_ages(gender, ages, **kw):
    """ages: {'young': a, 'old': b, 'child': c} blend."""
    spec = {}
    for age, aw in ages.items():
        for k, v in macro(gender, age, **kw).items():
            spec[k] = spec.get(k, 0) + v * aw
    return spec
