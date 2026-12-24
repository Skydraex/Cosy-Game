"""More village buildings & landmarks: florist, carpenter, tailor, library/observatory, fishing hut + pier,
windmill (separate 'Blades'), well, lamp post, market stall, wardrobe booth, notice board, bridge.
Imported by gen_buildings.py (run that one)."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
from buildkit import *
from gen_buildings import shell, joists, em_flower, em_saw, em_needle, em_book, em_fish, em_coin


def cone_roof(a, r, h, z, mat, rows=7, overhang=0.5, seed=0, obj="Body", flare=0.35):
    """Round witch-hat shingle roof with a concave flare at the eaves."""
    R = r + overhang
    nu = 40
    def f(ang, v):
        rr = R * v
        zz = h * max(0.0, 1 - v) ** 1.25 + flare * v ** 3 * 0.6 - 0.1 * math.sin(math.pi * v)
        return Vector((math.cos(ang) * rr, math.sin(ang) * rr, z + zz))
    rnd = random.Random(seed)
    for row in range(rows):
        v0 = max(0.02, row / rows - 0.02)
        v1 = min(1.0, (row + 1) / rows + 0.07)
        P = []
        tabs = 6 + row * 3
        for i in range(nu + 1):
            ang = 2 * math.pi * i / nu
            sc = 0.1 * (1 - abs(math.cos(math.pi * (i / nu * tabs + 0.5 * (row % 2)))) ** 0.6)
            P.append([f(ang, v0) + Vector((0, 0, 0.03)), f(ang, (v0 + v1) / 2) + Vector((0, 0, 0.05)),
                      f(ang, v1 + sc / R) + Vector((0, 0, 0.08))])
        a.add(grid_slab(P, 0.09), mat, obj=obj, sharp=60)
    a.add(cyl(0.18, 0.04, 0.9, 8, loc=(0, 0, z + h - 0.15)), "wood_dark", obj=obj)
    a.add(sphere(0.14, 10, 6, loc=(0, 0, z + h + 0.75)), "gold_paint", obj=obj, sharp=None)


def round_tower(a, r0, r1, z0, z1, mat, seed=0, bulge=0.06):
    bm = cyl(r0, r1, z1 - z0, 28, loc=(0, 0, z0))
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > 0.01], cuts=5)
    for v in bm.verts:
        t = (v.co.z - z0) / (z1 - z0)
        k = 1 + bulge * math.sin(math.pi * t)
        v.co.x *= k
        v.co.y *= k
    wobble(bm, 0.04, 0.6, seed)
    a.add(bm, mat, sharp=50)


def round_stones(a, r, z0, z1, mat="cobble", seed=0, size=0.4):
    rnd = random.Random(seed)
    rows = max(1, int((z1 - z0) / (size * 0.8)))
    for row in range(rows):
        z = z0 + (row + 0.5) * (z1 - z0) / rows
        n = int(2 * math.pi * r / (size * 1.1))
        for i in range(n):
            ang = 2 * math.pi * (i + 0.5 * (row % 2)) / n
            s = size * rnd.uniform(0.8, 1.05)
            bm = boulder(s * 0.55, scale=(1.25, 0.55, 0.8 * (z1 - z0) / rows / (s * 0.9)), seed=seed * 300 + row * 50 + i, sub=2, amp=0.15, sink=0.0)
            xf(bm, loc=(0, 0, -s * 0.2))
            xf(bm, rot=(0, 0, math.degrees(ang) - 90), loc=(math.cos(ang) * r, math.sin(ang) * r, z))
            a.add(bm, mat, sharp=None)


# ======================================================================================= windmill
def windmill():
    a = Asset("windmill", 201)
    round_tower(a, 3.0, 2.6, 0.0, 4.2, "stone_warm", seed=1, bulge=0.04)
    round_stones(a, 3.08, 0.1, 4.0, "cobble", seed=1, size=0.55)
    round_tower(a, 2.75, 2.05, 4.0, 10.0, "plaster", seed=2, bulge=0.05)
    a.add(torus(2.78, 0.16, 40, 8, loc=(0, 0, 4.1)), "timber", sharp=None)
    a.add(torus(2.15, 0.16, 40, 8, loc=(0, 0, 9.95)), "timber", sharp=None)
    # vertical timbers on the plaster
    for i in range(8):
        ang = 2 * math.pi * i / 8 + 0.2
        p0 = Vector((math.cos(ang) * 2.88, math.sin(ang) * 2.88, 4.1))
        p1 = Vector((math.cos(ang) * 2.18, math.sin(ang) * 2.18, 9.9))
        a.add(tube([p0, p1], 0.1, sides=6), "timber", sharp=None)
    cone_roof(a, 2.15, 4.4, 9.9, "roof_rose", rows=7, seed=2)
    # door + windows on the front (+Y), treat the tower as a 'wall' tangent plane
    W = D = 5.9
    door(a, "front", W, D, 0.0, dw=1.7, dh=3.0, mat="door_teal", frame="stone", seed=3)
    for z, u, side in ((6.2, 0.0, "front"), (6.8, 0.0, "back"), (2.4, 0.0, "right"), (7.0, 0.0, "left")):
        r = 2.55 if z > 4 else 2.95
        M = Matrix.Rotation(math.radians(WALL_ROT[side]), 4, "Z") @ Matrix.Translation(Vector((u, r - 0.05, z)))
        put(a, torus(0.45, 0.08, 20, 6, rot=(90, 0, 0), loc=(0, 0.06, 0)), "wood_dark", M.copy(), sharp=None)
        put(a, cyl(0.45, 0.45, 0.1, 20, rot=(-90, 0, 0), loc=(0, -0.05, 0)), "window_glow", M.copy())
        put(a, rbox(0.9, 0.06, 0.06, bev=0.02, loc=(0, 0.06, 0)), "wood_dark", M.copy())
        put(a, rbox(0.06, 0.06, 0.9, bev=0.02, loc=(0, 0.06, 0)), "wood_dark", M.copy())
    # hub housing (on the roof front)
    a.add(rbox(1.0, 1.4, 1.0, bev=0.25, seg=3, loc=(0, 2.3, 10.6)), "wood_dark", sharp=None)
    # ---- Blades: separate object, origin on the hub; spin it around Godot's local Z
    hub = Vector((0, 3.1, 10.6))
    a.set_origin("Blades", hub)
    a.add(cyl(0.38, 0.32, 0.6, 16, loc=(hub.x, hub.y - 0.2, hub.z), rot=(-90, 0, 0), bev=0.06), "wood_dark", obj="Blades")
    a.add(sphere(0.25, 12, 8, loc=(hub.x, hub.y + 0.45, hub.z)), "gold_paint", obj="Blades", sharp=None)
    for k in range(4):
        R = Matrix.Translation(hub) @ Matrix.Rotation(math.radians(k * 90 + 20), 4, "Y")
        bm = rbox(0.22, 0.18, 6.4, bev=0.05, loc=(0, 0.05, 3.3))
        put(a, bm, "wood", R.copy(), obj="Blades")
        for side in (0.25, 1.15):
            put(a, rbox(0.1, 0.1, 5.0, bev=0.03, loc=(side, 0.1, 3.9)), "wood_light", R.copy(), obj="Blades")
        for i in range(8):
            put(a, rbox(1.15, 0.08, 0.08, bev=0.02, loc=(0.7, 0.1, 1.6 + i * 0.66)), "wood_light", R.copy(), obj="Blades")
        sail = rbox(0.9, 0.04, 4.7, bev=0.02, loc=(0.7, 0.16, 3.95))
        for v in sail.verts:
            v.co.y += 0.12 * math.sin(math.pi * (v.co.x - 0.25) / 0.9)
        put(a, sail, "cloth_cream", R.copy(), obj="Blades")
    # sacks and a cart at the foot
    for i in range(3):
        sack(a, Matrix.Translation(Vector((2.4 + i * 0.45, 2.6 - i * 0.3, 0))), seed=i)
    a.export("buildings")


# ======================================================================================= well, lamp, board
def well():
    a = Asset("well", 202)
    a.ao_height = 0.4
    round_stones(a, 1.05, 0.0, 0.95, "cobble", seed=4, size=0.42)
    a.add(cyl(1.05, 1.05, 0.9, 24, loc=(0, 0, 0.0)), "stone_warm")
    a.add(torus(1.05, 0.16, 32, 8, loc=(0, 0, 0.95)), "stone", sharp=None)
    a.add(cyl(0.88, 0.88, 0.02, 24, loc=(0, 0, 0.55)), "water")
    for sgn in (-1, 1):
        a.add(rbox(0.22, 0.22, 2.6, bev=0.06, loc=(sgn * 1.15, 0, 1.3)), "timber")
    a.add(tube([(-1.3, 0, 1.9), (1.45, 0, 1.9)], 0.07, sides=8), "wood_dark", sharp=None)
    a.add(tube([(1.45, 0, 1.9), (1.45, 0, 1.6), (1.6, 0, 1.6)], 0.035, sides=6), "iron_black", sharp=None)
    a.add(torus(0.12, 0.05, 12, 6, loc=(0, 0, 1.9), rot=(0, 90, 0)), "rope", sharp=None)
    a.add(tube([(0, 0, 1.85), (0, 0, 1.15)], 0.015, sides=4), "rope", sharp=None)
    a.add(cyl(0.18, 0.22, 0.3, 12, loc=(0, 0, 0.85)), "wood_honey")
    a.add(torus(0.2, 0.02, 12, 4, loc=(0, 0, 1.05)), "iron_black", sharp=None)
    rf, ridge = shingle_roof(2.0, 2.2, 1.0, 0.35, rows=4, th=0.08, scallop=0.08, seed=5, bow=0.12, sag=0.04, kick=0.12)
    xf(rf, rot=(0, 0, 90), loc=(0, 0, 2.55))
    a.add(rf, "roof_teal")
    pts = [Matrix.Rotation(math.radians(90), 3, "Z") @ p + Vector((0, 0, 2.55)) for p in ridge]
    a.add(tube(pts, 0.1, sides=6), "wood_dark", sharp=None)
    for sgn in (-1, 1):
        a.add(rbox(0.16, 2.8, 0.16, bev=0.04, loc=(sgn * 1.15, 0, 2.55)), "timber")
    bush(a, Matrix.Translation(Vector((1.0, 1.0, 0))), 0.4, "leaf_bush", seed=5, flowers=["petal_blue", "petal_white"], obj="Body")
    a.export("buildings")


def lamp_post():
    """Road-mouth lamp post. Content ce658544 removed the 1 m tan plinth disc and the foot flower blobs; AD r97: the post stands
    on a dark iron base flange (AD r100 approved Content's 683c93fd; r102 rejected the stepped stone plinth)."""
    a = Asset("lamp_post", 203)
    a.ao_height = 0.3
    # AD r100 (approved, Content 683c93fd) / r102: a dark iron base flange in the post's paint, set into the ground;
    # no stone plinth (it read as a peach block at gameplay distance)
    a.add(cyl(0.3, 0.13, 0.36, 16, loc=(0, 0, -0.05)), "iron_black", sharp=None)        # flared foot, 5 cm below ground
    a.add(cyl(0.32, 0.32, 0.07, 16, loc=(0, 0, -0.05)), "iron_black", sharp=None)       # foot lip
    a.add(torus(0.12, 0.035, 14, 6, loc=(0, 0, 0.3)), "iron_black", sharp=None)         # collar
    pts = [(0, 0, 0.25), (0, 0, 1.5), (0.02, 0, 2.6), (0, 0, 3.2)]
    a.add(tube(pts, [0.11, 0.08, 0.07, 0.07], sides=10), "iron_black", sharp=None)
    a.add(torus(0.12, 0.04, 14, 6, loc=(0, 0, 0.62)), "iron_black", sharp=None)
    # curly crook arm
    arm = [(0, 0, 3.15), (0.25, 0, 3.45), (0.65, 0, 3.5), (0.95, 0, 3.35)]
    a.add(tube(arm, 0.045, sides=8), "iron_black", sharp=None)
    curl = torus(0.13, 0.03, 16, 6, rot=(90, 0, 0), loc=(-0.15, 0, 3.35), arc=300)
    a.add(curl, "iron_black", sharp=None)
    a.add(sphere(0.09, 10, 6, loc=(0, 0, 3.25)), "brass", sharp=None)
    a.add(tube([(0.95, 0, 3.35), (0.95, 0, 3.05)], 0.015, sides=4), "iron_black", sharp=None)
    lantern(a, Matrix.Translation(Vector((0.95, 0, 2.45))), 0.62, obj="Lantern")
    a.export("buildings")


def notice_board():
    a = Asset("notice_board", 204)
    a.ao_height = 0.3
    for sgn in (-1, 1):
        a.add(rbox(0.2, 0.2, 2.8, bev=0.06, loc=(sgn * 1.2, 0, 1.4), rot=(0, sgn * 1.5, 0)), "timber")
        a.add(boulder(0.25, loc=(sgn * 1.2, 0, 0), scale=(1, 1, 0.6), seed=sgn + 3, sub=2), "stone")
    a.add(rbox(2.3, 0.14, 1.5, bev=0.06, loc=(0, 0.05, 1.65)), "wood_light")
    a.add(rbox(2.5, 0.2, 0.14, bev=0.05, loc=(0, 0.07, 0.88)), "timber")
    a.add(rbox(2.5, 0.2, 0.14, bev=0.05, loc=(0, 0.07, 2.42)), "timber")
    rnd = random.Random(7)
    for i in range(7):
        x = -0.85 + (i % 4) * 0.55 + rnd.uniform(-0.08, 0.08)
        z = 2.0 if i < 4 else 1.35
        z += rnd.uniform(-0.08, 0.08)
        a.add(rbox(0.38, 0.02, 0.48, bev=0.01, loc=(x, 0.14, z), rot=(0, rnd.uniform(-8, 8), 0)), "paper")
        a.add(sphere(0.03, 6, 4, loc=(x, 0.16, z + 0.2)), rnd.choice(["cloth_red", "cloth_blue", "brass"]), sharp=None)
    rf, ridge = shingle_roof(2.6, 0.9, 0.55, 0.25, rows=3, th=0.07, scallop=0.06, seed=8, bow=0.06, sag=0.03, kick=0.06)
    xf(rf, loc=(0, 0.05, 2.5))
    a.add(rf, "roof_rose")
    a.add(tube([p + Vector((0, 0.05, 2.5)) for p in ridge], 0.07, sides=6), "wood_dark", sharp=None)
    lantern(a, Matrix.Translation(Vector((1.4, 0.35, 2.0))), 0.35)
    a.add(tube([(1.3, 0.0, 2.45), (1.4, 0.35, 2.4)], 0.02, sides=4), "iron_black", sharp=None)
    a.export("buildings")


# ======================================================================================= market stall + wardrobe
def market_stall():
    """Striped-awning shop stall. Customers stand at the front (+Y / Godot -Z); keeper behind."""
    a = Asset("market_stall", 205)
    a.ao_height = 0.4
    W, D = 4.6, 2.4
    # counter
    a.add(rbox(W, 0.8, 1.05, bev=0.08, loc=(0, D / 2 - 0.4, 0.525)), "wood_honey")
    a.add(rbox(W + 0.2, 0.95, 0.12, bev=0.05, loc=(0, D / 2 - 0.4, 1.1)), "wood")
    for i in range(6):
        a.add(rbox(0.08, 0.05, 0.85, bev=0.02, loc=(-W / 2 + 0.4 + i * (W - 0.8) / 5, D / 2 + 0.02, 0.55)), "wood_dark")
    # posts with a gentle curve
    for sx in (-1, 1):
        for sy in (-1, 1):
            p0 = Vector((sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), 0))
            a.add(tube([p0, p0 + Vector((sx * 0.05, 0, 1.4)), p0 + Vector((0, 0, 2.9 if sy > 0 else 3.3))], 0.1, sides=8), "timber", sharp=None)
    # striped curved awning (front lower than back)
    stripes = 9
    for s in range(stripes):
        x0 = -W / 2 - 0.2 + (W + 0.4) * s / stripes
        x1 = -W / 2 - 0.2 + (W + 0.4) * (s + 1) / stripes
        P = []
        for i in range(3):
            x = x0 + (x1 - x0) * i / 2
            col = []
            for j in range(7):
                t = j / 6
                y = -D / 2 - 0.1 + (D + 0.9) * t
                z = 3.4 - 0.75 * t + 0.25 * math.sin(math.pi * t)
                col.append(Vector((x, y, z)))
            P.append(col)
        a.add(grid_slab(P, 0.06), "cloth_red" if s % 2 == 0 else "cloth_cream", sharp=60)
        # scalloped valance flap
        cx = (x0 + x1) / 2
        flap = sphere((x1 - x0) * 0.5, 12, 6, loc=(cx, D / 2 + 0.8, 2.62), scale=(1.0, 0.12, 0.75))
        for v in flap.verts:
            if v.co.z > 2.62:
                v.co.z = 2.62 + (v.co.z - 2.62) * 0.2
        a.add(flap, "cloth_red" if s % 2 == 0 else "cloth_cream", sharp=None)
    # goods on the counter
    for i, (fill, x) in enumerate((("apple", -1.6), ("pumpkin", -0.5), ("bread", 0.6), ("petal_yellow", 1.6))):
        basket(a, Matrix.Translation(Vector((x, D / 2 - 0.4, 1.16))), 0.3, 0.22, fill=fill, seed=i)
    # back shelves with crates and sacks
    a.add(rbox(W - 0.4, 0.5, 0.1, bev=0.03, loc=(0, -D / 2 + 0.3, 1.3)), "wood")
    a.add(rbox(W - 0.4, 0.5, 0.1, bev=0.03, loc=(0, -D / 2 + 0.3, 2.0)), "wood")
    for i in range(5):
        x = -1.7 + i * 0.85
        produce_pile(a, Matrix.Translation(Vector((x, -D / 2 + 0.3, 1.35))), ["apple", "pumpkin", "petal_orange", "bread", "petal_purple"][i], n=5, r=0.09, spread=0.18, seed=i)
        a.add(cyl(0.12, 0.14, 0.25, 10, loc=(x + 0.2, -D / 2 + 0.3, 2.05)), "paper")
    crate(a, Matrix.Translation(Vector((-W / 2 - 0.6, 0.4, 0))), 0.7)
    crate(a, Matrix.Translation(Vector((-W / 2 - 0.6, 0.4, 0.7))) @ Matrix.Rotation(0.3, 4, "Z"), 0.55)
    sack(a, Matrix.Translation(Vector((W / 2 + 0.5, 0.6, 0))), seed=3)
    sack(a, Matrix.Translation(Vector((W / 2 + 0.6, 0.0, 0))), seed=4)
    # sign board on top
    a.add(rbox(1.8, 0.12, 0.6, bev=0.06, loc=(0, -D / 2 + 0.2, 3.85)), "sign_paint")
    a.add(rbox(1.9, 0.08, 0.7, bev=0.05, loc=(0, -D / 2 + 0.14, 3.85)), "wood_dark")
    em_coin(a, Matrix.Translation(Vector((0, -D / 2 + 0.26, 3.85))))
    lantern(a, Matrix.Translation(Vector((W / 2 + 0.05, D / 2 + 0.2, 2.1))), 0.4)
    a.export("buildings")


def wardrobe_booth():
    """Tailor's changing booth: curtained round booth with a striped tent roof, mirror and dress form."""
    a = Asset("wardrobe_booth", 206)
    a.ao_height = 0.4
    R = 1.5
    a.add(cyl(R + 0.2, R + 0.2, 0.25, 24, loc=(0, 0, 0), bev=0.06), "wood_honey")
    # curtain: wavy cylinder open at the front
    P = []
    nu = 36
    for i in range(nu + 1):
        ang = math.radians(115 + (360 - 50) * i / nu)
        rr = R + 0.06 * math.sin(i * 1.6)
        P.append([Vector((math.cos(ang) * rr, math.sin(ang) * rr, z)) for z in (0.25, 1.4, 2.7)])
    a.add(grid_slab(P, 0.05), "cloth_purple", sharp=60)
    # front curtains pulled open to the sides
    for sgn in (-1, 1):
        ang = math.radians(90 + sgn * 24)
        c = Vector((math.cos(ang) * R, math.sin(ang) * R, 0))
        a.add(blob(0.25, loc=c + Vector((0, 0, 1.4)), scale=(1, 1, 5.2), sub=2, amp=0.15, seed=sgn + 5), "cloth_purple", sharp=None)
        a.add(torus(0.22, 0.04, 12, 5, loc=c + Vector((0, 0, 1.3))), "gold_paint", sharp=None)
    a.add(torus(R, 0.06, 36, 6, loc=(0, 0, 2.72)), "gold_paint", sharp=None)
    # striped tent roof
    for s in range(12):
        a0 = 2 * math.pi * s / 12
        a1 = 2 * math.pi * (s + 1) / 12
        P = []
        for i in range(3):
            ang = a0 + (a1 - a0) * i / 2
            col = []
            for j in range(6):
                t = j / 5
                rr = (R + 0.35) * t
                z = 4.3 - 1.6 * t ** 0.8 + 0.15 * t ** 4
                col.append(Vector((math.cos(ang) * rr, math.sin(ang) * rr, z)))
            P.append(col)
        a.add(grid_slab(P, 0.05), "cloth_teal" if s % 2 else "cloth_cream", sharp=60)
        cx = (a0 + a1) / 2
        flap = sphere(0.42, 10, 6, loc=(math.cos(cx) * (R + 0.35), math.sin(cx) * (R + 0.35), 2.82), scale=(1, 0.15, 0.6),
                      rot=(0, 0, math.degrees(cx) + 90))
        a.add(flap, "cloth_teal" if s % 2 else "cloth_cream", sharp=None)
    a.add(tube([(0, 0, 4.2), (0, 0, 4.9)], 0.03, sides=5), "iron_black", sharp=None)
    a.add(prism([(0, 4.6), (0.5, 4.72), (0, 4.88)], 0.02, axis="y"), "cloth_red")
    # standing mirror (front right) and dress form (front left)
    mx, my = 1.9, 1.3
    a.add(rbox(0.75, 0.1, 1.6, bev=0.05, loc=(mx, my, 1.15), rot=(0, 0, -30)), "wood_dark")
    a.add(rbox(0.6, 0.06, 1.4, bev=0.04, loc=(mx + 0.03, my + 0.06, 1.15), rot=(0, 0, -30)), "mirror")
    a.add(cyl(0.3, 0.3, 0.06, 12, loc=(mx, my, 0)), "wood_dark")
    a.add(tube([(mx, my, 0.05), (mx, my, 0.35)], 0.05, sides=6), "wood_dark", sharp=None)
    dx, dy = -1.9, 1.2
    a.add(cyl(0.25, 0.25, 0.05, 12, loc=(dx, dy, 0)), "wood_dark")
    a.add(tube([(dx, dy, 0.05), (dx, dy, 1.0)], 0.035, sides=6), "wood_dark", sharp=None)
    a.add(blob(0.33, loc=(dx, dy, 1.4), scale=(1.0, 0.75, 1.3), sub=2, amp=0.05), "cloth_pink", sharp=None)
    a.add(cyl(0.5, 0.25, 0.7, 16, loc=(dx, dy, 0.6)), "cloth_pink")
    a.add(sphere(0.08, 8, 6, loc=(dx, dy, 1.88)), "wood_dark", sharp=None)
    # fabric bolts
    for i, m in enumerate(("cloth_yellow", "cloth_blue", "cloth_green")):
        a.add(cyl(0.12, 0.12, 0.9, 12, loc=(-1.1 + i * 0.28, -1.0, 0.25), rot=(0, 0, 0)), m)
    hanging_sign_m = Matrix.Translation(Vector((0, R + 0.35, 2.3)))
    a.add(rbox(1.0, 0.08, 0.45, bev=0.05, loc=(0, R + 0.38, 3.0)), "wood_honey")
    em_needle(a, Matrix.Translation(Vector((0, R + 0.4, 3.0))))
    # owner P14: the booth read far too small next to the 1.86 m player -> 1.3x (opening 3.5 m, 6.4 m to the pennant,
    # full-length 0.8 x 1.8 m mirror)
    for plist in a.parts.values():
        for bm, _, _ in plist:
            bmesh.ops.scale(bm, vec=(1.3, 1.3, 1.3), verts=bm.verts)
    a.export("buildings")


# ======================================================================================= bridge
def bridge():
    """Arched wooden footbridge. Spans Godot X (-6.5..6.5), deck 3 m wide, top of arch +1.4 m."""
    a = Asset("bridge", 207)
    a.ao_height = 0.0
    L = 6.5
    rise = 1.4
    zf = lambda x: rise * (1 - (x / L) ** 2) + 0.15
    n = 34
    rnd = random.Random(9)
    for i in range(n):
        x = -L + (2 * L) * (i + 0.5) / n
        dz = -2 * rise * x / (L * L)
        ang = math.degrees(math.atan(dz))
        a.add(rbox(2 * L / n - 0.05, 3.0 + rnd.uniform(-0.1, 0.1), 0.14, bev=0.035, loc=(x, rnd.uniform(-0.05, 0.05), zf(x)),
                   rot=(0, -ang, rnd.uniform(-1.5, 1.5))), "plank")
    # arched stringers underneath
    for y in (-1.25, 1.25):
        pts = [Vector((x, y, zf(x) - 0.25)) for x in [(-L - 0.3) + (2 * L + 0.6) * k / 16 for k in range(17)]]
        a.add(tube(pts, 0.16, sides=8), "timber", sharp=None)
    # railings
    for y in (-1.45, 1.45):
        xs = [-L + 0.35 + (2 * L - 0.7) * k / 7 for k in range(8)]
        for x in xs:
            a.add(rbox(0.16, 0.16, 1.1, bev=0.04, loc=(x, y, zf(x) + 0.55)), "timber")
            a.add(sphere(0.1, 8, 6, loc=(x, y, zf(x) + 1.15)), "timber", sharp=None)
        pts = [Vector((x, y, zf(x) + 1.0)) for x in [(-L + 0.35) + (2 * L - 0.7) * k / 20 for k in range(21)]]
        a.add(tube(pts, 0.07, sides=7), "wood_honey", sharp=None)
        pts = [Vector((x, y, zf(x) + 0.55)) for x in [(-L + 0.35) + (2 * L - 0.7) * k / 20 for k in range(21)]]
        a.add(tube(pts, 0.04, sides=6), "wood_honey", sharp=None)
    # stone abutments with moss, lanterns on the end posts
    for sx in (-1, 1):
        for y in (-1.6, 1.6):
            a.add(boulder(0.55, loc=(sx * (L + 0.1), y, -0.3), scale=(1.1, 1.0, 1.0), seed=int(10 + sx * 3 + y), sub=2), "stone")
        a.add(boulder(0.8, loc=(sx * (L + 0.6), 0, -0.6), scale=(1.0, 2.2, 0.8), seed=int(20 + sx), sub=2), "stone")
        lantern(a, Matrix.Translation(Vector((sx * (L - 0.35), 1.45, zf(sx * (L - 0.35)) + 1.2))), 0.4)
    a.export("buildings")


# ======================================================================================= fishing hut + pier
def hut_window(a, side, w, d, u, z, r):
    """Round porthole window standing proud of the vertical boards: dark reveal, glowing glass set in, a thick frame
    ring, cross muntins and a little sill."""
    M = wall_mat(side, w, d, u, 0.0, z) @ Matrix.Translation(Vector((0, 0.07, 0)))
    put(a, cyl(r + 0.05, r + 0.05, 0.12, 24, rot=(-90, 0, 0), loc=(0, 0.0, 0)), "wood_dark", M.copy())       # reveal
    put(a, cyl(r - 0.02, r - 0.02, 0.03, 24, rot=(-90, 0, 0), loc=(0, 0.06, 0)), "glass", M.copy())          # glass (AD r101: tint)
    for hx, hz, s_ in ((-0.4, 0.42, 1.0), (-0.12, 0.62, 0.55)):                                                  # soft highlight streaks
        put(a, blob(0.06 * s_, loc=(r * hx, 0.085, r * hz), scale=(1.8, 0.12, 0.45), sub=1, amp=0.0), "paint_white", M @ Matrix.Rotation(math.radians(-35), 4, "Y"), sharp=None)
    put(a, torus(r, 0.075, 28, 8, rot=(90, 0, 0), loc=(0, 0.1, 0)), "wood", M.copy(), sharp=None)          # frame
    put(a, rbox(r * 2 - 0.04, 0.05, 0.05, bev=0.015, loc=(0, 0.09, 0)), "wood", M.copy())
    put(a, rbox(0.05, 0.05, r * 2 - 0.04, bev=0.015, loc=(0, 0.09, 0)), "wood", M.copy())
    put(a, rbox(r * 1.5, 0.18, 0.07, bev=0.025, loc=(0, 0.08, -r - 0.06)), "wood_dark", M.copy())            # sill


def fishing_net(a, M, W, H, seed=5):
    """Drying net hung from a pole on two pegs: a sagging diamond mesh of thin rope with cork floats along the top."""
    rnd = random.Random(seed)
    for sx in (-1, 1):
        put(a, cyl(0.035, 0.035, 0.2, 6, rot=(-90, 0, 0), loc=(sx * W / 2, 0.1, 0)), "wood_dark", M.copy())
    put(a, cyl(0.03, 0.03, W + 0.3, 8, rot=(0, 90, 0), loc=(0, 0.19, 0)), "wood", M.copy())
    nx, nz = 9, 8
    def pt(i, k):
        x = -W / 2 + W * i / nx
        t = k / nz
        sag = 0.12 * math.sin(math.pi * i / nx) * t
        y = 0.17 - 0.06 * t + 0.03 * math.sin(i * 1.7 + k)
        return (x * (1 - 0.12 * t), y, -H * t - sag)
    for i in range(nx + 1):
        put(a, tube([pt(i, k) for k in range(nz + 1)], 0.008, sides=4), "rope", M.copy(), sharp=None)
    for k in range(1, nz + 1):
        put(a, tube([pt(i, k) for i in range(nx + 1)], 0.008, sides=4), "rope", M.copy(), sharp=None)
    for i in range(1, nx, 2):
        x, y, z = pt(i, 0)
        put(a, sphere(0.045, 8, 5, loc=(x, y + 0.01, z - 0.05), scale=(1, 1, 1.4)), "cloth_red" if i % 4 == 1 else "paint_white", M.copy(), sharp=None)


def em_fish_sign(a, M):
    """Fish emblem that reads at 10 m: a pale fish (body, forked tail, eye) on both faces of the dark board.
    (hanging_sign's board is thin in X: its faces look along +-X.)"""
    for sx in (1, -1):
        x = 0.05 * sx
        put(a, blob(0.15, loc=(x, -0.06, 0.0), scale=(0.2, 1.5, 0.75), sub=2, amp=0.03), "paint_white", M.copy(), sharp=None)
        tail = prism([(0.0, 0.0), (0.16, 0.13), (0.12, 0.0), (0.16, -0.13)], 0.03, axis="x")
        put(a, tail, "paint_white", M @ Matrix.Translation(Vector((x, 0.14, 0.0))))
        put(a, sphere(0.024, 8, 5, loc=(x + 0.03 * sx, -0.2, 0.03)), "iron_black", M.copy(), sharp=None)


def fishing_hut():
    """Weathered fisher's hut on stilts; pier runs out the front (+Y / Godot -Z) 9 m over the water.
    Hut floor at +0.5; pier posts reach down to -2.5 so it sits over the lake (water at -1.2)."""
    a = Asset("fishing_hut", 208)
    a.ao_height = 0.0
    w, d, zf = 4.6, 4.0, 0.5
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.add(cyl(0.16, 0.18, 2.4, 10, loc=(sx * (w / 2 - 0.2), sy * (d / 2 - 0.2), -1.9)), "wood_grey")
    a.add(rbox(w + 0.6, d + 0.6, 0.18, bev=0.04, loc=(0, 0, zf)), "plank")
    # vertical board walls
    z0, z1 = zf + 0.1, zf + 3.0
    walls(a, w, d, z0, z1, "wood_grey", bulge=0.03, seed=11)
    rnd = random.Random(11)
    for side in ("front", "back", "right", "left"):
        L = w if side in ("front", "back") else d
        n = int(L / 0.35)
        for i in range(n):
            u = -L / 2 + (i + 0.5) * L / n
            if side == "front" and abs(u - 0.6) < 0.9:
                continue
            put(a, rbox(L / n - 0.04, 0.06, z1 - z0 - 0.1 + rnd.uniform(-0.05, 0.05), bev=0.02, loc=(0, 0.02, (z1 - z0) / 2)),
                "wood_grey" if i % 3 else "wood", wall_mat(side, w, d, u, 0, z0))
    shell(a, w, d, z1, 2.4, "wood_grey", "roof_moss_deep", seed=11, overhang=0.6, timbers=False)   # AD r101: moss, not lime
    door(a, "front", w, d, 0.6, dw=1.4, dh=2.7, mat="door_teal", frame="wood_dark", z=zf + 0.1, step=False, lamp=False, seed=11)
    # AD r93/r97: proper round windows (deep frame, glass, cross muntins, sill), clear of the net
    hut_window(a, "front", w, d, -1.3, zf + 1.9, 0.42)
    hut_window(a, "right", w, d, 0.7, zf + 1.9, 0.42)
    chimney(a, -1.4, -1.0, z1 - 0.5, z1 + 3.0, mat="stone", lean=0.03, w=0.6, seed=11)
    # pier
    py0, py1 = d / 2 + 0.3, d / 2 + 9.0
    n = int((py1 - py0) / 0.42)
    for i in range(n):
        y = py0 + (i + 0.5) * (py1 - py0) / n
        a.add(rbox(2.4 + rnd.uniform(-0.12, 0.12), 0.38, 0.12, bev=0.03, loc=(rnd.uniform(-0.05, 0.05), y, zf + rnd.uniform(-0.02, 0.02)),
                   rot=(0, rnd.uniform(-1, 1), rnd.uniform(-2, 2))), "plank")
    for k in range(5):
        y = py0 + 0.2 + (py1 - py0 - 0.4) * k / 4
        for sx in (-1, 1):
            a.add(cyl(0.15, 0.17, 3.6, 10, loc=(sx * 1.3, y, -2.5)), "wood_grey")
            a.add(torus(0.17, 0.04, 12, 5, loc=(sx * 1.3, y, zf - 0.6)), "rope", sharp=None)
    # props: nets, crate of fish, rope coil, buoy, lantern pole at the end
    # a real drying net on the right wall (behind the window): pole on two pegs, sagging mesh, cork floats
    fishing_net(a, wall_mat("right", w, d, -1.05, 0.0, zf + 2.55), 1.5, 1.5)
    crate(a, Matrix.Translation(Vector((-0.6, py0 + 1.2, zf + 0.06))), 0.6)
    produce_pile(a, Matrix.Translation(Vector((-0.6, py0 + 1.2, zf + 0.5))), "cloth_blue", n=4, r=0.09, spread=0.15, seed=2)
    a.add(torus(0.28, 0.07, 18, 6, loc=(0.6, py0 + 3.0, zf + 0.12)), "rope", sharp=None)
    a.add(torus(0.18, 0.07, 18, 6, loc=(0.6, py0 + 3.0, zf + 0.25)), "rope", sharp=None)
    a.add(sphere(0.28, 14, 8, loc=(1.6, py0 + 4.0, zf - 0.6)), "cloth_red", sharp=None)
    a.add(torus(0.28, 0.06, 16, 5, loc=(1.6, py0 + 4.0, zf - 0.6)), "paint_white", sharp=None)
    a.add(tube([(-1.1, py1 - 0.4, zf), (-1.1, py1 - 0.4, zf + 2.4), (-0.7, py1 - 0.4, zf + 2.6)], 0.07, sides=6), "timber", sharp=None)
    lantern(a, Matrix.Translation(Vector((-0.7, py1 - 0.4, zf + 1.95))), 0.45)
    barrel(a, Matrix.Translation(Vector((1.2, py0 + 0.6, zf + 0.06))), 0.8, mat="wood_grey")
    hanging_sign(a, "front", w, d, -1.6, zf + 2.9, em_fish_sign, board="wood_dark")
    a.export("buildings")


# ======================================================================================= villager shops
def florist():
    a = Asset("florist", 209)
    w, d, zt = 6.6, 5.6, 3.9
    stone_plinth(a, w, d, 0.7, seed=12)
    walls(a, w, d, 0.6, zt, "plaster_green", seed=12)
    timber_frame(a, w, d, 0.6, zt, openings={"front": [(-1.2, 2.2), (1.6, 2.0)], "back": [(0, 1.4)]}, seed=12)
    # ENV_BRIEF: two-storey plaza shop (eaves >= 6.4 m): jettied upper floor on joists, upper window row
    z2 = zt + 3.0
    W2, D2 = w + 0.5, d + 0.5
    walls(a, W2, D2, zt, z2, "plaster_green", seed=13)
    for side in ("front", "back"):
        L = W2
        for i in range(int(L / 0.7)):
            put(a, rbox(0.18, 0.4, 0.18, bev=0.05, loc=(0, 0.05, 0)), "timber", wall_mat(side, W2, D2, -L / 2 + (i + 0.5) * L / int(L / 0.7), 0, zt - 0.05))
    timber_frame(a, W2, D2, zt, z2, openings={"front": [(-1.7, 1.4), (0.0, 1.4), (1.7, 1.4)], "back": [(-1.4, 1.4), (1.4, 1.4)]}, seed=13)
    for k, u in enumerate((-1.7, 0.0, 1.7)):
        window_arch(a, "front", W2, D2, u, zt + 0.85, 0.85, 1.2, shutters="door_teal", seed=180 + k)
    for k, u in enumerate((-1.4, 1.4)):
        window_arch(a, "back", W2, D2, u, zt + 0.85, 0.85, 1.2, shutters="door_teal", flowers=False, seed=184 + k)
    shell(a, W2, D2, z2, 3.4, "plaster_green", "roof_plum", seed=12)
    door(a, "front", w, d, -1.2, mat="door_teal", seed=12)
    window_arch(a, "front", w, d, 1.6, 1.2, 1.6, 1.7, shutters=None, seed=80)
    window_arch(a, "back", w, d, 0.0, 1.3, 1.0, 1.4, shutters="door_teal", seed=81)
    window_round(a, "right", W2, D2, 0, z2 + 1.0, 0.4, flowers=False)
    chimney(a, 2.3, -1.4, 3.0, 11.2, seed=12)
    # greenhouse lean-to on the left
    gx = -w / 2 - 1.5
    a.add(rbox(3.0, 4.2, 0.4, bev=0.08, loc=(gx, 0, 0.2)), "stone_warm")
    for sy in (-1, 0, 1):
        for sx in (-1, 1):
            a.add(rbox(0.1, 0.1, 2.4, bev=0.03, loc=(gx + sx * 1.4, sy * 2.0, 1.6)), "paint_white")
    # mullioned glass walls: individual panes + white glazing bars, plants visible through the glass
    for side_x in (-1.4, 1.4):
        for k in range(5):
            y = -2.0 + (k + 0.5) * 0.8
            a.add(rbox(0.03, 0.74, 1.95, loc=(gx + side_x, y, 1.4)), "glass", sharp=None)
    for side_y in (-2.0, 2.0):
        for k in range(4):
            x = gx - 1.4 + (k + 0.5) * 0.7
            a.add(rbox(0.64, 0.03, 1.95, loc=(x, side_y, 1.4)), "glass", sharp=None)
    for k in range(6):
        y = -2.0 + k * 0.8
        for side_x in (-1.4, 1.4):
            a.add(rbox(0.06, 0.06, 2.0, bev=0.015, loc=(gx + side_x, y, 1.4)), "paint_white")
    for side_x in (-1.4, 1.4):
        for z in (0.42, 1.4, 2.38):
            a.add(rbox(0.07, 4.05, 0.06, bev=0.015, loc=(gx + side_x, 0, z)), "paint_white")
    for side_y in (-2.0, 2.0):
        for z in (0.42, 1.4, 2.38):
            a.add(rbox(2.85, 0.07, 0.06, bev=0.015, loc=(gx, side_y, z)), "paint_white")
    for k in range(4):
        # hanging pots + a potting bench inside
        a.add(rbox(2.2, 0.5, 0.08, bev=0.02, loc=(gx, -1.5 + k * 0.0, 0.95)), "wood_honey") if k == 0 else None
    P = []
    for i in range(3):
        y = -2.1 + 4.2 * i / 2
        P.append([Vector((gx - 1.6, y, 2.8)), Vector((gx, y, 3.4)), Vector((gx + 1.55, y, 3.9))])
    a.add(grid_slab(P, 0.03), "glass", sharp=60)
    for i in range(5):
        a.add(rbox(0.08, 4.2, 0.08, bev=0.02, loc=(gx - 1.5 + i * 0.75, 0, 2.85 + i * 0.27)), "paint_white")
    for i in range(6):
        bush(a, Matrix.Translation(Vector((gx + (-0.8 if i % 2 else 0.8), -1.5 + (i // 2) * 1.5, 0.4))), 0.38,
             "leaf_bush", seed=50 + i, flowers=["petal_pink", "petal_red", "petal_yellow", "petal_purple"], obj="Body")
    # tiered plant stand in front with pots
    sx0 = 1.6
    for t in range(3):
        a.add(rbox(2.2 - t * 0.4, 0.45, 0.1, bev=0.03, loc=(sx0, d / 2 + 1.2 - t * 0.3, 0.35 + t * 0.4)), "wood_honey")
        for i in range(4 - t):
            x = sx0 - (1.0 - t * 0.2) + i * (2.0 - t * 0.4) / max(1, 3 - t)
            z = 0.4 + t * 0.4
            a.add(cyl(0.14, 0.17, 0.22, 10, loc=(x, d / 2 + 1.2 - t * 0.3, z)), "chimney_pot")
            a.add(blob(0.15, loc=(x, d / 2 + 1.2 - t * 0.3, z + 0.3), sub=1, amp=0.2, seed=t * 10 + i), "leaf_bush", sharp=None)
            a.add(blob(0.08, loc=(x, d / 2 + 1.24 - t * 0.3, z + 0.42), sub=1, amp=0.2, seed=i),
                  ["petal_pink", "petal_yellow", "petal_blue", "petal_red"][(i + t) % 4], sharp=None)
    for sgn in (-1, 1):
        a.add(rbox(0.1, 0.4, 1.2, bev=0.03, loc=(sx0 + sgn * 1.05, d / 2 + 1.0, 0.6)), "wood_honey")
    # climbing roses on the front wall
    rnd = random.Random(12)
    for k in range(14):
        u = -2.9 + rnd.uniform(-0.2, 0.3)
        z = 0.8 + k * 0.22
        put(a, blob(0.2, loc=(0, 0.1, 0), scale=(1, 0.5, 1), sub=1, amp=0.25, seed=k), "leaf_ivy", wall_mat("front", w, d, u + 0.25 * math.sin(k), 0, z), sharp=None)
        if k % 2 == 0:
            put(a, blob(0.08, loc=(0.05, 0.2, 0.05), sub=1, amp=0.2, seed=k), "petal_red", wall_mat("front", w, d, u + 0.25 * math.sin(k), 0, z), sharp=None)
    hanging_sign(a, "front", w, d, 3.0, 3.5, em_flower)
    a.export("buildings")


def _barn_bay(a, M):
    """Shallow workshop bay behind the open barn doorway (wall frame M: +y out of the wall): plank floor, back wall
    with a tool board, side walls, low ceiling, all facing inward, plus the timber arch frame round the opening."""
    D, W, H = 2.4, 3.1, 3.7
    bay = rbox(W, D, H, bev=0.0, seg=1, loc=(0, -D / 2 - 0.02, H / 2 + 0.02))
    bmesh.ops.delete(bay, geom=[f for f in bay.faces if f.normal.y > 0.9], context="FACES")   # open front
    bmesh.ops.reverse_faces(bay, faces=bay.faces[:])                                         # seen from inside
    put(a, bay, "wood_dark", M.copy(), sharp=30)
    for k in range(6):                                                                       # floor planks
        put(a, rbox(W - 0.1, 0.38, 0.04, bev=0.01, loc=(0, -0.25 - k * 0.4, 0.04)), "plank", M.copy())
    put(a, rbox(2.2, 0.05, 1.2, bev=0.02, loc=(0, -D + 0.06, 1.7)), "wood_honey", M.copy())  # tool board
    for k, x in enumerate((-0.8, -0.35, 0.15, 0.6)):
        put(a, rbox(0.05, 0.05, 0.55 + 0.1 * (k % 2), bev=0.01, loc=(x, -D + 0.12, 1.75)), "wood", M.copy())
        put(a, rbox(0.2 if k % 2 else 0.12, 0.04, 0.1, bev=0.01, loc=(x, -D + 0.13, 2.05 + 0.05 * (k % 2))), "iron_black", M.copy())
    put(a, rbox(1.8, 0.7, 0.08, bev=0.02, loc=(0, -D + 0.45, 0.9)), "wood_honey", M.copy())  # workbench
    for x in (-0.8, 0.8):
        put(a, rbox(0.08, 0.6, 0.86, bev=0.02, loc=(x, -D + 0.45, 0.45)), "wood", M.copy())
    lantern(a, M @ Matrix.Translation(Vector((0.0, -1.0, 3.0))), 0.5)
    pts = [Vector((1.62, 0.1, 0))] + [Vector((x, 0.1, z)) for x, z in arch_profile(3.24, 3.72, 12)[2:]] + [Vector((-1.62, 0.1, 0))]
    put(a, tube(pts, 0.17, sides=7), "timber", M.copy(), sharp=None)


def _barn_doors(a, M):
    for sgn in (-1, 1):
        dm = M @ Matrix.Translation(Vector((sgn * 1.55, 0.1, 0))) @ Matrix.Rotation(math.radians(sgn * -100), 4, "Z")
        put(a, rbox(1.5, 0.1, 3.0, bev=0.04, loc=(sgn * -0.75, 0, 1.5)), "door_green", dm.copy())
        put(a, rbox(1.4, 0.06, 0.12, bev=0.02, loc=(sgn * -0.75, 0.06, 0.6)), "wood_dark", dm.copy())
        put(a, rbox(1.4, 0.06, 0.12, bev=0.02, loc=(sgn * -0.75, 0.06, 2.4)), "wood_dark", dm.copy())
        put(a, rbox(1.75, 0.06, 0.12, bev=0.02, loc=(sgn * -0.75, 0.06, 1.5), rot=(0, sgn * 48, 0)), "wood_dark", dm.copy())


def carpenter():
    a = Asset("carpenter", 210)
    w, d, zt = 8.0, 6.6, 4.4
    stone_plinth(a, w, d, 0.5, seed=13, rows=1)
    walls(a, w, d, 0.4, zt, "wood_honey", seed=13, bulge=0.03)
    rnd = random.Random(13)
    # horizontal clapboards
    for side in ("front", "back", "right", "left"):
        L = w if side in ("front", "back") else d
        for i in range(int((zt - 0.5) / 0.32)):
            z = 0.55 + i * 0.32
            if side == "front" and z < 3.6:
                for seg in ((-L / 2, -1.6), (1.6, L / 2)):
                    put(a, rbox(seg[1] - seg[0] - 0.05, 0.08, 0.3, bev=0.03, loc=(0, 0.02, 0), rot=(4, 0, 0)), "wood_honey" if i % 2 else "wood",
                        wall_mat(side, w, d, (seg[0] + seg[1]) / 2, 0, z))
                continue
            put(a, rbox(L - 0.2, 0.08, 0.3, bev=0.03, loc=(0, 0.02, 0), rot=(4, 0, 0)), "wood_honey" if i % 2 else "wood", wall_mat(side, w, d, 0, 0, z))
    timber_frame(a, w, d, 0.4, zt, openings={"front": [(0, 3.4)], "back": [(0, 1.4)], "right": [(0, 1.4)], "left": [(0, 1.4)]}, seed=13, braces=False, studs=4.0)
    shell(a, w, d, zt, 3.8, "wood_honey", "roof_moss", seed=13)
    # wide open barn doorway with doors swung open (owner P48): a real opening through the front wall onto a shallow lit
    # workshop bay (floor, back wall with tools, side walls), not a flat dark plate on a solid wall
    M = wall_mat("front", w, d, 0, 0.0, 0.0)
    add_door_volume(a, M, -1.5, 1.5, -0.6, 0.45, 0.02, 3.6 - 0.45, "open")
    with door_scope(a):
        _barn_bay(a, M)
    with door_scope(a):
        _barn_doors(a, M)
    window_round(a, "front", w, d, 0, 5.4, 0.5, flowers=False)
    window_arch(a, "right", w, d, 0, 1.4, 1.0, 1.4, shutters="door_green", seed=90)
    window_arch(a, "left", w, d, 0, 1.4, 1.0, 1.4, shutters="door_green", seed=91)
    # log pile, plank stack, sawhorse with a log
    for row, n in enumerate((4, 3, 2)):
        for i in range(n):
            y = -1.8 + (i + row * 0.5) * 0.62
            a.add(cyl(0.3, 0.3, 2.4, 14, loc=(w / 2 + 0.3, y + 1.0, 0.3 + row * 0.52), rot=(0, 90, 0), bev=0.04), "bark")
            a.add(cyl(0.27, 0.27, 2.42, 14, loc=(w / 2 + 0.29, y + 1.0, 0.3 + row * 0.52), rot=(0, 90, 0)), "log_end")
    for i in range(6):
        a.add(rbox(2.6, 0.35, 0.08, bev=0.02, loc=(-w / 2 - 0.8, 0.3, 0.06 + i * 0.09), rot=(0, 0, 90 + rnd.uniform(-3, 3))), "plank")
    sx, sy = -2.8, d / 2 + 1.4
    for k in (-0.6, 0.6):
        for sgn in (-1, 1):
            a.add(rbox(0.08, 0.08, 1.0, bev=0.02, loc=(sx + k, sy + sgn * 0.2, 0.45), rot=(sgn * 18, 0, 0)), "wood")
    a.add(rbox(1.6, 0.12, 0.12, bev=0.03, loc=(sx, sy, 0.9)), "wood")
    a.add(cyl(0.22, 0.22, 2.2, 14, loc=(sx - 1.1, sy, 1.12), rot=(0, 90, 0), bev=0.03), "bark")
    hanging_sign(a, "front", w, d, 2.6, 3.8, em_saw)
    a.export("buildings")


def tailor():
    """Tailor's house: tall and narrow, jettied upper floor, big bay shop window with a dress form."""
    a = Asset("tailor", 211)
    w, d = 6.0, 5.6
    z1, z2 = 3.9, 7.2
    stone_plinth(a, w, d, 0.7, seed=14)
    walls(a, w, d, 0.6, z1, "plaster_blue", seed=14)
    quoins(a, w, d, 0.6, z1, seed=14)
    W2, D2 = w + 0.5, d + 0.5
    walls(a, W2, D2, z1, z2, "plaster_pink", seed=15)
    joists(a, W2, D2, z1 - 0.05, "front")
    timber_frame(a, W2, D2, z1, z2, openings={"front": [(-1.4, 1.6), (1.4, 1.6)], "back": [(0, 1.6)]}, seed=14)
    shell(a, W2, D2, z2, 4.0, "plaster_pink", "roof_teal", seed=14, overhang=0.7)
    door(a, "front", w, d, 1.7, dw=1.5, mat="door_red", seed=14)
    # bay window
    M = wall_mat("front", w, d, -1.0, 0, 0.9)
    put(a, rbox(2.6, 0.9, 0.5, bev=0.1, loc=(0, 0.4, 0)), "wood_dark", M.copy())
    put(a, rbox(2.4, 0.7, 2.0, bev=0.05, loc=(0, 0.42, 1.25)), "window_glow", M.copy())
    for x in (-1.2, -0.4, 0.4, 1.2):
        put(a, rbox(0.1, 0.1, 2.1, bev=0.03, loc=(x, 0.8, 1.25)), "wood_dark", M.copy())
    put(a, rbox(2.8, 1.0, 0.25, bev=0.08, loc=(0, 0.45, 2.35)), "wood_dark", M.copy())
    put(a, blob(0.25, loc=(0.0, 0.9, 1.4), scale=(1, 0.75, 1.3), sub=2, amp=0.04), "cloth_purple", M.copy(), sharp=None)
    for i in range(6):
        put(a, rbox(0.42, 0.16, 0.08, bev=0.03, loc=(-1.05 + i * 0.42, 1.0, 2.45), rot=(-25, 0, 0)), "cloth_pink" if i % 2 else "cloth_cream", M.copy())
    window_arch(a, "front", W2, D2, -1.4, 4.6, 1.0, 1.5, shutters="door_red", seed=100)
    window_arch(a, "front", W2, D2, 1.4, 4.6, 1.0, 1.5, shutters="door_red", seed=101)
    window_arch(a, "back", W2, D2, 0.0, 4.6, 1.0, 1.5, shutters="door_red", seed=102)
    window_round(a, "right", W2, D2, 0, 8.6, 0.45, flowers=False)
    window_round(a, "left", w, d, 0, 2.2, 0.5, seed=103)
    chimney(a, -2.2, -1.6, 4.0, 11.8, lean=0.015, seed=14)
    hanging_sign(a, "front", w, d, -2.9, 3.4, em_needle)
    a.export("buildings")


def library():
    """Library with an observatory tower: hall + round tower with a domed roof and brass telescope."""
    a = Asset("library", 212)
    w, d, zt = 7.0, 6.0, 4.6
    stone_plinth(a, w, d, 0.8, seed=15)
    walls(a, w, d, 0.7, zt, "plaster_blue", seed=15)
    quoins(a, w, d, 0.7, zt, seed=15)
    timber_frame(a, w, d, zt - 0.6, zt, seed=15, braces=False, studs=10)
    shell(a, w, d, zt, 3.4, "plaster_blue", "roof_slate", seed=15, timbers=False)
    door(a, "front", w, d, -0.6, dw=1.8, dh=3.2, mat="door_blue", seed=15)
    for u in (1.9,):
        window_arch(a, "front", w, d, u, 1.4, 1.1, 2.2, shutters=None, seed=110)
    for u in (-1.6, 1.6):
        window_arch(a, "back", w, d, u, 1.4, 1.1, 2.2, shutters=None, flowers=False, seed=111)
    window_round(a, "left", w, d, 0, 5.6, 0.5, flowers=False)
    # observatory tower on the right
    tx = w / 2 + 1.6
    T = Matrix.Translation(Vector((tx, -0.4, 0)))
    TH = 14.5                      # ENV_BRIEF: the tower is the village skyline landmark (17-18 m with the dome)
    b = Asset("_tmp")
    round_tower(b, 2.4, 2.1, 0.0, TH, "stone_cool", seed=16, bulge=0.03)
    round_stones(b, 2.45, 0.1, 2.0, "cobble", seed=16, size=0.5)
    b.add(torus(2.2, 0.18, 36, 8, loc=(0, 0, TH)), "stone", sharp=None)
    for zb in (2.1, 5.2, 8.3, 11.4):
        rb = (2.4 + (2.1 - 2.4) * zb / TH) * (1 + 0.03 * math.sin(math.pi * zb / TH))
        b.add(torus(rb, 0.13, 36, 6, loc=(0, 0, zb)), "timber", sharp=None)
    dome = sphere(2.25, 28, 14, loc=(0, 0, TH))
    bmesh.ops.delete(dome, geom=[v for v in dome.verts if v.co.z < TH - 0.05], context="VERTS")
    b.add(dome, "roof_blue", sharp=None)
    for i in range(8):
        ang = 2 * math.pi * i / 8
        pts = [Vector((math.cos(ang) * 2.27 * math.cos(t), math.sin(ang) * 2.27 * math.cos(t), TH + 2.27 * math.sin(t))) for t in [k * 0.15 for k in range(11)]]
        b.add(tube(pts, 0.06, sides=5), "brass", sharp=None)
    b.add(rbox(0.8, 2.4, 1.4, bev=0.1, loc=(0, 1.2, TH + 1.4), rot=(-35, 0, 0)), "iron_black")
    b.add(cyl(0.22, 0.32, 2.4, 14, loc=(0, 1.0, TH + 1.4), rot=(-55, 0, 0), bev=0.04), "brass")
    b.add(sphere(0.18, 10, 6, loc=(0, 0, TH + 2.3)), "gold_paint", sharp=None)
    star_m = Matrix.Translation(Vector((0, 0, TH + 2.55)))
    for k in range(8):
        R = Matrix.Rotation(math.radians(k * 45), 4, "Y")
        b.add(cyl(0.05, 0.0, 0.35 if k % 2 == 0 else 0.22, 4, loc=(0, 0, 0)), "star_glow")
        bmesh.ops.transform(b.parts["Body"][-1][0], matrix=star_m @ R, verts=b.parts["Body"][-1][0].verts)
    for i, z in enumerate((3.2, 6.6, 9.8, 12.6)):
        rz = (2.4 + (2.1 - 2.4) * z / TH) * (1 + 0.03 * math.sin(math.pi * z / TH)) + 0.02
        M = Matrix.Rotation(math.radians(i * 40 - 20), 4, "Z") @ Matrix.Translation(Vector((0, rz, z)))
        put(b, prism(arch_profile(0.8, 1.4, 8), 0.1, axis="y"), "window_glow", M.copy())
        put(b, tube([Vector((0.45, 0.08, 0))] + [Vector((x, 0.08, zz)) for x, zz in arch_profile(0.9, 1.45, 8)[2:]] + [Vector((-0.45, 0.08, 0))], 0.07, sides=6), "wood_dark", M.copy(), sharp=None)
    for bm, m, t in b.parts["Body"]:
        bmesh.ops.transform(bm, matrix=T, verts=bm.verts)
        a.parts.setdefault("Body", []).append((bm, m, t))
    # book stacks + a bench outside
    for i in range(4):
        a.add(rbox(0.5, 0.35, 0.1, bev=0.03, loc=(-2.7, d / 2 + 0.7, 0.05 + i * 0.1), rot=(0, 0, i * 17)),
              ["cloth_purple", "cloth_red", "cloth_teal", "cloth_yellow"][i])
    hanging_sign(a, "front", w, d, -2.4, 3.6, em_book)
    a.export("buildings")


def cottage_stone():
    a = Asset("cottage_stone", 213)
    w, d, zt = 6.6, 5.6, 3.7
    stone_plinth(a, w, d, 0.6, mat="stone", seed=17)
    walls(a, w, d, 0.5, zt, "stone_warm", seed=17, bulge=0.05)
    quoins(a, w, d, 0.5, zt, mat="stone", seed=17)
    stone_scatter(a, w, d, 0.5, zt, mat="cobble", per_m2=1.1, seed=17,
                  avoid={"front": [(0.0, 2.2, 3.4), (-2.1, 1.3, 3.0), (2.1, 1.3, 3.0)], "back": [(0, 1.4, 3.0)], "right": [(0, 1.3, 3.2)], "left": [(0, 1.3, 3.2)]})
    shell(a, w, d, zt, 3.3, "plaster", "roof_blue", seed=17)
    door(a, "front", w, d, 0.0, mat="door_green", frame="wood_dark", seed=17)
    window_round(a, "front", w, d, -2.1, 2.1, 0.5, seed=171)
    window_round(a, "front", w, d, 2.1, 2.1, 0.5, seed=172)
    window_arch(a, "back", w, d, 0.0, 1.3, 0.9, 1.3, shutters="door_green", seed=173)
    window_round(a, "right", w, d, 0, 2.2, 0.45, seed=174)
    window_round(a, "left", w, d, 0, 4.6, 0.4, flowers=False)
    chimney(a, -2.4, -1.4, 2.6, 7.9, mat="stone", lean=0.02, seed=17)
    bush(a, Matrix.Translation(Vector((-3.0, 3.3, 0))), 0.55, "leaf_bush_dark", seed=17, flowers=["petal_blue", "petal_white"], obj="Body")
    a.export("buildings")


def cottage_round():
    """Round storybook cottage with a big witch-hat thatch roof and a dormer."""
    a = Asset("cottage_round", 214)
    R = 3.0
    round_tower(a, R + 0.15, R + 0.1, 0.0, 0.8, "stone_warm", seed=18, bulge=0.0)
    round_stones(a, R + 0.2, 0.05, 0.75, "cobble", seed=18, size=0.45)
    round_tower(a, R, R - 0.15, 0.7, 3.8, "plaster_yellow", seed=19, bulge=0.06)
    for i in range(10):
        ang = 2 * math.pi * i / 10 + 0.31
        if abs(math.degrees(ang) % 360 - 90) < 25:
            continue
        a.add(tube([(math.cos(ang) * (R + 0.1), math.sin(ang) * (R + 0.1), 0.8), (math.cos(ang) * (R - 0.05), math.sin(ang) * (R - 0.05), 3.75)], 0.1, sides=6), "timber", sharp=None)
    a.add(torus(R - 0.1, 0.13, 40, 6, loc=(0, 0, 3.78)), "timber", sharp=None)
    cone_roof(a, R - 0.1, 4.6, 3.7, "thatch", rows=5, overhang=0.8, seed=18, flare=0.6)
    W = D = 2 * R + 0.3
    door(a, "front", W, D, 0.0, dw=1.6, dh=3.0, mat="door_red", frame="wood_dark", seed=18)
    for side, z, r in (("right", 2.2, 0.5), ("left", 2.2, 0.5), ("back", 2.2, 0.5)):
        window_round(a, side, W, D, 0.0, z, r, seed=hash(side) % 100)
    # dormer with a round window poking out of the roof
    dz = 5.0
    a.add(rbox(1.3, 1.6, 1.3, bev=0.2, seg=2, loc=(0, R - 0.6, dz)), "plaster_yellow")
    db = blob(1.0, loc=(0, R - 0.5, dz + 0.65), scale=(0.95, 1.1, 0.55), sub=3, amp=0.08, seed=4)
    a.add(db, "thatch", sharp=None)
    M = Matrix.Translation(Vector((0, R + 0.32, dz)))
    put(a, torus(0.38, 0.07, 18, 6, rot=(90, 0, 0), loc=(0, 0.02, 0)), "wood_dark", M.copy(), sharp=None)
    put(a, cyl(0.38, 0.38, 0.05, 18, rot=(-90, 0, 0), loc=(0, -0.03, 0)), "window_glow", M.copy())
    a.add(cyl(0.35, 0.3, 2.0, 10, loc=(1.6, -1.2, 6.3), bev=0.05), "stone")
    a.add(cyl(0.22, 0.26, 0.4, 10, loc=(1.6, -1.2, 8.2), bev=0.04), "chimney_pot")
    a.export("buildings")


ALL = {"cottage_stone": cottage_stone, "cottage_round": cottage_round, "windmill": windmill, "well": well, "lamp_post": lamp_post, "notice_board": notice_board,
       "market_stall": market_stall, "wardrobe_booth": wardrobe_booth, "bridge": bridge, "fishing_hut": fishing_hut,
       "florist": florist, "carpenter": carpenter, "tailor": tailor, "library": library}
