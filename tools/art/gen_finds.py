"""Fishing finds held up in the catch showcase -> assets/custom/fish/finds/<id>.glb (origin at the centre, Y up, metres).
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/art/gen_finds.py [id ...]"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *


def centre(m):
    """Move the model so its bounding-box centre sits at the origin (Fishing holds finds by the centre)."""
    mn, mx = [1e9] * 3, [-1e9] * 3
    for p in m.parts:
        for v in p["bm"].verts:
            for i in range(3):
                mn[i] = min(mn[i], v.co[i]); mx[i] = max(mx[i], v.co[i])
    return m.xform(loc=tuple(-(mn[i] + mx[i]) / 2 for i in range(3)))


def small_treasure_chest():
    """30 x 20 x 22 cm iron-banded plank chest, domed closed lid, brass lock plate, a strand of pond weed, a few drips."""
    m = Model("small_treasure_chest")
    W, D, H = 0.30, 0.20, 0.13
    rnd = random.Random(5)
    for k in range(3):                                   # stacked planks with soft seams
        ph = H / 3
        m.add(box(W - 0.004 * (k % 2), D - 0.003 * k, ph - 0.004, bevel=0.008, seg=2, loc=(rnd.uniform(-0.002, 0.002), 0, k * ph + 0.002), base=True),
              ("chest_oak", "wood", "chest_oak")[k], surf="wood")
    m.add(box(W - 0.02, D - 0.02, H - 0.006, base=True, loc=(0, 0, 0.003)), "wood_dark")
    m.add(box(W + 0.008, D + 0.008, 0.018, bevel=0.006, seg=1, base=True), "wood_dark", surf="wood")
    # domed lid (closed): half-ellipse section along X, rounded edges
    segs, LH = 12, 0.09
    prof = [(math.cos(math.pi * i / segs) * D / 2, math.sin(math.pi * i / segs) * LH) for i in range(segs + 1)]
    bm = bmesh.new()
    rows = [[bm.verts.new((x, y, H + z)) for (y, z) in prof] for x in (-W / 2, W / 2)]
    for i in range(segs):
        bm.faces.new((rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]))
    bm.faces.new(rows[0]); bm.faces.new(list(reversed(rows[1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bevel_all(bm, 0.008, 2, angle=50)
    m.add(bm, "chest_oak", surf="wood", sharp=70)
    # iron bands round body and lid, with rivets
    for x in (-W / 2 + 0.035, W / 2 - 0.035):
        m.add(box(0.024, D + 0.008, H + 0.002, bevel=0.004, seg=1, loc=(x, 0, 0), base=True), "iron_dark", mat="metal")
        band = bmesh.new()
        rr = [[band.verts.new((x + dx, y * 1.05, H + z * 1.07)) for (y, z) in prof] for dx in (-0.012, 0.012)]
        for i in range(segs):
            band.faces.new((rr[0][i], rr[0][i + 1], rr[1][i + 1], rr[1][i]))
        band.faces.new(rr[0]); band.faces.new(list(reversed(rr[1])))
        bmesh.ops.recalc_face_normals(band, faces=band.faces)
        m.add(band, "iron_dark", mat="metal", sharp=70)
        for (yy, zz) in ((D / 2 * 0.8, 0.04), (0.0, LH + 0.004), (-D / 2 * 0.8, 0.04)):
            m.add(sphere(0.005, 8, 5, loc=(x, yy * 1.06, H + zz * 1.07 + 0.003)), "iron", mat="metal", grad=False)
        for z in (0.025, H - 0.025):
            for sy in (-1, 1):
                m.add(sphere(0.005, 8, 5, loc=(x, sy * (D / 2 + 0.005), z), scale=(1, 0.5, 1)), "iron", mat="metal", grad=False)
    # brass lock plate + keyhole on the front (front = +Y here, Godot -Z after export)
    m.add(box(0.05, 0.012, 0.055, bevel=0.006, seg=2, loc=(0, D / 2 + 0.004, H - 0.012)), "brass", mat="metal")
    m.add(box(0.008, 0.004, 0.016, loc=(0, D / 2 + 0.011, H - 0.016)), "black", grad=False)
    m.add(sphere(0.006, 8, 5, loc=(0, D / 2 + 0.011, H - 0.004), scale=(1, 0.5, 1)), "black", grad=False)
    # pond weed draped over the lid and down one side
    path = [(-0.06, -D / 2 - 0.004, 0.06), (-0.07, -D / 2 * 0.6, H + LH * 0.7), (-0.05, 0.0, H + LH + 0.006),
            (-0.03, D / 2 * 0.55, H + LH * 0.82), (-0.02, D / 2 + 0.008, H + 0.01), (-0.01, D / 2 + 0.012, H - 0.06)]
    m.add(tube(path, radii=[0.004, 0.006, 0.007, 0.006, 0.005, 0.003], segs=6), "pond_weed", grad=False)
    for k, t in enumerate((0.25, 0.45, 0.62, 0.8)):
        i = int(t * (len(path) - 1)); f = t * (len(path) - 1) - i
        p = [path[i][j] + (path[i + 1][j] - path[i][j]) * f for j in range(3)]
        m.add(leaf(0.05, 0.016, 0.003, 4, bend=30, fold=0.1, rot=(90 if p[2] < H else 0, 0, 40 + k * 70), loc=tuple(p)), "pond_weed", grad=False)
    # water drips: small glossy beads on the lid and the bottom edge
    for (x, y, z) in ((0.08, D / 2 * 0.5, H + LH * 0.86), (-0.1, -D / 2 * 0.3, H + LH * 0.95), (0.05, D / 2 + 0.003, 0.02), (-0.11, D / 2 + 0.003, 0.012)):
        m.add(sphere(0.006, 10, 6, loc=(x, y, z), scale=(1, 1, 1.3)), "water", mat="gloss", grad=False)
    return centre(m)


def bottle_note():
    """25 cm sea-green frosted bottle, cork, a rolled cream note tied with red thread inside."""
    m = Model("bottle_note")
    L = 0.25
    prof = [(0.0, 0.0), (0.03, 0.0), (0.038, 0.004), (0.04, 0.02), (0.04, 0.12), (0.037, 0.15), (0.027, 0.175), (0.016, 0.195),
            (0.014, 0.225), (0.017, 0.229), (0.017, 0.236), (0.012, 0.236)]
    glass = lathe(prof, 28)
    m.add(glass, "sea_glass", mat="glass", surf="smooth", sharp=80)
    # cork
    m.add(lathe([(0.0, 0.222), (0.0112, 0.222), (0.0118, 0.24), (0.0128, 0.258), (0.0, 0.26)], 16), "cork", surf="crust", sharp=80)
    # rolled note inside: a paper tube, its loose edge, tied with red thread
    m.add(cyl(0.012, 0.012, 0.13, segs=16, loc=(0.003, 0.0, 0.02)), "paper", surf="paper")
    m.add(box(0.002, 0.016, 0.13, loc=(0.0145, 0.006, 0.02), base=True), "paper", grad=False)
    for z in (0.065, 0.071):
        m.add(cyl(0.0128, 0.0128, 0.0025, segs=16, loc=(0.003, 0.0, z)), "thread_red", grad=False)
    m.add(tube([(0.0155, 0.0, 0.068), (0.022, 0.004, 0.06), (0.02, 0.0, 0.05)], radius=0.0012, segs=4), "thread_red", grad=False)
    # a few bubbles in the glass
    rnd = random.Random(3)
    for k in range(7):
        a = rnd.uniform(0, 6.28); z = rnd.uniform(0.03, 0.14)
        m.add(sphere(rnd.uniform(0.0012, 0.0024), 8, 5, loc=(math.cos(a) * 0.04, math.sin(a) * 0.04, z)), "white", mat="gloss", grad=False)
    m.xform(rot=(0, 90, 0))    # lying along X, as it is held up in both hands
    return centre(m)


FINDS = {"small_treasure_chest": small_treasure_chest, "bottle_note": bottle_note}

if __name__ == "__main__":
    want = sys.argv[1:] or list(FINDS)
    for k in want:
        export(FINDS[k](), "fish/finds/" + k)
