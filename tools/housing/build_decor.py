"""Housing interior/porch decor -> assets/custom/housing/decor_*.glb   (Blender 4.2 bpy, headless)
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_decor.py [name ...]

Conventions (as build_kit.py): Godot space, metres, front faces -Z. Wall pieces: origin on the floor at the wall face
(the wall is at z = 0, the piece sticks out toward -Z). Floor pieces: origin at base centre.
Surfaces use the kit materials so Godot binds the texture library: hs_wood (honey beam grain), hs_cloth (tint-ready
cotton/linen, coloured by vertex colour), hs_brass / hs_metal / hs_copper, hs_rope, hs_fire, hs_glass, hs_main (paint).
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hkit import *  # noqa

R = random.Random


def rgb(h):
    c = Col(lin(h) + [0.0])
    return c


# ------------------------------------------------------------------ books + candle wall shelf
def build_shelf_books(seed=3):
    rnd = R(seed)
    p = Piece("decor_shelf_books")
    y = 1.45
    W, D = 1.1, 0.26
    p.add(span_box(-W / 2, W / 2, y - 0.05, y, -D, 0.0, 0.015), C("timber_light"), uv="long", jitter=0.04)
    p.add(span_box(-W / 2 + 0.02, W / 2 - 0.02, y + 0.62, y + 0.66, -D + 0.04, 0.0, 0.012), C("timber_light"), uv="long", jitter=0.04)
    for x in (-W / 2 + 0.12, W / 2 - 0.12):  # curly brackets
        path = [(x, y - 0.05, -0.02), (x, y - 0.18, -0.03), (x, y - 0.26, -0.08), (x, y - 0.22, -0.16), (x, y - 0.12, -0.2), (x, y - 0.06, -0.22)]
        p.add(tube(path, 0.022, 6, True), C("iron"), jitter=0.0)
    cols = ["#8e3f3a", "#3e5f80", "#56744a", "#b48a3e", "#6c4a7a", "#a5603f", "#365a58", "#c9b48a", "#7a3242", "#4a5888"]
    x = -W / 2 + 0.06
    i = 0
    while x < 0.12:
        w = rnd.uniform(0.04, 0.07)
        h = rnd.uniform(0.22, 0.32)
        lean = 0 if i < 7 else -12
        col = rgb(cols[i % len(cols)])
        bk = rbox((w, h, 0.18), (x + w / 2, y + h / 2, -0.12), 0.012, 1, rot=(0, 0, lean))
        p.add(bk, col, mat="hs_cloth", jitter=0.06)
        # gilt bands on the spine (front face) and the page block showing on top
        for fy in (0.78, 0.2):
            p.add(rbox((w * 0.86, 0.012, 0.01), (x + w / 2, y + h * fy, -0.212), 0.003, 1, rot=(0, 0, lean)), C("brass"), mat="hs_brass", jitter=0.0)
        p.add(rbox((w * 0.8, 0.01, 0.15), (x + w / 2, y + h - 0.002, -0.115), 0.003, 1, rot=(0, 0, lean)), rgb("#f6ecd6"), mat="hs_main", jitter=0.02)
        x += w + 0.004
        i += 1
    # a little stack lying flat
    yy = y
    for k in range(3):
        h = 0.045
        p.add(rbox((0.24 - k * 0.02, h, 0.17), (0.3, yy + h / 2, -0.12), 0.01, 1, rot=(0, k * 6 - 4, 0)), rgb(cols[(k * 3 + 1) % len(cols)]), mat="hs_cloth", jitter=0.05)
        yy += h
    # candle in a brass chamberstick on the stack
    cx, cz = 0.3, -0.12
    p.add(cyl((cx, yy, cz), (cx, yy + 0.02, cz), 0.07, 0.065, 14), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(tube([(cx + 0.06, yy + 0.015, cz), (cx + 0.1, yy + 0.04, cz), (cx + 0.09, yy + 0.07, cz), (cx + 0.06, yy + 0.06, cz)], 0.008, 5, True), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(cyl((cx, yy + 0.02, cz), (cx, yy + 0.16, cz), 0.022, 0.021, 10), rgb("#f7efdc"), mat="hs_main", jitter=0.0)
    for k in range(3):  # wax drips
        a = k * 2.1
        p.add(blob((cx + math.cos(a) * 0.022, yy + 0.13 - k * 0.02, cz + math.sin(a) * 0.022), (0.008, 0.018, 0.008), 1), rgb("#f7efdc"), mat="hs_main", jitter=0.0)
    p.child("Flame").add(blob((cx, yy + 0.19, cz), (0.012, 0.028, 0.012), 1), C("glow"), mat="hs_fire", jitter=0.0)
    # glass jar with dried flowers + a small potted plant on the top shelf
    p.add(cyl((-0.33, y + 0.66, -0.12), (-0.33, y + 0.8, -0.12), 0.05, 0.045, 14), C("glass"), mat="hs_glass", jitter=0.0)
    for k in range(5):
        a = k * 1.3
        st = [(-0.33, y + 0.7, -0.12), (-0.33 + math.cos(a) * 0.04, y + 0.86, -0.12 + math.sin(a) * 0.04)]
        p.add(cyl(st[0], st[1], 0.004, segs=4), C("leaf"), jitter=0.0)
        p.add(blob((st[1][0], st[1][1] + 0.01, st[1][2]), (0.02, 0.018, 0.02), 1), C(["flower_lav", "flower_yellow", "flower_pink"][k % 3]), jitter=0.04)
    p.add(cyl((0.25, y + 0.66, -0.12), (0.25, y + 0.76, -0.12), 0.055, 0.045, 12), C("chimney_pot"), mat="hs_main", jitter=0.02)
    for k in range(6):
        a = k * 1.05
        p.add(blob((0.25 + math.cos(a) * 0.04, y + 0.8, -0.12 + math.sin(a) * 0.04), (0.04, 0.025, 0.03), 1, 0.2, k), C(rnd.choice(["leaf", "leaf2"])), jitter=0.05)
    return p


# ------------------------------------------------------------------ herb bundle on a wall peg
def build_herbs(seed=5):
    rnd = R(seed)
    p = Piece("decor_herbs")
    py = 2.35
    p.add(cyl((0, py, 0.0), (0, py, -0.1), 0.02, segs=8), C("timber_light"), jitter=0.0)
    p.add(blob((0, py, -0.11), (0.03, 0.03, 0.02), 1), C("timber_light"), jitter=0.0)
    p.add(tube([(0, py, -0.08), (-0.03, py - 0.08, -0.08), (0, py - 0.14, -0.08), (0.03, py - 0.08, -0.08), (0, py, -0.08)], 0.008, 5, False), C("rope"), mat="hs_rope", jitter=0.0)
    for b, (bx, sh) in enumerate(((-0.07, "herb"), (0.0, "leaf"), (0.07, "leaf2"))):
        top = py - 0.14
        p.add(cyl((bx * 0.5, top, -0.08), (bx * 0.5, top - 0.06, -0.08), 0.02, segs=8), C("rope"), mat="hs_rope", jitter=0.0)
        for k in range(9):
            a = rnd.uniform(0, 6.28)
            spread = rnd.uniform(0.02, 0.08)
            end = (bx + math.cos(a) * spread, top - rnd.uniform(0.35, 0.5), -0.08 + math.sin(a) * spread * 0.6)
            p.add(cyl((bx * 0.5, top - 0.04, -0.08), end, 0.004, segs=4), C("stem"), mat="hs_main", jitter=0.05)
            for j in range(3):
                t = 0.35 + j * 0.25
                q = (bx * 0.5 + (end[0] - bx * 0.5) * t, top - 0.04 + (end[1] - top + 0.04) * t, -0.08 + (end[2] + 0.08) * t)
                p.add(blob(q, (0.018, 0.03, 0.012), 1, 0.2, rnd.randint(0, 999)), C(sh if sh in COL else "leaf"), mat="hs_main", jitter=0.08)
            if b == 1 and k % 3 == 0:
                p.add(blob(end, (0.015, 0.02, 0.015), 1), C("flower_lav"), jitter=0.05)
    return p


# ------------------------------------------------------------------ picture frames
def painting(p, w, h, yc, scene, seed):
    """A little painted scene on the canvas: vertex-coloured bands on a subdivided plane."""
    rnd = R(seed)
    nx, ny = 96, 96
    bm = bmesh.new()
    vs = [[bm.verts.new((-w / 2 + w * i / nx, yc - h / 2 + h * j / ny, -0.035)) for j in range(ny + 1)] for i in range(nx + 1)]
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.normal_update()
        if f.normal.z > 0:
            f.normal_flip()

    def ss(e0, e1, x):
        t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
        return t * t * (3 - 2 * t)

    def mixc(a, b2, t):
        return [a[k] + (b2[k] - a[k]) * t for k in range(3)]

    def wob(u, v, f=9.0):   # brushy wobble so no edge is a straight line
        return 0.012 * math.sin(u * f * 2.3 + v * f) + 0.008 * math.sin(v * f * 3.1 - u * f * 1.7)

    def colour(u, v):
        w = wob(u, v)
        if scene == "hills":
            c = mixc(lin("#f3dcb6"), lin("#a9cfe6"), ss(0.42, 0.95, v + w))             # warm horizon into soft blue
            c = mixc(c, lin("#fdf3cf"), 0.85 * (1 - ss(0.0, 0.11, math.hypot(u - 0.74, (v - 0.78) * 0.8))))  # hazy sun
            for cu, cv, r in ((0.3, 0.84, 0.1), (0.42, 0.8, 0.07)):                         # cloud puffs
                c = mixc(c, lin("#fbf6ee"), 0.7 * (1 - ss(r * 0.4, r, math.hypot(u - cu, (v - cv) * 1.8))))
            far = 0.5 + 0.07 * math.sin(u * 4.2 + 0.4) + w
            c = mixc(c, lin("#a9c7a4"), 1 - ss(far - 0.02, far + 0.02, v))                  # far hills, misty
            mid = 0.38 + 0.09 * math.sin(u * 5.6 + 2.2) + w
            c = mixc(c, lin("#86b274"), 1 - ss(mid - 0.02, mid + 0.02, v))
            near = 0.2 + 0.07 * math.sin(u * 3.1 + 4.0) + w
            c = mixc(c, lin("#6a9c5c"), 1 - ss(near - 0.02, near + 0.02, v))
            c = mixc(c, lin("#e6cf9a"), 0.8 * (1 - ss(0.012, 0.03, abs(u - (0.55 + 0.25 * (0.4 - v) + 0.05 * math.sin(v * 14))))) * (1 - ss(0.3, 0.4, v)))  # lane
            c = mixc(c, lin("#4f8551"), 1 - ss(0.05, 0.085, math.hypot((u - 0.22) * 1.0, (v - 0.56) * 0.75)))   # round tree
            c = mixc(c, lin("#7a5a40"), (1 - ss(0.008, 0.016, abs(u - 0.22))) * (1 - ss(0.47, 0.5, v)) * ss(0.38, 0.41, v))
            c = mixc(c, lin("#f4e6d0"), (1 - ss(0.03, 0.05, max(abs(u - 0.66), abs(v - 0.43) * 1.3))))          # tiny cottage
            c = mixc(c, lin("#c9736a"), (1 - ss(0.0, 0.02, abs(u - 0.66) + (v - 0.47) * 1.2 - 0.045)) * ss(0.455, 0.47, v))
            return c
        # flower still life: soft backdrop, round jug, loose blooms
        c = mixc(lin("#efe3cc"), lin("#dcc9b4"), ss(0.2, 0.9, v + w))
        c = mixc(c, lin("#c9b08c"), 1 - ss(0.16, 0.2, v + w))                               # table
        for (fu, fv, fc, r) in ((0.36, 0.62, "#e58aa0", 0.1), (0.56, 0.72, "#f0cc6a", 0.09), (0.66, 0.56, "#b99ce0", 0.095),
                                (0.47, 0.52, "#fbf1e4", 0.085), (0.28, 0.48, "#f0a48a", 0.07), (0.6, 0.86, "#e58aa0", 0.06)):
            st = 1 - ss(0.006, 0.02, abs(u - (0.5 + (fu - 0.5) * (v - 0.3) / max(0.05, fv - 0.3)))) if 0.3 < v < fv else 0.0
            c = mixc(c, lin("#6f9a5e"), st)
            d = math.hypot(u - fu, (v - fv) * 0.78) + w * 0.6
            pet = r * (0.82 + 0.18 * math.sin(math.atan2(v - fv, u - fu) * 6))
            c = mixc(c, lin(fc), 1 - ss(pet * 0.75, pet, d))
            c = mixc(c, lin("#e2a53c"), 1 - ss(r * 0.18, r * 0.3, d))
        for (lu, lv) in ((0.22, 0.36), (0.76, 0.4), (0.7, 0.3)):
            c = mixc(c, lin("#6f9a5e"), 1 - ss(0.05, 0.08, math.hypot((u - lu) * 0.8, (v - lv) * 1.6)))
        jug = math.hypot((u - 0.5) / 0.17, (v - 0.19) / 0.14)
        c = mixc(c, mixc(lin("#5f88ac"), lin("#8fb2cf"), ss(0.3, 0.7, u)), 1 - ss(0.9, 1.05, jug + w * 2))
        c = mixc(c, lin("#5f88ac"), (1 - ss(0.07, 0.085, abs(u - 0.5))) * ss(0.26, 0.28, v) * (1 - ss(0.32, 0.34, v)))
        return c
    n0 = len(p.bm.faces)
    p.add(bm, [1, 1, 1, 0], mat="hs_main", jitter=0.0, vary=None)
    cl = p.cl
    p.bm.faces.ensure_lookup_table()
    for fi in range(n0, len(p.bm.faces)):
        f = p.bm.faces[fi]
        for lp in f.loops:
            u = (lp.vert.co.x + w / 2) / w
            v = (lp.vert.co.y - (yc - h / 2)) / h
            c = colour(u, v)
            lp[cl] = (c[0], c[1], c[2], 1.0)


def build_frame(kind="a", seed=7):
    p = Piece("decor_frame_" + kind)
    if kind == "a":
        w, h, yc, scene = 0.62, 0.46, 1.85, "hills"
    else:
        w, h, yc, scene = 0.38, 0.5, 1.75, "flowers"
    p.bm.faces.ensure_lookup_table()
    painting(p, w, h, yc, scene, seed)
    t = 0.06
    outer = [(-w / 2 - t, yc - h / 2 - t), (-w / 2 - t, yc + h / 2 + t), (w / 2 + t, yc + h / 2 + t), (w / 2 + t, yc - h / 2 - t)]
    inner = [(-w / 2, yc - h / 2), (-w / 2, yc + h / 2), (w / 2, yc + h / 2), (w / 2, yc - h / 2)]
    fr = panel_hole(outer, inner, -0.06, -0.01, True, 1, 0.0, 32)
    bevel(fr, 0.01, 1)
    p.add(fr, C("timber_light") if kind == "a" else C("brass"), mat="hs_wood" if kind == "a" else "hs_brass", jitter=0.03)
    p.add(span_box(-w / 2, w / 2, yc - h / 2, yc + h / 2, -0.03, -0.005, 0.0), C("timber_dark"), jitter=0.0)
    # hanging string + nail
    p.add(tube([(-w / 3, yc + h / 2 + t, -0.02), (0, yc + h / 2 + t + 0.14, -0.015), (w / 3, yc + h / 2 + t, -0.02)], 0.004, 4, False), C("rope"), mat="hs_rope", jitter=0.0)
    p.add(blob((0, yc + h / 2 + t + 0.14, -0.012), (0.012, 0.012, 0.012), 1), C("iron"), jitter=0.0)
    return p


# ------------------------------------------------------------------ patterned oval rug
def build_rug(seed=11):
    p = Piece("decor_rug")
    rx, rz = 1.25, 0.9
    rings, segs = 40, 96
    bm = bmesh.new()
    centre = bm.verts.new((0, 0.025, 0))
    ring_vs = []
    for r in range(1, rings + 1):
        t = r / rings
        row = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            y = 0.025 if r < rings else 0.012
            row.append(bm.verts.new((math.cos(a) * rx * t, y, math.sin(a) * rz * t)))
        ring_vs.append(row)
    for k in range(segs):
        bm.faces.new((centre, ring_vs[0][(k + 1) % segs], ring_vs[0][k]))
    for r in range(rings - 1):
        for k in range(segs):
            bm.faces.new((ring_vs[r][k], ring_vs[r][(k + 1) % segs], ring_vs[r + 1][(k + 1) % segs], ring_vs[r + 1][k]))
    last = ring_vs[-1]
    bc = bm.verts.new((0, 0.002, 0))
    low = [bm.verts.new((v.co.x, 0.002, v.co.z)) for v in last]
    for k in range(segs):
        bm.faces.new((last[k], last[(k + 1) % segs], low[(k + 1) % segs], low[k]))
        bm.faces.new((bc, low[k], low[(k + 1) % segs]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    p.add(bm, [1, 1, 1, 0], mat="hs_cloth", jitter=0.0, uv="box", uv_scale=2.0)

    def ss(e0, e1, x):
        t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
        return t * t * (3 - 2 * t)

    def mixc(a, b2, t):
        return [a[k] + (b2[k] - a[k]) * t for k in range(3)]
    cream, rose, teal, ochre, plum = lin("#efe2c8"), lin("#c98a80"), lin("#7fa9a4"), lin("#dcb878"), lin("#96626a")
    for f in p.bm.faces:
        for lp in f.loops:
            x, z = lp.vert.co.x / rx, lp.vert.co.z / rz
            rr = math.sqrt(x * x + z * z)
            a = math.atan2(z, x)
            c = cream
            petal = 0.2 + 0.07 * math.cos(a * 8)                      # eight-petal flower in the middle
            c = mixc(c, rose, 1 - ss(petal - 0.015, petal + 0.015, rr))
            c = mixc(c, ochre, 1 - ss(0.05, 0.07, rr))
            c = mixc(c, teal, ss(0.36, 0.385, rr) * (1 - ss(0.44, 0.465, rr)))          # thin teal band
            sc = 0.62 + 0.035 * math.cos(a * 16)                      # scalloped ochre band
            c = mixc(c, ochre, ss(sc - 0.07, sc - 0.05, rr) * (1 - ss(sc + 0.03, sc + 0.05, rr)))
            for k in range(16):                                         # soft rose dots between the bands
                da = (a - (k + 0.5) * math.pi / 8 + math.pi) % (2 * math.pi) - math.pi
                c = mixc(c, rose, 1 - ss(0.022, 0.034, math.hypot(da * 0.52, rr - 0.52)))
            c = mixc(c, teal, ss(0.76, 0.785, rr) * (1 - ss(0.86, 0.885, rr)))
            c = mixc(c, plum, ss(0.92, 0.945, rr))
            lp[p.cl] = (c[0], c[1], c[2], 1.0)
    for k in range(120):                                               # fringe all the way round
        a = 2 * math.pi * k / 120
        x, z = math.cos(a) * rx, math.sin(a) * rz
        n = Vector((math.cos(a) / rx, 0, math.sin(a) / rz)).normalized()
        L = 0.07 + 0.012 * math.sin(k * 7.3)
        p.add(cyl((x - n.x * 0.01, 0.008, z - n.z * 0.01), (x + n.x * L, 0.005, z + n.z * L), 0.007, 0.004, segs=4), rgb("#efe2c8"), mat="hs_cloth", jitter=0.05)
    return p


# ------------------------------------------------------------------ porch hydrangea
def build_hydrangea(seed=13, tone="blue"):
    """Porch hydrangea (AD: no clay blobs): a mound of broad, pointed, curved leaves (folded along the midrib, darker inside,
    lighter tips) under 7 domed mopheads of small four-petal florets. ~7k tris (was 30k)."""
    rnd = R(seed)
    p = Piece("decor_hydrangea_" + tone)
    pal = {"blue": ["#8fb3f0", "#a99ef0", "#b9d0f8", "#7d9be0"], "pink": ["#f4a7c3", "#e889b0", "#f8c4d6", "#d98ad0"]}[tone]
    # soil/stem base so nothing hovers
    p.add(blob((0, 0.05, 0), (0.42, 0.08, 0.42), 1, 0.1, 3), lin("#5b4632") + [0.0], mat="hs_main", jitter=0.03)
    for i in range(46):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(0.05, 0.42)
        base = Vector((math.cos(a) * r * 0.5, 0.08 + rnd.uniform(0.0, 0.32) * (1 - r), math.sin(a) * r * 0.5))
        d = Vector((math.cos(a), rnd.uniform(0.25, 0.7), math.sin(a))).normalized()
        L = rnd.uniform(0.2, 0.3)
        side = d.cross(Vector((0, 1, 0)))
        if side.length < 1e-3:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(d).normalized()
        bm = bmesh.new()
        rows = []
        for k in range(5):
            t = k / 4
            wv = math.sin(math.pi * min(1.0, t * 1.05)) ** 0.8 * L * 0.32
            c = base + d * (L * t) + up * (-0.06 * t * t)            # droops toward the tip
            fold = up * (wv * 0.25)
            rows.append((bm.verts.new(c - side * wv + fold), bm.verts.new(c), bm.verts.new(c + side * wv + fold)))
        for k in range(4):
            r0, r1 = rows[k], rows[k + 1]
            bm.faces.new((r0[0], r1[0], r1[1], r0[1])); bm.faces.new((r0[1], r1[1], r1[2], r0[2]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.008)
        n0 = len(p.bm.faces)
        p.add(bm, C("leaf_dark"), mat="hs_main", jitter=0.05, sharp=89.0)
        tip = lin("#7fb556")
        dk = lin(COL["leaf_dark"])
        recolour_new(p, n0, lambda co, base=base, L=L: [dk[i] + (tip[i] - dk[i]) * min(1.0, (co - base).length / L) for i in range(3)])
    for i in range(7):
        a = 2 * math.pi * i / 7 + rnd.uniform(-0.3, 0.3)
        r = rnd.uniform(0.12, 0.34) if i else 0.0
        cy = rnd.uniform(0.5, 0.62)
        cx, cz = math.cos(a) * r, math.sin(a) * r
        base = rnd.choice(pal)
        p.add(blob((cx, cy, cz), (0.12, 0.08, 0.12), 2), lin(base) + [0.0], mat="hs_main", jitter=0.05)   # solid core under the florets
        for k in range(16):
            u = rnd.uniform(0, 6.28)
            v = rnd.uniform(0.1, 1.0)
            rr = 0.13
            q = (cx + math.cos(u) * math.sqrt(1 - v * v) * rr, cy + v * rr * 0.7, cz + math.sin(u) * math.sqrt(1 - v * v) * rr)
            col = rgb(base if rnd.random() < 0.7 else rnd.choice(pal))
            for pk in range(4):                                   # four-petal floret
                pa = u + pk * math.pi / 2
                p.add(blob((q[0] + math.cos(pa) * 0.018, q[1] + 0.01, q[2] + math.sin(pa) * 0.018), (0.02, 0.008, 0.02), 1), col, jitter=0.06)
    return p


# ================================================================== starter furniture set (textured, chunky, storybook)
def recolour_new(p, n0, fn):
    """Set vertex colours of faces added after face index n0: fn(co) -> linear rgb."""
    p.bm.faces.ensure_lookup_table()
    for fi in range(n0, len(p.bm.faces)):
        for lp in p.bm.faces[fi].loops:
            c = fn(lp.vert.co)
            lp[p.cl] = (c[0], c[1], c[2], 1.0)


def turned_leg(p, x, z, y0, y1, r=0.045, col=None):
    """Lathe-turned leg: a profile of rings (bulb + collars)."""
    col = col or C("timber_light")
    prof = [(0.0, 0.8), (0.08, 1.0), (0.14, 1.25), (0.22, 0.85), (0.5, 0.8), (0.72, 1.05), (0.82, 0.8), (0.9, 1.15), (1.0, 1.0)]
    path = [(x, y0 + (y1 - y0) * t, z) for t, _ in prof]
    radii = [r * k for _, k in prof]
    p.add(tube(path, radii, 10, True, up=(1, 0, 0)), col, mat="hs_pine", jitter=0.04)


def build_bed(seed=21):
    """Single bed for the hv/bed_* clips: 1.15 wide, 2.5 long (2.3 m mattress for the 1.86 m player), mattress top 0.55, headboard at -Z."""
    rnd = R(seed)
    p = Piece("furn_bed")
    W, L = 1.15, 2.5
    hz, fz = -L / 2, L / 2
    for x in (-W / 2 + 0.06, W / 2 - 0.06):          # corner posts with ball finials
        for z, top in ((hz + 0.06, 1.15), (fz - 0.06, 0.78)):
            p.add(rbox((0.11, top, 0.11), (x, top / 2, z), 0.03, 2), C("timber_light"), mat="hs_pine", uv="long", jitter=0.04)
            p.add(blob((x, top + 0.05, z), (0.07, 0.07, 0.07), 2), C("timber_light"), mat="hs_pine", jitter=0.03)
    # arched headboard + lower footboard panels
    for z, y0, y1, arch in ((hz + 0.05, 0.35, 1.0, 0.14), (fz - 0.05, 0.35, 0.68, 0.06)):
        pts = [(-W / 2 + 0.1, y0)] + [(-W / 2 + 0.1 + (W - 0.2) * i / 12, y1 + arch * math.sin(math.pi * i / 12)) for i in range(13)] + [(W / 2 - 0.1, y0)]
        pts.reverse()
        bm = prism(pts, z - 0.03, z + 0.03)
        bevel(bm, 0.015, 1)
        p.add(bm, C("timber_light"), mat="hs_pine", jitter=0.04)
        # heart cut-out look on the headboard: a painted heart
        if arch > 0.1:
            for dx in (-0.045, 0.045):
                p.add(blob((dx, 0.84, z - 0.035), (0.06, 0.06, 0.012), 2), rgb("#cf8f84"), mat="hs_paint", jitter=0.0)
            p.add(cyl((0, 0.8, z - 0.035), (0, 0.72, z - 0.035), 0.075, 0.005, 4), rgb("#cf8f84"), mat="hs_paint", jitter=0.0)
    for x in (-W / 2 + 0.06, W / 2 - 0.06):          # side rails
        p.add(beam((x, 0.36, hz + 0.1), (x, 0.36, fz - 0.1), 0.07, 0.24, 0.025), C("timber_light"), mat="hs_pine", jitter=0.04)
    # mattress
    # deep mattress: top 0.65 m, where the hv/bed_* clips lay the body (hips at 0.8)
    p.add(rbox((W - 0.16, 0.3, L - 0.2), (0, 0.5, 0), 0.08, 3), rgb("#f4ead6"), mat="hs_cloth", jitter=0.0)
    # patchwork quilt over the lower two thirds: one flat-coloured, slightly puffed square per patch, draped down the sides
    n0 = len(p.bm.faces)
    ps = 0.18                                   # patch size
    nxp, nzp = 8, int(L * 0.62 / ps)
    x0q, z0q = -nxp * ps / 2, fz - 0.04 - nzp * ps
    q = bmesh.new()
    def qv(i, j):                               # half-patch grid; odd,odd = patch centre (raised)
        x, z = x0q + i * ps / 2, z0q + j * ps / 2
        y = 0.655 + (0.016 if (i % 2 and j % 2) else 0.0)
        over = abs(x) - (W / 2 - 0.06)
        if over > 0:
            y -= min(0.3, over * 2.4); x = math.copysign(W / 2 - 0.06 + over * 0.35, x)
        return q.verts.new((x, y, z))
    grid = [[qv(i, j) for j in range(nzp * 2 + 1)] for i in range(nxp * 2 + 1)]
    for i in range(nxp * 2):
        for j in range(nzp * 2):
            q.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    bmesh.ops.recalc_face_normals(q, faces=q.faces[:])
    bmesh.ops.solidify(q, geom=q.faces[:], thickness=0.045)      # a padded quilt with a real edge, not a sheet
    p.add(q, [1, 1, 1, 0], mat="hs_cloth", jitter=0.0, sharp=180.0)
    patch = [lin("#dc7f6e"), lin("#f6ead0"), lin("#7fbcb8"), lin("#f0c670"), lin("#aecd94"), lin("#fbf3e2"), lin("#eab0a8")]   # soft pastels: the house shader deepens fabric tints
    p.bm.faces.ensure_lookup_table()
    for fi in range(n0, len(p.bm.faces)):
        f = p.bm.faces[fi]
        c0 = f.calc_center_median()
        pi, pj = int((c0.x - x0q) / ps), int((c0.z - z0q) / ps)
        c = patch[(pi * 3 + pj * 5 + (pi * pj) % 2) % len(patch)]
        for lp in f.loops:
            lp[p.cl] = (c[0], c[1], c[2], 1.0)
    p.add(tube([(-W / 2 + 0.03, 0.7, z0q), (W / 2 - 0.03, 0.7, z0q)], 0.055, 10, True, flat=0.7), rgb("#f2e3c2"), mat="hs_cloth", jitter=0.0)
    # puffy pillow
    pil = rbox((0.78, 0.2, 0.44), (0, 0.72, hz + 0.36), 0.095, 4)      # plump pillow: pinched corners, soft belly
    for v in pil.verts:
        dx, dz = v.co.x / 0.39, (v.co.z - (hz + 0.36)) / 0.22
        v.co.y = 0.72 + (v.co.y - 0.72) * (1.0 - 0.55 * min(1.0, max(abs(dx), abs(dz)) ** 2.5)) * 1.15
    p.add(pil, rgb("#fbf6ec"), mat="hs_cloth", jitter=0.0, sharp=80.0)
    return p


def build_table(seed=23):
    p = Piece("furn_table")
    w, d, h = 0.9, 0.9, 0.76
    top = rbox((w, 0.06, d), (0, h - 0.03, 0), 0.025, 2)
    p.add(top, C("timber_light"), mat="hs_pine", uv="long", jitter=0.03)
    p.add(rbox((w - 0.12, 0.08, d - 0.12), (0, h - 0.1, 0), 0.02, 1), C("timber"), mat="hs_pine", jitter=0.03)
    for x in (-w / 2 + 0.09, w / 2 - 0.09):
        for z in (-d / 2 + 0.09, d / 2 - 0.09):
            turned_leg(p, x, z, 0.0, h - 0.06)
    # lace-ish runner + teapot and a cup
    p.add(rbox((0.3, 0.008, d - 0.05), (0, h + 0.004, 0), 0.003, 1), rgb("#f6efe0"), mat="hs_cloth", jitter=0.0)
    p.add(blob((0.05, h + 0.09, -0.12), (0.1, 0.085, 0.1), 2), rgb("#5b84a8"), mat="hs_main", jitter=0.0)
    p.add(blob((0.05, h + 0.18, -0.12), (0.035, 0.03, 0.035), 1), rgb("#5b84a8"), mat="hs_main", jitter=0.0)
    p.add(tube([(0.14, h + 0.08, -0.12), (0.2, h + 0.13, -0.12), (0.23, h + 0.16, -0.12)], 0.016, 6, True), rgb("#5b84a8"), mat="hs_main", jitter=0.0)
    p.add(cyl((-0.15, h, 0.15), (-0.15, h + 0.07, 0.15), 0.04, 0.045, 12), rgb("#f6efe0"), mat="hs_main", jitter=0.0)
    return p


def build_chair(seed=25):
    """Chair (built facing -Z, exported turned to face +Z like the KayKit chair). Seat 0.5 m (hv/sit_bench_* clips)."""
    p = Piece("furn_chair")
    sw, sd, sy = 0.48, 0.46, 0.46
    p.add(rbox((sw, 0.05, sd), (0, sy, 0), 0.02, 2), C("timber_light"), mat="hs_pine", uv="long", jitter=0.03)
    for x in (-sw / 2 + 0.05, sw / 2 - 0.05):
        for z in (-sd / 2 + 0.05, sd / 2 - 0.05):
            turned_leg(p, x, z, 0.0, sy - 0.02, 0.03)
        p.add(rbox((0.05, 0.6, 0.05), (x, sy + 0.3, sd / 2 - 0.04), 0.015, 2, rot=(-6, 0, 0)), C("timber_light"), mat="hs_pine", uv="long", jitter=0.03)
    # curved back rail with a round cut-out look
    pts = [(-sw / 2 + 0.03, sy + 0.42)] + [(-sw / 2 + 0.03 + (sw - 0.06) * i / 10, sy + 0.58 + 0.06 * math.sin(math.pi * i / 10)) for i in range(11)] + [(sw / 2 - 0.03, sy + 0.42)]
    pts.reverse()
    bm = prism(pts, sd / 2 - 0.065, sd / 2 - 0.02)
    bevel(bm, 0.012, 1)
    p.add(bm, C("timber_light"), mat="hs_pine", jitter=0.03)
    p.add(cyl((0, sy + 0.52, sd / 2 - 0.07), (0, sy + 0.52, sd / 2 - 0.015), 0.045, segs=16), C("timber"), mat="hs_pine", jitter=0.0)
    # tied seat cushion
    p.add(blob((0, sy + 0.05, 0.0), (sw / 2 - 0.02, 0.04, sd / 2 - 0.03), 3, 0.02, 2), rgb("#cf8f84"), mat="hs_cloth", jitter=0.0)
    return p


def build_lamp(seed=27):
    """Floor lamp: weighted brass base, stem, socket + harp holding a closed fabric drum shade (lined, with a top cap so nothing
    reads open from above), bulb seated in its socket inside the shade, finial on top, pull chain, scalloped trim (owner P53)."""
    p = Piece("furn_lamp")
    p.add(cyl((0, 0.0, 0), (0, 0.05, 0), 0.2, 0.17, 24), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(blob((0, 0.07, 0), (0.1, 0.04, 0.1), 2), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(cyl((0, 0.05, 0), (0, 1.42, 0), 0.022, segs=12), C("brass"), mat="hs_brass", jitter=0.0)
    for y in (0.5, 1.0):
        p.add(blob((0, y, 0), (0.04, 0.03, 0.04), 2), C("brass"), mat="hs_brass", jitter=0.0)
    # socket + bulb (bulb sits in the socket, fully under the shade)
    p.add(cyl((0, 1.42, 0), (0, 1.5, 0), 0.032, 0.03, 14), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(cyl((0, 1.5, 0), (0, 1.52, 0), 0.026, 0.024, 14), C("iron"), jitter=0.0)
    p.child("Bulb").add(blob((0, 1.585, 0), (0.05, 0.07, 0.05), 3), C("glow"), mat="hs_fire", jitter=0.0)
    # harp: two brass wires from below the socket up to the finial over the shade top
    for sx in (-1, 1):
        p.add(tube([(sx * 0.03, 1.43, 0), (sx * 0.12, 1.55, 0), (sx * 0.08, 1.7, 0), (0, 1.75, 0)], 0.006, 6, True), C("brass"), mat="hs_brass", jitter=0.0)
    # closed drum shade: outer cloth wall, inner lining (warm, lit), top cap disc with a vent ring, bottom rim
    p.add(cyl((0, 1.38, 0), (0, 1.72, 0), 0.3, 0.17, 28, cap=False), rgb("#f1dcb4"), mat="hs_cloth", jitter=0.0)
    p.add(cyl((0, 1.385, 0), (0, 1.715, 0), 0.29, 0.162, 28, cap=False), rgb("#fff0cf"), mat="hs_glass", jitter=0.0)
    p.add(cyl((0, 1.716, 0), (0, 1.728, 0), 0.172, 0.168, 28), rgb("#f1dcb4"), mat="hs_cloth", jitter=0.0)
    p.add(tube([(math.cos(a) * 0.17, 1.725, math.sin(a) * 0.17) for a in [2 * math.pi * k / 24 for k in range(25)]], 0.008, 6, False), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(tube([(math.cos(a) * 0.3, 1.38, math.sin(a) * 0.3) for a in [2 * math.pi * k / 28 for k in range(29)]], 0.009, 6, False), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(cyl((0, 1.728, 0), (0, 1.75, 0), 0.03, 0.025, 12), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(blob((0, 1.775, 0), (0.025, 0.03, 0.025), 2), C("brass"), mat="hs_brass", jitter=0.0)      # finial
    # pull chain with a little bead
    p.add(cyl((0.05, 1.47, 0.0), (0.06, 1.3, 0.0), 0.003, segs=4), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(blob((0.06, 1.29, 0.0), (0.012, 0.016, 0.012), 1), C("brass"), mat="hs_brass", jitter=0.0)
    for k in range(24):   # scalloped trim
        a = 2 * math.pi * k / 24
        p.add(blob((math.cos(a) * 0.3, 1.36, math.sin(a) * 0.3), (0.035, 0.03, 0.035), 1), rgb("#cf8f84"), mat="hs_cloth", jitter=0.0)
    return p


def build_dresser(seed=29):
    """Painted 3-drawer dresser (paint = room roof tint), honey wood top, brass knobs, little mirror."""
    p = Piece("furn_dresser")
    w, d, h = 1.0, 0.45, 0.92
    p.add(rbox((w, h - 0.1, d), (0, (h - 0.1) / 2 + 0.08, 0), 0.03, 2), [0.85, 0.85, 0.85, 0], mat="hs_paint", jitter=0.0)
    p.add(rbox((w + 0.06, 0.05, d + 0.05), (0, h, -0.01), 0.02, 2), C("timber_light"), mat="hs_pine", uv="long", jitter=0.03)
    for x in (-w / 2 + 0.07, w / 2 - 0.07):
        for z in (-d / 2 + 0.07, d / 2 - 0.07):
            p.add(blob((x, 0.05, z), (0.05, 0.06, 0.05), 2), C("timber_light"), mat="hs_pine", jitter=0.03)
    for i, y in enumerate((0.27, 0.51, 0.75)):
        p.add(rbox((w - 0.1, 0.2, 0.03), (0, y, -d / 2 - 0.005), 0.02, 2), [1, 1, 1, 0], mat="hs_paint", jitter=0.0)
        for x in ((-0.22, 0.22) if i else (0.0,)):
            p.add(blob((x, y, -d / 2 - 0.035), (0.03, 0.03, 0.025), 2), C("brass"), mat="hs_brass", jitter=0.0)
    # standing oval mirror on top
    my = h + 0.42
    ring = [(math.cos(2 * math.pi * k / 28) * 0.24, my + math.sin(2 * math.pi * k / 28) * 0.32) for k in range(28)]
    inner = [(math.cos(2 * math.pi * k / 28) * 0.2, my + math.sin(2 * math.pi * k / 28) * 0.28) for k in range(28)]
    p.add(panel_hole(ring, inner, d / 2 - 0.1, d / 2 - 0.06, True, 1, 0.0, 28), C("timber_light"), mat="hs_pine", jitter=0.0)
    disc = cyl((0, my, d / 2 - 0.085), (0, my, d / 2 - 0.075), 0.2, segs=28)
    for v in disc.verts:
        v.co.y = my + (v.co.y - my) * 1.4
    p.add(disc, rgb("#cfe3ea"), mat="hs_glass", jitter=0.0)
    for x in (-0.22, 0.22):
        p.add(cyl((x, h + 0.02, d / 2 - 0.08), (x, my, d / 2 - 0.08), 0.018, segs=8), C("timber_light"), mat="hs_pine", jitter=0.0)
    p.add(blob((-0.35, h + 0.08, 0.0), (0.07, 0.06, 0.07), 2), rgb("#8fae74"), mat="hs_main", jitter=0.0)   # little plant
    # dressing: trinket box with a brass clasp, a perfume bottle, a folded cloth
    p.add(rbox((0.2, 0.09, 0.13), (0.3, h + 0.07, -0.08), 0.02, 2, rot=(0, 12, 0)), rgb("#d9a9a4"), mat="hs_main", jitter=0.0)
    p.add(rbox((0.21, 0.03, 0.14), (0.3, h + 0.125, -0.08), 0.012, 2, rot=(0, 12, 0)), rgb("#c58f8c"), mat="hs_main", jitter=0.0)
    p.add(blob((0.3, h + 0.085, -0.15), (0.015, 0.02, 0.01), 1), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(cyl((0.08, h + 0.025, -0.12), (0.08, h + 0.12, -0.12), 0.035, 0.028, 12), rgb("#a9cfd6"), mat="hs_main", jitter=0.0)
    p.add(blob((0.08, h + 0.145, -0.12), (0.018, 0.022, 0.018), 2), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(rbox((0.2, 0.035, 0.15), (-0.12, h + 0.04, -0.1), 0.014, 2, rot=(0, -8, 0)), rgb("#f1e6d2"), mat="hs_cloth", jitter=0.0)
    p.add(rbox((0.19, 0.03, 0.14), (-0.12, h + 0.072, -0.1), 0.014, 2, rot=(0, -3, 0)), rgb("#a9c4b4"), mat="hs_cloth", jitter=0.0)
    p.add(cyl((-0.35, h + 0.02, 0.0), (-0.35, h + 0.08, 0.0), 0.06, 0.05, 10), C("chimney_pot"), mat="hs_main", jitter=0.0)
    return p


def build_armchair(seed=31):
    p = Piece("furn_armchair")
    col = rgb("#79b4b0")
    p.add(rbox((0.95, 0.32, 0.85), (0, 0.3, 0), 0.12, 3), col, mat="hs_cloth", jitter=0.0, uv_scale=3.5)   # fine weave (AD r23: big weave moires)                # base
    p.add(rbox((0.75, 0.12, 0.68), (0, 0.5, -0.03), 0.06, 3), rgb("#9acbc4"), mat="hs_cloth", jitter=0.0, uv_scale=3.5)   # fine weave (AD r23: big weave moires)    # seat cushion
    p.add(rbox((0.92, 0.62, 0.22), (0, 0.78, 0.33), 0.12, 3, rot=(-8, 0, 0)), col, mat="hs_cloth", jitter=0.0, uv_scale=3.5)   # fine weave (AD r23: big weave moires)  # back
    for x in (-0.44, 0.44):
        p.add(tube([(x, 0.62, -0.38), (x, 0.66, 0.0), (x, 0.66, 0.32)], 0.12, 12, True), col, mat="hs_cloth", jitter=0.0, uv_scale=3.5)   # fine weave (AD r23: big weave moires)
    for x in (-0.38, 0.38):
        for z in (-0.32, 0.32):
            p.add(cyl((x, 0.0, z), (x, 0.14, z), 0.04, 0.05, 10), C("timber_light"), mat="hs_pine", jitter=0.0)
    p.add(blob((0.15, 0.72, 0.12), (0.2, 0.16, 0.08), 3, 0.05, 3), rgb("#f2cc7a"), mat="hs_cloth", jitter=0.0, uv_scale=3.5)   # fine weave (AD r23: big weave moires)   # cushion
    return p


# ================================================================== clutter round two
def build_curtains(seed=41):
    """Wall piece for a window segment: brass rod, valance and two tied-back panels (linen, dusty-rose hem band)."""
    p = Piece("decor_curtains")
    W, yt, yb, zf = 0.7, 2.86, 1.2, -0.11
    p.add(cyl((-W - 0.06, yt, zf), (W + 0.06, yt, zf), 0.016, segs=8), C("brass"), mat="hs_brass", jitter=0.0)
    for sx in (-1, 1):
        p.add(blob((sx * (W + 0.08), yt, zf), (0.035, 0.035, 0.035), 2), C("brass"), mat="hs_brass", jitter=0.0)
        p.add(cyl((sx * (W - 0.02), yt, 0.0), (sx * (W - 0.02), yt, zf), 0.01, segs=6), C("brass"), mat="hs_brass", jitter=0.0)
        nu, nv = 12, 22
        tie = 1.72
        for layer in (0, 1):
            bm = bmesh.new()
            g = []
            for i in range(nu + 1):
                col = []
                for j in range(nv + 1):
                    u, y = i / nu, yt - (yt - yb) * j / nv
                    d = abs(y - tie)
                    wdt = 0.3 - 0.17 * math.exp(-(d / 0.3) ** 2) + (0.03 if y < tie else 0.0)      # gathered at the tie-back
                    x = sx * (W - wdt * u)
                    z = zf - 0.012 + 0.03 * math.sin(u * math.pi * 4.0) * (0.5 + 0.5 * min(1.0, d / 0.4)) - 0.012 * layer
                    col.append(bm.verts.new((x, y, z)))
                g.append(col)
            for i in range(nu):
                for j in range(nv):
                    q = (g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j])
                    bm.faces.new(q if (layer == 0) == (sx > 0) else tuple(reversed(q)))
            n0 = len(p.bm.faces)
            p.add(bm, [1, 1, 1, 0], mat="hs_cloth", jitter=0.0, sharp=80.0, uv_scale=2.5)
            cream, hem = lin("#f3e9d6"), lin("#d7a39c")
            recolour_new(p, n0, lambda co: hem if (yb + 0.1 < co.y < yb + 0.2 or yb + 0.24 < co.y < yb + 0.27) else cream)
        p.add(tube([(sx * (W + 0.0), tie + 0.02, zf + 0.02), (sx * (W - 0.07), tie - 0.02, zf - 0.06), (sx * (W - 0.14), tie + 0.02, zf + 0.02)], 0.012, 6, True),
              C("rope"), mat="hs_rope", jitter=0.0)
    # scalloped valance
    for k in range(7):
        x = -W + (k + 0.5) * 2 * W / 7
        p.add(rbox((2 * W / 7 + 0.01, 0.2, 0.035), (x, yt - 0.07, zf - 0.03), 0.015, 2), rgb("#f3e9d6"), mat="hs_cloth", jitter=0.02, uv_scale=2.5)
        p.add(blob((x, yt - 0.18, zf - 0.03), (W / 7, 0.06, 0.02), 2), rgb("#d7a39c"), mat="hs_cloth", jitter=0.0, uv_scale=2.5)
    return p


def build_plant(seed=43):
    """Floor plant: terracotta pot with a saucer and long arching blade leaves (flat tapered blades, not blobs)."""
    rnd = R(seed)
    p = Piece("decor_plant")
    pot = rgb("#c98866")
    p.add(cyl((0, 0.0, 0), (0, 0.025, 0), 0.2, 0.21, 20), pot, mat="hs_main", jitter=0.0)
    p.add(cyl((0, 0.02, 0), (0, 0.3, 0), 0.14, 0.19, 20), pot, mat="hs_main", jitter=0.03)
    p.add(tube([(math.cos(a) * 0.19, 0.3, math.sin(a) * 0.19) for a in [2 * math.pi * k / 20 for k in range(21)]], 0.022, 6, False), pot, mat="hs_main", jitter=0.0)
    p.add(cyl((0, 0.27, 0), (0, 0.29, 0), 0.175, 0.175, 16), C("soil"), mat="hs_main", jitter=0.0)
    for k in range(13):
        a = 2 * math.pi * k / 13 + rnd.uniform(-0.2, 0.2)
        L = rnd.uniform(0.5, 0.85) * (1.0 if k % 3 else 0.65)
        lean = rnd.uniform(0.25, 0.75)
        d = Vector((math.cos(a), 0, math.sin(a)))
        path, radii = [], []
        for i in range(9):
            t = i / 8
            out = lean * L * (t ** 1.6)
            up = L * (t - 0.42 * lean * t * t * 1.4)
            path.append((d.x * (0.04 + out), 0.28 + up, d.z * (0.04 + out)))
            radii.append(0.012 + 0.05 * math.sin(math.pi * min(1.0, t * 1.15)) ** 0.8 * (1 - 0.6 * t))
        col = C("leaf_dark") if k % 3 == 0 else C("leaf")
        n0 = len(p.bm.faces)
        p.add(tube(path, radii, 6, True, flat=0.16, up=(d.x, 0.6, d.z)), col, mat="hs_main", jitter=0.07)
        base = lin(COL["leaf_dark"] if k % 3 == 0 else COL["leaf"]); tip = lin("#a9cf7a")
        recolour_new(p, n0, lambda co, L=L: [base[i] + (tip[i] - base[i]) * min(1.0, max(0.0, (co.y - 0.3) / L)) * 0.55 for i in range(3)])
    return p


def build_basket(seed=45):
    """Woven basket with rolled blankets and two balls of yarn."""
    p = Piece("decor_basket")
    wv = rgb("#d6b98a")
    p.add(cyl((0, 0.0, 0), (0, 0.3, 0), 0.2, 0.26, 24), wv, mat="hs_rope", jitter=0.0, uv_scale=1.0)
    for y, r in ((0.02, 0.205), (0.3, 0.262)):
        p.add(tube([(math.cos(a) * r, y, math.sin(a) * r) for a in [2 * math.pi * k / 24 for k in range(25)]], 0.02, 6, False), C("rope"), mat="hs_rope", jitter=0.0)
    for sx in (-1, 1):
        p.add(tube([(sx * 0.25, 0.28, -0.07), (sx * 0.31, 0.36, -0.04), (sx * 0.31, 0.36, 0.04), (sx * 0.25, 0.28, 0.07)], 0.014, 6, True), C("rope"), mat="hs_rope", jitter=0.0)
    for (x, z, c, r, tilt) in ((-0.07, -0.03, "#a9c4b4", 0.075, 12), (0.08, 0.02, "#d7a39c", 0.07, -18), (0.0, 0.1, "#f1e6d2", 0.06, 30)):
        p.add(tube([(x, 0.2, z), (x + math.sin(math.radians(tilt)) * 0.25, 0.47, z + 0.02)], r, 12, True), rgb(c), mat="hs_cloth", jitter=0.0, uv_scale=2.5)
    for (x, z, c) in ((0.13, -0.12, "#dcb878"), (-0.14, 0.1, "#96626a")):
        p.add(blob((x, 0.34, z), (0.065, 0.065, 0.065), 3), rgb(c), mat="hs_cloth", jitter=0.0, uv_scale=4.0)
    return p


def build_clock(seed=47):
    """Round wall clock with a pine rim, brass hands and a little pendulum."""
    p = Piece("decor_clock")
    yc, r = 2.25, 0.2
    ring = [(math.cos(2 * math.pi * k / 32) * (r + 0.045), yc + math.sin(2 * math.pi * k / 32) * (r + 0.045)) for k in range(32)]
    inner = [(math.cos(2 * math.pi * k / 32) * r, yc + math.sin(2 * math.pi * k / 32) * r) for k in range(32)]
    fr = panel_hole(ring, inner, -0.07, -0.005, True, 1, 0.0, 32)
    bevel(fr, 0.012, 2)
    p.add(fr, C("timber_light"), mat="hs_pine", jitter=0.0)
    p.add(cyl((0, yc, -0.03), (0, yc, -0.005), r + 0.005, segs=32), rgb("#f6eedc"), mat="hs_main", jitter=0.0)
    for k in range(12):
        a = 2 * math.pi * k / 12
        s2 = 0.016 if k % 3 == 0 else 0.009
        p.add(blob((math.sin(a) * r * 0.8, yc + math.cos(a) * r * 0.8, -0.032), (s2, s2, 0.004), 1), rgb("#7a5a40"), mat="hs_main", jitter=0.0)
    for ang, L, w in ((-55, 0.1, 0.012), (40, 0.15, 0.009)):
        a = math.radians(ang)
        p.add(beam((0, yc, -0.04), (math.sin(a) * L, yc + math.cos(a) * L, -0.04), 0.006, w, 0.002, up=(0, 0, 1)), C("iron"), jitter=0.0)
    p.add(blob((0, yc, -0.045), (0.014, 0.014, 0.008), 1), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(rbox((0.12, 0.2, 0.05), (0, yc - r - 0.12, -0.035), 0.02, 2), C("timber_light"), mat="hs_pine", jitter=0.0)
    p.add(cyl((0, yc - r - 0.04, -0.065), (0.02, yc - r - 0.17, -0.065), 0.004, segs=4), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(blob((0.02, yc - r - 0.18, -0.065), (0.025, 0.025, 0.008), 2), C("brass"), mat="hs_brass", jitter=0.0)
    return p


def build_bedside(seed=49):
    """Little round bedside table: candle in a brass chamberstick, a book and a mug."""
    p = Piece("decor_bedside")
    h = 0.52
    p.add(cyl((0, h - 0.04, 0), (0, h, 0), 0.25, 0.26, 24), C("timber_light"), mat="hs_pine", jitter=0.0)
    p.add(cyl((0, h - 0.09, 0), (0, h - 0.04, 0), 0.2, 0.22, 20), C("timber_light"), mat="hs_pine", jitter=0.03)
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        turned_leg(p, math.cos(a) * 0.16, math.sin(a) * 0.16, 0.0, h - 0.08, 0.026)
    p.add(rbox((0.2, 0.035, 0.15), (-0.06, h + 0.018, 0.06), 0.01, 1, rot=(0, 20, 0)), rgb("#7f9fb4"), mat="hs_cloth", jitter=0.0)
    p.add(rbox((0.18, 0.012, 0.135), (-0.06, h + 0.02, 0.06), 0.004, 1, rot=(0, 20, 0)), rgb("#f6ecd6"), mat="hs_main", jitter=0.0)
    cx, cz, y = 0.08, -0.07, h
    p.add(cyl((cx, y, cz), (cx, y + 0.02, cz), 0.065, 0.06, 14), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(cyl((cx, y + 0.02, cz), (cx, y + 0.14, cz), 0.02, 0.019, 10), rgb("#f7efdc"), mat="hs_main", jitter=0.0)
    p.child("Flame").add(blob((cx, y + 0.17, cz), (0.012, 0.028, 0.012), 1), C("glow"), mat="hs_fire", jitter=0.0)
    p.add(cyl((-0.12, h, -0.1), (-0.12, h + 0.08, -0.1), 0.038, 0.042, 12), rgb("#d7a39c"), mat="hs_main", jitter=0.0)
    p.add(tube([(-0.08, h + 0.065, -0.1), (-0.055, h + 0.05, -0.1), (-0.08, h + 0.02, -0.1)], 0.008, 5, True), rgb("#d7a39c"), mat="hs_main", jitter=0.0)
    return p


# ================================================================== event props
def build_merchant_wagon(seed=61):
    """The Wandering Wagon: plank-sided vardo with a striped canvas barrel roof, round lit window, flower box and four spoked
    wheels (children Wheel_1..4, pivot on the axle, axle along Z). Long axis X, shop side faces +Z, origin on the ground."""
    rnd = R(seed)
    p = Piece("prop_merchant_wagon")
    L, Wd, y0, y1 = 4.0, 2.3, 1.0, 2.45          # body length, width, floor, wall top
    hx, hz = L / 2, Wd / 2
    # chassis: two long bearers, cross beams, shafts
    for z in (-hz + 0.25, hz - 0.25):
        p.add(beam((-hx - 0.25, y0 - 0.12, z), (hx + 0.25, y0 - 0.12, z), 0.16, 0.2, 0.03), C("timber_dark"), jitter=0.04)
    for x in (-1.45, 0.0, 1.45):
        p.add(beam((x, y0 - 0.26, -hz - 0.12), (x, y0 - 0.26, hz + 0.12), 0.14, 0.14, 0.03), C("timber_dark"), jitter=0.04)
    p.add(span_box(-hx - 0.06, hx + 0.06, y0 - 0.04, y0 + 0.05, -hz - 0.06, hz + 0.06, 0.02), C("timber"), jitter=0.03)
    # plank walls: vertical boards on the long sides (a gap for the window), horizontal boards on the ends
    bw = 0.25
    for sz in (-1, 1):
        x = -hx
        while x < hx - 0.01:
            xb = min(x + bw, hx)
            near_win = sz > 0 and abs((x + xb) / 2) < 0.48
            if near_win:
                p.add(span_box(x + 0.004, xb - 0.004, y0 + 0.05, 1.45, sz * hz - 0.04, sz * hz + 0.04, 0.012, 1), C("timber_light"), mat="hs_pine", uv="long", jitter=0.06)
                p.add(span_box(x + 0.004, xb - 0.004, 2.25, y1, sz * hz - 0.04, sz * hz + 0.04, 0.012, 1), C("timber_light"), mat="hs_pine", uv="long", jitter=0.06)
            else:
                p.add(span_box(x + 0.004, xb - 0.004, y0 + 0.05, y1, sz * hz - 0.04, sz * hz + 0.04, 0.012, 1), C("timber_light"), mat="hs_pine", uv="long", jitter=0.06)
            x += bw
        for y in (y0 + 0.12, y1 - 0.08):      # painted rails
            p.add(span_box(-hx - 0.03, hx + 0.03, y - 0.06, y + 0.06, sz * hz + 0.02, sz * hz + 0.07, 0.02) if sz > 0 else
                  span_box(-hx - 0.03, hx + 0.03, y - 0.06, y + 0.06, sz * hz - 0.07, sz * hz - 0.02, 0.02), [1, 1, 1, 0], mat="hs_paint", jitter=0.0)
    R_ROOF = hz + 0.1
    for sx in (-1, 1):
        y = y0 + 0.05
        while y < y1 - 0.01:
            yb = min(y + bw, y1)
            p.add(span_box(sx * hx - 0.04, sx * hx + 0.04, y + 0.004, yb - 0.004, -hz, hz, 0.012, 1), C("timber_light"), mat="hs_pine", uv="long", jitter=0.06)
            y += bw
        # gable under the barrel roof
        pts = [(R_ROOF * 0.97 * math.cos(math.pi * i / 20), y1 + R_ROOF * 0.97 * math.sin(math.pi * i / 20)) for i in range(21)]
        g = prism(pts, -0.04, 0.04)
        bevel(g, 0.01, 1)
        tx(g, rot=(0, 90, 0), loc=(sx * hx, 0, 0))
        p.add(g, C("timber_light"), mat="hs_pine", jitter=0.03)
        for z in (-hz, hz):                   # corner posts with brass caps
            p.add(rbox((0.14, y1 - y0 + 0.1, 0.14), (sx * hx, (y0 + y1) / 2, z), 0.035, 2), [1, 1, 1, 0], mat="hs_paint", jitter=0.0)
            p.add(blob((sx * hx, y1 + 0.09, z), (0.07, 0.07, 0.07), 2), C("brass"), mat="hs_brass", jitter=0.0)
    # door on the +X end with a little porch step
    p.add(rbox((0.05, 1.25, 0.7), (hx + 0.05, y0 + 0.7, 0), 0.03, 2), [1, 1, 1, 0], mat="hs_paint", jitter=0.0)
    p.add(blob((hx + 0.09, y0 + 0.7, 0.24), (0.03, 0.03, 0.03), 2), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(span_box(hx + 0.05, hx + 0.32, y0 - 0.02, y0 + 0.05, -0.45, 0.45, 0.02), C("timber"), jitter=0.03)
    # striped canvas barrel roof (overhangs the ends), cloth coloured per stripe
    n0 = len(p.bm.faces)
    nxs, na = 18, 20
    x0r, x1r = -hx - 0.28, hx + 0.28
    bm = bmesh.new()
    grid = []
    for i in range(nxs * 2 + 1):
        x = x0r + (x1r - x0r) * i / (nxs * 2)
        row = []
        for j in range(na + 1):
            a = math.pi * (-0.06 + 1.12 * j / na)
            sag = 0.018 * math.sin(math.pi * ((i % 2)))      # faint rib between hoops
            row.append(bm.verts.new((x, y1 + (R_ROOF + 0.06 - sag) * math.sin(a), (R_ROOF + 0.06 - sag) * math.cos(a))))
        grid.append(row)
    for i in range(nxs * 2):
        for j in range(na):
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.04)
    p.add(bm, [1, 1, 1, 0], mat="hs_cloth", jitter=0.0, sharp=70.0, uv_scale=2.0)
    rose, cream = lin("#dca0a0"), lin("#f6ecd9")
    p.bm.faces.ensure_lookup_table()
    for fi in range(n0, len(p.bm.faces)):
        f = p.bm.faces[fi]
        c = rose if int((f.calc_center_median().x - x0r) / ((x1r - x0r) / 9)) % 2 == 0 else cream
        for lp in f.loops:
            lp[p.cl] = (c[0], c[1], c[2], 1.0)
    for sx in (-1, 1):                         # scalloped valance at each end
        for k in range(9):
            a = math.pi * (0.03 + 0.94 * (k + 0.5) / 9)
            p.add(blob((sx * (hx + 0.28), y1 + (R_ROOF + 0.02) * math.sin(a), (R_ROOF + 0.02) * math.cos(a)), (0.03, 0.15, 0.15), 2),
                  rgb("#dca0a0") if k % 2 == 0 else rgb("#f6ecd9"), mat="hs_cloth", jitter=0.0)
    # round window on the shop side: brass ring, warm glass, little shutters, flower box
    wy, wz = 1.85, hz + 0.05
    ring = [(math.cos(2 * math.pi * k / 28) * 0.44, wy + math.sin(2 * math.pi * k / 28) * 0.44) for k in range(28)]
    inner = [(math.cos(2 * math.pi * k / 28) * 0.34, wy + math.sin(2 * math.pi * k / 28) * 0.34) for k in range(28)]
    fr = panel_hole(ring, inner, wz - 0.06, wz + 0.05, True, 1, 0.0, 28)
    bevel(fr, 0.015, 2)
    p.add(fr, C("brass"), mat="hs_brass", jitter=0.0)
    p.add(cyl((0, wy, wz - 0.03), (0, wy, wz - 0.01), 0.35, segs=28), C("glow"), mat="hs_glass", jitter=0.0)
    p.add(span_box(-0.02, 0.02, wy - 0.34, wy + 0.34, wz - 0.02, wz + 0.02, 0.008, 1), C("brass"), mat="hs_brass", jitter=0.0)
    p.add(span_box(-0.34, 0.34, wy - 0.02, wy + 0.02, wz - 0.02, wz + 0.02, 0.008, 1), C("brass"), mat="hs_brass", jitter=0.0)
    for sx in (-1, 1):
        p.add(rbox((0.3, 0.8, 0.04), (sx * 0.64, wy, wz), 0.02, 2, rot=(0, sx * 18, 0)), [1, 1, 1, 0], mat="hs_paint", jitter=0.0)
    p.add(span_box(-0.55, 0.55, 1.3, 1.44, hz + 0.04, hz + 0.26, 0.03), C("timber"), jitter=0.03)
    for k in range(9):
        x = -0.46 + k * 0.115
        p.add(blob((x, 1.47 + rnd.uniform(0, 0.03), hz + 0.15), (0.07, 0.05, 0.07), 2, 0.1, k), C("leaf" if k % 2 else "leaf_dark"), jitter=0.06)
        p.add(blob((x + rnd.uniform(-0.02, 0.02), 1.54 + rnd.uniform(0, 0.04), hz + 0.16), (0.04, 0.035, 0.04), 2),
              C(["flower_pink", "flower_yellow", "flower_white", "flower_lav"][k % 4]), jitter=0.04)
    # serving hatch left of the window: dark opening, propped-up flap, counter with jars
    hx0, hx1, hy0, hy1 = -1.75, -0.95, 1.5, 2.2
    p.add(span_box(hx0, hx1, hy0, hy1, hz + 0.035, hz + 0.05, 0.0), rgb("#3a2a22"), mat="hs_main", jitter=0.0)
    for (xa, xb, ya, yb) in ((hx0 - 0.06, hx1 + 0.06, hy1, hy1 + 0.07), (hx0 - 0.06, hx0, hy0, hy1), (hx1, hx1 + 0.06, hy0, hy1)):
        p.add(span_box(xa, xb, ya, yb, hz + 0.03, hz + 0.09, 0.015), [1, 1, 1, 0], mat="hs_paint", jitter=0.0)
    flap = rbox((hx1 - hx0 + 0.1, 0.05, 0.66), ((hx0 + hx1) / 2, hy1 + 0.2, hz + 0.36), 0.02, 2, rot=(-28, 0, 0))
    p.add(flap, [1, 1, 1, 0], mat="hs_paint", jitter=0.0)
    for x in (hx0 + 0.04, hx1 - 0.04):
        p.add(cyl((x, hy0 + 0.02, hz + 0.3), (x, hy1 + 0.3, hz + 0.56), 0.014, segs=6), C("iron"), jitter=0.0)
    p.add(span_box(hx0 - 0.1, hx1 + 0.1, hy0 - 0.08, hy0, hz + 0.02, hz + 0.36, 0.02), C("timber_light"), mat="hs_pine", uv="long", jitter=0.03)
    for x in (hx0 + 0.02, hx1 - 0.02):
        p.add(beam((x, hy0 - 0.08, hz + 0.3), (x, hy0 - 0.4, hz + 0.05), 0.04, 0.04, 0.01), C("timber_dark"), jitter=0.0)
    for k, (jc, jh) in enumerate((("#d9a9a4", 0.16), ("#a9c4b4", 0.12), ("#f0cc6a", 0.18), ("#b9a6e0", 0.11))):
        x = hx0 + 0.12 + k * 0.19
        p.add(cyl((x, hy0, hz + 0.2), (x, hy0 + jh, hz + 0.2), 0.055, 0.05, 12), rgb(jc), mat="hs_main", jitter=0.0)
        p.add(cyl((x, hy0 + jh, hz + 0.2), (x, hy0 + jh + 0.03, hz + 0.2), 0.045, 0.04, 12), C("timber_light"), mat="hs_pine", jitter=0.0)
    # wooden steps up to the door (+X end)
    for k in range(3):
        sy = y0 - 0.05 - (k + 1) * 0.27
        sxa = hx + 0.3 + k * 0.3
        p.add(span_box(sxa, sxa + 0.34, sy - 0.05, sy, -0.42, 0.42, 0.015), C("timber_light"), mat="hs_pine", uv="long", jitter=0.04)
    for z in (-0.44, 0.44):
        p.add(beam((hx + 0.25, y0 - 0.2, z), (hx + 1.3, 0.04, z), 0.05, 0.2, 0.015), C("timber_dark"), jitter=0.03)
    # hanging shop sign on the roof edge above the hatch: painted board with a coin-and-star emblem (no lettering)
    sx_, sy_, sz_ = -1.35, 2.78, hz + 0.42
    p.add(tube([(sx_ - 0.4, 3.0, hz + 0.1), (sx_ - 0.4, 3.02, sz_), (sx_ + 0.4, 3.02, sz_), (sx_ + 0.4, 3.0, hz + 0.1)], 0.016, 6, True), C("iron"), jitter=0.0)
    for x in (sx_ - 0.28, sx_ + 0.28):
        p.add(cyl((x, 3.02, sz_), (x, sy_ + 0.14, sz_), 0.008, segs=5), C("iron"), jitter=0.0)
    p.add(rbox((0.78, 0.3, 0.05), (sx_, sy_, sz_), 0.05, 3), [1, 1, 1, 0], mat="hs_paint", jitter=0.0)
    p.add(rbox((0.7, 0.22, 0.02), (sx_, sy_, sz_ + 0.025), 0.04, 2), rgb("#f6ecd9"), mat="hs_main", jitter=0.0)
    p.add(cyl((sx_ - 0.16, sy_, sz_ + 0.03), (sx_ - 0.16, sy_, sz_ + 0.045), 0.075, segs=20), C("brass"), mat="hs_brass", jitter=0.0)
    star = prism([(math.sin(2 * math.pi * i / 10) * (0.085 if i % 2 == 0 else 0.038) + sx_ + 0.14, math.cos(2 * math.pi * i / 10) * (0.085 if i % 2 == 0 else 0.038) + sy_) for i in range(10)][::-1], sz_ + 0.03, sz_ + 0.045)
    p.add(star, rgb("#dca0a0"), mat="hs_main", jitter=0.0)
    # lantern on an iron bracket by the door end
    lx, ly, lz = hx - 0.25, 2.2, hz + 0.3
    p.add(tube([(lx, 2.42, hz + 0.02), (lx, 2.5, hz + 0.2), (lx, 2.44, hz + 0.3), (lx, ly + 0.14, lz)], 0.014, 6, True), C("iron"), jitter=0.0)
    p.add(cyl((lx, ly + 0.1, lz), (lx, ly + 0.14, lz), 0.07, 0.03, 8), C("iron"), jitter=0.0)
    p.add(cyl((lx, ly - 0.1, lz), (lx, ly - 0.07, lz), 0.06, 0.07, 8), C("iron"), jitter=0.0)
    p.child("Flame").add(blob((lx, ly, lz), (0.06, 0.09, 0.06), 2), C("glow"), mat="hs_fire", jitter=0.0)
    # wheels (pivot on the axle; axle along Z)
    k = 0
    for sx in (-1.4, 1.4):
        for sz in (-1, 1):
            k += 1
            cx, cy, cz = sx, 0.72, sz * (hz + 0.2)
            w = p.child("Wheel_%d" % k)
            w.origin = (cx, cy, cz)
            w.add(tube([(cx + math.cos(a) * 0.62, cy + math.sin(a) * 0.62, cz) for a in [2 * math.pi * i / 28 for i in range(29)]], 0.085, 8, False, up=(0, 0, 1)),
                  C("timber"), jitter=0.0)
            w.add(tube([(cx + math.cos(a) * 0.7, cy + math.sin(a) * 0.7, cz) for a in [2 * math.pi * i / 28 for i in range(29)]], 0.035, 6, False, flat=2.2, up=(0, 0, 1)),
                  C("iron"), jitter=0.0)
            w.add(cyl((cx, cy, cz - 0.12), (cx, cy, cz + 0.12), 0.13, 0.11, 14), C("timber_dark"), jitter=0.0)
            w.add(blob((cx, cy, cz + sz * 0.13), (0.06, 0.06, 0.04), 2), C("brass"), mat="hs_brass", jitter=0.0)
            for i in range(8):
                a = 2 * math.pi * i / 8
                w.add(cyl((cx + math.cos(a) * 0.1, cy + math.sin(a) * 0.1, cz), (cx + math.cos(a) * 0.6, cy + math.sin(a) * 0.6, cz), 0.04, 0.03, 8),
                      C("timber_light"), mat="hs_pine", jitter=0.03)
        p.add(cyl((sx, 0.72, -hz - 0.2), (sx, 0.72, hz + 0.2), 0.05, segs=8), C("iron"), jitter=0.0)
    return p


def flipped(fn):
    """Turn a piece 180 deg about Y: catalogue furniture faces +Z like the KayKit set it replaces."""
    def run():
        p = fn()
        for q in [p] + [c for _, c in [(0, c) for c in p.children]]:
            for v in q.bm.verts:
                v.co.x, v.co.z = -v.co.x, -v.co.z
        return p
    return run


def all_jobs():
    return {
        "decor_shelf_books": build_shelf_books,
        "decor_herbs": build_herbs,
        "decor_frame_a": lambda: build_frame("a", 7),
        "decor_frame_b": lambda: build_frame("b", 8),
        "decor_rug": build_rug,
        "decor_hydrangea_blue": lambda: build_hydrangea(13, "blue"),
        "decor_hydrangea_pink": lambda: build_hydrangea(17, "pink"),
        "furn_bed": build_bed, "furn_table": build_table, "furn_chair": flipped(build_chair), "furn_lamp": build_lamp,
        "furn_dresser": flipped(build_dresser), "furn_armchair": flipped(build_armchair),
        "decor_curtains": build_curtains, "decor_plant": build_plant, "decor_basket": build_basket,
        "decor_clock": build_clock, "decor_bedside": build_bedside,
        "prop_merchant_wagon": build_merchant_wagon,
    }


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for name, fn in all_jobs().items():
        if want and name not in want:
            continue
        export(fn(), name)
