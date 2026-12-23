"""Village dressing for the v0.2 "cozy, lit, decorated" pass (owner refs 23/24 are mood only: every design here is ours):
home_gate (stone-and-timber Hearth Gate archway), lantern_row (globe lamps on an iron rail), wall_lantern (globe on an iron
bracket). Origin base centre, front -Z (Blender +Y).
Run: source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_village.py [name...]"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
import buildkit2 as b2
from gen_plaza import A, ring_stones


def globe_on_bracket(a, M, s=1.0, obj="Lantern"):
    """Our plaza globe lamp, hung from a wrought-iron scroll bracket. M places the bracket root (local +X = out from the wall)."""
    def T(v):
        return M @ Vector(v)
    a.add(rbox(0.05 * s, 0.14 * s, 0.6 * s, bev=0.012, loc=tuple(T((0.0, 0, -0.1 * s)))), "iron_black")
    a.add(tube([T((0, 0, 0.12 * s)), T((0.32 * s, 0, 0.2 * s)), T((0.6 * s, 0, 0.12 * s))], 0.024 * s, sides=6), "iron_black", sharp=None)
    a.add(tube([T((0, 0, -0.36 * s)), T((0.22 * s, 0, -0.2 * s)), T((0.36 * s, 0, 0.14 * s))], 0.018 * s, sides=5), "iron_black", sharp=None)
    c = T((0.6 * s, 0, -0.2 * s))
    a.add(tube([T((0.6 * s, 0, 0.12 * s)), T((0.6 * s, 0, 0.02 * s))], 0.012 * s, sides=4), "iron_black", sharp=None)
    a.add(cyl(0.1 * s, 0.14 * s, 0.07 * s, 10, loc=(c.x, c.y, c.z + 0.17 * s)), "brass", obj=obj)
    a.add(sphere(0.2 * s, 16, 12, loc=tuple(c)), "lantern_glow", obj=obj, sharp=None, tint=(1, 1, 1))
    a.add(cyl(0.07 * s, 0.02 * s, 0.08 * s, 8, loc=(c.x, c.y, c.z - 0.27 * s)), "iron_black", obj=obj)


def carved_flame(a, cx, cz, r, y, depth=0.1, obj="Body"):
    """Carved three-tongued hearth flame in relief (our emblem), no ring."""
    for dx, h, w, mat in ((0.0, 1.15, 0.42, "gold_paint"), (-0.36, 0.72, 0.3, "roof_terracotta"), (0.36, 0.8, 0.3, "roof_terracotta")):
        prof = [(dx * r, -0.55 * r)]
        for k in range(9):
            t = k / 8
            prof.append((dx * r + w * r * math.sin(math.pi * t) * (1 - 0.55 * t), -0.55 * r + h * r * t))
        for k in range(8, 0, -1):
            t = k / 8
            prof.append((dx * r - w * r * math.sin(math.pi * t) * (1 - 0.2 * t) * 0.8, -0.55 * r + h * r * t * 0.96))
        bm = prism(prof, depth, axis="y")
        xf(bm, loc=(cx, y, cz))
        a.add(bm, mat, obj=obj, sharp=60)


def climber(a, x, y, z0, z1, face_y, seed, roses=True, width=1.1):
    """Climbing rose / ivy up a pier face (cards lie against the face at y, facing +-Y)."""
    rnd = random.Random(seed)
    pts = [Vector((x + 0.28 * math.sin(k * 1.3 + seed), y + face_y * 0.03, z0 + (z1 - z0) * k / 9)) for k in range(10)]
    a.add(tube(pts, [0.035] * 9 + [0.015], sides=5), "bark_dark", sharp=None)
    n = int((z1 - z0) * 34)
    for i in range(n):
        t = rnd.random() ** 1.4                                # denser at the base
        p = Vector((x + rnd.uniform(-width / 2, width / 2) * (1 - 0.45 * t), y + face_y * rnd.uniform(0.03, 0.09), z0 + (z1 - z0) * t))
        tone = rnd.choice((0.62, 0.8, 1.0))
        a.add(b2.ivy_card(p, rnd.uniform(0.24, 0.36), rnd, cell=(0, 0)), "leafcard", sharp=None, tint=(tone, tone, tone * 0.9))
    if roses:
        for i in range(int((z1 - z0) * 5)):
            p = (x + rnd.uniform(-width / 2, width / 2) * 0.8, y + face_y * 0.1, z0 + 0.4 + (z1 - z0 - 0.5) * rnd.random())
            a.add(sphere(rnd.uniform(0.07, 0.1), 8, 6, loc=p, scale=(1, 0.7, 1)), rnd.choice(("petal_pink", "petal_pink", "petal_white")), sharp=None)


def home_gate():
    """The Hearth Gate (home-plot entrance), built from the village's own language: two stout fieldstone piers, a curved oak
    arch between them, and a little timber-framed gatehouse with a front-facing shingled gable like the cottages. Carved
    hearth-flame keystone, globe lamps on iron brackets, climbing roses, low wing walls with flower boxes.
    Clear opening 4.0 m wide, 5.4 m high at the crown; about 10.6 m to the ridge. Children Body, Lantern (4 globes)."""
    import gen_buildings as gb
    import v2patch
    v2patch.apply()
    a = A("home_gate", 500, ao=0.6)
    PX, PW, PD = 2.75, 1.5, 1.7                               # pier centre x, width, depth
    for sx in (-1, 1):
        x = sx * PX
        a.add(rbox(PW + 0.3, PD + 0.3, 0.55, bev=0.08, loc=(x, 0, 0.27)), "stone_block")
        a.add(rbox(PW, PD, 5.5, bev=0.1, seg=3, loc=(x, 0, 3.2)), "fieldstone")
        # dressed corner stones
        for k in range(11):
            for cx in (-1, 1):
                for cy in (-1, 1):
                    L = 0.46 if k % 2 == 0 else 0.3
                    a.add(rbox(L, 0.3 if k % 2 == 0 else 0.46, 0.4, bev=0.04,
                               loc=(x + cx * (PW / 2 - L / 2 + 0.04), cy * (PD / 2 - 0.12), 0.8 + k * 0.46)), "stone_block")
        a.add(rbox(PW + 0.24, PD + 0.24, 0.2, bev=0.06, loc=(x, 0, 6.0)), "stone_cream")          # pier cap / impost
        for sy in (-1, 1):                                    # globe lamps front and back, roses on the front, ivy on the back
            M = Matrix.Translation(Vector((x, sy * PD / 2, 3.3))) @ Matrix.Rotation(math.radians(90 * sy), 4, "Z")
            globe_on_bracket(a, M, 1.5)
        climber(a, x + sx * 0.1, PD / 2, 0.5, 5.5, 1, seed=600 + sx, roses=True, width=PW * 0.9)
        climber(a, x - sx * 0.2, -PD / 2, 0.5, 3.6, -1, seed=610 + sx, roses=False, width=PW * 0.8)
        # low wing wall stepping down, coping, flower box on top
        for k, (wx, L, h) in enumerate(((PW / 2 + 1.25, 2.5, 1.15), (PW / 2 + 3.4, 1.8, 0.8))):
            a.add(rbox(L, 0.6, h, bev=0.08, loc=(x + sx * wx, 0, h / 2)), "fieldstone")
            a.add(rbox(L + 0.14, 0.74, 0.13, bev=0.05, loc=(x + sx * wx, 0, h + 0.05)), "stone_cream")
            if k == 0:
                b2.planter_box(a, Matrix.Translation(Vector((x + sx * wx, 0.16, h + 0.12))), 1.9, seed=620 + sx)
        a.add(rbox(0.7, 0.8, 1.05, bev=0.08, loc=(x + sx * (PW / 2 + 4.6), 0, 0.52)), "stone_block")
        a.add(sphere(0.28, 14, 10, loc=(x + sx * (PW / 2 + 4.6), 0, 1.3)), "stone_cream", sharp=None)
    # curved oak arch (two laminated ribs, front and back) springing from the pier caps, crown at 5.0 m clear
    half = PX - PW / 2                                         # 2.0 -> 4.0 m clear
    for sy in (-0.55, 0.55):
        pts = [Vector((half * math.cos(t) * 1.02, sy, 3.9 + 1.75 * math.sin(t))) for t in [math.pi * k / 16 for k in range(17)]]
        a.add(tube(pts, 0.2, sides=8, uv=True), "wood_honey", sharp=None)
    for k in range(1, 8):                                       # oak cross ties between the ribs
        t = math.pi * k / 8
        a.add(rbox(0.16, 1.1, 0.16, bev=0.04, loc=(half * math.cos(t) * 1.02, 0, 3.9 + 1.75 * math.sin(t))), "wood_dark")
    for sx in (-1, 1):                                          # arch feet sit on stone corbels
        a.add(rbox(0.5, 1.5, 0.3, bev=0.06, loc=(sx * (half + 0.08), 0, 3.75)), "stone_cream")
    # timber-framed gatehouse over the arch
    W, D, z0, z1 = 7.3, 2.3, 6.1, 7.9
    gb.walls(a, W, D, z0, z1, "plaster", seed=7)
    gb.timber_frame(a, W, D, z0, z1, seed=7, braces=True, studs=1.2)
    a.add(rbox(W + 0.5, D + 0.4, 0.3, bev=0.06, loc=(0, 0, z0)), "timber")                        # bressummer on the pier caps
    gb.shell(a, W, D, z1, 2.4, "plaster", "roof_rose", axis="y", seed=7, overhang=0.55,
             roof_kw={"kick": 0.08, "flare": 0.03, "sag": 0.1, "bow": 0.15})     # plain cottage gable: no upswept corners
    for sy in (-1, 1):
        b2.framed_window(a, "front" if sy > 0 else "back", W, D, 0.0, z0 + 0.45, ww=0.9, hh=1.0, arched=True,
                         shutters="door_teal", flowers=True, seed=630 + sy)
        # carved keystone with the hearth flame, on the arch crown
        a.add(rbox(0.7, 0.34, 0.8, bev=0.06, loc=(0, sy * 0.62, 5.62)), "stone_cream")
        carved_flame(a, 0, 5.62, 0.26, sy * 0.82, depth=0.07)
    # threshold paving
    a.add(rbox(5.4, 2.6, 0.12, bev=0.04, loc=(0, 0, -0.04)), "stone_path")
    a.export("buildings")


def lantern_row():
    """8 m run of five of our glass globe lamps hanging from a wrought-iron rail between two iron posts (x = +-4, 4.4 m tall;
    globes clear 3.0 m). Children Body, Lantern."""
    a = A("lantern_row", 510, ao=0.4)
    for x in (-4, 4):
        a.add(cyl(0.28, 0.22, 0.35, 12, loc=(x, 0, 0), bev=0.04), "iron_black")
        a.add(tube([(x, 0, 0.3), (x, 0, 2.4), (x, 0, 4.4)], [0.075, 0.06, 0.05], sides=10, uv=True), "iron_black", sharp=None)
        a.add(torus(0.085, 0.028, 12, 6, loc=(x, 0, 0.75)), "brass", sharp=None)
        a.add(sphere(0.09, 10, 8, loc=(x, 0, 4.46)), "brass", sharp=None)
        sgn = -1 if x > 0 else 1
        a.add(torus(0.3, 0.022, 18, 6, rot=(90, 0, 0), loc=(x + sgn * 0.3, 0, 3.85), arc=200), "iron_black", sharp=None)
    zf = lambda x: 4.2 - 0.3 * (1 - (x / 4) ** 2)
    a.add(tube([Vector((x, 0, zf(x))) for x in [-4 + 8 * k / 24 for k in range(25)]], 0.022, sides=5), "iron_black", sharp=None)
    for i in range(5):
        x = -3.0 + i * 1.5
        z = zf(x)
        a.add(tube([(x, 0, z), (x, 0, z - 0.3)], 0.012, sides=4), "iron_black", sharp=None)
        a.add(cyl(0.1, 0.14, 0.07, 10, loc=(x, 0, z - 0.36)), "brass", obj="Lantern")
        a.add(sphere(0.21, 14, 10, loc=(x, 0, z - 0.56)), "lantern_glow", obj="Lantern", sharp=None, tint=(1, 1, 1))
        a.add(cyl(0.07, 0.02, 0.08, 8, loc=(x, 0, z - 0.84)), "iron_black", obj="Lantern")
    a.export("decor")


def wall_lantern():
    """Our globe lamp on a wrought-iron scroll bracket for walls and posts: root at the origin, arm points to -Z (front).
    Mount at 2.6-3.3 m. Child Lantern."""
    a = A("wall_lantern", 520, ao=0.0)
    globe_on_bracket(a, Matrix.Rotation(math.radians(90), 4, "Z"), 1.4)
    a.export("decor")


def village_roof_tiles():
    """Hand-laid shingle tiles for the Interiors team's walk-in village roofs (roof_<n>_village_shingle): an overlay that sits
    0.06 m above their straight-pitched roof deck, same footprint (ridge along X, eaves at +-(h + 0.55), gables at
    +-(h + 0.38)). Material `hs_roof`, so their house shader textures, tints and fades it with the rest of the roof."""
    U, WALL_H, EAVE_O, GABLE_O = 1.5, 3.60, 0.55, 0.38          # tools/housing/hkit.py
    RIDGE = {3: 2.4, 5: 3.3, 10: 5.0}
    for n in (3, 5, 10):
        h = n * U / 2
        rise = RIDGE[n]
        xs, hd = h + GABLE_O, h + EAVE_O
        name = "roof_%d_village_tiles" % n
        a = A(name, 540 + n, ao=0.0)
        b2.BIG_ROOFS[name] = (0.7, 0.5, 2) if n == 10 else (0.6, 0.46, 2)
        b2.STRIP_ROOFS.add(name)
        real = b2.roof_surface
        b2.roof_surface = lambda L, S, hh, ov, **kw: (lambda u, v, side: Vector((u * xs, side * v * hd, rise * (1.0 - v * hd / h))))
        try:
            b2.tile_roof(a, 2 * xs - 2 * EAVE_O, 2 * h, WALL_H + 0.12 + 0.06, rise, "hs_roof", overhang=EAVE_O, seed=540 + n,
                         axis="x", ridge_mat="hs_roof")
        finally:
            b2.roof_surface = real
        a.export("roofs")


def hearth_guard():
    """Low planted stone ring round the Great Hearth (AD r84/v35: the owner jumped into the fire from a bench). Inner radius 2.9 m
    (the shrine is 4.5 m wide), 0.55 m fieldstone wall + cream coping + flowers and leaf cards; a 0.9 m opening on -Z so the
    flame stays visible and the shrine can be tended, but too narrow to read as a walkway. Collision: the child
    `HearthGuard-colonly` (Godot import makes it a StaticBody) is 1.6 m tall round the full ring, so nobody can jump or walk in."""
    a = A("hearth_guard", 560, ao=0.3)
    R, H, n = 2.9, 0.55, 28
    gap = 0.9 / R                                  # radians
    rnd = random.Random(560)
    for k in range(n):
        a0 = -math.pi / 2 + gap / 2 + (2 * math.pi - gap) * k / n
        a1 = -math.pi / 2 + gap / 2 + (2 * math.pi - gap) * (k + 1) / n - 0.01
        am = (a0 + a1) / 2
        L = R * (a1 - a0) + 0.02
        c = Vector((math.cos(am) * R, math.sin(am) * R, 0))
        rot = math.degrees(am) + 90
        a.add(rbox(L + 0.1, 0.42, H, bev=0.05, loc=tuple(c + Vector((0, 0, H / 2))), rot=(0, 0, rot)), "fieldstone",
              tint=tuple([1 + rnd.uniform(-0.06, 0.04)] * 3))
        a.add(rbox(L + 0.16, 0.56, 0.1, bev=0.03, loc=tuple(c + Vector((0, 0, H + 0.04))), rot=(0, 0, rot)), "stone_cream",
              tint=tuple([1 + rnd.uniform(-0.05, 0.04)] * 3))
        if True:           # planting along the outer half of the coping: flowers face outward, never over the fire
            M = Matrix.Translation(c * 1.07 + Vector((0, 0, H + 0.06))) @ Matrix.Rotation(am - math.pi / 2, 4, "Z")
            b2.planting(a, M, L * 1.6, 0.0, 0.0, seed=560 + k, petals=(("petal_yellow", "petal_white", "petal_orange")[k % 3],), depth=0.18)
    for sgn in (-1, 1):                            # stone posts with ball finials flank the opening
        ang = -math.pi / 2 + sgn * gap / 2
        p = Vector((math.cos(ang) * R, math.sin(ang) * R, 0))
        a.add(rbox(0.5, 0.5, 0.85, bev=0.06, loc=tuple(p + Vector((0, 0, 0.42)))), "stone_block")
        a.add(sphere(0.2, 12, 8, loc=tuple(p + Vector((0, 0, 1.0)))), "stone_cream", sharp=None)
    # invisible collision ring (full circle, no gap), 1.6 m tall
    for k in range(20):
        am = 2 * math.pi * (k + 0.5) / 20
        c = Vector((math.cos(am) * R, math.sin(am) * R, 0))
        a.add(rbox(2 * math.pi * R / 20 + 0.1, 0.5, 1.6, bev=0.0, seg=1, loc=tuple(c + Vector((0, 0, 0.8))), rot=(0, 0, math.degrees(am) + 90)),
              "stone_cream", obj="HearthGuard-colonly", tint=(1, 1, 1))
    a.export("decor")


def border_beds():
    """Edge planting for the square (v35: "planting framing the edges, never intersecting props"): a low stone-edged bed,
    0.35 m kerb, soil, leaf cards and clustered flowers, in a 2 m straight piece and a 2 m arc for r = 12 m. Pieces tile end to end
    along X. Colour variants: border_bed_warm (yellows/oranges), border_bed_cool (blues/whites/pinks)."""
    for name, petals in (("border_bed_warm", ("petal_yellow", "petal_orange", "petal_white")),
                         ("border_bed_cool", ("petal_blue", "petal_white", "petal_pink", "petal_purple"))):
        for arc in (False, True):
            nm = name + ("_arc" if arc else "")
            a = A(nm, 570 + arc, ao=0.2)
            rnd = random.Random(570 + arc + len(name))
            segs = 4
            for k in range(segs):
                u0, u1 = -1.0 + 2.0 * k / segs, -1.0 + 2.0 * (k + 1) / segs
                for side, y in (("front", -0.4), ("back", 0.4)):
                    if arc:
                        R = 12.0 + y
                        th0, th1 = u0 / 12.0, u1 / 12.0
                        pm = Vector((math.sin((th0 + th1) / 2) * R, 12.0 - math.cos((th0 + th1) / 2) * R, 0))
                        rot = math.degrees((th0 + th1) / 2)
                        L = R * (th1 - th0) + 0.01
                    else:
                        pm = Vector(((u0 + u1) / 2, y, 0)); rot = 0.0; L = u1 - u0 + 0.01
                    a.add(rbox(L, 0.16, 0.35 if side == "front" else 0.42, bev=0.04, loc=tuple(pm + Vector((0, 0, 0.17)))), "stone_block",
                          tint=tuple([1 + rnd.uniform(-0.06, 0.04)] * 3))
                    bm = a.parts["Body"][-1][0]
                    bmesh.ops.rotate(bm, verts=bm.verts, cent=pm, matrix=Matrix.Rotation(math.radians(rot), 3, "Z"))
            soil = rbox(2.0, 0.66, 0.06, bev=0.0, seg=1, loc=(0, 0, 0.29))
            if arc:
                for v in soil.verts:
                    th = v.co.x / 12.0
                    R = 12.0 + v.co.y
                    v.co.x, v.co.y = math.sin(th) * R, 12.0 - math.cos(th) * R
            a.add(soil, "soil")
            for k in range(segs):
                u = -0.75 + 0.5 * k
                if arc:
                    th = u / 12.0
                    pos = Vector((math.sin(th) * 12.0, 12.0 - math.cos(th) * 12.0, 0.3)); ang = th
                else:
                    pos = Vector((u, 0, 0.3)); ang = 0.0
                M = Matrix.Translation(pos) @ Matrix.Rotation(ang, 4, "Z") @ Matrix.Translation(Vector((0, -0.15, 0)))
                b2.planting(a, M, 0.5, 0.0, 0.0, seed=580 + k + arc * 10, petals=(petals[k % len(petals)],), depth=0.5)
            a.export("decor")


ALL = {"home_gate": home_gate, "lantern_row": lantern_row, "wall_lantern": wall_lantern, "village_roof_tiles": village_roof_tiles, "hearth_guard": hearth_guard, "border_beds": border_beds}

if __name__ == "__main__":
    want = [x for x in sys.argv[1:] if x in ALL] or list(ALL)
    for w in want:
        reset()
        ALL[w]()
