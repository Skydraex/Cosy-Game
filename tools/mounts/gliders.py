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
        seq = [("LeftUpperArm", Y, 18), ("RightUpperArm", Y, -18), ("LeftUpperArm", Z, -22), ("RightUpperArm", Z, 22),
               ("LeftLowerArm", Z, -10), ("RightLowerArm", Z, 10),
               ("Spine", X, -8), ("LeftUpperLeg", X, 14), ("RightUpperLeg", X, 20), ("LeftLowerLeg", X, 36), ("RightLowerLeg", X, 46),
               ("LeftFoot", X, 30), ("RightFoot", X, 30)]
    for a in arms:
        for b, ax, d in seq:
            L._rot(a, b, ax, d)
    bpy.context.view_layer.update()


def bone_world(arm, name, tail=False):
    pb = arm.pose.bones[name]
    return arm.matrix_world @ (pb.tail if tail else pb.head)


def sheet(nu, nv, fn, colfn):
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
    bmesh.ops.translate(bm, verts=vs, vec=(0, 0, -0.025))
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
        z = 0.32 * (1 - (2 * x / span) ** 2) - 0.12 * (y / (chord * 0.5)) ** 2
        return top + Vector((x, y, z))

    def col(co, n):
        lx, ly = co.x - top.x, co.y - top.y
        cx, cy = math.floor(lx / 0.42), math.floor(ly / 0.42)
        base = hexc(cells.get((cx, cy), "#F0DFBE"))
        fx, fy = (lx / 0.42) % 1.0, (ly / 0.42) % 1.0
        seam = min(fx, 1 - fx, fy, 1 - fy)
        if seam < 0.05:
            base = mix(base, hexc("#7A4A2B"), 0.35)
        elif seam < 0.09:
            base = mix(base, hexc("#FFF6E8"), 0.25)
        return base
    c.add("Body", sheet(90, 50, fn, col), col, mat="cloth")
    wood = "#B9824A"
    c.add("Body", tube([top + Vector((-span * 0.5 + 0.1, 0, -0.1)), top + Vector((0, 0, 0.3)), top + Vector((span * 0.5 - 0.1, 0, -0.1))], [0.025] * 3, segs=8, smooth=4), wood, mat="wood")
    c.add("Body", tube([top + Vector((0, -chord * 0.5, 0.18)), top + Vector((0, 0, 0.32)), top + Vector((0, chord * 0.5, 0.16))], [0.025] * 3, segs=8, smooth=4), wood, mat="wood")
    for s in (-1, 1):   # struts down to the bar, brass ferrules
        c.add("Body", tube([top + Vector((s * 0.5, 0, 0.27)), bar_c + Vector((s * 0.38, 0, 0))], [0.015, 0.015], segs=6), "#7A4A2B", mat="wood")
        c.add("Body", ball(0.03, loc=top + Vector((s * 0.5, 0, 0.27))), "#C79B43", mat="metal")
    c.add("Body", tube([bar_c + Vector((-0.42, 0, 0)), bar_c + Vector((0.42, 0, 0))], [0.022, 0.022], segs=8), "#7A4A2B", mat="wood")
    # ribbon tail with bows streaming behind (+Y)
    pts = [top + Vector((0, chord * 0.5 + 0.05, 0.1))]
    for k in range(1, 9):
        pts.append(pts[0] + Vector((0.12 * math.sin(k * 0.9), k * 0.28, -0.05 * k + 0.04 * math.cos(k))))
    c.add("Body", tube(pts, [0.012] * len(pts), segs=6, smooth=3), "#D9483B", mat="cloth")
    for k in (2, 4, 6, 8):
        p = pts[k]
        for s in (-1, 1):
            c.add("Body", egg(0.07, 0.03, 0.045, loc=p + Vector((s * 0.06, 0, 0)), rot=(0, 0, s * 20)), pal[k % len(pal)], mat="cloth")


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
        z = 0.28 * (1 - (2 * x / span) ** 2) - 0.08 * (y / chord) ** 2 + 0.03 * math.sin(x * 9) * (abs(y) / lim)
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
    c.add("Body", sheet(96, 56, fn, col), col, mat="cloth")
    c.add("Body", tube([top + Vector((0, -0.2, 0.25)), top + Vector((0, -1.25, 0.1)), top + Vector((0.05, -1.45, -0.05))], [0.03, 0.022, 0.012], segs=8, smooth=3), "#7A4A2B", mat="wood")
    for s in (-1, 1):
        c.add("Body", tube([top + Vector((0, 0, 0.27)), top + Vector((s * 0.8, 0.05, 0.2)), top + Vector((s * 1.45, 0.1, 0.02))], [0.02, 0.016, 0.01], segs=6, smooth=3), "#8C6A48", mat="wood")
        c.add("Body", tube([top + Vector((s * 0.4, 0, 0.26)), bar_c + Vector((s * 0.36, 0, 0))], [0.013, 0.013], segs=6), "#8C6A48", mat="wood")
    c.add("Body", tube([bar_c + Vector((-0.42, 0, 0)), bar_c + Vector((0.42, 0, 0))], [0.022, 0.022], segs=8), "#7A4A2B", mat="wood")


# ------------------------------------------------------------------ 4.3 Wicker Owl-Frame
def owl(c, bar_c):
    hub = bar_c + Vector((0, 0.05, 0.85))
    wicker = "#C7A057"
    for s in (-1, 1):
        for k in range(6):
            a = math.radians(8 + k * 13)
            ln = 1.75 - k * 0.12
            tip = hub + Vector((s * ln * math.cos(a * 0.35), 0.05 + k * 0.17, 0.25 - 0.05 * k))
            mid = (hub + tip) * 0.5 + Vector((0, 0, 0.12))
            c.add("Body", tube([hub, mid, tip], [0.028, 0.022, 0.012], segs=6, smooth=3), wicker if k % 2 else "#B98A48", mat="wood")
            # feather cards along each rib, layered, barn-owl cream with tawny bars
            for f_ in range(5):
                t = 0.35 + f_ * 0.15
                p = hub.lerp(tip, t) + Vector((0, 0, 0.1 * math.sin(t * math.pi)))
                fe = flat_leaf(0.55 - 0.03 * f_, 0.2, thick=0.02, segs=6, curl=-0.03)
                xf(fe, rot=(-85, 0, 0))
                xf(fe, rot=(0, 0, s * (6 + 4 * k) * 0.6))
                xf(fe, loc=p)
                bar = lambda co, n, p=p: hexc("#B98A48") if int(((co - p).length) / 0.09) % 2 else hexc("#F4E6CC")
                c.add("Body", fe, bar, mat="cloth")
    c.add("Body", ball(0.07, loc=hub), "#C79B43", mat="metal")
    for s in (-1, 1):
        c.add("Body", tube([hub, bar_c + Vector((s * 0.36, 0, 0))], [0.015, 0.015], segs=6), "#7A4A2B", mat="wood")
    c.add("Body", tube([bar_c + Vector((-0.42, 0, 0)), bar_c + Vector((0.42, 0, 0))], [0.022, 0.022], segs=8), "#7A4A2B", mat="wood")


# ------------------------------------------------------------------ 5.1 Dawnfeather wings (outfit-tied)
def wings(c, back):
    """back: point between the shoulder blades (player frame, back = +Y)."""
    pearl, gold = "#F6F0E8", "#E6B84A"
    for s in (-1, 1):
        root = back + Vector((s * 0.1, 0.12, 0.05))
        # wing arm (soft bone line), slightly raised and swept back
        elbow = root + Vector((s * 0.7, 0.18, 0.28))
        wrist = root + Vector((s * 1.45, 0.3, 0.32))
        c.add("Body", tube([root, elbow, wrist], [0.07, 0.06, 0.04], segs=10, smooth=3), pearl, mat="soft")
        rows = ((8, 0.95, 0.2, 0.0), (9, 0.6, 0.17, 0.06), (10, 0.32, 0.12, 0.11))   # primaries/secondaries, mid, coverts
        for r, (n, ln, w, lift) in enumerate(rows):
            for k in range(n):
                t = k / (n - 1)
                p = root.lerp(elbow, min(1, t * 2)) if t < 0.5 else elbow.lerp(wrist, (t - 0.5) * 2)
                p = p + Vector((0, 0.02 * r, lift))
                fe = flat_leaf(ln * (0.85 + 0.35 * t if r == 0 else 1.0), w, thick=0.018, segs=7, curl=0.04)
                # feathers point back (+Y) and fan outwards towards the tip
                xf(fe, rot=(-90 + 8 * r, 0, 0))
                xf(fe, rot=(0, 0, -s * (25 + 55 * t) if r == 0 else -s * (15 + 35 * t)))
                xf(fe, loc=p)
                if r == 0:
                    colf = lambda co, n, p=p, ln=ln: mix(hexc(pearl), hexc(gold), smooth01(((co - p).length - ln * 0.55) / (ln * 0.4)))
                else:
                    colf = lambda co, n: hexc(pearl)
                c.add("Body", fe, colf, mat="soft")
    rnd = random.Random(8)
    for k in range(14):   # a few soft motes shedding from the trailing edge (capped, v25)
        p = back + Vector((rnd.uniform(-1.6, 1.6), rnd.uniform(0.8, 2.2), rnd.uniform(-0.4, 0.3)))
        c.add("Body", ball(rnd.uniform(0.012, 0.025), loc=p), "#FFE8B0", mat="glow")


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
    L.camera((-5.2, -7.0, 10.0), (0, 0.4, 4.3), lens=42)
    out = os.path.join(outdir, f"glider_{kind}.png")
    L.render(out)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    kinds = ["kite", "leaf", "owl", "wings"] if a[0] == "all" else [a[0]]
    for k in kinds:
        build(k, a[1])
