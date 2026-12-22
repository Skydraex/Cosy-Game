"""Bugs: butterfly, beetle, dragonfly, ladybug, firefly, moth. Oversized & cute for readability
(~0.3-0.5 wide). Head toward Blender +Y (Godot -Z), origin at base centre.
Wings are separate meshes `WingL` (+X side... see README) / `WingR`, each with its origin on the hinge,
so code can flap them by rotating around the body's long axis (Godot local Z)."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from hvlib import *

# Godot +X == Blender +X. Creature faces -Z in Godot, so its LEFT side is at -X.
LEFT, RIGHT = -1, 1


def eyes(m, y, z, r, sep, col="eye"):
    for sx in (-1, 1):
        m.add(sphere(r, 18, 12, loc=(sx * sep, y, z)), col, mat="gloss", grad=False)
        m.add(sphere(r * 0.3, 6, 4, loc=(sx * sep + sx * r * 0.2, y + r * 0.75, z + r * 0.35)), "eye_hi", grad=False)


def antennae(m, base_y, z, length, sep=0.03, col="bug_leg", knob=True, feathery=False):
    if col == "bug_black":
        col = "bug_leg"
    for sx in (-1, 1):
        pts = [(sx * sep, base_y, z), (sx * (sep + length * 0.12), base_y + length * 0.25, z + length * 0.35),
               (sx * (sep + length * 0.25), base_y + length * 0.45, z + length * 0.6), (sx * (sep + length * 0.38), base_y + length * 0.6, z + length * 0.76),
               (sx * (sep + length * 0.5), base_y + length * 0.7, z + length * 0.85)]
        m.add(tube(pts, radii=[0.0045, 0.0038, 0.0032, 0.0027, 0.0024], segs=8), col, sharp=80)      # tapered, half the old thickness
        if knob:
            m.add(sphere(0.011, 14, 9, loc=pts[-1], scale=(1, 1.3, 1)), col, mat="gloss")
        if feathery:
            m.add(leaf(length * 0.7, length * 0.35, 0.006, 3, bend=0, fold=0.0, rot=(60, 0, -sx * 25), loc=pts[0]), "moth_body")


def legs(m, z, y0, spread, n=3, col="bug_leg", r=0.008):
    """Tapered, jointed legs: thick at the hip, a knee, fine at the foot (dark brown, not black rods)."""
    if col == "bug_black":
        col = "bug_leg"
    r = r * 0.5
    for i in range(n):
        y = y0 + (i - 1) * spread
        for sx in (-1, 1):
            hip, knee, foot = (sx * 0.02, y, z), (sx * 0.07, y + (i - 1) * 0.015, z + 0.02), (sx * 0.1, y + (i - 1) * 0.03, 0.0)
            mid1 = tuple((hip[k] + knee[k]) / 2 for k in range(3))
            mid2 = tuple((knee[k] * 0.45 + foot[k] * 0.55) for k in range(3))
            m.add(tube([hip, mid1, knee, mid2, foot], radii=[r * 1.6, r * 1.3, r * 1.1, r * 0.75, r * 0.45], segs=8), col, sharp=80)
            m.add(sphere(r * 1.15, 10, 6, loc=knee), col, grad=False)


def wing_pair(m, shape_pts, col, hinge, tilt=10, thick=0.005, mat="matte", extra=None, scale=1.0):
    """shape_pts in 2D (x outward, y forward) for the RIGHT wing; mirrored for the left."""
    for side, g in ((RIGHT, "WingR"), (LEFT, "WingL")):
        sm = list(shape_pts)
        for _ in range(3):     # Chaikin corner cutting: real rounded wing lobes instead of an angular polygon (root corner kept)
            nxt = [sm[0]]
            for i in range(len(sm) - 1):
                a, b = sm[i], sm[i + 1]
                nxt.append((a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25))
                nxt.append((a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75))
            nxt.append(sm[-1])
            sm = nxt
        pts = [(side * x * scale, y * scale) for x, y in sm]
        if side < 0:
            pts = list(reversed(pts))
        w = flat_shape(pts, thick, rot=(0, -side * tilt, 0), loc=(side * hinge[0], hinge[1], hinge[2]))
        m.add(w, col, mat=mat, group=g, grad=False, surf="wing")   # always the painted wing texture (starsteel would pick hammered metal cells)
        if extra:
            for (cx, cy, r, c) in extra:
                # soft painted-looking spot: a thin dome barely proud of the wing, white dots softened to a pale tint
                r = r * 0.8
                c = "wing_dot" if c == "white" else c
                d = sphere(r * scale, 18, 10, scale=(1, 1, 0.12 * thick / max(r * scale, 1e-4) * 6), rot=(0, -side * tilt, 0))
                xf(d, loc=(side * hinge[0] + side * cx * scale * math.cos(math.radians(tilt)), hinge[1] + cy * scale,
                           hinge[2] + cx * scale * math.sin(math.radians(tilt)) - thick * 0.3))
                m.add(d, c, group=g, grad=False)
        m.pivot(g, (side * hinge[0], hinge[1], hinge[2]))


def segmented_body(m, y0, y1, r, col, z, n=3, taper=0.6):
    for k in range(n):
        t = k / max(1, n - 1)
        y = y0 + (y1 - y0) * t
        rr = r * (1 - (1 - taper) * t)
        m.add(sphere(rr, 18, 12, loc=(0, y, z), scale=(1, 1.1, 1)), col)


def butterfly(name="butterfly", wing="wing_blue", spots=("white", "white", "black"), body="bug_black", glow=False):
    m = Model(name)
    z = 0.12
    m.add(cyl(0.03, 0.015, 0.22, segs=16, rot=(90, 0, 0), loc=(0, 0.05, z)), "bug_black")  # abdomen pointing back
    m.add(sphere(0.035, 18, 12, loc=(0, 0.06, z)), "bug_black")
    m.add(sphere(0.04, 18, 12, loc=(0, 0.11, z + 0.01)), "bug_black")
    eyes(m, 0.13, z + 0.025, 0.018, 0.028)
    antennae(m, 0.13, z + 0.04, 0.12)
    shape = [(0, 0.02), (0.08, 0.13), (0.2, 0.2), (0.27, 0.16), (0.24, 0.06), (0.12, 0.0), (0.2, -0.06), (0.21, -0.15), (0.14, -0.2), (0.06, -0.15), (0, -0.04)]
    wing_pair(m, shape, wing, (0.025, 0.05, z + 0.01), tilt=25, mat="shine" if glow else "matte",
              extra=[(0.2, 0.15, 0.03, spots[0]), (0.15, -0.13, 0.025, spots[1]), (0.12, 0.08, 0.035, spots[2])])
    if glow:  # glowing star sparkles on the wing tips
        for side, g in ((RIGHT, "WingR"), (LEFT, "WingL")):
            st = lathe([(0, -0.03), (0.022, 0), (0, 0.03)], 4)
            xf(st, rot=(90, 0, 0), loc=(side * 0.27, 0.2, z + 0.13))
            m.add(st, "starglow", mat="glow", group=g, grad=False, smooth=False)
    legs(m, z - 0.02, 0.07, 0.03)
    return m


def moth():
    m = Model("moth")
    z = 0.1
    segmented_body(m, 0.08, -0.1, 0.05, "moth_body", z, 3, 0.7)
    m.add(sphere(0.045, 18, 12, loc=(0, 0.12, z + 0.01)), "moth_body")
    m.add(sphere(0.055, 18, 12, loc=(0, 0.1, z - 0.005), scale=(1.1, 0.6, 0.9)), "white")  # fluffy collar
    eyes(m, 0.155, z + 0.02, 0.02, 0.03)
    antennae(m, 0.14, z + 0.04, 0.1, knob=False, feathery=True)
    shape = [(0, 0.05), (0.12, 0.13), (0.27, 0.1), (0.26, -0.02), (0.18, -0.08), (0.17, -0.16), (0.08, -0.17), (0, -0.06)]
    wing_pair(m, shape, "wing_moth", (0.04, 0.03, z + 0.03), tilt=8,
              extra=[(0.17, 0.04, 0.035, "mush_brown"), (0.17, 0.04, 0.017, "ink"), (0.11, -0.11, 0.025, "burlap_dark")])
    legs(m, z - 0.03, 0.03, 0.04, col="burlap_dark")
    return m


def beetle(name="beetle", shell="beetle_green", thorax="beetle_green", spot="beetle_shell", gold=False):
    m = Model(name)
    z = 0.08
    # body under shell
    m.add(sphere(0.1, 18, 12, loc=(0, -0.02, z), scale=(0.8, 1.2, 0.55)), "bug_black")
    m.add(sphere(0.06, 18, 12, loc=(0, 0.13, z + 0.01), scale=(1.15, 0.9, 0.75)), thorax, mat="gloss")  # thorax
    m.add(sphere(0.04, 18, 12, loc=(0, 0.19, z)), "bug_black")
    # horn
    m.add(tube([(0, 0.21, z + 0.01), (0, 0.27, z + 0.06), (0, 0.27, z + 0.13)], radii=[0.025, 0.016, 0.004], segs=6), "bug_black")
    eyes(m, 0.205, z + 0.02, 0.016, 0.03)
    antennae(m, 0.2, z + 0.02, 0.07, sep=0.03)
    # elytra (wing cases) as WingL/WingR, hinge along the top centre front
    for side, g in ((RIGHT, "WingR"), (LEFT, "WingL")):
        sh = sphere(0.11, 12, 7, scale=(0.9, 1.3, 0.72))
        sh = split_keep(sh, lambda c: c.z > -0.01 and side * c.x > -0.002)
        xf(sh, loc=(side * 0.003, -0.03, z + 0.01))
        m.add(sh, shell, mat="shine" if gold else "gloss", group=g)
        m.add(xf(sphere(0.02, 6, 4, scale=(1, 1.6, 0.5)), loc=(side * 0.05, -0.02, z + 0.085)), spot, mat="shine" if gold else "gloss", group=g)
        if gold:
            m.add(xf(sphere(0.012, 6, 4), loc=(side * 0.04, 0.04, z + 0.08)), "gold_hi", mat="metal", group=g)
            m.add(xf(sphere(0.012, 6, 4), loc=(side * 0.055, -0.08, z + 0.07)), "gold_hi", mat="metal", group=g)
        m.pivot(g, (side * 0.004, 0.08, z + 0.06))
    legs(m, z - 0.02, 0.02, 0.07)
    return m


def split_keep(bm, pred):
    """Keep only faces whose centre satisfies pred (in place)."""
    dele = [f for f in bm.faces if not pred(f.calc_center_median())]
    bmesh.ops.delete(bm, geom=dele, context="FACES_ONLY")
    # close the cut with a cap: solidify gives the shell some thickness
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.008)
    return bm


def ladybug():
    m = Model("ladybug")
    z = 0.065
    m.add(sphere(0.1, 18, 12, loc=(0, 0, z), scale=(1, 1.15, 0.55)), "bug_black")
    m.add(sphere(0.055, 18, 12, loc=(0, 0.11, z + 0.005), scale=(1.1, 0.8, 0.8)), "bug_black")
    for sx in (-1, 1):
        m.add(sphere(0.02, 6, 4, loc=(sx * 0.035, 0.145, z + 0.025)), "white", grad=False)
    eyes(m, 0.155, z + 0.01, 0.013, 0.022)
    antennae(m, 0.15, z + 0.03, 0.05, sep=0.02)
    rnd = random.Random(2)
    for side, g in ((RIGHT, "WingR"), (LEFT, "WingL")):
        sh = sphere(0.115, 12, 7, scale=(1.0, 1.1, 0.75))
        sh = split_keep(sh, lambda c: c.z > -0.005 and side * c.x > 0.0)
        xf(sh, loc=(side * 0.003, -0.01, z + 0.01))
        m.add(sh, "ladybug", mat="gloss", group=g)
        for (sx, sy, r) in ((0.05, 0.03, 0.022), (0.07, -0.04, 0.02), (0.03, -0.08, 0.016)):
            px, py = side * sx, sy
            pz = z + 0.01 + 0.0862 * math.sqrt(max(0.0, 1 - (px / 0.115) ** 2 - ((py + 0.01) / 0.1265) ** 2))
            nrm = Vector((px / 0.115 ** 2, (py + 0.01) / 0.1265 ** 2, (pz - z - 0.01) / 0.0862 ** 2)).normalized()
            d = cyl(r, r, 0.008, segs=16)
            q = Vector((0, 0, 1)).rotation_difference(nrm)
            bmesh.ops.transform(d, matrix=q.to_matrix().to_4x4(), verts=d.verts)
            xf(d, loc=(px, py, pz + 0.002))
            m.add(d, "bug_black", group=g, grad=False)
        m.pivot(g, (side * 0.003, 0.09, z + 0.06))
    legs(m, z - 0.02, 0.01, 0.05, r=0.007)
    return m


def dragonfly():
    m = Model("dragonfly")
    z = 0.1
    # long segmented abdomen toward -Y
    for k in range(7):
        m.add(sphere(0.025 - k * 0.0015, 18, 12, loc=(0, -0.02 - k * 0.045, z + 0.005 * k), scale=(1, 1.4, 1)), "dragonfly" if k % 2 == 0 else "beetle_shell", mat="gloss")
    m.add(sphere(0.045, 18, 12, loc=(0, 0.04, z), scale=(1, 1.2, 1)), "dragonfly", mat="gloss")
    m.add(sphere(0.038, 18, 12, loc=(0, 0.1, z + 0.005)), "dragonfly")
    eyes(m, 0.115, z + 0.02, 0.028, 0.03, col="beetle_shell")
    shape_f = [(0, 0.015), (0.1, 0.03), (0.3, 0.025), (0.33, 0.0), (0.3, -0.025), (0.1, -0.025), (0, -0.01)]
    for side, g in ((RIGHT, "WingR"), (LEFT, "WingL")):
        for dy, sc in ((0.035, 1.0), (-0.02, 0.9)):
            pts = [(side * x * sc, y + dy) for x, y in shape_f]
            if side < 0:
                pts = list(reversed(pts))
            w = flat_shape(pts, 0.006, rot=(0, -side * 6, (side * (8 if dy > 0 else -8))), loc=(side * 0.03, 0.04, z + 0.03))
            m.add(w, "wing_clear", mat="gloss", group=g, grad=False)
        m.pivot(g, (side * 0.03, 0.04, z + 0.03))
    legs(m, z - 0.03, 0.05, 0.025, r=0.006)
    return m


def firefly():
    m = Model("firefly")
    z = 0.09
    m.add(sphere(0.04, 18, 12, loc=(0, 0.06, z + 0.01), scale=(1, 1, 0.9)), "firefly_body")
    m.add(sphere(0.035, 18, 12, loc=(0, 0.11, z + 0.01)), "cloth_red")
    eyes(m, 0.13, z + 0.025, 0.017, 0.026)
    antennae(m, 0.125, z + 0.04, 0.08, sep=0.02, col="firefly_body")
    # glowing lantern abdomen
    m.add(sphere(0.055, 18, 12, loc=(0, -0.02, z - 0.005), scale=(1, 1.35, 0.9)), "glow_green", mat="glow")
    m.add(cyl(0.05, 0.05, 0.015, segs=10, rot=(90, 0, 0), loc=(0, 0.03, z)), "firefly_body")
    shape = [(0, 0.02), (0.08, 0.03), (0.15, 0.0), (0.16, -0.06), (0.1, -0.1), (0.02, -0.05)]
    wing_pair(m, shape, "wing_clear", (0.02, 0.06, z + 0.04), tilt=15, mat="gloss")
    legs(m, z - 0.03, 0.06, 0.025, col="firefly_body", r=0.006)
    return m


BUGS = {"jewel_beetle": lambda: beetle("jewel_beetle", "jewel_teal", "jewel_violet", "jewel_violet", gold=True),
        "starwing": lambda: butterfly("starwing", "starsteel", ("starglow", "star_blue", "starglow"), "jewel_violet", glow=True),
"butterfly": butterfly, "beetle": beetle, "dragonfly": dragonfly, "ladybug": ladybug, "firefly": firefly, "moth": moth}

if __name__ == "__main__":
    for k, fn in BUGS.items():
        export(fn().xform(scale=1.6), "bugs/" + k)
