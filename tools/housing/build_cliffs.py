"""Cliff kit for the 800 m map (SPEC v32, AD-approved chunky-slab language: team/review/climb_concept_v1.png,
team/design/CLIMBING_PITCH.md) -> assets/custom/environment/cliffs/<name>.glb + cliffs.json.
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_cliffs.py [name ...]

v2 (producer review of v1 "reads as a castle wall"): irregular strata from a random split of the face (slabs of varied
thickness, tilted 5-15 deg along a shared dip, stepping in/out 0.3-1.5 m, a few monoliths spanning 2-3 strata), broken top
and side silhouettes, overhang near the top of tall pieces, rock-filled backing (no dark voids), cascading ivy clumps from the
lip and ledges, moss caps on the top of every lip, warm-sandstone-to-grey slabs shaded by facing (sunlit tops, darker
crevices/undersides), a soft overhanging grass lip on the cap, a battered foot piece.

v4 (AD round 84 kit polish): masses taper, break at an angle, a few lean and their corners are chipped; moss is a painted cap
draped over each ledge and creeping down the face (projected onto the rock); vines are stems with mixed leaf sizes plus strands that
hang free; rubble is mixed sizes, half-buried with grass growing between; the dark smooth "wet slate" piece is removed from the kit.

Contract (unchanged): Godot space, metres. The climb face looks toward -Z; the back of every wall piece is the plane z = 0 (bury it
in the slope); origin at the bottom centre of that back plane; walls are 6 m wide and 4 / 6 / 8 m tall so they stack into 17-40 m
bands and sit side by side every 6 m (slabs overlap the seams a little on purpose). Corners 3 x 3 m footprints. New: cliff_foot
(place at the bottom of a column, same position as the wall).
Materials (Lookdev.apply(node, "nature")):
  stone_cream_cliff   climbable rock: stone shader + smooth cream stone set, vertex colour = slab tone x facing shade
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
        # soft painted cap: a squashed lumpy dome hugging the top, spilling a little over the front edge
        mw, md = w * rnd.uniform(0.5, 0.85), min(d, 0.9) * rnd.uniform(0.55, 0.9)
        mc = (rnd.uniform(-w * 0.1, w * 0.1), h / 2 - 0.01, -d / 2 + md / 2 + 0.02)
        parts.append((blob(mc, (mw / 2, 0.06, md / 2), 1, 0.25, rnd.randint(0, 999)), lin(rnd.choice(["#7fa84a", "#8fb556", "#86ad50"])) + [0.0], "moss_tuft"))
        if rnd.random() < lip + 0.25:
            parts.append((blob((mc[0] + rnd.uniform(-mw * 0.2, mw * 0.2), h / 2 - 0.08, -d / 2 - 0.01), (mw * rnd.uniform(0.18, 0.32), 0.1, 0.04), 1, 0.3,
                               rnd.randint(0, 999)), lin(rnd.choice(["#6f9a40", "#5f8a3a"])) + [0.0], "moss_tuft"))
    for b_, c_, m_ in parts:
        tx(b_, loc=(cx, cy, -d / 2 if zc is None else zc), rot=rot)
        p.add(b_, c_, mat=m_, jitter=0.0)


def mass(p, x0, x1, y0, y1, zb, zt, rnd, col, facet=0.22, lean=None, maxdrop=1.4):
    """A big faceted rock mass: convex hull of jittered points between the backing (z = -0.3) and a front that is zb out at the
    bottom and zt out at the top (batter). v4 (AD r84): the top tapers in (0-30 %), breaks at an angle (one top corner dropped),
    ~1 in 5 masses lean sideways 3-7 deg toward the piece centre, and front corners are chipped (the hull cuts a facet)."""
    w, h = x1 - x0, y1 - y0
    cx = (x0 + x1) / 2
    taper = rnd.uniform(0.1, 0.35) if rnd.random() < 0.85 else 0.0
    drop = [rnd.uniform(0.2 * maxdrop, min(maxdrop, h * 0.25)) if rnd.random() < 0.65 else 0.0 for _ in range(2)]   # angled break
    if lean is None:
        lean = 0.0
        if rnd.random() < 0.22 and h > 2.0:
            lean = math.tan(math.radians(rnd.uniform(3, 7))) * (1 if rnd.random() < 0.5 else -1)
            lean = max(-0.45 / h, min(0.45 / h, lean))

    def warp(x, y, u):
        t = (y - y0) / h
        x = cx + (x - cx) * (1.0 - taper * t)
        x += lean * (y - y0)
        y -= drop[0] * (1 - u) * ss(0.6, 1.0, t) + drop[1] * u * ss(0.6, 1.0, t)
        return x, y
    pts = []
    for (bx, by) in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        u = 0.0 if bx == x0 else 1.0
        pts.append(warp(bx, by, u) + (-0.3,))
    for u in (0.0, 0.5, 1.0):
        for v in (0.0, 0.5, 1.0):
            edge = (u in (0.0, 1.0)) + (v in (0.0, 1.0))
            ins = facet * edge * rnd.uniform(0.4, 1.0)
            x = x0 + w * u + (ins * w * 0.25 if u == 0 else -ins * w * 0.25 if u == 1 else rnd.uniform(-0.15, 0.15) * w)
            y = y0 + h * v + (ins * 0.6 if v == 0 else -ins * 0.6 if v == 1 else rnd.uniform(-0.12, 0.12) * h)
            z = min(-(zb + (zt - zb) * v) + rnd.uniform(-0.2, 0.25) + ins * 0.8, -0.35)
            x, y = warp(x, y, u)
            if edge == 2 and rnd.random() < 0.55:          # chip the corner: three points pulled back along its edges
                c = rnd.uniform(0.3, min(0.9, w * 0.35, h * 0.22))
                sx = 1 if u == 0 else -1
                sy = 1 if v == 0 else -1
                pts += [(x + sx * c, y, z), (x, y + sy * c, z), (x, y, min(z + c, -0.35))]
            else:
                pts.append((x, y, z))
    for _ in range(3):
        u = rnd.uniform(0.1, 0.9)
        x, y = warp(x0 + w * u, rnd.choice((y0, y1)), u)
        pts.append((x, y, -rnd.uniform(0.4, max(0.5, (zb + zt) / 2 - 0.2))))
    bm = bmesh.new()
    vs = [bm.verts.new(q) for q in pts]
    res = bmesh.ops.convex_hull(bm, input=vs)
    bmesh.ops.delete(bm, geom=list(set(res.get("geom_interior", []) + res.get("geom_unused", []))), context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bevel(bm, min(rnd.uniform(0.05, 0.14), w * 0.05, h * 0.05), 1)
    p.add(bm, col, mat=ROCK, jitter=0.0, sharp=35.0)


MOSS_TOP, MOSS_MID, MOSS_EDGE = lin("#88a856"), lin("#6f9446"), lin("#587a3a")


def down_hit(tree, x, z, y_from, y_min):
    """Highest upward-facing surface below y_from at (x, z), skipping undersides (rays may start inside an upper mass)."""
    y_ = y_from
    for _ in range(6):
        hit = tree.ray_cast(Vector((x, y_, z)), Vector((0, -1, 0)), y_ - y_min)
        if hit[0] is None:
            return None
        if hit[1].y > 0.3:
            return hit[0].y
        y_ = hit[0].y - 0.002
    return None


def moss_cap(p, x0, x1, y, z_front, depth, rnd, creep=(0.25, 0.9), tree=None):
    """Painted moss cap (AD r84): a soft sheet over the rock top that rolls over the lip and creeps down the face in uneven
    tongues, thinning and darkening toward the edge. One regular grid per cap (rows: back of the top -> lip -> down the
    face); every vertex is snapped to the nearest rock surface and lifted 5 cm along its normal, so it hugs the stone."""
    from mathutils.bvhtree import BVHTree
    if tree is None:
        p.bm.normal_update()
        tree = BVHTree.FromBMesh(p.bm)
    w = (x1 - x0) * rnd.uniform(0.6, 0.95)
    cx = (x0 + x1) / 2 + rnd.uniform(-0.12, 0.12) * (x1 - x0)
    nx = max(5, int(w / 0.25))
    ph = rnd.uniform(0, 6.28)
    TOP = (1.0, 0.65, 0.35, 0.12)                 # fractions of the top depth behind the lip
    FACE = (0.1, 0.35, 0.7, 1.0)                  # fractions of the tongue length down the face
    cols_ = []
    for i in range(nx + 1):
        u = i / nx
        end = math.sin(math.pi * u) ** 0.6       # 0 at the ends -> rounded outline
        x = cx - w / 2 + w * u + rnd.uniform(-0.03, 0.03)
        lip = None
        for j in range(12):                       # the real lip: first upward-facing top scanning from the front
            zz = z_front - 0.9 + j * 0.15
            h_ = down_hit(tree, x, zz, y + 0.9, y - 1.6)
            if h_ is not None:
                lip = (h_, zz)
                break
        if lip is None:
            cols_.append(None)
            continue
        yt, zl = lip
        cr = max(0.12, (creep[0] + (creep[1] - creep[0]) * (0.5 + 0.5 * math.sin(u * 7.0 + ph) * math.sin(u * 3.1 + ph * 0.7))) * end)
        dp = max(0.1, depth * (0.35 + 0.65 * end))
        pts = [(x, yt + 0.05, zl + dp * t) for t in TOP] + [(x, yt - 0.02, zl - 0.06)] + [(x, yt - cr * t, zl - 0.05) for t in FACE]
        snapped = []
        for q in pts:
            loc, nrm, _i, dist = tree.find_nearest(Vector(q), 0.7)
            snapped.append(None if loc is None else (loc + nrm * 0.05))
        cols_.append(snapped)
    nrow = len(TOP) + 1 + len(FACE)
    rowcol = [mixc(MOSS_TOP, MOSS_MID, 0.6 * k / len(TOP)) for k in range(len(TOP))] + [MOSS_MID] + \
             [mixc(MOSS_MID, MOSS_EDGE, (k + 1) / len(FACE)) for k in range(len(FACE))]
    bm = bmesh.new()
    cl = bm.loops.layers.float_color.new("Color")
    vv = [[(bm.verts.new(q) if q is not None else None) for q in c] if c else None for c in cols_]
    for i in range(nx):
        a_, b_ = vv[i], vv[i + 1]
        if a_ is None or b_ is None:
            continue
        for k in range(nrow - 1):
            quad = (a_[k], b_[k], b_[k + 1], a_[k + 1])
            if None in quad:
                continue
            f = bm.faces.new(quad)
            for lp, kk in zip(f.loops, (k, k, k + 1, k + 1)):
                c = rowcol[kk]
                lp[cl] = (c[0], c[1], c[2], 1.0)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    if not bm.faces:
        bm.free()
        return
    bm.normal_update()                           # winding: +x then back->lip->down => normals up / toward -Z
    if sum(f.normal.y - f.normal.z for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    lips = [v.co.copy() for c in vv if c for v in [c[len(TOP)]] if v is not None and v.is_valid]
    fcols = [[tuple(lp[cl]) for lp in f.loops] for f in bm.faces]
    n0 = len(p.bm.faces)
    p.add(bm, [1, 1, 1, 0], mat="moss_tuft", jitter=0.0, sharp=80.0)
    p.bm.faces.ensure_lookup_table()
    for fi, fc in zip(range(n0, len(p.bm.faces)), fcols):      # keep the painted gradient (Piece.add sets a flat colour)
        for c_, b_ in zip(fc, p.bm.faces[fi].loops):
            b_[p.cl] = c_
    for _ in range(min(len(lips), rnd.randint(1, 3))):         # a few soft clumps along the lip
        q = rnd.choice(lips)
        p.add(blob((q[0], q[1] + 0.02, q[2] - 0.02), (rnd.uniform(0.1, 0.2), 0.07, 0.05), 1, 0.3, rnd.randint(0, 999)),
              MOSS_EDGE + [0.0], mat="moss_tuft", jitter=0.05)


D0 = 2.8          # how far the face stands out of the back plane at the bottom of a piece (m)


def wall_face(p, x0, x1, H, rnd, overhang=True):
    """Few big masses (primary 3-8 m, secondary 1-2 m) in 1-3 tiers. Each tier is battered back 8-18 deg (a 72-82 deg face)
    and recessed 0.3-0.6 m from the one below, so ledges step back as the cliff rises; vertical fissures between masses show
    the darker backing; one buttress may run the full height. Returns (ledges, front_fn, top_front)."""
    core = span_box(x0, x1, 0.0, H, -1.0, -0.03, 0.0)     # full-height rock backing: no see-through slits between stacked pieces
    p.add(core, [c * 0.62 for c in mixc(GREY, SAND, 0.3)] + [0.0], mat=ROCK, jitter=0.0)
    ntier = 1 if H <= 4 else (2 if H <= 6 else rnd.choice((2, 3)))
    cuts = sorted(rnd.uniform(0.32, 0.68) * H for _ in range(ntier - 1)) if ntier > 1 else []
    ys = [0.0] + cuts + [H]
    batter = math.tan(math.radians(rnd.uniform(5, 10)))   # 80-85 deg face, plus the tier recesses
    recess = [rnd.uniform(0.2, 0.35) for _ in range(ntier)]
    total = H * batter + sum(recess[:-1])
    if total > D0 - 1.5:                                   # keep the top tier >= 1.5 m proud of the backing
        k = (D0 - 1.5) / total
        batter *= k
        recess = [r_ * k for r_ in recess]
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
            mass(p, mx0, mx1, ty0 - (0.05 if i else 0.0), top, zb + oz, ztop + oz, rnd, slab_tone(rnd, (ty0 + ty1) / 2 / H),
                 maxdrop=1.6 if i == ntier - 1 else 0.5)
            if i < ntier - 1 or rnd.random() < 0.5:
                ledges.append((mx0, mx1, top, -(ztop + oz)))
            x += w
        d = zt - recess[i]
    from mathutils.bvhtree import BVHTree
    p.bm.normal_update()
    tree = BVHTree.FromBMesh(p.bm)
    for (lx0, lx1, ly, lz) in ledges:
        if rnd.random() < (0.85 if ly < H - 0.2 else 0.6):
            moss_cap(p, lx0, lx1, ly, lz, rnd.uniform(0.45, 0.85), rnd, tree=tree)
    # a few small detail blocks resting on ledges (dropped onto the real rock top, skipped where there is none)
    p.bm.normal_update()
    tree = BVHTree.FromBMesh(p.bm)
    for _ in range(rnd.randint(2, 4)):
        lx0, lx1, ly, lz = rnd.choice(ledges)
        s_ = rnd.uniform(0.35, 0.7)
        bx = rnd.uniform(lx0 + s_, max(lx0 + s_, lx1 - s_))
        bz = lz + s_ * 0.6
        hy = down_hit(tree, bx, bz, ly + 0.9, ly - 1.6)
        if hy is None:
            continue
        rock_slab(p, bx, hy + s_ * 0.22, s_ * 1.2, s_ * 0.6, s_, rnd,
                  (rnd.uniform(-8, 8), rnd.uniform(0, 40), rnd.uniform(-8, 8)), slab_tone(rnd, ly / H), moss=0.6, zc=bz)

    def front(x_, y_):
        for (a0, a1, zb_, zt_) in tiers:
            if a0 <= y_ <= a1 + 0.01:
                return -(zb_ + (zt_ - zb_) * (y_ - a0) / max(0.01, a1 - a0)) - 0.15
        return -D0
    return ledges, front, tiers[-1][3]


VINE_GREENS = ["#5f9a40", "#6fae4a", "#4f8a3a", "#7fb556", "#86b85c", "#557f36"]


def leaf(p, x, y, z, s, rnd, two_sided=False):
    """One leaf: a pointed oval, folded slightly along its midrib (4 tris, 8 if two-sided), facing out of the wall (-Z),
    spun to a random angle and tilted a little."""
    bm = bmesh.new()
    w = s * rnd.uniform(0.5, 0.7)
    vs = [bm.verts.new(q) for q in ((0, -s * 0.9, 0), (-w, 0.05 * s, 0.01), (0, s * 1.1, 0), (w, 0.05 * s, 0.01), (0, 0.05 * s, -0.03 * s - 0.01))]
    b_, l_, t_, r_, c_ = vs
    for tri in ((b_, c_, l_), (l_, c_, t_), (t_, c_, r_), (r_, c_, b_)):
        bm.faces.new(tri)
    bm.normal_update()
    if sum(f.normal.z for f in bm.faces) > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    if two_sided:
        cp = bmesh.ops.duplicate(bm, geom=bm.faces[:])
        bmesh.ops.reverse_faces(bm, faces=[g for g in cp["geom"] if isinstance(g, bmesh.types.BMFace)])
    tx(bm, loc=(x, y, z), rot=(rnd.uniform(-25, 25), rnd.uniform(-25, 25), rnd.uniform(0, 360)))
    p.add(bm, lin(rnd.choice(VINE_GREENS)) + [0.0], mat="vine_green", jitter=0.1, sharp=80.0)


def ivy(p, x, y_top, length, rnd, front, free=None):
    """Trailing ivy (AD r84): a thin stem that wanders down the face with leaves of mixed size (big near the top, small toward
    the tip, uneven spacing), a few sparse sub-strands, and 1-2 strands that hang free of the rock under their own weight."""
    step = 0.16
    n = max(4, int(length / step))
    xx = x
    path = []
    for i in range(n + 1):
        t = i / n
        xx += rnd.uniform(-0.05, 0.05) + 0.03 * math.sin(i * 0.7 + x)
        y = y_top - i * step
        z = front(xx, y) - 0.04
        path.append((xx, y, z))
        if rnd.random() < 0.85 - 0.3 * t:
            for k in range(rnd.choice((1, 1, 2, 3)) if t < 0.5 else 1):
                s_ = rnd.choice((rnd.uniform(0.06, 0.1), rnd.uniform(0.1, 0.17), rnd.uniform(0.17, 0.26))) * (1.15 - 0.55 * t)
                leaf(p, xx + rnd.uniform(-0.18, 0.18) * (1.2 - t), y + rnd.uniform(-0.07, 0.07), z - 0.02 - rnd.uniform(0.0, 0.05), s_, rnd)
    p.add(tube(path, 0.014, 4, True), lin("#5d6a3a") + [0.0], mat="vine_green", jitter=0.0)
    nfree = rnd.choice((1, 1, 2)) if free is None else free
    for _ in range(nfree):
        j = rnd.randint(0, max(0, n // 3))
        sx, sy, sz = path[j]
        L = rnd.uniform(0.8, min(2.2, max(0.9, sy - 0.2)))
        out = rnd.uniform(0.15, 0.35)
        fp = []
        m = max(4, int(L / 0.14))
        for i in range(m + 1):
            t = i / m
            fp.append((sx + 0.06 * math.sin(t * 5 + sx), sy - L * t, sz - out * math.sin(min(1.0, t * 2.2) * math.pi / 2)))
            if i and rnd.random() < 0.6:
                leaf(p, fp[-1][0] + rnd.uniform(-0.05, 0.05), fp[-1][1], fp[-1][2], rnd.uniform(0.06, 0.14) * (1.1 - 0.5 * t), rnd, True)
        p.add(tube(fp, 0.01, 4, True), lin("#5d6a3a") + [0.0], mat="vine_green", jitter=0.0)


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


def rubble_size(rnd, k):
    """Mixed sizes: a couple of big fallen blocks, some mid stones, lots of small ones."""
    r = rnd.random() if k > 1 else 0.0
    return rnd.uniform(0.9, 1.4) if r < 0.15 else (rnd.uniform(0.4, 0.8) if r < 0.5 else rnd.uniform(0.15, 0.4))


def rubble(p, x, y, z, s_, rnd):
    """One piece of fallen rock, half-buried: random proportions (slab, chunk or rounded stone), sunk 35-55 % into the ground,
    tilted, with grass growing up round it."""
    kind = rnd.random()
    if kind < 0.35:         # rounded stone
        sink = rnd.uniform(0.35, 0.55)
        hh = s_ * rnd.uniform(0.45, 0.7)
        p.add(blob((x, y + hh * (0.5 - sink), z), (s_ * rnd.uniform(0.45, 0.6), hh / 2, s_ * rnd.uniform(0.4, 0.55)), 1, 0.18, rnd.randint(0, 999)),
              slab_tone(rnd, 0.1), mat=ROCK, jitter=0.0, sharp=50.0)
    else:
        w = s_ * rnd.uniform(0.8, 1.5)
        h = s_ * (rnd.uniform(0.3, 0.5) if kind < 0.7 else rnd.uniform(0.6, 0.9))
        d = s_ * rnd.uniform(0.7, 1.1)
        sink = rnd.uniform(0.35, 0.55)
        rock_slab(p, x, y + h * (0.5 - sink), w, h, d, rnd, (rnd.uniform(-20, 20), rnd.uniform(0, 180), rnd.uniform(-20, 20)),
                  slab_tone(rnd, 0.1), moss=0.45 if s_ > 0.35 else 0.1, zc=z)
    if s_ > 0.3:
        for _ in range(rnd.randint(1, 3)):
            a_ = rnd.uniform(0, 6.28)
            grass_tuft(p, x + math.cos(a_) * s_ * 0.55, y, z + math.sin(a_) * s_ * 0.5, rnd, rnd.uniform(0.7, 1.1))


def piece_scree(name, seed):
    """Scree skirt: 3.5 x 2 m of tumbled small slabs and grass, walkable (not climbable)."""
    rnd = R(seed)
    p = Piece(name)
    for k in range(11):
        x, z = rnd.uniform(-1.6, 1.6), rnd.uniform(-1.8, -0.2)
        rubble(p, x, 0.0, z, rubble_size(rnd, k), rnd)
    for k in range(9):
        grass_tuft(p, rnd.uniform(-1.6, 1.6), 0.0, rnd.uniform(-1.8, -0.2), rnd, rnd.uniform(0.8, 1.3))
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
    for k in range(15):
        s_ = rubble_size(rnd, k)
        x = rnd.uniform(-W / 2, W / 2)
        # big blocks rest high on the talus against the face, small stuff trickles down to the toe
        z = rnd.uniform(z_wall - 1.8, z_wall - 0.4) if s_ > 0.9 else rnd.uniform(z_out + 0.6, z_wall - 0.3)
        rubble(p, x, hgt(x, z), z, s_, rnd)
    for k in range(14):
        x, z = rnd.uniform(-W / 2 + 0.3, W / 2 - 0.3), rnd.uniform(z_out + 0.4, z_wall - 0.4)
        grass_tuft(p, x, hgt(x, z), z, rnd, rnd.uniform(0.8, 1.4))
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
    meta.pop("cliff_wall_smooth_6", None)
    json.dump({"kit": "cliff", "spec": "v32", "version": 4,
               "notes": "face looks -Z; back plane z=0; origin bottom centre; walls 6 m wide (masses overlap seams slightly); "
                        "battered faces: stack the next piece at z += (base_front_m - top_front_m of the piece below) so ledges recess; "
                        "cliff_foot sits at the bottom of a column at the same position; climbable -> set the `climbable` physics "
                        "layer bit (CLIMBING_PITCH 4.1). Node metadata `extras` carries the same flag.",
               "pieces": meta}, open(jpath, "w"), indent=1)
