"""Rest-pose fit test for every rebuilt garment on every build (producer request, owner P2).
For each cache/w3_<build>_<id>.blend it flags:
  * INSIDE: garment vertices below the body surface (signed distance < -3 mm; 1-3 mm is inside the 4-5 mm cloth thickness and under the body mask), which would show as skin poking through;
  * WAIST: a collapsed waist ring = the garment's smallest radius around the spine at the natural waist is less than
    90 % of the body's own radius there (a pinched / knotted waist), for garments that cross the waist.
Run:  python tools/charart/wardrobe_fit_test.py [build ...]     ->  lines "FIT <build> <id> ..." and "FIT ok" / "FIT FAIL (n)".
"""
import sys
import os
import glob
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import cc
import fit2
import wardrobe as W

fails = 0
builds = [a for a in sys.argv[1:] if a in W.BUILDS] or list(W.BUILDS)
for b in builds:
    cx = W.Ctx(b)
    wz = cx.waist_z
    body_ring = cx.ring(wz, 0.0, 72)
    body_min = float(body_ring[body_ring > 0.02].min())
    for path in sorted(glob.glob(f"{cc.ROOT}/tools/charart/cache/w3_{b}_*.blend")):
        pid = os.path.basename(path)[len(f"w3_{b}_"):-6]
        if pid.startswith("m_") and f"{b}_m" in W.BUILDS:
            continue                       # w3_slim_* also globs the masculine build's w3_slim_m_* files
        with bpy.data.libraries.load(path) as (src, dst):
            dst.objects = [o for o in src.objects if o in ("Top", "Bottom", "Apron", "Hat")]
        inside = 0
        worst = 0.0
        ring_min = None
        n = 0
        for o in dst.objects:
            if o is None or o.type != "MESH":
                continue
            co = cc.vcoords(o)
            n += len(co)
            if o.name.startswith("Hat"):
                continue
            d = cx.sdf(co)
            # the strip between the legs is excluded: there the left and right cloth layers face each other and the
            # distance field of one thigh reads the other thigh's cloth as "inside"
            bad = (d < -0.003) & ((np.abs(co[:, 0]) > 0.04 * cx.k) | (co[:, 2] > float(cx.L["hip"][2]) + 0.03 * cx.k))
            inside += int(bad.sum())
            if bad.any():
                worst = max(worst, float(-d[bad].min()))
            m = (np.abs(co[:, 2] - wz) < 0.015 * cx.k) & (np.abs(co[:, 0]) < cx.sx)
            if m.sum() > 20:
                r = np.hypot(co[m, 0], co[m, 1] - cx.cy)
                ring_min = float(r.min()) if ring_min is None else min(ring_min, float(r.min()))
        waist = "" if ring_min is None else f" waist_ring_min={ring_min * 100:.1f}cm (body {body_min * 100:.1f}cm)"
        bad_waist = ring_min is not None and ring_min < body_min * 0.9
        ok = inside == 0 and not bad_waist
        if not ok:
            fails += 1
        print(f"FIT {b} {pid}: verts={n} inside_body={inside} (worst {worst * 1000:.1f} mm){waist} {'ok' if ok else 'FAIL'}")
print("FIT ok" if fails == 0 else f"FIT FAIL ({fails})")
cc.finish()
