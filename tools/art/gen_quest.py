"""Story / event items (assets/custom/items/quest/<id>.glb) and two placeables
(assets/custom/farm/hearth_lantern.glb, star_telescope.glb). Small pickup-size props, mostly seen as icons."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *
import gen_nodes as N
import gen_items as I


def star2d(r1, r2, n=5):
    pts = []
    for i in range(n * 2):
        a = math.pi / 2 + math.pi * i / n
        r = r1 if i % 2 == 0 else r2
        pts.append((r * math.cos(a), r * math.sin(a)))
    return pts


def jar(m, r=0.09, h=0.2, cork="wood", band="ribbon", fill="glass", fill_mat="gloss"):
    """Little bottle: the body shows its (often glowing) contents, glass only at the shoulder/neck."""
    m.add(lathe([(0, 0), (r * 0.8, 0), (r, r * 0.3), (r, h * 0.66), (0, h * 0.66)], 12), fill, mat=fill_mat)
    m.add(lathe([(r * 1.005, h * 0.64), (r * 1.0, h * 0.75), (r * 0.65, h * 0.88), (r * 0.6, h), (0, h)], 12), "glass", mat="gloss")
    m.add(cyl(r * 0.62, r * 0.58, h * 0.22, segs=10, bevel=0.01, loc=(0, 0, h * 0.95)), cork)
    m.add(cyl(r * 0.66, r * 0.66, h * 0.06, segs=10, loc=(0, 0, h * 0.86)), band)


def glow_inside(m, col, r, z, mat="glow"):
    m.add(sphere(r, 10, 6, loc=(0, 0.0, z)), col, mat=mat)


def paper_sheet(m, w, d, col="paper", curl=0.04, loc=(0, 0, 0), rot=(0, 0, 0)):
    bm = box(w, d, 0.01, bevel=0.003, seg=1)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) > w * 0.5], cuts=4, use_grid_fill=True)
    for v in bm.verts:
        v.co.z += curl * (2 * v.co.x / w) ** 2
    xf(bm, rot=rot, loc=(loc[0], loc[1], loc[2] + 0.006))
    m.add(bm, col, grad=False)
    return bm


def book(m, w=0.3, d=0.4, h=0.1, cover="cloth_red", pages="paper", loc=(0, 0, 0), rot=(0, 0, 0)):
    parts = [box(w, d, h, bevel=0.02, seg=2, base=True), box(w - 0.03, d - 0.02, h - 0.03, bevel=0.005, seg=1, base=True, loc=(0.02, 0, 0.015))]
    xf(parts[0], rot=rot, loc=loc)
    xf(parts[1], rot=rot, loc=loc)
    m.add(parts[0], cover)
    m.add(parts[1], pages, grad=False)
    spine = cyl(h * 0.5, h * 0.5, d, segs=8, rot=(90, 0, 0), loc=(-w / 2 + 0.01, d / 2, h / 2))
    xf(spine, rot=rot, loc=loc)
    m.add(spine, cover)


def scroll(m, L=0.5, r=0.06, col="paper", ribbon="ribbon"):
    m.add(cyl(r, r, L, segs=10, rot=(0, 90, 0), loc=(-L / 2, 0, r)), col, grad=0.6)
    for sx in (-1, 1):
        m.add(cyl(r * 0.55, r * 0.55, 0.01, segs=10, rot=(0, 90, 0), loc=(sx * L / 2 - 0.005, 0, r)), "wood_light", grad=False)
    m.add(cyl(r * 1.06, r * 1.06, 0.04, segs=10, rot=(0, 90, 0), loc=(-0.02, 0, r)), ribbon)


# ------------------------------------------------------------------------ story items
def hearth_ember():
    m = Model("hearth_ember")
    jar(m, 0.08, 0.18, band="gold", fill="glow_warm", fill_mat="glow")
    m.add(lathe([(0, 0.0), (0.03, 0.03), (0.0, 0.09)], 6, loc=(0, 0.0, 0.1)), "carrot", mat="glow", smooth=False)
    return m


def mural_rubbing():
    m = Model("mural_rubbing")
    paper_sheet(m, 0.45, 0.35, "paper", 0.03)
    m.add(cyl(0.11, 0.11, 0.005, segs=16, loc=(0, 0, 0.02)), "ink", grad=False)
    m.add(cyl(0.09, 0.09, 0.006, segs=16, loc=(0, 0, 0.021)), "paper", grad=False)
    for k in range(8):
        a = 2 * math.pi * k / 8
        m.add(sphere(0.018, 5, 3, loc=(math.cos(a) * 0.1, math.sin(a) * 0.1, 0.028)), "ink", grad=False)
    m.add(lathe([(0, 0), (0.03, 0.0), (0, 0.06)], 6, loc=(0, 0, 0.02), scale=(1, 0.4, 1)), "carrot", grad=False)
    return m


def star_chart():
    m = Model("star_chart")
    scroll(m, 0.5, 0.06, "paper", "blueprint")
    paper_sheet(m, 0.38, 0.22, "paper", 0.0, loc=(0, 0.16, 0))
    m.add(flat_shape(star2d(0.07, 0.03), 0.008, loc=(0, 0.16, 0.016)), "gold", mat="metal", grad=False)
    for (x, y) in ((-0.13, 0.22), (0.13, 0.22), (-0.13, 0.1), (0.13, 0.1)):
        m.add(sphere(0.012, 5, 3, loc=(x, y, 0.016)), "blueprint", grad=False)
    return m


def explorers_badge():
    m = Model("explorers_badge")
    m.add(cyl(0.15, 0.15, 0.03, segs=16, bevel=0.01), "paper", grad=0.8)
    m.add(cyl(0.16, 0.16, 0.022, segs=16), "cloth_blue")
    # a (wobbly, hand-drawn) dog
    m.add(sphere(0.06, 8, 4, loc=(0, -0.01, 0.035), scale=(1.3, 0.9, 0.25)), "mush_brown", grad=False)
    m.add(sphere(0.04, 8, 4, loc=(0.06, 0.05, 0.04), scale=(1, 1, 0.3)), "mush_brown", grad=False)
    m.add(sphere(0.02, 6, 3, loc=(0.09, 0.09, 0.045), scale=(0.6, 1.3, 0.3)), "wood_dark", grad=False)
    m.add(sphere(0.008, 4, 2, loc=(0.07, 0.06, 0.05)), "ink", grad=False)
    m.add(tube([(-0.07, -0.02, 0.04), (-0.1, 0.02, 0.04)], radius=0.008, segs=4), "mush_brown")
    m.add(tube([(0, 0.15, 0.0), (-0.04, 0.26, -0.0)], radius=0.02, segs=4), "ribbon")
    m.add(tube([(0, 0.15, 0.0), (0.04, 0.26, 0.0)], radius=0.02, segs=4), "ribbon")
    m.xform(rot=(0, 0, 180))
    m.xform(rot=(-70, 0, 0), loc=(0, 0, 0.17))
    return m


def grandmas_recipe_card():
    m = Model("grandmas_recipe_card")
    m.add(box(0.36, 0.25, 0.012, bevel=0.004, base=True), "cloth_cream", grad=False)
    for k in range(4):
        m.add(box(0.22 - k * 0.03, 0.008, 0.004, loc=(-0.03, 0.07 - k * 0.04, 0.013)), "ink", grad=False)
    heart = [(0, -0.04)] + [(0.035 * math.cos(a) + 0.022, 0.035 * math.sin(a) + 0.01) for a in [math.radians(t) for t in range(-40, 181, 30)]] + \
            [(0.035 * math.cos(a) - 0.022, 0.035 * math.sin(a) + 0.01) for a in [math.radians(t) for t in range(0, 221, 30)]]
    m.add(flat_shape(heart, 0.004, loc=(0.1, -0.05, 0.014)), "pie_fill", grad=False)
    return m


def fathers_notebook():
    m = Model("fathers_notebook")
    book(m, 0.28, 0.36, 0.07, "wood_dark", "paper")
    m.add(box(0.03, 0.37, 0.075, loc=(0.06, 0, 0.035)), "ink")
    for (x, y) in ((-0.05, 0.08), (0.08, -0.1)):
        m.add(sphere(0.03, 6, 3, loc=(x, y, 0.071), scale=(1.3, 1, 0.1)), "char", grad=False)
    return m


def trade_road_map():
    m = Model("trade_road_map")
    paper_sheet(m, 0.5, 0.36, "sand", 0.03)
    for (x, y, a) in ((-0.12, 0.05, 20), (0.0, -0.06, -30), (0.13, 0.07, 45)):
        arr = [(-0.05, 0.012), (0.02, 0.012), (0.02, 0.03), (0.06, 0), (0.02, -0.03), (0.02, -0.012), (-0.05, -0.012)]
        m.add(flat_shape(arr, 0.004, rot=(0, 0, a), loc=(x, y, 0.02)), "red_paint", grad=False)
    m.add(tube([(-0.2, -0.1, 0.017), (-0.05, -0.02, 0.017), (0.05, 0.0, 0.017), (0.2, 0.12, 0.017)], radius=0.006, segs=3), "ink")
    return m


def wrens_lure():
    m = Model("wrens_lure")
    hull = lathe([(0, 0), (0.06, 0.02), (0.07, 0.08), (0.05, 0.14), (0.0, 0.18)], 8, rot=(-90, 0, 0), loc=(0, -0.09, 0.05))
    for v in hull.verts:
        if v.co.z > 0.06:
            v.co.z = 0.06 + (v.co.z - 0.06) * 0.3
    m.add(hull, "blue_paint", mat="gloss")
    m.add(box(0.1, 0.12, 0.012, bevel=0.004, loc=(0, 0, 0.065)), "white", grad=False)
    m.add(cyl(0.008, 0.008, 0.12, segs=5, loc=(0, 0.0, 0.07)), "wood")
    m.add(flat_shape([(0, 0), (0.0, 0.09), (0.06, 0.02)], 0.006, rot=(90, 0, 90), loc=(0, 0.0, 0.08)), "cloth_cream", grad=False)
    m.add(tube([(0, -0.09, 0.04), (0, -0.13, 0.01), (0.015, -0.15, 0.03)], radius=0.005, segs=4), "steel_hi", mat="metal")
    return m.xform(scale=1.4)


def pressed_flower_book():
    m = Model("pressed_flower_book")
    book(m, 0.3, 0.38, 0.08, "sage", "paper")
    N.wildflower_head(m, (0.02, 0, 0.085), 0.07, "flower_pink", "flower_yellow", 5)
    m.add(leaf(0.09, 0.04, 0.005, 2, bend=0, fold=0, rot=(0, 0, 200), loc=(0.02, -0.02, 0.083)), "leaf", grad=False)
    return m


def valley_records():
    m = Model("valley_records")
    book(m, 0.34, 0.44, 0.16, "wood_red", "paper")
    m.add(box(0.36, 0.04, 0.165, loc=(0, 0.12, 0.08)), "gold", mat="metal")
    m.add(box(0.36, 0.04, 0.165, loc=(0, -0.12, 0.08)), "gold", mat="metal")
    m.add(sphere(0.04, 6, 3, loc=(0.05, 0.03, 0.161), scale=(1.5, 1.1, 0.1)), "ink", grad=False)
    return m


def songbook_page():
    m = Model("songbook_page")
    paper_sheet(m, 0.32, 0.42, "paper", 0.04)
    for k in range(4):
        m.add(box(0.24, 0.004, 0.003, loc=(0, 0.12 - k * 0.025, 0.016)), "ink", grad=False)
    for (x, y) in ((-0.06, 0.1), (0.04, 0.08)):
        m.add(sphere(0.015, 5, 3, loc=(x, y, 0.018), scale=(1.3, 1, 0.3)), "ink", grad=False)
        m.add(box(0.004, 0.06, 0.003, loc=(x + 0.017, y + 0.03, 0.018)), "ink", grad=False)
    m.add(box(0.2, 0.004, 0.003, loc=(0, -0.08, 0.016)), "ink", grad=False)
    return m


def hearthkeeper_sash():
    m = Model("hearthkeeper_sash")
    pts = []
    for i in range(17):
        a = 2 * math.pi * i / 16
        pts.append((math.cos(a) * 0.2, math.sin(a) * 0.12, 0.04 + 0.02 * math.sin(a * 2)))
    bm = tube(pts, radius=0.045, segs=6, closed_ends=False)
    for v in bm.verts:
        v.co.z = 0.02 + (v.co.z - 0.02) * 0.4
    m.add(bm, "cloth_green")
    for k, c in enumerate(("leaf", "fish_silver", "gold_hi", "flower_pink")):
        a = math.radians(-60 + k * 40)
        m.add(sphere(0.022, 6, 3, loc=(math.cos(a) * 0.2, math.sin(a) * 0.12, 0.05), scale=(1, 1, 0.4)), c, grad=False)
    m.add(box(0.2, 0.01, 0.012, loc=(0, -0.12, 0.045)), "gold", mat="metal", grad=False)
    return m


def festival_ribbon():
    m = Model("festival_ribbon")
    for sx in (-1, 1):
        m.add(sphere(0.07, 8, 5, loc=(sx * 0.07, 0, 0.06), scale=(1.2, 0.55, 0.7)), "ribbon")
        m.add(tube([(sx * 0.01, 0, 0.04), (sx * 0.06, -0.08, 0.01), (sx * 0.08, -0.17, 0.01)], radii=[0.03, 0.025, 0.03], segs=4), "ribbon")
    m.add(sphere(0.03, 8, 5, loc=(0, 0.005, 0.06)), "cloth_yellow")
    return m


def moonpetal():
    m = Model("moonpetal")
    for i in range(6):
        m.add(leaf(0.14, 0.09, 0.012, 3, bend=25, fold=0.2, rot=(15, 0, 60 * i), loc=(0, 0, 0.05)), "moonfish", mat="shine")
    m.add(sphere(0.03, 8, 4, loc=(0, 0, 0.07)), "glow_warm", mat="glow")
    m.add(leaf(0.18, 0.06, 0.01, 3, bend=10, fold=0.2, rot=(5, 0, 200), loc=(0, 0, 0.02)), "leaf")
    stem(m, [(0, 0, 0.03), (0.05, -0.1, 0.02), (0.08, -0.2, 0.02)], 0.012, 0.01)
    return m


def sunrise_loaf():
    m = Model("sunrise_loaf")
    for k in range(5):
        y = -0.18 + k * 0.09
        s = 1 - abs(k - 2) * 0.16
        for sx in (-1, 1):
            m.add(sphere(0.075 * s, 10, 6, loc=(sx * 0.04, y, 0.06 * s), scale=(1, 0.8, 0.8), rot=(0, 0, sx * 30)), "pie_crust")
    for k in range(6):
        m.add(sphere(0.01, 4, 2, loc=(random.Random(k).uniform(-0.05, 0.05), -0.15 + k * 0.06, 0.11)), "paper", grad=False)
    return m


def hearth_cake():
    m = Model("hearth_cake")
    m.add(lathe([(0, 0), (0.17, 0), (0.18, 0.02), (0.18, 0.14), (0.16, 0.16), (0, 0.16)], 16), "pie_crust")
    m.add(lathe([(0, 0.14), (0.17, 0.14), (0.185, 0.13), (0.19, 0.15), (0.17, 0.18), (0, 0.18)], 16), "amber", mat="gloss")
    for k in range(10):
        a = 2 * math.pi * k / 10
        m.add(tube([(math.cos(a) * 0.185, math.sin(a) * 0.185, 0.14), (math.cos(a) * 0.19, math.sin(a) * 0.19, 0.09)], radii=[0.018, 0.008], segs=4), "amber", mat="gloss")
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.4
        I.C.berry(m, 0.04, (math.cos(a) * 0.08, math.sin(a) * 0.08, 0.18), "strawberry", hang=False)
    m.add(cyl(0.02, 0.02, 0.1, segs=8, loc=(0, 0, 0.18)), "cloth_cream")
    m.add(lathe([(0, 0), (0.015, 0.02), (0, 0.05)], 6, loc=(0, 0, 0.28)), "carrot", mat="glow")
    return m


def starlight_tea():
    m = Model("starlight_tea")
    m.add(lathe([(0, 0), (0.07, 0), (0.09, 0.02), (0.11, 0.12), (0.105, 0.13), (0.085, 0.03), (0, 0.03)], 14), "cloth_cream", mat="gloss")
    m.add(cyl(0.1, 0.1, 0.01, segs=14, loc=(0, 0, 0.1)), "plum", mat="gloss", grad=False)
    m.add(tube([(0.1, 0, 0.1), (0.15, 0, 0.09), (0.15, 0, 0.04), (0.095, 0, 0.035)], radius=0.012, segs=5), "cloth_cream")
    m.add(lathe([(0, 0), (0.14, 0), (0.15, 0.015), (0, 0.012)], 14, loc=(0, 0, -0.015)), "cloth_cream", mat="gloss")
    for k in range(3):
        m.add(flat_shape(star2d(0.018, 0.008), 0.004, loc=(-0.03 + k * 0.03, 0.02 * (k % 2), 0.112)), "gold_hi", mat="glow", grad=False)
    return m.xform(loc=(0, 0, 0.015))


def fishermans_stew():
    m = Model("fishermans_stew")
    I.bowl(m, 0.24, "soup_brown")
    for k, (x, y, c) in enumerate(((0.06, 0.04, "potato"), (-0.07, 0.03, "onion"), (0.0, -0.08, "fish_belly"), (-0.03, 0.09, "potato"))):
        m.add(box(0.05, 0.05, 0.03, bevel=0.012, loc=(x, y, 0.165), rot=(0, 0, k * 30)), c)
    for k in range(5):
        m.add(sphere(0.006, 4, 2, loc=(0.1 * math.cos(k * 1.3), 0.1 * math.sin(k * 1.3), 0.162)), "ink", grad=False)
    return m


# ------------------------------------------------------------------------ event items
def starstone_shard():
    m = Model("starstone_shard")
    m.add(lathe([(0, 0), (0.06, 0.05), (0.05, 0.2), (0, 0.27)], 5), "starsteel", mat="shine", smooth=False)
    m.add(lathe([(0, 0), (0.035, 0.03), (0.03, 0.12), (0, 0.16)], 5, rot=(0, 35, 0), loc=(0.07, 0, 0.0)), "starglow", mat="glow", smooth=False)
    return m


def stardust():
    m = Model("stardust")
    m.add(lathe([(0, 0), (0.09, 0), (0.12, 0.06), (0.11, 0.13), (0.06, 0.17), (0.05, 0.19), (0.08, 0.23), (0, 0.23)], 10), "cloth_purple")
    m.add(cyl(0.055, 0.055, 0.02, segs=8, loc=(0, 0, 0.17)), "gold", mat="metal")
    for k in range(6):
        a = k * 1.1
        m.add(flat_shape(star2d(0.022, 0.009), 0.006, rot=(70, 0, math.degrees(a)), loc=(math.cos(a) * 0.15, math.sin(a) * 0.15, 0.03 + 0.04 * (k % 3))), "gold_hi", mat="glow", grad=False)
    return m


def elder_acorn():
    m = Model("elder_acorn")
    m.add(lathe([(0, 0), (0.06, 0.02), (0.09, 0.08), (0.09, 0.14), (0.06, 0.16), (0, 0.16)], 12), "wood_light", mat="gloss")
    m.add(lathe([(0.085, 0.13), (0.1, 0.15), (0.1, 0.19), (0.06, 0.22), (0, 0.225)], 12), "elder_bark", smooth=False)
    m.add(tube([(0, 0, 0.22), (0.01, 0, 0.26), (0.03, 0, 0.27)], radius=0.012, segs=4), "elder_bark")
    m.add(leaf(0.12, 0.08, 0.01, 3, bend=10, fold=0.3, rot=(20, 0, -60), loc=(0.02, 0, 0.25)), "moss")
    return m.xform(scale=1.3)


def golden_scale():
    m = Model("golden_scale")
    bm = lathe([(0, 0), (0.13, 0.0), (0.12, 0.01), (0, 0.035)], 14)
    for v in bm.verts:
        if v.co.y < 0:
            v.co.y *= 1.4
    m.add(bm, "sunscale", mat="shine")
    for k in range(3):
        m.add(box(0.005, 0.12 - k * 0.03, 0.004, loc=(-0.05 + k * 0.05, -0.02, 0.03)), "gold_hi", grad=False)
    return m


def bottled_wisplight():
    m = Model("bottled_wisplight")
    jar(m, 0.1, 0.24, band="star_blue", fill="star_blue", fill_mat="glow")
    for sx in (-1, 1):
        m.add(sphere(0.012, 6, 3, loc=(sx * 0.03, 0.095, 0.1)), "ink", grad=False)
    m.add(tube([(-0.02, 0.098, 0.075), (0, 0.1, 0.068), (0.02, 0.098, 0.075)], radius=0.006, segs=3), "ink")
    return m


def rainbow_petal():
    m = Model("rainbow_petal")
    cols = ["flower_red", "carrot", "flower_yellow", "leaf_light", "flower_blue", "flower_purple"]
    for k, c in enumerate(cols):
        m.add(leaf(0.3 - k * 0.025, 0.2 - k * 0.022, 0.008, 4, bend=15, fold=0.2, loc=(0, -0.13 + k * 0.012, 0.01 + k * 0.006)), c, grad=False)
    return m


def rainbow_rose():
    m = Model("rainbow_rose")
    cols = ["flower_red", "carrot", "flower_yellow", "flower_blue", "flower_purple"]
    for ring, c in enumerate(cols):
        n = 5
        for i in range(n):
            r = 0.02 + ring * 0.012
            m.add(leaf(0.06 + ring * 0.01, 0.06 + ring * 0.008, 0.008, 3, bend=40 - ring * 6, fold=0.4,
                       rot=(70 - ring * 10, 0, i * 72 + ring * 36), loc=(0, 0, 0.3)), cols[-1 - ring], mat="shine", grad=False)
    stem(m, [(0, 0, 0.0), (0.02, 0, 0.15), (0, 0, 0.3)], 0.014, 0.012)
    m.add(leaf(0.1, 0.05, 0.01, 3, bend=10, fold=0.3, rot=(30, 0, 70), loc=(0.01, 0, 0.14)), "leaf")
    return m


def sky_lantern():
    m = Model("sky_lantern")
    bm = lathe([(0.1, 0), (0.13, 0.12), (0.12, 0.26), (0.07, 0.32), (0, 0.33)], 8)
    m.add(bm, "cloth_cream", mat="shine")
    m.add(cyl(0.1, 0.1, 0.012, segs=8, loc=(0, 0, 0)), "wood_light")
    m.add(sphere(0.03, 6, 4, loc=(0, 0, 0.04)), "glow_warm", mat="glow")
    for k in range(4):
        a = k * math.pi / 2
        m.add(tube([(math.cos(a) * 0.12, math.sin(a) * 0.12, 0.12), (math.cos(a) * 0.13, math.sin(a) * 0.13, 0.25)], radius=0.005, segs=3), "ribbon")
    return m


def lantern_charm():
    m = Model("lantern_charm")
    m.add(lathe([(0, 0), (0.05, 0), (0.07, 0.05), (0.06, 0.12), (0.03, 0.15), (0, 0.15)], 6), "gold_hi", mat="glow", smooth=False)
    m.add(lathe([(0.06, 0.13), (0.065, 0.15), (0, 0.18)], 6), "copper", mat="metal")
    ring = [(0.03 * math.cos(a), 0, 0.2 + 0.03 * math.sin(a)) for a in [2 * math.pi * i / 8 for i in range(9)]]
    m.add(tube(ring, radius=0.008, segs=4, closed_ends=False), "copper", mat="metal")
    m.add(tube([(0, 0, 0.0), (0.02, 0.0, -0.05)], radius=0.01, segs=4), "ribbon")
    return m.xform(loc=(0, 0, 0.06))


def prize_ribbon():
    m = Model("prize_ribbon")
    for k in range(12):
        a = 2 * math.pi * k / 12
        m.add(sphere(0.05, 6, 3, loc=(math.cos(a) * 0.11, math.sin(a) * 0.11, 0.02), scale=(1, 1, 0.3)), "blue_paint")
    m.add(cyl(0.11, 0.11, 0.03, segs=16, bevel=0.01), "gold", mat="metal")
    m.add(flat_shape(star2d(0.06, 0.025), 0.01, loc=(0, 0, 0.035)), "gold_hi", mat="metal", grad=False)
    for sx in (-1, 1):
        m.add(flat_shape([(0, 0), (0.06, 0), (0.07, -0.18), (0.035, -0.15), (0.0, -0.18)], 0.01, rot=(0, 0, sx * 15),
                         loc=(sx * 0.03 - 0.035, -0.12, 0.01)), "blue_paint", grad=False)
    return m


def glowcap():
    m = Model("glowcap")
    N.mushroom(m, (0, 0, 0), 0.22, 0.15, "mush_purple", True, (0, 0), 3)
    for p in m.parts:
        if p["col"] == "mush_purple":
            p["mat"] = "shine"
        if p["col"] == "spot":
            p["col"] = "starglow"
            p["mat"] = "glow"
    return m


def fairy_dust():
    m = Model("fairy_dust")
    jar(m, 0.07, 0.17, band="flower_pink", fill="flower_pink", fill_mat="shine")
    for k in range(8):
        rnd = random.Random(k)
        m.add(sphere(0.012, 5, 3, loc=(rnd.uniform(-0.04, 0.04), rnd.uniform(-0.04, 0.04), rnd.uniform(0.02, 0.1))),
              ["flower_pink", "star_blue", "gold_hi"][k % 3], mat="glow", grad=False)
    return m


def silver_bell():
    m = Model("silver_bell")
    m.add(lathe([(0, 0.02), (0.1, 0.02), (0.11, 0.04), (0.09, 0.1), (0.07, 0.16), (0.04, 0.19), (0, 0.2)], 14), "steel_hi", mat="metal")
    m.add(sphere(0.03, 8, 4, loc=(0, 0, 0.03)), "iron", mat="metal")
    ring = [(0.025 * math.cos(a), 0, 0.22 + 0.025 * math.sin(a)) for a in [2 * math.pi * i / 8 for i in range(9)]]
    m.add(tube(ring, radius=0.008, segs=4, closed_ends=False), "steel_hi", mat="metal")
    for sx in (-1, 1):
        m.add(sphere(0.04, 6, 4, loc=(sx * 0.04, 0, 0.22), scale=(1.2, 0.5, 0.7)), "ribbon")
    return m


# ------------------------------------------------------------------------ placeables
def hearth_lantern():
    """Standing copper + timber lantern (~1.6 m) with dragonfly-glass panes; child `Light` is the glowing core."""
    m = Model("hearth_lantern")
    m.add(lathe([(0.32, 0), (0.3, 0.08), (0.22, 0.12), (0, 0.13)], 10), "stone_light")
    m.add(cyl(0.07, 0.06, 1.0, segs=8, bevel=0.02, loc=(0, 0, 0.1)), "oak_bark")
    lz = 1.1
    m.add(cyl(0.22, 0.22, 0.05, segs=6, bevel=0.015, loc=(0, 0, lz)), "copper", mat="metal")
    for k in range(6):
        a = 2 * math.pi * k / 6
        m.add(cyl(0.022, 0.022, 0.34, segs=5, loc=(math.cos(a) * 0.19, math.sin(a) * 0.19, lz + 0.05)), "wood_dark")
    m.add(lathe([(0.0, lz + 0.05), (0.17, lz + 0.06), (0.18, lz + 0.2), (0.16, lz + 0.38), (0, lz + 0.39)], 6, phase=math.pi / 6),
          "jewel_teal", mat="shine", grad=False)
    m.add(sphere(0.08, 8, 5, loc=(0, 0, lz + 0.21)), "glow_warm", mat="glow", group="Light", grad=False)
    m.pivot("Light", (0, 0, lz + 0.21))
    m.add(lathe([(0.25, lz + 0.38), (0.22, lz + 0.42), (0.1, lz + 0.52), (0.03, lz + 0.6), (0, lz + 0.62)], 6, phase=math.pi / 6), "copper", mat="metal")
    ring = [(0.04 * math.cos(a), 0, lz + 0.66 + 0.04 * math.sin(a)) for a in [2 * math.pi * i / 8 for i in range(9)]]
    m.add(tube(ring, radius=0.012, segs=4, closed_ends=False), "copper", mat="metal")
    # little dragonflies painted on two panes
    for a in (0, 180):
        r = math.radians(a + 90)
        m.add(box(0.1, 0.01, 0.02, loc=(math.cos(r) * 0.18, math.sin(r) * 0.18, lz + 0.22), rot=(0, 0, a)), "dragonfly", grad=False)
    return m


def star_telescope():
    """Brass telescope on a wooden tripod (~1.7 m), pointing up toward -Z (front)."""
    m = Model("star_telescope")
    top = Vector((0, 0, 1.1))
    for k in range(3):
        a = 2 * math.pi * k / 3 + math.pi / 2
        foot = Vector((math.cos(a) * 0.55, math.sin(a) * 0.55, 0))
        m.add(tube([foot, foot.lerp(top, 0.5) + Vector((0, 0, 0.02)), top], radii=[0.04, 0.035, 0.03], segs=6), "wood")
        m.add(sphere(0.045, 6, 4, loc=foot, scale=(1, 1, 0.5)), "brass", mat="metal")
    m.add(sphere(0.08, 8, 5, loc=top), "brass", mat="metal")
    tube_bm = lathe([(0.07, 0), (0.075, 0.05), (0.09, 0.6), (0.11, 0.65), (0.11, 0.95), (0.12, 1.0), (0.0, 1.0)], 12)
    xf(tube_bm, loc=(0, 0, -0.45))
    xf(tube_bm, rot=(-55, 0, 0), loc=(0, 0, 1.16))
    m.add(tube_bm, "brass", mat="metal")
    for z in (0.15, 0.55):
        b = cyl(0.1, 0.1, 0.04, segs=12, loc=(0, 0, z - 0.45))
        xf(b, rot=(-55, 0, 0), loc=(0, 0, 1.16))
        m.add(b, "wood_red")
    lens = cyl(0.1, 0.1, 0.01, segs=12, loc=(0, 0, 0.552))
    xf(lens, rot=(-55, 0, 0), loc=(0, 0, 1.16))
    m.add(lens, "star_blue", mat="glow", grad=False)
    return m


QUEST = {f.__name__: f for f in (hearth_ember, mural_rubbing, star_chart, explorers_badge, grandmas_recipe_card, fathers_notebook,
                                   trade_road_map, wrens_lure, pressed_flower_book, valley_records, songbook_page, hearthkeeper_sash,
                                   festival_ribbon, moonpetal, sunrise_loaf, hearth_cake, starlight_tea, fishermans_stew,
                                   starstone_shard, stardust, elder_acorn, golden_scale, bottled_wisplight, rainbow_petal, rainbow_rose,
                                   sky_lantern, lantern_charm, prize_ribbon, glowcap, fairy_dust, silver_bell)}

if __name__ == "__main__":
    for k, fn in QUEST.items():
        export(fn(), "items/quest/" + k)
    export(hearth_lantern(), "farm/hearth_lantern")
    export(star_telescope(), "farm/star_telescope")
