"""Trees: birch, oak, maple, elder, starwood (+ stump/fallen) and decorative blossom, willow, fir.
Run:  source /home/claude/tools/bpyenv/bin/activate && python tools/envart/gen_trees.py [species...]
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from envlib import *


# ---------------------------------------------------------------------------------- trunk helpers
def spine(height, bend=(0.0, 0.0), n=12, wiggle=0.15, seed=0, start=-0.3):
    pts = []
    for i in range(n):
        t = i / (n - 1)
        z = start + (height - start) * t
        x = bend[0] * t * t + wiggle * noise.noise(Vector((t * 2.5, seed * 1.7, 0.3)))
        y = bend[1] * t * t + wiggle * noise.noise(Vector((seed * 2.3, t * 2.5, 0.7)))
        pts.append(Vector((x, y, z)))
    return pts


def trunk_radii(n, r0, r1, flare=0.6, flare_pow=5):
    return [(r0 + (r1 - r0) * (i / (n - 1))) * (1 + flare * (1 - i / (n - 1)) ** flare_pow) for i in range(n)]


def add_roots(a, mat, r0, count=5, length=1.2, seed=0, rr=0.45, height=0.7):
    rnd = random.Random(seed)
    for k in range(count):
        ang = 2 * math.pi * k / count + rnd.uniform(-0.35, 0.35)
        L = length * rnd.uniform(0.75, 1.15)
        d = Vector((math.cos(ang), math.sin(ang), 0))
        pts = [d * r0 * 0.2 + Vector((0, 0, height)), d * (r0 * 0.8) + Vector((0, 0, height * 0.45)),
               d * (r0 + L * 0.5) + Vector((0, 0, 0.06)), d * (r0 + L) + Vector((0, 0, -0.3))]
        rad = [r0 * rr, r0 * rr * 0.85, r0 * rr * 0.6, r0 * rr * 0.38]
        a.add(subsurf(tube(pts, rad, sides=8, uv=True), 1), mat)


def add_branch(a, mat, p0, p1, r0, r1, bend=(0, 0, 0.4), seed=0, sides=8, obj="Body"):
    pts = curve_pts(p0, p1, bend, n=7, noise_amp=0.12, seed=seed)
    rad = [r0 + (r1 - r0) * i / 6 for i in range(7)]
    a.add(tube(pts, rad, sides=sides, uv=True), mat, obj=obj)


# leaves_atlas.png (Materials): 4x2 cells, row0 oak, maple, birch, elder; row1 starwood, blossom, generic, autumn
ATLAS_CELL = {"leaf_fir": (3, 0), "leaf_willow": (3, 0), "leaf_autumn": (3, 1), "leaf_generic": (2, 1), "leaf_oak": (0, 0), "leaf_maple": (1, 0), "leaf_birch": (2, 0), "leaf_elder": (3, 0), "leaf_star": (0, 1),
              "leaf_blossom": (1, 1), "petal_white": (1, 1), "leaf_maple_b": (3, 1)}


CORE = {"leaf_fir": "leafcore_fir", "leaf_autumn": "leafcore_autumn", "leaf_willow": "leafcore_willow", "leaf_maple": "leafcore_maple", "leaf_maple_b": "leafcore_maple", "leaf_blossom": "leafcore_blossom",
        "petal_white": "leafcore_blossom", "leaf_star": "leafcore_star", "leaf_birch": "leafcore_birch"}


def core_mat(m):
    """Dark, cool inner-volume material (explicit colour: vertex-colour darkening is weaker in Godot's linear space)."""
    return CORE.get(m, "leafcore")


def leaf_card(p, d, s, cell, rnd):
    """One alpha-cut leaf-cluster card (quad) facing outward along d, UVs into the atlas cell."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    bm.faces.layers.int.new("lockuv")
    vs = [bm.verts.new((x * s, y * s, 0)) for x, y in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5))]
    f = bm.faces.new(vs)
    cu, cv = cell
    u0, u1 = cu / 4 + 0.004, (cu + 1) / 4 - 0.004
    v1, v0 = 1 - cv / 2 - 0.008, 1 - (cv + 1) / 2 + 0.008
    for l, (uu, vv) in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
        l[uvl].uv = (uu, vv)
    R = d.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Rotation(rnd.uniform(0, 6.28), 4, "Z") \
        @ Matrix.Rotation(math.radians(rnd.uniform(15, 45)), 4, "X")
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p) @ R, verts=bm.verts)
    return bm


def strip_card(p, w, h, cell, rnd, yaw):
    """Narrow hanging leaf card: a vertical strip from the middle of an atlas cell (long drooping leaves)."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    bm.faces.layers.int.new("lockuv")
    vs = [bm.verts.new((x * w, 0, y * h)) for x, y in ((-0.5, -1.0), (0.5, -1.0), (0.5, 0.0), (-0.5, 0.0))]
    f = bm.faces.new(vs)
    cu, cv = cell
    uc = cu / 4 + 0.125 + rnd.uniform(-0.03, 0.03)
    u0, u1 = uc - 0.04, uc + 0.04
    v1, v0 = 1 - cv / 2 - 0.02, 1 - (cv + 1) / 2 + 0.25
    for l, (uu, vv) in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
        l[uvl].uv = (uu, vv)
    R = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(math.radians(rnd.uniform(-12, 12)), 4, "X")
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p) @ R, verts=bm.verts)
    return bm


def add_leaves(a, center, radii, mats, count, size, seed=0, obj="Canopy", weights=None, bvh=None):
    """Small flat leaf tufts on the canopy surface, tilted outwards: breaks the silhouette into a leafy edge."""
    rnd = random.Random(seed + 777)
    c = Vector(center)
    for i in range(count):
        el = rnd.uniform(-0.45, 1.0)
        az = rnd.uniform(0, 2 * math.pi)
        d = Vector((math.cos(az) * (1 - el * el) ** 0.5, math.sin(az) * (1 - el * el) ** 0.5, el))
        p = c + Vector((d.x * radii[0], d.y * radii[1], d.z * radii[2])) * rnd.uniform(0.9, 1.04)
        if bvh is not None:
            start = c + d * (max(radii) * 3.0)
            hit = bvh.ray_cast(start, -d, max(radii) * 3.0)
            if hit[0] is not None:
                p = hit[0] - d * size * 0.15
                d = (d * 0.5 + hit[1] * 0.5).normalized()
        m = rnd.choices(mats, weights=weights)[0] if weights else mats[i % len(mats)]
        s = size * rnd.uniform(0.75, 1.25)
        cell = ATLAS_CELL.get(m, (2, 1))
        bm = leaf_card(p + d * s * 0.22, d, s, cell, rnd)
        j = rnd.uniform(-0.06, 0.06)
        a.add(bm, "leafcard", obj=obj, sharp=None, tint=(1 + j, 1 + j * 0.8, 1 + j * 0.4))


def add_canopy(a, center, radii, mats, n=16, blob_r=(0.45, 0.7), seed=0, amp=0.18, shell=0.75, blend=0.85,
               obj="Canopy", flat_bottom=0.35, sub=2, weights=None, leaves=None, leaf_size=None, density=1.0,
               core=0.45, inner=0.6, card_scale=1.0, base_tint=(1, 1, 1), min_cards=10, reach=1.0):
    """Painted-leaf crown (DESIGN v4 / refs): n CLUMPS on an ellipsoid shell, each a dense cluster of alpha-cut
    leaf cards from the leaves atlas around a small dark core, plus a dark inner volume that fills the gaps.
    Inner cards are darker, outer/top cards lighter, so each clump reads as a soft painted ball of leaves."""
    rnd = random.Random(seed)
    cx, cy, cz = center
    rx, ry, rz = radii
    C = Vector(center)
    for i in range(n):
        k = (i + 0.5) / n
        z = 1 - 2 * k * (1 - flat_bottom * 0.5)
        z = max(-0.65, min(1.0, z))
        rr = math.sqrt(max(0.0, 1 - z * z))
        ang = i * 2.39996 + rnd.uniform(-0.3, 0.3)
        sh = rnd.uniform(shell, 1.0) * 0.9
        pos = Vector((cx + math.cos(ang) * rr * rx * sh, cy + math.sin(ang) * rr * ry * sh, cz + z * rz * sh))
        br = rnd.uniform(*blob_r) * min(rx, ry, rz) * 1.15
        m = rnd.choices(mats, weights=weights)[0] if weights else mats[i % len(mats)]
        cell = ATLAS_CELL.get(m, (2, 1))
        # dark core
        if core > 0:
            a.add(blob(br * core, loc=pos, sub=min(sub, 2), amp=0.2, seed=seed * 31 + i), core_mat(m), obj=obj, sharp=None, tint=(1, 1, 1))
        out_c = (pos - C).normalized() if (pos - C).length > 1e-3 else Vector((0, 0, 1))
        ncards = max(min_cards, int(34 * density * (br / 0.8) ** 2))
        for c in range(ncards):
            el = rnd.uniform(-0.55, 1.0)
            az = rnd.uniform(0, 2 * math.pi)
            dlocal = Vector((math.cos(az) * (1 - el * el) ** 0.5, math.sin(az) * (1 - el * el) ** 0.5, el))
            rd = rnd.random() ** 0.55
            p = pos + dlocal * br * (0.22 + 0.8 * rd * reach)
            facing = (dlocal * 0.55 + out_c * 0.45).normalized()
            s_ = br * rnd.uniform(0.62, 0.95) * card_scale * (1.0 - (1.0 - reach) * rd)   # outer cards shrink with reach
            bm = leaf_card(p, facing, s_, cell, rnd)
            top = max(0.0, min(1.0, (p.z - (cz - rz)) / (2 * rz)))
            # broad light/shadow masses: sunlit top/outer cards lighter + warmer, under/inner darker + cooler
            lit = max(0.0, min(1.0, 0.55 * top + 0.45 * rd + 0.25 * max(0.0, dlocal.z)))
            # three clear tones (AD round 28): deep inner/underside, mid, sunlit warm-yellow top
            tone = 0.0 if lit < 0.36 else (0.5 if lit < 0.68 else 1.0)
            lit = 0.45 * lit + 0.55 * tone
            v = 0.5 + 0.56 * lit + rnd.uniform(-0.03, 0.03)
            warm = (lit - 0.45) * 1.6
            a.add(bm, "leafcard", obj=obj, sharp=None, tint=(v * (1 + 0.09 * warm) * base_tint[0], v * base_tint[1],
                                                           v * (1 - 0.14 * warm) * base_tint[2]))
    # dark inner volume so no sky shows through the crown
    if inner > 0:
        a.add(blob(1.0, loc=center, scale=(rx * inner, ry * inner, rz * inner * 0.95), sub=sub, amp=0.1, seed=seed + 99),
              core_mat(mats[0]), obj=obj, sharp=None, tint=(0.9, 0.9, 0.9))


def bark_set(a, pts, radii, mat, sides=14, sub=True):
    bm = tube(pts, radii, sides=sides, uv=True)
    if sub:
        bm = subsurf(bm, 1)
    a.add(bm, mat)


def stump_and_fallen(species, bark, r_cut, cut_h, log_len, log_r_end, root_mat=None, roots=5, root_len=1.0,
                     seed=0, extra=None, leaf_mats=None):
    # ---- stump
    a = Asset(species + "_stump", seed)
    pts = spine(cut_h, (0, 0), n=5, wiggle=0.03, seed=seed, start=-0.25)
    rad = trunk_radii(5, r_cut * 1.05, r_cut, 0.35, 3)
    bark_set(a, pts, rad, bark)
    top = pts[-1]
    a.add(cyl(r_cut * 0.93, r_cut * 0.9, 0.05, 20, loc=(top.x, top.y, top.z - 0.02), bev=0.015), "log_end")
    for k, rr in enumerate((0.3, 0.55, 0.78)):
        a.add(torus(r_cut * rr, 0.012, 24, 4, loc=(top.x, top.y, top.z + 0.03)), "log_ring")
    add_roots(a, root_mat or bark, r_cut, roots, root_len, seed)
    if extra:
        extra(a, "stump")
    a.export("trees")
    # ---- fallen trunk: lies along +X from the cut, origin at the cut base
    a = Asset(species + "_fallen", seed + 1)
    n = 9
    pts = []
    for i in range(n):
        t = i / (n - 1)
        pts.append(Vector((0.15 + log_len * t, 0.15 * noise.noise(Vector((t * 2, seed, 0))), 0)))
    rad = [r_cut * 0.95 + (log_r_end - r_cut * 0.95) * (i / (n - 1)) for i in range(n)]
    for i, p in enumerate(pts):
        p.z = rad[i] * 0.92
    bm = tube(pts, rad, sides=18, uv=True)
    a.add(bm, bark, sharp=60)
    a.add(cyl(rad[0] * 0.9, rad[0] * 0.9, 0.04, 24, loc=(0.17, pts[0].y, rad[0] * 0.92), rot=(0, -90, 0)), "log_end")
    for rr in (0.3, 0.6):
        a.add(torus(rad[0] * rr, 0.012, 24, 4, loc=(0.125, pts[0].y, rad[0] * 0.92), rot=(0, 90, 0)), "log_ring")
    rnd = random.Random(seed)
    for k in range(3):
        t = 0.35 + 0.22 * k
        p = pts[int(t * (n - 1))]
        side = 1 if k % 2 else -1
        r = rad[int(t * (n - 1))]
        p0 = p + Vector((0, side * r * 0.5, r * 0.4))
        p1 = p0 + Vector((rnd.uniform(0.4, 0.8), side * rnd.uniform(0.6, 1.1), rnd.uniform(0.3, 0.7)))
        add_branch(a, bark, p0, p1, r * 0.3, r * 0.1, bend=(0, 0, 0.1), seed=seed + k)
        if leaf_mats:
            a.add(blob(0.35 + r * 0.4, loc=p1, sub=2, amp=0.2, seed=k), leaf_mats[k % len(leaf_mats)], obj="Leaves", sharp=None)
    if leaf_mats:
        end = pts[-1]
        for k in range(3):
            a.add(blob(0.5 + log_r_end, loc=end + Vector((0.3 + k * 0.25, (k - 1) * 0.45, 0.25 + 0.1 * k)), sub=2,
                       amp=0.2, seed=10 + k), leaf_mats[k % len(leaf_mats)], obj="Leaves", sharp=None)
    if extra:
        extra(a, "fallen")
    a.export("trees")


# ---------------------------------------------------------------------------------- species
def birch():
    a = Asset("birch", 11)
    H = 6.2
    pts = spine(H, (0.25, -0.1), 12, 0.12, seed=3)
    rad = trunk_radii(12, 0.24, 0.09, 0.35, 4)
    bark_set(a, pts, rad, "bark_birch")
    rnd = random.Random(5)
    # dark birch marks wrapping the bark
    for k in range(26):
        i = rnd.randint(1, 9)
        t = rnd.random()
        p = pts[i].lerp(pts[i + 1], t)
        r = rad[i] + (rad[i + 1] - rad[i]) * t
        ang = rnd.uniform(0, 2 * math.pi)
        d = Vector((math.cos(ang), math.sin(ang), 0))
        a.add(sphere(1.0, 10, 6, loc=p + d * r * 0.92, scale=(r * rnd.uniform(0.35, 0.7), 0.025, 0.022 + rnd.random() * 0.02),
                     rot=(0, 0, math.degrees(ang) + 90)), "bark_birch_mark", sharp=None)
    add_roots(a, "bark_birch", 0.24, 4, 0.5, 3, rr=0.4, height=0.4)
    # branches up into the clumps
    for k, (p1, h0) in enumerate(((Vector((1.0, 0.3, 4.6)), 3.2), (Vector((-0.8, -0.4, 5.3)), 3.8), (Vector((0.4, 0.9, 6.3)), 4.6))):
        i = int(h0 / H * 11)
        add_branch(a, "bark_birch", pts[i], p1, rad[i] * 0.45, 0.04, bend=(0, 0, 0.25), seed=k)
    # light, airy canopy of a few separate clumps
    clumps = [((0.9, 0.3, 4.6), (1.15, 1.1, 1.0)), ((-0.75, -0.35, 5.4), (1.2, 1.15, 1.05)),
              ((0.45, 0.65, 6.5), (1.1, 1.05, 1.0)), ((0.2, -0.3, 7.3), (0.85, 0.85, 0.8))]
    for k, (c, r) in enumerate(clumps):
        add_canopy(a, c, r, ["leaf_birch"], n=8, blob_r=(0.5, 0.75), seed=20 + k, amp=0.2, core=0.42, inner=0.5, density=1.5)
    a.set_proxy("Canopy", (Vector((0.25, 0.1, 5.8)), Vector((2.0, 1.9, 2.4)), 0.7))
    a.export("trees")
    stump_and_fallen("birch", "bark_birch", 0.22, 0.6, 5.0, 0.08, seed=11, leaf_mats=["leaf_birch"])


def oak():
    a = Asset("oak", 21)
    pts = spine(3.4, (0.1, 0.15), 8, 0.1, seed=7)
    rad = trunk_radii(8, 0.58, 0.42, 0.55, 4)
    bark_set(a, pts, rad, "bark")
    add_roots(a, "bark", 0.58, 6, 1.1, 21, rr=0.5, height=0.8)
    top = pts[-1]
    rnd = random.Random(2)
    ends = []
    for k in range(5):
        ang = 2 * math.pi * k / 5 + 0.3
        p1 = Vector((math.cos(ang) * 2.4, math.sin(ang) * 2.2, 5.0 + rnd.uniform(-0.4, 0.6)))
        add_branch(a, "bark", top - Vector((0, 0, 0.4)), p1, 0.3, 0.1, bend=(0, 0, 0.5), seed=k)
        ends.append(p1)
    add_branch(a, "bark", top, Vector((0.2, 0, 6.6)), 0.32, 0.1, bend=(0.2, 0, 0), seed=9)
    add_canopy(a, (0.1, 0.1, 6.0), (3.9, 3.7, 2.6), ["leaf_oak"], n=26, blob_r=(0.42, 0.62), seed=31, shell=0.8)
    # a few lower drooping clumps for a fluffy, generous silhouette
    for k, e in enumerate(ends[:4]):
        add_canopy(a, (e.x * 1.25, e.y * 1.25, 4.6), (1.25, 1.25, 0.95), ["leaf_oak"], n=5, seed=40 + k, amp=0.22)
    a.set_proxy("Canopy", (Vector((0.1, 0.1, 5.7)), Vector((4.4, 4.2, 2.9)), 0.85))
    a.export("trees")
    stump_and_fallen("oak", "bark", 0.5, 0.75, 4.6, 0.3, roots=6, root_len=1.0, seed=21, leaf_mats=["leaf_oak"])


def maple():
    a = Asset("maple", 31)
    pts = spine(3.6, (-0.2, 0.1), 9, 0.14, seed=11)
    rad = trunk_radii(9, 0.4, 0.26, 0.5, 4)
    bark_set(a, pts, rad, "bark_maple")
    add_roots(a, "bark_maple", 0.4, 5, 0.9, 31, rr=0.45, height=0.6)
    top = pts[-1]
    for k in range(4):
        ang = 2 * math.pi * k / 4 + 0.8
        p1 = Vector((math.cos(ang) * 1.7, math.sin(ang) * 1.7, 5.4))
        add_branch(a, "bark_maple", top - Vector((0, 0, 0.3)), p1, 0.2, 0.06, bend=(0, 0, 0.4), seed=k + 4)
    # layered, slightly tall-round crown in reds and oranges
    add_canopy(a, (-0.2, 0.1, 6.0), (2.9, 2.8, 2.9), ["leaf_maple", "leaf_maple_b"], n=26, blob_r=(0.4, 0.6),
               seed=51, shell=0.78, weights=[0.62, 0.38])
    add_canopy(a, (-0.3, 0.2, 8.4), (1.5, 1.5, 1.1), ["leaf_maple_b", "leaf_maple"], n=6, seed=52)
    a.set_proxy("Canopy", (Vector((-0.2, 0.1, 6.5)), Vector((3.2, 3.1, 3.4)), 0.85))
    a.export("trees")
    stump_and_fallen("maple", "bark_maple", 0.36, 0.65, 5.2, 0.14, seed=31, leaf_mats=["leaf_maple", "leaf_maple_b"])


def elder_extra(a, which):
    rnd = random.Random(7)
    for k in range(6 if which == "stump" else 5):
        if which == "stump":
            ang = rnd.uniform(0, 2 * math.pi)
            p = (math.cos(ang) * 0.9, math.sin(ang) * 0.9, rnd.uniform(0.3, 0.9))
        else:
            p = (rnd.uniform(0.5, 6.0), rnd.uniform(-0.3, 0.3), 1.6)
        a.add(blob(0.35, loc=p, scale=(1.2, 1.2, 0.45), sub=2, amp=0.25, seed=k), "bark_moss", sharp=None)


def elder():
    a = Asset("elder", 41)
    a.ao_height = 1.2
    # three twisted strands spiralling around each other make a gnarled ancient trunk
    H = 7.5
    for s in range(3):
        pts = []
        for i in range(14):
            t = i / 13
            ang = s * 2 * math.pi / 3 + t * 2.6
            rr = 0.55 * (1 - 0.35 * t)
            pts.append(Vector((math.cos(ang) * rr + 0.3 * t * t, math.sin(ang) * rr, -0.3 + (H + 0.3) * t)))
        rad = [0.85 * (1 - 0.45 * i / 13) * (1 + 0.5 * (1 - i / 13) ** 4) for i in range(14)]
        bark_set(a, pts, rad, "bark_elder", sides=12)
    a.add(subsurf(tube(spine(H - 1, (0.2, 0), 8, 0.1, seed=1), trunk_radii(8, 1.2, 0.8, 0.4, 3), sides=14, uv=True), 1), "bark_elder")
    # big buttress roots
    add_roots(a, "bark_elder", 1.3, 7, 2.4, 41, rr=0.55, height=1.6)
    # (AD r86: the moss/fungus blobs stood off the twisted trunk like floating grass islands; moss now lives in the bark texture)
    # great arms reaching out to separate cloud-like lobes
    lobes = [((4.2, 1.0, 10.0), (3.2, 3.0, 2.3)), ((-3.6, 2.4, 10.8), (3.0, 2.9, 2.3)), ((-0.6, -3.9, 10.2), (3.1, 2.9, 2.2)),
             ((0.6, 0.4, 13.0), (3.4, 3.3, 2.4)), ((2.2, -2.2, 12.0), (2.4, 2.4, 1.9))]
    for k, (c, r) in enumerate(lobes):
        p0 = Vector((0.3, 0, H - 1.2))
        p1 = Vector(c) - Vector((0, 0, r[2] * 0.4))
        add_branch(a, "bark_elder", p0, p1, 0.55, 0.18, bend=(0, 0, 1.0), seed=k + 20, sides=10)
        add_canopy(a, c, r, ["leaf_elder"], n=14, blob_r=(0.45, 0.65), seed=60 + k, shell=0.8, density=0.5, card_scale=1.3)
    a.set_proxy("Canopy", (Vector((0.4, 0.0, 11.0)), Vector((7.0, 6.5, 4.0)), 0.75))
    a.export("trees")
    stump_and_fallen("elder", "bark_elder", 1.25, 1.1, 8.0, 0.55, roots=7, root_len=2.0, seed=41, extra=elder_extra,
                     leaf_mats=["leaf_elder"])


def star_shape(r_out, r_in, th, loc=(0, 0, 0), rot=(0, 0, 0), points=5):
    prof = []
    for i in range(points * 2):
        ang = math.pi / 2 + math.pi * i / points
        r = r_out if i % 2 == 0 else r_in
        prof.append((math.cos(ang) * r, math.sin(ang) * r))
    bm = prism(prof, th, axis="y")
    bevel(bm, th * 0.35, 2)
    xf(bm, loc=loc, rot=rot)
    return bm


def starwood_extra(a, which):
    rnd = random.Random(9)
    for k in range(5):
        if which == "stump":
            ang = rnd.uniform(0, 2 * math.pi)
            p = (math.cos(ang) * 0.75, math.sin(ang) * 0.75, 0.15)
        else:
            p = (rnd.uniform(0.6, 5.5), rnd.choice((-0.45, 0.45)), 0.12)
        a.add(crystal(0.35, 0.07, loc=p, rot=(rnd.uniform(-25, 25), rnd.uniform(-25, 25), 0)), "starstone_glow", sharp=30)


def starwood():
    a = Asset("starwood", 51)
    H = 6.0
    for s in range(2):
        pts = []
        for i in range(14):
            t = i / 13
            ang = s * math.pi + t * 4.0
            rr = 0.16 * (1 - 0.3 * t)
            pts.append(Vector((math.cos(ang) * rr - 0.4 * t * t, math.sin(ang) * rr + 0.2 * t, -0.3 + (H + 0.3) * t)))
        rad = [0.26 * (1 - 0.5 * i / 13) * (1 + 0.6 * (1 - i / 13) ** 4) for i in range(14)]
        bark_set(a, pts, rad, "bark_star", sides=10)
    add_roots(a, "bark_star", 0.35, 5, 0.9, 51, rr=0.45, height=0.5)
    top = Vector((-0.4, 0.2, H))
    for k in range(4):
        ang = 2 * math.pi * k / 4 + 0.4
        p1 = Vector((math.cos(ang) * 1.6 - 0.4, math.sin(ang) * 1.6 + 0.2, 7.0 + 0.4 * (k % 2)))
        add_branch(a, "bark_star", top - Vector((0, 0, 0.6)), p1, 0.13, 0.04, bend=(0, 0, 0.5), seed=k + 70)
    # swirly, teardrop crown of glowing violet-blue leaves
    add_canopy(a, (-0.4, 0.2, 7.4), (2.4, 2.4, 2.2), ["leaf_star"], n=20, blob_r=(0.42, 0.6), seed=81, shell=0.8)
    add_canopy(a, (-0.5, 0.25, 9.4), (1.2, 1.2, 1.0), ["leaf_star"], n=6, seed=82)
    # hanging star fruit (sway with the canopy)
    rnd = random.Random(4)
    for k in range(7):
        ang = 2 * math.pi * k / 7 + rnd.uniform(-0.2, 0.2)
        rr = rnd.uniform(1.6, 2.3)
        base = Vector((-0.4 + math.cos(ang) * rr, 0.2 + math.sin(ang) * rr, 6.3 + rnd.uniform(-0.2, 0.3)))
        drop = rnd.uniform(0.4, 0.8)
        a.add(tube([base, base - Vector((0, 0, drop))], 0.012, sides=4), "bark_star", obj="Canopy")
        a.add(star_shape(0.17, 0.08, 0.07, loc=base - Vector((0, 0, drop + 0.15)), rot=(0, 0, math.degrees(ang))),
              "star_glow", obj="Canopy", sharp=60)
    starwood_extra(a, "tree")
    a.set_proxy("Canopy", (Vector((-0.4, 0.2, 7.9)), Vector((2.6, 2.6, 2.6)), 0.8))
    a.export("trees")
    stump_and_fallen("starwood", "bark_star", 0.3, 0.6, 5.5, 0.1, seed=51, extra=starwood_extra, leaf_mats=["leaf_star"])


# ---------------------------------------------------------------------------------- decorative
def blossom_crown(a, top, clusters, seed, puff_n=6, tones=((1.0, 0.80, 0.76), (1.0, 0.93, 0.85), (0.97, 0.70, 0.70)),
                  bark="bark_dark", bough_r=0.16):
    """Cherry-blossom crown as separate clustered clumps (AD 2026-12-23: no big flat pink plates). A bough runs from the top of
    the trunk to each cluster; each cluster is a few small puffs of small blossom cards around a small dark-pink core, in one
    of three tones (soft pink, near-white, deep rose). Clusters are spaced so the sky shows between them."""
    rnd = random.Random(seed)
    for k, (c, r) in enumerate(clusters):
        c = Vector(c)
        tone = tones[k % len(tones)]
        puffs = _blossom_puffs(c, r, rnd, puff_n)
        # AD r88: the bough must FORK and END INSIDE the puffs (no spike stopping under a floating puff, no horn tips).
        # Main bough: trunk top -> fork point a little below the clump centre, keeping a real thickness there;
        # then one twig per puff from the fork to that puff's centre, ending in a rounded knob deep inside the cards.
        fork = c - Vector((0, 0, r * 0.18))
        mid = top.lerp(fork, 0.55) + Vector((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), 0.25))
        start = top - Vector((0, 0, 0.35))
        r_fork = max(0.05, bough_r * 0.5)
        pts, rads = [], []
        for q in range(12):
            t = q / 11
            p = start * (1 - t) ** 2 + mid * 2 * t * (1 - t) + fork * t * t
            pts.append(p + Vector((0.06 * math.sin(q * 1.7 + k), 0.06 * math.cos(q * 1.3 + k), 0)) * math.sin(math.pi * t))
            rads.append(bough_r + (r_fork - bough_r) * t)
        a.add(tube(pts, rads, sides=7, uv=True), bark)
        a.add(sphere(r_fork * 1.05, 8, 6, loc=tuple(fork)), bark, sharp=None)
        for pc, rp in puffs:
            end = pc + (fork - pc).normalized() * rp * 0.05 if (fork - pc).length > 1e-3 else pc
            ctrl = fork.lerp(end, 0.5) + Vector((0, 0, rp * 0.15))
            tp, tr = [], []
            for q in range(6):
                t = q / 5
                tp.append(fork * (1 - t) ** 2 + ctrl * 2 * t * (1 - t) + end * t * t)
                tr.append(r_fork * (1 - 0.55 * t))
            a.add(tube(tp, tr, sides=6, uv=True), bark)
            a.add(sphere(tr[-1] * 1.1, 6, 5, loc=tuple(end)), bark, sharp=None)     # rounded end, hidden in the puff
        for pc, rp in puffs:
            _blossom_puff(a, pc, rp, tone, rnd)


def _blossom_puffs(c, r, rnd, puffs):
    """Puff centres + radii for one clump: a few overlapping balls around c."""
    out = []
    puffs = max(3, min(puffs, 6))
    for pi in range(puffs):
        ang = 2 * math.pi * pi / puffs + rnd.uniform(-0.4, 0.4)
        el = rnd.uniform(-0.25, 0.55)
        off = Vector((math.cos(ang) * (1 - el * el) ** 0.5, math.sin(ang) * (1 - el * el) ** 0.5, el * 0.7)) * r * 0.45
        out.append((c + off, r * rnd.uniform(0.55, 0.68)))
    return out


def _blossom_puff(a, pc, rp, tone, rnd):
    """Dense rounded puff (AD r74): FEW BIG blossom-cluster cards, all inside the puff, facing outward with a soft upward bias,
    lit side lighter/warmer. Cards fill from 0.15 to 0.6 of the radius so the twig end inside is hidden."""
    cell = ATLAS_CELL["leaf_blossom"]
    n = int(28 + 14 * rp)
    for q in range(n):
        e = rnd.uniform(-0.6, 1.0)
        az = rnd.uniform(0, 2 * math.pi)
        d = Vector((math.cos(az) * (1 - e * e) ** 0.5, math.sin(az) * (1 - e * e) ** 0.5, e))
        p = pc + d * rp * rnd.uniform(0.15, 0.6)
        facing = (d * 0.75 + Vector((0, 0, 0.25))).normalized()
        lit = max(0.0, min(1.0, 0.5 + 0.5 * d.z))
        v = 0.86 + 0.22 * lit + rnd.uniform(-0.03, 0.03)
        a.add(leaf_card(p, facing, rp * rnd.uniform(0.68, 0.85), cell, rnd), "leafcard", obj="Canopy", sharp=None,
              tint=(v * tone[0], v * tone[1] * (0.96 + 0.04 * lit), v * tone[2] * (0.94 + 0.06 * lit)))


def blossom():
    a = Asset("blossom_tree", 61)
    pts = spine(2.8, (0.4, 0.0), 8, 0.12, seed=21)
    rad = trunk_radii(8, 0.32, 0.2, 0.5, 4)
    bark_set(a, pts, rad, "bark_dark")
    add_roots(a, "bark_dark", 0.32, 5, 0.8, 61, rr=0.45, height=0.5)
    top = pts[-1] - Vector((0, 0, 0.2))
    rnd = random.Random(62)
    clusters = []
    for k in range(9):                                         # an open, layered crown: low wide skirt + a higher middle
        ang = 2 * math.pi * k / 7 + rnd.uniform(-0.25, 0.25)
        if k < 7:
            rr, z, r = rnd.uniform(1.8, 2.5), rnd.uniform(3.9, 4.8), rnd.uniform(0.85, 1.1)
        else:
            rr, z, r = rnd.uniform(0.4, 0.9), rnd.uniform(5.2, 5.7), rnd.uniform(0.9, 1.05)
        clusters.append(((0.4 + math.cos(ang) * rr, math.sin(ang) * rr * 0.92, z), r))
    blossom_crown(a, top, clusters, 91, puff_n=8)
    # a few fallen-petal flecks are World's job (ground decal); keep the tree itself clean
    a.set_proxy("Canopy", (Vector((0.4, 0.0, 4.6)), Vector((3.3, 3.1, 2.1)), 0.6))
    a.export("trees")


def willow():
    a = Asset("willow", 71)
    pts = spine(3.4, (-0.3, 0.2), 9, 0.2, seed=31)
    rad = trunk_radii(9, 0.5, 0.3, 0.6, 4)
    bark_set(a, pts, rad, "bark_willow")
    add_roots(a, "bark_willow", 0.5, 6, 1.1, 71, rr=0.5, height=0.7)
    top = pts[-1]
    add_canopy(a, (-0.3, 0.2, 5.4), (3.0, 3.0, 1.8), ["leaf_willow"], n=18, blob_r=(0.42, 0.6), seed=101, flat_bottom=0.8,
               base_tint=(1.0, 1.0, 0.72), density=1.1, inner=0.6)
    rnd = random.Random(8)
    # long drooping curtains of leaves
    for k in range(72):
        ang = 2 * math.pi * k / 72 + rnd.uniform(-0.08, 0.08)
        rr = rnd.uniform(1.6, 3.3)
        p0 = Vector((-0.3 + math.cos(ang) * rr, 0.2 + math.sin(ang) * rr, 5.25 + rnd.uniform(-0.3, 0.3)))
        out = Vector((math.cos(ang), math.sin(ang), 0)) * rnd.uniform(0.25, 0.6)
        L = rnd.uniform(1.6, 4.2)
        nseg = max(4, int(L / 0.3))
        for q in range(nseg):
            t = q / nseg
            pc = p0 + out * (1 - (1 - t) ** 2) - Vector((0, 0, L * t))
            v = 0.7 + 0.34 * (1 - t) + rnd.uniform(-0.04, 0.04)
            # two or three slim pointed leaves per node, hanging down and splaying a little (real leaf shapes, no cards)
            for _ in range(3 if q % 2 == 0 else 2):
                yaw = rnd.uniform(0, 6.28)
                ln = rnd.uniform(0.5, 0.75) * (1 - 0.25 * t)
                wd = ln * 0.2
                bm = bmesh.new()
                vs = [bm.verts.new(c) for c in ((0, 0, 0), (wd * 0.5, 0, -ln * 0.4), (0, 0, -ln), (-wd * 0.5, 0, -ln * 0.4))]
                bm.faces.new(vs)
                R = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(math.radians(rnd.uniform(8, 28)), 4, "X")
                bmesh.ops.transform(bm, matrix=Matrix.Translation(pc) @ R, verts=bm.verts)
                vv = v * rnd.uniform(0.9, 1.1)
                a.add(bm, "leaf_willow", obj="Canopy", sharp=None, tint=(vv * 0.8, vv * 0.92, vv * 0.62))
    a.set_proxy("Canopy", (Vector((-0.3, 0.2, 4.4)), Vector((3.6, 3.6, 3.2)), 0.6))
    a.export("trees")


def fir_tiers(a, tiers, rnd, cards_per_m=7.0, core_seg=10, tint=(0.62, 0.86, 0.80), max_card=9.0):
    """Drooping fir tiers: a small dark cone core per tier, skirted with overlapping leaf cards that hang at the rim."""
    cell = ATLAS_CELL["leaf_fir"]
    for k, (z, r, h) in enumerate(tiers):
        cr = 0.62 if r > 1.2 else 0.4
        bm = cyl(r * cr, r * 0.1, h * 1.2, core_seg, loc=(0, 0, z - h * 0.12))
        a.add(bm, "leafcore_fir", obj="Canopy", sharp=None, tint=(1, 1, 1))
        for ring, (rr, zz, sc, val) in enumerate(((1.0, -0.38, 1.0, 1.0), (0.62, 0.05, 0.9, 0.86), (0.3, 0.42, 0.75, 0.95))):
            n = max(6 if ring < 2 else 4, int(2 * math.pi * r * rr * cards_per_m / 3.2))
            for q in range(n):
                ang = 2 * math.pi * (q + rnd.uniform(-0.3, 0.3)) / n + k
                d = Vector((math.cos(ang), math.sin(ang), 0))
                s_ = min(max_card, max(0.75, r * 0.95)) * sc * rnd.uniform(0.85, 1.15)
                p = d * (r * rr - s_ * 0.12) + Vector((0, 0, z + zz * h))
                facing = (d * (0.62 if r > 1.2 else 0.85) + Vector((0, 0, 0.78 if r > 1.2 else 0.52))).normalized()     # cards slope down and outwards like boughs
                v = val * (0.78 + 0.3 * (k / max(1, len(tiers) - 1))) + rnd.uniform(-0.04, 0.04)
                a.add(leaf_card(p, facing, s_, cell, rnd), "leafcard", obj="Canopy", sharp=None,
                      tint=(v * tint[0], v * tint[1], v * tint[2]))
    # leafy tip so the top never ends in a bare cone
    zt, rt, ht = tiers[-1]
    for q in range(5):
        ang = 2 * math.pi * q / 5 + 0.4
        d = Vector((math.cos(ang), math.sin(ang), 0))
        a.add(leaf_card(d * 0.08 + Vector((0, 0, zt + ht * 0.75)), (d + Vector((0, 0, 0.25))).normalized(), 0.8, cell, rnd), "leafcard",
              obj="Canopy", sharp=None, tint=(1.05 * tint[0], 1.05 * tint[1], 1.05 * tint[2]))


def fir():
    """Hero fir: tall and narrow (ENV_BRIEF: 16-24 m x 5-7 m), drooping leaf-card boughs, sculpted trunk with roots."""
    a = Asset("fir", 81)
    pts = spine(16.0, (0.1, 0.05), 9, 0.08, seed=41)
    bark_set(a, pts, trunk_radii(9, 0.5, 0.07, 0.45, 4), "bark", sides=10, sub=False)
    add_roots(a, "bark", 0.5, 6, 1.0, 81, rr=0.45, height=0.6)
    tiers = [(3.4 + 1.25 * k, 2.7 - 0.2 * k, 1.6 - 0.06 * k) for k in range(12)]
    fir_tiers(a, tiers, random.Random(81), cards_per_m=8.0, max_card=1.25)
    a.set_proxy("Canopy", (Vector((0, 0, 10.0)), Vector((3.0, 3.0, 8.5)), 0.55))
    a.export("trees")


# ---------------------------------------------------------------------------------- cheap scenery variants (World MultiMesh)
def scenery(name, seed, leaf, height=7.0, crown=(5.5, 5.2, 4.3), n=14, lean_=(0.3, 0.2), bark="bark", tint=(1, 1, 1), lobes=3):
    """Big landmark scenery broadleaf (ENV_BRIEF §2.5: 14-20 m, chunky rounded canopy, thick sculpted trunk with roots).
    Budget ~4-5k tris: chunky leaf-shadow lobes with ~1 m leaf cards over them (not thousands of tiny cards)."""
    a = Asset(name, seed)
    rnd = random.Random(seed)
    pts = spine(height, lean_, 7, 0.22, seed=seed)
    r0 = 0.5 + height * 0.06
    rad = trunk_radii(7, r0, r0 * 0.62, 0.6, 4)
    a.add(tube(pts, rad, sides=10, uv=True), bark)
    add_roots(a, bark, r0, 6, r0 * 2.0, seed, rr=0.5, height=r0 * 1.3)
    top = pts[-1]
    cz = height + crown[2] * 0.72
    C = Vector((lean_[0], lean_[1], cz))
    for k in range(4):                                         # big boughs reaching into the crown
        ang = 2 * math.pi * k / 4 + rnd.uniform(-0.4, 0.4)
        p1 = C + Vector((math.cos(ang) * crown[0] * 0.55, math.sin(ang) * crown[1] * 0.55, -crown[2] * 0.25))
        add_branch(a, bark, top - Vector((0, 0, height * 0.12)), p1, r0 * 0.42, r0 * 0.14, bend=(0, 0, 0.8), seed=seed + k, sides=7)
    add_canopy(a, tuple(C), crown, [leaf], n=n, blob_r=(0.5, 0.66), seed=seed + 5, shell=0.82, sub=1,
               core=0.5, inner=0.62, density=0.32, card_scale=0.62, base_tint=tint, min_cards=30)
    for k in range(lobes):                                     # side lobes at different heights: cloud-like silhouette
        ang = 2 * math.pi * k / lobes + rnd.uniform(0, 1.0)
        c2 = C + Vector((math.cos(ang) * crown[0] * 0.85, math.sin(ang) * crown[1] * 0.85, rnd.uniform(-0.5, 0.25) * crown[2]))
        r2 = crown[2] * rnd.uniform(0.5, 0.62)
        add_canopy(a, tuple(c2), (r2 * 1.15, r2 * 1.15, r2), [leaf], n=5, blob_r=(0.55, 0.7), seed=seed + 20 + k, sub=1,
                   core=0.5, inner=0.6, density=0.5, card_scale=0.8, base_tint=tint, min_cards=26)
    a.set_proxy("Canopy", (C - Vector((0, 0, 0.3)), Vector((crown[0] * 1.5, crown[1] * 1.5, crown[2] * 1.2)), 0.85))
    a.export("trees")


def scenery_blossom():
    """Landmark blossom (~13 m): thick rooted trunk + the clustered crown, bigger clusters, fewer puffs per cluster (budget)."""
    a = Asset("scenery_blossom", 306)
    pts = spine(4.0, (-0.3, -0.2), 6, 0.22, seed=306)       # AD: lower, broader crown (was a long bare trunk)
    r0 = 0.5 + 6.0 * 0.06
    a.add(tube(pts, trunk_radii(6, r0, r0 * 0.62, 0.6, 4), sides=10, uv=True), "bark_dark")
    add_roots(a, "bark_dark", r0, 6, r0 * 2.0, 306, rr=0.5, height=r0 * 1.3)
    top = pts[-1]
    rnd = random.Random(307)
    clusters = []
    for k in range(12):
        ang = 2 * math.pi * k / 9 + rnd.uniform(-0.25, 0.25)
        if k < 9:
            rr, z, r = rnd.uniform(3.6, 5.2), 4.0 + rnd.uniform(0.9, 2.2), rnd.uniform(1.6, 2.0)
        else:
            rr, z, r = rnd.uniform(0.6, 2.2), 4.0 + rnd.uniform(3.0, 3.9), rnd.uniform(1.6, 1.9)
        clusters.append(((top.x + math.cos(ang) * rr, top.y + math.sin(ang) * rr, z), r))
    blossom_crown(a, top, clusters, 306, puff_n=5, bough_r=0.32)
    a.set_proxy("Canopy", (Vector((top.x, top.y, 6.6)), Vector((6.5, 6.5, 3.2)), 0.6))
    a.export("trees")


def scenery_all():
    scenery("scenery_broadleaf_a", 301, "leaf_oak", 7.0, (5.6, 5.3, 4.4), n=14)                                   # ~16 m
    scenery("scenery_broadleaf_b", 302, "leaf_generic", 9.5, (4.6, 4.4, 5.2), n=14, lean_=(-0.4, 0.2), tint=(0.95, 1.0, 0.85))  # ~19 m
    scenery("scenery_broadleaf_c", 304, "leaf_birch", 6.5, (4.8, 4.6, 3.9), n=12, lean_=(0.4, -0.2), bark="bark_birch")  # ~14 m
    scenery("scenery_autumn", 303, "leaf_autumn", 7.5, (5.4, 5.1, 4.5), n=14, lean_=(0.2, -0.3), bark="bark_maple")      # ~16.5 m
    scenery_blossom()                                                                                                    # ~13 m
    # tall narrow fir: 20 m x 6 m
    a = Asset("scenery_fir", 305)
    pts = spine(19.0, (0.15, 0.1), 6, 0.06, seed=45)
    a.add(tube(pts, trunk_radii(6, 0.55, 0.08, 0.5, 4), sides=8, uv=True), "bark")
    add_roots(a, "bark", 0.55, 5, 1.0, 305, rr=0.45, height=0.6)
    tiers = [(4.0 + 1.75 * k, 3.0 - 0.27 * k, 1.9 - 0.07 * k) for k in range(10)]
    fir_tiers(a, tiers, random.Random(305), cards_per_m=5.0, core_seg=8, max_card=1.5)
    a.set_proxy("Canopy", (Vector((0, 0, 11.5)), Vector((3.2, 3.2, 9.5)), 0.55))
    a.export("trees")


# ---------------------------------------------------------------------------------- ENV_BRIEF §2.5 hero tree heights
# Trees are grown, not stretched: trunk, boughs and the dark core scale by K; leaf cards move out with the crown but only
# grow by ~sqrt(K), and are doubled so the bigger crown stays covered (cards stay leaf-sized against the 1.86 m player).
GROW = {"oak": 1.65, "birch": 1.42, "maple": 1.45, "elder": 1.6, "willow": 1.55, "starwood": 1.3, "blossom_tree": 1.35}
_NO_DOUBLE = ("elder", "willow", "blossom_tree")
_export0 = Asset.export


def _export_grown(self, subdir, fname=None):
    name = fname or self.name
    base = name.replace("_stump", "").replace("_fallen", "")
    K = GROW.get(base)
    if K and subdir == "trees":
        rnd = random.Random(hash(name) & 0xffff)
        cs = math.sqrt(K) * 1.08
        for obj, plist in self.parts.items():
            for bm, mat, tint in plist:
                if mat == "leafcard" and name == base:
                    c = Vector((0, 0, 0))
                    for v in bm.verts:
                        c += v.co
                    c /= max(1, len(bm.verts))
                    for v in bm.verts:
                        v.co = c * K + (v.co - c) * cs
                    if base not in _NO_DOUBLE:
                        bm.faces.ensure_lookup_table()
                        n = bm.faces[0].normal.copy() if bm.faces else Vector((0, 0, 1))
                        off = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * 0.45 + n * 0.12
                        M = Matrix.Translation(c * K + off) @ Matrix.Rotation(rnd.uniform(0.6, 2.4), 4, n) @ Matrix.Translation(-c * K)
                        dup = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])
                        bmesh.ops.transform(bm, matrix=M, verts=[g for g in dup["geom"] if isinstance(g, bmesh.types.BMVert)])
                else:
                    bmesh.ops.scale(bm, vec=(K, K, K), verts=bm.verts)
        self.proxy = {o: (c * K, r * K, b) for o, (c, r, b) in self.proxy.items()}
        self.origins = {o: v * K for o, v in self.origins.items()}
    return _export0(self, subdir, fname)


Asset.export = _export_grown


ALL = {"birch": birch, "oak": oak, "maple": maple, "elder": elder, "starwood": starwood,
       "blossom": blossom, "willow": willow, "fir": fir, "scenery": scenery_all}

if __name__ == "__main__":
    want = [x for x in sys.argv[1:] if x in ALL] or list(ALL)
    for w in want:
        reset()
        ALL[w]()
