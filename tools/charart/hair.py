"""Stylised chunky hairstyles built from tapered 'locks' around the head envelope.

Run: python tools/charart/hair.py [style ...]  -> assets/custom/characters/hair/<style>.glb
Meshes: Hair (slot 'hair'), optional HairTop (volume above the cap; hide it under hats),
optional HairTies (slot 'secondary'). Rigid to 'head' except long hair blending to 'chest'.
"""
import sys
import os
import math
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cc
import sdf as S
import face as F

C = F.HEAD_C + np.array([0, 0, F.HEAD_DZ], np.float32)   # head centre (world)


def head_env(P):
    d = None
    for sh in F.SHAPES:
        x = F.head_sdf_world(P, sh, ears=True)
        d = x if d is None else np.minimum(d, x)
    return d


def head_env_noears(P):
    d = None
    for sh in F.SHAPES:
        x = F.head_sdf_world(P, sh, ears=False)
        d = x if d is None else np.minimum(d, x)
    return d


def dir_from(theta, elev):
    t, e = math.radians(theta), math.radians(elev)
    return np.array([math.cos(e) * math.sin(t), -math.cos(e) * math.cos(t), math.sin(e)], np.float32)


_rcache = {}


def radius_along(d):
    key = tuple(np.round(d, 4))
    if key in _rcache:
        return _rcache[key]
    lo, hi = 0.0, 0.6
    for _ in range(30):
        mid = (lo + hi) / 2
        if head_env_noears((C + d * mid)[None])[0] < 0:
            lo = mid
        else:
            hi = mid
    _rcache[key] = lo
    return lo


def surf(theta, elev, off):
    d = dir_from(theta, elev)
    return C + d * (radius_along(d) + off)


def lock_path(a, b, n=10, off=(0.03, 0.02), bulge=0.0):
    """Points along the head surface from (theta, elev) a to b at an outward offset that lerps off[0]->off[1]."""
    pts = []
    for i in range(n):
        t = i / (n - 1)
        th = a[0] + (b[0] - a[0]) * t
        el = a[1] + (b[1] - a[1]) * t
        o = off[0] + (off[1] - off[0]) * t + bulge * math.sin(math.pi * t)
        pts.append(surf(th, el, o))
    return np.array(pts, np.float32)


def lock_arc(a, b, n=10, off=(0.03, 0.02), bulge=0.0):
    """Like lock_path but along the great circle (goes over the top of the head)."""
    d0, d1 = dir_from(*a), dir_from(*b)
    om = math.acos(float(np.clip(d0 @ d1, -1, 1)))
    pts = []
    for i in range(n):
        t = i / (n - 1)
        if om < 1e-4:
            d = d0
        else:
            d = (math.sin((1 - t) * om) * d0 + math.sin(t * om) * d1) / math.sin(om)
        o = off[0] + (off[1] - off[0]) * t + bulge * math.sin(math.pi * t)
        pts.append(C + d * (radius_along(d) + o))
    return np.array(pts, np.float32)


def taper(n, r0, r1, power=1.0, hold=0.0):
    t = np.linspace(0, 1, n)
    t = np.clip((t - hold) / max(1e-6, 1 - hold), 0, 1)
    return r0 + (r1 - r0) * t ** power


def hairline_mask(front=1.565, temple=1.50, side=1.44, back=1.33, soft=0.015):
    """>0 below the hairline. Height varies with azimuth around the head."""
    def fn(P):
        q = P - C
        th = np.degrees(np.arctan2(q[..., 0], -q[..., 1]))
        a = np.abs(th)
        h = np.interp(a, [0, 35, 80, 180], [front, temple, side, back])
        return h - P[..., 2]
    return fn


def cap(G, thick=0.035, k=0.018, **hl):
    mask = hairline_mask(**hl)
    G.union(lambda P: S.smax(head_env_noears(P) - thick, mask(P), k))


def shade_hair(ob, band=(1.62, 1.68), base=0.80, zr=(1.0, 1.75)):
    def extra(co, nn):
        z = co[:, 2]
        b = np.exp(-((z - (band[0] + band[1]) / 2) / ((band[1] - band[0]) / 2 + 1e-6)) ** 2)
        facing = np.clip(-nn[:, 1] * 0.3 + nn[:, 2] * 0.7 + 0.3, 0, 1)
        m = base + (1.0 - base) * 1.25 * b * facing
        tips = 0.96 + 0.04 * np.clip((z - zr[0]) / (zr[1] - zr[0]), 0, 1)
        return np.repeat((m * tips)[:, None], 3, 1)
    cc.shade_colors(ob, ao=0.55, grad=(0.86, 1.0), zr=zr, extra=extra)


# ======================================================================= styles
def fringe(G, thetas, elev_start=86, elev_end=12, off=(0.045, 0.02), r=(0.05, 0.012), sweep=0.0, k=0.01):
    for th in thetas:
        p = lock_path((th * 0.3 + sweep * 0.5, elev_start), (th + sweep, elev_end), 10, off)
        G.chain(p, taper(10, r[0], r[1], 1.6, 0.2), k)


def style_bob(G):
    cap(G, 0.04, front=1.60, temple=1.53, side=1.46, back=1.42)
    # side-swept bangs
    fringe(G, [-38, -24, -10, 4, 18], elev_start=80, elev_end=22, sweep=12, r=(0.055, 0.016))
    # bob curtain: locks round the back/sides ending at the jaw, tips curling inward
    for th in list(range(52, 181, 16)) + list(range(-52, -181, -16)):
        p = lock_path((th * 0.6, 70), (th, -32), 12, (0.045, 0.05), bulge=0.012)
        end = p[-1]
        inward = (C - end) * np.array([1, 1, 0])
        inward /= np.linalg.norm(inward) + 1e-6
        p = np.vstack([p, end + inward * 0.03 + np.array([0, 0, 0.005])])
        G.chain(p, taper(13, 0.06, 0.03, 2.0, 0.3), 0.012)


def style_long_wavy(G, back_len=0.78):
    cap(G, 0.038, front=1.62, temple=1.54, side=1.47, back=1.40)
    # middle-part bangs framing the face
    for th, el_end in ((-12, 30), (-30, 8), (-46, -18), (12, 30), (30, 8), (46, -18)):
        p = lock_path((th * 0.2, 88), (th, el_end), 11, (0.04, 0.03))
        G.chain(p, taper(11, 0.05, 0.022, 1.2, 0.3), 0.01)
    # long wavy locks hanging down the back and behind the shoulders
    rng = np.random.RandomState(3)
    for th in np.linspace(-160, 160, 25):
        if abs(th) < 58:
            continue
        p = lock_path((th * 0.4, 80), (th, -20), 9, (0.04, 0.05))
        start = p[-1]
        out = (start - C) * np.array([1, 1, 0])
        out /= np.linalg.norm(out) + 1e-6
        tail = []
        L = back_len + rng.uniform(-0.05, 0.05)
        for i in range(1, 12):
            t = i / 11
            z = start[2] - (start[2] - (1.36 - L * 0.55)) * t
            wave = 0.025 * math.sin(t * 9 + th * 0.1)
            pos = start + out * (0.02 * t) + np.array([0, 0, z - start[2]])
            pos = pos + out * wave
            # keep clear of the back/shoulders
            pos[1] = max(pos[1], 0.10 + 0.04 * t) if abs(th) > 100 else pos[1]
            if abs(th) <= 100:
                pos[0] = math.copysign(max(abs(pos[0]), 0.22), pos[0])
                pos[1] = max(pos[1], 0.07)
            tail.append(pos)
        pts = np.vstack([p, np.array(tail)])
        G.chain(pts, np.concatenate([taper(9, 0.06, 0.068), taper(11, 0.068, 0.02, 1.6, 0.35)]), 0.022)


def style_curly_puff(G, top=None):
    cap(G, 0.03, front=1.60, temple=1.52, side=1.45, back=1.38)
    rng = np.random.RandomState(7)
    target = top if top is not None else G
    pc = C + np.array([0, 0.02, 0.24], np.float32)
    target.union(lambda P: S.ellipsoid(P, pc, (0.2, 0.19, 0.11)), pc - 0.3, pc + 0.3, 0.03)
    # golden-spiral curls over the puff surface
    n = 70
    for i in range(n):
        y = 1 - (i + 0.5) / n
        if y < -0.35:
            continue
        r_ = math.sqrt(1 - y * y)
        phi = i * 2.39996
        d = np.array([r_ * math.cos(phi), r_ * math.sin(phi), y], np.float32)
        c = pc + d * np.array([0.23, 0.215, 0.13], np.float32)
        r = rng.uniform(0.065, 0.08)
        target.union(lambda P, c=c, r=r: S.sphere(P, c, r), c - r - 0.04, c + r + 0.04, 0.012)
    for th in np.linspace(-170, 170, 15):
        if abs(th) < 40:
            continue
        el = rng.uniform(-5, 15) if abs(th) < 110 else rng.uniform(-25, -5)
        c = surf(th, el, 0.035)
        r = rng.uniform(0.058, 0.068)
        G.union(lambda P, c=c, r=r: S.sphere(P, c, r), c - r - 0.03, c + r + 0.03, 0.012)
    for th in (-30, -12, 8, 26):
        c = surf(th, 38, 0.04)
        G.union(lambda P, c=c: S.sphere(P, c, 0.042), c - 0.07, c + 0.07, 0.012)


def style_short_spiky(G, top=None):
    cap(G, 0.035, front=1.60, temple=1.52, side=1.46, back=1.38)
    target = top if top is not None else G
    for th, el, ln, r in ((0, 62, 0.16, 0.075), (-32, 60, 0.15, 0.07), (32, 60, 0.15, 0.07), (-62, 50, 0.13, 0.065),
                          (62, 50, 0.13, 0.065), (-15, 82, 0.15, 0.075), (18, 84, 0.15, 0.075), (-100, 45, 0.12, 0.065),
                          (100, 45, 0.12, 0.065), (-140, 50, 0.12, 0.065), (140, 50, 0.12, 0.065), (180, 55, 0.12, 0.065),
                          (-165, 25, 0.09, 0.05), (165, 25, 0.09, 0.05)):
        base = surf(th, el, 0.0)
        d = dir_from(th, el)
        back = np.array([0, 1, 0], np.float32)
        tipdir = d * 0.75 + np.array([0, 0, 0.45], np.float32) + back * 0.55
        tipdir /= np.linalg.norm(tipdir)
        mid = base + tipdir * ln * 0.55 + d * 0.02
        pts = [base, mid, base + tipdir * ln + np.array([0, 0, -0.01], np.float32)]
        target.chain(pts, [r, r * 0.62, 0.012], 0.025)
    fringe(G, [-24, -8, 8, 24], elev_start=70, elev_end=30, r=(0.05, 0.014), sweep=-10)


def style_man_bun(G, top=None):
    cap(G, 0.032, front=1.62, temple=1.54, side=1.46, back=1.36)
    # slicked-back locks from the hairline to the bun
    for th in range(-60, 61, 15):
        p = lock_arc((th, 22), (180 - th * 0.3, 52), 12, (0.03, 0.035), bulge=0.012)
        G.chain(p, taper(12, 0.05, 0.04), 0.024)
    for th in (-90, -120, -150, 90, 120, 150):
        p = lock_path((th, 2), (180 if th > 0 else -180, 50), 10, (0.028, 0.035))
        G.chain(p, taper(10, 0.035, 0.035), 0.012)
    target = top if top is not None else G
    c = surf(180, 58, 0.09)
    target.union(lambda P: S.ellipsoid(P, c, (0.085, 0.075, 0.075)), c - 0.12, c + 0.12, 0.02)
    return c


def style_pigtails(G, top=None):
    cap(G, 0.036, front=1.62, temple=1.53, side=1.46, back=1.38)
    fringe(G, [-36, -20, -4, 12, 28], elev_start=82, elev_end=24, r=(0.05, 0.014))
    ties = []
    for side in (1, -1):
        anchor = surf(side * 112, 22, 0.05)
        out = np.array([side * 1.0, 0.35, -0.15], np.float32)
        out /= np.linalg.norm(out)
        for j, (dz, spread) in enumerate(((0.0, 0.0), (0.03, 0.03), (-0.03, -0.02), (0.01, -0.035))):
            pts = [anchor, anchor + out * 0.08 + np.array([0, spread, dz]),
                   anchor + out * 0.15 + np.array([0, spread * 1.5, -0.08 + dz]),
                   anchor + out * 0.17 + np.array([0, spread * 2, -0.2 + dz])]
            G.chain(pts, [0.06, 0.07, 0.05, 0.012], 0.015)
        ties.append((anchor + out * 0.02, out))
    return ties


def style_undercut(G, top=None):
    # short faded sides (thin shell) + a soft quiff swept up and to one side
    cap(G, 0.014, front=1.56, temple=1.49, side=1.42, back=1.33, k=0.008)
    for lat, w in ((-36, 0.05), (-22, 0.06), (-8, 0.065), (6, 0.065), (20, 0.06), (34, 0.05)):
        p = lock_arc((180 - lat * 1.2, 48), (-12 + lat * 0.7, 52), 12, (0.016, 0.06), bulge=0.03)
        tip = p[-1] + np.array([-0.02, -0.035, 0.025], np.float32)
        p = np.vstack([p, tip])
        G.chain(p, np.concatenate([taper(12, 0.03, w, 0.6), [0.016]]), 0.02)


def style_ponytail(G, top=None):
    cap(G, 0.034, front=1.62, temple=1.54, side=1.46, back=1.37)
    fringe(G, [-30, -14, 2, 18], elev_start=84, elev_end=30, sweep=8, r=(0.048, 0.014))
    for th in range(-150, 151, 30):
        if abs(th) < 40:
            continue
        p = lock_path((th, 10), (180 if th > 0 else -180, 52), 10, (0.03, 0.045))
        G.chain(p, taper(10, 0.035, 0.04), 0.006)
    anchor = surf(180, 52, 0.06)
    pts = [anchor, anchor + np.array([0, 0.09, 0.02]), anchor + np.array([0, 0.15, -0.08]),
           anchor + np.array([0, 0.16, -0.22]), anchor + np.array([0, 0.14, -0.36])]
    G.chain(pts, [0.06, 0.075, 0.07, 0.05, 0.012], 0.02)
    return anchor


def style_braids(G, top=None):
    cap(G, 0.034, front=1.62, temple=1.53, side=1.46, back=1.38)
    # centre part: locks from the parting sweep down to each side
    for side in (1, -1):
        for th in (10, 30, 55, 85, 115, 145):
            p = lock_path((side * 2, 88), (side * th, 28 if th < 50 else 0), 10, (0.035, 0.035))
            G.chain(p, taper(10, 0.045, 0.04), 0.014)
    braids = []
    for side in (1, -1):
        start = surf(side * 100, -12, 0.035)
        pts = [start]
        n = 11
        for i in range(n):
            t = (i + 1) / n
            z = start[2] - 0.035 - t * 0.40
            pts.append(np.array([side * (0.235 + 0.02 * t), -0.035 - 0.03 * t, z], np.float32))
        G.chain(pts[:3], [0.05, 0.05, 0.048], 0.02)
        for i, c in enumerate(pts[1:]):
            r = 0.05 - 0.0018 * i
            tilt = 28 if i % 2 else -28
            rot = S.rot_y(tilt) @ S.rot_z(side * 15)
            G.union(lambda P, c=c, r=r, rot=rot: S.ellipsoid(P, c, (r * 1.05, r * 0.85, r * 0.62), rot), c - 0.08, c + 0.08, 0.012)
        tip = pts[-1] + np.array([0, 0, -0.05], np.float32)
        G.chain([pts[-1], tip, tip + np.array([side * 0.01, 0, -0.06], np.float32)], [0.035, 0.042, 0.014], 0.012)
        braids.append(pts[-1] + np.array([0, 0, -0.03], np.float32))
    return braids


def style_tousled(G, top=None):
    cap(G, 0.038, front=1.60, temple=1.52, side=1.45, back=1.36)
    rng = np.random.RandomState(5)
    for i in range(26):
        th = rng.uniform(-180, 180)
        el0 = rng.uniform(60, 88)
        el1 = rng.uniform(5, 35) if abs(th) < 60 else rng.uniform(-30, 10)
        dth = rng.uniform(-25, 25)
        p = lock_path((th, el0), (th + dth, el1), 9, (0.05, 0.035), bulge=0.01)
        G.chain(p, taper(9, 0.05, 0.012, 1.5, 0.2), 0.012)


STYLES = {
    "bob": ("Chin Bob", style_bob),
    "long_wavy": ("Long Waves", style_long_wavy),
    "curly_puff": ("Curly Puff", style_curly_puff),
    "braids": ("Twin Braids", style_braids),
    "short_spiky": ("Spiky Crop", style_short_spiky),
    "man_bun": ("Top Knot Bun", style_man_bun),
    "pigtails": ("Bunches", style_pigtails),
    "undercut": ("Swoop Undercut", style_undercut),
    "ponytail": ("High Ponytail", style_ponytail),
    "tousled": ("Tousled Mop", style_tousled),
}
HAS_TOP = {"curly_puff", "short_spiky", "man_bun"}
LONG = {"long_wavy", "braids", "ponytail"}


def tie_mesh(name, centres, normals=None, r=0.032, tube=0.014):
    G = S.Grid(np.min(centres, 0) - 0.08, np.max(centres, 0) + 0.08, 0.004)
    for i, c in enumerate(centres):
        ax = "x"
        if normals is not None:
            n = normals[i]
            ax = "xyz"[int(np.argmax(np.abs(n)))]
        G.union(lambda P, c=c, ax=ax: S.torus(P, c, r, tube, ax))
    ob = cc.grid_to_mesh(name, G, target_faces=600 * len(centres))
    return ob


def weights_hair(ob, arm, long_hair):
    co = cc.vcoords(ob)
    if not long_hair:
        cc.rigid(ob, arm, "head")
        return
    t = np.clip((co[:, 2] - 1.18) / (1.34 - 1.18), 0, 1)
    t = t * t * (3 - 2 * t)
    cc.set_weights(ob, arm, {"head": t, "chest": 1 - t})


def hat_line(c):
    q = c - C
    th = np.abs(np.degrees(np.arctan2(q[:, 0], -q[:, 1])))
    return np.interp(th, [0, 90, 180], [1.605, 1.555, 1.50])


def hat_cut(ob):
    """Split faces above the hat line into a separate object (returned)."""
    ob.data.normals_split_custom_set_from_vertices([v.normal[:] for v in ob.data.vertices])
    n = len(ob.data.polygons)
    c = np.zeros(n * 3, np.float32)
    ob.data.polygons.foreach_get("center", c)
    c = c.reshape(-1, 3)
    up = c[:, 2] > hat_line(c)
    if not up.any():
        return None
    top = ob.copy()
    top.data = ob.data.copy()
    bpy.context.scene.collection.objects.link(top)
    cc.delete_faces(top, lambda cc_: ~(cc_[:, 2] > hat_line(cc_)))
    cc.delete_faces(ob, lambda cc_: cc_[:, 2] > hat_line(cc_))
    return top


def build(style):
    arm = cc.new_scene()
    label, fn = STYLES[style]
    lo, hi = (-0.42, -0.40, 0.55 if style in LONG else 1.15), (0.42, 0.42, 1.98)
    G = S.Grid(lo, hi, 0.0055)
    T = S.Grid(lo, hi, 0.0055) if style in HAS_TOP else None
    extra = fn(G, T) if T is not None else fn(G)
    obs = []
    hair = cc.grid_to_mesh("Hair", G, target_faces=7000 if style in LONG else 5500)
    # drop faces buried inside the head
    cc.delete_faces(hair, lambda c: head_env_noears(c) < -0.012)
    cc.set_material(hair, "hair")
    shade_hair(hair)
    # everything above the hat line goes to HairTop, which hats hide (so no hat ever has hair poking through)
    cut = hat_cut(hair)
    if cut is not None:
        if T is None:
            T = "split"
    weights_hair(hair, arm, style in LONG)
    obs.append(hair)
    if cut is not None:
        cut.name = cut.data.name = "HairTopCap"
        cc.rigid(cut, arm, "head")
        obs.append(cut)
    if T is not None and not isinstance(T, str):
        top = cc.grid_to_mesh("HairTop", T, target_faces=4000)
        # don't duplicate what the cap already covers
        cc.delete_faces(top, lambda c: head_env_noears(c) < 0.02)
        cc.set_material(top, "hair")
        shade_hair(top)
        cc.rigid(top, arm, "head")
        obs.append(top)
    ties = None
    if style == "man_bun":
        c = extra
        ties = tie_mesh("HairTies", [c + np.array([0, -0.06, -0.01], np.float32)], [np.array([0, 1, 0.3])], 0.06, 0.014)
    elif style == "pigtails":
        ties = tie_mesh("HairTies", [a for a, n in extra], [n for a, n in extra], 0.05, 0.016)
    elif style == "ponytail":
        ties = tie_mesh("HairTies", [extra + np.array([0, 0.05, 0.0], np.float32)], [np.array([0, 1, 0])], 0.05, 0.016)
    elif style == "braids":
        ties = tie_mesh("HairTies", extra, [np.array([0, 0, 1])] * 2, 0.034, 0.014)
    if ties is not None:
        cc.set_material(ties, "secondary")
        cc.shade_colors(ties, ao=0.3)
        weights_hair(ties, arm, style in LONG)
        obs.append(ties)
    cc.export_glb(f"{cc.OUT}/hair/{style}.glb", arm, obs)
    print("hair", style, "tris", cc.mesh_stats(obs))


import bpy  # noqa: E402

if __name__ == "__main__":
    for st in (sys.argv[1:] or list(STYLES)):
        build(st)
    cc.finish()
