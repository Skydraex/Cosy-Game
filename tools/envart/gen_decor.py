"""Storybook decor props. Origin at base centre, front faces Godot -Z (Blender +Y).
Run:  source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_decor.py [name...]
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
from buildkit import *


def A(name, seed=0, ao=0.35):
    a = Asset(name, seed)
    a.ao_height = ao
    return a


def post(a, x, y, h, r=0.09, mat="wood", lean=(0, 0), cap=True, seed=0):
    rnd = random.Random(seed)
    lx = lean[0] + rnd.uniform(-0.03, 0.03)
    ly = lean[1] + rnd.uniform(-0.03, 0.03)
    pts = [(x, y, -0.15), (x + lx * 0.5, y + ly * 0.5, h * 0.5), (x + lx, y + ly, h)]
    a.add(tube(pts, [r * 1.05, r, r * 0.95], sides=8, cap=True), mat, sharp=None)
    if cap:
        a.add(sphere(r * 1.05, 10, 6, loc=(x + lx, y + ly, h), scale=(1, 1, 0.8)), mat, sharp=None)
    return Vector((x + lx, y + ly, h))


# ---------------------------------------------------------------------------------- fences
def fence():
    """2 m crooked wooden fence section (posts at x=±1). Tiles along local X."""
    a = A("fence", 1)
    tops = [post(a, x, 0, 1.15 + 0.05 * i, lean=(0.02 * (-1) ** i, 0.03), seed=i) for i, x in enumerate((-1.0, 1.0))]
    for z, sag in ((0.45, 0.05), (0.85, 0.07)):
        pts = curve_pts((-1.05, 0.06, z), (1.05, 0.06, z + 0.03), (0, 0, -sag), n=8, noise_amp=0.02, seed=int(z * 10))
        a.add(tube(pts, 0.055, sides=7), "wood_light", sharp=None)
    a.export("decor")


def fence_post():
    a = A("fence_post", 2)
    post(a, 0, 0, 1.25, seed=3)
    a.export("decor")


def fence_gate():
    """2 m gate (hinge post at x=-1, latch post at x=+1). Child 'Gate' pivots at the hinge (rotate around Y)."""
    a = A("fence_gate", 3)
    post(a, -1.0, 0, 1.35, r=0.11, seed=4)
    post(a, 1.0, 0, 1.35, r=0.11, seed=5)
    a.set_origin("Gate", (-0.88, 0, 0))
    for z in (0.35, 0.95):
        a.add(rbox(1.75, 0.08, 0.12, bev=0.03, loc=(0, 0.05, z)), "wood_light", obj="Gate")
    for i in range(6):
        x = -0.8 + i * 0.32
        h = 1.1 + 0.12 * math.sin(math.pi * i / 5)
        a.add(rbox(0.16, 0.06, h, bev=0.04, loc=(x, 0.1, h / 2 + 0.1)), "wood_light", obj="Gate")
        a.add(sphere(0.08, 8, 5, loc=(x, 0.1, h + 0.1), scale=(1, 0.4, 1)), "wood_light", obj="Gate", sharp=None)
    a.add(rbox(0.1, 0.06, 1.0, bev=0.02, loc=(0, 0.02, 0.65), rot=(0, 52, 0)), "wood", obj="Gate")
    a.add(torus(0.07, 0.02, 10, 4, rot=(90, 0, 0), loc=(0.75, 0.16, 0.7)), "iron_black", obj="Gate", sharp=None)
    a.export("decor")


def fence_picket():
    """2 m white picket fence section with rounded pickets."""
    a = A("fence_picket", 4)
    for x in (-1.0, 1.0):
        a.add(rbox(0.14, 0.14, 1.15, bev=0.04, loc=(x, 0, 0.55)), "paint_white")
        a.add(sphere(0.1, 10, 6, loc=(x, 0, 1.15)), "paint_white", sharp=None)
    for z in (0.35, 0.8):
        a.add(rbox(2.0, 0.06, 0.1, bev=0.025, loc=(0, -0.06, z)), "paint_white")
    for i in range(7):
        x = -0.78 + i * 0.26
        h = 0.95 + 0.06 * math.cos(math.pi * (i - 3) / 3)
        prof = arch_profile(0.14, h, 6)
        bm = prism(prof, 0.05, axis="y")
        bevel(bm, 0.015, 1)
        xf(bm, loc=(x, 0.0, 0.05))
        a.add(bm, "paint_white", sharp=50)
    a.export("decor")


def hedge():
    """2 m × 0.9 m clipped-but-soft hedge section."""
    a = A("hedge", 5)
    bm = rbox(2.0, 0.9, 1.1, bev=0.4, seg=3, loc=(0, 0, 0.55))
    bm = subsurf(bm, 1)
    wobble(bm, 0.07, 2.2, 5)
    a.add(bm, "leaf_hedge", obj="Hedge", sharp=None)
    a.set_proxy("Hedge", (Vector((0, 0, 0.5)), Vector((1.2, 0.6, 0.7)), 0.5))
    a.export("decor")


# ---------------------------------------------------------------------------------- flora
def flower_cluster(name, petals, n=7, seed=0, spread=0.4, size=0.15, leaves=True, tulip=False):
    """Ground flower clump (Lookdev v35 gate: "no stick flowers on bare slabs"). A low soil mound sunk into the ground,
    fully covered by leafy ground cover (leaf cards in 3 tones, angled up and out), with clustered flower heads (one
    colour per cluster) sitting IN the leaves on short hidden stems. Nothing reads as a bare disc or a lone stick."""
    import buildkit2 as b2
    a = A(name, seed, ao=0.15)
    rnd = random.Random(seed)
    R = spread + 0.2
    # soil mound: a flattened dome, its rim 4 cm below ground so no edge ever shows
    a.add(sphere(R * 0.95, 14, 6, loc=(0, 0, -0.04), scale=(1.0, 1.0, 0.16)), "soil", sharp=None)
    # leafy ground cover: rings of cards, lower and flatter at the rim, taller in the middle
    nc = int(10 + 26 * R)
    for i in range(nc):
        ang = rnd.uniform(0, 2 * math.pi)
        r = R * math.sqrt(rnd.uniform(0.0, 1.0))
        out = r / R
        p = Vector((math.cos(ang) * r, math.sin(ang) * r, 0.04 + (1.0 - out) * 0.12 + rnd.uniform(0, 0.05)))
        d = Vector((math.cos(ang) * (0.25 + out * 0.9), math.sin(ang) * (0.25 + out * 0.9), 1.0)).normalized()
        card = b2._card(p, d, rnd.uniform(0.2, 0.3), rnd, (2, 1))
        tone = rnd.choice((0.7, 0.85, 1.0))
        a.add(card, "leafcard", sharp=None, tint=(tone, tone, tone * 0.92))
    # flower clusters: 2-4 clusters of 3-6 heads, one colour each
    ncl = max(2, min(4, int(n / 3)))
    for c in range(ncl):
        ca = 2 * math.pi * c / ncl + rnd.uniform(-0.4, 0.4)
        cr = R * rnd.uniform(0.15, 0.55)
        col = petals[c % len(petals)]
        for _ in range(rnd.randint(3, 6)):
            fx = math.cos(ca) * cr + rnd.uniform(-0.1, 0.1)
            fy = math.sin(ca) * cr + rnd.uniform(-0.1, 0.1)
            h = 0.16 + rnd.uniform(0.0, 0.14)
            if tulip:
                cup = sphere(0.055, 10, 8, loc=(fx, fy, h + 0.06), scale=(1, 1, 1.3))
                for v in cup.verts:
                    if v.co.z > h + 0.1:
                        v.co.z = h + 0.1 + (v.co.z - h - 0.1) * 0.3
                        v.co.x = fx + (v.co.x - fx) * 1.15
                        v.co.y = fy + (v.co.y - fy) * 1.15
                a.add(cup, col, obj="Flowers", sharp=None)
                a.add(tube([(fx, fy, 0.05), (fx, fy, h + 0.02)], 0.012, sides=5), "grass_tuft", obj="Flowers", sharp=None)
            else:
                pb, cc, _st = flower((fx, fy, h), size=size * rnd.uniform(0.7, 0.95), petals=rnd.choice((5, 6)),
                                     tilt=(rnd.uniform(-25, 25), rnd.uniform(-25, 25), rnd.uniform(0, 90)))
                a.add(pb, col, obj="Flowers", sharp=None)
                a.add(cc, "flower_center", obj="Flowers", sharp=None)
    a.export("decor")


def tulips():
    flower_cluster("flowers_tulips", ["petal_red", "petal_pink", "petal_yellow", "petal_orange"], n=9, seed=31, spread=0.35, tulip=True)


def grass_tuft():
    a = A("grass_tuft", 32, ao=0.0)
    rnd = random.Random(32)
    for i in range(12):
        ang = 2 * math.pi * i / 12 + rnd.uniform(-0.2, 0.2)
        L = rnd.uniform(0.35, 0.6)
        d = Vector((math.cos(ang), math.sin(ang), 0))
        pts = [d * 0.04, d * 0.12 + Vector((0, 0, L * 0.6)), d * (0.22 + L * 0.2) + Vector((0, 0, L))]
        a.add(tube(pts, [0.035, 0.025, 0.004], sides=4), "grass_tuft", obj="Grass", sharp=None)
    a.export("decor")


def reeds():
    """Cattails/reeds for lake and river edges."""
    a = A("reeds", 33, ao=0.0)
    rnd = random.Random(33)
    for i in range(11):
        ang = rnd.uniform(0, 6.28)
        r = rnd.uniform(0, 0.45)
        x, y = math.cos(ang) * r, math.sin(ang) * r
        h = rnd.uniform(1.0, 1.6)
        lx = rnd.uniform(-0.15, 0.15)
        a.add(tube([(x, y, -0.2), (x + lx * 0.3, y, h * 0.5), (x + lx, y, h)], [0.025, 0.02, 0.01], sides=5), "grass_tuft", obj="Reeds", sharp=None)
        if i % 2 == 0:
            a.add(cyl(0.045, 0.045, 0.28, 8, loc=(x + lx * 0.85, y, h * 0.78), bev=0.02), "wood_dark", obj="Reeds")
        else:
            L = h * 0.7
            a.add(tube([(x, y, 0), (x + 0.1, y + 0.05, L * 0.6), (x + 0.3, y + 0.1, L)], [0.04, 0.03, 0.005], sides=4), "leaf_willow", obj="Reeds", sharp=None)
    a.export("decor")


def lily_pads():
    a = A("lily_pads", 34, ao=0.0)
    rnd = random.Random(34)
    for i in range(5):
        ang = rnd.uniform(0, 6.28)
        r = rnd.uniform(0.1, 0.8)
        s = rnd.uniform(0.25, 0.4)
        prof = []
        for k in range(19):
            t = math.radians(20 + k * 320 / 18)
            prof.append((math.cos(t) * s, math.sin(t) * s))
        prof.append((0, 0))
        bm = bmesh.new()
        vs = [bm.verts.new((p[0], p[1], 0.02)) for p in prof]
        bm.faces.new(vs)
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.03)
        xf(bm, rot=(0, 0, rnd.uniform(0, 360)), loc=(math.cos(ang) * r, math.sin(ang) * r, 0))
        a.add(bm, "leaf_ivy", sharp=60)
        if i == 1:
            pb, c, _ = flower((math.cos(ang) * r, math.sin(ang) * r, 0.08), size=0.12, petals=7)
            a.add(pb, "petal_pink", sharp=None)
            a.add(c, "flower_center", sharp=None)
    a.export("decor")


def bushes():
    for name, mat, r, flowers, seed in (("bush_round", "leaf_bush", 0.8, None, 40), ("bush_flowering", "leaf_bush_dark", 0.75, ["petal_pink", "petal_white"], 41),
                                        ("bush_small", "leaf_bush", 0.45, None, 42), ("bush_hydrangea", "leaf_bush_dark", 0.7, ["petal_blue", "petal_purple"], 43)):
        a = A(name, seed, ao=0.0)
        bush(a, Matrix(), r, mat, seed=seed, flowers=flowers, obj="Bush")
        a.set_proxy("Bush", (Vector((0, 0, r * 0.7)), Vector((r * 1.1, r * 1.1, r * 0.9)), 0.7))
        a.export("decor")


def mushrooms():
    for name, cap, glow, seed in (("mushrooms_red", "mush_red", False, 50), ("mushrooms_brown", "mush_brown", False, 51), ("mushrooms_glow", "mush_glow", True, 52)):
        a = A(name, seed, ao=0.1)
        rnd = random.Random(seed)
        for i in range(5):
            ang = rnd.uniform(0, 6.28)
            r = rnd.uniform(0, 0.25) if i else 0.0
            s = rnd.uniform(0.9, 1.5) * (1.4 if i == 0 else 1.0)
            x, y = math.cos(ang) * r, math.sin(ang) * r
            h = 0.22 * s
            a.add(tube([(x, y, -0.05), (x + 0.01, y, h * 0.6), (x, y, h)], [0.05 * s, 0.045 * s, 0.04 * s], sides=8), "mush_stem", sharp=None)
            c = sphere(0.13 * s, 14, 8, loc=(x, y, h), scale=(1, 1, 0.75))
            for v in c.verts:
                if v.co.z < h:
                    v.co.z = h - (h - v.co.z) * 0.2
            a.add(c, cap, sharp=None)
            if not glow:
                for k in range(4):
                    t = rnd.uniform(0, 6.28)
                    a.add(sphere(0.022 * s, 6, 4, loc=(x + math.cos(t) * 0.08 * s, y + math.sin(t) * 0.08 * s, h + 0.06 * s), scale=(1, 1, 0.4)), "mush_spot", sharp=None)
        a.export("decor")


def ivy():
    """Ivy patch for walls: lies in the XZ plane (Godot), hugging a wall that faces -Z. 1.5 × 2 m."""
    a = A("ivy_wall", 60, ao=0.0)
    rnd = random.Random(60)
    for s in range(4):
        x = -0.6 + s * 0.4
        pts = [(x + 0.2 * math.sin(k * 0.9 + s), 0.05, 2.2 - k * 0.3) for k in range(8)]
        a.add(tube(pts, 0.015, sides=4), "wood_dark", obj="Leaves", sharp=None)
        for (px, py, pz) in pts:
            for k in range(3):
                a.add(sphere(0.09, 7, 4, loc=(px + rnd.uniform(-0.15, 0.15), 0.07, pz + rnd.uniform(-0.12, 0.12)), scale=(1, 0.3, 0.8),
                             rot=(0, rnd.uniform(0, 90), 0)), "leaf_ivy", obj="Leaves", sharp=None)
    a.export("decor")


# ---------------------------------------------------------------------------------- garden
def flower_bed():
    """2 × 1 m raised bed with stone edging and mixed flowers."""
    a = A("flower_bed", 70)
    rnd = random.Random(70)
    a.add(rbox(2.0, 1.0, 0.25, bev=0.1, loc=(0, 0, 0.12)), "soil")
    n = 14
    for i in range(n):
        t = i / n
        per = 6.0
        d = t * per
        if d < 2.0:
            p = (-1.0 + d, -0.55)
        elif d < 3.0:
            p = (1.05, -0.5 + (d - 2.0))
        elif d < 5.0:
            p = (1.0 - (d - 3.0), 0.55)
        else:
            p = (-1.05, 0.5 - (d - 5.0))
        a.add(boulder(0.16, loc=(p[0], p[1], 0), scale=(1.2, 1, 0.9), seed=i, sub=2, amp=0.2, sink=0.1), "cobble", sharp=None)
    for i in range(9):
        x = -0.75 + (i % 5) * 0.37
        y = -0.2 if i < 5 else 0.2
        x += 0.18 if i >= 5 else 0
        a.add(blob(0.2, loc=(x, y, 0.32), scale=(1, 1, 0.8), sub=2, amp=0.2, seed=i), "leaf_bush", sharp=None)
        pm = ["petal_pink", "petal_yellow", "petal_white", "petal_purple", "petal_red"][i % 5]
        for k in range(3):
            a.add(blob(0.07, loc=(x + rnd.uniform(-0.12, 0.12), y + rnd.uniform(-0.12, 0.12), 0.48 + rnd.uniform(0, 0.08)), sub=1, amp=0.2, seed=k + i), pm, sharp=None)
    a.export("decor")


def planter():
    a = A("planter", 71)
    a.add(rbox(1.2, 0.55, 0.6, bev=0.07, loc=(0, 0, 0.3)), "wood_honey")
    for x in (-0.6, 0.6):
        for y in (-0.27, 0.27):
            a.add(rbox(0.1, 0.1, 0.7, bev=0.03, loc=(x, y, 0.33)), "wood")
    a.add(rbox(1.1, 0.45, 0.05, loc=(0, 0, 0.6)), "soil")
    flower_box(a, Matrix.Translation(Vector((0, -0.12, 0.55))), 1.05, seed=71)
    a.export("decor")


def flower_pot():
    for name, pm, seed in (("flower_pot", "petal_pink", 72), ("flower_pot_yellow", "petal_yellow", 73)):
        a = A(name, seed)
        bm = cyl(0.17, 0.24, 0.42, 16, bev=0.03)
        a.add(bm, "chimney_pot")
        a.add(torus(0.25, 0.04, 16, 6, loc=(0, 0, 0.42)), "chimney_pot", sharp=None)
        a.add(blob(0.24, loc=(0, 0, 0.55), scale=(1, 1, 0.8), sub=2, amp=0.2, seed=seed), "leaf_bush", sharp=None)
        rnd = random.Random(seed)
        for k in range(6):
            t = rnd.uniform(0, 6.28)
            a.add(blob(0.07, loc=(math.cos(t) * 0.15, math.sin(t) * 0.15, 0.68 + rnd.uniform(0, 0.08)), sub=1, amp=0.2, seed=k), pm, sharp=None)
        a.export("decor")


def garden_arch():
    """Rose-covered garden arch, walk through along local Z (opening 1.6 m wide, 2.9 m clear)."""
    a = A("garden_arch", 74)
    for sx in (-1, 1):
        for sy in (-0.3, 0.3):
            a.add(rbox(0.12, 0.12, 2.2, bev=0.04, loc=(sx * 0.95, sy, 1.1)), "paint_white")
        for z in (0.5, 1.1, 1.7):
            a.add(rbox(0.06, 0.66, 0.06, bev=0.02, loc=(sx * 0.95, 0, z)), "paint_white")
    for sy in (-0.3, 0.3):
        pts = [Vector((math.cos(t) * 0.95, sy, 2.2 + math.sin(t) * 0.95)) for t in [k * math.pi / 14 for k in range(15)]]
        a.add(tube(pts, 0.06, sides=6), "paint_white", sharp=None)
    # climbing rose (AD r74): a woody vine wound up both posts and over the arch, dense small leaf cards in three tones
    # (thicker at the feet), and a few small rose clusters (3-5 five-petal blooms each) - no blob plates
    from gen_trees import leaf_card
    rnd = random.Random(74)
    def arch_pt(t):
        if t < 0.3:
            return Vector((-0.95, 0, 0.15 + t / 0.3 * 2.05))
        if t < 0.7:
            ang = math.pi - (t - 0.3) / 0.4 * math.pi
            return Vector((math.cos(ang) * 0.95, 0, 2.2 + math.sin(ang) * 0.95))
        return Vector((0.95, 0, 2.2 - (t - 0.7) / 0.3 * 2.05))
    for sy in (-0.3, 0.3):
        pts = [arch_pt(k / 40) + Vector((0.05 * math.sin(k * 1.7), sy + 0.06 * math.cos(k * 1.3), 0)) for k in range(41)]
        a.add(tube(pts, 0.022, sides=5), "bark_dark", obj="Leaves", sharp=None)
    for k in range(330):
        t = rnd.random()
        foot = 1.0 if (t < 0.12 or t > 0.88) else 0.0
        if rnd.random() < 0.35 and not foot:
            t = rnd.choice((rnd.uniform(0.0, 0.15), rnd.uniform(0.85, 1.0)))     # denser at the feet
        base = arch_pt(t)
        side = rnd.choice((-1, 1))
        p = base + Vector((rnd.uniform(-0.14, 0.14), side * rnd.uniform(0.2, 0.42), rnd.uniform(-0.12, 0.12)))
        out = (p - Vector((0, 0, 2.2))) if 0.3 <= t <= 0.7 else Vector((math.copysign(1, base.x), 0, 0))
        d = (out.normalized() * 0.4 + Vector((0, side, 0)) * 0.6 + Vector((0, 0, 0.3))).normalized()
        tone = rnd.choice((0.62, 0.8, 1.0))
        a.add(leaf_card(p, d, rnd.uniform(0.17, 0.26), (3, 0), rnd), "leafcard", obj="Leaves", sharp=None,
              tint=(tone * 0.9, tone, tone * 0.85))
    for c in range(9):
        t = (c + 0.5) / 9 + rnd.uniform(-0.03, 0.03)
        side = (-1, 1)[c % 2]
        cen = arch_pt(t) + Vector((rnd.uniform(-0.08, 0.08), side * 0.38, rnd.uniform(-0.05, 0.08)))
        col = ("petal_pink", "petal_pink", "petal_white", "petal_red")[c % 4]
        for b in range(rnd.randint(3, 5)):
            q = cen + Vector((rnd.uniform(-0.12, 0.12), side * rnd.uniform(0.0, 0.06), rnd.uniform(-0.1, 0.1)))
            pb, cc, _ = flower(tuple(q), size=rnd.uniform(0.09, 0.12), petals=5,
                               tilt=(90 * side + rnd.uniform(-25, 25), rnd.uniform(-20, 20), rnd.uniform(0, 70)))
            a.add(pb, col, obj="Leaves", sharp=None)
            a.add(cc, "flower_center", obj="Leaves", sharp=None)
    a.export("decor")


# ---------------------------------------------------------------------------------- props
def props():
    a = A("barrel", 80); barrel(a, Matrix(), 1.0); a.export("decor")
    a = A("barrel_water", 81)
    barrel(a, Matrix(), 0.85, mat="wood")
    a.add(cyl(0.38, 0.38, 0.02, 16, loc=(0, 0, 0.78)), "water")
    a.export("decor")
    a = A("crate", 82); crate(a, Matrix(), 0.8); a.export("decor")
    a = A("crate_stack", 83)
    crate(a, Matrix.Translation(Vector((-0.45, 0, 0))), 0.8)
    crate(a, Matrix.Translation(Vector((0.45, 0.05, 0))) @ Matrix.Rotation(0.15, 4, "Z"), 0.75)
    crate(a, Matrix.Translation(Vector((0.0, 0, 0.8))) @ Matrix.Rotation(-0.2, 4, "Z"), 0.65)
    a.export("decor")
    a = A("crate_produce", 84)
    crate(a, Matrix(), 0.8)
    produce_pile(a, Matrix.Translation(Vector((0, 0, 0.5))), "apple", n=9, r=0.1, spread=0.28, seed=3)
    a.export("decor")
    a = A("sack", 85); sack(a, Matrix(), seed=1); a.export("decor")
    a = A("sack_pile", 86)
    for i, (x, y, z) in enumerate(((-0.3, 0, 0), (0.3, 0.05, 0), (0, -0.05, 0.42))):
        sack(a, Matrix.Translation(Vector((x, y, z))), seed=i)
    a.export("decor")
    a = A("basket_apples", 87); basket(a, Matrix(), 0.32, 0.28, fill="apple", seed=1); a.export("decor")
    a = A("bucket", 88)
    a.add(cyl(0.18, 0.22, 0.35, 14, bev=0.02), "wood_honey")
    for z in (0.08, 0.28):
        a.add(torus(0.19 + z * 0.1, 0.015, 14, 4, loc=(0, 0, z)), "iron_black", sharp=None)
    a.add(torus(0.21, 0.012, 14, 4, rot=(90, 0, 0), loc=(0, 0, 0.36), arc=180), "iron_black", sharp=None)
    a.add(cyl(0.2, 0.2, 0.02, 14, loc=(0, 0, 0.3)), "water")
    a.export("decor")


def lanterns():
    a = A("lantern", 90, ao=0.0)
    lantern(a, Matrix(), 0.5, obj="Lantern")
    a.export("decor")
    a = A("lantern_post", 91)
    post(a, 0, 0, 1.4, r=0.08, mat="wood_dark", seed=91)
    a.add(tube([(0, 0, 1.35), (0.25, 0, 1.45), (0.45, 0, 1.4)], 0.03, sides=5), "iron_black", sharp=None)
    lantern(a, Matrix.Translation(Vector((0.45, 0, 0.82))), 0.5, obj="Lantern")
    a.export("decor")


def bunting():
    """6 m string of pennant flags between two poles (poles at x=±3)."""
    a = A("bunting", 92)
    for x in (-3, 3):
        post(a, x, 0, 3.2, r=0.08, mat="wood", seed=x + 10)
    pts = [Vector((x, 0, 3.0 - 0.5 * (1 - (x / 3) ** 2))) for x in [-3 + 6 * k / 16 for k in range(17)]]
    a.add(tube(pts, 0.012, sides=4), "rope", sharp=None)
    cols = ["cloth_red", "cloth_yellow", "cloth_teal", "cloth_pink", "cloth_cream", "cloth_blue"]
    for i in range(13):
        x = -2.6 + i * 0.43
        z = 3.0 - 0.5 * (1 - (x / 3) ** 2)
        bm = prism([(-0.15, 0.0), (0.15, 0.0), (0.0, -0.35)], 0.015, axis="y")
        xf(bm, loc=(x, 0, z))
        a.add(bm, cols[i % len(cols)], obj="Flags")
    a.export("decor")


def bench():
    a = A("bench", 93)
    for i in range(3):
        a.add(rbox(1.9, 0.16, 0.07, bev=0.03, loc=(0, -0.2 + i * 0.19, 0.5)), "wood_honey")
    for i in range(2):
        a.add(rbox(1.9, 0.06, 0.15, bev=0.03, loc=(0, -0.42, 0.78 + i * 0.22), rot=(-12, 0, 0)), "wood_honey")
    for x in (-0.8, 0.8):
        pts = [(x, 0.2, 0.0), (x, 0.15, 0.42), (x, -0.1, 0.47), (x, -0.4, 0.5), (x, -0.45, 1.05)]
        a.add(tube(pts, 0.04, sides=6), "iron_black", sharp=None)
        a.add(tube([(x, -0.38, 0.0), (x, -0.36, 0.45)], 0.04, sides=6), "iron_black", sharp=None)
        a.add(torus(0.1, 0.02, 12, 4, rot=(0, 90, 0), loc=(x, 0.18, 0.55), arc=270), "iron_black", sharp=None)
    a.export("decor")


def signpost():
    """Direction signpost with three arrow boards (blank, readable shapes)."""
    a = A("signpost", 94)
    post(a, 0, 0, 2.6, r=0.1, mat="wood_dark", seed=94)
    a.add(boulder(0.3, scale=(1.2, 1.2, 0.5), seed=94, sub=2), "stone")
    for i, (z, ang, m) in enumerate(((2.25, 20, "wood_honey"), (1.85, -150, "wood_light"), (1.45, 95, "wood_honey"))):
        prof = [(-0.1, -0.15), (0.75, -0.15), (0.95, 0.0), (0.75, 0.15), (-0.1, 0.15)]
        bm = prism(prof, 0.06, axis="y")
        bevel(bm, 0.025, 2)
        xf(bm, rot=(0, 0, ang), loc=(0, 0, z))
        a.add(bm, m, sharp=50)
    a.add(sphere(0.12, 10, 6, loc=(0, 0, 2.62), scale=(1, 1, 0.7)), "roof_rose", sharp=None)
    a.export("decor")


def cart():
    """Hand cart with big wheels and a load of pumpkins & sacks. Handles toward +X."""
    a = A("cart", 95)
    a.add(rbox(2.0, 1.3, 0.12, bev=0.04, loc=(0, 0, 0.8)), "wood_honey")
    for sy in (-1, 1):
        a.add(rbox(2.0, 0.08, 0.4, bev=0.03, loc=(0, sy * 0.62, 1.05)), "wood")
    for sx in (-1, 1):
        a.add(rbox(0.08, 1.3, 0.4, bev=0.03, loc=(sx * 0.98, 0, 1.05)), "wood")
    for sy in (-1, 1):
        a.add(torus(0.55, 0.07, 24, 8, rot=(90, 0, 0), loc=(-0.2, sy * 0.75, 0.6)), "wood_dark", sharp=None)
        for k in range(6):
            ang = k * 30
            a.add(rbox(0.05, 0.05, 1.05, bev=0.015, loc=(-0.2, sy * 0.75, 0.6), rot=(0, ang, 0)), "wood_dark")
        a.add(cyl(0.1, 0.1, 0.16, 10, rot=(90, 0, 0), loc=(-0.2, sy * 0.83, 0.6)), "iron_black")
        a.add(tube([(1.0, sy * 0.45, 0.85), (1.8, sy * 0.45, 0.65), (2.1, sy * 0.42, 0.6)], 0.045, sides=6), "wood", sharp=None)
    a.add(cyl(0.05, 0.05, 0.6, 6, loc=(0.85, 0, 0.0)), "wood")
    for i, (x, y) in enumerate(((-0.5, -0.3), (0.0, 0.25), (0.45, -0.25), (-0.4, 0.3))):
        pumpkin(a, Matrix.Translation(Vector((x, y, 0.86))), 0.24 + 0.04 * (i % 2), seed=i)
    sack(a, Matrix.Translation(Vector((0.6, 0.25, 0.86))), 0.5, seed=4)
    a.export("decor")


def pumpkin(a, M, r=0.3, seed=0):
    bm = sphere(r, 20, 10, scale=(1, 1, 0.75))
    for v in bm.verts:
        ang = math.atan2(v.co.y, v.co.x)
        k = 1 + 0.06 * math.cos(ang * 8)
        v.co.x *= k
        v.co.y *= k
    xf(bm, loc=(0, 0, r * 0.72))
    put(a, bm, "pumpkin", M.copy(), sharp=None)
    put(a, tube([(0, 0, r * 1.3), (0.03, 0, r * 1.55), (0.1, 0.02, r * 1.7)], [0.05, 0.04, 0.03], sides=6), "pumpkin_stem", M.copy(), sharp=None)


def pumpkins():
    a = A("pumpkin", 96); pumpkin(a, Matrix(), 0.35); a.export("decor")
    a = A("pumpkin_pile", 97)
    rnd = random.Random(97)
    for i, (x, y, r) in enumerate(((-0.4, 0, 0.38), (0.35, 0.1, 0.32), (0.0, -0.45, 0.28), (0.05, 0.05, 0.25), (0.6, -0.4, 0.22))):
        z = 0.42 if i == 3 else 0.0
        pumpkin(a, Matrix.Translation(Vector((x, y, z))) @ Matrix.Rotation(rnd.uniform(0, 6), 4, "Z"), r, seed=i)
    a.add(blob(0.25, loc=(-0.7, 0.4, 0.05), scale=(1.5, 1, 0.4), sub=2, amp=0.2), "hay", sharp=None)
    a.export("decor")


def hay():
    a = A("hay_bale", 98)
    bm = rbox(1.4, 0.8, 0.7, bev=0.22, seg=3, loc=(0, 0, 0.35))
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
    wobble(bm, 0.04, 3.0, 98)
    a.add(bm, "hay", sharp=None)
    for x in (-0.35, 0.35):
        a.add(torus(0.42, 0.02, 4, 4, loc=(x, 0, 0.35), rot=(0, 90, 0), scale=(1, 1.0, 0.85)), "rope", sharp=None)
    a.export("decor")
    a = A("hay_round", 99)
    bm = cyl(0.75, 0.75, 1.1, 24, rot=(90, 0, 0), loc=(0, 0.55, 0.75))
    bevel(bm, 0.2, 3, angle=30)
    wobble(bm, 0.03, 3.0, 99)
    a.add(bm, "hay", sharp=None)
    a.add(torus(0.6, 0.05, 24, 6, rot=(90, 0, 0), loc=(0, 0.56, 0.75)), "thatch_dark", sharp=None)
    a.export("decor")


def log_pile():
    a = A("log_pile", 100)
    for row, n in enumerate((4, 3, 2)):
        for i in range(n):
            y = -0.9 + (i + row * 0.5) * 0.6
            a.add(cyl(0.28, 0.28, 2.0, 14, loc=(-1.0, y, 0.28 + row * 0.48), rot=(0, 90, 0), bev=0.04), "bark")
            for ex in (-1.01, 1.01):
                a.add(cyl(0.25, 0.25, 0.02, 14, loc=(ex if ex > 0 else -1.03, y, 0.28 + row * 0.48), rot=(0, 90, 0)), "log_end")
    a.export("decor")


def rocks_small():
    for name, n, seed in (("rock_small", 1, 110), ("rock_cluster", 4, 111), ("pebbles", 7, 112)):
        a = A(name, seed, ao=0.2)
        rnd = random.Random(seed)
        for i in range(n):
            ang = rnd.uniform(0, 6.28)
            r = 0 if i == 0 else rnd.uniform(0.4, 0.9) * (0.6 if name == "pebbles" else 1.0)
            s = (0.5 if name == "rock_small" else 0.6 if i == 0 else rnd.uniform(0.2, 0.35)) * (0.35 if name == "pebbles" else 1.0)
            a.add(chunk_rock(s, loc=(math.cos(ang) * r, math.sin(ang) * r, 0), scale=(1.2, 1.0, 0.8), seed=seed * 10 + i,
                             cuts=6, sink=0.3, bev=0.05, sub=2 if s < 0.4 else 3), "stone", sharp=35)
        a.export("decor")


def stepping_stones():
    a = A("stepping_stones", 113, ao=0.0)
    for i in range(5):
        a.add(chunk_rock(0.32, loc=(0.25 * math.sin(i * 1.3), i * 0.75 - 1.5, -0.02), scale=(1.3, 1.1, 0.25), seed=i + 113,
                         cuts=5, sink=0.05, bev=0.04, sub=2), "stone_path", sharp=35)
    a.export("decor")


def well_trough():
    a = A("trough", 114)
    a.add(rbox(1.8, 0.7, 0.55, bev=0.1, loc=(0, 0, 0.35)), "wood")
    a.add(rbox(1.55, 0.45, 0.02, loc=(0, 0, 0.52)), "water")
    for x in (-0.75, 0.75):
        a.add(rbox(0.12, 0.8, 0.12, bev=0.03, loc=(x, 0, 0.06)), "wood_dark")
    a.export("decor")


def picnic():
    a = A("picnic_table", 115)
    a.add(rbox(2.0, 0.9, 0.08, bev=0.03, loc=(0, 0, 0.8)), "wood_honey")
    a.add(rbox(1.9, 0.8, 0.02, loc=(0, 0, 0.85)), "cloth_red")
    for i in range(5):
        a.add(rbox(0.3, 0.3, 0.021, loc=(-0.8 + i * 0.4, -0.25 + (i % 2) * 0.5, 0.851)), "cloth_cream")
    for sy in (-1, 1):
        a.add(rbox(2.0, 0.3, 0.07, bev=0.03, loc=(0, sy * 0.75, 0.45)), "wood_honey")
        for sx in (-0.75, 0.75):
            a.add(rbox(0.08, 1.7, 0.08, bev=0.02, loc=(sx, 0, 0.4), rot=(sy * 28, 0, 0)), "wood")
    basket(a, Matrix.Translation(Vector((0.4, 0, 0.86))), 0.2, 0.18, fill="apple")
    a.add(cyl(0.08, 0.08, 0.2, 10, loc=(-0.4, 0.1, 0.86)), "glass")
    a.export("decor")


def swing():
    """Pip's playground swing (child 'Seat' pivots at the top bar: rotate around local X)."""
    a = A("swing", 116)
    for sx in (-1.1, 1.1):
        for sy in (-0.6, 0.6):
            a.add(tube([(sx, sy, -0.1), (sx * 0.9, sy * 0.1, 2.6)], 0.08, sides=8), "wood", sharp=None)
    a.add(tube([(-1.2, 0, 2.6), (1.2, 0, 2.6)], 0.09, sides=8), "wood", sharp=None)
    a.set_origin("Seat", (0, 0, 2.55))
    for x in (-0.3, 0.3):
        a.add(tube([(x, 0, 2.55), (x, 0, 0.6)], 0.02, sides=4), "rope", obj="Seat", sharp=None)
    a.add(rbox(0.8, 0.32, 0.07, bev=0.03, loc=(0, 0, 0.58)), "cloth_red", obj="Seat")
    a.export("decor")


def mailbox():
    a = A("mailbox", 117)
    post(a, 0, 0, 1.0, r=0.07, mat="wood", seed=117, cap=False)
    bm = rbox(0.35, 0.6, 0.3, bev=0.03, loc=(0, 0, 1.1))
    a.add(bm, "door_blue")
    a.add(cyl(0.175, 0.175, 0.6, 14, rot=(90, 0, 0), loc=(0, 0.3, 1.25)), "door_blue")
    a.add(rbox(0.04, 0.03, 0.3, bev=0.01, loc=(0.19, -0.1, 1.35)), "iron_black")
    a.add(rbox(0.04, 0.2, 0.12, bev=0.01, loc=(0.2, -0.15, 1.45)), "cloth_red")
    a.export("decor")


def birdhouse():
    a = A("birdhouse", 118)
    post(a, 0, 0, 2.0, r=0.06, mat="wood", seed=118, cap=False)
    a.add(rbox(0.4, 0.35, 0.45, bev=0.04, loc=(0, 0, 2.2)), "plaster_yellow")
    a.add(cyl(0.07, 0.07, 0.05, 12, rot=(-90, 0, 0), loc=(0, 0.19, 2.28)), "black" if False else "wood_dark")
    rf, _ = shingle_roof(0.45, 0.4, 0.3, 0.08, rows=2, th=0.04, scallop=0.03, bow=0.03, sag=0.01, kick=0.02)
    xf(rf, rot=(0, 0, 90), loc=(0, 0, 2.42))
    a.add(rf, "roof_rose")
    a.export("decor")


# ---------------------------------------------------------------------------------- quest landmarks
def waystone():
    """Ancient mossy standing stone with glowing star rune (main-quest waystones)."""
    a = A("waystone", 120, ao=0.6)
    a.add(chunk_rock(0.6, loc=(0, 0, 0), scale=(0.9, 0.6, 3.2), seed=120, cuts=8, sink=0.1, bev=0.08), "stone_cool", sharp=35)
    a.add(chunk_rock(0.6, loc=(0, 0, 0), scale=(1.8, 1.4, 0.35), seed=121, cuts=6, sink=0.3, bev=0.06), "stone", sharp=35)
    for k in range(4):
        ang = math.radians(90 + (k - 1.5) * 25)
        a.add(cyl(0.03, 0.03, 0.03, 6, loc=(math.cos(ang) * 0.3, 0.37, 2.1 + math.sin(k) * 0.15), rot=(-90, 0, 0)), "starstone_glow")
    bm = bmesh.new()
    for i in range(10):
        ang = math.pi / 2 + math.pi * i / 5
        r = 0.32 if i % 2 == 0 else 0.13
    a.add(cyl(0.22, 0.22, 0.04, 5, rot=(-90, 0, 0), loc=(0, 0.33, 1.5)), "starstone_glow")
    a.export("decor")


def hearth_shrine():
    """Small stone hearth shrine with an eternal warm flame (main quest 'hearth_shrine')."""
    a = A("hearth_shrine", 121, ao=0.5)
    a.add(chunk_rock(1.1, scale=(1.3, 1.3, 0.35), seed=122, cuts=7, sink=0.3), "stone_warm", sharp=35)
    rnd = random.Random(121)
    for k in range(10):
        ang = 2 * math.pi * k / 10
        a.add(chunk_rock(0.28, loc=(math.cos(ang) * 0.75, math.sin(ang) * 0.75, 0.35), scale=(1.2, 1, 1.0), seed=k + 130, cuts=5, sink=0.1, sub=2, bev=0.04), "stone", sharp=35)
    a.add(blob(0.35, loc=(0, 0, 0.65), scale=(1, 1, 1.4), sub=2, amp=0.25, seed=3), "fire_glow", obj="Flame", sharp=None)
    a.add(blob(0.2, loc=(0, 0, 0.95), scale=(1, 1, 1.6), sub=2, amp=0.2, seed=4), "lantern_glow", obj="Flame", sharp=None)
    for k in range(3):
        ang = 2 * math.pi * k / 3 + 0.5
        a.add(tube([(math.cos(ang) * 1.3, math.sin(ang) * 1.3, 0), (math.cos(ang) * 1.25, math.sin(ang) * 1.25, 1.6)], 0.09, sides=6), "timber", sharp=None)
        lantern(a, Matrix.Translation(Vector((math.cos(ang) * 1.25, math.sin(ang) * 1.25, 1.1))), 0.4)
    # ENV_BRIEF: the Great Hearth is a landmark (Ø 4-5 m, 3-3.5 m tall): ring beam + small shingled cap on the three posts,
    # open at the centre so the flame's smoke and glow rise through; the whole piece is built 1.6x (RESIZE).
    a.add(torus(1.27, 0.09, 30, 6, loc=(0, 0, 1.6)), "timber", sharp=None)
    cap = cyl(1.55, 0.42, 0.5, 20, loc=(0, 0, 1.62), caps=False)
    bmesh.ops.solidify(cap, geom=cap.faces[:], thickness=0.07)
    a.add(cap, "roof_rose", sharp=None)
    a.add(torus(0.42, 0.06, 18, 6, loc=(0, 0, 2.12)), "timber", sharp=None)
    a.export("decor")


def ruin_arch():
    """Crumbling mossy stone arch (starfall ruin / sunken garden). Walk through along local Z; 3 m opening."""
    a = A("ruin_arch", 123, ao=0.8)
    rnd = random.Random(123)
    for sx in (-1, 1):
        for i in range(6):
            a.add(chunk_rock(0.42, loc=(sx * 1.9 + rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), i * 0.62),
                             scale=(1.3, 1.1, 0.75), seed=140 + i + sx * 10, cuts=6, sink=0.0, sub=2, bev=0.05), "stone_cool", sharp=35)
    for k in range(8):
        t = math.pi * (k + 0.5) / 9
        p = (-math.cos(t) * 1.9, 0, 3.25 + math.sin(t) * 1.4)
        a.add(chunk_rock(0.38, loc=p, scale=(1.1, 1.1, 1.0), seed=160 + k, cuts=6, sink=0.0, sub=2, bev=0.05), "stone_cool", sharp=35)
    for k in range(4):
        a.add(chunk_rock(0.3, loc=(rnd.uniform(0.8, 2.6), rnd.uniform(-1, 1), 0), scale=(1.2, 1, 0.7), seed=170 + k, cuts=5, sink=0.3, sub=2), "stone_cool", sharp=35)
    for k in range(22):
        t = k / 21
        x = -1.9 + 0.35 * math.sin(k * 1.7) + (0.0 if t < 0.6 else (t - 0.6) * 4.0)
        z = 4.4 - t * 3.6 if t < 0.6 else 4.6 + 0.2 * math.sin(k)
        a.add(sphere(0.16, 7, 5, loc=(x, 0.4, z), scale=(1, 0.45, 0.8), rot=(0, rnd.uniform(0, 90), 0)), "leaf_ivy", obj="Leaves", sharp=None)
    a.export("decor")


def hollow_oak():
    """Huge hollow oak stump you can step into (secret_hollow_oak). Opening faces -Z; inner diameter ~2.4 m."""
    a = A("hollow_oak", 124, ao=1.0)
    rnd = random.Random(124)
    nu, nv = 30, 7
    gap = math.radians(34)
    P = []
    for i in range(nu + 1):
        ang = math.pi / 2 + gap + (2 * math.pi - 2 * gap) * i / nu
        top = 3.0 + 0.9 * math.sin(ang * 3 + 1) + 0.5 * math.sin(ang * 7)
        edge = min(i, nu - i) / 3.0
        top *= min(1.0, 0.45 + 0.55 * edge)
        col = []
        for j in range(nv):
            t = j / (nv - 1)
            z = -0.3 + (top + 0.3) * t
            r = 1.75 + 0.55 * (1 - t) ** 3 + 0.12 * math.cos(ang * 9)
            col.append(Vector((math.cos(ang) * r, math.sin(ang) * r, z)))
        P.append(col)
    bm = grid_slab(P, 0.42)
    bm = subsurf(bm, 1)
    wobble(bm, 0.08, 0.9, 124)
    a.add(bm, "bark", sharp=None)
    for k in range(7):
        ang = 2 * math.pi * k / 7 + 0.3
        if abs((math.degrees(ang) % 360) - 90) < 40:
            continue
        d = Vector((math.cos(ang), math.sin(ang), 0))
        a.add(subsurf(tube([d * 1.6 + Vector((0, 0, 1.0)), d * 2.5 + Vector((0, 0, 0.15)), d * 3.3 + Vector((0, 0, -0.3))], [0.5, 0.38, 0.25], sides=8), 1), "bark", sharp=None)
    for k in range(12):
        ang = rnd.uniform(0, 6.28)
        if abs((math.degrees(ang) % 360) - 90) < 35:
            continue
        a.add(blob(0.5, loc=(math.cos(ang) * 1.95, math.sin(ang) * 1.95, rnd.uniform(0.8, 2.6)), scale=(1.1, 1.1, 0.45), sub=2, amp=0.3, seed=k), "bark_moss", sharp=None)
    a.add(cyl(1.6, 1.6, 0.05, 20, loc=(0, 0, 0.02)), "soil")
    for i, (x, y) in enumerate([(0.4, -0.5), (-0.7, 0.1), (0.1, -0.9), (0.8, 0.3)]):
        a.add(tube([(x, y, 0), (x, y, 0.25)], 0.05, sides=6), "mush_stem", sharp=None)
        a.add(sphere(0.15, 10, 6, loc=(x, y, 0.25), scale=(1, 1, 0.6)), "mush_glow", sharp=None)
    a.export("decor")


def picnic_blanket():
    """2 × 1.6 m checked picnic blanket with a basket (sits flat on the ground)."""
    a = A("picnic_blanket", 130, ao=0.0)
    for i in range(8):
        for j in range(6):
            m = "cloth_red" if (i + j) % 2 else "cloth_cream"
            bm = rbox(0.25, 0.27, 0.02, bev=0.005, loc=(-0.875 + i * 0.25, -0.675 + j * 0.27, 0.012 + 0.004 * math.sin(i * 1.3 + j)))
            a.add(bm, m, sharp=None)
    basket(a, Matrix.Translation(Vector((0.55, 0.3, 0.02))), 0.22, 0.2, fill="apple", seed=5)
    a.add(cyl(0.07, 0.07, 0.22, 10, loc=(-0.5, -0.2, 0.02)), "glass")
    a.export("decor")


def sawhorse():
    a = A("sawhorse", 131)
    for k in (-0.6, 0.6):
        for sgn in (-1, 1):
            a.add(rbox(0.08, 0.08, 1.0, bev=0.02, loc=(k, sgn * 0.2, 0.45), rot=(sgn * 18, 0, 0)), "wood")
    a.add(rbox(1.6, 0.12, 0.12, bev=0.03, loc=(0, 0, 0.9)), "wood")
    a.add(cyl(0.22, 0.22, 1.4, 14, loc=(-0.7, 0, 1.12), rot=(0, 90, 0), bev=0.03), "bark")
    a.add(cyl(0.2, 0.2, 0.02, 14, loc=(0.71, 0, 1.12), rot=(0, 90, 0)), "log_end")
    a.export("decor")


def patio():
    a = A("patio_table", 132)
    a.add(cyl(0.6, 0.6, 0.07, 20, loc=(0, 0, 0.78), bev=0.025), "wood_honey")
    a.add(tube([(0, 0, 0.05), (0, 0, 0.4), (0, 0, 0.78)], [0.07, 0.05, 0.06], sides=8), "iron_black", sharp=None)
    for k in range(3):
        ang = k * 2.09
        a.add(tube([(0, 0, 0.15), (math.cos(ang) * 0.35, math.sin(ang) * 0.35, 0.02)], 0.03, sides=5), "iron_black", sharp=None)
    flower_pot_m = Matrix.Translation(Vector((0, 0, 0.85)))
    put(a, cyl(0.08, 0.1, 0.15, 10), "chimney_pot", flower_pot_m.copy())
    put(a, blob(0.1, loc=(0, 0, 0.2), sub=1, amp=0.2), "petal_yellow", flower_pot_m.copy(), sharp=None)
    a.export("decor")
    a = A("stool", 133)
    a.add(cyl(0.22, 0.22, 0.08, 16, loc=(0, 0, 0.5), bev=0.03), "wood_honey")
    for k in range(3):
        ang = k * 2.09
        a.add(tube([(math.cos(ang) * 0.14, math.sin(ang) * 0.14, 0.5), (math.cos(ang) * 0.2, math.sin(ang) * 0.2, 0.0)], 0.03, sides=6), "wood", sharp=None)
    a.export("decor")


def string_lights():
    """6 m string of warm glowing bulbs between two poles at x=±3 (child 'Bulbs')."""
    a = A("string_lights", 134)
    for x in (-3, 3):
        post(a, x, 0, 3.2, r=0.08, mat="wood", seed=x + 20)
    zf = lambda x: 3.0 - 0.55 * (1 - (x / 3) ** 2)
    a.add(tube([Vector((x, 0, zf(x))) for x in [-3 + 6 * k / 20 for k in range(21)]], 0.012, sides=4), "iron_black", sharp=None)
    for i in range(14):
        x = -2.75 + i * 5.5 / 13
        a.add(sphere(0.07, 8, 6, loc=(x, 0, zf(x) - 0.1), scale=(1, 1, 1.25)), "lantern_glow", obj="Bulbs", sharp=None)
    a.export("decor")


ALL = {
    "picnic_blanket": picnic_blanket, "sawhorse": sawhorse, "patio": patio, "string_lights": string_lights,
    "fence": fence, "fence_post": fence_post, "fence_gate": fence_gate, "fence_picket": fence_picket, "hedge": hedge,
    "flowers": lambda: [flower_cluster("flowers_pink", ["petal_pink", "petal_white"], seed=21),
                        flower_cluster("flowers_yellow", ["petal_yellow", "petal_orange"], seed=22),
                        flower_cluster("flowers_blue", ["petal_blue", "petal_purple"], seed=23),
                        flower_cluster("flowers_white", ["petal_white"], seed=24, size=0.08, n=10),
                        flower_cluster("flowers_wild", ["petal_pink", "petal_yellow", "petal_blue", "petal_white", "petal_red"], n=12, seed=25, spread=0.6)],
    "tulips": tulips, "grass_tuft": grass_tuft, "reeds": reeds, "lily_pads": lily_pads, "bushes": bushes, "mushrooms": mushrooms,
    "ivy": ivy, "flower_bed": flower_bed, "planter": planter, "flower_pot": flower_pot, "garden_arch": garden_arch, "props": props,
    "lanterns": lanterns, "bunting": bunting, "bench": bench, "signpost": signpost, "cart": cart, "pumpkins": pumpkins, "hay": hay,
    "log_pile": log_pile, "rocks_small": rocks_small, "stepping_stones": stepping_stones, "trough": well_trough, "picnic": picnic,
    "swing": swing, "mailbox": mailbox, "birdhouse": birdhouse, "waystone": waystone, "hearth_shrine": hearth_shrine,
    "ruin_arch": ruin_arch, "hollow_oak": hollow_oak,
}

if __name__ == "__main__":
    want = [x for x in sys.argv[1:] if x in ALL] or list(ALL)
    for w in want:
        reset()
        ALL[w]()
