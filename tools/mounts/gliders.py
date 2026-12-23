"""Glider concept renders (SPEC v29, design only). The player faces -Y (as in its GLB); gliders are built in that frame.
python tools/mounts/gliders.py <kite|leaf|owl|wings|all> <outdir>"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
import mount_lib as L
from mount_lib import Mount, hexc, mix, smooth01, xf, ball, egg, tube, flat_leaf, lathe

X, Y, Z = L.X, L.Y, L.Z


def glide_pose(arms, kind):
    for a in arms:
        for pb in a.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
    if kind == "bar":      # hanging from a bar overhead
        seq = [("LeftUpperArm", Y, -62), ("RightUpperArm", Y, 62), ("LeftUpperArm", X, -14), ("RightUpperArm", X, -14),
               ("LeftLowerArm", Y, -12), ("RightLowerArm", Y, 12),
               ("Spine", X, 10), ("LeftUpperLeg", X, 16), ("RightUpperLeg", X, 22), ("LeftLowerLeg", X, 30), ("RightLowerLeg", X, 44),
               ("LeftFoot", X, 25), ("RightFoot", X, 25)]
    else:                  # wings: arms out and a little back, chest forward
        seq = [("LeftUpperArm", Y, 55), ("RightUpperArm", Y, -55), ("LeftUpperArm", X, 28), ("RightUpperArm", X, 28),
               ("LeftLowerArm", Y, 12), ("RightLowerArm", Y, -12), ("LeftHand", Y, 10), ("RightHand", Y, -10), ("Neck", X, -8),
               ("Spine", X, -8), ("LeftUpperLeg", X, 14), ("RightUpperLeg", X, 20), ("LeftLowerLeg", X, 36), ("RightLowerLeg", X, 46),
               ("LeftFoot", X, 30), ("RightFoot", X, 30)]
    for a in arms:
        for b, ax, d in seq:
            L._rot(a, b, ax, d)
    bpy.context.view_layer.update()


def bone_world(arm, name, tail=False):
    pb = arm.pose.bones[name]
    return arm.matrix_world @ (pb.tail if tail else pb.head)


def sheet(nu, nv, fn, colfn, thick=0.025):
    """Grid surface: fn(u, v) -> Vector or None (outside the outline). Two-sided via a thin solidify later."""
    bm = bmesh.new()
    grid = {}
    for i in range(nu + 1):
        for j in range(nv + 1):
            p = fn(i / nu, j / nv)
            if p is not None:
                grid[i, j] = bm.verts.new(p)
    for i in range(nu):
        for j in range(nv):
            q = [grid.get((i, j)), grid.get((i + 1, j)), grid.get((i + 1, j + 1)), grid.get((i, j + 1))]
            if all(q):
                bm.faces.new(q)
    # thickness: extrude down a little so it reads from both sides
    geom = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
    vs = [e for e in geom["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=vs, vec=(0, 0, -thick))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


# ------------------------------------------------------------------ 4.1 Patchwork Kite
def kite(c, bar_c):
    span, chord = 3.4, 1.8
    top = bar_c + Vector((0, 0.1, 0.95))
    pal = ["#C9707A", "#F2D38A", "#B7C79D", "#5B7FB0", "#EDB98F", "#C9B6D8", "#F0DFBE"]
    rnd = random.Random(2)
    cells = {(i, j): rnd.choice(pal) for i in range(-6, 7) for j in range(-4, 5)}

    def fn(u, v):
        x = (u - 0.5) * span
        y = (v - 0.5) * chord
        # rounded-diamond outline (leading edge at -Y)
        lim = (1 - abs(x) / (span * 0.5)) ** 0.8 * chord * 0.5 + 0.12
        if abs(y) > lim:
            return None
        z = 0.5 * (1 - (2 * x / span) ** 2) - 0.2 * (y / (chord * 0.5)) ** 2 + 0.08 * math.sin(math.pi * (y / chord + 0.5))
        fx, fy = ((x + 20) / 0.42) % 1.0, ((y + 20) / 0.42) % 1.0
        z += 0.04 * math.sin(math.pi * fx) * math.sin(math.pi * fy)        # quilted puff per patch
        return top + Vector((x, y, z))

    def col(co, n):
        lx, ly = co.x - top.x, co.y - top.y
        cx, cy = math.floor((lx + 20) / 0.42), math.floor((ly + 20) / 0.42)
        base = hexc(pal[(cx * 5 + cy * 3 + (cx * cy) % 2) % len(pal)])
        fx, fy = ((lx + 20) / 0.42) % 1.0, ((ly + 20) / 0.42) % 1.0
        seam = min(fx, 1 - fx, fy, 1 - fy)
        if seam < 0.05:
            base = mix(base, hexc("#7A4A2B"), 0.35)
        elif seam < 0.09:
            base = mix(base, hexc("#FFF6E8"), 0.25)
        return base
    c.add("Body", sheet(90, 50, fn, col), col, mat="cloth")
    wood = "#B9824A"
    c.add("Body", tube([top + Vector((-span * 0.5 + 0.1, 0, 0.0)), top + Vector((0, 0, 0.6)), top + Vector((span * 0.5 - 0.1, 0, 0.0))], [0.04] * 3, segs=10, smooth=4), "#D3A262", mat="wood")
    c.add("Body", tube([top + Vector((0, -chord * 0.5, 0.33)), top + Vector((0, 0, 0.62)), top + Vector((0, chord * 0.5, 0.3))], [0.04] * 3, segs=10, smooth=4), "#D3A262", mat="wood")
    for s in (-1, 1):   # struts down to the bar, brass ferrules
        c.add("Body", tube([top + Vector((s * 0.5, 0, 0.5)), bar_c + Vector((s * 0.38, 0, 0))], [0.015, 0.015], segs=6), "#7A4A2B", mat="wood")
        c.add("Body", ball(0.045, loc=top + Vector((s * 0.5, 0, 0.5))), "#C79B43", mat="metal")
    c.add("Body", tube([bar_c + Vector((-0.42, 0, 0)), bar_c + Vector((0.42, 0, 0))], [0.022, 0.022], segs=8), "#7A4A2B", mat="wood")
    # ribbon tail with bows streaming behind (+Y)
    pts = [top + Vector((0, chord * 0.5 + 0.05, 0.3))]
    for k in range(1, 11):
        pts.append(pts[0] + Vector((0.16 * math.sin(k * 0.8), k * 0.3, -0.06 * k + 0.06 * math.cos(k * 1.1))))
    rb = tube(pts, [0.03] * len(pts), segs=8, smooth=3)
    c.add("Body", rb, "#D9483B", mat="cloth")
    for k in (2, 4, 6, 8, 10):
        p = pts[k]
        for s in (-1, 1):
            c.add("Body", egg(0.1, 0.035, 0.065, loc=p + Vector((s * 0.085, 0, 0)), rot=(0, 0, s * 25)), pal[k % len(pal)], mat="cloth")
        c.add("Body", ball(0.03, loc=p), pal[(k + 2) % len(pal)], mat="cloth")


# ------------------------------------------------------------------ 4.2 Sycamore Leaf
def leaf(c, bar_c):
    span, chord = 3.3, 2.0
    top = bar_c + Vector((0, 0.1, 0.95))

    def outline(x):
        t = min(1.0, abs(x) / (span * 0.5))
        # three soft lobes along the span (sycamore-ish), pointed tips
        lobes = 0.78 + 0.22 * math.cos(t * math.pi * 2.0)
        return chord * 0.5 * (1 - t ** 2.2) ** 0.5 * lobes + 0.06

    def fn(u, v):
        x = (u - 0.5) * span
        y = (v - 0.5) * chord * 1.1
        lim = outline(x)
        if abs(y) > lim:
            return None
        z = 0.32 * (1 - (2 * x / span) ** 2) - 0.08 * (y / chord) ** 2 + 0.03 * math.sin(x * 9) * (abs(y) / lim)
        ang = math.atan2(y, abs(x) + 0.15)
        vd = min(abs(y) / 0.03, min(abs(ang - a) for a in (-0.9, -0.45, 0.0, 0.45, 0.9)) * (abs(x) + 0.2) / 0.035)
        z += 0.022 * max(0.0, 1 - vd)                    # raised veins
        z -= 0.02 * smooth01(1 - (lim - abs(y)) / 0.15)   # thin, curling edge
        return top + Vector((x, y, z))

    def col(co, n):
        lx, ly = co.x - top.x, co.y - top.y
        base = mix(hexc("#D9822F"), hexc("#E6B84A"), smooth01(0.6 - abs(lx) / 1.7))
        base = mix(base, hexc("#B8432F"), smooth01((abs(lx) - 1.1) / 0.5) * 0.7)
        # veins: midrib along X plus radiating ribs
        ang = math.atan2(ly, abs(lx) + 0.15)
        vein = min(abs(ly) / 0.03, min(abs(ang - a) for a in (-0.9, -0.45, 0.0, 0.45, 0.9)) * (abs(lx) + 0.2) / 0.035)
        if vein < 1.0:
            base = mix(base, hexc("#F6D89A"), 0.6 * (1 - vein))
        edge = outline(lx) - abs(ly)
        if edge < 0.06:
            base = mix(base, hexc("#F2D38A"), 0.5)
        return base
    c.add("Body", sheet(110, 64, fn, col, thick=0.012), col, mat="cloth")
    c.add("Body", tube([top + Vector((0, -0.2, 0.25)), top + Vector((0, -1.25, 0.1)), top + Vector((0.05, -1.45, -0.05))], [0.03, 0.022, 0.012], segs=8, smooth=3), "#7A4A2B", mat="wood")
    for s in (-1, 1):
        c.add("Body", tube([top + Vector((0, 0, 0.27)), top + Vector((s * 0.8, 0.05, 0.2)), top + Vector((s * 1.45, 0.1, 0.02))], [0.02, 0.016, 0.01], segs=6, smooth=3), "#8C6A48", mat="wood")
        c.add("Body", tube([top + Vector((s * 0.4, 0, 0.26)), bar_c + Vector((s * 0.36, 0, 0))], [0.013, 0.013], segs=6), "#8C6A48", mat="wood")
    c.add("Body", tube([bar_c + Vector((-0.42, 0, 0)), bar_c + Vector((0.42, 0, 0))], [0.022, 0.022], segs=8), "#7A4A2B", mat="wood")


# ------------------------------------------------------------------ shared: a real wing (membrane + layered coverts + splayed primaries)
from v2lib import place as _place


def real_wing(c, root, s, span, chord, lift, mem_col, cov_col, prim_col, n_prim=7, prim_len=0.85, rows=3, spread=1.0, thick=0.02):
    """One wing in the player frame (forward -Y, so the trailing edge points +Y). s = -1 left / +1 right.
    Curved leading edge rising to the wrist, tips curling up; secondaries along the trailing edge, long splayed primaries at the tip."""
    root = Vector(root)

    def LE(u):
        return root + Vector((s * span * u, -0.12 * math.sin(math.pi * min(1.0, u / 0.85)) + 0.1 * u, lift * (0.55 * math.sin(math.pi * u * 0.6) + 0.6 * u * u)))

    def CH(u):
        return chord * (1.0 - 0.5 * u ** 1.4)

    def fn(u, v):
        uu = u * 0.92
        p = LE(uu) + Vector((0, v * CH(uu), -0.06 * math.sin(math.pi * v) + 0.03 * v))
        return p
    c.add("Body", sheet(28, 10, fn, mem_col, thick=thick), mem_col, mat="soft")
    up = Vector((0, 0, 1))
    # coverts: overlapping rows of short rounded feathers over the membrane
    for r in range(rows):
        n = 9 - r
        for k in range(n):
            u = 0.04 + 0.85 * (k + 0.5 * (r % 2)) / n
            v = 0.12 + r * 0.24
            at = fn(u / 0.92, v) + Vector((0, 0, 0.025 + 0.01 * (rows - r)))
            ln = (0.22 + 0.08 * r) * (1 - 0.35 * u)
            fe = flat_leaf(ln, 0.13 * (1 - 0.3 * u), thick=0.018, segs=6, curl=-0.015)
            _place(fe, at, Vector((s * 0.12, 1, -0.05)), up)
            c.add("Body", fe, cov_col, mat="soft")
    # secondaries along the trailing edge
    for k in range(8):
        u = 0.03 + 0.5 * k / 7
        at = fn(u / 0.92, 0.85)
        ln = 0.42 + 0.06 * math.sin(k)
        fe = flat_leaf(ln, 0.14, thick=0.018, segs=7, curl=-0.03)
        _place(fe, at, Vector((s * 0.15 * u, 1, -0.06)), up)
        c.add("Body", fe, prim_col(at, ln), mat="soft")
    # splayed primaries at the hand: fan from straight back to out-sideways, curling up at the tips
    for k in range(n_prim):
        t = k / (n_prim - 1)
        u = 0.62 + 0.36 * t
        at = fn(u / 0.92, 0.45 + 0.2 * (1 - t))
        ang = math.radians(15 + 70 * t * spread)
        d = Vector((s * math.sin(ang), math.cos(ang), 0.12 + 0.25 * t))
        ln = prim_len * (0.8 + 0.35 * t)
        fe = flat_leaf(ln, 0.12, thick=0.02, segs=8, curl=0.08 + 0.06 * t)
        _place(fe, at, d, up)
        c.add("Body", fe, prim_col(at, ln), mat="soft")
    return LE


# ------------------------------------------------------------------ 4.3 Wicker Owl-Frame (rebuilt: solid feathered wing over a woven frame)
def owl(c, bar_c):
    hub = bar_c + Vector((0, 0.05, 0.9))
    cream, tawny, buff = "#F4E6CC", "#B98A48", "#D9B77E"

    def barred(at, ln):
        a = Vector(at)
        return lambda co, n: hexc(tawny) if int(((co - a).length) / (ln / 5.5)) % 2 else hexc(cream)
    mem = lambda co, n: mix(hexc(buff), hexc(cream), 0.5 + 0.5 * math.sin(co.x * 9) * math.sin(co.y * 7))
    cov = lambda co, n: mix(hexc(buff), hexc(tawny), 0.35)
    for s in (-1, 1):
        LE = real_wing(c, hub + Vector((s * 0.08, 0, 0)), s, 1.55, 0.75, 0.35, mem, cov, barred, n_prim=6, prim_len=0.6, spread=0.7, thick=0.03)
        # woven willow frame: leading-edge spar + two ribs, wrapped
        pts = [LE(u) + Vector((0, -0.03, -0.02)) for u in (0.0, 0.25, 0.5, 0.75, 0.92)]
        c.add("Body", tube(pts, [0.04, 0.035, 0.03, 0.025, 0.02], segs=8, smooth=3), "#C7A057", mat="wood")
        for u in (0.3, 0.6):
            a = LE(u)
            c.add("Body", tube([a + Vector((0, 0, -0.04)), a + Vector((0, 0.55 * (1 - u * 0.5), -0.09))], [0.022, 0.015], segs=6), "#B98A48", mat="wood")
        for k in range(10):   # wrap bands on the spar
            p = LE(0.05 + k * 0.09) + Vector((0, -0.03, -0.02))
            c.add("Body", lathe([(0.045, -0.012), (0.05, 0), (0.045, 0.012)], 10, loc=p, rot=(0, 90, 0)), "#8C6A48", mat="wood")
    c.add("Body", ball(0.07, loc=hub), "#C79B43", mat="metal")
    for s in (-1, 1):
        c.add("Body", tube([hub, bar_c + Vector((s * 0.36, 0, 0))], [0.015, 0.015], segs=6), "#7A4A2B", mat="wood")
    c.add("Body", tube([bar_c + Vector((-0.42, 0, 0)), bar_c + Vector((0.42, 0, 0))], [0.022, 0.022], segs=8), "#7A4A2B", mat="wood")


# ------------------------------------------------------------------ 5.1 Dawnfeather wings (outfit-tied; rebuilt as real wings)
def wings(c, back):
    pearl, gold = "#F8F2EA", "#E6B84A"
    pearl_c = lambda co, n: mix(hexc("#EDE4F2"), hexc(pearl), 0.6 + 0.4 * smooth01(n.z))

    def tipped(at, ln):
        a = Vector(at)
        return lambda co, n: mix(hexc(pearl), hexc(gold), smooth01(((co - a).length - ln * 0.55) / (ln * 0.4)))
    for s in (-1, 1):
        root = back + Vector((s * 0.12, 0.14, 0.08))
        real_wing(c, root, s, 1.45, 0.62, 0.55, pearl_c, pearl_c, tipped, n_prim=8, prim_len=0.85, spread=1.0)
    rnd = random.Random(8)
    for k in range(12):   # a few soft motes shedding from the trailing edge (capped, v25)
        p = back + Vector((rnd.uniform(-1.8, 1.8), rnd.uniform(1.0, 2.2), rnd.uniform(-0.2, 0.6)))
        c.add("Body", ball(rnd.uniform(0.012, 0.022), loc=p), "#FFE8B0", mat="glow")


def build(kind, outdir):
    L.scene(res=(800, 560), samples=20)
    root, arms = L.load_player(tint=0 if kind != "wings" else 1,
                               outfit=("top/sweater", "bottom/trousers", "shoes/boots", "hair/ponytail") if kind != "wings"
                               else ("top/tunic", "bottom/trousers", "shoes/ankle_boots", "hair/long_wavy"))
    glide_pose(arms, "wings" if kind == "wings" else "bar")
    a = arms[0]
    lh, rh = bone_world(a, "LeftHand", True), bone_world(a, "RightHand", True)
    c = Mount("glider_" + kind)
    if kind == "wings":
        back = bone_world(a, "UpperChest")
        wings(c, back)
    else:
        bar_c = (lh + rh) * 0.5
        {"kite": kite, "leaf": leaf, "owl": owl}[kind](c, bar_c)
    objs = c.build_dict()
    # lift everything into the air, leaning into the glide
    holder = bpy.data.objects.new("Holder", None)
    bpy.context.scene.collection.objects.link(holder)
    root.parent = holder
    objs["_root"].parent = holder
    holder.location = (0, 0, 2.6)
    holder.rotation_euler = (math.radians(-10), math.radians(6), 0)
    # camera: below and in front-left, looking up a little (player faces -Y)
    if kind in ("wings", "owl"):
        L.camera((-5.6, 5.8, 10.5), (0, 0.5, 4.3), lens=42)      # from behind and above: the top of the wing reads
    else:
        L.camera((-5.2, -7.0, 10.0), (0, 0.4, 4.3), lens=42)
    out = os.path.join(outdir, f"glider_{kind}.png")
    L.render(out)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    kinds = ["kite", "leaf", "owl", "wings"] if a[0] == "all" else [a[0]]
    for k in kinds:
        build(k, a[1])
