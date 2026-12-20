"""World resource nodes: ore rocks, stone rock, berry bushes, mushrooms, flowers, herbs, fiber grass, stump.
Scaled to the KayKit adventurer (~2.3 tall). Origin at base centre."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *


def face_spots(bm, rnd, n, min_nz=-0.1, min_z=0.15):
    bm.normal_update()
    faces = [f for f in bm.faces if f.normal.z > min_nz and f.calc_center_median().z > min_z]
    rnd.shuffle(faces)
    out = []
    for f in faces:
        c = f.calc_center_median()
        if all((c - o[0]).length > 0.18 for o in out):
            out.append((c.copy(), f.normal.copy()))
        if len(out) >= n:
            break
    return out


def boulder_cluster(m, seed, col="stone", main=0.55, extra=2, spread=0.55, keep=None):
    rnd = random.Random(seed)
    parts = []
    big = rock(main, 1, 0.2, seed, scale=(1.15, 1.0, 0.95))
    parts.append(big)
    m.add(big, col, smooth=False)
    for k in range(extra):
        a = rnd.uniform(0, 2 * math.pi)
        r = main * rnd.uniform(0.38, 0.55)
        b = rock(r, 1, 0.22, seed * 10 + k, loc=(math.cos(a) * spread * main * 1.5, math.sin(a) * spread * main * 1.5, 0),
                 rot=(0, 0, rnd.uniform(0, 360)), scale=(1.1, 1, 0.85))
        parts.append(b)
        m.add(b, col, smooth=False)
    return parts


def nugget(r, seed, loc, normal, kind="chunk"):
    rnd = random.Random(seed)
    if kind == "crystal":
        h = r * rnd.uniform(2.6, 3.6)
        bm = lathe([(r * 0.8, -r), (r, 0), (r * 0.9, h * 0.75), (0, h)], 6, phase=rnd.uniform(0, 1))
    else:
        bm = rock(r, 0, 0.25, seed, flat_bottom=False, scale=(1, 1, 0.8))
    q = Vector((0, 0, 1)).rotation_difference(normal.normalized().lerp(Vector((0, 0, 1)), 0.35))
    bmesh.ops.transform(bm, matrix=q.to_matrix().to_4x4(), verts=bm.verts)
    xf(bm, loc=loc - normal * r * 0.35)
    return bm


def ore(name, col, col2, seed, n=6, kind="chunk", mat="metal", rock_col="stone_dark"):
    m = Model(name)
    rnd = random.Random(seed)
    parts = boulder_cluster(m, seed, rock_col, 0.62, 2)
    # veins: split bands of rock facets off into the ore colour
    for p_i, p in enumerate(parts[:2]):
        for b in range(2 if p_i == 0 else 1):
            nrm = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.6, 0.6))).normalized()
            cen = sum((v.co for v in p.verts), Vector()) / len(p.verts)
            off = rnd.uniform(-0.12, 0.12)
            band = split_band(p, nrm, cen, off, 0.09 if p_i == 0 else 0.07)
            if band:
                m.add(band, col2 if b else col, mat=mat, smooth=False)
    # veins: thin flattened strips across the big rock
    spots = []
    for p in parts:
        spots += face_spots(p, rnd, 5 if p is parts[0] else 2)
    rnd.shuffle(spots)
    for k, (c, nrm) in enumerate(spots[:n]):
        r = rnd.uniform(0.1, 0.15) if kind == "chunk" else rnd.uniform(0.06, 0.09)
        m.add(nugget(r, seed * 100 + k, c, nrm, kind), col if k % 3 else col2, mat=mat, smooth=False)
    return m


def crystal_node():
    m = Model("ore_crystal")
    rnd = random.Random(77)
    parts = boulder_cluster(m, 77, "stone_dark", 0.5, 2)
    # big crystal spray from the top
    top = max((v.co for v in parts[0].verts), key=lambda c: c.z)
    cols = ["crystal", "crystal_purple", "crystal_pink"]
    spray = [(0, 0, 0.42, 0.13), (0.15, 0.08, 0.32, 0.1), (-0.12, 0.1, 0.28, 0.09), (0.05, -0.15, 0.25, 0.08), (-0.16, -0.08, 0.22, 0.07)]
    for k, (dx, dy, h, r) in enumerate(spray):
        bm = lathe([(r * 0.85, -0.12), (r, 0), (r * 0.95, h * 2.0), (0, h * 2.6)], 6, phase=k * 0.4)
        tilt = Vector((dx, dy, 0.35)).normalized()
        q = Vector((0, 0, 1)).rotation_difference(tilt)
        bmesh.ops.transform(bm, matrix=q.to_matrix().to_4x4(), verts=bm.verts)
        xf(bm, loc=(top.x + dx * 0.6, top.y + dy * 0.6, top.z - 0.12))
        m.add(bm, cols[k % 3] if k else "crystal", mat="shine", smooth=False)
    for k, (c, nrm) in enumerate(face_spots(parts[1], rnd, 2) + face_spots(parts[2], rnd, 2)):
        m.add(nugget(0.06, 900 + k, c, nrm, "crystal"), cols[(k + 1) % 3], mat="shine", smooth=False)
    return m


def rock_stone():
    m = Model("rock_stone")
    rnd = random.Random(5)
    parts = boulder_cluster(m, 5, "stone", 0.6, 3)
    for k, (c, nrm) in enumerate(face_spots(parts[0], rnd, 3, min_nz=0.6)):
        m.add(rock(0.13, 0, 0.1, 50 + k, flat_bottom=False, loc=c, scale=(1.3, 1.3, 0.25)), "moss", smooth=False)
    # pebbles
    for k in range(3):
        a = rnd.uniform(0, 6.28)
        m.add(rock(0.08, 0, 0.25, 60 + k, loc=(math.cos(a) * 0.85, math.sin(a) * 0.85, 0)), "stone_light", smooth=False)
    return m


# ----------------------------------------------------------------------------- plants
def bush_body(m, seed, R=0.55, H=0.85, col="leaf_dark", col2="leaf"):
    rnd = random.Random(seed)
    blobs = [(0, 0, H * 0.45, R * 0.95)]
    for k in range(6):
        a = 2 * math.pi * k / 6 + rnd.uniform(-0.3, 0.3)
        blobs.append((math.cos(a) * R * 0.55, math.sin(a) * R * 0.55, H * rnd.uniform(0.3, 0.45), R * rnd.uniform(0.55, 0.68)))
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        blobs.append((math.cos(a) * R * 0.25, math.sin(a) * R * 0.25, H * 0.72, R * 0.55))
    out = []
    for i, (x, y, z, r) in enumerate(blobs):
        bm = rock(r, 1, 0.12, seed * 10 + i, flat_bottom=False, loc=(x, y, z), scale=(1, 1, 0.82))
        for v in bm.verts:
            v.co.z = max(v.co.z, 0.02)
        m.add(bm, col if i % 2 == 0 else col2, smooth=False, grad_range=(0, H * 1.1))
        out.append((Vector((x, y, z)), r))
    # trunk peeking out
    m.add(cyl(0.07, 0.05, 0.2, segs=6, loc=(0, 0, 0)), "bark")
    return out


def berry_bush(full=True):
    m = Model("berry_bush" if full else "berry_bush_empty")
    rnd = random.Random(11)
    blobs = bush_body(m, 11)
    if full:
        n = 0
        for (c, r) in blobs:
            for k in range(3):
                a = rnd.uniform(0, 6.28)
                el = rnd.uniform(-0.1, 0.7)
                d = Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el) * 0.82))
                p = c + d * r * 0.96
                if p.z < 0.15:
                    continue
                # 3-berry cluster
                for j in range(3):
                    off = Vector((rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), rnd.uniform(-0.04, 0.04)))
                    m.add(sphere(0.075, 6, 4, loc=p + off), "berry_blue" if (n // 3) % 3 else "berry_red", mat="gloss")
                    n += 1
                m.add(leaf(0.08, 0.05, 0.01, 2, bend=0, fold=0.2, rot=(30, 0, math.degrees(a) - 90), loc=p + Vector((0, 0, 0.05))), "leaf_light", grad=False)
    else:
        for (c, r) in blobs[1:7]:
            a = rnd.uniform(0, 6.28)
            p = c + Vector((math.cos(a), math.sin(a), 0.3)).normalized() * r * 0.95
            m.add(sphere(0.03, 6, 3, loc=p), "leaf_light", grad=False)
    return m


def mushroom(m, loc, h, r, cap="mush_red", spots=True, tilt=(0, 0), seed=0):
    rnd = random.Random(seed)
    x, y, z = loc
    stem_bm = lathe([(r * 0.42, 0), (r * 0.36, h * 0.5), (r * 0.3, h), (0, h * 1.02)], 8)
    xf(stem_bm, rot=(tilt[0], tilt[1], 0), loc=loc)
    m.add(stem_bm, "mush_stem")
    capb = lathe([(0, h * 0.85), (r * 0.6, h * 0.86), (r, h * 0.9), (r * 1.02, h * 1.02), (r * 0.85, h * 1.25), (r * 0.45, h * 1.42), (0, h * 1.47)], 12)
    xf(capb, rot=(tilt[0], tilt[1], 0), loc=loc)
    m.add(capb, cap, mat="gloss")
    if spots:
        mat = Euler((math.radians(tilt[0]), math.radians(tilt[1]), 0)).to_matrix()
        for k in range(6):
            a = k * 1.05 + rnd.uniform(-0.2, 0.2)
            el = 0.35 + 0.35 * (k % 2)
            p = Vector((math.cos(a) * r * 0.82 * math.cos(el) * 1.15, math.sin(a) * r * 0.82 * math.cos(el) * 1.15, h * 1.0 + h * 0.4 * math.sin(el)))
            nrm = Vector((math.cos(a), math.sin(a), 1.2)).normalized()
            sb = cyl(r * 0.13, r * 0.11, r * 0.05, segs=6)
            q = Vector((0, 0, 1)).rotation_difference(nrm)
            bmesh.ops.transform(sb, matrix=q.to_matrix().to_4x4(), verts=sb.verts)
            xf(sb, loc=mat @ p)
            xf(sb, loc=loc)
            m.add(sb, "spot", grad=False)


def mushroom_cluster():
    m = Model("mushroom_cluster")
    m.add(rock(0.32, 1, 0.1, 3, scale=(1.3, 1.1, 0.22)), "moss", smooth=False)
    mushroom(m, (0.02, 0.0, 0.05), 0.32, 0.2, "mush_red", True, (5, -8), 1)
    mushroom(m, (0.22, 0.12, 0.04), 0.2, 0.13, "mush_red", True, (-10, 15), 2)
    mushroom(m, (-0.2, 0.1, 0.04), 0.24, 0.14, "mush_brown", False, (12, -6), 3)
    mushroom(m, (-0.05, -0.22, 0.04), 0.14, 0.09, "mush_brown", False, (-15, -5), 4)
    rnd = random.Random(9)
    for k in range(5):
        a = rnd.uniform(0, 6.28)
        m.add(leaf(0.18, 0.05, 0.01, 3, bend=10, fold=0.2, rot=(50, 0, math.degrees(a)), loc=(math.cos(a) * 0.3, math.sin(a) * 0.25, 0.03)), "grass")
    return m


def wildflower_head(m, loc, r, petal, centre, n=5, rot=(0, 0, 0)):
    for i in range(n):
        p = leaf(r, r * 0.75, 0.012, segs=2, bend=8, fold=0.15, rot=(12, 0, 360 * i / n))
        m.add(xf(p, rot=rot, loc=loc), petal, grad=False)
    m.add(xf(sphere(r * 0.38, 6, 3, scale=(1, 1, 0.65)), rot=rot, loc=loc), centre, grad=False)


def flower_patch():
    m = Model("flower_patch")
    rnd = random.Random(21)
    cols = ["flower_pink", "flower_yellow", "flower_white", "flower_blue", "flower_purple", "flower_red"]
    m.add(rock(0.4, 1, 0.08, 7, scale=(1.2, 1.2, 0.12)), "grass", smooth=False)
    for k in range(9):
        a = k * 2.4 + rnd.uniform(-0.2, 0.2)
        r = 0.08 + 0.32 * math.sqrt((k + 0.5) / 9)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = rnd.uniform(0.25, 0.45)
        top = Vector((x + rnd.uniform(-0.04, 0.04), y + rnd.uniform(-0.04, 0.04), h))
        stem(m, [(x, y, 0.02), ((x + top.x) / 2, (y + top.y) / 2, h * 0.5), top], 0.012, 0.009)
        m.add(leaf(0.12, 0.05, 0.01, 2, bend=10, fold=0.2, rot=(40, 0, math.degrees(a) + 90), loc=(x, y, h * 0.3)), "leaf")
        wildflower_head(m, top, rnd.uniform(0.06, 0.085), cols[k % len(cols)], "flower_yellow" if k % len(cols) != 1 else "carrot", 5 + (k % 2),
                        rot=(rnd.uniform(-20, 20), rnd.uniform(-20, 20), rnd.uniform(0, 360)))
    for k in range(7):
        a = rnd.uniform(0, 6.28)
        m.add(leaf(0.2, 0.05, 0.01, 3, bend=10, fold=0.2, rot=(60, 0, math.degrees(a)), loc=(math.cos(a) * 0.2, math.sin(a) * 0.2, 0.02)), "grass")
    return m


def herb_patch():
    m = Model("herb_patch")
    rnd = random.Random(31)
    m.add(rock(0.32, 1, 0.08, 8, scale=(1.2, 1.2, 0.15)), "grass", smooth=False)
    for k in range(6):
        a = k * 1.047 + rnd.uniform(-0.2, 0.2)
        r = 0.1 + 0.12 * (k % 2)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = rnd.uniform(0.3, 0.42)
        pts = [(x * 0.5, y * 0.5, 0.02), (x * 0.9, y * 0.9, h * 0.5), (x, y, h)]
        stem(m, pts, 0.016, 0.01, "herb")
        # paired leaves up the stem (mint-like)
        for j, z in enumerate((h * 0.35, h * 0.6, h * 0.85, h)):
            s = 1.0 - 0.18 * j
            for side in (0, 180):
                m.add(leaf(0.13 * s, 0.09 * s, 0.012, 3, bend=-5, fold=0.35, rot=(25, 0, math.degrees(a) + side + j * 90), loc=(x * (0.6 + 0.4 * z / h), y * (0.6 + 0.4 * z / h), z)), "herb")
        if k % 2 == 0:
            m.add(lathe([(0.03, 0), (0.035, 0.04), (0.025, 0.09), (0, 0.11)], 6, loc=(x, y, h + 0.01)), "flower_purple", grad=False)
    return m


def fiber_grass():
    m = Model("fiber_grass")
    rnd = random.Random(41)
    for k in range(16):
        a = 2 * math.pi * k / 16 + rnd.uniform(-0.2, 0.2)
        r = rnd.uniform(0.0, 0.18)
        L = rnd.uniform(0.55, 0.95)
        bm = leaf(L, 0.07, 0.012, 5, bend=0, fold=0.15)
        for v in bm.verts:
            t = v.co.y / L
            v.co.z -= 0.35 * L * t * t
        xf(bm, rot=(rnd.uniform(62, 82), 0, math.degrees(a) - 90), loc=(math.cos(a) * r, math.sin(a) * r, 0.0))
        m.add(bm, "grass" if k % 3 else "leaf_yellow")
    for k in range(4):
        a = k * 1.57 + 0.4
        top = Vector((math.cos(a) * 0.15, math.sin(a) * 0.15, rnd.uniform(0.8, 1.0)))
        stem(m, [(0, 0, 0), top * 0.5, top], 0.012, 0.009, "wheat_stalk", 4)
        m.add(lathe([(0, 0), (0.025, 0.04), (0.03, 0.12), (0, 0.18)], 6, loc=top), "straw")
    return m


def stump():
    m = Model("stump")
    rnd = random.Random(51)
    H = 0.45
    prof = [(0.42, 0), (0.36, 0.08), (0.32, 0.2), (0.31, H)]
    bm = lathe(prof, 10)
    for v in bm.verts:
        v.co.x *= 1 + rnd.uniform(-0.04, 0.04)
        v.co.y *= 1 + rnd.uniform(-0.04, 0.04)
    m.add(bm, "bark", smooth=False)
    # cut top (slightly tilted) with rings
    m.add(cyl(0.29, 0.29, 0.03, segs=10, loc=(0, 0, H - 0.005)), "log_end", grad=False)
    m.add(cyl(0.18, 0.18, 0.035, segs=10, loc=(0, 0, H - 0.005)), "ring", grad=False)
    m.add(cyl(0.1, 0.1, 0.04, segs=10, loc=(0, 0, H - 0.005)), "log_end", grad=False)
    m.add(cyl(0.035, 0.035, 0.045, segs=6, loc=(0, 0, H - 0.005)), "ring", grad=False)
    # roots
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        d = Vector((math.cos(a), math.sin(a), 0))
        m.add(tube([d * 0.25 + Vector((0, 0, 0.2)), d * 0.45 + Vector((0, 0, 0.06)), d * 0.6 + Vector((0, 0, -0.02))], radii=[0.11, 0.07, 0.03], segs=6), "bark", smooth=False)
    # chips + a little mushroom for charm
    mushroom(m, (0.3, 0.2, 0.05), 0.1, 0.07, "mush_brown", False, (0, 20), 5)
    return m


if __name__ == "__main__":
    export(ore("ore_copper", "copper", "copper_dark", 101, rock_col="stone"), "nodes/ore_copper")
    export(ore("ore_iron", "iron", "rust", 202, rock_col="stone_dark"), "nodes/ore_iron")
    export(ore("ore_gold", "gold", "gold_dark", 303, mat="shine", rock_col="stone_dark"), "nodes/ore_gold")
    export(crystal_node(), "nodes/ore_crystal")
    export(rock_stone(), "nodes/rock_stone")
    export(berry_bush(True), "nodes/berry_bush")
    export(berry_bush(False), "nodes/berry_bush_empty")
    export(mushroom_cluster().xform(scale=1.3), "nodes/mushroom_cluster")
    export(flower_patch().xform(scale=1.35), "nodes/flower_patch")
    export(herb_patch().xform(scale=1.35), "nodes/herb_patch")
    export(fiber_grass(), "nodes/fiber_grass")
    export(stump(), "nodes/stump")
