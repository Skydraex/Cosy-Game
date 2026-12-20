"""Farm props: soil_tilled (+ soil_watered), fence, fence_gate (child `Door`), chest (child `Lid`),
scarecrow, lamp_post (child `Light` = emissive lantern glass), workbench, sign.
Front faces Blender +Y (Godot -Z). Origin at base centre."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *


def soil(name, col="soil", ridge_col="soil_dark"):
    """2 x 2 m tilled patch, top of ridges at ~0.16. Three rounded furrow ridges run front-back."""
    m = Model(name)
    rnd = random.Random(3)
    m.add(box(1.94, 1.94, 0.07, bevel=0.035, seg=2, base=True), ridge_col)
    for k in range(3):
        x = -0.62 + 0.62 * k
        r = cyl(0.28, 0.28, 1.8, segs=10, rot=(90, 0, 0), loc=(x, 0.9, 0.05))
        long_edges = [e for e in r.edges if abs(e.verts[0].co.y - e.verts[1].co.y) > 1.0]
        bmesh.ops.subdivide_edges(r, edges=long_edges, cuts=5, use_grid_fill=False)
        for v in r.verts:
            v.co.x += rnd.uniform(-0.02, 0.02)
            v.co.z += rnd.uniform(-0.02, 0.025)
            v.co.y += rnd.uniform(-0.02, 0.02) if abs(v.co.y) < 0.85 else 0
        for v in r.verts:
            v.co.z = 0.05 + (v.co.z - 0.05) * 0.38
            v.co.x += 0.025 * math.sin(v.co.y * 4.0 + k * 1.7)
            if v.co.z < 0.05:
                v.co.z = 0.05
        m.add(r, col, grad_range=(0.03, 0.16), smooth=False)
    for k in range(10):
        x, y = rnd.uniform(-0.85, 0.85), rnd.uniform(-0.85, 0.85)
        m.add(rock(0.06, 0, 0.3, 10 + k, loc=(x, y, 0.1 if abs(((x + 0.62) % 0.62) - 0.31) > 0.15 else 0.05)), col, smooth=False)
    return m


def post(m, x, y, h, w=0.16, col="wood", cap=True):
    m.add(box(w, w, h, bevel=0.025, seg=1, loc=(x, y, 0), base=True), col)
    if cap:
        m.add(lathe([(w * 0.72, h), (0.0, h + w * 0.45)], 4, phase=math.pi / 4, loc=(x, y, 0)), col)


def fence():
    """2 m crooked storybook fence: rounded posts, bowed rails (posts sit exactly on x = +-1 so segments share them)."""
    m = Model("fence")
    for k, x in enumerate((-1.0, 1.0)):
        p = cyl(0.09, 0.08, 1.0, segs=8, bevel=0.03, loc=(x, 0, 0), rot=(0, 3 if k else -2, 0))
        m.add(p, "wood")
        m.add(sphere(0.085, 8, 4, loc=(x + (0.05 if k else -0.035), 0, 1.0), scale=(1, 1, 0.55)), "wood")
    for z, bow in ((0.38, 0.03), (0.74, -0.025)):
        r = cyl(0.065, 0.065, 2.0, segs=7, rot=(0, 90, 0), loc=(-1.0, 0, z))
        long_e = [e for e in r.edges if abs(e.verts[0].co.x - e.verts[1].co.x) > 1.0]
        bmesh.ops.subdivide_edges(r, edges=long_e, cuts=4, use_grid_fill=False)
        for v in r.verts:
            v.co.z += bow * math.cos(v.co.x * math.pi / 2)
            v.co.y *= 0.8
        m.add(r, "wood_light")
    return m


def fence_gate():
    m = Model("fence_gate")
    for x in (-1.0, 1.0):
        post(m, x, 0, 1.15, w=0.19, col="wood_dark")
    # door: frame + vertical planks + diagonal brace; hinge at x=-0.9
    g = "Door"
    W, x0 = 1.76, -0.88
    for k in range(5):
        x = x0 + 0.08 + k * (W - 0.16) / 4
        m.add(box(0.26, 0.05, 0.86, bevel=0.02, seg=1, loc=(x + 0.0, 0, 0.12), base=True), "wood_light", group=g)
        m.add(lathe([(0.13, 0.98), (0, 1.06)], 4, phase=math.pi / 4, scale=(1, 0.38, 1), loc=(x, 0, 0)), "wood_light", group=g)
    for z in (0.28, 0.82):
        m.add(box(W - 0.04, 0.07, 0.12, bevel=0.02, seg=1, loc=(x0 + W / 2, 0.045, z)), "wood", group=g)
    br = box(1.75, 0.07, 0.11, bevel=0.02, seg=1, loc=(x0 + W / 2, 0.05, 0.55), rot=(0, -math.degrees(math.atan2(0.5, W - 0.3)), 0))
    m.add(br, "wood", group=g)
    for z in (0.28, 0.82):
        m.add(box(0.14, 0.08, 0.09, bevel=0.015, loc=(x0 + 0.02, 0.06, z)), "iron_dark", mat="metal", group=g)
    m.add(box(0.08, 0.08, 0.14, bevel=0.015, loc=(x0 + W - 0.06, 0.07, 0.6)), "iron_dark", mat="metal", group=g)
    m.pivot(g, (x0, 0, 0))
    return m


CHEST_TIERS = {
    # name: (size scale, plank colours, lid colour, band colour, stud colour, lock colour, band material)
    "chest": (1.0, ("wood", "wood_light", "wood"), "wood_light", "iron_dark", "iron", "brass", "metal"),
    "chest_sturdy": (1.12, ("oak_bark", "wood", "oak_bark"), "wood", "iron_dark", "iron", "brass", "metal"),
    "chest_ironbound": (1.22, ("wood_dark", "wood", "wood_dark"), "wood_dark", "iron", "steel_hi", "iron", "metal"),
    "chest_grand": (1.32, ("wood_red", "maple_bark", "wood_red"), "wood_red", "gold", "gold_hi", "gold", "metal"),
    "chest_starlight": (1.4, ("elder_bark", "wood_dark", "elder_bark"), "elder_bark", "starsteel", "starglow", "starsteel", "shine"),
}


def chest(name="chest"):
    sc, planks, lidc, bandc, studc, lockc, bandm = CHEST_TIERS[name]
    m = Model(name)
    W, D, H = 1.0, 0.66, 0.46
    # body: three stacked planks with visible seams, plus iron bands studded with nails
    rnd = random.Random(12)
    for k in range(3):
        ph = H / 3
        m.add(box(W - 0.01 * k, D - 0.005 * (k % 2), ph - 0.012, bevel=0.025, seg=2, loc=(rnd.uniform(-0.006, 0.006), 0, k * ph + 0.006), base=True),
              planks[k], surf="wood")
    m.add(box(W - 0.08, D - 0.08, H - 0.02, base=True, loc=(0, 0, 0.01)), "wood_dark")  # core fills the seams
    for x in (-W / 2 + 0.06, W / 2 - 0.06):
        m.add(box(0.1, D + 0.03, H + 0.01, bevel=0.02, seg=1, loc=(x, 0, 0), base=True), bandc, mat=bandm)
        for z in (0.1, H - 0.08):
            for sy in (-1, 1):
                m.add(sphere(0.018, 6, 3, loc=(x, sy * (D / 2 + 0.016), z), scale=(1, 0.5, 1)), studc, mat="metal")
    m.add(box(W + 0.02, D + 0.02, 0.06, bevel=0.02, seg=1, loc=(0, 0, 0.0), base=True), "wood_dark")
    # lid (hinge at back top edge, y = -D/2)
    g = "Lid"
    prof = []
    segs = 6
    for i in range(segs + 1):
        a = math.pi * i / segs
        prof.append((math.cos(a) * D / 2, math.sin(a) * 0.2))
    # build half-cylinder lid along X
    bm = bmesh.new()
    rows = []
    for x in (-W / 2, W / 2):
        rows.append([bm.verts.new((x, y, H + z)) for (y, z) in prof])
    for i in range(segs):
        bm.faces.new((rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bevel_all(bm, 0.03, 1, angle=60)
    m.add(bm, lidc, group=g, grad_range=(H, H + 0.2), surf="wood")
    for x in (-W / 2 + 0.06, W / 2 - 0.06):
        band = bmesh.new()
        rows = []
        for dx in (-0.05, 0.05):
            rows.append([band.verts.new((x + dx, y * 1.04, H + z * 1.08)) for (y, z) in prof])
        for i in range(segs):
            band.faces.new((rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]))
        band.faces.new(rows[0])
        band.faces.new(list(reversed(rows[1])))
        bmesh.ops.recalc_face_normals(band, faces=band.faces)
        m.add(band, bandc, mat=bandm, group=g)
        for (yy, zz) in ((D / 2 * 0.85, 0.06), (0.0, 0.21), (-D / 2 * 0.85, 0.06)):
            m.add(sphere(0.018, 6, 3, loc=(x, yy * 1.04, H + zz * 1.08 + 0.012)), studc, mat="metal", group=g)
    # lock plate on the front
    m.add(box(0.16, 0.05, 0.18, bevel=0.02, loc=(0, D / 2 + 0.01, H - 0.02)), lockc, mat="metal", group=g)
    for sx in (-1, 1):
        m.add(sphere(0.014, 6, 3, loc=(sx * 0.055, D / 2 + 0.035, H + 0.04)), studc, mat="metal", group=g)
    tier = list(CHEST_TIERS).index(name)
    if tier >= 2:  # corner caps
        for sx in (-1, 1):
            for sy in (-1, 1):
                m.add(box(0.1, 0.1, 0.14, bevel=0.025, seg=2, loc=(sx * (W / 2 - 0.02), sy * (D / 2 - 0.02), 0.0), base=True), bandc, mat=bandm)
    if tier >= 3:  # little bun feet + gem on the lock
        for sx in (-1, 1):
            for sy in (-1, 1):
                m.add(sphere(0.06, 8, 5, loc=(sx * (W / 2 - 0.08), sy * (D / 2 - 0.08), 0.02), scale=(1, 1, 0.7)), bandc, mat="metal")
        m.add(lathe([(0, -0.012), (0.035, 0), (0.022, 0.015), (0, 0.02)], 6, rot=(-90, 0, 0), loc=(0, D / 2 + 0.04, H - 0.0)),
              "ribbon" if tier == 3 else "crystal", mat="shine" if tier == 3 else "glow", group=g, smooth=False)
    if tier == 4:  # star on the lid crown
        st = flat_shape([(0.07 * math.cos(math.pi / 2 + math.pi * i / 5) * (1 if i % 2 == 0 else 0.45),
                          0.07 * math.sin(math.pi / 2 + math.pi * i / 5) * (1 if i % 2 == 0 else 0.45)) for i in range(10)], 0.02,
                        rot=(0, 0, 0), loc=(0, 0, H + 0.205))
        m.add(st, "starglow", mat="glow", group=g, grad=False, smooth=False)
    m.add(cyl(0.025, 0.025, 0.02, segs=8, rot=(-90, 0, 0), loc=(0, D / 2 + 0.035, H - 0.04)), "black", group=g)
    m.pivot(g, (0, -D / 2, H))
    if sc != 1.0:
        m.xform(scale=sc)
    return m


def scarecrow():
    m = Model("scarecrow")
    post(m, 0, 0, 2.0, w=0.13, col="wood_dark", cap=False)
    m.add(box(1.5, 0.11, 0.11, bevel=0.02, loc=(0, 0, 1.45)), "wood_dark")
    # shirt (patchwork) on the cross
    body = lathe([(0.24, 0.85), (0.3, 0.9), (0.3, 1.2), (0.32, 1.45), (0.2, 1.58), (0, 1.6)], 8, scale=(1, 0.75, 1))
    m.add(body, "cloth_blue")
    for sx in (-1, 1):
        sl = cyl(0.13, 0.15, 0.45, segs=7, rot=(0, sx * 90, 0), loc=(sx * 0.22, 0, 1.45))
        m.add(sl, "cloth_blue")
        # straw tufts at the cuffs
        for k in range(5):
            a = k * 72
            m.add(cyl(0.03, 0.005, 0.18, segs=4, rot=(a * 0.2 - 20, sx * 90 + (k - 2) * 12, 0), loc=(sx * 0.66, 0, 1.45)), "straw")
    m.add(box(0.2, 0.04, 0.2, bevel=0.01, loc=(0.12, 0.23, 1.1), rot=(0, 10, 0)), "cloth_red")  # patch
    m.add(box(0.14, 0.04, 0.12, bevel=0.01, loc=(-0.15, 0.24, 1.3), rot=(0, -8, 0)), "cloth_yellow")
    # rope belt + straw skirt
    m.add(cyl(0.29, 0.29, 0.05, segs=8, loc=(0, 0, 0.95), rot=(0, 0, 0)), "rope")
    for k in range(10):
        a = 2 * math.pi * k / 10
        m.add(cyl(0.035, 0.006, 0.3, segs=4, rot=(180 + math.degrees(math.cos(a)) * 0.0 - 0, 0, 0), loc=(math.cos(a) * 0.24, math.sin(a) * 0.18, 0.92)), "straw")
    # head: burlap sack
    head = sphere(0.27, 10, 7, loc=(0, 0, 1.85), scale=(1, 0.95, 1.05))
    m.add(head, "burlap")
    m.add(cyl(0.12, 0.14, 0.1, segs=8, loc=(0, 0, 1.58)), "rope")
    # stitched face (+Y)
    for sx in (-1, 1):
        m.add(cyl(0.045, 0.045, 0.03, segs=8, rot=(-90, 0, 0), loc=(sx * 0.1, 0.245, 1.9)), "ink")
        m.add(sphere(0.045, 6, 3, loc=(sx * 0.16, 0.22, 1.8), scale=(1, 0.4, 0.6)), "blush", grad=False)
    smile = [(-0.1, 0.0), (-0.05, -0.04), (0.0, -0.05), (0.05, -0.04), (0.1, 0.0)]
    m.add(tube([(x, 0.255 - abs(x) * 0.2, 1.77 + z) for x, z in smile], radius=0.012, segs=4), "ink")
    # straw hat
    m.add(cyl(0.48, 0.44, 0.04, segs=14, bevel=0.012, loc=(0, 0, 2.02)), "straw")
    m.add(cyl(0.22, 0.19, 0.22, segs=12, bevel=0.03, loc=(0, 0, 2.04)), "straw")
    m.add(cyl(0.225, 0.225, 0.05, segs=12, loc=(0, 0, 2.06)), "cloth_red")
    # a crow friend on the arm
    m.add(sphere(0.09, 8, 5, loc=(0.55, 0, 1.6), scale=(1.3, 0.85, 0.9)), "black")
    m.add(sphere(0.065, 8, 5, loc=(0.47, 0.0, 1.7)), "black")
    m.add(cyl(0.025, 0.0, 0.07, segs=5, rot=(0, -90, 0), loc=(0.42, 0, 1.7)), "cloth_yellow")
    m.add(sphere(0.015, 5, 3, loc=(0.46, 0.05, 1.72)), "white", grad=False)
    m.add(cyl(0.05, 0.02, 0.1, segs=4, rot=(0, 70, 0), loc=(0.63, 0, 1.62)), "black")
    return m


def lamp_post():
    m = Model("lamp_post")
    m.add(box(0.36, 0.36, 0.14, bevel=0.03, base=True), "stone")
    m.add(cyl(0.08, 0.065, 2.4, segs=8, bevel=0.0, loc=(0, 0, 0.12)), "iron_dark", mat="metal")
    for z in (0.3, 2.45):
        m.add(cyl(0.11, 0.11, 0.06, segs=8, bevel=0.015, loc=(0, 0, z)), "iron_dark", mat="metal")
    # bracket arm toward +Y
    m.add(tube([(0, 0, 2.3), (0, 0.25, 2.5), (0, 0.45, 2.5)], radius=0.035, segs=6), "iron_dark", mat="metal")
    m.add(tube([(0, 0.0, 2.0), (0, 0.2, 2.25), (0, 0.32, 2.48)], radius=0.022, segs=5), "iron_dark", mat="metal")
    # lantern hanging at y=0.45
    lx, ly, lz = 0, 0.45, 2.0
    m.add(cyl(0.03, 0.03, 0.12, segs=6, loc=(lx, ly, lz + 0.38)), "iron_dark", mat="metal")
    m.add(lathe([(0.2, lz + 0.36), (0.0, lz + 0.5)], 4, phase=math.pi / 4, loc=(lx, ly, 0)), "iron_dark", mat="metal")
    m.add(box(0.3, 0.3, 0.05, bevel=0.012, loc=(lx, ly, lz + 0.34)), "iron_dark", mat="metal")
    m.add(box(0.26, 0.26, 0.05, bevel=0.012, loc=(lx, ly, lz)), "iron_dark", mat="metal")
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.add(box(0.035, 0.035, 0.34, loc=(lx + sx * 0.12, ly + sy * 0.12, lz + 0.17)), "iron_dark", mat="metal")
    m.add(lathe([(0.0, lz + 0.02), (0.1, lz + 0.03), (0.11, lz + 0.17), (0.09, lz + 0.31), (0.0, lz + 0.32)], 4, phase=math.pi / 4, loc=(lx, ly, 0)),
          "glow_warm", mat="glow", group="Light", grad=False)
    m.pivot("Light", (lx, ly, lz + 0.17))
    return m


def workbench():
    m = Model("workbench")
    W, D, H = 2.0, 0.9, 1.0
    # top: three planks
    for k in range(3):
        y = -D / 2 + D / 6 + k * D / 3
        m.add(box(W, D / 3 - 0.02, 0.1, bevel=0.025, seg=1, loc=(0, y, H - 0.05)), "wood_light" if k != 1 else "wood")
        for sx in (-1, 1):
            for dy in (-0.07, 0.07):
                m.add(sphere(0.014, 6, 3, loc=(sx * (W / 2 - 0.15), y + dy, H + 0.002), scale=(1, 1, 0.5)), "iron_dark", mat="metal")
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.add(box(0.13, 0.13, H - 0.1, bevel=0.02, seg=1, loc=(sx * (W / 2 - 0.15), sy * (D / 2 - 0.12), 0), base=True), "wood")
        m.add(box(0.1, D - 0.2, 0.1, bevel=0.02, seg=1, loc=(sx * (W / 2 - 0.15), 0, 0.25)), "wood_dark")
    # lower shelf with planks & logs
    m.add(box(W - 0.3, D - 0.2, 0.06, bevel=0.015, seg=1, loc=(0, 0, 0.3)), "wood_dark")
    for k in range(3):
        m.add(box(0.9, 0.18, 0.05, bevel=0.012, seg=1, loc=(-0.35, -0.15 + k * 0.17, 0.36 + (k % 2) * 0.05)), "wood_light")
    for k in range(2):
        m.add(cyl(0.1, 0.1, 0.55, segs=8, rot=(90, 0, 0), loc=(0.45 + k * 0.22, 0.27, 0.43)), "bark")
        m.add(cyl(0.085, 0.085, 0.01, segs=8, rot=(-90, 0, 0), loc=(0.45 + k * 0.22, 0.275, 0.43)), "log_end", grad=False)
    # vise on the right front corner
    vx = W / 2 - 0.25
    m.add(box(0.26, 0.12, 0.2, bevel=0.02, loc=(vx, D / 2 + 0.02, H + 0.06)), "iron_dark", mat="metal")
    m.add(box(0.26, 0.08, 0.2, bevel=0.02, loc=(vx, D / 2 + 0.16, H + 0.06)), "iron", mat="metal")
    m.add(cyl(0.025, 0.025, 0.35, segs=6, rot=(-90, 0, 0), loc=(vx, D / 2 + 0.05, H + 0.02)), "iron_dark", mat="metal")
    m.add(cyl(0.02, 0.02, 0.24, segs=6, rot=(0, 90, 0), loc=(vx - 0.12, D / 2 + 0.38, H + 0.02)), "iron_dark", mat="metal")
    # tools on the top: saw, mallet, square, nails
    saw = flat_shape([(0, 0), (0.55, 0.02), (0.55, 0.16), (0.0, 0.12)], 0.015, loc=(-0.75, -0.05, H + 0.01))
    m.add(saw, "iron", mat="metal", grad=False)
    m.add(box(0.18, 0.13, 0.035, bevel=0.012, loc=(-0.85, 0.02, H + 0.025)), "wood_red")
    m.add(box(0.26, 0.1, 0.1, bevel=0.025, loc=(0.1, 0.15, H + 0.05)), "wood_dark")
    m.add(cyl(0.025, 0.025, 0.34, segs=6, rot=(90, 0, 25), loc=(0.17, 0.0, H + 0.05)), "wood")
    m.add(flat_shape([(0, 0), (0.3, 0), (0.3, 0.05), (0.05, 0.05), (0.05, 0.2), (0, 0.2)], 0.012, loc=(-0.2, -0.3, H + 0.01)), "brass", mat="metal", grad=False)
    m.add(lathe([(0.06, 0), (0.06, 0.08), (0.0, 0.08)], 8, loc=(0.55, -0.2, H)), "iron_dark", mat="metal")
    # back board with hanging tools
    m.add(box(W - 0.2, 0.06, 0.7, bevel=0.02, seg=1, loc=(0, -D / 2 + 0.05, H), base=True), "wood")
    for sx in (-1, 1):
        m.add(box(0.1, 0.1, 0.8, bevel=0.02, seg=1, loc=(sx * (W / 2 - 0.15), -D / 2 + 0.05, H - 0.05), base=True), "wood_dark")
    for k, x in enumerate((-0.5, -0.1, 0.3, 0.6)):
        m.add(cyl(0.012, 0.012, 0.08, segs=4, rot=(-90, 0, 0), loc=(x, -D / 2 + 0.08, H + 0.55)), "iron_dark")
    m.add(cyl(0.025, 0.025, 0.45, segs=6, loc=(-0.5, -D / 2 + 0.12, H + 0.1)), "wood")
    m.add(box(0.22, 0.06, 0.08, bevel=0.015, loc=(-0.5, -D / 2 + 0.12, H + 0.52)), "iron", mat="metal")
    m.add(flat_shape([(-0.08, 0), (0.08, 0), (0.06, 0.25), (-0.06, 0.25)], 0.02, rot=(90, 0, 0), loc=(-0.1, -D / 2 + 0.11, H + 0.28)), "iron", mat="metal")
    m.add(cyl(0.02, 0.02, 0.3, segs=6, loc=(-0.1, -D / 2 + 0.11, H + 0.5)), "wood")
    for k in range(3):
        m.add(box(0.1, 0.04, 0.1, bevel=0.012, loc=(0.3 + k * 0.14, -D / 2 + 0.11, H + 0.48 - k * 0.05)), ["cloth_red", "cloth_blue", "cloth_yellow"][k])
    return m


def sign():
    m = Model("sign")
    post(m, 0, 0, 1.55, w=0.13, col="wood_dark")
    for k, z in enumerate((1.0, 1.29)):
        m.add(box(1.1 - 0.04 * k, 0.09, 0.28, bevel=0.035, seg=2, loc=(0.01 * k, 0.1, z)), ("wood_light", "wood")[k])
    for sx in (-1, 1):
        m.add(cyl(0.025, 0.025, 0.02, segs=6, rot=(-90, 0, 0), loc=(sx * 0.45, 0.16, 1.38)), "iron_dark", mat="metal")
        m.add(cyl(0.025, 0.025, 0.02, segs=6, rot=(-90, 0, 0), loc=(sx * 0.45, 0.16, 0.92)), "iron_dark", mat="metal")
    # grass tuft at the base
    rnd = random.Random(4)
    for k in range(6):
        a = k * 60
        m.add(leaf(0.22, 0.05, 0.01, 3, bend=10, fold=0.2, rot=(60, 0, a), loc=(0, 0, 0)), "grass")
    return m


def soft_slab(w, d, h, r, loc=(0, 0, 0), wobble=0.0, seed=0):
    """Pillowy rounded slab: bevelled box + subdivision smoothing + gentle wobble."""
    rnd = random.Random(seed)
    bm = box(w, d, h, bevel=r, seg=3, base=True, loc=loc)
    if wobble:
        for v in bm.verts:
            if v.co.z > loc[2] + h * 0.6:
                v.co.z += rnd.uniform(-wobble, wobble)
    return bm


def garden_plot():
    """1x1 tile (2 x 2 m) soil patch. Soil surface at y = 0.12."""
    m = Model("garden_plot")
    m.add(soft_slab(1.9, 1.9, 0.12, 0.06, wobble=0.012, seed=1), "soil", smooth=True, sharp=70, grad_range=(0, 0.12))
    rnd = random.Random(2)
    n = 18
    for k in range(n):
        t = k / n * 4
        side, f = int(t), t - int(t)
        x, y = [(-1 + 2 * f, -1), (1, -1 + 2 * f), (1 - 2 * f, 1), (-1, 1 - 2 * f)][side]
        m.add(rock(0.1, 0, 0.2, 10 + k, loc=(x * 0.97, y * 0.97, 0), scale=(1.2, 1.0, 0.7)), "stone_light" if k % 3 else "stone", smooth=False)
    for k in range(5):
        a = rnd.uniform(0, 6.28)
        m.add(leaf(0.18, 0.05, 0.01, 3, bend=10, fold=0.2, rot=(55, 0, math.degrees(a)), loc=(math.cos(a) * 1.0, math.sin(a) * 1.0, 0)), "grass")
    return m


def raised_bed(name, quality=False):
    """3x3 tiles (6 x 6 m) raised bed. Soil surface at y = 0.35. Tile centres at x,z in {-2, 0, 2}."""
    m = Model(name)
    W = 6.0
    H = 0.42
    m.add(soft_slab(W - 0.25, W - 0.25, 0.35, 0.08, wobble=0.015, seed=3), "soil", smooth=True, sharp=70, grad_range=(0, 0.35))
    rnd = random.Random(4)
    plank = "plank_paint" if quality else "oak_bark"
    plank2 = "sage" if quality else "wood"
    for side in range(4):
        rot = side * 90
        # two stacked rounded boards per side, slightly bowed
        for k, z in enumerate((0.0, 0.2)):
            bm = cyl(0.11, 0.11, W - 0.1, segs=8, rot=(0, 90, 0), loc=(-(W - 0.1) / 2, 0, 0))
            long_e = [e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) > 1.0]
            bmesh.ops.subdivide_edges(bm, edges=long_e, cuts=6, use_grid_fill=False)
            for v in bm.verts:
                v.co.y *= 0.75
                v.co.y += 0.03 * math.sin(v.co.x * 1.1 + side + k)  # hand-made bow
                v.co.z += 0.015 * math.sin(v.co.x * 2.3 + k)
            xf(bm, loc=(0, -(W / 2 - 0.08), 0.11 + z), )
            xf(bm, rot=(0, 0, rot))
            m.add(bm, plank if k == 0 else plank2, grad_range=(0, H))
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * (W / 2 - 0.08), sy * (W / 2 - 0.08)
            if quality:
                m.add(lathe([(0.2, 0), (0.22, 0.1), (0.18, 0.5), (0.2, 0.55), (0.12, 0.62), (0, 0.64)], 8, loc=(cx, cy, 0)), "stone_light")
                # flower tuft on top of each corner post
                for j in range(4):
                    a = j * 90 + 45
                    m.add(sphere(0.06, 6, 4, loc=(cx + math.cos(math.radians(a)) * 0.08, cy + math.sin(math.radians(a)) * 0.08, 0.66)),
                          ["flower_pink", "flower_yellow", "flower_white", "rose"][j], grad=False)
                m.add(sphere(0.12, 8, 5, loc=(cx, cy, 0.64), scale=(1, 1, 0.5)), "leaf")
            else:
                m.add(cyl(0.15, 0.13, 0.55, segs=8, bevel=0.04, loc=(cx, cy, 0)), "wood_dark")
                m.add(sphere(0.135, 8, 4, loc=(cx, cy, 0.55), scale=(1, 1, 0.45)), "wood_dark")
    if quality:
        # little brass plaque on the front
        m.add(box(0.5, 0.04, 0.2, bevel=0.03, seg=2, loc=(0, W / 2 + 0.02, 0.22)), "brass", mat="metal")
        m.add(sphere(0.05, 8, 4, loc=(0, W / 2 + 0.05, 0.22), scale=(1, 0.4, 1)), "leaf_light")
    return m


def soil_raw():
    """Untilled 1.94 m soil patch: a soft lumpy mound with clods (Farm: before tilling)."""
    m = Model("soil_raw")
    bm = soft_slab(1.94, 1.94, 0.09, 0.06, wobble=0.0, seed=5)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 0.4], cuts=3, use_grid_fill=True)
    rnd = random.Random(6)
    for v in bm.verts:
        if v.co.z > 0.05:
            v.co.z += 0.025 * math.sin(v.co.x * 3.1 + 1) * math.cos(v.co.y * 2.7) + rnd.uniform(-0.008, 0.008)
    m.add(bm, "soil", smooth=True, sharp=70, grad_range=(0, 0.12))
    for k in range(12):
        m.add(rock(0.055, 0, 0.3, 40 + k, loc=(rnd.uniform(-0.8, 0.8), rnd.uniform(-0.8, 0.8), 0.07)), "soil_dark", smooth=False)
    return m


if __name__ == "__main__":
    export(soil_raw(), "farm/soil_raw")
    export(garden_plot(), "farm/garden_plot")
    export(raised_bed("garden_bed"), "farm/garden_bed")
    export(raised_bed("quality_bed", True), "farm/quality_bed")
    export(soil("soil_tilled"), "farm/soil_tilled")
    export(soil("soil_watered", "soil_wet", "soil_dark"), "farm/soil_watered")
    export(fence(), "farm/fence")
    export(fence_gate(), "farm/fence_gate")
    for cname in CHEST_TIERS:
        export(chest(cname), "farm/" + cname)
    export(scarecrow(), "farm/scarecrow")
    export(lamp_post(), "farm/lamp_post")
    export(workbench(), "farm/workbench")
    export(sign(), "farm/sign")
