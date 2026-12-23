"""Fishing finds held up in the catch showcase -> assets/custom/fish/finds/<id>.glb (origin at the centre, Y up, metres).
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/art/gen_finds.py [id ...]"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *
from hvlib import _bm, bmesh, _lin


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

def _rgb(h):
    return tuple(_lin(h))


def treble(m, top, s=1.0, col="steel_hi"):
    """A real treble hook hanging below `top` (x, y, z): an eye ring, a shank, three bends spaced 120 deg, each turning up into
    a sharp point with a small barb. Round wire (8 sides), smooth shaded."""
    x0, y0, z0 = top
    r = 0.0011 * s
    eye = [(x0 + math.cos(2 * math.pi * k / 12) * 0.0028 * s, y0, z0 + 0.0028 * s + math.sin(2 * math.pi * k / 12) * 0.0028 * s) for k in range(13)]
    m.add(tube(eye, radius=r * 0.9, segs=8, closed_ends=False), col, mat="metal", grad=False, sharp=80)
    L = 0.016 * s
    m.add(tube([(x0, y0, z0), (x0, y0, z0 - L)], radius=r, segs=8), col, mat="metal", grad=False, sharp=80)
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.3
        ca, sa = math.cos(a), math.sin(a)
        pts = []
        for j in range(10):
            t = j / 9
            ang = math.pi * 1.15 * t                       # the bend: down, round, and back up
            rr = 0.0042 * s
            d = rr * (1 - math.cos(ang))
            h = -L - rr * math.sin(ang) * 1.1 + (0.004 * s * max(0.0, t - 0.6) / 0.4 if t > 0.6 else 0.0)
            pts.append((x0 + ca * d, y0 + sa * d, z0 + h))
        m.add(tube(pts, segs=8, radii=[r * (1.0 - 0.55 * (j / 9) ** 3) for j in range(10)]), col, mat="metal", grad=False, sharp=80)
        tip = pts[-1]
        m.add(tube([(tip[0] - ca * 0.0004 * s, tip[1] - sa * 0.0004 * s, tip[2] - 0.0024 * s), (tip[0] - ca * 0.0016 * s, tip[1] - sa * 0.0016 * s, tip[2] - 0.0034 * s)],
                   segs=6, radii=[r * 0.6, r * 0.15]), col, mat="metal", grad=False, sharp=80)   # barb


def lost_barnabys_lure():
    """Barnaby's lucky lure ~10 cm: one smooth glossy body hand-painted red head / white back with red bars (painted in the
    vertex colour, no shells), glass-bead eyes, a steel diving lip, a line eye and two real treble hooks on split rings."""
    m = Model("lost_barnabys_lure")
    key = [(0.0, 0.0), (0.003, 0.002), (0.007, 0.007), (0.010, 0.014), (0.0125, 0.024), (0.014, 0.036), (0.0145, 0.05),
           (0.014, 0.062), (0.0128, 0.074), (0.0108, 0.084), (0.0078, 0.092), (0.004, 0.097), (0.0, 0.099)]
    prof = [key[0]]
    for (r0, z0), (r1, z1) in zip(key, key[1:]):          # resample densely (every ~1.5 mm) so the painted bars stay crisp
        n = max(1, int((z1 - z0) / 0.0015))
        for j in range(1, n + 1):
            t = j / n
            prof.append((r0 + (r1 - r0) * t, z0 + (z1 - z0) * t))
    body = lathe(prof, 32, scale=(1.0, 0.8, 1.0))
    rnd = random.Random(8)
    for v in body.verts:                                   # two soft tooth nicks on the back
        for (zc, ac) in ((0.044, 0.6), (0.052, 2.5)):
            a = math.atan2(v.co.y, v.co.x)
            d = math.hypot((v.co.z - zc) / 0.004, (a - ac) / 0.25)
            if d < 1.0:
                k = 1.0 - 0.07 * (1 - d)
                v.co.x *= k; v.co.y *= k
    red, white = _rgb("#d8392c"), _rgb("#f6f2ea")

    def paint_of(co):
        z = co.z
        if z > 0.06 + 0.004 * math.sin(math.atan2(co.y, co.x) * 3):
            return red
        for zc in (0.016, 0.03, 0.044):
            if abs(z - zc) < 0.0035 + 0.0006 * math.sin(math.atan2(co.y, co.x) * 5):
                return red
        return white
    body.verts.index_update()
    paint = {v.index: paint_of(v.co) for v in body.verts}     # painted in the lathe's own frame (before the model is laid down)
    m.add(body, "white", mat="gloss", surf="smooth", sharp=85, paint=paint)
    for sx in (-1, 1):                                     # domed glass-bead eyes: yellow iris, black pupil
        m.add(sphere(0.0045, 16, 10, loc=(sx * 0.0098, 0.0, 0.078), scale=(0.6, 1, 1)), "flower_yellow", mat="gloss", grad=False, sharp=85)
        m.add(sphere(0.0024, 12, 8, loc=(sx * 0.0124, 0.0, 0.078), scale=(0.5, 1, 1)), "black", mat="gloss", grad=False, sharp=85)
    lip = box(0.02, 0.0016, 0.017, bevel=0.0007, seg=3, loc=(0, 0.007, 0.104), rot=(35, 0, 0))
    m.add(lip, "steel_hi", mat="metal", surf="metal", sharp=60)
    eye = [(0.0, -0.0005 + 0.0025 * math.cos(2 * math.pi * k / 12), 0.1 + 0.0025 + 0.0025 * math.sin(2 * math.pi * k / 12)) for k in range(13)]
    m.add(tube(eye, radius=0.0007, segs=8, closed_ends=False), "steel_hi", mat="metal", grad=False, sharp=80)
    for z in (0.028, 0.072):                               # screw eye + split ring + treble, hanging below the belly
        m.add(tube([(0, -0.0105, z), (0, -0.0135, z)], radius=0.0009, segs=8), "steel_hi", mat="metal", grad=False, sharp=80)
        ring = [(0.0, -0.016 + 0.0026 * math.cos(2 * math.pi * k / 14), z + 0.0026 * math.sin(2 * math.pi * k / 14)) for k in range(15)]
        m.add(tube(ring, radius=0.0006, segs=6, closed_ends=False), "steel_hi", mat="metal", grad=False, sharp=80)
        top = (0.0, -0.0186, z)
        mm = Model("tmp")
        treble(mm, (0, 0, 0))
        for p_ in mm.parts:                                 # hang it from the ring: hook axis along -Y (down when the lure lies flat)
            xf(p_["bm"], rot=(-90, 0, 0), loc=top)
            m.parts.append(p_)
    m.xform(rot=(90, 0, 0))
    return centre(m)


def lost_pips_sailboat():
    """Pip's 'Explorer': a carved toy boat ~17 cm, wood-grain hull with a painted blue stripe, dowel mast and boom, a linen
    handkerchief sail with a hemmed edge, a stitched seam and a red check border, a red pennant and a tow string."""
    m = Model("lost_pips_sailboat")
    L, B, Hh = 0.17, 0.065, 0.035
    bm = _bm()
    nl, nw = 18, 12
    grid = []

    def half_w(t):
        bow = 1.0 - max(0.0, (t - 0.55) / 0.45) ** 1.7 * 0.96
        stern = 0.86 + 0.14 * min(1.0, t * 4)
        return B / 2 * bow * stern

    for i in range(nl + 1):
        t = i / nl
        y = -L / 2 + L * t
        hw = half_w(t)
        ring = []
        for j in range(nw + 1):
            a = math.pi * j / nw
            x = -math.cos(a) * hw
            z = Hh - math.sin(a) ** 0.8 * Hh * (0.9 + 0.1 * (1.0 - max(0.0, (t - 0.55) / 0.45))) + 0.012 * (t - 0.45) ** 2
            ring.append(bm.verts.new((x, y, z)))
        grid.append(ring)
    for i in range(nl):
        for j in range(nw):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    bm.faces.new([grid[0][j] for j in range(nw + 1)])
    bmesh.ops.contextual_create(bm, geom=[grid[i][0] for i in range(nl + 1)] + [grid[i][nw] for i in range(nl + 1)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    m.add(bm, "wood_light", surf="wood", sharp=70)
    m.add(box(B * 0.78, L * 0.72, 0.004, bevel=0.0015, seg=3, loc=(0, -0.012, Hh + 0.001)), "wood", surf="wood", sharp=60)
    for sx in (-1, 1):                                       # painted stripe just under the gunwale
        pts = [(sx * half_w(t) * 1.015, -L / 2 + L * t, Hh - 0.007 + 0.012 * (t - 0.45) ** 2) for t in [k / 14 for k in range(14)]]
        m.add(tube(pts, radius=0.0026, segs=8), "blue_paint", mat="gloss", grad=False, sharp=80)
    m.add(cyl(0.0042, 0.0034, 0.15, segs=14, loc=(0, 0.01, Hh)), "wood", surf="wood", sharp=80)
    m.add(sphere(0.0048, 12, 8, loc=(0, 0.01, Hh + 0.151)), "wood", surf="wood", sharp=80)
    m.add(cyl(0.003, 0.003, 0.08, segs=12, loc=(0, 0.01, Hh + 0.025), rot=(90, 0, 0)), "wood", surf="wood", sharp=80)
    # linen sail: a finely divided billowed triangle, two-sided, with a rolled hem along all three edges and a seam
    P0, P1, P2 = Vector((0, 0.006, Hh + 0.03)), Vector((0, -0.066, Hh + 0.03)), Vector((0, 0.006, Hh + 0.146))
    def sail_pt(u, v):
        p = P0 + (P1 - P0) * u + (P2 - P0) * v
        w = 1.0 - u - v
        p.x -= 0.018 * (u * v + u * w * 0.6 + v * w * 0.3) * 4.0 * 0.5
        return p
    N = 10
    sail = _bm()
    vid = {}
    for i in range(N + 1):
        for j in range(N + 1 - i):
            vid[(i, j)] = sail.verts.new(sail_pt(i / N, j / N))
    for i in range(N):
        for j in range(N - i):
            sail.faces.new((vid[(i, j)], vid[(i + 1, j)], vid[(i, j + 1)]))
            if j < N - i - 1:
                sail.faces.new((vid[(i + 1, j)], vid[(i + 1, j + 1)], vid[(i, j + 1)]))
    back = sail.copy()
    bmesh.ops.reverse_faces(back, faces=back.faces[:])
    m.add(sail, "cloth_cream", surf="smooth", sharp=85)       # plain cream linen (the "cloth" tile read as brick at this scale)
    m.add(back, "cloth_cream", surf="smooth", sharp=85)
    for (a_, b_) in (((0, 0), (1, 0)), ((1, 0), (0, 1)), ((0, 1), (0, 0))):    # hems
        pts = [sail_pt(a_[0] + (b_[0] - a_[0]) * t, a_[1] + (b_[1] - a_[1]) * t) for t in [k / 12 for k in range(13)]]
        m.add(tube([tuple(p) for p in pts], radius=0.0012, segs=6, closed_ends=False), "cloth_red", surf="smooth", grad=False, sharp=80)
    pts = [sail_pt(0.5 * t, 0.45 * (1 - t)) for t in [k / 10 for k in range(11)]]
    m.add(tube([tuple(p + Vector((-0.0004, 0, 0))) for p in pts], radius=0.0005, segs=5, closed_ends=False), "tag_cream", grad=False, sharp=80)  # seam
    pen = flat_shape([(0, 0), (0, 0.02), (0.032, 0.008)], thick=0.0012, loc=(0, 0.01, Hh + 0.155), rot=(90, 0, 90))
    m.add(pen, "cloth_red", surf="smooth", grad=False, sharp=60)
    m.add(tube([(0, L / 2 - 0.012, Hh + 0.004), (0.006, L / 2 + 0.006, Hh - 0.003), (0.006, L / 2 + 0.024, Hh - 0.018), (-0.004, L / 2 + 0.02, Hh - 0.026)],
               radius=0.0011, segs=6), "rope", grad=False, sharp=80)
    return centre(m)


def lost_posys_thimble():
    """Posy's grandmother's silver thimble: a finely turned dome with real knurled dimples pressed into it (smooth-shaded
    geometry, no dots), a polished band with a tiny engraved daisy, sitting on a wooden spool of red thread."""
    m = Model("lost_posys_thimble")
    m.add(cyl(0.022, 0.022, 0.006, segs=32, bevel=0.0015, seg=3), "wood_light", surf="wood", sharp=60)
    thread = cyl(0.017, 0.017, 0.032, segs=32, loc=(0, 0, 0.006))
    m.add(thread, "thread_red", surf="rope", sharp=80)
    for k in range(9):                                        # wound turns
        z = 0.0085 + k * 0.0034
        m.add(lathe([(0.0168, z), (0.0176, z + 0.0012), (0.0176, z + 0.0022), (0.0168, z + 0.0034)], 24), "thread_red", surf="rope", grad=False, sharp=80)
    m.add(cyl(0.022, 0.022, 0.006, segs=32, bevel=0.0015, seg=3, loc=(0, 0, 0.038)), "wood_light", surf="wood", sharp=60)
    m.add(tube([(0.0176, 0, 0.02), (0.026, -0.01, 0.012), (0.031, -0.03, 0.004)], radius=0.0009, segs=6), "thread_red", grad=False, sharp=80)
    z0 = 0.044
    rings = 34
    prof = []
    for i in range(rings + 1):
        t = i / rings
        if t < 0.22:                                          # band
            r, z = 0.0134 - 0.0006 * (t / 0.22) ** 2, 0.0065 * t / 0.22
        else:
            u = (t - 0.22) / 0.78
            a = u * math.pi / 2
            r, z = 0.0128 * math.cos(a) ** 0.85, 0.0065 + 0.0215 * math.sin(a)
        prof.append((max(r, 0.0), z))
    prof = [(0.0, 0.0), (0.0128, 0.0)] + prof[1:-1] + [(0.0, 0.0285)]
    th = lathe(prof, 48)
    for v in th.verts:                                        # dimples pressed into the dome (not the band)
        r = math.hypot(v.co.x, v.co.y)
        if v.co.z > 0.0085 and r > 0.001:
            a = math.atan2(v.co.y, v.co.x)
            d = (0.5 - 0.5 * math.cos(a * 16)) * (0.5 - 0.5 * math.cos((v.co.z - 0.0085) / 0.0034 * 2 * math.pi))
            k = 1.0 - 0.06 * d
            v.co.x *= k; v.co.y *= k
            v.co.z -= 0.0003 * d
    m.add(xf(th, rot=(8, 0, 0), loc=(0, 0, z0)), "steel_hi", mat="metal", surf="metal_soft", sharp=85)
    for sx in (-1, 1):                                        # engraved daisy on the band, both sides
        c = (sx * 0.0137, 0.0, 0.0038)
        for k in range(6):
            a = 2 * math.pi * k / 6
            pet = sphere(0.0012, 10, 6, loc=(c[0], c[1] + math.cos(a) * 0.0021, c[2] + math.sin(a) * 0.0021), scale=(0.35, 1, 0.7), rot=(math.degrees(a), 0, 0))
            m.add(xf(pet, rot=(8, 0, 0), loc=(0, 0, z0)), "iron", mat="metal", grad=False, sharp=85)
        m.add(xf(sphere(0.0009, 10, 6, loc=c, scale=(0.4, 1, 1)), rot=(8, 0, 0), loc=(0, 0, z0)), "gold", mat="metal", grad=False, sharp=85)
    m.xform(scale=1.6)
    return centre(m)


def lost_rowans_rule():
    """Rowan's folding rule: four boxwood leaves (wood grain, softly bevelled) with turned brass joints and tips, half unfolded
    into a zig-zag, inked tick marks, ~15 cm."""
    m = Model("lost_rowans_rule")
    Ls, W, T = 0.07, 0.02, 0.005
    x, y = 0.0, 0.0
    ang = [35, -50, 55, -40]
    pts = [(x, y)]
    for k, a in enumerate(ang):
        r = math.radians(a)
        cx, cy = x + math.sin(r) * Ls / 2, y + math.cos(r) * Ls / 2
        m.add(box(W, Ls, T, bevel=0.0012, seg=3, loc=(cx, cy, k * T * 0.95), rot=(0, 0, -a)), "wood_light", surf="wood", sharp=60)
        for j in range(1, 12):
            tl = 0.006 if j % 4 else 0.01
            t = -Ls / 2 + j * Ls / 12
            px, py = cx + math.sin(r) * t, cy + math.cos(r) * t
            ox, oy = math.cos(r) * (W / 2 - tl / 2), -math.sin(r) * (W / 2 - tl / 2)
            m.add(box(tl, 0.0007, 0.0006, loc=(px + ox, py + oy, k * T * 0.95 + T / 2 + 0.0002), rot=(0, 0, -a)), "ink", grad=False)
        x, y = x + math.sin(r) * Ls, y + math.cos(r) * Ls
        pts.append((x, y))
    for k, (px, py) in enumerate(pts):
        z = (k - 1) * T * 0.95 - T * 0.05 if k else -T / 2
        m.add(cyl(W * 0.55, W * 0.55, T * 2.1, segs=28, bevel=0.0012, seg=3, loc=(px, py, z)), "brass", mat="metal", surf="metal", sharp=70)
        m.add(sphere(0.0026, 12, 8, loc=(px, py, z + T * 2.15), scale=(1, 1, 0.45)), "gold_dark", mat="metal", grad=False, sharp=85)
    return centre(m)


def lost_orrins_spectacles():
    """Orrin's spectacles case, open: a rounded clamshell in soft dark leather (well bevelled), purple velvet lining, a brass
    hinge and clasp, round brass reading glasses with glass lenses folded inside, ~13 cm."""
    m = Model("lost_orrins_spectacles")
    L, W, H = 0.13, 0.05, 0.018
    m.add(box(W, L, H, bevel=0.014, seg=5, base=True), "boot_leather", surf="leather", sharp=70)
    m.add(box(W - 0.008, L - 0.008, 0.003, bevel=0.0018, seg=3, loc=(0, 0, H - 0.002)), "cloth_purple", surf="smooth", sharp=70)   # velvet
    lid = box(W, L, H * 0.8, bevel=0.012, seg=5)
    xf(lid, loc=(W / 2, 0, 0))
    xf(lid, rot=(0, -100, 0), loc=(-W / 2, 0, H))
    m.add(lid, "boot_leather", surf="leather", sharp=70)
    lin_ = box(0.003, L - 0.008, W - 0.008, bevel=0.0014, seg=3)
    xf(lin_, loc=(-W / 2 + 0.0045 + 0.0055, 0, H + W / 2 - 0.004))
    m.add(lin_, "cloth_purple", surf="smooth", sharp=70)
    m.add(cyl(0.0025, 0.0025, L * 0.8, segs=16, loc=(-W / 2, -L * 0.4, H), rot=(-90, 0, 0)), "brass", mat="metal", surf="metal", grad=False, sharp=80)
    m.add(box(0.008, 0.012, 0.004, bevel=0.0012, seg=3, loc=(W / 2, 0, H - 0.003)), "brass", mat="metal", surf="metal", grad=False, sharp=70)
    zg = H + 0.003
    for sy in (-1, 1):
        c = (0.004, sy * 0.024, zg)
        ring = [(c[0] + math.cos(2 * math.pi * k / 28) * 0.017, c[1] + math.sin(2 * math.pi * k / 28) * 0.017, zg) for k in range(29)]
        m.add(tube(ring, radius=0.0013, segs=8, closed_ends=False), "brass", mat="metal", surf="metal", grad=False, sharp=85)
        lens = lathe([(0.0, -0.0006), (0.016, -0.0004), (0.0165, 0.0), (0.016, 0.0004), (0.0, 0.0008)], 28, loc=(c[0], c[1], zg))
        m.add(lens, "glass", mat="glass", surf="smooth", grad=False, sharp=85)
        m.add(tube([(c[0] - 0.012, c[1] + sy * 0.012, zg), (c[0] - 0.014, c[1] + sy * 0.03, zg + 0.001), (c[0] - 0.02, c[1] + sy * 0.034, zg + 0.002)],
                   radius=0.0009, segs=6), "brass", mat="metal", grad=False, sharp=85)
    m.add(tube([(0.01, -0.007, zg), (0.013, 0, zg + 0.003), (0.01, 0.007, zg)], radius=0.001, segs=6), "brass", mat="metal", grad=False, sharp=85)
    return centre(m)


def lost_marigolds_tankard():
    """The Snug Lantern's pewter house tankard ~12 cm: finely turned (40 sides), soft pewter shine with darker wear in the
    recesses and polished rims, a dent, a hinged lid with a ball thumb-lift, a smooth C handle, a brass lantern stamp."""
    m = Model("lost_marigolds_tankard")
    prof = [(0.0, 0.0), (0.035, 0.0), (0.0385, 0.002), (0.0392, 0.006), (0.0385, 0.011), (0.036, 0.015), (0.0345, 0.02), (0.034, 0.088),
            (0.0352, 0.096), (0.0362, 0.101), (0.0362, 0.1045), (0.034, 0.105), (0.032, 0.103), (0.031, 0.02), (0.0, 0.02)]
    t = lathe(prof, 40)
    for v in t.verts:
        d = (Vector((v.co.x, v.co.y, v.co.z)) - Vector((0.03, -0.02, 0.06))).length
        if d < 0.024 and math.hypot(v.co.x, v.co.y) > 0.032:
            f = 1.0 - 0.08 * (1.0 - d / 0.024) ** 1.5
            v.co.x *= f; v.co.y *= f
    pew, pew_dark, pew_hi = _rgb("#a9b0b5"), _rgb("#6f777e"), _rgb("#d8dde0")

    def wear(co):
        r = math.hypot(co.x, co.y)
        z = co.z
        c = list(pew)
        if z < 0.016 or z > 0.098:                          # rims rubbed bright
            c = [pew_hi[i] * 0.8 + c[i] * 0.2 for i in range(3)]
        if 0.016 < z < 0.024 or 0.084 < z < 0.094:          # recesses darker
            c = [pew_dark[i] * 0.7 + c[i] * 0.3 for i in range(3)]
        n = 0.94 + 0.06 * math.sin(co.x * 400 + co.z * 230) * math.sin(co.y * 310)
        return tuple(x * n for x in c)
    m.add(t, "iron", mat="metal", surf="metal_soft", sharp=80, paint=wear)
    for z in (0.03, 0.078):
        m.add(lathe([(0.0342, z), (0.0362, z + 0.0018), (0.0366, z + 0.0035), (0.0362, z + 0.0052), (0.0342, z + 0.007)], 40), "iron", mat="metal",
              surf="metal_soft", grad=False, sharp=80, paint=lambda co: pew_dark)
    lid = lathe([(0.0, 0.009), (0.012, 0.0088), (0.024, 0.0075), (0.033, 0.004), (0.0375, 0.0012), (0.0378, 0.0), (0.0, 0.0)], 40)
    xf(lid, loc=(0.0, 0.038, 0.0))
    xf(lid, rot=(-12, 0, 0), loc=(0, -0.038, 0.105))
    m.add(lid, "iron", mat="metal", surf="metal_soft", sharp=80, paint=wear)
    m.add(sphere(0.006, 16, 10, loc=(0, -0.042, 0.116), scale=(1.4, 0.8, 1)), "iron", mat="metal", grad=False, sharp=85, paint=lambda co: pew_hi)
    m.add(cyl(0.0042, 0.0042, 0.017, segs=16, bevel=0.0008, seg=2, loc=(-0.0085, -0.04, 0.106), rot=(0, 90, 0)), "iron", mat="metal", grad=False, sharp=70)
    hp = []
    for k in range(17):
        tt = k / 16
        a = math.pi * (0.5 - tt)
        hp.append((0, -0.035 - 0.026 * math.cos(a) - 0.004 * math.sin(tt * math.pi), 0.057 + 0.034 * math.sin(a)))
    hp.append((0, -0.0405, 0.019))
    m.add(tube(hp, segs=12, radii=[0.0055 + 0.0012 * math.sin(math.pi * k / 17) for k in range(18)]), "iron", mat="metal", surf="metal_soft", sharp=85, paint=wear)
    for sx in (-1, 1):                                      # brass lantern stamp
        m.add(box(0.002, 0.014, 0.018, bevel=0.0008, seg=3, loc=(sx * 0.0345, 0, 0.055)), "brass", mat="metal", surf="metal", grad=False, sharp=70)
        m.add(box(0.0024, 0.008, 0.009, bevel=0.0005, seg=2, loc=(sx * 0.0348, 0, 0.055)), "glow_warm", mat="gloss", grad=False, sharp=70)
        m.add(sphere(0.0025, 12, 8, loc=(sx * 0.0345, 0, 0.066), scale=(0.6, 1, 0.8)), "brass", mat="metal", grad=False, sharp=85)
    return centre(m)


def lost_maples_tin():
    """Maple's recipe tin ~14 cm: painted tin (glossy cream body, teal lid and band, rolled edges), a cream label hand-lettered
    in ink ("Recipes" as a flowing script stroke) with a wheat sprig, a brass clasp, a card corner peeking out and a soft
    flour dusting (thin drifts and fine specks, not confetti)."""
    m = Model("lost_maples_tin")
    L, W, H = 0.14, 0.09, 0.07
    m.add(box(W, L, H * 0.8, bevel=0.009, seg=4, base=True), "plank_paint", mat="gloss", surf="smooth", sharp=70)
    m.add(box(W + 0.004, L + 0.004, H * 0.24, bevel=0.009, seg=4, base=True, loc=(0, 0, H * 0.78)), "teal_paint", mat="gloss", surf="smooth", sharp=70)
    m.add(box(W + 0.0015, L + 0.0015, 0.012, bevel=0.003, seg=3, base=True, loc=(0, 0, 0.018)), "teal_paint", mat="gloss", grad=False, sharp=70)
    for sx in (-1, 1):
        m.add(box(0.0016, 0.072, 0.028, bevel=0.0007, seg=2, loc=(sx * (W / 2 + 0.0004), 0, 0.044)), "tag_cream", surf="paper", sharp=70)
        x = sx * (W / 2 + 0.0014)
        # hand-lettered script: one flowing ink stroke of loops along the label, plus an underline flourish
        pts = []
        for k in range(60):
            u = k / 59
            yy = -0.026 + 0.046 * u
            zz = 0.048 + 0.0045 * math.sin(u * 2 * math.pi * 5.5) * (1.0 if u < 0.9 else 0.3) + 0.002 * math.sin(u * 23)
            yy += 0.0022 * math.cos(u * 2 * math.pi * 5.5)
            pts.append((x, yy * sx, zz))
        m.add(tube(pts, radius=0.00045, segs=5, closed_ends=True), "ink", grad=False, sharp=80)
        m.add(tube([(x, (-0.026 + 0.05 * u) * sx, 0.0385 + 0.0015 * math.sin(u * 3.0)) for u in [k / 20 for k in range(21)]], radius=0.0004, segs=5), "ink", grad=False, sharp=80)
        xs = sx * (W / 2 + 0.0018)
        m.add(tube([(xs, 0.024 * sx, 0.034), (xs, 0.027 * sx, 0.044), (xs, 0.031 * sx, 0.054)], radius=0.0007, segs=6), "wheat_stalk", grad=False, sharp=80)
        for k in range(5):
            m.add(sphere(0.0022, 10, 6, loc=(xs, (0.027 + k * 0.0009) * sx, 0.044 + k * 0.0022), scale=(0.5, 0.7, 1.3)), "wheat", grad=False, sharp=85)
    m.add(box(0.012, 0.006, 0.02, bevel=0.0018, seg=3, loc=(0, -L / 2 - 0.003, H * 0.8)), "brass", mat="metal", surf="metal", grad=False, sharp=70)
    m.add(box(0.05, 0.002, 0.012, bevel=0.0006, seg=2, loc=(0.012, L / 2 + 0.0015, H * 0.8 - 0.004), rot=(0, 6, 0)), "paper", surf="paper", sharp=70)
    rnd = random.Random(12)
    top = H * 0.78 + H * 0.24
    for k in range(3):                                       # thin soft drifts of flour on the lid: low domes with feathered edges
        cx_, cy_ = rnd.uniform(-W / 3.5, W / 3.5), rnd.uniform(-L / 3.5, L / 3.5)
        d = lathe([(0.0, 0.0), (0.013, 0.0), (0.011, 0.00025), (0.007, 0.0006), (0.0, 0.0008)], 32, loc=(cx_, cy_, top + 0.0002),
                  scale=(rnd.uniform(0.9, 1.5), rnd.uniform(0.7, 1.1), 1))
        for v in d.verts:
            a = math.atan2(v.co.y - cy_, v.co.x - cx_)
            f = 1.0 + 0.12 * math.sin(a * 3 + k) + 0.05 * math.sin(a * 5 + 2 * k)
            v.co.x = cx_ + (v.co.x - cx_) * f
            v.co.y = cy_ + (v.co.y - cy_) * f
        m.add(d, "cloth_cream", surf="smooth", grad=False, sharp=89)
    for k in range(30):                                      # fine specks
        m.add(sphere(rnd.uniform(0.0005, 0.001), 6, 3, loc=(rnd.uniform(-W / 2.3, W / 2.3), rnd.uniform(-L / 2.3, L / 2.3), top + 0.0003), scale=(1, 1, 0.3)),
              "cloth_cream", surf="smooth", grad=False, sharp=85)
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
