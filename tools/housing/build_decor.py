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
    nx, ny = 64, 48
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

    def colour(u, v):
        if scene == "hills":
            sky = lin("#a9d4ef") if v > 0.6 else lin("#f6d9a8")
            c = [sky[k] * (1 - (v - 0.4) * 0.3) for k in range(3)]
            if (u - 0.75) ** 2 + (v - 0.78) ** 2 < 0.012:
                c = lin("#fff1b0")
            h1 = 0.42 + 0.12 * math.sin(u * 5.0 + 0.6)
            h2 = 0.28 + 0.1 * math.sin(u * 7.0 + 2.0)
            if v < h1: c = lin("#8fbf6a")
            if v < h2: c = lin("#5e9a50")
            if 0.18 < u < 0.26 and v < h1 + 0.12 and v > h2: c = lin("#6c4a34") if v < h1 + 0.02 else lin("#4f8a46")
            return c
        # flower still life
        c = lin("#e9dcc4")
        if (u - 0.5) ** 2 / 0.04 + (v - 0.18) ** 2 / 0.02 < 1 and v < 0.32: c = lin("#5b84a8")
        for (fu, fv, fc) in ((0.38, 0.6, "#e46a8a"), (0.55, 0.7, "#f0c34a"), (0.64, 0.55, "#b88ee0"), (0.47, 0.5, "#fff5ea")):
            if (u - fu) ** 2 + (v - fv) ** 2 < 0.006: c = lin(fc)
        if abs(u - 0.5) < 0.015 and 0.3 < v < 0.55: c = lin("#5e9a50")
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
    rx, rz = 1.15, 0.8
    rings, segs = 12, 48
    bm = bmesh.new()
    centre = bm.verts.new((0, 0.025, 0))
    ring_vs = []
    for r in range(1, rings + 1):
        t = r / rings
        row = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            wob = 1.0 + 0.015 * math.sin(a * 5)
            y = 0.025 if r < rings else 0.012
            row.append(bm.verts.new((math.cos(a) * rx * t * wob, y, math.sin(a) * rz * t * wob)))
        ring_vs.append(row)
    for k in range(segs):
        bm.faces.new((centre, ring_vs[0][(k + 1) % segs], ring_vs[0][k]))
    for r in range(rings - 1):
        for k in range(segs):
            bm.faces.new((ring_vs[r][k], ring_vs[r][(k + 1) % segs], ring_vs[r + 1][(k + 1) % segs], ring_vs[r + 1][k]))
    # underside
    last = ring_vs[-1]
    bc = bm.verts.new((0, 0.002, 0))
    low = [bm.verts.new((v.co.x, 0.002, v.co.z)) for v in last]
    for k in range(segs):
        bm.faces.new((last[k], last[(k + 1) % segs], low[(k + 1) % segs], low[k]))
        bm.faces.new((bc, low[k], low[(k + 1) % segs]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    p.add(bm, [1, 1, 1, 0], mat="hs_cloth", jitter=0.0, uv="box")
    pal = [lin("#c9584a"), lin("#f2e3c2"), lin("#3f7f86"), lin("#e8b24a"), lin("#f2e3c2"), lin("#a64a52")]
    for f in p.bm.faces:
        for lp in f.loops:
            x, z = lp.vert.co.x / rx, lp.vert.co.z / rz
            rr = math.sqrt(x * x + z * z)
            a = math.atan2(z, x)
            band = int(rr * 6.0)
            c = pal[band % len(pal)]
            if 0.55 < rr < 0.68 and math.sin(a * 10) > 0.3:   # diamond motif ring
                c = lin("#e8b24a")
            if rr < 0.2 and math.sin(a * 6 + rr * 20) > 0.6:   # flower in the middle
                c = lin("#f6efe0")
            if rr > 0.94:
                c = lin("#7a3a3a")
            lp[p.cl] = (c[0], c[1], c[2], 1.0)
    # little tassels at the ends
    for s in (-1, 1):
        for k in range(-4, 5):
            z = k * 0.06
            x = s * (rx * math.sqrt(max(0.0, 1 - (z / rz) ** 2)))
            p.add(cyl((x, 0.008, z), (x + s * 0.06, 0.006, z), 0.008, segs=4), rgb("#f2e3c2"), mat="hs_cloth", jitter=0.03)
    return p


# ------------------------------------------------------------------ porch hydrangea
def build_hydrangea(seed=13, tone="blue"):
    rnd = R(seed)
    p = Piece("decor_hydrangea_" + tone)
    pal = {"blue": ["#8fb3f0", "#a99ef0", "#b9d0f8", "#7d9be0"], "pink": ["#f4a7c3", "#e889b0", "#f8c4d6", "#d98ad0"]}[tone]
    # leafy mound: many smaller smooth leaf clumps (darker inside, lighter on top)
    for i in range(34):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(0.0, 0.46)
        hgt = rnd.uniform(0.12, 0.5) * (1.0 - r * 0.5)
        sz = rnd.uniform(0.11, 0.17)
        p.add(blob((math.cos(a) * r, hgt, math.sin(a) * r), (sz, sz * 0.7, sz), 3, 0.08, rnd.randint(0, 999)),
              C("leaf_dark" if hgt < 0.3 else rnd.choice(["leaf", "leaf_dark", "moss_dark"])), jitter=0.07)
    # flower heads: domed mopheads of overlapping florets
    for i in range(8):
        a = rnd.uniform(0, 6.28) + i
        r = rnd.uniform(0.12, 0.4)
        cy = rnd.uniform(0.48, 0.66)
        cx, cz = math.cos(a) * r, math.sin(a) * r
        base = rnd.choice(pal)
        for k in range(30):
            u = rnd.uniform(0, 6.28)
            v = rnd.uniform(0.0, 1.0)
            rr = 0.14
            q = (cx + math.cos(u) * math.sqrt(1 - v * v) * rr, cy + v * rr * 0.75, cz + math.sin(u) * math.sqrt(1 - v * v) * rr)
            col = rgb(base if rnd.random() < 0.7 else rnd.choice(pal))
            p.add(blob(q, (0.04, 0.022, 0.04), 2, 0.1, k), col, jitter=0.08)
    return p


def all_jobs():
    return {
        "decor_shelf_books": build_shelf_books,
        "decor_herbs": build_herbs,
        "decor_frame_a": lambda: build_frame("a", 7),
        "decor_frame_b": lambda: build_frame("b", 8),
        "decor_rug": build_rug,
        "decor_hydrangea_blue": lambda: build_hydrangea(13, "blue"),
        "decor_hydrangea_pink": lambda: build_hydrangea(17, "pink"),
    }


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for name, fn in all_jobs().items():
        if want and name not in want:
            continue
        export(fn(), name)
