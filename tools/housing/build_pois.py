"""Hero pieces for the map-1 points of interest (World's request, team/inbox/props.md 2026-12-23) ->
assets/custom/environment/poi/<name>.glb
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_pois.py [name ...]

Original Hearthvale designs in the cliff kit v3 stone language (stone_cream_cliff fitted blocks with chipped arrises, moss on
the ledges, trailing ivy), with timber / shingle where a roof or deck is needed. Lookdev "nature" binds the stone, moss and
vines; timber / roof_moss / plank / iron bind through Lookdev's material table too.
Contract (World): Godot space, metres, origin at the bottom centre, front -Z, and a collision-only child named "<name>-colonly" (World asked for "-col", but in Godot 4 "-col" keeps the box mesh VISIBLE; "-colonly"
gives the StaticBody with a trimesh shape and no visible mesh).
  folly_tower      slim round tower r 1.7 m, 7.2 m to the parapet top, door at the front, a ladder inside up to a timber
                   deck at 6.2 m with a hatch (non-climbable walls: the ladder is the way up). Ladder empties: LadderBottom,
                   LadderTop.
  watchtower_ruin  square ruined tower 4.6 m, three walls 6.5-7.2 m with broken tops, the front (-Z) wall broken to
                   1.2-2.4 m, an outside stone stair up the +X wall to a 4.5 m timber platform. Empty: PlatformTop.
  watermill        stone mill house 6.4 x 5.2 m, stone ground floor, timber-framed gables, mossy shingle roof, a door at
                   the front, a wheel hub + bearing block on the +X wall at 1.5 m (Empty WheelHub: the code wheel's axle).
  wayside_shrine   2.6 m roofed shrine: stone plinth, two posts, shingle roof, a niche with a carved hearth flame and a
                   lantern, an offering ledge with candles and flowers.
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import hkit
from hkit import *  # noqa
import build_cliffs as bc

OUT = os.path.join(ROOT, "assets", "custom", "environment", "poi")
ROCK = bc.ROCK
EMPTIES = {}


def rgb(h):
    return Col(lin(h) + [0.0])


def hull(points):
    bm = bmesh.new()
    vs = [bm.verts.new(q) for q in points]
    res = bmesh.ops.convex_hull(bm, input=vs)
    bmesh.ops.delete(bm, geom=list(set(res.get("geom_interior", []) + res.get("geom_unused", []))), context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def stone_block(p, corners, rnd, tone=0.5, chip=0.05, bev=0.025):
    """A fitted block from its 8 corners (list of (x, y, z)); each corner is chipped into three points so the hull cuts
    small facets, and the outward face bulges a touch."""
    cx = sum(c[0] for c in corners) / 8
    cy = sum(c[1] for c in corners) / 8
    cz = sum(c[2] for c in corners) / 8
    pts = []
    for (x, y, z) in corners:
        dx, dy, dz = cx - x, cy - y, cz - z
        l = math.sqrt(dx * dx + dy * dy + dz * dz) or 1.0
        c = chip * rnd.uniform(0.6, 1.4)
        pts.append((x + dx / l * c, y + dy / l * c * 0.4, z + dz / l * c))
        pts.append((x + dx / l * c * 0.3 + rnd.uniform(-0.01, 0.01), y, z + dz / l * c * 0.3))
    bm = hull(pts)
    bevel(bm, bev, 1)
    p.add(bm, bc.slab_tone(rnd, tone), mat=ROCK, jitter=0.0, sharp=35.0)


def ring_block(p, r0, r1, a0, a1, y0, y1, rnd, tone=0.5):
    cs = []
    for (r, a) in ((r0, a0), (r1, a0), (r0, a1), (r1, a1)):
        for y in (y0, y1):
            cs.append((math.cos(a) * r, y, math.sin(a) * r))
    stone_block(p, cs, rnd, tone)


def box_block(p, x0, x1, y0, y1, z0, z1, rnd, tone=0.5, chip=0.05):
    stone_block(p, [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)], rnd, tone, chip)


def moss_on(p, x, y, z, w, d, rnd):
    p.add(blob((x, y + 0.02, z), (w, 0.04, d), 2, 0.2, rnd.randint(0, 999)), lin(rnd.choice(["#7fa84a", "#8fb556", "#6f9a40"])) + [0.0],
          mat="moss_tuft", jitter=0.05, sharp=70)


def col_box(colp, x0, x1, y0, y1, z0, z1, yaw=0.0, pivot=(0, 0, 0)):
    bm = rbox((x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), 0.0, 1)
    if yaw:
        tx(bm, rot=(0, yaw, 0))
    colp.add(bm, [0.5, 0.5, 0.5, 0.0], mat="hs_main", jitter=0.0)


def timber(p, p0, p1, w, h, col="#7a5236", up=(0, 1, 0)):
    p.add(beam(p0, p1, w, h, 0.012, up=up), rgb(col), mat="timber", jitter=0.06)


def ladder(p, x, z, y0, y1, facing, rnd):
    """Timber ladder against a wall: two rails and round rungs every 0.3 m. facing = unit (x, z) pointing away from the wall."""
    fx, fz = facing
    sx, sz = -fz, fx
    for s in (-1, 1):
        a = (x + sx * 0.22 * s, y0, z + sz * 0.22 * s)
        b = (x + sx * 0.22 * s + fx * 0.02, y1, z + sz * 0.22 * s + fz * 0.02)
        timber(p, a, b, 0.07, 0.09, "#86603e", up=(fx, 0, fz))
    y = y0 + 0.3
    while y < y1 - 0.1:
        p.add(cyl((x - sx * 0.22, y, z - sz * 0.22), (x + sx * 0.22, y, z + sz * 0.22), 0.025, 0.025, 8), rgb("#9a7048"), mat="timber", jitter=0.08)
        y += 0.3


# ------------------------------------------------------------------ 1. folly tower
def build_folly_tower():
    rnd = random.Random(601)
    p = Piece("folly_tower")
    col = p.child("folly_tower-colonly")
    R0, R1 = 1.25, 1.7            # inner / outer radius
    H, CH = 6.6, 0.44             # wall top, course height
    n_course = int(H / CH)
    door_a = -math.pi / 2         # front (-Z)
    door_w, door_h = 0.62, 2.2    # half-angle (rad) / height of the doorway
    for k in range(n_course):
        y0, y1 = k * CH - (0.2 if k == 0 else 0.0), (k + 1) * CH
        n = 14
        off = (k % 2) * 0.5
        for j in range(n):
            a0 = 2 * math.pi * (j + off) / n
            a1 = 2 * math.pi * (j + 1 + off) / n
            am = (a0 + a1) / 2
            da = math.atan2(math.sin(am - door_a), math.cos(am - door_a))
            if abs(da) < door_w * 0.55 and y1 <= door_h + 0.01:
                continue                                     # doorway
            if k in (9, 10) and abs(math.atan2(math.sin(am - math.pi / 2), math.cos(am - math.pi / 2))) < 0.2:
                continue                                     # a slit window at the back
            ring_block(p, R0 + rnd.uniform(0, 0.02), R1 + rnd.uniform(-0.03, 0.03), a0 + 0.004, a1 - 0.004, y0, y1 + 0.004, rnd,
                       0.3 + 0.5 * k / n_course)
    # door lintel + jamb stones
    ring_block(p, R0 - 0.02, R1 + 0.06, door_a - door_w * 0.7, door_a + door_w * 0.7, door_h, door_h + 0.36, rnd, 0.85)
    # a string course and the parapet: a ring that juts out, then merlons with gaps
    for j in range(16):
        a0, a1 = 2 * math.pi * j / 16, 2 * math.pi * (j + 1) / 16
        ring_block(p, R0 - 0.05, R1 + 0.14, a0 + 0.004, a1 - 0.004, H, H + 0.22, rnd, 0.8)
    for j in range(10):
        a0 = 2 * math.pi * j / 10 + 0.08
        a1 = a0 + 2 * math.pi / 10 * 0.58
        ring_block(p, R0 + 0.05, R1 + 0.08, a0, a1, H + 0.22, H + 0.22 + rnd.uniform(0.5, 0.62), rnd, 0.75)
    # timber deck inside at the string course, with a hatch where the ladder comes up (+Z, the back wall)
    DY = H - 0.35
    for k in range(9):
        x = -R0 + 0.15 + k * (2 * R0 - 0.3) / 8
        half = math.sqrt(max(0.0, R0 * R0 - x * x)) - 0.04
        z0, z1 = -half, half
        if abs(x) < 0.4:
            z1 = min(z1, R0 - 0.95)                          # hatch
        p.add(span_box(x - 0.13, x + 0.13, DY - 0.05, DY, z0, z1, 0.008), rgb("#a87c52"), mat="plank", jitter=0.08)
    for x in (-0.7, 0.7):
        timber(p, (x, DY - 0.2, -R0 * 0.9), (x, DY - 0.2, R0 * 0.9), 0.14, 0.16)
    ladder(p, 0.0, R0 - 0.12, 0.0, DY + 0.9, (0.0, -1.0), rnd)
    EMPTIES[p.name] = [("LadderBottom", (0.0, 0.0, R0 - 0.5)), ("LadderTop", (0.0, DY, R0 - 0.7)), ("PerchTop", (0.0, DY, -0.4))]
    # floor flags inside, a threshold step, moss and ivy outside
    p.add(cyl((0, -0.05, 0), (0, 0.04, 0), R0, R0, 20), rgb("#a79c8c"), mat="stone_path", jitter=0.0)
    box_block(p, -0.5, 0.5, -0.1, 0.12, -R1 - 0.45, -R1 + 0.05, rnd, 0.6)
    for j in range(10):
        a = 2 * math.pi * j / 10 + rnd.uniform(-0.2, 0.2)
        moss_on(p, math.cos(a) * (R1 + 0.05), H + 0.2, math.sin(a) * (R1 + 0.05), 0.25, 0.18, rnd)
    bc.ivy(p, 1.0, H - 0.2, 3.6, rnd, lambda x_, y_: -math.sqrt(max(0.01, R1 * R1 - x_ * x_)) - 0.03, free=1)
    bc.ivy(p, -1.1, H - 0.8, 2.4, rnd, lambda x_, y_: -math.sqrt(max(0.01, R1 * R1 - x_ * x_)) - 0.03, free=0)
    for j in range(6):
        a = 2 * math.pi * j / 6 + 0.3
        p.add(blob((math.cos(a) * (R1 + 0.1), 0.05, math.sin(a) * (R1 + 0.1)), (0.3, 0.12, 0.22), 2, 0.25, rnd.randint(0, 999)),
              lin("#6f9a40") + [0.0], mat="moss_tuft", jitter=0.05, sharp=70)
    # collision: 12 wall segments (none across the door), the deck (minus the hatch), the parapet ring
    for j in range(12):
        a = 2 * math.pi * (j + 0.5) / 12
        if abs(math.atan2(math.sin(a - door_a), math.cos(a - door_a))) < 0.4:
            bm = rbox((0.45, H - door_h, 0.95), (0, door_h + (H - door_h) / 2, 0), 0.0, 1)
        else:
            bm = rbox((0.45, H + 0.8, 0.95), (0, (H + 0.8) / 2, 0), 0.0, 1)
        # box local X = tangent, Z = radial: turn it to face the centre, then move it onto the ring
        tx(bm, rot=(0, math.degrees(math.atan2(math.cos(a), math.sin(a))), 0))
        tx(bm, loc=(math.cos(a) * (R0 + R1) / 2, 0, math.sin(a) * (R0 + R1) / 2))
        col.add(bm, [0.5, 0.5, 0.5, 0], mat="hs_main", jitter=0.0)
    col_box(col, -R0, R0, DY - 0.2, DY, -R0, R0 - 0.95)
    col_box(col, -R0, -0.4, DY - 0.2, DY, R0 - 0.95, R0)
    col_box(col, 0.4, R0, DY - 0.2, DY, R0 - 0.95, R0)
    return p


# ------------------------------------------------------------------ 2. watchtower ruin
def build_watchtower_ruin():
    rnd = random.Random(602)
    p = Piece("watchtower_ruin")
    col = p.child("watchtower_ruin-colonly")
    S, T = 4.6, 0.6               # outer size, wall thickness
    h = S / 2
    CH = 0.48
    tops = {"back": [7.2, 6.8, 6.5, 7.0], "left": [6.6, 7.0, 6.1, 5.2], "right": [7.0, 6.4, 6.9, 6.6], "front": [2.4, 1.6, 1.2, 1.9]}
    walls = {   # name: (start, end) along the wall's outer face, inward normal
        "front": ((-h, -h), (h, -h)), "back": ((h, h), (-h, h)), "left": ((-h, h), (-h, -h)), "right": ((h, -h), (h, h))}
    for name, ((x0, z0), (x1, z1)) in walls.items():
        L = math.hypot(x1 - x0, z1 - z0)
        ux, uz = (x1 - x0) / L, (z1 - z0) / L
        nx, nz = -uz, ux                                     # inward
        prof = tops[name]
        k = 0
        while True:
            y0 = k * CH - (0.2 if k == 0 else 0.0)
            y1 = (k + 1) * CH
            if y0 > max(prof):
                break
            off = 0.0 if k % 2 == 0 else 0.45
            u = -off
            while u < L - 0.01:
                w = rnd.uniform(0.7, 1.15)
                u0, u1 = max(0.0, u), min(L, u + w)
                um = (u0 + u1) / 2
                top_here = prof[min(3, int(um / L * 4))] + 0.35 * math.sin(um * 2.1 + len(name))
                if y1 <= top_here or (y0 < top_here and rnd.random() < 0.5):
                    ins = 0.0 if name in ("front", "back") else T   # side walls butt inside front/back
                    a0, a1 = u0 + (T if name in ("left", "right") and u0 < T else 0.0), u1 - (T if name in ("left", "right") and u1 > L - T else 0.0)
                    if a1 - a0 > 0.15:
                        c = []
                        for uu in (a0 + 0.006, a1 - 0.006):
                            for yy in (y0, y1 + 0.004):
                                for dd in (0.0, T):
                                    c.append((x0 + ux * uu + nx * dd, yy, z0 + uz * uu + nz * dd))
                        stone_block(p, c, rnd, 0.3 + 0.5 * min(1.0, y0 / 7.0))
                u = u + w
            k += 1
        # collision per wall to its (lowest) broken height
        hmin = min(prof)
        bm = rbox((L, hmin, T), (0, hmin / 2, 0), 0.0, 1)
        ang = math.atan2(-uz, ux)
        tx(bm, rot=(0, math.degrees(ang), 0), loc=((x0 + x1) / 2 + nx * T / 2, 0, (z0 + z1) / 2 + nz * T / 2))
        col.add(bm, [0.5, 0.5, 0.5, 0], mat="hs_main", jitter=0.0)
    # fallen blocks at the broken front, moss on the broken tops
    for k in range(7):
        x = rnd.uniform(-h, h)
        z = -h - rnd.uniform(0.4, 1.8)
        s = rnd.uniform(0.35, 0.7)
        box_block(p, x - s / 2, x + s / 2, -0.15, s * 0.55, z - s * 0.4, z + s * 0.4, rnd, 0.5, 0.08)
    # moss cushions dropped onto the real broken tops (a BVH ray per spot; no moss floating over a missing course)
    from mathutils.bvhtree import BVHTree
    p.bm.normal_update()
    tree = BVHTree.FromBMesh(p.bm)
    for name, ((x0, z0), (x1, z1)) in walls.items():
        L = math.hypot(x1 - x0, z1 - z0)
        nx, nz = -(z1 - z0) / L, (x1 - x0) / L
        for j in range(5):
            t = (j + 0.5) / 5
            x, z = x0 + (x1 - x0) * t + nx * T / 2, z0 + (z1 - z0) * t + nz * T / 2
            hy = bc.down_hit(tree, x, z, 9.0, 0.3)
            if hy is not None and rnd.random() < 0.75:
                moss_on(p, x, hy - 0.01, z, rnd.uniform(0.22, 0.35), 0.2, rnd)
    # timber platform at 4.5 m on beams resting in the side walls
    PY = 4.5
    for x in (-1.2, 0.0, 1.2):
        timber(p, (x, PY - 0.12, -h + T - 0.15), (x, PY - 0.12, h - T + 0.15), 0.18, 0.2)
    for k in range(13):
        z = -h + T + 0.1 + k * (S - 2 * T - 0.2) / 12
        p.add(span_box(-h + T, h - T, PY - 0.02, PY + 0.05, z - 0.12, z + 0.12, 0.008), rgb("#a87c52"), mat="plank", jitter=0.08)
    col_box(col, -h + T, h - T, PY - 0.25, PY + 0.05, -h + T, h - T)
    # outside stone stair up the +X wall: from the front corner to a landing at the top, then through a gap onto the deck
    steps = int(PY / 0.18)
    run = 0.27
    for i in range(steps):
        y1 = (i + 1) * 0.18
        zc = -h - 0.9 + (S + 0.4) * i / steps
        box_block(p, h, h + 0.95, -0.1 if i < 2 else y1 - 0.34, y1, zc, zc + run + 0.04, rnd, 0.6, 0.03)
    box_block(p, h - 0.05, h + 0.95, PY - 0.35, PY + 0.02, h - 1.2, h + 0.2, rnd, 0.7, 0.03)     # landing
    # collision: a ramp-shaped hull under the stair + the landing
    bm = hull([(h, 0, -h - 0.9), (h + 0.95, 0, -h - 0.9), (h, 0, h - 1.2), (h + 0.95, 0, h - 1.2), (h, PY, h - 1.2), (h + 0.95, PY, h - 1.2)])
    col.add(bm, [0.5, 0.5, 0.5, 0], mat="hs_main", jitter=0.0)
    col_box(col, h - 0.05, h + 0.95, PY - 0.35, PY + 0.02, h - 1.2, h + 0.2)
    EMPTIES[p.name] = [("StairBottom", (h + 0.5, 0.0, -h - 1.2)), ("PlatformTop", (0.0, PY + 0.05, 0.0))]
    return p


# ------------------------------------------------------------------ 3. watermill
def build_watermill():
    rnd = random.Random(603)
    p = Piece("watermill")
    col = p.child("watermill-colonly")
    W, D, WH = 6.4, 5.2, 3.0         # footprint, stone wall height
    hw, hd = W / 2, D / 2
    T = 0.5
    CH = 0.42
    door = (-0.6, 0.6, 2.1)
    wins = [("front", 1.7, 1.0, 1.0, 2.1), ("back", -1.3, 0.9, 1.0, 2.0), ("left", 0.0, 0.9, 1.0, 2.0)]
    walls = {"front": ((-hw, -hd), (hw, -hd)), "right": ((hw, -hd), (hw, hd)), "back": ((hw, hd), (-hw, hd)), "left": ((-hw, hd), (-hw, -hd))}
    for name, ((x0, z0), (x1, z1)) in walls.items():
        L = math.hypot(x1 - x0, z1 - z0)
        ux, uz = (x1 - x0) / L, (z1 - z0) / L
        nx, nz = -uz, ux
        for k in range(int(WH / CH) + 1):
            y0, y1 = k * CH - (0.25 if k == 0 else 0.0), min(WH, (k + 1) * CH)
            if y0 >= WH:
                break
            u = -0.4 * (k % 2)
            while u < L - 0.01:
                w = rnd.uniform(0.6, 1.1)
                a0, a1 = max(0.0, u), min(L, u + w)
                um = (a0 + a1) / 2 - L / 2                     # centred coordinate along the wall
                skip = False
                if name == "front" and door[0] - 0.1 < um < door[1] + 0.1 and y1 <= door[2] + 0.01:
                    skip = True
                for (wn, wc, ww, wy0, wy1) in wins:
                    if wn == name and abs(um - wc) < ww / 2 and wy0 < (y0 + y1) / 2 < wy1:
                        skip = True
                if name in ("left", "right"):
                    a0 = max(a0, T) if a0 < T else a0
                    a1 = min(a1, L - T) if a1 > L - T else a1
                if not skip and a1 - a0 > 0.12:
                    c = [(x0 + ux * uu + nx * dd, yy, z0 + uz * uu + nz * dd) for uu in (a0 + 0.006, a1 - 0.006) for yy in (y0, y1 + 0.004) for dd in (0.0, T)]
                    stone_block(p, c, rnd, 0.35 + 0.3 * y0 / WH)
                u += w
        bm = rbox((L, WH, T), (0, WH / 2, 0), 0.0, 1)
        tx(bm, rot=(0, math.degrees(math.atan2(-uz, ux)), 0), loc=((x0 + x1) / 2 + nx * T / 2, 0, (z0 + z1) / 2 + nz * T / 2))
        col.add(bm, [0.5, 0.5, 0.5, 0], mat="hs_main", jitter=0.0)
    # lintels over the door and windows, sills
    box_block(p, door[0] - 0.25, door[1] + 0.25, door[2], door[2] + 0.3, -hd - 0.02, -hd + T + 0.02, rnd, 0.85)
    for (wn, wc, ww, wy0, wy1) in wins:
        if wn == "front":
            box_block(p, wc - ww / 2 - 0.15, wc + ww / 2 + 0.15, wy1, wy1 + 0.25, -hd - 0.02, -hd + T, rnd, 0.85)
            box_block(p, wc - ww / 2 - 0.1, wc + ww / 2 + 0.1, wy0 - 0.12, wy0, -hd - 0.08, -hd + T, rnd, 0.8)
            p.add(span_box(wc - ww / 2, wc + ww / 2, wy0, wy1, -hd + T * 0.6, -hd + T * 0.6 + 0.03, 0.0), rgb("#bfe3ef"), mat="hs_glass", jitter=0.0)
            for s in (-1, 1):   # shutters
                p.add(span_box(wc + s * ww / 2 + (0 if s > 0 else -0.5), wc + s * ww / 2 + (0.5 if s > 0 else 0), wy0, wy1, -hd - 0.06, -hd - 0.02, 0.01),
                      rgb("#6f8f7a"), mat="shutter", jitter=0.05)
        elif wn == "back":
            box_block(p, -wc - ww / 2 - 0.15 + 0.0, -wc + ww / 2 + 0.15, wy1, wy1 + 0.25, hd - T, hd + 0.02, rnd, 0.85)
        else:
            box_block(p, -hw - 0.02, -hw + T, wy1, wy1 + 0.25, -ww / 2 - 0.15, ww / 2 + 0.15, rnd, 0.85)
    # door: planked, with iron straps
    p.add(span_box(door[0], door[1], 0.05, door[2], -hd + 0.18, -hd + 0.26, 0.01), rgb("#8a5a36"), mat="door", jitter=0.05)
    for y in (0.5, 1.6):
        p.add(span_box(door[0] + 0.05, door[1] - 0.05, y, y + 0.06, -hd + 0.15, -hd + 0.18, 0.005), rgb("#3e3a40"), mat="iron", jitter=0.0)
    box_block(p, -0.85, 0.85, -0.1, 0.15, -hd - 0.5, -hd + 0.02, rnd, 0.6)                          # door step
    # upper floor: timber sill, posts, braces, plastered infill on the gables; roof
    RY = WH + 1.1        # eaves
    RR = 2.0             # ridge rise above eaves
    for (x0, z0), (x1, z1) in (((-hw, -hd), (hw, -hd)), ((-hw, hd), (hw, hd))):
        timber(p, (x0 - 0.05, WH + 0.1, z0), (x1 + 0.05, WH + 0.1, z1), 0.24, 0.2, "#6e4a30")
        timber(p, (x0 - 0.05, RY, z0), (x1 + 0.05, RY, z1), 0.22, 0.2, "#6e4a30")
        for x in (-hw + 0.1, -1.1, 1.1, hw - 0.1):
            timber(p, (x, WH + 0.2, z0), (x, RY - 0.1, z0), 0.18, 0.18, "#6e4a30")
        zz = z0 + (0.05 if z0 < 0 else -0.05)
        p.add(span_box(-hw + 0.1, hw - 0.1, WH + 0.2, RY - 0.1, zz - 0.06, zz + 0.06, 0.0), rgb("#efe4cc"), mat="plaster", jitter=0.03)
        timber(p, (-hw + 0.1, WH + 0.2, z0), (-1.1, RY - 0.1, z0), 0.14, 0.14, "#6e4a30")
        timber(p, (hw - 0.1, WH + 0.2, z0), (1.1, RY - 0.1, z0), 0.14, 0.14, "#6e4a30")
    for x in (-hw, hw):          # gable ends: timber + plaster triangles above the side walls
        for z in (-hd, hd):
            timber(p, (x, WH + 0.1, z), (x, RY, z), 0.2, 0.2, "#6e4a30")
        p.add(span_box(x - 0.06, x + 0.06, WH + 0.2, RY - 0.1, -hd + 0.1, hd - 0.1, 0.0), rgb("#efe4cc"), mat="plaster", jitter=0.03)
        bm = bmesh.new()
        vs = [bm.verts.new(q) for q in ((x, RY, -hd - 0.1), (x, RY, hd + 0.1), (x, RY + RR, 0.0))]
        bm.faces.new(vs)
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.12)
        p.add(bm, rgb("#efe4cc"), mat="plaster", jitter=0.03)
        timber(p, (x, RY, -hd - 0.1), (x, RY + RR, 0.0), 0.16, 0.16, "#6e4a30")
        timber(p, (x, RY, hd + 0.1), (x, RY + RR, 0.0), 0.16, 0.16, "#6e4a30")
    # roof: two slopes along X with mossy shingle courses, eaves overhang, a ridge
    ov = 0.5
    L = math.hypot(hd + ov, RR + ov * RR / hd)
    a = math.degrees(math.atan2(RR, hd))
    for s in (-1, 1):
        cz = s * (hd + ov) / 2
        cy = RY + RR / 2 - ov * RR / hd / 2 + 0.12
        p.add(rbox((W + 1.0, 0.1, L), (0, cy, cz), 0.02, 1, rot=(s * a, 0, 0)), rgb("#8b9a6c"), mat="roof_moss", jitter=0.0)
        for k in range(7):
            t = (k + 0.5) / 7
            zz = s * (hd + ov) * (1 - t)
            yy = RY - ov * RR / hd + (RR + ov * RR / hd) * t + 0.2
            p.add(rbox((W + 1.0, 0.04, L / 7 + 0.03), (0, yy, zz), 0.012, 1, rot=(s * a, 0, 0)), rgb("#93a374"), mat="roof_moss", jitter=0.04)
        bmr = rbox((W + 1.0, 0.1, L), (0, cy, cz), 0.0, 1, rot=(s * a, 0, 0))
        col.add(bmr, [0.5, 0.5, 0.5, 0], mat="hs_main", jitter=0.0)
    p.add(tube([(-hw - 0.55, RY + RR + 0.12, 0), (hw + 0.55, RY + RR + 0.12, 0)], 0.1, 8, True), rgb("#6e4a30"), mat="timber", jitter=0.0)
    # chimney at the back-left
    box_block(p, -hw + 0.4, -hw + 1.1, WH, RY + RR + 0.8, hd - 1.2, hd - 0.5, rnd, 0.5)
    # the wheel side (+X): a big oak bearing block and hub boss at 1.5 m, a stone pier under it, a timber launder above
    HY = 1.5
    box_block(p, hw, hw + 0.7, -0.2, HY - 0.25, -0.5, 0.5, rnd, 0.55)
    p.add(span_box(hw + 0.05, hw + 0.75, HY - 0.25, HY + 0.15, -0.45, 0.45, 0.04), rgb("#6e4a30"), mat="timber", jitter=0.05)
    p.add(cyl((hw + 0.75, HY, 0), (hw + 1.05, HY, 0), 0.26, 0.22, 16), rgb("#4a4248"), mat="iron", jitter=0.0)
    p.add(cyl((hw + 1.05, HY, 0), (hw + 1.2, HY, 0), 0.18, 0.16, 16), rgb("#4a4248"), mat="iron", jitter=0.0)
    for z in (-0.9, 0.9):     # launder (water chute) on two posts, running out over the wheel
        timber(p, (hw + 0.2, 0.0, z), (hw + 0.2, 3.9, z), 0.16, 0.16, "#6e4a30")
    p.add(span_box(hw - 0.2, hw + 3.8, 3.75, 3.9, -0.4, 0.4, 0.02), rgb("#7a5236"), mat="plank", jitter=0.05)
    for s in (-1, 1):
        p.add(span_box(hw - 0.2, hw + 3.8, 3.9, 4.15, s * 0.4 - 0.03, s * 0.4 + 0.03, 0.01), rgb("#7a5236"), mat="plank", jitter=0.05)
    EMPTIES[p.name] = [("WheelHub", (hw + 1.2, HY, 0.0))]
    # moss and a few sacks by the door, ivy up the front corner
    for k in range(6):
        moss_on(p, rnd.uniform(-hw, hw), 0.02, -hd - 0.1, 0.3, 0.15, rnd)
    bc.ivy(p, -hw + 0.3, WH - 0.1, 2.4, rnd, lambda x_, y_: -hd - 0.03, free=0)
    return p


# ------------------------------------------------------------------ 4. wayside shrine
def build_wayside_shrine():
    rnd = random.Random(604)
    p = Piece("wayside_shrine")
    col = p.child("wayside_shrine-colonly")
    # plinth of fitted blocks
    box_block(p, -0.6, 0.6, -0.15, 0.35, -0.45, 0.45, rnd, 0.4, 0.04)
    box_block(p, -0.5, 0.5, 0.35, 0.95, -0.35, 0.35, rnd, 0.5, 0.04)
    # niche: back slab + side cheeks
    box_block(p, -0.48, 0.48, 0.95, 1.85, 0.12, 0.33, rnd, 0.6, 0.03)
    box_block(p, -0.48, -0.34, 0.95, 1.85, -0.3, 0.12, rnd, 0.65, 0.03)
    box_block(p, 0.34, 0.48, 0.95, 1.85, -0.3, 0.12, rnd, 0.65, 0.03)
    box_block(p, -0.56, 0.56, 1.85, 2.0, -0.36, 0.36, rnd, 0.8, 0.03)        # capstone
    # carved hearth flame on the back slab (three tongues), and a little iron lantern in the niche
    for dx, hh, w in ((0.0, 0.42, 0.16), (-0.13, 0.27, 0.11), (0.13, 0.3, 0.11)):
        bm = bmesh.new()
        pts = [(dx - w / 2, 1.12, 0.1), (dx + w / 2, 1.12, 0.1), (dx + w * 0.2, 1.12 + hh * 0.6, 0.1), (dx, 1.12 + hh, 0.1), (dx - w * 0.3, 1.12 + hh * 0.55, 0.1)]
        f = bm.faces.new([bm.verts.new(q) for q in pts])
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.03)
        p.add(bm, rgb("#e8a04a"), mat="gold_paint", jitter=0.0)
    p.add(cyl((0, 0.95, -0.12), (0, 1.0, -0.12), 0.07, 0.07, 10), rgb("#3e3a40"), mat="iron", jitter=0.0)
    p.add(cyl((0, 1.0, -0.12), (0, 1.17, -0.12), 0.055, 0.055, 10), rgb("#ffd98a"), mat="lantern_glow", jitter=0.0)
    p.add(cyl((0, 1.17, -0.12), (0, 1.23, -0.12), 0.07, 0.03, 10), rgb("#3e3a40"), mat="iron", jitter=0.0)
    # offering ledge in front with candles, a posy and two little loaves
    box_block(p, -0.55, 0.55, 0.62, 0.72, -0.72, -0.3, rnd, 0.75, 0.02)
    for x in (-0.38, -0.3, 0.34):
        hh = rnd.uniform(0.08, 0.14)
        p.add(cyl((x, 0.72, -0.55), (x, 0.72 + hh, -0.55), 0.022, 0.022, 8), rgb("#f4ead6"), mat="plaster", jitter=0.0)
        p.add(blob((x, 0.72 + hh + 0.025, -0.55), (0.012, 0.025, 0.012), 1), rgb("#ffcf6a"), mat="lantern_glow", jitter=0.0)
    for k, c in enumerate(["#f2a7b8", "#fff1b0", "#b9a6e8", "#ffffff"]):
        x = 0.0 + (k - 1.5) * 0.05
        p.add(cyl((x, 0.72, -0.5), (x + 0.02 * (k - 1.5), 0.86, -0.52), 0.005, 0.004, 5, cap=False), rgb("#5f9a48"), mat="leaf", jitter=0.0)
        p.add(blob((x + 0.02 * (k - 1.5), 0.87, -0.52), (0.025, 0.018, 0.025), 2), rgb(c), mat="flower_dot", jitter=0.0)
    for x in (0.12, 0.22):
        p.add(blob((x, 0.75, -0.45), (0.05, 0.03, 0.035), 2), rgb("#c98a4a"), mat="bread", jitter=0.0)
    # two timber posts and a small shingled pitched roof (ridge along X), eaves 2.05 m, ridge 2.6 m
    for s in (-1, 1):
        timber(p, (s * 0.62, 0.3, -0.42), (s * 0.62, 2.05, -0.42), 0.12, 0.12, "#6e4a30")
        timber(p, (s * 0.62, 0.3, 0.42), (s * 0.62, 2.05, 0.42), 0.12, 0.12, "#6e4a30")
        timber(p, (s * 0.62, 2.0, -0.6), (s * 0.62, 2.0, 0.6), 0.12, 0.12, "#6e4a30")
    RR, ov = 0.55, 0.3
    hz = 0.42 + ov
    L = math.hypot(hz, RR)
    a = math.degrees(math.atan2(RR, hz))
    for s in (-1, 1):
        p.add(rbox((1.65, 0.06, L + 0.05), (0, 2.08 + RR / 2, s * hz / 2), 0.015, 1, rot=(s * a, 0, 0)), rgb("#8b9a6c"), mat="roof_moss", jitter=0.0)
        for k in range(4):
            t = (k + 0.5) / 4
            p.add(rbox((1.65, 0.03, L / 4 + 0.03), (0, 2.08 + RR * t + 0.05, s * hz * (1 - t)), 0.01, 1, rot=(s * a, 0, 0)), rgb("#93a374"), mat="roof_moss", jitter=0.04)
    p.add(tube([(-0.85, 2.08 + RR + 0.05, 0), (0.85, 2.08 + RR + 0.05, 0)], 0.05, 8, True), rgb("#6e4a30"), mat="timber", jitter=0.0)
    p.add(blob((0, 2.08 + RR + 0.12, 0), (0.07, 0.09, 0.07), 2), rgb("#c9a24a"), mat="brass", jitter=0.0)      # finial
    # moss at the foot, a flower clump
    for k in range(5):
        a_ = 2 * math.pi * k / 5
        p.add(blob((math.cos(a_) * 0.7, 0.03, math.sin(a_) * 0.55), (0.2, 0.08, 0.14), 2, 0.25, rnd.randint(0, 999)), lin("#6f9a40") + [0.0],
              mat="moss_tuft", jitter=0.05, sharp=70)
    col_box(col, -0.62, 0.62, 0.0, 2.0, -0.45, 0.45)
    col_box(col, -0.55, 0.55, 0.62, 0.72, -0.72, -0.3)
    return p


PIECES = {"folly_tower": build_folly_tower, "watchtower_ruin": build_watchtower_ruin, "watermill": build_watermill,
          "wayside_shrine": build_wayside_shrine}


def export_piece(p):
    for c in [p] + p.children:
        bc.shade(c)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob = hkit._to_object(p)
    for (name, pos) in EMPTIES.get(p.name, []):
        e = bpy.data.objects.new(name, None)
        e.location = hkit.G2B @ Vector(pos)
        e.parent = ob
        bpy.context.scene.collection.objects.link(e)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, p.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_normals=True, export_apply=True, export_yup=True, export_materials="EXPORT", use_selection=False)
    tris = sum(sum(len(pl.vertices) - 2 for pl in o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and not o.name.endswith("-colonly"))
    print("[poi] wrote %s  tris=%d" % (path, tris))


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for name, fn in PIECES.items():
        if want and name not in want:
            continue
        export_piece(fn())
