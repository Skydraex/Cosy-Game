"""SPEC v7.3 collector items + displays, v9 narrative decor, Hearth Token.
items/gems/<id>.glb, items/finds/<id>.glb, farm/displays/<id>[_t2|_t3].glb, farm/decor/<id>.glb, items/hearth_token.glb"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *
import gen_nodes as N
import gen_quest as Q

PAL.update({
    "garnet": ("#e8506a", "#a8243e"), "jade": ("#7fd8a0", "#3a9a6a"), "topaz": ("#ffc85a", "#e08a2a"),
    "sapphire": ("#5a8cff", "#2a48c8"), "velvet": ("#a83a5a", "#7a2440"), "velvet_blue": ("#3a5aa8", "#24387a"),
})


def cut_gem(r=0.12, col="garnet", segs=8, mat="gloss"):
    """Brilliant cut: table, crown, girdle, pavilion, with every edge softly rounded."""
    prof = [(0, 0), (r * 0.55, r * 0.55), (r, r * 0.95), (r, r * 1.05), (r * 0.62, r * 1.38), (0, r * 1.38)]
    bm = lathe(prof, segs, phase=math.pi / segs)
    bevel_all(bm, r * 0.16, 3)      # soft, tumbled edges: reads as a cosy polished gem, not hard low-poly
    return bm


def gem_item(name, col, kind="cut"):
    m = Model(name)
    if kind == "cut":
        bm = cut_gem(0.13, col)
        xf(bm, rot=(0, 25, 0), loc=(0, 0, 0.015))     # seated in the rock, not balancing on its point
        m.add(bm, col + "_g", mat="shine", smooth=True, sharp=28, surf="smooth")
        m.add(xf(lathe([(0, -0.03), (0.009, 0), (0, 0.03)], 4), loc=(0.07, -0.08, 0.2)), "starglow", mat="glow", grad=False, smooth=False)
        m.add(xf(lathe([(0, -0.016), (0.005, 0), (0, 0.016)], 4), loc=(-0.03, -0.1, 0.12)), "starglow", mat="glow", grad=False, smooth=False)
        # a little rough matrix rock it sits on
        m.add(rock(0.09, 1, 0.12, sum(map(ord, name)) % 99, scale=(1.6, 1.2, 0.5)), "stone", smooth=True, sharp=85)
    elif kind == "cabochon":
        m.add(sphere(0.13, 14, 8, loc=(0, 0, 0.0), scale=(1.2, 0.9, 0.55)), col, mat="gloss", surf="smooth")
        m.add(lathe([(0.0, 0.0), (0.17, 0.0), (0.18, 0.03), (0.0, 0.03)], 14, scale=(1.15, 0.85, 1)), "gold", mat="metal")
        m.xform(loc=(0, 0, 0.03))
    elif kind == "cluster":
        cols = [col + "_g", col + "_g", "crystal_pink_g"]
        for k, (dx, dy, h, r, t) in enumerate(((0, 0, 0.24, 0.06, (0, 0)), (0.07, 0.03, 0.17, 0.045, (14, 28)),
                                               (-0.07, 0.02, 0.15, 0.04, (12, -30)), (0.0, -0.07, 0.12, 0.035, (-30, 5)))):
            bm = lathe([(r * 0.9, 0), (r, 0.02), (r * 0.95, h * 0.75), (r * 0.3, h * 0.96), (0, h)], 6, phase=k * 0.5)
            bevel_all(bm, r * 0.22, 3)
            xf(bm, rot=(t[0], t[1], 0), loc=(dx, dy, 0.02))
            m.add(bm, cols[k % 3], mat="shine", smooth=True, sharp=28, surf="smooth")
        m.add(rock(0.1, 1, 0.12, 4, scale=(1.4, 1.2, 0.5)), "stone_dark", smooth=True, sharp=85)
    elif kind == "star":
        # starheart: a glowing heart-shaped gem cradled in a starsteel claw setting
        heart = []
        for i in range(24):
            t = 2 * math.pi * i / 24
            x = 16 * math.sin(t) ** 3
            y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
            heart.append((x * 0.009, y * 0.009))
        bm = flat_shape(heart, 0.08, rot=(90, 0, 0), loc=(0, 0, 0.17))
        bevel_all(bm, 0.034, 4, angle=30)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=0.6)
        m.add(bm, "heart_g", mat="shine", smooth=True, sharp=85, surf="smooth")
        ring = tube([(math.cos(a) * 0.2, 0.0, 0.17 + math.sin(a) * 0.2) for a in [2 * math.pi * k / 32 for k in range(33)]], radius=0.0035, segs=6, closed_ends=False)
        xf(ring, rot=(0, 0, 0))
        m.add(ring, "starglow", mat="glow", grad=False)
        for a in (0.6, 2.4, 4.4):
            m.add(xf(lathe([(0, -0.03), (0.009, 0), (0, 0.03)], 4), loc=(math.cos(a) * 0.2, 0.0, 0.17 + math.sin(a) * 0.2)), "starglow", mat="glow", grad=False, smooth=False)
        m.add(sphere(0.03, 8, 5, loc=(0, 0.05, 0.19)), "starglow", mat="glow")
        for k in range(5):
            a = 2 * math.pi * k / 5
            m.add(tube([(math.cos(a) * 0.06, math.sin(a) * 0.05, 0.02), (math.cos(a) * 0.12, math.sin(a) * 0.07, 0.1)], radii=[0.015, 0.008], segs=5),
                  "starsteel", mat="metal")
        m.add(lathe([(0, 0), (0.1, 0), (0.11, 0.02), (0.07, 0.04), (0, 0.04)], 12), "starsteel", mat="metal")
    return m


def bird_nest():
    m = Model("bird_nest")
    rnd = random.Random(3)
    for k in range(14):  # woven twig ring
        a0 = rnd.uniform(0, 2 * math.pi)
        pts = []
        for i in range(7):
            a = a0 + i * 0.35
            r = 0.17 + 0.02 * math.sin(i + k)
            pts.append((math.cos(a) * r, math.sin(a) * r, 0.04 + 0.05 * (k % 4) / 3 + 0.01 * math.sin(i * 2 + k)))
        m.add(tube(pts, radius=0.012, segs=4), "straw" if k % 3 else "bark", surf="straw")
    m.add(lathe([(0, 0.0), (0.16, 0.0), (0.17, 0.05), (0.14, 0.05), (0, 0.03)], 12), "straw")
    for k, (x, y) in enumerate(((-0.04, 0.02), (0.05, 0.03), (0.0, -0.05))):
        m.add(sphere(0.045, 10, 6, loc=(x, y, 0.07), scale=(1, 1, 1.25), rot=(20, 10 * k, 0)), "star_blue" if k != 1 else "white", mat="gloss", surf="skin")
    m.add(leaf(0.1, 0.05, 0.008, 3, bend=10, fold=0.3, rot=(30, 0, 220), loc=(0.12, 0.08, 0.1)), "leaf")
    return m


def amber():
    m = Model("amber")
    bm = rock(0.12, 1, 0.12, 21, flat_bottom=True, scale=(1.3, 1, 0.9))
    m.add(bm, "amber", mat="shine", smooth=True, sharp=80, surf="smooth")
    m.add(sphere(0.02, 6, 4, loc=(0.02, 0.06, 0.12), scale=(1.4, 1, 0.8)), "firefly_body")  # a tiny trapped bug
    for sx in (-1, 1):
        m.add(leaf(0.03, 0.02, 0.003, 2, bend=0, fold=0, rot=(0, 0, 90 * sx), loc=(0.02, 0.06, 0.13)), "wing_clear", grad=False)
    return m


def golden_acorn():
    m = Model("golden_acorn")
    m.add(lathe([(0, 0), (0.06, 0.02), (0.09, 0.08), (0.09, 0.14), (0.06, 0.16), (0, 0.16)], 12), "gold", mat="metal")
    m.add(lathe([(0.085, 0.13), (0.1, 0.15), (0.1, 0.19), (0.06, 0.22), (0, 0.225)], 12), "gold_dark", mat="metal")
    m.add(tube([(0, 0, 0.22), (0.01, 0, 0.26), (0.03, 0, 0.27)], radius=0.012, segs=4), "gold_dark", mat="metal")
    m.add(leaf(0.12, 0.08, 0.01, 3, bend=10, fold=0.3, rot=(20, 0, -60), loc=(0.02, 0, 0.25)), "leaf")
    return m.xform(scale=1.3)


def maple_sugar():
    m = Model("maple_sugar")
    rnd = random.Random(8)
    for k in range(6):
        s = rnd.uniform(0.05, 0.08)
        m.add(box(s, s, s, bevel=s * 0.25, seg=2, loc=(rnd.uniform(-0.08, 0.08), rnd.uniform(-0.08, 0.08), s / 2 + (0.05 if k > 3 else 0)),
                  rot=(rnd.uniform(0, 40), rnd.uniform(0, 40), rnd.uniform(0, 90))), "amber", mat="shine", surf="smooth")
    m.add(leaf(0.12, 0.12, 0.008, 3, bend=5, fold=0.2, rot=(5, 0, 140), loc=(0, 0, 0.005)), "maple_leaf")
    return m


def heartwood_knot():
    m = Model("heartwood_knot")
    bm = rock(0.15, 1, 0.1, 31, scale=(1.3, 1.0, 0.7))
    m.add(bm, "elder_bark", smooth=True, sharp=70, surf="bark")
    m.add(cyl(0.1, 0.1, 0.02, segs=14, loc=(0, 0.0, 0.205)), "wood_red", surf="endgrain", grad=False)
    heart = []
    for i in range(20):
        t = 2 * math.pi * i / 20
        heart.append((16 * math.sin(t) ** 3 * 0.003, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) * 0.003))
    m.add(flat_shape(heart, 0.01, loc=(0, 0, 0.222)), "ribbon", mat="shine", grad=False)
    return m


def star_sap():
    m = Model("star_sap")
    m.add(rock(0.12, 1, 0.12, 41, scale=(1.3, 1.0, 0.5)), "starwood_bark", smooth=True, sharp=70, surf="bark")
    m.add(lathe([(0, 0), (0.05, 0.01), (0.055, 0.05), (0.03, 0.1), (0, 0.13)], 10, loc=(0, 0, 0.05)), "star_blue", mat="glow", surf="smooth")
    for k in range(3):
        m.add(Q.flat_shape(Q.star2d(0.02, 0.008), 0.005, rot=(80, 0, k * 120), loc=(math.cos(k * 2.1) * 0.12, math.sin(k * 2.1) * 0.1, 0.12)),
              "starglow", mat="glow", grad=False)
    return m


# ------------------------------------------------------------------------ displays (1.9 m x 0.8 m, open front, origin base centre)
DISPLAY_TIER = {  # tier: (frame wood, trim colour, trim material)
    1: ("wood", "iron_dark", "metal"),
    2: ("teal_paint", "brass", "metal"),
    3: ("wood_red", "gold", "metal"),
}


def display_frame(m, tier, H=1.4, W=1.9, D=0.8, base_h=0.45):
    wood, trim, tm = DISPLAY_TIER[tier]
    wsurf = "wood"
    m.add(box(W, D, base_h, bevel=0.05, seg=2, base=True), wood, surf=wsurf)              # cabinet base
    m.add(box(W + 0.06, D + 0.06, 0.06, bevel=0.025, seg=2, loc=(0, 0, base_h)), trim, mat=tm)
    for sx in (-1, 1):                                                                      # base drawers
        m.add(box(W / 2 - 0.12, 0.03, base_h - 0.14, bevel=0.02, seg=2, loc=(sx * W / 4, D / 2 + 0.01, base_h / 2)), wood, surf=wsurf)
        m.add(sphere(0.03, 8, 5, loc=(sx * W / 4, D / 2 + 0.04, base_h / 2)), trim, mat=tm)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.add(cyl(0.05, 0.045, H - base_h, segs=8, bevel=0.015, loc=(sx * (W / 2 - 0.05), sy * (D / 2 - 0.05), base_h + 0.03)), wood, surf=wsurf)
    m.add(box(W + 0.14, D + 0.14, 0.04, bevel=0.015, seg=2, loc=(0, 0, H + 0.0)), trim, mat=tm)       # trim skirt
    m.add(box(W + 0.1, D + 0.1, 0.08, bevel=0.035, seg=2, loc=(0, 0, H + 0.05)), wood, surf=wsurf)   # top
    m.add(box(W - 0.1, 0.04, H - base_h, bevel=0.015, seg=2, loc=(0, -D / 2 + 0.03, base_h), base=True), wood, surf=wsurf)  # back panel
    if tier >= 2:  # carved crest + side lanterns
        crest = cyl(0.28, 0.28, 0.06, segs=16, bevel=0.02, rot=(90, 0, 0), loc=(0, -D / 2 + 0.1, H + 0.09))
        bmesh.ops.delete(crest, geom=[v for v in crest.verts if v.co.z < H + 0.085], context="VERTS")
        m.add(crest, wood, surf=wsurf)
        m.add(sphere(0.06, 8, 5, loc=(0, -D / 2 + 0.12, H + 0.25), scale=(1, 0.5, 1)), trim, mat=tm)
    if tier == 3:
        for sx in (-1, 1):
            m.add(sphere(0.07, 10, 6, loc=(sx * (W / 2 + 0.02), D / 2 - 0.02, H + 0.2)), "glow_warm", mat="glow")
            m.add(lathe([(0.08, H + 0.25), (0.0, H + 0.32)], 6, loc=(sx * (W / 2 + 0.02), D / 2 - 0.02, 0)), trim, mat=tm)
        m.add(sphere(0.05, 8, 5, loc=(0, D / 2 - 0.0, H + 0.24)), "ribbon", mat="shine")
    return base_h


def bug_terrarium(tier):
    m = Model("bug_terrarium" + ("" if tier == 1 else f"_t{tier}"))
    b = display_frame(m, tier)
    m.add(box(1.8, 0.7, 0.12, bevel=0.04, seg=2, loc=(0, 0, b + 0.03), base=True), "moss", surf="foliage")
    rnd = random.Random(tier)
    for k in range(5):
        x = -0.75 + k * 0.37
        m.add(rock(0.09, 1, 0.15, 60 + k, loc=(x, -0.15, b + 0.12), scale=(1.4, 1, 0.6)), "stone", smooth=True, sharp=70)
        m.add(tube([(x + 0.1, -0.2, b + 0.13), (x + 0.15, -0.1, b + 0.45), (x + 0.05, -0.05, b + 0.75)], radii=[0.025, 0.018, 0.01], segs=5), "bark")
        m.add(leaf(0.18, 0.1, 0.01, 3, bend=15, fold=0.3, rot=(40, 0, rnd.uniform(0, 360)), loc=(x, 0.1, b + 0.15)), "leaf")
    return m


def aquarium(tier):
    m = Model("aquarium" + ("" if tier == 1 else f"_t{tier}"))
    b = display_frame(m, tier)
    m.add(box(1.8, 0.7, 0.1, bevel=0.04, seg=2, loc=(0, 0, b + 0.03), base=True), "sand", surf="soil")
    rnd = random.Random(10 + tier)
    for k in range(6):
        x = -0.8 + k * 0.32
        L = rnd.uniform(0.35, 0.7)
        bm = leaf(L, 0.06, 0.01, 6, bend=0, fold=0.2)
        for v in bm.verts:
            v.co.x += 0.04 * math.sin(v.co.y * 9)
        xf(bm, rot=(88, 0, rnd.uniform(-20, 20)), loc=(x, -0.2, b + 0.1))
        m.add(bm, "leaf_dark" if k % 2 else "grass")
        m.add(rock(0.07, 1, 0.15, 70 + k, loc=(x + 0.12, 0.05, b + 0.1), scale=(1.4, 1, 0.6)), "stone_light", smooth=True, sharp=70)
    # thin water surface line + glass-top rim (panes are left open so fish read clearly)
    m.add(box(1.8, 0.7, 0.012, loc=(0, 0, 1.25)), "water", mat="gloss")
    return m


def gem_cabinet(tier):
    m = Model("gem_cabinet" + ("" if tier == 1 else f"_t{tier}"))
    b = display_frame(m, tier)
    vel = "velvet" if tier != 2 else "velvet_blue"
    for k in range(3):
        z = b + 0.05 + k * 0.3
        m.add(box(1.78, 0.62, 0.05, bevel=0.02, seg=2, loc=(0, 0, z)), DISPLAY_TIER[tier][0], surf="wood")
        m.add(box(1.7, 0.56, 0.025, bevel=0.012, seg=2, loc=(0, 0, z + 0.035)), vel, surf="cloth")
    m.add(box(1.75, 0.02, 0.9, loc=(0, -0.33, b + 0.02), base=True), vel, surf="cloth")
    return m


def curio_shelf(tier):
    m = Model("curio_shelf" + ("" if tier == 1 else f"_t{tier}"))
    b = display_frame(m, tier)
    wood = DISPLAY_TIER[tier][0]
    for k in range(3):  # shelves
        m.add(box(1.78, 0.62, 0.05, bevel=0.02, seg=2, loc=(0, 0, b + 0.05 + k * 0.3)), wood, surf="wood")
    for x in (-0.6, -0.2, 0.2, 0.6):  # nook dividers
        m.add(box(0.04, 0.6, 0.85, bevel=0.015, seg=2, loc=(x, 0, b + 0.05), base=True), wood, surf="wood")
    for k in range(3):
        m.add(box(1.76, 0.02, 0.27, loc=(0, -0.32, b + 0.08 + k * 0.3), base=True), ("sage", "rose", "cloth_cream")[k], surf="cloth")
    return m


# ------------------------------------------------------------------------ narrative decor (v9 bundles)
def painted_boat():
    m = Model("painted_boat")
    L, Wd, Hh = 1.8, 0.75, 0.42
    bm = sphere(1.0, 16, 10)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > 0.001], context="VERTS")
    for v in bm.verts:                       # pointed bow toward -Z(Godot) = +Y here, round-ish stern
        t = (v.co.y + 1) / 2
        v.co.x *= (1 - 0.55 * t ** 3)
    xf(bm, scale=(Wd / 2, L / 2, Hh))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.045)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    xf(bm, loc=(0, 0, 0.75))
    m.add(bm, "blue_paint", surf="wood", grad_range=(0.3, 0.8))
    rim = [(Wd / 2 * math.cos(a) * (1 - 0.55 * ((math.sin(a) + 1) / 2) ** 3), L / 2 * math.sin(a), 0.75) for a in [2 * math.pi * i / 32 for i in range(33)]]
    m.add(tube(rim, radius=0.03, segs=5, closed_ends=False), "wood_light", surf="wood")
    m.add(box(Wd * 0.92, 0.16, 0.04, bevel=0.015, loc=(0, 0.1, 0.66)), "wood_light", surf="wood")
    m.add(box(Wd * 0.85, 0.14, 0.04, bevel=0.015, loc=(0, -0.45, 0.64)), "wood_light", surf="wood")
    m.add(box(0.02, 0.5, 0.07, bevel=0.01, loc=(Wd / 2 - 0.02, 0.05, 0.64)), "white", grad=False)  # "Wren" name stripe
    for y in (-0.5, 0.5):  # stand
        for sx in (-1, 1):
            m.add(box(0.07, 0.07, 0.5, bevel=0.015, loc=(sx * 0.28, y, 0), rot=(0, sx * 12, 0), base=True), "wood", surf="wood")
        m.add(box(0.7, 0.08, 0.07, bevel=0.015, loc=(0, y, 0.42)), "wood_dark", surf="wood")
        m.add(box(0.5, 0.06, 0.06, bevel=0.015, loc=(0, y, 0.46)), "wood_dark", surf="wood")
    m.add(tube([(0.1, 0.9, 0.72), (0.15, 1.05, 0.55), (0.12, 1.0, 0.3)], radius=0.012, segs=4), "rope")
    return m


def star_globe():
    m = Model("star_globe")
    m.add(lathe([(0.32, 0), (0.3, 0.06), (0.18, 0.12), (0.12, 0.5), (0.16, 0.6), (0.2, 0.65), (0, 0.66)], 10), "wood_red", surf="wood")
    m.add(sphere(0.2, 14, 8, loc=(0, 0, 0.95)), "blueprint", mat="gloss", surf="smooth")
    for k in range(7):
        a = k * 0.9
        m.add(Q.flat_shape(Q.star2d(0.035, 0.014), 0.01, rot=(math.degrees(a), 30 * k, 0),
                           loc=(math.cos(a) * 0.17, math.sin(a) * 0.17 * 0.6, 0.95 + math.sin(a * 2) * 0.1)), "gold_hi", mat="glow", grad=False)
    for k, (rx, rz) in enumerate(((0, 0), (90, 0), (60, 30))):
        ring = [(0.3 * math.cos(t), 0.3 * math.sin(t), 0) for t in [2 * math.pi * i / 24 for i in range(25)]]
        bm = tube(ring, radius=0.015, segs=5, closed_ends=False)
        xf(bm, rot=(rx, 0, rz), loc=(0, 0, 0.95))
        m.add(bm, "brass", mat="metal", group="Ring" if k == 2 else None)
    m.pivot("Ring", (0, 0, 0.95))
    m.add(cyl(0.02, 0.02, 0.3, segs=6, loc=(0, 0, 0.64)), "brass", mat="metal")
    return m


def hearth_brazier():
    m = Model("hearth_brazier")
    rnd = random.Random(5)
    for k in range(10):
        a = 2 * math.pi * k / 10
        m.add(rock(0.17, 1, 0.12, 80 + k, loc=(math.cos(a) * 0.45, math.sin(a) * 0.45, 0), scale=(1.2, 1, 0.9)), "stone", smooth=True, sharp=70)
        if k % 3 == 0:
            m.add(rock(0.1, 1, 0.1, 90 + k, flat_bottom=False, loc=(math.cos(a) * 0.45, math.sin(a) * 0.45, 0.26), scale=(1.3, 1.2, 0.35)), "moss", smooth=True, sharp=70, surf="foliage")
    ring = [(0.47 * math.cos(t), 0.47 * math.sin(t), 0.3) for t in [2 * math.pi * i / 24 for i in range(25)]]
    m.add(tube(ring, radius=0.025, segs=6, closed_ends=False), "starsteel", mat="shine")
    m.add(cyl(0.38, 0.38, 0.06, segs=14, loc=(0, 0, 0.05)), "char", surf="crust")
    for k in range(4):
        a = k * 0.8
        m.add(cyl(0.05, 0.045, 0.5, segs=6, rot=(80, 0, math.degrees(a)), loc=(math.cos(a) * 0.2, math.sin(a) * 0.2, 0.12)), "bark")
    for k, (dx, dy, h) in enumerate(((0, 0, 0.78), (0.1, 0.05, 0.55), (-0.09, 0.06, 0.5), (0.02, -0.1, 0.58))):
        fl = lathe([(0.12, 0.1), (0.11, 0.1 + h * 0.3), (0.06, 0.1 + h * 0.65), (0, 0.1 + h)], 8)
        for v in fl.verts:
            v.co.x += 0.04 * math.sin(v.co.z * 9 + k)
        xf(fl, loc=(dx, dy, 0))
        m.add(fl, "carrot" if k else "flower_red", mat="glow", group="Flame", smooth=True)
    m.add(lathe([(0.12, 0.12), (0.1, 0.28), (0.04, 0.45), (0, 0.5)], 8), "glow_warm", mat="glow", group="Flame")
    m.pivot("Flame", (0, 0, 0.1))
    return m


def hearth_ledger():
    m = Model("hearth_ledger")
    m.add(lathe([(0.3, 0), (0.28, 0.05), (0.12, 0.1), (0.09, 0.9), (0.14, 0.95), (0, 0.96)], 10), "wood_red", surf="wood")
    top = box(0.75, 0.55, 0.06, bevel=0.025, seg=2, loc=(0, 0, 1.0), rot=(-20, 0, 0))
    m.add(top, "wood_red", surf="wood")
    for sx in (-1, 1):
        pg = box(0.33, 0.46, 0.06, bevel=0.02, seg=2, loc=(sx * 0.175, 0, 1.06), rot=(-20, sx * -6, 0))
        m.add(pg, "paper")
        cv = box(0.35, 0.48, 0.02, bevel=0.01, seg=1, loc=(sx * 0.175, 0.0, 1.03), rot=(-20, sx * -6, 0))
        m.add(cv, "maple_bark", surf="leather")
    m.add(box(0.01, 0.48, 0.07, loc=(0, 0, 1.06), rot=(-20, 0, 0)), "gold", mat="metal")
    m.add(tube([(0.02, 0.15, 1.1), (0.05, 0.3, 0.95), (0.04, 0.32, 0.8)], radius=0.015, segs=4), "ribbon")
    return m


def hearth_token():
    m = Model("hearth_token")
    m.add(cyl(0.2, 0.2, 0.05, segs=24, bevel=0.015, loc=(0, 0, 0)), "copper", mat="metal")
    m.add(cyl(0.165, 0.165, 0.012, segs=24, loc=(0, 0, 0.05)), "gold", mat="metal")
    flame = lathe([(0.0, 0), (0.05, 0.02), (0.05, 0.06), (0.02, 0.11), (0, 0.13)], 8, rot=(0, 0, 0), scale=(1, 0.3, 1))
    xf(flame, rot=(90, 0, 0), loc=(0, -0.04, 0.062))
    m.add(flame, "carrot", mat="shine")
    heart = []
    for i in range(20):
        t = 2 * math.pi * i / 20
        heart.append((16 * math.sin(t) ** 3 * 0.0028, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) * 0.0028 - 0.06))
    m.add(flat_shape(heart, 0.012, loc=(0, 0, 0.066)), "ribbon", mat="shine", grad=False)
    return m.xform(rot=(-65, 0, 0), loc=(0, 0, 0.18))


GEMS = {"garnet": ("garnet", "cut"), "jade": ("jade", "cabochon"), "amethyst": ("crystal_purple", "cluster"),
        "topaz": ("topaz", "cut"), "sapphire": ("sapphire", "cut"), "starheart": ("starglow", "star")}
FINDS = {f.__name__: f for f in (bird_nest, amber, golden_acorn, maple_sugar, heartwood_knot, star_sap)}
DISPLAYS = {"bug_terrarium": bug_terrarium, "aquarium": aquarium, "gem_cabinet": gem_cabinet, "curio_shelf": curio_shelf}
DECOR = {f.__name__: f for f in (painted_boat, star_globe, hearth_brazier, hearth_ledger)}

if __name__ == "__main__":
    for k, (c, kind) in GEMS.items():
        export(gem_item(k, c, kind).xform(scale=1.4), "items/gems/" + k)
    for k, fn in FINDS.items():
        export(fn().xform(scale=1.3), "items/finds/" + k)
    for k, fn in DISPLAYS.items():
        for t in (1, 2, 3):
            export(fn(t), "farm/displays/" + k + ("" if t == 1 else f"_t{t}"))
    for k, fn in DECOR.items():
        export(fn(), "farm/decor/" + k)
    export(hearth_token(), "items/hearth_token")
