"""Village interior fixtures -> assets/custom/interiors/*.glb   (Blender bpy, headless)
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/interiors/build_fixtures.py [name ...]

Same conventions as tools/housing/build_decor.py: Godot space, metres, origin on the floor at the base centre, front faces -Z
(the side a customer / user stands on). Wall pieces: wall at z = 0, piece sticks out toward -Z. Kit materials (hs_*) so Godot
binds the texture library through HouseKit. Glowing parts are child meshes with hs_fire ("Coals", "Fire", "Bulb", "Flame").
Scale reference: the player is 1.86 m. Counters 1.0 m, bar 1.12 m, tables 0.76 m, seats 0.46 m.
"""
import sys, os, math, random
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "housing"))
import hkit
from hkit import *  # noqa

hkit.OUT = os.path.join(hkit.ROOT, "assets", "custom", "interiors")
R = random.Random
TAU = 2 * math.pi


def rgb(h):
    return Col(lin(h) + [0.0])


WOOD, PINE, DARK = "hs_wood", "hs_pine", "hs_timber"
IRON, BRASS, COPPER, STONE, CLOTH, ROPE, FIRE, PAINT = "hs_metal", "hs_brass", "hs_copper", "hs_stone", "hs_cloth", "hs_rope", "hs_fire", "hs_main"
# interior-only surface variants, bound by VillageInteriors (src/interiors): warm sooty hearth stone, flagstones, dark leather
HEARTH, FLAG, LEATHER = "iv_hearth", "iv_flag", "iv_leather"
W = lambda: C("timber_light")   # noqa: E731


# ------------------------------------------------------------------ shared bits
def ring(y, r, n=24):
    return [(math.cos(TAU * k / n) * r, y, math.sin(TAU * k / n) * r) for k in range(n + 1)]


def leg(p, x, z, y0, y1, r=0.05, mat=PINE):
    prof = [(0.0, 0.85), (0.1, 1.0), (0.18, 1.2), (0.28, 0.85), (0.6, 0.8), (0.8, 1.05), (0.9, 0.85), (1.0, 1.0)]
    p.add(tube([(x, y0 + (y1 - y0) * t, z) for t, _ in prof], [r * k for _, k in prof], 10, True, up=(1, 0, 0)), W(), mat=mat, jitter=0.04)


def planks(p, x0, x1, y, z0, z1, n=4, th=0.06, mat=PINE, along="x"):
    """A top made of n boards with small gaps (reads as joinery, not one slab)."""
    if along == "x":
        d = (z1 - z0) / n
        for i in range(n):
            p.add(span_box(x0, x1, y - th, y, z0 + i * d + 0.004, z0 + (i + 1) * d - 0.004, 0.012, 1), W(), mat=mat, uv="long", jitter=0.07)
    else:
        d = (x1 - x0) / n
        for i in range(n):
            p.add(span_box(x0 + i * d + 0.004, x0 + (i + 1) * d - 0.004, y - th, y, z0, z1, 0.012, 1), W(), mat=mat, uv="long", jitter=0.07)


def barrel(p, x, y, z, r=0.3, h=0.8, lying=False, mat=WOOD):
    prof = [(0.0, 0.86), (0.25, 0.98), (0.5, 1.02), (0.75, 0.98), (1.0, 0.86)]
    if lying:
        path = [(x, y + r, z - h / 2 + h * t) for t, _ in prof]
        up = (0, 1, 0)
    else:
        path = [(x, y + h * t, z) for t, _ in prof]
        up = (1, 0, 0)
    p.add(tube(path, [r * k for _, k in prof], 16, True, up=up), W(), mat=mat, jitter=0.05)
    for t in (0.14, 0.86):
        k = 0.93
        if lying:
            pts = [(x + math.cos(a) * r * k, y + r + math.sin(a) * r * k, z - h / 2 + h * t) for a in [TAU * i / 16 for i in range(17)]]
        else:
            pts = [(x + math.cos(a) * r * k, y + h * t, z + math.sin(a) * r * k) for a in [TAU * i / 16 for i in range(17)]]
        p.add(tube(pts, 0.016, 5, False, flat=0.5), C("iron"), mat=IRON, jitter=0.0)


def crate(p, x, y, z, s=0.5, rot=0.0, fill=None, seed=0):
    rnd = R(seed)
    p.add(rbox((s, s * 0.7, s), (x, y + s * 0.35, z), 0.015, 1, rot=(0, rot, 0)), W(), mat=WOOD, uv="long", jitter=0.06)
    for dy in (0.12, 0.58):
        p.add(rbox((s + 0.03, s * 0.09, s + 0.03), (x, y + s * dy, z), 0.008, 1, rot=(0, rot, 0)), W(), mat=PINE, uv="long", jitter=0.05)
    if fill:
        for k in range(7):
            p.add(blob((x + rnd.uniform(-s, s) * 0.32, y + s * 0.72, z + rnd.uniform(-s, s) * 0.32), (s * 0.13, s * 0.11, s * 0.13), 1), rgb(fill), mat=PAINT, jitter=0.12)


def sack(p, x, y, z, s=0.3, col="#d8c39a", seed=0):
    p.add(blob((x, y + s * 0.85, z), (s, s * 0.95, s * 0.85), 2, 0.05, seed), rgb(col), mat=CLOTH, jitter=0.03)
    p.add(blob((x, y + s * 1.8, z), (s * 0.32, s * 0.2, s * 0.3), 1), rgb(col), mat=CLOTH, jitter=0.03)
    p.add(tube(ring(y + s * 1.62, s * 0.3, 10)[:-1] + [ring(y + s * 1.62, s * 0.3, 10)[0]], 0.012, 5, False), C("rope"), mat=ROPE, jitter=0.0)
    for v in p.bm.verts[-1:]:
        pass


def bottle(p, x, y, z, col, h=0.26, r=0.04):
    p.add(tube([(x, y, z), (x, y + h * 0.55, z), (x, y + h * 0.7, z), (x, y + h, z)], [r, r, r * 0.4, r * 0.38], 8, True, up=(1, 0, 0)), rgb(col), mat=PAINT, jitter=0.05)
    p.add(cyl((x, y + h, z), (x, y + h + 0.025, z), r * 0.42, segs=6), rgb("#c9a46a"), mat=PAINT, jitter=0.0)


def mug(p, x, y, z, col="#b98a5a", r=0.045, h=0.11):
    p.add(cyl((x, y, z), (x, y + h, z), r * 0.92, r, 10), rgb(col), mat=WOOD, jitter=0.05)
    p.add(tube([(x + r, y + h * 0.8, z), (x + r * 1.7, y + h * 0.7, z), (x + r * 1.7, y + h * 0.3, z), (x + r, y + h * 0.2, z)], 0.009, 5, True), rgb(col), mat=WOOD, jitter=0.0)
    p.add(cyl((x, y + h - 0.004, z), (x, y + h + 0.012, z), r * 0.86, segs=10), rgb("#fbf3df"), mat=PAINT, jitter=0.0)


def jar(p, x, y, z, col, r=0.06, h=0.16):
    p.add(tube([(x, y, z), (x, y + h * 0.75, z), (x, y + h, z)], [r, r, r * 0.8], 10, True, up=(1, 0, 0)), rgb(col), mat=PAINT, jitter=0.05)
    p.add(cyl((x, y + h, z), (x, y + h + 0.02, z), r * 0.85, segs=10), rgb("#e7d7b6"), mat=CLOTH, jitter=0.0)


def plate(p, x, y, z, food=None):
    p.add(cyl((x, y, z), (x, y + 0.015, z), 0.1, 0.13, 14), rgb("#f4ead6"), mat=PAINT, jitter=0.0)
    if food:
        p.add(blob((x, y + 0.04, z), (0.07, 0.035, 0.07), 1), rgb(food), mat=PAINT, jitter=0.05)


def candle(p, x, y, z, h=0.12):
    p.add(cyl((x, y, z), (x, y + 0.015, z), 0.045, 0.04, 10), C("brass"), mat=BRASS, jitter=0.0)
    p.add(cyl((x, y + 0.015, z), (x, y + h, z), 0.018, segs=8), rgb("#f7efdc"), mat=PAINT, jitter=0.0)
    return (x, y + h + 0.03, z)


def flames(p, pts, name="Flame", s=1.0):
    c = p.child(name)
    for (x, y, z) in pts:
        c.add(blob((x, y, z), (0.014 * s, 0.032 * s, 0.014 * s), 1), C("glow"), mat=FIRE, jitter=0.0)


def shelf_unit(p, w, h, d, levels, back=True, mat=WOOD, z_back=0.0):
    """Open shelving against a wall at z = z_back, sticking out toward -Z. Returns the shelf top heights."""
    z0, z1 = z_back - d, z_back
    for x in (-w / 2, w / 2):
        p.add(span_box(x - 0.03, x + 0.03, 0.0, h, z0, z1, 0.012, 1), W(), mat=mat, uv="long", jitter=0.05)
    if back:
        p.add(span_box(-w / 2, w / 2, 0.05, h, z1 - 0.025, z1, 0.006, 1), W(), mat=DARK, jitter=0.03)
    ys = []
    for i in range(levels + 1):
        y = 0.08 + (h - 0.12) * i / levels
        p.add(span_box(-w / 2, w / 2, y - 0.02, y + 0.02, z0 - 0.01, z1, 0.01, 1), W(), mat=mat, uv="long", jitter=0.06)
        ys.append(y + 0.02)
    p.add(span_box(-w / 2 - 0.04, w / 2 + 0.04, h, h + 0.06, z0 - 0.04, z1, 0.02, 1), W(), mat=mat, uv="long", jitter=0.04)
    return ys[:-1]


# ================================================================== SMITHY
def build_forge():
    """Central forge: square fieldstone hearth (1.7 m), bed of glowing coals, iron fire tools, and a copper-banded hood
    on four iron posts that narrows into a flue reaching the ceiling (3.35 m)."""
    p = Piece("forge")
    s = 0.85
    rnd = R(3)
    # stone plinth built from chunky blocks, two courses + a coping
    for course, (y0, y1, inset) in enumerate(((0.0, 0.42, 0.0), (0.42, 0.8, 0.03))):
        n = 4
        for side in range(4):
            for k in range(n):
                a = -s + inset + (2 * (s - inset)) * (k + (0.5 if course else 0.0)) / n
                b = a + 2 * (s - inset) / n - 0.02
                a, b = max(a, -s + inset), min(b, s - inset)
                d = 0.34
                cx = (a + b) / 2
                box = rbox((b - a, y1 - y0 - 0.015, d), (cx, (y0 + y1) / 2, -(s - inset) + d / 2), 0.035, 2)
                tx(box, rot=(0, 90 * side, 0))
                p.add(box, rgb(rnd.choice(["#e9dccb", "#d9c8b2", "#f1e6d6", "#cdbfb0"])), mat=HEARTH, jitter=0.07, ao=(0.0, 0.5, 0.8))
    p.add(span_box(-s + 0.2, s - 0.2, 0.05, 0.74, -s + 0.2, s - 0.2, 0.0), rgb("#b8a998"), mat=HEARTH, jitter=0.0)
    for sx in (-1, 1):   # corner stones tie the courses together
        for sz in (-1, 1):
            for (y0, y1) in ((0.0, 0.3), (0.3, 0.56), (0.56, 0.8)):
                p.add(rbox((0.4, y1 - y0 - 0.012, 0.4), (sx * (s - 0.19), (y0 + y1) / 2, sz * (s - 0.19)), 0.04, 2), rgb(rnd.choice(["#e9dccb", "#d9c8b2", "#f1e6d6"])), mat=HEARTH, jitter=0.07)
    for side in range(4):   # coping slabs with a lip
        box = rbox((2 * s + 0.1, 0.09, 0.4), (0, 0.845, -s + 0.15), 0.03, 2)
        tx(box, rot=(0, 90 * side, 0))
        # coping: sooty toward the fire (inner edge)
        p.add(box, rgb("#d9cbb8"), mat=HEARTH, jitter=0.04, vary=lambda co: 0.45 + 0.55 * min(1.0, max(0.0, (max(abs(co.x), abs(co.z)) - 0.55) / 0.3)))
    # fire bowl: dark iron pan, charcoal lumps, glowing coals + flame tongues (child meshes so Godot can pulse them)
    p.add(cyl((0, 0.8, 0), (0, 0.9, 0), 0.5, 0.58, 20), C("iron"), mat=IRON, jitter=0.0)
    for k in range(26):
        a, r = rnd.uniform(0, TAU), rnd.uniform(0.05, 0.46)
        p.add(blob((math.cos(a) * r, 0.92, math.sin(a) * r), (0.07, 0.05, 0.07), 1, 0.2, k), rgb("#2c2630"), mat=PAINT, jitter=0.2)
    coals = p.child("Coals")
    for k in range(30):
        a, r = rnd.uniform(0, TAU), rnd.uniform(0.0, 0.36)
        g = Col([1.0, rnd.uniform(0.25, 0.9), 0.1, 0.0])
        coals.add(blob((math.cos(a) * r, 0.955, math.sin(a) * r), (0.06, 0.045, 0.06), 1, 0.2, 100 + k), g, mat=FIRE, jitter=0.0)
    fire = p.child("Fire")     # glowing heart of the fire: a low mound, the flames themselves are particles in Godot
    fire.add(blob((0, 0.97, 0), (0.2, 0.07, 0.2), 2, 0.15, 7), Col([1.0, 0.8, 0.3, 0.0]), mat=FIRE, jitter=0.0)
    # hood: four iron posts, a flared copper skirt, riveted iron bands, round flue to the ceiling
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.add(cyl((sx * 0.78, 0.89, sz * 0.78), (sx * 0.78, 2.05, sz * 0.78), 0.03, segs=8), C("iron"), mat=IRON, jitter=0.0)
    prof = [(2.0, 0.98), (2.12, 0.96), (2.55, 0.5), (2.8, 0.3), (3.3, 0.27), (4.3, 0.27)]   # the flue carries on through the ceiling
    for i in range(len(prof) - 1):
        (y0, r0), (y1, r1) = prof[i], prof[i + 1]
        seg = bmesh.new()
        bmesh.ops.create_cone(seg, cap_ends=False, segments=4 if i < 2 else 12, radius1=r0 * 1.2 if i < 2 else r0, radius2=r1 * (1.2 if i < 1 else 1.0), depth=y1 - y0)
        tx(seg, rot=(-90, 0, 0))
        tx(seg, rot=(0, 45 if i < 2 else 0, 0), loc=(0, (y0 + y1) / 2, 0))
        p.add(seg, rgb("#c87a4a"), mat=COPPER, jitter=0.03, sharp=30)
        inner = seg_copy = None
    for y, r, n in ((2.02, 1.19, 4), (2.14, 1.16, 4)):
        pts = [(math.cos(TAU * k / n + math.pi / 4) * r, y, math.sin(TAU * k / n + math.pi / 4) * r) for k in range(n + 1)]
        p.add(tube(pts, 0.03, 6, False, flat=0.6), C("iron"), mat=IRON, jitter=0.0)
    for y, r in ((2.82, 0.31), (3.3, 0.285)):
        p.add(tube(ring(y, r, 16), 0.022, 6, False), C("iron"), mat=IRON, jitter=0.0)
    # underside of the hood (soot dark) so you can't see through it from below
    soot = cyl((0, 2.06, 0), (0, 2.07, 0), 1.1, segs=4)
    tx(soot, rot=(0, 45, 0))
    p.add(soot, rgb("#2a2428"), mat=PAINT, jitter=0.0)
    # collar where the flue meets the ceiling boards
    p.add(tube(ring(3.28, 0.36, 16), 0.05, 6, False, flat=0.5), C("iron"), mat=IRON, jitter=0.0)
    # poker + tongs leaning on the plinth, a shovel
    p.add(cyl((0.95, 0.0, -0.5), (0.88, 1.15, -0.62), 0.014, segs=6), C("iron"), mat=IRON, jitter=0.0)
    p.add(tube([(0.88, 1.15, -0.62), (0.875, 1.22, -0.63), (0.9, 1.25, -0.6), (0.92, 1.2, -0.6)], 0.012, 5, True), C("iron"), mat=IRON, jitter=0.0)
    for dx in (-0.015, 0.015):
        p.add(cyl((0.96 + dx, 0.0, 0.3 + dx), (0.9 + dx * 3, 1.0, 0.36), 0.011, segs=6), C("iron"), mat=IRON, jitter=0.0)
    return p


def build_anvil():
    """Anvil (face 0.86 m) on an iron-banded oak stump, hammer resting on the face."""
    p = Piece("anvil")
    p.add(tube([(0, 0, 0), (0, 0.08, 0), (0, 0.46, 0), (0, 0.5, 0)], [0.34, 0.31, 0.29, 0.27], 14, True, up=(1, 0, 0)), W(), mat=DARK, jitter=0.03)
    p.add(cyl((0, 0.5, 0), (0, 0.505, 0), 0.26, segs=14), rgb("#d6ad78"), mat=PINE, jitter=0.0)
    for y in (0.1, 0.4):
        p.add(tube(ring(y, 0.305, 14), 0.02, 5, False, flat=0.5), C("iron"), mat=IRON, jitter=0.0)
    steel = rgb("#5c5a66")
    # foot, waist, body, horn, heel
    p.add(rbox((0.46, 0.07, 0.3), (0, 0.54, 0), 0.02, 2), steel, mat=IRON, jitter=0.0)
    p.add(rbox((0.24, 0.13, 0.17), (0, 0.63, 0), 0.03, 2), steel, mat=IRON, jitter=0.0)
    p.add(rbox((0.5, 0.15, 0.2), (0.02, 0.77, 0), 0.02, 2), steel, mat=IRON, jitter=0.0)
    p.add(rbox((0.5, 0.012, 0.2), (0.02, 0.851, 0), 0.004, 1), rgb("#a9abb8"), mat=IRON, jitter=0.0)
    p.add(tube([(-0.23, 0.79, 0), (-0.38, 0.8, 0), (-0.52, 0.83, 0)], [0.085, 0.06, 0.012], 10, True), steel, mat=IRON, jitter=0.0)
    p.add(rbox((0.14, 0.07, 0.16), (0.33, 0.815, 0), 0.015, 1), steel, mat=IRON, jitter=0.0)
    # hammer
    p.add(cyl((-0.02, 0.875, -0.03), (0.3, 0.885, 0.04), 0.014, segs=7), W(), mat=PINE, jitter=0.0)
    p.add(rbox((0.07, 0.06, 0.13), (-0.02, 0.89, -0.03), 0.012, 1, rot=(0, -12, 0)), rgb("#3c3a44"), mat=IRON, jitter=0.0)
    return p


def build_bellows():
    """Big floor bellows on a timber frame, nozzle pointing +X (toward the forge). "Lung" child is squeezed in Godot."""
    p = Piece("bellows")
    for x in (-0.55, 0.35):
        for z in (-0.28, 0.28):
            p.add(span_box(x - 0.04, x + 0.04, 0.0, 0.95, z - 0.04, z + 0.04, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.04)
        p.add(span_box(x - 0.04, x + 0.04, 0.5, 0.58, -0.28, 0.28, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.04)
    for z in (-0.28, 0.28):
        p.add(span_box(-0.6, 0.4, 0.1, 0.17, z - 0.03, z + 0.03, 0.01, 1), W(), mat=DARK, uv="long", jitter=0.04)
    # boards: teardrop outline
    def board(y, col, mat):
        pts = [(-0.62, -0.02), (-0.5, -0.24), (-0.1, -0.3), (0.25, -0.2), (0.46, -0.05), (0.46, 0.05), (0.25, 0.2), (-0.1, 0.3), (-0.5, 0.24), (-0.62, 0.02)]
        bm = prism([(x, z) for x, z in pts], y, y + 0.04)
        for v in bm.verts:   # prism extrudes along z: swap to lie flat
            v.co.y, v.co.z = v.co.z, v.co.y
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        return bm
    p.add(board(0.6, None, None), W(), mat=WOOD, jitter=0.03)
    lung = p.child("Lung")
    for i in range(4):   # leather folds
        y = 0.66 + i * 0.06
        k = 1.0 - 0.04 * (i % 2)
        lung.add(blob((-0.08, y, 0), (0.5 * k, 0.05, 0.27 * k), 2), rgb("#8a5a3c"), mat=PAINT, jitter=0.05)
    lung.add(board(0.9, None, None), W(), mat=WOOD, jitter=0.03)
    lung.add(tube([(-0.6, 0.93, 0), (-0.95, 1.05, 0), (-1.05, 1.02, 0)], [0.03, 0.026, 0.03], 8, True), W(), mat=PINE, jitter=0.0)
    p.add(tube([(0.44, 0.63, 0), (0.7, 0.66, 0), (0.95, 0.74, 0)], [0.07, 0.05, 0.03], 10, True), C("iron"), mat=IRON, jitter=0.0)
    for x in (-0.3, 0.1):   # brass studs along the edge
        for z in (-0.27, 0.27):
            p.add(blob((x, 0.645, z), (0.018, 0.012, 0.018), 1), C("brass"), mat=BRASS, jitter=0.0)
    return p


def build_quench():
    """Quench trough: coopered half-barrel tub with dark water ("Water" child), a bucket and ladle."""
    p = Piece("quench_trough")
    w, d, h = 1.2, 0.55, 0.55
    n = 9
    for i in range(n):
        x0 = -w / 2 + w * i / n
        for z in (-d / 2, d / 2):
            p.add(span_box(x0 + 0.004, x0 + w / n - 0.004, 0.06, h, z - 0.025, z + 0.025, 0.01, 1), W(), mat=WOOD, uv="long", jitter=0.08)
    for x in (-w / 2, w / 2):
        p.add(span_box(x - 0.025, x + 0.025, 0.06, h, -d / 2, d / 2, 0.01, 1), W(), mat=WOOD, uv="long", jitter=0.06)
    p.add(span_box(-w / 2, w / 2, 0.06, 0.1, -d / 2, d / 2, 0.0), W(), mat=DARK, jitter=0.0)
    for x in (-0.4, 0.4):
        p.add(span_box(x - 0.05, x + 0.05, 0.0, 0.07, -d / 2 - 0.04, d / 2 + 0.04, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.03)
    for y in (0.18, 0.46):
        pts = [(-w / 2 - 0.03, y, -d / 2 - 0.03), (w / 2 + 0.03, y, -d / 2 - 0.03), (w / 2 + 0.03, y, d / 2 + 0.03), (-w / 2 - 0.03, y, d / 2 + 0.03), (-w / 2 - 0.03, y, -d / 2 - 0.03)]
        p.add(tube(pts, 0.016, 5, False, flat=0.5), C("iron"), mat=IRON, jitter=0.0)
    p.child("Water").add(span_box(-w / 2 + 0.03, w / 2 - 0.03, 0.44, 0.47, -d / 2 + 0.03, d / 2 - 0.03, 0.0), rgb("#3f6f86"), mat="hs_glass", jitter=0.0)
    # a blade being quenched + bucket
    p.add(rbox((0.05, 0.5, 0.012), (0.3, 0.62, 0.05), 0.004, 1, rot=(0, 20, 14)), rgb("#8f93a2"), mat=IRON, jitter=0.0)
    p.add(tube([(-0.85, 0, 0.1), (-0.85, 0.3, 0.1)], [0.13, 0.16], 12, True, up=(1, 0, 0)), W(), mat=WOOD, jitter=0.04)
    p.add(tube(ring(0.26, 0.155, 12), 0.012, 5, False, flat=0.5), C("iron"), mat=IRON, jitter=0.0)
    for v in p.bm.verts:
        pass
    return p


def build_tool_rack():
    """Wall rack (1.8 m): pegboard rail with hammers, tongs, a saw, horseshoes and finished tool heads."""
    p = Piece("tool_rack")
    w = 1.8
    for y in (1.2, 1.95):
        p.add(span_box(-w / 2, w / 2, y - 0.05, y + 0.05, -0.05, 0.0, 0.012, 1), W(), mat=WOOD, uv="long", jitter=0.04)
    for x in (-w / 2 + 0.06, w / 2 - 0.06):
        p.add(span_box(x - 0.04, x + 0.04, 1.05, 2.1, -0.035, 0.0, 0.01, 1), W(), mat=DARK, uv="long", jitter=0.04)
    rnd = R(8)
    xs = [-0.72, -0.5, -0.28, -0.04, 0.2, 0.44, 0.68]
    for i, x in enumerate(xs):
        p.add(cyl((x, 1.95, -0.05), (x, 1.97, -0.13), 0.012, segs=6), C("iron"), mat=IRON, jitter=0.0)
        kind = i % 4
        if kind == 0:   # hammer
            p.add(cyl((x, 1.42, -0.09), (x, 1.93, -0.09), 0.016, segs=7), W(), mat=PINE, jitter=0.05)
            p.add(rbox((0.15, 0.08, 0.07), (x, 1.9, -0.09), 0.015, 1), rgb("#4a4852"), mat=IRON, jitter=0.0)
        elif kind == 1:   # tongs
            for dx in (-0.02, 0.02):
                p.add(tube([(x + dx, 1.94, -0.09), (x - dx * 0.6, 1.75, -0.09), (x + dx * 2.2, 1.38, -0.09)], 0.011, 5, True), C("iron"), mat=IRON, jitter=0.0)
        elif kind == 2:   # horseshoe
            pts = [(x + math.cos(a) * 0.075, 1.86 + math.sin(a) * 0.085, -0.075) for a in [math.radians(d) for d in range(-50, 231, 20)]]
            p.add(tube(pts, 0.013, 5, True, flat=0.6, up=(0, 0, 1)), rgb("#6a6874"), mat=IRON, jitter=0.0)
        else:   # axe head on a short haft
            p.add(cyl((x, 1.5, -0.09), (x, 1.93, -0.09), 0.016, segs=7), W(), mat=PINE, jitter=0.05)
            bm = prism([(x, 1.92), (x - 0.15, 1.97), (x - 0.17, 1.78), (x, 1.84)], -0.1, -0.08)
            p.add(bm, rgb("#b98a5a") if i > 3 else rgb("#8f93a2"), mat=COPPER if i > 3 else IRON, jitter=0.0)
    for i, x in enumerate((-0.6, -0.2, 0.25, 0.62)):   # lower rail: chisels / files in loops
        p.add(cyl((x, 1.0, -0.07), (x, 1.32, -0.07), 0.012, segs=6), rgb("#8f93a2"), mat=IRON, jitter=0.0)
        p.add(cyl((x, 1.3, -0.07), (x, 1.42, -0.07), 0.02, segs=7), W(), mat=PINE, jitter=0.06)
    return p


def build_coal_bin():
    p = Piece("coal_bin")
    w, d, h = 1.0, 0.7, 0.6
    for i in range(4):
        y0 = 0.04 + i * (h / 4)
        for z in (-d / 2, d / 2):
            p.add(span_box(-w / 2, w / 2, y0, y0 + h / 4 - 0.01, z - 0.02, z + 0.02, 0.008, 1), W(), mat=DARK, uv="long", jitter=0.08)
        for x in (-w / 2, w / 2):
            p.add(span_box(x - 0.02, x + 0.02, y0, y0 + h / 4 - 0.01, -d / 2, d / 2, 0.008, 1), W(), mat=DARK, uv="long", jitter=0.08)
    for x in (-w / 2, w / 2):
        for z in (-d / 2, d / 2):
            p.add(span_box(x - 0.04, x + 0.04, 0.0, h + 0.04, z - 0.04, z + 0.04, 0.012, 1), W(), mat=WOOD, uv="long", jitter=0.03)
    rnd = R(12)
    for k in range(60):
        x, z = rnd.uniform(-w / 2 + 0.1, w / 2 - 0.1), rnd.uniform(-d / 2 + 0.1, d / 2 - 0.1)
        y = h - 0.08 + 0.16 * (1 - (abs(x) / (w / 2)) ** 2) * (1 - (abs(z) / (d / 2)) ** 2)
        p.add(blob((x, y, z), (0.07, 0.055, 0.065), 1, 0.25, k), rgb("#2b2730"), mat=PAINT, jitter=0.25)
    # scoop
    p.add(tube([(0.2, h + 0.1, -0.1), (0.5, h + 0.28, -0.3)], 0.014, 6, True), W(), mat=PINE, jitter=0.0)
    p.add(rbox((0.2, 0.03, 0.17), (0.14, h + 0.08, -0.06), 0.01, 1, rot=(0, 30, 20)), C("iron"), mat=IRON, jitter=0.0)
    return p


def build_workbench():
    """Heavy joiner's bench (2.0 x 0.8, top 0.92): vice, lower shelf with ingots, tools, a half-finished pick head."""
    p = Piece("workbench_smith")
    w, d, h = 2.0, 0.8, 0.92
    planks(p, -w / 2, w / 2, h, -d / 2, d / 2, 4, 0.09, WOOD)
    for x in (-w / 2 + 0.1, w / 2 - 0.1):
        for z in (-d / 2 + 0.1, d / 2 - 0.1):
            p.add(span_box(x - 0.055, x + 0.055, 0.0, h - 0.09, z - 0.055, z + 0.055, 0.015, 1), W(), mat=DARK, uv="long", jitter=0.04)
    p.add(span_box(-w / 2 + 0.1, w / 2 - 0.1, 0.22, 0.26, -d / 2 + 0.08, d / 2 - 0.08, 0.01, 1), W(), mat=WOOD, uv="long", jitter=0.04)
    p.add(span_box(-w / 2 + 0.06, w / 2 - 0.06, h - 0.2, h - 0.09, -d / 2 + 0.07, -d / 2 + 0.1, 0.008, 1), W(), mat=DARK, uv="long", jitter=0.03)
    cols = ["#c87a4a", "#c87a4a", "#8f93a2", "#8f93a2", "#e0b550"]
    for i, c in enumerate(cols):   # ingots on the lower shelf
        m = COPPER if i < 2 else (IRON if i < 4 else BRASS)
        p.add(rbox((0.22, 0.06, 0.1), (-0.6 + i * 0.27, 0.29, 0.05 * (i % 2)), 0.012, 1, rot=(0, 8 * (i % 3 - 1), 0)), rgb(c), mat=m, jitter=0.0)
    # vice
    p.add(rbox((0.16, 0.14, 0.1), (-0.75, h + 0.07, -d / 2 + 0.06), 0.015, 1), C("iron"), mat=IRON, jitter=0.0)
    p.add(rbox((0.16, 0.14, 0.04), (-0.75, h + 0.07, -d / 2 - 0.04), 0.012, 1), C("iron"), mat=IRON, jitter=0.0)
    p.add(cyl((-0.75, h + 0.05, -d / 2 - 0.06), (-0.75, h + 0.05, -d / 2 - 0.2), 0.012, segs=6), C("iron"), mat=IRON, jitter=0.0)
    p.add(cyl((-0.83, h + 0.05, -d / 2 - 0.19), (-0.67, h + 0.05, -d / 2 - 0.19), 0.009, segs=6), C("iron"), mat=IRON, jitter=0.0)
    # pick head, file, mallet, sketch sheet with a brass ruler
    p.add(tube([(0.1, h + 0.03, 0.05), (0.3, h + 0.05, 0.02), (0.52, h + 0.02, 0.1)], [0.012, 0.035, 0.01], 6, True), rgb("#8f93a2"), mat=IRON, jitter=0.0)
    p.add(rbox((0.42, 0.006, 0.3), (0.55, h + 0.004, -0.15), 0.002, 1, rot=(0, 12, 0)), rgb("#f1e4c4"), mat=CLOTH, jitter=0.0)
    p.add(rbox((0.3, 0.008, 0.03), (0.52, h + 0.012, -0.2), 0.002, 1, rot=(0, -20, 0)), C("brass"), mat=BRASS, jitter=0.0)
    p.add(cyl((-0.3, h + 0.05, 0.2), (-0.3, h + 0.05, -0.1), 0.018, segs=7), W(), mat=PINE, jitter=0.0)
    p.add(cyl((-0.36, h + 0.06, 0.2), (-0.24, h + 0.06, 0.2), 0.055, segs=10), W(), mat=WOOD, jitter=0.0)
    return p


def build_ore_crates():
    p = Piece("ore_crates")
    crate(p, -0.3, 0, 0, 0.6, 6, "#c88a5c", 1)
    crate(p, 0.38, 0, 0.05, 0.55, -9, "#8d93a6", 2)
    crate(p, 0.02, 0.42, 0.02, 0.5, 14, "#e2b64f", 3)
    return p


# ================================================================== COUNTERS (shared by smithy / store / kitchen pass / tailor)
def build_counter(name="counter", w=2.4, goods="ledger"):
    """Shop counter: panelled front (toward -Z, the customer side), overhanging plank top at 1.02 m."""
    p = Piece(name)
    d, h = 0.7, 1.02
    planks(p, -w / 2 - 0.06, w / 2 + 0.06, h, -d / 2 - 0.08, d / 2 + 0.03, 3, 0.07, WOOD)
    p.add(span_box(-w / 2, w / 2, 0.08, h - 0.07, -d / 2, d / 2 - 0.3, 0.012, 1), W(), mat=PINE, jitter=0.03)
    p.add(span_box(-w / 2 - 0.02, w / 2 + 0.02, 0.0, 0.1, -d / 2 - 0.02, d / 2 - 0.28, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.03)
    n = max(2, int(round(w / 0.6)))
    for i in range(n):   # raised panels on the front
        x0 = -w / 2 + 0.06 + (w - 0.12) * i / n
        x1 = x0 + (w - 0.12) / n - 0.06
        p.add(span_box(x0, x1, 0.2, h - 0.17, -d / 2 - 0.02, -d / 2 + 0.01, 0.015, 2), W(), mat=WOOD, uv="long", jitter=0.06)
    for x in (-w / 2, w / 2):
        p.add(span_box(x - 0.04, x + 0.04, 0.0, h - 0.07, -d / 2 - 0.03, d / 2 - 0.26, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.03)
    # keeper-side shelf
    p.add(span_box(-w / 2, w / 2, 0.5, 0.54, d / 2 - 0.32, d / 2, 0.01, 1), W(), mat=PINE, uv="long", jitter=0.04)
    y = h
    if goods == "ledger":   # smith: order ledger, small brass bell, a repaired sickle, quill pot
        p.add(rbox((0.36, 0.035, 0.27), (-0.5, y + 0.018, 0.0), 0.008, 1, rot=(0, 10, 0)), rgb("#7a3242"), mat=CLOTH, jitter=0.0)
        p.add(rbox((0.32, 0.01, 0.24), (-0.5, y + 0.04, 0.0), 0.003, 1, rot=(0, 10, 0)), rgb("#f3e8cf"), mat=CLOTH, jitter=0.0)
        p.add(tube([(0.0, y, -0.1), (0.0, y + 0.05, -0.1), (0.0, y + 0.085, -0.1)], [0.055, 0.045, 0.008], 10, True, up=(1, 0, 0)), C("brass"), mat=BRASS, jitter=0.0)
        p.add(rbox((0.4, 0.02, 0.06), (0.6, y + 0.012, 0.05), 0.006, 1, rot=(0, -25, 0)), rgb("#8f93a2"), mat=IRON, jitter=0.0)
        jar(p, 0.95, y, -0.05, "#4c6a86", 0.04, 0.09)
    elif goods == "shop":   # store: brass scales, jar of sweets, seed packets fanned, coin dish
        cx = -0.6
        p.add(cyl((cx, y, 0), (cx, y + 0.03, 0), 0.11, 0.09, 12), C("brass"), mat=BRASS, jitter=0.0)
        p.add(cyl((cx, y + 0.03, 0), (cx, y + 0.36, 0), 0.014, segs=8), C("brass"), mat=BRASS, jitter=0.0)
        p.add(cyl((cx - 0.24, y + 0.35, 0), (cx + 0.24, y + 0.37, 0), 0.01, segs=6), C("brass"), mat=BRASS, jitter=0.0)
        for sx, dy in ((-1, 0.0), (1, 0.02)):
            p.add(cyl((cx + sx * 0.24, y + 0.35 + dy, 0), (cx + sx * 0.24, y + 0.16 + dy, 0), 0.003, segs=4), C("brass"), mat=BRASS, jitter=0.0)
            p.add(cyl((cx + sx * 0.24, y + 0.14 + dy, 0), (cx + sx * 0.24, y + 0.16 + dy, 0), 0.06, 0.09, 12), C("brass"), mat=BRASS, jitter=0.0)
        p.add(blob((cx + 0.24, y + 0.2, 0), (0.05, 0.04, 0.05), 1), rgb("#e07a4a"), mat=PAINT, jitter=0.0)
        jar(p, 0.1, y, 0.05, "#d98aa0", 0.08, 0.2)
        for k in range(5):
            p.add(rbox((0.09, 0.004, 0.13), (0.55 + k * 0.07, y + 0.004 + k * 0.003, -0.08), 0.001, 1, rot=(0, -20 + k * 10, 0)),
                  rgb(["#e8c15a", "#8fbf6a", "#e58a6a", "#b9a0e0", "#f1e4c4"][k]), mat=CLOTH, jitter=0.0)
        p.add(cyl((1.0, y, 0.05), (1.0, y + 0.02, 0.05), 0.06, 0.08, 12), rgb("#8fb7b0"), mat=PAINT, jitter=0.0)
    elif goods == "pass":   # kitchen pass: recipe cards on a rail, two plated dishes, order bell
        plate(p, -0.6, y, 0.0, "#d98f4a")
        plate(p, -0.2, y, -0.05, "#9bbf6a")
        p.add(tube([(0.35, y, 0), (0.35, y + 0.05, 0), (0.35, y + 0.085, 0)], [0.055, 0.045, 0.008], 10, True, up=(1, 0, 0)), C("brass"), mat=BRASS, jitter=0.0)
        for k in range(4):
            p.add(rbox((0.11, 0.15, 0.004), (0.62 + k * 0.13, y + 0.1, 0.1), 0.001, 1, rot=(-18, 0, 0)), rgb("#f3e8cf"), mat=CLOTH, jitter=0.02)
        p.add(span_box(0.55, 1.1, y, y + 0.03, 0.08, 0.16, 0.006, 1), W(), mat=PINE, jitter=0.0)
    elif goods == "tailor":   # tailor: pincushion, scissors, folded cloth, measuring tape
        for k, c in enumerate(("#6f9ec0", "#e0b9c4", "#f1e4c4")):
            p.add(rbox((0.36, 0.04, 0.26), (-0.6, y + 0.02 + k * 0.042, 0.0), 0.012, 1, rot=(0, k * 5 - 4, 0)), rgb(c), mat=CLOTH, jitter=0.0)
        p.add(blob((0.1, y + 0.04, 0.0), (0.06, 0.045, 0.06), 2), rgb("#c95a5a"), mat=CLOTH, jitter=0.0)
        p.add(tube(ring(y + 0.012, 0.07, 12), 0.008, 5, False, flat=0.4), rgb("#f1d98a"), mat=CLOTH, jitter=0.0)
        p.add(rbox((0.2, 0.006, 0.02), (0.6, y + 0.006, 0.02), 0.002, 1, rot=(0, 25, 0)), rgb("#a9abb8"), mat=IRON, jitter=0.0)
        p.add(rbox((0.2, 0.006, 0.02), (0.6, y + 0.008, 0.02), 0.002, 1, rot=(0, 5, 0)), rgb("#a9abb8"), mat=IRON, jitter=0.0)
    return p


# ================================================================== TAVERN
def build_bar():
    """Tavern bar, 4.2 m, top at 1.12 m: thick honey top with a bullnose, panelled front, brass foot rail, two beer
    pumps, mugs, a bowl of apples, towel. Keeper stands at +Z."""
    p = Piece("bar")
    w, d, h = 4.2, 0.75, 1.12
    planks(p, -w / 2 - 0.08, w / 2 + 0.08, h, -d / 2 - 0.12, d / 2 + 0.03, 3, 0.085, WOOD)
    p.add(tube([(-w / 2 - 0.08, h - 0.042, -d / 2 - 0.12), (w / 2 + 0.08, h - 0.042, -d / 2 - 0.12)], 0.045, 8, True), W(), mat=WOOD, jitter=0.02)
    p.add(span_box(-w / 2, w / 2, 0.1, h - 0.08, -d / 2, d / 2 - 0.35, 0.012, 1), W(), mat=PINE, jitter=0.03)
    p.add(span_box(-w / 2 - 0.02, w / 2 + 0.02, 0.0, 0.12, -d / 2 - 0.03, d / 2 - 0.33, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.03)
    n = 7
    for i in range(n):
        x0 = -w / 2 + 0.06 + (w - 0.12) * i / n
        x1 = x0 + (w - 0.12) / n - 0.07
        p.add(span_box(x0, x1, 0.24, h - 0.2, -d / 2 - 0.025, -d / 2 + 0.01, 0.02, 2), W(), mat=WOOD, uv="long", jitter=0.06)
        p.add(span_box(x1 + 0.005, x1 + 0.065, 0.1, h - 0.08, -d / 2 - 0.035, -d / 2 + 0.01, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.04)
    # brass foot rail on brackets
    p.add(tube([(-w / 2 + 0.1, 0.22, -d / 2 - 0.18), (w / 2 - 0.1, 0.22, -d / 2 - 0.18)], 0.022, 8, True), C("brass"), mat=BRASS, jitter=0.0)
    for i in range(5):
        x = -w / 2 + 0.2 + (w - 0.4) * i / 4
        p.add(tube([(x, 0.22, -d / 2 - 0.18), (x, 0.2, -d / 2 - 0.1), (x, 0.12, -d / 2 - 0.02)], 0.014, 6, True), C("brass"), mat=BRASS, jitter=0.0)
    p.add(span_box(-w / 2, w / 2, 0.55, 0.59, d / 2 - 0.36, d / 2, 0.01, 1), W(), mat=PINE, uv="long", jitter=0.04)
    y = h
    for x in (0.9, 1.25):   # beer pumps
        p.add(cyl((x, y, 0.12), (x, y + 0.08, 0.12), 0.06, 0.05, 10), C("brass"), mat=BRASS, jitter=0.0)
        p.add(tube([(x, y + 0.08, 0.12), (x, y + 0.36, 0.12), (x, y + 0.42, 0.04), (x, y + 0.38, -0.02)], 0.02, 7, True), C("brass"), mat=BRASS, jitter=0.0)
        p.add(tube([(x, y + 0.3, 0.14), (x, y + 0.52, 0.2)], [0.018, 0.03], 7, True), rgb("#7a3242"), mat=PAINT, jitter=0.0)
    for i, (x, z) in enumerate(((-1.6, -0.1), (-1.42, 0.06), (-1.2, -0.12), (0.2, -0.05), (1.7, -0.1))):
        mug(p, x, y, z)
    # apples in a wooden bowl, folded towel, a candle
    p.add(cyl((-0.5, y, 0.0), (-0.5, y + 0.07, 0.0), 0.1, 0.17, 14), W(), mat=PINE, jitter=0.0)
    for k in range(6):
        a = TAU * k / 6
        p.add(blob((-0.5 + math.cos(a) * 0.08, y + 0.09 + (0.04 if k == 0 else 0), math.sin(a) * 0.08), (0.05, 0.047, 0.05), 2), rgb("#d9534a" if k % 2 else "#9fc05a"), mat=PAINT, jitter=0.05)
    p.add(rbox((0.26, 0.03, 0.18), (0.55, y + 0.015, 0.08), 0.01, 1, rot=(0, 15, 0)), rgb("#f1e4c4"), mat=CLOTH, jitter=0.0)
    flames(p, [candle(p, -1.9, y, 0.1, 0.14), candle(p, 1.95, y, 0.12, 0.1)])
    return p


def build_backbar():
    """Back-bar wall unit (4.2 x 2.5): three lying casks with taps below, two shelves of bottles, mugs on hooks, a
    chalk slate, bunches of dried hops. Wall at z = 0."""
    p = Piece("backbar")
    w, h, d = 4.2, 2.5, 0.5
    for x in (-w / 2, -w / 6, w / 6, w / 2):
        p.add(span_box(x - 0.04, x + 0.04, 0.0, h, -d, 0.0, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.04)
    p.add(span_box(-w / 2, w / 2, 0.02, h, -0.03, 0.0, 0.0), W(), mat=WOOD, jitter=0.02)
    for y in (0.95, 1.5, 2.0):
        p.add(span_box(-w / 2, w / 2, y - 0.025, y + 0.025, -d - 0.02, 0.0, 0.01, 1), W(), mat=WOOD, uv="long", jitter=0.05)
    p.add(span_box(-w / 2 - 0.06, w / 2 + 0.06, h, h + 0.09, -d - 0.06, 0.0, 0.03, 2), W(), mat=DARK, uv="long", jitter=0.03)
    for i, x in enumerate((-1.4, 0.0, 1.4)):   # casks on cradles
        barrel(p, x, 0.16, -0.27, 0.34, 0.5, lying=True)
        for z in (-0.42, -0.12):
            p.add(span_box(x - 0.36, x + 0.36, 0.0, 0.2, z - 0.03, z + 0.03, 0.01, 1), W(), mat=DARK, uv="long", jitter=0.03)
        p.add(cyl((x, 0.36, -0.52), (x, 0.36, -0.62), 0.02, segs=7), C("brass"), mat=BRASS, jitter=0.0)
        p.add(cyl((x, 0.36, -0.6), (x, 0.44, -0.6), 0.012, segs=6), C("brass"), mat=BRASS, jitter=0.0)
        p.add(rbox((0.2, 0.14, 0.01), (x, 0.56, -0.525), 0.003, 1), rgb("#2f3a36"), mat=PAINT, jitter=0.0)
    rnd = R(31)
    cols = ["#5f8f6a", "#a2543c", "#d9a441", "#4f6e96", "#7d4a7a", "#c8d8c0", "#8a5a34"]
    for y in (0.975, 1.525):
        x = -w / 2 + 0.16
        while x < w / 2 - 0.12:
            if abs(x - (-w / 6)) < 0.1 or abs(x - w / 6) < 0.1:
                x += 0.12
                continue
            r = rnd.random()
            if r < 0.62:
                bottle(p, x, y, rnd.uniform(-0.34, -0.14), rnd.choice(cols), rnd.uniform(0.24, 0.34), rnd.uniform(0.035, 0.05))
            elif r < 0.85:
                jar(p, x, y, -0.22, rnd.choice(cols), 0.06, rnd.uniform(0.12, 0.2))
            else:
                mug(p, x, y, -0.25)
            x += rnd.uniform(0.11, 0.17)
    for i in range(9):   # mugs hanging under the top shelf
        x = -1.8 + i * 0.45
        p.add(tube([(x, 1.975, -0.42), (x, 1.93, -0.42), (x + 0.02, 1.91, -0.42)], 0.006, 4, True), C("iron"), mat=IRON, jitter=0.0)
        mug(p, x - 0.06, 1.79, -0.42)
    # top shelf: a keg, a stack of plates, a ship in a bottle shape, dried hops
    barrel(p, -1.5, 2.025, -0.25, 0.16, 0.3)
    for k in range(6):
        p.add(cyl((0.6, 2.025 + k * 0.016, -0.25), (0.6, 2.04 + k * 0.016, -0.25), 0.12, segs=14), rgb("#f4ead6"), mat=PAINT, jitter=0.03)
    for x in (-0.5, 1.5):
        for k in range(8):
            p.add(blob((x + rnd.uniform(-0.1, 0.1), 2.38 - k * 0.035, -0.46 + rnd.uniform(-0.03, 0.03)), (0.035, 0.04, 0.035), 1), rgb("#9cab5c"), mat=PAINT, jitter=0.15)
    return p


def build_trestle_table(name="trestle_table", w=2.2, laid=True, seed=1):
    """Tavern trestle table (0.78 high, 0.95 deep) with a runner, mugs, plates, a candle lantern."""
    p = Piece(name)
    d, h = 0.95, 0.78
    planks(p, -w / 2, w / 2, h, -d / 2, d / 2, 4, 0.07, WOOD)
    for x in (-w / 2 + 0.28, w / 2 - 0.28):
        p.add(span_box(x - 0.05, x + 0.05, 0.1, h - 0.07, -0.09, 0.09, 0.015, 1), W(), mat=DARK, uv="long", jitter=0.04)
        p.add(span_box(x - 0.06, x + 0.06, 0.0, 0.1, -d / 2 + 0.08, d / 2 - 0.08, 0.02, 2), W(), mat=DARK, uv="long", jitter=0.04)
        p.add(span_box(x - 0.055, x + 0.055, h - 0.15, h - 0.07, -d / 2 + 0.1, d / 2 - 0.1, 0.015, 1), W(), mat=DARK, uv="long", jitter=0.04)
    p.add(span_box(-w / 2 + 0.28, w / 2 - 0.28, 0.3, 0.4, -0.03, 0.03, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.04)
    if laid:
        rnd = R(seed)
        p.add(rbox((w * 0.8, 0.008, 0.3), (0, h + 0.004, 0), 0.003, 1), rgb(rnd.choice(["#b24a3f", "#3f7f86", "#d9a441"])), mat=CLOTH, jitter=0.0)
        for sx in (-1, 1):
            for sz in (-1, 1):
                x, z = sx * w * 0.27 + rnd.uniform(-0.05, 0.05), sz * 0.3
                if rnd.random() < 0.8:
                    plate(p, x, h, z, rnd.choice(["#d98f4a", "#9bbf6a", "#c9744a", None]))
                mug(p, x + 0.2 * sx, h, z * 0.6)
        x0 = rnd.uniform(-0.1, 0.1)
        p.add(cyl((x0, h + 0.008, 0), (x0, h + 0.03, 0), 0.07, segs=8), C("iron"), mat=IRON, jitter=0.0)
        for k in range(4):
            a = TAU * k / 4 + 0.4
            p.add(cyl((x0 + math.cos(a) * 0.055, h + 0.03, math.sin(a) * 0.055), (x0 + math.cos(a) * 0.055, h + 0.2, math.sin(a) * 0.055), 0.005, segs=4), C("iron"), mat=IRON, jitter=0.0)
        p.add(tube([(x0, h + 0.2, 0), (x0, h + 0.24, 0), (x0, h + 0.27, 0)], [0.075, 0.05, 0.01], 8, True, up=(1, 0, 0)), C("iron"), mat=IRON, jitter=0.0)
        p.child("Bulb").add(blob((x0, h + 0.11, 0), (0.035, 0.06, 0.035), 2), C("glow"), mat=FIRE, jitter=0.0)
    return p


def build_bench(name="bench", w=1.9):
    """Backless tavern bench, seat 0.46."""
    p = Piece(name)
    planks(p, -w / 2, w / 2, 0.46, -0.17, 0.17, 2, 0.05, WOOD)
    for x in (-w / 2 + 0.22, w / 2 - 0.22):
        p.add(span_box(x - 0.04, x + 0.04, 0.0, 0.41, -0.15, 0.15, 0.015, 1), W(), mat=DARK, uv="long", jitter=0.04)
    p.add(span_box(-w / 2 + 0.22, w / 2 - 0.22, 0.2, 0.27, -0.025, 0.025, 0.01, 1), W(), mat=DARK, uv="long", jitter=0.04)
    return p


def build_stool():
    p = Piece("stool")
    p.add(cyl((0, 0.68, 0), (0, 0.74, 0), 0.19, 0.2, 14), W(), mat=WOOD, jitter=0.03)
    p.add(blob((0, 0.76, 0), (0.17, 0.035, 0.17), 2), rgb("#a9483f"), mat=CLOTH, jitter=0.0)
    for k in range(3):
        a = TAU * k / 3 + 0.5
        leg(p, math.cos(a) * 0.13, math.sin(a) * 0.13, 0.0, 0.68, 0.028)
        p.bm.verts.ensure_lookup_table()
    p.add(tube(ring(0.3, 0.14, 12), 0.014, 5, False), C("brass"), mat=BRASS, jitter=0.0)
    return p


def build_dice_table():
    """Round games table (1.3 m across, 0.76 high): green felt inlay, a leather dice cup, score pegs board.
    The dice themselves are spawned in Godot (they roll)."""
    p = Piece("dice_table")
    h = 0.76
    p.add(cyl((0, h - 0.07, 0), (0, h, 0), 0.65, segs=28), W(), mat=WOOD, jitter=0.02)
    p.add(tube(ring(h - 0.035, 0.65, 28), 0.036, 6, False), W(), mat=DARK, jitter=0.02)
    p.add(cyl((0, h, 0), (0, h + 0.006, 0), 0.5, segs=28), rgb("#4f8a62"), mat=CLOTH, jitter=0.0)
    p.add(tube(ring(h + 0.005, 0.5, 28), 0.012, 5, False), C("brass"), mat=BRASS, jitter=0.0)
    p.add(tube([(0, 0.06, 0), (0, 0.12, 0), (0, 0.4, 0), (0, h - 0.12, 0), (0, h - 0.07, 0)], [0.12, 0.09, 0.07, 0.1, 0.2], 12, True, up=(1, 0, 0)), W(), mat=DARK, jitter=0.03)
    for k in range(4):
        a = TAU * k / 4 + 0.78
        p.add(tube([(0, 0.12, 0), (math.cos(a) * 0.3, 0.06, math.sin(a) * 0.3), (math.cos(a) * 0.42, 0.0, math.sin(a) * 0.42)], [0.06, 0.045, 0.04], 8, True), W(), mat=DARK, jitter=0.03)
    # leather dice cup + peg score board + two mugs at the rim
    p.add(tube([(0.3, h + 0.006, 0.2), (0.3, h + 0.13, 0.2)], [0.045, 0.055], 10, False, up=(1, 0, 0)), rgb("#8a5a3c"), mat=PAINT, jitter=0.0)
    p.add(cyl((0.3, h + 0.006, 0.2), (0.3, h + 0.012, 0.2), 0.045, segs=10), rgb("#6e4630"), mat=PAINT, jitter=0.0)
    p.add(rbox((0.3, 0.025, 0.09), (-0.28, h + 0.018, 0.28), 0.006, 1, rot=(0, 40, 0)), W(), mat=PINE, jitter=0.0)
    for k in range(6):
        t = k / 5 - 0.5
        p.add(cyl((-0.28 + t * 0.19, h + 0.03, 0.28 - t * 0.16), (-0.28 + t * 0.19, h + 0.055, 0.28 - t * 0.16), 0.006, segs=5), C("brass") if k % 2 else rgb("#c95a5a"), mat=BRASS if k % 2 else PAINT, jitter=0.0)
    mug(p, 0.5, h, -0.25)
    mug(p, -0.52, h, -0.15)
    return p


def build_stage():
    """Corner stage: low plank platform (2.6 x 2.2 x 0.28) with a step, round rug, a stool, a lute on a stand,
    and a small footlight row ("Bulb")."""
    p = Piece("stage")
    w, d, h = 2.6, 2.2, 0.28
    planks(p, -w / 2, w / 2, h, -d / 2, d / 2, 9, 0.05, WOOD)
    p.add(span_box(-w / 2 + 0.02, w / 2 - 0.02, 0.0, h - 0.05, -d / 2 + 0.02, d / 2 - 0.02, 0.0), W(), mat=DARK, jitter=0.02)
    p.add(span_box(-w / 2, w / 2, h - 0.13, h, -d / 2 - 0.02, -d / 2 + 0.02, 0.01, 1), W(), mat=DARK, uv="long", jitter=0.03)
    planks(p, -0.5, 0.5, 0.14, -d / 2 - 0.36, -d / 2 - 0.02, 2, 0.05, WOOD)
    p.add(span_box(-0.48, 0.48, 0.0, 0.09, -d / 2 - 0.34, -d / 2 - 0.02, 0.0), W(), mat=DARK, jitter=0.02)
    p.add(cyl((0, h, 0.1), (0, h + 0.012, 0.1), 0.85, segs=28), rgb("#a9483f"), mat=CLOTH, jitter=0.0)
    p.add(cyl((0, h + 0.012, 0.1), (0, h + 0.016, 0.1), 0.62, segs=28), rgb("#e3c27a"), mat=CLOTH, jitter=0.0)
    p.add(cyl((0, h + 0.016, 0.1), (0, h + 0.02, 0.1), 0.4, segs=28), rgb("#3f7f86"), mat=CLOTH, jitter=0.0)
    # stool
    p.add(cyl((0.1, h + 0.5, 0.3), (0.1, h + 0.55, 0.3), 0.17, segs=12), W(), mat=PINE, jitter=0.0)
    for k in range(3):
        a = TAU * k / 3
        p.add(cyl((0.1 + math.cos(a) * 0.12, h, 0.3 + math.sin(a) * 0.12), (0.1 + math.cos(a) * 0.08, h + 0.5, 0.3 + math.sin(a) * 0.08), 0.022, segs=6), W(), mat=PINE, jitter=0.0)
    # lute: pear body, neck, angled pegbox, on an A-stand
    lx, lz = -0.75, 0.45
    p.add(blob((lx, h + 0.42, lz), (0.17, 0.24, 0.1), 3), rgb("#c98f4e"), mat=PINE, jitter=0.0)
    p.add(cyl((lx, h + 0.44, lz - 0.095), (lx, h + 0.44, lz - 0.1), 0.05, segs=12), rgb("#3a2a20"), mat=PAINT, jitter=0.0)
    p.add(rbox((0.05, 0.5, 0.03), (lx, h + 0.88, lz - 0.03), 0.01, 1), rgb("#5e3a24"), mat=DARK, jitter=0.0)
    p.add(rbox((0.06, 0.16, 0.035), (lx, h + 1.17, lz + 0.03), 0.01, 1, rot=(-50, 0, 0)), rgb("#5e3a24"), mat=DARK, jitter=0.0)
    for sx in (-1, 1):
        p.add(cyl((lx + sx * 0.2, h, lz + 0.12), (lx + sx * 0.03, h + 0.5, lz + 0.08), 0.015, segs=6), W(), mat=PINE, jitter=0.0)
    p.add(cyl((lx, h, lz + 0.3), (lx, h + 0.5, lz + 0.08), 0.015, segs=6), W(), mat=PINE, jitter=0.0)
    bulbs = p.child("Bulb")
    for i in range(4):
        x = -0.9 + i * 0.6
        p.add(cyl((x, h, -d / 2 + 0.12), (x, h + 0.05, -d / 2 + 0.12), 0.05, 0.04, 8), C("brass"), mat=BRASS, jitter=0.0)
        bulbs.add(blob((x, h + 0.085, -d / 2 + 0.12), (0.03, 0.04, 0.03), 2), C("glow"), mat=FIRE, jitter=0.0)
    return p


def build_chandelier():
    """Wagon-wheel chandelier, origin at the ceiling hook (y = 0), hangs down 1.0 m. Candles = "Bulb" child."""
    p = Piece("chandelier")
    y, r = -1.0, 0.62
    p.add(tube(ring(y, r, 24), 0.045, 8, False, flat=0.8), W(), mat=DARK, jitter=0.02)
    p.add(tube(ring(y, r + 0.035, 24), 0.012, 5, False), C("iron"), mat=IRON, jitter=0.0)
    p.add(cyl((0, y - 0.05, 0), (0, y + 0.06, 0), 0.09, segs=10), W(), mat=DARK, jitter=0.0)
    for k in range(6):
        a = TAU * k / 6
        p.add(cyl((0, y, 0), (math.cos(a) * r, y, math.sin(a) * r), 0.022, segs=6), W(), mat=DARK, jitter=0.03)
    for k in range(3):
        a = TAU * k / 3 + 0.3
        p.add(cyl((math.cos(a) * r, y, math.sin(a) * r), (0, -0.12, 0), 0.008, segs=5), C("iron"), mat=IRON, jitter=0.0)
    p.add(cyl((0, -0.12, 0), (0, 0, 0), 0.012, segs=5), C("iron"), mat=IRON, jitter=0.0)
    p.add(cyl((0, -0.02, 0), (0, 0, 0), 0.07, 0.05, 8), C("iron"), mat=IRON, jitter=0.0)
    tips = []
    for k in range(6):
        a = TAU * (k + 0.5) / 6
        tips.append(candle(p, math.cos(a) * r, y + 0.04, math.sin(a) * r, 0.13))
    flames(p, tips, "Bulb", 1.6)
    return p


def build_lantern():
    """Hanging iron lantern on a short chain, origin at the hook (y = 0), 0.55 m long. Glow = "Bulb" child."""
    p = Piece("lantern")
    p.add(cyl((0, -0.2, 0), (0, 0, 0), 0.008, segs=5), C("iron"), mat=IRON, jitter=0.0)
    p.add(tube([(0, -0.2, 0), (0, -0.24, 0), (0, -0.28, 0)], [0.012, 0.07, 0.085], 8, True, up=(1, 0, 0)), C("iron"), mat=IRON, jitter=0.0)
    for k in range(4):
        a = TAU * k / 4 + 0.78
        p.add(cyl((math.cos(a) * 0.075, -0.5, math.sin(a) * 0.075), (math.cos(a) * 0.075, -0.28, math.sin(a) * 0.075), 0.007, segs=4), C("iron"), mat=IRON, jitter=0.0)
    p.add(cyl((0, -0.53, 0), (0, -0.5, 0), 0.07, 0.085, 8), C("iron"), mat=IRON, jitter=0.0)
    p.child("Bulb").add(blob((0, -0.39, 0), (0.05, 0.085, 0.05), 2), C("glow"), mat=FIRE, jitter=0.0)
    return p


def build_cask_stack():
    p = Piece("cask_stack")
    barrel(p, -0.36, 0, 0, 0.32, 0.85)
    barrel(p, 0.36, 0, 0.06, 0.32, 0.85)
    barrel(p, 0.0, 0.85, 0.02, 0.26, 0.6)
    mug(p, 0.36, 0.85, 0.06)
    return p


# ================================================================== KITCHEN
def build_range():
    """Cast-iron cooking range in a tiled stone surround (1.6 wide, hob at 0.92): firebox door with glow ("Fire"),
    two pots and a skillet, copper canopy, utensil rail. Wall at z = 0."""
    p = Piece("range")
    w, d, h = 1.6, 0.8, 0.92
    p.add(span_box(-w / 2, w / 2, 0.0, h - 0.05, -d, 0.0, 0.03, 2), rgb("#3c3a44"), mat=IRON, jitter=0.0)
    p.add(span_box(-w / 2 - 0.03, w / 2 + 0.03, h - 0.05, h, -d - 0.03, 0.0, 0.012, 1), rgb("#2f2d36"), mat=IRON, jitter=0.0)
    for x in (-0.4, 0.4):
        p.add(cyl((x, h, -0.42), (x, h + 0.012, -0.42), 0.19, segs=16), rgb("#55525e"), mat=IRON, jitter=0.0)
    for x, ww in ((-0.4, 0.55), (0.4, 0.55)):   # oven / firebox doors with brass handles
        p.add(span_box(x - ww / 2, x + ww / 2, 0.2, 0.7, -d - 0.025, -d + 0.01, 0.02, 2), rgb("#4a4852"), mat=IRON, jitter=0.0)
        p.add(tube([(x - 0.15, 0.62, -d - 0.03), (x - 0.15, 0.62, -d - 0.07), (x + 0.15, 0.62, -d - 0.07), (x + 0.15, 0.62, -d - 0.03)], 0.012, 6, True), C("brass"), mat=BRASS, jitter=0.0)
    p.child("Fire").add(span_box(-0.58, -0.22, 0.28, 0.5, -d - 0.03, -d - 0.02, 0.0), Col([1.0, 0.7, 0.25, 0.0]), mat=FIRE, jitter=0.0)
    for k in range(4):
        x = -0.58 + 0.09 * k + 0.045
        p.add(span_box(x - 0.012, x + 0.012, 0.27, 0.51, -d - 0.04, -d - 0.025, 0.0), rgb("#2f2d36"), mat=IRON, jitter=0.0)
    # splashback tiles (cream and teal chequer) and a copper canopy
    for i in range(8):
        for j in range(4):
            c = "#f1e6d0" if (i + j) % 2 else "#7fb3ad"
            p.add(span_box(-w / 2 + i * 0.2 + 0.005, -w / 2 + (i + 1) * 0.2 - 0.005, h + 0.02 + j * 0.2, h + 0.21 + j * 0.2, -0.03, 0.0, 0.006, 1), rgb(c), mat=PAINT, jitter=0.04)
    canopy = prism([(-w / 2 - 0.08, 2.0), (w / 2 + 0.08, 2.0), (0.3, 2.55), (-0.3, 2.55)], -d + 0.05, 0.0)
    p.add(canopy, rgb("#c87a4a"), mat=COPPER, jitter=0.0)
    p.add(span_box(-0.3, 0.3, 2.55, 3.34, -0.5, 0.0, 0.02, 1), rgb("#c87a4a"), mat=COPPER, jitter=0.0)
    p.add(span_box(-w / 2 - 0.1, w / 2 + 0.1, 1.97, 2.03, -d + 0.03, 0.0, 0.01, 1), C("iron"), mat=IRON, jitter=0.0)
    # stock pot with ladle, saucepan, skillet
    p.add(cyl((-0.4, h + 0.012, -0.42), (-0.4, h + 0.3, -0.42), 0.17, 0.18, 16), rgb("#c87a4a"), mat=COPPER, jitter=0.0)
    p.add(cyl((-0.4, h + 0.27, -0.42), (-0.4, h + 0.29, -0.42), 0.165, segs=16), rgb("#d98f4a"), mat=PAINT, jitter=0.0)
    for sx in (-1, 1):
        p.add(tube([(-0.4 + sx * 0.18, h + 0.24, -0.47), (-0.4 + sx * 0.23, h + 0.24, -0.42), (-0.4 + sx * 0.18, h + 0.24, -0.37)], 0.01, 5, True), C("brass"), mat=BRASS, jitter=0.0)
    p.add(cyl((-0.32, h + 0.28, -0.4), (-0.15, h + 0.5, -0.3), 0.009, segs=5), C("brass"), mat=BRASS, jitter=0.0)
    p.add(cyl((0.4, h + 0.012, -0.42), (0.4, h + 0.06, -0.42), 0.15, 0.17, 16), rgb("#2f2d36"), mat=IRON, jitter=0.0)
    p.add(cyl((0.4, h + 0.03, -0.25), (0.42, h + 0.05, 0.0 - 0.02), 0.014, segs=6), rgb("#2f2d36"), mat=IRON, jitter=0.0)
    for k, c in enumerate(("#f2d27a", "#f6f0e2", "#e0a45a")):
        p.add(blob((0.36 + k * 0.05, h + 0.065, -0.45 + k * 0.04), (0.04, 0.015, 0.04), 1), rgb(c), mat=PAINT, jitter=0.0)
    # utensil rail
    p.add(cyl((-w / 2 + 0.1, 1.82, -0.06), (w / 2 - 0.1, 1.82, -0.06), 0.01, segs=6), C("brass"), mat=BRASS, jitter=0.0)
    for i, x in enumerate((-0.55, -0.3, -0.05, 0.25, 0.5)):
        L = 0.3 + 0.06 * (i % 3)
        p.add(cyl((x, 1.82, -0.07), (x, 1.82 - L, -0.07), 0.007, segs=5), C("brass") if i % 2 else C("iron"), mat=BRASS if i % 2 else IRON, jitter=0.0)
        p.add(blob((x, 1.82 - L - 0.04, -0.07), (0.04, 0.05, 0.012), 1), C("brass") if i % 2 else C("iron"), mat=BRASS if i % 2 else IRON, jitter=0.0)
    return p


def build_prep_table():
    """Butcher-block prep table (1.8 x 0.85, top 0.92): chopping board with vegetables, knife, mixing bowl, flour,
    lower shelf with pots and a basket."""
    p = Piece("prep_table")
    w, d, h = 1.8, 0.85, 0.92
    planks(p, -w / 2, w / 2, h, -d / 2, d / 2, 6, 0.1, PINE, along="z")
    for x in (-w / 2 + 0.09, w / 2 - 0.09):
        for z in (-d / 2 + 0.09, d / 2 - 0.09):
            p.add(span_box(x - 0.045, x + 0.045, 0.0, h - 0.1, z - 0.045, z + 0.045, 0.015, 1), rgb("#7fb3ad"), mat="hs_paint", uv="long", jitter=0.03)
    p.add(span_box(-w / 2 + 0.06, w / 2 - 0.06, 0.24, 0.28, -d / 2 + 0.06, d / 2 - 0.06, 0.01, 1), W(), mat=PINE, uv="long", jitter=0.04)
    for sz in (-1, 1):
        p.add(span_box(-w / 2 + 0.09, w / 2 - 0.09, h - 0.22, h - 0.1, sz * (d / 2 - 0.09) - 0.015, sz * (d / 2 - 0.09) + 0.015, 0.008, 1), rgb("#7fb3ad"), mat="hs_paint", uv="long", jitter=0.03)
    y = h
    p.add(rbox((0.5, 0.03, 0.32), (-0.35, y + 0.015, -0.05), 0.01, 1, rot=(0, 8, 0)), W(), mat=WOOD, uv="long", jitter=0.0)
    for k, (c, x, z) in enumerate((("#e58a3a", -0.5, -0.1), ("#e58a3a", -0.42, 0.0), ("#d9534a", -0.25, -0.12), ("#9fc05a", -0.2, 0.03))):
        p.add(blob((x, y + 0.06, z), (0.07 if k < 2 else 0.05, 0.035 if k < 2 else 0.045, 0.03 if k < 2 else 0.05), 2), rgb(c), mat=PAINT, jitter=0.05)
    p.add(rbox((0.22, 0.006, 0.04), (-0.05, y + 0.035, -0.18), 0.002, 1, rot=(0, 30, 0)), rgb("#b9bcc8"), mat=IRON, jitter=0.0)
    p.add(tube([(0.4, y, 0.05), (0.4, y + 0.06, 0.05), (0.4, y + 0.14, 0.05)], [0.1, 0.17, 0.2], 16, False, up=(1, 0, 0)), rgb("#f1e6d0"), mat=PAINT, jitter=0.0)
    p.add(cyl((0.4, y + 0.1, 0.05), (0.4, y + 0.11, 0.05), 0.18, segs=16), rgb("#f3d98a"), mat=PAINT, jitter=0.0)
    p.add(cyl((0.5, y + 0.1, 0.0), (0.68, y + 0.3, -0.12), 0.011, segs=5), W(), mat=PINE, jitter=0.0)
    sack(p, 0.72, y, 0.22, 0.1, "#f1e6d0", 5)
    for k, x in enumerate((-0.55, -0.15)):
        p.add(cyl((x, 0.28, 0.0), (x, 0.28 + 0.16 + 0.04 * k, 0.0), 0.15 - 0.02 * k, segs=14), rgb("#c87a4a"), mat=COPPER, jitter=0.0)
    p.add(cyl((0.45, 0.28, 0.0), (0.45, 0.5, 0.0), 0.17, 0.21, 16), C("rope"), mat=ROPE, jitter=0.0)
    for k in range(5):
        p.add(blob((0.45 + math.cos(k * 1.3) * 0.09, 0.52, math.sin(k * 1.3) * 0.09), (0.06, 0.055, 0.06), 1), rgb("#c9a070"), mat=PAINT, jitter=0.1)
    return p


def build_pantry():
    """Pantry shelves (1.6 x 2.3 x 0.45): jars, sacks, a cheese wheel, bread basket, crocks, hanging garlic."""
    p = Piece("pantry_shelf")
    ys = shelf_unit(p, 1.6, 2.3, 0.45, 4, True, PINE)
    rnd = R(17)
    cols = ["#d9a441", "#a2543c", "#8fbf6a", "#e6d6a8", "#c95a5a", "#7fb3ad", "#b08ad0"]
    for li, y in enumerate(ys):
        if li == 0:
            sack(p, -0.45, y, -0.22, 0.17, "#d8c39a", 1)
            sack(p, -0.05, y, -0.2, 0.15, "#e6d6b4", 2)
            p.add(cyl((0.48, y, -0.22), (0.48, y + 0.14, -0.22), 0.2, segs=16), rgb("#e9c35a"), mat=PAINT, jitter=0.0)
            p.add(prism([(0.48, y + 0.141), (0.68, y + 0.141), (0.62, y + 0.141 + 0.001)], -0.22, -0.22), rgb("#f3d98a"), mat=PAINT, jitter=0.0)
            continue
        x = -0.68
        while x < 0.68:
            r = rnd.uniform(0.05, 0.085)
            if li == 2 and x > 0.1:
                p.add(cyl((0.42, y, -0.22), (0.42, y + 0.1, -0.22), 0.16, 0.2, 14), C("rope"), mat=ROPE, jitter=0.0)
                for k in range(3):
                    p.add(blob((0.36 + k * 0.07, y + 0.13, -0.22 + 0.03 * (k % 2)), (0.09, 0.055, 0.06), 2), rgb("#c98f4e"), mat=PAINT, jitter=0.06)
                break
            jar(p, x + r, y, rnd.uniform(-0.3, -0.16), rnd.choice(cols), r, rnd.uniform(0.14, 0.24))
            x += 2 * r + rnd.uniform(0.02, 0.06)
    for k in range(3):   # garlic / onion strings on the side
        x = 0.86
        for j in range(5):
            p.add(blob((x, 1.9 - j * 0.09 - k * 0.0, -0.1 - k * 0.12), (0.04, 0.04, 0.04), 1), rgb("#f1e6d0" if k != 1 else "#c9744a"), mat=PAINT, jitter=0.08)
        p.add(cyl((x, 2.0, -0.1 - k * 0.12), (x, 1.5, -0.1 - k * 0.12), 0.006, segs=4), C("rope"), mat=ROPE, jitter=0.0)
    return p


def build_pot_rack():
    """Ceiling pot rack, origin at the ceiling (y = 0): iron frame on chains at -0.9 with copper pans hanging."""
    p = Piece("pot_rack")
    y, w, d = -0.9, 1.6, 0.6
    pts = [(-w / 2, y, -d / 2), (w / 2, y, -d / 2), (w / 2, y, d / 2), (-w / 2, y, d / 2), (-w / 2, y, -d / 2)]
    p.add(tube(pts, 0.018, 6, False), C("iron"), mat=IRON, jitter=0.0)
    p.add(cyl((-w / 2, y, 0), (w / 2, y, 0), 0.012, segs=5), C("iron"), mat=IRON, jitter=0.0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.add(cyl((sx * w / 2, y, sz * d / 2), (sx * (w / 2 - 0.2), 0, sz * (d / 2 - 0.1)), 0.006, segs=4), C("iron"), mat=IRON, jitter=0.0)
    rnd = R(23)
    for i in range(7):
        x = -w / 2 + 0.15 + i * (w - 0.3) / 6
        z = (-d / 2, 0.0, d / 2)[i % 3]
        L = rnd.uniform(0.12, 0.2)
        r = rnd.uniform(0.09, 0.15)
        p.add(tube([(x, y, z), (x, y - 0.04, z), (x + 0.02, y - 0.06, z)], 0.005, 4, True), C("iron"), mat=IRON, jitter=0.0)
        p.add(cyl((x, y - 0.06, z), (x, y - 0.06 - L, z), 0.008, segs=5), C("iron"), mat=IRON, jitter=0.0)
        pan = cyl((x, y - 0.06 - L - r, z - 0.03), (x, y - 0.06 - L - r, z + 0.03), r, r * 0.9, 14)
        p.add(pan, rgb("#c87a4a") if i % 3 else rgb("#3c3a44"), mat=COPPER if i % 3 else IRON, jitter=0.03)
    for k in range(3):   # herb bunches
        x = -0.5 + k * 0.5
        p.add(tube([(x, y, 0.1), (x, y - 0.28, 0.1)], [0.01, 0.06], 6, True, up=(1, 0, 0)), rgb(["#7fb07a", "#9cab5c", "#b99cf2"][k]), mat=PAINT, jitter=0.1)
    return p


def build_sink():
    """Stone sink on a painted cupboard (1.3 wide) with a hand pump, soap dish, stacked bowls. Wall at z = 0."""
    p = Piece("sink")
    w, d, h = 1.3, 0.65, 0.9
    p.add(span_box(-w / 2, w / 2, 0.08, h - 0.16, -d, 0.0, 0.015, 1), rgb("#7fb3ad"), mat="hs_paint", jitter=0.03)
    p.add(span_box(-w / 2, w / 2, 0.0, 0.09, -d + 0.03, 0.0, 0.01, 1), W(), mat=DARK, jitter=0.0)
    for x in (-0.33, 0.33):
        p.add(span_box(x - 0.27, x + 0.27, 0.16, h - 0.24, -d - 0.02, -d + 0.01, 0.015, 2), rgb("#8fc2bb"), mat="hs_paint", uv="long", jitter=0.04)
        p.add(blob((x * 0.3, 0.48, -d - 0.035), (0.02, 0.02, 0.02), 1), C("brass"), mat=BRASS, jitter=0.0)
    p.add(span_box(-w / 2 - 0.03, w / 2 + 0.03, h - 0.16, h, -d - 0.04, 0.0, 0.03, 2), C("stone3"), jitter=0.03)
    p.add(span_box(-w / 2 + 0.1, 0.25, h - 0.1, h + 0.005, -d + 0.08, -0.1, 0.02, 1), rgb("#8a8078"), mat=STONE, jitter=0.0)
    p.child("Water").add(span_box(-w / 2 + 0.12, 0.23, h - 0.06, h - 0.04, -d + 0.1, -0.12, 0.0), rgb("#6fa8c0"), mat="hs_glass", jitter=0.0)
    p.add(tube([(0.42, h, -0.15), (0.42, h + 0.4, -0.15), (0.3, h + 0.46, -0.2), (0.12, h + 0.4, -0.25)], [0.04, 0.035, 0.03, 0.025], 8, True), C("iron"), mat=IRON, jitter=0.0)
    p.add(tube([(0.42, h + 0.38, -0.15), (0.5, h + 0.55, -0.15), (0.62, h + 0.5, -0.15)], 0.014, 6, True), C("iron"), mat=IRON, jitter=0.0)
    for k in range(4):
        p.add(tube([(-0.2, h + 0.0 + k * 0.03, -0.3), (-0.2, h + 0.05 + k * 0.03, -0.3)], [0.07, 0.12], 12, False, up=(1, 0, 0)), rgb("#f1e6d0"), mat=PAINT, jitter=0.03)
    return p


def build_dining_table():
    """Round dining table for four (1.15 m): cream cloth with a scalloped drop, place settings, flower jug, candle."""
    p = Piece("dining_table")
    h = 0.76
    p.add(tube([(0, 0.0, 0), (0, 0.05, 0), (0, 0.4, 0), (0, h - 0.06, 0)], [0.3, 0.09, 0.07, 0.14], 12, True, up=(1, 0, 0)), W(), mat=DARK, jitter=0.03)
    p.add(cyl((0, h - 0.06, 0), (0, h, 0), 0.575, segs=28), W(), mat=WOOD, jitter=0.02)
    p.add(cyl((0, h, 0), (0, h + 0.008, 0), 0.59, segs=28), rgb("#f6efe0"), mat=CLOTH, jitter=0.0)
    p.add(cyl((0, h - 0.2, 0), (0, h + 0.004, 0), 0.62, 0.592, 28, cap=False), rgb("#f6efe0"), mat=CLOTH, jitter=0.0)
    p.add(cyl((0, h - 0.2, 0), (0, h + 0.004, 0), 0.61, 0.585, 28, cap=False), rgb("#e9dfca"), mat=CLOTH, jitter=0.0)
    for k in range(28):
        a = TAU * k / 28
        p.add(blob((math.cos(a) * 0.62, h - 0.2, math.sin(a) * 0.62), (0.05, 0.04, 0.02), 1), rgb("#c95a5a" if k % 2 else "#f6efe0"), mat=CLOTH, jitter=0.0)
    for k in range(4):
        a = TAU * k / 4
        x, z = math.cos(a) * 0.38, math.sin(a) * 0.38
        plate(p, x, h + 0.008, z, ["#d98f4a", "#9bbf6a", None, "#c9744a"][k])
        p.add(rbox((0.012, 0.004, 0.14), (x + math.cos(a + 1.57) * 0.16, h + 0.012, z + math.sin(a + 1.57) * 0.16), 0.001, 1, rot=(0, -math.degrees(a) + 90, 0)), rgb("#b9bcc8"), mat=IRON, jitter=0.0)
    p.add(tube([(0.0, h + 0.008, 0), (0.0, h + 0.1, 0), (0.0, h + 0.16, 0)], [0.05, 0.065, 0.035], 10, True, up=(1, 0, 0)), rgb("#5b84a8"), mat=PAINT, jitter=0.0)
    for k in range(5):
        a = TAU * k / 5
        p.add(blob((math.cos(a) * 0.05, h + 0.24 + 0.02 * (k % 2), math.sin(a) * 0.05), (0.035, 0.03, 0.035), 1), rgb(["#ffd75e", "#ff8fb8", "#fff6ea", "#b99cf2", "#ff7a6a"][k]), mat=PAINT, jitter=0.0)
        p.add(cyl((0, h + 0.15, 0), (math.cos(a) * 0.05, h + 0.23, math.sin(a) * 0.05), 0.004, segs=4), C("stem"), mat=PAINT, jitter=0.0)
    flames(p, [candle(p, 0.16, h + 0.008, 0.1, 0.13)])
    return p


def build_sideboard():
    """Dining-room sideboard (1.7 x 0.95 x 0.5) with a plate rack above: stacked plates, a pie, a jug."""
    p = Piece("sideboard")
    w, h, d = 1.7, 0.95, 0.5
    p.add(span_box(-w / 2, w / 2, 0.1, h - 0.05, -d, 0.0, 0.015, 1), rgb("#e9dfca"), mat="hs_paint", jitter=0.02)
    planks(p, -w / 2 - 0.04, w / 2 + 0.04, h, -d - 0.04, 0.0, 2, 0.05, WOOD)
    for x in (-w / 2 + 0.06, w / 2 - 0.06):
        p.add(span_box(x - 0.04, x + 0.04, 0.0, 0.12, -d + 0.02, -0.02, 0.01, 1), W(), mat=DARK, jitter=0.0)
    for i in range(3):
        x = -w / 2 + 0.07 + i * (w - 0.14) / 3
        p.add(span_box(x + 0.02, x + (w - 0.14) / 3 - 0.02, 0.18, h - 0.13, -d - 0.02, -d + 0.01, 0.015, 2), rgb("#f3ead8"), mat="hs_paint", uv="long", jitter=0.04)
        p.add(blob((x + (w - 0.14) / 6, 0.6, -d - 0.035), (0.02, 0.02, 0.02), 1), C("brass"), mat=BRASS, jitter=0.0)
    for y in (1.45, 1.85):
        p.add(span_box(-w / 2, w / 2, y - 0.02, y + 0.02, -0.2, 0.0, 0.008, 1), W(), mat=WOOD, uv="long", jitter=0.04)
        p.add(span_box(-w / 2, w / 2, y + 0.06, y + 0.08, -0.2, -0.18, 0.004, 1), W(), mat=WOOD, uv="long", jitter=0.04)
        for i in range(6):
            x = -0.7 + i * 0.28
            p.add(cyl((x, y + 0.15, -0.05), (x, y + 0.16, -0.09), 0.12, segs=14), rgb(["#f4ead6", "#7fb3ad", "#f4ead6", "#e0b9c4"][i % 4]), mat=PAINT, jitter=0.03)
    for x in (-w / 2, w / 2):
        p.add(span_box(x - 0.025, x + 0.025, h, 1.95, -0.2, 0.0, 0.008, 1), W(), mat=WOOD, uv="long", jitter=0.04)
    p.add(cyl((-0.4, h, -0.25), (-0.4, h + 0.05, -0.25), 0.16, 0.17, 16), rgb("#d9a85a"), mat=PAINT, jitter=0.0)
    p.add(blob((-0.4, h + 0.055, -0.25), (0.14, 0.03, 0.14), 2), rgb("#c98040"), mat=PAINT, jitter=0.0)
    p.add(tube([(0.4, h, -0.25), (0.4, h + 0.14, -0.25), (0.4, h + 0.24, -0.25)], [0.07, 0.09, 0.05], 10, True, up=(1, 0, 0)), rgb("#f1e6d0"), mat=PAINT, jitter=0.0)
    return p


# ================================================================== STORE
def build_goods_shelf(name="goods_shelf", seed=5, kind="goods"):
    """Tall shop shelving (1.8 x 2.4 x 0.42), fully stocked. kind: goods | seeds | fabric."""
    p = Piece(name)
    ys = shelf_unit(p, 1.8, 2.4, 0.42, 4, True, WOOD)
    rnd = R(seed)
    cols = ["#d9a441", "#a2543c", "#8fbf6a", "#e6d6a8", "#c95a5a", "#7fb3ad", "#b08ad0", "#5b84a8", "#e58a6a"]
    for li, y in enumerate(ys):
        x = -0.8
        if kind == "fabric":
            if li % 2 == 0:
                while x < 0.72:   # bolts lying, ends toward the customer
                    r = rnd.uniform(0.07, 0.095)
                    for row in range(2 if rnd.random() < 0.6 else 1):
                        p.add(cyl((x + r, y + r + row * 2 * r * 0.95, -0.4), (x + r, y + r + row * 2 * r * 0.95, -0.04), r, segs=12), rgb(rnd.choice(cols)), mat=CLOTH, jitter=0.04)
                    x += 2 * r + 0.012
            else:
                while x < 0.6:   # folded stacks
                    wv = rnd.uniform(0.28, 0.36)
                    for k in range(rnd.randint(2, 5)):
                        p.add(rbox((wv, 0.05, 0.3), (x + wv / 2, y + 0.025 + k * 0.052, -0.21), 0.015, 1, rot=(0, rnd.uniform(-4, 4), 0)), rgb(rnd.choice(cols)), mat=CLOTH, jitter=0.03)
                    x += wv + 0.05
            continue
        if kind == "seeds" and li >= 1:
            # tilted seed-packet trays: rows of coloured packets with a painted veg dot
            p.add(rbox((1.68, 0.02, 0.36), (0, y + 0.1, -0.2), 0.005, 1, rot=(-28, 0, 0)), W(), mat=PINE, jitter=0.0)
            for i in range(9):
                c = rnd.choice(cols)
                for r_ in range(2):
                    zz = -0.3 + r_ * 0.17
                    yy = y + 0.19 - r_ * 0.09
                    p.add(rbox((0.14, 0.17, 0.012), (-0.72 + i * 0.18, yy, zz), 0.003, 1, rot=(-28, 0, 0)), rgb("#f3e8cf"), mat=CLOTH, jitter=0.02)
                    p.add(blob((-0.72 + i * 0.18, yy + 0.01, zz - 0.012), (0.04, 0.045, 0.006), 1), rgb(c), mat=PAINT, jitter=0.0)
            continue
        while x < 0.74:
            r = rnd.random()
            if r < 0.3:
                rr = rnd.uniform(0.055, 0.085)
                jar(p, x + rr, y, rnd.uniform(-0.28, -0.14), rnd.choice(cols), rr, rnd.uniform(0.14, 0.24))
                x += 2 * rr + 0.03
            elif r < 0.55:
                s = rnd.uniform(0.16, 0.24)
                n = rnd.randint(1, 3)
                for k in range(n):
                    p.add(rbox((s, s * 0.6, 0.24), (x + s / 2, y + s * 0.3 + k * s * 0.62, -0.2), 0.012, 1, rot=(0, rnd.uniform(-6, 6), 0)), rgb(rnd.choice(cols)), mat=CLOTH, jitter=0.04)
                x += s + 0.04
            elif r < 0.75:
                bottle(p, x + 0.05, y, -0.2, rnd.choice(cols), rnd.uniform(0.24, 0.32), 0.045)
                bottle(p, x + 0.15, y, -0.26, rnd.choice(cols), rnd.uniform(0.24, 0.32), 0.045)
                x += 0.24
            elif r < 0.9:
                sack(p, x + 0.13, y, -0.2, 0.12, rnd.choice(["#d8c39a", "#e6d6b4", "#c9b48a"]), int(x * 100))
                x += 0.3
            else:
                p.add(cyl((x + 0.12, y, -0.2), (x + 0.12, y + 0.1, -0.2), 0.1, 0.13, 12), C("rope"), mat=ROPE, jitter=0.0)
                for k in range(4):
                    p.add(blob((x + 0.08 + (k % 2) * 0.08, y + 0.12, -0.24 + (k // 2) * 0.08), (0.05, 0.045, 0.05), 1), rgb(rnd.choice(["#d9534a", "#e58a3a", "#9fc05a"])), mat=PAINT, jitter=0.08)
                x += 0.3
    return p


def build_sack_pile():
    p = Piece("sack_pile")
    sack(p, -0.3, 0, 0.0, 0.3, "#d8c39a", 1)
    sack(p, 0.32, 0, 0.1, 0.28, "#c9b48a", 2)
    sack(p, 0.0, 0, -0.42, 0.26, "#e6d6b4", 3)
    barrel(p, 0.85, 0, -0.1, 0.28, 0.75)
    crate(p, -0.95, 0, -0.1, 0.5, 8, "#e58a3a", 4)
    return p


def build_produce_stand():
    """Tiered produce stand (1.6 wide): three sloped crates of vegetables and a hanging price slate (blank)."""
    p = Piece("produce_stand")
    for x in (-0.72, 0.72):
        p.add(span_box(x - 0.03, x + 0.03, 0.0, 1.05, -0.03, 0.03, 0.01, 1), W(), mat=DARK, uv="long", jitter=0.03)
        p.add(span_box(x - 0.03, x + 0.03, 0.0, 0.45, -0.75, -0.69, 0.01, 1), W(), mat=DARK, uv="long", jitter=0.03)
    rnd = R(9)
    fills = [["#e58a3a", "#d9534a", "#9fc05a"], ["#c9a070", "#b08ad0", "#f2d27a"]]
    for row, (y, z) in enumerate(((0.45, -0.52), (0.85, -0.17))):
        for i in range(3):
            x = -0.5 + i * 0.5
            p.add(rbox((0.46, 0.2, 0.36), (x, y, z), 0.012, 1, rot=(-22, 0, 0)), W(), mat=PINE, uv="long", jitter=0.06)
            c = fills[row][i]
            for k in range(9):
                p.add(blob((x + rnd.uniform(-0.17, 0.17), y + 0.13 + rnd.uniform(0, 0.04), z + rnd.uniform(-0.12, 0.12)), (0.06, 0.055, 0.06), 1), rgb(c), mat=PAINT, jitter=0.12)
    return p


# ================================================================== TAILOR
def build_mirror():
    """Tall dressing mirror (1.2 x 2.2) in a carved frame on feet. The glass is the child "Glass" (a flat quad at
    z = -0.03 facing -Z, 0.96 x 1.9, centre y = 1.15): Godot swaps its material for the live reflection."""
    p = Piece("mirror")
    w, h = 1.2, 2.2
    outer = [(-w / 2, 0.12)] + [(-w / 2, 1.75)] + [(-w / 2 * math.cos(math.radians(a)), 1.75 + 0.45 * math.sin(math.radians(a))) for a in range(10, 171, 10)] + [(w / 2, 1.75), (w / 2, 0.12)]
    outer.reverse()
    p.add(prism(outer, -0.02, 0.05), W(), mat=WOOD, jitter=0.02)
    inner = [(-0.48, 0.2), (-0.48, 1.72)] + [(-0.48 * math.cos(math.radians(a)), 1.72 + 0.38 * math.sin(math.radians(a))) for a in range(10, 171, 10)] + [(0.48, 1.72), (0.48, 0.2)]
    # raised moulding around the glass
    pts = [(x, y, -0.035) for x, y in inner] + [(inner[0][0], inner[0][1], -0.035)]
    p.add(tube(pts, 0.03, 6, False), C("brass"), mat=BRASS, jitter=0.0)
    g = p.child("Glass")
    inner_r = list(reversed(inner))
    g.add(prism(inner_r, -0.03, -0.022), rgb("#cfe6f2"), mat="hs_glass", jitter=0.0)
    for x in (-0.5, 0.5):
        p.add(span_box(x - 0.05, x + 0.05, 0.0, 0.12, -0.4, 0.4, 0.02, 2), W(), mat=DARK, uv="long", jitter=0.03)
    p.add(blob((0, 2.22, 0.0), (0.1, 0.08, 0.04), 2), C("brass"), mat=BRASS, jitter=0.0)
    for sx in (-1, 1):
        p.add(tube([(sx * 0.12, 2.2, 0), (sx * 0.26, 2.16, 0), (sx * 0.36, 2.06, 0)], [0.03, 0.022, 0.008], 6, True), C("brass"), mat=BRASS, jitter=0.0)
    return p


def build_mannequin(name="mannequin", dress="#6f9ec0", trim="#f1e4c4"):
    """Dress form on a turned stand wearing a dress with an apron ribbon (1.7 m)."""
    p = Piece(name)
    p.add(cyl((0, 0, 0), (0, 0.04, 0), 0.24, 0.2, 14), W(), mat=DARK, jitter=0.0)
    leg(p, 0, 0, 0.04, 0.95, 0.035, DARK)
    skirt = [(0.0, 0.42), (0.25, 0.4), (0.6, 0.3), (0.82, 0.2), (0.9, 0.17)]
    p.add(tube([(0, 0.42 + t * 0.62, 0) for t, _ in skirt], [r for _, r in skirt], 16, False, up=(1, 0, 0)), rgb(dress), mat=CLOTH, jitter=0.0)
    for k in range(16):
        a = TAU * k / 16
        p.add(blob((math.cos(a) * 0.42, 0.43, math.sin(a) * 0.42), (0.085, 0.03, 0.085), 1), rgb(trim), mat=CLOTH, jitter=0.0)
    torso = [(0.98, 0.17), (1.1, 0.15), (1.25, 0.19), (1.4, 0.2), (1.5, 0.13), (1.56, 0.06)]
    p.add(tube([(0, y, 0) for y, _ in torso], [r for _, r in torso], 14, True, flat=0.75, up=(1, 0, 0)), rgb(dress), mat=CLOTH, jitter=0.0)
    p.add(tube(ring(1.02, 0.172, 14), 0.02, 5, False), rgb(trim), mat=CLOTH, jitter=0.0)
    p.add(blob((0, 1.04, -0.17), (0.07, 0.04, 0.03), 1), rgb(trim), mat=CLOTH, jitter=0.0)
    p.add(cyl((0, 1.56, 0), (0, 1.66, 0), 0.05, 0.04, 10), W(), mat=PINE, jitter=0.0)
    p.add(blob((0, 1.69, 0), (0.045, 0.04, 0.045), 2), C("brass"), mat=BRASS, jitter=0.0)
    for sx in (-1, 1):   # puffed shoulders
        p.add(blob((sx * 0.2, 1.42, 0), (0.08, 0.075, 0.075), 2), rgb(trim), mat=CLOTH, jitter=0.0)
    return p


def build_sewing_table():
    """Sewing table (1.4 x 0.7): treadle machine silhouette, spools, cloth draped over the edge, a stool."""
    p = Piece("sewing_table")
    w, d, h = 1.4, 0.7, 0.76
    planks(p, -w / 2, w / 2, h, -d / 2, d / 2, 3, 0.05, WOOD)
    for x in (-w / 2 + 0.1, w / 2 - 0.1):
        p.add(tube([(x, 0, -0.25), (x, 0.4, 0.0), (x, 0, 0.25)], 0.02, 6, True), C("iron"), mat=IRON, jitter=0.0)
        p.add(cyl((x, 0.4, 0), (x, h - 0.05, 0), 0.02, segs=6), C("iron"), mat=IRON, jitter=0.0)
    p.add(rbox((0.5, 0.03, 0.3), (0, 0.1, -0.05), 0.01, 1, rot=(8, 0, 0)), C("iron"), mat=IRON, jitter=0.0)
    # machine: base, arm, head, hand wheel
    p.add(rbox((0.5, 0.05, 0.2), (0.25, h + 0.025, 0.1), 0.015, 1), rgb("#2f2d36"), mat=IRON, jitter=0.0)
    p.add(tube([(0.44, h + 0.05, 0.1), (0.44, h + 0.28, 0.1), (0.38, h + 0.33, 0.1), (0.1, h + 0.33, 0.1), (0.05, h + 0.28, 0.1), (0.05, h + 0.2, 0.1)], [0.05, 0.045, 0.045, 0.04, 0.04, 0.035], 8, True), rgb("#2f2d36"), mat=IRON, jitter=0.0)
    p.add(cyl((0.05, h + 0.2, 0.1), (0.05, h + 0.07, 0.1), 0.006, segs=4), rgb("#b9bcc8"), mat=IRON, jitter=0.0)
    p.add(cyl((0.5, h + 0.24, 0.1), (0.53, h + 0.24, 0.1), 0.08, segs=14), C("brass"), mat=BRASS, jitter=0.0)
    p.add(tube([(0.1, h + 0.3, 0.05), (0.2, h + 0.36, 0.05), (0.35, h + 0.3, 0.05)], 0.004, 4, True), C("brass"), mat=BRASS, jitter=0.0)
    for k, c in enumerate(("#c95a5a", "#5b84a8", "#e8c15a", "#8fbf6a")):
        p.add(cyl((-0.5 + k * 0.09, h, -0.2), (-0.5 + k * 0.09, h + 0.07, -0.2), 0.03, segs=8), rgb(c), mat=CLOTH, jitter=0.0)
    p.add(rbox((0.5, 0.012, 0.5), (-0.25, h + 0.006, 0.1), 0.004, 1), rgb("#e0b9c4"), mat=CLOTH, jitter=0.0)
    p.add(rbox((0.5, 0.4, 0.012), (-0.25, h - 0.19, 0.355), 0.004, 1), rgb("#e0b9c4"), mat=CLOTH, jitter=0.0)
    return p


def build_screen():
    """Three-panel folding changing screen (1.9 m high), painted panels with a scarf thrown over the top."""
    p = Piece("changing_screen")
    xs = [(-0.9, 0.2), (-0.3, -0.1), (0.3, -0.1), (0.9, 0.2)]
    for i in range(3):
        (x0, z0), (x1, z1) = xs[i], xs[i + 1]
        ang = math.degrees(math.atan2(-(z1 - z0), x1 - x0))
        L = math.hypot(x1 - x0, z1 - z0)
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        p.add(rbox((L - 0.02, 1.9, 0.035), (cx, 0.98, cz), 0.012, 1, rot=(0, ang, 0)), W(), mat=WOOD, jitter=0.03)
        p.add(rbox((L - 0.14, 1.5, 0.045), (cx, 1.05, cz), 0.01, 1, rot=(0, ang, 0)), rgb(["#e0b9c4", "#f1e4c4", "#a9c4b4"][i]), mat=CLOTH, jitter=0.0)
    p.add(tube([(0.2, 1.4, -0.16), (0.3, 1.96, -0.1), (0.42, 1.5, 0.0)], [0.06, 0.07, 0.05], 8, True, flat=0.3), rgb("#c95a5a"), mat=CLOTH, jitter=0.0)
    return p


def build_hat_stand():
    p = Piece("hat_stand")
    p.add(cyl((0, 0, 0), (0, 0.04, 0), 0.22, 0.18, 12), W(), mat=DARK, jitter=0.0)
    leg(p, 0, 0, 0.04, 1.7, 0.03, DARK)
    for k in range(4):
        a = TAU * k / 4
        y = 1.55 - (k % 2) * 0.25
        p.add(tube([(0, y - 0.1, 0), (math.cos(a) * 0.15, y, math.sin(a) * 0.15), (math.cos(a) * 0.2, y + 0.06, math.sin(a) * 0.2)], 0.012, 5, True), W(), mat=DARK, jitter=0.0)
        c = ["#d9a441", "#6f9ec0", "#c95a5a", "#8fbf6a"][k]
        x, z = math.cos(a) * 0.22, math.sin(a) * 0.22
        p.add(cyl((x, y + 0.06, z), (x, y + 0.075, z), 0.17, segs=14), rgb(c), mat=CLOTH, jitter=0.0)
        p.add(blob((x, y + 0.11, z), (0.09, 0.07, 0.09), 2), rgb(c), mat=CLOTH, jitter=0.0)
    return p


# ================================================================== SIGNS + SHUTTERS
def build_hanging_sign():
    """Hanging shop sign for outside: wall at z = 0, scrolled iron bracket reaching 1.15 m toward -Z, an oval painted
    board (0.8 x 0.62) swinging under it ("Board" child, centre y = -0.55, plane x = 0: the icon faces +X and -X)."""
    p = Piece("hanging_sign")
    p.add(span_box(-0.03, 0.03, -0.45, 0.12, -0.03, 0.0, 0.006, 1), C("iron"), mat=IRON, jitter=0.0)
    p.add(tube([(0, 0, 0), (0, 0, -1.15)], 0.02, 6, True), C("iron"), mat=IRON, jitter=0.0)
    p.add(tube([(0, -0.42, -0.02), (0, -0.3, -0.3), (0, -0.05, -0.62), (0, -0.02, -0.8)], 0.014, 6, True), C("iron"), mat=IRON, jitter=0.0)
    sp = [(0, -0.02 + 0.07 * math.sin(a) - 0.07, -1.15 - 0.07 * math.cos(a) * 0.0 + 0.07 * (1 - math.cos(a))) for a in [math.radians(d) for d in range(0, 300, 30)]]
    p.add(tube(sp, 0.012, 5, True), C("iron"), mat=IRON, jitter=0.0)
    b = p.child("Board")
    for z in (-0.4, -0.9):
        b.add(cyl((0, -0.02, z), (0, -0.24, z), 0.006, segs=4), C("iron"), mat=IRON, jitter=0.0)
    oval = [(math.cos(TAU * k / 28) * 0.4 - 0.65, math.sin(TAU * k / 28) * 0.31 - 0.55) for k in range(28)]
    bm = prism(oval, -0.025, 0.025)
    for v in bm.verts:   # prism is in (x, y) extruded along z: turn it so the board lies in the YZ plane
        v.co.x, v.co.z = v.co.z, v.co.x
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    b.add(bm, rgb("#f3e8cf"), mat="hs_paint", jitter=0.0)
    rim = [(0.0, math.sin(TAU * k / 28) * 0.31 - 0.55, math.cos(TAU * k / 28) * 0.4 - 0.65) for k in range(29)]
    b.add(tube(rim, 0.03, 6, False), W(), mat=WOOD, jitter=0.02)
    return p


def build_soon_sign():
    """Small easel board for the boutique window ledge / doorstep: blank cream panel on an A-frame (text is a texture in Godot)."""
    p = Piece("easel_sign")
    for sx in (-1, 1):
        p.add(cyl((sx * 0.3, 0, -0.1), (sx * 0.22, 1.15, 0.05), 0.02, segs=6), W(), mat=WOOD, jitter=0.03)
    p.add(cyl((0, 0, 0.35), (0, 1.1, 0.07), 0.02, segs=6), W(), mat=WOOD, jitter=0.03)
    p.add(rbox((0.62, 0.8, 0.03), (0, 0.72, -0.03), 0.012, 1, rot=(-8, 0, 0)), W(), mat=DARK, jitter=0.02)
    p.child("Board").add(rbox((0.54, 0.72, 0.012), (0, 0.72, -0.05), 0.004, 1, rot=(-8, 0, 0)), rgb("#f6efe0"), mat="hs_paint", jitter=0.0)
    p.add(span_box(-0.33, 0.33, 0.3, 0.34, -0.1, -0.03, 0.006, 1), W(), mat=WOOD, jitter=0.02)
    return p


# ================================================================== upper storey (exterior)
def build_jetty(corner=False):
    """Jetty band that hides the joint between the ground-floor walls and the stacked upper storey (kit wall pieces again).
    Segment: 1.5 m along X, wall boundary at z = 0, outside is -Z; spans y 0..1.05 and sticks out 0.22 m. A moulded bressummer
    beam on carved corbels with a row of little scallop boards under it. Corner: the block that turns the band."""
    p = Piece("jetty_corner" if corner else "jetty_seg")
    if corner:
        p.add(span_box(-0.3, 0.06, 0.0, 1.05, -0.3, 0.06, 0.02, 1), W(), mat=DARK, uv="long", jitter=0.03)
        p.add(span_box(-0.36, 0.06, 0.68, 0.98, -0.36, 0.06, 0.03, 2), W(), mat=DARK, uv="long", jitter=0.03)
        p.add(blob((-0.3, 0.2, -0.3), (0.09, 0.14, 0.09), 2), W(), mat=DARK, jitter=0.0)
        return p
    p.add(span_box(-0.75, 0.75, 0.0, 1.05, -0.22, 0.06, 0.0), W(), mat=DARK, uv="long", jitter=0.03)
    p.add(span_box(-0.75, 0.75, 0.68, 0.98, -0.31, 0.0, 0.035, 2), W(), mat=DARK, uv="long", jitter=0.04)       # bressummer
    p.add(span_box(-0.75, 0.75, 0.98, 1.05, -0.26, 0.0, 0.015, 1), W(), mat=WOOD, uv="long", jitter=0.04)
    for x in (-0.5, 0.0, 0.5):   # corbels
        bm = prism([(-0.22, 0.68), (-0.31, 0.68), (-0.31, 0.58), (-0.26, 0.42), (-0.22, 0.3)], x - 0.06, x + 0.06)
        for v in bm.verts:       # prism is (x, y) extruded along z: we want (z, y) extruded along x
            v.co.x, v.co.z = v.co.z, v.co.x
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bevel(bm, 0.012, 1)
        p.add(bm, W(), mat=WOOD, jitter=0.04)
    for k in range(6):           # scallop boards (painted, tinted with the roof colour)
        x = -0.625 + k * 0.25
        p.add(span_box(x - 0.115, x + 0.115, 0.4, 0.68, -0.245, -0.22, 0.01, 1), rgb("#ffffff"), mat="hs_paint", jitter=0.05)
        p.add(cyl((x, 0.4, -0.245), (x, 0.4, -0.22), 0.115, segs=12), rgb("#ffffff"), mat="hs_paint", jitter=0.05)
    return p



# ================================================================== SMITHY mood pass (AD round 47)
def build_forge_floor():
    """Flagstone floor for the forge room: one 6.84 m square of flags (texture carries the joints) 2.5 cm proud of the
    planks, plus a raised kerb of bigger worn stones around the hearth with soot toward the fire."""
    p = Piece("forge_floor")
    hs = 3.42
    p.add(span_box(-hs, hs, 0.0, 0.025, -hs, hs, 0.0), rgb("#ffffff"), mat=FLAG, jitter=0.0,
          vary=lambda co: 0.5 + 0.5 * min(1.0, max(0.0, (math.hypot(co.x, co.z + 0.4) - 0.9) / 1.6)))
    rnd = R(4)
    for side in range(4):
        x = -1.25
        while x < 1.2:
            w = rnd.uniform(0.4, 0.62)
            box = rbox((w - 0.03, 0.07, 0.34), (x + w / 2, 0.035, -1.22), 0.03, 2)
            tx(box, rot=(0, 90 * side, 0), loc=(0, 0, -0.4))
            p.add(box, rgb(rnd.choice(["#d9cdbd", "#e6dccd", "#c9bba8"])), mat=HEARTH, jitter=0.08)
            x += w
    return p


def build_smithy_chimney():
    """Tall smithy chimney that stands outside against the back wall: fieldstone stack 1.3 m square at the foot stepping in
    to 0.9 m, 12.6 m tall, with a corbelled cap and two clay pots. Wall at z = 0, the stack stands on the -Z side."""
    p = Piece("smithy_chimney")
    rnd = R(6)
    y = 0.0
    for (y1, w) in ((1.4, 1.34), (4.2, 1.16), (4.5, 1.3), (11.6, 0.96), (11.95, 1.14), (12.25, 1.24)):
        course = 0.42
        while y < y1 - 0.01:
            hh = min(course, y1 - y)
            for k in range(2):      # two blocks per course per face reads as coursed stone at distance
                ww = w / 2
                for sx in (-1, 1):
                    p.add(rbox((ww - 0.015, hh - 0.012, w), (sx * ww / 2, y + hh / 2, -w / 2 - 0.02), 0.03, 1, rot=(0, rnd.uniform(-1.5, 1.5), 0)),
                          rgb(rnd.choice(["#e9dccb", "#d9c8b2", "#cdbfb0", "#f1e6d6"])), mat=HEARTH, jitter=0.07,
                          vary=lambda co: 1.0 - 0.45 * min(1.0, max(0.0, (co.y - 9.5) / 3.0)))
                break
            y += hh
    for sx in (-0.26, 0.26):
        p.add(tube([(sx, 12.25, -0.62), (sx, 12.7, -0.62), (sx, 12.85, -0.62)], [0.2, 0.17, 0.19], 10, False, up=(1, 0, 0)), rgb("#c9744a"), mat=PAINT, jitter=0.05)
    p.add(span_box(-0.5, 0.5, 12.2, 12.27, -1.1, -0.12, 0.0), rgb("#2a2428"), mat=PAINT, jitter=0.0)
    return p


def build_grindstone():
    """Foot-treadle grindstone: sandstone wheel in an oak frame with a water trough and a crank."""
    p = Piece("grindstone")
    for x in (-0.22, 0.22):
        for z in (-0.38, 0.38):
            p.add(span_box(x - 0.035, x + 0.035, 0.0, 0.78, z - 0.035, z + 0.035, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.04)
        p.add(span_box(x - 0.035, x + 0.035, 0.7, 0.78, -0.42, 0.42, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.04)
        p.add(span_box(x - 0.03, x + 0.03, 0.16, 0.22, -0.38, 0.38, 0.01, 1), W(), mat=DARK, uv="long", jitter=0.04)
    wheel = cyl((-0.08, 0.86, 0), (0.08, 0.86, 0), 0.36, segs=22)
    p.add(wheel, rgb("#cdbfa6"), mat=HEARTH, jitter=0.0)
    p.add(cyl((-0.3, 0.86, 0), (0.3, 0.86, 0), 0.025, segs=8), C("iron"), mat=IRON, jitter=0.0)
    p.add(tube([(0.3, 0.86, 0), (0.36, 0.86, 0), (0.36, 0.7, 0.1), (0.46, 0.7, 0.1)], 0.014, 6, True), C("iron"), mat=IRON, jitter=0.0)
    p.add(span_box(-0.16, 0.16, 0.36, 0.5, -0.3, 0.3, 0.015, 1), W(), mat=WOOD, jitter=0.04)
    p.child("Water").add(span_box(-0.13, 0.13, 0.47, 0.49, -0.27, 0.27, 0.0), rgb("#3f6f86"), mat="hs_glass", jitter=0.0)
    p.add(span_box(-0.12, 0.12, 0.03, 0.06, 0.1, 0.5, 0.008, 1), W(), mat=WOOD, jitter=0.04)   # treadle
    return p


def build_ingot_stack():
    """Criss-cross stacks of copper, iron and gold ingots on a low pallet."""
    p = Piece("ingot_stack")
    p.add(span_box(-0.55, 0.55, 0.0, 0.08, -0.32, 0.32, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.04)
    for (cx, col, mat, n) in ((-0.33, "#c87a4a", COPPER, 4), (0.02, "#8f93a2", IRON, 5), (0.36, "#e0b550", BRASS, 2)):
        for lvl in range(n):
            for k in (-1, 1):
                if lvl % 2 == 0:
                    p.add(rbox((0.11, 0.06, 0.26), (cx + k * 0.07, 0.11 + lvl * 0.062, 0), 0.012, 1), rgb(col), mat=mat, jitter=0.04)
                else:
                    p.add(rbox((0.26, 0.06, 0.11), (cx, 0.11 + lvl * 0.062, k * 0.07), 0.012, 1), rgb(col), mat=mat, jitter=0.04)
    return p


def build_bucket(name="bucket", water=True):
    p = Piece(name)
    p.add(tube([(0, 0, 0), (0, 0.34, 0)], [0.15, 0.19], 14, False, up=(1, 0, 0)), W(), mat=WOOD, jitter=0.04)
    p.add(cyl((0, 0.0, 0), (0, 0.03, 0), 0.15, segs=14), W(), mat=DARK, jitter=0.0)
    for yy, r in ((0.07, 0.162), (0.28, 0.186)):
        p.add(tube(ring(yy, r, 14), 0.012, 5, False, flat=0.5), C("iron"), mat=IRON, jitter=0.0)
    p.add(tube([(-0.19, 0.33, 0), (-0.14, 0.5, 0), (0.0, 0.56, 0), (0.14, 0.5, 0), (0.19, 0.33, 0)], 0.009, 5, True), C("iron"), mat=IRON, jitter=0.0)
    if water:
        p.child("Water").add(cyl((0, 0.27, 0), (0, 0.285, 0), 0.172, segs=14), rgb("#3f6f86"), mat="hs_glass", jitter=0.0)
    return p


def build_apron_peg():
    """Wall peg rail with a scorched leather apron, heavy gloves and a coil of rope. Wall at z = 0."""
    p = Piece("apron_peg")
    p.add(span_box(-0.6, 0.6, 1.72, 1.82, -0.04, 0.0, 0.012, 1), W(), mat=DARK, uv="long", jitter=0.04)
    for x in (-0.42, 0.0, 0.42):
        p.add(cyl((x, 1.77, -0.03), (x, 1.8, -0.13), 0.016, segs=6), C("iron"), mat=IRON, jitter=0.0)
    ap = prism([(-0.26, 1.72), (-0.3, 0.78), (0.3, 0.78), (0.26, 1.72), (0.12, 1.76), (-0.12, 1.76)], -0.085, -0.06)
    bevel(ap, 0.01, 1)
    p.add(ap, rgb("#ffffff"), mat=LEATHER, jitter=0.0, vary=lambda co: 0.6 + 0.4 * min(1.0, max(0.0, (co.y - 0.78) / 0.5)))
    p.add(tube([(-0.12, 1.76, -0.07), (0.0, 1.8, -0.12), (0.12, 1.76, -0.07)], 0.012, 5, True), rgb("#ffffff"), mat=LEATHER, jitter=0.0)
    p.add(span_box(-0.18, 0.18, 1.12, 1.3, -0.1, -0.085, 0.01, 1), rgb("#cfcfcf"), mat=LEATHER, jitter=0.0)     # pocket
    for dx in (-0.06, 0.06):   # gloves
        p.add(blob((0.42 + dx, 1.56, -0.09), (0.07, 0.14, 0.04), 2), rgb("#d9d9d9"), mat=LEATHER, jitter=0.05)
    for k in range(3):     # rope coil hanging on the left peg
        coil = [(-0.42 + math.cos(TAU * i / 14) * (0.13 + k * 0.012), 1.6 + math.sin(TAU * i / 14) * 0.17, -0.07 - k * 0.022) for i in range(15)]
        p.add(tube(coil, 0.018, 6, False), C("rope"), mat=ROPE, jitter=0.03)
    return p


def build_hide_mat():
    """Rush mat: plaited straw-coloured rectangle with a darker bound edge (replaces pastel rugs in work rooms)."""
    p = Piece("rush_mat")
    w, d = 1.7, 1.1
    for i in range(11):
        x0 = -w / 2 + i * w / 11
        p.add(span_box(x0 + 0.004, x0 + w / 11 - 0.004, 0.0, 0.018, -d / 2, d / 2, 0.006, 1), rgb("#cdb27a" if i % 2 else "#b99b62"), mat=ROPE, jitter=0.06)
    for z in (-d / 2, d / 2):
        p.add(span_box(-w / 2 - 0.02, w / 2 + 0.02, 0.0, 0.026, z - 0.035, z + 0.035, 0.008, 1), rgb("#7a5a3c"), mat=ROPE, jitter=0.03)
    return p


def build_shop_door():
    """Village shop door leaf: the kit door (same hinge origin and size) without the cottage flower wreath."""
    import build_kit
    real = build_kit.blob
    build_kit.blob = lambda *a, **k: bmesh.new()       # the wreath is the only blob work in the kit door
    try:
        p = build_kit.build_door_leaf()
    finally:
        build_kit.blob = real
    p.name = "shop_door"
    # iron knocker plate + studs instead
    hw = hkit.OPEN_W / 2 - 0.025
    for (x, y) in ((0.2, 1.2), (0.2, 2.5), (2 * hw - 0.2, 2.5), (hw, 1.2)):
        p.add(blob((x, y, -0.05), (0.03, 0.03, 0.018), 1), C("iron"), mat=IRON, jitter=0.0)
    return p


def build_village_roof(n, style):
    """Straight-pitched village roof for the walk-in buildings: the kit roof builder with a plain gable profile (no bell-cast
    flare at the eaves), same shingle / thatch surfaces, tabs, barge boards, ridge and chimney."""
    import build_kit
    real = build_kit.roof_y
    y0 = hkit.WALL_H + 0.12
    build_kit.roof_y = lambda d, h, rise: y0 + rise * (1.0 - d / h)
    try:
        p = build_kit.build_roof(n, style)
    finally:
        build_kit.roof_y = real
    p.name = "roof_%d_village_%s" % (n, style)
    return p


def build_rug_woven(name, a, b, edge, w=2.6, d=1.6):
    """Flat-woven striped rug (rectangular) with a bound edge and tassel fringe on the short ends."""
    p = Piece(name)
    n = 13
    for i in range(n):
        x0 = -w / 2 + i * w / n
        col = a if i % 4 in (0, 1) else b
        if i in (0, n - 1): col = edge
        p.add(span_box(x0, x0 + w / n, 0.0, 0.016, -d / 2, d / 2, 0.0), rgb(col), mat=CLOTH, jitter=0.04)
        if 2 <= i <= n - 3 and i % 4 == 2:
            for k in range(5):   # little diamond motifs on the pale bands
                z = -d / 2 + (k + 0.5) * d / 5
                dm = rbox((w / n * 0.5, 0.004, w / n * 0.5), (x0 + w / n / 2, 0.018, z), 0.0, 1, rot=(0, 45, 0))
                p.add(dm, rgb(edge), mat=CLOTH, jitter=0.0)
    for sx in (-1, 1):
        for k in range(14):
            z = -d / 2 + (k + 0.5) * d / 14
            p.add(span_box(sx * w / 2 - (0.0 if sx > 0 else 0.1), sx * w / 2 + (0.1 if sx > 0 else 0.0), 0.0, 0.008, z - 0.03, z + 0.03, 0.0), rgb("#e9dcc0"), mat=CLOTH, jitter=0.08)
    return p


def build_porch():
    """Timber porch for a landmark door: two chamfered posts on stone pads with curved braces and a small pitched canopy
    (hs_roof, tinted with the building's roof colour). Wall at z = 0, reaches 1.7 m toward -Z, 3.0 m wide, door centred."""
    p = Piece("porch")
    for sx in (-1, 1):
        x = sx * 1.35
        p.add(rbox((0.5, 0.22, 0.5), (x, 0.11, -1.5), 0.05, 2), rgb("#e9dccb"), mat=HEARTH, jitter=0.05)
        p.add(span_box(x - 0.1, x + 0.1, 0.22, 3.25, -1.6, -1.4, 0.03, 2), W(), mat=DARK, uv="long", jitter=0.03)
        p.add(tube([(x, 2.5, -1.5), (x - sx * 0.25, 3.0, -1.5), (x - sx * 0.6, 3.2, -1.5)], 0.06, 6, True, flat=0.8), W(), mat=DARK, jitter=0.03)
        p.add(tube([(x, 2.5, -1.4), (x, 3.0, -1.0), (x, 3.2, -0.6)], 0.06, 6, True, flat=0.8), W(), mat=DARK, jitter=0.03)
        p.add(span_box(x - 0.09, x + 0.09, 3.2, 3.38, -1.7, 0.0, 0.03, 1), W(), mat=DARK, uv="long", jitter=0.03)
    p.add(span_box(-1.6, 1.6, 3.2, 3.38, -1.62, -1.42, 0.03, 1), W(), mat=DARK, uv="long", jitter=0.03)
    # gable truss + canopy slopes (ridge runs out from the wall)
    front = prism([(-1.55, 3.38), (1.55, 3.38), (0.0, 4.5)], -1.58, -1.5)
    p.add(front, rgb("#ffffff"), mat="hs_plaster", jitter=0.0)
    p.add(span_box(-0.06, 0.06, 3.38, 4.45, -1.62, -1.56, 0.015, 1), W(), mat=DARK, uv="long", jitter=0.03)
    for sx in (-1, 1):
        slope = bmesh.new()
        uvl = slope.loops.layers.uv.new("UVMap")
        e0, e1 = (sx * 1.95, 3.1), (0.0, 4.6)
        L = math.hypot(e1[0] - e0[0], e1[1] - e0[1])
        vs = [slope.verts.new((e0[0], e0[1], -1.95)), slope.verts.new((e0[0], e0[1], 0.0)), slope.verts.new((e1[0], e1[1], 0.0)), slope.verts.new((e1[0], e1[1], -1.95))]
        f = slope.faces.new(vs if sx < 0 else list(reversed(vs)))
        for lp in f.loops:
            lp[uvl].uv = (lp.vert.co.z, 0.0 if abs(lp.vert.co.y - e0[1]) < 1e-4 else L)
        bmesh.ops.solidify(slope, geom=slope.faces[:], thickness=0.1)
        bmesh.ops.recalc_face_normals(slope, faces=slope.faces[:])
        p.add(slope, [1.0, 1.0, 1.0, 0.0], mat="hs_roof", jitter=0.0, uv="src", sharp=50)
        p.add(beam((sx * 1.95, 3.08, -1.97), (0.0, 4.58, -1.97), 0.07, 0.16, 0.02), W(), mat=DARK, jitter=0.03)
    p.add(tube([(0, 4.64, -1.98), (0, 4.64, 0.0)], 0.07, 8, True), W(), mat=DARK, jitter=0.03)
    return p


def build_awning():
    """Shop-front awning over one window: striped canvas on an iron frame with a scalloped valance. Wall at z = 0, reaches
    1.2 m toward -Z, 1.9 m wide, fixed at 2.95 m. Stripes alternate two vertex-colour bands: Godot recolours the cloth by
    which band a stripe belongs to (red channel 1 = main colour, 0 = second colour)."""
    p = Piece("awning")
    w, d, y0, y1 = 1.9, 1.2, 2.3, 2.95
    n = 8
    cv = p.child("Canvas")
    for i in range(n):
        x0 = -w / 2 + i * w / n
        col = Col([1.0, 1.0, 1.0, 0.0]) if i % 2 == 0 else Col([0.0, 0.0, 0.0, 0.0])
        strip = bmesh.new()
        vs = [strip.verts.new((x0, y1, 0.0)), strip.verts.new((x0 + w / n, y1, 0.0)), strip.verts.new((x0 + w / n, y0, -d)), strip.verts.new((x0, y0, -d))]
        strip.faces.new(vs)
        bmesh.ops.solidify(strip, geom=strip.faces[:], thickness=0.02)
        bmesh.ops.recalc_face_normals(strip, faces=strip.faces[:])
        cv.add(strip, col, mat=PAINT, jitter=0.0)
        cv.add(span_box(x0, x0 + w / n, y0 - 0.2, y0, -d - 0.012, -d + 0.012, 0.0), col, mat=PAINT, jitter=0.0)
        cv.add(cyl((x0 + w / n / 2, y0 - 0.2, -d - 0.012), (x0 + w / n / 2, y0 - 0.2, -d + 0.012), w / n / 2, segs=10), col, mat=PAINT, jitter=0.0)
    for sx in (-1, 1):
        p.add(cyl((sx * w / 2, y1, 0.0), (sx * w / 2, y0, -d), 0.014, segs=6), C("iron"), mat=IRON, jitter=0.0)
        p.add(cyl((sx * w / 2, y0 - 0.5, 0.0), (sx * w / 2, y0, -d), 0.012, segs=6), C("iron"), mat=IRON, jitter=0.0)
    p.add(cyl((-w / 2, y0, -d), (w / 2, y0, -d), 0.014, segs=6), C("iron"), mat=IRON, jitter=0.0)
    return p


def all_jobs():
    return {
        "forge": build_forge, "anvil": build_anvil, "bellows": build_bellows, "quench_trough": build_quench,
        "tool_rack": build_tool_rack, "coal_bin": build_coal_bin, "workbench_smith": build_workbench, "ore_crates": build_ore_crates,
        "counter_smith": lambda: build_counter("counter_smith", 2.4, "ledger"),
        "counter_shop": lambda: build_counter("counter_shop", 3.0, "shop"),
        "counter_pass": lambda: build_counter("counter_pass", 2.4, "pass"),
        "counter_tailor": lambda: build_counter("counter_tailor", 2.2, "tailor"),
        "bar": build_bar, "backbar": build_backbar,
        "trestle_table": lambda: build_trestle_table("trestle_table", 2.2, True, 1),
        "trestle_table_b": lambda: build_trestle_table("trestle_table_b", 2.2, True, 4),
        "bench": build_bench, "stool": build_stool, "dice_table": build_dice_table, "stage": build_stage,
        "chandelier": build_chandelier, "lantern": build_lantern, "cask_stack": build_cask_stack,
        "range": build_range, "prep_table": build_prep_table, "pantry_shelf": build_pantry, "pot_rack": build_pot_rack,
        "sink": build_sink, "dining_table": build_dining_table, "sideboard": build_sideboard,
        "goods_shelf": lambda: build_goods_shelf("goods_shelf", 5, "goods"),
        "goods_shelf_b": lambda: build_goods_shelf("goods_shelf_b", 11, "goods"),
        "seed_rack": lambda: build_goods_shelf("seed_rack", 7, "seeds"),
        "fabric_shelf": lambda: build_goods_shelf("fabric_shelf", 9, "fabric"),
        "sack_pile": build_sack_pile, "produce_stand": build_produce_stand,
        "mirror": build_mirror, "mannequin": lambda: build_mannequin("mannequin", "#6f9ec0", "#f1e4c4"),
        "mannequin_b": lambda: build_mannequin("mannequin_b", "#d98aa0", "#fff6ea"),
        "sewing_table": build_sewing_table, "changing_screen": build_screen, "hat_stand": build_hat_stand,
        "hanging_sign": build_hanging_sign, "easel_sign": build_soon_sign,
        "jetty_seg": lambda: build_jetty(False), "jetty_corner": lambda: build_jetty(True),
        "forge_floor": build_forge_floor, "smithy_chimney": build_smithy_chimney, "grindstone": build_grindstone,
        "ingot_stack": build_ingot_stack, "bucket": lambda: build_bucket("bucket", True), "bucket_empty": lambda: build_bucket("bucket_empty", False),
        "apron_peg": build_apron_peg, "rush_mat": build_hide_mat, "shop_door": build_shop_door,
        "roof_3_village_shingle": lambda: build_village_roof(3, "shingle"), "roof_5_village_shingle": lambda: build_village_roof(5, "shingle"),
        "roof_10_village_shingle": lambda: build_village_roof(10, "shingle"), "roof_10_village_thatch": lambda: build_village_roof(10, "thatch"),
        "roof_5_village_thatch": lambda: build_village_roof(5, "thatch"),
        "rug_tavern": lambda: build_rug_woven("rug_tavern", "#8e3b32", "#c9a25a", "#3a2a28", 3.0, 1.8),
        "rug_store": lambda: build_rug_woven("rug_store", "#3f7f86", "#f1e4c4", "#c9744a", 2.4, 1.5),
        "rug_kitchen": lambda: build_rug_woven("rug_kitchen", "#f1e6d0", "#7fb3ad", "#5b84a8", 2.0, 0.9),
        "porch": build_porch, "awning": build_awning,
    }


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for name, fn in all_jobs().items():
        if want and name not in want:
            continue
        export(fn(), name)
