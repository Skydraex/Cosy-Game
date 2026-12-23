"""Housing showcases (SPEC v24, team/inbox/housing.md) -> assets/custom/housing/showcase/<id>.glb
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_showcase.py [id ...]

Contract (housing_showcase.gd `_art_case`): Godot space, metres, origin at the base centre, FRONT = +Z.
  root mesh      frame, stand / cabinet / plinth, sand or soil, pebbles, rocks, plants, flowers (kit hs_* materials)
  child "Glass"  the panes (the code puts its transparent glass material on it)
  child "Water"  the water volume, origin at its centre (the code puts its water shader on it)
  Empty "Inner"  box Empty: position = centre, scale = HALF extents of the volume the fish / bugs may use
  Empty "AirStone" (tanks) the bubble source on the sand
Sizes follow HousingShowcase.VARIANTS (case size + stand height). The bug house's collision stays in code (doorways 1.3 m).
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import hkit
from hkit import *  # noqa

R = random.Random
OUT_DIR = os.path.join(ROOT, "assets", "custom", "housing", "showcase")
EMPTIES = {}          # piece name -> [(name, pos, half_extents)]


def rgb(h):
    return Col(lin(h) + [0.0])


SAND, SAND2 = rgb("#e6d2a2"), rgb("#d6bd88")
PEBBLES = ["#a59a8a", "#8f8a82", "#b8ab98", "#7f7a74", "#c9b9a0"]
PAINT_SAGE, PAINT_CREAM = rgb("#a9c3a0"), rgb("#efe4cc")
LEAF = ["#4f8a46", "#5f9a48", "#6fae4a", "#3f7a44", "#7fb556"]
WEED = ["#3f8a5a", "#4f9a62", "#5fae6a", "#7fbe72", "#3a7a50"]


# ------------------------------------------------------------------ shared parts
def two_sided(bm):
    """Duplicate the faces with flipped winding so a thin leaf shows from both sides (kit materials cull back faces)."""
    d = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])
    bmesh.ops.reverse_faces(bm, faces=[g for g in d["geom"] if isinstance(g, bmesh.types.BMFace)])
    return bm


def glass_case(p, x0, x1, y0, y1, z0, z1, roof=None):
    """Panes as one child mesh "Glass" (a thin-walled box, open top unless roof). roof = (ridge height above y1) pitched."""
    g = p.child("Glass")
    t = 0.006
    g.add(span_box(x0, x1, y0, y1, z1 - t, z1, 0.0), C("glass"), mat="hs_glass", jitter=0.0)      # front
    g.add(span_box(x0, x1, y0, y1, z0, z0 + t, 0.0), C("glass"), mat="hs_glass", jitter=0.0)      # back
    g.add(span_box(x0, x0 + t, y0, y1, z0, z1, 0.0), C("glass"), mat="hs_glass", jitter=0.0)
    g.add(span_box(x1 - t, x1, y0, y1, z0, z1, 0.0), C("glass"), mat="hs_glass", jitter=0.0)
    if roof:
        hz = (z1 - z0) / 2
        L = math.hypot(hz, roof)
        a = math.degrees(math.atan2(roof, hz))
        zc = (z0 + z1) / 2
        for s in (-1, 1):
            g.add(rbox((x1 - x0, t, L), (0, y1 + roof / 2, zc + s * hz / 2), 0.0, 1, rot=(s * a, 0, 0)), C("glass"), mat="hs_glass", jitter=0.0)
        for x in (x0, x1):   # gable triangles
            bm = bmesh.new()
            vs = [bm.verts.new(q) for q in ((x, y1, z0), (x, y1, z1), (x, y1 + roof, zc))]
            bm.faces.new(vs)
            bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=t)
            g.add(bm, C("glass"), mat="hs_glass", jitter=0.0)
    return g


def water(p, x0, x1, y0, y1, z0, z1):
    """Child "Water": the water volume, object origin at its centre (the showcase water shader works in object space)."""
    w = p.child("Water")
    w.add(span_box(x0, x1, y0, y1, z0, z1, 0.0), rgb("#7fc4c8"), mat="hs_main", jitter=0.0)
    w.origin = ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
    return w


def frame_rails(p, x0, x1, y, z0, z1, th, col, mat=None, w=None):
    """A rectangular rail ring at height y (rail section th x th)."""
    w = w or th
    p.add(span_box(x0 - w / 2, x1 + w / 2, y - th / 2, y + th / 2, z1 - w / 2, z1 + w / 2, th * 0.25), col, mat=mat, uv="long", jitter=0.03)
    p.add(span_box(x0 - w / 2, x1 + w / 2, y - th / 2, y + th / 2, z0 - w / 2, z0 + w / 2, th * 0.25), col, mat=mat, uv="long", jitter=0.03)
    for x in (x0, x1):
        p.add(span_box(x - w / 2, x + w / 2, y - th / 2, y + th / 2, z0 + w / 2, z1 - w / 2, th * 0.25), col, mat=mat, uv="long", jitter=0.03)


def corner_posts(p, x0, x1, y0, y1, z0, z1, w, col, mat=None):
    for x in (x0, x1):
        for z in (z0, z1):
            p.add(span_box(x - w / 2, x + w / 2, y0, y1, z - w / 2, z + w / 2, w * 0.2), col, mat=mat, uv="long", jitter=0.03)


def sand_bed(p, x0, x1, y, z0, z1, rnd, h=0.05, col=SAND, mat="hs_main", nx=10, nz=6):
    """A gently mounded bed (higher at the back) filling the tank floor."""
    bm = bmesh.new()
    grid = []
    for i in range(nx + 1):
        row = []
        for j in range(nz + 1):
            x = x0 + (x1 - x0) * i / nx
            z = z0 + (z1 - z0) * j / nz
            t = 1.0 - j / nz                                     # 1 at the back
            hh = h * (0.6 + 0.8 * t) + h * 0.25 * math.sin(i * 1.3 + rnd.random()) * (0 < i < nx and 0 < j < nz)
            row.append(bm.verts.new((x, y + hh, z)))
        grid.append(row)
    for i in range(nx):
        for j in range(nz):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    # skirt down to the floor so the side view shows a solid layer
    ring = [grid[i][0] for i in range(nx + 1)] + [grid[nx][j] for j in range(1, nz + 1)] + \
           [grid[i][nz] for i in range(nx - 1, -1, -1)] + [grid[0][j] for j in range(nz - 1, 0, -1)]
    low = [bm.verts.new((v.co.x, y, v.co.z)) for v in ring]
    for k in range(len(ring)):
        a, b = ring[k], ring[(k + 1) % len(ring)]
        la, lb = low[k], low[(k + 1) % len(ring)]
        bm.faces.new((a, b, lb, la))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.normal_update()
    p.add(bm, col, mat=mat, jitter=0.0, sharp=70, vary=lambda co: 0.94 + 0.08 * math.sin(co.x * 23 + co.z * 17))
    return lambda x, z: y + h * (0.6 + 0.8 * (1.0 - (z - z0) / (z1 - z0)))


def pebble(p, x, y, z, r, rnd, col=None):
    p.add(blob((x, y + r * 0.35, z), (r, r * 0.6, r * 0.85), 1, 0.15, rnd.randint(0, 999)),
          rgb(col or rnd.choice(PEBBLES)), mat="hs_stone", jitter=0.06, sharp=60)


def rock(p, x, y, z, r, rnd, tall=1.0):
    p.add(blob((x, y + r * 0.55 * tall, z), (r, r * 0.8 * tall, r * 0.85), 1, 0.22, rnd.randint(0, 999)),
          rgb(rnd.choice(["#a49a8c", "#b5a894", "#9a9086"])), mat="hs_stone", jitter=0.05, sharp=40)


def weed(p, x, y, z, h, rnd, n=None, col=None, width=None):
    """Aquarium plant: a clump of tall curving ribbon blades (two-sided folded leaves)."""
    n = n or rnd.randint(4, 7)
    width = width or (0.012 + h * 0.06)
    for k in range(n):
        a = rnd.uniform(0, 2 * math.pi)
        hh = h * rnd.uniform(0.6, 1.0)
        lean = rnd.uniform(0.1, 0.35) * hh
        segs = 5
        pts = []
        for s in range(segs + 1):
            t = s / segs
            pts.append((x + math.cos(a) * lean * t * t + math.sin(t * 3 + a) * 0.01, y + hh * t, z + math.sin(a) * lean * t * t))
        bm = bmesh.new()
        L, Rr = [], []
        for s, q in enumerate(pts):
            t = s / segs
            w = width * math.sin(math.pi * min(0.98, 0.15 + t * 0.85)) + 0.002
            nx_, nz_ = -math.sin(a), math.cos(a)
            L.append(bm.verts.new((q[0] - nx_ * w, q[1], q[2] - nz_ * w)))
            Rr.append(bm.verts.new((q[0] + nx_ * w, q[1], q[2] + nz_ * w)))
        for s in range(segs):
            bm.faces.new((L[s], Rr[s], Rr[s + 1], L[s + 1]))
        two_sided(bm)
        p.add(bm, rgb(col or rnd.choice(WEED)), mat="hs_main", jitter=0.08, sharp=80,
              vary=lambda co, y0=y, hh=hh: 0.7 + 0.45 * min(1.0, (co.y - y0) / hh))


def round_plant(p, x, y, z, r, rnd, n=7):
    """A low cushion plant (moss ball / java fern-like): overlapping leaf blobs."""
    for k in range(n):
        a = 2 * math.pi * k / n + rnd.random()
        rr = r * rnd.uniform(0.35, 0.6)
        p.add(blob((x + math.cos(a) * r * 0.45, y + rr * 0.7, z + math.sin(a) * r * 0.45), (rr, rr * 0.7, rr), 1, 0.25, rnd.randint(0, 999)),
              rgb(rnd.choice(LEAF)), mat="hs_main", jitter=0.08)


def flower(p, x, y, z, rnd, col, s=1.0):
    p.add(cyl((x, y, z), (x + rnd.uniform(-0.02, 0.02) * s, y + 0.12 * s, z), 0.005 * s, 0.004 * s, 5, cap=False), rgb("#5f9a48"), mat="hs_main", jitter=0.0)
    for k in range(5):
        a = 2 * math.pi * k / 5
        p.add(blob((x + math.cos(a) * 0.018 * s, y + 0.125 * s, z + math.sin(a) * 0.018 * s), (0.016 * s, 0.006 * s, 0.012 * s), 1, 0.0),
              rgb(col), mat="hs_main", jitter=0.05)
    p.add(blob((x, y + 0.13 * s, z), (0.009 * s, 0.007 * s, 0.009 * s), 1), rgb("#ffd75e"), mat="hs_main", jitter=0.0)


def slim_stand(p, W, D, H, col, legs_col=None):
    """A slim painted side table: top with a moulded edge, tapered legs, a lower shelf."""
    p.add(span_box(-W / 2, W / 2, H - 0.035, H, -D / 2, D / 2, 0.012), col, mat="hs_paint", jitter=0.0)
    p.add(span_box(-W / 2 + 0.02, W / 2 - 0.02, H - 0.09, H - 0.035, -D / 2 + 0.02, D / 2 - 0.02, 0.006), col, mat="hs_paint", jitter=0.0)   # apron
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (W / 2 - 0.04), sz * (D / 2 - 0.04)
            p.add(cyl((x, 0.0, z), (x, H - 0.09, z), 0.016, 0.022, 8), legs_col or col, mat="hs_paint", jitter=0.0)
            p.add(cyl((x, 0.0, z), (x, 0.025, z), 0.017, 0.017, 8), C("brass"), mat="hs_brass", jitter=0.0)     # brass feet caps
    p.add(span_box(-W / 2 + 0.04, W / 2 - 0.04, 0.16, 0.18, -D / 2 + 0.04, D / 2 - 0.04, 0.005), col, mat="hs_paint", jitter=0.0)   # shelf


# ------------------------------------------------------------------ 1. tabletop aquarium (0.62 x 0.44 x 0.38 on a 0.74 stand)
def build_aquarium_tabletop():
    rnd = R(101)
    p = Piece("aquarium_tabletop")
    B = 0.74
    sx, sy, sz = 0.62, 0.44, 0.38
    slim_stand(p, 0.7, 0.44, B, PAINT_SAGE)
    x0, x1, z0, z1 = -sx / 2, sx / 2, -sz / 2, sz / 2
    rim = 0.025
    frame_rails(p, x0, x1, B + rim / 2, z0, z1, rim, C("brass"), mat="hs_brass")
    frame_rails(p, x0, x1, B + sy - rim / 2, z0, z1, rim, C("brass"), mat="hs_brass")
    corner_posts(p, x0, x1, B, B + sy, z0, z1, 0.014, C("brass"), mat="hs_brass")
    p.add(span_box(x0, x1, B, B + 0.012, z0, z1, 0.0), rgb("#3a3a36"), mat="hs_main", jitter=0.0)       # tank floor
    top = sand_bed(p, x0 + 0.01, x1 - 0.01, B + 0.012, z0 + 0.01, z1 - 0.01, rnd, h=0.03)
    pebble(p, -0.12, top(-0.12, 0.06), 0.06, 0.03, rnd)
    pebble(p, 0.16, top(0.16, -0.02), -0.02, 0.04, rnd)
    rock(p, -0.18, top(-0.18, -0.1), -0.1, 0.06, rnd, 1.2)
    weed(p, -0.2, top(-0.2, -0.12), -0.12, 0.3, rnd)
    weed(p, 0.2, top(0.2, -0.1), -0.1, 0.24, rnd, n=4)
    round_plant(p, 0.08, top(0.08, -0.11), -0.11, 0.06, rnd, 5)
    glass_case(p, x0, x1, B, B + sy, z0, z1)
    water(p, x0 + 0.008, x1 - 0.008, B + 0.012, B + sy * 0.9, z0 + 0.008, z1 - 0.008)
    EMPTIES[p.name] = [("Inner", (0, B + 0.07 + (sy * 0.86 - 0.07 - 0.04) / 2, 0), (sx / 2 - 0.06, (sy * 0.86 - 0.11) / 2, sz / 2 - 0.05)),
                       ("AirStone", (0.22, top(0.22, -0.12) + 0.01, -0.12), (0.02, 0.02, 0.02))]
    p.add(blob((0.22, top(0.22, -0.12) + 0.012, -0.12), (0.022, 0.012, 0.018), 1), rgb("#c9c4bc"), mat="hs_stone", jitter=0.0)
    return p


# ------------------------------------------------------------------ 2. large aquarium (1.74 x 0.82 x 0.52 on a 0.68 oak cabinet)
def oak_cabinet(p, W, D, H):
    """Oak cabinet: plinth, carcass, top lip, two panelled doors with brass knobs (front +Z)."""
    p.add(span_box(-W / 2 + 0.03, W / 2 - 0.03, 0.0, 0.07, -D / 2 + 0.03, D / 2 - 0.03, 0.01), C("timber"), uv="long", jitter=0.03)
    p.add(span_box(-W / 2, W / 2, 0.07, H - 0.05, -D / 2, D / 2, 0.012), C("timber_light"), uv="long", jitter=0.03)
    p.add(span_box(-W / 2 - 0.025, W / 2 + 0.025, H - 0.05, H, -D / 2 - 0.02, D / 2 + 0.025, 0.014), C("timber"), uv="long", jitter=0.03)
    dw = (W - 0.12) / 2
    for s in (-1, 1):
        cx = s * (dw / 2 + 0.02)
        p.add(span_box(cx - dw / 2, cx + dw / 2, 0.11, H - 0.09, D / 2 - 0.005, D / 2 + 0.02, 0.008), C("timber_light"), uv="long", jitter=0.05)
        p.add(span_box(cx - dw / 2 + 0.06, cx + dw / 2 - 0.06, 0.17, H - 0.15, D / 2 + 0.02, D / 2 + 0.03, 0.006), C("timber"), uv="long", jitter=0.04)
        p.add(blob((cx - s * (dw / 2 - 0.05), (H + 0.07) / 2, D / 2 + 0.045), (0.018, 0.018, 0.016), 2), C("brass"), mat="hs_brass", jitter=0.0)
    for s in (-1, 1):   # brass hinges hint
        for y in (0.18, H - 0.17):
            p.add(span_box(s * (W / 2 - 0.035), s * (W / 2 - 0.035) + s * 0.012, y, y + 0.05, D / 2 + 0.018, D / 2 + 0.026, 0.0), C("brass"), mat="hs_brass", jitter=0.0)


def build_aquarium_large():
    rnd = R(202)
    p = Piece("aquarium_large")
    B = 0.68
    sx, sy, sz = 1.74, 0.82, 0.52
    oak_cabinet(p, sx + 0.08, sz + 0.08, B)
    x0, x1, z0, z1 = -sx / 2, sx / 2, -sz / 2, sz / 2
    frame_rails(p, x0, x1, B + 0.03, z0, z1, 0.06, C("timber"), w=0.045)
    frame_rails(p, x0, x1, B + sy - 0.03, z0, z1, 0.06, C("timber"), w=0.045)
    corner_posts(p, x0, x1, B, B + sy, z0, z1, 0.045, C("timber"))
    p.add(span_box(x0 - 0.04, x1 + 0.04, B + sy, B + sy + 0.03, z0 - 0.04, z1 + 0.04, 0.01), C("timber_light"), uv="long", jitter=0.03)   # lid
    for x in (x0 + 0.25, x1 - 0.25):
        p.add(blob((x, B + sy + 0.045, 0), (0.025, 0.015, 0.025), 1), C("brass"), mat="hs_brass", jitter=0.0)     # lid knobs
    p.add(span_box(x0, x1, B, B + 0.04, z0, z1, 0.0), rgb("#3a3a36"), mat="hs_main", jitter=0.0)
    top = sand_bed(p, x0 + 0.02, x1 - 0.02, B + 0.04, z0 + 0.02, z1 - 0.02, rnd, h=0.05, nx=14)
    for k in range(9):
        x, z = rnd.uniform(x0 + 0.1, x1 - 0.1), rnd.uniform(z0 + 0.08, z1 - 0.1)
        pebble(p, x, top(x, z), z, rnd.uniform(0.02, 0.045), rnd)
    rock(p, -0.55, top(-0.55, -0.12), -0.12, 0.14, rnd, 1.4)
    rock(p, -0.4, top(-0.4, -0.05), -0.05, 0.08, rnd)
    rock(p, 0.6, top(0.6, -0.14), -0.14, 0.11, rnd, 1.2)
    # a piece of driftwood leaning across the back
    p.add(tube([(0.05, top(0.05, -0.15) + 0.01, -0.15), (0.25, top(0.25, -0.18) + 0.15, -0.18), (0.42, top(0.42, -0.16) + 0.33, -0.17)],
               [0.03, 0.022, 0.014], 7, True), rgb("#9a8064"), mat="hs_wood", jitter=0.0)
    p.add(tube([(0.25, top(0.25, -0.18) + 0.15, -0.18), (0.18, top(0.18, -0.15) + 0.3, -0.13)], [0.014, 0.008], 6, True), rgb("#9a8064"), mat="hs_wood", jitter=0.0)
    for (x, z, h) in ((-0.72, -0.16, 0.62), (-0.62, -0.18, 0.5), (0.74, -0.16, 0.58), (0.3, -0.18, 0.42), (-0.15, -0.19, 0.35)):
        weed(p, x, top(x, z), z, h, rnd)
    round_plant(p, 0.55, top(0.55, 0.05), 0.05, 0.1, rnd)
    round_plant(p, -0.2, top(-0.2, 0.08), 0.08, 0.07, rnd, 5)
    glass_case(p, x0, x1, B + 0.01, B + sy - 0.01, z0, z1)
    water(p, x0 + 0.01, x1 - 0.01, B + 0.04, B + sy * 0.9, z0 + 0.01, z1 - 0.01)
    ax, az = 0.42, 0.06
    p.add(blob((ax, top(ax, az) + 0.015, az), (0.035, 0.018, 0.03), 1), rgb("#c9c4bc"), mat="hs_stone", jitter=0.0)
    EMPTIES[p.name] = [("Inner", (0, B + 0.1 + (sy * 0.86 - 0.14) / 2, 0), (sx / 2 - 0.1, (sy * 0.86 - 0.14) / 2, sz / 2 - 0.07)),
                       ("AirStone", (ax, top(ax, az) + 0.02, az), (0.03, 0.03, 0.03))]
    return p


# ------------------------------------------------------------------ 3. grand aquarium (3.7 x 1.8 x 1.3 on a 0.5 fieldstone plinth)
def build_aquarium_grand():
    rnd = R(303)
    p = Piece("aquarium_grand")
    B = 0.5
    sx, sy, sz = 3.7, 1.8, 1.3
    x0, x1, z0, z1 = -sx / 2, sx / 2, -sz / 2, sz / 2
    PW, PD = sx + 0.3, sz + 0.35
    # fieldstone plinth: a core plus courses of rounded stones on the faces, an oak sill on top
    p.add(span_box(-PW / 2 + 0.05, PW / 2 - 0.05, 0.0, B - 0.07, -PD / 2 + 0.05, PD / 2 - 0.05, 0.02), C("stone2"), jitter=0.0)
    for (axis, L, off) in (("x", PW, PD / 2), ("x", PW, -PD / 2), ("z", PD, PW / 2), ("z", PD, -PW / 2)):
        for row, (y, hh) in enumerate(((0.0, 0.22), (0.2, 0.22))):
            u = -L / 2 + rnd.uniform(0, 0.1)
            while u < L / 2 - 0.05:
                w = rnd.uniform(0.28, 0.5)
                w = min(w, L / 2 - u)
                c = u + w / 2
                pos = (c, y + hh / 2, off - math.copysign(0.07, off)) if axis == "x" else (off - math.copysign(0.07, off), y + hh / 2, c)
                rad = (w / 2 - 0.01, hh / 2, 0.11) if axis == "x" else (0.11, hh / 2, w / 2 - 0.01)
                p.add(rbox(tuple(r_ * 2 for r_ in rad), pos, 0.05, 2), C(rnd.choice(["stone", "stone2", "stone3"])), jitter=0.06)
                u += w + 0.015
    p.add(span_box(-PW / 2 - 0.03, PW / 2 + 0.03, B - 0.07, B, -PD / 2 - 0.03, PD / 2 + 0.03, 0.02), C("timber"), uv="long", jitter=0.03)
    # tank: timber posts, rails, the glass, a top cap with a small shingled hood
    frame_rails(p, x0, x1, B + 0.05, z0, z1, 0.1, C("timber"), w=0.08)
    frame_rails(p, x0, x1, B + sy - 0.05, z0, z1, 0.1, C("timber"), w=0.08)
    corner_posts(p, x0, x1, B, B + sy + 0.12, z0, z1, 0.14, C("timber"))
    for x in (-sx / 6, sx / 6):   # mid mullions front/back (thin, keep the view)
        for z in (z0, z1):
            p.add(span_box(x - 0.035, x + 0.035, B + 0.08, B + sy - 0.08, z - 0.035, z + 0.035, 0.01), C("timber"), uv="long", jitter=0.03)
    CY = B + sy + 0.06
    p.add(span_box(x0 - 0.15, x1 + 0.15, CY, CY + 0.12, z0 - 0.15, z1 + 0.15, 0.03), C("timber"), uv="long", jitter=0.03)
    # shingled hood: shallow gable along X, slight overhang
    rise, ov = 0.42, 0.22
    hz = sz / 2 + 0.15 + ov
    L = math.hypot(hz, rise)
    a = math.degrees(math.atan2(rise, hz))
    for s in (-1, 1):
        p.add(rbox((sx + 0.3 + 2 * ov, 0.06, L), (0, CY + 0.12 + rise / 2 + 0.03, s * hz / 2), 0.015, 1, rot=(s * a, 0, 0)),
              rgb("#8a6a58"), mat="hs_roof", jitter=0.0)
        for k in range(5):        # shingle courses (rounded edges)
            t = (k + 0.5) / 5
            zz = s * hz * (1 - t)
            yy = CY + 0.12 + rise * t + 0.065
            p.add(rbox((sx + 0.3 + 2 * ov, 0.025, L / 5 + 0.02), (0, yy, zz), 0.01, 1, rot=(s * a, 0, 0)), rgb("#9a7462"), mat="hs_roof", jitter=0.04)
    p.add(tube([(x0 - 0.15 - ov, CY + 0.12 + rise + 0.07, 0), (x1 + 0.15 + ov, CY + 0.12 + rise + 0.07, 0)], 0.045, 8, True), C("timber"), jitter=0.0)
    for x in (x0 - 0.15 - ov, x1 + 0.15 + ov):   # gable boards
        bm = bmesh.new()
        vs = [bm.verts.new(q) for q in ((x, CY + 0.12, -hz), (x, CY + 0.12, hz), (x, CY + 0.12 + rise, 0))]
        bm.faces.new(vs)
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.04)
        p.add(bm, C("timber_light"), jitter=0.0)
    # a brass name plate on the front sill
    p.add(span_box(-0.32, 0.32, B - 0.06, B - 0.01, PD / 2 + 0.03, PD / 2 + 0.045, 0.005), C("brass"), mat="hs_brass", jitter=0.0)
    # inside: sand, big rocks, an arch, plants
    p.add(span_box(x0, x1, B, B + 0.08, z0, z1, 0.0), rgb("#3a3a36"), mat="hs_main", jitter=0.0)
    top = sand_bed(p, x0 + 0.04, x1 - 0.04, B + 0.08, z0 + 0.04, z1 - 0.04, rnd, h=0.12, nx=18, nz=8)
    for k in range(18):
        x, z = rnd.uniform(x0 + 0.15, x1 - 0.15), rnd.uniform(z0 + 0.1, z1 - 0.15)
        pebble(p, x, top(x, z), z, rnd.uniform(0.04, 0.08), rnd)
    for (x, z, r, t) in ((-1.35, -0.35, 0.32, 1.5), (-1.0, -0.42, 0.2, 1.1), (1.3, -0.38, 0.28, 1.6), (1.05, -0.2, 0.15, 1.0), (0.2, -0.45, 0.22, 1.2)):
        rock(p, x, top(x, z), z, r, rnd, t)
    # stone arch the fish can swim through
    ax, az = -0.35, -0.2
    pts = [(ax + 0.28 * math.cos(math.pi * k / 8), top(ax, az) + 0.3 * math.sin(math.pi * k / 8), az) for k in range(9)]
    p.add(tube(pts, 0.08, 8, True), rgb("#a49a8c"), mat="hs_stone", jitter=0.0, sharp=60)
    round_plant(p, ax + 0.2, top(ax, az) + 0.28, az, 0.08, rnd, 4)
    for (x, z, h) in ((-1.6, -0.45, 1.4), (-1.45, -0.5, 1.1), (1.55, -0.45, 1.3), (0.75, -0.5, 1.0), (0.0, -0.52, 0.8), (-0.9, -0.5, 0.9), (1.2, 0.1, 0.6)):
        weed(p, x, top(x, z), z, h, rnd, n=rnd.randint(5, 8))
    for (x, z) in ((0.6, 0.15), (-1.2, 0.2), (1.5, 0.3)):
        round_plant(p, x, top(x, z), z, 0.18, rnd)
    glass_case(p, x0, x1, B + 0.02, B + sy - 0.02, z0, z1)
    water(p, x0 + 0.02, x1 - 0.02, B + 0.08, B + sy * 0.92, z0 + 0.02, z1 - 0.02)
    sx_, sz_ = 1.1, 0.35
    p.add(blob((sx_, top(sx_, sz_) + 0.02, sz_), (0.06, 0.03, 0.05), 1), rgb("#c9c4bc"), mat="hs_stone", jitter=0.0)
    EMPTIES[p.name] = [("Inner", (0, B + 0.25 + (sy * 0.88 - 0.35) / 2, 0), (sx / 2 - 0.15, (sy * 0.88 - 0.35) / 2, sz / 2 - 0.12)),
                       ("AirStone", (sx_, top(sx_, sz_) + 0.03, sz_), (0.05, 0.05, 0.05))]
    return p


# ------------------------------------------------------------------ 4. small terrarium (0.56 x 0.6 x 0.4 on a stand)
def build_terrarium_small():
    rnd = R(404)
    p = Piece("terrarium_small")
    B = 0.7
    sx, sy, sz = 0.56, 0.6, 0.4
    wall = 0.42
    slim_stand(p, 0.64, 0.46, B, PAINT_CREAM, legs_col=PAINT_CREAM)
    x0, x1, z0, z1 = -sx / 2, sx / 2, -sz / 2, sz / 2
    # brass Wardian-case frame: base tray, rails, corner posts, pitched roof ribs, ridge finial
    p.add(span_box(x0 - 0.015, x1 + 0.015, B, B + 0.06, z0 - 0.015, z1 + 0.015, 0.008), C("brass"), mat="hs_brass", jitter=0.0)
    frame_rails(p, x0, x1, B + wall, z0, z1, 0.014, C("brass"), mat="hs_brass")
    corner_posts(p, x0, x1, B + 0.06, B + wall, z0, z1, 0.014, C("brass"), mat="hs_brass")
    rise = sy - wall
    for x in (x0, 0.0, x1):
        for s in (-1, 1):
            p.add(cyl((x, B + wall, s * sz / 2), (x, B + sy, 0.0), 0.007, 0.007, 6), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(cyl((x0, B + sy, 0), (x1, B + sy, 0), 0.008, 0.008, 6), C("brass"), mat="hs_brass", jitter=0.0)
    for x in (x0, x1):
        p.add(blob((x, B + sy + 0.02, 0), (0.016, 0.022, 0.016), 1), C("brass"), mat="hs_brass", jitter=0.0)
    # soil, moss mounds, a branch, ferns, flowers
    top = sand_bed(p, x0 + 0.01, x1 - 0.01, B + 0.03, z0 + 0.01, z1 - 0.01, rnd, h=0.05, col=rgb("#6b4a30"))
    for k in range(7):
        x, z = rnd.uniform(x0 + 0.06, x1 - 0.06), rnd.uniform(z0 + 0.05, z1 - 0.05)
        r = rnd.uniform(0.04, 0.07)
        p.add(blob((x, top(x, z) + r * 0.2, z), (r, r * 0.45, r * 0.9), 1, 0.2, rnd.randint(0, 999)), rgb(rnd.choice(["#7fa35a", "#8fb556", "#6f9a4a"])), mat="hs_main", jitter=0.06)
    br = [(x0 + 0.05, top(x0 + 0.05, -0.08) + 0.01, -0.08), (-0.05, B + 0.2, -0.04), (0.12, B + 0.28, 0.0), (x1 - 0.06, B + 0.34, 0.04)]
    p.add(tube(br, [0.018, 0.014, 0.011, 0.008], 6, True), rgb("#7a5a3c"), mat="hs_wood", jitter=0.0)
    p.add(tube([(-0.05, B + 0.2, -0.04), (-0.08, B + 0.31, -0.08)], [0.009, 0.005], 5, True), rgb("#7a5a3c"), mat="hs_wood", jitter=0.0)
    p.add(blob((0.12, B + 0.293, 0.0), (0.03, 0.012, 0.02), 1, 0.2, 3), rgb("#8fb556"), mat="hs_main", jitter=0.0)    # moss on the branch
    for (x, z) in ((-0.18, -0.12), (0.17, -0.12)):
        for k in range(6):            # little fern
            a = 2 * math.pi * k / 6 + rnd.random() * 0.4
            p.add(leaf_blade(x, top(x, z), z, a, 0.14, 0.025, rnd), rgb(rnd.choice(LEAF)), mat="hs_main", jitter=0.06, sharp=80)
    for (x, z, c) in ((-0.06, 0.1, "#f2a7b8"), (0.08, 0.12, "#f7d36b"), (0.18, 0.05, "#b9a6e8"), (-0.17, 0.06, "#fff6ea")):
        flower(p, x, top(x, z), z, rnd, c, 0.9)
    glass_case(p, x0, x1, B + 0.06, B + wall, z0, z1, roof=rise)
    EMPTIES[p.name] = [("Inner", (0, B + 0.08 + (wall - 0.1) / 2, 0), (sx / 2 - 0.06, (wall - 0.1) / 2, sz / 2 - 0.05))]
    return p


def leaf_blade(x, y, z, a, L, w, rnd):
    """A two-sided arching leaf from (x, y, z) outward at angle a."""
    bm = bmesh.new()
    segs = 4
    Lv, Rv = [], []
    ca, sa = math.cos(a), math.sin(a)
    for s in range(segs + 1):
        t = s / segs
        r = L * t
        h = L * 0.9 * t - L * 0.75 * t * t
        ww = w * math.sin(math.pi * min(0.95, 0.1 + t * 0.9)) + 0.002
        cx, cz = x + ca * r, z + sa * r
        Lv.append(bm.verts.new((cx - sa * ww, y + h, cz + ca * ww)))
        Rv.append(bm.verts.new((cx + sa * ww, y + h, cz - ca * ww)))
    for s in range(segs):
        bm.faces.new((Lv[s], Rv[s], Rv[s + 1], Lv[s + 1]))
    two_sided(bm)
    return bm


# ------------------------------------------------------------------ 5. walk-through bug house (4.0 x 3.0, eaves 2.7)
def build_bug_house():
    rnd = R(505)
    p = Piece("bug_house")
    W, D, H = 4.0, 3.0, 2.7
    hx, hz = W / 2, D / 2
    door = 0.65
    rise = 0.9
    # base: a low stone kerb all round (doorways open), gravel path through, stepping stones at the doors
    for z in (-hz, hz):
        for s in (-1, 1):
            a0, a1 = s * door, s * hx
            p.add(span_box(min(a0, a1), max(a0, a1), 0.0, 0.16, z - 0.09, z + 0.09, 0.03), C("stone"), jitter=0.05)
    for x in (-hx, hx):
        p.add(span_box(x - 0.09, x + 0.09, 0.0, 0.16, -hz, hz, 0.03), C("stone"), jitter=0.05)
    p.add(span_box(-door + 0.04, door - 0.04, 0.0, 0.025, -hz - 0.35, hz + 0.35, 0.01), rgb("#cdbb98"), mat="hs_main", jitter=0.0,
          vary=lambda co: 0.92 + 0.1 * math.sin(co.x * 31 + co.z * 23) * math.sin(co.z * 17))
    for k in range(26):               # gravel stones on the path
        x, z = rnd.uniform(-door + 0.08, door - 0.08), rnd.uniform(-hz - 0.3, hz + 0.3)
        p.add(blob((x, 0.03, z), (rnd.uniform(0.025, 0.05), 0.015, rnd.uniform(0.025, 0.05)), 1, 0.2, rnd.randint(0, 999)), rgb(rnd.choice(PEBBLES)), mat="hs_stone", jitter=0.05)
    # timber frame: sills, posts, eaves, rafters, ridge, door posts and lintels
    T = C("timber")
    posts_x = [-hx, -hx / 3, hx / 3, hx]
    for x in posts_x:
        for z in (-hz, hz):
            if abs(x) < door + 0.1:
                continue
            p.add(span_box(x - 0.06, x + 0.06, 0.16, H, z - 0.06, z + 0.06, 0.015), T, uv="long", jitter=0.03)
    for z in (-hz, 0.0, hz):
        for x in (-hx, hx):
            p.add(span_box(x - 0.06, x + 0.06, 0.16, H, z - 0.06, z + 0.06, 0.015), T, uv="long", jitter=0.03)
    for z in (-hz, hz):
        for s in (-1, 1):
            p.add(span_box(s * door - 0.06, s * door + 0.06, 0.0, H, z - 0.065, z + 0.065, 0.015), T, uv="long", jitter=0.03)   # door posts
        p.add(span_box(-door - 0.06, door + 0.06, 2.12, 2.24, z - 0.065, z + 0.065, 0.015), T, uv="long", jitter=0.03)          # lintel
        for s in (-1, 1):   # sill rails each side of the door
            a0, a1 = s * (door + 0.06), s * hx
            p.add(span_box(min(a0, a1), max(a0, a1), 0.16, 0.26, z - 0.06, z + 0.06, 0.015), T, uv="long", jitter=0.03)
            p.add(span_box(min(a0, a1), max(a0, a1), 1.1, 1.16, z - 0.04, z + 0.04, 0.01), T, uv="long", jitter=0.03)       # glazing bar
    for x in (-hx, hx):
        p.add(span_box(x - 0.06, x + 0.06, 0.16, 0.26, -hz, hz, 0.015), T, uv="long", jitter=0.03)
        p.add(span_box(x - 0.04, x + 0.04, 1.1, 1.16, -hz, hz, 0.01), T, uv="long", jitter=0.03)
        p.add(span_box(x - 0.07, x + 0.07, H - 0.06, H + 0.06, -hz - 0.08, hz + 0.08, 0.015), T, uv="long", jitter=0.03)       # eaves beam
    for z in (-hz, hz):
        p.add(span_box(-hx - 0.08, hx + 0.08, H - 0.06, H + 0.06, z - 0.07, z + 0.07, 0.015), T, uv="long", jitter=0.03)
    p.add(span_box(-0.07, 0.07, H + rise - 0.05, H + rise + 0.08, -hz - 0.12, hz + 0.12, 0.02), T, uv="long", jitter=0.03)         # ridge
    L = math.hypot(hx, rise)
    for z in (-hz, -hz / 2, 0.0, hz / 2, hz):
        for s in (-1, 1):
            p.add(beam((s * (hx + 0.05), H + 0.04, z), (0.0, H + rise, z), 0.07, 0.08), T, jitter=0.03)
    for z in (-hz - 0.1, hz + 0.1):   # gable finials: a little brass bee weathervane at the front
        p.add(cyl((0, H + rise + 0.08, z), (0, H + rise + 0.32, z), 0.015, 0.012, 6), C("brass"), mat="hs_brass", jitter=0.0)
        p.add(blob((0, H + rise + 0.36, z), (0.05, 0.04, 0.035), 1), C("brass"), mat="hs_brass", jitter=0.0)
    # planters down both long sides (along Z), soil tops at 0.5 m, flowers and leafy mounds
    for s in (-1, 1):
        cx = s * (hx - 0.6)
        p.add(span_box(cx - 0.45, cx + 0.45, 0.0, 0.46, -hz + 0.2, hz - 0.2, 0.02), C("timber_light"), uv="long", jitter=0.03)
        for k in range(5):     # board lines
            y = 0.06 + k * 0.09
            p.add(span_box(cx - 0.455, cx + 0.455, y, y + 0.012, -hz + 0.195, hz - 0.195, 0.0), C("timber"), uv="long", jitter=0.0)
        p.add(span_box(cx - 0.5, cx + 0.5, 0.46, 0.5, -hz + 0.16, hz - 0.16, 0.012), C("timber"), uv="long", jitter=0.03)   # cap rail
        p.add(span_box(cx - 0.41, cx + 0.41, 0.44, 0.5, -hz + 0.24, hz - 0.24, 0.0), rgb("#6b4a30"), mat="hs_main", jitter=0.0)
        for k in range(12):
            x, z = cx + rnd.uniform(-0.3, 0.3), rnd.uniform(-hz + 0.35, hz - 0.35)
            round_plant(p, x, 0.49, z, rnd.uniform(0.12, 0.2), rnd, 5)
        for k in range(22):
            x, z = cx + rnd.uniform(-0.33, 0.33), rnd.uniform(-hz + 0.32, hz - 0.32)
            flower(p, x, 0.49, z, rnd, rnd.choice(["#f2a7b8", "#f7d36b", "#b9a6e8", "#fff6ea", "#ff9a7a"]), rnd.uniform(1.6, 2.4))
        # a few tall foxglove-like spikes at the back corners
        for z in (-hz + 0.45, hz - 0.45):
            x = cx + s * 0.25
            p.add(cyl((x, 0.49, z), (x, 1.25, z), 0.012, 0.006, 5, cap=False), rgb("#5f9a48"), mat="hs_main", jitter=0.0)
            for k in range(8):
                y = 0.8 + k * 0.055
                p.add(blob((x + math.cos(k * 2.2) * 0.03, y, z + math.sin(k * 2.2) * 0.03), (0.025, 0.03, 0.025), 1), rgb("#d98ac8"), mat="hs_main", jitter=0.06)
    # hanging basket from the ridge
    p.add(cyl((0, H + rise - 0.05, 0), (0, 2.35, 0), 0.006, 0.006, 4, cap=False), C("rope"), mat="hs_rope", jitter=0.0)
    p.add(blob((0, 2.28, 0), (0.18, 0.09, 0.18), 1), rgb("#b88a56"), mat="hs_main", jitter=0.0)
    for k in range(8):
        a = 2 * math.pi * k / 8
        p.add(tube([(math.cos(a) * 0.15, 2.32, math.sin(a) * 0.15), (math.cos(a) * 0.24, 2.18, math.sin(a) * 0.24), (math.cos(a) * 0.25, 1.98, math.sin(a) * 0.25)],
                   0.012, 4, True), rgb(rnd.choice(LEAF)), mat="hs_main", jitter=0.05)
        flower(p, math.cos(a) * 0.1, 2.3, math.sin(a) * 0.1, rnd, rnd.choice(["#f2a7b8", "#fff6ea"]), 0.8)
    # glass: side walls full, end walls either side of the doorway + a transom over it, roof panes
    g = p.child("Glass")
    t = 0.01
    for x in (-hx, hx):
        g.add(span_box(x - t, x + t, 0.26, H - 0.06, -hz, hz, 0.0), C("glass"), mat="hs_glass", jitter=0.0)
    for z in (-hz, hz):
        for s in (-1, 1):
            a0, a1 = s * (door + 0.06), s * hx
            g.add(span_box(min(a0, a1), max(a0, a1), 0.26, H - 0.06, z - t, z + t, 0.0), C("glass"), mat="hs_glass", jitter=0.0)
        g.add(span_box(-door, door, 2.24, H - 0.06, z - t, z + t, 0.0), C("glass"), mat="hs_glass", jitter=0.0)
        bm = bmesh.new()      # gable glass
        vs = [bm.verts.new(q) for q in ((-hx, H + 0.06, z), (hx, H + 0.06, z), (0, H + rise - 0.05, z))]
        bm.faces.new(vs)
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=t)
        g.add(bm, C("glass"), mat="hs_glass", jitter=0.0)
    a = math.degrees(math.atan2(rise, hx))
    for s in (-1, 1):
        g.add(rbox((L, t, D + 0.2), (s * hx / 2, H + rise / 2 + 0.06, 0), 0.0, 1, rot=(0, 0, -s * a)), C("glass"), mat="hs_glass", jitter=0.0)
    EMPTIES[p.name] = [("Inner", (0, 0.55 + 1.75 / 2, 0), (hx - 0.35, 1.75 / 2, hz - 0.35))]
    return p


PIECES = {
    "aquarium_tabletop": build_aquarium_tabletop,
    "aquarium_large": build_aquarium_large,
    "aquarium_grand": build_aquarium_grand,
    "terrarium_small": build_terrarium_small,
    "bug_house": build_bug_house,
}


def export_piece(p):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob = hkit._to_object(p)
    G2B = hkit.G2B
    for (name, pos, half) in EMPTIES.get(p.name, []):
        e = bpy.data.objects.new(name, None)
        e.empty_display_type = "CUBE"
        e.location = G2B @ Vector(pos)
        e.scale = (half[0], half[2], half[1])     # Blender Y = Godot -Z depth, Z = Godot Y
        e.parent = ob
        bpy.context.scene.collection.objects.link(e)
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, p.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_normals=True, export_apply=True, export_yup=True, export_materials="EXPORT", use_selection=False)
    tris = sum(sum(len(pl.vertices) - 2 for pl in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print("[showcase] wrote %s  tris=%d" % (path, tris))


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for name, fn in PIECES.items():
        if want and name not in want:
            continue
        export_piece(fn())
