"""Hearthvale mount concepts v2 (AD round 74 notes). Design only. Same API as mounts.py: builder -> (Mount, info)."""
import math, random
from mathutils import Vector
from mount_lib import Mount, hexc, mix, smooth01, xf, lathe, ball, egg, tube, flat_leaf, saddle
from v2lib import lock, lock_col, curl, hoof_leg, paw_leg, lidded_eye, nostril, stitched, place

BRASS = "#C79B43"


def _grad(top, bot, z0, z1):
    a, b = hexc(top), hexc(bot)
    return lambda co, n: mix(b, a, smooth01((co.z - z0) / max(1e-6, z1 - z0)))


def _bell(c, group, at, r=0.045):
    c.add(group, lathe([(0, -r * 1.4), (r * 1.25, -r * 1.4), (r, -r * 0.6), (r * 0.75, r * 0.3), (r * 0.3, r * 0.8), (0, r * 0.9)], 14, loc=at), BRASS, mat="metal")
    c.add(group, ball(r * 0.3, loc=(at[0], at[1], at[2] - r * 1.5)), "#8C6A3A", mat="metal")


def _flower(c, group, at, col, r=0.026):
    for k in range(5):
        a = k * 2 * math.pi / 5
        c.add(group, ball(r, loc=(at[0] + 0.012 * math.cos(a), at[1] + r * 1.1 * math.cos(a), at[2] + r * 1.1 * math.sin(a)), scale=(0.6, 1, 1)), col, mat="soft")
    c.add(group, ball(r * 0.7, loc=(at[0] + 0.01, at[1], at[2])), "#E6B84A")


# =====================================================================================  BRAMBLEHOOF v2
def bramblehoof():
    c = Mount("bramblehoof")
    coat, coat_d, point, mealy, mane_d, mane_l = "#D49A58", "#A86A38", "#5E3A24", "#E2BE92", "#4A2A1A", "#8A5A36"

    def body_col(co, n):
        base = mix(hexc(coat_d), hexc(coat), smooth01((co.z - 0.85) / 0.55))
        base = mix(base, hexc("#E8C9A0"), smooth01((0.88 - co.z) / 0.1) * 0.55)
        if abs(co.x) < 0.04 + 0.015 * math.sin(co.y * 9) and co.z > 1.42:
            base = mix(base, hexc(point), 0.7)          # dun dorsal stripe
        return base
    c.add("Body", egg(0.35, 0.64, 0.37, loc=(0, -0.02, 1.13), fat_bottom=0.06), body_col)
    c.add("Body", egg(0.34, 0.36, 0.39, loc=(0, 0.44, 1.12), fat_front=0.1), body_col)
    c.add("Body", egg(0.37, 0.38, 0.38, loc=(0, -0.5, 1.17)), body_col)
    # arched neck with a crest
    c.node("Neck", (0, 0.55, 1.28))
    nc = lambda co, n: mix(hexc(coat_d), hexc(coat), smooth01((co.z - 1.15) / 0.55))
    c.add("Neck", tube([(0, 0.5, 1.2), (0, 0.68, 1.52), (0, 0.84, 1.78), (0, 0.98, 1.9)], [0.28, 0.22, 0.17, 0.14], segs=16, smooth=4), nc)
    c.add("Neck", tube([(0, 0.5, 1.48), (0, 0.66, 1.72), (0, 0.82, 1.9), (0, 0.95, 1.98)], [0.1, 0.11, 0.09, 0.06], segs=12, smooth=4), nc)   # crest
    # refined head: skull, cheek, wedge face, soft mealy muzzle (no flat disc)
    c.node("Head", (0, 0.97, 1.95), parent="Neck")

    def head_col(co, n):
        t = smooth01((co.y - 1.16) / 0.16)
        base = mix(hexc(coat), hexc(mealy), t)
        return mix(base, hexc("#8C6450"), smooth01((co.y - 1.34) / 0.05) * 0.6)
    c.add("Head", egg(0.15, 0.15, 0.15, loc=(0, 1.02, 1.93)), head_col)
    for s in (-1, 1):
        c.add("Head", egg(0.075, 0.12, 0.11, loc=(s * 0.08, 1.04, 1.82), rot=(-30, 0, 0)), head_col)
    c.add("Head", tube([(0, 1.05, 1.9), (0, 1.2, 1.78), (0, 1.31, 1.68)], [0.13, 0.11, 0.095], segs=16, smooth=3), head_col)
    c.add("Head", egg(0.1, 0.09, 0.085, loc=(0, 1.32, 1.65)), head_col)
    c.add("Head", egg(0.05, 0.1, 0.05, loc=(0, 1.13, 1.93), rot=(-38, 0, 0)), "#FFF4E2")            # star / blaze
    for s in (-1, 1):
        lidded_eye(c, "Head", (s * 0.122, 1.06, 1.93), 0.048, (s * 1.0, 0.55, 0.05), coat, lid_cover=0.28)
        nostril(c, "Head", (s * 0.048, 1.39, 1.64), (s * 0.45, 1.0, -0.1), 0.022)
    c.add("Head", tube([(-0.05, 1.33, 1.585), (0, 1.375, 1.575), (0.05, 1.33, 1.585)], [0.007] * 3, segs=6, smooth=3), "#6A4434", mat="soft")
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.07 * s, 0.98, 2.05)
        c.node(nm, pv, parent="Head")
        e = flat_leaf(0.15, 0.08, thick=0.035, segs=6, curl=0.025)
        xf(e, rot=(-15, s * 15, 0))
        xf(e, loc=pv)
        c.add(nm, e, coat)
    # mane: 7 big locks falling to the right, 3 small to the left, a full forelock; flowers braided in
    rnd = random.Random(4)
    for i in range(8):
        t = i / 7.0
        st = Vector((0.05, 0.5, 1.62)).lerp(Vector((0.05, 0.93, 2.0)), t)
        ln = 0.5 - 0.14 * t + rnd.uniform(-0.03, 0.03)
        c.add("Neck", lock(st, Vector((0.75, 0.15 + 0.15 * t, -0.65)), Vector((0.35, 0, -1)), ln, 0.15, flat=0.55, curl=0.14, side_curl=0.02),
              lock_col(st, ln, mane_d, mane_l))
    for i in range(4):
        t = 0.1 + i * 0.27
        st = Vector((-0.04, 0.5, 1.62)).lerp(Vector((-0.04, 0.93, 2.0)), t)
        c.add("Neck", lock(st, Vector((-0.8, 0.2, -0.6)), Vector((-0.35, 0, -1)), 0.26, 0.1, flat=0.55, curl=0.08), lock_col(st, 0.26, mane_d, mane_l))
    for k in range(4):
        st = Vector(((k - 1.5) * 0.03, 1.0, 2.04))
        c.add("Head", lock(st, Vector(((k - 1.5) * 0.25, 1.0, -0.55)), Vector((0, 1, 0.3)), 0.22, 0.075, flat=0.55, curl=0.05), lock_col(st, 0.2, mane_d, mane_l))
    for (y, z, col) in ((0.62, 1.46, "#F1A6B9"), (0.74, 1.62, "#FFF4E2"), (0.86, 1.75, "#C9B6D8")):
        _flower(c, "Neck", (0.2, y, z), col)
    # legs: jointed, darker points, feathered fetlocks, shaped hooves
    lc = _grad(coat, point, 0.35, 0.8)
    for nm, x, y, back in (("LegFL", -0.2, 0.48, False), ("LegFR", 0.2, 0.48, False), ("LegBL", -0.21, -0.54, True), ("LegBR", 0.21, -0.54, True)):
        sz = (0.19, 0.15, 0.09, 0.062, 0.078, 0.088) if back else (0.165, 0.13, 0.085, 0.06, 0.075, 0.086)
        hoof_leg(c, nm, (x, y, 1.1 if not back else 1.15), y, back, sz, coat, lc, feather=("#E6C9A0", "#FFF6E8"))
    c.node("Tail", (0, -0.86, 1.38))
    for k in range(7):
        a = (k - 3) * 0.1
        st = Vector((a * 0.4, -0.86, 1.38 - abs(k - 3) * 0.02))
        ln = 0.78 - abs(k - 3) * 0.07
        c.add("Tail", lock(st, Vector((a, -0.45, -1)), Vector((a, -1, 0.2)), ln, 0.13, flat=0.6, curl=0.1), lock_col(st, ln, mane_d, mane_l))
    # tack: stitched leather, brass, teal blanket, bell on the breast collar
    leather = stitched("#7A4A2B")
    seat = saddle(c, "Body", (0, 0.06, 1.49), 0.4, 0.36, leather=leather, body_rx=0.35, drop=0.62)
    c.add("Body", tube([(-0.3, 0.3, 1.36), (-0.25, 0.68, 1.2), (0, 0.8, 1.1), (0.25, 0.68, 1.2), (0.3, 0.3, 1.36)], [0.022] * 5, segs=6, smooth=3), leather, mat="wood")
    _bell(c, "Body", (0, 0.84, 1.02))
    for pts in ([(-0.12, 1.33, 1.62), (0, 1.38, 1.71), (0.12, 1.33, 1.62)], [(-0.135, 1.12, 1.72), (-0.15, 1.0, 1.95), (0, 0.98, 2.03), (0.15, 1.0, 1.95), (0.135, 1.12, 1.72)],
                [(-0.13, 1.02, 2.0), (0, 1.07, 2.02), (0.13, 1.02, 2.0)]):
        c.add("Head", tube(pts, [0.013] * len(pts), segs=6, smooth=3), leather, mat="wood")
    for s in (-1, 1):
        c.add("Head", lathe([(0.028, -0.008), (0.034, 0), (0.028, 0.008)], 10, loc=(s * 0.12, 1.33, 1.6), rot=(0, 90, 0)), BRASS, mat="metal")
        c.add("Body", tube([(s * 0.13, 1.33, 1.6), (s * 0.2, 1.05, 1.5), (s * 0.15, 0.55, 1.55), (s * 0.08, 0.4, 1.6)], [0.011] * 4, segs=6, smooth=3), leather, mat="wood")
    return c, {"name": "Bramblehoof", "withers": 1.48, "seat": seat, "pose": "ride"}


# =====================================================================================  CLOUDFLEECE v2
def cloudfleece():
    c = Mount("cloudfleece")
    cream, butter, shade, face, face_l = "#FBF2DE", "#EBD29E", "#CDB48A", "#55423D", "#7C655C"
    cx, cy_, cz, rx, ry, rz = 0, 0, 0.92, 0.44, 0.62, 0.4
    c.add("Body", egg(rx, ry, rz, loc=(cx, cy_, cz)), shade)
    seat_at = Vector((0, 0.0, cz + rz - 0.07))
    rnd = random.Random(9)
    n = 150
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(n):
        yv = 1 - (i + 0.5) / n * 2
        rr = math.sqrt(1 - yv * yv)
        th = golden * i
        d = Vector((math.cos(th) * rr, yv, math.sin(th) * rr))
        p = Vector((d.x * rx, d.y * ry, d.z * rz)) + Vector((cx, cy_, cz))
        if p.z < 0.6:
            continue
        if abs(p.x) < 0.26 and abs(p.y) < 0.3 and p.z > cz + 0.2:
            continue      # saddle sinks into the fleece here
        nrm = Vector((d.x / rx, d.y / ry, d.z / rz)).normalized()
        size = rnd.uniform(0.1, 0.13)
        top = smooth01((p.z - 0.65) / 0.6)
        col = lambda co, nn, p=p, top=top: mix(mix(hexc(shade), hexc(butter), 0.5 + 0.5 * top),
                                              hexc(cream), smooth01(((co - p).length) / 0.09) * (0.5 + 0.5 * top))
        c.add("Body", curl(p + nrm * 0.01, nrm, size, turns=rnd.uniform(0.8, 1.1), thick=0.58), col)
    # head: velvet face (no plush disc), friendly lidded eye
    c.node("Head", (0, 0.58, 1.12))
    fc = lambda co, n: mix(hexc(face), hexc(face_l), smooth01((co.y - 0.86) / 0.1))
    c.add("Head", egg(0.15, 0.17, 0.16, loc=(0, 0.72, 1.16), rot=(-30, 0, 0)), fc)
    c.add("Head", tube([(0, 0.76, 1.14), (0, 0.88, 1.03), (0, 0.95, 0.98)], [0.12, 0.095, 0.075], segs=14, smooth=3), fc)
    for s in (-1, 1):
        lidded_eye(c, "Head", (s * 0.11, 0.78, 1.2), 0.04, (s * 1.0, 0.5, 0.05), face, lid_cover=0.3)
        nostril(c, "Head", (s * 0.032, 0.995, 0.99), (s * 0.5, 1, 0), 0.018, col="#2E2226")
    c.add("Head", tube([(-0.035, 0.97, 0.94), (0, 0.995, 0.935), (0.035, 0.97, 0.94)], [0.006] * 3, segs=6, smooth=3), "#2E2226", mat="soft")
    for k in range(9):
        a = k * 2 * math.pi / 9
        p = Vector((0.07 * math.cos(a), 0.68 + 0.05 * math.sin(a), 1.32))
        c.add("Head", curl(p, Vector((math.cos(a) * 0.3, math.sin(a) * 0.3, 1)), 0.07, thick=0.55), cream)
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.15 * s, 0.69, 1.24)
        c.node(nm, pv, parent="Head")
        e = flat_leaf(0.13, 0.07, thick=0.025, segs=6)
        xf(e, rot=(0, s * 100, 0))
        xf(e, loc=pv)
        c.add(nm, e, face)
    # chunky ridged spiral horns
    for s in (-1, 1):
        pts, rad = [], []
        for k in range(30):
            t = k / 29.0
            a = t * 2.3 * math.pi
            r = 0.16 * (1 - 0.48 * t)
            pts.append((s * (0.13 + 0.13 * t), 0.66 - r * math.sin(a), 1.47 - r * (1 - math.cos(a)) * 0.92))
            rad.append((0.078 * (1 - 0.72 * t) + 0.012) * (1 + 0.07 * math.sin(k * 2.3)))
        c.add("Head", tube(pts, rad, segs=14), lambda co, n: mix(hexc("#E3CDA6"), hexc("#A8906C"), 0.45 * (0.5 + 0.5 * math.sin((co.y + co.z) * 95))), mat="horn")
    lc = _grad(face_l, face, 0.1, 0.4)
    for nm, x, y, back in (("LegFL", -0.21, 0.36, False), ("LegFR", 0.21, 0.36, False), ("LegBL", -0.22, -0.36, True), ("LegBR", 0.22, -0.36, True)):
        up, lo = hoof_leg(c, nm, (x, y, 0.66), y, back, (0.14, 0.12, 0.08, 0.065, 0.07, 0.075), shade, lc, hoof_col="#2E2226")
        for k in range(8):   # woolly cuffs
            a = 2 * math.pi * k / 8
            d = Vector((math.cos(a), math.sin(a), 0.3))
            c.add(up, curl(Vector((x, y, 0.5)) + Vector((d.x, d.y, 0)) * 0.11, d, 0.07, thick=0.55), lambda co, n: mix(hexc(butter), hexc(cream), 0.6))
    c.node("Tail", (0, -0.6, 1.0))
    for k in range(5):
        c.add("Tail", curl(Vector((0.05 * (k - 2), -0.66, 1.0 + 0.04 * (k % 2))), Vector((0, -1, 0.3)), 0.08, thick=0.55), cream)
    seat = saddle(c, "Body", tuple(seat_at), 0.36, 0.3, blanket="#C9707A", trim="#F2D38A", leather=stitched("#7A4A2B"), body_rx=0.46, drop=0.36)
    c.add("Head", tube([(-0.14, 0.62, 1.0), (0, 0.7, 0.93), (0.14, 0.62, 1.0)], [0.02] * 3, segs=6, smooth=3), "#3E6FB6", mat="cloth")
    _bell(c, "Head", (0, 0.72, 0.89), 0.035)
    return c, {"name": "Cloudfleece Ram", "withers": 1.22, "seat": seat, "pose": "ride_wide"}


# =====================================================================================  SETTWICK v2
def settwick():
    c = Mount("settwick")
    grey_d, grey, silver, white, black, belly_c = "#55505C", "#8E8A96", "#D8D4DC", "#F6F0E4", "#26222B", "#3C3742"
    body_col = lambda co, n: mix(hexc(belly_c), mix(hexc(grey_d), hexc(grey), smooth01((co.z - 0.55) / 0.3)), smooth01((co.z - 0.32) / 0.2))
    c.add("Body", egg(0.43, 0.95, 0.3, loc=(0, -0.08, 0.6), fat_bottom=0.12), body_col)
    c.add("Body", egg(0.42, 0.45, 0.31, loc=(0, -0.68, 0.6)), body_col)
    c.add("Body", egg(0.39, 0.38, 0.3, loc=(0, 0.48, 0.58)), body_col)
    rnd = random.Random(5)
    for i in range(220):   # coarse grizzled fur: locks sweeping back, dark roots, silver tips
        y = rnd.uniform(-1.05, 0.7)
        a = rnd.uniform(-1.25, 1.25)
        st = Vector((0.4 * math.sin(a), y, 0.6 + 0.28 * math.cos(a)))
        if st.z < 0.5 or (abs(st.x) < 0.28 and -0.45 < y < 0.15):
            continue
        out = Vector((math.sin(a), 0, math.cos(a)))
        ln = rnd.uniform(0.13, 0.2)
        c.add("Body", lock(st - out * 0.02, Vector((rnd.uniform(-0.15, 0.15), -1, 0)) + out * 0.1, out, ln, 0.042, flat=0.6, curl=-0.01, ring=6), lock_col(st, ln, grey_d, silver))
    # neck + small wedge head with the bold mask (white blaze, two black stripes nose -> eyes -> back over the head)
    c.node("Head", (0, 0.72, 0.64))

    def mask(co, n):
        y = co.y
        ax = abs(co.x)
        w_lo = 0.03 + 0.03 * smooth01((1.2 - y) / 0.5)
        w_hi = w_lo + 0.075 + 0.05 * smooth01((1.2 - y) / 0.5)
        if co.z < 0.56 + 0.06 * smooth01((y - 0.8) / 0.4) and ax > 0.04:
            return hexc(belly_c)
        if w_lo < ax < w_hi:
            return hexc(black)
        return hexc(white)
    c.add("Head", egg(0.2, 0.2, 0.15, loc=(0, 0.78, 0.66)), mask)              # neck/back of head (stripes run on)
    c.add("Head", egg(0.15, 0.17, 0.12, loc=(0, 0.95, 0.66)), mask)
    c.add("Head", tube([(0, 0.98, 0.65), (0, 1.1, 0.62), (0, 1.2, 0.585)], [0.115, 0.08, 0.05], segs=14, smooth=3), mask)
    c.add("Head", egg(0.042, 0.032, 0.032, loc=(0, 1.235, 0.578)), black, mat="gloss")
    for s in (-1, 1):
        lidded_eye(c, "Head", (s * 0.07, 1.05, 0.69), 0.021, (s * 1.0, 0.8, 0.15), black, lid_cover=0.25)
        c.add("Head", egg(0.045, 0.02, 0.045, loc=(s * 0.14, 0.86, 0.76), rot=(0, s * 25, 0)), white)                 # tiny round ears
        c.add("Head", egg(0.03, 0.012, 0.03, loc=(s * 0.143, 0.872, 0.762), rot=(0, s * 25, 0)), "#3C3742", mat="soft")
    c.add("Head", tube([(-0.03, 1.19, 0.548), (0, 1.2, 0.543), (0.03, 1.19, 0.548)], [0.005] * 3, segs=6, smooth=3), black, mat="soft")
    lc = _grad(grey_d, black, 0.15, 0.4)
    for nm, x, y in (("LegFL", -0.3, 0.5), ("LegFR", 0.3, 0.5), ("LegBL", -0.31, -0.78), ("LegBR", 0.31, -0.78)):
        paw_leg(c, nm, (x, y, 0.5), y + 0.06, (0.16, 0.12, 0.11, 0.115), grey_d, lc, claw="#EEE4D0")
    c.node("Tail", (0, -1.05, 0.68))
    for k in range(4):
        st = Vector((0.03 * (k - 1.5), -1.05, 0.68))
        c.add("Tail", lock(st, Vector((0.1 * (k - 1.5), -1, -0.2)), Vector((0, 0, 1)), 0.18, 0.05, curl=0.02), lock_col(st, 0.18, grey, silver))
    seat = saddle(c, "Body", (0, -0.16, 0.93), 0.4, 0.36, blanket="#6E8B4A", trim="#F2D38A", leather=stitched("#7A4A2B"), body_rx=0.44, drop=0.42)
    c.add("Body", egg(0.26, 0.24, 0.07, loc=(0, -0.18, 1.02)), "#C9707A", mat="cloth")       # cushion seat
    for s in (-1, 1):
        c.add("Body", egg(0.1, 0.17, 0.14, loc=(s * 0.5, -0.55, 0.72)), "#9C6A3E", mat="wood")
        c.add("Body", egg(0.105, 0.17, 0.05, loc=(s * 0.51, -0.55, 0.82)), stitched("#7A4A2B"), mat="wood")
        c.add("Body", ball(0.02, loc=(s * 0.6, -0.55, 0.76)), BRASS, mat="metal")
    seat = seat + Vector((0, 0, 0.04))
    return c, {"name": "Settwick Badger", "withers": 0.93, "seat": seat, "pose": "ride_low"}


# =====================================================================================  HEARTHOX v2
def hearthox():
    import mounts as V1
    c = Mount("hearthox")
    coat, coat_d, coat_l, cream, fringe_d, fringe_l = "#B0643A", "#6E3A22", "#C98A5C", "#F0DFBE", "#6A3820", "#B8764A"
    body_col = lambda co, n: mix(mix(hexc(coat_d), hexc(coat), smooth01((co.z - 0.65) / 0.7)), hexc(coat_l), smooth01((co.z - 1.5) / 0.3) * 0.4)
    c.add("Body", egg(0.52, 0.52, 0.6, loc=(0, 0.42, 1.12), fat_bottom=0.05), body_col)        # deep chest
    c.add("Body", egg(0.5, 0.82, 0.5, loc=(0, -0.15, 1.15)), body_col)
    c.add("Body", egg(0.47, 0.42, 0.47, loc=(0, -0.78, 1.17)), body_col)
    c.add("Body", egg(0.33, 0.36, 0.26, loc=(0, 0.38, 1.66)), body_col)                        # hump
    c.add("Body", egg(0.08, 0.3, 0.2, loc=(0, 0.76, 0.9)), body_col)                           # dewlap
    c.add("Body", tube([(0, 0.55, 1.32), (0, 0.85, 1.32), (0, 1.0, 1.28)], [0.34, 0.3, 0.26], segs=16, smooth=3), body_col)   # short thick neck
    rnd = random.Random(7)
    for i in range(34):   # shaggy shoulder/belly fringe locks
        y = rnd.uniform(-0.6, 0.7)
        s = rnd.choice((-1, 1))
        st = Vector((s * rnd.uniform(0.3, 0.42), y, rnd.uniform(0.72, 0.85)))
        ln = rnd.uniform(0.16, 0.26)
        c.add("Body", lock(st, Vector((s * 0.2, 0, -1)), Vector((s, 0, 0)), ln, 0.06, curl=0.03), lock_col(st, ln, fringe_d, fringe_l))
    c.node("Head", (0, 0.98, 1.3))
    hc = lambda co, n: mix(hexc(coat), hexc("#DDBB96"), smooth01((co.y - 1.24) / 0.12))
    c.add("Head", egg(0.25, 0.26, 0.25, loc=(0, 1.1, 1.28), rot=(-25, 0, 0)), hc)
    c.add("Head", egg(0.2, 0.16, 0.15, loc=(0, 1.34, 1.06), rot=(-25, 0, 0)), hc)
    c.add("Head", tube([(0, 1.14, 1.24), (0, 1.3, 1.1)], [0.2, 0.18], segs=14), hc)
    for s in (-1, 1):
        lidded_eye(c, "Head", (s * 0.19, 1.16, 1.32), 0.05, (s * 1.0, 0.55, 0.05), coat, lid_cover=0.35)
        nostril(c, "Head", (s * 0.075, 1.47, 1.05), (s * 0.4, 1, -0.2), 0.03)
        c.add("Head", egg(0.15, 0.05, 0.07, loc=(s * 0.31, 1.02, 1.36), rot=(0, 0, s * 12)), coat)          # ears
        pts, rad = [], []
        for k in range(16):    # horns: out, then forward and up
            t = k / 15.0
            pts.append((s * (0.2 + 0.36 * math.sin(t * 1.5)), 1.05 + 0.32 * t * t, 1.45 + 0.34 * t * t))
            rad.append((0.085 * (1 - 0.72 * t) + 0.012) * (1 + 0.06 * math.sin(k * 2.1)))
        c.add("Head", tube(pts, rad, segs=12, smooth=2), lambda co, n: mix(hexc(cream), hexc("#7A5A3A"), smooth01((co.z - 1.7) / 0.1)), mat="horn")
    for k in range(9):   # shaggy fringe over the eyes
        x = (k - 4) * 0.045
        st = Vector((x, 1.12, 1.52))
        c.add("Head", lock(st, Vector((x * 0.8, 1.0, -0.8)), Vector((0, 1, 0.4)), 0.24, 0.06, curl=0.05), lock_col(st, 0.24, fringe_d, fringe_l))
    c.add("Body", tube([(-0.26, 0.8, 1.1), (0, 1.02, 0.92), (0.26, 0.8, 1.1)], [0.02] * 3, segs=6, smooth=3), "#D9483B", mat="cloth")
    _bell(c, "Body", (0, 1.04, 0.86), 0.06)
    lc = _grad(coat_d, "#3E2618", 0.2, 0.6)
    for nm, x, y, back in (("LegFL", -0.3, 0.48, False), ("LegFR", 0.3, 0.48, False), ("LegBL", -0.3, -0.8, True), ("LegBR", 0.3, -0.8, True)):
        hoof_leg(c, nm, (x, y, 1.05), y, back, (0.22, 0.18, 0.12, 0.09, 0.1, 0.12), coat, lc, hoof_col="#3A2A22")
    c.node("Tail", (0, -1.18, 1.38))
    c.add("Tail", tube([(0, -1.18, 1.38), (0, -1.26, 1.05), (0, -1.24, 0.75)], [0.045, 0.035, 0.03], segs=8, smooth=3), coat)
    c.add("Tail", lock(Vector((0, -1.24, 0.78)), Vector((0, -0.1, -1)), Vector((0, -1, 0)), 0.22, 0.07, curl=0.03), lock_col(Vector((0, -1.24, 0.78)), 0.22, fringe_d, fringe_l))
    # yoke resting ON the neck in front of the hump, with bows under the neck; shafts from the yoke ends
    c.add("Body", tube([(-0.72, 0.84, 1.56), (-0.3, 0.84, 1.66), (0, 0.84, 1.69), (0.3, 0.84, 1.66), (0.72, 0.84, 1.56)], [0.07, 0.075, 0.08, 0.075, 0.07], segs=12, smooth=3), "#3E7E86", mat="wood")
    for s in (-1, 1):
        c.add("Body", tube([(s * 0.36, 0.84, 1.64), (s * 0.4, 0.86, 1.3), (s * 0.2, 0.88, 1.04), (0, 0.88, 1.0)], [0.025] * 4, segs=8, smooth=3), "#7A4A2B", mat="wood")
        c.add("Body", ball(0.055, loc=(s * 0.74, 0.84, 1.56)), BRASS, mat="metal")
        c.add("Body", tube([(s * 0.74, 0.8, 1.54), (s * 0.78, -0.2, 1.24), (s * 0.82, -1.45, 1.02)], [0.04, 0.04, 0.045], segs=8, smooth=3), "#7A4A2B", mat="wood")
    # cart (as v1, moved back a little, plus button-tufted cushions and a woven back)
    _cart(c, cy=-2.45)
    by = -2.45 + 0.45
    seats = [Vector((-0.37, by, 1.17)), Vector((0.37, by, 1.17))]
    return c, {"name": "Hearthox & Willow Cart", "withers": 1.62, "seats": seats, "pose": "bench"}


def _cart(c, cy):
    wood, wood_d, trim, cush = "#D3A262", "#7A4A2B", "#3E7E86", "#C9707A"
    c.node("Cart", (0, cy + 1.0, 0.95))
    c.add("Cart", egg(0.82, 0.95, 0.09, loc=(0, cy, 0.78)), wood, mat="wood")
    for k in range(5):
        z = 0.86 + k * 0.085
        wc = "#C7A057" if k % 2 else "#B98A48"
        for s in (-1, 1):
            c.add("Cart", tube([(s * 0.84, cy + 0.9, z), (s * 0.86, cy, z + 0.02), (s * 0.84, cy - 0.9, z)], [0.04] * 3, segs=8, smooth=3), wc, mat="wood")
        c.add("Cart", tube([(-0.84, cy - 0.92, z), (0, cy - 0.97, z), (0.84, cy - 0.92, z)], [0.04] * 3, segs=8, smooth=3), wc, mat="wood")
    for s in (-1, 1):
        c.add("Cart", tube([(s * 0.86, cy - 0.95, 1.24), (s * 0.86, cy + 0.92, 1.24)], [0.045, 0.045], segs=8), trim, mat="wood")
    c.node("WheelL", (-1.0, cy - 0.15, 0.58), parent="Cart")
    c.node("WheelR", (1.0, cy - 0.15, 0.58), parent="Cart")
    for s, wn in ((-1, "WheelL"), (1, "WheelR")):
        x = s * 1.0
        c.add(wn, lathe([(0.5, -0.05), (0.56, -0.05), (0.58, 0), (0.56, 0.05), (0.5, 0.05), (0.49, 0)], 28, loc=(x, cy - 0.15, 0.58), rot=(0, 90, 0)), trim, mat="wood")
        c.add(wn, ball(0.1, loc=(x, cy - 0.15, 0.58), scale=(0.9, 1, 1)), BRASS, mat="metal")
        for k in range(8):
            a = k * math.pi / 4
            c.add(wn, tube([(x, cy - 0.15, 0.58), (x, cy - 0.15 + 0.5 * math.cos(a), 0.58 + 0.5 * math.sin(a))], [0.025, 0.02], segs=6, cap=False), wood_d, mat="wood")
    by = cy + 0.45
    c.add("Cart", egg(0.78, 0.22, 0.06, loc=(0, by, 1.05)), wood, mat="wood")
    for s in (-1, 1):
        c.add("Cart", egg(0.32, 0.2, 0.07, loc=(s * 0.37, by, 1.12)), cush, mat="cloth")
        for bx in (-0.12, 0.0, 0.12):     # button tufts
            c.add("Cart", ball(0.014, loc=(s * 0.37 + bx, by, 1.19)), "#7C4C78", mat="soft")
    # woven wicker backrest: a frame with crossing withies
    bz0, bz1, byk = 1.12, 1.6, by - 0.27
    c.add("Cart", tube([(-0.8, byk, bz0), (-0.8, byk - 0.06, bz1), (0.8, byk - 0.06, bz1), (0.8, byk, bz0)], [0.035] * 4, segs=8), trim, mat="wood")
    for k in range(9):
        x = -0.72 + k * 0.18
        c.add("Cart", tube([(x, byk - 0.02, bz0 + 0.02), (x + 0.09, byk - 0.05, bz1 - 0.03)], [0.016, 0.016], segs=6), "#C7A057", mat="wood")
        c.add("Cart", tube([(x + 0.09, byk - 0.025, bz0 + 0.02), (x, byk - 0.055, bz1 - 0.03)], [0.016, 0.016], segs=6), "#B98A48", mat="wood")
    c.add("Cart", egg(0.7, 0.18, 0.04, loc=(0, cy + 0.98, 0.84)), wood_d, mat="wood")
    c.add("Cart", tube([(0.8, by - 0.25, 1.2), (0.82, by - 0.25, 2.25), (0.95, by - 0.1, 2.4), (1.02, by + 0.05, 2.32)], [0.025] * 4, segs=8, smooth=3), "#3F434D", mat="metal")
    c.add("Cart", lathe([(0, 0), (0.07, 0.0), (0.09, 0.08), (0.07, 0.18), (0.03, 0.22), (0, 0.24)], 10, loc=(1.02, by + 0.05, 2.05)), "#FFC46B", mat="glow")
    c.add("Cart", egg(0.6, 0.15, 0.1, loc=(0, cy - 0.92, 1.36)), "#7A4A2B", mat="wood")
    rnd = random.Random(3)
    for k in range(9):
        c.add("Cart", ball(0.045, loc=(-0.5 + k * 0.125, cy - 0.92 + rnd.uniform(-0.05, 0.05), 1.46)), rnd.choice(["#F1A6B9", "#FFF4E2", "#C9B6D8", "#F2D38A"]), mat="soft")


ALL = {"bramblehoof": bramblehoof, "hearthox": hearthox, "cloudfleece": cloudfleece, "settwick": settwick}
