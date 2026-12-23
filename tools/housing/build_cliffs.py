"""Cliff kit for the 800 m map (SPEC v32, AD-approved chunky-slab language: team/review/climb_concept_v1.png,
team/design/CLIMBING_PITCH.md) -> assets/custom/environment/cliffs/<name>.glb + cliffs.json.
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_cliffs.py [name ...]

Conventions (Godot space, metres): the climb face looks toward -Z; the back of every wall piece is the plane z = 0 (bury it in the
slope); origin at the bottom centre of that back plane; walls are 6 m wide and exactly 4 / 6 / 8 m tall, so they stack into
17-40 m bands (4+6+8 = 18, 8+8+8+8+8 = 40) and sit side by side every 6 m. Corners are 3 x 3 m footprints, same heights.
Materials (Lookdev.apply(node, "nature") binds them, like World's other rocks):
  stone_cream_cliff   climbable rock: stone shader + smooth cream stone set (soft, like the AD concept), triplanar,
                      moss only in crevices; vertex colour = slab tone (sand / taupe / warm grey)
  stone_cream_wet     the smooth, non-climbable variant (polished, wet-dark, no holds)
  lip_grass / moss_tuft / vine_green   toon greens (vertex colour)
Every root node carries glTF extras -> Godot node metadata: climbable (bool), kit "cliff", piece size; cliffs.json lists the same.
"""
import sys, os, math, random, json
sys.path.insert(0, os.path.dirname(__file__))
import hkit
from hkit import *  # noqa
hkit.MAX_BEVEL_SEG = 1

R = random.Random
OUT_DIR = os.path.join(ROOT, "assets", "custom", "environment", "cliffs")
TONES = ["#b9a68c", "#a89a8b", "#c6b393", "#9f9488", "#b3a184", "#bdb09d"]


def tone(rnd, k=1.0):
    c = lin(rnd.choice(TONES))
    j = rnd.uniform(0.94, 1.05) * k
    return [c[0] * j, c[1] * j, c[2] * j, 0.0]


def slab(p, x0, x1, y0, y1, depth, rnd, tilt=1.5, mat="stone_cream_cliff", col=None, bev=0.12):
    """One chunky slab: a bevelled block from the back plane out to `depth` (toward -Z), slightly rotated."""
    w, h = x1 - x0, y1 - y0
    b = rbox((w, h, depth), ((x0 + x1) / 2, (y0 + y1) / 2, -depth / 2), min(bev, w * 0.2, h * 0.2), 1,
             rot=(rnd.uniform(-tilt, tilt), rnd.uniform(-tilt, tilt), rnd.uniform(-tilt, tilt)))
    p.add(b, col or tone(rnd), mat=mat, jitter=0.0)


def tuft(p, x, y, z, rnd, s=1.0):
    """Moss tuft sitting on a hold (a cue for 'grab here')."""
    p.add(blob((x, y + 0.04 * s, z), (0.22 * s, 0.07 * s, 0.14 * s), 1, 0.2, rnd.randint(0, 999)),
          lin("#7fa84a") + [0.0], mat="moss_tuft", jitter=0.06)


def vine(p, x, y0, y1, z, rnd):
    pts = []
    n = 6
    for i in range(n + 1):
        t = i / n
        pts.append((x + 0.12 * math.sin(t * 5 + x), y1 - (y1 - y0) * t, z - 0.04))
    p.add(tube(pts, 0.035, 5, True), lin("#5f9a40") + [0.0], mat="vine_green", jitter=0.05)
    for i in range(1, n):
        q = pts[i]
        p.add(blob((q[0] + rnd.choice((-0.08, 0.08)), q[1], q[2] - 0.03), (0.09, 0.06, 0.03), 1, 0.2, rnd.randint(0, 999)),
              lin("#6fae4a") + [0.0], mat="vine_green", jitter=0.08)


def wall_face(p, x0, x1, H, rnd, base_depth=1.3, ledge_every=1.6, smooth=False):
    """Courses of slabs across [x0, x1] up to height H, each course 0.7-1.4 m tall, slab widths 0.8-2.2 m, depths staggered so
    every course has proud edges (handholds) and recessed seams (cracks)."""
    # a solid core behind the slabs so no gap ever shows daylight
    core = span_box(x0, x1, 0.0, H - 0.02, -base_depth + 0.25, -0.03, 0.0)   # full width: no daylight between stacked columns
    p.add(core, tone(rnd, 0.82) if not smooth else lin("#6f7884") + [0.0], mat="stone_cream_wet" if smooth else "stone_cream_cliff", jitter=0.0)
    y = 0.0
    holds = []
    while y < H - 0.05:
        ch = min(rnd.uniform(1.0, 2.0) if not smooth else rnd.uniform(2.4, 3.2), H - y)
        if H - y - ch < 0.7:
            ch = H - y
        x = x0
        while x < x1 - 0.05:
            w = min(rnd.uniform(1.3, 3.0) if not smooth else rnd.uniform(2.6, 3.4), x1 - x)
            if x1 - x - w < 0.8:
                w = x1 - x
            d = base_depth + rnd.uniform(-0.3, 0.45)
            if smooth:
                slab(p, x - 0.02, x + w + 0.02, y - 0.02, y + ch + 0.02, base_depth, rnd, tilt=0.4,
                     mat="stone_cream_wet", col=[c * rnd.uniform(0.97, 1.02) for c in lin("#7c8590")] + [0.0], bev=0.45)   # big, rounded, overlapping: no seams to grip
            else:
                slab(p, x + (0.0 if x <= x0 + 1e-6 else 0.04), x + w - (0.0 if x + w >= x1 - 1e-6 else 0.04), y + 0.04, y + ch - 0.04, d, rnd, tilt=3.5, bev=0.16)
                holds.append((x + w / 2, y + ch, -d, w))
            x += w
        y += ch
    return holds


def dress_holds(p, holds, H, rnd, tufts=0.45, ledges=0.28):
    """Handhold language on climbable faces: protruding lip slabs, moss tufts on top of holds, crack wedges."""
    for (cx, top, zf, w) in holds:
        if top >= H - 0.1:
            continue
        r = rnd.random()
        if r < ledges:      # a proud lip to stand/grab on
            lw = min(w * rnd.uniform(0.5, 0.85), 1.6)
            p.add(rbox((lw, 0.16, 0.38), (cx + rnd.uniform(-0.2, 0.2), top - 0.06, zf - 0.12), 0.05, 1,
                       rot=(rnd.uniform(-3, 3), 0, rnd.uniform(-3, 3))), tone(rnd, 1.06), mat="stone_cream_cliff", jitter=0.0)
            if rnd.random() < tufts:
                tuft(p, cx + rnd.uniform(-0.3, 0.3), top + 0.02, zf - 0.15, rnd)
        elif r < ledges + 0.18 and rnd.random() < tufts:
            tuft(p, cx + rnd.uniform(-0.4, 0.4), top - 0.02, zf + 0.06, rnd, 0.8)


def piece_smooth(name, H, seed, W=6.0):
    """Non-climbable: one polished, wet-dark sheet of stone with soft water-worn swells and no seams or lips to hold."""
    rnd = R(seed)
    p = Piece(name)
    col = lambda k=1.0: [c * k * rnd.uniform(0.98, 1.02) for c in lin("#9aa6b0")] + [0.0]
    bm = slab_bulge(-W / 2, W / 2, 0.0, H, -1.4, 0.0, 0.08, 6)
    p.add(bm, col(), mat="stone_cream_wet", jitter=0.0, sharp=80.0)
    for k in range(3):
        x = -W / 2 + W * (k + 0.5) / 3 + rnd.uniform(-0.2, 0.2)
        p.add(blob((x, H * rnd.uniform(0.4, 0.6), -1.42), (W * 0.12, H * 0.32, 0.07), 2, 0.04, rnd.randint(0, 99)), col(0.9),
              mat="stone_cream_wet", jitter=0.0)
    return p


def slab_bulge(x0, x1, y0, y1, z0, z1, bulge, cuts):
    bm = rbox((x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), 0.35, 1)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6 and
                                         min(e.verts[0].co.z, e.verts[1].co.z) < z0 + 0.01], cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        if v.co.z < z0 + 0.36:
            u = (v.co.x - x0) / (x1 - x0)
            w = (v.co.y - y0) / (y1 - y0)
            v.co.z -= bulge * math.sin(math.pi * u) * math.sin(math.pi * w)
    return bm


def piece_wall(name, H, seed, W=6.0, smooth=False, vines=1):
    rnd = R(seed)
    p = Piece(name)
    holds = wall_face(p, -W / 2, W / 2, H, rnd, smooth=smooth)
    if not smooth:
        dress_holds(p, holds, H, rnd)
        for _ in range(vines):
            vx = rnd.uniform(-W / 2 + 0.6, W / 2 - 0.6)
            vine(p, vx, H * rnd.uniform(0.25, 0.5), H - 0.05, -1.45, rnd)
    return p


def piece_corner(name, H, seed, inner=False):
    """Outer corner: faces -Z and +X (a 3 x 3 m block, its back quarter buried). Inner corner: a concave L whose faces look
    toward -Z and +X from the corner at (-1.5, 0, 1.5), for where two walls meet at 90 deg."""
    rnd = R(seed)
    p = Piece(name)
    S = 3.0
    if not inner:
        holds = wall_face(p, -S / 2, S / 2, H, rnd)                 # front face (-Z)
        dress_holds(p, holds, H, rnd)
        side = Piece("tmp")                                            # side face (+X): same courses, rotated 90 deg
        side.bm = bmesh.new(); side.cl = side.bm.loops.layers.float_color.new("Color"); side.uv = side.bm.loops.layers.uv.new("UVMap")
        h2 = wall_face(side, -S / 2, S / 2, H, rnd)
        dress_holds(side, h2, H, rnd)
        _merge_rotated(p, side, -90.0, (S / 2, 0.0, -S / 2))
    else:
        holds = wall_face(p, -S / 2, S / 2, H, rnd)
        dress_holds(p, holds, H, rnd)
        side = Piece("tmp")
        side.bm = bmesh.new(); side.cl = side.bm.loops.layers.float_color.new("Color"); side.uv = side.bm.loops.layers.uv.new("UVMap")
        h2 = wall_face(side, -S / 2, S / 2, H, rnd)
        dress_holds(side, h2, H, rnd)
        _merge_rotated(p, side, 90.0, (-S / 2, 0.0, S / 2 - 1.3))
    return p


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


def piece_cap(name, seed, W=6.0, D=3.0):
    """Top cap: a 1 m band of chunky rim slabs flush with the wall face, a walkable top 3 m deep, a soft grass lip curling over."""
    rnd = R(seed)
    p = Piece(name)
    x = -W / 2
    while x < W / 2 - 0.05:
        w = min(rnd.uniform(0.9, 2.0), W / 2 - x)
        if W / 2 - x - w < 0.5:
            w = W / 2 - x
        slab(p, x + 0.03, x + w - 0.03, 0.0, rnd.uniform(0.85, 1.05), 1.35 + rnd.uniform(-0.1, 0.12), rnd)
        x += w
    # walkable top (rock under turf), reaching back over the slope
    p.add(span_box(-W / 2, W / 2, 0.55, 0.95, -1.3, D - 1.3, 0.0), tone(rnd, 0.9), mat="stone_cream_cliff", jitter=0.0)
    # turf with a rounded lip that curls over the front edge
    nx, nz = 14, 6
    bm = bmesh.new()
    grid = []
    for i in range(nx + 1):
        row = []
        for j in range(nz + 1):
            x = -W / 2 + W * i / nx
            t = j / nz
            z = -1.55 + (D - 1.3 + 1.55) * t
            y = 1.08 + 0.05 * math.sin(i * 1.7 + j) + (-0.22 * (1 - t / 0.17) if t < 0.17 else 0.0)
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for i in range(nx):
        for j in range(nz):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.12)
    p.add(bm, lin("#8fb556") + [0.0], mat="lip_grass", jitter=0.0, sharp=70.0)
    for k in range(7):    # little grass/flower tufts along the lip
        tuft(p, -W / 2 + 0.5 + k * (W - 1.0) / 6 + rnd.uniform(-0.2, 0.2), 1.1, -1.45 + rnd.uniform(0, 0.25), rnd, 1.2)
    return p


def piece_ledge(name, seed):
    """Resting ledge (CLIMBING_PITCH 4.2: >= 0.8 m deep x 1.5 m wide, flat): attaches to a wall face at any height; its back is
    z = 0 so it sits on the face (put it at z = -wall depth). 1.9 m wide x 1.1 m deep, flat top at y = 0, a sitting rock and a tuft."""
    rnd = R(seed)
    p = Piece(name)
    p.add(rbox((1.9, 0.34, 1.1), (0.0, -0.17, -0.55), 0.08, 1), tone(rnd, 1.04), mat="stone_cream_cliff", jitter=0.0)
    p.add(rbox((1.6, 0.5, 0.8), (0.05, -0.55, -0.42), 0.1, 1, rot=(4, 0, -2)), tone(rnd, 0.9), mat="stone_cream_cliff", jitter=0.0)   # tapering underside
    p.add(span_box(-0.92, 0.92, 0.0, 0.05, -1.05, -0.05, 0.0), lin("#8fb556") + [0.0], mat="lip_grass", jitter=0.03)          # turf on top
    p.add(rbox((0.45, 0.32, 0.38), (0.6, 0.18, -0.3), 0.09, 1, rot=(0, 18, 3)), tone(rnd, 1.1), mat="stone_cream_cliff", jitter=0.0)   # sitting rock
    for (x, z, c) in ((-0.65, -0.85, "#f4a7c3"), (-0.4, -0.95, "#fff1b0"), (-0.75, -0.6, "#b99cf2")):
        p.add(blob((x, 0.12, z), (0.07, 0.05, 0.07), 1), lin(c) + [0.0], mat="vine_green", jitter=0.03)
    tuft(p, -0.6, 0.04, -0.8, rnd, 1.3)
    return p


def piece_boulder(name, seed, size=2.4):
    """Chunky slab boulder (> 2 m: climbable per the pitch) made of 4-6 leaning blocks."""
    rnd = R(seed)
    p = Piece(name)
    n = rnd.randint(4, 6)
    for k in range(n):
        w = size * rnd.uniform(0.45, 0.75)
        h = size * rnd.uniform(0.4, 0.7) * (1.0 if k < 2 else 0.7)
        d = size * rnd.uniform(0.45, 0.7)
        cx, cz = rnd.uniform(-size * 0.25, size * 0.25), rnd.uniform(-size * 0.25, size * 0.25)
        cy = h / 2 + (size * 0.35 if k >= n - 2 else 0.0)
        p.add(rbox((w, h, d), (cx, cy, cz), min(0.15, w * 0.15), 1, rot=(rnd.uniform(-8, 8), rnd.uniform(0, 90), rnd.uniform(-8, 8))),
              tone(rnd), mat="stone_cream_cliff", jitter=0.0)
    for _ in range(2):
        tuft(p, rnd.uniform(-0.4, 0.4), size * 0.85, rnd.uniform(-0.3, 0.3), rnd, 1.3)
    return p


def piece_scree(name, seed):
    """Scree skirt for the foot of a wall: 3.5 x 2 m of tumbled small slabs, walkable (not climbable)."""
    rnd = R(seed)
    p = Piece(name)
    for k in range(16):
        s = rnd.uniform(0.25, 0.6)
        x, z = rnd.uniform(-1.7, 1.7), rnd.uniform(-1.9, -0.1)
        y = s * 0.3 + max(0.0, (-z - 1.0) * -0.15 + 0.15)
        p.add(rbox((s * 1.3, s * 0.55, s), (x, y * 0.7, z), s * 0.15, 1, rot=(rnd.uniform(-15, 15), rnd.uniform(0, 90), rnd.uniform(-15, 15))),
              tone(rnd), mat="stone_cream_cliff", jitter=0.0)
    return p


PIECES = {
    # name: (builder, climbable, nominal size [w, h, d])
    "cliff_wall_4": (lambda: piece_wall("cliff_wall_4", 4.0, 11), True, [6, 4, 1.6]),
    "cliff_wall_6": (lambda: piece_wall("cliff_wall_6", 6.0, 12), True, [6, 6, 1.6]),
    "cliff_wall_8a": (lambda: piece_wall("cliff_wall_8a", 8.0, 13, vines=2), True, [6, 8, 1.6]),
    "cliff_wall_8b": (lambda: piece_wall("cliff_wall_8b", 8.0, 14), True, [6, 8, 1.6]),
    "cliff_corner_out_8": (lambda: piece_corner("cliff_corner_out_8", 8.0, 21), True, [3, 8, 3]),
    "cliff_corner_in_8": (lambda: piece_corner("cliff_corner_in_8", 8.0, 22, inner=True), True, [3, 8, 3]),
    "cliff_cap": (lambda: piece_cap("cliff_cap", 31), False, [6, 1.2, 3]),
    "cliff_ledge": (lambda: piece_ledge("cliff_ledge", 41), False, [1.9, 0.9, 1.1]),
    "cliff_boulder": (lambda: piece_boulder("cliff_boulder", 51), True, [2.4, 2.4, 2.4]),
    "cliff_scree": (lambda: piece_scree("cliff_scree", 52), False, [3.5, 0.5, 2.0]),
    "cliff_wall_smooth_6": (lambda: piece_smooth("cliff_wall_smooth_6", 6.0, 61), False, [6, 6, 1.5]),
}


def export_piece(piece, name, climbable, size):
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
    json.dump({"kit": "cliff", "spec": "v32", "notes": "face looks -Z; back plane z=0; origin bottom centre; walls 6 m wide; "
               "climbable -> set the `climbable` physics layer bit (CLIMBING_PITCH 4.1). Node metadata carries the same flag.",
               "pieces": meta}, open(jpath, "w"), indent=1)
