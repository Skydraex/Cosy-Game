"""Plaza dressing (refs 16-19 mood): tiered fountain, topiary, iron globe lamp posts, stone-bordered raised flower
beds, wrought-iron railing, stone urn planter, bollard post. Origin at base centre, front -Z.
Run: source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_plaza.py [name...]"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
from buildkit import put, bush
from gen_trees import leaf_card, ATLAS_CELL


def A(name, seed=0, ao=0.35):
    a = Asset(name, seed)
    a.ao_height = ao
    return a


def ring_stones(a, r, z, n, size, mat="stone_block", seed=0, h=0.32, depth=0.42):
    """A ring of individual bevelled coping stones (fountain basin rim, round beds)."""
    rnd = random.Random(seed)
    for i in range(n):
        a0 = 2 * math.pi * i / n
        a1 = 2 * math.pi * (i + 1) / n - 0.025
        prof = []
        for k in range(4):
            ang = a0 + (a1 - a0) * k / 3
            prof.append((math.cos(ang) * (r + depth / 2), math.sin(ang) * (r + depth / 2)))
        for k in range(3, -1, -1):
            ang = a0 + (a1 - a0) * k / 3
            prof.append((math.cos(ang) * (r - depth / 2), math.sin(ang) * (r - depth / 2)))
        bm = bmesh.new()
        bot = [bm.verts.new((x, y, z)) for x, y in prof]
        top = [bm.verts.new((x, y, z + h * rnd.uniform(0.92, 1.05))) for x, y in prof]
        bm.faces.new(list(reversed(bot)))
        bm.faces.new(top)
        m = len(prof)
        for k in range(m):
            bm.faces.new((bot[k], bot[(k + 1) % m], top[(k + 1) % m], top[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bevel(bm, 0.045, 2, angle=30)
        a.add(unit(bm), mat, sharp=50, tint=tuple([1 + rnd.uniform(-0.08, 0.05)] * 3))


def water_disc(a, r, z, mat="water", seg=40):
    a.add(cyl(r, r, 0.02, seg, loc=(0, 0, z)), mat)


def fountain():
    """Tiered stone fountain: octagon-ish basin of coping stones, central pedestal, two bowls, water sheets."""
    a = A("fountain", 300, ao=0.5)
    a.add(cyl(3.0, 3.1, 0.12, 40, loc=(0, 0, -0.06)), "stone_path")
    a.add(cyl(2.35, 2.35, 0.55, 40, loc=(0, 0, 0.0)), "fieldstone")
    ring_stones(a, 2.45, 0.5, 22, 0.4, mat="stone_cream", seed=1)
    water_disc(a, 2.25, 0.42)
    # pedestal with carved rings
    a.add(cyl(0.55, 0.42, 0.9, 20, loc=(0, 0, 0.4), bev=0.05), "stone_cream")
    for z, r in ((0.45, 0.62), (1.25, 0.5)):
        a.add(torus(r, 0.07, 24, 8, loc=(0, 0, z)), "stone_cream", sharp=None)
    # lower bowl
    bowl = sphere(1.25, 32, 12, loc=(0, 0, 1.75), scale=(1, 1, 0.45))
    bmesh.ops.delete(bowl, geom=[v for v in bowl.verts if v.co.z > 1.74], context="VERTS")
    bmesh.ops.solidify(bowl, geom=bowl.faces[:], thickness=0.12)
    a.add(bowl, "stone_cream", sharp=None)
    a.add(torus(1.25, 0.08, 36, 8, loc=(0, 0, 1.74)), "gold_paint", sharp=None)
    water_disc(a, 1.17, 1.68)
    a.add(cyl(0.3, 0.22, 0.8, 16, loc=(0, 0, 1.7), bev=0.04), "stone_cream")
    bowl2 = sphere(0.7, 28, 10, loc=(0, 0, 2.75), scale=(1, 1, 0.45))
    bmesh.ops.delete(bowl2, geom=[v for v in bowl2.verts if v.co.z > 2.74], context="VERTS")
    bmesh.ops.solidify(bowl2, geom=bowl2.faces[:], thickness=0.1)
    a.add(bowl2, "stone_cream", sharp=None)
    a.add(torus(0.7, 0.06, 28, 8, loc=(0, 0, 2.74)), "gold_paint", sharp=None)
    water_disc(a, 0.64, 2.69)
    # finial + spout jet + splash rings
    a.add(sphere(0.18, 14, 10, loc=(0, 0, 3.0)), "gold_paint", sharp=None)
    a.add(cyl(0.06, 0.04, 0.2, 10, loc=(0, 0, 3.12)), "gold_paint")
    jet = [Vector((0, 0, 3.3)), Vector((0, 0, 3.7)), Vector((0, 0, 3.95))]
    a.add(tube(jet, [0.06, 0.045, 0.02], sides=10), "water_fall", sharp=None)
    a.add(sphere(0.1, 10, 8, loc=(0, 0, 3.92), scale=(1.2, 1.2, 0.6)), "foam_white", sharp=None)
    for r, z in ((0.66, 2.7), (1.2, 1.69), (1.6, 0.43), (1.75, 0.43)):
        a.add(torus(r, 0.03, 40, 5, loc=(0, 0, z)), "foam_white", sharp=None)
    # falling water sheets (water accent shader animates them)
    for r_top, z_top, z_bot, n in ((0.72, 2.74, 1.7, 1), (1.28, 1.74, 0.45, 1)):
        P = []
        for i in range(41):
            ang = 2 * math.pi * i / 40
            col = []
            for j in range(5):
                t = j / 4
                rr = r_top + 0.08 + 0.18 * t ** 0.5
                col.append(Vector((math.cos(ang) * rr, math.sin(ang) * rr, z_top - (z_top - z_bot) * t)))
            P.append(col)
        a.add(grid_slab(P, 0.02), "water_fall", sharp=None)
    # flowers + lily pads in the basin
    rnd = random.Random(3)
    for i in range(6):
        ang = rnd.uniform(0, 6.28)
        rr = rnd.uniform(1.5, 2.0)
        a.add(cyl(0.22, 0.22, 0.02, 14, loc=(math.cos(ang) * rr, math.sin(ang) * rr, 0.45)), "leaf_ivy")
        if i % 2 == 0:
            pb, c, _ = flower((math.cos(ang) * rr, math.sin(ang) * rr, 0.5), size=0.12, petals=7)
            a.add(pb, "petal_pink", sharp=None)
            a.add(c, "flower_center", sharp=None)
    a.export("decor")


def topiary():
    """Clipped topiary: ball, double ball on a stem and a cone, each in a square stone planter."""
    for name, kind, seed in (("topiary_ball", "ball", 310), ("topiary_double", "double", 311), ("topiary_cone", "cone", 312)):
        a = A(name, seed, ao=0.3)
        a.add(rbox(0.9, 0.9, 0.7, bev=0.08, loc=(0, 0, 0.35)), "stone_block")
        a.add(rbox(1.05, 1.05, 0.12, bev=0.04, loc=(0, 0, 0.72)), "stone_block")
        a.add(rbox(0.8, 0.8, 0.06, loc=(0, 0, 0.74)), "soil")
        shapes = []
        if kind == "ball":
            shapes = [((0, 0, 1.4), 0.62)]
        elif kind == "double":
            shapes = [((0, 0, 1.25), 0.45), ((0, 0, 2.2), 0.36)]
            a.add(tube([(0, 0, 0.75), (0, 0, 2.0)], 0.05, sides=6, uv=True), "bark")
        else:
            shapes = []
            cone = cyl(0.55, 0.06, 1.8, 24, loc=(0, 0, 0.78))
            cone = subsurf(cone, 2)
            wobble(cone, 0.04, 2.0, seed)
            a.add(cone, "leaf_hedge", obj="Hedge", sharp=None, tint=(0.7, 0.75, 0.75))
            add_cards_on(a, cone, (0, 0, 1.6), "leaf_elder", 70, 0.28, seed)
        for c, r in shapes:
            b = blob(r, loc=c, sub=3, amp=0.06, seed=seed)
            a.add(b, "leaf_hedge", obj="Hedge", sharp=None, tint=(0.7, 0.75, 0.75))
            add_cards_on(a, b, c, "leaf_elder", int(140 * r * r), 0.3, seed + int(r * 100))
        a.set_proxy("Hedge", (Vector((0, 0, 1.6)), Vector((0.8, 0.8, 1.2)), 0.5))
        a.export("decor")


def add_cards_on(a, bm, center, leafmat, n, size, seed):
    """Short clipped leaf cards hugging a topiary surface (cards face outward)."""
    from mathutils.bvhtree import BVHTree
    bvh = BVHTree.FromBMesh(bm)
    rnd = random.Random(seed)
    C = Vector(center)
    cell = ATLAS_CELL.get(leafmat, (2, 1))
    for i in range(n):
        el = rnd.uniform(-0.8, 1.0)
        az = rnd.uniform(0, 6.28)
        d = Vector((math.cos(az) * (1 - el * el) ** 0.5, math.sin(az) * (1 - el * el) ** 0.5, el))
        hit = bvh.ray_cast(C + d * 4.0, -d, 8.0)
        if hit[0] is None:
            continue
        card = leaf_card(hit[0] + hit[1] * 0.03, hit[1], size * rnd.uniform(0.8, 1.15), cell, rnd)
        v = 0.85 + 0.2 * rnd.random()
        a.add(card, "leafcard", obj="Hedge", sharp=None, tint=(v, v, v * 0.92))


def globe_lamp():
    """Wrought-iron lamp post with a glowing globe (child 'Lantern'), scrolls and a fluted base."""
    a = A("lamp_globe", 320, ao=0.3)
    a.add(cyl(0.32, 0.26, 0.35, 16, loc=(0, 0, 0), bev=0.04), "iron_black")
    a.add(cyl(0.2, 0.12, 0.4, 12, loc=(0, 0, 0.33), bev=0.03), "iron_black")
    a.add(tube([(0, 0, 0.7), (0, 0, 2.2), (0, 0, 3.3)], [0.075, 0.06, 0.055], sides=12, uv=True), "iron_black", sharp=None)
    for z in (0.72, 2.0, 3.25):
        a.add(torus(0.09, 0.03, 14, 6, loc=(0, 0, z)), "brass", sharp=None)
    for k in range(4):
        ang = k * 90
        curl = torus(0.16, 0.022, 18, 6, rot=(90, 0, ang), loc=(0, 0, 0), arc=260)
        xf(curl, loc=(math.cos(math.radians(ang)) * 0.17, math.sin(math.radians(ang)) * 0.17, 2.95))
        a.add(curl, "iron_black", sharp=None)
    a.add(cyl(0.2, 0.12, 0.12, 12, loc=(0, 0, 3.3)), "iron_black")
    a.add(sphere(0.3, 20, 14, loc=(0, 0, 3.72)), "lantern_glow", obj="Lantern", sharp=None)
    a.add(cyl(0.14, 0.2, 0.1, 12, loc=(0, 0, 3.42)), "brass", obj="Lantern")
    a.add(cyl(0.12, 0.02, 0.2, 12, loc=(0, 0, 4.0)), "iron_black", obj="Lantern")
    a.add(sphere(0.05, 8, 6, loc=(0, 0, 4.22)), "brass", obj="Lantern", sharp=None)
    a.export("decor")


def raised_bed():
    """2.4 x 1.2 m raised flower bed with a coping-stone border and clustered flowers (3-7 of one colour)."""
    for name, petals, seed in (("raised_bed", ["petal_pink", "petal_purple", "petal_white"], 330),
                               ("raised_bed_warm", ["petal_yellow", "petal_orange", "petal_red"], 331)):
        a = A(name, seed, ao=0.3)
        rnd = random.Random(seed)
        W, D, H = 2.4, 1.2, 0.5
        a.add(rbox(W - 0.2, D - 0.2, H - 0.05, bev=0.05, loc=(0, 0, (H - 0.05) / 2)), "fieldstone")
        a.add(rbox(W - 0.3, D - 0.3, 0.05, loc=(0, 0, H - 0.02)), "soil")
        # coping stones around the edge
        for (x0, y0, x1, y1) in ((-W / 2, -D / 2, W / 2, -D / 2), (W / 2, -D / 2, W / 2, D / 2), (W / 2, D / 2, -W / 2, D / 2), (-W / 2, D / 2, -W / 2, -D / 2)):
            L = math.hypot(x1 - x0, y1 - y0)
            n = max(2, int(L / 0.42))
            for i in range(n):
                t0, t1 = i / n, (i + 1) / n
                cx_, cy_ = x0 + (x1 - x0) * (t0 + t1) / 2, y0 + (y1 - y0) * (t0 + t1) / 2
                along_x = abs(x1 - x0) > 0.01
                sx = L / n - 0.03 if along_x else 0.24
                sy = 0.24 if along_x else L / n - 0.03
                bm = rbox(sx, sy, 0.16 * rnd.uniform(0.9, 1.1), bev=0.04, loc=(cx_, cy_, H + 0.02))
                wobble(bm, 0.01, 3, seed + i)
                a.add(unit(bm), "stone_block", sharp=None, tint=tuple([1 + rnd.uniform(-0.08, 0.05)] * 3))
        # flower clumps: each clump one colour
        for k in range(6):
            cx_ = -0.8 + (k % 3) * 0.8 + rnd.uniform(-0.1, 0.1)
            cy_ = -0.22 if k < 3 else 0.22
            col = petals[k % len(petals)]
            a.add(blob(0.2, loc=(cx_, cy_, H + 0.12), scale=(1.2, 1, 0.7), sub=2, amp=0.25, seed=k), "leaf_bush", sharp=None)
            for j in range(rnd.randint(3, 7)):
                pb, c, st = flower((cx_ + rnd.uniform(-0.15, 0.15), cy_ + rnd.uniform(-0.1, 0.1), H + 0.28 + rnd.uniform(0, 0.15)), size=0.1,
                                   petals=5, tilt=(rnd.uniform(-20, 20), rnd.uniform(-20, 20), rnd.uniform(0, 70)))
                a.add(pb, col, sharp=None)
                a.add(c, "flower_center", sharp=None)
        a.export("decor")


def iron_railing():
    """2 m wrought-iron railing section between two stone posts with ball finials (tiles along X)."""
    a = A("iron_railing", 340, ao=0.2)
    for x in (-1.0, 1.0):
        a.add(rbox(0.3, 0.3, 1.0, bev=0.05, loc=(x, 0, 0.5)), "stone_block")
        a.add(rbox(0.38, 0.38, 0.1, bev=0.03, loc=(x, 0, 1.03)), "stone_block")
        a.add(sphere(0.13, 14, 10, loc=(x, 0, 1.22)), "stone_block", sharp=None)
    for z in (0.12, 0.95):
        a.add(rbox(1.72, 0.04, 0.04, bev=0.01, loc=(0, 0, z)), "iron_black")
    for i in range(12):
        x = -0.82 + i * 1.64 / 11
        a.add(rbox(0.025, 0.025, 0.95, bev=0.006, loc=(x, 0, 0.6)), "iron_black")
        a.add(cyl(0.03, 0.0, 0.1, 6, loc=(x, 0, 1.06)), "iron_black")
    for i in range(5):
        x = -0.65 + i * 0.325
        a.add(torus(0.12, 0.014, 18, 5, rot=(90, 0, 0), loc=(x, 0, 0.55), arc=300), "iron_black", sharp=None)
    a.export("decor")


def urn_planter():
    a = A("urn_planter", 350, ao=0.3)
    prof = [(0.0, 0.0), (0.3, 0.0), (0.3, 0.08), (0.14, 0.18), (0.12, 0.35), (0.32, 0.55), (0.42, 0.8), (0.46, 0.92), (0.4, 0.95)]
    bm = bmesh.new()
    rings = []
    seg = 24
    for r, z in prof:
        rings.append([bm.verts.new((math.cos(2 * math.pi * j / seg) * r, math.sin(2 * math.pi * j / seg) * r, z)) for j in range(seg)])
    for a0, b0 in zip(rings, rings[1:]):
        for j in range(seg):
            bm.faces.new((a0[j], a0[(j + 1) % seg], b0[(j + 1) % seg], b0[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    a.add(bm, "stone_block", sharp=None)
    a.add(cyl(0.4, 0.4, 0.03, 20, loc=(0, 0, 0.88)), "soil")
    bush(a, Matrix.Translation(Vector((0, 0, 0.82))), 0.4, "leaf_bush", seed=350, flowers=["petal_purple", "petal_white"], obj="Bush")
    for k in range(5):
        ang = k * 1.25
        a.add(tube([(math.cos(ang) * 0.4, math.sin(ang) * 0.4, 0.9), (math.cos(ang) * 0.55, math.sin(ang) * 0.55, 0.7), (math.cos(ang) * 0.5, math.sin(ang) * 0.5, 0.35)],
                   [0.05, 0.04, 0.02], sides=5), "leaf_ivy", obj="Bush", sharp=None)
    a.export("decor")


def bollard():
    a = A("stone_bollard", 360, ao=0.3)
    a.add(rbox(0.36, 0.36, 0.75, bev=0.05, loc=(0, 0, 0.375)), "stone_block")
    a.add(rbox(0.44, 0.44, 0.1, bev=0.03, loc=(0, 0, 0.8)), "stone_block")
    a.add(sphere(0.17, 14, 10, loc=(0, 0, 1.03)), "stone_block", sharp=None)
    a.add(blob(0.12, loc=(0.1, 0.05, 1.12), scale=(1.3, 1.2, 0.4), sub=2, amp=0.3), "moss", sharp=None)
    a.export("decor")


ALL = {"fountain": fountain, "topiary": topiary, "globe_lamp": globe_lamp, "raised_bed": raised_bed,
       "iron_railing": iron_railing, "urn_planter": urn_planter, "bollard": bollard}

if __name__ == "__main__":
    want = [x for x in sys.argv[1:] if x in ALL] or list(ALL)
    for w in want:
        reset()
        ALL[w]()
