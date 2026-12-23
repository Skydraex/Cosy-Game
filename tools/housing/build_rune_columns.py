"""Starfall ruin rune columns (AD r93: the plain grey cylinders with flat blue bands read as bollards) ->
assets/custom/environment/ruin/rune_column_{1..4}.glb
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_rune_columns.py

Weathered standing stones in the starfall arch's language (cliff-kit stone_cream_cliff, moss_tuft, vine_green; Lookdev "nature"):
a faceted, slightly tapered shaft of 2-4 stacked drums that sit a little off-true, chipped arrises, a broken slanting top with
moss creeping over it, moss at the foot, and a band of carved rune glyphs on three faces. The glyph strokes are a separate child
mesh "Runes" (world_village.gd puts the night-glow rune material on it). Godot space, metres, origin at the base centre,
the glyph faces turn toward -Z (the ring centre when the column is yawed to face it). Heights 1.0 / 1.7 / 2.6 / 3.3 m.
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import hkit
from hkit import *  # noqa
import build_cliffs as bc

OUT = os.path.join(ROOT, "assets", "custom", "environment", "ruin")
HEIGHTS = {"rune_column_1": 1.0, "rune_column_2": 1.7, "rune_column_3": 2.6, "rune_column_4": 3.3}
SIDES = 8


def hull(points):
    bm = bmesh.new()
    vs = [bm.verts.new(q) for q in points]
    res = bmesh.ops.convex_hull(bm, input=vs)
    bmesh.ops.delete(bm, geom=list(set(res.get("geom_interior", []) + res.get("geom_unused", []))), context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def radius_at(y, H):
    return 0.42 - 0.07 * (y / H)


def drum(p, y0, y1, H, rnd, top_slant=None, tone=0.4):
    """One drum: an octagonal prism between y0 and y1, corners chipped (the hull cuts small facets), nudged off-true."""
    ox, oz = rnd.uniform(-0.025, 0.025), rnd.uniform(-0.025, 0.025)
    tw = rnd.uniform(-0.12, 0.12)
    pts = []
    for (y, top) in ((y0, False), (y1, True)):
        r = radius_at(y, H)
        for k in range(SIDES):
            a = 2 * math.pi * (k + 0.5) / SIDES + tw
            for da, dr, dy in ((-0.07, -0.02, 0.0), (0.07, -0.02, 0.0), (0.0, 0.0, -0.035 if top else 0.035)):
                rr = r * rnd.uniform(0.95, 1.02) + dr
                x, z = ox + math.cos(a + da) * rr, oz + math.sin(a + da) * rr
                yy = y + dy
                if top and top_slant is not None:
                    yy += top_slant[0] * x + top_slant[1] * z - rnd.uniform(0.0, 0.08)
                pts.append((x, yy, z))
    bm = hull(pts)
    bevel(bm, 0.02, 1)
    p.add(bm, bc.slab_tone(rnd, tone), mat=bc.ROCK, jitter=0.0, sharp=35.0)
    return ox, oz


GLYPHS = [   # rune glyphs as stroke lists in a 1 x 1 box (u across, v up)
    [((0.5, 0.0), (0.5, 1.0)), ((0.5, 0.65), (0.15, 0.95)), ((0.5, 0.65), (0.85, 0.95))],          # tree
    [((0.2, 0.0), (0.2, 1.0)), ((0.2, 1.0), (0.8, 0.7)), ((0.8, 0.7), (0.2, 0.45))],                # flag
    [((0.5, 0.0), (0.5, 1.0)), ((0.15, 0.3), (0.85, 0.7)), ((0.15, 0.7), (0.85, 0.3))],             # star
    [((0.15, 0.0), (0.5, 1.0)), ((0.5, 1.0), (0.85, 0.0)), ((0.3, 0.45), (0.7, 0.45))],             # peak
    [((0.5, 0.0), (0.5, 1.0)), ((0.5, 0.5), (0.85, 0.85)), ((0.5, 0.2), (0.85, 0.55))],             # branch
    [((0.2, 1.0), (0.8, 0.5)), ((0.8, 0.5), (0.2, 0.0))],                                         # hook
]


def glyph(runes, ang, y, size, H, rnd, gi):
    """Carve one glyph on the face at angle `ang`: thin raised strokes 4 mm proud of the face (they glow, so they read as cut)."""
    r = radius_at(y, H) * math.cos(math.pi / SIDES) + 0.004
    ca, sa = math.cos(ang), math.sin(ang)
    tan = (-sa, ca)
    for (u0, v0), (u1, v1) in GLYPHS[gi % len(GLYPHS)]:
        p0 = (ca * r + tan[0] * (u0 - 0.5) * size * 0.7, y + (v0 - 0.5) * size, sa * r + tan[1] * (u0 - 0.5) * size * 0.7)
        p1 = (ca * r + tan[0] * (u1 - 0.5) * size * 0.7, y + (v1 - 0.5) * size, sa * r + tan[1] * (u1 - 0.5) * size * 0.7)
        runes.add(beam(p0, p1, 0.022, 0.012, 0.004, up=(ca, 0, sa)), lin("#a9d4ff") + [0.0], mat="rune_glow", jitter=0.0)


def build(name, H, seed):
    rnd = random.Random(seed)
    p = Piece(name)
    n = 1 if H < 1.2 else (2 if H < 2.0 else (3 if H < 3.0 else 4))
    ys = [0.0] + sorted(H * (k + 1) / n + rnd.uniform(-0.12, 0.12) * H / n for k in range(n - 1)) + [H]
    slant = (rnd.uniform(-0.35, 0.35), rnd.uniform(-0.2, 0.2))
    for k in range(n):
        last = k == n - 1
        drum(p, ys[k] - (0.25 if k == 0 else 0.0), ys[k + 1] + (0.0 if last else 0.005), H, rnd, slant if last else None, 0.25 + 0.15 * k)
    # rune band: three faces toward -Z (the ring centre), one glyph each, around 0.9-1.2 m (or mid-height on short stones)
    runes = p.child("Runes")
    yb = min(1.15, H * 0.42) if H < 1.2 else min(1.15, H * 0.55)
    for k in range(n):                 # keep the glyphs off a drum joint: centre them on the drum they fall on
        if ys[k] <= yb <= ys[k + 1] and n > 1:
            yb = min((ys[k] + ys[k + 1]) / 2, H - 0.25)
    for j, ang in enumerate((-math.pi / 2 - 2 * math.pi / SIDES, -math.pi / 2, -math.pi / 2 + 2 * math.pi / SIDES)):
        glyph(runes, ang + math.pi / SIDES * 0.0, yb, 0.2, H, rnd, seed + j)
    # moss: a draped cap over the broken top and tufts round the foot (projected onto the stone)
    from mathutils.bvhtree import BVHTree
    p.bm.normal_update()
    tree = BVHTree.FromBMesh(p.bm)
    r = radius_at(H, H)
    for k in range(5):                     # soft moss cushions sitting on the broken top (dropped onto the stone)
        a = 2 * math.pi * k / 5 + rnd.uniform(-0.3, 0.3)
        rr = r * rnd.uniform(0.15, 0.55)
        x, z = math.cos(a) * rr, math.sin(a) * rr
        hy = bc.down_hit(tree, x, z, H + 0.6, H - 0.6)
        if hy is None:
            continue
        m_ = blob((x, hy + 0.01, z), (rnd.uniform(0.12, 0.2), rnd.uniform(0.035, 0.06), rnd.uniform(0.1, 0.17)), 2, 0.15, rnd.randint(0, 999))
        p.add(m_, lin(rnd.choice(["#7fa84a", "#8fb556", "#6f9a40"])) + [0.0], mat="moss_tuft", jitter=0.05, sharp=70)
    for k in range(6):
        a = 2 * math.pi * k / 6 + rnd.uniform(-0.3, 0.3)
        rr = radius_at(0.0, H) + 0.03
        m_ = blob((0, 0, 0), (rnd.uniform(0.13, 0.2), rnd.uniform(0.05, 0.08), 0.1), 2, 0.2, rnd.randint(0, 999))
        tx(m_, loc=(math.cos(a) * rr, 0.02, math.sin(a) * rr), rot=(0, -math.degrees(a), 0))
        p.add(m_, lin(rnd.choice(["#6f9a40", "#7fa84a", "#5f8a3a"])) + [0.0], mat="moss_tuft", jitter=0.05, sharp=70)
    return p


if __name__ == "__main__":
    for i, (name, H) in enumerate(HEIGHTS.items()):
        p = build(name, H, 300 + i * 7)
        bc.shade(p)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        ob = hkit._to_object(p)
        os.makedirs(OUT, exist_ok=True)
        path = os.path.join(OUT, name + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                                  export_normals=True, export_apply=True, export_yup=True, export_materials="EXPORT", use_selection=False)
        print("[ruin] wrote %s tris=%d" % (path, sum(sum(len(pl.vertices) - 2 for pl in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")))
