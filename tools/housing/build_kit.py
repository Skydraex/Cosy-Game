"""Builds the Hearthvale housing kit -> assets/custom/housing/*.glb

usage:  source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_kit.py [piece ...]

Pieces (Godot space, see hkit.py for the shared dimensions):
  wall_plain_a / wall_plain_b / wall_window / wall_arch / wall_door
        one 1.5 m wall segment. x in [-0.75, 0.75], the outside faces -Z, body spans z 0..T (inward +Z).
        Each segment carries the timber post at its -X end.
  corner            chunky corner post + stone quoins; corner at origin, the two walls run +X and +Z.
  floor_3/5/10      plank floor on a slab, origin at the room centre.
  roof_<N>_shingle / roof_<N>_thatch
        curved gable roof (ridge along X) incl. both gable walls; child node "Chimney".
  door_leaf         round-topped plank door, origin at the hinge (opening runs +X), outside faces -Z.
  porch_light       wall lantern, origin on the wall face at ground level.
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hkit import *  # noqa

R = random.Random


# ================================================================== wall parts
def stone_base(p, x0, x1, seed, moss=0.4, y0=-0.14, y1=STONE_TOP):
    """Fieldstone-textured plinth (mortar is in the texture) + a few chunky stones breaking the silhouette + moss."""
    rnd = R(seed)
    base = slab(x0, x1, y0, y1 - 0.02, -0.07, T - 0.02, bulge=0.025, cuts=4)
    bevel(base, 0.035, 2)
    p.add(base, C("stone"), jitter=0.03, ao=(y0, 0.4, 0.82))
    for _ in range(rnd.randint(1, 3)):
        w = rnd.uniform(0.28, 0.42)
        h = rnd.uniform(0.2, 0.28)
        cx = rnd.uniform(x0 + w / 2, x1 - w / 2)
        cy = rnd.choice([0.05, 0.35, 0.62])
        p.add(rbox((w, h, 0.2), (cx, cy, -0.1), 0.07, 2, rot=(0, rnd.uniform(-4, 4), rnd.uniform(-3, 3))),
              C(rnd.choice(["stone", "stone3", "stone_lav"])), jitter=0.05, uv_scale=0.6, uv_off=(rnd.random() * 2, rnd.random() * 2))
    # moss along the top lip and a little at the foot
    x = x0
    while x < x1 - 0.1:
        w = rnd.uniform(0.2, 0.5)
        if rnd.random() < moss:
            p.add(blob((x + w / 2, y1 - 0.02, -0.02), (w / 2, 0.035, 0.08), 1, 0.25, rnd.randint(0, 999)),
                  C(rnd.choice(["moss", "moss2"])), jitter=0.08)
        if rnd.random() < moss * 0.5:
            p.add(blob((x + w / 2, y0 + 0.05, -0.09), (w * 0.4, 0.06, 0.05), 1, 0.3, rnd.randint(0, 999)), C("moss_dark"), jitter=0.08)
        x += w


def wainscot(p, x0, x1, seed):
    rnd = R(seed)
    x = x0
    while x < x1 - 0.02:
        w = min(0.19, x1 - x)
        p.add(span_box(x + 0.006, x + w - 0.006, FLOOR_Y, 1.02, T - 0.01, T + 0.035, 0.008, 1),
              C("timber_light"), jitter=0.07, ao=(FLOOR_Y, 0.6, 0.8), uv="long", uv_off=(rnd.random(), rnd.random()))
        x += w
    p.add(span_box(x0, x1, 1.0, 1.08, T - 0.01, T + 0.06, 0.015, 1), C("timber_light"), jitter=0.02)


def slab(x0, x1, y0, y1, z0, z1, bulge=0.018, cuts=5):
    bm = rbox((x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), 0.0)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).z) < 1e-6],
                              cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        u = (v.co.x - x0) / (x1 - x0)
        w = (v.co.y - y0) / (y1 - y0)
        b = bulge * math.sin(math.pi * u) * math.sin(math.pi * w)
        if abs(v.co.z - z0) < 1e-5:
            v.co.z -= b
        elif abs(v.co.z - z1) < 1e-5:
            v.co.z += b * 0.5
    return bm


def post(p, x, y0, y1, seed, w=POST_W):
    rnd = R(seed)
    p.add(rbox((w, y1 - y0, T + 0.1), (x, (y0 + y1) / 2, T / 2), 0.04, 2, rot=(rnd.uniform(-0.6, 0.6), 0, rnd.uniform(-0.9, 0.9))),
          C("timber"), jitter=0.06, uv="long", uv_off=(rnd.random(), rnd.random()))


def sill_and_plate(p, seed, sill=True, x0=-0.75, x1=0.75):
    rnd = R(seed)
    if sill:
        p.add(span_box(x0, x1, STONE_TOP - 0.02, SILL_Y, -0.06, T + 0.05, 0.035), C("timber"), jitter=0.05)
    p.add(beam((x0, (PLATE_Y + WALL_H) / 2, T / 2), (x1, (PLATE_Y + WALL_H) / 2, T / 2), T + 0.12, WALL_H - PLATE_Y,
               0.04, sag=rnd.uniform(0.0, 0.012)), C("timber"), jitter=0.05)


def brace_line(p, a, b, w=0.13, seed=0):
    p.add(beam((a[0], a[1], -0.015), (b[0], b[1], -0.015), 0.07, w, 0.025, up=(0, 0, 1)), C("timber_dark"), jitter=0.05, seed=seed)


def knee_brace(p, cx, sign, seed):
    """Curved brace in the top corner on side `sign` (-1 left, +1 right)."""
    r = 0.62
    pts = []
    for i in range(7):
        a = math.radians(90 * i / 6)
        pts.append((cx + sign * (r - r * math.cos(a)), PLATE_Y - r * math.sin(a) + 0.0))
    # pts run from the top (at the post) curving down... reorder to a smooth arc from post to plate
    path = [(sign * -0.62 + cx * 0 + (sign * (0.64 - r * math.sin(math.radians(90 * i / 6)))), PLATE_Y - r + r * (1 - math.cos(math.radians(90 * i / 6))), -0.015) for i in range(7)]
    p.add(tube(path, 0.065, 6, True, flat=0.55, up=(0, 0, 1)), C("timber_dark"), jitter=0.05, seed=seed)


def wall_core(p, kind, seed):
    rnd = R(seed)
    is_open = kind in ("arch", "door")
    if not is_open:
        stone_base(p, -0.75, 0.75, seed)
        wainscot(p, -0.64, 0.64, seed + 1)
    sill_and_plate(p, seed + 2, sill=not is_open)
    post(p, -0.75, -0.14 if is_open else STONE_TOP - 0.02, PLATE_Y + 0.02, seed + 3)
    pl = C("plaster", 0.5)
    vary = lambda co: 0.94 + 0.06 * math.sin(co.x * 7.1 + co.y * 3.3) * math.sin(co.y * 5.7)  # painted unevenness
    if kind in ("plain_a", "plain_b"):
        p.add(slab(-0.70, 0.70, SILL_Y - 0.01, PLATE_Y + 0.01, 0.0, T), pl, jitter=0.02, vary=vary, ao=(SILL_Y, SILL_Y + 0.5, 0.9))
        if kind == "plain_a":
            if rnd.random() < 0.5:
                brace_line(p, (-0.62, SILL_Y + 0.04), (0.62, PLATE_Y - 0.04), seed=seed)
            else:
                brace_line(p, (0.62, SILL_Y + 0.04), (-0.62, PLATE_Y - 0.04), seed=seed)
            # mid rail
            p.add(span_box(-0.66, 0.66, 2.08, 2.2, -0.03, 0.03, 0.02), C("timber_dark"), jitter=0.05)
        else:
            for s in (-1, 1):
                path = []
                for i in range(9):
                    a = math.radians(90 * i / 8)
                    path.append((s * (0.64 - 0.66 * (1 - math.cos(a))), PLATE_Y - 0.66 * math.sin(a), -0.02))
                path = list(reversed(path))
                p.add(tube(path, 0.07, 6, True, flat=0.5, up=(0, 0, 1)), C("timber_dark"), jitter=0.05)
            # little heart-shaped vent? keep it simple: a round plaque
            p.add(cyl((0, 1.85, -0.05), (0, 1.85, 0.02), 0.13, segs=16), C("timber_light"), jitter=0.03)
            p.add(cyl((0, 1.85, -0.07), (0, 1.85, -0.04), 0.08, segs=16), C("flower_pink"), jitter=0.03)
    elif kind == "window":
        hole = arch_pts(WIN_W / 2, WIN_SPRING, 12, WIN_SILL)
        outer = [(-0.70, SILL_Y - 0.01), (-0.70, PLATE_Y + 0.01), (0.70, PLATE_Y + 0.01), (0.70, SILL_Y - 0.01)]
        p.add(panel_hole(outer, hole, 0.0, T, True, 3, 0.012, 48), pl, jitter=0.02, vary=vary)
        window_dressing(p, seed)
    else:
        hole = arch_pts(OPEN_W / 2, ARCH_SPRING, 14, FLOOR_Y - 0.02)
        outer = [(-0.70, FLOOR_Y - 0.02), (-0.70, PLATE_Y + 0.01), (0.70, PLATE_Y + 0.01), (0.70, FLOOR_Y - 0.02)]
        p.add(panel_hole(outer, hole, 0.01, T - 0.01, False, 2, 0.0, 40), pl, jitter=0.02, vary=vary)
        # threshold
        p.add(span_box(-0.66, 0.66, -0.14, FLOOR_Y + 0.015, -0.02, T + 0.02, 0.03), C("timber_light"), jitter=0.04)
        # stone plinths under the posts
        for x in (-0.75, 0.75):
            p.add(rbox((0.3, 0.42, T + 0.16), (x, 0.07, T / 2), 0.06), C("stone3"), jitter=0.06)
        # inner timber arch trim
        ti = arch_pts(OPEN_W / 2 + 0.12, ARCH_SPRING, 14, ARCH_SPRING - 0.4)
        tin = arch_pts(OPEN_W / 2, ARCH_SPRING, 14, ARCH_SPRING - 0.4)
        p.add(panel_hole(ti, tin, T - 0.02, T + 0.06, False, 1, 0.0, 40), C("timber_light"), jitter=0.03)
        if kind == "arch":
            p.add(panel_hole(ti, tin, -0.07, 0.02, False, 1, 0.0, 40), C("timber_light"), jitter=0.03)
        else:
            door_dressing(p, seed)


def window_dressing(p, seed):
    rnd = R(seed + 11)
    hw = WIN_W / 2
    # frame
    fo = arch_pts(hw + 0.09, WIN_SPRING, 12, WIN_SILL - 0.09)
    fi = arch_pts(hw, WIN_SPRING, 12, WIN_SILL)
    p.add(panel_hole(fo, fi, -0.06, T * 0.55, True, 1, 0.0, 40), C("timber_light"), jitter=0.03)
    p.add(panel_hole(fo, fi, T * 0.55, T + 0.05, True, 1, 0.0, 40), C("timber_light"), jitter=0.03)
    # glass + mullions
    gz = T * 0.5
    glass = prism([(x, y) for x, y in reversed(fi)], gz - 0.008, gz)
    p.add(glass, C("glass"), mat="hs_glass", jitter=0.0)
    # room side of the pane: its own material so Godot can paint a soft sky/garden view instead of the night glow
    p.add(prism([(x, y) for x, y in reversed(fi)], gz, gz + 0.008), C("glass"), mat="hs_glassin", jitter=0.0)
    p.add(span_box(-0.025, 0.025, WIN_SILL, WIN_SPRING + hw - 0.01, gz - 0.035, gz + 0.035, 0.012, 1), C("timber_light"), jitter=0.02)
    p.add(span_box(-hw, hw, WIN_SPRING - 0.02, WIN_SPRING + 0.03, gz - 0.035, gz + 0.035, 0.012, 1), C("timber_light"), jitter=0.02)
    # sills
    p.add(span_box(-0.55, 0.55, WIN_SILL - 0.12, WIN_SILL - 0.04, -0.16, T * 0.5, 0.025), C("timber_light"), jitter=0.03)
    p.add(span_box(-0.5, 0.5, WIN_SILL - 0.1, WIN_SILL - 0.03, T * 0.5, T + 0.12, 0.02), C("timber_light"), jitter=0.03)
    # shutters (tinted with the roof colour)
    for s in (-1, 1):
        x0, x1 = (0.465, 0.625) if s > 0 else (-0.625, -0.465)
        top = WIN_SPRING + 0.18
        poly = [(x0, WIN_SILL - 0.05), (x1, WIN_SILL - 0.05), (x1, top), ((x0 + x1) / 2 + s * 0.03, top + 0.12), (x0, top)]
        if s < 0:
            poly = [(x0, WIN_SILL - 0.05), (x1, WIN_SILL - 0.05), (x1, top), ((x0 + x1) / 2 + s * 0.03, top + 0.12), (x0, top)]
        sh = prism(poly, -0.10, -0.06)
        bevel(sh, 0.012, 1)
        local_uv(sh)
        for f in sh.faces:   # vertical boards: grain up
            for lp in f.loops:
                u, v = lp[sh.loops.layers.uv["UVMap"]].uv
                lp[sh.loops.layers.uv["UVMap"]].uv = (v, u)
        p.add(sh, [1.0, 1.0, 1.0, 0.0], mat="hs_paint", jitter=0.06)
        for yy in (WIN_SILL + 0.15, top - 0.12):
            p.add(span_box(x0 + 0.02, x1 - 0.02, yy, yy + 0.05, -0.115, -0.095, 0.01, 1), C("iron"), jitter=0.02)
        # tiny heart cut-out look: a dark dot
        p.add(blob(((x0 + x1) / 2, (WIN_SILL + top) / 2 + 0.05, -0.105), (0.03, 0.035, 0.01), 1), C("timber_dark"), jitter=0.0)
    # flower box
    by0, by1 = WIN_SILL - 0.42, WIN_SILL - 0.13
    p.add(span_box(-0.52, 0.52, by0, by1, -0.36, -0.03, 0.03), C("timber_dark"), jitter=0.04)
    for xx in (-0.35, -0.12, 0.12, 0.35):
        p.add(span_box(xx - 0.1, xx + 0.1, by0 + 0.02, by1 - 0.02, -0.375, -0.355, 0.008, 1), C(rnd.choice(["plank2", "timber"])), jitter=0.05)
    for xx in (-0.38, 0.38):  # brackets
        p.add(beam((xx, by0 - 0.22, -0.02), (xx, by0, -0.28), 0.05, 0.07, 0.015), C("timber_dark"), jitter=0.03)
    p.add(span_box(-0.48, 0.48, by1 - 0.06, by1 + 0.01, -0.33, -0.06, 0.02), C("soil"), jitter=0.05)
    palette = rnd.sample(["flower_pink", "flower_yellow", "flower_white", "flower_lav", "flower_red"], 3)
    for i in range(14):
        fx = -0.44 + 0.88 * (i + rnd.uniform(-0.2, 0.2)) / 13
        fz = rnd.uniform(-0.3, -0.1)
        fy = by1 + rnd.uniform(0.05, 0.2)
        p.add(blob((fx, fy - 0.06, fz), (0.075, 0.06, 0.07), 1, 0.25, rnd.randint(0, 9999)), C(rnd.choice(["leaf", "leaf2"])), jitter=0.08)
        if rnd.random() < 0.75:
            col = C(palette[i % 3])
            for k in range(5):
                a = 2 * math.pi * k / 5 + rnd.random()
                p.add(blob((fx + math.cos(a) * 0.04, fy + 0.02, fz + math.sin(a) * 0.04), (0.032, 0.022, 0.032), 1),
                      col, jitter=0.05)
            p.add(blob((fx, fy + 0.035, fz), (0.022, 0.018, 0.022), 1), C("flower_yellow" if palette[i % 3] != "flower_yellow" else "flower_white"), jitter=0.03)
    # trailing ivy
    for i in range(3):
        fx = rnd.uniform(-0.4, 0.4)
        for k in range(rnd.randint(2, 4)):
            p.add(blob((fx + rnd.uniform(-0.03, 0.03), by0 + 0.12 - k * 0.09, -0.39), (0.05, 0.045, 0.025), 1, 0.2, rnd.randint(0, 999)),
                  C(rnd.choice(["leaf", "moss_dark"])), jitter=0.08)


def door_dressing(p, seed):
    rnd = R(seed + 21)
    hw = OPEN_W / 2
    # stone voussoirs around the arch, outside
    n = 9
    for i in range(n):
        a0 = math.pi * i / n
        a1 = math.pi * (i + 1) / n
        am = (a0 + a1) / 2
        r0, r1 = hw + 0.01, hw + 0.2
        pts = [(math.cos(a0) * r0, math.sin(a0) * r0), (math.cos(a0) * r1, math.sin(a0) * r1),
               (math.cos(a1) * r1, math.sin(a1) * r1), (math.cos(a1) * r0, math.sin(a1) * r0)]
        pts = [(-x, y + ARCH_SPRING) for x, y in pts]
        pts.reverse()
        st = prism(pts, -0.1, 0.03)
        bevel(st, 0.025, 2)
        p.add(st, C("stone3" if i == n // 2 else rnd.choice(["stone", "stone3", "stone_lav"])), jitter=0.06)
    # jamb stones
    for s in (-1, 1):
        y = 0.18
        while y < ARCH_SPRING - 0.05:
            h = min(rnd.uniform(0.32, 0.45), ARCH_SPRING - y)
            w = 0.2 if int(y * 10) % 2 else 0.27
            cx = s * (hw + w / 2 + 0.0)
            p.add(rbox((w, h - 0.03, 0.14), (cx, y + h / 2, -0.04), 0.045), C(rnd.choice(["stone", "stone3", "stone_lav"])), jitter=0.06)
            y += h
    # front step
    poly = []
    for i in range(17):
        a = math.pi * i / 16
        poly.append((math.cos(a) * 0.95, -math.sin(a) * 0.62))
    poly = [(x, z) for x, z in poly]
    st = prism([(x, z) for x, z in poly], 0, 1)
    # prism made in xy with z extrude; remap (x, y, z) -> (x, height, y)
    for v in st.verts:
        x, y, z = v.co
        v.co = Vector((x, -0.06 + z * 0.2, y - 0.02))
    bmesh.ops.recalc_face_normals(st, faces=st.faces[:])
    bevel(st, 0.04, 2)
    p.add(st, C("step"), jitter=0.04)
    for i in range(5):
        a = rnd.uniform(0.3, 2.8)
        p.add(blob((math.cos(a) * 0.9, 0.0, -math.sin(a) * 0.6), (0.09, 0.05, 0.06), 1, 0.3, rnd.randint(0, 999)),
              C(rnd.choice(["moss", "moss2"])), jitter=0.06)


def build_wall(kind, seed=7):
    p = Piece("wall_" + kind)
    wall_core(p, kind, seed)
    return p


# ================================================================== corner
def build_corner(seed=3):
    rnd = R(seed)
    p = Piece("corner")
    a0, a1 = -0.13, T + 0.09
    p.add(rbox((a1 - a0, WALL_H + 0.06 - STONE_TOP, a1 - a0), ((a0 + a1) / 2, (STONE_TOP + WALL_H + 0.06) / 2, (a0 + a1) / 2), 0.055, 2,
               rot=(0, rnd.uniform(-2, 2), 0)), C("timber"), jitter=0.04, uv="long")
    # quoins: alternating long blocks
    y = -0.14
    i = 0
    while y < STONE_TOP - 0.02:
        h = min(0.3, STONE_TOP + 0.03 - y)
        long_x = i % 2 == 0
        sx = 0.62 if long_x else 0.42
        sz = 0.42 if long_x else 0.62
        p.add(rbox((sx, h - 0.03, sz), (-0.17 + sx / 2, y + h / 2, -0.17 + sz / 2), 0.07, 2, rot=(0, rnd.uniform(-4, 4), 0)),
              C(rnd.choice(["stone3", "stone", "stone_lav"])), jitter=0.06, ao=(-0.14, 0.3, 0.8))
        y += h
        i += 1
    p.add(blob((0.05, STONE_TOP + 0.01, 0.05), (0.22, 0.04, 0.22), 1, 0.25, 5), C("moss2"), jitter=0.05)
    p.add(rbox((0.56, 0.1, 0.56), ((a0 + a1) / 2, WALL_H + 0.08, (a0 + a1) / 2), 0.04), C("timber_dark"), jitter=0.03)
    return p


# ================================================================== floor
def rgb_floor_groove():
    c = Col(lin("#8f6a48") + [0.0])
    return c


def build_ceiling(n, seed=31):
    """Plank ceiling with dark cross beams, origin at the room centre. Hidden by the cut-away only when the camera is above it."""
    rnd = R(seed + n)
    h = n * U / 2
    hi = h - T + 0.03
    p = Piece("ceil_%d" % n)
    y0 = 3.42
    p.add(span_box(-hi, hi, y0 + 0.03, y0 + 0.09, -hi, hi, 0.0), Col(lin("#6e5238") + [0.0]), jitter=0.0)
    bw = 0.3
    z = -hi
    while z < hi - 0.01:
        x = -hi - rnd.uniform(0, 1.5)
        while x < hi:
            L = rnd.uniform(1.6, 3.2)
            xa, xb = max(x, -hi), min(x + L, hi)
            if xb - xa > 0.15:
                p.add(span_box(xa + 0.003, xb - 0.003, y0 + rnd.uniform(-0.003, 0.003), y0 + 0.05, z + 0.003, min(z + bw, hi) - 0.003, 0.008, 1),
                      C("door"), jitter=0.05, uv="long", uv_off=(rnd.uniform(0, 1.2), rnd.uniform(0, 1.0)))
            x += L
        z += bw
    k = 0
    zc = -h + 0.75
    while zc < h:
        p.add(beam((-hi, y0 - 0.1, zc), (hi, y0 - 0.1, zc), 0.2, 0.22, 0.03, sag=0.02), C("timber_dark"), jitter=0.04, seed=seed + k)
        zc += 1.5
        k += 1
    return p


def build_floor(n, seed=11):
    """Individual 20 cm boards; each board's UVs land exactly on one board row of the wood_planks texture."""
    rnd = R(seed + n)
    h = n * U / 2
    p = Piece("floor_%d" % n)
    p.add(span_box(-h, h, -0.16, 0.185, -h, h, 0.03), rgb_floor_groove(), jitter=0.0)   # shallow warm grooves, not black holes
    bw = 0.2
    z = -h
    while z < h - 0.01:
        x = -h - rnd.uniform(0, 1.2)
        while x < h:
            L = rnd.uniform(1.1, 2.6)
            xa, xb = max(x, -h), min(x + L, h)
            if xb - xa > 0.15:
                row = rnd.randint(0, 5)
                p.add(span_box(xa + 0.003, xb - 0.003, 0.12, FLOOR_Y + rnd.uniform(-0.003, 0.003), z + 0.003, min(z + bw, h) - 0.003, 0.008, 1),
                      C("plank"), jitter=0.06, uv="box", uv_off=(rnd.uniform(0, 1.2), row * bw - z))
            x += L
        z += bw
    return p


# ================================================================== roof
def roof_y(d, h, rise):
    """Top-surface height at horizontal distance d from the ridge line."""
    y0 = WALL_H + 0.12
    if d <= h:
        u = 1.0 - d / h
        return y0 + rise * (0.62 * u + 0.38 * u * u)
    return y0 - (rise * 0.62 / h) * 0.6 * (d - h)


def slope_profile(h, rise, steps=40):
    """(d, y) points from the eave (d = h + EAVE_O) to the ridge (d = 0) + arc lengths."""
    pts = []
    for i in range(steps + 1):
        d = (h + EAVE_O) * (1 - i / steps)
        pts.append((d, roof_y(d, h, rise)))
    L = [0.0]
    for i in range(1, len(pts)):
        L.append(L[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
    return pts, L


def at_arc(pts, L, a):
    """Point + unit tangent (pointing up-slope, in (d, y)) at arc length a."""
    a = max(0.0, min(a, L[-1] - 1e-6))
    j = 1
    while L[j] < a:
        j += 1
    t = (a - L[j - 1]) / (L[j] - L[j - 1])
    d = pts[j - 1][0] + (pts[j][0] - pts[j - 1][0]) * t
    y = pts[j - 1][1] + (pts[j][1] - pts[j - 1][1]) * t
    td = pts[j][0] - pts[j - 1][0]
    ty = pts[j][1] - pts[j - 1][1]
    l = math.hypot(td, ty)
    return d, y, td / l, ty / l


def deck(p, h, rise, thick, col):
    """Roof deck as a prism of the cross-section (z, y) extruded along x."""
    xs = h + GABLE_O
    top = []
    for i in range(41):
        z = -(h + EAVE_O) + 2 * (h + EAVE_O) * i / 40
        top.append((z, roof_y(abs(z), h, rise)))
    bot = [(z, y - thick) for z, y in reversed(top)]
    poly = top + bot
    poly.reverse()
    bm = prism(poly, -xs, xs)   # polygon in (a=z, y), extruded along Godot z
    for v in bm.verts:
        a, y, e = v.co
        v.co = Vector((e, y, a))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    p.add(bm, col, jitter=0.0, sharp=50)


def gables(p, h, rise, seed, thatch=False):
    rnd = R(seed)
    for side in (-1, 1):
        x_out = side * h
        x_in = side * (h - T)
        top = []
        for i in range(25):
            z = -h + 2 * h * i / 24
            top.append((z, roof_y(abs(z), h, rise) - 0.1))
        poly = [(-h, WALL_H - 0.02), (h, WALL_H - 0.02)] + list(reversed(top))
        poly.reverse()
        bm = prism(poly, min(x_out, x_in), max(x_out, x_in))
        for v in bm.verts:
            a, y, e = v.co
            v.co = Vector((e, y, a))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        p.add(bm, C("plaster", 0.5), jitter=0.0, sharp=50,
              vary=lambda co: 0.95 + 0.05 * math.sin(co.z * 6.1 + co.y * 2.3))
        xo = x_out + side * 0.03
        # timbers on the outer face: base beam, studs, collar
        p.add(span_box(min(xo, xo - side * 0.08), max(xo, xo - side * 0.08), WALL_H - 0.02, WALL_H + 0.14, -h, h, 0.03), C("timber"), jitter=0.04)
        studs = [-0.42, 0.42] if h < 3 else ([-0.62, -0.25, 0.25, 0.62] if h < 6 else [-0.7, -0.45, -0.2, 0.2, 0.45, 0.7])
        for f in studs:
            z = f * h
            ytop = roof_y(abs(z), h, rise) - 0.12
            p.add(rbox((0.08, ytop - WALL_H - 0.1, 0.16), (xo - side * 0.04, (WALL_H + 0.1 + ytop) / 2, z), 0.025), C("timber_dark"), jitter=0.05)
        if h >= 3:
            yc = WALL_H + rise * 0.48
            zc = (1 - (yc - WALL_H - 0.12) / rise) * h * 0.8
            p.add(span_box(min(xo, xo - side * 0.08), max(xo, xo - side * 0.08), yc, yc + 0.14, -zc, zc, 0.025), C("timber_dark"), jitter=0.04)
        # round attic window
        wins = [(0.0, WALL_H + rise * 0.36)] if h < 6 else [(-h * 0.33, WALL_H + rise * 0.24), (h * 0.33, WALL_H + rise * 0.24), (0.0, WALL_H + rise * 0.6)]
        for wz, wy in wins:
            r = 0.3 if h < 6 else 0.36
            ring = []
            for k in range(24):
                a = 2 * math.pi * k / 24
                ring.append((wz + math.cos(a) * (r + 0.08), wy + math.sin(a) * (r + 0.08)))
            inner = [(wz + math.cos(2 * math.pi * k / 24) * r, wy + math.sin(2 * math.pi * k / 24) * r) for k in range(24)]
            bm = panel_hole(ring, inner, 0, 0.12, True, 1, 0.0, 24)
            for v in bm.verts:
                a, y, e = v.co
                v.co = Vector((xo + side * (e - 0.06), y, a))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
            p.add(bm, C("timber_light"), jitter=0.02)
            disc = cyl((xo - side * 0.05, wy, wz), (xo - side * 0.03, wy, wz), r, segs=24)
            p.add(disc, C("glass"), mat="hs_glass", jitter=0.0)
            p.add(rbox((0.05, 2 * r, 0.05), (xo - side * 0.01, wy, wz), 0.01, 1), C("timber_light"), jitter=0.0)
            p.add(rbox((0.05, 0.05, 2 * r), (xo - side * 0.01, wy, wz), 0.01, 1), C("timber_light"), jitter=0.0)


def barge_boards(p, h, rise, col, rad=0.085):
    for side in (-1, 1):
        x = side * (h + GABLE_O - 0.04)
        for s in (-1, 1):
            path = []
            for i in range(25):
                d = (h + EAVE_O) * (1 - i / 24)
                path.append((x, roof_y(d, h, rise) + 0.04, s * d))
            # curl at the eave end
            d0 = h + EAVE_O
            y0 = roof_y(d0, h, rise) + 0.04
            curl = []
            for k in range(1, 9):
                a = math.radians(-90 + k * 40)
                curl.append((x, y0 - 0.16 + 0.16 * math.sin(math.radians(90 + k * 40)) * 0 + 0.16 * (math.cos(a) * 0 + 0) , s * (d0 + 0.0)))
            spiral = []
            for k in range(10):
                a = math.radians(k * 36)
                rr = 0.17 * (1 - k / 14)
                spiral.append((x, y0 - rr + rr * math.cos(a) - 0.0, s * (d0 + rr * math.sin(a))))
            full = list(reversed(spiral[1:])) + path
            full = [spiral[0]] + path if False else full
            p.add(tube(full, rad, 6, True, flat=1.3, up=(0, 1, 0)), col, jitter=0.03)


def roof_surface(p, h, rise, thick, col, mat, lift=0.0):
    """Curved roof deck, both slopes. Top surface UVs: U = x (m), V = metres up the slope from the eave
    (shingle/thatch textures: image-up = up the slope)."""
    pts, L = slope_profile(h, rise)
    xs = h + GABLE_O
    for side in (-1, 1):
        bm = bmesh.new()
        uvl = bm.loops.layers.uv.new("UVMap")
        top, bot = [], []
        for (d, y) in pts:
            top.append((bm.verts.new((-xs, y + lift, side * d)), bm.verts.new((xs, y + lift, side * d))))
            bot.append((bm.verts.new((-xs, y - thick, side * d)), bm.verts.new((xs, y - thick, side * d))))
        faces = []
        n = len(pts)
        for i in range(n - 1):
            f = bm.faces.new((top[i][0], top[i][1], top[i + 1][1], top[i + 1][0]))
            for lp in f.loops:
                j = 0 if lp.vert in (top[i][0], top[i + 1][0]) else 1
                ii = i if lp.vert in top[i] else i + 1
                lp[uvl].uv = ((-xs if j == 0 else xs), L[ii])
            faces.append(f)
            g = bm.faces.new((bot[i][0], bot[i + 1][0], bot[i + 1][1], bot[i][1]))
            e0 = bm.faces.new((top[i][0], top[i + 1][0], bot[i + 1][0], bot[i][0]))
            e1 = bm.faces.new((top[i][1], bot[i][1], bot[i + 1][1], top[i + 1][1]))
            for ff in (g, e0, e1):
                for lp in ff.loops:
                    co = lp.vert.co
                    lp[uvl].uv = (co.z if ff is not g else co.x, co.y if ff is not g else co.z)
        for a, b in ((0, 0), (n - 1, n - 1)):
            ff = bm.faces.new((top[a][0], bot[a][0], bot[a][1], top[a][1]))
            for lp in ff.loops:
                lp[uvl].uv = (lp.vert.co.x, lp.vert.co.y)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        p.add(bm, col, mat=mat, jitter=0.0, sharp=50, uv="src")


def eave_tabs(p, h, rise, seed, rows=2):
    """Modelled shingle tabs along the eaves (silhouette + chipped, jittered tips); the texture carries the rest."""
    rnd = R(seed)
    pts, L = slope_profile(h, rise)
    xs = h + GABLE_O
    TW, TL, ROW = 0.3, 0.36, 0.2
    for side in (-1, 1):
        bm = bmesh.new()
        cols = []
        for row in range(rows):
            a = 0.0 + row * ROW
            off = (TW / 2) if row % 2 else 0.0
            x = -xs + off
            while x < xs - TW * 0.4:
                cx = x + TW / 2 + rnd.uniform(-0.012, 0.012)
                w = TW * rnd.uniform(0.92, 0.99)
                chip = rnd.random() < 0.25
                outline = [(w / 2, TL), (-w / 2, TL)] + [(-math.cos(math.pi * k / 6) * w / 2,
                            w / 2 - math.sin(math.pi * k / 6) * w / 2 * (0.75 if chip and k in (2, 3) else 1.0)) for k in range(7)]
                top_v, bot_v = [], []
                for (ox, ov) in outline:
                    d, y, td, ty = at_arc(pts, L, a + ov)
                    nd, ny = -ty, td
                    if ny < 0:
                        nd, ny = -nd, -ny
                    ro = 0.025 + 0.05 * (1 - ov / TL)
                    top_v.append(bm.verts.new((cx + ox, y + ny * ro, side * (d + nd * ro))))
                    bot_v.append(bm.verts.new((cx + ox, y + ny * (ro - 0.04), side * (d + nd * (ro - 0.04)))))
                fs = [bm.faces.new(top_v)]
                nv = len(outline)
                for i in range(nv):
                    j = (i + 1) % nv
                    fs.append(bm.faces.new((top_v[i], bot_v[i], bot_v[j], top_v[j])))
                g = rnd.uniform(0.9, 1.1)
                cols.append((fs, [g, g, g, 1.0], (cx + rnd.random(), a)))
                x += TW
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        if "hs_roof" not in p.mats:
            p.mats.append("hs_roof")
        mi = p.mats.index("hs_roof")
        vmap = {v: p.bm.verts.new(v.co) for v in bm.verts}
        for fs, c, (u0, v0) in cols:
            for f in fs:
                nf = p.bm.faces.new([vmap[v] for v in f.verts])
                nf.material_index = mi
                nf.smooth = True
                for lp in nf.loops:
                    lp[p.cl] = (c[0], c[1], c[2], 1.0)
                    lp[p.uv].uv = (lp.vert.co.x, v0 + lp.vert.co.y * 0.3)
        bm.free()


def thatch(p, h, rise, seed):
    """Thick thatch: textured deck + fat rolled eaves, ridge and gable edges (thatch texture runs across the rolls)."""
    rnd = R(seed)
    roof_surface(p, h, rise, 0.34, C("thatch"), "hs_thatch", lift=0.12)
    pts, L = slope_profile(h, rise)
    xs = h + GABLE_O + 0.06
    for side in (-1, 1):
        for k, (a, r) in enumerate(((0.06, 0.22), (0.55, 0.13))):
            d, y, td, ty = at_arc(pts, L, a)
            path = [(-xs - 0.04 + 2 * (xs + 0.04) * i / 16, y + 0.12 + 0.012 * math.sin(i * 1.3 + k), side * (d + 0.02)) for i in range(17)]
            p.add(tube(path, r, 10, True, flat=0.75), C("thatch2" if k == 0 else "thatch"), jitter=0.03, sharp=70)
    yr = roof_y(0, h, rise)
    path = [(-xs - 0.1 + 2 * (xs + 0.1) * i / 16, yr + 0.2 - 0.04 * math.sin(math.pi * i / 16), 0) for i in range(17)]
    p.add(tube(path, 0.3, 12, True, flat=0.85), C("thatch_dark"), jitter=0.03, sharp=70)
    for i in range(int(xs * 2 / 0.6) + 1):   # spar pegs across the ridge
        x = -xs + 0.3 + i * 0.6
        if x > xs - 0.2:
            break
        for s_ in (-1, 1):
            p.add(beam((x, yr + 0.22, s_ * 0.05), (x + 0.12, yr + 0.12, s_ * 0.34), 0.035, 0.035, 0.01), C("timber_light"), jitter=0.04)
    for gside in (-1, 1):
        for s_ in (-1, 1):
            path = []
            for i in range(21):
                d = (h + EAVE_O) * (1 - i / 20)
                path.append((gside * (xs + 0.02), roof_y(d, h, rise) + 0.16, s_ * d))
            p.add(tube(path, 0.18, 9, True, flat=0.9), C("thatch2"), jitter=0.03, sharp=70)


def ridge_cap(p, h, rise):
    xs = h + GABLE_O + 0.06
    yr = roof_y(0, h, rise)
    path = [(-xs + 2 * xs * i / 16, yr + 0.06 - 0.035 * math.sin(math.pi * i / 16), 0) for i in range(17)]
    p.add(tube(path, 0.14, 10, True, flat=0.85), [0.8, 0.8, 0.8, 0.0], mat="hs_roof", jitter=0.0, sharp=70)
    for s in (-1, 1):
        p.add(blob((s * (xs + 0.02), yr + 0.16, 0), (0.13, 0.15, 0.13), 2), [0.75, 0.75, 0.75, 0.0], mat="hs_paint", jitter=0.0)
        p.add(cyl((s * (xs + 0.02), yr + 0.28, 0), (s * (xs + 0.02), yr + 0.5, 0), 0.03, 0.01, 6), C("iron"), jitter=0.0)


def chimney(parent, h, rise, seed):
    rnd = R(seed)
    c = parent.child("Chimney")
    cx, cz = h * 0.45, -h * 0.42
    yb = WALL_H - 0.2
    yt = roof_y(0, h, rise) + 0.3
    lean = rnd.uniform(-4, -2)

    def lp(x, y, z):  # lean around the base
        a = math.radians(lean) * (y - yb) / (yt - yb)
        return (cx + x + (y - yb) * math.sin(math.radians(lean)) * 0.5, y, cz + z)
    W = 0.78 if h < 3 else 0.95
    c.add(span_box(cx - W / 2 + 0.06, cx + W / 2 - 0.06, yb, yt, cz - W / 2 + 0.06, cz + W / 2 - 0.06, 0.03), C("mortar"), jitter=0.0)
    y = yb
    ci = 0
    while y < yt - 0.05:
        hh = min(rnd.uniform(0.2, 0.28), yt - y)
        for face in range(4):
            off = rnd.uniform(-0.1, 0.1)
            for k in range(2):
                w = W / 2 + (off if k == 0 else -off)
                pos = -W / 2 + (0 if k == 0 else W / 2 + off) + w / 2
                lean_dx = (y - yb) * math.sin(math.radians(lean)) * 0.6
                if face == 0:
                    ctr, sz = (cx + pos + lean_dx, y + hh / 2, cz - W / 2 + 0.06), (w - 0.03, hh - 0.03, 0.16)
                elif face == 1:
                    ctr, sz = (cx + pos + lean_dx, y + hh / 2, cz + W / 2 - 0.06), (w - 0.03, hh - 0.03, 0.16)
                elif face == 2:
                    ctr, sz = (cx - W / 2 + 0.06 + lean_dx, y + hh / 2, cz + pos), (0.16, hh - 0.03, w - 0.03)
                else:
                    ctr, sz = (cx + W / 2 - 0.06 + lean_dx, y + hh / 2, cz + pos), (0.16, hh - 0.03, w - 0.03)
                c.add(rbox(sz, ctr, min(0.06, hh * 0.35), 2, rot=(0, rnd.uniform(-3, 3), rnd.uniform(-2, 2))),
                      C(rnd.choice(["stone", "stone3", "stone_lav", "stone2"])), jitter=0.06)
        y += hh
        ci += 1
    dx = (yt - yb) * math.sin(math.radians(lean)) * 0.6
    c.add(rbox((W + 0.18, 0.14, W + 0.18), (cx + dx, yt + 0.05, cz), 0.05), C("stone3"), jitter=0.03)
    c.add(cyl((cx + dx, yt + 0.1, cz), (cx + dx, yt + 0.42, cz), 0.17, 0.13, 12), C("chimney_pot"), jitter=0.03)
    c.add(cyl((cx + dx, yt + 0.4, cz), (cx + dx, yt + 0.47, cz), 0.16, 0.16, 12), C("chimney_pot"), jitter=0.0)
    c.add(blob((cx + dx + 0.2, yt + 0.12, cz + 0.2), (0.16, 0.04, 0.14), 1, 0.3, 3), C("moss"), jitter=0.04)


def build_roof(n, style, seed=21):
    h = n * U / 2
    rise = RIDGE[n]
    p = Piece("roof_%d_%s" % (n, style))
    gables(p, h, rise, seed)
    if style == "shingle":
        roof_surface(p, h, rise, 0.18, [1.0, 1.0, 1.0, 0.0], "hs_roof", lift=0.04)
        eave_tabs(p, h, rise, seed + 1)
        barge_boards(p, h, rise, C("timber"))
        ridge_cap(p, h, rise)
    else:
        thatch(p, h, rise, seed + 1)
    chimney(p, h, rise, seed + 2)
    return p


# ================================================================== door + lantern
def build_door_leaf(seed=5):
    rnd = R(seed)
    p = Piece("door_leaf")
    hw = OPEN_W / 2 - 0.025
    r = hw
    bottom = FLOOR_Y + 0.02
    th = 0.08

    def top_at(x):
        return ARCH_SPRING + math.sqrt(max(0.0, r * r - x * x))

    nb = 5
    for i in range(nb):
        xa = -hw + 2 * hw * i / nb + 0.006
        xb = -hw + 2 * hw * (i + 1) / nb - 0.006
        poly = [(xa, bottom), (xb, bottom)]
        for k in range(7):
            x = xb + (xa - xb) * k / 6
            poly.append((x, top_at(x)))
        bm = prism(poly, -th / 2, th / 2)
        bevel(bm, 0.012, 1)
        tx(bm, loc=(hw, 0, 0))
        p.add(bm, C(rnd.choice(["door", "door", "door2"])), jitter=0.05, uv="long", uv_off=(rnd.random(), rnd.random()))
    # cross battens on the inside face
    for yy in (0.75, 1.95):
        p.add(span_box(0.08, 2 * hw - 0.08, yy, yy + 0.16, th / 2 - 0.005, th / 2 + 0.035, 0.015), C("door_dark"), jitter=0.03)
    # iron strap hinges on the outside
    for yy in (0.72, 2.0):
        p.add(span_box(0.02, 2 * hw * 0.72, yy, yy + 0.07, -th / 2 - 0.022, -th / 2 + 0.005, 0.012, 1), C("iron"), jitter=0.0)
        p.add(cyl((2 * hw * 0.72, yy + 0.035, -th / 2 - 0.01), (2 * hw * 0.72, yy + 0.035, -th / 2 + 0.005), 0.06, segs=10), C("iron"), jitter=0.0)
        p.add(cyl((0.0, yy - 0.05, 0), (0.0, yy + 0.12, 0), 0.035, segs=8), C("iron"), jitter=0.0)
    # ring handle + knocker plate
    hx = 2 * hw - 0.22
    p.add(cyl((hx, 1.42, -th / 2 - 0.02), (hx, 1.42, -th / 2), 0.07, segs=12), C("brass"), jitter=0.0)
    ring = []
    for k in range(17):
        a = 2 * math.pi * k / 16
        ring.append((hx + math.cos(a) * 0.07, 1.33 + math.sin(a) * 0.07, -th / 2 - 0.045))
    p.add(tube(ring, 0.016, 6, False), C("brass"), jitter=0.0)
    p.add(cyl((hx, 1.42, th / 2), (hx, 1.42, th / 2 + 0.06), 0.03, segs=8), C("brass"), jitter=0.0)
    # little round window
    wy = ARCH_SPRING + 0.08
    outer = [(hw + math.cos(2 * math.pi * k / 20) * 0.19, wy + math.sin(2 * math.pi * k / 20) * 0.19) for k in range(20)]
    inner = [(hw + math.cos(2 * math.pi * k / 20) * 0.13, wy + math.sin(2 * math.pi * k / 20) * 0.13) for k in range(20)]
    p.add(panel_hole(outer, inner, -th / 2 - 0.03, th / 2 + 0.01, True, 1, 0.0, 20), C("timber_light"), jitter=0.0)
    p.add(cyl((hw, wy, -0.005), (hw, wy, 0.005), 0.135, segs=20), C("glass"), mat="hs_glass", jitter=0.0)
    p.add(rbox((0.02, 0.26, 0.03), (hw, wy, 0), 0.005, 1), C("timber_light"), jitter=0.0)
    p.add(rbox((0.26, 0.02, 0.03), (hw, wy, 0), 0.005, 1), C("timber_light"), jitter=0.0)
    # wreath of leaves + berries on the outside (cozy!)
    for k in range(14):
        a = 2 * math.pi * k / 14
        p.add(blob((hw + math.cos(a) * 0.24, 1.98 + math.sin(a) * 0.24 - 0.55, -th / 2 - 0.05), (0.07, 0.06, 0.04), 1, 0.2, k),
              C(rnd.choice(["leaf", "leaf2", "moss_dark"])), jitter=0.06)
        if k % 3 == 0:
            p.add(blob((hw + math.cos(a + 0.2) * 0.26, 1.43 + math.sin(a + 0.2) * 0.26, -th / 2 - 0.08), (0.03, 0.03, 0.03), 1),
                  C("flower_red"), jitter=0.0)
    return p


def build_porch_light():
    p = Piece("porch_light")
    # wall plate + curly bracket
    p.add(span_box(-0.09, 0.09, 2.55, 2.95, -0.04, 0.0, 0.02), C("iron"), jitter=0.0)
    path = [(0, 2.78, -0.02), (0, 2.82, -0.2), (0, 2.85, -0.38), (0, 2.82, -0.5)]
    p.add(tube(path, 0.025, 6, True), C("iron"), jitter=0.0)
    curl = [(0, 2.72 + 0.08 * math.sin(a), -0.15 - 0.08 * math.cos(a)) for a in [i * 0.6 for i in range(10)]]
    p.add(tube(curl, 0.014, 5, True), C("iron"), jitter=0.0)
    p.add(cyl((0, 2.82, -0.5), (0, 2.62, -0.5), 0.008, segs=5), C("iron"), jitter=0.0)
    # lantern
    cz = -0.5
    p.add(cyl((0, 2.6, cz), (0, 2.66, cz), 0.11, 0.07, 8), C("iron"), jitter=0.0)          # top cap
    p.add(cyl((0, 2.66, cz), (0, 2.72, cz), 0.05, 0.015, 8), C("iron"), jitter=0.0)
    p.add(cyl((0, 2.28, cz), (0, 2.6, cz), 0.085, 0.095, 8), C("glow"), mat="hs_glass", jitter=0.0)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        p.add(cyl((math.cos(a) * 0.095, 2.27, cz + math.sin(a) * 0.095), (math.cos(a) * 0.1, 2.61, cz + math.sin(a) * 0.1), 0.012, segs=5), C("iron"), jitter=0.0)
    p.add(cyl((0, 2.22, cz), (0, 2.29, cz), 0.07, 0.11, 8), C("iron"), jitter=0.0)
    p.add(blob((0, 2.2, cz), (0.03, 0.03, 0.03), 1), C("brass"), jitter=0.0)
    return p



# ================================================================== fireplace
def build_fireplace(seed=9):
    """Stone hearth for a room's inner wall. Wall-segment frame: x along the wall (-0.75..0.75 + a bit), the wall's inner
    face at z = T, the fireplace stands inside the room (z > T). Child "Fire" holds the flames (hs_fire)."""
    rnd = R(seed)
    p = Piece("fireplace")
    z0, z1 = T, T + 0.62
    hw = 0.78
    # lower breast with an arched firebox
    outer = [(-hw, FLOOR_Y), (-hw, 1.38), (hw, 1.38), (hw, FLOOR_Y)]
    inner = arch_pts(0.42, 0.78, 12, FLOOR_Y + 0.08)
    p.add(panel_hole(outer, inner, z0 + 0.02, z1, False, 2, 0.0, 40), C("stone3"), jitter=0.03, ao=(FLOOR_Y, 0.7, 0.85))
    # firebox back (sooty) + floor
    p.add(span_box(-0.46, 0.46, FLOOR_Y, 1.25, z0, z0 + 0.06, 0.02), [0.2, 0.17, 0.16, 0.0], mat="hs_main", jitter=0.0)
    p.add(span_box(-0.46, 0.46, FLOOR_Y, FLOOR_Y + 0.08, z0, z1, 0.02), [0.25, 0.21, 0.19, 0.0], mat="hs_main", jitter=0.0)
    # voussoir arch stones around the opening
    n = 7
    for i in range(n):
        a0, a1 = math.pi * i / n, math.pi * (i + 1) / n
        r0, r1 = 0.43, 0.6
        pts = [(math.cos(a0) * r0, math.sin(a0) * r0), (math.cos(a0) * r1, math.sin(a0) * r1),
               (math.cos(a1) * r1, math.sin(a1) * r1), (math.cos(a1) * r0, math.sin(a1) * r0)]
        pts = [(-x, y + 0.78) for x, y in pts]
        pts.reverse()
        st = prism(pts, z1 - 0.01, z1 + 0.07)
        bevel(st, 0.02, 2)
        p.add(st, C(rnd.choice(["stone", "stone_lav", "stone2"])), jitter=0.05, uv_off=(rnd.random(), rnd.random()))
    # mantel beam + corbels
    p.add(beam((-hw - 0.12, 1.45, z0 + 0.4), (hw + 0.12, 1.45, z0 + 0.4), 0.8, 0.16, 0.03), C("timber"), jitter=0.04)
    for sx in (-1, 1):
        p.add(beam((sx * (hw - 0.08), 1.12, z1 + 0.02), (sx * (hw - 0.08), 1.37, z1 + 0.02), 0.14, 0.14, 0.03), C("timber"), jitter=0.04)
    # chimney breast up to the wall top, slightly tapered
    p.add(span_box(-0.6, 0.6, 1.53, WALL_H, z0 + 0.02, z0 + 0.46, 0.03), C("stone3"), jitter=0.03)
    p.add(span_box(-0.66, 0.66, 1.53, 1.62, z0 + 0.02, z0 + 0.5, 0.02), C("timber_dark"), jitter=0.03)
    # hearth slab
    poly = [(math.cos(math.pi * i / 12) * 1.0, math.sin(math.pi * i / 12) * 0.55) for i in range(13)]
    hs = prism([(x, z) for x, z in reversed(poly)], 0, 1)
    for v in hs.verts:
        x, zz, e = v.co
        v.co = Vector((x, FLOOR_Y - 0.02 + e * 0.08, z1 + zz * 0.85 - 0.25))
    bmesh.ops.recalc_face_normals(hs, faces=hs.faces[:])
    bevel(hs, 0.03, 2)
    p.add(hs, C("step"), jitter=0.03)
    # logs
    for i, (x, r) in enumerate(((-0.17, 0.0), (0.15, 0.3), (0.0, -0.2))):
        y = FLOOR_Y + 0.14 + (0.1 if i == 2 else 0.0)
        p.add(cyl((x - 0.2, y, z0 + 0.3 + r * 0.2), (x + 0.2, y + 0.02, z0 + 0.32 - r * 0.2), 0.065, segs=8), C("timber"), jitter=0.05)
    # mantel dressing: candles + a little jar of flowers
    for x in (-0.6, -0.48, 0.55):
        hgt = rnd.uniform(0.12, 0.2)
        p.add(cyl((x, 1.53, z0 + 0.55), (x, 1.53 + hgt, z0 + 0.55), 0.03, segs=8), C("plaster_in"), mat="hs_main", jitter=0.02)
        p.add(blob((x, 1.56 + hgt, z0 + 0.55), (0.018, 0.035, 0.018), 1), C("glow"), mat="hs_fire", jitter=0.0)
    p.add(cyl((0.25, 1.53, z0 + 0.52), (0.25, 1.68, z0 + 0.52), 0.06, 0.05, 10), C("chimney_pot"), mat="hs_main", jitter=0.02)
    for k in range(5):
        a = k * 1.25
        p.add(blob((0.25 + math.cos(a) * 0.05, 1.74, z0 + 0.52 + math.sin(a) * 0.05), (0.035, 0.03, 0.035), 1),
              C(["flower_pink", "flower_yellow", "flower_white"][k % 3]), jitter=0.02)
    # flames (child so Godot can animate them)
    f = p.child("Fire")
    for i, (x, hgt, r) in enumerate(((-0.12, 0.42, 0.11), (0.1, 0.34, 0.09), (0.0, 0.52, 0.12), (0.2, 0.26, 0.07), (-0.24, 0.28, 0.07))):
        cone = cyl((x, FLOOR_Y + 0.15, z0 + 0.3), (x, FLOOR_Y + 0.15 + hgt, z0 + 0.3), r, 0.005, 8)
        f.add(cone, C("glow"), mat="hs_fire", jitter=0.0)
    return p


# ================================================================== main
def all_jobs():
    jobs = {}
    for k in ("plain_a", "plain_b", "window", "arch", "door"):
        jobs["wall_" + k] = (lambda k=k: build_wall(k, seed={"plain_a": 7, "plain_b": 9, "window": 13, "arch": 17, "door": 19}[k]))
    jobs["corner"] = build_corner
    for n in (3, 5, 10):
        jobs["floor_%d" % n] = (lambda n=n: build_floor(n))
        jobs["ceil_%d" % n] = (lambda n=n: build_ceiling(n))
        for st in ("shingle", "thatch"):
            jobs["roof_%d_%s" % (n, st)] = (lambda n=n, st=st: build_roof(n, st, seed=21 + n))
    jobs["door_leaf"] = build_door_leaf
    jobs["porch_light"] = build_porch_light
    jobs["fireplace"] = build_fireplace
    return jobs


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    jobs = all_jobs()
    for name, fn in jobs.items():
        if want and name not in want:
            continue
        export(fn(), name)
