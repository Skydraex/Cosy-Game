"""Hearthvale facecustom: close the seam where the eye/face kit neck (HeadKit in kits/face/face_<build>.glb) meets the body
(Body_Torso in body/<build>.glb). Changes the KIT neck only; the body mesh is untouched because every garment is fitted to it.

What it does, per build, to the bottom band of the kit neck (from its lower edge up to 2.5 cm above the torso's neck opening):
  1. remaps the band's heights so the kit's lowest ring ends EXT below the torso opening at every angle (closes the front dip);
  2. lays the band onto the torso surface, OFFSET outside it (horizontal ray from the neck axis onto the torso triangles), fully at
     and below the opening, fading to the kit's own shape FADE above it -> the opening edge is covered, no see-through slit;
  3. feathers NORMAL, COLOR_0 (baked tone) and JOINTS/WEIGHTS to the torso's values with the same fade -> same shading and same
     skinning on both sides of the join (no tone step, the join cannot open in motion);
  4. scales blend-shape deltas of moved vertices by (1 - fade) so expressions never pull the band off the torso.
Idempotent: the HeadKit mesh gets extras.facecustom_neck_seam = VERSION and is skipped when already done.
Run:  python3 tools/charart/facestyle/neck_seam.py [--build slim ...] [--check]     (default: every face_<build>.glb present)
Called by tools/charart/eyekit/export.py right after face_<build>.glb is written.
"""
import argparse, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glbio import GLB, boundary_loops, loop_of

VERSION = 1
EXT = 0.015       # kit neck reaches this far below the torso opening (m)
FADE = 0.025      # blend back to the kit's own shape over this height above the opening (m)
HOLD = 0.008      # keep the full overlap this far above the opening before the fade starts (rows straddle the edge)
OFFSET = 0.0015   # sits this far outside the torso surface (m); garments clear the skin by >= 4.7 mm here
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
V2 = os.path.join(ROOT, "assets", "custom", "characters", "v2")


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def periodic_interp(ang, angs, vals):
    o = np.argsort(angs)
    a = np.concatenate([angs[o] - 2 * np.pi, angs[o], angs[o] + 2 * np.pi])
    v = np.concatenate([vals[o]] * 3)
    return np.interp(ang, a, v)


def loop_profile(P, wid, loop, c):
    """Angles (around the neck axis), heights and horizontal radii of one boundary loop's vertices, sorted by angle."""
    sel = np.array([i for i in range(len(P)) if wid[i] in loop])
    ang = np.arctan2(P[sel, 2] - c[1], P[sel, 0] - c[0])
    o = np.argsort(ang)
    rad = np.linalg.norm(P[sel][:, [0, 2]] - c, axis=1)
    return ang[o], P[sel, 1][o], rad[o], sel


def window(ang, angs, vals, half, op):
    """min / max of a loop quantity within +-half radians of each query angle (wrap-around), plus exact interpolation."""
    d = np.abs((angs[None, :] - np.atleast_1d(ang)[:, None] + np.pi) % (2 * np.pi) - np.pi)
    v = np.where(d <= half, vals[None, :], np.nan)
    out = np.nanmin(v, 1) if op == "min" else np.nanmax(v, 1)
    exact = periodic_interp(np.atleast_1d(ang), angs, vals)
    return np.where(np.isnan(out), exact, out if op == "min" else np.maximum(out, exact)) if op == "max" else np.where(np.isnan(out), exact, np.minimum(out, exact))


def ray_torso(o, d, V0, E1, E2, nearest=False):
    """Horizontal ray o + t d against triangles; returns (t, tri index, u, v) of the farthest (or nearest) hit, or None."""
    h = np.cross(d[None, :], E2)
    a = np.einsum("ij,ij->i", E1, h)
    ok = np.abs(a) > 1e-12
    f = np.zeros_like(a); f[ok] = 1.0 / a[ok]
    s = o[None, :] - V0
    u = f * np.einsum("ij,ij->i", s, h)
    q = np.cross(s, E1)
    v = f * (q @ d)
    t = f * np.einsum("ij,ij->i", E2, q)
    hit = ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 0)
    if not hit.any():
        return None
    k = np.where(hit)[0][np.argmin(t[hit]) if nearest else np.argmax(t[hit])]
    return t[k], k, u[k], v[k]


def process(build, check_only=False):
    fp = os.path.join(V2, "kits", "face", f"face_{build}.glb")
    bp = os.path.join(V2, "body", f"{build}.glb")
    if not (os.path.exists(fp) and os.path.exists(bp)):
        return None
    F, B = GLB(fp), GLB(bp)
    mesh = F.mesh("HeadKit")
    pr = mesh["primitives"][0]
    A = pr["attributes"]
    P = F.acc(A["POSITION"]).astype(float)
    tp = B.mesh("Body_Torso")["primitives"][0]
    TA = tp["attributes"]
    T = B.acc(TA["POSITION"]).astype(float)
    TN = B.acc(TA["NORMAL"]).astype(float)
    TC = B.acc(TA["COLOR_0"]).astype(float)
    TJ = B.acc(TA["JOINTS_0"]).astype(int)
    TW = B.acc(TA["WEIGHTS_0"]).astype(float)
    TI = B.acc(tp["indices"]).reshape(-1, 3).astype(int)
    # torso neck opening
    widT, edgesT = boundary_loops(TI.reshape(-1), T)
    bvT = set(u for e in edgesT for u in e)
    topv = max((i for i in range(len(T)) if widT[i] in bvT), key=lambda i: T[i, 1])
    loopT = loop_of(edgesT, widT[topv])                      # the neck opening only (not the armholes)
    rimsel = np.array([i for i in range(len(T)) if widT[i] in loopT])
    c = T[rimsel][:, [0, 2]].mean(0)
    r_ang, r_y, r_rad, _ = loop_profile(T, widT, loopT, c)
    WIN = np.radians(12.0)
    rim_low = lambda a: window(a, r_ang, r_y, WIN, "min")       # how far down the kit must reach here
    rim_high = lambda a: window(a, r_ang, r_y, WIN, "max")      # where the fade back to the kit's own shape starts
    rim_rad = lambda a: periodic_interp(a, r_ang, r_rad)        # the kit must be at least this wide at the opening (exact)
    I = F.acc(pr["indices"]).reshape(-1).astype(int)
    # torso triangles around the neck
    tri_y = T[TI][:, :, 1]
    near = (tri_y.max(1) > r_y.min() - EXT - 0.03) & (tri_y.min(1) < r_y.max() + 0.005)
    TIn = TI[near]
    V0 = T[TIn[:, 0]]; E1 = T[TIn[:, 1]] - V0; E2 = T[TIn[:, 2]] - V0

    def torso_at(y, ang):
        o = np.array([c[0], y, c[1]])
        d = np.array([np.cos(ang), 0.0, np.sin(ang)])
        h = ray_torso(o, d, V0, E1, E2, nearest=True)          # first skin the ray leaves through
        if h is None:
            return None
        t, k, u, v = h
        tri = TIn[k]
        bw = np.array([1 - u - v, u, v])
        n = (TN[tri] * bw[:, None]).sum(0); n /= max(np.linalg.norm(n), 1e-9)
        col = (TC[tri] * bw[:, None]).sum(0)
        jw = {}
        for vi, b in zip(tri, bw):
            for j, w in zip(TJ[vi], TW[vi]):
                if w > 0:
                    jw[int(j)] = jw.get(int(j), 0.0) + w * b
        return o + d * t, n, col, jw

    # kit bottom edge
    wid, edges = boundary_loops(I, P)
    bvK = set(u for e in edges for u in e)
    lowv = min((i for i in range(len(P)) if wid[i] in bvK), key=lambda i: P[i, 1])
    k_ang, k_y, _, _ = loop_profile(P, wid, loop_of(edges, wid[lowv]), c)    # the kit neck's lower edge
    kbot = lambda a: window(a, k_ang, k_y, np.radians(8.0), "max")

    ang = np.arctan2(P[:, 2] - c[1], P[:, 0] - c[0])
    rlo, rhi, rrad, kbv = rim_low(ang), rim_high(ang), rim_rad(ang), kbot(ang)
    rex = periodic_interp(ang, r_ang, r_y)                      # the opening's exact height at each angle
    topv = np.maximum(rhi + HOLD + FADE, kbv + 0.04)     # always pull 2-3 vertex rows, so a row lands on the opening edge
    band = P[:, 1] < topv

    # gap at every point of the torso opening: + mm = the kit neck surface is inside the opening edge there (see-through slit),
    # inf = the kit does not reach down to that point at all. Measured by a horizontal ray through the KIT triangles.
    KI = I.reshape(-1, 3)
    def gap_report(PP):
        kt = PP[KI]
        ky = kt[:, :, 1]
        g = []
        for i in rimsel:
            v = T[i]
            a = np.arctan2(v[2] - c[1], v[0] - c[0])
            m = (ky.min(1) <= v[1]) & (ky.max(1) >= v[1])
            if not m.any():
                g.append(np.inf); continue
            K0 = kt[m, 0]; K1 = kt[m, 1] - K0; K2 = kt[m, 2] - K0
            h = ray_torso(np.array([c[0], v[1], c[1]]), np.array([np.cos(a), 0.0, np.sin(a)]), K0, K1, K2)
            g.append(np.inf if h is None else (np.linalg.norm(v[[0, 2]] - c) - h[0]) * 1000)
        return np.array(g)

    before = gap_report(P)
    done = (mesh.get("extras") or {}).get("facecustom_neck_seam") == VERSION
    if check_only or done:
        fin = before[np.isfinite(before)]
        return {"build": build, "done": done, "open": int(np.sum(before > 0.3)), "of": len(before), "not_reached": int(np.sum(~np.isfinite(before))),
                "gap_mm_median": round(float(np.median(fin)), 1) if len(fin) else None, "gap_mm_max": round(float(fin.max()), 1) if len(fin) else None,
                "gap_mm_min": round(float(fin.min()), 1) if len(fin) else None}

    N = F.acc(A["NORMAL"]).astype(float)
    C = F.acc(A["COLOR_0"]).astype(float)
    J = F.acc(A["JOINTS_0"]).astype(int)
    W = F.acc(A["WEIGHTS_0"]).astype(float)
    newP, fade = P.copy(), np.zeros(len(P))
    misses = 0
    for i in np.where(band)[0]:
        a = ang[i]; top = topv[i]; kb = kbv[i]
        y = P[i, 1]
        # 1. height remap: kit lower edge -> (lowest opening point nearby) - EXT, band top stays
        t = np.clip((top - y) / max(top - kb, 1e-4), 0.0, 1.0)
        ny = top - t * (top - (rlo[i] - EXT))
        w = 1.0 - smoothstep(rhi[i] + HOLD, top, ny)  # 1 at/below the opening (+HOLD), 0 at the band top
        at_edge = ny >= rex[i] - 0.003                 # at/above the opening at this angle (incl. the HOLD strip)
        hit = torso_at(rex[i] - 0.003 if at_edge else ny, a)
        if hit is None:
            # walk from the opening downwards to the lowest torso skin at this angle (shoulder line: the arm mesh takes over);
            # if even the opening height misses, walk upwards to its highest point nearby
            qs = list(np.arange(rex[i] - 0.003, rlo[i] - EXT - 0.01, -0.002)) + list(np.arange(rex[i], rhi[i] + 0.001, 0.002))
            lowest = None
            for q in qs:
                h2 = torso_at(q, a)
                if h2 is None:
                    if lowest is not None: break
                    continue
                hit, lowest = h2, q
            if hit is not None and not at_edge and lowest < rex[i]:
                ny = max(ny, lowest)
                w = 1.0 - smoothstep(rhi[i] + HOLD, top, ny)
        if hit is None:
            misses += 1
            if os.environ.get("NECK_DEBUG"): print("   miss", build, "deg", round(float(np.degrees(a))), "ny", round(float(ny), 4), "rex", round(float(rex[i]), 4))
            newP[i, 1] = ny
            continue
        tp_, tn, tc, tjw = hit
        dirv = np.array([np.cos(a), 0, np.sin(a)])
        r_t = np.linalg.norm(np.array([tp_[0] - c[0], tp_[2] - c[1]]))
        if at_edge or ny >= rex[i] - 0.003:
            r_t = rrad[i]                            # at the opening: exactly its edge (no slit, no bulge)
        own = np.array([P[i, 0], ny, P[i, 2]])
        target = np.array([c[0], ny, c[1]]) + dirv * (r_t + OFFSET)
        # 2. position
        newP[i] = own * (1 - w) + target * w
        # 3. shading + skinning
        nn = N[i] * (1 - w) + tn * w
        N[i] = nn / max(np.linalg.norm(nn), 1e-9)
        C[i] = C[i] * (1 - w) + tc[:3] * w
        mix = {}
        for j, ww in zip(J[i], W[i]):
            if ww > 0: mix[int(j)] = mix.get(int(j), 0.0) + ww * (1 - w)
        for j, ww in tjw.items():
            mix[j] = mix.get(j, 0.0) + ww * w
        top4 = sorted(mix.items(), key=lambda kv: -kv[1])[:4]
        s = sum(v for _, v in top4) or 1.0
        J[i] = [k for k, _ in top4] + [0] * (4 - len(top4))
        W[i] = [v / s for _, v in top4] + [0.0] * (4 - len(top4))
        fade[i] = w
    # 4. blend-shape deltas of the band
    for tgt in pr.get("targets", []):
        acc = F.j["accessors"][tgt["POSITION"]]
        sp = acc.get("sparse")
        if not sp:
            continue
        idx = F.raw(sp["indices"]["bufferView"], sp["indices"].get("byteOffset", 0), sp["count"], sp["indices"]["componentType"], 1).reshape(-1)
        vals = F.raw(sp["values"]["bufferView"], sp["values"].get("byteOffset", 0), sp["count"], 5126, 3).reshape(-1, 3)
        k = 1.0 - fade[idx.astype(int)]
        if np.any(k < 1.0):
            F.write_raw(sp["values"]["bufferView"], sp["values"].get("byteOffset", 0), (vals * k[:, None]).astype("<f4"))
    # 5. (Face Artist, v0.2.2) residual slits: a rim point can still sit up to ~1 mm outside the kit where the opening bulges between
    #    two kit vertex columns (masculine slim: throat front). Push the nearby band vertices out by that gap (+OFFSET), soft falloff.
    #    Only runs where a point is still open, so every build that already closed is unchanged.
    for _ in range(4):
        g_ = gap_report(newP)
        bad = [(k, i) for k, i in enumerate(rimsel) if np.isfinite(g_[k]) and g_[k] > 0.3]
        if not bad:
            break
        for k, i in bad:
            v = T[i]
            av = np.arctan2(v[2] - c[1], v[0] - c[0])
            da = np.abs((ang - av + np.pi) % (2 * np.pi) - np.pi)
            fo = np.clip(1.0 - da / 0.12, 0, 1) * np.clip(1.0 - np.abs(newP[:, 1] - v[1]) / 0.02, 0, 1) * (fade > 0.5)
            dirs = np.stack([np.cos(ang), np.zeros_like(ang), np.sin(ang)], 1)
            newP += dirs * ((g_[k] / 1000.0 + OFFSET) * fo)[:, None]
    F.write(A["POSITION"], newP.astype("<f4"))
    F.write(A["NORMAL"], N.astype("<f4"))
    F.write(A["COLOR_0"], C.astype("<f4"))
    F.write(A["JOINTS_0"], J.astype("u1"))
    F.write(A["WEIGHTS_0"], W.astype("<f4"))
    mesh.setdefault("extras", {})["facecustom_neck_seam"] = VERSION
    F.save()
    after = gap_report(newP)
    if os.environ.get("NECK_DEBUG"):
        for k, i in enumerate(rimsel):
            if after[k] > 0.3 or after[k] < -8:
                v = T[i]; print("   gap", build, "deg", round(float(np.degrees(np.arctan2(v[2] - c[1], v[0] - c[0])))), "y", round(float(v[1]), 3), "mm", round(float(after[k]), 1))
    return {"build": build, "moved": int(band.sum()), "misses": misses,
            "open_before": int(np.sum(before > 0.3)), "open_after": int(np.sum(after > 0.3)), "rim_points": len(rimsel),
            "not_reached_after": int(np.sum(~np.isfinite(after))),
            "after_mm_min_med_max": [round(float(x), 1) for x in np.percentile(after[np.isfinite(after)], [0, 50, 100])] if np.isfinite(after).any() else None}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", action="append")
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    builds = a.build or ["slim", "soft", "sturdy", "elder", "child"]
    bad = 0
    for b in builds:
        r = process(b, a.check)
        if r is None:
            continue
        print("[neck_seam]", r)
        if (r.get("open_after", r.get("open", 0)) > 0 and not a.check) or r.get("misses", 0) > 0:
            bad += 1
    sys.exit(1 if bad else 0)
