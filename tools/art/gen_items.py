"""Pickup-size items (assets/custom/items/) and cooked food (assets/custom/food/).
Items rest on the ground (origin at base centre), roughly 0.3-0.7 long."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *
import gen_nodes as N
import gen_crops as C
import gen_fish as F


def log_item():
    m = Model("log")
    L, r = 0.75, 0.14
    m.add(cyl(r, r * 0.95, L, segs=9, rot=(0, 90, 0), loc=(-L / 2, 0, r)), "bark", smooth=False)
    for sx in (-1, 1):
        m.add(cyl(r * 0.88, r * 0.88, 0.012, segs=9, rot=(0, 90, 0), loc=(sx * L / 2 - (0.006 if sx > 0 else 0.006), 0, r)), "log_end", grad=False)
        m.add(cyl(r * 0.5, r * 0.5, 0.016, segs=9, rot=(0, 90, 0), loc=(sx * L / 2 - 0.008, 0, r)), "ring", grad=False)
        m.add(cyl(r * 0.25, r * 0.25, 0.02, segs=9, rot=(0, 90, 0), loc=(sx * L / 2 - 0.01, 0, r)), "log_end", grad=False)
    # stub branch + leaf
    m.add(cyl(0.04, 0.03, 0.1, segs=6, rot=(-60, 0, 0), loc=(0.1, 0.05, r * 1.7)), "bark")
    m.add(leaf(0.12, 0.08, 0.012, 3, bend=10, fold=0.3, rot=(20, 0, 40), loc=(0.1, 0.1, r * 2.0)), "leaf")
    return m


def plank_item():
    m = Model("plank")
    for k in range(3):
        m.add(box(0.75, 0.16, 0.05, bevel=0.015, seg=1, loc=(0, (k - 1) * 0.08 if k < 2 else 0.04, 0.025 + 0.05 * (k // 2)),
                  rot=(0, 0, (k - 1) * 6 if k < 2 else -4)), "wood_light" if k != 1 else "wood")
    m.add(box(0.04, 0.3, 0.12, bevel=0.01, loc=(0.22, 0, 0.06)), "rope")
    m.add(box(0.04, 0.3, 0.12, bevel=0.01, loc=(-0.22, 0, 0.06)), "rope")
    return m


def stone_item():
    m = Model("stone")
    m.add(rock(0.2, 1, 0.2, 12, scale=(1.2, 1, 0.8)), "stone", smooth=False)
    m.add(rock(0.1, 0, 0.2, 13, loc=(0.2, 0.08, 0)), "stone_light", smooth=False)
    return m


def ore_item(name, col, col2, seed, mat="metal"):
    m = Model(name)
    rnd = random.Random(seed)
    base = rock(0.19, 1, 0.18, seed, scale=(1.2, 1, 0.85))
    spots = N.face_spots(base, rnd, 4, min_nz=0.0, min_z=0.08)
    m.add(base, "stone_dark", smooth=False)
    for k, (c, nrm) in enumerate(spots):
        m.add(N.nugget(rnd.uniform(0.06, 0.08), seed * 7 + k, c, nrm), col if k % 2 == 0 else col2, mat=mat, smooth=False)
    return m


def crystal_item():
    m = Model("crystal")
    cols = ["crystal", "crystal_purple", "crystal_pink"]
    for k, (dx, dy, h, r, tilt) in enumerate(((0, 0, 0.26, 0.07, (0, 0)), (0.08, 0.03, 0.17, 0.05, (10, 25)), (-0.07, 0.04, 0.15, 0.045, (15, -25)), (0.0, -0.08, 0.12, 0.04, (-30, 5)))):
        bm = lathe([(r * 0.9, 0), (r, 0.02), (r * 0.95, h * 0.75), (0, h)], 6, phase=k * 0.5)
        xf(bm, rot=(tilt[0], tilt[1], 0), loc=(dx, dy, 0))
        m.add(bm, cols[k % 3] if k else "crystal", mat="shine", smooth=False)
    m.add(rock(0.09, 0, 0.2, 4, scale=(1.4, 1.2, 0.5)), "stone_dark", smooth=False)
    return m


def bar_item(name, col, col_hi):
    m = Model(name)
    # trapezoid ingot
    bm = box(0.42, 0.2, 0.11, bevel=0.025, seg=2, base=True)
    for v in bm.verts:
        if v.co.z > 0.06:
            v.co.x *= 0.82
            v.co.y *= 0.75
    m.add(bm, col, mat="metal")
    m.add(box(0.2, 0.06, 0.012, bevel=0.004, loc=(0, 0, 0.112)), col_hi, mat="metal", grad=False)
    return m


def fiber_item():
    m = Model("fiber")
    rnd = random.Random(8)
    for k in range(9):
        a = (k - 4) * 3.5
        L = 0.62 + rnd.uniform(-0.05, 0.05)
        bm = leaf(L, 0.05, 0.01, 5, bend=0, fold=0.15)
        for v in bm.verts:
            v.co.x += 0.03 * math.sin(v.co.y * 9 + k)
        xf(bm, rot=(0, 0, a), loc=(rnd.uniform(-0.03, 0.03), -L / 2, 0.02 + 0.012 * (k % 3)))
        m.add(bm, "grass" if k % 3 else "leaf_yellow")
    m.add(cyl(0.06, 0.06, 0.07, segs=8, rot=(90, 0, 0), loc=(0, 0.035, 0.05)), "rope")
    return m


def mushroom_item():
    m = Model("mushroom")
    N.mushroom(m, (0, 0, 0), 0.22, 0.17, "mush_red", True, (0, 0), 7)
    return m


def wild_berries_item():
    m = Model("wild_berries")
    m.add(leaf(0.36, 0.26, 0.015, 4, bend=-5, fold=0.25, rot=(0, 0, 0), loc=(0, -0.18, 0.0)), "leaf")
    rnd = random.Random(3)
    pts = [(0, 0, 0.07), (0.07, 0.03, 0.065), (-0.06, 0.04, 0.06), (0.02, -0.07, 0.06), (-0.05, -0.04, 0.12), (0.04, 0.0, 0.13), (-0.01, 0.06, 0.12)]
    for k, p in enumerate(pts):
        m.add(sphere(0.055, 8, 5, loc=p), "berry_blue" if k % 3 else "berry_red", mat="gloss")
        m.add(sphere(0.012, 4, 2, loc=(p[0], p[1] + 0.01, p[2] + 0.052)), "plum", grad=False)
    m.add(tube([(0, 0.03, 0.16), (0.02, 0.08, 0.22), (0.06, 0.1, 0.24)], radius=0.01, segs=4), "stem")
    return m


def wildflower_item():
    m = Model("wildflower")
    cols = [("flower_pink", "flower_yellow"), ("flower_yellow", "carrot"), ("flower_blue", "flower_yellow")]
    for k, (pc, cc) in enumerate(cols):
        a = (k - 1) * 18
        L = 0.42 - 0.04 * (k % 2)
        top = Vector((-math.sin(math.radians(a)) * L, math.cos(math.radians(a)) * L, 0.05))
        stem(m, [(0, -0.2, 0.04), (top.x * 0.5, top.y * 0.5 - 0.1, 0.045), top], 0.013, 0.01)
        N.wildflower_head(m, top + Vector((0, 0.0, 0.03)), 0.08, pc, cc, 5 + (k % 2), rot=(-70, 0, a))
    m.add(leaf(0.16, 0.07, 0.01, 3, bend=10, fold=0.2, rot=(10, 0, 40), loc=(0, -0.05, 0.04)), "leaf")
    m.add(cyl(0.035, 0.035, 0.05, segs=8, rot=(90, 0, 0), loc=(0, -0.08, 0.04)), "cloth_red")
    m.xform(loc=(0, 0.05, 0))
    return m


def sweet_herb_item():
    m = Model("sweet_herb")
    for k in range(3):
        a = (k - 1) * 20
        d = Vector((-math.sin(math.radians(a)), math.cos(math.radians(a)), 0))
        base = Vector((0, -0.2, 0.04))
        tip = base + d * 0.45
        stem(m, [base, base + d * 0.22 + Vector((0, 0, 0.01)), tip], 0.014, 0.01, "herb")
        for j in range(4):
            p = base + d * (0.15 + j * 0.09)
            s = 1 - j * 0.15
            for side in (-1, 1):
                m.add(leaf(0.12 * s, 0.085 * s, 0.012, 3, bend=10, fold=0.35, rot=(10, 0, a + side * 60), loc=p + Vector((0, 0, 0.005))), "herb")
    m.add(cyl(0.035, 0.035, 0.05, segs=8, rot=(90, 0, 0), loc=(0, -0.12, 0.04)), "rope")
    m.add(lathe([(0.03, 0), (0.035, 0.04), (0.025, 0.09), (0, 0.11)], 6, rot=(-80, 0, 0), loc=(0, 0.26, 0.05)), "flower_purple", grad=False)
    return m


# ------------------------------------------------------------------------- food
def plate(m, r=0.3):
    m.add(lathe([(0, 0), (r * 0.7, 0), (r * 0.75, 0.02), (r, 0.05), (r * 0.96, 0.06), (r * 0.72, 0.03), (0, 0.03)], 16), "plate", mat="gloss")


def bowl(m, r=0.22, soup="soup_orange"):
    m.add(lathe([(0, 0), (r * 0.5, 0), (r * 0.55, 0.03), (r * 0.9, 0.1), (r, 0.18), (r * 0.94, 0.19), (r * 0.86, 0.12), (r * 0.5, 0.05), (0, 0.05)], 16), "bowl", mat="gloss")
    m.add(cyl(r * 0.9, r * 0.9, 0.01, segs=16, loc=(0, 0, 0.155)), soup, mat="gloss", grad=False)


def grilled_fish():
    m = Model("grilled_fish")
    plate(m, 0.34)
    f = F.FISH["trout"]()
    for p in f.parts:
        if p["col"] in ("trout", "leaf_dark", "trout_pink"):
            p["col"] = "grill"
        elif p["col"] == "fish_belly":
            p["col"] = "pie_crust"
        elif p["col"] == "fin":
            p["col"] = "char"
    # lay it on its side on the plate
    f.xform(rot=(0, -90, 90))
    f.xform(scale=0.72)
    zmin = min(v.co.z for p in f.parts for v in p["bm"].verts)
    f.xform(loc=(0, 0, 0.035 - zmin))
    ztop = 0.035 + 0.6 * (max(v.co.z for p in f.parts for v in p["bm"].verts) - 0.035)
    for p in f.parts:
        p["gr"] = None
        m.parts.append(p)
    for k in range(3):
        m.add(box(0.025, 0.12, 0.02, loc=(-0.1 + k * 0.08, 0.0, ztop - 0.012), rot=(0, 0, 25)), "char", grad=False)
    m.add(lathe([(0, 0), (0.07, 0.0), (0.075, 0.02), (0, 0.03)], 10, loc=(0.2, 0.12, 0.03)), "flower_yellow")
    m.add(leaf(0.1, 0.05, 0.01, 3, bend=0, fold=0.2, rot=(10, 0, 200), loc=(0.15, 0.12, 0.06)), "herb")
    return m


def baked_potato():
    m = Model("baked_potato")
    plate(m, 0.28)
    p = C.potato_lump(0.15, 5)
    xf(p, loc=(0, 0, 0.02))
    m.add(p, "potato")
    # split top with fluffy inside and butter
    m.add(sphere(0.12, 10, 5, loc=(0, 0, 0.24), scale=(1.4, 0.75, 0.35)), "paper")
    m.add(box(0.08, 0.08, 0.05, bevel=0.015, loc=(0, 0, 0.28), rot=(0, 0, 20)), "butter", mat="gloss")
    for k in range(4):
        m.add(box(0.025, 0.012, 0.012, loc=(-0.08 + k * 0.05, 0.03 * (k % 2), 0.27)), "herb", grad=False)
    return m


def berry_pie():
    m = Model("berry_pie")
    m.add(lathe([(0, 0), (0.24, 0), (0.3, 0.08), (0.33, 0.1), (0.31, 0.12), (0.27, 0.11), (0.0, 0.11)], 16), "pie_crust")
    m.add(cyl(0.27, 0.27, 0.01, segs=16, loc=(0, 0, 0.1)), "pie_fill", mat="gloss", grad=False)
    for k in range(5):
        x = -0.2 + k * 0.1
        L = 2 * math.sqrt(max(0.0, 0.27 ** 2 - x ** 2))
        m.add(box(0.045, L, 0.025, bevel=0.01, seg=1, loc=(x, 0, 0.115)), "pie_crust", grad=1.0)
        m.add(box(L, 0.045, 0.025, bevel=0.01, seg=1, loc=(0, x, 0.125)), "pie_crust", grad=1.0)
    # crimped rim
    for k in range(18):
        a = 2 * math.pi * k / 18
        m.add(sphere(0.04, 6, 3, loc=(math.cos(a) * 0.29, math.sin(a) * 0.29, 0.11), scale=(1, 1, 0.6)), "pie_crust", grad=1.0)
    for k, (x, y) in enumerate(((0.05, 0.05), (-0.15, 0.05), (0.05, -0.15))):
        m.add(sphere(0.03, 6, 4, loc=(x, y, 0.12)), "berry_blue", mat="gloss")
    return m


def mushroom_soup():
    m = Model("mushroom_soup")
    bowl(m, 0.24, "soup_brown")
    for k in range(4):
        a = k * 1.6
        m.add(lathe([(0.0, 0), (0.05, 0.0), (0.055, 0.012), (0.0, 0.025)], 8, loc=(math.cos(a) * 0.1, math.sin(a) * 0.1, 0.16)), "mush_brown")
    m.add(leaf(0.08, 0.05, 0.01, 2, bend=0, fold=0.2, rot=(5, 0, 30), loc=(0, 0, 0.17)), "herb")
    m.add(leaf(0.07, 0.04, 0.01, 2, bend=0, fold=0.2, rot=(5, 0, 160), loc=(0, 0, 0.17)), "herb")
    return m


def pumpkin_soup():
    m = Model("pumpkin_soup")
    bowl(m, 0.24, "soup_orange")
    sw = []
    for i in range(14):
        t = i / 13
        a = t * 4 * math.pi
        r = 0.12 * t
        sw.append((math.cos(a) * r, math.sin(a) * r, 0.163))
    m.add(tube(sw, radius=0.012, segs=4), "paper")
    for k in range(3):
        m.add(sphere(0.018, 6, 3, loc=(0.1 + k * 0.02, -0.06 + k * 0.03, 0.165), scale=(1.4, 0.8, 0.5)), "seedling")
    return m


ITEMS = {"log": log_item, "plank": plank_item, "stone": stone_item,
         "copper_ore": lambda: ore_item("copper_ore", "copper", "copper_dark", 21),
         "iron_ore": lambda: ore_item("iron_ore", "iron", "rust", 22),
         "gold_ore": lambda: ore_item("gold_ore", "gold", "gold_dark", 23, "shine"),
         "crystal": crystal_item,
         "copper_bar": lambda: bar_item("copper_bar", "copper", "copper_dark"),
         "iron_bar": lambda: bar_item("iron_bar", "iron", "steel_hi"),
         "gold_bar": lambda: bar_item("gold_bar", "gold", "glow_warm"),
         "fiber": fiber_item, "mushroom": mushroom_item, "wild_berries": wild_berries_item,
         "wildflower": wildflower_item, "sweet_herb": sweet_herb_item}
FOOD = {"grilled_fish": grilled_fish, "baked_potato": baked_potato, "berry_pie": berry_pie,
        "mushroom_soup": mushroom_soup, "pumpkin_soup": pumpkin_soup}

if __name__ == "__main__":
    for k, fn in ITEMS.items():
        export(fn(), "items/" + k)
    for k, fn in FOOD.items():
        export(fn(), "food/" + k)
