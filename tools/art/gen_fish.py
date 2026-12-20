"""Fish: minnow, trout, bass, carp, salmon, koi + bobber. Upright swimming pose, head toward Blender +Y
(Godot -Z), belly resting at y=0, origin under the body centre."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *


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


def fish(name, L, H, W, body, belly, fin, patterns=(), tail="fork", dorsal="round", lips=None, whiskers=False, dorsal_len=0.45,
         body_mat="matte", scutes=None, snout=0.0):
    """L length, H body height, W body width."""
    m = Model(name)
    W *= 1.3
    # profile along the body axis (t: 0 = tail end, 1 = nose)
    prof = [(0.0, 0.0), (0.12, 0.02), (0.22, 0.06), (0.42, 0.25), (0.5, 0.45), (0.48, 0.62), (0.42, 0.75), (0.32, 0.86),
            (0.18, 0.95), (0.0, 1.0)]
    bm = lathe([(r * L, t * L) for r, t in prof], 14, phase=math.pi / 14)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > L * 0.12], cuts=1)
    xf(bm, rot=(-90, 0, 0))  # +Z -> +Y
    for v in bm.verts:
        v.co.x *= W * H / L
        v.co.z *= H / L
        # slightly flatter belly, rounder back
        if v.co.z < 0:
            v.co.z *= 0.85
    xf(bm, loc=(0, -L * 0.5, H * 0.5 * 0.85))
    zc = H * 0.5 * 0.85
    # belly (light underside)
    bel = split_pred(bm, lambda c: c.z < zc - H * 0.12)
    for pat in patterns:
        kind, col = pat[0], pat[1]
        if kind == "stripe":       # lateral line band
            band = split_pred(bm, lambda c, z0=pat[2], w=pat[3]: abs(c.z - (zc + z0 * H)) < w * H and abs(c.y) < L * 0.42)
            if band:
                m.add(band, col, smooth=False)
        elif kind == "back":       # darker back
            band = split_pred(bm, lambda c, z0=pat[2]: c.z > zc + z0 * H)
            if band:
                m.add(band, col, smooth=False)
        elif kind == "patches":    # koi blobs
            rnd = random.Random(pat[2])
            centres = [Vector((0, rnd.uniform(-0.35, 0.35) * L, zc + rnd.uniform(-0.1, 0.4) * H)) for _ in range(pat[3])]
            band = split_pred(bm, lambda c: any(((c - cc) * Vector((0, 1, 1.3))).length < L * 0.15 for cc in centres) and c.z > zc - H * 0.1)
            if band:
                m.add(band, col, smooth=False)
        elif kind == "dots":       # small spots, optional material (moonfish glow)
            rnd = random.Random(pat[2])
            rad = pat[4]
            centres = [Vector((0, rnd.uniform(-0.38, 0.32) * L, zc + rnd.uniform(-0.15, 0.4) * H)) for _ in range(pat[3])]
            band = split_pred(bm, lambda c: any(((c - cc) * Vector((0, 1, 1.0))).length < L * rad for cc in centres) and c.z > zc - H * 0.2)
            if band:
                m.add(band, col, mat=pat[5] if len(pat) > 5 else "matte", smooth=False)
        elif kind == "bars":       # vertical bars (bass-like)
            band = split_pred(bm, lambda c, n_=pat[2]: (math.sin((c.y / L) * math.pi * n_) > 0.55) and c.z > zc - H * 0.05 and abs(c.y) < L * 0.38)
            if band:
                m.add(band, col, smooth=False)
    m.add(bm, body, mat=body_mat, smooth=True, sharp=70)
    if scutes:  # bony plates along the back (sturgeon)
        for k in range(7):
            y = -L * 0.35 + k * L * 0.1
            m.add(lathe([(0.0, 0), (H * 0.09, 0.0), (0, H * 0.12)], 4, loc=(0, y, zc + H * 0.45 * (1 - abs(y / L) * 0.9))), scutes, smooth=False)
    if bel:
        m.add(bel, belly, smooth=True, sharp=70)
    nose_y = L * 0.5
    tail_y = -L * 0.5
    # tail fin
    if tail == "fork":
        pts = [(0, 0), (-0.32, 0.5), (-0.42, 0.42), (-0.22, 0.0), (-0.42, -0.42), (-0.32, -0.5)]
    elif tail == "round":
        pts = [(0, 0.05), (-0.28, 0.45), (-0.4, 0.28), (-0.43, 0.0), (-0.4, -0.28), (-0.28, -0.45), (0, -0.05)]
    else:  # flowing (koi)
        pts = [(0, 0.05), (-0.3, 0.55), (-0.55, 0.5), (-0.42, 0.1), (-0.5, -0.05), (-0.55, -0.45), (-0.3, -0.5), (0, -0.05)]
    s = H * 0.9
    tf = flat_shape([(x * s, y * s) for x, y in pts], W * 0.08 + 0.01, rot=(90, 0, 90), loc=(0, tail_y + L * 0.04, zc))
    m.add(tf, fin, smooth=False, grad_range=(zc - s * 0.5, zc + s * 0.5))
    # dorsal fin
    dl = L * dorsal_len
    if dorsal == "spiky":
        dpts = [(0, 0), (dl * 0.1, H * 0.32), (dl * 0.25, H * 0.24), (dl * 0.4, H * 0.34), (dl * 0.55, H * 0.24), (dl * 0.7, H * 0.3), (dl, 0)]
    else:
        dpts = [(0, 0), (dl * 0.15, H * 0.3), (dl * 0.45, H * 0.36), (dl, 0)]
    m.add(flat_shape([(-x, y) for x, y in dpts], 0.02 + W * 0.04, rot=(90, 0, 90), loc=(0, L * 0.2, zc + H * 0.38)), fin, smooth=False)
    # pectoral + pelvic fins
    for sx in (-1, 1):
        pf = flat_shape([(0, 0), (sx * H * 0.12, -H * 0.3), (sx * H * 0.02, -H * 0.38), (-sx * H * 0.04, -H * 0.1)], 0.015,
                        rot=(0, sx * 35, 0), loc=(sx * W * H * 0.5 * 0.85, L * 0.2, zc - H * 0.15))
        m.add(pf, fin, smooth=False)
    m.add(flat_shape([(0, 0), (-H * 0.25, -H * 0.2), (-H * 0.35, -H * 0.1), (-H * 0.15, 0)], 0.015, rot=(90, 0, 90), loc=(0, -L * 0.05, zc - H * 0.36)), fin, smooth=False)
    # eyes (big & cute) + highlight
    er = H * 0.14
    for sx in (-1, 1):
        ex = sx * W * H * 0.5 * 0.55
        m.add(sphere(er, 10, 6, loc=(ex, L * 0.33, zc + H * 0.12), scale=(0.6, 1, 1)), "white", grad=False)
        m.add(sphere(er * 0.68, 10, 6, loc=(ex + sx * er * 0.25, L * 0.34, zc + H * 0.12), scale=(0.6, 1, 1)), "eye", mat="gloss", grad=False)
        m.add(sphere(er * 0.22, 6, 4, loc=(ex + sx * er * 0.42, L * 0.36, zc + H * 0.17)), "eye_hi", grad=False)
    # gill line
    for sx in (-1, 1):
        arc = [(sx * W * H * 0.5 * 0.86 * math.cos(a * 0.6), L * 0.22 + math.sin(a) * 0.01, zc + H * 0.32 * math.sin(a)) for a in [-1.2 + 2.4 * i / 5 for i in range(6)]]
        m.add(tube(arc, radius=H * 0.014, segs=4), fin)
    if snout:
        m.add(cyl(H * 0.12, H * 0.02, L * snout, segs=6, rot=(-90, 0, 0), loc=(0, nose_y - L * 0.04, zc + H * 0.02)), body)
    if lips:
        m.add(sphere(H * 0.1, 8, 4, loc=(0, nose_y - L * 0.01, zc - H * 0.05), scale=(1.2, 0.7, 0.8)), lips)
    if whiskers:
        for sx in (-1, 1):
            m.add(tube([(sx * H * 0.06, nose_y - L * 0.03, zc - H * 0.1), (sx * H * 0.2, nose_y - L * 0.02, zc - H * 0.22), (sx * H * 0.26, nose_y - L * 0.06, zc - H * 0.32)],
                       radii=[H * 0.025, H * 0.018, H * 0.008], segs=4), fin)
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
                           [("stripe", "fish_silver", 0.05, 0.08)], tail="fork"),
    "trout": lambda: fish("trout", 0.72, 0.2, 0.45, "trout", "fish_belly", "fin",
                          [("back", "leaf_dark", 0.28), ("stripe", "trout_pink", 0.0, 0.11)], tail="round"),
    "bass": lambda: fish("bass", 0.78, 0.3, 0.42, "bass", "fish_belly", "bass_dark",
                         [("bars", "bass_dark", 5)], tail="round", dorsal="spiky", lips="bass_dark"),
    "carp": lambda: fish("carp", 0.85, 0.32, 0.45, "carp", "sand", "carp_dark",
                         [("back", "carp_dark", 0.25)], tail="fork", whiskers=True, dorsal_len=0.6),
    "salmon": lambda: fish("salmon", 0.95, 0.26, 0.42, "salmon", "fish_belly", "fin_grey",
                           [("back", "iron_dark", 0.3), ("stripe", "salmon_red", -0.05, 0.13)], tail="fork"),
    "koi": lambda: fish("koi", 0.8, 0.26, 0.46, "koi_white", "koi_white", "fin_red",
                        [("patches", "koi_orange", 4, 4), ("patches", "koi_black", 11, 2)], tail="flow", whiskers=True),
    "perch": lambda: fish("perch", 0.5, 0.2, 0.5, "perch", "fish_belly", "fin_red",
                          [("bars", "perch_bar", 6)], tail="fork", dorsal="spiky"),
    "catfish": lambda: fish("catfish", 0.9, 0.24, 0.75, "catfish", "sand", "catfish",
                            [("back", "elder_bark", 0.2)], tail="round", whiskers=True, lips="elder_bark", dorsal_len=0.25),
    "sturgeon": lambda: fish("sturgeon", 1.15, 0.24, 0.55, "sturgeon", "fish_belly", "fin_grey",
                             [("back", "iron_dark", 0.3)], tail="fork", whiskers=True, scutes="stone_light", snout=0.12, dorsal_len=0.2),
    "moonfish": lambda: fish("moonfish", 0.6, 0.38, 0.4, "moonfish", "fish_belly", "starglow",
                             [("dots", "star_blue", 7, 9, 0.06, "glow")], tail="flow", body_mat="shine"),
    "sunscale": lambda: fish("sunscale", 0.7, 0.3, 0.45, "sunscale", "gold_hi", "fin_red",
                             [("back", "koi_orange", 0.3), ("dots", "gold_hi", 9, 6, 0.07, "glow")], tail="flow", dorsal="spiky", body_mat="shine"),
}

if __name__ == "__main__":
    for k, fn in FISH.items():
        export(fn(), "fish/" + k)
    export(bobber(), "fish/bobber")
