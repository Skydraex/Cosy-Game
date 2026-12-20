"""Rocks and ore nodes: stone, copper, iron, gold, crystal, starstone (+ _depleted rubble).
Run:  source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_rocks.py
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *
from mathutils.bvhtree import BVHTree


def surface_hit(bvh, center, d):
    """Point + normal on the rock surface in direction d from center."""
    d = Vector(d).normalized()
    start = Vector(center) + d * 5.0
    hit = bvh.ray_cast(start, -d, 10.0)
    if hit[0] is None:
        return Vector(center) + d, d
    return hit[0], hit[1]


def rock_body(a, mat, seed, size=1.0, extra=2):
    rnd = random.Random(seed)
    main = chunk_rock(0.95 * size, loc=(0, 0, 0), scale=(1.25, 1.05, 0.95), seed=seed, cuts=9, sink=0.22)
    a.add(main, mat, sharp=35)
    parts = [main]
    for k in range(extra):
        ang = rnd.uniform(0, 2 * math.pi) if k else 2.2
        r = rnd.uniform(0.38, 0.55) * size
        loc = (math.cos(ang) * 0.95 * size, math.sin(ang) * 0.8 * size, 0)
        b = chunk_rock(r, loc=loc, scale=(1.1, 1.0, 0.85), seed=seed + 10 + k, cuts=7, sink=0.25)
        a.add(b, mat, sharp=35)
        parts.append(b)
    big = merge(*parts)
    return BVHTree.FromBMesh(big)


def place_on(a, bvh, n, maker, mat, seed, zmin=0.15, spread=1.0, center=(0, 0, 0.45), sharp=None):
    rnd = random.Random(seed)
    for k in range(n):
        ang = rnd.uniform(0, 2 * math.pi)
        el = rnd.uniform(zmin, 1.0)
        d = Vector((math.cos(ang) * (1 - el * el) ** 0.5 * spread, math.sin(ang) * (1 - el * el) ** 0.5 * spread, el))
        p, nrm = surface_hit(bvh, center, d)
        a.add(maker(p, nrm, rnd, k), mat, sharp=sharp)


def nugget(p, nrm, rnd, k, size=0.16, amp=0.35, sub=1):
    s = size * rnd.uniform(0.7, 1.3)
    bm = blob(s, loc=(0, 0, 0), scale=(1.2, 1.0, 0.7), sub=sub, amp=amp, seed=k * 7 + 1)
    rot = nrm.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p - nrm * s * 0.1) @ rot, verts=bm.verts)
    return bm


def crystal_on(p, nrm, rnd, k, h=(0.5, 0.95), r=(0.09, 0.16)):
    hh = rnd.uniform(*h)
    rr = rnd.uniform(*r)
    bm = crystal(hh, rr, sides=6, tip=0.3)
    tilt = Euler((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 6.28))).to_matrix().to_4x4()
    rot = nrm.lerp(Vector((0, 0, 1)), 0.4).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p - nrm * rr) @ rot @ tilt, verts=bm.verts)
    return bm


def vein(a, bvh, mat, seed, n=3, center=(0, 0, 0.45)):
    """Shallow raised streaks following the surface."""
    rnd = random.Random(seed)
    for k in range(n):
        ang0 = rnd.uniform(0, 2 * math.pi)
        el0 = rnd.uniform(0.15, 0.5)
        pts = []
        for i in range(7):
            ang = ang0 + i * 0.13
            el = el0 + i * 0.07 + 0.05 * math.sin(i * 1.7 + k)
            d = Vector((math.cos(ang) * (1 - el * el) ** 0.5, math.sin(ang) * (1 - el * el) ** 0.5, el))
            p, nrm = surface_hit(bvh, center, d)
            pts.append(p + nrm * 0.01)
        rad = [0.03, 0.08, 0.11, 0.11, 0.1, 0.07, 0.025]
        a.add(tube(pts, rad, sides=6), mat, sharp=None)


def make_rock(kind):
    seed = {"stone": 1, "copper": 2, "iron": 3, "gold": 4, "crystal": 5, "starstone": 6}[kind]
    rock_mat = {"stone": "stone", "copper": "rock_copper", "iron": "rock_iron", "gold": "rock_gold",
                "crystal": "rock_crystal", "starstone": "rock_starstone"}[kind]
    a = Asset(kind, seed)
    a.ao_height = 0.5
    bvh = rock_body(a, rock_mat, seed * 13, size=1.0 if kind != "crystal" else 0.9, extra=2)
    if kind == "copper":
        vein(a, bvh, "ore_copper", 5, 4)
        place_on(a, bvh, 12, lambda p, n, r, k: nugget(p, n, r, k, 0.22, 0.3), "ore_copper", 7)
    elif kind == "iron":
        vein(a, bvh, "ore_iron_rust", 6, 2)
        place_on(a, bvh, 11, lambda p, n, r, k: nugget(p, n, r, k, 0.26, 0.5, sub=1), "ore_iron", 8)
        place_on(a, bvh, 4, lambda p, n, r, k: nugget(p, n, r, k, 0.09, 0.3), "ore_iron_rust", 9)
    elif kind == "gold":
        vein(a, bvh, "ore_gold", 7, 4)
        place_on(a, bvh, 13, lambda p, n, r, k: nugget(p, n, r, k, 0.22, 0.25, sub=2), "ore_gold", 10)
    elif kind == "crystal":
        place_on(a, bvh, 7, lambda p, n, r, k: crystal_on(p, n, r, k, (0.55, 1.15), (0.1, 0.18)), "crystal_glow", 11,
                 zmin=0.45, sharp=30)
        place_on(a, bvh, 5, lambda p, n, r, k: crystal_on(p, n, r, k, (0.25, 0.45), (0.05, 0.09)), "crystal_pink_glow", 12,
                 zmin=0.1, sharp=30)
    elif kind == "starstone":
        place_on(a, bvh, 9, lambda p, n, r, k: crystal_on(p, n, r, k, (0.45, 1.0), (0.08, 0.15)), "starstone_glow", 13,
                 zmin=0.3, sharp=30)
        place_on(a, bvh, 8, lambda p, n, r, k: nugget(p, n, r, k, 0.06, 0.2), "star_glow", 14, zmin=0.05)
    a.export("rocks")
    # ---- depleted rubble
    a = Asset(kind + "_depleted", seed + 50)
    a.ao_height = 0.3
    rnd = random.Random(seed)
    a.add(chunk_rock(0.42, loc=(0.1, -0.05, 0), scale=(1.3, 1.1, 0.6), seed=seed + 3, cuts=6, sink=0.3), rock_mat, sharp=35)
    for k in range(7):
        ang = 2 * math.pi * k / 7 + rnd.uniform(-0.3, 0.3)
        r = rnd.uniform(0.55, 0.95)
        a.add(chunk_rock(rnd.uniform(0.12, 0.24), loc=(math.cos(ang) * r, math.sin(ang) * r, 0), scale=(1.2, 1.0, 0.7),
                         seed=seed * 10 + k, cuts=5, sink=0.3, bev=0.04, sub=2), rock_mat, sharp=35)
    # a few dull flecks so you can tell what was mined
    fleck = {"copper": "ore_copper", "iron": "ore_iron", "gold": "ore_gold", "crystal": "rock_crystal",
             "starstone": "rock_starstone"}.get(kind)
    if fleck:
        for k in range(3):
            ang = rnd.uniform(0, 2 * math.pi)
            a.add(blob(0.05, loc=(math.cos(ang) * 0.5, math.sin(ang) * 0.5, 0.03), scale=(1.2, 1, 0.6), sub=1, seed=k),
                  fleck, sharp=None)
    a.export("rocks")


if __name__ == "__main__":
    kinds = [k for k in sys.argv[1:]] or ["stone", "copper", "iron", "gold", "crystal", "starstone"]
    for k in kinds:
        reset()
        make_rock(k)
