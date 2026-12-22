"""Terrain kit (ENV_BRIEF §5): modular cliffs (soft painted planes), boulders in three sizes, stone steps, retaining wall,
plaza edge stones, and grass clump meshes L0/L1/L2 for World's blade shader (UV.y = 0 at the root, 1 at the tip).
Run: source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_terrain.py [name...]"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
from gen_plaza import A, ring_stones

ROCK = "rock_cliff"      # -> Lookdev stone shader + the library `rock` set (world triplanar, soft painted strata)


def boulders():
    for name, r, extra in (("boulder_s", 0.32, 1), ("boulder_m", 0.85, 2), ("boulder_l", 1.9, 3)):
        a = A(name, 700 + int(r * 10), ao=r * 0.6)
        rnd = random.Random(int(r * 100))
        a.add(chunk_rock(r, scale=(1.25, 1.05, 0.9), seed=int(r * 37), cuts=9, sink=0.22, sub=2 if r < 0.5 else 3), ROCK, sharp=35)
        for k in range(extra):
            ang = 2.2 + k * 2.3
            a.add(chunk_rock(r * rnd.uniform(0.4, 0.55), loc=(math.cos(ang) * r * 1.0, math.sin(ang) * r * 0.85, 0),
                             scale=(1.1, 1.0, 0.85), seed=int(r * 50) + k, cuts=7, sink=0.25), ROCK, sharp=35)
        if r > 0.5:
            a.add(blob(r * 0.5, loc=(0.1 * r, 0, r * 1.3), scale=(1.4, 1.2, 0.25), sub=2, amp=0.3, seed=3), "moss", sharp=None)
        a.export("rocks")


def cliffs():
    """Wall pieces: front faces -Y in Blender... origin at base centre, the back (+Y) is flat-ish and meant to be buried.
    cliff_a 8 x 6 m, cliff_b 10 x 9 m, cliff_c 12 x 12 m, cliff_corner (outer corner, 7 m), cliff_cap (ledge stones)."""
    for name, W, H, seed in (("cliff_a", 8.0, 6.0, 801), ("cliff_b", 10.0, 9.0, 802), ("cliff_c", 12.0, 12.0, 803)):
        a = A(name, seed, ao=1.2)
        rnd = random.Random(seed)
        z = 0.0
        row = 0
        while z < H - 0.5:
            rh = rnd.uniform(2.4, 3.4)
            n = max(2, int(W / rnd.uniform(3.0, 4.2)))
            for i in range(n):
                cx = -W / 2 + W * (i + 0.5 + (0.25 if row % 2 else -0.1)) / n + rnd.uniform(-0.3, 0.3)
                r = W / n * rnd.uniform(0.62, 0.78)
                step = 0.35 * row + rnd.uniform(-0.2, 0.3)             # each course steps back: reads as strata, climb-proof
                bm = chunk_rock(r, loc=(cx, step, z), scale=(1.15, 0.8, rh / (2 * r) * 1.25), seed=seed * 7 + row * 13 + i,
                                cuts=10, cut_depth=(0.62, 0.86), bev=0.1, sink=0.12, sub=3)
                a.add(bm, ROCK, sharp=35, tint=tuple([1 + rnd.uniform(-0.07, 0.05)] * 3))
            z += rh * 0.78
            row += 1
        for k in range(int(W / 3)):                                     # grassy/mossy caps on the top ledge
            a.add(blob(1.3, loc=(-W / 2 + 1.5 + k * 3.0 + rnd.uniform(-0.4, 0.4), 0.35 * row + 0.2, H - 0.1), scale=(1.5, 1.0, 0.22),
                       sub=2, amp=0.25, seed=k + seed), "moss", sharp=None)
        a.export("rocks")
    a = A("cliff_corner", 804, ao=1.2)
    rnd = random.Random(804)
    for row in range(3):
        for i in range(4):
            ang = math.radians(-10 + i * 37 + row * 12)
            rr = 2.6 - 0.35 * row
            a.add(chunk_rock(1.6, loc=(math.cos(ang) * rr, math.sin(ang) * rr, row * 2.2), scale=(1.1, 1.0, 0.95), seed=804 + row * 5 + i,
                             cuts=10, cut_depth=(0.62, 0.86), bev=0.1, sink=0.12), ROCK, sharp=35, tint=tuple([1 + rnd.uniform(-0.07, 0.05)] * 3))
    a.export("rocks")


def stonework():
    # steps: 3 m wide, 5 risers of 0.17 m, treads 0.36 m (ENV_BRIEF: where ground levels meet)
    a = A("stone_steps", 810, ao=0.4)
    rnd = random.Random(810)
    for k in range(5):
        for j in range(3):
            w = 1.0 + rnd.uniform(-0.04, 0.04)
            a.add(rbox(w - 0.02, 0.42, 0.17 * (k + 1), bev=0.035, loc=(-1.0 + j * 1.0, k * 0.36, 0.085 * (k + 1))), "stone_block",
                  tint=tuple([1 + rnd.uniform(-0.07, 0.05)] * 3))
    for sx in (-1, 1):
        a.add(rbox(0.36, 2.0, 1.0, bev=0.06, loc=(sx * 1.7, 0.75, 0.5)), "fieldstone")
        a.add(rbox(0.46, 2.1, 0.12, bev=0.04, loc=(sx * 1.7, 0.75, 1.05)), "stone_cream")
    a.export("decor")
    # retaining wall: 4 m x 1.4 m, tiles along X
    a = A("retaining_wall", 811, ao=0.5)
    a.add(rbox(4.0, 0.7, 1.3, bev=0.06, loc=(0, 0, 0.65)), "fieldstone")
    for i in range(6):
        a.add(rbox(4.0 / 6 - 0.02, 0.84, 0.14, bev=0.04, loc=(-2 + (i + 0.5) * 4.0 / 6, 0, 1.36)), "stone_cream",
              tint=tuple([1 + rnd.uniform(-0.07, 0.05)] * 3))
    a.export("decor")
    # low sit-on wall 3 m x 0.5 m
    a = A("low_wall", 812, ao=0.3)
    a.add(rbox(3.0, 0.5, 0.42, bev=0.05, loc=(0, 0, 0.21)), "fieldstone")
    for i in range(5):
        a.add(rbox(0.58, 0.62, 0.1, bev=0.035, loc=(-1.5 + (i + 0.5) * 0.6, 0, 0.46)), "stone_cream", tint=tuple([1 + rnd.uniform(-0.07, 0.05)] * 3))
    a.export("decor")
    # plaza edge: a 3 m arc of kerb stones for a radius-12 plaza (repeat every 14.3 degrees), plus a straight 3 m kerb
    a = A("plaza_kerb_arc", 813, ao=0.2)
    rnd = random.Random(813)
    for i in range(6):
        ang = math.radians(-7.15 + (i + 0.5) * 14.3 / 6)
        bm = rbox(0.47, 0.32, 0.16, bev=0.04, loc=(0, 0, 0.06))
        xf(bm, rot=(0, 0, math.degrees(ang)), loc=(math.sin(ang) * 12.0, 12.0 - math.cos(ang) * 12.0, 0))
        a.add(bm, "stone_block", tint=tuple([1 + rnd.uniform(-0.08, 0.05)] * 3))
    a.export("decor")
    a = A("plaza_kerb", 814, ao=0.2)
    for i in range(6):
        a.add(rbox(0.48, 0.32, 0.16, bev=0.04, loc=(-1.5 + (i + 0.5) * 0.5, 0, 0.06)), "stone_block", tint=tuple([1 + rnd.uniform(-0.08, 0.05)] * 3))
    a.export("decor")


def blade(base, yaw, h, w, lean, segs):
    """One tapered grass blade, bending away from the clump. UV: x across, y = height 0..1 (World's blade shader)."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    bm.faces.layers.int.new("lockuv")
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    side = Vector((-math.sin(yaw), math.cos(yaw), 0))
    rows = []
    for k in range(segs + 1):
        t = k / segs
        c = Vector(base) + d * (lean * t * t) + Vector((0, 0, h * t * (1 - 0.18 * t * lean / max(h, 0.01))))
        ww = w * (1 - t) ** 0.7 * 0.5
        if k == segs:
            rows.append((bm.verts.new(c), None, t))
        else:
            rows.append((bm.verts.new(c - side * ww), bm.verts.new(c + side * ww), t))
    for k in range(segs):
        l0, r0, t0 = rows[k]
        l1, r1, t1 = rows[k + 1]
        if r1 is None:
            f = bm.faces.new((l0, r0, l1))
            uvs = ((0, t0), (1, t0), (0.5, 1.0))
        else:
            f = bm.faces.new((l0, r0, r1, l1))
            uvs = ((0, t0), (1, t0), (1, t1), (0, t1))
        for l, uv in zip(f.loops, uvs):
            l[uvl].uv = uv
    return bm


def grass():
    """Dense soft clumps. L0 near (28 blades, 3 segments), L1 mid (12 blades, 2 segments), L2 far (5 wide blades, 1 segment).
    Same footprint (0.9 m) so World can swap by distance. Vertex colour: darker roots, lighter tips, slight per-blade tone."""
    for name, n, segs, wmul in (("grass_clump_l0", 28, 3, 1.0), ("grass_clump_l1", 12, 2, 1.7), ("grass_clump_l2", 5, 1, 3.2)):
        a = A(name, 820, ao=0.0)
        a.tint_jitter = 0.0
        rnd = random.Random(820)
        for i in range(n):
            rr = 0.42 * math.sqrt(rnd.random())
            ang = rnd.uniform(0, 6.283)
            h = rnd.uniform(0.28, 0.5) * (1.0 - 0.35 * rr / 0.42)
            yaw = ang + rnd.uniform(-0.8, 0.8)
            tone = rnd.uniform(0.86, 1.06)
            bm = blade((math.cos(ang) * rr, math.sin(ang) * rr, 0), yaw, h, 0.055 * wmul, rnd.uniform(0.08, 0.26), segs)
            a.add(bm, "grass_tuft", obj="Grass", sharp=None, tint=(tone, tone, tone * 0.96))
        a.export("decor")
    # a taller seeded tuft and a broad-leaf ground cover for variety
    a = A("grass_clump_tall", 821, ao=0.0)
    rnd = random.Random(821)
    for i in range(16):
        ang = rnd.uniform(0, 6.283)
        rr = 0.2 * math.sqrt(rnd.random())
        tone = rnd.uniform(0.86, 1.06)
        a.add(blade((math.cos(ang) * rr, math.sin(ang) * rr, 0), ang + rnd.uniform(-0.6, 0.6), rnd.uniform(0.6, 0.95), 0.06, rnd.uniform(0.15, 0.4), 3),
              "grass_tuft", obj="Grass", sharp=None, tint=(tone, tone, tone * 0.94))
    a.export("decor")


ALL = {"boulders": boulders, "cliffs": cliffs, "stonework": stonework, "grass": grass}

if __name__ == "__main__":
    want = [x for x in sys.argv[1:] if x in ALL] or list(ALL)
    for w in want:
        reset()
        ALL[w]()
