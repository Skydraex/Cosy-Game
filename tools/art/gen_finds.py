"""Fishing finds held up in the catch showcase -> assets/custom/fish/finds/<id>.glb (origin at the centre, Y up, metres).
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/art/gen_finds.py [id ...]"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *
from hvlib import _bm, bmesh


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
    # trailing river weed: a few long soft ribbons draped over the lid and hanging down the front and back (no leaf stickers)
    rnd = random.Random(11)
    for k, x0 in enumerate((-0.075, -0.055, -0.035)):
        sway = rnd.uniform(-0.012, 0.012)
        path = [(x0 + sway, -D / 2 - 0.006, 0.035 + k * 0.012), (x0, -D / 2 - 0.004, H - 0.01), (x0 + 0.01, -D / 2 * 0.55, H + LH * 0.82),
                (x0 + 0.02, 0.0, H + LH + 0.006), (x0 + 0.028, D / 2 * 0.55, H + LH * 0.8), (x0 + 0.035, D / 2 + 0.006, H - 0.005),
                (x0 + 0.03 + sway, D / 2 + 0.01, H - 0.05 - k * 0.015)]
        m.add(tube(path, radii=[0.0012, 0.003, 0.0042, 0.0045, 0.0042, 0.003, 0.0012], segs=6), "pond_weed", grad=False)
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
    return centre(m)


def tangle():
    """A bird's nest of old fishing line around a little wooden spool, with a float and a hook-less sinker; ~16 cm."""
    m = Model("tangle")
    rnd = random.Random(9)
    m.add(cyl(0.022, 0.022, 0.05, segs=18, loc=(0, 0, -0.025)), "wood_light", surf="wood")
    for z in (-0.028, 0.028):
        m.add(cyl(0.038, 0.038, 0.008, segs=20, bevel=0.002, loc=(0, 0, z - 0.004)), "wood", surf="wood")
    for k in range(15):                                    # loops of line, wobbling round the spool and out
        a0 = rnd.uniform(0, 6.28); r = rnd.uniform(0.03, 0.08); tilt = rnd.uniform(-0.9, 0.9); n = 10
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


# ---------------------------------------------------------------- per-villager lost keepsakes (SPEC v23 LOST_ITEMS)
# Held in both hands in the catch showcase: long side along Y, the "face" (paint, emblem, label) toward +X and -X.
# Sizes are a touch storybook-big (8-17 cm) so each reads at showcase distance.

def lost_barnabys_lure():
    """Hand-painted red-and-white fishing plug ~10 cm, glass-bead eyes, a metal lip, two treble hooks, tooth nicks."""
    m = Model("lost_barnabys_lure")
    prof = [(0.0, 0.0), (0.006, 0.004), (0.011, 0.015), (0.014, 0.035), (0.014, 0.055), (0.012, 0.07), (0.008, 0.085), (0.003, 0.095), (0.0, 0.097)]
    body = lathe(prof, 16, scale=(1.0, 0.8, 1.0))
    rnd = random.Random(8)
    for v in body.verts:                                   # tooth nicks
        if 0.03 < v.co.z < 0.06 and rnd.random() < 0.12:
            v.co.x *= 0.9; v.co.y *= 0.9
    red = [v for v in body.verts]
    m.add(body, "white", mat="gloss", surf="smooth")
    # red head band painted over the front half (a slightly larger shell on the head)
    m.add(lathe([(0.0, 0.058), (0.0125, 0.06), (0.0145, 0.07)][0:1] + [(0.0125, 0.06), (0.0128, 0.07), (0.0088, 0.085), (0.0033, 0.0955), (0.0, 0.098)], 16, scale=(1.02, 0.82, 1.0)),
          "red_paint", mat="gloss", grad=False)
    for k in range(3):                                     # painted red bars down the white back
        z = 0.012 + k * 0.014
        m.add(lathe([(0.0, z), (0.0001, z), (0.0142 - 0.001 * (2 - k), z + 0.002), (0.0145 - 0.001 * (2 - k), z + 0.006), (0.0, z + 0.008)][1:], 16, scale=(1.03, 0.83, 1.0)), "red_paint", mat="gloss", grad=False)
    for sx in (-1, 1):                                     # eyes
        m.add(sphere(0.0042, 10, 6, loc=(sx * 0.0105, 0.0, 0.078)), "eye_hi", mat="gloss", grad=False)
        m.add(sphere(0.0026, 8, 5, loc=(sx * 0.0128, 0.0, 0.078)), "black", mat="gloss", grad=False)
    m.add(box(0.02, 0.0015, 0.016, bevel=0.0007, seg=1, loc=(0, 0.007, 0.1), rot=(35, 0, 0)), "steel_hi", mat="metal")   # diving lip
    m.add(tube([(0, -0.002, 0.096), (0, -0.004, 0.104)], radius=0.0011, segs=5), "steel_hi", mat="metal", grad=False)    # line eye
    for z in (0.028, 0.072):                               # treble hooks on split rings
        m.add(tube([(0, -0.011, z), (0, -0.017, z)], radius=0.0012, segs=5), "iron", mat="metal", grad=False)
        for k in range(3):
            a = 2 * math.pi * k / 3
            ca, sa = math.cos(a), math.sin(a)
            pts = [(0, -0.018, z)] + [(ca * r, -0.018 - d, z + sa * r) for (r, d) in ((0.002, 0.004), (0.005, 0.009), (0.007, 0.013), (0.005, 0.016), (0.003, 0.014))]
            m.add(tube(pts, radius=0.0008, segs=4), "iron", mat="metal", grad=False)
    m.xform(rot=(90, 0, 0))                                 # lie it along Y
    return centre(m)


def lost_pips_sailboat():
    """Pip's 'Explorer': a little carved wooden toy boat ~17 cm with a painted stripe, a dowel mast and a red-checked
    handkerchief sail, a pennant and a string tow loop."""
    m = Model("lost_pips_sailboat")
    L, B, Hh = 0.17, 0.065, 0.035
    rows = []
    bm = _bm()
    nl, nw = 10, 6
    grid = []
    for i in range(nl + 1):
        t = i / nl
        y = -L / 2 + L * t
        bow = 1.0 - max(0.0, (t - 0.6) / 0.4) ** 1.6 * 0.95       # pointed bow at +Y
        stern = 0.85 + 0.15 * min(1.0, t * 4)
        half = B / 2 * bow * stern
        ring = []
        for j in range(nw + 1):
            u = j / nw                                       # 0 = port gunwale, 1 = starboard gunwale, round bottom between
            a = math.pi * u
            x = -math.cos(a) * half
            z = Hh - math.sin(a) * Hh * (0.9 + 0.1 * bow) + 0.004 * (t - 0.5) ** 2 * 10
            ring.append(bm.verts.new((x, y, z)))
        grid.append(ring)
    for i in range(nl):
        for j in range(nw):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    bm.faces.new([grid[0][j] for j in range(nw + 1)])          # transom
    deck = bmesh.ops.contextual_create(bm, geom=[grid[i][0] for i in range(nl + 1)] + [grid[i][nw] for i in range(nl + 1)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    m.add(bm, "wood_light", surf="wood", sharp=50)
    # deck plank + painted stripe along both sides
    m.add(box(B * 0.78, L * 0.72, 0.004, bevel=0.0015, seg=1, loc=(0, -0.012, Hh + 0.001)), "wood", surf="wood")
    for sx in (-1, 1):
        m.add(tube([(sx * B / 2 * 0.86 * (1.0 - max(0.0, (t - 0.6) / 0.4) ** 1.6 * 0.95) * (0.85 + 0.15 * min(1.0, t * 4)) * 1.03,
                     -L / 2 + L * t, Hh - 0.008) for t in [k / 8 for k in range(8)]], radius=0.0028, segs=5), "blue_paint", grad=False)
    # mast, boom, sail
    m.add(cyl(0.004, 0.0032, 0.15, segs=8, loc=(0, 0.01, Hh)), "wood", surf="wood")
    m.add(cyl(0.003, 0.003, 0.08, segs=6, loc=(0, 0.01, Hh + 0.025), rot=(90, 0, 0)), "wood", surf="wood")
    sail = _bm()
    sv = [sail.verts.new(q) for q in ((0, 0.006, Hh + 0.03), (0, -0.065, Hh + 0.03), (0, 0.006, Hh + 0.145))]
    sail.faces.new(sv)
    bmesh.ops.subdivide_edges(sail, edges=sail.edges[:], cuts=3, use_grid_fill=True)
    for v in sail.verts:                                     # billow
        d = (v.co.y - 0.006) * (v.co.z - Hh - 0.145)
        v.co.x += 9.0 * d * -1.0
    sail2 = sail.copy()
    bmesh.ops.reverse_faces(sail2, faces=sail2.faces[:])
    m.add(sail, "cloth_cream", surf="cloth", sharp=80)
    m.add(sail2, "cloth_cream", surf="cloth", sharp=80)
    m.add(flat_shape([(0, 0), (0, 0.02), (0.03, 0.01)], thick=0.0015, loc=(0, 0.01, Hh + 0.152), rot=(90, 0, 90)), "cloth_red", grad=False)  # pennant
    m.add(tube([(0, L / 2 - 0.01, Hh + 0.004), (0.006, L / 2 + 0.01, Hh - 0.004), (0.004, L / 2 + 0.028, Hh - 0.02), (-0.004, L / 2 + 0.02, Hh - 0.025)],
               radius=0.0011, segs=4), "rope", grad=False)    # tow string
    return centre(m)


def lost_posys_thimble():
    """Posy's grandmother's silver thimble (dimpled, a tiny engraved daisy on the band) sitting on a little spool of red thread."""
    m = Model("lost_posys_thimble")
    # spool: wooden flanges + wound thread
    m.add(cyl(0.022, 0.022, 0.006, segs=18, bevel=0.0015, seg=1), "wood_light", surf="wood")
    m.add(cyl(0.017, 0.017, 0.032, segs=18, loc=(0, 0, 0.006)), "thread_red", surf="rope")
    m.add(cyl(0.022, 0.022, 0.006, segs=18, bevel=0.0015, seg=1, loc=(0, 0, 0.038)), "wood_light", surf="wood")
    m.add(tube([(0.017, 0, 0.02), (0.026, -0.01, 0.012), (0.03, -0.03, 0.004)], radius=0.0009, segs=4), "thread_red", grad=False)  # loose end
    # thimble on top, a little tilted
    z0 = 0.044
    prof = [(0.0, 0.0), (0.0128, 0.0), (0.0135, 0.0015), (0.0132, 0.006), (0.0126, 0.019), (0.011, 0.025), (0.0065, 0.0285), (0.0, 0.0295)]
    th = lathe(prof, 24)
    m.add(xf(th, rot=(8, 0, 0), loc=(0, 0, z0)), "steel_hi", mat="metal", surf="metal_soft", sharp=70)
    for row in range(4):                                     # dimples: rows of little dark pits above the band
        zz = 0.0095 + row * 0.0035
        r_ = 0.0129 - 0.00012 * row * row * 3
        n_ = 18 - row * 2
        for k in range(n_):
            a = 2 * math.pi * (k + 0.5 * (row % 2)) / n_
            m.add(xf(ico(0.00075, 0, loc=(math.cos(a) * r_, math.sin(a) * r_, zz), scale=(1, 1, 1)), rot=(8, 0, 0), loc=(0, 0, z0)),
                  "iron_dark", mat="metal", grad=False)
    for k in range(6):                                       # and a few on the crown
        a = 2 * math.pi * k / 6
        m.add(xf(ico(0.0007, 0, loc=(math.cos(a) * 0.0045, math.sin(a) * 0.0045, 0.0283)), rot=(8, 0, 0), loc=(0, 0, z0)), "iron_dark", mat="metal", grad=False)
    m.add(xf(lathe([(0.0133, 0.0015), (0.0138, 0.002), (0.0138, 0.0065), (0.0133, 0.007)], 24), rot=(8, 0, 0), loc=(0, 0, z0)), "iron", mat="metal", grad=False)
    for sx in (-1, 1):                                      # engraved daisy on the band, both sides
        c = (sx * 0.0141, 0.0, z0 + 0.0042)
        for k in range(6):
            a = 2 * math.pi * k / 6
            m.add(sphere(0.0013, 6, 4, loc=(c[0], c[1] + math.cos(a) * 0.0022, c[2] + math.sin(a) * 0.0022), scale=(0.4, 1, 1)), "flower_white", mat="gloss", grad=False)
        m.add(sphere(0.001, 6, 4, loc=c, scale=(0.5, 1, 1)), "flower_yellow", mat="gloss", grad=False)
    m.xform(scale=1.6)                                      # storybook size: spool 7 cm, thimble ~4.4 cm across
    return centre(m)


def lost_rowans_rule():
    """Rowan's folding rule: four boxwood leaves with brass joints, half unfolded into a zig-zag, tick marks, ~16 cm."""
    m = Model("lost_rowans_rule")
    Ls, W, T = 0.07, 0.02, 0.005
    x, y = 0.0, 0.0
    ang = [35, -50, 55, -40]                                 # half unfolded: a compact zig-zag ~15 cm long
    pts = [(x, y)]
    for k, a in enumerate(ang):
        r = math.radians(a)
        cx, cy = x + math.sin(r) * Ls / 2, y + math.cos(r) * Ls / 2
        m.add(box(W, Ls, T, bevel=0.0012, seg=1, loc=(cx, cy, k * T * 0.95), rot=(0, 0, -a)), "wood_light", surf="wood")
        for j in range(1, 12):                               # ticks on the top face, every 7.5 mm, longer every 4th
            tl = 0.006 if j % 4 else 0.01
            t = -Ls / 2 + j * Ls / 12
            px, py = cx + math.sin(r) * t, cy + math.cos(r) * t
            ox, oy = math.cos(r) * (W / 2 - tl / 2), -math.sin(r) * (W / 2 - tl / 2)
            m.add(box(tl, 0.0007, 0.0006, loc=(px + ox, py + oy, k * T * 0.95 + T / 2 + 0.0002), rot=(0, 0, -a)), "ink", grad=False)
        x, y = x + math.sin(r) * Ls, y + math.cos(r) * Ls
        pts.append((x, y))
    for k, (px, py) in enumerate(pts):                       # brass tips and joints
        m.add(cyl(W * 0.55, W * 0.55, T * 2.1, segs=14, loc=(px, py, (k - 1) * T * 0.95 - T * 0.05 if k else -T / 2)), "brass", mat="metal", grad=False)
        m.add(cyl(0.0022, 0.0022, T * 2.4, segs=8, loc=(px, py, (k - 1) * T * 0.95 - T * 0.2 if k else -T * 0.7)), "gold_dark", mat="metal", grad=False)
    m.xform(rot=(0, 0, 0))
    return centre(m)


def lost_orrins_spectacles():
    """Orrin's spectacles case, open: a rounded clamshell in dark leather with a purple velvet lining, round brass reading
    glasses folded inside, ~13 cm."""
    m = Model("lost_orrins_spectacles")
    L, W, H = 0.13, 0.05, 0.018
    shell = box(W, L, H, bevel=0.012, seg=3, base=True)
    m.add(shell, "boot_leather", surf="leather")
    m.add(box(W - 0.008, L - 0.008, 0.003, bevel=0.002, seg=1, loc=(0, 0, H - 0.002)), "cloth_purple", surf="cloth")
    # lid hinged open at the back (-X), standing up ~100 deg, lining facing +X
    lid = box(W, L, H * 0.8, bevel=0.011, seg=3)
    xf(lid, loc=(W / 2, 0, 0))
    xf(lid, rot=(0, -100, 0), loc=(-W / 2, 0, H))
    m.add(lid, "boot_leather", surf="leather")
    lin_ = box(0.003, L - 0.008, W - 0.008, bevel=0.0015, seg=1)
    xf(lin_, loc=(-W / 2 + 0.0045 + 0.0055, 0, H + W / 2 - 0.004))
    m.add(lin_, "cloth_purple", surf="cloth")
    m.add(cyl(0.0025, 0.0025, L * 0.8, segs=8, loc=(-W / 2, -L * 0.4, H), rot=(-90, 0, 0)), "brass", mat="metal", grad=False)  # hinge
    m.add(box(0.008, 0.012, 0.004, bevel=0.001, seg=1, loc=(W / 2, 0, H - 0.003)), "brass", mat="metal", grad=False)         # clasp
    # round spectacles lying in the case
    zg = H + 0.003
    for sy in (-1, 1):
        c = (0.004, sy * 0.024, zg)
        ring = [(c[0] + math.cos(2 * math.pi * k / 14) * 0.017, c[1] + math.sin(2 * math.pi * k / 14) * 0.017, zg) for k in range(15)]
        m.add(tube(ring, radius=0.0013, segs=5, closed_ends=False), "gold", mat="metal", grad=False)
        m.add(cyl(0.0165, 0.0165, 0.0012, segs=16, loc=(c[0], c[1], zg - 0.0006)), "glass", mat="gloss", grad=False)
        m.add(tube([(c[0] - 0.012, c[1] + sy * 0.012, zg), (c[0] - 0.014, c[1] + sy * 0.03, zg + 0.001), (c[0] - 0.02, c[1] + sy * 0.034, zg + 0.002)],
                   radius=0.0009, segs=4), "gold", mat="metal", grad=False)   # folded temple arms
    m.add(tube([(0.004 + 0.006, -0.007, zg), (0.004 + 0.009, 0, zg + 0.003), (0.004 + 0.006, 0.007, zg)], radius=0.001, segs=4), "gold", mat="metal", grad=False)  # bridge
    m.xform(rot=(0, 0, 0))
    return centre(m)


def lost_marigolds_tankard():
    """The Snug Lantern's pewter house tankard: ~12 cm, hinged lid with a thumb-lift, a curled handle, a dent, and a
    stamped lantern emblem on both sides."""
    m = Model("lost_marigolds_tankard")
    prof = [(0.0, 0.0), (0.036, 0.0), (0.039, 0.004), (0.038, 0.012), (0.035, 0.016), (0.034, 0.09), (0.036, 0.1), (0.036, 0.104), (0.032, 0.104), (0.031, 0.02), (0.0, 0.02)]
    t = lathe(prof, 24)
    for v in t.verts:                                       # a dent on one side
        d = (Vector((v.co.x, v.co.y, v.co.z)) - Vector((0.03, -0.02, 0.06))).length
        if d < 0.022 and math.hypot(v.co.x, v.co.y) > 0.033:
            f = 1.0 - 0.09 * (1.0 - d / 0.022)
            v.co.x *= f; v.co.y *= f
    m.add(t, "iron", mat="metal", surf="metal_soft", sharp=60)
    for z in (0.03, 0.08):                                  # turned bands
        m.add(lathe([(0.0345, z), (0.0365, z + 0.002), (0.0365, z + 0.005), (0.0345, z + 0.007)], 24), "iron_dark", mat="metal", grad=False)
    # lid + thumb-lift + hinge, slightly open
    lid = lathe([(0.0, 0.006), (0.024, 0.006), (0.036, 0.002), (0.038, 0.0), (0.0, 0.0)], 24)
    xf(lid, loc=(0.0, 0.0, 0.0))
    xf(lid, loc=(0.0, 0.038, 0.0))
    xf(lid, rot=(-12, 0, 0), loc=(0, -0.038, 0.104))
    m.add(lid, "iron", mat="metal", surf="metal_soft")
    m.add(sphere(0.006, 10, 6, loc=(0, -0.042, 0.115), scale=(1.4, 0.8, 1)), "iron_dark", mat="metal", grad=False)
    m.add(cyl(0.004, 0.004, 0.016, segs=8, loc=(-0.008, -0.04, 0.106), rot=(0, 90, 0)), "iron_dark", mat="metal", grad=False)
    hp = []
    for k in range(13):                                     # a smooth C-curve handle with a little curl at the foot
        t = k / 12
        a = math.pi * (0.5 - t)
        hp.append((0, -0.035 - 0.026 * math.cos(a) - 0.004 * math.sin(t * math.pi), 0.057 + 0.034 * math.sin(a)))
    hp.append((0, -0.04, 0.019))
    m.add(tube(hp, segs=8, radii=[0.0055 + 0.0012 * math.sin(math.pi * k / 13) for k in range(14)]), "iron", mat="metal")
    for sx in (-1, 1):                                      # stamped lantern emblem (brass inlay)
        m.add(box(0.002, 0.014, 0.018, bevel=0.0007, seg=1, loc=(sx * 0.0345, 0, 0.055)), "brass", mat="metal", grad=False)
        m.add(box(0.0024, 0.008, 0.009, loc=(sx * 0.0348, 0, 0.055)), "glow_warm", mat="gloss", grad=False)
        m.add(box(0.002, 0.006, 0.003, loc=(sx * 0.0345, 0, 0.066)), "brass", mat="metal", grad=False)
    return centre(m)


def lost_maples_tin():
    """Maple's recipe tin: a sealed oblong tin ~14 cm, painted cream with a teal band and wheat sprig, lid sealed with a
    brass clasp, a dusting of flour, a recipe card's corner peeking from under the lid."""
    m = Model("lost_maples_tin")
    L, W, H = 0.14, 0.09, 0.07
    m.add(box(W, L, H * 0.8, bevel=0.008, seg=2, base=True), "plank_paint", mat="gloss", surf="smooth")
    m.add(box(W + 0.004, L + 0.004, H * 0.24, bevel=0.008, seg=2, base=True, loc=(0, 0, H * 0.78)), "teal_paint", mat="gloss", surf="smooth")
    m.add(box(W + 0.0015, L + 0.0015, 0.012, bevel=0.002, seg=1, base=True, loc=(0, 0, 0.018)), "teal_paint", mat="gloss", grad=False)  # band
    for sx in (-1, 1):                                      # cream label with a wheat sprig, both long sides
        m.add(box(0.002, 0.07, 0.026, bevel=0.001, seg=1, loc=(sx * (W / 2 + 0.0005), 0, 0.044)), "tag_cream", surf="paper")
        x = sx * (W / 2 + 0.0018)
        m.add(tube([(x, 0.0, 0.034), (x, 0.004, 0.044), (x, 0.012, 0.054)], radius=0.0008, segs=4), "wheat_stalk", grad=False)
        for k in range(5):
            m.add(sphere(0.0022, 6, 4, loc=(x, 0.004 + k * 0.0022, 0.044 + k * 0.0023), scale=(0.6, 0.7, 1.3)), "wheat", grad=False)
    m.add(box(0.012, 0.006, 0.02, bevel=0.0015, seg=1, loc=(0, -L / 2 - 0.003, H * 0.8)), "brass", mat="metal", grad=False)  # clasp
    m.add(box(0.05, 0.002, 0.012, loc=(0.012, L / 2 + 0.0015, H * 0.8 - 0.004), rot=(0, 6, 0)), "paper", surf="paper")       # card corner
    rnd = random.Random(12)
    for k in range(14):                                     # flour dust on the lid
        m.add(sphere(rnd.uniform(0.002, 0.005), 6, 3, loc=(rnd.uniform(-W / 2.4, W / 2.4), rnd.uniform(-L / 2.4, L / 2.4), H * 1.02), scale=(1, 1, 0.2)),
              "white", grad=False)
    m.xform(rot=(0, 0, 0))
    return centre(m)


KEEPSAKES = {"lost_barnabys_lure": lost_barnabys_lure, "lost_pips_sailboat": lost_pips_sailboat, "lost_posys_thimble": lost_posys_thimble,
             "lost_rowans_rule": lost_rowans_rule, "lost_orrins_spectacles": lost_orrins_spectacles,
             "lost_marigolds_tankard": lost_marigolds_tankard, "lost_maples_tin": lost_maples_tin}


FINDS = {"small_treasure_chest": small_treasure_chest, "bottle_note": bottle_note, "boot": boot, "tangle": tangle,
         "driftwood": driftwood, "can": can, "bottle_empty": bottle_empty, "lost": lost}
FINDS.update(KEEPSAKES)

if __name__ == "__main__":
    want = sys.argv[1:] or list(FINDS)
    for k in want:
        export(FINDS[k](), "fish/finds/" + k)
