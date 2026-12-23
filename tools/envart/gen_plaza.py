"""Plaza dressing (refs 16-19 mood): tiered fountain, topiary, iron globe lamp posts, stone-bordered raised flower
beds, wrought-iron railing, stone urn planter, bollard post. Origin at base centre, front -Z.
Run: source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_plaza.py [name...]"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
from buildkit import put, bush
from gen_trees import leaf_card, ATLAS_CELL
from buildkit2 import planting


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
    # falling water: separate thin streams from the bowl lips (not a closed drum), animated by the water shader
    for r_top, z_top, z_bot, n in ((0.72, 2.74, 1.7, 6), (1.28, 1.74, 0.45, 9)):
        for s_ in range(n):
            a0 = 2 * math.pi * (s_ + 0.5 * (n % 2)) / n
            half = 0.11 / r_top
            P = []
            for i in range(4):
                ang = a0 - half + 2 * half * i / 3
                col = []
                for j in range(6):
                    t = j / 5
                    rr = r_top + 0.05 + 0.22 * t ** 0.6
                    col.append(Vector((math.cos(ang) * rr, math.sin(ang) * rr, z_top - (z_top - z_bot) * t * t)))
                P.append(col)
            a.add(grid_slab(P, 0.012), "water_fall", sharp=None)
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


def _bowl(a, r, z, th=0.12, seg=36):
    b = sphere(r, seg, 12, loc=(0, 0, z), scale=(1, 1, 0.42))
    bmesh.ops.delete(b, geom=[v for v in b.verts if v.co.z > z - 0.01], context="VERTS")
    bmesh.ops.solidify(b, geom=b.faces[:], thickness=th)
    a.add(b, "stone_cream", sharp=None)
    a.add(torus(r, 0.085, seg, 8, loc=(0, 0, z - 0.01)), "stone_cream", sharp=None)     # carved stone lip (AD r38: no gold rings)


def _streams(a, r_top, z_top, z_bot, n, width=0.24, reach=0.3, obj="Water", phase=0.0):
    for s_ in range(n):
        a0 = 2 * math.pi * (s_ + phase) / n
        half = width / 2 / r_top
        P = []
        for i in range(4):
            ang = a0 - half + 2 * half * i / 3
            col = []
            for j in range(7):
                t = j / 6
                rr = r_top + 0.05 + reach * t ** 0.6
                col.append(Vector((math.cos(ang) * rr, math.sin(ang) * rr, z_top - (z_top - z_bot) * t * t)))
            P.append(col)
        a.add(grid_slab(P, 0.012), "water_fall", obj=obj, sharp=None)
        # foam where the stream lands
        rr = r_top + 0.05 + reach
        a.add(sphere(0.16, 8, 5, loc=(math.cos(a0) * rr, math.sin(a0) * rr, z_bot + 0.01), scale=(1.3, 1.3, 0.22)), "foam_white",
              obj=obj, sharp=None)


def fountain_grand():
    """Hero plaza centrepiece (owner P15): three tiers, 6.3 m tall, basin 9.6 m across with a sit-height coping, flowing
    streams, foam, arc jets, lilies. Children: Body (stone), Water (everything wet: hide it for the dry state), Flowers."""
    a = A("fountain_grand", 400, ao=0.5)
    R = 4.0
    a.add(cyl(R + 1.1, R + 1.25, 0.14, 56, loc=(0, 0, -0.07)), "stone_path")           # paving apron
    a.add(cyl(R + 0.2, R + 0.28, 0.2, 56, loc=(0, 0, 0.0), bev=0.04), "stone_block")   # step
    a.add(cyl(R - 0.02, R - 0.02, 0.5, 56, loc=(0, 0, 0.0)), "fieldstone")             # basin wall
    ring_stones(a, R, 0.46, 34, 0.5, mat="stone_cream", seed=5, h=0.16, depth=0.62)    # wide sit-height coping (0.62 m)
    a.add(cyl(R - 0.3, R - 0.3, 0.04, 56, loc=(0, 0, 0.1)), "stone_dark")              # basin floor (seen through water)
    a.add(cyl(R - 0.32, R - 0.32, 0.02, 56, loc=(0, 0, 0.44)), "water", obj="Water")
    # carved pedestal
    a.add(cyl(0.95, 0.75, 0.5, 12, loc=(0, 0, 0.1), bev=0.06), "stone_cream")
    a.add(cyl(0.62, 0.5, 1.3, 20, loc=(0, 0, 0.6), bev=0.05), "stone_cream")
    for z, r in ((0.62, 0.72), (1.2, 0.6), (1.85, 0.6)):
        a.add(torus(r, 0.08, 28, 8, loc=(0, 0, z)), "stone_cream", sharp=None)
    # tier 1
    _bowl(a, 2.05, 2.25, th=0.14, seg=44)
    a.add(cyl(1.95, 1.95, 0.02, 44, loc=(0, 0, 2.17)), "water", obj="Water")
    a.add(cyl(0.4, 0.3, 1.15, 16, loc=(0, 0, 2.2), bev=0.04), "stone_cream")
    a.add(torus(0.42, 0.06, 20, 8, loc=(0, 0, 2.75)), "stone_cream", sharp=None)
    # tier 2
    _bowl(a, 1.25, 3.55, th=0.12, seg=36)
    a.add(cyl(1.17, 1.17, 0.02, 36, loc=(0, 0, 3.48)), "water", obj="Water")
    a.add(cyl(0.26, 0.2, 0.95, 14, loc=(0, 0, 3.5), bev=0.03), "stone_cream")
    # tier 3
    _bowl(a, 0.7, 4.6, th=0.1, seg=28)
    a.add(cyl(0.64, 0.64, 0.02, 28, loc=(0, 0, 4.54)), "water", obj="Water")
    # finial: gold bud on a stem with four leaves
    a.add(cyl(0.1, 0.07, 0.5, 10, loc=(0, 0, 4.55)), "gold_paint")
    a.add(sphere(0.22, 16, 12, loc=(0, 0, 5.2), scale=(1, 1, 1.25)), "gold_paint", sharp=None)
    # water: streams from every lip, a soft top jet, arc jets from the basin rim, foam rings
    _streams(a, 0.74, 4.6, 3.5, 6, width=0.2, reach=0.26)
    _streams(a, 1.3, 3.55, 2.2, 9, width=0.26, reach=0.34, phase=0.5)
    _streams(a, 2.1, 2.25, 0.46, 12, width=0.34, reach=0.5)
    jet = [Vector((0, 0, 5.45)), Vector((0, 0, 5.95)), Vector((0, 0, 6.3))]
    a.add(tube(jet, [0.07, 0.05, 0.02], sides=10), "water_fall", obj="Water", sharp=None)
    a.add(sphere(0.13, 10, 8, loc=(0, 0, 6.28), scale=(1.3, 1.3, 0.6)), "foam_white", obj="Water", sharp=None)
    for k in range(8):                                   # arc jets from little brass spouts on the coping
        ang = 2 * math.pi * (k + 0.5) / 8
        d = Vector((math.cos(ang), math.sin(ang), 0))
        a.add(cyl(0.07, 0.05, 0.22, 8, loc=tuple(d * (R - 0.36) + Vector((0, 0, 0.6)))), "gold_paint")
        pts = []
        for j in range(9):
            t = j / 8
            pts.append(d * ((R - 0.36) - 1.5 * t) + Vector((0, 0, 0.8 + 1.5 * t - 1.85 * t * t)))
        a.add(tube(pts, [0.035] * 8 + [0.02], sides=6), "water_fall", obj="Water", sharp=None)
        a.add(sphere(0.15, 8, 5, loc=tuple(pts[-1]), scale=(1.3, 1.3, 0.2)), "foam_white", obj="Water", sharp=None)
    for r, z in ((0.67, 4.56), (1.2, 3.5), (2.0, 2.19), (2.62, 0.455), (2.8, 0.455), (R - 0.4, 0.455)):
        a.add(torus(r, 0.03, 48, 5, loc=(0, 0, z)), "foam_white", obj="Water", sharp=None)
    # lilies
    rnd = random.Random(7)
    for i in range(11):
        ang = rnd.uniform(0, 6.28)
        rr = rnd.uniform(3.1, 3.75)
        p = (math.cos(ang) * rr, math.sin(ang) * rr)
        a.add(cyl(0.26, 0.26, 0.02, 14, loc=(p[0], p[1], 0.47)), "leaf_ivy", obj="Flowers")
        if i % 2 == 0:
            pb, c, _ = flower((p[0], p[1], 0.52), size=0.14, petals=7)
            a.add(pb, "petal_pink" if i % 4 == 0 else "petal_white", obj="Flowers", sharp=None)
            a.add(c, "flower_center", obj="Flowers", sharp=None)
    a.export("decor")


def mirror_standing():
    """Full-length standing mirror (tailor, bedrooms): carved honey-wood frame with an arched top, 1.0 x 2.15 m, glass on -Z.
    Material `mirror` -> Lookdev mirror shader."""
    a = A("mirror_standing", 420, ao=0.3)
    for sx in (-1, 1):
        a.add(rbox(0.1, 0.1, 1.95, bev=0.03, loc=(sx * 0.45, 0, 1.1)), "wood_honey")
        a.add(rbox(0.12, 0.7, 0.09, bev=0.03, loc=(sx * 0.45, 0, 0.05)), "wood_dark")
        a.add(sphere(0.07, 10, 8, loc=(sx * 0.45, 0, 2.1)), "gold_paint", sharp=None)
    a.add(rbox(0.9, 0.1, 0.1, bev=0.03, loc=(0, 0, 0.2)), "wood_honey")
    a.add(rbox(1.0, 0.11, 0.14, bev=0.04, loc=(0, 0, 2.03)), "wood_honey")
    a.add(sphere(0.2, 14, 8, loc=(0, 0, 2.1), scale=(1.6, 0.25, 0.7)), "wood_honey", sharp=None)     # carved crest
    a.add(rbox(0.82, 0.05, 1.72, bev=0.015, loc=(0, -0.02, 1.14)), "wood_dark")                        # backing
    a.add(rbox(0.76, 0.02, 1.66, bev=0.0, loc=(0, 0.012, 1.14)), "mirror", sharp=60, tint=(1, 1, 1))  # glass faces +Y in Blender = -Z (front) in Godot
    a.export("decor")


def station_sign():
    """Carved station sign (owner P18: no floating text): turned post, iron bracket, hanging painted board with a
    rope-edged frame and a cream icon roundel on both faces. Icon centre at (0.62, 2.05) m, faces +-Z, roundel 0.56 m:
    put the station icon quad at z = +-0.062. Child `Icon` = the two cream roundels (hide or recolour)."""
    a = A("station_sign", 430, ao=0.3)
    a.add(cyl(0.2, 0.16, 0.22, 12, loc=(0, 0, 0), bev=0.03), "stone_block")
    a.add(cyl(0.085, 0.07, 2.75, 10, loc=(0, 0, 0.15)), "wood_dark")
    a.add(sphere(0.12, 12, 10, loc=(0, 0, 2.95), scale=(1, 1, 1.25)), "wood_honey", sharp=None)
    a.add(torus(0.1, 0.03, 12, 6, loc=(0, 0, 0.6)), "wood_honey", sharp=None)
    # iron bracket with a curl
    a.add(tube([(0, 0, 2.62), (0.6, 0, 2.66), (1.12, 0, 2.6)], 0.025, sides=6), "iron_black", sharp=None)
    a.add(tube([(0, 0, 2.2), (0.3, 0, 2.38), (0.55, 0, 2.62)], 0.02, sides=6), "iron_black", sharp=None)
    a.add(torus(0.07, 0.018, 12, 5, loc=(1.16, 0, 2.56), rot=(90, 0, 0)), "iron_black", sharp=None)
    for x in (0.34, 0.9):
        a.add(tube([(x, 0, 2.62), (x, 0, 2.47)], 0.012, sides=5), "iron_black", sharp=None)
    # board: shield-ish plank with frame
    a.add(rbox(0.84, 0.07, 0.86, bev=0.03, loc=(0.62, 0, 2.05)), "wood_honey")
    for z in (1.64, 2.46):
        a.add(rbox(0.9, 0.1, 0.07, bev=0.025, loc=(0.62, 0, z)), "wood_dark")
    for x in (0.2, 1.04):
        a.add(rbox(0.07, 0.1, 0.86, bev=0.025, loc=(x, 0, 2.05)), "wood_dark")
    for sy in (-1, 1):
        a.add(torus(0.3, 0.022, 28, 6, loc=(0.62, sy * 0.045, 2.05), rot=(90, 0, 0)), "gold_paint", sharp=None)
        a.add(cyl(0.28, 0.28, 0.012, 28, loc=(0.62, sy * 0.036 + (0.006 if sy < 0 else -0.006), 2.05), rot=(90 * sy, 0, 0)), "paint_white",
              obj="Icon", tint=(1, 1, 1))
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
            cone = cyl(0.55, 0.06, 1.8, 24, loc=(0, 0, 0.66))   # QA: subsurf lifts the rim ~6 cm, so sink it into the soil
            cone = subsurf(cone, 2)
            wobble(cone, 0.04, 2.0, seed)
            a.add(cone, "leafcore", obj="Hedge", sharp=None, tint=(1, 1, 1))
            add_cards_on(a, cone, (0, 0, 1.6), "leaf_elder", 330, 0.32, seed)
        for c, r in shapes:
            b = blob(r, loc=c, sub=3, amp=0.06, seed=seed)
            a.add(b, "leafcore", obj="Hedge", sharp=None, tint=(1, 1, 1))
            add_cards_on(a, b, c, "leaf_elder", int(800 * r * r), 0.34, seed + int(r * 100))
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
        # leaf-card planting with one-colour flower clusters spilling over the coping
        for row_y in (-0.22, 0.22):
            planting(a, Matrix.Translation(Vector((0, row_y, H - 0.02))), W - 0.4, 0.0, 0.0, seed=seed + int(row_y * 10), petals=tuple(petals), depth=0.4)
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
    for ang in (0, 90, 180, 270):
        planting(a, Matrix.Translation(Vector((0, 0, 0.86))) @ Matrix.Rotation(math.radians(ang), 4, "Z") @ Matrix.Translation(Vector((0, -0.18, 0))),
                 0.6, 0.0, 0.0, seed=350 + ang, petals=("petal_purple", "petal_white"), depth=0.3)
    a.export("decor")


def bollard():
    a = A("stone_bollard", 360, ao=0.3)
    a.add(rbox(0.36, 0.36, 0.75, bev=0.05, loc=(0, 0, 0.375)), "stone_block")
    a.add(rbox(0.44, 0.44, 0.1, bev=0.03, loc=(0, 0, 0.8)), "stone_block")
    a.add(sphere(0.17, 14, 10, loc=(0, 0, 1.03)), "stone_block", sharp=None)
    a.add(blob(0.12, loc=(0.1, 0.05, 1.12), scale=(1.3, 1.2, 0.4), sub=2, amp=0.3), "moss", sharp=None)
    a.export("decor")


ALL = {"fountain": fountain, "fountain_grand": fountain_grand, "mirror": mirror_standing, "station_sign": station_sign, "topiary": topiary, "globe_lamp": globe_lamp, "raised_bed": raised_bed,
       "iron_railing": iron_railing, "urn_planter": urn_planter, "bollard": bollard}

if __name__ == "__main__":
    want = [x for x in sys.argv[1:] if x in ALL] or list(ALL)
    for w in want:
        reset()
        ALL[w]()
