"""Creator combination sweep (owner P34): every top x bottom (x accessory) on a build, in idle / walk / run / swing.
python tools/charart/wardrobe_sweep.py <build> [--acc] [--out report.json]

Per combination and pose it counts (subsampled, rest-relative so only motion-caused or layer-caused problems count):
  skin    visible body verts (after both garments' body masks) that the cloth covered at rest and no longer covers;
  under   bottom-garment verts that the top covered at rest and that come out through it (waistband / thigh through a hem);
  buried  (with --acc) accessory verts that sink under the top's surface (straps / bag inside a sweater).
Reads cache/w3_<build>_<id>.blend (rebuilt garments) and acc GLBs. Prints a ranked table; --out writes JSON."""
import sys
import os
import json
import glob
import time
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import cc
import wardrobe_check as WC

POSES = dict(WC.POSES)
POSES["walk"] = [(b, a, d * 0.55) for b, a, d in WC.POSES["run"]]
ORDER = ["idle", "walk", "run", "swing"]
ROOT = cc.ROOT
V2 = cc.OUT + "/v2"


def load_parts(build, pid):
    path = f"{ROOT}/tools/charart/cache/w3_{build}_{pid}.blend"
    if not os.path.exists(path):
        return []
    with bpy.data.libraries.load(path) as (src, dst):
        dst.objects = [o for o in src.objects if o not in ("Rig", "Body", "Brows", "EyeLeft", "EyeRight", "Liner")]
    out = []
    for o in dst.objects:
        if o is None or o.type != "MESH":
            continue
        bpy.context.scene.collection.objects.link(o)
        out.append(o)
    return out


def load_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    for o in new:
        if o.type == "ARMATURE":
            for m in meshes:
                m.parent = None
            bpy.data.objects.remove(o, do_unlink=True)
    return meshes


def bind(obs, arm):
    for o in obs:
        mw = o.matrix_world.copy()
        o.parent = arm
        o.matrix_world = mw
        arms = [m for m in o.modifiers if m.type == "ARMATURE"]
        for m in arms[1:]:
            o.modifiers.remove(m)
        if not arms:
            m = o.modifiers.new("Armature", "ARMATURE")
        else:
            m = arms[0]
        m.object = arm


def bvh_of(obs):
    vs, fs, off = [], [], 0
    for o in obs:
        co, _, polys = WC.evaluated(o)
        vs.append(co)
        fs += [tuple(i + off for i in p) for p in polys]
        off += len(co)
    if not vs:
        return None
    allv = np.concatenate(vs)
    return BVHTree.FromPolygons([Vector(v) for v in allv], fs)


def coverage(pts, nrm, bvh, reach):
    hit = np.zeros(len(pts), bool)
    if bvh is None:
        return hit
    for i in range(len(pts)):
        if bvh.ray_cast(Vector(pts[i]) + Vector(nrm[i]) * 0.0005, Vector(nrm[i]), reach)[0] is not None:
            hit[i] = True
    return hit


def main():
    args = sys.argv[1:]
    build = args[0]
    with_acc = "--acc" in args
    out = args[args.index("--out") + 1] if "--out" in args else None
    idx = json.load(open(f"{V2}/wardrobe.json"))
    creator = idx["creator"]
    bpy.ops.wm.open_mainfile(filepath=f"{ROOT}/tools/charart/cache/v2_body_{build}.blend")
    cc._MAT_CACHE.clear()
    arm = bpy.data.objects["Rig"]
    body = bpy.data.objects["Body"]
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o.name != "Body":
            bpy.data.objects.remove(o, do_unlink=True)
    base_mesh = body.data.copy()
    parts = {}
    for slot in ("top", "bottom"):
        for pid in creator[slot]:
            obs = load_parts(build, pid)
            if obs:
                bind(obs, arm)
                parts[(slot, pid)] = obs
    accs = {}
    if with_acc:
        for pid in ("satchel", "scarf"):
            sub = "" if build == "slim" else build + "/"
            p = f"{V2}/acc/{sub}{pid}.glb"
            if os.path.exists(p):
                obs = load_glb(p)
                bind(obs, arm)
                accs[pid] = obs
    for obs in list(parts.values()) + list(accs.values()):
        for o in obs:
            o.hide_set(True)
            o.hide_render = True
    rows = []
    t0 = time.time()
    tops = [p for (s, p) in parts if s == "top"]
    bottoms = [p for (s, p) in parts if s == "bottom"]
    meta = {}
    for f in glob.glob(f"{ROOT}/tools/charart/cache/meta3/{build}_*.json"):
        m = json.load(open(f))
        meta[(m["slot"], m["id"])] = m
    for top in tops:
        one_piece = "bottom" in meta.get(("top", top), {}).get("replaces", [])
        for bot in ([None] if one_piece else bottoms):
            zones = []
            for key in [("top", top)] + ([("bottom", bot)] if bot else []):
                for zone in meta.get(key, {}).get("mask", []):
                    zones.append([[p[0], -p[2], p[1], p[3]] for p in zone])
            body.data = base_mesh.copy()
            WC.apply_mask(body, zones)
            if bot:
                bo = parts[("bottom", bot)][0]
                if "src_mesh" not in bo:
                    bo["src_mesh"] = bo.data.name
                bo.data = bpy.data.meshes[bo["src_mesh"]].copy()
                cov = [[[p[0], -p[2], p[1], p[3]] for p in zone] for zone in meta.get(("top", top), {}).get("cover", [])]
                if cov:
                    WC.apply_mask(bo, cov)
            garments = parts[("top", top)] + (parts[("bottom", bot)] if bot else [])
            cc.rest_pose(arm)
            bco, bnn, _ = WC.evaluated(body)
            used = np.zeros(len(bco), bool)
            for p in body.data.polygons:
                used[list(p.vertices)] = True
            sk_idx = np.nonzero(used)[0][::3]
            gb = bvh_of(garments)
            sk_rest = coverage(bco[sk_idx], bnn[sk_idx], gb, 0.06)
            sk_idx = sk_idx[sk_rest]
            un_idx = None
            if bot:
                tb = bvh_of(parts[("top", top)])
                uco, unn, _ = WC.evaluated(parts[("bottom", bot)][0])
                cand = np.arange(len(uco))[::2]
                used_u = np.zeros(len(uco), bool)
                for p in parts[("bottom", bot)][0].data.polygons:
                    used_u[list(p.vertices)] = True
                cand = cand[used_u[cand]]
                un_rest = coverage(uco[cand], unn[cand], tb, 0.05)
                un_idx = cand[un_rest]
            acc_idx = {}
            if accs:
                tb = bvh_of(parts[("top", top)])
                for a, aobs in accs.items():
                    aco, ann, _ = WC.evaluated(aobs[0])
                    cand = np.arange(len(aco))[::2]
                    acc_idx[a] = (cand, None)
            for pose in ORDER:
                WC.set_pose(arm, POSES[pose])
                _BODY_BVH.clear()                      # the body moved: nearest-point queries need this pose's body
                bco, bnn, _ = WC.evaluated(body)
                gb = bvh_of(garments)
                skin = int((~coverage(bco[sk_idx], bnn[sk_idx], gb, 0.12)).sum()) if len(sk_idx) else 0
                under = 0
                if bot and len(un_idx):
                    tb = bvh_of(parts[("top", top)])
                    uco, unn, _ = WC.evaluated(parts[("bottom", bot)][0])
                    under = int((~coverage(uco[un_idx], unn[un_idx], tb, 0.10)).sum())
                row = dict(build=build, top=top, bottom=bot or "-", pose=pose, skin=skin, under=under)
                if accs:
                    tb = bvh_of(parts[("top", top)])
                    for a, (cand, _) in acc_idx.items():
                        aco, ann, _ = WC.evaluated(accs[a][0])
                        # buried: the top surface lies OUTSIDE the accessory point along the body normal
                        b = 0
                        for i in cand:
                            p = Vector(aco[i])
                            loc, n_, fi, d = body_nearest(p)
                            if loc is None:
                                continue
                            out_dir = (p - loc)
                            if out_dir.length < 1e-6:
                                continue
                            out_dir.normalize()
                            if tb.ray_cast(p + out_dir * 0.0005, out_dir, 0.08)[0] is not None:
                                b += 1
                        row["buried_" + a] = b * 2
                rows.append(row)
            cc.rest_pose(arm)
            print(f"SWEEP {build} {top:12s} {str(bot):13s} " + " ".join(f"{r['pose']}:{r['skin']}/{r['under']}" for r in rows[-4:])
                  + (" acc " + " ".join(f"{k[7:]}={v}" for k, v in rows[-2].items() if k.startswith("buried_")) if accs else "")
                  + f"  ({time.time() - t0:.0f}s)", flush=True)
    rows.sort(key=lambda r: -(r["skin"] + r["under"] + sum(v for k, v in r.items() if k.startswith("buried_"))))
    print("WORST:")
    for r in rows[:15]:
        print("  ", r)
    if out:
        json.dump(rows, open(out, "w"), indent=0)
    cc.finish()


_BODY_BVH = {}


def body_nearest(p):
    bvh = _BODY_BVH.get("b")
    if bvh is None:
        body = bpy.data.objects["Body"]
        co, _, polys = WC.evaluated(body)
        bvh = BVHTree.FromPolygons([Vector(v) for v in co], polys)
        _BODY_BVH["b"] = bvh
    return bvh.find_nearest(p, 0.3)


if __name__ == "__main__":
    main()
