"""Crops: <crop>_stage0..3.glb (sprout, young, growing, ripe) + <crop>_item.glb.
Stage models stand on the soil (origin at base centre, y=0 = top of the tilled soil). They fit inside
a 2 m farm tile (footprint <= ~1.4 m). Items are pickup-size produce resting on the ground."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *


def mound(m, r=0.26, h=0.07):
    m.add(lathe([(0, 0), (r, 0), (r * 0.82, h * 0.55), (r * 0.45, h * 0.95), (0, h)], 10), "soil_dark", sharp=60)


def rosette(m, rnd, n, length, width, pitch, col, z=0.03, bend=20, fold=0.3, jit=0.2, yaw0=0, segs=4, r0=0.0, lw=None):
    for i in range(n):
        yaw = yaw0 + 360 * i / n + rnd.uniform(-15, 15)
        L = length * rnd.uniform(1 - jit, 1 + jit * 0.5)
        p = pitch + rnd.uniform(-8, 8)
        ox = -math.sin(math.radians(yaw)) * r0
        oy = math.cos(math.radians(yaw)) * r0
        m.add(leaf(L, width * rnd.uniform(0.9, 1.1), 0.02, segs=segs, bend=bend, fold=fold,
                   rot=(p, 0, yaw), loc=(ox, oy, z)), col)


def strap(m, rnd, n, length, width, pitch_lo, pitch_hi, col, z=0.02, bend=-25, spread=360, yaw0=0, segs=5, thick=0.02):
    """Long grass-like blades (corn, wheat, onion-ish)."""
    for i in range(n):
        yaw = yaw0 + spread * (i / max(1, n)) + rnd.uniform(-20, 20)
        p = rnd.uniform(pitch_lo, pitch_hi)
        L = length * rnd.uniform(0.8, 1.1)
        bm = leaf(L, width, thick, segs=segs, bend=0, fold=0.15)
        # droop toward the tip
        for v in bm.verts:
            t = v.co.y / L
            v.co.z += bend / 100.0 * L * t * t
        xf(bm, rot=(p, 0, yaw), loc=(0, 0, z))
        m.add(bm, col)


def stem(m, pts, r0, r1, col="stem", segs=6):
    radii = [r0 + (r1 - r0) * i / (len(pts) - 1) for i in range(len(pts))]
    m.add(tube(pts, radii=radii, segs=segs), col)


def flower(m, loc, r=0.05, petal="flower_white", centre="flower_yellow", n=5, rot=(0, 0, 0)):
    for i in range(n):
        a = 360 * i / n
        p = leaf(r, r * 0.8, 0.01, segs=2, bend=0, fold=0.1, rot=(10, 0, a))
        m.add(xf(p, rot=rot, loc=loc), petal, grad=False)
    m.add(xf(sphere(r * 0.35, 6, 3, scale=(1, 1, 0.6)), rot=rot, loc=loc), centre, grad=False)


def ribbed_ball(r, ribs=8, depth=0.08, segs=16, rings=8, squash=0.8, loc=(0, 0, 0), rot=(0, 0, 0), top_dent=0.25):
    bm = sphere(r, segs, rings)
    for v in bm.verts:
        a = math.atan2(v.co.y, v.co.x)
        k = 1 - depth * (1 - math.cos(ribs * a)) / 2
        v.co.x *= k
        v.co.y *= k
        v.co.z *= squash
        # dent the top and bottom poles
        if abs(v.co.z) > r * squash * 0.85:
            v.co.z *= 1 - top_dent * 0.3
    xf(bm, loc=(0, 0, r * squash * 0.97))
    return xf(bm, loc=loc, rot=rot)


# ================================================================== CARROT
def carrot_root(length=0.5, r=0.1, curve=0.03):
    prof = [(0.0, 0.0), (r * 0.12, 0.02), (r * 0.35, length * 0.25), (r * 0.62, length * 0.55), (r * 0.82, length * 0.8),
            (r * 0.97, length * 0.93), (r, length * 0.97), (r * 0.7, length * 1.0), (0, length * 1.01)]
    bm = lathe(prof, 10)
    for v in bm.verts:  # little grooves
        t = v.co.z / length
        if 0.2 < t < 0.9:
            k = 1 - 0.06 * (math.sin(t * 40) > 0.6)
            v.co.x *= k
            v.co.y *= k
        v.co.x += curve * (1 - t) ** 2
    return bm


def carrot_tops(m, rnd, n, L, z, col="leaf"):
    """Feathery fronds: arching stems with pairs of narrow leaflets."""
    for i in range(n):
        yaw = 360 * i / n + rnd.uniform(-20, 20)
        p = rnd.uniform(58, 80)
        l = L * rnd.uniform(0.8, 1.1)
        fwd = Vector((-math.sin(math.radians(yaw)), math.cos(math.radians(yaw)), 0))
        pts = []
        for k in range(5):
            t = k / 4
            h = math.sin(math.radians(p)) * l * t - 0.25 * l * t * t
            pts.append(Vector((0, 0, z)) + fwd * (math.cos(math.radians(p)) * l * t + 0.15 * l * t * t) + Vector((0, 0, h)))
        stem(m, pts, 0.017, 0.007, "stem", segs=5)
        for k in range(1, 5):
            base = pts[k]
            s_ = 1.0 - 0.18 * k
            for side in ((-1, 1) if k < 4 else (0,)):
                lyaw = yaw + side * 55
                m.add(leaf(l * 0.3 * s_, l * 0.11 * s_, 0.012, 2, bend=-5, fold=0.25,
                           rot=(p - 40 * (k / 4), 0, lyaw), loc=base), col)


def carrot(stage):
    m = Model(f"carrot_stage{stage}")
    rnd = random.Random(10 + stage)
    mound(m)
    if stage == 0:
        rosette(m, rnd, 3, 0.15, 0.05, 55, "leaf_light", z=0.05, bend=10)
        stem(m, [(0, 0, 0.03), (0, 0, 0.1)], 0.012, 0.01)
    elif stage == 1:
        carrot_tops(m, rnd, 4, 0.32, 0.05, "leaf_light")
    elif stage == 2:
        carrot_tops(m, rnd, 6, 0.5, 0.06)
        m.add(cyl(0.055, 0.05, 0.05, segs=10, loc=(0, 0, 0.02)), "carrot")
    else:
        carrot_tops(m, rnd, 8, 0.62, 0.12, "leaf_dark")
        b = carrot_root(0.5, 0.13, 0)
        for v in b.verts:
            v.co.z = max(v.co.z, 0.3)
        xf(b, loc=(0, 0, -0.36))
        m.add(b, "carrot", grad_range=(-0.4, 0.14))
    return m


def carrot_item():
    m = Model("carrot_item")
    rnd = random.Random(3)
    b = carrot_root(0.6, 0.11, 0.04)
    m.add(b, "carrot", grad_range=(-0.1, 0.62))
    carrot_tops(m, rnd, 4, 0.3, 0.6, "leaf")
    m_rot(m, (0, 78, 15), (0.0, 0, 0.11))
    return m


def m_rot(m, rot, loc):
    """Rotate every part of a model (used to lay items down)."""
    for p in m.parts:
        xf(p["bm"], rot=rot, loc=loc)
        if p["gr"] is None:
            pass
    # gradients use world z after rotation - fine for items


# ================================================================== TOMATO
def tomato_fruit(r=0.09, col="tomato", loc=(0, 0, 0)):
    m_parts = []
    bm = ribbed_ball(r, ribs=6, depth=0.05, segs=24, rings=12, squash=0.85)
    xf(bm, loc=loc)
    m_parts.append((bm, col))
    star = []
    for i in range(10):
        a = 2 * math.pi * i / 10
        rr = r * (0.55 if i % 2 == 0 else 0.2)
        star.append((rr * math.cos(a), rr * math.sin(a)))
    m_parts.append((flat_shape(star, 0.015, loc=(loc[0], loc[1], loc[2] + r * 1.62)), "leaf_dark"))
    m_parts.append((cyl(0.012, 0.01, 0.05, segs=5, loc=(loc[0], loc[1], loc[2] + r * 1.62)), "stem"))
    return m_parts


def stake(m, h, x=0.0, y=-0.18):
    m.add(box(0.06, 0.06, h, bevel=0.012, seg=1, loc=(x, y, 0), base=True), "wood_light")
    m.add(lathe([(0.042, h), (0.0, h + 0.05)], 4, phase=math.pi / 4, loc=(x, y, 0)), "wood_light")
    for z in (h * 0.35, h * 0.7):
        m.add(cyl(0.05, 0.05, 0.025, segs=6, loc=(x, y, z)), "rope")


def tomato(stage):
    m = Model(f"tomato_stage{stage}")
    rnd = random.Random(20 + stage)
    mound(m)
    if stage == 0:
        stem(m, [(0, 0, 0.03), (0, 0, 0.14)], 0.014, 0.011)
        rosette(m, rnd, 2, 0.12, 0.06, 30, "leaf_light", z=0.13, bend=10)
        return m
    H = [0, 0.5, 0.95, 1.15][stage]
    stake(m, H + 0.1)
    pts = [(0, 0, 0.03), (0.03, 0.02, H * 0.35), (-0.02, -0.04, H * 0.7), (0.0, -0.08, H)]
    stem(m, pts, 0.03, 0.016)
    nl = [0, 6, 10, 12][stage]
    for i in range(nl):
        t = (i + 1) / (nl + 1)
        z = H * (0.15 + 0.8 * t)
        yaw = i * 137.5 + rnd.uniform(-10, 10)
        L = 0.28 * (1.25 - t * 0.5) * (0.8 if stage == 1 else 1.0)
        m.add(leaf(L, L * 0.75, 0.02, segs=4, bend=-15, fold=0.35, rot=(18, 0, yaw), loc=(0, -0.04 * t, z)), "leaf" if stage < 3 else "leaf_dark")
        m.add(leaf(L * 0.5, L * 0.4, 0.015, segs=3, bend=-10, fold=0.3, rot=(25, 0, yaw + 40), loc=(0, -0.04 * t, z)), "leaf")
    if stage == 2:
        for (x, y, z) in ((0.2, 0.1, 0.55), (-0.18, 0.12, 0.75)):
            for bm, c in tomato_fruit(0.06, "leaf_light", (x, y, z)):
                m.add(bm, c)
        for (x, y, z) in ((0.15, -0.15, 0.85), (-0.16, -0.05, 0.5), (0.05, 0.18, 0.9)):
            flower(m, (x, y, z), 0.045, "flower_yellow", "cloth_yellow", rot=(70, 0, rnd.uniform(0, 360)))
    if stage == 3:
        spots = [(0.22, 0.08, 0.45), (0.17, 0.2, 0.58), (-0.2, 0.15, 0.7), (-0.24, -0.02, 0.52), (0.12, -0.22, 0.85), (0.24, -0.05, 0.92), (-0.1, 0.22, 0.98)]
        for i, (x, y, z) in enumerate(spots):
            for bm, c in tomato_fruit(0.085 if i % 3 else 0.095, "tomato", (x, y, z - 0.08)):
                m.add(bm, c)
    return m


def tomato_item():
    m = Model("tomato_item")
    for bm, c in tomato_fruit(0.17, "tomato", (0, 0, 0)):
        m.add(bm, c)
    m.add(leaf(0.12, 0.07, 0.012, 3, bend=10, fold=0.2, rot=(20, 0, 30), loc=(0, 0, 0.3)), "leaf")
    return m


# ================================================================== POTATO
def potato_lump(s=0.12, seed=1):
    rnd = random.Random(seed)
    bm = ico(1.0, 1)
    for v in bm.verts:
        v.co *= 1 + rnd.uniform(-0.06, 0.06)
    xf(bm, scale=(s * 1.35, s, s * 0.85))
    xf(bm, loc=(0, 0, s * 0.8))
    return bm


def potato_eyes(m, s, loc, rnd):
    for i in range(4):
        a = rnd.uniform(0, 6.28)
        zz = rnd.uniform(0.6, 1.3) * s
        x = math.cos(a) * s * 1.25
        y = math.sin(a) * s * 0.9
        m.add(sphere(s * 0.07, 5, 3, loc=(loc[0] + x * 0.97, loc[1] + y * 0.97, loc[2] + zz)), "potato" if False else "burlap_dark", grad=False)


def potato(stage):
    m = Model(f"potato_stage{stage}")
    rnd = random.Random(30 + stage)
    mound(m, 0.3 if stage > 1 else 0.26)
    if stage == 0:
        rosette(m, rnd, 3, 0.13, 0.08, 40, "leaf_light", z=0.06, bend=10)
        return m
    n = [0, 6, 11, 14][stage]
    L = [0, 0.3, 0.42, 0.48][stage]
    # layered bushy rosette: stems with clustered leaves
    for i in range(n):
        yaw = i * 137.5
        p = 40 + 30 * ((i * 7) % 3) / 2 + rnd.uniform(-5, 5)
        l = L * rnd.uniform(0.85, 1.1)
        d = (-math.sin(math.radians(yaw)) * math.cos(math.radians(p)), math.cos(math.radians(yaw)) * math.cos(math.radians(p)), math.sin(math.radians(p)))
        end = (d[0] * l * 0.5, d[1] * l * 0.5, 0.05 + d[2] * l * 0.5)
        stem(m, [(0, 0, 0.05), end], 0.018, 0.012)
        col = "leaf" if stage < 3 else ("leaf_dark" if i % 3 else "leaf_yellow")
        m.add(leaf(l * 0.6, l * 0.42, 0.018, 4, bend=-5, fold=0.35, rot=(p - 30, 0, yaw), loc=end), col)
        m.add(leaf(l * 0.38, l * 0.26, 0.015, 3, bend=-5, fold=0.3, rot=(p - 20, 0, yaw + 50), loc=(end[0] * 0.75, end[1] * 0.75, end[2] * 0.8)), col)
    if stage == 2:
        for k in range(5):
            a = k * 72 + 20
            r = 0.12
            flower(m, (math.cos(math.radians(a)) * r, math.sin(math.radians(a)) * r, 0.42 + 0.04 * (k % 2)), 0.05,
                   "flower_purple" if k % 2 else "flower_white", "flower_yellow")
    if stage == 3:
        for k, (x, y, s) in enumerate(((0.26, 0.12, 0.1), (-0.2, 0.22, 0.085), (0.05, -0.3, 0.09))):
            bm = potato_lump(s, 40 + k)
            xf(bm, rot=(0, 0, k * 60), loc=(x, y, -s * 0.5))
            m.add(bm, "potato", grad_range=(-0.05, 0.15))
    return m


def potato_item():
    m = Model("potato_item")
    rnd = random.Random(7)
    s = 0.16
    m.add(potato_lump(s, 9), "potato")
    potato_eyes(m, s * 0.95, (0, 0, -0.02), rnd)
    return m


# ================================================================== WHEAT
def wheat_head(m, base, d, L=0.22, col="wheat", awns=True):
    """Grain head: bumpy spindle (lathe) aligned to direction d."""
    d = Vector(d).normalized()
    r = 0.05
    prof = [(0, 0)]
    nb = 5
    for k in range(nb):
        t0 = (k + 0.15) / nb
        t1 = (k + 0.65) / nb
        w = r * (1 - 0.45 * k / nb)
        prof += [(w * 0.75, L * t0), (w, L * t1)]
    prof += [(r * 0.35, L * 1.0), (0, L * 1.12)]
    bm = lathe(prof, 6)
    q = Vector((0, 0, 1)).rotation_difference(d)
    bmesh.ops.transform(bm, matrix=q.to_matrix().to_4x4(), verts=bm.verts)
    xf(bm, loc=base)
    m.add(bm, col, sharp=25)


def wheat_plant(m, rnd, n, H, col_stalk, col_head, heads=True, droop=0.0):
    for i in range(n):
        a = 2 * math.pi * i / n + rnd.uniform(-0.3, 0.3)
        r = 0.05 + rnd.uniform(0, 0.13) if i else 0.0
        bx, by = math.cos(a) * r, math.sin(a) * r
        h = H * rnd.uniform(0.85, 1.05)
        lean = (math.cos(a) * 0.1 * h, math.sin(a) * 0.1 * h)
        top = (bx + lean[0], by + lean[1], h)
        mid = (bx + lean[0] * 0.4, by + lean[1] * 0.4, h * 0.5)
        stem(m, [(bx, by, 0.02), mid, top], 0.018, 0.011, col_stalk, segs=5)
        # a blade leaf on each stalk
        m.add(leaf(h * 0.4, 0.06, 0.012, 4, bend=-20, fold=0.1, rot=(55, 0, math.degrees(a) - 90 + rnd.uniform(-30, 30)), loc=(bx, by, h * 0.25)), col_stalk)
        if heads:
            d = Vector((lean[0] + math.cos(a) * droop, lean[1] + math.sin(a) * droop, h * 0.5)).normalized()
            wheat_head(m, top, d, 0.24, col_head)


def wheat(stage):
    m = Model(f"wheat_stage{stage}")
    rnd = random.Random(40 + stage)
    mound(m, 0.3)
    if stage == 0:
        strap(m, rnd, 4, 0.18, 0.04, 60, 80, "leaf_light", bend=-10, z=0.05)
    elif stage == 1:
        strap(m, rnd, 9, 0.42, 0.05, 55, 80, "grass", bend=-25, z=0.04)
    elif stage == 2:
        strap(m, rnd, 6, 0.4, 0.05, 45, 70, "grass", bend=-25, z=0.04)
        wheat_plant(m, rnd, 9, 0.75, "grass", "leaf_light")
    else:
        strap(m, rnd, 5, 0.35, 0.05, 40, 60, "wheat_stalk", bend=-30, z=0.04)
        wheat_plant(m, rnd, 11, 0.95, "wheat_stalk", "wheat", droop=0.12)
    return m


def wheat_item():
    m = Model("wheat_item")
    rnd = random.Random(5)
    for i in range(5):
        a = (i - 2) * 7
        L = 0.62 + rnd.uniform(-0.04, 0.04)
        d = Vector((math.sin(math.radians(a)), 0, math.cos(math.radians(a))))
        base = Vector((0, (i % 2) * 0.03 - 0.015, 0))
        stem(m, [base, base + d * L], 0.016, 0.013, "wheat_stalk", 5)
        wheat_head(m, base + d * L, d, 0.22, "wheat")
    m.add(cyl(0.065, 0.065, 0.05, segs=8, loc=(0, 0, 0.2)), "rope")
    m_rot(m, (0, 75, 0), (-0.05, 0, 0.07))
    return m


# ================================================================== PUMPKIN
def pumpkin_fruit(m, r, col="pumpkin", loc=(0, 0, 0), stem_col="wood"):
    m.add(ribbed_ball(r, ribs=8, depth=0.12, segs=16, rings=8, squash=0.78, loc=loc), col)
    sz = loc[2] + r * 0.78 * 1.75
    m.add(tube([(loc[0], loc[1], sz - 0.03), (loc[0] + r * 0.06, loc[1], sz + r * 0.25), (loc[0] + r * 0.2, loc[1], sz + r * 0.35)],
               radii=[r * 0.11, r * 0.08, r * 0.06], segs=6), stem_col)


def pumpkin_leaves(m, rnd, n, L, pitch=12, z=0.04, col="leaf"):
    for i in range(n):
        yaw = 360 * i / n + rnd.uniform(-20, 20)
        l = L * rnd.uniform(0.85, 1.1)
        d = (-math.sin(math.radians(yaw)), math.cos(math.radians(yaw)))
        end = (d[0] * l * 0.6, d[1] * l * 0.6, z + l * 0.25)
        stem(m, [(0, 0, z), (d[0] * l * 0.3, d[1] * l * 0.3, z + l * 0.25), end], 0.02, 0.014)
        m.add(leaf(l * 0.8, l * 0.85, 0.02, 4, bend=-15, fold=0.45, rot=(pitch, 0, yaw), loc=(end[0], end[1], end[2] - 0.03)), col)


def pumpkin(stage):
    m = Model(f"pumpkin_stage{stage}")
    rnd = random.Random(50 + stage)
    mound(m, 0.3)
    if stage == 0:
        stem(m, [(0, 0, 0.03), (0, 0, 0.14)], 0.02, 0.016)
        for yaw in (0, 180):
            m.add(leaf(0.17, 0.15, 0.018, 3, bend=5, fold=0.2, rot=(25, 0, yaw), loc=(0, 0, 0.14)), "leaf_light")
    elif stage == 1:
        pumpkin_leaves(m, rnd, 3, 0.35, col="leaf")
        # a curly tendril
        m.add(tube([(0, 0, 0.05), (0.2, 0.05, 0.06), (0.3, 0.18, 0.1), (0.24, 0.24, 0.14)], radius=0.01, segs=4), "stem")
    elif stage == 2:
        pumpkin_leaves(m, rnd, 5, 0.48)
        pumpkin_fruit(m, 0.12, "leaf_light", (0.28, 0.25, 0.0), "stem")
        flower(m, (-0.3, 0.25, 0.25), 0.09, "flower_yellow", "cloth_yellow", n=5, rot=(-30, 0, 0))
    else:
        pumpkin_leaves(m, rnd, 6, 0.52, pitch=18, col="leaf_dark")
        pumpkin_fruit(m, 0.36, "pumpkin", (0.0, 0.2, -0.02))
    return m


def pumpkin_item():
    m = Model("pumpkin_item")
    pumpkin_fruit(m, 0.26, "pumpkin")
    m.add(leaf(0.16, 0.14, 0.012, 3, bend=10, fold=0.3, rot=(15, 0, 110), loc=(0.02, 0, 0.46)), "leaf")
    return m


# ================================================================== STRAWBERRY
def berry(m, s=0.07, loc=(0, 0, 0), col="strawberry", hang=True, seeds=False):
    big = s > 0.1      # the bag/icon berry: a properly round, plump heart shape
    if big:
        prof = []
        for i in range(33):
            t = i / 32
            rr = s * 1.08 * (math.sin(math.pi * t ** 0.58) ** 0.8) * (0.5 + 0.5 * t)
            prof.append((0.0 if i in (0, 32) else rr, s * 1.5 * t))
        bm = lathe(prof, 48)
    else:
        prof = [(0, 0), (s * 0.35, s * 0.15), (s * 0.75, s * 0.6), (s * 0.95, s * 1.05), (s * 0.8, s * 1.35), (s * 0.4, s * 1.5), (0, s * 1.52)]
        bm = lathe(prof, 12)
    if hang:
        xf(bm, loc=(0, 0, -s * 1.5))
    xf(bm, loc=loc)
    m.add(bm, col, mat="gloss" if big else "matte", sharp=89.0 if big else 40.0)
    top = (loc[0], loc[1], loc[2] if hang else loc[2] + s * 1.5)
    if big:      # leafy cap: two rings of soft curved sepals + a little stalk
        for i in range(7):
            m.add(leaf(s * 0.62, s * 0.36, 0.01, 6, bend=-55, fold=0.1, rot=(-4, 0, i * 360 / 7), loc=top), "leaf_dark", sharp=85.0)
        for i in range(5):
            m.add(leaf(s * 0.36, s * 0.24, 0.01, 5, bend=-20, fold=0.1, rot=(4, 0, i * 72 + 30), loc=top), "leaf", sharp=85.0)
        m.add(tube([top, (top[0] + s * 0.05, top[1], top[2] + s * 0.25), (top[0] + s * 0.16, top[1], top[2] + s * 0.4)], radius=s * 0.05, segs=6), "stem")
    else:
        for i in range(5):
            m.add(leaf(s * 0.7, s * 0.4, 0.008, 2, bend=0, fold=0.1, rot=(-10, 0, i * 72), loc=top), "leaf_dark", grad=False)
    if seeds:
        for k in range(22 if big else 14):
            t = (0.16 + 0.72 * ((k * 0.618) % 1)) if big else (0.2 + 0.7 * ((k * 0.37) % 1))
            a = k * 2.4
            rr = s * (0.35 + 0.6 * math.sin(math.pi * t * 0.75)) * 0.98
            if big:
                rr = s * 1.08 * (math.sin(math.pi * t ** 0.58) ** 0.8) * (0.5 + 0.5 * t) * 0.985
            z = (loc[2] - s * 1.5 if hang else loc[2]) + s * 1.5 * t
            m.add(sphere(s * (0.035 if big else 0.06), 6, 4, loc=(loc[0] + rr * math.cos(a), loc[1] + rr * math.sin(a), z), scale=(1, 1, 1.5)), "strawberry_seed" if big else "seedling", grad=False)   # small soft dimples


def trifoliate(m, base, yaw, L, pitch, col):
    d = Vector((-math.sin(math.radians(yaw)) * math.cos(math.radians(pitch)), math.cos(math.radians(yaw)) * math.cos(math.radians(pitch)), math.sin(math.radians(pitch))))
    end = Vector(base) + d * L
    stem(m, [base, Vector(base) + d * L * 0.5 + Vector((0, 0, 0.03)), end], 0.012, 0.009)
    for dy in (-45, 0, 45):
        m.add(leaf(L * 0.5, L * 0.38, 0.012, 3, bend=-5, fold=0.35, rot=(pitch - 45, 0, yaw + dy), loc=end), col)


def strawberry(stage):
    m = Model(f"strawberry_stage{stage}")
    rnd = random.Random(60 + stage)
    mound(m)
    if stage == 0:
        trifoliate(m, (0, 0, 0.04), 20, 0.17, 60, "leaf_light")
        trifoliate(m, (0, 0, 0.04), 200, 0.12, 50, "leaf_light")
        return m
    n = [0, 4, 7, 8][stage]
    L = [0, 0.25, 0.34, 0.38][stage]
    for i in range(n):
        trifoliate(m, (0, 0, 0.04), i * 360 / n + rnd.uniform(-15, 15), L * rnd.uniform(0.85, 1.1), rnd.uniform(35, 60), "leaf" if stage < 3 else "leaf_dark")
    if stage == 2:
        for k in range(4):
            a = math.radians(k * 90 + 45)
            flower(m, (math.cos(a) * 0.22, math.sin(a) * 0.22, 0.22), 0.05, "flower_white", "flower_yellow", rot=(-25, 0, 0))
        berry(m, 0.04, (0.25, 0.0, 0.14), "leaf_light")
    if stage == 3:
        for k in range(6):
            a = math.radians(k * 60 + 20)
            r = 0.26 + 0.04 * (k % 2)
            x, y = math.cos(a) * r, math.sin(a) * r
            z = 0.16 + 0.03 * (k % 3)
            stem(m, [(x * 0.4, y * 0.4, 0.06), (x * 0.8, y * 0.8, z + 0.06), (x, y, z)], 0.008, 0.007)
            berry(m, 0.07, (x, y, z), "strawberry")
    return m


def strawberry_item():
    m = Model("strawberry_item")
    berry(m, 0.16, (0, 0, 0), "strawberry", hang=False, seeds=True)
    for p in m.parts:
        xf(p["bm"], rot=(180, 0, 0), loc=(0, 0, 0.25))
    m_rot(m, (0, 70, 0), (0, 0, 0.02))
    return m


# ================================================================== CORN
def corn_cob(m, L=0.3, r=0.065, loc=(0, 0, 0), rot=(0, 0, 0), husk=True, kernels="corn", open_husk=False):
    prof = [(0, 0), (r * 0.7, 0.01), (r, L * 0.15), (r * 1.02, L * 0.5), (r * 0.85, L * 0.85), (r * 0.45, L * 0.98), (0, L)]
    bm = lathe(prof, 12)
    # kernel bumps: alternate ring offsets
    for v in bm.verts:
        z = v.co.z / L
        a = math.atan2(v.co.y, v.co.x)
        if 0.05 < z < 0.95:
            k = 1 + 0.06 * math.cos(6 * a + (math.pi if int(z * 8) % 2 else 0))
            v.co.x *= k
            v.co.y *= k
    xf(bm, rot=rot, loc=loc)
    m.add(bm, kernels, sharp=30)
    if husk:
        for i in range(4 if not open_husk else 3):
            yaw = i * (90 if not open_husk else 120)
            hl = leaf(L * (0.85 if not open_husk else 0.7), r * (2.2 if not open_husk else 2.6), 0.015, 4, bend=0 if not open_husk else -20, fold=0.5)
            if not open_husk:
                xf(hl, rot=(82, 0, yaw), loc=(-math.sin(math.radians(yaw)) * r * 0.6, math.cos(math.radians(yaw)) * r * 0.6, 0.0))
            else:
                # peeled: start near base pointing backwards & outwards
                xf(hl, rot=(-120, 0, yaw), loc=(-math.sin(math.radians(yaw)) * r * 0.8, math.cos(math.radians(yaw)) * r * 0.8, L * 0.2))
            xf(hl, rot=rot, loc=loc)
            m.add(hl, "corn_husk")


def corn_stalk(m, rnd, H, n_leaves, cobs=0, tassel=False, offset=(0, 0), col="leaf"):
    ox, oy = offset
    stem(m, [(ox, oy, 0.0), (ox + 0.01, oy, H * 0.5), (ox, oy + 0.01, H)], 0.05, 0.022, "stem", segs=7)
    for i in range(n_leaves):
        t = (i + 0.5) / n_leaves
        z = H * (0.08 + 0.75 * t)
        yaw = i * 160 + rnd.uniform(-20, 20)
        L = H * (0.55 - 0.2 * t) + 0.15
        bm = leaf(L, 0.13, 0.015, 6, bend=0, fold=0.2)
        for v in bm.verts:
            tt = v.co.y / L
            v.co.z += -0.45 * L * tt * tt
        xf(bm, rot=(62, 0, yaw), loc=(ox, oy, z))
        m.add(bm, col)
    for c in range(cobs):
        yaw = 70 + c * 180
        z = H * (0.45 + 0.12 * c)
        corn_cob(m, 0.32, 0.065, (ox - math.sin(math.radians(yaw)) * 0.05, oy + math.cos(math.radians(yaw)) * 0.05, z),
                 rot=(-25, 0, yaw), husk=True)
        # golden silk tip
        tip_dir = Vector((-math.sin(math.radians(yaw)) * math.sin(math.radians(25)), math.cos(math.radians(yaw)) * math.sin(math.radians(25)), math.cos(math.radians(25))))
        base = Vector((ox, oy, z)) + Vector((-math.sin(math.radians(yaw)) * 0.05, math.cos(math.radians(yaw)) * 0.05, 0)) + tip_dir * 0.3
        m.add(tube([base, base + tip_dir * 0.06 + Vector((0, 0, 0.02)), base + tip_dir * 0.1 + Vector((0, 0, -0.03))], radii=[0.025, 0.018, 0.006], segs=5), "wheat")
        # kernels peek out of the top of the husk
        m.add(sphere(0.045, 8, 4, loc=base - tip_dir * 0.04, scale=(1, 1, 1.3)), "corn")
    if tassel:
        for k in range(5):
            a = k * 72
            m.add(tube([(ox, oy, H), (ox - math.sin(math.radians(a)) * 0.08, oy + math.cos(math.radians(a)) * 0.08, H + 0.16),
                        (ox - math.sin(math.radians(a)) * 0.16, oy + math.cos(math.radians(a)) * 0.16, H + 0.1)], radius=0.012, segs=4), "wheat_stalk")
        m.add(cyl(0.02, 0.008, 0.22, segs=5, loc=(ox, oy, H)), "wheat_stalk")


def corn(stage):
    m = Model(f"corn_stage{stage}")
    rnd = random.Random(70 + stage)
    mound(m, 0.3)
    if stage == 0:
        strap(m, rnd, 3, 0.2, 0.06, 55, 75, "leaf_light", bend=-15, z=0.05)
        stem(m, [(0, 0, 0.03), (0, 0, 0.09)], 0.02, 0.015)
    elif stage == 1:
        corn_stalk(m, rnd, 0.35, 4, col="leaf_light")
    elif stage == 2:
        corn_stalk(m, rnd, 1.1, 6, offset=(0.0, 0.0))
    else:
        corn_stalk(m, rnd, 1.75, 8, cobs=2, tassel=True, col="leaf")
    return m


def corn_item():
    m = Model("corn_item")
    corn_cob(m, 0.5, 0.1, (0, 0, 0), husk=True, open_husk=True)
    m_rot(m, (0, 80, 0), (-0.22, 0, 0.12))
    return m


# ================================================================== ONION
def onion_bulb(m, s=0.12, loc=(0, 0, 0), col="onion_purple", neck=True):
    prof = [(0, 0), (s * 0.35, s * 0.05), (s * 0.85, s * 0.35), (s * 1.0, s * 0.75), (s * 0.85, s * 1.15), (s * 0.45, s * 1.45),
            (s * 0.2, s * 1.65), (0, s * 1.75)]
    bm = lathe(prof, 12)
    xf(bm, loc=loc)
    m.add(bm, col, sharp=35)
    # roots
    for k in range(5):
        a = k * 72
        m.add(tube([(loc[0], loc[1], loc[2] + 0.01), (loc[0] - math.sin(math.radians(a)) * s * 0.3, loc[1] + math.cos(math.radians(a)) * s * 0.3, loc[2] - s * 0.15)], radius=s * 0.04, segs=3), "mush_stem")


def onion_leaves(m, rnd, n, L, z=0.05, col="leaf", flop=0.3):
    for i in range(n):
        yaw = 360 * i / n + rnd.uniform(-20, 20)
        d = Vector((-math.sin(math.radians(yaw)), math.cos(math.radians(yaw)), 0))
        l = L * rnd.uniform(0.8, 1.1)
        lean = rnd.uniform(0.1, 0.3) + (flop if i % 3 == 0 else 0)
        pts = []
        for k in range(5):
            t = k / 4
            pts.append(Vector((0, 0, z)) + d * (lean * l * t * t + 0.02) + Vector((0, 0, l * t * (1 - (flop * 0.6 if i % 3 == 0 else 0) * t * t))))
        m.add(tube(pts, radii=[0.03, 0.027, 0.022, 0.015, 0.004], segs=6), col)


def onion(stage):
    m = Model(f"onion_stage{stage}")
    rnd = random.Random(80 + stage)
    mound(m)
    if stage == 0:
        onion_leaves(m, rnd, 2, 0.15, col="leaf_light", flop=0)
    elif stage == 1:
        onion_leaves(m, rnd, 4, 0.35, col="leaf", flop=0.1)
    elif stage == 2:
        onion_leaves(m, rnd, 6, 0.55, flop=0.3)
        onion_bulb(m, 0.07, (0, 0, -0.03))
    else:
        onion_leaves(m, rnd, 6, 0.6, col="leaf_dark", flop=0.6)
        onion_bulb(m, 0.15, (0, 0, -0.06))
    return m


def onion_item():
    m = Model("onion_item")
    onion_bulb(m, 0.17, (0, 0, 0.02))
    # dried leaf stubs
    m.add(tube([(0, 0, 0.3), (0.02, 0, 0.36), (0.06, 0.0, 0.4)], radii=[0.03, 0.02, 0.012], segs=5), "onion_skin")
    return m


CROPS = {"carrot": (carrot, carrot_item), "tomato": (tomato, tomato_item), "potato": (potato, potato_item),
         "wheat": (wheat, wheat_item), "pumpkin": (pumpkin, pumpkin_item), "strawberry": (strawberry, strawberry_item),
         "corn": (corn, corn_item), "onion": (onion, onion_item)}

if __name__ == "__main__":
    only = sys.argv[1:] or list(CROPS)
    for c in only:
        st, it = CROPS[c]
        for s in range(4):
            export(st(s), f"crops/{c}_stage{s}")
        export(it(), f"crops/{c}_item")
