"""Cliff kit for the 800 m map (SPEC v32, AD-approved chunky-slab language: team/review/climb_concept_v1.png,
team/design/CLIMBING_PITCH.md) -> assets/custom/environment/cliffs/<name>.glb + cliffs.json.
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_cliffs.py [name ...]

v2 (producer review of v1 "reads as a castle wall"): irregular strata from a random split of the face (slabs of varied
thickness, tilted 5-15 deg along a shared dip, stepping in/out 0.3-1.5 m, a few monoliths spanning 2-3 strata), broken top
and side silhouettes, overhang near the top of tall pieces, rock-filled backing (no dark voids), cascading ivy clumps from the
lip and ledges, moss caps on the top of every lip, warm-sandstone-to-grey slabs shaded by facing (sunlit tops, darker
crevices/undersides), a soft overhanging grass lip on the cap, a battered foot piece, and a glossy wet streaked smooth face.

Contract (unchanged): Godot space, metres. The climb face looks toward -Z; the back of every wall piece is the plane z = 0 (bury it
in the slope); origin at the bottom centre of that back plane; walls are 6 m wide and 4 / 6 / 8 m tall so they stack into 17-40 m
bands and sit side by side every 6 m (slabs overlap the seams a little on purpose). Corners 3 x 3 m footprints. New: cliff_foot
(place at the bottom of a column, same position as the wall).
Materials (Lookdev.apply(node, "nature")):
  stone_cream_cliff   climbable rock: stone shader + smooth cream stone set, vertex colour = slab tone x facing shade
  polished_wet_gloss  the smooth non-climbable face (low roughness, dark streaked vertex colour)
  trickle_gloss       a thin water trickle on it
  lip_grass / moss_tuft / vine_green / flower_dot   greens and flowers (vertex colour)
Every root node carries glTF extras -> Godot `extras` metadata: climbable (bool), kit "cliff", size_m; cliffs.json lists the same.
"""
import sys, os, math, random, json
sys.path.insert(0, os.path.dirname(__file__))
import hkit
from hkit import *  # noqa
hkit.MAX_BEVEL_SEG = 1

R = random.Random
OUT_DIR = os.path.join(ROOT, "assets", "custom", "environment", "cliffs")
ROCK = "stone_cream_cliff"
SAND, SAND2, GREY, GREY2 = lin("#d8b484"), lin("#c9a273"), lin("#b4a796"), lin("#a89a88")   # warm sandstone -> warm taupe-grey
GREENS = ["#5f9a40", "#6fae4a", "#4f8a3a", "#7fb556"]


def ss(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def mixc(a, b, t):
    return [a[i] + (b[i] - a[i]) * t for i in range(3)]


def slab_tone(rnd, t):
    """Warm sandstone <-> cool grey, a little sandier higher up (t = 0..1 up the piece)."""
    w = min(1.0, max(0.0, rnd.uniform(0.05, 0.95) + 0.35 * (t - 0.5)))
    c = mixc(mixc(GREY, GREY2, rnd.random()), mixc(SAND, SAND2, rnd.random()), w)
    j = rnd.uniform(0.95, 1.05)
    return [c[0] * j, c[1] * j, c[2] * j, 0.0]


def rock_slab(p, cx, cy, w, h, d, rnd, rot, col, moss=0.75, lip=0.35, zc=None):
    """One natural slab: bevelled block whose front corners are pushed around (no flat parallel faces), a leaning wedge front,
    optional moss cap on its top and a drooping moss lip; built at the origin then turned + placed so moss follows the tilt."""
    bm = rbox((w, h, d), (0, 0, 0), min(0.15, w * 0.15, h * 0.15), 1)
    offs = {}
    lean = rnd.uniform(-0.18, 0.18)
    for v in bm.verts:
        f = ss(0.0, 1.0, 0.5 - v.co.z / d)          # 1 at the front face, 0 at the back
        key = (v.co.x > 0, v.co.y > 0, v.co.z > 0)
        if key not in offs:
            offs[key] = (rnd.uniform(-0.09, 0.09), rnd.uniform(-0.07, 0.07), rnd.uniform(-0.12, 0.12))
        o = offs[key]
        v.co.x += o[0] * f
        v.co.y += o[1] * f
        v.co.z += (o[2] + lean * (v.co.y / h) * d * 0.4) * f
    parts = [(bm, col, ROCK)]
    if moss and rnd.random() < moss:
        mw, md = w * rnd.uniform(0.5, 0.9), min(d, 0.8) * rnd.uniform(0.55, 0.9)
        mb = rbox((mw, 0.07, md), (rnd.uniform(-w * 0.12, w * 0.12), h / 2 + 0.03, -d / 2 + md / 2 + 0.03), 0.0, 1)
        parts.append((mb, lin(rnd.choice(["#7fa84a", "#8fb556", "#6f9a40"])) + [0.0], "moss_tuft"))
        if rnd.random() < lip:
            parts.append((blob((rnd.uniform(-w * 0.2, w * 0.2), h / 2 - 0.03, -d / 2 - 0.02), (mw * 0.3, 0.08, 0.05), 1, 0.2, rnd.randint(0, 999)),
                          lin("#6f9a40") + [0.0], "moss_tuft"))
    for b_, c_, m_ in parts:
        tx(b_, loc=(cx, cy, -d / 2 if zc is None else zc), rot=rot)
        p.add(b_, c_, mat=m_, jitter=0.0)


def mass(p, x0, x1, y0, y1, zb, zt, rnd, col, facet=0.22):
    """A big faceted rock mass: convex hull of jittered points between the backing (z = -0.3) and a front that is zb out at the
    bottom and zt out at the top (batter). Front corners are pulled in so it reads as a broken block, not a box."""
    w, h = x1 - x0, y1 - y0
    pts = [(x0, y0, -0.3), (x1, y0, -0.3), (x0, y1, -0.3), (x1, y1, -0.3)]
    for u in (0.0, 0.5, 1.0):
        for v in (0.0, 0.5, 1.0):
            edge = (u in (0.0, 1.0)) + (v in (0.0, 1.0))
            ins = facet * edge * rnd.uniform(0.4, 1.0)
            x = x0 + w * u + (ins * w * 0.25 if u == 0 else -ins * w * 0.25 if u == 1 else rnd.uniform(-0.15, 0.15) * w)
            y = y0 + h * v + (ins * 0.6 if v == 0 else -ins * 0.6 if v == 1 else rnd.uniform(-0.12, 0.12) * h)
            z = -(zb + (zt - zb) * v) + rnd.uniform(-0.2, 0.25) + ins * 0.8
            pts.append((x, y, min(z, -0.35)))
    for _ in range(3):
        pts.append((rnd.uniform(x0 + 0.2, x1 - 0.2), rnd.choice((y0, y1)), -rnd.uniform(0.4, max(0.5, (zb + zt) / 2 - 0.2))))
    bm = bmesh.new()
    vs = [bm.verts.new(q) for q in pts]
    res = bmesh.ops.convex_hull(bm, input=vs)
    bmesh.ops.delete(bm, geom=list(set(res.get("geom_interior", []) + res.get("geom_unused", []))), context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bevel(bm, min(0.12, w * 0.05, h * 0.05), 1)
    p.add(bm, col, mat=ROCK, jitter=0.0, sharp=35.0)


def moss_cap(p, x0, x1, y, z_front, depth, rnd):
    w = (x1 - x0) * rnd.uniform(0.55, 0.9)
    cx = (x0 + x1) / 2 + rnd.uniform(-0.15, 0.15) * (x1 - x0)
    p.add(rbox((w, 0.1, depth), (cx, y + 0.02, z_front + depth / 2 + 0.05), 0.04, 1), lin(rnd.choice(["#7fa84a", "#8fb556"])) + [0.0],
          mat="moss_tuft", jitter=0.0)
    p.add(blob((cx + rnd.uniform(-w * 0.3, w * 0.3), y - 0.05, z_front + 0.02), (w * 0.28, 0.12, 0.08), 1, 0.2, rnd.randint(0, 999)),
          lin("#6f9a40") + [0.0], mat="moss_tuft", jitter=0.0)


D0 = 2.8          # how far the face stands out of the back plane at the bottom of a piece (m)


def wall_face(p, x0, x1, H, rnd, overhang=True):
    """Few big masses (primary 3-8 m, secondary 1-2 m) in 1-3 tiers. Each tier is battered back 8-18 deg (a 72-82 deg face)
    and recessed 0.3-0.6 m from the one below, so ledges step back as the cliff rises; vertical fissures between masses show
    the darker backing; one buttress may run the full height. Returns (ledges, front_fn, top_front)."""
    core = span_box(x0, x1, 0.0, H, -0.9, -0.03, 0.0)     # full-height rock backing: no see-through slits between stacked pieces
    p.add(core, [c * 0.62 for c in mixc(GREY, SAND, 0.3)] + [0.0], mat=ROCK, jitter=0.0)
    ntier = 1 if H <= 4 else (2 if H <= 6 else rnd.choice((2, 3)))
    cuts = sorted(rnd.uniform(0.32, 0.68) * H for _ in range(ntier - 1)) if ntier > 1 else []
    ys = [0.0] + cuts + [H]
    batter = math.tan(math.radians(rnd.uniform(6, 12)))   # 78-84 deg face, plus the tier recesses
    ledges, tiers = [], []
    d = D0
    # optional buttress: one tall mass that stands proud through every tier
    but = None
    if H >= 6 and rnd.random() < 0.75:
        bw = rnd.uniform(1.3, 2.0)
        bx = rnd.uniform(x0 + 0.6, x1 - bw - 0.6)
        but = (bx, bx + bw)
        mass(p, bx, bx + bw, 0.0, H + rnd.uniform(-0.3, 0.5), D0 + 0.5, D0 + 0.5 - H * batter * 0.8, rnd, slab_tone(rnd, 0.5), 0.3)
    for i in range(ntier):
        ty0, ty1 = ys[i], ys[i + 1]
        th = ty1 - ty0
        zb, zt = d, d - th * batter
        tiers.append((ty0, ty1, zb, zt))
        x = x0 - 0.15
        while x < x1 + 0.1:
            w = rnd.uniform(1.6, 3.4) if rnd.random() < 0.7 else rnd.uniform(1.0, 1.6)
            w = min(w, x1 + 0.15 - x)
            if x1 + 0.15 - x - w < 0.8:
                w = x1 + 0.15 - x
            gap = rnd.uniform(0.12, 0.35) if rnd.random() < 0.4 else 0.0           # vertical fissure / chimney
            mx0, mx1 = x + gap / 2, x + w - gap / 2
            if but and mx1 > but[0] and mx0 < but[1]:
                if mx0 < but[0] - 0.5:
                    mx1 = but[0] - 0.05
                elif mx1 > but[1] + 0.5:
                    mx0 = but[1] + 0.05
                else:
                    x += w
                    continue
            top = ty1 + (rnd.uniform(-0.5, 0.6) if i == ntier - 1 else rnd.uniform(-0.15, 0.25))
            oz = rnd.uniform(-0.25, 0.3)
            ztop = zt + (rnd.uniform(0.0, 0.35) if (overhang and i == ntier - 1 and rnd.random() < 0.3) else 0.0)
            mass(p, mx0, mx1, ty0 - (0.05 if i else 0.0), top, zb + oz, ztop + oz, rnd, slab_tone(rnd, (ty0 + ty1) / 2 / H))
            if i < ntier - 1 or rnd.random() < 0.5:
                ledges.append((mx0, mx1, top, -(ztop + oz)))
            x += w
        d = zt - rnd.uniform(0.25, 0.45)
    for (lx0, lx1, ly, lz) in ledges:
        if ly < H - 0.2 and rnd.random() < 0.85:
            moss_cap(p, lx0, lx1, ly, lz, rnd.uniform(0.5, 0.9), rnd)
    # a few small detail blocks resting on ledges
    for _ in range(rnd.randint(2, 4)):
        lx0, lx1, ly, lz = rnd.choice(ledges)
        s_ = rnd.uniform(0.35, 0.7)
        rock_slab(p, rnd.uniform(lx0 + s_, max(lx0 + s_, lx1 - s_)), ly + s_ * 0.3, s_ * 1.2, s_ * 0.6, s_, rnd,
                  (rnd.uniform(-8, 8), rnd.uniform(0, 40), rnd.uniform(-8, 8)), slab_tone(rnd, ly / H), moss=0.6, zc=lz + s_ * 0.6)

    def front(x_, y_):
        for (a0, a1, zb_, zt_) in tiers:
            if a0 <= y_ <= a1 + 0.01:
                return -(zb_ + (zt_ - zb_) * (y_ - a0) / max(0.01, a1 - a0)) - 0.15
        return -D0
    return ledges, front, tiers[-1][3]


def ivy(p, x, y_top, length, rnd, front):
    """Cascading trailing ivy: a chain of leafy clumps hanging from a lip, widest at the top, following the face."""
    n = max(3, int(length / 0.22))
    xx = x
    for i in range(n):
        t = i / n
        width = 1.0 - 0.6 * t
        xx += rnd.uniform(-0.07, 0.07)
        y = y_top - i * 0.22
        z = front(xx, y)
        for k in range(2 if t < 0.35 else 1):
            p.add(blob((xx + rnd.uniform(-0.2, 0.2) * width, y + rnd.uniform(-0.05, 0.05), z - rnd.uniform(0.0, 0.06)),
                       (0.26 * width + 0.07, 0.15 * width + 0.05, 0.08), 1, 0.25, rnd.randint(0, 999)),
                  lin(rnd.choice(GREENS)) + [0.0], mat="vine_green", jitter=0.06)


def piece_wall(name, H, seed, W=6.0, cascades=2):
    rnd = R(seed)
    p = Piece(name)
    ledges, front, top_front = wall_face(p, -W / 2, W / 2, H, rnd)
    for _ in range(cascades):
        lx0, lx1, ly, lz = rnd.choice([l for l in ledges if l[2] > H * 0.4] or ledges)
        ivy(p, rnd.uniform(lx0 + 0.3, max(lx0 + 0.3, lx1 - 0.3)), ly, rnd.uniform(1.4, min(3.4, ly - 0.3)), rnd, front)
    TOP_FRONT[name] = round(top_front, 2)
    return p


TOP_FRONT = {}


def _merge_rotated(dst, src, yaw_deg, offset):
    """Copy src's faces (colours, UVs, materials) into dst, rotated about Y and moved."""
    m = Matrix.Translation(Vector(offset)) @ Matrix.Rotation(math.radians(yaw_deg), 4, "Y")
    bmesh.ops.transform(src.bm, matrix=m, verts=src.bm.verts)
    vmap = {v: dst.bm.verts.new(v.co) for v in src.bm.verts}
    for mn in src.mats:
        if mn not in dst.mats:
            dst.mats.append(mn)
    for f in src.bm.faces:
        nf = dst.bm.faces.new([vmap[v] for v in f.verts])
        nf.material_index = dst.mats.index(src.mats[f.material_index])
        nf.smooth = f.smooth
        for a, b in zip(f.loops, nf.loops):
            b[dst.cl] = a[src.cl]
            b[dst.uv].uv = a[src.uv].uv
    src.bm.free()


def piece_corner(name, H, seed, inner=False):
    """Outer corner: faces -Z and +X (3 x 3 m, back quarter buried). Inner corner: concave L, faces -Z and +X."""
    rnd = R(seed)
    p = Piece(name)
    S = 3.0
    ledges, front, tf = wall_face(p, -S / 2, S / 2, H, rnd)
    side = Piece("tmp")
    wall_face(side, -S / 2, S / 2, H, rnd)
    lx0, lx1, ly, lz = rnd.choice(ledges)
    ivy(p, (lx0 + lx1) / 2, ly, min(2.4, ly - 0.2), rnd, front)
    if not inner:
        _merge_rotated(p, side, -90.0, (S / 2, 0.0, -S / 2))
    else:
        _merge_rotated(p, side, 90.0, (-S / 2, 0.0, S / 2 - 1.3))
    TOP_FRONT[name] = round(tf, 2)
    return p


def grass_tuft(p, x, y, z, rnd, s=1.0):
    for k in range(5):
        a = 2 * math.pi * k / 5 + rnd.random()
        lean = rnd.uniform(0.12, 0.28) * s
        top = (x + math.cos(a) * lean, y + rnd.uniform(0.22, 0.38) * s, z + math.sin(a) * lean)
        p.add(cyl((x, y, z), top, 0.03 * s, 0.004, 4, cap=False), lin(rnd.choice(["#8fb556", "#7fa84a", "#9fc463"])) + [0.0],
              mat="lip_grass", jitter=0.06)


def flowers(p, x, y, z, rnd, n=3):
    for k in range(n):
        c = rnd.choice(["#f4a7c3", "#fff1b0", "#fff6ea", "#b99cf2"])
        p.add(blob((x + rnd.uniform(-0.15, 0.15), y + rnd.uniform(0.08, 0.2), z + rnd.uniform(-0.1, 0.1)), (0.05, 0.035, 0.05), 1),
              lin(c) + [0.0], mat="flower_dot", jitter=0.03)


def piece_cap(name, seed, W=6.0, D=3.0):
    """Top cap: ragged rim slabs, a walkable top, and a soft rounded grass lip overhanging the face with tufts, flowers and a
    grass curtain under it; two ivy cascades hang from the lip over the wall below."""
    rnd = R(seed)
    p = Piece(name)
    x = -W / 2 - 0.2
    rim_front = []
    while x < W / 2 + 0.1:
        w = rnd.uniform(1.0, 2.2)
        d = rnd.uniform(1.5, 2.3)
        h = rnd.uniform(0.75, 1.1)
        rock_slab(p, x + w / 2, h / 2, w - 0.05, h, d, rnd, (rnd.uniform(-5, 3), rnd.uniform(-4, 4), rnd.uniform(-7, 7)),
                  slab_tone(rnd, 0.9), moss=0.0)
        rim_front.append((x, x + w, -d))
        x += w
    p.add(span_box(-W / 2, W / 2, 0.45, 0.95, -1.4, D - 1.3, 0.0), mixc(GREY, SAND, 0.5) + [0.0], mat=ROCK, jitter=0.0)
    # turf sheet from behind the lip to the back, gently lumpy
    nx, nz = 12, 6
    bm = bmesh.new()
    grid = [[bm.verts.new((-W / 2 - 0.1 + (W + 0.2) * i / nx, 1.06 + 0.05 * math.sin(i * 1.7 + j), -2.2 + (D - 1.3 + 2.2) * j / nz))
             for j in range(nz + 1)] for i in range(nx + 1)]
    for i in range(nx):
        for j in range(nz):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.14)
    p.add(bm, lin("#8fb556") + [0.0], mat="lip_grass", jitter=0.0, sharp=70.0)
    # the soft overhanging lip: a fat wobbly roll along the front edge, plus a hanging grass curtain under it
    path = [(-W / 2 - 0.15 + (W + 0.3) * i / 10, 1.02 + 0.05 * math.sin(i * 2.1), -2.3 - 0.12 * math.sin(i * 1.3 + 0.5)) for i in range(11)]
    p.add(tube(path, 0.24, 8, True, flat=0.75), lin("#86ad50") + [0.0], mat="lip_grass", jitter=0.0, sharp=70.0)
    for i in range(9):
        xx = -W / 2 + 0.2 + (W - 0.4) * i / 8 + rnd.uniform(-0.15, 0.15)
        p.add(blob((xx, 0.78 - rnd.uniform(0.0, 0.15), -2.38), (0.2, rnd.uniform(0.18, 0.3), 0.08), 1, 0.2, rnd.randint(0, 999)),
              lin(rnd.choice(["#6f9a40", "#5f8a3a"])) + [0.0], mat="lip_grass", jitter=0.05)
    for i in range(12):
        xx = -W / 2 + 0.3 + (W - 0.6) * i / 11 + rnd.uniform(-0.2, 0.2)
        zz = rnd.uniform(-2.3, -1.6) if i % 3 else rnd.uniform(-1.0, 1.2)
        grass_tuft(p, xx, 1.12, zz, rnd, rnd.uniform(0.9, 1.3))
        if rnd.random() < 0.55:
            flowers(p, xx, 1.12, zz, rnd, rnd.randint(2, 4))
    flat_front = lambda x_, y_: -2.36
    for xx in (rnd.uniform(-2.4, -0.8), rnd.uniform(0.6, 2.2)):
        ivy(p, xx, 0.9, rnd.uniform(1.8, 2.8), rnd, flat_front)
    return p


def piece_ledge(name, seed):
    """Resting ledge (CLIMBING_PITCH 4.2: >= 0.8 m deep x 1.5 m wide, flat). Back at z = 0 (put it on a wall face); flat walkable
    top 1.8 x 1.0 m at y = 0 with turf, a sitting rock, flowers; tapered rock underside and a little ivy hanging from its edge."""
    rnd = R(seed)
    p = Piece(name)
    rock_slab(p, 0.0, -0.19, 1.95, 0.36, 1.15, rnd, (0, 0, 0), slab_tone(rnd, 0.6), moss=0.0)
    rock_slab(p, 0.05, -0.6, 1.55, 0.55, 0.85, rnd, (5, 0, -3), slab_tone(rnd, 0.4), moss=0.0)
    p.add(span_box(-0.92, 0.92, 0.0, 0.06, -1.08, -0.04, 0.02), lin("#8fb556") + [0.0], mat="lip_grass", jitter=0.03)
    p.add(tube([(-0.95, 0.02, -1.1), (0.0, 0.03, -1.14), (0.95, 0.02, -1.1)], 0.06, 6, True, flat=0.7), lin("#86ad50") + [0.0], mat="lip_grass", jitter=0.0)
    rock_slab(p, 0.58, 0.17, 0.46, 0.32, 0.4, rnd, (0, 18, 3), slab_tone(rnd, 0.8), moss=0.5)
    grass_tuft(p, -0.6, 0.05, -0.7, rnd, 1.1)
    flowers(p, -0.55, 0.0, -0.85, rnd, 4)
    ivy(p, -0.5, -0.1, 1.0, rnd, lambda x_, y_: -1.16)
    return p


def piece_boulder(name, seed, size=2.4):
    """Chunky slab boulder (> 2 m: climbable per the pitch) made of 4-6 leaning slabs with moss caps."""
    rnd = R(seed)
    p = Piece(name)
    n = rnd.randint(4, 6)
    for k in range(n):
        w, h, d = size * rnd.uniform(0.45, 0.75), size * rnd.uniform(0.4, 0.7) * (1.0 if k < 2 else 0.7), size * rnd.uniform(0.45, 0.7)
        cx, cz = rnd.uniform(-size * 0.25, size * 0.25), rnd.uniform(-size * 0.25, size * 0.25)
        cy = h / 2 + (size * 0.35 if k >= n - 2 else 0.0)
        rock_slab(p, cx, cy, w, h, d, rnd, (rnd.uniform(-10, 10), rnd.uniform(0, 90), rnd.uniform(-12, 12)), slab_tone(rnd, cy / size), moss=0.8)
    return p


def piece_scree(name, seed):
    """Scree skirt: 3.5 x 2 m of tumbled small slabs and grass, walkable (not climbable)."""
    rnd = R(seed)
    p = Piece(name)
    for k in range(14):
        s = rnd.uniform(0.25, 0.6)
        x, z = rnd.uniform(-1.7, 1.7), rnd.uniform(-1.9, -0.1)
        rock_slab(p, x, s * 0.2, s * 1.3, s * 0.55, s, rnd, (rnd.uniform(-15, 15), rnd.uniform(0, 90), rnd.uniform(-15, 15)), slab_tone(rnd, 0.3), moss=0.25)
    for k in range(4):
        grass_tuft(p, rnd.uniform(-1.6, 1.6), 0.0, rnd.uniform(-1.8, -0.2), rnd)
    return p


def piece_foot(name, seed, W=6.0):
    """Talus at the bottom of a column: a lumpy grass slope from ~1.8 m against the face down to the lawn ~4.5 m out, with
    tumbled scree and a couple of fallen blocks lying on it, so the cliff merges into the ground. Same position as the wall."""
    rnd = R(seed)
    p = Piece(name)
    nx, nz = 12, 8
    z_wall, z_out = -D0 + 0.6, -D0 - 4.2

    def hgt(x, z):
        t = (z - z_out) / (z_wall - z_out)                 # 0 at the toe, 1 at the wall
        return max(0.0, 1.9 * t ** 1.6 + 0.12 * math.sin(x * 1.7 + z * 0.9) * t + 0.06 * math.sin(x * 4.1))
    bm = bmesh.new()
    grid = [[bm.verts.new((-W / 2 - 0.2 + (W + 0.4) * i / nx, 0.0, z_out + (z_wall - z_out) * j / nz)) for j in range(nz + 1)] for i in range(nx + 1)]
    for row in grid:
        for v in row:
            v.co.y = hgt(v.co.x, v.co.z) - (0.05 if v.co.z < z_out + 0.3 else 0.0)
    for i in range(nx):
        for j in range(nz):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.normal_update()
        if f.normal.y < 0:
            f.normal_flip()
    n0 = len(p.bm.faces)
    p.add(bm, [1, 1, 1, 0], mat="lip_grass", jitter=0.0, sharp=80.0)
    g1, g2, dirt = lin("#8fb556"), lin("#7aa04a"), lin("#a89276")
    p.bm.faces.ensure_lookup_table()
    for fi in range(n0, len(p.bm.faces)):
        for lp in p.bm.faces[fi].loops:
            co = lp.vert.co
            t = (co.z - z_out) / (z_wall - z_out)
            c = mixc(mixc(g1, g2, 0.5 + 0.5 * math.sin(co.x * 2.3 + co.z)), dirt, ss(0.55, 0.95, t + 0.1 * math.sin(co.x * 3.0)))
            lp[p.cl] = (c[0], c[1], c[2], 1.0)
    for k in range(18):
        s_ = rnd.uniform(0.25, 0.7) if k > 2 else rnd.uniform(1.0, 1.5)
        x = rnd.uniform(-W / 2, W / 2)
        z = rnd.uniform(z_out + 0.8, z_wall - 0.2) if k > 2 else rnd.uniform(z_wall - 1.6, z_wall - 0.4)
        rock_slab(p, x, hgt(x, z) + s_ * 0.18, s_ * 1.25, s_ * 0.6, s_, rnd,
                  (rnd.uniform(-18, 18), rnd.uniform(0, 90), rnd.uniform(-18, 18)), slab_tone(rnd, 0.1), moss=0.4, zc=z)
    for k in range(6):
        x, z = rnd.uniform(-W / 2 + 0.3, W / 2 - 0.3), rnd.uniform(z_out + 0.4, z_wall - 1.0)
        grass_tuft(p, x, hgt(x, z), z, rnd, 1.1)
    return p


def piece_smooth(name, H, seed, W=6.0):
    """Non-climbable: a dark wet grey-green slate face worn smooth by water. Rounded water-worn bulges, edges that roll back into
    the slope (no rectangle), a ragged rounded top, a streaky sheen, moss along the edges and two thin trickles."""
    rnd = R(seed)
    p = Piece(name)
    p.add(span_box(-W / 2 + 0.6, W / 2 - 0.6, 0.0, H - 0.4, -1.0, -0.03, 0.0), lin("#33403a") + [0.0], mat="polished_wet_gloss", jitter=0.0)
    bumps = [(rnd.uniform(-W / 2 + 0.8, W / 2 - 0.8), rnd.uniform(0.6, H - 0.6), rnd.uniform(0.7, 1.4), rnd.uniform(0.15, 0.35)) for _ in range(7)]

    def surf(x, y):
        u = (x + W / 2) / W
        roll = 1.0 - ss(0.0, 0.16, u) * ss(0.0, 0.16, 1.0 - u)            # 1 at the side edges -> rolls back into the slope
        z = -1.5 + 1.2 * roll ** 1.5 - 0.05 * math.sin(x * 2.1 + 0.4 * math.sin(y))
        for (bx, by, br, bh) in bumps:
            z -= bh * math.exp(-((x - bx) ** 2 + (y - by) ** 2 * 0.6) / (br * br))
        return z

    def top(x):
        return H - 0.35 + 0.35 * math.sin((x + W / 2) / W * math.pi) + 0.15 * math.sin(x * 2.7)
    nx, ny = 22, 14
    bm = bmesh.new()
    grid = []
    for i in range(nx + 1):
        row = []
        for j in range(ny + 1):
            x = -W / 2 + W * i / nx
            y = top(x) * j / ny
            if i in (0, nx):
                x *= 1.0 - 0.07 * (1 + math.sin(y * 1.3 + i))      # wavy side outline
            row.append(bm.verts.new((x, y, surf(x, y))))
        grid.append(row)
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    # round top rolling back over the crest
    crest = [bm.verts.new((-W / 2 + W * i / nx, top(-W / 2 + W * i / nx) + 0.25, -0.5)) for i in range(nx + 1)]
    for i in range(nx):
        bm.faces.new((grid[i][ny], grid[i + 1][ny], crest[i + 1], crest[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.normal_update()
    if sum(f.normal.z for f in bm.faces) > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    n0 = len(p.bm.faces)
    p.add(bm, [1, 1, 1, 0], mat="polished_wet_gloss", jitter=0.0, sharp=89.0)
    dark, mid, light = lin("#3a4741"), lin("#566760"), lin("#8fa099")   # dark wet grey-green slate
    p.bm.faces.ensure_lookup_table()
    for fi in range(n0, len(p.bm.faces)):
        for lp in p.bm.faces[fi].loops:
            co = lp.vert.co
            st = 0.5 + 0.5 * math.sin(co.x * 7.5 + 1.4 * math.sin(co.y * 0.9))
            c = mixc(dark, mid, st * 0.75)
            c = mixc(c, light, 0.3 * ss(0.88, 1.0, st) * ss(0.2, 0.8, co.y / H))
            lp[p.cl] = (c[0], c[1], c[2], 1.0)
    # moss along the side edges and crest
    for k in range(16):
        side = k % 3
        if side == 2:
            x = rnd.uniform(-W / 2 + 0.3, W / 2 - 0.3); y = top(x) + 0.15
        else:
            x = (-1 if side == 0 else 1) * rnd.uniform(W / 2 - 0.55, W / 2 - 0.2); y = rnd.uniform(0.3, H - 0.6)
        p.add(blob((x, y, surf(x, y) + 0.02), (rnd.uniform(0.2, 0.38), rnd.uniform(0.12, 0.3), 0.12), 1, 0.25, rnd.randint(0, 999)),
              lin(rnd.choice(["#4f7a36", "#5f8a3a", "#6a9440"])) + [0.0], mat="moss_tuft", jitter=0.05)
    for tx0 in (-1.1, 1.3):
        pts = [(tx0 + 0.1 * math.sin(j * 0.9 + tx0), top(tx0) * (1 - j / 14), 0.0) for j in range(15)]
        pts = [(x_, y_, surf(x_, y_) - 0.03) for (x_, y_, _z) in pts]
        p.add(tube(pts, 0.045, 5, True, flat=0.35, up=(0, 0, 1)), lin("#cfe8f2") + [0.0], mat="trickle_gloss", jitter=0.0)
    return p


def shade(p):
    """Facing shade on rock faces: sunlit tops lighter and warmer, undersides and the deep backing darker (painted AO)."""
    if ROCK not in p.mats:
        return
    mi = p.mats.index(ROCK)
    for f in p.bm.faces:
        if f.material_index != mi:
            continue
        f.normal_update()
        n = f.normal
        if n.y > 0.55:
            k, warm = 1.16, (1.05, 1.0, 0.9)
        elif n.y < -0.35:
            k, warm = 0.62, (1.0, 1.0, 1.0)
        elif abs(n.x) > 0.6:
            k, warm = 0.84, (1.0, 1.0, 1.0)
        else:
            k, warm = 1.0, (1.0, 1.0, 1.0)
        for lp in f.loops:
            c = lp[p.cl]
            ao = 0.72 if lp.vert.co.z > -0.9 and n.z > 0.5 else (0.8 if lp.vert.co.z > -0.9 else 1.0)
            lp[p.cl] = (c[0] * k * warm[0] * ao, c[1] * k * warm[1] * ao, c[2] * k * warm[2] * ao, c[3])


PIECES = {
    # name: (builder, climbable, nominal size [w, h, d])
    "cliff_wall_4": (lambda: piece_wall("cliff_wall_4", 4.0, 11, cascades=1), True, [6, 4, 2.2]),
    "cliff_wall_6": (lambda: piece_wall("cliff_wall_6", 6.0, 12), True, [6, 6, 2.6]),
    "cliff_wall_8a": (lambda: piece_wall("cliff_wall_8a", 8.0, 13, cascades=2), True, [6, 8, 2.7]),
    "cliff_wall_8b": (lambda: piece_wall("cliff_wall_8b", 8.0, 14), True, [6, 8, 2.7]),
    "cliff_corner_out_8": (lambda: piece_corner("cliff_corner_out_8", 8.0, 21), True, [3, 8, 3]),
    "cliff_corner_in_8": (lambda: piece_corner("cliff_corner_in_8", 8.0, 22, inner=True), True, [3, 8, 3]),
    "cliff_cap": (lambda: piece_cap("cliff_cap", 31), False, [6, 1.5, 3.3]),
    "cliff_ledge": (lambda: piece_ledge("cliff_ledge", 41), False, [1.95, 0.9, 1.15]),
    "cliff_boulder": (lambda: piece_boulder("cliff_boulder", 51), True, [2.4, 2.4, 2.4]),
    "cliff_scree": (lambda: piece_scree("cliff_scree", 52), False, [3.5, 0.5, 2.0]),
    "cliff_foot": (lambda: piece_foot("cliff_foot", 53), False, [6.4, 1.9, 4.8]),
    "cliff_wall_smooth_6": (lambda: piece_smooth("cliff_wall_smooth_6", 6.0, 61), False, [6, 6, 1.6]),
}


def export_piece(piece, name, climbable, size):
    shade(piece)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob = hkit._to_object(piece)
    ob["climbable"] = bool(climbable)
    ob["kit"] = "cliff"
    ob["size_m"] = list(size)
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_normals=True, export_apply=True, export_yup=True, export_materials="EXPORT",
                              export_extras=True, use_selection=False)
    tris = sum(len(pl.vertices) - 2 for pl in ob.data.polygons)
    print("[cliffs] wrote %s  tris=%d  climbable=%s" % (path, tris, climbable))
    return tris


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    meta = {}
    jpath = os.path.join(OUT_DIR, "cliffs.json")
    if os.path.exists(jpath):
        meta = json.load(open(jpath)).get("pieces", {})
    for name, (fn, climb, size) in PIECES.items():
        if want and name not in want:
            continue
        t = export_piece(fn(), name, climb, size)
        meta[name] = {"climbable": climb, "size_m": size, "tris": t}
        if name in TOP_FRONT:
            meta[name]["base_front_m"] = D0
            meta[name]["top_front_m"] = TOP_FRONT[name]
    json.dump({"kit": "cliff", "spec": "v32", "version": 2,
               "notes": "face looks -Z; back plane z=0; origin bottom centre; walls 6 m wide (masses overlap seams slightly); "
                        "battered faces: stack the next piece at z += (base_front_m - top_front_m of the piece below) so ledges recess; "
                        "cliff_foot sits at the bottom of a column at the same position; climbable -> set the `climbable` physics "
                        "layer bit (CLIMBING_PITCH 4.1). Node metadata `extras` carries the same flag.",
               "pieces": meta}, open(jpath, "w"), indent=1)
