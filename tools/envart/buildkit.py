"""Storybook building kit: walls, timber frames, roofs, windows, doors, chimneys, signs, props.
All walls are axis aligned; front (+Y in Blender == Godot -Z) holds the door.
"""
import math, random
from envlib import *

WALL_ROT = {"front": 0.0, "back": 180.0, "right": -90.0, "left": 90.0}


def wall_mat(side, w, d, along=0.0, out=0.0, z=0.0):
    """Matrix mapping local wall coords (u along wall, +y outward, z up) to the building."""
    th = WALL_ROT[side]
    half = {"front": d / 2, "back": d / 2, "right": w / 2, "left": w / 2}[side]
    R = Matrix.Rotation(math.radians(th), 4, "Z")
    return R @ Matrix.Translation(Vector((along, half + out, z)))


def put(a, bm, mat, M, obj="Body", sharp=40):
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
    a.add(bm, mat, obj=obj, sharp=sharp)
    return bm


# ---------------------------------------------------------------------------------- structure
def stone_plinth(a, w, d, h=0.65, mat="cobble", seed=0, rows=2, cobble=0.36, out=0.12):
    """Rounded stone foundation with chunky cobbles bulging out of it."""
    a.add(rbox(w + out * 2, d + out * 2, h, bev=0.1, seg=2, loc=(0, 0, h / 2 - 0.05)), mat, sharp=50)
    rnd = random.Random(seed)
    for side in ("front", "back", "right", "left"):
        L = w if side in ("front", "back") else d
        L += out * 2
        for r in range(rows):
            z = 0.12 + (h - 0.2) * (r + 0.5) / rows
            n = max(2, int(L / (cobble * 1.15)))
            off = 0.5 * (r % 2)
            for i in range(n):
                u = -L / 2 + (i + off + 0.5) * L / n
                if abs(u) > L / 2 - 0.1:
                    continue
                s = cobble * rnd.uniform(0.75, 1.05)
                bm = boulder(s * 0.55, loc=(0, 0, 0), scale=(1.3, 0.42, 0.85 * (h / rows) / (s * 0.9)), seed=seed * 1000 + r * 100 + i,
                             sub=2, amp=0.18, sink=0.0)
                bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.y < -0.6], context="FACES")   # back faces are buried
                xf(bm, loc=(0, 0, -s * 0.2))
                unit(bm)
                put(a, bm, mat, wall_mat(side, w, d, u, out - 0.02, z), sharp=None)


def walls(a, w, d, z0, z1, mat, bulge=0.05, seed=0):
    bm = rbox(w, d, z1 - z0, bev=0.09, seg=3, loc=(0, 0, (z0 + z1) / 2))
    # subdivide a little so the wobble reads as hand-built plaster
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True)
    wobble(bm, bulge, 0.45, seed)
    a.add(bm, mat, sharp=50)


def gable(a, w, d, z, h, mat, axis="x"):
    """Triangular gable mass under a roof with ridge along `axis`."""
    if axis == "x":
        prof = [(-d / 2, z), (d / 2, z), (0.0, z + h)]
        bm = prism(prof, w - 0.04, axis="x")
    else:
        prof = [(-w / 2, z), (w / 2, z), (0.0, z + h)]
        bm = prism(prof, d - 0.04, axis="y")
    bevel(bm, 0.05, 1)
    a.add(bm, mat, sharp=50)


def timber_frame(a, w, d, z0, z1, mat="timber", openings=None, seed=0, braces=True, studs=1.6, sides=("front", "back", "right", "left")):
    """Posts, sill/top plates, studs and braces on the wall faces. openings: {side: [(u, w)]} spans to keep clear."""
    rnd = random.Random(seed)
    openings = openings or {}
    tb = 0.2
    h = z1 - z0
    for side in sides:
        L = w if side in ("front", "back") else d
        clear = openings.get(side, [])
        M = lambda u, z: wall_mat(side, w, d, u, 0.07, z)   # proud of the plaster bulge, never half-buried
        # plates
        for z in (z0 + tb / 2, z1 - tb / 2):
            bm = rbox(L + 0.1, tb * 1.1, tb, bev=0.05, loc=(0, 0, 0), rot=(0, rnd.uniform(-0.6, 0.6), 0))
            put(a, bm, mat, M(0, z))
        # corner posts
        for u in (-L / 2 + tb * 0.5, L / 2 - tb * 0.5):
            bm = rbox(tb * 1.1, tb * 1.1, h, bev=0.05, loc=(0, 0, h / 2))
            put(a, bm, mat, M(u, z0))
        # studs avoiding openings
        n = max(1, int(L / studs))
        for i in range(1, n):
            u = -L / 2 + L * i / n
            if any(abs(u - c) < cw / 2 + 0.3 for c, cw in clear):
                continue
            bm = rbox(tb * 0.8, tb * 0.9, h - tb, bev=0.04, loc=(0, 0, h / 2), rot=(0, rnd.uniform(-1.2, 1.2), 0))
            put(a, bm, mat, M(u, z0))
        # braces from the corners
        if braces:
            for sgn in (-1, 1):
                u0 = sgn * (L / 2 - tb)
                if any(abs(u0 - sgn * 0.6 - c) < cw / 2 + 0.8 for c, cw in clear):
                    continue
                bl = min(h * 0.8, 1.6)
                ang = 45
                bm = rbox(tb * 0.7, tb * 0.8, bl * 1.35, bev=0.04, loc=(0, 0, 0), rot=(0, sgn * ang, 0))
                put(a, bm, mat, M(u0 - sgn * bl * 0.45, z0 + h * 0.5))


def gable_timbers(a, w, d, z, h, mat="timber", axis="x"):
    """King post + struts on both gable ends."""
    ends = ("right", "left") if axis == "x" else ("front", "back")
    span = d if axis == "x" else w
    for side in ends:
        M = wall_mat(side, w, d, 0, 0.03, z)
        put(a, rbox(0.2, 0.2, h * 0.85, bev=0.05, loc=(0, 0, h * 0.42)), mat, M.copy())
        for sgn in (-1, 1):
            L = math.hypot(span / 2, h)
            ang = math.degrees(math.atan2(h, span / 2))
            put(a, rbox(L * 0.55, 0.18, 0.16, bev=0.04, loc=(sgn * span * 0.18, 0, h * 0.4), rot=(0, sgn * ang * 0.8, 0)), mat, M.copy())


def roof(a, w, d, z, h, mat, overhang=0.6, style="shingle", axis="x", seed=0, ridge_mat=None, **kw):
    """Curved roof with ridge along axis ('x' or 'y'), eave line at height z."""
    if style == "thatch":
        bm, ridge = thatch_roof(w if axis == "x" else d, d if axis == "x" else w, h, overhang, seed=seed, **kw)
    else:
        bm, ridge = shingle_roof(w if axis == "x" else d, d if axis == "x" else w, h, overhang, seed=seed, **kw)
    if axis == "y":
        xf(bm, rot=(0, 0, 90))
        ridge = [Matrix.Rotation(math.radians(90), 3, "Z") @ p for p in ridge]
    xf(bm, loc=(0, 0, z))
    a.add(bm, mat, sharp=None if style == "thatch" else 50)
    pts = [p + Vector((0, 0, z)) for p in ridge]
    rm = ridge_mat or ("thatch_dark" if style == "thatch" else "wood_dark")
    a.add(subsurf(tube(pts, 0.16 if style != "thatch" else 0.32, sides=8), 1), rm, sharp=None)
    return pts


def chimney(a, x, y, z0, top, mat="stone_warm", lean=0.02, w=0.9, seed=0):
    h = top - z0
    bm = rbox(w, w, h, bev=0.12, seg=2, loc=(x, y, z0 + h / 2))
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=4, use_grid_fill=True)
    lean_bm = bm
    for v in lean_bm.verts:
        t = max(0.0, (v.co.z - z0) / h)
        v.co.x += lean * h * t * t
    wobble(bm, 0.04, 1.0, seed)
    a.add(bm, mat, sharp=None)
    tx = x + lean * h
    a.add(rbox(w + 0.2, w + 0.2, 0.22, bev=0.08, loc=(tx, y, top)), mat, sharp=50)
    a.add(cyl(0.18, 0.22, 0.45, 12, loc=(tx - 0.12, y + 0.05, top + 0.1), bev=0.03), "chimney_pot")
    a.add(cyl(0.15, 0.18, 0.35, 12, loc=(tx + 0.2, y - 0.1, top + 0.1), bev=0.03), "chimney_pot")


# ---------------------------------------------------------------------------------- openings
def window_round(a, side, w, d, u, z, r=0.55, flowers=True, frame="wood_dark", seed=0, shutters=None):
    M = wall_mat(side, w, d, u, 0.0, z)
    put(a, torus(r, 0.09, 24, 8, rot=(90, 0, 0), loc=(0, 0.06, 0)), frame, M.copy(), sharp=None)
    put(a, cyl(r, r, 0.06, 24, rot=(-90, 0, 0), loc=(0, -0.02, 0)), "window_glow", M.copy())
    put(a, rbox(r * 2, 0.06, 0.06, bev=0.02, loc=(0, 0.06, 0)), frame, M.copy())
    put(a, rbox(0.06, 0.06, r * 2, bev=0.02, loc=(0, 0.06, 0)), frame, M.copy())
    if flowers:
        flower_box(a, M @ Matrix.Translation(Vector((0, 0.05, -r - 0.18))), r * 2.2, seed)


def window_arch(a, side, w, d, u, z, ww=1.0, hh=1.4, shutters="door_green", flowers=True, frame="wood_dark", seed=0):
    """Arched window with sill, muntins, shutters and a flower box. z = bottom of the window."""
    M = wall_mat(side, w, d, u, 0.0, z)
    prof = arch_profile(ww, hh, 10)
    put(a, prism(prof, 0.05, axis="y"), "window_glow", M @ Matrix.Translation(Vector((0, 0.0, 0))))
    # frame: tube along outline
    pts = [Vector((x, 0.06, zz)) for x, zz in prof[2:]]
    pts = [Vector((ww / 2, 0.06, 0))] + pts + [Vector((-ww / 2, 0.06, 0))]
    put(a, tube(pts, 0.07, sides=6), frame, M.copy(), sharp=None)
    put(a, rbox(ww + 0.35, 0.22, 0.12, bev=0.04, loc=(0, 0.1, -0.02)), frame, M.copy())
    put(a, rbox(0.06, 0.05, hh - 0.05, bev=0.02, loc=(0, 0.06, hh / 2)), frame, M.copy())
    put(a, rbox(ww, 0.05, 0.06, bev=0.02, loc=(0, 0.06, hh * 0.45)), frame, M.copy())
    if shutters:
        for sgn in (-1, 1):
            sh = rbox(ww * 0.55, 0.07, hh * 0.92, bev=0.03, loc=(sgn * (ww * 0.5 + ww * 0.3 + 0.08), 0.06, hh * 0.46))
            put(a, sh, shutters, M.copy())
            put(a, rbox(ww * 0.5, 0.04, 0.08, bev=0.015, loc=(sgn * (ww * 0.8 + 0.08), 0.11, hh * 0.25)), "wood_dark", M.copy())
            put(a, rbox(ww * 0.5, 0.04, 0.08, bev=0.015, loc=(sgn * (ww * 0.8 + 0.08), 0.11, hh * 0.7)), "wood_dark", M.copy())
    if flowers:
        flower_box(a, M @ Matrix.Translation(Vector((0, 0.16, -0.18))), ww + 0.3, seed)


def flower_box(a, M, length, seed=0, petals=("petal_pink", "petal_yellow", "petal_white", "petal_red")):
    rnd = random.Random(seed)
    put(a, rbox(length, 0.32, 0.28, bev=0.05, loc=(0, 0.12, 0)), "wood_honey", M.copy())
    n = max(3, int(length / 0.22))
    for i in range(n):
        x = -length / 2 + 0.12 + (length - 0.24) * i / (n - 1)
        put(a, blob(0.13, loc=(x, 0.12 + rnd.uniform(-0.05, 0.05), 0.2), scale=(1, 1, 0.8), sub=1, amp=0.25, seed=seed + i),
            "leaf_bush", M.copy(), sharp=None)
        if i % 2 == 0 or rnd.random() < 0.5:
            pm = rnd.choice(petals)
            put(a, blob(0.075, loc=(x + rnd.uniform(-0.05, 0.05), 0.15 + rnd.uniform(-0.05, 0.08), 0.32 + rnd.uniform(0, 0.05)),
                        sub=1, amp=0.2, seed=i), pm, M.copy(), sharp=None)
    # trailing ivy over the front
    for i in range(int(length / 0.5)):
        x = -length / 2 + 0.25 + i * 0.5 + rnd.uniform(-0.1, 0.1)
        L = rnd.uniform(0.2, 0.45)
        put(a, tube([(x, 0.3, 0.12), (x + 0.03, 0.32, -L * 0.6), (x - 0.02, 0.3, -L)], [0.06, 0.05, 0.03], sides=5), "leaf_ivy", M.copy(), sharp=None)


def door(a, side, w, d, u, dw=1.6, dh=3.0, mat="door_green", frame="stone_warm", z=0.0, step=True, lamp=True, seed=0):
    """Round-topped plank door (KayKit character ~2.4 m fits under 3.0 m)."""
    M = wall_mat(side, w, d, u, 0.0, z)
    prof = arch_profile(dw, dh, 12)
    put(a, prism(prof, 0.14, axis="y"), mat, M @ Matrix.Translation(Vector((0, 0.04, 0))))
    # plank grooves as slightly raised boards
    for i in range(4):
        x = -dw / 2 + dw * (i + 0.5) / 4
        hh = dh - dw / 2 + math.sqrt(max(0.0, (dw / 2) ** 2 - x * x)) - 0.15
        put(a, rbox(dw / 4 - 0.05, 0.04, hh, bev=0.015, loc=(x, 0.12, hh / 2 + 0.05)), mat, M.copy())
    for zz in (0.6, dh - dw / 2 - 0.2):
        put(a, rbox(dw * 0.85, 0.04, 0.09, bev=0.02, loc=(0, 0.15, zz)), "iron_black", M.copy())
    put(a, torus(0.09, 0.022, 12, 6, rot=(90, 0, 0), loc=(dw * 0.3, 0.2, dh * 0.42)), "brass", M.copy(), sharp=None)
    # chunky arched surround
    pts = [Vector((dw / 2 + 0.12, 0.08, -0.05))]
    for x, zz in arch_profile(dw + 0.24, dh + 0.12, 12)[2:]:
        pts.append(Vector((x, 0.08, zz)))
    pts.append(Vector((-dw / 2 - 0.12, 0.08, -0.05)))
    put(a, tube(pts, 0.16, sides=7), frame, M.copy(), sharp=None)
    if step:
        put(a, boulder(0.75, loc=(0, 0.45, -0.18), scale=(1.4, 0.7, 0.35), seed=seed, sub=2, amp=0.1, sink=0.0), "stone_path", M.copy(), sharp=None)
    if lamp:
        wall_lantern(a, M @ Matrix.Translation(Vector((dw / 2 + 0.55, 0.0, dh * 0.75))))


def wall_lantern(a, M):
    put(a, tube([(0, 0, 0), (0, 0.3, 0.05), (0, 0.45, -0.05)], 0.03, sides=5), "iron_black", M.copy(), sharp=None)
    lantern(a, M @ Matrix.Translation(Vector((0, 0.45, -0.45))), 0.5, obj="Body")


def lantern(a, M, h=0.5, obj="Body"):
    """Small hanging lantern (glowing glass + iron cap), hanging point at top (z=h)."""
    put(a, cyl(h * 0.28, h * 0.28, h * 0.55, 6, loc=(0, 0, h * 0.18)), "lantern_glow", M.copy(), obj=obj)
    put(a, cyl(h * 0.34, h * 0.05, h * 0.25, 6, loc=(0, 0, h * 0.72), bev=0.01), "iron_black", M.copy(), obj=obj)
    put(a, cyl(h * 0.32, h * 0.3, h * 0.08, 6, loc=(0, 0, h * 0.12)), "iron_black", M.copy(), obj=obj)
    put(a, torus(h * 0.08, 0.012, 10, 4, rot=(90, 0, 0), loc=(0, 0, h * 1.0)), "iron_black", M.copy(), obj=obj, sharp=None)
    for i in range(6):
        ang = 2 * math.pi * (i + 0.5) / 6
        put(a, rbox(0.025, 0.025, h * 0.56, bev=0.005, loc=(math.cos(ang) * h * 0.29, math.sin(ang) * h * 0.29, h * 0.46)),
            "iron_black", M.copy(), obj=obj)


def hanging_sign(a, side, w, d, u, z, emblem, board="wood_honey", seed=0):
    """Iron bracket with a swinging board and a painted emblem (emblem: fn(a, M))."""
    M = wall_mat(side, w, d, u, 0.0, z)
    put(a, tube([(0, 0, 0), (0, 0.6, 0.1), (0, 1.3, 0.15)], 0.04, sides=6), "iron_black", M.copy(), sharp=None)
    put(a, tube([(0, 0.05, -0.4), (0, 0.6, 0.1)], 0.025, sides=5), "iron_black", M.copy(), sharp=None)
    for y in (0.75, 1.2):
        put(a, cyl(0.012, 0.012, 0.25, 4, loc=(0, y, -0.1)), "iron_black", M.copy())
    bm = rbox(0.08, 0.85, 0.6, bev=0.06, loc=(0, 0.97, -0.42))
    put(a, bm, board, M.copy())
    if emblem:
        emblem(a, M @ Matrix.Translation(Vector((0, 0.97, -0.42))))


# ---------------------------------------------------------------------------------- props
def barrel(a, M, h=1.0, r=0.42, mat="wood_honey", obj="Body"):
    bm = cyl(r * 0.85, r * 0.85, h, 16, loc=(0, 0, 0))
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > 0.01], cuts=4)
    for v in bm.verts:
        t = v.co.z / h
        k = 1 + 0.18 * math.sin(math.pi * t)
        v.co.x *= k
        v.co.y *= k
    put(a, bm, mat, M.copy(), obj=obj, sharp=60)
    for zz in (0.18, 0.82):
        put(a, torus(r * (0.85 + 0.18 * math.sin(math.pi * zz)) + 0.01, 0.025, 20, 4, loc=(0, 0, h * zz)), "iron_black", M.copy(), obj=obj, sharp=None)
    put(a, cyl(r * 0.8, r * 0.8, 0.02, 16, loc=(0, 0, h - 0.01)), "wood_light", M.copy(), obj=obj)


def crate(a, M, s=0.8, mat="wood_light", obj="Body"):
    put(a, rbox(s, s, s, bev=0.06, loc=(0, 0, s / 2)), mat, M.copy(), obj=obj)
    for sgn in (-1, 1):
        put(a, rbox(s + 0.04, 0.1, 0.12, bev=0.03, loc=(0, sgn * s / 2, s * 0.2)), "wood", M.copy(), obj=obj)
        put(a, rbox(s + 0.04, 0.1, 0.12, bev=0.03, loc=(0, sgn * s / 2, s * 0.8)), "wood", M.copy(), obj=obj)
        put(a, rbox(0.1, s + 0.04, 0.12, bev=0.03, loc=(sgn * s / 2, 0, s * 0.5)), "wood", M.copy(), obj=obj)


def sack(a, M, s=0.55, mat="burlap", seed=0, obj="Body"):
    bm = blob(s * 0.5, loc=(0, 0, s * 0.42), scale=(1.0, 0.85, 1.0), sub=2, amp=0.15, seed=seed, flat_bottom=-s * 0.05)
    put(a, bm, mat, M.copy(), obj=obj, sharp=None)
    put(a, blob(s * 0.18, loc=(0, 0, s * 0.92), scale=(1, 1, 1.2), sub=1, amp=0.2, seed=seed + 1), mat, M.copy(), obj=obj, sharp=None)
    put(a, torus(s * 0.15, 0.025, 12, 4, loc=(0, 0, s * 0.82)), "rope", M.copy(), obj=obj, sharp=None)


def produce_pile(a, M, mat, n=7, r=0.1, spread=0.25, seed=0, z=0.0, obj="Body"):
    rnd = random.Random(seed)
    for i in range(n):
        ang = rnd.uniform(0, 6.28)
        rr = rnd.uniform(0, spread)
        put(a, blob(r * rnd.uniform(0.85, 1.15), loc=(math.cos(ang) * rr, math.sin(ang) * rr, z + r + (spread - rr) * 0.6),
                    sub=1, amp=0.12, seed=seed + i), mat, M.copy(), obj=obj, sharp=None)


def basket(a, M, r=0.35, h=0.3, fill=None, seed=0, obj="Body"):
    bm = cyl(r * 0.8, r, h, 16, loc=(0, 0, 0))
    put(a, bm, "wood_light", M.copy(), obj=obj, sharp=60)
    put(a, torus(r, 0.04, 20, 5, loc=(0, 0, h)), "wood_honey", M.copy(), obj=obj, sharp=None)
    if fill:
        produce_pile(a, M, fill, n=6, r=r * 0.32, spread=r * 0.5, seed=seed, z=h * 0.6, obj=obj)


def bush(a, M, r=0.6, mat="leaf_bush", seed=0, obj="Bush", flowers=None):
    rnd = random.Random(seed)
    for i in range(5):
        ang = 2 * math.pi * i / 5 + rnd.uniform(-0.4, 0.4)
        put(a, blob(r * rnd.uniform(0.45, 0.6), loc=(math.cos(ang) * r * 0.45, math.sin(ang) * r * 0.45, r * rnd.uniform(0.35, 0.55)),
                    sub=2, amp=0.2, seed=seed + i), mat, M.copy(), obj=obj, sharp=None)
    put(a, blob(r * 0.6, loc=(0, 0, r * 0.75), sub=2, amp=0.2, seed=seed + 9), mat, M.copy(), obj=obj, sharp=None)
    if flowers:
        for i in range(int(r * 10)):
            ang = rnd.uniform(0, 6.28)
            el = rnd.uniform(0.1, 1.0)
            p = Vector((math.cos(ang) * (1 - el * el) ** 0.5 * r * 0.95, math.sin(ang) * (1 - el * el) ** 0.5 * r * 0.95, r * 0.55 + el * r * 0.6))
            put(a, blob(0.07, loc=p, sub=1, amp=0.2, seed=i), rnd.choice(flowers), M.copy(), obj=obj, sharp=None)


def rotate_all(a, deg):
    """Rotate every part of an asset about Z (build a gable-front house with the door on +X, then rotate 90)."""
    R = Matrix.Rotation(math.radians(deg), 4, "Z")
    for plist in a.parts.values():
        for bm, _, _ in plist:
            bmesh.ops.transform(bm, matrix=R, verts=bm.verts)


def quoins(a, w, d, z0, z1, mat="stone", block=0.42, seed=0):
    """Alternating rounded corner stones on all four corners."""
    rnd = random.Random(seed)
    n = int((z1 - z0) / block)
    for cx in (-1, 1):
        for cy in (-1, 1):
            for i in range(n):
                z = z0 + (i + 0.5) * (z1 - z0) / n
                long_x = (i % 2 == 0)
                sx = 0.75 if long_x else 0.45
                sy = 0.45 if long_x else 0.75
                bm = rbox(sx, sy, block * 0.86, bev=0.1, seg=2, loc=(cx * (w / 2 - sx / 2 + 0.06), cy * (d / 2 - sy / 2 + 0.06), z))
                wobble(bm, 0.025, 2.0, seed + i * 4 + cx + cy * 2)
                unit(bm)
                a.add(bm, mat, sharp=None)


def stone_scatter(a, w, d, z0, z1, mat="stone", per_m2=0.9, seed=0, sides=("front", "back", "right", "left"), avoid=None):
    """Flattened stones peeking out of plaster/stone walls (hand-built texture)."""
    rnd = random.Random(seed)
    avoid = avoid or {}
    for side in sides:
        L = w if side in ("front", "back") else d
        n = int(L * (z1 - z0) * per_m2)
        for i in range(n):
            u = rnd.uniform(-L / 2 + 0.5, L / 2 - 0.5)
            z = rnd.uniform(z0 + 0.2, z1 - 0.2)
            if any(abs(u - c) < cw / 2 + 0.25 and z < zt for c, cw, zt in avoid.get(side, [])):
                continue
            s = rnd.uniform(0.22, 0.38)
            bm = unit(boulder(s, loc=(0, 0, 0), scale=(1.3, 0.35, 0.8), seed=seed * 100 + i, sub=2, amp=0.15, sink=0.0))
            put(a, bm, mat, wall_mat(side, w, d, u, -0.02, z), sharp=None)
