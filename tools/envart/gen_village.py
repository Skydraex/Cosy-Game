"""Village dressing for the v0.2 "cozy, lit, decorated" pass (owner refs 23/24 are mood only: every design here is ours):
home_gate (grand Hearth Gate arch), lantern_row (hanging paper lanterns between posts), wall_lantern (bracket lantern for
posts/walls), tassel_garland (cloth tassels on a rope). Origin base centre, front -Z (Blender +Y).
Run: source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_village.py [name...]"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
import buildkit2 as b2
from gen_plaza import A, ring_stones


def paper_lantern(a, p, s=1.0, obj="Lantern", cap="wood_dark", tassel="cloth_red"):
    """Round paper lantern hanging from point p (top), ~0.6*s m tall."""
    p = Vector(p)
    a.add(tube([p, p - Vector((0, 0, 0.14 * s))], 0.012 * s, sides=4), "iron_black", obj=obj, sharp=None)
    c = p - Vector((0, 0, 0.36 * s))
    a.add(sphere(0.2 * s, 12, 8, loc=tuple(c), scale=(1, 1, 1.12)), "lantern_glow", obj=obj, sharp=None, tint=(1, 1, 1))
    for dz in (0.2, -0.2):
        a.add(cyl(0.1 * s, 0.1 * s, 0.05 * s, 10, loc=(c.x, c.y, c.z + dz * s - 0.025 * s)), cap, obj=obj)
    for k in range(4):                                      # wooden ribs
        a.add(torus(0.2 * s, 0.012 * s, 14, 4, loc=tuple(c), rot=(90, 0, 45 * k), scale=(1, 1, 1.12)), cap, obj=obj, sharp=None)
    a.add(cyl(0.035 * s, 0.012 * s, 0.2 * s, 6, loc=(c.x, c.y, c.z - 0.45 * s)), tassel, obj=obj)


def wall_lantern_on(a, M, s=1.0, obj="Lantern"):
    """Iron scroll bracket + hanging lantern. M places the bracket root (local +X = out from the wall/post)."""
    def T(v):
        return M @ Vector(v)
    a.add(tube([T((0, 0, 0)), T((0.3 * s, 0, 0.1 * s)), T((0.62 * s, 0, 0.04 * s))], 0.025 * s, sides=6), "iron_black", sharp=None)
    a.add(tube([T((0, 0, -0.35 * s)), T((0.18 * s, 0, -0.2 * s)), T((0.36 * s, 0, 0.05 * s))], 0.018 * s, sides=5), "iron_black", sharp=None)
    a.add(rbox(0.05 * s, 0.16 * s, 0.55 * s, bev=0.01, loc=tuple(T((0.0, 0, -0.16 * s)))), "iron_black")
    paper_lantern(a, T((0.6 * s, 0, 0.02 * s)), s * 1.15, obj=obj)


def tassels(a, p0, p1, n, sag=0.25, mats=("cloth_red", "cloth_teal", "cloth_cream"), length=0.55, obj="Body"):
    p0, p1 = Vector(p0), Vector(p1)
    pts = [p0.lerp(p1, k / 16) - Vector((0, 0, sag * (1 - (2 * k / 16 - 1) ** 2))) for k in range(17)]
    a.add(tube(pts, 0.03, sides=5), "rope", obj=obj, sharp=None)
    for i in range(n):
        t = (i + 0.5) / n
        c = p0.lerp(p1, t) - Vector((0, 0, sag * (1 - (2 * t - 1) ** 2)))
        L = length * (0.8 + 0.4 * ((i * 7) % 3) / 2)
        a.add(rbox(0.09, 0.03, L, bev=0.01, loc=(c.x, c.y, c.z - L)), mats[i % len(mats)], obj=obj)
        a.add(sphere(0.045, 8, 6, loc=(c.x, c.y, c.z - 0.02)), "gold_paint", obj=obj, sharp=None)


def flame_emblem(a, c, r, y, obj="Body"):
    """Our own emblem: a three-tongued hearth flame inside a rope ring (reads from both sides)."""
    cx, cz = c
    a.add(torus(r, r * 0.12, 32, 8, loc=(cx, y, cz), rot=(90, 0, 0)), "wood_honey", obj=obj, sharp=None)
    a.add(torus(r * 0.86, r * 0.035, 32, 5, loc=(cx, y, cz), rot=(90, 0, 0)), "gold_paint", obj=obj, sharp=None)
    for dx, h, w in ((0.0, 1.15, 0.42), (-0.36, 0.72, 0.3), (0.36, 0.8, 0.3)):
        prof = [(dx * r, -0.55 * r)]
        for k in range(9):
            t = k / 8
            prof.append((dx * r + w * r * math.sin(math.pi * t) * (1 - 0.55 * t), -0.55 * r + h * r * t))
        for k in range(8, 0, -1):
            t = k / 8
            prof.append((dx * r - w * r * math.sin(math.pi * t) * (1 - 0.2 * t) * 0.8, -0.55 * r + h * r * t * 0.96))
        bm = prism(prof, 0.12 * r + 0.05, axis="y")
        xf(bm, loc=(cx, y, cz))
        a.add(bm, "gold_paint" if dx == 0 else "roof_terracotta", obj=obj, sharp=60)


def home_gate():
    """The Hearth Gate: grand timber lych-gate to the home plots. Clear opening 5.0 m wide x 6.4 m high (3.4 player heights),
    9.9 m to the ridge. Fat turned posts on carved stone plinths, doubled beams with rope wrap, small tiled roof, hearth-flame
    emblem, five paper lanterns under the beam, a bracket lantern on each post, tassel garlands, low wing walls.
    Children: Body, Lantern (all glowing lanterns), Emblem."""
    a = A("home_gate", 500, ao=0.6)
    X = 3.15                                                   # post centres
    for sx in (-1, 1):
        x = sx * X
        a.add(cyl(1.0, 0.92, 0.5, 8, loc=(x, 0, 0), bev=0.06), "stone_block")
        ring_like = cyl(0.86, 0.8, 0.55, 12, loc=(x, 0, 0.5), bev=0.05)
        a.add(ring_like, "stone_cream")
        pts = [Vector((x + sx * 0.03 * math.sin(k * 0.9), 0, 1.0 + 5.9 * k / 8)) for k in range(9)]
        rad = [0.62, 0.6, 0.56, 0.55, 0.54, 0.54, 0.55, 0.57, 0.6]
        a.add(subsurf(tube(pts, rad, sides=14, uv=True), 1), "wood_honey")
        for z, r in ((1.15, 0.66), (2.0, 0.6), (6.2, 0.62)):
            a.add(torus(r, 0.06, 24, 6, loc=(x, 0, z)), "wood_dark", sharp=None)
        a.add(torus(0.6, 0.045, 24, 6, loc=(x, 0, 1.6)), "rope", sharp=None)
        a.add(torus(0.6, 0.045, 24, 6, loc=(x, 0, 1.7)), "rope", sharp=None)
        a.add(cyl(0.78, 0.66, 0.3, 14, loc=(x, 0, 6.85), bev=0.04), "wood_dark")     # capital
        # bracket lanterns facing out front and back
        for sy in (-1, 1):
            M = Matrix.Translation(Vector((x, sy * 0.56, 3.3))) @ Matrix.Rotation(math.radians(90 * sy), 4, "Z")
            wall_lantern_on(a, M, 1.35)
        # knee braces
        a.add(tube([(x - sx * 0.5, 0, 5.6), (x - sx * 0.95, 0, 6.5), (x - sx * 1.7, 0, 7.0)], [0.16, 0.14, 0.12], sides=8), "wood_dark", sharp=None)
        # low wing wall with coping, stepping down
        for k, (wx, h) in enumerate(((1.7, 1.3), (3.2, 0.95))):
            a.add(rbox(1.5, 0.6, h, bev=0.08, loc=(x + sx * wx, 0, h / 2)), "fieldstone")
            a.add(rbox(1.62, 0.74, 0.14, bev=0.05, loc=(x + sx * wx, 0, h + 0.05)), "stone_cream")
        a.add(sphere(0.3, 14, 10, loc=(x + sx * 3.95, 0, 1.25), scale=(1, 1, 1.1)), "stone_cream", sharp=None)
    # beams
    a.add(rbox(8.6, 0.5, 0.5, bev=0.08, loc=(0, 0, 7.4)), "wood_dark")
    a.add(rbox(7.6, 0.42, 0.36, bev=0.07, loc=(0, 0, 6.55)), "wood_honey")
    for x in (-2.2, -1.1, 0, 1.1, 2.2):
        a.add(rbox(0.2, 0.3, 0.52, bev=0.04, loc=(x, 0, 6.98)), "wood_dark")
    for sx in (-1, 1):
        a.add(rbox(0.5, 0.56, 0.56, bev=0.1, loc=(sx * 4.45, 0, 7.4)), "wood_honey")       # carved beam ends
        for k in range(3):
            a.add(torus(0.3, 0.04, 16, 5, loc=(sx * (1.6 + 0.12 * k), 0, 6.55), rot=(0, 90, 0), scale=(1, 0.8, 1)), "rope", sharp=None)
    # little tiled roof
    b2.tile_roof(a, 9.2, 2.2, 7.68, 2.2, "roof_teal", overhang=0.45, seed=501, axis="x", ridge_mat="wood_dark")
    for sx in (-1, 1):
        a.add(prism([(-1.1, 0), (1.1, 0), (0, 2.1)], 0.16, axis="x"), "plaster")
        xf(a.parts["Body"][-1][0], loc=(sx * 4.3, 0, 7.68))
    # emblem under the gable, both faces
    for sy in (-1, 1):
        flame_emblem(a, (0, 7.42), 0.62, sy * 0.36, obj="Emblem")
    # lanterns under the lower beam + tassel garlands front and back
    for i, x in enumerate((-2.0, -1.0, 0.0, 1.0, 2.0)):
        paper_lantern(a, (x, 0, 6.38 - (0.0 if i % 2 else 0.25)), 1.5, tassel="cloth_red" if i % 2 else "cloth_teal")
    for sy in (-1, 1):
        tassels(a, (-2.55, sy * 0.24, 6.4), (2.55, sy * 0.24, 6.4), 12, sag=0.18, length=0.5)
    # threshold flagstones
    a.add(rbox(6.0, 2.4, 0.12, bev=0.04, loc=(0, 0, -0.04)), "stone_path")
    a.export("buildings")


def lantern_row():
    """8 m row of seven paper lanterns on a sagging rope between two carved posts (posts at x = +-4, 4.4 m tall; lowest
    lantern clears 2.6 m). Children Body, Lantern. Tiles along X; drop the posts by hiding nothing: use `lantern_swag` instead
    to span between buildings."""
    for name, posts in (("lantern_row", True), ("lantern_swag", False)):
        a = A(name, 510, ao=0.4)
        zf = lambda x: 4.2 - 0.55 * (1 - (x / 4) ** 2)
        if posts:
            for x in (-4, 4):
                a.add(cyl(0.3, 0.26, 0.4, 8, loc=(x, 0, 0), bev=0.04), "stone_block")
                a.add(tube([(x, 0, 0.35), (x, 0, 2.4), (x, 0, 4.4)], [0.13, 0.11, 0.09], sides=8, uv=True), "wood_dark")
                a.add(sphere(0.14, 10, 8, loc=(x, 0, 4.48)), "wood_honey", sharp=None)
                a.add(torus(0.12, 0.03, 12, 5, loc=(x, 0, 1.2)), "wood_honey", sharp=None)
        a.add(tube([Vector((x, 0, zf(x))) for x in [-4 + 8 * k / 24 for k in range(25)]], 0.02, sides=5), "rope", sharp=None)
        for i in range(7):
            x = -3.3 + i * 6.6 / 6
            paper_lantern(a, (x, 0, zf(x)), 1.25 if i % 2 == 0 else 1.0, tassel=("cloth_red", "cloth_teal", "cloth_cream")[i % 3])
        a.export("decor")


def wall_lantern():
    """Bracket lantern for walls and posts: root at the origin (y = 2.6 m suggested), arm points to -Z (front). Child Lantern."""
    a = A("wall_lantern", 520, ao=0.0)
    wall_lantern_on(a, Matrix.Rotation(math.radians(90), 4, "Z"), 1.3)
    a.export("decor")


def tassel_garland():
    """4 m rope garland with cloth tassels (hang under eaves, beams, stall fronts). Ends at x = +-2, y = 0 at the rope ends."""
    a = A("tassel_garland", 530, ao=0.0)
    tassels(a, (-2, 0, 0), (2, 0, 0), 11, sag=0.3)
    a.export("decor")


ALL = {"home_gate": home_gate, "lantern_row": lantern_row, "wall_lantern": wall_lantern, "tassel_garland": tassel_garland}

if __name__ == "__main__":
    want = [x for x in sys.argv[1:] if x in ALL] or list(ALL)
    for w in want:
        reset()
        ALL[w]()
