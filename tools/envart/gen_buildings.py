"""Storybook village buildings. Front/door faces Blender +Y (Godot -Z). Origin at base centre.
Run:  source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_buildings.py [name...]
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
from buildkit import *


def gable_height(w, d, h, overhang, axis, style, **kw):
    """Tallest gable triangle that stays under the curved roof everywhere."""
    span = d if axis == "x" else w
    length = w if axis == "x" else d
    f = roof_surface(length, span, h, overhang, **kw)
    hd = span / 2 + overhang
    best = h
    for i in range(1, 40):
        y = span / 2 * i / 40
        v = y / hd
        zr = min(f(0.0, v, 1).z, f(1.0, v, 1).z) - (0.02 if style == "shingle" else -0.1)
        best = min(best, zr / max(1e-3, 1 - y / (span / 2)))
    return max(0.3, best)


def shell(a, w, d, z_wall, roof_h, plaster, roof_mat, axis="x", style="shingle", overhang=0.6, seed=0,
          gable_mat=None, timbers=True, roof_kw=None):
    roof_kw = roof_kw or {}
    kw = {k: v for k, v in roof_kw.items() if k in ("sag", "bow", "kick", "flare")}
    gh = gable_height(w, d, roof_h, overhang, axis, style, **kw)
    gable(a, w, d, z_wall, gh, gable_mat or plaster, axis)
    if timbers:
        gable_timbers(a, w, d, z_wall, gh, "timber", axis)
    return roof(a, w, d, z_wall, roof_h, roof_mat, overhang=overhang, style=style, axis=axis, seed=seed, **roof_kw)


def joists(a, w, d, z, side="front", n=None, mat="timber"):
    L = w if side in ("front", "back") else d
    n = n or int(L / 0.7)
    for i in range(n):
        u = -L / 2 + (i + 0.5) * L / n
        put(a, rbox(0.18, 0.4, 0.18, bev=0.05, loc=(0, 0.05, 0)), mat, wall_mat(side, w, d, u, 0, z))


# ======================================================================================= emblems
def em_bread(a, M):
    put(a, blob(0.2, loc=(0, 0.06, 0), scale=(1.4, 0.4, 0.75), sub=2, amp=0.05), "bread", M.copy(), sharp=None)
    for i in range(3):
        put(a, rbox(0.04, 0.04, 0.16, bev=0.015, loc=(-0.12 + i * 0.12, 0.13, 0.02), rot=(0, 25, 0)), "wood_honey", M.copy())


def em_mug(a, M):
    put(a, cyl(0.14, 0.14, 0.3, 12, loc=(0, 0.06, -0.15), rot=(0, 0, 0)), "wood_honey", M.copy())
    put(a, blob(0.15, loc=(0, 0.06, 0.17), scale=(1.1, 1.0, 0.5), sub=1, amp=0.2), "paper", M.copy(), sharp=None)
    put(a, torus(0.09, 0.03, 12, 5, rot=(90, 0, 0), loc=(0.17, 0.06, 0.0)), "wood_honey", M.copy(), sharp=None)


def em_anvil(a, M):
    put(a, rbox(0.4, 0.08, 0.1, bev=0.03, loc=(0, 0.06, 0.08)), "iron_black", M.copy())
    put(a, rbox(0.14, 0.08, 0.16, bev=0.02, loc=(0, 0.06, -0.05)), "iron_black", M.copy())
    put(a, rbox(0.3, 0.08, 0.06, bev=0.02, loc=(0, 0.06, -0.15)), "iron_black", M.copy())


def em_flower(a, M):
    pb, c, _ = flower((0, 0, 0), size=0.22)
    xf(pb, rot=(90, 0, 0), loc=(0, 0.06, 0))
    xf(c, rot=(90, 0, 0), loc=(0, 0.08, 0))
    put(a, pb, "petal_pink", M.copy(), sharp=None)
    put(a, c, "flower_center", M.copy(), sharp=None)


def em_needle(a, M):
    put(a, torus(0.12, 0.03, 16, 5, rot=(90, 0, 0), loc=(0, 0.06, 0)), "cloth_red", M.copy(), sharp=None)
    put(a, rbox(0.03, 0.03, 0.42, bev=0.01, loc=(0, 0.1, 0), rot=(0, 35, 0)), "iron_black", M.copy())


def em_fish(a, M):
    put(a, blob(0.18, loc=(0, 0.06, 0), scale=(1.4, 0.35, 0.6), sub=2, amp=0.05), "cloth_blue", M.copy(), sharp=None)
    put(a, cyl(0.12, 0.0, 0.14, 4, loc=(0.24, 0.06, 0), rot=(0, 90, 0)), "cloth_blue", M.copy())


def em_saw(a, M):
    put(a, rbox(0.42, 0.06, 0.12, bev=0.02, loc=(0, 0.06, 0)), "iron_black", M.copy())
    put(a, rbox(0.12, 0.08, 0.16, bev=0.03, loc=(-0.25, 0.06, 0.02)), "wood_red", M.copy())


def em_book(a, M):
    put(a, rbox(0.34, 0.08, 0.26, bev=0.03, loc=(0, 0.06, 0)), "cloth_purple", M.copy())
    put(a, rbox(0.3, 0.1, 0.03, bev=0.01, loc=(0, 0.06, 0)), "paper", M.copy())


def em_coin(a, M):
    put(a, cyl(0.16, 0.16, 0.06, 16, rot=(-90, 0, 0), loc=(0, 0.03, 0), bev=0.02), "gold_paint", M.copy())


# ======================================================================================= cottages
def cottage_rose():
    a = Asset("cottage_rose", 101)
    w, d, zt = 7.0, 5.6, 3.9
    stone_plinth(a, w, d, 0.7, seed=1)
    walls(a, w, d, 0.6, zt, "plaster_pink", seed=1)
    timber_frame(a, w, d, 0.6, zt, openings={"front": [(-0.9, 2.2), (1.7, 1.6)], "back": [(0, 1.4)], "right": [(0, 1.2)], "left": [(0, 1.2)]}, seed=1)
    shell(a, w, d, zt, 3.4, "plaster_pink", "roof_rose", seed=1)
    door(a, "front", w, d, -0.9, mat="door_green", seed=1)
    window_arch(a, "front", w, d, 1.7, 1.35, 1.0, 1.4, shutters="door_green", seed=2)
    window_arch(a, "back", w, d, 0.0, 1.35, 1.0, 1.4, shutters="door_green", seed=3)
    window_round(a, "right", w, d, 0.0, 2.4, 0.5, seed=4)
    window_round(a, "left", w, d, 0.0, 2.4, 0.5, seed=5)
    window_round(a, "right", w, d, 0.0, 5.0, 0.38, flowers=False)
    chimney(a, -2.3, -1.3, 3.0, 8.4, lean=0.012, seed=1)
    bush(a, Matrix.Translation(Vector((2.9, 3.4, 0))), 0.6, "leaf_bush", seed=3, flowers=["petal_pink", "petal_white"], obj="Body")
    barrel(a, Matrix.Translation(Vector((-3.3, 3.2, 0))), 1.0)
    a.export("buildings")


def cottage_thatch():
    a = Asset("cottage_thatch", 102)
    w, d, zt = 6.4, 5.4, 3.6
    stone_plinth(a, w, d, 0.9, mat="stone_warm", seed=2, rows=2)
    walls(a, w, d, 0.8, zt, "plaster_yellow", seed=2, bulge=0.07)
    timber_frame(a, w, d, 0.8, zt, openings={"front": [(0.0, 2.2)], "back": [(0, 1.4)]}, seed=2, braces=False, studs=2.2)
    shell(a, w, d, zt, 3.2, "plaster_yellow", "thatch", style="thatch", overhang=0.7, seed=2,
          roof_kw={"bow": 0.35, "sag": 0.2})
    door(a, "front", w, d, 0.0, mat="door_blue", frame="wood_dark", seed=2)
    window_round(a, "front", w, d, -2.0, 2.1, 0.55, seed=6)
    window_round(a, "front", w, d, 2.0, 2.1, 0.55, seed=7)
    window_round(a, "back", w, d, 0.0, 2.1, 0.55, seed=8)
    window_round(a, "right", w, d, 0.0, 4.3, 0.42, flowers=False)
    chimney(a, 2.2, -1.0, 2.5, 7.6, mat="stone", lean=-0.015, seed=2)
    a.add(boulder(0.5, loc=(-2.8, 3.4, 0), seed=5, scale=(1.2, 1, 0.7)), "stone")
    bush(a, Matrix.Translation(Vector((2.6, 3.4, 0))), 0.55, "leaf_bush_dark", seed=4, flowers=["petal_yellow"], obj="Body")
    a.export("buildings")


def cottage_tall():
    """Two-storey jettied cottage with a teal roof."""
    a = Asset("cottage_tall", 103)
    w, d = 6.6, 5.6
    z1, z2 = 3.8, 7.0
    stone_plinth(a, w, d, 0.7, seed=3)
    walls(a, w, d, 0.6, z1, "plaster_yellow", seed=3, bulge=0.03)
    quoins(a, w, d, 0.6, z1, seed=3)
    stone_scatter(a, w, d, 0.6, z1, per_m2=0.25, seed=3, avoid={"front": [(0.6, 2.2, 3.4), (-1.8, 1.6, 3.0)], "right": [(0, 1.2, 3)]})
    W2, D2 = w + 0.5, d + 0.5
    walls(a, W2, D2, z1, z2, "plaster", seed=4)
    joists(a, W2, D2, z1 - 0.05, "front")
    joists(a, W2, D2, z1 - 0.05, "back")
    timber_frame(a, W2, D2, z1, z2, openings={"front": [(-1.5, 1.6), (1.5, 1.6)], "back": [(0, 1.6)], "right": [(0, 1.2)], "left": [(0, 1.2)]}, seed=3)
    shell(a, W2, D2, z2, 3.6, "plaster", "roof_teal", seed=3)
    door(a, "front", w, d, 0.6, mat="door_red", seed=3)
    window_arch(a, "front", w, d, -1.8, 1.3, 0.9, 1.3, shutters="door_teal", seed=9)
    window_arch(a, "front", W2, D2, -1.5, 4.6, 1.0, 1.5, shutters="door_teal", seed=10)
    window_arch(a, "front", W2, D2, 1.5, 4.6, 1.0, 1.5, shutters="door_teal", seed=11)
    window_arch(a, "back", W2, D2, 0.0, 4.6, 1.0, 1.5, shutters="door_teal", seed=12)
    window_round(a, "right", W2, D2, 0, 8.4, 0.42, flowers=False)
    window_round(a, "left", W2, D2, 0, 5.3, 0.5, seed=13)
    window_round(a, "right", w, d, 0, 2.2, 0.45, seed=14)
    chimney(a, 2.6, -1.6, 4.0, 11.6, lean=0.01, seed=3)
    a.export("buildings")


# ======================================================================================= shops
def bakery():
    """Pink-plaster bakery with a bulging brick bread oven and a pretzel sign. Gable faces front."""
    a = Asset("bakery", 104)
    # build with door on +X then rotate so the gable faces front
    w, d, zt = 6.2, 8.0, 4.0      # w across the gable (front), d deep
    W, D = d, w                    # build coords: ridge along x
    stone_plinth(a, W, D, 0.7, seed=5)
    walls(a, W, D, 0.6, zt, "plaster_pink", seed=5)
    timber_frame(a, W, D, 0.6, zt, openings={"right": [(0.0, 2.2)], "front": [(1.2, 2.6)], "back": [(0, 1.4)]}, seed=5)
    shell(a, W, D, zt, 3.8, "plaster_pink", "roof_terracotta", seed=5)
    door(a, "right", W, D, 0.0, mat="door_blue", seed=5)
    window_arch(a, "right", W, D, 0.0, 4.6, 0.9, 1.3, shutters="door_blue", seed=15)
    # big shop window on the long side with an awning
    window_arch(a, "front", W, D, 1.2, 1.1, 2.0, 1.8, shutters=None, seed=16)
    M = wall_mat("front", W, D, 1.2, 0.0, 3.3)
    for i in range(7):
        x = -1.5 + i * 0.5
        put(a, rbox(0.5, 1.2, 0.08, bev=0.03, loc=(x, 0.55, 0), rot=(-20, 0, 0)), "cloth_pink" if i % 2 else "cloth_cream", M.copy())
    for i in range(7):
        put(a, sphere(0.26, 10, 6, loc=(-1.5 + i * 0.5, 1.12, -0.22), scale=(1, 0.3, 0.6)), "cloth_pink" if i % 2 else "cloth_cream", M.copy(), sharp=None)
    window_round(a, "back", W, D, -1.5, 2.2, 0.5, seed=17)
    window_round(a, "left", W, D, 0.0, 2.3, 0.5, seed=18)
    # brick bread-oven dome on the left side
    ov = blob(1.5, loc=(-W / 2 - 0.6, -0.8, 0.6), scale=(1.0, 1.15, 0.95), sub=3, amp=0.04, flat_bottom=0.6)
    a.add(ov, "brick", sharp=None)
    a.add(rbox(2.8, 3.2, 0.7, bev=0.12, loc=(-W / 2 - 0.6, -0.8, 0.35)), "stone_warm")
    a.add(cyl(0.25, 0.2, 1.4, 12, loc=(-W / 2 - 0.6, -1.0, 1.8), bev=0.04), "brick")
    a.add(cyl(0.3, 0.3, 0.15, 12, loc=(-W / 2 - 0.6, -1.0, 3.2), bev=0.04), "iron_black")
    chimney(a, -1.5, -1.5, 3.0, 9.0, mat="brick", seed=5)
    hanging_sign(a, "right", W, D, 1.6, 3.4, em_bread)
    # bread on the sill and a bench of loaves
    barrel(a, Matrix.Translation(Vector((W / 2 + 0.9, -2.0, 0))), 0.9)
    basket(a, Matrix.Translation(Vector((W / 2 + 0.9, -2.0, 0.9))), 0.32, 0.25, fill="bread", seed=4)
    rotate_all(a, 90)
    a.export("buildings")


def tavern():
    """Two-storey tavern with jetty, big sign, porch and barrels."""
    a = Asset("tavern", 105)
    w, d = 11.0, 8.0
    z1, z2 = 4.0, 7.6
    stone_plinth(a, w, d, 0.8, seed=6)
    walls(a, w, d, 0.7, z1, "stone_warm", seed=6, bulge=0.03)
    quoins(a, w, d, 0.7, z1, mat="stone", seed=6)
    stone_scatter(a, w, d, 0.7, z1, per_m2=0.6, seed=6, avoid={"front": [(0, 2.6, 3.6), (-3.3, 1.8, 3.4), (3.3, 1.8, 3.4)],
                  "back": [(-2, 1.6, 3.4), (2, 1.6, 3.4)], "left": [(0, 1.6, 3.4)]})
    W2, D2 = w + 0.6, d + 0.6
    walls(a, W2, D2, z1, z2, "plaster_yellow", seed=7)
    joists(a, W2, D2, z1 - 0.05, "front")
    joists(a, W2, D2, z1 - 0.05, "back")
    timber_frame(a, W2, D2, z1, z2, openings={"front": [(-3.2, 1.8), (0, 1.8), (3.2, 1.8)], "back": [(-2, 1.8), (2, 1.8)],
                                                "right": [(0, 1.4)], "left": [(0, 1.4)]}, seed=6)
    shell(a, W2, D2, z2, 4.4, "plaster_yellow", "roof_plum", seed=6, overhang=0.8)
    door(a, "front", w, d, 0.0, dw=2.0, dh=3.2, mat="door_red", seed=6)
    for u in (-3.3, 3.3):
        window_arch(a, "front", w, d, u, 1.3, 1.3, 1.7, shutters="door_red", seed=int(u * 10))
    for u in (-3.2, 0.0, 3.2):
        window_arch(a, "front", W2, D2, u, 4.8, 1.0, 1.5, shutters="door_red", seed=20 + int(u))
    for u in (-2.0, 2.0):
        window_arch(a, "back", W2, D2, u, 4.8, 1.0, 1.5, shutters="door_red", seed=30 + int(u))
        window_arch(a, "back", w, d, u, 1.3, 1.0, 1.5, shutters="door_red", seed=40 + int(u))
    window_round(a, "right", W2, D2, 0, 9.0, 0.5, flowers=False)
    window_round(a, "left", W2, D2, 0, 9.0, 0.5, flowers=False)
    window_arch(a, "right", W2, D2, 0, 4.8, 1.0, 1.5, shutters="door_red", seed=50)
    window_arch(a, "left", w, d, 0, 1.3, 1.0, 1.5, shutters="door_red", seed=51)
    chimney(a, -4.0, -2.0, 4.0, 13.4, lean=0.01, seed=6, w=1.1)
    chimney(a, 4.2, 1.6, 5.0, 12.6, mat="brick", lean=-0.01, seed=7, w=0.8)
    hanging_sign(a, "front", w + 0.6, d + 0.6, 2.0, 3.6, em_mug)
    # porch canopy over the door
    M = wall_mat("front", w, d, 0, 0, 3.6)
    for sgn in (-1, 1):
        put(a, rbox(0.22, 0.22, 3.6, bev=0.06, loc=(sgn * 1.7, 1.6, -1.8)), "timber", M.copy())
        put(a, rbox(0.15, 1.6, 0.15, bev=0.04, loc=(sgn * 1.7, 0.8, -0.1), rot=(0, 0, 0)), "timber", M.copy())
    rf, _ = shingle_roof(3.6, 1.8, 0.7, 0.25, rows=4, th=0.07, scallop=0.05, seed=9, bow=0.05, sag=0.02, kick=0.05)
    # keep only the front slope: squash the back half under the wall
    for v in rf.verts:
        if v.co.y < 0:
            v.co.y *= 0.05
    put(a, rf, "roof_plum", M @ Matrix.Translation(Vector((0, 1.0, 0.1))))
    for i, x in enumerate((-4.8, -4.0, 4.6)):
        barrel(a, Matrix.Translation(Vector((x, d / 2 + 0.9, 0))), 1.0)
    barrel(a, Matrix.Translation(Vector((-4.4, d / 2 + 0.9, 1.0))) @ Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Translation(Vector((0, -0.4, -0.5))), 1.0)
    a.export("buildings")


def general_store():
    """Market hall: stone arcade on the ground floor, timber-framed hall above, bell cupola."""
    a = Asset("general_store", 106)
    w, d = 12.0, 8.0
    z1, z2 = 4.2, 7.6
    # arcade floor
    a.add(rbox(w + 0.4, d + 0.4, 0.35, bev=0.08, loc=(0, 0, 0.12)), "stone_path")
    # back wall + side walls on the ground floor
    walls(a, w, 0.6, 0.0, z1, "stone_warm", seed=8, bulge=0.02)
    xf(a.parts["Body"][-1][0], loc=(0, -d / 2 + 0.3, 0))
    # arches along the front and sides
    for i in range(5):
        x = -w / 2 + 0.4 + i * (w - 0.8) / 4
        a.add(rbox(0.7, 0.7, z1, bev=0.12, loc=(x, d / 2 - 0.35, z1 / 2)), "stone_warm")
        a.add(rbox(0.9, 0.9, 0.35, bev=0.1, loc=(x, d / 2 - 0.35, 0.18)), "stone")
    for i in range(4):
        x0 = -w / 2 + 0.4 + i * (w - 0.8) / 4
        x1 = x0 + (w - 0.8) / 4
        pts = []
        for k in range(13):
            t = k / 12
            ang = math.pi * t
            pts.append(Vector(((x0 + x1) / 2 - math.cos(ang) * (x1 - x0) / 2, d / 2 - 0.35, z1 - 1.2 + math.sin(ang) * 0.9)))
        a.add(tube(pts, 0.28, sides=8), "stone_warm", sharp=None)
    for sgn in (-1, 1):
        a.add(rbox(0.7, d - 0.7, z1, bev=0.12, loc=(sgn * (w / 2 - 0.35), -0.3, z1 / 2)), "stone_warm")
    # floor beam + upper hall
    W2, D2 = w + 0.5, d + 0.5
    a.add(rbox(W2 + 0.1, D2 + 0.1, 0.35, bev=0.08, loc=(0, 0, z1 + 0.1)), "timber")
    walls(a, W2, D2, z1 + 0.2, z2, "plaster_blue", seed=9)
    timber_frame(a, W2, D2, z1 + 0.2, z2, openings={"front": [(-3.5, 1.6), (0, 2.2), (3.5, 1.6)], "back": [(-2.5, 1.6), (2.5, 1.6)]}, seed=8)
    shell(a, W2, D2, z2, 4.6, "plaster_blue", "roof_blue", seed=8, overhang=0.8)
    for u in (-3.5, 3.5):
        window_arch(a, "front", W2, D2, u, z1 + 0.9, 1.0, 1.5, shutters="door_blue", seed=60 + int(u))
    window_round(a, "front", W2, D2, 0, z1 + 1.9, 0.75, seed=61)
    for u in (-2.5, 2.5):
        window_arch(a, "back", W2, D2, u, z1 + 0.9, 1.0, 1.5, shutters="door_blue", seed=62 + int(u))
    window_round(a, "right", W2, D2, 0, z2 + 1.4, 0.55, flowers=False)
    window_round(a, "left", W2, D2, 0, z2 + 1.4, 0.55, flowers=False)
    # bell cupola on the ridge
    zc = z2 + 4.6 - 0.35
    a.add(rbox(1.5, 1.5, 0.6, bev=0.1, loc=(0, 0, zc + 0.1)), "plaster_blue")
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.add(rbox(0.18, 0.18, 1.4, bev=0.05, loc=(sx * 0.6, sy * 0.6, zc + 1.1)), "timber")
    a.add(blob(0.32, loc=(0, 0, zc + 1.0), scale=(1, 1, 1.2), sub=2, amp=0.02), "brass", sharp=None)
    a.add(cyl(1.25, 0.05, 1.5, 12, loc=(0, 0, zc + 1.75), bev=0.05), "roof_blue")
    a.add(sphere(0.14, 10, 6, loc=(0, 0, zc + 3.3)), "gold_paint", sharp=None)
    a.add(tube([(0, 0, zc + 3.2), (0, 0, zc + 3.9)], 0.03, sides=5), "iron_black", sharp=None)
    # stock under the arcade
    for i, x in enumerate((-4.2, -2.2, 2.2, 4.2)):
        crate(a, Matrix.Translation(Vector((x, d / 2 - 1.5, 0.3))), 0.8)
        basket(a, Matrix.Translation(Vector((x, d / 2 - 1.5, 1.1))), 0.33, 0.25, fill=["apple", "pumpkin", "bread", "petal_yellow"][i], seed=i)
    sack(a, Matrix.Translation(Vector((-3.2, d / 2 - 1.3, 0.3))), seed=1)
    sack(a, Matrix.Translation(Vector((3.2, d / 2 - 1.2, 0.3))), seed=2)
    barrel(a, Matrix.Translation(Vector((0.0, -d / 2 + 1.4, 0.3))), 1.0)
    hanging_sign(a, "front", W2, D2, -5.6, z1 - 0.4, em_coin)
    chimney(a, 4.6, -2.0, z2, z2 + 5.6, lean=0.01, seed=8)
    a.export("buildings")


def blacksmith():
    """Stone smithy with a big forge chimney and an open-sided lean-to workshop on the front-right."""
    a = Asset("blacksmith", 107)
    w, d, zt = 8.0, 6.6, 4.0
    stone_plinth(a, w, d, 0.8, mat="stone_dark", seed=10)
    walls(a, w, d, 0.7, zt, "stone_cool", seed=10, bulge=0.04)
    quoins(a, w, d, 0.7, zt, mat="stone_dark", seed=10)
    stone_scatter(a, w, d, 0.7, 2.8, mat="stone_dark", per_m2=0.7, seed=10, avoid={"front": [(-1.8, 2.4, 3.6), (1.8, 1.5, 3.0)], "back": [(0, 1.5, 3.0)]})
    timber_frame(a, w, d, 2.8, zt, openings={"front": [(-1.8, 2.4), (1.8, 1.6)]}, seed=10, braces=False, studs=1.2)
    shell(a, w, d, zt, 3.4, "plaster", "roof_slate", seed=10)
    door(a, "front", w, d, -1.8, dw=1.9, dh=3.0, mat="door_wood", frame="stone_dark", seed=10)
    window_arch(a, "front", w, d, 1.8, 1.4, 1.0, 1.3, shutters="door_red", flowers=False, seed=70)
    window_round(a, "right", w, d, 0, 5.0, 0.4, flowers=False)
    window_arch(a, "back", w, d, 0, 1.4, 1.0, 1.3, shutters="door_red", flowers=False, seed=71)
    # massive forge chimney
    chimney(a, -w / 2 - 0.2, -0.5, 0.0, 12.4, mat="stone_dark", lean=0.01, w=1.6, seed=10)
    # lean-to forge on the left (open sided) — posts, sloped roof, forge, anvil, quench barrel
    lx = -w / 2 - 2.4
    for y in (-2.4, 2.4):
        a.add(rbox(0.24, 0.24, 3.2, bev=0.06, loc=(lx - 1.6, y, 1.6)), "timber")
    rf, _ = shingle_roof(5.4, 3.6, 0.9, 0.35, rows=5, th=0.08, seed=11, bow=0.1, sag=0.05)
    for v in rf.verts:
        if v.co.y > 0:
            v.co.y *= 0.05
    xf(rf, rot=(0, 0, -90), loc=(lx + 1.6, 0, 3.0))
    a.add(rf, "roof_slate")
    a.add(rbox(3.4, 0.2, 0.2, bev=0.05, loc=(lx - 1.6, 0, 3.15), rot=(0, 0, 90)), "timber")
    # forge hearth
    a.add(rbox(1.8, 1.8, 1.0, bev=0.15, loc=(lx + 0.3, -0.8, 0.5)), "stone_dark")
    a.add(blob(0.55, loc=(lx + 0.3, -0.8, 1.0), scale=(1.2, 1.2, 0.35), sub=2, amp=0.2), "fire_glow", sharp=None)
    a.add(cyl(0.9, 0.35, 1.2, 8, loc=(lx + 0.3, -0.8, 2.0), bev=0.05), "stone_dark")
    # anvil on a stump
    a.add(cyl(0.4, 0.45, 0.7, 12, loc=(lx - 0.6, 1.2, 0), bev=0.05), "wood_dark")
    a.add(rbox(0.9, 0.4, 0.22, bev=0.05, loc=(lx - 0.6, 1.2, 1.0)), "iron_black")
    a.add(cyl(0.2, 0.0, 0.5, 8, loc=(lx - 0.15, 1.2, 1.0), rot=(0, 90, 0)), "iron_black")
    a.add(rbox(0.3, 0.3, 0.2, bev=0.05, loc=(lx - 0.6, 1.2, 0.8)), "iron_black")
    barrel(a, Matrix.Translation(Vector((lx - 1.0, -2.0, 0))), 0.9, mat="wood_dark")
    a.add(cyl(0.38, 0.38, 0.02, 16, loc=(lx - 1.0, -2.0, 0.84)), "water")
    hanging_sign(a, "front", w, d, 3.0, 3.4, em_anvil)
    # metal rack
    for i in range(3):
        a.add(rbox(0.06, 0.06, 1.2, bev=0.02, loc=(w / 2 - 0.8 - i * 0.3, d / 2 + 0.25, 1.2), rot=(10, 0, 0)), "iron_black")
    a.export("buildings")


ALL = {
    "cottage_rose": cottage_rose, "cottage_thatch": cottage_thatch, "cottage_tall": cottage_tall,
    "bakery": bakery, "tavern": tavern, "general_store": general_store, "blacksmith": blacksmith,
}

if __name__ == "__main__":
    extra = os.path.join(os.path.dirname(__file__), "gen_buildings2.py")
    if os.path.exists(extra):
        import gen_buildings2
        ALL.update(gen_buildings2.ALL)
    if "--v2" in sys.argv:
        import v2patch
        v2patch.apply()
        for hero in ("bakery", "cottage_rose"):      # built by gen_hero.py
            ALL.pop(hero, None)
    want = [x for x in sys.argv[1:] if x in ALL] or list(ALL)
    for w in want:
        reset()
        ALL[w]()
