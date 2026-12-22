"""Tools: axe, pickaxe, hoe, watering_can, fishing_rod, bug_net, hammer, + seed_bag.
Origin at the grip (where the hand closes), shaft along +Z (glTF +Y). Heads point toward -X
(like KayKit's axe_1handed)."""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *


def handle(m, length, r=0.06, bottom=-0.18, wrap=True, col="wood", knob=True):
    """Tapered wooden shaft from z=bottom to z=bottom+length, with leather wrap at the grip."""
    bm = cyl(r * 1.05, r * 0.92, length, segs=10, loc=(0, 0, bottom))
    m.add(bm, col, grad_range=(bottom, bottom + length))
    if knob:
        m.add(lathe([(0, bottom - 0.05), (r * 1.25, bottom - 0.04), (r * 1.4, bottom + 0.0), (r * 1.1, bottom + 0.04)], 8), "wood_dark")
    if wrap:
        # leather strap spiralling round the grip, with a tied-off end
        pts = []
        turns, z0, z1 = 4.6, -0.15, 0.17
        for i in range(40):
            t = i / 39
            a = t * turns * 2 * math.pi
            pts.append((math.cos(a) * r * 1.08, math.sin(a) * r * 1.08, z0 + (z1 - z0) * t))
        strap = tube(pts, radius=r * 0.44, segs=6)
        for v in strap.verts:  # flatten the strap against the handle
            d = Vector((v.co.x, v.co.y, 0))
            if d.length > 1e-6:
                v.co.x, v.co.y = (d.normalized() * (r * 1.06 + (d.length - r * 1.08) * 0.3))[:2]
        m.add(strap, "cloth_red", surf="leather", sharp=60)
        m.add(cyl(r * 1.16, r * 1.16, 0.035, segs=10, bevel=0.01, loc=(0, 0, z1 - 0.005)), "cloth_red", surf="leather")
        m.add(cyl(r * 1.16, r * 1.16, 0.035, segs=10, bevel=0.01, loc=(0, 0, z0 - 0.03)), "cloth_red", surf="leather")


def axe():
    m = Model("axe")
    handle(m, 1.15)
    top = 0.97
    # head block around the shaft
    m.add(box(0.2, 0.17, 0.24, bevel=0.035, loc=(0, 0, top - 0.04)), "iron_dark", mat="metal")
    # blade: flared wedge toward -X
    pts = [(0.0, -0.1), (-0.22, -0.13), (-0.4, -0.22), (-0.45, -0.08), (-0.46, 0.08), (-0.42, 0.22), (-0.24, 0.15), (0.0, 0.1)]
    bl = flat_shape(pts, thick=0.11, rot=(90, 0, 0), loc=(-0.06, 0, top - 0.04))
    # thin the cutting edge
    for v in bl.verts:
        t = max(0.0, min(1.0, (-v.co.x - 0.1) / 0.36))
        v.co.y *= 1.0 - 0.7 * t
    m.add(bevel_all(bl, 0.012, 1, angle=30), "iron", mat="metal")
    # bright edge strip
    edge = [(-0.43, -0.2), (-0.49, -0.08), (-0.5, 0.08), (-0.46, 0.21), (-0.415, 0.19), (-0.445, 0.07), (-0.44, -0.07), (-0.39, -0.17)]
    m.add(flat_shape(edge, thick=0.035, rot=(90, 0, 0), loc=(0, 0, top - 0.04)), "steel_hi", mat="metal", grad=False)
    # poll (back of head)
    m.add(box(0.1, 0.11, 0.13, bevel=0.025, loc=(0.11, 0, top - 0.04)), "iron_dark", mat="metal")
    m.add(cyl(0.05, 0.04, 0.06, segs=8, loc=(0, 0, top + 0.07)), "wood_dark")
    return m


def pickaxe():
    m = Model("pickaxe")
    handle(m, 1.2)
    top = 1.0
    # curved pick: tube arc across X, tapering to points
    pts, radii = [], []
    n = 9
    for i in range(n):
        t = i / (n - 1)
        x = -0.55 + 1.1 * t
        z = top - 0.16 * (2 * t - 1) ** 2 + 0.02
        pts.append((x, 0, z))
        radii.append(0.07 * (1 - abs(2 * t - 1) ** 1.6) + 0.012)
    tb = tube(pts, radii=radii, segs=6)
    for v in tb.verts:
        v.co.y *= 0.85
    m.add(tb, "iron", mat="metal", sharp=35)
    for sx in (-1, 1):
        tip = []
        for i in range(3):
            t = i / 2
            x = sx * (0.42 + 0.14 * t)
            z = top - 0.16 * (0.42 + 0.14 * t) ** 2 * 3.3 + 0.02
            tip.append((x, 0, z))
        m.add(tube(tip, radii=[0.037, 0.025, 0.006], segs=6), "steel_hi", mat="metal")
    m.add(box(0.15, 0.15, 0.2, bevel=0.035, loc=(0, 0, top - 0.02)), "iron_dark", mat="metal")
    for z in (top - 0.1, top + 0.06):
        m.add(cyl(0.085, 0.085, 0.025, segs=8, loc=(0, 0, z)), "brass", mat="metal")
    return m


def hoe():
    m = Model("hoe")
    handle(m, 1.4, r=0.055)
    top = 1.22
    m.add(cyl(0.055, 0.05, 0.14, segs=8, bevel=0.01, loc=(0, 0, top - 0.06)), "iron_dark", mat="metal")
    # neck bending toward -X then down
    neck = tube([(0, 0, top + 0.04), (-0.12, 0, top + 0.08), (-0.22, 0, top + 0.02)], radii=[0.035, 0.032, 0.03], segs=6)
    m.add(neck, "iron_dark", mat="metal")
    # blade: wide flat plate hanging down, facing -X
    bl = box(0.04, 0.36, 0.26, bevel=0.015, loc=(-0.24, 0, top - 0.1))
    for v in bl.verts:  # slight taper toward cutting edge
        if v.co.z < top - 0.15:
            v.co.x = -0.24 + (v.co.x + 0.24) * 0.5
            v.co.y *= 1.08
    m.add(bl, "iron", mat="metal")
    m.add(box(0.03, 0.39, 0.05, bevel=0.01, loc=(-0.24, 0, top - 0.215)), "steel_hi", mat="metal", grad=False)
    return m


def watering_can():
    """Held by the top handle: origin at the middle of the handle bar, can body below (-Z)."""
    m = Model("watering_can")
    body_top = -0.13
    h = 0.42
    zb = body_top - h
    m.add(lathe([(0, zb), (0.24, zb), (0.27, zb + 0.03), (0.28, zb + 0.08), (0.28, zb + 0.34), (0.26, zb + h), (0.2, zb + h + 0.03), (0, zb + h + 0.035)], 24), "green_paint", mat="gloss")
    # rolled rim round the fill opening, rivets down the back seam, a little brass maker's badge
    m.add(tube([(0.2 * math.cos(a), 0.2 * math.sin(a), zb + h + 0.035) for a in [2 * math.pi * i / 20 for i in range(21)]], radius=0.022, segs=6, closed_ends=False), "copper", mat="metal")
    for i in range(6):
        m.add(sphere(0.016, 6, 4, loc=(0.283 * math.cos(0.5), 0.283 * math.sin(0.5), zb + 0.1 + i * 0.045)), "copper", mat="metal", grad=False)
    # rims (metal bands)
    for z in (zb + 0.06, zb + 0.36):
        m.add(cyl(0.29, 0.29, 0.035, segs=24, bevel=0.01, loc=(0, 0, z)), "copper", mat="metal")
    # top handle arc (the grip) along Y through origin
    arc = []
    for i in range(9):
        a = math.pi * i / 8
        arc.append((0.0, -0.22 * math.cos(a), body_top + 0.02 + 0.15 * math.sin(a)))
    m.add(tube(arc, radius=0.035, segs=6), "copper", mat="metal")
    # spout toward -X
    sp = tube([(-0.22, 0, zb + 0.1), (-0.38, 0, zb + 0.24), (-0.52, 0, zb + 0.42)], radii=[0.06, 0.045, 0.035], segs=8)
    m.add(sp, "green_paint", mat="gloss")
    m.add(lathe([(0.03, 0), (0.06, 0.03), (0.085, 0.08), (0.0, 0.085)], 14, rot=(0, -50, 0), loc=(-0.53, 0, zb + 0.43)), "copper", mat="metal")
    # rose: sprinkler holes on the face
    for i in range(7):
        a = 2 * math.pi * i / 6
        rr = 0.0 if i == 6 else 0.048
        hole = sphere(0.011, 6, 3, loc=(rr * math.cos(a), rr * math.sin(a), 0.087), scale=(1, 1, 0.4))
        xf(hole, rot=(0, -50, 0), loc=(-0.53, 0, zb + 0.43))
        m.add(hole, "iron_dark", mat="metal", grad=False)
    # back handle
    bh = tube([(0.26, 0, zb + 0.08), (0.38, 0, zb + 0.18), (0.38, 0, zb + 0.3), (0.26, 0, zb + 0.37)], radius=0.03, segs=6)
    m.add(bh, "copper", mat="metal")
    # leaf decal
    m.add(leaf(0.16, 0.09, 0.012, segs=4, bend=0, fold=0.0, rot=(90, 0, 20), loc=(0.02, 0.278, zb + 0.15)), "leaf_light", grad=False)
    return m


def fishing_rod():
    m = Model("fishing_rod")
    # cork grip
    m.add(cyl(0.078, 0.066, 0.44, segs=14, bevel=0.022, loc=(0, 0, -0.21)), "wood_light")
    for z in (-0.12, -0.02, 0.08):       # cork grip rings
        m.add(cyl(0.08, 0.08, 0.018, segs=14, loc=(0, 0, z)), "wood_dark")
    m.add(cyl(0.05, 0.05, 0.1, segs=10, bevel=0.01, loc=(0, 0, 0.2)), "brass", mat="metal")      # reel seat
    m.add(lathe([(0, -0.26), (0.055, -0.26), (0.06, -0.22), (0.05, -0.2)], 10), "wood_dark")
    # rod: long tapered, bamboo-ish segments
    L = 2.3
    m.add(cyl(0.042, 0.016, L, segs=8, loc=(0, 0, 0.2)), "wood", grad_range=(0.2, 0.2 + L))
    for k in range(5):
        z = 0.5 + k * 0.42
        r = 0.042 - (0.026 * (z - 0.2) / L)
        m.add(cyl(r + 0.008, r + 0.008, 0.03, segs=8, loc=(0, 0, z)), "wood_dark")
    # reel on -X side
    m.add(cyl(0.135, 0.135, 0.075, segs=18, bevel=0.016, rot=(0, 90, 0), loc=(-0.07, 0, 0.32)), "copper", mat="metal")
    m.add(tube([(-0.115, 0, 0.32), (-0.15, 0.0, 0.32), (-0.15, 0.09, 0.32), (-0.19, 0.09, 0.32)], radius=0.012, segs=6), "iron_dark", mat="metal")   # crank
    # line: from the reel through the guides to the tip, then a short drop with a little red float
    m.add(tube([(-0.07, 0, 0.45), (-0.075, 0, 0.8), (-0.075, 0, 1.35), (-0.07, 0, 1.9), (-0.06, 0, 2.45), (-0.02, 0, 2.5), (-0.05, 0, 2.3)], radius=0.004, segs=4), "white", grad=False)
    m.add(sphere(0.035, 10, 6, loc=(-0.05, 0, 2.27), scale=(1, 1, 1.3)), "red_paint", mat="gloss")
    m.add(sphere(0.03, 10, 6, loc=(-0.05, 0, 2.235), scale=(1, 1, 0.9)), "white", mat="gloss")
    m.add(cyl(0.06, 0.06, 0.075, segs=10, rot=(0, 90, 0), loc=(-0.065, 0, 0.32)), "brass", mat="metal")
    m.add(box(0.06, 0.02, 0.02, loc=(-0.13, 0.05, 0.32)), "iron_dark", mat="metal")
    m.add(sphere(0.022, 8, 4, loc=(-0.16, 0.05, 0.32)), "wood_dark")
    m.add(box(0.06, 0.03, 0.04, loc=(-0.04, 0, 0.32)), "iron_dark", mat="metal")
    # guides (little rings) on -X side
    for k, z in enumerate((0.8, 1.35, 1.9, 2.45)):
        r = 0.042 - k * 0.004
        ring = []
        for i in range(9):
            a = 2 * math.pi * i / 8
            ring.append((-0.06 + r * math.cos(a), 0, z + r * math.sin(a)))
        m.add(tube(ring, radius=0.009, segs=5, closed_ends=False), "brass", mat="metal")
        m.add(cyl(0.03, 0.03, 0.05, segs=8, loc=(0, 0, z - 0.025)), "red_paint")     # thread wrap under each guide
    m.add(sphere(0.02, 8, 4, loc=(0, 0, 0.2 + L)), "red_paint")
    return m


def bug_net():
    m = Model("bug_net")
    handle(m, 1.35, r=0.055)
    top = 1.17
    R = 0.3
    cz = top + R + 0.02
    # hoop in the XZ plane? -> hoop in XZ plane facing Y for a broad swing
    ring = []
    for i in range(17):
        a = 2 * math.pi * i / 16
        ring.append((R * math.sin(a), 0, cz - R * math.cos(a)))
    m.add(tube(ring, radius=0.022, segs=6, closed_ends=False), "brass", mat="metal")
    m.add(cyl(0.05, 0.05, 0.08, segs=8, loc=(0, 0, top - 0.06)), "brass", mat="metal")
    # net: cone bag hanging toward +Y... use lathe around Y
    prof = [(R * 0.98, 0.0), (R * 0.95, 0.12), (R * 0.82, 0.26), (R * 0.58, 0.4), (R * 0.3, 0.5), (0.0, 0.54)]
    net = lathe(prof, 16, rot=(-90, 0, 0), loc=(0, 0, cz))
    # droop the bag downward
    for v in net.verts:
        t = max(0.0, v.co.y) / 0.54
        v.co.z -= 0.18 * t * t
    bmesh.ops.solidify(net, geom=net.faces[:], thickness=0.012)
    m.add(net, "cloth_cream", grad=True)
    # mesh pattern rings
    for t in (0.18, 0.36):
        rr = R * (0.95 - t * 1.1)
        ring = []
        for i in range(17):
            a = 2 * math.pi * i / 16
            ring.append((rr * math.sin(a) * 1.02, 0.54 * t * 1.0 + 0.04, cz - rr * math.cos(a) * 1.02 - 0.18 * (t + 0.07) ** 2))
        m.add(tube(ring, radius=0.008, segs=4, closed_ends=False), "wood_light")
    return m


def hammer():
    m = Model("hammer")
    handle(m, 0.8, r=0.06)
    top = 0.64
    m.add(box(0.36, 0.15, 0.15, bevel=0.035, loc=(0, 0, top)), "iron_dark", mat="metal")
    # striking faces
    m.add(cyl(0.085, 0.09, 0.07, segs=10, bevel=0.018, rot=(0, -90, 0), loc=(-0.17, 0, top)), "iron", mat="metal")
    m.add(cyl(0.07, 0.075, 0.06, segs=10, bevel=0.015, rot=(0, 90, 0), loc=(0.17, 0, top)), "iron", mat="metal")
    m.add(box(0.12, 0.16, 0.05, bevel=0.012, loc=(0, 0, top)), "brass", mat="metal")
    return m


def seed_bag(name, crop_col=None, label_col="paper"):
    """Small burlap pouch with a tied neck. Origin at base centre; used held (planting) and as seed icons."""
    m = Model(name)
    prof = [(0, 0), (0.16, 0.0), (0.22, 0.04), (0.25, 0.12), (0.24, 0.22), (0.19, 0.3), (0.1, 0.34), (0.08, 0.36),
            (0.11, 0.4), (0.15, 0.44), (0.0, 0.45)]
    bag = lathe(prof, 12)
    for v in bag.verts:  # squash front/back a bit
        v.co.y *= 0.82
    m.add(bag, "burlap")
    m.add(cyl(0.09, 0.09, 0.035, segs=10, loc=(0, 0, 0.34)), "rope")
    # bow
    m.add(tube([(0.06, -0.06, 0.36), (0.14, -0.1, 0.33), (0.15, -0.12, 0.27)], radius=0.016, segs=5), "rope")
    if crop_col:
        # label on the front (+Y) with a crop-coloured seed icon
        m.add(box(0.22, 0.03, 0.15, bevel=0.012, loc=(0, 0.205, 0.17), rot=(-6, 0, 0)), label_col, grad=False)
        m.add(sphere(0.045, 8, 4, loc=(0, 0.225, 0.17), scale=(1, 0.5, 1.15)), crop_col)
        m.add(leaf(0.06, 0.04, 0.01, 3, bend=0, fold=0, rot=(90, 0, 0), loc=(0.0, 0.23, 0.2)), "leaf", grad=False)
    return m


SEED_COL = {"carrot": "carrot", "tomato": "tomato", "potato": "potato", "wheat": "wheat", "pumpkin": "pumpkin",
            "strawberry": "strawberry", "corn": "corn", "onion": "onion_purple"}

TIERS = ["worn", "copper", "iron", "gold", "starsteel"]
TIER_SWAP = {
    "worn": {"cloth_red": "burlap_dark"},
    "copper": {"iron": "copper", "iron_dark": "copper_dark", "steel_hi": "gold_hi", "cloth_red": "carrot",
               "green_paint": "copper", "brass": "carrot", "copper": "copper_dark"},
    "iron": {"iron": "iron", "iron_dark": "sturgeon", "steel_hi": "steel_hi", "cloth_red": "cloth_blue",
             "green_paint": "blue_paint", "copper": "iron", "brass": "iron_dark", "wood": "wood_dark"},
    "gold": {"iron": "gold", "iron_dark": "gold_dark", "steel_hi": "gold_hi", "cloth_red": "cloth_purple",
             "green_paint": "white", "copper": "gold", "brass": "gold_hi", "wood": "wood_red"},
    "starsteel": {"iron": "starsteel", "iron_dark": "jewel_violet", "steel_hi": "starglow", "cloth_red": "star_blue",
                  "green_paint": "starsteel", "copper": "starglow", "brass": "starglow", "wood": "elder_bark",
                  "wood_dark": "starsteel", "cloth_cream": "starglow"},
}
# anchor points for tier ornaments: (position, outward normal) per tool, both sides
ANCHORS = {
    "axe": [((-0.22, 0.062, 0.93), (0, 1, 0)), ((-0.22, -0.062, 0.93), (0, -1, 0))],
    "pickaxe": [((0, 0.08, 0.98), (0, 1, 0)), ((0, -0.08, 0.98), (0, -1, 0))],
    "hoe": [((-0.265, 0.0, 1.13), (-1, 0, 0)), ((-0.215, 0.0, 1.13), (1, 0, 0))],
    "watering_can": [((0, 0.285, -0.36), (0, 1, 0)), ((0, -0.285, -0.36), (0, -1, 0))],
    "fishing_rod": [((-0.1, 0.0, 0.32), (-1, 0, 0)), ((0.0, 0.07, 0.05), (0, 1, 0))],
    "bug_net": [((0, 0.05, 1.2), (0, 1, 0)), ((0, -0.05, 1.2), (0, -1, 0))],
    "hammer": [((0, 0.08, 0.64), (0, 1, 0)), ((0, -0.08, 0.64), (0, -1, 0))],
}


def orient(bm, normal, loc):
    q = Vector((0, 0, 1)).rotation_difference(Vector(normal))
    bmesh.ops.transform(bm, matrix=q.to_matrix().to_4x4(), verts=bm.verts)
    return xf(bm, loc=loc)


def filigree(m, pos, nrm, col="gold_hi"):
    """Little curled scroll-work on a surface (two mirrored spirals + bead)."""
    for side in (-1, 1):
        pts = []
        for i in range(9):
            t = i / 8
            a = t * 3.6
            r = 0.055 * (1 - t * 0.8)
            pts.append((side * (0.02 + r * math.cos(a)), r * math.sin(a) - 0.01, 0.004))
        bm = tube(pts, radius=0.008, segs=4)
        m.add(orient(bm, nrm, pos), col, mat="metal", grad=False)
    m.add(orient(sphere(0.016, 6, 4), nrm, pos), col, mat="metal", grad=False)


def gem(m, pos, nrm, col, mat="shine", r=0.035):
    bm = lathe([(0, -r * 0.4), (r, 0), (r * 0.6, r * 0.5), (0, r * 0.6)], 6)
    m.add(orient(bm, nrm, pos), col, mat=mat, smooth=False, grad=False)


def tiered(fn, tier):
    m = fn()
    base = fn.__name__
    if tier != "worn":
        m.name = f"{base}_{tier}"
    sw = TIER_SWAP[tier]
    for p in m.parts:
        p["col"] = sw.get(p["col"], p["col"])
        if tier == "starsteel" and p["col"] == "starglow":
            p["mat"] = "glow"
        if tier == "starsteel" and p["col"] in ("starsteel", "jewel_violet"):
            p["mat"] = "shine"
    anchors = ANCHORS[base]
    if tier == "copper":
        for pos, nrm in anchors[:1]:
            m.add(orient(cyl(0.03, 0.03, 0.012, segs=8), nrm, pos), "gold_hi", mat="metal", grad=False)
    elif tier == "iron":
        for pos, nrm in anchors:
            m.add(orient(cyl(0.032, 0.032, 0.014, segs=6), nrm, pos), "steel_hi", mat="metal", grad=False)
    elif tier == "gold":
        for pos, nrm in anchors:
            filigree(m, pos, nrm)
            gem(m, Vector(pos) + Vector(nrm) * 0.006, nrm, "ribbon", r=0.028)
    elif tier == "starsteel":
        for pos, nrm in anchors:
            gem(m, Vector(pos) + Vector(nrm) * 0.004, nrm, "crystal", mat="glow", r=0.04)
        # a floating star shard near the head
        top = max((v.co for p in m.parts for v in p["bm"].verts), key=lambda c: c.z)
        st = lathe([(0, -0.05), (0.03, 0), (0, 0.05)], 4)
        m.add(xf(st, loc=(top.x, top.y, top.z + 0.08)), "starglow", mat="glow", smooth=False, grad=False)
    return m


TIERED_TOOLS = ("axe", "pickaxe", "hoe", "watering_can", "fishing_rod", "bug_net")

if __name__ == "__main__":
    build_palette_png()
    fns = {f.__name__: f for f in (axe, pickaxe, hoe, watering_can, fishing_rod, bug_net, hammer)}
    for name, fn in fns.items():
        export(tiered(fn, "worn"), "tools/" + name)
        if name in TIERED_TOOLS:
            for tier in TIERS[1:]:
                export(tiered(fn, tier), f"tools/{name}_{tier}")
    export(seed_bag("seed_bag", "leaf_dark"), "farm/seed_bag")
    for c, col in SEED_COL.items():
        export(seed_bag("seed_" + c, col), "farm/seed_" + c)
