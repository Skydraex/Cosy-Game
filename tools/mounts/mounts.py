"""Hearthvale mount concepts (design only). Each builder returns (Mount, info) where info has the seat point(s),
withers height and rider pose. All original Hearthvale designs."""
import math, random
from mathutils import Vector
from mount_lib import Mount, hexc, mix, smooth01, xf, lathe, ball, egg, tube, flat_leaf, patch, disc, eyes, leg, saddle


def _grad(top, bot, z0, z1):
    a, b = hexc(top), hexc(bot)
    return lambda co, n: mix(b, a, smooth01((co.z - z0) / max(1e-6, z1 - z0)))


# =====================================================================================  1. BRAMBLEHOOF (base mount)
def bramblehoof():
    """Sturdy valley pony: honey-dun coat, chocolate points, cream muzzle, feathered fetlocks, flower-braided mane."""
    c = Mount("bramblehoof")
    coat, coat_d, point, cream, mane = "#D29A5C", "#A86E3E", "#6B4128", "#F3E2C4", "#5A3522"

    def body_col(co, n):
        base = mix(hexc(coat_d), hexc(coat), smooth01((co.z - 0.78) / 0.55))
        base = mix(base, hexc(cream), smooth01((0.80 - co.z) / 0.08) * 0.6)
        if abs(co.x) < 0.035 and co.z > 1.36:
            base = mix(base, hexc(point), 0.65)     # dun dorsal stripe
        return base
    c.add("Body", egg(0.34, 0.62, 0.35, loc=(0, -0.02, 1.06), fat_bottom=0.05), body_col)
    c.add("Body", egg(0.33, 0.34, 0.36, loc=(0, 0.42, 1.05), fat_front=0.1), body_col)
    c.add("Body", egg(0.35, 0.36, 0.37, loc=(0, -0.47, 1.1)), body_col)
    c.node("Neck", (0, 0.55, 1.22))
    c.add("Neck", tube([(0, 0.52, 1.16), (0, 0.72, 1.45), (0, 0.86, 1.7)], [0.28, 0.22, 0.17], segs=16, smooth=4),
          lambda co, n: mix(hexc(coat_d), hexc(coat), smooth01((co.z - 1.1) / 0.5)))
    c.node("Head", (0, 0.88, 1.72), parent="Neck")
    c.add("Head", egg(0.17, 0.21, 0.18, loc=(0, 0.97, 1.72), rot=(-28, 0, 0)), coat)
    c.add("Head", egg(0.14, 0.16, 0.13, loc=(0, 1.15, 1.57), rot=(-35, 0, 0)), cream)
    for s in (-1, 1):
        c.add("Head", ball(0.022, loc=(s * 0.06, 1.265, 1.56), scale=(1, 0.6, 1.3)), "#5b3a30", mat="gloss")
    c.add("Head", patch(0.06, (0, 1.06, 1.81), (0, 0.9, 1.6), flat=0.25), "#FFF4E2")                      # blaze
    eyes(c, "Head", 0.135, 1.0, 1.77, 0.052)
    for s in (-1, 1):
        c.add("Head", patch(0.035, (s * 0.135, 1.05, 1.66), (0, 0.95, 1.66), flat=0.25), "#E9A08F", mat="soft")
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.075 * s, 0.9, 1.86)
        c.node(nm, pv, parent="Head")
        e = flat_leaf(0.16, 0.085, thick=0.035, segs=6, curl=0.02)
        xf(e, rot=(-10, s * 18, 0))
        xf(e, loc=pv)
        c.add(nm, e, coat)
    rnd = random.Random(4)
    manec = lambda co, n: mix(hexc(mane), hexc("#8A5A3A"), smooth01((co.z - 1.3) / 0.7) * 0.5)
    for i in range(9):
        t = i / 8.0
        p = Vector((0, 0.52, 1.42)).lerp(Vector((0, 0.86, 1.86)), t)
        for s in (-1, 1):
            lk = egg(0.06, 0.07, 0.14, loc=(s * 0.07, p.y - 0.03, p.z - 0.05), rot=(-25 + rnd.uniform(-8, 8), s * (28 + rnd.uniform(-6, 6)), 0))
            c.add("Neck", lk, manec)
    c.add("Head", egg(0.07, 0.06, 0.12, loc=(0, 0.98, 1.86), rot=(-50, 0, 0)), mane)                          # forelock
    for (y, z, col) in ((0.62, 1.58, "#F1A6B9"), (0.73, 1.71, "#FFF4E2"), (0.81, 1.8, "#F2D38A")):
        for k in range(5):
            a = k * 2 * math.pi / 5
            c.add("Neck", ball(0.022, loc=(0.12, y + 0.025 * math.cos(a), z + 0.025 * math.sin(a))), col, mat="soft")
        c.add("Neck", ball(0.016, loc=(0.13, y, z)), "#E6B84A")
    lc = _grad(coat, point, 0.35, 0.95)
    for nm, x, y, back in (("LegFL", -0.2, 0.47, False), ("LegFR", 0.2, 0.47, False), ("LegBL", -0.21, -0.5, True), ("LegBR", 0.21, -0.5, True)):
        hip = (x, y, 1.05)
        knee = (x, y + (-0.08 if back else 0.02), 0.52)
        up, lo = leg(c, nm, hip, knee, (x, y, 0.13), 0.2 if back else 0.17, 0.105, 0.088, coat, lc, back)
        c.add(lo, egg(0.13, 0.13, 0.11, loc=(x, y - 0.01, 0.16)), lambda co, n: mix(hexc("#FFF4E2"), hexc(cream), smooth01((co.z - 0.1) / 0.1)))
        c.add(lo, lathe([(0, 0), (0.1, 0.0), (0.105, 0.03), (0.09, 0.08), (0, 0.08)], 14, loc=(x, y + 0.01, 0.0)), "#3F2C25", mat="horn")
    c.node("Tail", (0, -0.8, 1.3))
    c.add("Tail", tube([(0, -0.8, 1.3), (0, -0.95, 1.15), (0, -1.0, 0.85), (0, -0.97, 0.62)], [0.07, 0.12, 0.11, 0.04], segs=12, smooth=4), mane)
    seat = saddle(c, "Body", (0, 0.05, 1.4), 0.4, 0.36, body_rx=0.34, drop=0.6)
    c.add("Head", tube([(-0.12, 1.12, 1.52), (0, 1.2, 1.66), (0.12, 1.12, 1.52)], [0.012] * 3, segs=6), "#7A4A2B", mat="wood")
    c.add("Head", tube([(-0.13, 1.1, 1.62), (-0.14, 0.95, 1.8), (0, 0.9, 1.88), (0.14, 0.95, 1.8), (0.13, 1.1, 1.62)], [0.012] * 5, segs=6, smooth=3), "#7A4A2B", mat="wood")
    for s in (-1, 1):
        c.add("Head", lathe([(0.03, -0.008), (0.035, 0), (0.03, 0.008)], 10, loc=(s * 0.13, 1.12, 1.52), rot=(0, 90, 0)), "#C79B43", mat="metal")
    for s_ in (-1, 1):
        c.add("Body", tube([(s_ * 0.14, 1.12, 1.52), (s_ * 0.2, 0.85, 1.45), (s_ * 0.16, 0.45, 1.5), (s_ * 0.1, 0.32, 1.56)], [0.011] * 4, segs=6, smooth=3), "#7A4A2B", mat="wood")
    return c, {"name": "Bramblehoof", "withers": 1.40, "seat": seat, "pose": "ride"}


# =====================================================================================  2. HEARTHOX & WILLOW CART (co-op)
def hearthox():
    """Shaggy russet ox with cream forward-curling horns, under a painted yoke, pulling a two-seat willow cart."""
    c = Mount("hearthox")
    coat, coat_d, cream, fringe = "#B5683E", "#7E4428", "#F0DFBE", "#8F4E2E"

    def body_col(co, n):
        base = mix(hexc(coat_d), hexc(coat), smooth01((co.z - 0.7) / 0.75))
        return mix(base, hexc("#C98A5C"), smooth01((0.72 - co.z) / 0.1) * 0.5)
    c.add("Body", egg(0.5, 0.82, 0.46, loc=(0, 0, 1.08), fat_bottom=0.08), body_col)
    c.add("Body", egg(0.5, 0.46, 0.55, loc=(0, 0.5, 1.12), fat_front=0.05), body_col)
    c.add("Body", egg(0.36, 0.3, 0.2, loc=(0, 0.42, 1.56)), body_col)
    c.add("Body", egg(0.46, 0.42, 0.44, loc=(0, -0.62, 1.1)), body_col)
    rnd = random.Random(7)
    for i in range(18):
        y = rnd.uniform(-0.7, 0.6)
        s = rnd.choice((-1, 1))
        z = rnd.uniform(0.78, 1.15)
        c.add("Body", egg(0.035, 0.16, 0.13, loc=(s * (0.455 - 0.12 * abs(y) ** 2), y, z), rot=(rnd.uniform(-10, 10), s * 8, 0)),
              lambda co, n: mix(hexc(coat_d), hexc(fringe), smooth01((co.z - 0.6) / 0.6)))
    c.node("Head", (0, 0.88, 1.25))
    c.add("Head", egg(0.25, 0.3, 0.26, loc=(0, 1.05, 1.2), rot=(-20, 0, 0)), coat)
    c.add("Head", egg(0.2, 0.17, 0.16, loc=(0, 1.3, 1.02), rot=(-25, 0, 0)), "#E8C9A2")
    for s in (-1, 1):
        c.add("Head", ball(0.028, loc=(s * 0.08, 1.43, 1.0), scale=(1, 0.6, 1.2)), "#4a3028", mat="gloss")
    eyes(c, "Head", 0.19, 1.15, 1.27, 0.05, yaw=35)
    for k in range(7):
        x = -0.15 + k * 0.05
        c.add("Head", egg(0.045, 0.05, 0.12, loc=(x, 1.2, 1.4), rot=(-60, x * 60, 0)), fringe)
    for s in (-1, 1):
        pts = [(s * 0.2, 1.05, 1.42), (s * 0.42, 1.05, 1.47), (s * 0.55, 1.12, 1.6), (s * 0.52, 1.26, 1.72)]
        c.add("Head", tube(pts, [0.07, 0.06, 0.045, 0.02], segs=12, smooth=4),
              lambda co, n: mix(hexc(cream), hexc("#8C6A48"), smooth01((co.z - 1.6) / 0.14)), mat="horn")
        c.add("Head", egg(0.14, 0.05, 0.07, loc=(s * 0.3, 1.0, 1.32), rot=(0, 0, s * 10)), coat)
    c.add("Body", egg(0.12, 0.25, 0.2, loc=(0, 0.78, 0.82)), coat)
    c.add("Body", tube([(-0.28, 0.78, 1.05), (0, 0.98, 0.86), (0.28, 0.78, 1.05)], [0.02] * 3, segs=6, smooth=3), "#D9483B", mat="cloth")
    c.add("Body", lathe([(0, -0.07), (0.07, -0.07), (0.055, 0.0), (0.03, 0.04), (0, 0.05)], 12, loc=(0, 1.0, 0.76)), "#C79B43", mat="metal")
    for nm, x, y, back in (("LegFL", -0.3, 0.5, False), ("LegFR", 0.3, 0.5, False), ("LegBL", -0.3, -0.62, True), ("LegBR", 0.3, -0.62, True)):
        hip = (x, y, 1.0)
        knee = (x, y + (-0.06 if back else 0.02), 0.5)
        up, lo = leg(c, nm, hip, knee, (x, y, 0.1), 0.19, 0.12, 0.1, coat, _grad(coat_d, "#4E2F1E", 0.2, 0.6), back)
        c.add(lo, lathe([(0, 0), (0.12, 0.0), (0.12, 0.04), (0.1, 0.1), (0, 0.1)], 14, loc=(x, y + 0.01, 0.0)), "#3F2C25", mat="horn")
    c.node("Tail", (0, -1.02, 1.32))
    c.add("Tail", tube([(0, -1.02, 1.32), (0, -1.1, 1.0), (0, -1.08, 0.72)], [0.04, 0.035, 0.03], segs=8, smooth=3), coat)
    c.add("Tail", egg(0.07, 0.06, 0.13, loc=(0, -1.08, 0.64)), fringe)
    c.add("Body", tube([(-0.62, 0.62, 1.48), (0, 0.6, 1.66), (0.62, 0.62, 1.48)], [0.07, 0.08, 0.07], segs=12, smooth=3), "#3E7E86", mat="wood")
    for s in (-1, 1):
        c.add("Body", tube([(s * 0.5, 0.65, 1.5), (s * 0.52, 0.66, 1.1)], [0.025, 0.025], segs=8), "#7A4A2B", mat="wood")
        c.add("Body", ball(0.05, loc=(s * 0.66, 0.62, 1.48)), "#C79B43", mat="metal")
    # the cart: its own group so a gait test can trail it
    wood, wood_d, trim, cush = "#D3A262", "#7A4A2B", "#3E7E86", "#C9707A"
    cy = -2.25
    c.node("Cart", (0, cy + 1.0, 0.95))
    for s in (-1, 1):
        c.add("Body", tube([(s * 0.62, 0.55, 1.42), (s * 0.7, -0.4, 1.18), (s * 0.8, -1.25, 1.0)], [0.035, 0.035, 0.04], segs=8, smooth=3), wood_d, mat="wood")
    c.add("Cart", egg(0.82, 0.95, 0.09, loc=(0, cy, 0.78)), wood, mat="wood")
    for k in range(4):
        z = 0.86 + k * 0.1
        wc = "#C7A057" if k % 2 else "#B98A48"
        for s in (-1, 1):
            c.add("Cart", tube([(s * 0.84, cy + 0.9, z), (s * 0.86, cy, z + 0.02), (s * 0.84, cy - 0.9, z)], [0.04] * 3, segs=8, smooth=3), wc, mat="wood")
        c.add("Cart", tube([(-0.84, cy - 0.92, z), (0, cy - 0.97, z), (0.84, cy - 0.92, z)], [0.04] * 3, segs=8, smooth=3), wc, mat="wood")
    for s in (-1, 1):
        c.add("Cart", tube([(s * 0.86, cy - 0.95, 1.2), (s * 0.86, cy + 0.92, 1.2)], [0.045, 0.045], segs=8), trim, mat="wood")
    c.node("WheelL", (-1.0, cy - 0.15, 0.58), parent="Cart")
    c.node("WheelR", (1.0, cy - 0.15, 0.58), parent="Cart")
    for s, wn in ((-1, "WheelL"), (1, "WheelR")):
        x = s * 1.0
        rim = lathe([(0.5, -0.05), (0.56, -0.05), (0.58, 0), (0.56, 0.05), (0.5, 0.05), (0.49, 0)], 28, loc=(x, cy - 0.15, 0.58), rot=(0, 90, 0))
        c.add(wn, rim, trim, mat="wood")
        c.add(wn, ball(0.1, loc=(x, cy - 0.15, 0.58), scale=(0.9, 1, 1)), "#C79B43", mat="metal")
        for k in range(8):
            a = k * math.pi / 4
            c.add(wn, tube([(x, cy - 0.15, 0.58), (x, cy - 0.15 + 0.5 * math.cos(a), 0.58 + 0.5 * math.sin(a))], [0.025, 0.02], segs=6, cap=False), wood_d, mat="wood")
    by = cy + 0.45
    c.add("Cart", egg(0.78, 0.22, 0.06, loc=(0, by, 1.05)), wood, mat="wood")
    for s in (-1, 1):
        c.add("Cart", egg(0.32, 0.2, 0.06, loc=(s * 0.37, by, 1.12)), cush, mat="cloth")
    c.add("Cart", egg(0.78, 0.05, 0.22, loc=(0, by - 0.26, 1.36), rot=(-12, 0, 0)), trim, mat="wood")
    c.add("Cart", egg(0.7, 0.18, 0.04, loc=(0, cy + 0.98, 0.84)), wood_d, mat="wood")
    c.add("Cart", tube([(0.8, by - 0.25, 1.2), (0.82, by - 0.25, 2.25), (0.95, by - 0.1, 2.4), (1.02, by + 0.05, 2.32)], [0.025] * 4, segs=8, smooth=3), "#3F434D", mat="metal")
    c.add("Cart", lathe([(0, 0), (0.07, 0.0), (0.09, 0.08), (0.07, 0.18), (0.03, 0.22), (0, 0.24)], 10, loc=(1.02, by + 0.05, 2.05)), "#FFC46B", mat="glow")
    c.add("Cart", egg(0.6, 0.15, 0.1, loc=(0, cy - 0.92, 1.33)), "#7A4A2B", mat="wood")
    rnd = random.Random(3)
    for k in range(9):
        c.add("Cart", ball(0.045, loc=(-0.5 + k * 0.125, cy - 0.92 + rnd.uniform(-0.05, 0.05), 1.43)), rnd.choice(["#F1A6B9", "#FFF4E2", "#C9B6D8", "#F2D38A"]), mat="soft")
    seats = [Vector((-0.37, by, 1.17)), Vector((0.37, by, 1.17))]
    return c, {"name": "Hearthox & Willow Cart", "withers": 1.62, "seats": seats, "pose": "bench"}


# =====================================================================================  3. CLOUDFLEECE RAM
def cloudfleece():
    """Big mountain ram: a cloud of cream fleece, dark soft face, spiral horns, sure-footed short legs."""
    c = Mount("cloudfleece")
    wool, wool_s, face, horn = "#F4E9D4", "#D9C8AE", "#4E3B37", "#D8C2A0"
    rnd = random.Random(9)
    wc = lambda co, n: mix(hexc(wool_s), hexc(wool), smooth01((co.z - 0.55) / 0.75) * 0.8 + 0.2 * smooth01(n.z))
    c.add("Body", egg(0.42, 0.6, 0.4, loc=(0, 0, 0.98)), wc)
    for i in range(46):
        u = rnd.uniform(0, 2 * math.pi)
        d = Vector((math.cos(u), rnd.uniform(-1, 1), math.sin(u))).normalized()
        p = Vector((d.x * 0.4, d.y * 0.58, d.z * 0.38 + 0.98))
        if p.z < 0.7:
            continue
        r = rnd.uniform(0.13, 0.2)
        c.add("Body", ball(r, loc=p, scale=(1, 1, 0.85)), wc)
    c.node("Head", (0, 0.55, 1.18))
    c.add("Head", egg(0.15, 0.2, 0.17, loc=(0, 0.72, 1.18), rot=(-35, 0, 0)), face)
    c.add("Head", egg(0.11, 0.13, 0.1, loc=(0, 0.88, 1.05), rot=(-40, 0, 0)), "#6A524B")
    c.add("Head", ball(0.03, loc=(0, 0.99, 1.06), scale=(1.4, 0.6, 0.8)), "#2E2226", mat="gloss")
    eyes(c, "Head", 0.115, 0.76, 1.24, 0.044, yaw=40)
    for k in range(6):
        a = k * math.pi / 3
        c.add("Head", ball(0.075, loc=(0.06 * math.cos(a), 0.66 + 0.04 * math.sin(a), 1.36)), wc)
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.15 * s, 0.68, 1.28)
        c.node(nm, pv, parent="Head")
        e = flat_leaf(0.13, 0.07, thick=0.025, segs=6)
        xf(e, rot=(0, s * 100, 0))
        xf(e, loc=pv)
        c.add(nm, e, face)
    for s in (-1, 1):
        pts, rad = [], []
        for k in range(22):
            t = k / 21.0
            a = t * 2.4 * math.pi
            r = 0.16 * (1 - 0.45 * t)
            pts.append((s * (0.14 + 0.1 * t), 0.66 - r * math.sin(a), 1.44 - r * (1 - math.cos(a)) * 0.9))
            rad.append(0.06 * (1 - 0.7 * t) + 0.012)
        c.add("Head", tube(pts, rad, segs=12, smooth=2), lambda co, n: mix(hexc(horn), hexc("#A8906C"), 0.35 * (0.5 + 0.5 * math.sin(co.y * 120))), mat="horn")
    lc = _grad("#5E4842", face, 0.1, 0.5)
    for nm, x, y, back in (("LegFL", -0.2, 0.36, False), ("LegFR", 0.2, 0.36, False), ("LegBL", -0.21, -0.36, True), ("LegBR", 0.21, -0.36, True)):
        hip = (x, y, 0.78)
        knee = (x, y + (-0.06 if back else 0.02), 0.4)
        up, lo = leg(c, nm, hip, knee, (x, y, 0.08), 0.14, 0.085, 0.075, wool_s, lc, back)
        c.add(up, ball(0.15, loc=(x, y, 0.72)), wc)
        c.add(lo, lathe([(0, 0), (0.09, 0.0), (0.09, 0.03), (0.07, 0.09), (0, 0.09)], 12, loc=(x, y + 0.01, 0.0)), "#2E2226", mat="horn")
    c.node("Tail", (0, -0.6, 1.08))
    c.add("Tail", ball(0.13, loc=(0, -0.66, 1.02)), wc)
    seat = saddle(c, "Body", (0, 0.0, 1.36), 0.42, 0.32, blanket="#C9707A", trim="#F2D38A", body_rx=0.44, drop=0.42)
    c.add("Head", tube([(-0.15, 0.6, 1.02), (0, 0.66, 0.96), (0.15, 0.6, 1.02)], [0.02] * 3, segs=6, smooth=3), "#3E6FB6", mat="cloth")
    c.add("Head", ball(0.04, loc=(0, 0.7, 0.92)), "#C79B43", mat="metal")
    return c, {"name": "Cloudfleece Ram", "withers": 1.22, "seat": seat, "pose": "ride_wide"}


# =====================================================================================  4. SETTWICK BADGER
def settwick():
    """Big old badger: low, long and broad, a rolling waddle, striped face, a padded saddle and satchels."""
    c = Mount("settwick")
    back, side, belly_c, white, black = "#A4A0AC", "#807C88", "#4C4652", "#F6F0E4", "#2E2A33"

    def body_col(co, n):
        base = mix(hexc(belly_c), hexc(side), smooth01((co.z - 0.35) / 0.3))
        return mix(base, hexc(back), smooth01((co.z - 0.7) / 0.3))
    c.add("Body", egg(0.46, 0.78, 0.36, loc=(0, -0.05, 0.66), fat_bottom=0.1), body_col)
    c.add("Body", egg(0.44, 0.42, 0.38, loc=(0, -0.5, 0.66)), body_col)
    rnd = random.Random(5)
    for i in range(30):
        y = rnd.uniform(-0.85, 0.55)
        s = rnd.choice((-1, 1))
        c.add("Body", egg(0.07, 0.12, 0.08, loc=(s * rnd.uniform(0.3, 0.42), y, rnd.uniform(0.84, 0.92)), rot=(0, s * 35, 0)), body_col)
    c.node("Head", (0, 0.6, 0.72))

    def head_col(co, n):
        ax = abs(co.x)
        if ax < 0.045 + 0.03 * smooth01((1.1 - co.y) / 0.4) and co.z > 0.62:
            return hexc(white)
        if ax < 0.12 and co.z > 0.6:
            return hexc(black)
        return hexc(white)
    c.add("Head", egg(0.24, 0.3, 0.2, loc=(0, 0.82, 0.72), fat_front=-0.2), head_col)
    c.add("Head", egg(0.11, 0.2, 0.1, loc=(0, 1.08, 0.66), rot=(-8, 0, 0)), head_col)
    c.add("Head", ball(0.05, loc=(0, 1.27, 0.66), scale=(1.2, 0.8, 0.9)), "#2A2228", mat="gloss")
    eyes(c, "Head", 0.09, 0.98, 0.77, 0.036, yaw=30)
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.19 * s, 0.74, 0.86)
        c.node(nm, pv, parent="Head")
        c.add(nm, egg(0.06, 0.03, 0.05, loc=pv, rot=(0, s * 30, 0)), white)
    lc = _grad(side, black, 0.15, 0.45)
    for nm, x, y, back_ in (("LegFL", -0.3, 0.42, False), ("LegFR", 0.3, 0.42, False), ("LegBL", -0.32, -0.62, True), ("LegBR", 0.32, -0.62, True)):
        hip = (x, y, 0.55)
        knee = (x * 1.08, y + 0.02, 0.28)
        up, lo = leg(c, nm, hip, knee, (x * 1.1, y + 0.06, 0.07), 0.15, 0.11, 0.1, side, lc, back_)
        c.add(lo, egg(0.11, 0.14, 0.06, loc=(x * 1.1, y + 0.1, 0.05)), black)
        for k in range(3):
            c.add(lo, ball(0.022, loc=(x * 1.1 + (k - 1) * 0.045, y + 0.24, 0.04), scale=(0.8, 1.6, 0.7)), "#E8DCC6", mat="horn")
    c.node("Tail", (0, -0.9, 0.72))
    c.add("Tail", egg(0.08, 0.14, 0.07, loc=(0, -0.98, 0.7), rot=(25, 0, 0)), back)
    seat = saddle(c, "Body", (0, -0.12, 1.0), 0.4, 0.34, blanket="#6E8B4A", trim="#F2D38A", body_rx=0.46, drop=0.5)
    for s in (-1, 1):
        c.add("Body", egg(0.1, 0.17, 0.14, loc=(s * 0.5, -0.45, 0.82)), "#9C6A3E", mat="wood")
        c.add("Body", egg(0.105, 0.17, 0.05, loc=(s * 0.51, -0.45, 0.92)), "#7A4A2B", mat="wood")
    return c, {"name": "Settwick Badger", "withers": 0.98, "seat": seat, "pose": "ride_low"}


ALL = {"bramblehoof": bramblehoof, "hearthox": hearthox, "cloudfleece": cloudfleece, "settwick": settwick}
