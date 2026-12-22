"""DESIGN v4 hero buildings: bakery + cottage_rose at the high-detail, textured bar.
Run: source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_hero.py [bakery cottage_rose]
Writes into assets/custom/environment/buildings/ (same names/footprints/orientation as before)."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
from buildkit import wall_mat, put, walls, gable, gable_timbers, stone_plinth, timber_frame, quoins, barrel, crate, sack, \
    basket, produce_pile, bush, hanging_sign, rotate_all
from buildkit2 import *
from gen_buildings import gable_height, em_bread

ROOF_KW = {"sag": 0.24, "bow": 0.4, "kick": 0.42, "flare": 0.14}


def lean_building(a, deg_x=1.2, deg_y=0.6, z0=0.6):
    """Hand-built charm: shear everything above the plinth by ~1-2 degrees."""
    tx, ty = math.tan(math.radians(deg_x)), math.tan(math.radians(deg_y))
    for plist in a.parts.values():
        for bm, _, _ in plist:
            for v in bm.verts:
                h = max(0.0, v.co.z - z0)
                v.co.x += tx * h
                v.co.y += ty * h


def gable_frame(a, w, d, z, gh, win_r=0.55, win_z=1.3, axis="x"):
    """Gable timbers that frame a round loft window instead of crossing it: two posts, a collar beam above
    the window and a short king post above that."""
    ends = ("right", "left") if axis == "x" else ("front", "back")
    span = d if axis == "x" else w
    for side in ends:
        M = wall_mat(side, w, d, 0, 0.03, z)
        px = win_r + 0.35
        for sgn in (-1, 1):
            top = gh * (1 - px / (span / 2)) - 0.1
            put(a, rbox(0.2, 0.2, top, bev=0.05, loc=(sgn * px, 0, top / 2)), "timber", M.copy())
        cz = win_z + win_r + 0.3
        half = (span / 2) * (1 - cz / gh) - 0.05
        put(a, rbox(2 * half, 0.2, 0.2, bev=0.05, loc=(0, 0, cz)), "timber", M.copy())
        put(a, rbox(0.2, 0.2, gh - cz - 0.1, bev=0.05, loc=(0, 0, (gh + cz) / 2 - 0.05)), "timber", M.copy())


def shell2(a, w, d, z_wall, roof_h, gable_mat, roof_mat, axis="x", overhang=0.65, seed=0, mats=None, timbers=True,
           win_r=0.55, win_z=1.3):
    gh = gable_height(w, d, roof_h, overhang, axis, "shingle", **ROOF_KW)
    gable(a, w, d, z_wall, gh, gable_mat, axis)
    if timbers:
        gable_frame(a, w, d, z_wall, gh, win_r, win_z, axis)
    # fascia boards under the eaves
    tile_roof(a, w, d, z_wall, roof_h, roof_mat, overhang=overhang, seed=seed, axis=axis, mats=mats, ridge_mat=roof_mat, **ROOF_KW)


def striped_awning(a, M, width, depth=1.1, drop=0.45, stripes=8, c1="cloth_pink", c2="cloth_cream", seed=0):
    """Sloped striped canvas awning on iron brackets with a scalloped valance. M: wall frame at the awning top."""
    for s in range(stripes):
        x0 = -width / 2 + width * s / stripes
        x1 = x0 + width / stripes
        P = []
        for i in range(3):
            x = x0 + (x1 - x0) * i / 2
            col = []
            for j in range(5):
                t = j / 4
                col.append(Vector((x, 0.05 + depth * t, -drop * t - 0.12 * math.sin(math.pi * t))))
            P.append(col)
        bm = grid_slab(P, 0.03)
        put(a, bm, c1 if s % 2 == 0 else c2, M.copy(), sharp=60)
        flap = sphere((x1 - x0) * 0.5, 12, 6, loc=((x0 + x1) / 2, depth + 0.06, -drop - 0.02), scale=(1.0, 0.1, 0.7))
        for v in flap.verts:
            if v.co.z > -drop - 0.02:
                v.co.z = -drop - 0.02 + (v.co.z + drop + 0.02) * 0.15
        put(a, flap, c1 if s % 2 == 0 else c2, M.copy(), sharp=None)
    put(a, tube([(-width / 2, depth + 0.04, -drop), (width / 2, depth + 0.04, -drop)], 0.025, sides=6), "iron_black", M.copy(), sharp=None)
    for sgn in (-1, 1):
        put(a, tube([(sgn * (width / 2 - 0.05), 0.0, -drop - 0.5), (sgn * (width / 2 - 0.05), depth * 0.6, -drop * 0.7),
                     (sgn * (width / 2 - 0.05), depth, -drop)], 0.025, sides=6), "iron_black", M.copy(), sharp=None)


def brick_dome(a, cx, cy, r, z0, seed=0):
    """Bread-oven dome laid from individual bricks in rings, with an arched mouth and iron door."""
    rnd = random.Random(seed)
    a.add(blob(1.0, loc=(cx, cy, z0), scale=(r * 0.97, r * 0.97, r * 0.92), sub=3, amp=0.0, flat_bottom=0.0), "stone_dark", sharp=None)
    rings = 9
    for k in range(rings):
        el = (k + 0.5) / rings * (math.pi / 2) * 0.95
        rr = r * math.cos(el)
        zz = z0 + r * 0.95 * math.sin(el)
        n = max(5, int(2 * math.pi * rr / 0.3))
        for i in range(n):
            ang = 2 * math.pi * (i + 0.5 * (k % 2)) / n
            if k < 3 and abs(((ang - math.pi / 2 + math.pi) % (2 * math.pi)) - math.pi) < 0.45:
                continue  # leave the mouth open on the +Y side
            bm = unit(rbox(2 * math.pi * rr / n * 0.92, 0.14, 0.26 * r / 1.5 * 0.9, bev=0.03, loc=(0, 0, 0)))
            xf(bm, rot=(math.degrees(el), 0, 0))
            xf(bm, rot=(0, 0, math.degrees(ang) - 90), loc=(cx + math.cos(ang) * rr, cy + math.sin(ang) * rr, zz))
            a.add(bm, "brick", sharp=None, tint=tuple([1 + rnd.uniform(-0.12, 0.06)] * 3))
    M = Matrix.Translation(Vector((cx, cy + r * 0.95, z0)))
    put(a, prism(arch_profile(0.8, 0.75, 10), 0.08, axis="y"), "fire_glow", M.copy())
    voussoir_arch(a, M @ Matrix.Translation(Vector((0, 0.05, 0))), 0.82, 0.78, depth=0.22, stones=7, mat="brick", seed=seed, keystone=False)
    put(a, rbox(1.3, 0.5, 0.12, bev=0.03, loc=(0, 0.2, -0.04)), "fieldstone", M.copy())


# ======================================================================================= bakery
def _joists(a, w, d, z, side, mat="timber"):
    L = w if side in ("front", "back") else d
    n = int(L / 0.7)
    for i in range(n):
        u = -L / 2 + (i + 0.5) * L / n
        put(a, rbox(0.18, 0.4, 0.18, bev=0.05, loc=(0, 0.05, 0)), mat, wall_mat(side, w, d, u, 0, z))


def bakery():
    a = Asset("bakery", 104)
    a.tint_jitter = 0.04
    # build with door on +X, then rotate 90 so the gable faces front (-Z in Godot)
    W, D, zt = 8.0, 6.2, 4.2
    stone_plinth(a, W, D, 0.75, mat="stone_block", seed=5, rows=2, cobble=0.42)
    walls(a, W, D, 0.65, zt, "plaster_pink", seed=5, bulge=0.04)
    timber_frame(a, W, D, 0.65, zt, openings={"right": [(-0.6, 2.4), (1.9, 2.0)], "front": [(-1.6, 1.6), (1.8, 1.6)],
                                               "back": [(-1.6, 1.6), (1.8, 1.6)], "left": [(0, 1.4)]}, seed=5, studs=1.4, braces=False)
    quoins(a, W, D, 0.65, zt, mat="stone_block", seed=5)
    # ENV_BRIEF: plaza shops are two-storey (eaves 6.4-7.2 m, ridge 10-12 m): jettied upper floor on oak joists
    z2 = zt + 3.0
    W2, D2 = W + 0.5, D + 0.5
    walls(a, W2, D2, zt, z2, "plaster_pink", seed=6, bulge=0.04)
    for side in ("front", "back", "right"):
        _joists(a, W2, D2, zt - 0.05, side)
    timber_frame(a, W2, D2, zt, z2, openings={"right": [(-1.5, 1.5), (1.5, 1.5)], "front": [(-1.6, 1.5), (1.8, 1.5)],
                                               "back": [(-1.6, 1.5), (1.8, 1.5)], "left": [(0, 1.4)]}, seed=6, studs=1.4, braces=True)
    for u in (-1.5, 1.5):
        framed_window(a, "right", W2, D2, u, zt + 0.85, 0.9, 1.25, shutters="door_teal", flowers=True, seed=90 + int(u))
    for side in ("front", "back"):
        for k, u in enumerate((-1.6, 1.8)):
            framed_window(a, side, W2, D2, u, zt + 0.85, 0.85, 1.2, shutters="door_teal", flowers=(side == "front"), seed=94 + k)
    shell2(a, W2, D2, z2, 4.0, "plaster_pink", "roof_terracotta", seed=5, win_r=0.6, win_z=1.3,
           mats=[("roof_terracotta", 0.92), ("roof_rose", 0.08)])
    # gable front (+X): door, shop window with awning, round loft window, sign, lantern
    plank_door(a, "right", W, D, -0.6, dw=1.6, dh=3.0, mat="door_teal", seed=5)
    framed_window(a, "right", W, D, 1.9, 1.15, 1.5, 1.6, arched=False, shutters=None, flowers=True, seed=51, panes=(3, 2))
    # bread on the display shelf behind the glass
    M = wall_mat("right", W, D, 1.9, 0.0, 1.2)
    for i in range(4):
        put(a, blob(0.13, loc=(-0.55 + i * 0.36, 0.0, 0.12), scale=(1.5, 0.8, 0.7), sub=2, amp=0.06, seed=i), "bread", M.copy(), sharp=None)
    striped_awning(a, wall_mat("right", W, D, 1.9, 0.0, 3.25), 2.2, depth=1.0, stripes=7, seed=5)
    gz = z2 + 1.3
    Mg = wall_mat("right", W2, D2, 0.0, 0.0, gz)
    put(a, torus(0.55, 0.1, 28, 8, rot=(90, 0, 0), loc=(0, 0.08, 0)), "wood_honey", Mg.copy(), sharp=None)
    put(a, cyl(0.55, 0.55, 0.05, 28, rot=(-90, 0, 0), loc=(0, -0.01, 0)), "window_glow", Mg.copy())
    for ang in (0, 45, 90, 135):
        put(a, rbox(1.1, 0.05, 0.05, bev=0.015, loc=(0, 0.07, 0), rot=(0, ang, 0)), "wood_honey", Mg.copy())
    hanging_sign(a, "right", W, D, -2.1, 3.5, em_bread, board="wood_honey")
    # long sides: framed windows with shutters + flower boxes, brick patches, ivy
    for side, us in (("front", (-1.6, 1.8)), ("back", (-1.6, 1.8))):
        for k, u in enumerate(us):
            framed_window(a, side, W, D, u, 1.4, 1.0, 1.4, shutters="door_teal", seed=60 + k + (side == "back") * 5)
    brick_patch(a, "front", W, D, 3.2, 0.95, cols=2, rows=2, seed=3)
    ivy_climb(a, "front", W, D, 3.4, 0.6, 3.2, seed=7)
    ivy_climb(a, "right", W, D, -2.9, 0.6, 3.6, seed=8)
    framed_window(a, "left", W2, D2, 0.0, z2 + 0.6, 0.8, 1.1, shutters="door_teal", flowers=False, seed=70)
    # brick bread oven at the back (-X before rotation) + its own brick chimney
    brick_dome(a, -W / 2 - 1.25, -0.3, 1.45, 0.55, seed=5)
    a.add(rbox(3.0, 3.4, 0.6, bev=0.1, loc=(-W / 2 - 1.25, -0.3, 0.3)), "fieldstone")
    stone_course_chimney(a, -W / 2 - 1.25, -1.2, 1.4, 4.6, w=0.6, d=0.6, mat="brick", mortar="stone_dark", seed=9, lean=0.01)
    stone_course_chimney(a, -1.6, -1.4, zt - 0.4, 12.8, w=1.0, d=0.9, mat="stone_block", seed=5, lean=0.012)
    # dressing out front (+X side)
    fx = W / 2
    table = Matrix.Translation(Vector((fx + 1.4, 1.9, 0)))
    put(a, rbox(1.4, 0.7, 0.07, bev=0.025, loc=(0, 0, 0.85)), "wood_honey", table.copy())
    for x in (-0.6, 0.6):
        for y in (-0.28, 0.28):
            put(a, rbox(0.07, 0.07, 0.85, bev=0.02, loc=(x, y, 0.42)), "wood", table.copy())
    put(a, rbox(1.3, 0.6, 0.015, loc=(0, 0, 0.89)), "cloth_cream", table.copy())
    for i, (x, fill) in enumerate(((-0.4, "bread"), (0.35, "bread"))):
        basket(a, table @ Matrix.Translation(Vector((x, 0, 0.9))), 0.24, 0.17, fill=fill, seed=i)
    chalkboard(a, Matrix.Translation(Vector((fx + 1.3, -2.2, 0))) @ Matrix.Rotation(math.radians(80), 4, "Z"))
    for i, (x, y) in enumerate(((fx + 0.55, -3.3), (fx + 0.5, -2.8), (fx + 0.9, -3.05))):
        sack(a, Matrix.Translation(Vector((x, y, 0))), 0.6, seed=i)
    barrel(a, Matrix.Translation(Vector((-W / 2 + 0.2, D / 2 + 0.7, 0))), 1.0)
    crate(a, Matrix.Translation(Vector((-W / 2 + 1.3, D / 2 + 0.65, 0))), 0.7)
    for i, (x, y, pm) in enumerate(((fx + 0.45, 3.4, "petal_pink"), (fx + 0.35, -1.6, "petal_yellow"))):
        put(a, cyl(0.2, 0.26, 0.45, 16, bev=0.03), "chimney_pot", Matrix.Translation(Vector((x, y, 0))))
        planting(a, Matrix.Translation(Vector((x, y, 0.4))), 0.4, 0.0, 0.0, seed=10 + i, petals=(pm,), depth=0.35)
    plank_bench(a, Matrix.Translation(Vector((-W / 2 + 4.0, D / 2 + 0.8, 0))) @ Matrix.Rotation(math.radians(180), 4, "Z"))
    lean_building(a, -0.8, 1.2)
    rotate_all(a, 90)
    a.export("buildings")


# ======================================================================================= cottage
def cottage_rose():
    a = Asset("cottage_rose", 101)
    a.tint_jitter = 0.04
    w, d, zt = 7.0, 5.6, 3.9
    stone_plinth(a, w, d, 0.7, mat="stone_block", seed=1, cobble=0.4)
    walls(a, w, d, 0.6, zt, "plaster", seed=1, bulge=0.03)
    timber_frame(a, w, d, 0.6, zt, openings={"front": [(-0.9, 2.4), (1.8, 1.7)], "back": [(0, 1.6)], "right": [(0, 1.4)],
                                             "left": [(0, 1.4)]}, seed=1, studs=1.3, braces=False)
    shell2(a, w, d, zt, 3.5, "plaster", "roof_rose", seed=1, win_r=0.45, win_z=1.15)
    plank_door(a, "front", w, d, -0.9, mat="door_teal", seed=1)
    framed_window(a, "front", w, d, 1.8, 1.35, 1.0, 1.45, shutters="door_teal", seed=2)
    framed_window(a, "back", w, d, 0.0, 1.35, 1.0, 1.45, shutters="door_teal", seed=3)
    for side in ("right", "left"):
        framed_window(a, side, w, d, 0.0, 1.5, 0.9, 1.2, arched=True, shutters="door_teal", seed=4 + (side == "left"))
        Mg = wall_mat(side, w, d, 0.0, 0.0, zt + 1.15)
        put(a, torus(0.4, 0.08, 24, 8, rot=(90, 0, 0), loc=(0, 0.07, 0)), "wood_honey", Mg.copy(), sharp=None)
        put(a, cyl(0.4, 0.4, 0.05, 24, rot=(-90, 0, 0), loc=(0, -0.01, 0)), "window_glow", Mg.copy())
        put(a, rbox(0.8, 0.05, 0.05, bev=0.015, loc=(0, 0.07, 0)), "wood_honey", Mg.copy())
        put(a, rbox(0.05, 0.05, 0.8, bev=0.015, loc=(0, 0.07, 0)), "wood_honey", Mg.copy())
    brick_patch(a, "left", w, d, 2.0, 0.95, cols=2, rows=2, seed=12)
    ivy_climb(a, "front", w, d, -3.0, 0.6, 3.0, seed=13)
    ivy_climb(a, "right", w, d, 2.0, 0.6, 2.5, seed=14)
    stone_course_chimney(a, -2.3, -1.3, zt - 0.6, 8.6, w=1.0, d=0.9, mat="stone_block", seed=1, lean=0.012)
    # dressing
    bush(a, Matrix.Translation(Vector((2.9, 3.5, 0))), 0.6, "leaf_bush", seed=3, flowers=["petal_pink", "petal_white"], obj="Body")
    barrel(a, Matrix.Translation(Vector((-3.4, 3.1, 0))), 1.0)
    put(a, cyl(0.2, 0.26, 0.45, 16, bev=0.03), "chimney_pot", Matrix.Translation(Vector((-1.95, 3.5, 0))))
    planting(a, Matrix.Translation(Vector((-1.95, 3.5, 0.4))), 0.4, 0.0, 0.0, seed=21, petals=("petal_yellow",), depth=0.35)
    plank_bench(a, Matrix.Translation(Vector((1.8, 3.6, 0))) @ Matrix.Rotation(math.radians(180), 4, "Z"))
    crate(a, Matrix.Translation(Vector((-3.4, -1.0, 0))), 0.7)
    crate(a, Matrix.Translation(Vector((-3.35, -1.1, 0.7))) @ Matrix.Rotation(0.3, 4, "Z"), 0.55)
    lean_building(a, 1.3, 0.5)
    a.export("buildings")


ALL = {"bakery": bakery, "cottage_rose": cottage_rose}

if __name__ == "__main__":
    want = [x for x in sys.argv[1:] if x in ALL] or list(ALL)
    for w in want:
        reset()
        ALL[w]()
