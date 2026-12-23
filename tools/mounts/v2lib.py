"""Concept v2 helpers (AD round 74): clumped locks, curls, jointed hoof/paw legs, lidded eyes, soft nostrils.
Same frame as v1: +Z up, mounts face +Y, origin at the feet."""
import math, random
import bmesh
from mathutils import Vector, Matrix
from mount_lib import hexc, mix, smooth01, xf, lathe, ball, egg, tube


def basis(z, y_hint):
    z = Vector(z).normalized()
    y = Vector(y_hint) - z * Vector(y_hint).dot(z)
    if y.length < 1e-5:
        y = Vector((0, 1, 0)) if abs(z.y) < 0.9 else Vector((1, 0, 0))
        y = y - z * y.dot(z)
    y = y.normalized()
    x = y.cross(z)
    return Matrix((x, y, z)).transposed().to_4x4()


def place(bm, at, z, y_hint):
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(at)) @ basis(z, y_hint), verts=bm.verts)
    return bm


def lock(start, direction, out, length, width, flat=0.5, curl=0.0, side_curl=0.0, segs=7, ring=8, tip=0.05):
    """A sculpted hair/fur lock: flattened tapering ribbon-tube from `start` along `direction`, bending toward `out` by `curl`
    (metres at the tip) and sideways by `side_curl`, with a graphic pointed tip."""
    pts, rad = [], []
    for i in range(segs + 1):
        t = i / segs
        pts.append((side_curl * t * t, curl * t * t, length * t))
        bulge = 0.75 + 0.35 * math.sin(math.pi * min(1.0, t * 1.8))
        rad.append(width * max(tip, (1 - t) ** 0.85 * bulge))
    bm = tube(pts, rad, segs=ring, cap=True)
    xf(bm, scale=(1, flat, 1))
    return place(bm, start, direction, out)


def lock_col(start, length, root, tip, mid=None):
    a, b = hexc(root), hexc(tip)
    s = Vector(start)
    return lambda co, n: mix(a, b, smooth01((co - s).length / max(1e-4, length)))


def curl(center, normal, size, turns=1.25, thick=0.32, ring=7):
    """A fleece curl: a short fat spiral lying on the surface (normal = surface normal)."""
    pts, rad = [], []
    n = 12
    for i in range(n + 1):
        t = i / n
        a = t * turns * 2 * math.pi
        r = size * (1.0 - 0.55 * t)
        pts.append((r * math.cos(a), r * math.sin(a), size * 0.55 * math.sin(math.pi * t) + 0.12 * size * t))
        rad.append(size * thick * (1.0 - 0.45 * t))
    bm = tube(pts, rad, segs=ring, cap=True)
    return place(bm, center, normal, (0, 0, 1) if abs(Vector(normal).z) < 0.9 else (0, 1, 0))


def hoof_leg(c, nm, top, ground_y, back, sizes, col_up, col_low, hoof_col="#4A3A30", feather=None, height=1.0):
    """Jointed hoofed leg in two gait nodes: <nm>_up (shoulder/hip pivot) and <nm>_lo (knee/hock pivot).
    sizes = (r_top, r_mid, r_joint, r_cannon, r_fetlock, hoof_r). height scales the vertical layout (1.0 = pony)."""
    x, y, zt = top
    r_top, r_mid, r_j, r_c, r_f, r_h = sizes
    H = zt
    zj = H * 0.46 if not back else H * 0.5          # knee / hock height
    zf = H * 0.13                                     # fetlock
    zc = H * 0.06                                     # coronet
    if back:
        stifle = (x, y + 0.1, H * 0.72)
        joint = (x, y - 0.12, zj)
        pts_up = [top, stifle, joint]
        rad_up = [r_top, r_mid, r_j * 0.95]
    else:
        joint = (x, y + 0.02, zj)
        pts_up = [top, (x, y + 0.03, H * 0.72), joint]
        rad_up = [r_top, r_mid, r_j * 0.9]
    up, lo = nm + "_up", nm + "_lo"
    c.node(up, top)
    c.node(lo, joint, parent=up)
    c.add(up, tube(pts_up, rad_up, segs=14, smooth=3), col_up)
    c.add(lo, egg(r_j * 1.05, r_j * (1.25 if back else 1.0), r_j * 1.15, loc=joint), col_low)           # knee / hock
    fet = (x, ground_y - 0.0 + (0.0 if not back else 0.02), zf)
    c.add(lo, tube([joint, (x, (joint[1] + fet[1]) * 0.5, (zj + zf) * 0.5), fet], [r_j * 0.8, r_c, r_c * 1.05], segs=12, smooth=2), col_low)
    c.add(lo, egg(r_f, r_f * 1.1, r_f * 0.95, loc=fet), col_low)                                          # fetlock
    cor = (x, fet[1] + 0.06, zc)
    c.add(lo, tube([fet, cor], [r_f * 0.8, r_h * 0.82], segs=12), col_low)                                # pastern
    hoof = lathe([(0, 0), (r_h, 0), (r_h * 1.02, 0.015), (r_h * 0.86, zc + 0.02), (r_h * 0.7, zc + 0.035), (0, zc + 0.035)], 16)
    bmesh.ops.transform(hoof, matrix=Matrix.Translation(Vector((x, cor[1] + 0.015, 0))) @ Matrix.Rotation(math.radians(-8), 4, "X"), verts=hoof.verts)
    hc = hexc(hoof_col)
    c.add(lo, hoof, lambda co, n: mix(hc * 0.75, mix(hc, Vector((1, 1, 1)), 0.25), smooth01(co.z / (zc + 0.03))), mat="horn")
    if feather:   # feathered fetlock: soft hair clumps falling over the hoof
        rnd = random.Random(hash(nm) & 0xffff)
        fc_root, fc_tip = feather
        for k in range(9):
            a = 2 * math.pi * k / 9 + rnd.uniform(-0.2, 0.2)
            d = Vector((math.cos(a), math.sin(a), 0))
            st = Vector(fet) + d * r_f * 0.7 + Vector((0, 0, r_f * 0.6))
            ln = rnd.uniform(0.13, 0.19)
            c.add(lo, lock(st, Vector((d.x * 0.35, d.y * 0.35 + 0.15, -1)), d, ln, rnd.uniform(0.045, 0.06), flat=0.55, curl=0.03),
                  lock_col(st, ln, fc_root, fc_tip))
    return up, lo


def paw_leg(c, nm, top, y_foot, sizes, col_up, col_low, claw="#EEE4D0", height=0.55, splay=1.0):
    """Short thick digging leg (badger): two gait nodes, a broad paw and long pale claws."""
    x, y, zt = top
    r_top, r_j, r_low, paw = sizes
    joint = (x * 1.04, y + 0.02, zt * 0.5)
    up, lo = nm + "_up", nm + "_lo"
    c.node(up, top)
    c.node(lo, joint, parent=up)
    c.add(up, tube([top, (x * 1.02, y + 0.01, zt * 0.75), joint], [r_top, r_top * 0.9, r_j], segs=14, smooth=3), col_up)
    c.add(lo, egg(r_j, r_j, r_j, loc=joint), col_low)
    foot = (x * 1.08, y_foot, 0.07)
    c.add(lo, tube([joint, foot], [r_j * 0.95, r_low], segs=12), col_low)
    c.add(lo, egg(paw * 1.0, paw * 1.25, 0.065, loc=(foot[0], foot[1] + 0.05, 0.055)), col_low)
    for k in range(5):
        a = (k - 2) * 0.22 * splay
        base = Vector((foot[0] + math.sin(a) * paw * 0.85, foot[1] + 0.05 + math.cos(a) * paw * 1.05, 0.05))
        cl = tube([base, base + Vector((math.sin(a) * 0.03, 0.07, -0.025)), base + Vector((math.sin(a) * 0.05, 0.12, -0.045))],
                  [0.02, 0.014, 0.004], segs=6)
        c.add(lo, cl, claw, mat="horn")
    return up, lo


EYE_IRIS, HI = "#3B2418", "#FFFAF0"


def lidded_eye(c, group, center, r, out, fur, lash="#2A1E1E", lid_cover=0.32, tilt=8.0):
    """A storybook animal eye: glossy dark-brown eye with a warm ring, two catch-lights, a fur upper lid covering the top
    `lid_cover` of the eye, a soft lash line. `out` = outward-facing direction of the eye."""
    o = Vector(out).normalized()
    up = Vector((0, 0, 1))
    side = up.cross(o).normalized()
    up2 = o.cross(side).normalized()
    C = Vector(center)
    eb = ball(r, segs=16, rings=12)
    xf(eb, scale=(1.0, 1.0, 1.08))
    place(eb, C, o, up2)
    ring = hexc("#7A4A2B")
    core = hexc(EYE_IRIS)
    c.add(group, eb, lambda co, n: mix(ring, core, smooth01(1.0 - ((co - C) - o * (co - C).dot(o)).length / (r * 0.75))), mat="gloss")
    c.add(group, ball(r * 0.26, loc=C + o * r * 0.85 + up2 * r * 0.35 + side * r * 0.2), HI, mat="gloss")
    c.add(group, ball(r * 0.11, loc=C + o * r * 0.9 - up2 * r * 0.35 - side * r * 0.15), HI, mat="gloss")
    edge = r * (1.0 - 2.0 * lid_cover)
    lid = egg(r * 1.14, r * 0.64, r * 1.06)
    place(lid, C + up2 * (edge + r * 0.62) + o * r * 0.02, o, up2)
    bmesh.ops.transform(lid, matrix=Matrix.Translation(C) @ Matrix.Rotation(math.radians(tilt), 4, side) @ Matrix.Translation(-C), verts=lid.verts)
    c.add(group, lid, fur)
    pts = [C + o * r * 0.55 + up2 * edge + side * r * 0.85, C + o * r * 1.02 + up2 * (edge + r * 0.03), C + o * r * 0.55 + up2 * edge - side * r * 0.9]
    c.add(group, tube(pts, [r * 0.07, r * 0.09, r * 0.05], segs=6, smooth=3), lash, mat="soft")


def nostril(c, group, at, normal, r, col="#4A3028"):
    n = egg(r, r * 0.6, r * 0.28)
    place(n, at, normal, (0, 0, 1))
    c.add(group, n, col, mat="soft")


def stitched(base, stitch="#F0DFBE", every=0.05, band=0.012):
    """Leather colour with a stitched seam line near the egg rim (z-local)."""
    b, s = hexc(base), hexc(stitch)

    def f(co, n):
        if abs(n.z) < 0.35 and (co.x * 7.3 + co.y * 11.1) % every < every * 0.45:
            return s
        return b
    return f
