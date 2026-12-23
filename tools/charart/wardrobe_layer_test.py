"""Layer poke-through test (owner P49): no inner cloth may show through an outer layer.

For every build x top (the top's own layers, inside out: Shirt/Under < Top/Bottom < Apron) and every build x top x outer accessory
(scarf, satchel; reported as LAYERINFO, not gated) it takes each inner-layer vertex, casts a ray from the nearest body point out through it, and finds the
first hit on the outer layer within 6 cm. The vertex pokes through when it lies at or beyond that hit (minus a margin).
Exported GLBs are tested (what the game loads), at rest pose (the creator view).

Run:  python tools/charart/wardrobe_layer_test.py [build ...] [--margin=0.0015]
      -> "LAYER <build> <inner> under <outer>: pokes=N/M (worst x mm)" and "LAYER ok" / "LAYER FAIL (n)".
Pre-check: tools/charart/wardrobe.py runs it for the builds it just built (see wardrobe.py __main__).
"""
import sys
import os
import glob
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import cc
import fit2

V2 = f"{cc.ROOT}/assets/custom/characters/v2"
BUILDS = ("slim", "sturdy", "soft", "elder", "child", "slim_m", "sturdy_m", "elder_m")
OUTER_ACC = ("scarf", "satchel")
RAY = 0.06
RANK = {"Under": 0, "Shirt": 0, "Top": 1, "Bottom": 1, "Apron": 2, "Mantle": 2}     # wardrobe.py LAYER_RANK


def glb_meshes(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    dg = bpy.context.evaluated_depsgraph_get()
    out = {}
    for o in new:
        if o.type == "MESH" and not o.name.startswith("Icosphere"):   # bpy startup scene leftover, not in the file
            me = o.evaluated_get(dg).to_mesh()
            mw = o.matrix_world
            co = np.array([mw @ v.co for v in me.vertices], np.float64)
            tris = []
            for p in me.polygons:
                vs = list(p.vertices)
                for i in range(1, len(vs) - 1):
                    tris.append((vs[0], vs[i], vs[i + 1]))
            out[o.name.split(".")[0]] = (co, tris)
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    return out


def bvh(co, tris):
    return BVHTree.FromPolygons([Vector(c) for c in co], tris)


def poke(body_tree, inner_co, outer_tree, margin):
    """Returns (pokes, tested, worst_m) for inner vertices under the outer layer."""
    n_t = 0
    bad = []
    for p in inner_co[::2]:
        pv = Vector(p)
        q, nb, _i, dist = body_tree.find_nearest(pv)
        if q is None:
            continue
        d = pv - q
        if d.length < 1e-5:
            d = nb.copy()
        dl = d.length
        dirv = d.normalized()
        hit = outer_tree.ray_cast(q + dirv * 0.0005, dirv, RAY)
        if hit[0] is None:
            continue
        t_out = (hit[0] - q).length
        if t_out > dl + 0.03:            # the outer layer is far away here (a flared hem): not a covering layer
            continue
        n_t += 1
        if dl > t_out - margin:
            bad.append(dl - t_out + margin)
    return len(bad), n_t, (max(bad) if bad else 0.0)


def run(builds, margin=0.0015, quiet=False):
    fails = 0
    rows = []
    for b in builds:
        if not os.path.exists(f"{cc.ROOT}/tools/charart/cache/v2_body_{b}.blend"):
            continue
        arm, body = fit2.open_body(b)
        dg = bpy.context.evaluated_depsgraph_get()
        me = body.evaluated_get(dg).to_mesh()
        bco = np.array([body.matrix_world @ v.co for v in me.vertices])
        btris = []
        for p in me.polygons:
            vs = list(p.vertices)
            for i in range(1, len(vs) - 1):
                btris.append((vs[0], vs[i], vs[i + 1]))
        body_tree = bvh(bco, btris)
        sub = "" if b == "slim" else f"/{b}"
        accs = {}
        for a in OUTER_ACC:
            pth = f"{V2}/acc{sub}/{a}.glb"
            if os.path.exists(pth):
                m = glb_meshes(pth)
                accs[a] = [bvh(*v) for v in m.values()]
        for pth in sorted(glob.glob(f"{V2}/top{sub}/*.glb")):
            tid = os.path.basename(pth)[:-4]
            parts = glb_meshes(pth)
            pairs = []
            for inm, iv in parts.items():
                for onm, ov in parts.items():
                    if inm in RANK and onm in RANK and RANK[inm] < RANK[onm]:
                        pairs.append((f"{tid}.{inm}", f"{tid}.{onm}", iv[0], [bvh(*ov)]))
            # the whole top under each outer accessory
            all_co = np.concatenate([v[0] for v in parts.values()])
            for a, trees in accs.items():
                pairs.append((tid, "acc:" + a, all_co, trees))
            for iname, oname, ico, trees in pairs:
                pk, nt, worst = 0, 0, 0.0
                for tr in trees:
                    a_, b_, w_ = poke(body_tree, ico, tr, margin)
                    pk, nt, worst = pk + a_, nt + b_, max(worst, w_)
                # a few grazing samples at seams are invisible; more than 1 % of the covered samples (min 4) is a visible patch
                ok = pk <= max(4, int(0.01 * nt))
                if oname.startswith("acc:"):
                    # accessory straps/tails also cross the top where they hang free; reported, gated by the sweep sheet
                    if not quiet:
                        print(f"LAYERINFO {b} {iname} under {oname}: pokes={pk}/{nt} (worst {worst * 1000:.1f} mm)")
                    continue
                fails += 0 if ok else 1
                rows.append((b, iname, oname, pk, nt, worst, ok))
                if not quiet or not ok:
                    print(f"LAYER {b} {iname} under {oname}: pokes={pk}/{nt} (worst {worst * 1000:.1f} mm) {'ok' if ok else 'FAIL'}")
    print("LAYER ok" if fails == 0 else f"LAYER FAIL ({fails})")
    return fails, rows


if __name__ == "__main__":
    margin = 0.0015
    bl = []
    for a in sys.argv[1:]:
        if a.startswith("--margin="):
            margin = float(a.split("=", 1)[1])
        elif a in BUILDS:
            bl.append(a)
    f, _ = run(bl or list(BUILDS), margin, quiet="--quiet" in sys.argv)
    sys.exit(1 if f else 0)
