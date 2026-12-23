"""High-detail storybook building kit (DESIGN v4): individual shingles, voussoir stones, plank doors with iron
hardware, framed windows with plank shutters, stone chimneys, brick patches, ivy. Everything gets metre UVs
(envlib.box_uv) so the Materials team's tileable sets read at the right scale."""
import math, random
from envlib import *
from buildkit import wall_mat, put, WALL_ROT, lantern, flower_box


# ---------------------------------------------------------------------------------- roof
def lock_tile_uv(bm, o, pu, pv, rnd, cell):
    """UV a single roof tile onto exactly one shingle of the library texture (cell = shingle size in metres
    of the tiling set, e.g. roof_shingle_clay: 1.75 m / 7 across = 0.25 m), random column/row per tile."""
    uvl = bm.loops.layers.uv.verify()
    bm.faces.layers.int.new("lockuv")
    U = pu - o
    V = pv - o
    lu, lv = max(U.length, 1e-4), max(V.length, 1e-4)
    Uh, Vh = U / lu, V / lv
    cu, cv = cell
    k, r = rnd.randrange(0, 7), rnd.randrange(0, 5)
    for f in bm.faces:
        for l in f.loops:
            d = l.vert.co - o
            uu = min(1.0, max(0.0, d.dot(Uh) / lu))
            vv = min(1.0, max(0.0, d.dot(Vh) / lv))
            # v: tile top (towards ridge) = 1, rounded tail = 0
            l[uvl].uv = ((k + uu) * cu, (r + 1.0 - vv) * cv)


# asset name -> (tile width, row height, segments per tile): roofs that cost > 50k tris at the default 0.44 / 0.36 / 6
BIG_ROOFS = {"tavern": (0.58, 0.46, 4), "general_store": (0.58, 0.46, 4)}
# assets whose roofs are built as low-poly course strips (see tile_roof): the walk-in roof overlays (budget < 8k tris)
STRIP_ROOFS = set()


def tile_roof(a, w, d, z, h, mat, overhang=0.6, tile_w=0.44, row_h=0.36, th=0.07, seed=0, axis="x",
              ridge_mat="wood_dark", mats=None, cell=(0.25, 0.35), **kw):
    """Gable roof made of individual rounded-bottom tiles (each its own little bevelled slab), rows overlapping
    like real shingles, with jitter so it feels hand-laid. mats: optional list of (material, weight) for colour mixing."""
    # performance: the biggest roofs use slightly larger tiles with fewer segments (same look at gameplay distance)
    nseg = 6
    if getattr(a, "name", "") in BIG_ROOFS:
        tile_w, row_h, nseg = BIG_ROOFS[a.name]
    L = w if axis == "x" else d
    S = d if axis == "x" else w
    f = roof_surface(L, S, h, overhang, **kw)
    hd = S / 2 + overhang
    slope_len = math.hypot(hd, h)
    rows = max(3, int(slope_len / row_h))
    hw = L / 2 + overhang
    ntiles = max(4, int(2 * hw / tile_w))
    rnd = random.Random(seed)
    R = Matrix.Rotation(math.radians(90), 4, "Z") if axis == "y" else Matrix()
    strip = getattr(a, "name", "") in STRIP_ROOFS
    for side in (-1, 1):
        if strip:
            # low-poly: each course is ONE strip (top surface + front lip) with scalloped tile tails along its lower edge;
            # the tiled roof texture / normal map supplies the per-tile detail (Housing's shell-kit approach)
            for r in range(rows):
                v0 = r / rows
                v1 = min(1.04, (r + 1) / rows + 0.45 / rows)
                off = 0.5 * (r % 2)
                lift = 0.035 + 0.03 * ((r % 3) / 2)
                us = []
                for t in range(-1, ntiles + 1):
                    for i in range(nseg):
                        q = i / nseg
                        u = -1 + 2 * (t + off + q * 0.98) / ntiles
                        if -1 <= u <= 1:
                            xr = 2 * q - 1
                            us.append((u, 0.11 / rows * (1 - math.sqrt(max(0.0, 1 - xr * xr * 0.98)))))   # gentle scallop: texture draws the round tails
                us = sorted(set([(-1.0, 0.0)] + us + [(1.0, 0.0)]))
                bm = bmesh.new()
                up, lo, lip = [], [], []
                for u, tab in us:
                    p0 = f(u, v0, side); p0.z += lift
                    p1 = f(u, min(v1 - tab, 1.04), side); p1.z += lift + 0.035
                    up.append(bm.verts.new(p0)); lo.append(bm.verts.new(p1)); lip.append(bm.verts.new(p1 - Vector((0, 0, th))))
                for k in range(len(us) - 1):
                    bm.faces.new((up[k], up[k + 1], lo[k + 1], lo[k]))
                    bm.faces.new((lo[k], lo[k + 1], lip[k + 1], lip[k]))
                bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
                for fc in bm.faces:                                    # point outward (up / away from the ridge)
                    if fc.normal.z < -0.2:
                        fc.normal_flip()
                bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector((0, 0, z))) @ R, verts=bm.verts)
                a.add(bm, mat, sharp=50, tint=tuple([1 + rnd.uniform(-0.06, 0.04)] * 3))
            continue
        for r in range(rows):
            v0 = r / rows
            v1 = min(1.04, (r + 1) / rows + 0.45 / rows)    # overlap onto the next row down
            off = 0.5 * (r % 2)
            for t in range(-1, ntiles + 1):
                u0 = -1 + 2 * (t + off) / ntiles
                u1 = u0 + 2 / ntiles * 0.96
                if u1 < -1 or u0 > 1:
                    continue
                u0c, u1c = max(-1.0, u0), min(1.0, u1)
                jt = rnd.uniform(-0.012, 0.012)
                lift = 0.035 + 0.03 * ((r % 3) / 2) + rnd.uniform(0, 0.015)
                P = []
                for i in range(nseg + 1):
                    q = i / nseg
                    u = u0c + (u1c - u0c) * q
                    xr = 2 * q - 1
                    tab = 0.26 / rows * (1 - math.sqrt(max(0.0, 1 - xr * xr * 0.98)))   # semicircular tail
                    col = []
                    for j, v in enumerate((v0, v1 - tab)):
                        p = f(u, min(v, 1.04) + jt, side)
                        p.z += lift + 0.035 * j
                        col.append(p)
                    P.append(col)
                if side < 0:
                    P = list(reversed(P))
                bm = grid_slab(P, th)
                lock_tile_uv(bm, P[0][0], P[-1][0], P[0][-1], rnd, cell)
                bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector((0, 0, z))) @ R, verts=bm.verts)
                m = mat
                if mats:
                    m = rnd.choices([x[0] for x in mats], weights=[x[1] for x in mats])[0]
                a.add(bm, m, sharp=50, tint=tuple([1 + rnd.uniform(-0.07, 0.05)] * 3))
    # chunky ridge cap made of overlapping half-round tiles
    cap_len, cap_seg = (0.8, 6) if strip else (0.55, 10)
    n = int(2 * hw / (cap_len - 0.05)) + 1
    for i in range(n):
        u = -1 + 2 * i / (n - 1)
        p = f(u, 0.0, 1) + Vector((0, 0, z + 0.1))
        cap = cyl(0.16, 0.16, cap_len, cap_seg, rot=(0, 90, 0), loc=(0, 0, 0))
        bmesh.ops.transform(cap, matrix=R @ Matrix.Translation(p - Vector((cap_len / 2, 0, 0))), verts=cap.verts)
        a.add(cap, ridge_mat, sharp=60)
    return f


# ---------------------------------------------------------------------------------- stones & bricks
def stone_course_chimney(a, x, y, z0, top, w=1.0, d=0.9, mat="stone_block", mortar="fieldstone", seed=0, lean=0.015):
    """Chimney stacked from individual rounded stones over a mortar core, flared cap, two pots."""
    rnd = random.Random(seed)
    h = top - z0
    core = rbox(w - 0.1, d - 0.1, h, bev=0.05, loc=(x, y, z0 + h / 2))
    a.add(core, mortar)
    row_h = 0.3
    rows = int(h / row_h)
    for r in range(rows):
        zz = z0 + (r + 0.5) * row_h
        lx = lean * (zz - z0) ** 1.5
        for side, L in ((("y", 1), w), (("y", -1), w), (("x", 1), d), (("x", -1), d)):
            n = max(2, int(L / 0.36))
            for i in range(n):
                u = -L / 2 + (i + 0.5 + 0.5 * (r % 2)) * L / n
                if abs(u) > L / 2 - 0.08:
                    continue
                s = rnd.uniform(0.3, 0.4)
                if side[0] == "y":
                    loc = (x + lx + u, y + side[1] * (d / 2 - 0.02), zz)
                    sc = (s * 1.1, 0.16, row_h * 0.85)
                else:
                    loc = (x + lx + side[1] * (w / 2 - 0.02), y + u, zz)
                    sc = (0.16, s * 1.1, row_h * 0.85)
                bm = rbox(sc[0], sc[1], sc[2], bev=0.06, seg=1, loc=loc)
                wobble(bm, 0.015, 3.0, seed * 1000 + r * 50 + i)
                unit(bm)
                a.add(bm, mat, sharp=None, tint=tuple([1 + rnd.uniform(-0.1, 0.06)] * 3))
    tx = x + lean * h ** 1.5
    a.add(rbox(w + 0.25, d + 0.25, 0.2, bev=0.07, loc=(tx, y, top + 0.05)), mat)
    a.add(rbox(w + 0.1, d + 0.1, 0.15, bev=0.05, loc=(tx, y, top + 0.22)), mat)
    for px, py, r0, hh in ((-0.18, 0.05, 0.17, 0.5), (0.22, -0.1, 0.14, 0.38)):
        a.add(cyl(r0, r0 * 1.15, hh, 14, loc=(tx + px, y + py, top + 0.28), bev=0.03), "chimney_pot")
        a.add(torus(r0 * 1.12, 0.035, 14, 5, loc=(tx + px, y + py, top + 0.28 + hh)), "chimney_pot", sharp=None)


def brick_patch(a, side, w, d, u, z, cols=3, rows=3, seed=0, mat="brick"):
    """A few bricks peeking through cracked plaster — classic storybook wear."""
    rnd = random.Random(seed)
    for r in range(rows):
        for c in range(cols - (r % 2)):
            if rnd.random() < 0.18:
                continue
            x = (c - cols / 2 + 0.5 + 0.5 * (r % 2)) * 0.26
            bm = unit(rbox(0.24, 0.06, 0.1, bev=0.02, loc=(x, 0.02, r * 0.12)))
            put(a, bm, mat, wall_mat(side, w, d, u + rnd.uniform(-0.01, 0.01), 0.0, z), sharp=None)


def voussoir_arch(a, M, width, height, depth=0.28, stones=11, mat="stone_block", seed=0, keystone=True):
    """Individual wedge stones around a round-topped opening (local wall frame: opening in XZ, wall at y=0)."""
    rnd = random.Random(seed)
    r = width / 2
    cz = height - r
    for i in range(stones):
        a0 = math.pi * i / stones
        a1 = math.pi * (i + 1) / stones
        gap = 0.012
        prof = []
        for ang, rr in ((a0 + gap, r + 0.02), (a1 - gap, r + 0.02), (a1 - gap, r + 0.3), (a0 + gap, r + 0.3)):
            prof.append((math.cos(ang) * rr, cz + math.sin(ang) * rr))
        bm = prism(prof, depth, axis="y")
        bevel(bm, 0.035, 2)
        unit(bm)
        xf(bm, loc=(0, 0.05, 0))
        is_key = keystone and i == stones // 2
        if is_key:
            xf(bm, scale=(1.0, 1.25, 1.0))
            for v in bm.verts:
                if v.co.z > cz + r + 0.2:
                    v.co.z += 0.08
        put(a, bm, mat, M.copy(), sharp=50)
    # jamb stones down the sides
    n = max(2, int(cz / 0.42))
    for sgn in (-1, 1):
        for k in range(n):
            zz = (k + 0.5) * cz / n
            wdt = 0.3 if k % 2 == 0 else 0.42
            bm = rbox(wdt, depth, cz / n - 0.03, bev=0.04, loc=(sgn * (r + wdt / 2 + 0.01), 0.05, zz))
            wobble(bm, 0.012, 3.0, seed + k * 7 + sgn)
            unit(bm)
            put(a, bm, mat, M.copy(), sharp=None)


# ---------------------------------------------------------------------------------- door & windows
def plank_door(a, side, w, d, u, dw=1.6, dh=3.0, mat="door_green", frame_mat="stone_block", z=0.0, seed=0,
               step=True, lamp=True, knocker=True):
    """Closed arched plank door in a stone arch (owner P48: closed unless the building is enterable). Registers its frame
    volume: anything else crossing the doorway is cut away at export."""
    M = wall_mat(side, w, d, u, 0.0, z)
    r_ = dw / 2
    add_door_volume(a, M, -r_ - 0.02, r_ + 0.02, 0.035, 0.45, 0.0, dh - 0.3 * r_, "closed")
    with door_scope(a):
        _plank_door(a, M, dw, dh, mat, frame_mat, seed, step, lamp, knocker)


def _plank_door(a, M, dw, dh, mat, frame_mat, seed, step, lamp, knocker):
    rnd = random.Random(seed)
    r = dw / 2
    # recessed dark reveal behind the door
    put(a, prism(arch_profile(dw + 0.08, dh + 0.04, 14), 0.1, axis="y"), "wood_dark", M @ Matrix.Translation(Vector((0, -0.02, 0))))
    # individual vertical planks cut to the arch
    n = 5
    for i in range(n):
        x0 = -r + dw * i / n + 0.012
        x1 = -r + dw * (i + 1) / n - 0.012
        prof = [(x0, 0.0), (x1, 0.0)]
        for k in range(5):
            xx = x1 + (x0 - x1) * k / 4
            top = dh - r + math.sqrt(max(0.0, r * r - xx * xx))
            prof.append((xx, top - 0.02))
        bm = prism(prof, 0.1 + rnd.uniform(-0.01, 0.01), axis="y")
        bevel(bm, 0.018, 1)
        xf(bm, loc=(0, 0.1, 0))
        put(a, bm, mat, M.copy(), sharp=50, )
    # iron strap hinges with rivets
    for zz in (0.55, dh - r - 0.15):
        put(a, rbox(dw * 0.82, 0.03, 0.12, bev=0.012, loc=(-r * 0.15, 0.17, zz)), "iron_black", M.copy())
        put(a, sphere(0.06, 10, 6, loc=(-r * 0.15 + dw * 0.41, 0.17, zz), scale=(1, 0.5, 1)), "iron_black", M.copy(), sharp=None)
        for k in range(4):
            put(a, sphere(0.022, 6, 4, loc=(-r + 0.15 + k * dw * 0.22, 0.19, zz)), "iron_black", M.copy(), sharp=None)
    # handle, keyhole plate, knocker
    put(a, rbox(0.1, 0.03, 0.28, bev=0.02, loc=(r * 0.62, 0.17, dh * 0.4)), "brass", M.copy())
    put(a, torus(0.08, 0.018, 14, 6, rot=(90, 0, 0), loc=(r * 0.62, 0.21, dh * 0.4 - 0.06)), "brass", M.copy(), sharp=None)
    if knocker:
        put(a, torus(0.1, 0.022, 16, 6, rot=(90, 0, 0), loc=(0.0, 0.2, dh * 0.62)), "brass", M.copy(), sharp=None)
        put(a, sphere(0.045, 8, 6, loc=(0.0, 0.19, dh * 0.62 + 0.1)), "brass", M.copy(), sharp=None)
    voussoir_arch(a, M.copy(), dw + 0.04, dh + 0.02, mat=frame_mat, seed=seed)
    if step:
        put(a, rbox(dw + 0.7, 0.75, 0.16, bev=0.05, loc=(0, 0.42, 0.06)), "stone_path", M.copy())
        put(a, rbox(dw + 0.3, 0.45, 0.12, bev=0.04, loc=(0, 0.95, 0.0)), "stone_path", M.copy())
    if lamp:
        put(a, tube([(0, 0, 0), (0, 0.3, 0.05), (0, 0.45, -0.05)], 0.03, sides=6), "iron_black", M @ Matrix.Translation(Vector((r + 0.6, 0, dh * 0.75))), sharp=None)
        lantern(a, M @ Matrix.Translation(Vector((r + 0.6, 0.45, dh * 0.75 - 0.45))), 0.5)


def framed_window(a, side, w, d, u, z, ww=1.0, hh=1.4, arched=True, shutters="door_green", flowers=True,
                  frame="wood_honey", seed=0, panes=(2, 3)):
    """Window with a proper frame (head, jambs, sill), mullions, slightly inset glass, plank shutters with
    Z-braces and hinges, and a planked flower box with flowers."""
    rnd = random.Random(seed)
    M = wall_mat(side, w, d, u, 0.0, z)
    prof = arch_profile(ww, hh, 12) if arched else [(-ww / 2, 0), (ww / 2, 0), (ww / 2, hh), (-ww / 2, hh)]
    put(a, prism(prof, 0.06, axis="y"), "window_glow", M @ Matrix.Translation(Vector((0, -0.01, 0))))
    # frame
    if arched:
        pts = [Vector((ww / 2 + 0.06, 0.07, 0))] + [Vector((x * (1 + 0.12 / ww), 0.07, zz + 0.04)) for x, zz in arch_profile(ww, hh, 12)[2:]] + [Vector((-ww / 2 - 0.06, 0.07, 0))]
        put(a, tube(pts, 0.075, sides=6), frame, M.copy(), sharp=None)
    else:
        put(a, rbox(ww + 0.3, 0.16, 0.14, bev=0.04, loc=(0, 0.07, hh + 0.07)), frame, M.copy())
        for sgn in (-1, 1):
            put(a, rbox(0.12, 0.14, hh, bev=0.03, loc=(sgn * (ww / 2 + 0.06), 0.07, hh / 2)), frame, M.copy())
    put(a, rbox(ww + 0.4, 0.3, 0.1, bev=0.035, loc=(0, 0.12, -0.04)), frame, M.copy())
    put(a, rbox(ww + 0.2, 0.08, 0.08, bev=0.02, loc=(0, 0.05, -0.12)), frame, M.copy())
    # mullions
    cols, rows = panes
    for c in range(1, cols):
        x = -ww / 2 + ww * c / cols
        put(a, rbox(0.05, 0.05, hh - 0.08, bev=0.015, loc=(x, 0.04, (hh - 0.08) / 2)), frame, M.copy())
    for r in range(1, rows):
        zz = hh * r / rows * (0.85 if arched else 1.0)
        put(a, rbox(ww, 0.05, 0.05, bev=0.015, loc=(0, 0.04, zz)), frame, M.copy())
    # plank shutters
    if shutters:
        sw = ww * 0.55
        sh = hh * (0.82 if arched else 1.0)
        for sgn in (-1, 1):
            cx = sgn * (ww / 2 + 0.12 + sw / 2)
            for k in range(3):
                px = cx - sw / 2 + sw * (k + 0.5) / 3
                put(a, rbox(sw / 3 - 0.02, 0.06, sh - rnd.uniform(0, 0.03), bev=0.015, loc=(px, 0.05, sh / 2)), shutters, M.copy())
            for zz in (sh * 0.2, sh * 0.8):
                put(a, rbox(sw * 0.95, 0.04, 0.08, bev=0.012, loc=(cx, 0.1, zz)), shutters, M.copy())
            L = math.hypot(sw * 0.8, sh * 0.6)
            ang = math.degrees(math.atan2(sh * 0.6, sw * 0.8)) * (-sgn)
            put(a, rbox(L, 0.035, 0.07, bev=0.012, loc=(cx, 0.1, sh / 2), rot=(0, ang, 0)), shutters, M.copy())
            for zz in (sh * 0.2, sh * 0.8):
                put(a, rbox(0.28, 0.025, 0.05, bev=0.008, loc=(sgn * (ww / 2 + 0.2), 0.13, zz)), "iron_black", M.copy())
            # heart cut-out, painted dark
            put(a, sphere(0.06, 8, 6, loc=(cx, 0.08, sh * 0.62), scale=(1, 0.3, 1)), "wood_dark", M.copy(), sharp=None)
    if flowers:
        planter_box(a, M @ Matrix.Translation(Vector((0, 0.18, -0.36))), ww + 0.35, seed)


def planter_box(a, M, length, seed=0, petals=("petal_pink", "petal_yellow", "petal_white", "petal_red", "petal_purple")):
    """Flower box from individual planks on brackets, soil, leafy mounds, real five-petal flowers, trailing ivy."""
    rnd = random.Random(seed)
    for k in range(2):
        put(a, rbox(length, 0.04, 0.13, bev=0.012, loc=(0, 0.3, 0.07 + k * 0.14)), "wood_honey", M.copy())
        put(a, rbox(length, 0.04, 0.13, bev=0.012, loc=(0, -0.02, 0.07 + k * 0.14)), "wood_honey", M.copy())
    for sgn in (-1, 1):
        put(a, rbox(0.05, 0.36, 0.3, bev=0.012, loc=(sgn * length / 2, 0.14, 0.14)), "wood_honey", M.copy())
        put(a, tube([(sgn * length * 0.35, -0.02, 0.0), (sgn * length * 0.35, 0.2, -0.2), (sgn * length * 0.35, -0.02, -0.25)], 0.02, sides=5), "iron_black", M.copy(), sharp=None)
    put(a, rbox(length - 0.05, 0.3, 0.04, loc=(0, 0.14, 0.26)), "soil", M.copy())
    planting(a, M, length, 0.14, 0.28, seed, petals)


def planting(a, M, length, y, z, seed=0, petals=("petal_pink", "petal_yellow", "petal_white", "petal_red", "petal_purple"), depth=0.3):
    """Leafy planting for boxes/pots: leaf cards in 3 tones, flower CLUSTERS of one colour (3-7 heads) spilling over the
    front edge, trailing leaf-card stems down the front."""
    rnd = random.Random(seed)
    n = max(4, int(length / 0.12))
    for i in range(n):
        x = -length / 2 + 0.06 + (length - 0.12) * (i + 0.5) / n
        for _ in range(2):
            d = Vector((rnd.uniform(-0.4, 0.4), rnd.uniform(-0.2, 0.9), 1.0)).normalized()
            tone = rnd.choice((0.7, 0.85, 1.0))
            p = Vector((x + rnd.uniform(-0.05, 0.05), y + rnd.uniform(-depth / 2, depth / 2), z + rnd.uniform(0.05, 0.16)))
            card = _card(p, d, rnd.uniform(0.18, 0.26), rnd, (2, 1))
            put(a, card, "leafcard", M.copy(), sharp=None)
            a.parts["Body"][-1] = (a.parts["Body"][-1][0], "leafcard", (tone, tone, tone * 0.92))
    ncl = max(1, int(length / 0.45))
    for c in range(ncl):
        cx = -length / 2 + length * (c + 0.5) / ncl + rnd.uniform(-0.06, 0.06)
        col = petals[(seed + c) % len(petals)]
        for _ in range(rnd.randint(3, 7)):
            fy = y + rnd.uniform(-0.05, depth * 0.6)
            pb, cc, _s = flower((cx + rnd.uniform(-0.12, 0.12), fy, z + 0.15 + rnd.uniform(0, 0.12)), size=0.08,
                                petals=5, tilt=(rnd.uniform(-45, 0), rnd.uniform(-20, 20), rnd.uniform(0, 70)))
            put(a, pb, col, M.copy(), sharp=None)
            put(a, cc, "flower_center", M.copy(), sharp=None)
    for i in range(int(length / 0.3)):
        x = -length / 2 + 0.12 + i * 0.3 + rnd.uniform(-0.06, 0.06)
        L = rnd.uniform(0.25, 0.55)
        k = 0
        while k * 0.1 < L:
            put(a, ivy_card(Vector((x + 0.03 * math.sin(k * 1.9), y + depth / 2 + 0.03, z - k * 0.1)), 0.16, rnd, cell=(2, 1)), "leafcard", M.copy(), sharp=None)
            k += 1


def _card(p, d, s, rnd, cell):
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
    R = d.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Rotation(rnd.uniform(0, 6.28), 4, "Z")
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p) @ R, verts=bm.verts)
    return bm


# ---------------------------------------------------------------------------------- dressing
def ivy_card(p, s, rnd, cell=(0, 0)):
    """Small leaf-cluster card lying flat against a wall (wall normal +Y in the wall frame)."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    bm.faces.layers.int.new("lockuv")
    vs = [bm.verts.new((x * s, 0.0, z * s)) for x, z in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5))]
    f = bm.faces.new(vs)
    cu, cv = cell
    u0, u1 = cu / 4 + 0.004, (cu + 1) / 4 - 0.004
    v1, v0 = 1 - cv / 2 - 0.008, 1 - (cv + 1) / 2 + 0.008
    for l, (uu, vv) in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
        l[uvl].uv = (uu, vv)
    R = Matrix.Rotation(rnd.uniform(0, 6.28), 4, "Y") @ Matrix.Rotation(math.radians(rnd.uniform(-20, 20)), 4, "X")
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p) @ R, verts=bm.verts)
    return bm


def ivy_climb(a, side, w, d, u, z0, height, spread=0.9, seed=0):
    """Climbing ivy: a wandering vine with heart-ish leaf pairs, hugging the wall."""
    rnd = random.Random(seed)
    for s in range(3):
        x = u + (s - 1) * spread * 0.35
        pts = []
        zz = z0
        while zz < z0 + height * rnd.uniform(0.7, 1.0):
            pts.append(Vector((x + 0.25 * math.sin(zz * 2.1 + s), 0.06, zz)))
            zz += 0.18
        if len(pts) < 2:
            continue
        M = wall_mat(side, w, d, 0, 0, 0)
        put(a, tube(pts, 0.018, sides=4), "wood_dark", M.copy(), sharp=None)
        for k, p in enumerate(pts):
            for sgn in (-1, 1):
                dens = 1.0 - 0.6 * (k / max(1, len(pts) - 1))          # denser at the base, thinning upward
                for _ in range(2):
                    if rnd.random() < dens:
                        lp = p + Vector((sgn * rnd.uniform(0.04, 0.16), 0.05 + rnd.uniform(0, 0.03), rnd.uniform(-0.08, 0.08)))
                        tone = rnd.choice((0.7, 0.85, 1.0))
                        put(a, ivy_card(lp, 0.3 * rnd.uniform(0.8, 1.2), rnd, cell=(2, 1)), "leafcard", M.copy(), sharp=None)
                        a.parts["Body"][-1] = (a.parts["Body"][-1][0], "leafcard", (tone, tone, tone * 0.92))


def plank_bench(a, M):
    for i in range(3):
        put(a, rbox(1.7, 0.15, 0.06, bev=0.02, loc=(0, -0.18 + i * 0.17, 0.5)), "wood_honey", M.copy())
    for i in range(2):
        put(a, rbox(1.7, 0.05, 0.14, bev=0.02, loc=(0, -0.4, 0.76 + i * 0.2), rot=(-12, 0, 0)), "wood_honey", M.copy())
    for x in (-0.7, 0.7):
        put(a, rbox(0.1, 0.5, 0.5, bev=0.03, loc=(x, 0.0, 0.24)), "wood", M.copy())
        put(a, rbox(0.08, 0.08, 0.7, bev=0.02, loc=(x, -0.42, 0.7), rot=(-12, 0, 0)), "wood", M.copy())


def chalkboard(a, M, text_lines=4):
    """A-frame chalkboard menu sign."""
    for sgn in (-1, 1):
        put(a, rbox(0.7, 0.05, 1.0, bev=0.02, loc=(0, sgn * 0.22, 0.5), rot=(sgn * 12, 0, 0)), "wood_dark", M.copy())
        put(a, rbox(0.58, 0.02, 0.8, bev=0.005, loc=(0, sgn * 0.245, 0.52), rot=(sgn * 12, 0, 0)), "black_board", M.copy())
        for k in range(text_lines):
            wl = 0.2 + 0.25 * ((k * 37) % 10) / 10
            put(a, rbox(wl, 0.01, 0.025, loc=(-0.2 + wl / 2, sgn * 0.26, 0.8 - k * 0.15), rot=(sgn * 12, 0, 0)), "paint_white", M.copy())
