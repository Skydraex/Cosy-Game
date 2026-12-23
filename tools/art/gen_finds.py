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


def _drips(m, pts):
    for (x, y, z) in pts:
        m.add(sphere(0.006, 10, 6, loc=(x, y, z), scale=(1, 1, 1.3)), "water", mat="gloss", grad=False)


def boot():
    """Worn leather ankle boot, ~28 cm long, laced, rolled cuff, a strand of weed; long axis along Y (Godot Z, across the hands)."""
    m = Model("boot")
    # foot: lofted rounded shape from heel (y=-0.12) to toe (y=+0.15)
    rings = []
    bm = bmesh.new()
    sec = 16
    prof = [(-0.13, 0.045, 0.05), (-0.11, 0.05, 0.07), (-0.05, 0.05, 0.075), (0.03, 0.052, 0.07), (0.09, 0.048, 0.058), (0.13, 0.04, 0.045), (0.15, 0.024, 0.03)]
    for (y, rx, h) in prof:
        ring = []
        for k in range(sec):
            a = 2 * math.pi * k / sec
            zc = h * 0.5
            ring.append(bm.verts.new((rx * math.cos(a), y, 0.016 + zc + zc * math.sin(a) * (0.95 if math.sin(a) > 0 else 1.0))))
        rings.append(ring)
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for k in range(sec):
            bm.faces.new((r0[k], r0[(k + 1) % sec], r1[(k + 1) % sec], r1[k]))
    bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=0.8)
    m.add(bm, "boot_leather", mat="gloss", surf="smooth", sharp=80)
    # sole + heel
    m.add(box(0.1, 0.29, 0.018, bevel=0.008, seg=2, loc=(0, 0.01, 0.0), base=True), "boot_sole", surf="smooth")
    m.add(box(0.09, 0.07, 0.03, bevel=0.008, seg=2, loc=(0, -0.1, 0.0), base=True), "boot_sole", surf="smooth")
    # shaft (ankle) + rolled cuff, slightly slouched
    m.add(lathe([(0.05, 0.0), (0.052, 0.06), (0.054, 0.11), (0.058, 0.13), (0.052, 0.13), (0.048, 0.11), (0.046, 0.03)], 18, rot=(-6, 0, 0), loc=(0, -0.08, 0.05)), "boot_leather", mat="gloss", surf="smooth", sharp=80)   # open shaft
    m.add(cyl(0.046, 0.046, 0.004, segs=18, rot=(-6, 0, 0), loc=(0, -0.083, 0.09)), "boot_sole", grad=False)          # dark inside
    m.add(lathe([(0.056, 0.0), (0.066, 0.012), (0.066, 0.026), (0.056, 0.03), (0.052, 0.015)], 18, rot=(-6, 0, 0), loc=(0, -0.082, 0.17)), "wood_dark", mat="gloss", surf="smooth", sharp=80)
    # laces criss-crossing up the front + eyelets
    for i in range(5):
        y = 0.04 - i * 0.026; z = 0.085 + i * 0.016
        for sx in (-1, 1):
            m.add(sphere(0.004, 8, 5, loc=(sx * 0.02, y, z)), "brass", mat="metal", grad=False)
        if i < 4:
            m.add(tube([(-0.02, y, z + 0.003), (0.02, y - 0.026, z + 0.019)], radius=0.0025, segs=5), "tag_cream", grad=False)
            m.add(tube([(0.02, y, z + 0.003), (-0.02, y - 0.026, z + 0.019)], radius=0.0025, segs=5), "tag_cream", grad=False)
    m.add(tube([(0.02, -0.065, 0.15), (0.05, -0.04, 0.12), (0.06, -0.02, 0.07)], radius=0.0025, segs=5), "tag_cream", grad=False)
    m.add(tube([(-0.06, 0.1, 0.06), (-0.03, 0.06, 0.09), (0.0, 0.0, 0.11), (0.03, -0.07, 0.18), (0.05, -0.1, 0.12)], radii=[0.003, 0.005, 0.005, 0.004, 0.002], segs=6), "pond_weed", grad=False)
    for k, p in enumerate(((-0.03, 0.06, 0.092), (0.01, -0.02, 0.12))):
        m.add(leaf(0.045, 0.014, 0.003, 4, bend=25, fold=0.1, rot=(0, 0, 60 + k * 90), loc=p), "pond_weed", grad=False)
    _drips(m, ((0.04, 0.12, 0.05), (-0.05, -0.02, 0.04), (0.03, -0.1, 0.2)))
    return centre(m)


def tangle():
    """A bird's nest of old fishing line around a little wooden spool, with a float and a hook-less sinker; ~16 cm."""
    m = Model("tangle")
    rnd = random.Random(9)
    m.add(cyl(0.022, 0.022, 0.05, segs=18, loc=(0, 0, -0.025)), "wood_light", surf="wood")
    for z in (-0.028, 0.028):
        m.add(cyl(0.038, 0.038, 0.008, segs=20, bevel=0.002, loc=(0, 0, z - 0.004)), "wood", surf="wood")
    for k in range(20):                                    # loops of line, wobbling round the spool and out
        a0 = rnd.uniform(0, 6.28); r = rnd.uniform(0.03, 0.08); tilt = rnd.uniform(-0.9, 0.9); n = 12
        pts = []
        for i in range(n + 1):
            a = a0 + 2 * math.pi * i / n
            rr = r * (1 + 0.25 * math.sin(a * 3 + k))
            x, y = rr * math.cos(a), rr * math.sin(a) * 0.8
            z = math.sin(a + k) * r * tilt * 0.6
            pts.append((x, y, z))
        m.add(tube(pts, radius=0.0016, segs=4, closed_ends=False), "line_mint" if k % 4 else "fin_grey", grad=False)
    m.add(tube([(0.05, 0.02, 0.0), (0.09, 0.05, -0.02), (0.11, 0.08, -0.05)], radius=0.0016, segs=4), "line_mint", grad=False)
    m.add(sphere(0.014, 14, 9, loc=(0.11, 0.085, -0.045), scale=(1, 1, 1.3)), "red_paint", mat="gloss")
    m.add(sphere(0.012, 14, 9, loc=(0.11, 0.085, -0.06), scale=(1, 1, 0.9)), "white", mat="gloss")
    m.add(sphere(0.008, 10, 6, loc=(-0.08, -0.05, -0.03), scale=(1, 1.4, 1)), "iron_dark", mat="metal")
    for k in range(3):
        m.add(leaf(0.04, 0.012, 0.003, 4, bend=20, fold=0.1, rot=(rnd.uniform(-40, 40), 0, rnd.uniform(0, 360)), loc=(rnd.uniform(-0.05, 0.05), rnd.uniform(-0.04, 0.04), 0.03)), "pond_weed", grad=False)
    m.xform(rot=(70, 0, 0))     # spool tilted toward the camera
    return centre(m)


def driftwood():
    """Silver-grey, sea-smoothed branch ~38 cm with a fork and a knot; long axis along Y."""
    m = Model("driftwood")
    path = [(0, -0.19, 0.0), (0.01, -0.12, 0.012), (-0.005, -0.04, 0.02), (0.008, 0.04, 0.015), (0.0, 0.11, 0.005), (0.012, 0.18, -0.01)]
    m.add(tube(path, radii=[0.018, 0.028, 0.03, 0.027, 0.022, 0.012], segs=12), "drift", surf="wood", sharp=80)
    m.add(tube([(0.008, 0.04, 0.015), (0.04, 0.09, 0.03), (0.065, 0.14, 0.03)], radii=[0.016, 0.012, 0.006], segs=10), "drift", surf="wood", sharp=80)
    m.add(sphere(0.012, 12, 8, loc=(-0.025, -0.06, 0.03), scale=(0.9, 1.3, 0.6)), "wood_grey", surf="wood")
    m.add(lathe([(0.0, 0.0), (0.014, 0.0), (0.016, 0.004), (0.0, 0.006)], 14, rot=(90, 0, 0), loc=(0.012, 0.183, -0.01)), "wood_light", surf="endgrain", grad=False)
    for k, p in enumerate(((0.02, -0.02, 0.04), (-0.02, 0.1, 0.03))):
        m.add(sphere(0.01, 10, 6, loc=p, scale=(1.4, 1.0, 0.4)), "moss", grad=False)
    _drips(m, ((0.0, -0.1, 0.045), (0.02, 0.06, 0.042)))
    return centre(m)


def can():
    """Rusty tin can ~12 cm, ridged sides, lid folded back, a faded label band; upright."""
    m = Model("can")
    prof = [(0.0, 0.0), (0.042, 0.0), (0.045, 0.004)]
    for i in range(9):
        z = 0.012 + i * 0.012
        prof += [(0.045, z - 0.003), (0.0465, z), (0.045, z + 0.003)]
    prof += [(0.045, 0.118), (0.047, 0.121), (0.043, 0.122)]
    m.add(lathe(prof, 24), "rust", mat="metal", surf="metal", sharp=80)
    band = lathe([(0.0462, 0.035), (0.0462, 0.085)], 24)
    m.add(band, "cloth_cream", surf="paper", grad=False)
    m.add(lathe([(0.0465, 0.05), (0.0465, 0.07)], 24, phase=0.1), "cloth_blue", surf="paper", grad=False)
    lid = cyl(0.042, 0.042, 0.003, segs=20)
    xf(lid, rot=(-70, 0, 0), loc=(0, -0.042, 0.122))
    xf(lid, loc=(0, -0.014, 0.034))
    m.add(lid, "iron_dark", mat="metal", surf="metal")
    m.add(cyl(0.039, 0.039, 0.002, segs=20, loc=(0, 0, 0.1)), "iron_dark", mat="metal", grad=False)
    _drips(m, ((0.046, 0.0, 0.06), (-0.03, 0.033, 0.03)))
    m.add(tube([(0.04, 0.02, 0.12), (0.055, 0.03, 0.09), (0.05, 0.03, 0.05)], radii=[0.003, 0.003, 0.002], segs=5), "pond_weed", grad=False)
    return centre(m)


def bottle_empty():
    """Empty green bottle ~24 cm with a chipped neck and no cork, lying along Y (across the hands)."""
    m = Model("bottle_empty")
    prof = [(0.0, 0.0), (0.03, 0.0), (0.037, 0.004), (0.039, 0.02), (0.039, 0.115), (0.036, 0.145), (0.026, 0.17), (0.015, 0.19),
            (0.013, 0.218), (0.016, 0.222), (0.0155, 0.228), (0.0, 0.226)]
    g = lathe(prof, 28)
    # chip out of the lip
    for v in g.verts:
        if v.co.z > 0.218 and v.co.x > 0.006 and abs(v.co.y) < 0.012:
            v.co.z -= 0.01
    m.add(g, "bottle_green", mat="glass", surf="smooth", sharp=80)
    m.add(lathe([(0.0, 0.0), (0.03, 0.0), (0.03, 0.006), (0.0, 0.006)], 20, loc=(0, 0, 0.004)), "sand", grad=False)   # a little silt inside
    rnd = random.Random(4)
    for k in range(5):
        a = rnd.uniform(0, 6.28); z = rnd.uniform(0.03, 0.13)
        m.add(sphere(rnd.uniform(0.0012, 0.002), 8, 5, loc=(math.cos(a) * 0.039, math.sin(a) * 0.039, z)), "white", mat="gloss", grad=False)
    m.xform(rot=(90, 0, 0))
    return centre(m)


def lost():
    """A villager's lost keepsake: a small lilac cloth bundle tied with ribbon and a paper name tag (blank), ~12 cm."""
    m = Model("lost")
    bm = sphere(0.055, 20, 12, scale=(1.1, 1.0, 0.7))
    rnd = random.Random(2)
    for v in bm.verts:                       # soft folds
        a = math.atan2(v.co.y, v.co.x)
        v.co *= 1.0 + 0.05 * math.sin(a * 6) * max(0.0, v.co.z / 0.04)
    xf(bm, loc=(0, 0, 0.038))
    m.add(bm, "lilac_cloth", surf="smooth", sharp=85)
    # gathered top knot + ears of cloth
    m.add(sphere(0.022, 14, 9, loc=(0, 0, 0.085), scale=(1, 1, 0.8)), "lilac_cloth", surf="smooth")
    for k in range(4):
        a = math.pi / 2 * k + 0.4
        m.add(leaf(0.04, 0.03, 0.004, 4, bend=-40, fold=0.2, rot=(-20, 0, math.degrees(a)), loc=(0, 0, 0.09)), "lilac_cloth", grad=False)
    # ribbon round the neck + bow tails
    m.add(lathe([(0.026, 0.0), (0.028, 0.004), (0.028, 0.01), (0.026, 0.014)], 18, loc=(0, 0, 0.068)), "ribbon", grad=False)
    for sx in (-1, 1):
        m.add(tube([(sx * 0.02, 0.022, 0.074), (sx * 0.035, 0.04, 0.06), (sx * 0.03, 0.05, 0.035)], radii=[0.004, 0.0035, 0.003], segs=6, ), "ribbon", grad=False)
    # blank paper tag on a string
    m.add(tube([(0.02, 0.022, 0.07), (0.04, 0.045, 0.05), (0.05, 0.06, 0.035)], radius=0.0012, segs=4), "rope", grad=False)
    m.add(box(0.035, 0.003, 0.022, bevel=0.002, seg=1, loc=(0.055, 0.064, 0.025), rot=(0, 0, 30)), "tag_cream", surf="paper")
    return centre(m)


FINDS = {"small_treasure_chest": small_treasure_chest, "bottle_note": bottle_note, "boot": boot, "tangle": tangle,
         "driftwood": driftwood, "can": can, "bottle_empty": bottle_empty, "lost": lost}

if __name__ == "__main__":
    want = sys.argv[1:] or list(FINDS)
    for k in want:
        export(FINDS[k](), "fish/finds/" + k)
