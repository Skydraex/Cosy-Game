"""Fish: minnow, trout, bass, carp, salmon, koi + bobber. Upright swimming pose, head toward Blender +Y
(Godot -Z), belly resting at y=0, origin under the body centre."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *
from hvlib import _lin


def split_pred(bm, pred):
    """Move faces whose centre satisfies pred(centre) into a new bmesh."""
    sel = [f for f in bm.faces if pred(f.calc_center_median())]
    if not sel:
        return None
    out = bmesh.new()
    vm = {}
    for f in sel:
        vs = []
        for v in f.verts:
            if v not in vm:
                vm[v] = out.verts.new(v.co)
            vs.append(vm[v])
        out.faces.new(vs)
    bmesh.ops.delete(bm, geom=sel, context="FACES_ONLY")
    return out


def _ss(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0))) if e1 != e0 else float(x > e0)
    return t * t * (3 - 2 * t)


def _mix(a, b, t):
    return [a[k] + (b[k] - a[k]) * t for k in range(3)]


def _pc(name, k=0):
    return _lin(PAL[name][k])


def _chaikin(pts, n=3, keep_ends=True):
    for _ in range(n):
        out = [pts[0]] if keep_ends else []
        rng = range(len(pts) - 1) if keep_ends else range(len(pts))
        for i in rng:
            a, b = pts[i], pts[(i + 1) % len(pts)]
            out.append((a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25))
            out.append((a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75))
        if keep_ends:
            out.append(pts[-1])
        pts = out
    return pts


def fin_mesh(outline, root, thick, col, edge, wave=0.0, rot=(0, 0, 0), loc=(0, 0, 0)):
    """Soft fin in XY (thickness along Z): lens-shaped section that thins to a fine edge, rounded outline, optional ripple.
    Returns (bmesh, paint dict): colour runs from `col` at the root to the pale `edge` tint at the rim (reads translucent)."""
    pts = _chaikin(list(outline), 3)
    bm = bmesh.new()
    levels = [(0.0, 1.0), (0.4, 0.95), (0.72, 0.6), (0.92, 0.22), (1.0, 0.03)]
    paint = {}
    size = max(math.hypot(x - root[0], y - root[1]) for x, y in pts)

    def vert(x, y, z, f):
        if wave:
            z += wave * math.sin(math.hypot(x - root[0], y - root[1]) / size * 5.0 + math.atan2(y - root[1], x - root[0]) * 2.0) * f
        v = bm.verts.new((x, y, z))
        return v
    sides = []
    for sgn in (1, -1):
        rings = []
        for li, (f, th) in enumerate(levels):
            if f == 0.0:
                rings.append([vert(root[0], root[1], sgn * thick * 0.5, 0.0)])
            elif f == 1.0 and sgn == -1:
                rings.append(sides[0][-1])           # share the rim
            else:
                rings.append([vert(root[0] + (x - root[0]) * f, root[1] + (y - root[1]) * f, sgn * thick * 0.5 * th, f) for x, y in pts])
        sides.append(rings)
        n = len(pts)
        for a, b in zip(rings[:-1], rings[1:]):
            for i in range(n - 1):
                if len(a) == 1:
                    q = (a[0], b[i], b[i + 1])
                else:
                    q = (a[i], b[i], b[i + 1], a[i + 1])
                try:
                    bm.faces.new(q if sgn > 0 else tuple(reversed(q)))
                except ValueError:
                    pass
    bm.verts.index_update()
    bm.verts.ensure_lookup_table()
    for v in bm.verts:
        d = min(1.0, math.hypot(v.co.x - root[0], v.co.y - root[1]) / size)
        ray = 0.5 + 0.5 * math.cos(math.atan2(v.co.y - root[1], v.co.x - root[0]) * 26)
        c = _mix(col, edge, _ss(0.25, 1.0, d) * 0.85)
        c = [c[k] * (0.93 + 0.07 * ray) for k in range(3)]
        paint[v.index] = c
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    xf(bm, rot=rot, loc=loc)
    return bm, paint


def fish(name, L, H, W, body, belly, fin, patterns=(), tail="fork", dorsal="round", lips=None, whiskers=False, dorsal_len=0.45,
         body_mat="gloss", scutes=None, snout=0.0, fin_mat="matte", sheen=None):
    """L length, H body height, W body width. One smooth body with a painted pattern (no split faces), soft thin-edged fins,
    glossy eyes with a catch-light. Detail is meant to hold at about 1 m from the camera (the catch show-beat)."""
    m = Model(name)
    W *= 1.3
    # profile along the body axis (t: 0 = tail end, 1 = nose), resampled smooth
    prof = [(0.0, 0.0), (0.1, 0.015), (0.16, 0.06), (0.3, 0.2), (0.44, 0.38), (0.5, 0.52), (0.47, 0.66), (0.4, 0.78), (0.3, 0.88),
            (0.17, 0.955), (0.0, 1.0)]
    NR = 34
    fine = []
    for i in range(NR + 1):
        u = i / NR * (len(prof) - 1)
        k = min(len(prof) - 2, int(u))
        f = u - k
        p0, p1, p2, p3 = prof[max(0, k - 1)], prof[k], prof[k + 1], prof[min(len(prof) - 1, k + 2)]
        cr = lambda a, b, c, d: 0.5 * ((2 * b) + (-a + c) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (-a + 3 * b - 3 * c + d) * f ** 3)
        fine.append((max(0.0, cr(p0[0], p1[0], p2[0], p3[0])), cr(p0[1], p1[1], p2[1], p3[1])))
    fine[0] = (0.0, 0.0)
    fine[-1] = (0.0, 1.0)
    bm = lathe([(r * L, t * L) for r, t in fine], 28, phase=math.pi / 28)
    xf(bm, rot=(-90, 0, 0))  # +Z -> +Y
    for v in bm.verts:
        v.co.x *= W * H / L
        v.co.z *= H / L
        if v.co.z < 0:           # slightly flatter belly, rounder back
            v.co.z *= 0.85
        # cheeks: a touch wider behind the eyes, slimmer tail wrist
        yr = v.co.y / L
        v.co.x *= 1.0 + 0.12 * math.exp(-((yr - 0.72) / 0.12) ** 2)
    xf(bm, loc=(0, -L * 0.5, H * 0.5 * 0.85))
    zc = H * 0.5 * 0.85
    c_body, c_body2, c_belly = _pc(body), _pc(body, 1), _pc(belly)
    glow_dots = []
    pats = []
    for pat in patterns:
        kind = pat[0]
        if kind == "patches":
            rnd = random.Random(pat[2])
            pats.append((kind, _pc(pat[1]), [(rnd.choice((-1, 0, 1)), rnd.uniform(-0.34, 0.34), rnd.uniform(-0.05, 0.42), rnd.uniform(0.1, 0.17), rnd.uniform(0, 6.28)) for _ in range(pat[3])]))
        elif kind == "dots":
            rnd = random.Random(pat[2])
            cs = [(rnd.choice((-1, 1)), rnd.uniform(-0.36, 0.3), rnd.uniform(-0.12, 0.38)) for _ in range(pat[3])]
            if len(pat) > 5 and pat[5] == "glow":
                glow_dots.append((pat[1], pat[4], cs))
            else:
                pats.append((kind, _pc(pat[1]), cs, pat[4]))
        else:
            pats.append((kind, _pc(pat[1])) + tuple(pat[2:]))

    def paint(co):
        yr, zr = co.y / L, (co.z - zc) / H
        side = 1 if co.x >= 0 else -1
        c = _mix(c_body2, c_body, _ss(-0.3, 0.35, zr))                       # top lighter/darker gradient from the palette pair
        for pt in pats:
            kind, col = pt[0], pt[1]
            if kind == "back":
                c = _mix(c, col, _ss(pt[2] - 0.16, pt[2] + 0.1, zr) * 0.9)
            elif kind == "stripe":
                wob = 0.012 * math.sin(yr * 40)
                c = _mix(c, col, (1 - _ss(pt[3] * 0.45, pt[3] * 1.15, abs(zr - pt[2] + wob))) * (1 - _ss(0.3, 0.45, abs(yr))) * 0.9)
            elif kind == "bars":
                sb = math.sin((yr + 0.02 * math.sin(zr * 9)) * math.pi * pt[2])
                c = _mix(c, col, _ss(0.3, 0.75, sb) * _ss(-0.18, 0.05, zr) * (1 - _ss(0.3, 0.42, abs(yr))) * (0.55 + 0.45 * _ss(-0.1, 0.4, zr)))
            elif kind == "patches":
                for (ps, py, pz, pr, ph) in pt[2]:
                    if ps != 0 and ps != side and zr < 0.3:
                        continue
                    ang = math.atan2(zr - pz, (yr - py) * (L / H))
                    d = math.hypot((yr - py), (zr - pz) * (H / L) * 1.2) * (1.0 + 0.22 * math.sin(ang * 3 + ph))
                    c = _mix(c, col, 1 - _ss(pr * 0.8, pr * 1.05, d))
            elif kind == "dots":
                for (ps, py, pz) in pt[2]:
                    if ps == side:
                        c = _mix(c, col, 1 - _ss(pt[3] * 0.6, pt[3], math.hypot(yr - py, (zr - pz) * (H / L))))
        c = _mix(c_belly, c, _ss(-0.34, -0.06, zr))                           # soft pale belly
        if sheen is not None:
            c = _mix(c, sheen, 0.35 * math.exp(-((zr - 0.05) / 0.12) ** 2) * (1 - _ss(0.3, 0.45, abs(yr))))   # lateral shimmer
        # gill cover: a soft curved shadow that follows the body, a lighter cheek in front of it
        gy = 0.215 + 0.02 * math.cos(min(1.2, abs(zr) / 0.3 * 1.15))
        if abs(zr) < 0.36:
            fade = 1 - _ss(0.22, 0.36, abs(zr))
            c = [x * (1 - 0.13 * fade * math.exp(-((yr - gy) / 0.012) ** 2)) for x in c]
            c = _mix(c, [min(1.0, x * 1.1) for x in c], fade * _ss(gy, gy + 0.03, yr) * (1 - _ss(gy + 0.07, gy + 0.14, yr)))
        k = 0.93 + 0.1 * _ss(-0.5, 0.45, yr)                                  # a little brighter toward the head
        nose = _ss(0.4, 0.5, yr)
        c = _mix(c, [min(1.0, x * 1.08) for x in c], nose * 0.5)
        return [x * k for x in c]

    m.add(bm, body, mat=body_mat, smooth=True, sharp=80, surf="scales", paint=paint)
    body_bm = bm

    def surface_x(y, z, side):
        best, bd = None, 1e9
        for v in body_bm.verts:
            if (v.co.x >= 0) == (side > 0):
                d = (v.co.y - y) ** 2 + (v.co.z - z) ** 2
                if d < bd:
                    bd, best = d, v
        return best.co.copy(), best.normal.copy()

    body_bm.normal_update()
    for (gcol, rad, cs) in glow_dots:                 # rare fish: softly glowing scales sitting on the skin
        for (sd, py, pz) in cs:
            co, nr = surface_x(py * L, zc + pz * H, sd)
            g = sphere(L * rad * 0.55, 10, 6, scale=(1, 1, 0.22))
            q = Vector((0, 0, 1)).rotation_difference(nr if nr.length > 0.1 else Vector((sd, 0, 0)))
            bmesh.ops.transform(g, matrix=q.to_matrix().to_4x4(), verts=g.verts)
            xf(g, loc=tuple(co))
            m.add(g, gcol, mat="glow", grad=False)
    if scutes:  # sturgeon: rounded bony plates along the back and the flank
        for k in range(9):
            y = -L * 0.36 + k * L * 0.085
            co, nr = surface_x(y, zc + H, 1)
            m.add(sphere(H * 0.075, 10, 6, loc=(0, y, co.z - H * 0.02), scale=(0.75, 1.25, 0.55)), scutes, mat="gloss")
        for sd in (-1, 1):
            for k in range(8):
                y = -L * 0.32 + k * L * 0.09
                co, nr = surface_x(y, zc + H * 0.02, sd)
                m.add(sphere(H * 0.05, 8, 5, loc=tuple(co), scale=(0.4, 1.2, 0.8)), scutes, mat="gloss")
    nose_y = L * 0.5
    tail_y = -L * 0.5
    c_fin = _pc(fin)
    lift = 0.25 if fin_mat in ("shine", "glow") else 0.5        # glowing fins: keep their colour so they don't blow out to white
    c_edge = _mix(c_fin, [1.0, 1.0, 1.0], lift)
    mx_ = max(c_edge)
    c_edge = [min(1.0, mx_ - (mx_ - x) * 1.25) for x in c_edge]    # a touch more saturated at the rim: reads as light through the fin
    # tail fin
    if tail == "fork":
        pts = [(0, 0.07), (-0.2, 0.3), (-0.46, 0.56), (-0.5, 0.46), (-0.3, 0.12), (-0.24, 0.0), (-0.3, -0.12), (-0.5, -0.46), (-0.46, -0.56), (-0.2, -0.3), (0, -0.07)]
    elif tail == "round":
        pts = [(0, 0.07), (-0.2, 0.36), (-0.36, 0.44), (-0.46, 0.26), (-0.48, 0.0), (-0.46, -0.26), (-0.36, -0.44), (-0.2, -0.36), (0, -0.07)]
    else:  # flowing veil (koi, rare fish)
        pts = [(0, 0.07), (-0.25, 0.42), (-0.55, 0.7), (-0.82, 0.62), (-0.66, 0.3), (-0.5, 0.06), (-0.62, -0.2), (-0.86, -0.5), (-0.6, -0.66), (-0.26, -0.4), (0, -0.07)]
    s = H * 0.95
    tf, tp = fin_mesh([(x * s, y * s) for x, y in pts], (0.04 * s, 0.0), W * 0.05 + 0.012, c_fin, c_edge,
                      wave=(0.03 if tail == "flow" else 0.012) * s, rot=(90, 0, 90), loc=(0, tail_y + L * 0.06, zc))
    m.add(tf, fin, mat=fin_mat, smooth=True, sharp=80, paint=tp)
    # dorsal fin
    dl = L * dorsal_len
    if dorsal == "spiky":
        dpts = [(0, 0), (dl * 0.06, H * 0.3), (dl * 0.2, H * 0.4), (dl * 0.32, H * 0.3), (dl * 0.45, H * 0.38), (dl * 0.58, H * 0.27), (dl * 0.72, H * 0.32), (dl * 0.9, H * 0.14), (dl, 0)]
    elif dorsal == "sail":
        dpts = [(0, 0), (dl * 0.05, H * 0.45), (dl * 0.25, H * 0.62), (dl * 0.5, H * 0.55), (dl * 0.8, H * 0.34), (dl * 1.05, H * 0.2), (dl, 0)]
    else:
        dpts = [(0, 0), (dl * 0.1, H * 0.26), (dl * 0.3, H * 0.38), (dl * 0.6, H * 0.3), (dl * 0.88, H * 0.12), (dl, 0)]
    co, nr = surface_x(L * 0.2 - dl * 0.5, zc + H, 1)
    df, dp = fin_mesh([(-x, y) for x, y in dpts], (-dl * 0.5, 0.0), 0.014 + W * 0.03, c_fin, c_edge, wave=0.006,
                      rot=(90, 0, 90), loc=(0, L * 0.2, co.z - H * 0.05))
    m.add(df, fin, mat=fin_mat, smooth=True, sharp=80, paint=dp)
    # pectoral fins (sweep back and down) + pelvic and anal fins
    for sx in (-1, 1):
        co, nr = surface_x(L * 0.2, zc - H * 0.12, sx)
        pf, pp = fin_mesh([(0, 0.02), (sx * H * 0.1, -H * 0.12), (sx * H * 0.16, -H * 0.34), (sx * H * 0.06, -H * 0.42), (-sx * H * 0.03, -H * 0.2), (-sx * H * 0.02, 0.0)],
                          (0.0, 0.0), 0.012, c_fin, c_edge, wave=0.004, rot=(-25, sx * 50, sx * 20), loc=(co.x * 0.96, L * 0.2, co.z))
        m.add(pf, fin, mat=fin_mat, smooth=True, sharp=80, paint=pp)
    for (yy, sc) in ((-L * 0.02, 1.0), (-L * 0.24, 0.8)):
        co, nr = surface_x(yy, zc - H, 1)
        vf, vp = fin_mesh([(0, 0), (-H * 0.1 * sc, -H * 0.2 * sc), (-H * 0.3 * sc, -H * 0.26 * sc), (-H * 0.36 * sc, -H * 0.12 * sc), (-H * 0.22 * sc, 0)],
                          (-H * 0.1 * sc, 0.0), 0.012, c_fin, c_edge, wave=0.004, rot=(90, 0, 90), loc=(0, yy, co.z + H * 0.04))
        m.add(vf, fin, mat=fin_mat, smooth=True, sharp=80, paint=vp)
    # eyes: big, glossy, with an iris ring and a catch-light, seated on the head surface
    er = H * 0.13
    for sx in (-1, 1):
        co, nr = surface_x(L * 0.34, zc + H * 0.1, sx)
        ex = co.x - sx * er * 0.45
        m.add(sphere(er, 16, 10, loc=(ex, L * 0.34, zc + H * 0.1), scale=(0.62, 1, 1)), "white", mat="gloss", grad=False)
        m.add(sphere(er * 0.74, 16, 10, loc=(ex + sx * er * 0.2, L * 0.343, zc + H * 0.1), scale=(0.6, 1, 1)), "fish_iris", mat="gloss", grad=False)
        m.add(sphere(er * 0.5, 14, 8, loc=(ex + sx * er * 0.34, L * 0.345, zc + H * 0.1), scale=(0.55, 1, 1)), "eye", mat="gloss", grad=False)
        m.add(sphere(er * 0.2, 8, 6, loc=(ex + sx * er * 0.56, L * 0.36, zc + H * 0.155)), "eye_hi", mat="glow", grad=False)
    # gill cover: painted into the body (soft shadow line + lighter cheek), so the fish reads as one piece
    if snout:
        sn = lathe([(H * 0.13, 0), (H * 0.11, L * snout * 0.5), (H * 0.06, L * snout * 0.9), (0, L * snout)], 14, rot=(-90, 0, 0), loc=(0, nose_y - L * 0.06, zc - H * 0.02))
        for v in sn.verts:
            v.co.z = zc - H * 0.02 + (v.co.z - (zc - H * 0.02)) * 0.6
        m.add(sn, body, mat=body_mat, sharp=80, surf="scales")
    if lips:
        m.add(sphere(H * 0.1, 14, 8, loc=(0, nose_y - L * 0.012, zc - H * 0.05), scale=(1.25, 0.7, 0.75)), lips, mat="gloss")
    if whiskers:
        for sx in (-1, 1):
            m.add(tube([(sx * H * 0.06, nose_y - L * 0.03, zc - H * 0.1), (sx * H * 0.16, nose_y - L * 0.015, zc - H * 0.18), (sx * H * 0.24, nose_y - L * 0.03, zc - H * 0.27),
                        (sx * H * 0.27, nose_y - L * 0.07, zc - H * 0.34)], radii=[H * 0.024, H * 0.019, H * 0.013, H * 0.006], segs=8), fin)
    return m


def bobber():
    m = Model("bobber")
    m.add(sphere(0.1, 12, 6, loc=(0, 0, 0.1)), "red_paint", mat="gloss")
    top = split_pred(m.parts[0]["bm"], lambda c: c.z > 0.1)
    m.add(top, "white", mat="gloss")
    m.add(cyl(0.104, 0.104, 0.02, segs=12, loc=(0, 0, 0.09)), "black")
    m.add(cyl(0.015, 0.01, 0.14, segs=6, loc=(0, 0, 0.19)), "red_paint")
    m.add(cyl(0.012, 0.012, 0.05, segs=6, loc=(0, 0, -0.04)), "black")
    return m


FISH = {
    "minnow": lambda: fish("minnow", 0.38, 0.12, 0.5, "minnow", "fish_belly", "fin_grey",
                           [("back", "sturgeon", 0.22), ("stripe", "fish_silver", 0.03, 0.09)], tail="fork", sheen=_pc("white")),
    "trout": lambda: fish("trout", 0.72, 0.2, 0.45, "trout", "fish_belly", "fin",
                          [("back", "leaf_dark", 0.24), ("stripe", "trout_pink", -0.02, 0.12), ("dots", "elder_bark", 5, 16, 0.016)], tail="round"),
    "bass": lambda: fish("bass", 0.78, 0.3, 0.42, "bass", "fish_belly", "bass_dark",
                         [("back", "bass_dark", 0.3), ("bars", "bass_dark", 5)], tail="round", dorsal="spiky", lips="bass_dark"),
    "carp": lambda: fish("carp", 0.85, 0.32, 0.45, "carp", "sand", "carp_dark",
                         [("back", "carp_dark", 0.2)], tail="fork", whiskers=True, dorsal_len=0.6, sheen=_pc("gold_hi")),
    "salmon": lambda: fish("salmon", 0.95, 0.26, 0.42, "salmon", "fish_belly", "fin_grey",
                           [("back", "iron_dark", 0.26), ("stripe", "salmon_red", -0.06, 0.15), ("dots", "iron_dark", 3, 12, 0.014)], tail="fork", sheen=_pc("white")),
    # rare: tricolour koi with a long veil tail and gold-dust scales
    "koi": lambda: fish("koi", 0.8, 0.26, 0.46, "koi_white", "koi_white", "fin_koi",
                        [("patches", "koi_orange", 4, 5), ("patches", "koi_black", 11, 3), ("dots", "gold_hi", 21, 7, 0.03, "glow")], tail="flow", whiskers=True,
                        dorsal_len=0.55, sheen=_pc("white")),
    "perch": lambda: fish("perch", 0.5, 0.2, 0.5, "perch", "fish_belly", "fin_red",
                          [("back", "leaf_dark", 0.3), ("bars", "perch_bar", 6)], tail="fork", dorsal="spiky"),
    "catfish": lambda: fish("catfish", 0.9, 0.24, 0.75, "catfish", "sand", "catfish",
                            [("back", "elder_bark", 0.16), ("dots", "elder_bark", 8, 10, 0.03)], tail="round", whiskers=True, lips="elder_bark", dorsal_len=0.25),
    # rare: armoured sturgeon, pearl plates along the back and flank, long snout and barbels
    "sturgeon": lambda: fish("sturgeon", 1.15, 0.24, 0.55, "sturgeon", "fish_belly", "fin_grey",
                             [("back", "iron_dark", 0.2), ("stripe", "fish_silver", -0.05, 0.07)], tail="fork", whiskers=True, scutes="pearl", snout=0.13, dorsal_len=0.2,
                             sheen=_pc("star_blue")),
    # rare: moonfish, pale shimmering body with glowing moon-spots and glowing veil fins
    "moonfish": lambda: fish("moonfish", 0.6, 0.38, 0.4, "moonfish", "fish_belly", "fin_moon",
                             [("back", "starsteel", 0.3), ("dots", "star_blue", 7, 11, 0.06, "glow")], tail="flow", dorsal="sail", body_mat="shine", fin_mat="shine",
                             sheen=_pc("white")),
    # rare: sunscale, molten gold gradient with glowing sun-scales and a sail fin
    "sunscale": lambda: fish("sunscale", 0.7, 0.3, 0.45, "sunscale", "gold_hi", "fin_red",
                             [("back", "koi_orange", 0.22), ("dots", "gold_hi", 9, 9, 0.06, "glow")], tail="flow", dorsal="sail", body_mat="shine", fin_mat="shine",
                             sheen=_pc("gold_hi")),
}

if __name__ == "__main__":
    for k, fn in FISH.items():
        export(fn(), "fish/" + k)
    export(bobber(), "fish/bobber")
